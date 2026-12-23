"""Steward Quade: she runs the ring. Stand up straight. She can hear it."""
from cast466_kit import *

SKIN, WARM, DEEP = "#AC6E49", "#B24A34", "#5E301C"
HAIR, HAIR_LIT, HAIR_LOW = "#827F88", "#A29FA8", "#605D68"
COAT, COAT_DARK, SEAM = "#354A6B", "#273852", "#8FA2C2"
GOLD, BRASS, BRASS_DARK = "#C68E2C", "#C9973A", "#8A6120"
PANTS, PANTS_SEAM = "#27324A", "#6C7C9C"
LEATHER, LEATHER_SEAM = "#33262A", "#8E7050"
SHIRT = "#CFC8B8"

quade = Person("quade", {"torso": (0, .50, 0), "head": (0, 1.010, .0), "arm_l": (-.158, .880, 0), "arm_r": (.158, .880, 0),
                         "leg_l": (-.082, .50, 0), "leg_r": (.082, .50, 0)})
SKULL = blend(.06, egg((0, 1.215, .004), (.164, .158, .156)), egg((0, 1.112, -.036), (.116, .088, .106)))
COAT_FORM = blend(.045, form([(.330, .232, .188, .204), (.42, .212, .168, .182), (.52, .178, .142, .150), (.590, .152, .122, .126), (.68, .158, .128, .126), (.80, .164, .126, .124), (.89, .130, .100, .104), (.955, .080, .072, .076), (1.0, .062, .060, .064)],
                               2.2, [(6, .3, .045), (4, 1.2, .02)]), limb([(-.130, .876, 0), (.130, .876, 0)], [.070, .070]))
COAT_FORM = creased(COAT_FORM, [((-.15, .645, -.08), (-.04, .630, -.14), .014, .005), ((.15, .645, -.08), (.04, .630, -.14), .014, .005),
                                ((-.12, .56, -.12), (-.17, .36, -.15), .014, .006), ((.13, .56, -.12), (.18, .36, -.15), .014, .006),
                                ((-.07, .56, .15), (-.10, .36, .19), .014, .006), ((.07, .56, .15), (.10, .36, .19), .014, .006)])
C, R = A([0, 1.222, .012]), A([.174, .158, .164])


def head():
    neck = limb([(0, .93, .010), (0, 1.09, .004)], [.052, .052])
    head_on(quade, SKULL, ((0, 1.140, -.166), (.021, .024, .027)), neck, SKIN, WARM, (.176, 1.148, .010, .92, .55), (.104, 1.106, -.115),
            (-.21, .91, -.23), (.21, 1.40, .20), nose_k=.22, ear_dark="#743A22")
    front = Face.on(SKULL, (0, 1.160, 0))
    Eyes(quade, front, .066, .014, .035, .042, iris="#6A7486", ink="#151014", lash="#2A2228", lashes=1, look=(0, 0), big=.94, pupil=.62, line=.0050, smile=0, lid=.66)
    for s in (-1, 1):
        pts = [(s * .026, .064), (s * .054, .073), (s * .082, .074), (s * .108, .058)]
        brow(quade, front, HAIR_LIT, pts if s > 0 else pts, .0105, lift=.004)
        quade.add("head", DEEP, front.line([(s * .046, -.040), (s * .068, -.044), (s * .090, -.036)], A([.0007, .0018, .0007]), .0003, 5), "skin")
        quade.add("head", DEEP, front.line([(s * .108, .000), (s * .118, .004)], A([.0016, .0006]), .0003, 5), "skin")
        quade.add("head", DEEP, front.line([(s * .036, -.050), (s * .046, -.064), (s * .049, -.080)], A([.0006, .0018, .0006]), .0003, 5), "skin")
    smile(quade, front, [(-.034, -.084), (-.016, -.080), (.004, -.0795), (.022, -.080), (.036, -.077)], "#6E2C20", .0046, dimples=False)
    quade.add("head", DEEP, front.line([(-.014, -.102), (.002, -.1005), (.016, -.102)], A([.0007, .0020, .0007]), .0004, 5), "skin")


def hair():
    cap = cut(.02, egg(C, R), egg((0, 1.120, -.185), (.156, .172, .165)))
    quade.add("head", HAIR_LOW, skin(cap, (-.21, 1.04, -.18), (.21, 1.40, .21), .0130, 200), "satin")

    def on(az, y, out):
        k = max(.05, 1 - ((y - C[1]) / R[1])**2)**.5
        return A([sin(az) * (R[0] * k + out), y, C[2] - cos(az) * (R[2] * k + out)])
    # Short, combed back from the temples and tucked in at the nape; every lock where she put it.
    for i, az in enumerate(np.linspace(1.12, 2 * pi - 1.12, 17)):
        s = 1 if az < pi else -1
        back = 1 - abs(az - pi) / 2.02
        drift = s * .20 * (1 - back)
        low = 1.120 - .062 * back
        pts = [on(az - drift * .6, 1.290, -.012), on(az, 1.225, .012), on(az + drift * .7, 1.165 - .03 * back, .016), on(az + drift * 1.5, low, .004 - .004 * back)]
        quade.add("head", (HAIR, HAIR_LIT, HAIR)[i % 3], comb(pts, .046, [sin(az), 0, -cos(az)], .50, 8, 3, .16, root=.7, tip=.12, belly=.35), "satin")
    for s in (-1, 1):
        for pts, size, color in (([(s * .085, 1.300, -.125), (s * .128, 1.262, -.126), (s * .160, 1.205, -.098), (s * .170, 1.150, -.062)], .036, HAIR_LIT),
                                 ([(s * .150, 1.235, -.072), (s * .168, 1.180, -.070), (s * .166, 1.125, -.066), (s * .156, 1.080, -.078)], .026, HAIR)):
            quade.add("head", color, comb(pts, size, [s, .1, -.6], .50, 8, 3, .16, tip=.08), "satin")


def steward_cap():
    """Peaked, brushed, square on her head: a gold band, a glossy peak, a brass badge with a little ring on it."""
    part = "head__StewardCap"
    tip = pitch(.09)
    mid = A([0, 1.278, .010])
    a = np.linspace(0, 2 * pi, 41) + pi / 2
    front = np.maximum(0, -np.sin(a))**1.5

    def rows(table):
        out = []
        for r, y, rise in table:
            out.append(np.c_[np.cos(a) * r * 1.03, y + rise * front, np.sin(a) * r * .97] @ tip.T + mid)
        return A(out)
    quade.add(part, COAT_DARK, sheet(rows([(.166, -.006, 0), (.179, -.008, 0), (.181, .004, 0), (.181, .050, .004), (.176, .056, .004)]), False, out=mid))
    crown = rows([(.176, .050, .004), (.184, .056, .008), (.203, .072, .020), (.224, .092, .036), (.232, .106, .046), (.226, .120, .052), (.200, .129, .050), (.120, .138, .026), (.060, .144, .010), (.004, .146, .0)])
    quade.add(part, COAT, sheet(crown, False, None, None, out=mid))
    ring = crown[4] + [0, .000, 0]
    n = unit((ring - mid) * [1, 0, 1])
    quade.add(part, COAT_DARK, loop(ring + n * .001, .0052, sides=6, normal=n), "cloth")
    quade.add(part, SEAM, run(crown[6] + [0, .0012, 0], np.tile(Y, (41, 1)), .0018, .026))
    band = rows([(.181, .010, 0), (.1865, .012, 0), (.1870, .036, .003), (.181, .038, .003)])
    quade.add(part, GOLD, sheet(band, False, out=mid), "satin")
    for k, w in ((.012, 1), (.0365, 1)):
        q = rows([(.1875, k, .002)])[0]
        quade.add(part, BRASS_DARK, loop(q, .0022, sides=5, normal=unit((q - mid) * [1, 0, 1])), "satin")
    # The peak.
    b = np.linspace(-1.12, 1.12, 21)
    grid = []
    for t in np.linspace(0, 1, 6):
        reach = .176 + .082 * t * np.cos(b * .80)**.8
        grid.append(np.c_[np.sin(b) * reach * 1.03, -.002 - .036 * t**1.3 - .012 * (1 - np.cos(b)) * t, -np.cos(b) * reach * .97] @ tip.T + mid)
    g = A(grid)
    quade.add(part, "#1E1A24", cloth(g, .0095), "gloss")
    quade.add(part, GOLD, sweep(g[-1] + [0, .003, 0], .0050, None, 6), "satin")
    # Cord over the peak, a button at each end.
    q = np.c_[np.sin(b) * .190 * 1.03, .013 - .010 * np.cos(b * 1.3), -np.cos(b) * .192 * .97] @ tip.T + mid
    quade.add(part, BRASS, sweep(q, .0062, None, 6), "satin")
    for k in (0, -1):
        o = unit((q[k] - mid) * [1, 0, 1])
        quade.add(part, BRASS, skin(egg(q[k] + o * .004, (.0115, .0115, .0065), lean(Z, o)), q[k] - .024, q[k] + .024, .0060, 60), "metal")
    # Badge: a shield, a ring and the ship that holds it.
    at = A([0, .078, -.2140]) @ tip.T + mid
    rot = tip @ pitch(-.42)
    plate = lambda o, z, t: skin_plate(o, at, rot, z, t)
    shield = poly([(-.026, .024), (0, .034), (.026, .024), (.023, -.012), (0, -.034), (-.023, -.012)], .005, 3)
    quade.add(part, BRASS, plate(shield, 0, .010), "metal")
    quade.add(part, BRASS_DARK, plate(shield * .78, .010, .0015), "metal")
    c = np.linspace(0, 2 * pi, 17)
    quade.add(part, BRASS, loop(at + np.c_[np.cos(c) * .013, np.sin(c) * .013, np.full(17, -.0125)] @ rot.T, .0030, sides=5, normal=rot @ -Z), "metal")
    quade.add(part, BRASS, plate(oval((0, 0), .0055, .0055, 10), .010, .006), "metal")


def skin_plate(outline, at, rot, z, t):
    """A flat piece with a softened front edge, facing -Z at `at`."""
    o = A(outline)
    c = o.mean(0)
    rows = []
    for k, d in ((1, z - .004), (1, z + t * .6), (.90, z + t)):
        q = c + (o - c) * k
        rows.append(np.c_[q, np.full(len(q), -d)] @ rot.T + at)
    m = A([*c, -z]) @ rot.T + at
    return sheet(rows, True, None, rot @ -Z, m)


def torso():
    hole = egg((0, 1.000, -.036), (.054, .075, .054))
    quade.add("torso", COAT, skin(cut(.006, keep(.006, COAT_FORM, above(.360), below(.975)), hole), (-.28, .33, -.23), (.28, 1.02, .24), .0115, 900))
    p, n = girdle(COAT_FORM, .372, 49)
    quade.add("torso", GOLD, loop(p + n * .002, .0095, .0060, 6, n), "satin")
    p, n = girdle(COAT_FORM, .396, 49)
    quade.add("torso", SEAM, run(p + n * .001, n))
    quade.add("torso", SHIRT, skin(limb([(0, .92, .006), (0, 1.000, .004)], [.056, .055]), (-.08, .86, -.08), (.08, 1.03, .08), .0100, 150))
    g = collar(quade, COAT, (0, .950, .006), .068, .066, .060, .038, .34, .80, .0100)
    q = g[:, -1]
    quade.add("torso", GOLD, sweep(q, .0050, None, 5), "satin")
    front = Face.on(COAT_FORM, (0, .66, 0))
    # The overlapping front, buttoned across.
    edge = A([(.086, .190), (.092, .10), (.082, -.05), (.086, -.16), (.098, -.270)])
    flap = np.r_[edge[::-1], A([(.050, .232), (-.050, .232)]), edge * [-1, 1]]
    quade.add("torso", COAT, front.inlay(poly(flap, .004, 2), .0062, .10, (0, .5, .8), sink=.002))
    for s in (-1, 1):
        quade.add("torso", SEAM, front.stitches(smooth_path(np.c_[(edge - [.010, 0]) * [s, 1], np.zeros(5)], 4)[:, :2], .0020, .36, .024, .0068))
    for v in (.165, .085, .005, -.135):
        for s in (-1, 1):
            w = .056
            quade.add("torso", BRASS, front.dot(s * w, v, .0135, .0160, sides=12, base=.004), "metal")
            quade.add("torso", BRASS_DARK, front.dot(s * w, v, .0060, .0168, sides=8, base=.012), "metal")
    p, n = girdle(COAT_FORM, .590, 49)
    quade.add("torso", LEATHER, sweep(p + n * .010, .0220, .0070, 6, n), "satin")
    for y in (-.015, .015):
        quade.add("torso", LEATHER_SEAM, run(p + n * .0170 + [0, y, 0], n))
    low = Face.on(COAT_FORM, (0, .590, 0))
    q, m = low.at([0.], [0.])
    buckle(quade, "torso", BRASS, (q[0] + m[0] * .020, np.eye(3)), .052, .044, .0065)
    for s in (-1, 1):
        # Shoulder boards, edged and barred.
        q, m = lay(COAT_FORM, [(s * .085, .945, .004), (s * .125, .945, .004), (s * .172, .938, .004)], 3)
        quade.add("torso", GOLD, sweep(q + m * .0060, .0340, .0065, 6, m), "satin")
        quade.add("torso", COAT_DARK, sweep(q[:-1] + m[:-1] * .0100, .0250, .0055, 6, m[:-1]), "cloth")
        for k in (2, 4):
            quade.add("torso", BRASS, sweep(A([q[k] + m[k] * .0165 - [0, 0, .017], q[k] + m[k] * .0165 + [0, 0, .017]]), .0036, None, 5), "metal")
        t = np.linspace(-.030, .030, 7)
        for z in t:  # A short fringe over the sleeve.
            b = q[-1] + m[-1] * .004 + [0, 0, z]
            quade.add("torso", GOLD, sweep(A([b, b + [s * .012, -.010, 0], b + [s * .015, -.030, 0]]), A([.0046, .0050, .0036]), None, 5), "satin")
        pocket(quade, "torso", Face.on(COAT_FORM, (0, .480, 0), yaw(-s * .78)), (0, .0), .046, .040, COAT, SEAM, COAT_DARK, BRASS, puff=.012)
    # Her whistle's chain, from a button to a breast pocket on her left.
    a, na = front.at([-.070], [.085])
    b, nb = front.at([-.118], [.110])
    t = np.linspace(0, 1, 15)[:, None]
    chain = a[0] * (1 - t) + b[0] * t + na[0] * .016 - np.c_[0 * t, np.sin(pi * t) * .034, 0 * t]
    quade.add("torso", BRASS, rope(settle(grow(COAT_FORM, .010), chain, 4), .0042, 7, 2, 5, 2, 0, (1, 1)), "metal")
    back = Face.on(COAT_FORM, (0, .66, 0), yaw(pi))
    quade.add("torso", SEAM, back.stitches([(-.12, .205), (0, .190), (.12, .205)], .0019, .36, .024, .0008))
    quade.add("torso", COAT_DARK, back.line([(0, -.110), (.001, -.19), (0, -.285)], A([.0030, .0045, .0060]), .0004, 5))
    for s in (-1, 1):
        quade.add("torso", BRASS, back.dot(s * .045, -.105, .0115, .012, sides=10, base=.003), "metal")


def limbs():
    for s in (-1, 1):
        sleeve_arm(quade, s, (s * .150, .872, 0), (s * .222, .706, .010), (s * .238, .545, -.050), aim((s * .02, -.96, -.22), (-s * .94, 0, .18), s), COAT, COAT_DARK, SKIN, DEEP,
                   r=(.066, .060, .060, .054), size=1.10, curl=(.30, .34, .38, .42), thumb=.18, spread=.04, cuff_r=.055, cuff_high=.066, cuff_thick=.013, slouch=.007)
        b, w = A([s * .222, .706, .010]), A([s * .238, .545, -.050])
        way = unit(w - b)
        for k in (.058, .026):
            cuffed(quade, "arm_r" if s > 0 else "arm_l", GOLD if k > .03 else BRASS, w - way * k, way, .0625, .012 if k > .03 else .008, .008, "satin", wobble=.002, sides=18, seed=3)
        trouser_leg(quade, s, [(.080, .52, 0), (.092, .340, -.004), (.097, .215, .004)], [.090, .078, .070], PANTS, PANTS_SEAM, None, None, top=.62, low=.180, blouse=.004)
        solid = boot(quade, "leg_r" if s > 0 else "leg_l", s * .102, s, 1.02, .98, .215, "#3A2E36", "#1D181E", "#7A5A34", "#8E7048", "#8A6120", .12, .074, 330)
        cuffed(quade, "leg_r" if s > 0 else "leg_l", "#4A3C44", A([s * .102, .208, .012]), -Y, .080, .034, .010, "satin", wobble=.002, sides=18, seed=4)


head()
hair()
steward_cap()
torso()
limbs()
longer_legs(quade, .10, .20, .40)
bigger_head(quade, 1.32, (0, 1.120, .01), .012, 9)
lit_skin(quade, SKIN)
quade.write()
