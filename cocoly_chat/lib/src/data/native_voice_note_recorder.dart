import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../installation_client.dart';
import '../models/chat_attachment.dart';

/// Small recording boundary so the composer remains testable without a microphone.
abstract class CocolyVoiceNoteRecorder {
  Future<void> start();
  Stream<double> get levels;
  Future<CocolyChatAttachment> stop(Duration duration);
  Future<void> cancel();
  Future<void> dispose();
}

class CocolyNativeVoiceNoteRecorder implements CocolyVoiceNoteRecorder {
  CocolyNativeVoiceNoteRecorder() : _recorder = AudioRecorder();

  final AudioRecorder _recorder;
  String? _path;

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 80))
      .map((amplitude) => ((amplitude.current + 60) / 60).clamp(0.15, 1.0));

  @override
  Future<void> start() async {
    if (!await _recorder.hasPermission()) {
      throw const CocolyChatException(
        'Allow microphone access to record a voice note.',
      );
    }
    final directory = await getTemporaryDirectory();
    final path =
        '${directory.path}/cocoly-voice-${DateTime.now().microsecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 96000,
        numChannels: 1,
      ),
      path: path,
    );
    _path = path;
  }

  @override
  Future<CocolyChatAttachment> stop(Duration duration) async {
    final path = await _recorder.stop() ?? _path;
    _path = null;
    if (path == null) {
      throw const CocolyChatException('No audio was recorded.');
    }
    final file = File(path);
    final size = await file.length();
    if (size == 0 || size > 10 * 1024 * 1024) {
      await file.delete();
      throw CocolyChatException(
        size == 0
            ? 'No audio was recorded.'
            : 'Voice notes must be smaller than 10 MB.',
      );
    }
    final seconds = duration.inSeconds.clamp(1, 4 * 60);
    final label =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return CocolyChatAttachment(
      name: 'Voice message ($label).m4a',
      size: size,
      kind: CocolyAttachmentKind.audio,
      localPath: path,
      contentType: 'audio/mp4',
    );
  }

  @override
  Future<void> cancel() async {
    await _recorder.cancel();
    _path = null;
  }

  @override
  Future<void> dispose() async {
    if (_path != null) await cancel();
    await _recorder.dispose();
  }
}

/// Removes only recordings created in this app's temporary Cocoly directory.
Future<void> discardCocolyRecordedVoice(
  CocolyChatAttachment? attachment,
) async {
  final path = attachment?.localPath;
  if (path == null ||
      !File(path).uri.pathSegments.last.startsWith('cocoly-voice-') ||
      !path.endsWith('.m4a')) {
    return;
  }
  final directory = await getTemporaryDirectory();
  if (!path.startsWith('${directory.path}/cocoly-voice-')) {
    return;
  }
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } catch (_) {
    // A temporary recording may already have been removed by the operating system.
  }
}
