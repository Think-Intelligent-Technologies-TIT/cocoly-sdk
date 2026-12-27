import 'chat_attachment.dart';
import 'chat_component.dart';

enum CocolyMessageDirection { visitor, team }

enum CocolyMessageStatus { sending, sent, delivered, read, opened, failed }

class CocolyBookingCard {
  const CocolyBookingCard({
    required this.title,
    required this.durationMinutes,
    required this.url,
  });

  final String title;
  final int durationMinutes;
  final String url;
}

/// A message visible to the visitor.
class CocolyMessage {
  const CocolyMessage({
    required this.id,
    this.serverId,
    required this.text,
    required this.direction,
    required this.createdAt,
    this.attachment,
    this.bookingCard,
    this.component,
    this.replyToMessageId,
    this.senderName,
    this.senderAgentId,
    this.senderAvatar,
    this.status = CocolyMessageStatus.sent,
  });

  final String id;
  final String? serverId;
  final String text;
  final CocolyMessageDirection direction;
  final DateTime createdAt;
  final CocolyChatAttachment? attachment;
  final CocolyBookingCard? bookingCard;
  final CocolyChatComponent? component;
  final String? replyToMessageId;
  final String? senderName;
  final String? senderAgentId;
  final String? senderAvatar;
  final CocolyMessageStatus status;

  bool get fromVisitor => direction == CocolyMessageDirection.visitor;

  CocolyMessage copyWith({
    String? id,
    CocolyMessageStatus? status,
    CocolyChatComponent? component,
  }) => CocolyMessage(
    id: id ?? this.id,
    serverId: serverId,
    text: text,
    direction: direction,
    createdAt: createdAt,
    attachment: attachment,
    bookingCard: bookingCard,
    component: component ?? this.component,
    replyToMessageId: replyToMessageId,
    senderName: senderName,
    senderAgentId: senderAgentId,
    senderAvatar: senderAvatar,
    status: status ?? this.status,
  );
}
