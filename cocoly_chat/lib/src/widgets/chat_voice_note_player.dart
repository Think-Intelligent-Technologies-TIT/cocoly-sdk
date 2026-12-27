import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models/chat_message.dart';
import '../theme/chat_theme.dart';

const _barHeights = <double>[
  8,
  14,
  21,
  11,
  25,
  17,
  9,
  20,
  28,
  15,
  12,
  23,
  17,
  29,
  20,
  10,
  18,
  26,
  14,
  23,
  11,
  19,
  28,
  16,
  9,
  22,
  13,
  18,
];

class CocolyChatVoiceNotePlayer extends StatefulWidget {
  const CocolyChatVoiceNotePlayer({
    super.key,
    required this.message,
    required this.color,
    this.onLoad,
  });

  final CocolyMessage message;
  final Color color;
  final Future<Uint8List> Function(CocolyMessage)? onLoad;

  @override
  State<CocolyChatVoiceNotePlayer> createState() =>
      _CocolyChatVoiceNotePlayerState();
}

class _CocolyChatVoiceNotePlayerState extends State<CocolyChatVoiceNotePlayer> {
  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  File? _temporaryFile;
  Uint8List? _bytes;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _playing = false;
  bool _busy = false;
  String? _error;

  bool get _convertedForIos {
    final attachment = widget.message.attachment;
    return defaultTargetPlatform == TargetPlatform.iOS &&
        widget.message.serverId != null &&
        attachment?.localPath == null &&
        RegExp(
          r'^audio/(webm|ogg)(?:;|$)',
          caseSensitive: false,
        ).hasMatch(attachment?.contentType ?? '');
  }

  Future<Uint8List> _loadBytes() async {
    if (_bytes != null) return _bytes!;
    final path = widget.message.attachment?.localPath;
    _bytes = path != null
        ? await File(path).readAsBytes()
        : await widget.onLoad!(widget.message);
    return _bytes!;
  }

  Future<String> _audioPath() async {
    final local = widget.message.attachment?.localPath;
    if (local != null) return local;
    if (_temporaryFile case final file?) return file.path;
    final bytes = await _loadBytes();
    final root = await getTemporaryDirectory();
    final directory = await Directory(
      '${root.path}/cocoly-voice-notes',
    ).create(recursive: true);
    final name = widget.message.attachment?.name ?? '';
    final extension = _convertedForIos
        ? '.m4a'
        : RegExp(
                r'\.(mp3|m4a|mp4|aac|wav|ogg|webm)$',
                caseSensitive: false,
              ).firstMatch(name)?.group(0)?.toLowerCase() ??
              '.m4a';
    final file = File(
      '${directory.path}/${DateTime.now().microsecondsSinceEpoch}$extension',
    );
    await file.writeAsBytes(bytes, flush: true);
    if (!mounted) {
      await file.delete();
      throw StateError('Voice note player was closed.');
    }
    _temporaryFile = file;
    return file.path;
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final current = _player;
    if (_playing && current != null) {
      await current.pause();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (current == null) {
        final path = await _audioPath();
        if (!mounted) return;
        final player = AudioPlayer();
        _player = player;
        _subscriptions.addAll([
          player.onDurationChanged.listen((value) {
            if (mounted) setState(() => _duration = value);
          }),
          player.onPositionChanged.listen((value) {
            if (mounted) setState(() => _position = value);
          }),
          player.onPlayerStateChanged.listen((value) {
            if (mounted) {
              setState(() => _playing = value == PlayerState.playing);
            }
          }),
          player.onPlayerComplete.listen((_) {
            if (mounted) {
              setState(() {
                _playing = false;
                _position = Duration.zero;
              });
            }
          }),
        ]);
        await player.play(DeviceFileSource(path));
      } else {
        if (_duration > Duration.zero && _position >= _duration) {
          await current.seek(Duration.zero);
        }
        await current.resume();
      }
    } catch (_) {
      final player = _player;
      _player = null;
      for (final subscription in _subscriptions) {
        try {
          await subscription.cancel();
        } catch (_) {}
      }
      _subscriptions.clear();
      if (player != null) {
        try {
          await player.dispose();
        } catch (_) {}
      }
      final file = _temporaryFile;
      _temporaryFile = null;
      if (file != null) {
        try {
          await file.delete();
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _error = 'Audio could not be played. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download() async {
    try {
      final bytes = await _loadBytes();
      if (!mounted) return;
      await FilePicker.saveFile(
        fileName: _convertedForIos
            ? '${widget.message.attachment!.name.replaceFirst(RegExp(r'\.[^.]+$'), '')}.m4a'
            : widget.message.attachment!.name,
        bytes: bytes,
      );
    } catch (_) {
      if (mounted) setState(() => _error = 'Audio could not be saved.');
    }
  }

  String _time(Duration duration) {
    final seconds = duration.inSeconds.clamp(0, 1 << 30);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    final player = _player;
    if (player != null) unawaited(player.dispose());
    final file = _temporaryFile;
    if (file != null) unawaited(file.delete().catchError((Object _) => file));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final remaining = _duration - _position;
    return Semantics(
      label:
          'Voice note: ${widget.message.attachment?.previewLabel ?? 'Voice message'}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 190, maxWidth: 260),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: _playing ? 'Pause voice note' : 'Play voice note',
                  onPressed:
                      _busy ||
                          (widget.message.attachment?.localPath == null &&
                              widget.onLoad == null)
                      ? null
                      : _toggle,
                  icon: _busy
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _playing
                              ? PhosphorIconsFill.pause
                              : PhosphorIconsFill.play,
                          size: 17,
                        ),
                  style: IconButton.styleFrom(
                    foregroundColor: widget.color,
                    backgroundColor: widget.color.withValues(alpha: 0.1),
                    minimumSize: const Size(36, 36),
                    maximumSize: const Size(36, 36),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 30,
                    child: Stack(
                      children: [
                        Center(
                          child: Row(
                            children: [
                              for (
                                var index = 0;
                                index < _barHeights.length;
                                index++
                              )
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 2,
                                      height: _barHeights[index],
                                      decoration: BoxDecoration(
                                        color: widget.color.withValues(
                                          alpha:
                                              index / _barHeights.length <=
                                                  progress
                                              ? 1
                                              : 0.4,
                                        ),
                                        borderRadius: BorderRadius.circular(1),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0,
                            alwaysIncludeSemantics: true,
                            child: Slider(
                              value: progress,
                              label: 'Seek voice note',
                              semanticFormatterCallback: (value) =>
                                  '${_time(Duration(milliseconds: (_duration.inMilliseconds * value).round()))} of ${_time(_duration)}',
                              onChanged: _duration > Duration.zero
                                  ? (value) => unawaited(
                                      _player?.seek(
                                        Duration(
                                          milliseconds:
                                              (_duration.inMilliseconds * value)
                                                  .round(),
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _time(remaining),
                  style: CocolyChatTheme.text(12, color: widget.color),
                ),
                if (widget.onLoad != null ||
                    widget.message.attachment?.localPath != null)
                  IconButton(
                    tooltip: 'Download voice note',
                    onPressed: _download,
                    icon: Icon(
                      PhosphorIconsRegular.arrowCircleDown,
                      size: 20,
                      color: widget.color,
                    ),
                  ),
              ],
            ),
            if (_error != null)
              Text(
                _error!,
                style: CocolyChatTheme.text(12, color: widget.color),
              ),
          ],
        ),
      ),
    );
  }
}
