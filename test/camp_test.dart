import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/main.dart';
import 'package:telos/models/guild_identity.dart';
import 'package:telos/models/guild_state.dart';
import 'package:telos/models/models.dart';
import 'package:telos/screens/backup_screen.dart';
import 'package:telos/screens/caravan_screen.dart';
import 'package:telos/screens/forge_screen.dart';
import 'package:telos/screens/home_screen.dart';
import 'package:telos/screens/log_screen.dart';
import 'package:telos/screens/outpost_screen.dart';
import 'package:telos/screens/roster_screen.dart';
import 'package:telos/screens/spire_screen.dart';
import 'package:telos/services/backup.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';

import 'support/archive_fixtures.dart' show archiveRecord;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<GuildController> boot() async {
    final c = GuildController(Persistence());
    await c.boot();
    c.g.onboarded = true;
    addTearDown(c.dispose);
    return c;
  }

  Future<void> mount(
    WidgetTester t,
    GuildController c, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(
        theme: T.theme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const Root(),
      ),
    ));
    await t.pumpAndSettle();
  }

  /// A guild three expeditions in, which has read every camp note.
  void seasoned(GuildController c) {
    c.g.log.addAll([
      for (var i = 0; i < 3; i++) archiveRecord(id: 'seasoned-$i'),
    ]);
    c.g.campRevealed = c.g.campStage;
  }

  Future<void> run(GuildController c) async {
    await c.startRun(
        sectorId: 'mosswood', intent: '', squad: ['a1'], minutes: 25);
    await c.finishRun(recalled: true);
    await c.dismissDebrief();
  }

  Future<void> tapVisible(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  test('old saves preserve names and gain safe identity/project defaults', () {
    final old = GuildState.fresh().toJson()
      ..remove('guildSigil')
      ..remove('campProject')
      ..['guildName'] = 'AN EXISTING GUILD';
    final migrated = GuildState.fromJson(old);
    expect(migrated.guildName, 'AN EXISTING GUILD');
    expect(migrated.guildSigil, GuildSigil.lantern);
    expect(migrated.campProject, Facility.forge);
    old['guildSigil'] = {'unknown': true};
    old['campProject'] = 'future-project';
    expect(GuildState.fromJson(old).guildSigil, GuildSigil.lantern);
    expect(GuildState.fromJson(old).campProject, Facility.forge);
  });

  test(
      'identity and project survive restart and backup without changing rewards or charter',
      () async {
    final c = await boot();
    c.g.credits = 207;
    c.g.alloy = 42;
    c.g.intel = 31;
    c.g.spireCharterName = 'The first name';
    final before = c.g.toJson();
    await c.updateGuildIdentity('  The   Long Watch  ', GuildSigil.compass);
    await c.selectCampProject(Facility.archive);
    final unchanged = c.g.toJson()
      ..['guildName'] = before['guildName']
      ..['guildSigil'] = before['guildSigil']
      ..['campProject'] = before['campProject'];
    expect(unchanged, before);
    final restarted = await boot();
    expect(restarted.g.guildName, 'The Long Watch');
    expect(restarted.g.guildSigil, GuildSigil.compass);
    expect(restarted.g.campProject, Facility.archive);
    final restored = Backup.decode(Backup.encode(restarted.g))!;
    expect(restored.toJson(), restarted.g.toJson());
    expect(restored.spireCharterName, 'The first name');
  });

  test('invalid names leave saved identity intact', () async {
    final c = await boot();
    final name = c.g.guildName;
    await expectLater(
        c.updateGuildIdentity('   ', GuildSigil.branch), throwsArgumentError);
    await expectLater(
        c.updateGuildIdentity('x' * 33, GuildSigil.anvil), throwsArgumentError);
    expect(c.g.guildName, name);
    expect(c.g.guildSigil, GuildSigil.lantern);
  });

  testWidgets('editing is a draft until Save, and blank names are explained',
      (t) async {
    final c = await boot();
    await mount(t, c);
    await tapVisible(t, find.byKey(const Key('edit-guild')));
    await t.enterText(find.byKey(const Key('guild-name')), 'The Oak Watch');
    await tapVisible(t, find.byKey(const Key('sigil-branch')));
    await tapVisible(t, find.text('Cancel'));
    expect(c.g.guildName, 'The Silver Lantern');
    expect(c.g.guildSigil, GuildSigil.lantern);

    await tapVisible(t, find.byKey(const Key('edit-guild')));
    await t.enterText(find.byKey(const Key('guild-name')), '   ');
    await tapVisible(t, find.byKey(const Key('save-guild')));
    expect(find.text('Give your guild a name.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('guild-name')), 'The Oak Watch');
    await tapVisible(t, find.byKey(const Key('sigil-branch')));
    await tapVisible(t, find.byKey(const Key('save-guild')));
    expect(find.text('The Oak Watch'), findsOneWidget);
    expect(c.g.guildSigil, GuildSigil.branch);
    final saved = await Persistence().load();
    expect(saved.guildName, 'The Oak Watch');
    expect(saved.guildSigil, GuildSigil.branch);
    expect(t.takeException(), isNull);
  });

  testWidgets(
      'one disclosure opens at a time; project selection spends nothing',
      (t) async {
    final c = await boot();
    seasoned(c);
    // Tall enough for the opened squad section, which now lists recent
    // expeditions, to leave the next section on screen.
    await mount(t, c, size: const Size(390, 1600));
    expect(find.text('Roster & equipment'), findsNothing);
    await tapVisible(t, find.text('Squad & equipment'));
    expect(find.text('Roster & equipment'), findsOneWidget);
    await tapVisible(t, find.text('Camp & orders'));
    expect(find.text('Roster & equipment'), findsNothing);
    expect(find.text('Facilities & recruiting'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('change-project')));
    await tapVisible(t, find.byKey(const Key('project-archive')));
    expect(c.g.campProject, Facility.archive);
    expect(c.g.credits, 0);
    expect(c.g.facilities[Facility.archive], 1);
    expect(find.text('Archive · Level 2'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('camp keeps every management destination reachable', (t) async {
    final c = await boot();
    seasoned(c);
    c.g.spireCompletedAt = DateTime(2026, 1, 1);
    await mount(t, c, size: const Size(900, 2600));
    Future<void> back() async {
      Navigator.of(t.element(find.byType(Scaffold).last)).pop();
      await t.pumpAndSettle();
    }

    Future<void> visit(String label, Type type) async {
      await tapVisible(t, find.text(label));
      expect(find.byType(type), findsOneWidget);
      await back();
    }

    await tapVisible(t, find.text('Squad & equipment'));
    await visit('Roster & equipment', RosterScreen);
    await visit('Forge', ForgeScreen);
    // Outside the sections, so always one tap away.
    await visit('Field log', LogScreen);
    await visit('The Spire', SpireScreen);
    await tapVisible(t, find.byKey(const Key('camp-settings')));
    expect(find.byType(BackupScreen), findsOneWidget);
    await back();
    await tapVisible(t, find.text('Camp & orders'));
    await visit('Facilities & recruiting', OutpostScreen);
    // Outside the sections: a start time is worth setting on day one.
    await visit('Caravan', CaravanScreen);
    await tapVisible(t, find.text('Contracts'));
    expect(find.text('Standing orders.'), findsOneWidget);
    await back();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('camp opens in stages, and says what arrived', (t) async {
    final c = await boot();
    await mount(t, c, size: const Size(390, 2000));

    // Before the first return: the guild, the plan, the log, the caravan.
    expect(find.byKey(const Key('camp-dispatch')), findsOneWidget);
    expect(find.text('Field log'), findsOneWidget);
    expect(find.byKey(const Key('caravan-link')), findsOneWidget);
    expect(find.byKey(const Key('review-project')), findsNothing);
    expect(find.byKey(const Key('squad-disclosure')), findsNothing);
    expect(find.byKey(const Key('stores-disclosure')), findsNothing);
    expect(find.byKey(const Key('camp-news')), findsNothing);

    // The first return brings the project and the squad, announced.
    await run(c);
    await t.pumpAndSettle();
    expect(find.text('Something to spend it on.'), findsOneWidget);
    expect(find.byKey(const Key('review-project')), findsOneWidget);
    expect(find.byKey(const Key('squad-disclosure')), findsOneWidget);
    expect(find.byKey(const Key('stores-disclosure')), findsNothing);
    expect(find.byKey(const Key('music-offer')), findsNothing,
        reason: 'one card at a time');
    await tapVisible(t, find.byKey(const Key('camp-news-close')));
    expect(find.byKey(const Key('camp-news')), findsNothing);
    expect(find.text('Roster & equipment'), findsOneWidget,
        reason: 'the section the note pointed at opens');
    expect(find.text('Forge'), findsNothing);
    await c.declineMusic();

    // Read once: a second run does not repeat it.
    await run(c);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('camp-news')), findsNothing);

    // The third brings contracts, the forge and facilities.
    await run(c);
    await t.pumpAndSettle();
    expect(find.text('Camp has grown.'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('camp-news-close')));
    expect(find.text('Contracts'), findsOneWidget);
    expect(find.text('Facilities & recruiting'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('squad-disclosure')));
    expect(find.text('Forge'), findsOneWidget);

    // Remembered across a restart.
    final again = GuildController(Persistence());
    await again.boot();
    addTearDown(again.dispose);
    expect(again.g.campRevealed, 2);
    expect(again.campNews, isNull);
    expect(t.takeException(), isNull);
  });

  test('a save from before the stages is told nothing it already has', () {
    for (final (runs, stage) in [(0, 0), (1, 1), (3, 2), (12, 2)]) {
      final g = GuildState.fresh()
        ..log.addAll([for (var i = 0; i < runs; i++) archiveRecord(id: 'o$i')]);
      final json = g.toJson()..remove('campRevealed');
      final old = GuildState.fromJson(
          jsonDecode(jsonEncode(json)) as Map<String, dynamic>);
      expect(old.campRevealed, stage, reason: '$runs runs');
      expect(old.campStage, stage);
    }
  });

  testWidgets(
      'small phone and larger text keep actions and keyboard editor usable',
      (t) async {
    final c = await boot();
    c.g.guildName = 'The Long Watch of the North Road';
    await mount(t, c, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
    final action = find.byKey(const Key('camp-dispatch'));
    expect(t.getRect(action).bottom, lessThanOrEqualTo(640));
    expect(action.hitTestable(), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('edit-guild')));
    t.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('guild-name')), 'North Road');
    // Let the focused text field finish revealing the caret before scrolling
    // the sheet to its save action.
    await t.pumpAndSettle();
    await tapVisible(t, find.byKey(const Key('save-guild')));
    expect(c.g.guildName, 'North Road');
    expect(t.takeException(), isNull);
  });
}
