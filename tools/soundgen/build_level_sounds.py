"""Builds the level-up sounds with python tools/soundgen/build_level_sounds.py.

A soft pop and a short chime for a new level, a fuller one for every tenth, and a very small
one beside a page or a mini-game. Made and written the same way as the farm's sounds: from
sums, so there is nothing to license. Every number is [PLACEHOLDER].
"""
import numpy as np

from build_farm_sounds import bump, clock, pluck, tone, write


def _pop(t, start, pitch):
    since = np.clip((t - start) / 0.06, 0, 1)
    return tone(pitch + pitch * 1.4 * since) * bump(t, start, 0.09, 0.12)


def _closing(t):
    """Fades the last moment out, so that a ringing note does not end in a click."""
    return np.clip((t[-1] - t) / 0.14, 0, 1) ** 1.5


def up():
    """A pop as the firework opens, and three notes up."""
    t = clock(0.48)
    out = 0.7 * _pop(t, 0.0, 330)
    for start, pitch in ((0.03, 784.0), (0.1, 988.0), (0.17, 1319.0)):
        out = out + 0.42 * pluck(t, start, pitch, 6.5)
    return out * _closing(t)


def grand():
    """A deeper pop, five quick notes that climb further, and a full chord."""
    t = clock(0.49)
    out = 0.7 * _pop(t, 0.0, 294)
    for start, pitch in ((0.02, 659.0), (0.07, 784.0), (0.12, 988.0), (0.17, 1319.0), (0.22, 1568.0), (0.225, 1319.0), (0.23, 988.0)):
        out = out + 0.36 * pluck(t, start, pitch, 4.2)
    return out * _closing(t)


def soft():
    """Two small notes."""
    t = clock(0.45)
    return (0.5 * pluck(t, 0.0, 784.0, 8.0) + 0.5 * pluck(t, 0.09, 1175.0, 8.0)) * _closing(t)


SOUNDS = [up, grand, soft]


if __name__ == "__main__":
    write(SOUNDS, [], "level", 1245)
