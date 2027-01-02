"""Station Lanes: the small closed shops round Station Square. Metres, Y up, front +Z.

They join the street kit and share its one material. None of them has a door: every shop is a
kiosk that sells over a counter, and its shutter is down. The game paints the words on the
boards (data/town_fronts.json). Everything stays inside 2.15 x 1.6 m each way from the middle.
"""
from math import cos, pi, sin, tau

import numpy as np

from cute_mesh_glb import rotation_to, superquadric
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, HONEY_LIGHT, INK, ORANGE, PINK, ROCK,
                         ROCK_LIGHT, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, SOIL_TOP,
                         TEAL_DARK_LIGHT)
from cute_station_lanes import Lane
from cute_street_kit import leaf, oval


class Front(Lane):
    def __init__(self, name):
        super().__init__("front_"+name)

    def step(self, wide, deep, z=0.):
        """The low stone floor everything stands on, and its footing: the ground slopes away at the back."""
        # Courses of laid stone, each a little in or out, with its joints staggered.
        for k in range(4):
            w, d, y = wide-.07-.025*(k % 2), deep-.07-.025*(k % 2), -.15-.34*k
            self.body((ROCK, ROCK_LIGHT)[k % 2], (0, y, z), (w, .18, d), .3, .22, lat=5, lon=22)
            for x in np.arange(-wide*.74+.22*(k % 2), wide*.78, .62):
                for side in (-1, 1):
                    self.rod(ROCK_SHADOW, .016, [(x, y-.15, z+side*d), (x, y+.15, z+side*d)], 4)
            for u in np.arange(-deep*.66+.22*(k % 2), deep*.72, .58):
                for side in (-1, 1):
                    self.rod(ROCK_SHADOW, .016, [(side*w, y-.15, z+u), (side*w, y+.15, z+u)], 4)
        self.body(ROCK_SHADOW, (0, .05, z), (wide, .09, deep), .3, .22, lat=5, lon=26)
        self.body(ROCK_LIGHT, (0, .135, z), (wide-.05, .035, deep-.05), .4, .22, lat=4, lon=26)

    def bead(self, color, center, radius):
        self.body(color, center, (radius,)*3, 1, 1, None, 4, 6)

    def tuft(self, center, size, count=6, colors=(SAGE_DARK, SAGE, SAGE_LIGHT), seed=0.):
        """Fewer and wider leaves than in the street kit: a shop carries many of these."""
        x, y, z = center
        count = (count*2+2)//3
        for k in range(count):
            a = tau*k*.382+seed
            lean = .25+.85*(1-k/count)
            self.leaf(colors[k % len(colors)], (x+.18*size*cos(a), y, z+.18*size*sin(a)),
                      (cos(a)*lean, 1, sin(a)*lean), size*(.82+.18*sin(k*2.3)), size*.25, 4, 6)

    def flowers(self, center, size, count, color, seed=0.):
        x, y, z = center
        count = (count*2+2)//3
        for k in range(count):
            a = tau*k*.382+seed
            r = size*.52*(k/count)**.5
            tip = (x+r*cos(a), y+size*(.85-.35*(k/count)), z+r*sin(a))
            self.rod(SAGE_DARK, .014, [(x+r*.3*cos(a), y, z+r*.3*sin(a)), tip], 3)
            self.body(color, tip, (.08, .045, .08), .8, 1, None, 3, 6)
            self.body(HONEY if color != HONEY else ORANGE, (tip[0], tip[1]+.035, tip[2]), (.034, .027, .034), 1, 1, None, 3, 4)

    def vent(self, side, x, y, z, wide=.30, tall=.24, color=CREAM):
        """An air box bolted to a side wall: `side` is 1 for the right."""
        self.body(color, (x+side*.08, y, z), (.13, tall, wide), .25, .25, None, 5, 14)
        for k in range(4):
            self.body(SOIL_DARK, (x+side*.205, y-tall*.55+k*tall*.37, z), (.022, .024, wide*.74), .4, .3, None, 4, 8)

    def planks(self, colors, count, wide, tall, deep, y, z=0.):
        """Walls of stacked boards with soft edges."""
        h = tall/count
        for k in range(count):
            self.body(colors[k % len(colors)], (0, y+h*(k+.5), z), (wide-.012*(k % 2), h*.54, deep-.012*(k % 2)), .34, .16, lat=5, lon=18)

    def shutter(self, x, y, wide, tall, z, color, slats=9, frame=SOIL_DARK):
        """A roller shutter, all the way down, with its box, rails, handle and padlock."""
        rows = []
        for t in np.linspace(0, 1, slats*3+1):
            bulge = .022*abs(sin(pi*t*slats))
            rows.append([(x+u*wide/2, y+tall*(1-t), z+.02+bulge) for u in (-1, 0, 1)])
        self.patch(color, rows)
        for side in (-1, 1):
            self.rod(frame, .045, [(x+side*(wide/2+.02), y-.04, z+.02), (x+side*(wide/2+.02), y+tall+.03, z+.02)], 8, True)
        self.rod(frame, .085, [(x-wide/2-.06, y+tall+.04, z+.01), (x+wide/2+.06, y+tall+.04, z+.01)], 10, True)
        self.body(frame, (x, y+.02, z+.045), (wide/2, .042, .035), .4, .3, lat=4, lon=12)
        self.rod(HONEY, .016, [(x-.11, y+.10, z+.05), (x-.10, y+.13, z+.085), (x+.10, y+.13, z+.085), (x+.11, y+.10, z+.05)], 6)
        self.body(HONEY, (x, y-.03, z+.085), (.05, .05, .025), .4, .5, lat=5, lon=10)
        # A tube of light under the box, and a little of the light inside between the top slats.
        self.add("emit_strip", HONEY_LIGHT, superquadric((x, y+tall-.065, z+.075), (wide/2-.06, .022, .022), .5, .2, None, 4, 10))
        for k in (2, 3):
            t = k/slats
            self.add("emit_strip", HONEY, superquadric((x, y+tall*(1-t), z+.024), (wide/2-.03, .009, .010), .5, .2, None, 4, 8))

    def counter(self, x, y, wide, z, color=SOIL_TOP, deep=.17):
        self.body(color, (x, y, z+deep*.7), (wide/2, .045, deep), .35, .25, lat=5, lon=20)
        for side in (-1, 1):
            self.rod(SOIL_DARK, .025, [(x+side*wide*.38, y-.22, z), (x+side*wide*.38, y-.03, z+deep)], 6)

    def awning(self, x0, x1, y, z, deep, drop, stripes, colors, posts=False):
        """A striped cloth hood with a scalloped edge on a pipe frame."""
        for k in range(stripes):
            a, b = x0+(x1-x0)*k/stripes, x0+(x1-x0)*(k+1)/stripes
            rows = []
            for t in np.linspace(0, 1, 6):
                rows.append([(u, y-drop*t**1.5+.03*sin(pi*t), z+deep*t) for u in np.linspace(a, b, 5)])
            for t in (.5, 1):
                rows.append([(u, y-drop-.17*t*(.45+.55*sin(pi*(u-a)/(b-a))), z+deep+.012) for u in np.linspace(a, b, 5)])
            self.patch(colors[k % 2], rows, lined=True)
        self.rod(SOIL_DARK, .03, [(x0-.03, y+.01, z), (x1+.03, y+.01, z)], 7, True)
        for x in (x0+.03, x1-.03):
            self.rod(SOIL_DARK, .018, [(x, y-drop-.05, z+.02), (x, y-drop-.03, z+deep-.02)], 6)
            if posts:
                self.turned(SOIL_DARK, [(.045, .15), (.04, y-drop)], (x, z+deep-.03), 8)

    def window(self, x, y, rx, ry, z, frame=CLAY, bars=True):
        self.on("prop", frame, (x, y, z), (rx+.075, ry+.075, .05), .3, .3, None, 6, 16)
        self.add("emit_window", HONEY_LIGHT, superquadric((x, y, z+.035), (rx, ry, .03), .3, .3, None, 5, 14))
        if bars:
            self.rod(frame, .018, [(x, y-ry, z+.068), (x, y+ry, z+.068)], 6)
            self.rod(frame, .018, [(x-rx, y, z+.068), (x+rx, y, z+.068)], 6)

    def porthole(self, center, radius, way=(0, 0, 1), frame=HONEY):
        """A round window facing `way`, bolted on."""
        d = np.array(way, dtype=float)
        d /= np.linalg.norm(d)
        c, rot = np.array(center), rotation_to(tuple(d))
        self.disc(frame, tuple(c), radius+.075, .05, tuple(d), 18)
        self.add("emit_window", HONEY_LIGHT, superquadric(tuple(c+d*.035), (radius, .035, radius), .6, 1, rot, 5, 18))
        for k in range(6):
            a = tau*k/6+.3
            self.bead(SOIL_DARK, tuple(c+d*.055+rot@np.array((cos(a), 0, sin(a)))*(radius+.04)), .018)

    def board(self, x, y, wide, tall, z, color=HONEY, rim=CLAY, lamps=True):
        """A painted plank for the shop's name."""
        self.on("prop", rim, (x, y, z), (wide/2+.05, tall/2+.05, .035), .22, .14, None, 5, 18)
        self.on("shine_board", color, (x, y, z+.035), (wide/2, tall/2, .035), .22, .12, None, 6, 20)
        for a in (-1, 1):
            for b in (-1, 1):
                self.disc(ROCK_SHADOW, (x+a*(wide/2-.07), y+b*(tall/2-.07), z+.068), .024, .012, (0, 0, 1), 8)
        if lamps:
            for a in (-.55, .55):  # bent lamps that light the words
                u, top = x+a*wide/2, y+tall/2
                self.rod(SOIL_DARK, .014, [(u, top, z), (u, top+.16, z+.03), (u, top+.20, z+.14), (u, top+.14, z+.20)], 5)
                self.turned(rim, [(.03, top+.15), (.085, top+.07), (.08, top+.06)], (u, z+.20), 9)
                self.add("emit_lamp", HONEY_LIGHT, superquadric((u, top+.07, z+.20), (.05, .035, .05), 1, 1, None, 4, 8))

    def note(self, x, y, z, up=.31):
        """A little slate on a string, for the closed words."""
        for side in (-1, 1):
            self.rod(SAND, .010, [(x, y+up, z+.02), (x+side*.34, y+.17, z+.02)], 4)
        self.bead(HONEY, (x, y+up+.005, z+.02), .026)
        self.on("prop", SOIL_DARK, (x, y, z), (.46, .20, .022), .2, .14, None, 5, 16)
        self.on("shine_slate", CREAM, (x, y, z+.018), (.425, .165, .018), .2, .12, None, 5, 16)

    def vine(self, points, size=.2, seed=0.):
        pts = np.array(points, dtype=float)
        self.rod(SAGE_DARK, .018, points, 5)
        reach = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        for k, d in enumerate(np.arange(.04, reach[-1], size*.55)):
            p = [np.interp(d, reach, pts[:, j]) for j in range(3)]
            a = k*2.4+seed
            self.leaf((SAGE_DARK, SAGE, SAGE_LIGHT)[k % 3], p, (cos(a), .25-.5*(k % 2), abs(sin(a))*.5+.3), size, size*.34, 4, 7)

    def dish(self, center, radius, way):
        """A homemade dish with a lit tip."""
        d = np.array(way, dtype=float)
        d /= np.linalg.norm(d)
        rot, c = rotation_to(tuple(d)), np.array(center, dtype=float)
        rows = [[tuple(c+rot@np.array((r*cos(a), .38*r*r/radius, -r*sin(a)))) for a in np.linspace(0, tau, 17)] for r in np.linspace(.02, radius, 5)]
        self.patch(CREAM, rows, lined=True)
        rim = [tuple(c+rot@np.array((radius*cos(a), .38*radius, radius*sin(a)))) for a in np.linspace(0, tau, 17)]
        self.rod(CLAY, .022, rim, 6)
        tip = tuple(c+d*radius*.75)
        for a in (0, tau/3, 2*tau/3):
            self.rod(ROCK_SHADOW, .011, [tuple(c+rot@np.array((radius*.8*cos(a), .25*radius, radius*.8*sin(a)))), tip], 5)
        self.add("emit_lamp", HONEY, superquadric(tip, (.045, .045, .045), 1, 1, None, 5, 8))

    def hanging(self, x, y, z, size=1.):
        """A lantern on a short hook: y is where the hook starts."""
        self.rod(SOIL_DARK, .011, [(x, y, z), (x, y-.10*size, z)], 5)
        self.lantern_at((x, y-.34*size, z), size)

    def pipe(self, points, radius=.05, color=ROCK_SHADOW):
        self.rod(color, radius, points, 8, True)
        for p in points[1:-1]:
            self.body(HONEY, p, (radius*1.35,)*3, .7, .7, None, 5, 8)


def noodles():
    """A clay shop under a low dome, with a big bowl on top and a stove pipe."""
    s = Front("noodles")
    s.step(2.0, 1.45)
    s.body(CLAY, (0, 1.12, -.12), (1.78, 1.06, 1.16), .17, .3, lat=8, lon=32)
    # A lighter band of bricks at the foot and a few showing through the plaster.
    for k in range(11):
        s.body((SOIL_TOP, SAND)[k % 2], (-1.5+.30*k, .31, 1.02), (.14, .085, .05), .3, .3, lat=4, lon=8)
    for x, y in ((-1.52, 1.55), (-1.40, 1.72), (1.50, 1.20), (1.42, 1.37), (1.55, 1.54)):
        s.body(SOIL_TOP, (x, y, .995), (.10, .06, .05), .3, .3, lat=4, lon=8)
    # The dome, its ribs and its rim.
    s.body(TEAL_DARK_LIGHT, (0, 2.10, -.12), (1.86, .92, 1.27), .95, .42, lat=10, lon=32)
    s.body(CREAM, (0, 2.12, -.12), (1.95, .085, 1.34), .5, .36, lat=5, lon=32)
    for x in (-1.1, 0, 1.1):
        r = (1-(abs(x)/1.86)**(2/.42))**.21
        s.rod(CREAM, .035, [(x*(1-.1*sin(a)), 2.12+.91*sin(a)*(1-.09*abs(x)), -.12+1.25*r*cos(a)) for a in np.linspace(.05, pi-.05, 11)], 6)
    # The bowl, with noodles, an egg and two sticks.
    s.turned(SOIL_DARK, [(.20, 2.92), (.24, 2.98), (.20, 3.06)], (0, .0), 12)
    s.turned(BERRY, [(.12, 3.02), (.20, 3.03), (.40, 3.16), (.50, 3.34), (.53, 3.40), (.50, 3.42), (.46, 3.38)], (0, .0), 18)
    s.turned(CREAM, [(.475, 3.26), (.50, 3.28), (.515, 3.33), (.50, 3.345)], (0, .0), 18)
    for k in range(7):
        a = tau*k/7
        s.rod(HONEY_LIGHT, .05, [(.34*cos(a), 3.37, .34*sin(a)), (.20*cos(a+.7), 3.46, .20*sin(a+.7)), (.10*cos(a+1.8), 3.43, .10*sin(a+1.8))], 6, True)
    s.body(CREAM, (.17, 3.47, .17), (.12, .07, .10), .8, 1, None, 5, 10)
    s.body(ORANGE, (.17, 3.525, .17), (.055, .035, .05), .8, 1, None, 4, 8)
    for d in (0, .09):
        s.rod(SOIL_DARK, .022, [(-.05+d, 3.40, .05), (-.62+d, 3.78, -.12)], 6, True)
    # A closed serving hatch on the left, a warm round window on the right.
    s.shutter(-.52, 1.02, 1.55, .78, 1.04, SAGE, 6)
    s.counter(-.52, .95, 1.75, 1.02)
    s.porthole((1.02, 1.32, 1.04), .27)
    s.awning(-1.52, .52, 2.02, 1.02, .52, .22, 7, (CREAM, SAGE_DARK))
    for x in (-1.05, -.5, .05):  # stools
        s.turned(SOIL_DARK, [(.12, .15), (.05, .19), (.045, .50)], (x, 1.36), 9)
        s.body(BERRY, (x, .54, 1.36), (.155, .055, .155), .6, 1, None, 5, 12)
    s.pipe([(1.62, .55, -.35), (1.84, .70, -.35), (1.84, 2.95, -.35), (1.84, 3.15, -.35)], .075)
    s.turned(CLAY, [(.17, 3.13), (.15, 3.22), (.05, 3.30), (0, 3.31)], (1.84, -.35), 10)
    s.hanging(.72, 2.02, 1.28, 1.1)
    s.pot(TEAL_DARK_LIGHT, (1.45, 1.30), .17, .30)
    s.tuft((1.45, .27, 1.30), .38, 8)
    for x in (-1.05, .05):
        s.rod(SOIL_DARK, .03, [(x, 2.10, 1.12), (x, 2.62, 1.20)], 7, True)
    s.board(-.50, 2.50, 1.60, .56, 1.24, CREAM)
    # On the edge of the counter: the awning would hide it on the shutter.
    s.note(-.52, .80, 1.325, .23)
    s.vent(1, 1.76, 1.35, -.55)
    s.vent(-1, -1.76, 1.35, .30, .34)
    s.pipe([(-1.90, .15, -.40), (-1.90, 1.9, -.40), (-1.60, 2.1, -.40)], .05)
    return s


def radios():
    """A shop bolted together from old rover panels under a rounded tin roof."""
    s = Front("radios")
    s.step(1.95, 1.4)
    s.body(SAGE, (0, 1.10, -.10), (1.72, 1.02, 1.10), .15, .2, lat=8, lon=30)
    # Panels of different metal, each with its bolts.
    for x, y, w, h, color in ((-1.28, 1.52, .33, .40, CREAM), (-1.28, .66, .34, .36, ORANGE), (1.30, .62, .33, .34, CREAM)):
        s.on("prop", color, (x, y, .985), (w, h, .03), .18, .16, None, 5, 16)
        for a in (-1, 1):
            for b in (-1, 1):
                s.bead(ROCK_SHADOW, (x+a*(w-.07), y+b*(h-.07), 1.015), .022)
    for z in (-.62, .12):
        s.on("prop", CREAM if z < 0 else SAGE_LIGHT, (1.70, 1.02, z), (.03, .62, .30), .2, .2, None, 5, 14)
        for a in (-1, 1):
            for b in (-1, 1):
                s.bead(ROCK_SHADOW, (1.735, 1.02+b*.5, z+a*.22), .022)
    # The rounded roof with its ribs, and lit ends.
    for k in range(13):
        x = -1.80+.30*k
        arc = [(x, 2.02+.72*sin(a), -.10+1.20*cos(a)) for a in np.linspace(-.02, pi+.02, 10)]
        s.rod(SOIL_TOP if k % 6 == 0 else CLAY, .06 if k % 6 == 0 else .05, arc, 5, True)
    sheet = [[(x, 2.02+.72*sin(a), -.10+1.20*cos(a)) for x in np.linspace(-1.80, 1.80, 4)] for a in np.linspace(pi, 0, 13)]
    s.patch(CLAY, sheet, lined=True)
    for side in (-1, 1):
        ring = [(1.14*cos(a), .68*sin(a)) for a in np.linspace(0, pi, 12)]
        fan = [[(side*1.70, 2.02+v*t, -.10+u*t) for u, v in ring] for t in (.03, 1)]
        s.patch(CREAM, fan, reverse=side > 0, lined=True)
        s.porthole((side*1.71, 2.32, -.10), .18, (side, 0, 0))
    # The closed hatch is an old rover hood, held by two catches.
    s.shutter(.30, .92, 1.50, .86, .98, TEAL_DARK_LIGHT, 7)
    s.counter(.30, .84, 1.70, .98, CREAM)
    s.awning(-.58, 1.18, 2.02, .98, .44, .16, 6, (CREAM, ORANGE))
    # A dish, a whip aerial and a speaker horn.
    s.pipe([(-1.0, 2.55, -.2), (-1.0, 3.05, -.2)], .05)
    s.dish((-1.0, 3.10, -.12), .46, (.35, .62, .7))
    s.rod(ROCK_SHADOW, .022, [(1.25, 2.5, -.4), (1.25, 3.55, -.4)], 6, True)
    for y, w in ((2.98, .30), (3.18, .22), (3.38, .14)):
        s.rod(ROCK_SHADOW, .014, [(1.25-w, y, -.4), (1.25+w, y, -.4)], 5, True)
    s.add("emit_eye", ORANGE, superquadric((1.25, 3.58, -.4), (.05, .05, .05), 1, 1, None, 5, 8))
    # A big old radio stands at the side.
    s.body(SOIL_TOP, (-1.28, .98, 1.18), (.30, .03, .18), .4, .3, lat=4, lon=12)
    s.body(HONEY, (-1.28, 1.20, 1.17), (.26, .19, .13), .3, .3, lat=6, lon=16)
    s.disc(SOIL_DARK, (-1.36, 1.20, 1.29), .12, .02, (0, 0, 1), 14)
    s.disc(CREAM, (-1.36, 1.20, 1.305), .08, .015, (0, 0, 1), 12)
    for y in (1.13, 1.27):
        s.disc(CLAY, (-1.13, y, 1.29), .035, .025, (0, 0, 1), 9)
    s.rod(SOIL_DARK, .016, [(-1.48, 1.38, 1.17), (-1.44, 1.47, 1.17), (-1.12, 1.47, 1.17), (-1.08, 1.38, 1.17)], 6)
    s.barrel((1.48, 1.22), .22, .46)
    for k, a in enumerate((.3, 1.5, 2.7)):
        s.rod((SAND, ROCK_SHADOW, CLAY)[k], .03, [(1.48+.06*cos(a), .40, 1.22+.06*sin(a)), (1.48+.17*cos(a), .86+.1*k, 1.22+.12*sin(a))], 6, True)
    s.hanging(-.86, 2.05, 1.18, 1.05)
    for x in (-.25, .85):
        s.rod(SOIL_DARK, .03, [(x, 2.04, 1.06), (x, 2.60, 1.12)], 7, True)
    s.board(.30, 2.46, 1.60, .56, 1.17, CREAM, SOIL_DARK)
    s.note(.30, 1.34, 1.05)
    return s


def flowers():
    """A green shop with a garden on its roof and pots on steps."""
    s = Front("flowers")
    s.step(1.9, 1.5)
    s.planks((SAGE_LIGHT, SAGE), 7, 1.62, 1.98, 1.05, .16, -.22)
    for x in (-1.58, 1.58):
        for z in (-1.20, .78):
            s.turned(CREAM, [(.10, .15), (.095, 2.14), (.11, 2.17), (.10, 2.24), (0, 2.26)], (x, z), 10)
    # The roof bed, full to the brim.
    s.body(SOIL_TOP, (0, 2.27, -.22), (1.82, .17, 1.24), .24, .18, lat=6, lon=28)
    s.body(CREAM, (0, 2.42, -.22), (1.86, .045, 1.28), .4, .18, lat=4, lon=28)
    s.body(SOIL_DARK, (0, 2.44, -.22), (1.72, .05, 1.14), .4, .18, lat=4, lon=24)
    for k in range(13):
        x, z = -1.45+.58*(k % 6)+.15*(k//6), (-.95, -.30, .45)[k//6]
        s.tuft((x if k < 12 else .05, 2.44, z), .44+.14*sin(k*1.9)**2, 6, seed=k*.7)
    for k, (x, z, c) in enumerate(((-1.2, .55, PINK), (-.45, .62, HONEY), (.35, .58, BERRY), (1.15, .5, PINK), (-.8, -.4, CREAM), (.7, -.5, HONEY))):
        s.flowers((x, 2.46, z), .58, 7, c, k*1.)
    # One small round tree grows there.
    s.rod(SOIL_DARK, .055, [(1.0, 2.42, -.6), (1.06, 2.8, -.6), (1.0, 3.1, -.6)], 7)
    for dx, dy, dz, r in ((0, 0, 0, .36), (-.24, -.10, .10, .25), (.25, -.08, .06, .26), (.04, .18, -.05, .26)):
        s.body((SAGE, SAGE_LIGHT, SAGE_DARK, SAGE_LIGHT)[int(r*100) % 4], (1.0+dx, 3.32+dy, -.6+dz), (r, r*.86, r), .9, 1, None, 7, 12)
    s.vine([(-1.66, 2.40, .98), (-1.72, 1.9, .96), (-1.62, 1.4, .98), (-1.68, .95, .96)], .22)
    s.vine([(1.68, 2.40, .62), (1.74, 2.0, .60), (1.70, 1.5, .64)], .22, 1.)
    s.vine([(1.72, 2.40, -.5), (1.74, 1.8, -.52), (1.70, 1.3, -.5), (1.74, .8, -.5)], .24, 2.)
    # Window on the left, closed hatch on the right.
    s.window(-.95, 1.30, .36, .42, .84, CREAM)
    s.shutter(.52, .96, 1.35, .88, .84, CREAM, 7, CLAY)
    s.counter(.52, .88, 1.5, .84)
    s.awning(-.28, 1.32, 2.12, .84, .48, .2, 5, (CREAM, PINK))
    # Steps of pots.
    for k, (y, z) in enumerate(((.30, 1.02), (.18, 1.28))):
        s.body(SOIL_TOP, (-.95, y, z), (.60, .035, .13), .4, .25, lat=4, lon=14)
    for x, y, z, c, f in ((-1.35, .33, 1.02, CLAY, HONEY), (-.95, .33, 1.02, TEAL_DARK_LIGHT, PINK), (-.56, .33, 1.02, CREAM, BERRY), (-1.18, .20, 1.30, ORANGE, CREAM), (-.74, .20, 1.30, CLAY, PINK)):
        p = [(0, 0), (.08, 0), (.115, .16), (.12, .19), (.10, .195), (0, .17)]
        s.turned(c, [(r, v+y) for r, v in p], (x, z), 10)
        s.flowers((x, y+.15, z), .36, 7, f, x)
        s.tuft((x, y+.15, z), .20, 5, seed=x)
    s.barrel((1.42, 1.18), .24, .44)
    s.tuft((1.42, .55, 1.18), .40, 9, seed=.4)
    s.flowers((1.42, .58, 1.18), .55, 10, HONEY, 2.)
    s.board(.45, 2.42, 1.56, .54, 1.10, CREAM, CLAY)
    s.note(.52, 1.40, .91)
    s.pipe([(-1.74, .15, -.62), (-1.74, 2.05, -.62), (-1.74, 2.05, .1), (-1.74, .9, .1)], .045, CLAY)
    return s


def tea():
    """An old water tank turned into a tea kiosk, with the pot on the roof."""
    s = Front("tea")
    for k in range(4):
        y = -.15-.34*k
        r = 1.52-.025*(k % 2)
        s.turned((ROCK, ROCK_LIGHT)[k % 2], [(r-.05, y-.18), (r, y-.14), (r, y+.14), (r-.05, y+.18)], sides=30)
        for j in range(15):
            a = tau*(j+.5*(k % 2))/15
            s.rod(ROCK_SHADOW, .016, [(r*cos(a), y-.15, r*sin(a)), (r*cos(a), y+.15, r*sin(a))], 4)
    s.turned(ROCK_SHADOW, [(1.46, 0), (1.52, 0), (1.56, .05), (1.50, .13), (1.44, .16), (0, .16)], sides=30)
    s.turned(CREAM, [(1.28, .14), (1.34, .22), (1.35, .6), (1.35, 1.7), (1.33, 2.0), (1.25, 2.10), (1.0, 2.12)], sides=32)
    for y in (.34, 1.02, 1.92):
        s.turned(CLAY, [(1.34, y-.055), (1.385, y-.035), (1.385, y+.035), (1.34, y+.055)], sides=32)
    for k in range(16):
        a = tau*k/16
        s.bead(HONEY, (1.385*cos(a), .34, 1.385*sin(a)), .022)
    # A soft pointed roof in two layers.
    s.turned(CLAY, [(1.40, 2.06), (1.62, 2.03), (1.68, 2.07), (1.62, 2.14), (1.25, 2.36), (.86, 2.54)], sides=32)
    s.turned(CREAM, [(.98, 2.48), (1.02, 2.47), (1.03, 2.51), (.96, 2.55)], sides=28)
    s.turned(CLAY, [(.92, 2.53), (.97, 2.55), (.62, 2.74), (.34, 2.83), (.20, 2.86)], sides=26)
    # The teapot.
    s.turned(DEEP_TEAL, [(.19, 2.84), (.23, 2.87), (.38, 3.0), (.43, 3.16), (.38, 3.32), (.24, 3.42), (.20, 3.43)], sides=18)
    s.turned(HONEY, [(.22, 3.41), (.24, 3.44), (.16, 3.50), (.05, 3.53), (.04, 3.56)], sides=14)
    s.bead(HONEY, (0, 3.60, 0), .055)
    s.rod(DEEP_TEAL, .065, [(-.34, 3.08, .14), (-.52, 3.16, .2), (-.60, 3.34, .24), (-.70, 3.42, .28)], 8, True)
    s.rod(HONEY, .032, [(.36, 3.28, -.12), (.58, 3.32, -.2), (.64, 3.14, -.22), (.54, 3.0, -.18), (.38, 3.02, -.13)], 7)
    s.turned(CREAM, [(.425, 3.11), (.44, 3.13), (.44, 3.19), (.42, 3.21)], sides=18)
    # A flat hatch is let into the round wall.
    s.body(SOIL_TOP, (0, 1.36, 1.02), (.86, .62, .36), .16, .14, lat=6, lon=20)
    s.shutter(0, .96, 1.36, .80, 1.36, SAGE, 7)
    s.counter(0, .88, 1.60, 1.30, SOIL_TOP, .15)
    s.awning(-.90, .90, 2.0, 1.34, .28, .12, 7, (CREAM, BERRY))
    for a in (.05, pi-.05):
        s.porthole((1.35*cos(a), 1.42, 1.35*sin(a)), .26, (cos(a), 0, sin(a)))
    # Three cups on the counter.
    for x, c in ((-.55, ORANGE), (-.34, CREAM), (.52, DEEP_TEAL)):
        s.turned(c, [(0, .925), (.05, .925), (.065, .96), (.07, 1.03), (.06, 1.03), (.05, .98), (0, .97)], (x, 1.50), 10)
    # The old filler pipe comes down the side.
    s.pipe([(1.1, 1.95, -.9), (1.28, 1.75, -1.02), (1.28, .5, -1.02), (1.2, .2, -.95)], .055)
    s.gear(HONEY, (-1.02, .68, 1.0), .15, .05, 8, .03)
    s.pot(CLAY, (1.18, 1.10), .20, .36)
    s.tuft((1.18, .33, 1.10), .42, 8, seed=.5)
    s.flowers((1.18, .36, 1.10), .5, 8, CREAM, .5)
    s.hanging(-1.18, 2.05, 1.02, 1.15)
    for x in (-.35, .35):
        s.rod(SOIL_DARK, .03, [(x, 2.10, 1.40), (x, 2.52, 1.46)], 7, True)
    s.board(0, 2.42, 1.10, .54, 1.50, CREAM, SOIL_DARK)
    s.note(0, 1.38, 1.43)
    return s


def lamps():
    """A board shop with a deep gable and lanterns under its eaves."""
    s = Front("lamps")
    s.step(1.75, 1.5)
    s.planks((SAND, CREAM), 7, 1.38, 1.86, 1.02, .16, -.22)
    for x in (-1.36, 1.36):
        for z in (-1.18, .74):
            s.turned(SOIL_DARK, [(.095, .15), (.085, 2.05)], (x, z), 9)
    # The gable wall.
    for k in range(5):
        w = 1.30*(1-(k+.3)/5.3)
        s.body((CREAM, SAND)[k % 2], (0, 2.08+.17*k, -.22), (w, .092, .98), .34, .14, lat=5, lon=20)
    # The roof: three overlapping rows of soft boards a side.
    for side in (-1, 1):
        slope = rotation_to((side*.62, .78, 0))
        for k in range(4):
            t = k/3.
            s.body((TEAL_DARK_LIGHT, DEEP_TEAL)[k % 2], (side*(1.60-1.36*t), 1.98+1.08*t+.045*(k % 2), -.10), (.34, .065, 1.48), .4, .2, slope, 5, 18)
    s.rod(CLAY, .09, [(0, 3.22, -1.60), (0, 3.17, -.9), (0, 3.15, -.1), (0, 3.17, .7), (0, 3.22, 1.40)], 9, True)
    s.porthole((0, 2.52, .80), .22)
    # A closed hatch nearly as wide as the shop.
    s.shutter(.0, .92, 1.90, .88, .84, CLAY, 7)
    s.counter(0, .84, 2.15, .84)
    # The eaves beam and its lanterns, no two hung alike.
    s.rod(SOIL_DARK, .05, [(-1.62, 2.06, 1.22), (1.62, 2.06, 1.22)], 8, True)
    for x in (-1.36, 1.36):
        s.rod(SOIL_DARK, .035, [(x, 1.70, .78), (x, 2.04, 1.20)], 7, True)
    for x, size in ((-1.45, 1.35), (-.98, .95), (.98, 1.0), (1.45, 1.4)):
        s.hanging(x, 2.04, 1.22, size)
    for x, size in ((-.62, .85), (.66, 1.)):
        s.lantern_at((x, .885+.17*size, 1.0), size)
    # Glass balls for net lamps in a crate, and a spare frame.
    s.body(SOIL_TOP, (-1.18, .30, 1.10), (.30, .16, .22), .2, .2, lat=5, lon=16)
    for k, (x, z, c) in enumerate(((-1.30, 1.04, TEAL_DARK_LIGHT), (-1.08, 1.02, HONEY), (-1.19, 1.20, CREAM))):
        s.body(c, (x, .50, z), (.11, .11, .11), 1, 1, None, 6, 10)
    s.barrel((1.28, 1.12), .22, .42)
    s.tuft((1.28, .53, 1.12), .34, 8, seed=.9)
    s.vine([(1.50, 1.95, -.9), (1.46, 1.5, -.7), (1.48, 1.0, -.8), (1.46, .5, -.7)], .22, .5)
    s.board(0, 2.36, 1.44, .54, 1.24, CREAM, CLAY)
    s.note(0, 1.34, .91)
    s.vent(1, 1.38, 1.20, -.30, .32, .26, CLAY)
    s.vent(-1, -1.38, 1.20, -.30, .32, .26, CLAY)
    return s


def bread():
    """A plump oven of a shop: rounded clay, an arch, and a loaf hung out in front."""
    s = Front("bread")
    s.step(1.95, 1.45)
    s.body(SAND, (0, 1.05, -.14), (1.74, 1.72, 1.18), .62, .5, lat=12, lon=32)
    for y, w, d in ((.34, 1.69, 1.15),):
        s.body(ROCK, (0, y, -.14), (w+.06, .20, d+.05), .3, .46, lat=5, lon=32)
    # A brown crust over the top: the roof. It ends in a soft wavy edge, like a loaf that rose too far.
    def skin(up, a, out):
        r = cos(up)**.62
        return (1.74*out*r*np.sign(cos(a))*abs(cos(a))**.5, 1.05+1.72*out*sin(up)**.62, -.14+1.18*out*r*np.sign(sin(a))*abs(sin(a))**.5)
    rows = []
    for t in (0, .12, .28, .46, .64, .82, .94, 1, 1.02):
        out = 1.0 if t > 1 else 1.05 if t < .9 else 1.045 if t < 1 else 1.03
        rows.append([skin(pi/2*(1-t)+t*(.40+.07*sin(7*a+.6)), a, out) for a in np.linspace(tau, 0, 49)])
    s.patch(CLAY, rows, lined=True)
    for x0 in (-.95, -.30, .35):  # the baker's cuts
        cut = []
        for t in np.linspace(0, 1, 7):
            x, z = x0+.42*t, .48-1.1*t
            r = (abs(x/1.827)**4+abs((z+.14)/1.239)**4)**.25
            cut.append((x, 1.05+1.806*(1-r**(2/.62))**.31, z))
        for side, w in ((0, .055),):
            s.rod(HONEY_LIGHT, w, cut, 7, True)
    # A stout chimney of bricks.
    for k in range(5):
        s.body((CLAY, SOIL_TOP)[k % 2], (.95, 2.62+.15*k, -.55), (.25-.01*k, .085, .25-.01*k), .3, .3, lat=4, lon=14)
    s.body(ROCK_SHADOW, (.95, 3.36, -.55), (.29, .055, .29), .4, .3, lat=4, lon=14)
    # The brick arch round a closed hatch.
    s.body(SOIL_TOP, (-.35, 1.22, .86), (.98, .74, .26), .34, .2, lat=7, lon=22)
    s.shutter(-.35, .86, 1.40, .84, 1.10, HONEY, 7)
    for k in range(9):
        a = pi*k/8
        s.body((CLAY, SAND)[k % 2], (-.35-.90*cos(a), 1.70+.34*sin(a), 1.10), (.13, .10, .09), .35, .35, rotation_to((-cos(a)*.6, 1, 0)), 5, 9)
    s.counter(-.35, .80, 1.75, 1.06)
    s.porthole((1.16, 1.42, .92), .25, (.35, .05, 1))
    # The loaf on its bracket.
    s.rod(SOIL_DARK, .035, [(-1.42, 1.95, .70), (-1.62, 2.28, .95), (-1.55, 2.42, 1.30)], 7, True)
    for x in (-.24, .24):
        s.rod(SAND, .010, [(-1.55, 2.42, 1.28), (-1.55+x, 2.14, 1.28)], 5)
    s.body(ORANGE, (-1.55, 2.04, 1.28), (.42, .15, .13), .8, .8, None, 7, 14)
    for x in (-.2, 0, .2):
        s.rod(HONEY_LIGHT, .024, [(-1.55+x-.05, 2.16, 1.30), (-1.55+x+.05, 2.11, 1.40)], 6, True)
    # Firewood, and flour sacks by the wall.
    for row in range(3):
        for k in range(4-row):
            x = 1.02+.20*k+.10*row
            s.rod(SOIL_TOP, .095, [(x, .25+.17*row, .94), (x, .25+.17*row, 1.34)], 9, True)
            s.disc(SAND, (x, .25+.17*row, 1.345), .082, .012, (0, 0, 1), 10)
    for x, z, r in ((-1.52, 1.10, .21), (-1.24, 1.26, .17)):
        s.body(CREAM, (x, .15+r*1.2, z), (r, r*1.25, r*.9), .6, .8, None, 7, 12)
        s.turned(CLAY, [(r*.42, .15+r*2.3), (r*.5, .15+r*2.36), (r*.42, .15+r*2.42)], (x, z), 9)
        s.body(CREAM, (x, .15+r*2.55, z), (r*.55, r*.24, r*.5), .8, 1, None, 5, 9)
    s.board(-.35, 2.40, 1.50, .54, 1.16, CREAM, CLAY)
    for x in (-.85, .15):
        s.rod(SOIL_DARK, .03, [(x, 2.02, 1.08), (x, 2.55, 1.13)], 7, True)
    s.note(-.35, 1.28, 1.17)
    for side in (-1, 1):
        s.porthole((side*1.70, 1.25, -.20), .24, (side, .05, 0))
    return s


def hats():
    """A narrow shop under one enormous hat."""
    s = Front("hats")
    s.step(1.6, 1.4)
    s.body(PINK, (0, 1.10, -.12), (1.34, 1.04, 1.06), .2, .42, lat=8, lon=30)
    s.body(CREAM, (0, .36, -.12), (1.38, .20, 1.10), .3, .42, lat=5, lon=30)
    for x in (-1.0, 1.0):
        s.rod(CREAM, .045, [(x, .5, .92), (x, 2.1, .92)], 7)
    # The hat: a wavy brim, a crown with a dent, a ribbon and a feather.
    rows, under = [], []
    for v in np.linspace(0, 1, 5):
        rows.append([((1.05+.80*v)*cos(a), 2.24-.10*v+.10*v*v*sin(2*a+.5), -.10+(.82+.66*v)*sin(a)) for a in np.linspace(tau, 0, 33)])
    s.patch(TEAL_DARK_LIGHT, rows, lined=True)
    s.rod(DEEP_TEAL, .05, [(1.85*cos(a), 2.14+.10*sin(2*a+.5), -.10+1.48*sin(a)) for a in np.linspace(0, tau, 33)], 7)
    s.body(TEAL_DARK_LIGHT, (0, 2.58, -.10), (1.06, .60, .84), .5, .8, lat=9, lon=28)
    s.body(HONEY, (0, 2.38, -.10), (1.10, .12, .88), .3, .8, lat=5, lon=28)
    for x in (-.13, .13):
        s.leaf(HONEY, (.45, 2.40, .70), (x*6, .5, .3), .34, .11, 5, 10)
    s.bead(ORANGE, (.45, 2.42, .76), .07)
    s.leaf(CREAM, (.78, 2.42, .40), (.35, 1, -.15), .95, .13, 7, 10)
    s.leaf(ORANGE, (.90, 2.42, .30), (.55, 1, -.25), .70, .10, 7, 10)
    # A tall lit window with a hat on show, and a closed hatch.
    s.window(.62, 1.32, .30, .46, .93, CREAM, False)
    s.body(SOIL_DARK, (.62, 1.22, 1.0), (.19, .024, .035), .6, 1, None, 4, 12)
    s.body(SOIL_DARK, (.62, 1.31, 1.0), (.11, .10, .03), .5, .8, None, 5, 10)
    s.body(ORANGE, (.62, 1.25, 1.015), (.115, .022, .03), .5, .8, None, 4, 10)
    s.rod(SOIL_DARK, .02, [(.62, 1.2, .995), (.62, .9, .995)], 6)
    s.shutter(-.42, .92, 1.05, .86, .93, CREAM, 7, CLAY)
    s.counter(-.42, .84, 1.2, .93)
    # A hat stand outside.
    s.turned(SOIL_DARK, [(.19, .15), (.06, .19), (.03, .25), (.03, 1.42), (.045, 1.45), (0, 1.48)], (1.30, 1.08), 9)
    for a, y, c in ((.4, 1.18, ORANGE), (2.6, .92, CREAM), (4.4, 1.30, BERRY)):
        x, z = 1.30+.16*cos(a), 1.08+.16*sin(a)
        s.rod(SOIL_DARK, .018, [(1.30, y-.06, 1.08), (x, y, z)], 5)
        s.body(c, (x, y, z), (.20, .025, .20), .6, 1, None, 4, 12)
        s.body(c, (x, y+.07, z), (.115, .09, .115), .6, 1, None, 5, 10)
    s.pot(CLAY, (-1.26, 1.10), .18, .32)
    s.tuft((-1.26, .29, 1.10), .36, 8, seed=.3)
    s.flowers((-1.26, .32, 1.10), .48, 8, PINK, .8)
    s.hanging(-1.15, 2.14, 1.12, 1.05)
    for x in (-.52, .32):
        s.rod(SAND, .012, [(x, 2.20, 1.30), (x, 2.06, 1.34)], 5)
    s.board(-.10, 1.90, 1.10, .38, 1.34, CREAM, CLAY, False)
    s.note(-.42, 1.16, 1.0)
    for side in (-1, 1):
        s.porthole((side*1.33, 1.35, -.20), .24, (side, 0, 0), CREAM)
    return s


STATION_FRONTS = {"cute_street_front_"+f.__name__: f for f in (noodles, radios, flowers, tea, lamps, bread, hats)}
