"""What the five Groundfall people share: work boots, patched trousers, pockets, straps and hair.

Everything here sits on cast_sculpt.py; the people themselves are in cast466_<name>.py.
"""
from cast_sculpt import *

STEEL, STEEL_DARK, STUD = "#8F969C", "#5E656C", "#A9AEB0"
BOOT, BOOT_SOLE, BOOT_WELT, BOOT_LACE = "#7A5A40", "#3F2F27", "#9C7850", "#C2A074"
SCUFF = "#A9845C"


def rgb(color):
    return A(hex_rgb(color), float) / 255


def lean(a, b):
    """The turn that carries the way `a` onto the way `b`, the short way round."""
    a, b = unit(A(a, float)), unit(A(b, float))
    v, c = np.cross(a, b), a @ b
    k = A([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def dyed(color, *spots):
    """A tint: `color`, with soft spots of others: (middle, radii, color, strength, hardness)."""
    def tint(p, n):
        c = np.repeat(rgb(color)[None], len(p), 0)
        for at, radii, other, much, hard in spots:
            d = np.linalg.norm((p - A(at)) / A(radii), axis=1)
            c = c + (rgb(other) - c) * (much * np.exp(-d**hard))[:, None]
        return c
    return tint


def form(rows, power=2.3, waves=()):
    """A body turned out of level slices: (height, half width, front, back) from the bottom up."""
    r = smooth_path(A([row[:3] for row in rows], float), 5)
    b = smooth_path(A([(row[0], row[3], 0) for row in rows], float), 5)

    def f(p):
        y = p[:, 1]
        w, front, back = (np.interp(y, r[:, 0], r[:, 1]), np.interp(y, r[:, 0], r[:, 2]), np.interp(y, b[:, 0], b[:, 1]))
        d = np.where(p[:, 2] < 0, front, back)
        a = np.arctan2(p[:, 2] / d, p[:, 0] / w)
        k = np.ones(len(p))
        t = ((y - rows[0][0]) / (rows[-1][0] - rows[0][0])).clip(0, 1)
        for many, start, high in waves:
            k = k + high * (1 - t)**2 * np.sin(a * many + start)
        q = (np.abs(p[:, 0] / (w * k))**power + np.abs(p[:, 2] / (d * k))**power)**(1 / power)
        return (q - 1) * np.minimum(w, d) * .85
    return keep(.03, f, lambda p: rows[0][0] - p[:, 1], lambda p: p[:, 1] - rows[-1][0])


def above(y):
    return lambda p: y - p[:, 1]


def below(y):
    return lambda p: p[:, 1] - y


def lay(solid, guide, steps=4):
    """Points of a path set down onto a solid, and the ways out of it there."""
    p = settle(solid, smooth_path(A(guide, float), steps), 8)
    return p, slope(solid, p, 3e-3)


def strap(person, part, color, solid, guide, wide, thick=.006, lift=.004, thread_color=None, steps=2, finish="cloth"):
    """A flat band lying on a solid, stitched along both edges. Returns its middle and its ways out."""
    p, n = lay(solid, guide, steps)
    person.add(part, color, sweep(p + n * lift, wide, thick, 6, n), finish)
    if thread_color:
        d = unit(np.gradient(p, axis=0))
        for s in (-1, 1):
            q = p + np.cross(d, n) * s * wide * .72 + n * (lift + thick * .82)
            person.add(part, thread_color, run(q, n))
    return p, n


def run(q, n, r=.0020, long=.025, gap=.36):
    """A running stitch along points q, whose ways out are n."""
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    count = max(1, round(far[-1] / long))
    out = []
    for i in range(count):
        t = (i + A([gap / 2, .5, 1 - gap / 2])) / count * far[-1]
        at = np.stack([np.interp(t, far, q[:, k]) for k in range(3)], 1)
        way = unit(np.stack([np.interp(t, far, n[:, k]) for k in range(3)], 1))
        out.append(thread(at, way, r))
    return out


def girdle(solid, y, n=41):
    """A level ring round a solid: the points and the ways out."""
    p, out = ring_on(solid, (0, y, 0), n=n, reach=.6)
    return p, unit(slope(solid, p, 3e-3) * [1, .2, 1])


def patch(person, part, face, outline, color, seam, lift=.0055, cross=True, long=.024, seed=0):
    """A sewn-on patch, with short stitches biting over its edge, or a running stitch inside it."""
    o = A(outline, float)
    person.add(part, color, face.inlay(o, lift, .10, (0, .6), sink=.003))
    c = o.mean(0)
    if not cross:
        person.add(part, seam, face.stitches(closed(c + (o - c) * .86), .0019, .36, .016, lift + .0004))
        return
    ring = closed(o)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))]
    rng = np.random.default_rng(seed)
    count = round(far[-1] / long)
    for i in range(count):
        s = (i + .5 + .2 * rng.random()) / count * far[-1]
        q = A([np.interp(s, far, ring[:, k]) for k in (0, 1)])
        e = A([np.interp(s + .002, far, ring[:, k]) for k in (0, 1)]) - q
        way = unit(A([e[1], -e[0]])) * .0105
        p, n = face.at([q[0] - way[0], q[0], q[0] + way[0]], [q[1] - way[1], q[1], q[1] + way[1]])
        person.add(part, seam, sweep(p + n * (lift * .75 + .0012), .0026, None, 4, n))


def box(w, h, r=.010, flare=0.0):
    return poly([(-w - flare, -h), (w + flare, -h), (w, h), (-w, h)], r, 3)


def pocket(person, part, face, c, w, h, color, seam, flap=None, stud=STUD, by=0.0, puff=.013, lid=.40, two=False):
    """A cargo pocket: a puffed bag, a flap over its mouth, stitches and a stud."""
    c = A(c, float)
    person.add(part, color, face.inlay(tilted(box(w, h, .016, .002), c, by), puff, .16, (0, .55), bulge=.004))
    u = A([(-w * .82, h * .5), (-w * .84, -h * .78), (w * .84, -h * .78), (w * .82, h * .5)])
    person.add(part, seam, face.stitches(tilted(u, c, by), .0019, .36, .016, puff + .0008))
    if flap:
        top, low = h * 1.12, h * (1 - 2 * lid)
        lid_shape = poly([(-w * 1.10, low + .008), (0, low - .004), (w * 1.10, low + .008), (w * 1.08, top), (-w * 1.08, top)], .010, 3)
        person.add(part, flap, face.inlay(tilted(lid_shape, c, by), puff + .009, .10, (0, .6), sink=-.002))
        m = A([0, (top + low) / 2])
        edge = m + (lid_shape - m) * [.90, .80]
        person.add(part, seam, face.stitches(closed(tilted(edge, c, by)), .0019, .36, .016, puff + .0096))
        for x in ((-.5, .5) if two else (0,)):
            q = tilted([(x * w, low + (top - low) * .36)], c, by)[0]
            person.add(part, stud, face.dot(q[0], q[1], .0095, puff + .0135, sides=10, base=puff + .006), "metal")


def work_boot(person, part, x, s, size=1.0, wide=1.0, tall=.18, toe_out=.12, color=BOOT, shaft=.074, tris=330):
    """The tan boots everybody on the ring was handed, with scuffed toes."""
    solid = boot(person, part, x, s, size, wide, tall, color, BOOT_SOLE, BOOT_WELT, BOOT_LACE, "#6C5138", toe_out, shaft, tris)
    rot = yaw(-s * toe_out)
    face = Face.on(solid, A([x, .055 * size, 0]) + rot @ A([0, 0, -.03]), rot @ pitch(.62))
    t = np.linspace(-1, 1, 15)
    seam = np.c_[.070 * size * wide * t, .048 * size - .034 * size * t**2]
    person.add(part, BOOT_SOLE, face.line(seam, .0032, .0002, 4), "satin")
    rng = np.random.default_rng(int(abs(x) * 1000) + (7 if s > 0 else 3))
    for _ in range(5):
        c = A([(rng.random() - .5) * .08, -.062 + rng.random() * .035]) * size
        o = oval(c, .010 + .010 * rng.random(), .004 + .005 * rng.random(), 7, rng.random() * 3)
        person.add(part, SCUFF, face.inlay(o, .0011, .5, (0,), sink=.0005), "cloth")
    back = Face.on(solid, (x, tall - .012, .03), rot @ yaw(pi))
    person.add(part, BOOT_WELT, sweep(A([back.at(0, -.02)[0][0] + rot @ A([0, 0, .002]), back.at(0, .0)[0][0] + rot @ A([0, .008, .012]),
                                        back.at(0, .0)[0][0] + rot @ A([0, .026, .006]), back.at(0, -.0)[0][0] + rot @ A([0, .016, -.006])]), .010, .004, 6, X), "satin")
    return solid


def aim(d, palm, s):
    """How a hand is turned whose fingers run along `d` and whose palm looks along `palm`."""
    y = -unit(A(d, float))
    x = -A(palm, float) * s
    x = unit(x - y * (x @ y))
    return np.column_stack([x, y, np.cross(x, y)])


def in_hand(wrist, rot, s, size, out=.034, down=.074, along=0.0):
    """The middle of what a closed hand holds."""
    return A(wrist, float) + rot @ (A([-s * out, -down, along]) * size)


def head_on(person, skull, nose, neck, skin_color, warm, ears, blush, low, high, extra=(), tris=1450, ear_dark="#7E3322", nose_k=.45):
    """The head with its nose, neck and ears; `blush` is (x, y, z), `ears` is (x, y, z, size, turn)."""
    nose_at, nose_r = nose
    whole = blend(.03, blend(.014, skull, egg(nose_at, nose_r)), neck)
    r = .052
    spots = [((k * blush[0], blush[1], blush[2]), (r, r * .72, .1), warm, .52, 2) for k in (-1, 1)]
    spots.append((A(nose_at) - [0, 0, nose_r[2]], (.030, .026, .035), warm, nose_k, 2))
    person.add("head", skin_color, skin(whole, low, high, .0092, tris), "skin", dyed(skin_color, *spots, *extra))
    x, y, z, size, turned = ears
    for s in (-1, 1):
        rot = yaw(s * turned)
        shape = cut(.012, egg((s * x, y, z), A([.040, .052, .022]) * size, rot),
                    egg((s * (x + .007 * size), y + .002, z - .024 * size), A([.022, .032, .017]) * size, rot))
        lo, hi = A([s * x - .07 * size, y - .07 * size, z - .065 * size]), A([s * x + .07 * size, y + .07 * size, z + .065 * size])
        person.add("head", skin_color, skin(shape, lo, hi, .0068 * size, 210), "skin",
                   dyed(skin_color, ((s * (x + .002), y, z - .018 * size), A([.026, .034, .016]) * size, ear_dark, .5, 2)))


def comb(points, size, out, flat=.62, sides=8, steps=3, groove=.09, **more):
    return lock(points, size, flat, steps, sides, unit(A(out, float)), groove=groove, **more)


def flick(root, out, way, long, size, lift=.25, hook=.35, turn_to=(0, 0, 0), flat=.62, sides=8, steps=3, count=5, **more):
    """A tuft that lies along `way`, rides up off the scalp and kicks its tip out again."""
    root, out, way = A(root, float), unit(A(out, float)), unit(A(way, float))
    t = np.linspace(0, 1, count)[:, None]
    p = root + way * long * (t - .22 * t**3) + out * long * (lift * np.sin(pi * t * .75) + hook * t**3) + A(turn_to, float) * long * t**2
    p[0] -= out * size * .55
    return comb(p, size, out, flat, sides, steps, **more)


def rope(points, r, twists, steps=4, sides=5, strands=2, start=0.0, ends=(.55, .35)):
    """A twisted lock or a cord: strands wound round each other along a path."""
    p = smooth_path(A(points, float), steps)
    d = unit(np.gradient(p, axis=0))
    u = unit(np.cross(d, Z if abs(d[len(d) // 2][2]) < .8 else X))
    v = np.cross(d, u)
    t = np.linspace(0, 1, len(p))
    fat = np.interp(t, [0, .12, .85, 1], [ends[0], 1, 1, ends[1]])
    out = []
    for k in range(strands):
        a = start + 2 * pi * (k / strands + twists * t)
        off = (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v)
        q = p + off * (r * .48 * fat)[:, None]
        out.append(sweep(q, r * .66 * fat, r * .62 * fat, sides, d))
    return out


def mop(person, colors, middle, radii, rows, bare, long, size, lift=.25, hook=.35, swirl=.3, seed=1, whorl=(0, 1, .35), wild=.25, **more):
    """A whole head of tufts, laid like tiles from the neck up to the whorl, no two alike.
    `rows` are (height -1..1 on the scalp, how many, first angle); `bare(p)` says where none grow."""
    rng = np.random.default_rng(seed)
    c, r = A(middle, float), A(radii, float)
    top = c + unit(A(whorl, float)) * r
    n = 0
    for high, many, first in rows:
        for i in range(many):
            a = first + (i + (rng.random() - .5) * .35) * 2 * pi / many
            d = A([cos(a) * (1 - high * high)**.5, high, sin(a) * (1 - high * high)**.5])
            p = c + d * r
            if bare(p):
                continue
            out = unit((p - c) / r**2)
            way = p - top
            way = unit(way - out * (way @ out) + A([0, -.06, 0]))
            way = unit(way + np.cross(out, way) * (swirl + wild * (rng.random() * 2 - 1)))
            k = .82 + .36 * rng.random()
            person.add("head", colors[n % len(colors)], flick(p, out, way, long * k, size * (.85 + .3 * rng.random()), lift * (.7 + .6 * rng.random()),
                                                              hook * (.5 + rng.random()), np.cross(out, way) * wild * (rng.random() * 2 - 1), **more), "satin")
            n += 1


def hollows(solid, color, dark, step=.010, much=.75):
    """A tint: darker where the solid closes in on itself, as between fingers."""
    def tint(p, n):
        k = (1 - solid(p + n * step) / step).clip(0, 1)
        return rgb(color) + (rgb(dark) - rgb(color)) * (k * much)[:, None]
    return tint


def longer_legs(person, more, low=.20, high=.42):
    """Lifts everybody above the boots by `more`, the trousers taking up the stretch."""
    def lift(y):
        return y + more * ((y - low) / (high - low)).clip(0, 1)
    for bit in person.bits:
        bit[2][:, 1] = lift(bit[2][:, 1])
    for at in person.joints.values():
        at[1] = lift(at[1])
