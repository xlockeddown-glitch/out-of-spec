"""Run python tools/voxgen/homes1246.py for the tarantula homes: three shapes, each in three climates.

A home is drawn in its own round proportions and then pressed by STRETCH, which the tanks in the dome undo:
their nodes are that much longer or taller than the model. Places are in the model's own voxels: 12 by 8
inside, 11 up to the lid, the floor at FLOOR. Anything a player may choose later is a part of its own:
hide, plants, decor, substrate."""
import sys

from prop497_kit import *

STRETCH = {"ground": (1.27, 1.04, 1.16), "tree": (1.1, 1.78, 1.1), "burrow": (1.26, 1.1, 1.24)}
FLOOR = {"ground": 3.0, "tree": 3.0, "burrow": 6.0}
TOP = 11.0
RAIL, RAIL_LIT, CREAMY, OLIVE, OLIVE_DARK, SCREW = "#C67F45", "#DB9A5C", "#F3E3C3", "#8C965A", "#6C7645", "#D9A441"
SILK, EDGE = "#F4EFE4", "#DCEBE6"
# The soil's top, its cut side from the top down, its pebbles; the bark; stones; leaves.
LOOKS = {
    "desert": {"top": "#E39A58", "side": ("#DB8A4A", "#C26E3A", "#A65630"), "bits": ("#F2BE82", "#B5603A", "#8F4A30"),
               "bark": ("#B87A48", "#8E5836"), "stone": ("#C2603E", "#A84E36"), "leaf": ("#EBC46C", "#D0A04A")},
    "jungle": {"top": "#7FA845", "side": ("#7A5236", "#5E3E2A", "#483023"), "bits": ("#A07850", "#8B8272", "#3C2A20"),
               "bark": ("#A8744A", "#7A4F34"), "stone": ("#8C9488", "#727C74"), "leaf": ("#8CC152", "#5A9A40")},
    "frost": {"top": "#CBDCEB", "side": ("#B5CBE0", "#96B0CC", "#7C98BA"), "bits": ("#EEF6FB", "#8FAAC8", "#D6E6F2"),
              "bark": ("#A9B4C4", "#76839A"), "stone": ("#A7B9CF", "#8DA2BC"), "leaf": ("#F4FBFF", "#BBDCF2")},
}


def wobble(p, seed=0.0):
    """Smooth noise from -1 to 1."""
    x, y, z = p.T
    return (np.sin(1.7*x + 1.1*z + seed) + np.sin(2.3*y - 1.9*x + 2.1*seed) + np.sin(2.9*z + 1.3*y - seed)) / 3


def mix(a, b, t):
    return rgb(a) + (rgb(b) - rgb(a)) * np.clip(t, 0, 1)[:, None]


def leaf(at, way, up, long, wide, fold=.25, heart=False):
    """A folded leaf seen from both sides."""
    at, way = A(at, float), unit(A(way, float))
    side = unit(np.cross(way, A(up, float)) + 1e-9)
    up = np.cross(side, way)
    if not heart:  # four triangles: ferns have many
        rim = [at, at + way*long*.42 + side*wide/2 + up*wide*fold, at + way*long, at + way*long*.42 - side*wide/2 + up*wide*fold]
        pos = A(rim)
        nor = np.stack([up + way*-.2, up + side*-.7, up + way*.3, up + side*.7])
        idx = A([(0, 1, 2), (0, 2, 3)])
        return [(pos, unit(nor), idx), (pos - up*.012, -unit(nor), idx)]
    shape = [(.1, 0), (-.12, .55), (.12, 1), (.5, .82), (1, 0)]
    ribs = [at + way*long*t for t, _ in shape]
    pos, idx = [], []
    for s in (-1, 1):
        rim = [r + side*s*w*wide/2 + up*w*wide*fold for r, (_, w) in zip(ribs, shape)]
        k = len(pos)
        pos += rim
        idx += [(k, k+1, k+4), (k+1, k+2, k+4), (k+2, k+3, k+4)]
    pos = A(pos)
    idx = A(idx)
    nor = np.zeros_like(pos)
    for t in idx:
        n = np.cross(pos[t[1]]-pos[t[0]], pos[t[2]]-pos[t[0]])
        nor[t] += unit(n if n @ up > 0 else -n)
    nor = unit(nor + up*.6)
    return [(pos, nor, idx), (pos - up*.012, -nor, idx)]


class Home(Prop):
    def __init__(self, shape, climate):
        super().__init__(f"home_{shape}_{climate}", 1246 + 7*list(STRETCH).index(shape) + list(LOOKS).index(climate))
        self.shape, self.climate, self.look = shape, climate, LOOKS[climate]
        self.s = A(STRETCH[shape], float)
        self.x, self.z = 6*self.s[0], 4*self.s[2]
        self.top, self.floor = TOP*self.s[1], FLOOR[shape]*self.s[1]

    def at(self, x, z, up=0.0):
        """A place on the floor, in the model's voxels, `up` in round units."""
        return A([x*self.s[0], self.floor + up, z*self.s[2]], float)

    def bake(self):
        glass = [b for b in self.bits if b[0] == "glass"]  # no shade on the glass
        self.bits = [b for b in self.bits if b[0] != "glass"]
        super().bake()
        self.bits += glass
        for b in self.bits:
            b[2], b[3] = b[2] / self.s, b[3] * self.s

    # The frame

    def screw(self, at, r=.17, rot=FRONT):
        self.put(SCREW, turn([(r, 0), (r, r*.2), (r*.7, r*.75), (0, r*.9)], 8, rot, at), "metal", "frame")

    def corner(self, x, y, color, size):
        """A block that holds a corner of the frame, at the front and at the back."""
        wide, high = size
        for z in (-1, 1):
            at = A([x*(self.x + .95 - wide/2), y, z*(self.z + .95 - wide/2)], float)
            self.box(color, at, (wide + .2, high, wide + .2), .3, seg=2 if z > 0 else 1, part="frame")
        self.screw((x*(self.x + .95 - wide/2), y, self.z + 1.05))

    def frame(self):
        x, z, low, high = self.x, self.z, 1.5, self.top
        for y0, y1, color in ((.3, low, RAIL), (high, high + 1.05, RAIL)):
            y, tall = (y0+y1)/2, y1-y0
            for side in (-1, 1):
                self.box(color, (0, y, side*(z + .46)), (2*x + 1.7, tall, .9), .2, part="frame")
                self.box(color, (side*(x + .46), y, 0), (.9, tall, 2*z + 1.7), .2, part="frame")
            # A lighter line of grain along the front.
            self.box(RAIL_LIT, (0, y + tall*.16, z + .905), (2*x, .1, .04), .01, part="frame")
        for sx in (-1, 1):
            self.corner(sx, (low + .3)/2 + .08, CREAMY, (1.5, low + .1))
            self.corner(sx, high + .5, RAIL_LIT if self.shape == "ground" else CREAMY, (1.5, 1.2))
            for sz in (-1, 1):
                self.box(EDGE, (sx*(x + .12), (low + high)/2, sz*(z + .12)), (.24, high - low, .24), .08, part="glass")
                self.lathe(OLIVE_DARK, [(0, 0), (.62, 0), (.7, .15), (.7, .4)], (sx*(x - .1), 0, sz*(z - .1)), sides=10, e=0, part="frame")
        # The olive plate with the small light. Terrarium puts its own lamp over it (TankRoom.LIGHT_IN).
        wide = 2.5
        self.box(OLIVE, (-x + .62 + wide/2, .94, z + .78), (wide, 1.34, .56), .22, seg=2, part="frame")
        self.put(CREAMY, turn([(.42, 0), (.42, .06), (.36, .1), (.27, .02)], 14, FRONT, (-x + 2.3, .94, z + 1.05)), "satin", "frame")
        self.put("#2E5B58", turn([(.3, .03), (0, .03)], 12, FRONT, (-x + 2.3, .94, z + 1.05)), "satin", "frame")
        self.put("#5CE0CE", ball((-x + 2.3, .94, z + 1.07), (.27, .27, .12), 5, 12), "glow", "lamp")
        for dx in (1.35,):
            self.screw((-x + dx, .94, z + 1.05), .13)
        self.latch()

    def latch(self):
        x, y, z = (self.x - .1, self.top*.56, self.z + .42) if self.shape == "tree" else (0, self.top + .5, self.z + .92)
        big = 1.25 if self.shape == "burrow" else 1.0
        self.put(SCREW, plate(pill(1.5*big, .72*big, .24), 0, .16, .05, at=(x, y, z)), "metal", "frame")
        self.put(SCREW, rod((x - .3*big, y, z + .24), (x + .3*big, y, z + .24), .17*big, None, 7), "metal", "frame")
        for side in (-1, 1):
            self.screw((x + side*.54*big, y, z + .14), .11*big)
        ring = [(x - .3*big, y - .1, z + .26), (x - .3*big, y - .7*big, z + .28), (x, y - 1.0*big, z + .28), (x + .3*big, y - .7*big, z + .28), (x + .3*big, y - .1, z + .26)]
        self.put(SCREW, pipe(ring, .085*big, 3, 5), "metal", "frame")

    # The glass

    def pane(self, a, b, c, n, part="glass"):
        """One clear sheet, seen from outside only: a corner and its two sides."""
        a, b, c = A(a, float), A(b, float), A(c, float)
        self.put("#DDF3EE", (np.stack([a, a+b, a+b+c, a+c]), np.repeat([A(n, float)], 4, 0), A([(0, 1, 2), (0, 2, 3)])), "clear", part)

    def hole(self, at, rot=FRONT, r=.23):
        for color, far, off in (("#FBF7EC", r, .02), ("#7E9C95", r*.56, .035)):
            p = np.c_[disc(far, 8)[:, 0], np.full(8, off), disc(far, 8)[:, 1]]
            self.put(color, (p @ rot.T + A(at, float), np.tile(rot @ Y, (8, 1)), A([(0, i, i+1) for i in range(1, 7)])), "satin", "glass")

    def glass(self):
        x, z, low, high = self.x, self.z, 1.4, self.top
        tall = high - low
        self.pane((-x, low, z), (2*x, 0, 0), (0, tall, 0), Z)
        self.pane((-x, low, -z), (2*x, 0, 0), (0, tall, 0), -Z)
        self.pane((x, low, -z), (0, 0, 2*z), (0, tall, 0), X)
        self.pane((-x, low, -z), (0, 0, 2*z), (0, tall, 0), -X)
        self.pane((-x, high + .55, -z), (2*x, 0, 0), (0, 0, 2*z), Y)
        if self.shape == "ground":
            for i in range(18):
                self.hole(((i - 8.5)*x*.108, high - .55, z))
            for side in (-1, 1):
                for i in range(4):
                    self.hole((side*x, high - .55, (i - 1.5)*.9), SIDE if side > 0 else SIDE @ turned(pi, 2), .2)
            # Two sheets of the lid slide past each other.
            self.box(EDGE, (0, high + .66, 0), (.3, .14, 2*z), .05, part="glass")
            self.box(EDGE, (1.5, high + .66, z*.55), (1.1, .12, .3), .05, part="glass")
        elif self.shape == "burrow":
            for row in (-1, 0, 1):
                for i in range(10):
                    self.hole(((i - 4.5)*x*.19 + .2*row, high + .58, row*z*.52), I3, .27)
        else:
            self.door()
            for i in range(3):
                self.put(CREAMY, rod((-1.5, high + 1.02, (i - 1)*.75), (1.5, high + 1.02, (i - 1)*.75), .16, None, 6), "satin", "glass")
            self.box(CREAMY, (0, high + .78, 0), (4.1, .3, 2.9), .14, part="glass")
            for sx in (-1, 1):
                for sz in (-1, 1):
                    self.put(SCREW, ball((sx*(x - .5), high + 1.35, sz*(z - .4)), (.3, .3, .3), 5, 8), "metal", "frame")
        self.weather()

    def door(self):
        x, z, low, high = self.x - .16, self.z + .1, 1.72, self.top - .2
        for side in (-1, 1):
            self.box(RAIL_LIT, (side*x, (low + high)/2, z), (.32, high - low, .2), .07, part="glass")
            self.box(RAIL_LIT, (0, high if side > 0 else low, z), (2*x, .3, .2), .07, part="glass")
        for y in (low + (high - low)*.2, low + (high - low)*.8):
            self.put(SCREW, rod((-x - .2, y - .6, z + .26), (-x - .2, y + .6, z + .26), .17, None, 7), "metal", "frame")
            self.box(SCREW, (-x + .25, y, z + .12), (.9, .8, .12), .05, "metal", part="frame")
        for i in range(9):
            for y in (self.floor + .7, high - .6):
                self.hole(((i - 4)*x*.17, y, z - .08), r=.2)

    def weather(self):
        """Drops in the wet homes, ice along the edge in the cold ones. Both stay out of the middle."""
        x, z, high = self.x, self.z + .03, self.top
        if self.climate == "jungle":
            for _ in range(26):
                a, b = self.rng.uniform(0, 1, 2)
                side = self.rng.choice([-1, 1])
                u, v = (side*x*(1 - .16*a*a), high - .9 - b*5.5) if b > .2 else (side*x*(1 - .8*a), high - 1.0 - b*2)
                r = self.rng.uniform(.06, .13)
                self.put("#F2FFFC", ball((u, v, z), (r, r*1.25, .05), 4, 6), "satin", "glass")
        elif self.climate == "frost":
            def sprig(px, py, a, long):
                way = A([cos(a), sin(a), 0])
                for t in (0, .35, .6):
                    for turn_ in ((0,) if t == 0 else (-.95, .95)):
                        d = A([cos(a + turn_), sin(a + turn_), 0])
                        self.put("#F3FAFF", leaf(A([px, py, z]) + way*long*t, d, Z, long*(1 if t == 0 else .5 - .25*t), long*.2, .1), "satin", "glass")
            low = 1.6
            for side in (-1, 1):
                for i in range(5):
                    sprig(side*x, high - .3 - i*.95, pi/2 + side*(pi/2 + .5), (1.7 - .22*i)*self.rng.uniform(.8, 1.1))
                    sprig(side*(x - .4 - i*1.1), high, -pi/2 - side*.45, (1.6 - .22*i)*self.rng.uniform(.8, 1.1))
                for i in range(3):
                    sprig(side*(x - .2 - i*.9), low, pi/2 + side*.5, 1.1 - .2*i)

    # The ground

    def paint(self, pos, nor):
        """Level ground in its top color; a cut side darker with depth, in soft layers."""
        side = self.look["side"]
        deep = (self.floor - pos[:, 1]) / (self.floor - 1.0) + .12*wobble(pos*.9, 2)
        color = mix(side[0], side[1], deep*2)
        color = np.where(deep[:, None] > .5, mix(side[1], side[2], deep*2 - 1), color)
        flat_ = np.clip((nor[:, 1] - .5)*3, 0, 1)[:, None]
        top = rgb(self.look["top"]) * (1 + .09*wobble(pos*1.5, 5)[:, None])
        return top*flat_ + color*(1 - flat_)

    def lump(self, at, size, color, part="decor", lat=6, lon=9, sunk=.3, tint=None):
        pos, nor, idx = ball((0, 0, 0), size, lat, lon, turned(self.rng.uniform(0, 6)))
        pos = pos * (1 + .13*wobble(pos/max(size)*2.2, self.rng.uniform(0, 9)))[:, None]
        self.put(color, (pos + A(at, float) + (0, size[1]*(1 - sunk), 0), nor, idx), "satin", part, tint, .05)

    def chips(self, count, high):
        """Pebbles and bits in the cut side at the front."""
        for _ in range(count):
            x, y, r = self.rng.uniform(-.95, .95)*self.x, self.rng.uniform(1.95, high), self.rng.uniform(.09, .22)
            if self.solid(x/self.s[0], y/self.s[1]):
                self.put(self.rng.choice(self.look["bits"]), ball((x, y, self.z - .1), (r*1.5, r, .12), 4, 7, turned(self.rng.uniform(-.5, .5), 2)), "satin", "substrate")

    def fringe(self, gap=None):
        """Moss, sand or snow that hangs over the cut at the glass a little."""
        for x in np.arange(-self.x + .4, self.x - .2, .62):
            if gap is None or not gap[0] < x < gap[1]:
                r = self.rng.uniform(.3, .46)
                self.put(self.look["top"], ball((x, self.floor - .08, self.z - .3), (r*1.25, r*(.6 if self.climate == "jungle" else .34), .27), 5, 8), "satin",
                         "substrate", lambda p, n: .9 + .16*np.clip(n[:, 1], -1, 1), .05)

    def solid(self, x, y):
        return True

    def soil(self):
        xs, zs = np.linspace(-1, 1, 23)*self.x*.995, np.linspace(-1, 1, 15)*self.z*.995
        gx, gz = np.meshgrid(xs, zs)
        y = self.floor - .05 + .045*np.sin(gx*.9 + gz*.5)*np.sin(gz*1.1 - .4*gx)
        self.put(self.look["top"], flat(np.stack([gx, y, gz], -1)), "satin", "substrate", self.paint)
        self.walls(lambda line: np.full(len(line), self.floor - .05))
        self.chips(22, self.floor - .5)
        self.fringe()

    def walls(self, high, front=True):
        """The cut sides of the soil behind the glass."""
        for axis, side in ((0, 1), (1, -1), (1, 1)) if front else ((1, -1), (1, 1)):
            half, out = (self.x, self.z) if axis == 0 else (self.z, self.x)
            line = np.linspace(-1, 1, 23 if axis == 0 else 11)*half*.995
            rows = []
            for t in (0, .33, .66, 1):
                y = 1.0 + (high(line) - 1.0)*t
                off = np.full(len(line), side*out*.995)
                rows.append(np.stack([line, y, off] if axis == 0 else [off, y, line], -1))
            self.put(self.look["side"][1], flat(A(rows), (0, 0, side) if axis == 0 else (side, 0, 0)), "satin", "substrate", self.paint)

    # What stands on it

    def bark(self, grid, out, part="hide"):
        """A sheet of cork: ridged plates outside."""
        light, dark = self.look["bark"]

        def tint(pos, nor):
            return mix(dark, light, .55 + .55*wobble(pos*1.6, 3))
        pos, nor, idx = sheet(grid, False, out=out)
        self.put(light, (pos, nor, idx), "satin", part, tint)

    def ridges(self, seams, low, high, lean):
        """Upright ridges between crooked seams, each broken into rough pieces of uneven length."""
        light, dark = self.look["bark"]
        rng = self.rng
        steps = np.linspace(low, high, 13)
        cracks = [np.interp(np.arange(-40, 240)/10, steps, rng.uniform(-.16, .16, 13)) for _ in seams]

        def seam(k, y):
            return seams[k] + lean*(y - low)/(high - low) + np.interp(y, np.arange(-40, 240)/10, cracks[k])
        for k in range(len(seams) - 1):
            y, tip = low, rng.uniform(-.3, .3)
            while y < high - .4:
                end, tip2 = min(y + rng.uniform(1.1, 3.0), high + rng.uniform(-.3, .3)), rng.uniform(-.45, .45)
                if high - end < .9:
                    end = high + rng.uniform(-.3, .3)
                rim = []
                for side, t in ((0, 0), (.35, 0), (.7, 0), (1, 0), (1, .33), (1, .67), (1, 1), (.6, 1), (.3, 1), (0, 1), (0, .67), (0, .33)):
                    lift = (tip if t == 0 else tip2)*(side - .5) + (rng.uniform(-.22, .22) if side not in (0, 1) else 0)
                    at = y + (end - y)*t + (lift if t in (0, 1) else 0)
                    rim.append((seam(k, at)*(1 - side) + seam(k + 1, at)*side, at))
                rim = A(rim, float)
                mid = rim.mean(0)
                face = -.06 - rng.uniform(0, .08)
                rings = []
                for shrink, z in ((.03, face - .4), (.17, face)):
                    gap = unit(mid - rim)*shrink*A([1, 1.1])
                    rough = rng.uniform(-.07, .03, 12) if shrink > .1 else np.zeros(12)
                    rings.append(np.c_[rim + gap*(1 + rough[:, None]*4), np.full(12, z) + np.minimum(rough, 0)])
                # A groove down the middle of the face.
                rings.append(np.c_[mid + (rings[1][:, :2] - mid)*A([.45, .72]), np.full(12, face - .07) + .07*(np.arange(12) % 2)])
                pos, shade = [], []
                glow = rng.uniform(.6, 1.15)
                for r in range(2):
                    for i in range(12):
                        j = (i + 1) % 12
                        quad = (rings[r][i], rings[r][j], rings[r+1][j], rings[r+1][i])
                        pos += [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]
                        shade += [(0, .9)[r]]*2 + [(.9, .7)[r]] + [(0, .9)[r]] + [(.9, .7)[r]]*2
                heart = np.r_[mid, face - .03]
                for i in range(12):
                    pos += [rings[2][i], rings[2][(i + 1) % 12], heart]
                    shade += [.7, .7, .55]
                pos, shade = A(pos), A(shade)*glow
                nor = np.repeat(unit(np.cross(pos[1::3] - pos[::3], pos[2::3] - pos[::3]) + 1e-9), 3, 0)
                self.put(light, (pos, nor, np.arange(len(pos)).reshape(-1, 3)), "satin", "hide",
                         lambda p, _, shade=shade: mix(dark, light, shade)*(.72 + .28*np.clip(shade*2, 0, 1)[:, None]))
                y, tip = end, tip2

    def arch(self):
        """Half a round of cork at the back left, its mouth turned to the front and the right."""
        light, dark = self.look["bark"]
        frost = self.climate == "frost"
        wide, long, tall = 2.2, 1.2, 4.1  # half its width and its length, and its height
        turn_, mid = turned(-.7), self.at(-3.5, -1.85)
        rim = .8

        def at(u, a, k):
            """u from the back end (-1) to the mouth (1), a round the arch, k out from its middle."""
            bend = 1 + .05*np.sin(a*3 + 1)
            lean = .16*np.sin(a)*(u > 0)
            g = np.stack([(u + lean)*long, np.sin(a)*k*bend*(tall + .2) - .2, np.cos(a)*k*wide], -1)
            return g @ turn_.T + mid
        rows, cols = 5, 19
        u, a = np.meshgrid(np.linspace(-1, 1, rows), np.linspace(0, pi, cols), indexing="ij")
        out, inner = at(u, a, .93), at(u, a, .78)
        heart = mid + (0, .8, 0)
        self.bark(out, heart)
        pos, nor, idx = sheet(inner, False, out=heart)
        deep = "#4A3026" if not frost else "#55627A"
        self.put(dark, (pos, -nor, idx), "satin", "hide", lambda p, n: mix(deep, dark, np.clip((p - mid) @ (turn_ @ A([1, 0, 0]))/long*.5 + .4, 0, 1)))
        for end in (0, -1):  # the thick rim, pale where the cork was cut
            brim = np.stack([at(u[end], a[end], k + .025*np.sin(a[end]*17)*(k > .8)) for k in (1.0, .9, .78)])
            self.put(light, flat(brim, turn_ @ A([1 if end else -1, 0, 0])), "satin", "hide", lambda p, _: np.full(len(p), 1.16))
        # Closed at the back, so that it is dark inside.
        g = inner[0]
        self.put("#3A2620" if not frost else "#46526A", (np.r_[g, [g.mean(0)]], np.tile(turn_ @ A([1, 0, 0]), (cols+1, 1)),
                 A([(i, i+1, cols) for i in range(cols-1)])), "satin", "hide")
        # Chunky plates of bark over it, like laid bricks.
        across, around = 4, 9
        for j in range(around):
            a0, a1 = pi*j/around, pi*(j + 1)/around
            cut = np.r_[-1, np.linspace(-1, 1, across + 1)[1:-1] + (.25 if j % 2 else -.1) + self.rng.uniform(-.09, .09, across - 1), 1]
            for u0, u1 in zip(cut[:-1], cut[1:]):
                k = self.rng.uniform(.99, 1.06)
                g0, g1 = .025, .03
                low = np.stack([at(A(x), A(y), .9) for x, y in ((u0+g0, a0+g1), (u1-g0, a0+g1), (u1-g0, a1-g1), (u0+g0, a1-g1))])
                top = np.stack([at(A(x), A(y), k + self.rng.uniform(-.015, .02)) for x, y in ((u0+.08, a0+.07), (u1-.06, a0+.07), (u1-.06, a1-.07), (u0+.08, a1-.07))])
                center = low.mean(0)
                shade = light if self.rng.random() < .62 else dark
                for q in (top, *(np.stack([low[i], low[(i+1) % 4], top[(i+1) % 4], top[i]]) for i in range(4))):
                    n = unit(np.cross(q[1] - q[0], q[2] - q[0]))
                    way = q.mean(0) - center if q is not top else top.mean(0) - heart
                    order = A([(0, 1, 2), (0, 2, 3)])
                    if n @ way < 0:
                        n, order = -n, order[:, ::-1]
                    self.put(shade, (q, np.tile(n, (4, 1)), order), "satin", "hide", lambda p, m: .9 + .22*wobble(p*1.7, 2))

    def blades(self, at, count, tall, colors=None):
        """A tuft of dry grass."""
        for i in range(count):
            a, lean = self.rng.uniform(0, 2*pi), self.rng.uniform(.1, .55)
            way = A([cos(a)*lean, 1, sin(a)*lean])
            h = tall*self.rng.uniform(.6, 1)
            p = [A(at) + way*h*t + A([cos(a), 0, sin(a)])*h*.18*t*t for t in (0, .4, .75, 1)]
            self.put((colors or self.look["leaf"])[i % 2], sweep(p, [.15, .13, .09, .02], None, 3), "satin", "plants", None, .06)

    def frond(self, at, a, long, lift=1.1, droop=.9, pairs=8, wide=.34):
        """One feather of a fern. Ice grows the same way, but straight."""
        ahead = A([cos(a), 0, sin(a)])
        ts = np.linspace(0, 1, 7)
        line = A([A(at) + ahead*long*t*(.55 + .25*t) + Y*long*(lift*t - droop*.62*t*t) for t in ts])
        line = self.inside(line)
        light, dark = self.look["leaf"]
        self.put(dark, sweep(line, np.linspace(.07, .02, 7), None, 4), "satin", "plants")
        for i in range(pairs):
            t = .16 + .84*i/pairs
            p = A([np.interp(t, ts, line[:, k]) for k in range(3)])
            d = unit(A([np.interp(min(t+.1, 1), ts, line[:, k]) - np.interp(t-.1, ts, line[:, k]) for k in range(3)]))
            side = unit(np.cross(d, Y) + 1e-6)
            for s in (-1, 1):
                size = long*wide*sin(pi*(.2 + .74*t))
                self.put(light if (i + (s > 0)) % 3 else dark, leaf(p, side*s + d*.5 + Y*.12, Y, size, size*.5), "satin", "plants", None, .05)
        self.put(light, leaf(line[-1] - (line[-1]-line[-2])*.3, line[-1]-line[-2], Y, long*.2, long*.1), "satin", "plants")

    def inside(self, p, room=.25):
        half = A([self.x - room, 99, self.z - room])
        p = np.clip(p, -half, half)
        p[:, 1] = np.minimum(p[:, 1], self.top - .5)
        return p

    def fern(self, at, count, long, facing=None, spread=2.4):
        for i in range(count):
            a = (facing if facing is not None else pi/2) + (i/(max(count-1, 1)) - .5)*spread + self.rng.uniform(-.15, .15)
            if self.climate == "frost":
                self.frond(at, a, long*self.rng.uniform(.8, 1), 1.25, .15, 7, .32)
            else:
                self.frond(at, a, long*self.rng.uniform(.8, 1))

    def hearts(self, at, count, size, tall=.9):
        """A little plant with round leaves."""
        for i in range(count):
            a = 2*pi*i/count + self.rng.uniform(-.3, .3)
            tip = A(at) + A([cos(a)*size*.5, tall*self.rng.uniform(.5, 1), sin(a)*size*.5])
            self.put(self.look["leaf"][1], rod(A(at), tip, .05, .035, 4), "satin", "plants")
            self.put(self.look["leaf"][i % 2], leaf(tip, A([cos(a), -.25, sin(a)]) + Z*.4, Y + Z*.5, size, size*.95, .12, True), "satin", "plants", None, .05)

    def greenery(self, at, big=1.0, facing=pi/2):
        """What grows in this climate, at one place."""
        if self.climate == "desert":
            self.blades(at, int(20*big), 3.3*big)
        else:
            self.fern(at, 6 if big > .8 else 4, 3.9*big, facing)

    def lamp(self, x, z):
        """The warm or the cool lamp under the lid; the wet homes have a mister in its place."""
        at = A([x*self.s[0], self.top + .3, z*self.s[2]])
        if self.climate == "jungle":
            self.put(OLIVE, pipe([at, at - (0, 1.0, 0), at + (.15, -1.5, .5)], .15, 4, 7), "satin", "lamp")
            self.lathe(OLIVE, [(0, 0), (.3, .02), (.36, .4), (.2, .66), (0, .7)], at + (.2, -1.75, .75), turned(.9, 0), 10, e=0, part="lamp")
            self.put(SCREW, turn([(.37, .3), (.42, .36), (.42, .5), (.35, .55)], 10, turned(.9, 0), at + (.2, -1.75, .75)), "metal", "lamp")
            return
        self.put(OLIVE_DARK, rod(at, at - (0, .9, 0), .11, None, 6), "satin", "lamp")
        self.lathe(OLIVE, [(1.42, 0), (1.5, .1), (1.38, .3), (1.05, .66), (.5, .9), (.26, 1.05), (0, 1.07)], at - (0, 1.8, 0), sides=18, e=0, part="lamp")
        for i in range(8):
            a = 2*pi*(i + .5)/8
            self.put(SCREW, ball(at + (cos(a)*1.3, -1.42, sin(a)*1.3), (.1, .1, .1), 4, 6), "metal", "lamp")
        warm = self.climate == "desert"
        self.put("#FFD27A" if warm else "#A8E4FF", turn([(0, -.32), (.7, -.24), (1.2, 0), (1.4, .05)], 18, I3, at - (0, 1.75, 0)), "glow", "lamp")

    def cushion(self, x, z, r, h):
        self.put(self.look["leaf"][1] if self.climate == "jungle" else self.look["top"], ball(self.at(x, z, -.05), (r, h, r*.9), 7, 11, low=0), "satin",
                 "decor", None, .08)

    # The three homes

    def ground(self):
        """The corner at the back right stays free: she sulks there (TankRoom.corner)."""
        self.soil()
        self.arch()
        stone = self.look["stone"]
        self.lump(self.at(5.35, -.05), (.75, .6, .7), stone[0])
        self.lump(self.at(1.6, -3.6), (.7, .5, .5), stone[1])
        self.lump(self.at(5.35, 3.2), (.62, .42, .5), stone[1])
        self.lump(self.at(-5.3, 3.3), (.5, .34, .42), stone[0])
        if self.climate == "desert":
            self.lump(self.at(5.4, -.05, .75), (.55, .4, .5), stone[1])
        self.greenery(self.at(5.5, -3.5), 1.1, pi*.75)
        self.greenery(self.at(3.5, -3.6), .6)
        self.greenery(self.at(-5.5, -.1), .5, pi*.3)
        if self.climate == "jungle":
            self.hearts(self.at(5.1, 2.6), 5, .8)
            for spot in ((-.6, -3.4, .8, .35), (-1.4, 3.3, .6, .25), (1.6, 3.5, .5, .2), (4.2, 3.4, .6, .3)):
                self.cushion(*spot)
        else:
            self.greenery(self.at(5.3, 2.5), .42, pi*.75)
        self.lamp(2.4, -1.7)

    def tree(self):
        """The corner at the front right stays free: she sulks there (TankRoom.corner)."""
        self.soil()
        light, dark = self.look["bark"]
        # Three long plates of cork, level at the front where she sits (TankRoom.CORK_X).
        for i, (x0, x1, tall, lean) in enumerate(((-2.3, .1, .80, -.25), (0, 2.5, .93, 0), (2.4, 4.9, .76, .3))):
            rows = 9
            v = np.linspace(0, 1, rows)
            g = []
            for t in v:
                y = self.floor - .2 + t*tall*(self.top - self.floor)
                ragged = .16*sin(t*19 + i*2)
                a, b = x0*self.s[0] + ragged + lean*t, x1*self.s[0] + .7*ragged + lean*t
                front = -.38 - .1*abs(sin(t*11 + i*1.7))
                edge_ = .34 if t < 1 else .5
                back = -1.05 - .15*i
                g.append([(a, y, back), (a, y, front - edge_), (a + .3, y, front - .05), ((2*a+b)/3, y, front), ((a+2*b)/3, y, front - .03), (b - .3, y, front - .06), (b, y, front - edge_), (b, y, back)])
            g = A(g)
            g[-1, :, 1] += A([-.3, -.1, .1, .3, .05, .2, -.1, -.3])
            self.bark(g, A([(x0+x1)/2*self.s[0], self.top/2, -1.4]))
            self.put(light, (np.r_[g[-1], [g[-1].mean(0)]], np.tile(Y, (9, 1)), A([(k, (k+1) % 8, 8) for k in range(8)])), "satin", "hide", lambda p, _: np.full(len(p), 1.15))
            # Long ridges of bark over it, split across here and there; level in front, so that she sits flat on them.
            self.ridges([x*self.s[0] for x in (x0, x0 + (x1-x0)*.37, x0 + (x1-x0)*.66, x1)], self.floor - .3, self.floor + tall*(self.top - self.floor) - .1, lean)
        # A branch from the left up to the bark, behind the water dish (SpiderDish.PLACE).
        line = [self.at(-5.3, .9, .15), self.at(-4.5, .1, 1.5), self.at(-3.1, -.2, 2.9), self.at(-1.9, -.7, 5.2), self.at(-1.5, -1.3, 7.0)]
        path = smooth_path(A(line), 5)
        self.put(dark, sweep(path, np.linspace(.46, .24, len(path)), None, 7), "satin", "hide", lambda p, n: .95 + .22*wobble(p*2.2))
        self.put(dark, pipe([line[1], self.at(-4.8, -.3, 2.8), self.at(-5.0, -.7, 4.2)], .17, 4, 5), "satin", "hide")
        stone = self.look["stone"]
        self.lump(self.at(1.0, 3.4), (.7, .5, .5), stone[0])
        self.lump(self.at(5.4, .1), (.5, .4, .45), stone[1])
        self.lump(self.at(-5.35, 3.35), (.5, .4, .42), stone[1])
        if self.climate == "jungle":
            for spot in ((-5.5, 2.5, .42, .4), (-1.5, 3.4, .6, .3), (2.1, 3.5, .5, .25), (4.9, -1.6, 1.0, .7), (-4.9, -2.3, 1.1, .6)):
                self.cushion(*spot)
        self.greenery(self.at(5.1, -1.3), .95, pi*.7)
        self.greenery(self.at(-5.0, -2.2), 1.0, pi*.35)
        if self.climate != "desert":
            self.fern(self.at(.2, 3.5), 4, 1.3, pi*.5)
            self.vine()
        else:
            self.greenery(self.at(.1, 3.5), .35)
        self.lamp(4.1, 1.4)

    def vine(self):
        """Down the left side and along the top; icicle leaves in the cold."""
        x, z, high = self.x - .35, self.z - .5, self.top - .55
        line = smooth_path(A([(-x, self.floor + 3.4, z*.2), (-x + .1, self.floor + 7, z*.5), (-x, high - 1.3, z*.6), (-x + .9, high - .1, z*.55), (-1.6, high - .35, z*.4), (1.6, high, z*.3)]), 7)
        self.put(self.look["leaf"][1], sweep(line, .08, None, 4), "satin", "plants")
        for i, p in enumerate(line[1:-1:2]):
            side = 1 if i % 2 else -1
            size = self.rng.uniform(.75, 1.05)*(1.5 if self.climate == "jungle" else 1)
            way = A([.55*side + .25, -.75, .35])
            self.put(self.look["leaf"][i % 2], leaf(p, way, Z + Y*.3, size, size*(.95 if self.climate == "jungle" else .4), .12, self.climate == "jungle"), "satin", "plants", None, .06)

    # Her tunnel, open at the glass. In the model's voxels; TankRoom knows her way through it (BURROW_BED, BURROW_MOUTH, BURROW_WAY).
    UNDER = A([(-6, 6), (-3.25, 6), (-3.05, 5.85), (-2.92, 5.2), (-2.8, 4.3), (-2.55, 3.6), (-2.1, 3.1), (-1.4, 2.8), (-.6, 2.7), (.1, 2.5), (.6, 2.05), (1.1, 1.65), (2, 1.5),
               (4, 1.5), (4.9, 1.68), (5.35, 2.1), (5.6, 2.7), (5.66, 3.2)], float)
    OVER = A([(.55, 6), (.3, 5.85), (.17, 5.5), (.2, 5.0), (.42, 4.5), (.85, 4.3), (1.5, 4.5), (2.4, 4.85), (3.4, 4.95), (4.4, 4.75), (5.1, 4.3), (5.5, 3.75), (5.66, 3.2)], float)

    def fringe(self, gap=None):
        """Moss, sand or snow that hangs over the cut at the glass a little."""
        for x in np.arange(-self.x + .4, self.x - .2, .62):
            if gap is None or not gap[0] < x < gap[1]:
                r = self.rng.uniform(.3, .46)
                self.put(self.look["top"], ball((x, self.floor - .08, self.z - .3), (r*1.25, r*(.6 if self.climate == "jungle" else .34), .27), 5, 8), "satin",
                         "substrate", lambda p, n: .9 + .16*np.clip(n[:, 1], -1, 1), .05)

    def solid(self, x, y):
        if self.shape != "burrow":
            return True
        over = np.interp(x, self.OVER[2:, 0], self.OVER[2:, 1]) if x > .17 else 9
        return not np.interp(x, self.UNDER[:, 0], self.UNDER[:, 1]) - .3 < y < over + .3 or x > 5.9

    def burrow(self):
        sx, sy, sz = self.s
        front, back, deep = self.z*.995, -1.0*sz, 9
        under, over = self.UNDER * (sx, sy) * (.995, 1), self.OVER * (sx, sy) * (.995, 1)
        side_ = self.look["side"][1]
        end = self.x*.995

        def face(line, other, z=front, color=side_, tint=self.paint, part="substrate", rows=4):
            g = np.stack([np.c_[line[:, 0], line[:, 1] + (other - line[:, 1])*t, np.full(len(line), z)] for t in np.linspace(0, 1, rows)])
            pos, _, idx = sheet(g, False)
            self.put(color, (pos, np.tile(Z, (len(pos), 1)).astype(float), idx), "satin", part, tint)
        face(under, np.full(len(under), 1.0))
        # Right of the last point it is soil from top to bottom, and so is the roof over her.
        face(np.r_[over[1:], [(end, over[-1, 1])]], np.full(len(over), self.floor))
        face(A([(under[-1, 0], under[-1, 1]), (end, under[-1, 1])]), np.full(2, 1.0))

        def silk(pos, nor):
            lines = .5 + .5*np.sin(pos[:, 0]*3.1 + pos[:, 1]*2.3 + np.sin(pos[:, 2]*2))
            shade = .80 + .2*np.clip((pos[:, 2] - back)/(front - back), 0, 1)
            return mix("#DDD3C2", SILK, .35 + .65*lines) * shade[:, None]
        zs = np.linspace(back, front, deep)
        for line, up in ((under[1:], (.3, 1, 0)), (over, (0, -1, 0))):
            g = np.stack([np.c_[line, np.full(len(line), z)] for z in zs])
            # Round where the floor meets the back.
            g[0, :, 1] += .35 if up[1] > 0 else -.3
            g[1, :, 1] += .1 if up[1] > 0 else -.08
            self.put(SILK, flat(g, up), "satin", "hide", silk)
        xs = np.unique(np.r_[under[1:, 0], over[2:, 0]])
        low = np.interp(xs, under[:, 0], under[:, 1])
        high = np.where(xs < over[2, 0], self.floor, np.interp(xs, over[2:, 0], over[2:, 1]))
        face(np.c_[xs, low], high, back + .02, SILK, silk, "hide", 5)
        # A pale thick edge of silk runs round the opening at the glass.
        for line in (under[2:], over[:]):
            self.put(SILK, sweep(np.c_[line, np.full(len(line), front - .08)], .12, None, 5), "satin", "hide")
        # The surface, with the hole left open.
        cols = np.unique(np.r_[np.linspace(-end, under[1, 0], 7), np.linspace(under[1, 0], over[0, 0], 7), np.linspace(over[0, 0], end, 12)])
        rows = np.unique(np.r_[np.linspace(-front, back, 6), np.linspace(back, front, 9)])
        gx, gz = np.meshgrid(cols, rows)
        y = self.floor - .05*abs(np.sin(gx*.9 + gz*.5)*np.sin(gz*1.1 - .4*gx))*((abs(gz - back) > .1) & (gz < front - .1))
        pos, nor, idx = flat(np.stack([gx, y, gz], -1))
        mid = pos[idx].mean(1)
        hole = (mid[:, 2] > back) & (mid[:, 0] > under[1, 0]) & (mid[:, 0] < over[0, 0])
        self.put(self.look["top"], (pos, nor, idx[~hole]), "satin", "substrate", self.paint)
        self.walls(lambda line: np.full(len(line), self.floor), False)
        # A collar of web at the mouth, pinned to the ground round about.
        a, b = under[1, 0], over[0, 0]
        ring = smooth_path(A([(a, self.floor + .02, front - .2), (a, self.floor + .05, back + .6), (a + .6, self.floor + .05, back), (b - .6, self.floor + .05, back), (b, self.floor + .05, back + .6), (b, self.floor + .02, front - .2)]), 4)
        self.put(SILK, sweep(ring, .2, .11, 6, Y), "satin", "hide")
        for k in range(1, len(ring) - 1, 2):
            out = unit((ring[k] - ((a+b)/2, self.floor, 1.0)) * (1, 0, 1))
            self.put(SILK, rod(ring[k], ring[k] + out*self.rng.uniform(.5, .95) - (0, .05, 0), .05, .02, 4), "satin", "hide")
        self.chips(46, self.floor - .5)
        self.fringe((under[1, 0] - .5, over[0, 0] + .5))
        root = "#9A7350" if self.climate != "frost" else "#DDEAF5"
        for x0, y0, way, long in ((-5.2, 5.7, -1, 3.6), (-4.2, 5.8, .5, 2.3), (1.2, 1.3, 1, 2.0), (5.8, 5.6, -.2, 3.0), (-4.6, 2.6, .8, 2.0)):
            p = [(x0*sx, y0*sy, front - .05)]
            for k in range(4):
                p.append((min(max(p[-1][0] + way*.16*long + .2*sin(k*2.4), -end), end), max(p[-1][1] - long*.22, 1.7), front - .05))
            self.put(root, sweep(smooth_path(A(p), 3), np.linspace(.13, .03, 13), None, 5), "satin", "substrate")
        stone = self.look["stone"]
        self.lump(self.at(5.1, -3.2), (.9, .65, .7), stone[0])
        self.lump(self.at(-3.1, -3.3), (.8, .6, .55), stone[1])
        self.lump(self.at(3.2, -3.5), (.5, .34, .4), stone[1])
        self.greenery(self.at(-5.2, -2.8), .8, pi*.35)
        self.greenery(self.at(5.4, -2.2), .74, pi*.7)
        self.greenery(self.at(.9, -3.55), .6)
        if self.climate == "jungle":
            for spot in ((-1.6, -3.2, .9, .4), (4.2, -3.4, .7, .35), (5.4, 3.3, .6, .34), (-5.4, -.3, .6, .35), (2.3, 3.6, .5, .22)):
                self.cushion(*spot)
            self.hearts(self.at(5.3, 2.8), 4, .7, .7)
        else:
            self.greenery(self.at(5.3, 2.9), .4, pi*.75)
        self.lamp(3.4 if self.climate == "jungle" else 2.6, -2.2)

    def build(self):
        self.frame()
        self.glass()
        getattr(self, self.shape)()
        self.write(15000, room=640)


if __name__ == "__main__":
    want = sys.argv[1:] or [f"{shape}_{climate}" for shape in STRETCH for climate in LOOKS]
    for one in want:
        Home(*one.split("_")).build()
