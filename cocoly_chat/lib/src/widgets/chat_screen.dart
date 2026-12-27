import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../state/chat_controller.dart';
import '../state/chat_sound_tracker.dart';
import '../data/chat_sound_player.dart';
import '../../cocoly_chat.dart';
import 'chat_conversation.dart';
import 'chat_home.dart';
import 'chat_sheet_handle.dart';
import 'dot_grid.dart';
import 'chat_privacy_notice.dart';
import 'chat_attribution.dart';

/// Presentation shared by the native sheet and full-screen page.
class CocolyChatScreen extends StatefulWidget {
  const CocolyChatScreen({
    super.key,
    required this.controller,
    this.onClose,
    this.onExpand,
    this.dedicatedPage = false,
    this.startNewConversation = false,
    this.initialMessage,
    this.prefillMessage,
    this.initialGreetingPathname,
    this.startCallOnOpen = false,
    this.callPresenter,
  });

  final CocolyChatController controller;
  final VoidCallback? onClose;
  final VoidCallback? onExpand;
  final bool dedicatedPage;
  final bool startNewConversation;
  final String? initialMessage;
  final String? prefillMessage;
  final String? initialGreetingPathname;
  final bool startCallOnOpen;
  final CocolyCallPresenter? callPresenter;

  @override
  State<CocolyChatScreen> createState() => _CocolyChatScreenState();
}

class _CocolyChatScreenState extends State<CocolyChatScreen> {
  bool _wideDedicatedPage = false;
  Timer? _incomingCallTimer;
  Timer? _presenceTimer;
  bool _checkingIncomingCall = false;
  bool _incomingScheduled = false;
  bool _conversationOpen = false;
  final _soundTracker = CocolyChatSoundTracker();
  final _soundPlayer = CocolyChatSoundPlayer();
  bool _identityPromptOpen = false;
  String _pendingText = '';
  CocolyChatAttachment? _pendingAttachment;
  CocolyMessage? _replyMessage;
  bool _pendingCall = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _presenceTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _refreshPresence(),
    );
    if (widget.callPresenter != null) {
      _incomingCallTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(_checkIncomingCall()),
      );
    }
    if (widget.startNewConversation) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _startConversation(
          greet: widget.initialMessage == null && !widget.startCallOnOpen,
          prefill: widget.prefillMessage,
        );
        if (mounted && widget.controller.selectedConversation != null) {
          final message = widget.initialMessage?.trim();
          if (message != null && message.isNotEmpty) {
            await _send(message, null);
          }
          if (widget.startCallOnOpen) await _requestCall();
        }
      });
    }
  }

  @override
  void dispose() {
    _incomingCallTimer?.cancel();
    _presenceTimer?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    unawaited(_soundPlayer.dispose().catchError((Object _) {}));
    super.dispose();
  }

  void _refreshPresence() {
    final conversation = widget.controller.selectedConversation;
    if (!(_conversationOpen || _wideDedicatedPage) ||
        conversation == null ||
        widget.controller.selectedConversationIsDraft ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    unawaited(
      widget.controller.dataSource
          .keepAlive(
            installationId: widget.controller.installationId,
            conversationId: conversation.id,
          )
          .catchError((Object _) {}),
    );
  }

  @override
  void didUpdateWidget(covariant CocolyChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _soundTracker.seed(widget.controller.selectedConversation);
    }
  }

  void _onControllerChanged() {
    for (final sound in _soundTracker.observe(
      widget.controller.selectedConversation,
      audible:
          (_conversationOpen || _wideDedicatedPage) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    )) {
      unawaited(_soundPlayer.play(sound).catchError((Object _) {}));
    }
    if (_incomingScheduled ||
        widget.callPresenter == null ||
        widget.controller.installation?.callingEnabled != true ||
        widget.controller.incomingCalls.isEmpty) {
      return;
    }
    _incomingScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _incomingScheduled = false;
      if (!mounted || widget.callPresenter == null) return;
      final calls = widget.controller.incomingCalls;
      if (calls.isEmpty) return;
      final call = calls.first;
      if (!widget.controller.conversations.any(
        (item) => item.id == call.chatId,
      )) {
        return;
      }
      if (!widget.controller.claimIncomingCall(call.callId)) return;
      widget.controller.selectConversation(call.chatId);
      _soundTracker.seed(widget.controller.selectedConversation);
      setState(() => _conversationOpen = true);
      unawaited(
        _presentCall(
          widget.callPresenter!,
          call.chatId,
          incomingCallId: call.callId,
        ),
      );
    });
  }

  Future<void> _checkIncomingCall() async {
    if (_checkingIncomingCall ||
        widget.callPresenter == null ||
        widget.controller.installation?.callingEnabled != true) {
      return;
    }
    final conversation = widget.controller.selectedConversation;
    if (conversation == null || widget.controller.selectedConversationIsDraft) {
      return;
    }
    _checkingIncomingCall = true;
    try {
      final call = await widget.controller.dataSource.currentCall(
        installationId: widget.controller.installationId,
        conversationId: conversation.id,
      );
      if (!mounted) return;
      if (call?.state == CocolyCallState.ringing &&
          call?.direction == 'outbound' &&
          widget.controller.claimIncomingCall(call!.callId)) {
        await _presentCall(
          widget.callPresenter!,
          conversation.id,
          incomingCallId: call.callId,
        );
      }
    } catch (_) {
      // A temporary call lookup failure should not interrupt chat.
    } finally {
      _checkingIncomingCall = false;
    }
  }

  Future<void> _startConversation({bool greet = true, String? prefill}) async {
    if (await widget.controller.startConversation(
          initialGreetingPathname: greet
              ? widget.initialGreetingPathname
              : null,
        ) &&
        mounted) {
      _soundTracker.seed(widget.controller.selectedConversation);
      final conversationId = widget.controller.selectedConversationId;
      if (prefill != null) widget.controller.draftChanged(prefill);
      setState(() {
        _conversationOpen = true;
        _identityPromptOpen = false;
        _pendingText =
            prefill ??
            (conversationId == null
                ? ''
                : widget.controller.composerText(conversationId));
        _pendingAttachment = conversationId == null
            ? null
            : widget.controller.composerAttachment(conversationId);
        _replyMessage = null;
      });
    }
  }

  void _selectConversation(String id) {
    widget.controller.selectConversation(id);
    _soundTracker.seed(widget.controller.selectedConversation);
    setState(() {
      _conversationOpen = true;
      _identityPromptOpen = false;
      _pendingText = widget.controller.composerText(id);
      _pendingAttachment = widget.controller.composerAttachment(id);
      _replyMessage = null;
    });
  }

  Future<bool> _send(String text, CocolyChatAttachment? attachment) async {
    var conversation = widget.controller.selectedConversation;
    final installation = widget.controller.installation;
    if (conversation == null ||
        conversation.chatStatus == CocolyChatStatus.closed) {
      return false;
    }
    final firstMessage = !conversation.messages.any(
      (message) => message.fromVisitor,
    );
    if (firstMessage &&
        conversation.identityProvided &&
        widget.controller.selectedConversationIsDraft) {
      final ready = await widget.controller.ensureSelectedConversation();
      if (!mounted || ready == null) return false;
      conversation = ready;
    }
    if (firstMessage &&
        !conversation.identityProvided &&
        installation != null &&
        installation.identityFields.isNotEmpty) {
      setState(() {
        _pendingText = text;
        _pendingAttachment = attachment;
        _identityPromptOpen = true;
      });
      return false;
    }
    _pendingText = '';
    _pendingAttachment = null;
    widget.controller.clearComposerDraft(conversation.id);
    final replyToMessageId = _replyMessage?.serverId;
    setState(() => _replyMessage = null);
    unawaited(
      widget.controller.send(
        text,
        attachment: attachment,
        replyToMessageId: replyToMessageId,
      ),
    );
    return true;
  }

  Future<void> _requestCall() async {
    final presenter = widget.callPresenter;
    if (presenter == null ||
        widget.controller.installation?.callingEnabled != true) {
      return;
    }
    if (widget.controller.selectedConversation == null) {
      await _startConversation(greet: false);
    }
    if (!mounted) return;
    final conversation = widget.controller.selectedConversation;
    if (conversation == null) return;
    if (!conversation.identityProvided) {
      setState(() {
        _pendingCall = true;
        _identityPromptOpen = true;
      });
      return;
    }
    final ready = await widget.controller.ensureSelectedConversation();
    if (!mounted || ready == null) return;
    if (!ready.identityProvided) {
      setState(() {
        _pendingCall = true;
        _identityPromptOpen = true;
      });
      return;
    }
    await _presentCall(presenter, ready.id);
  }

  Future<void> _presentCall(
    CocolyCallPresenter presenter,
    String conversationId, {
    String? incomingCallId,
  }) async {
    final installation = widget.controller.installation;
    if (installation == null || !mounted) return;
    await presenter(
      context,
      CocolyCallRequest(
        installationId: widget.controller.installationId,
        conversationId: conversationId,
        installation: installation,
        dataSource: widget.controller.dataSource,
        incomingCallId: incomingCallId,
        conversation: widget.controller.conversations
            .where((item) => item.id == conversationId)
            .firstOrNull,
      ),
    );
  }

  Future<bool> _shareIdentity({
    String? name,
    String? email,
    String? phoneNumber,
  }) async {
    final saved = await widget.controller.shareIdentity(
      name: name,
      email: email,
      phoneNumber: phoneNumber,
    );
    if (!mounted || !saved) return saved;
    final text = _pendingText;
    final attachment = _pendingAttachment;
    final pendingCall = _pendingCall;
    setState(() {
      _identityPromptOpen = false;
      _pendingText = '';
      _pendingAttachment = null;
      _pendingCall = false;
    });
    if (pendingCall) {
      final presenter = widget.callPresenter;
      if (presenter != null) {
        await _presentCall(
          presenter,
          widget.controller.selectedConversationId!,
        );
      }
      return true;
    }
    if (text.isEmpty && attachment == null) return true;
    final conversationId = widget.controller.selectedConversationId;
    if (conversationId != null) {
      widget.controller.clearComposerDraft(conversationId);
    }
    final replyToMessageId = _replyMessage?.serverId;
    setState(() => _replyMessage = null);
    unawaited(
      widget.controller.send(
        text,
        attachment: attachment,
        replyToMessageId: replyToMessageId,
      ),
    );
    return true;
  }

  Future<bool> _sendFromEmptyPage(
    String text,
    CocolyChatAttachment? attachment,
  ) async {
    await _startConversation();
    if (!mounted || widget.controller.selectedConversation == null) {
      return false;
    }
    return _send(text, attachment);
  }

  Widget _home(
    CocolyChatController controller,
    CocolyInstallation? installation, {
    required bool wide,
  }) => CocolyChatHome(
    organizationName: installation?.organizationName ?? 'Cocoly',
    intro:
        installation?.intro ??
        const CocolyIntro(
          greeting: 'Hi there 👋',
          heading: 'How can we help?',
          description: 'Start a new conversation.',
        ),
    chatLogoUrl: installation?.chatLogoUrl,
    logoUrl: installation?.logoUrl,
    supportAvailability: installation?.supportAvailability,
    aiAgent: installation?.aiAgent,
    conversations: controller.conversations,
    onSelectConversation: _selectConversation,
    onStart: () => unawaited(_startConversation()),
    onExpand: widget.onExpand,
    onClose: widget.onClose,
    sheetHeader: !widget.dedicatedPage,
    horizontalPadding: widget.dedicatedPage ? 16 : 32,
    desktopHeader: wide,
  );

  Widget _chat(
    CocolyChatController controller,
    CocolyInstallation? installation,
    CocolyConversation? selected, {
    bool wide = false,
  }) {
    final empty = selected == null;
    final conversation =
        selected ??
        CocolyConversation(
          id: 'page-empty',
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
        );
    final savedText = controller.composerText(conversation.id);
    return CocolyChatConversation(
      title: installation?.displayName ?? conversation.title,
      conversationId: conversation.id,
      organizationName: installation?.organizationName ?? 'Cocoly',
      privacyNoticeUrl: wide ? null : installation?.privacyNoticeUrl,
      hasMessageHistory: conversation.lastMessagePreview != null,
      messages: conversation.messages,
      teammateJoins: conversation.teammateJoins,
      visitorName: conversation.visitorName,
      identityProvided: conversation.identityProvided,
      typingNames: conversation.typingNames,
      participants: conversation.participants,
      participantCount: conversation.participantCount,
      lastActiveAt: installation?.lastActiveAt,
      waitingForTeammate: conversation.isWaitingForTeammate,
      closed: conversation.chatStatus == CocolyChatStatus.closed,
      onStartNewConversation: () => unawaited(_startConversation()),
      onDraftChanged: empty ? null : controller.draftChanged,
      onAttachmentChanged: empty ? null : controller.attachmentChanged,
      replyMessage: _replyMessage,
      onReplyMessage:
          empty || conversation.chatStatus == CocolyChatStatus.closed
          ? null
          : (message) => setState(() => _replyMessage = message),
      onClearReply: () => setState(() => _replyMessage = null),
      onCall:
          widget.callPresenter != null && installation?.callingEnabled == true
          ? () => unawaited(_requestCall())
          : null,
      voiceNotesEnabled: installation?.voiceNotesEnabled == true,
      teamMembers: installation?.teamMembers ?? const [],
      teamMemberCount: installation?.teamMemberCount ?? 0,
      aiAgent: conversation.controllerType == CocolyChatControllerType.agent
          ? installation?.aiAgent
          : null,
      suggestedQuestions: installation?.suggestedQuestions ?? const [],
      onSend: empty ? _sendFromEmptyPage : _send,
      identityPromptOpen:
          _identityPromptOpen &&
          conversation.chatStatus == CocolyChatStatus.open,
      identityForCall: _pendingCall,
      identityFields: installation?.identityFields ?? const [],
      onSubmitIdentity: _shareIdentity,
      onCancelIdentity: () => setState(() {
        _identityPromptOpen = false;
        _pendingCall = false;
      }),
      initialDraft: savedText.isNotEmpty ? savedText : _pendingText,
      initialAttachment:
          controller.composerAttachment(conversation.id) ?? _pendingAttachment,
      onRetry: empty || conversation.chatStatus == CocolyChatStatus.closed
          ? null
          : (id) => unawaited(controller.retry(id)),
      onDownloadAttachment: empty ? null : controller.downloadAttachment,
      onComponentResponse:
          empty || conversation.chatStatus == CocolyChatStatus.closed
          ? null
          : (message, response, attachment) => controller.respondToComponent(
              message,
              response,
              attachment: attachment,
            ),
      onExpand: widget.onExpand,
      onClose: widget.onClose,
      sheetHeader: !widget.dedicatedPage,
    );
  }

  Widget _widePage(
    Widget home,
    Widget chat,
    CocolyInstallation? installation,
    CocolyConversation? selected,
  ) => CocolyDotGrid(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 1024
            ? constraints.maxWidth * 0.65
            : constraints.maxWidth - 48;
        final privacyUrl = installation?.privacyNoticeUrl;
        final showPrivacy =
            selected == null ||
            (selected.messages.isEmpty && selected.lastMessagePreview == null);
        return Center(
          child: SizedBox(
            width: width.clamp(0.0, 1280.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: constraints.maxHeight * 0.75,
                  child: Row(
                    children: [
                      Expanded(flex: 35, child: home),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 65,
                        child: Container(
                          decoration: BoxDecoration(
                            color: CocolyChatTheme.surface,
                            border: Border.all(color: CocolyChatTheme.border),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: chat,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(flex: 35, child: SizedBox()),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 65,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (showPrivacy && privacyUrl != null) ...[
                            CocolyChatPrivacyNotice(
                              organizationName:
                                  installation?.organizationName ?? 'Cocoly',
                              url: privacyUrl,
                            ),
                            const SizedBox(height: 4),
                          ],
                          const CocolyChatAttribution(),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final installation = controller.installation;
      final conversation = controller.selectedConversation;
      final wide =
          widget.dedicatedPage && MediaQuery.sizeOf(context).width >= 768;
      _wideDedicatedPage = wide;
      final showConversation = _conversationOpen && conversation != null;
      if ((showConversation || wide) &&
          conversation != null &&
          conversation.unreadCount > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (_conversationOpen || _wideDedicatedPage)) {
            unawaited(controller.markSelectedRead());
          }
        });
      }
      final showNavigation = controller.conversations.isNotEmpty;
      return CocolyChatColorScope(
        color: installation?.primaryColor,
        child: Builder(
          builder: (context) => Material(
            color: CocolyChatTheme.surface,
            child: SafeArea(
              top: widget.dedicatedPage,
              child: Column(
                children: [
                  if (!widget.dedicatedPage &&
                      controller.loadState != CocolyChatLoadState.ready)
                    SizedBox(
                      height: 64,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: CocolyChatSheetHandle(onClose: widget.onClose),
                      ),
                    ),
                  if (widget.dedicatedPage && widget.onClose != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Close chat',
                        onPressed: widget.onClose,
                        icon: const Icon(PhosphorIconsRegular.x),
                      ),
                    ),
                  if (controller.error != null &&
                      controller.loadState == CocolyChatLoadState.ready)
                    MaterialBanner(
                      content: Text(controller.error!),
                      actions: [
                        TextButton(
                          onPressed: controller.clearError,
                          child: const Text('Dismiss'),
                        ),
                      ],
                    ),
                  Expanded(
                    child: switch (controller.loadState) {
                      CocolyChatLoadState.idle || CocolyChatLoadState.loading =>
                        const Center(child: CircularProgressIndicator()),
                      CocolyChatLoadState.error => _loadError(controller),
                      CocolyChatLoadState.ready =>
                        wide
                            ? _widePage(
                                _home(controller, installation, wide: true),
                                _chat(
                                  controller,
                                  installation,
                                  conversation,
                                  wide: true,
                                ),
                                installation,
                                conversation,
                              )
                            : showConversation
                            ? _chat(controller, installation, conversation)
                            : _home(controller, installation, wide: false),
                    },
                  ),
                  if (!wide &&
                      showNavigation &&
                      controller.loadState == CocolyChatLoadState.ready)
                    Container(
                      height: 56,
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: CocolyChatTheme.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          _tab(
                            context: context,
                            icon: PhosphorIconsRegular.house,
                            label: 'Home',
                            selected: !showConversation,
                            onPressed: () =>
                                setState(() => _conversationOpen = false),
                          ),
                          _tab(
                            context: context,
                            icon: PhosphorIconsRegular.chatCircleText,
                            label: 'Conversation',
                            selected: showConversation,
                            onPressed: conversation == null
                                ? null
                                : () {
                                    _soundTracker.seed(conversation);
                                    setState(() => _conversationOpen = true);
                                  },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _loadError(CocolyChatController controller) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            controller.error ?? 'Chat is unavailable.',
            textAlign: TextAlign.center,
            style: CocolyChatTheme.text(15),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => unawaited(controller.load()),
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  Widget _tab({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback? onPressed,
  }) => Expanded(
    child: TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: selected
            ? CocolyChatTheme.primaryText(context)
            : CocolyChatTheme.secondaryText,
        textStyle: CocolyChatTheme.text(
          15,
          weight: selected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    ),
  );
}
