"""Dr. Tibby: small, round and delighted, in riveted goggles, with a teacup and one sleeve still smoking."""
from cast_sculpt import *

SKIN, WARM, HAIR, HAIR_LIT, HAIR_DARK = "#E9A680", "#DE6250", "#A03A1B", "#AC4420", "#8E3218"
SUIT, SUIT_DARK, THREAD, KNIT = "#37801C", "#235A12", "#B4BE48", "#D8C093"
BRASS, LEATHER, GLOVE, BOOT = "#BE8D34", "#542E20", "#643626", "#6E3B27"

tibby = Person("tibby", {"torso": (0, .30, 0), "head": (0, .665, .01), "arm_l": (-.195, .59, .01), "arm_r": (.195, .59, .01),
                         "leg_l": (-.112, .27, 0), "leg_r": (.112, .27, 0), "arm_l__Teacup": (-.405, .555, -.225)})

SKULL = blend(.09, egg((0, .885, .005), (.200, .200, .180)), egg((-.108, .782, -.045), (.124, .108, .118)),
              egg((.108, .782, -.045), (.124, .108, .118)), egg((0, .742, -.055), (.11, .080, .105)))
CAP = cut(.03, egg((0, .945, .035), (.232, .205, .205)), egg((0, .865, -.18), (.194, .205, .17)))
PEAR = blend(.09, egg((-.118, .295, .0), (.160, .165, .190)), egg((.118, .295, .0), (.160, .165, .190)), egg((0, .36, -.005), (.19, .12, .18)))
WAIST = blend(.10, egg((0, .455, -.005), (.212, .13, .178)), egg((0, .535, .0), (.185, .100, .148)), limb([(-.13, .565, .01), (.13, .565, .01)], [.068, .068]))
BODY = blend(.05, WAIST, grow(PEAR, -.006))
EYE_Y = .897


def pic(px, py, z):
    """A place in the front view: pixels across and down, meters toward the back."""
    return ((px - 385) * .00132, (998 - py) * .00132, z)


def tress(points, size, flat=.6, steps=3, sides=7, color=HAIR, middle=(0, .93, .03), **more):
    q = smooth_path(A(points, float), steps)
    comb = .86 + .14 * np.cos(np.arange(sides) * pi)  # every other column darker: combed strands
    tibby.add("head", color, lock(points, size, flat, steps, sides, unit(q - A(middle)), **more), "satin", lambda p, n: np.tile(comb, len(p) // sides + 1)[:len(p)] if sides % 2 == 0 else np.ones(len(p)))


def head():
    nose = egg((0, .848, -.196), (.033, .027, .033))
    whole = blend(.03, blend(.014, SKULL, nose), limb([(0, .62, .01), (0, .74, .01)], [.09, .09]))
    front = Face.on(SKULL, (0, .85, 0))

    def glow(p, n):
        base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
        d = np.min([np.linalg.norm((p - A([s * .150, .782, -.13])) / [.066, .042, .1], axis=1) for s in (-1, 1)], 0)
        k = np.exp(-d**4) * .68
        k = np.maximum(k, .62 * np.exp(-(np.linalg.norm((p - A([0, .848, -.215])) / .036, axis=1))**4))
        return base + (warm - base) * k[:, None]
    tibby.add("head", SKIN, skin(whole, (-.26, .60, -.27), (.26, 1.11, .23), .0095, 1160), "skin", glow)
    for s in (-1, 1):
        ear = cut(.012, egg((s * .222, .815, .03), (.022, .046, .034), yaw(s * .35)), egg((s * .243, .818, .012), (.012, .028, .018)))
        tibby.add("head", SKIN, skin(ear, (s * .222 - .055, .75, -.03), (s * .222 + .055, .88, .09), .0075, 120), "skin")

    Eyes(tibby, front, .101, .040, .037, .041, iris="#4A2415", ink="#1D0F0B", lash="#331710", lashes=3, look=(-.002, -.003), big=1.0, pupil=.68, line=.0052)
    brow(tibby, front, "#6E2A17", [(.046, .163), (.072, .176), (.100, .168)], .0085)
    brow(tibby, front, "#6E2A17", [(-.046, .163), (-.072, .176), (-.100, .168)], .0085)
    for u, v in ((.052, -.012), (.070, -.024), (.090, -.014), (.108, -.030), (.080, -.044)):
        for s in (-1, 1):
            tibby.add("head", "#BE6A45", front.dot(s * u, v, .0034, .0010, sides=5))

    # An open laugh: dark bowl, top teeth, tongue, a lip fold and dimples.
    t = np.linspace(0, 1, 15)
    top = np.c_[-.047 + .094 * t, -.052 - .008 * np.sin(pi * t)]
    low = np.c_[.047 - .094 * t, -.052 - .074 * np.sin(pi * t)**.62]
    laugh = np.vstack([top, low[1:-1]])
    tibby.add("head", "#5A1A17", front.inlay(laugh, .0022, .06, middle=(0, -.085)), "satin")
    teeth = np.vstack([top * [.80, 1] + [0, -.0035], np.c_[.033 - .066 * t[::2], -.060 - .0115 * np.sin(pi * t[::2])**.5]])
    tibby.add("head", "#FFF9EC", front.inlay(teeth, .0055, .10, middle=(0, -.064), bulge=.001), "gloss")
    tibby.add("head", "#D65E55", front.inlay(oval((0, -.110), .027, .0165, 16, top=1.15), .0050, .25, bulge=.004), "satin")
    tibby.add("head", "#B9593F", front.line(closed(laugh), .0030, .0012, 5), "skin")
    for s in (-1, 1):
        tibby.add("head", "#BC5C40", front.line([(s * .048, -.040), (s * .057, -.050), (s * .055, -.061)], A([.001, .0032, .001]), .001, 5), "skin")
    goggles(front)


def goggles(front):
    """Two brass portholes on a leather strap, worn over the eyes, with the light catching the glass."""
    solid = blend(.03, grow(SKULL, .006), egg((0, .935, .035), (.264, .30, .240)))
    for s in (-1, 1):
        rot = yaw(-s * .30) @ pitch(.05)
        at = A([s * .112, EYE_Y, -.205])

        def put(shape):
            if isinstance(shape, list):
                return [put(q) for q in shape]
            return shape[0] @ rot.T + at, shape[1] @ rot.T, shape[2]
        lie = pitch(-pi / 2)  # the lathe's axis comes to the front
        tibby.add("head", BRASS, put(turn([(.069, -.004), (.071, .010), (.077, .016), (.088, .016), (.0945, .011), (.095, .001), (.089, -.005)][::-1], 18, lie)), "metal")
        tibby.add("head", "#8A6022", put(turn([(.087, -.075), (.088, -.040), (.086, -.004)], 16, lie)), "metal")
        tibby.add("head", "#8A6022", put(turn([(.0695, .008), (.0695, -.030)][::-1], 16, lie)), "metal")
        for i in range(10):
            a = i * 2 * pi / 10 + .3
            stud = turn([(.0062, 0), (.0050, .0040), (.0, .0052)], 5, lie, (.0835 * cos(a), .0835 * sin(a), -.0155))
            tibby.add("head", "#D9AE55", put(stud), "metal")
        for r, b, e, w in ((.058, 1.9, 2.75, .0034), (.047, 2.05, 2.5, .0024)):
            a = np.linspace(b, e, 7)
            p = np.c_[r * np.cos(a), r * np.sin(a), np.full(7, -.004)]
            tibby.add("head", "#FFFFFF", put(sweep(p, w * np.sin(np.linspace(.25, pi - .25, 7)), .001, 5, Z)), "glow")
        # The hinge plates and the strap's own buckle.
        for x, w, h in ((.098, .012, .030), (.120, .009, .024)):
            tibby.add("head", BRASS, put(skin(block((s * x, 0, .022 + (x - .09) * .5), (w, h, .012), .005), (s * x - .02, -.04, .0), (s * x + .02, .04, .06), .0065, 60)), "metal")
    tibby.add("head", LEATHER, skin(limb([(-.030, EYE_Y - .002, -.202), (0, EYE_Y + .004, -.211), (.030, EYE_Y - .002, -.202)], [.015, .013, .015]),
                                    (-.06, .86, -.24), (.06, .94, -.17), .0065, 110), "satin")
    mid, out = ring_on(solid, (0, EYE_Y, 0), pitch(-.06), 19, .45, -.52, pi + .52)
    tibby.add("head", LEATHER, sweep(mid + out * .006, .0235, .0075, 8, out), "satin")
    for v in (-.0165, .0165):
        tibby.add("head", "#9A6238", sweep(mid[::1] + out * .0135 + [0, v, 0], .0016, None, 4, out), "satin")
    for s in (-1, 1):
        side = Face.on(grow(solid, .012), (0, EYE_Y - .006, 0), yaw(-s * 1.52))
        buckle(tibby, "head", BRASS, side.frame(0, .008), .044, .058, .005)


def hair():
    tibby.add("head", HAIR, skin(CAP, (-.26, .72, -.19), (.26, 1.17, .26), .0125, 280), "satin")
    # Combed up from the brow, the temples and the nape into the knot, each tuft crossing the next.
    knot = A([0, 1.125, .045])
    rng = np.random.default_rng(8)
    for i, a in enumerate(np.linspace(-.42, pi + .42, 9)):
        lean = .30 if i % 2 else -.16
        a = a + .10 * (rng.random() - .5)
        out = 1 + .05 * (i % 2)
        foot = A([.226 * cos(a), .872 - .055 * max(sin(a), 0) + .03 * (i % 2), .035 + .204 * sin(a)])
        mid = A([.250 * out * cos(a + lean * .4), 1.00, .035 + .226 * out * sin(a + lean * .4)])
        high = A([.170 * out * cos(a + lean), 1.108, .04 + .162 * out * sin(a + lean)])
        tress([foot, mid, high, knot + A([cos(a + lean), 0, sin(a + lean)]) * .06], .070 + .012 * rng.random(), .42, 3, 8, (HAIR, HAIR_LIT, HAIR_DARK)[i % 3], root=.40, tip=.3, belly=.5)
    for s in (-1, 1):
        tress([(s * .118, 1.000, -.158), (s * .150, 1.040, -.146), (s * .165, 1.090, -.110), (s * .100, 1.135, -.05), (s * .03, 1.14, .02)], .046, .5, 3, 8, HAIR_LIT if s > 0 else HAIR, root=.03, tip=.3, belly=.5)
        tress([(s * .196, .925, -.118), (s * .222, .975, -.104), (s * .236, 1.035, -.070), (s * .180, 1.108, -.02), (s * .06, 1.145, .03)], .052, .5, 3, 8, HAIR if s > 0 else HAIR_LIT, root=.03, tip=.3, belly=.5)
    # The forelock: up off the brow, over, and down to a point between the goggles.
    tress([(.060, 1.070, -.150), (.015, 1.120, -.170), (-.045, 1.115, -.192), (-.078, 1.062, -.208), (-.058, 1.018, -.214), (-.012, .990, -.216)],
          .040, .62, 4, 9, HAIR_LIT, root=.6, tip=.04, belly=.42, groove=.08)
    tress([(.050, 1.075, -.150), (.020, 1.095, -.180), (-.020, 1.088, -.200), (-.040, 1.052, -.208), (-.020, 1.022, -.212)], .026, .6, 3, 7, HAIR_DARK, root=.6, belly=.4)

    # The knot: loops that spring out of the middle, over, and tuck themselves in below.
    core = egg((0, 1.170, .045), (.125, .075, .115))
    tibby.add("head", HAIR_DARK, skin(core, (-.15, 1.07, -.09), (.15, 1.27, .18), .014, 120), "satin")
    for i, (a, far, up, lean, size) in enumerate(((-1.75, .150, .135, .030, .050), (-.95, .195, .110, -.030, .046), (-.15, .185, .140, .040, .050), (.55, .205, .100, -.03, .045),
                                                  (1.25, .165, .135, .035, .050), (2.05, .180, .105, -.035, .047), (2.75, .205, .125, .030, .046), (3.55, .190, .145, -.03, .052), (4.05, .165, .095, .03, .040))):
        d, side = A([cos(a), 0, sin(a) * .85]), A([-sin(a), 0, cos(a)])
        path = [knot + d * .02 - side * lean + [0, .060, 0], knot + d * far * .42 - side * lean * .5 + [0, up * 1.12, 0], knot + d * far * .80 + side * lean * .4 + [0, up * 1.02, 0],
                knot + d * far + side * lean + [0, up * .52, 0], knot + d * far * .84 + side * lean * 1.4 + [0, .012, 0], knot + d * far * .52 + side * lean * 1.4 + [0, -.006, 0]]
        tress(path, size, .50, 2, 8, (HAIR, HAIR_LIT, HAIR_DARK)[i % 3], knot + A([0, .045, 0]), root=.6, tip=.30, belly=.5)
    for a, r, up in ((-1.2, .075, .145), (.6, .085, .150), (2.4, .080, .140), (3.6, .070, .155)):
        d = A([cos(a), 0, sin(a)])
        tress([knot - d * r * .5 + [0, .100, 0], knot + d * r * .1 + [0, up + .012, 0], knot + d * r * 1.05 + [0, up, 0], knot + d * r * 1.7 + [0, up * .62, 0], knot + d * r * 1.35 + [0, up * .40, 0]],
              .034, .55, 2, 6, HAIR_LIT if r > .076 else HAIR, knot, root=.5, tip=.2, belly=.5)

    # Loose ends that got away.
    for z, size, line in ((-.02, .015, [(262, 165), (215, 145), (203, 105), (216, 82), (238, 76)]),
                          (-.05, .017, [(275, 185), (205, 140), (166, 140), (152, 165), (160, 190)]),
                          (-.09, .018, [(240, 262), (165, 304), (128, 292), (117, 262), (135, 240)]),
                          (-.07, .017, [(222, 325), (150, 338), (114, 365), (112, 398), (136, 414)]),
                          (-.04, .015, [(222, 368), (178, 385), (160, 425), (166, 455), (186, 466)]),
                          (-.03, .014, [(224, 390), (203, 430), (212, 462), (224, 474), (212, 492)]),
                          (.03, .015, [(520, 95), (548, 76), (578, 74), (590, 52), (566, 41)]),
                          (.02, .018, [(515, 105), (565, 90), (598, 108), (606, 142), (588, 172)]),
                          (-.07, .018, [(545, 265), (602, 284), (632, 262), (630, 228), (604, 212)]),
                          (-.09, .018, [(545, 288), (610, 286), (640, 312), (636, 342), (612, 362)]),
                          (-.05, .015, [(555, 345), (605, 382), (614, 415), (606, 446), (584, 450)]),
                          (-.03, .014, [(560, 385), (545, 425), (548, 448), (572, 468)])):
        line = A(line, float)
        line[:, 0] = 385 + (line[:, 0] - 385) * .96
        tress([pic(x, y, z - .012 * i) for i, (x, y) in enumerate(line)], size * 1.05, .8, 3, 5, HAIR_LIT if z < -.06 else HAIR, root=1.0, tip=.05, belly=.2)
    for s, x in ((-1, .06), (1, .11), (-1, .15), (1, .02)):
        tress([(s * x, .86, .222), (s * (x + .02), .79, .240), (s * (x + .01), .735, .232), (s * (x - .03), .72, .240), (s * (x - .035), .745, .252)], .018, .75, 3, 5, HAIR, root=.8, tip=.08)


def collar():
    """A fat ribbed roll of knitting for a neck."""
    n, prof = 76, [(.130, .604), (.184, .601), (.212, .617), (.221, .643), (.208, .670), (.176, .684), (.135, .672), (.05, .655)]
    a = np.arange(n) * 2 * pi / n
    rib = np.where(np.arange(n) % 2 == 0, 1.008, .985)
    rows = []
    for i, (r, y) in enumerate(prof):
        rr = r * (rib if 0 < i < 6 else 1)
        rows.append(np.c_[rr * np.cos(a), y + .006 * np.sin(a * 2 + 1) + .004 * np.sin(a * 5), rr * np.sin(a) * .92 + .002])
    shade = np.where(np.arange(n) % 2 == 0, 1.0, .78)
    tibby.add("torso", KNIT, sheet(rows, True), "cloth", lambda p, q: np.tile(shade, len(prof)))


def torso():
    suit = creased(BODY, [((-.17, .52, -.10), (-.06, .50, -.17), .014, .006), ((.17, .52, -.10), (.06, .50, -.17), .014, .006),
                          ((-.20, .37, -.05), (-.12, .34, -.18), .016, -.006), ((.20, .37, -.05), (.12, .34, -.18), .016, -.006),
                          ((-.10, .56, .13), (.10, .53, .14), .018, -.006)])
    tibby.add("torso", SUIT, skin(suit, (-.31, .11, -.23), (.31, .69, .23), .0105, 780))
    collar()
    front = Face.on(BODY, (0, .50, 0))
    # Zip: a dark tape, brass teeth, the pull and its tab; stitches either side.
    tibby.add("torso", KNIT, front.inlay(poly([(-.026, .112), (.026, .112), (.004, .066), (-.004, .066)], .004, 2), .004, .1))
    tibby.add("torso", "#3B3A20", front.inlay(poly([(-.0085, .080), (.0085, .080), (.0085, -.040), (-.0085, -.040)], .002, 2), .0025, .15))
    for i in range(10):
        tibby.add("torso", BRASS, front.dot((-1)**i * .0026, .066 - i * .0095, .0058, .0065, .0036, 5), "metal")
    for s in (-1, 1):
        tibby.add("torso", SUIT, front.line([(s * .030, .112), (s * .010, .074), (s * .012, .02), (s * .012, -.04)], .0055, .002, 6))
        tibby.add("torso", THREAD, front.stitches([(s * .040, .105), (s * .023, .072), (s * .023, -.035)], .0020, .35, .014, .0012))
        tibby.add("torso", SUIT_DARK, front.line([(s * .120, .118), (s * .150, .06), (s * .165, -.02)], .0018, .0, 4))
        tibby.add("torso", THREAD, front.stitches([(s * .113, .118), (s * .143, .06), (s * .158, -.02)], .0019, .35, .014, .0008))
    at, rot = front.frame(0, .062)
    tibby.add("torso", BRASS, skin(moved(blend(.004, block((0, .004, -.009), (.010, .012, .006), .004), block((0, -.022, -.011), (.0065, .017, .0035), .003)), at, rot),
                                   at - .055, at + .055, .005, 170), "metal")
    # Chest pockets: hers left of the zip is empty but for a scorch, the other is full of tools.
    empty = tilted(poly([(-.042, -.040), (.042, -.040), (.043, .030), (-.043, .030)], .008, 3), (-.088, .006), .05)
    tibby.add("torso", SUIT, front.inlay(empty, .0075, .10, (0, .5, .8)))
    tibby.add("torso", THREAD, front.stitches(closed(A([-.088, .001]) + (empty - A([-.088, .001])) * .86), .0019, .35, .013, .0080))
    tibby.add("torso", SUIT, front.inlay(tilted(poly([(-.045, .008), (.045, .008), (.045, .033), (-.045, .033)], .005, 2), (-.088, .006), .05), .0125, .12, (0, .6), sink=0))
    scorch = tilted(poly([(-.022, .012), (-.006, .016), (.020, .008), (.012, -.004), (.022, -.016), (.002, -.012), (-.012, -.020), (-.010, -.002)], .004, 2), (-.100, .066), .1)
    tibby.add("torso", "#1D3A12", front.inlay(scorch, .0016, .2, (0,)))
    full = tilted(poly([(-.040, -.040), (.040, -.040), (.041, .030), (-.041, .030)], .008, 3), (.092, .000), -.05)
    tools(front)
    tibby.add("torso", SUIT, front.inlay(full, .0185, .10, (0, .5, .8)))
    tibby.add("torso", THREAD, front.stitches(closed(A([.092, -.005]) + (full - A([.092, -.005])) * .86), .0019, .35, .013, .0190))
    belt()


def tools(front):
    p, n = front.at([.068] * 4, [.022, .03, .055, .066])
    tibby.add("torso", "#A9B0B4", sweep(p + n * .010, .0060, .0035, 6, n), "metal")
    a = np.linspace(-.9, pi + .9, 13)
    jaw = np.c_[.068 + .0105 * np.cos(a + pi), .079 + .0105 * np.sin(a + pi)]
    tibby.add("torso", "#A9B0B4", front.line(jaw, .0048, .010, 6, .0036), "metal")
    p, n = front.at([.096] * 5, [.030, .036, .045, .068, .073])
    tibby.add("torso", "#B23A22", sweep(p + n * .011, A([.008, .008, .0092, .0085, .005]), None, 8, n), "gloss")
    p, n = front.at([.116, .117, .119, .121], [.022, .03, .055, .070])
    tibby.add("torso", BRASS, sweep(p + n * .010, A([.0045, .0045, .0050, .0075]), None, 6, n), "metal")


def belt():
    solid = grow(BODY, .004)
    mid, out = ring_on(solid, (0, .425, 0))
    tibby.add("torso", LEATHER, loop(mid + out * .004, .027, .0085, 8, out), "satin")
    for v in (-.020, .020):
        tibby.add("torso", "#8A5636", loop(mid + out * .0125 + [0, v, 0], .0014, None, 4, out), "satin")
    face = Face.on(grow(solid, .010), (0, .425, 0))
    buckle(tibby, "torso", BRASS, face.frame(0, 0), .080, .070, .0078)
    for turn_by in (.72, -.72, 2.3, -2.3):
        side = Face.on(grow(solid, .012), (0, .425, 0), yaw(turn_by))
        p, n = side.at([0] * 6, [-.040, -.032, -.015, .015, .032, .040])
        tibby.add("torso", SUIT, sweep(p + n * A([-.010, .001, .004, .004, .001, -.010])[:, None], .0125, .0045, 8, n))


def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    half = keep(.05, PEAR, lambda p: p[:, 1] - .392 - .05 * (p[:, 2] / .19)**2)
    half = keep(.028, half, lambda p: .006 - s * p[:, 0])
    x = s * .115
    thigh = blend(.04, half, limb([(x, .20, 0), (x, .150, 0)], [.108, .094]))
    folds = [((x - .09, .175, -.07), (x + .05, .185, -.12), .012, .007), ((x + .09, .17, -.06), (x - .02, .163, -.11), .011, -.006),
             ((s * .02, .24, -.13), (s * .10, .20, -.17), .014, .007), ((s * .02, .31, -.15), (s * .07, .27, -.18), .013, -.006),
             ((x - .08, .19, .09), (x + .08, .18, .10), .014, -.007), ((s * .02, .27, .14), (s * .12, .22, .17), .016, .006)]
    thigh = creased(thigh, folds)
    lo, hi = A([-.03, .03, -.24]), A([.32, .48, .24])
    if s < 0:
        lo[0], hi[0] = -.32, .03
    tibby.add(part, SUIT, skin(keep(.012, thigh, lambda p: .134 - p[:, 1]), lo, hi, .0105, 470))
    n = 36
    rib = np.where(np.arange(n) % 2 == 0, 1.02, .965)
    a = np.arange(n) * 2 * pi / n
    rows = [np.c_[x + r * rib * np.cos(a), np.full(n, y), r * rib * np.sin(a)] for r, y in ((.078, .104), (.098, .104), (.107, .118), (.107, .136), (.092, .150))]
    tibby.add(part, "#2F7018", sheet(rows, True, None, None, (x, .13, 0)))
    side = Face.on(thigh, (s * .10, .275, 0), yaw(-s * .52))
    pocket = poly([(-.058, -.070), (.058, -.070), (.063, .050), (-.063, .050)], .016, 3)
    tibby.add(part, SUIT, side.inlay(pocket, .014, .09, (0, .4, .75), bulge=.004))
    tibby.add(part, THREAD, side.stitches(closed(pocket * .86), .0022, .35, .0155, .0150))
    tibby.add(part, SUIT_DARK, side.line([(0, -.058), (0, -.02), (0, .0)], .0016, .017, 4))
    flap = poly([(-.069, .022), (0, -.002), (.069, .022), (.067, .064), (-.067, .064)], .010, 3)
    tibby.add(part, SUIT, side.inlay(flap, .026, .09, (0, .4, .75), sink=0))
    c = A([0, .038])
    tibby.add(part, THREAD, side.stitches(closed(c + (flap - c) * .84), .0022, .35, .0155, .0268))
    tibby.add(part, BRASS, side.dot(0, .018, .0125, .034, sides=12, base=.024), "metal")
    outer = Face.on(thigh, (s * .06, .27, 0), yaw(-s * pi / 2))
    tibby.add(part, THREAD, outer.stitches([(s * -.03, .10), (s * -.03, .0), (s * -.02, -.09)], .0021, .35, .0155, .0008))
    upper = boot(tibby, part, x, s, .92, 1.0, .125, BOOT, "#40251B", "#8A4F31", toe_out=.14, shaft=.082, laced=False, tris=350)
    toe = Face.on(upper, (x, .07, -.03), yaw(-s * .14) @ pitch(.72))
    u = np.linspace(-.062, .062, 12)
    tibby.add(part, "#C08A4C", toe.stitches(np.c_[u, .010 + .030 * (1 - (u / .062)**2)], .0020, .35, .013, .0008))
    tibby.add(part, "#4A271A", toe.line(np.c_[u, .003 + .030 * (1 - (u / .062)**2)], .0022, .0, 4), "satin")
    seam = Face.on(upper, (x, .08, .02), yaw(-s * 1.2))
    tibby.add(part, "#C08A4C", seam.stitches([(.0, .04), (.004, .0), (-.012, -.035)], .0020, .35, .012, .0008))


def glove(part, at, rot, size, curl, thumb, spread, s, cuff_way, box=.14):
    shape = moved(hand(size, curl, thumb, spread, s, 1.24), at, rot)
    tibby.add(part, GLOVE, skin(shape, at - box, at + box, .0068, 480), "satin")
    back = Face.on(shape, A(at) + rot @ A([0, -.050 * size, 0]), rot @ yaw(-s * pi / 2))
    for i in (-1, 0, 1):
        tibby.add(part, "#432317", back.line([(i * .022, -.016), (i * .019, .010), (i * .016, .030)], A([.001, .0026, .001]), .0002, 4), "satin")
    n = unit(cuff_way)
    base = A(at) + n * .012
    x = unit(np.cross(n, Z if abs(n[2]) < .8 else X))
    turned = np.column_stack([x, n, np.cross(x, n)])
    tibby.add(part, GLOVE, turn([(.034, -.022), (.045, -.020), (.050, .0), (.058, .024), (.065, .038), (.060, .044), (.048, .036)], 18, turned, base), "satin")
    a = np.linspace(0, 2 * pi, 19)
    for r, y in ((.0655, .034), (.0475, -.012)):
        tibby.add(part, "#C08A4C", loop(np.c_[r * np.cos(a), np.full(19, y), r * np.sin(a)] @ turned.T + base, .0022, sides=4, normal=n))


def arm_cup():
    part = "arm_l"
    a, b, c = A([-.180, .572, .008]), A([-.312, .462, -.030]), A([-.418, .525, -.130])
    sleeve = creased(limb([a, a + (b - a) * .55, b, b + (c - b) * .72], [.082, .080, .074, .062]),
                     [((-.27, .54, -.07), (-.31, .44, -.10), .014, .009), ((-.34, .52, -.06), (-.36, .43, -.08), .012, .008), ((-.22, .58, -.07), (-.24, .47, -.08), .015, -.006),
                      ((-.33, .53, .03), (-.38, .44, .0), .014, .008)])
    tibby.add(part, SUIT, skin(sleeve, (-.47, .35, -.21), (-.06, .69, .12), .0100, 520))
    way = b - c
    at = A([-.428, .534, -.150])
    glove(part, at, spin(-.05) @ pitch(1.75) @ yaw(.1), 1.16, (1.22, 1.26, 1.3, 1.3), .75, .02, -1, way, .17)
    teacup()


def teacup():
    part, mid, low = "arm_l__Teacup", A([-.302, 0, -.232]), .512
    prof = [(0, .004), (.026, .003), (.030, .0), (.031, .008), (.034, .013), (.050, .025), (.0615, .046), (.0665, .070), (.069, .086)]
    inner = [(.069, .086), (.065, .085), (.0615, .064), (.055, .058)]
    k = 1.06
    tibby.add(part, "#EFE0BF", turn(A(prof) * k, 20, at=mid + [0, low, 0]), "gloss")
    pos, nor, idx = turn(A(inner) * k, 20, at=mid + [0, low, 0])
    tibby.add(part, "#F2E6CB", (pos, nor, idx), "gloss")
    tibby.add(part, "#8A4317", turn(A([(.0, .0585), (.030, .0585), (.0585, .0585)]) * k, 20, at=mid + [0, low, 0]), "gloss")
    a = np.linspace(0, 2 * pi, 25)
    for r, y, w in ((.0675, .087, .0034), (.0305, .003, .0028)):
        tibby.add(part, "#C9973B", loop(np.c_[r * k * np.cos(a), np.full(25, y * k), r * k * np.sin(a)] + mid + [0, low, 0], w, sides=5), "metal")
    ear = smooth_path(mid + A([(-.066, low + .076, 0), (-.088, low + .084, 0), (-.108, low + .070, 0), (-.108, low + .044, 0), (-.088, low + .026, 0), (-.056, low + .030, 0)]), 3)
    tibby.add(part, "#C9973B", sweep(ear, .0058, .0046, 7, Z), "metal")
    outer = A(prof)

    def wall(u, v):
        r = np.interp(v, outer[3:, 1], outer[3:, 0])
        return mid + k * np.c_[r * np.cos(u), v, r * np.sin(u)] + [0, low, 0]
    for turned in (-pi / 2 - .1, pi / 2):
        face = outward(Face.over(lambda u, v, t=turned: wall(u / .062 + t, v)), .0, .05, mid + [0, low + .05, 0])
        for i in range(5):
            b = i * 2 * pi / 5 + pi / 2
            tibby.add(part, "#C2402A", face.inlay(oval((.0095 * cos(b), .053 + .0095 * sin(b)), .0072, .0056, 7, b), .0016, .3, (0,)))
        tibby.add(part, "#E0A63C", face.dot(0, .053, .0045, .0032, sides=7))
        for s in (-1, 1):
            tibby.add(part, "#5F7F2C", face.line([(s * .015, .050), (s * .027, .055), (s * .041, .049)], .0013, .0008, 4))
            for x, y, t in ((.024, .061, .8), (.031, .047, -.7), (.041, .055, .6)):
                tibby.add(part, "#6B8E33", face.inlay(oval((s * x, y), .0062, .0032, 6, s * t), .0012, .3, (0,)))


def arm_burnt():
    part = "arm_r"
    a, b, c = A([.180, .572, .008]), A([.268, .500, -.004]), A([.318, .418, -.020])
    sleeve = creased(limb([a, b, b + (c - b) * .80], [.082, .080, .069]),
                     [((.20, .60, -.07), (.30, .52, -.08), .014, .008), ((.21, .50, -.08), (.32, .47, -.07), .013, .008), ((.20, .56, .09), (.32, .48, .07), .015, .007)])
    burnt, glow_ = A(hex_rgb("#1C1613")) / 255, A(hex_rgb(SUIT)) / 255
    way = unit(c - a)

    def char(p, n):
        far = (p - a) @ way + .009 * np.sin(p[:, 2] * 95 + p[:, 0] * 40) + .006 * np.sin(p[:, 2] * 190 + 1)
        k = ((far - .112) / .020).clip(0, 1)
        return glow_ + (burnt - glow_) * k[:, None]
    tibby.add(part, SUIT, skin(sleeve, (.07, .32, -.12), (.44, .69, .12), .0100, 540), "cloth", char)
    # The ragged end: charred flakes round the wrist.
    x = unit(np.cross(way, Z))
    z = np.cross(x, way)
    end = a + way * ((c - a) @ way) * .86
    rng = np.random.default_rng(3)
    for i in range(15):
        t = i * 2 * pi / 15
        d = cos(t) * x + sin(t) * z
        p = end + d * .064
        tip = p + way * (.026 + .018 * rng.random()) + d * (.010 + .012 * rng.random())
        tibby.add(part, "#1C1613" if i % 3 else "#3A2A20", sweep(A([p - way * .02, p + d * .012, tip]), A([.017, .016, .004]), A([.008, .007, .002]), 5, d))
    glove(part, A([.352, .368, -.028]), spin(.22) @ pitch(-.06) @ yaw(.5), 1.14, (.22, .30, .38, .48), .3, .10, 1, unit(b - c))
    smoke = smooth_path([(.335, .455, -.050), (.352, .490, -.062), (.338, .525, -.066), (.352, .560, -.066), (.378, .590, -.064), (.362, .625, -.062)], 4)
    t = np.linspace(0, 1, len(smoke))
    tibby.add(part, "#9A8D86", sweep(smoke, .0085 * np.sin(pi * (t * .9 + .08))**.8, .0035, 5, Z))


head()
hair()
torso()
arm_cup()
arm_burnt()
for one in (-1, 1):
    leg(one)
tibby.write()
