"""The flying Tollivers: Zaza, Bruno, Flip, Dell and Gus. Run it with a name to make one of them, with none for all five."""
from cast1030_kit import *


def vee(depth, wide=.80):
    return lambda p: np.maximum(np.abs(p[:, 0]) * wide - (p[:, 1] - depth) * .60, p[:, 2] - .02)


def scoop(depth, wide, behind=.935):
    """A round neck: how deep in front, how wide, how deep behind."""
    u = lambda p, y: np.hypot(p[:, 0], np.minimum(p[:, 1] - y - wide, 0)) - wide
    return lambda p: np.minimum(np.maximum(u(p, depth), p[:, 2] - .004), np.maximum(u(p, behind), -p[:, 2] - .004))


def scoop_line(t, depth, wide, behind=.935):
    a = np.linspace(-pi, 0, 11)
    front = [(wide * cos(b), depth + wide + wide * sin(b), -.13) for b in a]
    back = [(-wide * cos(b), behind + wide + wide * sin(b), .12) for b in a]
    return front + [(wide, .985, -.05), (wide, 1.0, .004), (wide, .985, .05)] + back + [(-wide, .985, .05), (-wide, 1.0, .004), (-wide, .985, -.05)]


def harlequin(t, color, rows, wide, high, low, back=False):
    """Diamonds in rows, like the family's old posters."""
    face = t.back if back else t.front
    for i in range(rows):
        y = low + i * high
        for j in range(-2, 3):
            x = (j + .5 * (i % 2)) * wide
            if abs(x) > wide * 1.05:
                continue
            t.add("torso", color, face.inlay(poly([(x - wide / 2, y), (x, y - high), (x + wide / 2, y), (x, y + high)], .004, 1), .0036, .10, (0, .6), sink=.004), "satin")
            t.add("torso", GOLD, face.dot(x, y + high, .0050, .0075, sides=7), "metal")


# ---------------------------------------------------------------- Nonna Zaza

def zaza():
    """74, small and straight as a tent pole. She still goes up."""
    skin_, warm, line = "#D8956A", "#DA4F3C", "#9A5236"
    plum, plum_lit, plum_dark = "#7B2F63", "#A24A86", "#4F1D42"
    silver, white, shade = "#E3E4EA", "#FFFBF2", "#AEB2C2"
    t = Tolliver("zaza", skin_, warm, [(.440, .120, .092, .004), (.490, .168, .130, .005), (.550, .176, .142, .000), (.640, .150, .126, -.004), (.720, .144, .120, -.004),
                                      (.820, .160, .132, -.006), (.900, .160, .120, .000), (.965, .118, .090, .008), (1.020, .060, .058, .012), (1.10, .040, .040, .012)], .158, .86, .86, .93)
    t.torso(plum, scoop(.852, .086), CREAM, trim=GOLD)
    t.piping(GOLD, scoop_line(t, .852, .086))
    # Sequins thrown down from the shoulders, thinning to the waist.
    rng = np.random.default_rng(12)
    for i in range(28):
        y = .69 + .19 * rng.random()**.7
        x = (rng.random() - .5) * .25
        if np.hypot(x, min(y - .938, 0)) < .108:
            continue
        for face in (t.front, t.back) if i % 3 else (t.front,):
            t.add("torso", (GOLD, plum_lit, "#FFE2A0")[i % 3], face.dot(x, y, .0062, .0046, sides=6), "metal")
    t.add("torso", GOLD, t.front.inlay(star((0, .768), .046), .0100, .16, (0, .55), bulge=.003), "metal")
    t.belt(GOLD, .652, .0125, .0085)
    skirt(t, plum_lit, plum_dark, GOLD)
    t.limbs(plum, 2, CREAM, plum, GOLD, curl=((.22, .26, .34, .44), (.22, .26, .34, .44)))

    skull = blend(.088, egg((0, .012, .006), (.190, .186, .178)), *[egg((s * .084, -.080, -.044), (.112, .096, .112)) for s in (-1, 1)], egg((0, -.134, -.062), (.098, .062, .094)))
    nose = blend(.014, egg((0, -.056, -.200), (.028, .024, .034)), egg((0, -.028, -.180), (.016, .036, .022), pitch(.30)), *[egg((s * .021, -.062, -.188), (.014, .013, .018)) for s in (-1, 1)])
    f = t.head(skull, nose, (.199, -.048, .004), .98, creases=[((s * .046, -.066, -.185), (s * .078, -.106, -.172), .012, -.0034) for s in (-1, 1)])
    Eyes(t.who, f, .076, .000, .041, .049, iris="#3F6E5A", ink="#1C1418", lash="#2B1A22", lashes=3, lid=.86, smile=.16, pupil=.66, tilt=.12, look=(.002, .002), line=.0064)
    for s in (-1, 1):
        t.add("head", "#B56BA0", f.line(smooth_path(np.c_[A([(s * .040, .046), (s * .076, .062), (s * .114, .048)]), np.zeros(3)], 3)[:, :2], A([.001, .004, .006, .007, .006, .004, .001]), .0004, 6), "skin")
        brow(t.who, f, shade, [(s * .032, .078), (s * .066, .098), (s * .100, .096), (s * .132, .072)], .0098, lift=.005)
        for path, r in (([(.122, .008), (.137, .014), (.151, .013)], .0021), ([(.123, -.003), (.138, -.005), (.152, -.011)], .0021), ([(.052, -.050), (.074, -.056), (.096, -.050)], .0018)):
            q = smooth_path(np.c_[A(path) * [s, 1], np.zeros(3)], 2)[:, :2]
            t.add("head", line, f.line(q, .0005 + r * np.sin(np.linspace(0, pi, len(q))), .0007, 5), "skin")
        # Gold rings in her ears.
        c = A([s * .216, -.128, -.010])
        a = np.linspace(0, 2 * pi, 19)
        t.add("head", GOLD, loop(c + np.c_[np.zeros(19), .028 * np.cos(a), .028 * np.sin(a)], .0062, sides=7, normal=X), "metal")
    grin(t.who, f, (.003, -.096), .056, .014, .040, .52, "#B23A4A", "#571E2A", "#D0606C", .006)

    center, dome = A([0, .026, .020]), A([.209, .194, .198])
    roots = cut(.018, egg(center, dome * .985), egg((0, -.070, -.205), (.192, .196, .205)), block((0, -.27, 0), (.4, .13, .4), .02))
    t.add("head", shade, skin(roots, (-.25, -.20, -.21), (.25, .25, .25), .0140, 320), "satin")
    tuft = tresses(t.who, center)
    # Combed up and back from the whole hairline into the bun, tight as a rope.
    bun = A([0, .80, .60])
    n = 27
    for i in range(n):
        a = np.radians(-172 + 344 * i / (n - 1))
        e = np.interp(abs(np.degrees(a)), [0, 40, 75, 110, 172], [.50, .40, .02, -.34, -.54])
        start = A([sin(a) * cos(e), sin(e), -cos(a) * cos(e)])
        combed(t.who, start, bun + [.14 * sin(a), 0, -.10 * cos(a)], center, dome - .010, .035, (silver, white, silver, "#CDD0DA")[i % 4], tuft, .017, 8, flat=.42, steps=1, sides=7, root=.05, tip=.30)
    at = center + unit(bun) * .222
    rot = pitch(.62)
    for r, h, w, col in ((.066, -.012, .036, silver), (.054, .024, .034, white), (.032, .052, .031, silver)):
        a = np.linspace(0, 2 * pi, 33)
        twist = 1 + .05 * np.cos(a * 9)
        t.add("head", col, loop(at + np.c_[r * np.cos(a) * twist, h + .004 * np.sin(a * 9), r * np.sin(a) * twist] @ rot.T, w, sides=8, normal=rot @ Y), "satin", lambda p, m: np.resize([1, .90], len(p)))
        for j in range(9):  # the strands that show the twist
            b = np.linspace(j * 2 * pi / 9, j * 2 * pi / 9 + .75, 5)
            hh = np.linspace(-.85, .85, 5)
            q = at + np.c_[(r + w * np.cos(hh)) * np.cos(b), h + w * np.sin(hh), (r + w * np.cos(hh)) * np.sin(b)] @ rot.T
            t.add("head", white if j % 2 else silver, sweep(q, .0098 * np.sin(np.linspace(.4, pi - .4, 5)), .0052, 5, unit(q - at)), "satin")
    t.add("head", white, turn([(.030, .060), (.026, .080), (.012, .090), (0, .092)], 14, rot, at), "satin")
    a = np.linspace(0, 2 * pi, 31)
    t.add("head", plum, loop(at + np.c_[.090 * np.cos(a), np.full(31, -.030), .088 * np.sin(a)] @ rot.T, .0110, .0090, 7, rot @ Y), "satin")
    comb_face = Face.over(lambda u, v: at + (np.stack([A(u, float), A(v, float), np.full(np.shape(u), -.106)], -1) @ rot.T))
    t.add("head__StarComb", GOLD, facing(comb_face, 0, .0, at).inlay(star((0, .006), .044), .010, .16, (0, .55), bulge=.004), "metal")
    # Two short curls that got away, one on each temple.
    for s in (-1, 1):
        tuft(white, A([(.150, .086, -.118), (.190, .036, -.112), (.204, -.022, -.096), (.196, -.066, -.090), (.214, -.088, -.104)]) * [s, 1, 1], .026, .60, 3, tip=.08)
    t.set_head(.05)
    t.write()


def skirt(t, color, dark, trim):
    """Two short frills round the hips."""
    base, deep = A(hex_rgb(color)) / 255, A(hex_rgb(dark)) / 255
    for waves, top, drop, reach, phase in ((12, .640, .094, .066, .0), (14, .646, .062, .052, 1.1)):
        n = waves * 4
        a = np.arange(n) * 2 * pi / n
        w = np.sin(a * waves + phase + .5 * np.sin(a * 3))
        ring, out = ring_on(t.suit, (0, .600, 0), n=n + 1)
        ring, out = ring[:-1], out[:-1]
        order = a

        def row(k, side):
            wide = 1 + side * .004
            return np.c_[ring[:, 0] + out[:, 0] * (reach * k**.8 + .016 * w * k + side * .004), np.full(n, top) - drop * k**1.25 - .006 * w * k * 0 + side * .0026,
                         ring[:, 2] + out[:, 2] * (reach * k**.8 + .016 * w * k + side * .004)] * [wide, 1, wide]
        rows = [row(k, side) for k, side in ((0, 1), (.3, 1), (.65, 1), (.94, 1), (1.0, 0), (.94, -1), (.65, -1), (.3, -1), (0, -1))]
        dip = np.clip(.5 - .5 * w, 0, 1)
        cols = np.concatenate([base + (deep - base) * np.clip(dip * k + j, 0, 1)[:, None] for k, j in ((.2, .3), (.4, .05), (.5, 0), (.4, 0), (.2, 0), (.2, .5), (.2, .6), (.2, .7), (.2, .8))])
        pos, nor, idx = sheet(rows, True)
        mid = np.concatenate([row(k, 0) for k in (0, .3, .65, .94, .9, .94, .65, .3, 0)])
        if ((pos - mid) * nor).sum() < 0:
            nor = -nor
        t.add("torso", color, (pos, nor, idx), "satin", lambda p, q, c=cols: c)
        rim = row(1.0, 0)
        t.add("torso", trim, loop(np.vstack([rim, rim[:1]]), .0040, sides=5), "metal")


# ---------------------------------------------------------------- Bruno

def bruno():
    """38, the catcher. Big and careful, and always where he should be. His hat is not."""
    skin_, warm = "#B06C45", "#C23F2D"
    red, red_dark, navy = "#C8402F", "#8A2420", "#2C4468"
    hair, lit = "#33231F", "#46302A"
    t = Tolliver("bruno", skin_, warm, [(.430, .160, .124, .004), (.485, .226, .176, .004), (.550, .238, .194, -.004), (.640, .228, .200, -.014), (.720, .232, .198, -.014),
                                       (.820, .256, .190, -.010), (.900, .250, .168, .000), (.965, .190, .126, .008), (1.030, .092, .084, .010), (1.10, .064, .062, .010)], .246, 1.34, 1.26, 1.10, {"head__RoundHat": (0, .185, .030)})
    t.torso(CREAM, scoop(.832, .098), red, .172, (.610, 0), tris=600)
    # The stripes of an old strongman's singlet.
    for y in (.690, .738, .786, .834):
        clear = y > .80
        for face in ("front", "back"):
            wide = .246 if y < .80 else .236
            u = np.linspace(-1, 1, 15)
            a = u * pi / 2
            d = np.c_[np.sin(a), np.zeros(15), -np.cos(a) * (1 if face == "front" else -1)]
            p = d * .45 + [0, y, 0]
            for _ in range(60):
                p = p - d * (t.suit(p) * .8)[:, None]
            t.add("torso", red, sweep(p + d * .0006, .0125, .0036, 7, d), "satin")
    t.piping(red, scoop_line(t, .832, .098), .0078)
    for m in (-1, 1):  # and a cord round each armhole
        t.piping(red, smooth_path(A([(m * x, y, z) for x, y, z in ((.250, .848, 0), (.228, .862, -.10), (.203, .880, -.14), (.187, .920, -.13), (.174, .958, -.10), (.170, .985, -.03),
                                                                    (.170, .985, .03), (.174, .958, .10), (.187, .920, .13), (.203, .880, .14), (.228, .862, .10))]), 1), .0085)
    t.belt("#6B3A2A", .628, .040, .0125, GOLD)
    buckle_ = look(t.suit, (0, .628, 0))
    t.add("torso", GOLD, buckle_.inlay(oval((0, 0), .058, .044, 26), .0215, .12, (0, .6), bulge=.003), "metal")
    t.add("torso", red, buckle_.inlay(star((0, -.001), .031), .0265, .14, (0, .55), bulge=.002), "satin")
    t.limbs(red, 0, red, "#5B3428", GOLD, "#2F1E1B", curl=((.36, .40, .46, .52), (.36, .40, .46, .52)), boot_top=.215)

    skull = blend(.090, egg((0, .008, .008), (.196, .186, .182)), *[egg((s * .092, -.082, -.044), (.124, .108, .118)) for s in (-1, 1)], egg((0, -.144, -.060), (.122, .076, .104)))
    nose = blend(.014, egg((0, -.052, -.206), (.041, .034, .036)), egg((0, -.018, -.184), (.022, .040, .022)), *[egg((s * .031, -.058, -.192), (.019, .018, .020)) for s in (-1, 1)])
    f = t.head(skull, nose, (.212, -.046, .004), 1.08, (.134, -.066, -.146), .55, inner="#7C3C2B")
    Eyes(t.who, f, .080, .006, .040, .047, iris="#5A3218", ink="#1A1010", lash=hair, lashes=1, lid=.92, smile=.10, pupil=.72, tilt=-.10, look=(.001, .001), big=1.05)
    for s in (-1, 1):  # Brows that rise in the middle: he worries about everybody.
        brow(t.who, f, hair, [(s * .030, .092), (s * .062, .096), (s * .098, .084), (s * .132, .060)], .0165, lift=.006)
    # Short beard, combed forward, then a mustache with a curl at either end.
    tuft = tresses(t.who, (0, -.05, .03))
    jaw = Quick(grow(skull, .006), (-.28, -.28, -.27), (.28, .27, .27))
    region = lambda p: p[:, 1] - np.interp(np.abs(p[:, 0]), [0, .045, .10, .17, .21], [-.142, -.122, -.128, -.066, .02])
    beard = keep(.012, grow(skull, .013), region, lambda p: p[:, 2] - .03)
    t.add("head", hair, skin(beard, (-.27, -.27, -.23), (.27, .06, .06), .0105, 520), "satin", lambda p, n: .90 + .16 * np.sin(p[:, 0] * 210 + p[:, 1] * 60))
    for row, (n, e0, e1, size) in enumerate(((13, -.98, -1.30, .044), (15, -.74, -1.12, .042), (16, -.50, -.90, .038))):
        for i in range(n):
            a = np.radians(-96 + 192 * (i + .5 * (row % 2)) / (n - 1 + .5 * (row % 2)))
            up = .34 * abs(sin(a))**2.2
            if row == 2 and abs(sin(a)) < .42:
                continue  # room for his mouth
            q = [A([sin(a) * cos(e), sin(e), -cos(a) * cos(e)]) for e in np.linspace(e0 + up, e1 + up * .7 - .05 * (i % 2), 4)]
            p, m = lay(jaw, [A([0, -.02, 0]) + v * .24 for v in q], .012, 2)
            t.add("head", lit if (i + row) % 3 == 1 else hair, lock(p, size, .46, 1, 7, m, root=.40, tip=.05, groove=.10), "satin")
    for s in (-1, 1):
        for path, size, col in (([(.004, -.086, -.232), (.040, -.098, -.234), (.084, -.112, -.216), (.126, -.100, -.190), (.146, -.070, -.182), (.134, -.052, -.188)], .034, hair),
                                ([(.006, -.080, -.238), (.042, -.090, -.241), (.080, -.102, -.226), (.112, -.098, -.206)], .020, hair)):
            tuft(col, A(path) * [s, 1, 1], size, .70, 3, root=.55, tip=.10, belly=.32)
    f2 = look(Quick(grow(skull, .013), (-.28, -.28, -.27), (.28, .27, .27)), (0, 0, 0))
    q = smooth_path(A([(-.034, -.128, 0), (0, -.139, 0), (.034, -.128, 0)]), 4)[:, :2]
    t.add("head", "#A8503C", f2.line(q, .0066 * np.sin(np.linspace(.35, pi - .35, len(q))), .002, 7), "skin")
    # Close curls.
    center, dome = A([0, .030, .022]), A([.208, .186, .196])
    cap = cut(.018, egg(center, dome), egg((0, -.050, -.205), (.200, .204, .205)), block((0, -.26, 0), (.4, .16, .4), .02))
    t.add("head", hair, skin(cap, (-.25, -.16, -.21), (.25, .25, .25), .0130, 300), "satin")
    rng = np.random.default_rng(5)
    n = 62
    for i in range(n):
        y = 1 - 2 * (i + .5) / n
        a = i * 2.39996
        d = A([(1 - y * y)**.5 * cos(a), y, (1 - y * y)**.5 * sin(a)])
        p = center + dome * d
        if cap(p[None])[0] > .008 or y > .80 or p[1] < -.10:
            continue
        t.add("head", lit if i % 4 == 0 else hair, snail(p, d, .046 + .006 * rng.random(), 1 if i % 2 else -1, rng.random() * 6, 1.2, 9, 5), "satin")
    # A small round hat, which the net sees more of than he would like.
    part, at, rot = "head__RoundHat", A([0, .182, .026]), pitch(.10) @ roll(.10)
    t.add(part, red, turn([(.0, .004), (.120, .000), (.132, .010), (.138, .050), (.132, .086), (.112, .112), (.070, .126), (0, .130)], 30, rot, at), "cloth")
    t.add(part, red_dark, turn([(.118, -.010), (.166, -.006), (.180, .006), (.178, .016), (.160, .014), (.130, .016)], 30, rot, at), "cloth")
    t.add(part, CREAM, turn([(.134, .012), (.1425, .014), (.1455, .030), (.1425, .044), (.134, .046)], 30, rot, at), "satin")
    side = at + rot @ A([.140, .030, -.050])
    tuft(GOLD, [side, side + [.020, .044, .010], side + [.030, .092, .034], side + [.018, .128, .066]], .034, .45, 3, part=part, tip=.12)
    tuft(CREAM, [side + [0, 0, .010], side + [.026, .030, .024], side + [.046, .062, .050]], .024, .45, 3, part=part, tip=.12)
    t.set_head(.0)
    t.write()


# ---------------------------------------------------------------- Flip and Dell

FRECKLES = [(.092, -.050), (.114, -.043), (.134, -.052), (.104, -.066), (.124, -.069), (.078, -.064)]
COPPER, COPPER_LIT, COPPER_DARK = "#B9522A", "#E07F42", "#8C3A20"
TWIN_LEVELS = [(.440, .122, .092, .004), (.490, .170, .128, .005), (.550, .176, .138, .001), (.640, .142, .120, -.004), (.720, .142, .118, -.004),
               (.820, .164, .130, -.006), (.900, .166, .120, .000), (.965, .122, .092, .008), (1.020, .060, .058, .012), (1.10, .040, .040, .012)]


def twin(name, suit, other, wide):
    skin_, warm = "#EFAE82", "#E4573C"
    t = Tolliver(name, skin_, warm, TWIN_LEVELS, wide, .90, .90, 1.0)
    t.torso(suit, vee(.850, .74), CREAM, trim=GOLD)
    harlequin(t, other, 3, .082, .056, .706)
    harlequin(t, other, 3, .082, .056, .706, True)
    t.piping(GOLD, [(0, .850, -.13), (.040, .899, -.12), (.080, .949, -.10), (.105, .985, -.05), (.090, 1.003, .02), (.045, 1.003, .075), (0, 1.003, .085),
                    (-.045, 1.003, .075), (-.090, 1.003, .02), (-.105, .985, -.05), (-.080, .949, -.10), (-.040, .899, -.12)])
    t.belt(GOLD, .632, .0170, .0090)
    t.add("torso", other, look(t.suit, (0, .632, 0)).inlay(star((0, -.002), .040), .0190, .14, (0, .55), bulge=.003), "satin")
    skull = blend(.088, egg((0, .010, .006), (.190, .184, .178)), *[egg((s * .086, -.080, -.044), (.114, .098, .112)) for s in (-1, 1)], egg((0, -.132, -.062), (.092, .062, .094)))
    nose = blend(.012, egg((0, -.054, -.200), (.027, .023, .029)), egg((0, -.028, -.180), (.014, .030, .018), pitch(-.10)))
    f = t.head(skull, nose, (.200, -.048, .004), 1.02, much=.66, inner="#C06444")
    for s in (-1, 1):
        for i, (u, v) in enumerate(FRECKLES):
            t.add("head", "#B55A34", f.dot(s * u, v + .002 * s * (i % 2), .0044 - .0005 * (i % 3), .0011, sides=7), "skin")
    return t, f


def mop(t):
    center, dome = A([0, .028, .020]), A([.210, .194, .200])
    roots = cut(.018, egg(center, dome * .985), egg((0, -.076, -.205), (.194, .196, .205)), block((0, -.27, 0), (.4, .14, .4), .02))
    t.add("head", COPPER_DARK, skin(roots, (-.25, -.19, -.21), (.25, .25, .25), .0140, 320), "satin")
    return center, dome


def headband(t, center, dome, color, off=.016, part="head"):
    a = np.linspace(0, 2 * pi, 49)
    rot = pitch(-.30)
    if (rot @ -Z)[1] < 0:
        rot = rot.T
    g = lambda p: egg(center, dome + off)(p)
    out = np.c_[np.cos(a), np.zeros(49), np.sin(a)] @ rot.T
    p = center + rot @ Y * .040 + out * .32
    for _ in range(50):
        p = p - out * (g(p) * .8)[:, None]
    t.add(part, color, loop(p, .0200, .0085, 8, unit(out)), "satin")


def flip():
    """19, the older twin by eleven minutes. Leaves early for everything."""
    t, f = twin("flip", "#1F8A8C", CREAM, .168)
    t.limbs("#1F8A8C", 1, CREAM, "#1F8A8C", GOLD, curl=((.18, .22, .30, .40), (.18, .22, .30, .40)), thumb=.15)
    Eyes(t.who, f, .077, .002, .044, .053, iris="#3C8A5B", ink="#17130F", lash="#4A2418", lashes=1, lid=1.0, pupil=.66, big=1.02, look=(.003, .003), tilt=.02)
    brow(t.who, f, COPPER, [(-.030, .086), (-.064, .104), (-.100, .104), (-.132, .084)], .0125, lift=.005)
    brow(t.who, f, COPPER, [(.030, .080), (.064, .092), (.100, .090), (.132, .070)], .0125, lift=.005)
    grin(t.who, f, (.006, -.088), .066, .014, .056, .44, "#B9503A", "#5A1E22", "#D5686A", .012)
    t.add("head", "#5A1E22", f.line([(.006, -.103), (.0055, -.114), (.006, -.121)], .0028, .0085, 5), "satin")  # the gap in his teeth
    center, dome = mop(t)
    lay_ = feathers(t.who, center, dome)
    headband(t, center, dome, "#E2543F", part="head__Headband")
    rng = np.random.default_rng(3)
    for i, a in enumerate(range(68, 300, 21)):  # round the back, over the band's lower edge
        w = 9 * sin(i * 2.1)
        lay_((COPPER, COPPER_LIT, COPPER)[i % 3], [(a, 16, .010), (a + w * .3, -4, .020), (a + w * .7, -22, .020), (a + w, -38 - 5 * sin(i * 1.7), .030)], .054)
    for i, a in enumerate(range(6, 366, 30)):  # the sides of the crown, over the band
        w = 12 * sin(i * 1.9 + .5)
        lay_((COPPER_LIT, COPPER, COPPER, COPPER_LIT, COPPER)[i % 5], [(a + 14, 66, .006), (a + 8, 50, .026), (a + w * .5, 35, .034), (a + w, 21 + 4 * sin(i * 2.3), .030)], .062, .56, 2)
    for i in range(17):  # and the top of it, standing up every way, more in front than behind
        a = i * 137.5
        e = 80 - 34 * (i / 16)**.6
        ahead = .5 + .5 * cos(np.radians(a))
        up = .050 + .044 * ahead + .014 * rng.random()
        lay_("#CB6433" if i % 3 == 0 else COPPER, [(a, e, -.010), (a + 6, e + 2, up * .45), (a + 14, e + 3, up * .85), (a + 26 * sin(i), e - 5, up * 1.12)], .062, .72, 3, root=.62)
    t.set_head(.03, -.06)
    t.write()


def dell():
    """19, the younger twin. Counts under her breath, and is late by exactly one beat."""
    t, f = twin("dell", "#E2543F", "#FFD98C", .160)
    t.limbs("#E2543F", 1, CREAM, "#E2543F", GOLD, curl=((.30, .34, .40, .46), (.30, .34, .40, .46)))
    Eyes(t.who, f, .077, .000, .044, .053, iris="#3C8A5B", ink="#17130F", lash="#4A2418", lashes=3, lid=.96, pupil=.68, big=1.02, look=(-.002, .004), tilt=.10, line=.0058)
    for s in (-1, 1):
        brow(t.who, f, COPPER, [(s * .034, .086), (s * .066, .094), (s * .098, .088), (s * .126, .070)], .0100, lift=.005)
    p = smooth_path(A([(-.038, -.088, 0), (-.018, -.099, 0), (.004, -.102, 0), (.026, -.097, 0), (.042, -.084, 0)]), 4)[:, :2]
    s_ = np.linspace(0, 1, len(p))
    t.add("head", "#B8463A", f.line(p, .0050 * (.35 + .75 * np.sin(pi * s_)**.7), .0014, 7), "satin")
    t.add("head", "#D98464", f.line([(-.016, -.119), (.003, -.122), (.022, -.118)], A([.0008, .0026, .0008]), .0003, 5), "skin")
    center, dome = mop(t)
    tuft = tresses(t.who, center)
    headband(t, center, dome, "#1F8A8C", .026)
    tail = A([0, .72, .70])
    n = 27
    for i in range(n):
        a = np.radians(-172 + 344 * i / (n - 1))
        e = np.interp(abs(np.degrees(a)), [0, 40, 75, 110, 172], [.74, .58, .12, -.34, -.56])
        combed(t.who, A([sin(a) * cos(e), sin(e), -cos(a) * cos(e)]), tail + [.16 * sin(a), 0, -.12 * cos(a)], center, dome - .004, .040, (COPPER, COPPER_LIT, COPPER, "#CB6433")[i % 4], tuft, .006, 7, flat=.42, steps=1, root=.60, tip=.36)
    root = center + unit(tail) * .224
    rot = pitch(.80)
    t.add("head__HairRing", GOLD, turn([(.030, -.018), (.044, -.018), (.049, 0), (.044, .018), (.030, .018)], 18, rot, root), "metal")
    # A long tail that goes up, over and down.
    q = smooth_path(A([root, root + rot @ A([0, .040, 0]), root + rot @ A([0, .086, .008]), root + A([0, .112, .112]), root + A([.004, .040, .185]), root + A([.010, -.080, .215])]), 5)
    w = np.interp(np.linspace(0, 1, len(q)), [0, .12, .35, .65, 1], [.032, .046, .066, .062, .030])
    t.add("head", COPPER, sweep(q, w, w * .92, 12, X), "satin")
    for i in range(10):
        a = i * 2.39996
        fan = A([cos(a), sin(a) * .4, sin(a)]) * (.018 + .044 * (i / 9))
        path = [root + A([0, .100, .062]) + fan * .25, root + A([0, .112, .110]) + fan * .7, root + A([.004, .040, .205]) + fan, root + A([.010, -.090, .235]) + fan * 1.15,
                root + A([.018, -.215 - .03 * sin(i * 2), .215]) + fan * .9, root + A([.030, -.300 - .035 * sin(i * 2.2), .190]) + fan * .35]
        tuft(COPPER if i % 3 else "#CB6433", path, .056, .66, 3, tip=.05, root=.66, belly=.50)
    lay_ = feathers(t.who, center, dome)
    # A fringe swept to one side, under the band.
    for i, (a0, a1, low) in enumerate(((-34, -56, 6), (-20, -36, 12), (-4, -14, 17), (12, 10, 18), (26, 34, 13), (38, 58, 5))):
        lay_((COPPER_LIT, COPPER)[i % 2], [(a0, 46, .006), ((a0 * 2 + a1) / 3, 36, .020), ((a0 + a1 * 2) / 3, 25, .022), (a1, low, .012)], .042, .50, 3)
    for s in (-1, 1):
        tuft(COPPER_LIT, A([(.158, .070, -.116), (.196, .020, -.104), (.207, -.042, -.086), (.192, -.098, -.086)]) * [s, 1, 1], .028, .55, 3, tip=.06)
    t.set_head(-.02, .05)
    t.write()


# ---------------------------------------------------------------- Gus

def gus():
    """45, the drummer. He has kept the family's time for twenty years, all of it on Earth."""
    skin_, warm = "#D08C62", "#D34A35"
    red, dark, trousers_ = "#A8323A", "#6D1C28", "#36405C"
    hair, lit = "#4A3A36", "#5B4A45"
    levels = [(.430, .150, .130, .002), (.485, .214, .186, -.004), (.550, .240, .216, -.018), (.640, .252, .232, -.032), (.720, .238, .214, -.026),
              (.820, .216, .176, -.012), (.900, .196, .142, .000), (.965, .128, .098, .008), (1.030, .080, .078, .010), (1.10, .072, .070, .010)]
    sticks = {"fore_r__Drumsticks": (.0, .0, .0)}
    t = Tolliver("gus", skin_, warm, levels, .206, 1.14, 1.10, .99, sticks)
    t.who.joints["fore_r__Drumsticks"] = t.wrist + A([.0, -.075, -.010])
    t.torso(red, lambda p: 1.0 - p[:, 1] * 0, trousers_, None, (.60, 0), tris=760)
    # The tails of a band coat.
    flare = lambda p: t.body(p) - .017 - .030 * np.clip((.64 - p[:, 1]) / .13, 0, 1)
    hem = keep(.005, flare, lambda p: .512 + .035 * np.clip(1 - np.abs(p[:, 0]) / .12, 0, 1) * (p[:, 2] < 0) - p[:, 1], lambda p: p[:, 1] - .640)
    slit = lambda p: np.maximum(np.abs(p[:, 0]) - .012 - (.62 - p[:, 1]) * .42, p[:, 2])
    hem = cut(.005, cut(.004, hem, slit), lambda p: np.maximum(t.body(p) - .006, p[:, 1] - .600))
    t.add("torso", red, skin(hem, (-.34, .48, -.33), (.34, .67, .31), .0115, 900), "satin")
    a = np.radians(np.linspace(-76, 256, 61))  # gold round the hem, from one side of the slit to the other
    d = np.c_[np.cos(a), np.zeros(61), np.sin(a)]
    p = d * .45 + [0, .519, 0]
    for _ in range(60):
        p = p - d * (flare(p) * .7)[:, None]
    t.add("torso", GOLD, sweep(p, .0058, .0050, 7, d), "satin")
    t.belt(CREAM, .636, .0200, .0190, GOLD)
    low = look(t.body.grown(.022), (0, 0, 0))
    t.add("torso", GOLD, low.inlay(poly([(-.030, .614), (.030, .614), (.030, .658), (-.030, .658)], .008, 3), .012, .14, (0, .6), bulge=.002), "metal")
    # Gold braid across the chest, and two rows of buttons.
    for i, y in enumerate((.700, .756, .812, .868)):
        w = .070 + .012 * i
        for dy in (-.009, .009):
            t.add("torso", GOLD, t.front.line(smooth_path(A([(-w, y + dy * .4 + .012, 0), (-w * .5, y + dy, 0), (0, y + dy - .003, 0), (w * .5, y + dy, 0), (w, y + dy * .4 + .012, 0)]), 3)[:, :2], .0052, .0022, 6), "satin")
        for s in (-1, 0, 1):
            t.add("torso", "#FFD774", t.front.dot(s * w, y + (.012 if s else 0), .0118, .0150, sides=11), "metal")
    collar_, out = ring_on(t.suit, (0, .996, .006), n=41)
    t.add("torso", dark, loop(collar_ + [0, .012, 0], .026, .0110, 8, unit(out)), "satin")
    t.add("torso", GOLD, loop(collar_ + out * .004 + [0, .038, 0], .0050, sides=6), "metal")
    t.limbs(red, 2, trousers_, "#2E2A33", GOLD, "#1D1A20", curl=((.40, .46, .50, .56), (1.0, 1.0, 1.0, 1.0)), thumb=.8, boot_top=.150)
    for s, side in SIDES:
        k = A([s, 1, 1])
        # Epaulettes with a fringe.
        c = (t.shoulder + [.006, .076, 0]) * k
        rot = roll(-s * .34)
        t.add(f"arm_{side}", GOLD, turn([(0, -.004), (.062, -.006), (.070, .002), (.064, .012), (.030, .018), (0, .019)], 22, rot, c), "satin")
        for i in range(15):
            a = (i - 7) * .23
            q = c + rot @ A([s * .066 * cos(a), -.002, .066 * sin(a)])
            t.add(f"arm_{side}", "#FFD774" if i % 2 else GOLD, sweep(A([q, q + A([s * .010 * cos(a), -.020, .010 * sin(a)]), q + A([s * .012 * cos(a), -.044, .012 * sin(a)])]), A([.0072, .0080, .0062]), sides=6), "satin")
    # Two sticks in one fist.
    part, at = "fore_r__Drumsticks", t.wrist + A([.0, -.066, -.006])
    for tilt, x in ((.10, -.012), (-.12, .012)):
        rot = pitch(-pi / 2 + .20) @ roll(tilt)
        t.add(part, "#E3B06A", turn([(0, -.130), (.0100, -.128), (.0115, -.110), (.0112, .080), (.0072, .160), (.0062, .176)], 10, rot, at + [x, 0, 0]), "satin")
        t.add(part, "#FFF0D2", turn([(.0050, .172), (.0125, .184), (.0135, .196), (.0090, .210), (0, .214)], 10, rot, at + [x, 0, 0]), "gloss")

    skull = blend(.090, egg((0, .006, .008), (.194, .186, .182)), *[egg((s * .096, -.088, -.046), (.128, .110, .120)) for s in (-1, 1)], egg((0, -.146, -.056), (.128, .076, .106)))
    nose = blend(.014, egg((0, -.050, -.210), (.040, .036, .038)), egg((0, -.018, -.184), (.020, .034, .020)))
    f = t.head(skull, nose, (.214, -.046, .004), 1.12, (.136, -.070, -.146), .72, inner="#97503A")
    Eyes(t.who, f, .080, .004, .040, .045, iris="#4F7FA8", ink="#15161C", lash="#2B2020", lashes=0, lid=.84, smile=.20, pupil=.68, tilt=-.04, look=(.004, .002))
    for s in (-1, 1):
        brow(t.who, f, hair, [(s * .034, .070 + .008 * s), (s * .066, .084 + .010 * s), (s * .102, .080 + .008 * s), (s * .136, .056)], .0180, lift=.006)
    tuft = tresses(t.who, (0, -.03, .03))
    for s in (-1, 1):  # A mustache like two brooms, and side whiskers.
        for i, (x, y, size, col) in enumerate(((.030, -.112, .036, hair), (.058, -.122, .038, hair), (.088, -.124, .036, hair), (.112, -.114, .028, hair))):
            tuft(col, A([(.006 + x * .22, -.080, -.234), (x * .62, y + .024, -.240 + x * .12), (x, y, -.226 + x * .30), (x * 1.24, y - .008, -.208 + x * .46)]) * [s, 1, 1], size, .60, 3, root=.55, tip=.16)
        for i in range(5):
            y = .036 - i * .030
            tuft(lit if i % 2 else hair, A([(.204, y + .040, -.052), (.214, y + .006, -.062), (.212, y - .030, -.078), (.196 - .004 * i, y - .058, -.100)]) * [s, 1, 1], .034, .55, 2, root=.5, tip=.12)
    f3 = look(Quick(skull, (-.28, -.28, -.27), (.28, .27, .27)), (0, 0, 0))
    q = smooth_path(A([(-.030, -.146, 0), (0, -.156, 0), (.030, -.146, 0)]), 4)[:, :2]
    t.add("head", "#A64A3A", f3.line(q, .0070 * np.sin(np.linspace(.35, pi - .35, len(q))), .002, 7), "skin")
    center, dome = A([0, .026, .022]), A([.207, .186, .198])
    lay_ = feathers(t.who, center, dome)
    t.add("head", hair, skin(cut(.018, egg(center, dome * .98), egg((0, -.06, -.205), (.196, .205, .205)), block((0, -.27, 0), (.4, .15, .4), .02)), (-.25, -.18, -.21), (.25, .25, .25), .0140, 280), "satin")
    for i, a in enumerate(range(72, 294, 20)):
        lay_((hair, lit, hair)[i % 3], [(a, 24, .004), (a + 2, 4, .014), (a + 4, -14, .016), (a + 5 * sin(i), -32, .020)], .050)
    # The band's cap: a drum of red felt with a peak, a gold cord and a plume.
    at, rot = A([0, .118, .012]), pitch(-.10) if (pitch(-.10) @ -Z)[1] > 0 else pitch(.10)
    t.add("head", red, turn([(.200, .000), (.212, .004), (.212, .020), (.196, .084), (.190, .110), (.172, .120), (0, .122)], 34, rot, at), "cloth")
    for y, r, col, h in ((.016, .214, GOLD, .010), (.104, .1935, GOLD, .0075)):
        a = np.linspace(0, 2 * pi, 41)
        t.add("head", col, loop(at + np.c_[r * np.cos(a), np.full(41, y), r * np.sin(a)] @ rot.T, h, .0070, 7, unit(np.c_[np.cos(a), np.zeros(41), np.sin(a)] @ rot.T)), "satin")
    a = np.linspace(-pi / 2 - .88, -pi / 2 + .88, 15)
    peak = A([at + np.c_[(.206 + k * .070 * np.cos((a + pi / 2) * .98)) * np.cos(a), .004 - .038 * k**1.4 + 0 * a, (.206 + k * .070 * np.cos((a + pi / 2) * .98)) * np.sin(a)] @ rot.T for k in np.linspace(0, 1, 5)])
    t.add("head", "#241E26", cloth(peak, .011), "gloss")
    badge = Face.over(lambda u, v: at + np.stack([A(u, float), .058 + A(v, float), -np.sqrt((.2045 - .16 * A(v, float))**2 - A(u, float)**2)], -1) @ rot.T)
    t.add("head", GOLD, facing(badge, 0, 0, at).inlay(star((0, .004), .036), .009, .16, (0, .55), bulge=.003), "metal")
    foot = at + rot @ A([0, .112, -.150])
    for i, (x, z) in enumerate(((-.016, 0), (.016, 0), (0, -.010), (0, .014))):
        tuft((CREAM, "#FFFFFF", CREAM, "#FFFFFF")[i], [foot + [x * .3, -.01, z], foot + [x, .040, z - .006], foot + [x * 1.6, .084, z + .004], foot + [x * 1.2, .118, z + .028]], .040, .85, 3, root=.5, tip=.14)
    t.set_head(.02)
    t.write()


if __name__ == "__main__":
    people = {"zaza": zaza, "bruno": bruno, "flip": flip, "dell": dell, "gus": gus}
    for name in sys.argv[1:] or people:
        people[name]()
