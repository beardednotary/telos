# Outpost tiers: generator brief

Four landscape paintings of camp as it grows with the guild's focus hours:
tiers 2 to 5. Tier 1 is the camp painting the app already has
(`assets/art/camp.webp`, from `docs/design/camp-study/camp-concept.png`). The
camp screen shows the painting for the guild's tier, and so does the shared
record card. The report shows it once, with "The camp has grown", when a run
crosses a threshold. See `../1.1-plan.md`, phase 4.

| Tier | Focus hours | File | What it adds |
|---|---|---|---|
| 1 | 0 | (exists) | A lean-to, a field chest and a lantern |
| 2 | 5 | `sources/tier-2.png` | Established camp: a second tent, a cookfire, supply racks, a cleared yard |
| 3 | 15 | `sources/tier-3.png` | Workshop: a timber forge shed with smoke, a workbench, stacked timber, a cart |
| 4 | 40 | `sources/tier-4.png` | Guild hall: a timber hall with archive shelves through its door, the guild's banner, outbuildings |
| 5 | 100 | `sources/tier-5.png` | Fortified outpost: a palisade with a gate, a watchtower, lit windows, a yard full of work |

## How to use this brief

Generate the tiers **in order**, because each one is the one before it, grown.
For each tier, paste **the shared block**, then **that tier's block**. Attach
`docs/design/camp-study/camp-concept.png` first and the previous tier's
finished painting last; for tier 2 the previous tier is the camp concept
itself. Tier 5 also attaches `docs/design/store-backgrounds/sources/04-outpost.png`,
the tall outpost painting, so the two agree.

Save each result in `docs/design/outpost-tiers/sources/` under the file name
in the table, then run `python docs/design/outpost-tiers/export.py`. It writes
`assets/art/outpost/tier-<n>.webp` and a `preview.png` with all five tiers as
the camp screen crops them. Check the preview: the camp should read as a
bigger place at every step, from one fixed viewpoint.

If a painting breaks a rule below (a third person, lettering, a changed or
finished tower, figures moved), regenerate it rather than fixing it by hand.

### Size and framing

- **3:2 landscape, 1536 × 1024**, the same as the camp concept.
- **Same camera as the camp concept.** Same position, height, direction,
  horizon and lens. The two adventurers stand in the same place, at the same
  size, in the same poses. Only the place around them changes.
- **The camp screen shows a band about 2.4:1**, from roughly 22% to 84% of
  the height. The shared Story card shows only the centre 80% of the width.
  Everything that shows the growth must sit inside both: between 22% and 84%
  of the height, and inside the centre 80% of the width.
- **Where the camp can grow.** The figures fill the middle of the frame, so
  growth goes into three places: behind and beside the canvas lean-to on the
  left, where the overgrown ruin is; the gap behind and between the two
  figures; and the ground under the ridge on the right, by the viaduct and
  river. New building in those places must be big enough to read at phone
  size. A new prop alone is not a tier.

### Rules for every tier

- **The unfinished tower stays exactly as it is:** the same size, place and
  silhouette on the right-hand ridge, never completed, never given new
  floors, never hidden behind a new building. Nothing in camp is built on or
  towards it.
- **Exactly two people:** the hooded archivist with her ledger and the
  bearded artificer with his pack and apron, as in the camp concept. This
  follows the tall outpost painting. A yard "full of work" means work left
  mid-task (tools down, a wheel half-mended, smoke rising), not more people.
- **Everything from the tier before stays,** in the same place: the camp
  grows, it is not rebuilt elsewhere.
- **The same light and paper as the camp concept:** a pale, overcast day on
  bone paper, not dusk or night. Lit windows and the forge can glow a muted
  ochre, as the lantern does.
- **No text anywhere:** no lettering, numbers, symbols or signs. Banners and
  pennants are plain cloth.

---

## Shared block (paste first, every time)

> Use case: stylized-concept. Asset type: a single still illustration for a
> mobile focus-timer RPG's camp screen, landscape 3:2 composition, 1536 ×
> 1024. The first attached image is the original camp illustration: the
> style lock, the camera, the two adventurers and the distant tower. The last
> attached image is the camp as it stands now; this painting shows the same
> place, grown.
>
> Keep the camera of the original exactly: same viewpoint, horizon and
> scale. The two adventurers stay where they are, at the same size and in
> the same poses: a lean archivist in a hooded travel coat holding a bound
> field ledger, with a satchel, at left of centre; a stockier bearded
> artificer with rolled sleeves, a work apron, a short tool at the belt and a
> backpack, holding his pack straps, at right of centre. Exactly these two
> people, no one else. The narrow unfinished tower stays on the far right
> ridge exactly as it is, never finished, never hidden.
>
> Everything in the last image stays where it is. Add only what this tier
> describes, built into the space behind and beside the lean-to on the left,
> behind and between the two figures, and on the ground under the ridge on
> the right, by the viaduct. Keep the growth between 22% and 84% of the
> image height and inside the centre 80% of the width. It must read as a
> clearly bigger place even at a small size: bold, grouped silhouettes.
>
> Art style: confident hand-inked shapes, sparse woodcut hatching, dark
> graphic silhouette masses against muted bone paper, like a considered
> pen-and-ink indie RPG rulebook illustration. Match the original's ink and
> hatching exactly. Restrained palette: charcoal #20251F, moss-grey,
> parchment #E8E1CE, small muted ochre accents for the lantern, fire and lit
> windows. A pale overcast day, as in the original.
>
> No text, lettering, numerals, symbols, signs, UI, panel borders, frames,
> watermarks, glowing magic, photorealism, glossy 3D, anime faces, decorative
> fantasy ornament, animals or extra people. No animation.

## Tier 2: established camp (`tier-2.png`)

> Tier: the camp has become an established camp. Behind and to the left of
> the lean-to, a second, larger canvas tent with its door flap tied back. In
> the gap behind the two figures, a stone-ringed cookfire with a pot on an
> iron tripod and a thin line of smoke. Supply racks of rough timber hold
> crates, tied sacks and rolled canvas. The ground around camp is cleared
> and trodden flat into a small yard, with a woodpile and a water barrel. The
> overgrown ruin behind is partly cut back. Practical and tidy: people
> intend to stay.

## Tier 3: workshop (`tier-3.png`)

> Tier: the established camp has a workshop. Everything from the last image
> stays. On the right, under the ridge and below the tower, a timber forge
> shed with a stone chimney, smoke rising, and a dull ochre glow from its
> open front. In front of it, a stout workbench under a lean-to roof, with a
> vice, hand tools and an anvil. Stacked cut timber and a two-wheeled cart
> with sacks stand beside the yard path. The yard is bigger and busier, with
> wheel ruts.

## Tier 4: guild hall (`tier-4.png`)

> Tier: the camp has a guild hall. Everything from the last image stays. On
> the left, where the old ruin was, a timber hall with a steep shingle roof
> stands against the old stonework. Its wide door is open, showing shelves of
> bound ledgers and rolled maps inside: the guild's archive. A long plain
> cloth banner hangs from a pole beside the door. Two small outbuildings, a
> store shed and a covered well, sit at the edge of the yard. Lamplight in
> one or two small windows.

## Tier 5: fortified outpost (`tier-5.png`)

> Tier: the camp is a fortified outpost. Everything from the last image
> stays. A timber palisade of sharpened stakes now runs behind the
> buildings, with a timber gate, and a wooden watchtower with a small roofed
> platform rises from the palisade on the left, well away from the distant
> stone tower on the right and clearly smaller. Lit windows in the hall. The
> yard is full of work left mid-task: a loaded cart with crates and tied
> sacks, a wagon wheel being mended at the workbench, stacked timber,
> barrels, stocked racks, smoke from the forge, wheel ruts and a puddle
> catching the light. The attached tall outpost painting is the same place
> seen from further back: match the look of its buildings, banner and
> palisade, but keep this camera and the layout of the tiers before.

## Checklist for each painting

- [ ] 1536 × 1024, 3:2.
- [ ] Same camera, figures, poses and tower as the camp concept.
- [ ] Exactly two people, no animals.
- [ ] Everything from the tier before is still there, in the same place.
- [ ] The growth sits between 22% and 84% of the height, in the centre 80% of the width.
- [ ] Clearly a bigger place than the tier before, at thumbnail size.
- [ ] Pale overcast day on bone paper; ochre only for the lantern, fire and windows.
- [ ] No lettering, numbers or symbols anywhere, including banners.
