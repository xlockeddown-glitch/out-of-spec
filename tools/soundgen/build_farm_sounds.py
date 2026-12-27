"""Builds the farm's sounds with python tools/soundgen/build_farm_sounds.py.

Everything is made here from sums and seeded noise, so there is nothing to license.
Writes mono 16-bit WAVs to assets/sounds/. Every number is [PLACEHOLDER].
Each sound has its own seed, so changing one leaves the others as they were.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 32000
PEAK = 0.7  # the door sounds' peak too
OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds"
rng = np.random.default_rng(0)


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


def drop(out, start, pitch, loud, fall):
    """Adds one water drop: a short note that slides up. It wraps past the end, so a loop has no seam."""
    x = clock(6.0 / fall)
    note = np.sin(2 * np.pi * pitch * (x + 0.9 * x ** 2)) * np.minimum(x * 500, 1) * np.exp(-fall * x)
    at = (int(start * RATE) + np.arange(x.size)) % out.size
    out[at] += loud * note


def motor():
    """A toy tractor: soft putts over a low hum. Every pitch fits the loop a whole number of times."""
    t = clock(2.0)
    putt = np.exp(-5.5 * ((t * 12) % 1.0)) * np.minimum(((t * 12) % 1.0) * 14, 1)
    lope = 0.85 + 0.15 * np.sin(2 * np.pi * 3 * t)  # no two putts quite alike
    out = putt * lope * (0.6 * np.sin(2 * np.pi * 96 * t) + 0.6 * np.sin(2 * np.pi * 192 * t) + 0.35 * np.sin(2 * np.pi * 384 * t))
    out += 0.5 * putt * lope * band(2.0, 300, 1100)
    return out + 0.16 * np.sin(2 * np.pi * 144 * t) + 0.06 * np.sin(2 * np.pi * 432 * t)


def drill():
    """Brrrt into rock, then the bit comes free."""
    t = clock(0.6)
    x = np.clip(t / 0.42, 0, 1)
    teeth = 0.55 + 0.45 * np.sin(2 * np.pi * 34 * t)
    out = 0.5 * tone(150 + 70 * x, 0.9) * teeth * bump(t, 0.0, 0.46, 0.12)
    out += 1.0 * band(0.6, 900, 3200) * teeth * bump(t, 0.02, 0.44, 0.2)
    return out + 0.4 * clunk(t, 0.42)


def till():
    """Two soft crumbles of soil."""
    t = clock(0.5)
    out = 0.8 * band(0.5, 220, 1100) * bump(t, 0.0, 0.24, 0.25)
    out += 0.6 * band(0.5, 300, 1600) * bump(t, 0.19, 0.27, 0.25)
    return out + 0.3 * clunk(t, 0.02)


def dig():
    """A scoop, then the soil lands."""
    t = clock(0.6)
    out = 0.6 * band(0.6, 500, 2200) * bump(t, 0.0, 0.26, 0.6)
    out += 0.8 * clunk(t, 0.27)
    return out + 0.45 * band(0.6, 200, 900) * bump(t, 0.27, 0.28, 0.08)


def no():
    """"Uh-uh": two short low notes, the second lower."""
    t = clock(0.36)
    out = np.zeros(t.size)
    for at, pitch in [(0.0, 262.0), (0.16, 208.0)]:
        out += tone(np.full(t.size, pitch), 0.35) * bump(t, at, 0.15, 0.15)
    return out


def phone():
    """The field phone: two soft, low notes going down. Bright rising ones sounded like a coin."""
    t = clock(0.7)
    out = np.zeros(t.size)
    for at, pitch, loud in [(0.0, 523.3, 0.7), (0.15, 392.0, 0.6)]:
        x = np.maximum(t - at, 0)
        out += loud * np.minimum(x * 90, 1) * np.exp(-12 * x) * np.sin(2 * np.pi * pitch * x)
    return out


def spool():
    """Silk winds up quickly, then a small bright chord."""
    t = clock(1.3)
    x = np.clip(t / 0.4, 0, 1)
    flutter = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(14 + 30 * x) / RATE)
    out = 0.45 * band(1.3, 1800, 6000) * flutter * bump(t, 0.0, 0.46, 0.5)
    for at, pitch in [(0.36, 784.0), (0.44, 987.8), (0.52, 1318.5)]:
        out += 0.4 * pluck(t, at, pitch, 5)
    return out


def stamp():
    """Ka-chunk: the handle, the stamp on paper, the handle coming back."""
    t = clock(0.5)
    out = 0.8 * band(0.5, 1500, 4500) * bump(t, 0.0, 0.05, 0.1)
    out += 0.7 * clunk(t, 0.08) + 1.3 * band(0.5, 400, 2400) * bump(t, 0.08, 0.09, 0.05)
    return out + 0.6 * band(0.5, 1800, 5000) * bump(t, 0.3, 0.06, 0.1)


def river():
    """Shallow water over stones, with small bubbles."""
    t = clock(8.0)
    out = 0.5 * band(8.0, 350, 1100) * (0.8 + 0.2 * np.sin(2 * np.pi * t / 4.0))
    out += 0.3 * band(8.0, 1300, 4500) * (0.75 + 0.25 * np.sin(2 * np.pi * 3 * t / 8.0 + 1.0))
    for _ in range(90):
        drop(out, rng.uniform(0, 8), rng.uniform(420, 1250), rng.uniform(0.04, 0.14), rng.uniform(28, 55))
    return out


def drips():
    """Drops into a still pool in a cave, each with two echoes, over a faint low air."""
    out = 0.05 * band(9.0, 90, 320)
    start = 0.3
    while start < 8.7:
        pitch, loud = rng.uniform(640, 1500), rng.uniform(0.3, 0.8)
        for echo in range(3):
            drop(out, start + 0.23 * echo, pitch, loud * 0.33 ** echo, 17 + 5 * echo)
        start += rng.uniform(0.45, 1.5)
    return out


def boop():
    t = clock(.18)
    return tone(420 + 180 * np.exp(-25 * t), .08) * bump(t, 0, .18)


def angel():
    t = clock(0.54)
    return band(0.54, 420, 3100) * (bump(t, 0, 0.32, 0.4) + bump(t, 0.21, 0.33, 0.48))


def snowball():
    t = clock(0.24)
    return 0.52 * clunk(t, 0.008) + band(0.24, 210, 1300) * bump(t, 0, 0.22)


def snow_friend():
    t = clock(0.5)
    return pluck(t, 0, 550, 10) + 0.7 * pluck(t, 0.11, 825, 11)


def pat():
    t = clock(0.16)
    return (band(0.16, 250, 1500) + 0.28 * tone(180 - 480 * t)) * bump(t, 0, 0.16, 0.06)


def slump():
    t = clock(0.36)
    return (band(0.36, 190, 900) + 0.16 * tone(250 - 440 * t)) * bump(t, 0, 0.36, 0.24)


def flag():
    t = clock(0.28)
    return band(0.28, 790, 3500) * (bump(t, 0, 0.15) + 0.65 * bump(t, 0.1, 0.18))


def fetch_throw():
    t = clock(.24)
    return band(.24, 340, 1500) * bump(t, 0, .24, .38)


def fetch_pick():
    t = clock(.14)
    return tone(280 + 2200 * t) * bump(t, 0, .14)


def fetch_catch():
    t = clock(.28)
    return .7 * clunk(t, 0) + pluck(t, .03, 630, 17)


FETCH = [fetch_throw, fetch_pick, fetch_catch]
LOOPS = [motor, river, drips]
SOUNDS = [motor, drill, till, dig, no, phone, spool, stamp, river, drips, boop, angel, snowball, snow_friend]


def write(sounds, loops, prefix, seed, peak: float = PEAK, folder: Path = OUT):
    """Makes each sound with its own seed and writes prefix_name.wav."""
    global rng
    folder.mkdir(parents=True, exist_ok=True)
    for number, make in enumerate(sounds):
        rng = np.random.default_rng(seed + number)
        out = make()
        if make not in loops:  # a loop must keep its ends
            out = out * np.minimum(1, np.arange(out.size)[::-1] / (0.02 * RATE))
        out = out * (peak / np.abs(out).max())
        path = folder / f"{prefix}_{make.__name__}.wav"
        with wave.open(str(path), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes((out * 32767).astype("<i2").tobytes())
        print(path.name, f"{out.size / RATE:.2f} s, rms {np.sqrt(np.mean(out ** 2)):.3f}, first {out[0]:.3f}, last {out[-1]:.3f}")


if __name__ == "__main__":
    write(SOUNDS, LOOPS, "farm", 4200)
    write([pat, slump, flag], [], "sand", 8180, 0.28)
    write(FETCH, [], "farm", 8190)
