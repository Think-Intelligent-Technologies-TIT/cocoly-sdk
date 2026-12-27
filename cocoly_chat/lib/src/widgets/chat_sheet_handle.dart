import 'package:flutter/material.dart';

/// Compact chat header handle. The sheet remains swipe dismissible, while a
/// tap and screen reader action provide an explicit close control.
class CocolyChatSheetHandle extends StatelessWidget {
  const CocolyChatSheetHandle({super.key, this.onClose});

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onClose != null,
    label: 'Close chat',
    onTap: onClose,
    child: ExcludeSemantics(
      child: Tooltip(
        message: 'Close chat',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onClose,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 64,
              height: 20,
              child: Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB8B5C1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
