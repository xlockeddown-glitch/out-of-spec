"""Builds the singing cave's two sounds with python tools/soundgen/build_cave_sounds.py.

The tools and the writer are build_farm_sounds.py's: sums and seeded noise, so there is
nothing to license. Every number is [PLACEHOLDER].
"""
import numpy as np

import build_farm_sounds as kit
from build_farm_sounds import band, clock


def chime():
    """One crystal, tapped with a spoon: four thin partials that go out one after another."""
    t = clock(1.6)
    out = np.zeros(t.size)
    for ratio, loud, last in [(1.0, 1.0, 0.5), (2.01, 0.45, 0.3), (2.76, 0.3, 0.18), (5.4, 0.16, 0.07)]:
        out += loud * np.sin(2 * np.pi * 587.3 * ratio * t) * np.exp(-t / last)
    return out * np.clip(t / 0.004, 0, 1)


def hum():
    """The cave with nobody in it: a low G and its fifth, breathing slowly, and a little air."""
    long = 12.0
    t = clock(long)
    out = 0.1 * band(long, 90, 300)
    for pitch, loud, breaths in [(98.0, 1.0, 1), (147.0, 0.45, 2), (196.0, 0.4, 3), (392.0, 0.08, 2)]:
        pitch = np.round(pitch * long) / long  # whole turns, so the loop has no click
        out += 0.4 * loud * np.sin(2 * np.pi * pitch * t) * (0.7 + 0.3 * np.sin(2 * np.pi * breaths * t / long))
    return out


LOOPS = [hum]
SOUNDS = [chime, hum]

if __name__ == "__main__":
    kit.write(SOUNDS, LOOPS, "cave", 4620)
