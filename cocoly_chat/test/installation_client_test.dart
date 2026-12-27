import 'dart:convert';
import 'dart:io';

import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('parses mobile settings with the detected platform', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) async {
      expect(request.method, 'GET');
      expect(request.uri.path, '/api/v1/mobile/installations/public-id');
      expect(request.uri.queryParameters, {'platform': 'ios'});
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'installation': {
            'installationId': 'public-id',
            'displayName': 'Support',
            'organizationName': 'Example Shop',
            'privacyNoticeUrl': 'https://example.com/privacy',
            'primaryColor': '#FF5F93',
            'logoUrl': null,
            'chatLogoUrl': null,
            'voiceNotesEnabled': true,
            'callingAvailable': false,
            'callingEnabled': false,
            'floatingQuestion': ['Can I learn more?', 'What can Cocoly do?'],
            'aiAgent': {'name': 'Ava', 'avatar': 'ai-avatar-03'},
            'invitationCardEnabled': true,
            'pageRules': [
              {
                'id': 'everywhere',
                'match': 'everywhere',
                'path': '/',
                'messages': ['Can we help?'],
                'rotationSeconds': 10,
                'buttons': [
                  {
                    'id': 'chat',
                    'label': 'Open chat',
                    'action': 'chat',
                    'style': 'filled',
                    'url': '',
                  },
                ],
              },
            ],
            'lastActiveAt': 1766836800000,
            'supportAvailability': {
              'state': 'away',
              'timezone': 'Africa/Lagos',
              'nextOpenAt': 1766998800000,
              'nextChangeAt': 1766998800000,
            },
            'intro': {
              'greeting': 'Hi',
              'heading': 'How can we help?',
              'description': 'Send us a message.',
            },
          },
        }),
      );
      await request.response.close();
    });
    final client = CocolyChatClient(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}'),
      installationId: 'public-id',
    );
    addTearDown(client.close);
    final installation = await client.fetchInstallation();
    expect(installation.displayName, 'Support');
    expect(installation.intro.heading, 'How can we help?');
    expect(installation.voiceNotesEnabled, true);
    expect(installation.invitationCardEnabled, true);
    expect(installation.aiAgent?.name, 'Ava');
    expect(installation.floatingQuestions, [
      'Can I learn more?',
      'What can Cocoly do?',
    ]);
    expect(installation.pageRules.single.buttons.single.label, 'Open chat');
    expect(installation.supportAvailability?.isAway, true);
    expect(installation.supportAvailability?.timezone, 'Africa/Lagos');
    expect(installation.lastActiveAt?.millisecondsSinceEpoch, 1766836800000);
  });

  test('returns an unavailable error for an unknown installation', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) async {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final client = CocolyChatClient(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}'),
      installationId: 'public-id',
    );
    addTearDown(client.close);
    await expectLater(
      client.fetchInstallation(),
      throwsA(
        isA<CocolyChatException>().having(
          (error) => error.statusCode,
          'statusCode',
          404,
        ),
      ),
    );
  });
}
