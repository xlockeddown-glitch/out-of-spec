"""Timo, who tunes the greenhouse fans when the tomatoes flower."""
from cast1242_kit import *
from cast474_kit import Quick, band, blushed, ear, grin, roll

SKIN, WARM, LIP = "#E89D69", "#E95740", "#85372D"
HAIR, WAVES, LIGHT = "#1F2436", "#30334B", "#47465D"
SUIT, GOLD, CREAM = "#F39732", "#FFD568", "#FFF1CE"
INK, DENIM, SEA, MINT = "#253047", "#465479", "#207779", "#7EE4CA"
CORAL, LEATHER = "#F35A47", "#814536"
T, H = "torso", "head"
CAP, CURL, SOCK = "head__Cap", "head__loose_Curl", "head__loose_Sock"
SCARF, POCKET = "torso__loose_Scarf", "leg_r__loose_Pocket"

JOINTS = both({T: (0, .545, 0), H: (0, 1.025, 0),
               "arm_l": (-.173, .902, 0), "fore_l": (-.232, .728, 0), "hand_l": (-.276, .561, -.016),
               "leg_l": (-.090, .545, 0), "shin_l": (-.104, .303, 0), "foot_l": (-.108, .082, .009),
               CURL: (.071, 1.378, -.153), SOCK: (-.253, 1.566, .020),
               SCARF: (.071, .908, -.181), POCKET: (.180, .423, -.025)})
hero = Hero("timo", JOINTS, SUIT, boot=SEA)
add, J = hero.add, hero.joints


def capsule(a, b, ra, rb, tris=440):
    pad = max(ra, rb) + .028
    return skin(limb([a, b], [ra, rb]), np.minimum(a, b) - pad, np.maximum(a, b) + pad, .010, tris)


def bead(at, radii, sides=14, rows=9, rot=np.eye(3)):
    a = np.linspace(-pi / 2, pi / 2, rows)
    p, n, tri = turn(np.c_[np.cos(a), np.sin(a)], sides)
    return (p * radii) @ rot.T + at, unit(n / radii) @ rot.T, tri


def face():
    skull = blend(.092, egg((0, 1.226, .008), (.209, .202, .191)),
                  *[egg((s * .091, 1.131, -.052), (.114, .103, .122)) for s in (-1, 1)],
                  egg((0, 1.068, -.062), (.110, .077, .106)))
    nose = blend(.012, egg((0, 1.143, -.205), (.028, .021, .024)), egg((0, 1.154, -.185), (.021, .029, .026)))
    add(H, SKIN, skin(blend(.016, skull, nose), (-.28, .95, -.28), (.28, 1.48, .25), .009, 2150), "skin",
        blushed(SKIN, WARM, [((.134, 1.117, -.15), (.068, .048, .092), .62, 3),
                             ((0, 1.142, -.224), (.042, .030, .044), .52, 3)]))
    f = Face.on(skull, (0, 1.181, 0))
    Eyes(hero, f, .085, .010, .048, .055, iris="#99602F", ink="#241D2E", lash=HAIR,
         lashes=0, pupil=.70, tilt=.085, big=.98, smile=.17, line=.006)
    for s in (-1, 1):
        ear(hero, SKIN, LIP, (.215, 1.165, -.020), 1.08, s)
        lift = .012 if s < 0 else 0
        brow(hero, f, HAIR, [(s * .038, .091), (s * .071, .101 + lift),
                            (s * .110, .099 + lift), (s * .139, .085)], .012)
    grin(hero, f, (.008, -.082), .049, .014, .033, .58, LIP, "#531F2D", "#E77069", .008)


def hair():
    base = blend(.05, egg((0, 1.266, .025), (.228, .203, .209)),
                 egg((0, 1.177, .083), (.201, .138, .143)))
    cap = cut(.022, base, egg((0, 1.147, -.203), (.196, .208, .217)))
    add(H, HAIR, skin(cap, (-.28, .98, -.24), (.28, 1.51, .29), .011, 1550), "satin")
    # Short scallops at the nape and a wave breaking across the brow.
    for i, a in enumerate(np.linspace(-1.73, 1.73, 12)):
        x, z = .211 * sin(a), .189 * cos(a)
        add(H, (HAIR, WAVES, HAIR)[i % 3],
            lock([(x * .76, 1.36, .041 + z * .74), (x, 1.229, .045 + z),
                  (x * .80 - .016, 1.066 + .093 * abs(sin(a)), .040 + z * .85)],
                 .057, .58, 4, 8, A([sin(a), 0, cos(a)])), "satin")
    for s in (-1, 1):
        add(H, WAVES, lock([(s * .155, 1.341, -.066), (s * .196, 1.275, -.090),
                            (s * .176, 1.172, -.091)], .048, .72, 5, 10), "satin")
    for x, end, y, color in ((-.08, -.195, 1.255, WAVES), (-.032, -.153, 1.306, LIGHT),
                             (.05, -.088, 1.318, HAIR), (.09, .177, 1.270, WAVES)):
        add(H, color, lock([(x, 1.408, -.095), (x * .58 + end * .42, 1.357, -.197 + end**2 * 1.6),
                            (end, y, -.205 + end**2 * 2.6)], .061, .72, 6, 10), "satin")
    add(CURL, WAVES, lock([J[CURL], (.057, 1.362, -.204), (.009, 1.328, -.219),
                           (-.029, 1.282, -.211)], .056, .63, 5, 12, root=.48), "satin")


def field_cap():
    # A soft crown tipped over one ear with a rolled edge.
    tilt = roll(-.16) @ pitch(.27)
    base = A([0, 1.368, .012])
    profile = [(0, -.026), (.182, -.022), (.231, .002), (.253, .024), (.272, .046),
               (.277, .068), (.269, .092), (.250, .118), (.217, .145), (.172, .169),
               (.119, .186), (.060, .196), (0, .199)]
    # Six broad fabric panels meet at the button. Gather the bottom against the band.
    p, _, _ = turn(profile, 48)
    theta = np.arctan2(p[:, 2], p[:, 0])
    inset = .040 * (.5 + .5 * np.cos(6 * theta))**6
    p[:, 0] *= 1 - inset
    p[:, 2] *= .935 * (1 - inset)
    p[:, 0] += .16 * p[:, 1]
    crown = (p @ tilt.T + base).reshape(len(profile), 48, 3)
    add(CAP, SUIT, sheet(crown, first=-tilt @ Y, last=tilt @ Y, out=base), tint=lambda v, n: 1 - inset * 2)
    a = np.linspace(0, 2 * pi, 37)
    band = np.c_[.240 * np.cos(a), a * 0, .224 * np.sin(a)] @ tilt.T + base
    add(CAP, SEA, loop(band, .029, .036, 10, tilt @ Y))
    add(CAP, GOLD, bead(base + tilt @ A([.032, .199, 0]), (.035, .021, .035), rot=tilt), "satin")

    # A little hoop on a bent wire holds open the mouth of the windsock.
    post = [(-.232, 1.38, .012), (-.288, 1.482, .012), J[SOCK]]
    add(CAP, INK, sweep(smooth_path(post, 4), .0095, sides=9), "metal")
    add(CAP, GOLD, bead(post[0], (.029, .035, .026), 12, 7), "metal")
    add(CAP, MINT, bead(J[SOCK], (.020, .020, .020), 12, 7), "satin")
    path = smooth_path([J[SOCK], (-.285, 1.572, .082), (-.340, 1.544, .165),
                        (-.372, 1.480, .228)], 4)
    r = np.linspace(.059, .027, len(path))
    axis = unit(np.gradient(path, axis=0))
    across = unit(np.cross(axis, Y))
    up = np.cross(across, axis)
    a = np.linspace(0, 2 * pi, 17)[:-1]
    tube = path[:, None] + r[:, None, None] * (
        across[:, None] * np.cos(a)[:, None] + .90 * up[:, None] * np.sin(a)[:, None])
    for i in (1, 7):
        add(SOCK, GOLD, sweep([J[SOCK], tube[0, i]], .0045, sides=6, normal=axis[0]), "metal")
    for i, color in enumerate((CORAL, CREAM, CORAL, CREAM)):
        row = 3 * i
        add(SOCK, color, sheet(tube[row:row + 4], out=path[row + 1]))
    # Turn the fabric under each rim. The lining follows the tube as it bends.
    for end, step, width in ((0, 1, .008), (-1, -1, .005)):
        rim = np.vstack([tube[end], tube[end, 0]])
        add(SOCK, CORAL, loop(rim, width, sides=6, normal=axis[end]))
        inside = [path[i] + (tube[i] - path[i]) * .93 for i in (end, end + step)]
        inside.append(np.broadcast_to(path[end + 2 * step], tube[end].shape))
        p, n, tri = sheet(inside, last=axis[end] * step, out=path[end])
        add(SOCK, LEATHER, (p, -n, tri))


def jacket():
    coat = blend(.065, egg((0, .647, .006), (.210, .170, .149)), egg((0, .82, 0), (.179, .173, .142)),
                 limb([(-.137, .892, 0), (.137, .892, 0)], .076))
    coat = keep(.022, coat, lambda p: .548 - p[:, 1])
    coat = creased(coat, [((s * .185, .674, .093), (s * .082, .626, .160), .017, -.009) for s in (-1, 1)])
    add(T, SUIT, skin(coat, (-.26, .49, -.23), (.26, 1.04, .23), .011, 1540))
    worn = Quick(coat, (-.36, .40, -.33), (.36, 1.10, .33))
    for s in (-1, 1):  # What his pack hangs on.
        band(hero, "straps", LEATHER, worn.grown(.004), [(s * .160, .690, .120), (s * .205, .720, .010), (s * .170, .760, -.110), (s * .125, .850, -.115), (s * .112, .965, -.010), (s * .112, .890, .110), (s * .116, .800, .140)], .040, .0080, steps=2)
    add(T, DENIM, bead((0, .568, 0), (.183, .099, .109), 20, 11))
    hem, outward = ring_on(coat, (0, .571, 0))
    add(T, GOLD, loop(hem, .024, .014, 7, outward))
    add(T, SKIN, capsule(A([0, .92, 0]), J[H] + .054 * Y, .075, .081, 220), "skin")
    # Rolled scarf with the knot off to one side.
    a = np.linspace(0, 2 * pi, 29)
    ring = np.c_[.113 * np.cos(a), .966 + .039 * np.sin(a), .124 * np.sin(a) - .015]
    add(T, SEA, loop(ring, .057, .056, 10))
    add(T, MINT, loop(ring + [0, -.021, -.001], .059, .017, 7))
    knot = J[SCARF]
    add(T, SEA, bead(knot, (.047, .042, .049), 14, 8), "satin")
    for d, length in ((-1, .077), (1, .108)):
        add(SCARF, SEA, lock([knot, knot + [.037 * d, -.043, -.014], knot + [.038 * d, -length, .021]],
                             .026, .59, 4, 8, root=.53, tip=.19))
    front = Face.on(coat, (0, .76, 0))
    add(T, CREAM, front.line([(-.04, v) for v in np.linspace(-.18, .175, 16)], .010, .003))
    # Two toggle fasteners he can work with muddy hands.
    for y in (.080, .002):
        add(T, LEATHER, front.inlay(oval((-.04, y), .058, .016, 16, power=.65), .008, rows=(0, .5)))
        add(T, CORAL, front.line([(-.061, y - .022), (-.055, y), (-.049, y + .022)],
                                 [.010, .013, .010], .017, 9))


def brush_pocket():
    # The pocket hangs on his outside trouser seam, clear of his folded arms.
    facing = yaw(-1.26)
    cuffed(hero, "leg_r", LEATHER, [.097, .415, 0], J["leg_r"] - J["shin_r"], .083, .033, .006)
    center = J[POCKET] - .058 * Y
    add(POCKET, SEA, bead(center, (.057, .060, .030), 16, 10, facing))
    lip = [center + facing @ (x, .041, z) for x, z in
           ((-.046, 0), (-.029, -.016), (0, -.021), (.029, -.016), (.046, 0))]
    add(POCKET, MINT, sweep(lip, .011, .010, 8, facing @ Z))
    stick = center + facing @ (-.006, .090, -.008)
    brush = facing @ roll(.08)
    add(POCKET, LEATHER, sweep([center, stick], .011, sides=9), "satin")

    def pollen(p, n):
        dust = np.clip((p - stick) @ brush[:, 1] * 55 - 2, 0, 1)
        return 1 - dust[:, None] * A([0, .26, .66])

    for i in (-1, 0, 1):
        tip = stick + brush @ (.016 * i, .028, 0)
        add(POCKET, CREAM, bead(tip, (.014, .031, .017), 10, 7, brush @ roll(-.26 * i)), tint=pollen)
    add(POCKET, CORAL, sweep([stick - brush[:, 1] * .016, stick + brush[:, 1] * .014],
                             [.015, .024], .018, 12, brush[:, 2]), "metal")


def wellies(foot, ankle):
    shoe = blend(.045, egg(ankle, (.080, .083, .084)), egg(ankle + (0, -.011, -.086), (.089, .070, .106)))
    add(foot, SEA, skin(keep(.009, shoe, lambda p: .027 - p[:, 1]),
                        ankle - (.13, .13, .23), ankle + (.13, .14, .13), .009, 600), "satin")
    # Molded soles follow the toe and pull in at the heel.
    a = np.arange(24) * 2 * pi / 24
    x, z = np.cos(a), np.sin(a)
    edge = np.c_[np.sign(x) * abs(x)**.81 * (.088 - .008 * z), x * 0, np.sign(z) * abs(z)**.86 * .144]
    mid = A([ankle[0], 0, -.049])
    profile = [(0, 0), (.91, 0), (1, .008), (1.02, .023), (1, .035), (.91, .041), (0, .041)]
    sole = [mid + edge * k + y * Y for k, y in profile]
    add(foot, INK, sheet(sole, first=-Y, last=Y, out=mid + .020 * Y), "satin")
    add(foot, GOLD, loop(np.vstack([sole[4], sole[4][0]]), .006, .007, 6), "satin")


def limbs(s, l):
    leg, shin, foot, arm, fore, palm = [f"{part}_{l}" for part in ("leg", "shin", "foot", "arm", "fore", "hand")]
    hip, knee, ankle, shoulder, elbow, wrist = [J[k] for k in (leg, shin, foot, arm, fore, palm)]
    add(leg, DENIM, capsule(hip, knee, .094, .073, 570))
    add(shin, DENIM, capsule(knee, ankle, .073, .056))
    add(shin, SEA, capsule(ankle, ankle + .095 * Y, .068, .080, 350), "satin")
    cuffed(hero, shin, CREAM, ankle + .134 * Y, knee - ankle, .074, .049, .011)
    wellies(foot, ankle)
    up = unit(shoulder - elbow)
    sleeve = limb([shoulder, shoulder * .48 + elbow * .52, elbow], [.087, .078, .062])
    sleeve = keep(.011, sleeve, lambda p: (elbow - p) @ up - .006)
    add(arm, SUIT, skin(sleeve, elbow - .14, shoulder + .14, .010, 520))
    cuffed(hero, arm, GOLD, elbow + .019 * up, up, .067, .057, .012, wobble=.002)
    add(fore, CREAM, capsule(elbow, wrist, .063, .037))
    cuffed(hero, fore, SEA, wrist, elbow - wrist, .044, .053, .010)
    grip = hand(1.12, curl=(.56, .61, .68, .75), side=s, fat=1.28)
    add(palm, SKIN, skin(moved(grip, wrist), wrist - .19, wrist + .10, .0075, 620), "skin")
    grip = hand(1.12, curl=(.74, .78, .82, .88), thumb=.85, spread=.02, side=s, fat=1.28)
    add(f"grip_{l}", SKIN, skin(moved(grip, wrist), wrist - .19, wrist + .10, .0075, 480), "skin")


face()
hair()
field_cap()
jacket()
brush_pocket()
for side, letter in ((-1, "l"), (1, "r")):
    limbs(side, letter)
raise SystemExit(hero.write())
