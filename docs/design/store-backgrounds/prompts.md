# Store screenshot backgrounds: generator brief

Eight tall paintings for the 1.1 App Store screenshots. Each one sits
full-bleed behind a headline and a piece of the real app interface, which
are added later in code. See `../1.1-plan.md`, phase 5.

## How to use this brief

For each scene, paste **the shared block** and then **that scene's block** into
the generator. Attach the reference files that scene lists. Save the result
under the file name given, in `docs/design/store-backgrounds/sources/`.

Generate one image per scene. If an image misses a rule (text in the sky,
figures in the middle band, a third person), regenerate it rather than
fixing it by hand.

### Size and shape

- **Wanted:** 3:4 portrait, at least 2160 × 2880.
- **If the generator can't make 3:4:** use 2:3 portrait (for example 1024 ×
  1536) and keep everything important inside the centre 80% of the width.
  The export step pads it to 3:4 and upscales it. Say which size you used.
- iPad shows the whole frame; iPhone keeps only a full-height strip down the
  centre, about 55% of the width. That is why the subject must stay central.

### Where things go (top to bottom)

| Band | Height | What goes there |
|---|---|---|
| Headline | top 0–22% | Quiet, dark sky, mist or shadow. Almost no detail. Cream text goes here. |
| Interface | 28–62% | Covered by an app card. Keep it simple, low contrast, environmental texture only. No faces or key objects. |
| Subject | 62–95% | The figures and the main object, in the centre 55% of the width. |
| Edge | bottom 5% | Ground, nothing important. |

## Reference files

| File | Use it for |
|---|---|
| `docs/design/camp-study/camp-concept.png` | Style lock for every scene, and the two adventurers' look |
| `docs/design/sector-headers/sources/mosswood.png` | The forest road, survey posts and mist |
| `docs/design/sector-headers/sources/blackstone.png` | The mine (scene 2) |
| `docs/design/sector-headers/sources/cinder.png` | The burned archive (scene 6, option B) |
| `docs/design/onboarding-hourglass/sources/onboarding-hourglass.png` | The hourglass and crate (scene 5) |

**Do not use `sector-headers/sources/spire.png` for anything.** The Spire is
the game's ending and stays out of the store listing. The only Spire allowed
is the small, distant, unfinished tower on the ridge that is already in the
camp painting.

---

## Shared block (paste first, every time)

> Use case: stylized-concept. Asset type: a single still illustration used as
> a full-bleed background for a mobile App Store screenshot, tall 3:4
> portrait composition. The attached images are references for style,
> palette and continuity only, not edit targets, unless the scene says to
> extend one.
>
> Art style: confident hand-inked shapes, sparse woodcut hatching, dark
> graphic silhouette masses against muted bone paper, like a considered
> pen-and-ink indie RPG rulebook illustration. Match the attached camp
> illustration's ink handling and hatching exactly. Restrained palette:
> charcoal #20251F, moss-grey, parchment #E8E1CE, a small muted ochre lantern
> accent. For this set the tonal key is darker than the reference: evening
> light, charcoal-dominant, with parchment kept for highlights, so cream text
> reads on top of it.
>
> Layout, top to bottom: the top fifth is a quiet, dark sky, mist or shadow
> with almost no detail, reserved for a headline. The band from about 28% to
> 62% of the height will be covered by an interface card, so keep it to
> simple, low-contrast environment (mist, foliage texture, ground) with no
> faces or important objects. The main subject and any people sit in the
> lower third, within the centre half of the width. Nothing important near
> the left or right edges.
>
> People: when people appear they are the same two adult adventurers as in
> the camp reference: a lean archivist in a hooded travel coat with a bound
> field ledger and satchel, and a stockier bearded artificer with rolled
> sleeves, a work apron, a short tool at the belt and a backpack. Exactly
> these two unless the scene says otherwise. Faces simplified but
> intentional, hands anatomically clear. Calm, never fighting.
>
> No text, lettering, numerals, UI, panel borders, frames, watermarks,
> glowing magic, photorealism, glossy 3D, anime faces, or decorative fantasy
> ornament. No animation.

---

## The scenes

### 01 · Camp at dusk → `01-camp-dusk.png`

Attach: `camp-concept.png`.

> Scene: extend the attached camp illustration into a tall portrait. Keep
> its camp, canvas lean-to, field chest, low lantern and the two adventurers
> as they are, placed so the two figures stand in the lower third. Above
> them, extend upward into a wide dusk sky over the ruins, with the narrow
> unfinished tower small and distant on the ridge, as in the reference.
> Never larger or closer than in the reference. The lantern is the warmest
> point in the image. The top fifth is deep, quiet evening sky.

### 02 · Lantern-lit mine gallery → `02-mine-gallery.png`

Attach: `camp-concept.png`, `blackstone.png`.

> Scene: inside the old mine below Blackstone Hollow's surface works. A
> timber-shored gallery runs back into darkness. In the lower third, centre,
> a hurricane lantern set on a rock lights a small recovered find, a worn
> field harness on a sheet of canvas, in a pool of warm ochre light. The two
> adventurers crouch at the edge of the light, looking at it. Above, the
> gallery roof and shoring timbers fade into deep shadow. The top fifth is
> near-black rock.

### 03 · The path out of camp → `03-path-out.png`

Attach: `camp-concept.png`, `mosswood.png`.

> Scene: the start of the old graded service road leading away from camp
> into Mosswood's forest edge. The road begins at the bottom centre and
> runs up the image into low mist and the treeline. The two adventurers are
> setting off along it in the lower third, seen from behind, mid-step,
> small lantern carried low. Squat timber survey posts with simple
> non-alphabetic nicks stand at the roadside. Morning mist, tall dark trees
> rising into a quiet sky. It should feel like the first step, not a long
> march.

### 04 · The fortified outpost → `04-outpost.png`

Attach: `camp-concept.png`, `mosswood.png`.

> Scene: the same camp, grown over a hundred hours of work into a fortified
> outpost. A timber palisade with a gate, a watchtower, a timber guild hall
> with lit windows, a forge shed with smoke rising, supply racks and a
> banner without lettering or symbols. A busy but orderly yard. The two
> adventurers stand in the foreground, lower third, centre, looking at what
> they built. The distant unfinished tower is still on the ridge, small and
> unchanged. Smoke and evening sky fill the top fifth.

This tall painting is also the model for the landscape outpost tiers
(phase 4), so keep what's added easy to see: palisade, watchtower, hall,
forge shed, banner.

### 05 · The hourglass on the road → `05-hourglass.png`

Attach: `camp-concept.png`, `onboarding-hourglass.png`.

> Scene: extend the attached hourglass illustration into a tall portrait.
> In the lower third, centre, the plain wooden hourglass on an upturned
> supply crate, sand mid-fall, the lower bulb about one third full; the
> empty folding stool beside it, turned away. The road runs up the image
> into mist, where the two adventurers walk away, very small and distant,
> in the middle band. Nobody near the hourglass. Still, unhurried. The top
> fifth is mist and pale dark sky.

### 06 · Quiet night camp → `06-night-camp.png`

Attach: `camp-concept.png`.

> Scene: the camp late at night, with nobody awake and nothing urgent. The
> canvas lean-to with the two adventurers asleep under blankets in the
> lower third, the lantern turned down to a small ochre glow, the field
> chest closed. A wide, deep night sky with a few stars and a thin moon in
> the upper half. Calm, restful, no tension.

Option B, if night camp doesn't work, → `06-cinder-ruins.png`. Attach
`camp-concept.png`, `cinder.png`:

> Scene: the burned archive at dusk, seen from its broken doorway. Rows of
> charred stone bookcases still standing. In the lower third, centre, the
> two adventurers sit resting on a fallen beam, ledger open, unhurried. Soft
> ash in the air, deep shadow above.

### 07 · Camp in the rain → `07-rain.png`

Attach: `camp-concept.png`.

> Scene: the camp under steady rain. The canvas lean-to with rain running
> off its edge, the two adventurers sheltered under it in the lower third,
> one writing in the ledger, the other mending something on their knee. The
> lantern hangs under the canvas, warm and dry. Fine diagonal rain hatching
> across the whole image, puddles on the ground. Dark grey rain clouds fill
> the top fifth. Cosy, not miserable.

### 08 · Resting by the fire → `08-rest.png`

Attach: `camp-concept.png`.

> Scene: a short rest between expeditions. The two adventurers sit by a
> small cookfire in the lower third, centre: one with a tin mug, the other
> leaning back against a pack, boots off beside them. A kettle on the fire,
> a thin line of smoke rising up through the image. Their gear is packed
> and ready nearby, because they'll leave again soon. Late afternoon light,
> quiet sky above.

**Scene 08 is also used inside the app**, on camp during a break. Make a
second, landscape version of the same scene → `08-rest-landscape.png`, 3:2
at 1536 × 1024 like the camp concept, with the figures in the central band
and headroom above.

---

## Checklist before handing them over

- [ ] Nine files in `docs/design/store-backgrounds/sources/`: 01–08, plus
      `08-rest-landscape.png` (and `06-cinder-ruins.png` if you made it).
- [ ] No text or numerals anywhere, including on banners, crates and posts.
- [ ] The top fifth is dark and quiet in every image.
- [ ] Faces and key objects are out of the 28–62% band.
- [ ] Exactly two adventurers wherever people appear, and they match the camp
      reference.
- [ ] The tower appears only small and distant, only in 01 and 04.

After that, the export step grades them to the house paper and warmth
(`../grade.py`), sizes them for iPad and iPhone, and composes the
screenshots.
