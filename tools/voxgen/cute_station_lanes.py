"""Station Lanes: the small things that stand around Station Square. Metres, Y up, front +Z.

They join the street kit, so they share its one material: parts called `emit_*` glow once the
lamps are lit. `arrow`, `blade` and `lantern` never stand alone: the game hangs them on a
signpost or on the cables.
"""
from math import cos, pi, sin, tau

import numpy as np

from cute_mesh_glb import rotation_to, superquadric, tube
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, HONEY_LIGHT, ORANGE, PINK, ROCK,
                         ROCK_LIGHT, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, SOIL_TOP,
                         TEAL_DARK_LIGHT)
from cute_street_kit import Kit


class Lane(Kit):
    def rod(self, color, radius, points, sides=8, caps=False):
        # `tube` needs a reference axis no stretch runs along: turn the path so Y is the one it uses least.
        pts = np.asarray(points, dtype=float)
        way = np.gradient(pts, axis=0)
        way = np.abs(way/np.linalg.norm(way, axis=1, keepdims=True)).max(axis=0)
        k = int(np.argmin(way))
        there, back = [(k-1) % 3, k, (k+1) % 3], [(1-k) % 3, (2-k) % 3, (3-k) % 3]
        shapes = [(p[:, back], n[:, back], i) for p, n, i in tube(pts[:, there], radius, sides)]
        self.add("prop", color, shapes if caps else shapes[:1])

    def lashing(self, center, radius, turns=3, pitch=.05, color=SAND):
        """Rope wound round an upright post."""
        x, y, z = center
        for k in range(turns):
            self.rod(color, pitch*.56, [(x+radius*cos(a), y+k*pitch, z+radius*sin(a)) for a in np.linspace(0, tau, 13)], 6)

    def gear(self, color, center, radius, hole, teeth, half=.05, turn=0.):
        """A cog standing upright, facing +Z, with soft front edges."""
        n = teeth*8
        a = np.linspace(0, tau, n+1)+turn
        out = np.array([1. if k % 8 in (1, 2, 3, 4) else .80 for k in range(n)]+[.80])*radius
        ring = np.stack((np.cos(a), np.sin(a), np.zeros_like(a)), 1)
        up = np.tile((0., 0., 1.), (n+1, 1))
        rows = [(hole, -half, -ring), (hole, half, -ring), (hole, half, up), (out-.03, half, up),
                (out, half*.45, ring+up*.5), (out, -half, ring), (out, -half, -up), (hole, -half, -up)]
        pos = np.concatenate([ring*np.reshape(r, (-1, 1)) for r, _, _ in rows])
        pos[:, 2] += np.repeat([z for _, z, _ in rows], n+1)
        nor = np.concatenate([m/np.linalg.norm(m, axis=1, keepdims=True) for _, _, m in rows])
        w = n+1
        q = (np.arange(len(rows)-1)[:, None]*w+np.arange(n)).ravel()
        self.add("prop", color, (pos+np.array(center), nor, np.vstack((np.stack((q, q+1, q+w+1), 1), np.stack((q, q+w+1, q+w), 1)))))

    def leaf(self, color, root, way, long, wide, lat=5, lon=8):
        """A plump leaf growing from `root` towards `way`."""
        d = np.array(way, dtype=float)
        d /= np.linalg.norm(d)
        flat = np.cross(d, (0, 1, 0))
        flat = flat/np.linalg.norm(flat) if np.linalg.norm(flat) > .05 else np.array((1., 0, 0))
        rot = np.stack((flat, d, np.cross(flat, d)), 1)
        self.body(color, tuple(np.array(root)+d*long*.5), (wide, long*.5, wide*.34), .8, .9, rot, lat, lon)

    def tuft(self, center, size, count=9, colors=(SAGE_DARK, SAGE, SAGE_LIGHT), seed=0.):
        """A leafy clump, low leaves outside and upright ones in the middle."""
        x, y, z = center
        for k in range(count):
            a = tau*k*.382+seed
            lean = .25+.85*(1-k/count)
            self.leaf(colors[k % len(colors)], (x+.18*size*cos(a), y, z+.18*size*sin(a)),
                      (cos(a)*lean, 1, sin(a)*lean), size*(.82+.18*sin(k*2.3)), size*.20)

    def flowers(self, center, size, count, color, seed=0.):
        x, y, z = center
        for k in range(count):
            a = tau*k*.382+seed
            r = size*.52*(k/count)**.5
            tip = (x+r*cos(a), y+size*(.85-.35*(k/count)), z+r*sin(a))
            self.rod(SAGE_DARK, .012, [(x+r*.3*cos(a), y, z+r*.3*sin(a)), tip], 5)
            self.body(color, tip, (.062, .034, .062), .8, 1, None, 4, 8)
            self.bead(HONEY if color != HONEY else ORANGE, (tip[0], tip[1]+.03, tip[2]), .022)

    def barrel(self, center, radius, tall):
        self.turned(SOIL_DARK, [(0, 0), (radius*.82, 0), (radius*.88, .03), (radius, tall*.5), (radius*.9, tall-.02), (radius*.84, tall), (radius*.74, tall-.01), (radius*.72, tall-.06), (0, tall-.05)], center, 14)
        for t in (.2, .78):
            r = radius*(.90+.10*sin(pi*t))+.008
            self.turned(ROCK_SHADOW, [(r-.02, tall*t-.03), (r, tall*t-.024), (r, tall*t+.024), (r-.02, tall*t+.03)], center, 14)

    def pot(self, color, center, radius, tall):
        self.turned(color, [(0, 0), (radius*.66, 0), (radius*.72, .02), (radius*.93, tall*.72), (radius*.95, tall*.76), (radius*1.05, tall*.78), (radius*1.05, tall*.97), (radius*.98, tall), (radius*.86, tall-.01), (radius*.84, tall-.05), (0, tall-.04)], center, 14)

    def rocks(self, spots, color=ROCK):
        for k, (x, z, r) in enumerate(spots):
            self.body((color, ROCK_LIGHT, ROCK_SHADOW)[k % 3], (x, r*.42, z), (r, r*.62, r*.84), .7, .75, rotation_to((.18*cos(k*2.1), 1, .18*sin(k*1.7))), 6, 11)

    def lantern_at(self, center, size=1.):
        """A brass hand lantern: `center` is the middle of its glass."""
        x, y, z = center
        k = size
        self.turned(SOIL_DARK, [(0, y-.17*k), (.10*k, y-.17*k), (.115*k, y-.15*k), (.10*k, y-.11*k), (.08*k, y-.10*k)], (x, z), 10)
        self.add("emit_lamp", HONEY, superquadric((x, y, z), (.088*k, .115*k, .088*k), .6, 1, None, 6, 10))
        for a in np.linspace(0, tau, 4, False)+.78:
            self.rod(SOIL_DARK, .011*k, [(x+.095*k*cos(a), y-.12*k, z+.095*k*sin(a)), (x+.095*k*cos(a), y+.12*k, z+.095*k*sin(a))], 5)
        self.turned(SOIL_DARK, [(.12*k, y+.105*k), (.135*k, y+.12*k), (.10*k, y+.165*k), (.045*k, y+.20*k), (.035*k, y+.235*k), (0, y+.24*k)], (x, z), 10)

    def cloth(self, color, a, b, drop, deep, sway=0., n=9, rows=5):
        """A cloth draped from a to b, sagging by `drop` and `deep` long in the middle."""
        a, b = np.array(a, dtype=float), np.array(b, dtype=float)
        grid = []
        for v in np.linspace(0, 1, rows):
            row = []
            for u in np.linspace(0, 1, n):
                p = a+(b-a)*u
                fold = .035*sin(u*pi*5)*v
                row.append((p[0], p[1]-drop*4*u*(1-u)*(.55+.45*v)-deep*v*(.55+.45*sin(pi*u)), p[2]+fold+sway*v))
            grid.append(row)
        self.patch(color, grid, lined=True)


def shrine():
    """Three cogs the first workshop wore out, kept under a beam on a stone step."""
    s = Lane("shrine")
    # Two worn stone steps with a lighter top.
    s.body(ROCK, (0, .07, .02), (1.0, .11, .68), .22, .2, lat=6, lon=24)
    s.body(ROCK_LIGHT, (0, .175, -.02), (.92, .03, .60), .4, .2, lat=5, lon=24)
    s.body(ROCK, (0, .235, -.12), (.76, .09, .44), .22, .2, lat=6, lon=24)
    s.body(ROCK_LIGHT, (0, .32, -.13), (.70, .025, .39), .4, .2, lat=5, lon=24)
    # Posts and beam, tied with rope, with bent ends.
    for x in (-.74, .74):
        s.turned(ROCK_SHADOW, [(0, .16), (.13, .16), (.14, .19), (.12, .27), (.09, .30)], (x, -.16), 10)
        s.turned(SOIL_DARK, [(.082, .24), (.078, 1.3), (.07, 2.02), (.05, 2.07), (0, 2.08)], (x, -.16), 10)
        s.lashing((x, 1.80, -.15), .088, 4, .042)
        s.rod(SOIL_DARK, .035, [(x, 1.42, -.16), (x*.62, 1.86, -.16)], 7)
    s.rod(SOIL_DARK, .075, [(-1.02, 2.07, -.16), (-.6, 1.965, -.16), (0, 1.93, -.16), (.6, 1.965, -.16), (1.02, 2.07, -.16)], 10, True)
    s.rod(CLAY, .042, [(-.92, 2.19, -.16), (-.5, 2.10, -.16), (0, 2.07, -.16), (.5, 2.10, -.16), (.92, 2.19, -.16)], 8, True)
    for x in (-.35, .35):
        s.turned(CLAY, [(.05, 1.98), (.05, 2.07)], (x, -.16), 8)
    # The cogs.
    s.gear(CLAY, (0, 1.12, -.22), .60, .40, 14, .055)
    s.gear(HONEY, (0, 1.12, -.20), .335, .10, 10, .06, .2)
    for a in np.linspace(0, tau, 5, False)+.3:
        s.rod(SOIL_TOP, .035, [(.30*cos(a), 1.12+.30*sin(a), -.23), (.44*cos(a), 1.12+.44*sin(a), -.23)], 7)
    s.add("emit_eye", HONEY_LIGHT, superquadric((0, 1.12, -.145), (.085, .03, .085), .6, 1, rotation_to((0, 0, 1)), 5, 14))
    s.gear(SOIL_TOP, (-.56, .61, -.13), .225, .075, 9, .045, .1)
    s.gear(HONEY, (.56, .58, -.13), .19, .06, 8, .045, .25)
    # Cream cloth looped along the beam, and a knot in the middle.
    s.cloth(CREAM, (-.98, 2.0, -.06), (-.02, 1.92, -.06), .17, .20, .03)
    s.cloth(CREAM, (.02, 1.92, -.06), (.98, 2.0, -.06), .17, .20, .03)
    for x in (-.97, .97):
        s.cloth(CREAM, (x-.09, 2.02, -.05), (x+.09, 2.02, -.05), .01, .46, .05, 5)
    s.body(CLAY, (0, 1.93, -.05), (.085, .07, .05), .8, .8)
    for x in (-.07, .07):
        s.leaf(CLAY, (0, 1.92, -.03), (x*5, -1, .1), .27, .05)
    # A little stand with a brass bell on it, and what people leave there.
    s.body(ROCK, (0, .40, .05), (.20, .07, .15), .3, .3, lat=5, lon=14)
    s.body(ROCK_LIGHT, (0, .49, .05), (.155, .04, .12), .3, .3, lat=5, lon=14)
    s.turned(HONEY, [(.085, .53), (.088, .55), (.062, .60), (.055, .65), (.03, .685), (.015, .70), (.018, .72), (0, .73)], (0, .05), 12)
    s.body(CREAM, (-.33, .375, .10), (.07, .035, .07), .5, 1)
    s.body(ORANGE, (-.33, .415, .10), (.045, .03, .045), .8, 1)
    s.turned(TEAL_DARK_LIGHT, [(0, .34), (.045, .34), (.055, .36), (.055, .43), (.045, .435), (0, .42)], (.33, .10), 10)
    for x in (-.58, .58):
        s.body(ROCK, (x, .24, .40), (.13, .07, .13), .3, .4, lat=5, lon=12)
        s.lantern_at((x, .49, .40), 1.05)
    # Rocks and leaves soften both sides.
    s.rocks([(-1.0, .30, .20), (-.98, -.16, .26), (-.84, .58, .13), (1.02, .22, .24), (.96, -.24, .21), (.86, .58, .15), (1.08, .48, .1)])
    s.tuft((-1.06, .05, .06), .40, 9)
    s.tuft((1.10, .05, -.02), .46, 9, seed=1.)
    s.tuft((1.02, .03, .66), .25, 7, seed=2.)
    s.flowers((-1.08, .12, .52), .36, 7, PINK)
    for colors in s.parts.values():  # Sized to the corner it stands on.
        for shapes in colors.values():
            shapes[:] = [(p*.9, n, i) for p, n, i in shapes]
    return s


def lamp():
    """A knee-high stone post with a lantern on top."""
    s = Lane("lamp")
    s.turned(ROCK_SHADOW, [(0, 0), (.20, 0), (.225, .03), (.20, .10), (.15, .13)], sides=12)
    s.turned(ROCK, [(.135, .11), (.13, .3), (.118, .60), (.15, .63), (.16, .67), (.15, .71), (.08, .73), (0, .735)], sides=12)
    s.turned(CLAY, [(.128, .36), (.145, .38), (.145, .42), (.125, .44)], sides=12)
    s.lantern_at((0, .955, 0), 1.35)
    s.tuft((.20, .0, .10), .20, 6)
    return s


def planter():
    """A plank box on feet, full of leaves."""
    s = Lane("planter")
    for x in (-.46, .46):
        for z in (-.14, .14):
            s.body(ROCK_SHADOW, (x, .045, z), (.055, .05, .055))
    for k in range(3):
        s.body((CREAM, SAND, CREAM)[k], (0, .155+.125*k, 0), (.575, .058, .255), .3, .16, lat=5, lon=18)
    for x in (-.50, .50):
        s.body(CLAY, (x, .28, .0), (.045, .215, .285), .3, .3, lat=5, lon=12)
        for y in (.155, .405):
            s.bead(HONEY, (x, y, .285), .018)
    s.body(SOIL_DARK, (0, .44, 0), (.50, .045, .20), .5, .2)
    for k, x in enumerate((-.36, -.12, .13, .36)):
        s.tuft((x, .44, .03*(-1)**k), (.36, .44, .38, .42)[k], 8, seed=k*.9)
    for x, z in ((-.24, .16), (.02, .17), (.27, .16)):
        s.body(ORANGE, (x, .53, z), (.05, .048, .05), .9, 1)
    return s


def pots():
    """A flower barrel, a clay pot and two small tins that grow herbs."""
    s = Lane("pots")
    s.barrel((-.30, -.06), .255, .50)
    s.tuft((-.30, .46, -.06), .36, 8)
    s.flowers((-.30, .50, -.06), .46, 12, CREAM)
    s.pot(CLAY, (.24, -.10), .20, .36)
    s.tuft((.24, .33, -.10), .34, 7, seed=1.)
    s.flowers((.24, .36, -.10), .52, 11, HONEY, 1.)
    s.pot(TEAL_DARK_LIGHT, (.06, .22), .125, .22)
    s.tuft((.06, .20, .22), .25, 7, (SAGE_LIGHT, SAGE), 2.)
    s.turned(CREAM, [(0, 0), (.088, 0), (.095, .015), (.095, .19), (.085, .2), (.08, .17), (0, .17)], (.43, .20), 12)
    s.turned(ORANGE, [(.093, .06), (.1, .065), (.1, .135), (.093, .14)], (.43, .20), 12)
    s.tuft((.43, .17, .20), .22, 6, (SAGE_DARK, SAGE), .6)
    return s


def _crate(s, center, turn, fill, size=(.34, .15, .25)):
    """A slatted box of vegetables."""
    c, n = cos(turn), sin(turn)
    rot = np.array(((c, 0, n), (0, 1, 0), (-n, 0, c)))
    w, h, d = size

    def at(px, py, pz):
        return tuple(np.array(center)+rot@np.array((px, py, pz)))
    for k in range(2):
        v = .055+.13*k
        for side in (-1, 1):
            s.body((SAND, CREAM)[k], at(0, v, side*d), (w, .052, .022), .3, .25, rot, 5, 10)
            s.body((CREAM, SAND)[k], at(side*w, v, 0), (.022, .052, d), .3, .25, rot, 5, 10)
    for a in (-1, 1):
        for b in (-1, 1):
            s.body(CLAY, at(a*(w-.01), h*.85, b*(d-.01)), (.036, h*.9, .036), .3, .3, rot, 5, 8)
    s.body(SOIL_DARK, at(0, h*.9, 0), (w-.03, .06, d-.03), .5, .2, rot, 5, 12)
    for i in range(3):
        for j in range(2):
            p = at((i-1)*w*.58, h*1.35+.02*((i+j) % 2), (j-.5)*d*.92)
            if fill == "tomato":
                s.body(BERRY if (i+j) % 3 else ORANGE, p, (.096, .085, .096), .85, 1, None, 6, 10)
                s.leaf(SAGE_DARK, (p[0], p[1]+.075, p[2]), (.5, .5, .3), .07, .02, 4, 6)
            elif fill == "cabbage":
                s.body(SAGE_LIGHT, p, (.10, .095, .10), .8, 1, None, 6, 10)
                for k in range(4):
                    a = tau*k/4+i
                    s.leaf(SAGE, (p[0]+.05*cos(a), p[1]-.06, p[2]+.05*sin(a)), (cos(a), .85, sin(a)), .17, .075)
            else:
                s.body(ORANGE, p, (.05, .05, .115), .8, 1, None, 5, 9)
                for k in range(3):
                    s.leaf(SAGE_DARK, (p[0], p[1]+.02, p[2]-.08), (.35*(k-1), .9, -.5), .2, .03, 4, 6)


def crates():
    """Three boxes of vegetables, one of them on an upturned box, and two sacks."""
    s = Lane("crates")
    _crate(s, (-.30, .03, .18), .08, "cabbage")
    _crate(s, (.40, .03, .16), -.12, "carrot", (.32, .15, .25))
    for x in (-.5, -.1, .2, .6):
        s.body(ROCK_SHADOW, (x, .025, .17), (.05, .03, .26))
    s.body(SOIL_TOP, (.06, .24, -.25), (.50, .24, .20), .18, .2, lat=6, lon=18)
    for y in (.12, .36):
        s.body(SOIL_DARK, (.06, y, -.25), (.515, .022, .215), .3, .2, lat=5, lon=18)
    _crate(s, (-.10, .48, -.25), -.05, "tomato", (.30, .14, .19))
    s.turned(CREAM, [(0, .48), (.13, .48), (.16, .53), (.15, .66), (.09, .74), (.06, .76), (.10, .82), (.05, .83), (0, .80)], (.40, -.25), 12)
    s.turned(CLAY, [(.065, .745), (.08, .75), (.08, .77), (.065, .775)], (.40, -.25), 10)
    # A full sack leans at the side.
    s.body(SAND, (-.72, .22, -.10), (.16, .23, .16), .6, .8, rotation_to((.12, 1, -.08)), 7, 12)
    s.body(SAND, (-.69, .46, -.12), (.085, .06, .08), .8, 1)
    s.turned(CLAY, [(.07, .415), (.085, .42), (.085, .445), (.07, .45)], (-.695, -.115), 10)
    return s


def _wheel(s, center, radius, spokes=6):
    x, y, z = center
    a = np.linspace(0, tau*1.05, 22)
    s.rod(ROCK_SHADOW, .035, [(x+radius*cos(t), y+radius*sin(t), z) for t in a], 7)
    for t in np.linspace(0, tau, spokes, False):
        s.rod(CREAM, .010, [center, (x+radius*cos(t), y+radius*sin(t), z)], 5)
    s.disc(HONEY, center, .045, .05, (0, 0, 1), 10)


def bike():
    """A cargo bike built from pipe, with a box of greens over the front wheel."""
    s = Lane("bike")
    r = .29
    back, front = (-.56, r+.03, 0), (.60, r+.03, 0)
    _wheel(s, back, r)
    _wheel(s, front, r)
    t = TEAL_DARK_LIGHT
    crank, seat, head = (-.10, .30, 0), (-.22, .78, 0), (.38, .80, 0)
    for a, b in ((back, crank), (crank, seat), (back, (-.19, .66, 0)), (crank, (.40, .70, 0)), ((-.19, .68, 0), head)):
        s.rod(t, .030, [a, b], 8, True)
    s.rod(t, .030, [front, (.50, .58, 0), (.36, .88, 0), (.33, .97, 0)], 8, True)
    s.rod(ROCK_SHADOW, .022, [(.22, 1.02, -.25), (.30, .99, -.18), (.33, .97, 0), (.30, .99, .18), (.22, 1.02, .25)], 7, True)
    for z in (-.25, .25):
        s.rod(CLAY, .034, [(.24, 1.012, z*.9), (.15, 1.045, z*1.08)], 8, True)
    s.body(CLAY, (-.24, .84, 0), (.16, .05, .09), .6, .6, lat=6, lon=12)
    s.gear(HONEY, (-.10, .30, .05), .095, .03, 9, .016)
    for z, y in ((.10, .17), (-.10, .43)):
        s.rod(ROCK_SHADOW, .014, [(-.10, .30, 0), (-.10+(.3-y)*.3, y, z)], 6)
        s.body(SOIL_DARK, (-.10+(.3-y)*.3, y, z*1.4), (.05, .016, .05))
    # Mud guards, front box and its stays.
    for c, lo, hi in ((back, .5, 2.9), (front, .9, 2.6)):
        s.rod(t, .022, [(c[0]+(r+.065)*cos(a), c[1]+(r+.065)*sin(a), 0) for a in np.linspace(lo, hi, 8)], 7, True)
    for z in (-1, 1):
        s.rod(ROCK_SHADOW, .016, [(.60, .33, z*.05), (.66, .68, z*.14)], 6)
    s.body(CREAM, (.68, .80, 0), (.22, .125, .225), .2, .25, lat=6, lon=16)
    for y in (.72, .88):
        s.body(CLAY, (.68, y, 0), (.23, .018, .235), .4, .25, lat=5, lon=16)
    s.body(SOIL_DARK, (.68, .92, 0), (.19, .02, .19), .5, .25)
    for k, (x, z) in enumerate(((.58, -.08), (.76, -.07), (.66, .09))):
        s.tuft((x, .92, z), .24, 7, seed=k)
    s.body(ORANGE, (.79, .955, .10), (.06, .055, .06), .9, 1)
    s.body(BERRY, (.55, .95, .13), (.055, .05, .055), .9, 1)
    # A rear rack with a tied-on roll, a lamp and the prop stand.
    s.body(SOIL_DARK, (-.60, .70, 0), (.20, .018, .10), .4, .3)
    s.rod(ROCK_SHADOW, .014, [(-.56, .33, .05), (-.70, .69, .07)], 6)
    s.rod(ORANGE, .075, [(-.60, .785, -.16), (-.60, .785, .16)], 10, True)
    for z in (-.09, .09):
        s.disc(CREAM, (-.60, .785, z), .082, .014, (0, 0, 1), 12)
    s.add("emit_lamp", HONEY, superquadric((.45, .68, 0), (.05, .05, .05), .8, 1, None, 5, 9))
    s.rod(ROCK_SHADOW, .018, [(-.18, .30, .03), (-.22, .02, .20)], 6, True)
    return s


def cart():
    """A two-wheeled hand cart loaded with vegetables."""
    s = Lane("cart")
    s.body(SOIL_TOP, (.08, .44, 0), (.58, .05, .36), .3, .2, lat=5, lon=18)
    for z in (-.36, .36):
        s.body(SAGE, (.08, .57, z), (.60, .12, .032), .25, .2, lat=5, lon=14)
        s.body(CREAM, (.08, .69, z), (.62, .028, .045), .5, .3, lat=5, lon=14)
        s.body(CLAY, (.08, .57, z*1.1), (.11, .07, .012), .3, .3)
    for x in (-.50, .66):
        s.body(SAGE, (x, .57, 0), (.032, .12, .36), .25, .2, lat=5, lon=14)
        s.body(CREAM, (x, .69, 0), (.045, .028, .38), .5, .3, lat=5, lon=14)
    for z in (-.44, .44):
        _wheel(s, (.18, .26, z), .225, 5)
        s.disc(SAGE_DARK, (.18, .26, z), .13, .03, (0, 0, 1), 12)
    s.rod(ROCK_SHADOW, .028, [(.18, .26, -.44), (.18, .26, .44)], 7)
    for z in (-.22, .22):
        s.rod(SOIL_DARK, .030, [(-.48, .50, z), (-.72, .60, z), (-.95, .82, z)], 8, True)
    s.rod(CLAY, .036, [(-.95, .82, -.25), (-.95, .82, .25)], 8, True)
    s.rod(SOIL_DARK, .030, [(-.44, .44, 0), (-.50, .05, 0)], 8, True)
    for k, (x, z) in enumerate(((-.28, -.15), (-.26, .16))):
        s.body(SAGE_LIGHT, (x, .70, z), (.135, .12, .135), .8, 1, None, 6, 10)
        for j in range(5):
            a = tau*j/5+k
            s.leaf(SAGE, (x+.06*cos(a), .64, z+.06*sin(a)), (cos(a), .9, sin(a)), .22, .09)
    for k in range(5):
        x, z = .02+.12*(k % 3), -.20+.17*(k//2)
        s.body(ORANGE, (x, .70+.02*(k % 2), z), (.14, .048, .048), .8, 1, None, 5, 9)
        s.leaf(SAGE_DARK, (x-.12, .71, z), (-.9, .7, .2), .17, .035)
        s.leaf(SAGE_DARK, (x-.12, .71, z), (-.7, .9, -.3), .16, .035)
    for x, z in ((.44, -.2), (.56, -.06), (.42, .0), (.54, .13), (.40, .21), (.49, .03)):
        s.body(BERRY, (x, .72+(.06 if z == .03 else 0), z), (.082, .075, .082), .85, 1, None, 6, 10)
    return s


def tank():
    """A patched water drum with a lit round window, a stove pipe and a dish on a bent pole."""
    s = Lane("tank")
    for a in np.linspace(0, tau, 3, False)+.5:
        s.rod(ROCK_SHADOW, .055, [(.48*cos(a), .04, .40*sin(a)), (.36*cos(a), .40, .32*sin(a))], 8, True)
    s.turned(CREAM, [(0, .26), (.34, .27), (.48, .33), (.55, .46), (.56, .80), (.56, 1.12), (.53, 1.28), (.42, 1.42), (.26, 1.50), (.14, 1.52), (0, 1.52)], sides=20)
    for y in (.50, 1.16):
        s.turned(SAGE, [(.55, y-.065), (.585, y-.05), (.585, y+.05), (.55, y+.065)], sides=20)
        for a in np.linspace(0, tau, 10, False):
            s.bead(HONEY, (.588*cos(a), y, .588*sin(a)), .017)
    # The window and the gauge are on the front.
    s.disc(ROCK_SHADOW, (-.10, .83, .535), .225, .05, (0, 0, 1), 18)
    s.disc(CLAY, (-.10, .83, .565), .19, .04, (0, 0, 1), 18)
    s.add("emit_window", HONEY_LIGHT, superquadric((-.10, .83, .60), (.15, .02, .15), .6, 1, rotation_to((0, 0, 1)), 5, 16))
    for w in (.44, -.44, 0):
        s.leaf(SAGE_DARK, (-.10, .72, .605), (w, 1, 0), .2, .035)
    s.disc(SAGE_DARK, (.30, .98, .475), .095, .03, (.5, 0, .85), 12)
    s.disc(CREAM, (.312, .98, .497), .072, .022, (.5, 0, .85), 12)
    s.rod(BERRY, .010, [(.325, .97, .522), (.345, 1.02, .518)], 5, True)
    # A tap and its bucket.
    s.rod(ROCK_SHADOW, .028, [(.28, .46, .46), (.34, .46, .62), (.34, .40, .66)], 7, True)
    s.disc(ORANGE, (.34, .53, .60), .06, .014, (0, 1, 0), 10)
    s.turned(TEAL_DARK_LIGHT, [(0, 0), (.09, 0), (.10, .02), (.125, .20), (.13, .215), (.11, .2), (0, .17)], (.36, .68), 12)
    # A riveted patch, the pipe round the side and the stove pipe.
    s.body(SAGE, (-.545, .84, .12), (.035, .17, .17), .3, .3, lat=6, lon=12)
    s.rod(CLAY, .05, [(-.40, 1.30, -.22), (-.52, 1.46, -.30), (-.52, 1.62, -.30), (-.52, 1.95, -.30)], 9, True)
    s.turned(ROCK_SHADOW, [(.055, 1.92), (.075, 1.94), (.075, 1.98), (.05, 2.0)], (-.52, -.30), 10)
    s.turned(ROCK_SHADOW, [(.14, 2.04), (.15, 2.055), (.07, 2.13), (0, 2.15)], (-.52, -.30), 10)
    s.rod(ROCK_SHADOW, .012, [(-.52, 1.98, -.25), (-.52, 2.06, -.24)], 5)
    s.disc(SAGE_DARK, (0, 1.53, 0), .15, .035, lon=14)
    s.rod(ORANGE, .016, [(-.08, 1.56, 0), (-.06, 1.62, 0), (.06, 1.62, 0), (.08, 1.56, 0)], 6, True)
    # The dish, tied to its pole.
    s.rod(SOIL_DARK, .045, [(.50, .05, -.36), (.50, 1.9, -.36), (.47, 2.12, -.30)], 9, True)
    for y in (.62, 1.22):
        s.lashing((.50, y, -.36), .05, 4, .034)
        s.rod(ROCK_SHADOW, .018, [(.50, y+.03, -.36), (.38, y+.03, -.28)], 6)
    axis = np.array((-.28, .55, .79))
    axis /= np.linalg.norm(axis)
    rot = rotation_to(tuple(axis))
    hub = np.array((.45, 2.26, -.22))
    around = np.linspace(0, tau, 19)
    s.patch(CREAM, [[hub+rot@np.array((.44*v*cos(a), .17*v*v, .44*v*sin(a))) for a in around] for v in np.linspace(.02, 1, 6)], lined=True)
    s.rod(CLAY, .022, [tuple(hub+rot@np.array((.44*cos(a), .175, .44*sin(a)))) for a in around], 7)
    tip = hub+axis*.40
    for a in (0.5, 2.6, 4.7):
        s.rod(ROCK_SHADOW, .011, [tuple(hub+rot@np.array((.34*cos(a), .11, .34*sin(a)))), tuple(tip)], 5)
    s.bead(ORANGE, tuple(tip), .045)
    s.disc(DEEP_TEAL, tuple(hub-axis*.03), .08, .05, tuple(axis), 10)
    s.tuft((-.50, 0, .36), .28, 7)
    return s


def coldframe():
    """A little glasshouse bent from pipe, warm at the back, with seedlings in rows."""
    s = Lane("coldframe")
    w, d, h = .84, .52, .62
    s.body(CREAM, (0, .13, 0), (w+.05, .13, d+.05), .2, .15, lat=6, lon=24)
    s.body(CLAY, (0, .255, 0), (w+.07, .026, d+.07), .5, .15, lat=5, lon=24)
    s.body(SOIL_DARK, (0, .27, 0), (w-.03, .03, d-.03), .5, .15, lat=5, lon=20)

    def arch(x, v):
        return (x, .27+h*sin(v)**.9*(1-.25*(abs(x)/w)**4), d*cos(v))
    xs = (-w, -w/3, w/3, w)
    for x in xs:
        s.rod(ROCK, .032, [arch(x, v) for v in np.linspace(0, pi, 13)], 8)
    for v in (.62, pi/2, pi-.62):
        s.rod(ROCK, .024, [arch(x, v) for x in np.linspace(-w, w, 9)], 7, True)
        for x in xs:
            s.bead(CLAY, arch(x, v), .042)
    # Only the back half has panes, so the seedlings show from the front.
    panes = np.array([[arch(x*.985, v) for x in np.linspace(-w, w, 9)] for v in np.linspace(pi*.56, pi, 7)])
    a = np.arange(7*9).reshape(7, 9)[:-1, :-1].ravel()
    idx = np.vstack((np.stack((a, a+1, a+10), 1), np.stack((a, a+10, a+9), 1)))
    flat = panes.reshape(-1, 3)
    for side in (1, -1):
        s.add("emit_glass", HONEY_LIGHT, (flat-(0, 0, .006*side*-1), np.tile((0., .5*side, .86*side), (len(flat), 1)), idx))
    for i in range(6):
        for j in range(2):
            x, z = -.66+.265*i, (-.10, .24)[j]
            s.tuft((x, .28, z), (.25, .30)[(i+j) % 2], 6, seed=i+j)
            if (i+j) % 3 == 0:
                s.body(BERRY, (x+.05, .37, z+.10), (.042, .04, .042), .9, 1)
    s.tuft((-.92, 0, .50), .24, 6)
    return s


def signpost():
    """A tall tied post with a small roof and a lantern. The boards are hung on by the game."""
    s = Lane("signpost")
    s.turned(ROCK, [(0, 0), (.20, 0), (.23, .04), (.21, .13), (.14, .19)], sides=12)
    s.turned(CLAY, [(.115, .15), (.13, .19), (.125, .27), (.10, .30)], sides=12)
    s.turned(SOIL_DARK, [(.088, .2), (.084, 1.2), (.078, 2.4), (.07, 3.42), (.05, 3.47), (0, 3.48)], sides=12)
    for y in (1.05, 3.16):
        s.lashing((0, y, 0), .088, 4, .04)
    for side in (-1, 1):
        s.body(CLAY, (side*.21, 3.47, 0), (.255, .034, .20), .5, .25, rotation_to((side*.42, 1, 0)), 5, 14)
    s.rod(HONEY, .035, [(0, 3.57, -.20), (0, 3.57, .20)], 8, True)
    s.rod(SOIL_DARK, .022, [(0, 3.28, 0), (.18, 3.30, .10), (.30, 3.27, .17), (.32, 3.16, .18)], 7, True)
    s.lantern_at((.32, 2.93, .18), 1.0)
    s.pot(CLAY, (-.22, .16), .12, .2)
    s.tuft((-.22, .18, .16), .24, 7)
    return s


def arrow():
    """A painted board that points to its right. Both faces are the same."""
    s = Lane("arrow")
    w, h = .70, .215
    s.body(CREAM, (-.06, 0, 0), (w, h, .032), .22, .1, lat=6, lon=18)
    top = np.array(((w-.16, h*.96), (w+.16, .0), (w-.16, -h*.96)))
    for n in (1., -1.):
        s.add("prop", CREAM, (np.c_[top, np.full(3, n*.031)], np.tile((0., 0., n), (3, 1)), np.array(((0, 1, 2),))))
    s.rod(CLAY, .026, [(w-.14, h, 0), (-w-.03, h, 0), (-w-.06, h-.03, 0), (-w-.06, -h+.03, 0), (-w-.03, -h, 0), (w-.14, -h, 0), (w+.17, 0, 0), (w-.14, h, 0)], 7, True)
    for z in (-.04, .04):
        s.disc(HONEY, (-w+.07, 0, z), .032, .012, (0, 0, 1), 9)
    return s


def blade():
    """A tall narrow board for words written downwards, on two arms that reach its post."""
    s = Lane("blade")
    s.body(CLAY, (0, 0, 0), (.25, .84, .035), .1, .12, lat=6, lon=18)
    s.body(CREAM, (0, 0, 0), (.212, .795, .050), .1, .12, lat=6, lon=18)
    for y in (-.70, .70):
        s.rod(ROCK_SHADOW, .022, [(-.24, y, 0), (-.46, y, 0)], 7, True)
        s.bead(HONEY, (-.245, y, .03), .03)
    return s


def lantern():
    """A round paper lantern. Its hook is at the origin."""
    s = Lane("lantern")
    s.rod(SOIL_DARK, .010, [(0, .02, 0), (0, -.14, 0)], 5)
    s.turned(SOIL_DARK, [(0, -.12), (.075, -.13), (.085, -.145), (.08, -.17)], sides=12)
    s.add("emit_paper", HONEY, superquadric((0, -.33, 0), (.20, .165, .20), .85, 1, None, 9, 14))
    for r, y in ((.150, -.215), (.19, -.27), (.204, -.33), (.19, -.39), (.150, -.445)):
        s.turned(ORANGE, [(r-.012, y-.009), (r, y), (r-.012, y+.009)], sides=14)
    s.turned(SOIL_DARK, [(.08, -.49), (.085, -.515), (.07, -.53), (0, -.53)], sides=12)
    s.rod(BERRY, .017, [(0, -.53, 0), (0, -.64, 0)], 6, True)
    return s


STATION_LANES = {"cute_street_"+f.__name__: f for f in
                 (shrine, lamp, planter, pots, crates, bike, cart, tank, coldframe, signpost, arrow, blade, lantern)}
