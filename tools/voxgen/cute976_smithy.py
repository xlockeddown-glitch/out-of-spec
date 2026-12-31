"""Smith's hearth and tools. Ten units per meter, +Z toward the aisle."""
import json
from math import cos, pi, sin, tau

import numpy as np

from cute970_gems import ramp
from cute971_refractometer import Bench, BRONZE, GOLD, HONEY, INK, OAK, PALE, TEAL, WALNUT
from cute973_gem_wheel import save
from cute975_gem_case import DATA, texture
from glb_joints import _read, _write
from prop497_kit import FRONT, I3, OUT, SIDE, ball, hoop, pill, rings, sweep, turn, turned, unit

IRON, STEEL, EDGE = "#334356", "#657F99", "#CAE8F1"
COPPER, CLAY, CREAM = "#E87341", "#BD5236", "#FFEDC1"


class Smith(Bench):
    def __init__(self, name):
        super().__init__(name, 976)
        self.pivots = {}
        self.points = {}

    def bake(self):
        super().bake()
        for part, finish, p, n, _, color in self.bits:
            if finish == "metal":
                # Soft bands of light on polished curves.
                light = (abs(n[:, 0])*.84 + n[:, 2]*.54).clip(0, 1)**14
                color[:] = (color*1.12 + light[:, None]*[.42, .34, .26]).clip(0, 1)
            if part in self.pivots:
                p -= self.pivots[part]

    def export(self, budget):
        points = np.concatenate([b[2] for b in self.bits])
        shift = (points.min(0)+points.max(0))/2
        shift[1] = points[:, 1].min()
        for bit in self.bits:
            bit[2] -= shift
        for key, at in self.pivots.items():
            self.pivots[key] = at-shift
        save(self, budget)
        path = OUT / (self.name + ".glb")
        doc, blob = _read(path)
        for node in doc["nodes"]:
            if node["name"] in self.pivots:
                node["translation"] = self.pivots[node["name"]].round(6).tolist()
        self.finish(doc, blob)
        _write(path, doc, blob)
        return {key: (at-shift).round(6).tolist() for key, at in self.points.items()}

    def finish(self, doc, blob):
        pass

    def spin(self, color, profile, at=(0, 0, 0), sides=16, rot=I3, part="body", finish="metal"):
        self.lathe(color, profile, at, rot, sides, finish, 0, part)

    def inlay(self, color, at, xy, rot=I3):
        p = np.c_[xy, np.zeros(len(xy))]
        faces = [[0, i, i+1] for i in range(1, len(xy)-1)]
        self.put(color, (p @ rot.T + at, np.tile(rot[:, 2], (len(p), 1)), faces), "metal")

    def star(self, at, r, rot=I3):
        for i in range(4):
            self.inlay(PALE, at, r*np.array([(0, 0), (.19, .19), (0, 1), (-.19, .19)]),
                       rot @ turned(i*pi/2, 2))

    def dial(self, at, radius, heat=False):
        self.pivots["Needle"] = self.points["dial_center"] = at
        for c, profile in [
            (IRON, [(0, -.63), (.89, -.63), (1, -.5), (1, -.2), (.94, -.12)]),
            (GOLD, [(.97, -.26), (1.02, -.19), (1, -.06), (.94, .01), (.82, .01), (.79, -.08)]),
            (CREAM, [(.84, -.1), (.8, -.065), (0, -.065)])]:
            self.spin(c, radius*np.array(profile), at, 24, FRONT, finish="satin" if c == CREAM else "metal")
        if heat:
            for start, end, c in [(-2.3, -.65, "#DD4F33"), (-.65, .48, "#159576"), (.48, 2.3, "#4896C3")]:
                for a, b in zip(np.linspace(start, end, 11), np.linspace(start, end, 11)[1:]):
                    xy = [(r*-sin(t), r*cos(t)) for t, r in [(a, .55), (a, .78), (b, .78), (b, .55)]]
                    self.inlay(c, at+[0, 0, -.06*radius], np.array(xy)*radius)
        for i in range(-12, 13):
            w, h = (.025, .46) if i % 3 == 0 else (.012, .61)
            self.inlay(INK, at+[0, 0, -.05*radius], radius*np.array([(-w, h), (w, h), (w, .75), (-w, .75)]),
                       turned(i*.19, 2))
        self.put("#B82032", sweep(at+radius*np.array([(0, -.25, 0), (0, .12, 0), (0, .72, 0)]),
                                   radius*np.array([.075, .06, .012]), .028*radius, 6), "gloss", "Needle")
        self.spin(IRON, radius*np.array([(.14, -.055), (.14, .04), (.09, .09), (0, .09)]), at, 12, FRONT)
        self.spin(GOLD, radius*np.array([(.07, .08), (.06, .11), (0, .12)]), at, 10, FRONT)


class Forge(Smith):
    def hearth(self):
        self.spin("#693D3C", [(0, 0), (3.66, 0), (3.8, .3), (3.55, 4.6), (0, 4.6)], sides=28, finish="satin")
        # Stagger the key stones. The outer faces follow the curve of the drum.
        for j, (y, r) in enumerate([(.69, 3.98), (1.99, 3.89), (3.29, 3.81)]):
            for i in range(9):
                a = (i+.5*j)*tau/9
                color = self.rng.choice(["#AC7870", "#9B6960", "#C38F79", "#AE7E78", "#927073"])
                self.box(color, turned(a) @ [0, y, r-.38], (2.65, 1.32, .79), .2, "satin", turned(a))
        self.spin(CLAY, [(3.53, 3.87), (3.98, 3.98), (4.12, 4.24), (4.14, 4.81), (4.03, 5.09),
                         (3.87, 5.21), (3.46, 5.22), (3.29, 5.06), (3.23, 4.65)], sides=24, finish="satin")
        self.spin(HONEY, [(4.13, 4.54), (4.18, 4.61), (4.17, 4.78), (4.11, 4.83)], sides=24)
        # Cast iron ash door with a row of air slots and a warm brass latch.
        self.box(IRON, (0, 1.95, 3.91), (3.48, 2.67, .53), .26, "metal", seg=2)
        self.box(INK, (0, 1.95, 4.17), (3.08, 2.23, .17), .08)
        for x in range(-2, 3):
            self.box(BRONZE, (x*.51, 1.68, 4.26), (.25, .93, .1), .05)
            self.box("#EC5827", (x*.51, 1.68, 4.31), (.14, .8, .04), .02)
        self.put(GOLD, sweep([(-.84, 2.65, 4.21), (-.76, 2.65, 4.56), (.76, 2.65, 4.56),
                              (.84, 2.65, 4.21)], .11, sides=7, normal=(0, 1, 0)), "metal")

    def fire(self):
        at = np.array([0, 5.04, .33])
        self.points["coal_bed"] = self.pivots["Coals"] = at
        self.spin("#FFFFFF", [(3.39, -.14), (3.4, .03), (0, .11)], (0, at[1], 0), 24,
                  part="Coals", finish="glow")
        for r, count in [(0, 1), (1.24, 7), (2.57, 13)]:
            for i in range(count):
                a = i*tau/count + r
                center = at + [r*sin(a), .4-.13*r, r*cos(a)-.29]
                half = self.rng.uniform(.61, .87, 3)
                p, n, f = ball(center, half, 5, 6, turned(a))
                p[6:-6] += self.rng.uniform(-.085, .085, p[6:-6].shape)
                heat = self.rng.uniform(.67, 1.08) - np.maximum(0, n[:, 1])*self.rng.uniform(.41, 1.04)
                self.put("#FFFFFF", (p, n, f), "glow", "Coals", tint=lambda p, n: heat)

    def finish(self, doc, blob):
        # Map heat to both albedo and emission. Dark crust breaks up the molten seams.
        mesh = next(m for m in doc["meshes"] if m["name"] == "Coals")
        surface = mesh["primitives"][0]
        colors = doc["accessors"][surface["attributes"]["COLOR_0"]]
        start = doc["bufferViews"][colors["bufferView"]]["byteOffset"]
        rgba = np.frombuffer(blob, "u1", 4*colors["count"], start).reshape(-1, 4)
        uv = np.c_[np.full(len(rgba), .5), .05+.9*rgba[:, 0]/255]
        rgba[:] = 255
        del rgba
        palette = ramp("#281930 #551E2B #BE2920 #F7450F #FF7A14 #FFCE49", np.linspace(0, 1, 64)[:, None])
        doc["images"], doc["textures"] = [], []
        texture({**doc, "meshes": [mesh]}, blob, surface["material"], uv, palette, 1.0)
        mat = doc["materials"][surface["material"]]
        mat["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": 2.1}}
        doc["extensionsUsed"] = ["KHR_materials_emissive_strength"]

    def hood(self):
        self.box("#843E38", (0, 7.27, -2.55), (5.9, 5.78, 1.27), .62, seg=2)
        for x in (-2.99, 2.99):
            self.spin(IRON, [(.53, 4.83), (.58, 5.47), (.39, 5.7), (.35, 8.9), (.59, 9.3)],
                      (x, 0, -1.13), 12)
            for y in (5.52, 8.79):
                self.spin(GOLD, [(.42, y-.1), (.49, y), (.47, y+.13), (.38, y+.16)], (x, 0, -1.13), 12)
        # Rolled copper skirt, domed shoulder and a short stove pipe.
        neck = (0, 0, -.48)
        for c, profile in [
            (COPPER, [(0, 9.15), (3.55, 8.95), (3.93, 9.02), (4.13, 9.34), (4.02, 9.85),
                      (3.71, 10.49), (3.12, 11.12), (2.19, 11.69), (1.71, 12.13), (1.54, 12.56)]),
            (GOLD, [(3.91, 9.02), (4.19, 9.16), (4.19, 9.44), (4.08, 9.53)]),
            (BRONZE, [(4.08, 9.52), (4.12, 9.61), (4.07, 9.71)]),
            (TEAL, [(1.55, 12.31), (1.52, 12.65), (1.44, 14.68), (1.22, 14.79), (1.2, 13.3), (0, 13.27)]),
            (GOLD, [(1.7, 12.09), (1.77, 12.24), (1.71, 12.5), (1.53, 12.64)]),
            (COPPER, [(1.45, 14.1), (1.76, 14.48), (1.83, 14.82), (1.72, 15), (1.28, 15), (1.2, 14.76)]),
            (GOLD, [(1.58, 14.24), (1.74, 14.31), (1.76, 14.47)])]:
            self.spin(c, profile, neck, 24)
        for i in range(16):
            a = i*tau/16
            self.put(GOLD, ball(neck + turned(a) @ [0, 9.96, 3.94], (.14,)*3, 4, 5), "metal")
        self.dial(np.array([0, 10.56, 3.84]), 1.64, True)

    def bellows(self):
        hinge = np.array([-3.7, 5.44, .1])
        self.pivots["Bellows"] = hinge
        self.spin(GOLD, [(.44, -.61), (.42, -.2), (.3, .65)], hinge, 12, SIDE)
        for angle in (-.25, .34):
            rot = turned(-angle, 2)
            part = "Bellows" if angle > 0 else "body"
            center = hinge + rot @ [-1.59, 0, 0]
            self.put(OAK, ball(center, (1.76, .24, 1.16), 5, 12, rot), "satin", part)
            self.spin(HONEY, [(0, -4.35), (.18, -4.31), (.21, -4.1), (.14, -3.56), (.23, -2.86)],
                      hinge, 10, rot @ SIDE, part, "satin")
            self.spin(GOLD, [(.17, -3.53), (.22, -3.5), (.23, -3.25)], hinge, 10, rot @ SIDE, part)
        # Taper each leather fold to the nozzle.
        p, n, f = turn([(1.51, -.49), (1.67, -.36), (1.51, -.22), (1.71, -.08), (1.56, .07),
                        (1.69, .21), (1.51, .35), (1.61, .49), (1.41, .58)], 18)
        p[:, 0] -= 1.68
        p[:, 1] *= .26-.46*p[:, 0]
        p[:, 2] *= .67
        self.put("#9C382B", (hinge+p, n, f), "satin", tint=lambda p, n: .78+.27*n[:, 0])
        self.box(WALNUT, (-5.51, 2.28, 0), (.81, 4.54, 1.27), .29, seg=2)
        self.box(OAK, (-5.51, .29, 0), (2.54, .58, 2.15), .28, seg=2)
        self.box(BRONZE, (-5.51, 4.53, 0), (1.6, .41, 1.78), .19)

    def rack(self):
        self.spin(IRON, [(.2, 0), (.25, .4), (.18, 8.38), (.27, 8.65), (0, 8.88)], (5.36, 0, -2.16), 10)
        self.spin(GOLD, [(0, 3.1), (.13, 3.1), (.14, 7.26), (.22, 7.36), (0, 7.58)],
                  (0, 8.28, -2.15), 10, SIDE)
        for x, length in [(4.62, 3.82), (6.28, 4.44)]:
            at = np.array([x, 7.31, -1.86])
            for side in (-1, 1):
                path = np.array([[-.09, .15, 0], [-.34, .63, 0], [-.21, .99, -.27],
                                 [.03, 1.07, -.33], [.18, .91, -.39], [.18, .78, -.43]])
                path[:, 0] *= side
                self.put(STEEL, sweep(at+path, .092, sides=6), "metal")
                end = at+[.46*side, -length, 0]
                self.put(IRON, sweep([at+[-.12*side, .24, 0], at+[.13*side, -.31, 0], end], .115, sides=6), "metal")
                self.put(OAK, sweep([end+[0, .88, 0], end, end+[0, -.13, 0]], [.15, .18, .1], sides=7))
            self.spin(GOLD, [(.18, -.2), (.21, .19), (.17, .25), (0, .26)], at, 10, FRONT)

    def tub(self):
        at = np.array([5.91, 0, 1.59])
        self.spin(OAK, [(0, 0), (1.76, 0), (2.06, 2.86), (2.04, 2.98), (1.85, 2.98),
                        (1.72, 2.19), (0, 2.15)], at, 24, finish="satin")
        for i in range(12):
            rot = turned(i*tau/12)
            self.put(WALNUT, sweep(at + np.array([[0, .04, 1.76], [0, 2.95, 2.06]]) @ rot.T,
                                   .028, sides=4, normal=rot[:, 2]))
        for y, r in [(.32, 1.85), (2.34, 2.08)]:
            self.spin(IRON, [(r-.1, y), (r, y+.05), (r+.02, y+.3), (r-.06, y+.35)], at, 16)
            for a in (-.76, 0, .76):
                self.put(GOLD, ball(at+turned(a) @ [0, y+.17, r], (.095,)*3, 4, 5), "metal")
        self.spin("#29C8CB", [(1.84, 2.66), (1.73, 2.6), (0, 2.6)], at, 24, finish="satin")
        for r, arc in [(1.46, (.4, 1.59)), (1.32, (2.72, 4.24)), (.91, (3.29, 3.98))]:
            self.put("#A6FFFF", hoop(at+[0, 2.605, 0], r, .034, n=8, sides=4, arc=arc), "satin")


class Anvil(Smith):
    def log(self):
        self.spin(OAK, [(0, 0), (2.15, 0), (2.24, .2), (2.12, 1.24), (2.11, 3.87),
                        (2.17, 4.04), (2.1, 4.18), (0, 4.18)], sides=28, finish="satin")
        for i in range(18):
            rot = turned(i*tau/18)
            self.put(WALNUT, sweep(np.array([[0, .1, 2.21], [.05, 1.3, 2.11], [-.13, 2.38, 2.1],
                                             [.12, 4.08, 2.13]]) @ rot.T,
                                   [.06, .04, .028, .05], sides=4, normal=rot[:, 2]))
        for y in (.49, 3.39):
            self.spin(IRON, [(2.13, y), (2.26, y+.07), (2.26, y+.43), (2.11, y+.5)], sides=24)
            for i in range(10):
                self.put(GOLD, ball(turned(i*tau/10) @ [0, y+.25, 2.24], (.113,)*3, 4, 6), "metal")
        self.spin(HONEY, [(2.07, 4.17), (1.99, 4.22), (0, 4.22)], sides=28, finish="satin")

    def head(self):
        # Loft the flared feet through a pinched waist to the broad heel.
        rows = []
        for y, w, d, x in [(4.21, 3.66, 2.52, 0), (4.32, 3.8, 2.62, 0), (4.56, 3.72, 2.56, 0),
                           (4.78, 2.84, 1.9, 0), (5.13, 2.04, 1.44, -.15), (5.48, 2.12, 1.41, -.15),
                           (5.88, 2.91, 1.64, .05), (6.34, 4.3, 1.85, .49), (6.73, 4.66, 1.99, .61)]:
            outline = pill(w, d, .34, 4)
            rows.append(np.c_[outline[:, 0]+x, np.full(len(outline), y), outline[:, 1]])
        grid = np.array(rows)
        n = np.cross(np.gradient(grid, axis=0), np.roll(grid, -1, 1)-np.roll(grid, 1, 1))
        self.put(IRON, rings(grid, n, True), "metal")
        self.box(STEEL, (.64, 6.77, 0), (4.84, .68, 2.12), .27, "metal", seg=3)
        self.box(EDGE, (.64, 7.06, 0), (4.82, .21, 2.08), .102, "metal", seg=2)
        p, n, f = turn([(0, -4.39), (.12, -4.31), (.39, -3.38), (.78, -2.32), (.95, -1.53)], 20, SIDE)
        p[:, 1] = 6.23 + p[:, 1]*.84 + (-p[:, 0]-1.53)*.23
        n[:, 0] += .23*n[:, 1]/.84
        n[:, 1] /= .84
        self.put(STEEL, (p, n, f), "metal")
        self.spin(GOLD, [(.3, 0), (.32, .06), (.27, .1), (0, .1)], (.19, 6.68, 1.01), 14, FRONT)
        self.spin(TEAL, [(.24, .09), (.22, .12), (0, .12)], (.19, 6.68, 1.01), 14, FRONT)
        self.star(np.array([.19, 6.68, 1.14]), .19)

    def hammer(self):
        pivot = np.array([2.63, 7.42, .48])
        self.pivots["Hammer"] = pivot
        rot = turned(-.21) @ turned(-.073, 2)
        head = pivot+rot @ [-2.98, 0, 0]
        self.spin(HONEY, [(0, -3.55), (.16, -3.53), (.21, -3.38), (.15, -1.25), (.23, -.19),
                          (.24, .46), (.18, .59), (0, .63)], pivot, 12, rot @ SIDE, "Hammer", "satin")
        for x in (-2.44, -1.06, .38):
            self.spin(GOLD, [(.2, x-.11), (.26, x-.07), (.26, x+.05), (.2, x+.09)], pivot, 10, rot @ SIDE, "Hammer")
        self.box(IRON, head, (1.11, .97, 1.66), .22, "metal", rot, 2, part="Hammer")
        for s in (-1, 1):
            self.spin(EDGE, [(.39, .74), (.46, .87), (.46, 1.01), (.4, 1.07), (0, 1.07)],
                      head, 14, rot @ (FRONT if s > 0 else FRONT.T), "Hammer")


def build():
    forge = Forge("smith_forge")
    forge.hearth()
    forge.fire()
    forge.hood()
    forge.bellows()
    forge.rack()
    forge.tub()
    layout = {"_about": "Points are [x, y, z] in each model. Ten units make one meter. The front faces +Z."}
    layout[forge.name] = forge.export(14000)

    anvil = Anvil("smith_anvil")
    anvil.log()
    anvil.head()
    anvil.hammer()
    anvil.export(4000)

    path = DATA / "smith_models.json"
    temp = path.with_suffix(".json.tmp")
    temp.write_text(json.dumps(layout, indent="\t")+"\n", encoding="utf-8")
    temp.replace(path)


if __name__ == "__main__":
    build()
