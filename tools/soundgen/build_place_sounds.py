"""Builds the sounds of the caves and the moons with python tools/soundgen/build_place_sounds.py.

The rover zones play the backgrounds under the rover's own sounds; the moons and the crawlspaces
also play the farm's phone and refusal. The tools and the writer are build_farm_sounds.py's: sums
and seeded noise, so there is nothing to license. Every number is [PLACEHOLDER].

A background must have no click where it starts again: its noise comes from band(), every slow
swell fits its length a whole number of times, and lay() wraps what runs past its end.
"""
import numpy as np

import build_farm_sounds as kit
from build_farm_sounds import RATE, band, bump, clock, clunk, drop, pluck


def swell(t, turns, start=0.0):
    """0 to 1 and back, a whole number of times over the length of t."""
    return 0.5 + 0.5 * np.sin(2 * np.pi * turns * t / (t.size / RATE) + start)


def lay(out, start, event):
    """Adds an event, wrapped past the end so that a background has no seam."""
    out[(int(start * RATE) + np.arange(event.size)) % out.size] += event


def creak(seconds, pitches, teeth):
    """Something heavy under load: it sticks and slips, faster and then slower."""
    t = clock(seconds)
    turn = np.cumsum(teeth * (0.55 + 0.45 * np.sin(np.pi * t / seconds))) / RATE
    slip = np.exp(-7.0 * (turn % 1.0)) * np.minimum((turn % 1.0) * 12, 1)
    body = sum(np.sin(2 * np.pi * pitch * (1 + 0.05 * t / seconds) * t + i) / (1 + 0.5 * i) for i, pitch in enumerate(pitches))
    return slip * body * bump(t, 0.0, seconds, 0.35)


def groan(seconds, low, high):
    """Ice taking the strain: a long low note that sinks."""
    t = clock(seconds)
    pitch = high + (low - high) * (t / seconds) ** 0.6 + 2.5 * np.sin(2 * np.pi * 2.1 * t)
    return kit.tone(pitch, 0.45) * bump(t, 0.0, seconds, 0.3)


# --- The zones -----------------------------------------------------------------------

def rumble():
    """Lava Tubes: a low rumble, and far off the rock ticks as it cools."""
    t = clock(10.0)
    out = 0.6 * band(10.0, 75, 190) * (0.7 + 0.3 * swell(t, 1)) + 0.5 * band(10.0, 180, 480) * (0.6 + 0.4 * swell(t, 2, 1.0))
    for start, pitch, loud in [(1.3, 1480, 0.16), (1.52, 1410, 0.09), (4.6, 1720, 0.12), (7.1, 1330, 0.17), (7.24, 1290, 0.08), (9.2, 1600, 0.1)]:
        for echo in range(3):
            lay(out, start + 0.17 * echo, loud * 0.4 ** echo * pluck(clock(0.12), 0.0, pitch, 60))
    return out


def timber():
    """Colony Mine: still air, a prop that creaks now and then, and a slow drip."""
    t = clock(10.0)
    out = 0.3 * band(10.0, 90, 330) * (0.75 + 0.25 * swell(t, 1))
    lay(out, 1.6, 0.17 * creak(1.1, [310, 545, 830], 34))
    lay(out, 6.9, 0.12 * creak(0.8, [265, 470, 720], 27))
    for start, pitch, loud in [(0.4, 980, 0.17), (3.9, 860, 0.14), (5.6, 1040, 0.17), (8.8, 910, 0.15)]:
        for echo in range(3):
            drop(out, start + 0.24 * echo, pitch, loud * 0.33 ** echo, 20 + 5 * echo)
    return out


def ice():
    """Ice Caves: the ice groans, and once it sings."""
    t = clock(10.0)
    out = 0.3 * band(10.0, 120, 460) * (0.7 + 0.3 * swell(t, 1))
    lay(out, 0.8, 0.4 * groan(2.6, 78, 112))
    lay(out, 5.7, 0.3 * groan(2.1, 92, 124))
    for echo in range(3):  # a crack runs away under the ice, high to low
        x = clock(0.5)
        lay(out, 4.3 + 0.21 * echo, 0.07 * 0.45 ** echo * np.sin(2 * np.pi * (420 * x + 90 * (1 - np.exp(-14 * x)))) * np.exp(-9 * x) * np.minimum(x * 200, 1))
    return out


def wind():
    """Valles: the wind comes over the edge in gusts."""
    t = clock(8.0)
    gust = 0.35 + 0.4 * swell(t, 1) * swell(t, 3, 0.7) + 0.25 * swell(t, 2, 2.0)
    return 0.8 * band(8.0, 190, 640) * gust + 0.28 * band(8.0, 600, 1700) * gust ** 2


def draught():
    """Olympus: a thin high draught through a crack."""
    t = clock(8.0)
    out = 0.5 * band(8.0, 900, 1350) * (0.45 + 0.55 * swell(t, 1)) + 0.4 * band(8.0, 1450, 1900) * (0.2 + 0.8 * swell(t, 2, 1.8)) ** 2
    return out + 0.35 * band(8.0, 140, 420)


def snow():
    """Polar caps: a dry wind, and the snow it carries hissing over the ground."""
    t = clock(8.0)
    gust = 0.4 + 0.6 * swell(t, 1, 0.4) * (0.6 + 0.4 * swell(t, 3, 1.1))
    return 0.75 * band(8.0, 260, 900) * gust + 0.3 * band(8.0, 3000, 7500) * gust ** 2


# --- The moons -----------------------------------------------------------------------

def suit():
    """Outside there is no air, so there is only the suit: its small fan, and one's own breath."""
    t = clock(8.0)
    out = 0.3 * band(8.0, 170, 480) + 0.05 * np.sin(2 * np.pi * 212 * t) + 0.03 * np.sin(2 * np.pi * 424 * t)
    for start, loud in [(0.3, 1.0), (4.3, 0.85)]:
        lay(out, start, loud * 0.3 * band(1.4, 700, 2100) * bump(clock(1.4), 0.0, 1.4, 0.55))
        lay(out, start + 1.65, loud * 0.38 * band(1.7, 380, 1200) * bump(clock(1.7), 0.0, 1.7, 0.3))
    return out


def hum():
    """The station's decks: pumps, somewhere behind the wall. Every pitch fits the loop."""
    t = clock(8.0)
    out = 0.2 * np.sin(2 * np.pi * 100 * t) + 0.15 * np.sin(2 * np.pi * 100.25 * t) + 0.12 * np.sin(2 * np.pi * 200 * t)
    beat = np.exp(-4.0 * ((t * 1.5) % 1.0)) * np.minimum(((t * 1.5) % 1.0) * 10, 1)
    return out + 0.5 * band(8.0, 140, 520) * (0.6 + 0.4 * beat) + 0.1 * band(8.0, 700, 1800)


# --- What happens -------------------------------------------------------------------

def thump():
    """Something heavy comes down, heard through one's boots."""
    t = clock(0.7)
    return clunk(t, 0.0) + 0.7 * band(0.7, 45, 170) * bump(t, 0.0, 0.5, 0.05) + 0.25 * clunk(t, 0.17)


def take():
    """A lid, and it is in the bag."""
    t = clock(0.55)
    out = 0.5 * clunk(t, 0.0) + 0.45 * band(0.55, 500, 1900) * bump(t, 0.0, 0.07, 0.1)
    out += 0.5 * band(0.55, 300, 1300) * bump(t, 0.11, 0.17, 0.3)
    return out + 0.3 * pluck(t, 0.24, 659.3, 13) + 0.12 * clunk(t, 0.24)


def shuttle():
    """The shuttle calls over the radio: two soft horn notes, the second higher."""
    t = clock(1.15)
    out = np.zeros(t.size)
    for at, pitch, length in [(0.0, 294.0, 0.42), (0.4, 392.0, 0.72)]:
        out += kit.tone(np.full(t.size, pitch), 0.4) * bump(t, at, length, 0.15)
    return out + 0.05 * band(1.15, 900, 2600) * bump(t, 0.0, 1.12, 0.05)


def step():
    """One boot in grit."""
    t = clock(0.22)
    return 0.6 * clunk(t, 0.0) + 0.8 * band(0.22, 260, 1300) * bump(t, 0.005, 0.14, 0.2)


def lever():
    """Clack, and it seats."""
    t = clock(0.45)
    out = 0.5 * band(0.45, 900, 2800) * bump(t, 0.0, 0.03, 0.1) + 0.3 * pluck(t, 0.0, 410, 40)
    return out + 0.8 * clunk(t, 0.12) + 0.4 * band(0.45, 500, 2000) * bump(t, 0.12, 0.07, 0.05) + 0.2 * pluck(t, 0.12, 300, 28)


def door():
    """A heavy door grinds along its track and stops."""
    t = clock(1.4)
    rough = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(23 - 7 * t / 1.4) / RATE)
    out = 0.8 * band(1.4, 130, 620) * rough * bump(t, 0.0, 1.1, 0.2) + 0.2 * band(1.4, 700, 2000) * rough * bump(t, 0.05, 0.95, 0.3)
    return out + 0.9 * clunk(t, 1.02)


LOOPS = [rumble, timber, ice, wind, draught, snow, suit, hum]
SOUNDS = LOOPS + [thump, take, shuttle, step, lever, door]

if __name__ == "__main__":
    kit.write(SOUNDS, LOOPS, "place", 4500)
