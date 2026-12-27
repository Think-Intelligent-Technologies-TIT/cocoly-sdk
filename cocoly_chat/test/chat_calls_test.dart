import 'dart:io';
import 'dart:ui' as ui;

import 'package:cocoly_chat/cocoly_chat.dart';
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
      rootBundle.load('packages/cocoly_chat/assets/fonts/Figtree-SemiBold.ttf'),
    );
    await figtree.load();
    final material = FontLoader('MaterialIcons');
    final flutterRoot =
        Platform.environment['FLUTTER_ROOT'] ??
        File(
          Platform.resolvedExecutable,
        ).parent.parent.parent.parent.parent.path;
    final bytes = await File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    material.addFont(Future.value(ByteData.sublistView(bytes)));
    await material.load();
  });
  test('AI call state matches the website contract', () {
    final call = CocolyChatCall.fromJson({
      'callId': 'call-1',
      'chatId': 'chat-1',
      'state': 'ai_answering',
      'direction': 'inbound',
      'createdAt': 1000,
      'aiReadyAt': 2000,
    });
    expect(call.state, CocolyCallState.aiAnswering);
    expect(cocolyCallStatus(call, connected: true), 'Speaking with AI support');
  });

  test('hold cue follows the browser call states', () async {
    CocolyChatCall call(CocolyCallState state, {DateTime? aiReadyAt}) =>
        CocolyChatCall(
          callId: 'call-1',
          chatId: 'chat-1',
          state: state,
          direction: 'inbound',
          createdAt: DateTime(2026),
          aiReadyAt: aiReadyAt,
        );

    expect(cocolyCallNeedsHold(call(CocolyCallState.queued)), isTrue);
    expect(cocolyCallNeedsHold(call(CocolyCallState.offered)), isTrue);
    expect(cocolyCallNeedsHold(call(CocolyCallState.aiAnswering)), isTrue);
    expect(
      cocolyCallNeedsHold(
        call(CocolyCallState.aiAnswering, aiReadyAt: DateTime(2026)),
      ),
      isFalse,
    );
    expect(cocolyCallNeedsHold(call(CocolyCallState.connected)), isFalse);
    expect(cocolyCallNeedsHold(call(CocolyCallState.ended)), isFalse);
    expect(
      (await rootBundle.load(
        'packages/${CocolyCallAssets.package}/${CocolyCallAssets.hold}',
      )).lengthInBytes,
      greaterThan(0),
    );
  });

  testWidgets('incoming call shows native answer and decline controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 664);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    final source = _IncomingCallDataSource();
    final installation = (await source.load(
      'example-installation',
    )).installation;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: CocolyNativeCallPage(
            request: CocolyCallRequest(
              installationId: 'example-installation',
              conversationId: 'conversation-1',
              installation: installation,
              dataSource: source,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Incoming voice call'), findsOneWidget);
    expect(find.text('Answer call'), findsOneWidget);
    expect(find.text('Decline call'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(find.text('Incoming voice call'))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    semantics.dispose();
    if (Platform.environment['COCOLY_RENDER_PREVIEW'] == '1') {
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '/tmp/cocoly-flutter-native-call.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets(
    'incoming call uses the installation color with readable controls',
    (tester) async {
      tester.view.physicalSize = const Size(390, 664);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final boundary = GlobalKey();
      final source = _IncomingCallDataSource(primaryColor: '#68D391');
      final installation = (await source.load(
        'example-installation',
      )).installation;
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: CocolyNativeCallPage(
              request: CocolyCallRequest(
                installationId: 'example-installation',
                conversationId: 'conversation-1',
                installation: installation,
                dataSource: source,
                conversation: CocolyConversation(
                  id: 'conversation-1',
                  updatedAt: DateTime(2026),
                  participants: const [CocolyTeamMember(name: 'Morgan')],
                  participantCount: 1,
                  controllerType: CocolyChatControllerType.human,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final answer = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Answer call'),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        ),
      );
      expect(
        answer.style!.backgroundColor!.resolve({}),
        const Color(0xFF3B7B54),
      );
      expect(find.text('Morgan'), findsOneWidget);
      expect(find.text('Ava'), findsNothing);
      expect(find.byType(CocolyNameAvatar), findsOneWidget);
      if (Platform.environment['COCOLY_RENDER_PREVIEW'] == '1') {
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '/tmp/cocoly-flutter-native-call-custom-brand.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ended incoming call never starts an outgoing call', (
    tester,
  ) async {
    final source = _IncomingCallDataSource(callEnded: true);
    final installation = (await source.load(
      'example-installation',
    )).installation;
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyNativeCallPage(
          request: CocolyCallRequest(
            installationId: 'example-installation',
            conversationId: 'conversation-1',
            installation: installation,
            dataSource: source,
            incomingCallId: 'call-1',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(source.lookedUpCallId, 'call-1');
    expect(source.startedCalls, 0);
    expect(find.text('Answer call'), findsNothing);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('missing incoming call never starts an outgoing call', (
    tester,
  ) async {
    final source = _IncomingCallDataSource(callMissing: true);
    final installation = (await source.load(
      'example-installation',
    )).installation;
    await tester.pumpWidget(
      MaterialApp(
        home: CocolyNativeCallPage(
          request: CocolyCallRequest(
            installationId: 'example-installation',
            conversationId: 'conversation-1',
            installation: installation,
            dataSource: source,
            incomingCallId: 'call-1',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(source.startedCalls, 0);
    expect(find.text('Incoming call ended.'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });
}

class _IncomingCallDataSource extends CocolyChatDataSource {
  _IncomingCallDataSource({
    this.primaryColor = '#FF5F93',
    this.callEnded = false,
    this.callMissing = false,
  });

  final String primaryColor;
  final bool callEnded;
  final bool callMissing;
  String? lookedUpCallId;
  int startedCalls = 0;
  final _call = CocolyChatCall(
    callId: 'call-1',
    chatId: 'conversation-1',
    state: CocolyCallState.ringing,
    direction: 'outbound',
    createdAt: DateTime(2026),
    contactName: 'Ava',
  );

  @override
  Future<CocolyChatSnapshot> load(String installationId) async =>
      CocolyChatSnapshot(
        installation: CocolyInstallation(
          installationId: 'example-installation',
          displayName: 'Customer support',
          organizationName: 'Cocoly',
          privacyNoticeUrl: 'https://usecocoly.app/privacy',
          intro: const CocolyIntro(
            greeting: 'Hi',
            heading: 'Hello',
            description: 'Chat',
          ),
          primaryColor: primaryColor,
          logoUrl: null,
          chatLogoUrl: null,
          voiceNotesEnabled: false,
          callingAvailable: true,
          callingEnabled: true,
        ),
      );

  @override
  Future<CocolyChatCall?> currentCall({
    required String installationId,
    required String conversationId,
  }) async => _call;

  @override
  Future<CocolyChatCall> startCall({
    required String installationId,
    required String conversationId,
  }) async {
    startedCalls++;
    return _call;
  }

  @override
  Future<CocolyChatCall> getCall({
    required String installationId,
    required String conversationId,
    required String callId,
  }) async {
    lookedUpCallId = callId;
    if (callMissing) throw const CocolyChatException('Call not found.');
    return callEnded
        ? CocolyChatCall(
            callId: _call.callId,
            chatId: _call.chatId,
            state: CocolyCallState.ended,
            direction: _call.direction,
            createdAt: _call.createdAt,
            contactName: _call.contactName,
            endedAt: DateTime(2026),
          )
        : _call;
  }

  @override
  Future<CocolyConversation> createConversation(
    String installationId, {
    String? previousConversationId,
  }) => throw UnimplementedError();

  @override
  Future<CocolyMessage> sendMessage({
    required String installationId,
    required String conversationId,
    required String clientMessageId,
    required String text,
    CocolyChatAttachment? attachment,
    String? replyToMessageId,
    String? initialGreetingPathname,
  }) => throw UnimplementedError();
}
