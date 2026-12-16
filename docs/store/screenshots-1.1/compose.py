"""Compose the 1.1 App Store screenshots from the backgrounds and the cards.

    python docs/store/screenshots-1.1/compose.py

Follows docs/store/screenshots-1.1.md: painting at the back, the interface
card in the middle, headline and subline in the top quarter. Writes
docs/store/screenshots-1.1/<device>/<NN-name>.png (RGB, no alpha), one
contact sheet per device, and prints the brief's checks: size and format,
contrast, fit, and what the card's shadow spills into the figure zone.

Pillow without libraqm ignores the fonts' kerning, which lives in GPOS, so
the text is set glyph by glyph with pair kerning read through fontTools.
The line boxes follow CSS: each line is font-size x line-height tall and the
glyphs sit in it with half-leading, so the numbers in the brief's layout
table mean what they would in a browser.
"""

from pathlib import Path

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
BACKGROUNDS = ROOT / "docs" / "design" / "store-backgrounds" / "export"
CARDS = HERE / "cards"
HEADLINE_FONT = ROOT / "assets" / "fonts" / "IBMPlexSansCondensed-SemiBold.ttf"
SUBLINE_FONT = ROOT / "assets" / "fonts" / "IBMPlexSans-Variable.ttf"

CREAM = (0xE8, 0xE1, 0xCE)
GREY = (0xAC, 0xBB, 0xC1)
BORDER = (0x67, 0x7A, 0x83)

LAYOUT = {
    "iphone": dict(
        canvas=(1320, 2868),
        box=(80, 150, 1160),
        headline=(116, 1.05),
        gap=30,
        subline=(48, 1.3),
        text_end=631,
        card=(80, 803, 1160, 975),
    ),
    "ipad": dict(
        canvas=(2064, 2752),
        box=(232, 150, 1600),
        headline=(124, 1.05),
        gap=32,
        subline=(52, 1.3),
        text_end=605,
        card=(412, 771, 1240, 936),
    ),
}

SHOTS = [
    ("01-camp-dusk", "Put your phone down. / Your squad sets out.",
     "Start a timer. They explore while you work."),
    ("02-mine-gallery", "Real focus. / Real rewards.",
     "Every run brings home credits and alloy. Some bring gear."),
    ("03-path-out", "Five minutes / is enough to start.",
     "Send a five-minute scout when a full session is too much."),
    ("04-outpost", "Your hours / build an outpost.",
     "Camp grows at 5, 15, 40 and 100 hours of focus."),
    ("05-hourglass", "Lock your phone. / They do the rest.",
     "They bring home more when you don't check on them."),
    ("06-night-camp", "No streaks. / Nothing to lose.",
     "Miss a day and nothing is taken away."),
    ("07-rain", "Focus to rain / or a campfire.",
     "Optional rain and campfire sounds while they're out."),
    ("08-rest", "Work in rounds. / Rest for real.",
     "Take a break between runs, then send them again."),
]
# For an A/B test of shot 01 only: same background, card and subline.
ALT = ("01-camp-dusk", "01-camp-dusk-alt", "Make focus / an adventure.",
       "Start a timer. They explore while you work.")

SHADOW_OPACITY = 0.45
SHADOW_BLUR = 40  # CSS blur radius; a Gaussian with sigma of half of it
SHADOW_DROP = 16
MIN_CONTRAST = 4.5


class Face:
    """One font at one size, with the advances and pair kerning of its
    default instance, set the way a shaping engine would set plain text."""

    def __init__(self, path: Path, size: int):
        self.pil = ImageFont.truetype(str(path), size)
        tt = TTFont(str(path))
        self.scale = size / tt["head"].unitsPerEm
        self.cmap = tt.getBestCmap()
        self.hmtx = tt["hmtx"].metrics
        self.kern = _pair_kerning(tt)
        self.ascent, self.descent = self.pil.getmetrics()

    def positions(self, text: str) -> tuple[list[tuple[str, float]], float]:
        x, out, prev = 0.0, [], None
        for ch in text:
            glyph = self.cmap.get(ord(ch))
            if glyph is None:
                raise ValueError(f"no glyph for {ch!r}")
            if prev is not None:
                x += self.kern(prev, glyph) * self.scale
            out.append((ch, x))
            x += self.hmtx[glyph][0] * self.scale
            prev = glyph
        return out, x

    def width(self, text: str) -> float:
        return self.positions(text)[1]


def _pair_kerning(tt: TTFont):
    """A function (left, right) -> x-advance adjustment in font units, from
    the GPOS pair-adjustment lookups behind the 'kern' feature."""
    if "GPOS" not in tt:
        return lambda a, b: 0
    table = tt["GPOS"].table
    indices = set()
    for rec in table.FeatureList.FeatureRecord:
        if rec.FeatureTag == "kern":
            indices.update(rec.Feature.LookupListIndex)
    subtables = []
    for i in sorted(indices):
        lookup = table.LookupList.Lookup[i]
        for st in lookup.SubTable:
            if lookup.LookupType == 9:
                if st.ExtensionLookupType != 2:
                    continue
                st = st.ExtSubTable
            elif lookup.LookupType != 2:
                continue
            subtables.append(st)

    cache: dict[tuple[str, str], int] = {}

    def advance(record) -> int:
        return (getattr(record, "XAdvance", None) or 0) if record else 0

    def kern(a: str, b: str) -> int:
        key = (a, b)
        if key in cache:
            return cache[key]
        value = 0
        for st in subtables:
            coverage = st.Coverage.glyphs
            if a not in coverage:
                continue
            if st.Format == 1:
                pairs = st.PairSet[coverage.index(a)].PairValueRecord
                hit = next((p for p in pairs if p.SecondGlyph == b), None)
                if hit is None:
                    continue
                value = advance(hit.Value1)
                break
            if st.Format == 2:
                c1 = st.ClassDef1.classDefs.get(a, 0)
                c2 = st.ClassDef2.classDefs.get(b, 0)
                value = advance(st.Class1Record[c1].Class2Record[c2].Value1)
                break  # a covered pair-class subtable decides the pair
        cache[key] = value
        return value

    return kern


def wrap(face: Face, text: str, width: float) -> list[str]:
    """One line if it fits. Otherwise two lines broken at the word boundary
    that makes them closest in width, so no word is left on its own; more
    than two only if no two-line break fits, which the checks then report."""
    if face.width(text) <= width:
        return [text]
    words = text.split()
    splits = [(" ".join(words[:i]), " ".join(words[i:]))
              for i in range(1, len(words))]
    fitting = [s for s in splits if max(map(face.width, s)) <= width]
    if fitting:
        return list(min(fitting, key=lambda s: max(map(face.width, s))))
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}" if line else word
        if line and face.width(trial) > width:
            lines.append(line)
            line = word
        else:
            line = trial
    return lines + [line]


def set_block(mask: Image.Image, face: Face, lines: list[str], left: int,
              width: int, top: float, line_height: float) -> float:
    """Draws centred lines into mask; returns the bottom of the block."""
    draw = ImageDraw.Draw(mask)
    half_leading = (line_height - (face.ascent + face.descent)) / 2
    for i, line in enumerate(lines):
        baseline = top + i * line_height + half_leading + face.ascent
        glyphs, total = face.positions(line)
        x0 = left + (width - total) / 2
        for ch, x in glyphs:
            draw.text((round(x0 + x), round(baseline)), ch, font=face.pil,
                      fill=255, anchor="ls")
    return top + len(lines) * line_height


def luminance(rgb: np.ndarray) -> np.ndarray:
    c = rgb.astype(np.float64) / 255
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return c @ np.array([0.2126, 0.7152, 0.0722])


def contrast(colour, background: Image.Image, rect) -> float:
    region = np.asarray(background.crop(rect)).reshape(-1, 3)
    lb = float(np.percentile(luminance(region), 99))
    lt = float(luminance(np.array([colour]))[0])
    return (lt + 0.05) / (lb + 0.05)


def compose(device: str, bg_name: str, out_name: str, headline: str,
            subline: str, faces) -> dict:
    spec = LAYOUT[device]
    head_face, sub_face = faces
    cw, ch = spec["canvas"]
    background = Image.open(BACKGROUNDS / device / f"{bg_name}.jpg").convert("RGB")
    card = Image.open(CARDS / device / f"{bg_name}.png").convert("RGB")
    left, top, box_w = spec["box"]
    x, y, w, h = spec["card"]
    problems = []
    if background.size != (cw, ch):
        problems.append(f"background is {background.size}, not {(cw, ch)}")
    if card.size != (w, h):
        problems.append(f"card is {card.size}, not {(w, h)}")

    canvas = background.copy()

    # Shadow under the card and its border, then the card, then the border.
    shadow = Image.new("L", (cw, ch), 0)
    ImageDraw.Draw(shadow).rectangle(
        (x - 2, y - 2 + SHADOW_DROP, x + w + 1, y + h + 1 + SHADOW_DROP), fill=255)
    shadow = shadow.filter(ImageFilter.GaussianBlur(SHADOW_BLUR / 2))
    shadow = shadow.point(lambda v: round(v * SHADOW_OPACITY))
    canvas.paste((0, 0, 0), (0, 0), shadow)
    canvas.paste(card, (x, y))
    ImageDraw.Draw(canvas).rectangle(
        (x - 2, y - 2, x + w + 1, y + h + 1), outline=BORDER, width=2)

    # Text.
    hsize, hlh = spec["headline"]
    ssize, slh = spec["subline"]
    head_lines = [part.strip() for part in headline.split("/")]
    sub_lines = wrap(sub_face, subline, box_w)
    head_mask = Image.new("L", (cw, ch), 0)
    sub_mask = Image.new("L", (cw, ch), 0)
    head_bottom = set_block(head_mask, head_face, head_lines, left, box_w,
                            top, hsize * hlh)
    sub_bottom = set_block(sub_mask, sub_face, sub_lines, left, box_w,
                           head_bottom + spec["gap"], ssize * slh)
    canvas.paste(CREAM, (0, 0), head_mask)
    canvas.paste(GREY, (0, 0), sub_mask)

    # Fit.
    head_ink, sub_ink = head_mask.getbbox(), sub_mask.getbbox()
    if len(head_lines) > 2:
        problems.append(f"headline has {len(head_lines)} lines")
    if len(sub_lines) > 2:
        problems.append(f"subline wraps to {len(sub_lines)} lines")
    for label, face, lines in (("headline", head_face, head_lines),
                               ("subline", sub_face, sub_lines)):
        for line in lines:
            if face.width(line) > box_w:
                problems.append(f"{label} line wider than the box: {line!r}")
    for label, ink, bottom in (("headline", head_ink, head_bottom),
                               ("subline", sub_ink, sub_bottom)):
        if ink[0] < left or ink[2] > left + box_w or ink[1] < top:
            problems.append(f"{label} ink {ink} outside the text box")
        if ink[3] > spec["text_end"] or bottom > spec["text_end"]:
            problems.append(f"{label} ends at {max(ink[3], bottom):.0f}, "
                            f"below {spec['text_end']}")
    placed = canvas.crop((x, y, x + w, y + h))
    if ImageChops.difference(placed, card).getbbox() is not None:
        problems.append("card pixels differ from the card file")

    # Contrast, on the painting inside each line's ink rectangle.
    head_c = contrast(CREAM, background, head_ink)
    sub_c = contrast(GREY, background, sub_ink)
    for label, value in (("headline", head_c), ("subline", sub_c)):
        if value < MIN_CONTRAST:
            problems.append(f"{label} contrast {value:.1f}:1 is under 4.5:1")

    # What the shadow puts over the figure zone (62-95% high, centre 55%).
    zx0, zx1 = round(cw * 0.225), round(cw * 0.775)
    zy0, zy1 = round(ch * 0.62), round(ch * 0.95)
    zone = np.asarray(shadow.crop((zx0, zy0, zx1, zy1)))
    darkened = zone > 2  # more than 1% darkening
    spill = int(darkened.any(axis=1).sum())

    out = HERE / device / f"{out_name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, optimize=True)

    saved = Image.open(out)
    if saved.size != (cw, ch) or saved.mode != "RGB":
        problems.append(f"saved as {saved.size} {saved.mode}")

    return dict(name=out_name, path=out, head=head_c, sub=sub_c,
                head_lines=len(head_lines), sub_lines=len(sub_lines),
                text_bottom=max(head_ink[3], sub_ink[3], sub_bottom),
                spill=spill, spill_max=int(zone.max()) / 255,
                problems=problems)


def contact_sheet(device: str, results: dict[str, dict], height: int = 300,
                  gap: int = 24) -> Path:
    cw, ch = LAYOUT[device]["canvas"]
    tw = round(cw * height / ch)
    slots = [name for name, _, _ in SHOTS] + [ALT[1]]
    label_h = 34
    sheet_w = gap + len(slots) * (tw + gap) + gap  # extra gap before the alt
    sheet = Image.new("RGB", (sheet_w, gap + height + label_h + gap), (18, 20, 22))
    draw = ImageDraw.Draw(sheet)
    label = ImageFont.truetype(str(SUBLINE_FONT), 18)
    x = gap
    for i, name in enumerate(slots):
        if name == ALT[1]:
            x += gap
        if name in results:
            thumb = Image.open(results[name]["path"]).resize(
                (tw, height), Image.LANCZOS)
            sheet.paste(thumb, (x, gap))
        else:
            draw.rectangle((x, gap, x + tw - 1, gap + height - 1),
                           outline=(70, 76, 80), width=2)
            draw.text((x + tw / 2, gap + height / 2), "no card", font=label,
                      fill=(120, 128, 132), anchor="mm")
        text = "01 alt" if name == ALT[1] else name[:2]
        draw.text((x + tw / 2, gap + height + 8), text, font=label,
                  fill=(150, 158, 162), anchor="mt")
        x += tw + gap
    out = HERE / f"contact-{device}.png"
    sheet.save(out)
    return out


def main() -> None:
    failures = 0
    for device, spec in LAYOUT.items():
        faces = (Face(HEADLINE_FONT, spec["headline"][0]),
                 Face(SUBLINE_FONT, spec["subline"][0]))
        jobs = [(name, name, head, sub) for name, head, sub in SHOTS] + [ALT]
        results = {}
        print(f"\n{device}  {spec['canvas'][0]} x {spec['canvas'][1]}")
        for bg, out, head, sub in jobs:
            if not (CARDS / device / f"{bg}.png").exists():
                print(f"  {out:<20} skipped: no card")
                continue
            r = compose(device, bg, out, head, sub, faces)
            results[out] = r
            status = "ok" if not r["problems"] else "FAIL"
            failures += bool(r["problems"])
            print(f"  {out:<20} {status:<4} headline {r['head']:5.1f}:1  "
                  f"subline {r['sub']:5.1f}:1  lines {r['head_lines']}+"
                  f"{r['sub_lines']}  text ends y={r['text_bottom']:.0f}  "
                  f"shadow into figure zone {r['spill']} px "
                  f"(max {r['spill_max']:.0%})")
            for p in r["problems"]:
                print(f"      - {p}")
        print(f"  contact sheet: {contact_sheet(device, results).relative_to(ROOT)}")
    if failures:
        raise SystemExit(f"{failures} screenshot(s) failed a check")


if __name__ == "__main__":
    main()
