import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/chat_theme.dart';
import 'name_avatar.dart';

String cocolyTypingLabel(List<String> names) => switch (names.length) {
  1 => '${names.single} is typing…',
  2 => '${names[0]} and ${names[1]} are typing…',
  _ => '${names.first} and ${names.length - 1} others are typing…',
};

class CocolyChatTypingIndicator extends StatefulWidget {
  const CocolyChatTypingIndicator({super.key, required this.names});

  final List<String> names;

  @override
  State<CocolyChatTypingIndicator> createState() =>
      _CocolyChatTypingIndicatorState();
}

class _CocolyChatTypingIndicatorState extends State<CocolyChatTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = cocolyTypingLabel(widget.names);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: true,
      label: label,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: widget.names.length > 1 ? 48 : 32,
              height: 30,
              child: Stack(
                children: [
                  for (
                    var index = 0;
                    index < widget.names.length && index < 2;
                    index++
                  )
                    Positioned(
                      left: index * 16,
                      top: 0,
                      child: CocolyNameAvatar(
                        name: widget.names[index],
                        size: 28,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  color: CocolyChatTheme.surfaceSecondary,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                    bottomLeft: Radius.circular(4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CocolyChatTheme.text(
                        12,
                        color: CocolyChatTheme.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ExcludeSemantics(
                      child: AnimatedBuilder(
                        animation: _motion,
                        builder: (context, _) => Row(
                          children: [
                            for (var index = 0; index < 3; index++) ...[
                              if (index > 0) const SizedBox(width: 4),
                              Transform.translate(
                                offset: Offset(
                                  0,
                                  reduceMotion
                                      ? 0
                                      : -2 *
                                            math.max(
                                              0,
                                              math.sin(
                                                2 *
                                                    math.pi *
                                                    (_motion.value -
                                                        index * 0.16),
                                              ),
                                            ),
                                ),
                                child: const CircleAvatar(
                                  radius: 3,
                                  backgroundColor:
                                      CocolyChatTheme.secondaryText,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
