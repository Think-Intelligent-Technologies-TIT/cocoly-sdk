/// Public interactive card attached to a team message.
class CocolyChatComponent {
  const CocolyChatComponent({
    required this.type,
    required this.title,
    required this.state,
    required this.expiresAt,
    this.description,
    this.options = const [],
    this.fields = const [],
    this.confirmLabel,
    this.declineLabel,
    this.submitLabel,
    this.resourceLabel,
    this.resourceUrl,
    this.resolvedUrl,
    this.ticketNumber,
    this.ticketStage,
    this.ticketTitle,
    this.bookingName,
    this.bookingDurationMinutes,
    this.response,
  });

  final String type;
  final String title;
  final String state;
  final DateTime expiresAt;
  final String? description;
  final List<CocolyComponentOption> options;
  final List<CocolyComponentField> fields;
  final String? confirmLabel;
  final String? declineLabel;
  final String? submitLabel;
  final String? resourceLabel;
  final String? resourceUrl;
  final String? resolvedUrl;
  final String? ticketNumber;
  final String? ticketStage;
  final String? ticketTitle;
  final String? bookingName;
  final int? bookingDurationMinutes;
  final CocolyComponentResponse? response;

  bool get active =>
      state == 'active' &&
      response == null &&
      expiresAt.isAfter(DateTime.now());

  factory CocolyChatComponent.fromJson(Map<String, dynamic> json) {
    final definition = json['definition'] as Map<String, dynamic>? ?? const {};
    final booking = json['booking'] as Map<String, dynamic>?;
    return CocolyChatComponent(
      type: definition['type'] as String? ?? '',
      title: definition['title'] as String? ?? '',
      state: json['state'] as String? ?? '',
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (json['expiresAt'] as num?)?.toInt() ?? 0,
      ),
      description: definition['description'] as String?,
      options: (definition['options'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CocolyComponentOption.fromJson)
          .toList(growable: false),
      fields: (definition['fields'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CocolyComponentField.fromJson)
          .toList(growable: false),
      confirmLabel: definition['confirmLabel'] as String?,
      declineLabel: definition['declineLabel'] as String?,
      submitLabel: definition['submitLabel'] as String?,
      resourceLabel: definition['label'] as String?,
      resourceUrl: definition['url'] as String?,
      resolvedUrl: json['resolvedUrl'] as String?,
      ticketNumber: json['ticketNumber'] as String?,
      ticketStage: json['ticketStage'] as String?,
      ticketTitle: json['ticketTitle'] as String?,
      bookingName: booking?['name'] as String?,
      bookingDurationMinutes: (booking?['durationMinutes'] as num?)?.toInt(),
      response: json['response'] is Map<String, dynamic>
          ? CocolyComponentResponse.fromJson(
              json['response'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class CocolyComponentOption {
  const CocolyComponentOption({required this.id, required this.label});
  final String id;
  final String label;

  factory CocolyComponentOption.fromJson(Map<String, dynamic> json) =>
      CocolyComponentOption(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? '',
      );
}

class CocolyComponentField {
  const CocolyComponentField({
    required this.id,
    required this.label,
    required this.type,
    required this.required,
    this.options = const [],
  });

  final String id;
  final String label;
  final String type;
  final bool required;
  final List<CocolyComponentOption> options;

  factory CocolyComponentField.fromJson(Map<String, dynamic> json) =>
      CocolyComponentField(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? '',
        type: json['type'] as String? ?? '',
        required: json['required'] == true,
        options: (json['options'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CocolyComponentOption.fromJson)
            .toList(growable: false),
      );
}

class CocolyComponentResponse {
  const CocolyComponentResponse({
    required this.action,
    this.optionId,
    this.rating,
    this.values,
    this.attachmentId,
  });

  final String action;
  final String? optionId;
  final int? rating;
  final Map<String, Object>? values;
  final String? attachmentId;

  Map<String, Object> toJson() => {
    'action': action,
    'optionId': ?optionId,
    'rating': ?rating,
    'values': ?values,
    'attachmentId': ?attachmentId,
  };

  factory CocolyComponentResponse.fromJson(Map<String, dynamic> json) =>
      CocolyComponentResponse(
        action: json['action'] as String? ?? '',
        optionId: json['optionId'] as String?,
        rating: (json['rating'] as num?)?.toInt(),
        values: (json['values'] as Map<String, dynamic>?)
            ?.cast<String, Object>(),
        attachmentId: json['attachmentId'] as String?,
      );
}
