import 'package:cocoly_chat_example/main.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('host selects an emoji in native chat', (tester) async {
    await tester.pumpWidget(const CocolyChatExample());
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open live chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add emoji'));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsOneWidget);
    await tester.tap(find.text('😀').first);
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '😀');
  });
}
