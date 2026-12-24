"""Slice 503: the ice coffee truck's seller and the people who wait at it, and Odalys Brandt of the dome.

    python tools/voxgen/cute503_truck_people.py [name ...]

Everybody is built from the same few pieces of clothing and hair, in cast_sculpt's measures: meters,
facing -Z, the head round (0, 1.2, 0) and the hips at .43 until `Folk` moves them for a taller body."""


from cast_sculpt import *

NECK = A([0, .95, .01])
CREAM, GOLD, WALNUT = "#FFEBC8", "#F2B53C", "#6A3D28"


class Folk(Person):
    """A person whose head and height can differ from the pattern everything here is drawn on."""
    short = True

    def __init__(self, name, skin_color, warm, hip=.43, wide=1.0, head=1.0, nod=(0, 0, 0), bow=0.0, joints=None):
        self.tone, self.warm, self.hip, self.wide = skin_color, warm, hip, wide
        self.up, self.size, self.nod, self.bow = hip - .43, head, A(nod, float), pitch(-bow)
        self.sw = .225 * (.35 + .65 * wide)
        up = A([0, self.up, 0])
        spots = {"torso": (0, .47, 0), "head": A([0, .955, 0]) + self.nod, "arm_l": (-self.sw, .875, 0), "arm_r": (self.sw, .875, 0)}
        spots.update(joints or {})
        spots = {k: A(v, float) + up for k, v in spots.items()}
        spots.update(leg_l=(-.150 * wide, hip, 0), leg_r=(.150 * wide, hip, 0))
        super().__init__(name, spots)

    def add(self, part, color, shape, finish="cloth", tint=None):
        root = part.split("__")[0]
        if root.startswith("leg"):
            return super().add(part, color, shape, finish, tint)
        many = shape if isinstance(shape, list) else [shape]
        out = []
        for pos, nor, idx in many:
            pos, nor = A(pos, float), A(nor, float)
            hue = None
            if tint is not None:
                hue = tint(pos, nor)  # Painted where it was drawn, before it moves.
            if root in ("head", "eyes", "eyes_shut"):
                pos, nor = (pos - NECK) * self.size @ self.bow.T + NECK + self.nod, nor @ self.bow.T
            super().add(part, color, (pos + [0, self.up, 0], nor, idx), finish, None if hue is None else lambda p, n, h=hue: h)


def lit(color, by):
    """The color, lighter (by > 0) or darker."""
    c = A(hex_rgb(color), float)
    c = c + (255 - c) * by if by > 0 else c * (1 + by)
    return "#%02X%02X%02X" % tuple(int(round(v)) for v in c)


# ---------------------------------------------------------------- heads

def skull(w=1.0, cheek=1.0, chin=1.0, jaw=0.0):
    return blend(.09, egg((0, 1.205, .01), (.188 * w, .180, .17)), egg((-.090 * w, 1.112, -.045), (.106 * w * cheek, .100 * cheek, .106)),
                 egg((.090 * w, 1.112, -.045), (.106 * w * cheek, .100 * cheek, .106)), egg((0, 1.056 - jaw, -.052), (.090 * chin, .068, .092)))


def face(p, solid, nose=(1, 1, 1), ears=True, glow_by=.55, freckles=None, rings_=None, tris=1300):
    nw, nh, nd = nose
    bump = blend(.012, egg((0, 1.150, -.186), (.029 * nw, .023 * nh, .026 * nd)), egg((.021 * nw, 1.144, -.172), (.016 * nw, .013 * nh, .016)),
                 egg((-.021 * nw, 1.144, -.172), (.016 * nw, .013 * nh, .016)))
    front = Face.on(solid, (0, 1.18, 0))

    def glow(q, n):
        base, warm = A(hex_rgb(p.tone)) / 255, A(hex_rgb(p.warm)) / 255
        d = np.minimum(np.linalg.norm((q - A([.118, 1.112, -.13])) / [.056, .038, .1], axis=1),
                       np.linalg.norm((q - A([-.118, 1.112, -.13])) / [.056, .038, .1], axis=1))
        k = np.maximum(np.exp(-d**4) * glow_by, .8 * glow_by * np.exp(-(np.linalg.norm((q - A([0, 1.153, -.207])) / .028, axis=1))**4))
        return base + (warm - base) * k[:, None]
    p.add("head", p.tone, skin(blend(.03, blend(.016, solid, bump), limb([(0, .9, .02), (0, 1.05, .015)], [.074, .072])),
                               (-.29, .86, -.27), (.29, 1.42, .23), .0098, tris), "skin", glow)
    for s in (-1, 1) if ears else ():
        x = abs(solid_edge(solid, s, 1.142, -.02))
        ear = blend(.01, egg((s * (x + .004), 1.142, -.020), (.022, .044, .030), yaw(s * .5)), egg((s * (x + .008), 1.108, -.024), (.014, .016, .016)))
        ear = cut(.008, ear, egg((s * (x + .025), 1.147, -.042), (.012, .024, .014)))
        p.add("head", p.tone, skin(ear, (s * x - .06, 1.07, -.08), (s * x + .06, 1.21, .04), .0068, 120), "skin")
        if rings_:
            p.add("head", rings_, skin(ball((s * (x + .016), 1.070, -.038), .0205), (s * x - .05, 1.03, -.09), (s * x + .06, 1.11, .01), .009, 80), "metal")
    if freckles:
        for s in (-1, 1):
            for u, v in ((.086, -.040), (.108, -.052), (.128, -.038), (.110, -.030)):
                p.add("head", freckles, front.dot(s * u, v, .0042, .0016, sides=6), "skin")
    return front


def solid_edge(solid, s, y, z):
    x = np.linspace(.05, .35, 200)
    return x[np.argmax(solid(np.c_[s * x, np.full(200, y), np.full(200, z)]) > 0)]


def brows(p, front, color, rows, size=.0115):
    for s in (-1, 1):
        brow(p, front, color, [(s * u, v) for u, v in rows], size)


def mouth(p, front, kind="grin", w=.056, y=-.076, deep=.046, lip=None, tongue="#E0605E", lean=0.0):
    lip = lip or lit(p.tone, -.42)
    t = np.linspace(0, 1, 13)
    if kind == "grin":
        top = np.c_[-w + 2 * w * t, y - .012 * np.sin(pi * t) + lean * (t - .5)]
        low = np.c_[w - 2 * w * t, y - deep * np.sin(pi * t)**.72 - lean * (t - .5)]
        shape = np.vstack([top, low[1:-1]])
        mid = A([0, y - .012 - (deep - .012) * .45])
        p.add("head", "#54171A", front.inlay(shape, .0025, .06, middle=mid), "satin")
        teeth = np.vstack([top[1:-1] * [1, 1] - [0, .001], (top[1:-1] - [0, .0125])[::-1]])
        p.add("head", "#FFF9EC", front.inlay(teeth, .0062, .10, middle=(0, y - .018), rows=(0, .7)), "gloss")
        lick = oval((0, y - deep * .84), w * .50, deep * .26, 14)
        lick[:, 1] = np.maximum(lick[:, 1], y - deep * .97 + .010 * (np.abs(lick[:, 0]) / w)**2)
        p.add("head", tongue, front.inlay(lick, .0056, .12, rows=(0, .7)), "satin")
        p.add("head", lip, front.line(closed(shape), .0036, .001, 6), "skin")
        for s in (-1, 1):
            p.add("head", lip, front.line([(s * w * 1.00, y + .010), (s * w * 1.14, y + .002), (s * w * 1.10, y - .010)], A([.0008, .0032, .0008]), .0006, 5), "skin")
    elif kind == "smile":
        u = np.linspace(-w, w, 13)
        q = np.c_[u, y - .018 + .020 * (u / w)**2 + lean * u / w]
        p.add("head", lip, front.line(q, np.interp(np.abs(u), [0, w * .8, w], [.0050, .0042, .0016]), .001, 6), "skin")
        for s in (-1, 1):
            e = q[-1 if s > 0 else 0]
            p.add("head", lip, front.line([e + [-s * .004, .009], e + [s * .005, .001], e + [s * .001, -.009]], A([.0008, .0034, .0008]), .0006, 5), "skin")
    else:  # A small round one, as for a sip or a whistle.
        p.add("head", "#54171A", front.inlay(oval((lean, y - .012), w * .42, w * .40, 16), .0025, .08), "satin")
        p.add("head", lip, front.line(closed(oval((lean, y - .012), w * .42, w * .40, 16)), .0046, .001, 6), "skin")
    if kind != "round":
        d = y - (deep if kind == "grin" else .018) - .016
        p.add("head", lit(p.tone, -.20), front.line([(-.016, d + .003), (0, d), (.016, d + .003)], A([.0008, .0028, .0008]), .0006, 5), "skin")


def glasses(p, front, color, x=.076, y=.010, r=.060, h=.054):
    for s in (-1, 1):
        o = closed(oval((s * x, y), r, h, 22, 0, .9))
        pos, n = front.at(o[:, 0], o[:, 1])
        flat = pos.copy()
        flat[:, 2] = pos[:, 2].min() * .55 + pos[:, 2] * .45 - .012
        p.add("head", color, loop(flat, .0060, .0050, 6, -Z), "satin")
        a, b = flat[np.argmax(s * flat[:, 0])], A([s * .205, 1.170, -.02])
        p.add("head", color, sweep(np.stack([a, (a + b) / 2 + [s * .012, .003, 0], b]), .0052, .0045, 5, Y), "satin")
    a = front.at([-.017, 0, .017], [y + .012, y + .018, y + .012])[0] - [0, 0, .016]
    p.add("head", color, sweep(a, .0050, .0045, 5, -Z), "satin")


# ---------------------------------------------------------------- hair

CROWN = A([0, 1.215, .015])


def ways(path):
    """Directions out of the crown: (degrees from the front to her right, degrees up)."""
    a, e = np.radians(A(path, float)).T
    return np.c_[np.sin(a) * np.cos(e), np.sin(e), -np.cos(a) * np.cos(e)]


def lay(solid, path, lift=0.0):
    """The places on a solid in those directions from the crown, and the ways out there."""
    d = ways(path)
    r = np.full(len(d), .5)
    for _ in range(80):
        r -= solid(CROWN + d * r[:, None]) * .8
    q = CROWN + d * r[:, None]
    n = slope(solid, q, 3e-3)
    return q + n * lift, n


def strand(p, solid, path, size, color, flat=.55, lift=.004, ends=None, steps=3, sides=6, part="head", **k):
    """One sculpted lock combed over a solid; `ends` lets it leave the head."""
    q, n = lay(solid, path, lift)
    if ends is not None:
        ends = A(ends, float).reshape(-1, 3)
        q, n = np.vstack([q, ends]), np.vstack([n, np.repeat(n[-1:], len(ends), 0)])
    k.setdefault("belly", .4)
    p.add(part, color, lock(q, size, flat, steps, sides, unit(smooth_path(n, steps)), groove=.07, **k), "satin")


def cap_of_hair(p, solid, window, color, tris=460, low=.92):
    p.add("head", color, skin(cut(.020, solid, window), (-.34, low, -.27), (.34, 1.56, .36), .0128, tris), "satin")


FACE_WINDOW = blend(.05, egg((0, 1.135, -.20), (.172, .175, .17)), egg((0, 1.225, -.21), (.140, .085, .13)))


# ---------------------------------------------------------------- clothes

def trunk(w=1.0, d=1.0, belly=0.0, hunch=0.0, chest=1.0):
    body = blend(.07, egg((0, .650, -.005 - belly * .6), (.250 * w, .180, .196 * d + belly)), egg((0, .80, hunch * .5), (.206 * w * chest, .145, .150 * d + hunch * .6)),
                 limb([(-.158 * w, .845, .01 + hunch * .4), (.158 * w, .845, .01 + hunch * .4)], [.066, .066]))
    return blend(.06, body, egg((0, .52, 0), (.236 * w, .13, .183 * d)))


def wrinkles(w=1.0):
    return [((s * .25 * w, .70, -.08), (s * .12 * w, .60, -.21), .020, .007) for s in (-1, 1)] + \
           [((s * .23 * w, .78, .06), (s * .10 * w, .68, .20), .022, .008) for s in (-1, 1)] + \
           [((s * .22 * w, .80, -.08), (s * .06, .74, -.18), .016, -.006) for s in (-1, 1)] + \
           [((s * .23 * w, .60, .08), (s * .08, .55, .20), .018, .007) for s in (-1, 1)]


def top(p, solid, color, tint=None, tris=760, folds=None):
    p.add("torso", color, skin(creased(solid, wrinkles(p.wide) if folds is None else folds), (-.34, .36, -.34), (.34, .98, .32), .0110, tris), "cloth", tint)


def gown(solid, hem, wide, deep, waist=.60):
    """The shape of a coat or skirt over a body, flaring to `hem`."""
    return blend(.05, solid, limb([(0, waist, 0), (0, hem, .005)], [wide * .84, wide], (Z, deep)))


def seat(p, body, color, high):
    """The top of the trousers, so that no shirt shows between the legs."""
    p.add("torso", color, skin(keep(.008, grow(body, .009), lambda q: q[:, 1] - high), (-.36, .34, -.34), (.36, high + .04, .34), .0125, 260))


def bands(p, body, color, heights, size=.013, lift=.004):
    """Knitted stripes round the body, as thin rings that follow it."""
    for y in heights:
        q, out = ring_on(grow(body, lift), (0, y, 0), n=41)
        p.add("torso", color, loop(q, size, .0045, 5, out))


def tape(p, solid, points, color, size, lift=.004, steps=4):
    q = settle(solid, smooth_path(points, steps), 30)
    n = slope(solid, q, 2e-3)
    p.add("torso", color, sweep(q + n * lift, size, .0055, 6, n), "satin")


def dots(p, part, solid, color, places, size=.0125, lift=.0):
    """Printed spots: low domes on the cloth, in directions from the crown."""
    q, n = lay(solid, places, lift)
    for at, out in zip(q, n):
        if not np.all(np.abs(at) < 2) or np.linalg.norm(out) < .5:
            continue  # That direction passes under the edge of the cloth.
        x = unit(np.cross(Y if abs(out[1]) < .9 else X, out))
        p.add(part, color, turn(A([(size, -.003), (size * .9, .0022), (0, .0034)]), 10, np.column_stack([x, out, np.cross(x, out)]), at), "cloth")


def plate(p, part, c, rot, half, thick, color, finish="satin", round_=.008):
    """A flat board with two good sides; returns its front and back faces."""
    f = Face(lambda u, v: (c + np.outer(u, rot @ X) + np.outer(v, rot @ Y), np.repeat((rot @ Z)[None], len(np.atleast_1d(u)), 0)))
    b = Face(lambda u, v: (c - np.outer(u, rot @ X) + np.outer(v, rot @ Y), np.repeat((-rot @ Z)[None], len(np.atleast_1d(u)), 0)))
    o = poly([(-half[0], -half[1]), (half[0], -half[1]), (half[0], half[1]), (-half[0], half[1])], round_, 3)
    for side in (f, b):
        p.add(part, color, side.inlay(o, thick, .04, (0, .6), sink=0), finish)
    return f, b


def wrap(p, shape, color, hem, high=1.2, gap=None, back=False, thick=.022, tris=1100, folds=(), part="torso", tint=None):
    """An open garment lying on `shape`: cut level at `hem`, open where |x| < gap(y)."""
    outer = creased(shape, list(folds))
    side = 1 if back else -1

    def f(q):
        d = outer(q)
        d = np.maximum(d, -d - thick)
        d = np.maximum(d, hem - q[:, 1])
        d = np.maximum(d, q[:, 1] - high)
        if gap is not None:
            d = np.maximum(d, np.where(q[:, 2] * side > 0, gap(q[:, 1]) - np.abs(q[:, 0]), -.05))
        return d
    p.add(part, color, skin(f, (-.42, hem - .03, -.38), (.42, min(high, .96) + .03, .38), .0112, tris), "cloth", tint)
    return outer


def edge_line(p, solid, points, color, r=.006, lift=.002, finish="cloth", part="torso", depth=None):
    """A hem or a piping along points near a solid: each is drawn onto it."""
    q = settle(solid, A(points, float), 30)
    n = slope(solid, q, 2e-3)
    p.add(part, color, sweep(q + n * lift, r, depth or r * .8, 6, n), finish)


def bow_tie(p, part, color, at, rot, size, tails=True, finish="cloth"):
    at = A(at, float)
    for s in (-1, 1):
        a = A([(0, 0, 0), (.45, .30, -.10), (1.0, .34, -.16), (1.12, -.05, -.18), (.95, -.32, -.14), (.40, -.18, -.08), (0, 0, 0)], float) * [s * size, size, size]
        q = smooth_path(a, 3) @ rot.T + at
        p.add(part, color, sweep(q, size * .13, size * .30, 6, unit(np.cross(np.gradient(q, axis=0), rot @ Z) + 1e-9)), finish)
        if tails:
            q = A([(0, -.05, -.02), (.30, -.65, -.10), (.42, -1.35, -.06)], float) * [s * size, size, size]
            p.add(part, color, sweep(smooth_path(q, 3) @ rot.T + at, size * np.linspace(.14, .30, 7), size * .07, 6, rot @ Z), finish)
    p.add(part, color, skin(egg(at, A([.24, .26, .20]) * size), at - size * .4, at + size * .4, size * .13, 80), finish)


def leg(p, s, color, boot_color, sole, welt=None, lace=None, cuff=None, tall=.165, r=1.0, shoe=1.0, low=.150, cuff_high=.050, wide=1.0, laced=True, stitch=None):
    part, h, w = ("leg_r" if s > 0 else "leg_l"), p.hip, p.wide
    x = s * .150 * (.45 + .55 * w)
    trouser = blend(.05, limb([(s * .105 * w, h - .010, 0), (s * .130 * w, h * .72, -.004), (x, low + .015, .002)], A([.122 * w, .112 * (.4 + .6 * w), .098 * (.5 + .5 * w)]) * r),
                    egg((x, low + .035, .002), (.106 * r * (.5 + .5 * w), .045, .106 * r * (.5 + .5 * w))))
    trouser = keep(.012, trouser, lambda q: low - q[:, 1])
    k = low + .05
    folds = [((x - .11, k, -.09), (x + .11, k - .015, -.08), .015, -.009), ((x - .11, k + .045, -.08), (x + .02, k + .025, -.13), .015, .008),
             ((x + .11, k + .06, -.07), (x + .01, k + .04, -.13), .015, .007), ((x - .1, k + .01, .09), (x + .1, k + .03, .1), .017, -.009)]
    p.add(part, color, skin(creased(trouser, folds), (min(0, s) * .34 - .03, low - .03, -.19), (max(0, s) * .34 + .03, h + .13, .19), .0120, 420))
    turn_r = .099 * r * (.5 + .5 * w)
    cuffed(p, part, cuff or lit(color, .18), (x, low + cuff_high * .4, .002), Y, turn_r, cuff_high, .018, sides=16, wobble=.003)
    if stitch:
        side = Face.on(trouser, (x, h * .7, 0), yaw(-s * 1.45))
        p.add(part, stitch, side.stitches([(0, h * .16), (0, 0), (0, -h * .18)], .0021, .3, .019, .001))
    boot(p, part, s * .158 * (.45 + .55 * w), s, shoe, wide, tall, boot_color, sole, welt or lit(sole, .3), lace or CREAM, GOLD, .16, laced=laced)
    return trouser


# ---------------------------------------------------------------- arms

def aim(fingers, palm, s):
    """How a hand stands: where its fingers point and where its palm looks."""
    f = unit(A(fingers, float))
    q = A(palm, float)
    q = unit(q - (q @ f) * f)
    y = -f
    x = -q * s
    return np.column_stack([x, y, np.cross(x, y)])


def arm(p, s, b, c, fingers, palm, color, sleeve="long", cuff=None, curl=(.2, .24, .28, .34), size=1.28, thumb=.35, spread=.07, fat=1.12, r=1.0, fore=None, tint=None, bare=None):
    """An arm by its elbow b and wrist c. `fore` gives the lower half a part of its own."""
    side = "r" if s > 0 else "l"
    part, low = "arm_" + side, fore or "arm_" + side
    b, c = A(b, float), A(c, float)
    a = A([s * (p.sw - .003), .862, 0])
    way = unit(c - b)
    grip = aim(fingers, palm, s)
    palm_ = moved(hand(size, curl, thumb, spread, s, fat), c, grip)
    root = b if sleeve != "long" else c - way * .075
    meat = blend(.03, limb([root, (root + c) / 2, c], A([.062, .058, .043]) * (.4 + .6 * r)), palm_)
    pts = np.stack([root, c, c + grip @ A([0, -.15 * size, 0])])
    p.add(low, p.tone, skin(meat, pts.min(0) - .10, pts.max(0) + .10, .0070, 760 if sleeve != "long" else 600), "skin")
    m = a + (b - a) * .5
    folds = [(m + [-.09 * s, .03, -.05], m + [s * .07, .05, -.07], .017, .008), (m + [-.07 * s, -.05, -.07], m + [s * .08, -.02, -.07], .015, .007),
             (m + [s * .02, .00, .09], m + [s * .09, .05, .05], .017, .007)]
    if sleeve == "long":
        e = c - way * .028
        shape = blend(.02, limb([a, a + (b - a) * .55, b], A([.086, .086, .076]) * r), limb([b, b + (e - b) * .55, e], A([.076, .073, .064]) * r))
        folds += [(b + [-.06, .02, -.05], b + [.06, .02, -.05], .013, -.008), (b + [-.06, .05, -.04], b + [.06, .05, -.05], .013, .007), (b + way * .07 + [-.07, .03, 0], b + way * .06 + [.07, .02, 0], .014, .007)]
        ends = np.stack([a, b, e])
        p.add(part, color, skin(creased(shape, folds), ends.min(0) - .11, ends.max(0) + .11, .0108, 560), "cloth", tint)
        cuffed(p, part, cuff or lit(color, .15), e, way, .057 * r, .050, .017, wobble=.003, seed=int(3 + s))
    else:
        shape = limb([a, a + (b - a) * .55, b], A([.086, .090, .082]) * r)
        p.add(part, color, skin(creased(shape, folds), np.minimum(a, b) - .11, np.maximum(a, b) + .11, .0108, 380), "cloth", tint)
        cuffed(p, low, cuff or lit(color, .15), b + way * .026, way, .076 * r, .070, .020, wobble=.0035, seed=int(3 + s))
        if sleeve == "rolled2":
            cuffed(p, low, cuff or lit(color, .15), b + way * .062, way, .072 * r, .034, .014, wobble=.003, seed=int(5 + s))
    return shape, lambda q: A(q, float) @ grip.T + c


def coffee(p, part, at, up=Y, size=1.0, band="#73C6A0", straw="#FFF5DA", stripe="#4BA78A"):
    """An iced coffee to go: milk running down into the coffee, ice, a domed lid's rim and a striped straw."""
    up = unit(A(up, float))
    x = unit(np.cross(up, Z))
    rot = np.column_stack([x, up, np.cross(x, up)])
    at, k = A(at, float), size

    def pour(q, n):
        h = ((q - at) @ up) / k
        t = np.clip((h + .045 + .010 * np.sin(np.arctan2((q - at) @ rot[:, 2], (q - at) @ x) * 3)) / .06, 0, 1)[:, None]
        t = t * t * (3 - 2 * t)
        return (A(hex_rgb("#6B2F16")) * (1 - t) + A(hex_rgb("#E7B27C")) * t) / 255
    prof = [(0, -.072), (.030, -.072), (.034, -.068), (.037, -.03), (.0405, .01), (.044, .052)]
    dense = [(np.interp(t, np.arange(6), A(prof)[:, 0]), np.interp(t, np.arange(6), A(prof)[:, 1])) for t in np.linspace(0, 5, 14)]
    p.add(part, "#C98A55", turn(A(dense) * k, 18, rot, at), "gloss", pour)
    p.add(part, band, turn(A([(.036, -.036), (.0425, -.034), (.0455, .006), (.040, .008)]) * k, 18, rot, at), "satin")
    p.add(part, "#EAF7F4", turn(A([(.042, .046), (.0495, .047), (.0505, .054), (.0480, .060), (.040, .060)]) * k, 18, rot, at), "gloss")
    p.add(part, "#EDC79A", turn(A([(.043, .052), (.02, .055), (0, .056)]) * k, 14, rot, at), "gloss")
    for i, (u, v, h, t) in enumerate(((.018, .010, .062, .4), (-.016, .014, .066, 1.1), (.000, -.019, .064, .2), (-.004, .004, .083, .8))):
        c = at + rot @ A([u, h, v]) * k
        p.add(part, "#D5F1F5" if i % 2 else "#EFFBFC", skin(block(c, A([.0135, .0125, .0135]) * k, .004 * k, rot @ yaw(t) @ spin(t * .5)), c - .03 * k, c + .03 * k, .0055 * k, 80), "gloss")
    a, b = at + rot @ A([.012, .040, -.010]) * k, at + rot @ A([.036, .165, -.022]) * k
    q = np.linspace(0, 1, 9)[:, None]
    p.add(part, straw, sweep(a + (b - a) * q, .0066 * k, .0066 * k, 7, x), "satin")
    for t in (.35, .52, .69, .86):
        p.add(part, stripe, sweep(np.stack([a + (b - a) * t, a + (b - a) * (t + .035), a + (b - a) * (t + .07)]), .0075 * k, .0075 * k, 7, x), "satin")


# ---------------------------------------------------------------- Maple Brimble, who sells the coffee

def posy_brimble():
    orange, milk, hem = "#F67C39", "#FFF5DA", "#F3CF98"
    mint, jade, pine, sky = "#73C6A0", "#4BA78A", "#35766B", "#6FB4CF"
    silver, silver_lit, silver_dark = "#C9BCC6", "#E2D9DD", "#A595A6"
    elbow, wrist = A([.315, .672, -.120]), A([.232, .490, -.318])
    p = Folk("posy_brimble", "#F6BE92", "#EE6A55", wide=1.0, head=1.02, joints={"fore_r": elbow})
    solid = skull(1.02, 1.08, 1.05)
    front = face(p, solid, (1.15, 1.1, 1.1), True, .66, rings_=GOLD)
    Eyes(p, front, .074, .008, .042, .049, iris="#3E7F78", ink="#152A2B", lash="#4A3038", lashes=2, big=.88, pupil=.70, smile=.30)
    brows(p, front, silver_dark, [(.030, .088), (.056, .101), (.088, .095), (.114, .076)], .0125)
    mouth(p, front, "grin", .060, -.072, .050)
    for s in (-1, 1):  # Sixty years of smiling.
        for v, r in ((.014, .010), (-.002, .012), (-.018, .010)):
            p.add("head", lit(p.tone, -.20), front.line([(s * .130, v), (s * (.130 + r * .8), v + (v - 0) * .25), (s * (.130 + r * 1.7), v + (v - 0) * .7)], A([.0007, .0022, .0007]), .0006, 5), "skin")
        p.add("head", lit(p.tone, -.20), front.line([(s * .060, -.038), (s * .078, -.056), (s * .083, -.078)], A([.0007, .0024, .0007]), .0006, 5), "skin")
    # Hair: soft sweeps from under the brim, and the long coil at the back.
    mass = blend(.05, egg((0, 1.250, .030), (.222, .180, .200)), egg((.150, 1.150, .045), (.092, .120, .115)), egg((-.150, 1.150, .045), (.092, .120, .115)), egg((0, 1.12, .110), (.165, .130, .100)))
    cap_of_hair(p, mass, FACE_WINDOW, silver, 420)
    for i, (path, size) in enumerate((([(-26, 46), (-46, 32), (-60, 12), (-68, -6)], .040), ([(26, 54), (4, 42), (-24, 34), (-50, 17)], .042),
                                      ([(20, 54), (38, 40), (52, 24), (62, 4)], .042), ([(30, 52), (18, 40), (4, 33), (-10, 31)], .030))):
        strand(p, mass, path, size, (silver_lit, silver)[i % 2], lift=.010)
    for s in (-1, 1):
        strand(p, mass, [(s * 60, 30), (s * 74, 8), (s * 80, -12), (s * 82, -30)], .040, silver_lit, lift=.006)
        strand(p, mass, [(s * 84, 28), (s * 92, 4), (s * 96, -20), (s * 92, -42)], .044, silver, lift=.004)
        strand(p, mass, [(s * 112, 28), (s * 118, 0), (s * 124, -24), (s * 130, -46)], .046, silver_lit, lift=.004)
        strand(p, mass, [(s * 142, 26), (s * 148, -4), (s * 156, -28), (s * 166, -44)], .048, silver, lift=.004)
    strand(p, mass, [(180, 26), (182, -4), (178, -28), (174, -48)], .050, silver_lit, lift=.004)
    bun = A([0, 1.315, .262])
    p.add("head", silver, skin(egg(bun, (.088, .084, .066)), bun - .12, bun + .12, .0125, 170), "satin")
    a = np.linspace(0, 1, 30)
    for turn_at, tone in ((0, silver_lit), (pi, silver)):
        t = turn_at + a * 1.55 * 2 * pi
        r = np.interp(a, [0, .1, .6, 1], [.082, .080, .046, .010])
        q = bun + np.c_[r * np.cos(t), r * np.sin(t), .020 + .050 * a**.8]
        p.add("head", tone, sweep(q, .024 * np.interp(a, [0, .1, .85, 1], [.4, 1, .9, .4]), .021, 7, Z), "satin")
    beanie(p, mint, jade, "#8ED6B4", 1.0)
    # The orange jumper, and over it the pinafore of the trade.
    body = trunk(1.0, 1.0)
    top(p, body, orange)
    seat(p, body, sky, .50)
    roll_neck(p, "#FFE5B9")
    apron = gown(grow(body, .012), .27, .322, .86, .58)
    outer = wrap(p, apron, milk, .285, .592, lambda y: .060 + .25 * (.6 - y), True, .020, 1500,
                 [((s * x, .56, -.16), (s * x * 1.35, .27, -.25), .024, h) for s in (-1, 1) for x, h in ((.055, -.010), (.105, .016), (.155, -.010), (.205, .016))])
    a = np.radians(np.linspace(-249, 69, 61))
    edge_line(p, outer, np.c_[.30 * np.cos(a), np.full(61, .295), .255 * np.sin(a)], hem, .011, .002)
    chest = Face.on(grow(body, .002), (0, .72, 0))
    bib = poly([(-.128, -.135), (.128, -.135), (.108, .098), (-.108, .098)], .028, 4)
    p.add("torso", milk, chest.inlay(bib, .018, .08, (0, .4, .75)))
    p.add("torso", hem, chest.line(closed(bib * [.985, .985]), .0062, .015, 6))
    p.add("torso", lit(hem, -.25), chest.stitches(closed(bib * .87), .0021, .3, .017, .0185))
    waist, out = ring_on(grow(body, .024), (0, .585, 0), n=37)
    p.add("torso", mint, loop(waist, .021, .010, 5, out))
    for k in (-1, 1):
        q, away = ring_on(grow(body, .033), (0, .585 + k * .015, 0), n=37)
        p.add("torso", jade, loop(q, .0040, .0036, 4, away))
    for s in (-1, 1):  # Straps over the shoulders, crossed behind.
        q = A([(s * .092, .815, -.17), (s * .112, .885, -.10), (s * .118, .925, .00), (s * .080, .870, .13), (-s * .01, .750, .19), (-s * .085, .610, .20)])
        q = smooth_path(q, 4)
        shape = grow(body, .010)
        q = settle(shape, q, 30)
        n = slope(shape, q, 2e-3)
        p.add("torso", milk, sweep(q, .024, .0085, 6, n))
        at, n = chest.at(s * .092, .080)
        button(p, "torso", GOLD, "#A15131", at[0] + n[0] * .024, n[0], .021)
    bow_tie(p, "torso", mint, (0, .585, .232), np.eye(3) @ yaw(pi), .080)
    pocket = poly([(-.080, -.052), (.080, -.052), (.084, .046), (-.084, .046)], .022, 4)
    low = Face.on(outer, (.0, .47, 0))
    p.add("torso", mint, low.inlay(pocket, .014, .10, (0, .5, .8)))
    p.add("torso", "#AFE6BF", low.line([(-.082, .042), (0, .040), (.082, .042)], .0085, .013, 6))
    p.add("torso", pine, low.stitches(A(pocket)[np.r_[0:len(pocket) // 2 + 1]] * .86, .0021, .3, .017, .0145))
    for i, (u, tip, tone) in enumerate(((-.048, -.060, jade), (-.030, -.024, "#FFF5DA"), (-.012, -.004, jade))):  # Mint straws, always to hand.
        a, b = low.at([u, tip], [.030, .118])[0]
        p.add("torso", tone, sweep(np.stack([a + [0, 0, -.012], (a + b) / 2 + [0, 0, -.018], b + [0, 0, -.022]]), .0072, .0072, 7, X), "satin")
    # Both hands lie on the counter; the right one comes up to wave from the elbow.
    arm(p, 1, elbow, wrist, (-.18, -.10, -1), (0, -1, .10), orange, "rolled", "#FFE5B9", (.10, .08, .10, .14), 1.30, .22, .12, fore="fore_r")
    arm(p, -1, elbow * [-1, 1, 1], wrist * [-1, 1, 1], (.30, -.10, -1), (0, -1, .10), orange, "rolled", "#FFE5B9", (.12, .10, .13, .18), 1.30, .22, .10)
    for s in (-1, 1):
        leg(p, s, sky, WALNUT, "#3F251B", "#A15131", GOLD, lit(sky, .3), stitch="#3E7F9C")
    return p


def button(p, part, color, rim, at, n, r):
    n = unit(A(n, float))
    x = unit(np.cross(Y if abs(n[1]) < .9 else X, n))
    rot = np.column_stack([x, n, np.cross(x, n)])
    p.add(part, rim, turn(A([(0, -.004), (1.12, -.004), (1.18, .10), (1.0, .26), (.7, .28)]) * [r, r], 14, rot, at), "satin")
    p.add(part, color, turn(A([(.80, .20), (.74, .36), (.45, .44), (0, .46)]) * [r, r], 14, rot, at), "metal")


def roll_neck(p, color, y=.935, r=.112, thick=.034, z=.006):
    a = np.linspace(0, 2 * pi, 25)
    for k, (dy, dr, t) in enumerate(((0, .012, 1.0), (.034, 0, .82))):
        q = np.c_[(r + dr) * np.cos(a), y + dy - .010 * np.sin(-a) * .8 + .004 * np.sin(a * 3 + k), (r + dr) * np.sin(a) * .94 + z]
        pos, nor, idx = loop(q, thick * t, thick * t * .8, 8)
        p.add("torso", color, (pos, nor, idx))


def beanie(p, color, dark, pale, size=1.0, bobble=None):
    """A knitted hat with real ribs and a folded brim, low on the forehead at the front and high behind."""
    lean = pitch(.20)
    c = A([0, 1.330, .030])
    n = 48
    a = np.arange(n) * 2 * pi / n
    rib = 1 + .020 * np.cos(a * 16)
    rows = []
    for h, r in ((-.030, .222), (.030, .226), (.085, .205), (.128, .160), (.156, .100), (.168, .040)):
        k = r * (1 + (rib - 1) * min(1, r / .1))
        rows.append(np.c_[k * np.cos(a), np.full(n, h), k * np.sin(a) * .95] @ lean.T * size + c)
    rows.append(np.repeat((A([[0, .170, 0]]) @ lean.T * size + c), n, 0))
    shade = lambda q, m: .80 + .20 * (np.cos(np.arctan2((q - c) @ lean[:, 2] / .95, (q - c) @ lean[:, 0]) * 16) > -.2)
    p.add("head", color, sheet(rows, True, None, lean @ Y, c), "cloth", shade)
    rows = []
    for h, r in ((-.052, .214), (-.056, .236), (-.030, .250), (.008, .250), (.030, .238), (.026, .220)):
        k = r * (1 + .024 * np.cos(a * 16 + pi / 8))
        rows.append(np.c_[k * np.cos(a), np.full(n, h) , k * np.sin(a) * .95] @ lean.T * size + c)
    p.add("head", pale, sheet(rows, True, None, None, c), "cloth", lambda q, m: .82 + .18 * (np.cos(np.arctan2((q - c) @ lean[:, 2] / .95, (q - c) @ lean[:, 0]) * 16 + pi / 8) > -.2))
    if bobble:
        at = c + lean @ A([0, .205, 0])
        p.add("head", bobble, skin(lambda q: ball(at, .052)(q) + .006 * np.sin(q[:, 0] * 130) * np.sin(q[:, 1] * 130) * np.sin(q[:, 2] * 130), at - .08, at + .08, .011, 260))


# ---------------------------------------------------------------- Odalys Brandt, near the end of the night shift

def odalys():
    navy, amber, coat, seam = "#2C4A6E", "#F2A93B", "#E3DCCB", "#A39C8E"
    hair, hair_lit, slate = "#33211F", "#553731", "#4A5568"
    p = Folk("odalys", "#D99A6C", "#CF5A48", hip=.485, wide=.86, head=.985)
    solid = skull(.96, .94, .95, .004)
    front = face(p, solid, (.95, 1.0, 1.0), True, .42, rings_="#E9E2D0")
    Eyes(p, front, .072, .006, .042, .049, iris="#6A3F1E", ink="#1E100B", lash="#2A1614", lashes=2, big=.90, pupil=.70, lid=.66, look=(-.004, -.006), line=.0060)
    brows(p, front, hair, [(.026, .074), (.054, .084), (.086, .074), (.113, .054)], .0120)
    for s in (-1, 1):  # The night shows under the eyes.
        p.add("head", lit(p.tone, -.24), front.line([(s * .040, -.050), (s * .066, -.060), (s * .096, -.050)], A([.0008, .0034, .0008]), .0006, 5), "skin")
        p.add("head", lit(p.tone, -.20), front.line([(s * .036, .046), (s * .070, .055), (s * .110, .040)], A([.0008, .0028, .0008]), .0008, 5), "skin")
    mouth(p, front, "smile", .046, -.070, lean=.007)
    mass = blend(.05, egg((0, 1.258, .034), (.216, .180, .200)), egg((.140, 1.15, .050), (.092, .130, .115)), egg((-.140, 1.15, .050), (.092, .130, .115)), egg((0, 1.12, .115), (.150, .130, .095)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 460)
    part = 26  # The parting sits over her right eye.
    for i, (path, size) in enumerate((([(part, 78), (2, 56), (-26, 42), (-50, 24), (-64, 4)], .046), ([(part, 70), (14, 50), (-8, 38), (-34, 27)], .034),
                                      ([(part, 78), (44, 54), (58, 32), (68, 8)], .044), ([(part, 84), (-40, 66), (-66, 42), (-80, 14)], .050),
                                      ([(part, 86), (72, 60), (82, 36), (90, 10)], .048))):
        strand(p, mass, path, size, (hair_lit, hair)[i % 2], lift=.006)
    for s in (-1, 1):  # Swept back to the knot, not very tidily.
        for i, (a, e) in enumerate(((78, 6), (84, -16), (88, -36))):
            strand(p, mass, [(s * a, e + 16), (s * (a + 24), e + 2), (s * (a + 54), e - 6), (s * 166, -18 - i * 6)], .046, (hair_lit, hair)[i % 2], lift=.004)
        for i, a in enumerate((104, 132, 160)):
            strand(p, mass, [(s * a * .6, 80), (s * a, 58), (s * (a + 8), 28), (s * 168, -6)], .054, (hair, hair_lit)[i % 2], lift=.004)
        p.add("head", hair_lit, lock([(s * .172, 1.215, -.105), (s * .196, 1.140, -.118), (s * .190, 1.060, -.112), (s * .212, 1.000, -.118)], .017, .7, 3, 6, X * s, groove=.07), "satin")
    knot = A([0, 1.095, .232])
    p.add("head", hair, skin(egg(knot, (.070, .064, .056)), knot - .1, knot + .1, .0125, 130), "satin")
    a = np.linspace(0, 1, 26)
    for t0, tone in ((0, hair_lit), (pi, hair)):
        t = t0 + a * 1.35 * 2 * pi
        r = np.interp(a, [0, .1, .6, 1], [.066, .064, .038, .010])
        p.add("head", tone, sweep(knot + np.c_[r * np.cos(t), r * np.sin(t), .018 + .046 * a**.8], .021 * np.interp(a, [0, .1, .85, 1], [.4, 1, .9, .4]), .018, 7, Z), "satin")
    for end in ([(-.03, 1.13, .27), (-.085, 1.19, .30), (-.13, 1.20, .31)], [(.04, 1.05, .27), (.08, .985, .30), (.13, .955, .30)], [(.0, 1.05, .27), (-.035, .98, .295), (-.03, .935, .32)]):
        p.add("head", hair, lock(end, .016, .7, 3, 6, Z, groove=.07), "satin")
    pen(p, "head", (.125, 1.170, .235), (-.150, 1.020, .285), "#F2C233")
    # The dispatch jersey, striped, with a knitted neck.
    body = trunk(.86, .92)
    top(p, body, navy, folds=[])
    bands(p, body, amber, (.555, .625, .695, .765, .835), .0125)
    seat(p, body, slate, .497)
    a = np.linspace(0, 2 * pi, 25)
    p.add("torso", amber, loop(np.c_[.094 * np.cos(a), .928 + .006 * np.sin(a) , .090 * np.sin(a) + .004], .021, .017, 8))
    belt, out = ring_on(grow(body, .002), (0, .500, 0), n=33)
    p.add("torso", "#6A3D28", loop(belt, .020, .009, 5, out), "satin")
    buckle(p, "torso", "#D9B25A", Face.on(grow(body, .010), (0, .500, 0)).frame(0, 0), .046, .050, .0052)
    # The lab coat hangs open.
    shape = gown(grow(body, .020), .24, .262, .84, .60)
    gap = lambda y: np.interp(y, [.24, .50, .74, .93], [.150, .112, .078, .100])
    outer = wrap(p, shape, coat, .235, .925, gap, False, .019, 1500,
                 [((s * x, .56, -.10), (s * x * 1.15, .22, -.17), .024, h) for s in (-1, 1) for x, h in ((.19, .010), (.245, -.009))]
                 + [((x, .56, .15), (x * 1.2, .22, .22), .026, h) for x, h in ((-.13, .012), (-.065, -.010), (0, .013), (.065, -.010), (.13, .012))]
                 + wrinkles(.86)[2:4])
    for s in (-1, 1):
        y = np.linspace(.246, .905, 22)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(22, -.20)], coat, .0085, -.004)
        lapel(p, outer, s, coat, seam, gap)
        flank = Face.on(outer, (s * .20, .44, 0), yaw(-s * .72))
        box = poly([(-.052, -.060), (.052, -.060), (.052, .050), (-.052, .050)], .014, 3)
        p.add("torso", coat, flank.inlay(box, .012, .10, (0, .5, .8)))
        p.add("torso", lit(seam, .2), flank.line([(-.052, .040), (0, .038), (.052, .040)], .0055, .011, 6))
        p.add("torso", seam, flank.stitches(A(box)[:9] * .86, .0019, .3, .016, .0125))
    a = np.radians(np.linspace(-58, 238, 49))
    edge_line(p, outer, np.c_[.27 * np.cos(a), np.full(49, .246), .22 * np.sin(a)], coat, .0095, .0)
    p.add("torso", coat, collar_roll(.120, .946, .026))
    back = Face.on(outer, (0, .62, 0), yaw(pi))
    p.add("torso", coat, back.inlay(poly([(-.115, -.022), (.115, -.022), (.115, .022), (-.115, .022)], .014, 3), .011, .12, (0, .5, .8)))
    for u in (-.095, .095):
        p.add("torso", navy, back.dot(u, 0, .012, .016, sides=10), "satin")
    chest = Face.on(outer, (0, .72, 0))
    badge(p, chest, (-.128, .010), navy, amber)
    for u, tone in ((.122, "#C94F3D"), (.140, "#2F7F8F")):
        a_, b_ = chest.at([u, u], [.005, .062])[0]
        p.add("torso", tone, sweep(np.stack([a_, (a_ + b_) / 2, b_]) - [0, 0, .008], .0062, .0062, 6, X), "satin")
    slot = poly([(-.036, -.040), (.036, -.040), (.036, .022), (-.036, .022)], .010, 3) + [.130, .0]
    p.add("torso", coat, chest.inlay(slot, .013, .10, (0, .6)))
    p.add("torso", seam, chest.stitches(closed(A([.130, -.009]) + (slot - [.130, -.009]) * .82), .0018, .3, .014, .0135))
    headset(p, "#39414F", amber, "#D7DCE2")
    # One hand on her hip, the other with the form.
    arm(p, -1, (-.345, .690, .055), (-.236, .575, -.078), (.42, -.42, -.80), (1, .1, .35), coat, "rolled2", coat, (.30, .34, .38, .42), 1.22, .55, .05, 1.0, .92)
    _, hold = arm(p, 1, (.300, .672, -.030), (.205, .640, -.225), (-.62, .10, -.78), (-.10, 1, .15), coat, "rolled2", coat, (.16, .16, .18, .22), 1.22, .30, .07, 1.0, .92)
    clipboard(p, hold((-.028, -.085, 0)))
    for s in (-1, 1):
        leg(p, s, slate, "#33506B", "#E9E2D0", amber, CREAM, lit(slate, .2), tall=.165, wide=.94, shoe=.98, stitch="#7E8CA3")
    return p


def pen(p, part, a, b, color, r=.0075):
    a, b = A(a, float), A(b, float)
    w = unit(b - a)
    q = np.stack([a, a + w * .01, (a + b) / 2, b - w * .026, b - w * .002])
    p.add(part, color, sweep(q[:4], A([r * .8, r, r, r]), None, 6, Y), "satin")
    p.add(part, "#F2CF9C", sweep(np.stack([q[3], (q[3] + q[4]) / 2, q[4]]), A([r, r * .55, r * .15]), None, 6, Y), "satin")


def lapel(p, outer, s, color, seam, gap, y0=.690, y1=.915, wide=.050):
    f = Face.on(outer, (0, 0, 0))
    g = lambda y: float(gap(A(y)))
    line = [(s * (g(y0) + .002), y0), (s * (g(.80) + wide * .95), .800), (s * (g(.83) + wide * .62), .822), (s * (g(.85) + wide * 1.0), .858), (s * (g(y1) + .030), y1), (s * (g(y1) - .010), y1), (s * (g(.80) - .003), .80)]
    line = line if s > 0 else line[::-1]
    o = poly(line, .008, 2)
    p.add("torso", color, f.inlay(o, .014, .10, (0, .6), middle=(s * (g(.82) + wide * .42), .815)))
    c = A([s * (g(.82) + wide * .42), .815])
    p.add("torso", seam, f.stitches(closed(c + (o - c) * .82), .0018, .3, .016, .0145))


def collar_roll(r, y, size, start=-40, end=220, z=.012):
    """A folded collar standing round the back of the neck, open in front."""
    a = np.radians(np.linspace(start, end, 25))
    q = np.c_[r * np.cos(a), y + .022 * np.sin(a) - .010, r * np.sin(a) * .95 + z]
    w = size * np.interp(np.linspace(0, 1, 25), [0, .12, .88, 1], [.45, 1, 1, .45])
    lean = unit(np.c_[np.cos(a) * .8, np.full(25, .55), np.sin(a) * .8])
    return sweep(q, w, w * .42, 8, lean)


def badge(p, front, at, color, band):
    at = A(at, float)
    p.add("torso", "#FFFDF4", front.inlay(poly(A([(-.030, -.040), (.030, -.040), (.030, .036), (-.030, .036)]) + at, .007, 2), .012, .08, (0, .7)), "satin")
    p.add("torso", band, front.inlay(poly(A([(-.027, .012), (.027, .012), (.027, .032), (-.027, .032)]) + at, .004, 1), .0140, .08, (0,)), "satin")
    p.add("torso", "#D99A6C", front.dot(at[0], at[1] - .006, .0105, .0155, sides=8), "satin")
    for v, w in ((-.024, .020), (-.032, .014)):
        p.add("torso", color, front.line([(at[0] - w, at[1] + v), (at[0], at[1] + v), (at[0] + w, at[1] + v)], .0022, .0126, 4), "satin")
    p.add("torso", "#8E959E", front.dot(at[0], at[1] + .042, .0085, .017, sides=8), "metal")


def headset(p, dark, pad, metal):
    a = np.radians(np.linspace(-46, 226, 31))
    q = np.c_[.142 * np.cos(a), .952 + .012 * np.sin(a), .140 * np.sin(a) + .004]
    p.add("torso", dark, sweep(q, .017, .008, 6, unit(np.c_[np.cos(a), np.zeros(31), np.sin(a)])), "satin")
    for s in (-1, 1):
        c, n = A([s * .108, .918, -.140]), unit(A([s * .50, .20, -1]))
        x = unit(np.cross(Y, n))
        rot = np.column_stack([x, n, np.cross(x, n)])
        p.add("torso", pad, turn(A([(.026, -.030), (.045, -.026), (.050, -.012), (.045, .000), (.030, .002)]), 18, rot, c))
        p.add("torso", dark, turn(A([(.040, -.004), (.044, .006), (.040, .017), (.024, .023), (0, .024)]), 18, rot, c), "satin")
        p.add("torso", metal, turn(A([(.018, .020), (.018, .027), (0, .029)]), 12, rot, c), "metal")
    q = smooth_path([(.140, .905, -.150), (.158, .860, -.190), (.120, .825, -.225), (.070, .822, -.238)], 4)
    p.add("torso", dark, sweep(q, .0058, .0058, 6, X), "satin")
    p.add("torso", pad, skin(egg(q[-1], (.021, .015, .015)), q[-1] - .04, q[-1] + .04, .008, 70))


def clipboard(p, at):
    rot = yaw(.22) @ pitch(-1.05)
    c = at + rot @ A([-.030, .045, .0]) + [0, .012, 0]
    part = "arm_r__Form"
    f, _ = plate(p, part, c, rot, (.088, .118), .0070, "#8A5A33")
    f = Face(lambda u, v, g=f: (g.at(u, v)[0] + rot @ Z * .0070, g.at(u, v)[1]))
    p.add(part, "#FFFDF2", f.inlay(poly([(-.076, -.106), (.076, -.106), (.076, .088), (-.076, .088)], .004, 1), .0035, .03, (0, .7), sink=0), "satin")
    p.add(part, "#2C4A6E", f.inlay(poly([(-.064, .056), (.020, .056), (.020, .076), (-.064, .076)], .003, 1), .0050, .05, (0,), sink=0), "satin")
    p.add(part, "#D9503B", f.line(closed(oval((.044, .056), .018, .018, 12)), .0028, .004, 4), "satin")
    for i, v in enumerate((.034, .014, -.006, -.026, -.046, -.066)):
        p.add(part, "#8C96A6", f.line([(-.062, v), (0, v), ((.060, .040, .056, .030, .060, .018)[i], v)], .0024, .0036, 4), "satin")
    p.add(part, "#C9CED6", f.inlay(poly([(-.036, .092), (.036, .092), (.028, .120), (-.028, .120)], .006, 2), .013, .12, (0, .7), sink=0), "metal")


# ---------------------------------------------------------------- the customers

def cust_elder(which):
    a = which == "a"
    k = dict(skin="#8E5636", warm="#B5442F", hair="#EDE6DE", hair_lit="#FFFAF2", knit="#A93F3A", knit_lit="#D9A441", shirt="#F3E3C2", legs="#5C5470", boot="#4B352B") if a else \
        dict(skin="#F2C09B", warm="#E46A5B", hair="#F1E7EA", hair_lit="#FFFFFF", knit="#6F5AA8", knit_lit="#F0B9C8", shirt="#CFE3DC", legs="#7A5A4A", boot="#7C3550")
    p = Folk("cust_elder_" + which, k["skin"], k["warm"], hip=.40, wide=.94, head=1.0, nod=(0, -.045, -.085), bow=.10)
    solid = skull(1.0, 1.02 if a else 1.05, 1.0)
    front = face(p, solid, (1.35, 1.2, 1.25) if a else (1.1, 1.05, 1.1), True, .5, rings_=None if a else "#F2B53C")
    Eyes(p, front, .073, .008, .038, .043, iris="#3D2616" if a else "#4E7FA8", ink="#150C09", lash="#33211C", lashes=0 if a else 2, big=.90, pupil=.72, smile=.35, lid=.86)
    brows(p, front, k["hair"], [(.028, .080), (.056, .096), (.090, .090), (.118, .064)], .0170 if a else .0110)
    line = lit(p.tone, -.22)
    for s in (-1, 1):
        for v, e in ((.010, .010), (-.010, .012), (-.028, .010)):
            p.add("head", line, front.line([(s * .124, v), (s * .134, v * 1.3), (s * .142, v * 1.7)], A([.0007, .0024, .0007]), .0006, 5), "skin")
        p.add("head", line, front.line([(s * .034, .134), (s * .0, .139), (-s * .034, .134)], A([.0007, .0024, .0007]), .0006, 5), "skin")
    if a:
        mouth(p, front, "smile", .040, -.086)
        for s in (-1, 1):  # A grand white moustache.
            for i, (end, size) in enumerate((((.112, -.066), .027), ((.098, -.092), .024))):
                u = A([(.004, -.050 - i * .008), (.040, -.056 - i * .012), (.078, -.076 - i * .006), end])
                q, n = front.at(u[:, 0] * s, u[:, 1])
                p.add("head", (k["hair_lit"], k["hair"])[i], lock(q + n * [[.010], [.017], [.014], [.012]], size, .62, 3, 7, n.mean(0), groove=.08), "satin")
        mass = blend(.05, egg((0, 1.225, .038), (.212, .150, .185)), egg((0, 1.13, .10), (.168, .110, .105)))
        cap_of_hair(p, mass, blend(.05, FACE_WINDOW, egg((0, 1.20, -.14), (.30, .22, .13))), k["hair"], 300)
        for s in (-1, 1):
            for i, d in enumerate((82, 104, 126, 150, 172)):
                strand(p, mass, [(s * (d - 6), 14), (s * d, -8), (s * (d + 3), -30), (s * (d + 8), -46)], .040, (k["hair_lit"], k["hair"])[i % 2], lift=.003)
        flat_cap(p, "#5F6B52", "#8C9A72", "#3F4837")
    else:
        mouth(p, front, "grin", .046, -.078, .034)
        glasses(p, front, "#B5434F")
        mass = blend(.05, egg((0, 1.262, .032), (.222, .180, .202)), egg((0, 1.13, .10), (.190, .110, .110)))
        cap_of_hair(p, mass, FACE_WINDOW, k["hair"], 380)
        spots = [(d, 40) for d in range(-55, 60, 27)] + [(s * d, e) for s in (-1, 1) for d, e in ((74, 22), (80, -6), (84, -32), (104, 8), (108, -20), (112, -44), (132, 14), (136, -14), (144, -42), (164, 0), (166, -30))]
        spots += [(d, 66) for d in (-60, 0, 60, 120, 180)] + [(d, 38) for d in (90, 120, 150, 180, 210, 240, 270)]
        for i, at in enumerate(spots):
            q, n = lay(mass, [at], .004)
            p.add("head", (k["hair_lit"], k["hair"])[i % 2], snail(q[0], n[0], .058, 1 if i % 3 else -1, i * 1.7, 1.25, 12, 5), "satin")
    body = trunk(.94, .98, .015, .045)
    top(p, body, k["shirt"], tris=460)
    # A buttoned cardigan, with a pattern of diamonds or a band of flowers.
    shape = gown(grow(body, .018), .40, .262, .86, .62)
    gap = lambda y: np.interp(y, [.40, .74, .92], [.006, .008, .088])

    outer = wrap(p, shape, k["knit"], .405, .915, gap, False, .020, 1300, wrinkles(.94)[2:4])
    for i, t in enumerate(np.radians([-150, -118, -86, -52, 52, 86, 118, 150, 180])):
        g = Face.on(outer, (0, .648, 0), yaw(t))
        p.add("torso", k["knit_lit"], g.inlay(A([(0, -.036), (.024, 0), (0, .036), (-.024, 0)]), .0045, .06, (0, .6)))
        p.add("torso", k["shirt"], g.inlay(A([(0, -.015), (.010, 0), (0, .015), (-.010, 0)]), .0062, .06, (0, .6)))
    for s in (-1, 1):
        y = np.linspace(.415, .900, 18)
        edge_line(p, outer, np.c_[s * (gap(y) + .012), y, np.full(18, -.22 + .0)], lit(k["knit"], -.18), .013, .001, depth=.006)
        flank = Face.on(outer, (s * .125, .50, 0), yaw(-s * .30))
        box = poly([(-.046, -.045), (.046, -.045), (.046, .038), (-.046, .038)], .012, 3)
        p.add("torso", k["knit"], flank.inlay(box, .012, .10, (0, .5, .8)))
        p.add("torso", lit(k["knit"], -.18), flank.line([(-.046, .034), (0, .032), (.046, .034)], .008, .011, 6))
    f = Face.on(outer, (.008, 0, 0))
    for y in (.45, .53, .61, .69, .77):
        q, n = f.at(0, y)
        button(p, "torso", "#E9D3A4", "#7A4A2C", q[0] + n[0] * .006, n[0], .0155)
    a_ = np.radians(np.linspace(0, 360, 41))
    edge_line(p, outer, np.c_[.27 * np.cos(a_), np.full(41, .413), .23 * np.sin(a_)], lit(k["knit"], -.18), .013, .0)
    p.add("torso", k["shirt"], collar_roll(.108, .925, .026, z=-.020))
    if a:
        bow_tie(p, "torso", "#D9A441", (0, .880, -.168), np.eye(3), .052, tails=False)
    else:
        a_ = np.radians(np.linspace(-200, 20, 25))  # A string of beads.
        for t in a_[::2]:
            q, n = Face.on(grow(body, .004), (0, .90, 0)).at(.088 * np.cos(t), .062 * np.sin(t))
            p.add("torso", "#F0B9C8", skin(ball(q[0] + n[0] * .008, .0135), q[0] + n[0] * .008 - .02, q[0] + n[0] * .008 + .02, .0075, 40), "gloss")
    # Both hands on the stick in front.
    grip_at = A([.030, .545, -.335])
    arm(p, 1, (.300, .640, -.085), grip_at + [.040, .062, .062], (-.42, -.30, -.85), (-.25, -1, .1), k["knit"], "long", lit(k["knit"], -.18), (.55, .58, .62, .66), 1.24, .55, .04, 1.05, .95)
    arm(p, -1, (-.300, .650, -.080), grip_at + [-.085, .092, .050], (.72, -.22, -.62), (.10, -1, -.1), k["knit"], "long", lit(k["knit"], -.18), (.42, .46, .50, .55), 1.24, .35, .04, 1.05, .95)
    lift = -p.up
    stick = smooth_path([(.030, .012 + lift, -.365), (.030, .25, -.350), (.030, .47, -.336), (.030, .545, -.331)], 3)
    p.add("arm_r__Stick", "#8A5A33", sweep(stick, .0150, .0150, 9, X), "satin")
    p.add("arm_r__Stick", "#2E2723", turn(A([(0, 0), (.020, 0), (.022, .008), (.020, .038), (.014, .040)]), 12, np.eye(3), (.030, lift, -.365)), "satin")
    p.add("arm_r__Stick", GOLD, turn(A([(.014, 0), (.021, .002), (.021, .024), (.014, .026)]), 12, np.eye(3), (.030, .470, -.336)), "metal")
    p.add("arm_r__Stick", "#6B4226", sweep(smooth_path([(.030, .500, -.262), (.030, .522, -.285), (.030, .545, -.331), (.030, .535, -.385), (.030, .505, -.402)], 4), A([.016] + [.0225] * 15 + [.015]), None, 9, X), "satin")
    for s in (-1, 1):
        leg(p, s, k["legs"], k["boot"], "#2C2220", lit(k["boot"], .3), CREAM, lit(k["legs"], .12), tall=.15)
    return p


def flat_cap(p, color, pale, dark):
    lean = pitch(-.10)
    c = A([0, 1.345, .012])
    top_ = blend(.04, egg(c + [0, .012, .020], (.222, .078, .205), lean), egg(c + [0, -.004, -.110], (.165, .052, .110), lean))
    top_ = keep(.012, top_, lambda q: (c[1] - .040 - q[:, 1]) + (q[:, 2] - c[2]) * .10)

    p.add("head", color, skin(creased(top_, [((0, 1.43, -.20), (0, 1.42, .16), .010, -.004)]), c - [.27, .1, .27], c + [.27, .14, .27], .0125, 520))
    for x in (-.150, -.090, -.030, .030, .090, .150):  # A windowpane check, stitched on.
        z = np.linspace(-.13, .19, 9) * (1 - 1.6 * x * x / .05 * .2)
        edge_line(p, top_, np.c_[np.full(9, x), np.full(9, 1.42), z], pale, .0034, .0006, part="head")
    for z in (-.100, -.040, .020, .080, .140):
        x = np.linspace(-.185, .185, 11)
        edge_line(p, top_, np.c_[x, 1.42 - 1.2 * x * x, np.full(11, z)], pale, .0034, .0006, part="head")
    a = np.linspace(0, pi, 17)
    grid = []
    for k, drop in ((.92, .0), (1.06, -.004), (1.20, -.014), (1.30, -.030)):
        grid.append(np.c_[.160 * k * np.cos(a), 1.318 + drop + .0 * a, -.075 - .150 * k * np.sin(a)**.9])
    p.add("head", dark, cloth(A(grid), .014))
    q = c + A([0, .092, .010])
    p.add("head", color, skin(egg(q, (.020, .011, .020)), q - .035, q + .035, .009, 60))


def cust_parent(which):
    a = which == "a"
    k = dict(skin="#F4BD93", warm="#E9604F", hair="#B4491F", hair_lit="#D96A2B", shirt="#F4EBD8", band="#3E8E8B", bib="#3F5F9A", boot="#D9A02F", pram="#C9503F", inside="#F6DDB4", hat="#73C6A0") if a else \
        dict(skin="#6F412A", warm="#A63E2E", hair="#1F1614", hair_lit="#3B2A25", shirt="#E3A436", band="#B97A1E", bib="#4E6B4A", boot="#7A3B2A", pram="#3F7F92", inside="#FBE6C0", hat="#F2C233")
    p = Folk("cust_parent_" + which, k["skin"], k["warm"], hip=.47 if a else .50, wide=.86 if a else .98, head=.98, bow=.06)
    solid = skull(.98, 1.0, .96) if a else skull(1.0, .97, 1.12, .004)
    front = face(p, solid, (.9, .95, .95) if a else (1.2, 1.05, 1.0), True, .5, "#C5703F" if a else None, "#73C6A0" if a else None)
    Eyes(p, front, .074, .008, .042, .049, iris="#4F8A4C" if a else "#4A2A18", ink="#17120C", lash="#3A1B12" if a else "#140C0A", lashes=3 if a else 0, big=.88, pupil=.70, look=(0, -.010))
    brows(p, front, k["hair"], [(.028, .082), (.056, .094), (.088, .088), (.114, .068)], .0110 if a else .0150)
    mouth(p, front, "grin", .050, -.074, .038)
    if a:
        mass = blend(.05, egg((0, 1.258, .034), (.218, .182, .202)), egg((0, 1.13, .10), (.178, .130, .105)))
        cap_of_hair(p, mass, FACE_WINDOW, k["hair"], 440)
        for i, (path, size) in enumerate((([(-20, 70), (4, 48), (28, 36), (54, 20), (66, 0)], .046), ([(-20, 74), (-40, 48), (-56, 28), (-66, 4)], .044),
                                          ([(-18, 64), (-6, 46), (12, 36), (32, 31)], .030), ([(-20, 80), (40, 62), (66, 40), (80, 14)], .050), ([(-20, 82), (-60, 58), (-76, 34), (-86, 8)], .048))):
            strand(p, mass, path, size, (k["hair_lit"], k["hair"])[i % 2], lift=.006)
        for s in (-1, 1):
            for i, (d, e) in enumerate(((80, 0), (86, -24), (92, -44))):
                strand(p, mass, [(s * d, e + 10), (s * (d + 26), e + 14), (s * (d + 56), e + 26), (s * 172, 22 - i * 4)], .046, (k["hair_lit"], k["hair"])[i % 2], lift=.004)
            for i, d in enumerate((110, 146)):
                strand(p, mass, [(s * d * .5, 84), (s * d, 66), (s * (d + 10), 46), (s * 172, 26)], .056, (k["hair"], k["hair_lit"])[i % 2], lift=.004)
        root = A([0, 1.300, .245])  # A high tail, tied with a teal band.
        for i, (x, y, z, size) in enumerate(((0, .0, .02, .062), (-.052, -.03, .0, .050), (.052, -.03, .0, .050), (-.026, -.06, -.02, .046), (.028, -.07, -.02, .046))):
            p.add("head", (k["hair_lit"], k["hair"])[i % 2], lock([root, root + [x * .5, .050 + y * .2, .070], root + [x * 1.3, -.045 + y, .130 + z], root + [x * 1.5, -.190 + y, .130 + z], root + [x * 1.1 + .02, -.300 + y, .165 + z]], size, .7, 3, 7, Z, belly=.45, groove=.08), "satin")
        t = np.linspace(0, 2 * pi, 17)
        p.add("head", k["band"], loop(root + np.c_[.040 * np.cos(t), .040 * np.sin(t), .016 + 0 * t] @ pitch(.3).T, .015, .013, 6, Z))
    else:
        mass = blend(.04, egg((0, 1.250, .022), (.202, .172, .190)), egg((0, 1.14, .07), (.184, .120, .112)))
        curls = lambda q: mass(q) + .0045 * np.sin(q[:, 0] * 120) * np.sin(q[:, 1] * 120) * np.sin(q[:, 2] * 120)
        p.add("head", k["hair"], skin(cut(.010, curls, blend(.05, egg((0, 1.13, -.20), (.178, .185, .17)), egg((0, 1.235, -.22), (.150, .080, .14)))), (-.3, .98, -.25), (.3, 1.48, .28), .0100, 1000), "cloth")
        beard = keep(.010, grow(solid, .010), lambda q: q[:, 1] - 1.112 - .9 * np.maximum(np.abs(q[:, 0]) - .105, 0), lambda q: q[:, 2] + .030)
        beard = cut(.010, beard, egg((0, 1.086, -.20), (.066, .042, .12)), egg((0, 1.150, -.20), (.110, .030, .12)))
        wool = lambda q: beard(q) + .003 * np.sin(q[:, 0] * 150) * np.sin(q[:, 1] * 150) * np.sin(q[:, 2] * 150)
        p.add("head", k["hair"], skin(wool, (-.25, .94, -.26), (.25, 1.24, .06), .0085, 900), "cloth")
        for s in (-1, 1):
            u = A([(.006, -.046), (.030, -.050), (.054, -.062), (.066, -.078)])
            q, n = front.at(u[:, 0] * s, u[:, 1])
            p.add("head", k["hair"], lock(q + n * .003, .0125, .6, 3, 6, n.mean(0)), "cloth")
    body = trunk(.86, .92) if a else trunk(.98, .98, .012)
    top(p, body, k["shirt"], tris=640, folds=[] if a else None)
    if a:
        bands(p, body, k["band"], (.665, .725, .785, .845), .0115)
    if a:
        t = np.linspace(0, 2 * pi, 25)
        p.add("torso", k["band"], loop(np.c_[.096 * np.cos(t), .926 + .006 * np.sin(t), .092 * np.sin(t) + .004], .020, .016, 8))
    else:
        roll_neck(p, k["shirt"], .930, .108, .030)
    dungarees(p, body, k["bib"])
    # The pram, and both hands on its handle.
    y, z = .640, -.350
    for s in (-1, 1):
        arm(p, s, (s * .290, .668, -.075), (s * .150, y + .036 - p.up * .8, z + .062), (0, -.32, -1), (0, -1, .25), k["shirt"], "rolled" if a else "long", k["band"] if a else None,
            (.62, .66, .70, .74), 1.24, .55, .04, 1.05, .90 if a else 1.0)
        leg(p, s, k["bib"], k["boot"], "#EFE3CC", lit(k["boot"], .3), CREAM, lit(k["bib"], .22), r=1.10, stitch=lit(k["bib"], .45))
    pram(p, k["pram"], k["inside"], k["hat"], y + p.up * .2, z)
    return p


def dungarees(p, body, color):
    pale = lit(color, .45)
    low = keep(.010, grow(body, .008), lambda q: q[:, 1] - .600)
    p.add("torso", color, skin(low, (-.34, .36, -.32), (.34, .65, .32), .0115, 420))
    front, back = Face.on(grow(body, .004), (0, .70, 0)), Face.on(grow(body, .004), (0, .70, 0), yaw(pi))
    for f, high in ((front, .108), (back, .060)):
        bib = poly([(-.125, -.130), (.125, -.130), (.100, high), (-.100, high)], .020, 4)
        p.add("torso", color, f.inlay(bib, .015, .07, (0, .4, .75)))
        p.add("torso", pale, f.stitches(closed(bib * .88), .0021, .3, .017, .0155))
    box = poly([(-.052, -.045), (.052, -.045), (.052, .034), (-.052, .034)], .010, 3) + [0, .005]
    p.add("torso", lit(color, .10), front.inlay(box, .026, .10, (0, .5, .8)))
    p.add("torso", pale, front.stitches(closed(box * .84), .0020, .3, .015, .0265))
    for s in (-1, 1):
        q = smooth_path([(s * .086, .795, -.17), (s * .108, .880, -.10), (s * .114, .925, .0), (s * .092, .870, .12), (s * .070, .745, .19)], 4)
        shape = grow(body, .010)
        q = settle(shape, q, 30)
        p.add("torso", color, sweep(q, .021, .0080, 6, slope(shape, q, 2e-3)))
        at, n = front.at(s * .084, .088)
        button(p, "torso", GOLD, lit(GOLD, -.25), at[0] + n[0] * .020, n[0], .0180)
    q, out = ring_on(grow(body, .013), (0, .598, 0), n=37)
    p.add("torso", lit(color, -.12), loop(q, .012, .006, 5, out))


def pram(p, color, inside, hat, y, z):
    """A coach-built pram with a sleeper in it. Stands on the ground: it hangs on a leg, which stays still."""
    part = "leg_l__Pram"
    metal, dark, pale = "#D9DDE2", lit(color, -.30), lit(color, .25)
    m = A([0, .455, z - .335])
    add = lambda color_, shape, finish="cloth", tint=None: p.add(part, color_, shape, finish, tint)
    tub = keep(.014, egg(m + [0, .035, 0], (.190, .205, .270)), lambda q: q[:, 1] - m[1] - .055)
    tub = cut(.010, tub, egg(m + [0, .060, 0], (.165, .175, .245)))
    add(color, skin(tub, m - [.24, .22, .32], m + [.24, .10, .32], .0125, 760), "cloth", lambda q, n: np.where((q[:, 1] > m[1] - .058)[:, None], A(hex_rgb(color)) / 255, A(hex_rgb(dark)) / 255))
    t = np.linspace(0, 2 * pi, 37)
    rim = m + np.c_[.186 * np.cos(t), np.full(37, .056), .265 * np.sin(t)]
    add(CREAM, loop(rim, .016, .013, 7, Y))
    for k in (0, 1):
        band = m + np.c_[(.186 - .004 * k) * np.cos(t), np.full(37, -.050 - .016 * k), (.262 - .004 * k) * np.sin(t)]
        add(GOLD if k == 0 else pale, loop(band, .0045, .0045, 5, Y), "satin")
    # The hood over the far end, in ribs.
    h = m + [0, .055, -.030]
    grid = []
    for f in np.linspace(.10, 1.72, 13):
        a = np.linspace(-pi / 2, pi / 2, 17)
        rib = 1 + .035 * abs(np.sin(f / 1.62 * pi * 3))
        r = .196 * rib
        grid.append(h + np.c_[r * np.sin(a), .275 * rib * np.cos(a)**.85 * np.sin(f + .02), -.255 * rib * np.cos(a)**.85 * np.cos(f)])
    add(color, cloth(A(grid), .014))
    lip = A(grid[-1])
    add(CREAM, sweep(lip, .015, .013, 7, Y))
    # Bedding, and who sleeps on it.
    add("#FFF9EC", skin(egg(m + [0, .050, -.120], (.118, .046, .080)), m - [.16, .05, .24], m + [.16, .14, .02], .0135, 110))
    quilt = blend(.03, egg(m + [0, .036, .070], (.158, .062, .175)), egg(m + [0, .065, .020], (.085, .055, .100)))
    add(inside, skin(quilt, m - [.2, .06, .14], m + [.2, .16, .28], .0125, 300), "cloth",
        lambda q, n: np.where((((np.floor(q[:, 0] / .045) + np.floor(q[:, 2] / .045)) % 2) > .5)[:, None], A(hex_rgb(inside)) / 255, A(hex_rgb(lit(hat, .35))) / 255))
    turn_by = pitch(1.02)  # Lying back, face to the parent.
    b = m + [0, .128, -.100]
    head_ = blend(.02, egg((0, 0, 0), (.066, .060, .058)), egg((0, -.016, -.016), (.060, .040, .048)))
    place = lambda shape: [(q[0] @ (yaw(pi) @ turn_by).T + b, q[1] @ (yaw(pi) @ turn_by).T, q[2]) for q in (shape if isinstance(shape, list) else [shape])]
    f = Face.on(head_, (0, 0, 0))
    add(lit(p.tone, .12), place(skin(blend(.006, head_, ball((0, -.008, -.060), .008)), A([-.09] * 3), A([.09] * 3), .0085, 260)), "skin")
    for s in (-1, 1):
        c = np.linspace(.2, pi - .2, 7)
        add("#3A2018", place(f.line(np.c_[s * .026 + .013 * np.cos(c), -.002 - .008 * np.sin(c)], .0024, .001, 5)), "satin")
        add(p.warm, place(f.inlay(oval((s * .040, -.020), .011, .008, 10), .0012, .3, (0, .5))), "skin")
    c = np.linspace(.3, pi - .3, 7)
    add("#7A2E26", place(f.line(np.c_[.012 * np.cos(c), -.024 - .006 * np.sin(c)], .0022, .001, 5)), "satin")
    cap = keep(.006, egg((0, .006, .006), (.072, .070, .066)), lambda q: .020 - q[:, 1] - .45 * q[:, 2])
    add(hat, place(skin(cap, A([-.1] * 3), A([.1] * 3), .0095, 200)))
    a = np.linspace(0, 2 * pi, 19)
    add(lit(hat, .4), place(loop(np.c_[.069 * np.cos(a), .022 - .028 * np.sin(a), .062 * np.sin(a)], .011, .010, 6, Y)))
    add(lit(hat, .4), place(skin(ball((0, .080, .010), .022), A([-.03, .05, -.02]), A([.03, .11, .04]), .010, 80)))
    # The chassis: springs, handle and four spoked wheels.
    for s in (-1, 1):
        c = np.linspace(0, pi, 11)
        add(metal, sweep(m + np.c_[np.full(11, s * .150), -.205 + .070 * np.sin(c), .215 * np.cos(c)], .0085, .0085, 6, X), "metal")
        bar = smooth_path([m + [s * .150, -.150, .16], m + [s * .158, -.030, .245], (s * .165, y - .055, z + .010), (s * .160, y, z)], 4)
        add(metal, sweep(bar, .0090, .0090, 7, X), "metal")
        for dz, r in ((.200, .122), (-.200, .122)):
            wheel(p, part, A([s * .172, r, m[2] + dz]), r, s, "#3B302C", metal, color)
    add(metal, sweep(np.linspace(A([-.160, y, z]), A([.160, y, z]), 5), .0090, .0090, 7, Y), "metal")
    add("#6B4226", sweep(np.linspace(A([-.135, y, z]), A([.135, y, z]), 7), A([.013, .0155, .0155, .0155, .0155, .0155, .013]), None, 9, Y), "satin")
    for dz in (.200, -.200):
        add(metal, sweep(np.linspace(A([-.172, .122, m[2] + dz]), A([.172, .122, m[2] + dz]), 3), .008, .008, 6, Y), "metal")


def wheel(p, part, at, r, s, tyre, metal, hub):
    a = np.linspace(0, 2 * pi, 25)
    ring = np.c_[np.zeros(25), (r - .013) * np.cos(a), (r - .013) * np.sin(a)] + at
    p.add(part, tyre, loop(ring, .013, .013, 7, X), "satin")
    p.add(part, metal, loop(at + (ring - at) * .87, .0062, .0075, 5, X), "metal")
    for i in range(8):
        w = A([0, cos(i * pi / 4), sin(i * pi / 4)])
        p.add(part, metal, sweep(np.stack([at + w * .015, at + w * r * .5, at + w * r * .84]), .0042, .0042, 4, X), "metal")
    p.add(part, hub, turn(A([(0, -.016), (.022, -.014), (.026, 0), (.020, .013), (0, .018)]), 12, spin(-s * pi / 2), at), "satin")


def cust_hauler(which):
    a = which == "a"
    k = dict(skin="#E3A27A", warm="#D2553F", hair="#5A2E1A", hair_lit="#7D4526", shirt="#4F6E8C", vest="#F28A2B", stripe="#FFF3C4", legs="#5B4A3C", boot="#C08A3E") if a else \
        dict(skin="#B87448", warm="#C04A38", hair="#2A1C1B", hair_lit="#4A302C", shirt="#D9534A", vest="#C7D93D", stripe="#FFFBE8", legs="#3F4F63", boot="#8A5230")
    p = Folk("cust_hauler_" + which, k["skin"], k["warm"], hip=.46, wide=1.14 if a else 1.04, head=1.03)
    solid = skull(1.06, 1.03, 1.2, .006) if a else skull(1.0, 1.03, 1.06)
    front = face(p, solid, (1.45, 1.25, 1.2) if a else (1.0, 1.0, 1.0), True, .5, None, None if a else GOLD)
    Eyes(p, front, .075, .010, .038 if a else .042, .043 if a else .049, iris="#5B7F8E" if a else "#5A3218", ink="#120E10", lash="#2A1712", lashes=0 if a else 3, big=.90, pupil=.70, smile=.25)
    brows(p, front, k["hair"], [(.026, .072), (.056, .088), (.092, .084), (.122, .060)], .0190 if a else .0125)
    mouth(p, front, "grin", .054, -.078, .042)
    if a:
        mass = blend(.04, egg((0, 1.250, .026), (.214, .172, .194)), egg((0, 1.14, .08), (.192, .120, .112)))
        cap_of_hair(p, mass, FACE_WINDOW, k["hair"], 380)
        for i, (d, e) in enumerate(((-54, 18), (-32, 27), (-10, 31), (12, 31), (34, 27), (56, 17))):
            strand(p, mass, [(d * .5 + 6, 78), (d * .8, 60), (d + 4, e + 8), (d + 14, e - 2)], .044, (k["hair_lit"], k["hair"])[i % 2], lift=.012)
        for s in (-1, 1):
            for i, d in enumerate((84, 108, 132, 158)):
                strand(p, mass, [(s * d * .8, 66), (s * d, 34), (s * (d + 2), 2), (s * (d + 6), -34)], .056, (k["hair_lit"], k["hair"])[i % 2], lift=.004)
        # The beard: a mass on the jaw, combed down in locks.
        jaw = keep(.012, blend(.03, grow(solid, .018), egg((0, 1.015, -.085), (.125, .085, .080))), lambda q: q[:, 1] - 1.112 - 1.1 * np.maximum(np.abs(q[:, 0]) - .100, 0), lambda q: q[:, 2] - .02)
        jaw = cut(.010, jaw, egg((0, 1.080, -.22), (.066, .044, .14)))
        p.add("head", k["hair"], skin(jaw, (-.27, .88, -.28), (.27, 1.26, .07), .0110, 420), "satin")
        for i, x in enumerate((-.150, -.112, -.074, -.036, 0, .036, .074, .112, .150)):
            y0 = 1.098 if abs(x) > .07 else 1.030
            q, n = Face.on(jaw, (0, 0, 0)).at([x, x * .92, x * .80], [y0, (y0 + .985) / 2, .985 + abs(x) * .35])
            tip = q[-1] + [-x * .10, -.055 + abs(x) * .10, .018]
            p.add("head", (k["hair_lit"], k["hair"])[i % 2], lock(np.vstack([q + n * [[-.036], [.005], [.005]], tip]), .030, .6, 3, 6, n.mean(0), groove=.08), "satin")
        for s in (-1, 1):
            u = A([(.004, -.046), (.036, -.050), (.070, -.064), (.098, -.092)])
            q, n = front.at(u[:, 0] * s, u[:, 1])
            p.add("head", k["hair_lit"], lock(q + n * [[.006], [.012], [.010], [-.016]], .023, .6, 3, 7, n.mean(0), groove=.08), "satin")
    else:
        mass = blend(.05, egg((0, 1.255, .034), (.218, .180, .202)), egg((0, 1.13, .10), (.180, .130, .105)))
        cap_of_hair(p, mass, FACE_WINDOW, k["hair"], 420)
        for s in (-1, 1):
            for i, (d, e) in enumerate(((58, 18), (74, 0), (84, -20), (92, -40))):
                strand(p, mass, [(s * d, e + 12), (s * (d + 26), e + 4), (s * (d + 56), e - 2), (s * 166, -24)], .046, (k["hair_lit"], k["hair"])[i % 2], lift=.004)
            for i, (path, size) in enumerate((([(-s * 9, 33), (s * 20, 31), (s * 44, 22), (s * 62, 4)], .034), ([(s * 40, 36), (s * 56, 28), (s * 70, 16), (s * 80, 0)], .036))):
                strand(p, mass, path, size, (k["hair"], k["hair_lit"])[i], lift=.006)
        kerchief(p, mass, "#3E7FA6", "#FFF3C4")
        braid(p, [(0, 1.090, .215), (.004, 1.030, .262), (.014, .950, .262), (.022, .850, .258), (.020, .740, .272), (.010, .650, .285)], .040, k["hair"], k["hair_lit"], k["vest"])
    body = trunk(p.wide, 1.10 if a else 1.0, .030 if a else .010)
    top(p, body, k["shirt"], tris=700)
    t = np.linspace(0, 2 * pi, 25)
    p.add("torso", lit(k["shirt"], .2), loop(np.c_[.104 * np.cos(t), .926 + .008 * np.sin(t), .100 * np.sin(t) + .002], .024, .018, 8))
    shape = grow(blend(.04, body, egg((0, .56, 0), (.262 * p.wide, .16, .205 + (.03 if a else 0)))), .020)
    gap = lambda y: np.interp(y, [.44, .70, .92], [.040, .034, .095])

    outer = wrap(p, shape, k["vest"], .455, .905, gap, False, .021, 1300)
    seat(p, body, k["legs"], .485)
    x = .152 * p.wide
    t = np.radians(np.linspace(-76, 256, 61))
    tape(p, shape, np.c_[.31 * np.cos(t), np.full(61, .600), .26 * np.sin(t)], k["stripe"], .021, steps=1)
    for s in (-1, 1):
        tape(p, shape, [(s * x, .625, -.24), (s * x, .75, -.22), (s * x, .86, -.13), (s * x * .98, .90, 0)], k["stripe"], .020)
        tape(p, shape, [(s * x, .625, .24), (s * x, .75, .22), (s * x, .86, .13), (s * x * .98, .90, 0)], k["stripe"], .020)
    for s in (-1, 1):
        y = np.linspace(.462, .895, 18)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(18, -.25)], lit(k["vest"], -.28), .0095, -.002)
        flank = Face.on(outer, (s * .115 * p.wide, .515, 0), yaw(-s * .25))
        box = poly([(-.050, -.040), (.050, -.040), (.050, .036), (-.050, .036)], .010, 3)
        p.add("torso", k["vest"], flank.inlay(box, .016, .10, (0, .5, .8)))
        p.add("torso", lit(k["vest"], -.28), flank.stitches(closed(box * .84), .0021, .3, .016, .0165))
        flap = poly([(-.054, .010), (0, .000), (.054, .010), (.054, .044), (-.054, .044)], .008, 3)
        p.add("torso", lit(k["vest"], .12), flank.inlay(flap, .024, .10, (0, .6), sink=0))
        p.add("torso", "#3B302C", flank.dot(0, .016, .0095, .030, sides=10), "satin")
    t = np.radians(np.linspace(-80, 260, 41))
    edge_line(p, outer, np.c_[.31 * np.cos(t), np.full(41, .463), .26 * np.sin(t)], lit(k["vest"], -.28), .0100, .0)
    front_ = Face.on(outer, (0, .72, 0))
    p.add("torso", "#3B302C", skin(block(front_.at(-.108 * p.wide, .040)[0][0] + [0, 0, -.018], (.022, .042, .013), .005), front_.at(-.108 * p.wide, .040)[0][0] - .07, front_.at(-.108 * p.wide, .040)[0][0] + .07, .0095, 110), "satin")  # A radio.
    q = front_.at(-.108 * p.wide, .040)[0][0] + [.012, .040, -.018]
    p.add("torso", "#3B302C", sweep(np.stack([q, q + [0, .03, 0], q + [.002, .062, 0]]), .0055, .0045, 6, X), "satin")
    # A cup held up in one hand, the other thumb in the belt.
    w, l = p.wide, 1.0
    _, hold = arm(p, 1, (.318 * w, .655, -.065), (.232 * w, .735, -.262), (-.55, .10, -.80), (-.82, .05, .45), k["shirt"], "rolled", None, (.50, .52, .55, .60), 1.34, .55, .04, 1.18 if a else 1.05, 1.12 if a else .98)
    coffee(p, "arm_r__Cup", hold((-.054, -.075, -.002)), (.02, 1, .02), 1.08)
    arm(p, -1, (-.385 * w, .680, .030), (-.262 * w, .560, -.095), (.45, -.55, -.70), (1, .1, .45), k["shirt"], "rolled", None, (.34, .36, .40, .44), 1.34, .60, .05, 1.18 if a else 1.05, 1.12 if a else .98)
    for s in (-1, 1):
        leg(p, s, k["legs"], k["boot"], "#33291F", lit(k["boot"], .3), "#F2C233", lit(k["legs"], .14), shoe=1.05, wide=1.08, r=1.04, stitch=lit(k["legs"], .35))
    return p


def kerchief(p, mass, color, dot):
    shape = keep(.008, grow(mass, .014), lambda q: 1.345 + .24 * q[:, 2] - q[:, 1])
    p.add("head", color, skin(shape, (-.27, 1.22, -.24), (.27, 1.48, .30), .0115, 500))
    dots(p, "head", shape, dot, [(d + 18 * (i % 2), e) for i, e in enumerate((74, 58, 44)) for d in range(0, 360, (72, 45, 36)[i])] + [(d, 34) for d in range(75, 300, 32)])
    a = np.linspace(0, 2 * pi, 37)
    q = np.c_[.23 * np.cos(a), 1.352 + .24 * (.22 * np.sin(a) + .03), .22 * np.sin(a) + .03]
    q = settle(lambda x: grow(mass, .014)(x), q, 30)
    p.add("head", lit(color, -.15), loop(q, .0105, .008, 6, Y))
    bow_tie(p, "head", color, (.045, 1.412, -.165), pitch(.55) @ spin(-.25), .070, tails=False)


def braid(p, points, size, color, pale, tie, part="torso"):
    q = smooth_path(points, 6)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    n = int(far[-1] / (size * .82))
    for i in range(n):
        t = (i + .5) / n
        at = A([np.interp(t * far[-1], far, q[:, j]) for j in range(3)])
        nxt = A([np.interp(min(1, t + .05) * far[-1], far, q[:, j]) for j in range(3)])
        way = unit(nxt - at)
        out = unit(at - A([0, at[1], 0]) + 1e-6)
        side = unit(np.cross(way, out)) * (1 if i % 2 else -1)
        k = size * (1 - .35 * t)
        a, b = at - way * k * .75 + side * k * .62, at + way * k * .80 - side * k * .35
        p.add(part, (color, pale)[i % 2], sweep(np.stack([a, (a + b) / 2 + out * k * .30, b]), A([k * .50, k * .72, k * .34]), None, 7, out), "satin")
    end, way = q[-1], unit(q[-1] - q[-3])
    a = np.linspace(0, 2 * pi, 13)
    x = unit(np.cross(way, X))
    p.add(part, tie, loop(end + np.outer(np.cos(a), x) * size * .48 + np.outer(np.sin(a), np.cross(way, x)) * size * .48, size * .30, size * .26, 6, way))
    for s in (-1, 0, 1):
        p.add(part, pale if s else color, lock([end, end + way * size * .9 + X * s * size * .30, end + way * size * 1.9 + X * s * size * .45], size * .42, .7, 3, 6, -Z, groove=.07), "satin")


def cust_teen(which):
    a = which == "a"
    k = dict(skin="#5E3524", warm="#A83E36", hair="#231512", hair_lit="#3F2722", hood="#8457B8", inner="#F2C233", legs="#39496B", boot="#F4EFE2", sole="#E4574A", pack="#2F9A8F") if a else \
        dict(skin="#F7C9A4", warm="#EC6F63", hair="#1E8C8C", hair_lit="#39B5AC", hood="#F2B632", inner="#E4574A", legs="#6B4A6E", boot="#E4574A", sole="#FFF3DE", pack="#4A5CA8")
    p = Folk("cust_teen_" + which, k["skin"], k["warm"], hip=.46, wide=.76, head=1.0, bow=.05)
    solid = skull(.97, 1.0, .92)
    front = face(p, solid, (.95, .9, .85) if a else (.78, .85, .9), True, .55, None if a else "#D98A62", GOLD if a else None)
    Eyes(p, front, .075, .004, .045, .053, iris="#5A2F1A" if a else "#3F7FB0", ink="#150C0A", lash="#1B0F0D", lashes=3 if a else 2, big=.88, pupil=.70, look=(-.006, -.004))
    brows(p, front, k["hair"], [(.028, .086), (.056, .096), (.088, .088), (.114, .068)], .0110)
    mouth(p, front, "grin" if a else "smile", .048, -.072, .036, lean=.0 if a else .006)
    if a:
        mass = blend(.04, egg((0, 1.250, .028), (.206, .172, .192)), egg((0, 1.13, .08), (.176, .120, .105)))
        cap_of_hair(p, mass, FACE_WINDOW, k["hair"], 380)
        for i in range(9):  # Combed up into two puffs.
            d = -64 + i * 16
            s = 1 if d > 0 else -1
            strand(p, mass, [(d, 27 + 5 * cos(np.radians(d * 1.3))), (d + s * 6, 44), (s * 62, 58)], .017, (k["hair_lit"], k["hair"])[i % 2], lift=.003)
        for s in (-1, 1):
            c = A([s * .172, 1.440, .055])
            curl = lambda q, c=c: egg(c, (.112, .106, .106))(q) + .011 * np.sin(q[:, 0] * 78 + 1) * np.sin(q[:, 1] * 78) * np.sin(q[:, 2] * 78 + 2)
            p.add("head", k["hair"], skin(curl, c - .15, c + .15, .0112, 900), "cloth", lambda q, n, c=c: (A(hex_rgb(k["hair"])) + (A(hex_rgb(k["hair_lit"])) - A(hex_rgb(k["hair"]))) * np.clip((np.linalg.norm(q - c, axis=1) - .100) / .016, 0, 1)[:, None]) / 255)
            t = np.linspace(0, 2 * pi, 17)
            w = unit(A([s * .55, .80, .10]))
            x = unit(np.cross(w, Z))
            p.add("head", k["inner"], loop(A([s * .120, 1.362, .045]) + np.outer(np.cos(t), x) * .058 + np.outer(np.sin(t), np.cross(w, x)) * .058, .015, .014, 6, w))
        headphones(p, "#F4EFE2", "#E4574A")
    else:
        mass = blend(.05, egg((0, 1.258, .034), (.220, .182, .202)), egg((.150, 1.13, .035), (.100, .150, .125)), egg((-.150, 1.13, .035), (.100, .150, .125)), egg((0, 1.10, .115), (.176, .155, .105)))
        cap_of_hair(p, mass, FACE_WINDOW, k["hair"], 460)
        for i, (path, size) in enumerate((([(-24, 60), (-8, 42), (14, 32), (34, 27)], .038), ([(-26, 60), (-40, 40), (-54, 22), (-64, 0)], .042), ([(-18, 64), (22, 48), (44, 32), (60, 10)], .042))):
            strand(p, mass, path, size, (k["hair_lit"], k["hair"])[i % 2], lift=.007)
        for s in (-1, 1):
            for i, d in enumerate((74, 94, 114, 136, 158, 178)):
                strand(p, mass, [(s * d, 34), (s * d, 4), (s * (d - 1), -26), (s * (d - 4), -50)], .046, (k["hair_lit"], k["hair"])[i % 2], lift=.004, ends=[(1.02 * s * .26 * sin(np.radians(d - 3)), .952 + .006 * (i % 2), .02 - .235 * cos(np.radians(d - 3)))])
        cap(p, k["pack"], "#F2B632", "#FFF3DE")
    body = trunk(.80, .86)
    hoodie = blend(.03, body, egg((0, .555, 0), (.222, .085, .190)))
    folds = wrinkles(.8) + [((-.18, .53, -.12), (.18, .53, -.12), .014, -.007), ((-.18, .52, .12), (.18, .52, .12), .014, -.007)]
    top(p, hoodie, k["hood"], tris=1000, folds=folds)
    seat(p, body, k["legs"], .470)
    q, out = ring_on(grow(body, .010), (0, .478, 0), n=69)
    p.add("torso", lit(k["hood"], -.10), loop(q, .026, .012, 6, out))
    f = Face.on(hoodie, (0, .60, 0))
    pouch = poly([(-.105, -.070), (.105, -.070), (.105, -.030), (.066, .032), (-.066, .032), (-.105, -.030)], .014, 3)
    p.add("torso", k["hood"], f.inlay(pouch, .014, .09, (0, .5, .8)))
    p.add("torso", lit(k["hood"], .35), f.stitches(closed(pouch * .88), .0020, .3, .016, .0145))
    star = np.arange(10) * pi / 5 + pi / 2
    star = np.c_[np.cos(star), np.sin(star)] * np.where(np.arange(10) % 2 == 0, .046, .021)[:, None] + [0, .125]
    p.add("torso", k["inner"], f.inlay(star, .0040, .08, (0, .5), middle=(0, .125)))
    # The hood lies open round the neck.
    t = np.linspace(0, 2 * pi, 33)
    high = np.interp(np.sin(t), [-1, 0, 1], [.888, .940, .930])
    r = np.interp(np.sin(t), [-1, 0, 1], [.112, .126, .150])
    q = np.c_[r * np.cos(t), high, r * np.sin(t) * 1.02]
    p.add("torso", k["hood"], loop(q, .036 + .012 * np.sin(t).clip(0, 1), .030, 8))
    p.add("torso", k["inner"], loop(np.c_[q[:, 0] * .84, q[:, 1] + .012, q[:, 2] * .84], .018, .014, 6))
    sack = keep(.012, egg((0, .850, .165), (.150, .125, .085)), lambda x: x[:, 1] - .945)
    p.add("torso", k["hood"], skin(sack, (-.19, .70, .05), (.19, .98, .28), .0125, 260))
    for s in (-1, 1):
        q, n = Face.on(hoodie, (0, 0, 0)).at([s * .040, s * .046, s * .044, s * (.050)], [.862, .820, .775, .730 + .012 * s])
        p.add("torso", CREAM, sweep(smooth_path(q + n * .006, 3), .0056, .0056, 6, n[0]), "cloth")
        p.add("torso", GOLD, skin(ball(q[-1] + n[-1] * .006, .0095), q[-1] - .025, q[-1] + .025, .0065, 40), "metal")
    backpack(p, hoodie, k["pack"], k["inner"])
    if a:  # Both hands on a small screen.
        _, hold = arm(p, 1, (.250, .665, -.055), (.128, .690, -.245), (-.55, .42, -.72), (-.35, .30, .85), k["hood"], "long", lit(k["hood"], -.10), (.42, .46, .50, .55), 1.16, .20, .05, .98, .86)
        arm(p, -1, (-.250, .665, -.055), (-.128, .690, -.245), (.55, .42, -.72), (.35, .30, .85), k["hood"], "long", lit(k["hood"], -.10), (.42, .46, .50, .55), 1.16, .20, .05, .98, .86)
        screen(p, A([0, .765, -.318]))
    else:  # An iced coffee, and a thumb under the strap.
        _, hold = arm(p, 1, (.250, .650, -.060), (.180, .720, -.245), (-.55, .10, -.80), (-.82, .05, .45), k["hood"], "long", lit(k["hood"], -.10), (.50, .52, .55, .60), 1.20, .55, .04, .98, .86)
        coffee(p, "arm_r__Cup", hold((-.050, -.070, -.002)), (.02, 1, .02), 1.0, "#F0B9C8", "#FFFFFF", "#E4574A")
        arm(p, -1, (-.285, .650, -.020), (-.205, .715, -.185), (.72, .62, -.22), (.20, 0, 1), k["hood"], "long", lit(k["hood"], -.10), (.55, .58, .62, .66), 1.16, .45, .04, .98, .86)
    for s in (-1, 1):
        leg(p, s, k["legs"], k["boot"], k["sole"], CREAM, k["inner"], lit(k["legs"], .2), tall=.135, low=.135, shoe=1.0, wide=1.0, stitch=lit(k["legs"], .4))
    return p


def screen(p, at):
    rot = yaw(pi) @ pitch(-.62)
    part = "arm_r__Screen"
    f, b = plate(p, part, at, rot, (.066, .043), .0075, "#2F3542")
    p.add(part, "#8FE3E0", b.inlay(poly([(-.056, -.034), (.056, -.034), (.056, .034), (-.056, .034)], .005, 2), .0090, .06, (0, .7), sink=0), "glow")
    p.add(part, "#F2C233", f.inlay(oval((0, 0), .018, .018, 12), .0090, .1, (0,), sink=0), "satin")


def headphones(p, color, pad):
    a = np.radians(np.linspace(4, 176, 25))
    q = np.c_[.222 * np.cos(a), 1.190 + .235 * np.sin(a), np.full(25, .000)]
    p.add("head", color, sweep(q, .020, .010, 7, unit(np.c_[np.cos(a), np.sin(a), 0 * a])), "satin")
    p.add("head", pad, sweep(q[6:19] * [.955, 1, 1] + A([0, -.010, 0]), .017, .009, 6, unit(np.c_[np.cos(a), np.sin(a), 0 * a])[6:19]))
    for s in (-1, 1):
        rot = spin(-s * pi / 2)
        at = A([s * .212, 1.150, -.005])
        p.add("head", pad, turn(A([(.030, -.030), (.056, -.024), (.062, -.008), (.056, .006), (.030, .008)]), 20, rot, at))
        p.add("head", color, turn(A([(.046, .000), (.053, .012), (.049, .026), (.030, .034), (0, .036)]), 20, rot, at), "satin")
        p.add("head", pad, turn(A([(.022, .033), (.021, .039), (0, .041)]), 14, rot, at), "satin")


def cap(p, color, badge_, stitch):
    lean = pitch(.10)
    c = A([0, 1.325, .020])
    dome = keep(.010, egg(c, (.228, .165, .218), lean), lambda q: c[1] - .012 - q[:, 1] + (q[:, 2] - c[2]) * -.10)
    p.add("head", color, skin(dome, c - [.26, .07, .26], c + [.26, .19, .26], .0125, 420))
    f = Face.on(dome, (0, 1.40, 0))
    p.add("head", badge_, f.inlay(oval((0, -.010), .036, .033, 18), .006, .12, (0, .6)))
    p.add("head", color, f.line([(-.014, -.018), (0, .006), (.014, -.018)], .0045, .0065, 5), "satin")
    a = np.linspace(.12, pi - .12, 17)
    grid = [np.c_[.196 * k * np.cos(a), 1.322 + d + .020 * np.cos(a)**2 * -1, -.080 - .150 * (k - .02) * np.sin(a)**.85 - (k - .95) * .28 * np.sin(a)] for k, d in ((.95, 0), (1.02, .000), (1.09, -.006), (1.14, -.016))]
    p.add("head", lit(color, -.18), cloth(A(grid), .013))
    for s in (-1, 0, 1):
        q = [(s * .02, 1.0), (s * .08, .75), (s * .12, .35)]
        d = A([(np.radians(180 * 0 + s * 38) * 0 + u, v) for u, v in q])
        pts = np.c_[d[:, 0] * 1.2, c[1] + .17 * d[:, 1], c[2] - .20 * np.sqrt(np.clip(1 - d[:, 1]**2, 0, 1))]
        edge_line(p, dome, smooth_path(pts, 3), stitch if s else lit(color, -.2), .0030, .0005, part="head")
    q = c + A([0, .168, .018])
    p.add("head", badge_, skin(egg(q, (.018, .010, .018)), q - .03, q + .03, .009, 50))


def backpack(p, solid, color, accent):
    c = A([0, .690, .245])
    bag = blend(.02, block(c, (.142, .165, .070), .045), block(c + [0, -.055, .060], (.105, .072, .040), .030))
    p.add("torso", color, skin(creased(bag, [((-.16, .80, .30), (.16, .80, .30), .012, -.006)]), c - [.2, .22, .14], c + [.2, .22, .16], .0125, 560))
    f = Face.on(bag, (0, .69, 0), yaw(pi))
    p.add("torso", accent, f.line([(-.085, -.012), (0, -.004), (.085, -.012)], .0065, .002, 5), "satin")
    p.add("torso", accent, f.line([(-.115, .085), (-.06, .118), (0, .124), (.06, .118), (.115, .085)], .0065, .002, 5), "satin")
    p.add("torso", CREAM, f.stitches(closed(poly([(-.080, -.105), (.080, -.105), (.080, -.028), (-.080, -.028)], .02, 3)), .0021, .3, .018, .001))
    p.add("torso", "#F2C233", f.dot(-.045, -.066, .017, .008, sides=12), "satin")
    p.add("torso", "#E4574A", f.dot(.0, -.070, .013, .008, sides=10), "satin")
    p.add("torso", lit(color, -.2), sweep(smooth_path([(-.032, .846, .250), (-.026, .888, .262), (.026, .888, .262), (.032, .846, .250)], 3), .009, .007, 6, Z))
    for s in (-1, 1):
        q = smooth_path([(s * .095, .82, .19), (s * .112, .915, .06), (s * .116, .885, -.08), (s * .118, .780, -.16), (s * .140, .650, -.13), (s * .170, .570, .02), (s * .120, .560, .19)], 4)
        shape = grow(solid, .010)
        q = settle(shape, q, 30)
        p.add("torso", lit(color, -.2), sweep(q, .022, .009, 6, slope(shape, q, 2e-3)))


def cust_clerk(which):
    a = which == "a"
    k = dict(skin="#C98B5E", warm="#C44E40", coat="#C98F52", belt="#8A5630", under="#FFF3DE", scarf="#1F7F86", dot="#F6D27A", legs="#4B4038", boot="#6B3440", bag="#8C4A2C") if a else \
        dict(skin="#F3CBA2", warm="#E2675C", coat="#8C3F5C", belt="#5E2540", under="#F6E7C6", scarf="#F2C233", dot="#FFF3DE", legs="#34405A", boot="#33292A", bag="#4F7A5A")
    p = Folk("cust_clerk_" + which, k["skin"], k["warm"], hip=.56, wide=.84, head=.97)
    solid = skull(.95, .95, .94, .008)
    front = face(p, solid, (.95, 1.0, 1.1) if a else (.85, .9, .9), not a, .45)
    Eyes(p, front, .072, .008, .042, .048, iris="#7A4A1E" if a else "#2B1B16", ink="#170D0A", lash="#1C100E", lashes=3 if a else 1, big=.88, pupil=.70, look=(.008, .0), tilt=0 if a else .08)
    brows(p, front, "#2B1A15" if a else "#1C1718", [(.026, .080), (.054, .094), (.088, .088), (.114, .066)], .0115)
    mouth(p, front, "smile" if a else "round", .046, -.072, lean=.0 if a else .0)
    if a:
        head_scarf(p, k["scarf"], k["dot"])
    else:
        hair, hair_lit = "#1C1A22", "#3A3648"
        mass = blend(.05, egg((0, 1.258, .030), (.212, .178, .196)), egg((0, 1.13, .09), (.182, .120, .110)))
        cap_of_hair(p, mass, FACE_WINDOW, hair, 420)
        for i, (path, size) in enumerate((([(38, 66), (16, 50), (-12, 40), (-38, 30), (-56, 14)], .050), ([(38, 62), (24, 46), (4, 36), (-18, 32)], .032), ([(40, 66), (54, 46), (64, 26), (72, 6)], .042),
                                          ([(38, 76), (-24, 62), (-56, 44), (-74, 20)], .054))):
            strand(p, mass, path, size, (hair_lit, hair)[i % 2], lift=.008)
        for s in (-1, 1):
            for i, d in enumerate((82, 104, 126, 150, 174)):
                strand(p, mass, [(s * d * .8, 70), (s * d, 40), (s * (d + 1), 6), (s * (d + 3), -30)], .054, (hair_lit, hair)[i % 2], lift=.004)
        glasses(p, front, "#2F3A4F", r=.058, h=.050)
    body = trunk(.84, .90)
    top(p, body, k["under"], tris=420)
    hem = .27 - p.up
    shape = gown(grow(body, .020), hem, .275, .86, .66)
    gap = lambda y: np.interp(y, [hem, .52, .60, .74, .93], [.060, .012, .008, .020, .092])
    outer = wrap(p, shape, k["coat"], hem, .925, gap, False, .021, 1900,
                 [((s * x, .54, -.10), (s * x * 1.2, hem, -.18), .026, h) for s in (-1, 1) for x, h in ((.10, .012), (.165, -.010), (.225, .012))]
                 + [((x, .54, .15), (x * 1.25, hem, .22), .028, h) for x, h in ((-.14, .013), (-.07, -.011), (0, .014), (.07, -.011), (.14, .013))] + wrinkles(.84)[2:4])
    seam = lit(k["coat"], -.28)
    for s in (-1, 1):
        y = np.linspace(hem + .008, .905, 26)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(26, -.21)], k["coat"], .0095, -.003)
        lapel(p, outer, s, k["coat"], seam, gap, y0=.675, wide=.060)
        flank = Face.on(outer, (s * .165, .450, 0), yaw(-s * .55))
        flap = poly([(-.055, -.022), (.055, -.022), (.055, .022), (-.055, .022)], .010, 3)
        p.add("torso", k["coat"], flank.inlay(tilted(flap, (0, 0), -s * .16), .014, .12, (0, .5, .8)))
        p.add("torso", seam, flank.stitches(closed(tilted(flap * .82, (0, 0), -s * .16)), .0019, .3, .016, .0145))
        f = Face.on(outer, (0, 0, 0))
        for y in (.640, .490, .405):
            q, n = f.at(s * (.062 + (.62 - y) * .05), y)
            button(p, "torso", k["belt"], k["dot"], q[0], n[0], .0155)
    a_ = np.radians(np.linspace(-76, 256, 57))
    edge_line(p, outer, np.c_[.29 * np.cos(a_), np.full(57, hem + .010), .245 * np.sin(a_)], k["coat"], .0110, .0)
    p.add("torso", k["coat"], collar_roll(.118, .948, .028))
    q, out = ring_on(grow(outer, .006), (0, .575, 0), n=45)
    p.add("torso", k["belt"], loop(q, .021, .008, 5, out), "satin")
    buckle(p, "torso", GOLD, Face.on(grow(outer, .014), (0, .575, 0)).frame(0, 0), .052, .056, .0055)
    if not a:
        long_scarf(p, body, k["scarf"], k["dot"])
    satchel(p, outer, k["bag"], GOLD)
    # One hand on the strap, the other checking the time.
    arm(p, -1, (-.288, .660, -.050), (-.128, .742, -.232), (.80, .56, -.10), (.10, 0, 1), k["coat"], "long", seam, (.60, .64, .68, .72), 1.18, .50, .04, .98, .92)
    _, hold = arm(p, 1, (.300, .655, -.040), (.150, .660, -.235), (-.95, .10, -.20), (.0, -.35, .90), k["coat"], "long", seam, (.24, .28, .34, .42), 1.18, .40, .05, .98, .92)
    c = A([.150, .660, -.235]) + unit(A([.95, -.02, .60])) * -.004
    way = unit(A([.150, .660, -.235]) - A([.300, .655, -.040]))
    x = unit(np.cross(way, Y))
    t = np.linspace(0, 2 * pi, 19)
    p.add("arm_r", k["belt"], loop(c + np.outer(np.cos(t), x) * .048 + np.outer(np.sin(t), np.cross(way, x)) * .046, .013, .006, 5, unit(np.outer(np.cos(t), x) + np.outer(np.sin(t), np.cross(way, x)))), "satin")
    n = unit(np.cross(x, way) * (1 if np.cross(x, way)[1] > 0 else -1) + A([0, 0, -.35]))
    x2 = unit(np.cross(n, way))
    rot = np.column_stack([x2, n, np.cross(x2, n)])
    p.add("arm_r", GOLD, turn(A([(.018, .040), (.025, .046), (.026, .056), (.020, .060)]), 16, rot, c), "metal")
    p.add("arm_r", "#FFFDF4", turn(A([(.021, .056), (.0, .0585)]), 14, rot, c), "gloss")
    for s in (-1, 1):
        leg(p, s, k["legs"], k["boot"], "#2B201D", lit(k["boot"], .3), CREAM, lit(k["legs"], .12), tall=.20, low=.20, shoe=.98, wide=.92, r=.94)
    return p


def head_scarf(p, color, dot):
    """Cloth over the hair and round under the chin, its loose end over the shoulder."""
    window = blend(.05, egg((0, 1.170, -.22), (.158, .155, .17)), egg((0, 1.10, -.21), (.130, .115, .15)))
    shape = blend(.05, egg((0, 1.235, .025), (.232, .205, .218)), egg((0, 1.08, .020), (.190, .130, .170)), egg((0, 1.235, .130), (.150, .130, .120)))
    outer = creased(cut(.018, shape, window), [((s * .06, 1.43, -.12), (s * .235, 1.16, -.02), .016, .008) for s in (-1, 1)] + [((s * .10, 1.42, -.04), (s * .225, 1.12, .06), .015, -.007) for s in (-1, 1)]
                    + [((s * .05, 1.40, .16), (s * .16, 1.02, .16), .020, .008) for s in (-1, 1)] + [((0, 1.40, .18), (0, 1.02, .19), .018, -.007)])
    p.add("head", color, skin(outer, (-.28, .92, -.24), (.28, 1.50, .30), .0115, 1300))
    dots(p, "head", outer, dot, [(d + 15 * (i % 2), e) for i, e in enumerate((70, 48)) for d in range(0, 360, (60, 40)[i])] + [(d + 12 * (i % 2), e) for i, e in enumerate((26, 4, -18, -40)) for d in range(80, 281, 25)], .0125, .001)
    front = Face.on(cut(.004, shape, window), (0, 1.15, 0))
    t = np.linspace(0, 2 * pi, 41)
    rim = np.c_[.158 * np.cos(t), 1.166 + np.where(np.sin(t) > 0, .160, .186) * np.sin(t), np.full(41, -.16)]
    q = settle(lambda x: np.maximum(shape(x), -window(x) - .004), rim, 40)
    p.add("head", lit(color, .22), loop(q, .0105, .0095, 6, unit(q - [0, 1.16, .1])))
    a = np.linspace(0, 2 * pi, 27)
    for y, r, thick, lean, shift in ((.930, .134, .042, .08, 0.), (.976, .124, .040, -.10, 1.1)):
        q = np.c_[r * np.cos(a) * (1 + .03 * np.sin(a * 3 + shift)), y + lean * .3 * np.cos(a) + .010 * np.sin(a) + .006 * np.sin(a * 2 + shift), r * np.sin(a) + .004]
        pos, nor, idx = loop(q, thick, thick * .76, 8)
        w = np.arange(len(pos)) % 8
        p.add("torso", color, (pos, nor, idx), "cloth", lambda q_, n, w=w: np.where(w % 4 == 2, .84, 1.0))
    tail(p, [(.060, .985, -.125), (.110, .955, -.160), (.108, .905, -.195), (.100, .855, -.212), (.098, .810, -.222)], color, lit(color, .3), (.036, .046, .056))


def tail(p, points, color, pale, wide):
    path = smooth_path(points, 4)
    t = np.linspace(0, 1, len(path))
    across = unit(np.stack([np.ones(len(t)), -.15 * np.ones(len(t)), -.35 + .1 * t], 1))
    w = np.interp(t, [0, .3, 1], wide)
    k = np.linspace(-1, 1, 7)
    n = unit(np.cross(np.gradient(path, axis=0), across))
    grid = path[:, None] + across[:, None] * (k[None] * w[:, None])[..., None] + n[:, None] * (.010 * np.sin(k * 5 + 1)[None] * (.3 + t[:, None]))[..., None]
    p.add("torso", color, cloth(grid, .015))
    for row in (-2, -4):
        p.add("torso", pale, sweep(grid[row], .0045, .0100, 5, n[row]))
    way = unit(path[-1] - path[-2])
    for i in range(7):
        q = grid[-1][i]
        p.add("torso", color if i % 2 else pale, sweep(np.stack([q - way * .006, q + way * .022, q + way * .044 + [0, 0, .004 * (i % 2)]]), A([.0095, .0105, .006]), None, 6, Z))


def long_scarf(p, body, color, pale):
    a = np.linspace(0, 2 * pi, 27)
    for y, r, thick, shift in ((.922, .134, .040, 0.), (.962, .120, .036, 1.1)):
        q = np.c_[r * np.cos(a) * (1 + .03 * np.sin(a * 3 + shift)), y + .010 * np.sin(a) + .008 * np.sin(a * 2 + shift), r * np.sin(a) + .004]
        pos, nor, idx = loop(q, thick, thick * .76, 8)
        p.add("torso", color, (pos, nor, idx))
    tail(p, [(.070, .960, -.130), (.095, .930, -.175), (.102, .885, -.205), (.098, .845, -.217), (.096, .805, -.225)], color, pale, (.036, .044, .052))


def satchel(p, solid, color, metal):
    c = A([.282, .455, -.015])
    rot = yaw(pi / 2) @ pitch(0)
    box_ = block(c, (.055, .092, .125), .028)
    p.add("torso", color, skin(box_, c - .17, c + .17, .0135, 220), "satin")
    f = outward(Face.on(box_, (0, c[1], c[2]), yaw(-pi / 2), .6), 0, 0, c)
    flap = poly([(-.106, -.030), (-.05, -.048), (.05, -.048), (.106, -.030), (.104, .068), (-.104, .068)], .020, 3)
    p.add("torso", lit(color, .10), f.inlay(flap, .013, .08, (0, .5, .8), sink=0), "satin")
    p.add("torso", CREAM, f.stitches(closed(flap * .90), .0021, .3, .018, .0135))
    buckle(p, "torso", metal, (f.at(0, -.036)[0][0] + [.012, 0, 0], np.column_stack([-Z, Y, X]) @ np.diag([1, 1, -1]) * 1.0), .038, .044, .0048)
    q = smooth_path([(.262, .545, -.115), (.150, .665, -.205), (-.020, .800, -.205), (-.110, .885, -.125), (-.130, .930, -.01), (-.060, .850, .15), (.120, .660, .21), (.258, .545, .095)], 4)
    shape = grow(solid, .012)
    near = settle(shape, q, 30)
    k = np.minimum(1, np.minimum(np.arange(len(q)), np.arange(len(q))[::-1]) / 3)[:, None]
    q = q + (near - q) * k
    n = slope(shape, q, 2e-3)
    p.add("torso", lit(color, -.12), sweep(q, .0175, .0070, 6, n), "satin")


def variants(make):
    """One maker a set of clothes, named like its model."""
    made = []
    for w in "ab":
        def one(w=w):
            return make(w)
        one.__name__ = f"{make.__name__}_{w}"
        made.append(one)
    return made


MAKERS = [posy_brimble, odalys] + [m for f in (cust_elder, cust_parent, cust_hauler, cust_teen, cust_clerk) for m in variants(f)]

if __name__ == "__main__":
    asked = [a for a in sys.argv[1:] if not a.startswith("-")]
    for make in MAKERS:
        if not asked or any(make.__name__.startswith(a) for a in asked):
            make().write()
