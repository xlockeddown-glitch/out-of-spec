"""Merritt Upshaw: fifty-eight, the elevator's attendant. Tall and narrow in a plum uniform with brass buttons, a gray bob,
a pillbox cap pinned a little crooked, and white gloves folded at her waist. One brow knows something."""
from cast474_kit import *

SKIN, WARM, FOLD = "#EDBB9B", "#DC6F62", "#BC7F64"
GRAY, GRAY_LIT, GRAY_DARK, BROW = "#B4B1BB", "#CDCAD2", "#77737F", "#77717E"
PLUM, PLUM_DARK, PLUM_LIT, HOSE = "#6C3259", "#431C38", "#83436E", "#463242"
CREAM, CREAM_DARK, GLOVE, GLOVE_DARK, BRASS = "#F2DFB8", "#CDB283", "#E8E1D5", "#A79C92", "#D9A441"
HY = 1.510

CAP_AT, CAP_ROT = A([.046, HY + .168, -.026]), roll(-.21) @ pitch(-.07)
merritt = Person("merritt", {"torso": (0, .640, 0), "head": (0, HY - .215, 0), "arm_l": (-.150, 1.150, 0), "arm_r": (.150, 1.150, 0),
                             "leg_l": (-.070, 0, 0), "leg_r": (.070, 0, 0), "head__PillboxCap": tuple(CAP_AT)})

BODY = Quick(blend(.04, trunk([(.62, .176, .156, .010), (.70, .167, .147, .010), (.78, .154, .132, .010), (.86, .130, .108, .006), (.915, .119, .098, .002), (.99, .130, .112, -.006), (1.07, .146, .120, -.006),
                               (1.150, .140, .098, .006), (1.205, .092, .078, .010), (1.29, .053, .053, .010)], 2.1), limb([(-.118, 1.152, .006), (.118, 1.152, .006)], [.055, .055])), (-.26, .60, -.24), (.26, 1.36, .24), .010)
ELBOW, WRIST = A([.250, .938, .004]), A([.092, .872, -.190])
OVER = Quick(blend(.04, BODY, *[limb([(s * .128, 1.150, .004), (s * .205, 1.060, .002)], [.062, .058]) for s in (-1, 1)]), (-.32, .90, -.24), (.32, 1.36, .24), .010)
SKULL = blend(.09, egg((0, HY, .012), (.170, .174, .164)), egg((-.064, HY - .107, -.052), (.092, .082, .102)),
              egg((.064, HY - .107, -.052), (.092, .082, .102)), egg((0, HY - .168, -.074), (.056, .046, .068)))
add = tresses(merritt, (0, HY, .02))
HEM = .690
EDGE = -.046  # The front edge of the tunic, off the middle.


def head():
    nose = blend(.010, egg((0, HY - .080, -.192), (.024, .019, .028)), egg((0, HY - .046, -.172), (.012, .036, .016), pitch(.25)))
    whole = blend(.022, blend(.010, SKULL, nose), limb([(0, HY - .32, .012), (0, HY - .14, .010)], [.048, .050]))
    whole = creased(whole, [((s * .040, HY - .086, -.18), (s * .066, HY - .130, -.17), .009, -.0024) for s in (-1, 1)])
    merritt.add("head", SKIN, skin(whole, (-.22, HY - .38, -.26), (.22, HY + .20, .22), .0086, 1350), "skin",
                blushed(SKIN, WARM, [((s * .104, HY - .100, -.13), [.050, .034, .1], .62, 3) for s in (-1, 1)] + [((0, HY - .080, -.216), [.024, .020, .026], .46, 4)]))
    face = Face.on(SKULL, (0, HY - .030, 0))
    Eyes(merritt, face, .070, .006, .036, .044, iris="#4A3038", ink="#1B1218", lash="#2A1E28", lashes=3, look=(.003, .001), lid=.93, big=1.05, pupil=.74, line=.0062, tilt=.06)
    for s in (-1, 1):
        merritt.add("head", "#CB8C86", face.line([(s * .034, .052), (s * .066, .063), (s * .103, .050)], A([.0010, .0040, .0012]), .0006, 5), "skin")
        for a, b, c in (((.112, .004), (.124, .008), (.136, .008)), ((.112, -.006), (.122, -.008), (.133, -.014))):
            merritt.add("head", FOLD, face.line(A([a, b, c]) * [s, 1], A([.0006, .0018, .0006]), .0004, 4), "skin")
        merritt.add("head", FOLD, face.line([(s * .042, -.046), (s * .064, -.052), (s * .090, -.047)], A([.0005, .0018, .0005]), .0004, 4), "skin")
    # The one brow that knows.
    brow(merritt, face, BROW, [(-.030, .074), (-.058, .088), (-.090, .086), (-.120, .064)], .0098, lift=.005)
    brow(merritt, face, BROW, [(.030, .084), (.056, .113), (.090, .117), (.122, .090)], .0098, lift=.005)
    # A small closed smile, further up on that same side.
    t = np.linspace(-1, 1, 13)
    v = -.100 + .010 * t * t + .007 * (t > 0) * t * t
    mid = np.c_[.040 * t, v]
    top = np.c_[.036 * t, v + .0068 * (1 - t**2)**.8 * (1 - .32 * np.exp(-(t / .22)**2))]
    low = np.c_[.036 * t, v - .0095 * (1 - t**2)**.8]
    for a, color in ((top, "#BE5B58"), (low, "#CC6C64")):
        o = np.vstack([mid, a[::-1][1:-1]])
        merritt.add("head", color, face.inlay(o, .0040, .30, middle=tuple(o.mean(0)), bulge=.0014), "satin")
    merritt.add("head", "#74302F", face.line(mid, A([.0010] + [.0024] * 11 + [.0012]), .0038, 5), "satin")
    merritt.add("head", "#A9604C", face.line([(.043, -.074), (.050, -.080), (.050, -.091)], A([.0006, .0026, .0006]), .0006, 5), "skin")
    merritt.add("head", "#B97058", face.line([(-.045, -.083), (-.050, -.089), (-.049, -.097)], A([.0006, .0020, .0006]), .0006, 5), "skin")


def bob():
    cap = cut(.03, blend(.05, egg((0, HY + .024, .030), (.194, .180, .188)), egg((0, HY - .070, .058), (.196, .125, .140))), egg((0, HY - .055, -.222), (.158, .200, .230)))
    merritt.add("head", GRAY_DARK, skin(cap, (-.24, HY - .22, -.19), (.24, HY + .23, .25), .0125, 300), "satin")
    mid, dome = A([0, HY + .024, .026]), A([.196, .184, .190])
    part = A([-.052, HY + .196, -.070])  # Her parting, on her left as you see it.

    def sweep_(az, size, color, low, tuck, flare=0.0, lean=0.0, steps=2, sides=8):
        """From the parting over the crown, down past the ear and in under the jaw."""
        pts = [part + A([.018 * sin(az), 0, .055 * (1 - cos(az))])]
        for e, k in ((1.02, 1.03), (.62, 1.06), (.20, 1.09)):
            pts.append(mid + A([sin(az) * cos(e), sin(e), -cos(az) * cos(e)]) * dome * k)
        d = A([sin(az + lean), 0, -cos(az + lean)])
        for y, r in ((HY - .040, 1.13 + flare), (low + .062, 1.17 + flare), (low + .018, 1.10 + flare), (low, 1.10 - tuck), (low + .012, .96 - tuck)):
            pts.append(A([mid[0], y, mid[2]]) + d * dome * [r, 0, r])
        add(color, pts, size, .50, steps, sides, root=.42, tip=.10, belly=.55, groove=.20)
    tones = (GRAY, GRAY_LIT, GRAY)
    for s in (-1, 1):
        for i, az in enumerate(np.linspace(1.08, pi - .02, 8)):
            sweep_(s * az, .094, GRAY if i == 0 else tones[(i + (s > 0)) % 3], HY - .176 + .010 * (i % 2) + .010 * (i > 4), .20, .02 * (i % 2), -s * (.10 if i < 3 else 0))
    # The front: one deep swoop over the forehead to the far side, a short one on the near side.
    for i, (lift, size, color) in enumerate(((0, .084, GRAY), (.034, .076, GRAY))):
        add(color, [part + [.0, -.006, .004 * i], (.020, HY + .184 + lift * .3, -.134 + lift * .4), (.090, HY + .142 + lift * .6, -.156 + lift * .4), (.154, HY + .080 + lift * .9, -.138),
                    (.196, HY + .000 + lift * .4, -.112), (.208, HY - .086, -.100 + lift * .3), (.194, HY - .148, -.108), (.160, HY - .168, -.122)], size, .5, 4, 10, root=.45, tip=.08, belly=.42, groove=.22)
    for i, (lift, size, color) in enumerate(((0, .068, GRAY), (.034, .072, GRAY))):
        add(color, [part + [-.004, -.008, .006 * i], (-.106, HY + .150 + lift * .5, -.142 + lift * .5), (-.158, HY + .082 + lift, -.134 + lift * .2), (-.194, HY + .004 + lift * .4, -.110),
                    (-.208, HY - .080, -.100 + lift * .3), (-.194, HY - .146, -.108), (-.160, HY - .168, -.122)], size, .5, 4, 10, root=.45, tip=.08, belly=.42, groove=.22)


def cap():
    part = "head__PillboxCap"
    prof = [(.128, -.018), (.142, -.022), (.150, -.012), (.151, .010), (.147, .066), (.143, .092), (.134, .102), (.110, .106), (.060, .108), (0, .1085)]
    pos, nor, idx = turn(prof, 32)
    merritt.add(part, PLUM, (pos @ CAP_ROT.T + CAP_AT, nor @ CAP_ROT.T, idx), "cloth")
    a = np.linspace(0, 2 * pi, 41)
    out = np.c_[np.cos(a), 0 * a, np.sin(a)]
    put = lambda q: q @ CAP_ROT.T + CAP_AT
    for y, r, w, t in ((.018, .1525, .0085, .0030), (.040, .1510, .0040, .0024)):
        merritt.add(part, CREAM, loop(put(out * [r, 0, r] + [0, y, 0]), w, t, 6, unit(out @ CAP_ROT.T)))
    merritt.add(part, CREAM, loop(put(out * [.1405, 0, .1405] + [0, .0985, 0]), .0052, .0052, 6, unit((out + Y) @ CAP_ROT.T)))
    merritt.add(part, PLUM_DARK, run(put(out * [.108, 0, .108] + [0, .1066, 0]), np.tile(CAP_ROT @ Y, (41, 1)), .0015, .017, .55, .001))
    # The badge: the brass lift button, with its little up arrow.
    f = CAP_ROT @ yaw(.10) @ A([0, 0, -1.])
    c, turned = CAP_AT + CAP_ROT @ A([-.0, .048, 0]) + f * .150, CAP_ROT @ yaw(.10)
    disc, dn, di = turn([(.012, .0), (.031, .0), (.0325, .004), (.030, .008), (.0265, .0085), (.0245, .0055), (0, .0068)], 24, pitch(-pi / 2))
    merritt.add(part, BRASS, (disc @ turned.T + c, dn @ turned.T, di), "metal")
    arrow = A([[-.014, -.007, -.0085], [0, .011, -.0085], [.014, -.007, -.0085]])
    merritt.add(part, PLUM_DARK, sweep(arrow @ turned.T + c, .0034, .0016, 5, np.tile(turned @ -Z, (3, 1))), "satin")
    # The pin that is not quite holding it.
    p = [CAP_AT + CAP_ROT @ A(q) for q in ([-.158, .022, -.030], [-.146, .012, -.072])]
    merritt.add(part, BRASS, sweep(A(p), .0030, .0030, 6, Y), "metal")
    merritt.add(part, "#F3EAE0", skin(ball(p[0], .0105), p[0] - .02, p[0] + .02, .0055, 60), "gloss")


def tunic():
    solid = keep(.010, BODY, lambda p: HEM - p[:, 1], lambda p: p[:, 1] - 1.222)
    solid = creased(solid, [((s * .125, .925, -.06), (s * .05, .905, -.12), .014, -.004) for s in (-1, 1)] + [((s * .13, .90, .05), (s * .04, .925, .12), .014, .004) for s in (-1, 1)])
    merritt.add("torso", PLUM, skin(solid, (-.24, .66, -.22), (.24, 1.25, .22), .0100, 1000))
    front, behind = look(BODY, (0, .95, 0)), look(BODY, (0, .95, 0), yaw(pi))
    # Cream piping down the front edge and round the hem.
    line = [(EDGE - .004, .235), (EDGE, .16), (EDGE, .0), (EDGE, -.10), (EDGE - .006, -.258)]
    merritt.add("torso", CREAM, drawn(front, line, .0052, .0022, 5))
    merritt.add("torso", PLUM_DARK, drawn(front, A(line) + [.0085, 0], .0016, .0004))
    ring, out = ring_on(BODY, (0, HEM + .008, 0), n=57)
    merritt.add("torso", CREAM, loop(ring, .0056, .0056, 6, unit(out)))
    # A column of brass buttons beside it, and its empty twin across the chest is stitching.
    for v in (.190, .132, .074, -.076, -.134, -.192):
        front_dot(front, EDGE + .034, v, .0135)
    # Princess seams, stitched.
    for s in (-1, 1):
        for f in (front, behind):
            path = [(s * .100, .20), (s * .082, .10), (s * .070, -.03), (s * .088, -.14), (s * .104, -.25)]
            merritt.add("torso", PLUM_DARK, drawn(f, path, .0019, .0004))
        # Slanted pocket flaps, edged and buttoned.
        c = A([s * .098, -.150])
        o = poly([c + [-.046, .024 + s * .007], c + [.046, .024 - s * .007], c + [.044, -.022 - s * .007], c + [-.044, -.022 + s * .007]], .010, 4)
        merritt.add("torso", PLUM_LIT, front.inlay(o, .0080, .12, (0, .55)))
        merritt.add("torso", CREAM, front.line(closed(c + (o - c) * .97), .0032, .0064, 5))
        front_dot(front, *(c + [0, -.004]), .0095, .0085)
    merritt.add("torso", PLUM_DARK, drawn(behind, [(0, .235), (0, .10), (0, -.10), (0, -.255)], .0019, .0004))
    # A half belt behind, with two buttons.
    strap = [(-.075, -.036), (0, -.030), (.075, -.036)]
    o = poly([(-.080, -.016), (.080, -.016), (.080, -.056), (-.080, -.056)], .010, 4)
    merritt.add("torso", PLUM_LIT, behind.inlay(o, .0075, .12, (0, .55)))
    merritt.add("torso", CREAM, behind.line(closed(A([0, -.036]) + (o - A([0, -.036])) * [.98, .94]), .0028, .0062, 5))
    for s in (-1, 1):
        front_dot(behind, s * .058, -.036, .0110, .008)
    # The standing collar, open a finger's width at the front edge.
    n = 45
    a = np.linspace(-pi / 2 + .16, 1.5 * pi - .16, n) + .0
    rows = []
    for y, r in ((-.030, .083), (-.004, .072), (.022, .0675), (.046, .0665)):
        c = A([0, 1.224 + y, .008 - .10 * y])
        rows.append(c + np.c_[np.cos(a) * r, .010 * np.sin(a), np.sin(a) * r * .98])
    g = A(rows)
    if (np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)) * (g - A([0, 1.23, 0])) * [1, 0, 1]).sum() < 0:
        g = g[:, ::-1]
    merritt.add("torso", PLUM, cloth(g, .012))
    rim = np.vstack([g[0:3, 0], g[3], g[2::-1, -1]])
    merritt.add("torso", CREAM, sweep(rim, .0050, .0072, 6, unit((rim - A([0, 1.23, 0])) * [1, 0, 1])))
    merritt.add("torso", "#F3EAE0", loop(np.c_[np.cos(np.linspace(0, 2 * pi, 25)) * .058, np.full(25, 1.272), np.sin(np.linspace(0, 2 * pi, 25)) * .057 + .004], .010, .006, 6, unit(np.c_[np.cos(np.linspace(0, 2 * pi, 25)), 0 * np.arange(25), np.sin(np.linspace(0, 2 * pi, 25))])))
    # Shoulder boards.
    for s in (-1, 1):
        pts = [(s * .083, 1.225, .004), (s * .115, 1.215, .004), (s * .150, 1.205, .004), (s * .182, 1.180, .004)]
        band(merritt, "torso", CREAM, OVER, pts, .054, .010, None, 4, lift=.001)
        band(merritt, "torso", PLUM_LIT, OVER, pts, .042, .014, None, 4, lift=.001)
        p, m = lay(OVER, A([pts[0], pts[1], pts[2]]), .008)
        p, m = p[1:2], m[1:2]
        q, qn, qi = turn([(.0125, 0), (.0135, .003), (.011, .0075), (.006, .0095), (0, .010)], 14)
        up = unit(m)[0]
        x = unit(np.cross(up, Z)[None])[0]
        rot = np.stack([x, up, np.cross(x, up)], 1)
        merritt.add("torso", BRASS, (q @ rot.T + p[0], qn @ rot.T, qi), "metal")


def drawn(face, points, r, lift, sides=4):
    """A long line on the uniform, with places enough to follow it round the figure."""
    return face.line(smooth_path(A([(u, v, 0) for u, v in points]), 4)[:, :2], r, lift, sides)


def front_dot(face, u, v, w, lift=.0046):
    merritt.add("torso", BRASS, face.dot(u, v, w, lift, w * .62, 14), "metal")


def skirt():
    cols = 48
    a = np.arange(cols) * 2 * pi / cols
    wave = np.cos(a * 7 + .5 * np.sin(a * 2)) * .7 + .3 * np.cos(a * 3 + 1)

    def ring_(y, t, out=0.0):
        k = 1 + .016 * t * wave
        w, d = .156 + .018 * t + out, .134 + .026 * t + out
        return np.c_[w * k * np.cos(a), np.full(cols, y), d * k * np.sin(a) + .010]
    levels = [(.760, 0), (.690, .1), (.60, .3), (.50, .55), (.40, .8), (.31, .95), (.262, 1.0)]
    rows = [ring_(y, t) for y, t in levels] + [ring_(.253, 1, .001), ring_(.250, 1, -.006), ring_(.258, 1, -.012), ring_(.42, .8, -.013), ring_(.60, .4, -.013)]
    merritt.add("torso", PLUM, sheet(rows[::-1], True, None, None, None), "cloth", lambda p, n: np.tile(.92 + .10 * np.clip(wave, -1, 1), len(rows)) * np.repeat([.35, .5, .6] + [1] * 9, cols))
    outer = A([ring_(y, t, .001) for y, t in levels])
    # Where the one side wraps over the other: a piped edge down to the hem.
    j = -(pi / 2) - .30
    edge = []
    for r in outer[1:]:
        q = (j % (2 * pi)) / (2 * pi) * cols
        i, f = int(q), q - int(q)
        edge.append(r[i] * (1 - f) + r[(i + 1) % cols] * f)
    edge = smooth_path(A(edge), 3)
    merritt.add("torso", CREAM, sweep(edge, .0052, .0052, 6, unit(edge * [1, 0, 1])))
    shut = lambda q: np.vstack([q, q[:1]])
    for y, t, w in ((.290, .97, .0070), (.272, .99, .0024)):
        q = shut(ring_(y, t, .0016))
        merritt.add("torso", CREAM, sweep(q, w, .0016, 4, unit(q * [1, 0, 1]), caps=False))
    for y in (.60, .52, .44):  # Three buttons on the wrap.
        i = int(np.interp(-y, -edge[:, 1], np.arange(len(edge))))
        c = edge[i] + A([.030, 0, -.004])
        merritt.add("torso", BRASS, skin(egg(c, (.0110, .0110, .006)), c - .02, c + .02, .0055, 60), "metal")


def arm(s):
    part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
    e, w = ELBOW, WRIST + ([0, .012, -.016] if s > 0 else [0, -.008, .010])
    way = unit(w - e)
    sleeve = creased(limb(A([[.142, 1.150, .004], [.190, 1.075, .004], e, e + (w - e) * .5, w - way * .022]) * k, [.057, .054, .049, .043, .038]), [
        ((e + [-.06, .05, -.05]) * k, (e + [.02, -.03, -.06]) * k, .012, .005), ((e + [-.05, .02, -.07]) * k, (e + [.0, -.05, -.07]) * k, .012, -.005),
        ((e + [-.05, .09, -.05]) * k, (e + [.04, .04, -.05]) * k, .013, -.004)])
    lo, hi = np.minimum(A([.05, .80, -.30]) * k, A([.33, 1.24, .08]) * k), np.maximum(A([.05, .80, -.30]) * k, A([.33, 1.24, .08]) * k)
    merritt.add(part, PLUM, skin(sleeve, lo, hi, .0098, 480))
    cuffed(merritt, part, PLUM_LIT, (w - way * .040) * k, way * k, .045, .050, .009, wobble=.0008, seed=5 + s, sides=20)
    cuffed(merritt, part, CREAM, (w - way * .066) * k, way * k, .0475, .008, .006, wobble=.0, seed=7 + s, sides=20)
    # The glove: a rolled wrist and one brass button.
    cuffed(merritt, part, GLOVE, (w - way * .004) * k, way * k, .037, .022, .007, wobble=.0012, seed=9 + s, sides=16)
    if s > 0:  # Her right hand rests over her left.
        grip = moved(hand(1.22, (.34, .36, .40, .46), .35, .030, s, 1.04), (w + way * .012) * k, aim((-1, -.34, -.10), (0, -.12, 1), s))
    else:
        grip = moved(hand(1.20, (.30, .32, .36, .42), .30, .030, s, 1.04), (w + way * .012) * k, aim((1, -.40, -.05), (0, -.10, 1), s))
    c = (w + [-.055, -.02, .0]) * k
    merritt.add(part, GLOVE, skin(blend(.012, grip, limb([w * k, (w + way * .03) * k], [.031, .030])), c - [.12, .11, .09], c + [.12, .10, .09], .0056, 860), "cloth")
    # Three stitched darts on the back of the glove, and its brass button.
    back = Face.on(grip, w * k + way * k * .062 + A([0, -.012, 0]))
    along = unit(A([way[0] * k[0], way[1] - .22, 0]))
    over = A([-along[1], along[0], 0])
    for i in (-1, 0, 1):
        a, b = over * .0115 * i - along * .012, over * .0135 * i + along * .026
        merritt.add(part, GLOVE_DARK, back.line(A([a[:2], (a + b)[:2] / 2, b[:2]]), A([.0008, .0024, .0008]), .0006, 4), "cloth")


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .070
    merritt.add(part, HOSE, skin(limb([(x, .10, .02), (x, .24, .014), (x, .46, .010)], [.040, .046, .052]), (x - .08, .04, -.08), (x + .08, .53, .10), .012, 160), "cloth")
    boot(merritt, part, x, s, .86, .88, .160, "#3E2430", "#241318", "#6E4259", "#5A3249", BRASS, toe_out=.09, shaft=.050, tris=320)


head()
bob()
cap()
tunic()
skirt()
for one in (-1, 1):
    arm(one)
    leg(one)
merritt.write()
