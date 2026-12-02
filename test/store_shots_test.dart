@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
// The same base class flutter_test's own golden matcher extends.
// ignore: implementation_imports, depend_on_referenced_packages
import 'package:matcher/src/expect/async_matcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/data/content.dart';
import 'package:telos/models/guild_identity.dart';
import 'package:telos/models/models.dart';
import 'package:telos/screens/debrief_screen.dart';
import 'package:telos/screens/dispatch_screen.dart';
import 'package:telos/screens/home_screen.dart';
import 'package:telos/screens/backup_screen.dart';
import 'package:telos/screens/log_screen.dart';
import 'package:telos/models/guild_state.dart';
import 'package:telos/services/backup.dart';
import 'package:telos/screens/forge_screen.dart';
import 'package:telos/screens/outpost_screen.dart';
import 'package:telos/screens/roster_screen.dart';
import 'package:telos/screens/onboarding_screen.dart';
import 'package:telos/screens/privacy_screen.dart';
import 'package:telos/screens/session_screen.dart';
import 'package:telos/screens/spire_screen.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';
import 'package:telos/widgets/camp_controls.dart';
import 'package:telos/widgets/gear_art.dart';
import 'package:telos/widgets/contract_board.dart';
import 'package:telos/widgets/share_cards.dart';
import 'package:telos/widgets/sector_header.dart';
import 'package:telos/widgets/sigil.dart';
import 'package:telos/widgets/wide_layout.dart';

import 'support/archive_fixtures.dart';

/// Renders screens to PNG so the look can be checked without a device.
///
///   flutter test --update-goldens test/golden_test.dart
///
/// then open test/goldens/*.png. Run with `--exclude-tags golden` in CI if
/// these ever start failing on a different platform's font rasterisation -
/// they are a preview tool, not a regression gate.
/// App Store screenshots at device resolution.
///
///   flutter test --run-skipped test/store_shots_test.dart --dart-define=STORE_DEVICE=iphone
///   flutter test --run-skipped test/store_shots_test.dart --dart-define=STORE_DEVICE=ipad
///
/// PNGs land in build/store_shots/<device>/. Same fixtures as golden_test.dart;
/// tagged golden, so the normal test run skips it.
const String _device =
    String.fromEnvironment('STORE_DEVICE', defaultValue: 'iphone');
const Map<String, (Size, double)> _devices = {
  // 6.9" iPhone: 440 x 956 points at 3x = 1320 x 2868.
  'iphone': (Size(440, 956), 3.0),
  // 13" iPad: 1032 x 1376 points at 2x = 2064 x 2752.
  'ipad': (Size(1032, 1376), 2.0),
  // The same iPad on its side, to check the layout (Apple takes either).
  'ipad_landscape': (Size(1376, 1032), 2.0),
};
final Size _logical = _devices[_device]!.$1;
final double _ratio = _devices[_device]!.$2;

class _StoreShot extends AsyncMatcher {
  _StoreShot(this.name);
  final String name;

  @override
  Future<String?> matchAsync(dynamic item) async {
    final Iterable<Element> elements = (item as Finder).evaluate();
    if (elements.length != 1) {
      return 'expected one widget for $name, found ${elements.length}';
    }
    // A store screenshot is the whole screen, whatever the finder points at,
    // so it includes anything around the route (the iPad column's margins).
    RenderObject ro = elements.single.renderObject!;
    while (ro.parent != null) {
      ro = ro.parent!;
    }
    final OffsetLayer layer = ro.debugLayer! as OffsetLayer;
    final Rect bounds = ro.paintBounds;
    // The root view's layer already scales by the device pixel ratio and its
    // paint bounds are physical, so it is captured at 1x.
    final double pixelRatio = ro is RenderView ? 1.0 : _ratio;
    return TestWidgetsFlutterBinding.instance.runAsync<String?>(() async {
      final ui.Image image = await layer.toImage(bounds, pixelRatio: pixelRatio);
      final ByteData? bytes =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) return 'could not encode $name';
      File('build/store_shots/$_device/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes.buffer.asUint8List());
      return null;
    });
  }

  @override
  Description describe(Description description) =>
      description.add('store screenshot $name');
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

Widget _phone(GuildController c, Widget child) => ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(
        theme: T.theme(),
        debugShowCheckedModeBanner: false,
        // As the app has it, so a tablet-sized frame previews the column.
        builder: WideLayout.builder,
        home: child,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> frame(WidgetTester t) async {
    t.view.physicalSize = _logical * _ratio;
    t.view.devicePixelRatio = _ratio;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await _loadFonts();
  }

  Future<GuildController> establishedCamp() async {
    final c = GuildController(Persistence());
    await c.boot();
    addTearDown(c.dispose);
    c.g.onboarded = true;
    c.g.credits = 1840;
    c.g.alloy = 420;
    c.g.intel = 196;
    c.g.level = 4;
    c.g.unlockedSectors.addAll(['blackstone', 'cinder']);
    c.g.vault.addAll([
      Gear('cord', 'scav_cord'),
      Gear('glass', 'mossglass'),
      Gear('optic', 'field_optic'),
      Gear('lamp', 'deep_lamp'),
    ]);
    c.g.roster.first.equipped.addAll(['cord', 'glass']);
    c.g.roster.first.level = 3;
    c.g.roster.first.xp = 112;
    return c;
  }

  Future<void> tapVisible(WidgetTester t, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await t.scrollUntilVisible(finder, 160,
          scrollable: find.byType(Scrollable).last);
    }
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  testWidgets('roster and equipment reviews', (t) async {
    await frame(t);
    final c = await establishedCamp();
    // Three expeditions in, so the vault links to the forge.
    c.g.log.addAll([for (var i = 0; i < 3; i++) archiveRecord(id: 'kept-$i')]);
    await t.pumpWidget(_phone(c, const RosterScreen()));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('roster'));
    await tapVisible(t, find.text('KAEL'));
    await expectLater(
        find.byType(MaterialApp), _StoreShot('member-kit'));
    await tapVisible(t, find.byKey(const Key('slot-a1-1')));
    await tapVisible(t, find.byKey(const Key('choose-gear-optic')));
    await expectLater(find.byType(MaterialApp),
        _StoreShot('equipment-compare'));
  });

  testWidgets('forge and recipe review', (t) async {
    await frame(t);
    final c = await establishedCamp();
    await t.pumpWidget(_phone(c, const ForgeScreen()));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('forge'));
    await tapVisible(t, find.byKey(const Key('recipe-scav_cord')));
    await expectLater(
        find.byType(MaterialApp), _StoreShot('recipe'));
  });

  testWidgets('facilities and upgrade review', (t) async {
    await frame(t);
    final c = await establishedCamp();
    await t.pumpWidget(_phone(c, const OutpostScreen()));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('facilities'));
    await tapVisible(t, find.byKey(const Key('review-forge')));
    await expectLater(
        find.byType(MaterialApp), _StoreShot('upgrade'));
  });

  testWidgets('dispatch', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    c.g.unlockedSectors.addAll(['blackstone', 'cinder']);
    c.g.level = 3;

    await t.pumpWidget(_phone(c, const DispatchScreen()));
    // Image.asset resolves asynchronously, so without this the golden
    // records the placeholder rather than the illustration.
    await t.runAsync(() => precacheImage(
          AssetImage(SectorHeader.assetFor('blackstone')),
          t.element(find.byType(DispatchScreen)),
        ));
    await t.pumpAndSettle();
    // The destination illustration sits above the disclosures now, so the
    // squad step starts below the fold. A ListView does not build what is
    // off-screen, so it has to be scrolled to rather than found.
    await t.drag(
        find.byKey(const Key('dispatch-scroll')), const Offset(0, -220));
    await t.pumpAndSettle();
    await t.tap(find.text('The squad'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('member-a1')));
    await t.tap(find.text('KAEL'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Review the plan'));
    await t.tap(find.text('Review the plan'));
    await t.pumpAndSettle();
    await t.drag(
        find.byKey(const Key('dispatch-scroll')), const Offset(0, 1000));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(DispatchScreen),
      _StoreShot('dispatch'),
    );
    c.dispose();
  });

  testWidgets('session', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    c.g.unlockedSectors.add('cinder');
    await c.startRun(
      sectorId: 'cinder',
      intent: 'Finish the expedition engine',
      squad: ['a1'],
      minutes: 60,
    );

    // Fix the clock and return time so preview comparisons are repeatable.
    c.now = DateTime(2026, 10, 11, 9, 41);
    c.g.active = ActiveRun(
      id: 'golden-session',
      sectorId: 'cinder',
      intent: 'Finish the expedition engine',
      squad: ['a1'],
      startedAt: c.now,
      plannedMinutes: 60,
    );
    await t.pumpWidget(_phone(c, const SessionScreen()));
    await t.pump();
    await expectLater(
      find.byType(SessionScreen),
      _StoreShot('session'),
    );
    await c.finishRun(recalled: true);
    c.dispose();
  });

  testWidgets('spire', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    // A few months of regular use: enough brass to see on the drawing
    // without reading as a target for someone who hasn't started.
    c.g.spireCompletedAt = DateTime(2026, 3, 1);
    c.g.spireCompletionMinutes = 0;
    c.g.spireCharterName = c.g.guildName;
    c.g.log.add(RunRecord(
      id: 'sp',
      sectorId: 'spire',
      intent: '',
      squad: const [],
      startedAt: DateTime(2026, 3, 1),
      endedAt: DateTime(2026, 3, 1),
      plannedMinutes: 0,
      elapsedSeconds: 100 * 60 * 60,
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
    ));

    await t.pumpWidget(_phone(c, const SpireScreen()));
    await t.pump();
    await expectLater(
      find.byType(SpireScreen),
      _StoreShot('spire'),
    );
    c.dispose();
  });

  testWidgets('debrief', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    c.g.unlockedSectors.add('blackstone');
    // A finished run with salvage, so the payoff screen shows its best case.
    c.g.vault.add(Gear('g0', 'ore_sense'));
    c.g.credits = 318;
    c.g.alloy = 121;
    c.g.intel = 14;
    c.g.level = 3;
    c.g.roster.first.level = 2;
    final rec = RunRecord(
      id: 'golden',
      sectorId: 'blackstone',
      intent: 'Refactor the expedition engine',
      squad: ['a1'],
      startedAt: DateTime(2026, 9, 20, 14),
      endedAt: DateTime(2026, 9, 20, 14, 52),
      plannedMinutes: 60,
      elapsedSeconds: 52 * 60,
      integrity: 1.0,
      recalled: false,
      scraps: false,
      credits: 318,
      alloy: 121,
      intel: 14,
      loot: ['g0'],
      xpGained: {'a1': 214},
      levelUps: ['a1'],
      guildXp: 130,
      guildLevelUps: 1,
      journal: const [
        'Descending the old shaft. Air is stale but breathable.',
        'Ore seam is richer than the survey suggested.',
        'Clean run. No interruptions, no losses.',
      ],
      priorSurvey:
          'Their survey of the seam is here. It reads a third of what we '
          'are pulling out.',
    );

    await t.pumpWidget(_phone(c, DebriefScreen(record: rec)));
    // Asset decoding runs outside the fake clock. Wait for the actual plate
    // so this preview cannot silently capture the loading engraving.
    await t.runAsync(() => precacheImage(
        AssetImage(GearArt.assetFor('ore_sense')),
        t.element(find.byType(DebriefScreen))));
    await t.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(GearArt), matching: find.byType(RawImage)),
        findsOneWidget);
    await expectLater(
      find.byType(DebriefScreen),
      _StoreShot('debrief'),
    );
    final plain = RunRecord.fromJson(rec.toJson()
      ..['loot'] = []
      ..['priorSurvey'] = null
      ..['guildLevelUps'] = 0
      ..['levelUps'] = []);
    await t.pumpWidget(
        _phone(c, DebriefScreen(key: const Key('no-gear'), record: plain)));
    await t.pumpAndSettle();
    await expectLater(find.byType(DebriefScreen),
        _StoreShot('debrief-no-gear'));

    final short = RunRecord.fromJson(plain.toJson()
      ..['recalled'] = true
      ..['scraps'] = true
      ..['elapsedSeconds'] = 45
      ..['credits'] = 1
      ..['alloy'] = 0
      ..['intel'] = 0);
    t.view.physicalSize = const Size(320, 640) * _ratio;
    await t.pumpWidget(
        _phone(c, DebriefScreen(key: const Key('short'), record: short)));
    await t.pumpAndSettle();
    await expectLater(find.byType(DebriefScreen),
        _StoreShot('debrief-recalled-small'));
    c.dispose();
  });

  // The share cards at the size they are shared: 1080x1920 for a Story,
  // 1080x1350 for a feed post, once captured at 3x.
  testWidgets('share cards', (t) async {
    await frame(t);
    final rec = RunRecord(
      id: 'card',
      sectorId: 'blackstone',
      intent: 'Never on the card',
      squad: const ['a1'],
      startedAt: DateTime(2026, 9, 20, 14),
      endedAt: DateTime(2026, 9, 20, 14, 52),
      plannedMinutes: 60,
      elapsedSeconds: 52 * 60,
      integrity: 1.0,
      recalled: false,
      scraps: false,
      credits: 318,
      alloy: 121,
      intel: 14,
      loot: const [],
      xpGained: const {},
      levelUps: const [],
      guildXp: 130,
      guildLevelUps: 0,
      journal: const [],
    );
    Future<void> render(Widget card, Size size, String name) async {
      t.view.physicalSize = size * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(MaterialApp(
          theme: T.theme(),
          debugShowCheckedModeBanner: false,
          home: Center(child: card)));
      await t.runAsync(() async {
        for (final a in [
          SectorHeader.assetFor('blackstone'),
          GearArt.assetFor('deep_lamp'),
          'assets/art/camp.webp',
        ]) {
          await precacheImage(AssetImage(a), t.element(find.byWidget(card)));
        }
      });
      await t.pumpAndSettle();
      await expectLater(
          find.byWidget(card), _StoreShot(name));
    }

    for (final story in [true, false]) {
      final card = ExpeditionCard(
          record: rec,
          sector: sectorById('blackstone'),
          guildName: 'The Silver Lantern',
          find: gearById('deep_lamp'),
          story: story);
      await render(card, card.size, story ? 'card-story' : 'card-post');
      final totals = TotalsCard(
          guildName: 'The Silver Lantern',
          sigil: GuildSigil.lantern,
          focusMinutes: 760,
          daysWorked: 18,
          expeditions: 31,
          cleanRuns: 27,
          since: DateTime(2026, 9, 19),
          story: story);
      await render(
          totals, totals.size, story ? 'card-record-story' : 'card-record-post');
    }
  });

  // Every mark at the sizes it actually has to survive.
  testWidgets('marks', (t) async {
    await frame(t);
    Widget row(String label, List<Widget> marks) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(label, style: T.micro),
              ),
              for (final m in marks)
                Padding(padding: const EdgeInsets.only(right: 16), child: m),
            ],
          ),
        );

    await t.pumpWidget(MaterialApp(
      theme: T.theme(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ListView(
              children: [
                Text('SECTOR SIGILS', style: T.micro.copyWith(color: T.steel)),
                for (final sec in kSectors)
                  row(sec.name.replaceAll('THE ', ''), [
                    Sigil(sectorId: sec.id, color: Color(sec.accent), size: 40),
                    Sigil(sectorId: sec.id, color: Color(sec.accent), size: 24),
                    Sigil(sectorId: sec.id, color: Color(sec.accent), size: 16),
                  ]),
                const SizedBox(height: 18),
                Text('CLASS EMBLEMS', style: T.micro.copyWith(color: T.steel)),
                for (final cls in kClasses.values)
                  row(cls.name, [
                    ClassEmblem(classId: cls.id, color: T.steel, size: 34),
                    ClassEmblem(classId: cls.id, color: T.good, size: 24),
                    ClassEmblem(classId: cls.id, color: T.dim, size: 16),
                  ]),
              ],
            ),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      _StoreShot('marks'),
    );
  });

  testWidgets('field log and historical report', (t) async {
    await frame(t);
    final c = await establishedCamp();
    c.g.log.addAll([
      archiveRecord(),
      archiveRecord(
          id: 'record-2',
          startedAt: DateTime(2026, 10, 11, 8),
          sector: 'mosswood',
          intent: 'Inbox and invoices',
          loot: const []),
      archiveRecord(
          id: 'record-3',
          startedAt: DateTime(2026, 10, 11, 7),
          recalled: true,
          intent: 'Interrupted by a call',
          loot: const []),
    ]);
    c.g.vault.add(Gear('retained', 'deep_lamp'));
    await t.pumpWidget(_phone(c, const LogScreen()));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('field-log'));
    await tapVisible(t, find.byKey(const Key('log-record-1')));
    await expectLater(find.byType(MaterialApp),
        _StoreShot('expedition-record'));
    await t.pageBack();
    await t.pumpAndSettle();
    c.g.log.clear();
    await t.pumpWidget(_phone(c, const LogScreen(key: Key('empty'))));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        _StoreShot('field-log-empty'));
  });

  testWidgets('standing orders and claim review', (t) async {
    await frame(t);
    final c = await establishedCamp();
    c.g.contracts
      ..clear()
      ..addAll(standingOrders());
    await t.pumpWidget(_phone(
        c,
        Scaffold(
          appBar: AppBar(title: const Text('Contracts')),
          body: ListView(
              padding: const EdgeInsets.all(16),
              children: const [ContractBoardPanel()]),
        )));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('contracts'));
    await tapVisible(t, find.text('Finish 3 runs at full Integrity'));
    await expectLater(find.byType(MaterialApp),
        _StoreShot('contract-reward'));
  });

  testWidgets('share preview', (t) async {
    await frame(t);
    final c = await establishedCamp();
    final rec = archiveRecord(loot: const []);
    await t.pumpWidget(_phone(
        c,
        Scaffold(
            body: Builder(
                builder: (context) => Center(
                    child: CampButton(
                        label: 'Preview',
                        onPressed: () =>
                            shareExpedition(context, rec, c.g)))))));
    await tapVisible(t, find.text('Preview'));
    await expectLater(find.byType(MaterialApp),
        _StoreShot('share-preview'));
  });

  testWidgets('settings and backup review', (t) async {
    await frame(t);
    final c = await establishedCamp();
    final saved = GuildState.fresh()
      ..guildName = 'The Ash Company'
      ..level = 5
      ..onboarded = true;
    saved.log.add(archiveRecord(loot: const []));
    final files = MemoryBackupFiles();
    files.contents['/memory/telos-backup-2026-10-11-0900.json'] =
        Backup.encode(saved);
    await t.pumpWidget(_phone(c, BackupScreen(files: files)));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('settings'));
    await tapVisible(t, find.text('Save & restore'));
    await t.ensureVisible(find.byKey(const Key('export-backup')));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('backup-list'));
    await tapVisible(
        t, find.byKey(const Key('backup-telos-backup-2026-10-11-0900.json')));
    await expectLater(find.byType(MaterialApp),
        _StoreShot('backup-restore'));
  });

  testWidgets('privacy policy', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    await t.pumpWidget(_phone(c, const PrivacyScreen()));
    await t.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), _StoreShot('privacy'));
  });

  testWidgets('manual', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    await t.pumpWidget(_phone(c, const OnboardingScreen()));
    await t.runAsync(() => precacheImage(
          const AssetImage('assets/art/camp.webp'),
          t.element(find.byType(OnboardingScreen)),
        ));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(OnboardingScreen),
      _StoreShot('manual'),
    );
    for (final name in ['manual-integrity', 'manual-return']) {
      await tapVisible(t, find.byKey(const Key('manual-next')));
      if (name == 'manual-integrity') {
        await t.runAsync(() => precacheImage(
              const AssetImage('assets/art/onboarding-hourglass.webp'),
              t.element(find.byType(OnboardingScreen)),
            ));
        await t.pumpAndSettle();
      }
      await expectLater(
          find.byType(MaterialApp), _StoreShot(name));
    }
    c.dispose();
  });

  testWidgets('home', (t) async {
    await frame(t);
    final c = GuildController(Persistence());
    await c.boot();
    c.g.onboarded = true;
    c.g.credits = 1840;
    c.g.alloy = 420;
    c.g.intel = 96;
    c.g.level = 4;
    c.g.xp = 130;
    // One contract already finished, so the claim state is visible too.
    c.g.contracts.first.progress = c.g.contracts.first.target;
    // A guild this far along has sent runs, so SEND AGAIN has rows.
    c.g.unlockedSectors.add('blackstone');
    for (final (sector, minutes, squad, intent) in [
      ('blackstone', 45, ['a1', 'a2'], 'Write the methods chapter'),
      ('mosswood', 25, ['a2'], 'Inbox and invoices'),
      ('blackstone', 90, ['a1'], ''),
    ]) {
      c.g.log.add(RunRecord(
        id: 'h$minutes',
        sectorId: sector,
        intent: intent,
        squad: squad,
        startedAt: DateTime(2026, 9, 1),
        endedAt: DateTime(2026, 9, 1).add(Duration(minutes: minutes)),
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
      ));
    }

    // Long since told about everything at camp.
    c.g.campRevealed = c.g.campStage;
    await t.pumpWidget(_phone(c, const HomeScreen()));
    await t.runAsync(() => precacheImage(
          const AssetImage('assets/art/camp.webp'),
          t.element(find.byType(HomeScreen)),
        ));
    await t.pumpAndSettle();
    // Asked once, after the first expedition.
    await expectLater(
      find.byType(HomeScreen),
      _StoreShot('home-music-offer'),
    );
    // Music answered, the feedback question comes next: once, after the
    // third full expedition.
    c.g.musicOffered = true;
    c.notifyListeners();
    await t.pumpAndSettle();
    await expectLater(
      find.byType(HomeScreen),
      _StoreShot('home-feedback-offer'),
    );
    // A guild this far along has long since answered both.
    c.g.feedbackAsked = true;
    c.notifyListeners();
    await t.pumpAndSettle();
    await expectLater(
      find.byType(HomeScreen),
      _StoreShot('home'),
    );
    await t.tap(find.byKey(const Key('edit-guild')));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(Navigator),
      _StoreShot('guild-identity'),
    );
    Navigator.of(t.element(find.byKey(const Key('save-guild')))).pop();
    await t.pumpAndSettle();
    // An attainable project on a narrow phone. Larger text and the keyboard
    // are exercised separately by the camp interaction tests.
    c.g.credits = 96;
    c.g.alloy = 18;
    c.g.contracts.first.progress = 0;
    t.view.physicalSize = const Size(320, 640) * _ratio;
    await t.pumpWidget(_phone(c, const HomeScreen()));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(HomeScreen),
      _StoreShot('home-small'),
    );
    c.dispose();
  });
}
