"""Philippa: seventy-eight, elegant and sharp, and bored of being soothed. Three silver rolls with a red pencil through them,
a long plum dress and a rose shawl she holds shut with both hands."""
from cast474_kit import *

SKIN, WARM = "#E9B795", "#D9695F"
SILVER, SILVER_LIT, SILVER_DARK, BROW = "#CFCAD6", "#E6E2EA", "#A59FB2", "#8F889C"
PLUM, PLUM_DARK, PLUM_LIT, HOSE, HOSE_DARK = "#7D5899", "#513667", "#B79BCB", "#54435F", "#43344E"
ROSE, ROSE_DARK, CREAM, LACE_ = "#C65E6B", "#8E3A48", "#F0DFC2", "#F3EAE0"
RED, BRASS = "#CC3A30", "#D9A441"

philippa = Person("philippa", {"torso": (0, .430, 0), "head": (0, 1.010, 0), "arm_l": (-.160, .880, 0), "arm_r": (.160, .880, 0),
                               "leg_l": (-.078, 0, 0), "leg_r": (.078, 0, 0), "head__RedPencil": (0, 1.440, .010)})

BODY = Quick(blend(.04, trunk([(.42, .15, .13, .012), (.50, .152, .132, .012), (.58, .134, .112, .008), (.66, .116, .096, .004), (.74, .134, .116, -.006), (.82, .148, .118, -.004), (.885, .140, .096, .006),
                               (.94, .092, .078, .010), (1.00, .054, .054, .010)], 2.1), limb([(-.118, .884, .006), (.118, .884, .006)], [.054, .054])), (-.24, .38, -.22), (.24, 1.05, .22), .010)
ELBOW, WRIST = A([.262, .700, -.012]), A([.098, .748, -.212])
UNDER = Quick(blend(.05, BODY, *[limb([(s * .135, .880, .004), (s * .215, .785, .000), (s * ELBOW[0], ELBOW[1], ELBOW[2])], [.062, .064, .058]) for s in (-1, 1)]), (-.38, .38, -.26), (.38, 1.05, .26), .012)

SKULL = blend(.09, egg((0, 1.225, .012), (.170, .172, .164)), egg((-.064, 1.118, -.052), (.092, .080, .102)),
              egg((.064, 1.118, -.052), (.092, .080, .102)), egg((0, 1.058, -.076), (.058, .046, .068)))
add = tresses(philippa, (0, 1.225, .02))
HELD = .772


def head():
    nose = blend(.010, egg((0, 1.146, -.192), (.022, .018, .028)), egg((0, 1.178, -.172), (.012, .036, .016), pitch(.25)))
    whole = blend(.022, blend(.010, SKULL, nose), limb([(0, .93, .012), (0, 1.08, .010)], [.050, .052]))
    whole = creased(whole, [((s * .040, 1.138, -.18), (s * .066, 1.094, -.17), .009, -.0028) for s in (-1, 1)])
    philippa.add("head", SKIN, skin(whole, (-.22, .89, -.26), (.22, 1.43, .22), .0086, 1550), "skin",
                 blushed(SKIN, WARM, [((.106, 1.120, -.13), [.052, .032, .1], .52, 3), ((0, 1.144, -.216), [.020, .018, .024], .30, 4)]))
    for s in (-1, 1):
        ear(philippa, SKIN, "#C07D62", (.186, 1.152, .004), .90, s)
        c = A([s * .196, 1.092, -.012])
        philippa.add("head", BRASS, skin(egg(c + [0, .016, 0], (.007, .008, .006)), c - .03, c + .04, .0050, 40), "metal")
        philippa.add("head", LACE_, skin(egg(c, (.0135, .0135, .0135)), c - .02, c + .02, .0060, 70), "gloss")
    face = Face.on(SKULL, (0, 1.195, 0))
    # Half-lidded, looking straight at you: she has heard it before.
    Eyes(philippa, face, .070, .004, .038, .038, iris="#6E87A6", ink="#1C2030", lash="#2C2230", lashes=3, look=(.004, .001), lid=.80, big=1.0, pupil=.62, line=.0062, tilt=.10)
    for s in (-1, 1):
        philippa.add("head", "#A98AB4", face.line([(s * .034, .042), (s * .066, .053), (s * .104, .042)], A([.0010, .0052, .0012]), .0008, 5), "skin")
        for a, b, c in (((.112, .006), (.124, .011), (.138, .012)), ((.112, -.004), (.123, -.005), (.135, -.010))):
            philippa.add("head", "#B97C60", face.line(A([a, b, c]) * [s, 1], A([.0006, .0020, .0006]), .0004, 4), "skin")
        philippa.add("head", "#BC7F64", face.line([(s * .040, -.040), (s * .062, -.046), (s * .088, -.042)], A([.0005, .0020, .0005]), .0004, 4), "skin")
    brow(philippa, face, BROW, [(.030, .070), (.058, .088), (.090, .088), (.122, .064)], .0084, lift=.005)
    brow(philippa, face, BROW, [(-.030, .078), (-.058, .106), (-.090, .110), (-.124, .084)], .0084, lift=.005)
    # Painted lips; one corner is amused.
    t = np.linspace(-1, 1, 13)
    lift = lambda u: .006 * u * u + (.010 * (u > 0) * u * u) * 1.0
    mid = np.c_[-.036 * t, -.099 + lift(t)]
    top = np.c_[-.036 * t, -.099 + lift(t) + .0085 * (1 - t**2)**.8 * (1 - .32 * np.exp(-(t / .22)**2))]
    low = np.c_[-.036 * t, -.099 + lift(t) - .0115 * (1 - t**2)**.8]
    for a, color in ((top, "#B34752"), (low, "#C65661")):
        o = np.vstack([mid, a[::-1][1:-1]])
        philippa.add("head", color, face.inlay(o, .0042, .30, middle=tuple(o.mean(0)), bulge=.0015), "satin")
    philippa.add("head", "#6E2430", face.line(mid, A([.0008] + [.0022] * 11 + [.0010]), .0040, 5), "satin")
    philippa.add("head", "#A9604C", face.line([(-.039, -.076), (-.046, -.081), (-.047, -.091)], A([.0006, .0026, .0006]), .0006, 5), "skin")


def pinned(c, rot, radius, long, way, color, twist=1.5):
    """A pinned roll of hair lying along its own Z: combed strands winding round it, a coil at the front."""
    n, per = 9, 4
    a = np.arange(n * per) * 2 * pi / (n * per)
    f = (np.arange(n * per) % per) / per
    puff = np.sin(pi * f)**.6
    comb = np.where(np.arange(n * per) % 2 == 0, 1.0, .88) * (.66 + .38 * puff)
    rows, shade = [], []
    for e in np.linspace(-1.0, 1.42, 12):
        b = a + way * twist * e
        r = radius * cos(e)**.50 * (1 + .09 * (puff - .5) * 2)
        rows.append(np.c_[r * np.cos(b), r * np.sin(b), np.full(n * per, long * sin(e))])
        shade.append(comb)
    p, m, i = sheet(rows, True, None, None, A([0, 0, 0]))
    philippa.add("head", color, (p @ rot.T + c, m @ rot.T, i), "satin", lambda p, m: np.concatenate(shade))
    front = c + rot @ A([0, 0, -long * .84])
    philippa.add("head", SILVER_DARK, skin(egg(front, (radius * .72, radius * .72, radius * .30), rot), front - radius, front + radius, .014, 90), "satin")
    shape = snail(front + rot @ A([0, 0, -.002]), rot @ -Z, radius * .98, way, .6 if way > 0 else 2.6, turns=1.55, steps=30, sides=8)
    philippa.add("head", SILVER_LIT, shape, "satin")


def hair():
    cap = cut(.03, blend(.05, egg((0, 1.250, .032), (.190, .172, .182)), egg((0, 1.150, .070), (.164, .112, .116))), egg((0, 1.190, -.222), (.182, .206, .215)))
    philippa.add("head", SILVER_DARK, skin(cap, (-.22, 1.00, -.17), (.22, 1.45, .24), .0125, 260), "satin")
    dome, on = (.186, .170, .178), (0, 1.250, .032)
    comb = lambda s0, e0, s1, e1, size, color, puff, bow=0, **k: combed(philippa, (sin(s0) * cos(e0), sin(e0), -cos(s0) * cos(e0)), (sin(s1) * cos(e1), sin(e1), -cos(s1) * cos(e1)), on, dome, size, color, add,
                                                                       puff=puff, bow=bow, **{"n": 5, "steps": 2, "sides": 6, "flat": .52, "root": .26, "tip": .30, "belly": .5, **k})
    # Combed up off the face, the ears and the neck, all of it into the rolls.
    for s in (-1, 1):
        for i, (s0, e0, s1, e1, size) in enumerate(((.22, .56, .50, 1.20, .050), (.56, .48, .70, 1.15, .054), (.92, .32, .95, 1.10, .056), (1.28, .10, 1.25, 1.10, .056), (1.62, -.12, 1.65, 1.10, .058),
                                                     (2.00, -.46, 2.05, 1.10, .058), (2.40, -.72, 2.45, 1.12, .058), (2.82, -.80, 2.85, 1.15, .058))):
            comb(s * s0, e0, s * s1, e1, size, (SILVER_LIT, SILVER)[(i + (s > 0)) % 2], .012)
        # A wisp in front of the ear.
        add(SILVER_LIT, [(s * .166, 1.262, -.088), (s * .184, 1.220, -.092), (s * .184, 1.172, -.088), (s * .172, 1.134, -.092), (s * .164, 1.120, -.104), (s * .170, 1.112, -.112)], .017, .55, 2, 6, tip=.08)
    pinned(A([.112, 1.392, -.012]), roll(-.30) @ yaw(-.28) @ pitch(.16), .072, .128, 1, SILVER)
    pinned(A([-.112, 1.392, -.012]), roll(.30) @ yaw(.28) @ pitch(.16), .072, .128, -1, SILVER)
    pinned(A([0, 1.446, -.004]), pitch(.14), .082, .132, 1, SILVER_LIT)


def pencil():
    part, at, rot = "head__RedPencil", A([0, 1.450, .012]), roll(.13) @ yaw(.10)
    r = .0125
    a = np.arange(7) * pi / 3 + pi / 6

    def tube_(color, stops, finish="satin"):
        """Six flat sides: every edge twice, so that each side catches its own light."""
        for i in range(6):
            q = A([[(x, k * cos(b), k * sin(b)) for b in (a[i], a[i + 1])] for x, k in stops])
            m = A([0, cos(a[i] + pi / 6), sin(a[i] + pi / 6)])
            idx = [t for j in range(len(stops) - 1) for t in ((2 * j, 2 * j + 1, 2 * j + 2), (2 * j + 1, 2 * j + 3, 2 * j + 2))]
            philippa.add(part, color, (q.reshape(-1, 3) @ rot.T + at, np.tile(m @ rot.T, (len(stops) * 2, 1)), idx), finish)
    tube_(RED, [(-.205, r), (.180, r)])
    tube_("#EBCB9C", [(.180, r * .98), (.226, r * .32)])
    tube_("#3A2A34", [(.226, r * .33), (.240, .0004)])
    tube_(BRASS, [(-.206, r * 1.14), (-.232, r * 1.14)], "metal")
    ball = at + rot @ A([-.242, 0, 0])
    philippa.add(part, BRASS, skin(egg(ball, (.019, .019, .019)), ball - .03, ball + .03, .0080, 90), "metal")


def dress():
    top = keep(.004, BODY, lambda p: .60 - p[:, 1])
    philippa.add("torso", PLUM, skin(cut(.006, top, lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) * .8 - (p[:, 1] - .85) * .6, p[:, 2]), .87 - p[:, 1])), (-.20, .58, -.18), (.20, 1.02, .18), .0110, 320))
    philippa.add("torso", SKIN, skin(keep(.004, grow(BODY, -.007), lambda p: .84 - p[:, 1]), (-.13, .83, -.14), (.13, 1.02, .12), .012, 130), "skin")
    ring, out = ring_on(grow(BODY, .006), (0, .962, 0), pitch(-.10), n=33)
    philippa.add("torso", LACE_, loop(ring, .013, .005, 6, unit(out)))
    # The skirt: soft pleats from the waist, a hem with a band of its own.
    cols = 66
    a = np.arange(cols) * 2 * pi / cols
    wave = np.cos(a * 11 + .45 * np.sin(a * 2)) * .75 + .30 * np.cos(a * 4 + 1)

    def ring_(y, t, out=0.0):
        k = 1 + (.012 + .050 * t**1.2) * wave
        w, d = .121 + .150 * t**.72 + out, .101 + .140 * t**.72 + out
        return np.c_[w * k * np.cos(a), y + .007 * t * wave, d * k * np.sin(a) + .006]
    levels = [(.668, 0), (.640, .05), (.590, .20), (.530, .40), (.460, .60), (.390, .80), (.325, .95), (.290, 1.0)]
    rows = [ring_(y, t) for y, t in levels] + [ring_(.281, 1.005, .001), ring_(.278, 1.0, -.007), ring_(.286, .98, -.013), ring_(.40, .76, -.014), ring_(.52, .40, -.014)]
    philippa.add("torso", PLUM, sheet(rows[::-1], True, None, None, None), "cloth", lambda p, n: np.tile(.86 + .17 * np.clip(wave, -1, 1), len(rows)) * np.repeat([.35, .45, .6] + [1] * 10, cols))
    shut = lambda q: np.vstack([q, q[:1]])
    for y, t, w, color in ((.330, .940, .0085, PLUM_LIT), (.312, .970, .0026, PLUM_LIT)):
        q = shut(ring_(y, t, .0016))
        philippa.add("torso", color, sweep(q, w, .0012, 4, unit(q * [1, 0, 1]), caps=False))
    belt, out = ring_on(grow(BODY, .012), (0, .664, 0), n=41)
    philippa.add("torso", PLUM_DARK, loop(belt, .017, .006, 8, unit(out)))


def shawl():
    drape = Drape(UNDER, .020)
    cols, rows = 57, 13
    side = np.linspace(-1, 1, cols)  # From her left front edge, round the back, to the right.
    round_ = np.linspace(0, 1, rows)
    turned = pi - np.abs(side) * pi  # pi behind, 0 in front.
    low = np.interp(turned, [0, .30, .55, .95, 1.55, 2.2, pi], [.545, .560, .665, .758, .738, .640, .500])
    high = np.interp(turned, [0, .5, 1.2, pi], [.905, .935, .962, .985])
    g = np.zeros((rows, cols, 3))
    for i, t in enumerate(round_):
        y = high * (1 - t) + low * t
        edge = np.interp(y, [.54, .66, HELD - .02, HELD + .02, .88, .98], [.20, .10, .015, .015, .30, .62])  # How far from the middle the front edges are.
        a = (pi - np.abs(side) * (pi - edge)) * np.where(side < 0, -1, 1)
        p = drape.at(a, y)
        d = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1)
        fold = np.cos(np.abs(side) * 34 + 1.2 * np.sin(side * 5)) * .0075 * t**.8 + .010 * t**2
        gather = np.exp(-((y - HELD) / .07)**2) * np.exp(-(np.abs(a) / .5)**2)  # Bunched up where she holds it.
        g[i] = p + d * (fold + gather * .010 * np.cos(np.abs(a) * 26))[:, None]
    n = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
    flip = (n * (g - [0, .75, 0])).sum() < 0
    if flip:
        g = g[:, ::-1]
    philippa.add("torso", ROSE, cloth(g, .011))
    m = outward(g)
    e = rows - 1
    for k, w, color in ((e - 1.0, .0060, CREAM), (e - 1.6, .0024, CREAM), (e - 3.4, .0024, ROSE_DARK), (e - 5.4, .0024, ROSE_DARK)):  # Woven bands.
        i, f = int(k), k - int(k)
        row, up = g[i] * (1 - f) + g[min(i + 1, e)] * f, m[i]
        philippa.add("torso", color, sweep(row + up * .0062, w, .0012, 4, up))
    # A turned collar round the shoulders, thick and soft.
    rim = np.vstack([g[5:0:-1, 0], g[0], g[1:6, -1]])
    up = np.vstack([m[5:0:-1, 0], m[0], m[1:6, -1]])
    philippa.add("torso", ROSE, sweep(rim + up * .005, .017 * np.interp(np.linspace(0, 1, len(rim)), [0, .1, .9, 1], [.45, 1, 1, .45]), .012, 7, up))
    # The fringe.
    at = np.linspace(.5, cols - 1.5, 60)
    rng = np.random.default_rng(6)
    for q in at:
        i, f = int(q), q - int(q)
        p, u = g[e, i] * (1 - f) + g[e, i + 1] * f, unit((m[e, i] * [1, 0, 1])[None])[0]
        s = np.cross(Y, u) * rng.uniform(-.006, .006)
        long = .052 + rng.uniform(-.006, .006)
        philippa.add("torso", CREAM, sweep(A([p + [0, .010, 0] + u * .002, p + u * .005 - Y * .012, p + u * .003 - Y * long * .55 + s * .6, p + u * .006 - Y * long + s]), A([.0062, .0052, .0066, .0078]), .0042, 4, u))


def arm(s):
    part, k = ("arm_r" if s > 0 else "arm_l"), A([s, 1, 1])
    e, w = ELBOW + [-.004, -.012, -.030], WRIST + ([0, .012, -.030] if s > 0 else [0, -.018, .004])
    way = unit(w - e)
    sleeve = creased(limb(A([ELBOW + [-.030, .070, -.004], e, e + (w - e) * .5, w - way * .008]) * k, [.050, .054, .047, .040]), [
        ((e + [-.06, .04, -.06]) * k, (e + [-.05, -.06, -.05]) * k, .012, .006), ((e + [-.02, .05, -.06]) * k, (e + [-.01, -.05, -.07]) * k, .012, -.006), ((e + [-.10, .06, -.09]) * k, (e + [-.09, -.05, -.09]) * k, .012, -.005)])
    lo, hi = np.minimum(A([.05, .62, -.32]) * k, A([.35, .85, .07]) * k), np.maximum(A([.05, .62, -.32]) * k, A([.35, .85, .07]) * k)
    philippa.add(part, PLUM, skin(sleeve, lo, hi, .0098, 340))
    cuffed(philippa, part, LACE_, (w - way * .004) * k, way * k, .040, .030, .008, wobble=.0030, seed=5 + s, sides=20)
    cuffed(philippa, part, PLUM, (w - way * .030) * k, way * k, .043, .030, .008, wobble=.0010, seed=7 + s, sides=16)
    grip = moved(hand(1.22, (.70, .74, .78, .84) if s > 0 else (.80, .84, .88, .92), .55, .035, s, 1.06), (w + way * .012) * k, aim(A([-1, .10 if s > 0 else -.06, -.02]) * k, (0, -.10, 1), s))
    c = (w + [-.055, 0, .01]) * k
    philippa.add(part, SKIN, skin(blend(.012, grip, limb([w * k, (w + way * .03) * k], [.031, .030])), c - [.10, .08, .08], c + [.10, .08, .08], .0056, 860), "skin")


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .086
    philippa.add(part, HOSE, skin(limb([(x, .12, .02), (x, .24, .014), (x * .96, .42, .0)], [.047, .050, .056]), (x - .08, .06, -.08), (x + .08, .49, .10), .013, 150), "cloth")
    boot(philippa, part, x, s, .88, .92, .190, "#8A3B36", "#4A2422", "#C98A6B", "#E3B08C", BRASS, toe_out=.12, shaft=.058, tris=460)


head()
hair()
pencil()
dress()
shawl()
for one in (-1, 1):
    arm(one)
    leg(one)
philippa.write()
