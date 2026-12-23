"""What the slowest elevator's five floors and top room are made of besides brass: cushions, leaves, towels,
trunks, rugs and the view out of a window. In meters, x right, y up, the front at +Z."""
from math import sqrt

from prop541a_kit import *
from prop491_kit import folded

SOIL, SOIL_LIT, CLAY = "#5B3A2E", "#7A5040", "#C8704A"
LEAVES = ["#6FAE45", "#8FC957", "#4F9240", "#B4DC72"]
WHITE, LINEN = "#FBF5E8", "#EBDCC2"


class Piece(Piece):
    """A floor's piece: what stands on the ground is cut level with it."""

    def done(self, most=8000):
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
