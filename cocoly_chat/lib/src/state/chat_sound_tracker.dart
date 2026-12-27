import '../models/chat_conversation.dart';
import '../models/chat_message.dart';

enum CocolyChatSound { incomingMessage, outgoingMessage }

/// Detects sound-worthy changes without replaying history on open or resume.
class CocolyChatSoundTracker {
  String? _conversationId;
  Map<String, CocolyMessageStatus> _statuses = const {};
  DateTime? _lastIncomingAt;

  void seed(CocolyConversation? conversation) {
    _conversationId = conversation?.id;
    _statuses = {
      for (final message in conversation?.messages ?? const <CocolyMessage>[])
        message.id: message.status,
    };
  }

  Set<CocolyChatSound> observe(
    CocolyConversation? conversation, {
    required bool audible,
    DateTime? now,
  }) {
    if (!audible ||
        conversation == null ||
        conversation.id != _conversationId) {
      seed(conversation);
      return const {};
    }
    final previous = _statuses;
    var incoming = false;
    var outgoing = false;
    for (final message in conversation.messages) {
      final oldStatus = previous[message.id];
      if (oldStatus == null &&
          !message.fromVisitor &&
          message.id != 'initial-greeting') {
        incoming = true;
      }
      if (message.fromVisitor &&
          (oldStatus == CocolyMessageStatus.sending ||
              oldStatus == CocolyMessageStatus.failed) &&
          message.status != CocolyMessageStatus.sending &&
          message.status != CocolyMessageStatus.failed) {
        outgoing = true;
      }
    }
    seed(conversation);
    final sounds = <CocolyChatSound>{};
    if (incoming) {
      final current = now ?? DateTime.now();
      if (_lastIncomingAt == null ||
          current.difference(_lastIncomingAt!) >=
              const Duration(milliseconds: 1500)) {
        _lastIncomingAt = current;
        sounds.add(CocolyChatSound.incomingMessage);
      }
    }
    if (outgoing) sounds.add(CocolyChatSound.outgoingMessage);
    return sounds;
  }
}
