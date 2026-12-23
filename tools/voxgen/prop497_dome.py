"""The dome's furniture for the cute look, written to assets/voxels_cute/prop_<id>.glb.
Run: python tools/voxgen/prop497_dome.py [id ...]"""
from math import sqrt

from prop497_kit import *


def lamp():
    """A pendant: enamel shade, milky globe, brass cap. `cable` is one meter, stretched to the roof."""
    p = Prop("prop_dome_lamp")
    shade = [(.10, .52), (.17, .50), (.30, .42), (.41, .30), (.475, .18), (.49, .115)]
    n = 40

    def bands(pos, nor):
        c = np.repeat(rgb(CORAL)[None], len(pos), 0)
        c[(pos[:, 1] < .235)] = rgb(CREAM)
        c[(pos[:, 1] < .135)] = rgb(CORAL)
        return c * (1 - .06 * (np.arange(len(pos)) % 5 == 0))[:, None]
    fine = np.interp(np.linspace(0, 1, 15), np.linspace(0, 1, 6), [q[0] for q in shade]), np.interp(np.linspace(0, 1, 15), np.linspace(0, 1, 6), [q[1] for q in shade])
    rows = np.c_[fine][::-1]
    cut = []
    for r, y in rows:
        cut.append((r, y))
    for edge in (.235, .135):
        r = np.interp(edge, rows[:, 1], rows[:, 0])
        cut += [(r + .0004, edge - .001), (r, edge + .001)]
    cut = A(sorted(cut, key=lambda q: q[1]))
    p.put(CORAL, turn(cut, n), "gloss", tint=bands)
    pos, nor, idx = turn(cut * (.955, 1) - (0, .012), n)
    p.put("#FFE9B8", (pos, -nor, idx), "satin")
    p.put(BRASS, hoop((0, .112, 0), .484, .016, n=n, sides=7), "metal")
    p.lathe(BRASS, [(.0, .49), (.125, .49), (.13, .53), (.08, .555), (.06, .59), (.03, .60), (0, .60)], sides=18, finish="metal")
    p.put("#FFD98A", ball((0, .165, 0), (.185, .165, .185), 11, 20), "glow")
    for k in range(4):
        a = k * pi / 2 + pi / 4
        way = A([cos(a), 0, sin(a)])
        p.put(BRASS, pipe([way * .47 + Y * .115, way * .33 + Y * .07, way * .20 + Y * .012, way * .04 + Y * .008], .008, 4, 5, Y), "metal")
    p.put(BRASS, hoop((0, .062, 0), .30, .007, n=28, sides=5), "metal")
    y = np.linspace(0, 1, 13)
    p.put("#6B4A3C", rod((0, 0, 0), (0, 1, 0), .024, sides=8), "cloth", "cable")
    p.write()


def airlock():
    """The way out: a round pressure door in two leaves, with a wheel, two lit portholes and a sill."""
    p = Prop("prop_airlock")
    mid = A([0, 1.5, 0])

    def low(shape, y=.0):
        pos, nor, idx = shape
        pos = pos.copy()
        pos[:, 1] = pos[:, 1].clip(y)
        return pos, nor, idx

    def ring(color, profile, finish="satin", sides=36, tint=None, y=0.0):
        p.put(color, low(turn(crisp(profile, .02), sides, FRONT, mid), y), finish, "body", tint)
    ring(CREAM, [(1.62, -.30), (1.75, -.28), (1.75, .08), (1.68, .19), (1.55, .22), (1.47, .16), (1.44, .04), (1.44, -.05)])
    ring(TEAL, [(1.752, -.10), (1.775, -.08), (1.775, .0), (1.752, .02)], y=.001)
    p.put(LIT, low(hoop(mid + Z * .10, 1.425, .040, FRONT, 44, 5), .012), "glow")
    ring(SLATE, [(1.44, -.02), (1.33, .015)], "metal", y=.01)
    for k in range(12):
        a = (k + .5) * pi / 6
        at = mid + A([cos(a), sin(a), 0]) * 1.61
        if at[1] < .25:
            continue
        rot = turned(a - pi / 2)
        p.box(TEAL, at + Z * .185, (.21, .31, .12), .035, rot=rot)
        for s in (-1, 1):
            p.lathe(BRASS, [(0, 0), (.032, 0), (.028, .024), (0, .03)], at + Z * .243 + rot @ A([0, s * .085, 0]), FRONT, 7, "metal", 0)
    for s in (-1, 1):
        r, a = 1.35, np.linspace(-pi / 2, pi / 2, 25)
        half = np.c_[np.cos(a) * r, np.sin(a) * r + 1.5]
        half[:, 0] = half[:, 0].clip(.012)
        half[:, 0] *= s
        p.put("#5A7F88", plate(half, -.06, .03, .02), "satin")
        c = A([s * .60, 1.5])
        inner = c + (half - c) * (.80, .84)
        p.put("#79A5A8", plate(inner, .02, .062, .022), "satin")
        # The porthole and the evening behind it.
        at = A([s * .62, 1.92, .06])
        p.lathe(BRASS, [(.20, 0), (.285, 0), (.285, .035), (.25, .055), (.205, .035), (.20, .0)], at, FRONT, 22, "metal", .008)
        dusk = lambda q, m: rgb("#F2935C") + (rgb("#3B4F80") - rgb("#F2935C")) * np.clip((q[:, 1:2] - 1.74) / .34, 0, 1)
        g = np.stack([np.c_[np.cos(np.arange(25) * pi / 12) * .206 * t, np.sin(np.arange(25) * pi / 12) * .206 * t, np.full(25, .012)] for t in (0.001, .35, .7, 1)])
        p.put(LIT, flat(g + at, Z), "glow", tint=dusk)
        p.put("#A8563F", plate(A([(-.17, -.115), (-.06, -.05), (.03, -.075), (.10, -.03), (.175, -.10), (.09, -.18), (-.09, -.18)]), .0, .018, .004, at=at + Z * .001), "satin")
        for k in range(6):
            t = k * pi / 3 + pi / 6
            p.put(BRASS, ball(at + A([cos(t) * .265, sin(t) * .265, .045]), (.016, .016, .012), 4, 6), "metal")
        # Hand rail, vents and the painted kick plate.
        x = s * .235
        p.put(CORAL, pipe([(x, 1.02, .055), (x, 1.02, .13), (x, 1.10, .14), (x, 1.40, .14), (x, 1.62, .14), (x, 1.70, .13), (x, 1.70, .055)], .026, 2, 7, X), "gloss")
        for y in (1.02, 1.70):
            p.lathe(BRASS, [(0, 0), (.045, 0), (.045, .012), (.03, .02), (0, .02)], (x, y, .06), FRONT, 10, "metal", 0)
        for k in range(4):
            p.box(SLATE, (s * .72, 1.14 + k * .075, .068), (.46 - abs(k - 1.5) * .04, .032, .024), .011)
        for k in range(4):
            u = .13 + k * .165
            quad = A([(u, .46), (u + .165, .46), (u + .115, .74), (u - .05, .74)]) * (s, 1)
            p.put(CREAM if k % 2 else CORAL, plate(quad, .05, .078, .006), "satin")
    for y in (.94, 2.12, 2.42):
        p.box(SLATE, (0, y, .055), (.30, .115, .09), .03, seg=2)
        for s in (-1, 1):
            p.put(BRASS, ball((s * .10, y, .10), (.02, .02, .012), 4, 6), "metal")
    hub = A([0, 1.36, 0])
    p.lathe(SLATE, [(0, .02), (.15, .02), (.15, .07), (.09, .10), (.05, .11), (.05, .17), (0, .17)], hub, FRONT, 16, "metal", 0)
    p.put(CORAL, hoop(hub + Z * .165, .19, .028, FRONT, 22, 6), "gloss")
    for k in range(5):
        a = k * 2 * pi / 5 + pi / 2
        p.put(CORAL, rod(hub + Z * .165, hub + A([cos(a) * .19, sin(a) * .19, .165]), .017, sides=6), "gloss")
    p.lathe(BRASS, [(0, .15), (.055, .15), (.055, .185), (.03, .205), (0, .21)], hub, FRONT, 14, "metal")
    p.box(CREAM, (0, .05, .04), (2.52, .10, .46), .035, seg=2)
    p.box(SLATE, (0, .098, .05), (2.32, .022, .34), .01)
    for k in range(5):
        p.box(STEEL, (0, .108, -.04 + k * .044), (2.24, .014, .016), .006, "metal")
    p.write()


def chest(p, w, h, d, drawers=2):
    """A little cabinet: drawers on the left, an open cubby on the right, a board top with a runner."""
    t, foot = .035, .07
    y0, y1, x1, z1 = foot, h - .055, w / 2 - .035, d / 2 - .035
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.lathe(WOOD_DARK, [(0, 0), (.034, 0), (.045, .025), (.034, .055), (.05, .062), (.05, .08), (0, .08)], (sx * (x1 - .07), 0, sz * (z1 - .06)), sides=12)
    p.box(WOOD, (0, y0 + t / 2, 0), (2 * x1, t, 2 * z1), .012)
    for sx in (-1, 1):
        p.planks(WOOD, (sx * x1 - t * (sx > 0), sx * x1 + t * (sx < 0)), (y0, y1), (-z1, z1), 0, 4, t)
    p.planks(WOOD, (-x1, x1), (y0, y1), (-z1, -z1 + t), 0, 5, t, axis=0)
    cut = x1 * .12
    p.box(WOOD, (cut, (y0 + y1) / 2, .0), (t, y1 - y0, 2 * z1 - .01), .01)
    p.box(WOOD_DARK, (0, y1 - .012, z1 - .012), (2 * x1, .036, .03), .008)
    # Drawers, each its own board standing proud of the case.
    wide, tall = x1 + cut - t * 1.6, (y1 - y0 - t - .045) / drawers
    for k in range(drawers):
        at = A([(-x1 + cut) / 2 + .003, y0 + t + .008 + tall * (k + .5), z1 - .006])
        p.box(WOOD_LIT, at, (wide, tall - .014, .045), .014, seg=2, vary=.04)
        p.box(WOOD, at + Z * .022, (wide - .075, tall - .085, .012), .005, vary=.04)
        for s in (-1, 1):
            p.knob(at + A([s * wide * .22, 0, .027]), .02)
    # What the cubby holds: a jar of moss, a folded cloth, a pot of brushes.
    floor, room = y0 + t, x1 - t - cut
    a = A([cut + room * .30, floor, z1 - .13])
    p.lathe(LEAF, [(0, .004), (.062, .004), (.066, .05), (.05, .085), (0, .095)], a, sides=12, finish="cloth", e=.01)
    p.put(LEAF_LIT, ball(a + A([.02, .085, .012]), (.036, .026, .034), 5, 8), "cloth")
    p.lathe(GLASS, [(.0, 0), (.078, 0), (.084, .02), (.084, .13), (.062, .155), (.062, .17)], a, sides=16, finish="glass")
    p.lathe(CORAL, [(0, .168), (.07, .168), (.07, .195), (.05, .205), (0, .207)], a, sides=14)
    b = A([cut + room * .74, floor, z1 - .15])
    for k, c in enumerate((TEAL, CREAM, CORAL)):
        p.box(c, b + Y * (.022 + k * .042), (room * .40 - k * .012, .042, .18 - k * .008), .02, "cloth", seg=2)
    # The top, its full size, and the runner that hangs over the front.
    p.planks(WOOD_LIT, (-w / 2, w / 2), (h - .058, h - .001), (-d / 2, d / 2 - .001), 0, 4, .058, r=.016)
    front = d / 2
    path = [(h + .002, -d / 2 + .10), (h + .002, 0), (h + .002, front - .035), (h - .006, front + .001), (h - .05, front + .008), (h - .14, front + .010)]
    for x, wd, color, lift in ((0, .44, CREAM, 0), (-.15, .035, TEAL, .003), (.15, .035, TEAL, .003), (0, .10, CORAL, .003)):
        p.put(color, drape([(y + lift * .6, z + lift) for y, z in path], wd, .004, 5, at_x=x), "cloth")
    for k in range(9):
        x = -.2 + k * .05
        p.put(CORAL if k % 2 else TEAL, ball((x, h - .15, front + .010), (.012, .017, .010), 5, 7), "cloth")


def stand():
    p = Prop("prop_tank_stand", 3)
    chest(p, 1.4, .6, .8)
    p.write()


def pairing():
    p = Prop("prop_pairing_cabinet", 5)
    chest(p, 1.7, .75, .8, 3)
    # The socket the status light sits in.
    p.lathe(BRASS, [(0, 0), (.045, 0), (.045, .012), (.03, .026), (0, .026)], (.48, .75, .36), sides=14, finish="metal", e=.004)
    p.write()


def leaf_rosette(p, at, r, count, high, color=LEAF, tip=LEAF_LIT, tall=.6, turn_by=0.0):
    """A small head of lettuce, or a seedling with few leaves."""
    for k in range(count):
        a = k * 2.399 + turn_by
        t = 1 - k / count * .65
        way = A([cos(a), 0, sin(a)])
        side = A([-sin(a), 0, cos(a)])
        s = np.linspace(0, 1, 5)
        grid = []
        for q in s:
            w = r * .62 * t * sin(pi * min(q * .78 + .16, 1)) + .002
            mid = way * r * t * q + Y * (high * (q * (1.3 - tall * t * q)) * (1.25 - t * .4))
            grid.append(np.stack([mid + side * w * u + Y * abs(u) * w * .35 for u in (-1, 0, 1)]))
        shade = np.repeat(s, 3)[:, None]
        pos, nor, idx = flat(np.stack(grid) + at)
        k2 = 1 - .12 * (k % 2)
        paint = lambda q, m, shade=shade, k2=k2: (rgb(color) + (rgb(tip) - rgb(color)) * shade) * k2
        p.put(color, (pos, nor, idx), "cloth", tint=paint)
        p.put(color, (pos - Y * .001, -nor, idx), "cloth", tint=lambda q, m, f=paint: f(q, m) * .7)


def fish(p, at, size, face, color, patch):
    """Seen mostly from above: a plump body, a fanned tail, fins and two eyes."""
    rot = turned(face)
    s = np.linspace(0, 1, 9)
    fat = np.interp(s, [0, .10, .35, .7, .92, 1], [.02, .13, .19, .11, .045, .04]) * size
    a = np.arange(10) * 2 * pi / 10
    grid = np.stack([np.stack([np.cos(a) * f, np.sin(a) * f * 1.05, np.full(10, (.5 - q) * size * 1.0)], -1) for q, f in zip(s, fat)])
    bend = np.sin((grid[..., 2] / size) * 3.0) * .06 * size
    grid[..., 0] += bend

    def paint(q, m):
        local = (q - at) @ rot
        spots = (np.sin(local[:, 2] / size * 17 + 1) + np.cos(local[:, 0] / size * 14) > .7) & (local[:, 1] > -.03 * size)
        c = np.where(spots[:, None], rgb(patch), rgb(color))
        return c * np.where(local[:, 1:2] < -.05 * size, 1.1, 1.0)
    pos, nor, idx = sheet(grid, True, Z, -Z, (0, 0, 0))
    p.put(color, (pos @ rot.T + at, nor @ rot.T, idx), "satin", tint=paint)

    def fin(points):
        q = A(points, float) * size
        g = np.stack([q[:2], (q[:2] + q[2:]) / 2, q[2:]])
        pos, nor, idx = cloth(g, .006)
        p.put(patch, (pos @ rot.T + at, nor @ rot.T, idx), "satin")
    fin([(-.05, .02, -.44), (-.09, .05, -.44), (-.20, .06, -.78), (-.05, .06, -.66)])
    fin([(-.09, .05, -.44), (-.05, .02, -.44), (-.02, .04, -.68), (.10, .03, -.74)])
    for t in (-1, 1):
        fin([(t * .15, -.02, .18), (t * .13, -.02, .04), (t * .32, -.05, .08), (t * .27, -.05, -.06)])
        p.put(INK, ball(at + rot @ (A([t * .115, .06, .36]) * size), (.028 * size,) * 3, 5, 7), "gloss")


def fishtank():
    """An aquaponics tank: fish and lily pads in open water, lettuces in a raft along the back."""
    p = Prop("prop_fish_tank", 7)
    w, h, d = 1.0, .6, .6
    p.box(WOOD, (0, .045, 0), (w, .09, d), .025, seg=2)
    p.box(WOOD_LIT, (0, .098, 0), (w - .05, .022, d - .05), .01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(CREAM, (sx * (w / 2 - .025), .33, sz * (d / 2 - .025)), (.045, .46, .045), .018, seg=2)
    top = h - .022
    for sz in (-1, 1):
        p.box(CREAM, (0, top, sz * (d / 2 - .025)), (w, .044, .05), .02, seg=2)
    for sx in (-1, 1):
        p.box(CREAM, (sx * (w / 2 - .025), top, 0), (.05, .044, d - .05), .02, seg=2)
    # Gravel and stones, then the water as one closed piece.
    xs, zs = np.linspace(-.46, .46, 13), np.linspace(-.26, .26, 8)
    g = np.stack([np.c_[xs, .135 + .02 * np.sin(xs * 9 + z * 14) + .012 * np.cos(z * 22 - xs * 5), np.full(13, z)] for z in zs])
    spots = p.rng.random(len(xs) * len(zs))
    p.put("#D9B98A", flat(g), "cloth", tint=lambda q, m: rgb("#D9B98A") * (.8 + .3 * spots)[:, None])
    for x, z, r, c in ((-.30, .10, .07, "#8D8FA3"), (-.19, .17, .045, "#B58E7B"), (.36, .15, .06, "#8D8FA3"), (.27, .20, .035, CLAY), (.05, .19, .03, "#B9B2A6")):
        p.put(c, ball((x, .15 + r * .35, z), (r, r * .75, r * .85), 6, 9), "satin")
    p.lathe(CLAY, [(.055, 0), (.062, .0), (.078, .11), (.092, .11), (.092, .135), (.07, .135), (.055, .03), (0, .03)], (.12, .20, .10), turned(1.25, 2) @ I3, 14, e=.004)
    for x, z, high, k in ((-.40, .02, .30, 0), (-.36, -.05, .36, 1), (.42, .02, .33, 2), (-.05, -.02, .26, 3)):
        for j in range(3):
            a = j * 2.1 + k
            pts = [(x, .14, z), (x + .02 * cos(a), .14 + high * .35, z + .02 * sin(a)), (x + .03 * cos(a + 1), .14 + high * .7, z + .02 * sin(a + 1)), (x + .05 * cos(a), .14 + high * (1 - j * .16), z + .03 * sin(a))]
            p.put(LEAF, lock(pts, .022, .35, 3, 6, X), "cloth")
    water = .535
    # A painted back sheet, so that the water reads blue from the front.
    p.put("#4FB4DC", rbox((0, .32, -.268), (w - .08, .43, .012), .004), "satin", tint=lambda q, m: rgb("#2F86BE") + (rgb("#8FDCEB") - rgb("#2F86BE")) * np.clip((q[:, 1:2] - .12) / .42, 0, 1))
    p.put("#3FA9DC", rbox((0, (water + .11) / 2, 0), (w - .055, water - .11, d - .055), .012), "glass")
    fish(p, A([-.21, .44, .13]), .32, 1.1, "#F07A3C", "#FFF1DC")
    fish(p, A([.14, .33, .16]), .27, -1.9, "#FFF1DC", "#EE6B3B")
    fish(p, A([.29, .45, .04]), .24, 2.6, "#F2B23E", "#F7DFA0")
    # Lily pads and one flower on the water, waterline kept clear of the surface.
    for x, z, r, a in ((-.40, .20, .055, .4), (.37, .19, .062, 2.2), (.43, .09, .038, 4.0), (-.02, .235, .035, 1.0)):
        o = np.linspace(a, a + 2 * pi - .5, 15)
        g = np.stack([np.c_[x + np.cos(o) * r * t, np.full(15, water + .004 + .006 * t * t), z + np.sin(o) * r * t] for t in (.05, .55, 1)])
        p.put(LEAF, flat(g), "satin", tint=lambda q, m: np.repeat(rgb(LEAF)[None], len(q), 0) * np.repeat([1.25, 1.08, .92], 15)[:, None])
    for k in range(7):
        a = k * 2 * pi / 7
        p.put("#F6B7C0", ball((.37 + cos(a) * .018, water + .02, .19 + sin(a) * .018), (.012, .017, .012), 5, 6), "satin")
    p.put("#F7D25A", ball((.37, water + .024, .19), (.010, .012, .010), 5, 6), "satin")
    # The planting raft along the back.
    p.box(WOOD_LIT, (0, .565, -.17), (w - .07, .045, .20), .012, seg=2)
    p.box(WOOD, (0, .578, -.075), (w - .07, .040, .02), .008)
    for k in range(5):
        x = -.37 + k * .185
        p.lathe(SOIL, [(0, .585), (.055, .585), (.055, .592), (0, .597)], (x, 0, -.175), sides=12, finish="cloth", e=.003)
        purple = k in (1, 4)
        leaf_rosette(p, A([x, .592, -.175]), .088 if k % 2 else .098, 9, .036, "#7E4A6B" if purple else LEAF, "#C48AA5" if purple else "#B5DB6B", turn_by=k)
    # The pump and its pipe up to the raft.
    p.box(TEAL, (.44, .44, -.12), (.05, .13, .09), .02, seg=2)
    p.put(CORAL, pipe([(.455, .50, -.12), (.455, .575, -.12), (.44, .605, -.13), (.42, .612, -.15)], .010, 4, 7, X), "gloss")
    p.write(trim=(1, .985, 1))


def feeder():
    """The roach box: a stool with a drawer, and a clear tub of bran under a wooden rim."""
    p = Prop("prop_feeder", 9)
    w, h, d = .52, .6, .42
    for sx in (-1, 1):
        for sz in (-1, 1):
            a, b = A([sx * .225, 0, sz * .175]), A([sx * .195, .56, sz * .15])
            p.box(WOOD, (a + b) / 2 + Y * .006, (.052, .55, .052), .016, seg=2, vary=.05)
            p.lathe(CORAL, [(0, 0), (.036, 0), (.038, .03), (.030, .045), (0, .045)], a * (.965, 1, .965), sides=10)
    for y, z in ((.17, .16), (.17, -.16)):
        p.put(WOOD_DARK, rod((-.205, y, z), (.205, y, z), .015), "satin")
    p.planks(WOOD, (-.205, .205), (.185, .205), (-.165, .165), 0, 3, .02)
    # On the shelf: the sack the bran comes from.
    sack = A([(.0, .205), (.12, .205), (.135, .235), (.13, .29), (.10, .345), (.05, .365), (.07, .392), (.0, .385)])
    p.put("#D8B98A", turn(sack, 16, np.diag([1, 1, .8]), (-.05, 0, .01)), "cloth")
    p.put(CORAL, hoop((-.05, .362, .01), .054, .009, np.diag([1, 1, .85]), 14, 5), "cloth")
    p.lathe(TEAL, [(0, 0), (.036, 0), (.042, .09), (.035, .09), (.03, .01), (0, .01)], (.13, .205, .05), sides=12, e=.004)
    p.box(WOOD_LIT, (0, .485, 0), (.45, .15, .34), .018, seg=2)
    p.box(CREAM, (0, .487, .172), (.36, .108, .03), .013, seg=2)
    p.knob((0, .487, .184), .022)
    p.planks(WOOD_LIT, (-w / 2, w / 2), (h - .042, h), (-d / 2, d / 2), 0, 3, .042, r=.014)
    # Bran, a curl of egg box for them to hide in, and a slice of carrot.
    xs, zs = np.linspace(-.212, .212, 15), np.linspace(-.152, .152, 11)
    g = np.stack([np.c_[xs, .678 + .0035 * np.sin(xs * 60 + z * 41) + .003 * np.cos(z * 77 - xs * 33), np.full(15, z)] for z in zs])
    spots = p.rng.random(165)
    p.put("#E0B878", flat(g), "cloth", tint=lambda q, m: rgb("#E0B878") * (.82 + .28 * spots)[:, None])
    for sx in (-1, 1):
        p.put("#C99A5E", rbox((sx * .213, .641, 0), (.006, .072, .31), .002), "cloth")
    for sz in (-1, 1):
        p.put("#C99A5E", rbox((0, .641, sz * .153), (.428, .072, .006), .002), "cloth")
    xs, zs = np.linspace(-.20, -.03, 13), np.linspace(-.145, -.095, 5)
    g = np.stack([np.c_[xs, .70 + .017 * np.sin((xs + .2) * 110) * np.sin((z + .145) * 62 + .6), np.full(13, z)] for z in zs])
    p.put("#9DA8A0", cloth(g, .005), "cloth")
    for x, z in ((.185, -.115), (.16, -.135)):
        p.put("#F08A3C", ball((x, .688, z), (.022, .007, .022), 5, 10), "satin")
    # The tub: clear sides between a foot and a rim, and a rest for the cup across one corner.
    for y, c, t in ((.607, TEAL, .020), (.790, CREAM, .024)):
        for sz in (-1, 1):
            p.box(c, (0, y, sz * .163), (.468, t, .022), .009)
        for sx in (-1, 1):
            p.box(c, (sx * .223, y, 0), (.022, t, .33), .009)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(CREAM, (sx * .222, .70, sz * .162), (.020, .18, .020), .008)
    for sz in (-1, 1):
        p.box(GLASS, (0, .70, sz * .163), (.43, .17, .006), .002, "glass")
    for sx in (-1, 1):
        p.box(GLASS, (sx * .223, .70, 0), (.006, .17, .31), .002, "glass")
    p.box(WOOD_LIT, (.14, .793, 0), (.13, .013, .33), .005)
    p.write()


def tap():
    """The water tap: a hooped half barrel with a full basin and a brass swan neck."""
    p = Prop("prop_water_tap", 11)
    staves, r = 14, lambda y: .150 + .020 * sin(pi * min(max(y / .5, 0), 1))
    for k in range(staves):
        a0, a1 = (k + .03) * 2 * pi / staves, (k + .97) * 2 * pi / staves
        rows = []
        for y in (0, .02, .14, .28, .40, .50, .515):
            q = r(y) - (.012 if y in (0, .515) else 0)
            a = np.array([a0, a0 + .02, (a0 + a1) / 2, a1 - .02, a1])
            k2 = q * A([.965, .995, 1.012, .995, .965])
            rows.append(np.c_[np.cos(a) * k2, np.full(5, y), np.sin(a) * k2])
        pos, nor, idx = sheet(np.stack(rows), False, out=(0, .25, 0))
        p.put(WOOD_LIT if k % 2 else WOOD, (pos, nor, idx), "satin", vary=.06)
    p.lathe(WOOD_DARK, [(0, .004), (.135, .004), (.135, .02)], sides=14)
    for y in (.09, .41):
        p.put(BRASS, hoop((0, y, 0), r(y) + .003, .006, n=28, sides=6, depth=.017), "metal")
    p.lathe(CREAM, [(.10, .49), (.155, .50), (.168, .53), (.170, .555), (.160, .564), (.146, .558), (.128, .52), (0, .512)], sides=28, finish="gloss")
    a = np.linspace(0, 2 * pi, 29)
    g = np.stack([np.c_[np.cos(a) * .143 * t, .5475 + .0025 * np.sin(np.full(29, t * 16)), np.sin(a) * .143 * t] for t in (.02, .2, .4, .6, .8, 1)])
    p.put("#7CCDE8", flat(g), "gloss", tint=lambda q, m: rgb("#7CCDE8") * np.repeat([1.15, .95, 1.1, .92, 1.05, .9], 29)[:, None])
    p.lathe(BRASS, [(.0, .552), (.035, .552), (.035, .575), (.02, .59), (.02, .66), (.028, .67), (.028, .69), (.018, .70), (0, .70)], (0, 0, -.125), sides=14, finish="metal", e=.004)
    p.put(BRASS, pipe([(0, .69, -.125), (0, .80, -.125), (0, .862, -.095), (0, .874, -.045), (0, .845, .005), (0, .79, .012)], .016, 5, 10, X), "metal")
    p.lathe(BRASS, [(.0, .0), (.022, .0), (.024, .03), (.017, .036), (0, .036)], (0, .775, .012), sides=12, finish="metal", e=.003)
    p.put("#A9E4F5", ball((0, .752, .012), (.009, .015, .009), 6, 8), "gloss")
    p.lathe(BRASS, [(0, .872), (.012, .872), (.012, .908), (0, .908)], (0, 0, -.062), sides=10, finish="metal", e=.003)
    for k in range(4):
        a = k * pi / 2 + .5
        way = A([cos(a), 0, sin(a)])
        at = A([0, .915, -.062])
        p.put(CORAL, rod(at, at + way * .052, .009, .011, 7), "gloss")
        p.put(CORAL, ball(at + way * .056, (.016,) * 3, 6, 9), "gloss")
    p.put(CREAM, ball((0, .922, -.062), (.018, .013, .018), 6, 10), "gloss")
    p.write()


def screen(p, at, w, h, tip, case, light):
    """A rounded screen leaning back; gives the turn and a place on its glass."""
    rot = pitch(tip)
    at = A(at, float)
    p.box(case, at, (w, h, .085), .04, rot=rot, seg=2)
    p.put(SLATE, plate(pill(w - .07, h - .07, .05), .03, .050, .006, rot, at), "satin")
    k = len(pill(1, 1, .1))
    glass = lambda q, m: rgb(light) * (.52 + .30 * np.clip(((q - at) @ rot)[:, 1:2] / h + .5, 0, 1))
    p.put(light, plate(pill(w - .12, h - .12, .04), .045, .056, .004, rot, at), "glow", tint=glass)
    return lambda x, y, z=.057: at + rot @ A([x, y, z]), rot


def travel():
    """The fast travel desk: a globe of Mars, a throw lever, and the map on a leaning screen."""
    p = Prop("prop_travel_desk", 13)
    p.box(SLATE, (0, .045, 0), (1.10, .09, .52), .03, seg=2)
    p.box(TEAL, (0, .42, 0), (1.12, .70, .50), .05, seg=2)
    for sx in (-1, 1):
        p.box(CREAM, (sx * .575, .45, 0), (.05, .84, .60), .022, seg=2)
    p.box(CREAM, (0, .845, 0), (1.20, .11, .60), .045, seg=2)
    p.box(SLATE, (0, .895, .055), (1.02, .012, .40), .005)
    # The front: a speaker grille, a hatch with two catches and a coral belt.
    p.box(CORAL, (0, .655, .252), (1.06, .05, .022), .010)
    p.box(TEAL_DARK, (-.22, .36, .247), (.52, .42, .028), .012, seg=2)
    for s in (-1, 1):
        p.knob((-.22 + s * .20, .36, .260), .016)
    for k in range(5):
        p.box(SLATE, (.30, .24 + k * .06, .251), (.34 - abs(k - 2) * .035, .026, .018), .008)
    put, rot = screen(p, (0, 1.2, -.15), 1.0, .60, -.2094, CREAM, LIT)
    for sx in (-1, 1):
        p.box(TEAL_DARK, (sx * .30, .935, -.12), (.09, .10, .09), .025, seg=2)
    # The map: dunes, a dotted road, three stops and the rover on its way.
    dune = np.linspace(-.43, .43, 23)
    for base, high, c, z in ((-.03, .05, "#2FA596", .057), (-.13, .035, "#1F7F78", .059)):
        top = base + high * np.sin(dune * 9 + base * 30)
        g = np.stack([np.c_[dune, np.full(23, -.225), np.full(23, z)], np.c_[dune, top, np.full(23, z)]])
        pos, nor, idx = flat(g, Z)
        p.put(c, (pos @ rot.T + A([0, 1.2, -.15]), nor @ rot.T, idx), "glow")
    road = smooth_path(A([(-.34, -.10, 0), (-.18, .04, 0), (.02, -.05, 0), (.18, .10, 0), (.35, .13, 0)]), 5)
    for q in road[1:-1]:
        p.put("#FFF3D0", plate(disc(.009, 7), 0, .003, .001, rot, put(q[0], q[1], .060)), "glow")
    for (x, y, _), c in zip((road[0], road[10], road[-1]), ("#FFD25E", "#FFF3D0", "#FF8A66")):
        p.put(c, plate(disc(.024, 14), 0, .006, .002, rot, put(x, y + .042, .060)), "glow")
        p.put(c, plate(A([(-.016, .035), (.016, .035), (0, 0)]), 0, .005, .001, rot, put(x, y, .060)), "glow")
    c = road[14]
    p.put("#FF8A66", plate(pill(.07, .032, .012, 3), 0, .006, .002, rot, put(c[0], c[1] + .035, .060)), "glow")
    for s in (-1, 1):
        p.put("#FFF3D0", plate(disc(.012, 9), 0, .008, .002, rot, put(c[0] + s * .021, c[1] + .016, .060)), "glow")
    # On the deck: Mars in a brass cradle, buttons, a lever.
    globe = A([-.38, .975, .09])
    mars = lambda q, m: np.where(((np.sin(q[:, 0] * 50 + 1) + np.cos(q[:, 1] * 42) + np.sin(q[:, 2] * 38)) > .9)[:, None], rgb("#A94F38"), rgb("#E2825A"))
    p.put(CORAL, ball(globe, (.072,) * 3, 13, 20), "satin", tint=mars)
    p.put(CREAM, ball(globe + Y * .064, (.028, .010, .028), 5, 10), "satin")
    p.put(BRASS, hoop(globe, .083, .007, turned(.4, 0) @ FRONT, 24, 5), "metal")
    p.lathe(BRASS, [(0, 0), (.05, 0), (.045, .015), (.012, .02), (0, .02)], (-.38, .898, .09), sides=14, finish="metal", e=.003)
    for i in range(3):
        for j in range(2):
            c = ((CREAM, CORAL, CREAM), ("#F2C14E", CREAM, TEAL))[j][i]
            p.lathe(c, [(0, 0), (.026, 0), (.026, .014), (.018, .022), (0, .023)], (-.13 + i * .075, .899, .06 + j * .08), sides=12, finish="gloss", e=.004)
    p.box(CREAM, (.17, .904, .10), (.11, .014, .15), .006)
    for k, c in enumerate(("#FF8A66", "#FFD25E", LIT)):
        p.put(c, ball((.17, .913, .055 + k * .045), (.013, .008, .013), 5, 9), "glow")
    p.box(STEEL, (.38, .905, .09), (.13, .022, .20), .009, "metal")
    p.put(BRASS, rod((.38, .905, .09), (.38, 1.02, .145), .012), "metal")
    p.put(CORAL, ball((.38, 1.03, .15), (.032,) * 3, 8, 12), "gloss")
    p.write()


def loom():
    """The Loom: a wooden frame strung with lit silk, a cloth growing up it, spools and a shuttle."""
    p = Prop("prop_loom", 15)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.lathe(WOOD, [(0, 0), (.032, 0), (.042, .03), (.030, .07), (.044, .12), (.044, .55), (.034, .60), (.046, .66), (.046, .82), (0, .82)], (sx * .53, 0, sz * .235), sides=9, e=0)
        p.box(WOOD_DARK, (sx * .53, .20, 0), (.045, .05, .42), .015)
    p.box(WOOD_DARK, (0, .20, 0), (1.02, .05, .05), .015)
    p.box(WOOD_LIT, (0, .745, .235), (1.02, .15, .035), .014, seg=2)
    p.box(WOOD_LIT, (0, .745, -.235), (1.02, .15, .035), .014)
    for k in range(3):
        x = (k - 1) * .325
        p.box(CREAM, (x, .745, .255), (.29, .105, .02), .009, seg=2)
        p.knob((x, .745, .262), .017)
    p.planks(WOOD_LIT, (-.60, .60), (.845, .90), (-.30, .30), 0, 4, .055, r=.016)
    # Treadles and a basket of silk under the desk.
    for k in range(3):
        p.box((CORAL, CREAM, TEAL)[k], (-.10 + k * .10, .05, .10), (.075, .025, .30), .010, rot=pitch(.16))
    p.put(WOOD_DARK, rod((-.17, .035, -.04), (.17, .035, -.04), .014), "satin")
    p.lathe("#C99A5E", [(0, 0), (.10, 0), (.125, .07), (.13, .15), (.118, .15), (.11, .06), (0, .05)], (.36, 0, .05), sides=16, finish="cloth", e=0)
    for k, c in enumerate((CREAM, "#BFEFE6", CORAL)):
        a = k * 2.1
        p.put(c, ball((.36 + cos(a) * .05, .145, .05 + sin(a) * .05), (.056, .052, .056), 7, 10), "cloth")
    # The frame leans as the old screen did.
    rot = pitch(-.2094)
    at = A([0, 1.2, -.15])
    q = lambda x, y, z=0.0: at + rot @ A([x, y, z])
    for sx in (-1, 1):
        p.put(WOOD, rbox(q(sx * .465, -.005), (.07, .61, .075), .022, rot, 2), "satin")
        p.put(BRASS, ball(q(sx * .465, .30), (.026,) * 3, 7, 10), "metal")
    for y in (.255, -.255):
        p.put(WOOD_LIT, rod(q(-.50, y), q(.50, y), .036, sides=12), "satin")
        for sx in (-1, 1):
            p.lathe(CORAL, [(0, 0), (.046, 0), (.046, .02), (.03, .03), (0, .03)], q(sx * .50, y), SIDE if sx > 0 else SIDE @ turned(pi, 2), 14)
    n = 23
    for k in range(n):
        x = -.39 + k * .78 / (n - 1)
        g = [q(x, -.25, .038), q(x, .25, .038)]
        p.put(LIT, sweep(A(g), .0042, None, 4, X), "glow")
    cols, rows = 33, 13
    xs, ys = np.linspace(-.405, .405, cols), np.linspace(-.25, -.015, rows)
    g = np.stack([np.stack([q(x, y, .046) for x in xs]) for y in ys])

    def weave(a, b):
        local = (a - at) @ rot
        i, j = np.round((local[:, 0] + .405) / .81 * 32).astype(int), np.round((local[:, 1] + .25) / .235 * 12).astype(int)
        zig = np.abs(i % 8 - 4)
        c = np.repeat(rgb(CREAM)[None], len(a), 0)
        c[(j + zig) % 6 == 0] = rgb(CORAL)
        c[(j + zig) % 6 == 1] = rgb(CORAL)
        c[(j + zig) % 6 == 3] = rgb(TEAL)
        return c
    p.put(CREAM, cloth(g, .007), "cloth", tint=weave)
    p.put(WOOD_DARK, rbox(q(0, .075, .045), (.88, .034, .026), .011, rot, 2), "satin")
    p.put(CORAL, rbox(q(0, .022, .055), (.86, .028, .022), .009, rot, 2), "satin")
    # On the desk: three spools and the shuttle.
    for k, c in enumerate((CORAL, CREAM, "#7FE3D4")):
        x = .27 + k * .115
        o = A([x, .90, .13 - .03 * (k % 2)])
        p.lathe(WOOD_DARK, [(0, 0), (.044, 0), (.044, .012), (.014, .016), (.014, .10), (.044, .104), (.044, .116), (0, .116)], o, sides=14, e=.003)
        p.lathe(c, [(.014, .014), (.036, .018), (.040, .058), (.036, .098), (.014, .102)], o, sides=14, finish="cloth", e=.006)
    p.put(WOOD, ball((-.27, .918, .15), (.125, .018, .034), 7, 16, turned(.25)), "satin")
    p.put("#7FE3D4", ball((-.27, .934, .15), (.055, .010, .017), 5, 10, turned(.25)), "cloth")
    p.write()


def kitchen():
    """The counter: an oven with a lit window, two rings, an egg in the pan and supper half chopped."""
    p = Prop("prop_kitchen", 17)
    p.box(SLATE, (0, .04, -.02), (1.30, .08, .48), .02)
    p.box(CREAM, (0, .455, -.015), (1.34, .77, .53), .035, seg=2)
    p.planks(WOOD_LIT, (-.70, .70), (.84, .90), (-.30, .30), 0, 3, .06, r=.018)
    f = .25
    # The oven, under the rings.
    p.box(TEAL, (-.31, .43, f), (.56, .60, .05), .025, seg=2)
    p.box(SLATE, (-.31, .39, f + .024), (.40, .26, .018), .008, seg=2)
    p.put("#FFB45A", plate(pill(.34, .20, .03), 0, .008, .003, at=(-.31, .39, f + .030)), "glow",
          tint=lambda q, m: rgb("#F08A3C") + (rgb("#FFD27A") - rgb("#F08A3C")) * np.clip((.49 - q[:, 1:2]) / .2, 0, 1))
    p.put(WOOD_DARK, ball((-.31, .335, f + .036), (.09, .045, .006), 6, 12, low=-.6), "satin")
    p.put(BRASS, pipe([(-.51, .565, f + .02), (-.51, .565, f + .055), (-.47, .565, f + .062), (-.15, .565, f + .062), (-.11, .565, f + .055), (-.11, .565, f + .02)], .013, 3, 8, Y), "metal")
    for k in range(4):
        p.lathe(CORAL if k == 1 else CREAM, [(0, 0), (.028, 0), (.025, .022), (0, .024)], (-.49 + k * .12, .665, f + .022), FRONT, 12, "gloss", .004)
    # Two doors and a drawer on the right, and a towel on the rail.
    p.box(WOOD, (.345, .715, f), (.60, .15, .045), .018, seg=2)
    p.knob((.345, .715, f + .022), .02)
    for s in (-1, 1):
        p.box(WOOD, (.345 + s * .152, .385, f), (.294, .48, .045), .018, seg=2, vary=.04)
        p.box(WOOD_LIT, (.345 + s * .152, .385, f + .020), (.20, .37, .014), .006, seg=1)
        p.knob((.345 + s * .042, .44, f + .022), .018)
    p.put(CREAM, drape([(.560, f + .078), (.578, f + .073), (.584, f + .062), (.578, f + .078), (.50, f + .082), (.36, f + .080)][3:], .17, .006, 7, .003, -.36), "cloth")
    p.put(CREAM, drape([(.580, f + .050), (.584, f + .064), (.576, f + .080), (.50, f + .083), (.35, f + .081)], .17, .006, 7, .003, -.36), "cloth")
    for y in (.40, .43):
        p.put(CORAL, drape([(y + .008, f + .0865), (y - .008, f + .0862)], .168, .004, 7, 0, -.36), "cloth")
    # The hob where the old one was: .5 by .4, its top at .94.
    p.box(SLATE, (-.30, .915, 0), (.54, .03, .42), .013, seg=2)
    for x, z, r in ((-.42, .02, .095), (-.17, -.06, .080)):
        p.put(INK, plate(disc(r + .018, 24), 0, .004, .002, turned(-pi / 2, 0), (x, .929, z)), "satin")
        for k in range(3):
            p.put("#FF9A4D", hoop((x, .935, z), r * (1 - k * .29), .006, n=20, sides=4), "glow")
    for x in (-.24, -.17, -.10):
        p.lathe(CREAM, [(0, 0), (.017, 0), (.015, .014), (0, .016)], (x, .929, .15), sides=10, finish="gloss", e=.003)
    # The pan and its egg.
    o = A([-.42, .940, .02])
    p.lathe(INK, [(0, 0), (.085, 0), (.108, .030), (.112, .040), (.104, .040), (.082, .009), (0, .009)], o, sides=24, finish="satin", e=.004)
    p.put(WOOD_DARK, rod(o + A([-.075, .032, .075]), o + A([-.175, .044, .175]), .011, .014, 8), "satin")
    a = np.arange(18) * 2 * pi / 18
    white = np.c_[np.cos(a), np.sin(a)] * (.055 + .008 * np.sin(a * 3) + .005 * np.cos(a * 5))[:, None]
    p.put("#FFFBEF", plate(white, 0, .008, .004, turned(-pi / 2, 0), o + Y * .009), "gloss")
    p.put("#F7B52E", ball(o + A([.008, .018, -.004]), (.022, .012, .022), 6, 12), "gloss")
    # The board, the knife and the vegetables.
    p.box(WOOD_DARK, (.30, .912, .04), (.36, .026, .27), .011, seg=2)
    for k in range(4):
        p.put("#F08A3C", ball((.20 + k * .033, .934 + .002 * k, .10 - k * .005), (.019, .009, .019), 5, 10, turned(.5 * k, 2) if k == 3 else I3), "satin")
    p.put("#F08A3C", lock([(.33, .942, .10), (.39, .942, .085), (.46, .938, .065)], .019, 1.0, 3, 8, Y, .9), "satin")
    for k in range(3):
        p.put(LEAF, lock([(.33, .944, .10), (.315, .952, .115 + k * .012), (.29 + k * .012, .955, .135 + k * .01)], .008, .6, 2, 5, Y), "cloth")
    p.put("#D94F3D", ball((.23, .952, -.02), (.034, .028, .034), 8, 12), "gloss")
    p.put("#D94F3D", ball((.305, .952, -.045), (.030, .026, .030), 8, 12), "gloss")
    for x, z in ((.23, -.02), (.305, -.045)):
        for k in range(4):
            c = k * pi / 2
            p.put(LEAF, rod((x, .977, z), (x + cos(c) * .016, .976, z + sin(c) * .016), .004, .002, 5), "cloth")
    p.box("#D8E0DE", (.425, .932, -.015), (.026, .008, .13), .003, "metal", turned(-.25))
    p.box(CORAL, (.402, .932, .072), (.022, .014, .075), .006, "gloss", turned(-.25))
    # Jars along the back.
    for x, c, t in ((.10, "#F2C14E", CORAL), (.55, "#C75C42", TEAL), (.63, LEAF, CREAM)):
        p.lathe(c, [(0, .902), (.030, .902), (.030, .945), (0, .948)], (x, 0, -.22), sides=12, finish="satin")
        p.lathe(GLASS, [(0, .90), (.036, .90), (.036, .955)], (x, 0, -.22), sides=14, finish="glass")
        p.lathe(t, [(0, .953), (.038, .953), (.038, .974), (.028, .982), (0, .983)], (x, 0, -.22), sides=14, e=.004)
    p.write(trim=(1, .985, .98))


def terrarium_bench():
    """The long bench under the terrariums: a board top, turned legs, drawers, and the keeper's stores below."""
    p = Prop("prop_terrarium_bench", 19)
    p.planks(WOOD_LIT, (-1.66, 1.66), (.915, 1.0), (-.80, .80), 0, 5, .085, r=.02)
    for s in (-1, 1):
        p.box(WOOD, (s * 1.73, .957, 0), (.14, .088, 1.60), .028, seg=2)
        for z in (-.6, -.2, .2, .6):
            p.lathe(WOOD_DARK, [(0, 0), (.016, 0), (.014, .003), (0, .004)], (s * 1.73, .999, z), sides=7, e=0)
    leg = [(0, 0), (.055, 0), (.075, .035), (.055, .09), (.048, .12), (.085, .19), (.092, .30), (.092, .40), (.060, .47), (.078, .56), (.088, .66), (.060, .72), (.095, .75), (.095, .92), (0, .92)]
    for x in (-1.60, 0, 1.60):
        for z in (-.64, .64):
            p.lathe(WOOD, leg, (x, 0, z), sides=10 if z > 0 else 7, e=0)
    for z in (.66, -.66):
        p.box(WOOD, (0, .835, z), (3.10, .165, .05), .016)
    for s in (-1, 1):
        p.box(WOOD, (s * 1.60, .835, 0), (.05, .165, 1.2), .016)
    for x in (-1.2, -.40, .40, 1.2):
        p.box(CREAM, (x, .835, .69), (.66, .125, .035), .014)
        for s in (-1, 1):
            p.knob((x + s * .16, .835, .705), .024)
    p.planks(WOOD, (-1.64, 1.64), (.30, .345), (-.62, .62), 0, 5, .045, r=.012)
    y = .345
    # Stores, left to right: a sack of soil, pots, a crate of cork, the watering can, a basket of moss.
    sack = A([(0, 0), (.20, 0), (.235, .06), (.225, .16), (.17, .25), (.085, .285), (.12, .335), (0, .325)])
    p.put("#D8B98A", turn(sack, 16, np.diag([1, 1, .82]) @ turned(.3), (-1.24, y, .28)), "cloth")
    p.put(CORAL, hoop((-1.24, y + .282, .28), .090, .013, np.diag([1, 1, .84]), 18, 5), "cloth")
    p.put(LEAF, plate(A([(0, .055), (.035, .02), (.03, -.03), (0, -.05), (-.03, -.03), (-.035, .02)]), 0, .012, .004, pitch(-.12), (-1.24, y + .13, .463)), "cloth")
    for k in range(3):
        p.lathe(CLAY, [(0, 0), (.075, 0), (.10, .10), (.118, .10), (.118, .14), (.098, .14), (.07, .02), (0, .02)], (-.80, y + k * .048, .34), sides=14, e=0)
    p.lathe(CLAY, [(0, 0), (.055, 0), (.075, .085), (.09, .085), (.09, .115), (.074, .115), (.05, .015), (0, .015)], (-.56, y, .42), sides=14, e=0)
    for x in (.03 - .27, .03 + .27):
        for q in (.10, .52):
            p.box(WOOD_DARK, (x + .10, y + .12, q), (.035, .24, .035), .01)
    for k in range(3):
        for z in (.085, .535):
            p.box(WOOD_LIT, (.13, y + .045 + k * .078, z), (.60, .062, .022), .009, vary=.07)
        for x in (-.165, .425):
            p.box(WOOD_LIT, (x, y + .045 + k * .078, .31), (.022, .062, .43), .009, vary=.07)
    for x, z, r, a, b in ((0, .22, .06, .2, .9), (.12, .40, .07, -.3, 1.0), (.27, .24, .055, .5, .8), (.30, .42, .05, -.8, 1.1), (.02, .43, .045, .9, .7)):
        way = turned(a) @ pitch(b)
        o = A([x, y + .22, z])
        p.put("#A87B55", rod(o - way @ Y * .10, o + way @ Y * .10, r, r * .92, 8), "cloth")
        for s in (-1, 1):
            p.put("#E6C28E", plate(disc(r * .66, 10), 0, .004, .001, way @ (FRONT.T if s > 0 else FRONT), o + way @ Y * s * .0985), "cloth")
    can = A([.80, y, .36])
    p.lathe(TEAL, [(0, 0), (.125, 0), (.13, .02), (.115, .19), (.095, .215), (.05, .22), (0, .22)], can, sides=22, finish="gloss")
    p.put(TEAL, pipe([can + (.10, .06, 0), can + (.20, .12, 0), can + (.27, .235, 0)], .018, 4, 8, Z), "gloss")
    p.lathe(BRASS, [(0, 0), (.022, 0), (.045, .035), (.045, .045), (0, .05)], can + A([.262, .222, 0]), turned(-.75, 2), 12, "metal", .004)
    p.put(CORAL, pipe([can + (.05, .215, 0), can + (0, .315, 0), can + (-.10, .285, 0), can + (-.15, .17, 0), can + (-.115, .06, 0)], .016, 4, 8, Z), "gloss")
    b = A([1.27, y, .33])
    p.lathe("#C99A5E", [(0, 0), (.15, 0), (.185, .08), (.195, .17), (.178, .17), (.165, .08), (0, .05)], b, sides=20, finish="cloth", e=0)
    for h in (.05, .10, .165):
        p.put("#A9763F", hoop(b + Y * h, np.interp(h, [0, .08, .17], [.152, .187, .195]), .011, n=16, sides=4), "cloth")
    for k in range(7):
        a, r = k * 2.4, .035 + .10 * sqrt(k / 7)
        p.put((LEAF, LEAF_LIT, "#4B8A4C")[k % 3], ball(b + A([cos(a) * r, .165 + .03 * (1 - r * 6), sin(a) * r]), (.062, .05, .062), 5, 8), "cloth")
    p.write()


def calibration_bench():
    """The instrument bench: a steel frame, a green mat, a scale along the front and drawers for the leads."""
    p = Prop("prop_calibration_bench", 23)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.lathe(CORAL, [(0, 0), (.052, 0), (.058, .03), (.045, .06), (0, .06)], (sx * .90, 0, sz * .59), sides=14, e=.008)
            p.box(TEAL, (sx * .90, .44, sz * .59), (.085, .78, .085), .028, seg=2)
        p.put(STEEL, rod((sx * .90, .16, -.58), (sx * .90, .16, .58), .026), "metal")
    p.put(STEEL, rod((-.88, .16, -.59), (.88, .16, -.59), .026), "metal")
    p.box(CREAM, (0, .845, 0), (2.0, .09, 1.40), .035, seg=2)
    p.box("#4F9D78", (0, .891, -.01), (1.90, .018, 1.28), .008, seg=2)
    p.box(SLATE, (0, .785, .60), (1.72, .05, .05), .015)
    # The scale along the front edge: a brass strip with its marks.
    p.box(BRASS, (0, .848, .694), (1.80, .052, .014), .005, "metal")
    for k in range(37):
        x = -.86 + k * .0478
        tall = .036 if k % 6 == 0 else .018
        p.put(INK, plate(A([(-.0035, -tall), (.0035, -tall), (.0035, 0), (-.0035, 0)]), 0, .0015, .0005, at=(x, .868, .7005)), "satin")
    # A drawer cabinet on the left, its own body clear of the legs.
    p.box(SLATE, (-.50, .45, .03), (.60, .62, 1.08), .03, seg=2)
    for k, (c, h) in enumerate(((CREAM, .15), (CREAM, .17), (CORAL, .23))):
        y = .665 - (0, .172, .384)[k]
        p.box(c, (-.50, y, .575), (.54, h, .05), .02, seg=2)
        p.put(BRASS, pipe([(-.60, y, .59), (-.60, y, .625), (-.57, y, .632), (-.43, y, .632), (-.40, y, .625), (-.40, y, .59)], .011, 3, 7, Y), "metal")
        p.box("#FFF7E2", (-.70, y + h * .22, .602), (.075, .032, .006), .002)
    # The open bay: a slatted shelf with a tool case, a coil of cable and a level.
    p.planks(STEEL, (-.18, .86), (.225, .25), (-.56, .56), 0, 6, .025, gap=.02, r=.009, vary=.03)
    for x in (-.16, .84):
        p.put(STEEL, rod((x, .21, -.56), (x, .21, .56), .016), "metal")
    o = A([.12, .25, .36])
    p.box(CORAL, o + Y * .085, (.40, .15, .22), .03, "gloss", seg=2)
    p.box(CORAL, o + Y * .185, (.41, .055, .23), .024, "gloss", seg=2)
    p.put(INK, pipe([o + (-.09, .20, 0), o + (-.08, .255, 0), o + (0, .268, 0), o + (.08, .255, 0), o + (.09, .20, 0)], .014, 4, 8, Z), "satin")
    for s in (-1, 1):
        p.box(BRASS, o + A([s * .11, .155, .115]), (.045, .06, .016), .006, "metal")
    c = A([.60, .25, .36])
    for k, col in enumerate((INK, "#F2C14E", INK, "#F2C14E")):
        p.put(col, hoop(c + A([.004 * (-1)**k, .02 + k * .034, .003 * k]), .125 - .006 * (k % 2), .019, n=26, sides=7), "satin")
    p.lathe(TEAL, [(0, 0), (.045, 0), (.045, .19), (.03, .20), (0, .20)], c, sides=14)
    # The back rail and its sockets, up to the old bench's full height.
    for x in (-.93, -.31, .31, .93):
        p.put(STEEL, rod((x, .885, -.655), (x, .972, -.655), .014), "metal")
    p.put(TEAL, rod((-.97, .980, -.655), (.97, .980, -.655), .020, sides=10), "gloss")
    for x in (-.62, 0, .62):
        p.box(CREAM, (x, .925, -.655), (.30, .05, .04), .013, seg=2)
        for s in (-1, 0, 1):
            p.box(SLATE, (x + s * .085, .925, -.634), (.045, .026, .008), .003)
    p.write()


def chamber_cart():
    """The environment chamber on its cart: round door, lit inside, two dials, a push bar and four castors."""
    p = Prop("prop_chamber_cart", 29)
    for sx in (-1, 1):
        for sz in (-1, 1):
            o = A([sx * .54, 0, sz * .34])
            p.lathe(INK, [(0, -.03), (.062, -.03), (.075, -.018), (.075, .018), (.062, .03), (0, .03)], o + Y * .075, SIDE, 16, "satin", 0)
            p.lathe(BRASS, [(0, -.036), (.026, -.036), (.026, .036), (0, .036)], o + Y * .075, SIDE, 10, "metal", 0)
            for s in (-1, 1):
                p.box(STEEL, o + A([s * .043, .115, 0]), (.012, .115, .045), .005, "metal")
            p.lathe(STEEL, [(0, .160), (.055, .160), (.055, .178), (.025, .185), (.025, .22), (0, .22)], o, sides=10, finish="metal", e=0)
    p.box(SLATE, (0, .245, 0), (1.36, .075, .94), .028, seg=2)
    p.box(CORAL, (0, .245, 0), (1.40, .030, .98), .013)
    p.box(CREAM, (0, .885, 0), (1.34, 1.21, .92), .085, seg=3)
    p.box(TEAL, (0, 1.452, 0), (1.38, .096, .96), .042, seg=2)
    p.box("#E4CFA6", (0, .36, 0), (1.352, .045, .932), .018)
    f = .46
    # The door: a raised panel, a gasket, the window and what is inside it.
    d = A([-.24, .87, f])
    p.put("#FBEFD3", plate(pill(.76, .88, .12), -.01, .035, .016, at=d), "gloss")
    p.lathe(TEAL, [(.245, 0), (.325, 0), (.330, .03), (.30, .055), (.262, .045), (.245, .02)], d + Z * .032, FRONT, 32, "gloss", .008)
    inside = lambda q, m: rgb("#FFB765") + (rgb("#FFE6A8") - rgb("#FFB765")) * np.clip((q[:, 1:2] - .66) / .4, 0, 1)
    p.put("#FFD58A", plate(disc(.256, 28), 0, .010, .003, at=d + Z * .034), "glow", tint=inside)
    p.box(STEEL, d + A([0, -.075, .050]), (.45, .014, .012), .005, "metal")
    p.put(TEAL_DARK, plate(A([(-.06, 0), (.06, 0), (.022, .075), (.022, .12), (-.022, .12), (-.022, .075)]), 0, .010, .004, at=d + A([-.09, -.068, .044])), "satin")
    p.put(CORAL, plate(pill(.10, .085, .02), 0, .010, .004, at=d + A([.085, -.025, .044])), "satin")
    p.put(CREAM, plate(disc(.022, 12), 0, .004, .001, at=d + A([.085, -.022, .054])), "satin")
    for k in range(8):
        a = k * pi / 4 + pi / 8
        p.put(BRASS, ball(d + A([cos(a) * .30, sin(a) * .30, .085]), (.014, .014, .010), 5, 8), "metal")
    p.box(STEEL, d + A([.345, 0, .045]), (.05, .13, .045), .016, "metal", seg=2)
    p.put(CORAL, rod(d + A([.345, .02, .075]), d + A([.345, -.17, .085]), .020, .024, 10), "gloss")
    for y in (-.30, .30):
        p.put(STEEL, rod(d + A([-.385, y - .06, .022]), d + A([-.385, y + .06, .022]), .022), "metal")
    # The panel: two dials, a readout strip and three knobs.
    c = A([.41, .87, f])
    p.put(SLATE, plate(pill(.36, .88, .07), -.01, .025, .012, at=c), "satin")
    for y, a, col in ((.27, .7, CORAL), (.02, -.5, TEAL)):
        o = c + A([0, y, .024])
        p.lathe(BRASS, [(.085, 0), (.110, 0), (.110, .022), (.096, .030), (.085, .02)], o, FRONT, 24, "metal", .004)
        p.put("#FFF7E2", plate(disc(.090, 22), 0, .010, .002, at=o), "satin")
        for k in range(9):
            t = -.7 + k * (pi + 1.4) / 8
            way = A([cos(t), sin(t), 0])
            p.put(INK, rbox(o + way * .072 + Z * .011, (.018, .005, .003), .001, turned(t)), "satin")
        way = A([sin(a), cos(a), 0])
        p.put(col, rod(o - way * .016 + Z * .015, o + way * .060 + Z * .015, .006, .003, 6), "gloss")
        p.put(INK, ball(o + Z * .015, (.012, .012, .008), 5, 9), "satin")
    p.put(LIT, plate(pill(.24, .055, .018), 0, .010, .003, at=c + A([0, -.155, .022])), "glow")
    for k, col in enumerate((CREAM, CORAL, CREAM)):
        p.lathe(col, [(0, 0), (.036, 0), (.032, .032), (0, .034)], c + A([-.10 + k * .10, -.26, .024]), FRONT, 14, "gloss", .005)
        p.put(("#FFD25E", "#FF8A66", LIT)[k], ball(c + A([-.10 + k * .10, -.36, .026]), (.016, .016, .010), 5, 9), "glow")
    # Left side, toward the room: slots, a belt and the push bar.
    for k in range(6):
        p.box(SLATE, (-.671, .52 + k * .062, -.02), (.020, .030, .50 - abs(k - 2.5) * .03), .009)
    p.put(CORAL, pipe([(-.66, 1.14, -.32), (-.695, 1.14, -.32), (-.70, 1.14, -.28), (-.70, 1.14, 0), (-.70, 1.14, .28), (-.695, 1.14, .32), (-.66, 1.14, .32)], .020, 3, 8, Y), "gloss")
    # The flue cap at the back of the lid.
    p.lathe(STEEL, [(0, 1.495), (.14, 1.495), (.14, 1.525), (.10, 1.535), (.10, 1.56), (.15, 1.565), (.14, 1.59), (.06, 1.60), (0, 1.60)], (-.44, 0, -.24), sides=22, finish="metal", e=.005)
    p.write(trim=(1, 1, .99))


def fab():
    """The fabrication bench: a small printer halfway through a gear."""
    p = Prop("prop_fab", 31)
    p.box(SLATE, (0, .025, 0), (.52, .05, .42), .018, seg=2)
    p.box(BRASS, (0, .058, .02), (.36, .018, .29), .007, "metal")
    for sx in (-1, 1):
        p.box(CORAL, (sx * .225, .15, -.07), (.042, .22, .075), .016, "gloss", seg=2)
        p.put(STEEL, rod((sx * .185, .05, -.07), (sx * .185, .24, -.07), .008, sides=6), "metal")
    p.box(CORAL, (0, .245, -.07), (.49, .038, .080), .016, "gloss", seg=2)
    p.put(STEEL, rod((-.21, .185, -.035), (.21, .185, -.035), .008, sides=7), "metal")
    p.box(CREAM, (.03, .183, -.025), (.085, .075, .062), .016, seg=2)
    p.lathe(BRASS, [(0, 0), (.007, 0), (.020, .026), (.020, .036), (0, .036)], (.03, .112, -.022), sides=10, finish="metal", e=.002)
    p.put(LIT, ball((.03, .19, .009), (.013, .013, .006), 5, 9), "glow")
    a = np.arange(48) * 2 * pi / 48
    r = np.where((np.arange(48) % 6) < 3, .088, .070)
    gear = np.c_[np.cos(a) * r, np.sin(a) * r]
    up = turned(-pi / 2, 0)
    p.put("#F2C14E", plate(gear, 0, .034, .004, up, (.01, .066, .025)), "satin")
    p.put("#D99F2E", plate(disc(.034, 16), 0, .008, .003, up, (.01, .099, .025)), "satin")
    p.put(SLATE, plate(disc(.014, 12), 0, .003, .001, up, (.01, .1068, .025)), "satin")
    spool = A([-.165, .218, .055])
    p.put(STEEL, rod((-.225, .218, .055), (-.10, .218, .055), .009, sides=7), "metal")
    p.box(CORAL, (-.232, .13, .055), (.022, .20, .05), .009, "gloss")
    for x in (-.026, .026):
        p.lathe(CREAM, [(0, -.004), (.045, -.004), (.045, .004), (0, .004)], spool + X * x, SIDE, 18, e=.001)
    p.lathe(TEAL, [(.012, -.022), (.037, -.022), (.037, .022), (.012, .022)], spool, SIDE, 18, "gloss", .004)
    p.box(CREAM, (.185, .068, .150), (.10, .05, .075), .014, rot=pitch(-.45), seg=2)
    p.put(LIT, plate(pill(.076, .046, .010, 3), 0, .004, .001, pitch(-.45) @ turned(-pi / 2, 0), A([.185, .068, .150]) + pitch(-.45) @ A([0, .0235, 0])), "glow")
    p.write()


def trays():
    """The hydroponic trays: two white gullies of seedlings in all sizes, fed from a bottle."""
    p = Prop("prop_trays", 37)
    p.box(WOOD_LIT, (0, .022, 0), (.52, .044, .42), .016, seg=2)
    for i, z in enumerate((-.10, .10)):
        p.box("#FBF4E2", (0, .083, z), (.48, .082, .165), .024, "gloss", seg=2)
        p.box(TEAL, (0, .063, z), (.486, .018, .171), .008, "gloss")
        for k in range(4):
            x = -.175 + k * .1165
            p.lathe(SOIL, [(0, .118), (.036, .118), (.036, .126), (0, .130)], (x, 0, z), sides=12, finish="cloth", e=.002)
            size = (.074, .060, .080, .066, .062, .080, .056, .076)[i * 4 + k]
            red = (i, k) in ((0, 1), (1, 2))
            leaf_rosette(p, A([x, .127, z]), size, 8, size * .72, "#8C3F55" if red else LEAF, "#E08A86" if red else "#B9E070", turn_by=i * 2 + k)
    p.put("#7CCDE8", pipe([(.235, .10, -.10), (.257, .10, -.09), (.258, .10, 0), (.257, .10, .09), (.235, .10, .10)], .009, 4, 7, Y), "gloss")
    p.write()


def stall():
    """The trader's stall: a counter under a striped awning, with a lamp, jars, a parcel and a till."""
    p = Prop("prop_stall", 41)
    p.planks(WOOD, (-.24, .24), (.0, .088), (.105, .150), 0, 4, .045, axis=0, r=.008)
    p.box(WOOD_DARK, (0, .045, -.03), (.46, .09, .27), .012)
    p.planks(WOOD_LIT, (-.255, .255), (.088, .108), (-.175, .175), 0, 3, .02, r=.007)
    for sx in (-1, 1):
        for z in (-.155, .145):
            p.put(CREAM, rod((sx * .232, .10, z), (sx * .232, .232 if z > 0 else .262, z), .010, sides=8), "satin")
    # The awning: seven stripes, a rolled front edge and scallops.
    n = 7
    for k in range(n):
        x0, x1 = -.26 + k * .52 / n, -.26 + (k + 1) * .52 / n
        xs = np.linspace(x0, x1, 5)
        rows = [(-.21, .262), (-.10, .268), (.05, .255), (.17, .232), (.200, .220)]
        g = np.stack([np.c_[xs, np.full(5, y) + .004 * np.sin((xs - x0) / (x1 - x0) * pi), np.full(5, z)] for z, y in rows]
                     + [np.c_[xs, .200 - .020 * np.sin((xs - x0) / (x1 - x0) * pi), np.full(5, .208)]])
        p.put(CREAM if k % 2 else CORAL, cloth(g, .005), "cloth")
    # Goods on the counter.
    p.box("#D8B98A", (-.165, .143, .06), (.105, .068, .095), .012, "cloth", turned(.25), 2)
    p.box(TEAL, (-.165, .144, .06), (.107, .070, .018), .006, "cloth", turned(.25))
    p.box(TEAL, (-.165, .144, .06), (.018, .070, .097), .006, "cloth", turned(.25))
    for x, z, c in ((-.045, .10, "#F2C14E"), (.02, .07, CORAL), (.075, .11, "#7FE3D4")):
        p.lathe(c, [(0, .109), (.026, .109), (.028, .118), (.028, .150), (.018, .158), (0, .158)], (x, 0, z), sides=12, finish="gloss", e=.004)
        p.lathe(WOOD_DARK, [(0, .156), (.017, .156), (.017, .170), (0, .172)], (x, 0, z), sides=10, e=.003)
    p.box(SLATE, (.170, .135, .055), (.10, .054, .09), .014, seg=2)
    p.put(LIT, plate(pill(.070, .024, .006, 3), 0, .003, .001, at=(.170, .143, .0995)), "glow")
    p.put(BRASS, ball((.170, .165, .045), (.018, .012, .018), 6, 10), "metal")
    p.put(BRASS, hoop((.17, .115, .102), .012, .003, FRONT, 12, 5), "metal")
    p.write(trim=(1, .985, 1))


ALL = [lamp, airlock, stand, pairing, fishtank, feeder, tap, travel, loom, kitchen, terrarium_bench, calibration_bench, chamber_cart, fab, trays, stall]
if __name__ == "__main__":
    for make in ALL:
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
