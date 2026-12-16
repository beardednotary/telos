import 'package:flutter/material.dart';

import '../models/outpost_tier.dart';

/// The camp as it stands at [tier]. A mood illustration of the place, not
/// of the selected squad.
///
/// Until a tier's painting is in the app (assets/art/outpost/README.md),
/// it shows the tier 1 camp rather than an empty box.
class CampPainting extends StatelessWidget {
  const CampPainting({
    super.key,
    required this.tier,
    required this.height,
    this.width = double.infinity,
  });

  final OutpostTier tier;
  final double height;
  final double width;

  /// Every tier is painted from the same viewpoint, so one framing fits.
  static const alignment = Alignment(0, .15);

  @override
  Widget build(BuildContext context) => Image.asset(
        tier.asset,
        height: height,
        width: width,
        fit: BoxFit.cover,
        alignment: alignment,
        excludeFromSemantics: true,
        errorBuilder: (context, _, __) => Image.asset(
          kOutpostTiers.first.asset,
          height: height,
          width: width,
          fit: BoxFit.cover,
          alignment: alignment,
          excludeFromSemantics: true,
        ),
      );
}
