"""A find underground: some of a robot, on somebody's dust sheet. The arm still means well."""
from robot494_kit import *

EYE, LOW = "#3E8F86", "#12302D"
RUST, RUST_LOW, CANVAS = "#B4623C", "#7C3F28", "#A88E68"

w = Robot("robot_parts")
LEAN = spin(-.34) @ pitch(-.10) @ yaw(-.30)
AT = A([.085, .178, .015])
SHELL = moved(blend(.03, egg((0, 0, 0), (.225, .185, .195)), block((0, -.05, 0), (.185, .10, .155), .08)), AT, LEAN)


def rusty(p, n):
    k = np.clip(np.sin(p[:, 0] * 31 + 2) * np.sin(p[:, 1] * 27) * np.sin(p[:, 2] * 29 + 1) * 3.2 - .55, 0, 1)[:, None]
    low = np.clip((.10 - p[:, 1]) / .10, 0, 1)[:, None] * .75
    k = np.maximum(k * .8, low)
    return A(hex_rgb("#D3C7B2")) / 255 * (1 - k) + A(hex_rgb(RUST)) / 255 * k


def sheet_():
    n, a = 72, np.linspace(0, 2 * pi, 72, endpoint=False)
    edge = np.c_[(.455 + .030 * np.sin(a * 3 + 1)) * np.sign(np.cos(a)) * np.abs(np.cos(a))**.72, (.375 + .025 * np.sin(a * 4)) * np.sign(np.sin(a)) * np.abs(np.sin(a))**.72]
    rows = [np.c_[edge[:, 0] * k, h + .010 * k * np.sin(a * 7 + k * 5) + .006 * np.sin(a * 11 + k * 9) * k, edge[:, 1] * k] for k, h in ((0, .040), (.3, .038), (.55, .032), (.78, .024), (.93, .020), (1, .012), (.99, 0))]
    rows[-1][:, 1] = 0
    w.frame(CANVAS, sheet(A(rows), True, Y, None, A([0, -1, 0])), "cloth", lambda p, m: 1 - .16 * (np.sin(p[:, 0] * 60) > .93) - .10 * np.clip(.02 - p[:, 1], 0, .02) * 50)


def casing():
    solid = keep(.006, cut(.010, SHELL, w.well(SHELL, AT, LEAN, .135, .078, .78)), lambda p: .010 - p[:, 1])
    w.frame("#D3C7B2", skin(solid, (-.20, -.06, -.26), (.38, .42, .28), .0125, 3000), "satin", rusty)
    glass, lit = w.screen(SHELL, AT, LEAN, .135, .078, .78, rim=.020, rim_color="#D3C7B2")
    # One eye still has a little light in it. The other is resting.
    w.lit_eye(glass, lit, (-.054, .004), .0260, .0300, EYE, "#8FDCCB", LOW, lid=.72)
    w.shut_eye(glass, lit, (-.054, .004), .0260, EYE, -1)
    w.stroke(glass, .0100, [(.034, .002), (.056, -.008), (.080, .002)], .0060, "#2D5F5A")
    for path in ([(.10, .060), (.060, .030), (.072, .010), (.030, -.030)], [(.060, .030), (.018, .040)]):
        w.frame("#6E8790", glass.line(path, .0024, .0055, 4, .001), "gloss")
    side = LEAN @ X
    for s in (-1, 1):
        w.collar(AT + side * s * .218, side, .050, .018, STEEL_DARK, "satin", 18)
        w.stud(AT + side * s * .234, side * s, .026, BRASS_DARK, 12)
    up = Face.on(SHELL, tuple(AT), LEAN @ np.column_stack([X, -Z, Y]), start=.5)
    w.frame(SEAM, up.line(closed(oval((0, 0), .110, .095, 40)), .0055, .0006, 5, .0028))
    w.frame("#D9A441", up.inlay(tilted(even(poly([(-.032, -.020), (.032, -.020), (.032, .020), (-.032, .020)], .006, 3), 28), (-.045, .050), .5), .0050, .12, (0, .6), base=.001), "cloth")


def arm():
    foot = A([-.215, .030, .095])
    p = w.pipe([foot, foot + A([-.020, .12, .0]), foot + A([-.060, .23, -.015]), foot + A([-.030, .345, -.030]), foot + A([.010, .425, -.045])], .032, STEEL_DARK, 12, 8, "satin", 15)
    w.collar(foot + A([0, .012, 0]), Y, .062, .024, RUST, "satin", 20)
    at, up = p[-1], unit(p[-1] - p[-6])
    w.collar(at, up, .044, .016, BRASS_DARK)
    rot = np.column_stack([unit(np.cross(up, Z)), up, np.cross(unit(np.cross(up, Z)), up)]) @ spin(-.22)
    glove = blend(.012, egg((0, .048, 0), (.050, .048, .030)), *[limb([(x, .070, 0), (x * 1.55, .112, -.004), (x * 1.75, .145 - abs(x) * .3, -.012)], [.0195, .0190, .0170]) for x in (-.034, .0, .034)], limb([(.034, .036, 0), (.070, .058, -.008), (.084, .082, -.012)], [.019, .018, .016]))
    w.frame("#EFE3CB", put(skin(glove, (-.12, -.02, -.06), (.12, .18, .05), .0100, 900), at + up * .004, rot), "cloth", lambda q, n: 1 - .16 * np.clip(np.sin(q[:, 0] * 60) * np.sin(q[:, 1] * 50), 0, 1))


def bits():
    flat = np.column_stack([X, -Z, Y])
    w.frame(BRASS_DARK, put(plate(cog(.092, 13, .18), .014, .004), (-.240, .062, -.215), pitch(.20) @ flat), "metal")
    w.frame(STEEL_DARK, turn([(0, 0), (.034, 0), (.034, .022), (.026, .028), (0, .028)], 16, pitch(.20), (-.240, .066, -.215)), "metal")
    w.frame(COPPER, put(plate(cog(.054, 10, .22), .011, .003), (-.105, .056, -.262), spin(-.10) @ flat), "metal")
    t = np.linspace(0, 1, 97)
    a = t * 15 * pi
    c = A([.10, .058, -.285]) + np.c_[t * .200, .010 * np.sin(t * pi), .050 * t]
    w.frame(STEEL, sweep(c + .030 * (np.cos(a)[:, None] * Y + np.sin(a)[:, None] * Z), .0060, sides=6, normal=X), "metal")
    w.trellis((-.300, .200, .235), yaw(.22) @ pitch(.42) @ spin(.10), .250, .330, (3, 4), .0085)
    for at, r in (((.345, .040, -.130), .014), ((.310, .038, -.195), .011), ((-.02, .046, -.305), .012), ((-.375, .040, -.060), .013)):
        w.stud(at, unit(A([.2, 1, -.1])), r, BRASS, 8)
    w.pipe([(.260, .060, .150), (.345, .050, .190), (.385, .048, .100), (.350, .052, .020), (.395, .044, -.050)], .013, "#C8553D", 8, 6, "satin")
    w.pipe([(.250, .070, .180), (.320, .052, .245), (.405, .044, .190)], .011, "#3E9C86", 8, 6, "satin")


sheet_(); casing(); arm(); bits()
for bit in w.bits:  # nothing pokes through the floor
    bit[2][:, 1] = bit[2][:, 1].clip(0)
w.save("robot_parts")
