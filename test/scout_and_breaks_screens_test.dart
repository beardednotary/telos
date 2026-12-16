import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/models/models.dart';
import 'package:telos/models/rest_break.dart';
import 'package:telos/screens/backup_screen.dart';
import 'package:telos/screens/debrief_screen.dart';
import 'package:telos/screens/home_screen.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<GuildController> boot() async {
    final c = GuildController(Persistence());
    await c.boot();
    c.g.onboarded = true;
    addTearDown(c.dispose);
    return c;
  }

  /// Brings a run home as if [minutes] had passed, and returns its report.
  Future<RunRecord> home(GuildController c, int minutes) async {
    await c.startRun(
        sectorId: 'mosswood', intent: '', squad: ['a1'], minutes: minutes);
    final live = c.g.active!;
    c.g.active = ActiveRun(
      id: live.id,
      sectorId: live.sectorId,
      intent: live.intent,
      squad: live.squad,
      startedAt: DateTime.now().subtract(Duration(minutes: minutes)),
      plannedMinutes: minutes,
    );
    return (await c.finishRun(recalled: false))!;
  }

  Future<void> mount(WidgetTester t, GuildController c, Widget screen) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(theme: T.theme(), home: screen),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('a scout report offers ten more minutes, not a break',
      (t) async {
    final c = await t.runAsync(() => boot());
    final r = (await t.runAsync(() => home(c!, 5)))!;
    await mount(t, c!, DebriefScreen(record: r));
    expect(find.text('Keep going · 10 more minutes'), findsOneWidget);
    expect(find.byKey(const Key('take-break')), findsNothing);
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('keep-going')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    expect(c.active?.plannedMinutes, 10);
  });

  testWidgets('a full report offers a five-minute break', (t) async {
    final c = await t.runAsync(() => boot());
    final r = (await t.runAsync(() => home(c!, 25)))!;
    await mount(t, c!, DebriefScreen(record: r));
    expect(find.text('Take a 5-minute break'), findsOneWidget);
    expect(find.byKey(const Key('keep-going')), findsNothing);
  });

  testWidgets('camp shows the break, and Send them again starts round two',
      (t) async {
    final c = await t.runAsync(() => boot());
    await t.runAsync(() async {
      await home(c!, 25);
      await c.takeBreak();
    });
    await mount(t, c!, const HomeScreen());
    expect(find.byKey(const Key('break-panel')), findsOneWidget);
    expect(find.byKey(const Key('break-clock')), findsOneWidget);
    expect(find.byKey(const Key('camp-art-rest')), findsOneWidget);
    expect(find.text('Resting.'), findsOneWidget);
    expect(find.textContaining('Round 2 of 4'), findsOneWidget);
    expect(find.byKey(const Key('camp-dispatch')), findsNothing);
    expect(find.text('Send them again · 25 min · Mosswood Verge'),
        findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('send-again')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    expect(c.active?.round, 2);
  });

  testWidgets('after the break, camp asks "Another?" until turned down',
      (t) async {
    final c = await t.runAsync(() => boot());
    final now = DateTime.now();
    c!.g.restBreak = RestBreak(
      startedAt: now.subtract(const Duration(minutes: 6)),
      endsAt: now.subtract(const Duration(minutes: 1)),
      afterRound: 1,
    );
    await t.runAsync(() => c.endBreak().then((_) {}));
    expect(c.restBreak, isNull);

    c.g.restBreak = RestBreak(
      startedAt: now.subtract(const Duration(minutes: 6)),
      endsAt: now.subtract(const Duration(minutes: 1)),
      afterRound: 1,
    );
    await mount(t, c, const HomeScreen());
    expect(find.textContaining('Another?'), findsOneWidget);
    expect(find.byKey(const Key('camp-art')), findsOneWidget);
    expect(find.byKey(const Key('camp-art-rest')), findsNothing);
    expect(find.text('Not now'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('end-break')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.byKey(const Key('break-panel')), findsNothing);
    expect(find.byKey(const Key('camp-dispatch')), findsOneWidget);
  });

  testWidgets('Settings turns breaks off and sets their lengths', (t) async {
    final c = await t.runAsync(() => boot());
    await mount(t, c!, const BackupScreen());
    final card = find.byKey(const Key('settings-breaks-card'));
    await t.scrollUntilVisible(card, 200,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('break-short-10')));
    await t.pumpAndSettle();
    expect(c.g.breakPrefs.shortMinutes, 10);
    await t.tap(find.byKey(const Key('settings-breaks')));
    await t.pumpAndSettle();
    expect(c.g.breakPrefs.on, isFalse);
    expect(find.byKey(const Key('break-short-10')), findsNothing);
  });
}
