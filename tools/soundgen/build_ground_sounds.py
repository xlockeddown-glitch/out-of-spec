"""Tyres, boots and motors. Run with the same Python and NumPy as build_farm_sounds."""
from pathlib import Path
from typing import Callable

import numpy as np
import build_farm_sounds as kit
from build_place_sounds import lay

# Low and high ends of the grain, knocks per second, and a resonance.
GROUND = {"road": (110, 380, 3, 92), "dust": (540, 3400, 8, 0),
          "stone": (330, 1800, 19, 410), "soil": (125, 720, 11, 0),
          "ice": (1600, 4700, 4, 1230), "wet": (440, 2200, 15, 0),
          "metal": (170, 580, 4, 287)}


def texture(kind: str, boot: bool) -> np.ndarray:
    low, high, hits, ring = GROUND[kind]
    length = 0.28 if boot else 2.0
    t = kit.clock(length)
    out = kit.band(length, low, high) * (0.7 + 0.16 * np.cos(8 * np.pi * t))
    for i in range(round(length * hits)):
        at = (i + kit.rng.uniform(0, 0.8)) / hits
        if kind == "wet":
            kit.drop(out, at, kit.rng.uniform(320, 830), 0.42, 34)
        elif ring:
            lay(out, at, kit.pluck(kit.clock(0.15), 0, ring, 46) * kit.rng.uniform(0.13, 0.4))
        else:
            lay(out, at, 0.48 * kit.band(0.06, low, high) * kit.bump(kit.clock(0.06), 0, 0.06))
    if boot:
        out *= kit.bump(t, 0, length, kit.rng.uniform(0.07, 0.23))
        out += kit.rng.uniform(0.22, 0.38) * kit.clunk(t, 0.018)
        if ring:
            out += 0.24 * kit.pluck(t, 0.025, ring, 26)
    return out


def drive(hz: int, pulses: int, overtone: int) -> np.ndarray:
    phase = 2 * np.pi * kit.clock(2.0)
    motor = np.sin(hz * phase) + 0.24 * np.sin(hz * overtone * phase)
    return motor * (0.38 + 0.08 * np.cos(pulses * phase)) + 0.23 * kit.band(2.0, 200, 650)


def shift(start: bool) -> np.ndarray:
    t = kit.clock(0.34)
    rev = 73 + 190 * (t if start else 0.34 - t)
    return kit.tone(rev, 0.65) * kit.bump(t, 0, 0.34, 0.42) + kit.clunk(t, 0.01 if start else 0.2)


def build(folder: Path = kit.OUT) -> None:
    def add(name: str, seed: int, make: Callable[[], np.ndarray], loop: bool = False) -> None:
        prefix, make.__name__ = name.split("_", 1)
        if not (folder / f"{name}.wav").exists():
            kit.write([make], [make] if loop else [], prefix, seed, folder=folder)

    for i, kind in enumerate(GROUND):
        add("roll_" + kind, 7670 + i, lambda: texture(kind, False), True)
        for take in range(3):
            add(f"boot_{kind}{take}", 7700 + 3 * i + take, lambda: texture(kind, True))
    add("drive_battery", 7680, lambda: drive(124, 16, 3), True)
    add("drive_solar", 7681, lambda: drive(148, 6, 2), True)
    add("drive_silk", 7682, lambda: drive(106, 9, 5), True)
    add("farm_start", 7683, lambda: shift(True))
    add("farm_stop", 7684, lambda: shift(False))


if __name__ == "__main__":
    build()
