import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/models/guild_identity.dart';
import 'package:telos/models/guild_state.dart';
import 'package:telos/models/models.dart';
import 'package:telos/models/outpost_tier.dart';
import 'package:telos/screens/debrief_screen.dart';
import 'package:telos/screens/home_screen.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';
import 'package:telos/widgets/share_cards.dart';

RunRecord _run(String id, int minutes) => RunRecord(
      id: id,
      sectorId: 'mosswood',
      intent: '',
      squad: const ['a1'],
      startedAt: DateTime(2026, 12, 1),
      endedAt: DateTime(2026, 12, 1).add(Duration(minutes: minutes)),
      plannedMinutes: minutes,
      elapsedSeconds: minutes * 60,
      integrity: 1,
      recalled: false,
      scraps: false,
      credits: 10,
      alloy: 2,
      intel: 0,
      loot: const [],
      xpGained: const {},
      levelUps: const [],
      guildXp: 0,
      guildLevelUps: 0,
      journal: const [],
    );

String _assetOf(WidgetTester t, Finder within) {
  final image = t.widget<Image>(
      find.descendant(of: within, matching: find.byType(Image)).first);
  return (image.image as AssetImage).assetName;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('tiers', () {
    test('come from total focus time at 5, 15, 40 and 100 hours', () {
      int tier(int minutes) => outpostTierFor(minutes).number;
      expect(tier(0), 1);
      expect(tier(5 * 60 - 1), 1);
      expect(tier(5 * 60), 2);
      expect(tier(15 * 60 - 1), 2);
      expect(tier(15 * 60), 3);
      expect(tier(40 * 60), 4);
      expect(tier(100 * 60 - 1), 4);
      expect(tier(100 * 60), 5);
      expect(tier(1000 * 60), 5);
    });

    test('tier 1 is the camp painting; the rest have their own', () {
      expect(kOutpostTiers.first.asset, 'assets/art/camp.webp');
      expect([for (final t in kOutpostTiers.skip(1)) t.asset], [
        'assets/art/outpost/tier-2.webp',
        'assets/art/outpost/tier-3.webp',
        'assets/art/outpost/tier-4.webp',
        'assets/art/outpost/tier-5.webp',
      ]);
    });

    test('a guild with hours logged lands on its tier', () {
      final g = GuildState.fresh();
      g.log.add(_run('a', 41 * 60));
      expect(g.outpostTier.name, 'Guild hall');
    });

    test('every tier has its painting', () {
      for (final t in kOutpostTiers) {
        expect(File(t.asset).existsSync(), isTrue, reason: t.asset);
      }
    }, skip: 'Waiting for the paintings: docs/design/outpost-tiers/prompts.md');
  });

  group('saves', () {
    test('remember the furthest tier announced', () {
      final g = GuildState.fresh()..outpostTierSeen = 3;
      final back = GuildState.fromJson(g.toJson());
      expect(back.outpostTierSeen, 3);
    });

    test('from before tiers start at 1, so the grown camp is shown once', () {
      final j = GuildState.fresh().toJson()..remove('outpostTierSeen');
      expect(GuildState.fromJson(j).outpostTierSeen, 1);
    });
  });

  group('the report', () {
    Future<GuildController> boot() async {
      final c = GuildController(Persistence());
      await c.boot();
      c.g.onboarded = true;
      addTearDown(c.dispose);
      return c;
    }

    Future<void> mount(WidgetTester t, GuildController c, Widget screen) async {
      t.view.physicalSize = const Size(390, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ChangeNotifierProvider.value(
        value: c,
        child: MaterialApp(theme: T.theme(), home: screen),
      ));
      await t.pumpAndSettle();
    }

    testWidgets('says the camp has grown when a run crosses a tier',
        (t) async {
      final c = (await t.runAsync(() => boot()))!;
      c.g.log.add(_run('before', 4 * 60 + 40));
      final r = _run('crossing', 25);
      c.g.log.insert(0, r);
      c.g.pendingDebrief = r;
      expect(c.campGrew?.number, 2);

      await mount(t, c, DebriefScreen(record: r));
      expect(find.byKey(const Key('debrief-camp-grew')), findsOneWidget);
      expect(find.text('THE CAMP HAS GROWN'), findsOneWidget);
      expect(find.text('Established camp'), findsOneWidget);
      expect(find.text('Built with 5 hours of focus.'), findsOneWidget);
      expect(_assetOf(t, find.byKey(const Key('debrief-camp-grew'))),
          'assets/art/outpost/tier-2.webp');

      await t.runAsync(() => c.dismissDebrief());
      expect(c.campGrew, isNull);
      expect(c.g.outpostTierSeen, 2);
    });

    testWidgets('says nothing when the tier is unchanged', (t) async {
      final c = (await t.runAsync(() => boot()))!;
      final r = _run('short', 25);
      c.g.log.add(r);
      c.g.pendingDebrief = r;
      expect(c.campGrew, isNull);
      await mount(t, c, DebriefScreen(record: r));
      expect(find.byKey(const Key('debrief-camp-grew')), findsNothing);
    });
  });

  group('the painting', () {
    testWidgets('on camp is the guild\'s tier', (t) async {
      final c = GuildController(Persistence());
      await t.runAsync(() => c.boot());
      addTearDown(c.dispose);
      c.g.onboarded = true;
      c.g.campRevealed = c.g.campStage;
      c.g.musicOffered = true;
      c.g.feedbackAsked = true;
      c.g.log.add(_run('long', 16 * 60));
      c.g.outpostTierSeen = 3;
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ChangeNotifierProvider.value(
        value: c,
        child: MaterialApp(theme: T.theme(), home: const HomeScreen()),
      ));
      await t.pumpAndSettle();
      expect(_assetOf(t, find.byKey(const Key('camp-art'))),
          'assets/art/outpost/tier-3.webp');

      // Until the tier's painting is in the app, the camp painting stands
      // in for it rather than an empty box.
      if (!File('assets/art/outpost/tier-3.webp').existsSync()) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)));
        await t.pump();
        final shown = t.widgetList<Image>(find.descendant(
            of: find.byKey(const Key('camp-art')),
            matching: find.byType(Image)));
        expect(
            shown.map((i) => (i.image as AssetImage).assetName),
            contains('assets/art/camp.webp'));
      }
    });

    testWidgets('on the shared record is the tier those hours built',
        (t) async {
      await t.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: TotalsCard(
          guildName: 'The Silver Lantern',
          sigil: GuildSigil.lantern,
          focusMinutes: 42 * 60,
          daysWorked: 30,
          expeditions: 80,
          cleanRuns: 70,
          since: DateTime(2026, 9, 1),
        ),
      ));
      await t.pumpAndSettle();
      expect(_assetOf(t, find.byType(TotalsCard)),
          'assets/art/outpost/tier-4.webp');
    });
  });
}
