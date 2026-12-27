import 'package:flutter/widgets.dart';

import 'data/chat_data_source.dart';
import 'installation_client.dart';
import 'models/chat_conversation.dart';

/// The authenticated conversation passed to the native call screen.
class CocolyCallRequest {
  const CocolyCallRequest({
    required this.installationId,
    required this.conversationId,
    required this.installation,
    required this.dataSource,
    this.incomingCallId,
    this.conversation,
  });

  final String installationId;
  final String conversationId;
  final CocolyInstallation installation;
  final CocolyChatDataSource dataSource;

  /// Identifies a notified incoming call so opening it cannot start a new call.
  final String? incomingCallId;

  /// Conversation participants shown in the call screen.
  final CocolyConversation? conversation;
}

typedef CocolyCallPresenter =
    Future<void> Function(BuildContext context, CocolyCallRequest request);
