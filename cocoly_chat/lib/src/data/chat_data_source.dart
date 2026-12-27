import 'dart:typed_data';

import '../installation_client.dart';
import '../models/chat_attachment.dart';
import '../models/chat_conversation.dart';
import '../models/chat_message.dart';
import '../models/chat_component.dart';
import '../models/chat_call.dart';

/// The installation and visitor conversations currently visible to this SDK.
class CocolyChatSnapshot {
  const CocolyChatSnapshot({
    required this.installation,
    this.conversations = const [],
    this.incomingCalls,
  });

  final CocolyInstallation installation;
  final List<CocolyConversation> conversations;

  /// Null means this snapshot does not update call hints.
  final List<CocolyIncomingCall>? incomingCalls;
}

/// Backend boundary used by the Flutter experience and its example app.
abstract class CocolyChatDataSource {
  Future<CocolyChatSnapshot> load(String installationId);

  /// Refreshes existing sessions without restarting the installation setup.
  Future<CocolyChatSnapshot> refresh(String installationId) =>
      load(installationId);

  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  });

  /// Returns a message whose ID equals [clientMessageId].
  /// This makes retries and optimistic bubbles reconcile without duplicates.
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  });

  Stream<CocolyChatSnapshot> watch(String installationId) =>
      const Stream.empty();

  Future<void> markRead(
    String installationId,
    CocolyConversation conversation,
  ) async {}

  Future<void> setTyping({
    required String installationId,
    required String conversationId,
    required bool typing,
  }) async {}

  Future<void> keepAlive({
    required String installationId,
    required String conversationId,
  }) async {}

  Future<Uint8List> downloadAttachment({
    required String installationId,
    required String conversationId,
    required String messageId,
  }) => throw const CocolyChatException('Attachment is unavailable.');

  Future<CocolyChatCall> startCall({
    required String installationId,
    required String conversationId,
  }) => throw const CocolyChatException('Voice calling is unavailable.');

  Future<CocolyChatCall?> currentCall({
    required String installationId,
    required String conversationId,
  }) => throw const CocolyChatException('Voice calling is unavailable.');

  Future<CocolyChatCall> getCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) => throw const CocolyChatException('Voice calling is unavailable.');

  Future<CocolyChatCall> answerCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) => throw const CocolyChatException('Voice calling is unavailable.');

  Future<CocolyCallMedia> callMedia({
    required String installationId,
    required String conversationId,
    required String callId,
  }) => throw const CocolyChatException('Voice calling is unavailable.');

  Future<CocolyChatCall> endCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) => throw const CocolyChatException('Voice calling is unavailable.');

  Future<void> updateIdentity({
    required String installationId,
    required String conversationId,
    String? name,
    String? email,
    String? phoneNumber,
  }) => throw const CocolyChatException('Contact details are unavailable.');

  Future<CocolyChatComponent> respondToComponent({
    required String installationId,
    required String conversationId,
    required String messageId,
    required CocolyComponentResponse response,
    CocolyChatAttachment? attachment,
  }) => throw const CocolyChatException('This request is unavailable.');
}
