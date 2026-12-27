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
        if len(path) == 2:
            # The caps have flat normals. Give straight runs a smooth equator too.
            rows.insert(1, (rows[0]+rows[1])*.5)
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
            m.oval("vents", c.IRON, (8.7*s, 17.8, z), (.55, 2.3, .64), .7, lat=4, lon=6)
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


def marmalade_rover() -> Shop:
    m = Shop("marmalade_rover")
    # One scalloped tide line, rolled under at the edge and punctuated by bubbles.
    a = np.arange(40)*tau/40
    r = 24 + 2.3*np.sin(5*a) + 1.7*np.cos(9*a)
    ring = np.c_[np.cos(a), a*0, -np.sin(a)]
    m.skin("wax", [(1, c.PEEL), (2, c.JAM), (4, c.ORANGE)],
           [ring*14, ring*r[:, None]+.66*Y, ring*r[:, None]*.94+1.48*Y, ring*18+1.75*Y, ring*6+1.8*Y], ends=True)
    for x, z, radius in ((-28, -6, 2), (28, -6, 2), (1, 28, 2), (3, -28, 2),
                         (-18, -6, 3), (-12, 11, 2), (13, 14, 2.7), (20, -10, 2)):
        y = .64 if max(abs(x), abs(z)) >= 22 else 1.76
        m.oval("wax", c.JAM, (x, y, z), (radius, y, radius), .83, lat=4, lon=8 if y < 1 else 6)
        m.oval("emit_wax", c.LEMON if x < 0 else c.AMBER, (x+.33, 2*y-.17, z), (.66, .26, .45), lat=3, lon=6)

    # Keep the wheels on the ground even when the colony takes the wax away.
    m.deck("frame", c.IRON, (5, 4.6, -5), (14, 3, 30), 3, 1, 1)
    for s in (-1, 1):
        x = 5+9.5*s
        for z in (-16, 6):
            m.turn("tyres", (x, 4.7, z), [(-3, 3.1, c.INK), (-2.6, 4.1, c.INK), (-1.7, 4.7, c.IRON),
                   (1.6, 4.7, c.INK), (2.65, 4.1, c.INK), (3, 3, c.BRONZE), (3.25, 2.35, c.BISCUIT),
                   (3.32, 1.4, c.IRON), (3.65, .86, "")], 12, s*X)
            m.cord("arches", c.CREAM, [(x, 4.7+5.58*cos(b), z+5.58*sin(b))
                   for b in np.linspace(-1.2, 1.2, 7)], .79)
        m.cord("wax", c.ORANGE, [(x, 2, -12), (x, 4, -9), (x, 3, -6), (x, 4, -2), (x, 2, 1)], 1.37)
        m.dot("emit_wax", c.AMBER, (x, 5, -9), (.82, .5, .87))

    m.oval("bonnet", c.CREAM, (5, 9, -16), (8.7, 4.35, 5.8), .56, .57, lat=8, lon=16)
    m.box("grille", c.BRONZE, (5, 8.2, -21.45), (8, 4.55, 1.4), 2.16, .6, steps=2)
    for x in (2.7, 5, 7.3):
        m.oval("grille", c.DEEP, (x, 8.1, -22.13), (.65, 1.64, .34), lat=3, lon=6)
    # A crease under one headlamp pulls the smile up crookedly.
    m.cord("bonnet", c.RUST, [(-4, 6, -20), (-2, 5.8, -22), (0, 6.3, -21.4),
           (2, 5.24, -22.3), (8, 5.2, -22.3), (12, 5.8, -22), (14, 6, -20)], 1.13, 10)
    for s in (-1, 1):
        x = 5+s*6.35
        m.turn("lamps", (x, 9.55, -18), [(0, 2.8, c.RUST), (2, 3.25, c.BRASS), (3.4, 3, c.DEEP),
               (4, 2.45, c.DEEP), (4.32, 1.9, "")], 12, -Z)
        m.disc("emit_lights", c.TEAL, (x, 9.55, -22.2), Z, 1.53, 1.15, 12)
        m.dot("emit_lights", c.MINT, (x+.53, 10.14, -22.7), (.5, .5, .26))
        m.oval("bonnet", c.GOLD, (x, 5.63, -22.94), (.59, .5, .36), lat=3, lon=6)

    m.deck("cab", c.SAGE, (5, 8, -9), (17, 8.6, 9), 3, 1.4)
    m.oval("cab", c.SEA, (5, 15, -9), (8.27, 4.7, 5.21), .39, .42, lat=8, lon=16)
    for s in (-1, 1):
        for z in (-12, -6):
            m.cord("cab", c.CREAM, [(5+s*7.76, y, z) for y in (11, 19)], .72)
        m.cord("cab", c.BRONZE, [(5+s*8, 12, -11), (5+s*10.4, 13, -11)], .42)
        m.dot("cab", c.BISCUIT, (5+s*10.4, 14, -11), (1.13, 1.64, .72))
        m.cord("cab", c.SKY, [(4+s*3, 14, -14.25), (6+s*3, 16.8, -14.22)], .39)
    m.deck("roof", c.RUST, (5, 18.6, -9), (19.5, 1.6, 12), 4, .69)
    m.oval("roof", c.MILK, (5, 19.6, -9), (9.8, 1.72, 6.14), .61, .55, lon=16)
    m.deck("patch", c.HIDE, (4, 21.26, -9), (8, 1.08, 6), 1.77, .46)
    for z in (-11.6, -6.4):
        for x in (1.8, 4, 6.2):
            m.oval("patch", c.THREAD, (x, 21.77, z), (.29, .23, .59), lat=3, lon=6)

    m.deck("bed", c.RUST, (5, 6.4, 4), (20, 2.8, 17.8), 2.5, .85, 2)
    for s in (-1, 1):
        m.box("bed", c.SAGE, (5+9*s, 9, 4), (2, 4.6, 16), .9, .66)
        m.cord("bed", c.LEAF, [(5+9*s, 11, z) for z in (-4, 12)], .72)
        m.oval("bed", c.RED, (5+8*s, 8, 12.3), (1, 1, .77), lat=3, lon=6)
    m.box("bed", c.MOSS, (5, 8.7, 11.65), (18.3, 3.7, 2), 1.36, .69)
    # Three preserve jars, each with a dark hoop, a bung and a rope over its lid.
    for x, z, h in ((.7, .4, 17), (9.3, .4, 18), (5, 7, 19)):
        m.turn("casks", (x, 0, z), [(7.4, 3.1, c.CEDAR), (9, 4, c.IRON), (10, 4.1, c.HONEY),
               (h-3, 4, c.IRON), (h-2, 3.9, c.HIDE), (h-1, 3.3, c.IRON), (h, 3.54, c.GRAIN),
               (h+.26, 2.83, "")], 10)
        m.oval("casks", c.BARK, (x-1.5, h+.43, z-1), (.71, .61, .71), lat=3, lon=6)
        m.cord("casks", c.THREAD, [(x+v, y, z) for v, y in
               ((-4, 8), (-4, h-1), (-3.2, h+.4), (3.2, h+.4), (4, h-1), (4, 8))], .31)
    return m


def sighting_mark() -> Shop:
    m = Shop("sighting_mark")
    for s in (-1, 1):
        x = s*19
        m.deck("rails", c.BRONZE, (x, .72, 4.5), (14, 1.44, 63), 3, .62)
        for i in range(8):
            m.oval("rails", c.MILK if i%2 else c.ORANGE, (x, 1.54, -19+i*7), (6, .46, 3.48), .3, .38, lat=4, lon=8)
        m.oval("stops", c.SAGE, (x, 2.5, -25), (7, 2.5, 3.25), .54, .45)
        for dx in (-4.5, 4.5):
            m.disc("stops", c.GOLD, (x+dx, 4.5, -25), Y, .9, .85, 8)
        for z in (-25, 27):
            m.deck("anchors", c.IRON, (28.5*s, .52, z), (7, 1.04, 7.5), 2.9, .42, 1)
            m.disc("anchors", c.BRASS, (29*s, 1.8, z), Y, 2, 2.4, 8)
    for z, length in ((2, 19.8), (15.5, 3.8), (21.5, 2.98)):
        m.deck("arrow", c.ORANGE, (0, .42, z), (6, .84, length), 1.2, .32, 1)
        m.deck("arrow", c.MILK, (0, .79, z), (4, .42, length-.4), .71, .16, 1)
    for y, w, color in ((.43, 10, c.ORANGE), (.8, 8, c.MILK)):
        m.skin("arrow", color, [np.array([(x*k, y+dy, -10+(z+10)*k) for x, z in ((-w, -6), (w, -6), (0, -6-1.4*w))])
               for dy, k in ((-.19, .98), (0, 1), (.19, .98))], ends=True)
    m.turn("post", (23, 0, -32), [(0, 3.6, c.IRON), (2, 4, c.BRASS), (3, 4, c.MOSS),
           (4, 2.5, c.MOSS), (11, 2.5, c.BRONZE), (13, 3, c.SAGE), (19, 2.5, "")])
    m.box("plate", c.PINE, (23, 17.5, -29), (18, 9, 2.6), 2, .68)
    m.box("plate", c.MILK, (23, 17.5, -27.59), (16, 7, 1.18), 1.24, .38)
    for x in (14.65, 31.35):
        m.dot("plate", c.GOLD, (x, 17.5, -27.67), (.55, .55, .43))
    return m


MODELS = {f.__name__: f for f in (barrel_pump, barrel_weight, barrel_beam, barrel_tank, well_pipe, marmalade_rover, sighting_mark)}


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
            sheet(m, 25 if name == "sighting_mark" else 155, 620)


if __name__ == "__main__":
    main()
