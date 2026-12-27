import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:intl/intl.dart';

import '../../cocoly_chat.dart';
import 'chat_typing_indicator.dart';
import 'chat_away_card.dart';
import 'dot_grid.dart';
import 'chat_sheet_handle.dart';
import 'name_avatar.dart';

class CocolyChatHome extends StatelessWidget {
  const CocolyChatHome({
    super.key,
    required this.organizationName,
    required this.intro,
    required this.onStart,
    this.conversations = const [],
    this.onSelectConversation,
    this.onExpand,
    this.onClose,
    this.sheetHeader = false,
    this.desktopHeader = false,
    this.horizontalPadding = 32,
    this.bottomPadding = 16,
    this.chatLogoUrl,
    this.logoUrl,
    this.supportAvailability,
    this.aiAgent,
  });

  final String organizationName;
  final CocolyIntro intro;
  final VoidCallback onStart;
  final List<CocolyConversation> conversations;
  final ValueChanged<String>? onSelectConversation;
  final VoidCallback? onExpand;
  final VoidCallback? onClose;
  final bool sheetHeader;
  final bool desktopHeader;
  final double horizontalPadding;
  final double bottomPadding;
  final String? chatLogoUrl;
  final String? logoUrl;
  final CocolySupportAvailability? supportAvailability;
  final CocolyAgent? aiAgent;

  @override
  Widget build(BuildContext context) {
    final brandLogo = chatLogoUrl ?? logoUrl;
    final openConversations = conversations
        .where((item) => item.chatStatus == CocolyChatStatus.open)
        .toList(growable: false);
    final closedConversations = conversations
        .where(
          (item) =>
              item.chatStatus == CocolyChatStatus.closed &&
              item.lastMessagePreview != null,
        )
        .toList(growable: false);
    final isEmpty = openConversations.isEmpty && closedConversations.isEmpty;
    return ColoredBox(
      color: CocolyChatTheme.surface,
      child: CocolyDotGrid(
        child: Column(
          children: [
            SizedBox(
              height: desktopHeader
                  ? 80
                  : sheetHeader
                  ? 64
                  : 56,
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      sheetHeader ? 16 : 0,
                      16,
                      0,
                    ),
                    child: Row(
                      children: [
                        if (brandLogo != null)
                          Image.network(
                            brandLogo,
                            height: 32,
                            width: 32,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                const Icon(PhosphorIconsRegular.buildings),
                          )
                        else
                          const Icon(PhosphorIconsRegular.buildings, size: 24),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            organizationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CocolyChatTheme.text(
                              17,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!isEmpty) ...[
                          SizedBox(
                            height: 32,
                            child: FilledButton.icon(
                              onPressed: onStart,
                              icon: const Icon(
                                PhosphorIconsRegular.plus,
                                size: 15,
                              ),
                              label: Text(
                                'Start new',
                                style: CocolyChatTheme.text(
                                  13,
                                  weight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: CocolyChatTheme.primaryText(
                                  context,
                                ),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(
                                  horizontal: desktopHeader ? 8 : 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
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
                      child: Center(
                        child: CocolyChatSheetHandle(onClose: onClose),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          0,
                          horizontalPadding,
                          bottomPadding,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight - bottomPadding,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                intro.greeting,
                                style: CocolyChatTheme.text(
                                  17,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                intro.heading,
                                style: CocolyChatTheme.text(
                                  17,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                intro.description,
                                style: CocolyChatTheme.text(
                                  13,
                                  color: CocolyChatTheme.secondaryText,
                                ),
                              ),
                              if (supportAvailability?.isAway == true) ...[
                                const SizedBox(height: 20),
                                CocolyChatAwayCard(
                                  availability: supportAvailability!,
                                  onNewConversation: onStart,
                                ),
                              ] else ...[
                                const SizedBox(height: 16),
                                SizedBox(
                                  height: 40,
                                  child: FilledButton.icon(
                                    onPressed: onStart,
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          CocolyChatTheme.primaryText(context),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                    icon: const Icon(
                                      PhosphorIconsRegular.plus,
                                      size: 16,
                                    ),
                                    label: Text(
                                      'Start new chat',
                                      style: CocolyChatTheme.text(
                                        15,
                                        weight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(8, 8, 8, bottomPadding),
                      children: [
                        for (final conversation in openConversations)
                          _conversationRow(context, conversation),
                        if (closedConversations.isNotEmpty)
                          _CocolyPreviousConversations(
                            key: const PageStorageKey('previous-conversations'),
                            rows: [
                              for (final conversation in closedConversations)
                                _conversationRow(context, conversation),
                            ],
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conversationRow(
    BuildContext context,
    CocolyConversation conversation,
  ) => Semantics(
    button: onSelectConversation != null,
    label: [
      _conversationLabel(conversation),
      conversation.typingNames.isNotEmpty
          ? cocolyTypingLabel(conversation.typingNames)
          : conversation.lastMessagePreview?.isNotEmpty == true
          ? conversation.lastMessagePreview!
          : 'Send a message to get started',
      if (conversation.unreadCount > 0)
        '${conversation.unreadCount} unread ${conversation.unreadCount == 1 ? 'message' : 'messages'}',
      if (conversation.chatStatus == CocolyChatStatus.closed) 'Closed',
      cocolyListTime(conversation.updatedAt),
    ].join(', '),
    onTap: onSelectConversation == null
        ? null
        : () => onSelectConversation!(conversation.id),
    child: ExcludeSemantics(
      child: _conversationRowVisual(context, conversation),
    ),
  );

  Widget _conversationRowVisual(
    BuildContext context,
    CocolyConversation conversation,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onSelectConversation == null
            ? null
            : () => onSelectConversation!(conversation.id),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: _conversationAvatar(context, conversation),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _conversationLabel(conversation),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CocolyChatTheme.text(
                              15,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          cocolyListTime(conversation.updatedAt),
                          style: CocolyChatTheme.text(
                            12,
                            color: CocolyChatTheme.secondaryText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.typingNames.isNotEmpty
                                ? cocolyTypingLabel(conversation.typingNames)
                                : conversation.lastMessagePreview?.isNotEmpty ==
                                      true
                                ? conversation.lastMessagePreview!
                                : 'Send a message to get started',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CocolyChatTheme.text(
                              13,
                              color: CocolyChatTheme.secondaryText,
                            ),
                          ),
                        ),
                        if (conversation.unreadCount > 0) ...[
                          const SizedBox(width: 8),
                          _unreadBadge(conversation.unreadCount),
                        ],
                        if (conversation.chatStatus ==
                            CocolyChatStatus.closed) ...[
                          const SizedBox(width: 8),
                          _closedBadge(),
                        ],
                      ],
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

  Widget _conversationAvatar(
    BuildContext context,
    CocolyConversation conversation,
  ) {
    final agent = conversation.controllerType == CocolyChatControllerType.agent
        ? aiAgent
        : null;
    if (conversation.participantCount > 0 || agent != null) {
      return CocolyTeamAvatars(
        members: conversation.participants,
        memberCount: conversation.participantCount,
        agent: agent,
        size: 32,
        overlap: 8,
      );
    }
    return SizedBox(
      width: 32,
      height: 32,
      child: Icon(
        PhosphorIconsRegular.chatCircleText,
        size: 28,
        color: CocolyChatTheme.primaryText(context),
      ),
    );
  }

  Widget _unreadBadge(int unreadCount) => Semantics(
    label: '$unreadCount unread ${unreadCount == 1 ? 'message' : 'messages'}',
    child: Container(
      constraints: const BoxConstraints(minWidth: 20),
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CocolyChatTheme.error,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        unreadCount > 9 ? '9+' : '$unreadCount',
        style: CocolyChatTheme.text(
          11,
          weight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    ),
  );

  Widget _closedBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      border: Border.all(color: CocolyChatTheme.border),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      'Closed',
      style: CocolyChatTheme.text(11, color: CocolyChatTheme.secondaryText),
    ),
  );

  String _conversationLabel(CocolyConversation conversation) {
    String firstName(int index) {
      if (index >= conversation.participants.length) return 'Teammate';
      final name = conversation.participants[index].name.trim();
      return name.isEmpty ? 'Teammate' : name.split(RegExp(r'\s+')).first;
    }

    final count = conversation.participantCount;
    if (count == 1) return firstName(0);
    if (count == 2) return '${firstName(0)} and ${firstName(1)}';
    if (count > 2) return '${firstName(0)} and ${count - 1} others';
    return conversation.lastMessagePreview?.isNotEmpty == true
        ? 'Chat with $organizationName'
        : 'New conversation';
  }
}

String cocolyListTime(DateTime updatedAt, {DateTime? now}) {
  final local = updatedAt.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  bool sameDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
  if (sameDay(local, today)) return DateFormat('h:mm a', 'en_US').format(local);
  if (sameDay(local, DateTime(today.year, today.month, today.day - 1))) {
    return 'Yesterday';
  }
  return DateFormat(
    local.year == today.year ? 'MMM d' : 'MMM d, y',
    'en_US',
  ).format(local);
}

class _CocolyPreviousConversations extends StatefulWidget {
  const _CocolyPreviousConversations({super.key, required this.rows});

  final List<Widget> rows;

  @override
  State<_CocolyPreviousConversations> createState() =>
      _CocolyPreviousConversationsState();
}

class _CocolyPreviousConversationsState
    extends State<_CocolyPreviousConversations> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Semantics(
        button: true,
        label: 'Previous conversations',
        expanded: _expanded,
        onTap: _toggleExpanded,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: _toggleExpanded,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    PhosphorIconsRegular.clockCounterClockwise,
                    size: 18,
                    color: CocolyChatTheme.secondaryText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Previous conversations',
                      style: CocolyChatTheme.text(15, weight: FontWeight.w500),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(PhosphorIconsRegular.caretDown, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (_expanded) ...widget.rows,
    ],
  );

  void _toggleExpanded() => setState(() => _expanded = !_expanded);
}
