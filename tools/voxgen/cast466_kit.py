"""What the five Groundfall people share: work boots, patched trousers, pockets, straps and hair.

Everything here sits on cast_sculpt.py; the people themselves are in cast466_<name>.py.
"""
from cast_sculpt import *

STEEL, STEEL_DARK, STUD = "#8F969C", "#5E656C", "#A9AEB0"
BOOT, BOOT_SOLE, BOOT_WELT, BOOT_LACE = "#7A5A40", "#3F2F27", "#9C7850", "#C2A074"
SCUFF = "#8F6D4B"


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


def facing(d):
    """A turn for Face.on that looks at a solid from the side `d` points to."""
    z = -unit(A(d, float))
    x = unit(np.cross(Y, z))
    return np.column_stack([x, np.cross(z, x), z])


def collar(person, color, c, rx, rz, high, wide, gap=.45, point=.5, t=.0085, seam=None, stand=0.0, part="torso", back=1.0):
    """A turned-down collar round the neck at `c`, open in front by `gap`; `point` draws its corners down.
    With `stand` 1 it stays up instead."""
    a = np.linspace(gap, 2 * pi - gap, 23)
    grid = []
    for i, k in enumerate(a):
        front = abs(i / 11 - 1)
        d = A([-sin(k) * rx, 0, -cos(k) * rz])
        o = unit(d)
        h = high * (back + (1 - back) * front)
        fall = h * (.75 + point * front**4)
        if stand:
            rows = [(0, 0), (.004, h * .35), (.010, h * .72), (.018, h), (.024, h * 1.02)]
        else:
            rows = [(0, 0), (.003, h * .6), (.010, h * .96), (wide * .55, h * 1.0), (wide * .85, h - fall * .4), (wide * (1 + .25 * front), h - fall)]
        grid.append([A(c) + d + o * out + [0, up, 0] for out, up in rows])
    g = A(grid)
    person.add(part, color, cloth(g, t))
    if seam:
        q = g[:, -1] * .82 + g[:, -2] * .18
        n = unit(q - A(c) - [0, high * .2, 0])
        person.add(part, seam, run(q + n * t * .75, n))
    return g


def sleeve_arm(person, s, a, b, w, turned, color, cuff, skin_color, dark, r=(.070, .064, .064, .056), size=1.15, curl=(.5, .55, .6, .65), thumb=.4,
               spread=.04, fat=1.05, cuff_r=.052, cuff_high=.05, cuff_thick=.013, elbow=None, elbow_seam=None, seam=None, tris=470, hand_tris=760, slouch=.010):
    """A bent arm in a sleeve, folds at the elbow, a turned cuff and a bare hand. Returns the sleeve."""
    part = "arm_r" if s > 0 else "arm_l"
    a, b, w = A(a, float), A(b, float), A(w, float)
    way = unit(w - b)
    e = w - way * cuff_high * .55
    inner = unit(unit(a - b) + unit(w - b))
    side = unit(np.cross(a - b, w - b))
    solid = limb([a, a * .45 + b * .55, b - inner * .006, b * .5 + e * .5, e], [r[0], r[1], r[2] * 1.02, r[2] * .97, r[3]])
    folds = []
    for t, k in ((.12, 1), (.30, -1), (.50, 1)):
        q = b + (a - b) * t
        folds.append((q + side * .07 + inner * .03, q - side * .07 + inner * .055, .013, slouch * k))
        q = b + (e - b) * (t + .08)
        folds.append((q + side * .07 + inner * .03, q - side * .06 + inner * .055, .013, slouch * k))
    solid = creased(solid, folds)
    far = max(r) + .035
    lo, hi = np.minimum(np.minimum(a, b), e) - far, np.maximum(np.maximum(a, b), e) + far
    person.add(part, color, skin(solid, lo, hi, .0105, tris))
    if cuff:
        cuffed(person, part, cuff, e + way * cuff_high * .15, way, cuff_r, cuff_high, cuff_thick, wobble=.003, sides=18, seed=int(6 + s))
    if seam:
        x = unit(np.cross(way, Y))
        y = np.cross(way, x)
        t = np.linspace(0, 2 * pi, 21)
        mid = e - way * cuff_high * .75
        ring = settle(solid, mid + (np.outer(np.cos(t), x) + np.outer(np.sin(t), y)) * r[3] * 1.1, 8)
        person.add(part, seam, run(ring + unit(ring - mid) * .001, unit(ring - mid), .0018))
    palm = moved(hand(size, curl, thumb, spread, s, fat), w, turned)
    bare = blend(.02, limb([e, w], [.030 * size, .029 * size]), palm)
    tip = w + turned @ A([0, -.085 * size, 0])
    lo, hi = np.minimum(np.minimum(e, w), tip) - .075 * size, np.maximum(np.maximum(e, w), tip) + .075 * size
    person.add(part, skin_color, skin(bare, lo, hi, .0055 * size, hand_tris), "skin", hollows(bare, skin_color, dark))
    if elbow:
        d = unit(-inner * .8 + A([s * .55, -.05, -.25]))
        face = Face.on(solid, b, facing(d))
        patch(person, part, face, oval((0, .004), .036, .044, 14, 0, .85), elbow, elbow_seam, .0065, cross=False)
    return solid


def trouser_leg(person, s, points, r, color, seam, pads, pads_seam, cargo=None, cargo_flap=None, knee=(0, 0), pad=(.044, .048), pocket_at=(0, 0), pocket_size=(.055, .055),
                tris=430, low=.17, top=.62, stud=STUD, blouse=.012):
    """A trouser leg bloused over the boot: folds at the shin, a knee patch, a cargo pocket outside, a side seam."""
    part = "leg_r" if s > 0 else "leg_l"
    p = A([(s * q[0], q[1], q[2]) for q in points], float)
    hem = p[-1]
    solid = blend(.03, limb(p, r), egg(hem + [0, .012, 0], (r[-1] + blouse, .040, r[-1] + blouse)))
    x, y, w = hem[0], hem[1], r[-1]
    solid = creased(solid, [((x - w, y + .055, -w * .8), (x + w, y + .040, -w * .8), .013, -.010), ((x - w, y + .095, -w * .7), (x + w * .2, y + .070, -w), .013, .008),
                            ((x + w, y + .100, -w * .6), (x + w * .1, y + .078, -w), .012, .007), ((x - w, y + .050, w * .8), (x + w, y + .062, w * .8), .015, -.010),
                            ((x - w, y + .110, w * .7), (x + w * .6, y + .090, w), .014, .008), ((s * .03, p[0][1] - .06, -r[0] * .8), (s * .13, p[0][1] - .09, -r[0]), .014, .006)])
    solid = keep(.004, solid, above(low))
    far = max(r) + .03
    person.add(part, color, skin(solid, (p[:, 0].min() - far, low - .02, -far - .04), (p[:, 0].max() + far, top, far + .04), .0115, tris))
    mid = p[1]
    if pads:
        near = Face.on(solid, mid, facing((s * .18, .0, -1)))
        patch(person, part, near, tilted(box(pad[0], pad[1], .012), A(knee) * [s, 1], s * .06), pads, pads_seam, .006, long=.028, seed=int(5 + s))
    side = Face.on(solid, mid, facing((s, 0, -.32)))
    if cargo:
        pocket(person, part, side, pocket_at, *pocket_size, cargo, seam, cargo_flap or cargo, stud, puff=.016)
    long = Face.on(solid, mid, facing((s * .8, 0, -.62)))
    person.add(part, seam, long.stitches([(0, p[0][1] - mid[1] - .03), (0, .0), (0, hem[1] - mid[1] + .02)], .0020, .36, .024, .0008))
    return solid


def smile(person, face, path, color="#7E3322", r=.0042, dimples=True):
    """A closed mouth: one drawn line, thin at the ends, with a small dimple at each."""
    q = smooth_path(np.c_[A(path, float), np.zeros(len(path))], 4)[:, :2]
    person.add("head", color, face.line(q, r * (.35 + .65 * np.sin(np.linspace(.12, pi - .12, len(q)))), .0010, 6), "skin")
    if dimples:
        for i, s in ((0, -1), (-1, 1)):
            person.add("head", color, face.line([q[i] + [s * .001, .008], q[i] + [s * .005, .001], q[i] + [s * .003, -.007]], A([.0008, .0028, .0008]), .0006, 5), "skin")


def bigger_head(person, k, at, down=0.0, up=0.0):
    """Grows the head with all that sits on it by `k` round the point `at`, sinks it by `down`,
    and leans it back `up` degrees at the neck, since the camera of the game looks from above."""
    at, neck = A(at, float), A(person.joints["head"], float)
    c, s = cos(np.radians(up)), sin(np.radians(up))
    turn = A([[1, 0, 0], [0, c, -s], [0, s, c]])
    for bit in person.bits:
        if bit[0].split("__")[0] in ("head", "eyes", "eyes_shut"):
            bit[2][:] = (at + (bit[2] - at) * k - neck) @ turn.T + neck - [0, down, 0]
            bit[3][:] = bit[3] @ turn.T
    person.joints["head"][1] -= down


def lit_skin(person, color, much=.36):
    """Skin gives off a little of its own color, as the main character's face does, so that a face
    still reads under a brim with the sun behind it. Lines drawn on the skin stay as they were."""
    own = A(hex_rgb(color), float) / 255
    person.lit = much * np.where(own > .04045, ((own + .055) / 1.055)**2.4, own / 12.92)
    for bit in person.bits:
        if bit[1] == "skin" and np.abs(np.median(bit[5], axis=0) - own).max() < .10:
            bit[1] = "lit"
