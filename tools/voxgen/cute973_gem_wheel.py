"""Jeweler's wash bench and removable cutting wheel. Ten units per meter, front toward +Z."""
from math import pi

import numpy as np

from cute971_refractometer import GOLD, HONEY, OAK, PALE
from cute972_carat_balance import Balance, ICE
from glb_joints import _read, _write
from prop497_kit import FRONT, OUT, SIDE, ball, hoop, rgb, sweep, turned

BLUE = "#2164A4"
BOWL = np.array([-1.91, 5, -.48])


class WashBench(Balance):
    def table(self):
        self.bench()
        # Extend only the flats between the legs. The turned feet, corner radii and
        # drawer pulls keep their original sizes. Bring the walnut inset to y = 5.
        for _, _, p, _, _, _ in self.bits:
            p[:, 0] += np.where(abs(p[:, 0]) > 1, np.sign(p[:, 0]), 0)
            p[:, 2] += .25 * np.where(abs(p[:, 2]) > 1, np.sign(p[:, 2]), 0)
            p[:, 1] *= 5 / 5.02

    def bowl(self):
        # Enamel shell, rolled blue lip and a matching foot.
        self.lathe(BLUE, [(.68, 0), (.73, .04), (.71, .13), (.64, .16)],
                   BOWL, sides=16, e=0, finish="gloss")
        self.lathe("#FFFCF2", [(.62, .1), (.83, .16), (1.04, .31), (1.19, .56),
                              (1.27, .84), (1.28, .98), (1.18, .99), (1.16, .72),
                              (1.03, .44), (.76, .26), (0, .23)], BOWL, sides=24, e=0, finish="gloss")
        self.lathe(BLUE, [(1.255, .89), (1.32, .94), (1.32, 1.01), (1.27, 1.05),
                          (1.2, 1.04), (1.16, .99), (1.19, .93)], BOWL, sides=24, e=0, finish="gloss")
        self.lathe("#49C6DB", [(1.245, .73), (1.26, .79)], BOWL, sides=24, e=0, finish="gloss")
        # A clear pool with a darker meniscus, two arcs of reflected light and tiny foam domes.
        self.lathe("#04B5BA", [(1.18, .85), (1.1, .81), (.78, .81), (0, .81)],
                   BOWL, sides=24, e=0, finish="water",
                   tint=lambda p, n: rgb("#03AAA9") + np.maximum(0, 1-(p[:, 0:1]+1.91)**2
                                                               -(p[:, 2:3]+.48)**2)*rgb("#60A29A"))
        for r, arc in [(.94, (2.65, 3.88)), (.78, (.32, 1.15))]:
            self.put(ICE, hoop(BOWL + [0, .811, 0], r, .019, n=7, sides=4, arc=arc), "gloss")
        for x, z, r in [(-.47, .56, .165), (-.22, .62, .08), (-.6, .31, .066),
                        (.61, -.36, .13), (.8, -.18, .071)]:
            at = BOWL + [x, .811, z]
            self.lathe(ICE, r*np.array([(1, 0), (.92, .51), (.62, .84), (0, 1)]),
                       at, sides=8, finish="gloss", e=0,
                       tint=lambda p, n: rgb("#71E6EE") + n[:, 1:2]**2*rgb("#AF4949"))
            self.put("#FFFFFF", ball(at + r*np.array([-.36, .82, .4]), (.24*r,)*3, 4, 5), "gloss")

    def brush(self):
        # A folded coral cloth with two woven stripes, just askew on the bench.
        at = np.array([-1.8, 5, 1.35])
        rot = turned(-.07)
        for y, w, x, color in [(.075, 2.52, 0, "#BE4858"), (.208, 2.39, -.04, "#FF8876")]:
            self.box(color, at + rot @ [x, y, 0], (w, .15, 1.03), .074, "cloth", rot, 2)
        for x, w in [(-.99, .09), (-.85, .036), (.78, .036), (.92, .09)]:
            hem = np.array([[x, .206, -.518], [x, .267, -.5], [x, .287, -.44],
                            [x, .287, .44], [x, .267, .5], [x, .206, .518]])
            self.put("#FFE5AC", sweep(at + hem @ rot.T, .008, w/2, 4, rot @ [1, 0, 0]), "cloth")
        # Splayed bristles, crimped brass ferrule and a turned rosewood handle.
        head = at + [-.5, .423, .07]
        along = turned(.18) @ SIDE
        for i in range(-3, 4):
            self.lathe(PALE if i % 2 else HONEY, [(0, -.53), (.067, -.525), (.05, -.18)],
                       head + along @ [0, 0, .096*i], along, 5, "satin", 0)
        self.box(GOLD, head + along @ [0, -.105, 0], (.254, .33, .71), .072, "metal", along)
        self.lathe(OAK, [(.16, .04), (.169, .19), (.091, .35), (.13, 1.24),
                         (.15, 1.42), (.11, 1.55), (0, 1.59)], head, along, 10, e=0)
        self.lathe(GOLD, [(.128, 1.25), (.148, 1.27), (.148, 1.35), (.135, 1.37)],
                   head, along, 10, "metal", 0)


def save(model, budget):
    model.write(most=budget)
    path = OUT / (model.name + ".glb")
    doc, blob = _read(path)
    for mat in doc["materials"]:
        if mat["name"] == "metal":
            mat["pbrMetallicRoughness"]["metallicFactor"] = .16
        elif mat["name"] == "water":
            mat["pbrMetallicRoughness"]["baseColorFactor"][3] = .82
    _write(path, doc, blob)


def build():
    bench = WashBench("gem_wash_bowl")
    bench.table()
    bench.bowl()
    bench.brush()
    save(bench, 4700)


if __name__ == "__main__":
    build()
