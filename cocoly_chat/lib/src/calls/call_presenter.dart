import 'package:flutter/material.dart';

import '../call_presentation.dart';
import 'call_page.dart';

/// Opens Cocoly's built-in native call screen for a chat conversation.
Future<void> presentCocolyNativeCall(
  BuildContext context,
  CocolyCallRequest request,
) => Navigator.of(context).push<void>(
  MaterialPageRoute(builder: (_) => CocolyNativeCallPage(request: request)),
);
