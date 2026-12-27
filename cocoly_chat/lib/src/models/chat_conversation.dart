import 'chat_message.dart';
import '../installation_client.dart';

enum CocolyChatStatus { open, closed }

enum CocolyChatControllerType { agent, human }

class CocolyTeammateJoin {
  const CocolyTeammateJoin({
    required this.eventId,
    required this.name,
    required this.createdAt,
    this.avatarUrl,
  });

  final String eventId;
  final String name;
  final String? avatarUrl;
  final DateTime createdAt;
}

/// Visitor-facing conversation summary and its currently loaded messages.
class CocolyConversation {
  const CocolyConversation({
    required this.id,
    required this.updatedAt,
    this.title = 'Conversation',
    this.lastMessagePreview,
    this.unreadCount = 0,
    this.messages = const [],
    this.teammateJoins = const [],
    this.identityProvided = false,
    this.visitorName,
    this.typingNames = const [],
    this.participants = const [],
    this.participantCount = 0,
    this.chatStatus = CocolyChatStatus.open,
    this.controllerType = CocolyChatControllerType.agent,
    this.controllerUpdatedAt,
    this.lastHumanReplyAt,
  });

  final String id;
  final String title;
  final String? lastMessagePreview;
  final int unreadCount;
  final DateTime updatedAt;
  final List<CocolyMessage> messages;
  final List<CocolyTeammateJoin> teammateJoins;
  final bool identityProvided;
  final String? visitorName;
  final List<String> typingNames;
  final List<CocolyTeamMember> participants;
  final int participantCount;
  final CocolyChatStatus chatStatus;
  final CocolyChatControllerType controllerType;
  final DateTime? controllerUpdatedAt;
  final DateTime? lastHumanReplyAt;

  bool get isWaitingForTeammate =>
      chatStatus == CocolyChatStatus.open &&
      controllerType == CocolyChatControllerType.human &&
      messages.any((message) => message.fromVisitor) &&
      (lastHumanReplyAt == null ||
          !lastHumanReplyAt!.isAfter(
            controllerUpdatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          ));

  CocolyConversation copyWith({
    String? lastMessagePreview,
    DateTime? updatedAt,
    List<CocolyMessage>? messages,
    List<CocolyTeammateJoin>? teammateJoins,
    int? unreadCount,
    bool? identityProvided,
    String? visitorName,
    List<String>? typingNames,
    List<CocolyTeamMember>? participants,
    int? participantCount,
    CocolyChatStatus? chatStatus,
    CocolyChatControllerType? controllerType,
    DateTime? controllerUpdatedAt,
    DateTime? lastHumanReplyAt,
  }) => CocolyConversation(
    id: id,
    title: title,
    lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
    unreadCount: unreadCount ?? this.unreadCount,
    identityProvided: identityProvided ?? this.identityProvided,
    visitorName: visitorName ?? this.visitorName,
    typingNames: typingNames ?? this.typingNames,
    participants: participants ?? this.participants,
    participantCount: participantCount ?? this.participantCount,
    chatStatus: chatStatus ?? this.chatStatus,
    controllerType: controllerType ?? this.controllerType,
    controllerUpdatedAt: controllerUpdatedAt ?? this.controllerUpdatedAt,
    lastHumanReplyAt: lastHumanReplyAt ?? this.lastHumanReplyAt,
    updatedAt: updatedAt ?? this.updatedAt,
    messages: messages ?? this.messages,
    teammateJoins: teammateJoins ?? this.teammateJoins,
  );
}
