import 'dart:async';

import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat/src/state/chat_controller.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/example_data_source.dart';

class _FlakySource extends ExampleChatDataSource {
  bool failNext = true;
  final sentIds = <String>[];

  @override
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  }) {
    sentIds.add(clientMessageId);
    if (failNext) {
      failNext = false;
      throw const CocolyChatException('Temporary send failure');
    }
    return super.sendMessage(
      installationId: installationId,
      conversationId: conversationId,
      clientMessageId: clientMessageId,
      text: text,
      attachment: attachment,
      replyToMessageId: replyToMessageId,
      initialGreetingPathname: initialGreetingPathname,
    );
  }
}

class _TypingSource extends ExampleChatDataSource {
  final states = <bool>[];

  @override
  Future<void> setTyping({
    required String installationId,
    required String conversationId,
    required bool typing,
  }) async {
    states.add(typing);
  }
}

class _CountingSource extends ExampleChatDataSource {
  int created = 0;
  String? previousConversationId;

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) {
    created++;
    this.previousConversationId = previousConversationId;
    return super.createConversation(
      installationId,
      previousConversationId: previousConversationId,
    );
  }
}

class _FlakyCreateSource extends _CountingSource {
  bool failNext = true;

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) {
    if (failNext) {
      failNext = false;
      throw const CocolyChatException('Temporary session failure');
    }
    return super.createConversation(
      installationId,
      previousConversationId: previousConversationId,
    );
  }
}

class _DelayedCreateSource extends _CountingSource {
  final gate = Completer<void>();

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) async {
    await gate.future;
    return super.createConversation(
      installationId,
      previousConversationId: previousConversationId,
    );
  }
}

class _ContinuingSource extends _CountingSource {
  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) async {
    final created = await super.createConversation(
      installationId,
      previousConversationId: previousConversationId,
    );
    return created.copyWith(identityProvided: previousConversationId != null);
  }
}

class _GreetingSource extends ExampleChatDataSource {
  _GreetingSource() : super(showInvitationPreview: true);

  String? sentGreetingPathname;
  String? sentReplyId;

  @override
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  }) {
    sentGreetingPathname = initialGreetingPathname;
    sentReplyId = replyToMessageId;
    return super.sendMessage(
      installationId: installationId,
      conversationId: conversationId,
      clientMessageId: clientMessageId,
      text: text,
      attachment: attachment,
      replyToMessageId: replyToMessageId,
      initialGreetingPathname: initialGreetingPathname,
    );
  }
}

class _ClosedSource extends ExampleChatDataSource {
  _ClosedSource() : super(showBookingPreview: true);

  int sends = 0;

  @override
  Future<CocolyChatSnapshot> load(String installationId) async {
    final snapshot = await super.load(installationId);
    return CocolyChatSnapshot(
      installation: snapshot.installation,
      conversations: [
        for (final conversation in snapshot.conversations)
          conversation.copyWith(chatStatus: CocolyChatStatus.closed),
      ],
    );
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
  }) {
    sends++;
    return super.sendMessage(
      installationId: installationId,
      conversationId: conversationId,
      clientMessageId: clientMessageId,
      text: text,
      attachment: attachment,
      replyToMessageId: replyToMessageId,
      initialGreetingPathname: initialGreetingPathname,
    );
  }
}

void main() {
  test(
    'composer text and attachment follow the correct conversation',
    () async {
      final source = _CountingSource();
      final controller = CocolyChatController(
        installationId: 'example-installation',
        dataSource: source,
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.startConversation();
      const attachment = CocolyChatAttachment(
        name: 'guide.pdf',
        size: 24,
        kind: CocolyAttachmentKind.file,
        localPath: '/tmp/guide.pdf',
      );
      controller.draftChanged('Question about the guide');
      controller.attachmentChanged(attachment);
      final remote = await controller.ensureSelectedConversation();
      expect(remote, isNotNull);
      expect(controller.composerText(remote!.id), 'Question about the guide');
      expect(controller.composerAttachment(remote.id), same(attachment));

      await controller.startConversation();
      final newDraftId = controller.selectedConversationId!;
      expect(controller.composerText(newDraftId), isEmpty);
      expect(controller.composerAttachment(newDraftId), isNull);
      controller.selectConversation(remote.id);
      expect(controller.composerText(remote.id), 'Question about the guide');
      expect(controller.composerAttachment(remote.id), same(attachment));
      controller.clearComposerDraft(remote.id);
      expect(controller.composerText(remote.id), isEmpty);
      expect(controller.composerAttachment(remote.id), isNull);
    },
  );

  test(
    'empty drafts stay local and reuse one server session on send',
    () async {
      final source = _CountingSource();
      final controller = CocolyChatController(
        installationId: 'example-installation',
        dataSource: source,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(await controller.startConversation(), isTrue);
      final draftId = controller.selectedConversationId;
      expect(source.created, 0);
      await controller.refresh();
      expect(controller.selectedConversationId, draftId);
      expect(await controller.startConversation(), isTrue);
      expect(controller.conversations, hasLength(1));
      expect(source.created, 0);
      await controller.send('Hello');
      expect(source.created, 1);
      expect(controller.selectedConversationId, isNot(draftId));
      expect(controller.selectedConversation!.messages.single.text, 'Hello');
    },
  );

  test('a draft retries after session creation fails', () async {
    final source = _FlakyCreateSource();
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.startConversation();
    await controller.send('Hello');
    final failed = controller.selectedConversation!.messages.single;
    expect(failed.status, CocolyMessageStatus.failed);
    expect(source.created, 0);
    await controller.retry(failed.id);
    expect(source.created, 1);
    expect(
      controller.selectedConversation!.messages.single.status,
      CocolyMessageStatus.sent,
    );
  });

  test('concurrent sends create only one session for a draft', () async {
    final source = _DelayedCreateSource();
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.startConversation();
    final first = controller.send('One');
    final second = controller.send('Two');
    expect(source.created, 0);
    source.gate.complete();
    await Future.wait([first, second]);
    expect(source.created, 1);
    expect(controller.selectedConversation!.messages, hasLength(2));
  });

  test(
    'a new draft carries consented identity through the prior session',
    () async {
      final source = _ContinuingSource();
      final controller = CocolyChatController(
        installationId: 'example-installation',
        dataSource: source,
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.startConversation();
      await controller.shareIdentity(email: 'visitor@example.test');
      final priorId = controller.selectedConversationId;
      expect(priorId, isNotNull);
      await controller.startConversation();
      expect(controller.selectedConversationIsDraft, isTrue);
      expect(controller.selectedConversation!.identityProvided, isTrue);
      final ready = await controller.ensureSelectedConversation();
      expect(source.previousConversationId, priorId);
      expect(ready?.identityProvided, isTrue);
    },
  );

  test('a restored home chat carries prior consent into a new draft', () async {
    final source = _CountingSource();
    final first = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    await first.load();
    await first.startConversation();
    expect(await first.shareIdentity(email: 'visitor@example.test'), isTrue);
    final priorId = first.selectedConversationId;
    first.dispose();

    final restored = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.selectedConversationId, isNull);
    await restored.startConversation();
    expect(restored.selectedConversation!.identityProvided, isTrue);
    final ready = await restored.ensureSelectedConversation();
    expect(source.previousConversationId, priorId);
    expect(ready?.identityProvided, isTrue);
  });

  test(
    'invitation greeting remains visible until the server returns it',
    () async {
      final source = _GreetingSource();
      final controller = CocolyChatController(
        installationId: 'example-installation',
        dataSource: source,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(
        await controller.startConversation(initialGreetingPathname: '/'),
        isTrue,
      );
      expect(
        controller.selectedConversation!.messages.first.id,
        'initial-greeting',
      );
      expect(
        controller.selectedConversation!.messages.first.serverId,
        'initial-greeting',
      );
      expect(
        controller.selectedConversation!.messages.first.text,
        'Tell us about your team. We can help.',
      );
      await controller.refresh();
      expect(
        controller.selectedConversation!.messages.first.id,
        'initial-greeting',
      );
      await controller.send('Hello', replyToMessageId: 'initial-greeting');
      expect(source.sentGreetingPathname, '/');
      expect(source.sentReplyId, 'initial-greeting');
      expect(controller.selectedConversation!.messages, hasLength(2));
      await controller.refresh();
      expect(
        controller.selectedConversation!.messages.first.id,
        'initial-greeting',
      );
      expect(controller.selectedConversation!.messages.last.text, 'Hello');
    },
  );

  test('closed conversations cannot send another message', () async {
    final source = _ClosedSource();
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);
    await controller.load();
    controller.selectConversation(controller.conversations.single.id);
    final before = controller.selectedConversation!.messages.length;
    await controller.send('Another message');
    expect(source.sends, 0);
    expect(controller.selectedConversation!.messages.length, before);
  });

  test('failed message retries with its original client ID', () async {
    final source = _FlakySource();
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);

    await controller.load();
    expect(controller.loadState, CocolyChatLoadState.ready);
    expect(await controller.startConversation(), isTrue);
    await controller.send('Hello');
    final failed = controller.selectedConversation!.messages.single;
    expect(failed.status, CocolyMessageStatus.failed);
    expect(controller.error, 'Temporary send failure');

    await controller.retry(failed.id);
    final sent = controller.selectedConversation!.messages.single;
    expect(sent.status, CocolyMessageStatus.sent);
    expect(source.sentIds, [failed.id, failed.id]);
    expect(
      (await source.load('example-installation')).conversations.single.messages,
      hasLength(1),
    );
  });

  test('attachment-only message appears in the conversation summary', () async {
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: ExampleChatDataSource(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.startConversation();
    const attachment = CocolyChatAttachment(
      name: 'notes.pdf',
      size: 2048,
      kind: CocolyAttachmentKind.file,
      localPath: '/tmp/notes.pdf',
    );
    await controller.send('', attachment: attachment);
    expect(controller.selectedConversation!.lastMessagePreview, 'PDF');
    expect(
      controller.selectedConversation!.messages.single.attachment,
      attachment,
    );
    expect(
      controller.selectedConversation!.messages.single.status,
      CocolyMessageStatus.sent,
    );
  });

  test('local draft skips typing until a session exists', () async {
    final source = _TypingSource();
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.startConversation();
    controller.draftChanged('Hello');
    controller.draftChanged('Hello there');
    expect(source.states, isEmpty);
    await controller.send('Hello there');
    expect(source.states, isEmpty);
    controller.draftChanged('Follow up');
    controller.draftChanged('Follow up again');
    expect(source.states, [true]);
    await controller.send('Follow up again');
    expect(source.states, [true, false]);
  });
}
