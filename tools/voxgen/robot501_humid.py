"""The dome's humidity generator, a cousin of the farm's robots: a cabinet on casters that keeps a little
weather behind its round window, with its water bottle at its side. It wears a rain hat for the job.
0.7 m wide, 1.2 m tall and 0.6 m deep, like the machine it replaces; it faces -Z."""
from robot494_kit import *

TEAL, TEAL_LOW, SUN, SUN_LOW, CORAL, CREAM = "#4BE6CF", "#123A3A", "#F2BE3E", "#D79A26", "#E8705A", "#FFF3D9"
FOG, FOG_LIT, WATER, WATER_LIT, DROP = "#A9D2D2", "#E4F4F0", "#4AA5C4", "#9ADBE6", "#6FC3DA"

w = Robot("robot_humid")
MID = (.0, .420, .010)
CAB = blend(.03, block(MID, (.225, .265, .205), .085), block((0, .190, .010), (.235, .030, .215), .028))
FACE_AT, FW, FH = (0, .877, 0), .158, .083
HEAD = blend(.03, block((0, .872, .010), (.212, .124, .172), .086), egg((0, .890, .014), (.212, .140, .168)))
WINDOW = (0, .440)


def cabinet():
    for x in (-1, 1):
        for z in (-1, 1):
            at = (x * .185, .056, z * .150 + .010)
            w.frame(STEEL_DARK, sweep(A([(x * .185, .100, at[2]), (x * .185, .165, at[2])]), .030, sides=12, normal=Z), "metal")
            w.wheel(at, .056, .030, x, np.eye(3), True, 14)
    w.paint(skin(CAB, (-.28, .13, -.26), (.28, .72, .27), .0135, 2300), .25)
    w.hoop(CAB, .232, .010, .007, BRASS, n=41)
    w.seam(CAB, .640, 41)
    w.studs_round(CAB, .662, 12, .0085, BRASS, turned=.26)
    front = Face.on(CAB, MID, start=.6)
    # The chamber: a brass-ringed window with weather in it, and the dial being checked.
    u, v = WINDOW[0], WINDOW[1] - MID[1]
    c = (u, v)
    w.frame(GASKET, front.inlay(oval(c, .150, .150, 36), .008, .08, (0, .5)))
    w.frame(FOG, front.inlay(oval(c, .126, .126, 36), .011, .05, (0, .35, .7), bulge=.010), "gloss",
            lambda p, n: 1 - .42 * np.clip((p[:, 1] - (WINDOW[1] - .06)) / .19, 0, 1)[:, None] * A([[1, .62, .50]]))
    w.frame(FOG_LIT, front.inlay(A([(-.108, -.062), (-.090, -.028), (-.060, -.036), (-.034, -.010), (.004, -.034), (.040, -.020), (.066, -.044), (.102, -.034), (.108, -.062), (.070, -.102), (0, -.122), (-.070, -.102)])[::-1] + c, .018, .15, (0, .5), bulge=.004), "satin")
    p, n = front.at([u], [v])
    ring = closed(oval(c, .138, .138, 40))
    q, m = front.at(ring[:, 0], ring[:, 1])
    w.frame(BRASS, loop(q + m * .012, .0165, .0165, 8, m), "metal")
    for i in range(6):
        t = i * pi / 3 + .52
        q, m = front.at([u + .138 * cos(t)], [v + .138 * sin(t)])
        w.stud(q[0] + m[0] * .027, m[0], .0075, STEEL, 6)
    # The small dial floats in the fog: cream face, coral needle.
    d = (u + .004, v + .030)
    w.frame(BRASS_DARK, front.inlay(oval(d, .056, .056, 24), .024, .1, (0, .6)), "metal")
    w.frame(CREAM, front.inlay(oval(d, .046, .046, 24), .027, .1, (0, .6)))
    for i in range(5):
        t = pi * (1.15 - .325 * i)
        w.frame(GASKET, front.line(d + A([cos(t), sin(t)]) * A([[.030], [.040]]), .0026, .0285, 5, .0012))
    w.frame(CORAL, front.line(d + A([[-.004, -.010], [.012, .012], [.022, .028]]), A([.0060, .0045, .0020]), .0300, 5, .0020))
    q, m = front.at([d[0]], [d[1] - .004])
    w.stud(q[0] + m[0] * .030, m[0], .0080, BRASS)
    # Drops running down the glass, and a glint.
    for x, y, r in ((-.076, .050, .0105), (.082, .018, .009), (-.092, .006, .007), (.066, .078, .007)):
        o = A([(0, r * 1.7), (r * .55, r * .7), (r * .92, -r * .1), (r * .7, -r * .8), (0, -r * 1.05), (-r * .7, -r * .8), (-r * .92, -r * .1), (-r * .55, r * .7)])[::-1]
        w.frame(DROP, front.inlay(o + A(c) + (x, y), .024, .25, (0, .5), bulge=.003), "gloss")
    # A drip tray under the window, with what it has caught.
    q, m = front.at([0], [v - .185])
    tray = q[0] + A([0, 0, -.022])
    w.frame(STEEL, skin(cut(.004, block(tray, (.098, .018, .036), .014), block(tray + A([0, .016, 0]), (.084, .018, .024), .010)), tray - .12, tray + .12, .0085, 620), "metal")
    w.frame(WATER, skin(block(tray + A([0, .000, 0]), (.086, .006, .026), .0045), tray - .11, tray + .11, .009, 120), "gloss")
    # Its back: the service door, and a vent.
    back = Face.on(CAB, MID, yaw(pi), start=.6)
    w.hatch(back, (0, -.010), .120, .115)
    for k in range(4):
        w.frame(GASKET, back.inlay(oval((0, -.060 + k * .024), .066, .0065, 18, 0, .7), .0115, .2, (0,)))


def head():
    w.pipe([(0, .665, .010), (0, .715, .010), (0, .765, .010)], .072, STEEL_DARK, 16, 4, "satin", 3)
    solid = cut(.009, HEAD, w.well(HEAD, FACE_AT, np.eye(3), FW, FH, .74))
    w.paint(skin(solid, (-.25, .72, -.22), (.25, 1.10, .23), .0125, 2200), .0)
    glass, lit = w.screen(HEAD, FACE_AT, np.eye(3), FW, FH, .74, rim=.021)
    for s in (-1, 1):
        c = (s * .064, .012)
        w.lit_eye(glass, lit, c, .0260, .0350, TEAL, "#E6FFF8", TEAL_LOW)
        w.shut_eye(glass, lit, c, .0260, TEAL, 1)
    w.stroke(glass, .0125, [(-.034, -.036), (-.014, -.048), (.014, -.048), (.034, -.036)], .0056, TEAL)
    # A drop on its cheek.
    w.frame(DROP, glass.inlay(A([(.112, -.022), (.120, -.036), (.118, -.047), (.112, -.051), (.106, -.047), (.104, -.036)])[::-1], .010, .2, (0,)), "glow")
    w.glint(glass, [(-.122, .046), (-.135, .026), (-.139, .004)])


def hat():
    """An old yellow rain hat: a round crown in four sewn pieces, its brim longest at the back."""
    n = 60
    a = np.arange(n) * 2 * pi / n
    lean = pitch(-.07)
    mid = A([0, .996, .015])
    rx, rz = .226, .192
    back = (1 + np.sin(a)) / 2  # 1 at the back
    seam = 1 - .018 * np.exp(-((np.abs((a + pi / 4) % (pi / 2) - pi / 4)) / .07)**2)

    def ring(k, y, brim=0.0, flop=0.0):
        out = A([rx, rz])[None] * np.c_[k * seam, k * seam] + brim * np.c_[.62 + .10 * back, .55 + .32 * back]
        return np.c_[out[:, 0] * np.cos(a), y - flop * (.10 + 1.15 * back) + .006 * np.sin(a * 3 + .8) * (brim > .04), out[:, 1] * np.sin(a)] @ lean.T + mid
    rows = [ring(.02, .1395), ring(.25, .137), ring(.50, .126), ring(.72, .106), ring(.90, .072), ring(.99, .034), ring(1.02, .004),
            ring(1.03, -.004, .030, .010), ring(1.03, -.008, .075, .040), ring(1.03, -.010, .110, .068),
            ring(1.03, -.018, .114, .074), ring(1.03, -.022, .106, .074),
            ring(1.02, -.022, .070, .044), ring(1.00, -.016, .020, .014), ring(.97, -.010), ring(.90, .010)]
    w.frame(SUN, sheet(A(rows), True, None, None, mid + A([0, -.03, 0])), "gloss",
            lambda p, m: 1 - .07 * (np.sin(np.arctan2(p[:, 2], p[:, 0]) * 11 + p[:, 1] * 60) > .75))
    band = ring(1.035, .012)
    w.frame(CORAL, loop(np.r_[band, band[:1]], .0115, .0055, 7, lean @ Y), "cloth")
    edge = ring(1.03, -.014, .110, .071)
    w.frame(SUN_LOW, loop(np.r_[edge, edge[:1]], .0070, .0070, 6, lean @ Y), "satin")
    w.lamp(mid + lean @ A([0, .136, 0]), .022, .046)


def sides():
    # The bottle, at the side the room sees: water, air, and a cork that has seen better days.
    x, z = .288, .000
    for y in (.330, .520):
        w.frame(BRASS, sweep(np.c_[x + .060 * np.cos(np.linspace(0, 2 * pi, 25)), np.full(25, y), z + .060 * np.sin(np.linspace(0, 2 * pi, 25))], .0065, .010, 6, Y), "metal")
        w.frame(STEEL_DARK, sweep(A([(.205, y, z), (.240, y, z)]), .012, sides=8, normal=Y), "metal")
    glass = [(0, .285), (.040, .285), (.054, .292), (.057, .306), (.057, .470)]
    w.frame(WATER, turn(glass, 22, at=(x, 0, z)), "gloss")
    w.frame(WATER_LIT, turn([(.057, .470), (.057, .545), (.052, .572), (.034, .594), (.024, .604), (.024, .626)], 22, at=(x, 0, z)), "gloss")
    w.frame(WATER_LIT, turn([(.0575, .464), (.0590, .470), (.0575, .476)], 22, at=(x, 0, z)), "gloss")
    w.collar((x, .628, z), Y, .029, .012, BRASS, "metal", 14)
    for i, (h, t, r) in enumerate(((.345, 2.2, .0075), (.392, 1.5, .0095), (.432, 2.4, .0065), (.375, 0.3, .008), (.440, .8, .0075), (.410, -1.4, .0085))):
        d = A([cos(t), 0, -sin(t)])
        w.stud(A([x, h, z]) + d * .057, d, r, FOG_LIT)
    # Its hose climbs from the cork to the neck.
    w.pipe([(x, .632, z), (x, .690, z + .004), (.235, .735, .030), (.130, .738, .040), (.060, .720, .020)], .0165, STEEL_DARK, 8, 5, "satin", 10)
    # One arm, resting its mitt on the window's latch like a proud baker.
    sh = A([-.236, .590, .000])
    w.collar(sh, X, .046, .026, STEEL_DARK, "satin", 18)
    hand = A([-.176, .378, -.250])
    w.pipe([sh + A([-.02, 0, 0]), (-.302, .565, -.020), (-.318, .470, -.095), (-.290, .385, -.190), hand + A([-.034, .004, .020])], .024, STEEL_DARK, 9, 6, "satin", 12)
    grip = blend(.012, egg((0, 0, 0), (.044, .040, .032)), limb([(.024, .018, -.004), (.056, .026, .004)], .0155), limb([(.026, -.006, -.006), (.060, -.004, .004)], .0160), limb([(-.004, .026, -.006), (.012, .054, -.004)], .0150))
    w.frame(CREAM, put(skin(grip, (-.07, -.07, -.06), (.09, .09, .06), .0095, 420), hand, spin(.20)), "cloth")
    w.collar(hand + A([-.040, .002, .012]), unit(A([1, -.1, -.5])), .030, .011, CORAL, "cloth", 14)


cabinet(); head(); hat(); sides()
w.save("robot_humid")
