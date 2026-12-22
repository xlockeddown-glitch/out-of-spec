"""Builds the Quiet House's three loops with python tools/soundgen/build_house_sounds.py.

The tools and the writer are build_farm_sounds.py's: sums and seeded noise, so there is
nothing to license. Every number is [PLACEHOLDER].
"""
import numpy as np

import build_farm_sounds as kit
from build_farm_sounds import band, bump, clock, pluck, tone


def music():
    """Something soft that never quite gets to a tune: four slow chords, a few bars on top."""
    long, bar = 24.0, 6.0
    t = clock(long)
    out = np.zeros(t.size)
    chords = [(196.0, 246.9, 293.7), (174.6, 220.0, 261.6), (164.8, 196.0, 246.9), (174.6, 220.0, 293.7)]
    for number, chord in enumerate(chords):
        x = (t - number * bar) % long  # a chord rings on into the next, and the last into the first
        swell = np.clip(x / 2.0, 0, 1) * np.clip((8.0 - x) / 3.0, 0, 1)
        for pitch in chord:
            pitch = np.round(pitch * long) / long  # whole turns, so the loop has no click
            out += 0.16 * swell * tone(np.full(t.size, pitch), 0.04)
    for at, pitch in [(1.0, 587.3), (2.5, 493.9), (4.0, 784.0), (7.0, 523.3), (8.5, 440.0), (13.0, 493.9), (14.5, 392.0), (16.0, 659.3), (19.0, 587.3), (20.5, 523.3)]:
        out += 0.2 * pluck(t, at, pitch, 1.9)
    return out


def fan():
    """The scrubber with all the power it can use: an even breath with a low hum in it."""
    t = clock(8.0)
    return band(8.0, 140, 700) + 0.12 * tone(np.full(t.size, 98.0), 0.2) * (0.8 + 0.2 * np.sin(2 * np.pi * t / 4.0))


def storm():
    """Wind over the roof, heard from under it. Nothing cracks and nothing howls."""
    t = clock(16.0)
    out = 0.35 * band(16.0, 70, 260)
    for at, length in [(0.5, 6.0), (5.0, 5.5), (9.5, 6.0)]:
        out += 0.6 * band(16.0, 110, 480) * bump(t, at, length, 0.45)
    return out


LOOPS = [music, fan, storm]
SOUNDS = [music, fan, storm]

if __name__ == "__main__":
    kit.write(SOUNDS, LOOPS, "house", 4400)
