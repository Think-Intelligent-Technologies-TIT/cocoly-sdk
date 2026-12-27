import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:cocoly_chat_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('host opens native sheet and dedicated chat page', (
    tester,
  ) async {
    await tester.pumpWidget(const CocolyChatExample());
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Open live chat'));
    await tester.pumpAndSettle();
    expect(find.text('How can we help?'), findsOneWidget);

    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hello from iOS');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(
      (await exampleDataSource.load(
        'example-installation',
      )).conversations.single.lastMessagePreview,
      'Hello from iOS',
    );
    expect(find.text('Hello from iOS'), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(BottomSheet)).dy,
      closeTo(tester.getSize(find.byType(MaterialApp)).height, 1),
    );

    await tester.tap(find.byTooltip('Close chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open dedicated chat page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat with Cocoly'));
    await tester.pumpAndSettle();
    expect(find.text('Hello from iOS'), findsOneWidget);
  });
}
