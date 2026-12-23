"""Leopold Penhallow: sixty-nine, the hotel's other half, and the one who does the rooms. Round, bald and mild, in an apron
and plaid slippers, with clean towels on both hands and one towel too many on top."""
from cast474_kit import *

SKIN, WARM, INNER, FOLD = "#EDB592", "#DE6452", "#BF785C", "#BC7C5E"
WHITE, WHITE_LIT, WHITE_DARK = "#E4DFDC", "#F5F1EC", "#B3ABAA"
SHIRT_, SHIRT_LOW, OLIVE, OLIVE_DARK, OLIVE_THREAD = "#BFA780", "#927A58", "#66673D", "#3F4025", "#A3A26E"
LINEN, LINEN_DARK, SAGE, SAGE_DARK, SAGE_LIT = "#D8C9AB", "#B9A27C", "#8FA383", "#5F7357", "#B7C6A6"
PLUM, PLUM_DARK, PLUM_LIT, BRASS, WOOL = "#7A4068", "#4B213F", "#C193AC", "#D9A441", "#F0E6D4"
HY = 1.362

STACK = A([0, .752, -.392])
leopold = Person("leopold", {"torso": (0, .510, 0), "head": (0, HY - .230, 0), "arm_l": (-.235, 1.010, 0), "arm_r": (.235, 1.010, 0),
                             "leg_l": (-.135, 0, 0), "leg_r": (.135, 0, 0), "torso__Towels": tuple(STACK)})

BODY = Quick(blend(.05, trunk([(.39, .10, .09, .012), (.435, .200, .155, .006), (.505, .262, .212, -.004), (.605, .300, .260, -.022), (.700, .306, .270, -.030), (.80, .290, .252, -.026), (.91, .256, .212, -.012),
                               (1.01, .212, .162, .0), (1.085, .142, .114, .006), (1.15, .090, .088, .010)], 2.12), limb([(-.172, 1.000, .004), (.172, 1.000, .004)], [.080, .080])), (-.40, .34, -.38), (.40, 1.24, .34))
WAIST, CUT, HEM = .745, .490, .130
LEG = ([(.125, .62, .000), (.146, .50, -.004), (.164, .33, -.008), (.166, .140, .002)], [.148, .146, .122, .108])
WHOLE = Quick(trousers(BODY, LEG, WAIST, .06, .012, [
    ((.07, .190, -.12), (.26, .205, -.09), .016, -.010), ((.08, .165, -.12), (.28, .172, -.06), .013, .008), ((.07, .21, .10), (.26, .195, .10), .016, -.010),
    ((.08, .46, .13), (.25, .48, .11), .016, -.008), ((.07, .37, .13), (.24, .34, .13), .015, .008)]), (-.44, .06, -.38), (.44, .84, .36))
OVER = Quick(blend(.03, BODY, *[limb([(s * .198, 1.014, .004), (s * .300, .935, .000)], [.090, .096]) for s in (-1, 1)]), (-.40, .66, -.38), (.40, 1.24, .34))
SKULL = blend(.09, egg((0, HY, .012), (.180, .184, .172)), egg((-.088, HY - .107, -.045), (.124, .102, .116)),
              egg((.088, HY - .107, -.045), (.124, .102, .116)), egg((0, HY - .154, -.052), (.116, .074, .106)))
add = tresses(leopold, (0, HY, .02))


def head():
    nose = blend(.012, egg((0, HY - .070, -.198), (.042, .034, .036)), egg((0, HY - .040, -.172), (.019, .030, .016)))
    whole = blend(.026, blend(.012, SKULL, nose), limb([(0, HY - .32, .012), (0, HY - .16, .012)], [.084, .088]))
    whole = creased(whole, [((-.064, HY + .098, -.16), (.064, HY + .098, -.16), .009, -.0022), ((-.050, HY + .124, -.15), (.050, HY + .124, -.15), .009, -.0018)])
    leopold.add("head", SKIN, skin(whole, (-.28, HY - .37, -.26), (.28, HY + .21, .23), .0088, 1200), "skin",
                blushed(SKIN, WARM, [((s * .124, HY - .096, -.13), [.058, .042, .1], .60, 3) for s in (-1, 1)] + [((0, HY - .068, -.226), [.042, .036, .036], .72, 4)]))
    for s in (-1, 1):
        ear(leopold, SKIN, INNER, (.204, HY - .062, .006), 1.12, s)
    face = Face.on(SKULL, (0, HY - .026, 0))
    # Mild, and pleased you came up.
    Eyes(leopold, face, .074, .012, .036, .040, iris="#6B4A30", ink="#1C120E", lash="#4A3830", lashes=0, look=(.002, .001), lid=.90, big=1.05, pupil=.72, line=.0052)
    for s in (-1, 1):
        leopold.add("head", FOLD, face.line([(s * .044, -.034), (s * .068, -.041), (s * .096, -.036)], A([.0005, .0022, .0005]), .0004, 4), "skin")
        for a, b, c in (((.116, .006), (.128, .011), (.140, .010)), ((.116, -.004), (.127, -.006), (.138, -.012))):
            leopold.add("head", FOLD, face.line(A([a, b, c]) * [s, 1], A([.0006, .0022, .0006]), .0004, 4), "skin")
        # Thick white brows, higher in the middle.
        for du, dv, long, size, color in ((0, 0, .092, .031, WHITE), (.004, .013, .066, .022, WHITE_LIT)):
            pts = [spot(face, s * (.028 + du + long * t), .088 + dv + .017 * sin(pi * min(1, t * 1.25)) - .028 * t * t, .007 + .005 * sin(pi * t)) for t in np.linspace(0, 1, 6)]
            add(color, pts, size, .62, 2, 9, root=.60, tip=.12, belly=.4, groove=.05)
    # The smile under the moustache.
    t = np.linspace(-1, 1, 13)
    o = np.vstack([np.c_[.034 * t, np.full(13, -.140)], np.c_[.034 * t, -.140 - .027 * (1 - t * t)**.62][::-1][1:-1]])
    leopold.add("head", "#642723", face.inlay(o, .0016, .20, middle=tuple(o.mean(0))), "satin")
    leopold.add("head", "#CB6460", face.inlay(oval((0, -.160), .036, .013, 12), .0030, .3), "satin")
    leopold.add("head", "#C76F5C", face.line(np.c_[.036 * t, -.140 - .028 * (1 - t * t)**.62], A([.001] + [.0042] * 11 + [.001]), .0022, 6), "satin")
    # A moustache for two.
    for s in (-1, 1):
        for v, long, up, drop, size, out, color in ((-.098, .092, .010, .022, .027, .012, WHITE_DARK), (-.090, .120, .034, .026, .031, .020, WHITE), (-.080, .096, .022, .016, .025, .029, WHITE_LIT)):
            pts = [spot(face, s * (.002 + long * t), v - drop * sin(pi * min(1, t * 1.05)) + up * t**3, out * (.75 + .5 * sin(pi * t)) * (1 - .3 * t)) for t in np.linspace(0, 1, 7)]
            add(color, pts, size, .70, 2, 8, root=.50, tip=.06, belly=.45, groove=.07)


def spot(face, u, v, out):
    p, n = face.at(np.array([u]), np.array([v]))
    return p[0] + n[0] * out


def tufts():
    """White curls over the ears and round the back; nothing at all on top."""
    base = cut(.02, blend(.03, egg((0, HY - .012, .034), (.200, .104, .184)), egg((0, HY - .080, .070), (.176, .090, .130))), egg((0, HY - .02, -.215), (.24, .30, .215)))
    leopold.add("head", WHITE_DARK, skin(base, (-.24, HY - .20, -.10), (.24, HY + .14, .26), .0125, 200), "satin")
    k = 0
    for e, spots, size in ((.24, np.linspace(1.62, 2 * pi - 1.62, 8), .086), (-.16, np.linspace(1.92, 2 * pi - 1.92, 6), .090), (-.56, np.linspace(2.2, 2 * pi - 2.2, 4), .084)):
        for a in spots:
            o = A([sin(a) * cos(e), sin(e), -cos(a) * cos(e)])
            at = A([0, HY - .020, .030]) + o * A([.206, .176, .192])
            leopold.add("head", (WHITE, WHITE_LIT, WHITE)[k % 3], snail(at + o * size * .12, o, size, 1 if k % 2 else -1, k * 1.7, turns=1.3, steps=10, sides=5), "satin")
            k += 1
    for s in (-1, 1):  # The curls that stand out over each ear.
        for x, y, z, size, lean in ((.204, .066, -.052, .064, .5), (.222, .098, .010, .062, .9), (.232, .030, -.030, .058, .0)):
            o = unit(A([s, lean, -.35]))
            leopold.add("head", (WHITE_LIT, WHITE)[k % 2], snail(A([s * x, HY + y - .010, z]), o, size, s, k * 1.7, turns=1.4, steps=17, sides=8), "satin")
            k += 1
    # And one hair that is not giving up.
    leopold.add("head", WHITE, sweep(smooth_path(A([(.010, HY + .180, .000), (.014, HY + .200, -.004), (.030, HY + .206, -.014), (.042, HY + .196, -.022)]), 4), A(np.linspace(.0042, .0012, len(smooth_path(A([(0, 0, 0)] * 4) + A([[0], [1], [2], [3]]) * .01, 4)))), None, 5), "satin")


def shirt():
    top = keep(.004, BODY, lambda p: WAIST - .03 - p[:, 1], lambda p: p[:, 1] - 1.125)
    top = creased(top, [((s * .23, .95, .10), (s * .10, .91, .19), .016, .005) for s in (-1, 1)] + [((s * .27, .84, .08), (s * .15, .88, .20), .018, -.005) for s in (-1, 1)])
    leopold.add("torso", SHIRT_, skin(top, (-.34, .70, -.33), (.34, 1.16, .28), .0115, 360))
    collar(leopold, "torso", SHIRT_, BODY, .094, 1.142, fall=.058, point=.048, opening=.34, seam=SHIRT_LOW)
    front = look(BODY, (0, 1.0, 0))
    leopold.add("torso", SHIRT_LOW, front.line([(.0, .11), (.0, .06), (0, .02)], .0020, .0002, 4))
    leopold.add("torso", "#F3EAE0", front.dot(.012, .066, .0100, .004, .006, 10), "gloss")


def breeches():
    leopold.add("torso", OLIVE, dressed(seat_of(WHOLE, CUT), WHOLE, (-.38, CUT - .02, -.34), (.38, WAIST + .03, .30), .0110, 400))
    back = look(WHOLE, (0, .62, 0), yaw(pi))
    leopold.add("torso", OLIVE_DARK, back.line([(0, .09), (0, .0), (0, CUT + .01 - .62)], .0019, 0, 4))
    for s in (-1, 1):
        c = A([s * .125, .005])
        o = poly([c + [-.052, .040], c + [.052, .040], c + [.052, -.040], c + [-.052, -.040]], .012, 3)
        leopold.add("torso", OLIVE, back.inlay(o, .008, .10, (0, .6)))
        leopold.add("torso", OLIVE_THREAD, back.stitches(closed(c + (o - c) * .86), .0018, .32, .0195, .0085))
    ring, out = ring_on(grow(BODY, .013), (0, WAIST, 0), n=33)
    leopold.add("torso", OLIVE, loop(ring, .020, .0068, 7, unit(out)))


def apron():
    hang = Quick(blend(.05, BODY, WHOLE), (-.44, .06, -.40), (.44, 1.24, .36), .014)
    drape = Drape(hang, .022)
    ys = np.r_[np.linspace(.255, .700, 7), .745, .775, .805, .835, .900, 1.000]
    wide = np.interp(ys, [.255, .45, .72, .765, .82, .90, 1.01], [1.36, 1.55, 1.66, 1.56, .86, .60, .52])
    cols = 17
    u = np.linspace(-1, 1, cols)
    rows = []
    for y, w in zip(ys[::-1], wide[::-1]):
        a = u * w
        p = drape.at(a, y + (.010 * u**4 if y > .9 else 0))
        d = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1)
        if y < .70:
            full = drape.at(a, .70)
            r0 = np.linalg.norm(full[:, [0, 2]], axis=1)
            k = (.70 - y) / .445
            r = r0 - .030 * k + .013 * k**1.3 * np.cos(u * 10.5 + .7 * np.sin(u * 4))
            p = np.c_[d[:, 0] * r, np.full(cols, y) + .010 * k * np.cos(u * 6 + 1), d[:, 2] * r]
        rows.append(p)
    g = A(rows)
    n = unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))
    turned = (n * (g - [0, .6, 0])).sum() < 0
    side = -1 if turned else 1
    if turned:
        g = g[:, ::-1]
    leopold.add("torso", LINEN, cloth(g, .012))
    e, f = len(g) - 1, cols - 1
    edging(leopold, "torso", LINEN_DARK, g, [[(.7, 2), (.7, f - 2)], [(.7, 2), (e - .8, 1.2), (e - .8, f - 1.2), (.7, f - 2)]], .012, r=.0021)
    n = outward(g)
    row = g[e - 1] * .55 + g[e] * .45
    for k, w, color in ((.45, .0070, SAGE), (.72, .0028, SAGE)):
        row = g[e] * (1 - k) + g[e - 1] * k
        leopold.add("torso", color, sweep(row[1:-1] + n[e - 1, 1:-1] * .0092, w, .0016, 4, n[e - 1, 1:-1]))

    def patch(u0, u1, y0, y1, color, thread_, tilt=0.0, out=.0095, thick=.008, seams=None):
        """Something flat sewn onto the apron, between two turns (in shares of its width) and two heights."""
        grid = []
        for y in np.linspace(y1, y0, 4):
            line = []
            for q in np.linspace(u0, u1, 6):
                yy = y + tilt * (q - (u0 + u1) / 2)
                qq = q - tilt * .9 * (y - (y0 + y1) / 2)
                c = (qq * side + 1) / 2 * f
                j, t = int(c), c - int(c)
                col = g[:, j] * (1 - t) + g[:, j + 1] * t
                line.append([np.interp(-yy, -col[:, 1], col[:, m]) for m in (0, 1, 2)])
            grid.append(line)
        grid = A(grid) if side > 0 else A(grid)[:, ::-1]
        m = np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1))
        if (m * (grid * [1, 0, 1])).sum() < 0:
            grid = grid[:, ::-1]
        grid = grid + unit(grid * [1, 0, 1]) * out
        leopold.add("torso", color, cloth(grid, thick))
        edging(leopold, "torso", thread_, grid, seams or [[(.4, .5), (.4, 4.5), (2.6, 4.5), (2.6, .5), (.4, .5)]], thick, r=.0021)
        return grid
    patch(.10, .52, .420, .590, "#C9B892", LINEN_DARK, 0, seams=[[(.5, .3), (.5, 4.7)], [(.2, .4), (2.7, .4), (2.7, 4.6), (.2, 4.6)]])
    patch(-.56, -.26, .455, .575, SAGE, "#EFE4CB", .12)
    patch(-.30, -.10, .335, .420, PLUM, "#E9CFC0", -.10)
    patch(.40, .60, .300, .375, SAGE_LIT, SAGE_DARK, -.14)
    # The straps: plum, buttoned to the bib, crossed behind.
    corner = lambda s: g[1, 2 if s * side < 0 else f - 2]
    for s in (-1, 1):
        c = corner(s)
        band(leopold, "torso", PLUM, OVER, [c + [0, -.020, -.02], (s * .150, 1.055, -.13), (s * .150, 1.125, -.03), (s * .135, 1.110, .08), (s * .055, .985, .19), (s * -.050, .880, .24), (s * -.115, .775, .26)], .036, .008, PLUM_LIT, 3, .0017, .009)
        face = look(BODY, (0, 1.0, 0))
        leopold.add("torso", BRASS, face.dot(c[0], c[1] - 1.0 - .004, .0165, .034, .012, 14), "metal")
        band(leopold, "torso", LINEN, hang, [(s * .325, .752, -.01), (s * .290, .758, .12), (s * .16, .764, .22), (0, .766, .26)], .034, .0065, LINEN_DARK, 4, .0016, .015)
    hub = A([0, .766, .262])
    leopold.add("torso", LINEN, skin(egg(hub, (.026, .024, .020)), hub - .04, hub + .04, .008, 50))
    for s in (-1, 1):
        ear_ = smooth_path(A([hub, hub + [s * .050, .034, .018], hub + [s * .108, .036, .010], hub + [s * .112, -.006, .012], hub + [s * .056, -.018, .020], hub]), 4)
        leopold.add("torso", LINEN, sweep(ear_, .0175, .005, 6, np.tile(unit(A([s * .2, .1, 1.])), (len(ear_), 1))))
        tail = smooth_path(A([hub, hub + [s * .030, -.050, .020], hub + [s * .050, -.110, .012], hub + [s * .044, -.170, .016]]), 4)
        leopold.add("torso", LINEN, sweep(tail, .0175, .005, 6, np.tile(unit(A([s * .3, .1, 1.])), (len(tail), 1))))


def towels():
    part = "torso__Towels"
    rng = np.random.default_rng(4)
    y = STACK[1]
    nap = lambda p, n: .95 + .05 * np.sin(p[:, 0] * 210) * np.sin(p[:, 2] * 190 + p[:, 1] * 160)
    kinds = ((LINEN, SAGE), (SAGE, WOOL), (WOOL, PLUM), (SAGE_LIT, SAGE_DARK))
    for i, (color, stripe) in enumerate(kinds):
        half = A([.124 - .003 * (i % 2), .0245, .083 + .002 * (i % 2)])
        c = A([rng.uniform(-.006, .006), y + half[1], STACK[2] + rng.uniform(-.004, .004)])
        rot = yaw((.05, -.06, .035, -.03)[i])
        fold = half[1] * .5
        # Folded twice: two soft layers, closed in front like a roll, open at the ends.
        two = blend(.003, *[block(c + rot @ A([0, s * fold, 0]), (half[0], fold + .0012, half[2]), .0110, rot) for s in (-1, 1)])
        two = creased(two, [(c + rot @ A([-half[0] * .8, half[1], -.02]), c + rot @ A([half[0] * .8, half[1], -.02]), .03, .002)])
        leopold.add(part, color, skin(two, c - half - .02, c + half + .02, .0085, 210), "cloth", nap)
        for x, w in ((-.082, .0085), (-.064, .0032), (.082, .0085), (.064, .0032)):
            for s in (-1, 1):  # Woven stripes over the front of each layer.
                a = np.linspace(-pi / 2, pi / 2, 5)
                r = .0110
                q = [(x, s * fold - sin(b) * -(fold - r) + sin(b) * (r + .0016), -half[2] + r - cos(b) * (r + .0022)) for b in a]
                q = [(x, s * fold - fold + .0, -half[2] + .030)] + q if s < 0 else q + [(x, half[1] + .0022, -.02), (x, half[1] + .0022, .05)]
                leopold.add(part, stripe, sweep(A(q) @ rot.T + c, w, .0012, 4, rot @ X * 0 + unit(np.gradient(A(q), axis=0) @ A([[0, 0, 0], [0, 0, 1], [0, -1, 0]]).T) @ rot.T))
        y += half[1] * 2 - .001
    # The one too many: laid over the top, half unfolded, hanging down one side.
    prof = smooth_path(A([(-.085, .010, 0), (-.040, .020, 0), (.030, .014, 0), (.095, .012, 0), (.134, -.006, 0), (.150, -.050, 0), (.146, -.100, 0), (.158, -.142, 0)]), 2)
    v = np.linspace(-1, 1, 11)
    g = []
    for j, (x, h, _) in enumerate(prof):
        t = j / (len(prof) - 1)
        wave = np.cos(v * 5.5 + .8) * .010 * t**1.6
        g.append(np.c_[x + wave * (x > .12) + .014 * t * v, h + .006 * np.cos(v * 3 + t * 4) * (1 - t) + .008 * v * t**2 + wave * (x <= .12) * .5, v * (.070 + .010 * t) + .008 * np.sin(t * 5)])
    g = A(g) + [STACK[0], y + .004, STACK[2]]
    m = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
    if m[2, 5, 1] < 0:
        g = g[:, ::-1]
        m = -m[:, ::-1]
    leopold.add(part, WOOL, cloth(g, .015), "cloth", nap)
    m = unit(m)
    e = len(g) - 1
    for back_, w, color in ((2, .0085, PLUM), (3, .0030, PLUM)):
        leopold.add(part, color, sweep(g[e - back_] + m[e - back_] * .0085, w, .0012, 4, m[e - back_]))
    for q in np.linspace(.3, 9.7, 8):  # Its fringe.
        i, fr = int(q), q - int(q)
        p = g[e, i] * (1 - fr) + g[e, i + 1] * fr
        leopold.add(part, WOOL, sweep(A([p + [0, .006, 0], p - [0, .010, 0], p + [.002, -.026, rng.uniform(-.004, .004)]]), A([.0045, .0040, .0052]), None, 4))


def arm(s):
    part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
    a, b, w = A([.232, 1.004, .004]), A([.374, .812, -.080]), A([.176, .718, -.330])
    sleeve = creased(limb(A([a + [-.03, .012, 0], a + (b - a) * .45, a + (b - a) * .90]) * k, [.090, .100, .094]), [
        ((a + [-.02, -.08, -.06]) * k, (a + [.09, .02, -.10]) * k, .016, .008), ((a + [.03, -.12, -.06]) * k, (a + [.15, -.03, -.09]) * k, .015, -.008), ((a + [.02, -.09, .07]) * k, (a + [.13, .01, .09]) * k, .018, .008)])
    lo, hi = A([.07, .72, -.20]), A([.52, 1.13, .16])
    if s < 0:
        lo[0], hi[0] = -.52, -.07
    leopold.add(part, SHIRT_, skin(sleeve, lo, hi, .0110, 320))
    way = unit(unit(b - a) + unit(w - b) * .25) * k
    cuffed(leopold, part, SHIRT_, (a + (b - a) * .92) * k, way, .096, .060, .015, wobble=.0030, seed=3 + s, sides=15)
    cuffed(leopold, part, SHIRT_, (a + (b - a) * 1.07 + [-.010, 0, -.014]) * k, unit(unit(b - a) + unit(w - b) * .5) * k, .084, .034, .012, wobble=.0022, seed=8 + s, sides=13)
    # The hand is a tray: palm up under the pile, thumb along its side.
    fist = moved(hand(1.42, (.16, .18, .22, .28), .15, .06, s, 1.20), w * k, aim((-.62 * s, .02, -.62), (-.10 * s, 1, -.05), s))
    bare = blend(.028, limb(A([a + (b - a) * .88, b + [-.004, -.006, -.016], b + (w - b) * .50, w]) * k, [.070, .076, .062, .043]), fist)
    lo, hi = A([-.02, .60, -.54]), A([.50, .92, .06])
    if s < 0:
        lo[0], hi[0] = -.50, .02
    leopold.add(part, SKIN, skin(bare, lo, hi, .0070, 640), "skin", blushed(SKIN, WARM, [((s * .400, .800, -.02), [.040, .035, .04], .25, 2)]))


def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    solid = split(WHOLE, CUT, HEM - .01, s)
    lo, hi = sorted((-s * .022, s * .335))
    leopold.add(part, OLIVE, dressed(solid, grow(WHOLE, -.0010), (lo, HEM - .03, -.27), (hi, CUT + .06, .27), .0105, 380))
    plain = look(WHOLE, (s * .150, .30, 0), yaw(-s * .9))
    leopold.add(part, OLIVE_THREAD, plain.stitches([(0, .17), (0, .05), (0, -.05), (0, -.14)], .0019, .34, .0195, .0008))
    cuffed(leopold, part, OLIVE, (s * .166, HEM + .014, .002), Y, .112, .044, .012, sides=14, wobble=.0022, seed=5 + s)
    # Plaid slippers with a fleece lining. The toes point a little out.
    x = s * .166
    turned = yaw(-s * .13)
    put = lambda q: A(q) @ turned.T + [x, 0, 0]
    toe = keep(.010, blend(.03, moved(egg((0, .048, -.070), (.078, .056, .112)), A([x, 0, 0]), turned), moved(egg((0, .052, .034), (.070, .056, .084)), A([x, 0, 0]), turned)), lambda p: .020 - p[:, 1])
    slip = Quick(toe, (x - .14, -.02, -.23), (x + .14, .15, .16), .010)
    leopold.add(part, PLUM, skin(toe, (x - .13, .005, -.22), (x + .13, .13, .15), .0095, 380))
    a = np.linspace(0, 2 * pi, 25)[:-1]
    oval_ = np.c_[.0845 * np.sign(np.cos(a)) * np.abs(np.cos(a))**.86 * (1 - .07 * np.sin(a)), 0 * a, -.036 + .160 * np.sin(a)]
    rings = [put((oval_ - [0, 0, -.036]) * [k, 1, k] + [0, y, -.036]) for y, k in ((.0, .10), (.0, .94), (.005, 1.0), (.018, 1.0), (.025, .94), (.026, .60))]
    leopold.add(part, "#5A3B33", sheet(A(rings), True, out=(x, .013, -.03)), "satin")
    leopold.add(part, WOOL, skin(blend(.012, *[ball(put([[.070 * cos(t), .098 + .006 * sin(3 * t), .022 + .074 * sin(t)]])[0], .024) for t in np.linspace(0, 2 * pi, 12)[:-1]]), (x - .13, .05, -.12), (x + .13, .15, .15), .0115, 260))
    leopold.add(part, WOOL, skin(limb([(x, .07, .018), (x, .17, .010)], [.058, .060]), (x - .08, .0, -.08), (x + .08, .25, .10), .014, 80))
    over = lambda pts: lay(slip, put(pts), .0032, 5)
    for u, w, color in ((-.030, .0060, "#D9A9BF"), (-.020, .0020, PLUM_LIT), (.026, .0060, PLUM_DARK), (.036, .0020, PLUM_LIT)):
        q, n = over([(u * (1 - .25 * t), .12, -.040 - .130 * t) for t in np.linspace(0, 1, 6)])
        leopold.add(part, color, sweep(q, w, .0010, 4, n))
    for z, w, color in ((-.082, .0060, PLUM_DARK), (-.094, .0020, PLUM_LIT), (-.130, .0060, PLUM_DARK), (-.142, .0020, PLUM_LIT)):
        q, n = over([(.10 * sin(t), .040 + .09 * cos(t), z) for t in np.linspace(-1.3, 1.3, 7)])
        leopold.add(part, color, sweep(q, w, .0011, 4, n))


head()
tufts()
shirt()
breeches()
apron()
towels()
for one in (-1, 1):
    arm(one)
    leg(one)
leopold.write()
