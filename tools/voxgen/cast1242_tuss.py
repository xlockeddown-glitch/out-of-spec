"""Tuss, a desert hopper with enormous ears: crawls where no one else fits and hears with the soles of two very long feet."""
from cast1242_kit import *
from cast474_kit import Quick, band, blushed, cuffed, lay, look, ring_on, trunk

FUR, FUR_DARK, FUR_LIT, PINK, NOSE = "#F4E0C2", "#4A6076", "#6C859A", "#F2A184", "#D9655A"
SUIT, SUIT_DARK, SUIT_LIT = "#6E9F3C", "#436B26", "#A3C766"
CREAM, CREAM_DARK, GOLD, GOLD_DARK = "#FFF6E6", "#CDB593", "#FFC653", "#B9802A"
TEAL, TEAL_DARK, MINT, STEEL, IRON_GREY = "#EC5B45", "#A5352B", "#FFE3B8", "#C3CBD0", "#66727C"
LEATHER, WOOD, LIP = "#8A5336", "#D9A066", "#8C3F3A"
SIDES = ((-1, "l"), (1, "r"))
rgb = lambda c: A(hex_rgb(c)) / 255
smooth = lambda x: (lambda k: k * k * (3 - 2 * k))(np.clip(x, 0, 1))

SHOULDER, ELBOW, WRIST = A([.148, .792, .000]), A([.240, .622, -.008]), A([.272, .492, -.048])
HIP, KNEE, ANKLE = A([.116, .385, .004]), A([.136, .225, -.012]), A([.138, .082, .030])
M = A([-1, 1, 1])
EARS = {s: (A([s * .128, 1.230, .030]), a) for s, a in ((-1, .98), (1, .66))}
TAIL, TUFT = A([0, .385, .185]), A([-.060, .470, .610])
WRENCH = A([.212, .470, .030])
KNOT = A([-.030, .898, .104])
hero = Hero("tuss", both({
    "torso": (0, .400, 0), "head": (0, .900, .000), "arm_l": SHOULDER * M, "fore_l": ELBOW * M, "hand_l": WRIST * M,
    "leg_l": HIP * M, "shin_l": KNEE * M, "foot_l": ANKLE * M}) | {
    "head__loose_EarLeft": EARS[-1][0], "head__loose_EarRight": EARS[1][0], "torso__loose_Tail": TAIL, "Tail__loose_Tuft": TUFT,
    "torso__loose_Wrench": WRENCH, "torso__loose_Knot": KNOT}, SUIT, SUIT_DARK, SUIT_LIT)
add = hero.add

BODY = blend(.06, trunk([(.265, .095, .090, .012), (.315, .182, .168, .012), (.39, .222, .204, .010), (.48, .222, .206, .004), (.57, .202, .184, .002), (.66, .172, .154, .002),
                         (.74, .146, .128, .002), (.81, .116, .102, .002), (.87, .082, .078, .002), (.91, .066, .064, .002)], 2.05), limb([(-.100, .778, .000), (.100, .778, .000)], [.060, .060]))
BODY = Quick(BODY, (-.38, .20, -.34), (.38, .98, .34))
DUNG = BODY.grown(.014)
SKULL = blend(.085, egg((0, 1.118, .016), (.216, .186, .188)), egg((-.112, 1.034, -.046), (.112, .092, .110)), egg((.112, 1.034, -.046), (.112, .092, .110)),
              egg((0, 1.026, -.118), (.088, .064, .100)))


def boxed(points, radii):
    p = A(points, float)
    return Quick(limb(p, radii), p.min(0) - .17, p.max(0) + .17)


def tube(points, radii, cell=.0112, tris=420, folds=()):
    p, r = A(points, float), np.broadcast_to(radii, len(points))
    solid = limb(p, r)
    return skin(creased(solid, folds) if folds else solid, p.min(0) - r.max() - .035, p.max(0) + r.max() + .035, cell, tris)


def fade(at, low=FUR, high=FUR_DARK):
    """A tint that runs from one fur color to the other; `at(points)` is 0 to 1."""
    a, b = rgb(low), rgb(high)
    return lambda p, n: a + (b - a) * smooth(at(p))[:, None]


def tuft(part, points, size, tint=None, color=FUR, flat=.62, normal=-Z, sides=7, steps=3):
    p = smooth_path(A(points, float), steps)
    w = size * np.interp(np.linspace(0, 1, len(p)), [0, .3, .65, .88, 1], [.66, 1, .88, .46, .06])
    add(part, color, sweep(p, w, w * flat, sides, normal), "cloth", tint)


def torso():
    add("torso", FUR, skin(BODY, (-.30, .20, -.28), (.30, .98, .28), .0120, 900), "cloth", fade(lambda p: (p[:, 2] + .2 * (p[:, 1] - .8)) / .10 + .1))
    # Dungarees: a round seat, a bib in front and a low back.
    top = lambda p: p[:, 1] - np.where(p[:, 2] < 0, np.interp(np.abs(p[:, 0]), [0, .088, .125, .155, .190, .24], [.745, .740, .660, .622, .600, .590]), np.interp(np.abs(p[:, 0]), [0, .100, .180, .24], [.652, .632, .600, .590]))
    add("torso", SUIT, skin(keep(.012, DUNG, lambda p: top(p) * .75), (-.30, .20, -.28), (.30, .84, .29), .0105, 1450))
    front, back = look(DUNG, (0, .60, 0)), look(DUNG, (0, .56, 0), yaw(pi))
    hem = [(-.190, .600, -.09), (-.150, .625, -.13), (-.124, .662, -.15), (-.092, .738, -.14), (0, .745, -.15), (.092, .738, -.14), (.124, .662, -.15), (.150, .625, -.13), (.190, .600, -.09),
           (.215, .592, .02), (.180, .600, .12), (.100, .632, .17), (0, .652, .18), (-.100, .632, .17), (-.180, .600, .12), (-.215, .592, .02), (-.190, .600, -.09)]
    edge, out = lay(DUNG, hem, .001, 3)
    add("torso", SUIT_DARK, loop(edge, .0090, .0080, 6, out))
    add("torso", CREAM, front.stitches(smooth_path(A([(-.112, .050, 0), (-.084, .118, 0), (0, .128, 0), (.084, .118, 0), (.112, .050, 0)]), 3)[:, :2], .0027, .42, .020, .0012))
    # A bib pocket with a folding rule and a stub of chalk.
    o = poly([(-.062, -.052), (.062, -.052), (.066, .046), (-.066, .046)], .020, 4)
    add("torso", SUIT_LIT, front.inlay(o, .010, .14, (0, .55), bulge=.007))
    add("torso", CREAM, front.stitches(closed(o * .86)[:], .0026, .42, .019, .0165))
    at, rot = front.frame(-.022, .058)
    w = rot @ spin(.16)
    for k, (dx, hi, color) in enumerate(((-.011, .060, GOLD), (.009, .038, GOLD))):
        add("torso", color, skin(block(at + w @ A([dx, hi - .045, -.006 - .004 * k]), (.0105, .045, .0055), .004, w), at - .11, at + .11, .0068, 90), "satin")
    add("torso", IRON_GREY, sweep([at + w @ A([-.016, .083, -.012]), at + w @ A([-.006, .083, -.012])], .0022, .0016, 4, -w @ Z))
    at, rot = front.frame(.034, .052)
    add("torso", MINT, sweep([at, at + rot @ A([.004, .014, 0]), at + rot @ A([.006, .028, 0])], A([.012, .0125, .0105]), None, 8))
    # Braces, held by one brass button and one bottle cap.
    for s in (-1, 1):
        band(hero, "torso", SUIT_DARK, BODY.grown(.006), [(s * .070, .722, -.145), (s * .098, .800, -.085), (s * .104, .850, .004), (s * .080, .800, .090), (s * .040, .700, .150), (-s * .010, .630, .180)], .034, .0065, steps=2)
        color, r = ((GOLD, .020), (TEAL, .024))[s > 0]
        q, rot = front.frame(s * .074, .118)
        add("torso", color, skin(egg(q + rot @ A([0, 0, -.007]), (r, r, .0095), rot), q - .045, q + .045, .0066, 130), "metal")
        add("torso", CREAM, [front.dot(s * .074 + dx, .118, .0038, .0185, sides=6) for dx in (-.006, .006)])
    o = tilted(oval((0, 0), .050, .044, 22, 0, .6), (-.075, -.115), .2)
    add("torso", TEAL, back.inlay(o, .006, .16, (0, .6)))
    add("torso", CREAM, back.stitches(closed(.8 * o + .2 * o.mean(0)), .0028, .42, .021, .0068))
    # The tool belt.
    ring, out = ring_on(DUNG, (0, .482, 0), n=33)
    add("torso", LEATHER, loop(ring, .0230, .0085, 6, unit(out)), "satin")
    buck = look(BODY.grown(.022), (0, .482, 0))
    a = poly([(-.034, -.028), (.034, -.028), (.034, .028), (-.034, .028)], .010, 3)
    p, n = buck.at(*closed(a).T)
    add("torso", GOLD, loop(p + n * .003, .0068, sides=6, normal=-Z), "metal")
    c = A([-.214, .452, -.040])
    add("torso", LEATHER, skin(blend(.012, egg(c, (.034, .050, .050)), egg(c + [0, .020, 0], (.032, .026, .052))), c - .09, c + .09, .0105, 230), "satin")
    add("torso", GOLD, skin(egg(c + [-.033, .008, -.008], (.009, .012, .012)), c + [-.06, -.02, -.04], c + [-.01, .04, .03], .0062, 60), "metal")


def scarf():
    """A spotted-nothing neckerchief, tied at the back."""
    a = np.linspace(0, 2 * pi, 23)
    add("torso__Scarf", TEAL, loop(np.c_[.080 * np.cos(a), .886 + .016 * np.sin(a) + .003 * np.sin(3 * a), .080 * np.sin(a) + .002], .0300, .0270, 8))
    tip = lambda p: (.872 - p[:, 1] + .0) * .55 + np.abs(p[:, 0] + .012) * .80 - .098
    flap = keep(.012, BODY.grown(.024), tip, lambda p: p[:, 2] + .010, lambda p: p[:, 1] - .895)
    add("torso__Scarf", TEAL, skin(creased(flap, [((-.060, .860, -.11), (-.020, .760, -.16), .013, .006), ((.050, .850, -.11), (.0, .770, -.16), .013, -.005)]), (-.20, .64, -.25), (.20, .95, .06), .0100, 520))
    add("torso__Scarf", MINT, [sweep(lay(BODY.grown(.026), q, 0, 3)[0], .0070, .0035, 5, -Z) for q in ([(-.108, .832, -.07), (-.060, .770, -.12), (-.012, .722, -.14)], [(.088, .832, -.07), (.038, .770, -.12), (-.012, .722, -.14)])])
    k = KNOT
    add("torso__loose_Knot", TEAL, skin(egg(k + [0, 0, .008], (.026, .023, .022)), k - .05, k + .06, .0085, 110))
    for d, size in ((A([-.070, -.095, .060]), .030), (A([.012, -.120, .066]), .028)):
        p = smooth_path(A([k + [0, 0, .010], k + d * .5 + [0, .012, .012], k + d]), 4)
        w = size * np.interp(np.linspace(0, 1, len(p)), [0, .35, .8, 1], [.4, .85, 1, .75])
        add("torso__loose_Knot", TEAL, sweep(p, w, .0062, 8, Z))


def wrench():
    """A spanner as long as his arm, bent once and straightened with tape."""
    part, o = "torso__loose_Wrench", WRENCH + [.036, 0, 0]
    add(part, LEATHER, loop(WRENCH + [.022, -.010, 0] + np.c_[.026 * np.cos(np.linspace(0, 2 * pi, 15)), 0 * np.linspace(0, 1, 15), .034 * np.sin(np.linspace(0, 2 * pi, 15))], .0130, .0055, 6), "satin")
    R = pitch(.16)
    put = lambda *q: o + R @ A(q)
    shape = blend(.010, limb([put(0, .050, 0), put(.004, -.060, .006), put(0, -.180, 0)], [.0135, .0125, .0135], ((1, 0, 0), .75)),
                  cut(.004, egg(put(0, .078, 0), (.015, .038, .038), R), block(put(0, .108, -.006), (.05, .034, .0150), .004, R @ pitch(.3))),
                  cut(.004, egg(put(0, -.200, 0), (.014, .030, .030), R), egg(put(0, -.202, 0), (.05, .0135, .0135), R)))
    add(part, STEEL, skin(shape, put(0, -.06, 0) - [.06, .21, .09], put(0, -.06, 0) + [.06, .22, .09], .0066, 620), "metal")
    add(part, GOLD, sweep([put(.003, -.040, .005), put(.004, -.078, .006)], A([.0165, .0165]), None, 8))


def limbs():
    for s, l in SIDES:
        k = A([s, 1, 1])
        a, b, w, h, n, f = (q * k for q in (SHOULDER, ELBOW, WRIST, HIP, KNEE, ANKLE))
        down = lambda p: (.700 - p[:, 1]) / .16
        add(f"arm_{l}", FUR, tube([a, (a + b) / 2, b], [.0620, .0600, .0580], tris=380), "cloth", fade(down))
        add(f"fore_{l}", FUR, tube([b, (b + w) / 2, w], [.0580, .0650, .0530], tris=360), "cloth", fade(down))
        palm = blend(.014, moved(hand(1.20, (.42, .46, .52, .60), .45, .07, s, 1.46), w), ball(w, .0450))
        add(f"hand_{l}", FUR_DARK, skin(palm, w + [-.13, -.19, -.13], w + [.13, .07, .13], .0072, 560), "cloth")
        palm = blend(.014, moved(hand(1.20, (.74, .78, .82, .88), .85, .02, s, 1.46), w), ball(w, .0450))
        add(f"grip_{l}", FUR_DARK, skin(palm, w + [-.13, -.19, -.13], w + [.13, .07, .13], .0072, 460), "cloth")
        # Round haunches in the dungarees, turned up over a thin shin.
        fold = [(n + [-.10, .05, -.08], n + [.10, .05, -.08], .015, .005), (n + [-.10, .02, -.08], n + [.10, .02, -.08], .015, -.006)]
        add(f"leg_{l}", SUIT, tube([h, h + (n - h) * .5, n + [0, .012, 0]], [.1180, .1180, .0960], tris=560, folds=fold))
        cuffed(hero, f"leg_{l}", SUIT_LIT, n + [0, -.040, 0], Y, .074, .048, .019, wobble=.003, seed=6 + s, sides=20)
        add(f"shin_{l}", FUR_DARK, tube([n + [0, .02, 0], n, f], [.0720, .0660, .0480], tris=300))
        # Feet as long as his shins, three toes each, strapped for the landing.
        rot = yaw(-s * .16)
        put = lambda *q: A([f[0], 0, .020]) + rot @ A(q)
        foot = blend(.030, egg(put(0, .052, .000), (.056, .052, .066)), egg(put(0, .048, -.125), (.072, .048, .125), rot), limb([put(0, .060, .008), f + [0, .012, 0]], [.050, .046]))
        toes = [egg(put(x, .038, z), (.0315, .038, .056), rot @ yaw(-x * 2.2)) for x, z in ((-.052, -.240), (0, -.264), (.052, -.240))]
        foot = keep(.006, blend(.012, foot, *toes), lambda p: -p[:, 1])
        box = (A([f[0] - .18, -.02, -.36]), A([f[0] + .17, .17, .12]))
        add(f"foot_{l}", FUR, skin(foot, *box, .0092, 860), "cloth", fade(lambda p, c=put(0, 0, -.10), r=rot: (((p - c) @ (r @ Z)) + .035) / .07))
        q = Quick(foot, *box, .010)
        for z, color in ((-.062, SUIT), (-.100, SUIT_LIT), (-.136, SUIT)):
            ring, out = ring_on(q, put(0, .046, z), rot @ pitch(pi / 2), 21, .14)
            ring[:, 1] = ring[:, 1].clip(.0085)
            add(f"foot_{l}", color, loop(ring, .0200, .0062, 5, unit(out)))


STRAP = pitch(.22) @ Y


def head():
    solid = blend(.03, SKULL, limb([(0, .88, .0), (0, .98, .004)], [.066, .080]))
    cheeks = [blend(.02, egg((s * .202, 1.018, -.020), (.040, .030, .036), spin(s * .5))) for s in (-1, 1)]
    solid = blend(.022, solid, *cheeks)
    warm = blushed(FUR, "#EE8A6A", [((.156, 1.030, -.12), [.052, .036, .1], .55, 3)])

    # A slate hood with a clean edge: over the crown and the back, with a blaze running down between the eyes.
    def edge(p):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        # Out of the blaze the edge runs exactly under the lamp's strap.
        under = 1.219 - STRAP[2] * (z - .01) / STRAP[1]
        line = np.interp(x, [0, .012, .030, .052, .085, .14], [1.085, 1.100, 1.165, 1.216, 1.3, 1.3])
        line = np.minimum(line, under - .30 * np.clip(x - .185, 0, None))
        return np.minimum((line - y) * .55, (.045 + .30 * (1.1 - y) - z) * .8)
    hood = keep(.006, grow(solid, .0045), edge, lambda p: .965 - p[:, 1])
    add("head", FUR_DARK, skin(hood, (-.28, .90, -.28), (.28, 1.34, .25), .0090, 1300), "cloth")
    add("head", FUR, skin(solid, (-.28, .78, -.28), (.28, 1.34, .25), .0090, 1700), "cloth", warm)
    face = look(Quick(SKULL, (-.28, .84, -.28), (.28, 1.34, .25)), (0, 1.100, 0))
    Eyes(hero, face, .101, .018, .0520, .0610, iris="#8A4B24", ink="#1C1216", lash="#22202C", look=(.004, .002), lashes=0, lid=.98, tilt=-.05, big=1.08, pupil=.76, smile=.14, line=.0066)
    for s, lift in ((-1, .010), (1, 0)):
        brow(hero, face, CREAM, [(s * .070, .106 + lift), (s * .100, .114 + lift), (s * .132, .092 + lift)], .0120, lift=.005)
    c = A([0, 1.052, -.214])
    add("head", NOSE, skin(blend(.008, egg(c, (.025, .017, .017)), egg(c + [0, -.008, .002], (.014, .014, .014))), c - .05, c + .05, .0066, 220), "gloss")
    # The split lip and two proud front teeth.
    add("head", LIP, face.line([(0, -.064), (0, -.078)], .0042, .002, 6, .002), "skin")
    for s in (-1, 1):
        curl = smooth_path(A([(0, -.077, 0), (s * .020, -.091, 0), (s * .044, -.090, 0), (s * .066, -.070, 0)]), 4)[:, :2]
        add("head", LIP, face.line(curl, np.interp(np.linspace(0, 1, len(curl)), [0, .4, .75, 1], [.0048, .0062, .0056, .0034]), .002, 6, .003), "skin")
    at, rot = face.frame(0, -.092)
    for s in (-1, 1):
        q = at + rot @ A([s * .0105, -.006 - .002 * (s > 0), .002])
        add("head", CREAM, skin(block(q, (.0100, .0170, .0075), .0055, rot @ spin(s * .05)), q - .035, q + .035, .0052, 110), "gloss")
    for s in (-1, 1):
        for v, dy, far in ((-.040, .030, .125), (-.058, -.012, .115)):
            p, n = face.at([s * .070], [v])
            add("head", CREAM, sweep(smooth_path(A([p[0] - n[0] * .004, p[0] + [s * far * .5, dy * .5, -.016], p[0] + [s * far, dy * 1.1, .012]]), 4), np.linspace(.0036, .0014, 9), None, 5), "satin")
        tuft("head", [(s * .185, 1.030, -.030), (s * .226, 1.004, -.010), (s * .258, 1.008, .022)], .032, None, FUR, normal=-Z)
        tuft("head", [(s * .186, 1.000, -.030), (s * .216, .966, -.010), (s * .238, .956, .020)], .028, None, FUR, normal=-Z)
    # A cowlick between the ears.
    for x, lean, high, size in ((-.018, -.050, .100, .034), (.020, .055, .120, .036), (.000, .010, .150, .034)):
        tuft("head", [(x, 1.275, -.010), (x + lean * .4, 1.275 + high * .55, -.030), (x + lean * 1.3, 1.275 + high * .80, -.080)], size, None, FUR_LIT if x else FUR_DARK)


def lamp():
    """A headlamp from a jam-jar lid, its strap knotted from inner tube."""
    solid = Quick(SKULL, (-.28, .84, -.28), (.28, 1.34, .25)).grown(.006)
    R = pitch(-.42)
    ring, out = ring_on(solid, (0, 1.215, .01), pitch(.22), 33)
    add("head__Lamp", TEAL_DARK, loop(ring, .0165, .0065, 6, unit(out)), "satin")
    c = A([.030, 1.268, -.128])
    T = spin(-.12) @ pitch(-pi / 2 + .55)
    put = lambda y: c + T @ A([0, y, 0])
    add("head__Lamp", GOLD, turn([(.0005, -.030), (.046, -.030), (.052, -.022), (.052, .020), (.056, .028), (.050, .036), (.043, .034)], 20, T, c), "metal")
    add("head__Lamp", "#9FF5E4", turn([(.044, .030), (.036, .040), (.020, .047), (.0005, .050)], 18, T, c), "glow")
    add("head__Lamp", SUIT, [sweep([put(y) + T @ A([.056 * cos(t), 0, .056 * sin(t)]) for t in np.linspace(a, a + .9, 6)], .0110, .0050, 5, T @ Y) for a, y in ((.3, -.004),)])


def ears():
    for s, name in ((-1, "EarLeft"), (1, "EarRight")):
        o, a = EARS[s]
        part = f"head__loose_{name}"
        R = spin(-s * a) @ yaw(-s * .30) @ pitch(.10)
        put = lambda *q: o + R @ A(q)
        # Long leaves, hollow in front, rolled at the rim and bent a little at the tip.
        bend = lambda p: (lambda q: np.c_[q[:, 0] + s * .9 * np.clip(q[:, 1] - .20, 0, None)**2 * (1 if s < 0 else .3), q[:, 1], q[:, 2] - .5 * np.clip(q[:, 1] - .16, 0, None)**2 * 1.6])((p - o) @ R)
        outer_, hollow_ = blend(.05, egg((0, .250, 0), (.140, .185, .056)), egg((0, .130, 0), (.088, .150, .050))), blend(.05, egg((0, .250, -.056), (.118, .158, .058)), egg((0, .140, -.050), (.066, .130, .048)))
        stem = limb([(0, -.030, .006), (0, .045, .026)], [.046, .036])
        outer = lambda p: blend(.03, cut(.010, outer_, hollow_), stem)(bend(p))
        inner = keep(.009, lambda p: np.abs(hollow_(bend(p))) - .0068, lambda p: blend(.05, egg((0, .250, 0), (.124, .168, .070)), egg((0, .135, 0), (.072, .135, .060)))(bend(p)))
        low, high = put(0, .20, 0) - .33, put(0, .20, 0) + .33
        tip = lambda p: (((p - o) @ R)[:, 1] - .315) / .10
        both_ends = lambda p: np.maximum(smooth(tip(p)), 1 - smooth(((p - o) @ R)[:, 1] / .07 - .2))
        add(part, FUR, skin(outer, low, high, .0098, 1100), "cloth", fade(both_ends))
        add(part, PINK, skin(inner, low, high, .0056, 860), "skin", fade(lambda p: ((p - o) @ R)[:, 1] / .35 + .0, "#E27F6C", "#F7B394"))
        if s < 0:
            # A torn edge, closed with tape and a clothes peg.
            rim = A([put(.118, .140, .012), put(.150, .190, .004), put(.152, .240, .002)])
            for q, turn_by in ((put(.128, .215, -.006), .26), (put(.128, .246, -.006), -.10)):
                w = R @ spin(turn_by)
                add(part, GOLD, skin(block(q, (.036, .0125, .030), .0115, w), q - .07, q + .07, .0085, 130), "satin")


def tail(points, end, tail_part, tuft_part, up=np.eye(3)):
    """Along `points`, with the tuft from `end` on. `up` turns the tuft the way it points."""
    path = smooth_path(A(points), 5)
    k = int(np.argmin(np.linalg.norm(path - end, axis=1)))
    w = np.interp(np.arange(len(path)), [0, 6, k, len(path) - 1], [.046, .036, .027, .026])
    dark = lambda p, n: np.repeat(rgb(FUR_DARK)[None], len(p), 0) * (.94 + .06 * n[:, 1:2])
    add(tail_part, FUR, sweep(path[:k + 1], w[:k + 1], None, 9), "cloth", dark)
    add(tuft_part, FUR_DARK, sweep(path[k - 1:], w[k - 1:] * .985, None, 9), "cloth", dark)
    # A tuft like a brush dipped in cream.
    o = path[-1]
    dip = fade(lambda p: ((p - o) @ up[1] - .070) / .07, FUR_DARK, CREAM)
    for j in range(7):
        t = j * 2 * pi / 6 + .3
        r = 0 if j == 6 else 1
        d = A([cos(t), 0, sin(t)]) * r
        hair = [d * .012 + [0, -.050, 0], d * .060 + [0, .020, 0], d * .062 + [0, .100, -.010], d * .026 + [.006, .176 + .034 * (j % 2) + .060 * (1 - r), -.050]]
        tuft(tuft_part, [o + h @ up for h in hair], .054, dip, FUR_DARK, .74, unit(d + [0, 0, .01]) @ up, 7)
    ring = np.linspace(0, 2 * pi, 15)
    q, d = path[k], unit(path[k + 1] - path[k - 1])
    u = unit(np.cross(d, X if abs(d[0]) < .9 else Y))
    v = np.cross(d, u)
    for z, color in ((0, SUIT), (.024, SUIT_LIT)):
        add(tuft_part, color, loop(q + d * z + .0295 * (np.outer(np.cos(ring), u) + np.outer(np.sin(ring), v)), .0125, .0060, 5, normal=np.outer(np.cos(ring), u) + np.outer(np.sin(ring), v)))


def straps():
    """What his pack hangs on, outside the braces."""
    for s in (-1, 1):
        band(hero, "straps", LEATHER, BODY.grown(.018), [(s * .170, .600, .120), (s * .212, .640, .000), (s * .178, .690, -.100), (s * .138, .760, -.100), (s * .128, .842, -.004), (s * .122, .780, .100), (s * .124, .700, .140)], .036, .0080, steps=2)


torso()
straps()
scarf()
wrench()
limbs()
head()
lamp()
ears()
tail([TAIL + [0, .010, -.060], TAIL, (0, .315, .320), (-.016, .315, .470), TUFT, (-.096, .640, .660), (-.102, .760, .650)], TUFT, "torso__loose_Tail", "Tail__loose_Tuft")
hero.write()

# On a seat there is no room behind him, so it lies round his hip with the tuft beside his knee.
hero = Hero("tuss_sat", hero.joints | {"torso__TailSat": TAIL}, SUIT, SUIT_DARK, SUIT_LIT)
add = hero.add
ahead = unit(A([.10, .30, -1]))
side = unit(np.cross(ahead, Y))
tail([TAIL + [0, .010, -.060], TAIL + [-.020, -.020, .012], (-.110, .350, .258), (-.228, .342, .190), (-.292, .342, .060), (-.302, .350, -.060), (-.296, .366, -.130)],
     A([-.302, .350, -.060]), "torso__TailSat", "torso__TailSat", A([side, ahead, np.cross(side, ahead)]))
raise SystemExit(hero.write(standing=False))
