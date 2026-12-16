/// Camp grows with the hours put into it. The painting on the camp screen
/// is the place as it stands: five tiers, each a substantially bigger place
/// than the last, from the same viewpoint, with the same two adventurers
/// and the unfinished tower on the ridge.
///
/// "Tiers" because camp "stages" already means the staged camp reveal
/// (GuildState.campStage). The tier comes from total focus time alone, so
/// it never goes down and a player updating with hours already logged
/// lands on the right one. The Spire is not part of it: it is never
/// finished or rebuilt here (see the story bible).
library;

class OutpostTier {
  const OutpostTier(this.number, this.hours, this.name, this.scene,
      {this.focusY = .15});

  /// 1 to 5.
  final int number;

  /// Focus hours at which camp reaches this tier.
  final int hours;
  final String name;

  /// What has been built, as the report says it.
  final String scene;

  /// Where the camp screen's wide crop sits on the painting, as an
  /// Alignment y (-1 top, 1 bottom). From the guild hall on, the tallest
  /// building stands above the camp's usual band, so the crop moves up to
  /// show its roof and windows, at the cost of the figures' boots.
  final double focusY;

  /// Tier 1 is the camp painting the app has always had.
  String get asset => number == 1
      ? 'assets/art/camp.webp'
      : 'assets/art/outpost/tier-$number.webp';
}

const kOutpostTiers = [
  OutpostTier(1, 0, 'Camp', 'A lean-to, a field chest and a lantern.'),
  OutpostTier(2, 5, 'Established camp',
      'A second tent, a cookfire and supply racks around a cleared yard.'),
  OutpostTier(3, 15, 'Workshop',
      'A timber forge shed with smoke rising, a workbench, stacked timber and a cart.'),
  OutpostTier(4, 40, 'Guild hall',
      "A timber hall with the archive shelves through its door, and the guild's banner over it.",
      focusY: -.1),
  OutpostTier(5, 100, 'Fortified outpost',
      'A palisade and a watchtower, lit windows, and a yard full of work.',
      focusY: -.1),
];

OutpostTier outpostTierFor(int focusMinutes) =>
    kOutpostTiers.lastWhere((t) => focusMinutes >= t.hours * 60);
