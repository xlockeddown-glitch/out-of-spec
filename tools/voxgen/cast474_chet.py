"""Chet: runs crates to the last door, give or take. All elbows and confidence: a great ginger swoop of hair, a moustache
that arrives first, a neon vest, one hand on his hip and one thumb up."""
from cast474_kit import *

SKIN, WARM, INNER, STUBBLE = "#E09B72", "#D35F42", "#AC6243", "#B0714F"
HAIR, HAIR_LIT, HAIR_DARK = "#A9521B", "#CB6E28", "#74330F"
TEE, TEE_DARK, JEANS, JEANS_DARK, JEANS_THREAD = "#DE6A17", "#9E4209", "#40557C", "#273552", "#D29A54"
NEON, NEON_DARK, SILVER, SILVER_DARK, SNAP = "#B4DC1E", "#7D9C12", "#DCE0DA", "#A9B0AE", "#3C4048"
BRASS, LEATHER, LEATHER_DARK = "#CC9730", "#6B4028", "#432516"

chet = Person("chet", {"torso": (0, .500, 0), "head": (0, 1.130, 0), "arm_l": (-.172, 1.006, 0), "arm_r": (.172, 1.006, 0),
                       "leg_l": (-.096, 0, 0), "leg_r": (.096, 0, 0), "torso__NeonVest": (0, .500, 0)})

BODY = blend(.04, trunk([(.40, .08, .08, .010), (.44, .135, .112, .010), (.51, .160, .132, .010), (.58, .158, .128, .006), (.66, .144, .116, .002), (.76, .148, .118, .000), (.88, .172, .126, .002),
                         (.98, .166, .108, .008), (1.04, .112, .086, .010), (1.10, .062, .062, .006)], 2.15), limb([(-.140, 1.000, .006), (.140, 1.000, .006)], [.062, .062]))
BODY = Quick(BODY, (-.28, .36, -.24), (.28, 1.16, .24), .010)
WAIST, CUT, HEM = .628, .470, .190
LEG = ([(.084, .56, .004), (.098, .47, -.002), (.114, .335, -.012), (.120, .200, .002)], [.088, .094, .083, .088])
WHOLE = Quick(trousers(BODY, LEG, WAIST, .05, .009, [
    ((.03, .475, -.10), (.15, .505, -.11), .013, -.007), ((.05, .435, -.11), (.18, .445, -.08), .013, .007), ((.04, .265, -.10), (.19, .280, -.08), .013, -.010),
    ((.06, .238, -.11), (.22, .246, -.05), .012, .008), ((.21, .32, -.04), (.17, .270, -.10), .012, .008), ((.04, .28, .08), (.19, .265, .08), .014, -.010),
    ((.05, .45, .10), (.17, .47, .08), .014, -.007)]), (-.28, .10, -.24), (.28, .78, .24), .010)
# The vest hangs loose of him: its own body, wider toward the hem.
LOOSE = Quick(blend(.045, trunk([(.54, .178, .150, .004), (.60, .182, .152, .003), (.68, .178, .146, .002), (.78, .176, .142, .001), (.88, .188, .146, .002), (.98, .182, .126, .008), (1.045, .128, .104, .010), (1.12, .086, .086, .008)], 2.2),
                    limb([(-.140, 1.004, .006), (.140, 1.004, .006)], [.084, .084])), (-.32, .48, -.27), (.32, 1.18, .27), .010)
VEST_LOW = .612

SKULL = blend(.09, egg((0, 1.396, .012), (.166, .172, .164)), egg((-.066, 1.256, -.050), (.100, .090, .104)),
              egg((.066, 1.256, -.050), (.100, .090, .104)), egg((0, 1.196, -.078), (.084, .056, .074)))
MID = (0, 1.396, .02)
add = tresses(chet, MID)
sweep_up = tresses(chet, (.016, 1.622, -.085))  # The swoop has a middle of its own.


def gap(y):
    """Half the way between the vest's two front edges."""
    return np.interp(y, [.60, .66, .84, .96, 1.04, 1.10], [.080, .060, .058, .066, .078, .085])


def spot(face, u, v, lift):
    p, n = face.at(u, v)
    return p[0] + n[0] * lift


def head():
    nose = blend(.014, egg((0, 1.318, -.236), (.046, .043, .056)), egg((0, 1.362, -.186), (.022, .052, .030), pitch(.30)), *[egg((s * .034, 1.308, -.204), (.021, .020, .025)) for s in (-1, 1)])
    whole = blend(.022, blend(.012, SKULL, nose), limb([(0, 1.05, .010), (0, 1.22, .004)], [.058, .061]))
    whole = creased(whole, [((s * .066, 1.306, -.19), (s * .104, 1.250, -.16), .011, -.0040) for s in (-1, 1)] + [((-.016, 1.178, -.15), (.016, 1.178, -.15), .010, -.003)])
    warm = blushed(SKIN, WARM, [((.106, 1.300, -.13), [.050, .036, .1], .50, 3), ((0, 1.314, -.276), [.044, .040, .046], .50, 4)])
    beard = A(hex_rgb(STUBBLE)) / 255

    def tint(p, n):
        c = warm(p, n)
        k = .55 * np.interp(p[:, 1], [1.13, 1.17, 1.225, 1.265], [0, 1, 1, 0]) * np.interp(p[:, 2], [-.10, .03], [1, 0])
        return c + (beard - c) * k[:, None]
    chet.add("head", SKIN, skin(whole, (-.22, 1.01, -.32), (.22, 1.59, .21), .0088, 1750), "skin", tint)
    for s in (-1, 1):
        ear(chet, SKIN, INNER, (.184, 1.340, .010), 1.22, s)
    face = Face.on(SKULL, (0, 1.370, 0))
    # Half shut, entirely sure of himself.
    Eyes(chet, face, .072, .016, .038, .040, iris="#7A4A22", ink="#24150D", lash="#4A2413", lashes=0, look=(.004, .001), lid=.66, big=1.05, pupil=.60, line=.0066, smile=.30)
    for s in (-1, 1):
        chet.add("head", "#B26A48", face.line([(s * .040, -.024), (s * .070, -.032), (s * .104, -.020)], A([.0006, .0028, .0006]), .0004, 4), "skin")
        for b, c in ((.030, .034), (.016, .010)):
            chet.add("head", "#B26A48", face.line([(s * .120, b - .002), (s * .132, (b + c) / 2), (s * .144, c)], A([.0006, .0024, .0006]), .0004, 4), "skin")
        for u, v, r in ((.092, -.050, .0046), (.112, -.040, .0040), (.110, -.064, .0042), (.130, -.054, .0036)):
            chet.add("head", "#B8653C", face.dot(s * u, v, r, .0012, sides=7), "skin")
    brow(chet, face, HAIR_DARK, [(.026, .062), (.056, .074), (.094, .076), (.126, .056)], .0135, lift=.007)
    brow(chet, face, HAIR_DARK, [(-.026, .080), (-.056, .102), (-.094, .108), (-.128, .080)], .0135, lift=.007)
    grin(chet, face, (.004, -.114), .066, .014, .050, teeth=.62, lift_end=.010)
    # The moustache: two thick wings that turn up at the ends.
    for s in (-1, 1):
        for i, (v, long, up, size, out) in enumerate(((-.082, .074, .024, .036, .020), (-.093, .098, .028, .038, .017), (-.104, .070, .010, .026, .013))):
            pts = [spot(face, s * (.002 + long * t), v - .012 * sin(pi * min(1, t * 1.3)) + up * t**2.4, out * (.7 + .6 * sin(pi * t))) for t in np.linspace(0, 1, 6)]
            add((HAIR_LIT, HAIR, HAIR_DARK)[i], pts, size, .62, 2, 8, root=.50, tip=.05, belly=.45)


def hair():
    cap = cut(.03, blend(.05, egg((0, 1.420, .035), (.184, .170, .184)), egg((0, 1.320, .076), (.162, .115, .118))), egg((0, 1.375, -.205), (.192, .195, .215)))
    chet.add("head", HAIR_DARK, skin(cap, (-.22, 1.17, -.17), (.22, 1.62, .24), .0130, 240), "satin")
    chet.add("head", HAIR_DARK, skin(blend(.03, egg((.026, 1.628, -.098), (.138, .086, .122)), egg((.010, 1.560, -.03), (.140, .085, .125))), (-.16, 1.46, -.24), (.18, 1.74, .12), .016, 260), "satin")
    # The swoop: every lock leaves the forehead forward, climbs, and rolls back over the crown toward his left.
    for i, u in enumerate(np.linspace(-1, 1, 7)):
        tall, side = 1.728 + .036 * u - .030 * u * u, .030 + u * .126
        fore = -.226 + .044 * u * u - .006 * (i % 2)
        pts = [(u * .122 - .006, 1.540 - .030 * u * u, -.134 + .050 * u * u), (u * .130, 1.584 - .024 * u * u, fore + .010), (side - .012, 1.646, fore - .014), (side + .010, tall - .030, fore + .036),
               (side + .020, tall + .004 * (i % 2), -.100), (side + .012, tall - .034, .015), (u * .118, tall - .120, .120)]
        sweep_up((HAIR, HAIR_LIT)[i % 2], pts, .054, .86, 2, 9, root=.60, tip=.30, belly=.35)
    dome, on = (.182, .168, .182), (0, 1.420, .035)
    comb = lambda s0, e0, s1, e1, size, color, puff, bow, **k: combed(chet, (sin(s0) * cos(e0), sin(e0), -cos(s0) * cos(e0)), (sin(s1) * cos(e1), sin(e1), -cos(s1) * cos(e1)), on, dome, size, color, add,
                                                                      puff=puff, bow=bow, **{"n": 5, "steps": 2, "flat": .58, "root": .45, "tip": .10, "belly": .5, "tip_out": .035, **k})
    for s in (-1, 1):  # Slicked back over the ears, with a flick.
        for i, (s0, e0, s1, e1, size) in enumerate(((.74, .72, 2.00, .46, .060), (.86, .50, 2.05, .12, .058), (1.00, .26, 2.12, -.20, .054))):
            comb(s * s0, e0, s * s1, e1, size, (HAIR_LIT, HAIR, HAIR_LIT)[i], .022, -s * .10, tip_out=.055)
        for i, (s0, e0, s1, e1) in enumerate(((2.05, 1.00, 2.30, -.42), (2.62, 1.05, 2.80, -.56))):
            comb(s * s0, e0, s * s1, e1, .066, (HAIR, HAIR_LIT)[i], .018, 0, tip_out=.050)
        # Sideburns.
        add(HAIR, [(s * .168, 1.420, -.066), (s * .180, 1.370, -.066), (s * .180, 1.318, -.070), (s * .172, 1.276, -.082)], .042, .50, 2, 8, root=.5, tip=.18, belly=.35)
        add(HAIR_LIT, [(s * .172, 1.410, -.048), (s * .188, 1.366, -.050), (s * .188, 1.322, -.056), (s * .180, 1.292, -.070)], .030, .50, 2, 7, root=.5, tip=.12, belly=.35)
    comb(3.0, 1.10, 3.14, -.58, .066, HAIR, .024, 0, tip_out=.045)
    # The brass pencil behind his ear.
    a, b = A([-.216, 1.412, .120]), A([-.212, 1.388, -.095])
    way = unit(b - a)
    chet.add("head", BRASS, sweep(A([a, a + (b - a) * .5, b]), .0110, None, 6), "metal")
    chet.add("head", "#E8C795", sweep(A([b, b + way * .030]), A([.0108, .0036]), None, 6))
    chet.add("head", "#3A2A24", sweep(A([b + way * .029, b + way * .042]), A([.0038, .0006]), None, 5))
    chet.add("head", "#C75B4C", sweep(A([a - way * .022, a]), .0108, None, 6), "satin")


def tee():
    top = creased(keep(.004, BODY, lambda p: WAIST - .02 - p[:, 1]), [((-.05, .70, -.12), (.05, .725, -.13), .013, .005), ((-.05, .755, -.12), (.03, .765, -.13), .012, -.005), ((.06, .92, -.12), (.01, .88, -.13), .013, .004)])
    chet.add("torso", TEE, skin(top, (-.22, .60, -.17), (.22, 1.13, .17), .0110, 380))
    ring, out = ring_on(grow(BODY, .004), (0, 1.066, 0), pitch(-.20), n=33)
    chet.add("torso", TEE, loop(ring, .013, .0075, 7, unit(out)))
    low = ring + [0, -.017, 0] + unit(out) * .009
    chet.add("torso", TEE_DARK, run(low, unit(out), .0015, .016, .34, .001))


def jeans():
    chet.add("torso", JEANS, dressed(seat_of(WHOLE, CUT), WHOLE, (-.26, CUT - .02, -.22), (.26, WAIST + .03, .22), .0100, 460))
    ring, out = ring_on(grow(BODY, .010), (0, WAIST - .012, 0), n=45)
    chet.add("torso", LEATHER, loop(ring, .018, .0065, 8, unit(out)), "satin")
    m = (WAIST + CUT) / 2
    low, back = look(WHOLE, (0, m, 0)), look(WHOLE, (0, m, 0), yaw(pi))
    belt = look(BODY.grown(.016), (0, WAIST - .012, 0))
    at, rot = belt.frame(0, 0, .004)
    buckle(chet, "torso", BRASS, (at, rot), .056, .044, .0056)
    chet.add("torso", JEANS_DARK, low.line([(0, .040), (0, CUT + .004 - m)], .0020, .0012, 4))
    chet.add("torso", JEANS_THREAD, low.stitches([(-.026, .038), (-.026, -.020), (-.014, -.044), (-.003, -.052)], .0017, .34, .017, .0008))
    chet.add("torso", JEANS_DARK, back.line([(0, .040), (0, CUT + .01 - m)], .0018, 0, 4))
    for s in (-1, 1):
        bow = [(s * (.080 + .076 * t), .046 - .066 * sin(t * pi / 2)**1.6) for t in np.linspace(0, 1, 8)]
        chet.add("torso", JEANS_DARK, low.line(bow, .0036, .0, 5))
        chet.add("torso", JEANS_THREAD, low.stitches(A(bow) - [0, .011], .0017, .34, .017, .0008))
        c = A([s * .082, .000])
        o = poly([c + [-.040, .036], c + [.040, .036], c + [.040, -.026], c + [0, -.044], c + [-.040, -.026]], .007, 3)
        chet.add("torso", JEANS, back.inlay(o, .008, .10, (0, .6)))
        chet.add("torso", JEANS_THREAD, back.stitches(closed(c + (o - c) * .84), .0017, .32, .018, .0085))


def vest():
    part = "torso__NeonVest"
    region = lambda p: np.maximum.reduce([VEST_LOW + .010 * np.cos(p[:, 0] * 18) - p[:, 1], np.where(p[:, 2] < 0, gap(p[:, 1]) - np.abs(p[:, 0]), -1.0),
                                          .098 - np.linalg.norm((p[:, [0, 2]] - [0, .004]) / [1, 1.02], axis=1) - (1.05 - p[:, 1]).clip(0) * 4])
    holes = [limb([(s * .176, .985, .006), (s * .32, .93, .006)], [.074, .086]) for s in (-1, 1)]
    solid = cut(.004, keep(.007, LOOSE, region), *holes)
    solid = creased(solid, [((s * .20, .86, -.03), (s * .12, .82, -.15), .015, -.005) for s in (-1, 1)] + [((s * .20, .84, .03), (s * .08, .88, .15), .016, -.005) for s in (-1, 1)])
    chet.add(part, NEON, skin(solid, (-.26, .57, -.20), (.26, 1.12, .20), .0092, 1700))

    # Silver bands: two round the middle, one over each shoulder.
    def silver(points, wide, steps=1, over=.0):
        p, n = lay(LOOSE, points, .001 + over, steps)
        chet.add(part, SILVER, sweep(p, wide, .0042, 6, n), "metal")
        side = unit(np.cross(np.gradient(p, axis=0), n))
        for s in (-1, 1):
            chet.add(part, NEON_DARK, run(p + side * wide * .80 * s + n * .0040, n, .0014, .021, .34, .0006))
    for y in (.690, .790):
        ring, _ = ring_on(LOOSE, (0, y, 0), n=61)
        ring = ring[:-1] if np.allclose(ring[0], ring[-1]) else ring
        a = np.arctan2(ring[:, 0], -ring[:, 2]) % (2 * pi)
        ring = ring[np.argsort(a)]
        ring = ring[(ring[:, 2] > 0) | (np.abs(ring[:, 0]) > gap(y) + .013)]
        silver(ring, .0165)
    for s in (-1, 1):
        silver([(s * .118, .815, -.16), (s * .118, .90, -.15), (s * .116, .99, -.12), (s * .114, 1.06, -.06), (s * .114, 1.085, .01), (s * .114, 1.05, .08), (s * .114, .97, .13), (s * .112, .89, .15), (s * .110, .815, .15)], .0165, 3)
    # Orange binding down both fronts, round the neck and along the hem.
    ys = np.r_[np.linspace(VEST_LOW + .012, 1.030, 12)]
    neck = [(.090, 1.075, -.045), (.098, 1.09, .000), (.080, 1.085, .055), (.040, 1.070, .088)]
    half = [(gap(y) + .003, y, -.17) for y in ys] + neck
    path = A(half + [(0, 1.066, .10)] + [(-x, y, z) for x, y, z in half[::-1]])
    p, n = lay(LOOSE, path, .000, 1)
    chet.add(part, TEE, sweep(p, .0085, .0060, 7, n))
    for s in (-1, 1):
        t = np.linspace(0, 2 * pi, 33)
        q = A([s * .20, .975, .006]) + np.outer(np.cos(t), A([s * .34, .94, 0])) * .084 + np.outer(np.sin(t), Z) * .084
        for _ in range(24):  # Onto the edge where the armhole meets the cloth.
            for f in (holes[s > 0], LOOSE):
                q = q - slope(f, q, 2.5e-3) * (f(q) * .8).clip(-.02, .02)[:, None]
        chet.add(part, NEON, loop(q, .0095, .0065, 7, slope(LOOSE, q, 2.5e-3)))
    front = look(LOOSE, (0, .80, 0))
    for y in (.652, .740, .845):
        chet.add(part, SILVER_DARK, front.dot(gap(y) + .024, y - .80, .0112, .0052, sides=12), "metal")
        chet.add(part, SNAP, front.dot(gap(y) + .024, y - .80, .0086, .0092, sides=11), "gloss")
        chet.add(part, SNAP, front.dot(-gap(y) - .024, y - .80, .0095, .0062, sides=11), "gloss")
    # Behind: a yoke seam, and a loop to hang it by.
    behind = look(LOOSE, (0, .90, 0), yaw(pi))
    chet.add(part, NEON_DARK, behind.stitches(smooth_path(A([(-.095, .090, 0), (0, .075, 0), (.095, .090, 0)]), 4)[:, :2], .0017, .34, .018, .0010))
    chet.add(part, TEE, behind.line([(-.016, .158), (-.014, .132), (0, .124), (.014, .132), (.016, .158)], .0042, .004, 5))


def bare(s, a, b, w, sleeve_to=.80):
    """A short rolled sleeve, then a bare arm."""
    part = "arm_r" if s > 0 else "arm_l"
    a, b, w = A(a), A(b), A(w)
    end = a + (b - a) * sleeve_to
    up, down = unit(b - a), unit(w - b)
    low, high = np.minimum(a, end) - .10, np.maximum(a, end) + .10
    side = unit(np.cross(up, Z))
    sleeve = creased(limb([a - up * .016, a + (end - a) * .5, end], [.060, .067, .066]), [((end - up * .03 - side * .07 - Z * .04), (end - up * .055 + side * .05 - Z * .06), .012, -.006)])
    chet.add(part, TEE, skin(sleeve, low, high, .0110, 260))
    cuffed(chet, part, TEE, end - up * .004, up, .062, .040, .0115, wobble=.0018, seed=7 + s, sides=18)
    return part, b, w, end, down


def arms():
    # One thumb, up.
    a, b, w = A([.156, .998, .004]), A([.300, .815, .018]), A([.372, .900, -.150])
    part, b, w, end, down = bare(1, a, b, w)
    fist = hand(1.0, (.96, .99, 1.0, 1.02), 0.0, .02, 1, 1.12)
    thumb = limb([(-.010, -.026, -.022), (-.018, -.044, -.046), (-.016, -.046, -.070), (-.011, -.043, -.092)], [.0165, .0150, .0138, .0128])
    turned = aim((-.42, .16, -1), (-1, .0, .42), 1)
    grip = moved(lambda p: blend(.008, blend(.006, fist, egg((-.024, -.070, .000), (.020, .024, .036))), thumb)(p / 1.38) * 1.38, w + down * .012, turned)
    solid = blend(.016, limb([end - unit(b - a) * .02, b, b + (w - b) * .45, w + down * .02], [.046, .046, .044, .034]), grip)
    lo, hi = np.minimum(b, w) - [.11, .09, .21], np.maximum(b, w) + [.09, .17, .08]
    chet.add(part, SKIN, skin(solid, lo, hi, .0064, 1250), "skin")
    # A leather strap, for the look of it.
    at = w - down * .022
    cuffed(chet, part, LEATHER, at, down, .0365, .022, .0050, sides=16)
    # The other hand on his hip.
    a, b, w = A([-.156, .998, .004]), A([-.350, .842, .078]), A([-.240, .712, .020])
    part, b, w, end, down = bare(-1, a, b, w, .70)
    grip = moved(hand(1.34, (.22, .22, .24, .30), .30, .07, -1, 1.10), w + down * .006, aim((.34, -.30, -1), (1, -.10, .30), -1))
    solid = blend(.016, limb([end - unit(b - a) * .02, b, b + (w - b) * .45, w + down * .008], [.046, .046, .043, .034]), grip)
    lo, hi = np.minimum(b, w) - [.09, .12, .17], np.maximum(b, w) + [.11, .10, .08]
    chet.add(part, SKIN, skin(solid, lo, hi, .0066, 1150), "skin")


head()
hair()
tee()
jeans()
vest()
arms()
for one in (-1, 1):
    trouser_leg(chet, WHOLE, one, CUT, HEM, .110, .335, .445, .120, .098, .002, 1.10, 1.10, .15, tris=640, boot_tall=.200, color=JEANS, dark=JEANS_DARK, thread_=JEANS_THREAD,
                leather=("#6A3F28", "#38241A", "#A06A40", "#D9A860"), knee_patch=False, pouch=False)
chet.write()
