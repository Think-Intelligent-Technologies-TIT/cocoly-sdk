import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// The small Markdown subset used by the website chat bubble.
class CocolyChatMarkdown extends StatefulWidget {
  const CocolyChatMarkdown({
    super.key,
    required this.content,
    required this.style,
  });

  final String content;
  final TextStyle style;

  @override
  State<CocolyChatMarkdown> createState() => _CocolyChatMarkdownState();
}

class _CocolyChatMarkdownState extends State<CocolyChatMarkdown> {
  final List<TapGestureRecognizer> _recognizers = [];

  static final _inline = RegExp(
    r'\[([^\]]+)\]\(([^)\s]+)(?:\s+"[^"]*")?\)|\*\*(.+?)\*\*|__(.+?)__|(?<!\*)\*([^*\n]+?)\*(?!\*)|(?<!_)_([^_\n]+?)_(?!_)|`([^`]+)`|~~(.+?)~~|((?:https?://|mailto:|tel:)[^\s<]+|www\.[^\s<]+)',
  );
  static final _heading = RegExp(r'^(#{1,6})\s+(.+?)\s*#*$');
  static final _rule = RegExp(r'^(?:---+|\*\*\*+|___+)$');
  static final _list = RegExp(r'^\s*(?:([-+*])|(\d+)[.)])\s+(.+)$');
  static final _blockStart = RegExp(
    r'^\s*(?:#{1,6}\s|```|>|(?:[-+*]|\d+[.)])\s+|(?:---+|\*\*\*+|___+)\s*$)',
  );

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  Uri? _safeUrl(String raw) {
    final value = raw.replaceFirst(
      RegExp(r'^www\.', caseSensitive: false),
      'https://',
    );
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !{'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) {
      return null;
    }
    if ((uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isEmpty) {
      return null;
    }
    if (uri.scheme == 'mailto' && uri.path.isEmpty) return null;
    if (uri.scheme == 'tel' && uri.path.isEmpty) return null;
    return uri;
  }

  List<InlineSpan> _spans(String value, TextStyle style) {
    final spans = <InlineSpan>[];
    var previous = 0;
    for (final match in _inline.allMatches(value)) {
      if (match.start > previous) {
        spans.add(TextSpan(text: value.substring(previous, match.start)));
      }
      final label = match.group(1);
      final target = match.group(2);
      final bold = match.group(3) ?? match.group(4);
      final italic = match.group(5) ?? match.group(6);
      final code = match.group(7);
      final strike = match.group(8);
      final bareUrl = match.group(9);
      if (label != null && target != null || bareUrl != null) {
        final href = _safeUrl(
          target ?? bareUrl!.replaceFirst(RegExp(r'[.,!?;:]+$'), ''),
        );
        if (href == null) {
          spans.add(TextSpan(text: match.group(0)));
        } else {
          final recognizer = TapGestureRecognizer()
            ..onTap = () async {
              await launchUrl(href, mode: LaunchMode.externalApplication);
            };
          _recognizers.add(recognizer);
          spans.add(
            TextSpan(
              text: label ?? bareUrl,
              style: style.copyWith(decoration: TextDecoration.underline),
              recognizer: recognizer,
            ),
          );
        }
      } else if (bold != null) {
        spans.add(
          TextSpan(
            style: const TextStyle(fontWeight: FontWeight.w700),
            children: _spans(bold, style),
          ),
        );
      } else if (italic != null) {
        spans.add(
          TextSpan(
            style: const TextStyle(fontStyle: FontStyle.italic),
            children: _spans(italic, style),
          ),
        );
      } else if (code != null) {
        spans.add(
          TextSpan(
            text: code,
            style: TextStyle(
              fontFamily: 'monospace',
              backgroundColor: style.color?.withValues(alpha: 0.1),
            ),
          ),
        );
      } else if (strike != null) {
        spans.add(
          TextSpan(
            style: const TextStyle(decoration: TextDecoration.lineThrough),
            children: _spans(strike, style),
          ),
        );
      }
      previous = match.end;
    }
    if (previous < value.length) {
      spans.add(TextSpan(text: value.substring(previous)));
    }
    return spans;
  }

  Widget _text(String value, {TextStyle? style}) {
    final effective = style ?? widget.style;
    return Text.rich(
      TextSpan(style: effective, children: _spans(value, effective)),
      softWrap: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
    final lines = widget.content.replaceAll('\r\n', '\n').split('\n');
    final blocks = <Widget>[];
    var index = 0;
    while (index < lines.length) {
      final line = lines[index].trim();
      if (line.isEmpty) {
        index++;
        continue;
      }
      if (line.startsWith('```')) {
        index++;
        final code = <String>[];
        while (index < lines.length &&
            !lines[index].trimLeft().startsWith('```')) {
          code.add(lines[index++]);
        }
        if (index < lines.length) index++;
        blocks.add(
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: widget.style.color?.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              code.join('\n'),
              style: widget.style.copyWith(fontFamily: 'monospace'),
            ),
          ),
        );
        continue;
      }
      final heading = _heading.firstMatch(line);
      if (heading != null) {
        blocks.add(
          _text(
            heading.group(2)!,
            style: widget.style.copyWith(fontWeight: FontWeight.w600),
          ),
        );
        index++;
        continue;
      }
      if (_rule.hasMatch(line)) {
        blocks.add(Divider(color: widget.style.color?.withValues(alpha: 0.3)));
        index++;
        continue;
      }
      final list = _list.firstMatch(lines[index]);
      if (list != null) {
        final ordered = list.group(2) != null;
        final items = <Widget>[];
        var number = 1;
        while (index < lines.length) {
          final item = _list.firstMatch(lines[index]);
          if (item == null || (item.group(2) != null) != ordered) break;
          items.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  child: Text(
                    ordered ? '${number++}.' : '•',
                    style: widget.style,
                  ),
                ),
                Expanded(child: _text(item.group(3)!)),
              ],
            ),
          );
          index++;
        }
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: items,
            ),
          ),
        );
        continue;
      }
      if (line.startsWith('>')) {
        final quote = <String>[];
        while (index < lines.length &&
            lines[index].trimLeft().startsWith('>')) {
          quote.add(
            lines[index++].trimLeft().replaceFirst(RegExp(r'^>\s?'), ''),
          );
        }
        blocks.add(
          Container(
            padding: const EdgeInsets.only(left: 8),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  width: 2,
                  color:
                      widget.style.color?.withValues(alpha: 0.4) ??
                      Colors.black38,
                ),
              ),
            ),
            child: _text(quote.join('\n')),
          ),
        );
        continue;
      }
      final paragraph = <String>[line];
      index++;
      while (index < lines.length &&
          lines[index].trim().isNotEmpty &&
          !_blockStart.hasMatch(lines[index])) {
        paragraph.add(lines[index++].trim());
      }
      blocks.add(_text(paragraph.join('\n')));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          blocks[i],
        ],
      ],
    );
  }
}
