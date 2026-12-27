import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../installation_client.dart';

/// Native rendering of the Cocoly member avatar's face and name color.
class CocolyNameAvatar extends StatelessWidget {
  const CocolyNameAvatar({
    super.key,
    required this.name,
    this.size = 40,
    this.avatarUrl,
  });

  final String name;
  final double size;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final uri = avatarUrl == null ? null : Uri.tryParse(avatarUrl!);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      return ClipOval(
        child: Image.network(
          uri.toString(),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _face(),
        ),
      );
    }
    return _face();
  }

  Widget _face() =>
      CustomPaint(size: Size.square(size), painter: _NameAvatarPainter(name));
}

class _NameAvatarPainter extends CustomPainter {
  const _NameAvatarPainter(this.name);

  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    var hash = 2166136261;
    for (final codePoint in name.trim().toLowerCase().runes) {
      hash = ((hash ^ codePoint) * 16777619) & 0xffffffff;
    }
    final color = HSLColor.fromAHSL(
      1,
      (hash % 360).toDouble(),
      (58 + ((hash >> 9) % 15)) / 100,
      (63 + ((hash >> 17) % 9)) / 100,
    ).toColor();
    final scale = size.width / 64;
    canvas.save();
    canvas.scale(scale);
    canvas.drawCircle(const Offset(32, 32), 32, Paint()..color = color);
    final face = Paint()..color = const Color(0xFF24352B);
    canvas.drawCircle(const Offset(23, 28), 2.2, face);
    canvas.drawCircle(const Offset(41, 28), 2.2, face);
    final smile = Path()
      ..moveTo(25, 38.5)
      ..cubicTo(26.7, 41.9, 29.1, 43.6, 32, 43.6)
      ..cubicTo(34.9, 43.6, 37.3, 41.9, 39, 38.5);
    canvas.drawPath(
      smile,
      Paint()
        ..color = const Color(0xFF24352B)
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NameAvatarPainter oldDelegate) =>
      oldDelegate.name != name;
}

class CocolyTeamAvatars extends StatelessWidget {
  const CocolyTeamAvatars({
    super.key,
    required this.members,
    this.agent,
    this.size = 36,
    this.overlap = 8,
    this.memberCount,
  });

  final List<CocolyTeamMember> members;
  final CocolyAgent? agent;
  final double size;
  final double overlap;
  final int? memberCount;

  @override
  Widget build(BuildContext context) {
    final visible = members.take(3).toList();
    final remaining = (memberCount ?? members.length) - visible.length;
    if (visible.isEmpty && agent == null) {
      return SizedBox(
        width: size,
        height: size,
        child: const Icon(PhosphorIconsRegular.usersThree),
      );
    }
    final count =
        visible.length + (remaining > 0 ? 1 : 0) + (agent == null ? 0 : 1);
    return SizedBox(
      width: size + (count - 1) * (size - overlap),
      height: size,
      child: Stack(
        children: [
          for (var index = 0; index < visible.length; index++)
            Positioned(
              left: index * (size - overlap),
              child: _ring(
                CocolyNameAvatar(
                  name: visible[index].name,
                  avatarUrl: visible[index].avatarUrl,
                  size: size - 4,
                ),
              ),
            ),
          if (remaining > 0)
            Positioned(
              left: visible.length * (size - overlap),
              child: _ring(
                CircleAvatar(
                  backgroundColor: const Color(0xFFF4F3F8),
                  child: Text(
                    '+$remaining',
                    style: TextStyle(
                      fontSize: size * 0.32,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF615E69),
                    ),
                  ),
                ),
              ),
            ),
          if (agent != null)
            Positioned(
              left:
                  (visible.length + (remaining > 0 ? 1 : 0)) * (size - overlap),
              child: _ring(
                CocolyNameAvatar(
                  name: agent!.name,
                  avatarUrl: cocolyAgentAvatarUrl(agent!.avatar),
                  size: size - 4,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ring(Widget child) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(2),
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
    child: child,
  );
}

String? cocolyAgentAvatarUrl(String avatar) {
  if (avatar.startsWith('https://')) return avatar;
  if (RegExp(r'^ai-avatar-(0[1-9]|1[0-9]|20)$').hasMatch(avatar)) {
    return 'https://usecocoly.app/assets/ai-avatars/avatar-${avatar.substring(10)}.png';
  }
  return null;
}
