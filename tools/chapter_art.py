"""Cut the story chapter pictures to size for the game.

    python tools/chapter_art.py <folder with the drawings>

Reads <id>.png for every id below, cuts it to 16:9 about the middle, scales it to
1280 x 720 and writes assets/ui/chapters/<id>.webp. Then it writes each file's
SHA-256 into the table of assets/ui/chapters/README.md. Look at every picture again
after a run: the test only knows that a file is the one the README names.
"""

import hashlib
import io
import re
import sys
from pathlib import Path

from PIL import Image

IDS = ("arrival", "trusted", "approx", "silk", "export")
SIZE = (1280, 720)
QUALITY = 90
MOST_BYTES = 400_000
OUT = Path(__file__).resolve().parent.parent / "assets" / "ui" / "chapters"


def cut(picture: Image.Image) -> Image.Image:
    wide, high = picture.size
    want = SIZE[0] / SIZE[1]
    if wide / high > want:
        keep = round(high * want)
        left = (wide - keep) // 2
        box = (left, 0, left + keep, high)
    else:
        keep = round(wide / want)
        top = (high - keep) // 2
        box = (0, top, wide, top + keep)
    return picture.convert("RGB").crop(box).resize(SIZE, Image.LANCZOS)


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    source = Path(sys.argv[1])
    readme = OUT / "README.md"
    text = readme.read_text(encoding="utf-8")
    for name in IDS:
        with Image.open(source / f"{name}.png") as drawn:
            small = cut(drawn)
        data = io.BytesIO()
        small.save(data, "WEBP", quality=QUALITY, method=6)
        raw = data.getvalue()
        if len(raw) > MOST_BYTES:
            sys.exit(f"{name}: {len(raw)} bytes, at most {MOST_BYTES}")
        (OUT / f"{name}.webp").write_bytes(raw)
        digest = hashlib.sha256(raw).hexdigest()
        text, found = re.subn(
            rf"(\| `{name}\.webp` \|[^\n]*\| `)[0-9a-f-]*(` \|)", rf"\g<1>{digest}\g<2>", text)
        if found != 1:
            sys.exit(f"{name}: no row in {readme}")
        print(name, len(raw), digest[:12])
    readme.write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
