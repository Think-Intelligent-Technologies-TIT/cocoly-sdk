import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:flutter/material.dart';

import 'example_data_source.dart';

void main() => runApp(const CocolyChatExample());

final exampleDataSource = ExampleChatDataSource(
  showBookingPreview: const bool.fromEnvironment('COCOLY_CHAT_BOOKING_PREVIEW'),
  requireIdentity: const bool.fromEnvironment('COCOLY_CHAT_IDENTITY_PREVIEW'),
  showInvitationPreview: const bool.fromEnvironment(
    'COCOLY_CHAT_INVITATION_PREVIEW',
  ),
  showFloatingPreview: const bool.fromEnvironment(
    'COCOLY_CHAT_FLOATING_PREVIEW',
  ),
);
const liveInstallationId = 'widget-4e27ffc92d214a06b31addc7e587780e';
const configuredInstallationId = String.fromEnvironment(
  'COCOLY_CHAT_INSTALLATION_ID',
  defaultValue: liveInstallationId,
);
const useLiveChat = bool.fromEnvironment('COCOLY_CHAT_LIVE');
const apiBaseUrl = String.fromEnvironment('COCOLY_CHAT_BASE_URL');
final liveDataSource = CocolyRemoteChatDataSource(
  baseUrl: apiBaseUrl.isEmpty ? null : Uri.parse(apiBaseUrl),
);

class CocolyChatExample extends StatelessWidget {
  const CocolyChatExample({super.key});

  @override
  Widget build(BuildContext context) {
    final installationId = useLiveChat
        ? configuredInstallationId
        : 'example-installation';
    final dataSource = useLiveChat ? liveDataSource : exampleDataSource;
    return MaterialApp(
      title: 'Cocoly Chat',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(title: const Text('Host app')),
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (routeContext) => CocolyChatPage(
                    installationId: installationId,
                    dataSource: dataSource,
                    onClose: () => Navigator.of(routeContext).pop(),
                  ),
                ),
              ),
              child: const Text('Open dedicated chat page'),
            ),
          ),
        ),
        floatingActionButton: CocolyChatWidget(
          installationId: installationId,
          dataSource: dataSource,
        ),
      ),
    );
  }
}
