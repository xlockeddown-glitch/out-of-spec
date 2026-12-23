"""The mural painter: a paint tin on two lids, under a drop-cloth beret. The gear in its long elbow is
loose, so every line it paints comes out twice, and so did its nose.
It rides a plank trolley along its wall, on a bit of track nobody has wiped.
Placed by the Maybe room in voxel units, so it is saved twenty times its size."""
from robot494_kit import *

TIN, TIN_LOW, LABEL = "#C9D3D6", "#8C999F", "#F6E7C4"
CORAL, SUN, SEA, LEAF, PLUM, CREAM = "#EC6A4C", "#F4BE45", "#3FA7B5", "#7DB35A", "#8C6BB1", "#FFF3D9"
EYE, CORE, LOW = "#FFC15A", "#FFF4C8", "#4B3214"
CLOTH = "#EADBBB"

w = Robot("maybe_robot")
R = .262
CAN = drum((0, .485, 0), R, .260, .030)
HEAD = blend(.03, egg((0, .985, 0), (.232, .168, .205)), block((0, .950, 0), (.190, .110, .165), .09))
FACE_AT, FW, FH = (0, .985, 0), .150, .084


def run(y, r, long, seed, a0=0.0, a1=2 * pi, n=48, thick=.013):
    """Paint that has run down over an edge: (surface), its foot wavy with drips."""
    rng = np.random.default_rng(seed)
    a = np.linspace(a0, a1, n, endpoint=a1 - a0 < 6.2)
    drop = np.full(n, long * .28) + .010 * np.sin(a * 5 + seed)
    for _ in range(int((a1 - a0) * 2.0)):
        at, wide, deep = rng.uniform(a0, a1), rng.uniform(.075, .125), rng.uniform(.45, 1) * long
        gap = np.abs((a - at + pi) % (2 * pi) - pi)
        drop = np.maximum(drop, deep * np.exp(-(gap / wide)**4))
    rows = []
    for k, t in ((0, .0), (.02, .9), (.3, 1), (.7, 1.05), (.92, 1.1), (1, .5), (1.01, -.4)):
        rows.append(np.c_[(r + thick * t) * np.cos(a), y - drop * k, (r + thick * t) * np.sin(a)])
    return sheet(A(rows), a1 - a0 > 6.2, None, None, A([0, y, 0]))


def body():
    w.frame(TIN, skin(CAN, (-.28, .21, -.28), (.28, .76, .28), .0165, 900), "metal", lambda p, n: .90 + .10 * np.sin(p[:, 1] * 60)**2)
    for y, r, c in ((.238, .016, TIN_LOW), (.728, .020, TIN_LOW), (.300, .007, TIN), (.668, .007, TIN)):
        a = np.linspace(0, 2 * pi, 37)
        ring = np.c_[(R + .004) * np.cos(a), y + 0 * a, (R + .004) * np.sin(a)]
        w.frame(c, sweep(ring, r, r * .9, 6, np.c_[np.cos(a), 0 * a, np.sin(a)]), "metal")
    # The label wraps the front; on it, a sun, painted twice.
    front = Face.on(CAN, (0, .485, 0), start=.6)
    label = even(poly([(-.200, -.150), (.200, -.150), (.200, .140), (-.200, .140)], .02, 3), 48)
    w.paint(front.inlay(label, .0070, .05, (0, .4, .8), base=.002), 0)
    a = np.linspace(0, 2 * pi, 25)
    for (x, y), c, lift in (((.012, -.010), SUN, .0085), ((-.012, .004), CORAL, .0105)):
        w.frame(c, front.inlay(oval((x, y), .050, .050, 24), lift, .1, (0, .6), base=.006), "satin")
        for i in range(9):
            t = i * 2 * pi / 9
            d = A([cos(t), sin(t)])
            q = A([x, y]) + d * A([[.064], [.080], [.096]])
            w.frame(c, front.line(q, A([.0055, .0075, .0050]), lift - .001, 6, .003), "satin")
    w.frame(SEA, run(.735, R + .010, .200, 5))
    w.frame(SEA, skin(egg((0, .735, 0), (R + .004, .030, R + .004)), (-.28, .70, -.28), (.28, .78, .28), .018, 330), "gloss")
    # Old jobs, in fingerprints and dabs.
    for u, v, r, c in ((.17, -.20, .014, CORAL), (-.215, -.185, .018, SUN), (.235, -.08, .013, LEAF), (-.06, -.205, .010, PLUM), (.05, -.19, .012, LEAF)):
        w.frame(c, front.inlay(oval((u, v), r, r * .8, 14, .4), .009, .3, (0, .5), base=.002), "gloss")
    back = Face.on(CAN, (0, .485, 0), yaw(pi), start=.6)
    w.hatch(back, (0, -.045), .115, .085, TIN)
    for u, v, r, c in ((.19, .02, .016, CORAL), (-.18, -.13, .013, SUN), (-.19, .03, .010, LEAF)):
        w.frame(c, back.inlay(oval((u, v), r, r * .8, 14, .4), .009, .3, (0, .5), base=.002), "gloss")
    # The tin's own wire handle stands up behind its head.
    t = np.linspace(0, pi, 17)
    bail = np.c_[(R + .055) * np.cos(t), .640 + .800 * np.sin(t)**.80, .045 + .150 * np.sin(t)]
    w.frame(STEEL, sweep(bail, .0105, sides=8, normal=Z), "metal")
    w.frame(WOOD, sweep(A([(-.075, 1.440, .195), (-.04, 1.443, .195), (.04, 1.443, .195), (.075, 1.440, .195)]), A([.017, .024, .024, .017]), sides=12, normal=Z), "cloth")
    for s in (-1, 1):
        w.collar((s * (R + .030), .640, .045), X, .038, .032, TIN_LOW, "metal", 16)


def feet():
    for s, c, turn_by in ((-1, CORAL, .25), (1, SUN, -.18)):
        x = s * .135
        w.pipe([(x * .8, .24, 0), (x, .150, 0), (x * 1.15, .050, -.01)], .034, STEEL_DARK, 9, 5, "satin", 5)
        at = (x * 1.22, 0, -.030)
        lid = [(0, 0), (.150, 0), (.160, .008), (.160, .034), (.153, .042), (.143, .042), (.138, .032), (.112, .030), (.106, .037), (0, .037)]
        w.frame(TIN, turn(lid, 28, np.eye(3), at), "metal")
        # Paint on the lids: it has walked through its own work.
        w.frame(c, put(skin(blend(.02, egg((0, .036, 0), (.098, .012, .092)), egg((s * .05, .037, -.075), (.040, .010, .050))), (-.13, .02, -.15), (.13, .055, .12), .0115, 180), at, yaw(turn_by)), "gloss")
        w.collar((x * 1.17, .058, -.012), Y, .052, .018, BRASS)


def head():
    w.pipe([(0, .74, 0), (0, .80, 0), (0, .86, 0)], .062, STEEL_DARK, 10, 4, "satin", 4)
    solid = cut(.009, HEAD, w.well(HEAD, FACE_AT, np.eye(3), FW, FH, .74))
    w.paint(skin(solid, (-.26, .79, -.24), (.26, 1.18, .24), .012, 1500), .12)
    glass, lit = w.screen(HEAD, FACE_AT, np.eye(3), FW, FH, .74, rim=.020)
    for s, h in ((-1, .036), (1, .031)):
        c = (s * .064, .012)
        w.lit_eye(glass, lit, c, .0270, h, EYE, CORE, LOW)
        w.shut_eye(glass, lit, c, .0270, EYE, 1)
    w.stroke(glass, .0100, [(-.100, .062), (-.070, .070), (-.038, .064)], .0052, EYE)
    w.stroke(glass, .0100, [(.040, .056), (.070, .060), (.098, .048)], .0052, EYE)
    w.stroke(glass, .0125, [(-.040, -.046), (-.012, -.056), (.022, -.052), (.046, -.036)], .0052, EYE)
    w.glint(glass, [(-.118, .046), (-.130, .026), (-.134, .004)])
    # One nose, and then the same nose again.
    for x, y, r, c in ((.012, -.016, .027, CORAL), (-.026, -.006, .025, "#F58F74")):
        p, n = glass.at([x], [y])
        w.frame(c, skin(ball(p[0] + n[0] * .022, r), p[0] + n[0] * .022 - .035, p[0] + n[0] * .022 + .035, .0075, 220), "gloss")
    for s in (-1, 1):
        w.collar((s * .226, .985, .01), X, .052, .018, STEEL_DARK, "satin", 20)
        w.stud((s * .243, .985, .01), s * X, .030, BRASS, 14)
    # The beret: a square of drop cloth, slouched to one side, spotted with every job so far.
    lean = spin(.16)
    c = A([-.030, 1.150, .012])
    beret = blend(.045, egg(c + A([-.030, .030, .0]), (.232, .062, .212), lean), egg(c + A([-.140, .012, .015]), (.110, .060, .120), lean), egg(c + A([.02, -.012, 0]), (.190, .040, .175), lean))
    w.frame(CLOTH, skin(beret, (-.34, 1.03, -.26), (.26, 1.29, .28), .0155, 800), "cloth", lambda p, n: 1 - .10 * (np.sin(np.arctan2(p[:, 2], p[:, 0] + .03) * 9 + p[:, 1] * 30) > .6))
    top = Face.on(beret, tuple(c + A([-.03, .03, 0])), np.column_stack([X, -Z, Y]), start=.4)
    for u, v, r, k in ((.07, .10, .030, CORAL), (-.09, .07, .024, SEA), (.12, -.02, .020, SUN), (-.02, -.08, .026, LEAF), (-.15, -.03, .018, PLUM), (.01, .145, .014, SUN), (.045, .02, .013, SEA)):
        w.frame(k, top.inlay(oval((u, v), r, r * .86, 16, u * 5), .0030, .3, (0, .5), base=.0006), "satin")
    w.frame(SEA, sweep(smooth_path(A([c + A([-.045, .085, 0]), c + A([-.050, .112, .0]), c + A([-.066, .130, .004])]), 4), A(np.linspace(.013, .009, 9)), sides=8, normal=Z), "cloth")
    p, _ = ring_on(HEAD, (0, 1.098, 0), n=33)
    w.frame(PLUM, loop(p, .017, .009, 7, slope(HEAD, p, 3e-3)), "cloth")


def mitt(at, rot, tris=560):
    grip = blend(.012, egg((0, 0, .010), (.044, .046, .034)), *[limb([(-.030, y, -.004), (-.006, y * 1.05, -.036), (.022, y, -.034)], .0165) for y in (-.030, 0, .030)], limb([(.030, .014, .004), (.034, .044, -.018)], .0165))
    w.frame(CREAM, put(skin(grip, (-.07, -.07, -.07), (.07, .085, .07), .0095, tris * 3 // 4), at, rot), "cloth")


def arms():
    # The painting arm (its right): one long bone, a big loose elbow gear, another long bone.
    for s in (-1, 1):
        w.collar((s * .262, .625, -.040), X, .056, .036, STEEL_DARK, "satin", 20)
    sh, el, hand_at = A([.315, .625, -.050]), A([.455, .770, -.095]), A([.385, 1.075, -.255])
    for a, b, r in ((sh, el, .024), (el, hand_at, .020)):
        w.frame(TIN, sweep(A([a, a * .7 + b * .3, a * .3 + b * .7, b]), r, sides=12, normal=Z), "metal")
        d = unit(b - a)
        for k in (.34, .72):
            w.collar(a * (1 - k) + b * k, d, r * 1.35, .010, BRASS, "metal", 14)
    away = unit(A([.30, .05, -.95]))
    x = unit(np.cross(Y, away))
    rot = np.column_stack([x, np.cross(away, x), away])
    w.frame(BRASS, put(plate(cog(.082, 10, .20), .013, .003), el + away * .032, rot), "metal")
    w.frame(STEEL_DARK, put(plate(cog(.046, 9, .24), .011, .003), el + away * .034 + rot @ A([.090, .062, 0]), rot), "metal")
    w.frame(COPPER, turn([(0, -.02), (.030, -.02), (.034, .0), (.030, .020), (.018, .028), (0, .030)], 16, np.column_stack([x, away, np.cross(x, away)]), el + away * .034), "metal")
    # A spring that has given up holding the gear still.
    t = np.linspace(0, 1, 37)
    line = (sh * .55 + el * .45)[None] * (1 - t)[:, None] + (el * .55 + hand_at * .45)[None] * t[:, None]
    coil = line + A([.055, -.030, .015]) * np.sin(pi * t)[:, None] + .017 * (np.cos(t * 14 * pi)[:, None] * Z + np.sin(t * 14 * pi)[:, None] * unit(A([1, -.5, 0])))
    w.frame(STEEL, sweep(coil, .0046, sides=5, normal=Y), "metal")
    # The brush, loaded, held up beside the wall it is about to improve.
    d = unit(A([-.18, .90, -.38]))
    tail, tip = hand_at - d * .125, hand_at + d * .215
    t = np.linspace(0, 1, 9)
    w.frame(CORAL, sweep(tail + (tip - tail) * t[:, None], .012 + .010 * np.sin(pi * t**1.4), sides=10, normal=X), "gloss")
    w.frame(BRASS, sweep(A([tip - d * .012, tip, tip + d * .034, tip + d * .042]), A([.017, .024, .030, .028]), .018, 14, X), "metal")
    q = tip + d * .040
    bristle = limb([q, q + d * .045, q + d * .085, q + d * .112 + A([-.012, 0, -.006])], [.026, .033, .027, .010])
    w.frame(SEA, skin(bristle, q - .07, q + d * .12 + .06, .0095, 300), "gloss", lambda p, n: np.where(((p - q) @ d)[:, None] < .030, A(hex_rgb("#8A5E38")) / 255, A(hex_rgb(SEA)) / 255))
    mitt(hand_at, np.column_stack([X, d, np.cross(X, d)]) @ yaw(.3))
    # Its left arm is a hose; it carries the palette, thumb through the hole.
    at, tilt = A([-.395, .560, -.285]), pitch(.62) @ spin(.12)
    w.pipe([(-.290, .625, -.045), (-.385, .600, -.030), (-.440, .500, -.075), (-.420, .470, -.180), at + A([-.0, -.050, .040])], .027, STEEL_DARK, 8, 5, "satin", 10)
    a = np.linspace(0, 2 * pi, 32, endpoint=False)
    rr = 1 - .30 * np.exp(-((a - 5.45) / .34)**2)
    shape = np.c_[.185 * rr * np.cos(a), .135 * rr * np.sin(a)]
    flat = np.column_stack([X, -Z, Y])  # the palette's face looks up
    w.frame(WOOD, put(plate(shape, .0085, .004, (0, 0)), at, tilt @ flat), "satin")
    for i, (c, r) in enumerate(((CORAL, .034), (SUN, .030), (LEAF, .028), (PLUM, .031), (SEA, .030), (CREAM, .026))):
        t = .25 + i * .72
        g = A([.120 * cos(t), .008, -.082 * sin(t)])
        blob = blend(.012, egg((0, 0, 0), (r, .013, r * .85)), ball((r * .15, .009, 0), .012))
        w.frame(c, put(skin(blob, (-.05, -.02, -.05), (.05, .035, .05), .0085, 100), at + tilt @ g, tilt @ yaw(i)), "gloss")
    mitt(at + tilt @ A([.045, .002, .055]), tilt @ pitch(-1.2), 480)


def ride():
    """The trolley and its track, as long as the wall it is working on."""
    for i, x in enumerate((-.56, -.28, 0, .28, .56)):
        wide = .125 + .012 * (i % 2)
        w.frame(WOOD_DARK if i % 2 else WOOD, skin(block((x, .028, .0), (wide / 2, .028, .575 - .02 * (i % 2)), .014), (x - .08, -.01, -.60), (x + .08, .07, .60), .016, 130), "cloth",
                lambda p, n: 1 - .10 * (np.sin(p[:, 0] * 90 + 2 * np.sin(p[:, 2] * 9)) > .55))
        for z in (-RAIL_Z, RAIL_Z):
            for q in (-.052,):
                w.stud((x, .056, z + q), Y, .011, STEEL_DARK, 6)
    for z in (-RAIL_Z, RAIL_Z):
        w.frame(STEEL_DARK, sweep(A([(-.70, .066, z), (-.69, .066, z), (.69, .066, z), (.70, .066, z)]), .030, .012, 10, Y))
        w.frame(STEEL, sweep(A([(-.70, .096, z), (-.69, .096, z), (.69, .096, z), (.70, .096, z)]), .017, .022, 12, Y), "metal")
    for x in (-.25, .25):
        w.frame(STEEL_DARK, sweep(A([(x, .172, -RAIL_Z), (x, .172, RAIL_Z)]), .014, sides=8, normal=Y), "metal")
        for s in (-1, 1):
            w.wheel((x, .172, s * (RAIL_Z + .004)), .058, .022, s, yaw(-pi / 2), True, 13)
    # The deck: three planks, with a coral bumper at each end.
    for k, z in enumerate((-.150, 0, .150)):
        w.frame((WOOD, "#C99762", WOOD)[k], skin(block((0, DECK - .020, z), (.355 - .012 * (k == 1), .020, .071), .013), (-.38, DECK - .06, z - .09), (.38, DECK + .02, z + .09), .017, 170), "cloth",
                lambda p, n: 1 - .08 * (np.sin(p[:, 2] * 130 + 2 * np.sin(p[:, 0] * 8)) > .5))
    for s in (-1, 1):
        w.frame(CORAL, skin(block((s * .372, DECK - .020, 0), (.022, .032, .238), .020), (s * .372 - .04, DECK - .07, -.27), (s * .372 + .04, DECK + .03, .27), .013, 170))
        for z in (-.150, 0, .150):
            w.stud((s * .325, DECK, z), Y, .011, BRASS)
    # Spills: over the deck's front edge, on the rail and the sleepers.
    for c, at, r in ((SEA, (-.245, DECK + .001, -.190), .062), (SUN, (.262, DECK + .001, -.165), .046)):
        w.frame(c, skin(blend(.02, egg(at, (r, .009, r * .8)), egg(A(at) + A([0, -.030, -.030]), (r * .42, .046, .011)), egg(A(at) + A([r * .55, -.018, -.029]), (r * .24, .030, .010))),
                        A(at) - .11, A(at) + .10, .0095, 260), "gloss")
    for c, at, r in ((CORAL, (.560, .110, -RAIL_Z), .040), (LEAF, (-.550, .110, -RAIL_Z), .034), (PLUM, (-.44, .110, RAIL_Z), .030)):
        w.frame(c, skin(blend(.02, egg(at, (r, .012, .030)), egg(A(at) + A([.004, -.040, -.026]), (r * .40, .050, .013))), A(at) - .11, A(at) + .08, .0085, 190), "gloss")
    for c, at, r in ((SUN, (.285, .056, -.500), .052), (SEA, (-.280, .056, -.460), .045), (CORAL, (0, .056, .480), .040)):
        w.frame(c, skin(blend(.02, egg(at, (r * .95, .008, r)), egg(A(at) + A([.020, 0, .046]), (r * .4, .007, r * .4))), A(at) - .10, A(at) + .10, .0085, 130), "gloss")


RAIL_Z, DECK = .235, .252
SIZE = (1.60 - DECK) / 1.500


body(); feet(); head(); arms()
w.lamp((.115, 1.186, .06), .024, .056)
for b in w.bits:
    b[2] = b[2] * SIZE + A([0, DECK, .02])
ride()
w.save("maybe_robot", scale=20)
