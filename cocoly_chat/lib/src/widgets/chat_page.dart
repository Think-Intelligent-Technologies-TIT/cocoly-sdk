import 'dart:async';

import 'package:flutter/material.dart';

import '../data/chat_data_source.dart';
import '../data/remote_chat_data_source.dart';
import '../state/chat_controller.dart';
import '../call_presentation.dart';
import '../calls/call_presenter.dart';
import '../models/chat_invitation.dart';
import 'chat_screen.dart';

/// Full-screen Cocoly chat for a host route or dedicated page.
class CocolyChatPage extends StatefulWidget {
  const CocolyChatPage({
    super.key,
    required this.installationId,
    this.dataSource,
    this.onClose,
    this.callPresenter = presentCocolyNativeCall,
    this.pagePath,
  });

  final String installationId;
  final CocolyChatDataSource? dataSource;
  final VoidCallback? onClose;

  /// Overrides native call navigation. Pass null to disable calling UI.
  final CocolyCallPresenter? callPresenter;
  final String? pagePath;

  @override
  State<CocolyChatPage> createState() => _CocolyChatPageState();
}

class _CocolyChatPageState extends State<CocolyChatPage>
    with WidgetsBindingObserver {
  bool _appActive = true;
  late CocolyChatController _controller = _createController();

  CocolyChatController _createController() => CocolyChatController(
    installationId: widget.installationId,
    dataSource: widget.dataSource ?? CocolyRemoteChatDataSource(),
    watchUpdates: _appActive,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_controller.load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    _appActive = active;
    unawaited(_controller.setWatchUpdates(active));
    if (!active) return;
    if (_controller.loadState == CocolyChatLoadState.idle ||
        _controller.loadState == CocolyChatLoadState.error) {
      unawaited(_controller.load());
    } else {
      unawaited(_controller.refresh());
    }
  }

  @override
  void didUpdateWidget(covariant CocolyChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.installationId != widget.installationId ||
        oldWidget.dataSource != widget.dataSource) {
      _disposeController(owned: oldWidget.dataSource == null);
      _controller = _createController();
      unawaited(_controller.load());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
    super.dispose();
  }

  void _disposeController({bool? owned}) {
    _controller.dispose();
    if (owned ?? widget.dataSource == null) {
      (_controller.dataSource as CocolyRemoteChatDataSource).close();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: true,
    body: CocolyChatScreen(
      controller: _controller,
      dedicatedPage: true,
      onClose: widget.onClose,
      callPresenter: widget.callPresenter,
      initialGreetingPathname: cocolyPagePath(
        widget.pagePath ?? ModalRoute.of(context)?.settings.name,
      ),
    ),
  );
}
