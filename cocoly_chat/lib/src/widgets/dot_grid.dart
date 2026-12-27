import 'package:flutter/material.dart';

import '../theme/chat_theme.dart';

/// Native version of the public chat page's 20 px dot grid.
class CocolyDotGrid extends StatelessWidget {
  const CocolyDotGrid({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _DotGridPainter(), child: child);
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 20.0;
    final paint = Paint()
      ..color = CocolyChatTheme.secondaryText.withValues(alpha: 0.084);
    for (var x = 0.0; x < size.width; x += spacing) {
      for (var y = 0.0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
