import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/chat_data_source.dart';
import '../data/remote_chat_data_source.dart';
import '../installation_client.dart';
import '../models/chat_invitation.dart';
import '../state/chat_controller.dart';
import '../theme/chat_theme.dart';
import '../call_presentation.dart';
import '../calls/call_presenter.dart';
import 'chat_bubble.dart';
import 'chat_floating_questions.dart';
import 'chat_invitation_card.dart';
import 'chat_screen.dart';

/// Floating launcher and native sheet. Only [installationId] is required.
class CocolyChatWidget extends StatefulWidget {
  const CocolyChatWidget({
    super.key,
    required this.installationId,
    this.dataSource,
    this.pagePath,
    this.callPresenter = presentCocolyNativeCall,
  });

  final String installationId;

  /// A replaceable transport for example apps and tests.
  final CocolyChatDataSource? dataSource;

  /// Optional app route used for page-specific invitation rules.
  /// Defaults to the current named route, then `/`.
  final String? pagePath;

  /// Overrides native call navigation. Pass null to disable calling UI.
  final CocolyCallPresenter? callPresenter;

  @override
  State<CocolyChatWidget> createState() => _CocolyChatWidgetState();
}

class _CocolyChatWidgetState extends State<CocolyChatWidget>
    with WidgetsBindingObserver {
  static const _closedRefreshInterval = Duration(minutes: 1);
  static final Set<String> _dismissedInvitations = {};
  static const _preferences = FlutterSecureStorage();
  Timer? _closedRefresh;
  bool _sheetOpen = false;
  bool _appActive = true;
  bool _incomingScheduled = false;
  bool _presentingIncomingCall = false;
  bool _suggestionsDismissed = false;
  bool _suggestionsReady = false;
  int _preferenceRead = 0;
  Route<void>? _sheetRoute;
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
    _loadSuggestionPreference();
    _controller.addListener(_onControllerChanged);
    _startClosedRefresh();
    unawaited(_controller.load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) {
      unawaited(_controller.setWatchUpdates(true));
      _startClosedRefresh();
      _refreshLauncher();
    } else {
      _closedRefresh?.cancel();
      unawaited(_controller.setWatchUpdates(false));
    }
  }

  void _startClosedRefresh() {
    _closedRefresh?.cancel();
    if (_sheetOpen || !_appActive) return;
    _closedRefresh = Timer.periodic(_closedRefreshInterval, (_) {
      _refreshLauncher();
    });
  }

  void _refreshLauncher() {
    if (_controller.loadState == CocolyChatLoadState.idle ||
        _controller.loadState == CocolyChatLoadState.error) {
      unawaited(_controller.load());
    } else {
      unawaited(_controller.refresh());
    }
  }

  @override
  void didUpdateWidget(covariant CocolyChatWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.installationId != widget.installationId ||
        oldWidget.dataSource != widget.dataSource) {
      if (oldWidget.installationId != widget.installationId) {
        _suggestionsDismissed = false;
        _suggestionsReady = false;
        _loadSuggestionPreference();
      }
      _dismissSheet();
      _controller.removeListener(_onControllerChanged);
      _disposeController(owned: oldWidget.dataSource == null);
      _controller = _createController();
      _controller.addListener(_onControllerChanged);
      unawaited(_controller.load());
    }
  }

  @override
  void dispose() {
    _preferenceRead += 1;
    WidgetsBinding.instance.removeObserver(this);
    _closedRefresh?.cancel();
    _dismissSheet();
    _controller.removeListener(_onControllerChanged);
    _disposeController();
    super.dispose();
  }

  void _disposeController({bool? owned}) {
    _controller.dispose();
    if (owned ?? widget.dataSource == null) {
      (_controller.dataSource as CocolyRemoteChatDataSource).close();
    }
  }

  void _dismissSheet() {
    final route = _sheetRoute;
    _sheetRoute = null;
    _sheetOpen = false;
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }
  }

  String get _suggestionKey =>
      'cocoly_chat_floating_questions_hidden:${widget.installationId}';

  void _loadSuggestionPreference() {
    final read = ++_preferenceRead;
    final key = _suggestionKey;
    unawaited(() async {
      try {
        final hidden = await _preferences.read(key: key) == '1';
        if (mounted && read == _preferenceRead && key == _suggestionKey) {
          setState(() {
            _suggestionsDismissed = hidden;
            _suggestionsReady = true;
          });
        }
      } catch (_) {
        if (mounted && read == _preferenceRead) {
          setState(() => _suggestionsReady = true);
        }
      }
    }());
  }

  void _dismissSuggestions() {
    _preferenceRead += 1;
    setState(() => _suggestionsDismissed = true);
    unawaited(
      _preferences.write(key: _suggestionKey, value: '1').catchError((_) {}),
    );
  }

  void _onControllerChanged() {
    if (_sheetOpen ||
        !_appActive ||
        _incomingScheduled ||
        _presentingIncomingCall ||
        widget.callPresenter == null ||
        _controller.installation?.callingEnabled != true ||
        _controller.incomingCalls.isEmpty) {
      return;
    }
    _incomingScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _incomingScheduled = false;
      if (!mounted ||
          _sheetOpen ||
          !_appActive ||
          _presentingIncomingCall ||
          widget.callPresenter == null) {
        return;
      }
      final calls = _controller.incomingCalls;
      if (calls.isEmpty) return;
      final call = calls.first;
      final installation = _controller.installation;
      if (installation == null ||
          !_controller.conversations.any((item) => item.id == call.chatId) ||
          !_controller.claimIncomingCall(call.callId)) {
        return;
      }
      _presentingIncomingCall = true;
      unawaited(_presentIncomingCall(call.chatId, call.callId, installation));
    });
  }

  Future<void> _presentIncomingCall(
    String conversationId,
    String callId,
    CocolyInstallation installation,
  ) async {
    try {
      await widget.callPresenter!(
        context,
        CocolyCallRequest(
          installationId: widget.installationId,
          conversationId: conversationId,
          installation: installation,
          dataSource: _controller.dataSource,
          incomingCallId: callId,
          conversation: _controller.conversations
              .where((item) => item.id == conversationId)
              .firstOrNull,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Could not open the incoming call.')),
        );
      }
    } finally {
      _presentingIncomingCall = false;
    }
  }

  Future<void> _open({
    bool startNewConversation = false,
    String? initialMessage,
    String? prefillMessage,
    String? initialGreetingPathname,
    bool startCallOnOpen = false,
  }) async {
    if (_sheetOpen) return;
    final pagePath = cocolyPagePath(
      widget.pagePath ?? ModalRoute.of(context)?.settings.name,
    );
    _sheetOpen = true;
    _closedRefresh?.cancel();
    if (!mounted) return;
    _refreshLauncher();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        _sheetRoute = ModalRoute.of(sheetContext);
        var expanded = false;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
            final availableHeight =
                MediaQuery.sizeOf(context).height - keyboardInset;
            return Padding(
              padding: EdgeInsets.only(bottom: keyboardInset),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: SizedBox(
                  height: availableHeight * (expanded ? 1 : 0.90),
                  child: CocolyChatScreen(
                    controller: _controller,
                    onClose: () => Navigator.of(sheetContext).pop(),
                    onExpand: () => setSheetState(() => expanded = !expanded),
                    startNewConversation: startNewConversation,
                    initialMessage: initialMessage,
                    prefillMessage: prefillMessage,
                    initialGreetingPathname:
                        initialGreetingPathname ?? pagePath,
                    startCallOnOpen: startCallOnOpen,
                    callPresenter: widget.callPresenter,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (mounted) {
      _sheetRoute = null;
      _sheetOpen = false;
      _startClosedRefresh();
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final installation = _controller.installation;
      return CocolyChatColorScope(
        color: installation?.primaryColor,
        child: Builder(
          builder: (context) {
            final path =
                widget.pagePath ?? ModalRoute.of(context)?.settings.name ?? '/';
            final rule = installation == null
                ? null
                : matchCocolyInvitationRule(installation.pageRules, path);
            if (!_sheetOpen &&
                !_dismissedInvitations.contains(widget.installationId) &&
                _controller.conversations.isEmpty &&
                installation?.invitationCardEnabled == true &&
                installation?.aiAgent != null &&
                rule != null &&
                rule.messages.isNotEmpty) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: CocolyChatInvitationCard(
                  key: ValueKey(rule.id),
                  installation: installation!,
                  rule: rule,
                  onOpen: () {
                    _dismissedInvitations.add(widget.installationId);
                    unawaited(
                      _open(
                        startNewConversation: true,
                        initialGreetingPathname: cocolyPagePath(path),
                      ),
                    );
                  },
                  onSend: (message) {
                    _dismissedInvitations.add(widget.installationId);
                    unawaited(
                      _open(
                        startNewConversation: true,
                        initialMessage: message,
                      ),
                    );
                  },
                  onCall:
                      installation.callingEnabled &&
                          widget.callPresenter != null
                      ? () {
                          _dismissedInvitations.add(widget.installationId);
                          unawaited(
                            _open(
                              startNewConversation: true,
                              startCallOnOpen: true,
                            ),
                          );
                        }
                      : null,
                  onDismiss: () => setState(() {
                    _dismissedInvitations.add(widget.installationId);
                  }),
                ),
              );
            }
            final questions =
                installation?.floatingQuestions ?? const <String>[];
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!_sheetOpen &&
                    _suggestionsReady &&
                    !_suggestionsDismissed &&
                    questions.isNotEmpty) ...[
                  CocolyChatFloatingQuestions(
                    questions: questions,
                    onSelect: (question) => unawaited(
                      _open(
                        startNewConversation: true,
                        prefillMessage: question,
                      ),
                    ),
                    onDismiss: _dismissSuggestions,
                  ),
                  const SizedBox(width: 10),
                ],
                CocolyChatBubble(
                  unreadCount: _controller.unreadCount,
                  onPressed: () => unawaited(_open()),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
