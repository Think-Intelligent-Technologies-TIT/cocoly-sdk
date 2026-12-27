import 'package:cocoly_chat/src/widgets/chat_timeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('follows new messages only while the reader is near the bottom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> render(int count) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              height: 200,
              child: CocolyChatTimeline(
                revision: count,
                padding: EdgeInsets.zero,
                children: [
                  for (var index = 0; index < count; index++)
                    SizedBox(height: 50, child: Text('Message $index')),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await render(10);
    await tester.pump();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.pixels, position.maxScrollExtent);

    await render(11);
    await tester.pump();
    expect(position.pixels, position.maxScrollExtent);

    await tester.drag(find.byType(ListView), const Offset(0, 180));
    await tester.pumpAndSettle();
    final before = position.pixels;
    expect(before, lessThan(position.maxScrollExtent - 80));
    await render(12);
    await tester.pump();
    expect(position.pixels, before);
  });
}
