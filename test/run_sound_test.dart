import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/screens/backup_screen.dart';
import 'package:telos/screens/debrief_screen.dart';
import 'package:telos/screens/dispatch_screen.dart';
import 'package:telos/services/backup.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/services/run_sound.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';

import 'support/archive_fixtures.dart' show MemoryBackupFiles;

/// Records what the controller asked for, so the wiring can be checked
/// without audio. [files] stands in for the recordings in the bundle.
class FakeRunSound implements RunSound {
  FakeRunSound([this.files = const {'rain', 'campfire'}]);
  final Set<String> files;
  final List<(String, DateTime)> started = [];
  int stops = 0;
  bool fail = false;

  @override
  Future<Set<String>> available() async => files;

  @override
  Future<void> start(String id, {required DateTime until}) async {
    started.add((id, until));
    if (fail) throw Exception('no audio session');
  }

  @override
  Future<void> stop() async => stops++;
}

void main() {
  late FakeRunSound sound;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    sound = FakeRunSound();
  });

  Future<GuildController> boot([RunSound? with_]) async {
    final c = GuildController(Persistence(), runSound: with_ ?? sound);
    await c.boot();
    c.g.onboarded = true;
    addTearDown(c.dispose);
    return c;
  }

  Future<void> dispatch(GuildController c, {String intent = ''}) =>
      c.startRun(
          sectorId: 'mosswood', intent: intent, squad: ['a1'], minutes: 25);

  group('run sound', () {
    test('silence by default: dispatch starts nothing', () async {
      final c = await boot();
      await dispatch(c);
      expect(sound.started, isEmpty);
    });

    test('a chosen sound plays until the squad is due home', () async {
      final c = await boot();
      await c.setRunSound('rain');
      await dispatch(c);
      expect(sound.started.single.$1, 'rain');
      expect(sound.started.single.$2, c.active!.endsAt);
    });

    test('recall, return and cancel all stop it', () async {
      final c = await boot();
      await c.setRunSound('campfire');

      await dispatch(c);
      await c.cancelRun();
      expect(sound.stops, 1);

      await dispatch(c);
      await c.finishRun(recalled: true);
      expect(sound.stops, 2);
      await c.dismissDebrief();

      await dispatch(c);
      await c.finishRun(recalled: false);
      expect(sound.stops, 3);
    });

    test('only sounds whose recordings are in the app are offered', () async {
      final c = await boot(FakeRunSound({'rain'}));
      expect(c.runSounds.map((s) => s.id), ['rain']);
      // Chosen in a build that had the file, opened in one that does not.
      await c.setRunSound('campfire');
      expect(c.runSound, isNull);
    });

    test('with no recordings at all, a saved choice plays nothing',
        () async {
      final none = FakeRunSound(const {});
      final c = await boot(none);
      await c.setRunSound('rain');
      await dispatch(c);
      expect(c.runSounds, isEmpty);
      expect(none.started, isEmpty);
    });

    test('a refused audio session never stops the run going out', () async {
      final c = await boot();
      sound.fail = true;
      await c.setRunSound('rain');
      await dispatch(c);
      expect(c.hasActiveRun, isTrue);
    });

    test('opening Telos again mid-run picks the sound back up', () async {
      final c = await boot();
      await c.setRunSound('rain');
      await dispatch(c);

      final again = FakeRunSound();
      final restarted = await boot(again);
      expect(restarted.hasActiveRun, isTrue);
      expect(again.started.single.$1, 'rain');
    });

    test('the choice survives a restart and a backup', () async {
      final c = await boot();
      await c.setRunSound('campfire');
      final again = await boot();
      expect(again.runSound, 'campfire');
      expect(Backup.decode(Backup.encode(c.g))!.runSound, 'campfire');
    });
  });

  test('the bundled recordings are the ones the app finds', () async {
    // Reads the real asset manifest: a file under assets/sounds/ that is
    // not named for a kRunSounds id, or a missing pubspec entry, fails here.
    final found = await SystemRunSound().available();
    expect(found, containsAll(['campfire', 'rain']));
    expect(found.difference({for (final s in kRunSounds) s.id}), isEmpty);
  });

  test('the licence page credits only the sounds that are in the app',
      () async {
    final entries = await runSoundLicences(FakeRunSound({'campfire'})).toList();
    expect(entries.single.packages, ['Campfire sound']);
    final text = entries.single.paragraphs.map((p) => p.text).join(' ');
    expect(text, contains('Mikhail (soundsforyou)'));
    expect(text, contains('Pixabay Content License'));
  });

  testWidgets('Settings credits each sound that is in the app', (t) async {
    t.view.physicalSize = const Size(900, 4200);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final c = await boot(FakeRunSound({'campfire'}));
    await t.pumpWidget(ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(
          theme: T.theme(),
          home: BackupScreen(files: MemoryBackupFiles())),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('run-sound-credits')), findsOneWidget);
    expect(find.text('Campfire by Mikhail (soundsforyou) from Pixabay.'),
        findsOneWidget);
    expect(find.textContaining('Eryliaa'), findsNothing);
  });

  group('where you left off', () {
    test('a recall with a note is shown until the next run', () async {
      final c = await boot();
      await dispatch(c, intent: 'Methods chapter');
      await c.finishRun(recalled: true);
      await c.recordLeftOff('Back at paragraph three, still need the figures');
      // Not while the report is still open.
      expect(c.leftOff, isNull);
      await c.dismissDebrief();
      expect(c.leftOff!.intent, 'Methods chapter');
      expect(c.leftOff!.note, 'Back at paragraph three, still need the figures');

      await dispatch(c, intent: 'Methods chapter');
      expect(c.leftOff, isNull);
      await c.finishRun(recalled: false);
      await c.dismissDebrief();
      expect(c.leftOff, isNull);
    });

    test('a recall without a note, or a full run, leaves nothing', () async {
      final c = await boot();
      await dispatch(c);
      await c.finishRun(recalled: true);
      await c.dismissDebrief();
      expect(c.leftOff, isNull);

      await dispatch(c);
      await c.finishRun(recalled: false);
      await c.recordLeftOff('should not count');
      await c.dismissDebrief();
      expect(c.leftOff, isNull);
    });

    Widget wrap(GuildController c, Widget child) =>
        ChangeNotifierProvider.value(
          value: c,
          child: MaterialApp(theme: T.theme(), home: child),
        );

    void tall(WidgetTester t) {
      t.view.physicalSize = const Size(900, 4200);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
    }

    testWidgets('the report of a recall asks where they stopped',
        (t) async {
      tall(t);
      final c = await boot();
      await dispatch(c, intent: 'Methods chapter');
      final record = await c.finishRun(recalled: true);
      await t.pumpWidget(wrap(c, DebriefScreen(record: record!)));
      await t.pumpAndSettle();
      expect(find.text('Where did you stop?'), findsOneWidget);
      await t.enterText(find.byKey(const Key('left-off-note')),
          'Still need the figures');
      await t.pump();
      expect(c.pendingDebrief!.note, 'Still need the figures');
    });

    testWidgets('dispatch shows it, and Pick it up fills the intention',
        (t) async {
      tall(t);
      final c = await boot();
      await dispatch(c, intent: 'Methods chapter');
      await c.finishRun(recalled: true);
      await c.recordLeftOff('Still need the figures');
      await c.dismissDebrief();

      await t.pumpWidget(wrap(c, const DispatchScreen()));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('left-off')), findsOneWidget);
      expect(find.text('Still need the figures'), findsOneWidget);
      await t.tap(find.byKey(const Key('pick-up')));
      await t.pumpAndSettle();
      final field =
          t.widget<TextField>(find.byKey(const Key('focus-intent')));
      expect(field.controller!.text, 'Methods chapter');
      expect(find.byKey(const Key('pick-up')), findsNothing);
    });

    testWidgets('dispatch offers the sounds that are in the app', (t) async {
      tall(t);
      final c = await boot(FakeRunSound({'rain'}));
      await t.pumpWidget(wrap(c, const DispatchScreen()));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sound-rain')), findsOneWidget);
      expect(find.byKey(const Key('sound-campfire')), findsNothing);
      await t.tap(find.byKey(const Key('sound-rain')));
      await t.pumpAndSettle();
      expect(c.runSound, 'rain');
    });
  });
}
