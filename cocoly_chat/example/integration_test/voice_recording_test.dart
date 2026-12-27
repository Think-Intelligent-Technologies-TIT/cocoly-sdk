import 'dart:io';

import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat/src/data/native_voice_note_recorder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('records a native AAC voice note', (tester) async {
    final recorder = CocolyNativeVoiceNoteRecorder();
    CocolyChatAttachment? attachment;
    try {
      await recorder.start();
      await Future<void>.delayed(const Duration(seconds: 1));
      attachment = await recorder.stop(const Duration(seconds: 1));
      expect(attachment.kind, CocolyAttachmentKind.audio);
      expect(attachment.contentType, 'audio/mp4');
      expect(attachment.name, 'Voice message (0:01).m4a');
      expect(await File(attachment.localPath!).length(), greaterThan(0));
    } finally {
      await recorder.dispose();
      await discardCocolyRecordedVoice(attachment);
    }
  });
}
