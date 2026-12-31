"""Smith's hearth and tools. Ten units per meter, +Z toward the aisle."""
import json
from math import cos, pi, sin, tau

import numpy as np

from cute970_gems import ramp
from cute971_refractometer import Bench, BRONZE, GOLD, HONEY, INK, OAK, PALE, TEAL, WALNUT
from cute973_gem_wheel import WashBench, save
from cute975_gem_case import DATA, texture
from glb_joints import _read, _write
from prop497_kit import FRONT, I3, OUT, SIDE, ball, hoop, pill, rings, smooth_path, sweep, turn, turned, unit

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
                                   radius*np.array([.075, .06, .012]), .028*radius, 6), "metal", "Needle")
        self.spin(IRON, radius*np.array([(.14, -.055), (.14, .04), (.09, .09), (0, .09)]), at, 12, FRONT)
        self.spin(GOLD, radius*np.array([(.07, .08), (.06, .11), (0, .12)]), at, 10, FRONT)


class Forge(Smith):
    LOWER = -.25
    UPPER = .34
    STROKE = .24
    MID = -(UPPER+LOWER)/2

    def export(self, budget):
        points = np.concatenate([b[2] for b in self.bits])
        layout = super().export(budget)
        layout["footprint_m"] = (np.ptp(points[:, [0, 2]], axis=0)/10).round(6).tolist()
        layout["bellows"] = {
            "stroke_radians": self.STROKE,
            "open_half_angle": round((self.UPPER-self.LOWER)/2, 6),
            "open_mid_angle": round(self.MID, 6),
            "motion": ("From open to squeezed, set Bellows rotation.z to a from 0 to stroke_radians. "
                       "Set BellowsLeather rotation.z to open_mid_angle + a/2. "
                       "For h = open_half_angle and b = h - a/2, set its scale to "
                       "[cos(b)/cos(h), sin(b)/sin(h), 1]. Both pivot at the nozzle.")
        }
        return layout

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
        at = np.array([0, 5.04, 0])
        self.points["coal_bed"] = self.pivots["Coals"] = at
        self.spin("#FFFFFF", [(3.39, -.14), (3.4, .03), (0, .11)], at, 24,
                  part="Coals", finish="glow")
        for r, count in [(0, 1), (1.24, 7), (2.57, 13)]:
            for i in range(count):
                a = i*tau/count + r
                center = at + [r*sin(a), .4-.13*r, r*cos(a)+.04]
                half = self.rng.uniform(.61, .87, 3)
                p, n, f = ball(center, half, 5, 6, turned(a))
                p[6:-6] += self.rng.uniform(-.085, .085, p[6:-6].shape)
                heat = self.rng.uniform(.67, 1.08) - np.maximum(0, n[:, 1])*self.rng.uniform(.41, 1.04)
                self.put("#FFFFFF", (p, n, f), "glow", "Coals", tint=lambda p, n: heat)

    def finish(self, doc, blob):
        leather = next(node for node in doc["nodes"] if node["name"] == "BellowsLeather")
        leather["rotation"] = [0, 0, sin(self.MID/2), cos(self.MID/2)]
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
        self.pivots["Bellows"] = self.pivots["BellowsLeather"] = hinge
        self.spin(GOLD, [(.44, -.61), (.42, -.2), (.3, .65)], hinge, 12, SIDE)
        for angle in (self.LOWER, self.UPPER):
            rot = turned(-angle, 2)
            part = "Bellows" if angle > 0 else "body"
            center = hinge + rot @ [-1.59, 0, 0]
            self.put(OAK, ball(center, (1.76, .24, 1.16), 5, 12, rot), "satin", part)
            self.spin(HONEY, [(0, -4.35), (.18, -4.31), (.21, -4.1), (.14, -3.56), (.23, -2.86)],
                      hinge, 10, rot @ SIDE, part, "satin")
            self.spin(GOLD, [(.17, -3.53), (.22, -3.5), (.23, -3.25)], hinge, 10, rot @ SIDE, part)
        # In the bisector frame the two seams are mirror images. Scaling X and Y
        # by the cos and sin ratios keeps both ellipses on their board planes.
        half = (self.UPPER-self.LOWER)/2
        a = np.arange(24)*tau/24
        rows = []
        for i, t in enumerate(np.linspace(-1, 1, 9)):
            radius = 1.43 if i % 2 == 0 else 1.43+.085*(1-np.cos(a))
            reach = 1.68-radius*np.cos(a)
            rows.append(np.c_[-reach*cos(half), t*reach*sin(half), .65*radius*np.sin(a)])
        grid = np.array(rows)
        normals = np.cross(np.gradient(grid, axis=0), np.roll(grid, -1, 1)-np.roll(grid, 1, 1))
        shade = np.repeat([.65, 1.08, .6, 1.08, .6, 1.08, .6, 1.08, .65], len(a))
        self.put("#9C382B", rings(hinge+grid, normals), "satin", "BellowsLeather",
                 tint=lambda p, n: shade*(.89+.17*n[:, 0]))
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


class Tool(Smith):
    def setting(self, at, scale):
        self.points["setting"] = at
        self.scale = scale
        radius = .57
        self.width = 2*radius*scale
        # The cut stones face forward. Their bounding centers sit in the cup,
        # with the pavilion behind the claws and the crown clear of the lip.
        for color, profile in [
            (BRONZE, [(0, -.38), (.5, -.37), (.68, -.25), (.69, -.16), (.65, -.09)]),
            (GOLD, [(.66, -.2), (.7, -.14), (.68, -.05), (.63, .014), (radius, .014), (.55, -.1)]),
            (INK, [(.58, -.055), (.48, -.043), (.26, -.087), (0, -.108)])]:
            self.spin(color, scale*np.array(profile), at, 20, FRONT)
        # At 70 degrees above and 77 below horizontal even the pear shoulders
        # and the kite point reach r=.33. Curl over the highest measured crown
        # near the tip (z=.24), then turn down to meet the shallow rose cut at z=.09.
        path = np.array([[.61, 0, -.055], [.585, 0, .074], [.519, 0, .163],
                         [.417, 0, .234], [.352, 0, .259], [.319, 0, .244],
                         [.317, 0, .194], [.325, 0, .112], [.325, 0, .064]])
        widths = scale*np.array([.054, .05, .042, .036, .036, .037, .032, .022, .012])
        for angle in (70, 110, -77, -103):
            rot = turned(angle*pi/180, 2)
            self.put(GOLD, sweep(at+scale*path @ rot.T, widths, sides=6, normal=rot[:, 1]), "metal")

    def export(self, budget):
        layout = super().export(budget)
        layout.update(facing=[0, 0, 1], stone_scale=self.scale, setting_width=round(self.width, 4))
        return layout

    def shaft(self, y):
        self.points["grip"] = np.array([0, 1.6, 0])
        self.spin(HONEY, [(0, 0), (.22, .02), (.31, .18), (.29, .48), (.24, 1.46), (.25, 2.58),
                          (.217, 3.08), (.266, y-1.6), (.33, y-.36), (.31, y+.57), (0, y+.61)],
                  sides=14, finish="satin")
        self.spin(OAK, [(.28, .38), (.304, .57), (.27, 1.42), (.28, 2.46), (.25, 2.68)],
                  sides=14, finish="satin")
        for h, r in [(.35, .32), (2.59, .31), (y-1.61, .31), (y-.89, .39)]:
            self.spin(GOLD, [(r-.07, h-.13), (r, h-.08), (r, h+.08), (r-.07, h+.13)], sides=12)
        self.spin(TEAL, [(.27, y-1.58), (.345, y-1.34), (.37, y-.83)], sides=12)
        self.spin(GOLD, [(.28, y+.41), (.4, y+.52), (.39, y+.65), (.3, y+.73), (0, y+.73)], sides=14)
        self.spin(IRON, [(.4, y-.85), (.52, y-.55), (.57, y+.31), (.44, y+.53)], sides=12)
        self.star(np.array([0, y-1.26, .367]), .164)
        # Gold tendril in the wood with three pairs of pointed leaves.
        t = np.linspace(0, 1, 17)
        path = np.c_[.05*np.sin(t*tau*2), 2.96+t*(y-4.74), .23+.054*t]
        self.put(BRONZE, sweep(path, .021, sides=4), "metal")
        for j in range(1, 7):
            s = (-1)**j
            base = path[2*j]
            self.inlay(GOLD, base, [(0, 0), (.12*s, .094), (.158*s, .295), (.031*s, .16)],
                       turned(.248*s))
        self.setting(np.array([0, y, .69]), 1.0)

    def pickaxe(self):
        self.shaft(7.48)
        # One spike and a broader chisel end, both drawn out of the same curved bar.
        for side in (-1, 1):
            path = np.array([[0, 7.48, 0], [.76, 7.51, 0], [1.44, 7.45, 0], [2.05, 7.31, 0],
                             [2.58, 7.08, 0], [3.01, 6.81, 0], [3.38, 6.5, 0], [3.57, 6.26, 0]])
            path[:, 0] *= side
            width = [.45, .43, .394, .336, .26, .184, .105, .026]
            depth = [.41, .39, .32, .25, .19, .139, .081, .027] if side < 0 else [.41, .39, .32, .29, .32, .4, .48, .47]
            self.put(STEEL, sweep(path, width, depth, 10), "metal",
                     tint=lambda p, n: .76+.26*n[:, 1]+.48*(abs(p[:, 0]) > 2.8))
            for x, h, r in [(.88, 7.51, .466), (1.06, 7.5, .437)]:
                self.spin(GOLD, [(r-.05, -.058), (r, -.041), (r, .041), (r-.05, .058)],
                          (side*x, h, 0), 12, turned(-side*.074, 2) @ SIDE)

    def hoe(self):
        self.shaft(6.79)
        # Swept neck curls down into a flared, slightly dished blade.
        self.put(IRON, sweep([(-.8, 6.79, 0), (-.55, 6.79, 0), (.63, 6.79, 0), (1.11, 6.86, 0),
                              (1.55, 6.77, 0), (1.83, 6.49, 0), (1.94, 6.04, 0)],
                             [.26, .38, .4, .25, .2, .2, .22], [.27, .35, .36, .22, .2, .23, .35], 10), "metal")
        self.spin(GOLD, [(.36, .63), (.42, .71), (.39, .85), (.28, .94)], (0, 6.79, 0), 14, SIDE)
        blade = np.array([[1.99, 6.46, 0], [1.95, 6.3, 0], [1.87, 6.14, 0], [1.83, 5.94, 0],
                          [1.78, 5.61, 0], [1.71, 5.29, 0], [1.59, 4.96, 0], [1.48, 4.72, 0],
                          [1.42, 4.62, 0]])
        rot = turned(.56)
        blade = (blade-[1.9, 6.2, 0]) @ rot.T + [1.9, 6.2, 0]
        def polish(p, n):
            highlight = np.exp(-((p[:, 1]-5.62)/.14)**2)
            return ramp("#345073 #7696B0 #ADCCE8 #DBFAFF", .2+.35*highlight+.73*(p[:, 1] < 4.98))

        self.put(STEEL, sweep(blade, [.04, .19, .2, .16, .124, .1, .081, .043, .015],
                              [.37, .72, .94, 1.09, 1.23, 1.36, 1.46, 1.46, 1.36], 12, rot[:, 2]),
                 "metal", tint=polish)
        for x in (-.48, .48):
            self.put(GOLD, ball([1.87, 6.11, 0]+rot @ [-.177, 0, x], (.082,)*3, 4, 7), "metal")

    def handle(self, y, r):
        self.points["grip"] = np.array([0, y, 0])
        self.spin(HONEY, [(0, -r), (.127, -r), (.148, -.78*r), (.121, 0), (.148, .78*r),
                          (.127, r), (0, r)], (0, y, 0), 10, SIDE, finish="satin")
        for s in (-1, 1):
            self.spin(GOLD, [(.115, -.063), (.155, -.04), (.155, .04), (.115, .063)],
                      (s*r, y, 0), 10, SIDE)

    def watering_can(self):
        for color, profile in [
            (IRON, [(0, 0), (1.08, 0), (1.16, .09), (1.17, .21)]),
            (TEAL, [(1.1, .13), (1.23, .35), (1.25, .63), (1.19, 1.61), (1.09, 1.88),
                    (.87, 2.03), (.73, 2.04), (.73, 1.92), (.99, 1.77), (1.06, .38), (0, .3)]),
            (GOLD, [(1.17, .14), (1.224, .17), (1.234, .29), (1.21, .34)]),
            (GOLD, [(.89, 1.98), (.87, 2.11), (.74, 2.14), (.68, 2.07), (.73, 1.94)])]:
            self.spin(color, profile, sides=20)
        for s in (-1, 1):
            path = np.array([[1.07, 1.75, 0], [1.19, 2.24, 0], [1.12, 2.68, 0], [.91, 2.93, 0],
                             [.64, 3.05, 0], [.41, 3.05, 0]])
            path[:, 0] *= s
            self.put(IRON, sweep(smooth_path(path, 3), .105, sides=8), "metal")
            self.star(np.array([.832*s, 1.05, .934]), .184, turned(.72*s))
        self.handle(3.05, .55)
        self.put(COPPER, sweep(smooth_path([(1.06, 1.64, 0), (1.54, 1.83, 0), (1.85, 1.76, 0),
                                (1.88, 1.26, 0), (1.6, .68, 0), (1.13, .52, 0)], 3), .112, sides=8), "metal")
        self.put(TEAL, sweep([(-.9, .64, 0), (-1.36, .77, 0), (-1.77, 1.09, 0), (-2.09, 1.81, 0),
                              (-2.29, 2.1, 0)], [.38, .33, .238, .166, .16], sides=12), "metal")
        rose = np.array([-2.24, 2.03, 0])
        rot = turned(.11) @ turned(.62, 2)
        self.spin(GOLD, [(.16, -.12), (.21, .02), (.4, .15), (.46, .24), (.44, .32), (0, .34)], rose, 16, rot)
        for i in range(8):
            at = rose + rot @ [.29*cos(i*pi/4), .326, .29*sin(i*pi/4)]
            self.spin(IRON, [(.038, 0), (0, .018)], at, 6, rot)
        self.setting(np.array([0, 1.08, 1.34]), .9)

    def lantern(self):
        for color, profile in [
            (IRON, [(0, 0), (.91, 0), (1, .11), (.99, .23), (.81, .45), (.78, .61), (0, .61)]),
            (GOLD, [(.94, .24), (.97, .3), (.87, .39), (.83, .39)]),
            (TEAL, [(.77, .44), (.89, .53), (.91, .64), (.82, .73), (.69, .76)]),
            (TEAL, [(0, 2.2), (.9, 2.19), (1, 2.27), (.97, 2.39), (.75, 2.49), (.52, 2.77), (.46, 2.9)]),
            (GOLD, [(.96, 2.24), (1.02, 2.28), (1, 2.38), (.92, 2.41)]),
            (COPPER, [(.45, 2.81), (.54, 2.89), (.57, 3.03), (.5, 3.12), (0, 3.14)])]:
            self.spin(color, profile, sides=18)
        self.spin("#FFFFFF", [(.59, .58), (.73, .83), (.8, 1.19), (.76, 1.65), (.62, 2.22)],
                  sides=20, finish="glow")
        for s in (-1, 1):
            self.put(IRON, sweep([(s*.73, .46, 0), (s*.98, .84, 0), (s*1.07, 1.19, 0),
                                  (s*1.07, 2, 0), (s*.84, 2.5, 0), (s*.51, 2.64, 0)], .105, sides=8), "metal")
            bail = [(s*.82, 2.45, 0), (s*.94, 2.94, 0), (s*.88, 3.41, 0), (s*.66, 3.69, 0), (s*.34, 3.76, 0)]
            self.put(GOLD, sweep(smooth_path(bail, 3), .069, sides=7), "metal")
            self.spin(GOLD, [(.152, -.12), (.182, .09), (.134, .178), (0, .19)], (s*.88, 2.44, 0), 10, FRONT)
            self.star(np.array([s*.43, 2.583, .51]), .126, turned(s*.69) @ turned(-.71, 0))
            for z in (-1, 1):
                line = np.array([[.58, .64, .49], [.39, .95, .706], [0, 1.41, .81],
                                 [-.43, 1.93, .54], [-.56, 2.27, .38]])
                self.put(BRONZE, sweep(line*[s, 1, z], .043, sides=6), "metal")
        self.handle(3.76, .43)
        self.setting(np.array([0, 1.41, .952]), .86)

    def finish(self, doc, blob):
        for i, mat in enumerate(doc["materials"]):
            if mat["name"] == "glow":
                p = next(b[2] for b in self.bits if b[1] == "glow")
                uv = np.c_[.5+.56*p[:, 0], .06+.88*(p[:, 1]-.58)/1.64]
                v, u = np.mgrid[:64, :64]/63
                light = np.exp(-((u-.5)/.45)**2-((v-.44)/.52)**2)
                paint = ramp("#EB5B21 #FFA528 #FFDE5D #FFF3AF", light)
                texture(doc, blob, i, uv, paint, 1.0)


SAGE, PINE = "#80B59B", "#305D59"


class Tester(Smith):
    def frame(self):
        WashBench.table(self)
        self.points["bench_top"] = np.array([0, 5, 0])
        for color, y, w, d, h in [(IRON, 5, 4.44, 3.3, .2), (GOLD, 5.14, 4.36, 3.19, .12),
                                  (PINE, 5.24, 4.31, 3.17, .48)]:
            self.molding(color, (-.86, y, -.19), w, d, .59, h, min(.21, h*.49), "metal")

        # A single casting curves up from the broad foot, around the throat
        # and across the top, with rounded rectangular sections through the bends.
        spine = np.array([[1.08, 5.74], [.97, 5.74], [-1.16, 5.74], [-1.74, 5.92],
                          [-2.12, 6.45], [-2.16, 7.36], [-2.12, 9.62], [-2.01, 10.4],
                          [-1.68, 10.95], [-1.14, 11.24], [-.51, 11.32], [.46, 11.32],
                          [.81, 11.32], [.92, 11.32]])
        widths = [.35, .53, .59, .64, .68, .72, .71, .79, .84, .87, .88, .88, .8, .62]
        # Round the elbow while keeping the ends of the casting short.
        profile = np.c_[spine, widths]
        smooth = np.vstack([profile[0], smooth_path(profile[1:-1], 2), profile[-1]])
        spine = smooth[:, :2]
        rows = []
        for (x, y), (dx, dy), r in zip(spine, unit(np.gradient(spine, axis=0)), smooth[:, 2]):
            u, v = pill(2*r, 2*r+.57, .29, 4).T
            rows.append(np.c_[x+dy*u, y-dx*u, v-.19])
        grid = np.array(rows)
        n = np.cross(np.gradient(grid, axis=0), np.roll(grid, -1, 1)-np.roll(grid, 1, 1))
        self.put(SAGE, rings(grid, n, True), "satin")
        self.box(PINE, (-2.13, 8.45, .798), (.87, 3.47, .18), .089, seg=2)
        for y in (7.04, 9.86):
            self.spin(GOLD, [(.092, 0), (.093, .06), (0, .1)], (-2.13, y, .856), 8, FRONT)
        self.star(np.array([-2.13, 8.43, .895]), .31)
        for y in (7.67, 9.2):
            self.box(GOLD, (-2.13, y, .895), (.053, .63, .023), .011, "metal")
        self.dial(np.array([0, 11.05, 1.54]), 1.43)
        self.spin(PINE, [(.43, 10.03), (.71, 10.26), (.78, 10.66)], (0, 0, -.19))
        self.spin(GOLD, [(.32, 9.8), (.49, 9.92), (.51, 10.13), (.45, 10.21)], (0, 0, -.19))
        self.spin(IRON, [(.145, 9.23), (.24, 9.31), (.24, 9.69), (.39, 9.84)], (0, 0, -.19))
        self.tip_y = 8.74
        self.spin(EDGE, [(0, self.tip_y), (.066, 8.779), (.175, 9.06), (.171, 9.32)], (0, 0, -.19))

    def screw(self):
        table = np.array([0, 8.04, -.19])
        wheel = np.array([0, 6.61, -.19])
        self.points["table_top"] = self.pivots["ScrewTable"] = table
        self.pivots["Handwheel"] = wheel
        self.spin(PINE, [(.88, -.48), (.84, -.35), (.61, -.27), (.56, -.07)], wheel)
        self.spin(GOLD, [(.49, -.22), (.53, -.18), (.53, .24), (.47, .3), (.29, .31)], wheel, 16, I3, "Handwheel")
        for i in range(4):
            rot = turned(i*pi/2+.42)
            self.put(GOLD, sweep(wheel+np.array([[.4, 0, 0], [1.03, -.05, 0], [1.23, 0, 0]]) @ rot.T,
                                 .093, sides=6, normal=(0, 1, 0)), "metal", "Handwheel")
        self.put(IRON, hoop(wheel, 1.23, .129, n=24, sides=7), "metal", "Handwheel")
        self.spin(OAK, [(0, -.15), (.13, -.11), (.096, .29), (.162, .41), (.13, .51), (0, .56)],
                  wheel+[1.23, 0, 0], 10, I3, "Handwheel", "satin")
        self.spin(STEEL, [(.27, -2.41), (.27, -.52), (.5, -.42)], table, 14, I3, "ScrewTable")
        length, turns = 1.15, 8
        self.thread_pitch = length / turns
        a = np.linspace(0, turns*tau, 97)
        thread = np.c_[.277*np.sin(a), -.61-length*a/(turns*tau), .277*np.cos(a)]
        self.put(EDGE, sweep(table+thread, .046, sides=4, normal=(0, 1, 0)), "metal", "ScrewTable")
        self.spin(IRON, [(.33, -.53), (.89, -.36), (.99, -.26), (.98, -.11)], table, 20, I3, "ScrewTable")
        self.spin(EDGE, [(.93, -.19), (1, -.13), (.97, -.025), (.9, 0), (0, 0)], table, 20, I3, "ScrewTable")

    def lever(self):
        hub = np.array([1.05, 10.59, -.19])
        self.pivots["Lever"] = hub
        self.spin(IRON, [(0, -.5), (.4, -.48), (.42, .43), (.34, .54), (0, .54)], hub, 16, FRONT)
        self.spin(GOLD, [(.24, .52), (.25, .56), (.19, .63), (0, .63)], hub, 12, FRONT)
        self.spin(GOLD, [(.2, -.29), (.27, .15), (.18, .49), (.138, 1.63), (.19, 1.86), (.17, 2.02)],
                  hub, 12, turned(-.44, 2) @ SIDE, "Lever")
        tip = hub+turned(-.44, 2) @ [2.09, 0, 0]
        self.put(WALNUT, ball(tip, (.44, .338, .338), 7, 12, turned(-.44, 2)), "metal", "Lever")

    def reference(self):
        at = np.array([2.34, 5, .61])
        for y, w, h, color in [(0, 1.81, .32, OAK), (.24, 1.85, .13, GOLD), (.33, 1.66, .09, "#621743")]:
            self.molding(color, at+[0, y, 0], w, w+.076, .26, h, .062, "metal" if color == GOLD else "satin")
        self.spin("#3D1032", [(.764, .417), (.67, .46), (0, .46)], at, finish="satin")
        self.spin(STEEL, [(.6, .426), (.639, .493), (.639, .71), (.603, .76)], at, 24)
        self.lathe(EDGE, [(.63, .71), (.59, .78), (.31, .78), (0, .78)], at, sides=24, e=0, finish="metal",
                   tint=lambda p, n: ramp("#6590B8 #DAFAFF #7D9FBE #F4FFFF", .5+.47*np.sin(7*p[:, 0]+3*p[:, 2])))


def build():
    forge = Forge("smith_forge")
    forge.hearth()
    forge.fire()
    forge.hood()
    forge.bellows()
    forge.rack()
    forge.tub()
    about = ("Points are [x, y, z] in each model. Ten units make one meter. The front faces +Z. "
             "The forge footprint gives width and depth in meters. "
             "Scale the stone by stone_scale and center its bounds on setting. Its front points along facing. "
             "Grip marks the middle of the hand. The screw table starts at table_top and the wood is at bench_top.")
    layout = {"_about": about}
    layout[forge.name] = forge.export(14000)

    anvil = Anvil("smith_anvil")
    anvil.log()
    anvil.head()
    anvil.hammer()
    anvil.export(4000)

    for name, shape in [("pickaxe", Tool.pickaxe), ("hoe", Tool.hoe), ("watering_can", Tool.watering_can),
                        ("lantern", Tool.lantern)]:
        tool = Tool("smith_"+name)
        shape(tool)
        layout[tool.name] = tool.export(3000)

    tester = Tester("hardness_tester")
    tester.frame()
    tester.screw()
    tester.lever()
    tester.reference()
    layout[tester.name] = tester.export(9000)
    layout[tester.name].update(tip_y=tester.tip_y, thread_pitch=tester.thread_pitch)

    path = DATA / "smith_models.json"
    temp = path.with_suffix(".json.tmp")
    temp.write_text(json.dumps(layout, indent="\t")+"\n", encoding="utf-8")
    temp.replace(path)


if __name__ == "__main__":
    build()
