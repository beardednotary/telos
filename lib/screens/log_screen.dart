import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content.dart';
import '../models/guild_state.dart';
import '../models/models.dart';
import '../services/week_tally.dart';
import '../state/guild_controller.dart';
import '../theme/telos_theme.dart';
import '../widgets/camp_controls.dart';
import '../widgets/expedition_widgets.dart';
import '../widgets/management_widgets.dart';
import '../widgets/sector_scene.dart';
import '../widgets/share_cards.dart';
import '../widgets/sigil.dart';

String _duration(int seconds) => seconds < 60
    ? '$seconds sec'
    : seconds % 60 == 0
        ? '${seconds ~/ 60} min'
        : '${seconds ~/ 60} min ${seconds % 60} sec';

String _stamp(BuildContext context, DateTime when) {
  final local = when.toLocal();
  final labels = MaterialLocalizations.of(context);
  return '${labels.formatShortDate(local)} · '
      '${labels.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

/// History is a read-only record. Opening it never resolves or banks a run.
class LogScreen extends StatelessWidget {
  const LogScreen({super.key, this.today});

  /// Fixes "this week" for previews and tests; the real clock otherwise.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final g = context.watch<GuildController>().g;
    final log = g.log;
    final minutes = g.totalFocusMinutes;
    final runs = g.expeditions;
    final average = (g.averageIntegrity * 100).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Field log')),
      body: SafeArea(
        top: false,
        child: ListView.separated(
          key: const Key('field-log-list'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          itemCount: log.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Opens like every other screen, with a line, rather
                      // than straight onto a label and a number.
                      const Text('Every session, kept.', style: T.display),
                      const SizedBox(height: 20),
                      ExpeditionPanel(
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('FOCUS TIME', style: T.label),
                          const SizedBox(height: 10),
                          Text('${minutes ~/ 60}h ${minutes % 60}m',
                              style: T.numeric),
                          const SizedBox(height: 16),
                          // The same three figures as the shared record.
                          Row(children: [
                            _Total('${g.daysWorked}',
                                g.daysWorked == 1 ? 'Day worked' : 'Days worked'),
                            _Total('$runs',
                                runs == 1 ? 'Expedition' : 'Expeditions'),
                            _Total('${g.cleanRuns}',
                                g.cleanRuns == 1 ? 'Clean run' : 'Clean runs'),
                          ]),
                          if (log.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Text(
                                'Average ${minutes ~/ runs} min · $average% Integrity',
                                style: T.secondary),
                            const SizedBox(height: 16),
                            CampButton(
                              key: const Key('share-record'),
                              label: 'Share your record',
                              onPressed: () => shareRecord(context, g),
                            ),
                          ],
                        ],
                      )),
                      if (log.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _ThisWeek(log: log, today: today),
                        const SizedBox(height: 20),
                        Text(
                            log.length >= GuildState.kLogLimit
                                ? 'Your latest ${GuildState.kLogLimit} expeditions.'
                                : 'Most recent first. Tap an entry for its report.',
                            style: T.secondary),
                      ] else ...[
                        const SizedBox(height: 12),
                        ExpeditionPanel(
                            child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('The log is blank.', style: T.title),
                            const SizedBox(height: 8),
                            Text(
                                'The first company kept theirs for eleven years. '
                                'Yours starts with your first expedition: every '
                                'session, report and reflection is kept here.',
                                style: T.secondary),
                          ],
                        )),
                      ],
                    ]),
              );
            }
            return _LogEntry(record: log[index - 1]);
          },
        ),
      ),
    );
  }
}

/// "1h 20m", or "45 min" under an hour.
String _span(int seconds) {
  final m = seconds ~/ 60;
  if (m < 60) return '$m min';
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The week at a glance: time on each day, and what it went to. Totals
/// only - no goal for the week and no verdict on it.
class _ThisWeek extends StatefulWidget {
  const _ThisWeek({required this.log, this.today});
  final List<RunRecord> log;
  final DateTime? today;

  @override
  State<_ThisWeek> createState() => _ThisWeekState();
}

class _ThisWeekState extends State<_ThisWeek> {
  /// 0 is this week, -1 last week, and so on.
  int _back = 0;

  @override
  Widget build(BuildContext context) {
    final labels = MaterialLocalizations.of(context);
    final now = widget.today ?? DateTime.now();
    final thisWeek = weekStartFor(now, labels.firstDayOfWeekIndex);
    final start =
        DateTime(thisWeek.year, thisWeek.month, thisWeek.day + 7 * _back);
    final week = WeekTally.of(widget.log, start);
    // The log is newest first; nothing to page back to before its last run.
    final oldest = widget.log.last.startedAt.toLocal();
    final canGoBack = oldest.isBefore(start);
    final today = DateTime(now.year, now.month, now.day);
    final most = week.daySeconds.fold(0, (a, b) => a > b ? a : b);
    final title = switch (_back) {
      0 => 'THIS WEEK',
      -1 => 'LAST WEEK',
      _ => 'WEEK OF ${labels.formatShortMonthDay(start).toUpperCase()}',
    };

    return ExpeditionPanel(
      key: const Key('this-week'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    key: const Key('week-title'), style: T.label)),
            IconButton(
              key: const Key('week-back'),
              tooltip: 'Earlier week',
              visualDensity: VisualDensity.compact,
              onPressed: canGoBack ? () => setState(() => _back--) : null,
              icon: const Icon(Icons.chevron_left, size: 20),
            ),
            IconButton(
              key: const Key('week-forward'),
              tooltip: 'Later week',
              visualDensity: VisualDensity.compact,
              onPressed: _back < 0 ? () => setState(() => _back++) : null,
              icon: const Icon(Icons.chevron_right, size: 20),
            ),
          ]),
          const SizedBox(height: 4),
          if (week.runs == 0)
            Text(
                _back == 0
                    ? 'No sessions yet this week.'
                    : 'No sessions that week.',
                key: const Key('week-empty'),
                style: T.secondary)
          else ...[
            Text(_span(week.seconds),
                key: const Key('week-total'), style: T.numeric),
            const SizedBox(height: 2),
            Text('${week.runs} ${week.runs == 1 ? 'session' : 'sessions'}',
                style: T.secondary),
            const SizedBox(height: 16),
            for (var i = 0; i < 7; i++)
              _DayRow(
                label: _weekdays[week.day(i).weekday - 1],
                name: _weekdayNames[week.day(i).weekday - 1],
                seconds: week.daySeconds[i],
                share: most == 0 ? 0 : week.daySeconds[i] / most,
                isToday: week.day(i) == today,
                ahead: week.day(i).isAfter(today),
              ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text('BY TASK', style: T.label),
            const SizedBox(height: 8),
            for (final task in week.tasks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                            task.intent.isEmpty
                                ? 'No intention set'
                                : task.intent,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: task.intent.isEmpty ? T.secondary : T.body),
                      ),
                      const SizedBox(width: 12),
                      Text(
                          '${_span(task.seconds)} · ${task.runs} ${task.runs == 1 ? 'session' : 'sessions'}',
                          style: T.secondary),
                    ]),
              ),
          ],
        ],
      ),
    );
  }
}

/// One day: a thin bar against the week's longest day, and its time.
class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.label,
    required this.name,
    required this.seconds,
    required this.share,
    required this.isToday,
    required this.ahead,
  });
  final String label;
  final String name;
  final int seconds;
  final double share;
  final bool isToday;
  final bool ahead;

  @override
  Widget build(BuildContext context) => Semantics(
        label: seconds == 0 ? '$name, none' : '$name, ${_span(seconds)}',
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(
                width: 40,
                child: Text(label,
                    style: isToday
                        ? T.secondary.copyWith(color: T.text)
                        : T.secondary),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 6,
                      width: seconds == 0
                          ? 0
                          // A sliver at least, so a short day still shows.
                          : (box.maxWidth * share).clamp(4.0, box.maxWidth),
                      decoration: BoxDecoration(
                        color: T.amber,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(
                    seconds == 0 ? (ahead ? '' : '–') : _span(seconds),
                    textAlign: TextAlign.end,
                    style: T.secondary),
              ),
            ]),
          ),
        ),
      );
}

class _Total extends StatelessWidget {
  const _Total(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: T.mono.copyWith(fontSize: 22)),
          const SizedBox(height: 2),
          Text(label, style: T.secondary.copyWith(fontSize: 12)),
        ],
      ));
}

class _LogEntry extends StatelessWidget {
  const _LogEntry({required this.record});
  final RunRecord record;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final sector = sectorById(r.sectorId);
    return Material(
      color: T.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: T.boundary),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('log-${r.id}'),
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ExpeditionRecordScreen(record: r))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(_stamp(context, r.endedAt), style: T.secondary)),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: T.dim, size: 20),
            ]),
            const SizedBox(height: 12),
            Text(r.intent.isEmpty ? fieldName(sector.name) : r.intent,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.body.copyWith(fontWeight: FontWeight.w600)),
            if (r.intent.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(fieldName(sector.name), style: T.secondary),
            ],
            const SizedBox(height: 12),
            Text(
                '${_duration(r.elapsedSeconds)} · ${(r.integrity * 100).round()}% Integrity'
                '${r.recalled ? ' · Recalled' : ''}',
                style: T.secondary),
          ]),
        ),
      ),
    );
  }
}

/// A past report uses only recorded results. Current member levels and guild
/// unlocks are deliberately omitted: the save does not snapshot those values.
class ExpeditionRecordScreen extends StatefulWidget {
  const ExpeditionRecordScreen({super.key, required this.record});
  final RunRecord record;

  @override
  State<ExpeditionRecordScreen> createState() => _ExpeditionRecordScreenState();
}

class _ExpeditionRecordScreenState extends State<ExpeditionRecordScreen> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final g = context.watch<GuildController>().g;
    final r = widget.record;
    final sector = sectorById(r.sectorId);
    final recovered = r.loot.map(g.gearByUid).whereType<Gear>().toList();
    final missing = r.loot.length - recovered.length;
    final depth =
        (r.elapsedSeconds / 60 / sector.nominalMinutes).clamp(0.0, 1.6);
    return Scaffold(
      appBar: AppBar(title: const Text('Expedition record'), actions: [
        IconButton(
          key: const Key('record-share'),
          tooltip: 'Share expedition',
          onPressed: () => shareExpedition(context, r, g),
          icon: const Icon(Icons.ios_share, size: 20),
        ),
      ]),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(_stamp(context, r.endedAt), style: T.secondary),
            const SizedBox(height: 12),
            Text(fieldName(sector.name), style: T.display),
            const SizedBox(height: 12),
            Text(
                '${_duration(r.elapsedSeconds)} of ${r.plannedMinutes} min planned',
                style: T.body),
            const SizedBox(height: 4),
            Text(
                '${(r.integrity * 100).round()}% Integrity · '
                '${r.recalled ? 'Recalled' : 'Completed'}${r.scraps ? ' · Scraps only' : ''}',
                style: T.secondary),
            const SizedBox(height: 16),
            SectorScene(
                sectorId: sector.id,
                color: T.amber,
                latest: depth,
                animate: false,
                height: 120),
            const SizedBox(height: 20),
            ExpeditionPanel(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('RECORDED HAUL', style: T.label),
                const SizedBox(height: 12),
                ResourceAmounts(
                    credits: r.credits,
                    alloy: r.alloy,
                    intel: r.intel,
                    gains: true),
                const SizedBox(height: 12),
                Text('Banked when this expedition ended.', style: T.secondary),
              ],
            )),
            if (r.intent.isNotEmpty ||
                r.progress != null ||
                (r.note?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 12),
              ExpeditionPanel(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('YOUR FOCUS', style: T.label),
                  if (r.intent.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(r.intent, style: T.body),
                  ],
                  if (r.progress != null) ...[
                    const SizedBox(height: 8),
                    Text('Progress: ${fieldName(r.progress!)}',
                        style: T.secondary),
                  ],
                  if (r.note?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(r.note!, style: T.body),
                  ],
                ],
              )),
            ],
            const SizedBox(height: 12),
            CampDisclosure(
              key: const Key('record-journal'),
              title: 'Field journal',
              summary:
                  '${r.journal.length} entries${r.priorSurvey != null ? ' · Prior record recovered' : ''}',
              icon: CampMark.journal,
              expanded: _open == 'journal',
              onToggle: () =>
                  setState(() => _open = _open == 'journal' ? null : 'journal'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (r.journal.isEmpty)
                        Text('No journal entries recorded.',
                            style: T.secondary),
                      for (final line in r.journal)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(line, style: T.body)),
                      if (r.priorSurvey != null) ...[
                        const Divider(height: 24),
                        Text('LEFT BY THE FIRST COMPANY', style: T.label),
                        const SizedBox(height: 12),
                        Text(r.priorSurvey!, style: T.body),
                      ],
                      if (r.completedSpire) ...[
                        const SizedBox(height: 16),
                        const Text(
                            'This expedition recovered the last Spire record.',
                            style: T.body),
                      ],
                    ]),
              ),
            ),
            const SizedBox(height: 12),
            CampDisclosure(
              key: const Key('record-squad'),
              title: 'Squad & equipment',
              summary:
                  '${r.squad.length} deployed · ${r.loot.length} pieces recovered',
              icon: CampMark.squad,
              expanded: _open == 'squad',
              onToggle: () =>
                  setState(() => _open = _open == 'squad' ? null : 'squad'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final id in r.squad) ...[
                        Text(
                            '${g.memberById(id)?.name ?? 'Former member'} · +${r.xpGained[id] ?? 0} XP'
                            '${r.levelUps.contains(id) ? ' · Levelled up' : ''}',
                            style: T.body),
                        const SizedBox(height: 8),
                      ],
                      Text(
                          'Guild · +${r.guildXp} XP'
                          '${r.guildLevelUps > 0 ? ' · +${r.guildLevelUps} levels' : ''}',
                          style: T.secondary),
                      const Divider(height: 28),
                      if (r.loot.isEmpty)
                        Text('No equipment found on this expedition.',
                            style: T.secondary),
                      for (final gear in recovered)
                        GearEntry(
                          def: gearById(gear.defId),
                          onTap: () => showCampSheet(
                              context,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const CampSheetHeader(
                                      title: 'Recovered equipment'),
                                  GearDetail(def: gearById(gear.defId)),
                                ],
                              )),
                        ),
                      if (missing > 0)
                        Text(
                            '$missing recovered ${missing == 1 ? 'piece is' : 'pieces are'} no longer in the vault. '
                            'Older records keep the count, but not the names of removed equipment.',
                            style: T.secondary),
                    ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
