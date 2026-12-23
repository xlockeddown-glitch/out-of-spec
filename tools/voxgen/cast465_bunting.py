"""Bunting Okafor-Lund, Hullabaloo's barker: big, round and delighted, one arm open to everybody, the other a brass megaphone."""
from cast_sculpt import *

SKIN, WARM, SILVER, SILVER_LIT, SILVER_DARK = "#9B5834", "#C43F45", "#AEA8B2", "#C4BEC6", "#8E8794"
TEAL, TEAL_DARK, MUSTARD, CREAM, CREAM_DARK = "#146A67", "#0D4746", "#D08E10", "#CDB88F", "#A8906A"
MAGENTA, PLUM, PLUM_DARK, BAND, GOLD, BRASS = "#8E1C58", "#4A1C5A", "#33123F", "#B01C68", "#DDA42A", "#BC8424"

SOLE = "#1F6C62"
ELBOW = A([.420, .755, -.135])
AIM = unit(A([.60, .36, -.72]))
bunting = Person("bunting", {"torso": (0, .43, 0), "head": (0, .945, .01), "arm_l": (-.225, .845, 0), "arm_r": (.225, .845, 0),
                             "leg_l": (-.140, .43, 0), "leg_r": (.140, .43, 0), "head__TopHat": (.02, 1.30, .02), "arm_r__Megaphone": tuple(ELBOW)})

SKULL = blend(.08, egg((0, 1.165, .005), (.190, .180, .174)), egg((-.092, 1.072, -.045), (.118, .100, .112)),
              egg((.092, 1.072, -.045), (.118, .100, .112)), egg((0, 1.022, -.058), (.108, .076, .102)))
HAT = spin(-.20) @ pitch(.10)
HAT_AT = A([.012, 1.342, .012])


def shades(sides, low=.86):
    comb = np.where(np.arange(sides) % 2 == 0, 1.0, low)
    return lambda p, n: np.resize(comb, len(p))


# ---------------------------------------------------------------- body

LEVEL, HEIGHTS = np.linspace(.26, .96, 141), A([.30, .36, .44, .52, .585, .60, .615, .68, .76, .83, .88, .915])
WIDE = A([.330, .324, .312, .292, .272, .266, .273, .290, .292, .250, .185, .120])
DEEP = A([.272, .268, .262, .248, .234, .228, .234, .246, .240, .200, .150, .108])
BLUR = np.exp(-(np.arange(-8, 9) / 2.6)**2) / np.exp(-(np.arange(-8, 9) / 2.6)**2).sum()
WIDE, DEEP = [np.convolve(np.pad(np.interp(LEVEL, HEIGHTS, k), 8, "edge"), BLUR, "valid") for k in (WIDE, DEEP)]


def body(a, y, out=0.0):
    """Round her at the angle `a` (0 = her front, growing toward her right hand side) and the height y."""
    a, y = np.broadcast_arrays(A(a, float), A(y, float))
    c, s = np.sin(a), -np.cos(a)
    r = (np.abs(c)**2.2 + np.abs(s)**2.2)**(-1 / 2.2)
    return np.stack([(np.interp(y, LEVEL, WIDE) + out) * r * c, y, (np.interp(y, LEVEL, DEEP) + out) * r * s], -1)


def tails(a):
    """The vest's lower edge: two points in front, a notch between them, level behind."""
    a = np.abs((A(a, float) + pi) % (2 * pi) - pi)
    return np.interp(a, [0, .40, .95, 1.6, pi], [.468, .352, .428, .445, .425])


def neckline(a):
    a = np.abs((A(a, float) + pi) % (2 * pi) - pi)
    return np.interp(a, [0, .10, .62, .95, pi], [.735, .745, .868, .885, .900])


ON_VEST = Face(lambda u, v: (body(u, v), unit(np.c_[np.sin(u), np.full(len(u), .05), -np.cos(u)])))


def torso():
    bunting.add("torso", MAGENTA, skin(blend(.05, egg((0, .455, 0), (.255, .110, .205)), egg((0, .400, 0), (.13, .075, .13))), (-.28, .30, -.23), (.28, .58, .23), .016, 260), "cloth")
    # The shirt under it all, with a placket and three small buttons.
    a = np.arange(28) * 2 * pi / 28
    bunting.add("torso", CREAM, sheet([body(a, np.full(28, y), -.010) for y in (.66, .72, .78, .83, .88, .915)], True, None, None, (0, .75, 0)))
    # The vest: 22 stripes, cut one by one and sewn together, so each has its own little belly.
    n = 22
    levels = 14
    for i in range(n):
        edge = A([i - .5, i, i + .5]) * 2 * pi / n
        lo, hi = tails(edge), neckline(edge)
        t = np.linspace(0, 1, levels)[:, None]
        y = lo + (hi - lo) * t
        plump = A([0, .0055, 0])
        grid = body(np.broadcast_to(edge, y.shape), y, plump)
        under = [body(edge, lo + .030, -.026), body(edge, lo - .002, -.012)]
        over = [body(edge, hi + .001, -.008), body(edge, hi - .012, -.016)]
        color = MUSTARD if i % 2 else TEAL
        shade = lambda p, m: np.interp(p[:, 1], [.57, .592, .60, .608, .63], [1, .80, .62, .80, 1])
        bunting.add("torso", color, sheet(np.concatenate([under, grid, over]), False, None, None, (0, .62, 0)), "cloth", shade)
    a = np.linspace(0, 2 * pi, 45)
    bunting.add("torso", TEAL_DARK, loop(body(a, tails(a), .0015), .0050, sides=5), "cloth")
    b = np.arange(-7, 8) * pi / 22
    bunting.add("torso", TEAL_DARK, sweep(body(b, neckline(b), .0015), .0050, None, 5, unit(body(b, neckline(b)) * [1, 0, 1])), "cloth")
    # The lap of the front, and the three great buttons.
    y = np.linspace(.450, .730, 12)
    bunting.add("torso", TEAL_DARK, sweep(body(np.full(12, -.115), y, .003), .0030, None, 4, -Z), "cloth")
    for y, tilt in ((.700, .1), (.602, -.1), (.505, .05)):
        p = body(0.0, y, .004)
        rot = pitch(-pi / 2 + tilt * .3)
        bunting.add("torso", BRASS, turn([(.030, -.006), (.0375, .000), (.0385, .007), (.0345, .0125), (.0300, .0105), (.0270, .0125), (.0180, .0205), (0, .0235)], 18, rot, p), "metal")
    for y in (.775, .815, .850):
        p = body(0.0, y, -.011)
        bunting.add("torso", CREAM_DARK, turn([(.0090, 0), (.0085, .004), (0, .0050)], 9, pitch(-pi / 2), p), "satin")
    # Pocket flaps.
    for s in (-1, 1):
        flap = poly([(-.20, -.022), (.20, -.030), (.21, .026), (-.21, .030)], .012, 3) * [1, 1]
        flap = flap * [s, 1]
        flap = (flap if s > 0 else flap[::-1]) + [s * .78, .505]
        bunting.add("torso", TEAL, ON_VEST.inlay(flap, .017, .10, (0, .55, .8), bulge=.002), "cloth")
        bunting.add("torso", MUSTARD, ON_VEST.stitches(closed(flap.mean(0) + (flap - flap.mean(0)) * [.87, .74]), .0018, .35, .020, .0178), "cloth")
        p = body(s * .78, .497, .018)
        rot = yaw(-s * .72) @ pitch(-pi / 2)
        bunting.add("torso", BRASS, turn([(.0150, -.003), (.0165, .004), (.0130, .009), (0, .0120)], 12, rot, p), "metal")
    ruffle("torso", (0, .905, .004), Y, .080, .088, 64, 8, .024, 2, flat=.88, droop=.026)


def ruffle(part, at, way, inner, wide, cols, waves, high, seed, flat=1.0, droop=0.0):
    """A frill gathered onto a ring: flat at the seam, waving at its edge, with a real edge."""
    rng = np.random.default_rng(seed)
    way = unit(A(way, float))
    x = unit(np.cross(way, Z if abs(way[2]) < .8 else X))
    z = np.cross(x, way)
    a = np.arange(cols) * 2 * pi / cols
    w = np.sin(a * waves + .7 * np.sin(a * 2 + rng.random() * 6)) + .12 * np.sin(a * (waves * 2 + 1) + rng.random() * 6)
    long = 1 + .12 * np.sin(a * 3 + rng.random() * 6) + .10 * w

    def ring(t, lift):
        r = inner + wide * t * long
        h = high * max(t, 0)**1.2 * w + lift + droop * np.sin(pi * t * .8) - droop * t**2 * 1.4
        return A(at) + np.outer(r * np.cos(a), x) + np.outer(r * np.sin(a) * flat, z) + np.outer(h, way)
    rows = [ring(-.10, .000), ring(.12, .010), ring(.42, .008), ring(.72, .005), ring(.99, .004), ring(1.0, -.004), ring(.50, -.006)]
    g = np.stack(rows)
    d = g[3] - g[2]
    n = np.cross(np.gradient(g, axis=0)[2], np.roll(g[2], -1, 0) - np.roll(g[2], 1, 0))
    if (n @ way).sum() < 0:
        g = g[:, ::-1]
        w = w[::-1]
    shade = np.concatenate([(.92 + .10 * np.clip(w, -1, 1)) * k for k in (.75, .85, .95, 1.03, 1.08, .9, .7)])
    bunting.add(part, CREAM, sheet(g, True), "cloth", lambda p, m: shade)


# ---------------------------------------------------------------- head

def head():
    nose = egg((0, 1.130, -.190), (.030, .025, .030))
    whole = blend(.03, blend(.014, SKULL, nose), limb([(0, .87, .01), (0, 1.02, .01)], [.086, .090]))
    # Laughing cheeks push up; a second chin sits under the first.
    whole = blend(.02, whole, egg((-.104, 1.108, -.120), (.046, .036, .040)), egg((.104, 1.108, -.120), (.046, .036, .040)))
    whole = creased(whole, [((-.075, .985, -.135), (0, .966, -.150), .012, -.006), ((0, .966, -.150), (.075, .985, -.135), .012, -.006)])
    front = Face.on(blend(.02, SKULL, egg((-.104, 1.108, -.120), (.046, .036, .040)), egg((.104, 1.108, -.120), (.046, .036, .040))), (0, 1.165, 0))

    def glow(p, n):
        base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
        d = np.min([np.linalg.norm((p - A([s * .128, 1.100, -.13])) / [.048, .034, .1], axis=1) for s in (-1, 1)], 0)
        k = np.exp(-d**2.4) * .72
        k = np.maximum(k, .20 * np.exp(-(np.linalg.norm((p - A([0, 1.128, -.212])) / .034, axis=1))**4))
        return base + (warm - base) * k[:, None]
    bunting.add("head", SKIN, skin(whole, (-.25, .85, -.26), (.25, 1.37, .21), .0094, 1500), "skin", glow)
    for s in (-1, 1):
        ear = egg((s * .205, 1.120, .000), (.026, .044, .030), yaw(s * .4))
        bunting.add("head", SKIN, skin(ear, (s * .205 - .05, 1.05, -.05), (s * .205 + .05, 1.19, .05), .0080, 110), "skin")
        at = A([s * .220, 1.056, -.030])
        bunting.add("head", GOLD, loop([at + [0, .018 + .012 * cos(b), .012 * sin(b)] for b in np.linspace(0, 2 * pi, 11)], .0030, sides=5, normal=X), "metal")
        bunting.add("head", GOLD, turn([(0, -.027), (.014, -.023), (.0245, -.008), (.0245, .006), (.014, .021), (.007, .025), (0, .026)], 14, np.eye(3), at + [0, -.018, 0]), "metal")

    # Merry eyes, pushed half shut by the laugh; shut, they are two happy arches.
    Eyes(bunting, front, .076, .020, .035, .034, iris="#3A1A10", ink="#180B08", lash="#22100C", lashes=3, look=(0, .002), big=1.0, pupil=.75, line=.0056, smile=.95)
    bunting.bits = [b for b in bunting.bits if b[0] != "eyes_shut"]
    t = np.linspace(-.10, pi + .10, 15)
    for s in (-1, 1):
        arch = np.c_[s * .076 + .036 * np.cos(t), .006 + .026 * np.sin(t)]
        bunting.add("eyes_shut", "#22100C", front.line(arch, .0058 * (.45 + .65 * np.sin(np.linspace(.25, pi - .25, 15))), .0026, 6), "satin")
        for k in range(3):
            root = A([.034 - .006 * k, .014 + .008 * k])
            tip = root + A([.013, .006 + .005 * k])
            bunting.add("eyes_shut", "#22100C", front.line(A([root, (root + tip) / 2, tip]) * [s, 1] + [s * .076, 0], A([.0042, .0032, .001]), .0028, 5), "satin")
        brow(bunting, front, "#7E7682", [(s * .034, .066), (s * .060, .086), (s * .092, .084), (s * .120, .060)], .0120, lift=.005)
        for i in range(3):  # inked blush, as the brochure draws it
            u, v = s * (.106 + .016 * i), -.045 - .004 * i
            bunting.add("head", "#B8323F", front.line([(u - .006, v - .011), (u + .006, v + .011)], A([.0026, .0030]), .0006, 5), "skin")
        bunting.add("head", "#6E3219", front.line([(s * .080, -.052), (s * .092, -.064), (s * .092, -.082)], A([.001, .0040, .001]), .001, 5), "skin")
    # The laugh.
    t = np.linspace(0, 1, 19)
    top = np.c_[-.080 + .160 * t, -.066 - .010 * np.sin(pi * t)]
    low = np.c_[.080 - .160 * t, -.066 - .112 * np.abs(np.sin(pi * t))**.60]
    laugh = np.vstack([top, low[1:-1]])
    bunting.add("head", "#4A1218", front.inlay(laugh, .0022, .05, middle=(0, -.112)), "satin")
    teeth = np.vstack([top * [.86, 1] + [0, -.0035], np.c_[.060 - .120 * t[::2], -.080 - .0170 * np.abs(np.sin(pi * t[::2]))**.5]])
    bunting.add("head", "#FFF9EC", front.inlay(teeth, .0060, .08, middle=(0, -.084), bulge=.0015), "gloss")
    bunting.add("head", "#C24A52", front.inlay(oval((0, -.148), .043, .026, 18, top=1.25), .0050, .22, bulge=.006), "satin")
    bunting.add("head", "#8E2B38", front.line([(0, -.128), (0, -.146), (0, -.160)], A([.0010, .0022, .0010]), .0108, 5), "satin")
    bunting.add("head", "#8A3527", front.line(closed(laugh), .0042, .0012, 6), "skin")


def curl(at, out, size, way, start, color, steps, sides):
    bunting.add("head", color, snail(at, out, size, way, start, 1.30, steps, sides), "satin", shades(sides, .84))


def hair():
    c, rad = A([0, 1.190, .030]), A([.205, .165, .190])
    cap = cut(.02, blend(.03, egg(c, rad), egg((0, 1.08, .075), (.170, .12, .125))), egg((0, 1.115, -.20), (.182, .180, .18)))
    bunting.add("head", SILVER_DARK, skin(cap, (-.24, .94, -.20), (.24, 1.38, .25), .0150, 240), "satin")
    rng = np.random.default_rng(5)
    # By hand round the face: small curls under the brim, then fat ones tumbling past the ears.
    placed = [((-.034, 1.297, -.164), .046), ((.044, 1.299, -.160), .048), ((.118, 1.290, -.138), .046), ((-.108, 1.290, -.142), .048),
              ((-.082, 1.322, -.112), .050), ((-.150, 1.312, -.060), .054), ((.182, 1.246, -.100), .052), ((-.176, 1.244, -.104), .054), ((.226, 1.186, -.058), .054), ((-.224, 1.176, -.060), .054),
              ((.246, 1.106, .010), .058), ((-.246, 1.100, .012), .060), ((.226, 1.030, .046), .056), ((-.228, 1.022, .050), .056)]
    front = len(placed)
    n = 260
    for i in range(n):
        y = 1 - 2 * (i + .5) / n
        a = i * 2.39996
        d = A([cos(a) * (1 - y * y)**.5, y, sin(a) * (1 - y * y)**.5])
        p = c + d * rad * [1.06, 1.12, 1.06]
        if p[1] < 1.005 or p[1] > 1.282 or p[2] < .02:
            continue
        size = .068 + .012 * rng.random()
        if all(np.linalg.norm(p - A(q)) > .660 * (size + s) for q, s in placed):
            placed.append((tuple(p), size))
    for i, (p, size) in enumerate(placed):
        high = (A(p) - HAT_AT) @ HAT
        if np.hypot(high[0], high[2]) < .27:  # nothing grows through the brim
            p = A(p) - HAT[:, 1] * max(0, high[1] + .047)
        out = unit((A(p) - c) / rad**2) + rng.normal(size=3) * .22 + ([0, -.1, -.35] if i < 10 else [0, 0, 0])
        curl(A(p) + unit(out) * .004, out, size, 1 if rng.random() < .5 else -1, rng.random() * 6.3, SILVER_LIT if i % 2 == 0 else SILVER, *((15, 7) if i < front else (12, 6)))
    for s in (-1, 1):  # two loose ringlets that bounce at her neck
        bunting.add("head", SILVER_LIT, ringlet((s * .222, 1.040, .010), (s * .236, .930, .000), .021, .015, 1.6, s, s, 7, 14), "satin", shades(7))


def hat():
    part = "head__TopHat"

    def put(shape):
        return shape[0] @ HAT.T + HAT_AT, shape[1] @ HAT.T, shape[2]
    n = 40
    a = np.arange(n) * 2 * pi / n

    def ring(r, y, bend=0.0, k=.94):
        """The brim dips before and behind, and curls up at either side."""
        r, y = np.broadcast_to(A(r, float), n), np.broadcast_to(A(y, float), n)
        return np.c_[r * np.cos(a), y + bend * (np.abs(np.cos(a))**2.2 * .092 - .020 * np.abs(np.sin(a))), r * k * np.sin(a)]
    brim = [ring(.150, -.008), ring(.200, -.006, .10), ring(.245, -.004, .50), ring(.276, .000, .92), ring(.286, .007, 1.04), ring(.281, .015, 1.05), ring(.268, .015, .92), ring(.236, .008, .48), ring(.200, .006, .10), ring(.160, .010)]
    bunting.add(part, PLUM, put(sheet(brim, True)), "cloth", lambda p, m: np.repeat([.55, .62, .7, .8, 1.0, 1.15, 1.1, 1.0, .9, .8], n))
    # A tall crown that has been sat on: it leans, bellies out at the top, and has two dents.
    levels = A([0, .03, .08, .14, .20, .25, .282, .296, .300, .292, .286])
    wide = A([.158, .157, .155, .156, .163, .173, .180, .178, .168, .150, .0])

    def crown(y, r):
        dent = 1 - .060 * np.exp(-((a - 4.1) / .45)**2 - ((y - .17) / .05)**2) - .050 * np.exp(-((a - .4) / .40)**2 - ((y - .12) / .045)**2)
        lean = A([-.035, 0, .030]) * (y / .3)**1.6
        sag = .010 * np.sin(a * 2 + 1) * (y / .3)**3
        return np.c_[r * dent * np.cos(a), y + sag, r * .95 * dent * np.sin(a)] + lean
    bunting.add(part, PLUM, put(sheet([crown(y, r) for y, r in zip(levels, wide)], True, None, None, (0, .1, 0))), "cloth", lambda p, m: np.repeat([.8, .82, .95, 1.05, 1.1, 1.12, 1.12, 1, .95, .85, .8], n))
    # The band: a scarf wound twice, folds and all.
    rows = []
    for t in np.linspace(0, 1, 9):
        y = .008 + .076 * t + .007 * np.sin(a * 2 + 2) * t
        fold = .0085 * abs(np.sin(pi * t))**.4 + .0045 * np.sin(t * 13 + a * 1.0 + .8 * np.sin(a * 3))
        rows.append(crown(y.mean(), .157 + fold) * [1, 0, 1] + np.c_[np.zeros(n), y, np.zeros(n)])
    bunting.add(part, BAND, put(sheet(rows[::-1], True, None, None, (0, .05, 0))), "cloth", lambda p, m: np.concatenate([.86 + .20 * np.sin(t * 13 + a + .8 * np.sin(a * 3)) for t in np.linspace(1, 0, 9)]))
    side = Face(on_crown)
    # A gold star, folded out of tin.
    star, turn_by = [], .16
    for i in range(10):
        r = .064 if i % 2 == 0 else .028
        b = i * pi / 5 + pi / 2 + turn_by
        star.append((r * cos(b), r * sin(b)))
    star = A(star)
    p, rot = side.frame(.052, .062)
    pos, nor, idx = [], [], []
    for i in range(10):
        q = [np.r_[star[i], -.012], np.r_[0, 0, -.036], np.r_[star[(i + 1) % 10], -.012]]
        r = [np.r_[star[i], -.012], np.r_[star[(i + 1) % 10], -.012], np.r_[star[(i + 1) % 10], .010], np.r_[star[i], .010]]
        for corners in (q, r[:3], [r[0], r[2], r[3]]):
            m = unit(np.cross(corners[1] - corners[0], corners[2] - corners[0]))
            if m @ (np.mean(corners, 0) - A([0, 0, .02])) < 0:
                m = -m
            k = len(pos)
            pos += corners
            nor += [m] * 3
            idx.append([k, k + 1, k + 2] if np.cross(corners[1] - corners[0], corners[2] - corners[0]) @ m < 0 else [k, k + 2, k + 1])
    bunting.add(part, GOLD, put((A(pos) @ rot.T + p, A(nor) @ rot.T, A(idx))), "metal")
    # The patch, in five big stitches a side.
    patch = tilted(poly([(-.043, -.042), (.045, -.038), (.041, .044), (-.046, .040)], .008, 3), (-.078, .165), .22)
    bunting.add(part, "#7A4A30", put(side.inlay(patch, .0065, .10, (0, .5, .8))), "cloth")
    edge = closed(patch)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))]
    for t in np.linspace(0, far[-1], 13)[:-1]:
        q = A([np.interp(t, far, edge[:, 0]), np.interp(t, far, edge[:, 1])])
        out = unit(q - patch.mean(0))
        bunting.add(part, "#D9B27A", put(side.line([q - out * .010, q, q + out * .009], .0022, .0070, 5)), "cloth")


def on_crown(u, v):
    """The hat's front at (u, v), in the hat's own frame."""
    r = np.interp(v, [0, .03, .08, .14, .20, .25, .282], [.158, .157, .155, .156, .163, .173, .180])
    lean = np.outer((v.clip(0) / .3)**1.6, [-.035, 0, .030])
    x = (u - lean[:, 0]) / r
    z = -np.sqrt(np.clip(1 - x * x, .02, 1))
    return np.c_[u, v, z * r * .95 + lean[:, 2]], unit(np.c_[x, np.zeros(len(u)), z])


# ---------------------------------------------------------------- arms

def puff(part, points, radii, gather, cols, rows, seed, color=CREAM):
    """A full sleeve or breeches leg: cloth gathered into a band at each end, slack in the middle."""
    rng = np.random.default_rng(seed)
    at = tube(points, radii)
    mid = tube(points, [.001, .001])
    u = np.arange(cols) / cols
    a = u * 2 * pi
    pleat = .65 * np.sin(a * 9 + 1.1 * np.sin(a * 2 + rng.random() * 6)) + .45 * np.sin(a * 5 + rng.random() * 6)
    slack = [rng.random(4) * 6.3 for _ in range(3)]
    grid, shade = [], []
    for v in np.linspace(0, 1, rows):
        tight = np.interp(v, *gather)
        loose = sum(np.sin(a * (k + 2) + v * (5 + 3 * k) + slack[0][k]) for k in range(3)) / 3 * (1 - tight)
        wrinkle = 1 + .075 * tight * pleat + .045 * loose
        q, c = at(u, np.full(cols, v)), mid(u, np.full(cols, v))
        grid.append(c + (q - c) * wrinkle[:, None])
        shade.append(1 + .16 * tight * np.clip(pleat, -1, 1) + .09 * loose)
    g = np.stack(grid)
    bunting.add(part, color, sheet(g, True, None, None, None if part.startswith("leg") else None), "cloth", lambda p, n: np.concatenate(shade))


def arms():
    # The one arm is open to everybody.
    puff("arm_l", [(-.150, .835, .005), (-.235, .845, .002), (-.360, .800, -.020), (-.480, .822, -.050), (-.560, .880, -.075)],
         [.060, .118, .132, .125, .062], ([0, .25, .62, 1], [.4, .10, .15, 1]), 40, 15, 4)
    way = unit(A([-.76, .58, -.25]))
    end = A([-.560, .880, -.075])
    ruffle("arm_l", end, way, .046, .052, 40, 7, .018, 6)
    palm = unit(A([.05, .22, -.97]) - way * (A([.05, .22, -.97]) @ way))
    thumb = np.cross(palm, way)
    rot = np.column_stack([palm, -way, -thumb])
    wrist = end + way * .085
    open_hand = blend(.018, moved(hand(1.55, (.16, .06, .08, .20), .02, .22, -1, 1.26), wrist, rot), limb([end - way * .03, wrist], [.043, .036]))
    bunting.add("arm_l", SKIN, skin(open_hand, wrist - .22, wrist + .22, .0068, 980), "skin")
    # The other ends in the megaphone.
    puff("arm_r", [(.150, .835, .005), (.235, .845, .002), (.335, .800, -.040), tuple(ELBOW - AIM * .02)], [.060, .114, .120, .074], ([0, .25, .62, 1], [.4, .10, .15, 1]), 40, 14, 9)
    megaphone()


def megaphone():
    part = "arm_r__Megaphone"
    x = unit(np.cross(AIM, Y))
    rot = np.column_stack([x, AIM, np.cross(x, AIM)])

    def put(shape):
        return shape[0] @ rot.T + ELBOW, shape[1] @ rot.T, shape[2]
    n = 28
    bunting.add(part, BRASS, put(turn([(.070, -.030), (.088, -.030), (.092, -.022), (.092, .016), (.088, .024), (.080, .025), (.077, .080), (.076, .098), (.084, .099), (.088, .106), (.088, .130), (.083, .138), (.070, .139)], n)), "metal")
    bunting.add(part, GOLD, put(turn([(.066, .136), (.069, .180), (.078, .235), (.092, .290), (.112, .345), (.139, .400), (.168, .440), (.176, .444), (.182, .452), (.180, .462), (.171, .464), (.164, .456)], n)), "metal")
    ribs = 32
    inside = turn([(.164, .456), (.146, .420), (.116, .355), (.083, .290), (.062, .232), (0, .226)], ribs)
    fade = np.repeat([1.35, 1.05, .8, .42, .12, .06], ribs) * np.tile(np.where(np.arange(ribs) % 2 == 0, 1.35, .60), 6)
    bunting.add(part, "#5A3A14", put(inside), "cloth", lambda p, m: fade)
    for y, r, k in ((-.003, .092, 9), (.118, .088, 9)):
        for i in range(k):
            b = (i + .5) * 2 * pi / k
            d = A([cos(b), 0, sin(b)])
            lie = np.column_stack([np.cross(d, Y), d, Y])
            bunting.add(part, GOLD, put(turn([(.0092, -.002), (.0066, .0056), (0, .0076)], 6, lie, d * r + [0, y, 0])), "metal")
    for t in (.262,):  # a seam ring half way up the horn
        a = np.linspace(0, 2 * pi, n + 1)
        bunting.add(part, BRASS, put(loop(np.c_[.0870 * np.cos(a), np.full(n + 1, t), .0870 * np.sin(a)], .0050, sides=6)), "metal")


def sole(part, x, rot):
    """A stage sole: a thick slab with square lugs all round its edge."""
    n = 28
    a = np.arange(n) * 2 * pi / n
    out = np.c_[np.sign(np.cos(a)) * np.abs(np.cos(a))**.8 * .101, np.sign(np.sin(a)) * np.abs(np.sin(a))**.86 * .152 - .032]
    out[:, 0] *= np.interp(out[:, 1], [-.18, -.09, .02, .12], [1.02, 1.08, .94, .97])
    mid = A([0, -.032])

    def ring(y, k):
        o = mid + (out - mid) * k
        return np.c_[o[:, 0], np.full(n, y), o[:, 1]] @ rot.T + [x, 0, 0]
    bunting.add(part, SOLE, sheet([ring(.018, 0), ring(.018, .97), ring(.022, 1.0), ring(.042, 1.0), ring(.047, .97), ring(.049, .80)], True, -Y, None, (x, .03, -.03)), "satin")
    for i in range(0, n, 2):
        p = mid + (out[i] - mid) * .925
        d = out[(i + 1) % n] - out[i - 1]
        turned = yaw(float(np.arctan2(-d[1], d[0])))
        box, side = [], []
        for ax, sg in ((0, 1), (0, -1), (2, 1), (2, -1), (1, -1)):
            m = np.eye(3)[ax] * sg
            e, f = np.eye(3)[(ax + 1) % 3], np.eye(3)[(ax + 2) % 3]
            half = A([.0125, .0105, .0115])
            box += [(m + e * q[0] + f * q[1]) * half for q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            side += [m] * 4
        q = A(box) @ turned.T + [p[0], .0105, p[1]]
        idx = np.vstack([[[k, k + 1, k + 2], [k, k + 2, k + 3]] for k in range(0, 20, 4)])
        bunting.add(part, SOLE, (q @ rot.T + [x, 0, 0], A(side) @ turned.T @ rot.T, idx), "satin")


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .190
    puff(part, [(s * .085, .520, 0), (s * .125, .430, .000), (s * .168, .330, -.004), (x, .245, -.002), (x, .185, .004)], [.110, .150, .162, .148, .080],
         ([0, .4, .62, 1], [.2, .16, .42, 1]), 40, 14, 20 + s, MAGENTA)
    boot(bunting, part, x, s, 1.06, 1.12, .215, TEAL, "#2E8076", "#0F5552", "#C79A55", BRASS, toe_out=.24, shaft=.084, tris=460, laced=False)
    bunting.bits = [b for b in bunting.bits if not (b[0] == part and any(np.allclose(b[5][0], A(hex_rgb(c)) / 255) for c in ("#2E8076", "#0F5552")))]
    sole(part, x, yaw(-s * .24))
    cuffed(bunting, part, TEAL, (x, .196, .034), Y, .092, .040, .013, wobble=.003, sides=20, seed=3 + s)
    turned = yaw(-s * .24)
    for y, z, w in ((.150, -.012, .086), (.092, -.030, .094)):  # brass buttons up the outside
        d = unit(A([s, .12, -.28]))
        lie = np.column_stack([np.cross(d, Y), d, np.cross(np.cross(d, Y), d)])
        lie[:, 0], lie[:, 2] = unit(lie[:, 0]), unit(lie[:, 2])
        at = turned @ A([s * w, y, z]) + [x, 0, 0]
        bunting.add(part, BRASS, turn([(.0150, -.012), (.0165, .003), (.0130, .009), (0, .0125)], 11, lie, at), "metal")


torso()
head()
hair()
hat()
arms()
for one in (-1, 1):
    leg(one)
bunting.write()
