"""The third Trellis calibrates things, and is mostly a dial. It stands on three legs like an instrument,
wears a plumb bob for a tie, and has clamped its calipers on its own lamp to be sure of it."""
from robot494_kit import *

DIAL, DIAL_LOW, INK, NEEDLE, GOOD, WARN = "#F6EBCF", "#D9C69C", "#2B2326", "#CF4A2E", "#6FA24A", "#E0A030"

w = Robot("robot_gauge")
AT = A([0, .775, 0])                       # the middle of the dial
R, FRONT = .262, -.108
HUB = drum((0, .425, 0), .118, .062, .030, .010)


def ring_of(r, z, n=57):
    a = np.linspace(0, 2 * pi, n)
    return A([AT[0], AT[1], z]) + np.c_[r * np.cos(a), r * np.sin(a), 0 * a]


def disc(profile, sides=48):
    """Turned about the dial's own axis: (radius, toward the front)."""
    return turn(profile, sides, np.column_stack([X, -Z, Y]), AT)


def housing():
    w.paint(disc([(0, -.125), (.09, -.124), (.165, -.110), (.225, -.070), (.252, -.020), (.262, .020), (.268, .055), (.276, .080), (.276, .100), (.262, .112), (.240, .110), (.232, .098), (.231, .070)]), .1)
    w.frame(BRASS, loop(ring_of(.2765, -.052, 49), .010, .007, 6, Z), "metal")
    w.frame(BRASS, loop(ring_of(.236, -.104, 49), .0075, .0075, 6, Z), "metal")
    for i in range(8):
        a = (i + .5) * pi / 4
        w.stud(AT + A([.257 * cos(a), .257 * sin(a), -.110]), -Z, .0095, STEEL)
    # The back: a round service door on a hinge, vents, and a winding key.
    w.frame(SEAM, loop(ring_of(.150, .1155, 41), .0040, .0025, 5, Z))
    for i in range(6):
        a = (i + .5) * pi / 3
        w.stud(AT + A([.130 * cos(a), .130 * sin(a), .121]), Z, .0085, STEEL)
    for y in (-.045, -.025, -.005):
        w.frame(GASKET, sweep(A([(-.05, y - .02, .125), (0, y - .02, .1262), (.05, y - .02, .125)]) + AT, .0052, .003, 6, Z))
    key = AT + A([0, .060, .125])
    w.frame(BRASS, turn([(.013, 0), (.013, .040), (0, .042)], 12, np.column_stack([X, Z, -Y]), key), "metal")
    for s in (-1, 1):
        a = np.linspace(0, 2 * pi, 17)
        w.frame(BRASS, loop(key + A([s * .030, 0, .050]) + np.c_[.026 * np.cos(a), .020 * np.sin(a), 0 * a], .0085, .006, 7, Z), "metal")


def dial():
    # u runs to the reader's right, so the scale climbs the way scales do.
    flat = Face(lambda u, v: (np.c_[-u, v, np.full(len(u), -.070)] + AT, np.repeat(-Z[None], len(u), 0)))
    w.frame(DIAL, disc([(.231, .069), (.215, .071), (.12, .076), (0, .078)][::1]), "satin",
            lambda p, n: 1 - .10 * np.clip(np.hypot(p[:, 0], p[:, 1] - AT[1]) / .23, 0, 1)**3)
    lift = lambda r: .0082 * (1 - (r / .235)**2)
    # The scale: a fine ring, ticks, and where the needle ought to be.
    span = np.linspace(pi * 1.22, -pi * .22, 41)
    for a in span:
        i = int(round((a - span[0]) / (span[1] - span[0])))
        big = i % 5 == 0
        q = [(r * cos(a), r * sin(a)) for r in ((.176 if big else .189), .209)]
        w.frame(INK, flat.line(q, .0042 if big else .0021, lift(.19) + .0010, 4, .0014))
    for a0, a1, col in ((pi * .50, pi * .22, GOOD), (pi * .22, -pi * .02, WARN), (-pi * .02, -pi * .22, NEEDLE)):
        q = [(.158 * cos(a), .158 * sin(a)) for a in np.linspace(a0 - .02, a1 + .02, 13)]
        w.frame(col, flat.line(q, .0068, lift(.158) + .0012, 6, .0016))
    # Its nose is the needle.
    a = .92
    tip = A([.150 * cos(a), .150 * sin(a)])
    tail = -A([.052 * cos(a), .052 * sin(a)])
    q = A([tail + (tip - tail) * t for t in np.linspace(0, 1, 9)])
    w.frame(NEEDLE, flat.line(q, np.interp(np.linspace(0, 1, 9), [0, .22, .30, 1], [.013, .010, .0075, .0022]), .019, 6, .0032), "satin")
    at = AT + A([0, 0, -.074])
    w.frame(BRASS, turn([(.028, 0), (.028, .012), (.023, .022), (.012, .028), (0, .029)], 20, np.column_stack([X, -Z, Y]), at), "metal")
    w.frame(BRASS_DARK, sweep(A([(-.013, -.004, -.029), (0, 0, -.0305), (.013, .004, -.029)]) + at, .0028, .0016, 5, Z))
    # Eyes: ink drops with a light in them, one brow up. It has found something out by a hair.
    for s in (-1, 1):
        c = (s * .082, .034)
        w.add("eyes", INK, flat.inlay(oval(c, .0255, .035, 24), .0150, .30, (0, .4, .7), bulge=.004), "gloss")
        w.add("eyes", "#6B4A3C", flat.inlay(oval((c[0], c[1] - .013), .0145, .012, 16), .0195, .3, (0,), bulge=.001), "satin")
        w.add("eyes", "#FFFFFF", flat.inlay(oval((c[0] + .008, c[1] + .013), .0085, .0105, 12), .0215, .3, (0,)), "glow")
        w.add("eyes", "#FFFFFF", flat.inlay(oval((c[0] - .010, c[1] - .012), .0040, .0048, 9), .0225, .3, (0,)), "glow")
        t = np.linspace(.15, pi - .15, 11)
        w.add("eyes_shut", INK, flat.line(np.c_[c[0] + .029 * np.cos(t), c[1] - .012 + .018 * np.sin(t)], .0072 * (.6 + .4 * np.sin(t)), .0100, 6, .0030), "satin")
        w.frame("#E9A184", flat.inlay(oval((s * .120, -.020), .021, .0125, 16), .0068, .4, (0, .5)), "satin")
    # A little counter window, for how many things it has put right.
    w.frame(BRASS, flat.inlay(poly([(-.050, -.150), (.050, -.150), (.050, -.112), (-.050, -.112)], .010, 3), .0100, .10, (0, .6)), "metal")
    for i in range(3):
        u = (i - 1) * .029
        w.frame(INK, flat.inlay(poly([(u - .012, -.144), (u + .012, -.144), (u + .012, -.118), (u - .012, -.118)], .003, 2), .0118, .12, (0,)))
        nine = [(u + .0045, -.126), (u, -.1225), (u - .0045, -.127), (u, -.1315), (u + .0045, -.127), (u + .0035, -.136), (u - .002, -.1405)]
        w.frame(DIAL, flat.line(nine, .0013, .0128, 4, .0008))
    for path in ([(-.108, .090), (-.084, .097), (-.056, .088)], [(.054, .098), (.080, .114), (.106, .106)]):
        w.stroke(flat, .0095, path, .0068, INK, "satin")
    w.stroke(flat, .0100, [(-.030, -.066), (-.010, -.076), (.014, -.074), (.034, -.060)], .0058, INK, "satin")
    # Glass: only its shine, as the rest of it is clean.
    for path, r in (([(-.196, .070), (-.170, .118), (-.128, .156)], .0072), ([(-.112, .168), (-.098, .175), (-.086, .180)], .0050)):
        w.frame("#FFFDF2", flat.line(smooth_path(np.c_[A(path), np.zeros(3)], 3)[:, :2], r, .0150, 6, .0012), "gloss")


def legs():
    w.paint(skin(HUB, (-.15, .34, -.15), (.15, .51, .15), .0105, 700))
    w.hoop(HUB, .425, .009, .006, BRASS, n=33)
    w.frame(STEEL_DARK, turn([(.085, .470), (.066, .490), (.060, .505), (.074, .530)], 24))
    w.frame(STEEL_DARK, turn([(0, .345), (.05, .347), (.078, .362), (.085, .380)], 20))
    for a in (-pi / 2 - .98, -pi / 2 + .98, pi / 2):
        out = A([cos(a), 0, sin(a)])
        hip, knee, foot = out * .105 + Y * .425, out * .245 + Y * .262, out * .322 + Y * .055
        side = np.cross(Y, out)
        w.collar(hip, side, .044, .034, BRASS)
        w.stud(hip + side * .034, side, .018, STEEL, 6)
        w.stud(hip - side * .034, -side, .018, STEEL, 6)
        w.frame(WOOD, sweep(A([hip + out * .012, (hip + knee) / 2, knee]), A([.030, .034, .028]), A([.024, .027, .023]), 10, side), "cloth",
                lambda p, n: 1 + .06 * np.sin((p @ side) * 260 + p[:, 1] * 12))
        d = unit(foot - knee)
        w.collar(knee, d, .041, .022, BRASS)
        w.stud(knee + side * .041, side, .020, STEEL_DARK, 6)
        w.frame(STEEL, sweep(A([knee, (knee + foot) / 2, foot]), .0165, sides=10, normal=side), "metal")
        for i in range(5):
            q = knee + (foot - knee) * (.30 + i * .11)
            w.collar(q, d, .0178, .0022, STEEL_DARK, "satin", 10)
        w.frame(BRASS, turn([(0, .050), (.022, .050), (.026, .060), (.018, .076), (0, .078)], 14, at=out * .322), "metal")
        w.frame(RUBBER_LIT, turn([(0, 0), (.058, 0), (.066, .008), (.064, .022), (.044, .040), (.026, .054), (0, .056)], 22, at=out * .322), "cloth")
    # Struts between the front legs, crossed: the family trellis, at its smallest.
    l, r = (A([sin(s * .98), 0, -cos(.98)]) for s in (-1, 1))
    for a0, b0, k in ((l * .150 + Y * .372, r * .262 + Y * .215, 0), (r * .150 + Y * .372, l * .262 + Y * .215, .010), (l * .262 + Y * .215, r * .262 + Y * .215, -.004)):
        w.frame(WOOD, sweep(A([a0, (a0 + b0) / 2, b0]) + Z * k, .0100, .0060, 6, Z), "cloth")
    for q in (l * .262 + Y * .215, r * .262 + Y * .215, (l + r) / 2 * .190 + Y * .316):
        w.stud(q - Z * .010, -Z, .0095, BRASS)


def tie():
    """A plumb bob. It has never once been crooked."""
    top = AT + A([0, -.272, -.112])
    w.stud(top + Z * .004, -Z, .013, BRASS)
    w.frame("#C8452F", sweep(A([top - Z * .008, top + A([0, -.06, -.030]), top + A([0, -.135, -.032])]), .0042, sides=6, normal=Z), "cloth")
    w.frame(BRASS, turn([(0, -.110), (.004, -.104), (.022, -.060), (.032, -.030), (.033, -.018), (.026, -.006), (.012, .000), (.011, .012), (0, .014)], 18, at=top + A([0, -.146, -.032])), "metal")
    w.frame(STEEL, turn([(0, -.124), (.0035, -.112), (.0055, -.100), (0, -.098)], 10, at=top + A([0, -.146, -.032])), "metal")


def arms():
    # Its right arm goes up and over with the calipers, to check the lamp once more.
    s = -1
    shoulder = AT + A([s * .268, -.075, .02])
    w.collar(shoulder, X, .042, .022, STEEL_DARK, "satin", 18)
    w.pipe([shoulder + A([s * .01, 0, 0]), shoulder + A([s * .085, -.015, -.01]), shoulder + A([s * .130, .07, -.02]), shoulder + A([s * .105, .20, -.03]), shoulder + A([s * .062, .325, -.03])], .024, STEEL_DARK, 10, 6, "satin", 12)
    hand_ = shoulder + A([s * .052, .350, -.03])
    grip = blend(.014, egg((0, 0, 0), (.036, .034, .032)), limb([(.020, .012, -.020), (.050, .012, -.030), (.062, -.008, -.018)], [.015, .014, .012]), limb([(.018, .020, .010), (.052, .022, .018), (.062, .002, .016)], [.015, .014, .012]))
    w.frame("#EBDDC0", put(skin(grip, (-.06, -.06, -.07), (.09, .06, .06), .0085, 420), hand_), "cloth")
    # The calipers: a rule and two jaws, closed on the lamp's cage.
    y = hand_[1] - .053
    rule = plate(poly([(-.030, -.013), (.300, -.013), (.300, .013), (-.030, .013)], .005, 2), .0045, .002)
    w.frame(STEEL, put(rule, (hand_[0], y + .062, -.03)), "metal")
    for i in range(17):
        x = hand_[0] + .02 + i * .016
        w.frame(INK, sweep(A([(x, y + .051, -.0352), (x, y + (.060 if i % 4 else .066), -.0352)]), .0011, .0006, 4, Z))
    for x, k in ((-.044, 1), (.044, -1)):
        jaw = plate(poly([(-k * .030, .036), (k * .004, .036), (k * .004, -.060), (-k * .006, -.074), (-k * .012, -.060), (-k * .020, -.010), (-k * .030, .0)], .006, 2), .0085, .003)
        w.frame(BRASS, put(jaw, (x, y + .055, -.03)), "metal")
    w.stud((.062, y + .092, -.03), Y, .012, STEEL, 8)
    # The left one rests on its hip, or where a tripod would keep one.
    s = 1
    shoulder = AT + A([s * .268, -.075, .02])
    w.collar(shoulder, X, .042, .022, STEEL_DARK, "satin", 18)
    w.pipe([shoulder + A([s * .01, 0, 0]), shoulder + A([s * .095, -.025, -.01]), shoulder + A([s * .105, -.130, -.03]), shoulder + A([s * .010, -.225, -.05]), shoulder + A([-s * .085, -.255, -.055])], .024, STEEL_DARK, 10, 6, "satin", 12)
    at = shoulder + A([-s * .115, -.262, -.058])
    fist = blend(.012, egg((0, 0, 0), (.040, .032, .032)), limb([(-.020, .012, -.016), (-.034, -.012, -.028), (-.020, -.026, -.024)], .014), limb([(-.002, .016, -.022), (-.006, -.010, -.036), (.0, -.026, -.026)], .014), limb([(.010, .026, .0), (-.006, .044, -.010)], .013))
    w.frame("#EBDDC0", put(skin(fist, (-.07, -.06, -.07), (.06, .08, .05), .0085, 420), at), "cloth")


housing(); dial(); legs(); tie(); arms()
w.frame(BRASS, turn([(.040, .255), (.036, .275), (.030, .282), (0, .283)], 18, at=AT), "metal")
w.lamp(AT + Y * .290, .028, .066, True)
w.save("robot_gauge")
