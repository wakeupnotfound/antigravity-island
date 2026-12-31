import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:antigravity_island/main.dart';
import 'package:antigravity_island/models/appearance_settings.dart';
import 'package:antigravity_island/models/island_event.dart';
import 'package:antigravity_island/services/bridge_client.dart';
import 'package:antigravity_island/theme/island_theme.dart';
import 'package:antigravity_island/widgets/dynamic_island_pill.dart';
import 'package:antigravity_island/widgets/glowing_notification_card.dart';

void main() {
  test('IslandColorScheme resolves System, Light, and Dark accurately', () {
    expect(IslandColorScheme.system.resolveIsDark(Brightness.dark), isTrue);
    expect(IslandColorScheme.system.resolveIsDark(Brightness.light), isFalse);
    expect(IslandColorScheme.light.resolveIsDark(Brightness.dark), isFalse);
    expect(IslandColorScheme.dark.resolveIsDark(Brightness.light), isTrue);
  });

  test('IslandStateSnapshot parses wire payload accurately', () {
    final snapshot = IslandStateSnapshot.fromJson({
      'totalPendingQuestions': 2,
      'deviceCount': 1,
      'activeEvent': {
        'id': 'ask:c1:t1',
        'kind': 'pending',
        'project': 'island-app',
        'title': 'Antigravity · 共 2 项待确认，点此回复',
        'headline': '岛上头像想放大到哪一档？',
        'badgeText': '共2题',
        'ctaLabel': '去回复',
        'compactLeading': '等你拍板 · 岛上头像想放…',
        'compactTrailing': '共2题',
        'questionCount': 2,
        'questions': [
          {
            'question': '岛上头像想放大到哪一档？',
            'options': ['24px', '28px'],
            'isMultiSelect': false,
          },
        ],
      },
      'pending': [],
      'history': [],
    });

    expect(snapshot.totalPendingQuestions, 2);
    expect(snapshot.activeEvent?.headline, '岛上头像想放大到哪一档？');
    expect(snapshot.activeEvent?.badgeText, '共2题');
    expect(snapshot.activeEvent?.questions.first.options, ['24px', '28px']);
  });

  testWidgets('Vitra card renders status pill, dismiss, and reply CTA in light and dark', (tester) async {
    var replied = false;
    var dismissed = false;
    final event = IslandEvent.preset('ask2');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlowingNotificationCard(
            event: event,
            tokens: IslandTokens.light,
            logoStyle: AntigravityLogoStyle.graphite,
            onReplyTap: () => replied = true,
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );

    expect(find.text('Antigravity'), findsOneWidget);
    expect(find.text('2 项待确认'), findsOneWidget);
    expect(find.text('忽略'), findsOneWidget);
    expect(find.text('去回复'), findsOneWidget);

    await tester.tap(find.text('忽略'));
    await tester.tap(find.text('去回复'));
    await tester.pump();
    expect(dismissed, isTrue);
    expect(replied, isTrue);
  });

  testWidgets('DynamicIslandPill renders pending and idle states', (tester) async {
    final event = IslandEvent.preset('ask2');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              DynamicIslandPill(event: event, expanded: false, onTap: () {}),
              DynamicIslandPill(event: null, expanded: false, onTap: () {}),
            ],
          ),
        ),
      ),
    );

    expect(find.text('共2题'), findsOneWidget);
    expect(find.text('待命中'), findsOneWidget);
  });

  testWidgets('AntigravityIslandApp switches Appearance scheme & logo style and opens sheet', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AntigravityIslandApp());
    await tester.pump(const Duration(milliseconds: 200));

    // Switch Appearance scheme to Light and logo style to Graphite
    await tester.tap(find.text('Light').first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Full color'), findsOneWidget);
    expect(find.text('Zenith'), findsOneWidget);
    expect(find.text('Graphite'), findsOneWidget);

    await tester.tap(find.text('Graphite'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('去回复'), findsOneWidget);
    await tester.tap(find.text('去回复'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('第 1 / 2 题'), findsOneWidget);
    expect(find.text('复制答复草稿'), findsOneWidget);
  });

  test('BridgeController demo mode immediately surfaces Stop preset over ask2', () {
    final controller = BridgeController();
    addTearDown(controller.dispose);

    expect(controller.activeEvent?.kind, IslandEventKind.pending);
    controller.triggerPreset('done');
    expect(controller.activeEvent?.kind, IslandEventKind.completed);
    expect(controller.activeEvent?.ctaLabel, '查看结果');

    controller.triggerPreset('error');
    expect(controller.activeEvent?.kind, IslandEventKind.error);
    expect(controller.activeEvent?.ctaLabel, '查看原因');
  });

  test('BridgeController splits pairing URL containing embedded token', () {
    final controller = BridgeController();
    addTearDown(controller.dispose);

    final (url, token) = controller.parsePairingInput(
      'ws://192.168.31.250:19527/ws?token=abc123',
      '',
    );
    expect(url, 'ws://192.168.31.250:19527/ws');
    expect(token, 'abc123');
  });
}
