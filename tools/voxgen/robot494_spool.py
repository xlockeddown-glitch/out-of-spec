"""The second Trellis fetches silk, and is shaped like what it fetches: a bobbin on casters. The loose end
of the thread has gone round its neck. It says nothing about it, and it does look warm."""
from robot494_kit import *

SILK, SILK_LOW, SILK_LIT = "#E58A86", "#B75A62", "#F6B5A6"
EYE, CORE, LOW = "#CC7A16", "#FFCB62", "#4A2C10"
OTHER = (("#7FB9A6", "#4C8273"), ("#E9C766", "#AF8A35"), ("#A78BC4", "#6F5790"))

w = Robot("robot_spool")
BASE = drum((0, .165, 0), .300, .050, .040)
TOP = drum((0, .610, 0), .262, .040, .034)
HEAD = blend(.05, egg((0, .815, 0), (.225, .150, .205)), drum((0, .770, 0), .200, .060, .05))
FACE_AT, FW, FH = (0, .815, 0), .142, .062


def wound(part_at, r, half, n, belly, colors, rot=np.eye(3), sides=40, seed=0):
    """Thread wound on a core: a ridge a turn, a few of them a shade off."""
    y = np.linspace(-half, half, n * 3 + 1)
    swell = r + belly * (1 - (y / half)**2)
    ridge = np.tile([-.0042, .0020, .0020], n + 1)[:len(y)]
    rng = np.random.default_rng(seed)
    a = np.arange(sides) * 2 * pi / sides
    rows = [np.c_[(k + d) * np.cos(a), h + .004 * np.sin(a * 2 + i * .2), (k + d) * np.sin(a)] for i, (k, d, h) in enumerate(zip(swell, ridge, y))]
    shade = np.repeat(np.repeat(1 + rng.uniform(-.09, .07, n + 1), 3)[:len(y)] * np.where(np.arange(len(y)) % 3 == 0, .68, 1.0), sides)
    w.frame(colors[0], put(sheet(rows, True, None, None, (0, 0, 0)), part_at, rot), "satin", lambda p, m: shade)


def small_spool(at, rot, size, colors, sides=24):
    s = size
    for k in (-1, 1):
        w.frame(WOOD, put(turn([(0, k * .100 * s - .012 * s), (.082 * s, k * .100 * s - .012 * s), (.090 * s, k * .100 * s), (.082 * s, k * .100 * s + .012 * s), (0, k * .100 * s + .012 * s)], sides), at, rot), "cloth")
        w.frame(WOOD_DARK, put(turn([(.026 * s, 0), (.026 * s, .0165 * s), (.018 * s, .017 * s), (.016 * s, .010 * s), (0, .010 * s)][::1], 14, np.diag([1., k, 1.]), (0, k * .100 * s, 0)), at, rot), "cloth")
    wound(at, .058 * s, .088 * s, 6, .012 * s, colors, rot, sides, 3)


def bobbin():
    w.paint(skin(BASE, (-.33, .09, -.33), (.33, .24, .33), .0125, 900))
    w.paint(skin(TOP, (-.30, .55, -.30), (.30, .67, .30), .0125, 800))
    w.hoop(BASE, .165, .012, .006, BRASS)
    w.hoop(TOP, .610, .010, .006, BRASS)
    w.studs_round(BASE, .165, 12, .0085, STEEL, .008)
    w.studs_round(TOP, .610, 10, .0075, STEEL, .007)
    wound((0, .392, 0), 0.190, .182, 15, .030, (SILK, SILK_LOW), sides=34)
    for y, k in ((.219, 1), (.566, -1)):
        w.frame(BRASS, turn([(.20, 0), (.215, .002 * k), (.215, .010 * k), (.19, .012 * k)][::k], 36, at=(0, y, 0)), "metal")
    face = Face.on(BASE, (0, .165, 0), start=.7)
    w.chips(face, [(.13, .022, .008), (.145, -.020, .006), (-.16, -.024, .009)], 4)


def casters():
    """Four fat casters, each trailing its own way, as casters do."""
    for a, way in ((.78, .3), (2.36, -.5), (3.93, .9), (5.50, .15)):
        at = A([cos(a) * .215, 0, sin(a) * .215])
        rot = yaw(way)
        w.frame(STEEL, turn([(0, .095), (.040, .095), (.044, .108), (.040, .122), (0, .122)], 16, at=at), "metal")
        w.wheel(at + A([0, .056, 0]) + rot @ A([0, 0, .018]), .056, .024, 1, rot, False, 24)
        hub = at + A([0, .056, 0]) + rot @ A([0, 0, .018])
        for s in (-1, 1):
            fork = [hub + rot @ A([s * .033, 0, 0]), hub + rot @ A([s * .034, .034, -.006]), hub + rot @ A([s * .020, .056, -.018])]
            w.frame(STEEL, sweep(smooth_path(A(fork), 3), A(.012), .006, 7, rot @ X), "metal")
            w.stud(hub + rot @ A([s * .038, 0, 0]), rot @ A([s, 0, 0]), .012, BRASS, 6)


def head():
    w.frame(STEEL_DARK, turn([(.10, .63), (.105, .66), (.098, .69), (.11, .72)], 24))
    body = cut(.008, HEAD, w.well(HEAD, FACE_AT, np.eye(3), FW, FH, .62))
    w.paint(skin(body, (-.26, .68, -.25), (.26, 1.0, .25), .0105, 1700), 0)
    w.seam(HEAD, .905)
    glass, lit = w.screen(HEAD, FACE_AT, np.eye(3), FW, FH, .62, rim=.019)
    for s in (-1, 1):
        c = (s * .062, .006)
        w.lit_eye(glass, lit, c, .026, .026, EYE, CORE, LOW, lid=.62)  # half shut: it is comfortable
        w.shut_eye(glass, lit, c, .026, EYE, -1)
    w.stroke(glass, .0118, [(-.020, -.034), (-.004, -.040), (.012, -.036), (.024, -.028)], .0050, EYE)
    w.glint(glass, [(.100, .038), (.118, .026), (.126, .006)], .0038)
    # Ear cups that are thread guides: brass eyelets.
    for s in (-1, 1):
        w.collar((s * .222, .815, 0), X, .058, .018, STEEL_DARK, "satin", 20)
        w.collar((s * .240, .815, 0), X, .044, .010, BRASS, "metal", 20)
        w.stud((s * .250, .815, 0), (s, 0, 0), .020, STEEL, 10)
    # The guide arm on top: the thread runs up through its eye.
    p = w.pipe([(.125, .930, .05), (.140, 1.000, .05), (.100, 1.070, .03), (.020, 1.085, -.01)], .0125, STEEL, 9, 5, "metal")
    a = np.linspace(0, 2 * pi, 19)
    w.frame(BRASS, loop(A([(-.010, 1.085, -.022)]) + np.c_[.030 * np.cos(a), .030 * np.sin(a), 0 * a], .0085, sides=7, normal=Z), "metal")
    w.chips(Face.on(HEAD, FACE_AT, yaw(-.9), start=.7), [(.04, .075, .010), (.02, .088, .005)], 6)


def scarf():
    """Three turns of silk, a knot, and a tail."""
    a = np.linspace(0, 2 * pi, 29)
    for y, r, t, c in ((.668, .150, .030, SILK), (.700, .158, .027, SILK_LIT), (.684, .170, .024, SILK)):
        ring = np.c_[np.cos(a) * r, y + .012 * np.sin(a * 2 + y * 90), np.sin(a) * r]
        w.frame(c, loop(ring, t * (1 + .06 * np.sin(a * 9)), t * .85, 7, np.c_[np.cos(a), 0 * a, np.sin(a)]), "cloth",
                lambda p, n: .93 + .09 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 40 + p[:, 1] * 160))
    w.frame(SILK, skin(egg((.085, .672, -.168), (.040, .034, .030)), (.03, .62, -.21), (.14, .72, -.12), .010, 160), "cloth")
    for q, wide in (([(.090, .665, -.185), (.125, .615, -.270), (.140, .535, -.295), (.128, .455, -.282)], .034), ([(.075, .660, -.185), (.070, .610, -.275), (.066, .560, -.290)], .028)):
        p = smooth_path(A(q), 5)
        w.frame(SILK_LIT if wide < .03 else SILK, sweep(p, np.linspace(wide * .5, wide, len(p)), .011, 9, Z), "cloth")
        for i in range(5):
            x = p[-1] + A([(i - 2) * wide * .40, .002, 0])
            w.frame(SILK_LOW, sweep(A([x, x + A([.002 * (i - 2), -.016, -.002]), x + A([.004 * (i - 2), -.034, .002])]), A([.0046, .0042, .001]), sides=5, normal=Z), "cloth")
    # The culprit: one thread, from the neck up through the eye and back down.
    up = smooth_path(A([(-.165, .705, .0), (-.262, .80, .035), (-.235, .93, .03), (-.10, 1.055, .0), (-.010, 1.080, -.022), (.05, 1.02, -.13), (.115, .90, -.228), (.262, .76, -.10), (.300, .66, .03), (.255, .53, .08), (.20, .47, .08)]), 6)
    w.frame(SILK_LIT, sweep(up, .0052, sides=6, normal=Z), "cloth")


def mitt(at, rot, side):
    """A soft three-finger mitt, made for not snagging silk."""
    palm = blend(.018, egg((0, 0, 0), (.040, .046, .026)), limb([(side * .026, .008, -.010), (side * .050, .036, -.026)], [.018, .015]))
    fingers = [limb([(x, .028, -.002), (x * 1.15, .064, -.020), (x * 1.1, .074, -.050)], [.018, .017, .015]) for x in (-.022, .012)]
    w.frame("#EBDDC0", put(skin(blend(.010, palm, *fingers), (-.09, -.07, -.09), (.09, .11, .05), .0092, 360), at, rot), "cloth")
    w.frame(SILK_LOW, put(turn([(.030, -.052), (.036, -.048), (.036, -.036), (.030, -.032)], 14), at, rot), "cloth")


def arms():
    """Hoses from the upper flange, down round today's spool."""
    for s in (-1, 1):
        w.collar((s * .262, .610, -.045), (s, 0, -.2), .046, .030, STEEL_DARK, "satin", 18)
        w.pipe([(s * .275, .610, -.050), (s * .350, .585, -.085), (s * .372, .470, -.150), (s * .290, .360, -.250), (s * .188, .318, -.312)], .027, STEEL_DARK, 8, 6, "satin", 11)
        z, y = A([s * 1., 0, 0]), unit(A([0, .62, -.78]))
        mitt((s * .180, .352, -.362), np.column_stack([np.cross(y, z), y, z]), -s)
    small_spool((0, .385, -.395), spin(pi / 2), 1.35, OTHER[0], 22)


def pack():
    """The family trellis as a back rack, with the morning's spools on pegs."""
    at = A([0, .500, .330])
    w.trellis(at, np.eye(3), .40, .40, (3, 3), .0085)
    for x in (-.15, .15):
        w.pipe([(x, .605, .20), (x, .62, .28), (x, .60, .322)], .013, STEEL_DARK, 8, 3)
        w.pipe([(x, .175, .24), (x, .22, .32), (x, .32, .330)], .013, STEEL_DARK, 8, 3)
    for (x, y), c, t in (((-.095, .590), OTHER[1], .2), ((.095, .570), OTHER[2], -.1), ((.0, .395), (SILK, SILK_LOW), .05)):
        small_spool((x, y, .400), spin(pi / 2 + t), .80, c, 14)


bobbin(); casters(); head(); scarf(); arms(); pack()
w.lamp((-.055, .958, .045), .026, .062)
w.save("robot_spool")
