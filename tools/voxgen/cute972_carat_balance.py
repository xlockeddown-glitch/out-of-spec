"""Hydrostatic balance on the jeweler's bench. Ten units per meter, dial toward +Z."""
from math import cos, sin, tau

import numpy as np

from cute971_refractometer import Bench, BRONZE, GOLD, HONEY, INK, OAK, PALE, TEAL, WALNUT
from glb_joints import _read, _write
from prop497_kit import FRONT, OUT, hoop, loop, pill, plate, sweep, turned, unit

HUB = np.array([0, 7.76, -.35])
ARM = 1.56
RUBY = "#DF1243"
ICE = "#DAFFFF"


class Balance(Bench):
    def bake(self):
        super().bake()
        # Warm reflections along the polished edges, even in the shadow of the dome wall.
        for _, finish, pos, normal, _, color in self.bits:
            if finish == "metal" and pos[:, 1].max() > 5.02:
                light = (normal @ unit(np.array([-.42, .32, 1]))).clip(0, 1)**9
                color[:] = (color * [1.12, 1.2, 1] + light[:, None] * [1, .65, .28]).clip(0, 1)

    def column(self):
        foot = (0, 5.02, -.55)
        for color, profile in [
            (INK, [(.79, 0), (.84, .07), (.81, .16), (.69, .2)]),
            (GOLD, [(.8, .12), (.84, .16), (.81, .22), (.72, .24)]),
            (TEAL, [(.74, .22), (.7, .31), (.5, .42), (0, .43)]),
            (GOLD, [(.51, .39), (.52, .44), (.4, .49), (.23, .52), (.18, .61),
                    (.25, .76), (.24, .83), (.14, .9), (.11, 2.33), (.22, 2.44),
                    (.19, 2.52), (.14, 2.56), (.14, 2.83), (.21, 2.93), (.13, 3), (0, 3.03)]),
            (TEAL, [(.15, .89), (.18, .94), (.18, 1.06), (.13, 1.09)]),
            (BRONZE, [(.14, 2.18), (.16, 2.21), (.16, 2.26), (.11, 2.29)])]:
            self.lathe(color, profile, foot, sides=12, e=0, finish="metal" if color == GOLD else "gloss")
        # Ivory scale below the knife edge. Its divisions radiate from the pivot.
        for r, width, z, color in [(1.05, .165, .13, GOLD), (1.05, .128, .17, PALE)]:
            self.put(color, hoop(HUB + [0, 0, z], r, width, FRONT, 11, 6, .055,
                                 (1.06, 2.08)), "metal" if color == GOLD else "satin")
        for i in range(-5, 6):
            h = .094 if i % 5 == 0 else .045
            tick = np.array([[-.016, -h, .23], [.016, -h, .23], [.016, h, .23], [-.016, h, .23]])
            pos = HUB + (tick - [0, 1.05, 0]) @ turned(i*.089, 2).T
            self.put(INK if i else RUBY, (pos, np.tile([0, 0, 1], (4, 1)), [[0, 1, 2], [0, 2, 3]]))
        self.put(RUBY, plate([(-.045, 0), (0, -1.1), (.045, 0)], .24, .29, .012, at=HUB), "gloss")

    def beam(self):
        for side in (-1, 1):
            end = HUB + [side*ARM, 0, 0]
            # Arched top rail and a finer return bow, joined at the suspension eyes.
            for height, radius, color in [(.13, .077, GOLD), (-.14, .035, BRONZE)]:
                t = np.linspace(0, 1, 9)
                path = HUB + np.c_[side*ARM*t, height*np.sin(t*tau/2), 0*t]
                self.put(color, sweep(path, radius*(1.28-.56*t), .057, 6), "metal")
            self.put(GOLD, hoop(end, .096, .034, FRONT, 10, 5), "metal")
            self.put(PALE, hoop(end + [0, -.14, 0], .069, .019, turned(1.57) @ FRONT, 8, 4), "metal")
        self.lathe(GOLD, [(.18, -.24), (.25, -.1), (.25, .14), (.21, .19), (0, .19)], HUB, FRONT, 18, "metal", 0)
        self.lathe(TEAL, [(.19, .18), (.17, .22), (0, .225)], HUB, FRONT, 16, "gloss", 0)
        for i in range(4):
            self.put(PALE, plate([(-.044, 0), (0, .15), (.044, 0)], .222, .235, .004,
                                 turned(i*tau/4, 2), HUB), "metal")

    def weight(self, at, r):
        self.lathe(GOLD, np.array([(.94, 0), (1, .17), (.94, 1.35), (.79, 1.49),
                                   (.35, 1.5), (.35, 1.76), (.59, 1.9), (.51, 2.21), (0, 2.25)])*r,
                   at, sides=7, finish="metal", e=0)

    def pan(self):
        base = (-ARM, 6.17, HUB[2])
        self.lathe(GOLD, [(0, 0), (.25, .018), (.49, .095), (.64, .23), (.65, .28),
                          (.6, .28), (.46, .15), (.33, .1), (0, .1)], base, sides=16, finish="metal", e=0)
        for x, z, r in [(-.17, -.07, .19), (.21, -.08, .146), (.08, .18, .103)]:
            self.weight(base + np.array([x, .1, z]), r)
        for angle in [-tau/4, tau/12, 5*tau/12]:
            top = HUB + [-ARM, -.19, 0]
            edge = np.array(base) + [.62*cos(angle), .26, .62*sin(angle)]
            step = (edge-top)/8
            for i in range(8):
                across = turned(.9 if i % 2 else -.6) @ [1, 0, 0]
                a = np.linspace(0, tau, 7)[:, None]
                points = top + (i+.5+.68*np.cos(a))*step + .033*np.sin(a)*across
                self.put(PALE, loop(points, .012, sides=3, normal=unit(np.cross(step, across))), "metal")

    def glass(self):
        base = (ARM, 5.02, HUB[2])
        self.lathe("#98DDFB", [(0, 0), (.53, 0), (.59, .07), (.61, 1.1),
                              (.565, 1.1), (.54, .14), (0, .13)], base, sides=20, finish="glass", e=0)
        self.lathe("#00C5FA", [(.53, .13), (.55, .82), (.5, .8), (0, .8)],
                   base, sides=20, finish="water", e=0)
        self.lathe("#70F8FF", [(.53, .8), (.552, .83), (.49, .81)], base, sides=20, finish="gloss", e=0)
        for y, r in [(.08, .585), (1.1, .595)]:
            self.lathe(ICE, [(r-.03, y-.03), (r+.02, y), (r, y+.026), (r-.03, y+.026)],
                       base, sides=20, finish="gloss", e=0)
        for x, y in [(-.48, .26), (.51, .69)]:
            z = (.61**2-x*x)**.5
            self.put(ICE, sweep([(ARM+x, 5+y, z-.35), (ARM+x, 5.98, z-.35)], .021, sides=5), "gloss")
        # Open hook and a pear-shaped ruby with staggered courses of flat facets.
        self.put(PALE, sweep(HUB + np.array([(ARM, -.18, 0), (ARM, -.46, 0), (ARM-.08, -.54, 0),
                                            (ARM-.06, -.64, 0), (ARM+.05, -.65, 0), (ARM+.095, -.56, 0)]),
                            .023, sides=6), "metal")
        self.put(GOLD, hoop((ARM, 7.06, -.35), .09, .026, turned(1.3) @ FRONT, 9, 5), "metal")
        a = np.arange(9)*tau/9
        rows = [np.c_[r*np.cos(a+t)+ARM, np.full(9, y), r*np.sin(a+t)-.35]
                for r, y, t in [(0, 6.19, 0), (.33, 6.42, .35), (.31, 6.65, 0), (.086, 7, .35), (0, 7, 0)]]
        for lo, hi in zip(rows, rows[1:]):
            for i in range(9):
                for p in (np.array([lo[i-1], lo[i], hi[i]]), np.array([hi[i], hi[i-1], lo[i-1]])):
                    if np.array_equal(p[0], p[1]):
                        continue
                    n = unit(np.cross(p[2]-p[0], p[1]-p[0]))
                    color = self.rng.choice([RUBY, "#940838", "#FF4169", "#F81943", "#FF9A92"])
                    if n @ [-.55, .4, .76] > .93:
                        color = "#FFE1CB"
                    self.put(color, (p, np.tile(n, (3, 1)), [[0, 1, 2]]), "gloss")

    def weights(self):
        for y, w, d, h, color in [(5.02, 2.24, .99, .31, OAK), (5.27, 2.26, 1, .08, HONEY),
                                  (5.33, 2.13, .89, .04, WALNUT), (5.355, 2.02, .78, .038, "#781D43")]:
            self.put(color, plate(pill(w, d, .16, 3), 0, h, .03, FRONT.T, (-.89, y, 1.04)))
        self.knob((-.89, 5.2, 1.54), .076, GOLD, FRONT)
        for x, r in [(-1.59, .265), (-1.01, .21), (-.54, .156), (-.16, .115)]:
            self.lathe("#410F34", [(r+.045, 0), (r, .02), (0, .02)], (x, 5.39, 1.04), sides=10, e=0)
            self.weight((x, 5.405, 1.04), r)


def build():
    model = Balance("gem_carat_balance")
    model.bench()
    model.column()
    model.beam()
    model.pan()
    model.glass()
    model.weights()
    model.write()
    path = OUT / (model.name + ".glb")
    doc, blob = _read(path)
    for mat in doc["materials"]:
        if mat["name"] == "metal":
            mat["pbrMetallicRoughness"]["metallicFactor"] = .16
        elif mat["name"] == "water":
            mat["pbrMetallicRoughness"]["baseColorFactor"][3] = .82
    _write(path, doc, blob)


if __name__ == "__main__":
    build()
