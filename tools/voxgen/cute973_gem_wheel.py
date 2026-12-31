"""Jeweler's wash bench and removable cutting wheel. Ten units per meter, front toward +Z."""
from math import pi

import numpy as np

from cute971_refractometer import GOLD, HONEY, INK, OAK, PALE, TEAL
from cute972_carat_balance import Balance, ICE, RUBY
from glb_joints import _read, _write
from prop497_kit import FRONT, OUT, SIDE, ball, hoop, pill, plate, rgb, rings, sweep, turned, unit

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


PLUM = "#522049"
LAP = np.array([1.10, 6, -.27])
PIVOT = np.array([2.79, 7.85, .34])
TILT = turned(-pi/4, 2)


class Wheel(Balance):
    def lap(self):
        # Plum lacquer over a low brass plinth, with a narrow gold pinstripe.
        for y, w, d, h, color in [(5, 3.44, 3.02, .16, INK), (5.11, 3.46, 3.04, .1, GOLD),
                                  (5.18, 3.43, 3.01, .41, PLUM)]:
            self.put(color, plate(pill(w, d, .45, 4), 0, h, min(.16, h/2), FRONT.T, (1.49, y, -.3)),
                     "metal" if color == GOLD else "gloss")
        for color, profile in [
            (INK, [(.83, -.42), (.92, -.37), (.92, -.25)]),
            (GOLD, [(.9, -.33), (1.29, -.29), (1.34, -.25), (1.34, -.18)]),
            (TEAL, [(1.3, -.21), (1.36, -.19), (1.36, -.055), (1.33, -.018)]),
            ("#89FBF1", [(1.35, -.065), (1.36, -.035), (1.32, 0), (1.25, 0)]),
            ("#28C4B9", [(1.27, 0), (.93, 0), (.26, 0)])]:
            self.lathe(color, profile, LAP, sides=32, e=0, finish="metal" if color == GOLD else "gloss")
        # Fine radial cuts in the lap and a stepped spindle.
        for i in range(10):
            p = LAP + np.array([[.31, .003, 0], [1.21, .003, -.024], [1.21, .003, .024]]) @ turned(i*pi/5).T
            self.put("#96EEE1", (p, np.tile([0, 1, 0], (3, 1)), [[0, 1, 2]]), "gloss")
        self.lathe(GOLD, [(.3, -.015), (.31, .04), (.25, .085), (.15, .09), (.12, .14), (0, .15)],
                   LAP, sides=18, e=0, finish="metal")

    def mast(self):
        foot = (PIVOT[0], 5.58, -.28)
        self.lathe(GOLD, [(.39, 0), (.4, .07), (.36, .14), (.22, .18), (.17, .28), (.24, .39),
                          (.22, .48), (.14, .55), (.114, 1.87), (.19, 1.94), (.17, 2.05),
                          (.16, 2.6), (.23, 2.69), (.16, 2.77), (.1, 2.82), (.17, 2.93),
                          (.14, 3.05), (0, 3.11)], foot, sides=14, e=0, finish="metal")
        self.lathe(PLUM, [(.14, .56), (.16, .6), (.16, .75), (.137, .79)],
                   foot, sides=14, e=0, finish="gloss")
        self.lathe(GOLD, [(0, -.88), (.18, -.87), (.23, -.79), (.23, .08),
                          (.28, .13), (.24, .22), (0, .22)], PIVOT, FRONT, 18, "metal", 0)
        self.lathe(TEAL, [(.2, .21), (.175, .25), (0, .26)], PIVOT, FRONT, 16, "gloss", 0)
        for i in range(4):
            self.put(PALE, plate([(-.045, 0), (0, .15), (.045, 0)], .25, .27, .006,
                                 turned(i*pi/2, 2), PIVOT), "metal")

    def gauge(self):
        # Half-ring with a flat face, a bevel on each edge and a solid return at the back.
        a = np.linspace(pi/2, 3*pi/2, 25)
        profile = [(.73, -.35), (1.12, -.35), (1.16, -.31), (1.16, -.23),
                   (1.12, -.19), (.75, -.19), (.71, -.23), (.71, -.31)]
        grid = np.stack([np.c_[r*np.cos(a), r*np.sin(a), np.full_like(a, z)] for r, z in profile], 1)
        normal = unit(np.cross(np.gradient(grid, axis=0), np.roll(grid, -1, 1)-np.roll(grid, 1, 1)))
        self.put(GOLD, rings(grid + PIVOT, normal, cap=True), "metal")
        self.box(GOLD, PIVOT + [0, 0, -.27], (.156, 2.21, .156), .07, "metal")
        # The longer engraved divisions are fifteen degrees apart.
        for i in range(1, 36):
            h = .26 if i % 3 == 0 else .13
            w = .023 if i % 3 == 0 else .013
            mark = np.array([[x, r, -.185] for x, r in [(-w, 1.09), (w, 1.09), (w, 1.09-h), (-w, 1.09-h)]])
            p = PIVOT + mark @ turned(i*pi/36, 2).T
            self.put(RUBY if i == 27 else INK, (p, np.tile([0, 0, 1], (4, 1)), [[0, 1, 2], [0, 2, 3]]))

    def arm(self):
        # The quill passes in front of the scale, with the dop at its lower left end.
        self.lathe(GOLD, [(.185, -2.03), (.19, -1.96), (.119, -1.86), (.14, -1.78), (.13, -1.69),
                          (.082, -1.64), (.088, -.38), (.145, -.29), (.135, -.16)],
                   PIVOT, TILT, 12, "metal", 0)
        self.lathe(PLUM, [(.175, -2.07), (.18, -2), (.139, -1.98)], PIVOT, TILT, 12, "gloss", 0)
        self.put(RUBY, plate([(-.09, -.7), (0, -1.06), (.09, -.7)], .082, .102, .01, TILT, PIVOT), "gloss")

        # Stagger the ruby's facets. Seat its lowest edge exactly on the lap.
        a = np.arange(10)*pi/5
        rows = [np.c_[r*np.cos(a+t), np.full(10, y), r*np.sin(a+t)] @ TILT.T
                for r, y, t in [(0, -.4, 0), (.32, -.17, 0), (.33, -.11, 0), (.18, .085, pi/10), (0, .085, 0)]]
        drop = PIVOT[1] + np.min(rows, axis=(0, 1))[1] - LAP[1]
        center = PIVOT - [drop, drop, 0]
        for lo, hi in zip(rows, rows[1:]):
            for i in range(10):
                for tri in ([lo[i-1], hi[i-1], lo[i]], [lo[i], hi[i-1], hi[i]]):
                    p = np.array(tri)
                    n = unit(np.cross(p[1]-p[0], p[2]-p[0]))
                    if not n.any():
                        continue
                    color = self.rng.choice(["#940632", RUBY, "#FF1843", "#FF5071", "#BD073A"])
                    if n @ [-.48, .39, .79] > .92:
                        color = "#FFDDC9"
                    self.put(color, (center+p, np.tile(n, (3, 1)), [[0, 1, 2]]), "gloss")

    def block(self):
        # The polished reference face rises one unit for each unit across.
        outline = [(0, 0), (.94, 0), (.94, .94)]
        at = (2.04, 5, 1.62)
        self.put("#9DBACE", plate(outline, -.27, .27, .049, at=at), "metal")
        self.put("#DAF4FF", plate(outline, .26, .3, .035, at=at), "metal")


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

    wheel = Wheel("gem_wheel")
    wheel.lap()
    wheel.mast()
    wheel.gauge()
    wheel.arm()
    wheel.block()
    save(wheel, 3300)


if __name__ == "__main__":
    build()
