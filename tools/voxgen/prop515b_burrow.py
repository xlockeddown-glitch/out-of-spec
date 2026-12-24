"""Burrow End, an old cucumber glass house kept by a night nurse: the house on the farm and what stands in its room.
Written to assets/voxels_cute/burrow_<id>.glb. Run: python tools/voxgen/prop515b_burrow.py [id ...]
In meters, y up. What belongs to the house has its front at -Z, as BurrowEndDoor has; the rest lies as BurrowEndRoom
sets it. Finishes "glass" and "glow" get the game's own materials there."""
from prop541b_kit import *
from prop491_kit import beam, slab

TIMBER, TIMBER_LIT, TIMBER_DARK = "#B97B4B", "#D9A46C", "#7C4C36"
PAINT, PAINT_DIM = "#EFE6D0", "#CDBFA4"
BRICKS = ["#94503F", "#A65C47", "#86463B", "#B46A50", "#9C5443"]
ODD_BRICK, MORTAR, STONE = "#CB9C70", "#CDB393", "#BFB1A2"
RUST, SAGE, MUSTARD, ROSE, DENIM = "#B5583C", "#8AA284", "#D3A04A", "#C98478", "#66809A"
SOOT, SOOT_LIT, RED, EMBER = "#45424A", "#6A6570", "#C8402F", "#FFB45E"
EARTH, EARTH_LIT, BARK, MOSS = "#5A3B2C", "#7B5440", "#9A6B47", "#7F9A55"
CLAYS = ["#C8704A", "#B8613F", "#D68459"]


def hard(c, size, rot=I3):
    """A box with sharp edges: 12 triangles."""
    pos, nor, idx = [], [], []
    for axis in range(3):
        for s in (-1, 1):
            n, u, v = np.zeros(3), np.zeros(3), np.zeros(3)
            n[axis], u[(axis + 1) % 3], v[(axis + 2) % 3] = s, 1, s
            k = len(pos)
            pos += [n + a * u + b * v for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            nor += [n] * 4
            idx += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    return A(pos) * A(size, float) / 2 @ rot.T + A(c, float), A(nor) @ rot.T, A(idx)


def stick(a, b, wide, deep):
    """A thin bar from a to b whose ends are let into something: 8 triangles."""
    a, b = A(a, float), A(b, float)
    y = unit(b - a)
    x = unit(np.cross(y, Z if abs(y[2]) < .9 else X))
    pos, nor, idx = hard((a + b) / 2, (wide, np.linalg.norm(b - a), deep), np.column_stack([x, y, np.cross(x, y)]))
    keep = np.r_[0:8, 16:24]
    return pos[keep], nor[keep], idx[:8]


def pad(c, w, h, deep, rot=I3, e=.02):
    """A brick, tile or board set in something: its face at c + deep toward +Z, and four soft edges. 10 triangles."""
    corner = A([(-1, -1), (1, -1), (1, 1), (-1, 1)], float)
    out, face = corner * (w / 2, h / 2), corner * (w / 2 - e, h / 2 - e)
    pos = np.concatenate([np.c_[out, np.full(4, -.004)], np.c_[face, np.full(4, deep)]])
    nor = np.concatenate([unit(np.c_[corner, np.full(4, .5)]), unit(np.c_[corner * .32, np.ones(4)])])
    idx = [(4, 5, 6), (4, 6, 7)]
    for i in range(4):
        j = (i + 1) % 4
        idx += [(i, j, j + 4), (i, j + 4, i + 4)]
    return pos @ rot.T + A(c, float), nor @ rot.T, A(idx)


def facing(way):
    """The turn that takes +Z to `way`, with up kept up."""
    z = unit(A(way, float))
    x = unit(np.cross(Y, z)) if abs(z[1]) < .9 else X
    return np.column_stack([x, np.cross(z, x), z])


class Made(Piece):
    """One piece of Burrow End. `held` says which shells its wall or the ground holds; the rest must touch those."""

    def __init__(self, name, joints=None, room=None, seed=1):
        super().__init__(name, joints, room, seed)
        self.name = "burrow_" + name

    def bar(self, a, b, wide, deep, color=PAINT, r=None):
        a, b = A(a, float), A(b, float)
        if r:
            self.paint(color, beam(a, b, wide, deep, r))
        else:
            self.paint(color, stick(a, b, wide, deep))

    def bricks(self, at, way, wide, rows, long=.76, high=.195, skip=None, seed=1, deep=.026):
        """Rows of bricks on a wall that faces `way`, `wide` along, from `at` (its bottom middle) up."""
        rng = np.random.default_rng(seed)
        with self.on(at, facing(way)):
            for r in range(rows):
                x = -wide / 2 - (long / 2 if r % 2 else 0)
                while x < wide / 2 - .02:
                    a, b = max(x, -wide / 2), min(x + long, wide / 2)
                    x += long
                    if b - a < .08 or skip and skip((a + b) / 2, r):
                        continue
                    odd = rng.random() < .06
                    color = ODD_BRICK if odd else BRICKS[rng.integers(len(BRICKS))]
                    self.put(color, pad(((a + b) / 2, (r + .5) * high, 0), b - a - .026, high - .026, deep + rng.uniform(-.008, .010),
                                        turned(rng.uniform(-.012, .012), 2), .024), "cloth", tint=soft, vary=.05)

    def pane(self, c, size, rot=I3):
        self.put(GLASS, hard(c, size, rot), "glass")

    def finish(self, most, held, low, high):
        self.settle(held)
        for b in self.bits:
            b[2] = b[2].clip(low, high)
        kit541.Piece.done(self, most)


import prop541a_kit as kit541  # noqa: E402  Its own done(): the one in 541b is for floors.


# --- Outside -------------------------------------------------------------------------------

EAVE, RIDGE = 2.06, 3.10
SLANT = np.arctan2(RIDGE - EAVE, 5.0)
SLOPE = np.hypot(RIDGE - EAVE, 5.0)


LOBES = A([(0, -.62), (.34, -.95), (.80, -.62), (.62, -.20), (1.0, .22), (.52, .42), (0, 1.12), (-.52, .42), (-1.0, .22), (-.62, -.20), (-.80, -.62), (-.34, -.95)])


def broad_leaf(p, at, way, size, spin, color):
    """A cucumber's leaf: five lobes round a raised middle, its face to `way`. Seen from that side only."""
    rot = facing(way) @ turned(spin, 2)
    pos = np.r_[[(0, -.1, .30)], np.c_[LOBES, -.12 * (LOBES**2).sum(1)]] * size
    nor = unit(np.r_[[(0, 0, 1)], np.c_[LOBES * .55, np.ones(12)]])
    idx = [(0, 1 + i, 1 + (i + 1) % 12) for i in range(12)]
    p.put(color, (pos @ rot.T + A(at, float), nor @ rot.T, A(idx)), "satin", tint=lambda q, n: np.r_[.80, np.where(np.arange(12) % 2, .92, 1.12)], vary=.06)


def cucumber(p, at, way, long, r=.055):
    with p.on(at, facing(way)):
        p.put("#6F9C48", ball((0, -long / 2, 0), (r, long / 2, r), 6, 8), "satin", tint=lambda q, n: 1 + .10 * np.sin(q[:, 1] * 60) + .10 * n[:, 1])
        p.put("#F2C84B", ball((0, -long, 0), (r * .5, r * .4, r * .5), 3, 5), "satin")


def vine(p, points, seed, leaves=26, fruit=4):
    """An old cucumber plant that never left: a stem, broad leaves, yellow flowers and a few fruits."""
    rng = np.random.default_rng(seed)
    line = smooth_path(A(points, float), 5)
    p.put("#6B7F3C", sweep(line, .028, None, 5, Z), "satin")
    for i in range(leaves):
        at = line[int((i + .5) / leaves * (len(line) - 1))]
        side = unit(A([at[0], 0, at[2]]) * (1, 0, .2))
        spread = rng.uniform(-1, 1, 3) * (.05, .12, .13)
        n = unit(side + rng.uniform(-.45, .45, 3) + Y * .5)
        broad_leaf(p, at + spread + side * .03, n, rng.uniform(.17, .25), pi + rng.uniform(-.7, .7), ["#5E9448", "#79AE55", "#4E8040", "#93C063"][i % 4])
    for i in range(fruit):
        at = line[int((i + .8) / (fruit + .6) * (len(line) - 1))]
        cucumber(p, at + (0, -.02, .02), (1, 0, 0), rng.uniform(.24, .34))


def house():
    p = Made("house", room=7.0, seed=3)
    rng = np.random.default_rng(12)
    # The wall: mortar, a stone foot, four rows of bricks and a stone sill.
    for s in (-1, 1):
        p.paint(MORTAR, rbox((s * 4.87, .30, 0), (.20, 1.02, 15.94), .02), "cloth")
        p.paint(MORTAR, rbox((0, .30, s * 7.87), (9.94, 1.02, .20), .02), "cloth")
        p.bricks((s * 4.97, .0, 0), (s, 0, 0), 15.98, 4, .76 if s < 0 else 1.5, seed=5 + s)
        p.bricks((0, .0, s * 7.97), (0, 0, s), 9.98, 4, skip=(lambda x, r: abs(x) < .9) if s < 0 else None, seed=9 + s)
        p.paint(STONE, slab((s * 4.88, .815, 0), (.24, .075, 16.0), .018), "cloth")
        p.paint(STONE, slab((0, .815, s * 7.88), (10.0, .075, .24), .018), "cloth")
        for t in (-1, 1):  # Stone corners.
            for r in range(4):
                p.paint([STONE, "#AFA193"][r % 2], rbox((s * 4.86, .095 + r * .195, t * 7.86), (.28, .18, .28), .03), "cloth")
    # The iron frame.
    mains = np.linspace(-7.93, 7.93, 5)
    for s in (-1, 1):
        p.bar((s * 4.93, EAVE, -8), (s * 4.93, EAVE, 8), .13, .13, PAINT, .03)
        p.bar((-5, EAVE, s * 7.93), (5, EAVE, s * 7.93), .13, .13, PAINT, .03)
        for i, z in enumerate(mains):
            p.bar((s * 4.92, .83, z), (s * 4.92, EAVE, z), .12, .12, PAINT, .025)
            if i < 4:
                for k in (1, 2, 3):
                    q = z + (mains[1] - mains[0]) * k / 4
                    p.bar((s * 4.90, .83, q), (s * 4.90, EAVE, q), .05, .05, PAINT_DIM)
                p.pane((s * 4.90, 1.43, z + 1.98), (.03, 1.2, 3.86))
        p.bar((s * 4.90, 1.46, -7.9), (s * 4.90, 1.46, 7.9), .045, .045, PAINT_DIM)
        for x in np.linspace(-4.9, 4.9, 9)[1:-1]:
            if s > 0 or abs(x) > .8:
                p.bar((x, .83, s * 7.90), (x, EAVE, s * 7.90), .10 if abs(x) < .1 else .05, .06, PAINT_DIM)
        if s > 0:
            p.pane((0, 1.43, 7.90), (9.76, 1.2, .03))
            p.bar((-4.9, 1.46, 7.90), (4.9, 1.46, 7.90), .045, .045, PAINT_DIM)
        else:
            for t in (-1, 1):
                p.pane((t * 2.82, 1.43, -7.90), (4.14, 1.2, .03))
                p.bar((t * 4.9, 1.46, -7.90), (t * .8, 1.46, -7.90), .045, .045, PAINT_DIM)
        # The gable: a rising sun of bars.
        with p.on((0, 0, s * 7.90), I3 if s > 0 else turned(pi)):
            p.put(GLASS, plate([(-4.86, EAVE), (4.86, EAVE), (0, RIDGE - .04)], -.015, .015, .002), "glass")
            for a in (22, 42, 90, 138, 158):
                w = A([cos(np.radians(a)), sin(np.radians(a))])
                far = (RIDGE - .05 - EAVE) / (w[1] + abs(w[0]) * (RIDGE - EAVE) / 5.0)
                p.bar((w[0] * .2, EAVE + w[1] * .2, .01), (w[0] * far, EAVE + w[1] * far, .01), .055, .05, PAINT)
            p.paint(PAINT, plate(np.r_[[(.36 * cos(t), EAVE + .36 * sin(t)) for t in np.linspace(0, pi, 12)]], -.03, .05, .02))
    # The roof.
    for s in (-1, 1):
        with p.on((s * 2.5, (EAVE + RIDGE) / 2 + .03, 0), turned(-s * SLANT, 2)):
            for i, z in enumerate(mains):
                p.bar((-SLOPE / 2, 0, z), (SLOPE / 2, 0, z), .13, .13, PAINT, .03)
                if i < 4:
                    p.pane((0, -.005, z + 1.98), (SLOPE - .04, .03, 3.86))
                    for k in (1, 2, 3):
                        q = z + (mains[1] - mains[0]) * k / 4
                        p.bar((-SLOPE / 2, .005, q), (SLOPE / 2, .005, q), .05, .06, PAINT_DIM)
            p.bar((-s * .1, .008, -7.9), (-s * .1, .008, 7.9), .06, .07, PAINT)
            mends(p, s, mains, rng)
    p.bar((0, RIDGE + .05, -7.98), (0, RIDGE + .05, 7.98), .24, .13, TIMBER_DARK, .04)
    p.bar((0, RIDGE + .13, -7.7), (0, RIDGE + .13, 7.95), .10, .06, TIMBER, .02)
    p.lathe(PAINT, [(0, 0), (.10, 0), (.11, .05), (.05, .09), (.10, .17), (.12, .25), (.08, .33), (.03, .37), (.02, .47), (0, .52)], (0, RIDGE + .12, 7.86), sides=12)
    # The stove's pipe, with its hat.
    p.lathe(SOOT_LIT, [(0, 0), (.24, 0), (.24, .05), (.15, .10), (.13, .14), (.13, .86), (0, .86)], (-3.9, 2.22, 6.5), sides=12, finish="metal")
    for k in range(3):
        a = k * 2.1
        p.paint(SOOT, hard((-3.9 + .11 * cos(a), 3.12, 6.5 + .11 * sin(a)), (.025, .14, .025)), "metal")
    p.lathe(SOOT, [(0, .0), (.25, .0), (.24, .03), (.05, .13), (0, .14)], (-3.9, 3.17, 6.5), sides=12, finish="metal")
    inside(p)
    vine(p, [(-4.9, .85, 7.72), (-4.93, 1.4, 7.62), (-4.9, 2.0, 7.35), (-4.55, 2.26, 6.6), (-4.35, 2.30, 5.6), (-4.6, 2.24, 4.7)], 4, 36, 0)
    vine(p, [(-4.6, .85, 7.93), (-4.3, 1.4, 7.94), (-3.7, 1.95, 7.94), (-2.7, 2.3, 7.94), (-1.7, 2.45, 7.94)], 8, 34, 0)
    for at in ((-4.96, 1.62, 7.15), (-4.96, 1.98, 5.9), (-3.55, 1.72, 7.95), (-2.35, 2.05, 7.95)):
        cucumber(p, at, (0, 0, 1), .34, .062)
    for at in ((-4.46, 2.36, 6.1), (-4.93, 1.75, 7.45), (-3.1, 2.22, 7.97), (-4.05, 1.45, 7.97)):
        for k in range(5):
            a = k * 2 * pi / 5
            p.put("#F6CB4A", ball((at[0] + .055 * cos(a), at[1] + .055 * sin(a), at[2]), (.045, .045, .03), 3, 5), "satin")
    p.finish(13900, lambda t: t[..., 1].min() < .24, (-5, -.25, -8), (5, 3.9, 8))


def mends(p, s, mains, rng):
    """What sixty years of hail have left on the slope that `s` is the side of. Down is local s * x."""
    step = (mains[1] - mains[0]) / 4
    cell = lambda k: mains[0] + (k + .5) * step
    if s < 0:
        # A quilt over a lost pane, tied down at its corners.
        z, wide, x0, long = cell(6), step * 1.9, -1.32, 1.95
        for i in range(5):
            for j in range(5):
                color = [RUST, "#E9D6AE", SAGE, MUSTARD, ROSE, "#E9D6AE", DENIM][(i * 3 + j * 2) % 7]
                p.put(color, pad((x0 + (i - 2) * long / 5, .030, z + .5 * step + (j - 2) * wide / 5), long / 5 - .008, wide / 5 - .008, .045, UP, .05), "cloth", tint=soft, vary=.05)
        p.put("#A98C63", hard((x0, .022, z + .5 * step), (long + .10, .030, wide + .10)), "cloth")
        # Boards over another, and a cleat across.
        z = cell(12)
        for k in range(4):
            p.put([TIMBER, "#A7805C", TIMBER_LIT, "#94694A"][k], pad((-1.05 + (k - 1.5) * .30, .030, z + rng.uniform(-.03, .03)), .27, step * 1.05, .045, UP @ turned(rng.uniform(-.03, .03), 2), .02), "cloth", vary=.05)
        p.bar((-1.68, .088, z), (-.42, .088, z + .05), .09, .035, TIMBER_DARK)
        # A cracked pane, taped.
        z = cell(9)
        for a in (.62, -.5):
            p.put("#E8D9B0", hard((1.35, .040, z), (1.0, .012, .075), turned(a)), "cloth")
        # A new pane, still in its putty.
        shade(p, s, cell(2) + .5 * step, step * 1.9, 1.35, 2.0, ["#D8B98A", RUST])
        shade(p, s, cell(10) + .5 * step, step * 1.9, 1.35, 1.7, ["#C9B48E", SAGE])
    else:
        for k in range(3):
            p.put([TIMBER, "#A7805C", TIMBER_LIT][k], pad((1.3 + (k - 1) * .32, .030, cell(4)), .29, step * 1.05, .045, UP, .02), "cloth", vary=.05)
        shade(p, s, cell(8) + .5 * step, step * 1.9, -1.35, 2.0, ["#D8B98A", RUST])
        # One vent stands open on its stay.
        z, tilt = cell(12) + .5 * step, turned(.30, 2)
        with p.on((-2.36, .06, z), tilt):
            for a, b in (((0, 0, -step), (1.5, 0, -step)), ((0, 0, step), (1.5, 0, step)), ((1.5, 0, -step), (1.5, 0, step)), ((0, 0, -step), (0, 0, step)), ((0, 0, 0), (1.5, 0, 0))):
                p.bar(a, b, .07, .07, PAINT)
            p.pane((.75, 0, 0), (1.44, .025, step * 1.94))
        p.bar((-.92, .0, z), (-.92, .50, z), .04, .04, SOOT)


def shade(p, s, z, wide, mid, long, colors):
    """A cloth blind that hangs just under the glass and keeps the day out."""
    n = 9
    u = np.linspace(-wide / 2, wide / 2, n)
    for k in range(4):
        a, b = mid - long / 2 + long * k / 4, mid - long / 2 + long * (k + 1) / 4
        x = np.linspace(a, b, 4)
        sag = .055 * np.sin(np.linspace(0, pi, 4))
        g = np.stack([np.c_[np.full(n, q), np.full(n, -.055 - d) - .010 * np.cos(u * 9), z + u] for q, d in zip(x, sag)])
        p.put(colors[k % 2], flat(g), "cloth", tint=soft)
        p.bar((b, -.05, z - wide / 2), (b, -.05, z + wide / 2), .04, .04, TIMBER_DARK)


def inside(p):
    """What shows through the glass: six beds, the walk between them, and a bench of pots."""
    y = .22
    for i in range(3):
        for s in (-1, 1):
            z, x = -3.2 + i * 3.5, s * 2.75
            for t in (-1, 1):
                p.bar((x - 1.45, y + .15, z + t * 1.5), (x + 1.45, y + .15, z + t * 1.5), .30, .10, TIMBER)
                p.bar((x + t * 1.45, y + .15, z - 1.5), (x + t * 1.45, y + .15, z + 1.5), .30, .10, TIMBER)
            p.put(EARTH, pad((x, y + .16, z), 2.86, 2.96, .06, UP, .2), "cloth", tint=soft)
            p.put(BARK, ball((x + .5 * s, y + .22, z + .5), (.42, .14, .18), 4, 8, turned(i + s)), "cloth")
            for k in range(3):  # Something green in every bed.
                at = A([x - .85 + k * .75, y + .20, z - .85 + .5 * (k % 2)])
                for q in range(5):
                    a = q * 2 * pi / 5 + k
                    broad_leaf(p, at + (.17 * cos(a), .05 + .03 * (q % 2), .17 * sin(a)), (cos(a) * .7, 1, sin(a) * .7), .17, 0, ["#79AE55", "#A5CE70", "#5E9448"][(q + k) % 3])
    for k in range(22):
        p.put(["#B0744A", TIMBER, "#A0683F"][k % 3], pad((0, y, -7.3 + k * .62), 1.7, .56, .03, UP, .03), "cloth", vary=.07)
    p.paint(TIMBER, slab((1.4, y + .80, 7.05), (4.6, .08, .9), .02))
    for x in (-.7, 3.5):
        p.paint(TIMBER_DARK, hard((x, y + .40, 7.05), (.12, .80, .7)))
    for k in range(6):
        r = .13 + .018 * k
        p.put(CLAYS[k % 3], turn([(0, 0), (r * .7, 0), (r * .95, .24 + .02 * k), (r * 1.08, .24 + .02 * k), (r * 1.08, .30 + .02 * k), (0, .29 + .02 * k)], 8, at=(-.4 + k * .52, y + .835, 7.1)), "satin")


def door():
    p = Made("door", room=2.4, seed=5)
    with p.on(rot=turned(pi)):  # Drawn with its front at +Z.
        p.paint(STONE, rbox((0, .04, .10), (1.62, .14, .34), .03), "cloth")
        for s in (-1, 1):
            p.paint(PAINT, rbox((s * .68, 1.10, .03), (.16, 2.04, .20), .03, seg=2))
            p.paint(PAINT_DIM, rbox((s * .68, .20, .05), (.20, .26, .22), .03))
        p.paint(PAINT, rbox((0, 2.13, .03), (1.56, .17, .24), .03, seg=2))
        p.paint(TIMBER_DARK, rbox((0, 1.08, -.01), (1.24, 1.98, .06), .01))
        for k in range(5):
            p.put([TIMBER, "#A96D43", "#C38654", "#AF7348", TIMBER][k], rbox(((k - 2) * .240, 1.08, .055), (.232, 1.94, .075), .022, seg=1), "satin", tint=lambda q, n: 1 + .06 * np.sin(q[:, 1] * 9 + q[:, 0] * 31), vary=.04)
        for y in (.42, 1.78):
            p.paint(SOOT, slab((-.10, y, .105), (.92, .10, .026), .01), "metal")
            p.paint(SOOT, plate(disc(.075, 10), .09, .12, .01, at=(.38, y, 0)), "metal")
            for x in (-.48, -.22, .04, .38):
                p.put(SOOT_LIT, ball((x, y, .122), (.022, .022, .014), 3, 4), "metal")
            p.paint(SOOT, rod((-.58, y - .09, .11), (-.58, y + .09, .11), .032, sides=8), "metal")
        # A small round window with its curtain drawn.
        p.paint(PAINT, hoop((0, 1.42, .10), .20, .035, FRONT, 16, 5))
        p.put(ROSE, plate(disc(.19, 16), .085, .102, .005, at=(0, 1.42, 0)), "cloth", tint=lambda q, n: 1 + .16 * np.sin(q[:, 0] * 95))
        # Nobody knocks: the knocker is tied up in wool.
        p.brass(plate(disc(.065, 10), .085, .125, .01, at=(.0, .98, 0)))
        p.put(RUST, puff((0, .87, .150), (.085, .10, .055), .8, lat=5, lon=8), "cloth", tint=lambda q, n: 1 + .10 * np.sin(q[:, 1] * 170))
        p.put("#E9D6AE", hoop((0, .945, .150), .042, .014, n=10, sides=4), "cloth")
        for s in (-1, 1):
            p.put("#E9D6AE", ball((s * .058, .955, .175), (.045, .026, .018), 4, 7, turned(s * .5, 2)), "cloth")
        p.brass(rod((.46, 1.0, .08), (.46, 1.0, .165), .02, sides=7))
        p.put("#E2B04C", ball((.46, 1.0, .185), (.048, .048, .036), 5, 10), "metal", tint=worn)
        p.put("#A9804F", rbox((0, .125, .18), (.9, .03, .16), .012), "cloth", tint=lambda q, n: 1 + .12 * np.sin(q[:, 0] * 60))
    p.finish(2000, lambda t: t[..., 1].min() < .14, (-.84, -.05, -.30), (.84, 2.25, .12))


def lamp():
    p = Made("lamp", {"bulb": (0, 0, 0)}, 1.6, 6)
    p.lathe(TIMBER_DARK, [(0, -.74), (.15, -.74), (.15, -.66), (.06, -.57), (.055, -.38), (0, -.36)], sides=10)
    p.lathe(SOOT, [(0, -.37), (.12, -.37), (.24, -.31), (.26, -.27), (.23, -.25), (0, -.25)], sides=12, finish="metal")
    with p.on(part="bulb"):
        p.put("#FF6A4C", turn([(.0, -.26), (.17, -.25), (.235, -.14), (.245, 0), (.21, .13), (.14, .20), (0, .22)], 14), "glow")
    for k in range(6):
        a = k * pi / 3
        w = A([cos(a), 0, sin(a)])
        p.paint(SOOT_LIT, sweep([w * r + Y * y for r, y in ((.235, -.28), (.275, -.12), (.275, .04), (.215, .20))], .014, None, 4, np.cross(w, Y)), "metal")
    p.paint(SOOT_LIT, hoop((0, -.04, 0), .277, .012, n=20, sides=4), "metal")
    # A red enamel hat, chipped at the rim.
    p.lathe(RED, [(0, .17), (.34, .155), (.35, .175), (.28, .235), (.17, .32), (.075, .40), (0, .40)], sides=18, finish="gloss", tint=soft)
    p.lathe(PAINT, [(.335, .150), (.356, .155), (.356, .172), (.335, .177)], sides=18, e=0)
    p.lathe("#E2B04C", [(0, .39), (.05, .39), (.055, .42), (.025, .44), (.05, .48), (.03, .53), (0, .54)], sides=10, finish="metal", tint=worn)
    p.finish(1500, lambda t: t[..., 1].min() < -.70, (-.37, -.75, -.37), (.37, .55, .37))


def sign():
    p = Made("sign", room=2.6, seed=7)
    with p.on(rot=turned(pi)):
        for k, (h, y) in enumerate(((.34, .175), (.34, -.175))):
            p.put([TIMBER_DARK, "#744631"][k], slab((0, y, .006), (3.52, h, .085), .022, rows=8), "satin", tint=lambda q, n: 1 + .10 * np.sin(q[:, 0] * 5 + 9 * np.sin(q[:, 1] * 14)))
        for s in (-1, 1):
            p.paint(TIMBER, slab((s * 1.735, 0, .012), (.10, .70, .11), .025))
            for y in (-.23, .23):
                p.put("#E2B04C", ball((s * 1.735, y, .066), (.026, .026, .012), 4, 7), "metal")
            # A tarantula, burnt into the wood at each end.
            with p.on((s * 1.50, .0, .048), turned(s * .25, 2)):
                ink_spider(p, .115, "#E9C48C")
        for y in (.33, -.33):
            p.paint(TIMBER, slab((0, y, .010), (3.40, .045, .10), .012))
    p.finish(1000, lambda t: True, (-1.8, -.35, -.085), (1.8, .35, .05))


def ink_spider(p, r, color, legs=True, finish="cloth", lift=.006):
    """A small flat drawing of a tarantula from above, facing up."""
    oval_ = lambda c, w, h: cutout([(c[0] + w * cos(a), c[1] + h * sin(a)) for a in np.arange(9) * 2 * pi / 9], lift)
    p.put(color, oval_((0, -.36 * r), .30 * r, .40 * r), finish)
    p.put(color, oval_((0, .20 * r), .24 * r, .27 * r), finish)
    for s in (-1, 1):
        for a, up in ((62, .25), (24, .12), (-14, -.05), (-52, -.22)):
            w = A([s * cos(np.radians(a)), sin(np.radians(a))])
            knee = A([0, .18 * r]) + w * r * .55 + (0, .10 * r)
            tip = A([0, .18 * r]) + w * r * 1.02 - (0, .06 * r)
            for q, e in ((A([0, .18 * r]), knee), (knee, tip)):
                d = unit(e - q)
                n = A([-d[1], d[0]]) * .055 * r
                c = [q - n, e - n, e + n, q + n]
                pos = np.c_[A(c), np.full(4, lift)]
                p.put(color, (pos, np.tile(Z, (4, 1)).astype(float), A([(0, 1, 2), (0, 2, 3)])), finish)


# --- In the room -----------------------------------------------------------------------------

def bay():
    """One bed's frame, the same from both sides of the walk."""
    p = Made("bay", room=3.0, seed=11)
    rng = np.random.default_rng(5)
    for q in range(4):
        with p.on(rot=turned(q * pi / 2)):
            for k in range(2):  # Two boards, one a little out.
                p.put([TIMBER, "#A96D43"][k], slab((0, .078 + k * .150, 1.942 + .008 * k), (3.74, .142, .072), .016, rows=1), "satin", tint=lambda t, n: 1 + .07 * np.sin((t[:, 0] + t[:, 2]) * 7 + 5 * np.sin(t[:, 1] * 25)), vary=.05)
            p.pane((0, .41, 1.942), (3.74, .23, .022))
            p.paint(PAINT, slab((0, .540, 1.942), (3.80, .042, .076), .014))
            p.paint(PAINT, hard((0, .315, 1.942), (3.76, .030, .060)))
            for x in (-.94, 0, .94):
                p.paint(PAINT_DIM, hard((x, .43, 1.942), (.036, .20, .036)))
            for x in (-1.3, 1.3):
                p.paint(SOOT, pad((x, .155, 1.984), .09, .24, .010, e=.012), "metal")
        # Posts, each with a turned knob.
        with p.on((1.925, 0, 1.925) if q == 0 else (1.925, 0, -1.925) if q == 1 else (-1.925, 0, -1.925) if q == 2 else (-1.925, 0, 1.925)):
            p.paint(TIMBER_DARK, rbox((0, .29, 0), (.138, .58, .138), .022))
            p.lathe(TIMBER_LIT, [(0, .57), (.050, .57), (.050, .59), (.030, .60), (.052, .625), (.052, .65), (.030, .675), (0, .68)], sides=9, e=0)
    # Only along the edges: cork, moss and crumbs, all clear of where the young live.
    def edge(t, off):
        q = int(t) % 4
        return turned(q * pi / 2) @ A([(t % 1 - .5) * 3.3, 0, off])
    for t, long in ((.62, .30), (1.22, .34), (2.12, .26)):
        at = edge(t, 1.78)
        g = [[(u * long, .30 + .085 * sin(a) * (1 - .25 * u * u) + .006 * sin(a * 7 + u * 5), .10 * cos(a)) for a in np.linspace(-.15, pi + .15, 9)] for u in (-1, -.5, 0, .5, 1)]
        pos, nor, idx = sheet(g, False, out=(0, .2, 0))
        with p.on((at[0], 0, at[2]), turned((int(t) % 4) * pi / 2 + rng.uniform(-.15, .15))):
            p.put(BARK, (pos, nor, idx), "cloth", tint=lambda q, n: 1 + .18 * np.sin(q[:, 0] * 40 + q[:, 2] * 60))
            p.put(TIMBER_DARK, (pos * (.985, 1, .9) - (0, .012, 0), -nor, idx[:, ::-1]), "cloth")
    for t in (.72, .90, 1.34, 2.05, 2.22, 3.1, 3.86):
        at = edge(t, rng.uniform(1.74, 1.82))
        s = rng.uniform(.07, .12)
        p.put([MOSS, "#93AD63", "#6C8549"][rng.integers(3)], ball((at[0], .305, at[2]), (s * 1.25, s * .55, s), 5, 8, turned(rng.uniform(0, 3))), "cloth", tint=grown, vary=.05)
    for k in range(34):
        at = edge(rng.uniform(0, 4), rng.uniform(1.60, 1.86))
        s = rng.uniform(.022, .050)
        p.put([EARTH_LIT, "#8E6650", EARTH][k % 3], ball((at[0], .300, at[2]), (s, s * .55, s * .9), 3, 6, turned(k)), "cloth", vary=.08)
    p.finish(3500, lambda t: t[..., 1].min() < .31, (-1.995, 0, -1.995), (1.995, .69, 1.995))


def porch():
    """The way in, a peg rail beside it, the sign's board and the airlock's frame. Lies as the room does."""
    p = Made("porch", room=4.0, seed=13)
    with p.on((-13, 0, 0), WEST):  # The door, seen from the room: x is -z here.
        for s in (-1, 1):
            p.paint(PAINT, rbox((s * .76, 1.10, .05), (.15, 2.20, .12), .025))
        p.paint(PAINT, rbox((0, 2.23, .055), (1.80, .16, .15), .025))
        p.paint(TIMBER_DARK, hard((0, 1.05, .02), (1.40, 2.10, .04)))
        for k in range(5):
            p.put([TIMBER, "#A96D43", TIMBER_LIT, "#AF7348", TIMBER][k], rbox(((k - 2) * .274, 1.06, .055), (.262, 2.06, .06), .02), "satin", vary=.05)
        for y in (.45, 1.75):
            p.paint(TIMBER_DARK, slab((0, y, .095), (1.30, .14, .035), .012))
        p.brass(rod((.50, 1.05, .08), (.50, 1.05, .14), .02, sides=6))
        p.put("#E2B04C", ball((.50, 1.05, .155), (.05, .05, .04), 5, 8), "metal")
        # A fold of wool against the draught.
        p.put(RUST, rod((-.66, .055, .13), (.66, .055, .13), .055, sides=8), "cloth", tint=lambda q, n: 1 + .10 * np.sign(np.sin(q[:, 2] * 22)))
        # The peg rail: a shawl, a lantern's hook and the soft shoes she lends.
        p.paint(TIMBER, slab((3.35, 1.72, .035), (2.7, .13, .05), .014))
        for x in (2.2, 2.75, 3.3, 3.85, 4.45):
            p.paint(TIMBER_LIT, rod((x, 1.71, .05), (x, 1.75, .14), .022, .028, 6))
        u = np.linspace(-1, 1, 13)
        g = [np.c_[3.3 + u * w, np.full(13, y) - .09 * (1 - np.abs(u)) * k, .055 + .035 * np.cos(u * 11) * min(1, k * 2) + .02] for k, (w, y) in enumerate(((.05, 1.74), (.22, 1.45), (.30, 1.15), (.35, .95)))]
        p.put(SAGE, cloth(np.stack(g), .014), "cloth", tint=lambda q, n: 1 + .10 * np.sign(np.sin(q[:, 1] * 30)))
        for x in (2.2, 2.75, 3.85, 4.45):
            for s in (-1, 1):
                p.put([ROSE, MUSTARD, DENIM, RUST][int(x * 2) % 4], ball((x + s * .075, 1.47, .075), (.060, .155, .052), 5, 7), "cloth", tint=soft)
                p.put(TIMBER_DARK, ball((x + s * .075, 1.555, .116), (.036, .045, .022), 3, 5), "cloth")
                p.put(PAINT, rod((x + s * .070, 1.60, .08), (x, 1.735, .095), .006, sides=3), "cloth")
    with p.on((-10, 1.7, -7)):  # The board. Its words are the room's, 12 cm out from the wall.
        for k in range(3):
            p.put([TIMBER_DARK, "#6C4130", "#744735"][k], slab((0, (k - 1) * .42, .045), (4.30, .412, .07), .016), "satin", vary=.03)
        for s in (-1, 1):
            p.paint(TIMBER, slab((s * 2.15, 0, .06), (.12, 1.34, .12), .025))
            p.paint(TIMBER, slab((0, s * .625, .06), (4.24, .10, .115), .022))
            for t in (-1, 1):
                p.put("#E2B04C", ball((s * 2.15, t * .60, .12), (.032, .032, .016), 4, 7), "metal")
    for s in (-1, 1):  # The airlock.
        with p.on((-6, 0, 0)):
            for z in (1.0, 3.0, 5.0, 6.92):
                p.paint(PAINT, slab((0, 1.10, s * z), (.15, 2.20, .15), .028))
            p.paint(PAINT, slab((0, 2.20, s * 4.0), (.17, .13, 6.0), .03))
            p.paint(PAINT_DIM, hard((0, 1.25, s * 4.0), (.08, .06, 5.9)))
            for k in range(2):
                p.put([TIMBER, "#A96D43"][k], slab((0, .13 + k * .22, s * 4.0), (.10, .21, 5.9), .02), "satin")
            for z in (2.0, 4.0, 6.0):
                p.paint(PAINT_DIM, hard((0, 1.32, s * z), (.05, 1.70, .05)))
            for z, w in ((2.0, 1.86), (4.0, 1.86), (5.97, 1.78)):
                p.pane((0, 1.32, s * z), (.03, 1.66, w))
            p.lathe(TIMBER_LIT, [(0, 2.19), (.07, 2.19), (.07, 2.23), (.04, 2.25), (.075, 2.30), (.075, 2.34), (.04, 2.385), (0, 2.39)], (0, 0, s * 1.0), sides=10, e=0)
            # The heavy curtain between the two airs, tied back to its post.
            a = np.linspace(0, 2 * pi, 21)[:-1]
            fold = 1 + .20 * np.cos(a * 5)
            rows = [np.c_[-.05 + r * .62 * fold * np.cos(a) - .10, np.full(20, y), s * 1.30 + r * fold * np.sin(a)] for y, r in ((.05, .20), (.55, .17), (.98, .085), (1.06, .085), (1.5, .16), (2.10, .20))]
            pos, nor, idx = sheet(np.stack(rows), True, out=(-.15, 1, s * 1.30))
            p.put(RUST, (pos, nor, idx), "cloth", tint=lambda q, n: .92 + .10 * np.sin(q[:, 1] * 2))
            p.put(MUSTARD, hoop((-.15, 1.02, s * 1.30), .10, .022, n=12, sides=5), "cloth")
    p.finish(4500, lambda t: t[..., 1].min() < .06 or t[..., 0].min() < -12.94 or t[..., 2].min() < -6.94, (-13, 0, -7), (-5.9, 2.42, 7))


def red_lamp():
    """Hung from the west wall on a long iron neck. The origin is the bulb's middle, 3 m from the wall."""
    p = Made("red_lamp", {"bulb": (0, 0, 0)}, 2.0, 17)
    with p.on((-3, 0, 0), WEST):
        p.paint(SOOT, plate(pill(.20, .62, .08, 4), 0, .035, .01), "metal")
        for y in (-.22, .22):
            p.put(SOOT_LIT, ball((0, y, .037), (.026, .026, .014), 3, 5), "metal")
    p.paint(SOOT, pipe([(-2.98, -.10, 0), (-2.62, .02, 0), (-2.36, .34, 0), (-1.7, .50, 0), (-.7, .53, 0), (-.18, .52, 0), (0, .40, 0), (0, .22, 0)], .032, 3, 7, Z), "metal")
    p.paint(SOOT, pipe([(-2.98, .18, 0), (-2.75, .30, 0), (-2.36, .34, 0)], .022, 3, 5, Z), "metal")
    p.paint(SOOT, hoop((-1.95, .345, 0), .11, .018, FRONT, 12, 4), "metal")
    p.lathe(RED, [(.150, .125), (.165, .140), (.180, .125), (.27, .02), (.28, -.02), (.262, -.02), (.15, .100)], sides=20, finish="satin", tint=soft)
    p.lathe("#E2B04C", [(0, .20), (.055, .20), (.05, .33), (0, .34)], sides=8, finish="metal", e=0)
    for k in range(3):  # The shade is open at the top, so the light shows from above too.
        a = k * 2 * pi / 3 + .4
        p.paint(SOOT, rod((.04 * cos(a), .25, .04 * sin(a)), (.165 * cos(a), .125, .165 * sin(a)), .014, sides=4), "metal")
    p.lathe(PAINT, [(.262, -.032), (.288, -.030), (.288, -.012), (.262, -.010)], sides=20, e=0)
    with p.on(part="bulb"):
        p.put("#FF6A4C", ball((0, -.03, 0), (.155, .165, .155), 8, 14), "glow")
    p.finish(1500, lambda t: t[..., 0].min() < -2.96, (-3, -.45, -.30), (.30, .60, .30))


def bark_chips(p, at, half, count, seed, rise=.05):
    rng = np.random.default_rng(seed)
    for i in range(count):
        x, z = rng.uniform(-1, 1, 2) * half
        p.put([BARK, "#7D5238", "#B98A5E"][i % 3], hard((at[0] + x, at[1] + rng.uniform(0, rise), at[2] + z), (.09, .028, .055), turned(rng.uniform(0, 3)) @ turned(rng.uniform(-.6, .6), 2)), "cloth", vary=.08)


def bench():
    """Everything has its own place."""
    p = Made("bench", room=2.8, seed=19)
    rng = np.random.default_rng(3)
    for k in range(4):
        p.put([TIMBER, "#C38654", "#AE7246", TIMBER_LIT][k], slab(((k - 1.5) * .322, .868, 0), (.312, .075, 5.36), .018, rows=8), "satin", tint=lambda q, n: 1 + .07 * np.sin(q[:, 2] * 4 + 6 * np.sin(q[:, 0] * 11)), vary=.03)
    for z in (-2.45, 0, 2.45):
        for x in (-.50, .50):
            p.paint(TIMBER_DARK, slab((x, .42, z), (.12, .84, .12), .022))
        p.paint(TIMBER_DARK, slab((0, .77, z), (1.12, .13, .09), .018))
    for s in (-1, 1):
        p.paint("#8E5A3D", slab((s * .53, .785, 0), (.055, .13, 5.0), .014))
    for k in range(3):
        p.put([TIMBER_DARK, "#8E5A3D", TIMBER_DARK][k], slab(((k - 1) * .33, .235, 0), (.31, .045, 5.06), .012), "satin", vary=.04)
    # A row of pots, the smallest first, on a tray.
    p.paint("#8E5A3D", slab((.24, .922, -1.42), (.66, .04, 2.34), .014))
    z = -2.42
    for k in range(5):
        r = .125 + .032 * k
        z += r + .02
        pot(p, (.24, .938, z), r, .20 + .05 * k, CLAYS[k % 3], True, 12)
        z += r + .02
        if k in (1, 3):
            with p.on((.24, .938 + (.20 + .05 * k) * .86, z - r - .02)):
                rosette(p, (0, 0, 0), .17 + .03 * k, ["#7FA65A", "#9CC06E"], ((5, .6), (3, 1.2)), .5, .4, k, 3)
    # The trowel and the fork in their cradle.
    p.paint(TIMBER_LIT, slab((-.40, .93, -1.55), (.26, .05, 1.0), .014))
    for k, z0 in enumerate((-1.80, -1.32)):
        with p.on((-.40, .985, z0)):
            p.paint([RED, SAGE][k], rod((.02, 0, .22), (.02, 0, .02), .030, .022, 8), "gloss")
            p.paint(SOOT_LIT, rod((.02, 0, .03), (.02, .01, -.08), .012, sides=5), "metal")
            if k == 0:
                g = [[(.02 + w * u, .012 * u * u - .004, zz) for u in np.linspace(-1, 1, 5)] for w, zz in ((.045, -.06), (.066, -.10), (.062, -.18), (.03, -.25), (.004, -.275))]
                p.put(STEEL, cloth(A(g), .010), "metal", tint=worn)
            else:
                p.paint(STEEL, rod((-.03, .008, -.09), (.07, .008, -.09), .011, sides=5), "metal")
                for u in (-.03, .02, .07):
                    p.paint(STEEL, rod((u, .008, -.09), (u, .0, -.23), .009, .005, 5), "metal")
    # The bag of bark: open, its mouth rolled down.
    n = 16
    a = np.arange(n) * 2 * pi / n
    sq = lambda k, w, d: np.c_[np.sign(np.cos(a)) * np.abs(np.cos(a))**k * w, np.zeros(n), np.sign(np.sin(a)) * np.abs(np.sin(a))**k * d]
    crease = 1 + .035 * np.cos(a * 6)[:, None] * (1, 0, 1)
    rows = [sq(.55, w, d) * crease * (1, 0, 1) + (0, y, 0) for w, d, y in ((.24, .33, 0), (.30, .40, .05), (.31, .42, .22), (.285, .39, .38), (.27, .37, .45), (.315, .42, .47), (.325, .43, .42), (.315, .42, .385))]
    with p.on((.16, .905, 1.22), turned(.12)):
        pos, nor, idx = sheet(np.stack(rows), True, out=(0, .2, 0))
        p.put("#D8BE8E", (pos, nor, idx), "cloth", tint=lambda q, m: 1 + .05 * np.sin(q[:, 1] * 80) + .04 * np.sin(q[:, 2] * 40))
        p.put("#7D5238", ball((0, .36, 0), (.27, .10, .36), 6, 14), "cloth", tint=lambda q, m: 1 + .15 * noise(q, 30))
        bark_chips(p, (0, .42, 0), (.17, .25), 16, 4, .035)
        p.put(RUST, plate(pill(.30, .20, .04, 3), -.02, .012, .004, WEST, (.305, .20, 0)), "cloth")
        with p.on((.318, .195, 0), WEST):
            p.put("#F3E3C0", leaf((0, -.07, 0), (.2, 1, 0), .14, .07, .1, 4, 6), "cloth")
    # A scoop's worth, spilled and swept into a pan. A roll of cloth. Two long thermometers.
    p.paint(SAGE, slab((-.36, .925, .92), (.40, .035, .34), .012), "gloss")
    bark_chips(p, (-.36, .95, .92), (.13, .10), 8, 9, .02)
    for k, c in enumerate((ROSE, "#E9D6AE", DENIM)):
        folded(p, "body", (.10, .938 + k * .058, 2.18), (.50, .058, .36), c, "#F3E3C0", ((-.7, -.55), (.55, .7)), turned(.06 * k))
    for k in range(2):
        z = .10 + k * .16
        p.paint(PAINT, rod((-.44, .93, z), (.10, .93, z), .020, sides=6), "gloss")
        p.paint(RED, rod((-.30, .944, z), (.02, .944, z), .011, sides=5), "gloss")
        p.brass(ball((.13, .93, z), (.045, .026, .026), 5, 7))
        p.brass(ball((-.46, .932, z), (.03, .03, .03), 5, 7))
    # Under it: pots in stacks, a crate and a watering can.
    for x, z, many, r in ((.18, -2.05, 4, .19), (.22, -1.55, 3, .17), (.18, -1.08, 5, .15)):
        for k in range(many):
            p.put(CLAYS[(k + many) % 3], turn([(0, 0), (r * .72, 0), (r * .92, .10), (r, .10), (r, .155), (r * .7, .150), (0, .13)], 10, at=(x, .257 + k * .068, z)), "satin", tint=soft)
    for k in range(3):
        for s in (-1, 1):
            p.put([TIMBER_LIT, TIMBER, TIMBER_LIT][k], hard((.12 + s * .33, .32 + k * .12, .95), (.03, .10, .86)), "satin", vary=.05)
            p.put([TIMBER, TIMBER_LIT, TIMBER][k], hard((.12, .32 + k * .12, .95 + s * .42), (.66, .10, .03)), "satin", vary=.05)
    p.put(MOSS, ball((.12, .50, .95), (.29, .13, .38), 6, 12), "cloth", tint=lambda q, m: 1 + .14 * noise(q, 25))
    p.lathe(SAGE, [(0, 0), (.17, 0), (.18, .02), (.17, .28), (.12, .32), (.11, .35), (0, .35)], (.12, .257, 1.95), sides=14, finish="gloss")
    p.paint(SAGE, rod((.12, .36, 2.08), (.12, .60, 2.36), .030, .022, 7), "gloss")
    p.paint(SAGE, pipe([(.12, .33, 1.79), (.12, .55, 1.66), (.12, .68, 1.80), (.12, .60, 1.95)], .018, 3, 5, X), "gloss")
    # A work lamp at the far end, bent over the pots. The room's script puts its light there.
    with p.on((-.38, .905, -2.42)):
        p.lathe(SAGE, [(0, 0), (.13, 0), (.13, .02), (.05, .045), (0, .05)], sides=9, finish="gloss")
        p.paint(SOOT, pipe([(0, .03, 0), (-.02, .36, 0), (.06, .60, 0), (.24, .66, .04), (.34, .58, .06)], .016, 2, 4, Z), "metal")
        with p.on((.34, .47, .06)):
            p.lathe(SAGE, [(0, .13), (.05, .13), (.07, .10), (.17, -.02), (.16, -.02), (.05, .08)], sides=11, finish="gloss")
            p.put("#FFE3B0", ball((0, .015, 0), (.075, .085, .075), 4, 7), "glow")
    p.finish(7990, lambda t: t[..., 1].min() < .03, (-.66, 0, -2.70), (.66, 1.62, 2.70))


def cards():
    """Eight framed cards and a bigger one. No words: a drawing on each. The wall is at z -0.06."""
    p = Made("cards", room=2.0, seed=23)
    tones = [CLAY, "#5F7F5A", DENIM, "#A85A58", "#A8702C", RUST, "#8D7A9C", "#7D5238"]
    k = 0
    for col in range(5):
        for row in range(2):
            if col != 2:
                frame(p, ((col - 2) * 1.05, .4 - row * .8), .74, .54, tones[k], [TIMBER, TIMBER_LIT, "#A96D43"][k % 3], (-.02, .012, 0, .018, -.012)[k % 5])
                k += 1
    frame(p, (0, 0), 1.05, .80, "#8C4B32", TIMBER_DARK, 0, True)
    p.finish(5000, lambda t: True, (-2.55, -.75, -.06), (2.55, .75, .10))


def frame(p, at, w, h, ink, wood, lean, own=False):
    b = .075 if own else .052
    with p.on((at[0], at[1], -.06), turned(lean, 2)):
        p.paint(TIMBER_DARK, hard((0, 0, .016), (w - .02, h - .02, .032)))
        for s in (-1, 1):
            p.paint(wood, slab((0, s * (h - b) / 2, .042), (w, b, .075), .018))
            p.paint(wood, slab((s * (w - b) / 2, 0, .042), (b, h - b * 1.6, .070), .018))
        p.put("#FFF3D8", pad((0, 0, .034), w - b * 1.9, h - b * 1.9, .008, e=.012), "satin")
        inner = (w - b * 2) * .84, (h - b * 2) * .80
        for s in (-1, 1):  # A ruled edge.
            p.put(ink, hard((0, s * inner[1] / 2, .044), (inner[0], .010, .003)), "cloth")
            p.put(ink, hard((s * inner[0] / 2, 0, .044), (.010, inner[1], .003)), "cloth")
        size = h * (.29 if own else .27)
        with p.on((0 if own else -w * .13, .02, .041)):
            ink_spider(p, size, ink)
        if own:
            for s in (-1, 1):  # Brass corners, and a sprig.
                for t in (-1, 1):
                    p.put("#E2B04C", rbox((s * (w / 2 - .045), t * (h / 2 - .045), .062), (.10, .10, .045), .012), "metal", tint=worn)
                for i in range(4):
                    p.put("#7F9A55", ball((s * (.24 + .035 * i), -.13 + .075 * i, .046), (.034, .018, .005), 4, 6, turned(s * (.9 + .15 * i), 2)), "cloth")
            for x, wide in ((.30, .035), (.36, .014)):  # The glass, wiped today.
                p.put("#FFFFFF", hard((x, .17, .052), (wide, .20, .002), turned(-.6, 2)), "gloss")
            p.brass(pipe([(-.20, h / 2 - .02, .03), (0, h / 2 + .11, .02), (.20, h / 2 - .02, .03)], .009, 3, 4, Z))
            p.brass(ball((0, h / 2 + .105, .025), (.022, .022, .022), 5, 7))
        else:
            for i in range(3):  # Dots for how many: she counts by drawing.
                p.put(ink, cutout([(w * .20 + .020 * cos(a), .085 - i * .075 + .020 * sin(a)) for a in np.arange(7) * 2 * pi / 7], .047), "cloth")


def stove():
    p = Made("stove", {"fire": (0, 0, 0)}, 1.6, 29)
    p.paint(STONE, rbox((0, .03, 0), (1.10, .06, 1.02), .02), "cloth")
    for k in range(3):
        for j in range(3):
            p.put([STONE, "#B09F90", "#C9BBAA"][(k + j) % 3], pad(((k - 1) * .36, .058, (j - 1) * .33), .345, .315, .012, UP, .02), "cloth", vary=.05)
    for k in range(4):
        a = k * pi / 2 + pi / 4
        p.paint(SOOT, pipe([(.25 * cos(a), .24, .25 * sin(a)), (.34 * cos(a), .16, .34 * sin(a)), (.37 * cos(a), .07, .37 * sin(a))], .036, 2, 6, Y), "metal")
    p.lathe(SOOT, [(0, .18), (.30, .18), (.39, .22), (.40, .27), (.37, .30), (.38, .52), (.37, .74), (.41, .77), (.42, .82), (.38, .86), (.24, .90), (0, .92)], sides=20, finish="metal", tint=worn)
    for y in (.31, .735):
        p.brass(hoop((0, y, 0), .385, .016, n=20, sides=5))
    # Four little windows, so it glows whichever way you sit.
    for q in range(4):
        with p.on(rot=turned(q * pi / 2)):
            p.paint(SOOT_LIT, plate(pill(.34, .30, .07, 4), .31, .392, .012, at=(0, .53, 0)), "metal")
            with p.on(part="fire"):
                p.put(EMBER, plate(pill(.26, .22, .05, 4), .36, .400, .004, at=(0, .53, 0)), "glow")
            for x in (-.045, .045):
                p.paint(SOOT, hard((x, .53, .404), (.016, .23, .014)), "metal")
            p.paint(SOOT, hard((0, .53, .404), (.27, .016, .014)), "metal")
    p.put("#E2B04C", ball((.0, .345, .40), (.03, .03, .025), 4, 7), "metal")
    # The pipe, its collar, damper and hat.
    with p.on((.12, 0, -.10)):
        p.lathe(SOOT_LIT, [(0, .87), (.15, .87), (.15, .92), (.105, .95), (.10, .98), (.10, 1.62), (.12, 1.63), (.12, 1.68), (.10, 1.69), (.10, 2.62), (0, 2.62)], sides=12, finish="metal", tint=worn)
        p.brass(rod((.08, 1.32, 0), (.22, 1.32, 0), .012, sides=5))
        p.brass(ball((.23, 1.32, 0), (.03, .03, .03), 5, 7))
        p.lathe(SOOT, [(0, 2.60), (.15, 2.60), (.17, 2.64), (.06, 2.74), (0, 2.75)], sides=12, finish="metal")
    # A kettle keeping warm.
    with p.on((-.17, .875, .14)):
        p.lathe("#8AA9A0", [(0, 0), (.11, 0), (.135, .04), (.13, .10), (.07, .15), (0, .155)], sides=14, finish="gloss")
        p.put("#E2B04C", ball((0, .165, 0), (.022, .02, .022), 4, 6), "metal")
        p.paint("#8AA9A0", rod((-.09, .06, .06), (-.17, .14, .11), .024, .014, 6), "gloss")
        p.paint(SOOT, pipe([(.09, .12, -.05), (.06, .25, -.03), (-.06, .25, .03), (-.09, .12, .05)], .011, 3, 5, X), "metal")
    p.finish(4000, lambda t: t[..., 1].min() < .06, (-.56, 0, -.52), (.56, 2.76, .52))


def chair(name, old):
    """A low armchair turned to the stove. The old one has been sat in by somebody for years; the other by nobody."""
    p = Made(name, room=1.6, seed=31 + old)
    main, dark = ("#A67F6C", "#7F5B4E") if old else ("#7FA795", "#587F70")
    lump = (lambda q, n: 1 + .10 * noise(q, 9)) if old else soft
    with p.on(rot=turned(.95)):
        for x in (-.31, .31):
            for z in (-.28, .29):
                p.lathe(TIMBER_DARK, [(0, 0), (.028, 0), (.040, .05), (.028, .07), (.044, .14), (0, .15)], (x, 0, z), sides=8, e=0)
        p.put(dark, puff((0, .215, .0), (.38, .095, .36), .35, lat=7, lon=16), "cloth", tint=lump)
        seat_y = .335 if old else .365
        p.put(main, puff((0, seat_y, .07), (.265, .075 if old else .095, .30), .5, lat=7, lon=16), "cloth", tint=lump)
        tilt = turned(-.17, 0)
        p.put(dark, puff((0, .60, -.315), (.35, .38, .075), .38, tilt, 8, 16), "cloth", tint=lump)
        p.put(main, puff((.02 * old, .60 - .03 * old, -.225), (.275, .27, .080), .48, tilt, 7, 16), "cloth", tint=lump)
        for s in (-1, 1):
            low = .03 if old and s > 0 else 0
            p.put(dark, puff((s * .34, .40 - low / 2, .02), (.075, .165, .335), .4, lat=6, lon=12), "cloth", tint=lump)
            p.put(main, puff((s * .345, .545 - low, .02), (.092, .062, .345), .6, turned(-.0, 0), 6, 14), "cloth", tint=lump)
            p.put(TIMBER, plate(disc(.052, 10), 0, .022, .008, at=(s * .345, .545 - low, .352)), "satin")
        if old:
            # Patches, darned, and stuffing at one corner. A shawl over the back.
            for at, w, h, rot, c in (((-.03, .415, .16), .20, .17, UP @ turned(.2, 2), DENIM), ((.345, .580, .14), .10, .15, UP @ turned(.1, 2), MUSTARD)):
                p.put(c, pad(at, w, h, .016, rot, .02), "cloth", tint=lambda q, n: 1 + .10 * np.sin(q[:, 0] * 130))
                with p.on(at, rot):
                    for i in range(4):
                        for s in (-1, 1):
                            p.put("#F3E3C0", hard(((i - 1.5) * w * .26, s * h * .49, .012), (.010, .034, .010)), "cloth")
            p.put("#F3E8D2", ball((-.28, .885, -.30), (.055, .035, .040), 5, 8), "cloth")
            u = np.linspace(-1, 1, 11)
            rows = [np.c_[.12 + u * .15, np.full(11, y) + .012 * np.cos(u * 9), np.full(11, z) + .008 * np.sin(u * 13)] for y, z in ((.52, -.10), (.72, -.135), (.90, -.21), (.985, -.33), (.95, -.42), (.70, -.42))]
            pos, nor, idx = cloth(np.stack(rows), .016)
            p.put(RUST, (pos, nor, idx), "cloth", tint=lambda q, n: 1 + .16 * np.sign(np.sin(q[:, 1] * 42)))
        else:
            # Buttons, crisp piping, and a cushion nobody has leaned on.
            for x in (-.12, .12):
                for y in (.52, .72):
                    p.put(dark, ball((x, y, -.150 - (y - .6) * .17), (.020, .020, .012), 4, 7), "cloth")
            p.put("#F3E3C0", loop([(.262 * np.sign(cos(a)) * abs(cos(a))**.42, seat_y + .006, .07 + .297 * np.sign(sin(a)) * abs(sin(a))**.42) for a in np.linspace(0, 2 * pi, 29)], .011, None, 4, Y), "cloth")
            p.put(MUSTARD, puff((.10, .57, -.05), (.135, .135, .050), .5, turned(.35, 2) @ turned(-.35, 0), 6, 12), "cloth", tint=soft)
            p.put(RUST, ball((.10, .57, .0), (.022, .022, .014), 4, 6), "cloth")
    p.finish(3000, lambda t: t[..., 1].min() < .02, (-.56, 0, -.56), (.56, 1.05, .56))


def shell():
    """The walls' ribs and old whitened panes, the boards of the walk, and bricks where no floor was laid."""
    p = Made("shell", room=5.0, seed=37)
    rng = np.random.default_rng(8)
    walls = [((0, 0, -7), I3, 26.0, 12, [(-10, 2.35), (10, 2.75)]), ((-13, 0, 0), WEST, 14.0, 7, [(0, 1.0), (-3, 0), (3, 0)])]
    for at, rot, wide, bays, busy in walls:
        way = rot @ Z
        p.bricks(at, way, wide - .02, 3, .66, .20, skip=(lambda x, r: abs(x) < .92) if wide < 20 else None, seed=int(wide), deep=.030)
        with p.on(at, rot):
            gaps = [(-wide / 2, -.90), (.90, wide / 2)] if wide < 20 else [(-wide / 2, wide / 2)]
            for a, b in gaps:
                p.paint(TIMBER, slab(((a + b) / 2, .655, .04), (b - a, .10, .13), .022))
            p.paint(TIMBER, slab((0, 3.10, .035), (wide, .17, .11), .025))
            step = wide / bays
            behind = [(-12.2, -7.8), (7.4, 12.6)] if wide > 20 else []  # No rib through the sign or the cards.
            for k in range(bays + 1):
                x = float(np.clip(-wide / 2 + k * step, -wide / 2 + .07, wide / 2 - .07))
                if wide < 20 and abs(x) < 1.05:
                    x = np.sign(x) * 1.0
                if any(a < x < b for a, b in behind):
                    continue
                p.paint(PAINT_DIM, slab((x, 1.88, .035), (.13, 2.40, .10), .022))
            for k in range(bays):
                x = -wide / 2 + (k + .5) * step
                if wide < 20 and abs(x) < .5:
                    p.put("#A8947A", pad((0, 2.70, 0), 1.82, .58, .010, e=.02), "satin")
                    continue
                if any(abs(x - c) < w - .3 for c, w in busy if w > 1):  # Boards behind what hangs there.
                    for j in range(3):
                        p.put(["#9A6A48", "#A57350", "#936344"][(j + k) % 3], pad((x + (j - 1) * (step - .14) / 3, 1.86, 0), (step - .16) / 3, 2.30, .014, e=.016), "satin", vary=.05)
                    continue
                for y, h in ((1.24, 1.02), (2.38, 1.18)):
                    for s in (-1, 1):
                        p.put(["#B9A183", "#AD9679", "#C4AD8E"][rng.integers(3)], pad((x + s * (step - .13) / 4, y, 0), (step - .13) / 2 - .035, h, .008, e=.03), "gloss", tint=soft, vary=.05)
                if k in (4, 7) and wide > 20:  # A cloth blind, half down.
                    u = np.linspace(-1, 1, 7)
                    for j in range(4):
                        g = [np.c_[x + u * (step * .5 - .10), np.full(7, 2.98 - .30 * (j + q)), np.full(7, .035 + .035 * sin(pi * q))] for q in (0, .5, 1)]
                        p.put(["#B98E5E", RUST][j % 2] if k == 4 else ["#B98E5E", SAGE][j % 2], flat(np.stack(g), rot[:, 2] if False else Z), "cloth", tint=soft)
                    p.paint(TIMBER_DARK, rod((x - step * .5 + .08, 1.78, .05), (x + step * .5 - .08, 1.78, .05), .024, sides=5))
    # The walk.
    x, k = -5.0, 0
    while x < 11.9:
        w = min(.425, 12.0 - x)
        p.put([TIMBER, "#A96D43", TIMBER_LIT, "#B0744A"][rng.integers(4)], pad((x + w / 2, .018, rng.uniform(-.008, .008)), w - .02, 1.97, .016, UP, .018), "satin", tint=lambda q, n: 1 + .05 * np.sin(q[:, 2] * 5), vary=.05)
        x += w
        k += 1
    # Bricks laid flat under the airlock, the bench, the chairs and the stove.
    for x0, x1, z0, z1 in ((-7, -5, -7, -1), (-7, -5, 1, 7), (11, 13, -3, 3), (7, 13, 5, 7)):
        nx, nz = int(round((x1 - x0) / .5)), int(round((z1 - z0) / .667))
        sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
        for i in range(nx):
            for j in range(nz + i % 2):
                a, b = max(z0, z0 + (j - .5 * (i % 2)) * sz), min(z1, z0 + (j + 1 - .5 * (i % 2)) * sz)
                p.put(BRICKS[rng.integers(5)], pad((x0 + (i + .5) * sx, -.048, (a + b) / 2), sx - .03, b - a - .03, .042, UP, .025), "cloth", vary=.07)
    # The two low walls get a coping.
    p.paint(TIMBER, slab((0, .205, 7.1), (26.4, .05, .24), .018, rows=6))
    p.paint(TIMBER, slab((13.1, .205, 0), (.24, .05, 14.0), .018, rows=4))
    p.finish(7900, lambda t: True, (-13.2, -.06, -7.2), (13.24, 3.2, 7.24))


MAKERS = {"house": house, "door": door, "lamp": lamp, "sign": sign, "bay": bay, "porch": porch, "red_lamp": red_lamp, "bench": bench, "cards": cards,
          "stove": stove, "chair1": lambda: chair("chair1", 1), "chair2": lambda: chair("chair2", 0), "shell": shell}

if __name__ == "__main__":
    faults = 0
    for name in [a for a in sys.argv[1:] if a in MAKERS] or MAKERS:
        try:
            MAKERS[name]()
        except AssertionError as fault:
            print("FAULT", name, str(fault)[:200])
            faults += 1
    sys.exit(1 if faults else 0)
