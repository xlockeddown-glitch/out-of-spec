"""Run python tools/voxgen/decor1247.py for the pieces that a player picks for a tarantula home.

Hides are drawn round, standing on y 0, and hang in every home at their own size (HomeDecor). Plants, soils
and backgrounds are drawn for each of the three home shapes, in the same places as the home's own (homes1246)."""
import sys

from homes1246 import *

CREAM_, SAGE, SAGE_DARK, TERRA = "#F6E8CC", "#9DB79A", "#7C9A7C", "#CC7448"
DARK = "#35221C"


class Hide(Prop):
    """A little house with a round-topped doorway, which looks to +Z."""

    def __init__(self, name):
        super().__init__("decor_hide_" + name, 1247)
        getattr(self, name)()
        self.write(9000, room=420)

    def put(self, color, shape, finish="satin", part="hide", tint=None, vary=.0):
        super().put(color, shape, finish, part, tint, vary)

    def wall(self, color, at, half, high, spring, finish="satin", tint=None, thick=.26, rim=None, rows=12, cols=40, rim_r=.13, top=1.0):
        """A round wall with a doorway cut out. `at(a, s, k)` is the wall `a` radians round from the door, `s` up
        from 0 to 1 and `k` in from its face. The doorway is `half` wide to each side, straight up to
        `spring` and round up to `high`."""
        def sill(a):
            return np.where(abs(a) < half, spring + (high - spring)*np.sqrt(np.clip(1 - (a/half)**2, 0, 1)), 0)

        def face(a, k, inward=False):
            t = np.linspace(0, 1, rows)[:, None]
            low = sill(a[None, :]) if len(a) else 0
            s = low + (top - low)*t
            g = at(np.broadcast_to(a, s.shape), s, k)
            e = 1e-3
            da = at(a + e, s, k) - at(a - e, s, k)
            ds = at(np.broadcast_to(a, s.shape), np.minimum(s + e, top), k) - at(np.broadcast_to(a, s.shape), np.maximum(s - e, 0), k)
            n = np.cross(da, ds)
            n = unit(n + 1e-12)
            n[-1] = np.where(np.linalg.norm(np.cross(da, ds)[-1], axis=-1)[:, None] < 1e-9, n[-2], n[-1])
            pos, _, idx = sheet(g, False)
            n = n.reshape(-1, 3)
            tri = np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]])
            if (tri * n[idx].mean(1)).sum() < 0:
                n = -n
            mid = pos.mean(0)
            out = ((pos - mid) * n).sum() > 0
            if out == inward:
                n, idx = -n, idx[:, ::-1]
            return pos, n, idx
        doorway = half*.9999*np.sin(np.linspace(-pi/2, pi/2, 17))
        rest = np.linspace(half, 2*pi - half, cols)
        for a in (doorway, rest):
            self.put(color, face(a, 0), finish, tint=tint)
        inner = np.linspace(half, 2*pi - half, 22)
        self.put(DARK, face(inner, thick, True), tint=lambda p, n: mix("#1E1310", "#5A3B2C", .25 + .5*np.clip(p[:, 2]/max(p[:, 2].max(), .1), 0, 1)))
        self.put(DARK, face(doorway, thick, True))
        # The thickness of the wall round the doorway, and a soft molding over its edge.
        a = np.r_[np.full(4, -half), half*np.sin(np.linspace(-pi/2, pi/2, 17))[1:-1], np.full(4, half)]
        s = np.r_[np.linspace(0, spring, 4), sill(a[4:-4]), np.linspace(spring, 0, 4)]
        edge = [at(a, s, k) for k in (0, thick)]
        mid = at(A(0.0), A(spring*.6), thick/2)
        self.put(rim or color, self.toward(np.stack(edge), mid))
        self.put(rim or color, sweep(at(a, s, -.02), rim_r, None, 7, Z, caps=True), finish)
        # A dark floor just inside.
        self.put(DARK, ball(at(A(0.0), A(0.0), 1.0) * (1, 0, .4) + (0, .03, 0), (abs(at(A(half), A(0.0), 0)[0]) + .2, .05, abs(at(A(0.0), A(0.0), 0)[2])*.55), 5, 12))

    @staticmethod
    def toward(grid, point):
        """An open sheet that faces `point`."""
        pos, nor, idx = sheet(grid, False)
        if ((point - pos) * nor).sum() < 0:
            nor, idx = -nor, idx[:, ::-1]
        return pos, nor, idx

    def skirt(self, r, color="#7FA845", n=13, gap=.55):
        """Little tufts of moss round the foot, with the doorway left free."""
        for a in np.linspace(gap, 2*pi - gap, n):
            q = self.rng.uniform(.2, .34)
            a += self.rng.uniform(-.12, .12)
            self.put(color, ball((sin(a)*r, .03, cos(a)*r), (q*1.3, q*.8, q*1.1), 5, 8, turned(a)), "cloth", tint=lambda p, n: .82 + .3*np.clip(n[:, 1], 0, 1), vary=.07)

    def mushroom(self):
        ys = A([0, .12, .3, .5, .7, .88, 1.0])
        rs = A([1.62, 1.72, 1.66, 1.46, 1.32, 1.3, 1.36])

        def at(a, s, k):
            a, s = np.broadcast_arrays(A(a, float), A(s, float))
            r = np.interp(s, np.linspace(0, 1, 40), np.convolve(np.pad(np.interp(np.linspace(0, 1, 40), ys, rs), 3, "edge"), np.ones(7)/7, "valid")) - k
            return np.stack([np.sin(a)*r, s*2.5, np.cos(a)*r], -1)
        self.wall(CREAM_, at, .62, .70, .30, tint=lambda p, n: 1.0 - .12*np.clip(1 - p[:, 1]/1.1, 0, 1) + .03*np.sin(np.arctan2(p[:, 0], p[:, 2])*14), rim="#E6CFA4")
        # The red cap, its rolled rim and the pale gills below it.
        cap = [(1.25, 2.42), (2.05, 2.12), (2.34, 2.08), (2.5, 2.2), (2.53, 2.42), (2.42, 2.78), (2.16, 3.24), (1.76, 3.66), (1.24, 3.97), (.64, 4.15), (0, 4.2)]
        fine = smooth_path(np.c_[A(cap[2:]), np.zeros(len(cap) - 2)], 3)[:, :2]
        fine[-1, 0] = 0
        self.put("#CF3B33", turn(fine, 34), "gloss", tint=lambda p, n: .86 + .22*np.clip((p[:, 1] - 2.1)/2, 0, 1) + .02*wobble(p*2.2))
        self.put("#F3DDB6", turn([(1.2, 2.5), (1.7, 2.22), (2.1, 2.1), (2.36, 2.09)], 34))
        for i in range(30):
            a = 2*pi*i/30
            way = A([sin(a), 0, cos(a)])
            self.put("#DCC092", rod(way*1.3 + (0, 2.36, 0), way*2.24 + (0, 2.07, 0), .045, .03, 4))
        prof = A(fine)

        def dot(a, t, r):
            i = np.interp(t, [0, 1], [0, len(prof) - 1])
            j = int(min(i, len(prof) - 2))
            p = prof[j] + (prof[j+1] - prof[j])*(i - j)
            d = unit(prof[j+1] - prof[j])
            n = A([d[1]*sin(a), -d[0], d[1]*cos(a)])
            side = unit(np.cross(n, A([.01, 1, .02])))
            rot = np.stack([side, n, np.cross(side, n)], 1)
            self.put("#FFF3DC", ball(A([p[0]*sin(a), p[1], p[0]*cos(a)]), (r, .11, r*.92), 6, 13, rot))
        for a, t, r in ((.1, .47, .46), (1.05, .36, .36), (-.95, .38, .42), (.62, .72, .34), (-.55, .76, .28), (1.9, .5, .44), (-1.9, .46, .38), (2.9, .36, .44), (2.5, .74, .34),
                        (-2.6, .62, .4), (-.35, .2, .22), (.62, .2, .26), (1.55, .17, .2), (-1.45, .18, .24), (2.3, .2, .24), (-2.3, .2, .22)):
            dot(a, t, r)
        self.put("#FFF3DC", ball((0, 4.17, 0), (.38, .1, .36), 5, 12))
        # A small one grows beside it.
        foot = A([1.75, 0, 1.0])
        self.lathe(CREAM_, [(0, 0), (.3, 0), (.26, .3), (.2, .75), (.24, .9), (0, .95)], foot, sides=10, e=0, part="hide")
        self.lathe("#CF3B33", [(.2, .76), (.52, .74), (.58, .86), (.48, 1.1), (.26, 1.28), (0, 1.33)], foot, sides=14, finish="gloss", e=0, part="hide")
        for a in (.3, 1.7, 3.1, 4.5):
            self.put("#FFF3DC", ball(foot + (sin(a)*.42, 1.1, cos(a)*.42), (.1, .07, .1), 4, 7))
        self.skirt(1.72)

    def teapot(self):
        prof = smooth_path(A([(1.35, 0, 0), (1.62, .12, 0), (1.95, .6, 0), (2.08, 1.2, 0), (1.98, 1.85, 0), (1.66, 2.42, 0), (1.18, 2.8, 0), (.98, 2.9, 0)], float), 5)[:, :2]
        long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))]
        long /= long[-1]

        def at(a, s, k):
            a, s = np.broadcast_arrays(A(a, float), A(s, float))
            r = np.interp(s, long, prof[:, 0]) - k
            return np.stack([np.sin(a)*r, np.interp(s, long, prof[:, 1]), np.cos(a)*r], -1)

        def glaze(p, n):
            return .93 + .1*np.clip(p[:, 1]/2.6, 0, 1) + .035*wobble(p*1.4, 1)
        self.wall(SAGE, at, .56, .56, .24, "gloss", glaze, rim="#88A688", rows=15)
        self.lathe(SAGE_DARK, [(0, 0), (1.45, 0), (1.52, .08), (1.42, .2)], sides=30, finish="gloss", e=0, part="hide")
        # The lid with its knob.
        self.lathe(SAGE, [(1.16, 2.8), (1.24, 2.86), (1.22, 2.98), (1.0, 3.14), (.6, 3.28), (.2, 3.34), (0, 3.34)], sides=28, finish="gloss", e=0, part="hide", tint=glaze)
        self.put(CREAM_, hoop((0, 2.9, 0), 1.235, .055, n=28), "gloss")
        self.lathe(SAGE, [(.2, 3.3), (.17, 3.42), (.34, 3.56), (.4, 3.74), (.3, 3.92), (0, 4.0)], sides=16, finish="gloss", e=0, part="hide")
        # The spout at the left and the handle at the right.
        spout = smooth_path(A([(-1.55, .95, 0), (-2.15, 1.25, 0), (-2.45, 1.85, 0), (-2.68, 2.45, 0), (-3.0, 2.78, 0)], float), 5)
        self.put(SAGE, sweep(spout, np.linspace(.6, .24, len(spout))**1.0, None, 13, Z), "gloss", tint=glaze)
        tip = unit(spout[-1] - spout[-2])
        self.put(SAGE, hoop(spout[-1], .24, .075, self.facing(tip), 16), "gloss")
        self.put(DARK, ball(spout[-1] + tip*.02, (.2, .03, .2), 4, 12, self.facing(tip)))
        self.put(SAGE, pipe([(1.62, 2.25, 0), (2.15, 2.62, 0), (2.72, 2.5, 0), (2.95, 1.9, 0), (2.72, 1.2, 0), (2.25, .78, 0), (1.85, .78, 0)], .21, 5, 10), "gloss", tint=glaze)
        # A cream vine on both sides of the door, leaves like in the glaze of an old pot.
        for side in (-1, 1):
            line = [(side*(.80 + .36*sin(t*2.3)), .16 + .62*t) for t in np.linspace(0, 1, 9)]
            self.put(CREAM_, sweep(A([at(a, s, -.02) for a, s in line]), .045, None, 5, Z), "gloss")
            for i, (a, s) in enumerate(line[1:]):
                for way in ((-1, 1) if i < 7 else (0,)):
                    a1, s1 = a + way*.15, s + .05 + (way == 0)*.03
                    p, e = at(a1, s1, 0), 1e-2
                    u, v = unit(at(a1 + e, s1, 0) - p), unit(at(a1, s1 + e, 0) - p)
                    n = unit(np.cross(u, v))
                    lean = way*.9
                    self.put(CREAM_, ball(p, (.13, .06, .235), 5, 9, np.stack([u*cos(lean) - v*sin(lean), n, u*sin(lean) + v*cos(lean)], 1)), "gloss")
        self.skirt(1.6, n=11, gap=.75)

    @staticmethod
    def facing(way):
        """A turn that takes +Y to `way`."""
        side = unit(np.cross(way, Z) + 1e-9)
        return np.stack([side, way, np.cross(side, way)], 1)

    def pumpkin(self):
        ribs = 11

        def at(a, s, k):
            a, s = np.broadcast_arrays(A(a, float), A(s, float))
            e = -pi*.36 + s*pi*.86
            rib = abs(np.cos(a*ribs/2))**.55
            r = (2.35*np.cos(e)**.82)*(.86 + .14*rib) - k
            y = 1.28 + 1.62*np.sin(e)*np.where(e > 0, .98 + .03*rib, 1) - .5*np.clip((s - .86)/.14, 0, 1)**2
            return np.stack([np.sin(a)*r, y - .0, np.cos(a)*r], -1)
        low = at(A(0.0), A(0.0), 0)[1]

        def set_down(a, s, k):
            return at(a, s, k) - A([0, low, 0])

        def skin_(p, n):
            a = np.arctan2(p[:, 0], p[:, 2])
            return .80 + .24*abs(np.cos(a*ribs/2))**.6 + .05*np.clip(p[:, 1]/2.5, 0, 1)
        self.wall("#E5842F", set_down, .5, .58, .27, tint=skin_, rim="#F2B45C", rows=17, cols=89)
        top = set_down(A(0.0), A(1.0), 0)[1]
        stem = smooth_path(A([(0, top - .1, 0), (.02, top + .45, .02), (.2, top + .9, .05), (.62, top + 1.15, .1)], float), 4)
        self.put("#7C8F46", sweep(stem, np.linspace(.42, .24, len(stem)), None, 7), tint=lambda p, n: .85 + .2*abs(np.sin(np.arctan2(p[:, 2], p[:, 0])*3)))
        for i in range(6):
            a = 2*pi*i/6
            self.put("#7C8F46", sweep(A([(0, top + .12, 0), (cos(a)*.5, top + .1, sin(a)*.5), (cos(a)*.85, top + .02, sin(a)*.85)]), [.2, .16, .04], .08, 6, Y))
        for a, long in ((.9, 1.35), (-2.2, 1.1)):
            way = A([sin(a), .1, cos(a)])
            self.put("#6E9A3E", leaf(A([0, top + .25, 0]) + way*.35, way, Y, long, long*1.05, .14, True))
        curl = [(-.25, top + .3, .2)] + [(-.75 - .1*t + .32*cos(t*2.2)*(1 - t*.09), top + .2 + .1*t, .6 + .32*sin(t*2.2)*(1 - t*.09)) for t in np.linspace(0, 6, 15)]
        self.put("#7C8F46", sweep(smooth_path(A(curl), 2), .05, None, 5))
        self.skirt(1.85, n=12, gap=.7)

    def clay_pot(self):
        """A flower pot on its side, sunk in a little, its mouth to the front."""
        rot = turned(pi/2 + .06, 0)  # its top looks to the front
        mid = A([0, 1.62, -1.75])
        out = [(0, 0), (1.25, 0), (1.34, .07), (1.62, 1.5), (1.82, 2.55), (1.84, 2.7), (2.08, 2.74), (2.14, 2.84), (2.2, 3.42), (2.14, 3.54), (2.0, 3.56)]

        def clay(p, n):
            return .93 + .09*wobble(p*1.3, 4) + .05*np.sin(p[:, 2]*9)*.4
        self.lathe(TERRA, out, mid, rot, 34, e=.05, part="hide", tint=clay)
        pos, nor, idx = turn([(2.0, 3.56), (1.9, 3.5), (1.86, 2.9), (1.62, 2.5), (1.3, .5), (0, .42)], 30, rot, mid)
        self.put("#8C4A30", (pos, nor, idx), tint=lambda p, n: mix("#2A1712", "#B5643F", np.clip((p[:, 2] + 1.3)/3.0, 0, 1)**1.6))
        # A cream glaze that ran down from the rim in round drips.
        a = np.linspace(0, 2*pi, 73)
        drip = 2.05 + .24*np.cos(a*9) + .1*np.sin(a*4)
        rows = []
        for t in np.linspace(0, 1, 6):
            h = drip + (2.68 - drip)*t
            r = np.interp(h, [1.5, 2.55, 2.7], [1.62, 1.82, 1.84]) + (.06 if t > 0 else -.01)
            rows.append(np.stack([np.cos(a)*r, h, np.sin(a)*r], -1) @ rot.T + mid)
        self.put(CREAM_, sheet(A(rows), False, out=mid + (0, 0, 1.5)), "gloss")
        for i in range(9):
            b = 2*pi*(i + .5)/9
            p = A([cos(b)*1.9, 2.44, sin(b)*1.9]) @ rot.T + mid
            self.put(BRASS, ball(p, (.11, .11, .11), 5, 8), "metal")
        # Soil and moss at the sides hold it still.
        for side in (-1, 1):
            for z, r in ((-1.2, .5), (-.3, .62), (.6, .55), (1.3, .42)):
                self.put("#7FA845", ball((side*(1.35 + .12*(z > 0)), .0, z), (r*.9, r*.62, r), 6, 10, turned(z)), "cloth", tint=lambda p, n: .8 + .3*np.clip(n[:, 1], 0, 1), vary=.08)
        for x, z, r in ((-.5, -.6, .42), (.15, -.95, .5), (.3, -.2, .3)):
            self.put("#8DB54E", ball((x, 3.35 + .1*(z > -.5), z), (r*1.2, r*.5, r), 6, 10), "cloth", tint=lambda p, n: .8 + .3*np.clip(n[:, 1], 0, 1))
        self.put("#6B4A34", ball((0, .05, .3), (1.25, .28, 1.5), 6, 14))

    def stones(self):
        """Smooth stones from a river: a broad one lies on two others and makes a low cave."""
        def stone(at, size, color, a=0.0, tip=0.0, bands=None, seed=0):
            pos, nor, idx = ball((0, 0, 0), size, 13, 22, turned(a) @ turned(tip, 2))
            pos = pos * (1 + .035*wobble(pos*.9, seed))[:, None]

            def tint(p, n):
                q = p - A(at)
                c = np.repeat(rgb(color)[None], len(p), 0)*(1 + .05*wobble(q*1.8, seed + 2))[:, None]
                if bands:
                    line = np.clip(1.6*np.sin(q[:, 1]*bands[1] + q[:, 0]*1.4 + seed) - .8, 0, 1)[:, None]
                    c = c*(1 - line) + rgb(bands[0])*line
                return c
            self.put(color, (pos + A(at, float), nor, idx), tint=tint)
        stone((-1.45, .8, -.1), (.95, 1.08, 1.35), "#8E9AA0", .2, .05, seed=1)
        stone((1.5, .72, -.15), (.98, 1.0, 1.4), "#B9A58A", -.25, -.04, ("#EBDDC2", 6.5), 3)
        stone((0, .9, -1.45), (1.7, 1.2, .7), "#77838B", 0, 0, seed=5)
        stone((.02, 2.12, -.15), (2.42, .62, 1.85), "#9BA7AC", .1, .05, ("#C9D1D2", 5.0), 7)
        stone((-.35, 2.95, -.35), (1.35, .48, 1.1), "#D3B791", -.3, -.05, ("#F2E3C6", 8.0), 9)
        stone((-.15, 3.5, -.35), (.72, .32, .6), "#8D7F7A", .4, .04, seed=11)
        stone((-2.1, .25, 1.35), (.55, .36, .45), "#C4CBCB", .5, seed=12)
        stone((2.15, .25, 1.2), (.5, .33, .42), "#9C8578", -.4, seed=13)
        stone((1.4, .17, 1.75), (.34, .24, .3), "#A9B5B8", .2, seed=14)
        self.put("#211815", ball((0, .1, -.75), (1.0, .9, .25), 7, 12))
        for x, y, z, r in ((1.35, 2.62, -.3, .42), (1.7, 2.5, .25, .3), (-2.0, 1.78, .55, .26), (-1.1, 0, 1.35, .3)):
            self.put("#7FA845", ball((x, y, z), (r*1.3, r*.6, r), 6, 10), "cloth", tint=lambda p, n: .8 + .3*np.clip(n[:, 1], 0, 1))


PLANTS = {
    "ground": ((5.3, -3.35, 1.0, pi*.75), (3.35, -3.45, .6, pi*.5), (-5.4, -.1, .5, pi*.3), (5.25, 2.5, .46, pi*.7)),
    "burrow": ((-5.2, -2.8, .74, pi*.35), (5.4, -3.35, .74, pi*.7), (.7, -3.55, .58, pi*.5), (5.25, 2.9, .42, pi*.75)),
    "tree": ((5.1, -1.3, .85, pi*.7), (-5.0, -2.2, .9, pi*.35), (.1, 3.45, .34, pi*.5), (5.3, 2.9, .3, pi*.7)),
}


# Where the roach turns on its way, as in SpiderDish.
WAY = {"ground": ((4.3, 1.6), (4.5, -2.2), (0, -2.4)), "burrow": ((4.4, 2.4), (4.4, -2.2), (1.2, -2.4)), "tree": ((1.1, 2.1), (0, 2.3), (-1.2, 1.7))}


class Decor(Home):
    """One plant set, soil or background for one shape of home."""

    def __init__(self, kind, name, shape):
        super().__init__(shape, "jungle")
        self.name = f"decor_{kind}_{name}_{shape}"
        self.rng = np.random.default_rng(1247)
        getattr(self, f"{kind}_{name}")()
        if kind == "plants" and shape == "tree" and name != "succulents":  # a climber's home stays green up to the top
            if name == "blossoms":
                self.look = dict(self.look, leaf=("#D8702C", "#A8633A"))
            self.vine()
        self.write(15000, room=560)

    def bake(self):
        # Leaves lean on the glass; none go through it.
        half = A([self.x, 99, self.z]) - .06
        for b in self.bits:
            if b[0] == "plants":
                b[2] = np.clip(self.parted(b[2]), -half, half)
        super().bake()

    def parted(self, pos):
        """Low leaves bend aside where the roach walks, and in a climber's home round her dish (SpiderDish)."""
        pos = A(pos, float)
        places = [(x, z, .5, 2.8) for x, z in WAY[self.shape]]
        if self.shape == "tree":
            places.append((-3.5, 2.0, 1.5, 4.2))
        k = max(self.s[0], self.s[2])
        for x, z, keep, tall in places:
            low = np.clip((self.floor + tall*self.s[1] - pos[:, 1])/1.1, 0, 1)
            off = pos[:, [0, 2]] - (x*self.s[0], z*self.s[2])
            far = np.linalg.norm(off, axis=1)
            wide = (keep*1.6 + .3)*k
            out = np.where(far < wide, keep*k + far*(1 - keep*k/wide), far)
            pos[:, [0, 2]] += off/np.maximum(far, .01)[:, None]*((out - far)*low)[:, None]
        return pos

    def spots(self):
        return [(self.at(x, z), big, facing) for x, z, big, facing in PLANTS[self.shape]]

    # Plants

    def plants_ferns(self):
        self.look = dict(self.look, leaf=("#8FC653", "#4F9A45"))
        for at, big, facing in self.spots():
            self.fern(at, 9 if big > .7 else 6, 3.7*big, facing, 4.2)
            self.fern(at, 4, 2.3*big, facing, 2.6)
            self.hearts(at + (.5*big, 0, .6*big), 5, .62*big + .15, .7*big + .2)
            for k in range(3):  # a young leaf still rolled up
                a = facing + (k - 1)*.9
                foot = at + A([cos(a), 0, sin(a)])*.3*big
                curl = [foot + (0, h*1.5*big, 0) for h in (0, .5, 1)]
                curl += [curl[2] + A([cos(a)*(1 - cos(t))*.18*big, sin(t)*.18*big, sin(a)*(1 - cos(t))*.18*big]) for t in np.linspace(.5, 5.2, 7)]
                self.put("#A9D468", sweep(A(curl), np.linspace(.07, .03, len(curl)), None, 5), "satin", "plants")

    def plants_blossoms(self):
        """Dried blossoms on thin stems, and leaves that fell in autumn."""
        for at, big, facing in self.spots():
            n = int(7*big + 3)
            for i in range(n):
                a = facing + (i/(n-1) - .5)*3.4
                high = (3.5*big + .5)*self.rng.uniform(.62, 1)
                out = A([cos(a), 0, sin(a)])*high*self.rng.uniform(.18, .42)
                tip = self.inside(A([at + out + (0, high, 0)]), .45)[0]
                line = smooth_path(A([at, at + out*.3 + (0, high*.5, 0), tip]), 4)
                self.put("#A98254", sweep(line, np.linspace(.06, .03, len(line)), None, 5), "satin", "plants")
                color = ("#FBEFD2", "#F3C9A6", "#F0D58C")[i % 3]
                for j in range(8):  # a head of small round buds
                    b, t = j*2.4, j/8
                    off = A([cos(b)*(.27 - .2*t), -.45 + .55*t, sin(b)*(.27 - .2*t)])*(.6 + .6*big)
                    self.put(color, ball(tip + off, (.13, .15, .13) if big > .6 else (.1, .12, .1), 5, 7), "satin", "plants", lambda p, n: .86 + .18*np.clip(n[:, 1], -1, 1), .05)
                for t in (.35, .55):
                    p = line[int(t*len(line))]
                    self.put("#B7A35C", leaf(p, A([cos(a + 2*t*4), .5, sin(a + 2*t*4)]), Y, .55*big + .2, .2*big + .07), "satin", "plants")
        for i, (x, z, r) in enumerate(self.fallen()):
            self.maple(self.at(x, z, .05 + .02*i), r, i*1.9, ("#C4452F", "#EBAF36", "#D8702C", "#A8633A")[i % 4])

    def fallen(self):
        return {"ground": ((4.9, 1.2, .7), (4.1, -2.9, .62), (-5.0, 1.1, .5), (2.4, -3.2, .5), (4.5, 3.3, .6)),
                "burrow": ((4.3, -2.9, .7), (-4.3, -1.5, .6), (2.2, -3.0, .55), (4.9, 1.9, .6), (-5.2, -.3, .5)),
                "tree": ((4.9, .3, .6), (-4.9, -.6, .55), (1.1, 2.6, .5), (4.6, 3.2, .55), (-1.3, 3.3, .45))}[self.shape]

    def maple(self, at, r, turn_, color):
        """A maple leaf that lies on the ground, its points curled up."""
        tips = [(0, 1.0), (.42, .5), (.95, .92), (1.35, .48), (1.95, .72), (2.6, .32), (pi, .2)]
        half = [(a, d) for a, d in tips]
        ring = half + [(2*pi - a, d) for a, d in half[-2:0:-1]]
        rim = A([(sin(a)*d, .1*d*d + .05*sin(a*3), cos(a)*d) for a, d in ring])*r
        inner = rim*A([.5, .2, .5]) + (0, .05*r, 0)
        pos = np.r_[rim, inner, [[0, .03*r, 0]]] @ turned(turn_).T @ turned(.16, 2).T + A(at) + (0, .05, 0)
        n = len(ring)
        idx = []
        for i in range(n):
            j = (i + 1) % n
            idx += [(i, n+i, j), (j, n+i, n+j), (n+i, 2*n, n+j)]
        idx = A(idx)
        nor = np.zeros_like(pos)
        for t in idx:
            m = np.cross(pos[t[1]] - pos[t[0]], pos[t[2]] - pos[t[0]])
            nor[t] += m if m[1] > 0 else -m
        nor = unit(nor + 1e-9)
        flip = np.cross(pos[idx[0][1]] - pos[idx[0][0]], pos[idx[0][2]] - pos[idx[0][0]])[1] < 0
        if flip:
            idx = idx[:, ::-1]

        def tint(p, _):
            d = np.linalg.norm((p - pos[-1])[:, ::2], axis=1)/r
            return 1.16 - .3*d
        self.put(color, (pos, nor, idx), "satin", "plants", tint)
        ahead = turned(turn_) @ A([0, 0, 1.0])
        self.put("#9A5A34", sweep(A([pos[-1] - ahead*r*.9 + (0, .05, 0), pos[-1] + (0, .04, 0), pos[-1] + ahead*r*.75 + (0, .09*r, 0)]), [.035, .04, .02], None, 4), "satin", "plants")

    def rosette(self, at, r, color, tip, layers=3):
        """A plump succulent: fat leaves in rings round its middle."""
        for k in range(layers):
            n, lean = 8 - k, (.22, .62, 1.05, 1.3)[k]
            long = r*(1 - .22*k)
            for i in range(n):
                a = 2*pi*(i + k*.5)/n
                way = A([cos(a)*cos(lean), sin(lean), sin(a)*cos(lean)])
                side = A([-sin(a), 0, cos(a)])
                rot = np.stack([side, np.cross(way, side), way], 1)
                mid = A(at) + (0, r*.22 + k*.06*r, 0) + way*long*.5
                self.put(color, ball(mid, (r*.25, r*.13, long*.54), 5, 7, rot), "satin", "plants",
                         lambda p, n, mid=mid, way=way, long=long: mix(color, tip, np.clip(((p - mid) @ way)/long*1.9 - .25, 0, 1)), .04)
        self.put(tip, ball(A(at) + (0, r*.55, 0), (r*.16, r*.26, r*.16), 5, 8), "satin", "plants")

    def cactus(self, at, r, high, flower=True, arms=()):
        ribs = 9

        def body(at, r, high):
            e, a = np.linspace(-.5, pi/2, 11), np.linspace(0, 2*pi, 37)
            g = []
            for k in e:
                rr = r*cos(k)**.8*(1 + .09*np.cos(a*ribs)) if k < pi/2 - .01 else 0*a
                g.append(np.stack([np.cos(a)*rr, np.full(37, high*.42 + high*.58*sin(k)), np.sin(a)*rr], -1) + A(at))
            self.put("#6FA65A", sheet(A(g), False, last=Y, out=A(at) + (0, high*.4, 0)), "satin", "plants",
                     lambda p, n: .84 + .2*np.cos(np.arctan2(p[:, 2] - at[2], p[:, 0] - at[0])*ribs))
            for i in range(ribs):
                for k in (0, .55, 1.05):
                    b = 2*pi*i/ribs
                    p = A(at) + A([cos(b)*r*cos(k)**.8*1.09, high*.42 + high*.58*sin(k), sin(b)*r*cos(k)**.8*1.09])
                    self.put("#FFF3D2", ball(p, (.055, .055, .055), 2, 4), "satin", "plants")
        body(A(at), r, high)
        for dx, y, rr, h in arms:
            base = A(at) + (dx*r*.8, high*y, .05)
            self.put("#6FA65A", pipe([base, base + (dx*r*.75, .05, 0), base + (dx*r*.95, h*.5, 0)], rr, 4, 9), "satin", "plants")
            body(base + (dx*r*.95, h*.1, 0), rr*1.15, h)
        if flower:
            top = A(at) + (0, high*1.0, 0)
            for i in range(7):
                a = 2*pi*i/7
                self.put("#F08FA0", ball(top + (cos(a)*.24*r*1.4, .08, sin(a)*.24*r*1.4), (.25*r, .09*r + .03, .15*r), 5, 8, turned(-a) @ turned(.5, 2)), "satin", "plants")
            self.put("#F7CF5A", ball(top + (0, .1, 0), (.13*r, .12*r, .13*r), 5, 8), "satin", "plants")

    def plants_succulents(self):
        for i, (at, big, _) in enumerate(self.spots()):
            if big > .5:
                side = -1 if at[0] > 0 else 1
                self.cactus(at, .78*big, 3.0*big, arms=((side, .38, .27*big, 1.15*big), (-side*.9, .52, .22*big, .8*big)) if big > .7 else ())
                self.rosette(self.inside(A([at + (side*1.45*big, 0, .55*big)]), .8)[0], .85*big + .1, "#86B99A", "#E59AA0")
                self.rosette(self.inside(A([at + (side*.15*big, 0, 1.5*big)]), .7)[0], .62*big + .1, "#A9C27A", "#F0B26A")
            else:
                self.rosette(at, 1.35*big, "#9AB98A" if i % 2 else "#8FB7B0", "#E88F86")
                self.rosette(self.inside(A([at + (-.3*np.sign(at[0]), 0, -1.55*big - .25)]), .5)[0], .95*big, "#B8C879", "#EFA56A", 3)

    def pot(self, at, r, high):
        """A pot in olive with a cream glaze that ran down in scallops, and brass studs."""
        self.lathe("#8C9B6B", [(0, 0), (r*.66, 0), (r*.74, .05), (r*.97, high*.72), (r, high*.8)], at, sides=20, e=0, part="plants", finish="gloss")
        a = np.linspace(0, 2*pi, 49)
        rows = []
        for t in np.linspace(0, 1, 5):
            low = high*(.56 + .085*np.cos(a*7))
            y = low + (high*.98 - low)*t
            rr = np.interp(y, [0, high*.72, high], [r*.74, r*.97, r*1.02])*1.0 + (.05*r + .02 if t else 0)
            rows.append(np.stack([np.cos(a)*rr, y, np.sin(a)*rr], -1) + A(at))
        self.put(CREAM_, sheet(A(rows), False, out=A(at) + (0, high*.5, 0)), "gloss", "plants")
        self.put(CREAM_, hoop(A(at) + (0, high, 0), r*1.03, r*.09 + .02, n=22), "gloss", "plants")
        for i in range(7):
            b = 2*pi*(i + .5)/7
            self.put(BRASS, ball(A(at) + (cos(b)*r*1.05, high*.76, sin(b)*r*1.05), (.07*r + .03,)*3, 4, 7), "metal", "plants")
        self.put("#5A3B2A", ball(A(at) + (0, high*.84, 0), (r*.96, r*.2, r*.96), 5, 14), "satin", "plants")

    def plants_potted(self):
        self.look = dict(self.look, leaf=("#9CCB5C", "#5FA24A"))
        for i, (at, big, facing) in enumerate(self.spots()):
            r, high = .82*big + .2, 1.15*big + .2
            at = self.inside(A([at]), r*1.15)[0]
            at[1] = self.floor - .04
            self.pot(at, r, high)
            top = at + (0, high*.9, 0)
            if i % 2 == 0:
                self.fern(top, 8 if big > .6 else 6, 2.9*big, facing, 5.2)
                self.fern(top, 4, 1.9*big, facing, 3.0)
            else:
                for ring, tall, size in ((7, 1.5, .8), (6, .95, .85), (4, 1.9, .65)):
                    self.hearts(top, ring, size*big + .22, tall*big + .25)
                for k in range(4):  # two or three trail over the rim
                    a = facing + (k - 1.5)*.7
                    way = A([cos(a), 0, sin(a)])
                    line = self.inside(smooth_path(A([top, top + way*r*1.15 + (0, .18, 0), top + way*r*1.45 - (0, high*.5, 0)]), 4))
                    self.put("#5FA24A", sweep(line, .05, None, 4), "satin", "plants")
                    for p in line[3::2]:
                        self.put("#9CCB5C", leaf(p, way - Y*.6, Y + way, .38*big + .18, .36*big + .16, .1, True), "satin", "plants", None, .06)

    # Soils: the home's own ground, in another color and with other things lying in it.

    def earth(self, top, side, bits):
        self.look = dict(self.look, top=top, side=side, bits=bits)
        self.only = True
        if self.shape == "burrow":
            self.burrow()
        else:
            self.soil()
        self.bits = [b for b in self.bits if b[0] == "substrate"]

    def free(self, x, z, r):
        """Clear of the burrow's mouth and inside the glass."""
        if abs(x)*self.s[0] > self.x - r*.8 or abs(z)*self.s[2] > self.z - r*.8:
            return False
        return self.shape != "burrow" or not (-3.25 - r < x < .55 + r and z > -1.15 - r)

    def strew(self, count, low, high, make, edge=0.0):
        """Calls make(place, size) all over the floor; more of them near the glass with `edge`."""
        done = 0
        while done < count:
            x, z = self.rng.uniform(-6, 6), self.rng.uniform(-4, 4)
            if edge and max(abs(x)/6, abs(z)/4) < edge:
                continue
            r = self.rng.uniform(low, high)
            if self.free(x, z, r):
                make(self.at(x, z), r)
                done += 1

    def soil_bark(self):
        """Dark ground of loose bark."""
        self.earth("#5E3B2A", ("#54352A", "#44291F", "#331E18"), ("#A4683F", "#7B4A30", "#C08A58"))

        def chip(at, r):
            rot = turned(self.rng.uniform(0, 6)) @ turned(self.rng.uniform(-.35, .35), 2)
            self.put(self.rng.choice(["#8A5233", "#6E412B", "#A56A40", "#54321F"]), rbox(at + (0, .03, 0), (r*2.1, .16, r*1.1), .07, rot), "satin", "substrate", None, .08)
        self.strew(190, .2, .46, chip)
        for _ in range(34):  # and along the cut at the front glass
            x, y = self.rng.uniform(-.95, .95)*self.x, self.rng.uniform(1.8, self.floor - .15)
            if self.solid(x/self.s[0], y/self.s[1]):
                r = self.rng.uniform(.14, .32)
                self.put(self.rng.choice(["#8A5233", "#6E412B", "#A56A40"]), rbox((x, y, self.z - .1), (r*2, r*.9, .2), .07, turned(self.rng.uniform(-.7, .7), 2)), "satin", "substrate", None, .08)

    def soil_rust(self):
        """Red ground, in low waves like on the plains outside."""
        self.earth("#C9532F", ("#BC4B2B", "#9C3B25", "#7C2E20"), ("#E58A58", "#8A3A28", "#F0B080"))
        self.strew(90, .07, .2, lambda at, r: self.put(self.rng.choice(["#E07A4A", "#A34128", "#8A3424", "#EDA070"]), ball(at + (0, .02, 0), (r*1.3, r*.8, r), 5, 7, turned(r*40)), "satin", "substrate"))
        self.waves("#D9683E", .1)

    def soil_sand(self):
        """Pale sand that the wind left in ripples."""
        self.earth("#CBA873", ("#E6CB95", "#D5B47C", "#BD9763"), ("#EBD3A0", "#C9A06A", "#DDC08C"))
        self.waves("#D9BA85", .13)
        self.strew(46, .08, .19, lambda at, r: self.put(self.rng.choice(["#E9D6B0", "#D8B98A", "#C7A27A", "#F2C9A8"]), ball(at + (0, .03, 0), (r*1.3, r*.75, r), 5, 8, turned(r*40)), "satin", "substrate"))

    def waves(self, color, high):
        """Low curved ripples of many lengths, which stop at the burrow's mouth."""
        for row, z in enumerate(np.arange(-3.45, 3.6, .78)):
            x = -5.6 + self.rng.uniform(0, 1.2)
            while x < 4.4:
                long, bend = self.rng.uniform(2.2, 4.4), self.rng.uniform(.22, .42)
                xs = np.linspace(x, min(x + long, 5.7), 15)
                mid = z + self.rng.uniform(-.14, .14)
                run = [self.at(a, b, -.02) for a, b in zip(xs, np.clip(mid + bend*np.sin((xs - x)/long*pi) - bend*.5 + .08*np.sin(xs*2.6 + row), -3.75, 3.75)) if self.free(a, b, .25)]
                x += long + self.rng.uniform(.25, .8)
                if len(run) > 7 and np.ptp([p[0] for p in run]) < (len(run) + 1)*long/14:
                    w = np.sin(np.linspace(0, pi, len(run)))**.6
                    self.put(color, sweep(A(run), .34*w + .01, high*w + .005, 8, Y), "satin", "substrate", lambda p, n: .9 + .14*np.clip(n[:, 2]*.5 + n[:, 1]*.5, -1, 1))

    def soil_moss(self):
        """Green moss in soft cushions of many sizes over dark earth."""
        self.earth("#6F9B3C", ("#6B4A32", "#543926", "#3F2A1E"), ("#A07850", "#8B8272", "#3C2A20"))

        def tuft(at, r):
            green = self.rng.choice(["#7FAE45", "#92BE52", "#6A9A3C", "#A4C95E"])
            self.put(green, ball(at - (0, .05, 0), (r*1.05, .14 + r*.42, r), 5, 9, turned(self.rng.uniform(0, 6)), 0), "cloth", "substrate", lambda p, n: .62 + .46*np.clip(n[:, 1], 0, 1), .07)
        self.strew(190, .2, .62, tuft)
        # Small starry sprigs stand up where nobody walks.
        for _ in range(40):
            x, z = self.rng.uniform(-5.7, 5.7), self.rng.choice([-1, 1])*self.rng.uniform(3.45, 3.8)
            if self.free(x, z, .2):
                at = self.at(x, z)
                for k in range(5):
                    a = 2*pi*k/5 + x
                    self.put("#B5D56B" if k % 2 else "#8CBB4C", leaf(at, A([cos(a)*.5, 1, sin(a)*.5]), A([cos(a), .2, sin(a)]), self.rng.uniform(.3, .48), .13), "satin", "substrate")

    # Backgrounds: a framed scene in relief, hung behind the back glass between the rails.

    def scene(self, top, low):
        """The board, its frame and a sky that changes from `top` to `low`."""
        self.sky = (self.floor - .1, self.top - .1)
        x, (y0, y1) = self.x - .1, self.sky
        self.back = -self.z - .86
        self.box(WOOD, (0, (1.5 + y1)/2, self.back + .05), (2*x, y1 - 1.5, .1), .04, part="backdrop")
        xs, ys = np.linspace(-x + .1, x - .1, 25), np.linspace(y0, y1, 13)
        gx, gy = np.meshgrid(xs, ys)
        self.put(low, flat(np.stack([gx, gy, np.full_like(gx, self.back + .12)], -1), Z), "cloth", "backdrop",
                 lambda p, n: mix(low, top, (p[:, 1] - y0)/(y1 - y0)*1.1 - .05 + .05*np.sin(p[:, 0]*.9 + p[:, 1])))
        # The frame: round wooden bars, cream corners and brass pins.
        self.box(RAIL, (0, self.floor - .55 if self.floor > 3.5 else (self.floor + 1.5)/2 - .1, self.back + .42), (2*x, .9, .62), .16, part="backdrop")
        self.box(RAIL_LIT, (0, y1 - .16, self.back + .42), (2*x, .42, .66), .16, part="backdrop")
        for side in (-1, 1):
            self.box(RAIL_LIT, (side*(x - .18), (y0 + y1)/2, self.back + .42), (.42, y1 - y0, .64), .16, part="backdrop")
            self.box(CREAMY, (side*(x - .34), y1 - .34, self.back + .46), (.86, .86, .66), .24, seg=2, part="backdrop")
            self.put(SCREW, ball((side*(x - .36), y1 - .36, self.back + .79), (.15, .15, .09), 5, 9), "metal", "backdrop")
        self.wide, self.low, self.tall = x - .3, y0, y1 - y0 - .35

    def ridge(self, line, depth, color, light, round_=.16, cap=None, rough=.05, vary=.08):
        """One layer of land: `line(x)` gives its top, as a share of the picture's height."""
        x = np.linspace(-self.wide, self.wide, 61)
        y = self.low + np.clip(line(x/self.wide), .02, .97)*self.tall
        front = self.back + depth
        rows = [np.stack([x, y - .02, np.full(61, front - .2)], -1), np.stack([x, y, np.full(61, front - round_)], -1)]
        for down, z in ((.3, -.3), (1.0, 0)):
            rows.append(np.stack([x, np.maximum(y - round_*down, self.low), np.full(61, front + round_*z)], -1))
        for t in (.2, .45, .7, 1):
            yy = (y - round_)*(1 - t) + self.low*t
            rows.append(np.stack([x, np.minimum(yy, rows[3][:, 1]), front + rough*np.sin(x*1.7 + t*5 + depth*30) + .03*t], -1))
        pos, nor, idx = flat(A(rows), (0, .2, 1))
        high = np.tile(y, len(rows))

        def tint(p, n):
            down = (high - p[:, 1])/self.tall
            c = mix(light, color, down*3.2 + .18*np.sin(p[:, 0]*2.1 + p[:, 1]*1.7))
            if cap:
                snow = np.clip(1.4 - (down - .05 - .035*np.sin(p[:, 0]*6) - .02*np.sin(p[:, 0]*11))*18, 0, 1)*np.clip((high - self.low)/self.tall*5 - 1.9, 0, 1)
                c = c*(1 - snow[:, None]) + rgb(cap)*snow[:, None]
            return c*(1 + vary*(n[:, 0]*.6))[:, None]
        self.put(color, (pos, nor, idx), "cloth", "backdrop", tint)

    def spot_(self, x, y, depth):
        return A([x*self.wide, self.low + y*self.tall, self.back + depth])

    def cloud(self, x, y, size, color="#FFF2DF"):
        size *= min(1.0, self.tall/5.5)
        for dx, dy, r in ((-1.1, 0, .42), (-.5, .2, .58), (.15, .32, .66), (.8, .12, .5), (1.3, -.02, .36)):
            self.put(color, ball(self.spot_(x, y, .17) + (dx*size, dy*size, 0), (r*size*1.15, r*size*.75, .17), 7, 12), "cloth", "backdrop", lambda p, n: .93 + .08*np.clip(n[:, 1], -1, 1))
        self.put(color, ball(self.spot_(x, y, .17) + (.1*size, -.12*size, 0), (1.7*size, .22*size, .15), 6, 14), "cloth", "backdrop")

    def backdrop_sunset(self):
        self.scene("#C9B4CF", "#FFC98F")
        r = .17*min(self.tall, 9)
        at = self.spot_(.34, .68, .14)
        self.put("#FFDCA8", turn([(r*1.45, 0), (r*1.4, .03), (0, .04)], 30, FRONT, at), "cloth", "backdrop")
        self.put("#F4843F", turn([(r, 0), (r, .08), (r*.9, .15), (r*.5, .2), (0, .22)], 30, FRONT, at), "satin", "backdrop", lambda p, n: 1.12 - .16*(at[1] + r - p[:, 1])/(2*r))
        for x, y, s in ((-.62, .74, .95), (.8, .58, .7), (-.1, .9, .6)):
            self.cloud(x, y, s)
        self.ridge(lambda x: .36 + .17*np.exp(-((x + .42)/.2)**2) + .12*np.exp(-((x + .78)/.14)**2) + .1*np.exp(-((x - .74)/.25)**2) + .02*np.sin(x*17), .26, "#B9585A", "#D98473")
        self.ridge(lambda x: .25 + .2*np.exp(-((x - .66)/.24)**2) + .12*np.exp(-((x + .1)/.2)**2) + .02*np.sin(x*13 + 1), .40, "#B04A38", "#DE7A55")
        self.ridge(lambda x: .17 + .08*np.sin(x*3.4 + 2.4) + .03*np.sin(x*8), .55, "#C05A32", "#EE9A5E")
        self.ridge(lambda x: .09 + .04*np.sin(x*4.1 + .3), .68, "#A8452A", "#D9713F")

    def bush(self, x, y, size, depth, color, trunk=True):
        at = self.spot_(x, y, depth)
        if trunk:
            self.put("#8A5A3C", rod(at - (0, size*1.9, 0), at, size*.17, size*.11, 7), "satin", "backdrop")
        for dx, dy, r in ((-.42, -.18, .62), (.45, -.14, .6), (0, .3, .74), (-.15, -.1, .7)):
            self.put(color, ball(at + (dx*size, dy*size, .04*r), (r*size, r*size*.92, .2), 8, 13), "cloth", "backdrop", lambda p, n: .80 + .26*np.clip(n[:, 1]*.8 + n[:, 2]*.2, -1, 1), .05)

    def backdrop_forest(self):
        self.scene("#BFE0D6", "#F6EDBE")
        k = min(1.35, self.tall/5.6)
        self.cloud(-.5, .86, .7, "#FFFBEA")
        self.cloud(.55, .8, .6, "#FFFBEA")
        self.ridge(lambda x: .42 + .06*np.sin(x*4) + .05*np.sin(x*11 + 1), .24, "#8DBB9A", "#B7D8B0")
        for i, x in enumerate(np.linspace(-.85, .85, 8)):
            self.bush(x, .5 + .06*sin(i*2.1), .95*k*(1 + .2*cos(i*3)), .32, ("#8CBF7E", "#79B070")[i % 2])
        self.ridge(lambda x: .24 + .05*np.sin(x*3 + 1), .46, "#6DA25A", "#9CC974")
        for i, x in enumerate((-.76, -.4, .08, .46, .78)):
            self.bush(x, .36 + .07*cos(i*2.6), 1.15*k*(1 + .15*sin(i*4)), .54, ("#4F9150", "#5FA455", "#76B255")[i % 3])
        self.ridge(lambda x: .13 + .05*np.sin(x*5.2 + 2), .68, "#4C8444", "#86BC58")
        for i, x in enumerate((-.64, -.18, .32, .74)):  # red toadstools in the grass
            at = self.spot_(x, .14 + .03*sin(i*2), .78)
            self.put(CREAM_, rod(at - (0, .2*k, 0), at + (0, .12*k, 0), .09*k, .07*k, 7), "satin", "backdrop")
            self.put("#D4493B", ball(at + (0, .14*k, 0), (.26*k, .2*k, .1), 6, 11, low=-.15), "satin", "backdrop")

    def backdrop_night(self):
        self.scene("#22285A", "#7C6AA8")
        k = min(1.5, self.tall/5.6)
        # A ringed planet, a small moon and stars that glow.
        at = self.spot_(.48, .7, .16)
        self.put("#F0B988", ball(at, (.95*k, .95*k, .2), 11, 20), "satin", "backdrop", lambda p, n: 1 + .13*np.sin((p[:, 1] - at[1])*7/k + (p[:, 0] - at[0])*1.5/k))
        a = np.linspace(-.35, pi + .35, 22)
        ring = np.stack([np.cos(a)*1.65*k, -np.sin(a)*.38*k + np.cos(a)*.34*k, .06 + .13*np.sin(a)], -1) + at + (0, 0, .08)
        self.put("#F7E3BD", sweep(ring, .13*k, .045, 7, Z), "satin", "backdrop")
        at2 = self.spot_(-.6, .78, .16)
        self.put("#FFF0CB", ball(at2, (.5*k, .5*k, .14), 9, 16), "satin", "backdrop")
        for dx, dy, r in ((-.15, .12, .12), (.17, -.08, .09), (-.05, -.24, .07)):
            self.put("#E3CDA0", ball(at2 + (dx*k, dy*k, .12), (r*k, r*k, .04), 5, 9), "satin", "backdrop")
        for i in range(34):
            x, y = self.rng.uniform(-.95, .95), self.rng.uniform(.5, .97)
            p = self.spot_(x, y, .15)
            if min(np.linalg.norm((p - at)[:2])/1.8, np.linalg.norm((p - at2)[:2])/.75) < k:
                continue
            r = self.rng.uniform(.045, .085)*k
            if i % 4 == 0:  # a star with four points
                for b in range(4):
                    way = A([cos(b*pi/2), sin(b*pi/2), 0])
                    self.put("#FFF6D0", leaf(p, way, Z, r*4, r*1.5, .1), "glow", "backdrop")
            else:
                self.put("#FFF6D0", ball(p, (r, r, .04), 4, 7), "glow", "backdrop")
        self.ridge(lambda x: .36 + .13*np.exp(-((x + .3)/.2)**2) + .1*np.exp(-((x - .7)/.2)**2) + .02*np.sin(x*15), .28, "#4F4A8C", "#7F78BE")
        self.ridge(lambda x: .24 + .12*np.exp(-((x - .2)/.3)**2) + .08*np.exp(-((x + .8)/.2)**2), .44, "#3C3A78", "#6664AC")
        self.ridge(lambda x: .13 + .05*np.sin(x*4 + 1), .6, "#2C2C60", "#504F94")
        # A little dome with lit windows.
        at3 = self.spot_(-.38, .17, .66)
        self.put("#E9DDC6", ball(at3, (.62*k, .55*k, .14), 9, 16, low=-.1), "satin", "backdrop")
        for dx in (-.28, 0, .28):
            self.put("#FFCF6A", ball(at3 + (dx*k, .16*k, .12), (.09*k, .11*k, .05), 5, 8), "glow", "backdrop")

    def backdrop_snow(self):
        self.scene("#9CC7E6", "#CFCBDA")
        k = min(1.4, self.tall/5.6)
        self.put("#FFF3CF", turn([(.62*k, 0), (.62*k, .06), (.5*k, .13), (0, .17)], 26, FRONT, self.spot_(-.32, .84, .14)), "satin", "backdrop")
        self.cloud(.1, .82, .7, "#DCE6F2")
        self.cloud(.78, .9, .5, "#DCE6F2")
        peak = lambda x, at, high, wide: high*np.clip(1 - abs(x - at)/wide, 0, 1)**1.15
        self.ridge(lambda x: np.maximum.reduce([.34 + 0*x, .2 + peak(x, -.62, .5, .5), .2 + peak(x, .1, .58, .52), .2 + peak(x, .74, .46, .44)]) + .012*np.sin(x*23), .26, "#7F9AC4", "#A9BEDD", .1, "#DCE6F2", .09, .3)
        self.ridge(lambda x: np.maximum.reduce([.24 + 0*x, .1 + peak(x, -.2, .36, .4), .1 + peak(x, .46, .4, .42), .1 + peak(x, -.92, .34, .36)]) + .01*np.sin(x*19), .42, "#6C87B5", "#96AFD6", .1, "#DCE6F2", .09, .3)
        self.ridge(lambda x: .19 + .05*np.sin(x*3.4 + 1), .54, "#C4D8EC", "#DCE6F2")
        for i, (x, s) in enumerate(((-.88, 1.0), (-.7, .72), (-.34, .6), (.3, .66), (.62, 1.05), (.83, .8))):
            at = self.spot_(x, .15 + .02*sin(i*3), .66)
            s *= k
            self.put("#7A5742", rod(at - (0, .25*s, 0), at + (0, .3*s, 0), .1*s, None, 6), "satin", "backdrop")
            for j in range(4):
                y, r = .15 + j*.42, .66 - j*.145
                cone = turn([(0, y*s), (r*.9*s, (y - .03)*s), (r*s, (y + .04)*s), (r*.55*s, (y + .32)*s), (.02, (y + .68)*s)], 12)
                flat_ = (cone[0]*A([1, 1, .24]) + at, unit(cone[1]*A([1, 1, 2.2]) + 1e-9), cone[2])
                self.put("#5B9384", flat_, "cloth", "backdrop", lambda p, n: mix("#4A8376", "#F6FBFF", np.clip(n[:, 1]*2.2 - .55, 0, 1)))
        self.ridge(lambda x: .09 + .035*np.sin(x*5 + 2), .74, "#D5E5F4", "#DCE6F2")


SETS = {"plants": ("ferns", "blossoms", "succulents", "potted"), "soil": ("bark", "rust", "sand", "moss"), "backdrop": ("sunset", "forest", "night", "snow")}
HIDES = ("mushroom", "teapot", "pumpkin", "clay_pot", "stones")

if __name__ == "__main__":
    want = sys.argv[1:]  # for example hide_teapot or soil_moss_tree
    for one in HIDES:
        if not want or any(f"hide_{one}".startswith(w) for w in want):
            Hide(one)
    for kind, names in SETS.items():
        for one in names:
            for shape in STRETCH:
                if not want or any(f"{kind}_{one}_{shape}".startswith(w) for w in want):
                    Decor(kind, one, shape)
