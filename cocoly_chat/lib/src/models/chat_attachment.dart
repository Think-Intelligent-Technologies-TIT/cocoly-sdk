enum CocolyAttachmentKind { file, image, audio, video, pdf }

/// One selected attachment. [localPath] belongs to the current app session.
class CocolyChatAttachment {
  const CocolyChatAttachment({
    required this.name,
    required this.size,
    required this.kind,
    this.localPath,
    this.contentType,
  });

  final String name;
  final int size;
  final CocolyAttachmentKind kind;
  final String? localPath;
  final String? contentType;

  CocolyAttachmentKind get displayKind {
    if (kind != CocolyAttachmentKind.file) return kind;
    final type = contentType?.toLowerCase() ?? '';
    final lowerName = name.toLowerCase();
    if (type.startsWith('audio/') ||
        RegExp(r'^voice-note-\d+\.(webm|ogg|m4a|mp3)$').hasMatch(lowerName) ||
        RegExp(r'^voice message \(\d+:\d{2}\)\.').hasMatch(lowerName)) {
      return CocolyAttachmentKind.audio;
    }
    if (type.startsWith('image/') ||
        RegExp(r'\.(png|jpe?g|gif|webp|avif|heic)$').hasMatch(lowerName)) {
      return CocolyAttachmentKind.image;
    }
    if (type.startsWith('video/') ||
        RegExp(r'\.(mp4|3gp|webm|mov)$').hasMatch(lowerName)) {
      return CocolyAttachmentKind.video;
    }
    if (type == 'application/pdf' || lowerName.endsWith('.pdf')) {
      return CocolyAttachmentKind.pdf;
    }
    return CocolyAttachmentKind.file;
  }

  String get previewLabel {
    if (displayKind == CocolyAttachmentKind.audio) {
      final duration = RegExp(
        r'^voice message \((\d+:\d{2})\)\.',
        caseSensitive: false,
      ).firstMatch(name)?.group(1);
      return duration == null ? 'Voice message' : 'Voice message ($duration)';
    }
    return switch (displayKind) {
      CocolyAttachmentKind.image => 'Photo',
      CocolyAttachmentKind.video => 'Video',
      CocolyAttachmentKind.pdf => 'PDF',
      CocolyAttachmentKind.file => 'Attachment',
      CocolyAttachmentKind.audio => 'Voice message',
    };
  }
}
