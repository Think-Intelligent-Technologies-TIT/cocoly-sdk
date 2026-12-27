import 'dart:math' as math;

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../cocoly_chat.dart';

List<CategoryEmoji> _englishEmojiSet(Locale _) => emojiSetEnglish;

/// Searchable native emoji picker anchored above the composer action.
class CocolyChatEmojiPicker extends StatefulWidget {
  const CocolyChatEmojiPicker({
    super.key,
    required this.onSelect,
    this.enabled = true,
  });

  final ValueChanged<String> onSelect;
  final bool enabled;

  @override
  State<CocolyChatEmojiPicker> createState() => _CocolyChatEmojiPickerState();
}

class _CocolyChatEmojiPickerState extends State<CocolyChatEmojiPicker> {
  final _buttonKey = GlobalKey();
  OverlayEntry? _entry;

  @override
  void didUpdateWidget(covariant CocolyChatEmojiPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _close();
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  void _close() {
    final entry = _entry;
    _entry = null;
    entry?.remove();
    entry?.dispose();
  }

  void _toggle() {
    if (_entry != null) {
      _close();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled && _entry == null) _open();
    });
  }

  void _open() {
    final overlay = Overlay.of(context);
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final buttonBox =
        _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (overlayBox == null || buttonBox == null) return;
    final origin = buttonBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final size = overlayBox.size;
    final width = math.min(320.0, size.width - 32);
    final aboveSpace = origin.dy - 16;
    final belowSpace = size.height - origin.dy - buttonBox.size.height - 16;
    final showAbove = aboveSpace >= 220 || aboveSpace >= belowSpace;
    final height = math.min(
      360.0,
      math.max(0.0, showAbove ? aboveSpace : belowSpace),
    );
    if (width <= 0 || height < 160) return;
    final left = origin.dx.clamp(16.0, size.width - width - 16);
    final top = showAbove
        ? origin.dy - height - 8
        : origin.dy + buttonBox.size.height + 8;
    final position = top.clamp(8.0, size.height - height - 8);
    _entry = OverlayEntry(
      builder: (context) => Focus(
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            _close();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: ModalBarrier(
                dismissible: true,
                onDismiss: _close,
                semanticsLabel: 'Dismiss emoji picker',
              ),
            ),
            Positioned(
              left: left,
              top: position,
              width: width,
              height: height,
              child: Container(
                decoration: BoxDecoration(
                  color: CocolyChatTheme.surface,
                  border: Border.all(color: CocolyChatTheme.border),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F201428),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: EmojiPicker(
                  onEmojiSelected: (_, emoji) {
                    widget.onSelect(emoji.emoji);
                    _close();
                  },
                  config: Config(
                    height: height,
                    emojiSet: _englishEmojiSet,
                    emojiTextStyle: const TextStyle(
                      fontFamilyFallback: [
                        'Apple Color Emoji',
                        'Noto Color Emoji',
                      ],
                    ),
                    emojiViewConfig: const EmojiViewConfig(
                      columns: 7,
                      backgroundColor: CocolyChatTheme.surface,
                    ),
                    categoryViewConfig: CategoryViewConfig(
                      initCategory: Category.SMILEYS,
                      backgroundColor: CocolyChatTheme.surface,
                      indicatorColor: CocolyChatTheme.primaryText(context),
                      iconColor: CocolyChatTheme.secondaryText,
                      iconColorSelected: CocolyChatTheme.primaryText(context),
                    ),
                    bottomActionBarConfig: BottomActionBarConfig(
                      backgroundColor: CocolyChatTheme.surface,
                      buttonColor: CocolyChatTheme.surfaceSecondary,
                      buttonIconColor: CocolyChatTheme.primaryText(context),
                      showBackspaceButton: false,
                    ),
                    searchViewConfig: const SearchViewConfig(
                      backgroundColor: CocolyChatTheme.surface,
                      buttonIconColor: CocolyChatTheme.secondaryText,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    overlay.insert(_entry!);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: _buttonKey,
    tooltip: 'Add emoji',
    onPressed: widget.enabled ? _toggle : null,
    icon: const Icon(PhosphorIconsRegular.smiley, size: 20),
  );
}
