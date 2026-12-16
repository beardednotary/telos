"""Export the outpost tier paintings. Requires Pillow with WebP support, and
numpy.

Run from any directory: python docs/design/outpost-tiers/export.py

For each master in sources/ (tier-2.png to tier-5.png, 3:2, 1536 x 1024):
  assets/art/outpost/tier-<n>.webp   1290 x 860, WebP q86, like camp.webp

and preview.png here: tier 1 (camp.webp) to tier 5 side by side, cropped
the way the camp screen shows them, to check that the camp grows from one
viewpoint and reads as a bigger place at each step.

A busy painting can come out over the 240 KB budget at q86. Then the
quality steps down, at most to q80, and the line printed says which it got.
Nothing is written until a file fits.

Grading (../grade.py) is the camp's own: the paper is matched to the camp
painting and the warmth is capped at the camp's, so a tier with lit windows
or a forge doesn't come out warmer than the place it grew from. A missing
master is skipped and named; the app shows the tier 1 camp until it lands.
"""

import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
import grade  # noqa: E402

root = here.parents[2]
ASSETS = root / "assets" / "art" / "outpost"
CAMP = root / "assets" / "art" / "camp.webp"
SIZE = (1290, 860)
BUDGET = 240 * 1024  # camp.webp is 232 KB
QUALITIES = (86, 84, 82, 80)

# The camp screen shows a band about 2.4:1, at each tier's Alignment y:
# keep in step with focusY in lib/models/outpost_tier.dart.
BAND = 2.4
FOCUS_Y = {1: 0.15, 2: 0.15, 3: 0.15, 4: -0.1, 5: -0.1}


def graded(master: Image.Image) -> Image.Image:
    a = np.asarray(master.convert("RGB"), dtype=np.float64)
    out = grade.grade_array(a, warm_cap=grade.CAMP_WARM)
    return Image.fromarray(np.round(out).astype(np.uint8), "RGB")


def camp_band(image: Image.Image, tier: int, width: int = 640) -> Image.Image:
    w, h = image.size
    band = w / BAND
    top = (h - band) * (1 + FOCUS_Y[tier]) / 2
    return image.resize(
        (width, round(width / BAND)), Image.Resampling.LANCZOS,
        box=(0, top, w, top + band))


ASSETS.mkdir(parents=True, exist_ok=True)
with Image.open(CAMP) as opened:
    tiers = [opened.convert("RGB")]
missing = []
for n in range(2, 6):
    source = here / "sources" / f"tier-{n}.png"
    if not source.exists():
        missing.append(source.name)
        continue
    with Image.open(source) as opened:
        master = opened.convert("RGB")
    w, h = master.size
    if abs(w / h - 3 / 2) > 0.005:
        raise ValueError(f"Expected a 3:2 master: {source} is {w} x {h}")
    image = graded(master).resize(SIZE, Image.Resampling.LANCZOS)
    destination = ASSETS / f"tier-{n}.webp"
    for quality in QUALITIES:
        buffer = io.BytesIO()
        image.save(buffer, format="WEBP", quality=quality, method=6)
        if buffer.tell() <= BUDGET:
            break
    else:
        raise ValueError(
            f"Over the in-app art budget even at q{QUALITIES[-1]}: "
            f"{source.name} ({buffer.tell():,} bytes)")
    destination.write_bytes(buffer.getvalue())
    with Image.open(destination) as check:
        check.load()
        assert check.size == SIZE and check.format == "WEBP"
    size = destination.stat().st_size
    print(f"{destination.relative_to(root)}: {SIZE[0]} x {SIZE[1]}, q{quality}, {size:,} bytes")
    tiers.append(image)

bands = [camp_band(t, n) for n, t in enumerate(tiers, start=1)]
gap = 12
preview = Image.new(
    "RGB", (bands[0].width, sum(b.height for b in bands) + gap * (len(bands) - 1)),
    (0x12, 0x18, 0x1D))
y = 0
for b in bands:
    preview.paste(b, (0, y))
    y += b.height + gap
preview.save(here / "preview.png", optimize=True)
print(f"{(here / 'preview.png').relative_to(root)}: tiers 1 to {len(tiers)} as the camp screen crops them")
if missing:
    print("Not yet generated: " + ", ".join(missing))
