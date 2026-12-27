"""Run python tools/voxgen/cute_marmalade.py [names ...] [--sheet]."""
from __future__ import annotations

import argparse
from math import cos, sin, tau
from pathlib import Path

import numpy as np

import build_marmalade as c
import build_maybe as b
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


# Where light catches the spill: start and length as fractions of its edge,
# then ripples as centre x and z, radius, first angle and sweep.
STREAKS = ((.405, .07), (.505, .07), (.60, .075), (.725, .065), (.83, .095), (.985, .05), (.05, .025))
RIPPLES = ((-13, 11, 5, 2.5, 2.2), (-18, -6, 5.6, 3.3, 1.9), (13, 14.5, 5.2, 3.6, 2), (-4, 14, 4, 2.9, 2.4))


def tide_line(sides: int) -> np.ndarray:
    """Edge of the spill: round lobes run together, with more points where it bends."""
    a = np.arange(720)*tau/720
    reach = [a*0 + 19.5]
    for turn, far, r in ((18, 18, 8), (58, 17.5, 7), (117, 18.5, 8), (157, 19, 7.8),
                         (220, 18.5, 8.2), (254, 17.5, 6.6), (309, 18, 8.6)):
        off = a - turn*tau/360
        reach.append(far*np.cos(off) + np.sqrt(np.maximum(r*r - (far*np.sin(off))**2, 0)))
        reach[-1][(np.cos(off) < 0) | (abs(far*np.sin(off)) >= r)] = 0
    r = 1.1*np.log(np.exp(np.array(reach)/1.1).sum(0))
    for _ in range(40):
        r = (np.roll(r, 1) + 2*r + np.roll(r, -1))/4
    shore = np.c_[r*np.cos(a), a*0, -r*np.sin(a)]
    step = np.roll(shore, -1, axis=0)-shore
    bend = np.linalg.norm(np.roll(unit(step), -1, axis=0)-unit(step), axis=1)
    walk = np.r_[0, np.cumsum(np.linalg.norm(step, axis=1) + 12*bend)]
    at = np.arange(sides)*walk[-1]/sides
    return np.c_[[np.interp(at, walk, np.r_[v, v[0]]) for v in shore.T]].T


def mound(m: Shop, part: str, rows: list[np.ndarray], colors: list[str], hub: bool = False) -> None:
    """Rolled sides between a flat foot and a flat top. A lobed outline needs a hub for its fans."""
    m.skin(part, [(i+1, color) for i, color in enumerate(colors)], rows)
    n = len(rows[0])
    fan = [(n, i, (i+1) % n) for i in range(n)] if hub else [(0, i, i+1) for i in range(1, n-1)]
    for row, color, up in ((rows[0], colors[0], -Y), (rows[-1], colors[-1], Y)):
        if hub:
            row = np.vstack([row, row[0, 1]*Y])
        m.add(part, color, (row, np.tile(up, (len(row), 1)), fan))


def glint(m: Shop, color: str, rim: np.ndarray, root: Point) -> None:
    """A thin pool of light. Its sides taper to one root buried in the jam."""
    n = len(rim)
    order = [k//2 if k % 2 == 0 else n-1-k//2 for k in range(n)]
    m.add("emit_wax", color, (rim, np.tile(Y, (n, 1)), list(zip(order, order[1:], order[2:]))))
    sides = np.array([(p, root, q) for p, q in zip(rim, np.roll(rim, -1, axis=0))])
    out = unit(np.cross(sides[:, 1]-sides[:, 0], sides[:, 2]-sides[:, 0]))
    m.add("emit_wax", color, (sides.reshape(-1, 3), np.repeat(out, 3, axis=0), np.arange(3*n).reshape(-1, 3)))


def spill(m: Shop) -> None:
    fine = tide_line(400)
    inward = unit(np.cross(Y, np.roll(fine, -1, axis=0)-np.roll(fine, 1, axis=0)))
    shore = np.arange(64)*400//64

    def line(at: np.ndarray, inset: np.ndarray | float, y: float) -> np.ndarray:
        return fine[at] + (inset*inward[at].T).T + y*Y

    def ring(at: Point, r: float, y: float, sides: int) -> np.ndarray:
        a = np.arange(sides)*tau/sides
        return at + r*np.c_[np.cos(a), a*0, -np.sin(a)] + y*Y

    # A dark rolled lip stands a little proud of the jam it holds in.
    mound(m, "wax", [line(shore, inset, y) for inset, y in ((0, 0), (1.5, 1.72), (3.2, 1.3))],
          [c.PEEL, c.ORANGE], True)

    # Beads of light bend along the shore, their outer edge leaning on the lip.
    t = -np.cos(np.linspace(0, np.pi, 7))
    swell = np.sqrt(np.maximum(1-t*t, 0))
    for start, length in STREAKS:
        at = np.round((start + length*(t+1)/2)*400).astype(int) % 400
        rim = np.vstack([line(at, 3-.85*swell, 1.68), line(at, 3+.85*swell, 1.5)[-2:0:-1]])
        glint(m, c.LEMON, rim, line(at[3:4], 3, .1)[0])
    for x, z, r, start, sweep in RIPPLES:
        b = start + sweep*(t+1)/2
        across = np.c_[np.cos(b), b*0, np.sin(b)][::-1]
        rim = np.vstack([(r+.75*swell)[:, None]*across, ((r-.75*swell)[:, None]*across)[-2:0:-1]])
        at = np.array([x, 1.45, z])
        glint(m, c.AMBER, rim+at, at+r*across[3]-1.3*Y)
    # Fat bubbles in the jam, then the drops that got away.
    for x, z, r in ((-18, -6, 3), (-13, 11, 2.2), (13, 14.5, 2.8)):
        at = np.array([x, 0, z])
        mound(m, "wax", [ring(at, r, 1, 9), ring(at, .8*r, 1.3+.45*r, 9), ring(at, .3*r, 1.3+.7*r, 9)], [c.JAM, c.JAM])
        glint(m, c.LEMON, ring(at-.2*r*X, .36*r, 1.4+.7*r, 7), at+Y)
    for x, z, r in ((-28, -6, 2), (28, -6, 2), (1, 28, 2), (3, -28, 2)):
        at = np.array([x, 0, z])
        mound(m, "wax", [ring(at, r, 0, 12), ring(at, .66*r, .45*r, 12)], [c.PEEL])
        glint(m, c.AMBER, ring(at, .5*r, .53*r, 7), at+.1*Y)


def marmalade_rover() -> Shop:
    m = Shop("marmalade_rover")
    spill(m)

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


def gauge(m: Shop, center: Point, radius: float, part: str, ticks: int) -> None:
    x, y, z = center
    m.turn("dial", center, [(-radius, radius*.8, b.DEEP), (-2, radius, b.BRASS), (-.5, radius, b.GOLD),
           (-.1, radius*.86, b.IVORY), (0, radius*.75, "")], 24, -Z)
    for a in np.linspace(-1.96, 1.96, ticks):
        m.oval("dial", b.IRON, (x+.69*radius*sin(a), y+.69*radius*cos(a), z-.14),
               (.36, .81, .25), axis=(sin(a), cos(a), 0), lat=3, lon=6)
    if m.name == "maybe_heater":
        # The live number occupies the middle of this face.
        m.cord(part, b.RED, [(x-1, y+2.8, z-.32), (x-2.6, y+4.9, z-.32)], .39)
    else:
        m.cord(part, b.BERRY, [(x, y-1, z-.47), (x-2.3, y+3.6, z-.47)], .48)
        m.disc(part, b.POLISHED, (x, y-1, z-.6), Z, 1.22, 1.2, 12)


def maybe_scale() -> Shop:
    m = Shop("maybe_scale")
    m.deck("base", b.TEAL, (0, 2.5, 1), (27.5, 5, 21.6), 5, 1.6)
    m.deck("base", b.POLISHED, (0, 3.4, 1), (28, .82, 22), 4.6, .32)
    m.turn("post", (0, 0, 5), [(4, 5.7, b.SEA), (6, 5.5, b.GOLD), (8, 4, b.TEAL), (23, 3, "")], 12)
    gauge(m, (0, 24, 0), 8, "needle", 9)
    m.cord("beam", b.BRASS, [(-9, 8, -3), (9, 9, -3)], 1.3)
    m.disc("pivot", b.DEEP, (0, 9, -1), Z, 3.2, 9)
    m.disc("pivot", b.GOLD, (0, 9, -5.7), Z, 2, 1, 12)
    for x, y, color in ((-9, 12, b.BERRY), (9, 13, b.TEAL)):
        m.turn("pan", (x, y, -3), [(-5, 2, b.COPPER), (-3, 3, b.BRASS), (-1, 5, b.GOLD), (0, 4.7, "")])
        m.turn("turnip", (x, y, -3), [(-.3, 1, b.CREAM), (2, 3.3, b.IVORY), (4, 4, b.PEACH),
               (5.5, 3.6, b.BERRY), (7, 1.8, "")], 12)
        for s in (-1, 1):
            m.oval("leaves", b.LEAF if s < 0 else b.BEAN, (x+s, y+8, -3), (1.3, 2.9, 1),
                   .82, axis=(s*.61, 1, 0), lat=4, lon=8)
        m.cord("flags", b.WOOD, [(x, y-1, 1), (x, y+15, 1)], .49)
        m.box("flags", color, (x+x/4, y+13, 1), (4.65, 3, 1), 1, .36)
        m.dot("flags", b.MILK, (x+x/4, y+13, .48), (.61, .61, .27))
    m.oval("cushion", b.IVORY, (0, 6, -8.6), (4.8, 2, 2.3), .47)
    for s in (-1, 1):
        m.cord("ribbons", b.RED, [(s, 6, -10), (3*s, 2, -10.6)], .76)
    m.disc("rosette", b.BERRY, (0, 6, -10), Z, 3, 2)
    m.disc("rosette", b.GOLD, (0, 6, -11), Z, 1.72, 2)
    return m


def maybe_heater() -> Shop:
    m = Shop("maybe_heater")
    for s in (-1, 1):
        for z in (-4, 8):
            m.turn("feet", (9*s, 0, z), [(0, 2.4, b.IRON), (1, 2.8, b.POLISHED), (4, 2.2, "")], 8)
        for z in (-1, 2, 5):
            m.dot("fins", b.SEA, (12.76*s, 13, z), (1.24, 5.7, 1.25))
    m.deck("stove", b.TEAL, (0, 14, 2.5), (26, 22, 18.35), 6, 3.7, 5)
    for y in (5, 21):
        m.deck("stove", b.POLISHED if y == 5 else b.SEA, (0, y, 2.5), (26.68, 1.6, 19), 6.3, .68)
    m.turn("flue", (6, 0, 5), [(23, 5, b.DEEP), (26, 5, b.POLISHED), (27, 3.7, b.BRASS),
           (30, 3.7, b.BRASS), (31, 5, b.SUN), (32, 4.4, b.IRON), (32, 3.1, "")])
    m.disc("knob", b.GOLD, (-6, 25, 5), Y, 3.8, 3)
    m.disc("knob", b.RED, (-6, 27, 5), Y, 3, 4)
    m.dot("knob", b.IVORY, (-6, 29, 4), (.46, .2, 1.2))
    m.box("grille", b.IRON, (0, 7.2, -8.35), (21, 6.5, 5.3), 2.7, .78)
    for x in range(-8, 9, 2):
        m.dot("coals", b.RED if x%4 else b.HONEY, (x, 6.9, -10.9), (1, 1.6+x%3*.25, .51))
    for x in range(-9, 10, 2):
        m.cord("grille", b.POLISHED, [(x, 5, -11.54), (x, 9.4, -11.54)], .46)
    for y in (5, 9.4):
        m.cord("grille", b.BRASS, [(-9.5, y, -11.33), (9.5, y, -11.33)], .62)
    # Leave a pale field behind the live reading.
    gauge(m, (0, 18, -7.65), 8.8, "needle", 5)
    return m


def maybe_chute() -> Shop:
    m = Shop("maybe_chute")
    m.disc("pipe", b.PATINA, (-7, 12, 10), Z, 9, 4)
    m.cord("pipe", b.CREAM, [(-7, 12, 10), (-7, 13, 5), (-7, 16, 1), (-7, 21, -1), (-7, 24, -1)], 6, 16)
    m.turn("pipe", (-7, 0, -1), [(21, 7, b.BRASS), (24, 7, b.GOLD), (25, 6, b.CREAM),
           (32, 6, b.PATINA), (33, 7, b.COPPER), (36, 7, "")])
    m.turn("mouth", (-7, 0, -1), [(35, 7, b.BRASS), (39, 9, b.POLISHED), (41, 11, b.GOLD),
           (43, 11, b.SUN), (44, 10, b.GOLD), (44, 9, b.COPPER), (42, 8, b.WOOD), (38, 6, b.INK),
           (37, 5, "")], 24)
    m.box("mail", b.MILK, (-7, 28, -7), (7, 5, 1), 1, .38)
    m.cord("mail", b.TOAST, [(-10, 30, -7.52), (-7, 28, -7.52), (-4, 30, -7.52)], .37)
    m.dot("mail", b.BERRY, (-7, 28, -7.8), (.8, .8, .46))
    m.turn("scale", (8, 0, -2), [(0, 8, b.DEEP), (2, 8.51, b.SEA), (4, 8, b.JADE),
           (5, 7.5, b.SEA), (12, 7, b.DEEP), (14, 4, b.BRASS), (18, 3, "")])
    gauge(m, (8, 8, -10.8), 7.6, "dial", 9)
    m.turn("pan", (8, 0, -2), [(17, 6, b.COPPER), (19, 9.6, b.GOLD), (20, 9, "")])
    m.deck("tray", b.MAPLE, (9, 20.37, -2), (18, 1.26, 15), 3, .52)
    m.deck("parcel", b.TOAST, (8, 25.5, -2), (14, 9, 11), 2.5, 1.35)
    m.deck("parcel", b.CEDAR, (8, 28, -2), (14.2, 1, 11.2), 2.47, .36)
    for axis, r in ((X, 7), (Z, 5.5)):
        m.cord("string", b.MILK, [8*X-2*Z+axis*u+y*Y for u, y in
               ((-r, 21), (-r, 29), (1-r, 30), (r-1, 30), (r, 29), (r, 21))], .56)
    for s in (-1, 1):
        m.cord("string", b.IVORY, [(8, 30, -2), (8+2.4*s, 32.3, -2), (8+3.7*s, 32, -2), (8+3.8*s, 30.6, -2), (8+2.2*s, 30, -2.4)], .48)
    m.box("tag", b.CREAM, (4, 26, -7.5), (4, 4, 1), .87, .4)
    m.dot("tag", b.BERRY, (4, 26, -8), (1, 1, .3))
    return m


def maybe_door() -> Shop:
    m = Shop("maybe_door")
    for s in (-1, 1):
        m.deck("feet", b.WOOD, (11.5*s, 1.45, 0), (5, 2.9, 24), 2.4, .86)
        m.box("frame", b.WOOD, (11.5*s, 16, 0), (3, 27, 6), 1.42, .68)
        for z in (-8, 8):
            m.disc("feet", b.POLISHED, (11.5*s, 3, z), Y, 1, .72, 8)
        m.disc("rollers", b.IRON, (6*s, 28, -6), Z, 1.92, 2.4, 12)
        m.disc("rollers", b.GOLD, (6*s, 28, -7), Z, 1, 1.6, 8)
        m.box("braces", b.STEEL, (6*s, 25.7, -5.6), (2, 5, 2.1), .8, .5)
        m.box("straps", b.SEA, (.5, 15+9*s, -6.1), (18.6, 1.5, 1), .71, .42)
    m.box("frame", b.HONEY, (0, 30, 0), (28, 4, 7), 1.86, .85)
    for y in (1.5, 28.57):
        m.box("rail", b.SLATE, (0, y, -3.3), (19 if y < 2 else 25, 3, 3.4), 1, .4)
    # The leaf passes in front of the jamb. Everything on it travels with the rollers.
    m.box("panel", b.SILVER, (.5, 15, -5.05), (19, 24, 2.5), 2, .79, steps=4)
    m.disc("sun", b.SUN, (2.5, 18.5, -6.45), Z, 2.65, .9, 20)
    for a in np.arange(8)*tau/8:
        m.dot("sun", b.GOLD, (2.5+4*cos(a), 18.5+4*sin(a), -6.37), (.58, .64, .32))
    m.box("thermometer", b.POLISHED, (-5.5, 15, -6.58), (4.6, 14, 1.2), 2.1, .5)
    m.box("thermometer", b.IVORY, (-5.5, 15, -7.25), (3, 12, .8), 1.45, .32)
    m.cord("thermometer", b.BERRY, [(-5.5, y, -7.64) for y in (9, 17)], .5)
    m.disc("thermometer", b.BERRY, (-5.5, 9, -7.6), Z, 1.65, 1.2)
    for y in (12, 15, 18):
        m.dot("thermometer", b.IRON, (-4.5, y, -7.67), (.47, .22, .2))
    m.cord("handle", b.GOLD, [(6, 8, -6), (6, 8, -9), (6, 13, -9), (6, 13, -6)], .85, 10)
    return m


def maybe_kettle() -> Shop:
    m = Shop("maybe_kettle")
    for x in (-7, 1):
        for z in (-4, 4):
            m.disc("feet", b.BRASS, (x, 1.6, z), Y, 1.5, 3.2, 10)
    m.turn("enamel", (-3, 0, 0), [(2, 5, b.DEEP), (3, 6.7, b.SEA), (5, 7.66, b.SEA),
           (7, 8, b.TEAL), (9, 7.74, b.TEAL), (11, 6.25, b.TEAL), (12, 4, "")], 24)
    for a in np.arange(5)*tau/5:
        m.dot("flower", b.IVORY, (-3.92+1.32*sin(a), 7+1.32*cos(a), -7.67), (.78, .78, .32))
    m.dot("flower", b.GOLD, (-3.92, 7, -7.8), (.88, .88, .2))
    for s in (-1, 1):
        m.dot("flower", b.LIME, (-3.92+s, 4.86, -7.45), (.78, .49, .39))
    m.dot("shine", b.MINT, (1.52, 8.6, -6.27), (.71, .93, .48))
    m.turn("lid", (-3, 0, 0), [(11, 5.6, b.BRASS), (12, 5.4, b.GOLD), (13, 3.9, b.PATINA),
           (13.5, 1, b.BRASS), (14.5, 2, b.SUN), (15.5, 1.3, "")])
    m.cord("spout", b.POLISHED, [(2, 6, 0), (5, 7, 0), (8, 10, 0), (8.7, 12, 0)], 2, 12)
    m.disc("whistle", b.GOLD, (8.8, 12.5, 0), Y, 2.2, 3)
    m.dot("whistle", b.INK, (8.8, 14, 0), (.96, .19, .48))
    m.cord("lever", b.BERRY, [(8, 13, 0), (6, 14.5, 0)], .72)
    m.cord("handle", b.BRASS, [(-3+6.9*cos(a), 10+9*sin(a), 0) for a in np.linspace(0, tau/2, 17)], 1, 12)
    for x in (-9.5, 3.5):
        m.disc("hinges", b.PATINA, (x, 10.5, 0), Z, 1.5, 3.7)
        m.disc("hinges", b.SUN, (x, 10.5, -1.85), Z, .76, .45)
    for y in (11, 12.5, 14):
        m.disc("spring", b.GOLD, (-9.75+(y-11)*.19, y, 0), Y, 1.25, .84, 12)
    return m


def maybe_old_thermometer() -> Shop:
    m = Shop("maybe_old_thermometer")
    m.box("plate", b.POLISHED, (0, 8.5, .62), (7, 17, 2.76), 3.3, .83, steps=5)
    m.box("scale", b.IVORY, (0, 8.6, -.8), (5.4, 14.8, .67), 2.5, .26, steps=4)
    m.box("tube", b.ICE, (0, 10, -1.16), (2.4, 12, .58), 1, .2)
    for y in (6, 8, 10, 12, 14):
        for x in ([-1.91] if y%4 == 0 else [-1.91, 1.91]):
            m.dot("ticks", b.IRON, (x, y, -1.2), (.66, .29, .23))
    for start, end in ((4, 12.1), (13.9, 15.7)):
        m.cord("thread", b.SCARLET, [(0, start, -1.53), (0, end, -1.53)], .43, 10)
    m.cord("gap", b.WHITE, [(0, 12, -1.54), (0, 14, -1.54)], .46, 10)
    m.disc("bulb", b.SCARLET, (0, 3.5, -1.3), Z, 2.12, 1.4, 20)
    m.turn("ring", (0, 17.75, .5), [(-.5, 1.31, b.BRASS), (-.6, 1.98, b.GOLD), (0, 2.25, b.SUN),
           (.6, 1.98, b.BRASS), (.5, 1.31, b.BRASS), (0, 1.17, b.GOLD), (-.5, 1.31, "")], 20, Z, True)
    return m


def field_meter_fm3() -> Shop:
    from build_models import METROLOGY_LAB
    m = Shop("field_meter_fm3")
    p = METROLOGY_LAB[m.name][0]
    for y, color in ((.84, "Y2"), (2.23, "Y1")):
        m.deck("prop", p[color], (0, y, 0), (6, 1.68, 10), 1.45, .62, 4)
    m.deck("prop", p["F1"], (0, 2.82, -.1), (4.65, .54, 8.4), .95, .24)
    m.deck("prop", p["S"], (0, 3.01, 2.5), (4, .32, 3), .42, .19)
    m.disc("prop", p["K1"], (0, 3.42, -1), Y, 1.47, .84, 20)
    m.cord("prop", p["F1"], [(-.8, 3.8, -.2), (.8, 3.8, -1.8)], .2, 8)
    for x in (-1.46, 1.46):
        m.disc("prop", p["S"], (x, 3.26, -3.35), Y, .56, .54, 12)
        m.disc("prop", p["K1"], (x, 3.23, .39), Y, .42, .48, 12)
    return m


def maybe_choir() -> Shop:
    m = Shop("maybe_choir")
    colors = (b.TEAL, b.GOLD, b.BEAN, b.PLUM, b.RED, b.IVORY, b.SEA, b.LEAF)
    for row, (y, z) in enumerate(((4, -.5), (17, 8))):
        h = y-4*row
        m.deck("riser", b.WOOD, (0, y-h/2, 3+4.5*row), (28, h, 18-9*row), 2.4, .82, 2)
        m.cord("riser", b.HONEY, [(x, y-.87, z-5) for x in (-12, 12)], .78)
        for x in (-11.5, 11.5):
            m.oval("studs", b.GOLD, (x, y-1, z-5.74), (.55, .55, .35), lat=3, lon=5)
        for i, x in enumerate((-10.5, -3.5, 3.5, 10.5)):
            m.oval("bulbs", b.SCARLET, (x, y+3.21, z), (3, 3.21, 3), .7, lat=4, lon=10)
            m.disc("scarves", colors[row*4+i], (x, y+6.45, z), Y, 2.84, 2.1, 6)
            for s in (-1, 1):
                m.oval("faces", b.INK, (x+s*1.14, y+4.2, z-2.54), (.39, .54, .46), lat=3, lon=5)
            m.oval("faces", b.WINE, (x, y+2.45, z-2.85), (.84, 1.12, .52), lat=4, lon=8)
            m.disc("tubes", b.ICE, (x, y+11, z), Y, 1.45, 8, 6)
            m.cord("thread", b.SCARLET, [(x, y+j, z-1.34) for j in (7, 12)], .36, 4)
            for j in (9, 11, 13):
                m.oval("ticks", b.SEA, (x-.87, y+j, z-1.12), (.48, .23, .35), lat=3, lon=4)
            m.oval("glints", b.WHITE, (x+.89, y+12, z-1.05), (.28, 1.67, .38), lat=3, lon=4)
    m.deck("cushion", b.PLUM, (0, 3, -9), (12, 6, 6), 2.5, 1.9)
    for x in (-6, 6):
        m.dot("tassels", b.GOLD, (x, 3, -9), (1.4, 1.42, 1))
    return m


def maybe_cannon() -> Shop:
    m = Shop("maybe_cannon")
    for s in (-1, 1):
        x = 10*s
        m.deck("runners", b.WALNUT, (x, 1.95, 1.5), (5, 3.9, 21), 2.4, 1, 2)
        for z in (-6, 9):
            m.cord("straps", b.SEA, [(x-2.4, 3.45, z), (x+2.4, 3.45, z)], .84)
        m.oval("stand", b.WOOD, (x, 9, 1), (2, 8, 5), .43, .55, lat=6, lon=12)
        m.turn("pivot", (x, 14, 1), [(-3, 3, b.DEEP), (1, 4.2, b.TEAL), (3, 3.7, b.GOLD), (4, 2, "")], 12, s*X)
    m.box("stand", b.HONEY, (0, 3, 10), (21, 4, 4), 1.6, .7)
    axis = np.array([0, .8, -.6])
    center = np.array([0, 14, 1])
    m.turn("barrel", center, [(-8, 4, b.PATINA), (-6, 6, b.POLISHED), (7, 6.3, b.BRASS),
           (9, 7, b.GOLD), (11, 7.8, b.SUN), (12, 7.25, b.POLISHED), (12, 5, b.PATINA),
           (10, 4.9, b.PATINA), (6, 4.6, "")], 24, axis)
    m.disc("bore", b.IRON, center+axis*6, axis, 4.7, .65)
    m.disc("gasket", b.DEEP, center, axis, 7.85, 7)
    m.disc("clamp", b.GOLD, center, axis, 9.4, 5, 20)
    m.disc("bolt", b.STEEL, (1, 9, -5.7), X, 1.95, 12, 12)
    m.cord("sight", b.IRON, [(6, 17, -2), (9.5, 19.5, -5), (9.5, 19.5, -9)], 2.4, 10)
    m.disc("emit_aim", b.RED, (9.5, 19.5, -9), Z, 1.6, 1.6, 12)
    m.dot("emit_aim", b.PEACH, (10, 20, -9.8), (.57, .59, .29))
    m.cord("feed", b.SEA, [(-3, 13, 4), (-7, 19, 5)], 2.6, 10)
    m.turn("hopper", (-7, 0, 5), [(17, 3, b.TEAL), (21, 3.7, b.BRASS), (22, 4.4, b.SEA),
           (26, 6, b.TEAL), (28, 6.7, b.GOLD), (30, 6.8, b.WOOD), (30, 5.5, "")])
    for i, color in enumerate((b.RED, b.LEAF, b.IVORY, b.HONEY, b.BERRY, b.LIME, b.MINT)):
        a = i*tau/7
        r = 3.64 if i < 6 else 0
        m.dot("beans", color, (-7+r*cos(a), 30 if r else 30.5, 5+r*sin(a)), (1.74, 1.5, 1.56))
        m.dot("barrel", color, center+axis*8+6.6*(X*cos(a)+np.array([0, .6, .8])*sin(a)), (.91, 1, 1))
    return m


MODELS = {f.__name__: f for f in (barrel_pump, barrel_weight, barrel_beam, barrel_tank, well_pipe,
          marmalade_rover, sighting_mark, maybe_scale, maybe_heater, maybe_chute, maybe_door,
          maybe_kettle, maybe_old_thermometer, field_meter_fm3, maybe_choir, maybe_cannon)}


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
