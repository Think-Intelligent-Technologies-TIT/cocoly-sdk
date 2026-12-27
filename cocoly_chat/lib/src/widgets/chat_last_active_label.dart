import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/chat_theme.dart';

String cocolyLastActiveLabel(DateTime lastActiveAt, DateTime now) {
  final minutes = now.difference(lastActiveAt).inMinutes.clamp(0, 1 << 30);
  if (minutes < 2) return 'Active now';
  if (minutes < 60) return 'Last active $minutes min ago';
  final hours = minutes ~/ 60;
  if (hours < 24) return 'Last active $hours hr ago';
  final days = hours ~/ 24;
  return 'Last active $days ${days == 1 ? 'day' : 'days'} ago';
}

class CocolyLastActiveLabel extends StatefulWidget {
  const CocolyLastActiveLabel({super.key, required this.lastActiveAt});

  final DateTime lastActiveAt;

  @override
  State<CocolyLastActiveLabel> createState() => _CocolyLastActiveLabelState();
}

class _CocolyLastActiveLabelState extends State<CocolyLastActiveLabel> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    cocolyLastActiveLabel(widget.lastActiveAt, _now),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: CocolyChatTheme.text(13, color: CocolyChatTheme.secondaryText),
  );
}
