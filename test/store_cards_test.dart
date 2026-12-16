@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/models/models.dart';
import 'package:telos/models/rest_break.dart';
import 'package:telos/screens/debrief_screen.dart';
import 'package:telos/screens/dispatch_screen.dart';
import 'package:telos/screens/home_screen.dart';
import 'package:telos/screens/log_screen.dart';
import 'package:telos/screens/onboarding_screen.dart';
import 'package:telos/screens/session_screen.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/services/run_sound.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';
import 'package:telos/widgets/gear_art.dart';
import 'package:telos/widgets/sector_header.dart';
import 'package:telos/widgets/wide_layout.dart';

import 'support/archive_fixtures.dart';

/// The interface cards for the 1.1 App Store screenshots
/// (docs/store/screenshots-1.1.md).
///
///   flutter test --run-skipped test/store_cards_test.dart --dart-define=STORE_DEVICE=iphone
///   flutter test --run-skipped test/store_cards_test.dart --dart-define=STORE_DEVICE=ipad
///
/// Each scene is rendered at exactly the card's width, so the app lays
/// itself out for that width rather than being scaled or cut at the sides.
/// The full-height renders land in build/store_cards/<device>/, and
/// docs/store/screenshots-1.1/cards.py cuts each card's window out of them.
const String _device =
    String.fromEnvironment('STORE_DEVICE', defaultValue: 'iphone');
const Map<String, (Size, double)> _devices = {
  // Card 1160 px wide at 3x, on the 6.9" iPhone's height.
  'iphone': (Size(1160 / 3, 956), 3.0),
  // Card 1240 px wide at 2x: the iPad's own centred column is 640 points.
  'ipad': (Size(620, 1376), 2.0),
};
final Size _logical = _devices[_device]!.$1;
final double _ratio = _devices[_device]!.$2;

/// The card's height in points: 975 px on iPhone, 936 px on iPad.
const double _cardHeight = _device == 'ipad' ? 936 / 2 : 975 / 3;

Future<void> _capture(WidgetTester t, String name) async {
  RenderObject ro = t.renderObject(find.byType(MaterialApp));
  while (ro.parent != null) {
    ro = ro.parent!;
  }
  final layer = ro.debugLayer! as OffsetLayer;
  // The root view's paint bounds are already physical pixels.
  final pixelRatio = ro is RenderView ? 1.0 : _ratio;
  await t.runAsync(() async {
    final ui.Image image =
        await layer.toImage(ro.paintBounds, pixelRatio: pixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('build/store_cards/$_device/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'JetBrainsMono': [
      'assets/fonts/JetBrainsMono-Light.ttf',
      'assets/fonts/JetBrainsMono-Regular.ttf',
      'assets/fonts/JetBrainsMono-SemiBold.ttf',
    ],
    'Syne': ['assets/fonts/Syne-Variable.ttf'],
    'IBMPlexSans': ['assets/fonts/IBMPlexSans-Variable.ttf'],
    'IBMPlexSansCondensed': ['assets/fonts/IBMPlexSansCondensed-SemiBold.ttf'],
    'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
}

/// Both recordings, as in the shipped app, without playing anything.
class _Sounds implements RunSound {
  @override
  Future<Set<String>> available() async => {'rain', 'campfire'};
  @override
  Future<void> start(String id, {required DateTime until}) async {}
  @override
  Future<void> stop() async {}
}

Widget _app(GuildController c, Widget child) => ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(
        theme: T.theme(),
        debugShowCheckedModeBanner: false,
        builder: WideLayout.builder,
        home: child,
      ),
    );

RunRecord _record({
  required String id,
  required String sectorId,
  required int minutes,
  String intent = '',
  DateTime? at,
}) {
  final start = at ?? DateTime(2026, 12, 14, 9);
  return RunRecord(
    id: id,
    sectorId: sectorId,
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
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> frame(WidgetTester t) async {
    t.view.physicalSize = _logical * _ratio;
    t.view.devicePixelRatio = _ratio;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await _loadFonts();
  }

  Future<GuildController> boot() async {
    final c = GuildController(Persistence(), runSound: _Sounds());
    await c.boot();
    c.g.onboarded = true;
    c.g.campRevealed = c.g.campStage;
    return c;
  }

  testWidgets('01 the running timer', (t) async {
    await frame(t);
    final c = await boot();
    final start = DateTime(2026, 12, 14, 9, 30);
    c.g.active = ActiveRun(
      id: 'card-session',
      sectorId: 'mosswood',
      intent: 'Draft the quarterly report',
      squad: const ['a1'],
      startedAt: start,
      plannedMinutes: 25,
    );
    // A run well under way, so the clock reads as time being spent.
    c.now = start.add(const Duration(minutes: 6, seconds: 18));
    await t.pumpWidget(_app(c, const SessionScreen()));
    await t.pump();
    await _capture(t, '01-camp-dusk');
    c.g.active = null;
    c.dispose();
  });

  testWidgets('02 the return report', (t) async {
    await frame(t);
    final c = await boot();
    c.g.unlockedSectors.add('blackstone');
    c.g.vault.add(Gear('g0', 'ore_sense'));
    c.g.level = 3;
    final rec = RunRecord.fromJson(_record(
      id: 'card-debrief',
      sectorId: 'blackstone',
      minutes: 45,
      intent: 'Refactor the billing module',
    ).toJson()
      ..['credits'] = 286
      ..['alloy'] = 104
      ..['intel'] = 12
      ..['loot'] = ['g0']);
    await t.pumpWidget(_app(c, DebriefScreen(record: rec)));
    await t.runAsync(() => precacheImage(
        AssetImage(GearArt.assetFor('ore_sense')),
        t.element(find.byType(DebriefScreen))));
    await t.pumpAndSettle();
    await _capture(t, '02-mine-gallery');
    c.dispose();
  });

  Future<void> openFocus(WidgetTester t, GuildController c,
      {required String intent, required int minutes}) async {
    await t.pumpWidget(_app(c, const DispatchScreen()));
    await t.runAsync(() => precacheImage(
          AssetImage(SectorHeader.assetFor('mosswood')),
          t.element(find.byType(DispatchScreen)),
        ));
    await t.pumpAndSettle();
    if (find.byKey(const Key('focus-intent')).evaluate().isEmpty) {
      await t.tap(find.text('Your focus'));
      await t.pumpAndSettle();
    }
    await t.enterText(find.byKey(const Key('focus-intent')), intent);
    await t.ensureVisible(find.byKey(Key('duration-$minutes')));
    await t.tap(find.byKey(Key('duration-$minutes')));
    await t.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
  }

  /// The screen at the card's own height, as a short phone would show it,
  /// with its real footer. [target] is scrolled to [alignment] of the space
  /// above the footer: 0 puts it at the top, 1 at the bottom.
  Future<void> shortScreen(WidgetTester t, Finder target,
      {double alignment = 0}) async {
    t.view.physicalSize = Size(_logical.width, _cardHeight) * _ratio;
    await t.pumpAndSettle();
    // A list builds only what is near the screen, so a short one may have
    // let the target go.
    if (target.evaluate().isEmpty) {
      await t.scrollUntilVisible(target, 40,
          scrollable: find.byType(Scrollable).first);
    }
    await t.runAsync(() => Scrollable.ensureVisible(t.element(target),
        alignment: alignment));
    await t.pumpAndSettle();
  }

  testWidgets('03 a five-minute scout', (t) async {
    await frame(t);
    final c = await boot();
    await openFocus(t, c, intent: 'Open the tax letter', minutes: 5);
    await shortScreen(t, find.byKey(const Key('duration-5')), alignment: .04);
    await _capture(t, '03-path-out');
    c.dispose();
  });

  testWidgets('04 camp grown into an outpost', (t) async {
    await frame(t);
    final c = await boot();
    c.g.credits = 2140;
    c.g.alloy = 486;
    c.g.intel = 212;
    c.g.level = 6;
    c.g.musicOffered = true;
    c.g.feedbackAsked = true;
    c.g.facilities[Facility.forge] = 3;
    c.g.facilities[Facility.archive] = 2;
    c.g.campProject = Facility.archive;
    c.g.unlockedSectors.addAll(['blackstone', 'cinder']);
    // A guild past 100 hours, the fortified outpost: about three months of
    // runs, most days, newest first as the log keeps them.
    const pattern = [
      ('mosswood', 25, 'Inbox and invoices'),
      ('blackstone', 45, 'Write the methods chapter'),
      ('cinder', 60, 'Write the methods chapter'),
      ('blackstone', 45, 'Quarterly taxes'),
    ];
    for (var i = 0; i < 160; i++) {
      final (sector, minutes, intent) = pattern[i % pattern.length];
      c.g.log.add(_record(
        id: 'card-run-$i',
        sectorId: sector,
        minutes: minutes,
        intent: intent,
        at: DateTime(2026, 12, 14, 9).subtract(Duration(days: i * 4 ~/ 7)),
      ));
    }
    c.g.campRevealed = c.g.campStage;
    c.g.outpostTierSeen = c.g.outpostTier.number;
    await t.pumpWidget(_app(c, const HomeScreen()));
    await t.runAsync(() => precacheImage(
          AssetImage(c.g.outpostTier.asset),
          t.element(find.byType(HomeScreen)),
        ));
    await t.pumpAndSettle();
    expect(c.g.outpostTier.number, 5);
    await _capture(t, '04-outpost');
    c.dispose();
  });

  testWidgets('05 the Integrity page of the manual', (t) async {
    await frame(t);
    final c = await boot();
    c.g.onboarded = false;
    await t.pumpWidget(_app(c, const OnboardingScreen()));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('manual-next')));
    await t.tap(find.byKey(const Key('manual-next')));
    await t.runAsync(() => precacheImage(
          const AssetImage('assets/art/onboarding-hourglass.webp'),
          t.element(find.byType(OnboardingScreen)),
        ));
    await t.pumpAndSettle();
    await _capture(t, '05-hourglass');
    c.dispose();
  });

  testWidgets('06 this week in the field log', (t) async {
    await frame(t);
    final c = await boot();
    // The busy week of the field-log golden: Thursday 17 December 2026.
    RunRecord on(int day, int hour, int minutes, String intent) =>
        archiveRecord(
          id: 'w$day-$hour',
          startedAt: DateTime(2026, 12, day, hour),
          minutes: minutes,
          sector: 'mosswood',
          intent: intent,
          loot: const [],
        );
    c.g.log.addAll([
      on(17, 9, 25, 'Chapter two'),
      on(16, 14, 50, 'Chapter two'),
      on(16, 9, 25, 'Inbox and invoices'),
      on(15, 10, 90, 'Quarterly taxes'),
      on(14, 8, 5, ''),
      on(14, 7, 25, 'Chapter two'),
      on(13, 20, 15, 'Inbox and invoices'),
      on(9, 9, 45, 'Last week'),
    ]);
    await t.pumpWidget(
        _app(c, LogScreen(today: DateTime(2026, 12, 17, 12))));
    await t.pumpAndSettle();
    await _capture(t, '06-night-camp');
    c.dispose();
  });

  testWidgets('07 the run sound, with rain', (t) async {
    await frame(t);
    final c = await boot();
    await c.setRunSound('rain');
    await openFocus(t, c, intent: 'Write the methods chapter', minutes: 25);
    await shortScreen(t, find.text('Sound while you work'), alignment: .04);
    await _capture(t, '07-rain');
    c.dispose();
  });

  testWidgets('08 the break at camp', (t) async {
    await frame(t);
    final c = await boot();
    c.g.credits = 640;
    c.g.alloy = 150;
    c.g.level = 3;
    // The controller drops a break by the real clock, so this one is dated
    // from it: 28 seconds into five minutes, which reads 04:32.
    final now = DateTime.now();
    final started = now.subtract(const Duration(seconds: 28));
    c.g.log.add(_record(
      id: 'card-round-1',
      sectorId: 'mosswood',
      minutes: 25,
      intent: 'Write the methods chapter',
      at: DateTime(2026, 12, 14, 9, 35),
    ));
    c.g.campRevealed = c.g.campStage;
    // Both one-off questions long since answered.
    c.g.musicOffered = true;
    c.g.feedbackAsked = true;
    c.g.restBreak = RestBreak(
      startedAt: started,
      endsAt: started.add(const Duration(minutes: 5)),
      afterRound: 1,
    );
    c.now = now;
    await t.pumpWidget(_app(c, const HomeScreen()));
    await t.runAsync(() => precacheImage(
          const AssetImage('assets/art/rest.webp'),
          t.element(find.byType(HomeScreen)),
        ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('break-panel')), findsOneWidget);
    // The squad by the fire and "Resting." just above the break.
    await shortScreen(t, find.text('Resting.'), alignment: 1);
    await _capture(t, '08-rest');
    c.g.restBreak = null;
    c.dispose();
  });
}
