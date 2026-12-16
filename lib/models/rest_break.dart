// ---------------------------------------------------------------------------
// BREAKS
// A light Pomodoro: after a run the report can offer a break, and when it
// ends camp asks whether to send the squad again. Runs sent during a break,
// or soon after one, are the next round of the player's rhythm.
//
// Shaped so it never turns into a streak or a nag:
//   - A break happens only because the player chose one, and its single
//     notification is the one they asked for.
//   - Stopping costs nothing. The round count is a label for where the
//     player is today, never a total, and nothing is lost when it resets.
//   - Breaks happen between runs, so Integrity never sees them.
// ---------------------------------------------------------------------------

/// How long after a break ends a run still counts as the next round.
const int kRoundWindowMinutes = 10;

/// Choices offered in Settings.
const List<int> kShortBreakChoices = [3, 5, 10];
const List<int> kLongBreakChoices = [10, 15, 20, 30];
const List<int> kRoundChoices = [2, 3, 4, 5, 6];

/// The player's break settings.
class BreakPrefs {
  /// Whether the report offers a break at all.
  final bool on;
  final int shortMinutes;
  final int longMinutes;

  /// The long break comes after every this-many rounds.
  final int rounds;

  const BreakPrefs({
    this.on = true,
    this.shortMinutes = 5,
    this.longMinutes = 15,
    this.rounds = 4,
  });

  BreakPrefs copyWith(
          {bool? on, int? shortMinutes, int? longMinutes, int? rounds}) =>
      BreakPrefs(
        on: on ?? this.on,
        shortMinutes: shortMinutes ?? this.shortMinutes,
        longMinutes: longMinutes ?? this.longMinutes,
        rounds: rounds ?? this.rounds,
      );

  /// Whether the break after [round] is the long one.
  bool longAfter(int round) => round % rounds == 0;

  int minutesAfter(int round) => longAfter(round) ? longMinutes : shortMinutes;

  /// [round] as the player sees it: 1 to [rounds], starting again after the
  /// long break.
  int showRound(int round) => (round - 1) % rounds + 1;

  Map<String, dynamic> toJson() => {
        'on': on,
        'shortMinutes': shortMinutes,
        'longMinutes': longMinutes,
        'rounds': rounds,
      };

  static BreakPrefs fromJson(Object? j) {
    if (j is! Map) return const BreakPrefs();
    int pick(Object? v, List<int> choices, int fallback) =>
        v is int && choices.contains(v) ? v : fallback;
    return BreakPrefs(
      on: j['on'] as bool? ?? true,
      shortMinutes: pick(j['shortMinutes'], kShortBreakChoices, 5),
      longMinutes: pick(j['longMinutes'], kLongBreakChoices, 15),
      rounds: pick(j['rounds'], kRoundChoices, 4),
    );
  }
}

enum BreakPhase {
  /// The break is on.
  resting,

  /// The break is over, and a run sent now is still the next round.
  over,
}

/// A break the player chose, from the moment they took it until a run goes
/// out, they turn it down, or the round window closes.
class RestBreak {
  final DateTime startedAt;
  final DateTime endsAt;

  /// The round of the run the break followed.
  final int afterRound;

  const RestBreak({
    required this.startedAt,
    required this.endsAt,
    required this.afterRound,
  });

  DateTime get windowClosesAt =>
      endsAt.add(const Duration(minutes: kRoundWindowMinutes));

  /// Where the break stands at [t]; null once the window has closed.
  BreakPhase? phaseAt(DateTime t) {
    if (t.isBefore(endsAt)) return BreakPhase.resting;
    if (t.isBefore(windowClosesAt)) return BreakPhase.over;
    return null;
  }

  Map<String, dynamic> toJson() => {
        'startedAt': startedAt.toIso8601String(),
        'endsAt': endsAt.toIso8601String(),
        'afterRound': afterRound,
      };

  static RestBreak? fromJson(Object? j) {
    if (j is! Map) return null;
    final start = DateTime.tryParse(j['startedAt'] as String? ?? '');
    final end = DateTime.tryParse(j['endsAt'] as String? ?? '');
    if (start == null || end == null || end.isBefore(start)) return null;
    return RestBreak(
      startedAt: start,
      endsAt: end,
      afterRound: (j['afterRound'] as int?) ?? 1,
    );
  }
}
