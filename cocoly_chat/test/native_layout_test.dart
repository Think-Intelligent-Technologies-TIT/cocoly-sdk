import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cocoly_chat/cocoly_chat.dart';
import 'package:cocoly_chat/src/widgets/chat_composer.dart';
import 'package:cocoly_chat/src/widgets/chat_component_card.dart';
import 'package:cocoly_chat/src/widgets/chat_conversation.dart';
import 'package:cocoly_chat/src/widgets/chat_conversation_intro.dart';
import 'package:cocoly_chat/src/widgets/chat_privacy_notice.dart';
import 'package:cocoly_chat/src/widgets/chat_home.dart';
import 'package:cocoly_chat/src/widgets/chat_away_card.dart';
import 'package:cocoly_chat/src/widgets/chat_last_active_label.dart';
import 'package:cocoly_chat/src/widgets/name_avatar.dart';
import 'package:cocoly_chat/src/widgets/chat_attachment_tile.dart';
import 'package:cocoly_chat/src/widgets/chat_voice_note_player.dart';
import 'package:cocoly_chat/src/widgets/chat_invitation_card.dart';
import 'package:cocoly_chat/src/widgets/chat_floating_questions.dart';
import 'package:cocoly_chat/src/widgets/chat_identity_form.dart';
import 'package:cocoly_chat/src/state/chat_controller.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/example_data_source.dart';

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
  });

  testWidgets('message rows show sender, avatar, time, and read state', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'agent-message',
                  text: 'Hello from the team.',
                  direction: CocolyMessageDirection.team,
                  createdAt: DateTime(2026, 12, 27, 14, 5),
                  senderName: 'Ada Agent',
                ),
                CocolyMessage(
                  id: 'visitor-message',
                  text: 'Thanks for your help.',
                  direction: CocolyMessageDirection.visitor,
                  createdAt: DateTime(2026, 12, 27, 14, 6),
                  status: CocolyMessageStatus.read,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ada Agent'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('2:05 PM'), findsOneWidget);
    expect(find.text('2:06 PM'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Icon && widget.semanticLabel == 'Read',
      ),
      findsOneWidget,
    );
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-message-rows.png'),
    );
  });

  testWidgets('teammate joins appear between messages by event time', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'first',
                  text: 'Can you help?',
                  direction: CocolyMessageDirection.visitor,
                  createdAt: DateTime(2026, 12, 27, 14, 5),
                ),
                CocolyMessage(
                  id: 'second',
                  text: 'Yes, I can help.',
                  direction: CocolyMessageDirection.team,
                  senderName: 'Ada Agent',
                  createdAt: DateTime(2026, 12, 27, 14, 7),
                ),
              ],
              teammateJoins: [
                CocolyTeammateJoin(
                  eventId: 'join-1',
                  name: 'Ada Agent',
                  createdAt: DateTime(2026, 12, 27, 14, 6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final first = tester.getTopLeft(find.text('Can you help?')).dy;
    final join = tester
        .getTopLeft(find.text('Ada Agent joined the conversation'))
        .dy;
    final second = tester.getTopLeft(find.text('Yes, I can help.')).dy;
    expect(first, lessThan(join));
    expect(join, lessThan(second));
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-teammate-join.png'),
    );
  });

  testWidgets('standalone message components are centered', (tester) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'component-only',
                  text: '',
                  direction: CocolyMessageDirection.team,
                  createdAt: DateTime(2026, 12, 27, 14, 5),
                  component: CocolyChatComponent(
                    type: 'quick_replies',
                    title: 'Was this useful?',
                    state: 'active',
                    expiresAt: DateTime(2026, 12, 28),
                    options: const [
                      CocolyComponentOption(id: 'yes', label: 'Yes'),
                      CocolyComponentOption(id: 'no', label: 'No'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Team member'), findsNothing);
    expect(
      tester.getCenter(find.byType(CocolyChatComponentCard)).dx,
      closeTo(195, 3),
    );
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-standalone-component.png'),
    );
  });

  test('away time uses the workspace timezone', () {
    final availability = CocolySupportAvailability(
      state: 'away',
      timezone: 'Africa/Lagos',
      nextOpenAt: DateTime.utc(2026, 12, 28, 8),
    );
    expect(
      cocolyNextOpeningLabel(availability, now: DateTime.utc(2026, 12, 27, 22)),
      'We will be back online tomorrow at 9:00 AM.',
    );
  });

  test('last active label follows the web header thresholds', () {
    final now = DateTime.utc(2026, 12, 27, 12);
    expect(
      cocolyLastActiveLabel(now.subtract(const Duration(minutes: 1)), now),
      'Active now',
    );
    expect(
      cocolyLastActiveLabel(now.subtract(const Duration(minutes: 3)), now),
      'Last active 3 min ago',
    );
    expect(
      cocolyLastActiveLabel(now.subtract(const Duration(hours: 2)), now),
      'Last active 2 hr ago',
    );
  });

  test('conversation list time follows browser date labels', () {
    final now = DateTime(2026, 12, 27, 12);
    expect(
      cocolyListTime(DateTime(2026, 12, 27, 11, 45), now: now),
      '11:45 AM',
    );
    expect(cocolyListTime(DateTime(2026, 12, 26, 16), now: now), 'Yesterday');
    expect(cocolyListTime(DateTime(2026, 12, 20), now: now), 'Dec 20');
    expect(cocolyListTime(DateTime(2025, 12, 20), now: now), 'Dec 20, 2025');
  });

  test('invitation chooses exact path, longest prefix, then everywhere', () {
    const rules = [
      CocolyInvitationRule(
        id: 'all',
        match: CocolyInvitationMatch.everywhere,
        path: '/',
        messages: ['All'],
        rotationSeconds: 10,
        buttons: [],
      ),
      CocolyInvitationRule(
        id: 'products',
        match: CocolyInvitationMatch.prefix,
        path: '/products',
        messages: ['Products'],
        rotationSeconds: 10,
        buttons: [],
      ),
      CocolyInvitationRule(
        id: 'team',
        match: CocolyInvitationMatch.prefix,
        path: '/products/team',
        messages: ['Team'],
        rotationSeconds: 10,
        buttons: [],
      ),
      CocolyInvitationRule(
        id: 'exact',
        match: CocolyInvitationMatch.path,
        path: '/products/team',
        messages: ['Exact'],
        rotationSeconds: 10,
        buttons: [],
      ),
    ];
    expect(matchCocolyInvitationRule(rules, '/products/team?x=1')?.id, 'exact');
    expect(matchCocolyInvitationRule(rules, '/products/team/plus')?.id, 'team');
    expect(matchCocolyInvitationRule(rules, '/products-other')?.id, 'all');
    expect(cocolyPagePath('/products?ref=app'), '/products');
    expect(cocolyPagePath('https://example.test/products'), '/');
  });

  testWidgets('dedicated page starts with the configured AI greeting', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: CocolyChatPage(
            installationId: 'page-greeting-preview',
            pagePath: '/products',
            dataSource: ExampleChatDataSource(showInvitationPreview: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat').first);
    await tester.pumpAndSettle();
    expect(find.text('Tell us about your team. We can help.'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-page-greeting.png'),
    );
  });

  testWidgets('native invitation sends its question into a new chat', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: const Center(child: Text('Host app')),
            floatingActionButton: CocolyChatWidget(
              installationId: 'invitation-preview',
              dataSource: ExampleChatDataSource(showInvitationPreview: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatInvitationCard), findsOneWidget);
    expect(find.byType(CocolyChatBubble), findsNothing);
    expect(find.text('Tell us about your team. We can help.'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-invitation-card.png'),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('Tell us about your team. We can help.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'My question');
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('Tell us about your team. We can help.'), findsOneWidget);
    await tester.tap(find.byTooltip('Send invitation message'));
    await tester.pumpAndSettle();
    expect(find.text('My question'), findsOneWidget);
    expect(find.byType(CocolyChatInvitationCard), findsNothing);
    expect(find.text('Tell us about your team. We can help.'), findsNothing);
  });

  testWidgets('opening an invitation shows its AI greeting in chat', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            floatingActionButton: CocolyChatWidget(
              installationId: 'greeting-preview',
              dataSource: ExampleChatDataSource(showInvitationPreview: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat with sales now'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatInvitationCard), findsNothing);
    expect(find.text('Tell us about your team. We can help.'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-invitation-greeting.png'),
    );
  });

  testWidgets('removing the launcher also closes its open chat sheet', (
    tester,
  ) async {
    _size(tester);
    final mounted = ValueNotifier(true);
    addTearDown(mounted.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: ValueListenableBuilder<bool>(
            valueListenable: mounted,
            builder: (context, visible, _) => visible
                ? CocolyChatWidget(
                    installationId: 'example-installation',
                    dataSource: ExampleChatDataSource(),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CocolyChatBubble));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatScreen), findsOneWidget);

    mounted.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatWidget), findsNothing);
    expect(find.byType(CocolyChatScreen), findsNothing);
  });

  testWidgets('changing installation closes the previous chat sheet', (
    tester,
  ) async {
    _size(tester);
    final installationId = ValueNotifier('example-installation');
    final source = ExampleChatDataSource();
    addTearDown(installationId.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: ValueListenableBuilder<String>(
            valueListenable: installationId,
            builder: (context, value, _) =>
                CocolyChatWidget(installationId: value, dataSource: source),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CocolyChatBubble));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatScreen), findsOneWidget);

    installationId.value = 'another-installation';
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatScreen), findsNothing);
    expect(find.byType(CocolyChatBubble), findsOneWidget);
  });

  testWidgets(
    'calling invitation collects contact consent before presenting call',
    (tester) async {
      _size(tester);
      final boundary = GlobalKey();
      final source = ExampleChatDataSource(
        showInvitationPreview: true,
        showCallingPreview: true,
        requireIdentity: true,
      );
      CocolyCallRequest? presented;
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              floatingActionButton: CocolyChatWidget(
                installationId: 'calling-invitation-preview',
                dataSource: source,
                callPresenter: (_, request) async => presented = request,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Audio call'), findsOneWidget);
      expect(find.byTooltip('Start audio call'), findsOneWidget);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-calling-invitation.png'),
      );
      await tester.tap(find.text('Audio call'));
      await tester.pumpAndSettle();
      expect(
        find.text('Share your details so Cocoly can connect your call.'),
        findsOneWidget,
      );
      expect(presented, isNull);
      await tester.enterText(find.byType(TextFormField).at(0), 'Visitor');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'visitor@example.test',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save details'));
      await tester.pumpAndSettle();
      expect(presented?.installationId, 'calling-invitation-preview');
      expect(presented?.conversationId, startsWith('example-'));
      expect(identical(presented?.dataSource, source), true);
      expect(find.text('Tell us about your team. We can help.'), findsNothing);
    },
  );

  testWidgets('bundled call screen opens from the default launcher', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(
      showInvitationPreview: true,
      showCallingPreview: true,
      requireIdentity: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: CocolyChatWidget(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audio call'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Visitor');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'visitor@example.test',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save details'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyNativeCallPage), findsOneWidget);
  });

  testWidgets('bundled call screen opens from the dedicated page', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(
      showCallingPreview: true,
      requireIdentity: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Voice call'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Visitor');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'visitor@example.test',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save details'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyNativeCallPage), findsOneWidget);
  });

  testWidgets('active chat presents one incoming call', (tester) async {
    final source = _IncomingCallSource();
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    await controller.load();
    await controller.startConversation();
    await controller.send('Hello');
    final presented = <CocolyCallRequest>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatScreen(
          controller: controller,
          callPresenter: (_, request) async => presented.add(request),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(presented, hasLength(1));
    expect(presented.single.incomingCallId, 'incoming-call');
    expect(
      presented.single.conversation?.id,
      controller.selectedConversationId,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(presented, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('conversation header names the actual participants', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: const [],
              participants: const [
                CocolyTeamMember(
                  name: 'Ada Lovelace',
                  email: 'ada@example.com',
                ),
                CocolyTeamMember(name: 'Grace Hopper'),
              ],
              participantCount: 2,
              lastActiveAt: DateTime.now().subtract(const Duration(minutes: 3)),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Ada and Grace'), findsOneWidget);
    expect(find.text('Last active 3 min ago'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-participant-header.png'),
    );
    await tester.tap(find.byTooltip('View support team'));
    await tester.pumpAndSettle();
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
  });

  testWidgets('conversation introduction offers calling under team avatars', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    var calls = 0;
    Widget conversation({bool closed = false}) => MaterialApp(
      home: RepaintBoundary(
        key: boundary,
        child: Scaffold(
          body: CocolyChatConversation(
            title: 'Customer support',
            messages: const [],
            aiAgent: const CocolyAgent(name: 'Ava', avatar: 'test-avatar'),
            teamMembers: const [CocolyTeamMember(name: 'Ada')],
            onCall: () => calls++,
            closed: closed,
            onStartNewConversation: () {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(conversation());
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatConversationIntro), findsOneWidget);
    final semantics = tester.ensureSemantics();
    final intro = tester.getSemantics(find.byType(CocolyChatConversationIntro));
    expect(intro.label, contains('Support team: Ava, Ada'));
    semantics.dispose();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-call-intro.png'),
    );
    await tester.tap(find.text('Audio call'));
    expect(calls, 1);

    await tester.pumpWidget(conversation(closed: true));
    await tester.pumpAndSettle();
    expect(find.text('Audio call'), findsNothing);
  });

  testWidgets('away home shows the support card and can start a chat', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    var started = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: CocolyChatHome(
              organizationName: 'Cocoly',
              intro: const CocolyIntro(
                greeting: 'Hi there 👋',
                heading: 'How can we help?',
                description: 'Chat with our team.',
              ),
              onStart: () => started = true,
              supportAvailability: const CocolySupportAvailability(
                state: 'away',
                timezone: 'Africa/Lagos',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('We are away at the moment'), findsOneWidget);
    expect(find.text('Start new chat'), findsNothing);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-away-home.png'),
    );
    await tester.tap(find.text('Start Conversation'));
    expect(started, true);
  });

  testWidgets('away home scrolls on a short phone', (tester) async {
    _size(tester);
    tester.view.physicalSize = const Size(320, 320);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CocolyChatHome(
            organizationName: 'Cocoly',
            intro: const CocolyIntro(
              greeting: 'Hi there',
              heading: 'How can we help?',
              description: 'Chat with our team.',
            ),
            onStart: () {},
            supportAvailability: const CocolySupportAvailability(
              state: 'away',
              timezone: 'Africa/Lagos',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Start Conversation'));
    expect(find.text('Start Conversation'), findsOneWidget);
  });

  testWidgets(
    'dedicated page moves from home to conversation and renders messages',
    (tester) async {
      _size(tester);
      final source = ExampleChatDataSource();
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: CocolyChatPage(
              installationId: 'example-installation',
              dataSource: source,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Start new chat'), findsOneWidget);
      expect(find.text('Conversation'), findsNothing);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-dedicated-home.png'),
      );

      await tester.tap(find.text('Start new chat'));
      await tester.pumpAndSettle();
      expect(find.text('Conversation'), findsOneWidget);
      expect(find.text('Customer support'), findsOneWidget);
      expect(find.text('Can I learn more?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Hello from Flutter');
      await tester.pump();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(find.text('Hello from Flutter'), findsOneWidget);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-chat-conversation.png'),
      );

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Start new'), findsOneWidget);
      expect(find.text('Hello from Flutter'), findsOneWidget);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-conversation-list.png'),
      );
    },
  );

  testWidgets('draft text stays with its conversation when switching chats', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(showBookingPreview: true);
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Private draft');
    await tester.pump();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a time to meet'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Private draft',
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    final conversations = (await source.load(
      'example-installation',
    )).conversations;
    expect(conversations.first.lastMessagePreview, 'Private draft');
    expect(conversations.last.lastMessagePreview, 'Choose a time to meet');
  });

  testWidgets(
    'dedicated tablet page shows sidebar beside native conversation',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = ExampleChatDataSource(showBookingPreview: true);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: CocolyChatPage(
              installationId: 'example-installation',
              dataSource: source,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CocolyChatHome), findsOneWidget);
      expect(find.byType(CocolyChatConversation), findsOneWidget);
      expect(find.text('Home'), findsNothing);
      expect(find.byType(CocolyChatPrivacyNotice), findsOneWidget);
      expect(find.text('Powered by'), findsOneWidget);
      expect(
        (await source.load('example-installation')).conversations.length,
        1,
      );
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-tablet-empty.png'),
      );
      await tester.enterText(find.byType(TextField), 'Hello from the tablet');
      await tester.pump();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Hello from the tablet'), findsWidgets);
      expect(
        (await source.load('example-installation')).conversations.length,
        2,
      );
      expect(find.byType(CocolyChatPrivacyNotice), findsNothing);
      await tester.tap(find.text('Choose a time to meet'));
      await tester.pumpAndSettle();
      expect(find.text('Let’s find a time to talk.'), findsOneWidget);
      expect(find.byType(CocolyChatHome), findsOneWidget);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-tablet-conversation.png'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('dedicated page fits a narrow tablet viewport', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: ExampleChatDataSource(showBookingPreview: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatHome), findsOneWidget);
    expect(find.byType(CocolyChatConversation), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('installation branding colors the launcher and chat actions', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(primaryColor: '#68D391');
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: CocolyChatPage(
              installationId: 'example-installation',
              dataSource: source,
            ),
            floatingActionButton: CocolyChatWidget(
              installationId: 'example-installation',
              dataSource: source,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final launcherMaterial = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(CocolyChatBubble),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(launcherMaterial.color, isNot(const Color(0xFF68D391)));
    expect(launcherMaterial.color!.computeLuminance(), lessThanOrEqualTo(0.30));
    final start = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Start new chat'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      ),
    );
    final actionColor = start.style!.backgroundColor!.resolve({})!;
    expect(actionColor, const Color(0xFF3B7B54));
    expect(actionColor.computeLuminance(), lessThanOrEqualTo(0.179));
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-custom-brand.png'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('launcher preserves an unsent draft across sheet reopen', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: CocolyChatWidget(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open live chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Return to this draft');
    await tester.pump();
    await tester.tap(find.byTooltip('Close chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open live chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Return to this draft',
    );
    expect((await source.load('example-installation')).conversations, isEmpty);
  });

  testWidgets('composer attachment does not leak into another conversation', (
    tester,
  ) async {
    _size(tester);
    const attachment = CocolyChatAttachment(
      name: 'private-guide.pdf',
      size: 24,
      kind: CocolyAttachmentKind.file,
      localPath: '/tmp/private-guide.pdf',
    );
    Widget conversation(String id, CocolyChatAttachment? selected) =>
        MaterialApp(
          home: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              conversationId: id,
              messages: const [],
              initialAttachment: selected,
              onSend: (_, _) => true,
            ),
          ),
        );
    await tester.pumpWidget(conversation('one', attachment));
    expect(find.text('private-guide.pdf'), findsOneWidget);
    await tester.pumpWidget(conversation('two', null));
    expect(find.text('private-guide.pdf'), findsNothing);
    await tester.pumpWidget(conversation('one', attachment));
    expect(find.text('private-guide.pdf'), findsOneWidget);
  });

  testWidgets('floating widget opens a native sheet and expands', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: const Center(child: Text('Host app')),
            floatingActionButton: CocolyChatWidget(
              installationId: 'example-installation',
              dataSource: ExampleChatDataSource(),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CocolyChatBubble));
    await tester.pumpAndSettle();
    expect(find.text('Start new chat'), findsOneWidget);
    expect(find.text('Host app'), findsOneWidget);
    final height = tester.getSize(find.byType(CocolyChatScreen)).height;
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-widget-home.png'),
    );
    await tester.tap(find.byTooltip('Expand chat'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(CocolyChatScreen)).height,
      greaterThan(height),
    );
    await tester.tap(find.byTooltip('Expand chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    expect(find.text('Can I learn more?'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-widget-conversation.png'),
    );
  });

  testWidgets('floating question opens a new chat with an unsent draft', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            floatingActionButton: CocolyChatWidget(
              installationId: 'floating-preview',
              dataSource: ExampleChatDataSource(showFloatingPreview: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatFloatingQuestions), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-floating-questions.png'),
    );
    await tester.tap(find.text('What can Cocoly do?'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatFloatingQuestions), findsNothing);
    expect(find.byType(CocolyChatComposer), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'What can Cocoly do?',
    );
  });

  testWidgets('floating questions can be dismissed', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    _size(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: CocolyChatWidget(
            installationId: 'floating-dismiss-preview',
            dataSource: ExampleChatDataSource(showFloatingPreview: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hide suggested questions'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatFloatingQuestions), findsNothing);
    expect(find.byType(CocolyChatBubble), findsOneWidget);
    expect(
      await const FlutterSecureStorage().read(
        key: 'cocoly_chat_floating_questions_hidden:floating-dismiss-preview',
      ),
      '1',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: CocolyChatWidget(
            installationId: 'floating-dismiss-preview',
            dataSource: ExampleChatDataSource(showFloatingPreview: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatFloatingQuestions), findsNothing);
  });

  testWidgets('sheet keeps the composer above the keyboard', (tester) async {
    _size(tester);
    addTearDown(tester.view.resetViewInsets);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            floatingActionButton: CocolyChatWidget(
              installationId: 'example-installation',
              dataSource: ExampleChatDataSource(),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CocolyChatBubble));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(CocolyChatComposer)).dy,
      lessThanOrEqualTo(404),
    );
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-widget-keyboard-inset.png'),
    );
  });

  testWidgets('booking and attachment preview fit in the dedicated page', (
    tester,
  ) async {
    _size(tester);
    tester.view.physicalSize = const Size(390, 844);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: CocolyChatPage(
            installationId: 'example-installation',
            dataSource: ExampleChatDataSource(showBookingPreview: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a time to meet'));
    await tester.pumpAndSettle();
    expect(find.text('Product introduction'), findsOneWidget);
    expect(find.text('Attachment'), findsOneWidget);
    await tester.runAsync(
      () =>
          _preview(boundary, 'cocoly-flutter-dedicated-booking-attachment.png'),
    );
  });

  testWidgets('booking and attachment preview fit in the widget sheet', (
    tester,
  ) async {
    _size(tester);
    tester.view.physicalSize = const Size(390, 844);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            floatingActionButton: CocolyChatWidget(
              installationId: 'example-installation',
              dataSource: ExampleChatDataSource(showBookingPreview: true),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CocolyChatBubble));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a time to meet'));
    await tester.pumpAndSettle();
    expect(find.text('Product introduction'), findsOneWidget);
    expect(find.text('Attachment'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-sheet-booking-attachment.png'),
    );
  });

  testWidgets('long press replies to an earlier message', (tester) async {
    _size(tester);
    final source = ExampleChatDataSource(showBookingPreview: true);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: CocolyChatPage(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a time to meet'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Here is a short guide.'));
    await tester.pumpAndSettle();
    expect(find.text('Copy message'), findsOneWidget);
    expect(find.text('Reply to message'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-message-actions.png'),
    );
    await tester.tap(find.text('Reply to message'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel reply'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-reply-composer.png'),
    );
    await tester.enterText(find.byType(TextField), 'Thanks for the guide');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    final conversation = (await source.load(
      'example-installation',
    )).conversations.single;
    expect(conversation.messages.last.text, 'Thanks for the guide');
    expect(conversation.messages.last.replyToMessageId, 'attachment-preview');
    expect(find.byTooltip('Cancel reply'), findsNothing);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-reply-message.png'),
    );
  });

  testWidgets('long press copies message text', (tester) async {
    _size(tester);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final source = ExampleChatDataSource(showBookingPreview: true);
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a time to meet'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Here is a short guide.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy message'));
    await tester.pumpAndSettle();
    expect(copied, 'Here is a short guide.');
    expect(find.text('Message copied'), findsOneWidget);
  });

  testWidgets('first message collects contact details before sending', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(requireIdentity: true);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: CocolyChatPage(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hello from Flutter');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(
      (await source.load('example-installation')).installation.identityFields,
      ['name', 'email'],
    );
    expect(find.text('Send your message'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Hello from Flutter',
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Send your message'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Send message'),
          )
          .onPressed,
      isNull,
    );
    expect((await source.load('example-installation')).conversations, isEmpty);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-identity-form.png'),
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'visitor@example.test',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Send message'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Hello from Flutter'), findsOneWidget);
    expect(
      (await source.load(
        'example-installation',
      )).conversations.single.identityProvided,
      isTrue,
    );
  });

  testWidgets('composer uses the consented visitor name', (tester) async {
    _size(tester);
    final boundary = GlobalKey();
    Future<void> show({String? name, bool identified = false}) =>
        tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Scaffold(
                body: CocolyChatConversation(
                  title: 'Support',
                  messages: const [],
                  visitorName: name,
                  identityProvided: identified,
                ),
              ),
            ),
          ),
        );
    await show(name: 'Ada Visitor', identified: true);
    expect(find.text('Ada (You)'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-visitor-composer.png'),
    );
    await show(identified: true);
    expect(find.text('You'), findsOneWidget);
    await show();
    expect(find.text('Anonymous (You)'), findsOneWidget);
  });

  testWidgets('conversation rows use browser participant labels', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    final now = DateTime(2026);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: CocolyChatHome(
              organizationName: 'Example Shop',
              aiAgent: const CocolyAgent(name: 'Ava', avatar: 'test-avatar'),
              intro: const CocolyIntro(
                greeting: 'Hello',
                heading: 'How can we help?',
                description: 'Send a message.',
              ),
              onStart: () {},
              conversations: [
                CocolyConversation(id: 'new', updatedAt: now),
                CocolyConversation(
                  id: 'answered',
                  updatedAt: now,
                  lastMessagePreview: 'Hello',
                ),
                CocolyConversation(
                  id: 'team',
                  updatedAt: now,
                  lastMessagePreview: 'We can help',
                  participantCount: 2,
                  participants: const [
                    CocolyTeamMember(name: 'Ada Visitor'),
                    CocolyTeamMember(name: 'Ben Helper'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New conversation'), findsOneWidget);
    expect(find.text('Chat with Example Shop'), findsOneWidget);
    expect(find.text('Ada and Ben'), findsOneWidget);
    expect(find.byType(CocolyTeamAvatars), findsNWidgets(3));
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-conversation-labels.png'),
    );
  });

  testWidgets(
    'conversation rows expose unread state and a screen reader action',
    (tester) async {
      final semantics = tester.ensureSemantics();
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CocolyChatHome(
              organizationName: 'Example Shop',
              intro: const CocolyIntro(
                greeting: 'Hello',
                heading: 'How can we help?',
                description: 'Send a message.',
              ),
              onStart: () {},
              onSelectConversation: (id) => selected = id,
              conversations: [
                CocolyConversation(
                  id: 'team',
                  updatedAt: DateTime(2026),
                  lastMessagePreview: 'We can help',
                  unreadCount: 3,
                  participantCount: 1,
                  participants: const [CocolyTeamMember(name: 'Ada Visitor')],
                ),
              ],
            ),
          ),
        ),
      );
      final row = find.bySemanticsLabel(
        RegExp(r'Ada, We can help, 3 unread messages'),
      );
      expect(row, findsOneWidget);
      expect(
        tester
            .getSemantics(row)
            .getSemanticsData()
            .hasAction(ui.SemanticsAction.tap),
        isTrue,
      );
      await tester.tap(find.text('Ada'));
      expect(selected, 'team');
      semantics.dispose();
    },
  );

  testWidgets('floating questions expose named screen reader actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    String? selected;
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CocolyChatFloatingQuestions(
            questions: const ['Where is my order?'],
            onSelect: (question) => selected = question,
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );
    final question = find.bySemanticsLabel('Where is my order?');
    final dismiss = find.bySemanticsLabel('Hide suggested questions');
    expect(question, findsOneWidget);
    expect(dismiss, findsOneWidget);
    expect(
      tester
          .getSemantics(question)
          .getSemanticsData()
          .hasAction(ui.SemanticsAction.tap),
      isTrue,
    );
    expect(
      tester
          .getSemantics(dismiss)
          .getSemanticsData()
          .hasAction(ui.SemanticsAction.tap),
      isTrue,
    );
    await tester.tap(find.text('Where is my order?'));
    await tester.tap(find.byIcon(PhosphorIconsRegular.x));
    expect(selected, 'Where is my order?');
    expect(dismissed, isTrue);
    semantics.dispose();
  });

  testWidgets('open remote chat keeps its session active only in foreground', (
    tester,
  ) async {
    _size(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final source = _PresenceSource();
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 5));
    expect(source.presenceCount, 0);
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 5));
    expect(source.presenceCount, 0);
    await tester.enterText(find.byType(TextField), 'Hello from Flutter');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 5));
    expect(source.presenceCount, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 5));
    expect(source.presenceCount, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('new chat asks for details if prior consent cannot carry over', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(
      requireIdentity: true,
      carryPriorIdentity: false,
    );
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.startConversation();
    expect(
      await controller.shareIdentity(email: 'visitor@example.test'),
      isTrue,
    );
    await controller.startConversation();
    expect(controller.selectedConversation!.identityProvided, isTrue);
    expect(controller.selectedConversation!.messages, isEmpty);
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatScreen(
          controller: controller,
          startNewConversation: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A new question');
    await tester.pump();
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Send message'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(controller.selectedConversationIsDraft, isFalse);
    expect(controller.selectedConversation!.identityProvided, isFalse);
    expect(find.text('Send your message'), findsOneWidget);
    expect(
      (await source.load('example-installation')).conversations,
      hasLength(2),
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'visitor@example.test',
    );
    await tester.pump();
    await tester.tap(find.text('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('A new question'), findsOneWidget);
  });

  testWidgets('new chat sends directly when prior consent carries over', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(requireIdentity: true);
    final controller = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.startConversation();
    expect(
      await controller.shareIdentity(email: 'visitor@example.test'),
      isTrue,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatScreen(
          controller: controller,
          startNewConversation: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A new question');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Send your message'), findsNothing);
    expect(controller.selectedConversationIsDraft, isFalse);
    expect(controller.selectedConversation!.identityProvided, isTrue);
    expect(find.text('A new question'), findsOneWidget);
    expect(
      (await source.load('example-installation')).conversations,
      hasLength(2),
    );
  });

  testWidgets('restored home opens a new chat with prior consent', (
    tester,
  ) async {
    _size(tester);
    final source = ExampleChatDataSource(requireIdentity: true);
    final previous = CocolyChatController(
      installationId: 'example-installation',
      dataSource: source,
    );
    await previous.load();
    await previous.startConversation();
    expect(await previous.shareIdentity(email: 'visitor@example.test'), isTrue);
    previous.dispose();

    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A returning question');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Send your message'), findsNothing);
    expect(find.text('A returning question'), findsOneWidget);
    expect(
      (await source.load('example-installation')).conversations,
      hasLength(2),
    );
  });

  testWidgets('contact form converts a national phone number for the API', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    String? submittedPhone;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en', 'NG'),
          supportedLocales: const [Locale('en', 'NG'), Locale('en', 'US')],
          home: Scaffold(
            body: CocolyChatIdentityForm(
              organizationName: 'Cocoly',
              fields: const ['name', 'email', 'phone'],
              onSubmit: ({name, email, phoneNumber}) async {
                submittedPhone = phoneNumber;
                return true;
              },
              onCancel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+234'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'visitor@example.test',
    );
    await tester.enterText(find.byType(TextFormField).at(2), '08031234567');
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-identity-phone.png'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Send message'));
    await tester.pumpAndSettle();
    expect(submittedPhone, '+2348031234567');
  });

  testWidgets('contact form lets visitors choose their phone country', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    String? submittedPhone;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en', 'NG'),
          supportedLocales: const [Locale('en', 'NG'), Locale('en', 'US')],
          home: Scaffold(
            body: CocolyChatIdentityForm(
              organizationName: 'Cocoly',
              fields: const ['email', 'phone'],
              onSubmit: ({name, email, phoneNumber}) async {
                submittedPhone = phoneNumber;
                return true;
              },
              onCancel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('+234'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'United States');
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-phone-country-picker.png'),
    );
    await tester.tap(find.text('+1 United States'));
    await tester.pumpAndSettle();
    expect(find.text('+1'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      'visitor@example.test',
    );
    await tester.enterText(find.byType(TextFormField).last, '2025550119');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Send message'));
    await tester.pumpAndSettle();
    expect(submittedPhone, '+12025550119');
  });

  testWidgets('dedicated page keeps the composer above the keyboard', (
    tester,
  ) async {
    _size(tester);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyChatPage(
          installationId: 'example-installation',
          dataSource: ExampleChatDataSource(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new chat'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(CocolyChatComposer)).dy,
      lessThanOrEqualTo(404),
    );
  });

  testWidgets('native component card submits a quick reply', (tester) async {
    _size(tester);
    final boundary = GlobalKey();
    CocolyComponentResponse? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: SafeArea(
              child: Center(
                child: CocolyChatComponentCard(
                  component: CocolyChatComponent(
                    type: 'quick_replies',
                    title: 'Was this useful?',
                    state: 'active',
                    expiresAt: DateTime.now().add(const Duration(days: 1)),
                    options: const [
                      CocolyComponentOption(id: 'yes', label: 'Yes'),
                      CocolyComponentOption(id: 'no', label: 'No'),
                    ],
                  ),
                  onRespond: (response, _) async {
                    submitted = response;
                    return true;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-component-quick-replies.png'),
    );
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(submitted?.optionId, 'yes');
  });

  testWidgets('native component form fits and submits typed fields', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    CocolyComponentResponse? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                child: Center(
                  child: CocolyChatComponentCard(
                    component: CocolyChatComponent(
                      type: 'form',
                      title: 'A few details',
                      description: 'Help us follow up with you.',
                      state: 'active',
                      expiresAt: DateTime.now().add(const Duration(days: 1)),
                      fields: const [
                        CocolyComponentField(
                          id: 'email',
                          label: 'Email',
                          type: 'email',
                          required: true,
                        ),
                        CocolyComponentField(
                          id: 'choice',
                          label: 'Topic',
                          type: 'select',
                          required: true,
                          options: [
                            CocolyComponentOption(
                              id: 'billing',
                              label: 'Billing',
                            ),
                            CocolyComponentOption(
                              id: 'product',
                              label: 'Product',
                            ),
                          ],
                        ),
                      ],
                    ),
                    onRespond: (response, _) async {
                      submitted = response;
                      return true;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-component-form.png'),
    );
    await tester.enterText(find.byType(TextFormField), 'visitor@example.test');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billing').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(submitted?.values, {
      'email': 'visitor@example.test',
      'choice': 'billing',
    });
  });

  testWidgets(
    'closed launcher refreshes unread count and stops after removal',
    (tester) async {
      _size(tester);
      final source = _UnreadSource();
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              floatingActionButton: CocolyChatWidget(
                installationId: 'example-installation',
                dataSource: source,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-closed-unread.png'),
      );
      expect(source.watchCount, 1);
      source.unreadCount = 3;
      await source.emit();
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      expect(source.refreshCount, 1);
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      await tester.pumpAndSettle();
      expect(find.byType(CocolyChatWidget), findsNothing);
      final refreshesAfterRemoval = source.refreshCount;
      await tester.pump(const Duration(minutes: 1));
      expect(source.refreshCount, refreshesAfterRemoval);
      await source.close();
    },
  );

  testWidgets('launcher watches while foregrounded and pauses when hidden', (
    tester,
  ) async {
    _size(tester);
    final source = _UnreadSource();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: CocolyChatWidget(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(source.watchCount, 1);
    await tester.tap(find.byType(CocolyChatBubble));
    await tester.pumpAndSettle();
    expect(source.watchCount, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(source.cancelCount, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(source.watchCount, 2);
    await tester.tap(find.byTooltip('Close chat'));
    await tester.pumpAndSettle();
    expect(source.cancelCount, 1);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pumpAndSettle();
    expect(source.cancelCount, 2);
    await source.close();
  });

  testWidgets('closed launcher presents each incoming call once', (
    tester,
  ) async {
    _size(tester);
    final source = _UnreadSource(showCallingPreview: true);
    final presented = <CocolyCallRequest>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: CocolyChatWidget(
            installationId: 'example-installation',
            dataSource: source,
            callPresenter: (context, request) async {
              presented.add(request);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    source.incomingCalls = const [
      CocolyIncomingCall(chatId: 'booking-preview', callId: 'call-1'),
    ];
    await source.emit();
    await tester.pumpAndSettle();
    expect(presented.map((request) => request.incomingCallId), ['call-1']);
    await source.emit();
    await tester.pumpAndSettle();
    expect(presented, hasLength(1));
    source.incomingCalls = const [];
    await source.emit();
    await tester.pumpAndSettle();
    source.incomingCalls = const [
      CocolyIncomingCall(chatId: 'booking-preview', callId: 'call-2'),
    ];
    await source.emit();
    await tester.pumpAndSettle();
    expect(presented.map((request) => request.incomingCallId), [
      'call-1',
      'call-2',
    ]);
    expect(
      presented.every(
        (request) => request.conversation?.id == 'booking-preview',
      ),
      isTrue,
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await source.close();
  });

  testWidgets('team typing appears below messages in the native conversation', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'team-message',
                  text: 'Hi, how can we help?',
                  direction: CocolyMessageDirection.team,
                  createdAt: DateTime.now(),
                ),
              ],
              teamMembers: const [CocolyTeamMember(name: 'Support')],
              typingNames: const ['Support'],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Support is typing…'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-typing.png'),
    );
  });

  testWidgets('waiting state shows only human team avatars', (tester) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'visitor-message',
                  text: 'Can someone help?',
                  direction: CocolyMessageDirection.visitor,
                  createdAt: DateTime.now(),
                ),
              ],
              teamMembers: const [CocolyTeamMember(name: 'Ada')],
              waitingForTeammate: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Waiting for a teammate'), findsOneWidget);
    final waitingRow = find
        .ancestor(
          of: find.text('Waiting for a teammate'),
          matching: find.byType(Row),
        )
        .first;
    expect(
      find.descendant(of: waitingRow, matching: find.byType(CocolyTeamAvatars)),
      findsOneWidget,
    );
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-waiting-human.png'),
    );
  });

  testWidgets(
    'closed conversation replaces the composer with a new chat action',
    (tester) async {
      _size(tester);
      final boundary = GlobalKey();
      var starts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: Scaffold(
              body: CocolyChatConversation(
                title: 'Customer support',
                messages: const [],
                closed: true,
                onStartNewConversation: () => starts++,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Chat closed'), findsOneWidget);
      expect(find.byType(CocolyChatComposer), findsNothing);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-closed-chat.png'),
      );
      await tester.tap(find.text('Start a new conversation'));
      expect(starts, 1);
    },
  );

  testWidgets('image attachments show a cached native thumbnail', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    final bytes = Uint8List.fromList(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScL/nwAAAABJRU5ErkJggg==',
      ),
    );
    var downloads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'photo',
                  serverId: 'server-photo',
                  text: '',
                  direction: CocolyMessageDirection.team,
                  createdAt: DateTime.now(),
                  attachment: const CocolyChatAttachment(
                    name: 'product.png',
                    size: 69,
                    kind: CocolyAttachmentKind.image,
                    contentType: 'image/png',
                  ),
                ),
              ],
              onDownloadAttachment: (_) async {
                downloads++;
                return bytes;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatAttachmentTile), findsOneWidget);
    expect(find.text('Photo'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(downloads, 1);
    final semantics = tester.ensureSemantics();
    final photo = tester.getSemantics(find.byType(CocolyChatAttachmentTile));
    expect(photo.label, contains('Preview Photo, product.png'));
    expect(photo.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
    semantics.dispose();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-image-thumbnail.png'),
    );
    await tester.tap(find.byType(CocolyChatAttachmentTile));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(downloads, 1);
  });

  testWidgets('audio attachment uses native voice note controls', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [
                CocolyMessage(
                  id: 'voice',
                  serverId: 'server-voice',
                  text: '',
                  direction: CocolyMessageDirection.team,
                  createdAt: DateTime.now(),
                  attachment: const CocolyChatAttachment(
                    name: 'voice-note-1.m4a',
                    size: 1200,
                    kind: CocolyAttachmentKind.audio,
                    contentType: 'audio/mp4',
                  ),
                ),
              ],
              onDownloadAttachment: (_) async => Uint8List(0),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CocolyChatVoiceNotePlayer), findsOneWidget);
    expect(find.byTooltip('Play voice note'), findsOneWidget);
    expect(find.byTooltip('Download voice note'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    final seek = tester.getSemantics(find.byType(Slider));
    expect(seek.label, 'Seek voice note');
    expect(seek.value, '0:00 of 0:00');
    semantics.dispose();
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-voice-player.png'),
    );
  });

  testWidgets('multiple long typing names fit the mobile conversation', (
    tester,
  ) async {
    _size(tester);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: boundary,
          child: const Scaffold(
            body: CocolyChatConversation(
              title: 'Customer support',
              messages: [],
              typingNames: [
                'Alexandria Customer Support Specialist',
                'Very Long Second Teammate Name',
                'Third Teammate',
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('2 others are typing'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-typing-multiple.png'),
    );
  });

  testWidgets('conversation list shows active teammate typing', (tester) async {
    _size(tester);
    final source = _UnreadSource()..typingNames = ['Support'];
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: boundary,
          child: CocolyChatPage(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Support is typing…'), findsOneWidget);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-home-typing.png'),
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pumpAndSettle();
    await source.close();
  });

  testWidgets('restored conversation summary does not show starter questions', (
    tester,
  ) async {
    _size(tester);
    final source = _UnreadSource()..summaryOnly = true;
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: CocolyChatPage(
            installationId: 'example-installation',
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a time to meet'));
    await tester.pumpAndSettle();
    expect(find.byType(CocolyChatComposer), findsOneWidget);
    expect(find.text('Can I learn more?'), findsNothing);
    expect(find.textContaining('By sending a message'), findsNothing);
    await tester.runAsync(
      () => _preview(boundary, 'cocoly-flutter-restored-summary.png'),
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await source.close();
  });

  testWidgets('privacy notice names the owner of the linked policy', (
    tester,
  ) async {
    Widget notice(String url) => MaterialApp(
      home: Scaffold(
        body: CocolyChatPrivacyNotice(
          organizationName: 'Example shop',
          url: url,
        ),
      ),
    );
    await tester.pumpWidget(notice('https://usecocoly.app/privacy'));
    expect(
      find.text('By sending a message, you agree to Cocoly’s'),
      findsOneWidget,
    );
    await tester.pumpWidget(notice('https://example.test/privacy'));
    expect(
      find.text('By sending a message, you agree to Example shop’s'),
      findsOneWidget,
    );
  });

  testWidgets(
    'closed chats sit under previous conversations and reopen as new',
    (tester) async {
      _size(tester);
      final source = _UnreadSource()..chatStatus = CocolyChatStatus.closed;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: CocolyChatPage(
              installationId: 'example-installation',
              dataSource: source,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Previous conversations'), findsOneWidget);
      expect(find.text('Choose a time to meet'), findsNothing);
      await tester.tap(find.text('Previous conversations'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a time to meet'), findsOneWidget);
      await tester.runAsync(
        () => _preview(boundary, 'cocoly-flutter-previous-conversations.png'),
      );
      await tester.tap(find.text('Choose a time to meet'));
      await tester.pumpAndSettle();
      expect(find.text('Chat closed'), findsOneWidget);
      expect(find.byType(CocolyChatComposer), findsNothing);
      await tester.tap(find.text('Start a new conversation'));
      await tester.pumpAndSettle();
      expect(find.text('Chat closed'), findsNothing);
      expect(find.byType(CocolyChatComposer), findsOneWidget);
      await source.close();
    },
  );
}

class _UnreadSource extends CocolyChatDataSource {
  _UnreadSource({bool showCallingPreview = false})
    : _example = ExampleChatDataSource(
        showBookingPreview: true,
        showCallingPreview: showCallingPreview,
      ) {
    _updates = StreamController<CocolyChatSnapshot>.broadcast(
      onCancel: () => cancelCount++,
    );
  }

  final ExampleChatDataSource _example;
  late final StreamController<CocolyChatSnapshot> _updates;
  int unreadCount = 2;
  List<String> typingNames = const [];
  CocolyChatStatus chatStatus = CocolyChatStatus.open;
  bool summaryOnly = false;
  int refreshCount = 0;
  int watchCount = 0;
  int cancelCount = 0;
  List<CocolyIncomingCall>? incomingCalls;

  Future<CocolyChatSnapshot> _snapshot() async {
    final value = await _example.load('example-installation');
    return CocolyChatSnapshot(
      installation: value.installation,
      incomingCalls: incomingCalls,
      conversations: [
        for (final conversation in value.conversations)
          conversation.copyWith(
            unreadCount: unreadCount,
            typingNames: typingNames,
            chatStatus: chatStatus,
            messages: summaryOnly ? const [] : conversation.messages,
          ),
      ],
    );
  }

  @override
  Future<CocolyChatSnapshot> load(String installationId) => _snapshot();

  @override
  Future<CocolyChatSnapshot> refresh(String installationId) {
    refreshCount++;
    return _snapshot();
  }

  @override
  Stream<CocolyChatSnapshot> watch(String installationId) {
    watchCount++;
    return _updates.stream;
  }

  Future<void> emit() async => _updates.add(await _snapshot());

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) => _example.createConversation(
    installationId,
    previousConversationId: previousConversationId,
  );

  @override
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  }) => _example.sendMessage(
    installationId: installationId,
    conversationId: conversationId,
    clientMessageId: clientMessageId,
    text: text,
    attachment: attachment,
    replyToMessageId: replyToMessageId,
    initialGreetingPathname: initialGreetingPathname,
  );

  Future<void> close() => _updates.close();
}

class _IncomingCallSource extends ExampleChatDataSource {
  _IncomingCallSource() : super(showCallingPreview: true);

  @override
  Future<CocolyChatCall?> currentCall({
    required String installationId,
    required String conversationId,
  }) async => CocolyChatCall(
    callId: 'incoming-call',
    chatId: conversationId,
    state: CocolyCallState.ringing,
    direction: 'outbound',
    createdAt: DateTime(2026),
  );
}

class _PresenceSource extends ExampleChatDataSource {
  int presenceCount = 0;

  @override
  Future<void> keepAlive({
    required String installationId,
    required String conversationId,
  }) async {
    expect(installationId, 'example-installation');
    expect(conversationId, isNot('local-draft'));
    presenceCount++;
  }
}

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 664);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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
