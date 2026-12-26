"""Small noises for the side quests. Keep the seeds in order. Mix by ear [PLACEHOLDER]."""
import numpy as np

from build_farm_sounds import band, bump, clock, clunk, drop, tone, write
from build_place_sounds import creak


def giggle() -> np.ndarray:
    t = clock(0.46)
    voice = tone(440 + 86 * np.sin(34 * t) - 150 * t, 0.26)
    return (voice + 0.22 * band(0.46, 500, 1300)) * (bump(t, 0, 0.18, 0.31) + bump(t, 0.18, 0.27, 0.25))


def slide() -> np.ndarray:
    # Both rides must fit the fade as the walker leaves.
    t = clock(0.10)
    glide = tone(545 - 392 * np.sin(16 * t))
    return (glide + 0.44 * band(0.10, 430, 940)) * bump(t, 0, 0.10, 0.27)


def crowbar() -> np.ndarray:
    t = clock(0.43)
    grit = band(0.43, 200, 860) * bump(t, 0.08, 0.34)
    return creak(0.43, [182, 286], 28) + grit + 0.5 * clunk(t, 0.23)


def breath() -> np.ndarray:
    t = clock(0.82)
    return (band(0.82, 240, 620) + 0.07 * tone(215 - 80 * t)) * bump(t, 0, 0.82, 0.4)


def crank() -> np.ndarray:
    t = clock(0.42)
    return creak(0.42, [241, 355], 16) + 0.36 * clunk(t, 0.27)


def snow_off() -> np.ndarray:
    t = clock(0.71)
    # Let the handle turn before the roof lets go.
    return band(0.71, 390, 1300) * bump(t, 0.2, 0.5, 0.4) + 0.32 * clunk(t, 0.51)


def thunder() -> np.ndarray:
    t = clock(0.63)
    roll = band(0.63, 78, 210) + 0.23 * tone(123 - 68 * t, 0.27)
    return roll * (bump(t, 0, 0.36) + 0.65 * bump(t, 0.17, 0.45))


def bleat() -> np.ndarray:
    t = clock(0.51)
    wobble = np.sin(52 * t)
    return tone(320 + 29 * wobble - 194 * t, 0.84) * (1 + 0.24 * wobble) * bump(t, 0, 0.5, 0.29)


def cups() -> np.ndarray:
    t = clock(0.42)
    out = band(0.42, 310, 950) * bump(t, 0, 0.39, 0.43)
    for at in (0.02, 0.14, 0.23):
        out += 0.44 * tone(435 - 140 * t, 0.12) * bump(t, at, 0.13)
    return out


def peas() -> np.ndarray:
    t = clock(0.38)
    out = np.zeros_like(t)
    for i in range(10):
        out += tone(270 + 43 * (i * 7 % 5) - 190 * t) * bump(t, i * 0.028, 0.091)
    return out


def drum() -> np.ndarray:
    t = clock(0.10)
    return creak(0.10, [135, 198, 243], 38) + 0.45 * clunk(t, 0.01)


def pour() -> np.ndarray:
    out = band(0.4, 380, 990) * bump(clock(0.4), 0, 0.36, 0.25)
    for i in range(6):
        drop(out, 0.02 + i * 0.04, 395 + 53 * i, 0.42, 38)
    return out


if __name__ == "__main__":
    write([giggle, slide, crowbar, breath, crank, snow_off, thunder, bleat, cups, peas, drum, pour], [], "quest", 4900)
