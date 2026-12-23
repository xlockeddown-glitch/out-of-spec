"""Pim, 11: a mop of fat curls, mustard overalls, a crayon, and a map of everything held up for you to see."""
from cast_sculpt import *

SKIN, WARM, HAIR, HAIR_LIT = "#A96239", "#C04A30", "#4E2D28", "#603A30"
YELLOW, YELLOW_DARK, THREAD, TEAL, TEAL_DARK = "#D99A1C", "#9A660E", "#F3D27A", "#2F7E83", "#1D5559"
CREAM, SAGE, BRASS, BOOT, PAPER = "#E6D3A8", "#7F9C68", "#C08E35", "#6B3A26", "#F1E2B8"
CRAYON, INK = "#CE3B2A", "#4A3A34"

pim = Person("pim", {"torso": (0, .40, 0), "head": (0, .825, .01), "arm_l": (-.165, .735, .01), "arm_r": (.165, .735, .01),
                     "leg_l": (-.088, .39, 0), "leg_r": (.088, .39, 0), "arm_l__Map": (-.300, .690, -.244), "arm_r__Crayon": (.330, .700, -.200)})

SKULL = blend(.09, egg((0, 1.040, .005), (.190, .194, .176)), egg((-.090, .940, -.042), (.104, .096, .110)),
              egg((.090, .940, -.042), (.104, .096, .110)), egg((0, .902, -.055), (.100, .072, .100)))
BODY = blend(.07, egg((-.080, .458, 0), (.090, .108, .096)), egg((.080, .458, 0), (.090, .108, .096)), egg((0, .560, -.004), (.150, .150, .126)), limb([(-.108, .728, .008), (.108, .728, .008)], [.066, .066]))
SLACKS = keep(.012, grow(BODY, .012), lambda p: p[:, 1] - (.578 + .02 * np.abs(p[:, 0]) / .15), lambda p: .34 - p[:, 1])
FRONT = Face.on(blend(.002, BODY, SLACKS), (0, .58, 0))


def hugged(solid, points, high=0.0, steps=5):
    """A path drawn down onto a solid, with the ways out of it."""
    p = smooth_path(A(points, float), steps)
    for _ in range(12):
        n = slope(solid, p, 3e-3)
        p = p - n * solid(p)[:, None]
    n = slope(solid, p, 3e-3)
    return p + n * high, n


def head():
    nose = egg((0, .984, -.186), (.030, .025, .031))
    whole = blend(.03, blend(.014, SKULL, nose), limb([(0, .74, .01), (0, .90, .01)], [.060, .064]))
    front = Face.on(SKULL, (0, 1.0, 0))

    def glow(p, n):
        base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
        d = np.min([np.linalg.norm((p - A([s * .128, .950, -.12])) / [.048, .034, .1], axis=1) for s in (-1, 1)], 0)
        k = np.exp(-d**2) * .42
        k = np.maximum(k, .45 * np.exp(-(np.linalg.norm((p - A([0, .986, -.205])) / .034, axis=1))**4))
        return base + (warm - base) * k[:, None]
    pim.add("head", SKIN, skin(whole, (-.23, .73, -.25), (.23, 1.26, .21), .0095, 1300), "skin", glow)
    for s in (-1, 1):  # big ears that stand out
        rot = yaw(s * .62)
        ear = cut(.012, egg((s * .208, .985, .004), (.049, .061, .024), rot), egg((s * .216, .988, -.022), (.029, .040, .019), rot))

        def inner(p, n, s=s):
            k = np.exp(-(np.linalg.norm((p - A([s * .212, .985, -.014])) / [.032, .040, .018], axis=1))**2) * .55
            return A(hex_rgb(SKIN)) / 255 * (1 - k[:, None]) + A(hex_rgb("#7E3322")) / 255 * k[:, None]
        pim.add("head", SKIN, skin(ear, (s * .208 - .07, .90, -.065), (s * .208 + .07, 1.07, .075), .0068, 260), "skin", inner)
    Eyes(pim, front, .088, .035, .040, .046, iris="#5A3018", ink="#1E100B", lash="#2A1712", lashes=0, look=(-.004, -.003), big=1.04, pupil=.68, line=.0052)
    for s, up in ((-1, .0), (1, .013)):  # one brow up: he is measuring you
        brow(pim, front, HAIR, [(s * .046, .102 + up * .5), (s * .072, .119 + up), (s * .104, .117 + up), (s * .132, .096 + up * .4)], .0135, lift=.005)
    t = np.linspace(-1, 1, 17)
    pim.add("head", "#6E3022", front.line(np.c_[.056 * t + .004, -.071 + .014 * t**2 + .006 * t], .0040 * (1 - .5 * t**2), .0012, 6), "satin")
    pim.add("head", "#BE7048", front.line(np.c_[.028 * t, -.084 + .004 * t**2], .0042 * (1 - .8 * t**2), -.0006, 5), "skin")
    for u, v in ((.078, -.020), (.100, -.012), (.120, -.024), (.094, -.036), (.020, .006)):
        for s in (-1, 1):
            pim.add("head", "#7C3D22", front.dot(s * u + .003 * (s > 0), v + .004 * s, .0040, .0012, sides=6), "skin")


CROWN, ROUND = A([0, 1.075, .030]), A([.196, .186, .184])


def mop():
    cap = cut(.03, blend(.03, egg(CROWN, ROUND), egg((0, .97, .070), (.160, .100, .118))), egg((0, 1.000, -.205), (.186, .168, .190)))
    pim.add("head", "#3A211D", skin(cap, (-.24, .84, -.20), (.24, 1.30, .25), .0135, 300), "cloth")
    rng = np.random.default_rng(493)
    comb = np.where(np.arange(7) % 2 == 0, 1.0, .92)

    def curl(p, out, way, size, color, steps=2):
        """A fat strand that leaves the scalp, arches over and hooks back in at its tip."""
        out = unit(A(out, float))
        way = unit(A(way, float) - out * (A(way) @ out))
        k = size / .05
        path = [(-.050, -.022), (.006, -.026), (.040, .002), (.044, .040), (.020, .066), (-.004, .056)]
        q = smooth_path(A([A(p) + out * a * k + way * b * k for a, b in path]), steps)
        w = np.interp(np.linspace(0, 1, len(q)), [0, .2, .5, .78, 1], [.008, .033, .0345, .026, .008]) * k
        pim.add("head", color, sweep(q, w, w * .84, 7, np.cross(out, way)), "satin", lambda a, n: np.resize(comb, len(a)))
    # The fringe, set by hand: tips hook down over the brow, no two the same way.
    fringe = [((-.036, 1.226, -.150), (.5, -.9, 0), .057), ((.044, 1.232, -.146), (-.35, -1, 0), .060), ((-.112, 1.204, -.120), (-.4, -.9, 0), .054), ((.118, 1.206, -.116), (.7, -.7, 0), .055),
              ((-.170, 1.140, -.075), (-.1, -1, -.2), .050), ((.172, 1.142, -.072), (.1, -1, -.2), .050), ((-.080, 1.216, -.140), (.25, -1, 0), .052), ((.084, 1.214, -.138), (-.2, -1, 0), .050), ((-.146, 1.172, -.104), (.1, -1, 0), .048), ((.150, 1.170, -.102), (-.1, -1, 0), .048),
              ((-.188, 1.070, -.020), (0, -1, -.3), .040), ((.188, 1.070, -.020), (0, -1, -.3), .040),
              ((-.196, 1.128, .020), (0, -1, .35), .056), ((.196, 1.128, .020), (0, -1, .35), .056), ((-.200, 1.060, .066), (0, -.8, .8), .050), ((.200, 1.060, .066), (0, -.8, .8), .050)]
    placed = []
    for i, (p, way, size) in enumerate(fringe):
        out = unit((A(p) - CROWN) / ROUND**2)
        curl(p, out + [0, 0, -.25], way, size, HAIR_LIT if i % 3 == 1 else HAIR)
        placed.append((A(p), size))
    n = 420
    count = 0
    for i in range(n):
        y = 1 - 2 * (i + .5) / n
        a = i * 2.39996
        d = A([cos(a) * (1 - y * y)**.5, y, sin(a) * (1 - y * y)**.5])
        p = CROWN + d * ROUND
        if p[1] < .955 or (p[2] < -.04 and p[1] < 1.225) or (p[2] < .070 and p[1] < 1.060):
            continue
        size = (.055 + .013 * rng.random()) * (.86 if p[1] < 1.03 else 1)
        if all(np.linalg.norm(p - q) > .60 * (size + s) for q, s in placed):
            placed.append((p, size))
            out = unit(d / ROUND) + rng.normal(size=3) * .18
            side = np.cross(out, Y) * rng.choice([-1, 1]) * rng.uniform(.3, 1.3)
            curl(p, out, side + A([0, -1.0, 0]) + rng.normal(size=3) * .3 + (A([0, 0, -.6]) if p[1] > 1.2 else 0), size, HAIR_LIT if count % 3 == 0 else HAIR)
            count += 1


def shirt():
    solid = cut(.010, creased(BODY, [((-.15, .70, -.06), (-.09, .62, -.13), .014, .005), ((.15, .70, -.06), (.09, .63, -.13), .014, .005), ((-.11, .66, .12), (.02, .60, .14), .018, .006), ((.12, .68, .11), (.05, .60, .14), .016, -.005)]),
                egg((0, .800, -.02), (.062, .05, .07)))
    solid = keep(.01, solid, lambda p: .53 - p[:, 1])
    pim.add("torso", TEAL, skin(solid, (-.21, .50, -.19), (.21, .83, .19), .0100, 640))
    # A soft collar, open at the front, folded down over the shoulders.
    n = 41
    a = np.linspace(-pi / 2 + .20, 1.5 * pi - .20, n)
    d = np.c_[np.cos(a), np.zeros(n), np.sin(a)]
    front = np.exp(-((np.minimum(a + pi / 2, 1.5 * pi - a) - .42) / .30)**2)
    dip = np.exp(-((np.minimum(a + pi / 2, 1.5 * pi - a) - .20) / .45)**2)
    top = d * [.071, 0, .066] + [0, .806, .006] - Y * (dip * .034)[:, None]
    low = np.interp(front, [0, 1], [.100, .122])
    edge = d * np.c_[low, low * 0, low * .92] + [0, .760, .004] - Y * (front * .036)[:, None]
    for _ in range(8):
        edge = edge - (slope(BODY, edge, 3e-3) * (BODY(edge) - .010)[:, None]) * .8
    mid = (top * .45 + edge * .55) + unit(d + Y * .9) * .013
    pim.add("torso", TEAL, cloth(np.stack([top, top * .6 + mid * .4 + Y * .006, mid, edge], 0), .0065))
    out = unit(np.gradient(edge, axis=0))
    out = unit(np.cross(out, mid - edge))
    out *= np.sign((out * (d + Y)).sum(1))[:, None]
    q = edge * .82 + mid * .18 + out * .0072
    for i in range(0, n - 1):
        t = q[i] + (q[i + 1] - q[i]) * A([.2, .5, .8])[:, None]
        pim.add("torso", "#8FC4BE", thread(t, np.repeat(out[i:i + 1], 3, 0), .0015))


def overalls():
    folds = [((-.13, .50, -.10), (-.02, .43, -.15), .016, .006), ((.13, .50, -.10), (.03, .44, -.15), .016, .006), ((-.12, .47, .10), (.0, .42, .14), .016, .006), ((.12, .47, .10), (.0, .42, .14), .016, .006)]
    pim.add("torso", YELLOW, skin(creased(SLACKS, folds), (-.21, .31, -.19), (.21, .62, .19), .0095, 860))
    bib = poly([(-.098, -.010), (.098, -.010), (.076, .122), (-.076, .122)], .014, 3)
    pim.add("torso", YELLOW, FRONT.inlay(bib, .0145, .07, (0, .45, .75)))
    pim.add("torso", THREAD, FRONT.stitches([(-.089, .002), (-.069, .114), (.069, .114), (.089, .002)], .0017, .35, .0150, .0148))
    # The waist seam goes all the way round.
    mid, out = ring_on(SLACKS, (0, .555, 0), n=49)
    pim.add("torso", YELLOW_DARK, loop(mid + out * .001, .0036, .0026, 4, Y))
    for y in (.542,):
        mid, out = ring_on(SLACKS, (0, y, 0), n=49)
        for i in range(48):
            q = mid[i] + (mid[i + 1] - mid[i]) * A([.2, .5, .8])[:, None]
            pim.add("torso", THREAD, thread(q, np.repeat(out[i:i + 1], 3, 0), .0017))
    # Bib pocket: flap, two studs, and a second crayon that never made it back to the box.
    pocket = poly([(-.050, .008), (.050, .008), (.047, .076), (-.047, .076)], .012, 3)
    at, rot = FRONT.frame(-.024, .080)
    stick(pim, "torso", "#3F7FA8", at - rot @ Z * .021, rot @ spin(.14) @ yaw(pi), .062, .0085)
    pim.add("torso", YELLOW, FRONT.inlay(pocket, .0215, .12, (0, .45, .75), bulge=.004, base=.004))
    flap = poly([(-.053, .050), (0, .040), (.053, .050), (.051, .082), (-.051, .082)], .007, 2)
    pim.add("torso", YELLOW, FRONT.inlay(flap, .0310, .12, (0, .6), base=.002))
    pim.add("torso", THREAD, FRONT.stitches([(-.047, .054), (0, .045), (.047, .054)], .0016, .35, .0135, .0335))
    for s in (-1, 1):
        pim.add("torso", BRASS, FRONT.dot(s * .031, .063, .0075, .0375, sides=9, base=.030), "metal")
    # Straps: up the front, over the shoulder, and crossed behind.
    for s in (-1, 1):
        line = [(s * .066, .690, -.16), (s * .082, .745, -.13), (s * .096, .810, -.05), (s * .092, .815, .05), (s * .062, .735, .15), (s * .008, .645, .17), (-s * .055, .565, .17)]
        p, n = hugged(BODY, line, .009 + .003 * (s > 0), 6)
        pim.add("torso", YELLOW, sweep(p, .0205, .0062, 8, n))
        for k in (-1, 1):
            side = unit(np.cross(np.gradient(p, axis=0), n))
            e = p + side * k * .0145 + n * .0052
            for i in range(0, len(e) - 2, 3):
                pim.add("torso", THREAD, thread(e[i:i + 3], n[i:i + 3], .0015))
        buckle(pim, "torso", BRASS, moved_frame(FRONT.frame(s * .066, .120), .024), .050, .040, .0052)
        pim.add("torso", BRASS, FRONT.dot(s * .066, .096, .0100, .0250, sides=10, base=.012), "metal")
    for s in (-1, 1):  # side buttons at the hip
        hip = Face.on(SLACKS, (0, .51, 0), yaw(-s * 1.15))
        for v in (.0, .030):
            pim.add("torso", BRASS, hip.dot(0, v, .0078, .0050, sides=9), "metal")
    back = Face.on(SLACKS, (0, .47, 0), yaw(pi))
    for s in (-1, 1):
        o = poly([(s * .070 - .040, .040), (s * .070 + .040, .040), (s * .070 + .036, -.022), (s * .070, -.042), (s * .070 - .036, -.022)], .008, 2)
        pim.add("torso", YELLOW, back.inlay(o, .0075, .12, (0, .6)))
        pim.add("torso", THREAD, back.stitches(closed(o.mean(0) + (o - o.mean(0)) * .84), .0016, .35, .0145, .0080))


def even(outline, n):
    """The same outline with n points spread evenly along it."""
    o = closed(outline)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]
    t = np.arange(n) / n * far[-1]
    return np.c_[np.interp(t, far, o[:, 0]), np.interp(t, far, o[:, 1])]


def moved_frame(place, out):
    at, rot = place
    return at - rot @ Z * out, rot


def stick(person, part, color, at, rot, long, r):
    """A stubby crayon: paper sleeve with a dark band at each end and a blunt wax tip, pointing up its own Y."""
    wax = [(r * .80, long * .34), (r * .80, long * .40), (r * .46, long * .54), (r * .22, long * .575), (0, long * .58)]
    person.add(part, color, turn([(0, -long * .43), (r * .74, -long * .43), (r * .82, -long * .40), (r * .82, -long * .35)] + wax[:1], 12, rot, at), "satin")
    person.add(part, color, turn(wax, 12, rot, at), "satin")
    shade = "#%02X%02X%02X" % tuple(int(c * .68) for c in hex_rgb(color))
    person.add(part, color, turn([(r * .8, -long * .37), (r, -long * .365), (r, long * .355), (r * .8, long * .36)], 12, rot, at), "cloth")
    for v in (-.30, .29):
        person.add(part, shade, turn([(r * .99, long * (v - .025)), (r * 1.05, long * (v - .02)), (r * 1.05, long * (v + .02)), (r * .99, long * (v + .025))], 12, rot, at), "cloth")


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .088
    k = s * .010
    slack = blend(.03, limb([(x - k * .3, .455, .0), (x + k * .5, .36, .0), (x + k, .24, .004), (x + k, .185, .014)], [.094, .094, .086, .086]), egg((x + k, .255, -.030), (.076, .055, .064)))
    slack = creased(slack, [((x - .08, .315, -.05), (x + .05, .295, -.10), .011, .006), ((x + .08, .215, -.05), (x - .04, .200, -.09), .011, -.007), ((x - .08, .30, .05), (x + .07, .27, .08), .013, .007),
                            ((x + .08, .25, .05), (x - .05, .22, .08), .012, -.006), ((x - .08, .375, -.05), (x + .04, .355, -.09), .011, .005)])
    slack = keep(.012, slack, lambda p: .170 - p[:, 1], lambda p: p[:, 1] - .455)
    pim.add(part, YELLOW, skin(slack, (x - .13, .15, -.14), (x + .13, .47, .13), .0088, 680))
    side = Face.on(slack, (x + k, .30, 0), yaw(-s * pi / 2))
    pim.add(part, YELLOW_DARK, side.line([(0, .10), (.002, .04), (0, -.03), (-.002, -.10)], .0022, .0, 4))
    pim.add(part, THREAD, side.stitches([(.010, .10), (.012, .04), (.010, -.03), (.008, -.10)], .0016, .35, .0145, .0006))
    # A patch on each knee, sewn on by somebody who maps better than she sews.
    knee = Face.on(slack, (x + k, .262, 0), yaw(-s * .10))
    rough = poly([(-.044, -.036), (.040, -.041), (.045, .034), (-.040, .040)], .010, 2)
    rough = even(tilted(rough, (0, 0), s * .16), 32)
    color = CREAM if s < 0 else SAGE
    pim.add(part, color, knee.inlay(rough, .0065, .10, (0, .5, .8), bulge=.002), "cloth", lambda p, n: 1 + .07 * np.sin(p[:, 0] * 420) * np.sin(p[:, 1] * 420))
    far = closed(rough)
    total = np.r_[0, np.cumsum(np.linalg.norm(np.diff(far, axis=0), axis=1))]
    for i in range(14):
        t = (i + .5) / 14 * total[-1]
        q = A([np.interp(t, total, far[:, j]) for j in (0, 1)])
        out = q / np.linalg.norm(q)
        pim.add(part, THREAD if s > 0 else "#A9762B", knee.line([q * .82, q * .95, q + out * .0085], A([.0021, .0026, .0018]), A([.0066, .0072, .0012])[:, None], 5))
    cuffed(pim, part, YELLOW, (x + k, .176, .018), Y, .088, .052, .0125, wobble=.0022, seed=3 + s, sides=24)
    for i in range(20):
        a = i * 2 * pi / 20 + A([.05, .13, .21])
        o = np.c_[np.cos(a), np.zeros(3), np.sin(a)]
        pim.add(part, THREAD, thread(A([x + k, .188, .018]) + o * .1005, o, .0017))
    boot(pim, part, x + k, s, .94, .92, .166, BOOT, "#3A2419", "#C08A4C", CREAM, BRASS, toe_out=.16, tris=460)


def sleeve(s, a, elbow, wrist, part):
    """A shirt sleeve rolled above the elbow, a bare forearm, and the way it points."""
    a, elbow, wrist = A(a, float), A(elbow, float), A(wrist, float)
    end = a + (elbow - a) * .86
    solid = limb([a, a + (end - a) * .5, end], [.066, .066, .062])
    solid = creased(solid, [(a + (end - a) * .45 + [s * .05, .04, -.05], a + (end - a) * .75 + [-s * .04, 0, -.06], .012, .006), (a + (end - a) * .4 + [s * .05, .04, .05], a + (end - a) * .8 + [-s * .02, -.02, .06], .013, .006)])
    pim.add(part, TEAL, skin(solid, np.minimum(a, end) - .10, np.maximum(a, end) + .10, .0092, 420))
    way = unit(elbow - a)
    cuffed(pim, part, TEAL, end - way * .006, way, .064, .046, .0120, wobble=.0022, seed=9 + s, sides=22)
    cuffed(pim, part, TEAL_DARK, end - way * .036, way, .064, .008, .0040, sides=18)
    return limb([end, elbow, elbow + (wrist - elbow) * .5, wrist], [.046, .047, .043, .036])


def arms():
    # Left: the map held up by its bottom edge, thumb in front, fingers behind.
    wrist = A([-.300, .612, -.200])
    fore = sleeve(-1, (-.150, .722, .008), (-.262, .575, -.020), wrist, "arm_l")
    rot = np.column_stack([-Z, -Y, -X]) @ yaw(0)
    grip = blend(.02, moved(hand(1.30, (.06, .04, .06, .10), .95, .10, -1, 1.18), wrist, spin(-.05) @ rot), fore)
    pim.add("arm_l", SKIN, skin(grip, (-.40, .50, -.32), (-.18, .78, .06), .0068, 1000), "skin")
    chart(A([-.338, .782, -.244]))
    # Right: a red crayon in a small fist, ready.
    wrist = A([.292, .650, -.150])
    fore = sleeve(1, (.150, .722, .008), (.268, .575, -.010), wrist, "arm_r")
    rot = spin(-.16) @ pitch(-.35) @ np.column_stack([X, Z, -Y])
    fist = blend(.02, moved(hand(1.30, (.86, .92, .94, .98), .85, .02, 1, 1.18), wrist, rot), fore)
    pim.add("arm_r", SKIN, skin(fist, (.16, .50, -.32), (.40, .76, .08), .0066, 1000), "skin")
    at = rot @ (A([-.032, -.083, -.022]) * 1.3) + wrist
    stick(pim, "arm_r__Crayon", CRAYON, at, rot @ pitch(-pi / 2), .175, .0150)


def chart(at):
    """The map: four soft folds, a wandering route, a cross, a soup bowl and a friendly question mark."""
    part = "arm_l__Map"
    rot = yaw(.16) @ pitch(-.10) @ spin(.07)
    wide, high = .118, .108

    def fold(u):
        return np.abs(((u / wide * 2 + 2) % 2) - 1) * .020 - .010

    def bend(u, v):
        return fold(u) + .010 * (v / high)**2 * (u / wide) - .006 * np.sin(v / high * 3)

    def place(u, v, lift=0.0):
        u, v = A(u, float), A(v, float)
        return np.stack([u, v, bend(u, v) - lift], -1) @ rot.T + at
    us, vs = np.linspace(-wide, wide, 17), np.linspace(-high, high, 7)
    ragged = 1 + .018 * np.sin(np.arange(17) * 2.3)
    grid = np.stack([place(us, np.full(17, v) * (ragged if abs(v) > high * .9 else 1)) for v in vs])
    pim.add(part, PAPER, cloth(grid, .0032), "cloth", lambda p, n: np.where(np.abs(((((p - at) @ rot)[:, 0] / wide * 2 + 2) % 1)) < .02, .86, 1.0))
    face = -rot @ Z

    def draw(points, r, color, steps=2, lift=.0030):
        q = smooth_path(np.c_[A(points, float), np.zeros(len(points))], steps)
        p = place(q[:, 0], q[:, 1], lift)
        pim.add(part, color, sweep(p, r, .0011, 5, np.repeat(face[None], len(p), 0)))
    # -X is the right-hand side for whoever looks at him, so the drawing runs the other way round.
    draw([(.092, -.052), (.070, -.022), (.036, -.036), (.012, .004), (.040, .036), (.012, .060), (-.030, .040)], .0042, CRAYON, 4)
    for a, b in (((-.062, .024), (-.036, .056)), ((-.036, .024), (-.062, .056))):
        draw([a, b], .0052, CRAYON, 2, .0036)
    for r in (.022, .012):  # the hill
        draw([(.070 + r * cos(t), .066 + r * .62 * sin(t)) for t in np.linspace(0, 2 * pi, 13)], .0022, "#3F7FA8", 1)
    draw([(-.034, -.030), (-.090, -.030), (-.084, -.052), (-.070, -.064), (-.054, -.064), (-.040, -.052), (-.034, -.030)], .0032, "#4F8A4B", 3, .0040)  # lunch
    for u in (-.052, -.071):
        draw([(u, -.022), (u + .005, -.014), (u - .004, -.006), (u + .001, .002)], .0022, "#4F8A4B", 2)
    draw([(.004, -.026), (-.004, -.016), (-.014, -.022), (-.012, -.034), (-.003, -.042), (-.003, -.052)], .0034, "#7A4A8C", 2, .0036)
    draw([(-.003, -.064), (-.003, -.069)], .0046, "#7A4A8C", 1, .0036)


head()
mop()
shirt()
overalls()
arms()
for one in (-1, 1):
    leg(one)
TALL = 1.06  # an inch over Tibby, a head under his mother
pim.joints = {k: v * TALL for k, v in pim.joints.items()}
for bit in pim.bits:
    bit[2] = bit[2] * TALL
pim.write()
