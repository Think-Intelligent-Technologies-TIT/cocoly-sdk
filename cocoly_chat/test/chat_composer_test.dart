import 'dart:io';
import 'dart:ui' as ui;

import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat/src/widgets/chat_composer.dart';
import 'package:cocoly_chat/src/data/native_voice_note_recorder.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final icons = FontLoader('packages/phosphoricons_flutter/PhosphorRegular');
    icons.addFont(
      rootBundle.load('packages/phosphoricons_flutter/lib/fonts/Phosphor.ttf'),
    );
    await icons.load();
    final filledIcons = FontLoader(
      'packages/phosphoricons_flutter/PhosphorFill',
    );
    filledIcons.addFont(
      rootBundle.load(
        'packages/phosphoricons_flutter/lib/fonts/Phosphor-Fill.ttf',
      ),
    );
    await filledIcons.load();
    final fonts = FontLoader('packages/cocoly_chat/Figtree');
    fonts.addFont(
      rootBundle.load('packages/cocoly_chat/assets/fonts/Figtree-Regular.ttf'),
    );
    fonts.addFont(
      rootBundle.load('packages/cocoly_chat/assets/fonts/Figtree-SemiBold.ttf'),
    );
    await fonts.load();
    if (Platform.environment['COCOLY_MATERIAL_FONT'] case final path?) {
      final materialIcons = FontLoader('MaterialIcons');
      materialIcons.addFont(
        File(path).readAsBytes().then(ByteData.sublistView),
      );
      await materialIcons.load();
      final roboto = FontLoader('Roboto');
      roboto.addFont(
        File(
          '${File(path).parent.path}/Roboto-Regular.ttf',
        ).readAsBytes().then(ByteData.sublistView),
      );
      await roboto.load();
    }
    if (Platform.environment['COCOLY_EMOJI_FONT'] case final path?) {
      final emoji = FontLoader('Apple Color Emoji');
      emoji.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await emoji.load();
    }
  });

  testWidgets('picks an image and sends it without message text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 664);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    CocolyAttachmentKind? selectedKind;
    CocolyChatAttachment? sentAttachment;
    String? sentText;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Column(
              children: [
                const Spacer(),
                CocolyChatComposer(
                  pickAttachment: (kind) async {
                    selectedKind = kind;
                    return const CocolyChatAttachment(
                      name: 'photo.png',
                      size: 1200,
                      kind: CocolyAttachmentKind.image,
                      localPath: '/tmp/photo.png',
                    );
                  },
                  onSend: (text, attachment) {
                    sentText = text;
                    sentAttachment = attachment;
                    return true;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Add attachment'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-attachment-menu.png'),
    );
    await tester.tap(find.text('Choose image'));
    await tester.pumpAndSettle();
    expect(selectedKind, CocolyAttachmentKind.image);
    expect(find.text('photo.png'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-attachment-selected.png'),
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(sentText, '');
    expect(sentAttachment?.name, 'photo.png');
    expect(find.text('photo.png'), findsNothing);
  });

  testWidgets(
    'suggested questions disappear while drafting and return when cleared',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CocolyChatComposer(
              suggestedQuestions: const ['Can I learn more?'],
              pickAttachment: (_) async => const CocolyChatAttachment(
                name: 'guide.pdf',
                size: 10,
                kind: CocolyAttachmentKind.file,
                localPath: '/tmp/guide.pdf',
              ),
              onSend: (_, _) => true,
            ),
          ),
        ),
      );
      final suggestions = find.byWidgetPredicate(
        (widget) => widget is TextButton,
      );
      expect(suggestions, findsOneWidget);
      await tester.tap(find.text('Can I learn more?'));
      await tester.pump();
      expect(suggestions, findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Can I learn more?',
      );
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      expect(suggestions, findsOneWidget);
      await tester.tap(find.byTooltip('Add attachment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose file'));
      await tester.pumpAndSettle();
      expect(find.text('guide.pdf'), findsOneWidget);
      expect(suggestions, findsNothing);
    },
  );

  testWidgets('emoji picker inserts into the native composer draft', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 664);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    String? draft;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Column(
              children: [
                const Spacer(),
                CocolyChatComposer(
                  onSend: (_, _) => true,
                  onDraftChanged: (value) => draft = value,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Add emoji'));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-emoji-picker.png'),
    );
    await tester.tap(find.text('😀').first);
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsNothing);
    expect(draft, '😀');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '😀',
    );
    await tester.tap(find.byTooltip('Add emoji'));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsOneWidget);
    await tester.tapAt(const Offset(20, 100));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsNothing);
    await tester.tap(find.byTooltip('Add emoji'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsNothing);
  });

  testWidgets('shows a picker failure without losing the draft', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CocolyChatComposer(
            pickAttachment: (_) async => throw const CocolyChatException(
              'Choose a file smaller than 10 MB.',
            ),
            onSend: (_, _) => true,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Please see this');
    await tester.tap(find.byTooltip('Add attachment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a file smaller than 10 MB.'), findsOneWidget);
    expect(find.text('Please see this'), findsOneWidget);
  });

  testWidgets('keeps the draft when sending cannot start a session', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CocolyChatComposer(onSend: (_, _) => ++attempts > 1),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Keep this text');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Keep this text'), findsOneWidget);
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Keep this text'), findsNothing);
  });

  testWidgets('records, previews, and sends a native voice note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 664);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    final recorder = _FakeVoiceNoteRecorder();
    CocolyChatAttachment? sent;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Column(
              children: [
                const Spacer(),
                CocolyChatComposer(
                  voiceNotesEnabled: true,
                  voiceNoteRecorderFactory: () => recorder,
                  onSend: (_, attachment) {
                    sent = attachment;
                    return true;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('Record a voice note'), findsOneWidget);
    await tester.tap(find.byTooltip('Record a voice note'));
    await tester.pump();
    expect(recorder.started, isTrue);
    expect(find.byTooltip('Stop voice recording'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-voice-recording.png'),
    );
    await tester.tap(find.byTooltip('Stop voice recording'));
    await tester.pumpAndSettle();
    expect(recorder.stopped, isTrue);
    expect(find.text('Voice message (0:01).m4a'), findsOneWidget);
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    expect(sent?.kind, CocolyAttachmentKind.audio);
    expect(sent?.name, 'Voice message (0:01).m4a');
  });
}

class _FakeVoiceNoteRecorder implements CocolyVoiceNoteRecorder {
  bool started = false;
  bool stopped = false;

  @override
  Stream<double> get levels => const Stream.empty();

  @override
  Future<void> start() async => started = true;

  @override
  Future<CocolyChatAttachment> stop(Duration duration) async {
    stopped = true;
    return const CocolyChatAttachment(
      name: 'Voice message (0:01).m4a',
      size: 1024,
      kind: CocolyAttachmentKind.audio,
      localPath: '/tmp/voice-note.m4a',
    );
  }

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}
}

Future<void> _preview(GlobalKey boundary, String name) async {
  if (Platform.environment['COCOLY_RENDER_PREVIEW'] != '1') return;
  final render =
      boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = await render.toImage(pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('/tmp/$name').writeAsBytes(bytes!.buffer.asUint8List());
  image.dispose();
}
