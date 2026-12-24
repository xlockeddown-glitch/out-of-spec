"""Builds Burrow End's five sounds with python tools/soundgen/build_burrow_sounds.py.

The tools and the writer are build_farm_sounds.py's: sums and seeded noise, so there is
nothing to license. Every number is [PLACEHOLDER].
"""
import numpy as np

import build_farm_sounds as kit
from build_farm_sounds import band, bump, clock, clunk, drop


def room():
    """Warm, still air over deep soil: low and even, with no hum and no tune in it."""
    t = clock(10.0)
    breath = 0.92 + 0.08 * np.sin(2 * np.pi * t / 10.0)  # one whole turn, so the loop has no click
    return band(10.0, 90, 380) * breath + 0.25 * band(10.0, 300, 900)


def stove():
    """A few faint ticks of warm metal, no two the same time apart."""
    out = 0.02 * band(12.0, 120, 420)
    for at, pitch, loud in [(0.9, 2100, 0.7), (2.6, 1720, 0.45), (3.1, 2380, 0.3), (5.8, 1900, 0.8), (7.9, 2250, 0.4), (10.4, 1640, 0.6)]:
        drop(out, at, pitch, loud, 85)
        drop(out, at + 0.004, 0.41 * pitch, 0.5 * loud, 60)
    return out


def trowel():
    """One short, dull push into soft bark."""
    t = clock(0.4)
    out = 0.9 * band(0.4, 160, 750) * bump(t, 0.0, 0.26, 0.3)
    return out + 0.3 * band(0.4, 500, 1500) * bump(t, 0.03, 0.2, 0.4) + 0.35 * clunk(t, 0.05)


def feet():
    """Many tiny feet on bark, near and far, coming and going once."""
    t = clock(2.4)
    out = np.zeros(t.size)
    for _ in range(150):
        at = kit.rng.triangular(0.05, 1.1, 2.3)
        loud = kit.rng.uniform(0.25, 1.0)
        x = np.maximum(t - at, 0)
        step = (t >= at) * np.minimum(x * 900, 1) * np.exp(-kit.rng.uniform(130, 220) * x)
        out += loud * step * np.sin(2 * np.pi * kit.rng.uniform(700, 1900) * x)
    return out + 0.12 * band(2.4, 600, 2000) * bump(t, 0.0, 2.35, 0.45)


def chair():
    """Wood taking weight in two short slips. A muted knock as the frame settles."""
    t = clock(0.57)
    out = 0.2 * clunk(t, 0.31)
    rub = band(0.57, 110, 470)
    for start, length, base in [(0.01, 0.23, 235), (0.19, 0.27, 172)]:
        x = (t - start) / length
        pitch = base * (1.13 - 0.32 * x + 0.03 * np.sin(39 * x) + 0.09 * rub)
        slip = 0.72 + 0.28 * np.sin(49 * x + 3 * np.sin(8 * x))
        out += bump(t, start, length, 0.23) * (slip * kit.tone(pitch, 0.52) + 0.46 * rub)
    return out


LOOPS = [room, stove]
SOUNDS = [room, stove, trowel, feet, chair]

if __name__ == "__main__":
    kit.write(SOUNDS, LOOPS, "burrow", 5160)
