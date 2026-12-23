"""The first Trellis: a watering can on four wheels. Its spout bends back over its own head, because
the vine on its trellis was the nearest thing that needed a drink."""
from robot494_kit import *

LEAF, LEAF_DARK, LEAF_LIT, TOMATO, TOMATO_LIT, WATER, WATER_LIT = "#5F8F3E", "#3F6B2F", "#86B552", "#D8452F", "#F07A54", "#3A9FD0", "#A6E4F6"
EYE, CORE, LOW = "#35A9C9", "#A9ECF4", "#123F50"

w = Robot("robot_water")
CAN = drum((0, .425, .01), .300, .255, .085, .028, -.018)
FACE_AT, FW, FH = (0, .475, .01), .168, .108
LOOK = Face.on(CAN, (0, .425, .01), start=.7)


def can():
    body = cut(.010, CAN, w.well(CAN, FACE_AT, np.eye(3), FW, FH))
    w.paint(skin(body, (-.36, .14, -.36), (.36, .72, .38), .0135, 3400))
    w.seam(CAN, .630)
    w.seam(CAN, .300)
    for y in (.262, .612):
        w.hoop(CAN, y, .0135, .0075, COPPER)
        w.studs_round(CAN, y, 14, .0085, BRASS, .008, .22)
    # The lid, and the collar it sits in.
    w.frame(COPPER, turn([(.215, .672), (.232, .676), (.234, .694), (.214, .702), (.200, .698)], 36, at=(0, 0, .01)), "metal")
    w.paint(turn([(.206, .690), (.196, .716), (.155, .738), (.080, .750), (0, .753)], 36, at=(0, 0, .01)), 0)
    # A sight glass beside the face: the level it is always a little proud of.
    side = Face.on(CAN, (0, .425, .01), yaw(-.98), start=.7)
    path = [(0, v) for v in np.linspace(-.105, .125, 9)]
    w.frame(STEEL_DARK, side.line(path, .024, .004, 8, .010))
    w.frame("#DDEDEE", side.line(path, .0135, .012, 8, .0100), "gloss")
    w.frame(WATER, side.line([(0, v) for v in np.linspace(-.100, .045, 7)], .0140, .0135, 8, .0110), "gloss")
    for v in (-.120, .140):
        p, n = side.at([0], [v])
        w.collar(p[0] + n[0] * .010, Y, .022, .012)
    for v in (-.06, 0, .06, .10):
        w.frame(RUBBER, side.line([(.028, v), (.046, v)], .0028, .001, 4))
    w.hatch(Face.on(CAN, (0, .425, .01), yaw(pi), start=.7), (0, .015), .125, .095)
    w.chips(LOOK, [(.215, .175, .012), (.196, .160, .006), (-.225, .100, .010), (-.05, -.150, .009), (.12, -.155, .012), (.137, -.142, .006), (-.19, -.13, .008)])
    w.chips(Face.on(CAN, (0, .425, .01), yaw(pi), start=.7), [(-.19, .1, .014), (-.17, .085, .007), (.17, -.09, .011), (.02, -.135, .010)], 3)


def face():
    glass, lit = w.screen(CAN, FACE_AT, np.eye(3), FW, FH)
    for s in (-1, 1):
        c = (s * .068, .010)
        w.lit_eye(glass, lit, c, .031, .038, EYE, CORE, LOW)
        w.shut_eye(glass, lit, c, .031, EYE)
        w.stroke(glass, .0075, [(s * .116, -.030), (s * .126, -.032)], .0085, "#D77B6A", steps=2)
    w.stroke(glass, .0125, [(-.030, -.038), (-.012, -.053), (.012, -.053), (.030, -.038)], .0062, EYE)
    w.glint(glass, [(.108, .066), (.132, .046), (.146, .018)])


def spout():
    """Out of its side, up, and back over its own head."""
    p = w.pipe([(-.27, .30, 0), (-.375, .325, 0), (-.440, .44, 0), (-.465, .64, 0), (-.455, .84, 0), (-.385, .985, 0), (-.300, 1.000, 0)],
               [.058, .050, .042, .036, .032, .031, .032], COPPER, 14, 5, "metal")
    w.collar((-.300, .305, 0), (-1, .10, 0), .092, .016, COPPER)
    for i in range(6):
        a = i * pi / 3
        w.stud((-.317, .305 + .078 * sin(a), .078 * cos(a)), (-1, .1, 0), .0095)
    w.collar((-.345, .315, 0), (-1, .25, 0), .066, .014, BRASS)
    for i in (12, 21):
        w.collar(p[i], p[i + 1] - p[i - 1], (.052, .044)[i > 12], .013, BRASS)
    aim = unit(A([.62, -.78, 0]))
    x = unit(np.cross(aim, Z))
    rot = np.column_stack([x, aim, np.cross(x, aim)])
    at = p[-1] - aim * .012
    w.frame(COPPER, turn([(.024, -.02), (.034, .010), (.060, .048), (.076, .060), (.080, .070), (.074, .078)], 24, rot, at), "metal")
    w.frame(BRASS, turn([(.074, .076), (.060, .083), (.030, .088), (0, .089)], 24, rot, at), "metal")
    for r, n in ((.0, 1), (.024, 6), (.049, 11)):
        for i in range(n):
            a = i * 2 * pi / n
            w.frame(RUBBER, turn([(.0055, 0), (.004, .0022), (0, .0028)], 6, rot, at + rot @ A([r * cos(a), .0868 - r * r * 1.7, r * sin(a)])))
    for u, v, far, r in ((.030, .0, .101, .014), (-.034, -.03, .098, .010), (.050, -.036, .096, .009)):
        q = at + rot @ A([u, far, v])
        w.frame(WATER_LIT, turn([(0, -r), (r * .72, -r * .7), (r, 0), (r * .70, r * .75), (r * .24, r * 1.7), (0, r * 2.2)], 10, at=q), "gloss")


def handle():
    w.pipe([(.262, .585, .0), (.375, .640, .0), (.462, .580, .0), (.468, .450, .0), (.395, .345, .0), (.285, .300, .0)], .026, COPPER, 12, 5, "metal")
    p = smooth_path(A([(.440, .612, 0), (.474, .545, 0), (.474, .455, 0), (.435, .385, 0)]), 6)
    w.pipe(p, .036, RUBBER_LIT, 12, 1, "cloth", 7)
    for at, d in (((.285, .598, 0), (1, .5, 0)), ((.300, .305, 0), (1, .3, 0))):
        w.collar(at, d, .043, .014, BRASS)


def leaf(at, way, size, color, droop=.3):
    way = unit(A(way, float))
    side = unit(np.cross(way, Y))
    up = np.cross(side, way)
    t = np.linspace(0, 1, 6)
    rows = []
    for u in t:
        wide = size * .42 * sin(pi * min(1, u * .92 + .06))**.75 * (1 + .16 * cos(u * 22))
        mid = A(at) + way * size * u - Y * droop * size * u * u
        rows.append([mid + side * wide * s + up * wide * .30 * abs(s) for s in (-1, -.5, 0, .5, 1)])
    for lift, col in ((0, color), (-.003, LEAF_DARK)):
        w.frame(col, sheet(A(rows) + up * lift, False, None, None, A(at) - up * (1 if lift == 0 else -1)), "cloth",
                lambda p, n: np.tile([1, 1.06, .84, 1.06, 1], 6))


def garden():
    """The family trellis, standing on its back, and the vine that has moved in."""
    back = A([.035, .885, .135])
    w.trellis(back, np.eye(3), .36, .31, (4, 3), .0085)
    for x in (-.12, .19):
        w.pipe([(x, .60, .20), (x, .72, .165), (x, .80, .135)], .012, WOOD_DARK, 8, 4, "cloth")
    pot = (.035, .748, .05)
    w.frame("#B8613F", turn([(0, 0), (.070, 0), (.086, .055), (.096, .058), (.098, .078), (.086, .080), (.080, .066), (0, .064)], 24, at=pot), "cloth")
    w.frame("#4A3226", skin(egg((pot[0], pot[1] + .064, pot[2]), (.080, .014, .080)), (-.07, .78, -.05), (.14, .84, .15), .012, 120), "cloth")
    vine = smooth_path(A([(.035, .80, .05), (.02, .85, .085), (.095, .90, .110), (.10, .97, .112), (.01, 1.005, .112), (-.060, 1.035, .112), (-.045, 1.085, .11), (.03, 1.095, .105)]), 6)
    w.frame(LEAF_DARK, sweep(vine, np.linspace(.0095, .0045, len(vine)), sides=7, normal=X), "cloth")
    second = smooth_path(A([(.03, .81, .05), (-.05, .865, .09), (-.10, .92, .110), (-.075, .98, .112)]), 5)
    w.frame(LEAF_DARK, sweep(second, np.linspace(.008, .004, len(second)), sides=6, normal=X), "cloth")
    third = smooth_path(A([(.04, .81, .05), (.13, .84, .06), (.195, .90, .09), (.20, .98, .11), (.155, 1.05, .11)]), 5)
    w.frame(LEAF_DARK, sweep(third, np.linspace(.008, .004, len(third)), sides=6, normal=X), "cloth")
    rng = np.random.default_rng(12)
    for line, spots in ((vine, (6, 12, 17, 22, 27, 32, 36, 41)), (second, (4, 8, 12, 15)), (third, (4, 9, 13, 17, 20))):
        for j, i in enumerate(spots):
            a = (j % 2 * 2 - 1) * rng.uniform(.5, 1.0)
            leaf(line[min(i, len(line) - 1)], (sin(a) * 1.0, rng.uniform(.0, .5), -.75), rng.uniform(.070, .096), (LEAF, LEAF_LIT, LEAF)[(i + j) % 3], rng.uniform(.25, .5))
    for at, r, col in (((.105, .885, .040), .040, TOMATO), ((-.075, .905, .050), .034, TOMATO), ((.185, .955, .050), .031, "#E48A3A"), ((.012, .975, .070), .027, "#A8B84E")):
        at = A(at)
        w.frame(col, turn([(0, -r * .84), (r * .55, -r * .74), (r * .95, -r * .25), (r * .98, r * .20), (r * .66, r * .66), (r * .22, r * .74), (0, r * .64)], 16, at=at), "gloss")
        for i in range(5):
            a = i * 2 * pi / 5
            tip = at + A([cos(a) * r * .72, r * .62, sin(a) * r * .72])
            w.frame(LEAF_DARK, sweep(A([at + Y * r * .74, at + A([cos(a) * r * .4, r * .82, sin(a) * r * .4]), tip]), A([.006, .005, .001]), .002, 4, Y), "cloth")
        w.frame(LEAF_DARK, sweep(A([at + Y * r * .7, at + A([.004, r * 1.2, .012]), at + A([.0, r * 1.7, .045])]), .0032, sides=5, normal=X), "cloth")


def wheels():
    for s in (-1, 1):
        for z in (-.185, .215):
            w.wheel((s * .262, .128, z), .128, .052, s)
            w.frame(STEEL_DARK, sweep(A([(s * .22, .128, z), (s * .12, .150, z), (s * .05, .190, z * .7)]), .024, sides=10, normal=Y), "metal")
    w.frame(STEEL_DARK, turn([(.0, .150), (.16, .152), (.215, .168), (.24, .20)], 30, at=(0, 0, .01)))
    # A small bumper under the chin, for corners.
    w.frame(RUBBER_LIT, sweep(smooth_path(A([(-.165, .185, -.285), (-.09, .170, -.345), (.09, .170, -.345), (.165, .185, -.285)]), 5), .020, sides=8, normal=Y), "cloth")


can(); face(); spout(); handle(); garden(); wheels()
w.lamp((.236, .672, -.075), .028, .066)
w.save("robot_water")
