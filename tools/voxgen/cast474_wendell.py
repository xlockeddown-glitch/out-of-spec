"""Wendell: the keeper of B Shift's forms. Tall, thin and anxious, white hair swept back, round brass glasses,
a brass ruler held upright well out to his side and a stack of cards on his other hand."""
from cast474_kit import *

SKIN, WARM, INNER = "#E3A27C", "#D8644C", "#B26A4C"
HAIR, HAIR_LIT, HAIR_DARK = "#EDE8DF", "#FBF8F1", "#CFC8BE"
BRASS, BRASS_DARK, CARD, CARD_DARK = "#C9962F", "#6E4A1A", "#F1E6CC", "#D9C49C"

RULE = A([.462, 1.000, -.215])  # The middle of the ruler.
wendell = Person("wendell", {"torso": (0, .500, 0), "head": (0, 1.130, 0), "arm_l": (-.170, 1.020, 0), "arm_r": (.170, 1.020, 0),
                             "leg_l": (-.096, 0, 0), "leg_r": (.096, 0, 0), "arm_r__Ruler": tuple(RULE), "arm_l__Cards": (-.150, .905, -.330)})

BODY = blend(.04, trunk([(.40, .08, .08, .010), (.44, .135, .112, .010), (.51, .160, .134, .010), (.60, .160, .134, .006), (.70, .148, .124, .004), (.80, .144, .118, .004), (.90, .154, .118, .004),
                         (.99, .152, .104, .008), (1.045, .108, .084, .010), (1.10, .060, .060, .006)], 2.15), limb([(-.128, 1.012, .006), (.128, 1.012, .006)], [.058, .058]))
BODY = Quick(BODY, (-.26, .36, -.22), (.26, 1.16, .22), .010)
WAIST, CUT, HEM = .780, .480, .190
LEG = ([(.084, .60, .004), (.096, .49, -.002), (.114, .345, -.012), (.120, .200, .002)], [.090, .096, .088, .098])
WHOLE = Quick(trousers(BODY, LEG, WAIST, .05, .012, [
    ((.03, .485, -.10), (.15, .515, -.11), .013, -.007), ((.05, .445, -.11), (.18, .455, -.08), .013, .007), ((.04, .265, -.10), (.19, .280, -.08), .013, -.010),
    ((.06, .238, -.11), (.22, .246, -.05), .012, .008), ((.21, .32, -.04), (.17, .270, -.10), .012, .008), ((.04, .28, .08), (.19, .265, .08), .014, -.010),
    ((.05, .46, .10), (.17, .48, .08), .014, -.007)]), (-.28, .10, -.24), (.28, .88, .24), .010)
OVER = Quick(blend(.025, BODY, *[limb([(s * .146, 1.018, .004), (s * .215, .955, .000)], [.066, .072]) for s in (-1, 1)]), (-.28, .66, -.22), (.28, 1.16, .22), .010)

# A long face: high forehead, narrow jaw, a chin of its own.
SKULL = blend(.09, egg((0, 1.400, .012), (.164, .176, .164)), egg((-.054, 1.262, -.045), (.092, .084, .100)),
              egg((.054, 1.262, -.045), (.092, .084, .100)), egg((0, 1.192, -.066), (.066, .052, .070)))
MID = (0, 1.400, .02)
add = tresses(wendell, MID)


def spot(face, u, v, lift):
    p, n = face.at(u, v)
    return p[0] + n[0] * lift


def head():
    nose = blend(.012, egg((0, 1.296, -.208), (.031, .029, .036)), egg((0, 1.342, -.178), (.017, .046, .022), pitch(.25)), *[egg((s * .022, 1.291, -.190), (.016, .015, .018)) for s in (-1, 1)])
    whole = blend(.022, blend(.010, SKULL, nose), limb([(0, 1.05, .010), (0, 1.22, .004)], [.054, .057]))
    whole = creased(whole, [((s * .050, 1.290, -.19), (s * .086, 1.236, -.16), .010, -.0035) for s in (-1, 1)] + [((s * .018, 1.17, -.07), (s * .026, 1.09, -.05), .010, .003) for s in (-1, 1)])
    wendell.add("head", SKIN, skin(whole, (-.21, 1.01, -.27), (.21, 1.60, .21), .0086, 1500), "skin",
                blushed(SKIN, WARM, [((.098, 1.280, -.13), [.050, .038, .1], .50, 3), ((0, 1.294, -.236), [.034, .030, .034], .50, 4)]))
    for s in (-1, 1):
        ear(wendell, SKIN, INNER, (.180, 1.338, .006), 1.24, s)
    face = Face.on(SKULL, (0, 1.370, 0))
    Eyes(wendell, face, .068, -.005, .037, .042, iris="#5F83A0", ink="#1B2430", lash="#5A4238", lashes=0, look=(.004, -.002), lid=.95, big=1.0, pupil=.60, line=.0050)
    for s in (-1, 1):  # Worry, in three lines.
        wendell.add("head", "#B26F4E", face.line([(s * .040, -.054), (s * .064, -.061), (s * .092, -.055)], A([.0006, .0024, .0006]), .0004, 4), "skin")
    for y, w in ((.106, .050), (.128, .036)):
        wendell.add("head", "#BC7A58", face.line([(-w, y - .004), (-w * .4, y + .003), (0, y), (w * .4, y + .003), (w, y - .004)], A([.0004, .0020, .0014, .0020, .0004]), .0002, 4), "skin")
    # Bushy brows, combed outward, lifted in the middle.
    for s in (-1, 1):
        for i, (u, v, long, lift, drop, size) in enumerate(((.020, .076, .070, .026, .040, .027), (.038, .076, .070, .018, .048, .029), (.018, .064, .060, .014, .018, .022), (.066, .066, .052, .008, .042, .024))):
            pts = [spot(face, s * (u + long * t), v + lift * sin(pi * min(1, t * .8)) - drop * t * t, .007 + .011 * sin(pi * t)) for t in np.linspace(0, 1, 5)]
            add((HAIR, HAIR_LIT, HAIR_LIT, HAIR)[i], pts, size, .60, 2, 7, root=.42, tip=.05, belly=.4)
    # A small mouth pressed thin under the moustache.
    wendell.add("head", "#8E4632", face.line([(-.030, -.152), (-.012, -.151), (.012, -.152), (.030, -.150)], A([.0012, .0044, .0044, .0012]), .001, 6), "satin")
    return face


def glasses(face):
    rings = []
    a = np.linspace(0, 2 * pi, 29)[:-1]
    for s in (-1, 1):
        c = A([s * .069, 1.361, -.186])
        rot = yaw(-s * .24)
        ring = c + np.c_[.0525 * np.cos(a), .0525 * np.sin(a), 0 * a] @ rot.T
        ring = np.vstack([ring, ring[:1]])
        wendell.add("head", BRASS, loop(ring, .0050, sides=6, normal=rot @ Z), "metal")
        rings.append((c, rot))
        hinge = c + rot @ A([s * .054, .008, 0])
        wendell.add("head", BRASS, sweep(smooth_path(A([hinge, hinge + [s * .020, .002, .016], [s * .186, 1.372, -.070], [s * .192, 1.372, .010], [s * .190, 1.340, .042]]), 4), .0040, None, 5), "metal")
        # The light in the glass.
        for k, (u, w) in enumerate(((-.022, .0036), (-.012, .0018))):
            p = c + (A([(u - .008, .014, -.004), (u + .012, .036, -.004)])) @ rot.T
            wendell.add("head", "#FFFFFF", sweep(p, w, .0008, 4, rot @ -Z), "gloss")
    b = [rings[0][0] + rings[0][1] @ A([.052, .006, 0]), A([0, 1.376, -.212]), rings[1][0] + rings[1][1] @ A([-.052, .006, 0])]
    wendell.add("head", BRASS, sweep(smooth_path(A(b), 5), .0048, None, 5), "metal")


def moustache(face):
    # Two full wings, combed from the middle, drooping past the corners.
    for s in (-1, 1):
        for i, (v, long, drop, size, out) in enumerate(((-.098, .072, .034, .034, .014), (-.108, .092, .056, .036, .012), (-.118, .080, .062, .032, .008), (-.092, .050, .014, .024, .020))):
            pts = []
            for t in np.linspace(0, 1, 6):
                u = .003 + long * t
                w = v + .010 * sin(pi * min(1, t * 1.5)) - drop * t**1.8
                pts.append(spot(face, s * u, w, out * (.55 + .8 * sin(pi * t))))
            add((HAIR_LIT, HAIR, HAIR_DARK, HAIR_LIT)[i], pts, size, .60, 2, 8, root=.45, tip=.06, belly=.45)


def hair():
    cap = cut(.03, blend(.05, egg((0, 1.424, .035), (.184, .172, .184)), egg((0, 1.320, .076), (.160, .115, .118))), egg((0, 1.375, -.205), (.200, .185, .215)))
    wendell.add("head", HAIR_DARK, skin(cap, (-.22, 1.17, -.17), (.22, 1.62, .24), .0130, 240), "satin")
    # Swept up from a side parting, over and back, wave upon wave.
    dome, on = (.180, .168, .180), (0, 1.424, .035)
    comb = lambda s0, e0, s1, e1, size, color, puff, bow, **k: combed(wendell, (sin(s0) * cos(e0), sin(e0), -cos(s0) * cos(e0)), (sin(s1) * cos(e1), sin(e1), -cos(s1) * cos(e1)), on, dome, size, color, add,
                                                                      puff=puff, bow=bow, **{"n": 6, "steps": 2, "flat": .58, "root": .45, "tip": .08, "belly": .5, "tip_out": .03, **k})
    comb(-.62, .62, -1.90, .22, .050, HAIR_LIT, .026, .22, tip_out=.05)
    comb(-.66, .80, -2.30, .14, .054, HAIR, .032, .12, tip_out=.05)
    comb(-.74, 1.04, -2.75, .02, .058, HAIR_LIT, .026, .02)
    comb(-.34, .56, 1.62, .22, .054, HAIR, .034, -.10, tip_out=.045)
    comb(-.36, .66, 1.90, .22, .062, HAIR_LIT, .056, -.18, tip_out=.05)
    comb(-.42, .80, 2.25, .14, .060, HAIR, .054, -.14, tip_out=.05)
    comb(-.50, .98, 2.62, .06, .062, HAIR_LIT, .044, -.06)
    comb(-.60, 1.16, 3.05, .00, .062, HAIR, .034, .0)
    for s1, color in ((-2.60, HAIR), (2.85, HAIR_LIT)):  # Down the back of the head.
        comb(s1 * .92, 1.05, s1, -.30, .062, color, .020, .06, n=5)
    # Over the ears, three fluffy tufts a side, blown back.
    for s in (-1, 1):
        for i, (y, z, color, size, up) in enumerate(((1.462, -.095, HAIR_LIT, .046, .030), (1.424, -.080, HAIR, .046, .012), (1.386, -.050, HAIR_LIT, .036, .000))):
            add(color, [(s * .150, y, z), (s * .182, y + .012 + up * .4, z + .036), (s * .204, y + .010 + up * .8, z + .090), (s * .206, y - .008 + up, z + .146), (s * .212, y + .006 + up, z + .196)], size, .55, 2, tip=.05, belly=.5, root=.35)
        for i, (x, y0, y1, color) in enumerate(((.176, 1.380, 1.270, HAIR), (.140, 1.400, 1.232, HAIR_LIT), (.084, 1.390, 1.214, HAIR))):
            zz = .020 + .19 * np.sqrt(max(0, 1 - (x / .196)**2))
            add(color, [(s * x, y0, zz), (s * x * 1.04, (y0 * .6 + y1 * .4), zz + .014), (s * x, y0 * .25 + y1 * .75, zz + .006), (s * (x * .95 + .012), y1, zz + .018)], .050, .55, 2, tip=.08, belly=.5, root=.4)
    add(HAIR, [(0, 1.390, .206), (0, 1.310, .218), (.004, 1.250, .206), (-.012, 1.208, .214)], .050, .55, 2, tip=.08, belly=.5, root=.4)
    # One wave that will not lie down.
    add(HAIR_LIT, [(-.050, 1.580, -.060), (-.062, 1.628, -.070), (-.040, 1.664, -.058), (.004, 1.672, -.036), (.022, 1.690, -.024)], .034, .6, 2, tip=.05, root=.45)


def shirt():
    top = keep(.004, BODY, lambda p: WAIST - .02 - p[:, 1])
    top = creased(top, [((s * .14, .95, -.06), (s * .06, .90, -.12), .013, .004) for s in (-1, 1)] + [((s * .14, .86, .05), (s * .08, .90, .11), .014, -.004) for s in (-1, 1)])
    wendell.add("torso", SHIRT, skin(top, (-.22, .75, -.17), (.22, 1.13, .17), .0098, 500))
    face = look(BODY, (0, .95, 0))
    placket(wendell, "torso", SHIRT, face, 0, .040, .100, half=.013)
    collar(wendell, "torso", SHIRT, BODY, .068, 1.098, fall=.052, point=.050, opening=.22, lift=.012, t=.011, seam=SHIRT_DARK)


def slab(who, part, color, mid, half, r, rot, finish="cloth", seg=3):
    """A flat piece with round corners, standing on `mid`, `half` its half sizes (x, y thick, z)."""
    o = poly([(-half[0], -half[2]), (half[0], -half[2]), (half[0], half[2]), (-half[0], half[2])], r, seg)
    n = len(o)
    lay_ = lambda y: np.c_[o[:, 0], np.full(n, y), o[:, 1]]
    out = unit(np.c_[np.sign(o[:, 0]) * (np.abs(o[:, 0]) > half[0] - r), np.zeros(n), np.sign(o[:, 1]) * (np.abs(o[:, 1]) > half[2] - r)] + 1e-9)
    pos = np.vstack([lay_(half[1]), lay_(-half[1]), lay_(half[1]), lay_(-half[1])])
    nor = np.vstack([np.tile(Y, (n, 1)), np.tile(-Y, (n, 1)), out, out])
    tri = [(0, i, i + 1) for i in range(1, n - 1)] + [(n, n + i, n + i + 1) for i in range(1, n - 1)]
    for i in range(n):
        j = (i + 1) % n
        tri += [(2 * n + i, 2 * n + j, 3 * n + j), (2 * n + i, 3 * n + j, 3 * n + i)]
    tri = A(tri)
    f = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    flip = (f * nor[tri].mean(1)).sum(1) < 0
    tri[flip] = tri[flip][:, ::-1]
    who.add(part, color, (pos @ rot.T + mid, nor @ rot.T, tri), finish)


def ruler_arm():
    a, b, w = A([.150, 1.014, .004]), A([.330, .872, .030]), A([.500, .960, -.108])
    way = long_sleeve(wendell, 1, a, b, w, (.060, .064, .060, .058, .046), .0098, 440)
    grip = moved(hand(1.32, (.72, .74, .77, .82), .42, .045, 1, 1.18), w + way * .018, aim((-.06, .10, -1), (-1, 0, .06), 1))
    c = w + [-.02, .0, -.07]
    wendell.add("arm_r", SKIN, skin(blend(.014, grip, limb([w, w + way * .03], [.036, .035])), c - [.10, .10, .12], c + [.10, .11, .10], .0058, 950), "skin")
    part, rot = "arm_r__Ruler", pitch(pi / 2)
    high, half = .345, .031
    turned = roll(-.05)
    slab(wendell, part, BRASS, RULE, (half, .0052, high), .012, turned @ rot, "metal")
    front = lambda x, y, z=-.0056: RULE + turned @ A([x, y, z])
    for i in range(23):  # Every fifth mark is long.
        y = -high + .030 + i * (2 * high - .085) / 22
        long = .030 if i % 5 == 0 else .015
        wendell.add(part, BRASS_DARK, sweep(A([front(half - .002, y), front(half - long, y)]), .0019, .0008, 4, -Z))
    for x in (-1, 1):
        wendell.add(part, "#E7C063", sweep(A([front(x * half, -high + .012, 0), front(x * half, high - .012, 0)]), .0030, .0066, 5, -Z), "metal")
    a_ = np.linspace(0, 2 * pi, 15)
    for z in (-.0060, .0060):
        ring = A([front(.013 * cos(t), high - .026 + .013 * sin(t), z) for t in a_])
        wendell.add(part, "#E7C063", loop(ring, .0028, sides=5, normal=Z), "metal")
        disc = A([front(.011 * cos(t), high - .026 + .011 * sin(t), z) for t in a_[:-1]])
        mid = front(0, high - .026, z)
        n = len(disc)
        idx = [(n, i, (i + 1) % n) if z > 0 else (n, (i + 1) % n, i) for i in range(n)]
        wendell.add(part, "#3A2613", (np.vstack([disc, mid]), np.tile(Z * np.sign(z), (n + 1, 1)), A(idx)))


def card_arm():
    a, b, w = A([-.150, 1.014, .004]), A([-.290, .820, -.010]), A([-.225, .858, -.205])
    way = long_sleeve(wendell, -1, a, b, w, (.060, .064, .060, .058, .046), .0098, 500)
    under = aim((.42, .04, -.90), (.05, 1, .04), -1)
    palm = moved(hand(1.36, (.16, .18, .20, .26), .55, .075, -1, 1.18), w + way * .016 + [0, -.010, 0], under)
    c = w + [.03, .02, -.09]
    wendell.add("arm_l", SKIN, skin(blend(.014, palm, limb([w, w + way * .03], [.036, .035])), c - [.13, .09, .13], c + [.13, .09, .11], .0058, 900), "skin")
    rng = np.random.default_rng(4)
    base = A([-.168, .886, -.308])
    y = 0
    for i in range(9):
        t = .0068 if i < 8 else .0050
        rot = pitch(-.04) @ yaw(-.30 + rng.uniform(-.09, .09) + (.10 if i == 8 else 0))
        slab(wendell, "arm_l__Cards", (CARD, CARD_DARK)[i % 2] if i < 8 else "#FBF4E2", base + [rng.uniform(-.005, .005), y + t, rng.uniform(-.005, .005)], (.096, t, .066), .008, rot)
        y += t * 2 + .0008
    # The top card is a form: a heading, lines to fill in, a red stamp.
    top = base + [0, y + .0004, 0]
    rot = pitch(-.04) @ yaw(-.30 + .10)
    for x0, x1, z, c, r in ((-.070, .020, .040, "#54708A", .0040), (-.070, .070, .018, "#A99B80", .0016), (-.070, .070, .000, "#A99B80", .0016), (-.070, .030, -.018, "#A99B80", .0016), (-.070, .000, -.036, "#A99B80", .0016)):
        wendell.add("arm_l__Cards", c, sweep(A([[x0, 0, z], [x1, 0, z]]) @ rot.T + top, r, .0006, 4, rot @ Y))
    s = A([[.052 + .013 * cos(t), .0002, -.036 + .013 * sin(t)] for t in np.linspace(0, 2 * pi, 13)])
    wendell.add("arm_l__Cards", "#C0483A", loop(s @ rot.T + top, .0020, .0006, 4, np.tile(rot @ Y, (13, 1))))


brow_face = head()
glasses(brow_face)
moustache(brow_face)
hair()
shirt()
ruler_arm()
card_arm()
overalls(wendell, BODY, WHOLE, WAIST, CUT, (.968, .088), (.890, .060), [(.066, .968, -.13), (.080, 1.022, -.10), (.086, 1.074, -.03), (.086, 1.074, .04), (.066, 1.03, .10), (.022, .950, .13), (-.028, .872, .13)],
         (.888, .050, .048), .890, over=OVER, tris=780, box=(.27, .24))
for one in (-1, 1):
    trouser_leg(wendell, WHOLE, one, CUT, HEM, .110, .345, .455, .120, .104, .002, 1.04, 1.10, .15, tris=640, patch=.043, boot_tall=.200)
wendell.write()
