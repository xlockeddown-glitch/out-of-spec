"""Dot Pellow, cook of the Second Helping. She counts everything: freckles, plates, and two spoons per bowl in case one is dropped."""
from cast474_kit import *

SKIN, WARM, LIP, INNER = "#C97A55", "#D2432F", "#8E2F38", "#8A452F"
HAIR, HAIR_LIT, HAIR_DEEP = "#383240", "#51475A", "#292430"
CREAM, CREAM_DARK, BERRY, BERRY_DARK, ROSE = "#FFEDBD", "#CDAE78", "#BA4160", "#7E2743", "#E98A93"
GOLD, WOOD, WOOD_LIT, STEEL = "#FFB643", "#935448", "#C98A55", "#AEB4BC"
PLUM, PLUM_DARK, PLUM_THREAD = "#4C4258", "#30293B", "#8C7F9B"
H, T, HAT, TURNER = "head", "torso", "head__CooksHat", "arm_l__FishSlice"
FORE, GRIP = A([.318, .712, -.030]), A([-.352, .842, -.262])

dot = Person("dot", {T: (0, .440, 0), H: (0, .965, 0), "arm_l": (-.200, .862, 0), "arm_r": (.200, .862, 0), "fore_r": FORE,
                     "leg_l": (-.120, 0, 0), "leg_r": (.120, 0, 0), HAT: (0, 1.375, .02), TURNER: GRIP})
add = dot.add
strand = tresses(dot, (0, 1.200, .02))

# Short and pear-shaped, all of it soft.
BODY = blend(.05, trunk([(.33, .10, .09, .012), (.37, .185, .150, .006), (.43, .246, .202, -.002), (.52, .262, .222, -.012), (.60, .252, .214, -.016), (.69, .232, .194, -.014),
                         (.79, .216, .172, -.006), (.87, .184, .142, .002), (.935, .124, .102, .006), (.99, .082, .080, .008)], 2.12), limb([(-.145, .856, .004), (.145, .856, .004)], [.074, .074]))
BODY = Quick(BODY, (-.36, .30, -.32), (.36, 1.06, .30))
WAIST, CUT, HEM = .640, .415, .170
WHOLE = Quick(trousers(BODY, ([(.110, .53, .000), (.128, .43, -.004), (.150, .300, -.008), (.156, .180, .002)], [.130, .134, .120, .116]), WAIST, .06, .013, [
    ((.06, .235, -.11), (.24, .250, -.09), .016, -.010), ((.08, .205, -.12), (.26, .215, -.05), .013, .009), ((.06, .25, .09), (.24, .235, .09), .016, -.010)]), (-.38, .10, -.34), (.38, .74, .32))
OVER = Quick(blend(.03, BODY, *[limb([(s * .165, .870, .004), (s * .260, .800, .000)], [.082, .090]) for s in (-1, 1)]), (-.36, .55, -.32), (.36, 1.06, .30))
SKULL = blend(.088, egg((0, 1.205, .012), (.194, .180, .176)), egg((-.098, 1.102, -.056), (.112, .096, .114)),
              egg((.098, 1.102, -.056), (.112, .096, .114)), egg((0, 1.050, -.062), (.108, .066, .100)))


def head():
    nose = blend(.012, egg((0, 1.128, -.204), (.036, .026, .028)), egg((0, 1.152, -.182), (.018, .028, .018)))
    whole = blend(.028, blend(.012, SKULL, nose), limb([(0, .92, .010), (0, 1.04, .010)], [.080, .084]))
    add(H, SKIN, skin(whole, (-.28, .88, -.27), (.28, 1.41, .23), .0088, 1370), "skin",
        blushed(SKIN, WARM, [((.132, 1.098, -.14), [.056, .042, .1], .62, 3), ((0, 1.128, -.234), [.034, .026, .034], .45, 4)]))
    for s in (-1, 1):
        ear(dot, SKIN, INNER, (.206, 1.128, -.008), 1.0, s)
        add(H, GOLD, skin(egg((s * .222, 1.066, -.020), (.017, .017, .017)), (s * .222 - .03, 1.03, -.05), (s * .222 + .03, 1.10, .01), .007, 90), "metal")
    face = Face.on(SKULL, (0, 1.165, 0))
    Eyes(dot, face, .079, .012, .045, .052, iris="#7A3F1E", ink="#1E1318", lash=HAIR_DEEP, look=(.004, .002), lashes=3, lid=.95, tilt=.10, big=1.04, pupil=.72, smile=.12, line=.0064)
    # One brow up: she is on the third plate and you have interrupted her.
    brow(dot, face, HAIR, [(-.034, .082), (-.066, .098), (-.104, .098), (-.138, .076)], .0125, lift=.005)
    brow(dot, face, HAIR, [(.034, .076), (.066, .084), (.104, .082), (.138, .062)], .0125, lift=.005)
    grin(dot, face, (.004, -.080), .064, .014, .046, .50, LIP, "#4A1524", "#E0606A", .010)
    # Three freckles on each cheek. She has counted.
    for s in (-1, 1):
        for i, (u, v) in enumerate([(.106, -.050), (.126, -.043), (.119, -.066)]):
            add(H, "#8A3F2A", face.dot(s * u, v, .0050 - i * .0004, .0012, sides=8), "skin")


def hair():
    cap = cut(.022, blend(.05, egg((0, 1.238, .030), (.214, .176, .196)), egg((0, 1.140, .066), (.190, .120, .140))), egg((0, 1.135, -.220), (.196, .200, .220)))
    add(H, HAIR, skin(cap, (-.25, .98, -.20), (.25, 1.44, .25), .0125, 260), "satin")
    # A parting, swept to both sides, and two curls that never stay under the hat.
    for s in (-1, 1):
        for y, z, d, tone in ((1.352, -.150, 0, HAIR), (1.330, -.160, .022, HAIR_LIT), (1.352, -.120, -.018, HAIR)):
            strand(tone, [(s * .012, y, z - .016), (s * .070, y - .012 - d, z - .010), (s * .130, y - .050 - d, z + .012), (s * .184, y - .110 - d, z + .044), (s * .208, y - .160, z + .080)], .044, .52, 2, root=.55, tip=.22)
    add(H, HAIR_LIT, snail((-.036, 1.322, -.196), (-.1, .1, -1), .050, 1, .4, 1.3, 13, 6), "satin")
    # Combed back from a parting to either puff.
    for s in (-1, 1):
        for i, y in enumerate((1.330, 1.265, 1.195, 1.120)):
            q = [(s * .010, y + .016, .236 - .10 * max(0, y - 1.25) - .16 * max(0, 1.2 - y)), (s * .085, y - .004, .222 - .22 * max(0, 1.2 - y)), (s * .155, y * .55 + 1.185 * .45, .165), (s * .212, y * .25 + 1.182 * .75, .075)]
            strand((HAIR, HAIR_LIT)[i % 2], q, .060, .34, 2, 7, root=.7, tip=.35)
    # The puffs: round clouds of fat curls, tied low at the sides.
    rng = np.random.default_rng(833)
    for s in (-1, 1):
        mid = A([s * .310, 1.178, .052])
        core = egg(mid, (.092, .096, .096))
        add(H, HAIR_DEEP, skin(core, mid - .12, mid + .12, .018, 90), "satin")
        n = 17
        for i in range(n):
            y = 1 - 2 * (i + .5) / n
            a = i * 2.39996 + (0 if s > 0 else pi)
            o = A([cos(a) * np.sqrt(1 - y * y), y, sin(a) * np.sqrt(1 - y * y)])
            if o @ A([-s, 0, 0]) > .72:
                continue
            add(H, (HAIR, HAIR_LIT, HAIR, HAIR_DEEP)[i % 4], snail(mid + o * A([.086, .090, .090]), o, .074 + .010 * rng.random(), (-1)**i, i * 1.3, 1.3, 11, 5), "satin")
        tie, out = A([s * .226, 1.182, .042]), A([s, 0, .1])
        for r, c, off in ((.050, BERRY, 0), (.044, GOLD, .014)):
            a = np.linspace(0, 2 * pi, 17)
            add(H, c, loop(np.c_[0 * a + tie[0] + s * off, tie[1] + r * np.cos(a), tie[2] + r * np.sin(a)], .013, sides=6, normal=unit(out)))


def hat():
    rot, at = roll(.20) @ pitch(-.12), A([.020, 1.338, .016])

    def puff(p):
        q = (p - at) @ rot
        lean = ((q[:, 1] - .12) / .22).clip(0, 1.2)**1.5
        x, z = q[:, 0] + .050 * lean, q[:, 2] - .012 * lean
        a, r = np.arctan2(z, x), np.hypot(x, z)
        fold = np.abs(np.cos(a * 4 + .35 * np.sin(a * 2)))**.55 - .62
        q2 = np.stack([r / (1 + .17 * fold * np.interp(q[:, 1], [.08, .14, .24, .33], [.35, 1, .8, .25])), q[:, 1] - .016 * fold * (r / .2).clip(0, 1)], 1)
        up = np.interp(q2[:, 1], [.09, .13, .17, .22, .28], [.156, .176, .204, .226, .216])
        dome = (np.sqrt((q2[:, 0] / .226)**2 + ((q2[:, 1] - .212) / .108)**2) - 1) * .105
        neck = np.maximum(q2[:, 0] - up, np.abs(q2[:, 1] - .14) - .07)
        k = .03
        h = (.5 + .5 * (neck - dome) / k).clip(0, 1)
        return (neck * (1 - h) + dome * h - k * h * (1 - h)) * .8
    add(HAT, CREAM, skin(puff, at + [-.32, .00, -.29], at + [.30, .44, .31], .0110, 960), "cloth", lambda p, n: 1 - .16 * np.exp(-(((p - at) @ rot)[:, 1] - .10)**2 / .0009))
    pos, nor, idx = turn([(.184, -.014), (.194, -.020), (.204, -.014), (.205, .018), (.200, .062), (.194, .096), (.185, .104), (.172, .098)], 40)
    pleat = np.where(np.arange(len(pos)) % 2 == 0, 1.0, .985)
    pos = pos * np.c_[pleat, np.ones(len(pos)), pleat * .97]
    add(HAT, CREAM, (pos @ rot.T + at, nor @ rot.T, idx), "cloth", lambda p, n: np.where(np.arange(len(p)) % 2 == 0, 1.0, .90))
    ribbon, nor, idx = turn([(.200, .010), (.2085, .012), (.2095, .030), (.2065, .046), (.199, .049)], 40)
    add(HAT, BERRY, ((ribbon * [1, 1, .97]) @ rot.T + at, nor @ rot.T, idx))
    # A little gold fish pinned to the ribbon, swimming uphill.
    def on(a, y, r):
        return at + rot @ A([sin(a) * r, y, -cos(a) * r * .97])
    a0 = -.62
    out = rot @ A([sin(a0), 0, -cos(a0)])
    side = unit(np.cross(rot @ Y, -out))
    c, turned = on(a0, .050, .217), np.column_stack([side, np.cross(-out, side), -out]) @ roll(.22)
    fish = blend(.008, egg(c, (.050, .031, .015), turned), egg(c + turned @ A([.056, .017, 0]), (.024, .014, .010), turned @ roll(.7)), egg(c + turned @ A([.056, -.017, 0]), (.024, .014, .010), turned @ roll(-.7)))
    add(HAT, GOLD, skin(fish, c - .10, c + .10, .0080, 300), "metal")
    add(HAT, HAIR_DEEP, skin(egg(c + turned @ A([-.026, .008, -.014]), (.0070, .0070, .004)), c - .05, c + .05, .0032, 40), "satin")
    # Two spoons in the ribbon. One for soup, and one in case you drop the first.
    for a, lean, tone, long in ((.86, .16, WOOD_LIT, .150), (1.24, .34, "#B2703F", .120)):
        foot, out = on(a, -.030, .211), rot @ A([sin(a), 0, -cos(a)])
        way = unit(rot @ Y + out * lean)
        tip = foot + way * (long + .03)
        add(HAT, tone, sweep([foot, foot + way * .06, tip], A([.0105, .0115, .0140]), .0095, 7, out), "satin")
        turned = np.column_stack([np.cross(way, out), way, unit(out - way * (out @ way))])
        turned[:, 0] = np.cross(turned[:, 1], turned[:, 2])
        bowl = tip + way * .042
        add(HAT, tone, skin(cut(.006, egg(bowl, (.045, .058, .021), turned), egg(bowl + turned @ A([0, .003, .020]), (.034, .045, .017), turned)), bowl - .08, bowl + .08, .0085, 190), "satin")


def shirt():
    top = keep(.004, BODY, lambda p: WAIST - .03 - p[:, 1])
    top = creased(top, [((s * .20, .80, .09), (s * .08, .76, .17), .015, .005) for s in (-1, 1)] + [((s * .24, .71, .07), (s * .13, .74, .18), .017, -.005) for s in (-1, 1)])
    add(T, BERRY, skin(top, (-.30, .60, -.27), (.30, 1.01, .24), .0115, 480))
    back = look(BODY, (0, .80, 0), yaw(pi))
    add(T, BERRY_DARK, back.line([(-.16, .052), (-.07, .040), (.07, .040), (.16, .052)], .0018, 0, 4))
    add(T, ROSE, back.stitches(smooth_path(A([(-.16, .042, 0), (-.07, .030, 0), (.07, .030, 0), (.16, .042, 0)]), 3)[:, :2], .0017, .34, .025, .0008))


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
    add(T, CREAM, cloth(g, .012))
    e, f = len(g) - 1, cols - 1
    edging(dot, T, CREAM_DARK, g, [[(.7, 2), (.7, f - 2)], [(.7, 2), (e - .8, 1.2), (e - .8, f - 1.2), (.7, f - 2)]], .012)
    # A scalloped berry trim along the hem, one bump at a time.
    m = outward(g)[e]
    row = g[e] + m * .002
    far = np.linspace(0, cols - 1, 13)
    for t in far[:-1] + (far[1] - far[0]) / 2:
        c, o = (A([np.interp(t, np.arange(cols), v[:, k]) for k in range(3)]) for v in (row, m))
        o = unit(o * [1, 0, 1])
        side = np.cross(Y, o)
        add(T, BERRY, skin(egg(c + Y * .004, (.036, .025, .0105), np.column_stack([side, Y, o])), c - .04, c + .04, .0085, 54))
    # The bib pocket carries today's count: four strokes and one across.
    chest = look(hang, (0, .775, 0))
    o = poly([(-.078, .034), (-.072, -.036), (0, -.050), (.072, -.036), (.078, .034)], .014, 3)
    add(T, CREAM, chest.inlay(o, .034, .12, (0, .55), bulge=.003))
    add(T, CREAM_DARK, chest.stitches(closed(o * .88), .0018, .32, .023, .0355))
    for i in range(4):
        x = -.036 + i * .021
        add(T, BERRY, chest.line([(x, .014), (x + .003, -.004), (x, -.024)], A([.0036, .0044, .0032]), .0365, 6))
    add(T, BERRY, chest.line([(-.050, -.016), (-.004, -.004), (.044, .010)], A([.0036, .0044, .0032]), .0400, 6))
    for s in (-1, 1):
        band(dot, T, CREAM, OVER, [(s * .112, .830, -.21), (s * .128, .885, -.13), (s * .118, .938, -.03), (s * .108, .944, .05), (s * .068, .936, .11), (0, .928, .13)], .032, .007, CREAM_DARK, 2, .0016, .010)
        band(dot, T, CREAM, hang, [(s * .275, .648, -.01), (s * .245, .655, .10), (s * .135, .662, .19), (0, .664, .22)], .036, .0065, CREAM_DARK, 2, .0016, .016)
    # Tied behind in a big bow with berry ends.
    hub = A([0, .666, .232])
    add(T, CREAM, skin(egg(hub, (.030, .028, .022)), hub - .045, hub + .045, .008, 140))
    for s in (-1, 1):
        q = smooth_path(A([hub, hub + [s * .058, .046, .020], hub + [s * .130, .050, .010], hub + [s * .134, -.010, .012], hub + [s * .064, -.022, .022], hub]), 3)
        add(T, CREAM, sweep(q, .024, .006, 7, np.tile(unit(A([s * .2, .1, 1.])), (len(q), 1))))
        q = smooth_path(A([hub, hub + [s * .036, -.056, .026], hub + [s * .060, -.124, .020], hub + [s * .052, -.190, .026]]), 3)
        add(T, CREAM, sweep(q, .021, .006, 7, np.tile(unit(A([s * .3, .1, 1.])), (len(q), 1))))
        add(T, BERRY, sweep(q[-3:] + [0, -.002, 0], .023, .0085, 7, np.tile(unit(A([s * .3, .1, 1.])), (3, 1))))


def kerchief():
    mid, out = ring_on(grow(BODY, .012), (0, .938, 0), n=31)
    front = np.exp(-((np.arange(31) / 30 - .75) / .16)**2)
    mid = mid + np.c_[0 * front, -.034 * front, -.014 * front]
    pos, nor, idx = loop(mid, .034, .022, 8, unit(out + Y * .5))
    k = np.arange(len(pos))
    a = np.arange(31) / 30 * 2 * pi
    twist = np.sin(a[(k // 8).clip(0, 30)] * 6 + (k % 8) * 2 * pi / 8)
    add(T, GOLD, (pos + nor * (.0036 * twist)[:, None], nor, idx), "cloth", lambda p, n: .92 + .08 * twist)
    # Knotted at the side, tails out.
    hub = A([-.066, .905, -.160])
    add(T, GOLD, skin(egg(hub, (.030, .027, .024)), hub - .045, hub + .045, .0075, 160))
    for way, long, wide in ((unit(A([-.86, -.40, -.30])), .120, .040), (unit(A([-.22, -.95, -.34])), .125, .040)):
        x = unit(np.cross(way, Z))
        g = [hub + way * long * t + np.outer(np.linspace(-1, 1, 7) * (.010 + wide * sin(pi * min(1, .10 + t * .75)) * (1 - t**4)), x)
             - np.outer(.010 * np.cos(np.linspace(-1, 1, 7) * 2.6 + t) + .010 * sin(t * 4), Z) for t in np.linspace(0, 1, 7)]
        add(T, GOLD, cloth(A(g), .010))


def arms():
    a, e = A([.200, .852, .004]), FORE
    # The right sleeve is rolled above the elbow. The bare forearm rests on the counter, and lifts to wave.
    for s, b in ((1, e), (-1, A([-.330, .706, -.020]))):
        part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
        b = b * k
        sleeve = creased(limb(A([a + [-.03, .012, 0], a + (b - a) * .45, a + (b - a) * .88]) * k, [.084, .094, .088]), [
            ((a + [-.02, -.07, -.06]) * k, (a + [.08, .02, -.09]) * k, .015, .008), ((a + [.03, -.10, -.06]) * k, (a + [.13, -.01, -.08]) * k, .014, -.008)])
        lo, hi = sorted((s * .05, s * .46))
        add(part, BERRY, skin(sleeve, (lo, .62, -.14), (hi, .98, .14), .0110, 400))
        way = unit(b - a) * k
        cuffed(dot, part, BERRY, (a + (b - a) * .88) * k, way, .090, .056, .015, wobble=.0034, seed=3 + s, sides=18)
        cuffed(dot, part, CREAM, (a + (b - a) * 1.03) * k, way, .080, .024, .011, wobble=.0022, seed=8 + s, sides=16)
        add(part, SKIN, skin(egg(b * k, (.070, .070, .070)), b * k - .08, b * k + .08, .010, 260), "skin")
    w = A([.262, .836, -.236])
    fist = moved(hand(1.42, (.30, .24, .26, .34), .25, .13, 1, 1.24), w, aim((-.10, -.02, -1), (0, -1, 0), 1))
    add("fore_r", SKIN, skin(blend(.028, limb([e, e + (w - e) * .4, w], [.072, .066, .046]), fist), (.10, .60, -.50), (.46, .96, .08), .0066, 820), "skin", blushed(SKIN, WARM, [(e, [.04, .04, .05], .25, 2)]))
    b, w = A([-.330, .706, -.020]), GRIP + A([-.004, -.050, .040])
    up = unit(A([-.30, 1, -.10]))
    turned = aim(unit(A([1, .15, -.35])), unit(A([.2, 0, 1])), -1)
    fist = moved(hand(1.36, (1.05, 1.05, 1.08, 1.10), .85, .02, -1, 1.22), GRIP + A([-.035, -.016, -.022]), turned)
    add("arm_l", SKIN, skin(blend(.028, limb([b, b + (w - b) * .45, w, GRIP + [-.030, -.02, .004]], [.070, .064, .046, .040]), fist), (-.50, .60, -.42), (-.16, .98, .08), .0066, 800), "skin")
    # Her fish slice: turned handle, steel neck, a broad blade with three slots.
    side = unit(np.cross(up, Z))
    rot = np.column_stack([side, up, np.cross(side, up)])
    pos, nor, idx = turn([(0, -.128), (.013, -.126), (.019, -.110), (.014, -.060), (.0165, .030), (.013, .078), (0, .080)], 12)
    add(TURNER, WOOD, (pos @ rot.T + GRIP, nor @ rot.T, idx), "satin")
    add(TURNER, GOLD, sweep([GRIP + up * .070, GRIP + up * .088], .0165, sides=10, normal=side), "metal")
    add(TURNER, STEEL, sweep([GRIP + up * .080, GRIP + up * .150 + rot[:, 2] * .010, GRIP + up * .205], .0085, sides=7, normal=side), "metal")
    c = GRIP + up * .272
    local = lambda p: (p - c) @ rot
    blade = lambda p: np.maximum(np.linalg.norm(np.maximum(np.abs(local(p)[:, :2]) - [.044, .048], 0), axis=1) - .024, np.abs(local(p)[:, 2]) - .0065)
    slots = lambda p: np.min([np.maximum(np.hypot(local(p)[:, 0] - x, (np.abs(local(p)[:, 1]) - .034).clip(0)) - .0075, -9) for x in (-.034, 0, .034)], axis=0)
    add(TURNER, STEEL, skin(lambda p: np.maximum(blade(p), -slots(p)), c - .12, c + .12, .0062, 400), "metal")


def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    lo, hi = sorted((-s * .022, s * .33))
    add(part, PLUM, dressed(split(WHOLE, CUT, HEM - .01, s), grow(WHOLE, -.001), (lo, HEM - .03, -.27), (hi, CUT + .06, .27), .0105, 350))
    cuffed(dot, part, PLUM, (s * .160, HEM + .012, .002), Y, .118, .046, .012, sides=16, wobble=.0022, seed=5 + s)
    boot(dot, part, s * .160, s, 1.02, 1.12, .18, BERRY, PLUM_DARK, CREAM_DARK, GOLD, IRON, .14, tris=340)


head()
hair()
hat()
shirt()
breeches()
apron()
kerchief()
arms()
for one in (-1, 1):
    leg(one)
dot.write()
