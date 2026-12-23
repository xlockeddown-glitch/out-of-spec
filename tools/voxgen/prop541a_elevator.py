"""The slowest elevator: its door in the canyon, the car, the shaft and the small brass things on every floor.
Written to assets/voxels_cute/elevator_<id>.glb. Run: python tools/voxgen/prop541a_elevator.py [id ...]"""
from prop541a_kit import *


def fan_light(p, r, at, rays=7, part="body"):
    """Half a round window: panes of sea-green glass like a rising sun."""
    with p.on(at, part=part):
        p.paint(PLUM_DARK, plate([(r * cos(a), r * sin(a)) for a in np.linspace(0, pi, 17)], -.03, .0, .004))
        for k in range(rays):
            a = np.linspace((k + .10) * pi / rays, (k + .90) * pi / rays, 5)
            p.put(TEAL_GLOW, plate([(r * .36 * cos(t), r * .36 * sin(t)) for t in a[::-1]] + [(r * .90 * cos(t), r * .90 * sin(t)) for t in a], -.01, .012, .006), "glow",
                  tint=lambda q, n: .72 + .34 * (np.linalg.norm(q[:, :2], axis=1) / max(np.linalg.norm(q[:, :2], axis=1).max(), .01)))
        for k in range(rays + 1):
            a = k * pi / rays
            p.brass(rod((r * .30 * cos(a), r * .30 * sin(a), .014), (r * .95 * cos(a), r * .95 * sin(a), .014), .013, sides=6))
        p.brass(plate([(r * .33 * cos(a), r * .33 * sin(a)) for a in np.linspace(0, pi, 11)], -.01, .035, .012), BRASS_LIT)
        p.brass(sweep(path([(r * .95 * cos(a), r * .95 * sin(a)) for a in np.linspace(0, pi, 17)], .012), .020, None, 6, Z))


def brass_leaf(p, w, h, side):
    """One leaf of the canyon door, its closing edge at x 0, the rest toward `side`."""
    c = side * w / 2
    p.brass(rbox((c, h / 2 + .02, 0), (w - .006, h - .04, .07), .012), "#C48C3A")
    p.panel((c, .42, .034), w - .17, .56, PLUM, .05, .016, .013, rivets=.013)
    p.panel((c, 1.44, .034), w - .17, 1.12, "#E3B050", .06, .014, .013, "metal")
    # A sun half risen on each leaf: the two make a whole one.
    for k in range(6):
        a = (k + .35) * pi / 2 / 5.6
        way = A([side * cos(a), sin(a)])
        lo = A([side * .10, .92]) + way * .16
        reach = min((w - .20) / max(abs(way[0]), .01), 1.02 / max(way[1], .01), .98)
        p.brass(rod((*lo, .055), (*(A([side * .10, .92]) + way * reach), .055), .017, .009, sides=6), BRASS_LIT)
    p.brass(ball((side * .10, .92, .046), (.085, .085, .035), 5, 12), BRASS_LIT)
    # The handle: a long bar, polished by hands.
    p.brass(rod((side * .062, .74, .10), (side * .062, 1.30, .10), .017, sides=8), "#FFDF8A")
    for y in (.78, 1.26):
        p.brass(rod((side * .062, y, .03), (side * .062, y, .10), .015, sides=7))
    for y in (.09, .76, h - .07):
        for x in (.07, w - .07):
            p.rivet((side * x, y, .034), .014)


def door():
    """The brass door in the canyon wall, in a frame of the canyon's own stone."""
    p = Piece("door", {"leaf_l": (-.0, 0, -.06), "leaf_r": (0, 0, -.06)}, 2.4)
    low, high = A([-1.5, 0, -.3]), A([1.5, 3.4, .3])
    rng = np.random.default_rng(5)

    def rock(c, half, seed, rot=I3):
        y = c[1] + rng.uniform(-.14, .14)
        shade = mixed(BANDS[int(np.clip(y / 1.2, 0, 5))], BANDS[0], .12)
        p.put(shade, cut(rough(c, half, seed, rot), low, high), "cloth", tint=lambda q, n: 1.0 + .10 * noise(q, 4) + .06 * n[:, 1], vary=.07)
    for s in (-1, 1):
        y = 0
        for i, tall in enumerate((.50, .36, .46, .34, .48)):
            wide = .30 + .03 * ((i + (s > 0)) % 2)
            rock((s * (1.5 - wide), y + tall / 2, -.02), (wide, tall * .56, .30), i + 10 * (s > 0), turned(s * rng.uniform(-.03, .03), 2))
            y += tall
        rock((s * 1.30, 2.36, -.02), (.24, .30, .28), 30 + s)
        rock((s * 1.18, 2.84, -.02), (.32, .27, .28), 40 + s, turned(-s * .35, 2))
        rock((s * .70, 3.14, -.02), (.34, .24, .28), 50 + s, turned(-s * .20, 2))
        rock((s * 1.34, .11, .14), (.17, .13, .15), 60 + s)
        rock((s * 1.18, .07, .20), (.11, .085, .09), 64 + s)
    rock((.02, 3.20, .0), (.36, .20, .30), 70)
    for x, y, r in ((-1.02, 3.04, .10), (1.0, 3.06, .09), (-1.36, 1.72, .11), (1.38, .92, .10)):
        rock((x, y, .20), (r, r * .8, .09), int(90 + x * 9))
    # Behind the leaves: a warm, dim way in.
    p.put("#6B3A34", rbox((0, 1.4, -.26), (1.9, 2.8, .06), .01), "cloth")
    for x in np.linspace(-.6, .6, 7):
        p.brass(rod((x, .0, -.215), (x, 2.06, -.215), .012, sides=5), BRASS_DARK)
    for k in range(-3, 5):
        for s in (-1, 1):
            a, b = A([-.6, .3 * k - .1]), A([.6, .3 * k + 1.1])
            t0, t1 = max(0, (.05 - a[1]) / 1.2), min(1, (2.05 - a[1]) / 1.2)
            if t1 - t0 > .1:
                q, r = a + (b - a) * t0, a + (b - a) * t1
                p.brass(rod((q[0] * s, q[1], -.205), (r[0] * s, r[1], -.205), .009, sides=4), BRASS_DARK)
    p.put(GLOW, ball((0, 1.92, -.17), (.09, .09, .04), 5, 10), "glow")
    # The frame: plum enamel between two brass beads.
    p.paint(PLUM, sweep(path(arch(.875, 2.1, 18), .06), .135, .20, 10, Z), "gloss")
    p.brass(sweep(path(arch(.765, 2.1, 18), .12), .026, .05, 7, Z))
    p.brass(sweep(path(arch(1.0, 2.1, 18), .13), .024, .05, 7, Z))
    for s in (-1, 1):
        for y in (.32, .80, 1.28, 1.76):
            p.rivet((s * .875, y, .252), .022)
        p.brass(rbox((s * .875, .09, .10), (.33, .18, .38), .025))
        p.brass(rbox((s * .875, 2.10, .09), (.31, .10, .37), .025))
    for a in np.linspace(.35, pi - .35, 7):
        p.rivet((.875 * cos(a), 2.1 + .875 * sin(a), .252), .022)
    p.brass(rbox((0, 2.10, .02), (1.52, .10, .20), .02))
    fan_light(p, .74, (0, 2.14, .0))
    p.brass(rbox((0, .015, .10), (1.62, .03, .38), .008), BRASS_LIT)  # the step, worn bright
    for s, name in ((-1, "leaf_l"), (1, "leaf_r")):
        with p.on((0, 0, -.06), part=name):
            brass_leaf(p, .75, 2.06, s)
    # The card, on its string over the right handle.
    with p.on((.375, 1.36, .060), turned(-.05, 2), "leaf_r"):
        p.put("#FFF6DF", plate(pill(.60, .36, .02, 3), 0, .020, .005), "cloth", tint=soft)
        for s in (-1, 1):
            p.put(ROPE, sweep([(s * .24, .15, .018), (s * .13, .235, .022), (0, .30, .024)], .008, None, 5, Z), "cloth")
            p.rivet((s * .24, .15, .015), .014)
        p.brass(rod((0, .30, -.10), (0, .30, .022), .010, sides=7))
        p.rivet((0, .30, .018), .022)
    p.done(14000)


def mixed(a, b, k):
    a, b = rgb(a), rgb(b)
    return "#%02X%02X%02X" % tuple(((a + (b - a) * k) * 255).astype(int))


def lattice(p, w, h, cols, rows, r=.016, z=0.0, color=BRASS, rivets=.02, thick=None):
    """Flat bars crossing, from corner to corner of the cells, each in one piece; pinned where they cross."""
    dx, dy, half = w / cols, h / rows, (thick or .014) / 2
    for s in (1, -1):
        for k in range(-rows + 1, cols):
            i0, i1 = max(k, 0), min(k + rows, cols)
            if i1 <= i0:
                continue
            a, b = A([i0 * dx, (i0 - k) * dy]), A([i1 * dx, (i1 - k) * dy])
            if s < 0:
                a[0], b[0] = w - a[0], w - b[0]
            d = b - a
            p.brass(rbox((*(a + b) / 2, z + s * (half - .0004)), (r * 2, np.linalg.norm(d) + .01, half * 2), .004, turned(-np.arctan2(d[0], d[1]), 2)), color)
    if rivets:
        for i in range(cols):
            for j in range(rows):
                p.rivet(((i + .5) * dx, (j + .5) * dy, z + half * 2 - .001), rivets)


def bay(p, w, low=True, high=True, hand=True):
    """A stretch of the car's wall, its middle at x 0: plum enamel below, cream above, brass between."""
    p.paint(PLUM_DARK, rbox((0, 1.55, -.10), (w, 3.1, .20), .01))
    if low:
        p.paint(PLUM, rbox((0, .09, .005), (w, .18, .05), .015))
        p.panel((0, .57, .0), w - .28, .62, PLUM_LIT, .08, .02, .015, n=3)
    p.brass(rbox((0, 1.0, .012), (w, .06, .05), .015))
    if hand:
        p.brass(rod((-w / 2 + .10, 1.10, .10), (w / 2 - .10, 1.10, .10), .030, sides=9))
        for s in (-1, 1):
            p.brass(rod((s * (w / 2 - .24), 1.06, .0), (s * (w / 2 - .24), 1.10, .10), .018, sides=6))
            p.brass(ball((s * (w / 2 - .10), 1.10, .10), (.045, .045, .045), 4, 7))
    if high:
        p.panel((0, 1.92, .0), w - .28, 1.42, CREAM, .12, .02, .017, rivets=.017, n=3)
    p.paint(PLUM, rbox((0, 2.83, .02), (w, .14, .08), .02))


def pillar(p, at, rot=I3, lamp=False):
    with p.on(at, rot):
        p.paint(PLUM, rbox((0, 1.55, .0), (.20, 3.1, .10), .03), "gloss")
        for y, h in ((.14, .28), (1.03, .09)):
            p.brass(rbox((0, y, .005), (.23, h, .13), .02))
        for y in (.36, 2.62):
            p.rivet((0, y, .048), .018)
        if lamp:
            p.lamp((0, 1.92, .048), 1.15)


def car():
    """The car, a little too tall. The camera looks in from the south-east, so the east side is an open brass frame."""
    p = Piece("car", {"lattice": (0, 0, 0), "post": (0, 0, 0)}, 3.4)
    # The floor: pale and rose tiles, rubbed lightest where people stand, and a brass line round them.
    p.paint(PLUM_DARK, rbox((0, .0, 0), (6.4, .02, 6.4), .004))
    n, half = 8, 2.72
    g = 2 * half / n
    for i in range(n):
        for j in range(n):
            c = ("#E2CBA0", "#A9656A")[(i + j) % 2]
            x, z = -half + (i + .5) * g, -half + (j + .5) * g
            lit = .93 + .09 * np.exp(-(x * x + z * z) / 5)
            y, k = .017, g / 2 - .008
            pos = A([(x - k, y, z - k), (x + k, y, z - k), (x + k, y, z + k), (x - k, y, z + k)])
            p.put(c, (pos, np.tile(Y, (4, 1)), A([(0, 1, 2), (0, 2, 3)])), "gloss", tint=lambda q, m, lit=lit: np.full(len(q), lit), vary=.03)
    p.brass([rbox((0, .014, s * 2.79), (5.62, .018, .05), .004) for s in (-1, 1)] + [rbox((s * 2.79, .014, 0), (.05, .018, 5.53), .004) for s in (-1, 1)])
    # West, four bays; north, one on each side of the gate.
    for k in range(4):
        with p.on((-3.0, 0, 2.25 - 1.5 * k), WEST):
            bay(p, 1.5)
    for s in (-1, 1):
        with p.on((s * 2.25, 0, -3.0)):
            bay(p, 1.5)
    for k in range(5):
        pillar(p, (-2.98, 0, np.clip(3.0 - 1.5 * k, -2.88, 2.90)), WEST, k in (1, 3))
    for x in (-1.62, 1.62):
        pillar(p, (x, 0, -2.98), lamp=True)
    pillar(p, (2.95, 0, -2.98))
    pillar(p, (-2.88, 0, -2.98))
    # Over the gate, a painted board: the game writes on it.
    p.paint(PLUM_DARK, rbox((0, 2.78, -.10 - 3.0), (3.04, .64, .20), .01))
    p.panel((0, 2.78, -3.0), 2.30, .36, CREAM, .10, .02, .017, rivets=.016)
    for s in (-1, 1):
        p.brass(ball((s * 1.32, 2.78, -2.985), (.07, .07, .04), 5, 12), BRASS_LIT)
    p.brass(rbox((0, 2.48, -3.02), (3.04, .07, .16), .02))
    p.brass(rbox((0, .012, -3.10), (3.04, .024, .22), .006), BRASS_LIT)
    # A crown all round.
    p.brass(rbox((0, 3.13, -3.07), (6.40, .14, .26), .04))
    p.brass(rbox((-3.07, 3.13, .0), (.26, .14, 6.40), .04))
    p.paint(CREAM, rbox((0, 3.03, -2.99), (6.10, .07, .12), .03))
    p.paint(CREAM, rbox((-2.99, 3.03, .0), (.12, .07, 6.10), .03))
    # East: a low wall. Its far post is as tall as the rest; the near one stays out of the picture.
    p.paint(PLUM, rbox((3.09, .20, 0), (.16, .40, 6.36), .03), "gloss")
    p.brass(rbox((3.09, .42, 0), (.20, .05, 6.38), .02))
    for z, top in ((-3.08, 3.13), (3.08, .84)):
        p.brass(rod((3.09, .02, z), (3.09, top, z), .045, sides=10))
        for y in (.46, 1.6, 3.06) if top > 1 else (.46, .78):
            p.brass(hoop((3.09, y, z), .052, .016, n=12, sides=5), BRASS_LIT)
        p.brass(ball((3.09, top, z), (.075, .07, .075), 7, 12), BRASS_LIT)
    p.brass(rbox((0, .02, 3.12), (6.38, .04, .14), .012), BRASS_LIT)  # South: only a sill.
    # The hook for the barometer, on the bay beside the taps.
    with p.on((-2.98, 1.86, .75), WEST):
        p.turned(BRASS, [(0, 0), (.05, 0), (.045, .014), (0, .02)], rot=FRONT, sides=12)
        p.brass(sweep(smooth_path(A([(0, 0, .01), (0, -.01, .05), (0, -.035, .068), (0, -.030, .095), (0, 0, .10)], float), 3), .010, None, 6, X), BRASS_LIT)
    # The stool: turned legs, a ring for the feet and a plum cushion.
    with p.on((-2.45, 0, 2.15)):
        for k in range(4):
            a = pi / 4 + k * pi / 2
            p.paint(WOOD, rod((.21 * cos(a), .0, .21 * sin(a)), (.13 * cos(a), .36, .13 * sin(a)), .020, .026, sides=7))
        p.brass(hoop((0, .20, 0), .175, .013, n=18, sides=5))
        p.paint(WOOD_DARK, turn(crisp([(0, .335), (.19, .335), (.20, .35), (.20, .37), (0, .372)], .005), 18))
        p.paint(PLUM_LIT, turn([(.19, .36), (.215, .385), (.20, .415), (.12, .430), (0, .418)], 18), "cloth")
        p.brass(ball((0, .421, 0), (.018, .010, .018), 5, 8))
    # One leaf of the folding gate reaches 1.5 m; the game folds it and stands the posts.
    with p.on(part="lattice"):
        lattice(p, 1.5, 2.28, 4, 4, .015, 0, BRASS, .022)
    with p.on(part="post"):
        p.brass(rbox((0, 1.225, 0), (.042, 2.37, .05), .012), "#C8903C")
        for y in (.06, 2.40):
            p.brass(rbox((0, y, 0), (.066, .06, .075), .014), BRASS_LIT)
    for b in p.bits:
        if b[0] == "lattice":
            b[2][:, 1] += .10
    p.done(14000)


STOP_W, COURSE = 2.3, .5


def shaft():
    """The rock the car goes past, a course at a time. A course is 0.5 m; the game stacks and tints them."""
    p = Piece("shaft", {k: (0, 0, 0) for k in ("rock_a", "rock_b", "rock_c", "stop_0", "stop_1", "stop_2", "stop_3", "stop_4")}, 2.0)
    # What stands still: a lid that hides where courses come in, the sides, two rails and the rope.
    p.paint(PLUM_DARK, rbox((0, 3.10, 0), (4.0, .20, 1.0), .02))
    p.brass(rbox((0, 3.03, .47), (4.0, .05, .06), .015))
    for s in (-1, 1):
        p.paint(PLUM_DARK, rbox((s * 1.96, 1.0, 0), (.08, 4.1, 1.0), .02))
        with p.on((s * 1.42, 0, .30)):
            p.brass(rbox((0, .75, 0), (.07, 4.6, .05), .012), BRASS_DARK)
            p.brass(rbox((0, .75, .035), (.026, 4.6, .05), .008), BRASS)
    for x in (-1.62, -1.69):
        p.put(ROPE, rod((x, -1.5, .22), (x, 3.05, .22), .013, sides=6), "cloth")

    # The rock runs along the west side, round the back and along the east side.
    m = 54
    run = np.linspace(0, 1, m)
    corners = A([(-1.90, .46), (-1.88, -.12), (-1.62, -.40), (1.62, -.40), (1.88, -.12), (1.90, .46)])
    length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(corners, axis=0), axis=1))]
    at = np.c_[np.interp(run * length[-1], length, corners[:, 0]), np.interp(run * length[-1], length, corners[:, 1])]
    inward = unit(np.c_[-at[:, 0] * .25 * (np.abs(at[:, 0]) > 1.6), np.where(np.abs(at[:, 0]) > 1.8, .0, 1.0)] + 1e-6)
    for i, (name, tone) in enumerate((("rock_a", .97), ("rock_b", 1.08), ("rock_c", .84))):
        rng = np.random.default_rng(20 + i)
        # Blocks: each some columns wide, standing out by its own depth, with a crack between.
        edges, k = [0], 0
        while k < m:
            k += int(rng.integers(5, 11))
            edges.append(min(k, m))
        out, shade, crack = np.zeros(m), np.zeros(m), np.zeros(m)
        for a, b in zip(edges, edges[1:]):
            out[a:b], shade[a:b] = rng.uniform(.03, .13), rng.uniform(.90, 1.08)
            crack[a] = 1
        rows, tones = [], []
        ledge = rng.uniform(.52, .70)
        for y, bulge, light in ((0, 0, .50), (.05, .75, .86), (.24, 1.0, .98), (ledge - .03, .92, 1.02), (ledge, .55, .72), (ledge + .05, .62, .94), (.93, .55, 1.10), (1.0, 0, .62)):
            wave = .02 * np.sin(run * 40 + y * 5 + i * 2) * (bulge > 0)
            depth = (out * (1 - .8 * crack)) * bulge + wave * bulge
            rows.append(np.c_[at[:, 0] + inward[:, 0] * depth, np.full(m, y * COURSE), at[:, 1] + inward[:, 1] * depth])
            tones.append(shade * light * (1 - .38 * crack))
        pos, nor, idx = sheet(np.stack(rows), False)
        mid = A([0, COURSE / 2, .5])
        if ((mid - pos) * nor).sum() < 0:
            nor = -nor
        tint = (np.concatenate(tones) * tone)
        p.put("#FFFFFF", (pos, nor, idx), "cloth", name, tint=lambda q, n, t=tint: np.repeat((t * .86)[:, None], 3, 1))
        if i == 1:  # Every third course holds the rails.
            for s in (-1, 1):
                p.put("#C9C2C4", rbox((s * 1.42, .25, -.07), (.16, .09, .70), .015), "satin", name)

    # A landing seen from the shaft, in five slices, so that it comes and goes a course at a time.
    front = .22

    def piece(j, color, x, y0, y1, w, z0, z1, finish="satin", r=.004):
        p.put(color, rbox((x, (y0 + y1) / 2, (z0 + z1) / 2), (w, y1 - y0, z1 - z0), r), finish, f"stop_{j}", worn if finish == "metal" else None)
    for j in range(5):
        for s in (-1, 1):
            if j < 4:
                piece(j, PLUM, s * .97, 0, .5, .36, -.42, front)
                piece(j, BRASS, s * .80, 0, .5, .05, front - .10, front + .03, "metal", .012)
                piece(j, BRASS, s * 1.13, 0, .5, .04, front - .10, front + .02, "metal", .012)
                p.put(BRASS_LIT, turn([(.026, 0), (.022, .012), (0, .02)], 8, FRONT, (s * .97, .25, front)), "metal", f"stop_{j}")
                piece(j, "#8E3B5F", s * .393, 0, .5, .806, -.10, .02)
        if j < 4:
            piece(j, PLUM_DARK, 0, 0, .5, .03, -.05, .035)
    piece(0, "#A7A09A", 0, .0, .09, STOP_W + .1, -.42, front + .07, "cloth", .02)
    piece(0, BRASS_LIT, 0, .085, .11, 1.56, -.05, front + .05, "metal", .008)
    for s in (-1, 1):
        # Windows with the light of a floor behind them.
        for j, y0, y1 in ((1, .30, .5), (2, 0, .5), (3, 0, .22)):
            piece(j, GLOW, s * .39, y0, y1, .40, .0, .034, "glow", .002)
            for e in (-1, 1):
                piece(j, BRASS, s * .39 + e * .21, y0, y1, .035, .0, .055, "metal", .008)
            piece(j, BRASS, s * .39, y0, y1, .022, .02, .05, "metal", .006)
        piece(1, BRASS, s * .39, .275, .31, .455, .0, .055, "metal", .01)
        piece(3, BRASS, s * .39, .20, .235, .455, .0, .055, "metal", .01)
        piece(0, BRASS, s * .39, .16, .20, .60, .0, .04, "metal", .01)
        piece(1, BRASS, s * .39, .08, .12, .60, .0, .04, "metal", .01)
    piece(4, PLUM, 0, .0, .40, STOP_W, -.42, front, "satin", .03)
    piece(4, BRASS, 0, .02, .08, STOP_W + .04, -.2, front + .05, "metal", .015)
    piece(4, BRASS, 0, .36, .43, STOP_W + .08, -.3, front + .06, "metal", .02)
    with p.on((0, .11, front + .005)):
        p.put(TEAL_GLOW, plate([(.21 * cos(a), .21 * sin(a)) for a in np.linspace(0, pi, 13)], -.01, .02, .006), "glow", "stop_4")
        for a in np.linspace(0, pi, 6):
            p.put(BRASS, rod((0, 0, .022), (.215 * cos(a), .215 * sin(a), .022), .010, sides=5), "metal", "stop_4")
        p.put(BRASS, sweep(path([(.215 * cos(a), .215 * sin(a)) for a in np.linspace(0, pi, 13)], .015), .018, None, 6, Z), "metal", "stop_4")
    p.done(14000)


def lever():
    """Merritt's lever: a plum box, a cream arc with six notches, five of them dull."""
    p = Piece("lever", {"arm": (0, .60, .10)})
    p.brass(rbox((0, .035, 0), (.86, .07, .46), .02), BRASS_DARK)
    p.paint(PLUM, rbox((0, .32, 0), (.78, .54, .38), .05, seg=2), "gloss")
    p.brass(rbox((0, .60, -.02), (.82, .045, .40), .018))
    p.panel((0, .32, .185), .60, .36, PLUM_LIT, .06, .014, .012, rivets=.014)
    # The arc.
    a = np.linspace(-1.20, 1.20, 25)

    def sector(r0, r1, turnby=a):
        return [(r0 * sin(t), r0 * cos(t)) for t in turnby], [(r1 * sin(t), r1 * cos(t)) for t in turnby]
    with p.on((0, .60, -.05)):
        for r0, r1, z0, z1, c, f in ((.0, .53, -.09, .02, PLUM, "gloss"), (.345, .50, .0, .035, CREAM, "satin")):
            low, high = sector(r0, r1)
            lo, hi = A(low), A(high)
            n = len(lo)
            pos = np.concatenate([np.c_[lo, np.full(n, z1)], np.c_[hi, np.full(n, z1)], np.c_[hi, np.full(n, z1)], np.c_[hi, np.full(n, z0)]])
            way = np.c_[unit(hi), np.zeros(n)]
            nor = np.concatenate([np.tile(Z, (2 * n, 1)), way, way])
            idx = []
            for b in (0, 2 * n):
                for i in range(n - 1):
                    idx += [(b + i, b + i + 1, b + i + n), (b + i + 1, b + i + n + 1, b + i + n)]
            p.paint(c, (pos, nor, A(idx)), f)
        for r, z, w in ((.53, -.03, .024), (.505, .036, .010), (.345, .036, .010)):
            p.brass(sweep(path([(r * sin(t), r * cos(t)) for t in a], z), w, None, 6, Z))
        for s in (-1, 1):
            p.rivet((s * .425 * sin(1.12), .425 * cos(1.12), .034), .024)
        for k in range(1, 7):
            t = NOTCH0 + NOTCH * k
            rot = turned(-t, 2)
            at = A([.425 * sin(t), .425 * cos(t), .036])
            if k < 6:  # Dull from use.
                p.put(INK, rbox(at, (.030, .092, .008), .003, rot), "cloth")
                p.put(BRASS_DULL, bead(pill(.044, .108, .018, 3) @ rot[:2, :2].T + at[:2], .008, at[2]), "cloth")
            else:  # Never used, and polished every morning.
                p.put(INK, rbox(at, (.030, .092, .008), .003, rot), "cloth")
                p.put("#FFE79A", bead(pill(.044, .108, .018, 3) @ rot[:2, :2].T + at[:2], .009, at[2]), "gloss")
    # The hub, bolted on, and a patch somebody sewed.
    with p.on((0, .60, 0)):
        p.brass(plate([(.15 * cos(t), .15 * sin(t)) for t in np.linspace(0, pi, 13)] + [(-.15, -.06), (.15, -.06)], -.02, .075, .018))
        p.turned(BRASS, [(.09, .07), (.088, .10), (.06, .118), (0, .12)], rot=FRONT, sides=16)
        for t in (.45, pi / 2, pi - .45):
            p.rivet((.118 * cos(t), .118 * sin(t), .073), .015)
    with p.on((-.24, .22, .200), turned(.12, 2)):
        p.put(CREAM_DARK, plate(pill(.13, .09, .02, 3), 0, .007, .003), "cloth")
        for x in (-.045, -.015, .015, .045):
            for s in (-1, 1):
                p.put(BRASS_DARK, rod((x, s * .035, .009), (x + .004, s * .054, .006), .0035, sides=4), "cloth")
    with p.on((0, .60, .10), part="arm"):
        p.turned(BRASS_LIT, [(.055, .0), (.055, .035), (.03, .05), (0, .05)], rot=FRONT, sides=12)
        p.turned(BRASS, [(.034, .0), (.040, .06), (.032, .10), (.026, .13), (.024, .40), (.034, .41), (.036, .43), (.024, .445), (.022, .47)], (0, 0, .02), sides=12)
        p.brass(ball((0, .535, .02), (.078, .076, .078), 11, 18), BRASS_LIT)
        p.brass(rbox((0, .425, -.030), (.014, .10, .064), .005), BRASS_LIT)  # the pointer
    p.done()


NOTCH0, NOTCH = -1.02, .32


def bell():
    """The car's bell on its bracket. The hammer swings in the wall's own plane, where everyone can see it."""
    p = Piece("bell", {"hammer": (.27, -.10, .085)})
    p.paint(PLUM, plate(pill(.68, .52, .12, 6), 0, .028, .01), "gloss")
    p.brass(bead(pill(.68, .52, .12, 6), .014, .016, 6))
    p.brass(bead(pill(.60, .44, .09, 5), .006, .028, 5), BRASS_DARK)
    for x in (-1, 1):
        for y in (-1, 1):
            p.rivet((x * .275, y * .195, .027), .016)
    c = (-.07, .01, .03)
    p.turned(BRASS_DARK, [(.05, -.006), (.035, .02), (.03, .058), (0, .058)], c, FRONT, 12)
    p.turned(BRASS_LIT, [(.0, .055), (.176, .050), (.196, .040), (.204, .048), (.200, .062), (.178, .072), (.166, .092), (.146, .124), (.108, .152), (.060, .168), (.022, .174), (0, .175)], c, FRONT, 28, .003)
    p.turned(BRASS, [(.030, .170), (.034, .180), (.022, .190), (.026, .204), (.016, .216), (0, .219)], c, FRONT, 12)
    p.turned(BRASS, [(.045, 0), (.045, .026), (.020, .036), (.020, .06), (0, .06)], (.27, -.10, .025), FRONT, 12)
    with p.on((.27, -.10, .085), part="hammer"):
        # At rest the head stands a finger's width off the rim.
        p.turned(BRASS_LIT, [(.026, -.012), (.026, .010), (.012, .02), (0, .021)], rot=FRONT, sides=10)
        p.brass(rod((0, 0, 0), (-.045, .20, 0), .011, .009, sides=7), BRASS)
        head = A([-.050, .222, 0])
        way = unit(A([-1.0, -.22, 0]))
        p.paint("#5B2F2A", rod(head - way * .040, head + way * .036, .029, sides=10), "gloss")
        p.brass(rod(head - way * .030, head - way * .016, .032, sides=10), BRASS_LIT)
        p.put("#F7F1E3", rod(head + way * .030, head + way * .046, .022, sides=9), "cloth")
    p.done()


def key(p, at, tag, tilt):
    """A long old key on a loop, with a tag in its floor's color."""
    with p.on(at, turned(tilt, 2)):
        p.brass(hoop((0, -.026, .0), .024, .0055, FRONT, 12, 5))
        with p.on((0, -.05, 0)):
            p.brass(hoop((0, -.032, 0), .030, .009, FRONT, 14, 5), BRASS_LIT)
            p.brass(rod((0, -.062, 0), (0, -.185, 0), .009, sides=7), BRASS_LIT)
            for y, w in ((-.150, .040), (-.176, .032)):
                p.brass(rbox((w / 2, y, 0), (w, .014, .011), .003), BRASS_LIT)
        p.brass(rod((0, -.050, 0), (-.005, -.058, .018), .0035, sides=5))  # the wire it hangs by
        with p.on((-.004, -.045, .012), turned(-tilt * 2 - .30, 2)):
            p.paint(tag, plate([(-.022, -.014), (0, -.002), (.022, -.014), (.022, -.092), (-.022, -.092)], 0, .008, .003))
            p.put(CREAM, rbox((0, -.056, .008), (.030, .044, .005), .002), "cloth")


def key_board():
    """Six hooks, five keys. On the sixth, a duster folded like a well-made bed."""
    p = Piece("key_board")
    top = [(.50, -.25), (.50, .14), (.40, .20), (.20, .245), (0, .26), (-.20, .245), (-.40, .20), (-.50, .14), (-.50, -.25)]
    p.paint(WOOD_DARK, plate(top, 0, .03, .012))
    p.brass(bead(top, .012, .022, 6))
    inner = [(x * .90, y * .84 - .005) for x, y in top]
    p.paint(PLUM, plate(inner, .02, .036, .004), "cloth")
    p.brass(ball((0, .215, .035), (.034, .024, .016), 5, 10), BRASS_LIT)
    for k in range(6):
        x = -.40 + .16 * k
        p.turned(BRASS, [(.026, 0), (.022, .008), (0, .011)], (x, .105, .034), FRONT, 10, 0)
        p.brass(sweep(smooth_path(A([(x, .105, .036), (x, .095, .062), (x, .078, .072), (x, .080, .090), (x, .100, .095)], float), 2), .0065, None, 6, X), BRASS_LIT)
        if k < 5:
            key(p, (x, .080, .078), FLOORS[k], (-.05, .04, -.02, .06, -.04)[k])
    with p.on((.40, .085, .070)):
        # Hung by its middle: gathered at the hook, then falling in folds. Two stripes, as on the good ones.
        levels = [.022, .012, -.010, -.050, -.100, -.150, -.185, -.200, -.215, -.230, -.262]
        rings = []
        for y in levels:
            down = (.022 - y) / .284
            u = np.linspace(0, 2 * pi, 33)[:-1]
            half = .020 + .046 * np.sin(min(1, down * 1.5) * pi / 2)
            fold = .013 * down**.6 * np.cos(3.5 * pi * np.cos(u))
            rings.append(np.c_[half * np.cos(u), y - .016 * down * np.cos(2 * pi * np.cos(u)) * (y < -.12), .010 + fold + (.010 + .006 * down) * np.sin(u)])
        rings = A(rings)
        for color, low, high in (("#FFF7E6", 0, 6), (PLUM_LIT, 6, 7), ("#FFF7E6", 7, 8), (PLUM_LIT, 8, 9), ("#FFF7E6", 9, 10)):
            g = rings[low:high + 1][::-1].copy()
            ends = ([g[:1].mean(1, keepdims=True) * np.ones_like(g[:1])] if high == 10 else []) + [g] + ([g[-1:].mean(1, keepdims=True) * np.ones_like(g[:1])] if low == 0 else [])
            p.put(color, sheet(np.concatenate(ends), True, -Y, Y, (0, 0, 0)), "cloth", tint=lambda q, n: 1.0 - .16 * (-n[:, 0]).clip(0) - .10 * n[:, 0].clip(0))
    p.done()


def gear(p, at, r, wide, teeth, color, part="body"):
    """A spoked wheel with teeth, its axle along X."""
    with p.on(at, turned(pi / 2), part):
        p.turned(color, [(r * .80, -wide / 2), (r * .92, -wide / 2), (r * .92, wide / 2), (r * .80, wide / 2), (r * .80, -wide / 2)], rot=FRONT, sides=32)
        for k in range(teeth):
            a = 2 * pi * k / teeth
            p.brass(rbox((r * .955 * cos(a), r * .955 * sin(a), 0), (r * .11, r * .10, wide * .9), .008, turned(a, 2)), color)
        for k in range(6):
            a = pi * k / 3
            p.brass(rbox((r * .47 * cos(a), r * .47 * sin(a), 0), (r * .70, r * .13, wide * .5), .015, turned(a, 2)), color)
        p.turned(BRASS_LIT, [(r * .20, -wide * .7), (r * .20, wide * .7), (r * .13, wide * .95), (0, wide)], rot=FRONT, sides=16)


DRUM = A([.62, 1.05, .02])


def drum_house():
    """The winding gear: a plum frame, a brass-lipped drum full of cable, a wheel overhead and the maker's board."""
    p = Piece("drum_house", {"drum": DRUM, "sheave": (.62, 2.32, .02)}, 2.4)
    p.paint("#8A7F80", rbox((0, .05, 0), (4.0, .10, 2.4), .03), "cloth")
    p.brass(rbox((0, .105, 0), (3.80, .03, 2.2), .01), BRASS_DARK)
    p.paint(WOOD, rbox((0, .115, 0), (3.70, .03, 2.1), .01))
    for x in (-.42, 1.66):
        for s in (-1, 1):
            p.paint(PLUM, sweep([(x, .12, s * .92), (x, .60, s * .52), (x, DRUM[1], s * .16)], .085, .11, 8, X), "gloss")
            p.paint(PLUM, rod((x, DRUM[1], s * .10), (x, 2.60, s * .10), .055, sides=8), "gloss")
            p.brass(rbox((x, .16, s * .90), (.30, .10, .28), .02))
            for q in (-1, 1):
                p.rivet((x + q * .10, .21, s * .90), .022, I3)
        with p.on((x, DRUM[1], .02), turned(pi / 2)):
            p.turned(BRASS, [(.0, -.11), (.17, -.11), (.19, -.08), (.19, .08), (.17, .11), (0, .11)], rot=FRONT, sides=18)
            for k in range(6):
                p.rivet((.135 * cos(k * pi / 3), .135 * sin(k * pi / 3), .108), .02)
        p.brass(rbox((x, 2.60, 0), (.20, .14, .52), .03))
    p.paint(PLUM, rbox((.62, 2.62, .0), (2.10, .13, .16), .03), "gloss")
    for x in (.36, .88):
        p.brass(rbox((x, 2.42, .02), (.06, .42, .15), .02))
    # The drum, its cable laid turn by turn, and the big gear beside it.
    with p.on(DRUM, part="drum"):
        half, laid = .78, 22
        prof = [(0, -half), (.60, -half), (.74, -half), (.74, -half + .06), (.55, -half + .07)]
        with p.on(rot=turned(pi / 2)):
            for s in (-1, 1):
                p.turned(BRASS, [(.06, .70), (.70, .70), (.76, .715), (.76, .775), (.70, .79), (.06, .79)] if s > 0 else [(.06, -.79), (.70, -.79), (.76, -.775), (.76, -.715), (.70, -.70), (.06, -.70)], rot=FRONT, sides=32)
                for k in range(8):
                    a = k * pi / 4
                    p.brass(rbox((.40 * cos(a), .40 * sin(a), s * .80), (.52, .07, .04), .012, turned(a, 2)), BRASS_LIT)
            rows = []
            for i in range(laid):
                z = -.70 + 1.40 * i / laid
                rows += [(.575, z), (.605, z + 1.40 / laid / 2)]
            rows.append((.575, .70))
            tone = np.repeat([.70, 1.06] * laid + [.70], 30)
            # A darker thread along the drum shows that it turns.
            tone = tone * np.tile(np.where(np.arange(30) % 10 == 0, .80, 1.0), len(rows))
            p.put("#A9A3A0", turn(rows, 30, FRONT), "metal", tint=lambda q, n: tone)
        gear(p, (.90, 0, 0), .60, .09, 26, BRASS_DARK)
        p.brass(rod((-1.16, 0, 0), (1.10, 0, 0), .07, sides=12))
        p.turned(BRASS_LIT, [(.11, 0), (.10, .05), (0, .07)], (1.10, 0, 0), SIDE, 12)
    with p.on((.62, 2.32, .02), turned(pi / 2), "sheave"):
        p.turned(BRASS, [(.17, -.07), (.25, -.07), (.25, -.05), (.215, 0), (.25, .05), (.25, .07), (.17, .07), (.17, -.07)], rot=FRONT, sides=24, e=0)
        for k in range(5):
            a = 2 * pi * k / 5
            p.brass(rbox((.10 * cos(a), .10 * sin(a), 0), (.18, .045, .05), .01, turned(a, 2)), BRASS_DARK)
        p.brass(rod((0, 0, -.26), (0, 0, .26), .032, sides=10), BRASS_LIT)
    for a, b in (((.62, DRUM[1] + .20, .60), (.62, 2.32, .24)), ((.62, 2.54, .02), (.62, 2.54, -1.18))):
        p.put("#A9A3A0", rod(a, b, .020, sides=7), "metal")
    p.brass(hoop((.62, 2.54, -1.17), .035, .02, FRONT, 12, 5))
    # The motor, plump, in the back corner.
    with p.on((-1.28, .13, -.50)):
        p.paint(PLUM_LIT, rbox((0, .30, 0), (.86, .56, .80), .10, seg=2), "gloss")
        p.turned(BRASS, [(.30, .56), (.30, .62), (.25, .74), (.12, .82), (.05, .84), (.05, .90), (0, .92)], sides=18)
        p.brass(rod((.35, .42, .0), (.86, .52, .0), .055, sides=10))
        for z in (-.22, 0, .22):
            p.brass(rbox((0, .30, z), (.90, .06, .05), .015), BRASS_DARK)
    # The board in front of it: the commissioning card on the left, room for the tags on the right.
    with p.on((-1.28, 0, .86)):
        for s in (-1, 1):
            p.paint(WOOD_DARK, rbox((s * .52, 1.05, -.02), (.09, 1.90, .10), .02))
            p.brass(ball((s * .52, 2.03, -.02), (.06, .06, .06), 7, 10), BRASS_LIT)
            p.brass(rbox((s * .52, .16, -.02), (.16, .08, .20), .02))
        for k in range(6):
            p.paint(WOOD, rbox((0, .50 + .262 * k, 0), (1.0, .255, .05), .012))
        p.brass(rbox((0, 1.95, 0), (1.06, .05, .09), .015))
        with p.on((-.24, 1.42, .025)):
            p.brass(plate(pill(.42, .56, .03, 3), 0, .018, .006))
            p.put("#FFF6DF", plate(pill(.35, .49, .012, 2), .012, .022, .003), "cloth")
            for x in (-1, 1):
                for y in (-1, 1):
                    p.rivet((x * .185, y * .255, .017), .012)
        p.brass(sweep([(-.24, 1.74, .03), (-.24, 1.80, .09), (-.24, 1.76, .15)], .012, None, 6, X))
        p.brass(ball((-.24, 1.755, .15), (.09, .045, .055), 6, 12), BRASS)
        p.put(GLOW, ball((-.24, 1.735, .15), (.06, .036, .04), 5, 10), "glow")
        p.brass(rod((-.38, .72, .036), (-.10, .72, .036), .016, sides=7))
        for x in (-.34, -.24, -.14):
            p.brass(rod((x, .72, .040), (x, .60, .07), .011, sides=6), BRASS_LIT)
            p.brass(ball((x, .59, .072), (.022, .022, .022), 5, 8), BRASS_LIT)
    # A brake lever with a red grip.
    p.brass(rod((1.80, .13, .85), (1.88, 1.0, .72), .024, sides=8))
    p.paint("#B4533A", rod((1.873, .92, .732), (1.893, 1.13, .70), .036, sides=9), "gloss")
    p.brass(ball((1.80, .15, .85), (.09, .06, .09), 6, 12))
    p.done(14000)


def tag_board():
    """The shaft drawn on a board: five hooks, the lowest at the bottom, and a tiny car on a thread."""
    p = Piece("tag_board")
    p.paint(WOOD_DARK, plate(pill(.46, 1.30, .05, 4), 0, .03, .01))
    p.brass(bead(pill(.46, 1.30, .05, 4), .012, .024, 6))
    p.put(CREAM, plate(pill(.38, 1.20, .03, 3), .02, .036, .004), "cloth", tint=soft)
    # The canyon's bands down the left edge, bottom to top.
    for k in range(6):
        p.put(BANDS[k], rbox((-.145, -.50 + .20 * k, .038), (.055, .196, .010), .004), "cloth")
    p.brass(rod((-.085, -.58, .042), (-.085, .58, .042), .006, sides=5), BRASS_DARK)
    for k in range(5):
        y = -.47 + .225 * k
        p.brass(rbox((-.045, y + .035, .041), (.075, .012, .008), .003), BRASS_DARK)
        p.brass(ball((.045, y + .035, .037), (.030, .040, .009), 5, 10))
        p.brass(sweep(smooth_path(A([(.045, y + .035, .040), (.045, y + .022, .066), (.045, y + .006, .076), (.045, y + .010, .092), (.045, y + .028, .096)], float), 2), .0065, None, 6, X), BRASS_LIT)
    with p.on((-.085, .575, .05)):
        p.brass(hoop((0, 0, 0), .020, .006, FRONT, 12, 5))
    with p.on((-.085, -.59, .046)):
        p.paint(PLUM, rbox((0, 0, 0), (.055, .062, .024), .008), "gloss")
        p.brass(rbox((0, .036, 0), (.064, .012, .030), .004), BRASS_LIT)
        p.brass(rbox((0, -.002, .012), (.030, .034, .004), .001), BRASS_LIT)
    for x in (-1, 1):
        for y in (-1, 1):
            p.rivet((x * .203, y * .623, .026), .013)
    p.done()


def weight_rack():
    """The counterweight: iron plates of 50 kg between brass guides, twenty to a side."""
    p = Piece("weight_rack", {"plate": (0, 0, 0)})
    p.paint(PLUM_DARK, rbox((0, .06, 0), (1.50, .12, .70), .025))
    p.brass(rbox((0, .125, 0), (1.44, .022, .64), .008), BRASS_DARK)
    for x in (-.72, 0, .72):
        for z in (-.29, .29):
            p.paint(PLUM, rbox((x, .74, z), (.055, 1.28, .05), .014), "gloss")
            p.brass(rbox((x, .16, z), (.080, .07, .075), .015))
            p.brass(rbox((x, 1.36, z), (.080, .06, .075), .015))
            p.rivet((x, .16, z + .036), .012)
    for z in (-.29, .29):
        p.paint(PLUM, rbox((0, 1.36, z), (1.46, .07, .05), .015), "gloss")
    for x in (-.36, .36):
        p.brass(rod((x, .12, 0), (x, 1.44, 0), .028, sides=10))
        p.brass(hoop((x, 1.50, 0), .055, .016, FRONT, 14, 6), BRASS_LIT)
        p.brass(rbox((x, 1.36, 0), (.10, .05, .60), .015))
    p.panel((0, 1.36, .315), .26, .11, CREAM, .03, .010, .008)
    with p.on(part="plate"):
        # One plate, .052 thick, its bottom at y 0.
        p.paint(IRON, rbox((0, .026, 0), (.58, .050, .46), .010), "cloth")
        p.brass(rbox((0, .026, .226), (.24, .026, .018), .006), BRASS_DARK)
    p.done()


def recorder():
    """A weather recorder: a slow paper drum, a stack of bellows and one long pen, under brass-edged glass."""
    p = Piece("recorder", {"drum": (-.17, .925, .0), "works": (.10, 1.0, -.105)})
    for x in (-1, 1):
        for z in (-1, 1):
            p.paint(WOOD_DARK, turn(crisp([(.020, 0), (.028, .02), (.018, .06), (.024, .30), (.034, .40), (.020, .43), (.032, .50), (.034, .76)], .004), 9, at=(x * .31, 0, z * .15)))
    p.paint(WOOD_DARK, rbox((0, .22, 0), (.66, .03, .32), .01))
    p.paint(WOOD, rbox((0, .78, 0), (.76, .09, .44), .02))
    p.paint(PLUM, rbox((0, .855, 0), (.72, .07, .40), .02), "gloss")
    p.brass(rbox((0, .895, 0), (.74, .018, .42), .006))
    for x in (-.345, .345):
        for z in (-.185, .185):
            p.brass(rod((x, .90, z), (x, 1.33, z), .011, sides=6))
    for z in (-.185, .185):
        p.brass(rod((-.345, 1.33, z), (.345, 1.33, z), .012, sides=6))
    for x in (-.345, .345):
        p.brass(rod((x, 1.33, -.185), (x, 1.33, .185), .012, sides=6))
        for z in (-.185, .185):
            p.brass(ball((x, 1.335, z), (.02, .02, .02), 5, 8), BRASS_LIT)
    p.brass(sweep(smooth_path(A([(-.09, 1.335, 0), (-.06, 1.375, 0), (.06, 1.375, 0), (.09, 1.335, 0)], float), 3), .011, None, 6, Z), BRASS_LIT)
    p.put("#DDF4EE", rbox((0, 1.334, 0), (.68, .006, .36), .001), "glass")
    # Bellows and the pen.
    p.turned(BRASS, [(0, .90)] + [q for i in range(6) for q in ((.052, .905 + i * .026), (.072, .918 + i * .026))] + [(.052, 1.062), (.02, 1.07), (.02, 1.10), (0, 1.10)], (.22, 0, .02), sides=16, e=0)
    p.brass(rod((.22, 1.09, .02), (.22, 1.10, .13), .009, sides=6), BRASS_LIT)
    p.brass(rod((.225, 1.10, .13), (-.09, 1.12, .125), .0055, .0035, sides=5), "#5B2F2A")
    p.put("#4F7DA6", ball((-.095, 1.12, .118), (.010, .014, .010), 5, 8), "gloss")
    p.brass(rbox((-.17, .914, 0), (.24, .032, .24), .006), BRASS_DARK)
    with p.on((-.17, .925, 0), part="drum"):
        lines = []
        for y in np.linspace(.02, .30, 9):
            lines += [(.105, y - .006), (.105, y + .006)]
        tone = np.repeat([1.0, 1.0] * 9, 24)
        p.turned(BRASS, [(0, 0), (.112, 0), (.112, .018), (.105, .020)], sides=24, e=0)
        p.put("#FFF6DF", turn([(.105, .018), (.105, .312)], 24), "cloth", tint=lambda q, n: tone[:len(q)])
        for y in (.09, .165, .24):
            p.put("#D9A79A", hoop((0, y, 0), .1052, .0016, n=24, sides=4), "cloth")
        a = np.linspace(-.5, 4.9, 60)
        wave = .165 + .045 * np.sin(a * 2.0) + .012 * np.sin(a * 7)
        p.put("#3F6C96", sweep(np.c_[.1058 * np.sin(a), wave, .1058 * np.cos(a)], .0032, None, 4, Y), "cloth")
        for k in range(4):
            t = k * pi / 2 + .4
            p.brass(rod((.107 * sin(t), .02, .107 * cos(t)), (.107 * sin(t), .31, .107 * cos(t)), .0035, sides=4), BRASS_DARK)
        p.turned(BRASS_LIT, [(.110, .31), (.112, .325), (.05, .335), (.02, .345), (.02, .36), (0, .365)], sides=24, e=0)
    # The clockwork wheel at the back.
    with p.on((.10, 1.0, -.105), part="works"):
        p.turned(BRASS_LIT, [(.048, -.006), (.062, -.006), (.062, .006), (.048, .006), (.048, -.006)], rot=FRONT, sides=20, e=0)
        for k in range(12):
            t = k * pi / 6
            p.brass(rbox((.066 * cos(t), .066 * sin(t), 0), (.014, .012, .010), .002, turned(t, 2)), BRASS_LIT)
        for k in range(3):
            t = k * 2 * pi / 3
            p.brass(rod((0, 0, 0), (.052 * cos(t), .052 * sin(t), 0), .005, sides=5), BRASS_LIT)
        p.brass(rod((0, 0, -.03), (0, 0, .03), .007, sides=6))
    p.brass(rbox((.10, .955, -.135), (.05, .11, .012), .004), BRASS_DARK)
    p.done()


def dial(p, r, ticks, long_every, color="#FFF6DF", arc=(-2.35, 2.35), zone=True):
    """A round cream face with its marks and no figures."""
    p.put(color, turn([(r, 0), (r * .98, .004), (0, .005)], 28, FRONT), "satin")
    for k in range(ticks):
        t = arc[0] + (arc[1] - arc[0]) * k / (ticks - 1)
        long = k % long_every == 0
        r0, r1 = r * (.72 if long else .82), r * .93
        p.put(INK, rbox(((r0 + r1) / 2 * sin(t), (r0 + r1) / 2 * cos(t), .006), (r * (.035 if long else .022), r1 - r0, .003), .001, turned(-t, 2)), "cloth")
    if zone:
        t = np.linspace(-.35, .35, 9)
        p.put("#6E9A55", sweep(np.c_[r * .62 * np.sin(t), r * .62 * np.cos(t), np.full(9, .006)], r * .045, .002, 4, Z), "cloth")


def needle(p, r, part="needle"):
    with p.on(part=part):
        p.put("#A33A2E", plate([(-r * .035, 0), (r * .035, 0), (r * .012, r * .80), (-r * .012, r * .80)], 0, .006, .002), "gloss")
        p.put("#A33A2E", plate([(-r * .05, -r * .26), (r * .05, -r * .26), (r * .035, 0), (-r * .035, 0)], 0, .006, .002), "gloss")
        p.turned(BRASS_LIT, [(r * .06, -.012), (r * .06, 0), (r * .10, 0), (r * .10, .010), (r * .05, .016), (0, .017)], rot=FRONT, sides=12, e=0)


def barometer():
    """A barometer for the hand, hung by its ring: the ring is at the origin. The twin has seen more."""
    p = Piece("barometer", {"needle": (0, -.165, .036), "scuffs": (0, 0, 0)}, 1.0)
    p.brass(hoop((0, -.022, .014), .022, .0055, FRONT, 16, 6), BRASS_LIT)
    p.turned(BRASS, [(.014, 0), (.018, .006), (.012, .014), (.016, .022), (.012, .030)], (0, -.066, .014), sides=10, e=0)
    c = (0, -.165, 0)
    p.turned(BRASS, [(0, 0), (.088, 0), (.106, .010), (.110, .022), (.106, .036), (.112, .042), (.108, .050), (.096, .050), (.092, .034), (.088, .030)], c, FRONT, 32, .002)
    p.paint(PLUM, turn([(.1105, .015), (.1125, .022), (.1105, .029)], 32, FRONT, c), "gloss")
    with p.on((0, -.165, .028)):
        dial(p, .092, 25, 4, zone=False)
        for s in (-1, 1):
            p.rivet((s * .025, -.055, .005), .004)
    with p.on((0, -.165, .036)):
        needle(p, .088)
    p.brass(rod((.088, -.114, .022), (.124, -.085, .022), .008, sides=8), BRASS_LIT)
    # The second one: a dent in the rim, scratches, and a plaster on the case.
    with p.on(part="scuffs"):
        for t, w in ((2.2, .030), (2.45, .022), (-1.1, .026), (.6, .020), (-2.6, .024)):
            q = A([.105 * sin(t), -.165 + .105 * cos(t), .0505])
            p.put("#6B5130", rbox(q, (w, .005, .003), .001, turned(-t + .5, 2)), "cloth")
        for k in range(3):
            p.put("#FFF0C8", rod((-.108 + .004 * k, -.20 - .010 * k, .0525), (-.085, -.225 - .012 * k, .0525), .0014, sides=4), "cloth")
        with p.on((.074, -.243, .046), turned(.85, 2)):
            p.put("#E9A98C", rbox((0, 0, .004), (.062, .026, .010), .004), "cloth")
            p.put("#F6D3BE", rbox((0, 0, .0095), (.024, .020, .003), .001), "cloth")
            for x in (-.022, .022):
                for y in (-.005, .005):
                    p.put("#C07E62", rbox((x, y, .0092), (.003, .003, .002), .0008), "cloth")
        crack = [(-.055, -.125, .0355), (-.030, -.140, .0355), (-.036, -.158, .0355), (-.012, -.178, .0355)]
        p.put("#A9A08C", sweep(crack, .0013, None, 4, Z), "cloth")
        p.put("#A9A08C", sweep([(-.030, -.140, .0355), (-.012, -.134, .0355)], .0011, None, 4, Z), "cloth")
    p.done()


def tubes():
    """Five speaking tubes on one board, each with its floor's color on the plug."""
    p = Piece("tubes")
    p.paint(WOOD_DARK, plate(pill(1.50, .44, .08, 4), 0, .030, .010))
    p.paint(PLUM, plate(pill(1.40, .34, .05, 3), .02, .038, .005), "gloss")
    p.brass(bead(pill(1.50, .44, .08, 4), .013, .022, 6))
    for k in range(5):
        x = -.56 + .28 * k
        top = (.62, .70, .78, .70, .62)[k]
        p.brass(pipe([(x, top, .05), (x, .20, .055), (x, .06, .06), (x, -.02, .085), (x, -.03, .15)], .026, 4, 9, X))
        p.turned(BRASS_LIT, [(.026, -.02), (.034, .0), (.040, .02), (.058, .05), (.076, .064), (.078, .070), (.070, .070), (.048, .050), (.030, .025), (0, .012)], (x, -.03, .150), FRONT, 16, 0)
        p.turned(BRASS, [(.045, 0), (.042, .012), (.03, .016), (0, .016)], (x, -.02, .036), FRONT, 12, 0)
        p.brass(hoop((x, .16, .055), .031, .009, n=12, sides=5), BRASS_LIT)
        p.brass(rbox((x, .30, .026), (.10, .035, .052), .010), BRASS)
        p.turned(BRASS, [(.055, 0), (.050, .016), (0, .018)], (x, top, .0), FRONT, 12, 0)
        p.brass(ball((x, top, .045), (.036, .036, .048), 6, 10))
        # The plug on its chain.
        p.paint(FLOORS[k], turn([(0, 0), (.026, .0), (.034, .012), (.034, .026), (.022, .032), (.012, .034), (.014, .046), (0, .050)], 12, FRONT, (x + .085, -.135, .036)), "gloss")
        p.brass(sweep(smooth_path(A([(x + .055, -.04, .19), (x + .085, -.10, .14), (x + .088, -.135, .085)], float), 3), .005, None, 5, X))
    p.done()


def port():
    """The weather port: a brass tap through the wall to the outside air."""
    p = Piece("port")
    p.turned(BRASS, [(.17, 0), (.17, .016), (.155, .026), (.10, .030), (.085, .050), (0, .05)], rot=FRONT, sides=26)
    for k in range(6):
        a = k * pi / 3 + pi / 6
        p.turned(BRASS_LIT, [(.020, 0), (.020, .012), (.010, .018), (0, .018)], (.132 * cos(a), .132 * sin(a), .024), FRONT, 6, 0)
    p.brass(rod((0, 0, .03), (0, 0, .20), .042, sides=14))
    p.turned(BRASS, [(.036, 0), (.052, 0), (.056, .012), (.056, .026), (.046, .036), (.036, .038)], (0, 0, .075), FRONT, 16, 0)
    p.brass(ball((0, 0, .20), (.068, .066, .062), 9, 16), BRASS)
    p.brass(pipe([(0, -.02, .20), (0, -.03, .26), (0, -.075, .285), (0, -.14, .285)], .030, 4, 10, X))
    p.turned(BRASS_LIT, [(.034, -.175), (.040, -.172), (.040, -.150), (.030, -.138)], (0, 0, .285), sides=14, e=0)
    p.put(INK, turn([(0, -.173), (.039, -.173)], 12, at=(0, 0, .285)), "cloth")
    # The wheel, enamelled red.
    p.brass(rod((0, .05, .20), (0, .135, .20), .017, sides=9), BRASS_LIT)
    p.paint("#B4533A", hoop((0, .135, .20), .088, .017, n=24, sides=7), "gloss")
    for k in range(5):
        a = 2 * pi * k / 5
        p.paint("#B4533A", rod((0, .135, .20), (.082 * cos(a), .135, .20 + .082 * sin(a)), .010, sides=6), "gloss")
    p.turned(BRASS_LIT, [(.028, .124), (.028, .146), (.014, .156), (0, .157)], (0, 0, .20), sides=12, e=0)
    p.done()


def gauge():
    """The wall gauge that every floor believes."""
    p = Piece("gauge", {"needle": (0, 0, .058)})
    p.turned(BRASS_DARK, [(.235, 0), (.235, .014), (.215, .022), (0, .022)], rot=FRONT, sides=32)
    p.turned(BRASS, [(.198, .02), (.212, .034), (.212, .056), (.200, .070), (.184, .070), (.178, .058), (.176, .046)], rot=FRONT, sides=32)
    for k in range(8):
        a = k * pi / 4 + pi / 8
        p.rivet((.223 * cos(a), .223 * sin(a), .018), .012)
    with p.on((0, 0, .044)):
        dial(p, .180, 21, 5)
    with p.on((0, 0, .058)):
        needle(p, .165)
    p.turned(BRASS, [(.03, 0), (.045, .02), (.03, .04), (.03, .07), (.038, .08), (0, .08)], (0, -.31, .035), sides=12, e=0)
    p.brass(rod((0, -.31, .0), (0, -.30, .035), .022, sides=8))
    p.done()


def floor_plate():
    """The plate each floor is so proud of: cream enamel in a brass frame. The game writes on it."""
    p = Piece("plate")
    p.paint(PLUM, plate(pill(1.0, .40, .10, 6), 0, .022, .008), "gloss")
    p.brass(bead(pill(1.0, .40, .10, 6), .015, .014, 7))
    p.paint(CREAM, plate(pill(.86, .27, .06, 5), .014, .034, .008), "gloss")
    p.brass(bead(pill(.86, .27, .06, 5), .009, .030, 6), BRASS_LIT)
    for s in (-1, 1):
        # A little sun at each end, and the screws.
        for k in range(-3, 4):
            a = k * .42
            p.brass(rod((s * (.445 + .012 * cos(a)), .012 * sin(a), .024), (s * (.445 + .034 * cos(a)), .058 * sin(a), .024), .0045, .003, sides=5), BRASS_LIT)
        p.rivet((s * .447, 0, .022), .014)
        for y in (-1, 1):
            p.turned(BRASS_LIT, [(.013, 0), (.012, .006), (0, .008)], (s * .405, y * .163, .021), FRONT, 9, 0)
    with p.on((0, .20, .012)):
        p.brass(ball((0, 0, .008), (.050, .036, .022), 7, 12), BRASS_LIT)
        for s in (-1, 1):
            for i in range(4):
                p.brass(ball((s * (.060 + .030 * i), -.004 - .001 * i * i, .006), (.022, .012 - .0015 * i, .010), 5, 8, turned(s * -.25, 2)))
    p.done()


def call_button():
    """The call button, and the lamp over it that lights when somebody has heard."""
    p = Piece("call_button", {"lamp": (0, .105, .03)})
    p.brass(plate(pill(.20, .42, .07, 9), 0, .026, .010))
    p.brass(bead(pill(.165, .385, .055, 7), .006, .026, 5), BRASS_LIT)
    for y in (-1, 1):
        p.rivet((0, y * .178, .024), .011)
    p.turned(BRASS_DARK, [(.056, 0), (.056, .016), (.046, .022), (.042, .014), (0, .014)], (0, -.055, .024), FRONT, 32, 0)
    p.paint(CREAM, turn([(.038, .010), (.038, .030), (.030, .038), (0, .040)], 28, FRONT, (0, -.055, .024)), "gloss")
    p.paint(PLUM, plate([(-.013, -.010), (.013, -.010), (0, .014)], .060, .067, .002, at=(0, -.055, 0)))
    p.turned(BRASS, [(.050, 0), (.050, .014), (.042, .020), (0, .012)], (0, .105, .024), FRONT, 32, 0)
    for k in range(3):
        a = k * pi / 3 + pi / 6
        way = A([cos(a), sin(a), 0])
        p.brass(sweep([way * -.044 + A([0, .105, .034]), way * -.036 + A([0, .105, .064]), A([0, .105, .080]), way * .036 + A([0, .105, .064]), way * .044 + A([0, .105, .034])], .004, None, 5, np.cross(way, Z)), BRASS_LIT)
    with p.on((0, .105, .03), part="lamp"):
        p.put("#FFFFFF", turn([(.038, 0), (.040, .010), (.034, .028), (.020, .040), (0, .044)], 28, FRONT), "glow", "lamp")
    p.done()


def landing_leaf(p, w, h, side):
    """A leaf of a floor's elevator door: plum, with a brass lattice before dark glass."""
    c = side * w / 2
    p.paint(PLUM_LIT, rbox((c, h / 2 + .01, 0), (w - .006, h - .02, .06), .012), "gloss")
    p.panel((c, .36, .029), w - .15, .44, PLUM, .05, .014, .011, rivets=.012)
    p.paint("#3E2433", plate(pill(w - .15, 1.24, .06, 4), .02, .034, .004, at=(c, 1.30, 0)), "gloss")
    with p.on((c - (w - .19) / 2, .70, .045)):
        lattice(p, w - .19, 1.20, 2, 5, .009, 0, BRASS, .012, .008)
    p.brass(bead(pill(w - .15, 1.24, .06, 4) + A([c, 1.30]), .014, .036))
    p.brass(rod((side * .045, .95, .075), (side * .045, 1.35, .075), .013, sides=7), BRASS_LIT)
    for y in (.98, 1.32):
        p.brass(rod((side * .045, y, .02), (side * .045, y, .075), .011, sides=6))


def landing():
    """The elevator door on a floor: plum arch, brass columns, a sunrise in sea-green glass."""
    p = Piece("landing", {"leaf_l": (0, 0, -.06), "leaf_r": (0, 0, -.06)}, 2.4)
    p.paint(PLUM_DARK, plate([(-1.14, 0), (1.14, 0), (1.14, 2.1)] + [(1.14 * cos(a), 2.1 + .84 * sin(a)) for a in np.linspace(.1, pi - .1, 15)] + [(-1.14, 2.1)], -.24, -.10, .02))
    # Inside, with the leaves open: the lit car.
    p.put("#C98B63", rbox((0, 1.03, -.095), (1.22, 2.06, .02), .004), "cloth", tint=lambda q, n: .72 + .28 * (q[:, 1] / 2.1).clip(0, 1))
    p.put(GLOW, ball((0, 1.70, -.085), (.10, .10, .02), 5, 12), "glow")
    for y in (.95, 1.03):
        p.brass(rbox((0, y, -.08), (1.2, .03, .02), .006), BRASS_DARK)
    for s in (-1, 1):  # The cheeks the leaves go behind.
        p.paint(PLUM, rbox((s * .87, 1.05, .10), (.52, 2.10, .16), .04), "gloss")
        p.panel((s * .84, .50, .178), .28, .66, PLUM_LIT, .06, .014, .010, n=3)
        p.panel((s * .84, 1.40, .178), .28, .84, PLUM_LIT, .06, .014, .010, n=3)
        # A column, turned.
        p.turned(BRASS, [(.075, 0), (.080, .06), (.064, .10), (.052, .13), (.046, .30), (.046, 1.84), (.056, 1.88), (.052, 1.92), (.076, 1.99), (.080, 2.06), (.0, 2.07)], (s * 1.115, 0, .165), sides=12, e=0)
        for y in (.50, 1.05, 1.60):
            p.brass(hoop((s * 1.115, y, .165), .050, .012, n=12, sides=4), BRASS_LIT)
        p.brass(sweep([(s * .605, .0, .165), (s * .605, 2.06, .165)], .020, None, 7, Z))
    p.paint(PLUM, sweep(path([(.76 * cos(a) * 1.18, 2.10 + .60 * sin(a)) for a in np.linspace(0, pi, 21)], .05), .17, .15, 10, Z), "gloss")
    p.brass(sweep(path([(.76 * cos(a) * 1.42, 2.10 + .765 * sin(a)) for a in np.linspace(0, pi, 21)], .11), .026, .05, 7, Z))
    p.brass(rbox((0, 2.10, .09), (2.36, .10, .24), .025))
    p.paint(CREAM, rbox((0, 2.10, .205), (1.10, .045, .02), .008))
    fan_light(p, .60, (0, 2.15, .07))
    for a in np.linspace(.42, pi - .42, 6):
        p.rivet((.88 * cos(a), 2.10 + .615 * sin(a), .190), .020)
    p.brass(ball((0, 2.875, .11), (.11, .075, .06), 7, 14), BRASS_LIT)
    p.brass(rbox((0, .012, .06), (1.26, .024, .28), .006), BRASS_LIT)
    for s, name in ((-1, "leaf_l"), (1, "leaf_r")):
        with p.on((0, 0, -.045), part=name):
            landing_leaf(p, .60, 2.05, s)
    for name in ("leaf_l", "leaf_r"):
        p.joints[name] = A([0, 0, -.045])
    p.done()


def stairs_door():
    """The service stairs: a plain, honest door with a round window and a blank sign."""
    p = Piece("stairs_door", room=2.2)
    for s in (-1, 1):
        p.paint(WOOD_DARK, rbox((s * .59, 1.10, .06), (.13, 2.20, .16), .025))
        p.brass(rbox((s * .59, .08, .065), (.16, .16, .18), .02), BRASS_DARK)
    p.paint(WOOD_DARK, rbox((0, 2.23, .06), (1.36, .15, .18), .03))
    p.paint(WOOD_DARK, rbox((0, 1.10, -.02), (1.10, 2.18, .03), .005))
    for k in range(5):
        x = -.42 + .21 * k
        p.paint("#B9774A", rbox((x, 1.10, .03), (.204, 2.13, .06), .014))
    for y in (.30, 1.13):
        p.paint(WOOD_DARK, rbox((0, y, .068), (1.02, .13, .024), .010))
        for x in np.linspace(-.42, .42, 5):
            p.rivet((x, y, .079), .013, color=BRASS)
    # The window: warm light and the first steps going up.
    p.turned(BRASS, [(.150, 0), (.186, .0), (.190, .016), (.176, .030), (.152, .030), (.146, .010)], (0, 1.70, .058), FRONT, 26, 0)
    p.put("#F2C27A", turn([(.152, .006), (0, .007)], 24, FRONT, (0, 1.70, .058)), "glow")
    for k in range(4):
        p.put("#8A5236", rbox((-.075 + .05 * k, 1.612 + .035 * k, .070), (.052, .055 + .012 * k, .008), .002), "cloth")
    for k in range(6):
        a = k * pi / 3
        p.rivet((.171 * cos(a), 1.70 + .171 * sin(a), .086), .010)
    # Handle, kick plate, and the board for the words.
    p.brass(plate(pill(.075, .24, .03, 4), .055, .070, .006, at=(.40, .86, 0)))
    p.brass(pipe([(.40, .90, .07), (.40, .90, .12), (.37, .90, .135), (.27, .89, .135)], .014, 3, 7, Y), BRASS_LIT)
    p.rivet((.40, .80, .069), .012, color=INK)
    p.brass(rbox((0, .115, .070), (.98, .17, .012), .005), BRASS)
    p.panel((0, 1.37, .062), .74, .21, CREAM, .04, .014, .010, rivets=.009)
    with p.on((0, 2.23, .15)):
        p.brass(plate(pill(.50, .09, .03, 4), 0, .012, .004), BRASS)
    for y in (.50, 1.85):
        p.brass(rod((-.515, y - .06, .075), (-.515, y + .06, .075), .017, sides=8))
        p.brass(rbox((-.45, y, .066), (.15, .05, .014), .005))
    p.done()


MAKERS = {"door": door, "car": car, "shaft": shaft, "lever": lever, "bell": bell, "key_board": key_board, "drum_house": drum_house, "tag_board": tag_board,
          "weight_rack": weight_rack, "recorder": recorder, "barometer": barometer, "tubes": tubes, "port": port, "gauge": gauge, "plate": floor_plate,
          "call_button": call_button, "landing": landing, "stairs_door": stairs_door}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in MAKERS] or MAKERS:
        MAKERS[name]()
