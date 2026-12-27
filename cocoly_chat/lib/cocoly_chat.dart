import 'package:flutter/material.dart';

export 'src/native_chat_ui.dart';
export 'src/installation_client.dart';
export 'src/models/chat_message.dart';
export 'src/models/chat_component.dart';
export 'src/models/chat_conversation.dart';
export 'src/models/chat_attachment.dart';
export 'src/models/chat_invitation.dart';
export 'src/models/chat_call.dart';
export 'src/call_presentation.dart';
export 'src/calls/call_assets.dart';
export 'src/calls/call_page.dart'
    show CocolyNativeCallPage, cocolyCallNeedsHold, cocolyCallStatus;
export 'src/calls/call_presenter.dart' show presentCocolyNativeCall;
export 'src/widgets/name_avatar.dart'
    show CocolyNameAvatar, cocolyAgentAvatarUrl;
export 'src/theme/chat_theme.dart';
export 'src/data/chat_data_source.dart';
export 'src/data/remote_chat_data_source.dart';
export 'src/data/visitor_session_store.dart';

/// Cocoly's shared brand colors for native SDK controls.
abstract final class CocolyBrand {
  static const primary = Color(0xFFFF5F93);
  static const primaryText = Color(0xFFC92F6F);
  static const secondary = Color(0xFF765BDF);
  static const fontFamily = 'Figtree';
  static const fontPackage = 'cocoly_chat';
}

/// Asset paths supplied by this package.
///
/// Pass [package] to Flutter asset widgets when using these paths.
abstract final class CocolyAssets {
  static const package = 'cocoly_chat';
  static const logo = 'assets/logo.png';
  static const chatIcon = 'assets/icons/chat.svg';
  static const chatIconPng = 'assets/icons/chat-white.png';
  static const closeIcon = 'assets/icons/close.svg';
  static const incomingMessage = 'assets/sounds/incoming-message.mp3';
  static const outgoingMessage = 'assets/sounds/outgoing-message.mp3';
}
