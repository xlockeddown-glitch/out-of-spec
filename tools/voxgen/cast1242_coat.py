"""Slice 1242: the lab coat of Mika, Timo and Tuss, cut new for each of them by `cast1242_wear.py`.

A coat is two thick halves that meet in a back seam, with a collar, lapels, pockets and full sleeves. The back seam
opens into one vent under the hips. Every sheet of cloth is closed: it has an inside, an outside and a round edge.
Under the hips the cloth belongs to seven bones (`BONES`), so that in the game its front lies over a raised thigh and
its back follows a leg that goes back.
"""
import numpy as np

A = np.array
BONES = ("Body", "FrontLeft", "FrontRight", "BackLeft", "BackRight", "SideLeft", "SideRight")
CLOTH, TRIM, LINING, BUTTON, PATCH, STITCH = "FFF9ED", "F3EBDD", "DED3BE", "6B4732", "C66240", "F1DFC0"
GAP = .013
DYED_GAP = .012  # A coat in a personal color lies over the white one.
HALF = .0065     # half the thickness of the cloth, and of its hems
HEM = .0100
HEM_WIDE = .030
TURNS = 1 - np.cos(A([0, .5, 1]) * np.pi / 2)  # how the edge of a sheet rounds off
ROUND = np.sin(A([0, .5, 1]) * np.pi / 2)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def shaded(p, t):
    """Smooth normals of a closed mesh, by the area of its faces."""
    face = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    n = np.zeros_like(p)
    for k in range(3):
        np.add.at(n, t[:, k], face)
    keep = np.linalg.norm(face, axis=1) > 1e-12
    return p, unit(n), t[keep]


def spread(many, edge):
    """Places from 0 to 1 with a few close ones at both ends, where the edge rounds off, and how thick it is at each."""
    near = TURNS * min(edge, .45)  # on a stitch the two round edges would pass each other
    return np.r_[near, np.linspace(near[-1], 1 - near[-1], many + 2)[1:-1], 1 - near[::-1]], np.r_[ROUND, np.ones(many), ROUND[::-1]]


def sheet(at, rows, cols, long, wide, half, out):
    """A thick piece of cloth: `at(u, v)` is its middle, for u down and v across from 0 to 1. `half` is half its thickness,
    a number or a function of u and v. `out(points)`: which way is outside."""
    u, thin_u = spread(rows, HALF / long)
    v, thin_v = spread(cols, HALF / wide)
    u, v = (g for g in np.meshgrid(u, v, indexing="ij"))
    g = at(u, v)
    e = 1e-3
    n = unit(np.cross(at(np.minimum(u + e, 1), v) - at(np.maximum(u - e, 0), v), at(u, np.minimum(v + e, 1)) - at(u, np.maximum(v - e, 0))))
    flip = np.sign((n * out(g)).sum(-1).sum())
    h = (half(u, v) if callable(half) else half) * np.minimum(thin_u[:, None], thin_v[None])
    r, c = h.shape
    top = np.arange(r * c).reshape(r, c)
    edge = np.ones((r, c), bool)
    edge[1:-1, 1:-1] = False
    low = np.where(edge, top, top + r * c)
    p = np.concatenate([(g + n * (h * s * flip)[..., None]).reshape(-1, 3) for s in (1, -1)])
    faces = []
    for ids, way in ((top, flip), (low, -flip)):
        a, b, d, f = ids[:-1, :-1].ravel(), ids[1:, :-1].ravel(), ids[:-1, 1:].ravel(), ids[1:, 1:].ravel()
        two = np.vstack([np.c_[a, b, d], np.c_[d, b, f]])
        faces.append(two if way > 0 else two[:, ::-1])
    t = np.vstack(faces)
    used, t = np.unique(t, return_inverse=True)
    return shaded(p[used], t.reshape(-1, 3))


def turned(profile, a, axes, sides=22):
    """A profile of (along, radius) turned about the bone from `a`. Both its ends lie on the bone."""
    prof = A(profile, float)
    ways = np.arange(sides) * 2 * np.pi / sides
    along, r = prof[:, 0], prof[:, 1]
    p = np.stack([np.outer(r, np.cos(ways)), np.repeat(-along[:, None], sides, 1), np.outer(r, np.sin(ways))], -1).reshape(-1, 3) @ axes + a
    i = (np.arange(len(prof) - 1)[:, None] * sides + np.arange(sides)).ravel()
    j = (np.arange(len(prof) - 1)[:, None] * sides + (np.arange(sides) + 1) % sides).ravel()
    t = np.vstack([np.c_[i, j, i + sides], np.c_[j, j + sides, i + sides]])
    p, n, t = shaded(p, t)
    if (n[2 * sides:3 * sides] * (p[2 * sides:3 * sides] - a - (along[2] * -axes[1]))).sum() < 0:
        n, t = -n, t[:, ::-1]
    n[np.linalg.norm(n, axis=1) < .5] = axes[1]
    return p, n, t


class Coat:
    """The coat of one body. `trunk`: its reach (`cast1242_wear.Trunk`). `at`: its joints. `more`: how much wider it is cut."""

    def __init__(self, trunk, at, more=0.0, tail=None):
        self.hip, self.hem = at["leg_r"][1], at["shin_r"][1] - .012
        self.top = at["arm_r"][1] + .062
        self.more, self.tail = more, tail
        self.tall = np.linspace(self.hem, self.top, 140)
        ways = np.arange(97) * 2 * np.pi / 96
        row = trunk.level(self.tall)[0]
        reach = A([trunk.look(np.full(97, r), ways - np.pi / 2) for r in row])
        self.mid = trunk.middle(row)
        under = self.tall < self.hip
        at_hip = np.argmin(np.abs(self.tall - self.hip))
        # It hangs from the widest place over it, and from the hips it flares.
        hung = np.maximum.accumulate(reach[::-1])[::-1]
        reach = reach * .35 + hung * .65
        fall = (self.hip - self.tall[under]) / (self.hip - self.hem)
        reach[under] = reach[at_hip] * (1 + .13 * fall[:, None])
        self.mid[under] = self.mid[at_hip]
        for _ in range(6):
            pad = np.vstack([reach[:1], reach, reach[-1:]])
            reach = (pad[:-2] + 2 * reach + pad[2:]) / 4
            ring = reach[:, :-1]
            ring = (np.roll(ring, 1, 1) + 2 * ring + np.roll(ring, -1, 1)) / 4
            reach = np.c_[ring, ring[:, :1]]
            pad = np.r_[self.mid[0], self.mid, self.mid[-1]]
            self.mid = (pad[:-2] + 2 * self.mid + pad[2:]) / 4
        self.reach = (reach + reach[:, ::-1]) / 2 + GAP + more
        # How far down the cloth runs from the neck, over the slope of the shoulder, each way round.
        p = self.at(self.tall[:, None], ways[None])
        run = np.r_[np.zeros((1, 97)), np.cumsum(np.linalg.norm(np.diff(p[::-1], axis=0), axis=-1), 0)]
        self.far = np.linspace(0, run[-1].min(), 120)
        self.drops = A([np.interp(self.far, run[:, j], self.tall[::-1]) for j in range(97)]).T
        self.long = run.mean(1)
        self.chest = at["arm_r"][1] - .55 * (at["arm_r"][1] - self.hip)  # where the lapels end
        self.vent = self.hip - .035
        if tail is not None:
            self.vent = min(self.vent, tail[1] - .05)

    def r(self, y, a):
        i = np.clip((y - self.hem) / (self.top - self.hem) * 139, 0, 138.999)
        j = (a / (2 * np.pi) % 1) * 96
        m, k = i.astype(int), j.astype(int)
        s, t = i - m, j - k
        g = self.reach
        return (g[m, k] * (1 - t) + g[m, k + 1] * t) * (1 - s) + (g[m + 1, k] * (1 - t) + g[m + 1, k + 1] * t) * s

    def at(self, y, a, off=0.0):
        """The cloth at a height and a way round: 0 is the front, pi the back, a positive one is at +x."""
        r = self.r(y, a) + off
        return np.stack([np.sin(a) * r, y + 0 * r, np.interp(y, self.tall, self.mid) - np.cos(a) * r], -1)

    def down(self, u):
        """The height at a share of the way from the neck to the hem."""
        u = u * (1.5 - .5 * u)  # with more rows near the hem, for its round corners
        return np.interp(u * self.long[-1], self.long, self.tall[::-1])

    def drop(self, s, a):
        """The height `s` down the cloth from the neck, at a way round."""
        i = np.clip(s / self.far[-1] * 119, 0, 118.999)
        j = a / (2 * np.pi) % 1 * 96
        m, k = i.astype(int), j.astype(int)
        b, c, g = i - m, j - k, self.drops
        return (g[m, k] * (1 - c) + g[m, k + 1] * c) * (1 - b) + (g[m + 1, k] * (1 - c) + g[m + 1, k + 1] * c) * b

    def aside(self, turn, y):
        """How far from the middle the cloth is, `turn` degrees round from the front."""
        return float(self.at(A([y]), np.radians(A([turn])))[0, 0])

    def out(self, p):
        return p - np.stack([0 * p[..., 0], p[..., 1], np.interp(p[..., 1], self.tall, self.mid)], -1)

    def way(self, x, y):
        """The way round where the front of the cloth is `x` from the middle."""
        a = np.zeros(np.broadcast(x, y).shape)
        for _ in range(12):
            a = np.arcsin(np.clip(x / self.r(y, a), -.98, .98))
        return a

    def opening(self, y):
        """How far the front edge is from the middle: a V down to the chest, then nearly straight, with a round corner."""
        neck = self.r(A([self.top]), A([1.0]))[0] * .80
        x = np.interp(y, [self.hem, self.chest], [.066, .050])
        x = x + (neck - .050) * np.clip((y - self.chest) / (self.top - self.chest), 0, 1) ** 1.35
        corner = .05
        low = np.clip((self.hem + corner - y) / corner, 0, 1)
        return x + corner * (1 - np.sqrt(np.maximum(1 - low ** 2, 0)))

    def front(self, side, x, y, off=0.0):
        """The cloth of the front on one side (1 or -1), `x` from the middle."""
        return self.at(y, side * self.way(x, y), off)

    def half(self, side):
        def at(u, v):
            y = self.down(u)
            a = self.way(self.opening(y), y)
            vent = .016 * np.clip((self.vent - y) / (self.vent - self.hem), 0, 1) ** .7 / self.r(y, np.pi + 0 * y)
            return self.at(y, side * (a + v * (np.pi - vent - a)))

        def half(u, v):
            # A hem runs round the edge of the cloth, and stands a little higher than it.
            y = self.down(u)
            edge = np.minimum(y - self.hem, v * .40)
            edge = np.where(y < self.vent, np.minimum(edge, (1 - v) * .40), edge)
            return HALF + (HEM - HALF) * (1 - smooth(HEM_WIDE - .004, HEM_WIDE + .002, edge))
        return sheet(at, 32, 20, self.long[-1], .40, half, self.out)

    def lapel(self, side):
        high = self.top - .034
        long = high - self.chest

        def at(u, v):
            # Its top edge runs up and out to the point, and its outer edge down to the chest.
            wide = .056 * np.sin(np.pi * .5 * np.clip(1 - u, 0, 1) ** .8) * smooth(-.6, .12, u)
            y = high - u * long + .012 * v * (1 - u) ** 3
            return self.front(side, self.opening(y) - .005 + v * np.maximum(wide, .006), y, HEM + .0065)
        return sheet(at, 11, 3, long, .05, .0055, self.out)

    def collar(self):
        edge = self.way(self.opening(A([self.top])), A([self.top]))[0]
        deep = .050

        def at(u, v):
            # It starts on the lapels, goes round the back of the neck, and stands up a little at its fold.
            a = np.pi + (v * 2 - 1) * (np.pi - edge + .05 - .12 * u)
            s = u * deep
            return self.at(self.drop(s, a), a, HEM + .0075) + (1 - u[..., None]) ** 2 * A([0, .014, 0])
        return sheet(at, 4, 28, deep, .5, .0065, self.out)

    def underlap(self):
        """Cloth behind the back seam and the vent."""
        high, low = self.top - .03, self.hem + .008

        def at(u, v):
            y = high - u * (high - low)
            return self.at(y, np.pi + (v * 2 - 1) * .045 / self.r(y, np.pi + 0 * y), -HEM - .0035)
        return sheet(at, 12, 1, high - low, .09, .004, self.out)

    def patch(self, side, x, y, w, h, off, half=.0045, tip=0.0, rows=3, cols=3, belly=0.0):
        """A rounded piece on the front, its middle at `x`, `y`."""
        def at(u, v):
            a, b = v * 2 - 1, u * 2 - 1
            # A square that is pulled in at its corners.
            px, py = a * np.sqrt(1 - .22 * b * b * a * a), -b * np.sqrt(1 - .22 * a * a * b * b)
            return self.front(side, x + px * w / 2, y + py * h / 2 - tip * (1 - np.abs(a)) * u, off + belly * (1 - a * a) * smooth(0, .5, u))
        return sheet(at, rows, cols, h, w, half, self.out)

    def button(self, side, x, y, r=.011):
        c = self.front(side, A([x]), A([y]), HEM + .002)
        out = unit(self.out(c))[0]
        across = unit(np.cross(out, [0, 1, 0]))
        return turned([(-.004, 0), (-.004, r * .7), (-.002, r), (.002, r), (.005, r * .8), (.0035, r * .45), (.003, 0)], c[0],
                      A([across, -out, np.cross(across, -out)]), 12)

    def panels(self):
        """Left half, right half and back, each as (color, points, normals, triangles)."""
        left, right, back = ([] for _ in range(3))
        low = self.hip - .045
        out = self.aside(46, low)
        for into, side in ((left, -1), (right, 1)):
            into.append((CLOTH, *self.half(side)))
            into.append((TRIM, *self.lapel(side)))
            into.append((TRIM, *self.patch(side, out, low, .078, .074, HALF + .004, belly=.004)))
            into.append((CLOTH, *self.patch(side, out, low + .034, .086, .022, HALF + .0105, rows=1, half=.005)))
        y = self.chest + .040
        x = self.aside(40, y)
        right.append((TRIM, *self.patch(1, x, y, .056, .056, HALF + .0035, belly=.002)))
        for k in range(2):
            right.append((BUTTON, *self.button(1, self.opening(A([y]))[0] + .016, self.chest - .03 - k * .075)))
        back.append((TRIM, *self.collar()))
        back.append((LINING, *self.underlap()))
        return left, right, back

    def mended(self):
        """The one small patch where a stain was, with four stitches. Only the white coat has it."""
        y = self.hem + .062
        x = self.aside(58, y)
        out = [(PATCH, *self.patch(-1, x, y, .042, .040, HALF + .002, half=.003))]
        for dx, dy, w, h in ((-.46, 0, .012, .0045), (.46, 0, .012, .0045), (0, -.46, .0045, .012), (0, .46, .0045, .012)):
            out.append((STITCH, *self.patch(-1, x + dx * .040, y + dy * .038, w, h, HALF + .0045, half=.0018, rows=1, cols=1)))
        return out

    def weights(self, p):
        """Which bones a corner follows, and how much."""
        x, y = p[:, 0], p[:, 1]
        z = p[:, 2] - np.interp(y, self.tall, self.mid)
        a = np.abs(np.arctan2(x, -z))
        low = smooth(self.hip + .005, self.hip - .115, y)
        if self.tail is not None:
            low = low * smooth(.05, .13, np.linalg.norm(p - self.tail, axis=1))
        aside = smooth(np.radians(35), np.radians(75), a) * smooth(np.radians(155), np.radians(115), a)
        ahead = np.where(a < np.pi / 2, 1 - aside, 0)
        behind = np.where(a < np.pi / 2, 0, 1 - aside)
        right = np.clip(.5 + x / .03, 0, 1)
        w = np.c_[1 - low, low * ahead * (1 - right), low * ahead * right, low * behind * (1 - right), low * behind * right, low * aside * (1 - right), low * aside * right]
        order = np.argsort(-w, 1)[:, :4]
        w = np.take_along_axis(w, order, 1)
        w = w / w.sum(1, keepdims=True)
        return np.where(w > 0, order, 0), w


def sleeve(upper, fore, more=0.0):
    """The two pieces of a sleeve round the bones `upper` and `fore` (`cast1242_wear.Bone`)."""
    def most(bone, t0, t1):
        rows = np.linspace(t0, t1, 9)
        return max(np.percentile(bone.look(np.full(24, t), np.arange(24) * np.pi / 12), 96) for t in rows)
    gap = .010 + more
    root, arm = most(upper, 0, .25) + gap + .010, most(upper, .5, 1) + gap
    elbow = max(arm, most(fore, 0, .3) + gap)
    wrist = most(fore, .7, .9) + gap + .004
    turn = np.linspace(0, np.pi / 2, 7)
    L = upper.long
    first = [(-root * np.cos(k), root * np.sin(k)) for k in turn]
    for t in np.linspace(0, 1, 9)[1:-1]:
        # Soft folds over the elbow.
        fold = .0035 * np.sin((t - .55) / .45 * 3 * np.pi) * smooth(.5, .7, t) * smooth(1.02, .9, t)
        first.append((t * L, root + (elbow - root) * smooth(0, 1, t ** .8) + fold))
    first += [(L + elbow * np.sin(k), elbow * np.cos(k)) for k in turn]
    M, r0 = fore.long, elbow - .0015
    end, wide = M * .90, .046
    second = [(-r0 * np.cos(k), r0 * np.sin(k)) for k in turn]
    for t in np.linspace(0, 1, 8)[1:]:
        s = t * (end - wide)
        fold = .003 * np.sin(t * 4 * np.pi) * smooth(.55, .1, t)
        second.append((s, r0 + (wrist - r0) * smooth(0, 1, t) + fold))
    thick = .0095
    s = end - wide
    cuff = [(s + .006, wrist - .005), (s - .001, wrist - .002), (s - .005, wrist + thick * .3), (s - .005, wrist + thick * .7), (s - .001, wrist + thick), (s + .010, wrist + thick + .001), (end - .010, wrist + thick + .002),
            (end - .002, wrist + thick), (end, wrist + thick * .35), (end - .002, wrist - .004), (end - .012, wrist - .007), (end - .040, wrist - .008), (end - .042, 0)]
    return (turned(first, upper.a, upper.axes), turned(second + [(s + .002, wrist * .5), (s + .002, 0)], fore.a, fore.axes),
            turned([(s + .004, 0), (s + .004, wrist * .6)] + cuff[1:], fore.a, fore.axes))
