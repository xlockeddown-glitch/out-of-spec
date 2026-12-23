"""Rick: all curls and a small smile, in a yellow duffle coat, a hose over one shoulder and a clipboard on the other arm."""
from cast_sculpt import *

SKIN, WARM, HAIR, HAIR_LIT = "#9C5833", "#B8452F", "#3E241C", "#523228"
COAT, COAT_DARK, THREAD, WOOL = "#CF9010", "#94620A", "#E8B848", "#CDB993"
TEAL, TEAL_DARK, HOSE, KHAKI, WOOD, BRASS = "#24675F", "#184640", "#2B6A64", "#86684A", "#7A4627", "#B98A38"

rick = Person("rill", {"torso": (0, .44, 0), "head": (0, 1.015, .01), "arm_l": (-.190, .940, .0), "arm_r": (.190, .940, .0),
                       "leg_l": (-.105, .43, 0), "leg_r": (.105, .43, 0)})

SKULL = blend(.08, egg((0, 1.215, .005), (.178, .172, .165)), egg((-.078, 1.118, -.040), (.098, .086, .104)),
              egg((.078, 1.118, -.040), (.098, .086, .104)), egg((0, 1.085, -.050), (.10, .062, .098)))


def slab(y, z):
    return lambda p: np.abs(p[:, 1] - y) - z


def coat_form(p):
    """An easy A-line: sloped shoulders, wider and squarer toward the hem."""
    t = ((p[:, 1] - .40) / .60).clip(0, 1)
    w = np.interp(t, [0, .25, .55, .80, .92, 1.0], [.243, .228, .203, .188, .150, .085])
    d = np.interp(t, [0, .25, .55, .80, .92, 1.0], [.186, .180, .165, .145, .120, .080])
    a = np.arctan2(p[:, 2] / d, p[:, 0] / w)
    wave = 1 + (1 - t)**2 * (.018 * np.sin(a * 5 + .6) + .012 * np.sin(a * 3 + 2))
    q = np.c_[p[:, 0] / (w * wave), p[:, 2] / (d * wave)]
    r = (np.abs(q)**2.5).sum(1)**.4
    return (r - 1) * np.minimum(w, d) * .80


FORM = keep(.030, coat_form, lambda p: .417 - p[:, 1], lambda p: p[:, 1] - 1.015)
FORM = blend(.05, FORM, limb([(-.150, .938, .0), (.150, .938, .0)], [.072, .072]))
SLEEVE_R = [A([.186, .930, .004]), A([.318, .790, -.030]), A([.268, .838, -.205])]
SLEEVE_L = [A([-.186, .930, .004]), A([-.312, .752, -.040]), A([-.226, .690, -.222])]


def head():
    nose = egg((0, 1.139, -.170), (.027, .023, .027))
    whole = blend(.03, blend(.014, SKULL, nose), limb([(0, .93, .01), (0, 1.09, .01)], [.066, .070]))
    front = Face.on(SKULL, (0, 1.16, 0))

    def glow(p, n):
        base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
        d = np.min([np.linalg.norm((p - A([s * .120, 1.108, -.12])) / [.046, .032, .1], axis=1) for s in (-1, 1)], 0)
        k = np.exp(-d**2) * .50
        k = np.maximum(k, .5 * np.exp(-(np.linalg.norm((p - A([0, 1.140, -.186])) / .032, axis=1))**4))
        return base + (warm - base) * k[:, None]
    rick.add("head", SKIN, skin(whole, (-.23, .92, -.24), (.23, 1.41, .20), .0092, 1300), "skin", glow)
    for s in (-1, 1):
        rot = yaw(s * .50)
        ear = cut(.012, egg((s * .197, 1.132, .012), (.040, .052, .022), rot), egg((s * .204, 1.134, -.012), (.022, .032, .017), rot))

        def inner(p, n, s=s):
            k = np.exp(-(np.linalg.norm((p - A([s * .200, 1.132, -.006])) / [.026, .034, .016], axis=1))**2) * .55
            return A(hex_rgb(SKIN)) / 255 * (1 - k[:, None]) + A(hex_rgb("#7E3322")) / 255 * k[:, None]
        rick.add("head", SKIN, skin(ear, (s * .197 - .06, 1.06, -.05), (s * .197 + .06, 1.20, .07), .0065, 200), "skin", inner)

    Eyes(rick, front, .082, .020, .039, .043, iris="#43210F", ink="#1A0D09", lash="#23120D", lashes=0, look=(-.001, -.002), big=1.02, pupil=.72, line=.0050)
    for s in (-1, 1):
        brow(rick, front, HAIR, [(s * .046, .099), (s * .070, .114), (s * .100, .110), (s * .124, .088)], .0125, lift=.005)
    # A small closed smile, tucked in at both ends.
    t = np.linspace(-1, 1, 15)
    rick.add("head", "#5A2A1A", front.line(np.c_[.056 * t, -.079 + .013 * t**2 + .001 * t], .0036 * (1 - .55 * t**2), .0010, 6), "satin")
    rick.add("head", "#B06A45", front.line(np.c_[.030 * t, -.089 + .004 * t**2], .0040 * (1 - .8 * t**2), -.0008, 5), "skin")
    for s in (-1, 1):
        rick.add("head", "#7C3F25", front.line([(s * .054, -.057), (s * .062, -.064), (s * .061, -.073)], A([.001, .0032, .001]), .0008, 5), "skin")


def curl(at, out, size, way, start, color, turns=1.45, steps=16):
    """One round curl: a fat strand wound in on itself like a snail, its end tucked in the middle."""
    out = unit(A(out, float))
    u = unit(np.cross(out, Y if abs(out[1]) < .9 else X))
    v = np.cross(out, u)
    t = np.linspace(0, 1, steps)
    a = start + way * t * turns * 2 * pi
    r = size * np.interp(t, [0, .5, 1], [.66, .48, .06])
    high = size * np.interp(t, [0, .5, 1], [-.28, .22, .62])
    p = A(at) + np.outer(r * np.cos(a), u) + np.outer(r * np.sin(a), v) + np.outer(high, out)
    w = size * np.interp(t, [0, .12, .5, .9, 1], [.26, .54, .56, .44, .26])
    comb = np.where(np.arange(5) % 2 == 0, 1.0, .88)
    rick.add("head", color, sweep(p, w, w * .92, 5, out), "satin", lambda q, n: np.resize(comb, len(q)))


def hair():
    c, rad = A([0, 1.250, .028]), A([.186, .178, .176])
    cap = cut(.02, blend(.03, egg(c, rad), egg((0, 1.13, .07), (.150, .11, .115))), egg((0, 1.155, -.20), (.176, .160, .17)))
    rick.add("head", HAIR, skin(cap, (-.22, 1.0, -.20), (.22, 1.45, .24), .0135, 260), "cloth")
    rng = np.random.default_rng(11)
    # The front row is set by hand along the brow; the rest fill the crown and the back, no two alike.
    placed = [((-.026, 1.345, -.160), .058), ((.066, 1.358, -.142), .056), ((-.110, 1.340, -.130), .052), ((.136, 1.318, -.108), .050), ((-.166, 1.284, -.096), .046),
              ((.174, 1.256, -.078), .043), ((-.184, 1.226, -.066), .038), ((.180, 1.204, -.056), .034), ((-.180, 1.182, -.048), .025), ((.176, 1.168, -.044), .023)]
    n = 400
    for i in range(n):
        y = 1 - 2 * (i + .5) / n
        a = i * 2.39996
        d = A([cos(a) * (1 - y * y)**.5, y, sin(a) * (1 - y * y)**.5])
        p = c + d * rad
        if p[1] < 1.075 or (p[2] < -.03 and abs(p[0]) < .172 and p[1] < 1.375) or (p[2] < .055 and p[1] < 1.225):
            continue
        size = .049 + .013 * rng.random()
        if p[1] < 1.17:
            size *= .86
        if all(np.linalg.norm(p - A(q)) > .635 * (size + s) for q, s in placed):
            placed.append((tuple(p), size))
    for i, (p, size) in enumerate(placed):
        out = unit((A(p) - c) / rad**2) + rng.normal(size=3) * .22
        if i < 10:
            out = out + [0, -.1, -.35]
        curl(A(p) + unit(out) * (-.006 if i < 10 else .006), out, size, 1 if rng.random() < .5 else -1, rng.random() * 6.3, HAIR_LIT if i % 3 == 0 else HAIR, steps=11 if p[2] > .06 else 16)


def coat():
    vee = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) * .86 - (p[:, 1] - .885) * .52, p[:, 2] - .02), .885 - p[:, 1])
    hollow = keep(.02, grow(coat_form, -.022), lambda p: p[:, 1] - .50)
    solid = cut(.010, FORM, vee, hollow)
    folds = [((-.20, .86, -.07), (-.08, .80, -.16), .018, .006), ((.21, .84, -.06), (.10, .78, -.16), .018, .006), ((-.22, .62, -.10), (-.19, .44, -.14), .020, .007),
             ((.20, .64, -.11), (.21, .44, -.12), .020, .007), ((-.10, .72, .17), (-.13, .44, .19), .022, .008), ((.09, .74, .17), (.11, .44, .19), .022, .008),
             ((0, .70, .17), (.0, .43, .19), .020, -.006)]
    solid = creased(solid, folds)
    rick.add("torso", COAT, skin(solid, (-.29, .39, -.24), (.29, 1.05, .24), .0110, 1400))
    front = Face.on(FORM, (0, .70, 0))
    # The front laps over: one raised edge with its two rows of stitches.
    lap = poly([(-.004, .190), (.052, .190), (.052, -.279), (-.004, -.279)], .006, 2)
    long = [(-.004, v) for v in np.linspace(.186, -.279, 12)] + [(.030, v) for v in np.linspace(-.279, .186, 12)]
    rick.add("torso", COAT, front.inlay(long, .0065, .10, (0, .6)))
    rick.add("torso", COAT_DARK, front.line([(-.0065, v) for v in np.linspace(.180, -.276, 14)], .0026, .0, 4))
    for u, lift in ((.0225, .0068), (-.018, .0008)):
        rick.add("torso", THREAD, front.stitches([(u, v) for v in np.linspace(.175, -.265, 12)], .0017, .35, .0165, lift))
    # Hem and yoke stitching all the way round.
    for y in (.436,):
        mid, out = ring_on(FORM, (0, y, 0), n=61)
        for i in range(0, 60, 1):
            q = mid[i] + (mid[i + 1] - mid[i]) * A([.2, .5, .8])[:, None]
            rick.add("torso", THREAD, thread(q, np.repeat(out[i:i + 1], 3, 0), .0019))
    for i in range(3):
        toggle(front, .012, [.156, .036, -.093][i], (-.04, .05, .02)[i])
    pocket_l = poly([(-.058, -.058), (.058, -.058), (.055, .046), (-.055, .046)], .024, 4)
    for s in (-1, 1):
        shape = tilted(pocket_l, (s * .118, -.178), s * -.05)
        c = A([s * .118, -.178])
        rick.add("torso", COAT, front.inlay(shape, .0110, .10, (0, .45, .75), bulge=.004))
        rick.add("torso", THREAD, front.stitches(closed(c + (shape - c) * .87), .0017, .35, .0155, .0118))
        rick.add("torso", COAT_DARK, front.line([(s * .118 + k * .050, -.154 - s * k * .002) for k in (-1, -.5, 0, .5, 1)], .0014, .0135, 4))
    # A knitted neck under the coat.
    n = 44
    a = np.arange(n) * 2 * pi / n
    rib = np.where(np.arange(n) % 2 == 0, 1.0, .955)
    rows = [np.c_[r * rib * np.cos(a), np.full(n, y), r * rib * np.sin(a) * .95 + z] for r, y, z in ((.120, .885, .0), (.105, .945, .0), (.088, .985, .004), (.084, 1.008, .006), (.076, 1.012, .006), (.066, .99, .006))]
    rick.add("torso", WOOL, sheet(rows, True, None, None, (0, .95, 0)), "cloth", lambda p, q: np.tile(np.where(np.arange(n) % 2 == 0, 1.0, .78), 6))
    hood()


def toggle(front, u, v, tilt):
    for s in (-1, 1):  # cord loops, one stitched to either side, under a small patch
        p = [(u + s * .012, v + .003), (u + s * .030, v + .006), (u + s * .054, v + .005)]
        for k in (-1, 1):
            rick.add("torso", "#C39A5C", front.line([(a, v + (b - v) * 1.0 + k * .0045) for a, b in p], .0030, .0085, 5))
        rick.add("torso", COAT, front.inlay(poly([(u + s * .058 - .012, v - .010), (u + s * .058 + .012, v - .010), (u + s * .058 + .012, v + .013), (u + s * .058 - .012, v + .013)], .004, 2), .0125, .2, (0,)))
    at, rot = front.frame(u, v, tilt)
    prof = [(0, -.052), (.0075, -.050), (.0105, -.036), (.0145, -.012), (.0150, .0), (.0145, .012), (.0105, .036), (.0075, .050), (0, .052)]
    lie = rot @ spin(pi / 2)
    rick.add("torso", WOOD, turn(prof, 10, lie, at - rot @ Z * .019), "satin")
    for k in (-.006, .0, .006):
        a = np.linspace(0, 2 * pi, 11)
        ring = np.c_[.0160 * np.cos(a), np.full(11, k), .0160 * np.sin(a)] @ lie.T + at - rot @ Z * .019
        rick.add("torso", "#C39A5C", loop(ring, .0036, sides=5, normal=rot @ X))


def hood():
    """Thrown back: two lapels rise from the opening into a deep fold that lies on the shoulders."""
    roll = limb([(.012, .884, -.158), (.058, .945, -.134), (.108, .990, -.070), (.132, 1.012, .020), (.098, 1.022, .110), (0, 1.024, .150),
                 (-.098, 1.022, .110), (-.132, 1.012, .020), (-.108, .990, -.070), (-.058, .945, -.134), (-.012, .884, -.158)],
                [.012, .024, .034, .040, .042, .043, .042, .040, .034, .024, .012])
    bag = blend(.05, egg((0, .950, .168), (.168, .110, .078)), egg((0, .880, .185), (.100, .080, .052)))
    solid = blend(.030, roll, bag)
    solid = cut(.022, solid, egg((0, 1.050, .070), (.098, .070, .082)))
    solid = creased(solid, [((-.13, .99, .13), (0, .93, .235), .016, -.008), ((.13, .99, .13), (0, .93, .235), .016, -.008), ((-.09, .90, .20), (.09, .90, .20), .016, .006),
                            ((.050, .935, -.16), (.120, .985, -.09), .010, -.005), ((-.050, .935, -.16), (-.120, .985, -.09), .010, -.005)])
    rick.add("torso", COAT, skin(solid, (-.21, .80, -.20), (.21, 1.09, .29), .0095, 900))
    back = Face.on(solid, (0, .94, .1), yaw(pi))
    rick.add("torso", THREAD, back.stitches([(0, .10), (0, .05), (0, -.03), (0, -.10)], .0018, .35, .0165, .0008))


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .105
    cloth_ = blend(.03, limb([(x, .60, -.004), (x, .47, .004), (x, .36, .002), (x, .285, .0)], [.080, .090, .096, .092]), egg((x, .285, -.004), (.100, .044, .098)))
    cloth_ = creased(cloth_, [((x - .09, .315, -.05), (x + .05, .300, -.10), .010, -.008), ((x + .09, .335, -.05), (x - .03, .330, -.10), .010, -.007),
                              ((x - .08, .365, -.06), (x + .03, .385, -.10), .011, .006), ((x - .09, .32, .05), (x + .08, .31, .08), .012, -.008),
                              ((x + .10, .30, .03), (x + .08, .29, -.07), .009, -.007), ((x, .27, -.11), (x + .03, .32, -.10), .009, .005)])
    cloth_ = moved(cloth_, (0, 0, .024))
    cloth_ = keep(.02, cloth_, lambda p: .238 - p[:, 1], lambda p: p[:, 1] - .57)

    def weave(p, n):
        return 1 + .05 * np.sin(p[:, 1] * 260 + 5 * np.sin(np.arctan2(p[:, 2], p[:, 0] - x) * 6))
    rick.add(part, KHAKI, skin(cloth_, (x - .13, .22, -.14), (x + .13, .60, .17), .0088, 760), "cloth", weave)
    side = Face.on(cloth_, (x, .36, 0), yaw(-s * pi / 2))
    rick.add(part, "#6A5038", side.line([(0, .10), (.002, .04), (0, -.03), (-.003, -.08)], .0020, .0, 4))
    crease = Face.on(cloth_, (x, .36, 0))
    rick.add(part, "#6A5038", crease.stitches([(0, .08), (.002, .02), (0, -.07)], .0015, .35, .014, .0006))
    solid = boot(rick, part, x, s, 1.0, .92, .252, TEAL, TEAL_DARK, "#2C7A70", toe_out=.10, shaft=.080, laced=False, tris=620)
    top = cuffed(rick, part, "#2C7A70", (x - s * 0, .250, .034), Y, .081, .026, .0085, "satin", sides=24)
    shin = Face.on(solid, (x, .10, .0), yaw(-s * .10) @ pitch(.3))
    rick.add(part, TEAL_DARK, shin.line([(-.060, -.012), (-.030, .012), (0, .018), (.030, .012), (.060, -.012)], .0020, .0, 4), "satin")


def sleeve(s, line, part):
    a, b, c = line
    m = b + (c - b) * .62
    solid = blend(.02, limb([a, a + (b - a) * .5, b], [.078, .080, .076]), limb([b, b + (m - b) * .5, m], [.075, .070, .064]))
    side = s
    solid = creased(solid, [(b + [side * -.05, .06, -.05], b + [side * -.02, -.05, -.07], .012, -.008), (b + [side * -.07, .02, -.07], b + [side * .02, .07, -.06], .012, .007),
                            (a + (b - a) * .55 + [side * .05, .06, -.05], a + (b - a) * .75 + [side * -.05, .0, -.07], .013, .007), (a + (b - a) * .5 + [side * .06, .05, .05], a + (b - a) * .7 + [side * -.02, -.03, .08], .014, .007)])
    lo, hi = np.min([a, b, m], 0) - .11, np.max([a, b, m], 0) + .11
    rick.add(part, COAT, skin(solid, lo, hi, .0098, 640))
    way = unit(c - b)
    at = m + way * .012
    cuffed(rick, part, COAT, at, way, .068, .062, .011, wobble=.0015, seed=5 + s, sides=20)
    x = unit(np.cross(way, Y))
    y = np.cross(x, way)
    t = np.linspace(0, 2 * pi, 25)
    for off, r in ((-.018, .0782), (.018, .0782)):
        for i in range(24):
            q = np.linspace(t[i] + .05, t[i] + .19, 3)
            p = at + way * off + np.outer(np.cos(q), x) * r + np.outer(np.sin(q), y) * r
            rick.add(part, THREAD, thread(p, unit(np.outer(np.cos(q), x) + np.outer(np.sin(q), y)), .0018))
    # Button tab on the outside of the cuff.
    out = unit(A([side * .85, .15, -.5]) - way * (A([side * .85, .15, -.5]) @ way))
    up = np.cross(way, out)
    grid = np.stack([[at + out * (.0815 - .5 * abs(k) * abs(k) * .03) + up * k * .034 + way * w * .013 * (1 - .25 * max(k * side, 0)) for w in (-1, 0, 1)] for k in np.linspace(-1, 1, 6)])
    rick.add(part, COAT, cloth(grid, .006))
    rot = np.column_stack([up, out, np.cross(up, out)])
    rick.add(part, "#4A2A1C", turn([(.0100, -.004), (.0115, .001), (.0105, .004), (.0070, .003), (0, .0025)], 12, rot, at + out * .0865 + up * .012 * side), "satin")
    return way


def arms():
    # The hose hand: fingers over the front of the coils, thumb up.
    sleeve(1, SLEEVE_R, "arm_r")
    rot = np.column_stack([-Z, X, -Y]) @ yaw(-.10)
    rot = spin(-.22) @ yaw(.28) @ rot
    wrist = A([.254, .858, -.232])
    palm = blend(.02, moved(hand(1.36, (.26, .28, .31, .36), .25, .075, 1, 1.22), wrist, rot), limb([SLEEVE_R[1] + (SLEEVE_R[2] - SLEEVE_R[1]) * .6, wrist], [.038, .036]))
    rick.add("arm_r", SKIN, skin(palm, (.05, .74, -.34), (.34, 1.02, -.11), .0058, 1050), "skin")
    # The clipboard arm.
    sleeve(-1, SLEEVE_L, "arm_l")
    rot = np.column_stack([Z, -X, -Y])
    rot = spin(-.12) @ yaw(-.18) @ rot
    wrist = A([-.205, .688, -.262])
    palm = blend(.02, moved(hand(1.36, (.34, .36, .40, .46), .35, .070, -1, 1.22), wrist, rot), limb([SLEEVE_L[1] + (SLEEVE_L[2] - SLEEVE_L[1]) * .6, wrist], [.038, .036]))
    rick.add("arm_l", SKIN, skin(palm, (-.30, .57, -.37), (-.02, .79, -.13), .0058, 1050), "skin")
    clipboard()


def clipboard():
    at, rot = A([-.158, .772, -.222]), yaw(.16) @ pitch(-.10) @ spin(.09)
    part = "arm_l"

    def put(shape):
        return shape[0] @ rot.T + at, shape[1] @ rot.T, shape[2]
    rick.add(part, "#5C3222", put(skin(block((0, 0, 0), (.087, .122, .007), .010), (-.10, -.14, -.02), (.10, .14, .02), .0068, 420)), "satin")
    for i, (turn_by, z, color) in enumerate(((.03, -.0085, "#C4AE84"), (-.012, -.0110, "#DCC8A0"))):
        o = poly([(-.070, -.106), (.070, -.106), (.070, .092), (-.070, .092)], .004, 2) @ A([[cos(turn_by), sin(turn_by)], [-sin(turn_by), cos(turn_by)]])
        g = [np.c_[o * k, np.full(len(o), z - .0004 * (k < 1))] for k in (0, .97)] + [np.c_[o, np.full(len(o), z + .0024)]]
        rick.add(part, color, put(sheet(g, True, -Z, None, (0, 0, .1))))
    for i in range(6):  # notes: short, uneven lines and a few ticks
        v = .052 - i * .021
        w = (.040, .052, .034, .048, .044, .030)[i]
        rick.add(part, "#8A7050", put(sweep(A([(-.036, v, -.0118), (-.036 + w * .8, v + .001, -.0118), (-.036 + w * 1.6, v, -.0118)]), .0016, .0008, 4, -Z)))
        rick.add(part, "#2C7A70", put(sweep(A([(-.056, v + .002, -.0118), (-.052, v - .004, -.0118), (-.044, v + .007, -.0118)]), .0016, .0010, 4, -Z)))
    rick.add(part, BRASS, put(skin(blend(.004, block((0, .101, -.014), (.040, .013, .008), .005), block((0, .117, -.013), (.026, .010, .006), .005)), (-.055, .075, -.035), (.055, .14, .005), .0052, 260)), "metal")
    ring = closed(oval((0, .132), .0125, .0150, 14))
    rick.add(part, BRASS, put(loop(np.c_[ring, np.full(15, -.014)], .0048, sides=6, normal=Z)), "metal")


def hose():
    """Four turns of hose off one shoulder, each lying where the coat and the sleeve let it."""
    part = "torso__HoseCoil"
    body = blend(.02, grow(FORM, .012), limb([SLEEVE_R[0], SLEEVE_R[1]], [.090, .084]))
    r, per = .0215, 22
    turns = 3.24
    n = int(turns * per)
    th = -.62 + np.arange(n) / per * 2 * pi  # 0 in front, a quarter turn is the top
    k = np.arange(n) / per
    c, s = np.cos(th), np.sin(th)
    drift = .010 * np.sin(k * 5.1 + 1)
    p = np.c_[.205 - .085 * c, .775 + (.262 + drift + .012 * np.sin(k * 2.3)) * s, -.045 - .175 * c]
    lay = np.where(c[:, None] > 0, c[:, None] * A([1, 0, -.12]) + (1 - c[:, None]) * A([1, 0, 0]), -c[:, None] * A([.5, 0, .75]) + (1 + c[:, None]) * A([1, 0, 0]))
    p = p + (k - .1)[:, None] * .043 * lay
    for _ in range(14):
        d = body(p)
        p = p + slope(body, p, 3e-3) * (r + .001 - d).clip(0, .02)[:, None]
        for i in range(per - 3, n):  # turns do not sink into one another
            q = p[max(0, i - per - 3):max(0, i - per + 4)]
            if len(q):
                gap = p[i] - q
                far = np.linalg.norm(gap, axis=1)
                j = far.argmin()
                if far[j] < 2 * r * .96:
                    p[i] += gap[j] / max(far[j], 1e-6) * (2 * r * .96 - far[j]) * .7
        p[1:-1] = p[1:-1] * .7 + .15 * (p[:-2] + p[2:])
    p = smooth_path(p, 1)
    comb = np.where(np.arange(8) % 2 == 0, 1.0, .86)
    rick.add(part, HOSE, sweep(p, r, None, 8, X), "satin", lambda q, m: np.resize(comb, len(q)))
    # The brass end hangs in front.
    down = unit(p[0] - p[2])
    x = unit(np.cross(down, Z))
    rot = np.column_stack([x, down, np.cross(x, down)])
    prof = [(.0225, -.014), (.0265, -.013), (.0265, -.004), (.0245, -.002), (.0245, .016), (.0275, .018), (.0290, .024), (.0290, .042), (.0270, .046), (.0190, .046), (.0170, .030), (0, .028)]
    rick.add(part, BRASS, turn(prof, 16, rot, p[0]), "metal")
    for i in range(16):
        a = i * 2 * pi / 16
        d = cos(a) * rot[:, 0] + sin(a) * rot[:, 2]
        rick.add(part, "#8F6622", sweep(A([p[0] + down * .021 + d * .0288, p[0] + down * .043 + d * .0288]), .0020, None, 3, d, caps=False), "metal")


head()
hair()
coat()
hose()
arms()
for one in (-1, 1):
    leg(one)
rick.write()
