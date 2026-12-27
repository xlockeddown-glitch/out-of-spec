"""Run python tools/voxgen/cute_marmalade.py [names ...] [--sheet]."""
from __future__ import annotations

import argparse
from math import cos, sin, tau
from pathlib import Path

import numpy as np

import build_marmalade as c
from cute413_shuttle import Hopper, X, Y, Z, unit
from cute_mesh_glb import rotation_to
from cute_round_buildings import sheet

Point = tuple[float, float, float] | np.ndarray


class Shop(Hopper):
    def turn(self, part: str, at: Point, rows: list[tuple[float, float, str]], sides: int = 16,
             axis: Point = Y, hollow: bool = False) -> None:
        """Each row gives height, radius and the paint up to the next seam."""
        a = np.arange(sides)*tau/sides
        ring = np.c_[np.cos(a), a*0, -np.sin(a)] @ rotation_to(axis).T
        self.skin(part, [(i+1, row[2]) for i, row in enumerate(rows[:-1])],
                  [at + y*np.asarray(axis) + r*ring for y, r, _ in rows], ends=not hollow)

    def cord(self, part: str, color: str, path: list[Point], radius: float, sides: int = 6) -> None:
        a = np.arange(sides)*tau/sides
        tangents = unit(np.gradient(np.array(path, dtype=float), axis=0))
        u = Z if abs(tangents[0, 2]) < .85 else X
        rows: list[np.ndarray] = []
        for p, t in zip(path, tangents):
            u = unit(u - t*np.dot(t, u))
            rows.append(p + radius*(np.outer(np.cos(a), u) + np.outer(np.sin(a), np.cross(t, u))))
        self.skin(part, color, rows, ends=True)

    def dot(self, part: str, color: str, at: Point, radii: Point) -> None:
        self.oval(part, color, at, radii, .86, lat=4, lon=8)


def well_pipe() -> Shop:
    m = Shop("well_pipe")
    # Follow the inside wall back to the foot. Both lips have the same annular seat.
    m.turn("pipe", (0, 0, 0), [(0, 1.6, c.BRONZE), (0, 2.8, c.BRONZE), (.3, 3, c.BRONZE),
           (1, 3, c.BRASS), (3, 3, c.GOLD), (3.7, 2.4, c.IRON), (4, 2.1, c.IRON),
           (9, 2.1, c.CREAM), (10, 2.1, c.ORANGE), (12, 2.1, c.MILK), (13, 2.1, c.IRON),
           (16, 2.1, c.BRONZE), (17, 3, c.BRASS), (19, 3, c.GOLD), (19.7, 3, c.GOLD),
           (20, 2.8, c.GOLD), (20, 1.6, c.INK), (19.7, 1.45, c.INK), (.3, 1.45, c.INK),
           (0, 1.6, "")], 24, hollow=True)
    return m


def barrel_weight() -> Shop:
    m = Shop("barrel_weight")
    m.turn("bell", (0, 0, 0), [(0, 2.6, c.BRONZE), (.25, 3, c.BRONZE), (1, 3, c.BRASS),
           (1.6, 3, c.BRASS), (3.7, 2.55, c.BRASS), (4.6, 2, c.GOLD), (5, 1.25, "")], 24)
    m.box("stamp", c.GOLD, (0, 2.65, -2.66), (3.6, 1.8, .68), .7, .22, steps=4)
    m.turn("ring", (0, 6.25, 0), [(-.37, 1.1, c.BRONZE), (-.52, 1.34, c.GOLD),
           (-.32, 1.75, c.GOLD), (.32, 1.75, c.BRONZE), (.52, 1.34, c.BRONZE),
           (.37, 1.1, c.BRONZE), (0, 1, c.BRONZE), (-.37, 1.1, "")], 20, Z, True)
    return m


def barrel_beam() -> Shop:
    m = Shop("barrel_beam")
    m.box("arm", c.CREAM, (0, 0, 0), (18, 2.7, 2.8), 1, .48)
    for s in (-1, 1):
        m.box("arm", c.MILK if s > 0 else c.SAGE, (0, 1.2*s, 0), (17, .7, 3), .33, .2)
    m.disc("journal", c.MOSS, (0, 0, 0), Z, 2.7, 4.9, 20)
    m.disc("journal", c.BRASS, (0, 0, 0), Z, 1.6, 5)
    # Bow the running edge away from the pin.
    m.oval("head", c.ORANGE, (-9.55, 0, 0), (2.3, 3.5, 2.45), .53, .64, lat=8, lon=16)
    m.oval("head", c.PEEL, (-10.65, 0, 0), (1.35, 3.22, 2.49), .76, .44)
    m.disc("head", c.BRASS, (-9, .4, 0), Z, .92, 5)
    m.dot("head", c.AMBER, (-9.55, 3.33, 0), (1, .17, 1.5))
    m.oval("counterweight", c.SAGE, (9.5, -.32, 0), (2.5, 3, 2.4), .42, .48, lat=8, lon=16)
    m.oval("counterweight", c.LEAF, (9.5, 2, 0), (2.37, .84, 2.32), .5, .51)
    m.box("strap", c.BRASS, (9.5, -.22, 0), (1, 6.44, 5), .47, .39, roll=3)
    m.dot("strap", c.GOLD, (9.5, 3, 0), (.4, .22, 1.7))
    return m


def barrel_pump() -> Shop:
    m = Shop("barrel_pump")
    m.turn("flange", (0, 0, 0), [(0, 13, c.BARK), (.8, 14, c.BRONZE), (3, 14, c.BRASS), (4, 13, "")], 24)
    m.turn("cap", (0, 0, 0), [(3.7, 10.8, c.RUST), (5, 10.5, c.PEEL), (6, 10, c.ORANGE), (7, 8, "")], 20)
    m.disc("gland", c.BRONZE, (0, 9, 0), Y, 3.6, 8, 12)
    for i in range(8):
        a = (i+.5)*tau/8
        m.cord("bolts", c.GOLD, [(12*cos(a), y, 12*sin(a)) for y in (3.7, 5.4)], 1)
    for s in (-1, 1):
        m.turn("shoes", (8*s, 0, 0), [(4, 4, c.RUST), (7, 4.1, c.BRASS), (9, 3.4, "")], 10)
        m.oval("legs", c.MOSS, (7*s, 11, 0), (3.1, 4, 3.3), .4, axis=(-.25*s, 1, 0), lat=4, lon=10)
        for z in (-3, 0, 3):
            m.dot("vents", c.IRON, (8.7*s, 17.8, z), (.55, 2.3, .64))
        m.box("fork", c.SAGE, (0, 26, s*4.45), (8, 12, 2.9), 3.85, .6)
        m.disc("fork", c.SAGE, (0, 30, s*4.45), Z, 4, 3.3, 12)
        m.disc("bearing", c.BRONZE, (0, 30, s*6), Z, 3.24, 2.2, 12)
        m.disc("bearing", c.GOLD, (0, 30, s*7), Z, 2.05, 2, 12)
    m.disc("bearing", c.BRASS, (0, 30, 0), Z, 1.3, 8, 12)
    m.oval("body", c.CREAM, (0, 18.4, 0), (9, 6.4, 7), .52, .57, lat=8, lon=16)
    m.deck("body", c.SAGE, (0, 13.6, 0), (18.2, 3.2, 14.3), 5, 1)
    m.box("cover", c.BISCUIT, (0, 18, 6.9), (10, 6, 2), 2, .6)
    for x in (-3, 3):
        m.disc("cover", c.BRASS, (x, 19, 8), Z, .6, .6, 6)
    m.cord("elbow", c.SAGE, [(-6, 15, 4), (-9, 16, 6), (-9, 21, 6),
           (-9.5, 23, 6), (-11, 24, 6), (-13, 24, 6)], 2.1, 10)
    m.disc("elbow", c.BRASS, (-12.5, 24, 6), X, 3, 3, 12)
    m.disc("stem", c.BRONZE, (0, 17, -8), Z, 3, 6, 12)
    for v in (X, Y):
        m.cord("wheel", c.RUST, [17*Y-11*Z+i*6*v for i in (-1, 1)], .82)
    m.turn("wheel", (0, 17, -11), [(-1, 5.5, c.RED), (-1, 6.3, c.RED), (0, 7, c.RUST),
           (1, 6.3, c.RUST), (1, 5.5, c.RUST), (0, 4.8, c.RED), (-1, 5.5, "")], 20, Z, True)
    m.disc("wheel", c.GOLD, (0, 17, -12), Z, 2, 4, 12)
    return m


def barrel_tank() -> Shop:
    m = Shop("barrel_tank")
    for color, y, w in ((c.IRON, 1.1, 29), (c.MOSS, 2.6, 31.8), (c.SAGE, 3.35, 32)):
        m.deck("scale", color, (0, y, 0), (w, 2.2 if y < 2 else 1.3, w), 4, .52)
    m.cord("hook", c.BRASS, [(7, 3, -15), (7, 1.2, -15), (8, .8, -15),
           (11, .8, -15), (12, 1.7, -15)], .79)
    for x in (-8, 8):
        for z in (-8, 8):
            m.turn("legs", (x, 0, z), [(3.8, 3.3, c.RUST), (7, 3.3, c.BRASS),
                   (8, 2.6, c.MOSS), (11.7, 2.6, "")], 8)
            m.disc("scale", c.BRASS, (x*1.5, 4, z*1.5), Y, .9, .6, 6)
    m.turn("tank", (0, 0, 1), [(9, 9, c.BRONZE), (10, 12, c.BISCUIT), (12, 14, c.MOSS),
           (13, 14.5, c.SAGE), (15, 14.5, c.CREAM), (15.5, 13.9, c.CREAM),
           (19, 14.1, c.PEEL), (20, 14.2, c.ORANGE), (23, 14.2, c.JAM), (24, 14.1, c.CREAM),
           (29.5, 13.9, c.MOSS), (30, 14.5, c.SAGE), (32, 14.5, c.LEAF), (33, 14, "")], 28)
    for a in np.arange(10)*tau/10:
        for y in (13.6, 31):
            m.disc("rivets", c.BRASS, (14.4*cos(a), y, 1+14.4*sin(a)), (cos(a), 0, sin(a)), .56, .64, 6)
    for a, length in ((-.86, 2), (-.72, 1), (-2.39, 1.4), (-2.56, 3), (1.1, 2)):
        m.dot("wax", c.ORANGE, (14*cos(a), 19.8, 1+14*sin(a)), (.77, length, .77))
    m.turn("lid", (0, 0, 1), [(32.6, 13.8, c.BISCUIT), (34, 13.4, c.CREAM), (35.6, 11.5, c.CREAM),
           (37, 8.6, c.MILK), (37.8, 5, c.MILK), (38, 2, "")], 24)
    m.cord("handle", c.BRASS, [(-5, 36, 1), (-5, 39, 1), (-4, 40, 1),
           (0, 40, 1), (1, 39, 1), (1, 37, 1)], .94, 8)
    m.turn("filler", (11, 0, 0), [(33, 4, c.BRONZE), (35, 4, c.BRASS), (36, 3, c.MOSS),
           (38, 3, c.PEEL), (39, 3.7, c.ORANGE), (41, 3.7, c.BRASS), (42, 2.2, "")])
    # The blank enamel face ends at -15, with space for all thirteen ticks.
    m.turn("dial", (0, 20, 0), [(9, 7, c.MOSS), (12, 8, c.BRONZE), (14.5, 7.6, c.BRASS),
           (14.94, 7, c.MILK), (15, 4.8, "")], 28, -Z)
    m.turn("bezel", (0, 20, 0), [(14, 5, c.BRONZE), (14.8, 6.8, c.BRASS), (15.7, 6.6, c.GOLD),
           (16, 6, c.GOLD), (15.7, 5.3, c.BRONZE), (15, 5, c.BRONZE), (14, 5, "")], 28, -Z, True)
    return m


MODELS = {f.__name__: f for f in (barrel_pump, barrel_weight, barrel_beam, barrel_tank, well_pipe)}


def main(args: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--sheet", action="store_true")
    opts = parser.parse_args(args)
    if set(opts.names) - MODELS.keys():
        parser.error("unknown model")
    for name in opts.names or MODELS:
        m = MODELS[name]()
        m.write_glb(Path(__file__).resolve().parents[2] / "assets/voxels_cute" / (name+".glb"))
        if opts.sheet:
            sheet(m, 155, 620)


if __name__ == "__main__":
    main()
