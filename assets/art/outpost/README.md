Outpost tier paintings, named `tier-<n>.webp` for tiers 2 to 5:

    tier-2.webp  tier-3.webp  tier-4.webp  tier-5.webp

Tier 1 is `assets/art/camp.webp`. The tiers and their focus hours are in
`lib/models/outpost_tier.dart`: 5, 15, 40 and 100 hours.

Each is exported at 1290 x 860 (3:2), WebP quality 86, from a 1536 x 1024
master, by `docs/design/outpost-tiers/export.py`. Keep each under about
240 KB. The camp screen crops them to a band around 2.4:1, at
`Alignment(0, .15)` like the camp painting. Tiers 4 and 5 use
`Alignment(0, -.1)` so the guild hall's roof shows; each tier's value is
`focusY` in `outpost_tier.dart`.

Until a tier's painting is here, `CampPainting` shows the tier 1 camp. The
brief for the paintings is `docs/design/outpost-tiers/prompts.md`.
