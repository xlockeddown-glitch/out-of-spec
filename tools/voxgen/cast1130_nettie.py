"""Nettie Larkspur, keeper of the Try-Out Corner: silver curls, big round glasses, a tape round her neck and a brush with blue paint."""
from cast474_kit import *

SKIN, WARM, LIP, INNER = "#8C5638", "#B0402F", "#7C3434", "#63382A"
HAIR, HAIR_LIT, HAIR_DEEP = "#C9CBD3", "#E6E6EA", "#9A9DAB"
CREAM, CREAM_DARK, TEAL, TEAL_DARK, MINT = "#FFEDBD", "#CDAE78", "#2F8F8C", "#1F6466", "#8CCFC0"
OCHRE, OCHRE_DARK, CORAL = "#E9A83A", "#B4752A", "#E4694F"
GOLD, WOOD, WOOD_LIT, STEEL, BLUE = "#FFC653", "#935448", "#C98A55", "#AEB4BC", "#3E7BE0"
PLUM, PLUM_DARK, PLUM_THREAD = "#4A5578", "#2F3752", "#8C97B9"
H, T, PENCIL, BRUSH = "head", "torso", "head__Pencil", "arm_l__PaintBrush"
FORE, GRIP = A([.268, .722, -.030]), A([-.300, .842, -.262])

nettie = Person("nettie", {T: (0, .440, 0), H: (0, .965, 0), "arm_l": (-.170, .862, 0), "arm_r": (.170, .862, 0), "fore_r": FORE,
                           "leg_l": (-.100, .440, 0), "leg_r": (.100, .440, 0), PENCIL: (.205, 1.235, 0), BRUSH: GRIP})
add = nettie.add

# Slight and straight-backed, with a small soft middle.
BODY = blend(.05, trunk([(.33, .085, .08, .012), (.37, .150, .128, .006), (.43, .204, .168, -.002), (.52, .212, .178, -.008), (.60, .196, .168, -.010), (.69, .182, .156, -.008),
                         (.79, .178, .148, -.004), (.87, .158, .128, .002), (.935, .110, .094, .006), (.99, .074, .074, .008)], 2.12), limb([(-.120, .856, .004), (.120, .856, .004)], [.068, .068]))
BODY = Quick(BODY, (-.36, .30, -.32), (.36, 1.06, .30))
WAIST, CUT, HEM = .640, .415, .170
WHOLE = Quick(trousers(BODY, ([(.092, .53, .000), (.106, .43, -.004), (.124, .300, -.008), (.128, .180, .002)], [.110, .112, .101, .102]), WAIST, .06, .013, [
    ((.06, .235, -.11), (.24, .250, -.09), .016, -.010), ((.08, .205, -.12), (.26, .215, -.05), .013, .009), ((.06, .25, .09), (.24, .235, .09), .016, -.010)]), (-.38, .10, -.34), (.38, .74, .32))
OVER = Quick(blend(.03, BODY, *[limb([(s * .140, .870, .004), (s * .222, .800, .000)], [.074, .080]) for s in (-1, 1)]), (-.36, .55, -.32), (.36, 1.06, .30))
SKULL = blend(.088, egg((0, 1.205, .012), (.194, .180, .176)), egg((-.088, 1.100, -.056), (.108, .094, .112)),
              egg((.088, 1.100, -.056), (.108, .094, .112)), egg((0, 1.050, -.062), (.108, .066, .100)))


def head():
    nose = blend(.012, egg((0, 1.128, -.204), (.036, .026, .028)), egg((0, 1.152, -.182), (.018, .028, .018)))
    whole = blend(.028, blend(.012, SKULL, nose), limb([(0, .92, .010), (0, 1.04, .010)], [.080, .084]))
    add(H, SKIN, skin(whole, (-.28, .88, -.27), (.28, 1.41, .23), .0088, 1370), "skin",
        blushed(SKIN, WARM, [((.132, 1.098, -.14), [.056, .042, .1], .62, 3), ((0, 1.128, -.234), [.034, .026, .034], .45, 4)]))
    for s in (-1, 1):
        ear(nettie, SKIN, INNER, (.206, 1.128, -.008), 1.0, s)
        add(H, MINT, skin(egg((s * .222, 1.062, -.020), (.019, .024, .019)), (s * .222 - .03, 1.03, -.05), (s * .222 + .03, 1.10, .01), .007, 90), "satin")
    face = Face.on(SKULL, (0, 1.165, 0))
    Eyes(nettie, face, .079, .012, .045, .052, iris="#4E7A52", ink="#1E1318", lash=HAIR_DEEP, look=(.004, .002), lashes=3, lid=.95, tilt=.10, big=1.04, pupil=.72, smile=.12, line=.0064)
    for s in (-1, 1):
        brow(nettie, face, HAIR_LIT, [(s * .030, .098), (s * .066, .112), (s * .104, .110), (s * .138, .092)], .0140, lift=.005)
    grin(nettie, face, (.002, -.084), .062, .015, .040, .50, LIP, "#4A1524", "#E0606A", .010)
    # Laughing lines beside each eye.
    for s in (-1, 1):
        for v, rise in ((.022, .014), (.002, .002)):
            add(H, INNER, face.line([(s * .137, v), (s * .152, v + rise)], .0024, .002, 5), "skin")
    glasses(face)


def glasses(face):
    """Large round lenses in a coral frame, a little low on her nose."""
    inner = []
    a = np.linspace(0, 2 * pi, 33)[:-1]
    for s in (-1, 1):
        c = A([s * .081, 1.160, -.208])
        rot = yaw(-s * .26) @ pitch(.06)
        ring = c + np.c_[.066 * np.cos(a), .064 * np.sin(a), 0 * a] @ rot.T
        add(H, CORAL, loop(np.vstack([ring, ring[:1]]), .0076, sides=7, normal=rot @ Z), "satin")
        inner.append(c + rot @ A([-s * .064, .012, 0]))
        hinge = c + rot @ A([s * .066, .010, 0])
        add(H, CORAL, sweep(smooth_path(A([hinge, hinge + [s * .020, .004, .016], [s * .214, 1.178, -.085], [s * .222, 1.176, .000], [s * .214, 1.146, .035]]), 4), .0060, None, 6), "satin")
        # The light in the glass.
        for u, w in ((-.026, .0042), (-.013, .0020)):
            add(H, "#FFFFFF", sweep(c + A([(u - .010, .018, -.005), (u + .014, .044, -.003)]) @ rot.T, w, .0008, 4, rot @ -Z), "gloss")
    add(H, CORAL, sweep(smooth_path(A([inner[0], [0, 1.184, -.226], inner[1]]), 5), .0068, None, 6), "satin")


def hair():
    cap = cut(.022, blend(.05, egg((0, 1.246, .030), (.212, .176, .196)), egg((0, 1.150, .066), (.192, .130, .145))), egg((0, 1.125, -.220), (.190, .205, .220)))
    add(H, HAIR_DEEP, skin(cap, (-.25, .98, -.20), (.25, 1.44, .25), .0125, 260), "satin")
    # A round cloud of short curls, the largest on top.
    rng = np.random.default_rng(1130)
    mid, n = A([0, 1.235, .040]), 74
    for i in range(n):
        y = 1 - 1.52 * (i + .5) / n
        a = i * 2.39996
        o = A([cos(a) * np.sqrt(1 - y * y), y, sin(a) * np.sqrt(1 - y * y)])
        at = mid + o * A([.205, .180, .190])
        if at[2] < -.095 and at[1] < 1.305 or abs(at[0]) > .165 and at[2] < .030 and at[1] < 1.215:
            continue
        add(H, (HAIR, HAIR_LIT, HAIR, HAIR_LIT, HAIR_DEEP)[i % 5], snail(at, unit(o + A([0, .1, 0])), .060 + .010 * rng.random() + .010 * max(0, y), (-1)**i, i * 1.3, 1.3, 10, 5), "satin")
    # Three curls fall over her brow.
    for x, yy, s in ((-.085, 1.318, 1), (-.010, 1.334, -1), (.072, 1.322, 1)):
        add(H, HAIR_LIT, snail((x, yy, -.178), (x, .15, -1), .050, s, .4 + x * 9, 1.3, 12, 6), "satin")
    # And the pencil that she is always looking for.
    way = unit(A([.10, .36, -.93]))
    at = A([.226, 1.222, -.030])
    add(PENCIL, GOLD, sweep([at - way * .100, at + way * .078], .0125, sides=6), "satin")
    add(PENCIL, CORAL, sweep([at - way * .128, at - way * .100], .0135, sides=8), "satin")
    add(PENCIL, CREAM, sweep([at + way * .078, at + way * .112], A([.0125, .0040]), sides=6), "satin")
    add(PENCIL, PLUM_DARK, sweep([at + way * .108, at + way * .122], A([.0048, .0012]), sides=6), "satin")


def shirt():
    top = keep(.004, BODY, lambda p: WAIST - .03 - p[:, 1])
    top = creased(top, [((s * .20, .80, .09), (s * .08, .76, .17), .015, .005) for s in (-1, 1)] + [((s * .24, .71, .07), (s * .13, .74, .18), .017, -.005) for s in (-1, 1)])
    add(T, TEAL, skin(top, (-.30, .60, -.27), (.30, 1.01, .24), .0115, 480))
    back = look(BODY, (0, .80, 0), yaw(pi))
    add(T, TEAL_DARK, back.line([(-.16, .052), (-.07, .040), (.07, .040), (.16, .052)], .0018, 0, 4))
    add(T, MINT, back.stitches(smooth_path(A([(-.16, .042, 0), (-.07, .030, 0), (.07, .030, 0), (.16, .042, 0)]), 3)[:, :2], .0017, .34, .025, .0008))


def breeches():
    add(T, PLUM, dressed(seat_of(WHOLE, CUT), WHOLE, (-.34, CUT - .02, -.30), (.34, WAIST + .03, .28), .0105, 460))
    back = look(WHOLE, (0, .53, 0), yaw(pi))
    add(T, PLUM_DARK, back.line([(0, .08), (0, CUT + .01 - .53)], .0019, 0, 4))
    ring, out = ring_on(grow(BODY, .013), (0, WAIST, 0), n=31)
    add(T, PLUM, loop(ring, .020, .0068, 8, unit(out)))


def apron():
    hang = Quick(blend(.05, BODY, WHOLE), (-.38, .10, -.36), (.38, 1.06, .34), .014)
    drape = Drape(hang, .024)
    ys = np.r_[np.linspace(.270, .600, 9), .640, .665, .690, .715, .765, .845]
    wide = np.interp(ys, [.27, .40, .62, .655, .705, .77, .85], [1.52, 1.62, 1.70, 1.62, .90, .68, .64])
    cols = 23
    u = np.linspace(-1, 1, cols)
    rows = []
    for y, w in zip(ys[::-1], wide[::-1]):
        a = u * w
        p = drape.at(a, y + (.012 * u**4 if y > .8 else 0))
        if y < .60:  # Below the belly it hangs, and the hem waves.
            d = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1)
            full = drape.at(a, .60)
            r0, r1 = np.linalg.norm(full[:, [0, 2]], axis=1), np.linalg.norm(p[:, [0, 2]], axis=1)
            k = (.60 - y) / .33
            r = np.maximum(np.minimum(r1, r0 - .012) + .012 * k, r0 - .030 * k) + .013 * k**1.3 * np.cos(u * 10.5 + .7 * np.sin(u * 4))
            p = np.c_[d[:, 0] * r, np.full(cols, y) + .010 * k * np.cos(u * 6 + 1), d[:, 2] * r]
        rows.append(p)
    g = A(rows)
    n = unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))
    if (n * (g - [0, .5, 0])).sum() < 0:
        g = g[:, ::-1]
    add(T, OCHRE, cloth(g, .012))
    e, f = len(g) - 1, cols - 1
    edging(nettie, T, OCHRE_DARK, g, [[(.7, 2), (.7, f - 2)], [(.7, 2), (e - .8, 1.2), (e - .8, f - 1.2), (.7, f - 2)]], .012)
    # Two deep pockets with the tools of the day, and a small one on the bib.
    hang_at = look(hang, (0, .775, 0))
    o = poly([(-.070, .030), (-.066, -.036), (0, -.046), (.066, -.036), (.070, .030)], .014, 3)
    add(T, OCHRE, hang_at.inlay(o, .034, .12, (0, .55), bulge=.003))
    add(T, OCHRE_DARK, hang_at.stitches(closed(o * .88), .0018, .32, .023, .0355))
    for x, c, tall in ((-.034, CORAL, .066), (-.012, STEEL, .082), (.030, MINT, .060)):
        add(T, c, hang_at.line([(x, .020), (x + .002, tall)], .0085, .036, 7), "satin")
    low = look(hang, (0, .520, 0))
    for s in (-1, 1):
        o = poly([(s * .020, .050), (s * .022, -.050), (s * .075, -.062), (s * .128, -.046), (s * .126, .050)][::s], .014, 3)
        mid = o.mean(0)
        add(T, OCHRE_DARK, low.inlay(o, .040, .12, (0, .55), bulge=.004))
        add(T, CREAM, low.stitches(closed(mid + (o - mid) * .88), .0018, .32, .023, .0415))
    for s in (-1, 1):
        band(nettie, T, OCHRE, OVER, [(s * .094, .830, -.18), (s * .108, .885, -.11), (s * .100, .935, -.03), (s * .090, .940, .05), (s * .056, .932, .10), (0, .926, .11)], .032, .007, OCHRE_DARK, 2, .0016, .010)
        band(nettie, T, OCHRE, hang, [(s * .215, .648, -.01), (s * .190, .655, .09), (s * .105, .662, .155), (0, .664, .175)], .036, .0065, OCHRE_DARK, 2, .0016, .016)
    # Tied behind in a big bow with berry ends.
    hub = A([0, .666, .190])
    add(T, OCHRE, skin(egg(hub, (.030, .028, .022)), hub - .045, hub + .045, .008, 140))
    for s in (-1, 1):
        q = smooth_path(A([hub, hub + [s * .058, .046, .020], hub + [s * .130, .050, .010], hub + [s * .134, -.010, .012], hub + [s * .064, -.022, .022], hub]), 3)
        add(T, OCHRE, sweep(q, .024, .006, 7, np.tile(unit(A([s * .2, .1, 1.])), (len(q), 1))))
        q = smooth_path(A([hub, hub + [s * .036, -.056, .026], hub + [s * .060, -.124, .020], hub + [s * .052, -.190, .026]]), 3)
        add(T, OCHRE, sweep(q, .021, .006, 7, np.tile(unit(A([s * .3, .1, 1.])), (len(q), 1))))
        add(T, CORAL, sweep(q[-3:] + [0, -.002, 0], .023, .0085, 7, np.tile(unit(A([s * .3, .1, 1.])), (3, 1))))


def tape():
    """Her measuring tape, round the neck with both ends in front."""
    for s in (-1, 1):
        band(nettie, T, CREAM, OVER, [(0, .945, .11), (s * .058, .948, .09), (s * .098, .946, .03), (s * .104, .925, -.06), (s * .088, .860, -.17), (s * .084, .760 if s > 0 else .70, -.20)], .030, .008, None, 3, .0016, .040)
    face = look(OVER, (0, .80, 0))
    for s, low in ((-1, .70), (1, .76)):
        for i, y in enumerate(np.arange(low + .012, .868, .018)):
            w = .012 if i % 3 == 0 else .007
            x = s * .074
            add(T, CORAL if i % 3 == 0 else PLUM_DARK, face.line([(x + .013, y - .80), (x + .013 - w, y - .80)], .0024, .0590, 4))


def arms():
    a, e = A([.170, .852, .004]), FORE
    # Both sleeves are rolled above the elbow.
    for s, b in ((1, e), (-1, A([-.280, .712, -.020]))):
        part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
        b = b * k
        sleeve = creased(limb(A([a + [-.03, .012, 0], a + (b - a) * .45, a + (b - a) * .88]) * k, [.076, .084, .078]), [
            ((a + [-.02, -.07, -.06]) * k, (a + [.08, .02, -.09]) * k, .015, .008), ((a + [.03, -.10, -.06]) * k, (a + [.13, -.01, -.08]) * k, .014, -.008)])
        lo, hi = sorted((s * .05, s * .46))
        add(part, TEAL, skin(sleeve, (lo, .62, -.14), (hi, .98, .14), .0110, 400))
        way = unit(b - a) * k
        cuffed(nettie, part, TEAL, (a + (b - a) * .88) * k, way, .080, .056, .015, wobble=.0034, seed=3 + s, sides=18)
        cuffed(nettie, part, MINT, (a + (b - a) * 1.03) * k, way, .071, .024, .011, wobble=.0022, seed=8 + s, sides=16)
        add(part, SKIN, skin(egg(b * k, (.062, .062, .062)), b * k - .08, b * k + .08, .010, 260), "skin")
    w = A([.216, .838, -.232])
    fist = moved(hand(1.42, (.30, .24, .26, .34), .25, .13, 1, 1.24), w, aim((-.10, -.02, -1), (0, -1, 0), 1))
    add("fore_r", SKIN, skin(blend(.028, limb([e, e + (w - e) * .4, w], [.063, .058, .043]), fist), (.10, .60, -.50), (.46, .96, .08), .0066, 820), "skin", blushed(SKIN, WARM, [(e, [.04, .04, .05], .25, 2)]))
    b, w = A([-.280, .712, -.020]), GRIP + A([-.004, -.050, .040])
    up = unit(A([-.30, 1, -.10]))
    turned = aim(unit(A([1, .15, -.35])), unit(A([.2, 0, 1])), -1)
    fist = moved(hand(1.36, (1.05, 1.05, 1.08, 1.10), .85, .02, -1, 1.22), GRIP + A([-.035, -.016, -.022]), turned)
    add("arm_l", SKIN, skin(blend(.028, limb([b, b + (w - b) * .45, w, GRIP + [-.030, -.02, .004]], [.062, .057, .043, .038]), fist), (-.50, .60, -.42), (-.16, .98, .08), .0066, 800), "skin")
    # A fine brush with blue paint on it.
    side = unit(np.cross(up, Z))
    add(BRUSH, WOOD_LIT, sweep([GRIP - up * .135, GRIP - up * .060, GRIP + up * .060, GRIP + up * .110], A([.0060, .0125, .0140, .0095]), sides=10, normal=side), "satin")
    add(BRUSH, STEEL, sweep([GRIP + up * .106, GRIP + up * .146], .0125, sides=10, normal=side), "metal")
    add(BRUSH, CREAM, sweep([GRIP + up * .144, GRIP + up * .164], A([.0125, .0155]), sides=10, normal=side), "satin")
    add(BRUSH, BLUE, sweep([GRIP + up * .160, GRIP + up * .180, GRIP + up * .200, GRIP + up * .224], A([.0160, .0178, .0125, .0020]), sides=10, normal=side), "satin")


def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    lo, hi = sorted((-s * .022, s * .33))
    add(part, PLUM, dressed(split(WHOLE, CUT, HEM - .01, s), grow(WHOLE, -.001), (lo, HEM - .03, -.27), (hi, CUT + .06, .27), .0105, 350))
    cuffed(nettie, part, PLUM, (s * .130, HEM + .012, .002), Y, .104, .046, .012, sides=16, wobble=.0022, seed=5 + s)
    boot(nettie, part, s * .130, s, 1.02, 1.12, .18, CORAL, PLUM_DARK, CREAM_DARK, GOLD, IRON, .14, tris=340)


head()
hair()
shirt()
breeches()
apron()
tape()
arms()
for one in (-1, 1):
    leg(one)
nettie.write()
