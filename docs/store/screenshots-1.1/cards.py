"""Cut the 1.1 screenshot interface cards out of the app renders.

    flutter test --run-skipped test/store_cards_test.dart --dart-define=STORE_DEVICE=iphone
    flutter test --run-skipped test/store_cards_test.dart --dart-define=STORE_DEVICE=ipad
    python docs/store/screenshots-1.1/cards.py

The test renders every scene at the card's exact width into
build/store_cards/<device>/. Scenes rendered at the card's height too (the
plan and the break, which need their real footer) are copied as they are.
The rest are tall screens, and WINDOWS gives the top of the card's window
in each, in pixels, picked so no panel is cut through.

Writes docs/store/screenshots-1.1/cards/<device>/<NN-name>.png, RGB with no
alpha, at 1160 x 975 (iPhone) or 1240 x 936 (iPad). See
docs/store/screenshots-1.1.md for where they go.
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "build" / "store_cards"
OUT = Path(__file__).resolve().parent / "cards"

CARD = {"iphone": (1160, 975), "ipad": (1240, 936)}

WINDOWS = {
    "iphone": {
        # The countdown, the intention and the return time, centred.
        "01-camp-dusk": 803,
        # The Epic find panel, whole.
        "02-mine-gallery": 512,
        # Camp from its title row: the guild, the outpost painting and its
        # caption. The project panel below doesn't fit as well.
        "04-outpost": 79,
        # INTEGRITY, "Leave it alone.", the hourglass and the first paragraph.
        "05-hourglass": 213,
        # THIS WEEK, its total and the days, down to Saturday.
        "06-night-camp": 1160,
    },
    "ipad": {
        "01-camp-dusk": 832,
        # The find and the next project, both whole.
        "02-mine-gallery": 263,
        # The outpost painting, its caption and the next project, whole.
        "04-outpost": 245,
        # The whole page, from its title bar.
        "05-hourglass": 24,
        # THIS WEEK through the tasks, short of "No intention set".
        "06-night-camp": 768,
    },
}

SHOTS = [
    "01-camp-dusk",
    "02-mine-gallery",
    "03-path-out",
    "04-outpost",
    "05-hourglass",
    "06-night-camp",
    "07-rain",
    "08-rest",
]


def main() -> None:
    for device, (w, h) in CARD.items():
        out = OUT / device
        out.mkdir(parents=True, exist_ok=True)
        for name in SHOTS:
            src = SOURCE / device / f"{name}.png"
            if not src.exists():
                print(f"skipped {name} ({device}): no render in {src.parent}")
                continue
            im = Image.open(src).convert("RGB")
            if im.width != w:
                raise SystemExit(f"{src} is {im.width} wide, expected {w}")
            if im.height == h:
                card = im
            else:
                top = WINDOWS[device][name]
                if top + h > im.height:
                    raise SystemExit(f"{name}: window runs off the render")
                card = im.crop((0, top, w, top + h))
            dest = out / f"{name}.png"
            card.save(dest, optimize=True)
            print(f"{dest.relative_to(ROOT)}: {card.width} x {card.height}")


if __name__ == "__main__":
    main()
