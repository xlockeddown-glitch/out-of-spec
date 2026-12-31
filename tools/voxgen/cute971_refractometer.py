"""Jeweler's bench. Ten units to a meter, eyecup toward +Z before placement."""
from math import tau

import numpy as np

from glb_joints import _read, _write
from prop497_kit import FRONT, I3, OUT, SIDE, Prop, ball, pill, plate, rgb, turned, unit

GOLD, PALE, BRONZE = "#F3B755", "#FFE4A1", "#B5662E"
INK, TEAL, JADE = "#102937", "#106063", "#23908B"
OAK, WALNUT, HONEY = "#AF5E39", "#683637", "#E79A58"


class Bench(Prop):
    def bake(self):
        super().bake()
        # Lift the reflected light in the shaded corner of the dome.
        for bit in self.bits:
            c = bit[5]
            bit[5] = c**1.55 if bit[1] != "metal" else c**1.35

    def molding(self, color, at, width, depth, radius, height, bevel, finish="satin", rot=I3):
        outline = pill(width, depth, radius, 5)
        self.put(color, plate(outline, 0, height, bevel, rot @ FRONT.T, at), finish)

    def bench(self):
        for x in (-1.86, 1.86):
            for z in (-1.38, 1.38):
                foot = (x, 0, z)
                self.lathe(OAK, [(0, 0), (.21, 0), (.26, .14), (.22, .35), (.18, .47),
                                 (.21, 1), (.28, 3.15), (.33, 3.35), (.29, 3.57), (.3, 4.4)],
                           foot, sides=10, e=0, tint=lambda p, n: 1 + .18*n[:, 0])
                for y, r in [(.24, .26), (3.55, .32)]:
                    self.lathe(GOLD, [(r-.04, y), (r, y+.02), (r, y+.12), (r-.04, y+.14)],
                               foot, sides=10, e=0, finish="metal")
        self.box(WALNUT, (0, 1.02, 0), (4.28, .3, 3.31), .14, seg=2)
        self.molding(OAK, (0, 1.12, 0), 4.22, 3.25, .4, .14, .08)
        self.box(WALNUT, (0, 4.03, 0), (4.39, .84, 3.39), .25, seg=2)
        for side in (-1, 1):
            self.box(OAK, (0, 4.03, side*1.7), (3.25, .67, .18), .09, seg=2)
            self.knob((0, 4.03, side*1.77), .12, GOLD, FRONT if side > 0 else FRONT.T)
        self.box(OAK, (0, 4.63, 0), (4.96, .54, 3.96), .26, seg=3)
        self.molding(GOLD, (0, 4.61, 0), 5.0, 4.0, .265, .08, .03, "metal")
        self.molding(HONEY, (0, 4.79, 0), 4.94, 3.94, .42, .21, .14)
        self.molding(WALNUT, (0, 4.98, 0), 4.56, 3.56, .37, .04, .02)

    def case(self):
        for y, w, d, h, r, color in [(5, 3.29, 2.54, .23, .1, INK),
                                     (5.19, 3.23, 2.49, .13, .06, GOLD),
                                     (5.27, 3.15, 2.4, .99, .32, TEAL),
                                     (6.14, 3, 2.27, .15, .08, GOLD),
                                     (6.24, 2.96, 2.24, .18, .12, JADE)]:
            self.molding(color, (-.54, y, -.19), w, d, .58, h, r, "metal" if color == GOLD else "gloss")
        # Ivory rule beside the focusing wheel.
        self.put(PALE, plate(pill(1.38, .34, .16, 4), 1, 1.05, .035, at=(-1, 5.71, 0)))
        for i in range(-6, 7):
            h = .2 if i % 3 == 0 else .11
            self.put("#BA3E39" if i == 0 else INK, plate([(-.017, 0), (.017, 0), (.017, h), (-.017, h)],
                                                         1.045, 1.056, .005, at=(-1+i*.095, 5.58, 0)))
        dial = (.27, 5.73, .96)
        self.lathe(BRONZE, [(.34, 0), (.37, .08), (.34, .16), (0, .16)], dial, FRONT, 16, "metal", 0)
        self.lathe(GOLD, [(.26, .1), (.29, .15), (.29, .36), (.25, .42), (0, .42)], dial, FRONT, 20, "metal", 0)
        self.lathe(INK, [(.19, .41), (.17, .44), (0, .45)], dial, FRONT, 16, e=0)
        self.box(PALE, (.27, 5.85, 1.41), (.043, .19, .04), .02)
        # Brass-edged ventilation slots on the wall side of the instrument.
        for i in range(-2, 3):
            x = -.54 + i*.25
            self.put(GOLD, plate(pill(.155, .55, .075, 3), 0, .055, .02, FRONT @ FRONT, (x, 5.72, -1.36)), "metal")
            self.put(INK, plate(pill(.1, .48, .05, 3), 0, .02, .01, FRONT @ FRONT, (x, 5.72, -1.4)))

    def ocular(self):
        tilt = turned(.79, 0)
        base = (-1.24, 6.21, .14)
        for color, profile in [
            (INK, [(.66, -.22), (.66, .13), (.53, .48), (.45, .52), (.42, 1.49)]),
            (GOLD, [(.48, .46), (.55, .49), (.55, .62), (.44, .67)]),
            (TEAL, [(.45, .63), (.46, .68), (.46, 1.18), (.44, 1.2)]),
            (GOLD, [(.44, 1.08), (.48, 1.11), (.48, 1.17), (.44, 1.2)]),
            (GOLD, [(.43, 1.33), (.59, 1.45), (.61, 1.58), (.56, 1.66), (.38, 1.66), (.36, 1.51)]),
            (INK, [(.56, 1.61), (.55, 1.7), (.49, 1.74), (.39, 1.71), (.36, 1.58)])]:
            self.lathe(color, profile, base, tilt, 24, "metal" if color == GOLD else "gloss", 0)
        self.lathe(INK, [(.38, 1.57), (.32, 1.63), (0, 1.68)], base, tilt, 24, "gloss", 0,
                   tint=lambda p, n: rgb(INK) + np.clip((p[:, 1:2]-7.2)*2, 0, 1)*rgb("#42C4C4"))
        self.put("#FFFCEC", ball(base + tilt @ [-.16, 1.663, -.15], (.09, .016, .045), 5, 8, tilt), "gloss")

    def prism(self):
        at = (.17, 6.41, -.18)
        self.lathe(GOLD, [(.6, 0), (.62, .06), (.57, .13), (0, .13)], at, sides=20, finish="metal", e=0)
        self.lathe("#94F2F9", [(.49, .12), (.49, .19), (.44, .23), (0, .23)], at, sides=20, finish="gloss", e=0)
        # A ruby with a flat contact face and staggered crown facets.
        a = np.arange(8)*tau/8
        rows = [np.c_[r*np.cos(a+t), np.full(8, y), r*np.sin(a+t)] + at
                for r, y, t in [(.18, .23, 0), (.36, .45, .32), (.21, .68, 0), (0, .68, 0)]]
        for lo, hi in zip(rows, rows[1:]):
            for i in range(8):
                for p in (np.array([lo[i-1], hi[i-1], lo[i]]), np.array([lo[i], hi[i-1], hi[i]])):
                    if np.array_equal(p[1], p[2]):
                        continue
                    n = unit(np.cross(p[1]-p[0], p[2]-p[0]))
                    color = self.rng.choice(["#BC0847", "#FF3260", "#FC7193", "#910D48", "#FFB7AC"])
                    self.put(color, (p, np.tile(n, (3, 1)), [[0, 1, 2]]), "gloss")
        # Cover tipped up on its hinge, with a recessed lining.
        self.lathe(BRONZE, [(.12, -.46), (.12, .46), (0, .46)], (.17, 6.56, -.8), SIDE, 10, "metal", 0)
        tilt = turned(-1.08, 0)
        lid = np.array([.17, 6.56, -.8]) + tilt @ [0, 0, .61]
        self.lathe(GOLD, [(0, 0), (.57, 0), (.63, .05), (.61, .16), (.43, .26), (0, .29)],
                   lid, tilt, 20, "metal", 0)
        self.lathe(TEAL, [(0, -.025), (.48, -.025), (.5, .01)], lid, tilt, 20, e=0)
        # An enamel medallion and a four-point star on the crown.
        self.lathe(TEAL, [(.42, .25), (.4, .3), (0, .3)], lid, tilt, 20, "gloss", 0)
        for i in range(4):
            self.put(PALE, plate([(-.095, 0), (0, .35), (.095, 0)], .3, .32, .012,
                                 tilt @ turned(i*tau/4) @ FRONT.T, lid), "metal")

    def tray(self):
        for y, w, d, h, color in [(5, 1.12, 1.94, .24, BRONZE), (5.2, 1.16, 1.97, .12, GOLD),
                                  (5.28, 1, 1.81, .08, "#612347")]:
            self.molding(color, (1.68, y, .32), w, d, .27, h, .06, "satin" if y > 5.2 else "metal")
        self.box("#6EC4DC", (1.68, 5.39, .32), (.7, .1, 1.07), .05, "gloss")
        self.box("#D1FFFF", (1.68, 5.59, .32), (.75, .47, 1.12), .09, "glass", seg=2)
        for side in (-1, 1):
            self.box("#E8FFFF", (1.68, 5.802, .32+side*.49), (.63, .034, .035), .016, "gloss")
            self.box("#E8FFFF", (1.68+side*.31, 5.802, .32), (.035, .034, .97), .016, "gloss")


def build():
    model = Bench("gem_refractometer")
    model.bench()
    model.case()
    model.ocular()
    model.prism()
    model.tray()
    model.write()
    path = OUT / (model.name + ".glb")
    doc, blob = _read(path)
    for mat in doc["materials"]:
        if mat["name"] == "metal":
            mat["pbrMetallicRoughness"]["metallicFactor"] = .25
    _write(path, doc, blob)


if __name__ == "__main__":
    build()
