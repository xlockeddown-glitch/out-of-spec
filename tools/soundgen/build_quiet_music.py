"""Five original twelve-bar loops. Use the project's soundgen environment."""
from pathlib import Path

import numpy as np
import build_farm_sounds as kit
from build_place_sounds import lay

# Seconds, bass roots, chord colours and the notes of each little reply.
TUNES = {
    "day": (44, (38, 42, 35, 40), "MmmS", (73, 69, 66, 64, 71, 69, 66, 64)),
    "night": (49, (33, 38, 31, 36), "mSMS", (64, 67, 71, 69, 62, 59, 64, 62)),
    "cave": (52, (35, 35, 31, 33), "mSMm", (62, 66, 61, 59, 57, 59, 64, 62)),
    "moon": (50, (36, 31, 34, 29), "MSMM", (67, 74, 76, 71, 72, 69, 65, 67)),
    "inside": (43, (41, 38, 31, 36), "MmmS", (69, 72, 76, 74, 70, 67, 64, 62)),
}
VOICING = {"M": (16, 19, 23, 26), "m": (15, 19, 22, 26), "S": (17, 19, 22, 26)}


def note(key: int, bass: bool = False) -> np.ndarray:
    t = kit.clock(3.6)
    phase = 2 * np.pi * 440 * 2 ** ((key - 69) / 12) * t
    body = np.sin(phase) + 0.18 * np.sin(phase * 2) * np.exp(-2 * t)
    if not bass:
        body += np.sin(phase * 3.005) * 0.09 * np.exp(-4 * t)
    return body * (1 - np.exp(-55 * t)) * np.exp(-1.6 * t) * np.clip((3.6 - t) * 4, 0, 1)


def play(name: str) -> np.ndarray:
    seconds, roots, colours, melody = TUNES[name]
    beat = seconds / 48
    out = np.zeros(seconds * kit.RATE)
    for bar in range(12):
        at = 4 * bar
        root = roots[bar % 4]
        lay(out, at * beat, 0.46 * note(root, True))
        lay(out, (at + 2.57) * beat, 0.27 * note(root + (7 if bar % 2 else 12), True))
        for i, offset in enumerate(VOICING[colours[bar % 4]]):
            lay(out, at * beat + 0.045 + i * 0.018, 0.17 * note(root + offset))
        # The second answer comes late. Leave space at the end of the third.
        for i in range(2):
            if (bar + i) % 5 == 3 or bar == 11:
                continue
            when = at + (0.58, 2.05)[i] + (0.55 if 4 <= bar < 8 else 0)
            lay(out, when * beat, 0.19 * note(melody[(2 * bar + i) % 8]))
        for i in range(4):
            t = kit.clock(0.31)
            brush = kit.band(0.31, 650, 4300) * kit.bump(t, 0, 0.31, 0.07)
            lay(out, (at + i + 0.04) * beat, brush * (0.14 if i % 2 else 0.05))
            if i == 0 or (i == 2 and bar % 3):
                lay(out, (at + i) * beat, 0.16 * kit.clunk(t, 0))
    # The room tail and the tape's slow changes of speed wrap with the song.
    out += 0.14 * np.roll(out, round(beat * kit.RATE * 0.75))
    sample = np.arange(out.size)
    angle = sample * (2 * np.pi / out.size)
    tape = sample + 8 * np.sin(23 * angle) + 0.9 * np.sin(167 * angle)
    return np.interp(tape, sample, out, period=out.size)


def build(folder: Path = kit.OUT) -> None:
    for i, name in enumerate(TUNES):
        def tune() -> np.ndarray:
            return play(name)

        tune.__name__ = name
        if not (folder / f"radio_{name}.wav").exists():
            kit.write([tune], [tune], "radio", 7800 + i, folder=folder)


if __name__ == "__main__":
    build()
