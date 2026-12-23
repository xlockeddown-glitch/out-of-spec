"""What the slowest elevator's five floors and top room are made of besides brass: cushions, leaves, towels,
trunks, rugs and the view out of a window. In meters, x right, y up, the front at +Z."""
from math import sqrt

from prop541a_kit import *
from prop491_kit import folded

ROOMS = {"f1": (7, 4), "f2": (9, 5), "f3": (7, 4), "f4": (7, 4), "f5": (7, 4), "top": (7, 4)}  # Half of each floor.
SOIL, SOIL_LIT, CLAY = "#5B3A2E", "#7A5040", "#C8704A"
LEAVES = ["#6FAE45", "#8FC957", "#4F9240", "#B4DC72"]
WHITE, LINEN = "#FBF5E8", "#EBDCC2"


def shells(pos, idx):
    """A mesh's separate shells, as the numbers of their triangles."""
    _, same = np.unique(np.round(pos * 1e4).astype(np.int64), axis=0, return_inverse=True)
    tri, up = same.ravel()[idx], list(range(len(pos)))

    def top(x):
        while up[x] != x:
            up[x] = up[up[x]]
            x = up[x]
        return x
    for a, b, c in tri.tolist():
        r = top(a)
        up[top(b)] = r
        up[top(c)] = r
    mark = A([top(a) for a in tri[:, 0].tolist()])
    return [np.where(mark == m)[0] for m in np.unique(mark)]


def crossings(one, two):
    """How often the edges of `one` go through the faces of `two`, both (n, 3, 3)."""
    a = one.reshape(-1, 3)
    d = one[:, [1, 2, 0]].reshape(-1, 3) - a
    e1, e2 = two[:, 1] - two[:, 0], two[:, 2] - two[:, 0]
    n = np.cross(e1, e2)
    det = -(d @ n.T)
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    s = a[:, None] - two[None, :, 0]
    c = np.cross(s, d[:, None])
    t, u, v = (s * n).sum(2) / det, (c * e2).sum(2) / det, -(c * e1).sum(2) / det
    return (t >= 0) & (t <= 1) & (u >= 0) & (v >= 0) & (u + v <= 1)


def within(p, two):
    """Whether the point p is inside the closed shell `two`."""
    way = unit(A([.0131, 1, .0173])) * 50
    return crossings(np.stack([p, p + way, p + way])[None], two)[0].sum() % 2 == 1


def nearest(p, two):
    """The way from each of the points p to the nearest place on the faces of `two`: the shortest one."""
    a, b, c = two[:, 0], two[:, 1], two[:, 2]
    n = np.cross(b - a, c - a)
    nn = (n * n).sum(1) + 1e-20
    w = p[:, None] - a[None]
    g, h = (np.cross(w, c - a) * n).sum(2) / nn, (np.cross(b - a, w) * n).sum(2) / nn
    ways = [np.where(((g >= 0) & (h >= 0) & (g + h <= 1))[..., None], a + g[..., None] * (b - a) + h[..., None] * (c - a), 1e3)]
    for u, v in ((a, b), (b, c), (c, a)):
        d = v - u
        t = (((p[:, None] - u) * d).sum(2) / ((d * d).sum(1) + 1e-20)).clip(0, 1)
        ways.append(u + d * t[..., None])
    best = min((w - p[:, None] for w in ways), key=lambda w: (w * w).sum(2).min())
    return best.reshape(-1, 3)[(best * best).sum(2).argmin()]


def gap(one, two, most):
    """The way `one` has to go to reach `two`: nothing if they touch, None if that is farther than `most`."""
    lo, hi = one.min((0, 1)) - most, one.max((0, 1)) + most
    if (two.max((0, 1)) < lo).any() or (two.min((0, 1)) > hi).any():
        return None
    close = two[((two.max(1) > lo) & (two.min(1) < hi)).all(1)]
    if not len(close):
        return None
    if crossings(one, close).any() or crossings(close, one).any() or within(one[0, 0], two) or within(two[0, 0], one):
        return np.zeros(3)
    points = lambda t: np.unique(np.concatenate([t.reshape(-1, 3), t.mean(1)]), axis=0)
    there, back = nearest(points(one), close), -nearest(points(close), one)
    way = min(there, back, key=np.linalg.norm)
    return way if np.linalg.norm(way) <= most else None


class Piece(Piece):
    """A floor's piece: what stands on the ground is cut level with it, and nothing is left hanging in the air."""
    painted = ("view", "sky", "land", "homes", "steam")  # A picture behind glass, in layers.

    def settle(self, held, most=.045, sink=.003):
        """Moves whatever touches nothing the last few millimetres, together with all that rests on it."""
        every = []
        for b in self.bits:
            if b[0] not in self.painted:
                b[2] = b[2].copy()
                every += [(b, np.unique(b[4][s]), b[4][s]) for s in shells(b[2], b[4])]
        shape = lambda i: every[i][0][2][every[i][2]]
        fixed = {i for i in range(len(every)) if held(shape(i))}
        wait, far, moved = set(range(len(every))) - fixed, {}, 0

        def flood(fresh, waiting, note=None):
            while fresh:
                by = fresh.pop()
                for i in list(waiting):
                    way = gap(shape(i), shape(by), most if note is not None else .002)
                    if way is None:
                        continue
                    if np.linalg.norm(way) < .0015:
                        waiting.discard(i)
                        fresh.append(i)
                    elif note is not None and (i not in note or np.linalg.norm(way) < np.linalg.norm(note[i])):
                        note[i] = way
        flood(list(fixed), wait, far)
        while wait:
            ready = [i for i in wait if i in far]
            if not ready:
                raise AssertionError("%s: %d shells hang free, one at %s" % (self.name, len(wait), shape(next(iter(wait))).mean((0, 1)).round(3)))
            i = min(ready, key=lambda k: np.linalg.norm(far[k]))
            rest = wait - {i}
            left = set(rest)
            flood([i], left)
            group = [i] + list(rest - left)
            step = far[i] * (1 + sink / np.linalg.norm(far[i]))
            for k in group:
                b, corners, _ = every[k]
                b[2][corners] += step
            moved += 1
            wait -= set(group)
            for k in group:
                far.pop(k, None)
            flood(group, wait, far)
        if moved:
            print("  settled", self.name, moved)

    def done(self, most=8000):
        half = ROOMS.get(self.name.replace("elevator_", ""))
        if half:
            self.settle(lambda t: t[..., 1].min() < .033 or t[..., 0].min() < .033 - half[0] or t[..., 2].min() < .033 - half[1])
            for b in self.bits:  # Its walls are the room's.
                b[2] = b[2].clip((-half[0], 0, -half[1]))
        elif min(b[2][:, 1].min() for b in self.bits if b[0] != "steam") > -.05:
            self.settle(lambda t: t[..., 1].min() < .033)
        if min(b[2][:, 1].min() for b in self.bits) > -.05:
            for b in self.bits:
                b[2][:, 1] = b[2][:, 1].clip(0)
        super().done(most)


def mix(a, b, k):
    """A color `k` of the way from a to b, as hex."""
    a, b = (np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) for c in (a, b))
    return "#%02X%02X%02X" % tuple(np.round(a + (b - a) * k).astype(int))


def puff(c, half, boxy=.45, rot=I3, lat=7, lon=12):
    """A stuffed box: boxy 1 is an egg, .2 nearly square."""
    e = np.linspace(-pi / 2, pi / 2, lat)[:, None]
    a = np.arange(lon)[None] * 2 * pi / lon + pi / lon

    def bend(v, k=boxy):
        return np.sign(v) * np.abs(v)**k
    ce, se, ca, sa = np.cos(e).clip(1e-6), np.sin(e), np.cos(a), np.sin(a)
    d = np.stack([bend(ce) * bend(ca), bend(se) * np.ones_like(a), bend(ce) * bend(sa)], -1)
    n = np.stack([bend(ce, 2 - boxy) * bend(ca, 2 - boxy), bend(se, 2 - boxy) * np.ones_like(a), bend(ce, 2 - boxy) * bend(sa, 2 - boxy)], -1)
    pos, nor, idx = rings(d * A(half, float), unit(n / A(half, float)))
    return pos @ rot.T + A(c, float), nor @ rot.T, idx


def leaf(root, way, long, wide, fat=.35, lat=5, lon=6):
    """A plump leaf from its root along `way`."""
    way = unit(A(way, float))
    side = unit(np.cross(way, Y) + 1e-6)
    rot = np.stack([side, way, np.cross(side, way)], 1)
    return ball(A(root, float) + way * long * .46, (wide / 2, long / 2, wide * fat / 2), lat, lon, rot)


def aim(yaw, lift):
    return A([cos(yaw) * cos(lift), sin(lift), sin(yaw) * cos(lift)])


def grown(p, n):
    """Leaves are lighter toward their tips and where they face up."""
    y = p[:, 1]
    t = (y - y.min()) / max(np.ptp(y), 1e-6)
    return .80 + .28 * t + .06 * n[:, 1]


def rosette(p, c, r, colors, rows=((7, .35), (5, .95)), wide=.55, fat=.35, twist=0.0, lat=4):
    """A low plant: rings of leaves, the inner ones steeper."""
    for k, (count, lift) in enumerate(rows):
        for i in range(count):
            yaw = 2 * pi * (i + k * .5) / count + twist
            long = r * (1.05 - .22 * k)
            p.put(colors[(i + k) % len(colors)], leaf(c, aim(yaw, lift + .08 * sin(i * 2.1)), long, long * wide, fat, lat, 5), "satin", tint=grown, vary=.05)


def pot(p, at, r=.12, h=.18, color=CLAY, soil=True, sides=12):
    with p.on(at):
        p.put(color, turn(crisp([(0, 0), (r * .68, 0), (r * .92, h * .78), (r, h * .78), (r, h), (r * .84, h), (r * .80, h * .86)], .006), sides), "satin", tint=soft)
        if soil:
            p.put(SOIL, ball((0, h * .84, 0), (r * .86, r * .18, r * .86), 4, sides), "cloth")


def bush(p, at, r, h, colors, count=9, seed=1):
    """A potted succulent: stems of plump leaves."""
    rng = np.random.default_rng(seed)
    for i in range(count):
        yaw = 2 * pi * i / count * 2.4 + rng.uniform(-.2, .2)
        lift = rng.uniform(.55, 1.35)
        p.put(colors[i % len(colors)], leaf(at, aim(yaw, lift), h * rng.uniform(.7, 1.0), r * rng.uniform(.42, .58), .55, 4, 5), "satin", tint=grown)


def rug(p, c, half, bands, n=36, wave=0.0, high=.024):
    """A thick oval rug: `bands` are (share of the radius, color) from the middle out."""
    a = np.arange(n) * 2 * pi / n
    rim = 1 + wave * np.cos(a * n / 2)

    def ring(s, y, k=1.0):
        w = s * (1 + (rim - 1) * k)
        return np.stack([c[0] + half[0] * w * np.cos(a), np.full(n, y), c[1] + half[1] * w * np.sin(a)], -1)
    low = 0.0
    for i, (share, color) in enumerate(bands):
        last = i == len(bands) - 1
        rows = [ring(low, high, low), ring((low + share) / 2, high + .003, share), ring(share, high, share)]
        if last:
            rows[-1:] = [ring(share - .012, high), ring(share, high * .5), ring(share, 0)]
        pos, nor, idx = sheet(np.stack(rows)[::-1], True)
        nor = np.where((nor[:, 1] < 0)[:, None], -nor, nor)
        p.put(color, (pos, nor, idx), "cloth", tint=lambda q, m: 1.0 + .05 * np.sin(q[:, 0] * 31 + q[:, 2] * 23))
        low = share


def mat(p, c, size, colors, rot=0.0, high=.022):
    """A square rug: a field, a stripe at each end, and a fringe."""
    with p.on((c[0], 0, c[1]), turned(rot)):
        p.put(colors[0], cut(rbox((0, 0, 0), (size[0], high * 2, size[1]), .012), (-9, 0, -9), (9, 9, 9)), "cloth", tint=soft)
        for s in (-1, 1):
            for k, t in enumerate((.42, .34)):
                p.put(colors[1 + k % (len(colors) - 1)], rbox((s * size[0] * t, high * .7, 0), (size[0] * .035, high * 1.7, size[1] * .985), .006), "cloth")
            for i in range(int(size[1] / .09)):
                z = -size[1] / 2 + .045 + i * .09
                p.put(WHITE, rbox((s * (size[0] / 2 + .03), .008, z), (.09, .016, .035), .006), "cloth")


def trunk(p, c, size, color, trim=BRASS, kind=0, rot=I3):
    """A trunk seen from the front: two straps, a latch, a handle, and a lid line."""
    w, h, d = size
    dark = mix(color, "#2A1620", .42)
    with p.on(c, rot):
        p.put(color, rbox((0, h / 2, 0), (w, h, d), .025), "satin", tint=soft, vary=.05)
        z = d / 2
        if kind % 3 == 0:
            for s in (-1, 1):
                p.put(dark, rbox((s * w * .28, h / 2, 0), (.045, h + .012, d + .014), .006), "satin")
        elif kind % 3 == 1:
            for sx in (-1, 1):
                for sy in (0, 1):
                    p.put(trim, puff((sx * (w / 2 - .030), .030 + sy * (h - .06), z - .012), (.036, .036, .020), .4, I3, 4, 8), "metal")
        else:
            p.put(dark, rbox((0, h * .66, 0), (w + .012, .032, d + .012), .006), "satin")
        p.put(trim, rbox((0, h * .64, z + .004), (.055, .075, .02), .006), "metal")
        p.put(dark, sweep([(-.065, h * .40, z - .004), (-.050, h * .34, z + .022), (.050, h * .34, z + .022), (.065, h * .40, z - .004)], .011, None, 5, Z), "satin")


def bowed(r, profile, half, n=18, mid=(0, 0)):
    """A curved counter's face: a (out, y) profile bent round a circle of radius r, bowed toward +Z, its ends closed."""
    a = np.linspace(-half, half, n)
    pr = A(profile, float)
    g = np.stack([np.stack([mid[0] + (r + o) * np.sin(a), np.full(n, y), mid[1] + (r + o) * np.cos(a)], -1) for o, y in pr])
    loop_ = np.concatenate([g, g[:1]])
    # One flat strip an edge, so that every edge of the counter stays crisp.
    out = []
    centre = pr.mean(0)
    for i in range(len(loop_) - 1):
        e = pr[(i + 1) % len(pr)] - pr[i]
        m = A([e[1], -e[0]])
        if m @ ((pr[i] + pr[(i + 1) % len(pr)]) / 2 - centre) < 0:
            m = -m
        m = m / max(np.linalg.norm(m), 1e-9)
        nor = np.tile(np.stack([m[0] * np.sin(a), np.full(n, m[1]), m[0] * np.cos(a)], -1), (2, 1))
        idx = []
        for j in range(n - 1):
            idx += [(j, j + 1, n + j), (j + 1, n + j + 1, n + j)]
        out.append((loop_[i:i + 2].reshape(-1, 3), nor, A(idx)))
    for end, s in ((0, -1), (n - 1, 1)):
        q = g[:, end]
        way = s * A([cos(a[end]), 0, -sin(a[end])])
        idx = A([(0, j, j + 1) for j in range(1, len(q) - 1)])
        nor = np.tile(way, (len(q), 1))
        out.append((q, nor, idx))
    return out


def cutout(points, z):
    """A flat cut-out facing +Z, for a view: a convex outline and one depth."""
    o = A(points, float)
    pos = np.c_[np.r_[o, o.mean(0)[None]], np.full(len(o) + 1, z)]
    nor = np.tile(Z, (len(pos), 1)).astype(float)
    k = len(o)
    return pos, nor, A([(i, (i + 1) % k, k) for i in range(k)])


def brow(half, spring, rise, n=20, low=0.0):
    """A window's outline: straight sides and a flat round top."""
    a = np.linspace(pi, 0, n + 1)
    return A([(-half, low)] + [(half * cos(t), spring + rise * sin(t)) for t in a] + [(half, low)])
