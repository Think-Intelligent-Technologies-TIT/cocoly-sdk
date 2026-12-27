import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models/chat_attachment.dart';
import '../models/chat_message.dart';
import '../theme/chat_theme.dart';

class CocolyChatAttachmentTile extends StatefulWidget {
  const CocolyChatAttachmentTile({
    super.key,
    required this.message,
    required this.color,
    this.onDownload,
  });

  final CocolyMessage message;
  final Color color;
  final Future<Uint8List> Function(CocolyMessage)? onDownload;

  @override
  State<CocolyChatAttachmentTile> createState() =>
      _CocolyChatAttachmentTileState();
}

class _CocolyChatAttachmentTileState extends State<CocolyChatAttachmentTile> {
  Future<Uint8List?>? _thumbnail;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant CocolyChatAttachmentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.id != widget.message.id ||
        oldWidget.message.serverId != widget.message.serverId) {
      _loadThumbnail();
    }
  }

  void _loadThumbnail() {
    final attachment = widget.message.attachment;
    final download = widget.onDownload;
    _thumbnail =
        attachment?.displayKind == CocolyAttachmentKind.image &&
            attachment?.localPath == null &&
            widget.message.serverId != null &&
            download != null
        ? _tryLoad(download)
        : null;
  }

  Future<Uint8List?> _tryLoad(
    Future<Uint8List> Function(CocolyMessage) download,
  ) async {
    try {
      return await download(widget.message);
    } catch (_) {
      return null;
    }
  }

  Future<void> _open(BuildContext context) async {
    final attachment = widget.message.attachment;
    final download = widget.onDownload;
    if (attachment == null || download == null) return;
    try {
      final bytes = await _thumbnail ?? await download(widget.message);
      if (!context.mounted) return;
      if (attachment.displayKind == CocolyAttachmentKind.image) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 500, maxWidth: 400),
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () async => FilePicker.saveFile(
                  fileName: attachment.name,
                  bytes: bytes,
                ),
                child: const Text('Save'),
              ),
            ],
          ),
        );
      } else {
        await FilePicker.saveFile(fileName: attachment.name, bytes: bytes);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this attachment.')),
        );
      }
    }
  }

  IconData _icon(CocolyAttachmentKind kind) => switch (kind) {
    CocolyAttachmentKind.image => PhosphorIconsRegular.image,
    CocolyAttachmentKind.audio => PhosphorIconsRegular.waveform,
    CocolyAttachmentKind.video => PhosphorIconsRegular.videoCamera,
    CocolyAttachmentKind.pdf => PhosphorIconsRegular.filePdf,
    CocolyAttachmentKind.file => PhosphorIconsRegular.file,
  };

  Widget _imagePreview(CocolyChatAttachment attachment) {
    Widget placeholder() =>
        Icon(_icon(attachment.displayKind), size: 18, color: widget.color);

    final path = attachment.localPath;
    final image = path != null
        ? Image.file(
            File(path),
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            cacheWidth: 120,
            errorBuilder: (_, _, _) => placeholder(),
          )
        : FutureBuilder<Uint8List?>(
            future: _thumbnail,
            builder: (context, snapshot) => snapshot.data == null
                ? placeholder()
                : Image.memory(
                    snapshot.data!,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                    cacheWidth: 120,
                    errorBuilder: (_, _, _) => placeholder(),
                  ),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 40,
        height: 40,
        child: ColoredBox(
          color: widget.color.withValues(alpha: 0.1),
          child: Center(child: image),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attachment = widget.message.attachment!;
    final canOpen =
        widget.message.serverId != null && widget.onDownload != null;
    final actionLabel = !canOpen
        ? 'Attachment'
        : attachment.displayKind == CocolyAttachmentKind.image
        ? 'Preview'
        : 'Download';
    return Semantics(
      button: canOpen,
      label: '$actionLabel ${attachment.previewLabel}, ${attachment.name}',
      onTap: canOpen ? () => _open(context) : null,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: canOpen ? () => _open(context) : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: widget.color.withValues(alpha: 0.25)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (attachment.displayKind == CocolyAttachmentKind.image)
                  _imagePreview(attachment)
                else
                  Icon(
                    _icon(attachment.displayKind),
                    size: 18,
                    color: widget.color,
                  ),
                const SizedBox(width: 8),
                Flexible(
                  child: Tooltip(
                    message: attachment.name,
                    child: Text(
                      attachment.previewLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CocolyChatTheme.text(13, color: widget.color),
                    ),
                  ),
                ),
                if (widget.message.serverId != null &&
                    widget.onDownload != null) ...[
                  const SizedBox(width: 6),
                  Icon(
                    PhosphorIconsRegular.arrowCircleDown,
                    size: 18,
                    color: widget.color,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
