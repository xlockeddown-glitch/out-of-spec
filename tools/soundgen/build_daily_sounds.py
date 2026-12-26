"""Small daily sounds. Pitches, timing and mix are [PLACEHOLDER] until heard in play."""
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

from build_farm_sounds import OUT, band, bump, clock, tone, write


def chip() -> np.ndarray:
    t = clock(0.32)
    grit = band(0.32, 320, 1100)
    out = np.zeros_like(t)
    for at, pitch in [(0.0, 380), (0.11, 470)]:
        out += (0.62 * grit + tone(pitch - 90 * t, 0.25)) * bump(t, at, 0.19, 0.09)
    return out


def chirp() -> np.ndarray:
    t = clock(0.21)
    return tone(470 + 112 * np.sin(19 * t) - 75 * t, 0.18) * bump(t, 0, 0.21, 0.34)


def needle(t: np.ndarray) -> np.ndarray:
    return 0.56 * tone(720 - 4500 * t, 0.18) * bump(t, 0, 0.056)


def right() -> np.ndarray:
    t = clock(0.44)
    return (needle(t) + tone(440 + 0 * t, 0.10) * bump(t, 0.075, 0.20)
            + tone(587 + 0 * t, 0.12) * bump(t, 0.19, 0.25))


def wrong() -> np.ndarray:
    t = clock(0.32)
    return needle(t) + tone(294 - 42 * t, 0.14) * bump(t, 0.075, 0.245)


def build(folder: Path) -> None:
    write([chip, chirp, right, wrong], [], "daily", 7150, peak=0.52, folder=folder)


if __name__ == "__main__":
    if "--check" in sys.argv:
        with TemporaryDirectory() as first, TemporaryDirectory() as second:
            build(Path(first))
            build(Path(second))
            for file in Path(first).glob("*.wav"):
                if not file.read_bytes() == (Path(second) / file.name).read_bytes() == (OUT / file.name).read_bytes():
                    sys.exit(f"Different bytes for {file.name}")
    else:
        build(OUT)
