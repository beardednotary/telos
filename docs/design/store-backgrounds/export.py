"""Export the store backgrounds and the in-app rest scene. Requires Pillow
with WebP support, and numpy.

Run from any directory: python docs/design/store-backgrounds/export.py

Reads generation.json. For each portrait master (3:4, at least 2160 x 2880):
  export/ipad/<id>.jpg    2064 x 2752, the whole frame (iPad 13")
  export/iphone/<id>.jpg  1320 x 2868, a full-height centre strip (iPhone 6.9")
and for the landscape rest scene (3:2):
  assets/art/rest.webp    1290 x 860, like camp.webp, for camp during a break

These are backgrounds only. The screenshots are composed over them in code,
with the headline and the real interface (see ../1.1-plan.md, phase 5).

Grading (../grade.py) skips the paper step: this set is keyed darker on
purpose, so its lightest tones are highlights, not paper, and stretching them
to the camp's paper would undo the dark key. The warmth cap still applies,
so a regenerated master cannot come out warmer than the camp.

Two checks stop the export rather than ship a bad frame:
  - the headline band (top 22%) must give cream text at least 4.5:1
    contrast against its lightest 1% of pixels, on both crops;
  - the rest scene must stay within the in-app art budget.
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
import grade  # noqa: E402

root = here.parents[2]
manifest = json.loads((here / "generation.json").read_text(encoding="utf-8"))

IPAD = (2064, 2752)
IPHONE = (1320, 2868)
REST = (1290, 860)
REST_ASSET = root / "assets" / "art" / "rest.webp"
REST_BUDGET = 240 * 1024  # camp.webp is 232 KB
JPEG_QUALITY = 90

# The headline sits in the top 22% (prompts.md, "Where things go").
HEADLINE_BAND = 0.22
CREAM = (0xE8, 0xE1, 0xCE)
MIN_CONTRAST = 4.5


def _luminance(rgb: np.ndarray) -> np.ndarray:
    c = rgb / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722


def headline_contrast(image: Image.Image) -> float:
    """Cream text against the lightest 1% of the headline band."""
    a = np.asarray(image, dtype=np.float64)
    band = a[: int(a.shape[0] * HEADLINE_BAND)]
    lightest = np.percentile(_luminance(band), 99)
    cream = _luminance(np.array(CREAM, dtype=np.float64))
    return (cream + 0.05) / (lightest + 0.05)


def graded(master: Image.Image) -> Image.Image:
    a = np.asarray(master.convert("RGB"), dtype=np.float64)
    out = grade.grade_array(a, warm_cap=grade.CAMP_WARM, paper=False)
    return Image.fromarray(np.round(out).astype(np.uint8), "RGB")


def centre_strip(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    """The full height, and as much width as [size]'s shape allows, centred."""
    w, h = image.size
    strip = h * size[0] / size[1]
    left = (w - strip) / 2
    return image.resize(
        size, Image.Resampling.LANCZOS, box=(left, 0, left + strip, h)
    )


def save_jpeg(image: Image.Image, destination: Path, size: tuple[int, int]):
    destination.parent.mkdir(parents=True, exist_ok=True)
    image.save(destination, format="JPEG", quality=JPEG_QUALITY,
               subsampling=0, optimize=True)
    with Image.open(destination) as check:
        assert check.size == size, destination
    contrast = headline_contrast(image)
    if contrast < MIN_CONTRAST:
        raise ValueError(
            f"Headline band too light for cream text: {destination} "
            f"({contrast:.1f}:1, needs {MIN_CONTRAST}:1)")
    kb = destination.stat().st_size // 1024
    print(f"{destination.relative_to(root)}: {size[0]} x {size[1]}, "
          f"{kb:,} KB, headline {contrast:.1f}:1")


for asset in manifest["assets"]:
    source = here / asset["path"]
    with Image.open(source) as opened:
        master = opened.convert("RGB")
    w, h = master.size

    if asset["layout"] == "portrait":
        if abs(w / h - 3 / 4) > 0.005 or w < IPAD[0]:
            raise ValueError(f"Expected a 3:4 master at least {IPAD[0]} wide: {source}")
        image = graded(master)
        save_jpeg(image.resize(IPAD, Image.Resampling.LANCZOS),
                  here / "export" / "ipad" / f"{asset['id']}.jpg", IPAD)
        save_jpeg(centre_strip(image, IPHONE),
                  here / "export" / "iphone" / f"{asset['id']}.jpg", IPHONE)

    elif asset["layout"] == "landscape":
        if abs(w / h - 3 / 2) > 0.005:
            raise ValueError(f"Expected a 3:2 master: {source}")
        image = graded(master).resize(REST, Image.Resampling.BICUBIC)
        image.save(REST_ASSET, format="WEBP", quality=86, method=6)
        with Image.open(REST_ASSET) as check:
            check.load()
            assert check.size == REST and check.format == "WEBP"
        size = REST_ASSET.stat().st_size
        if size > REST_BUDGET:
            raise ValueError(f"Over the in-app art budget: {REST_ASSET} ({size:,} bytes)")
        print(f"{REST_ASSET.relative_to(root)}: {REST[0]} x {REST[1]}, q86, {size:,} bytes")

    else:
        raise ValueError(f"Unknown layout {asset['layout']!r}: {source}")
