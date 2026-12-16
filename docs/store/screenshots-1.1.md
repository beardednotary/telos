# Telos 1.1 App Store screenshots: composition brief

Hand this whole file to the session that composes the screenshots, along with
the files listed under **Inputs**. It says what to make, from which files, at
what size, and how to check the result.

## The job

Make eight App Store screenshots in two sets, one for iPhone and one for
iPad. Each screenshot has three layers, from back to front:

1. **Background.** A finished painting, already sized for the device. Use it
   exactly as supplied: don't repaint it, recolour it, extend it or add to it.
2. **Interface card.** A real piece of the app's interface, supplied as a
   PNG, placed in the middle of the frame.
3. **Text.** A headline and a subline in the top quarter.

Nothing else goes on the image. That means no device frame, logo, badge,
arrow, price, rating, award, extra caption or decoration.

The style is benefit-led and full-bleed. The painting fills the screenshot,
the headline states what the player gets, and the real interface backs it
up. The tone is plain and confident, never clever: say literally what the
app does.

## Inputs

| What | Files | Notes |
|---|---|---|
| Backgrounds, iPhone | `docs/design/store-backgrounds/export/iphone/NN-*.jpg` | 1320 × 2868, already cropped and graded |
| Backgrounds, iPad | `docs/design/store-backgrounds/export/ipad/NN-*.jpg` | 2064 × 2752 |
| Interface cards, iPhone | `docs/store/screenshots-1.1/cards/iphone/NN-*.png` | 1160 × 975, rendered from the app |
| Interface cards, iPad | `docs/store/screenshots-1.1/cards/ipad/NN-*.png` | 1240 × 936, rendered from the app |
| Headline font | `assets/fonts/IBMPlexSansCondensed-SemiBold.ttf` | |
| Subline font | `assets/fonts/IBMPlexSans-Variable.ttf` | Variable; the default instance is Regular 400, which is the one to use |

`NN` is the shot number, 01 to 08. The cards are real app screens,
rendered at the exact size they're placed at. Don't scale, crop or retouch
them. If a card is missing, skip that shot and say so. Don't invent an
interface.

All eight cards exist. To rebuild them, run `test/store_cards_test.dart`
for each device and then `python docs/store/screenshots-1.1/cards.py`. Both
files explain how. Card 06's scene can only be rendered once the "this
week" view (PR #20) is merged; until then the test leaves it out and
`cards.py` keeps the card already made.

## Layout

All values are in pixels on the final canvas.

| | iPhone 6.9" | iPad 13" |
|---|---|---|
| Canvas | 1320 × 2868 | 2064 × 2752 |
| Text box (left, top, width) | 80, 150, 1160 | 232, 150, 1600 |
| Headline | 116 px, line height 1.05, at most 2 lines | 124 px, line height 1.05, at most 2 lines |
| Gap, headline to subline | 30 | 32 |
| Subline | 48 px, line height 1.3, at most 2 lines | 52 px, line height 1.3, at most 2 lines |
| Text must end above | y = 631 (22%) | y = 605 (22%) |
| Card (left, top, size) | 80, 803, 1160 × 975 | 412, 771, 1240 × 936 |
| Card bottom | y = 1778 (62%) | y = 1707 (62%) |

- **Text:** centred horizontally in the text box. The headline is cream
  `#E8E1CE` and the subline is grey `#ACBBC1`. Break the headline where the
  table below puts a line break (`/`). Let the subline wrap at a word
  boundary if it's wider than the box.
- **Card:** a 2 px border in `#677A83` drawn just outside it (square
  corners, as in the app), and one soft shadow underneath: black at 45%
  opacity, 40 px blur, 16 px down. No rounded corners, glow or tilt.
- **Below the card:** the paintings keep their figures between 62% and 95%
  of the height, inside the centre 55% of the width. Nothing may cover that
  area.

## The eight shots

The order matters: shots 1 to 3 are the ones that show in search results.

| # | Background | Card shows | Headline | Subline |
|---|---|---|---|---|
| 01 | `01-camp-dusk` | The running timer: sector, big countdown, the player's intention | Put your phone down. / Your squad sets out. | Start a timer. They explore while you work. |
| 02 | `02-mine-gallery` | The return report: "Back from…" and an Epic find | Real focus. / Real rewards. | Every run brings home credits and alloy. Some bring gear. |
| 03 | `03-path-out` | Planning a run with 5 minutes chosen | Five minutes / is enough to start. | Send a five-minute scout when a full session is too much. |
| 04 | `04-outpost` | Camp, with the grown outpost painting and the next project | Your hours / build an outpost. | Camp grows at 5, 15, 40 and 100 hours of focus. |
| 05 | `05-hourglass` | The field manual's Integrity page: "Leave it alone." | Lock your phone. / They do the rest. | They bring home more when you don't check on them. |
| 06 | `06-night-camp` | The field log's "This week": hours by day and by task | No streaks. / Nothing to lose. | Miss a day and nothing is taken away. |
| 07 | `07-rain` | The run sound choice, with Rain selected | Focus to rain / or a campfire. | Optional rain and campfire sounds while they're out. |
| 08 | `08-rest` | The break at camp: countdown, "Round 2 of 4", Send them again | Work in rounds. / Rest for real. | Take a break between runs, then send them again. |

**Alternative for shot 01, for an A/B test only:** "Make focus / an
adventure." with the same subline. Compose it as `01-camp-dusk-alt.png` in
both sets.

Use the headlines and sublines exactly as written: same words, same
capitals, same punctuation. Don't add quotation marks or emoji.

## Rules that come from the app

- Never show the Spire painting, the Spire screen or anything about the
  charter. It's a late-game reveal. The small distant tower already painted
  into backgrounds 01 and 04 is fine; nothing beyond that.
- Don't claim that Telos watches other apps, blocks apps or measures
  anything outside itself. It only knows whether Telos itself was checked
  during a run.
- Don't call the art hand-drawn. It was generated.
- Don't explain the word "Telos".

## Output

- `docs/store/screenshots-1.1/iphone/NN-name.png` at 1320 × 2868.
- `docs/store/screenshots-1.1/ipad/NN-name.png` at 2064 × 2752.
- `name` is the background's name, for example `03-path-out.png`.
- Files are RGB PNG with no alpha channel. App Store Connect rejects
  transparency.

## Checks before handing back

1. **Size and format.** Every file is the exact canvas size, RGB and has no
   alpha.
2. **Contrast.** For the headline and the subline separately, take the
   rectangle the text sits in. Find the 99th-percentile relative luminance
   of the background inside it, and work out the WCAG contrast of the text
   colour against that. Both lines must be at least 4.5:1. The backgrounds
   were made dark enough for this, and the headline measured 8.4:1 to
   13.0:1 in testing. If a line fails, report it rather than darkening the
   painting.
3. **Fit.** No text falls outside its box or below the 22% line, no
   headline runs past two lines, and the card is exactly where the layout
   table puts it.
4. **Thumbnail test.** Make a contact sheet of all eight in order, scaled to
   about 300 px tall, as they appear in search. At that size the headline
   should read and the painting's subject should be recognisable. Report
   any shot that fails.
5. Send back the 16 (or 18) PNGs and both contact sheets.
