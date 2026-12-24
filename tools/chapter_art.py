"""Cut the story chapter pictures to size for the game.

    python tools/chapter_art.py <folder with the drawings>

Reads <id>.png for every id below that the folder holds (one redrawn picture is
enough), cuts it to 16:9 about the middle, scales it to 1280 x 720 and writes
assets/ui/chapters/<id>.webp, and each file's SHA-256 into the table of
assets/ui/chapters/README.md. If anything is wrong with one of them, nothing is
written. Look at every picture again after a run: the test only knows that a file is
the one the README names.
"""

import hashlib
import io
import re
import sys
from pathlib import Path

from PIL import Image

IDS = ("arrival", "trusted", "approx", "silk", "bearer", "breeder", "wild", "export")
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
    names = [name for name in IDS if (source / f"{name}.png").is_file()]
    if not names:
        sys.exit(f"{source} holds none of " + ", ".join(f"{name}.png" for name in IDS))
    made: dict[str, bytes] = {}
    for name in names:
        with Image.open(source / f"{name}.png") as drawn:
            small = cut(drawn)
        data = io.BytesIO()
        small.save(data, "WEBP", quality=QUALITY, method=6)
        raw = data.getvalue()
        if len(raw) > MOST_BYTES:
            sys.exit(f"{name}: {len(raw)} bytes, at most {MOST_BYTES}; nothing written")
        digest = hashlib.sha256(raw).hexdigest()
        text, found = re.subn(
            rf"(\| `{name}\.webp` \|[^\n]*\| `)[0-9a-f-]*(` \|)", rf"\g<1>{digest}\g<2>", text)
        if found != 1:
            sys.exit(f"{name}: no row in {readme}; nothing written")
        made[name] = raw
        print(name, len(raw), digest[:12])
    for name, raw in made.items():
        (OUT / f"{name}.webp").write_bytes(raw)
    readme.write_text(text, encoding="utf-8", newline="\n")
    left = [name for name in IDS if name not in made]
    if left:
        print("left as they were:", ", ".join(left))


if __name__ == "__main__":
    main()
