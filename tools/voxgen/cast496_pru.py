"""Pru Glossop: a short, round layout artist with her arms full of posters and a long ruler on her back."""
from cast_sculpt import *

SKIN, WARM, HAIR, HAIR_LIT = "#A35B33", "#C9493A", "#2C1A30", "#4B3152"
SUIT, SUIT_DARK, SUIT_LIT, CREAM = "#87A184", "#55705A", "#98B193", "#F0DFBC"
SCARF, SCARF_DARK, LEATHER, LEATHER_LIT, BRASS = "#B3206A", "#7E1349", "#7A4526", "#B9793F", "#E2AE3C"
BOOT, SOLE, WELT, LACE = "#6C2453", "#8C4274", "#A85C8C", "#F5C62C"
WOOD, WOOD_DARK, WOOD_LIT, MARK = "#DFA05A", "#B87638", "#EDB876", "#4A2A1A"
PAPER, PAPER_DARK, PINK, TEAL, YELLOW, STAR = "#FFF8EA", "#CDBFAE", "#C9216F", "#137C88", "#F7C52B", "#FFF0B8"

pru = Person("pru", {"torso": (0, .47, 0), "head": (0, .955, 0), "arm_l": (-.225, .875, 0), "arm_r": (.225, .875, 0),
                     "leg_l": (-.165, .43, 0), "leg_r": (.165, .43, 0)})


# ---------------------------------------------------------------- the head

SKULL = blend(.09, egg((0, 1.205, .01), (.190, .180, .17)), egg((-.092, 1.112, -.045), (.108, .100, .108)),
              egg((.092, 1.112, -.045), (.108, .100, .108)), egg((0, 1.058, -.050), (.090, .068, .092)))
MASS = blend(.05, egg((0, 1.265, .035), (.235, .180, .205)), egg((.165, 1.13, .055), (.115, .165, .135)), egg((-.165, 1.13, .055), (.115, .165, .135)),
             egg((0, 1.10, .125), (.190, .170, .115)))


def head():
    nose = blend(.012, egg((0, 1.152, -.186), (.029, .023, .026)), egg((.021, 1.146, -.172), (.016, .013, .016)), egg((-.021, 1.146, -.172), (.016, .013, .016)))
    face = blend(.016, SKULL, nose)
    neck = limb([(0, .9, .02), (0, 1.05, .015)], [.080, .076])
    front = Face.on(SKULL, (0, 1.18, 0))

    def glow(p, n):
        base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
        d = np.minimum(np.linalg.norm((p - A([.116, 1.112, -.13])) / [.056, .036, .1], axis=1),
                       np.linalg.norm((p - A([-.116, 1.112, -.13])) / [.056, .036, .1], axis=1))
        k = np.maximum(np.exp(-d**4) * .62, .50 * np.exp(-(np.linalg.norm((p - A([0, 1.155, -.205])) / .026, axis=1))**4))
        return base + (warm - base) * k[:, None]
    pru.add("head", SKIN, skin(blend(.03, face, neck), (-.27, .86, -.25), (.27, 1.42, .23), .0095, 1420), "skin", glow)
    for s in (-1, 1):
        ear = blend(.01, egg((s * .200, 1.142, -.030), (.022, .044, .030), yaw(s * .5)), egg((s * .205, 1.108, -.034), (.014, .016, .016)))
        ear = cut(.008, ear, egg((s * .222, 1.147, -.052), (.012, .024, .014)))
        pru.add("head", SKIN, skin(ear, (s * .2 - .06, 1.07, -.09), (s * .2 + .06, 1.21, .03), .0065, 130), "skin")
        pru.add("head", BRASS, skin(ball((s * .214, 1.072, -.048), .0225), (s * .214 - .04, 1.03, -.09), (s * .214 + .04, 1.11, -.01), .009, 90), "metal")

    # Wide eyes that look off to the side, and brows pinched up in the middle.
    Eyes(pru, front, .074, .012, .043, .051, iris="#4B2517", ink="#170B0A", lash="#1C0F18", lashes=3, look=(-.010, .006), big=.86, pupil=.72)
    for s in (-1, 1):
        brow(pru, front, HAIR, [(s * .024, .104), (s * .050, .101), (s * .086, .084), (s * .117, .058)], .0112)
        pru.add("head", "#7E3F25", front.line([(s * .015, .094), (s * .012, .108), (s * .015, .121)], A([.0008, .0026, .0008]), .0004, 5), "skin")

    # The mouth: a wobbly grimace, one end higher than the other, with a row of teeth.
    t = np.linspace(0, 1, 13)
    w = .050
    top = np.c_[-w + 2 * w * t, -.076 + .013 * np.sin(pi * t) + .005 * np.sin(2 * pi * t) + .004 * (1 - 2 * t)]
    low = np.c_[w - 2 * w * t, -.081 - .020 * np.sin(pi * t)**.8 + .005 * np.sin(2 * pi * t)]
    grin = np.vstack([top, low[1:-1]])
    middle = A([0, -.084])
    pru.add("head", "#4A1716", front.inlay(grin, .0025, .06, middle=middle), "satin")
    pru.add("head", "#FFF9EC", front.inlay(middle + (grin - middle) * [.90, .74], .0062, .10, middle=middle, bulge=.002), "gloss")
    for x in (-.022, .001, .023):
        pru.add("head", "#D8C4B0", front.line([(x, -.0725), (x, -.082), (x, -.0935)], .0007, .0084, 4), "satin")
    pru.add("head", "#74301F", front.line(closed(grin), .0040, .001, 6), "skin")
    pru.add("head", "#7E3F25", front.line([(-.017, -.121), (0, -.125), (.017, -.121)], A([.0008, .0030, .0008]), .0006, 5), "skin")


def hair():
    window = blend(.05, egg((0, 1.150, -.20), (.176, .165, .17)), egg((-.03, 1.215, -.21), (.125, .10, .13)))
    mass = cut(.022, MASS, window)
    wave = lambda p: mass(p) + .006 * np.sin(p[:, 1] * 62 + 2.2 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 3)) * (p[:, 1] < 1.33) - .004
    pru.add("head", HAIR, skin(wave, (-.33, .90, -.24), (.33, 1.50, .30), .0125, 500), "satin")
    out = lambda points, size, **k: pru.add("head", k.pop("color", HAIR), lock(points, size, k.pop("flat", .62), 3, 6, k.pop("normal", -Z), belly=k.pop("belly", .4), groove=.07, **k), "satin")
    # From the parting two great sweeps fall over the temples and flick out at the ends.
    out([(.055, 1.405, -.115), (-.030, 1.408, -.175), (-.110, 1.355, -.190), (-.172, 1.275, -.165), (-.215, 1.190, -.120), (-.262, 1.130, -.105)], .046, color=HAIR_LIT)
    out([(.050, 1.430, -.070), (-.050, 1.440, -.120), (-.150, 1.385, -.135), (-.215, 1.290, -.110), (-.255, 1.180, -.070), (-.315, 1.120, -.060)], .050)
    out([(.045, 1.375, -.150), (-.012, 1.375, -.198), (-.066, 1.335, -.206), (-.112, 1.292, -.196), (-.150, 1.272, -.172)], .030)
    out([(.060, 1.405, -.115), (.110, 1.385, -.160), (.160, 1.325, -.160), (.192, 1.250, -.132), (.232, 1.190, -.115), (.268, 1.172, -.115)], .042, color=HAIR_LIT)
    out([(.055, 1.430, -.070), (.135, 1.420, -.095), (.205, 1.340, -.095), (.240, 1.235, -.070), (.275, 1.150, -.055), (.328, 1.125, -.050)], .046)
    # One loose curl stands up at the crown.
    out([(.050, 1.42, -.06), (.078, 1.485, -.070), (.050, 1.522, -.075), (.012, 1.512, -.075)], .019, tip=.12)
    for s in (-1, 1):
        out([(s * .230, 1.20, -.030), (s * .278, 1.110, -.025), (s * .262, 1.015, -.030), (s * .212, .985, -.060), (s * .196, 1.010, -.085)], .046, normal=X * s, tip=.2)
        out([(s * .235, 1.23, .050), (s * .290, 1.115, .055), (s * .285, 1.005, .050), (s * .320, .955, .045)], .052, normal=X * s, color=HAIR_LIT)
        out([(s * .200, 1.24, .130), (s * .245, 1.105, .150), (s * .225, .995, .150), (s * .262, .945, .160)], .052, normal=X * s)
        out([(s * .06 + .04, 1.40, .02), (s * .165, 1.375, .105), (s * .212, 1.22, .165), (s * .185, 1.06, .185), (s * .212, .955, .205)], .056, normal=Z + X * s * .8)
    for i, (x, dx) in enumerate(((-.130, -.03), (-.045, -.035), (.045, .03), (.130, .035))):
        out([(x * .25 + .04, 1.405, .0), (x * .7 + .01, 1.385, .165), (x, 1.21, .240), (x * 1.05, 1.03, .212), (x * 1.1 + dx, .955, .232)], .056, normal=Z, color=HAIR_LIT if i % 2 else HAIR)
    # A pencil behind each ear.
    pencil((.180, 1.212, -.085), (.352, 1.292, -.175), False)
    pencil((-.180, 1.212, -.085), (-.352, 1.300, -.175), True)


def pencil(a, b, lead):
    a, b = A(a, float), A(b, float)
    way = unit(b - a)
    body = b - way * (.052 if lead else .040)

    def rod(p, q, r0, r1, color, finish="satin"):
        pru.add("head", color, sweep(np.stack([p, (p + q) / 2, q]), A([r0, (r0 + r1) / 2, r1]), None, 6, Y), finish)
    rod(a, body, .0165, .0165, YELLOW)
    if lead:
        rod(body, body + way * .036, .0165, .0065, "#F2CF9C")
        rod(body + way * .034, b, .0070, .0015, "#3A2430")
    else:
        rod(body, body + way * .018, .0180, .0180, "#C9C2B8", "metal")
        rod(body + way * .018, b, .0165, .0140, "#F08A92")


# ---------------------------------------------------------------- the jumpsuit

BODY = blend(.07, egg((0, .650, -.005), (.252, .180, .198)), egg((0, .80, .0), (.208, .145, .150)), limb([(-.160, .845, .01), (.160, .845, .01)], [.066, .066]))
SEAT = blend(.06, BODY, egg((0, .52, .0), (.240, .13, .185)))


def smear(part, face, color, at, size, turn_by=0.0):
    """A wiped dab of paint: ragged at both ends where the brush ran dry, and two drops beside it."""
    c, k = A(at, float), size * 1.25
    edge = [(-.95, .30), (-.55, .50), (.10, .46), (.55, .62), (1.10, .52), (.72, .30), (1.25, .16), (.74, -.02), (1.02, -.24), (.50, -.30),
            (.62, -.56), (-.05, -.44), (-.60, -.58), (-.48, -.28), (-1.10, -.30), (-.72, -.06), (-1.28, .06)]
    pru.add(part, color, face.inlay(tilted(poly(A(edge) * k, .10 * k, 1), c, turn_by), .0022, .06, (0, .6), middle=c, sink=.001), "satin")
    for x, y, w in ((1.35, -.45, .13), (-1.05, .72, .11)):
        q = tilted([(x * k, y * k)], c, turn_by)[0]
        pru.add(part, color, face.dot(*q, w * k, .0022, sides=6), "satin")


def torso():
    cloth_ = creased(SEAT, [((s * .25, .70, -.08), (s * .12, .60, -.21), .020, .007) for s in (-1, 1)]
                     + [((s * .23, .78, .06), (s * .10, .68, .20), .022, .008) for s in (-1, 1)]
                     + [((s * .23, .66, .08), (s * .08, .60, .20), .018, -.006) for s in (-1, 1)] + [((0, .43, .17), (0, .56, .20), .012, -.006)])
    pru.add("torso", SUIT, skin(cloth_, (-.31, .36, -.26), (.31, .98, .26), .0105, 860))
    front, back = Face.on(SEAT, (0, .72, 0)), Face.on(SEAT, (0, .72, 0), yaw(pi))
    pru.add("torso", SUIT_DARK, back.stitches([(-.175, .085), (0, .068), (.175, .085)], .0021, .3, .018, .001))
    for s in (-1, 1):
        side = Face.on(SEAT, (0, .72, 0), yaw(-s * pi / 2))
        pru.add("torso", SUIT_DARK, side.stitches([(.012, .02), (.012, -.12), (.016, -.23)], .0021, .3, .018, .001))
        pocket = tilted(poly([(-.045, -.050), (.045, -.050), (.047, .040), (-.047, .040)], .012, 3), (s * .115, -.185))
        pru.add("torso", SUIT, back.inlay(pocket, .010, .10, (0, .5, .8)))
        pru.add("torso", SUIT_DARK, back.stitches(closed(A([s * .115, -.19]) + (pocket - A([s * .115, -.19])) * .84), .0020, .3, .016, .0105))
    smear("torso", front, PINK, (.165, -.115), .034, .5)
    smear("torso", front, YELLOW, (-.170, -.150), .030, -.3)
    smear("torso", back, PINK, (.135, -.035), .032, .3)
    straps()


def strap(center, rot, wide, thick=.0075, up=.013):
    p, out = ring_on(grow(SEAT, up), center, rot, 33)
    pru.add("torso", LEATHER, loop(p, wide, thick, 4, out), "satin")
    for k in (-1, 1):
        q, away = ring_on(grow(SEAT, up + thick * .7), A(center) + rot @ Y * wide * .68 * k, rot, 33)
        for i in range(0, 32, 2):
            pru.add("torso", LEATHER_LIT, thread(np.stack([q[i] * .8 + q[i + 1] * .2, (q[i] + q[i + 1]) / 2, q[i] * .2 + q[i + 1] * .8]), away[[i, i, i + 1]], .0021), "satin")


SLANT = spin(.64)


def straps():
    strap((0, .770, 0), SLANT, .030)
    strap((0, .560, 0), np.eye(3), .029)
    side = Face.on(grow(SEAT, .021), (0, .560, 0), yaw(.62))
    buckle(pru, "torso", BRASS, side.frame(0, 0), .054, .072, .0062)
    # Two loops and a back plate hold the ruler.
    for v in (-.235, .045):
        w, t = RULER_WIDE / 2 + .010, RULER_THICK / 2 + .009
        o = closed(poly([(-w, -t), (w, -t), (w, t), (-w, t)], .010, 3))
        ring = np.c_[o[:, 0], np.full(len(o), v), o[:, 1]]
        out = unit(np.c_[o[:, 0] / w**3, np.zeros(len(o)), o[:, 1] / t**3])
        pru.add("torso", LEATHER, loop(ruled(ring), .026, .006, 6, out @ RULER_ROT.T), "satin")
        at, rot = ruled(A([[0, v, t + .004]]))[0], RULER_ROT @ yaw(pi)
        buckle(pru, "torso", BRASS, (at, rot), .046, .060, .0055)
        rest = limb([ruled(A([[0, v, -.01]]))[0], ruled(A([[0, v, -.085]]))[0]], [.034, .040])
        c = ruled(A([[0, v, -.045]]))[0]
        pru.add("torso", LEATHER, skin(rest, c - .1, c + .1, .012, 130), "satin")


# ---------------------------------------------------------------- the ruler: Kerning

RULER_LONG, RULER_WIDE, RULER_THICK = 1.14, .122, .030
RULER_AT, RULER_ROT = A([.062, .925, .278]), pitch(.075) @ spin(-.52)


def ruled(p):
    return p @ RULER_ROT.T + RULER_AT


def ruler():
    part = "torso__Kerning"
    h, w, t = RULER_LONG / 2, RULER_WIDE / 2, RULER_THICK / 2
    hole = limb([(0, h - .058, -1), (0, h - .058, 1)], .017)
    plank = cut(.003, block((0, 0, 0), (w, h, t), .0095), hole)

    def grain(p, n):
        q = (p - RULER_AT) @ RULER_ROT
        k = .5 + .5 * np.sin(q[:, 0] * 170 + 2.5 * np.sin(q[:, 1] * 9) + 1.2 * np.sin(q[:, 1] * 23))
        base, dark = A(hex_rgb(WOOD_LIT)) / 255, A(hex_rgb(WOOD_DARK)) / 255
        return base + (dark - base) * (.18 + .34 * k + .5 * (np.abs(q[:, 0]) > w - .008))[:, None]
    # A plain bar of boards: rows close enough together to carry the grain.
    x = np.r_[-w, np.linspace(-w + .007, w - .007, 9), w]
    y = np.linspace(-h, h, 14)
    for side in (-1, 1):
        g = np.stack([np.c_[x, np.full(len(x), k), np.where(np.abs(x) > w - .001, t - .006, t) * side] for k in y])
        g[[0, -1], :, 2] = side * (t - .006)
        pos, nor, idx = sheet(ruled(g), False)
        if nor.mean(0) @ (RULER_ROT @ Z) * side < 0:
            nor = -nor
        pru.add(part, WOOD, (pos, nor, idx), "satin", grain)
    rim = closed(poly([(-w, -h), (w, -h), (w, h), (-w, h)], .012, 3))
    out = unit(np.c_[rim[:, 0] / w**5, rim[:, 1] / h**5, np.zeros(len(rim))])
    pru.add(part, WOOD_DARK, loop(ruled(np.c_[rim, np.zeros(len(rim))]), t - .001, .005, 6, np.cross(out, Z) @ RULER_ROT.T), "satin")
    for side in (-1, 1):
        a = np.linspace(0, 2 * pi, 15)
        ring = np.c_[.0165 * np.cos(a), h - .056 + .0165 * np.sin(a), np.full(15, side * (t + .001))]
        pru.add(part, BRASS, loop(ruled(ring), .0050, .0035, 5, RULER_ROT @ Z), "metal")
        disc = [np.c_[k * np.cos(a[:-1]), h - .056 + k * np.sin(a[:-1]), np.full(14, side * (t + .0008))] for k in (0, .016)]
        pru.add(part, "#3A2118", sheet(ruled(A(disc)), True, RULER_ROT @ Z * side, RULER_ROT @ Z * side, RULER_AT), "satin")
        for i in range(25):
            y0 = -h + .040 + i * (RULER_LONG - .165) / 24
            long = .052 if i % 4 == 0 else .034 if i % 2 == 0 else .022
            line = np.c_[np.linspace(-w + .008, -w + .008 + long, 2), np.full(2, y0), np.full(2, side * t)]
            pru.add(part, MARK, sweep(ruled(line), .0036 if i % 4 == 0 else .0027, .0016, 4, RULER_ROT @ Z), "satin")


# ---------------------------------------------------------------- the posters

ROLL_WAY = unit(A([-.40, 1, .02]))
ROLL_SIDE = unit(np.cross(ROLL_WAY, Z) * -1)  # to her right as she looks at the world
ROLL_OUT = np.cross(ROLL_WAY, ROLL_SIDE)
if ROLL_OUT[2] > 0:
    ROLL_OUT = -ROLL_OUT


class Roll:
    """One rolled poster, print outward: `at` a point halfway along it."""

    def __init__(self, at, r, long, color, spin_by=0.0):
        self.c, self.r, self.h, self.turn = A(at, float), r, long / 2, spin_by
        self.face = Face.over(self.where)
        if self.face.at(0, 0)[1][0] @ ROLL_OUT < 0:
            self.face = Face(lambda u, v, f=self.face.find: (f(u, v)[0], -f(u, v)[1]))
        n = 20
        x = np.linspace(-pi, pi, n + 1)[:-1] * r
        ends = [(-self.h, .0), (-self.h, 1.0), (self.h, 1.0), (self.h, .0)]
        grid = []
        for y, k in ends:
            p = self.where(x, np.full(n, y))
            grid.append(self.c + ROLL_WAY * y * (1 if k else .955) + (p - self.c - ROLL_WAY * y) * (k if k else .80))
        pru.add("torso__Posters", PAPER, self.wall(grid[1], grid[2]), "satin")
        for y, s in ((self.h, 1), (-self.h, -1)):
            self.end(y, s, n)
        # The printed picture stops short of the paper's edges.
        k = np.linspace(-pi * .93, pi * .93, 19) * r
        rows = [np.full(19, y) for y in np.linspace(-self.h + .020, self.h - .020, 3)]
        g = []
        for y in rows:
            p, m = self.face.at(k, y)
            g.append(p + m * .0016)
        pos, nor, idx = sheet(A(g), False)
        if nor[len(nor) // 2] @ (pos[len(pos) // 2] - self.c) < 0:
            nor = -nor
        pru.add("torso__Posters", color, (pos, nor, idx), "satin")

    def where(self, x, y):
        a = (np.asarray(x) / self.r + self.turn)[..., None]
        return self.c + np.asarray(y)[..., None] * ROLL_WAY + self.r * (np.cos(a) * ROLL_OUT + np.sin(a) * ROLL_SIDE)

    def wall(self, a, b):
        g = A([a, b])
        nor = unit(g - (self.c + ((g - self.c) @ ROLL_WAY)[..., None] * ROLL_WAY))
        return rings(g, nor)

    def end(self, y, s, n):
        """The end of the roll: a paper spiral winding into a dark middle."""
        c = self.c + ROLL_WAY * y
        t = np.linspace(0, 1, 21)
        a = t * 2.1 * 2 * pi
        r = self.r * (1 - .80 * t)
        p = c + (r * np.cos(a))[:, None] * ROLL_OUT + (r * np.sin(a))[:, None] * ROLL_SIDE
        pru.add("torso__Posters", PAPER, sweep(p, .0056, .0062, 4, ROLL_WAY), "satin")
        b = np.linspace(0, 2 * pi, n, endpoint=False)
        disc = [c - ROLL_WAY * s * .004 + k * self.r * (np.outer(np.cos(b), ROLL_OUT) + np.outer(np.sin(b), ROLL_SIDE)) for k in (0, 1)]
        pru.add("torso__Posters", "#8F7F86", sheet(A(disc), True, ROLL_WAY * s, ROLL_WAY * s, self.c), "satin")

    def put(self, color, outline, lift=.0050, **k):
        pru.add("torso__Posters", color, self.face.inlay(outline, lift, .10, k.pop("rows", (0, .5)), sink=0, **k), "satin")

    def stroke(self, color, path, r, lift=.003, depth=.003):
        pru.add("torso__Posters", color, self.face.line(path, r, lift, 4, depth), "satin")

    def star(self, at, size, points=8):
        a = np.arange(points * 2) * pi / points + pi / 2
        k = np.where(np.arange(points * 2) % 2 == 0, np.where(np.arange(points * 2) % 4 == 0, 1.0, .76), .40)
        self.put(STAR, A(at) + np.c_[np.cos(a), np.sin(a)] * (k * size)[:, None], .0045)

    def planet(self, at, size):
        self.put(YELLOW, oval(at, size, size, 18), .0065, bulge=.002)
        a = np.linspace(pi * .80, 2.20 * pi, 21)
        ring = tilted(np.c_[1.62 * size * np.cos(a), .46 * size * np.sin(a)], at, .42)
        self.stroke(YELLOW, ring, size * .13, .010)
        shade = np.c_[1.36 * size * np.cos(a[3:-3]), .30 * size * np.sin(a[3:-3])]
        self.stroke(TEAL, tilted(shade, at, .42), size * .055, .0098, .0022)

    def waves(self, y0, y1, count, color, half):
        for y in np.linspace(y0, y1, count):
            x = np.linspace(-half, half, 13)
            self.stroke(color, np.c_[x, y + .010 * np.sin(x * 74)], .0080, .0030)


def posters():
    c = A([-.030, .755, -.258])
    big = Roll(c + ROLL_OUT * .012, .070, .53, PINK)
    big.star((.004, .120), .062)
    big.star((.0, -.150), .050)
    for x, y in ((-.052, .205), (.050, .030), (-.050, .015), (.060, .215), (-.050, -.215)):
        big.put(STAR, oval((x, y), .008, .008, 7), .0045, rows=(0,))
    left = Roll(c - ROLL_SIDE * -.128 + ROLL_WAY * -.030 - ROLL_OUT * .010, .060, .47, TEAL, .25)
    left.planet((-.004, .060), .034)
    left.waves(-.090, -.185, 3, YELLOW, .095)
    for x, y in ((-.045, .155), (.040, .150), (.050, .0), (-.050, -.01)):
        left.put(STAR, oval((x, y), .007, .007, 7), .0045, rows=(0,))
    right = Roll(c - ROLL_SIDE * .122 + ROLL_WAY * .035 - ROLL_OUT * .016, .054, .45, YELLOW, -.25)
    right.waves(-.170, .175, 7, TEAL, .10)


# ---------------------------------------------------------------- arms round the posters

def arm(s):
    part = "arm_r" if s > 0 else "arm_l"
    a = A([s * .222, .862, .0])
    if s > 0:
        b, c = A([.352, .690, -.115]), A([.190, .604, -.322])
        grip = spin(-.20) @ yaw(-.26) @ np.column_stack([-Z, X, -Y]) 
        size, curl = 1.34, (.20, .22, .25, .30)
    else:
        b, c = A([-.365, .735, -.125]), A([-.275, .880, -.318])
        grip = spin(-.26) @ yaw(.26) @ np.column_stack([Z, -X, -Y])
        size, curl = 1.34, (.22, .24, .28, .34)
    palm = hand(size, curl, .35, .07, s, 1.12)
    bare = blend(.03, limb([b, b + (c - b) * .45, c], [.066, .066, .045]), moved(palm, c, grip))
    pts = np.stack([b, c, c + grip @ A([0, -.15 * size, 0])])
    pru.add(part, SKIN, skin(bare, pts.min(0) - .105, pts.max(0) + .105, .0068, 860), "skin")
    sleeve = limb([a, a + (b - a) * .55, b], [.088, .094, .086])
    m = a + (b - a) * .5
    sleeve = creased(sleeve, [(m + [-.09 * s, .03, -.05], m + [s * .07, .05, -.07], .017, .009), (m + [-.07 * s, -.05, -.07], m + [s * .08, -.02, -.07], .015, .008),
                              (m + [s * .02, .00, .09], m + [s * .09, .05, .05], .017, .008)])
    pru.add(part, SUIT, skin(sleeve, np.minimum(a, b) - .11, np.maximum(a, b) + .11, .0105, 420))
    way = c - b
    cuffed(pru, part, CREAM, b + unit(way) * .030, way, .079, .074, .020, wobble=.0035, seed=int(3 + s))
    outer = Face.on(sleeve, m, yaw(-s * .75), .25)
    smear(part, outer, PINK, (s * .012, .050), .034, .5 * s)


# ---------------------------------------------------------------- the scarf

def scarf():
    a = np.linspace(0, 2 * pi, 27)
    for y, r, thick, lean, shift in ((.935, .132, .044, .10, 0.), (.978, .118, .040, -.12, .9)):
        wob = 1 + .035 * np.sin(a * 3 + shift)
        p = np.c_[r * wob * np.cos(a), y + lean * .3 * np.cos(a) + .008 * np.sin(a * 2 + shift) + .012 * np.sin(a), r * wob * np.sin(a) * .98 + .008]
        pos, nor, idx = loop(p, thick * (1 + .08 * np.sin(a * 5 + shift)), thick * .80, 8)
        k = np.arange(len(pos)) % 8
        pru.add("torso", SCARF, (pos, nor, idx), "cloth", lambda q, m, k=k: np.where(k % 4 == 2, .80, 1.0))
        fold = np.c_[p[:, 0] * 1.30, p[:, 1] + .012 * np.sin(a * 4 + shift), (p[:, 2] - .008) * 1.30 + .008]
        pru.add("torso", SCARF_DARK, loop(fold, .0045, .004, 4), "cloth")
    # The long end goes over her right shoulder and stands off behind the arm.
    path = smooth_path([(.105, .985, -.055), (.215, .985, .035), (.330, .905, .105), (.420, .785, .135), (.510, .690, .130), (.590, .640, .105)], 4)
    t = np.linspace(0, 1, len(path))
    across = unit(np.stack([-.55 * np.ones(len(t)), -.55 - .3 * t, .30 - .6 * t], 1))
    wide = np.interp(t, [0, .25, 1], [.050, .066, .098])
    k = np.linspace(-1, 1, 7)
    ripple = .012 * np.sin(k * 5 + 1)
    face_n = unit(np.cross(np.gradient(path, axis=0), across))
    grid = path[:, None] + across[:, None] * (k[None, :] * wide[:, None])[..., None] + face_n[:, None] * (ripple[None, :] * (.4 + t[:, None]))[..., None]
    pru.add("torso", SCARF, cloth(grid, .017), "cloth")
    for row in (-3, -5):
        pru.add("torso", "#E0589A", sweep(grid[row], .0045, .0115, 5, face_n[row]), "cloth")
    ahead = unit(path[-1] - path[-2])
    for i, j in enumerate(np.linspace(0, 6, 7)):
        root = grid[-1][int(j)]
        tip = root + ahead * .060 + A([.0, -.024 - .010 * (i % 2), .006 * (i % 3 - 1)])
        pru.add("torso", SCARF if i % 2 else SCARF_DARK, sweep(np.stack([root - ahead * .008, (root + tip) / 2 + ahead * .010, tip]), A([.0105, .0125, .0065]), None, 6, Z), "cloth")


# ---------------------------------------------------------------- legs and boots

def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    x = s * .180
    cloth_ = blend(.05, limb([(s * .120, .415, 0), (s * .155, .34, -.004), (x, .278, -.004)], [.128, .136, .124]), egg((x, .268, -.002), (.138, .052, .134)))
    cloth_ = keep(.012, cloth_, lambda p: .240 - p[:, 1])
    cloth_ = creased(cloth_, [((x - .12, .285, -.09), (x + .13, .272, -.08), .016, -.010), ((x - .12, .32, -.08), (x + .02, .30, -.14), .015, .009),
                              ((x + .12, .33, -.07), (x + .01, .31, -.14), .015, .008), ((x - .1, .285, .09), (x + .1, .30, .1), .018, -.010),
                              ((s * .05, .40, -.12), (s * .16, .36, -.15), .016, .007)])
    lo, hi = (min(0, s) * .35 - .02, .15, -.19), (max(0, s) * .35 + .02, .58, .19)
    pru.add(part, SUIT, skin(cloth_, lo, hi, .0120, 460))
    front = Face.on(cloth_, (s * .165, .34, 0))
    if s > 0:
        side = Face.on(cloth_, (.18, .345, 0), yaw(-.95))
        box = poly([(-.062, -.066), (.062, -.066), (.060, .045), (-.060, .045)], .012, 3)
        pru.add(part, SUIT_LIT, side.inlay(box, .022, .10, (0, .5, .8)))
        pru.add(part, SUIT_DARK, side.stitches(closed(box * .84), .0022, .3, .017, .0225))
        flap = poly([(-.069, .012), (0, .000), (.069, .012), (.067, .062), (-.067, .062)], .009, 3)
        pru.add(part, SUIT, side.inlay(flap, .033, .10, (0, .6), sink=0))
        pru.add(part, SUIT_DARK, side.stitches(closed(A([0, .036]) + (flap - A([0, .036])) * .84), .0022, .3, .017, .0335))
        pru.add(part, BRASS, side.dot(0, .018, .0125, .040, sides=12), "metal")
        smear(part, front, YELLOW, (-.030, .000), .040, .9)
        smear(part, front, PINK, (-.020, -.066), .024, .2)
    else:
        smear(part, front, PINK, (.012, .010), .042, .7)
        smear(part, front, YELLOW, (-.055, -.055), .026, .1)
        side = Face.on(cloth_, (-.18, .345, 0), yaw(1.35))
        pru.add(part, SUIT_DARK, side.stitches([(0, .075), (.004, .0), (0, -.075)], .0022, .3, .018, .001))
    cuffed(pru, part, CREAM, (x + s * .004, .258, .004), Y, .127, .066, .022, sides=17, wobble=.003)
    chunky_boot(part, s)


def chunky_boot(part, s):
    first, lift, x = len(pru.bits), .034, s * .190
    solid = boot(pru, part, x, s, 1.06, 1.14, .200, BOOT, SOLE, WELT, LACE, BRASS, .16, lugs=False)
    del pru.bits[first + 1:first + 3]  # the thin sole gives way to the deep one
    for b in pru.bits[first:]:
        b[2] = b[2] + [0, lift, 0]
    rot = yaw(-s * .16)

    def put(shape):
        return shape[0] @ rot.T + [x, lift, 0], shape[1] @ rot.T, shape[2]
    # A deep notched sole, a welt and two bright pulls with a bead on each.
    n = 32
    a = np.arange(n) * 2 * pi / n
    out = np.c_[np.sign(np.cos(a)) * np.abs(np.cos(a))**.8 * .094, np.sign(np.sin(a)) * np.abs(np.sin(a))**.86 * .143]
    out[:, 0] *= np.interp(out[:, 1], [-.15, -.07, .05, .15], [1.02, 1.08, .94, .95])
    tread = np.where(np.arange(n) % 4 < 2, 0, .12)[:, None]
    ring = lambda y, k: np.c_[(out * k)[:, 0], np.full(n, y), (out * k)[:, 1] - .032]
    rows = [ring(-lift, 0 * tread), ring(-lift, .97 - tread), ring(-.006, 1.0 - tread), ring(-.005, 1.02 + 0 * tread), ring(.024, 1.02 + 0 * tread), ring(.030, .95 + 0 * tread)]
    pru.add(part, SOLE, put(sheet(rows, True, -Y, Y, (0, 0, -.03))), "satin")
    local = lambda p: solid(p @ rot.T + [x, 0, 0])
    p, away = ring_on(grow(local, .004), (0, .034, -.03), n=29)
    pru.add(part, WELT, put(loop(p, .0085, .0085, 5, Y)), "satin")
    face = Face.on(local, (0, .13, -.03), pitch(.40))
    for k in (-1, 1):
        pru.add(part, LACE, put(face.line([(k * .046, .075), (k * .050, .035), (k * .054, .000)], .0085, .004, 5, .005)), "satin")
        p, m = face.at(k * .055, -.010)
        ball_at = p[0] + m[0] * .008
        pru.add(part, BRASS, put(skin(ball(ball_at, .0165), ball_at - .03, ball_at + .03, .008, 80)), "metal")


head()
hair()
torso()
ruler()
posters()
scarf()
for one in (-1, 1):
    arm(one)
    leg(one)
pru.write()
