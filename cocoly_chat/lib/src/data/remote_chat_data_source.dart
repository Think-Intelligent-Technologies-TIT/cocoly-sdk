import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../installation_client.dart';
import '../models/chat_attachment.dart';
import '../models/chat_conversation.dart';
import '../models/chat_message.dart';
import '../models/chat_component.dart';
import '../models/chat_call.dart';
import 'chat_data_source.dart';
import 'native_voice_note_recorder.dart';
import 'visitor_session_store.dart';

/// Native HTTP transport. The host only needs a public installation ID.
class CocolyRemoteChatDataSource extends CocolyChatDataSource {
  CocolyRemoteChatDataSource({
    Uri? baseUrl,
    CocolyVisitorSessionStore? sessionStore,
    HttpClient? httpClient,
    this.refreshInterval = const Duration(seconds: 15),
    this.configurationRefreshInterval = const Duration(minutes: 5),
  }) : baseUrl = baseUrl ?? Uri.parse('https://usecocoly.app'),
       sessionStore = sessionStore ?? const CocolySecureVisitorSessionStore(),
       _httpClient = httpClient ?? HttpClient(),
       _ownsHttpClient = httpClient == null;

  final Uri baseUrl;
  final CocolyVisitorSessionStore sessionStore;
  final HttpClient _httpClient;
  final bool _ownsHttpClient;
  final Duration refreshInterval;
  final Duration configurationRefreshInterval;
  static final Map<String, Future<void>> _sessionOperations = {};
  CocolyInstallation? _installation;
  DateTime? _installationFetchedAt;
  Future<void>? _installationFetching;
  String? _installationFetchingId;
  int _installationFetchGeneration = 0;
  final Map<String, String> _tokensByChat = {};
  final Map<String, CocolyConversation> _cachedConversations = {};
  final Map<String, String> _eventRevisions = {};
  final Map<(String, String), String> _uploadedAttachmentIds = {};

  Future<T> _withSessionLock<T>(String key, Future<T> Function() action) async {
    final previous = _sessionOperations[key];
    final completed = Completer<void>();
    final current = completed.future;
    _sessionOperations[key] = current;
    if (previous != null) await previous;
    try {
      return await action();
    } finally {
      if (identical(_sessionOperations[key], current)) {
        _sessionOperations.remove(key);
      }
      completed.complete();
    }
  }

  String get _platform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => throw const CocolyChatException(
      'Cocoly chat supports iOS and Android.',
    ),
  };

  String _storageKey(String installationId) =>
      'cocoly_chat_sessions:${baseUrl.origin}:$_platform:$installationId';

  Uri _url(String path, [Map<String, String>? query]) => baseUrl.replace(
    path: '${baseUrl.path.replaceFirst(RegExp(r'/$'), '')}/api/v1/mobile$path',
    queryParameters: query,
  );

  Map<String, String> _scope(String installationId) => {
    'installationId': installationId,
    'platform': _platform,
  };

  Future<Map<String, dynamic>> _request(
    String method,
    Uri uri, {
    String? token,
    Map<String, dynamic>? body,
    File? uploadFile,
    int? uploadLength,
    String? fileName,
    String? fileType,
  }) async {
    try {
      final request = await _httpClient
          .openUrl(method, uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (uploadFile != null) {
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/octet-stream',
        );
        request.headers.set(
          'x-file-name',
          Uri.encodeComponent(fileName ?? 'File'),
        );
        request.headers.set(
          'x-file-type',
          fileType ?? 'application/octet-stream',
        );
        request.contentLength = uploadLength!;
        await request
            .addStream(uploadFile.openRead())
            .timeout(const Duration(minutes: 2));
      } else if (body != null) {
        request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CocolyChatException(switch (response.statusCode) {
          401 || 403 || 404 => 'This conversation is no longer available.',
          429 => 'Too many requests. Please try again shortly.',
          _ => 'Cocoly chat is unavailable. Please try again.',
        }, statusCode: response.statusCode);
      }
      if (text.isEmpty) return const {};
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid response.');
      }
      return decoded;
    } on CocolyChatException {
      rethrow;
    } catch (_) {
      throw const CocolyChatException('Could not connect to Cocoly chat.');
    }
  }

  @override
  Future<CocolyChatSnapshot> load(String installationId) async {
    await _fetchInstallation(installationId);
    return _snapshot(installationId);
  }

  @override
  Future<CocolyChatSnapshot> refresh(
    String installationId, {
    bool forceConfiguration = false,
  }) async {
    final nextChange = _installation?.supportAvailability?.nextChangeAt;
    final fetchedAt = _installationFetchedAt;
    if (_installation?.installationId != installationId ||
        forceConfiguration ||
        fetchedAt == null ||
        DateTime.now().difference(fetchedAt) >= const Duration(minutes: 5) ||
        (nextChange != null &&
            fetchedAt.isBefore(nextChange) &&
            !DateTime.now().isBefore(nextChange))) {
      await _fetchInstallation(installationId);
    }
    return _snapshot(installationId);
  }

  Future<void> _fetchInstallation(String installationId) async {
    final current = _installationFetching;
    if (current != null && _installationFetchingId == installationId) {
      return current;
    }
    final generation = ++_installationFetchGeneration;
    final fetching = () async {
      final installation = await CocolyChatClient(
        installationId: installationId,
        baseUrl: baseUrl,
        httpClient: _httpClient,
      ).fetchInstallation();
      if (generation == _installationFetchGeneration) {
        _installation = installation;
        _installationFetchedAt = DateTime.now();
      }
    }();
    _installationFetching = fetching;
    _installationFetchingId = installationId;
    try {
      await fetching;
    } finally {
      if (identical(_installationFetching, fetching)) {
        _installationFetching = null;
        _installationFetchingId = null;
      }
    }
  }

  Future<CocolyChatSnapshot> _snapshot(String installationId) =>
      _withSessionLock(
        _storageKey(installationId),
        () => _snapshotLocked(installationId),
      );

  Future<CocolyChatSnapshot> _snapshotLocked(String installationId) async {
    final installation = _installation;
    if (installation == null || installation.installationId != installationId) {
      throw const CocolyChatException('Chat has not loaded yet.');
    }
    final key = _storageKey(installationId);
    final tokens = await sessionStore.read(key);
    final validTokens = <String>[];
    final conversations = <CocolyConversation>[];
    final restoredTokensByChat = <String, String>{};
    for (final token in tokens) {
      try {
        final current = await _request(
          'GET',
          _url('/sessions/current', _scope(installationId)),
          token: token,
        );
        final session = current['session'] as Map<String, dynamic>;
        final chatId = session['chatId'] as String;
        final history = await _readMessages(installationId, token);
        validTokens.add(token);
        restoredTokensByChat[chatId] = token;
        conversations.add(_conversationFromSession(session, history));
      } on CocolyChatException catch (error) {
        if (error.statusCode != 401 &&
            error.statusCode != 403 &&
            error.statusCode != 404) {
          rethrow;
        }
      }
    }
    if (validTokens.length != tokens.length) {
      await sessionStore.write(key, validTokens);
    }
    _tokensByChat
      ..clear()
      ..addAll(restoredTokensByChat);
    _cachedConversations
      ..clear()
      ..addEntries(
        conversations.map(
          (conversation) => MapEntry(conversation.id, conversation),
        ),
      );
    _eventRevisions.removeWhere(
      (key, _) => !_tokensByChat.keys.any((chatId) => key.endsWith('_$chatId')),
    );
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return CocolyChatSnapshot(
      installation: installation,
      conversations: conversations,
    );
  }

  CocolyConversation _conversationFromSession(
    Map<String, dynamic> session,
    ({List<CocolyMessage> messages, List<CocolyTeammateJoin> teammateJoins})
    history,
  ) {
    final chatId = session['chatId'] as String;
    final messages = history.messages;
    final last = messages.isEmpty ? null : messages.last;
    return CocolyConversation(
      id: chatId,
      updatedAt:
          last?.createdAt ?? _date(session['updatedAt']) ?? DateTime.now(),
      lastMessagePreview: last?.text.isNotEmpty == true
          ? last!.text
          : last?.attachment?.previewLabel,
      unreadCount: messages
          .where(
            (message) =>
                !message.fromVisitor &&
                message.status != CocolyMessageStatus.read,
          )
          .length,
      messages: messages,
      teammateJoins: history.teammateJoins,
      identityProvided: session['identityProvided'] == true,
      visitorName: session['visitorName'] as String?,
      typingNames: (session['typingNames'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      participants:
          (session['participantDetails'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(CocolyTeamMember.fromJson)
              .toList(growable: false),
      participantCount: session['participantCount'] as int? ?? 0,
      chatStatus: session['chatStatus'] == 'closed'
          ? CocolyChatStatus.closed
          : CocolyChatStatus.open,
      controllerType: session['controllerType'] == 'human'
          ? CocolyChatControllerType.human
          : CocolyChatControllerType.agent,
      controllerUpdatedAt: _date(session['controllerUpdatedAt']),
      lastHumanReplyAt: _date(session['lastHumanReplyAt']),
    );
  }

  CocolyChatSnapshot _cachedSnapshot(String installationId) {
    final installation = _installation;
    if (installation == null || installation.installationId != installationId) {
      throw const CocolyChatException('Chat has not loaded yet.');
    }
    final conversations = _cachedConversations.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return CocolyChatSnapshot(
      installation: installation,
      conversations: conversations,
    );
  }

  Future<CocolyChatSnapshot> _refreshConversation(
    String installationId,
    String chatId, {
    required bool readMessages,
  }) => _withSessionLock(_storageKey(installationId), () async {
    final token = _tokensByChat[chatId];
    final previous = _cachedConversations[chatId];
    if (token == null || previous == null) {
      return _cachedSnapshot(installationId);
    }
    try {
      final current = await _request(
        'GET',
        _url('/sessions/current', _scope(installationId)),
        token: token,
      );
      final session = current['session'] as Map<String, dynamic>;
      if (session['chatId'] != chatId) {
        throw const FormatException('Session conversation changed.');
      }
      final history = readMessages
          ? await _readMessages(installationId, token)
          : (
              messages: previous.messages,
              teammateJoins: previous.teammateJoins,
            );
      _cachedConversations[chatId] = _conversationFromSession(session, history);
    } on CocolyChatException catch (error) {
      if (error.statusCode != 401 &&
          error.statusCode != 403 &&
          error.statusCode != 404) {
        rethrow;
      }
      _tokensByChat.remove(chatId);
      _cachedConversations.remove(chatId);
      _eventRevisions.removeWhere((key, _) => key.endsWith('_$chatId'));
      await sessionStore.write(
        _storageKey(installationId),
        _tokensByChat.values.toList(),
      );
    }
    return _cachedSnapshot(installationId);
  });

  Future<
    ({List<CocolyMessage> messages, List<CocolyTeammateJoin> teammateJoins})
  >
  _readMessages(String installationId, String token) async {
    final result = await _request(
      'GET',
      _url('/messages', _scope(installationId)),
      token: token,
    );
    final agentAvatars =
        result['agentAvatars'] as Map<String, dynamic>? ?? const {};
    final messages = (result['messages'] as List<dynamic>? ?? const [])
        .map(
          (value) => _message(
            value as Map<String, dynamic>,
            agentAvatars: agentAvatars,
          ),
        )
        .toList(growable: false);
    final teammateJoins =
        (result['teammateJoins'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(
              (value) => CocolyTeammateJoin(
                eventId: value['eventId'] as String,
                name: value['name'] as String,
                avatarUrl: value['avatarUrl'] as String?,
                createdAt: _date(value['createdAt']) ?? DateTime.now(),
              ),
            )
            .toList(growable: false);
    return (messages: messages, teammateJoins: teammateJoins);
  }

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) => _withSessionLock(
    _storageKey(installationId),
    () => _createConversationLocked(
      installationId,
      previousConversationId: previousConversationId,
    ),
  );

  Future<CocolyConversation> _createConversationLocked(
    String installationId, {
    String? previousConversationId,
  }) async {
    final result = await _request(
      'POST',
      _url('/sessions'),
      token: previousConversationId == null
          ? null
          : _tokensByChat[previousConversationId],
      body: _scope(installationId),
    );
    final session = result['session'] as Map<String, dynamic>;
    final token = session['sessionToken'] as String;
    final chatId = session['chatId'] as String;
    final key = _storageKey(installationId);
    final tokens = await sessionStore.read(key);
    await sessionStore.write(key, [...tokens, token]);
    _tokensByChat[chatId] = token;
    final conversation = CocolyConversation(
      id: chatId,
      updatedAt: DateTime.now(),
      identityProvided: session['identityProvided'] == true,
      visitorName: session['visitorName'] as String?,
    );
    _cachedConversations[chatId] = conversation;
    return conversation;
  }

  @override
  Future<void> setTyping({
    required String installationId,
    required String conversationId,
    required bool typing,
  }) async {
    final token = _tokensByChat[conversationId];
    if (token == null) return;
    await _request(
      'POST',
      _url('/typing'),
      token: token,
      body: {..._scope(installationId), 'typing': typing},
    );
  }

  @override
  Future<void> keepAlive({
    required String installationId,
    required String conversationId,
  }) async {
    final token = _tokensByChat[conversationId];
    if (token == null) return;
    await _request(
      'POST',
      _url('/presence'),
      token: token,
      body: _scope(installationId),
    );
  }

  /// Call on host-app logout to remove this device's visitor conversations.
  Future<void> revokeSessions(String installationId) => _withSessionLock(
    _storageKey(installationId),
    () => _revokeSessionsLocked(installationId),
  );

  Future<void> _revokeSessionsLocked(String installationId) async {
    final key = _storageKey(installationId);
    final tokens = await sessionStore.read(key);
    await sessionStore.write(key, const []);
    _tokensByChat.clear();
    _cachedConversations.clear();
    _eventRevisions.clear();
    _uploadedAttachmentIds.clear();
    for (final token in tokens) {
      try {
        await _request(
          'DELETE',
          _url('/sessions/current'),
          token: token,
          body: _scope(installationId),
        );
      } on CocolyChatException {
        // Local access is removed even when an expired or offline session cannot be revoked.
      }
    }
  }

  @override
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  }) async {
    final token = _tokensByChat[conversationId];
    if (token == null) {
      throw const CocolyChatException(
        'Conversation is unavailable. Reopen chat.',
      );
    }
    final uploadKey = (token, clientMessageId);
    var attachmentId = attachment == null
        ? null
        : _uploadedAttachmentIds[uploadKey];
    if (attachment != null && attachmentId == null) {
      attachmentId = await _uploadAttachment(installationId, token, attachment);
      _uploadedAttachmentIds[uploadKey] = attachmentId;
      if (_uploadedAttachmentIds.length > 64) {
        _uploadedAttachmentIds.remove(_uploadedAttachmentIds.keys.first);
      }
    }
    late final Map<String, dynamic> result;
    try {
      result = await _request(
        'POST',
        _url('/messages'),
        token: token,
        body: {
          ..._scope(installationId),
          'idempotencyKey': clientMessageId,
          'text': text,
          'attachmentId': ?attachmentId,
          'replyToMessageId': ?replyToMessageId,
          'initialGreetingPathname': ?initialGreetingPathname,
        },
      );
    } on CocolyChatException catch (error) {
      if (error.statusCode case 400 || 401 || 403 || 404) {
        _uploadedAttachmentIds.remove(uploadKey);
      }
      rethrow;
    }
    _uploadedAttachmentIds.remove(uploadKey);
    await discardCocolyRecordedVoice(attachment);
    return _message(result['message'] as Map<String, dynamic>);
  }

  Future<String> _uploadAttachment(
    String installationId,
    String token,
    CocolyChatAttachment attachment,
  ) async {
    final path = attachment.localPath;
    if (path == null || attachment.size > 10 * 1024 * 1024) {
      throw const CocolyChatException('Choose a file smaller than 10 MB.');
    }
    final file = File(path);
    late final int length;
    try {
      length = await file.length();
    } on FileSystemException {
      throw const CocolyChatException(
        'This file is unavailable. Choose another file.',
      );
    }
    if (length == 0 || length > 10 * 1024 * 1024) {
      throw const CocolyChatException('Choose a file smaller than 10 MB.');
    }
    final uploaded = await _request(
      'POST',
      _url('/attachments', _scope(installationId)),
      token: token,
      uploadFile: file,
      uploadLength: length,
      fileName: attachment.name,
      fileType: _fileType(attachment.name),
    );
    return (uploaded['attachment'] as Map<String, dynamic>)['attachmentId']
        as String;
  }

  @override
  Future<CocolyChatComponent> respondToComponent({
    required String installationId,
    required String conversationId,
    required String messageId,
    required CocolyComponentResponse response,
    CocolyChatAttachment? attachment,
  }) async {
    final token = _tokensByChat[conversationId];
    if (token == null) {
      throw const CocolyChatException(
        'Conversation is unavailable. Reopen chat.',
      );
    }
    final attachmentId = attachment == null
        ? response.attachmentId
        : await _uploadAttachment(installationId, token, attachment);
    final body = {...response.toJson(), 'attachmentId': ?attachmentId};
    final result = await _request(
      'POST',
      _url('/messages/${Uri.encodeComponent(messageId)}/component'),
      token: token,
      body: {..._scope(installationId), 'response': body},
    );
    return CocolyChatComponent.fromJson(
      result['component'] as Map<String, dynamic>,
    );
  }

  @override
  Future<void> markRead(
    String installationId,
    CocolyConversation conversation,
  ) async {
    final token = _tokensByChat[conversation.id];
    if (token == null) return;
    for (final message in conversation.messages) {
      if (message.fromVisitor || message.status == CocolyMessageStatus.read) {
        continue;
      }
      await _request(
        'POST',
        _url('/messages/${Uri.encodeComponent(message.id)}/ack'),
        token: token,
        body: {..._scope(installationId), 'status': 'read'},
      );
    }
  }

  @override
  Future<Uint8List> downloadAttachment({
    required String installationId,
    required String conversationId,
    required String messageId,
  }) async {
    final token = _tokensByChat[conversationId];
    if (token == null) {
      throw const CocolyChatException(
        'Conversation is unavailable. Reopen chat.',
      );
    }
    try {
      final request = await _httpClient
          .getUrl(
            _url(
              '/messages/${Uri.encodeComponent(messageId)}/attachment',
              _scope(installationId),
            ),
          )
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != 200) {
        await response.drain<void>();
        throw const CocolyChatException('Attachment is unavailable.');
      }
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        buffer.add(chunk);
        if (buffer.length > 10 * 1024 * 1024) {
          throw const CocolyChatException('Attachment is too large.');
        }
      }
      return buffer.takeBytes();
    } on CocolyChatException {
      rethrow;
    } catch (_) {
      throw const CocolyChatException('Could not download this attachment.');
    }
  }

  String _tokenForCall(String conversationId) {
    final token = _tokensByChat[conversationId];
    if (token == null) {
      throw const CocolyChatException(
        'Conversation is unavailable. Reopen chat.',
      );
    }
    return token;
  }

  @override
  Future<CocolyChatCall> startCall({
    required String installationId,
    required String conversationId,
  }) async {
    final result = await _request(
      'POST',
      _url('/calls'),
      token: _tokenForCall(conversationId),
      body: _scope(installationId),
    );
    return CocolyChatCall.fromJson(result);
  }

  @override
  Future<CocolyChatCall?> currentCall({
    required String installationId,
    required String conversationId,
  }) async {
    final result = await _request(
      'GET',
      _url('/calls/current', _scope(installationId)),
      token: _tokenForCall(conversationId),
    );
    final call = result['call'];
    return call is Map<String, dynamic> ? CocolyChatCall.fromJson(call) : null;
  }

  @override
  Future<CocolyChatCall> getCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) async {
    final result = await _request(
      'GET',
      _url('/calls/${Uri.encodeComponent(callId)}', _scope(installationId)),
      token: _tokenForCall(conversationId),
    );
    return CocolyChatCall.fromJson(result);
  }

  @override
  Future<CocolyChatCall> answerCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) async {
    final result = await _request(
      'POST',
      _url('/calls/${Uri.encodeComponent(callId)}/answer'),
      token: _tokenForCall(conversationId),
      body: _scope(installationId),
    );
    return CocolyChatCall.fromJson(result);
  }

  @override
  Future<CocolyCallMedia> callMedia({
    required String installationId,
    required String conversationId,
    required String callId,
  }) async {
    final result = await _request(
      'GET',
      _url(
        '/calls/${Uri.encodeComponent(callId)}/media',
        _scope(installationId),
      ),
      token: _tokenForCall(conversationId),
    );
    return CocolyCallMedia.fromJson(result);
  }

  @override
  Future<CocolyChatCall> endCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) async {
    final result = await _request(
      'POST',
      _url('/calls/${Uri.encodeComponent(callId)}/end'),
      token: _tokenForCall(conversationId),
      body: _scope(installationId),
    );
    return CocolyChatCall.fromJson(result);
  }

  @override
  Future<void> updateIdentity({
    required String installationId,
    required String conversationId,
    String? name,
    String? email,
    String? phoneNumber,
  }) async {
    final token = _tokensByChat[conversationId];
    if (token == null) {
      throw const CocolyChatException(
        'Conversation is unavailable. Reopen chat.',
      );
    }
    try {
      await _request(
        'PATCH',
        _url('/identity'),
        token: token,
        body: {
          ..._scope(installationId),
          'name': ?name,
          'email': ?email,
          'phoneNumber': ?phoneNumber,
        },
      );
    } on CocolyChatException catch (error) {
      if (error.statusCode == 400) {
        throw const CocolyChatException(
          'Check your contact details and try again.',
        );
      }
      rethrow;
    }
  }

  @override
  Stream<CocolyChatSnapshot> watch(String installationId) {
    var cancelled = false;
    return Stream<CocolyChatSnapshot>.multi((controller) {
      HttpClientRequest? request;
      StreamSubscription<String>? lines;
      Completer<void>? connection;
      Timer? configurationRefresh;
      bool refreshing = false;
      bool dirty = false;
      bool dirtyConfiguration = false;
      final incomingCalls = <String, CocolyIncomingCall>{};
      final pendingRevisions = <String, String>{};

      void emit(CocolyChatSnapshot snapshot) {
        if (cancelled) return;
        final conversationIds = snapshot.conversations
            .map((item) => item.id)
            .toSet();
        incomingCalls.removeWhere(
          (chatId, _) => !conversationIds.contains(chatId),
        );
        controller.add(
          CocolyChatSnapshot(
            installation: snapshot.installation,
            conversations: snapshot.conversations,
            incomingCalls: incomingCalls.values.toList(growable: false),
          ),
        );
      }

      Future<void> refreshConfiguration() async {
        try {
          await _fetchInstallation(installationId);
          emit(_cachedSnapshot(installationId));
        } catch (error, stack) {
          if (!cancelled) controller.addError(error, stack);
        }
      }

      Future<void> refreshChanged(
        String chatId,
        String kind,
        String revision,
      ) async {
        if (!_tokensByChat.containsKey(chatId)) return;
        final prefix = switch (kind) {
          'messages' => 'm',
          'session' => 's',
          'typing' => 't',
          'identity' => 'i',
          _ => null,
        };
        if (prefix == null) return;
        final key = '${prefix}_$chatId';
        if (_eventRevisions[key] == revision ||
            pendingRevisions[key] == revision) {
          return;
        }
        pendingRevisions[key] = revision;
        try {
          emit(
            await _refreshConversation(
              installationId,
              chatId,
              readMessages: kind == 'messages',
            ),
          );
          _eventRevisions[key] = revision;
        } catch (error, stack) {
          if (!cancelled) controller.addError(error, stack);
        } finally {
          if (pendingRevisions[key] == revision) pendingRevisions.remove(key);
        }
      }

      Future<void> refresh({bool configurationChanged = false}) async {
        dirtyConfiguration = dirtyConfiguration || configurationChanged;
        if (refreshing) {
          dirty = true;
          return;
        }
        refreshing = true;
        do {
          dirty = false;
          final forceConfiguration = dirtyConfiguration;
          dirtyConfiguration = false;
          try {
            final snapshot = await this.refresh(
              installationId,
              forceConfiguration: forceConfiguration,
            );
            emit(snapshot);
          } catch (error, stack) {
            if (!cancelled) controller.addError(error, stack);
          }
        } while (dirty && !cancelled);
        refreshing = false;
      }

      Future<void> run() async {
        while (!cancelled) {
          final tokens = _tokensByChat.values.toSet().toList(growable: false);
          // startConversation restarts this watcher when the first session exists.
          if (tokens.isEmpty) {
            configurationRefresh?.cancel();
            return;
          }
          configurationRefresh ??= Timer.periodic(
            configurationRefreshInterval,
            (_) => unawaited(refreshConfiguration()),
          );
          if (tokens.length > 32) {
            await Future<void>.delayed(refreshInterval);
            if (!cancelled) await refresh();
            continue;
          }
          try {
            request = await _httpClient
                .postUrl(_url('/events'))
                .timeout(const Duration(seconds: 10));
            request!.headers.set(
              HttpHeaders.contentTypeHeader,
              'application/json',
            );
            request!.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
            request!.add(
              utf8.encode(
                jsonEncode({
                  ..._scope(installationId),
                  'sessionTokens': tokens,
                  'revisions': _eventRevisions,
                }),
              ),
            );
            final response = await request!.close().timeout(
              const Duration(seconds: 10),
            );
            request = null;
            if (response.statusCode != 200) {
              await response.drain<void>();
              throw const CocolyChatException('Live updates are unavailable.');
            }
            final done = Completer<void>();
            connection = done;
            var event = '';
            var data = '';
            lines = response
                .transform(utf8.decoder)
                .transform(const LineSplitter())
                .listen(
                  (line) {
                    if (line.startsWith('event:')) {
                      event = line.substring(6).trim();
                    } else if (line.startsWith('data:')) {
                      data = line.substring(5).trim();
                    } else if (line.isEmpty) {
                      if (event == 'changed') {
                        try {
                          final update =
                              jsonDecode(data) as Map<String, dynamic>;
                          final chatId = update['chatId'];
                          final kind = update['kind'];
                          final revision = update['revision'];
                          if (chatId is String &&
                              kind is String &&
                              revision is String) {
                            unawaited(refreshChanged(chatId, kind, revision));
                          }
                        } catch (_) {
                          // Ignore a malformed hint; the next explicit refresh remains available.
                        }
                      } else if (event == 'installation_changed') {
                        unawaited(refreshConfiguration());
                      } else if (event == 'incoming_call') {
                        try {
                          final update =
                              jsonDecode(data) as Map<String, dynamic>;
                          final chatId = update['chatId'];
                          final call = update['call'];
                          if (chatId is String) {
                            if (call is Map<String, dynamic> &&
                                call['chatId'] == chatId &&
                                call['callId'] is String) {
                              incomingCalls[chatId] = CocolyIncomingCall(
                                chatId: chatId,
                                callId: call['callId'] as String,
                              );
                            } else {
                              incomingCalls.remove(chatId);
                            }
                            emit(_cachedSnapshot(installationId));
                          }
                        } catch (_) {
                          // Ignore a malformed call hint; authenticated REST remains authoritative.
                        }
                      }
                      event = '';
                      data = '';
                    }
                  },
                  onError: (Object _) {
                    if (!done.isCompleted) done.complete();
                  },
                  onDone: () {
                    if (!done.isCompleted) done.complete();
                  },
                  cancelOnError: true,
                );
            await done.future.timeout(const Duration(seconds: 65));
          } catch (_) {
            if (!cancelled) {
              await Future<void>.delayed(refreshInterval);
              if (!cancelled) await refresh();
            }
          } finally {
            await lines?.cancel();
            lines = null;
            connection = null;
          }
          if (!cancelled) {
            await Future<void>.delayed(const Duration(seconds: 1));
          }
        }
      }

      unawaited(run());
      controller.onCancel = () async {
        cancelled = true;
        configurationRefresh?.cancel();
        try {
          request?.abort();
        } catch (_) {
          /* Already sent. */
        }
        await lines?.cancel();
        final done = connection;
        if (done != null && !done.isCompleted) done.complete();
      };
    });
  }

  void close() {
    _uploadedAttachmentIds.clear();
    if (_ownsHttpClient) _httpClient.close();
  }

  static DateTime? _date(Object? value) =>
      value is num ? DateTime.fromMillisecondsSinceEpoch(value.toInt()) : null;

  static CocolyMessage _message(
    Map<String, dynamic> json, {
    Map<String, dynamic> agentAvatars = const {},
  }) {
    final content = json['content'] as Map<String, dynamic>? ?? const {};
    final attachment = content['attachment'] as Map<String, dynamic>?;
    final name = attachment?['name'] as String?;
    final contentType = attachment?['contentType'] as String? ?? '';
    final booking = content['bookingCard'] as Map<String, dynamic>?;
    final component = content['component'] as Map<String, dynamic>?;
    return CocolyMessage(
      id: json['clientMessageId'] as String? ?? json['messageId'] as String,
      serverId: json['messageId'] as String?,
      text: content['text'] as String? ?? '',
      direction: json['direction'] == 'outbound'
          ? CocolyMessageDirection.team
          : CocolyMessageDirection.visitor,
      createdAt: _date(json['createdAt']) ?? DateTime.now(),
      attachment: name == null
          ? null
          : CocolyChatAttachment(
              name: name,
              size: (attachment?['size'] as num?)?.toInt() ?? 0,
              contentType: contentType,
              kind: contentType.startsWith('image/')
                  ? CocolyAttachmentKind.image
                  : contentType.startsWith('audio/')
                  ? CocolyAttachmentKind.audio
                  : contentType.startsWith('video/')
                  ? CocolyAttachmentKind.video
                  : contentType == 'application/pdf'
                  ? CocolyAttachmentKind.pdf
                  : CocolyAttachmentKind.file,
            ),
      replyToMessageId: json['replyToMessageId'] as String?,
      senderName: json['senderName'] as String?,
      senderAgentId: json['senderAgentId'] as String?,
      senderAvatar:
          json['memberAvatar'] as String? ??
          agentAvatars[json['senderAgentId']] as String?,
      bookingCard: booking == null
          ? null
          : CocolyBookingCard(
              title: booking['title'] as String? ?? '',
              durationMinutes:
                  (booking['durationMinutes'] as num?)?.toInt() ?? 0,
              url: booking['url'] as String? ?? '',
            ),
      component: component == null
          ? null
          : CocolyChatComponent.fromJson(component),
      status: switch (json['status']) {
        'opened' => CocolyMessageStatus.opened,
        'read' => CocolyMessageStatus.read,
        'delivered' => CocolyMessageStatus.delivered,
        _ => CocolyMessageStatus.sent,
      },
    );
  }

  static String _fileType(String name) =>
      switch (name.split('.').last.toLowerCase()) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'gif' => 'image/gif',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        'pdf' => 'application/pdf',
        'txt' => 'text/plain',
        'csv' => 'text/csv',
        'mp3' => 'audio/mpeg',
        'm4a' => 'audio/mp4',
        'mp4' => 'video/mp4',
        _ => 'application/octet-stream',
      };
}
