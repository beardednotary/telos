import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telos/data/content.dart';
import 'package:telos/main.dart';
import 'package:telos/models/models.dart';
import 'package:telos/screens/session_screen.dart';
import 'package:telos/screens/debrief_screen.dart';
import 'package:telos/screens/dispatch_screen.dart';
import 'package:telos/screens/log_screen.dart';
import 'package:telos/screens/outpost_screen.dart';
import 'package:telos/screens/roster_screen.dart';
import 'package:telos/services/persistence.dart';
import 'package:telos/services/plan_suggestion.dart';
import 'package:telos/state/guild_controller.dart';
import 'package:telos/theme/telos_theme.dart';

import 'support/archive_fixtures.dart' show archiveRecord;

Future<GuildController> bootController() async {
  SharedPreferences.setMockInitialValues({});
  final c = GuildController(Persistence());
  await c.boot();
  // Most tests are about the game, not the first-run manual.
  c.g.onboarded = true;
  return c;
}

/// Widget tests default to an 800x600 surface; these screens are tall lists,
/// and a ListView does not build children that are off-screen. Give them room.
void tallSurface(WidgetTester t) {
  t.view.physicalSize = const Size(900, 4200);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Widget wrap(GuildController c, Widget child) => ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(theme: T.theme(), home: child),
    );

void main() {
  _spireTests();
  _exhaustedSectorTests();

  testWidgets('the run fades into its report rather than cutting', (t) async {
    tallSurface(t);
    final c = await bootController();
    await t.pumpWidget(wrap(c, const Root()));
    await c.startRun(
        sectorId: 'mosswood', intent: '', squad: ['a1'], minutes: 25);
    await t.pumpAndSettle();
    expect(find.byType(SessionScreen), findsOneWidget);

    await c.finishRun(recalled: true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    // Halfway: the session is still drawn, holding its run, not blank.
    expect(find.byType(DebriefScreen), findsOneWidget);
    expect(find.byKey(const Key('session-integrity')), findsOneWidget);

    await t.pumpAndSettle();
    expect(find.byType(SessionScreen), findsNothing);
    expect(find.byType(DebriefScreen), findsOneWidget);
  });

  testWidgets('full loop: home -> dispatch -> session -> debrief', (t) async {
    tallSurface(t);
    final c = await bootController();
    // Open a second sector so the length gate is visible next to the lock gate.
    c.g.unlockedSectors.add('blackstone');
    await t.pumpWidget(wrap(c, const Root()));
    await t.pumpAndSettle();

    // Home
    expect(find.text('The Silver Lantern'), findsOneWidget);
    expect(find.byKey(const Key('camp-dispatch')), findsOneWidget);

    await t.tap(find.byKey(const Key('camp-dispatch')));
    await t.pumpAndSettle();

    // A first plan is ready to send: 25 minutes and the suggested squad,
    // with the reason on screen.
    final plan = suggestPlan(c.g, 25)!;
    final name = plan.squad.single.name;
    expect(find.text('Your focus'), findsOneWidget);
    expect(find.text('Deploy · 25 minutes'), findsOneWidget);
    expect(find.text('$name · 1/1'), findsOneWidget);
    expect(find.byKey(const Key('dispatch-notice')), findsOneWidget);

    await t.enterText(find.byType(TextField).first, 'Refactor the auth flow');
    await t.tap(find.byKey(const Key('duration-15')));
    await t.tap(find.text('Choose their destination'));
    await t.pumpAndSettle();

    // 15 minutes only reaches Mosswood. Blackstone is open but too deep for
    // this block of time; the Cinder Archive is not open at all.
    expect(find.text('Mosswood Verge'), findsWidgets);
    expect(find.text('Needs 25+ minutes'), findsOneWidget);
    expect(find.text('Locked · 320 intel · Guild 3'), findsOneWidget);

    expect(find.text('Deploy · 15 minutes'), findsOneWidget);

    await t.tap(find.byKey(const Key('deploy')));
    // startRun, then the pop, then its transition. Settling rather than a
    // fixed wait, because how many frames startRun takes depends on how many
    // services it awaits.
    await t.pumpAndSettle();

    // Session
    expect(find.text('Mosswood Verge'), findsOneWidget);
    expect(find.text(name), findsOneWidget);
    expect(find.text('Integrity 100%'), findsOneWidget);
    // Just dispatched, so the way out is still a clean cancel.
    expect(find.byKey(const Key('cancel-dispatch')), findsOneWidget);
    expect(find.text('Refactor the auth flow'), findsOneWidget);

    // Recalling resolves the run and hands back a debrief.
    final record = await c.finishRun(recalled: true);
    expect(record, isNotNull);
    expect(c.hasActiveRun, isFalse);
    await t.pump();
    await t.pumpAndSettle();

    expect(find.text('Back from Mosswood Verge.'), findsOneWidget);
    await t.tap(find.text('Expedition report'));
    await t.pumpAndSettle();
    expect(find.text('Field journal'), findsOneWidget);
    expect(find.text('Already in the stores.'), findsOneWidget);
    // A recall's reflection asks where they stopped as well as how it went.
    // It opened first; reading the report above closed it again.
    await t.tap(find.text('Where you left off'));
    await t.pumpAndSettle();
    expect(find.text('Where did you stop?'), findsOneWidget);
    expect(find.text('Did you make progress?'), findsOneWidget);

    // Honour-system answer is recorded against the log entry.
    await t.tap(find.byKey(const Key('progress-SOME')));
    await t.pumpAndSettle();
    expect(c.g.log.first.progress, 'SOME');

    await t.tap(find.byKey(const Key('return-to-camp')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('camp-dispatch')), findsOneWidget);
    expect(c.g.log.length, 1);

    c.dispose();
  });

  testWidgets('the report says when a contract is ready to claim', (t) async {
    tallSurface(t);
    final c = await bootController();
    // Two earlier expeditions: this one opens the contract board.
    c.g.log.addAll([archiveRecord(id: 'r-a'), archiveRecord(id: 'r-b')]);
    await c.startRun(
        sectorId: 'mosswood', intent: '', squad: ['a1'], minutes: 25);
    final run = c.active!;
    c.g.active = ActiveRun(
        id: run.id,
        sectorId: run.sectorId,
        intent: run.intent,
        squad: run.squad,
        startedAt: DateTime.now().subtract(const Duration(minutes: 26)),
        plannedMinutes: 25);
    // Finished outright, rather than relying on which contracts were drawn.
    c.g.contracts.first.progress = c.g.contracts.first.target;
    final rec = (await c.finishRun(recalled: false))!;
    await t.pumpWidget(wrap(c, DebriefScreen(record: rec)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('debrief-contracts')), findsOneWidget);
    expect(find.textContaining('ready to claim at camp'), findsOneWidget);
    c.dispose();
  });

  testWidgets('the report keeps quiet about contracts before camp shows them',
      (t) async {
    tallSurface(t);
    final c = await bootController();
    await c.startRun(
        sectorId: 'mosswood', intent: '', squad: ['a1'], minutes: 25);
    c.g.contracts.first.progress = c.g.contracts.first.target;
    final rec = (await c.finishRun(recalled: true))!;
    await t.pumpWidget(wrap(c, DebriefScreen(record: rec)));
    await t.pumpAndSettle();
    expect(c.campStage, 1);
    expect(find.byKey(const Key('debrief-contracts')), findsNothing);
    c.dispose();
  });

  testWidgets('a live run is restored on cold start', (t) async {
    final c = await bootController();
    await c.startRun(
      sectorId: 'mosswood',
      intent: 'still going',
      squad: ['a1'],
      minutes: 45,
    );

    // Simulate relaunching the app against the same save.
    final c2 = GuildController(Persistence());
    await c2.boot();
    c2.g.onboarded = true;
    expect(c2.hasActiveRun, isTrue);
    expect(c2.active!.intent, 'still going');

    await t.pumpWidget(wrap(c2, const Root()));
    await t.pump();
    expect(find.text('still going'), findsOneWidget);

    c.dispose();
    c2.dispose();
  });

  testWidgets('roster, outpost and log screens render', (t) async {
    tallSurface(t);
    final c = await bootController();

    await t.pumpWidget(wrap(c, const RosterScreen()));
    await t.pumpAndSettle();
    expect(find.text('Roster & equipment'), findsOneWidget);
    expect(find.text('KAEL'), findsOneWidget);
    expect(find.text('MIRA'), findsOneWidget);
    await t.tap(find.text('KAEL'));
    await t.pumpAndSettle();
    expect(find.text('Empty slot 1'), findsOneWidget);
    expect(find.text('Empty slot 2'), findsOneWidget);

    await t.pumpWidget(wrap(c, const OutpostScreen()));
    await t.pumpAndSettle();
    expect(find.text('Barracks'), findsOneWidget);
    expect(find.text('Sector access'), findsOneWidget);

    await t.pumpWidget(wrap(c, const LogScreen()));
    await t.pumpAndSettle();
    expect(find.text('Field log'), findsOneWidget);
    expect(find.text('The log is blank.'), findsOneWidget);

    c.dispose();
  });

  testWidgets('spending gates hold: cannot upgrade or recruit while broke',
      (t) async {
    tallSurface(t);
    final c = await bootController();
    await t.pumpWidget(wrap(c, const OutpostScreen()));
    await t.pumpAndSettle();

    final before = c.g.facilities.values.toList();
    await t.tap(find.byKey(const Key('review-forge')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-upgrade')));
    await t.pumpAndSettle();
    expect(c.g.facilities.values.toList(), before);
    expect(c.g.credits, 0);

    c.dispose();
  });

  testWidgets('a fresh save opens on the field manual', (t) async {
    tallSurface(t);
    SharedPreferences.setMockInitialValues({});
    final c = GuildController(Persistence());
    await c.boot();
    expect(c.g.onboarded, isFalse);

    await t.pumpWidget(wrap(c, const Root()));
    await t.pumpAndSettle();

    // The one rule, before anything else.
    expect(find.text('THE ONE RULE'), findsOneWidget);
    expect(find.byKey(const Key('camp-dispatch')), findsNothing);

    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('INTEGRITY'), findsOneWidget);

    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('BACK AT CAMP'), findsOneWidget);

    // Three short pages: the rest is taught where it comes up.
    await t.tap(find.text('Open camp'));
    await t.pumpAndSettle();

    expect(c.g.onboarded, isTrue);
    expect(find.byKey(const Key('camp-dispatch')), findsOneWidget);
    c.dispose();
  });

  testWidgets('the manual survives a restart once dismissed', (t) async {
    tallSurface(t);
    SharedPreferences.setMockInitialValues({});
    final first = GuildController(Persistence());
    await first.boot();
    await first.completeOnboarding();
    first.dispose();

    final second = GuildController(Persistence());
    await second.boot();
    expect(second.g.onboarded, isTrue, reason: 'should not ask again');
    second.dispose();
  });
}

void _spireTests() {
  testWidgets('arriving at the Spire fires once and starts the floors',
      (t) async {
    final c = await bootController();
    c.g.unlockedSectors.add('spire');
    final need = sectorById('spire').priorSurvey.length;

    var completions = 0;
    // A campaign of long runs, not one lucky session.
    for (var i = 0; i < need + 3; i++) {
      await c.startRun(
        sectorId: 'spire',
        intent: 'deep work',
        squad: c.g.roster.map((a) => a.id).toList(),
        minutes: 90,
      );
      // Backdate so the run resolves as a full 90 minutes.
      final a = c.g.active!;
      c.g.active = ActiveRun(
        id: a.id,
        sectorId: a.sectorId,
        intent: a.intent,
        squad: a.squad,
        startedAt: DateTime.now().subtract(const Duration(minutes: 90)),
        plannedMinutes: a.plannedMinutes,
        watchSeconds: a.watchSeconds,
        checkIns: a.checkIns,
      );
      final rec = await c.finishRun(recalled: false);
      if (rec!.completedSpire) completions++;
      c.g.pendingDebrief = null;
    }

    expect(completions, 1, reason: 'the arrival must happen exactly once');
    expect(c.g.spireCharterName, c.g.guildName,
        reason: 'the blank holder line takes the guild name on arrival');

    // A charter is signed once. Renaming the guild afterwards must not
    // quietly rewrite the document.
    await c.renameGuild('SOME OTHER OUTFIT');
    expect(c.g.spireCharterName, isNot('SOME OTHER OUTFIT'));
    expect(c.g.spireComplete, isTrue);
    expect(c.g.surveyRead['spire'], need);

    // The run that arrived is credited on the Charter, not as the first floor.
    final afterArrival = c.g.totalFocusMinutes - c.g.spireCompletionMinutes;
    expect(afterArrival, 3 * 90, reason: 'only the runs after it count');
    expect(c.g.spireFloors, 0, reason: '4.5 hours is not yet a floor');
    c.dispose();
  });
}

void _exhaustedSectorTests() {
  testWidgets('a sector with nothing left to recover says so', (t) async {
    tallSurface(t);
    final c = await bootController();
    final mosswood = sectorById('mosswood');

    // Records still outstanding: the line must stay off the screen.
    c.g.surveyRead['mosswood'] = mosswood.priorSurvey.length - 1;
    await t.pumpWidget(wrap(c, const DispatchScreen()));
    await t.pumpAndSettle();
    await t.tap(find.text('Their destination'));
    await t.pumpAndSettle();
    expect(find.text('All prior records recovered. Resources and gear remain.'),
        findsNothing);

    // Every trace recovered. The sector is still perfectly dispatchable - it
    // just has no story left, and saying nothing reads as a bug.
    c.g.surveyRead['mosswood'] = mosswood.priorSurvey.length;
    await t.pumpWidget(wrap(c, const DispatchScreen()));
    await t.pumpAndSettle();
    expect(find.text('All prior records recovered. Resources and gear remain.'),
        findsOneWidget);

    c.dispose();
  });
}
