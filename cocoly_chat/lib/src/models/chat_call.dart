enum CocolyCallState { queued, offered, ringing, aiAnswering, connected, ended }

/// Minimal authenticated hint for an incoming call in a visitor conversation.
class CocolyIncomingCall {
  const CocolyIncomingCall({required this.chatId, required this.callId});

  final String chatId;
  final String callId;
}

class CocolyChatCall {
  const CocolyChatCall({
    required this.callId,
    required this.chatId,
    required this.state,
    required this.direction,
    required this.createdAt,
    this.contactName,
    this.queuePosition,
    this.aiReadyAt,
    this.aiHandoffReason,
    this.connectedAt,
    this.endedAt,
    this.endReason,
  });

  final String callId;
  final String chatId;
  final CocolyCallState state;
  final String direction;
  final DateTime createdAt;
  final String? contactName;
  final int? queuePosition;
  final DateTime? aiReadyAt;
  final String? aiHandoffReason;
  final DateTime? connectedAt;
  final DateTime? endedAt;
  final String? endReason;

  bool get isActive => state != CocolyCallState.ended;

  factory CocolyChatCall.fromJson(Map<String, dynamic> json) {
    final stateName = json['state'] as String?;
    final state = stateName == 'ai_answering'
        ? CocolyCallState.aiAnswering
        : CocolyCallState.values
              .where((value) => value.name == stateName)
              .firstOrNull;
    if (state == null ||
        json['callId'] is! String ||
        json['chatId'] is! String) {
      throw const FormatException('Invalid Cocoly call.');
    }
    final createdAt = json['createdAt'];
    if (createdAt is! num) {
      throw const FormatException('Invalid Cocoly call time.');
    }
    DateTime? date(Object? value) => value is num
        ? DateTime.fromMillisecondsSinceEpoch(value.toInt())
        : null;
    return CocolyChatCall(
      callId: json['callId'] as String,
      chatId: json['chatId'] as String,
      state: state,
      direction: json['direction'] as String? ?? 'inbound',
      createdAt: date(createdAt)!,
      contactName: json['contactName'] as String?,
      queuePosition: (json['queuePosition'] as num?)?.toInt(),
      aiReadyAt: date(json['aiReadyAt']),
      aiHandoffReason: json['aiHandoffReason'] as String?,
      connectedAt: date(json['connectedAt']),
      endedAt: date(json['endedAt']),
      endReason: json['endReason'] as String?,
    );
  }
}

class CocolyCallMedia {
  const CocolyCallMedia({required this.url, required this.token});

  final Uri url;
  final String token;

  factory CocolyCallMedia.fromJson(Map<String, dynamic> json) {
    final url = Uri.tryParse(json['url'] as String? ?? '');
    final token = json['token'];
    final secure = url?.scheme == 'wss' && url?.host.isNotEmpty == true;
    final local =
        url?.scheme == 'ws' &&
        const ['127.0.0.1', 'localhost', '::1'].contains(url?.host);
    if (url == null ||
        !(secure || local) ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        token is! String ||
        token.isEmpty) {
      throw const FormatException('Invalid Cocoly call media.');
    }
    return CocolyCallMedia(url: url, token: token);
  }
}
