import 'package:cocoly_chat/src/data/remote_chat_data_source.dart';
import 'package:cocoly_chat/src/data/visitor_session_store.dart';
import 'package:cocoly_chat/src/state/chat_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestSessionStore implements CocolyVisitorSessionStore {
  final values = <String, List<String>>{};

  @override
  Future<List<String>> read(String key) async => values[key] ?? const [];

  @override
  Future<void> write(String key, List<String> tokens) async =>
      values[key] = tokens;
}

void main() {
  const baseUrl = String.fromEnvironment('COCOLY_E2E_BASE_URL');
  const installationId = String.fromEnvironment('COCOLY_E2E_INSTALLATION_ID');

  test(
    'Flutter client talks to the mobile API emulator',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final store = _TestSessionStore();
      final source = CocolyRemoteChatDataSource(
        baseUrl: Uri.parse(baseUrl),
        sessionStore: store,
      );
      addTearDown(source.close);

      final initial = await source.load(installationId);
      expect(initial.installation.installationId, installationId);
      expect(initial.conversations, isEmpty);

      final conversation = await source.createConversation(installationId);
      await source.updateIdentity(
        installationId: installationId,
        conversationId: conversation.id,
        email: 'flutter-e2e@example.test',
      );
      final sent = await source.sendMessage(
        installationId: installationId,
        conversationId: conversation.id,
        clientMessageId: 'flutter-e2e-message-123456',
        text: 'Flutter emulator integration check',
      );
      expect(sent.id, 'flutter-e2e-message-123456');

      final reopened = CocolyRemoteChatDataSource(
        baseUrl: Uri.parse(baseUrl),
        sessionStore: store,
      );
      addTearDown(reopened.close);
      final loaded = await reopened.load(installationId);
      expect(loaded.conversations.single.id, conversation.id);
      expect(loaded.conversations.single.identityProvided, isTrue);
      expect(
        loaded.conversations.single.messages.any(
          (message) => message.id == sent.id,
        ),
        isTrue,
      );
      final live = await reopened
          .watch(installationId)
          .first
          .timeout(const Duration(seconds: 10));
      expect(live.conversations.single.id, conversation.id);
      await reopened.revokeSessions(installationId);
      expect((await reopened.load(installationId)).conversations, isEmpty);
    },
    skip: baseUrl.isEmpty || installationId.isEmpty,
  );

  test(
    'an empty Flutter chat draft creates no mobile session',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final store = _TestSessionStore();
      final source = CocolyRemoteChatDataSource(
        baseUrl: Uri.parse(baseUrl),
        sessionStore: store,
      );
      addTearDown(source.close);
      final controller = CocolyChatController(
        installationId: installationId,
        dataSource: source,
        watchUpdates: false,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(await controller.startConversation(), isTrue);
      await controller.refresh();
      expect(store.values.values.expand((tokens) => tokens), isEmpty);
      expect(controller.selectedConversation, isNotNull);
      expect(
        await controller.shareIdentity(email: 'draft-e2e@example.test'),
        isTrue,
      );
      expect(store.values.values.expand((tokens) => tokens), hasLength(1));
      await controller.send('A message from the local draft');
      expect(
        controller.selectedConversation!.messages.last.text,
        'A message from the local draft',
      );
      await source.revokeSessions(installationId);
    },
    skip: baseUrl.isEmpty || installationId.isEmpty,
  );
}
