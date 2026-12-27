import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../installation_client.dart';
import '../models/chat_invitation.dart';
import '../theme/chat_theme.dart';
import 'name_avatar.dart';

/// The native counterpart of the website invitation shown before chat opens.
class CocolyChatInvitationCard extends StatefulWidget {
  const CocolyChatInvitationCard({
    super.key,
    required this.installation,
    required this.rule,
    required this.onOpen,
    required this.onSend,
    required this.onDismiss,
    this.onCall,
  });

  final CocolyInstallation installation;
  final CocolyInvitationRule rule;
  final VoidCallback onOpen;
  final ValueChanged<String> onSend;
  final VoidCallback onDismiss;
  final VoidCallback? onCall;

  @override
  State<CocolyChatInvitationCard> createState() =>
      _CocolyChatInvitationCardState();
}

class _CocolyChatInvitationCardState extends State<CocolyChatInvitationCard>
    with WidgetsBindingObserver {
  final _draft = TextEditingController();
  final _focus = FocusNode();
  Timer? _rotation;
  int _index = 0;
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _draft.addListener(_onDraftChanged);
    _focus.addListener(_scheduleRotation);
    _scheduleRotation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _scheduleRotation();
  }

  @override
  void didUpdateWidget(covariant CocolyChatInvitationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rule.id != widget.rule.id) {
      _index = 0;
      _scheduleRotation();
    }
  }

  void _onDraftChanged() {
    _scheduleRotation();
    setState(() {});
  }

  void _scheduleRotation() {
    _rotation?.cancel();
    if (!_appActive ||
        _focus.hasFocus ||
        _draft.text.isNotEmpty ||
        widget.rule.messages.length < 2) {
      return;
    }
    _rotation = Timer.periodic(Duration(seconds: widget.rule.rotationSeconds), (
      _,
    ) {
      if (!mounted || !TickerMode.of(context)) return;
      setState(() => _index = (_index + 1) % widget.rule.messages.length);
    });
  }

  void _send() {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
  }

  @override
  void dispose() {
    _rotation?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _draft.removeListener(_onDraftChanged);
    _focus.removeListener(_scheduleRotation);
    _draft.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final installation = widget.installation;
    final agent = installation.aiAgent;
    final name = agent?.name ?? installation.displayName;
    final buttonAccent = CocolyChatTheme.primaryText(context);
    final buttons = widget.rule.buttons.isEmpty
        ? const [
            CocolyInvitationButton(
              id: 'default',
              label: 'Chat with sales now',
              action: CocolyInvitationAction.chat,
              style: CocolyInvitationButtonStyle.filled,
              url: '',
            ),
          ]
        : widget.rule.buttons;
    return Material(
      color: CocolyChatTheme.surface,
      elevation: 3,
      shadowColor: const Color(0x18201428),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: CocolyChatTheme.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: CocolyChatTheme.text(
                          15,
                          weight: FontWeight.w600,
                        ),
                      ),
                      if (agent != null)
                        Text(
                          installation.displayName,
                          style: CocolyChatTheme.text(
                            12,
                            color: CocolyChatTheme.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Close invitation',
                    onPressed: widget.onDismiss,
                    icon: const Icon(PhosphorIconsRegular.x, size: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: widget.onCall == null
                  ? CocolyNameAvatar(
                      name: name,
                      avatarUrl: agent == null
                          ? null
                          : cocolyAgentAvatarUrl(agent.avatar),
                      size: 40,
                    )
                  : OutlinedButton.icon(
                      onPressed: widget.onCall,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
                        side: const BorderSide(color: CocolyChatTheme.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: CocolyNameAvatar(
                        name: name,
                        avatarUrl: agent == null
                            ? null
                            : cocolyAgentAvatarUrl(agent.avatar),
                        size: 28,
                      ),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(PhosphorIconsRegular.phone, size: 16),
                          const SizedBox(width: 6),
                          Text('Audio call', style: CocolyChatTheme.text(13)),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            if (widget.rule.messages.isNotEmpty)
              Text(
                widget.rule.messages[_index % widget.rule.messages.length],
                style: CocolyChatTheme.text(14, height: 1.5),
              ),
            const SizedBox(height: 12),
            for (final button in buttons) ...[
              SizedBox(
                height: 28,
                child: OutlinedButton(
                  onPressed: button.action == CocolyInvitationAction.chat
                      ? widget.onOpen
                      : () {
                          final uri = Uri.tryParse(button.url);
                          if (uri != null &&
                              (uri.scheme == 'https' || uri.scheme == 'http')) {
                            unawaited(
                              launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              ),
                            );
                          }
                        },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor:
                        button.style == CocolyInvitationButtonStyle.filled
                        ? buttonAccent
                        : Colors.white,
                    foregroundColor:
                        button.style == CocolyInvitationButtonStyle.filled
                        ? Colors.white
                        : CocolyChatTheme.foreground,
                    side: BorderSide(
                      color: button.style == CocolyInvitationButtonStyle.filled
                          ? buttonAccent
                          : CocolyChatTheme.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: CocolyChatTheme.text(
                      13,
                      weight: FontWeight.w600,
                    ),
                  ),
                  child: Text(
                    button.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: 4),
            ],
            const SizedBox(height: 4),
            Container(
              height: 46,
              padding: const EdgeInsets.only(left: 12, right: 5),
              decoration: BoxDecoration(
                border: Border.all(color: CocolyChatTheme.border, width: 2),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _draft,
                      focusNode: _focus,
                      maxLength: 4000,
                      onSubmitted: (_) => _send(),
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: 'Ask $name a question…',
                        counterText: '',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      style: CocolyChatTheme.text(15),
                    ),
                  ),
                  if (widget.onCall != null)
                    IconButton(
                      tooltip: 'Start audio call',
                      onPressed: widget.onCall,
                      icon: const Icon(PhosphorIconsRegular.phone, size: 20),
                    ),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton.filled(
                      padding: EdgeInsets.zero,
                      tooltip: 'Send invitation message',
                      onPressed: _draft.text.trim().isEmpty ? null : _send,
                      style: IconButton.styleFrom(
                        backgroundColor: buttonAccent,
                        disabledBackgroundColor:
                            CocolyChatTheme.surfaceSecondary,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(
                        PhosphorIconsRegular.arrowRight,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
