import '../models/models.dart';

/// One task in a week: the runs that shared an intention.
class TaskTotal {
  const TaskTotal(this.intent, this.seconds, this.runs);

  /// The intention as the player first wrote it that week, or '' for runs
  /// set out without one.
  final String intent;
  final int seconds;
  final int runs;
}

/// A week of the field log, split by day and by task.
///
/// Totals only. There is no goal for the week and no verdict on it: Telos
/// does not do calendar pressure, so a quiet week reads as quiet, nothing
/// more. A run belongs to the day it started on, in local time.
class WeekTally {
  WeekTally._(this.start, this.daySeconds, this.tasks, this.runs);

  /// Local midnight on the first day of the week.
  final DateTime start;

  /// Protected seconds on each of the seven days, from [start].
  final List<int> daySeconds;

  /// Most time first. Runs with no intention are one entry, kept last.
  final List<TaskTotal> tasks;

  final int runs;

  int get seconds => daySeconds.fold(0, (a, b) => a + b);

  /// The day [i] of this week, at local midnight.
  DateTime day(int i) => DateTime(start.year, start.month, start.day + i);

  DateTime get end => day(7);

  static WeekTally of(List<RunRecord> log, DateTime weekStart) {
    final start = DateTime(weekStart.year, weekStart.month, weekStart.day);
    final end = DateTime(start.year, start.month, start.day + 7);
    final days = List<int>.filled(7, 0);
    // Keyed case- and space-insensitively, so "Essay" and "essay " are one
    // task; shown as first written.
    final named = <String, (String, int, int)>{};
    var unnamedSeconds = 0, unnamedRuns = 0, runs = 0;

    for (final r in log) {
      final t = r.startedAt.toLocal();
      if (t.isBefore(start) || !t.isBefore(end)) continue;
      final day = DateTime(t.year, t.month, t.day);
      // Counted in calendar days, not hours, so a daylight saving change
      // inside the week cannot shift a run to the wrong day.
      final i = DateTime.utc(day.year, day.month, day.day)
              .difference(DateTime.utc(start.year, start.month, start.day))
              .inDays;
      days[i] += r.elapsedSeconds;
      runs++;
      final intent = r.intent.trim();
      if (intent.isEmpty) {
        unnamedSeconds += r.elapsedSeconds;
        unnamedRuns++;
        continue;
      }
      final key = intent.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final (shown, s, n) = named[key] ?? (intent, 0, 0);
      named[key] = (shown, s + r.elapsedSeconds, n + 1);
    }

    final tasks = [
      for (final (shown, s, n) in named.values) TaskTotal(shown, s, n),
    ]..sort((a, b) => b.seconds.compareTo(a.seconds));
    if (unnamedRuns > 0) tasks.add(TaskTotal('', unnamedSeconds, unnamedRuns));
    return WeekTally._(start, days, tasks, runs);
  }
}

/// Local midnight on the first day of the week holding [t]. [firstDay] is
/// MaterialLocalizations.firstDayOfWeekIndex: 0 for Sunday, 1 for Monday.
DateTime weekStartFor(DateTime t, int firstDay) {
  final local = t.toLocal();
  // DateTime.weekday is 1 (Monday) to 7 (Sunday); % 7 makes Sunday 0.
  final back = (local.weekday % 7 - firstDay + 7) % 7;
  return DateTime(local.year, local.month, local.day - back);
}
