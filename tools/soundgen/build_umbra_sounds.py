"""The Umbra Society's noises. Keep the seeds in order. Mix by ear [PLACEHOLDER].

The breath on the ledge is quest_breath and the lamp switch is place_lever.
"""
import numpy as np

from build_farm_sounds import band, bump, clock, clunk, pluck, tone, write


def canvas() -> np.ndarray:
    """A loop: slack cloth that fills and slaps twice."""
    t = clock(4.0)
    swell = 0.18 + bump(t, 0.3, 1.1, 0.4) + 0.7 * bump(t, 2.2, 0.8, 0.3)
    flap = 0.55 + 0.45 * np.sin(2 * np.pi * 9 * t)
    return band(4.0, 180, 800) * swell * flap


def poncho() -> np.ndarray:
    t = clock(0.5)
    return band(0.5, 110, 520) * bump(t, 0, 0.46, 0.2) + 0.7 * clunk(t, 0.08)


def tick() -> np.ndarray:
    """A loop: two ticks a second."""
    t = clock(2.0)
    out = np.zeros_like(t)
    for i in range(4):
        out += band(2.0, 1800, 3600) * bump(t, 0.1 + 0.5 * i, 0.03, 0.1) * (1.0 if i % 2 == 0 else 0.7)
    return out


def scratch() -> np.ndarray:
    """A loop: a clockwork pen going over its paper."""
    t = clock(2.0)
    teeth = np.maximum(np.sin(2 * np.pi * 23 * t), 0)
    stroke = bump(t, 0.05, 0.75, 0.3) + bump(t, 1.0, 0.85, 0.3)
    return band(2.0, 900, 2600) * teeth * stroke


def now() -> np.ndarray:
    t = clock(0.24)
    return pluck(t, 0.0, 660.0, 22.0) + 0.3 * band(0.24, 1500, 3000) * bump(t, 0, 0.03, 0.1)


def hold() -> np.ndarray:
    """A loop: one low note. Both pitches fit the loop a whole number of times."""
    t = clock(4.0)
    return tone(np.full(t.size, 110.0), 0.2) + 0.3 * np.sin(2 * np.pi * 165 * t)


def clap() -> np.ndarray:
    t = clock(0.2)
    return band(0.2, 700, 2400) * bump(t, 0.0, 0.14, 0.04)


if __name__ == "__main__":
    write([canvas, poncho, tick, scratch, now, hold, clap], [canvas, tick, scratch, hold], "umbra", 5750)
