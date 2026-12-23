"""Shared clay for the ten fish of Pucker Lake (slice 490): eyes, mouths, scalloped fins and a writer.

Every fish script (fish490_<id>.py) builds around the middle of its body, looking along -Z, and calls
`Fish.done()`, which stands it on y = 0 (the belly's lowest point) and writes assets/voxels_cute/fish_<id>.glb.
Parts every fish has, each a node on its own joint so scripts/world/pucker_fish.gd can move them:
body, tail, dorsal, fin_l, fin_r. Others are named for what they are (body__Cap, drip_a, whisker_l ...).
"""
from cast_sculpt import *

INK = "#15121C"


def mix(a, b, k):
    a, b = (A(hex_rgb(c)) / 255 if isinstance(c, str) else c for c in (a, b))
    return a + (b - a) * np.clip(k, 0, 1)[:, None]


def vgrad(top, low, at=0.0, soft=.55):
    """A tint: `top` on what looks up, `low` on what looks down, the change at normal-y = at."""
    return lambda p, n: mix(low, top, .5 + .5 * np.tanh((n[:, 1] - at) / soft * 1.6))


def box_of(f, lo=(-.45, -.35, -.45), hi=(.45, .35, .45), step=.012, pad=.025):
    """The box a solid sits in: found by looking, so a script need not guess it."""
    axes = [np.arange(lo[i], hi[i], step) for i in range(3)]
    p = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    inside = np.concatenate([f(q) for q in np.array_split(p, len(p) // 200000 + 1)]) < 0
    assert inside.any(), "solid is empty"
    return p[inside].min(0) - pad, p[inside].max(0) + pad


def turned(way):
    """A turn whose local +Z looks into the surface at a point whose outward way is `way`."""
    z = -unit(A(way, float))
    x = unit(np.cross(Y, z))
    return np.column_stack([x, np.cross(z, x), z])


def sit(solid, p):
    """Moves a point onto the solid's surface."""
    return settle(solid, A(p, float)[None], 8)[0]


class Fish(Person):
    def __init__(self, ident, joints, shade=(.62, .48, .52)):
        super().__init__("fish_" + ident, joints, shade)
        self.ident = ident
        self.lit = (.5, .9, 1.0)

    def clay(self, part, color, solid, tris, size=None, finish="gloss", tint=None, lo=(-.45, -.35, -.45), hi=(.45, .35, .45)):
        low, high = box_of(solid, lo, hi)
        size = size or float(np.clip(min(high - low) / 38, .003, .0075))
        self.add(part, color, skin(solid, low, high, size, tris), finish, tint)

    def done(self, reach=.034, cell=.0045):
        low = min(b[2][:, 1].min() for b in self.bits)
        for b in self.bits:
            b[2] = b[2] - A([0, low, 0])
        for k in self.joints:
            self.joints[k] = self.joints[k] - A([0, low, 0])
        self.bake(reach, .95, cell)
        self.write(bake=False)
        (OUT / f"cast_{self.name}.glb").replace(OUT / f"{self.name}.glb")
        print(f"  -> {self.name}.glb")


# ---------------------------------------------------------------- eyes, cheeks, mouths

def eye(fish, part, at, way, r, lid=None, lid_tint=None, iris="#4A4B78", shine=True):
    """A glossy ink eye of radius r sitting on the surface at `at`, looking out along `way`.
    lid = (height in r, tilt) draws a lid over its top: level is bored, tilted toward the middle is cross."""
    at, way = A(at, float), unit(A(way, float))
    k = r / .04
    egg_ = egg(at, (r, r * 1.075, r))
    fish.add(part, INK, skin(egg_, at - r * 1.4, at + r * 1.4, r / 5.7, 300), "gloss")
    if shine:
        front = Face.on(egg_, at, turned(way), .1 * k)
        fish.add(part, "#FFFFFF", front.inlay(oval((-.0110 * k, .0035 * k), .0100 * k, .0118 * k, 12, .3), .0008 * k, .3, (0, .6), sink=.001 * k), "glow")
        fish.add(part, "#FFFFFF", front.inlay(oval((.0140 * k, -.0150 * k), .0045 * k, .0050 * k, 8), .0008 * k, .3, (0,), sink=.001 * k), "glow")
        if iris:
            fish.add(part, iris, front.inlay(oval((.004 * k, -.024 * k), .0190 * k, .0060 * k, 12, .1), .0004 * k, .4, (0, .6), sink=.001 * k), "gloss")
    if lid:
        h, tilt = lid
        s = 1 if at[0] >= 0 else -1
        shape = keep(.003 * k, egg(at + way * .0015 * k, (r * 1.125, r * 1.175, r * 1.125)),
                     lambda p: (at[1] + h * r + (p[:, 0] - at[0]) * s * tilt) - p[:, 1])
        fish.add(part, "#888888", skin(shape, at - r * 1.5, at + r * 1.5, r / 7.5, 260), "gloss", lid_tint)


def blush(fish, part, body, mid, way, w, h, color, lift=.0016):
    """A round cheek on the body, `way` being outward from `mid`."""
    c = Face.on(body, mid, turned(way))
    fish.add(part, color, c.inlay(oval((0, 0), w, h, 18), lift, .16, (0, .6), sink=.002), "satin")


def smile_outline(w, h, lift=0.0, n=22):
    """A happy open mouth: a straight top, a round bottom, corners drawn up by `lift`."""
    t = np.linspace(pi, 2 * pi, n)  # the bottom half, left to right
    low = np.c_[w * np.cos(t), h * np.sin(t) + lift * (np.cos(t))**2]
    top = np.c_[np.linspace(w, -w, 6)[1:-1], np.linspace(lift * .9, lift * .9, 4)]
    return np.vstack([low, top])


def smile(fish, part, body, at, rot, w, h, lift=.0, mouth="#4B1622", tongue="#EE7A86", teeth=0, lift_by=.0006):
    """An open smile drawn on `body` around `at`; `rot` from turned()."""
    face = Face.on(body, at, rot, .1)
    fish.add(part, mouth, face.inlay(smile_outline(w, h, lift), lift_by, .15, (0, .5), sink=.0015), "satin")
    if tongue:
        o = smile_outline(w * .62, h * .58, lift * .5)
        o[:, 1] -= h * .36
        fish.add(part, tongue, face.inlay(o, lift_by * 2, .2, (0, .5), sink=.0012), "satin")


def curve_line(fish, part, body, at, rot, pts, widths, color, lift=.001, finish="satin", sides=6):
    """A drawn line over the body: pts (N, 2) around `at`."""
    face = Face.on(body, at, rot, .1)
    fish.add(part, color, face.line(A(pts, float), widths, lift, sides), finish)


# ---------------------------------------------------------------- fins

def fan(fish, part, root, long_way, wide_way, reach, spread, ribs, colors, lit=None, stem=.35, thick=.0105,
        curl=.0, tall=lambda q: 1.0, turn_by=0.0, per=4, rows=(0, .16, .38, .62, .84, 1.0), finish="satin", ink=None):
    """A scalloped fin: ribs fanning out of `root` along `long_way`, opening toward `wide_way`, one lobe a rib.
    `colors` is one color or one a rib (they repeat); `lit` the lighter edge (made from `colors` if left out)."""
    d, w = unit(A(long_way, float)), A(wide_way, float)
    w = unit(w - d * (w @ d))
    n = np.cross(d, w)
    cols = ribs * per + 1
    q = np.linspace(-1, 1, cols)
    f = np.arange(cols) % per / per
    lobe = np.sin(pi * f)**.65
    lobe[-1] = 0
    ang = q * spread + turn_by
    far = reach * np.vectorize(tall)(q) * (1 + .13 * (lobe - .5))
    rib = np.minimum(np.arange(cols) // per, ribs - 1)
    cs = [colors] if isinstance(colors, str) else list(colors)
    base = A([A(hex_rgb(cs[i % len(cs)])) / 255 for i in rib])
    if lit is None:
        edge_c = base + (1 - base) * .32
    else:
        ls = [lit] if isinstance(lit, str) else list(lit)
        edge_c = A([A(hex_rgb(ls[i % len(ls)])) / 255 for i in rib])
    grid, shade, edge = [], [], []
    for t in rows:
        r = far * (stem * .12 + t * (1 - stem * .12))
        open_ = np.interp(t, [0, .3, 1], [stem, .80, 1])
        a = ang * open_
        bse = A(root) + np.outer(r * np.cos(a), d) + np.outer(r * np.sin(a), w) + np.outer(curl * t**2 * reach * np.cos(q * 1.4), n)
        fat = thick * np.interp(t, [0, .14, .78, .92, 1], [1.1, 1.0, .68, .52, .0]) * (.42 + .72 * lobe)
        grid.append(np.concatenate([bse + np.outer(fat, n), (bse - np.outer(fat, n))[::-1]]))
        c = (.74 + .34 * lobe) * np.interp(t, [0, .5, 1], [.92, 1, 1.12])
        shade.append(np.concatenate([c, c[::-1]]))
        edge.append(max(0, (t - .68) / .32))
    pos, nor, idx = sheet(np.stack(grid), True)
    mid = np.concatenate([np.concatenate([(g[:cols] + g[cols:][::-1]) / 2, ((g[:cols] + g[cols:][::-1]) / 2)[::-1]]) for g in grid])
    if ((pos - mid) * nor).sum() < 0:
        nor = -nor
    cc, ee = [], []
    for e in edge:
        cc.append(np.concatenate([base, base[::-1]]))
        ee.append(np.full(2 * cols, e * .85))
    cc = np.concatenate(cc)
    ec = np.concatenate([np.concatenate([edge_c, edge_c[::-1]])] * len(rows))
    ee = np.concatenate(ee)[:, None]
    col = (cc + (ec - cc) * ee) * np.concatenate(shade)[:, None]
    fish.add(part, "#FFFFFF", (pos, nor, idx), finish, lambda p, m: col.clip(0, 1))


# ---------------------------------------------------------------- kissing lips (the dace's)

def kiss(fish, part, body, face, y, k, color="#EC6F6E", dark="#4B1622", pad="#BE454F"):
    """Round pursed lips at height y on `face`; k = 1 is the Commodore's size."""
    at, rot = face.frame(0, y)
    a = np.linspace(0, 2 * pi, 27)
    lip = np.c_[.0245 * k * np.cos(a), .0265 * k * np.sin(a), np.full(27, -.010 * k)]
    fat = .0150 * k * (1 + .10 * np.cos(a * 2 + pi))
    pos, nor, idx = loop(lip @ rot.T + at, fat, fat * 1.15, sides=10, normal=-rot @ Z)
    fish.add(part, color, (pos, nor, idx), "gloss", lambda p, n: 1 + .14 * np.clip(n[:, 1], -.6, 1))
    fish.add(part, pad, skin(blend(.02 * k, egg(at, (.034 * k, .036 * k, .014 * k), rot)), at - .05 * k, at + .05 * k, .0075 * k, 110), "satin")
    fish.add(part, dark, sheet([np.c_[.0165 * k * np.cos(a[:-1]) * s, .0185 * k * np.sin(a[:-1]) * s, np.full(26, z * k)] @ rot.T + at
                                for s, z in ((1, -.0150), (.5, -.0144), (0, -.0143))], True, None, -rot @ Z, at + rot @ Z), "satin")
