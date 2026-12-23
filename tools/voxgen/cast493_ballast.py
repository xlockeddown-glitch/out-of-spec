"""Ballast: an egg that balances cargo. Riveted shell, a worried face behind real glass, two brass weights,
a spirit level that disagrees with it, and a folded bit of map under one boot."""
from cast_sculpt import *

CREAM, CREAM_LOW, SEAM, CHIP = "#DCCCA8", "#CDB88F", "#7A6248", "#A58963"
SAGE, SAGE_DARK, STUD, PIPE, PIPE_DARK = "#75925F", "#4E6840", "#BC8B36", "#6E5140", "#463226"
GLASS, SKY, SKY_LIT, SKY_LOW = "#0E1519", "#3A97D2", "#6CC0F0", "#123A55"
BURLAP, CORD, BOOT, SOLE = "#C49A5C", "#F0DDB0", "#5E3A29", "#33231B"

bal = Person("ballast", {"torso": (0, .20, 0), "head": (0, .80, 0), "arm_l": (-.395, .610, -.050), "arm_r": (.395, .610, -.050),
                         "leg_l": (-.175, .22, 0), "leg_r": (.175, .22, 0)})
EGG = blend(.26, egg((0, .500, 0), (.428, .372, .408)), egg((0, .775, 0), (.318, .345, .306)))
EYES = (0, .800)
LOOK = Face.on(EGG, (0, .800, 0), start=.7)
FRONT = Face.on(EGG, (0, .50, 0), start=.7)
FACE_W, FACE_H = .212, .122


def around(y, lift=0.0, n=49, solid=EGG):
    mid, out = ring_on(solid, (0, y, 0), n=n)
    up = slope(solid, mid, 3e-3)
    return mid + up * lift, up


def shell_():
    """The shell, with a well cut into it for the face."""
    def well(p):
        q = np.sqrt((p[:, 0] / (FACE_W + .012))**2 + ((p[:, 1] - EYES[1]) / (FACE_H + .012))**2)
        return np.maximum((q - 1) * FACE_H, p[:, 2] + .10)
    solid = cut(.010, EGG, keep(.004, well, lambda p: -(EGG(p) + .040)))

    def worn(p, n):
        base, dust = A(hex_rgb(CREAM)) / 255, A(hex_rgb("#C88E68")) / 255
        k = .50 * np.clip((.36 - p[:, 1]) / .24, 0, 1)**1.4
        k = k + .05 * np.sin(p[:, 0] * 17 + 3 * np.sin(p[:, 1] * 11)) * np.sin(p[:, 1] * 23)
        return base + (dust - base) * k.clip(0, 1)[:, None]
    bal.add("torso", CREAM, skin(solid, (-.50, .08, -.48), (.50, 1.20, .48), .0135, 3000), "satin", worn)
    # The tub it all sits in: a second, thicker shell over the lower third.
    rows = []
    for y, lift in ((.150, .004), (.175, .012), (.21, .013), (.25, .013), (.29, .013), (.325, .013), (.338, .010), (.343, .002), (.343, -.006)):
        rows.append(around(y, lift, 41)[0][:-1])
    bal.add("torso", CREAM_LOW, sheet(rows, True, None, None, (0, .4, 0)), "satin", lambda p, n: 1 - .22 * np.clip((.27 - p[:, 1]) / .13, 0, 1))
    bal.add("torso", PIPE_DARK, turn([(.0, .110), (.10, .112), (.135, .122), (.150, .150)], 24), "satin")
    p, n = around(.345, .0008)
    bal.add("torso", SEAM, loop(p, .0046, .0030, 5, n))
    p, n = around(.318, .013, 25)
    for i in range(24):
        stud("torso", p[i], n[i], .0088, STUD)


def stud(part, at, out, r, color=STUD, sides=7):
    """A rivet: a small dome on its washer."""
    z = unit(A(out, float))
    x = unit(np.cross(z, Y if abs(z[1]) < .9 else X))
    rot = np.column_stack([x, z, np.cross(x, z)])
    bal.add(part, color, turn([(r * 1.05, -r * .3), (r, r * .28), (r * .62, r * .58), (0, r * .70)], sides, rot, at), "metal")


def seams():
    ring, n = around(.985, .0006)
    bal.add("torso", SEAM, loop(ring, .0042, .0026, 5, n))
    # Upright seams: from the tub to the cap, clear of the face.
    for a in (-1.02, 1.02, 2.30, -2.30):
        face = Face.on(EGG, (0, .50, 0), yaw(-a), start=.7)
        path = [(0, v) for v in np.linspace(-.152, .482, 15)]
        bal.add("torso", SEAM, face.line(path, .0042, .0032, 5, .0034))
        for v in np.linspace(-.11, .44, 5):
            for s in (-1, 1):
                p, n = face.at([s * .021], [v])
                stud("torso", p[0], n[0], .0062, "#CDB88F")
    # One seam below the face, round to the uprights.
    p, n = ring_on(EGG, (0, .600, 0), n=25, start=-pi / 2 - 1.02, end=-pi / 2 + 1.02)
    bal.add("torso", SEAM, sweep(p, .0042, .0026, 5, slope(EGG, p, 3e-3)))
    # Sage brackets hold the shell together at the sides.
    for a, v, size in ((-1.02, .335, 1), (1.02, .335, 1), (-1.05, -.085, 1.1), (1.05, -.085, 1.1), (2.30, .20, 1), (-2.30, .20, 1)):
        face = Face.on(EGG, (0, .50, 0), yaw(-a), start=.7)
        o = poly([(-.046 * size, v - .032 * size), (.046 * size, v - .032 * size), (.046 * size, v + .032 * size), (-.046 * size, v + .032 * size)], .014, 3)
        bal.add("torso", SAGE, face.inlay(o, .0125, .14, (0, .6)), "satin")
        for s in (-1, 1):
            p, n = face.at([s * .029 * size], [v])
            stud("torso", p[0] + n[0] * .012, n[0], .0095)


def cap():
    """A riveted sage lid with a tongue at the brow, and a kettle knob to lift it by."""
    n = 40
    rows = []
    for k, lift in ((1.0, -.004), (1.0, .010), (.985, .016), (.93, .018), (.72, .018), (.42, .018), (.16, .018)):
        ys = 1.040 - .040 * np.exp(-((np.arange(n) * 2 * pi / n + pi / 2 - 2 * pi) / .42)**2) - .040 * np.exp(-((np.arange(n) * 2 * pi / n - 1.5 * pi) / .42)**2)
        out = np.c_[np.cos(np.arange(n) * 2 * pi / n), np.zeros(n), np.sin(np.arange(n) * 2 * pi / n)]
        p = out * .30 + np.c_[np.zeros(n), ys, np.zeros(n)]
        for _ in range(50):
            p = p - out * (EGG(p) * .8)[:, None]
        r = np.linalg.norm(p[:, [0, 2]], axis=1) * k
        q = np.c_[out[:, 0] * r, np.full(n, 1.16), out[:, 2] * r]
        for _ in range(60):
            q[:, 1] -= EGG(q) * .8
        rows.append(q + slope(EGG, q, 3e-3) * lift)
    top = A([0, 1.16, 0])
    for _ in range(60):
        top[1] -= EGG(top[None])[0] * .8
    bal.add("torso", SAGE, sheet(rows + [np.repeat((top + Y * .018)[None], n, 0)], True, None, Y, (0, .9, 0)), "satin", lambda p, m: 1 + .06 * np.sin(p[:, 0] * 40 + 2) * np.sin(p[:, 2] * 34))
    ring = rows[3] * .80 + rows[4] * .20
    up = slope(EGG, ring, 3e-3)
    for i in range(0, n, 4):
        stud("torso", ring[i], up[i], .0095)
    y = top[1] + .014
    bal.add("torso", STUD, turn([(.052, y - .004), (.054, y + .006), (.042, y + .013), (.019, y + .017), (.016, y + .030), (.020, y + .036)], 20), "metal")
    bal.add("torso", SKY, turn([(.018, y + .034), (.030, y + .045), (.034, y + .060), (.029, y + .077), (.016, y + .087), (0, y + .090)], 16), "glow")


def face():
    inner = grow(EGG, -.034)
    glass = Face.on(inner, (0, EYES[1], 0))
    bal.add("torso", GLASS, glass.inlay(oval((0, 0), FACE_W + .014, FACE_H + .014, 40, 0, .88), .0, .04, (0, .3, .6, .85), bulge=.016), "gloss")
    # A thick rolled rim, a dark gasket inside it, and six small screws.
    o = closed(oval((0, 0), FACE_W + .016, FACE_H + .016, 40, 0, .88))
    p, n = LOOK.at(o[:, 0], o[:, 1])
    bal.add("torso", CREAM, loop(p + n * .004, .0240, .0200, 8, n), "satin")
    i = closed(oval((0, 0), FACE_W - .003, FACE_H - .003, 44, 0, .88))
    p, n = LOOK.at(i[:, 0], i[:, 1])
    bal.add("torso", SAGE_DARK, loop(p - n * .008, .0085, .0110, 6, n), "satin")
    # What the screen shows: dim lines, then eyes that are doing their best.
    for v in np.linspace(-.085, .085, 8):
        w = (FACE_W - .035) * (1 - (abs(v) / (FACE_H + .004))**2.4)**.5
        bal.add("torso", "#17272F", glass.line([(u, v) for u in np.linspace(-w, w, 9)], .0016, .0165 - .016 * (abs(v) / FACE_H)**2 * .9, 4, .0008), "satin")

    def lit(u, v):
        return .016 * (1 - min(1, (u / FACE_W)**2 + (v / FACE_H)**2)) + .0015
    for s in (-1, 1):
        c = (s * .078, .002)
        base = lit(*c)
        bal.add("eyes", SKY_LOW, glass.inlay(oval(c, .046, .056, 22), base + .0010, .3, (0, .6)), "satin")
        bal.add("eyes", SKY, glass.inlay(oval(c, .033, .043, 22), base + .0040, .16, (0, .6), bulge=.002), "glow")
        bal.add("eyes", SKY_LIT, glass.inlay(oval((c[0] - s * .002, c[1] + .006), .019, .026, 16), base + .0066, .2, (0,), bulge=.001), "glow")
        t = np.linspace(.15, pi - .15, 11)
        arc = np.c_[c[0] + .038 * np.cos(t), c[1] - .010 + .030 * np.sin(t)]
        bal.add("eyes_shut", SKY, glass.line(arc, .0085 * (.6 + .4 * np.sin(t)), base + .0050, 6, .0040), "glow")
        brow_ = [(s * .040, .092), (s * .064, .086), (s * .090, .070), (s * .110, .046)]  # inner ends up: it worries
        q = smooth_path(np.c_[A(brow_), np.zeros(4)], 2)[:, :2]
        bal.add("head", SKY, glass.line(q, .0062 * np.interp(np.linspace(0, 1, len(q)), [0, .4, 1], [.7, 1.1, .6]), .0110, 6, .0035), "glow")
    t = np.linspace(-1, 1, 13)
    wob = np.c_[.034 * t, -.066 + .007 * t**2 + .0035 * np.sin(t * 5.2)]
    bal.add("head", SKY, glass.line(wob, .0050 * (1 - .4 * t**2), .0125, 6, .0032), "glow")
    # A long glint across the glass.
    q = smooth_path(np.c_[A([(.120, .078), (.152, .054), (.172, .020)]), np.zeros(3)], 3)[:, :2]
    bal.add("torso", "#7E98A2", glass.line(q, .0050 * np.sin(np.linspace(.3, pi - .3, len(q))), .0060, 5, .0014), "gloss")


def level():
    """The spirit level. Its bubble has slid off to one side; the robot has not mentioned it."""
    at, rot = FRONT.frame(0, .055, .0)
    at = at - rot @ Z * .016

    def put(shape):
        return shape[0] @ rot.T + at, shape[1] @ rot.T, shape[2]
    bal.add("torso", STUD, put(skin(cut(.004, block((0, 0, 0), (.098, .030, .018), .012), block((0, 0, -.022), (.062, .015, .014), .008)), (-.12, -.05, -.04), (.12, .05, .04), .0068, 520)), "metal")
    lie = spin(pi / 2)
    bal.add("torso", "#A9D44E", put(turn([(0, -.062), (.011, -.060), (.0135, -.052), (.0135, .052), (.011, .060), (0, .062)], 12, lie, (0, 0, -.010))), "gloss")
    bal.add("torso", "#F4FCD6", put(skin(egg((.034, .003, -.0205), (.017, .0085, .0065)), (.01, -.01, -.035), (.06, .018, -.008), .003, 120)), "gloss")
    for x in (-.015, .015):
        bal.add("torso", SOLE, put(sweep(A([(x, .0142 * sin(q), -.010 - .0142 * cos(q)) for q in np.linspace(-1.5, 1.5, 9)]), .0016, .0010, 4, X)), "satin")
    for s in (-1, 1):
        stud("torso", at + rot @ A([s * .080, 0, -.017]), -rot @ Z, .0080, "#8F6622")


def even(outline, n):
    """The same outline with n points spread evenly along it."""
    o = closed(outline)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]
    t = np.arange(n) / n * far[-1]
    return np.c_[np.interp(t, far, o[:, 0]), np.interp(t, far, o[:, 1])]


def pouch():
    """A sage satchel riveted low on the front."""
    c = A([-.105, -.085])
    o = poly(A([(-.098, -.066), (.098, -.066), (.098, .064), (-.098, .064)]) + c, .020, 4)
    o = even(o, 40)
    bal.add("torso", SAGE, FRONT.inlay(o, .040, .10, (0, .45, .75), bulge=.010, base=.004))
    f = poly(A([(-.103, .000), (0, -.012), (.103, .000), (.102, .070), (-.102, .070)]) + c, .016, 3)
    f = even(f, 40)
    bal.add("torso", SAGE, FRONT.inlay(f, .056, .09, (0, .45, .75), bulge=.008, base=.002), "cloth", lambda p, n: np.full(len(p), 1.08))
    bal.add("torso", SAGE_DARK, FRONT.stitches(A([(-.092, .010), (0, -.001), (.092, .010)]) + c, .0022, .35, .019, .0615))
    bal.add("torso", SAGE_DARK, FRONT.stitches(A([(-.088, .000), (-.087, -.055), (.087, -.055), (.088, .000)]) + c, .0022, .35, .019, .0445))
    at, rot = FRONT.frame(c[0], c[1] - .012)
    bal.add("torso", STUD, moved_mesh(skin(block((0, 0, 0), (.016, .020, .006), .005), (-.03, -.03, -.015), (.03, .03, .015), .005, 120), at - rot @ Z * .068, rot), "metal")
    for u, v, up in ((-.074, .044, .060), (.074, .044, .060), (-.078, -.046, .042), (.078, -.046, .042)):
        p, n = FRONT.at([c[0] + u], [c[1] + v])
        stud("torso", p[0] + n[0] * up, n[0], .0105)


def moved_mesh(shape, at, rot):
    return shape[0] @ rot.T + at, shape[1] @ rot.T, shape[2]


def patch():
    side = Face.on(EGG, (0, .50, 0), yaw(-.30), start=.7)
    c = A([.075, -.062])
    o = tilted(poly([(-.066, -.060), (.060, -.066), (.068, .054), (-.058, .062)], .012, 2), c, .12)
    o = even(o, 36)
    n, turned = 11, A([[cos(.12), sin(.12)], [-sin(.12), cos(.12)]])
    rows = []
    for v in np.linspace(-1, 1, n):  # a woven square: every other knot a shade darker
        q = np.c_[np.linspace(-.064, .064, n) * (1 + .04 * v), np.full(n, v * .061) + .003 * np.sin(np.linspace(0, 7, n))] @ turned + c
        p, m = side.at(q[:, 0], q[:, 1])
        rows.append(p + m * .0075)
    bal.add("torso", BURLAP, side.inlay(o, .0060, .08, (0,), base=.008), "cloth")
    bal.add("torso", BURLAP, sheet(rows, False, None, None, (0, .5, 0)), "cloth", lambda p, m: np.where((np.arange(len(p)) // n + np.arange(len(p)) % n) % 2, 1.08, .86))
    far = closed(o)
    total = np.r_[0, np.cumsum(np.linalg.norm(np.diff(far, axis=0), axis=1))]
    for i in range(16):
        t = (i + .5) / 16 * total[-1]
        q = A([np.interp(t, total, far[:, j]) for j in (0, 1)])
        d = q - c
        w = d / np.linalg.norm(d)
        bal.add("torso", CORD, side.line([c + d * .80, c + d * .96, q + w * .013], A([.0030, .0038, .0026]), A([.0150, .0165, .0018])[:, None], 5))


def chips():
    """Bare spots where the paint has gone, and a few scratches."""
    rng = np.random.default_rng(5)
    done = 0
    while done < 24:
        a, y = rng.uniform(-pi, pi), rng.uniform(-.13, .44)
        if abs(a) < .95 and y > -.17:  # the front is busy; its chips are set by hand
            continue
        face_ = Face.on(EGG, (0, .50, 0), yaw(-a), start=.7)
        r = rng.uniform(.005, .015)
        k = 7
        t = np.arange(k) * 2 * pi / k
        o = np.c_[np.cos(t) * r * rng.uniform(.6, 1.3, k), y + np.sin(t) * r * rng.uniform(.5, 1.1, k)]
        bal.add("torso", CHIP, face_.inlay(o, .0009, .3, (0,)))
        done += 1
    for u, v, r in ((.285, .250, .013), (.262, .278, .007), (-.268, .250, .010), (-.262, .150, .008), (.225, .080, .010), (.205, .062, .006), (-.190, .062, .009), (.150, .468, .010), (-.215, .400, .009), (-.03, .135, .006), (-.250, .030, .012), (.015, -.04, .008)):
        t = np.arange(7) * 2 * pi / 7
        o = np.c_[u + np.cos(t) * r * rng.uniform(.6, 1.3, 7), v + np.sin(t) * r * rng.uniform(.5, 1.1, 7)]
        bal.add("torso", CHIP, FRONT.inlay(o, .0009, .3, (0,)))
    for path in ([(.245, .170), (.270, .196), (.290, .206)], [(-.160, .115), (-.205, .128), (-.232, .122)]):
        bal.add("torso", CHIP, FRONT.line(path, A([.001, .0028, .001]), .0002, 4))


def cushion():
    """Rolled up and strapped behind, for anybody who looks as if they might need it."""
    stripes = lambda p, n: np.where((np.abs(np.sin(p[:, 0] * 36))[:, None] > .80), A(hex_rgb("#F0D9A2")) / 255, A(hex_rgb("#C4553C")) / 255)
    n = 26
    xs = np.linspace(-.222, .222, 25)
    rows = []
    for x in xs:
        r = .088 * (1 - abs(x / .232)**7)**.5 + .004 * cos(x * 60)
        pinch = 1 - .16 * sum(np.exp(-((x - s * .10) / .018)**2) for s in (-1, 1))
        a = np.arange(n) * 2 * pi / n
        rows.append(np.c_[np.full(n, x), .672 + r * pinch * np.sin(a), .412 - .06 * (x / .22)**2 + r * pinch * np.cos(a)])
    bal.add("torso", "#C4553C", sheet(rows, True, -X, X, None), "cloth", stripes)
    for s in (-1, 1):
        a = np.linspace(0, 2 * pi, 21)
        ring = np.c_[np.full(21, s * .10), .672 + .082 * np.sin(a), .400 + .082 * np.cos(a)]
        bal.add("torso", BOOT, loop(ring, .0130, .0050, 6, np.c_[np.zeros(21), np.sin(a), np.cos(a)]), "satin")
        bal.add("torso", STUD, loop(A([(s * .10 + u, .672 + v, .487) for u, v in closed(poly([(-.019, -.016), (.019, -.016), (.019, .016), (-.019, .016)], .006, 2))]), .0045, sides=5, normal=Z), "metal")
        bal.add("torso", STUD, skin(limb([(s * .22, .672, .30), (s * .205, .672, .345)], [.016, .016]), (s * .21 - .06, .63, .25), (s * .21 + .06, .72, .40), .007, 80), "metal")
    # A small hatch under it, with a handle and vents.
    back = Face.on(EGG, (0, .44, 0), yaw(pi), start=.7)
    o = poly([(-.105, -.055), (.105, -.055), (.105, .060), (-.105, .060)], .020, 3)
    bal.add("torso", CREAM_LOW, back.inlay(o, .0090, .08, (0, .45, .8)), "satin")
    for v in (-.018, .006, .030):
        bal.add("torso", SOLE, back.line([(u, v) for u in np.linspace(-.060, .060, 7)], .0046, .0112, 5, .0016), "satin")
    for u in (-.088, .088):
        for v in (-.038, .043):
            p, m = back.at([u], [v])
            stud("torso", p[0] + m[0] * .009, m[0], .0075)


def arm(s, up):
    part = "arm_r" if s > 0 else "arm_l"
    at = A([s * .398, .610, -.050])
    out = slope(EGG, at[None], 3e-3)[0]
    x = unit(np.cross(out, Y))
    rot = np.column_stack([x, out, np.cross(x, out)])
    bal.add("torso", CREAM_LOW, turn([(.084, -.040), (.084, .016), (.076, .026), (.058, .028), (.052, .010)], 24, rot, at), "satin")
    bal.add(part, STUD, turn([(.052, -.010), (.055, .012), (.048, .032), (.030, .046), (0, .050)], 20, rot, at), "metal")
    hand_ = A([s * .345, .520 + up, -.405])
    line = smooth_path(A([at + out * .030, at + out * .085 + [0, -.020, -.030], [s * .515, .500 + up * .4, -.150], [s * .500, .470 + up * .9, -.290], [s * .420, .492 + up, -.380], hand_ + [s * .032, .0, .004]]), 5)
    bal.add(part, PIPE, sweep(line, .0215, None, 10, Y), "metal")
    way = unit(np.gradient(line, axis=0))
    for i in range(3, len(line) - 3, 3):  # ribs, so the pipe can bend
        a = np.linspace(0, 2 * pi, 11)
        u = unit(np.cross(way[i], Y))
        w = np.cross(way[i], u)
        bal.add(part, PIPE_DARK, loop(line[i] + np.outer(np.cos(a), u) * .0215 + np.outer(np.sin(a), w) * .0215, .0052, .0040, 4, np.outer(np.cos(a), u) + np.outer(np.sin(a), w)), "metal")
    # The pipe closes round the neck of its weight.
    a = np.linspace(.5, 2 * pi - .5, 17)
    ring = hand_ + np.c_[np.cos(a) * .034 * s, np.zeros(17), np.sin(a) * .034]
    bal.add(part, PIPE, sweep(ring, .0150, None, 8, Y), "metal")
    end = line[-1]
    bal.add(part, STUD, turn([(.024, -.014), (.030, -.012), (.030, .012), (.024, .014)], 14, np.column_stack([Y, way[-1], np.cross(Y, way[-1])]), end - way[-1] * .030), "metal")
    k = 1.0 if s < 0 else 1.18  # one weight a touch heavier than its twin
    y = -.018
    prof = [(0, -.158 * k), (.060 * k, -.158 * k), (.069 * k, -.150 * k), (.069 * k, -.128 * k), (.062 * k, -.122 * k), (.062 * k, -.056 * k), (.056 * k, -.040 * k), (.036, -.026 * k), (.0195, -.018), (.0175, .016), (.023, .022), (.036, .030), (.041, .043), (.036, .057), (.020, .066), (0, .068)]
    bal.add(part, "#C8963A", turn(prof, 26, np.eye(3), hand_), "metal", lambda p, n: 1 - .10 * (np.abs(p[:, 1] - hand_[1] + .09) < .004))
    small = Face.on(lambda p: np.hypot(p[:, 0] - hand_[0], p[:, 2] - hand_[2]) - .062 * k, hand_ + A([0, -.09 * k, 0]))
    if s < 0:
        bal.add(part, "#7A5518", small.line([(0, .020), (0, -.020)], .0040, .0004, 5, .002), "satin")
    else:
        for u in (-.010, .010):
            bal.add(part, "#7A5518", small.line([(u, .022), (u, -.022)], .0040, .0004, 5, .002), "satin")


def foot(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .175
    lift = .022 if s < 0 else 0.0
    before = len(bal.bits)
    solid = boot(bal, part, x, s, 1.36, 1.0, .215, BOOT, SOLE, "#D8C39A", toe_out=.20, laced=False, tris=560)
    rot = yaw(-s * .20)
    cap_ = keep(.006, grow(solid, .009), lambda p: ((p - A([x, 0, 0])) @ rot)[:, 2] + .150 + ((p - A([x, 0, 0])) @ rot)[:, 0]**2, lambda p: .040 - p[:, 1], lambda p: p[:, 1] - .098)
    bal.add(part, CREAM, skin(cap_, (x - .24, .02, -.36), (x + .24, .24, .02), .0085, 420), "satin", lambda p, n: 1 - .16 * np.clip((.10 - p[:, 1]) / .06, 0, 1))
    top = Face.on(solid, (x, .150, -.02), rot @ pitch(.55))
    for v in (-.012, .034):  # two straps with a stud each
        o = [(u, v - .02 * (u / .09)**2) for u in np.linspace(-.095, .095, 11)]
        bal.add(part, "#7A4C35", top.line(o, .0150, .0040, 6, .0055), "satin")
        p, n = top.at([-s * .052], [v - .006])
        stud(part, p[0] + n[0] * .009, n[0], .0100)
    for b in bal.bits[before:]:
        b[2] = b[2] + Y * lift
    # A short, thick leg with two bellows, straight under the load.
    for y, r in ((.222, .094), (.246, .088)):
        bal.add(part, PIPE_DARK, turn([(r * .8, y - .017), (r, y - .008), (r, y + .008), (r * .8, y + .017)], 22, np.eye(3), (x, 0, .040)), "satin")
    if s < 0:  # the shim: a corner of somebody's map, folded in four
        turned = yaw(-s * .20 + .35)
        for i in range(4):
            y = .0025 + i * .0055
            o = poly([(-.100, -.075), (.100, -.075), (.100, .075), (-.100, .075)], .008, 2) + A([.006 * (i % 2), .004 * i])
            low, high = [np.c_[o[:, 0], np.full(len(o), y + d), o[:, 1]] for d in (-.0025, .0027)]
            c = low.mean(0)
            g = [np.repeat(c[None], len(o), 0), low, high, np.repeat((c + Y * .0052)[None], len(o), 0)]
            m = sheet(g, True, -Y, Y, c + Y * .0026)
            bal.add(part, "#CDB47C" if i % 2 else "#B2955C", (m[0] @ turned.T + A([x - .035, 0, -.120]), m[1] @ turned.T, m[2]))


shell_()
seams()
cap()
face()
level()
pouch()
patch()
chips()
cushion()
arm(-1, .035)
arm(1, -.020)
for one in (-1, 1):
    foot(one)
bal.write()
