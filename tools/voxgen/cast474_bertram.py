"""Bertram: B Shift's cook. Big, round and worried, in a tall hat and a long apron, wringing his hands and counting plates."""
from cast474_kit import *

SKIN, WARM, INNER = "#C98C5C", "#C2543A", "#94522F"
HAIR, HAIR_LIT, BROW = "#3A2A30", "#58424A", "#33232A"
TEAL, TEAL_DARK, PANTS, PANTS_DARK, PANTS_THREAD = "#33707A", "#1D4850", "#41455A", "#282B3B", "#7E849C"
LINEN, LINEN_DARK, RED, RED_DARK, RED_LIT = "#E6D8BC", "#B9A27C", "#C0392F", "#7E211F", "#E9C9A0"

bertram = Person("bertram", {"torso": (0, .440, 0), "head": (0, .985, 0), "arm_l": (-.245, .880, 0), "arm_r": (.245, .880, 0),
                             "leg_l": (-.140, 0, 0), "leg_r": (.140, 0, 0), "head__CooksHat": (0, 1.375, .02)})

BODY = blend(.05, trunk([(.33, .10, .09, .012), (.37, .200, .155, .006), (.43, .268, .215, -.004), (.52, .306, .262, -.022), (.60, .312, .274, -.030), (.69, .296, .256, -.026), (.79, .264, .216, -.012),
                         (.88, .222, .168, .0), (.95, .150, .118, .006), (1.00, .096, .092, .010)], 2.12), limb([(-.180, .872, .004), (.180, .872, .004)], [.082, .082]))
BODY = Quick(BODY, (-.40, .30, -.38), (.40, 1.08, .34))
WAIST, CUT, HEM = .640, .415, .170
LEG = ([(.128, .53, .000), (.150, .43, -.004), (.180, .300, -.010), (.188, .180, .002)], [.150, .152, .134, .130])
WHOLE = Quick(trousers(BODY, LEG, WAIST, .06, .013, [
    ((.07, .235, -.12), (.27, .250, -.10), .016, -.011), ((.09, .205, -.13), (.30, .215, -.06), .013, .009), ((.31, .30, -.05), (.25, .25, -.12), .014, .009), ((.07, .25, .10), (.28, .235, .10), .016, -.011),
    ((.08, .40, .13), (.25, .42, .11), .016, -.008), ((.07, .33, .13), (.25, .30, .13), .015, .008)]), (-.44, .10, -.38), (.44, .74, .36))
OVER = Quick(blend(.03, BODY, *[limb([(s * .205, .886, .004), (s * .315, .806, .000)], [.092, .100]) for s in (-1, 1)]), (-.40, .55, -.38), (.40, 1.08, .34))

SKULL = blend(.09, egg((0, 1.215, .012), (.184, .184, .172)), egg((-.092, 1.108, -.045), (.128, .104, .118)),
              egg((.092, 1.108, -.045), (.128, .104, .118)), egg((0, 1.064, -.052), (.122, .076, .108)))
add = tresses(bertram, (0, 1.215, .02))


def head():
    nose = blend(.012, egg((0, 1.142, -.196), (.044, .034, .036)), egg((0, 1.172, -.172), (.020, .030, .016)))
    whole = blend(.028, blend(.012, SKULL, nose), limb([(0, .93, .012), (0, 1.05, .012)], [.092, .096]))
    whole = creased(whole, [((-.084, 1.010, -.13), (.084, 1.010, -.13), .012, -.004), ((-.060, 1.142, -.18), (-.104, 1.098, -.17), .012, -.0025), ((.060, 1.142, -.18), (.104, 1.098, -.17), .012, -.0025)])
    bertram.add("head", SKIN, skin(whole, (-.28, .89, -.26), (.28, 1.42, .23), .0088, 1600), "skin",
                blushed(SKIN, WARM, [((.130, 1.104, -.13), [.060, .044, .1], .55, 3), ((0, 1.144, -.226), [.044, .036, .036], .50, 4)]))
    for s in (-1, 1):
        ear(bertram, SKIN, INNER, (.208, 1.140, .002), 1.08, s)
    face = Face.on(SKULL, (0, 1.185, 0))
    # Wide open, and looking sideways at the plates.
    Eyes(bertram, face, .080, .014, .041, .044, iris="#4C2F1E", ink="#150C0A", lash="#24171A", lashes=0, look=(.008, .003), lid=.98, big=1.0, pupil=.72, line=.0056)
    for s in (-1, 1):
        brow(bertram, face, BROW, [(s * .026, .098), (s * .054, .099), (s * .092, .082), (s * .132, .054)], .0155, lift=.005)
        bertram.add("head", "#8E5632", face.line([(s * .046, -.034), (s * .072, -.042), (s * .102, -.038)], A([.0006, .0022, .0006]), .0004, 4), "skin")
    bertram.add("head", "#8E5632", face.line([(-.010, .114), (-.013, .098), (-.010, .084)], A([.0006, .0024, .0006]), .0004, 4), "skin")
    bertram.add("head", "#8E5632", face.line([(.011, .110), (.014, .097), (.011, .086)], A([.0006, .0024, .0006]), .0004, 4), "skin")
    # A mouth that has already counted twice.
    p = smooth_path(A([(-.056, -.108, 0), (-.040, -.094, 0), (-.014, -.087, 0), (.012, -.090, 0), (.036, -.088, 0), (.056, -.102, 0)]), 4)[:, :2]
    t = np.linspace(0, 1, len(p))
    bertram.add("head", "#5E2519", face.line(p, .0046 * (.35 + .75 * np.sin(pi * t)**.7), .0010, 6), "satin")
    bertram.add("head", "#96552F", face.line([(-.022, -.118), (.0, -.114), (.022, -.118)], A([.001, .0040, .001]), .0002, 5), "skin")


def hair():
    cap = cut(.03, blend(.05, egg((0, 1.245, .035), (.216, .176, .196)), egg((0, 1.150, .080), (.186, .120, .138))), egg((0, 1.155, -.215), (.190, .205, .215)))
    bertram.add("head", HAIR, skin(cap, (-.25, .98, -.19), (.25, 1.44, .26), .0125, 320), "satin")
    # Thick dark waves squeezed out from under the hat, all the way round, each with its own idea of where to end.
    def wave(a, top, long, out, swing, size, color, sides=8):
        o, side = A([cos(a), 0, sin(a)]), A([-sin(a), 0, cos(a)])
        base = A([0, top, .028]) + o * [.198, 0, .192]
        steps = ((0, 0, -.018), (.22, .5, .012), (.48, .95, .024), (.74, .55, .016), (.92, -.25, .014), (1.0, -.95, .034))
        add(color, [base + o * (out + z) + side * swing * x - Y * long * d for d, x, z in steps], size, .56, 2, sides, root=.55, tip=.06, belly=.5)
    for i, a in enumerate(np.linspace(-.40, pi + .40, 12)):
        wave(a, 1.345, .150, .014, .020 if i % 2 else -.020, .056, (HAIR, HAIR_LIT, HAIR)[i % 3])
    for i, a in enumerate(np.linspace(.30, pi - .30, 9)):
        wave(a, 1.225, .160, .000, -.018 if i % 2 else .018, .056, (HAIR_LIT, HAIR)[i % 2], 6)
    for s in (-1, 1):
        add(HAIR, [(s * .184, 1.310, -.085), (s * .202, 1.262, -.092), (s * .208, 1.205, -.084), (s * .206, 1.150, -.078), (s * .196, 1.104, -.084)], .034, .5, 2, root=.6, tip=.2)
        add(HAIR_LIT, [(s * .128, 1.352, -.150), (s * .160, 1.340, -.156), (s * .190, 1.302, -.140), (s * .204, 1.254, -.116), (s * .220, 1.236, -.124)], .036, .55, 2, root=.6, tip=.08)
    add(HAIR, [(-.030, 1.366, -.166), (-.014, 1.350, -.190), (.012, 1.328, -.196), (.026, 1.306, -.196), (.014, 1.292, -.202), (.000, 1.300, -.206)], .028, .6, 2, root=.6, tip=.10)


def hat():
    part = "head__CooksHat"
    rot = roll(-.10) @ pitch(-.10)
    at = A([0, 1.345, .018])
    prof = smooth_path(A([(.118, .118, 0), (.135, .150, 0), (.182, .190, 0), (.214, .246, 0), (.206, .306, 0), (.160, .350, 0), (.080, .368, 0), (0, .370, 0)]), 5)

    def puff(p):
        q = (p - at) @ rot
        lean = ((q[:, 1] - .12) / .25).clip(0, 1.2)**1.5
        x, z = q[:, 0] + .034 * lean, q[:, 2] - .020 * lean
        a, r = np.arctan2(z, x), np.hypot(x, z)
        fold = np.abs(np.cos(a * 4.5 + .35 * np.sin(a * 2)))**.55 - .62
        q2 = np.stack([r / (1 + .17 * fold * np.interp(q[:, 1], [.10, .16, .27, .36], [.35, 1, .8, .25])), q[:, 1] - .016 * fold * (r / .2).clip(0, 1)], 1)
        up = np.interp(q2[:, 1], [.11, .15, .19, .25, .31], [.150, .170, .200, .222, .214])
        dome = (np.sqrt((q2[:, 0] / .222)**2 + ((q2[:, 1] - .245) / .122)**2) - 1) * .118
        neck = np.maximum(q2[:, 0] - up, np.abs(q2[:, 1] - .16) - .07)
        k = .03
        h = (.5 + .5 * (neck - dome) / k).clip(0, 1)
        return (neck * (1 - h) + dome * h - k * h * (1 - h)) * .8
    bertram.add(part, LINEN, skin(puff, at + [-.30, .02, -.28], at + [.27, .46, .30], .0105, 1080), "cloth", lambda p, n: .0 * p[:, 0] + 1 - .16 * (np.exp(-(((p - at) @ rot)[:, 1] - .12)**2 / .0009)))
    band_ = [(.176, -.012), (.186, -.018), (.196, -.012), (.197, .020), (.193, .075), (.187, .122), (.178, .130), (.165, .124)]
    pos, nor, idx = turn(band_, 40)
    pleat = np.where(np.arange(len(pos)) % 2 == 0, 1.0, .985)
    pos = pos * np.c_[pleat, np.ones(len(pos)), pleat * .97]
    bertram.add(part, LINEN, (pos @ rot.T + at, nor @ rot.T, idx), "cloth", lambda p, n: np.where(np.arange(len(p)) % 2 == 0, 1.0, .90))
    a = np.linspace(0, 2 * pi, 49)
    out = np.c_[np.cos(a), 0 * a, np.sin(a)]
    for y, r in ((.008, .1985), (.108, .191)):
        bertram.add(part, LINEN_DARK, run((out * [r, 0, r * .97] + [0, y, 0]) @ rot.T + at, out @ rot.T, .0017, .021, .34, .001))


def shirt():
    top = keep(.004, BODY, lambda p: WAIST - .03 - p[:, 1])
    top = creased(top, [((s * .24, .82, .10), (s * .10, .78, .19), .016, .005) for s in (-1, 1)] + [((s * .28, .72, .08), (s * .15, .76, .20), .018, -.005) for s in (-1, 1)])
    bertram.add("torso", TEAL, skin(top, (-.34, .60, -.33), (.34, 1.03, .28), .0115, 480))
    back = look(BODY, (0, .80, 0), yaw(pi))
    bertram.add("torso", TEAL_DARK, back.line([(-.19, .062), (-.08, .050), (.08, .050), (.19, .062)], .0018, 0, 4))
    bertram.add("torso", "#7FB0B2", back.stitches(smooth_path(A([(-.19, .052, 0), (-.08, .040, 0), (.08, .040, 0), (.19, .052, 0)]), 3)[:, :2], .0017, .34, .019, .0008))


def breeches():
    bertram.add("torso", PANTS, dressed(seat_of(WHOLE, CUT), WHOLE, (-.38, CUT - .02, -.34), (.38, WAIST + .03, .30), .0105, 760))
    back = look(WHOLE, (0, .53, 0), yaw(pi))
    bertram.add("torso", PANTS_DARK, back.line([(0, .08), (0, CUT + .01 - .53)], .0019, 0, 4))
    for s in (-1, 1):
        c = A([s * .125, .012])
        o = poly([c + [-.052, .040], c + [.052, .040], c + [.052, -.030], c + [0, -.052], c + [-.052, -.030]], .008, 3)
        bertram.add("torso", PANTS, back.inlay(o, .008, .10, (0, .6)))
        bertram.add("torso", PANTS_THREAD, back.stitches(closed(c + (o - c) * .86), .0018, .32, .0195, .0085))
    ring, out = ring_on(grow(BODY, .013), (0, WAIST, 0), n=45)
    bertram.add("torso", PANTS, loop(ring, .020, .0068, 8, unit(out)))


def apron():
    hang = Quick(blend(.05, BODY, WHOLE), (-.44, .10, -.40), (.44, 1.08, .36), .014)
    drape = Drape(hang, .024)
    ys = np.r_[np.linspace(.250, .600, 9), .640, .665, .690, .715, .765, .862]
    wide = np.interp(ys, [.25, .40, .62, .655, .705, .77, .87], [1.52, 1.62, 1.70, 1.62, .86, .62, .60])
    cols = 31
    u = np.linspace(-1, 1, cols)
    rows, belly = [], None
    for y, w in zip(ys[::-1], wide[::-1]):
        a = u * w
        p = drape.at(a, y + (.012 * u**4 if y > .8 else 0))
        d = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1)
        if y < .60:  # Below the belly it hangs, and the hem waves.
            full = drape.at(a, .60)
            r0, r1 = np.linalg.norm(full[:, [0, 2]], axis=1), np.linalg.norm(p[:, [0, 2]], axis=1)
            k = (.60 - y) / .35
            r = np.maximum(np.minimum(r1, r0 - .012) + .012 * k, r0 - .030 * k) + .013 * k**1.3 * np.cos(u * 10.5 + .7 * np.sin(u * 4))
            p = np.c_[d[:, 0] * r, np.full(cols, y) + .010 * k * np.cos(u * 6 + 1), d[:, 2] * r]
        rows.append(p)
    g = A(rows)
    n = unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))
    if (n * (g - [0, .5, 0])).sum() < 0:
        g = g[:, ::-1]
    bertram.add("torso", LINEN, cloth(g, .012))
    e, f = len(g) - 1, cols - 1
    edging(bertram, "torso", LINEN_DARK, g, [[(.7, 2), (.7, f - 2)], [(.7, 2), (e - .8, 1.2), (e - .8, f - 1.2), (.7, f - 2)]], .012)
    for k in (1.55, 1.95):  # Two woven stripes along the hem.
        row = g[e - 2] * (k - 1) + g[e - 1] * (2 - k)
        m = outward(g)[e - 1]
        bertram.add("torso", TEAL, sweep(row[1:-1] + m[1:-1] * .0062, .0052 if k < 1.7 else .0026, .0012, 4, m[1:-1]))
    # A wide pocket for a spoon and a list.
    line = np.interp
    pk = []
    for y in np.linspace(.560, .425, 7):
        i = np.interp(-y, -g[:, cols // 2, 1], np.arange(len(g)))
        lo, fr = int(i), i - int(i)
        row = g[lo] * (1 - fr) + g[min(lo + 1, e)] * fr
        t = np.linspace(cols / 2 - 6.5, cols / 2 + 5.5, 13)
        q = np.stack([np.interp(t, np.arange(cols), row[:, k]) for k in range(3)], 1)
        m = unit(q * [1, 0, 1])
        pk.append(q + m * (.0095 + .004 * (y - .425) / .135 * np.sin(np.linspace(0, pi, 13)))[:, None])
    pk = A(pk)
    bertram.add("torso", LINEN, cloth(pk, .010))
    edging(bertram, "torso", LINEN_DARK, pk, [[(.6, .3), (.6, 11.7)], [(.6, .5), (5.6, .5), (5.6, 11.5), (.6, 11.5)], [(.6, 7.6), (5.6, 7.6)]], .010)
    spoon = [pk[0, 9] + [.004, -.05, .008], pk[0, 9] + [.006, .010, .000], pk[0, 9] + [.012, .030, -.004]]
    bertram.add("torso", "#A8703A", sweep(A(spoon), .0085, .006, 7, Z), "satin")
    c = A(spoon[2]) + [.004, .024, -.003]
    bertram.add("torso", "#A8703A", skin(cut(.006, egg(c, (.027, .038, .012), roll(-.15)), egg(c + [0, .002, -.013], (.019, .028, .010), roll(-.15))), c - .05, c + .05, .0065, 180), "satin")
    # The neck loop and the strings, tied behind.
    for s in (-1, 1):
        band(bertram, "torso", LINEN, OVER, [(s * .125, .845, -.25), (s * .140, .900, -.16), (s * .128, .960, -.04), (s * .118, .968, .05), (s * .075, .960, .12), (0, .950, .14)], .032, .007, LINEN_DARK, 4, .0016, .010)
        band(bertram, "torso", LINEN, hang, [(s * .325, .648, -.01), (s * .290, .655, .12), (s * .16, .662, .22), (0, .664, .26)], .034, .0065, LINEN_DARK, 4, .0016, .016)
    hub = A([0, .664, .262])
    bertram.add("torso", LINEN, skin(egg(hub, (.026, .024, .020)), hub - .04, hub + .04, .008, 120))
    for s in (-1, 1):
        ear_ = [hub, hub + [s * .050, .034, .018], hub + [s * .108, .036, .010], hub + [s * .112, -.006, .012], hub + [s * .056, -.018, .020], hub]
        bertram.add("torso", LINEN, sweep(smooth_path(A(ear_), 5), .0175, .005, 6, np.tile(unit(A([s * .2, .1, 1.])), (26, 1))[:len(smooth_path(A(ear_), 5))]))
        tail = smooth_path(A([hub, hub + [s * .030, -.050, .020], hub + [s * .050, -.110, .012], hub + [s * .044, -.170, .016]]), 5)
        bertram.add("torso", LINEN, sweep(tail, .0175, .005, 6, np.tile(unit(A([s * .3, .1, 1.])), (len(tail), 1))))


def scarf():
    mid, out = ring_on(grow(BODY, .012), (0, .968, 0), n=41)
    front = np.exp(-((np.arange(41) / 40 - .75) / .16)**2)
    mid = mid + np.c_[0 * front, -.040 * front, -.016 * front]
    a = np.arange(41) / 40 * 2 * pi
    pos, nor, idx = loop(mid, .034, .024, 8, unit(out + Y * .5))
    k = np.arange(len(pos))
    twist = np.sin(a[(k // 8).clip(0, 40)] * 6 + (k % 8) * 2 * pi / 8)
    pos = pos + nor * (.0040 * twist)[:, None]
    bertram.add("torso", RED, (pos, nor, idx), "cloth", lambda p, n: .90 + .10 * twist)
    hub = A([.012, .905, -.196])
    bertram.add("torso", RED, skin(creased(blend(.01, egg(hub, (.034, .030, .026))), [(hub + [-.012, .03, -.03], hub + [-.004, -.03, -.03], .008, -.005), (hub + [.014, .03, -.03], hub + [.010, -.03, -.03], .008, -.005)]), hub - .05, hub + .05, .0075, 220))
    for s, w, low in ((-1, .060, .090), (1, .056, .070)):
        g = []
        for t in np.linspace(0, 1, 7):
            c = hub + A([s * (.012 + .052 * t), -.012 - low * t, -.004 - .030 * t + .006 * sin(t * 5)])
            half = .014 + w * sin(pi * min(1, .12 + t * .80))**1.0 * (1 - t**3) * .8 + .002
            x = unit(A([.80, s * .50, .05]))
            v = np.linspace(-1, 1, 7)
            g.append(c + np.outer(v * half, x) - np.outer(.010 * np.cos(v * 2.6) * (1 - .4 * t), Z))
        bertram.add("torso", RED, cloth(A(g), .009))


def arm(s):
    part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
    a, b, w = A([.242, .872, .004]), A([.410, .706, -.016]), A([.100, .690, -.408] if s > 0 else [.092, .684, -.352])
    sleeve = creased(limb(A([a + [-.03, .012, 0], a + (b - a) * .45, a + (b - a) * .90]) * k, [.094, .106, .100]), [
        ((a + [-.02, -.08, -.06]) * k, (a + [.09, .02, -.10]) * k, .016, .009), ((a + [.04, -.11, -.06]) * k, (a + [.16, -.01, -.09]) * k, .015, -.009),
        ((a + [.02, -.09, .07]) * k, (a + [.13, .01, .09]) * k, .018, .009)])
    lo, hi = A([.07, .62, -.15]), A([.55, 1.0, .16])
    if s < 0:
        lo[0], hi[0] = -.55, -.07
    bertram.add(part, TEAL, skin(sleeve, lo, hi, .0110, 420))
    way = unit(unit(b - a) + unit(w - b) * .25) * k
    cuffed(bertram, part, TEAL, (a + (b - a) * .90) * k, way, .101, .066, .016, wobble=.0034, seed=3 + s, sides=18)
    cuffed(bertram, part, TEAL, (a + (b - a) * 1.05 + [-.012, 0, -.012]) * k, unit(unit(b - a) + unit(w - b) * .5) * k, .089, .036, .012, wobble=.0022, seed=8 + s, sides=16)
    if s > 0:  # The right hand rubs the left fist.
        turned = aim((-.96, -.06, -.02), (.05, -.12, 1), s)
        fist = moved(hand(1.50, (.30, .34, .38, .44), .35, .08, s, 1.22), w + [0, .004, 0], turned)
    else:
        turned = aim((.96, .10, -.10), (.05, .10, 1), s)
        fist = moved(hand(1.46, (.86, .88, .90, .94), .5, .04, s, 1.22), w * k, turned)
    bare = blend(.030, limb(A([a + (b - a) * .85, b + [-.004, -.010, -.020], b + (w - b) * .50, w]) * k, [.076, .084, .070, .048]), fist)
    lo, hi = A([-.10, .56, -.52]), A([.53, .86, .10])
    if s < 0:
        lo[0], hi[0] = -.53, .10
    bertram.add(part, SKIN, skin(bare, lo, hi, .0066, 840), "skin", blushed(SKIN, WARM, [((.435, .690, .04), [.040, .035, .04], .25, 2)]))


head()
hair()
hat()
shirt()
breeches()
apron()
scarf()
for one in (-1, 1):
    arm(one)
    trouser_leg(bertram, WHOLE, one, CUT, HEM, .176, .300, .33, .190, .132, .002, 1.14, 1.18, .17, tris=640, boot_tall=.19, color=PANTS, dark=PANTS_DARK, thread_=PANTS_THREAD,
                leather=("#43332F", "#231B1C", "#7A5236", "#A98A60"), knee_patch=False, pouch=False)
bertram.write()
