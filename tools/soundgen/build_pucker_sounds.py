"""Builds the sounds of Pucker Lake with python tools/soundgen/build_pucker_sounds.py.

Heard one after the other as the lake heals. The tools and the writer are build_farm_sounds.py's:
sums and seeded noise, so there is nothing to license. Every number is [PLACEHOLDER].

A loop must have no click where it starts again: its noise comes from band(), every slow swell
fits its length a whole number of times, and lay() and drop() wrap what runs past its end.
A new sound goes at the END of SOUNDS: each has its own seed, by its place in the list.
"""
import numpy as np

import build_farm_sounds as kit
from build_farm_sounds import RATE, band, bump, clock, clunk, drop, pluck, tone
from build_place_sounds import lay, swell


def thin(out, low, high):
    """Leaves only what lies between two pitches, with soft edges. It wraps, so a loop stays one."""
    pitch = np.maximum(np.fft.rfftfreq(out.size, 1 / RATE), 1)
    keep = 1 / (1 + (low / pitch) ** 8) / (1 + (pitch / high) ** 8)
    return np.fft.irfft(np.fft.rfft(out) * keep, out.size)


# --- The loops ----------------------------------------------------------------------

# The radio's tune: steps of the G major scale (0 is G4) and beats of half a second. Made up
# for this lake: 8 bars of 4 beats that come home to where they begin.
TUNE = [
    (4, 1), (2, 1), (4, 1.5), (5, 0.5),
    (6, 1), (4, 1), (2, 2),
    (3, 1), (5, 1), (3, 0.5), (2, 0.5), (1, 1),
    (2, 1.5), (0, 0.5), (1, 2),
    (4, 1), (2, 1), (5, 1.5), (7, 0.5),
    (6, 0.5), (5, 0.5), (3, 1), (5, 2),
    (4, 0.5), (3, 0.5), (1, 1), (-1, 1), (1, 1),
    (0, 3), (2, 1),
]
# The low note under each bar, in the same steps.
BASS = [0, 2, 3, 4, 0, 3, 4, 0]
MAJOR = [0, 2, 4, 5, 7, 9, 11]


def note_hz(step):
    """A step of the scale in Hz. Below 0 it goes on downward."""
    return 392.0 * 2 ** ((MAJOR[step % 7] + 12 * (step // 7)) / 12)


def radio():
    """The hut's small radio: a tune without words, through a speaker the size of a jar lid."""
    out = np.zeros(int(16.0 * RATE))
    at = 0.0
    for step, beats in TUNE:
        length = 0.5 * beats
        t = clock(length)
        wobble = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(t * 4, 1)
        lay(out, at, 0.6 * tone(note_hz(step) * wobble, 0.5) * bump(t, 0.0, length, 0.08))
        at += length
    for bar, step in enumerate(BASS):
        for beat, above in enumerate([0, 4, 2, 4]):
            lay(out, 2.0 * bar + 0.5 * beat, 0.22 * pluck(clock(0.45), 0.0, note_hz(step + above - 7), 9))
    out += 0.03 * band(16.0, 700, 2400)
    for _ in range(70):  # crackle
        lay(out, kit.rng.uniform(0, 16), kit.rng.uniform(0.1, 0.4) * band(0.006, 900, 2400) * bump(clock(0.006), 0.0, 0.006))
    return thin(out, 400, 2500)


def drum():
    """The liming drum turns: a wooden tick for each paddle, and its small splash after it."""
    out = 0.02 * band(6.0, 200, 700)
    for paddle in range(6):
        start = paddle + 0.2
        t = clock(0.16)
        lay(out, start, 0.7 * pluck(t, 0.0, 410, 42) + 0.3 * clunk(t, 0.0) + 0.3 * band(0.16, 700, 2000) * bump(t, 0.0, 0.03, 0.1))
        t = clock(0.4)
        lay(out, start + 0.2, 0.28 * band(0.4, 700, 2800) * bump(t, 0.0, 0.4, 0.15))
        for _ in range(3):
            drop(out, start + kit.rng.uniform(0.24, 0.5), kit.rng.uniform(700, 1500), kit.rng.uniform(0.06, 0.14), 34)
    return out


def reeds():
    """Dry stems rub together in slow swells."""
    t = clock(8.0)
    gust = 0.25 + 0.5 * swell(t, 1) * swell(t, 3, 0.9) + 0.25 * swell(t, 2, 2.2)
    out = 0.5 * band(8.0, 1500, 4200) * gust * (0.7 + 0.3 * swell(t, 47) * swell(t, 31, 1.3))
    out += 0.2 * band(8.0, 500, 1400) * gust
    for _ in range(110):  # one stem on another
        start, length = kit.rng.uniform(0, 8), kit.rng.uniform(0.02, 0.07)
        loud = kit.rng.uniform(0.1, 0.45) * gust[int(start * RATE)]
        lay(out, start, loud * band(length, 1800, 5200) * bump(clock(length), 0.0, length, 0.3))
    return out


def trickle():
    """A thin bright thread of water runs down a groove."""
    out = 0.05 * band(6.0, 1600, 4200)
    for _ in range(130):
        drop(out, kit.rng.uniform(0, 6), kit.rng.uniform(1100, 2700), kit.rng.uniform(0.06, 0.3), kit.rng.uniform(32, 60))
    return out


def lap():
    """Small waves on the shore, one about every 2.5 s: each comes up, and draws back."""
    out = 0.04 * band(10.0, 250, 900)
    for start, loud in [(0.4, 1.0), (2.95, 0.75), (5.3, 0.95), (7.95, 0.7)]:
        lay(out, start, 0.7 * loud * band(1.5, 260, 1000) * bump(clock(1.5), 0.0, 1.5, 0.4))
        lay(out, start + 0.55, 0.22 * loud * band(1.7, 1100, 3400) * bump(clock(1.7), 0.0, 1.7, 0.25))
        for _ in range(4):
            drop(out, start + kit.rng.uniform(0.5, 1.6), kit.rng.uniform(500, 1000), 0.08 * loud, 30)
    return out


# --- What happens -------------------------------------------------------------------

def ha(pitch, length):
    """One "ha": a little breath, then an open voice that falls."""
    t = clock(length)
    turn = 2 * np.pi * np.cumsum(pitch * (1.06 - 0.16 * t / length)) / RATE
    voice = np.zeros(t.size)
    for over in range(1, 13):
        # An open mouth is loudest near 800 Hz and 1250 Hz.
        hz = over * pitch
        voice += (np.exp(-((hz - 800) / 260) ** 2) + 0.6 * np.exp(-((hz - 1250) / 260) ** 2) + 0.12) * np.sin(over * turn)
    return voice * bump(t, 0.02, length - 0.02, 0.25) + 0.5 * band(length, 700, 2200) * bump(t, 0.0, 0.05, 0.4)


def laugh():
    """Three people a way off, at something one of them said. No words."""
    out = np.zeros(int(1.4 * RATE))
    for start, pitch, times, gap, loud in [(0.0, 300.0, 6, 0.165, 1.0), (0.22, 205.0, 5, 0.19, 0.7), (0.42, 365.0, 5, 0.15, 0.55)]:
        for i in range(times):
            lay(out, start + gap * i, loud * 0.88 ** i * ha(pitch * 0.965 ** i, 0.13))
    return thin(out, 220, 2300)


def whistle():
    """Odile's whistle, two cheerful notes, the second higher."""
    t = clock(1.1)
    out = np.zeros(t.size)
    for at, pitch, length in [(0.0, 1760.0, 0.34), (0.36, 2217.5, 0.7)]:
        pea = 1 + 0.012 * np.sin(2 * np.pi * 27 * t)
        ring = bump(t, at, length, 0.08)
        out += tone(pitch * pea, 0.08) * ring + 0.12 * band(1.1, 1500, 4500) * ring
    return out


LOOPS = [radio, drum, reeds, trickle, lap]
SOUNDS = LOOPS + [laugh, whistle]

if __name__ == "__main__":
    kit.write(SOUNDS, LOOPS, "pucker", 4920)
