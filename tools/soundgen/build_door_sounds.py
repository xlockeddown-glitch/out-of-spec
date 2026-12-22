"""Builds the dome door's sounds (slice 405) with python tools/soundgen/build_door_sounds.py.

Everything is made here from sums and seeded noise, so there is nothing to license.
Writes mono 16-bit WAVs to assets/sounds/. Every number is [PLACEHOLDER].
"""
import wave
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds"
rng = np.random.default_rng(405)


def clock(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def band(seconds, low, high):
    """Noise between two pitches. It is made in the frequency domain, so it loops without a click."""
    count = int(seconds * RATE)
    pitch = np.fft.rfftfreq(count, 1 / RATE)
    shape = np.exp(-0.5 * (np.log(np.maximum(pitch, 1) / np.sqrt(low * high)) / (0.5 * np.log(high / low))) ** 2)
    out = np.fft.irfft(shape * np.exp(2j * np.pi * rng.random(pitch.size)), count)
    return out / np.abs(out).max()


def tone(pitch, buzz=0.0):
    """A sine along a pitch curve in Hz. Buzz adds overtones."""
    turn = 2 * np.pi * np.cumsum(pitch) / RATE
    return np.sin(turn) + buzz * (0.5 * np.sin(2 * turn) + 0.33 * np.sin(3 * turn) + 0.2 * np.sin(5 * turn))


def bump(t, start, length, rise=0.15):
    """Up and down once, from start for length seconds."""
    x = np.clip((t - start) / length, 0, 1)
    return np.minimum(x / rise, 1) * np.clip((1 - x) / (1 - rise), 0, 1) ** 1.5


def pluck(t, start, pitch, fall=6.0):
    """A toy glockenspiel bar."""
    x = np.maximum(t - start, 0)
    ring = np.sin(2 * np.pi * pitch * x) + 0.35 * np.sin(2 * np.pi * 3.0 * pitch * x) * np.exp(-9 * x)
    return (t >= start) * np.minimum(x * 400, 1) * np.exp(-fall * x) * ring


def clunk(t, start):
    x = np.maximum(t - start, 0)
    return (t >= start) * np.exp(-24 * x) * np.sin(2 * np.pi * (70 * x + 2.5 * (1 - np.exp(-40 * x))))


def hiss():
    """The leak: a kettle that snores, with one rude squeak a loop."""
    t = clock(4.0)
    snore = 0.62 + 0.38 * np.sin(2 * np.pi * t / 2.0 - np.pi / 2)
    out = 0.55 * band(4.0, 2500, 8000) * snore + 0.12 * band(4.0, 500, 1400) * snore
    out += 0.07 * tone(1500 + 260 * np.sin(2 * np.pi * 7 * t)) * bump(t, 0.55, 0.8, 0.4)
    flutter = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 27 * t))
    return out + 0.16 * tone(330 - 170 * np.clip((t - 2.6) / 0.6, 0, 1), 0.9) * flutter * bump(t, 2.6, 0.6)


def hold():
    """Door shut, three pumps, a quick clock, ding."""
    t = clock(1.7)
    out = 0.9 * clunk(t, 0.0)
    for step in range(3):
        at = 0.14 + 0.17 * step
        out += 0.4 * band(1.7, 700 + 400 * step, 2200 + 700 * step) * bump(t, at, 0.15, 0.6)
        out += 0.22 * tone(np.full(t.size, 170.0 + 60 * step) + 500 * np.clip(t - at, 0, 0.15), 0.3) * bump(t, at, 0.15, 0.6)
    for step in range(5):
        out += 0.3 * pluck(t, 0.7 + 0.08 * step, 1900 if step % 2 else 1400, 70)
    return out + 0.5 * pluck(t, 1.12, 1568, 7)


def grease():
    """Squish, squish, squish, pop."""
    t = clock(1.25)
    out = np.zeros(t.size)
    for step in range(3):
        at, long = 0.02 + 0.29 * step, 0.27
        x = np.clip((t - at) / long, 0, 1)
        blobs = 0.55 + 0.45 * np.sin(2 * np.pi * (24 + 14 * x) * t)
        out += 0.75 * band(1.25, 260, 1100) * blobs * bump(t, at, long, 0.35)
        out += 0.3 * tone(130 + 230 * x ** 2, 0.4) * blobs * bump(t, at, long, 0.5)
    x = np.clip((t - 0.96) / 0.09, 0, 1)
    return out + 0.8 * tone(300 + 900 * x ** 2) * bump(t, 0.96, 0.09, 0.1)


def wipe():
    """A rubbery squeak each way, then the leak clears its throat."""
    t = clock(1.2)
    out = np.zeros(t.size)
    for at, low, high in [(0.0, 620, 1150), (0.3, 1180, 700)]:
        x = np.clip((t - at) / 0.24, 0, 1)
        out += 0.3 * tone(low + (high - low) * x + 35 * np.sin(2 * np.pi * 38 * t), 0.4) * bump(t, at, 0.24, 0.3)
    return out + 0.5 * band(1.2, 2500, 8000) * bump(t, 0.62, 0.55, 0.12)


def better():
    """Clunk, then a small ta-da."""
    t = clock(2.0)
    out = 0.7 * clunk(t, 0.0)
    for at, pitch in [(0.14, 523.25), (0.25, 659.25), (0.36, 783.99)]:
        out += 0.4 * pluck(t, at, pitch, 8)
    for pitch in [523.25, 659.25, 783.99, 1046.5]:
        out += 0.27 * pluck(t, 0.56, pitch, 2.6)
    return out + 0.1 * pluck(t, 0.72, 2093, 5) + 0.1 * pluck(t, 0.82, 2637, 5)


def unclear():
    """Clunk, then a puzzled "hm-hmm?" that goes up at the end."""
    t = clock(1.2)
    out = 0.7 * clunk(t, 0.0)
    out += 0.34 * tone(np.full(t.size, 233.0) + 5 * np.sin(2 * np.pi * 6 * t), 0.45) * bump(t, 0.16, 0.22, 0.2)
    x = np.clip((t - 0.46) / 0.5, 0, 1)
    return out + 0.34 * tone(208 + 125 * x ** 2 + 6 * np.sin(2 * np.pi * 6 * t), 0.45) * bump(t, 0.46, 0.5, 0.2)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make in [hiss, hold, grease, wipe, better, unclear]:
        out = make()
        if make is not hiss:  # the loop must keep its ends
            out = out * np.minimum(1, np.arange(out.size)[::-1] / (0.02 * RATE))
        out = out * (0.7 / np.abs(out).max())
        path = OUT / f"door_{make.__name__}.wav"
        with wave.open(str(path), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes((out * 32767).astype("<i2").tobytes())
        print(path.name, f"{out.size / RATE:.2f} s, rms {np.sqrt(np.mean(out ** 2)):.3f}, first {out[0]:.3f}, last {out[-1]:.3f}")


if __name__ == "__main__":
    main()
