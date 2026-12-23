"""Odile Brack: sixty-one, broad and calm, lifeguard of an acid lake. A frilled bathing cap she never takes off,
a jacket the sun has faded, a whistle and binoculars. Her elbows and knees are joints of their own (`fore_`, `shin_`),
so she can sit in her chair, hold its arms and bring the whistle to her mouth."""
from cast474_kit import *

SKIN, WARM, LINE = "#EDA273", "#DF5338", "#C4623F"
CAP, CAP_COOL, HAIR, HAIR_LIT, HAIR_DARK = "#DDD4D0", "#AD9CB0", "#D3CED2", "#E9E5E6", "#A9A2AC"
RED, RED_DARK, RED_LIT, CREAM, SEAM = "#B94A40", "#7F2F2D", "#CB6253", "#EBD5B4", "#E9B08E"
TEAL, TEAL_DARK, PIPING = "#1F7F80", "#14565B", "#EBD9B6"
BLACK, BLACK_LIT, STRAP, STEEL, STEEL_DARK = "#33313A", "#565260", "#40343A", "#C4C9D0", "#7E8590"

HIP, KNEE, ANKLE = A([.100, .545, .000]), A([.106, .300, -.006]), A([.110, .070, .010])
SHOULDER, ELBOW, WRIST = A([.212, .968, .004]), A([.290, .778, .006]), A([.314, .606, -.022])
MIRROR = A([-1, 1, 1])
joints = {"torso": (0, .545, 0), "head": (0, 1.085, .010), "torso__Whistle": (0, .930, -.170), "torso__Binoculars": (0, .720, -.220),
          "head__WhistleUp": (0, 1.200, -.240)}
for side, k in (("l", MIRROR), ("r", A([1, 1, 1]))):
    joints |= {f"arm_{side}": SHOULDER * k, f"fore_{side}": ELBOW * k, f"leg_{side}": HIP * k, f"shin_{side}": KNEE * k}
odile = Person("odile", joints)
SIDES = ((-1, "l"), (1, "r"))


def mirrored(f, s):
    return f if s > 0 else (lambda p: f(p * MIRROR))


def box(low, high, s):
    low, high = A(low, float), A(high, float)
    return (low, high) if s > 0 else (A([-high[0], low[1], low[2]]), A([-low[0], high[1], high[2]]))


def shape(f, low, high, s, size, tris):
    low, high = box(low, high, s)
    return skin(mirrored(f, s), low, high, size, tris)


# ---------------------------------------------------------------- trunk: swimsuit, jacket, collar

BODY = trunk([(.455, .120, .095, .005), (.500, .182, .140, .006), (.560, .200, .162, .000), (.640, .196, .166, -.006), (.730, .188, .154, -.004),
              (.830, .190, .150, -.004), (.920, .184, .134, .002), (.985, .134, .104, .008), (1.040, .074, .072, .010), (1.100, .060, .060, .010)], 2.15)
SUIT = grow(BODY, .007)
VEE = .845


def suit():
    neck = lambda p: np.maximum((np.abs(p[:, 0]) * .80 - (p[:, 1] - VEE) * .60), p[:, 2] - .02)
    top = lambda p: p[:, 1] - 1.0
    solid = keep(.004, cut(.005, SUIT, neck), top)
    odile.add("torso", TEAL, skin(solid, (-.25, .43, -.22), (.25, 1.03, .20), .0135, 400), "satin")
    odile.add("torso", SKIN, skin(keep(.004, BODY, lambda p: .82 - p[:, 1]), (-.23, .80, -.20), (.23, 1.13, .18), .0120, 320), "skin",
              lambda p, n: 1 - .10 * np.exp(-((p[:, 0] / .010)**2)) * (p[:, 1] < .93) * (p[:, 2] < 0))
    face = look(Quick(SUIT, (-.26, .43, -.24), (.26, 1.06, .22)), (0, 0, 0))
    v = [(-.118, 1.000), (-.080, .950), (-.040, .899), (0, .850), (.040, .899), (.080, .950), (.118, 1.000)]
    odile.add("torso", PIPING, face.line(smooth_path(np.c_[A(v), np.zeros(7)], 3)[:, :2], .0068, .0015, 7), "cloth")
    for s in (-1, 1):  # the panel seams
        odile.add("torso", TEAL_DARK, face.line(smooth_path(A([(s * .085, .93, 0), (s * .098, .80, 0), (s * .090, .68, 0), (s * .070, .52, 0)]), 4)[:, :2], .0028, .0004, 4), "satin")


def coat_width(y):
    return np.interp(y, [.47, .62, .80, .90, 1.0, 1.06], [.108, .098, .088, .090, .100, .090])


WIDER = trunk([(.440, .262, .216, .004), (.500, .254, .206, .003), (.600, .236, .190, .000), (.720, .222, .178, .000), (.830, .222, .172, .000),
               (.920, .212, .156, .004), (.985, .162, .126, .010), (1.045, .112, .104, .014), (1.10, .10, .10, .014)], 2.2)
SHOULDERS = blend(.05, WIDER, limb([(-.176, .952, .006), (.176, .952, .006)], [.086, .086]))
COAT = Quick(SHOULDERS, (-.32, .42, -.27), (.32, 1.10, .27))


def coat():
    hem = lambda p: (.500 + .010 * np.cos(np.arctan2(p[:, 2], p[:, 0]) * 2)) - p[:, 1]
    over = lambda p: p[:, 1] - 1.058
    gap = lambda p: np.maximum((np.abs(p[:, 0]) - coat_width(p[:, 1])) * .97, p[:, 2] + .02)
    thick = .0105
    # Folds: it is an old jacket, soft at the waist and the back.
    fold = lambda p: .0032 * np.sin(p[:, 1] * 46 + p[:, 0] * 16 + 2 * np.sin(p[:, 2] * 14)) * np.exp(-((p[:, 1] - .68) / .13)**2)
    shell_ = lambda p: np.abs(SHOULDERS(p) + thick + fold(p)) - thick
    solid = cut(.008, keep(.008, shell_, hem, over), gap)

    def worn(p, n):
        inside = SHOULDERS(p) < -thick * 1.15
        edge = np.exp(-((p[:, 1] - .50) / .03)**2) * .12
        top = np.clip(n[:, 1], 0, 1) * .16 * (p[:, 1] > .85)
        return np.where(inside, .60, 1 + edge + top)
    odile.add("torso", RED, skin(solid, (-.33, .47, -.27), (.33, 1.09, .27), .0112, 1260), "cloth", worn)
    front = look(COAT, (0, 0, 0))
    back = look(COAT, (0, 0, 0), yaw(pi))
    y = np.linspace(.520, .860, 9)
    for s in (-1, 1):
        odile.add("torso", SEAM, front.stitches(np.c_[s * (coat_width(y) + .016), y], .0030, .56, .027, .0018), "cloth")
        # A patch pocket with a turned-down top.
        c = A([s * .165, .600])
        o = poly([(-.036, -.046), (.034, -.046), (.036, .040), (-.036, .040)], .012, 3) + c
        odile.add("torso", RED, front.inlay(o, .0075, .12, (0, .7), bulge=.004), "cloth")
        flap = poly([(-.039, .016), (.039, .016), (.039, .046), (-.039, .046)], .007, 2) + c
        odile.add("torso", RED_LIT, front.inlay(flap, .0135, .16, (0, .7), bulge=.002), "cloth")
        odile.add("torso", SEAM, front.stitches(c + A([(-.030, .022), (.030, .022)]), .0022, .4, .016, .0145), "cloth")
    x = np.linspace(-.150, .150, 12)
    odile.add("torso", RED_DARK, back.line(np.c_[x, .905 - .022 * (x / .15)**2], .0034, .0004, 4), "cloth")
    odile.add("torso", SEAM, back.stitches(np.c_[x, .893 - .022 * (x / .15)**2], .0026, .42, .022, .001), "cloth")
    odile.add("torso", RED_DARK, back.line(A([(0, .885), (.002, .75), (0, .62), (0, .515)]), .0030, .0002, 4), "cloth")
    cross_patch(back)


def cross_patch(back):
    """The post certified her, so she sewed the ring on herself."""
    a = np.linspace(0, 2 * pi, 25)
    ring = np.c_[.050 * np.cos(a), .775 + .050 * np.sin(a)]
    odile.add("torso", CREAM, back.inlay(oval((0, .775), .066, .066, 22), .0040, .10, (0, .7)), "cloth")
    odile.add("torso", TEAL, back.line(ring, .0105, .0060, 6, .005), "cloth")
    for i in range(4):
        b = np.linspace(-.20, .20, 4) + pi / 4 + i * pi / 2
        odile.add("torso", CREAM, back.line(np.c_[.050 * np.cos(b), .775 + .050 * np.sin(b)], .0118, .0072, 6, .0055), "cloth")


def collar():
    inner = [(.066, .868, -.176), (.082, .930, -.158), (.098, .992, -.110), (.104, 1.040, -.030), (.080, 1.066, .062), (0, 1.076, .098)]
    outer = [(.104, .838, -.188), (.176, .908, -.158), (.196, .972, -.104), (.186, 1.004, .000), (.122, 1.006, .116), (0, 1.004, .158)]
    for s in (-1, 1):
        k = A([s, 1, 1])
        a, b = smooth_path(A(inner) * k, 4), smooth_path(A(outer) * k, 4)
        n = len(a)
        t = np.linspace(0, 1, 5)
        puff = A([0, .013, .017, .012, .001])
        up = unit(np.c_[(a[:, 0] + b[:, 0]) * .5, np.full(n, .11), (a[:, 2] + b[:, 2]) * .5])
        g = np.stack([a + (b - a) * q + up * (h + .004) for q, h in zip(t, puff)], 1)
        odile.add("torso", RED_LIT, cloth(g, .015), "cloth")
        edge = a + (b - a) * .86 + up * .0165
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))]
        for i in range(13):
            q = (i + A([.24, .5, .76])) / 13 * far[-1]
            at = lambda arr: np.stack([np.interp(q, far, arr[:, j]) for j in range(3)], -1)
            odile.add("torso", SEAM, thread(at(edge), unit(at(up)), .0031, .0026), "cloth")


# ---------------------------------------------------------------- arms

def arm(s, side):
    k = A([s, 1, 1])
    way = unit(ELBOW - SHOULDER)
    end = ELBOW - way * .030
    sleeve = limb([(.170, .968, .006), SHOULDER, (SHOULDER + end) / 2 + [.008, 0, 0], end], [.078, .0905, .0890, .0800])
    fold = lambda p: .0036 * np.sin((p @ way) * 62 + p[:, 2] * 18) * np.exp(-(((p - end) @ way + .035) / .05)**2)
    solid = keep(.004, lambda p: sleeve(p) + fold(p), lambda p: (p - end) @ way - .006)
    odile.add(f"arm_{side}", RED, shape(solid, (.07, .70, -.13), (.42, 1.09, .13), s, .0110, 480), "cloth",
              lambda p, n: 1 + .16 * np.clip(n[:, 1], 0, 1))
    cuffed(odile, f"arm_{side}", CREAM, (end + way * .004) * k, way * k, .078, .070, .0165, wobble=.0022, sides=18, seed=5 + s)
    for i in range(2):  # the turns of the roll
        q = (end + way * (.016 - i * .024)) * k
        x = unit(np.cross(way * k, Z))
        y = np.cross(x, way * k)
        a = np.linspace(0, 2 * pi, 23)
        ring = q + (np.outer(np.cos(a), x) + np.outer(np.sin(a), y)) * .0945
        odile.add(f"arm_{side}", "#C7A884", loop(ring, .0020, sides=4, normal=way * k), "cloth")
    out = unit(A([.92, .36, 0])) * k  # the band down the sleeve
    way2 = way * k
    out2, on = out - way2 * (out @ way2), mirrored(solid, s)
    pts = A([SHOULDER * k + way2 * d + out2 * .09 for d in np.linspace(-.010, .142, 6)])
    for _ in range(30):
        pts = pts - out2 * (on(pts) - .0008)[:, None] * .8
    odile.add(f"arm_{side}", SEAM, sweep(smooth_path(pts, 2), .0030, .0016, 4, out), "cloth")

    fore = limb([ELBOW, ELBOW + (WRIST - ELBOW) * .34 + [.003, 0, .002], ELBOW + (WRIST - ELBOW) * .72, WRIST], [.066, .0665, .055, .0460])
    f = unit(WRIST - ELBOW + [0, 0, -.02])
    z = unit(-Z + f * f[2])
    turned = np.column_stack([np.cross(f, z), -f, -z])
    palm = moved(hand(1.34, (.30, .34, .40, .48), .35, .055, 1, 1.24), WRIST + f * .004, turned)
    whole = blend(.022, fore, palm)
    crease = creased(whole, [((.27, .612, -.06), (.36, .612, -.06), .007, -.0022)])
    odile.add(f"fore_{side}", SKIN, shape(crease, (.20, .40, -.15), (.42, .86, .10), s, .0066, 830), "skin", rosy([(ELBOW * k + A([s * .02, 0, .06]), .045, .30)], knuckles(s)))


def knuckles(s):
    return [(WRIST * A([s, 1, 1]) + A([s * .028, -.095, -.02 + i * .022]), .016, .20) for i in range(3)]


def rosy(*sets):
    """Skin, with a warm bloom at (place, reach, how much)."""
    base, warm = A(hex_rgb(SKIN)) / 255, A(hex_rgb(WARM)) / 255
    spots = [x for group in sets for x in group]

    def tint(p, n):
        k = np.zeros(len(p))
        for c, r, much in spots:
            k = np.maximum(k, much * np.exp(-(np.linalg.norm(p - A(c), axis=1) / r)**2))
        return base + (warm - base) * k[:, None]
    return tint


# ---------------------------------------------------------------- legs

def leg(s, side):
    k = A([s, 1, 1])
    way = unit(KNEE - HIP)
    hem = HIP + way * .118
    short = blend(.02, egg(HIP, (.108, .104, .128)), limb([HIP, hem + way * .03], [.112, .1040]))
    short = keep(.006, short, lambda p: (p - hem) @ way)
    odile.add(f"leg_{side}", TEAL, shape(short, (-.03, .38, -.16), (.24, .68, .16), s, .0120, 380), "satin")
    x = unit(np.cross(way * k, Z))
    y = np.cross(x, way * k)
    a = np.linspace(0, 2 * pi, 21)
    ring = hem * k - way * k * .003 + (np.outer(np.cos(a), x) + np.outer(np.sin(a), y)) * .1050
    odile.add(f"leg_{side}", PIPING, loop(ring, .0085, sides=7, normal=way * k), "cloth")
    # Thigh and shin share the kneecap, so standing they meet without a step and bent it stays round.
    dimple = egg(KNEE + [0, -.004, -.060], (.044, .042, .023))
    glow = [(KNEE * k + A([0, .0, -.085]), .040, .32)]
    thigh = blend(.018, limb([HIP + way * .06, HIP + way * .15, KNEE], [.0955, .0920, .0802]), dimple)
    odile.add(f"leg_{side}", SKIN, shape(thigh, (-.02, .20, -.13), (.24, .52, .13), s, .0088, 400), "skin", rosy(glow))

    rot = yaw(-.16)
    put = lambda q: A(q) @ rot.T + A([ANKLE[0], 0, 0])
    foot = blend(.030, egg(put((.000, .040, .012)), (.052, .040, .062), rot), egg(put((.002, .036, -.070)), (.066, .036, .066), rot),
                 limb([put((0, .070, .010)), put((0, .050, -.050))], [.050, .040]))
    toes = [egg(put((-.0425, .029, -.137)), (.0245, .026, .034), rot)] + [
        egg(put((x_, .023, z_)), (.0165 - i * .0008, .020, .026), rot) for i, (x_, z_) in enumerate(((-.0085, -.146), (.0165, -.139), (.0390, -.126), (.0580, -.108)))]
    shin = limb([KNEE, KNEE + [.002, -.045, .004], KNEE + [.003, -.090, .009], KNEE + [.004, -.130, .012], ANKLE + [0, .050, .001], ANKLE], [.0800, .0800, .0785, .0725, .0620, .0560])
    whole = blend(.0065, blend(.030, blend(.018, shin, dimple), foot), blend(.0045, *toes))
    whole = keep(.005, whole, lambda p: .0015 - p[:, 1])
    whole = creased(whole, [((.075, .272, -.078), (.140, .272, -.078), .008, -.0025), ((.078, .083, -.045), (.142, .083, -.045), .008, -.0022)])
    toe_glow = [(put(q) * k, .024, .34) for q in ((-.0425, .035, -.150), (-.0085, .03, -.158), (.0165, .03, -.150), (.039, .03, -.138), (.058, .028, -.120))]
    odile.add(f"shin_{side}", SKIN, shape(whole, (-.01, -.012, -.21), (.24, .40, .13), s, .0076, 890), "skin",
              rosy(glow, [(ANKLE * k + A([s * .05, .0, .0]), .03, .20)], toe_glow))
    top = Face.on(mirrored(whole, s), A([0, .2, 0]), pitch(pi / 2) if (pitch(pi / 2) @ Z)[1] < 0 else pitch(-pi / 2))
    flip = (pitch(pi / 2) if (pitch(pi / 2) @ Z)[1] < 0 else pitch(-pi / 2)) @ Y
    big = put((-.0425, 0, -.148)) * k
    odile.add(f"shin_{side}", "#F3B892", top.inlay(oval((big[0], big[2] * np.sign(flip[2])), .0125, .0100, 12), .0012, .3, (0, .6), sink=.002), "satin")


# ---------------------------------------------------------------- head

SKULL = blend(.08, egg((0, 1.300, .005), (.196, .182, .176)), egg((-.090, 1.212, -.042), (.124, .100, .114)),
              egg((.090, 1.212, -.042), (.124, .100, .114)), egg((0, 1.166, -.052), (.104, .064, .102)))
TILT = .60
RIM = A([0, 1.322, .010])
LEAN = pitch(TILT) if (pitch(TILT) @ Y)[2] > 0 else pitch(-TILT)


def on_head(a, h, lift=0.0, solid=None):
    """Round the head in the cap's own tilted frame: a = -pi/2 is the forehead, h up toward the crown."""
    a, h, lift = np.broadcast_arrays(A(a, float), A(h, float), A(lift, float))
    out = np.stack([np.cos(a), np.zeros_like(a), np.sin(a)], -1).reshape(-1, 3) @ LEAN.T
    p = RIM + h.reshape(-1, 1) * (LEAN @ Y) + out * .30
    f = solid or SKULL
    for _ in range(45):
        p = p - out * (f(p) * .8)[:, None]
    return (p + slope(f, p) * lift.reshape(-1, 1)).reshape(a.shape + (3,))


def head():
    nose = blend(.012, egg((0, 1.246, -.190), (.029, .024, .030)), egg((0, 1.276, -.172), (.014, .030, .016)))
    whole = blend(.03, blend(.010, SKULL, nose), limb([(0, .985, .012), (0, 1.15, .012)], [.079, .079]))
    whole = creased(whole, [((s * .064, 1.224, -.17), (s * .084, 1.184, -.16), .011, -.0026) for s in (-1, 1)])
    cheeks = [(A([s * .134, 1.222, -.135]), .062, .72) for s in (-1, 1)]
    odile.add("head", SKIN, skin(whole, (-.26, .99, -.26), (.26, 1.50, .22), .0087, 1450), "skin", rosy(cheeks, [(A([0, 1.244, -.222]), .030, .46)]))
    for s in (-1, 1):
        rot = yaw(s * .42) @ spin(-s * .10)
        c = A([s * .212, 1.226, .012])
        ear = cut(.012, egg(c, (.034, .054, .042), rot), egg(c + [s * .012, .004, -.026], (.020, .033, .024), rot))
        odile.add("head", SKIN, skin(ear, c - .075, c + .075, .0070, 230), "skin", rosy([(c + [s * .01, 0, -.02], .035, .42)]))
    face = Face.on(SKULL, (0, 1.284, 0))
    Eyes(odile, face, .073, -.002, .0345, .0375, iris="#3A1D14", ink="#160C0C", lash="#1E1214", lashes=3, look=(.003, -.001), big=1.0, pupil=.74, line=.0066, smile=.25, lid=.96, tilt=.05)
    for s in (-1, 1):
        brow(odile, face, "#F0ECEA", [(s * .034, .052), (s * .058, .068), (s * .088, .068), (s * .116, .047)], .0145, lift=.007)
        for a, b, c in (((.118, .014), (.128, .019), (.140, .019)), ((.119, .004), (.129, .005), (.140, .001))):
            odile.add("head", LINE, face.line(A([a, b, c]) * [s, 1], A([.0006, .0018, .0006]), .0004, 4), "skin")
        odile.add("head", "#D8835A", face.line(smooth_path(A([(s * .048, -.047, 0), (s * .070, -.0525, 0), (s * .092, -.046, 0)]), 3)[:, :2], A([.0004, .0011, .0017, .0020, .0017, .0011, .0004]), .0004, 4), "skin")
    # A small smile that knows, a touch higher on her left.
    p = smooth_path(A([(-.040, -.074, 0), (-.020, -.0845, 0), (.004, -.087, 0), (.028, -.081, 0), (.045, -.067, 0)]), 4)[:, :2]
    t = np.linspace(0, 1, len(p))
    odile.add("head", "#8A3527", face.line(p, .0042 * (.35 + .75 * np.sin(pi * t)**.7), .0012, 6), "satin")


def hair():
    """What the cap leaves out: combed straight back from the forehead and the temples, and a short nape."""
    n = 44
    a = np.arange(n) * 2 * pi / n
    front = np.cos(a + pi / 2)
    line_ = np.interp(front, [-1, -.35, .15, .55, .85, 1], [-.045, -.030, -.012, -.050, -.040, -.036])
    rows = [on_head(a, line_ * (1 - t) + .030 * t, lift) for t, lift in ((0, -.004), (.06, .004), (.35, .009), (.7, .011), (1, .012))]
    comb = 1 - .16 * (np.arange(n) % 2)
    odile.add("head", HAIR_DARK, sheet(rows, True, None, None, SKULL_MID), "satin", lambda p, m: np.tile(comb, 5))
    for s in (-1, 1):
        for i in range(9):
            b = .06 + i * .150
            low = np.interp(b, [0, .35, .75, 1.10, 1.4], [-.034, -.037, -.050, -.056, -.030])
            ang = -pi / 2 + s * A([b, b + .035, b + .10, b + .19])
            pts = on_head(ang, A([low, low * .55, low * .1 + .004, .030]), A([.0045, .0125, .015, .013]))
            nor = unit(pts - SKULL_MID)
            odile.add("head", HAIR_LIT if i % 2 else HAIR, lock(pts[::-1], .0265, .50, 2, 8, unit(smooth_path(nor[::-1], 2)), root=.75, tip=.50, belly=.45, groove=.10), "satin",
                      lambda p, m: np.resize([1.0, .86], len(p)))
        # The temple: soft locks that fall from under the frill and sweep back over the top of the ear.
        for i, (q0, low, wide) in enumerate(((1.36, -.088, .030), (1.18, -.098, .029), (1.00, -.082, .025))):
            w = [on_head(A(-pi / 2 + s * (q0 + dq)), A(h), A(l)) for dq, h, l in ((-.05, .020, .012), (-.04, low * .42, .017), (.05, low * .82, .017), (.22, low, .010))]
            odile.add("head", (HAIR, HAIR_LIT, HAIR)[i], lock(w, wide, .50, 3, 8, unit(A(w[1]) - SKULL_MID), root=.9, tip=.22, belly=.42, groove=.10), "satin")
    for i in range(9):
        b = pi / 2 + (i - 4) * .25
        pts = [on_head(A(b), A(h), A(l)) for h, l in ((.020, .012), (-.030, .018), (-.066, .017), (-.092 - .012 * (i % 2), .010))]
        odile.add("head", HAIR if i % 2 else HAIR_LIT, lock(pts, .0290, .5, 2, 8, unit(A(pts[1]) - SKULL_MID), root=.85, tip=.08, belly=.4, groove=.08), "satin")


SKULL_MID = A([0, 1.28, .01])
FRILL = ((.0, 1), (.42, 1), (.92, .9), (1.03, 0), (.92, -.9), (.42, -1), (0, -1))


def cap():
    """White rubberised cotton, gathered onto its band, with two rows of frill round the edge."""
    per, folds = 4, 20
    n = per * folds
    a = np.arange(n) * 2 * pi / n
    rng = np.random.default_rng(7)
    own = 1 + .35 * (np.repeat(rng.random(folds), per) - .5)
    fold = np.cos(a * folds + .5 * np.sin(a * 5 + 1))
    lean = lambda p: p @ LEAN.T + RIM
    rx, rz = .207, .200

    def ring(r, h, ripple, lift=0.0, by=0.0):
        k = r + ripple * fold * own
        return lean(np.c_[rx * k * np.cos(a + by), np.full(n, h) + lift, rz * k * np.sin(a + by)])
    soft = .010 * np.sin(a * 3 + 1)
    levels = [(1.010, .014, .000), (1.075, .022, .030), (1.150, .046, .036), (1.200, .080, .030), (1.180, .122, .023), (1.080, .162, .017), (.900, .196, .012),
              (.660, .220, .008), (.380, .235, .004), (.120, .241, .0)]
    rows = [ring(r, h, w, soft * min(1, h / .1)) for r, h, w in levels] + [np.repeat(lean(A([[0, .242, 0]])), n, 0)]
    mark = np.interp(np.arange(len(rows)), [0, 1, 2, 5, 10], [.55, .85, 1, 1, 1])
    white, cool = A(hex_rgb(CAP)) / 255, A(hex_rgb(CAP_COOL)) / 255

    def paint(p, m):
        deep = np.concatenate([np.clip(.5 - .5 * fold, 0, 1)**1.6 * k for k in (.9, .9, .75, .6, .45, .32, .22, .12, .05, 0, 0)])
        return (white + (cool - white) * deep[:, None]) * np.repeat(mark, n)[:, None]
    odile.add("head", CAP, sheet(rows, True, None, LEAN @ Y, SKULL_MID), "satin", paint)
    # The top button and its little gathers.
    odile.add("head", CAP, turn([(.026, -.004), (.027, .004), (.020, .011), (0, .013)], 14, LEAN, lean(A([0, .240, 0]))), "satin")
    # The elastic band.
    b = np.linspace(0, 2 * pi, 41)
    band = lean(np.c_[rx * 1.022 * np.cos(b), np.full(41, .006), rz * 1.022 * np.sin(b)])
    odile.add("head", CAP_COOL, loop(band, .0100, .0080, 4, LEAN @ Y), "satin")
    # Frills: one falls over her hair, one stands back over the cap.
    for waves, base, reach, drop, amp, turn_by in ((15, -.002, .038, -.026, .0125, .0), (16, .014, .046, .014, .0140, .7)):
        m = waves * 6
        c = np.arange(m) * 2 * pi / m
        w = np.sin(c * waves + .7 * np.sin(c * 4 + turn_by) + turn_by)
        w2 = np.cos(c * waves + .7 * np.sin(c * 4 + turn_by) + turn_by)
        more = 1 + .22 * np.sin(c * 5 + turn_by * 3)

        def line(t, side):
            out = 1.022 + (reach * t) / .2 + side * .0035 / .2
            h = base + drop * t**1.2 + amp * w * t**1.1 * more + side * .0052
            turn_ = c + .030 * w2 * t
            return lean(np.c_[rx * out * np.cos(turn_), h, rz * out * np.sin(turn_)])
        rows = [line(t, side) for t, side in FRILL]
        dip = np.clip(.5 - .5 * w, 0, 1)
        col = np.concatenate([(white + (cool - white) * (np.clip(dip * k + j, 0, 1))[:, None]) for k, j in ((.5, .5), (.6, .10), (.3, 0), (0, 0), (.3, .05), (.5, .2), (.5, .5))])
        pos, nor, idx = sheet(rows, True)
        # Faces out of its own thickness.
        mid = np.concatenate([line(t, 0) for t in (.0, .42, .92, .9, .92, .42, 0)])
        if ((pos - mid) * nor).sum() < 0:
            nor = -nor
        odile.add("head", CAP, (pos, nor, idx), "satin", lambda p, q, col=col: col)


# ---------------------------------------------------------------- what she carries

def whistle(part, at, rot, size=1.0):
    """Hangs from its ring at the origin: the mouthpiece down (-Y), the round chamber out to the front (-Z)."""
    def put(q):
        q = q if isinstance(q, list) else [q]
        return [(p @ rot.T * size + A(at), m @ rot.T, i) for p, m, i in q]
    side = spin(pi / 2)
    drum = [(.0205, -.0150), (.0225, -.0135), (.0225, .0135), (.0205, .0150), (.0150, .0150), (.0135, .0135), (0, .0135)]
    c = A([0, -.036, -.006])
    odile.add(part, STEEL, put(skin(blend(.004, keep(.002, limb([c + [-.03, 0, 0], c + [.03, 0, 0]], [.0225, .0225]), block(c, (.0140, .03, .03), .003)),
                                        block((0, -.062, .009), (.0125, .026, .0085), .004), block((0, -.024, .010), (.0120, .012, .007), .004)), (-.022, -.095, -.036), (.022, -.004, .026), .0036, 230)), "metal",
              lambda p, n: np.clip(.92 + .22 * (n @ (rot @ unit(A([.2, .8, -.6])))), .7, 1.2))
    for s in (-1, 1):
        odile.add(part, STEEL_DARK, put(turn([(.0150, -.0012), (.0150, .0014), (.0125, .0022), (0, .0010)], 14, spin(-s * pi / 2), c + [s * .0135, 0, 0])), "metal")
    odile.add(part, "#2B2A31", put(skin(block((0, -.0535, -.0005), (.0095, .0042, .0050), .0015), (-.014, -.064, -.010), (.014, -.044, .008), .0030, 50)), "satin")
    a = np.linspace(0, 2 * pi, 15)
    odile.add(part, STEEL, put(loop(np.c_[.0098 * np.cos(a), -.004 + .0098 * np.sin(a), np.zeros(15) + .004], .0026, sides=6, normal=Z)), "metal")


def cord(part, points, r=.0048, color=STRAP):
    p = smooth_path(A(points, float), 3)
    odile.add(part, color, sweep(p, r, r, 5, unit(p - A([0, p[:, 1].mean(), .02]))), "satin")


def whistles():
    part = "torso__Whistle"
    at = A([0, .934, -.187])
    whistle(part, at, pitch(.12), 1.12)
    for s in (-1, 1):
        cord(part, [at + [s * .003, .004, .003], (s * .026, .966, -.166), (s * .062, 1.018, -.120), (s * .090, 1.058, -.045), (s * .084, 1.082, .040), (0, 1.090, .096)])
    part = "head__WhistleUp"  # the same one, between her lips; shown while she blows
    at = A([0, 1.205, -.300])
    whistle(part, at, np.column_stack([X, -Z, Y]), 1.12)
    for s in (-1, 1):
        cord(part, [at + [s * .003, -.002, 0], (s * .012, 1.120, -.275), (s * .040, 1.045, -.215), (s * .080, 1.035, -.110), (s * .092, 1.060, -.030)])


def binoculars():
    part = "torso__Binoculars"
    mid = A([0, .716, -.232])
    d = unit(A([0, -.62, -.78]))
    for s in (-1, 1):
        aim = unit(d + [s * .05, 0, 0])
        y = -aim
        x = unit(np.cross(y, Z))
        x = x if x[0] > 0 else -x
        rot = np.column_stack([x, y, np.cross(x, y)])
        at = mid + A([s * .051, 0, 0])
        odile.add(part, BLACK, turn([(.0350, -.0660), (.0440, -.0700), (.0500, -.0665), (.0500, -.0440), (.0455, -.0400), (.0430, -.0100), (.0385, .0080), (.0380, .0270), (.0310, .0330),
                                     (.0265, .0360), (.0265, .0520), (.0310, .0555), (.0320, .0700), (.0290, .0745), (.0200, .0740), (.0180, .0700), (0, .0700)], 14, rot, at), "satin")
        odile.add(part, BLACK_LIT, turn([(.0502, -.0640), (.0520, -.0620), (.0520, -.0585), (.0502, -.0565)], 14, rot, at), "satin")
        odile.add(part, BLACK_LIT, turn([(.0318, .0590), (.0336, .0605), (.0336, .0645), (.0318, .0660)], 14, rot, at), "satin")
        odile.add(part, "#155F68", turn([(0, -.0610), (.0360, -.0610)], 14, rot, at), "gloss")
        lens = turn([(0, -.0705), (.0160, -.0697), (.0290, -.0672), (.0385, -.0630)], 14, rot, at)
        odile.add(part, "#2E9FA3", lens, "gloss", lambda p, n, at=at: np.clip(.88 + 9 * (p[:, 1] - at[1] + .045), .62, 1.4))
        for r, b, e, w in ((.0270, 1.75, 2.65, .0036), (.0190, 2.0, 2.4, .0022)):
            a = np.linspace(b, e, 6)
            g = np.c_[r * np.cos(a), np.full(6, -.0722), -r * np.sin(a) * (1 if (rot @ -Z)[1] > 0 else -1)]
            odile.add(part, "#DDF6F2", sweep(g @ rot.T + at, w * np.sin(np.linspace(.3, pi - .3, 6)), .001, 5, aim), "glow")
        for i in range(10):  # the grip
            a = i * 2 * pi / 10
            g = np.stack([[.0452 * cos(a), -.036, .0452 * sin(a)], [.0436 * cos(a), -.014, .0436 * sin(a)]])
            odile.add(part, BLACK_LIT, sweep(g @ rot.T + at, .0030, .0022, 4, unit((g @ rot.T)[:1] * 1.0)[0]), "satin")
        cord(part, [at + A([s * .034, .052, .040]), (s * .100, .800, -.186), (s * .104, .880, -.178), (s * .098, .960, -.142), (s * .100, 1.040, -.050), (s * .086, 1.074, .040), (0, 1.082, .100)], .0095, STRAP)
        odile.add(part, STEEL, skin(egg(at + A([s * .034, .046, .036]), (.0085, .0085, .0085)), at + A([s * .034, .046, .036]) - .015, at + A([s * .034, .046, .036]) + .015, .0050, 60), "metal")
    y = -d
    rot = np.column_stack([X, y, np.cross(X, y)])
    odile.add(part, BLACK, skin(blend(.006, block(mid + y * .012, (.040, .016, .012), .006, rot), block(mid - y * .030, (.030, .010, .010), .005, rot)), mid - .075, mid + .075, .0068, 170), "satin")
    a = np.arange(28) * 2 * pi / 28
    r = .0165 + .0016 * (np.arange(28) % 2)
    rows = [np.c_[r * k * np.cos(a), np.full(28, h), r * k * np.sin(a)] for h, k in ((.012, .7), (.014, 1), (.044, 1), (.048, .85), (.049, 0))]
    odile.add(part, BLACK_LIT, sheet(np.stack(rows) @ rot.T + mid + rot @ A([0, .010, -.004]), True, None, rot @ Y, mid + rot @ A([0, .035, 0])), "satin")


suit()
coat()
collar()
head()
hair()
cap()
whistles()
binoculars()
for s, side in SIDES:
    arm(s, side)
    leg(s, side)
odile.write()
