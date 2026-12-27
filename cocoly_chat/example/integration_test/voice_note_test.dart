import 'dart:typed_data';

import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat/src/widgets/chat_voice_note_player.dart';
import 'package:cocoly_chat/src/data/chat_sound_player.dart';
import 'package:cocoly_chat/src/state/chat_sound_tracker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Uint8List silentWav() {
  const sampleRate = 16000;
  const sampleCount = sampleRate * 5;
  final data = ByteData(44 + sampleCount * 2);
  void label(int offset, String text) {
    for (var index = 0; index < text.length; index++) {
      data.setUint8(offset + index, text.codeUnitAt(index));
    }
  }

  label(0, 'RIFF');
  data.setUint32(4, data.lengthInBytes - 8, Endian.little);
  label(8, 'WAVE');
  label(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  label(36, 'data');
  data.setUint32(40, sampleCount * 2, Endian.little);
  return data.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> checkPlayback(
    WidgetTester tester,
    Uint8List bytes,
    String name,
    String contentType,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CocolyChatVoiceNotePlayer(
              message: CocolyMessage(
                id: 'test-voice',
                serverId: 'server-voice',
                text: '',
                direction: CocolyMessageDirection.team,
                createdAt: DateTime.now(),
                attachment: CocolyChatAttachment(
                  name: name,
                  size: bytes.length,
                  kind: CocolyAttachmentKind.audio,
                  contentType: contentType,
                ),
              ),
              color: Colors.black,
              onLoad: (_) async {
                loads++;
                return bytes;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The widget test covers tapping; call the control directly here to
    // isolate the native audio path from the simulator test overlay.
    tester.widget<IconButton>(find.byType(IconButton).first).onPressed!();
    for (var attempt = 0; attempt < 20; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await tester.pump();
      if (find.byTooltip('Pause voice note').evaluate().isNotEmpty) break;
    }
    expect(find.byTooltip('Pause voice note'), findsOneWidget);
    expect(loads, 1);
    tester.widget<IconButton>(find.byType(IconButton).first).onPressed!();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byTooltip('Play voice note'), findsOneWidget);
  }

  testWidgets('WAV voice note plays through native audio', (tester) async {
    await checkPlayback(tester, silentWav(), 'voice-note.wav', 'audio/wav');
  });

  testWidgets('server-converted WebM voice note plays through native audio', (
    tester,
  ) async {
    final data = await rootBundle.load('integration_test/assets/silent.m4a');
    await checkPlayback(
      tester,
      data.buffer.asUint8List(),
      'voice-note.webm',
      'audio/webm',
    );
  });

  testWidgets('bundled chat cues play through native audio', (tester) async {
    final sounds = CocolyChatSoundPlayer();
    await sounds.play(CocolyChatSound.incomingMessage);
    await sounds.play(CocolyChatSound.outgoingMessage);
    await sounds.dispose();
  });
}
