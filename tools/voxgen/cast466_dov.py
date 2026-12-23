"""Dov: the tallest of them, all legs and neck, arms folded, not convinced; hair by the wind."""
from cast466_kit import *

SKIN, WARM, DEEP = "#E2A478", "#D0583E", "#8E4A2C"
HAIR, HAIR_LIT, HAIR_LOW = "#80501F", "#9C6A30", "#62391A"
SUIT, SUIT_DARK, SEAM = "#2B3A60", "#202C4B", "#8C9AC0"
TAN, TAN_SEAM, TAN_DARK = "#A68450", "#5E4524", "#8A6A3C"

dov = Person("dov", {"torso": (0, .62, 0), "head": (0, 1.150, .0), "arm_l": (-.140, 1.000, 0), "arm_r": (.140, 1.000, 0),
                     "leg_l": (-.078, .62, 0), "leg_r": (.078, .62, 0)})
SKULL = blend(.06, egg((0, 1.345, .004), (.158, .156, .154)), egg((0, 1.245, -.040), (.112, .092, .106)))
SUIT_FORM = blend(.05, form([(.500, .070, .060, .070), (.545, .122, .096, .104), (.595, .146, .112, .118), (.64, .146, .112, .116), (.70, .134, .104, .106), (.80, .138, .108, .110), (.92, .138, .104, .108), (1.03, .104, .084, .090), (1.10, .062, .060, .064)],
                            2.2, [(5, .2, .02)]), limb([(-.115, 1.000, 0), (.115, 1.000, 0)], [.062, .062]))
SUIT_FORM = creased(SUIT_FORM, [((-.14, .735, -.08), (-.02, .72, -.13), .014, .006), ((.14, .735, -.08), (.02, .72, -.13), .014, .006),
                                ((-.12, .76, .09), (.12, .74, .10), .015, .006), ((-.14, .90, -.08), (-.04, .93, -.12), .014, -.005), ((.14, .90, -.08), (.04, .93, -.12), .014, -.005)])
C, R = A([0, 1.355, .014]), A([.168, .160, .164])


def head():
    neck = limb([(0, 1.05, .012), (0, 1.22, .004)], [.049, .050])
    head_on(dov, SKULL, ((0, 1.268, -.162), (.022, .025, .028)), neck, SKIN, WARM, (.170, 1.285, .012, 1.0, .55), (.098, 1.236, -.115),
            (-.21, 1.03, -.23), (.21, 1.52, .20), nose_k=.30, ear_dark="#A05230")
    front = Face.on(SKULL, (0, 1.290, 0))
    Eyes(dov, front, .064, .014, .034, .041, iris="#4E6B74", ink="#1C1210", lash="#33200F", lashes=0, look=(.0085, -.002), big=.92, pupil=.60, line=.0050, smile=0, lid=.40)
    brow(dov, front, HAIR_LOW, [(-.030, .066), (-.058, .070), (-.084, .066), (-.106, .052)], .0110, lift=.004)
    brow(dov, front, HAIR_LOW, [(.028, .078), (.052, .100), (.080, .106), (.106, .090)], .0110, lift=.004)
    smile(dov, front, [(-.030, -.084), (-.012, -.075), (.010, -.073), (.030, -.080), (.040, -.090)], "#8E3E2A", .0044, dimples=False)
    dov.add("head", DEEP, front.line([(-.010, -.096), (.006, -.0945), (.020, -.097)], A([.0008, .0020, .0008]), .0004, 5), "skin")


def hair():
    cap = cut(.02, egg(C, R), egg((0, 1.262, -.185), (.170, .172, .172)))
    dov.add("head", HAIR_LOW, skin(cap, (-.21, 1.18, -.18), (.21, 1.54, .21), .0130, 260), "satin")
    rng = np.random.default_rng(21)
    colors = [HAIR, HAIR_LIT, HAIR]

    def wave(az, up, long, size, sweep_by, hook, i):
        """One thick wave: out of the scalp, up, over to his left, and its end curled round on itself."""
        n = A([sin(az) * cos(up), sin(up), -cos(az) * cos(up)])
        root = C + n * R * .90
        go = unit(n * .62 + A([sweep_by, .85 * (.35 + sin(max(up, .15))), .10]))
        side = unit(np.cross(go, n) if abs(np.dot(go, n)) < .97 else A([1., 0, 0]))
        curl = unit(A([sweep_by * 1.6 + .25 * hook, 0, .05]) + side * .25 * hook)
        t = np.linspace(0, 1, 5)
        p = [root + go * long * (k - .30 * k**3) + n * long * .10 * sin(pi * k) + curl * long * (.46 * k**2.2) - A([0, 1, 0]) * long * .55 * max(0, k - .5)**1.4 for k in t]
        along = unit(p[-1] - p[0])
        flat = n + A([0, .9, -.3])
        dov.add("head", colors[i % 3], comb(p, size, flat - along * np.dot(flat, along), .50, 8, 3, .20, root=.62, tip=.04, belly=.30), "satin")
    i = 0
    for up, count, start, end, long, size in ((.02, 9, 1.85, 2 * pi - 1.85, .110, .048), (.42, 13, 1.2, 2 * pi - 1.2, .145, .054), (.80, 9, -.0, 2 * pi * 8 / 9, .185, .056), (1.18, 5, .2, .2 + 2 * pi * .8, .185, .058), (1.5, 1, 0, 0, .20, .056)):
        for az in np.linspace(start, end, count):
            low = up < .5
            wave(az + (rng.random() - .5) * .2, up + (rng.random() - .5) * .12, long * (.88 + .3 * rng.random()), size, (-.30 if not low else .42 * np.sign(sin(az)) * (abs(sin(az)) > .2)), 1 if i % 2 else -1, i)
            i += 1
    for x, y, k in ((.0, 0, 1), (-.062, -.012, 0), (.062, -.008, 2), (-.030, -.062, 2), (.034, -.066, 1)):  # The crown, falling behind.
        dov.add("head", colors[k], comb([(x * .5, 1.520 + y, .070), (x, 1.515 + y, .165), (x * 1.3, 1.450 + y, .215), (x * 1.5 + .012, 1.390 + y, .222), (x * 1.7 + .03, 1.372 + y, .250)], .056, [x, .5, 1], .52, 8, 3, .18, belly=.3), "satin")
    # Over the brow: a quiff, and two that would not go up with the rest.
    for pts, size, k in (([(.070, 1.470, -.110), (.050, 1.505, -.170), (-.010, 1.530, -.196), (-.070, 1.512, -.196), (-.092, 1.476, -.184)], .056, 1),
                         ([(.100, 1.455, -.095), (.120, 1.482, -.140), (.112, 1.474, -.176), (.084, 1.438, -.186), (.062, 1.424, -.180)], .042, 0),
                         ([(-.050, 1.480, -.110), (-.090, 1.500, -.150), (-.136, 1.478, -.150), (-.158, 1.436, -.130), (-.150, 1.412, -.118)], .048, 2),
                         ([(.010, 1.490, -.120), (.000, 1.486, -.170), (-.022, 1.452, -.188), (-.010, 1.418, -.186), (.012, 1.412, -.186)], .034, 1)):
        dov.add("head", colors[k], comb(pts, size, A([0, .3, -1]), .58, 9, 3, .15, belly=.35), "satin")
    for s in (-1, 1):
        dov.add("head", HAIR, comb([(s * .148, 1.40, -.045), (s * .166, 1.345, -.050), (s * .162, 1.290, -.052), (s * .150, 1.248, -.062)], .034, [s, 0, -.2], .5, 7, 3, .12), "satin")


def torso():
    hole = egg((0, 1.10, -.030), (.052, .070, .052))
    dov.add("torso", SUIT, skin(cut(.006, keep(.006, SUIT_FORM, below(1.075)), hole), (-.21, .47, -.17), (.21, 1.12, .17), .0110, 760))
    collar(dov, SUIT, (0, 1.040, .006), .062, .062, .078, .02, .30, 0, .0100, seam=SEAM, stand=1)
    front = Face.on(SUIT_FORM, (0, .86, 0))
    dov.add("torso", SUIT_DARK, front.inlay(poly([(-.013, -.17), (.013, -.17), (.012, .190), (-.012, .190)], .003, 2), .004, .12, (0, .6)))
    zig = np.linspace(-.165, .186, 40)
    dov.add("torso", STEEL, front.line(np.c_[.0022 * (-1.0)**np.arange(40), zig], .0030, .0046, 4), "metal")
    p, n = front.at([.0], [.160])
    p, n = p[0], n[0]
    dov.add("torso", STEEL, skin(egg(p + n * .009, (.008, .010, .006)), p - .02, p + .025, .0055, 50), "metal")
    ring = np.linspace(0, 2 * pi, 13)
    dov.add("torso", STUD, loop(p + n * .013 + np.c_[np.cos(ring) * .009, np.sin(ring) * .013 - .020, 0 * ring], .0028, sides=5, normal=Z), "metal")
    # Straps: over the shoulders, down into the belt behind.
    for s in (-1, 1):
        q, m = strap(dov, "torso", TAN, SUIT_FORM, [(s * .072, .70, -.13), (s * .076, .84, -.13), (s * .080, .96, -.12), (s * .082, 1.055, -.05), (s * .082, 1.060, .03), (s * .074, .97, .12), (s * .040, .84, .13), (s * .020, .72, .13)],
                     .0200, .0065, .004, TAN_SEAM, 3)
        i = 6
        rot = facing(m[i])
        buckle(dov, "torso", STEEL, (q[i] + m[i] * .013, rot), .024, .015, .0042)
    p, n = girdle(SUIT_FORM, .672, 45)
    dov.add("torso", TAN_DARK, sweep(p + n * .005, .0200, .0065, 6, n), "satin")
    for y in (-.0135, .0135):
        dov.add("torso", TAN_SEAM, run(p + n * .0112 + [0, y, 0], n))
    low = Face.on(SUIT_FORM, (0, .672, 0))
    q, m = low.at([0.], [0.])
    buckle(dov, "torso", STEEL, (q[0] + m[0] * .013, np.eye(3)), .034, .025, .0055)
    wide = blend(.02, SUIT_FORM, egg((0, .64, 0), (.158, .12, .126)))
    for s, turned, w in ((1, -.80, .038), (-1, .78, .034), (-1, 1.55, .030)):
        pocket(dov, "torso", Face.on(wide, (0, .652, 0), yaw(turned)), (0, -.008), w, .036, TAN, TAN_SEAM, TAN_DARK, puff=.034)
    back = Face.on(SUIT_FORM, (0, .90, 0), yaw(pi))
    dov.add("torso", SEAM, back.stitches([(-.105, .055), (0, .040), (.105, .055)], .0019, .36, .024, .0008))


def arms():
    """Folded: his right over his left, one hand on his arm, the other tucked away."""
    for s, elbow, wrist, d, palm, curl, thumb in ((1, (.222, .800, -.105), (-.100, .872, -.232), (-.90, .16, .40), (-.35, 0, 1), (.30, .34, .38, .42), .05),
                                                  (-1, (-.222, .795, -.100), (.112, .792, -.196), (.92, .04, .36), (.3, 0, 1), (.20, .22, .25, .3), .3)):
        first = len(dov.bits)
        sleeve = sleeve_arm(dov, s, (s * .138, .992, 0), elbow, wrist, aim(d, palm, s), SUIT, SUIT_DARK, SKIN, DEEP, r=(.056, .053, .054, .046), size=1.10, curl=curl, thumb=thumb,
                   cuff_r=.047, cuff_high=.034, cuff_thick=.011, seam=SEAM, slouch=.009)
        for bit in dov.bits[first:]:
            bit[0] = "torso__FoldedArms"
        patch(dov, "arm_r" if s > 0 else "arm_l", Face.on(sleeve, elbow, facing((s * .8, -.25, .35))), oval((0, .006), .034, .044, 14, 0, .85), TAN, TAN_SEAM, .0065, cross=False)


def limbs():
    for s in (-1, 1):
        trouser_leg(dov, s, [(.076, .635, 0), (.088, .420, -.008), (.094, .222, .004)], [.080, .072, .070], SUIT, SEAM, TAN, TAN_SEAM, SUIT, SUIT_DARK,
                    knee=(0, -.015), pad=(.036, .046), pocket_at=(0, .062), pocket_size=(.042, .046), top=.73, low=.175, blouse=.016)
        work_boot(dov, "leg_r" if s > 0 else "leg_l", s * .100, s, 1.0, .98, .205)


head()
hair()
torso()
arms()
limbs()
longer_legs(dov, .085, .22, .50)
bigger_head(dov, 1.28, (0, 1.270, .01), .012, 9)
lit_skin(dov, SKIN)
dov.write()
