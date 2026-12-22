"""Builds the dome's own sounds with python tools/soundgen/build_dome_sounds.py.

The dome also plays the farm's spool, stamp, phone and refusal. The tools and the writer
are build_farm_sounds.py's: sums and seeded noise, so there is nothing to license.
Every number is [PLACEHOLDER].
"""
import numpy as np

import build_farm_sounds as kit
from build_farm_sounds import band, bump, clock, clunk, drop, pluck


def airlock():
    """The latch, a breath of air, and the door settling in its seal."""
    t = clock(1.1)
    out = 0.8 * clunk(t, 0.0) + 0.5 * band(1.1, 900, 2600) * bump(t, 0.0, 0.05, 0.1)
    out += 0.5 * band(1.1, 1400, 5200) * bump(t, 0.03, 0.62, 0.12)
    return out + 0.75 * clunk(t, 0.62) + 0.25 * band(1.1, 200, 900) * bump(t, 0.62, 0.2, 0.08)


def loom():
    """Click-clack goes the shuttle, then two low threads ring."""
    t = clock(1.0)
    out = np.zeros(t.size)
    for at, pitch in [(0.0, 620.0), (0.13, 500.0)]:
        out += 0.5 * pluck(t, at, pitch, 45) + 0.35 * band(1.0, 900, 2800) * bump(t, at, 0.035, 0.1)
    return out + 0.4 * pluck(t, 0.27, 392.0, 6) + 0.35 * pluck(t, 0.36, 587.3, 6)


def kitchen():
    """Something lands in the pan and sizzles, then the lid goes on."""
    t = clock(1.4)
    out = 0.45 * band(1.4, 2200, 7000) * bump(t, 0.0, 1.0, 0.06)
    for _ in range(26):  # the fat spits
        drop(out, kit.rng.uniform(0.03, 0.8), kit.rng.uniform(1500, 3400), kit.rng.uniform(0.05, 0.22), 140)
    return out + 0.4 * pluck(t, 0.98, 1244.5, 13) + 0.3 * clunk(t, 0.98)


def air():
    """The dome breathes: a low, even draught with one slow swell a loop."""
    t = clock(8.0)
    swell = 0.85 + 0.15 * np.sin(2 * np.pi * t / 8.0)
    return band(8.0, 110, 420) * swell + 0.18 * band(8.0, 500, 1500) * (0.8 + 0.2 * np.sin(2 * np.pi * t / 4.0 + 2.0))


def rain():
    """One small cloud's worth of rain on a bench top."""
    out = 0.16 * band(6.0, 1400, 6000)
    for _ in range(210):
        drop(out, kit.rng.uniform(0, 6), kit.rng.uniform(700, 2300), kit.rng.uniform(0.05, 0.3), kit.rng.uniform(60, 130))
    return out


LOOPS = [air, rain]
SOUNDS = [airlock, loom, kitchen, air, rain]

if __name__ == "__main__":
    kit.write(SOUNDS, LOOPS, "dome", 4300)
