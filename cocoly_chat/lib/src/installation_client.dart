import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'models/chat_invitation.dart';

class CocolyIntro {
  const CocolyIntro({
    required this.greeting,
    required this.heading,
    required this.description,
  });

  final String greeting;
  final String heading;
  final String description;

  factory CocolyIntro.fromJson(Map<String, dynamic> json) => CocolyIntro(
    greeting: _requiredString(json, 'greeting'),
    heading: _requiredString(json, 'heading'),
    description: _requiredString(json, 'description'),
  );
}

class CocolyTeamMember {
  const CocolyTeamMember({required this.name, this.avatarUrl, this.email});

  final String name;
  final String? avatarUrl;
  final String? email;

  factory CocolyTeamMember.fromJson(Map<String, dynamic> json) =>
      CocolyTeamMember(
        name: _requiredString(json, 'name'),
        avatarUrl: json['avatarUrl'] as String?,
        email: json['email'] as String?,
      );
}

class CocolyAgent {
  const CocolyAgent({required this.name, required this.avatar});

  final String name;
  final String avatar;

  factory CocolyAgent.fromJson(Map<String, dynamic> json) => CocolyAgent(
    name: _requiredString(json, 'name'),
    avatar: _requiredString(json, 'avatar'),
  );
}

class CocolySupportAvailability {
  const CocolySupportAvailability({
    required this.state,
    required this.timezone,
    this.nextOpenAt,
    this.nextChangeAt,
  });

  final String state;
  final String timezone;
  final DateTime? nextOpenAt;
  final DateTime? nextChangeAt;
  bool get isAway => state == 'away';

  factory CocolySupportAvailability.fromJson(Map<String, dynamic> json) =>
      CocolySupportAvailability(
        state: json['state'] == 'away' ? 'away' : 'open',
        timezone: json['timezone'] as String? ?? 'UTC',
        nextOpenAt: _epochDate(json['nextOpenAt']),
        nextChangeAt: _epochDate(json['nextChangeAt']),
      );
}

DateTime? _epochDate(Object? value) =>
    value is num ? DateTime.fromMillisecondsSinceEpoch(value.toInt()) : null;

/// Public configuration returned for a registered mobile app.
class CocolyInstallation {
  const CocolyInstallation({
    required this.installationId,
    required this.displayName,
    required this.organizationName,
    required this.privacyNoticeUrl,
    required this.intro,
    required this.primaryColor,
    required this.logoUrl,
    required this.chatLogoUrl,
    required this.voiceNotesEnabled,
    required this.callingAvailable,
    required this.callingEnabled,
    this.teamMembers = const [],
    this.teamMemberCount = 0,
    this.aiAgent,
    this.suggestedQuestions = const [],
    this.floatingQuestions = const [],
    this.identityFields = const [],
    this.supportAvailability,
    this.lastActiveAt,
    this.invitationCardEnabled = false,
    this.pageRules = const [],
  });

  final String installationId;
  final String displayName;
  final String organizationName;
  final String privacyNoticeUrl;
  final CocolyIntro intro;
  final String? primaryColor;
  final String? logoUrl;
  final String? chatLogoUrl;
  final bool voiceNotesEnabled;
  final bool callingAvailable;
  final bool callingEnabled;
  final List<CocolyTeamMember> teamMembers;
  final int teamMemberCount;
  final CocolyAgent? aiAgent;
  final List<String> suggestedQuestions;
  final List<String> floatingQuestions;
  final List<String> identityFields;
  final CocolySupportAvailability? supportAvailability;
  final DateTime? lastActiveAt;
  final bool invitationCardEnabled;
  final List<CocolyInvitationRule> pageRules;

  factory CocolyInstallation.fromJson(Map<String, dynamic> json) {
    final intro = json['intro'];
    if (intro is! Map<String, dynamic>) {
      throw const FormatException('Invalid Cocoly installation intro.');
    }
    return CocolyInstallation(
      installationId: _requiredString(json, 'installationId'),
      displayName: _requiredString(json, 'displayName'),
      organizationName: _requiredString(json, 'organizationName'),
      privacyNoticeUrl: _requiredString(json, 'privacyNoticeUrl'),
      intro: CocolyIntro.fromJson(intro),
      primaryColor: json['primaryColor'] as String?,
      logoUrl: json['logoUrl'] as String?,
      chatLogoUrl: json['chatLogoUrl'] as String?,
      voiceNotesEnabled: json['voiceNotesEnabled'] == true,
      callingAvailable: json['callingAvailable'] == true,
      callingEnabled: json['callingEnabled'] == true,
      teamMembers: (json['teamMembers'] as List<dynamic>? ?? const [])
          .map(
            (value) => CocolyTeamMember.fromJson(value as Map<String, dynamic>),
          )
          .toList(growable: false),
      teamMemberCount: json['teamMemberCount'] as int? ?? 0,
      aiAgent: json['aiAgent'] is Map<String, dynamic>
          ? CocolyAgent.fromJson(json['aiAgent'] as Map<String, dynamic>)
          : null,
      suggestedQuestions:
          (json['suggestedQuestions'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .toList(growable: false),
      floatingQuestions:
          (json['floatingQuestion'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .map((question) => question.trim())
              .where((question) => question.isNotEmpty)
              .take(8)
              .toList(growable: false),
      identityFields: (json['identityFields'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .where(
            (field) => field == 'name' || field == 'email' || field == 'phone',
          )
          .toList(growable: false),
      supportAvailability: json['supportAvailability'] is Map<String, dynamic>
          ? CocolySupportAvailability.fromJson(
              json['supportAvailability'] as Map<String, dynamic>,
            )
          : null,
      lastActiveAt: _epochDate(json['lastActiveAt']),
      invitationCardEnabled: json['invitationCardEnabled'] == true,
      pageRules: (json['pageRules'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CocolyInvitationRule.fromJson)
          .toList(growable: false),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Invalid Cocoly $key.');
  }
  return value;
}

class CocolyChatException implements Exception {
  const CocolyChatException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Reads public installation settings without a website origin or visitor session.
class CocolyChatClient {
  CocolyChatClient({
    required this.installationId,
    Uri? baseUrl,
    HttpClient? httpClient,
  }) : baseUrl = baseUrl ?? Uri.parse('https://usecocoly.app'),
       _httpClient = httpClient ?? HttpClient(),
       _ownsHttpClient = httpClient == null;

  final Uri baseUrl;
  final String installationId;
  final HttpClient _httpClient;
  final bool _ownsHttpClient;

  Future<CocolyInstallation> fetchInstallation() async {
    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => null,
    };
    if (platform == null) {
      throw const CocolyChatException(
        'Cocoly chat currently supports iOS and Android.',
      );
    }
    final path =
        '${baseUrl.path.replaceFirst(RegExp(r'/$'), '')}/api/v1/mobile/installations/${Uri.encodeComponent(installationId)}';
    final url = baseUrl.replace(
      path: path,
      queryParameters: {'platform': platform},
    );
    try {
      final request = await _httpClient
          .getUrl(url)
          .timeout(const Duration(seconds: 10));
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw CocolyChatException(
          'Cocoly installation is unavailable.',
          statusCode: response.statusCode,
        );
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic> ||
          decoded['installation'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid Cocoly installation response.');
      }
      return CocolyInstallation.fromJson(
        decoded['installation'] as Map<String, dynamic>,
      );
    } on CocolyChatException {
      rethrow;
    } catch (_) {
      throw const CocolyChatException(
        'Could not load the Cocoly installation.',
      );
    }
  }

  void close() {
    if (_ownsHttpClient) _httpClient.close();
  }
}
