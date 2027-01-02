"""Run python tools/voxgen/babies1248.py for the baby shelf: a rack of small clear homes, one for each young
tarantula (scripts/dome/baby_shelf.gd). Everything that stands still is one model. It is drawn in the units
of homes1246.py and made small at the end by UNIT; the shelf's middle is at x 0, its feet on y 0, its front +z."""
from homes1246 import *

UNIT = .048             # metres in one unit
COLS, ROWS = 6, 2
WIDE, HIGH, DEEP = 6.2, 5.7, 5.4   # one small home from outside
STEP_X, STEP_Y = 6.75, 7.05        # from one to the next: baby_shelf.gd has the same numbers in metres
FOOT = 1.15                        # where the lowest row's board ends
SOIL = 1.25                        # the soil's top over the board


class Shelf(Prop):
    def __init__(self):
        super().__init__("prop_baby_shelf", 1248)
        self.look, self.climate = LOOKS["jungle"], "jungle"

    fern, frond, hearts, inside = Home.fern, Home.frond, Home.hearts, lambda self, p, room=.25: p

    def bake(self):
        bare = [b for b in self.bits if b[0] != "body"]
        self.bits = [b for b in self.bits if b[0] == "body"]
        super().bake()
        self.bits += bare

    def screw(self, at, r=.17):
        self.put(SCREW, turn([(r, 0), (r, r*.3), (r*.6, r*.8), (0, r*.9)], 7, FRONT, at), "metal")

    def rack(self):
        """Boards between two olive sides, with brass screws."""
        half = COLS*STEP_X/2 + .15
        tall = FOOT + ROWS*STEP_Y - (STEP_Y - HIGH) + .1
        for side in (-1, 1):
            for z in (-DEEP/2 + .1, DEEP/2 - .5):
                self.box(OLIVE, (side*(half + .3), tall/2, z), (.62, tall, .95), .2, seg=2)
                self.put(OLIVE, ball((side*(half + .3), tall, z), (.42, .42, .5), 6, 10), "satin")
        for row in range(ROWS):
            y = FOOT + row*STEP_Y
            self.box(RAIL, (0, y - .5, 0), (2*half + 1.5, .95, DEEP + .5), .22, seg=2)
            self.box(RAIL_LIT, (0, y - .36, DEEP/2 + .25), (2*half + .9, .12, .05), .02)
            for side in (-1, 1):
                self.screw((side*(half + .3), y - .5, DEEP/2 + .25), .2)
                self.screw((side*(half + .3), y + 2.6, DEEP/2 - .03), .15)

    def cube(self, col, row):
        x, y = (col - (COLS - 1)/2)*STEP_X, FOOT + row*STEP_Y
        w, h, d = WIDE/2, HIGH, DEEP/2
        for low, high in ((.02, .8), (h - .72, h)):  # the wooden rails, low and high
            mid, tall = y + (low + high)/2, high - low
            for side in (-1, 1):
                self.box(RAIL_LIT, (x, mid, side*(d - .24)), (2*w - .3, tall, .48), .12)
                self.box(RAIL_LIT, (x + side*(w - .24), mid, 0), (.48, tall, 2*d - .3), .12)
            for sx in (-1, 1):
                for sz in (-1, 1):
                    self.box(CREAMY, (x + sx*(w - .5), mid, sz*(d - .48)), (1.06, tall + .18, 1.02), .2)
                if low > 1 or sx > 0:
                    self.screw((x + sx*(w - .5), mid, d + .03), .15)
        for sx in (-1, 1):
            for sz in (-1, 1):
                self.put(EDGE, rod((x + sx*(w - .22), y + .8, sz*(d - .22)), (x + sx*(w - .22), y + h - .7, sz*(d - .22)), .1, None, 5), "satin")
        # The olive plate and its small light.
        self.box(OLIVE, (x - w + .98, y + .5, d + .04), (1.95, 1.06, .2), .09)
        self.put("#5CE0CE", ball((x - w + 1.12, y + .52, d + .15), (.26, .26, .1), 5, 12), "glow", "lamp")
        # The latch.
        at = y + h - .36
        self.put(SCREW, plate(pill(1.15, .58, .2), 0, .12, .04, at=(x, at, d)), "metal")
        self.put(SCREW, pipe([(x - .24, at - .1, d + .17), (x - .24, at - .55, d + .2), (x, at - .78, d + .2), (x + .24, at - .55, d + .2), (x + .24, at - .1, d + .17)], .075, 2, 5), "metal")
        # The clear lid with its air holes, and the clear sides.
        for i in range(4):
            for j in (-1, 1):
                self.put("#FBF7EC", turn([(.2, 0), (.2, .05), (.12, .05)], 9, I3, (x + (i - 2)*.86, y + h - .14, j*.8)), "satin")
        def pane(a, b, c, n):
            a, b, c = A(a, float), A(b, float), A(c, float)
            self.put("#DDF3EE", (np.stack([a, a + b, a + b + c, a + c]), np.repeat([A(n, float)], 4, 0), A([(0, 1, 2), (0, 2, 3)])), "clear", "glass")
        low, tall = y + .8, h - 1.5
        pane((x - w + .2, low, d - .2), (2*w - .4, 0, 0), (0, tall, 0), Z)
        for side in (-1, 1):
            pane((x + side*(w - .2), low, side*(d - .2)), (0, 0, -side*(2*d - .4)), (0, tall, 0), X*side)
        pane((x - w + .3, y + h - .16, d - .3), (2*w - .6, 0, 0), (0, 0, -2*d + .6), Y)
        self.garden(x, y, (col + row*2) % 4)

    def garden(self, x, y, kind):
        """Soil, moss, and one thing of its own in each. The middle at the front stays free for the young one."""
        w, d, top = WIDE/2 - .3, DEEP/2 - .3, y + SOIL
        brown = self.look["side"]
        gx, gz = np.meshgrid(np.linspace(-w, w, 9) + x, np.linspace(-d, d, 7))
        crumbs = lambda p, n: mix(brown[2], brown[0], .45 + .5*wobble(p*2.6, 3))
        self.put(brown[0], flat(np.stack([gx, top + .07*np.sin(gx*3 + gz*2), gz], -1)), "satin", tint=crumbs)
        self.box(brown[1], (x, y + .75, 0), (2*w, 1.0, 2*d), .05)
        # A light back, so that even a dark young one stands out.
        self.box("#F0E2C4", (x, y + HIGH/2, -d - .08), (2*w + .1, HIGH - 1.3, .08), .02)
        for px, pz, r in ((-w + .5, d - .55, .55), (w - .5, d - .6, .6), (-w + .5, -d + .6, .6), (w - .6, -d + .6, .7)):
            for _ in range(4):
                a = self.rng.uniform(0, 6.3)
                self.put(self.look["leaf"][0], ball((x + px + cos(a)*r*.45, top + .08, pz + sin(a)*r*.4), (r*.5, r*.5, r*.45), 4, 7, low=0), "satin", vary=.1)
        side = 1 if kind % 2 else -1
        if kind in (0, 3):  # half a round of cork
            light, dark = self.look["bark"]
            a = np.linspace(-.12, pi + .12, 13)
            for r, out in ((1.35, True), (1.08, False)):
                grid = A([[(x - side*.95 + cos(t)*r*(1 + .03*sin(t*9)), top + sin(t)*r*1.12, z) for t in a] for z in (-d + .3, -.9, -.15)])
                pos, nor, idx = sheet(grid, False, out=(x - side*.95, top, -d/2))
                if not out:
                    nor, idx = -nor, idx[:, ::-1]
                self.put(light if out else dark, (pos, nor, idx), "satin", tint=(lambda p, n: mix(dark, light, .6 + .5*wobble(p*2.4, 1))) if out else None)
            rim = [(x - side*.95 + cos(t)*1.22, top + sin(t)*1.35, -.13) for t in a]
            self.put("#C99463", pipe(rim, .15, 1, 6), "satin")
        if kind == 2:  # a silk hammock
            for z in (-.95, -.55, -.15, .25):
                line = [(x + t*w*.97, top + 1.0 + 1.35*t*t, z + .1*sin(t*5)) for t in np.linspace(-1, 1, 11)]
                self.put(SILK, pipe(line, .09, 1, 4), "satin")
            grid = A([[(x + t*w*.95, top + 1.0 + 1.35*t*t, z) for t in np.linspace(-1, 1, 13)] for z in (-.95, .25)])
            pos, nor, idx = flat(grid)
            self.put(SILK, (pos, nor, idx), "satin")
            self.put(SILK, (pos - (0, .03, 0), -nor, idx[:, ::-1]), "satin")
        self.sprig(A([x + side*(w - .55), top, -d + .7]), 2.5 if kind != 2 else 1.7)
        if kind == 1:
            self.sprig(A([x - side*(w - .6), top, -d + .7]), 2.9)

    def sprig(self, at, tall):
        """A stem with round leaves in pairs."""
        self.put(self.look["leaf"][1], rod(at, at + (0, tall, 0), .07, .04, 5), "satin")
        for i in range(4):
            for side in (-1, 1):
                self.put(self.look["leaf"][i % 2], leaf(at + (0, tall*(.3 + .2*i), 0), unit(A([side, .45, .35])), Y + Z*.8, 1.05 - .14*i, .72 - .08*i, .12, True), "satin", vary=.05)
        self.put(self.look["leaf"][0], leaf(at + (0, tall, 0), A([.1, 1, .2]), Z, .7, .5, .12, True), "satin")

    def build(self):
        self.rack()
        for row in range(ROWS):
            for col in range(COLS):
                self.cube(col, row)
        for b in self.bits:
            b[2] = b[2]*UNIT
        self.write(40000, room=2200)


if __name__ == "__main__":
    Shelf().build()
