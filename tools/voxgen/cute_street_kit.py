"""The street kit: cable pole, vending machine, sign board and bench. Metres, Y up, front +Z.

The same few things stand along every road, so the districts read as one town. Parts
called `emit_*` glow once the lamps are lit. The sign board's `art_*` parts are its
pictures: the game keeps the one a sign asks for and drops the rest.
"""
from math import cos, pi, sin, tau

import numpy as np

from cute_fill_props import Prop
from cute_mesh_glb import rotation_to, sphere, superquadric, tube
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, HONEY_LIGHT, INK, ORANGE, ROCK,
                         ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, TEAL_DARK_LIGHT)

FACE_Z = .078  # where the sign board's paint sits


class Kit(Prop):
    def __init__(self, name):
        super().__init__(name)
        self.name = "cute_street_" + name

    def on(self, part, color, center, radii, profile=.36, section=.42, rot=None, lat=5, lon=12):
        self.add(part, color, superquadric(center, radii, profile, section, rot, lat, lon))

    def turned(self, color, profile, center=(0, 0), sides=14):
        """Turn a (radius, height) outline around an upright axis, soft at its corners."""
        rows = np.array(profile, dtype=float)
        slope = np.gradient(rows, axis=0)
        a = np.linspace(0, tau, sides+1)
        pos, nor = [], []
        for (r, y), (dr, dy) in zip(rows, slope):
            n = np.stack((dy*np.cos(a), np.full_like(a, -dr), dy*np.sin(a)), 1)
            nor.append(n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))
            pos.append(np.stack((center[0]+r*np.cos(a), np.full_like(a, y), center[1]+r*np.sin(a)), 1))
        w = sides+1
        q = np.arange(w*len(rows)).reshape(-1, w)[:-1, :-1].ravel()
        self.add("prop", color, (np.concatenate(pos), np.concatenate(nor),
                                 np.vstack((np.stack((q, q+1, q+w+1), 1), np.stack((q, q+w+1, q+w), 1)))))

    def lashing(self, center, radius, turns=3, pitch=.05, color=SAND):
        """Rope wound round an upright post."""
        x, y, z = center
        for k in range(turns):
            ring = [(x+radius*cos(a), z+radius*sin(a), y+k*pitch) for a in np.linspace(0, tau, 13)]
            p, n, i = tube(ring, pitch*.56, 6)[0]
            self.add("prop", color, (p[:, [0, 2, 1]], n[:, [0, 2, 1]], i))

    def paint(self, part, color, outline, z=FACE_Z, thick=.014):
        """A flat painted shape on the board: a convex or star-shaped outline round its middle."""
        pts = np.array(outline, dtype=float)
        mid = pts.mean(0)
        front = np.c_[np.vstack((mid, pts)), np.full(len(pts)+1, z+thick)]
        k = np.arange(len(pts))
        self.add(part, color, (front, np.tile((0., 0., 1.), (len(front), 1)),
                               np.stack((np.zeros_like(k), k+1, (k+1) % len(pts)+1), 1)))

    def stroke(self, part, color, points, width, z=FACE_Z, thick=.016):
        """A painted line with round ends."""
        p = np.array(points, dtype=float)
        t = np.gradient(p, axis=0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        side = np.c_[-t[:, 1], t[:, 0]]*width/2
        a0, a1 = np.arctan2(side[0, 1], side[0, 0]), np.arctan2(-side[-1, 1], -side[-1, 0])
        back = [p[0]+width/2*np.array((cos(a0+b), sin(a0+b))) for b in np.linspace(0, pi, 6)]
        front = [p[-1]+width/2*np.array((cos(a1+b), sin(a1+b))) for b in np.linspace(0, pi, 6)]
        rows = np.r_[p+side, p-side]
        n = len(p)
        k = np.arange(n-1)
        flat = np.c_[rows, np.full(2*n, z+thick)]
        self.add(part, color, (flat, np.tile((0., 0., 1.), (2*n, 1)),
                               np.vstack((np.stack((k, k+1, k+n+1), 1), np.stack((k, k+n+1, k+n), 1)))))
        for cap in (back, front):
            self.paint(part, color, cap, z, thick)


def oval(x, y, rx, ry, turn=0., n=18):
    c, s = cos(turn), sin(turn)
    return [(x+rx*cos(a)*c-ry*sin(a)*s, y+rx*cos(a)*s+ry*sin(a)*c) for a in np.linspace(0, tau, n, False)]


def leaf(x, y, long, wide, turn, n=7):
    c, s = cos(turn), sin(turn)
    top = [(long*t, wide*sin(pi*t)**.8) for t in np.linspace(0, 1, n)]
    low = [(long*t, -wide*sin(pi*t)**.8) for t in np.linspace(1, 0, n)[1:-1]]
    return [(x+a*c-b*s, y+a*s+b*c) for a, b in top+low]


def pole():
    """A homemade cable pole. The cables leave from the three cream caps on the crossbar."""
    s = Kit("pole")
    s.turned(ROCK, [(0, .0), (.27, .0), (.30, .05), (.29, .17), (.24, .24), (.16, .27), (.0, .28)])
    s.turned(CLAY, [(.155, .22), (.175, .27), (.17, .36), (.14, .40), (.10, .41)])
    s.turned(SOIL_DARK, [(.118, .3), (.112, 1.2), (.104, 2.2), (.096, 3.5), (.085, 3.57), (.04, 3.61), (0, 3.62)], sides=12)
    # Carved rings where the bark was left on.
    for y in (.98, 2.02):
        s.turned(CLAY, [(.10, y-.05), (.124, y-.03), (.126, y+.03), (.10, y+.05)], sides=12)
    # The crossbar runs across the road line and is tied on with rope.
    s.body(SOIL_DARK, (0, 3.24, .10), (.74, .065, .062), lat=6, lon=14)
    for side in (-1, 1):
        s.body(CLAY, (side*.72, 3.24, .10), (.045, .082, .079))
        s.rod(SOIL_DARK, .034, [(0, 2.84, .09), (side*.46, 3.20, .10)], 7)
    s.lashing((0, 3.15, .035), .158, 4, .052)
    s.lashing((0, 2.76, .0), .116, 3, .045)
    for x in (-.60, 0, .60):
        y = 3.30 if x else 3.60
        z = .10 if x else 0
        s.turned(SAGE, [(.05, y-.02), (.058, y), (.058, y+.03), (.036, y+.045)], (x, z), 10)
        s.turned(CREAM, [(.036, y+.03), (.072, y+.05), (.075, y+.085), (.05, y+.10), (.066, y+.115), (.062, y+.15), (.035, y+.18), (0, y+.187)], (x, z), 10)
    # A little junction box with a lit eye, and the pipe that feeds it.
    s.body(SAGE, (0, 1.58, .165), (.135, .185, .085), .3, .34, lat=6, lon=14)
    s.body(SAGE_DARK, (0, 1.775, .17), (.155, .03, .105))
    s.disc(CREAM, (0, 1.62, .25), .072, .018, (0, 0, 1), 12)
    s.add("emit_eye", HONEY, superquadric((0, 1.62, .262), (.05, .016, .05), .6, 1, rotation_to((0, 0, 1)), 4, 12))
    for x, y in ((-.085, 1.45), (.085, 1.45)):
        s.bead(HONEY, (x, y, .245), .016)
    s.rod(ROCK_SHADOW, .026, [(.05, 1.42, .17), (.06, 1.2, .15), (.05, .9, .135), (.05, .36, .15)], 7)
    return s


def vendor():
    """A rounded vending machine with jam jars behind a warm window."""
    s = Kit("vendor")
    for x in (-.33, .33):
        for z in (-.2, .2):
            s.turned(ROCK_SHADOW, [(.07, 0), (.075, .02), (.065, .09), (.04, .11)], (x, z), 8)
    s.body(SAGE, (0, .885, -.045), (.50, .805, .335), .17, .28, lat=10, lon=24)
    s.body(SAGE_DARK, (0, .17, -.02), (.485, .085, .345), .25, .28, lat=5, lon=24)
    s.body(SAGE_DARK, (0, 1.685, -.045), (.43, .035, .27), .4, .3, lat=5, lon=20)
    # Vents on the right side and a riveted patch on the left.
    for k in range(4):
        s.body(SAGE_DARK, (.495, .62+.085*k, -.08), (.02, .022, .17))
    s.body(CREAM, (-.495, 1.0, -.08), (.018, .2, .15), .2, .3)
    for y in (.85, 1.15):
        for z in (-.19, .03):
            s.bead(HONEY, (-.512, y, z), .014)
    # The cream front, framed round the window.
    s.body(CREAM, (0, .965, .27), (.435, .705, .062), .14, .16, lat=8, lon=22)
    s.add("emit_window", HONEY_LIGHT, superquadric((-.07, 1.11, .322), (.255, .395, .022), .14, .16, None, 5, 14))
    for a, b in (((-.315, .73), (-.315, 1.49)), ((-.315, 1.49), (.175, 1.49)), ((.175, 1.49), (.175, .73)), ((.175, .73), (-.315, .73))):
        s.rod(CLAY, .024, [(*a, .366), (*b, .366)], 7, True)
    fills = (ORANGE, HONEY, BERRY, SAGE_DARK, CLAY, HONEY, ORANGE, BERRY, SAGE_DARK)
    for row in range(3):
        y = .775+.235*row
        s.body(SOIL_DARK, (-.07, y-.022, .352), (.245, .014, .045))
        for k in range(3):
            x = -.225+.155*k
            s.turned(fills[row*3+k], [(0, y-.008), (.052, y-.006), (.058, y+.02), (.058, y+.098), (.042, y+.118)], (x, .352), 10)
            s.turned(CREAM, [(.046, y+.108), (.05, y+.118), (.05, y+.142), (.04, y+.15), (0, y+.151)], (x, .352), 10)
            s.body(CREAM, (x, y+.055, .404), (.032, .026, .008))
    # Buttons, the coin slot and the lit lamp that says it is on.
    for r in range(3):
        for c in range(2):
            s.disc(TEAL_DARK_LIGHT if (r, c) != (0, 0) else ORANGE, (.275+.06*c, 1.22-.072*r, .348), .022, .012, (0, 0, 1), 8)
    s.body(INK, (.305, .965, .346), (.036, .011, .008))
    s.disc(HONEY, (.305, .865, .352), .034, .016, (0, 0, 1), 10)
    s.add("emit_lamp", HONEY, superquadric((.305, 1.355, .35), (.045, .022, .02), .6, .6, None, 4, 10))
    # The flap where the jar drops.
    s.body(SAGE_DARK, (-.07, .49, .345), (.235, .115, .024), .25, .3, lat=5, lon=14)
    s.body(INK, (-.07, .475, .362), (.19, .072, .014), .25, .3, lat=5, lon=14)
    s.body(SAGE, (-.07, .535, .376), (.185, .034, .012), .3, .3, rotation_to((0, 1, -.35)))
    # A small striped hood, so it belongs with the market stalls.
    for k in range(7):
        x0, x1 = -.45+.9*k/7, -.45+.9*(k+1)/7
        rows = []
        for t in np.linspace(0, 1, 6):
            row = []
            for x in np.linspace(x0, x1, 5):
                f = sin(pi*(x-x0)/(x1-x0))
                row.append((x, 1.70-.125*t**1.6-.028*t**6*f, .27+.27*t))
            rows.append(row)
        s.patch((CREAM, CLAY)[k % 2], rows, lined=True)
    s.rod(SOIL_DARK, .018, [(-.46, 1.705, .27), (.46, 1.705, .27)], 6, True)
    return s


def sign():
    """A painted sign board on two tied posts. Every sign shares it; `art_*` is the picture."""
    s = Kit("sign")
    for x in (-.62, .62):
        s.turned(ROCK, [(0, 0), (.125, 0), (.14, .03), (.12, .10), (.07, .13)], (x, 0), 10)
        s.turned(SOIL_DARK, [(.062, .06), (.058, 1.2), (.055, 1.86), (.045, 1.91), (0, 1.93)], (x, 0), 10)
        s.lashing((x, 1.62, .012), .066, 3, .036)
    s.rod(SOIL_DARK, .034, [(-.62, .84, 0), (.62, .84, 0)], 7)
    # One amber board, so the painted words are not cut by gaps.
    s.on("prop", HONEY, (0, 1.285, .045), (.80, .375, .036), .24, .12, None, 8, 24)
    s.on("prop", CLAY, (0, 1.285, .0), (.845, .42, .03), .2, .1, None, 5, 16)
    for x in (-.71, .71):
        for y in (.99, 1.56):
            s.disc(ROCK_SHADOW, (x, y, .082), .03, .014, (0, 0, 1), 9)
    # Pictures sit left of the words, or alone in the middle.
    y = 1.28
    for name in ("carrot", "cup", "cog", "flask", "flower", "shuttle"):
        s.paint("art_"+name, CREAM, oval(0, y, .265, .265, n=28), thick=.006)
    a = "art_carrot"
    root = [(.13, .10), (.155, .05), (.14, -.005), (.06, -.07), (-.06, -.15), (-.17, -.205),
            (-.185, -.185), (-.13, -.09), (-.06, .02), (.0, .095), (.05, .13), (.10, .13)]
    s.paint(a, ORANGE, [(u, y+v) for u, v in root])
    for turn in (.35, .85, 1.35):
        s.paint(a, SAGE_DARK, leaf(.11, y+.085, .20, .048, turn), thick=.012)
    for u, v in ((.02, .03), (-.045, -.05), (.07, -.02)):
        s.stroke(a, CLAY, [(u-.028, y+v+.022), (u+.012, y+v-.012)], .013, thick=.02)
    a = "art_cup"
    s.stroke(a, TEAL_DARK_LIGHT, [(.10+.075*cos(t), y-.06+.062*sin(t)) for t in np.linspace(-pi/2, pi/2, 9)], .03)
    s.paint(a, TEAL_DARK_LIGHT, [(-.15, y+.04), (-.145, y-.07), (-.11, y-.145), (-.05, y-.165), (.05, y-.165), (.10, y-.145), (.125, y-.07), (.13, y+.04)])
    s.paint(a, SOIL_DARK, oval(-.01, y+.035, .125, .022), thick=.02)
    for x in (-.07, .05):
        s.stroke(a, CLAY, [(x+.022*sin(t*2.4), y+.085+.045*t) for t in np.linspace(0, 2.6, 9)], .022)
    a = "art_cog"
    s.paint(a, TEAL_DARK_LIGHT, [((.19 if k % 4 in (1, 2) else .142)*cos(tau*(k+.5)/32), y+(.19 if k % 4 in (1, 2) else .142)*sin(tau*(k+.5)/32)) for k in range(32)])
    s.paint(a, CREAM, oval(0, y, .06, .06), thick=.02)
    a = "art_flask"
    s.paint(a, TEAL_DARK_LIGHT, [(-.042, y+.18), (-.042, y+.045), (-.15, y-.12), (-.14, y-.165), (-.11, y-.18), (.11, y-.18), (.14, y-.165), (.15, y-.12), (.042, y+.045), (.042, y+.18)])
    s.paint(a, SAGE_LIGHT, [(-.088, y-.065), (-.118, y-.115), (-.112, y-.143), (-.09, y-.152), (.09, y-.152), (.112, y-.143), (.118, y-.115), (.088, y-.065)], thick=.02)
    s.stroke(a, CLAY, [(-.06, y+.18), (.06, y+.18)], .034, thick=.02)
    for u, v, r in ((-.03, -.10, .018), (.035, -.12, .014), (.01, -.02, .012)):
        s.paint(a, CREAM, oval(u, y+v, r, r, n=10), thick=.024)
    a = "art_flower"
    s.stroke(a, SAGE_DARK, [(0, y-.19), (.008, y-.1), (0, y+.02)], .028)
    s.paint(a, SAGE_DARK, leaf(.0, y-.15, .14, .038, .6), thick=.012)
    s.paint(a, SAGE_DARK, leaf(.0, y-.13, .14, .038, pi-.6), thick=.012)
    for k in range(6):
        q = tau*k/6
        s.paint(a, ORANGE, oval(.078*cos(q), y+.06+.078*sin(q), .056, .042, q, 12))
    s.paint(a, HONEY, oval(0, y+.06, .046, .046, n=12), thick=.022)
    a = "art_shuttle"
    s.paint(a, CLAY, [(-.075, y-.08), (-.16, y-.17), (-.15, y-.05), (-.07, y+.04)])
    s.paint(a, CLAY, [(.075, y-.08), (.16, y-.17), (.15, y-.05), (.07, y+.04)])
    s.paint(a, TEAL_DARK_LIGHT, [(0, y+.20), (-.055, y+.13), (-.085, y+.03), (-.08, y-.12), (.08, y-.12), (.085, y+.03), (.055, y+.13)])
    s.paint(a, HONEY, oval(0, y+.045, .036, .036, n=12), thick=.022)
    s.paint(a, ORANGE, [(-.045, y-.13), (0, y-.215), (.045, y-.13)])
    # A brass lamp on a bent arm leans over the top and washes the board.
    s.rod(SOIL_DARK, .02, [(0, 1.62, -.02), (0, 1.86, -.02), (0, 1.95, .06), (0, 1.95, .17)], 7, True)
    s.turned(DEEP_TEAL, [(.02, 1.965), (.05, 1.955), (.10, 1.90), (.115, 1.875), (.10, 1.872)], (0, .19), 12)
    s.add("emit_lamp", HONEY, sphere((0, 1.868, .19), .058, 6, 10))
    return s


def bench():
    """A slatted bench with round cream slats and bent pipe arms."""
    s = Kit("bench")
    for k in range(3):
        s.body((CREAM, CREAM, CREAM)[k], (0, .435, -.14+.155*k), (.80, .035, .070), .4, .22, lat=6, lon=18)
    lean = rotation_to((0, 1, -.22))
    for k in range(2):
        s.body(CREAM, (0, .655+.17*k, -.285-.038*k), (.80, .072, .032), .3, .22, lean, 6, 18)
    for x in (-.60, .60):
        # One bent pipe makes both legs, the arm and the back post.
        s.rod(DEEP_TEAL, .032, [(x, .035, .20), (x, .25, .215), (x, .56, .205), (x, .635, .15), (x, .65, .02), (x, .64, -.20)], 8, True)
        s.rod(DEEP_TEAL, .032, [(x, .035, -.29), (x, .30, -.265), (x, .60, -.305), (x, .90, -.375)], 8, True)
        s.rod(DEEP_TEAL, .026, [(x, .385, .20), (x, .385, -.27)], 7)
        s.body(CLAY, (x, .68, -.0), (.052, .026, .16), .5, .5)
        for z in (.20, -.29):
            s.turned(ROCK_SHADOW, [(0, 0), (.055, 0), (.06, .02), (.045, .045), (0, .05)], (x, z), 9)
        for k in range(3):
            s.bead(HONEY, (x, .471, -.14+.155*k), .015)
        for k in range(2):
            s.bead(HONEY, (x, .655+.17*k, -.245-.038*k), .015)
    # Someone left a cushion.
    s.body(ORANGE, (.30, .525, -.06), (.17, .062, .155), .7, .45, lat=6, lon=16)
    s.body(HONEY, (.30, .583, -.06), (.022, .01, .022), .8, 1)
    return s


KIT = {"cute_street_pole": pole, "cute_street_vendor": vendor, "cute_street_sign": sign, "cute_street_bench": bench}
