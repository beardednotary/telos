import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/content.dart';
import '../models/models.dart';
import '../models/rest_break.dart';
import '../services/redeploy.dart';
import '../state/guild_controller.dart';
import '../theme/telos_theme.dart';
import '../widgets/camp_controls.dart';
import '../widgets/camp_painting.dart';
import '../widgets/contract_board.dart';
import '../widgets/expedition_widgets.dart';
import '../widgets/feedback_action.dart';
import '../widgets/guild_sigil.dart';
import '../widgets/sector_header.dart';
import 'backup_screen.dart';
import 'caravan_screen.dart';
import 'dispatch_screen.dart';
import 'forge_screen.dart';
import 'guild_identity_sheet.dart';
import 'log_screen.dart';
import 'outpost_screen.dart';
import 'roster_screen.dart';
import 'spire_screen.dart';
import '../widgets/sigil.dart';

String _facilityName(Facility f) => switch (f) {
      Facility.forge => 'Forge',
      Facility.archive => 'Archive',
      Facility.barracks => 'Barracks',
    };

String _facilityBenefit(Facility f) => switch (f) {
      Facility.forge => '+6% alloy · +2% gear-find modifier per level',
      Facility.archive => '+8% intel per level',
      Facility.barracks => '+1 roster place · +5% squad XP per level',
    };

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _open;
  bool _sending = false;

  void _toggle(String section) =>
      setState(() => _open = _open == section ? null : section);

  void _visit(Widget screen) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  Future<void> _repeat(Redeploy dispatch) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      // The same weight as Deploy on the dispatch screen.
      HapticFeedback.heavyImpact();
      await context.read<GuildController>().redeploy(dispatch);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _chooseProject() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) {
          final c = context.watch<GuildController>();
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Choose a project', style: T.display),
                  const SizedBox(height: 8),
                  Text(
                      'Every expedition can contribute. Picking a project does not spend supplies.',
                      style: T.secondary),
                  const SizedBox(height: 20),
                  for (final facility in Facility.values)
                    ListTile(
                      key: Key('project-${facility.name}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                          '${_facilityName(facility)} · Level ${c.g.facilities[facility]! + 1}',
                          style: T.title),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 12),
                        child: Text(
                          '${_facilityBenefit(facility)}\n'
                          '${facility.costAt(c.g.facilities[facility]!).$1} credits · '
                          '${facility.costAt(c.g.facilities[facility]!).$2} alloy',
                          style: T.secondary,
                        ),
                      ),
                      trailing: Icon(
                          c.g.campProject == facility
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: c.g.campProject == facility ? T.amber : T.dim),
                      onTap: () async {
                        await c.selectCampProject(facility);
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  CampButton(
                      label: 'Cancel', onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GuildController>();
    final g = c.g;
    final repeats = recentDispatches(g);
    final project = g.campProject;
    final level = g.facilities[project]!;
    final (costCredits, costAlloy) = project.costAt(level);
    final progress =
        min(g.credits / costCredits, g.alloy / costAlloy).clamp(0.0, 1.0);
    final contracts = c.claimableContracts;
    final stage = c.campStage;
    final resting = c.restBreak?.phaseAt(c.now) == BreakPhase.resting;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              key: const Key('camp-scroll'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                Row(children: [
                  Expanded(child: Text('Outpost', style: T.secondary)),
                  Text('Guild ${g.level}', style: T.label),
                  // Where people look for settings. It used to sit last in
                  // the stores list, under a heading that did not suggest it.
                  IconButton(
                    key: const Key('camp-settings'),
                    tooltip: 'Settings & backup',
                    onPressed: () => _visit(const BackupScreen()),
                    icon: const Icon(Icons.settings_outlined,
                        size: 20, color: T.dim),
                  ),
                ]),
                const SizedBox(height: 8),
                Semantics(
                  button: true,
                  label: 'Edit guild name and sigil',
                  child: InkWell(
                    key: const Key('edit-guild'),
                    onTap: () => showGuildIdentity(context, c),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        ExcludeSemantics(
                            child: GuildEmblem(sigil: g.guildSigil)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(g.guildName, style: T.display)),
                        const SizedBox(width: 8),
                        const Icon(Icons.edit_outlined, size: 18, color: T.dim),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration:
                      BoxDecoration(border: Border.all(color: T.boundary)),
                  child: Column(children: [
                    // Camp as the guild's hours have built it. During a
                    // break it is the squad resting by the fire, boots
                    // off, until the break is over.
                    if (resting)
                      Image.asset(
                        'assets/art/rest.webp',
                        key: const Key('camp-art-rest'),
                        height: SectorHeader.heightFor(context),
                        width: double.infinity,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, .1),
                        excludeFromSemantics: true,
                      )
                    else
                      CampPainting(
                        key: const Key('camp-art'),
                        tier: g.outpostTier,
                        height: SectorHeader.heightFor(context),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(children: [
                        Expanded(
                            child: Text('${g.roster.length} at camp.',
                                style: T.secondary)),
                        const SizedBox(width: 8),
                        Flexible(
                            child: Text(
                                resting
                                    ? 'Resting.'
                                    : 'Ready when you are.',
                                style: T.secondary,
                                textAlign: TextAlign.end)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                if (c.campNews case final news?)
                  _CampNews(
                    stage: news,
                    // Open the section the note points at, so the first
                    // thing under the player's thumb is what was announced.
                    onClose: () {
                      setState(() => _open = news == 1 ? 'squad' : 'stores');
                      c.closeCampNews();
                    },
                  ),
                if (c.offerMusic) const _MusicOffer(),
                if (c.offerFeedback) const _FeedbackOffer(),
                CaravanCard(onDispatch: () => _visit(const DispatchScreen())),
                if (stage >= 1) ...[
                  Material(
                    color: T.card,
                    shape: const RoundedRectangleBorder(
                        side: BorderSide(color: T.boundary)),
                    child: InkWell(
                      key: const Key('review-project'),
                      onTap: () => _visit(const OutpostScreen()),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      c.canUpgrade(project)
                                          ? 'READY TO UPGRADE'
                                          : 'YOUR NEXT PROJECT',
                                      style: T.label),
                                  const SizedBox(height: 5),
                                  Text(
                                      '${_facilityName(project)} · Level ${level + 1}',
                                      style: T.title),
                                ],
                              )),
                              TextButton(
                                key: const Key('change-project'),
                                onPressed: _chooseProject,
                                style: TextButton.styleFrom(
                                  foregroundColor: T.text,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  minimumSize: const Size(48, 48),
                                  textStyle: T.secondary,
                                ),
                                child: const Text('Change'),
                              ),
                            ]),
                            const SizedBox(height: 8),
                            Text(_facilityBenefit(project), style: T.secondary),
                            const SizedBox(height: 12),
                            Wrap(spacing: 16, runSpacing: 4, children: [
                              Text('${g.credits} / $costCredits credits',
                                  style: T.mono.copyWith(fontSize: 12)),
                              Text('${g.alloy} / $costAlloy alloy',
                                  style: T.mono.copyWith(fontSize: 12)),
                            ]),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: progress,
                              minHeight: 4,
                              backgroundColor: T.line,
                              color: T.amber,
                              semanticsLabel:
                                  'Supplies for the next ${_facilityName(project)} upgrade',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  CampDisclosure(
                    key: const Key('squad-disclosure'),
                    title: 'Squad & equipment',
                    summary:
                        '${g.roster.length} members · ${g.squadSlots} squad ${g.squadSlots == 1 ? 'slot' : 'slots'}',
                    icon: CampMark.squad,
                    expanded: _open == 'squad',
                    onToggle: () => _toggle('squad'),
                    child: Column(children: [
                      CampLink(
                        title: 'Roster & equipment',
                        detail: 'Choose gear and review each member.',
                        onTap: () => _visit(const RosterScreen()),
                      ),
                      if (stage >= 2)
                        CampLink(
                          title: 'Forge',
                          detail:
                              'Craft equipment from the places you have charted.',
                          onTap: () => _visit(const ForgeScreen()),
                        ),
                      if (repeats.isNotEmpty) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text('RECENT EXPEDITIONS', style: T.label),
                          ),
                        ),
                        for (final dispatch in repeats)
                          CampLink(
                            title:
                                '${dispatch.minutes} min · ${fieldName(sectorById(dispatch.sectorId).name)}',
                            detail:
                                '${dispatch.squad.map((id) => g.memberById(id)!.name).join(' & ')} · Send again',
                            onTap: () => _repeat(dispatch),
                          ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
                if (stage >= 2) ...[
                  CampDisclosure(
                    key: const Key('stores-disclosure'),
                    title: 'Camp & orders',
                    summary:
                        '${g.credits} credits · ${g.alloy} alloy · ${g.intel} intel'
                        '${contracts > 0 ? '\n$contracts ${contracts == 1 ? 'contract' : 'contracts'} ready to claim' : ''}',
                    icon: CampMark.crate,
                    expanded: _open == 'stores',
                    onToggle: () => _toggle('stores'),
                    child: Column(children: [
                      CampLink(
                        title: 'Facilities & recruiting',
                        detail: 'Upgrade camp, recruit members, open sectors.',
                        onTap: () => _visit(const OutpostScreen()),
                      ),
                      CampLink(
                        title: 'Contracts',
                        detail: contracts > 0
                            ? '$contracts ready to claim'
                            : '${c.contracts.length} on the board',
                        onTap: () => _visit(const _ContractsScreen()),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                              'Guild ${g.level} · ${g.xp} / ${g.xpToNext} XP',
                              style: T.secondary),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
                // The record of the work, always one tap away rather than
                // inside a section about spending. The caravan sits with it
                // from the first visit: a start time is worth setting before
                // there is anything to spend.
                Material(
                  color: T.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                    side: const BorderSide(color: T.boundary),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    CampLink(
                      key: const Key('camp-log'),
                      title: 'Field log',
                      detail:
                          '${g.totalFocusMinutes} protected minutes · ${g.daysWorked} ${g.daysWorked == 1 ? 'day' : 'days'} worked\n'
                          '${g.cleanRuns} ${g.cleanRuns == 1 ? 'expedition' : 'expeditions'} at full Integrity',
                      onTap: () => _visit(const LogScreen()),
                    ),
                    const Divider(height: 1),
                    CampLink(
                      key: const Key('caravan-link'),
                      title: 'Caravan',
                      detail: g.caravan == null
                          ? 'Set a time to start, and be rewarded for keeping it.'
                          : caravanSummary(context, g.caravan!),
                      onTap: () => _visit(const CaravanScreen()),
                    ),
                    if (g.spireComplete) ...[
                      const Divider(height: 1),
                      CampLink(
                        title: 'The Spire',
                        detail:
                            '${g.spireFloors} floors raised since your arrival',
                        onTap: () => _visit(const SpireScreen()),
                      ),
                    ],
                  ]),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: T.line))),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (c.restBreak case final rest?)
                    _BreakPanel(
                      rest: rest,
                      sending: _sending,
                      onSend: c.sendAgain == null
                          ? null
                          : () => _repeat(c.sendAgain!),
                      onPlan: () => _visit(const DispatchScreen()),
                    )
                  else ...[
                    CampButton(
                      key: const Key('camp-dispatch'),
                      label: 'Plan an expedition',
                      primary: true,
                      onPressed: () => _visit(const DispatchScreen()),
                    ),
                    if (repeats.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      CampButton(
                        key: const Key('camp-repeat'),
                        label:
                            'Repeat ${repeats.first.minutes} min · ${fieldName(sectorById(repeats.first.sectorId).name)}',
                        onPressed:
                            _sending ? null : () => _repeat(repeats.first),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A break the player took from a report: the countdown and "Send them
/// again" while it is on, then "Another?" until the round window closes.
class _BreakPanel extends StatelessWidget {
  const _BreakPanel({
    required this.rest,
    required this.sending,
    required this.onSend,
    required this.onPlan,
  });
  final RestBreak rest;
  final bool sending;
  final VoidCallback? onSend;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GuildController>();
    final prefs = c.g.breakPrefs;
    final resting = rest.phaseAt(c.now) == BreakPhase.resting;
    final left = rest.endsAt.difference(c.now);
    String two(int n) => n.toString().padLeft(2, '0');
    final clock = '${two(left.inMinutes)}:${two(left.inSeconds % 60)}';
    final next = prefs.showRound(rest.afterRound + 1);
    final again = c.sendAgain;
    return Column(
      key: const Key('break-panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text(
                resting
                    ? (prefs.longAfter(rest.afterRound)
                        ? 'LONG BREAK'
                        : 'BREAK')
                    : "BREAK'S OVER",
                style: T.label.copyWith(color: T.amber)),
          ),
          if (resting)
            Semantics(
              label:
                  '${left.inMinutes} minutes and ${left.inSeconds % 60} seconds of break left',
              child: ExcludeSemantics(
                child:
                    Text(clock, key: const Key('break-clock'), style: T.title),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        Text(
            resting
                ? 'Step away from the screen. Round $next of ${prefs.rounds} is ready whenever you are.'
                : 'Another? Round $next of ${prefs.rounds}.',
            style: T.secondary),
        const SizedBox(height: 12),
        CampButton(
          key: const Key('send-again'),
          label: again == null
              ? 'Send them again'
              : 'Send them again · ${again.minutes} min · ${fieldName(sectorById(again.sectorId).name)}',
          primary: true,
          onPressed: sending ? null : onSend,
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: CampButton(
              key: const Key('break-plan'),
              label: 'Plan another',
              onPressed: onPlan,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CampButton(
              key: const Key('end-break'),
              label: resting ? 'End break' : 'Not now',
              onPressed: c.endBreak,
            ),
          ),
        ]),
      ],
    );
  }
}

/// Camp opens in stages (see GuildState.campStage). When a stage opens,
/// this says what arrived and where it is, once.
class _CampNews extends StatelessWidget {
  const _CampNews({required this.stage, required this.onClose});
  final int stage;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final (title, lines) = switch (stage) {
      1 => (
          'Something to spend it on.',
          const [
            (
              'Your next project',
              'A camp upgrade, paid for with what squads bring home. Tap it to see what it does, or Change to pick another.'
            ),
            (
              'Squad & equipment',
              'Your members, what they carry, and recent expeditions you can send again.'
            ),
          ],
        ),
      _ => (
          'Camp has grown.',
          const [
            (
              'Contracts',
              'Standing orders under Camp & orders. Meet one on an expedition, then claim its reward here. They never expire.'
            ),
            (
              'Facilities & recruiting',
              'Also under Camp & orders: upgrade camp, take on new members and open new sectors.'
            ),
            (
              'Forge',
              'Under Squad & equipment: craft gear from the places you have charted, or melt spare pieces.'
            ),
          ],
        ),
    };
    return Padding(
      key: const Key('camp-news'),
      padding: const EdgeInsets.only(bottom: 16),
      child: ExpeditionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('NEW AT CAMP', style: T.label.copyWith(color: T.amber)),
            const SizedBox(height: 6),
            Text(title, style: T.title),
            for (final (name, detail) in lines) ...[
              const SizedBox(height: 12),
              Text(name, style: T.body),
              const SizedBox(height: 2),
              Text(detail, style: T.secondary),
            ],
            const SizedBox(height: 16),
            CampButton(
              key: const Key('camp-news-close'),
              label: 'Got it',
              primary: true,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

/// Music is off by default and its switch lives in Settings, where most
/// players would never find it. Camp asks once instead.
class _MusicOffer extends StatelessWidget {
  const _MusicOffer();

  @override
  Widget build(BuildContext context) {
    final c = context.read<GuildController>();
    return Padding(
      key: const Key('music-offer'),
      padding: const EdgeInsets.only(bottom: 16),
      child: ExpeditionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('CAMP MUSIC', style: T.label),
            const SizedBox(height: 6),
            Text('Music while you are at camp?', style: T.title),
            const SizedBox(height: 6),
            Text(
                'A quiet track at camp and on reports, and a chime when a '
                'squad comes home. Never during a run. You can change this '
                'in Settings.',
                style: T.secondary),
            const SizedBox(height: 12),
            // Primary buttons stand taller; side by side, they match.
            IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Expanded(
                    child: CampButton(
                      key: const Key('music-offer-no'),
                      label: 'No thanks',
                      onPressed: c.declineMusic,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CampButton(
                      key: const Key('music-offer-yes'),
                      label: 'Play it',
                      primary: true,
                      onPressed: () => c.setMusic(true),
                    ),
                  ),
                ])),
          ],
        ),
      ),
    );
  }
}

/// Testers arrive through a public link and cannot be written to, so the
/// one way to hear from them is to ask in the app. Once, after the third
/// full expedition; either button settles it. Settings keeps the link.
class _FeedbackOffer extends StatelessWidget {
  const _FeedbackOffer();

  @override
  Widget build(BuildContext context) {
    final c = context.read<GuildController>();
    return Padding(
      key: const Key('feedback-offer'),
      padding: const EdgeInsets.only(bottom: 16),
      child: ExpeditionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('FEEDBACK', style: T.label),
            const SizedBox(height: 6),
            Text('Three expeditions in. How is it going?', style: T.title),
            const SizedBox(height: 6),
            Text(
                'Telos is made by one person, and what players say decides '
                'what gets built next. This opens an email with three short '
                'questions. Nothing is sent unless you send it.',
                style: T.secondary),
            const SizedBox(height: 12),
            IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Expanded(
                    child: CampButton(
                      key: const Key('feedback-offer-no'),
                      label: 'No thanks',
                      onPressed: c.closeFeedbackOffer,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CampButton(
                      key: const Key('feedback-offer-yes'),
                      label: 'Write an email',
                      primary: true,
                      onPressed: () async {
                        // Draft first: closing the offer takes this card,
                        // and the context a notice would need, with it.
                        await sendFeedback(context, c.g);
                        await c.closeFeedbackOffer();
                      },
                    ),
                  ),
                ])),
          ],
        ),
      ),
    );
  }
}

class _ContractsScreen extends StatelessWidget {
  const _ContractsScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Contracts')),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: const [ContractBoardPanel()],
          ),
        ),
      );
}
