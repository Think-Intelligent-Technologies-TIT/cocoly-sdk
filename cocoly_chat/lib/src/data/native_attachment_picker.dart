import 'package:file_picker/file_picker.dart';

import '../installation_client.dart';
import '../models/chat_attachment.dart';

/// Uses the platform file and photo selectors without loading files into memory.
class CocolyNativeAttachmentPicker {
  const CocolyNativeAttachmentPicker();

  static const maxBytes = 10 * 1024 * 1024;

  Future<CocolyChatAttachment?> pick(CocolyAttachmentKind kind) async {
    final result = await FilePicker.pickFiles(
      type: kind == CocolyAttachmentKind.image ? FileType.image : FileType.any,
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    if (file.size == 0 || file.size > maxBytes) {
      throw const CocolyChatException('Choose a file smaller than 10 MB.');
    }
    if (file.path == null || file.path!.isEmpty) {
      throw const CocolyChatException(
        'This file is unavailable. Choose another file.',
      );
    }
    return CocolyChatAttachment(
      name: file.name,
      size: file.size,
      kind: kind,
      localPath: file.path,
    );
  }
}
