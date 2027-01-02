"""Builds the level-up sounds with python tools/soundgen/build_level_sounds.py.

A soft pop and a short chime for a new level, a fuller one for every tenth, and a very small
one beside a page or a mini-game. Made and written the same way as the farm's sounds: from
sums and seeded noise, so there is nothing to license. Every number is [PLACEHOLDER].
"""
import numpy as np

from build_farm_sounds import band, bump, clock, pluck, tone, write


def _pop(t, start, pitch):
    since = np.clip((t - start) / 0.06, 0, 1)
    return tone(pitch + pitch * 1.4 * since) * bump(t, start, 0.09, 0.12)


def up():
    """A little rush of air, a pop, then three notes up."""
    t = clock(1.25)
    out = 0.12 * band(1.25, 1400, 4200) * bump(t, 0.0, 0.3, 0.8) + 0.7 * _pop(t, 0.3, 330)
    for start, pitch in ((0.34, 784.0), (0.43, 988.0), (0.53, 1319.0)):
        out = out + 0.42 * pluck(t, start, pitch, 6.5)
    return out


def grand():
    """Three pops, and the notes climb further and ring longer."""
    t = clock(2.1)
    out = 0.12 * band(2.1, 1400, 4200) * bump(t, 0.0, 0.3, 0.8)
    for start, pitch in ((0.3, 330), (0.66, 392), (1.0, 440)):
        out = out + 0.55 * _pop(t, start, pitch)
    for start, pitch in ((0.34, 659.0), (0.46, 784.0), (0.58, 988.0), (0.72, 1319.0), (1.02, 1568.0), (1.04, 1319.0), (1.06, 988.0)):
        out = out + 0.36 * pluck(t, start, pitch, 4.2)
    return out


def soft():
    """Two small notes."""
    t = clock(0.6)
    return 0.5 * pluck(t, 0.0, 784.0, 8.0) + 0.5 * pluck(t, 0.09, 1175.0, 8.0)


SOUNDS = [up, grand, soft]


if __name__ == "__main__":
    write(SOUNDS, [], "level", 1245)
