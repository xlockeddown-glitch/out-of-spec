"""Nana Bea: small, round and sharp as a pin, in a cardigan she knitted herself, goggles pushed up into a silver bun."""
from cast_sculpt import *

SKIN, WARM, SILVER, SILVER_LIT, SILVER_DARK = "#AA6038", "#C8492F", "#A6A1A0", "#B8B3B0", "#8D8888"
WOOL, WOOL_DARK, SKIRT, SKIRT_DARK, CREAM = "#942347", "#65142F", "#2C5C5E", "#1C4042", "#D9BE92"
BRASS, LEATHER, BOOT, WOOD = "#B5832E", "#5A2F20", "#5E3A2A", "#B9793A"

nana = Person("nana", {"torso": (0, .34, 0), "head": (0, .705, .01), "arm_l": (-.200, .610, 0), "arm_r": (.200, .610, 0),
                       "leg_l": (-.118, .27, 0), "leg_r": (.118, .27, 0), "head__Goggles": (0, 1.09, -.10), "torso__Knitting": (0, .575, -.30)})

SKULL = blend(.08, egg((0, .920, .005), (.192, .175, .172)), egg((-.092, .832, -.040), (.122, .098, .112)),
              egg((.092, .832, -.040), (.122, .098, .112)), egg((0, .790, -.048), (.11, .066, .102)))
CAP = cut(.03, egg((0, .955, .035), (.232, .200, .200)), egg((0, .885, -.20), (.188, .185, .19)))
MIRROR = A([-1, 1, 1])


# ---------------------------------------------------------------- knitting

def leaves(c, d, n, long, wide, high):
    """Half a stitch each: a plump little leaf of yarn lying along `d` on the ground `n`."""
    d = unit(d - n * (d * n).sum(1)[:, None])
    side = np.cross(n, d)
    long, wide, high = (np.broadcast_to(A(v, float), len(c))[:, None] for v in (long, wide, high))
    low, top = c - d * long * .5 - n * high * .75, c + d * long * .5 - n * high * .75
    p = [low, c - side * wide * .5, c - d * long * .20 + n * high, c + d * long * .20 + n * high, c + side * wide * .5, top]
    m = [n * .7 - d, n * .35 - side, n - d * .25, n + d * .25, n * .35 + side, n * .7 + d]
    tri = A([[0, 1, 2], [0, 2, 4], [1, 3, 2], [2, 3, 4], [1, 5, 3], [3, 5, 4]])
    k = len(c)
    pos, nor = np.stack(p, 1).reshape(-1, 3), unit(np.stack(m, 1).reshape(-1, 3))
    return pos, nor, (tri[None] + np.arange(k)[:, None, None] * 6).reshape(-1, 3)


def yarn(seed):
    """Lit along the top of each strand, dark where it dives under the next; no two stitches quite alike."""
    def tint(p, n):
        k = len(p) // 6
        own = 1 + .07 * np.random.default_rng(seed).normal(size=k).clip(-1.6, 1.6)
        return (own[:, None] * A([.62, .78, 1.12, 1.12, .78, .62])).ravel()
    return tint


def knit(part, color, at, cols, rows, keep_it=None, high=.010, seed=1, fat=1.0):
    """Stocking stitch over at(u, v) (u round, v up, both 0..1): two leaves a stitch, leaning together."""
    u, v = np.meshgrid((np.arange(cols) + .5) / cols, (np.arange(rows) + .5) / rows)
    u, v = u.ravel(), v.ravel()
    if keep_it is not None:
        on = keep_it(at(u, v))
        u, v = u[on], v[on]
    e = 1e-3
    du, dv = (at(u + e, v) - at(u - e, v)) / (2 * e) / cols, (at(u, v + e) - at(u, v - e)) / (2 * e) / rows
    n = unit(np.cross(dv, du))
    p = at(u, v)
    wide, tall = np.linalg.norm(du, axis=1), np.linalg.norm(dv, axis=1)
    for s in (-1, 1):
        nana.add(part, color, leaves(p + du * .235 * s, dv + du * .42 * s, n, tall * 1.55, wide * .56 * fat, high), "cloth", yarn(seed + s))


def tube(points, radii, start=0.0, squash=1.0):
    """at(u, v) round a bent tube; u = 0 looks along the reference side."""
    p = smooth_path(A(points, float), 6)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    far /= far[-1]
    d = unit(np.gradient(p, axis=0))
    x = [unit(np.cross(d[0], Y if abs(d[0][1]) < .8 else Z))]
    for way in d[1:]:
        x.append(unit(x[-1] - way * (x[-1] @ way)))
    x = A(x)
    y = np.cross(d, x)

    def at(u, v):
        u, v = np.broadcast_arrays(A(u, float), A(v, float))
        def along(a):
            return np.stack([np.interp(v, far, a[:, i]) for i in range(3)], -1)
        r = np.interp(v, np.linspace(0, 1, len(radii)), radii)[..., None]
        a = (u * -2 * pi + start)[..., None]
        return along(p) + r * (np.cos(a) * along(x) + np.sin(a) * along(y) * squash)
    return at


def ground(part, color, at, cols, rows, lo=0.0, hi=1.0, inside=None, sink=.0):
    """The dark cloth under the stitches."""
    v = np.linspace(lo, hi, rows)
    u = np.arange(cols) / cols
    g = np.stack([at(u, np.full(cols, k)) for k in v])
    nana.add(part, color, sheet(g, True, None, None, inside))


# ---------------------------------------------------------------- body

LEVEL = A([.330, .352, .400, .470, .540, .600, .640, .670, .690])
WIDE = A([.268, .282, .284, .272, .250, .216, .178, .138, .112])
DEEP = A([.232, .244, .244, .232, .208, .176, .146, .118, .102])


def body(u, v, out=0.0):
    u, v = np.broadcast_arrays(A(u, float), A(v, float))
    y = LEVEL[0] + (LEVEL[-1] - LEVEL[0]) * v
    a = u * 2 * pi - pi / 2
    c, s = np.cos(a), np.sin(a)
    r = (np.abs(c)**2.3 + np.abs(s)**2.3)**(-1 / 2.3)
    return np.stack([(np.interp(y, LEVEL, WIDE) + out) * r * c, y, (np.interp(y, LEVEL, DEEP) + out) * r * s], -1)


def front_of(x, y):
    """The cardigan's front at (x, y), a little out from the ground cloth."""
    w, d = np.interp(y, LEVEL, WIDE), np.interp(y, LEVEL, DEEP)
    return -d * (1 - np.abs(np.clip(x / w, -.98, .98))**2.3)**(1 / 2.3)


OVER = Face(lambda u, v: (np.c_[u, v, front_of(u, v)], unit(np.c_[u * 2.2, np.full(len(u), .12), np.full(len(u), -1.0) * np.interp(v, LEVEL, WIDE)])))
LAP = -.030  # the button band runs a little to her left


def cardigan():
    ground("torso", WOOL_DARK, body, 32, 8, .02, 1.0, (0, .5, 0))
    rows = [body(np.arange(32) / 32, np.full(32, .05), -.004), body(np.arange(32) / 32, np.full(32, .0), -.012), body(np.arange(32) / 32, np.full(32, .05), -.040), body(np.arange(32) / 32, np.full(32, .3), -.060)]
    nana.add("torso", WOOL_DARK, sheet(rows, True, None, None, (0, .335, 0)))

    def wanted(p):
        vee = (p[:, 2] < 0) & (np.abs(p[:, 0] - LAP * .5) < (p[:, 1] - .595) * .95 + .012)
        band = (p[:, 2] < 0) & (np.abs(p[:, 0] - LAP) < .026)
        sleeve = (p[:, 1] > .668) | (np.abs(p[:, 0]) > .165) & (p[:, 1] > .57) & (np.abs(p[:, 2]) < .09)
        return ~(vee | band | sleeve)
    main = lambda u, v: body(u, .115 + .885 * v)
    knit("torso", WOOL, main, 30, 9, wanted, .0125, 3)
    # Hem: one row of tall ribs, and a rolled edge that shows below it.
    u = np.arange(44) / 44
    p, q = body(u, np.full(44, .085), .001), body(u, np.full(44, .10), .001)
    n = unit(p * [1, 0, 1])
    nana.add("torso", WOOL, leaves(p + [0, .009, 0], q - p, n, .060, .037, .0135), "cloth", yarn(8))
    # The button band: a plait of its own from the neck to the hem.
    for s in (-1, 1):
        y = np.linspace(.350, .600, 11)
        x = np.full(11, LAP + s * .0115)
        c, n = OVER.at(x, y)
        nana.add("torso", WOOL, leaves(c + n * .008, np.tile(A([s * .55, 1, 0]), (11, 1)), n, .037, .021, .012), "cloth", yarn(20 + s))
    for i, y in enumerate((.572, .488, .402)):
        button(LAP, y, (.10, -.2, .35)[i])
    # The shawl collar: a thick roll, up from the first button and round the back of the neck.
    ring = [(LAP + .010, .588, -.212), (.052, .630, -.188), (.112, .672, -.118), (.140, .694, -.010), (.105, .706, .085), (0, .710, .122),
            (-.105, .706, .085), (-.142, .694, -.010), (-.122, .672, -.118), (-.078, .630, -.186), (LAP - .012, .584, -.216)]
    roll = tube(ring, [.024, .036, .040, .040, .040, .040, .040, .040, .040, .036, .022], 0)
    ground("torso", WOOL_DARK, roll, 8, 18)
    knit("torso", WOOL, roll, 7, 20, lambda p: ~((p[:, 1] < .675) & (np.linalg.norm(p[:, [0, 2]], axis=1) < .115)), .0115, 5, 1.05)


def button(x, y, tilt):
    p, n = OVER.at(x, y)
    z = -n[0]
    side = unit(np.cross(Y, z))
    rot = np.column_stack([side, np.cross(z, side), z]) @ spin(tilt)
    at = p[0] + n[0] * (.068 if y > .55 else .024)
    lie = rot @ pitch(-pi / 2)
    nana.add("torso", WOOD, turn([(.0255, -.010), (.0300, -.004), (.0305, .003), (.0275, .0075), (.0225, .0070), (.0200, .0040), (0, .0040)], 14, lie, at), "satin")
    for a in range(4):
        q = A([.0072 * (1 if a % 2 else -1), .0072 * (1 if a < 2 else -1), -.0046])
        nana.add("torso", "#4E2A16", turn([(.0046, 0), (.0030, .0008), (0, .0008)], 6, lie, at + rot @ q), "satin")
    for s in (-1, 1):
        nana.add("torso", CREAM, sweep(A([(s * .0072, -.0072, -.0052), (s * .0072, 0, -.0068), (s * .0072, .0072, -.0052)]) @ rot.T + at, .0022, None, 4, rot @ Z))


def chest():
    nana.add("torso", SKIN, skin(egg((0, .635, -.085), (.082, .080, .096)), (-.10, .54, -.20), (.10, .73, .03), .014, 130), "skin")


def skirt():
    cols = 44
    a = np.arange(cols) * 2 * pi / cols
    wave = np.cos(a * 12 + .5 * np.sin(a * 2)) + .35 * np.cos(a * 5 + 1)

    def ring(y, t, out=0.0):
        k = 1 + .050 * t**1.3 * wave
        w, d = .235 + .083 * t**.8 + out, .195 + .078 * t**.8 + out
        return np.c_[w * k * np.cos(a), y + .006 * t * wave, d * k * np.sin(a)]
    rows = [ring(.375, 0), ring(.330, .18), ring(.280, .42), ring(.240, .68), ring(.195, .90), ring(.172, 1), ring(.163, 1.01, .001), ring(.160, 1, -.006), ring(.168, .98, -.012), ring(.225, .66, -.012), ring(.33, .15, -.012)]
    nana.add("torso", SKIRT, sheet(rows[::-1], True), "cloth", lambda p, n: np.tile(.90 + .13 * np.clip(wave, -1, 1), len(rows)) * np.repeat([.4, .5, .6] + [1] * 8, cols))
    line = np.vstack([ring(.187, .94, .0008), ring(.187, .94, .0008)[:1]])
    nana.add("torso", SKIRT_DARK, sweep(line, .0016, None, 3, unit(line * [1, 0, 1]), caps=False))


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .118
    nana.add(part, CREAM, skin(limb([(x, .15, .03), (x, .26, .018), (x * .92, .39, .0)], [.060, .058, .060]), (x - .09, .08, -.08), (x + .09, .47, .12), .014, 120), "cloth",
             lambda p, n: 1 - .20 * (np.sin(np.arctan2(p[:, 2] - .02, p[:, 0] - x) * 12) > 0))
    boot(nana, part, x, s, .98, 1.12, .178, BOOT, "#4A2B1F", "#7A4C33", "#C79A55", BRASS, toe_out=.13, shaft=.070, tris=400)


# ---------------------------------------------------------------- head

def head():
    nose = blend(.012, egg((0, .876, -.182), (.034, .028, .032)), egg((0, .905, -.168), (.018, .030, .018)))
    whole = blend(.03, blend(.012, SKULL, nose), limb([(0, .64, .01), (0, .78, .01)], [.078, .080]))
    whole = creased(whole, [((-.060, .885, -.168), (-.096, .838, -.160), .012, -.003), ((.050, .876, -.17), (.070, .838, -.17), .011, -.002)])
    front = Face.on(SKULL, (0, .900, 0))

    def glow(p, n):
        base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
        d = np.min([np.linalg.norm((p - A([s * .142, .852, -.12])) / [.060, .040, .1], axis=1) for s in (-1, 1)], 0)
        k = np.exp(-d**2) * .55
        k = np.maximum(k, .42 * np.exp(-(np.linalg.norm((p - A([0, .874, -.205])) / .034, axis=1))**4))
        return base + (warm - base) * k[:, None]
    nana.add("head", SKIN, skin(whole, (-.25, .62, -.25), (.25, 1.12, .21), .0094, 1150), "skin", glow)
    for s in (-1, 1):
        rot = yaw(s * .45)
        ear = cut(.012, egg((s * .212, .846, .000), (.036, .048, .022), rot), egg((s * .220, .848, -.022), (.020, .030, .017), rot))
        nana.add("head", SKIN, skin(ear, (s * .212 - .06, .77, -.06), (s * .212 + .06, .92, .06), .0070, 130), "skin")

    Eyes(nana, front, .074, .012, .0265, .0310, iris="#2A150E", ink="#140A08", lash="#24110C", lashes=2, look=(.0045, 0), big=1.0, pupil=.8, line=.0050, smile=.45)
    brow(nana, front, "#C9C5C2", [(.030, .046), (.052, .062), (.082, .066), (.112, .054)], .0115, lift=.005)
    brow(nana, front, "#C9C5C2", [(-.038, .066), (-.058, .092), (-.086, .098), (-.120, .076)], .0130, lift=.005)
    # The smile goes up on one side only.
    p = smooth_path(A([(.034, -.070, 0), (.012, -.083, 0), (-.022, -.084, 0), (-.052, -.072, 0), (-.070, -.052, 0)]), 4)[:, :2]
    t = np.linspace(0, 1, len(p))
    nana.add("head", "#6A2C18", front.line(p, .0040 * (.35 + .75 * np.sin(pi * t)**.7), .0010, 6), "satin")
    nana.add("head", "#7A3A20", front.line([(-.062, -.043), (-.072, -.046), (-.079, -.056)], A([.0010, .0034, .0010]), .0008, 5), "skin")
    nana.add("head", "#7A3A20", front.line([(.030, -.063), (.037, -.067), (.039, -.074)], A([.0010, .0026, .0010]), .0008, 5), "skin")
    nana.add("head", "#9C4B2B", front.line([(.004, -.099), (-.012, -.102), (-.030, -.100)], A([.001, .0034, .001]), .0002, 5), "skin")
    for s in (-1, 1):  # laughing lines at the corners of her eyes
        for a, b, c in (((.110, .010), (.124, .014), (.139, .013)), ((.110, -.001), (.123, -.002), (.136, -.008))):
            nana.add("head", "#8A4526", front.line(A([a, b, c]) * [s, 1], A([.0008, .0022, .0007]), .0004, 4), "skin")
    for u, v in ((.050, -.018), (.063, -.012), (.060, -.028), (.076, -.022), (.088, -.030), (.072, -.038)):
        for s in (-1, 1):
            nana.add("head", "#8C4523", front.dot(s * u, v - (.003 if s > 0 else 0), .0030, .0008, sides=5))


def tress(points, size, flat=.55, steps=3, color=SILVER, middle=(0, .93, .03), sides=8, **more):
    q = smooth_path(A(points, float), steps)
    comb = np.where(np.arange(sides) % 2 == 0, 1.0, .82)
    more = {"root": .30, "tip": .10, "belly": .5, "groove": .06, **more}
    nana.add("head", color, lock(points, size, flat, steps, sides, unit(q - A(middle)), **more), "satin", lambda p, n: np.resize(comb, len(p)))


def hair():
    nana.add("head", SILVER_DARK, skin(CAP, (-.26, .73, -.19), (.26, 1.18, .26), .0125, 220), "satin")
    for s in (-1, 1):
        k = A([s, 1, 1])
        if s > 0:  # the long sweep across her brow, from the parting
            tress(A([(-.050, 1.100, -.125), (.035, 1.085, -.160), (.115, 1.045, -.160), (.180, .975, -.138), (.212, .900, -.108), (.208, .835, -.092), (.188, .785, -.094)]), .042, .50, color=SILVER_LIT, belly=.45, tip=.05)
            tress(A([(-.010, 1.105, -.120), (.075, 1.085, -.152), (.155, 1.030, -.140), (.215, .960, -.098), (.240, .890, -.060), (.222, .845, -.050)]), .046, .55, belly=.5)
        else:
            tress(A([(.052, 1.105, -.125), (.115, 1.065, -.145), (.172, 1.000, -.138), (.208, .920, -.112), (.210, .845, -.094), (.190, .785, -.094)]) * k, .040, .50, color=SILVER_LIT, belly=.45, tip=.05)
            tress(A([(.040, 1.108, -.115), (.120, 1.070, -.130), (.190, 1.005, -.108), (.232, .925, -.070), (.236, .865, -.050)]) * k, .046, .55, belly=.5)
        # The rolls over and behind the ears, tucked up at the bottom.
        tress(A([(.040, 1.130, -.070), (.150, 1.090, -.075), (.232, 1.005, -.042), (.268, .915, .000), (.258, .838, .030), (.205, .800, .045)]) * k, .058, .62, belly=.6, color=SILVER)
        tress(A([(.040, 1.140, -.010), (.160, 1.095, .000), (.244, .995, .040), (.262, .890, .080), (.225, .805, .095), (.160, .785, .100)]) * k, .062, .62, belly=.6, color=SILVER_LIT)
        tress(A([(.040, 1.130, .060), (.145, 1.065, .100), (.205, .955, .140), (.200, .850, .155), (.140, .785, .150), (.090, .785, .130)]) * k, .062, .62, belly=.6)
        tress(A([(.015, 1.120, .100), (.070, 1.050, .180), (.098, .940, .218), (.090, .840, .205), (.050, .780, .170)]) * k, .060, .62, belly=.55, color=SILVER_LIT if s > 0 else SILVER)
    tress([(0, 1.12, .10), (.005, 1.04, .195), (-.004, .930, .236), (.004, .840, .215), (0, .785, .170)], .050, .6, belly=.55, color=SILVER_DARK)
    bun()


def bun():
    """Twelve fat strands wound up and tucked into the middle."""
    n, per = 12, 5
    a = np.arange(n * per) * 2 * pi / (n * per)
    f = (np.arange(n * per) % per) / per
    puff = np.sin(pi * f)**.55
    comb = np.where(np.arange(n * per) % 2 == 0, 1.0, .88) * (.60 + .44 * puff)
    rng = np.random.default_rng(3)
    own = np.repeat(1 + .10 * (rng.random(n) - .5), per)
    c, rad = A([0, 1.150, .075]), A([.158, .108, .142])
    rows, shade = [], []
    for e in np.linspace(-1.25, 1.32, 10):
        b = a + .34 * e
        r = cos(e)**.72 * (1 + .105 * (puff - .5) * 2 * cos(e * .7) * own)
        y = sin(e) - .20 * max(0, e - .95)
        rows.append(np.c_[c[0] + rad[0] * r * np.cos(b), c[1] + rad[1] * y * (1 + .05 * puff * (e > 0)), c[2] + rad[2] * r * np.sin(b)])
        shade.append(comb * own)
    nana.add("head", SILVER_LIT, sheet(rows, True, None, None, c), "satin", lambda p, m: np.concatenate(shade))
    tip = c + [0, rad[1] * .90, 0]
    nana.add("head", SILVER, turn([(.050, -.012), (.042, .006), (.022, .014), (0, .016)], 12, np.eye(3), tip), "satin")
    a = np.linspace(0, 2 * pi, 33)
    low = np.c_[.128 * np.cos(a), 1.072 + .010 * np.sin(a * 2), .070 + .116 * np.sin(a)]
    nana.add("head", SILVER_DARK, loop(low, .024, sides=8), "satin", lambda p, m: np.resize([1, .82], len(p)))


def goggles():
    part = "head__Goggles"
    solid = egg((0, .965, .018), (.288, .240, .246))
    for s in (-1, 1):
        rot = yaw(-s * .34) @ pitch(-.62 + 1.12) @ spin(-s * .05)
        at = A([s * .093, 1.098, -.176])

        def put(shape):
            return shape[0] @ rot.T + at, shape[1] @ rot.T, shape[2]
        lie = pitch(-pi / 2)
        nana.add(part, BRASS, put(turn([(.056, -.004), (.058, .010), (.063, .016), (.072, .016), (.0775, .011), (.078, .001), (.073, -.005)][::-1], 16, lie)), "metal")
        nana.add(part, "#7E5820", put(turn([(.070, -.060), (.071, -.030), (.070, -.004)], 16, lie)), "metal")
        nana.add(part, "#7E5820", put(turn([(.0565, .008), (.0565, -.006)][::-1], 16, lie)), "metal")
        nana.add(part, "#2C6E72", put(turn([(.058, .000), (.044, .0062), (.024, .0098), (0, .0110)], 16, lie)), "gloss",
                 lambda p, n, at=at: np.clip(.86 + 5.5 * (at[1] - p[:, 1]), .6, 1.3))
        for r, b, e, w in ((.043, 1.85, 2.75, .0040), (.033, 2.1, 2.5, .0024)):
            a = np.linspace(b, e, 7)
            q = np.c_[r * np.cos(a), r * np.sin(a), np.full(7, -.0085)]
            nana.add(part, "#CFE8E2", put(sweep(q, w * np.sin(np.linspace(.25, pi - .25, 7)), .001, 5, Z)), "glow")
    nana.add(part, LEATHER, skin(limb([(-.034, 1.100, -.186), (0, 1.106, -.194), (.034, 1.100, -.186)], [.017, .015, .017]), (-.07, 1.05, -.23), (.07, 1.15, -.15), .0070, 110), "satin")
    mid, out = ring_on(solid, (0, 1.015, .02), pitch(.42), 23, .45, -.95, pi + .95)
    nana.add(part, LEATHER, sweep(mid + out * .004, .0215, .0085, 8, out), "satin")
    for v in (-.0150, .0150):
        nana.add(part, "#96603A", sweep(mid + out * .0118 + pitch(.42) @ A([0, v, 0]), .0016, None, 4, out), "satin")
    for i in (4, 18):  # the brass slides
        z = -out[i]
        x = unit(np.cross(Y, z))
        rot = np.column_stack([x, np.cross(z, x), z]) @ spin(.40 if i == 4 else -.40)
        at = mid[i] + out[i] * .012
        nana.add(part, LEATHER, sheet([np.c_[poly([(-.030, -.026), (.030, -.026), (.030, .026), (-.030, .026)], .010, 3) * k, np.full(16, z_)] @ rot.T + at for k, z_ in ((0, -.005), (.88, -.005), (1, -.002), (1, .008))], True, out[i], None, at - out[i] * .1), "satin")
        nana.add(part, BRASS, turn([(.0170, 0), (.0170, .005), (.0140, .0075), (.0110, .0055), (0, .0060)], 14, rot @ pitch(-pi / 2), at + out[i] * .004), "metal")


# ---------------------------------------------------------------- arms and needles

def arm(s):
    part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
    points = A([(.108, .640, .004), (.165, .628, .004), (.232, .590, .004), (.292, .520, -.030), (.290, .492, -.110), (.236, .520, -.190), (.206, .534, -.222)])
    line = tube(points * k, [.036, .072, .088, .090, .086, .080, .074])
    ground(part, WOOL_DARK, tube(points * k, A([.036, .072, .088, .090, .086, .080, .074]) + .004), 14, 10)
    knit(part, WOOL, lambda u, v: line(u, .10 + .90 * v), 12, 9, None, .0125, 40 + s)
    end, way = line(A([0, .5]), A([1.0, 1.0])).mean(0), unit(A([-.55, .22, -.62]) * k)
    x = unit(np.cross(way, Y))
    y = np.cross(x, way)
    nana.add(part, WOOL_DARK, turn([(.076, -.030), (.078, .004), (.066, .018), (.050, .012), (.044, -.02)], 16, np.column_stack([x, way, np.cross(x, way)]), end))
    a, b = np.arange(33) * 2 * pi / 33, np.arange(7) * 2 * pi / 7  # the cuff: a fat rope, twisted all the way round
    a, b = np.meshgrid(a, b, indexing="ij")
    twist = np.cos(a * 11 + b * 1.0 * s)
    fat = .0235 * (1 + .17 * twist)
    out = np.cos(a)[..., None] * x + np.sin(a)[..., None] * y
    nana.add(part, WOOL, sheet(end + way * .002 + out * (.074 + fat * np.cos(b))[..., None] + way * (-fat * 1.25 * np.sin(b))[..., None], True, None, None), "cloth",
             lambda p, n: (.93 + .22 * twist).ravel())
    # A loose fist, back of the hand up: it folds over her front, and fits round a needle.
    f = unit(A([-.42, -.10, -.90]))
    up = unit(Y - f * f[1])
    rot = np.column_stack([up, -f, np.cross(up, -f)])
    wrist = A([.178, .562, -.236])
    fist = blend(.018, moved(hand(1.34, (.84, .88, .92, .98), .70, .05, 1, 1.26), wrist, rot), limb([(.225, .530, -.200), wrist], [.040, .040]), egg((.150, .526, -.300), (.036, .032, .036)), egg((.140, .492, -.298), (.028, .024, .030)))
    whole = (lambda p: fist(p * MIRROR)) if s < 0 else fist
    lo, hi = A([.05, .44, -.43]), A([.28, .64, -.17])
    if s < 0:
        lo, hi = A([-hi[0], lo[1], lo[2]]), A([-lo[0], hi[1], hi[2]])
    nana.add(part, SKIN, skin(whole, lo, hi, .0064, 700), "skin")


def knitting():
    part = "torso__Knitting"
    for s, a, b in ((1, (.262, .478, -.330), (-.052, .586, -.318)), (-1, (-.262, .478, -.330), (.040, .578, -.334))):
        a, b = A(a), A(b)
        t = A([0, .3, .6, .88, 1])[:, None]
        nana.add(part, WOOD, sweep(a + (b - a) * t, A([.0072, .0072, .0072, .0066, .0015]), None, 7, Y), "satin")
        nana.add(part, WOOD, skin(egg(a, (.0185, .0185, .0185)), a - .03, a + .03, .0085, 90), "satin")
    # The scarf so far.
    def at(u, v):
        u, v = np.broadcast_arrays(A(u, float), A(v, float))
        w = .108 + .052 * (1 - v)
        x = .018 + .082 * (1 - v)**1.2 + (u - .5) * w
        y = .165 + .398 * v + .010 * (u - .5) * (1 - v)
        z = -.326 + .008 * np.sin(v * 7 + 1) + .006 * np.sin(u * 5 + v * 3)
        return np.stack([x, y, z], -1)
    rows = 17
    g = np.stack([at(np.linspace(0, 1, 6), np.full(6, v)) for v in np.linspace(0, 1, 12)])
    nana.add(part, "#8E7A5C", cloth(g, .012))
    stripes = [CREAM] * 3 + [SKIRT] * 2 + [WOOL] * 2 + [CREAM] * 3 + [SKIRT] * 2 + [WOOL] * 2 + [CREAM] * 3
    for i, color in enumerate(stripes):
        knit(part, "#3A7677" if color == SKIRT else color, lambda u, v, i=i: at(u, (i + v) / rows) - [0, 0, .005], 6, 1, None, .009, 60 + i, 1.3)
    for i in range(6):  # the live stitches on the needle
        x = .064 - i * .0185
        y = np.interp(x, [-.052, .262], [.586, .478])
        a = np.linspace(-.5, 1.25 * pi + .5, 7)
        c = np.c_[np.full(7, x) + .004 * np.cos(a), y + .0135 * np.sin(a) - .001, -.320 - .0135 * np.cos(a)]
        nana.add(part, CREAM, sweep(np.vstack([[x, y - .034, -.330], c]), 0.0070, None, 5, X))


cardigan()
chest()
skirt()
head()
hair()
goggles()
knitting()
for one in (-1, 1):
    leg(one)
    arm(one)
nana.write()
