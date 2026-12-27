import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cocoly_chat/src/data/remote_chat_data_source.dart';
import 'package:cocoly_chat/src/data/visitor_session_store.dart';
import 'package:cocoly_chat/src/installation_client.dart';
import 'package:cocoly_chat/src/models/chat_component.dart';
import 'package:cocoly_chat/src/models/chat_conversation.dart';
import 'package:cocoly_chat/src/models/chat_message.dart';
import 'package:cocoly_chat/src/models/chat_attachment.dart';
import 'package:cocoly_chat/src/models/chat_call.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore implements CocolyVisitorSessionStore {
  final values = <String, List<String>>{};

  @override
  Future<List<String>> read(String key) async => values[key] ?? const [];

  @override
  Future<void> write(String key, List<String> tokens) async {
    values[key] = tokens;
  }
}

void main() {
  test('an older installation fetch cannot replace a newer one', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final oldRequested = Completer<void>();
    final releaseOld = Completer<void>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final id = request.uri.pathSegments.last;
      if (id == 'old-installation') {
        oldRequested.complete();
        await releaseOld.future;
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'installation': {
            'installationId': id,
            'displayName': id,
            'organizationName': 'Test shop',
            'privacyNoticeUrl': 'https://example.test/privacy',
            'intro': {
              'greeting': 'Hello',
              'heading': 'How can we help?',
              'description': 'Send a message.',
            },
          },
        }),
      );
      await request.response.close();
    });
    final source = CocolyRemoteChatDataSource(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}'),
      sessionStore: _MemoryStore(),
    );
    addTearDown(source.close);
    final oldLoad = source.load('old-installation');
    final oldAssertion = expectLater(
      oldLoad,
      throwsA(isA<CocolyChatException>()),
    );
    await oldRequested.future;
    final newer = await source.load('new-installation');
    expect(newer.installation.installationId, 'new-installation');
    releaseOld.complete();
    await oldAssertion;
    expect(
      (await source.refresh('new-installation')).installation.installationId,
      'new-installation',
    );
  });

  test('mobile transport restores and sends with a stable client ID', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final requests = <String>[];
    final messages = <Map<String, dynamic>>[];
    var identified = false;
    var closed = false;
    String? callState;
    int? lastHumanReplyAt;
    Map<String, dynamic> callView() => {
      'callId': 'call-1',
      'chatId': 'chat-1',
      'state': callState,
      'direction': 'inbound',
      'createdAt': 1700000000200,
      'queuePosition': callState == 'queued' ? 1 : null,
    };
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      requests.add('${request.method} ${request.uri.path}');
      final response = request.response;
      response.headers.contentType = ContentType.json;
      final path = request.uri.path;
      if (path.endsWith('/messages/team-message/attachment')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        response.headers.contentType = ContentType.binary;
        response.add([1, 2, 3, 4]);
        await response.close();
        return;
      }
      Object body;
      if (path.endsWith('/installations/test-installation')) {
        body = {
          'installation': {
            'installationId': 'test-installation',
            'displayName': 'Test chat',
            'organizationName': 'Test shop',
            'privacyNoticeUrl': 'https://example.test/privacy',
            'intro': {
              'greeting': 'Hello',
              'heading': 'How can we help?',
              'description': 'Send us a message.',
            },
            'primaryColor': '#ff5f93',
            'logoUrl': null,
            'chatLogoUrl': null,
            'voiceNotesEnabled': false,
            'callingAvailable': false,
            'callingEnabled': false,
            'identityFields': ['name', 'email'],
          },
        };
      } else if (path.endsWith('/sessions') && request.method == 'POST') {
        final continuing =
            request.headers.value('authorization') == 'Bearer opaque-token';
        body = {
          'session': {
            'chatId': continuing ? 'chat-2' : 'chat-1',
            'sessionToken': continuing ? 'continued-token' : 'opaque-token',
            'identityProvided': continuing,
            'visitorName': continuing ? 'Ada Visitor' : null,
          },
        };
      } else if (path.endsWith('/sessions/current')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        body = {
          'session': {
            'chatId': 'chat-1',
            'updatedAt': 1700000000000,
            'identityProvided': identified,
            'visitorName': identified ? 'Ada Visitor' : null,
            'typingNames': ['Support agent'],
            'chatStatus': closed ? 'closed' : 'open',
            'controllerType': 'human',
            'controllerUpdatedAt': 1700000000000,
            'lastHumanReplyAt': lastHumanReplyAt,
          },
        };
      } else if (path.endsWith('/identity') && request.method == 'PATCH') {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        final input =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        expect(input['email'], 'visitor@example.test');
        expect(input['name'], 'Ada Visitor');
        identified = true;
        response.statusCode = 204;
        await response.close();
        return;
      } else if (path.endsWith('/calls/current')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        body = {
          'call': callState == null || callState == 'ended' ? null : callView(),
        };
      } else if (path.endsWith('/calls') && request.method == 'POST') {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        final input =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        expect(input['platform'], 'ios');
        callState = 'queued';
        body = callView();
      } else if (path.endsWith('/calls/call-1/media')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        body = {'url': 'wss://calls.example.test', 'token': 'room-token'};
      } else if (path.endsWith('/calls/call-1/end')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        callState = 'ended';
        body = callView();
      } else if (path.endsWith('/calls/call-1/answer')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        callState = 'connected';
        body = callView();
      } else if (path.endsWith('/calls/call-1')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        body = callView();
      } else if (path.endsWith('/typing') && request.method == 'POST') {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        final input =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        expect(input['platform'], 'ios');
        expect(input['typing'], true);
        body = {'ok': true};
      } else if (path.endsWith('/presence') && request.method == 'POST') {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        expect(jsonDecode(await utf8.decoder.bind(request).join()), {
          'installationId': 'test-installation',
          'platform': 'ios',
        });
        body = {'ok': true};
      } else if (path.endsWith('/messages') && request.method == 'GET') {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        body = {
          'messages': messages,
          'agentAvatars': {'agent-1': 'ai-avatar-01'},
          'teammateJoins':
              messages.any((message) => message['messageId'] == 'team-message')
              ? [
                  {
                    'eventId': 'join-1',
                    'name': 'Ada Agent',
                    'avatarUrl': null,
                    'createdAt': 1700000000050,
                  },
                ]
              : [],
        };
      } else if (path.endsWith('/messages') && request.method == 'POST') {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        final input =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        expect(input['platform'], 'ios');
        if (input['text'] == 'Hello from Flutter') {
          expect(input['initialGreetingPathname'], '/products');
        }
        if (input['text'] == 'Thanks for the guide') {
          expect(input['replyToMessageId'], 'team-message');
        }
        final message = {
          'messageId': input['text'] == 'Thanks for the guide'
              ? 'reply-message'
              : 'server-id',
          'clientMessageId': input['idempotencyKey'],
          'replyToMessageId': input['replyToMessageId'],
          'direction': 'inbound',
          'content': {'type': 'text', 'text': input['text']},
          'status': 'sent',
          'createdAt': 1700000000000,
        };
        messages.add(message);
        body = {'message': message};
      } else if (path.endsWith('/messages/team-message/ack')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        messages.last['status'] = 'read';
        body = {'message': messages.last};
      } else if (path.endsWith('/messages/component-message/component')) {
        expect(request.headers.value('authorization'), 'Bearer opaque-token');
        final input =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        expect(input['installationId'], 'test-installation');
        expect(input['response'], {'action': 'submit', 'optionId': 'yes'});
        final component =
            messages.last['content']['component'] as Map<String, dynamic>;
        component['state'] = 'responded';
        component['response'] = input['response'];
        body = {'component': component};
      } else {
        response.statusCode = 404;
        body = {'error': 'Not found'};
      }
      response.write(jsonEncode(body));
      await response.close();
    });

    final store = _MemoryStore();
    final baseUrl = Uri.parse('http://127.0.0.1:${server.port}');
    final source = CocolyRemoteChatDataSource(
      baseUrl: baseUrl,
      sessionStore: store,
    );
    addTearDown(source.close);
    expect((await source.load('test-installation')).conversations, isEmpty);
    final conversation = await source.createConversation('test-installation');
    expect(conversation.id, 'chat-1');
    await source.setTyping(
      installationId: 'test-installation',
      conversationId: conversation.id,
      typing: true,
    );
    await source.keepAlive(
      installationId: 'test-installation',
      conversationId: conversation.id,
    );
    expect(requests, contains('POST /api/v1/mobile/presence'));
    await source.updateIdentity(
      installationId: 'test-installation',
      conversationId: 'chat-1',
      name: 'Ada Visitor',
      email: 'visitor@example.test',
    );
    expect(
      await source.currentCall(
        installationId: 'test-installation',
        conversationId: 'chat-1',
      ),
      isNull,
    );
    final startedCall = await source.startCall(
      installationId: 'test-installation',
      conversationId: 'chat-1',
    );
    expect(startedCall.state, CocolyCallState.queued);
    expect(startedCall.queuePosition, 1);
    expect(
      (await source.currentCall(
        installationId: 'test-installation',
        conversationId: 'chat-1',
      ))?.callId,
      startedCall.callId,
    );
    expect(
      (await source.getCall(
        installationId: 'test-installation',
        conversationId: 'chat-1',
        callId: startedCall.callId,
      )).state,
      CocolyCallState.queued,
    );
    expect(
      (await source.callMedia(
        installationId: 'test-installation',
        conversationId: 'chat-1',
        callId: startedCall.callId,
      )).url.host,
      'calls.example.test',
    );
    expect(
      (await source.endCall(
        installationId: 'test-installation',
        conversationId: 'chat-1',
        callId: startedCall.callId,
      )).state,
      CocolyCallState.ended,
    );
    final sent = await source.sendMessage(
      installationId: 'test-installation',
      conversationId: 'chat-1',
      clientMessageId: 'client-message-id-123',
      text: 'Hello from Flutter',
      initialGreetingPathname: '/products',
    );
    expect(sent.id, 'client-message-id-123');
    final reopened = CocolyRemoteChatDataSource(
      baseUrl: baseUrl,
      sessionStore: store,
    );
    addTearDown(reopened.close);
    final loaded = await reopened.load('test-installation');
    expect(loaded.conversations.single.messages.single.id, sent.id);
    expect(loaded.conversations.single.identityProvided, isTrue);
    expect(loaded.conversations.single.visitorName, 'Ada Visitor');
    expect(loaded.conversations.single.typingNames, ['Support agent']);
    expect(loaded.conversations.single.isWaitingForTeammate, true);
    expect(
      loaded.conversations.single.controllerType,
      CocolyChatControllerType.human,
    );
    expect(
      loaded.conversations.single.messages.single.text,
      'Hello from Flutter',
    );
    lastHumanReplyAt = 1700000000001;
    expect(
      (await reopened.refresh(
        'test-installation',
      )).conversations.single.isWaitingForTeammate,
      false,
    );
    closed = true;
    expect(
      (await reopened.refresh(
        'test-installation',
      )).conversations.single.chatStatus,
      CocolyChatStatus.closed,
    );
    messages.add({
      'messageId': 'team-message',
      'direction': 'outbound',
      'senderAgentId': 'agent-1',
      'senderName': 'Ada Agent',
      'content': {
        'type': 'text',
        'text': 'Hello from support',
        'attachment': {
          'attachmentId': 'attachment-1',
          'name': 'notes.pdf',
          'contentType': 'application/pdf',
          'size': 4,
        },
      },
      'status': 'sent',
      'createdAt': 1700000000100,
    });
    final withReply = await reopened.load('test-installation');
    expect(withReply.conversations.single.unreadCount, 1);
    expect(
      withReply.conversations.single.teammateJoins.single.eventId,
      'join-1',
    );
    expect(
      withReply.conversations.single.teammateJoins.single.name,
      'Ada Agent',
    );
    expect(
      withReply.conversations.single.messages.last.senderName,
      'Ada Agent',
    );
    expect(
      withReply.conversations.single.messages.last.senderAvatar,
      'ai-avatar-01',
    );
    expect(
      withReply.conversations.single.messages.last.attachment?.kind,
      CocolyAttachmentKind.pdf,
    );
    expect(
      await reopened.downloadAttachment(
        installationId: 'test-installation',
        conversationId: 'chat-1',
        messageId: 'team-message',
      ),
      [1, 2, 3, 4],
    );
    await reopened.markRead(
      'test-installation',
      withReply.conversations.single,
    );
    expect(
      (await reopened.load(
        'test-installation',
      )).conversations.single.unreadCount,
      0,
    );
    final sentReply = await reopened.sendMessage(
      installationId: 'test-installation',
      conversationId: 'chat-1',
      clientMessageId: 'client-reply-id-123',
      text: 'Thanks for the guide',
      replyToMessageId: 'team-message',
    );
    expect(sentReply.replyToMessageId, 'team-message');
    expect(
      (await reopened.load(
        'test-installation',
      )).conversations.single.messages.last.replyToMessageId,
      'team-message',
    );
    messages.add({
      'messageId': 'component-message',
      'direction': 'outbound',
      'content': {
        'type': 'text',
        'text': '',
        'component': {
          'definition': {
            'type': 'quick_replies',
            'title': 'Was this useful?',
            'options': [
              {'id': 'yes', 'label': 'Yes'},
              {'id': 'no', 'label': 'No'},
            ],
          },
          'state': 'active',
          'expiresAt': DateTime.now()
              .add(const Duration(days: 1))
              .millisecondsSinceEpoch,
        },
      },
      'status': 'sent',
      'createdAt': 1700000000200,
    });
    final withComponent = await reopened.load('test-installation');
    final componentMessage = withComponent.conversations.single.messages.last;
    expect(componentMessage.component?.title, 'Was this useful?');
    final answered = await reopened.respondToComponent(
      installationId: 'test-installation',
      conversationId: 'chat-1',
      messageId: componentMessage.serverId!,
      response: const CocolyComponentResponse(
        action: 'submit',
        optionId: 'yes',
      ),
    );
    expect(answered.response?.optionId, 'yes');
    final continued = await reopened.createConversation(
      'test-installation',
      previousConversationId: 'chat-1',
    );
    expect(continued.id, 'chat-2');
    expect(continued.identityProvided, isTrue);
    expect(continued.visitorName, 'Ada Visitor');
    expect(requests, contains('GET /api/v1/mobile/sessions/current'));
  });

  test('a refresh cannot erase a session created by another client', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final staleRequestStarted = Completer<void>();
    final releaseStaleRequest = Completer<void>();
    var sessionCreates = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final path = request.uri.path;
      final response = request.response;
      response.headers.contentType = ContentType.json;
      if (path.endsWith('/installations/test-installation')) {
        response.write(
          jsonEncode({
            'installation': {
              'installationId': 'test-installation',
              'displayName': 'Test chat',
              'organizationName': 'Test shop',
              'privacyNoticeUrl': 'https://example.test/privacy',
              'intro': {
                'greeting': 'Hello',
                'heading': 'How can we help?',
                'description': 'Send us a message.',
              },
              'primaryColor': '#ff5f93',
              'identityFields': <String>[],
            },
          }),
        );
      } else if (path.endsWith('/sessions/current')) {
        staleRequestStarted.complete();
        await releaseStaleRequest.future;
        response.statusCode = 404;
        response.write(
          jsonEncode({
            'error': {'message': 'Expired'},
          }),
        );
      } else if (path.endsWith('/sessions') && request.method == 'POST') {
        sessionCreates++;
        response.write(
          jsonEncode({
            'session': {
              'chatId': 'new-chat',
              'sessionToken': 'new-token',
              'identityProvided': false,
            },
          }),
        );
      }
      await response.close();
    });
    final baseUrl = Uri.parse('http://127.0.0.1:${server.port}');
    final key = 'cocoly_chat_sessions:${baseUrl.origin}:ios:test-installation';
    final store = _MemoryStore();
    final refreshing = CocolyRemoteChatDataSource(
      baseUrl: baseUrl,
      sessionStore: store,
    );
    final creating = CocolyRemoteChatDataSource(
      baseUrl: baseUrl,
      sessionStore: store,
    );
    addTearDown(refreshing.close);
    addTearDown(creating.close);
    await refreshing.load('test-installation');
    await store.write(key, ['expired-token']);

    final refresh = refreshing.refresh('test-installation');
    await staleRequestStarted.future.timeout(const Duration(seconds: 3));
    final create = creating.createConversation('test-installation');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sessionCreates, 0);
    releaseStaleRequest.complete();
    await refresh;
    expect((await create).id, 'new-chat');
    expect(await store.read(key), ['new-token']);
  });

  test('message retry reuses a completed attachment upload', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var uploads = 0;
    var uploadedBytes = 0;
    int? uploadLength;
    var sends = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final response = request.response;
      response.headers.contentType = ContentType.json;
      final path = request.uri.path;
      if (path.endsWith('/sessions') && request.method == 'POST') {
        response.write(
          jsonEncode({
            'session': {
              'chatId': 'chat-1',
              'sessionToken': 'opaque-token',
              'identityProvided': false,
            },
          }),
        );
      } else if (path.endsWith('/attachments')) {
        uploadLength = request.contentLength;
        uploadedBytes = await request.fold<int>(
          0,
          (total, chunk) => total + chunk.length,
        );
        uploads++;
        response.write(
          jsonEncode({
            'attachment': {'attachmentId': 'uploaded-once'},
          }),
        );
      } else if (path.endsWith('/messages')) {
        final body =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        expect(body['attachmentId'], 'uploaded-once');
        expect(body['idempotencyKey'], 'stable-message-id');
        sends++;
        if (sends == 1) {
          response.statusCode = 503;
          response.write(
            jsonEncode({
              'error': {'message': 'Unavailable'},
            }),
          );
        } else {
          response.write(
            jsonEncode({
              'message': {
                'messageId': 'message-1',
                'clientMessageId': 'stable-message-id',
                'direction': 'inbound',
                'createdAt': 1700000000000,
                'content': {'text': 'See attached'},
              },
            }),
          );
        }
      }
      await response.close();
    });
    final temporary = await Directory.systemTemp.createTemp('cocoly-retry-');
    addTearDown(() => temporary.delete(recursive: true));
    final file = File('${temporary.path}/guide.txt');
    await file.writeAsString('Guide');
    final source = CocolyRemoteChatDataSource(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}'),
      sessionStore: _MemoryStore(),
    );
    addTearDown(source.close);
    final conversation = await source.createConversation('test-installation');
    final attachment = CocolyChatAttachment(
      name: 'guide.txt',
      size: 5,
      kind: CocolyAttachmentKind.file,
      localPath: file.path,
    );
    Future<CocolyMessage> send() => source.sendMessage(
      installationId: 'test-installation',
      conversationId: conversation.id,
      clientMessageId: 'stable-message-id',
      text: 'See attached',
      attachment: attachment,
    );
    await expectLater(send(), throwsException);
    await file.delete();
    expect((await send()).id, 'stable-message-id');
    expect(uploads, 1);
    expect(uploadLength, 5);
    expect(uploadedBytes, 5);
    expect(sends, 2);
    await expectLater(
      source.sendMessage(
        installationId: 'test-installation',
        conversationId: conversation.id,
        clientMessageId: 'missing-file-message',
        text: 'See attached',
        attachment: attachment,
      ),
      throwsA(
        isA<CocolyChatException>().having(
          (error) => error.message,
          'message',
          'This file is unavailable. Choose another file.',
        ),
      ),
    );
  });

  test('live event stream parses a scoped incoming call hint', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final connected = Completer<HttpResponse>();
    var displayName = 'Test chat';
    var installationRequests = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final response = request.response;
      final path = request.uri.path;
      if (path.endsWith('/events')) {
        expect(request.headers.value('accept'), 'text/event-stream');
        final input = jsonDecode(await utf8.decoder.bind(request).join());
        expect(input['sessionTokens'], ['opaque-token']);
        response.headers.contentType = ContentType('text', 'event-stream');
        response.headers.chunkedTransferEncoding = true;
        response.write(': connected\n\n');
        await response.flush();
        connected.complete(response);
        await response.done;
        return;
      }
      response.headers.contentType = ContentType.json;
      final body = path.endsWith('/installations/test-installation')
          ? {
              'installation': {
                'installationId': 'test-installation',
                'displayName': displayName,
                'organizationName': 'Test shop',
                'privacyNoticeUrl': 'https://example.test/privacy',
                'intro': {
                  'greeting': 'Hello',
                  'heading': 'How can we help?',
                  'description': 'Send us a message.',
                },
                'primaryColor': '#ff5f93',
                'identityFields': <String>[],
              },
            }
          : path.endsWith('/sessions/current')
          ? {
              'session': {
                'chatId': 'chat-1',
                'updatedAt': 1700000000000,
                'identityProvided': true,
              },
            }
          : <String, Object>{'messages': <Object>[]};
      if (path.endsWith('/installations/test-installation')) {
        installationRequests++;
      }
      response.write(jsonEncode(body));
      await response.close();
    });
    final baseUrl = Uri.parse('http://127.0.0.1:${server.port}');
    final store = _MemoryStore();
    await store.write(
      'cocoly_chat_sessions:${baseUrl.origin}:ios:test-installation',
      ['opaque-token'],
    );
    final source = CocolyRemoteChatDataSource(
      baseUrl: baseUrl,
      sessionStore: store,
    );
    addTearDown(source.close);
    expect(
      (await source.load('test-installation')).conversations.single.id,
      'chat-1',
    );
    final updates = <List<CocolyIncomingCall>>[];
    final displayNames = <String>[];
    final subscription = source.watch('test-installation').listen((snapshot) {
      updates.add(snapshot.incomingCalls ?? const []);
      displayNames.add(snapshot.installation.displayName);
    });
    addTearDown(subscription.cancel);
    final response = await connected.future.timeout(const Duration(seconds: 3));
    Future<void> waitFor(bool Function() predicate) async {
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (!predicate() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(
        predicate(),
        isTrue,
        reason:
            'Incoming snapshots: ${updates.map((calls) => calls.map((call) => call.callId).toList()).toList()}',
      );
    }

    expect(installationRequests, 1);
    displayName = 'Updated chat';
    response.write('event: installation_changed\ndata: {}\n\n');
    response.write(
      'event: incoming_call\ndata: {"chatId":"chat-1","call":{"chatId":"chat-1","callId":"call-1"}}\n\n',
    );
    await response.close();

    await waitFor(() => displayNames.contains('Updated chat'));
    expect(installationRequests, 2);

    await waitFor(
      () =>
          updates.any((calls) => calls.any((call) => call.callId == 'call-1')),
    );
    await subscription.cancel();
  });

  test(
    'scoped events read one history and reconnect with its revision',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final eventRequests = <Map<String, dynamic>>[];
      final messageReads = <String, int>{};
      final secondConnection = Completer<void>();
      server.listen((request) async {
        final response = request.response;
        final path = request.uri.path;
        if (path.endsWith('/events')) {
          final body =
              jsonDecode(await utf8.decoder.bind(request).join())
                  as Map<String, dynamic>;
          eventRequests.add(body);
          response.headers.contentType = ContentType('text', 'event-stream');
          response.headers.chunkedTransferEncoding = true;
          response.write(': connected\n\n');
          await response.flush();
          if (eventRequests.length == 1) {
            response.write(
              'event: changed\ndata: {"chatId":"chat-2","kind":"messages","revision":"r2"}\n\n',
            );
            await response.flush();
            await Future<void>.delayed(const Duration(milliseconds: 150));
            await response.close();
          } else {
            secondConnection.complete();
            await response.done;
          }
          return;
        }
        response.headers.contentType = ContentType.json;
        final token =
            request.headers
                .value('authorization')
                ?.replaceFirst('Bearer ', '') ??
            '';
        final body = path.endsWith('/installations/test-installation')
            ? {
                'installation': {
                  'installationId': 'test-installation',
                  'displayName': 'Test chat',
                  'organizationName': 'Test shop',
                  'privacyNoticeUrl': 'https://example.test/privacy',
                  'intro': {
                    'greeting': 'Hello',
                    'heading': 'Help',
                    'description': 'Message us',
                  },
                },
              }
            : path.endsWith('/sessions/current')
            ? {
                'session': {
                  'chatId': token == 'token-one' ? 'chat-1' : 'chat-2',
                  'updatedAt': 1700000000000,
                },
              }
            : <String, Object>{'messages': <Object>[]};
        if (path.endsWith('/messages')) {
          messageReads[token] = (messageReads[token] ?? 0) + 1;
        }
        response.write(jsonEncode(body));
        await response.close();
      });
      final baseUrl = Uri.parse('http://127.0.0.1:${server.port}');
      final store = _MemoryStore();
      await store.write(
        'cocoly_chat_sessions:${baseUrl.origin}:ios:test-installation',
        ['token-one', 'token-two'],
      );
      final source = CocolyRemoteChatDataSource(
        baseUrl: baseUrl,
        sessionStore: store,
      );
      addTearDown(source.close);
      await source.load('test-installation');
      final updates = <List<CocolyConversation>>[];
      final subscription = source.watch('test-installation').listen((snapshot) {
        updates.add(snapshot.conversations);
      });
      addTearDown(subscription.cancel);
      await secondConnection.future.timeout(const Duration(seconds: 4));
      expect(messageReads, {'token-one': 1, 'token-two': 2});
      expect(eventRequests[1]['revisions'], {'m_chat-2': 'r2'});
      expect(
        updates.last.map((item) => item.id),
        containsAll(['chat-1', 'chat-2']),
      );
      await subscription.cancel();
    },
  );

  test(
    'quiet live stream refreshes installation settings periodically',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      var displayName = 'Original chat';
      var installationRequests = 0;
      final connected = Completer<void>();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final response = request.response;
        final path = request.uri.path;
        if (path.endsWith('/events')) {
          response.headers.contentType = ContentType('text', 'event-stream');
          response.headers.chunkedTransferEncoding = true;
          response.write(': connected\n\n');
          await response.flush();
          connected.complete();
          await response.done;
          return;
        }
        response.headers.contentType = ContentType.json;
        Object body;
        if (path.endsWith('/installations/test-installation')) {
          installationRequests++;
          body = {
            'installation': {
              'installationId': 'test-installation',
              'displayName': displayName,
              'organizationName': 'Test shop',
              'privacyNoticeUrl': 'https://example.test/privacy',
              'intro': {
                'greeting': 'Hello',
                'heading': 'How can we help?',
                'description': 'Send us a message.',
              },
            },
          };
        } else if (path.endsWith('/sessions/current')) {
          body = {
            'session': {
              'chatId': 'chat-1',
              'updatedAt': 1700000000000,
              'identityProvided': true,
            },
          };
        } else {
          body = {'messages': <Object>[]};
        }
        response.write(jsonEncode(body));
        await response.close();
      });
      final baseUrl = Uri.parse('http://127.0.0.1:${server.port}');
      final store = _MemoryStore();
      await store.write(
        'cocoly_chat_sessions:${baseUrl.origin}:ios:test-installation',
        ['opaque-token'],
      );
      final source = CocolyRemoteChatDataSource(
        baseUrl: baseUrl,
        sessionStore: store,
        configurationRefreshInterval: const Duration(milliseconds: 100),
      );
      addTearDown(source.close);
      expect(
        (await source.load('test-installation')).installation.displayName,
        'Original chat',
      );
      final names = <String>[];
      final subscription = source
          .watch('test-installation')
          .listen((snapshot) => names.add(snapshot.installation.displayName));
      addTearDown(subscription.cancel);
      await connected.future.timeout(const Duration(seconds: 3));
      displayName = 'Updated chat';
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (!names.contains('Updated chat') &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(names, contains('Updated chat'));
      expect(installationRequests, greaterThan(1));
      await subscription.cancel();
    },
  );
}
