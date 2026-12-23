"""Carpentry for the Pucker Lake props: soft-edged boards, poles, stones, canopies, towels and rings.
Boards are made straight from their edges, so a plank costs 60 triangles and still catches the light.
Everything is in meters, x right, y up, the front at -Z, like cast_sculpt.py."""
from cast_sculpt import *

I3 = np.eye(3)
FWD = pitch(-pi / 2)  # a lathe's top looks to the front
SIDE = spin(-pi / 2)  # a lathe's top looks to +X
WHITE, CREAM, CORAL, TEAL, SUN = "#F6EEDF", "#EFDDBB", "#CF5F50", "#3F9290", "#E9B24A"
WOOD, WOOD_LIT, WOOD_DARK, ROPE = "#A9744A", "#C08E5E", "#7A5136", "#D9BB88"
STEEL, STEEL_DARK, RUST, RUST_LIT = "#8A9296", "#59636A", "#A9552F", "#C97A45"


def dim(color, k):
    """The same color, k times as bright."""
    r = (A(hex_rgb(color), float) * k).clip(0, 255).astype(int)
    return "#%02X%02X%02X" % tuple(r)


def mix(a, b, k):
    a, b = (A(hex_rgb(c)) / 255 if isinstance(c, str) else c for c in (a, b))
    return a + (b - a) * np.clip(k, 0, 1)[:, None]


def slab(c, size, r=.012, rot=I3, warp=None, rows=0):
    """A board with softened edges, its long way found by itself. `rows` more cuts along it for `warp` to bend."""
    h = A(size, float) / 2
    r = min(r, h.min() * .8)
    k = int(np.argmax(h))
    a, b = [(1, 2), (2, 0), (0, 1)][k]
    ha, hb, u = h[a], h[b], r
    ring = A([(ha, u - hb), (ha, hb - u), (ha - u, hb), (u - ha, hb), (-ha, hb - u), (-ha, u - hb), (u - ha, -hb), (ha - u, -hb)])
    face = A([(1, 0), (1, 0), (0, 1), (0, 1), (-1, 0), (-1, 0), (0, -1), (0, -1)])
    long = np.r_[-h[k], -h[k] + u, np.linspace(-h[k] + u, h[k] - u, rows + 2)[1:-1], h[k] - u, h[k]]
    pos, nor = np.zeros((len(long), 8, 3)), np.zeros((len(long), 8, 3))
    for i, at in enumerate(long):
        end = i in (0, len(long) - 1)
        q = ring - np.sign(ring) * u * .8 * end
        pos[i, :, k], pos[i, :, a], pos[i, :, b] = at, q[:, 0], q[:, 1]
        if end:
            nor[i, :, k] = np.sign(at)
        else:
            nor[i, :, a], nor[i, :, b] = face[:, 0], face[:, 1]
    if warp is not None:
        pos = warp(pos.reshape(-1, 3)).reshape(pos.shape)
    return rings(pos @ rot.T + A(c, float), nor @ rot.T, True)


def across(a, b):
    """A turn whose Y runs from a to b."""
    y = unit(A(b, float) - A(a, float))
    x = unit(np.cross(y, Z if abs(y[2]) < .9 else X))
    return np.column_stack([x, y, np.cross(x, y)])


def beam(a, b, wide, deep, r=.012):
    """A board from a to b, `wide` across the front."""
    a, b = A(a, float), A(b, float)
    return slab((a + b) / 2, (wide, np.linalg.norm(b - a), deep), r, across(a, b))


def pole(a, b, r0, r1=None, sides=9):
    a, b = A(a, float), A(b, float)
    r1 = r0 if r1 is None else r1
    d = unit(b - a)
    e = min(r0, r1) * .35
    return sweep([a, a + d * e, b - d * e, b], [r0 * .72, r0, r1, r1 * .72], None, sides, Z if abs(d[2]) < .8 else X)


def rope(points, r, steps=4, sides=5, normal=Y):
    return sweep(smooth_path(A(points, float), steps), r, None, sides, normal)


def wrap(c, r, thick, turns=3, rot=I3, sides=14):
    """Rope wound round a post: a few soft hoops, one on the other."""
    out = []
    for i in range(turns):
        y = (i - (turns - 1) / 2) * thick * 1.75
        a = np.linspace(0, 2 * pi, sides + 1)
        p = np.c_[r * np.cos(a), np.full(sides + 1, y), r * np.sin(a)] @ rot.T + A(c)
        out.append(loop(p, thick, sides=5, normal=rot @ Y))
    return out


def hoop(c, r, thick, rot=I3, n=24, sides=5, depth=None):
    a = np.linspace(0, 2 * pi, n + 1)
    return loop(np.c_[r * np.cos(a), 0 * a, r * np.sin(a)] @ rot.T + A(c), thick, depth, sides, rot @ Y)


def stone(c, half, seed=0, boxy=.62, lat=7, lon=11, rough=.05, rot=I3):
    """A worn stone: a soft box, no two alike."""
    rng = np.random.default_rng(seed)
    f = rng.normal(size=(4, 3)) * 1.5
    ph = rng.random(4) * 6
    e = np.linspace(-pi / 2, pi / 2, lat)[:, None]
    a = np.arange(lon)[None] * 2 * pi / lon + rng.random()
    d = np.stack([np.cos(e) * np.cos(a), np.sin(e) * np.ones_like(a), np.cos(e) * np.sin(a)], -1)
    p = np.sign(d) * np.abs(d)**boxy
    p = p * (1 + rough * np.sin(d @ f.T * 1.6 + ph).sum(-1, keepdims=True) / 1.6)
    g = p * A(half, float)
    g[0], g[-1] = g[0].mean(0), g[-1].mean(0)
    pos, nor, idx = sheet(g, True, -Y, Y, (0, 0, 0))
    return pos @ rot.T + A(c, float), nor @ rot.T, idx


def torus(who, part, colors, c, big, fat, rot=I3, bands=8, per=4, sides=10, finish="satin", squash=1.0, puff=0.0):
    """A ring painted in bands. `puff`: how much each band swells between its seams."""
    b = np.linspace(0, 2 * pi, sides + 1)[:-1]
    for i in range(bands):
        q = np.linspace(0, 1, per + 1)
        a = (i + q) * 2 * pi / bands
        f = fat * (1 + puff * (np.sin(pi * q)**.6 - 1))[:, None]
        way = np.c_[np.cos(a), 0 * a, np.sin(a)]
        g = way[:, None] * (big + f * np.cos(b))[..., None] + Y * (f * np.sin(b) * squash)[..., None]
        n = way[:, None] * np.cos(b)[None, :, None] + Y * np.sin(b)[None, :, None] / squash
        pos, nor, idx = rings(g, n)
        who.add(part, colors[i % len(colors)], (pos @ rot.T + A(c), nor @ rot.T, idx), finish)


def striped(who, part, grid, thick, colors, finish="cloth", tint=None):
    """A cloth whose columns each have a color."""
    pos, nor, idx = cloth(grid, thick)
    c = len(colors)
    k = np.arange(len(pos)) % (2 * c)
    paint = A([A(hex_rgb(h)) / 255 for h in colors])[np.where(k < c, k, 2 * c - 1 - k)]
    who.add(part, colors[0], (pos, nor, idx), finish, lambda p, n: paint)


def stripes(half, bands, main, second, edge=.0012):
    """Columns from -half to half with sharp stripes: `bands` are (from, to) in shares of half."""
    u, c = [-1.0], [main]
    for a, b in bands:
        u += [a - edge / half, a + edge / half, b - edge / half, b + edge / half]
        c += [main, second, second, main]
    return A(u + [1.0]) * half, c + [main]


def canopy(who, part, colors, c, r, high, panels=10, rot=I3, valance=.12, under=.62, sag=.05, seed=1, finish="cloth"):
    """An open umbrella's cloth, apex at c + high: panels in turn, a scalloped hem, and its own shaded lining."""
    rng = np.random.default_rng(seed)
    q = np.linspace(-1, 1, 5)
    s = A([.03, .28, .52, .77, 1.0])
    drop = rng.uniform(.8, 1.2, panels)
    for i in range(panels):
        a = (i + .5 + q * .5) * 2 * pi / panels
        belly = 1 - q * q
        rows = []
        for t in s:
            rad = r * t * (1 - .035 * belly * t)
            y = high * (1 - t**1.75) - sag * r * belly * t * t
            rows.append(np.stack([rad * np.cos(a), y, rad * np.sin(a)], -1))
        for v, out in ((.55, .010), (1.0, .002)):
            rad = r * (1 - .035 * belly) + out
            y = -sag * r * belly - v * valance * drop[i] * (.50 + .62 * belly**.6)
            rows.append(np.stack([rad * np.cos(a), y, rad * np.sin(a)], -1))
        g = np.stack(rows)
        inner = g * [.988, 1, .988] - [0, .010, 0]
        light = np.repeat([1.04, 1.03, 1.0, .98, .95, .90, .86], 5)
        light = light * rng.uniform(.96, 1.03)
        mid = A([0, -1.5 * high - .4, 0])
        for grid, k, way in ((g, light, 1), (inner, light * under, -1)):
            pos, nor, idx = sheet(grid, False)
            if ((pos - mid) * nor).sum() * way < 0:
                nor = -nor
            who.add(part, colors[i % len(colors)], (pos @ rot.T + A(c), nor @ rot.T, idx), finish, lambda p, n, k=k: k)


def furled(who, part, colors, a, b, r, panels=10):
    """The same cloth put away: soft pleats round the pole from a up to b, and a tie."""
    q = np.arange(panels * 4) * 2 * pi / (panels * 4)
    grid = []
    for t in (0, .06, .30, .42, .50, 1):
        fat = r * np.interp(t, [0, .06, .30, .42, .50, .75, 1], [.80, 1.0, .92, .60, .74, .55, .16])
        w = fat * (1 + .20 * np.cos(q * panels) * (1 - .7 * t)) + .008
        at = q + t * .55
        grid.append(np.stack([w * np.cos(at), np.full_like(q, a + (b - a) * t) - .035 * (t == 0) * (1 + np.cos(q * panels)), w * np.sin(at)], -1))
    pos, nor, idx = sheet(np.stack(grid), True, None, None, (0, (a + b) / 2, 0))
    k = (np.arange(len(pos)) % len(q)) // 4 % len(colors)
    paint = A([A(hex_rgb(h)) / 255 for h in colors])[k] * (.86 + .18 * np.cos((np.arange(len(pos)) % len(q)) * pi / 2))[:, None]
    who.add(part, colors[0], (pos, nor, idx), "cloth", lambda p, n: paint)
    who.add(part, dim(colors[0], .6), turn([(.01, a + .004), (r * .75, a + .004)][::-1], 14), "cloth")
    who.add(part, ROPE, wrap((0, a + (b - a) * .42, 0), r * .66, .014, 1))


def folded(who, part, at, size, main, second, bands, rot=I3):
    """One towel, folded in three, never opened: the round fold to the front."""
    w, h, d = A(size) / 2
    prof = A([(h, d), (h, -d + h * .8), (h * .55, -d), (.12 * h, -d + h * .42), (-h * .45, -d), (-h, -d + h * .8), (-h, d), (0, d + .004)])
    x, colors = stripes(w, bands, main, second)
    g = np.stack([np.c_[np.full(8, u), prof] for u in x])
    n = np.broadcast_to(np.c_[np.zeros(8), unit(A([(1, .25), (1, -.35), (.4, -1), (0, -1), (-.4, -1), (-1, -.35), (-1, .25), (0, 1)]))], g.shape).copy()
    n[0, :, 0], n[-1, :, 0] = -1.4, 1.4
    pos, nor, idx = rings(g, n, True)
    paint = np.repeat(A([A(hex_rgb(c)) / 255 for c in colors]), 8, 0) * np.tile([1, 1.02, 1, .66, .96, .9, .9, .9], len(x))[:, None]
    who.add(part, main, (pos @ rot.T + A(at), nor @ rot.T, idx), "cloth", lambda p, m: paint)


def flatten(bit, near=.010, most=.16):
    """A narrow triangle between two paints flares up far off: a pixel samples beyond its edge, where the
    color runs on past white. Every triangle whose color changes by more than `most` in `near` metres is
    given one color of its own."""
    pos, nor, col, idx = bit[2], bit[3], bit[5], bit[4]
    col = np.broadcast_to(col, pos.shape)
    tri, paint = pos[idx], col[idx]
    sides = np.linalg.norm(tri - np.roll(tri, 1, 1), axis=2)
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
    keep = area > 1e-10
    idx, paint, high = idx[keep], paint[keep], (area / sides.max(1).clip(1e-9))[keep]
    steep = (paint.max(1) - paint.min(1)).max(1) * near / high.clip(1e-6) > most
    # The nearest of its own three paints, not their mean: a hard edge stays hard.
    mean = np.round(np.median(paint, axis=1) * 20) / 20
    corner = idx[steep].reshape(-1)
    tone = np.repeat(mean[steep], 3, axis=0)
    new, back = np.unique(np.c_[corner, tone], axis=0, return_inverse=True)
    if len(new):
        at = new[:, 0].astype(int)
        idx = np.concatenate([idx[~steep], back.reshape(-1, 3) + len(pos)])
        pos, nor, col = np.concatenate([pos, pos[at]]), np.concatenate([nor, nor[at]]), np.concatenate([col, new[:, 1:]])
    used, idx = np.unique(idx, return_inverse=True)
    bit[2], bit[3], bit[5], bit[4] = pos[used], nor[used], col[used], idx.reshape(-1, 3)


class Prop(Person):
    """One prop: parts by name, each on its own joint; written as pucker_<id>.glb."""
    short = True

    def __init__(self, name, joints=None, room=3.0, shade=(.56, .42, .42), lit=(.5, .5, .5)):
        super().__init__("pucker_" + name, {"body": (0, 0, 0), **(joints or {})}, shade)
        self.room, self.lit, self.rng = room, lit, np.random.default_rng(len(name) * 7)

    def put(self, color, shape, finish="satin", part="body", tint=None, vary=.05):
        self.add(part, dim(color, 1 + self.rng.uniform(-vary, vary)), shape, finish, tint)

    def add(self, part, color, shape, finish="cloth", tint=None):
        """As the cast's, but a corner whose ways out cancel takes the way of its faces."""
        whole = []
        for pos, nor, idx in shape if isinstance(shape, list) else [shape]:
            nor = np.nan_to_num(nor)
            lost = np.linalg.norm(nor, axis=1) < 1e-3
            if lost.any():
                tri = pos[idx]
                face = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
                face[(face * nor[idx].sum(1)).sum(1) < 0] *= -1
                own = np.zeros_like(pos)
                for k in range(3):
                    np.add.at(own, idx[:, k], face)
                nor = np.where(lost[:, None], unit(own + 1e-9), nor)
            whole.append((pos, nor, idx))
        super().add(part, color, whole, finish, tint)

    def bake(self):
        """The cast's contact shade, reaching `room` times as far."""
        for b in self.bits:
            b[2] = b[2] / self.room
        super().bake(strength=.85)
        for b in self.bits:
            b[2] = b[2] * self.room
        for b in self.bits:
            flatten(b)

    def done(self, ground=True):
        """Writes it. What dips a little into the ground, like a slanted foot, is cut off there."""
        low = min(b[2][:, 1].min() for b in self.bits)
        assert not ground or -.05 < low < .004, f"{self.name} stands at {low:.3f}"
        for b in self.bits if ground else []:
            b[2][:, 1] = b[2][:, 1].clip(0, None)
        self.write()
        (OUT / f"cast_{self.name}.glb").replace(OUT / f"{self.name}.glb")

    def write(self):
        super().write(standing=not self.name.endswith("_cap"))
