import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/models/models.dart';
import 'package:telos/screens/log_screen.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/services/week_tally.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';

var _n = 0;

RunRecord run(DateTime start, {int minutes = 25, String intent = ''}) =>
    RunRecord(
      id: 'r${_n++}',
      sectorId: 'mosswood',
      intent: intent,
      squad: const ['a1'],
      startedAt: start,
      endedAt: start.add(Duration(minutes: minutes)),
      plannedMinutes: minutes,
      elapsedSeconds: minutes * 60,
      integrity: 1,
      recalled: false,
      scraps: false,
      credits: 0,
      alloy: 0,
      intel: 0,
      loot: const [],
      xpGained: const {},
      levelUps: const [],
      guildXp: 0,
      guildLevelUps: 0,
      journal: const [],
    );

void main() {
  group('weekStartFor', () {
    // Wednesday 16 December 2026.
    final wed = DateTime(2026, 12, 16, 15, 30);

    test('a Monday week starts on the Monday before', () {
      expect(weekStartFor(wed, 1), DateTime(2026, 12, 14));
    });

    test('a Sunday week starts on the Sunday before', () {
      expect(weekStartFor(wed, 0), DateTime(2026, 12, 13));
    });

    test('the first day is its own week start', () {
      expect(weekStartFor(DateTime(2026, 12, 14, 0, 1), 1),
          DateTime(2026, 12, 14));
      expect(weekStartFor(DateTime(2026, 12, 13, 23, 59), 0),
          DateTime(2026, 12, 13));
    });

    test('a week can start in the month before', () {
      expect(weekStartFor(DateTime(2026, 12, 2), 1), DateTime(2026, 11, 30));
    });
  });

  group('WeekTally', () {
    final monday = DateTime(2026, 12, 14);

    test('splits a week by day, and leaves other weeks out', () {
      final week = WeekTally.of([
        run(DateTime(2026, 12, 14, 9)),
        run(DateTime(2026, 12, 14, 14), minutes: 50),
        run(DateTime(2026, 12, 16, 10), minutes: 10),
        run(DateTime(2026, 12, 13, 23, 50)), // the Sunday before
        run(DateTime(2026, 12, 21, 0, 5)), // the Monday after
      ], monday);
      expect(week.daySeconds, [75 * 60, 0, 10 * 60, 0, 0, 0, 0]);
      expect(week.seconds, 85 * 60);
      expect(week.runs, 3);
    });

    test('a run late at night belongs to the day it started', () {
      final week =
          WeekTally.of([run(DateTime(2026, 12, 15, 23, 40), minutes: 45)], monday);
      expect(week.daySeconds[1], 45 * 60);
    });

    test('groups by task, most time first, unnamed runs last', () {
      final week = WeekTally.of([
        run(DateTime(2026, 12, 14, 9), intent: 'Essay'),
        run(DateTime(2026, 12, 15, 9), intent: '  essay '),
        run(DateTime(2026, 12, 15, 11), minutes: 90, intent: 'Taxes'),
        run(DateTime(2026, 12, 16, 9), minutes: 120),
      ], monday);
      expect(week.tasks.map((t) => t.intent), ['Taxes', 'Essay', '']);
      expect(week.tasks[1].seconds, 50 * 60);
      expect(week.tasks[1].runs, 2);
      expect(week.tasks.last.seconds, 120 * 60,
          reason: 'unnamed is last even with the most time');
    });

    test('an empty week has nothing in it', () {
      final week = WeekTally.of(const [], monday);
      expect(week.runs, 0);
      expect(week.tasks, isEmpty);
      expect(week.end, DateTime(2026, 12, 21));
    });
  });

  group('field log', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<GuildController> boot(List<RunRecord> log) async {
      final c = GuildController(Persistence());
      await c.boot();
      c.g.onboarded = true;
      c.g.log
        ..clear()
        ..addAll(log);
      addTearDown(c.dispose);
      return c;
    }

    Future<void> mount(WidgetTester t, GuildController c) async {
      t.view.physicalSize = const Size(390, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ChangeNotifierProvider.value(
        value: c,
        child: MaterialApp(theme: T.theme(), home: const LogScreen()),
      ));
      await t.pumpAndSettle();
    }

    testWidgets('shows this week by day and by task', (t) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 0, 1);
      final c = await t.runAsync(() => boot([
            run(today, minutes: 50, intent: 'Chapter two'),
            run(today, minutes: 25),
          ]));
      await mount(t, c!);
      expect(find.byKey(const Key('this-week')), findsOneWidget);
      expect(find.text('THIS WEEK'), findsOneWidget);
      expect(find.byKey(const Key('week-total')), findsOneWidget);
      expect(find.text('1h 15m'), findsWidgets);
      expect(find.text('2 sessions'), findsOneWidget);
      expect(find.text('Chapter two'), findsWidgets);
      expect(find.text('No intention set'), findsOneWidget);
      // Nothing older to page back to.
      final back =
          t.widget<IconButton>(find.byKey(const Key('week-back')));
      expect(back.onPressed, isNull);
    });

    testWidgets('pages back to last week, and says plainly when it was quiet',
        (t) async {
      final now = DateTime.now();
      final c = await t.runAsync(() => boot([
            run(now.subtract(const Duration(days: 15))),
          ]));
      await mount(t, c!);
      expect(find.text('No sessions yet this week.'), findsOneWidget);
      await t.tap(find.byKey(const Key('week-back')));
      await t.pumpAndSettle();
      expect(find.text('LAST WEEK'), findsOneWidget);
      expect(find.text('No sessions that week.'), findsOneWidget);
      await t.tap(find.byKey(const Key('week-forward')));
      await t.pumpAndSettle();
      expect(find.text('THIS WEEK'), findsOneWidget);
    });
  });
}
