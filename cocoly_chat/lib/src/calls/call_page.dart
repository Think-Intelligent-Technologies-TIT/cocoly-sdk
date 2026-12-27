import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as livekit;

import '../call_presentation.dart';
import '../installation_client.dart';
import '../models/chat_call.dart';
import '../models/chat_conversation.dart';
import '../theme/chat_theme.dart';
import '../widgets/name_avatar.dart';
import 'call_assets.dart';

/// Native audio call using the chat visitor session and Cocoly call API.
class CocolyNativeCallPage extends StatefulWidget {
  const CocolyNativeCallPage({super.key, required this.request});

  final CocolyCallRequest request;

  @override
  State<CocolyNativeCallPage> createState() => _CocolyNativeCallPageState();
}

class _CocolyNativeCallPageState extends State<CocolyNativeCallPage>
    with WidgetsBindingObserver {
  livekit.Room? _room;
  AudioPlayer? _holdPlayer;
  Future<void> _holdAudioQueue = Future.value();
  bool _holdPlaying = false;
  bool _holdDisposed = false;
  CocolyChatCall? _call;
  Timer? _refreshTimer;
  Timer? _durationTimer;
  bool _busy = true;
  bool _muted = false;
  bool _speaker = false;
  bool _ending = false;
  bool _hasConnected = false;
  bool _appActive = true;
  String? _error;

  CocolyCallRequest get _request => widget.request;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (_call?.connectedAt != null || _call?.aiReadyAt != null)) {
        setState(() {});
      }
    });
    unawaited(_start());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncHoldAudio();
    if (_appActive) unawaited(_refresh());
  }

  void _syncHoldAudio() {
    _holdAudioQueue = _holdAudioQueue
        .catchError((Object _) {})
        .then((_) => _updateHoldAudio());
  }

  Future<void> _updateHoldAudio() async {
    final shouldPlay =
        !_holdDisposed && _appActive && !_ending && cocolyCallNeedsHold(_call);
    if (!shouldPlay) {
      if (!_holdPlaying) return;
      _holdPlaying = false;
      try {
        await _holdPlayer?.stop();
      } catch (_) {
        // Audio playback must never block call status or hang-up.
      }
      return;
    }
    if (_holdPlaying) return;
    final player = _holdPlayer ??= AudioPlayer();
    try {
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(
        AssetSource(
          'packages/${CocolyCallAssets.package}/${CocolyCallAssets.hold}',
        ),
      );
      _holdPlaying = true;
    } catch (_) {
      // Calls still work if a device cannot play the bundled hold cue.
    }
  }

  Future<void> _start() async {
    try {
      final incomingCallId = _request.incomingCallId;
      final CocolyChatCall call;
      if (incomingCallId != null) {
        call = await _request.dataSource.getCall(
          installationId: _request.installationId,
          conversationId: _request.conversationId,
          callId: incomingCallId,
        );
      } else {
        final existing = await _request.dataSource.currentCall(
          installationId: _request.installationId,
          conversationId: _request.conversationId,
        );
        call =
            existing ??
            await _request.dataSource.startCall(
              installationId: _request.installationId,
              conversationId: _request.conversationId,
            );
      }
      if (!mounted) return;
      setState(() => _call = call);
      _syncHoldAudio();
      _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (_appActive) unawaited(_refresh());
      });
      if (!(call.state == CocolyCallState.ringing &&
          call.direction == 'outbound')) {
        await _connect(call);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = _request.incomingCallId == null
              ? _message(error)
              : 'Incoming call ended.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect(CocolyChatCall call) async {
    if (_room != null || call.state == CocolyCallState.ended) return;
    try {
      if (mounted) setState(() => _busy = true);
      final media = await _request.dataSource.callMedia(
        installationId: _request.installationId,
        conversationId: _request.conversationId,
        callId: call.callId,
      );
      await livekit.LiveKitClient.initialize();
      final room = livekit.Room();
      _room = room;
      room.addListener(_onRoomChanged);
      await room.connect(media.url.toString(), media.token);
      _hasConnected = true;
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (mounted) setState(() => _error = null);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
      await _hangUp();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onRoomChanged() {
    if (!mounted || _ending) return;
    if (_hasConnected &&
        _room?.connectionState == livekit.ConnectionState.disconnected &&
        _call?.state != CocolyCallState.ended) {
      unawaited(_hangUp());
    } else {
      setState(() {});
    }
  }

  Future<void> _refresh() async {
    final call = _call;
    if (call == null || call.state == CocolyCallState.ended || _ending) return;
    try {
      final current = await _request.dataSource.getCall(
        installationId: _request.installationId,
        conversationId: _request.conversationId,
        callId: call.callId,
      );
      if (!mounted || _ending) return;
      setState(() => _call = current);
      _syncHoldAudio();
      if (current.state == CocolyCallState.ended) await _disconnect();
    } catch (_) {
      // A temporary status failure does not stop connected audio.
    }
  }

  Future<void> _answer() async {
    final call = _call;
    if (call == null || _busy) return;
    try {
      setState(() => _busy = true);
      final answered = await _request.dataSource.answerCall(
        installationId: _request.installationId,
        conversationId: _request.conversationId,
        callId: call.callId,
      );
      if (!mounted) return;
      setState(() => _call = answered);
      _syncHoldAudio();
      await _connect(answered);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hangUp() async {
    if (_ending) return;
    _ending = true;
    _syncHoldAudio();
    if (mounted) setState(() => _busy = true);
    try {
      final call = _call;
      if (call != null && call.state != CocolyCallState.ended) {
        final ended = await _request.dataSource.endCall(
          installationId: _request.installationId,
          conversationId: _request.conversationId,
          callId: call.callId,
        );
        if (mounted) setState(() => _call = ended);
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      try {
        await _disconnect();
      } catch (_) {
        if (mounted) {
          setState(() => _error ??= 'Could not release call audio.');
        }
      }
      _ending = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final room = _room;
    _room = null;
    _hasConnected = false;
    if (room == null) return;
    room.removeListener(_onRoomChanged);
    await room.disconnect();
    await room.dispose();
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(!next);
      if (mounted) setState(() => _muted = next);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    }
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speaker;
    try {
      await livekit.AudioManager.instance.setSpeakerOutputPreferred(next);
      if (mounted) setState(() => _speaker = next);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    }
  }

  String _message(Object error) => error is CocolyChatException
      ? error.message
      : 'Could not connect the audio call.';

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _durationTimer?.cancel();
    _holdDisposed = true;
    _syncHoldAudio();
    unawaited(_finishOnDispose());
    super.dispose();
  }

  Future<void> _finishOnDispose() async {
    final call = _call;
    if (call != null && call.state != CocolyCallState.ended && !_ending) {
      try {
        await _request.dataSource.endCall(
          installationId: _request.installationId,
          conversationId: _request.conversationId,
          callId: call.callId,
        );
      } catch (_) {
        // The route is already closed; release local audio even if the API fails.
      }
    }
    try {
      await _disconnect();
    } catch (_) {
      // Local media disposal is best effort after the route closes.
    }
    try {
      await _holdAudioQueue;
      await _holdPlayer?.dispose();
    } catch (_) {
      // Audio disposal is best effort after the route closes.
    }
  }

  @override
  Widget build(BuildContext context) => CocolyChatColorScope(
    color: _request.installation.primaryColor,
    child: Builder(builder: _buildPage),
  );

  Widget _buildPage(BuildContext context) {
    final call = _call;
    final incoming =
        call?.state == CocolyCallState.ringing && call?.direction == 'outbound';
    final ended =
        call?.state == CocolyCallState.ended ||
        (call == null && _error != null);
    final connected =
        _room?.connectionState == livekit.ConnectionState.connected;
    final conversation = _request.conversation;
    final member = conversation?.participants.firstOrNull;
    final agent = _request.installation.aiAgent;
    final showAgent =
        agent != null &&
        (call?.state == CocolyCallState.aiAnswering ||
            (conversation?.controllerType == CocolyChatControllerType.agent &&
                conversation?.participantCount == 0));
    final name =
        (showAgent ? agent.name : null) ??
        member?.name ??
        _request.installation.displayName;
    final avatarUrl = showAgent
        ? cocolyAgentAvatarUrl(agent.avatar)
        : member?.avatarUrl;
    final joinedAt = call?.state == CocolyCallState.aiAnswering
        ? call?.aiReadyAt
        : call?.connectedAt;
    final elapsed = joinedAt == null
        ? null
        : DateTime.now().difference(joinedAt);
    final duration = elapsed == null
        ? null
        : '${(elapsed.inMinutes).toString().padLeft(2, '0')}:${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? const Color(0xFF171421) : CocolyChatTheme.surface;
    final foreground = dark ? Colors.white : CocolyChatTheme.foreground;
    final secondary = dark
        ? const Color(0xFFCBC5D2)
        : CocolyChatTheme.secondaryText;
    final border = dark ? const Color(0xFF514A5C) : CocolyChatTheme.border;
    return Scaffold(
      backgroundColor: surface,
      appBar: AppBar(
        backgroundColor: surface,
        foregroundColor: foreground,
        title: Text(
          'Audio call',
          style: CocolyChatTheme.text(
            16,
            weight: FontWeight.w600,
            color: foreground,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: Column(
            children: [
              const Spacer(),
              CircleAvatar(
                radius: 45,
                backgroundColor: CocolyChatTheme.surfaceSecondary,
                child: CocolyNameAvatar(
                  name: name,
                  avatarUrl: avatarUrl,
                  size: 82,
                ),
              ),
              const SizedBox(height: 28),
              Semantics(
                header: true,
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: CocolyChatTheme.text(
                    24,
                    weight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (duration != null)
                Text(
                  duration,
                  semanticsLabel: 'Call duration',
                  style: CocolyChatTheme.text(17, color: secondary),
                )
              else
                Semantics(
                  liveRegion: true,
                  child: Text(
                    cocolyCallStatus(call, connected: connected),
                    textAlign: TextAlign.center,
                    style: CocolyChatTheme.text(15, color: secondary),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: CocolyChatTheme.text(
                      14,
                      color: CocolyChatTheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _outlinedAction(
                    _speaker
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                    _speaker ? 'Speaker on' : 'Speaker off',
                    connected && !ended ? _toggleSpeaker : null,
                    foreground,
                    border,
                  ),
                  _outlinedAction(
                    _muted ? Icons.mic_off_outlined : Icons.mic_none_outlined,
                    _muted ? 'Unmute microphone' : 'Mute microphone',
                    connected && !ended ? _toggleMute : null,
                    foreground,
                    border,
                  ),
                  if (incoming && !ended)
                    FilledButton.icon(
                      onPressed: _busy ? null : _answer,
                      icon: const Icon(Icons.call, size: 19),
                      label: Text(
                        'Answer call',
                        style: CocolyChatTheme.text(
                          14,
                          weight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: CocolyChatTheme.primaryText(context),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(44, 44),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : ended
                        ? () => Navigator.of(context).pop()
                        : _hangUp,
                    icon: const Icon(Icons.call_end, size: 19),
                    label: Text(
                      ended
                          ? 'Close'
                          : incoming
                          ? 'Decline call'
                          : 'End call',
                      style: CocolyChatTheme.text(
                        14,
                        weight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: CocolyChatTheme.error,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                ],
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _outlinedAction(
    IconData icon,
    String label,
    VoidCallback? onTap,
    Color foreground,
    Color border,
  ) => IconButton.outlined(
    onPressed: onTap,
    tooltip: label,
    style: IconButton.styleFrom(
      foregroundColor: foreground,
      side: BorderSide(color: border),
      minimumSize: const Size(44, 44),
    ),
    icon: Icon(icon, size: 21),
  );
}

/// The browser plays hold audio only while no teammate or AI is ready.
bool cocolyCallNeedsHold(CocolyChatCall? call) => switch (call?.state) {
  CocolyCallState.queued || CocolyCallState.offered => true,
  CocolyCallState.aiAnswering => call?.aiReadyAt == null,
  _ => false,
};

String cocolyCallStatus(CocolyChatCall? call, {required bool connected}) {
  if (call == null) return 'Calling…';
  if (call.state == CocolyCallState.ended) return 'Call ended';
  if (call.state == CocolyCallState.ringing && call.direction == 'outbound') {
    return 'Incoming voice call';
  }
  if (call.state == CocolyCallState.connected) {
    return connected ? 'Connected' : 'Connecting audio…';
  }
  if (call.state == CocolyCallState.aiAnswering) {
    return call.aiReadyAt == null
        ? 'AI support is joining'
        : 'Speaking with AI support';
  }
  if (call.aiHandoffReason == 'quota_reached' ||
      call.state == CocolyCallState.offered) {
    return 'Connecting to a support agent';
  }
  if (call.queuePosition != null) {
    return 'You are ${call.queuePosition} in the support queue';
  }
  return 'Waiting for support';
}
