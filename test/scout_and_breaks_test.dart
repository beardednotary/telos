import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/data/content.dart';
import 'package:telos/models/expedition_forecast.dart';
import 'package:telos/models/guild_state.dart';
import 'package:telos/models/models.dart';
import 'package:telos/models/rest_break.dart';
import 'package:telos/services/contracts.dart';
import 'package:telos/services/expedition_engine.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/state/guild_controller.dart';

import 'alerts_test.dart' show FakeAlerts;
import 'review_prompt_test.dart' show FakeReviewPrompt;

RunRecord scout({
  String sector = 'mosswood',
  int minutes = 5,
  bool scraps = false,
}) =>
    RunRecord(
      id: 'r',
      sectorId: sector,
      intent: '',
      squad: const ['a1'],
      startedAt: DateTime(2026, 1, 1, 9),
      endedAt: DateTime(2026, 1, 1, 9).add(Duration(minutes: minutes)),
      plannedMinutes: minutes,
      elapsedSeconds: minutes * 60,
      integrity: 1,
      recalled: false,
      scraps: scraps,
      credits: 20,
      alloy: 2,
      intel: 0,
      loot: const [],
      xpGained: const {},
      levelUps: const [],
      guildXp: 0,
      guildLevelUps: 0,
      journal: const [],
    );

Contract contract(ContractKind kind, {int target = 3, String? sectorId}) =>
    Contract(
      id: 'c',
      kind: kind,
      sectorId: sectorId,
      target: target,
      tier: 1,
      rewardCredits: 10,
      rewardAlloy: 1,
      rewardIntel: 1,
      rewardXp: 1,
    );

void main() {
  group('the five-minute scout', () {
    final mosswood = sectorById('mosswood');

    ExpeditionForecast at(GuildState g, int minutes) =>
        ExpeditionEngine.forecast(
          guild: g,
          sector: mosswood,
          members: [g.roster.first],
          minutes: minutes.toDouble(),
        );

    double findsPerMinute(GuildState g, int minutes) =>
        at(g, minutes).expectedFinds / minutes;

    test('five minutes reaches Mosswood and is a choice at dispatch', () {
      expect(mosswood.minMinutes, 5);
      expect(kDurations.first, 5);
      final f = at(GuildState.fresh(), 5);
      expect(f.scraps, isFalse);
      expect(f.alloy, greaterThan(0));
    });

    test('a scout still has a real chance of a find', () {
      final f = at(GuildState.fresh(), 5);
      expect(f.gearAttempts, 1);
      expect(f.gearRolls, closeTo(0.4, 1e-9), reason: 'a part attempt');
      expect(f.expectedFinds, greaterThan(0.03));
    });

    test('attempts grow with the run: 2 at full depth, 3 by 1.4x', () {
      expect(ExpeditionEngine.gearRollsFor(0.2), closeTo(0.4, 1e-9));
      expect(ExpeditionEngine.gearRollsFor(0.5), closeTo(1, 1e-9));
      expect(ExpeditionEngine.gearRollsFor(1), 2);
      expect(ExpeditionEngine.gearRollsFor(1.2), closeTo(2.5, 1e-9));
      expect(ExpeditionEngine.gearRollsFor(1.4), 3);
      expect(ExpeditionEngine.gearRollsFor(1.6), 3);
    });

    // Up to the third attempt, finds per minute rise with the run, so
    // splitting the time into shorter runs never finds more. Past that,
    // longer runs in one sector still find at least as much in total.
    test('longer runs find more, and splitting the time never pays', () {
      final g = GuildState.fresh();
      for (var m = 5; m < 35; m++) {
        expect(findsPerMinute(g, m),
            lessThanOrEqualTo(findsPerMinute(g, m + 1) + 1e-9),
            reason: '$m against ${m + 1} minutes');
      }
      for (var m = 5; m < 180; m++) {
        expect(at(g, m).expectedFinds,
            lessThanOrEqualTo(at(g, m + 1).expectedFinds + 1e-9),
            reason: '$m against ${m + 1} minutes, in total');
      }
      // The case that used to fail: two 10-minute runs against one of 20.
      expect(2 * at(g, 10).expectedFinds,
          lessThanOrEqualTo(at(g, 20).expectedFinds));
      expect(5 * at(g, 5).expectedFinds,
          lessThanOrEqualTo(at(g, 25).expectedFinds));
    });

    test('scouting is paid by the minute, never better than a longer run', () {
      final g = GuildState.fresh();
      for (var m = 5; m < kScoutBelowMinutes; m++) {
        for (final longer in [10, 15, 25, 45, 60]) {
          // Resources are paid by the minute; allow for rounding.
          expect(at(g, m).credits / m,
              lessThanOrEqualTo(at(g, longer).credits / longer + 0.5),
              reason: '$m min against $longer min, credits');
        }
      }
    });
  });

  group('scouts on contracts', () {
    test('count toward run contracts only fifteen minutes at a time', () {
      final g = GuildState.fresh();
      final runs = contract(ContractKind.sectorRuns, sectorId: 'mosswood');
      final clean = contract(ContractKind.cleanRuns);
      g.contracts
        ..clear()
        ..addAll([runs, clean]);

      ContractBoard.applyRun(g, scout());
      ContractBoard.applyRun(g, scout());
      expect(runs.progress, 0);
      expect(runs.scoutMinutes, 10);
      ContractBoard.applyRun(g, scout());
      expect(runs.progress, 1, reason: 'three scouts are one run');
      expect(clean.progress, 1);
      expect(runs.scoutMinutes, 0);

      // A full run still counts whole.
      ContractBoard.applyRun(g, scout(minutes: 25));
      expect(runs.progress, 2);
    });

    test('count in full where the contract measures minutes', () {
      final g = GuildState.fresh();
      final minutes = contract(ContractKind.minutes, target: 90);
      g.contracts
        ..clear()
        ..add(minutes);
      ContractBoard.applyRun(g, scout());
      expect(minutes.progress, 5);
    });

    test('banked scouting minutes survive a save', () {
      final c = contract(ContractKind.sectorRuns, sectorId: 'mosswood')
        ..scoutMinutes = 10;
      expect(Contract.fromJson(c.toJson()).scoutMinutes, 10);
      final none = contract(ContractKind.cleanRuns);
      expect(none.toJson().containsKey('scoutMinutes'), isFalse);
    });
  });

  group('on the report', () {
    late FakeAlerts alerts;
    late FakeReviewPrompt review;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      alerts = FakeAlerts();
      review = FakeReviewPrompt();
    });

    Future<GuildController> boot() async {
      final c = GuildController(Persistence(),
          alerts: alerts, reviewPrompt: review);
      await c.boot();
      c.g.onboarded = true;
      addTearDown(c.dispose);
      return c;
    }

    /// Sends a run and brings it home as if [minutes] had passed.
    Future<RunRecord> run(GuildController c, {int minutes = 25}) async {
      if (c.pendingDebrief != null) await c.dismissDebrief();
      await c.startRun(
          sectorId: 'mosswood', intent: 'Draft', squad: ['a1'], minutes: minutes);
      final live = c.g.active!;
      c.g.active = ActiveRun(
        id: live.id,
        sectorId: live.sectorId,
        intent: live.intent,
        squad: live.squad,
        startedAt: DateTime.now().subtract(Duration(minutes: minutes)),
        plannedMinutes: minutes,
        round: live.round,
      );
      return (await c.finishRun(recalled: false))!;
    }

    test('a scout offers "Keep going", which sends ten more minutes', () async {
      final c = await boot();
      final r = await run(c, minutes: 5);
      expect(c.offersKeepGoing(r), isTrue);
      expect(c.breakOffer(r), isNull, reason: 'nothing to rest from');
      await c.keepGoing();
      expect(c.active!.plannedMinutes, GuildController.keepGoingMinutes);
      expect(c.active!.sectorId, 'mosswood');
      expect(c.active!.squad, ['a1']);
      expect(c.active!.intent, 'Draft');
    });

    test('scouts count toward the rating prompt', () async {
      final c = await boot();
      await run(c, minutes: 5);
      await c.dismissDebrief();
      await run(c, minutes: 5);
      await c.dismissDebrief();
      expect(review.requests, 1);
    });

    test('"Keep going" leaves the rating prompt for the next report', () async {
      final c = await boot();
      await run(c, minutes: 5);
      await c.dismissDebrief();
      await run(c, minutes: 5);
      await c.keepGoing();
      expect(review.requests, 0);
    });

    test('a full run offers a break; sent again during it, round two',
        () async {
      final c = await boot();
      final r = await run(c);
      expect(c.offersKeepGoing(r), isFalse);
      expect(c.breakOffer(r), 5);
      await c.takeBreak();
      expect(c.pendingDebrief, isNull);
      final rest = c.restBreak!;
      expect(rest.endsAt.difference(rest.startedAt), const Duration(minutes: 5));
      expect(alerts.breakEnds.single, rest.endsAt);

      await c.sendThemAgain();
      expect(c.active!.round, 2);
      expect(c.active!.plannedMinutes, 25);
      expect(c.restBreak, isNull);
      expect(alerts.breakCancels, greaterThan(0));
    });

    test('the long break comes after the fourth round, then it starts over',
        () async {
      final c = await boot();
      for (var round = 1; round <= 4; round++) {
        final r = await run(c);
        expect(r.round, round);
        expect(c.breakOffer(r), round == 4 ? 15 : 5);
        await c.takeBreak();
      }
      final fifth = await run(c);
      expect(c.g.breakPrefs.showRound(fifth.round), 1);
    });

    test('soon after the break ends is still the next round; later is not',
        () async {
      final c = await boot();
      final now = DateTime.now();
      c.g.restBreak = RestBreak(
        startedAt: now.subtract(const Duration(minutes: 9)),
        endsAt: now.subtract(const Duration(minutes: 4)),
        afterRound: 1,
      );
      expect(c.restBreak!.phaseAt(now), BreakPhase.over);
      expect((await run(c)).round, 2);

      await c.dismissDebrief();
      c.g.restBreak = RestBreak(
        startedAt: now.subtract(const Duration(minutes: 20)),
        endsAt: now.subtract(const Duration(minutes: 15)),
        afterRound: 2,
      );
      expect(c.restBreak, isNull, reason: 'the window has closed');
      expect((await run(c)).round, 1);
    });

    test('ending a break costs nothing: the next run is round one', () async {
      final c = await boot();
      await run(c);
      await c.takeBreak();
      await c.endBreak();
      expect(c.restBreak, isNull);
      expect((await run(c)).round, 1);
    });

    test('with breaks off, no report offers one', () async {
      final c = await boot();
      await c.setBreakPrefs(c.g.breakPrefs.copyWith(on: false));
      final r = await run(c);
      expect(c.breakOffer(r), isNull);
    });
  });

  test('break settings and a break in progress survive a save', () {
    final g = GuildState.fresh()
      ..breakPrefs =
          const BreakPrefs(on: false, shortMinutes: 10, longMinutes: 30, rounds: 3)
      ..restBreak = RestBreak(
        startedAt: DateTime(2026, 1, 1, 9),
        endsAt: DateTime(2026, 1, 1, 9, 5),
        afterRound: 3,
      );
    final back = GuildState.fromJson(g.toJson());
    expect(back.breakPrefs.on, isFalse);
    expect(back.breakPrefs.shortMinutes, 10);
    expect(back.breakPrefs.longMinutes, 30);
    expect(back.breakPrefs.rounds, 3);
    expect(back.restBreak!.afterRound, 3);
    expect(back.restBreak!.endsAt, DateTime(2026, 1, 1, 9, 5));

    // An old save has neither, and gets the defaults.
    final old = GuildState.fromJson(
        g.toJson()..remove('breakPrefs')..remove('restBreak'));
    expect(old.breakPrefs.on, isTrue);
    expect(old.breakPrefs.shortMinutes, 5);
    expect(old.restBreak, isNull);
  });
}
