import 'package:flutter/material.dart';

/// Keeps the latest message visible without pulling readers away from history.
class CocolyChatTimeline extends StatefulWidget {
  const CocolyChatTimeline({
    super.key,
    required this.children,
    required this.revision,
    this.padding = const EdgeInsets.all(16),
  });

  final List<Widget> children;
  final Object revision;
  final EdgeInsetsGeometry padding;

  @override
  State<CocolyChatTimeline> createState() => _CocolyChatTimelineState();
}

class _CocolyChatTimelineState extends State<CocolyChatTimeline> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToLatest());
  }

  @override
  void didUpdateWidget(covariant CocolyChatTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision == widget.revision) return;
    final follow =
        !_scroll.hasClients ||
        _scroll.position.maxScrollExtent - _scroll.offset < 80;
    if (follow) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToLatest());
    }
  }

  void _jumpToLatest() {
    if (!mounted || !_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: _scroll,
    padding: widget.padding,
    children: widget.children,
  );
}
