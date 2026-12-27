import 'package:audioplayers/audioplayers.dart';

import '../../cocoly_chat.dart';
import '../state/chat_sound_tracker.dart';

/// Plays the same bundled cues used by Cocoly's browser chat.
class CocolyChatSoundPlayer {
  final _cache = AudioCache(prefix: '');
  AudioPlayer? _incoming;
  AudioPlayer? _outgoing;

  Future<void> play(CocolyChatSound sound) async {
    final player = switch (sound) {
      CocolyChatSound.incomingMessage =>
        _incoming ??= AudioPlayer()..audioCache = _cache,
      CocolyChatSound.outgoingMessage =>
        _outgoing ??= AudioPlayer()..audioCache = _cache,
    };
    final path = switch (sound) {
      CocolyChatSound.incomingMessage => CocolyAssets.incomingMessage,
      CocolyChatSound.outgoingMessage => CocolyAssets.outgoingMessage,
    };
    await player.play(
      AssetSource('packages/${CocolyAssets.package}/$path'),
      volume: sound == CocolyChatSound.incomingMessage ? 0.35 : 0.15,
    );
  }

  Future<void> dispose() async {
    final incoming = _incoming;
    final outgoing = _outgoing;
    await Future.wait([
      if (incoming != null) incoming.dispose(),
      if (outgoing != null) outgoing.dispose(),
    ]);
  }
}
