enum CocolyInvitationMatch { everywhere, path, prefix }

enum CocolyInvitationAction { chat, link }

enum CocolyInvitationButtonStyle { filled, outline }

/// A route path suitable for page rules and the server's greeting request.
String cocolyPagePath(String? value) {
  final path = (value ?? '/').split(RegExp(r'[?#]')).first;
  return path.startsWith('/') && !path.startsWith('//') && path.length <= 2048
      ? path
      : '/';
}

class CocolyInvitationButton {
  const CocolyInvitationButton({
    required this.id,
    required this.label,
    required this.action,
    required this.style,
    required this.url,
  });

  final String id;
  final String label;
  final CocolyInvitationAction action;
  final CocolyInvitationButtonStyle style;
  final String url;

  factory CocolyInvitationButton.fromJson(Map<String, dynamic> json) =>
      CocolyInvitationButton(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? '',
        action: json['action'] == 'link'
            ? CocolyInvitationAction.link
            : CocolyInvitationAction.chat,
        style: json['style'] == 'outline'
            ? CocolyInvitationButtonStyle.outline
            : CocolyInvitationButtonStyle.filled,
        url: json['url'] as String? ?? '',
      );
}

class CocolyInvitationRule {
  const CocolyInvitationRule({
    required this.id,
    required this.match,
    required this.path,
    required this.messages,
    required this.rotationSeconds,
    required this.buttons,
  });

  final String id;
  final CocolyInvitationMatch match;
  final String path;
  final List<String> messages;
  final int rotationSeconds;
  final List<CocolyInvitationButton> buttons;

  factory CocolyInvitationRule.fromJson(Map<String, dynamic> json) =>
      CocolyInvitationRule(
        id: json['id'] as String? ?? '',
        match: switch (json['match']) {
          'path' => CocolyInvitationMatch.path,
          'prefix' => CocolyInvitationMatch.prefix,
          _ => CocolyInvitationMatch.everywhere,
        },
        path: json['path'] as String? ?? '/',
        messages: (json['messages'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .where((value) => value.trim().isNotEmpty)
            .toList(growable: false),
        rotationSeconds: json['rotationSeconds'] is num
            ? (json['rotationSeconds'] as num).toInt().clamp(5, 60)
            : 10,
        buttons: (json['buttons'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CocolyInvitationButton.fromJson)
            .toList(growable: false),
      );
}

/// Exact paths win, then the longest segment prefix, then Everywhere.
CocolyInvitationRule? matchCocolyInvitationRule(
  List<CocolyInvitationRule> rules,
  String pathname,
) {
  String normalize(String value) {
    final path = value
        .split(RegExp(r'[?#]'))
        .first
        .replaceFirst(RegExp(r'/+$'), '');
    return path.isEmpty ? '/' : path;
  }

  final path = normalize(pathname);
  for (final rule in rules) {
    if (rule.match == CocolyInvitationMatch.path &&
        normalize(rule.path) == path) {
      return rule;
    }
  }
  final prefixes = rules.where((rule) {
    if (rule.match != CocolyInvitationMatch.prefix) return false;
    final prefix = normalize(rule.path);
    return prefix == '/' || path == prefix || path.startsWith('$prefix/');
  }).toList()..sort((a, b) => b.path.length.compareTo(a.path.length));
  if (prefixes.isNotEmpty) return prefixes.first;
  for (final rule in rules) {
    if (rule.match == CocolyInvitationMatch.everywhere) return rule;
  }
  return null;
}
