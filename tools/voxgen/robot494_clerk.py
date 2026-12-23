"""The fourth Trellis, which will one day be Sora-7. Upright, exact, both feet on the same line. It
wears a clerk's eyeshade, and holds its clipboard out so that you may read along without having to ask.
Its name badge is the game's to pin on, so the badge is a part of its own (robot__Badge)."""
from robot494_kit import *

SHADE, SHADE_DARK, PAPER, PAPER_LOW, INK, PENCIL = "#3E9C86", "#256B5C", "#FBF3DF", "#DCCFB0", "#4A4754", "#E8B33C"
EYE, CORE, LOW = "#4FC3A8", "#D4FFEE", "#12413A"
SHOE, SHOE_LIT, TIE = "#5B3A2C", "#7A5140", "#C8553D"

w = Robot("robot_clerk")
CHEST = blend(.05, block((0, .435, 0), (.172, .160, .138), .075), block((0, .515, 0), (.192, .085, .146), .075))
HEAD = block((0, .800, 0), (.205, .132, .160), .098)
FACE_AT, FW, FH = (0, .790, 0), .142, .078
FRONT = Face.on(CHEST, (0, .45, 0), start=.6)
BACK = Face.on(CHEST, (0, .45, 0), yaw(pi), start=.6)


def body():
    w.paint(skin(CHEST, (-.22, .25, -.18), (.22, .63, .18), .0110, 2300))
    w.hoop(CHEST, .312, .0115, .0065, BRASS, n=57)
    # The front opens like a cabinet: a seam down the middle, two brass buttons, exactly level.
    w.frame(SEAM, FRONT.line([(0, v) for v in np.linspace(-.125, .118, 11)], .0036, .0006, 5, .0022))
    for v in (-.015, -.075):
        p, n = FRONT.at([0], [v])
        w.stud(p[0], n[0], .0135, BRASS, 12)
    # A collar and a short tie.
    a = np.linspace(-pi / 2 - .30, -pi / 2 - 2 * pi + .30, 37)
    ring = np.c_[.098 * np.cos(a), .606 + .010 * np.cos(a * 2 + pi) + 0 * a, .092 * np.sin(a)]
    w.frame(PAPER, sweep(ring, np.full(37, .021), .013, 8, np.c_[np.cos(a), .25 + 0 * a, np.sin(a)]), "cloth")
    for s in (-1, 1):
        o = tilted(poly([(-.026, -.030), (.022, -.018), (.026, .024), (-.020, .026)], .006, 2) * A([s, 1]), (s * .038, .134), 0)
        w.frame(PAPER, FRONT.inlay(o, .0145, .14, (0, .6), base=.004), "cloth")
    w.frame(TIE, FRONT.inlay(poly([(-.014, .112), (.014, .112), (.018, .138), (-.018, .138)], .006, 2), .020, .16, (0, .5), bulge=.004), "cloth")
    w.frame(TIE, FRONT.inlay(poly([(-.010, .112), (.010, .112), (.025, .036), (0, .014), (-.025, .036)], .005, 2), .0130, .12, (0, .5), bulge=.004), "cloth",
            lambda p, n: 1 - .22 * (np.sin((p[:, 1] + p[:, 0]) * 210) > .55))
    # The neck: two stacked rings.
    for y, r in ((.628, .070), (.652, .062), (.676, .070)):
        w.frame(STEEL_DARK, turn([(0, y - .014), (r * .93, y - .014), (r, y - .007), (r, y + .007), (r * .93, y + .014), (0, y + .014)], 22))
    # The family trellis folds flat on its back, ready, polished and never yet needed.
    p, n = BACK.at([0], [.0])
    w.trellis(p[0] + n[0] * .020, yaw(pi), .235, .200, (3, 3), .0075)
    for x in (-1, 1):
        for y in (-1, 1):
            w.collar(p[0] + A([x * .108, y * .088, .010]), Z, .0115, .014, BRASS, "metal", 10)
    w.chips(FRONT, [(.150, -.095, .006)], 2)
    side = Face.on(CHEST, (0, .45, 0), yaw(-pi / 2), start=.6)
    for v in (-.04, -.06, -.08):
        w.frame(GASKET, side.line([(-.045, v), (0, v), (.045, v)], .0052, .0004, 6, .0030))


def legs():
    w.frame(STEEL_DARK, skin(block((0, .285, 0), (.166, .052, .132), .045), (-.19, .21, -.16), (.19, .36, .16), .0135, 420))
    for s in (-1, 1):
        x = s * .068
        w.pipe([(x, .275, 0), (x, .175, 0), (x, .085, .004)], .031, STEEL, 12, 5, "metal")
        for y in (.205, .150):
            w.collar((x, y, .002), Y, .037, .008, STEEL_DARK, "satin", 16)
        w.collar((x, .100, .004), Y, .044, .018, BRASS)
        # Shoes, polished; toes on one line.
        shoe = blend(.030, block((x, .038, -.040), (.052, .040, .092), .036), egg((x, .062, .012), (.044, .045, .052)))
        shoe = keep(.004, shoe, lambda p: .012 - p[:, 1])
        w.frame(SHOE, skin(shoe, (x - .07, .0, -.15), (x + .07, .12, .08), .0080, 620), "gloss", lambda p, n: .92 + .25 * np.clip((-p[:, 2] - .07) / .06, 0, 1))
        sole = even(oval((0, 0), .056, .099, 28, 0, .72), 30)
        w.frame("#2F2220", put(plate(sole, .0085, .004), (x, .0105, -.036), np.column_stack([X, -Z, Y])), "cloth")
        for z in (-.052, -.036, -.020):
            y = .082 + (z + .052) * .55
            w.frame(PAPER, sweep(A([(x - .021, y - .004, z), (x, y + .003, z), (x + .021, y - .004, z)]), .0036, .0026, 5, Y), "cloth")


def head():
    solid = cut(.009, HEAD, w.well(HEAD, FACE_AT, np.eye(3), FW, FH, .70))
    w.paint(skin(solid, (-.23, .65, -.18), (.23, .95, .18), .0105, 2300), 0)
    glass, lit = w.screen(HEAD, FACE_AT, np.eye(3), FW, FH, .70, rim=.018)
    for s in (-1, 1):
        c = (s * .057, .010)
        w.lit_eye(glass, lit, c, .0240, .0290, EYE, CORE, LOW, lid=.86)
        w.shut_eye(glass, lit, c, .0240, EYE, -1)
        w.stroke(glass, .0095, [(s * .034, .057), (s * .057, .062), (s * .080, .056)], .0044, EYE)
    w.stroke(glass, .0120, [(-.017, -.036), (0, -.039), (.017, -.036)], .0046, EYE)
    w.glint(glass, [(-.112, .044), (-.122, .026), (-.126, .006)], .0038)
    for s in (-1, 1):  # ears: listening dishes, dead level
        w.collar((s * .204, .800, .01), X, .050, .016, STEEL_DARK, "satin", 20)
        w.frame(BRASS, turn([(0, .018), (.018, .018), (.040, .030), (.046, .036), (.042, .038), (.018, .026), (0, .025)], 20, spin(-s * pi / 2), (s * .204, .800, .01)), "metal")
    w.stud((-.236, .800, .01), -X, .013, TIE, 10)
    # The pencil behind its ear, as it has seen people do.
    a, b = A([-.232, .872, .085]), A([-.232, .846, -.130])
    d = unit(b - a)
    w.frame(PENCIL, sweep(A([a, (a + b) / 2, b]), .0110, sides=6, normal=X), "satin")
    w.frame("#EBCB9A", sweep(A([b, b + d * .018, b + d * .030]), A([.0108, .0052, .0026]), sides=8, normal=X), "cloth")
    w.frame(INK, sweep(A([b + d * .027, b + d * .032, b + d * .038]), A([.0034, .0024, .0008]), sides=6, normal=X), "cloth")
    w.frame(STEEL, sweep(A([a, a - d * .008, a - d * .014]), .0118, sides=10, normal=X), "metal")
    w.frame("#E58A86", sweep(A([a - d * .012, a - d * .022, a - d * .028]), A([.0106, .0106, .0070]), sides=10, normal=X), "cloth")


def eyeshade():
    """A band and a stiff green brim: it means to be exact by lamplight too."""
    p, _ = ring_on(HEAD, (0, .888, 0), n=57)
    up = slope(HEAD, p, 3e-3)
    w.frame(SHADE_DARK, loop(p + up * .004, .0185, .0065, 8, up), "cloth")
    n, a = 33, np.linspace(-pi + .30, -.30, 33)
    edge, _ = ring_on(HEAD, (0, .884, 0), n=n, start=-pi + .30, end=-.30)
    out = np.c_[np.cos(a) * .62, 0 * a, np.sin(a)]
    reach = .118 * np.sin(np.linspace(0, pi, n))**.55
    rows = []
    for k in np.linspace(0, 1, 7):
        q = edge + out * (reach * k)[:, None]
        q[:, 1] += -.034 * k**1.5 * np.sin(np.linspace(0, pi, n))**.5 + .012 * (np.abs(np.linspace(-1, 1, n))**2) * -k
        rows.append(q)
    g = A(rows)
    for lift, tone in ((.0035, 1.0), (-.0035, .80)):
        w.frame(SHADE, sheet(g + Y * lift, False, None, None, A([0, .884 - np.sign(lift) * .6, -.1])), "gloss", lambda p, m, t=tone: t * (1 + .10 * np.clip((-p[:, 2] - .15) / .12, 0, 1)))
    w.frame(SHADE_DARK, sweep(g[-1], .0062, sides=7, normal=Y), "cloth")
    for s in (0, -1):
        q = edge[s] + unit(A([edge[s][0], 0, edge[s][2]])) * .012
        w.stud(q, unit(A([edge[s][0], 0, edge[s][2]])), .011, BRASS, 9)


def glove(grip_, at, rot, tris=430):
    w.frame("#F3E9D2", put(skin(grip_, (-.09, -.07, -.12), (.09, .10, .07), .0085, tris), at, rot), "cloth")


def arms():
    # Its left hand (the reader's right) holds the clipboard, turned to be read.
    tilt = pitch(-.30) @ yaw(-.12)
    at = A([-.250, .455, -.250])

    def on(q):
        return A(q, float) @ tilt.T + at
    board = even(poly([(-.094, -.125), (.094, -.125), (.094, .125), (-.094, .125)], .014, 3), 44)
    w.frame(WOOD, put(plate(board, .0065, .003), at, tilt), "cloth")
    for k, x, by in ((0, .003, .014), (1, 0, -.004)):
        sheet_ = tilted(even(poly([(-.080, -.108), (.080, -.108), (.080, .098), (-.080, .098)], .004, 2), 36), (x, 0), by)
        w.frame((PAPER_LOW, PAPER)[k], put(plate(sheet_, .0012, .0006), on((0, 0, -.0085 - k * .003)), tilt), "cloth")
    z = -.0136
    face = Face(lambda u, v: (on(np.c_[-u, v, np.full(len(u), z)]), np.repeat((tilt @ -Z)[None], len(u), 0)))
    w.frame(SHADE_DARK, face.line([(-.062, .066), (0, .066), (.034, .066)], .0072, .0002, 4, .0010))
    for i, v in enumerate((.036, .010, -.016, -.042)):
        o = closed(poly([(-.066, v - .008), (-.050, v - .008), (-.050, v + .008), (-.066, v + .008)], .002, 1))
        w.frame(INK, face.line(o, .0016, .0004, 4, .0007))
        w.frame(INK, face.line([(-.036, v), (.01, v), ((.062, .046, .058, .036)[i], v)], .0028, .0003, 4, .0007))
        if i < 3:  # one box is still open; it did not wish to presume
            w.frame(TIE, face.line([(-.067, v + .001), (-.060, v - .006), (-.046, v + .013)], A([.0020, .0030, .0014]), .0010, 4, .0009))
    a = np.linspace(0, 2 * pi, 21)
    w.frame(SHADE, face.line(np.c_[.046 + .020 * np.cos(a), -.080 + .020 * np.sin(a)], .0024, .0004, 4, .0007))
    w.frame(SHADE, face.line([(.036, -.081), (.044, -.089), (.058, -.071)], A([.002, .0032, .0016]), .0005, 4, .0008))
    w.frame(INK, face.line(smooth_path(A([(-.064, -.082, 0), (-.052, -.072, 0), (-.046, -.090, 0), (-.034, -.074, 0), (-.026, -.088, 0), (-.004, -.082, 0)]), 3)[:, :2], .0017, .0004, 4, .0007))
    w.frame(BRASS, put(skin(blend(.006, block((0, .118, -.012), (.036, .013, .010), .006), block((0, .134, -.010), (.017, .013, .006), .005)), (-.05, .09, -.035), (.05, .16, .01), .006, 260), at, tilt), "metal")
    for s, hand_at in ((-1, on((.020, -.118, .004))), (1, A([.236, .330, -.105]))):
        shoulder = A([s * .185, .535, .0])
        w.collar(shoulder + A([s * .012, 0, 0]), X, .045, .026, STEEL_DARK, "satin", 18)
        if s < 0:
            w.pipe([shoulder + A([-.03, 0, 0]), shoulder + A([-.078, -.045, .010]), shoulder + A([-.085, -.150, -.010]), shoulder + A([-.070, -.225, -.085]), hand_at + A([.004, -.018, .050])], .024, STEEL_DARK, 10, 6, "satin", 13)
        else:
            w.pipe([shoulder + A([.03, 0, 0]), shoulder + A([.078, -.045, .010]), shoulder + A([.088, -.120, .0]), shoulder + A([.066, -.190, -.050]), hand_at + A([-.004, .0, .034])], .024, STEEL_DARK, 10, 6, "satin", 11)
    grip = blend(.012, egg((0, -.010, .024), (.036, .034, .026)), limb([(-.022, .0, .016), (-.024, .030, .016)], .0135), limb([(0, .002, .018), (0, .036, .018)], .0135), limb([(.022, .0, .016), (.024, .030, .016)], .0135),
                 limb([(.004, -.016, .0), (.006, -.004, -.024), (.006, .026, -.024)], .0135))
    glove(grip, on((.020, -.118, .004)), tilt)
    # The other is held just so, palm up: after you.
    palm = blend(.010, egg((0, 0, 0), (.042, .026, .044)), *[limb([(x, .002, -.030), (x * 1.2, .006, -.062), (x * 1.3, .016, -.084)], [.0175, .0170, .0155]) for x in (-.028, 0, .028)], limb([(-.030, .008, .006), (-.056, .026, -.010)], [.0175, .0150]))
    glove(palm, A([.236, .330, -.105]), pitch(.22) @ yaw(-.35), 760)


def badge():
    """Name badge: a card, a teal band, a brass pin, dead straight."""
    c = (.100, .052)  # its right breast, clear of the clipboard
    o = even(poly([(-.050, -.031), (.050, -.031), (.050, .031), (-.050, .031)], .007, 3) + A(c), 36)
    part = "robot__Badge"
    w.add(part, PAPER, FRONT.inlay(o, .0120, .06, (0, .6, .85), base=.002), "satin")
    w.add(part, "#2FB9A2", FRONT.inlay(even(poly([(-.046, .010), (.046, .010), (.046, .027), (-.046, .027)], .004, 2) + A(c), 28), .0135, .06, (0, .6), base=.002), "satin")
    for v, far in ((-.004, .034), (-.017, .020)):
        w.add(part, INK, FRONT.line([(c[0] + .034, c[1] + v), (c[0], c[1] + v), (c[0] - far, c[1] + v)], .0036, .0158, 4, .0014), "satin")


body(); legs(); head(); eyeshade(); arms(); badge()
w.frame(BRASS, turn([(.030, .928), (.026, .940), (.020, .946), (.018, .985), (0, .986)], 16), "metal")
w.lamp((0, .990, 0), .028, .068)
w.save("robot_clerk")
