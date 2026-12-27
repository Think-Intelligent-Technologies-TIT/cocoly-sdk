import 'dart:io';
import 'dart:ui' as ui;

import 'package:cocoly_chat/src/widgets/chat_markdown.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final figtree = FontLoader('packages/cocoly_chat/Figtree');
    figtree.addFont(
      rootBundle.load('packages/cocoly_chat/assets/fonts/Figtree-Regular.ttf'),
    );
    figtree.addFont(
      rootBundle.load('packages/cocoly_chat/assets/fonts/Figtree-Bold.ttf'),
    );
    await figtree.load();
  });

  Widget preview(String content) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 300,
          child: CocolyChatMarkdown(
            content: content,
            style: const TextStyle(fontSize: 15, color: Colors.black),
          ),
        ),
      ),
    ),
  );

  testWidgets('renders the website chat block subset', (tester) async {
    await tester.pumpWidget(
      preview(
        '# Heading\n\nFirst **bold** line\nsecond line\n\n> Quoted\n\n- First\n- Second\n\n```\nraw code\n```',
      ),
    );

    expect(find.textContaining('Heading'), findsOneWidget);
    expect(find.textContaining('First bold line\nsecond line'), findsOneWidget);
    expect(find.textContaining('Quoted'), findsOneWidget);
    expect(find.textContaining('First'), findsWidgets);
    expect(find.textContaining('raw code'), findsOneWidget);
  });

  testWidgets('allows safe links and leaves unsafe targets as text', (
    tester,
  ) async {
    await tester.pumpWidget(
      preview(
        'Visit https://usecocoly.app. [Email](mailto:hello@example.com) [bad](javascript:alert)',
      ),
    );

    final linkSpans = <TextSpan>[];
    void collect(InlineSpan span) {
      if (span is TextSpan) {
        if (span.recognizer is TapGestureRecognizer) linkSpans.add(span);
        for (final child in span.children ?? <InlineSpan>[]) {
          collect(child);
        }
      }
    }

    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      collect(rich.text);
    }
    expect(
      linkSpans.map((span) => span.text),
      containsAll(['https://usecocoly.app.', 'Email']),
    );
    expect(linkSpans.map((span) => span.text), isNot(contains('bad')));
    expect(find.textContaining('[bad](javascript:alert)'), findsOneWidget);
  });

  testWidgets('previews formatted content in a chat bubble', (tester) async {
    if (Platform.environment['COCOLY_RENDER_PREVIEW'] != '1') return;
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            backgroundColor: const Color(0xfff8f8fa),
            body: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xfff1f1f3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const CocolyChatMarkdown(
                  content:
                      'Hi! **Welcome to Cocoly.**\n\n- Ask a question\n- Book a meeting\n\nRead our [help center](https://usecocoly.app) or email support@example.com.',
                  style: TextStyle(
                    fontFamily: 'packages/cocoly_chat/Figtree',
                    fontSize: 15,
                    color: Color(0xff18181b),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '/tmp/cocoly-flutter-markdown.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
