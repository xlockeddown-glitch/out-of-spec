"""Mika Vindal reads the wind: hair that always blows to one side, spoons that count gusts and a windsock for a scarf."""
from types import SimpleNamespace
from cast1242_kit import *
from cast474_kit import Quick, band, blushed, cuffed, ear, grin, lay, look, ring_on, trunk

SKIN, WARM, INNER, LIP = "#DE9A6C", "#D2493A", "#9C4E3A", "#B4553F"
HAIR, HAIR_LIT, DIP, DIP_LIT = "#43294A", "#5E3A62", "#F0894A", "#FFB267"
SUIT, SUIT_DARK, SUIT_LIT = "#7F6BE0", "#5743B4", "#A898F5"
CREAM, CREAM_DARK, ORANGE, ORANGE_DARK = "#FFF0D6", "#CDB08A", "#F58A3C", "#B9561F"
DENIM, DENIM_DARK, DENIM_LIT = "#3C5272", "#283850", "#7E99B4"
BOOT, SOLE, LEATHER, GOLD, STEEL, WOOD, TEAL = "#F4B23C", "#4B3350", "#A65A38", "#FFC653", "#B9C0C8", "#D9A066", "#5FE0CF"
GRIP = (.74, .78, .82, .88)
SIDES = ((-1, "l"), (1, "r"))

SHOULDER, ELBOW, WRIST = A([.166, .915, .004]), A([.234, .745, .006]), A([.266, .588, -.020])
HIP, KNEE, ANKLE = A([.086, .535, 0]), A([.100, .312, -.004]), A([.104, .080, .012])
M = A([-1, 1, 1])
SWOOP, FLICK, WHIRL = A([.185, 1.345, .020]), A([.165, 1.175, .125]), A([-.105, 1.425, .035])
SOCK, TIP, POUCH = A([.066, .985, .105]), A([.170, .790, .262]), A([-.176, .600, .055])
hero = Hero("mika", both({
    "torso": (0, .545, 0), "head": (0, 1.015, .008), "arm_l": SHOULDER * M, "fore_l": ELBOW * M, "hand_l": WRIST * M,
    "leg_l": HIP * M, "shin_l": KNEE * M, "foot_l": ANKLE * M}) | {
    "head__loose_Swoop": SWOOP * M, "head__loose_Flick": FLICK * M, "head__loose_Whirl": WHIRL * M, "Whirl__loose_Spoons": (WHIRL + [-.022, .150, .004]) * M,
    "torso__loose_Sock": SOCK * M, "Sock__loose_Tip": TIP * M, "torso__loose_Pouch": POUCH * M}, SUIT, SUIT_DARK, SUIT_LIT, BOOT)
add = hero.add


def blown(part, color, shape, finish="cloth", tint=None):
    """What the wind has hold of is drawn toward +X and added the other way round: it blows clear of the hand she waves with."""
    add(part, color, [(A(p) * M, A(n) * M, i) for p, n, i in (shape if isinstance(shape, list) else [shape])], finish, tint)

BODY = blend(.05, trunk([(.45, .085, .080, .010), (.49, .140, .120, .008), (.55, .168, .142, .005), (.63, .160, .138, .000), (.72, .152, .132, -.003), (.80, .150, .126, -.002),
                         (.88, .136, .108, .002), (.94, .094, .082, .006), (.99, .066, .064, .008)], 2.15), limb([(-.118, .902, .004), (.118, .902, .004)], [.062, .062]))
# A windbreaker that blouses over its band.
COAT = blend(.05, grow(BODY, .012), trunk([(.590, .158, .136, .000), (.622, .204, .176, .002), (.68, .205, .178, .002), (.76, .176, .152, .000), (.82, .120, .10, 0)], 2.2))
COAT = creased(COAT, [((s * .06, .655, -.17), (s * .19, .690, -.08), .018, -.006) for s in (-1, 1)] + [((s * .19, .70, .05), (s * .10, .645, .15), .020, -.007) for s in (-1, 1)]
               + [((s * .05, .70, .16), (s * .13, .76, .14), .018, .005) for s in (-1, 1)])
COAT = Quick(COAT, (-.36, .36, -.32), (.36, 1.08, .32))
SKULL = blend(.088, egg((0, 1.258, .010), (.196, .184, .176)), egg((-.080, 1.152, -.058), (.100, .090, .108)),
              egg((.080, 1.152, -.058), (.100, .090, .108)), egg((0, 1.100, -.060), (.096, .064, .098)))


def tube(points, radii, cell=.011, tris=420, folds=()):
    p, r = A(points, float), np.broadcast_to(radii, len(points))
    solid = limb(p, r)
    return skin(creased(solid, folds) if folds else solid, p.min(0) - r.max() - .035, p.max(0) + r.max() + .035, cell, tris)


def boxed(points, radii):
    p = A(points, float)
    return Quick(limb(p, radii), p.min(0) - .15, p.max(0) + .15)


def torso():
    low = keep(.01, grow(BODY, .004), lambda p: p[:, 1] - .66)
    add("torso", DENIM, skin(low, (-.24, .40, -.22), (.24, .70, .22), .0115, 460))
    add("torso", SUIT, skin(cut(.014, COAT, block((0, .50, 0), (.4, .108, .4), .001)), (-.28, .57, -.25), (.28, 1.06, .25), .0105, 960))
    ring, out = ring_on(grow(BODY, .010), (0, .600, 0), n=33)
    add("torso", CREAM, loop(ring, .026, .017, 7, unit(out)))
    add("torso", CREAM_DARK, [sweep([p + o * .0165 + [0, -.018, 0], p + o * .0175 + [0, .018, 0]], .0022, .0012, 4, o) for p, o in zip(ring[:-1:2], out[:-1:2])])
    add("torso", SKIN, tube([(0, .93, .008), (0, 1.08, .006)], .056, tris=160), "skin")
    # A chevron all the way round, the zip and its pull.
    for z in (-1, 1):
        for color, up, wide in ((CREAM, 0, .034), (ORANGE, .034, .020)):
            band(hero, "torso", color, COAT, [(-.176, .800 + up, z * .030), (-.125, .775 + up, z * .11), (0, .715 + up, z * .145), (.125, .775 + up, z * .11), (.176, .800 + up, z * .030)], wide, .0055, steps=5)
    front = look(COAT, (0, .80, 0))
    add("torso", SUIT_DARK, front.line([(0, .125), (0, .02), (0, -.165)], .0100, .005, 6, .005))
    add("torso", GOLD, front.line([(0, .125), (0, .02), (0, -.165)], .0045, .0125, 5), "metal")
    add("torso", GOLD, front.line([(0, .070), (.004, .052), (.006, .036)], A([.005, .009, .010]), .022, 7, .005), "metal")
    # Her pressure dial, a jar lid with a lit face.
    at, rot = front.frame(-.082, .068)
    a = np.linspace(0, 2 * pi, 25)
    ring = lambda r, z: at + np.c_[r * np.cos(a), r * np.sin(a), 0 * a + z] @ rot.T
    add("torso", GOLD, loop(ring(.037, -.012), .0085, sides=7, normal=rot @ Z), "metal")
    add("torso", TEAL, sheet([ring(k, z)[:-1] for k, z in ((.001, -.0185), (.018, -.0180), (.033, -.0145), (.037, -.002))], True, -rot @ Z, None, at + rot @ Z * .2), "glow")
    add("torso", DENIM_DARK, sweep(at + A([(-.010, -.010, -.022), (.018, .018, -.022)]) @ rot.T, A([.0052, .0016]), .002, 5, -rot @ Z), "satin")
    # One patch low on the back, sewn on with big stitches.
    back = look(COAT, (0, .80, 0), yaw(pi))
    o = tilted(oval((0, 0), .038, .034, 20, 0, .6), (.085, -.120), .16)
    add("torso", DENIM_LIT, back.inlay(o, .005, .16, (0, .6)))
    add("torso", CREAM, back.stitches(closed(.8 * o + .2 * o.mean(0)), .0026, .4, .020, .0058))


def scarf():
    """A windsock: a roll round the neck, a wire hoop, and the striped sock that tells which way it blows."""
    a = np.linspace(0, 2 * pi, 23)
    for color, r, y, fat in ((ORANGE, .086, .978, .030), (CREAM, .078, 1.012, .024)):
        blown("torso__Scarf", color, loop(np.c_[r * np.cos(a), y + .010 * np.sin(a + .3) + .004 * np.sin(3 * a), r * .96 * np.sin(a) + .006], fat, fat * .95, 8))
    path = smooth_path(A([SOCK + [.004, -.010, .018], (.108, .925, .182), (.146, .855, .232), TIP, (.186, .715, .284), (.198, .640, .296), (.206, .575, .298)]), 4)
    r = np.interp(np.linspace(0, 1, len(path)), [0, .12, .5, 1], [.050, .056, .050, .036])
    cut_at = [0, 4, 8, 12, 16, 20, 24]
    for i, (p, q) in enumerate(zip(cut_at[:-1], cut_at[1:])):
        part = "torso__loose_Sock" if i < 3 else "Sock__loose_Tip"
        fat = r[p:q + 1] * (1 + .05 * np.sin(np.linspace(0, pi, q - p + 1)))
        blown(part, (ORANGE, CREAM)[i % 2], sweep(path[p:q + 1], fat, fat * .92, 12, X))
    for k, part, c, w in ((0, "torso__loose_Sock", GOLD, .0070), (24, "Sock__loose_Tip", ORANGE_DARK, .0048)):
        d = unit(path[min(k + 1, 24)] - path[max(k - 1, 0)])
        u = unit(np.cross(d, X))
        v = np.cross(d, u)
        blown(part, c, loop(path[k] + r[k] * (np.outer(np.cos(a), u) + np.outer(np.sin(a), v)), w, sides=6, normal=d), "metal" if k == 0 else "cloth")
        flat = path[k] + d * (.003 if k else -.003)
        blown(part, ORANGE_DARK, sheet([flat + q * (np.outer(np.cos(a[:-1]), u) + np.outer(np.sin(a[:-1]), v)) for q in (.001, r[k] * .9)], True, d if k else -d, d if k else -d))


def pouch():
    c = POUCH + [-.030, -.058, .004]
    rot = yaw(.25)
    bag = blend(.02, egg(c, (.040, .062, .058), rot), egg(c + [0, -.018, 0], (.042, .050, .062), rot))
    blown("torso__loose_Pouch", LEATHER, skin(bag, c - .09, c + .09, .0105, 320), "satin")
    flap = keep(.006, grow(bag, .007), lambda p: c[1] + .008 - p[:, 1] + 2.5 * np.abs((p - c)[:, 2])**2 * 8)
    blown("torso__loose_Pouch", GOLD, skin(flap, c - .09, c + .09, .0105, 260))
    blown("torso__loose_Pouch", CREAM, skin(egg(c + [-.046, -.004, -.008], (.009, .012, .012)), c + [-.065, -.03, -.03], c + [-.02, .02, .02], .006, 60), "satin")
    blown("torso__loose_Pouch", LEATHER, sweep([POUCH + [.006, .012, 0], POUCH + [-.012, -.004, 0], c + [-.006, .045, 0]], .014, .006, 6, X), "satin")


def strap(l, x, s):
    """One rubber strap over the instep, held by a button; the two buttons never matched."""
    rot, a = yaw(-s * .14), np.linspace(0, 2 * pi, 21)
    add(f"foot_{l}", ORANGE_DARK, loop(A([0, .112, .034]) @ rot.T + [x, 0, 0] + np.c_[.0665 * np.cos(a), .012 * np.sin(a), .0665 * np.sin(a)] @ rot.T, .0140, .0075, 6), "satin")
    at = A([s * .034, .102, -.033]) @ rot.T + [x, 0, 0]
    add(f"foot_{l}", TEAL if s > 0 else CREAM, skin(egg(at, (.0165, .0165, .0095), rot @ yaw(s * .5)), at - .035, at + .035, .0062, 90), "satin")


def limbs():
    for s, l in SIDES:
        k = A([s, 1, 1])
        a, b, w, h, n, f = (q * k for q in (SHOULDER, ELBOW, WRIST, HIP, KNEE, ANKLE))
        fold = lambda c, e, t, high: ((c + [s * .05, t, -.06], e + [-s * .04, t, -.07], .016, high))
        sleeve = tube([a, a + (b - a) * .5, b], [.0665, .0720, .0640], tris=330, folds=[fold(a + (b - a) * .55, a + (b - a) * .55, .02, -.006), fold(b, b, .025, .006), fold(b, b, -.005, -.006)])
        add(f"arm_{l}", SUIT, sleeve)
        arm = limb([a, a + (b - a) * .5, b], [.0665, .0720, .0640])
        # The chevron goes on over the sleeve.
        for color, t, wide in ((CREAM, .50, .034), (ORANGE, .28, .020)):
            ring, out = ring_on(arm, a + (b - a) * t, np.column_stack([np.cross(unit(b - a), Z), unit(b - a), Z]), 19, .12)
            add(f"arm_{l}", color, loop(ring, wide / 2, .0060, 5, unit(out)))
        fore = tube([b, b + (w - b) * .45, b + (w - b) * .86], [.0640, .0650, .0530], tris=290, folds=[fold(b + (w - b) * .3, b + (w - b) * .3, .01, .006), fold(b + (w - b) * .5, b + (w - b) * .5, 0, -.006)])
        add(f"fore_{l}", SUIT, fore)
        cuffed(hero, f"fore_{l}", CREAM, b + (w - b) * .90, unit(w - b), .0475, .046, .0125, seed=3, sides=16)
        add(f"fore_{l}", SKIN, tube([b + (w - b) * .8, w], [.036, .0345], .009, 130), "skin")
        palm = blend(.012, moved(hand(1.15, (.42, .46, .52, .60), .45, .07, s, 1.28), w), ball(w, .0335))
        add(f"hand_{l}", SKIN, skin(palm, w + [-.13, -.19, -.13], w + [.13, .065, .13], .0070, 540), "skin",
            blushed(SKIN, WARM, [(w * [s, 1, 1] + [0, -.085, -.02], [.04, .03, .05], .18, 2)]))
        palm = blend(.012, moved(hand(1.15, GRIP, .85, .02, s, 1.28), w), ball(w, .0335))
        add(f"grip_{l}", SKIN, skin(palm, w + [-.13, -.19, -.13], w + [.13, .065, .13], .0070, 440), "skin")
        # Denim shorts with a turned-up hem over long striped stockings.
        end = h + (n - h) * .66
        legging = tube([h + (n - h) * .45, n], [.066, .0600], tris=150)
        add(f"leg_{l}", CREAM, legging)
        add(f"leg_{l}", DENIM, tube([h, h + (n - h) * .35, end], [.0860, .0900, .0880], tris=300))
        cuffed(hero, f"leg_{l}", DENIM_LIT, end + [0, -.018, 0], unit(n - h), .085, .040, .014, wobble=.0018, seed=5 + s, sides=20)
        shin = [n, n + (f - n) * .35, n + (f - n) * .72, f + [0, .02, 0]]
        add(f"shin_{l}", CREAM, tube(shin, [.0580, .0580, .0500, .0470], tris=240))
        calf = limb(shin, [.0580, .0580, .0500, .0470])
        for t in (.20, .36):
            ring, out = ring_on(calf, n + (f - n) * t, n=19, reach=.14)
            add(f"shin_{l}", SUIT, loop(ring, .0150, .0050, 5, unit(out)))
        # A thick roll where the stocking has slid down.
        for t, r in ((.62, .063),):
            cuffed(hero, f"shin_{l}", CREAM, n + (f - n) * t, Y + A([0, 0, .1 * s]), r - .012, .036, .014, wobble=.0026, seed=8 + s, sides=16)
        boot(hero, f"foot_{l}", f[0], s, .98, 1.10, .140, BOOT, SOLE, CREAM, GOLD, STEEL, .14, .066, tris=360, laced=False)
        strap(l, f[0], s)
    # A strip of repair tape on her left sleeve and a patch on the right elbow.
    a, b = SHOULDER * M, ELBOW * M
    mid = b + (WRIST * M - b) * .42
    face = look(boxed([b, WRIST * M], [.0650, .0560]), mid, yaw(.9))
    for by in (.55, -.55):
        add("fore_l", GOLD, face.inlay(tilted(poly([(-.034, -.010), (.034, -.010), (.034, .010), (-.034, .010)], .004, 2), (0, 0), by), .0045 + .002 * (by > 0), .2, (0, .6)))
    face = look(boxed([ELBOW, WRIST], [.0650, .0560]), ELBOW + [0, -.045, 0], yaw(pi - .5))
    o = oval((0, 0), .032, .038, 18, .2, .7)
    add("fore_r", ORANGE, face.inlay(o, .005, .18, (0, .6)))
    add("fore_r", CREAM, face.stitches(closed(o * .78), .0024, .4, .020, .0058))


def head():
    nose = blend(.012, egg((0, 1.176, -.200), (.029, .023, .027)), egg((0, 1.196, -.178), (.015, .024, .016)))
    whole = blend(.026, blend(.012, SKULL, nose), limb([(0, 1.01, .008), (0, 1.09, .008)], [.060, .066]))
    add("head", SKIN, skin(whole, (-.28, .92, -.27), (.28, 1.47, .23), .0090, 1400), "skin",
        blushed(SKIN, WARM, [((.134, 1.150, -.14), [.054, .040, .1], .58, 3), ((0, 1.178, -.228), [.032, .024, .03], .42, 4)]))
    for s in (-1, 1):
        ear(hero, SKIN, INNER, (.208, 1.180, .004), 1.0, s)
    face = look(Quick(SKULL, (-.28, .95, -.27), (.28, 1.48, .24)), (0, 1.215, 0))
    Eyes(hero, face, .081, .006, .0490, .0575, iris="#2F9488", ink="#1D1420", lash="#2C1830", look=(.005, .003), lashes=3, lid=.96, tilt=.10, big=1.06, pupil=.70, smile=.10, line=.0062)
    for s, pts in ((-1, [(.034, .100), (.070, .122), (.108, .120), (.140, .098)]), (1, [(.034, .092), (.070, .108), (.108, .106), (.140, .086)])):
        brow(hero, face, HAIR, [(s * u, v) for u, v in pts], .0120, lift=.005)
    kept = []
    grin(SimpleNamespace(add=lambda *q: kept.append(q)), face, (.006, -.083), .050, .012, .040, .48, LIP, "#54181F", "#E4636A", .012)
    for q in kept[:-2]:
        add(*q)
    for s, v in ((-1, -.096), (1, -.071)):  # soft dimples in place of the kit's sharp folds
        add("head", "#BC6C4A", face.line([(s * .055 + .006, v + .001), (s * .061 + .006, v + .010), (s * .060 + .006, v + .020)], A([.0018, .0042, .0018]), .001, 5, .002), "skin")
    for s in (-1, 1):
        for u, v in ((.100, -.050), (.122, -.040), (.118, -.062)):
            add("head", "#A85A38", face.dot(s * u, v, .0040, .0016, sides=6), "skin")
    # A nut on a wire for an earring, on the side where the wind keeps her ear free.
    a = np.linspace(0, 2 * pi, 15)
    at = A([.224, 1.108, -.004])
    add("head", GOLD, loop(at + np.c_[0 * a, .019 * np.cos(a), .019 * np.sin(a)], .0066, sides=6, normal=X), "metal")


SIDED = 8


def hair():
    mid, dome = A([0, 1.268, .018]), A([.204, .190, .188])
    cap = cut(.020, grow(blend(.05, egg((0, 1.268, .020), (.196, .182, .180)), egg((0, 1.18, .055), (.180, .130, .145))), .010), egg((-.004, 1.166, -.205), (.198, .202, .205)))
    blown("head", HAIR, skin(cap, (-.26, .98, -.24), (.26, 1.52, .26), .0125, 380), "satin")

    # The hairline: one smooth roll along the edge, so that it meets her skin cleanly.
    a = np.radians(np.linspace(-8, 188, 27))
    heart, low, high = A([0, 1.22, .02]), np.zeros((27, 1)), np.full((27, 1), 2.5)
    way = np.c_[-.004 + .194 * np.cos(a), 1.166 + .199 * np.sin(a), -.045 - .10 * np.sin(a).clip(0)] - heart
    for _ in range(24):
        half = (low + high) / 2
        inside = (SKULL(heart + way * half) < 0)[:, None]
        low, high = np.where(inside, half, low), np.where(inside, high, half)
    taper = np.interp(np.arange(27), [0, 1, 3, 6, 20, 23, 25, 26], [.06, .34, .74, 1, 1, .74, .34, .06])
    line, out = heart + way * low, unit(way)
    blown("head", HAIR, sweep(line + out * .003, .0130 * taper, .0115 * taper, 6, out), "satin")

    def place(a, e, lift):
        a, e = np.radians([a, e])
        return mid + (dome + lift) * A([sin(a) * cos(e), sin(e), -cos(a) * cos(e)])

    def strand(points, size, lit=0, dip=0.0, part="head", flat=.56, steps=3, free=False, root=.42):
        """points: by compass (round from the front toward +X, up, off the head), or in space when `free`."""
        p = smooth_path(A(points, float) if free else A([place(*q) for q in points]), steps)
        t = np.linspace(0, 1, len(p))
        w = size * np.interp(t, *(([0, .3, .46, .62, .8, .92, 1], [root, 1, .96, .74, .44, .20, .03]) if free else ([0, .22, .50, .72, .88, 1], [root, .92, 1, .80, .44, .05])))
        one = sweep(p, w, w * flat, SIDED, unit(A([-.42, .34, .84])) if free else unit(p - mid))
        base, tip = (A(hex_rgb(c)) / 255 for c in ((HAIR_LIT, DIP_LIT) if lit else (HAIR, DIP)))

        def tint(q, n):
            i = np.arange(len(q))
            k = np.clip((np.minimum(i // SIDED, len(p) - 1) / (len(p) - 1) - 1 + dip) / .34, 0, 1) if dip else np.zeros(len(q))
            k = k * k * (3 - 2 * k)
            comb = .965 + .035 * np.cos(2 * pi * 2 * (i % SIDED) / SIDED)
            return (base + (tip - base) * k[:, None]) * comb[:, None]
        blown(part, HAIR, one, "satin", tint)
    # The fringe leaves the parting over her left eye and is blown across her brow.
    strand([(-36, 50, .004), (-8, 42, .020), (26, 32, .024), (58, 16, .024), (84, -2, .046), (98, -4, .090)], .046, 1, .30)
    strand([(-38, 53, .010), (-4, 50, .034), (36, 40, .036), (74, 24, .036), (100, 8, .060), (112, 6, .110)], .056, 0, .26)
    strand([(-36, 57, .014), (4, 60, .044), (48, 52, .048), (84, 36, .050), (108, 20, .080)], .060, 1)
    strand([(-38, 62, .014), (10, 72, .048), (66, 64, .054), (96, 46, .060), (114, 30, .090)], .062, 0)
    strand([(-50, 68, .012), (-20, 86, .046), (92, 76, .054), (110, 54, .058), (122, 34, .080)], .062, 1)
    # Short and combed back on the side that faces the wind, over the ear.
    strand([(-36, 46, .004), (-58, 38, .018), (-82, 24, .018), (-106, 6, .016), (-124, -12, .020)], .046, 1)
    strand([(-42, 54, .006), (-70, 46, .024), (-98, 30, .024), (-124, 10, .024), (-142, -10, .028)], .054, 0)
    strand([(-50, 64, .010), (-88, 58, .034), (-122, 40, .032), (-146, 16, .030), (-160, -8, .034)], .060, 1)
    strand([(-44, 42, .000), (-62, 24, .006), (-74, 8, .006), (-80, -4, .006)], .020, 0)
    # Over the back of the head, all to the same side.
    strand([(-60, 74, .012), (-140, 76, .040), (170, 56, .040), (146, 32, .040), (130, 8, .052)], .062, 0)
    strand([(-90, 66, .012), (-146, 54, .036), (176, 34, .036), (150, 12, .038), (132, -10, .056)], .062, 1)
    strand([(-110, 46, .010), (-150, 30, .030), (176, 12, .032), (150, -8, .036), (132, -26, .060)], .060, 0)
    strand([(-112, 22, .008), (-146, 8, .024), (-178, -8, .026), (158, -24, .030), (140, -38, .056)], .056, 1)
    strand([(-116, 2, .004), (-144, -12, .016), (-172, -26, .018), (168, -38, .026), (150, -50, .050)], .050, 0, .25)
    strand([(-118, -14, .002), (-140, -28, .012), (-164, -40, .014), (-178, -52, .030)], .038, 1, .25)
    # The big swoop that catches the gusts, its ends dipped in orange.
    o = SWOOP
    for lit, dip, size, pts in ((1, .52, .070, [(-.110, .020, -.030), (-.030, .056, -.012), (.050, .060, .016), (.130, .026, .048), (.205, .008, .076), (.275, .034, .096), (.325, .078, .104)]),
                                (0, .50, .066, [(-.100, -.040, -.060), (-.020, .000, -.050), (.056, -.006, -.020), (.130, -.046, .018), (.205, -.062, .052), (.272, -.036, .076), (.318, .000, .088)]),
                                (0, .50, .062, [(-.110, .050, .060), (-.030, .084, .070), (.046, .088, .096), (.116, .070, .128), (.180, .074, .156), (.232, .112, .172), (.262, .150, .176)]),
                                (0, .42, .046, [(-.120, -.070, .040), (-.040, -.060, .078), (.050, -.090, .112), (.140, -.128, .150), (.226, -.120, .190), (.300, -.084, .214), (.352, -.040, .216)]),
                                (1, .50, .040, [(-.070, .000, .030), (.010, .030, .050), (.090, .014, .076), (.170, -.024, .104), (.240, -.030, .126), (.296, .002, .138)])):
        strand([o + q for q in A(pts)], size, lit, dip, "head__loose_Swoop", .60, 3, True, .32)
    o = FLICK
    for lit, dip, size, pts in ((1, .50, .060, [(-.090, .070, -.040), (-.020, .050, -.010), (.046, .000, .026), (.106, -.054, .058), (.168, -.072, .082), (.222, -.048, .096), (.256, -.012, .100)]),
                                (0, .48, .054, [(-.080, .050, .030), (-.020, .012, .044), (.034, -.050, .064), (.090, -.100, .088), (.148, -.110, .108), (.194, -.084, .118)])):
        strand([o + q for q in A(pts)], size, lit, dip, "head__loose_Flick", .60, 3, True, .32)


def whirl():
    """Three measuring spoons on a bent wire, held in her hair with a clothes peg. They turn on their own."""
    part, o = "head__loose_Whirl", WHIRL
    hub = o + [-.022, .150, .004]
    blown(part, STEEL, sweep(smooth_path(A([o + [.004, -.020, 0], o + [-.016, .030, 0], o + [-.002, .075, 0], hub]), 4), .0058, sides=6), "metal")
    for s in (-1, 1):
        q = o + [s * .009, .010, 0]
        blown(part, WOOD, skin(block(q, (.0085, .040, .013), .007, spin(-s * .10)), q - .065, q + .065, .0072, 120), "satin")
    blown(part, GOLD, loop(o + np.c_[.016 * np.cos(np.linspace(0, 2 * pi, 13)), 0 * np.linspace(0, 1, 13) + .012, .016 * np.sin(np.linspace(0, 2 * pi, 13))], .0042, sides=5), "metal")
    blown(part, GOLD, skin(egg(hub, (.016, .014, .016)), hub - .035, hub + .035, .0072, 90), "metal")
    for i, color in enumerate((SUIT_LIT, ORANGE, CREAM)):
        t = .5 + i * 2 * pi / 3
        d, side = A([cos(t), 0, sin(t)]), A([-sin(t), 0, cos(t)])
        c = hub + d * .104
        blown("Whirl__loose_Spoons", color, sweep([hub, hub + d * .05, c - d * .030], A([.0065, .0060, .0085]), .0050, 6, Y), "satin")
        rot = np.column_stack([d, side, np.cross(d, side)])
        cup = cut(.005, egg(c, (.046, .044, .046)), egg(c + side * .016, (.034, .040, .034)), lambda p, c=c, side=side: .012 - (p - c) @ side)
        blown("Whirl__loose_Spoons", color, skin(cup, c - .066, c + .066, .0068, 150), "satin")



def straps():
    """What her pack hangs on."""
    for s in (-1, 1):
        band(hero, "straps", LEATHER, COAT.grown(.004), [(s * .150, .690, .140), (s * .190, .720, .010), (s * .150, .770, -.110), (s * .112, .860, -.110), (s * .104, .960, -.010), (s * .104, .890, .110), (s * .108, .800, .150)], .040, .0080, steps=2)


torso()
straps()
scarf()
pouch()
limbs()
head()
hair()
whirl()
raise SystemExit(hero.write())
