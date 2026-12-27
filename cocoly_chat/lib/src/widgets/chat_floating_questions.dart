import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../theme/chat_theme.dart';

/// The website launcher's suggested questions, placed beside the native bubble.
class CocolyChatFloatingQuestions extends StatelessWidget {
  const CocolyChatFloatingQuestions({
    super.key,
    required this.questions,
    required this.onSelect,
    required this.onDismiss,
  });

  final List<String> questions;
  final ValueChanged<String> onSelect;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: (screen.width - 112).clamp(0, 300).toDouble(),
        maxHeight: (screen.height - 40).clamp(0, double.infinity).toDouble(),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: 'Hide suggested questions',
                onTap: onDismiss,
                child: ExcludeSemantics(
                  child: Tooltip(
                    message: 'Hide suggested questions',
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: onDismiss,
                        borderRadius: BorderRadius.circular(12),
                        child: const SizedBox(
                          width: 24,
                          height: 24,
                          child: Icon(PhosphorIconsRegular.x, size: 14),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              for (final (index, question) in questions.indexed) ...[
                const SizedBox(height: 8),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Semantics(
                      button: true,
                      label: question,
                      onTap: () => onSelect(question),
                      child: ExcludeSemantics(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33201428),
                                offset: Offset(0, 4),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              onTap: () => onSelect(question),
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: Text(
                                  question,
                                  style: CocolyChatTheme.text(
                                    14,
                                    weight: FontWeight.w600,
                                    color: const Color(0xFF171421),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (index == questions.length - 1)
                      Positioned(
                        right: -9,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: CustomPaint(
                            size: const Size(14, 20),
                            painter: _QuestionTailPainter(),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestionTailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(13, 8)
      ..quadraticBezierTo(15, 10, 13, 12)
      ..lineTo(0, 20)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
