import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../cocoly_chat.dart';
import '../data/native_attachment_picker.dart';
import '../data/native_voice_note_recorder.dart';
import 'chat_emoji_picker.dart';

typedef CocolySendMessage =
    FutureOr<bool> Function(String text, CocolyChatAttachment? attachment);

class CocolyChatComposer extends StatefulWidget {
  const CocolyChatComposer({
    super.key,
    this.visitorName = 'Anonymous',
    this.onSend,
    this.pickAttachment,
    this.suggestedQuestions = const [],
    this.initialText = '',
    this.initialAttachment,
    this.onDraftChanged,
    this.onAttachmentChanged,
    this.replyMessage,
    this.onClearReply,
    this.voiceNotesEnabled = false,
    this.voiceNoteRecorderFactory,
  });

  final String visitorName;
  final CocolySendMessage? onSend;
  final Future<CocolyChatAttachment?> Function(CocolyAttachmentKind)?
  pickAttachment;
  final List<String> suggestedQuestions;
  final String initialText;
  final CocolyChatAttachment? initialAttachment;
  final ValueChanged<String>? onDraftChanged;
  final ValueChanged<CocolyChatAttachment?>? onAttachmentChanged;
  final CocolyMessage? replyMessage;
  final VoidCallback? onClearReply;
  final bool voiceNotesEnabled;
  final CocolyVoiceNoteRecorder Function()? voiceNoteRecorderFactory;

  @override
  State<CocolyChatComposer> createState() => _CocolyChatComposerState();
}

class _CocolyChatComposerState extends State<CocolyChatComposer> {
  String get _visitorLabel {
    final name = widget.visitorName.trim();
    if (name == 'You') return 'You';
    return '${name.isEmpty ? 'Anonymous' : name.split(RegExp(r'\s+')).first} (You)';
  }

  final _draft = TextEditingController();
  final _focus = FocusNode();
  CocolyChatAttachment? _attachment;
  String? _attachmentError;
  bool _picking = false;
  bool _submitting = false;
  CocolyVoiceNoteRecorder? _voiceRecorder;
  StreamSubscription<double>? _levelSubscription;
  Timer? _recordingTimer;
  DateTime? _recordingStartedAt;
  bool _recording = false;
  bool _startingVoice = false;
  bool _stoppingVoice = false;
  Duration _recordingElapsed = Duration.zero;
  List<double> _levels = List.filled(28, 0.15);

  @override
  void initState() {
    super.initState();
    _draft.text = widget.initialText;
    _attachment = widget.initialAttachment;
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    unawaited(_levelSubscription?.cancel());
    if (_voiceRecorder case final recorder?) unawaited(recorder.dispose());
    if (widget.onAttachmentChanged == null) {
      unawaited(discardCocolyRecordedVoice(_attachment));
    }
    _draft.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_recording || _startingVoice || _stoppingVoice || _submitting) return;
    final value = _draft.text.trim();
    if ((value.isEmpty && _attachment == null) || widget.onSend == null) return;
    setState(() => _submitting = true);
    try {
      final accepted = await widget.onSend!(value, _attachment);
      if (!mounted || !accepted) return;
      _draft.clear();
      widget.onDraftChanged?.call('');
      setState(() => _attachment = null);
      widget.onAttachmentChanged?.call(null);
    } catch (_) {
      if (mounted) {
        setState(() => _attachmentError = 'Could not send. Try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pick(CocolyAttachmentKind kind) async {
    if (_picking || _recording || widget.onSend == null) return;
    setState(() {
      _picking = true;
      _attachmentError = null;
    });
    try {
      final picked =
          await (widget.pickAttachment ??
              const CocolyNativeAttachmentPicker().pick)(kind);
      if (mounted && picked != null) {
        unawaited(discardCocolyRecordedVoice(_attachment));
        setState(() => _attachment = picked);
        widget.onAttachmentChanged?.call(picked);
      }
    } catch (cause) {
      if (mounted) {
        setState(
          () => _attachmentError = cause is CocolyChatException
              ? cause.message
              : 'Could not open this file. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _startVoice() async {
    if (_startingVoice ||
        _stoppingVoice ||
        _recording ||
        widget.onSend == null) {
      return;
    }
    final recorder = _voiceRecorder ??=
        (widget.voiceNoteRecorderFactory?.call() ??
        CocolyNativeVoiceNoteRecorder());
    setState(() {
      _startingVoice = true;
      _attachmentError = null;
      _recordingElapsed = Duration.zero;
      _levels = List.filled(28, 0.15);
    });
    try {
      await recorder.start();
      if (!mounted) {
        await recorder.cancel();
        return;
      }
      _recordingStartedAt = DateTime.now();
      _levelSubscription = recorder.levels.listen((level) {
        if (mounted && _recording) {
          setState(() => _levels = [..._levels.skip(1), level]);
        }
      });
      _recordingTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || !_recording) return;
        final elapsed = DateTime.now().difference(_recordingStartedAt!);
        setState(() => _recordingElapsed = elapsed);
        if (elapsed >= const Duration(minutes: 4)) unawaited(_stopVoice(true));
      });
      setState(() => _recording = true);
    } catch (cause) {
      if (mounted) {
        setState(
          () => _attachmentError = cause is CocolyChatException
              ? cause.message
              : 'Could not start voice recording.',
        );
      }
    } finally {
      if (mounted) setState(() => _startingVoice = false);
    }
  }

  Future<void> _stopVoice(bool keep) async {
    if (!_recording || _stoppingVoice) return;
    setState(() => _stoppingVoice = true);
    _recordingTimer?.cancel();
    unawaited(_levelSubscription?.cancel());
    try {
      if (keep) {
        final attachment = await _voiceRecorder!.stop(_recordingElapsed);
        if (mounted) {
          setState(() => _attachment = attachment);
          widget.onAttachmentChanged?.call(attachment);
        }
      } else {
        await _voiceRecorder!.cancel();
      }
    } catch (cause) {
      if (mounted) {
        setState(
          () => _attachmentError = cause is CocolyChatException
              ? cause.message
              : 'Could not finish voice recording.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _recording = false;
          _stoppingVoice = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final recording = _recording || _startingVoice || _stoppingVoice;
    final canSend =
        widget.onSend != null &&
        !_submitting &&
        !recording &&
        (_draft.text.trim().isNotEmpty || _attachment != null);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.suggestedQuestions.isNotEmpty &&
            _draft.text.trim().isEmpty &&
            _attachment == null &&
            !recording)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final question in widget.suggestedQuestions)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                    child: TextButton.icon(
                      onPressed: widget.onSend == null
                          ? null
                          : () {
                              _draft.text = question;
                              widget.onDraftChanged?.call(question);
                              _focus.requestFocus();
                              setState(() {});
                            },
                      icon: const Icon(
                        PhosphorIconsRegular.arrowDownRight,
                        size: 12,
                      ),
                      label: Text(question),
                      style: TextButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        foregroundColor: CocolyChatTheme.foreground,
                        textStyle: CocolyChatTheme.text(13),
                        backgroundColor: CocolyChatTheme.surfaceSecondary,
                        minimumSize: const Size.fromHeight(36),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: CocolyChatTheme.surface,
            border: Border.all(color: CocolyChatTheme.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 10,
                    backgroundColor: Color(0xFFE15ED6),
                    child: Icon(PhosphorIconsRegular.smiley, size: 14),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      _visitorLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CocolyChatTheme.text(
                        13,
                        weight: FontWeight.w600,
                        color: CocolyChatTheme.secondaryText,
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.replyMessage case final reply?) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  decoration: BoxDecoration(
                    color: CocolyChatTheme.surfaceSecondary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              reply.fromVisitor
                                  ? 'You'
                                  : reply.senderName ?? 'Team member',
                              style: CocolyChatTheme.text(
                                12,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              reply.text.isNotEmpty
                                  ? reply.text
                                  : reply.attachment?.previewLabel ?? 'Message',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CocolyChatTheme.text(13),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel reply',
                        onPressed: widget.onClearReply,
                        icon: const Icon(PhosphorIconsRegular.x, size: 16),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (recording)
                Row(
                  children: [
                    const Icon(
                      PhosphorIconsFill.record,
                      size: 14,
                      color: CocolyChatTheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final level in _levels)
                            Container(
                              width: 2,
                              height: 5 + 18 * level,
                              decoration: BoxDecoration(
                                color: CocolyChatTheme.primaryText(context),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_recordingElapsed.inMinutes}:${(_recordingElapsed.inSeconds % 60).toString().padLeft(2, '0')}',
                      style: CocolyChatTheme.text(
                        12,
                        color: CocolyChatTheme.secondaryText,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cancel voice recording',
                      onPressed: _recording && !_stoppingVoice
                          ? () => unawaited(_stopVoice(false))
                          : null,
                      icon: const Icon(PhosphorIconsRegular.x, size: 17),
                    ),
                  ],
                )
              else
                TextField(
                  controller: _draft,
                  focusNode: _focus,
                  enabled: widget.onSend != null,
                  minLines: 1,
                  maxLines: 5,
                  onChanged: (value) {
                    setState(() {});
                    widget.onDraftChanged?.call(value);
                  },
                  onSubmitted: (_) => unawaited(_send()),
                  textInputAction: TextInputAction.send,
                  style: CocolyChatTheme.text(15),
                  decoration: InputDecoration(
                    hintText: 'Write a message…',
                    hintStyle: CocolyChatTheme.text(
                      15,
                      color: CocolyChatTheme.secondaryText,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                ),
              if (_attachment != null)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: CocolyChatTheme.surfaceSecondary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(switch (_attachment!.displayKind) {
                        CocolyAttachmentKind.image =>
                          PhosphorIconsRegular.image,
                        CocolyAttachmentKind.audio =>
                          PhosphorIconsRegular.microphone,
                        _ => PhosphorIconsRegular.file,
                      }, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _attachment!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CocolyChatTheme.text(13),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove attachment',
                        onPressed: () {
                          unawaited(discardCocolyRecordedVoice(_attachment));
                          setState(() => _attachment = null);
                          widget.onAttachmentChanged?.call(null);
                        },
                        icon: const Icon(PhosphorIconsRegular.x, size: 16),
                      ),
                    ],
                  ),
                ),
              if (_attachmentError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _attachmentError!,
                    style: CocolyChatTheme.text(
                      12,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Row(
                children: [
                  if (!recording) ...[
                    PopupMenuButton<CocolyAttachmentKind>(
                      tooltip: 'Add attachment',
                      position: PopupMenuPosition.over,
                      offset: const Offset(0, -192),
                      color: CocolyChatTheme.surface,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: CocolyChatTheme.border),
                      ),
                      enabled: widget.onSend != null && !_picking && !recording,
                      onSelected: (kind) => unawaited(_pick(kind)),
                      icon: const Icon(
                        PhosphorIconsRegular.paperclip,
                        size: 20,
                      ),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: CocolyAttachmentKind.file,
                          child: Row(
                            children: [
                              const Icon(PhosphorIconsRegular.file, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Choose file',
                                style: CocolyChatTheme.text(15),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: CocolyAttachmentKind.image,
                          child: Row(
                            children: [
                              const Icon(PhosphorIconsRegular.image, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Choose image',
                                style: CocolyChatTheme.text(15),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    CocolyChatEmojiPicker(
                      enabled: widget.onSend != null,
                      onSelect: (emoji) {
                        final text = '${_draft.text}$emoji';
                        _draft.value = TextEditingValue(
                          text: text,
                          selection: TextSelection.collapsed(
                            offset: text.length,
                          ),
                        );
                        widget.onDraftChanged?.call(text);
                        setState(() {});
                        _focus.requestFocus();
                      },
                    ),
                  ],
                  const Spacer(),
                  IconButton.filled(
                    tooltip: recording
                        ? 'Stop voice recording'
                        : widget.voiceNotesEnabled && !canSend
                        ? 'Record a voice note'
                        : 'Send message',
                    onPressed: recording
                        ? _recording && !_stoppingVoice
                              ? () => unawaited(_stopVoice(true))
                              : null
                        : widget.voiceNotesEnabled &&
                              !canSend &&
                              widget.onSend != null
                        ? () => unawaited(_startVoice())
                        : canSend
                        ? () => unawaited(_send())
                        : null,
                    style: IconButton.styleFrom(
                      backgroundColor: recording
                          ? CocolyChatTheme.error
                          : canSend
                          ? CocolyChatTheme.primaryText(context)
                          : CocolyChatTheme.surfaceSecondary,
                      foregroundColor: recording || canSend
                          ? Colors.white
                          : CocolyChatTheme.secondaryText,
                      disabledBackgroundColor: CocolyChatTheme.surfaceSecondary,
                      disabledForegroundColor: CocolyChatTheme.secondaryText,
                    ),
                    icon: Icon(
                      recording
                          ? PhosphorIconsFill.stop
                          : widget.voiceNotesEnabled && !canSend
                          ? PhosphorIconsRegular.microphone
                          : PhosphorIconsRegular.arrowRight,
                      size: 21,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
