"""BIG LOUD the walking billboard, and Asterisk the goat, for Hullabaloo (slice 499).

    python tools/voxgen/cute499_loud_goat.py [loud] [goat] [-v]

BIG LOUD is drawn in the game's own clay units, tenths of a meter, looking along +Z as big_loud.gd
does, and sculpted at a fifth of his size. His parts are what the game moves: leg_0 to leg_5 (in
the order of its legs), face, the four panels and the sign, each board on its own middle.
Asterisk looks along -Z: body, head, eyes, eyes_shut, ear_l, ear_r, tail.
Neither has a word on it. Words are the game's.
"""
from robot494_kit import *

TEAL, TEAL_LOW, MAGENTA, MAGENTA_LOW, MUSTARD = "#22A79C", "#157068", "#E0307C", "#7E2456", "#F5B921"
CREAM, PLUM, SAGE, ORANGE, RUST, INK, MINT = "#FFE9C4", "#8E4A8C", "#8FB798", "#E8743B", "#B9502F", "#1A1226", "#7FF0E0"
GOLD, GOLD_LOW, GOLD_DARK, PAPER, BLUSH, BULB = "#F0B02C", "#C07F1C", "#3A1D22", "#FFF3D9", "#F0688C", "#FFE48A"
U = .02
BACK = yaw(pi)


def P(*q):
    return A(q, float) * U


class Tin(Robot):
    """A robot whose pieces go to whichever part is being made."""

    def __init__(self, name, joints, shade=(.50, .38, .42)):
        Person.__init__(self, name, joints, shade)
        self.part = "face"

    def frame(self, color, shape, finish="satin", tint=None):
        self.add(self.part, color, shape, finish, tint)

    def save(self, file, scale=1.0):
        """The joints grow with the model, so every part still turns on its own."""
        self.joints = {part: at * scale for part, at in self.joints.items()}
        super().save(file, scale)


def aged(seed=0.0, much=.10, low=None, high=1.0):
    """Old paint: cloudy, and dirtier toward `low`."""
    def f(p, n):
        q = p / U
        k = 1 - much * (.5 + .5 * np.sin(q[:, 0] * .61 + seed + 2 * np.sin(q[:, 1] * .37)) * np.sin(q[:, 1] * .53 + q[:, 2] * .8 + seed))
        if low is not None:
            k = k - .16 * np.clip((low + high - q[:, 1]) / high, 0, 1)
        return k
    return f


def slab(c, half, corner, soft):
    """A box with big round corners seen from the front, and a soft edge."""
    c, (w, h, d) = A(c, float), half

    def f(p):
        q = p - c
        x, y = np.abs(q[:, 0]) - w + corner, np.abs(q[:, 1]) - h + corner
        flat = np.hypot(x.clip(0), y.clip(0)) + np.maximum(x, y).clip(None, 0) - corner + soft
        z = np.abs(q[:, 2]) - d + soft
        return np.hypot(flat.clip(0), z.clip(0)) + np.maximum(flat, z).clip(None, 0) - soft
    return f


def front(solid, high):
    """Draw on a solid's +Z side; u is x and v is y, both from (0, high)."""
    f = Face.on(solid, (0, high, .55), BACK, start=.5)
    return Face(lambda u, v: f.find(-A(u, float), A(v, float)))


def flat(z):
    """A flat place to draw on, looking along +Z."""
    return Face(lambda u, v: (np.c_[u, v, np.full(len(u), float(z))], np.repeat(Z[None], len(u), 0)))


def boxed(w, h, r, steps=4):
    return poly([(-w, -h), (w, -h), (w, h), (-w, h)], r, steps)


def torn(outline, side, deep, teeth, seed):
    """Rips one side of an outline: `side` is the way out, `deep` how far in the rip goes."""
    rng = np.random.default_rng(seed)
    o = even(outline, len(outline))
    way = A(side, float)
    k = o @ way
    near = k > k.max() - deep
    bite = np.interp(np.arange(len(o)), np.linspace(0, len(o), teeth), rng.uniform(.0, 1.0, teeth))
    return o - np.outer(np.where(near, bite * (k - k.max() + deep), 0), way)


def star(r, points=5, inner=.46, turned=pi / 2):
    a = turned + np.arange(points * 2) * pi / points
    k = np.where(np.arange(points * 2) % 2 == 0, r, r * inner)
    return np.c_[k * np.cos(a), k * np.sin(a)]


def wave(x0, x1, y, high, thick, waves=2.0, n=22):
    x = np.linspace(x0, x1, n)
    w = high * np.sin(np.linspace(0, waves * 2 * pi, n))
    return np.vstack([np.c_[x, y - thick + w], np.c_[x, y + thick + w][::-1]])


def ribbon(face, path, half, lift):
    """A flat painted band along a path of (u, v)."""
    path = A(path, float)
    d = unit(np.gradient(path, axis=0))
    side = np.c_[-d[:, 1], d[:, 0]] * half
    rows = []
    for k, up in ((-1.06, -.001), (-1, lift), (1, lift), (1.06, -.001)):
        q = path + side * k
        p, n = face.at(q[:, 0], q[:, 1])
        rows.append(p + n * up)
    m = face.at(path[:, 0], path[:, 1])
    return sheet(rows, False, None, None, m[0].mean(0) - m[1].mean(0) * .5)


# ================================================================ BIG LOUD

LEG_X, LEG_Z = (-14.0, 0.0, 14.0), (-3.4, 4.0)
STAGES = ("checked", "measured", "powered", "verdict")
PANEL_AT = ((-8.6, 58.5), (8.6, 58.5), (-8.6, 49.0), (8.6, 49.0))
FILLS = (MUSTARD, ORANGE, MINT, SAGE)
MID, BOARD = 54.2, (19.6, 13.7)


def loud():
    joints = {f"leg_{i}": (0, 0, 0) for i in range(6)}
    joints |= {f"panel_{s}": P(x, y, 5.6) for s, (x, y) in zip(STAGES, PANEL_AT)}
    joints |= {"face": (0, 0, 0), "sign": P(0, 53, 5.6)}
    b = Tin("big_loud", joints)
    legs(b)
    b.part = "face"
    box(b), marquee(b), behind(b), head(b), horns(b), back_side(b)
    boards(b)
    b.save("big_loud", 5.0)


def legs(b):
    i = 0
    for x in LEG_X:
        for z in LEG_Z:
            b.part = f"leg_{i}"
            i += 1
            out = 1 if z > 0 else -1
            hip = P(x * .94, 33, z * .9)
            knee = P(x * 1.17, 18.6, z * (1.40 if x else 1.62))
            foot = P(x * 1.05, 0, z * 1.1 + .6)
            ankle = foot + P(0, 5.0, 0)
            old = aged(i, .10, 0, 22)
            b.frame(CREAM, sweep(np.linspace(hip, knee, 4), P(2.15, 2.0, 1.85, 1.8), sides=12, normal=Z), "satin", old)
            b.frame(CREAM, sweep(np.linspace(knee, ankle, 4), 1.6 * U, sides=12, normal=Z), "satin", old)
            down = unit(ankle - knee)
            a, c = knee + (ankle - knee) * .34, knee + (ankle - knee) * .74
            b.pipe([a, (a + c) / 2, c], 2.15 * U, TEAL, 12, 2, "satin")
            for q in (a, c):
                b.collar(q, down, 2.6 * U, .55 * U, GOLD, "metal", 14)
            b.collar(hip + (knee - hip) * .80, unit(knee - hip), 2.5 * U, .5 * U, GOLD, "metal", 14)
            b.frame(TEAL, sweep([hip + (knee - hip) * .28, hip + (knee - hip) * .62], 2.45 * U, sides=12, normal=Z), "satin", old)
            # A fat round knee with its bolt.
            wide = [(0, -2.2), (2.3, -2.1), (3.0, -1.5), (3.0, 1.5), (2.3, 2.1), (0, 2.2)]
            b.frame(MUSTARD, turn(A(wide) * U, 18, pitch(pi / 2 * out), knee), "satin", aged(i + 2, .10))
            for k in (-1, 1):
                b.stud(knee + P(0, 0, k * 2.15), Z * k, 1.2 * U, GOLD, 8)
            b.frame(GOLD, turn(A([(0, -1.3), (1.6, -1.1), (2.0, 0), (1.6, 1.1), (0, 1.5)]) * U, 14, at=ankle), "metal")
            # The foot is a big soft plunger, so he can tiptoe.
            dome = [(0, 0), (3.45, 0), (3.6, .5), (3.55, 1.5), (3.35, 1.7), (3.15, 2.5), (2.5, 3.6), (1.5, 4.4), (0, 4.7)]
            b.frame(CREAM, turn(A(dome) * U, 20, at=foot), "satin", aged(i, .06, 0, 5))
            b.frame(MUSTARD, turn(A([(3.3, .15), (3.75, .25), (3.8, 1.35), (3.3, 1.6)]) * U, 20, at=foot), "satin")
            for k in range(8):
                t = k * pi / 4 + .39
                b.stud(foot + P(3.78 * cos(t), .82, 3.78 * sin(t)), (cos(t), 0, sin(t)), .34 * U, GOLD_LOW, 5)


SHELL = slab(P(0, MID, 0), P(BOARD[0], BOARD[1], 4.3), 6.6 * U, 1.7 * U)
WELL = slab(P(0, MID, 5.2), P(17.4, 11.0, 2.9), 4.6 * U, .4 * U)


def box(b):
    """The tin box: soft corners, a sunk front, bands and patches."""
    b.frame(CREAM, skin(cut(.006, SHELL, WELL), P(-21, 39, -6), P(21, 69.5, 6), .6 * U, 1750), "satin", aged(1, .10, 40, 14))
    # Bolted bands over the top and down the sides.
    side = Face.on(SHELL, P(0, MID, 0), np.eye(3), .5)
    for x in (-10.5, 10.5):
        up = Face.on(SHELL, P(x, MID, 0), np.column_stack([X, Z, -Y]), .6)
        for v in (-2.6, .2, 3.0):
            p, n = up.at([0], [v * U])
            b.stud(p[0], n[0], .42 * U, GOLD_LOW, 6)
    for s in (-1, 1):
        face = Face.on(SHELL, P(0, MID, 0), np.column_stack([Z * s, Y, -X * s]), .6)
        plate_ = boxed(2.5 * U, 3.6 * U, .3 * U, 2)
        c = P(-.6 * s, 3.0 if s < 0 else -4.0)
        b.frame(RUST if s < 0 else SAGE, face.inlay(tilted(even(plate_, 28), c, .10 * s), .45 * U, .12, (0, .6)), "satin", aged(4, .2))
        for u, v in ((-1.9, -3), (1.9, -3), (1.9, 3), (-1.9, 3)):
            p, n = face.at([c[0] + u * U], [c[1] + v * U])
            b.stud(p[0] + n[0] * .42 * U, n[0], .36 * U, GOLD, 6)


def marquee(b):
    """The teal frame with its bulbs."""
    line = closed(even(boxed(18.55 * U, 12.55 * U, 6.0 * U, 8), 64)) + P(0, MID)
    b.frame(TEAL, loop(np.c_[line, np.full(len(line), 4.15 * U)], 1.75 * U, 1.35 * U, 10, Z), "satin", aged(3, .16))
    face = flat(5.42 * U)
    ring = even(boxed(18.55 * U, 12.55 * U, 6.0 * U, 8), 48) + P(0, MID)
    for i, (u, v) in enumerate(ring):
        if abs(u) < 13.6 * U and v < MID * U:
            continue  # his head is there
        if i % 2 == 0:
            q = A([u, v, 5.40 * U])
            b.frame(GOLD_LOW, turn(A([(1.25, -.3), (1.25, .1), (.95, .28)]) * U, 10, pitch(pi / 2), q), "metal")
            b.frame(BULB, turn(A([(.98, .1), (1.0, .5), (.72, 1.05), (0, 1.3)]) * U, 10, pitch(pi / 2), q), "glow",
                    lambda p, n: np.where((n[:, 2] > .8)[:, None], A([1, .97, .80]), A([1, .80, .36])))
        else:
            b.stud(A([u, v, 5.44 * U]), Z, .36 * U, GOLD, 6)
    b.chips(face, [(-17.6 * U, 58 * U, .42 * U), (18.3 * U, 50.2 * U, .5 * U), (6.0 * U, 66.1 * U, .4 * U), (-9.9 * U, 67.3 * U, .4 * U)], 4)
    # One patch riveted over the frame where a lorry once won.
    patch = tilted(even(boxed(2.7 * U, 2.0 * U, .3 * U, 2), 24), P(9.9, 66.2), -.08)
    b.frame(RUST, flat(5.5 * U).inlay(patch, .55 * U, .1, (0,)), "satin", aged(7, .2))
    for u, v in ((-2.1, -1.4), (2.1, -1.5), (2.1, 1.3), (-2.1, 1.4)):
        b.stud(P(9.9 + u, 66.2 + v, 6.05), Z, .34 * U, GOLD, 6)


def behind(b):
    """What the four panels hide: older boasts, a spring, and mends."""
    floor = flat(2.32 * U)
    b.frame(MAGENTA_LOW, floor.inlay(even(boxed(17.6 * U, 11.2 * U, 4.6 * U, 6), 48) + P(0, MID), .02 * U, .02, (0, .5, .9)), "satin", aged(2, .3))

    def poster(c, w, h, paper, tilt, side, seed, art):
        at = flat(2.6 * U)
        whole = even(boxed(w * U, h * U, .3 * U, 2), 60)
        b.frame(PAPER, at.inlay(tilted(torn(whole, side, 3.4 * U, 14, seed), P(*c), tilt), .20 * U, .05, (0, .6)), "cloth", aged(seed, .12))
        b.frame(paper, at.inlay(tilted(torn(whole * .955, side, 5.0 * U, 17, seed + 1), P(*c), tilt), .32 * U, .04, (0, .6)), "cloth", aged(seed, .12))
        for i, (color, shape) in enumerate(art):
            b.frame(color, at.inlay(tilted(A(shape) * U, P(*c), tilt), (.42 + .12 * i) * U, .06, (0,), base=0), "cloth")
        for u in (-1, 1):
            q = tilted(A([[u * (w - .9), h - .9]]) * U, P(*c), tilt)[0]
            b.stud(A([q[0], q[1], 2.95 * U]), Z, .42 * U, GOLD, 6)
    # A ringed planet that was never there either.
    planet = oval((0, .4), 2.5, 2.5, 22)
    ring = oval((0, .4), 4.7, 1.15, 26, .42)
    poster((-8.9, 58.8), 7.6, 4.6, TEAL, .05, (1, -.4), 3, [(MUSTARD, ring), (TEAL, oval((0, .4), 3.7, .55, 22, .42)), (MUSTARD, planet)])
    poster((8.8, 48.8), 7.4, 4.5, MAGENTA, -.06, (-1, -.2), 8, [(PAPER, star(3.7, 7, .5))])
    poster((-9.0, 48.7), 7.3, 4.3, MUSTARD, -.04, (.6, 1), 12, [(TEAL, wave(-5.6, 5.4, 1.5, .55, .62)), (TEAL, wave(-5.6, 5.4, -1.3, .55, .62))])
    # The hole with the spring in it.
    b.frame("#4A2140", floor.inlay(tilted(torn(even(boxed(7.4 * U, 4.6 * U, 1.5 * U, 3), 88), (1, 0), 3 * U, 13, 5), P(8.8, 58.6)), .10 * U, .03, (0, .6)), "satin")
    t = np.linspace(0, 1, 67)
    a = t * 11 * pi
    core = np.c_[4.2 + 1.55 * np.cos(a), 54.8 + 7.6 * t, 3.5 + 1.0 * np.sin(a)] * U
    b.frame(GOLD, sweep(core, .36 * U, sides=6, normal=X), "metal")
    for c, w, h, color, turned in (((10.2, 57.0), 3.0, 2.6, RUST, .16), ((13.2, 59.8), 2.5, 2.4, SAGE, -.14)):
        shape = put(plate(boxed(w * U, h * U, .4 * U, 2), .35 * U, .15 * U), P(*c, 3.3), spin(turned))
        b.frame(color, shape, "satin", aged(6, .2))
        for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            q = tilted(A([[u * (w - .6), v * (h - .6)]]), c, turned)[0]
            b.stud(P(*q, 3.65), Z, .32 * U, GOLD, 6)


HEAD = blend(1.6 * U, slab(P(0, 37.1, 1.2), P(13.6, 6.5, 6.5), 5.6 * U, 4.2 * U), slab(P(0, 36.6, 0), P(17.6, 5.4, 5.4), 4.6 * U, 4.2 * U))


def head(b):
    """The belly with the face on it. The horn is his mouth: he has never closed it."""
    b.frame(CREAM, skin(HEAD, P(-19, 29, -7), P(19, 45.5, 9), .55 * U, 2050), "satin", aged(5, .03, 30, 5))
    for s in (-1, 1):  # bolted straps where the head meets the belly
        p, _ = ring_on(HEAD, P(s * 14.9, 36.6, 0), spin(pi / 2), 41, .4)
        up = slope(HEAD, p, 3e-3)
        b.frame(MUSTARD, loop(p + up * .05 * U, 1.0 * U, .36 * U, 6, up), "satin", aged(3, .14))
        for k in range(2, 40, 5):
            b.stud(p[k] + up[k] * .36 * U, up[k], .34 * U, GOLD_LOW, 5)
        end = Face.on(HEAD, P(0, 36.6, 0), np.column_stack([Z * s, Y, -X * s]), .5)
        b.frame(GOLD, end.inlay(oval((0, 0), 2.7 * U, 1.6 * U, 18, 0, .7), .3 * U, .2, (0,)), "metal")
        b.frame(MINT, end.inlay(oval((0, 0), 2.1 * U, 1.05 * U, 18, 0, .7), .5 * U, .2, (0,)), "glow")
    f = front(HEAD, 0)
    for s in (-1, 1):
        c = P(s * 8.15, 37.1)
        eye = oval((0, 0), 3.75 * U, 4.05 * U, 28)
        b.frame(INK, f.inlay(eye * 1.12 + c, .16 * U, .12, (0, .6)), "satin")
        b.frame("#FFFDF4", f.inlay(eye + c, .30 * U, .08, (0, .6), bulge=.25 * U), "satin")
        look = c + P(-s * .55 + .35, -.75)
        b.frame(INK, f.inlay(oval(look, 2.0 * U, 2.35 * U, 20), .62 * U, .12, (0,)), "gloss")
        b.frame("#FFFFFF", f.inlay(oval(look + P(.7, .75), .62 * U, .7 * U, 10), .80 * U, .2, (0,)), "glow")
        # A heavy painted lid: he is very pleased with himself.
        slant = -.16 * s
        lid = [q for q in eye if q[1] > .85 * U]
        lid = A(sorted(lid, key=lambda q: q[0]))
        low = np.c_[np.linspace(lid[-1, 0], lid[0, 0], 9), np.full(9, .75 * U)]
        cap = np.vstack([lid * 1.07, low * [1.07, 1]])
        cap[:, 1] += cap[:, 0] * slant * .55
        b.frame(TEAL, f.inlay(cap + c, .86 * U, .10, (0, .55)), "satin")
        edge = low * [1.12, 1]
        edge[:, 1] += edge[:, 0] * slant * .55
        b.frame(INK, f.line(edge + c, .36 * U, .80 * U, 6, .24 * U), "satin")
        t = np.linspace(-1, 1, 11)
        brow_ = np.c_[t * 3.9, 4.75 - .7 * t**2 + (.9 if s > 0 else .1) + t * -.55 * s] * U
        b.frame(INK, f.line(brow_ + c, (.95 - .45 * t * t) * U, .25 * U, 7, .5 * U), "satin")
        for k in range(4):
            q = P(s * 10.6 + (k - 1.5) * 1.05, 33.0)
            b.frame(BLUSH, f.line([q + P(-.42, -.8), q, q + P(.42, .8)], .30 * U, .04 * U, 5, .13 * U), "cloth")
        # The corners of a smile, either side of the horn.
        t = np.linspace(0, 1, 7)
        b.frame(INK, f.line(np.c_[s * (4.2 + 1.8 * t), 32.6 + 2.0 * t**1.8] * U, (.34 * (1 - .5 * t)) * U, .05 * U, 5, .16 * U), "satin")
    mouth(b)


def mouth(b):
    """The talking horn: its lip is the meter's 1 m mark, a meter in front of his middle."""
    way, at = pitch(pi / 2) @ np.diag([1, 1, .86]), P(0, 35.4, 0)
    out = [(2.0, 6.2), (2.05, 7.2), (2.35, 8.0), (3.0, 8.8), (3.9, 9.45), (4.5, 9.7)]
    ins = [(4.5, 9.7), (3.7, 9.2), (2.8, 8.6), (2.2, 8.2), (1.5, 8.0), (0, 7.9)]
    b.frame(GOLD, turn(A(out) * U, 24, way, at), "metal")
    b.frame(GOLD_DARK, turn(A(ins) * U, 24, way, at), "satin", lambda p, n: .55 + .9 * np.clip((p[:, 2] / U - 7.4) / 2.3, 0, 1))
    t = np.linspace(0, 2 * pi, 29)
    b.frame(GOLD, loop(np.c_[4.55 * np.cos(t), 35.4 + 4.55 * .86 * np.sin(t), np.full(29, 9.55)] * U, .5 * U, .45 * U, 8, Z), "metal")


def bell(b, at, axis, size, straps=True):
    """A brass horn on the roof, dark inside, with a riveted strap."""
    y = unit(A(axis, float))
    x = unit(np.cross(y, Z))
    rot = np.column_stack([x, y, np.cross(x, y)])
    k = size * U
    out = [(1.45, 0), (1.55, 1.6), (1.8, 3.4), (2.4, 5.4), (3.5, 7.5), (4.8, 9.1), (5.5, 9.7)]
    ins = [(5.5, 9.7), (4.6, 8.8), (3.2, 7.0), (2.1, 5.0), (1.4, 3.4), (0, 3.1)]
    b.frame(GOLD, turn(A(out) * k, 24, rot, at), "metal", lambda p, n: 1 - .10 * np.clip(-n[:, 1], 0, 1))
    b.frame(GOLD_LOW, turn(A(ins) * k, 24, rot, at), "satin", lambda p, n: .16 + .80 * np.clip(((p - at) @ y / k - 3.6) / 6, 0, 1)**1.3)
    t = np.linspace(0, 2 * pi, 29)
    ring = np.outer(np.cos(t), x) + np.outer(np.sin(t), rot[:, 2])
    b.frame(GOLD, loop(at + y * 9.7 * k + ring * 5.45 * k, .52 * k, .52 * k, 8, y), "metal")
    if straps:
        b.frame(MUSTARD, turn(A([(1.7, 1.5), (2.25, 1.6), (2.4, 3.0), (1.8, 3.2)]) * k, 18, rot, at), "satin")
        for i in range(8):
            q = rot @ A([cos(i * pi / 4), 0, sin(i * pi / 4)])
            b.stud(at + y * 2.3 * k + q * 2.32 * k, q, .32 * k, GOLD_LOW, 5)


def horns(b):
    top = MID + BOARD[1] - .1
    b.frame(SAGE, turn(A([(5.0, -.6), (4.9, .5), (4.1, 1.7), (2.6, 2.5), (0, 2.8)]) * U, 22, np.diag([1, 1, .82]), P(0, top, 0)), "satin", aged(2, .16))
    b.frame(GOLD, turn(A([(5.0, -.5), (5.4, -.3), (5.3, .5), (4.7, .7)]) * U, 22, np.diag([1, 1, .82]), P(0, top, 0)), "metal")
    for i in range(7):
        t = i * 2 * pi / 7 + .25
        b.stud(P(4.25 * cos(t), top + 1.5, 3.5 * sin(t)), (cos(t), .8, sin(t)), .38 * U, GOLD, 6)
    bell(b, P(0, top + 1.7, -1.6), (0, .84, .56), .94)
    for s in (-1, 1):
        at = P(s * 11.3, top + .4, -1.4)
        b.frame(MUSTARD, turn(A([(2.9, -1.2), (2.7, .4), (1.6, 1.3), (0, 1.5)]) * U, 16, at=at), "satin", aged(8, .1))
        b.frame(GOLD, turn(A([(0, -1.5), (1.5, -1.5), (1.7, -1.1), (1.7, 1.1), (1.5, 1.5), (0, 1.5)]) * U, 14, pitch(pi / 2), at + P(0, 2.0, 0)), "metal")
        b.stud(at + P(0, 2.0, 1.5), Z, .7 * U, GOLD_LOW, 6)
        bell(b, at + P(s * .5, 2.2, 0), (s * .74, .56 if s < 0 else .46, .42), .74)


def back_side(b):
    """The back is all honest mending."""
    face = Face.on(SHELL, P(0, MID, 0), np.eye(3), .5)
    line = closed(even(boxed(17.0 * U, 11.0 * U, 5.0 * U, 6), 56))
    b.frame(TEAL, face.line(line, .62 * U, .05 * U, 6, .4 * U), "satin", aged(3, .1))
    for x in (-9.5, 9.5):
        b.frame(TEAL, face.line([(x * U, v * U) for v in np.linspace(-10.6, 10.6, 9)], .9 * U, .05 * U, 6, .38 * U), "satin", aged(1, .1))
        for v in np.linspace(-9, 9, 6):
            p, n = face.at([x * U], [v * U])
            b.stud(p[0] + n[0] * .36 * U, n[0], .38 * U, GOLD, 6)
    b.frame(MUSTARD, face.inlay(even(boxed(6.6 * U, 5.2 * U, 1.2 * U, 4), 40) + P(0, 2.6), .5 * U, .07, (0, .5, .8)), "satin", aged(9, .14))
    for v in np.linspace(5.6, 1.0, 5):
        b.frame(GOLD_DARK, face.inlay(oval(P(0, v), 4.6 * U, .42 * U, 18, 0, .6), .62 * U, .2, (0,)), "satin")
    for u, v in ((-5.6, -1.6), (5.6, -1.6), (5.6, 6.8), (-5.6, 6.8)):
        p, n = face.at([u * U], [v * U])
        b.stud(p[0] + n[0] * .5 * U, n[0], .42 * U, GOLD, 6)
    b.frame(RUST, face.inlay(tilted(even(boxed(2.6 * U, 3.0 * U, .3 * U, 2), 24), P(13.4, -5.4), .13), .4 * U, .1, (0,)), "satin", aged(4, .2))
    b.frame(SAGE, face.inlay(tilted(even(boxed(2.9 * U, 2.2 * U, .3 * U, 2), 24), P(-13.6, 6.0), -.1), .4 * U, .1, (0,)), "satin", aged(5, .2))
    # A sticking plaster made of tin, and the key somebody winds him with.
    hub = P(0, MID - 7.2, -4.3)
    b.collar(hub + P(0, 0, -.6), -Z, 1.5 * U, .9 * U, GOLD, "metal", 14)
    b.frame(GOLD_LOW, sweep([hub, hub + P(0, 0, -2.2)], .6 * U, sides=8, normal=Y), "metal")
    for s in (-1, 1):
        t = np.linspace(0, 2 * pi, 21)
        b.frame(GOLD, loop(hub + np.c_[s * 1.9 + 1.7 * np.cos(t), 1.35 * np.sin(t), np.full(21, -2.2)] * U, .45 * U, .4 * U, 6, Z), "metal")


def boards(b):
    """The four boasts, and the honest sign. The middle of each is left for the game's words."""
    for i, stage in enumerate(STAGES):
        b.part = f"panel_{stage}"
        board(b, PANEL_AT[i], 8.2, 4.4, FILLS[i], i + 1)
    b.part = "sign"
    board(b, (0, 53.0), 15.5, 7.5, "#FFFDF4", 6, True)


def board(b, c, w, h, fill, seed, grand=False):
    at = P(*c, 5.6)
    dark = "#" + "".join(f"{int(v * .72):02x}" for v in hex_rgb(fill))
    tin = plate(even(boxed(w * U, h * U, (1.0 if not grand else 1.8) * U, 4), 40), .85 * U, .4 * U)
    b.frame(MUSTARD if grand else dark, put(tin, at), "satin", aged(seed, .12))
    face = flat((5.6 + .85) * U)
    whole = even(boxed((w - .45) * U, (h - .45) * U, .7 * U, 3), 60)
    corner = [(1, -1), (-1, -1), (1, 1), (-1, 1), (0, 0), (1, -1)][seed % 6]
    if grand:
        b.frame(fill, face.inlay(even(boxed((w - 1.0) * U, (h - 1.0) * U, 1.2 * U, 4), 56) + P(*c), .22 * U, .03, (0, .5, .9)), "cloth")
        line = closed(even(boxed((w - 1.7) * U, (h - 1.7) * U, 1.0 * U, 4), 56)) + P(*c)
        b.frame(TEAL, face.line(line, .16 * U, .22 * U, 4, .05 * U), "cloth")
    else:
        way = unit(A(corner, float))
        b.frame(PAPER, face.inlay(torn(whole, way, 2.6 * U, 19, seed) + P(*c), .10 * U, .03, (0, .7)), "cloth")
        b.frame(fill, face.inlay(torn(whole, way, 3.7 * U, 23, seed + 9) + P(*c), .24 * U, .02, (0, .7)), "cloth", aged(seed, .07))
    for u in (-1, 1):
        for v in (-1, 1):
            b.stud(P(c[0] + u * (w - .75), c[1] + v * (h - .75), 5.6 + .95), Z, (.40 if not grand else .6) * U, GOLD, 7)
        if not grand:  # two wire hooks hold each one, not very well
            t = np.linspace(-.5, pi + .5, 9)
            hook = np.c_[c[0] + u * 5.4 + .75 * np.cos(t), c[1] + h - .1 + 1.0 * np.sin(t), np.full(9, 6.0)] * U
            b.frame(PLUM, sweep(hook, .27 * U, sides=6, normal=Z), "satin")


# ================================================================ Asterisk

COAT, COAT_LOW, BROWN, BROWN_LOW, HOOF, STAR = "#FFF1D2", "#F3D9AE", "#A5583A", "#7C3C2B", "#4A2A2C", "#EE9A55"


def goat():
    joints = {"body": (0, 0, 0), "head": (0, .86, -.24), "ear_l": (-.17, 1.19, -.38), "ear_r": (.17, 1.19, -.38), "tail": (0, .74, .43)}
    g = Tin("asterisk", joints, (.56, .42, .42))
    g.part = "body"
    goat_body(g)
    g.part = "head"
    goat_head(g)
    goat_ears(g)
    goat_tail(g)
    g.save("asterisk", 1.55)


BARREL = blend(.10, egg((0, .60, .10), (.225, .205, .36)), egg((0, .66, -.15), (.215, .225, .20)), egg((0, .63, .30), (.225, .215, .19)),
               limb([(0, .74, -.16), (0, .92, -.25)], [.165, .135]))


def woolly(p, n):
    """Cream above, warmer below, with a combed look."""
    a, b = A(hex_rgb(COAT)) / 255, A(hex_rgb(COAT_LOW)) / 255
    k = np.clip((.62 - p[:, 1]) / .30, 0, 1) * .75 + .10 * np.sin(p[:, 1] * 55 + p[:, 2] * 40 + 3 * np.sin(p[:, 2] * 21))
    k = k.clip(0, 1)[:, None]
    return a * (1 - k) + b * k


def tuft(g, points, size, flat_=.62, normal=-Z, groove=.10, sides=6, root=.8, part=None):
    g.add(part or g.part, COAT, lock(points, size, flat_, 2, sides, normal, root, .16, .42, groove), "cloth", woolly)


def goat_body(g):
    # Fleece: low round lumps melted into the barrel, bigger toward the bottom.
    rng = np.random.default_rng(11)
    lumps = []
    for k in range(95):
        t, v = k * 2.39996, (k + .5) / 95
        d = A([cos(t) * (1 - (2 * v - 1)**2)**.5, 1 - 2 * v, sin(t) * (1 - (2 * v - 1)**2)**.5])
        q = A([0, .62, .09]) + d * A([.21, .19, .42])
        if d[1] > -.75 and not (abs(q[0]) > .15 and .46 < q[1] < .82 and -.04 < q[2] < .33):
            lumps.append(ball(q, .062 + .016 * rng.random()))
    solid = blend(.045, BARREL, *lumps)
    g.frame(COAT, skin(solid, (-.36, .30, -.52), (.36, 1.10, .64), .0135, 2300), "cloth", woolly)
    side = {s: Face.on(solid, (0, .63, .145), np.column_stack([Z * s, Y, -X * s]), .45) for s in (-1, 1)}
    # The mark he is named for, on both flanks, with a ragged furry edge.
    for s in (-1, 1):
        o = even(star(.158, 5, .50, pi / 2 + .12), 60)
        o = o * (1 + .055 * np.sin(np.arange(60) * 2 * pi * 20 / 60))[:, None]
        g.frame(BROWN, side[s].inlay(o * 1.07, .0045, .06, (0, .4, .75)), "cloth")
        g.frame(STAR, side[s].inlay(o, .0100, .06, (0, .4, .75)), "cloth", lambda p, n: 1 - .10 * (np.sin(p[:, 1] * 160 + p[:, 2] * 60) > .5))
        for u, v in ((-.02, .05), (.045, .0), (-.05, -.01), (.0, -.045)):
            g.frame(BROWN, side[s].line([(u, v + .012), (u + .003, v - .010)], .0028, .0105, 4, .0014), "cloth")
    # The hem of his coat: two rows of fat locks all round.
    for row, (y, n, long, size, k) in enumerate(((.475, 15, .165, .062, .93), (.56, 13, .15, .056, 1.0))):
        for i in range(n):
            t = (i + .5 * row) / n * 2 * pi
            if row == 1 and abs(cos(t)) > .60:
                continue  # leaves the stars clear
            d = A([cos(t), 0, sin(t)])
            p, _ = ring_on(solid, (0, y, .08), n=2, start=t, end=t + .01, reach=.55)
            q = p[0] * A([1, 1, 1]) - d * .030
            wob = .02 * sin(i * 2.7 + row)
            tuft(g, [q + Y * .05, q + d * .030 - Y * long * .35, q + d * .012 - Y * long * .75 + Z * wob, q - d * .012 - Y * long + Z * wob * 2], size, .62, d)
    # And a few combed over his back and shoulders.
    top = Face.on(solid, (0, .70, .10), np.column_stack([X, Z, -Y]), .4)
    for x, z in ((-.10, -.02), (.10, .0), (-.12, .13), (.12, .15), (0, .07), (-.11, .29), (.11, .31), (0, .24), (0, .40)):
        p, n = top.at([x], [z])
        out = unit(A([x * 5, 0, .5]))
        tuft(g, [p[0] - n[0] * .03 - out * .03, p[0] + n[0] * .012, p[0] + out * .06 + n[0] * .002 - Y * abs(x) * .25, p[0] + out * .11 - Y * (.03 + abs(x) * .5)], .052, .55, n[0])
    # The chest: a bib of wool under the bell.
    for i, (x, y, s) in enumerate(((-.12, .66, .050), (.12, .66, .050), (-.06, .60, .056), (.06, .60, .056), (0, .53, .056), (-.13, .54, .052), (.13, .54, .052))):
        p, n = Face.on(solid, (0, 0, -.6), np.eye(3), .4).at([x], [y])
        tuft(g, [p[0] - n[0] * .03 + Y * .03, p[0] + n[0] * .012 - Y * .03, p[0] + n[0] * .010 - Y * .09, p[0] - Y * .135], s, .6, n[0])
    # Legs: woolly cuffs, brown shins, cloven hooves.
    for x in (-.128, .128):
        for z in (-.185, .335):
            g.frame(BROWN, sweep([(x, .46, z), (x, .34, z), (x * 1.03, .20, z + .004), (x * 1.04, .09, z)], A([.082, .074, .062, .066]), sides=14, normal=Z), "cloth",
                    lambda p, n: 1 - .16 * np.clip((.24 - p[:, 1]) / .15, 0, 1))
            c = A([x * 1.04, 0, z - .012])
            hoof = blend(.004, *[keep(.012, egg(c + A([s * .034, .012, 0]), (.047, .125, .078)), lambda p: p[:, 1] - .105, lambda p: .0 - p[:, 1]) for s in (-1, 1)])
            hoof = cut(.006, hoof, block(c + A([0, .02, -.085]), (.0085, .062, .050), .006))
            g.frame(HOOF, skin(hoof, c + A([-.10, -.02, -.11]), c + A([.10, .13, .11]), .0095, 280), "satin", lambda p, n: .85 + .5 * np.clip(p[:, 1] / .1, 0, 1))
            g.frame(BROWN_LOW, loop(np.c_[c[0] + .066 * np.cos(np.linspace(0, 2 * pi, 17)), np.full(17, .112), z + .066 * np.sin(np.linspace(0, 2 * pi, 17))], .012, .012, 6, Y), "cloth")
            for i in range(6):
                t = i * 2 * pi / 6 + .3
                d = A([cos(t), 0, sin(t)])
                q = A([x, .44, z]) + d * .052
                tuft(g, [q + Y * .06, q + d * .030 - Y * .03, q + d * .030 - Y * .10, q + d * .010 - Y * .155], .044, .7, d)
    # A magenta collar with a big gold bell.
    rot = pitch(-.42)
    p, _ = ring_on(BARREL, (0, .855, -.225), rot, 41, .35)
    up = slope(BARREL, p, 3e-3)
    g.frame(MAGENTA, loop(p + up * .016, .034, .018, 8, up), "satin")
    for k in range(0, 40, 4):
        g.stud(p[k] + up[k] * .032, up[k], .0085, GOLD, 6)
    low = p[np.argmin(p[:, 2])]
    c = low + A([0, -.082, -.052])
    g.frame(GOLD, turn([(0, -.066), (.030, -.058), (.055, -.032), (.065, -.004), (.071, -.003), (.071, .006), (.065, .008), (.055, .034), (.030, .058), (0, .066)], 20, at=c), "metal")
    ball_ = Face.on(ball(c, .065), c, np.eye(3), .3)
    g.frame(GOLD_DARK, ball_.inlay(oval((0, -.022), .015, .015, 12), .002, .2, (0,)), "satin")
    g.frame(GOLD_DARK, ball_.line([(0, -.026), (0, -.045), (0, -.058)], .0045, .001, 5, .002), "satin")
    t = np.linspace(0, 2 * pi, 15)
    g.frame(GOLD, loop(c + A([0, .074, 0]) + np.c_[np.zeros(15), .022 * np.sin(t), .022 * np.cos(t)], .008, sides=6, normal=X), "metal")


SKULL = blend(.075, egg((0, 1.155, -.37), (.198, .185, .185)), egg((0, 1.055, -.515), (.168, .120, .135)), egg((0, 1.03, -.40), (.145, .115, .14)),
              limb([(0, .90, -.235), (0, 1.03, -.32)], [.125, .13]))


def goat_head(g):
    g.frame(COAT, skin(SKULL, (-.25, .74, -.70), (.25, 1.38, -.06), .0120, 1750), "cloth", lambda p, n: 1 - .03 * np.sin(p[:, 1] * 60) * np.sin(p[:, 0] * 50))
    f = Face.on(SKULL, (0, 0, -.5), np.eye(3), .4)
    for s in (-1, 1):
        # Eyes that have read the terms and conditions.
        c = A([s * .092, 1.168])
        t = np.linspace(pi, 2 * pi, 17)
        half = np.vstack([np.c_[.068 * np.cos(t), .066 * np.sin(t)], np.c_[np.linspace(.060, -.060, 7), np.full(7, .014)]])
        half[:, 1] += half[:, 0] * -.24 * s
        g.add("eyes", INK, f.inlay(half * 1.16 + c, .003, .12, (0, .6)), "eye")
        g.add("eyes", "#FFFDF6", f.inlay(half + c, .0065, .08, (0, .6), bulge=.004), "eye")
        look = c + A([-.018, -.012])
        o = oval((0, 0), .030, .034, 18)
        o[:, 1] = o[:, 1].clip(None, .020)
        g.add("eyes", INK, f.inlay(o + look, .0115, .14, (0,)), "gloss")
        g.add("eyes", "#FFFFFF", f.inlay(oval(look + A([.010, .004]), .0085, .0085, 9), .0135, .2, (0,)), "glow")
        lid = np.c_[np.linspace(-.082, .082, 9), .017 + np.linspace(-.082, .082, 9) * -.24 * s]
        g.add("eyes", BROWN_LOW, f.line(lid + c, .0085, .0105, 6, .006), "cloth")
        a = np.linspace(pi + .25, 2 * pi - .25, 11)
        g.add("eyes_shut", INK, f.line(np.c_[c[0] + .066 * np.cos(a), c[1] + .020 + .045 * np.sin(a)], .0085, .003, 6, .005), "cloth")
        t = np.linspace(-1, 1, 9)
        up = .062 if s > 0 else .044
        g.frame("#5A2E28", f.line(np.c_[c[0] + t * .080, c[1] + up - t * s * .034 - .016 * t * t], .0165 * (1 - .35 * t * t), .006, 7, .010), "cloth")
        for k in range(4):
            q = A([s * .138 + (k - 1.5) * .0165, 1.062])
            g.frame(BLUSH, f.line([q + A([-.007, -.016]), q, q + A([.007, .016])], .0046, .0010, 5, .0022), "cloth")
        g.frame(BROWN_LOW, f.inlay(oval((s * .036, 1.085), .0165, .0105, 12, -.5 * s), .003, .2, (0,)), "satin")
    g.frame("#F2A98F", f.inlay(oval((0, 1.092), .058, .032, 20, 0, .85), .0022, .3, (0, .5)), "cloth")
    t = np.linspace(-1, 1, 15)
    g.frame(INK, f.line(np.c_[.004 + .105 * t, 1.004 + .014 * t + .024 * t**2], .0062 * (1.15 - .35 * t * t), .001, 6, .004), "cloth")
    g.frame(INK, f.line([(.100, 1.030), (.114, 1.040), (.118, 1.054)], .0055, .001, 5, .003), "cloth")
    # Horns: ribbed gold, swept back.
    for s in (-1, 1):
        path = smooth_path(A([(s * .080, 1.29, -.36), (s * .100, 1.425, -.325), (s * .125, 1.500, -.205), (s * .150, 1.485, -.065), (s * .168, 1.39, .010), (s * .172, 1.315, .000)]), 6)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
        q = np.linspace(0, far[-1], 29)
        path = np.c_[tuple(np.interp(q, far, path[:, i]) for i in range(3))]
        k = np.linspace(0, 1, 29)
        r = .060 * (1 - k**2.2 * .86) * np.where(np.arange(29) % 4 == 3, .80, 1.0)
        g.frame(GOLD, sweep(path, r, sides=11, normal=X), "satin", lambda p, n: 1 - .10 * np.clip(-n[:, 1], 0, 1))
        for i in range(6):
            a = i * 2 * pi / 6
            d = A([cos(a), 0, sin(a)])
            q = A([s * .080, 1.315, -.36]) + d * .040
            tuft(g, [q + Y * .02 - d * .02, q + d * .024 + Y * .01, q + d * .040 - Y * .030], .030, .7, unit(d + Y))
    # A quiff, cheeks and a beard.
    for x, y, long, lean in ((0, 1.335, .115, 0), (-.045, 1.325, .10, -.05), (.045, 1.325, .10, .05), (-.020, 1.345, .085, -.075), (.022, 1.345, .085, .075)):
        q = A([x, y, -.40])
        tuft(g, [q - Y * .04, q + A([lean * .4, .035, -.035]), q + A([lean, .035, -.085]), q + A([lean * 1.5, -.012, -.120])], .038, .75, unit(A([lean, 1, -.6])), root=.9)
    for x, z, long, size in ((0, -.565, .190, .050), (-.045, -.545, .155, .044), (.045, -.545, .155, .044), (-.075, -.50, .115, .040), (.075, -.50, .115, .040), (0, -.50, .16, .048)):
        q = A([x, .965, z])
        tuft(g, [q + Y * .02, q + A([0, -long * .35, -.020]), q + A([-x * .2, -long * .75, -.012]), q + A([-x * .3, -long, .012])], size, .75, unit(A([x * 4, 0, -1])))
    for s in (-1, 1):
        for i, (y, z) in enumerate(((1.06, -.36), (.99, -.36), (.93, -.31))):
            q = A([s * .15, y, z])
            tuft(g, [q + A([-s * .02, .03, 0]), q + A([s * .022, -.02, .02]), q + A([s * .016, -.075, .055])], .042, .65, A([s, 0, 0]))
    poster(g)


def poster(g):
    """Somebody's advertisement. He has opinions about it."""
    a0, right, down = A([.052, 1.012, -.655]), unit(A([.80, -.10, .60])), unit(A([.05, -1, -.12]))
    out = unit(np.cross(right, down))
    out = out if out[2] < 0 else -out

    def at(u, v):
        u, v = A(u, float), A(v, float)
        bend = -.55 * (u - .02)**2 + .020 * np.sin(v * 16 + 1.0) * np.clip(v * 5, 0, 1) - .10 * np.clip(v - .22, 0, 1)
        return a0 + np.outer(u, right) + np.outer(v, down) + np.outer(bend, out)

    def face_at(u, v):
        p, e = at(u, v), 1e-3
        n = unit(np.cross(at(u + e, v) - at(u - e, v), at(u, v + e) - at(u, v - e)))
        return p, n * np.sign(n @ out)[:, None]
    face = Face(face_at)
    w, h = .135, .175
    whole = even(poly([(-w, -h), (w, -h), (w, h), (-w, h)], .006, 2), 64)
    whole = torn(whole, unit(A([.5, -1])), .09, 17, 6)  # v grows downward: the bite is at the top
    whole = tilted(whole, (.035, .150), .16)
    g.frame(PAPER, face.inlay(whole, .0030, .04, (0, .35, .7, .9), sink=0), "cloth")
    back = Face(lambda u, v: (face_at(u, v)[0], -face_at(u, v)[1]))
    g.frame(PAPER, back.inlay(whole, .0030, .04, (0, .35, .7, .9), sink=0), "cloth", lambda p, n: np.full(len(p), .82))

    def art(color, shape, lift):
        g.frame(color, face.inlay(tilted(A(shape), (.035, .150), .16), lift, .05, (0, .5)), "cloth")
    art(TEAL, even(boxed(.118, .078, .004, 2), 40) + A([0, -.045]) * 1, .0042)
    art(MUSTARD, oval((.012, -.042), .080, .020, 24, -.35), .0054)
    art(TEAL, oval((.012, -.042), .064, .010, 22, -.35), .0062)
    art(MUSTARD, oval((.012, -.042), .043, .043, 20), .0070)
    art(MAGENTA, even(boxed(.056, .058, .004, 2), 28) + A([-.062, .100]), .0042)
    art(PAPER, star(.046, 7, .5) + A([-.062, .100]), .0054)
    art(MUSTARD, even(boxed(.054, .058, .004, 2), 28) + A([.062, .100]), .0042)
    for y in (.075, .118):
        art(TEAL, wave(.014, .110, y, .008, .010, 1.5, 14), .0054)


def goat_ears(g):
    for s, part in ((-1, "ear_l"), (1, "ear_r")):
        path = [(s * .165, 1.20, -.36), (s * .235, 1.195, -.37), (s * .285, 1.09, -.385), (s * .290, .965, -.39)]
        ear = limb(path, [.036, .062, .088, .058], (unit(A([s, .25, 0])), .42))
        g.add(part, BROWN, skin(ear, (min(s * .10, s * .42), .85, -.52), (max(s * .10, s * .42), 1.32, -.24), .0115, 480), "cloth",
              lambda p, n: 1.04 - .22 * np.clip((1.12 - p[:, 1]) / .2, 0, 1) - .05 * np.sin(p[:, 2] * 190 + p[:, 1] * 30))


def goat_tail(g):
    g.part = "tail"
    for x, up, back, size in ((0, .25, .085, .068), (-.05, .20, .07, .056), (.05, .20, .07, .056), (-.03, .16, .13, .058), (.03, .16, .13, .058), (0, .10, .14, .056)):
        q = A([0, .735, .435])
        tuft(g, [q, q + A([x * .6, up * .30, back * .75]), q + A([x * 1.3, up * .70, back * 1.15]), q + A([x * 2.0, up * 1.08, back * .95])], size * 1.3, .8, unit(A([x * 3, .2, 1])))


if __name__ == "__main__":
    what = [a for a in sys.argv[1:] if not a.startswith("-")] or ["loud", "goat"]
    if "loud" in what:
        loud()
    if "goat" in what:
        goat()
