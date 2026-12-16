import 'models.dart';

/// Deterministic quantities and gear opportunities, never the rolled loot.
class ExpeditionForecast {
  const ExpeditionForecast({
    required this.credits,
    required this.alloy,
    required this.intel,
    required this.bonus,
    required this.depth,
    required this.scraps,
    required this.gearRolls,
    required this.gearChance,
  });
  final int credits;
  final int alloy;
  final int intel;
  final Bonus bonus;
  final double depth;
  final bool scraps;
  /// Gear-finding attempts, growing with the run: 2 at full depth, 3 by
  /// 1.4x. A fraction is a part attempt, which has that share of
  /// [gearChance]. See ExpeditionEngine.gearRollsFor.
  final double gearRolls;
  final double gearChance;

  /// Attempts actually rolled: the whole ones, and one more for a part.
  int get gearAttempts => (gearRolls - 1e-9).ceil().clamp(0, 99);

  /// How many finds to expect, on average.
  double get expectedFinds => gearRolls * gearChance;
}
