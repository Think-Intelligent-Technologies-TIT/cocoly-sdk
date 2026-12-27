import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens native chat from the launcher', (tester) async {
    await tester.pumpWidget(const CocolyChatExample());
    expect(find.text('Host app'), findsOneWidget);
    await tester.tap(find.byType(CocolyChatWidget));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatScreen), findsOneWidget);
    expect(find.text('How can we help?'), findsOneWidget);
  });

  testWidgets('dedicated page has a composer and returns to the host', (
    tester,
  ) async {
    await tester.pumpWidget(const CocolyChatExample());
    await tester.tap(find.text('Open dedicated chat page'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatPage), findsOneWidget);
    expect(find.text('How can we help?'), findsOneWidget);
    expect(find.byTooltip('Close chat'), findsOneWidget);
    await tester.tap(find.byTooltip('Close chat'));
    await tester.pumpAndSettle();
    expect(find.text('Host app'), findsOneWidget);
  });
}
