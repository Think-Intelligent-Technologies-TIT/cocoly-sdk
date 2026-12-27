import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../cocoly_chat.dart';

/// The 56 px launcher used by the website widget, rendered with native controls.
class CocolyChatBubble extends StatelessWidget {
  const CocolyChatBubble({
    super.key,
    required this.onPressed,
    this.unreadCount = 0,
  });

  final VoidCallback onPressed;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: unreadCount > 0
          ? 'Open live chat, $unreadCount unread ${unreadCount == 1 ? 'message' : 'messages'}'
          : 'Open live chat',
      child: SizedBox(
        width: 64,
        height: 65,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: CocolyChatTheme.launcher(context),
              elevation: 4,
              shadowColor: const Color(0x33201428),
              borderRadius: BorderRadius.circular(28),
              child: InkWell(
                onTap: onPressed,
                borderRadius: BorderRadius.circular(28),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: Center(
                    child: SvgPicture.asset(
                      CocolyAssets.chatIcon,
                      package: CocolyAssets.package,
                      width: 24,
                      height: 24,
                      colorFilter: const ColorFilter.mode(
                        Colors.white,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              bottom: 0,
              child: CustomPaint(
                size: const Size(20, 16),
                painter: _ChatTailPainter(CocolyChatTheme.launcher(context)),
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                top: -4,
                right: 4,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: CocolyChatTheme.error,
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    style: CocolyChatTheme.text(
                      12,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChatTailPainter extends CustomPainter {
  const _ChatTailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(20, 0)
      ..lineTo(8, 14)
      ..quadraticBezierTo(6, 16, 4, 13)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ChatTailPainter oldDelegate) =>
      color != oldDelegate.color;
}
