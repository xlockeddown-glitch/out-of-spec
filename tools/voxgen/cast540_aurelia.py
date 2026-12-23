"""Aurelia Penhallow: sixty-six, half of the hotel and all of its voice. Silver curls, a mustard velvet jacket, half-moon
glasses on a chain, and the guest book hugged to her chest with both arms, as if somebody might read it."""
from cast474_kit import *

SKIN, WARM, FOLD = "#F0C0A0", "#E0705F", "#C08469"
SILVER, SILVER_LIT, SILVER_DARK, BROW = "#C9C6CF", "#DFDCE3", "#8D8996", "#8A8591"
MUSTARD, MUSTARD_DARK, MUSTARD_LIT = "#A97722", "#654210", "#BE9038"
SKIRT, SKIRT_DARK, SKIRT_LIT, HOSE = "#6A4149", "#40242C", "#A97A76", "#8A6458"
CREAM, CREAM_DARK, PEARL, BRASS = "#F4E8D0", "#CDB894", "#F6EFE6", "#D9A441"
BOOK, BOOK_DARK, BOOK_LIT, PAGE = "#673058", "#3E1833", "#9A6488", "#F0E2C0"
HY = 1.330

aurelia = Person("aurelia", {"torso": (0, .520, 0), "head": (0, HY - .225, 0), "arm_l": (-.190, 1.000, 0), "arm_r": (.190, 1.000, 0),
                             "leg_l": (-.085, 0, 0), "leg_r": (.085, 0, 0), "torso__GuestBook": (0, .860, -.20)})

BODY = Quick(blend(.045, trunk([(.42, .246, .212, .012), (.52, .240, .206, .010), (.60, .224, .190, .006), (.68, .196, .166, .002), (.76, .186, .160, -.006), (.84, .194, .172, -.014), (.92, .190, .164, -.010),
                                (.985, .166, .120, .004), (1.035, .106, .088, .010), (1.12, .062, .060, .010)], 2.1), limb([(-.150, .990, .006), (.150, .990, .006)], [.066, .066])), (-.32, .38, -.30), (.32, 1.18, .30), .010)
SKULL = blend(.09, egg((0, HY, .012), (.178, .172, .166)), egg((-.074, HY - .104, -.050), (.104, .088, .106)),
              egg((.074, HY - .104, -.050), (.104, .088, .106)), egg((0, HY - .156, -.066), (.080, .054, .080)))
add = tresses(aurelia, (0, HY, .02))
BOOK_AT, BOOK_ROT = A([0, .858, -.212]), roll(.10) @ pitch(.10)
HALF = (.124, .160, .026)


def head():
    nose = blend(.010, egg((0, HY - .072, -.194), (.027, .021, .028)), egg((0, HY - .044, -.172), (.013, .032, .016), pitch(.25)))
    whole = blend(.022, blend(.010, SKULL, nose), limb([(0, HY - .34, .012), (0, HY - .14, .010)], [.058, .062]))
    whole = creased(whole, [((s * .046, HY - .078, -.18), (s * .076, HY - .128, -.17), .010, -.0030) for s in (-1, 1)])
    aurelia.add("head", SKIN, skin(whole, (-.24, HY - .39, -.26), (.24, HY + .20, .22), .0088, 1250), "skin",
                blushed(SKIN, WARM, [((s * .116, HY - .094, -.13), [.054, .036, .1], .62, 3) for s in (-1, 1)] + [((0, HY - .072, -.216), [.026, .022, .026], .42, 4)]))
    for s in (-1, 1):
        ear(aurelia, SKIN, "#C9846A", (s * .192 * s, HY - .058, .006), .95, s)
        c = A([s * .206, HY - .124, -.014])
        aurelia.add("head", BRASS, skin(egg(c + [0, .016, 0], (.008, .009, .006)), c - .03, c + .04, .0050, 40), "metal")
        aurelia.add("head", PEARL, skin(egg(c + [0, -.004, 0], (.016, .017, .016)), c - .03, c + .03, .0070, 80), "gloss")
    face = Face.on(SKULL, (0, HY - .026, 0))
    # Wide awake, and looking to see who came in.
    Eyes(aurelia, face, .072, .012, .037, .043, iris="#5E8A86", ink="#1A1A22", lash="#33262E", lashes=3, look=(-.004, .001), lid=.97, big=1.05, pupil=.68, line=.0060, tilt=.04)
    for s in (-1, 1):
        aurelia.add("head", "#D59A84", face.line([(s * .034, .058), (s * .068, .069), (s * .106, .055)], A([.0010, .0036, .0012]), .0006, 5), "skin")
        for a, b, c in (((.116, .008), (.127, .012), (.139, .012)), ((.116, -.002), (.126, -.004), (.137, -.010))):
            aurelia.add("head", FOLD, face.line(A([a, b, c]) * [s, 1], A([.0006, .0018, .0006]), .0004, 4), "skin")
        # Brows that go up in the middle when nobody is looking.
        brow(aurelia, face, BROW, [(s * .024, .100), (s * .052, .114), (s * .086, .106), (s * .120, .080)], .0112, lift=.005)
    aurelia.add("head", FOLD, face.line([(-.034, .134), (0, .130), (.034, .134)], A([.0005, .0020, .0005]), .0004, 4), "skin")
    # A hostess's smile, held a moment too long: open, with the teeth together.
    t = np.linspace(-1, 1, 15)
    top = np.c_[.042 * t, -.098 + .012 * t * t]
    low = np.c_[.042 * t, -.098 + .012 * t * t - .024 * (1 - t * t)**.75]
    o = np.vstack([top, low[::-1][1:-1]])
    aurelia.add("head", "#6A2530", face.inlay(o, .0016, .20, middle=tuple(o.mean(0))), "satin")
    o = np.vstack([top * [.90, 1] + [0, -.0010], (top * [.90, 1] - np.c_[0 * t, .012 * (1 - t * t)**.6])[::-1][1:-1]])
    aurelia.add("head", "#FFF9EE", face.inlay(o, .0034, .20, middle=tuple(o.mean(0))), "gloss")
    aurelia.add("head", "#C4524F", face.line(top, A([.0012] + [.0042] * 13 + [.0012]), .0030, 6), "satin")
    aurelia.add("head", "#D0625C", face.line(low, A([.0012] + [.0048] * 13 + [.0012]), .0026, 6), "satin")
    for s in (-1, 1):
        aurelia.add("head", "#B26A53", face.line([(s * .046, -.074), (s * .053, -.082), (s * .052, -.092)], A([.0006, .0028, .0006]), .0006, 5), "skin")
    glasses()


def glasses():
    """Half-moons low on the nose, and the chain that keeps them."""
    for s in (-1, 1):
        c = A([s * .064, HY - .071, -.206 + .010])
        rot = yaw(s * -.30) @ pitch(-.10)
        w, h = .040, .034
        a = np.linspace(pi, 2 * pi, 15)
        flat = np.vstack([np.c_[w * np.cos(a), h * np.sin(a)], [[w * .5, .004], [-w * .5, .004]]])
        p = np.c_[flat, 0 * flat[:, 0]] @ rot.T + c
        aurelia.add("head", BRASS, loop(smooth_path(np.vstack([p, p[:1]]), 2), .0036, .0036, 6, rot @ -Z), "metal")
        aurelia.add("head", "#FFFFFF", sweep(A([[-.020, -.012, -.001], [-.008, -.023, -.001]]) @ rot.T + c, .0032, .0008, 4, rot @ -Z), "gloss")
        hinge = c + rot @ A([s * w, 0, 0])
        ear_ = A([s * .198, HY - .034, .000])
        aurelia.add("head", BRASS, sweep(smooth_path(A([hinge, hinge + [s * .030, .006, .030], (hinge + ear_) / 2 + [s * .022, .004, .0], ear_]), 4), .0030, .0030, 5, Y), "metal")
        # The chain: a fine cord with a bead on every link, from the hinge down past the cheek and round behind.
        path = smooth_path(A([hinge + [s * .020, .002, .018], hinge + [s * .044, -.052, .010], (s * .176, HY - .186, -.110), (s * .170, HY - .218, -.050), (s * .160, HY - .176, .030), (s * .150, HY - .110, .080)]), 4)
        aurelia.add("head", BRASS, sweep(path, .0018, .0018, 4, X), "metal")
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
        for i, q in enumerate(np.arange(.012, far[-1] - .05, .0240)):
            b = A([np.interp(q, far, path[:, j]) for j in range(3)])
            r = .0062 if i % 3 else .0086
            q_, n_, i_ = turn([(0, -r), (r * .8, -r * .6), (r, 0), (r * .8, r * .6), (0, r)], 6)
            aurelia.add("head", PEARL if i % 3 == 0 else BRASS, (q_ + b, n_, i_), "metal" if i % 3 else "gloss")
    aurelia.add("head", BRASS, sweep(smooth_path(A([(-.026, HY - .074, -.208), (0, HY - .058, -.216), (.026, HY - .074, -.208)]), 4), .0034, .0034, 6, Y), "metal")


def curls():
    mid, dome = A([0, HY + .046, .034]), A([.200, .186, .196])
    spots = []
    for e, n, off, size in ((1.45, 1, 0, .100), (1.02, 6, .20, .100), (.58, 10, .0, .100)):
        for i in range(n):
            spots.append((2 * pi * i / n + off, e, size))
    for az in (.98, 1.52, 2.05, 2.60, pi, -2.60, -2.05, -1.52, -.98):
        spots.append((az * (1 if abs(az) > 1.2 else 1.10), .12, .092 if abs(az) > 1.2 else .074))
    for az in (1.80, 2.35, 2.88, -2.88, -2.35, -1.80):
        spots.append((az, -.36, .084))
    bumps = []
    placed = []
    for az, e, size in spots:
        o = A([sin(az) * cos(e), sin(e), -cos(az) * cos(e)])
        at = mid + o * dome
        if e == .58 and abs(((az + pi) % (2 * pi)) - pi) < 1.2:  # The front row sits up off the forehead.
            at = at + A([0, .006, .002])
        out = unit((o / dome)[None])[0]
        placed.append((at, out, size))
        bumps.append(egg(at - out * .010, (size * .50, size * .50, size * .46)))
    base = blend(.05, egg(mid, dome * .96), egg((0, HY - .044, .076), (.158, .112, .112)))
    puff = cut(.02, blend(.016, base, *bumps), egg((0, HY - .040, -.222), (.186, .172, .180)))
    aurelia.add("head", SILVER_DARK, skin(puff, (-.30, HY - .22, -.24), (.30, HY + .32, .32), .0125, 480), "satin")
    for i, (at, out, size) in enumerate(placed):
        aurelia.add("head", (SILVER, SILVER_LIT, SILVER)[i % 3], snail(at + out * size * .30, out, size * .98, 1 if i % 2 else -1, i * 1.7, turns=1.45, steps=16 if out[2] < .3 else 12, sides=6 if out[2] < .3 else 5), "satin")
    # One loose one on the forehead, which she has given up on.
    add(SILVER_LIT, [(.030, HY + .186, -.150), (.012, HY + .168, -.182), (-.022, HY + .146, -.186), (-.040, HY + .120, -.184), (-.026, HY + .104, -.190), (-.010, HY + .114, -.194)], .026, .6, 3, 8, tip=.10)


def jacket():
    low = .505
    solid = keep(.012, BODY, lambda p: low - p[:, 1], lambda p: p[:, 1] - 1.046)
    solid = cut(.010, solid, lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - (p[:, 1] - .895) * .66, p[:, 2]), .90 - p[:, 1]))
    aurelia.add("torso", MUSTARD, skin(solid, (-.32, low - .03, -.29), (.32, 1.08, .29), .0110, 850), "cloth", lambda p, n: .95 + .10 * (1 - np.abs(n[:, 2])) * (n[:, 1] > -.2))
    blouse = keep(.004, grow(BODY, -.005), lambda p: .88 - p[:, 1], lambda p: p[:, 1] - 1.07)
    aurelia.add("torso", CREAM, skin(blouse, (-.20, .87, -.24), (.20, 1.09, .16), .012, 260))
    front, behind = look(BODY, (0, .80, 0)), look(BODY, (0, .80, 0), yaw(pi))
    long = lambda pts: smooth_path(A([(u, v, 0) for u, v in pts]), 5)[:, :2]
    aurelia.add("torso", MUSTARD_DARK, front.line(long([(0, .10), (.002, .0), (.002, -.14), (.006, -.290)]), .0024, .0002, 4))
    for v in (-.165, -.225):
        aurelia.add("torso", BRASS, front.dot(-.024, v, .0150, .0046, .010, 14), "metal")
    ring, out = ring_on(BODY, (0, low + .010, 0), n=57)
    aurelia.add("torso", MUSTARD_LIT, loop(ring, .0095, .0060, 6, unit(out)))
    for f, sign in ((front, 1), (behind, 1)):
        for s in (-1, 1):
            aurelia.add("torso", MUSTARD_DARK, f.line(long([(s * .118, .17), (s * .100, .04), (s * .092, -.08), (s * .120, -.285)]), .0019, .0002, 4))
    aurelia.add("torso", MUSTARD_DARK, behind.line(long([(0, .21), (0, .0), (0, -.285)]), .0019, .0002, 4))
    # A little belt behind, gathered with a brass button.
    o = poly([(-.090, -.050), (.090, -.050), (.090, -.092), (-.090, -.092)], .012, 4)
    aurelia.add("torso", MUSTARD_LIT, behind.inlay(o, .0075, .12, (0, .55)))
    aurelia.add("torso", BRASS, behind.dot(0, -.071, .0135, .0085, .009, 14), "metal")
    for s in (-1, 1):  # Round pockets.
        c = A([s * .128, -.190])
        o = poly([c + [-.046, .030], c + [.046, .030], c + [.044, -.030], c + [.020, -.050], c + [-.020, -.050], c + [-.044, -.030]], .014, 4)
        aurelia.add("torso", MUSTARD, front.inlay(o, .0085, .12, (0, .55)))
        aurelia.add("torso", MUSTARD_LIT, front.line([c + [-.046, .026], c + [0, .027], c + [.046, .026]], .0060, .0080, 5))
        aurelia.add("torso", MUSTARD_DARK, front.stitches(closed(c + (o - c) * .84), .0017, .34, .017, .0088))
    # A wide rolled collar down to the book.
    for s in (-1, 1):
        rows = []
        for t in np.linspace(0, 1, 13):
            a = pi / 2 - t * (pi - .34)  # From behind her neck to the front.
            y = 1.050 - .150 * max(0, (t - .55) / .45)**1.2
            inner = A([.092 * cos(a) * (1 + .10 * sin(pi * t)), y + .020 * (1 - t), .012 + .098 * sin(a)])
            rows.append(inner)
        inner = A(rows)
        fall = np.interp(np.linspace(0, 1, 13), [0, .5, .8, 1], [.062, .070, .066, .012])
        out_ = unit(A([[r[0] * 1.0, -.30, (r[2] - .012)] for r in inner]))
        g = [inner]
        for f in (.33, .66, 1.0):
            q = inner + out_ * (fall * f)[:, None]
            q, m = lay(BODY, q, .012)
            g.append(q)
        g[0], _ = lay(BODY, inner, .016)
        g = A(g)
        for _ in range(3):
            g[:, 1:-1] = g[:, 1:-1] * .5 + (g[:, :-2] + g[:, 2:]) * .25
        g = g * [s, 1, 1]
        n = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
        if (n * (g - [0, .92, 0])).sum() < 0:
            g = g[:, ::-1]
        aurelia.add("torso", MUSTARD_LIT, cloth(g, .013))
    # The blouse's ruffle, standing round her throat.
    n = 65
    a = np.linspace(0, 2 * pi, n)
    g = []
    for t, r, y in ((0, .066, 1.062), (.5, .076, 1.084), (1, .096, 1.098)):
        w = 1 + .10 * t * np.sin(a * 11)
        g.append(np.c_[np.cos(a) * r * w, np.full(n, y) + .010 * t * np.cos(a * 11) - .012 * t * (np.sin(a) < 0) * -np.sin(a), np.sin(a) * r * .98 * w + .006])
    aurelia.add("torso", CREAM, cloth(A(g)[:, ::-1] if True else g, .007))


def skirt():
    cols = 48
    a = np.arange(cols) * 2 * pi / cols
    wave = np.cos(a * 10 + .45 * np.sin(a * 2)) * .75 + .30 * np.cos(a * 4 + 1)

    def ring_(y, t, out=0.0):
        k = 1 + (.006 + .036 * t) * wave
        w, d = .226 + .034 * t + out, .194 + .036 * t + out
        return np.c_[w * k * np.cos(a), y + .005 * t * wave, d * k * np.sin(a) + .012]
    levels = [(.560, 0), (.500, .15), (.430, .45), (.360, .70), (.300, .92), (.262, 1.0)]
    rows = [ring_(y, t) for y, t in levels] + [ring_(.253, 1, .001), ring_(.250, 1, -.007), ring_(.258, 1, -.013), ring_(.38, .6, -.014), ring_(.50, .2, -.014)]
    aurelia.add("torso", SKIRT, sheet(rows[::-1], True, None, None, None), "cloth", lambda p, n: np.tile(.88 + .15 * np.clip(wave, -1, 1), len(rows)) * np.repeat([.35, .5, .6] + [1] * 8, cols))
    shut = lambda q: np.vstack([q, q[:1]])
    for y, t, w in ((.302, .92, .0070), (.284, .96, .0024)):
        q = shut(ring_(y, t, .0016))
        aurelia.add("torso", SKIRT_LIT, sweep(q, w, .0014, 4, unit(q * [1, 0, 1]), caps=False))


def book():
    part = "torso__GuestBook"
    put = lambda q: A(q) @ BOOK_ROT.T + BOOK_AT
    w, h, d = HALF
    lo, hi = BOOK_AT - .22, BOOK_AT + .22

    def plate(color, outline, z0, z1, finish="cloth", soft=.0022):
        """A flat piece with a softened edge, seen from both sides; its outline goes round a middle that sees all of it."""
        o = A(outline)
        mid = o.mean(0)
        inner = mid + (o - mid) * (1 - soft / np.linalg.norm(o - mid, axis=1))[:, None]
        n = len(o)
        for z, flat, look_ in ((z0, inner, -1), (z1, inner, 1)):
            q = np.vstack([np.c_[flat, np.full(n, z)], [[*mid, z]]])
            aurelia.add(part, color, (put(q), np.tile(BOOK_ROT @ A([0, 0, look_]), (n + 1, 1)), [(i, (i + 1) % n, n) for i in range(n)]), finish)
        aurelia.add(part, color, sheet([put(np.c_[r, np.full(n, z)]) for r, z in ((inner, z0), (o, z0 + soft), (o, z1 - soft), (inner, z1))], True, None, None, None), finish)
    cover = poly([(-w, -h), (w, -h), (w, h), (-w, h)], .012, 5)
    for z in (-1, 1):
        plate(BOOK, cover, z * (d - .005) - .0055, z * (d - .005) + .0055)
    spine = keep(.004, limb(put([(-w + .006, -h - .05, 0), (-w + .006, h + .05, 0)]), [d + .001, d + .001]), lambda p: ((p - BOOK_AT) @ BOOK_ROT)[:, 0] + w - .012, lambda p: np.abs(((p - BOOK_AT) @ BOOK_ROT)[:, 1]) - h)
    aurelia.add(part, BOOK_DARK, skin(spine, lo, hi, .0085, 260), "cloth")
    leaves = block(put([[.004, 0, 0]])[0], (w - .012, h - .010, d - .008), .004, BOOK_ROT)
    aurelia.add(part, PAGE, skin(leaves, lo, hi, .0095, 160))
    for y in (-.6, .6):  # Raised bands on the spine.
        c = put([[-w + .004, h * y, 0]])[0]
        aurelia.add(part, BOOK_LIT, sweep(put([(-w + .010 - .004 * cos(t) - d * cos(t), h * y, d * 1.04 * sin(t)) for t in np.linspace(-1.35, 1.35, 9)]), .0065, .0024, 5, BOOK_ROT @ Y), "cloth")
    f = -d - .0012
    edge = closed(poly([(-w + .020, -h + .016), (w - .014, -h + .016), (w - .014, h - .016), (-w + .020, h - .016)], .010, 4))
    q = put(np.c_[edge, np.full(len(edge), f)])
    aurelia.add(part, "#D8B27A", run(q, np.tile(BOOK_ROT @ -Z, (len(q), 1)), .0016, .0165, .36, .0008))
    for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):  # Brass corners.
        c = A([sx * (w + .0015), sy * (h + .0015)])
        leg_ = .040
        o = poly([c, c + [-sx * leg_, 0], c + [-sx * leg_ * .50, -sy * leg_ * .50], c + [0, -sy * leg_]], .007, 4)
        plate(BRASS, o, f - .0020, f + .0125, "metal", .0014)
        r = turn([(.0052, 0), (.004, .003), (0, .004)], 8, pitch(-pi / 2))
        aurelia.add(part, "#F2CF86", ((r[0] + [c[0] - sx * .012, c[1] - sy * .012, f - .002]) @ BOOK_ROT.T + BOOK_AT, r[1] @ BOOK_ROT.T, r[2]), "metal")
    # The hotel's mark: a little keyhole in a ring, where the hands leave it free.
    a = np.linspace(0, 2 * pi, 25)
    mark = A([.006, .098])
    aurelia.add(part, BRASS, loop(put(np.c_[mark[0] + .024 * np.cos(a), mark[1] + .024 * np.sin(a), np.full(25, f - .0006)]), .0028, .0020, 5, BOOK_ROT @ -Z), "metal")
    aurelia.add(part, BRASS, sweep(put([(mark[0], mark[1] + .009, f - .001), (mark[0], mark[1] - .012, f - .001)]), A([.0066, .0030]), .0016, 6, BOOK_ROT @ -Z), "metal")
    # A ribbon to keep the page.
    aurelia.add(part, "#C0392F", sweep(smooth_path(put([(.030, -h + .010, 0), (.034, -h - .020, -.004), (.026, -h - .046, -.002), (.032, -h - .064, -.006)]), 4), .0085, .0016, 4, BOOK_ROT @ -Z), "satin")


def arm(s):
    part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
    # Crossed over the book: her right hand low, her left hand high.
    e = A([.305, .800, -.060]) if s > 0 else A([.300, .822, -.060])
    w = A([.124, .806, -.282]) if s > 0 else A([.120, .892, -.268])
    way = unit(w - e)
    sleeve = creased(limb(A([[.178, .990, .004], [.244, .905, -.010], e, e + (w - e) * .5, w - way * .030]) * k, [.070, .072, .066, .056, .046]), [
        ((e + [-.07, .06, -.06]) * k, (e + [.03, -.03, -.08]) * k, .015, .007), ((e + [-.06, .02, -.09]) * k, (e + [.0, -.06, -.08]) * k, .014, -.007),
        ((e + [-.06, .11, -.06]) * k, (e + [.05, .05, -.05]) * k, .015, -.005)])
    lo, hi = A([.04, .68, -.36]), A([.42, 1.09, .10])
    if s < 0:
        lo[0], hi[0] = -.42, -.04
    aurelia.add(part, MUSTARD, skin(sleeve, lo, hi, .0105, 400), "cloth", lambda p, n: .95 + .10 * (1 - np.abs(n[:, 2])) * (n[:, 1] > -.2))
    cuffed(aurelia, part, MUSTARD_LIT, (w - way * .052) * k, way * k, .054, .046, .010, wobble=.0010, seed=5 + s, sides=20)
    # The ruffle at her wrist.
    x = unit(np.cross(way * k, Y)[None])[0]
    y = np.cross(x, way * k)
    a = np.linspace(0, 2 * pi, 49)
    g = [(w + way * z) * k + np.outer(np.cos(a) * r * (1 + wob * np.sin(a * 9)), x) + np.outer(np.sin(a) * r * (1 + wob * np.sin(a * 9)), y) for z, r, wob in ((-.030, .036, 0), (-.012, .046, .04), (.006, .058, .10))]
    aurelia.add(part, CREAM, cloth(A(g), .006))
    b = (w - way * .052) * k + A([0, .0, -1]) * .062
    aurelia.add(part, BRASS, skin(egg(b, (.0125, .0125, .008)), b - .02, b + .02, .0060, 60), "metal")
    turned = aim((-1, .10, -.02) if s > 0 else (1, -.04, -.02), (.0, -.05, 1), s)
    grip = moved(hand(1.24, (.24, .22, .26, .32), .30, .055, s, 1.14), (w + way * .006) * k, turned)
    c = (w + [-.060, 0, .0]) * k
    aurelia.add(part, SKIN, skin(blend(.012, grip, limb([w * k, (w + way * .03) * k], [.032, .032])), c - [.12, .10, .09], c + [.12, .10, .09], .0056, 700), "skin", blushed(SKIN, WARM, [(c + A([-.04 * s, 0, -.02]), [.03, .03, .04], .18, 2)]))
    if s < 0:
        pass


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .092
    aurelia.add(part, HOSE, skin(limb([(x, .10, .02), (x, .22, .014), (x, .44, .010)], [.046, .056, .066]), (x - .09, .03, -.09), (x + .09, .53, .11), .013, 160), "cloth")
    boot(aurelia, part, x, s, .88, .94, .120, "#7A4A2C", "#472817", "#C98A55", "#A06A40", BRASS, toe_out=.12, shaft=.056, tris=240, laced=False)


head()
curls()
jacket()
skirt()
book()
for one in (-1, 1):
    arm(one)
    leg(one)
aurelia.write()
