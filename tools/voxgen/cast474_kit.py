"""What the B Shift people share: a dressed trunk, trousers cut as one piece with the legs, the crew's mustard
overalls, shirt collars, and hands that point where you ask."""
from cast_sculpt import *

SHIRT, SHIRT_DARK = "#D9C49E", "#AF9063"
MUSTARD, MUSTARD_DARK, THREAD = "#B4711A", "#7A490E", "#E0AC52"
PATCH, PATCH_DARK, IRON, IRON_DARK = "#6E4132", "#4C2A20", "#9A8F80", "#5F564B"
BOOT, SOLE, WELT, LACE = "#583629", "#33211B", "#8A5636", "#A97747"


def roll(t):
    """Tip over sideways: positive leans the top to the -X side."""
    return A([[cos(t), -sin(t), 0], [sin(t), cos(t), 0], [0, 0, 1]])


def trunk(levels, power=2.35):
    """A body from rings: (height, half width, half depth, how far back) from the hips to the neck."""
    t = smooth_path(A([r[:3] for r in levels], float), 6)
    back = np.interp(t[:, 0], [r[0] for r in levels], [r[3] for r in levels])

    def f(p):
        y = p[:, 1].clip(t[0, 0], t[-1, 0])
        w, d, z = np.interp(y, t[:, 0], t[:, 1]), np.interp(y, t[:, 0], t[:, 2]), np.interp(y, t[:, 0], back)
        r = (np.abs(p[:, 0] / w)**power + np.abs((p[:, 2] - z) / d)**power + 1e-12)**(1 / power)
        side = (r - 1) * np.minimum(w, d) * .85
        end = np.maximum(p[:, 1] - t[-1, 0], t[0, 0] - p[:, 1])
        return np.maximum(side, end)
    return f


class Quick:
    """A solid with a coarse copy of itself on a grid, for finding the way to its surface quickly."""

    def __init__(self, f, low, high, cell=.012):
        self.f, self.low, self.cell = f, A(low, float), cell
        self.n = np.ceil((A(high) - self.low) / cell).astype(int) + 1
        p = np.stack(np.meshgrid(*[self.low[i] + np.arange(self.n[i]) * cell for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
        self.v = np.concatenate([f(q) for q in np.array_split(p, len(p) // 200000 + 1)]).reshape(self.n)

    def __call__(self, p):
        return self.f(p)

    def near(self, p):
        q = (p - self.low) / self.cell
        i = np.floor(q).astype(int).clip(0, self.n - 2)
        t = (q - i).clip(0, 1)
        d = 0.0
        for a in np.ndindex(2, 2, 2):
            w = np.prod([t[:, k] if a[k] else 1 - t[:, k] for k in range(3)], axis=0)
            d = d + w * self.v[i[:, 0] + a[0], i[:, 1] + a[1], i[:, 2] + a[2]]
        gone = np.linalg.norm(p - (self.low + (i + t) * self.cell), axis=1)
        return d + gone

    def grown(self, t):
        g = Quick.__new__(Quick)
        g.f, g.low, g.cell, g.n, g.v = grow(self.f, t), self.low, self.cell, self.n, self.v - t
        return g


class Quilt(Face):
    """A face that finds the places for all its stitches at once."""

    def stitches(self, path, r=.0022, gap=.45, long=.016, lift=.0008):
        path = A(path, float)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
        count = max(1, round(far[-1] / long))
        t = ((np.arange(count)[:, None] + A([gap / 2, .5, 1 - gap / 2])) / count * far[-1]).ravel()
        p, n = self.at(np.interp(t, far, path[:, 0]), np.interp(t, far, path[:, 1]))
        return [thread(p[i:i + 3], n[i:i + 3], r, lift) for i in range(0, len(p), 3)]


def look(solid, origin, rot=np.eye(3), start=.4):
    """`Face.on` for a Quick solid: the long way on the coarse copy, the last steps on the real one."""
    o, ray = A(origin, float), rot @ Z

    def find(u, v):
        p = o + np.outer(u, rot @ X) + np.outer(v, rot @ Y) - ray * start
        gone = np.zeros(len(p))
        for _ in range(45):
            gone += (solid.near(p + gone[:, None] * ray) * .8).clip(-.02, .05)
        for _ in range(5):
            gone += (solid(p + gone[:, None] * ray) * .8).clip(-.02, .02)
        p = p + gone.clip(0, 2 * start)[:, None] * ray
        return p, slope(solid, p, 2.5e-3)
    return Quilt(find)


def lay(solid, points, lift=0.0, steps=4):
    """A path dropped onto a solid, and the ways out of it there."""
    p = smooth_path(A(points, float), steps)
    for _ in range(16):
        p = p - slope(solid, p, 2.5e-3) * ((solid(p) - lift) * .8).clip(-.03, .03)[:, None]
    return p, slope(solid, p, 2.5e-3)


def run(p, n, r=.0021, long=.0195, gap=.32, lift=.0008):
    """A running stitch along a path in space."""
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    count = max(1, round(far[-1] / long))
    out = []
    for i in range(count):
        t = (i + A([gap / 2, .5, 1 - gap / 2])) / count * far[-1]
        q, m = (np.stack([np.interp(t, far, a[:, k]) for k in range(3)], 1) for a in (p, n))
        out.append(thread(q, unit(m), r, lift))
    return out


def band(person, part, color, solid, points, wide, thick, seam=None, steps=4, r=.0020, lift=0.0, finish="cloth"):
    """A strap lying on a solid, stitched along both edges."""
    p, n = lay(solid, points, lift, steps)
    person.add(part, color, sweep(p, wide / 2, thick, 8, n), finish)
    if seam:
        side = unit(np.cross(np.gradient(p, axis=0), n))
        for s in (-1, 1):
            person.add(part, seam, run(p + side * wide * .34 * s + n * thick * .78, n, r, .0190))
    return p, n


def rivet(person, part, face, u, v, r=.0085, lift=.004, color=IRON):
    person.add(part, IRON_DARK, face.dot(u, v, r * 1.25, lift * .55, sides=10), "metal")
    person.add(part, color, face.dot(u, v, r, lift, sides=9), "metal")


def aim(fingers, palm, side=1):
    """A turn for `hand`: its fingers run along `fingers`, its palm looks along `palm`."""
    y = -unit(A(fingers, float))
    x = A(palm, float) * -side
    x = unit(x - y * (x @ y))
    return np.column_stack([x, y, np.cross(x, y)])


def collar(person, part, color, body, r, y, fall=.060, point=.052, opening=.40, t=.013, lift=.018, back=.012, squash=.94, seam=None):
    """A turned-down shirt collar: from one front point round the neck to the other."""
    m = 21
    a = np.linspace(-pi / 2 + opening, 1.5 * pi - opening, m)
    ends = np.abs(np.linspace(-1, 1, m))
    rows = []
    for k in np.linspace(0, 1, 4):
        out = r + (fall * .80 + point * .50 * ends**5) * k
        high = y + .012 * sin(pi * k) - k**1.2 * (fall * .72 + point * .80 * ends**5) - .034 * ends**2.5
        inward = opening * .50 * ends**6 * np.sign(np.linspace(-1, 1, m)) * k * .35
        rows.append(np.c_[out * np.cos(a - inward), np.broadcast_to(high, m), out * np.sin(a - inward) * squash + back])
    g = A(rows)
    q = g.reshape(-1, 3)
    for _ in range(3):
        q = q + slope(body, q, 2e-3) * (lift - body(q)).clip(0)[:, None]
    g = q.reshape(g.shape)
    person.add(part, color, cloth(g, t))
    if seam:
        n = unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))
        if (n[2] * (g[2] - [0, y - .1, back])).sum() < 0:
            n = -n
        line = g[2] * .45 + g[3] * .55
        person.add(part, seam, run(smooth_path(line, 3), unit(smooth_path(n[3], 3)), .0016, .013, .35, t * .58))


def placket(person, part, color, face, u, low, high, half=.017, buttons=(), seam=SHIRT_DARK, button="#A8835A"):
    o = poly([(u - half, low), (u + half, low), (u + half, high), (u - half, high)], .005, 2)
    person.add(part, color, face.inlay(o, .0055, .14, (0, .5)))
    for s in (-1, 1):
        person.add(part, seam, face.stitches([(u + s * half * .68, low), (u + s * half * .68, high)], .0013, .35, .012, .0058))
    for v in buttons:
        person.add(part, button, face.dot(u, v, .0098, .0105, sides=11), "satin")
        for s in (-1, 1):
            person.add(part, "#5E4028", face.dot(u + s * .0028, v, .0019, .0128, sides=4))


def trousers(body, legs, waist, blend_by=.05, out=.013, folds=()):
    """One solid for the seat and both legs. `legs`: (points, radii) of the right one."""
    pts, rad = legs
    pair = [limb(A(pts, float) * [s, 1, 1], rad) for s in (-1, 1)]
    low = lambda p: p[:, 1] - waist
    seat = keep(.02, grow(body, out), low)
    both = blend(.055, *pair)
    whole = blend(blend_by, seat, keep(.02, both, low))
    return creased(whole, [(A(a) * [s, 1, 1], A(b) * [s, 1, 1], w, h) for a, b, w, h in folds for s in (-1, 1)])


def split(whole, cut_y, hem_y, s):
    """The part of the trousers that walks: below the cut, on its own side."""
    return keep(.004, grow(whole, -.0010), lambda p: p[:, 1] - cut_y - .045, lambda p: hem_y - p[:, 1], lambda p: -s * p[:, 0] - .006)


def dressed(solid, uncut, low, high, cell, tris):
    """A cut piece whose rim lies exactly on the uncut form, so two pieces meet without a step."""
    pos, nor, faces = skin(solid, low, high, cell, tris)
    rim = np.abs(uncut(pos)) < cell * .8
    pos[rim] = settle(uncut, pos[rim], 3)
    nor[rim] = slope(uncut, pos[rim], 2.5e-3)
    return pos, nor, faces


def combed(who, start, end, middle, skull, size, color, add, puff=.016, n=6, bow=0.0, tip_out=0.0, **more):
    """A lock lying on a rounded skull (radii) from one direction to another, the long way of a comb."""
    a, b, r = unit(A(start, float)), unit(A(end, float)), A(skull, float)
    axis = unit(np.cross(a, b))
    pts = []
    for t in np.linspace(0, 1, n):
        w = np.arccos(np.clip(a @ b, -1, 1))
        d = (a * sin((1 - t) * w) + b * sin(t * w)) / sin(w) + axis * bow * sin(pi * t)
        d = unit(d)
        pts.append(A(middle) + d * (1 / np.linalg.norm(d / r) + puff * (.25 + sin(pi * min(1, t * 1.15))**.8) + tip_out * t**3))
    add(color, pts, size, **more)


def seat_of(whole, cut_y):
    return keep(.002, whole, lambda p: cut_y - p[:, 1])


def letter_b(person, face, u, v, h, r=.0042, lift=.004, color="#F6E8C6"):
    """The shift's letter, sewn on in thick cream cord (read from in front, so its stem is at +u)."""
    w = h * .60
    part = "torso__PocketB"
    stem = [(u + w * .5, v - h / 2), (u + w * .5, v), (u + w * .5, v + h / 2)]
    person.add(part, color, face.line(stem, r, lift, 6))
    for low, high, far in ((v + h * .03, v + h / 2, .86), (v - h / 2, v + h * .03, 1.0)):
        m, k = (low + high) / 2, (high - low) / 2
        bow = [(u + w * .5, high)] + [(u + w * .5 - w * far * (.42 + .58 * cos(a)), m + k * sin(a)) for a in np.linspace(pi / 2, -pi / 2, 9)] + [(u + w * .5, low)]
        person.add(part, color, face.line(bow, r, lift, 6))


def overalls(who, body, whole, waist, cut_y, bib, back_bib, straps, pocket, middle, tris=1500, band_h=.021, box=(.36, .30), over=None):
    """The top half of the overalls. bib: (top, half width) in front; back_bib the same behind; straps: right-hand path from
    the bib over the shoulder; pocket: (centre height, half width, half height); middle: a height inside the belly to look from."""
    top, half = bib
    btop, bhalf = back_bib
    region = blend(.055, lambda p: p[:, 1] - waist - .004,
                   block((0, waist - .1 + (top - waist + .1) / 2, -.5), (half, (top - waist + .1) / 2, .5), .016),
                   block((0, waist - .1 + (btop - waist + .1) / 2, .5), (bhalf, (btop - waist + .1) / 2, .5), .016))
    cloth_ = blend(.004, whole, keep(.006, grow(body, .013), region, lambda p: waist - .03 - p[:, 1]))
    who.add("torso", MUSTARD, dressed(seat_of(cloth_, cut_y), cloth_, (-box[0], cut_y - .02, -box[1]), (box[0], top + .03, box[1]), .0105, tris))
    face = look(body.grown(.013), (0, middle, 0))
    low = look(whole, (0, (waist + cut_y) / 2, 0))
    m, lm = middle, (waist + cut_y) / 2

    # The bib's edge, turned over and sewn down.
    edge = [(-half - .030, waist + .040 - m), (-half - .003, waist + .072 - m), (-half + .009, top - .05 - m), (-half + .014, top - .016 - m), (half - .014, top - .016 - m),
            (half - .009, top - .05 - m), (half + .003, waist + .072 - m), (half + .030, waist + .040 - m)]
    who.add("torso", THREAD, face.stitches(edge, .0021, .32, .0195, .0012))
    rim = [(-half + .010, top - .0015 - m), (0, top - .0015 - m), (half - .010, top - .0015 - m)]
    who.add("torso", MUSTARD, face.line(smooth_path(np.c_[A(rim), np.zeros(3)], 4)[:, :2], .0062, -.001, 6))

    # Waistband.
    shirt_ = grow(body, .013)
    mid, out = ring_on(shirt_, (0, waist, 0), n=45)
    who.add("torso", MUSTARD, loop(mid, band_h, .0068, 8, unit(out)))
    for k in (-.62, .62):
        q, w = ring_on(shirt_, (0, waist + band_h * k, 0), n=61)
        n = unit(w * [1, 0, 1])
        who.add("torso", THREAD, run(q + n * .0046, n, .0020, .0200, .34, .001))
    belly = look(body.grown(.020), (0, waist, 0))
    for s in (-1, 1):
        rivet(who, "torso", belly, s * half * 1.18, 0, .0100, .0060)

    # Fly, hip pockets and the seams.
    who.add("torso", MUSTARD_DARK, low.line([(0, waist - .030 - lm), (.001, (waist + cut_y) / 2 - lm), (0, cut_y + .004 - lm)], .0021, .0012, 4))
    who.add("torso", THREAD, low.stitches([(-.030, waist - .034 - lm), (-.031, waist - .100 - lm), (-.020, waist - .128 - lm), (-.004, waist - .138 - lm)], .0019, .34, .0190, .0008))
    for s in (-1, 1):
        a, b = half * .92, half * 1.70
        bow = [(s * (a + (b - a) * t), waist - .030 - lm - .078 * sin(t * pi / 2)**1.6) for t in np.linspace(0, 1, 9)]
        who.add("torso", MUSTARD, low.line(bow, .0052, .0, 6))
        who.add("torso", THREAD, low.stitches(A(bow) - [0, .013], .0019, .34, .0190, .0008))

    # The bib pocket: a box with a flap, two studs and the letter.
    pv, pw, ph = pocket
    o = poly([(-pw, pv - ph * .72 - m), (-pw * .80, pv - ph - m), (pw * .80, pv - ph - m), (pw, pv - ph * .72 - m), (pw, pv + ph - m), (-pw, pv + ph - m)], .010, 3)
    c = A([0, pv - m])
    who.add("torso", MUSTARD, face.inlay(o, .0095, .10, (0, .45, .8), bulge=.0015))
    who.add("torso", THREAD, face.stitches(closed(c + (o - c) * .89), .0019, .32, .0190, .0100))
    flap = poly([(-pw * 1.06, pv + ph * .52 - m), (0, pv + ph * .42 - m), (pw * 1.06, pv + ph * .52 - m), (pw * 1.06, pv + ph * 1.08 - m), (-pw * 1.06, pv + ph * 1.08 - m)], .008, 3)
    fc = flap.mean(0)
    who.add("torso", MUSTARD, face.inlay(flap, .0195, .10, (0, .6), sink=0))
    who.add("torso", THREAD, face.stitches(closed(fc + (flap - fc) * [.93, .74]), .0018, .32, .0185, .0168))
    for s in (-1, 1):
        rivet(who, "torso", face, s * pw * .80, pv + ph * .76 - m, .0078, .0215)
    letter_b(who, face, 0, pv - ph * .27 - m, ph * 1.02, ph * .085, .0125)

    # Straps, over the shoulders to a crossing low on the back.
    over = over or body
    for s in (-1, 1):
        path = A(straps, float) * [s, 1, 1]
        p, n = band(who, "torso", MUSTARD, over, path, .043, .0080, THREAD, 4, .0019, .007 + (.006 if s > 0 else 0))
        at, rot = face.frame(path[0][0], top - .012 - m, 0)
        at = at - rot @ Z * .012
        buckle(who, "torso", IRON, (at + rot @ [0, .030, 0], rot), .056, .040, .0052)
        buckle(who, "torso", IRON, (at + rot @ [0, -.010, 0], rot), .040, .036, .0046)
        rivet(who, "torso", face, path[0][0], top - .024 - m, .0125, .0130)

    # Behind: two pockets, a yoke and a middle seam.
    back = look(whole, (0, lm, 0), yaw(pi))
    who.add("torso", MUSTARD_DARK, back.line([(0, waist - .030 - lm), (0, cut_y + .01 - lm)], .0019, 0, 4))
    for s in (-1, 1):
        w = half * .60
        c = A([s * half * .88, waist - .088 - lm])
        o = poly([c + [-w, .040], c + [w, .040], c + [w, -.026], c + [0, -.048], c + [-w, -.026]], .008, 3)
        who.add("torso", MUSTARD, back.inlay(o, .008, .10, (0, .6)))
        who.add("torso", THREAD, back.stitches(closed(c + (o - c) * .86), .0019, .32, .0195, .0085))
    behind = look(body.grown(.013), (0, m, 0), yaw(pi))
    e = [(-bhalf - .02, waist + .042 - m), (-bhalf + .008, waist + .075 - m), (-bhalf + .013, btop - .015 - m), (bhalf - .013, btop - .015 - m), (bhalf - .008, waist + .075 - m), (bhalf + .02, waist + .042 - m)]
    who.add("torso", THREAD, behind.stitches(e, .0021, .32, .0195, .0012))


def trouser_leg(who, whole, s, cut_y, hem_y, x, knee, cargo, boot_x, hem_r, hem_at=0.0, size=1.0, wide=1.0, box=.17, tris=820, patch=.050, toe=.14, boot_tall=.2,
                color=MUSTARD, dark=MUSTARD_DARK, thread_=THREAD, leather=(BOOT, SOLE, WELT, LACE), knee_patch=True, pouch=True):
    """One leg below the cut, with its cargo pocket, knee patch, turned-up hem and boot. x, knee: the knee's place."""
    part = "leg_r" if s > 0 else "leg_l"
    solid = split(whole, cut_y, hem_y - .01, s)
    lo, hi = sorted((-s * .022, s * (x + box)))
    who.add(part, color, dressed(solid, grow(whole, -.0010), (lo, hem_y - .03, -.27), (hi, cut_y + .06, .27), .0095, tris))
    front = look(whole, (s * x, knee, 0), yaw(-s * .16))
    if knee_patch:
        o = tilted(poly([(-patch, -patch * 1.12), (patch, -patch * 1.12), (patch, patch * 1.12), (-patch, patch * 1.12)], patch * .30, 4), (s * .004, 0), s * .06)
        c = o.mean(0)
        who.add(part, PATCH, front.inlay(o, .0085, .10, (0, .5, .8), bulge=.002), "satin")
        who.add(part, "#A9785A", front.stitches(closed(c + (o - c) * .86), .0017, .32, .0185, .0102))
        for a in (-1, 1):
            for b in (-1, 1):
                rivet(who, part, front, c[0] + a * patch * .70, c[1] + b * patch * .80, .0072, .0125)
    if pouch:
        cargo_box(who, part, whole, s, x, cargo, .050 * size, color, thread_)
    plain = look(whole, (s * x, knee, 0))
    who.add(part, thread_, plain.stitches([(-s * .040, cut_y - .012 - knee), (-s * .058, .03), (-s * .060, -.04), (-s * .058, hem_y + .03 - knee)], .0019, .34, .0195, .0008))
    rear = look(whole, (s * x, knee, 0), yaw(pi))
    who.add(part, dark, rear.line([(0, cut_y - .01 - knee), (-s * .004, .0), (0, hem_y + .02 - knee)], .0018, 0, 4))
    cuffed(who, part, color, (s * boot_x, hem_y + .012, hem_at), Y, hem_r, .046, .012, sides=18, wobble=.0022, seed=5 + s)
    a = np.linspace(0, 2 * pi, 41)
    out = np.c_[np.cos(a), np.zeros(41), np.sin(a)]
    who.add(part, thread_, run(out * (hem_r + .0135) + [s * boot_x, hem_y + .022, hem_at], out, .0020, .017, .34, .001))
    boot(who, part, s * boot_x, s, size, wide, boot_tall, leather[0], leather[1], leather[2], leather[3], IRON, toe)


def cargo_box(who, part, whole, s, x, cargo, w, color, thread_):
    """A pocket with a flap and a stud on the outside of a leg."""
    side = look(whole, (s * x, cargo, 0), yaw(-s * 1.10))
    o = poly([(-w, -w * 1.15), (w, -w * 1.15), (w, w), (-w, w)], .012, 3)
    who.add(part, color, side.inlay(o, .011, .09, (0, .5, .8)))
    who.add(part, thread_, side.stitches(closed(o * .86), .0020, .32, .0195, .0190))
    flap = poly([(-w * 1.10, w * .36), (w * 1.10, w * .36), (w * 1.10, w * 1.12), (-w * 1.10, w * 1.12)], .008, 3)
    fc = flap.mean(0)
    who.add(part, color, side.inlay(flap, .0180, .09, (0, .6), sink=0))
    who.add(part, thread_, side.stitches(closed(fc + (flap - fc) * [.90, .74]), .0019, .32, .0190, .0183))
    rivet(who, part, side, 0, w * .66, .0088, .0235)


class Drape:
    """A surface seen from its own middle line: `at(turn, height)` with turn 0 in front and growing to the +X side."""

    def __init__(self, solid, lift=0.0, reach=.45, middle=(0, 0)):
        self.solid, self.lift, self.reach, self.middle = solid, lift, reach, middle

    def at(self, a, y, lift=0.0):
        a, y = np.broadcast_arrays(A(a, float), A(y, float))
        shape = a.shape
        a, y = a.ravel(), y.ravel()
        d = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1)
        p = d * self.reach + np.stack([0 * a + self.middle[0], y, 0 * a + self.middle[1]], 1)
        for _ in range(40):
            p = p - d * ((self.solid.near(p) - self.lift) * .8).clip(-.03, .05)[:, None]
        for _ in range(4):
            p = p - d * ((self.solid(p) - self.lift) * .8).clip(-.02, .02)[:, None]
        return (p + d * lift).reshape(shape + (3,))


def outward(grid, middle=(0, 0)):
    """The ways out of a grid that hangs round the body."""
    n = unit(np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1)))
    return -n if (n * (grid - [middle[0], grid[..., 1].mean(), middle[1]])).sum() < 0 else n


def edging(who, part, color, grid, rows_at, t, r=.0019, long=.0195):
    """Running stitches on a cloth grid; rows_at: lists of (row, column) places, fractions allowed."""
    n = outward(grid)
    rows, cols, _ = grid.shape

    def pick(g, q):
        i, j = q[:, 0].clip(0, rows - 1), q[:, 1].clip(0, cols - 1)
        a, b = np.floor(i).astype(int).clip(0, rows - 2), np.floor(j).astype(int).clip(0, cols - 2)
        u, v = (i - a)[:, None], (j - b)[:, None]
        return (g[a, b] * (1-u) + g[a+1, b] * u) * (1-v) + (g[a, b+1] * (1-u) + g[a+1, b+1] * u) * v
    for path in rows_at:
        q = A(path, float)
        k = np.linspace(0, len(q) - 1, (len(q) - 1) * max(rows, cols) + 1)
        q = np.stack([np.interp(k, np.arange(len(q)), q[:, m]) for m in (0, 1)], 1)
        m = unit(pick(n, q))
        who.add(part, color, run(pick(grid, q) + m * t * .55, m, r, long, .33, .001))


def ear(who, skin_color, inner, at, size=1.0, s=1, turn_by=.45):
    rot = yaw(s * turn_by)
    x, y, z = at
    k = size
    solid = cut(.012, egg((s * x, y, z), (.040 * k, .052 * k, .022 * k), rot), egg((s * (x + .007), y + .002, z - .024 * k), (.023 * k, .033 * k, .017 * k), rot))

    def tint(p, n):
        d = np.exp(-(np.linalg.norm((p - A([s * (x + .003), y, z - .018 * k])) / (A([.026, .035, .016]) * k), axis=1))**2) * .6
        return A(hex_rgb(skin_color)) / 255 * (1 - d[:, None]) + A(hex_rgb(inner)) / 255 * d[:, None]
    r = .066 * k
    who.add("head", skin_color, skin(solid, (s * x - r, y - r, z - r), (s * x + r, y + r, z + r), .0068 * k, 190), "skin", tint)


def blushed(base, warm, spots):
    """A skin tint: spots of warmth, each (center, radii, strength, sharpness)."""
    def tint(p, n):
        a, b = A(hex_rgb(base)) / 255, A(hex_rgb(warm)) / 255
        k = np.zeros(len(p))
        for c, r, much, hard in spots:
            for s in ((-1, 1) if c[0] else (1,)):
                k = np.maximum(k, much * np.exp(-np.linalg.norm((p - A(c) * [s, 1, 1]) / r, axis=1)**hard))
        return a + (b - a) * k[:, None]
    return tint


def tresses(who, middle, finish="satin"):
    """A way to add combed locks that lie out from `middle`."""
    def add(color, points, size, flat=.55, steps=3, sides=8, part="head", **more):
        q = smooth_path(A(points, float), steps)
        comb = np.where(np.arange(sides) % 2 == 0, 1.0, .80)
        more = {"root": .32, "tip": .06, "belly": .45, "groove": .07, **more}
        who.add(part, color, lock(points, size, flat, steps, sides, unit(q - A(middle)), **more), finish, lambda p, n: np.resize(comb, len(p)))
    return add


def plait(who, part, path, size, colors, turns, steps=5, tip=.6):
    """A three-strand braid down `path`, thinning to `tip`."""
    p = smooth_path(A(path, float), 10)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    n = int(turns * steps * 2) + 1
    t = np.linspace(0, 1, n)
    c = np.stack([np.interp(t * far[-1], far, p[:, i]) for i in range(3)], 1)
    d = unit(np.gradient(c, axis=0))
    x = unit(np.cross(np.broadcast_to(Z, d.shape), d))
    y = np.cross(d, x)
    fat = size * np.interp(t, [0, .12, 1], [.9, 1, tip])
    for i in range(3):
        a = t * turns * 2 * pi + i * 2 * pi / 3
        q = c + x * (np.sin(a) * fat * .62)[:, None] + y * (np.sin(2 * a) * fat * .36)[:, None]
        w = fat * .60
        comb = np.where(np.arange(8) % 2 == 0, 1.0, .82)
        who.add(part, colors[i % len(colors)], sweep(q, w, w * .80, 8, y), "satin", lambda s, m: np.resize(comb, len(s)))
    return c, d, fat


def grin(who, face, at, wide, bow, deep, teeth=.46, lip="#A64C36", mouth="#521F1E", tongue="#C8606A", lift_end=0.0):
    """An open smile: a dark bowl, the upper teeth, a tongue, a lip line and a fold at either end.
    `bow`: how far the top edge sags; `deep`: how far the jaw has dropped; lift_end: raises the +u corner."""
    x, y = at
    t = np.linspace(0, 1, 15)
    lean = lambda u: lift_end * ((u - x) / wide)
    top = np.c_[x - wide + 2 * wide * t, y - bow * np.sin(pi * t)]
    low = np.c_[x + wide - 2 * wide * t, y - deep * np.sin(pi * t)**.62]
    o = np.vstack([top, low[1:-1]])
    o[:, 1] += lean(o[:, 0])
    m = A([x, y - (bow + deep) * .5])
    who.add("head", mouth, face.inlay(o, .0025, .05, middle=tuple(m)), "satin")
    b = np.c_[x + wide * .60 * np.cos(np.linspace(0, pi, 9)), y - deep * .93 + (deep - bow) * .30 * np.sin(np.linspace(0, pi, 9))]
    b = np.vstack([b, np.c_[x - wide * .52 * np.cos(np.linspace(.3, pi - .3, 6)), y - deep * .93 - deep * .035 * np.sin(np.linspace(0, pi, 6))]])
    b[:, 1] += lean(b[:, 0])
    who.add("head", tongue, face.inlay(b, .0045, .10, middle=tuple(b.mean(0))), "satin")
    k = np.linspace(.06, .94, 13)
    up = np.c_[x - wide + 2 * wide * k, y - bow * np.sin(pi * k) - .0012]
    under = np.c_[x + wide * .94 - 2 * wide * .94 * t[1:-1], y - bow * np.sin(pi * t[1:-1]) - (deep - bow) * teeth * np.sin(pi * t[1:-1])**.7]
    w = np.vstack([up, under])
    w[:, 1] += lean(w[:, 0])
    who.add("head", "#FBF3E4", face.inlay(w, .0062, .10, middle=tuple(w.mean(0)), bulge=.0012), "gloss")
    who.add("head", lip, face.line(closed(o)[14:29], A([.0016] + [.0036] * 13 + [.0016]), .001, 6), "skin")
    who.add("head", lip, face.line(o[:15], A([.0016] + [.0028] * 13 + [.0016]), .003, 6), "skin")
    for s in (-1, 1):
        c = A([x + s * wide, y + s * lift_end])
        who.add("head", lip, face.line([c + [s * -.004, .011], c + [s * .006, .004], c + [s * .007, -.008]], A([.0008, .0032, .0008]), .001, 5), "skin")


def long_sleeve(who, s, a, b, w, radii, cell=.0100, tris=560, color=SHIRT, dark=SHIRT_DARK, slack=.009, finish="cloth"):
    """A full sleeve from the shoulder to a buttoned cuff; a, b, w: shoulder, elbow, wrist on their own side."""
    part = "arm_r" if s > 0 else "arm_l"
    a, b, w = A(a, float), A(b, float), A(w, float)
    r = radii
    up, down = unit(b - a), unit(w - b)
    solid = blend(.03, limb([a - up * r[0] * .30, a + (b - a) * .5, b], [r[0], r[1], r[2]]), limb([b, b + (w - b) * .5, w - down * .012], [r[2], r[3], r[4]]))
    across = unit(np.cross(up, down) + 1e-6)
    inner = unit(down - up)
    folds = []
    for t, h in ((.72, slack), (.88, -slack), (1.0, slack)):
        c = a + (b - a) * t
        folds.append((c + inner * r[2] * .9 - across * r[2], c + inner * r[2] * .9 + across * r[2], .015, h))
    for t, h in ((.12, slack), (.30, -slack * .8), (.86, slack)):
        c = b + (w - b) * t
        q = r[2] + (r[4] - r[2]) * t
        folds.append((c + inner * q * .8 - across * q, c + inner * q * .8 + across * q + down * .03, .014, h))
    solid = creased(solid, folds)
    pts = A([a - up * r[0], a, b, w])
    lo, hi = pts.min(0) - max(r) - .02, pts.max(0) + max(r) + .02
    who.add(part, color, skin(solid, lo, hi, cell, tris), finish)
    q = r[4]
    cuffed(who, part, color, w, down, q * 1.02, .052, .010, wobble=.0012, seed=4 + s, sides=16)
    n = down
    x = unit(np.cross(n, Z if abs(n[2]) < .8 else X))
    z = np.cross(x, n)
    t = np.linspace(0, 2 * pi, 25)
    out = np.outer(np.cos(t), x) + np.outer(np.sin(t), z)
    for k in (-.013, .013):
        who.add(part, dark, run(out * (q * 1.02 + .0104) + w + n * k, out, .0015, .014, .34, .0008))
    return down
