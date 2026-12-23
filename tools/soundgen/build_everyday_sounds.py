"""Builds the everyday sounds with python tools/soundgen/build_everyday_sounds.py.

Planting, harvesting, selling, and a panel opening or closing. Made and written the same way
as the farm's sounds: from sums and seeded noise, so there is nothing to license.
Every number is [PLACEHOLDER].
"""
import numpy as np

from build_farm_sounds import band, bump, clock, clunk, tone, write


def plant():
    """A soft bloop, then a pat of soil."""
    t = clock(0.32)
    bloop = tone(190 + 230 * np.clip(t / 0.12, 0, 1) ** 2) * bump(t, 0.0, 0.14, 0.2)
    pat = 0.6 * band(0.32, 180, 900) * bump(t, 0.15, 0.13, 0.12) + 0.35 * clunk(t, 0.15) * bump(t, 0.15, 0.16, 0.05)
    return bloop + pat


def harvest():
    """A pop, then leaves rustle."""
    t = clock(0.38)
    pop = tone(320 + 620 * np.clip(t / 0.05, 0, 1)) * bump(t, 0.0, 0.07, 0.12)
    flutter = 0.55 + 0.45 * np.sin(2 * np.pi * 31 * t)
    return pop + 0.55 * band(0.38, 2000, 5500) * flutter * bump(t, 0.07, 0.29, 0.3)


def sell():
    """Ka-chunk: a light catch, then the drawer lands."""
    t = clock(0.34)
    ka = 0.6 * band(0.34, 1800, 4200) * bump(t, 0.0, 0.045, 0.1) + 0.3 * tone(np.full(t.size, 1250.0)) * bump(t, 0.0, 0.04, 0.1)
    chunk = 0.9 * band(0.34, 350, 1800) * bump(t, 0.1, 0.1, 0.05) + tone(np.full(t.size, 150.0), 0.25) * bump(t, 0.1, 0.18, 0.04)
    return ka + chunk


def panel_open():
    """A soft "tk"."""
    t = clock(0.09)
    out = 0.8 * band(0.09, 2500, 5200) * bump(t, 0.0, 0.02, 0.15)
    return out + band(0.09, 1300, 2800) * bump(t, 0.032, 0.035, 0.1)


def panel_close():
    """A soft "tok"."""
    t = clock(0.14)
    out = tone(470 - 130 * np.clip(t / 0.08, 0, 1)) * bump(t, 0.0, 0.11, 0.04)
    return out + 0.25 * band(0.14, 900, 2200) * bump(t, 0.0, 0.025, 0.1)


SOUNDS = [plant, harvest, sell, panel_open, panel_close]


if __name__ == "__main__":
    write(SOUNDS, [], "everyday", 4710)
