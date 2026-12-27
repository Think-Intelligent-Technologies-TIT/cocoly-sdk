import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:intl/intl.dart';

import '../../cocoly_chat.dart';
import 'chat_composer.dart';
import 'chat_booking_card.dart';
import 'chat_privacy_notice.dart';
import 'chat_attachment_tile.dart';
import 'chat_identity_form.dart';
import 'chat_component_card.dart';
import 'chat_typing_indicator.dart';
import 'chat_last_active_label.dart';
import 'chat_timeline.dart';
import 'chat_sheet_handle.dart';
import 'chat_voice_note_player.dart';
import 'chat_markdown.dart';
import 'chat_conversation_intro.dart';
import 'name_avatar.dart';

typedef _TimelineEntry = ({
  DateTime createdAt,
  CocolyMessage? message,
  CocolyTeammateJoin? join,
});

class CocolyChatConversation extends StatelessWidget {
  const CocolyChatConversation({
    super.key,
    required this.title,
    this.organizationName = 'Cocoly',
    this.privacyNoticeUrl,
    this.hasMessageHistory = false,
    required this.messages,
    this.teammateJoins = const [],
    this.teamMembers = const [],
    this.teamMemberCount = 0,
    this.aiAgent,
    this.onSend,
    this.onRetry,
    this.onExpand,
    this.onClose,
    this.sheetHeader = false,
    this.onDownloadAttachment,
    this.onComponentResponse,
    this.identityPromptOpen = false,
    this.identityForCall = false,
    this.identityFields = const [],
    this.onSubmitIdentity,
    this.onCancelIdentity,
    this.initialDraft = '',
    this.initialAttachment,
    this.suggestedQuestions = const [],
    this.typingNames = const [],
    this.onDraftChanged,
    this.onAttachmentChanged,
    this.participants = const [],
    this.participantCount = 0,
    this.lastActiveAt,
    this.waitingForTeammate = false,
    this.closed = false,
    this.onStartNewConversation,
    this.conversationId,
    this.replyMessage,
    this.onReplyMessage,
    this.onClearReply,
    this.onCall,
    this.voiceNotesEnabled = false,
    this.visitorName,
    this.identityProvided = false,
  });

  final String title;
  final bool voiceNotesEnabled;
  final String? visitorName;
  final bool identityProvided;
  final String organizationName;
  final String? privacyNoticeUrl;
  final bool hasMessageHistory;
  final List<CocolyMessage> messages;
  final List<CocolyTeammateJoin> teammateJoins;
  final List<CocolyTeamMember> teamMembers;
  final int teamMemberCount;
  final CocolyAgent? aiAgent;
  final CocolySendMessage? onSend;
  final ValueChanged<String>? onRetry;
  final VoidCallback? onExpand;
  final VoidCallback? onClose;
  final bool sheetHeader;
  final Future<Uint8List> Function(CocolyMessage)? onDownloadAttachment;
  final Future<bool> Function(
    CocolyMessage,
    CocolyComponentResponse,
    CocolyChatAttachment?,
  )?
  onComponentResponse;
  final bool identityPromptOpen;
  final bool identityForCall;
  final List<String> identityFields;
  final CocolySubmitIdentity? onSubmitIdentity;
  final VoidCallback? onCancelIdentity;
  final String initialDraft;
  final CocolyChatAttachment? initialAttachment;
  final List<String> suggestedQuestions;
  final List<String> typingNames;
  final ValueChanged<String>? onDraftChanged;
  final ValueChanged<CocolyChatAttachment?>? onAttachmentChanged;
  final List<CocolyTeamMember> participants;
  final int participantCount;
  final DateTime? lastActiveAt;
  final bool waitingForTeammate;
  final bool closed;
  final VoidCallback? onStartNewConversation;
  final String? conversationId;
  final CocolyMessage? replyMessage;
  final ValueChanged<CocolyMessage>? onReplyMessage;
  final VoidCallback? onClearReply;
  final VoidCallback? onCall;

  List<_TimelineEntry> _timelineEntries() {
    final entries = <_TimelineEntry>[
      for (final message in messages)
        (createdAt: message.createdAt, message: message, join: null),
      for (final join in teammateJoins)
        (createdAt: join.createdAt, message: null, join: join),
    ];
    int order(_TimelineEntry entry) => entry.join != null
        ? 2
        : entry.message!.fromVisitor
        ? 0
        : 3;
    entries.sort((left, right) {
      final time = left.createdAt.compareTo(right.createdAt);
      return time != 0 ? time : order(left).compareTo(order(right));
    });
    return entries;
  }

  Widget _joinRow(CocolyTeammateJoin join) => Padding(
    key: ValueKey('join-${join.eventId}'),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Semantics(
      label: '${join.name} joined the conversation',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          CocolyNameAvatar(
            name: join.name,
            avatarUrl: join.avatarUrl,
            size: 20,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${join.name} joined the conversation',
              textAlign: TextAlign.center,
              style: CocolyChatTheme.text(
                13,
                color: CocolyChatTheme.secondaryText,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String _senderName(CocolyMessage message) => message.fromVisitor
      ? 'You'
      : message.senderName ??
            (message.senderAgentId != null ? 'AI agent' : 'Team member');

  String? _senderAvatarUrl(CocolyMessage message) {
    final avatar = message.senderAvatar;
    if (avatar != null) {
      return message.senderAgentId != null ||
              message.senderName == aiAgent?.name
          ? cocolyAgentAvatarUrl(avatar)
          : avatar;
    }
    if (aiAgent != null && message.senderName == aiAgent?.name) {
      return cocolyAgentAvatarUrl(aiAgent!.avatar);
    }
    for (final member in teamMembers) {
      if (member.name == message.senderName) return member.avatarUrl;
    }
    return null;
  }

  Widget _messageTime(CocolyMessage message) {
    final color = message.fromVisitor
        ? Colors.white
        : CocolyChatTheme.metadataText;
    final status = message.status;
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              DateFormat('h:mm a', 'en_US').format(message.createdAt.toLocal()),
              style: CocolyChatTheme.text(11, color: color),
            ),
            if (message.fromVisitor &&
                {
                  CocolyMessageStatus.sent,
                  CocolyMessageStatus.delivered,
                  CocolyMessageStatus.read,
                  CocolyMessageStatus.opened,
                }.contains(status)) ...[
              const SizedBox(width: 4),
              Icon(
                status == CocolyMessageStatus.sent
                    ? PhosphorIconsRegular.check
                    : PhosphorIconsRegular.checks,
                size: 13,
                color: color,
                semanticLabel: switch (status) {
                  CocolyMessageStatus.opened => 'Opened',
                  CocolyMessageStatus.read => 'Read',
                  CocolyMessageStatus.delivered => 'Delivered',
                  _ => 'Sent',
                },
              ),
            ],
            if (status == CocolyMessageStatus.sending) ...[
              const SizedBox(width: 4),
              Text('Sending…', style: CocolyChatTheme.text(11, color: color)),
            ],
            if (status == CocolyMessageStatus.failed) ...[
              const SizedBox(width: 4),
              Text('Failed', style: CocolyChatTheme.text(11, color: color)),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showMessageActions(
    BuildContext context,
    CocolyMessage message,
    Offset position,
    double messageTop,
  ) async {
    final canReply =
        message.serverId != null && !closed && onReplyMessage != null;
    final menuHeight =
        (message.text.isNotEmpty ? 40 : 0) + (canReply ? 40 : 0) + 8;
    final topAbove = messageTop - menuHeight - 8;
    final menuTop = topAbove >= 8 ? topAbove : position.dy + 8;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        menuTop,
        MediaQuery.sizeOf(context).width - position.dx,
        MediaQuery.sizeOf(context).height - menuTop,
      ),
      color: CocolyChatTheme.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black12,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: CocolyChatTheme.border),
      ),
      items: [
        if (message.text.isNotEmpty)
          PopupMenuItem(
            value: 'copy',
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  PhosphorIconsRegular.copy,
                  size: 16,
                  color: CocolyChatTheme.foreground,
                ),
                SizedBox(width: 8),
                Text('Copy message', style: CocolyChatTheme.text(14)),
              ],
            ),
          ),
        if (canReply)
          PopupMenuItem(
            value: 'reply',
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  PhosphorIconsRegular.arrowBendUpLeft,
                  size: 16,
                  color: CocolyChatTheme.foreground,
                ),
                SizedBox(width: 8),
                Text('Reply to message', style: CocolyChatTheme.text(14)),
              ],
            ),
          ),
      ],
    );
    if (!context.mounted) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: message.text));
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(const SnackBar(content: Text('Message copied')));
      }
    } else if (action == 'reply') {
      onReplyMessage?.call(message);
    }
  }

  Widget _componentCard(CocolyMessage message) => CocolyChatComponentCard(
    key: ValueKey('component-${message.id}'),
    component: message.component!,
    onRespond: onComponentResponse == null
        ? null
        : (response, attachment) =>
              onComponentResponse!(message, response, attachment),
  );

  CocolyMessage? _replyTarget(String? serverId) {
    if (serverId == null) return null;
    for (final message in messages) {
      if (message.serverId == serverId) return message;
    }
    return null;
  }

  String get _headerTitle {
    String firstName(int index) {
      if (index >= participants.length) return 'Teammate';
      return participants[index].name.trim().split(RegExp(r'\s+')).first;
    }

    if (participantCount == 1) return firstName(0);
    if (participantCount == 2) return '${firstName(0)} and ${firstName(1)}';
    if (participantCount > 2) {
      return '${firstName(0)} and ${participantCount - 1} others';
    }
    return aiAgent?.name ?? title;
  }

  @override
  Widget build(BuildContext context) {
    final timeline = _timelineEntries();
    final latest = timeline.isEmpty ? null : timeline.last;
    return Column(
      children: [
        Container(
          height: sheetHeader ? 64 : 56,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: CocolyChatTheme.border)),
          ),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(top: sheetHeader ? 16 : 0),
                child: Row(
                  children: [
                    CocolyTeamAvatars(
                      members: participantCount > 0
                          ? participants
                          : aiAgent != null
                          ? const []
                          : teamMembers,
                      agent: aiAgent,
                      memberCount: participantCount > 0
                          ? participantCount
                          : aiAgent != null
                          ? 0
                          : teamMemberCount,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _headerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CocolyChatTheme.text(
                              15,
                              weight: FontWeight.w600,
                            ),
                          ),
                          if (participantCount > 0 && lastActiveAt != null)
                            CocolyLastActiveLabel(lastActiveAt: lastActiveAt!),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'View support team',
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        builder: (context) => SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'In conversation',
                                  style: CocolyChatTheme.text(
                                    15,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                if (aiAgent != null)
                                  ListTile(title: Text(aiAgent!.name)),
                                for (final member in participants)
                                  ListTile(
                                    leading: CocolyNameAvatar(
                                      name: member.name,
                                      avatarUrl: member.avatarUrl,
                                      size: 32,
                                    ),
                                    title: Text(member.name),
                                    subtitle: member.email == null
                                        ? null
                                        : Text(member.email!),
                                  ),
                                if (aiAgent == null && participants.isEmpty)
                                  const ListTile(
                                    title: Text(
                                      'No teammates in this conversation yet.',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      icon: const Icon(
                        PhosphorIconsRegular.usersThree,
                        size: 22,
                      ),
                    ),
                    if (onCall != null)
                      IconButton(
                        tooltip: 'Voice call',
                        onPressed: onCall,
                        icon: const Icon(PhosphorIconsRegular.phone, size: 18),
                      ),
                    if (onExpand != null)
                      IconButton(
                        tooltip: 'Expand chat',
                        onPressed: onExpand,
                        icon: const Icon(
                          PhosphorIconsRegular.arrowsOut,
                          size: 20,
                        ),
                      ),
                  ],
                ),
              ),
              if (sheetHeader)
                Positioned(
                  top: 4,
                  left: 0,
                  right: 0,
                  child: Center(child: CocolyChatSheetHandle(onClose: onClose)),
                ),
            ],
          ),
        ),
        Expanded(
          child:
              identityPromptOpen &&
                  onSubmitIdentity != null &&
                  onCancelIdentity != null
              ? CocolyChatIdentityForm(
                  organizationName: organizationName,
                  fields: identityFields,
                  onSubmit: onSubmitIdentity!,
                  onCancel: onCancelIdentity!,
                  forCall: identityForCall,
                )
              : LayoutBuilder(
                  builder: (context, constraints) => CocolyChatTimeline(
                    key: ValueKey('timeline-${conversationId ?? title}'),
                    revision:
                        '${timeline.length}:${latest?.join?.eventId ?? latest?.message?.id ?? ''}:${typingNames.join(',')}:$waitingForTeammate',
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (constraints.maxHeight >= 80)
                        CocolyChatConversationIntro(
                          teamMembers: teamMembers,
                          aiAgent: aiAgent,
                          onCall: closed ? null : onCall,
                        ),
                      if (messages.isEmpty &&
                          !hasMessageHistory &&
                          privacyNoticeUrl != null)
                        CocolyChatPrivacyNotice(
                          organizationName: organizationName,
                          url: privacyNoticeUrl!,
                        ),
                      for (final entry in timeline)
                        if (entry.join case final join?)
                          _joinRow(join)
                        else if (entry.message case final message?)
                          if (message.component != null &&
                              message.text.trim().isEmpty &&
                              message.attachment == null &&
                              message.bookingCard == null)
                            Center(child: _componentCard(message))
                          else
                            GestureDetector(
                              onLongPressStart:
                                  message.text.isNotEmpty ||
                                      (message.serverId != null &&
                                          !closed &&
                                          onReplyMessage != null)
                                  ? (details) => _showMessageActions(
                                      context,
                                      message,
                                      details.globalPosition,
                                      details.globalPosition.dy -
                                          details.localPosition.dy,
                                    )
                                  : null,
                              child: Align(
                                alignment: message.fromVisitor
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (!message.fromVisitor) ...[
                                      CocolyNameAvatar(
                                        name: _senderName(message),
                                        avatarUrl: _senderAvatarUrl(message),
                                        size: 28,
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment: message.fromVisitor
                                            ? CrossAxisAlignment.end
                                            : CrossAxisAlignment.start,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Text(
                                              _senderName(message),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: CocolyChatTheme.text(
                                                12,
                                                weight: FontWeight.w600,
                                                color: CocolyChatTheme
                                                    .secondaryText,
                                              ),
                                            ),
                                          ),
                                          if (message.text.isNotEmpty ||
                                              message.attachment != null ||
                                              message.bookingCard != null)
                                            Container(
                                              constraints: const BoxConstraints(
                                                maxWidth: 300,
                                              ),
                                              margin: const EdgeInsets.only(
                                                bottom: 12,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 10,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: message.fromVisitor
                                                    ? CocolyChatTheme.primaryText(
                                                        context,
                                                      )
                                                    : CocolyChatTheme
                                                          .surfaceSecondary,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  if (_replyTarget(
                                                        message
                                                            .replyToMessageId,
                                                      )
                                                      case final target?)
                                                    Container(
                                                      margin:
                                                          const EdgeInsets.only(
                                                            bottom: 8,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.all(
                                                            8,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color:
                                                            message.fromVisitor
                                                            ? Colors.white
                                                                  .withValues(
                                                                    alpha: 0.12,
                                                                  )
                                                            : CocolyChatTheme
                                                                  .foreground
                                                                  .withValues(
                                                                    alpha: 0.08,
                                                                  ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                      ),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            target.fromVisitor
                                                                ? 'You'
                                                                : target.senderName ??
                                                                      'Team member',
                                                            style: CocolyChatTheme.text(
                                                              12,
                                                              weight: FontWeight
                                                                  .w600,
                                                              color:
                                                                  message
                                                                      .fromVisitor
                                                                  ? Colors.white
                                                                  : CocolyChatTheme
                                                                        .foreground,
                                                            ),
                                                          ),
                                                          Text(
                                                            target
                                                                    .text
                                                                    .isNotEmpty
                                                                ? target.text
                                                                : target
                                                                          .attachment
                                                                          ?.previewLabel ??
                                                                      'Message',
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: CocolyChatTheme.text(
                                                              13,
                                                              color:
                                                                  message
                                                                      .fromVisitor
                                                                  ? Colors.white
                                                                  : CocolyChatTheme
                                                                        .foreground,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  if (message.attachment !=
                                                      null)
                                                    message
                                                                .attachment!
                                                                .displayKind ==
                                                            CocolyAttachmentKind
                                                                .audio
                                                        ? CocolyChatVoiceNotePlayer(
                                                            key: ValueKey(
                                                              'audio-${message.id}',
                                                            ),
                                                            message: message,
                                                            color:
                                                                message
                                                                    .fromVisitor
                                                                ? Colors.white
                                                                : CocolyChatTheme
                                                                      .foreground,
                                                            onLoad:
                                                                onDownloadAttachment,
                                                          )
                                                        : CocolyChatAttachmentTile(
                                                            key: ValueKey(
                                                              'attachment-${message.id}',
                                                            ),
                                                            message: message,
                                                            color:
                                                                message
                                                                    .fromVisitor
                                                                ? Colors.white
                                                                : CocolyChatTheme
                                                                      .foreground,
                                                            onDownload:
                                                                onDownloadAttachment,
                                                          ),
                                                  if (message.attachment !=
                                                          null &&
                                                      message.text.isNotEmpty)
                                                    const SizedBox(height: 8),
                                                  if (message.text.isNotEmpty)
                                                    CocolyChatMarkdown(
                                                      content: message.text,
                                                      style: CocolyChatTheme.text(
                                                        15,
                                                        color:
                                                            message.fromVisitor
                                                            ? Colors.white
                                                            : CocolyChatTheme
                                                                  .foreground,
                                                      ),
                                                    ),
                                                  if (message.bookingCard !=
                                                      null) ...[
                                                    const SizedBox(height: 8),
                                                    CocolyChatBookingCard(
                                                      booking:
                                                          message.bookingCard!,
                                                    ),
                                                  ],
                                                  _messageTime(message),
                                                ],
                                              ),
                                            ),
                                          if (message.component != null)
                                            _componentCard(message),
                                          if (message.status ==
                                              CocolyMessageStatus.failed)
                                            TextButton.icon(
                                              onPressed: onRetry == null
                                                  ? null
                                                  : () => onRetry!(message.id),
                                              icon: const Icon(
                                                PhosphorIconsRegular
                                                    .arrowClockwise,
                                                size: 14,
                                              ),
                                              label: const Text(
                                                'Not sent · Retry',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (message.fromVisitor) ...[
                                      const SizedBox(width: 8),
                                      CocolyNameAvatar(
                                        name: visitorName ?? 'You',
                                        size: 28,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                      if (typingNames.isNotEmpty)
                        CocolyChatTypingIndicator(names: typingNames),
                      if (waitingForTeammate)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (teamMembers.isNotEmpty) ...[
                                CocolyTeamAvatars(
                                  members: teamMembers,
                                  size: 24,
                                  overlap: 8,
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text(
                                'Waiting for a teammate',
                                style: CocolyChatTheme.text(
                                  13,
                                  color: CocolyChatTheme.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        if (closed)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: CocolyChatTheme.border)),
            ),
            child: Column(
              children: [
                Text(
                  'Chat closed',
                  style: CocolyChatTheme.text(15, weight: FontWeight.w600),
                ),
                Text(
                  'Start a new chat if you need more help.',
                  style: CocolyChatTheme.text(
                    12,
                    color: CocolyChatTheme.secondaryText,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onStartNewConversation,
                  icon: const Icon(PhosphorIconsRegular.plus, size: 15),
                  label: Text(
                    'Start a new conversation',
                    style: CocolyChatTheme.text(
                      13,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: CocolyChatTheme.primaryText(context),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          )
        else if (!identityPromptOpen)
          CocolyChatComposer(
            key: ValueKey('composer-${conversationId ?? title}'),
            onSend: onSend,
            visitorName: visitorName?.trim().isNotEmpty == true
                ? visitorName!.trim()
                : identityProvided
                ? 'You'
                : 'Anonymous',
            voiceNotesEnabled: voiceNotesEnabled,
            initialText: initialDraft,
            initialAttachment: initialAttachment,
            suggestedQuestions: messages.isEmpty && !hasMessageHistory
                ? suggestedQuestions
                : const [],
            onDraftChanged: onDraftChanged,
            onAttachmentChanged: onAttachmentChanged,
            replyMessage: replyMessage,
            onClearReply: onClearReply,
          ),
      ],
    );
  }
}
