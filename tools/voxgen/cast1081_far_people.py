"""Slice 1081: the people one sometimes meets on the far moons, and what each of them brings along.

    python tools/voxgen/cast1081_far_people.py [name ...]

The people are made from slice 503's pieces of clothing and hair. Winifred has the face, the hair and the
goggles of the photograph that slice 621 made of her, fifty years on."""


from cute503_truck_people import *


def stand(up):
    """A frame whose y is `up`, for turned things held in a hand."""
    up = unit(A(up, float))
    x = unit(np.cross(up, Z))
    return np.column_stack([x, up, np.cross(x, up)])


def wrinkled(p, front, size=1.0, forehead=True):
    line = lit(p.tone, -.20)
    for s in (-1, 1):
        for v, r in ((.012, .010), (-.006, .012), (-.024, .010)):
            p.add("head", line, front.line([(s * .128, v), (s * (.128 + r * .8), v * 1.25), (s * (.128 + r * 1.7), v * 1.7)], A([.0007, .0024 * size, .0007]), .0006, 5), "skin")
        p.add("head", line, front.line([(s * .050, -.040), (s * .066, -.056), (s * .074, -.078)], A([.0007, .0024 * size, .0007]), .0006, 5), "skin")
    if forehead:
        p.add("head", line, front.line([(-.036, .130), (0, .135), (.036, .130)], A([.0007, .0024, .0007]), .0006, 5), "skin")


def letter(p, part, at, rot, half, paper, stamp):
    """An envelope with a flap and a stamp on whichever side looks up, or to the front."""
    sides = plate(p, part, at, rot, half, .0055, paper, round_=.004)
    f = sides[0 if (rot @ Z) @ A([0, 1, -.5]) > 0 else 1]
    w, h = half
    p.add(part, lit(paper, -.22), f.line([(-w * .9, h * .85), (0, -h * .1), (w * .9, h * .85)], .0016, .0060, 4), "satin")
    p.add(part, stamp, f.inlay(oval((w * .66, -h * .55), w * .18, h * .24, 4, pi / 4), .0070, .05, (0, .6)), "satin")


def board(p, part, c, half, color, rot=np.eye(3), r=.006):
    """A straight board with its edges taken off."""
    c, h = A(c, float), A(half, float)
    pos, nor, idx = [], [], []

    def put(corners, n):
        k = len(pos)
        q = [A(v, float) for v in corners]
        if np.cross(q[1] - q[0], q[2] - q[0]) @ A(n, float) < 0:
            q = q[::-1]
        pos.extend(c + rot @ v for v in q)
        nor.extend([rot @ unit(A(n, float))] * len(q))
        idx.extend([k, k + i, k + i + 1] for i in range(1, len(q) - 1))

    signs = (-1, 1)
    for a in range(3):
        u, v = (a + 1) % 3, (a + 2) % 3
        for s in signs:
            n = np.zeros(3)
            n[a] = s
            rows = []
            for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = np.zeros(3)
                q[a], q[u], q[v] = s * h[a], du * (h[u] - r), dv * (h[v] - r)
                rows.append(q)
            put(rows, n)
            for t in signs:  # The edge between side a and side u.
                m = np.zeros(3)
                m[a], m[u] = s, t
                rows = []
                for along, which in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
                    q = np.zeros(3)
                    q[v] = along * (h[v] - r)
                    q[a], q[u] = (s * h[a], t * (h[u] - r)) if which == 0 else (s * (h[a] - r), t * h[u])
                    rows.append(q)
                put(rows, m)
    for sx in signs:
        for sy in signs:
            for sz in signs:
                g = A([sx, sy, sz], float)
                put([g * (h - r + r * e) for e in np.eye(3)], g)
    p.add(part, color, (A(pos), A(nor), A(idx, int)), "satin")


# ---------------------------------------------------------------- Winifred Threlkeld, who flies the mail

def winifred():
    coat, seam, red, russet, sun = "#3F7FA3", "#27576F", "#CF4632", "#8E362B", "#F6A03E"
    hair, hair_lit, leather, lens = "#CDC4B9", "#FFF6E4", "#7A4630", "#5D8C93"
    p = Folk("winifred", "#E9B58D", "#D65B48", hip=.465, wide=.90, head=1.0)
    solid = skull(.99, 1.06, .96)
    front = face(p, solid, (1.05, 1.1, 1.1), True, .65)
    Eyes(p, front, .074, .006, .040, .046, iris="#4F7E97", ink="#1A1613", lash="#5A4038", lashes=2, big=.88, pupil=.70, smile=.55, lid=.90)
    brows(p, front, "#A8958F", [(.028, .082), (.056, .100), (.090, .094), (.118, .066)], .0128)
    mouth(p, front, "grin", .060, -.072, .048)
    wrinkled(p, front)
    mass = blend(.05, egg((0, 1.262, .034), (.222, .184, .204)), egg((.150, 1.16, .045), (.088, .118, .112)), egg((-.150, 1.16, .045), (.088, .118, .112)), egg((0, 1.12, .11), (.168, .130, .102)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 440)
    for i, (path, size) in enumerate((([(-34, 66), (-12, 48), (16, 35), (44, 26)], .044), ([(-36, 66), (-50, 42), (-62, 22), (-72, 0)], .044), ([(-28, 70), (26, 50), (54, 30), (70, 6)], .050))):
        strand(p, mass, path, size, (hair_lit, hair, hair_lit)[i], lift=.007)
    for s in (-1, 1):
        for i, (d, e) in enumerate(((80, 6), (98, -14), (120, 4), (142, -18), (164, 0))):
            strand(p, mass, [(s * (d - 16), e + 40), (s * (d - 2), e + 16), (s * d, e - 10), (s * (d + 6), e - 34)], .050, (hair, hair_lit)[i % 2], lift=.005)
        # The ends curl out and up, as if she had only just climbed out of the cockpit.
        for i, (x, y, z, out) in enumerate(((.178, 1.085, -.045, .060), (.170, 1.050, .070, .072))):
            p.add("head", (hair_lit, hair)[i % 2], lock([(s * (x - .030), y + .060, z), (s * (x + .010), y, z), (s * (x + out * .6), y - .022, z + .010), (s * (x + out), y + .020, z + .018)], .044, .66, 4, 8, X * s, groove=.07), "satin")
    for i, (x, size) in enumerate(((-.120, .044), (-.040, .052), (.045, .052), (.120, .044), (.0, .040))):  # Blown back over the top.
        y = -.35 * x * x / .12 - (.02 if i == 4 else 0)
        p.add("head", (hair_lit, hair)[i % 2], lock([(x * .8, 1.415 + y, -.040), (x, 1.462 + y, .070), (x * 1.15, 1.430 + y, .190), (x * 1.35, 1.395 + y, .262), (x * 1.5, 1.425 + y, .315)], size, .62, 4, 8, Y, root=.5, groove=.10), "satin")
    # Flying goggles, pushed up into the hair.
    shape = grow(mass, .030)
    a = np.linspace(0, 2 * pi, 41)
    q = settle(shape, np.c_[.24 * np.cos(a), 1.318 - .055 * np.sin(a), .22 * np.sin(a) + .03], 30)
    p.add("head", leather, sweep(q, .0185, .0070, 6, slope(shape, q, 2e-3)), "satin")
    for s in (-1, 1):
        at, n = Face.on(shape, (s * .078, 1.352, 0), yaw(-s * .34)).at(0, 0)
        n = unit(n[0] + [0, .10, 0])
        rot = stand(n)
        at = at[0] + n * .006
        p.add("head", leather, turn(A([(.046, -.030), (.066, -.014), (.067, .008), (.060, .016)]), 20, rot, at), "satin")
        p.add("head", GOLD, turn(A([(.060, .012), (.064, .018), (.060, .028), (.050, .028)]), 20, rot, at), "metal")
        p.add("head", lens, turn(A([(.052, .024), (.040, .033), (.020, .037), (0, .038)]), 18, rot, at), "gloss")
        for dx, dy, r in ((-.014, .016, .0110), (.014, -.014, .0060)):
            c = at + rot @ A([dx, .0365, dy])
            p.add("head", "#E9FAF4", skin(egg(c, (r, .0040, r * .55), rot), c - .02, c + .02, .0050, 40), "gloss")
    at, n = Face.on(shape, (0, 1.352, 0)).at(0, 0)
    p.add("head", GOLD, sweep([at[0] + [-.022, 0, .0], at[0] + n[0] * .012, at[0] + [.022, 0, 0]], .0085, .0070, 6, n[0]), "metal")
    # A long blue flying coat with two rows of buttons, and the red scarf from the photograph.
    body = trunk(.92, .96, .012)
    top(p, body, CREAM, tris=420)
    seat(p, body, "#C9A877", .48)
    shape = gown(grow(body, .020), .30, .292, .90, .62)
    gap = lambda y: np.interp(y, [.30, .50, .74, .93], [.070, .030, .010, .085])
    outer = wrap(p, shape, coat, .292, .922, gap, False, .022, 1700,
                 [((s * x, .54, -.10), (s * x * 1.25, .29, -.18), .026, h) for s in (-1, 1) for x, h in ((.15, .012), (.23, -.010))]
                 + [((x, .54, .15), (x * 1.3, .29, .22), .028, h) for x, h in ((-.13, .012), (0, .013), (.13, .012))] + wrinkles(.92)[2:4])
    for s in (-1, 1):
        y = np.linspace(.300, .905, 24)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(24, -.21)], seam, .0085, -.002)
        flank = Face.on(outer, (s * .185, .440, 0), yaw(-s * .60))
        flap = poly([(-.060, .010), (0, .0), (.060, .010), (.060, .048), (-.060, .048)], .010, 3)
        p.add("torso", lit(coat, .14), flank.inlay(tilted(flap, (0, 0), -s * .12), .014, .10, (0, .6), sink=0))
    f = Face.on(outer, (0, 0, 0))
    for y, u in ((.545, .070), (.640, .078), (.735, .088)):
        for s in (-1, 1):
            q, n = f.at(s * u, y)
            button(p, "torso", GOLD, lit(GOLD, -.3), q[0] + n[0] * .004, n[0], .0165)
    a_ = np.radians(np.linspace(-72, 252, 57))
    edge_line(p, outer, np.c_[.30 * np.cos(a_), np.full(57, .302), .25 * np.sin(a_)], seam, .0100, .0)
    q, out = ring_on(grow(outer, .004), (0, .585, 0), n=41)  # A belt, with a brass buckle.
    p.add("torso", leather, loop(q, .0200, .0080, 6, out), "satin")
    at, n = f.at(0, .585)
    rot = np.column_stack([unit(np.cross(Y, n[0])), Y, n[0]])
    buckle(p, "torso", GOLD, (at[0] + n[0] * .016, rot), .050, .046, .0056)
    long_scarf(p, body, red, sun)
    tail(p, [(-.050, .955, .110), (-.110, .940, .190), (-.205, .965, .262), (-.290, .935, .330), (-.372, .985, .385)], russet, sun, (.032, .046, .058))
    # A bundle of letters tied with string in one hand; the other hand is up, telling you about it.
    _, hold = arm(p, 1, (.318, .668, -.070), (.196, .742, -.272), (-.60, .30, -.60), (-.30, .90, .20), coat, "long", leather, (.40, .44, .48, .54), 1.22, .50, .05, 1.0, .98)
    c = hold((-.030, -.100, -.020)) + A([-.010, .034, 0])
    rot = pitch(-1.15) @ spin(.20)
    up = rot @ -Z if (rot @ -Z)[1] > 0 else rot @ Z
    for i, (tone, stamp, du, tw) in enumerate((("#FFF1D2", red, .0, .05), ("#BFE0E6", sun, .004, -.10), ("#FFFAEC", "#4F8F6B", -.004, .09), ("#F8C9A8", "#3F7FA3", .003, -.04))):
        letter(p, "arm_r__Letters", c + up * (i * .0125) + rot @ A([du, 0, 0]), rot @ spin(tw), (.066, .046), tone, stamp)
    for w in ((.072, 0), (0, .052)):
        a = np.linspace(0, 2 * pi, 17)
        x = rot @ (X if w[0] else Y)
        ring = c + up * .019 + np.outer(np.sign(np.cos(a)) * np.abs(np.cos(a))**.35 * max(w), x) + np.outer(np.sign(np.sin(a)) * np.abs(np.sin(a))**.35 * .029, up)
        p.add("arm_r__Letters", russet, loop(ring, .0030, .0030, 5, unit(np.cross(x, up))), "satin")
    arm(p, -1, (-.345, .690, -.060), (-.318, .842, -.215), (-.20, .90, -.25), (.35, .15, -1), coat, "long", leather, (.10, .12, .20, .34), 1.22, .15, .12, 1.0, .98)
    for s in (-1, 1):
        leg(p, s, "#C9A877", leather, "#35231D", "#B97A4B", GOLD, lit(leather, .15), tall=.25, low=.235, cuff_high=.040, wide=.98, r=.98, laced=False, stitch=lit("#C9A877", -.3))
    return p


# ---------------------------------------------------------------- Alf Tranter, who ran an elevator

def alf():
    duffle, seam, maroon, teal = "#D39A4C", "#8F5F2A", "#8C2F3C", "#2F8C8A"
    hair, hair_lit, wool = "#E9E1D8", "#FFFAF1", "#4E5366"
    p = Folk("alf", "#F4BE9B", "#E3604F", hip=.415, wide=1.06, head=1.03, nod=(0, -.020, -.040), bow=.05)
    solid = skull(1.06, 1.12, 1.02)
    front = face(p, solid, (1.45, 1.25, 1.35), True, .95)
    Eyes(p, front, .074, .006, .037, .042, iris="#5E7B4A", ink="#17120D", lash="#6A4A3C", lashes=0, big=.90, pupil=.72, smile=.45, lid=.88)
    brows(p, front, hair, [(.026, .078), (.056, .098), (.092, .092), (.124, .060)], .0200)
    mouth(p, front, "grin", .048, -.086, .034)
    wrinkled(p, front, 1.1, False)
    mass = blend(.05, egg((0, 1.222, .036), (.218, .150, .190)), egg((0, 1.13, .09), (.190, .118, .110)))
    cap_of_hair(p, mass, blend(.05, FACE_WINDOW, egg((0, 1.20, -.15), (.30, .20, .13))), hair, 320)
    for s in (-1, 1):
        for i, d in enumerate((84, 104, 126, 148, 172)):
            strand(p, mass, [(s * (d - 6), 16), (s * d, -6), (s * (d + 3), -28), (s * (d + 8), -46)], .044, (hair_lit, hair)[i % 2], lift=.004)
        # Two big white side whiskers, combed forward.
        q, n = front.at(A([.150, .156, .140, .112]) * s, A([.050, .000, -.050, -.088]))
        q = q + n * .004
        puffs = [egg(c, (r, r * 1.15, r * .9)) for c, r in zip(q, (.026, .036, .042, .032))]
        fluff = lambda v: blend(.03, *puffs)(v) + .0035 * np.sin(v[:, 1] * 95 + 22 * np.abs(v[:, 0])) * np.sin(v[:, 2] * 60)
        p.add("head", hair_lit, skin(fluff, q.min(0) - .07, q.max(0) + .07, .0085, 700), "satin")
    # The cap of his old uniform, with the brass nine of the top floor.
    c = A([0, 1.352, .022])
    lean = pitch(.14)
    rows = []
    a = np.linspace(0, 2 * pi, 40, endpoint=False)
    for h, r in ((-.034, .222), (-.038, .232), (.030, .232), (.040, .236), (.066, .262), (.084, .262), (.098, .236), (.106, .150), (.108, .050)):
        rows.append(np.c_[r * np.cos(a), np.full(40, h) + .016 * (h > .05) * -np.sin(a), r * np.sin(a) * .95] @ lean.T + c)
    rows.append(np.repeat((A([[0, .109, 0]]) @ lean.T + c), 40, 0))
    p.add("head", maroon, sheet(rows, True, None, lean @ Y, c), "cloth")
    for h, r, t in ((-.030, .234, .0060), (.030, .234, .0060)):
        p.add("head", GOLD, loop(np.c_[r * np.cos(a), np.full(40, h), r * np.sin(a) * .95] @ lean.T + c, t, t, 6, Y), "metal")
    for s in (-1, 1):
        p.add("head", GOLD, skin(ball(c + lean @ A([s * .222, -.004, -.060]), .0150), c + lean @ A([s * .222, -.004, -.060]) - .03, c + lean @ A([s * .222, -.004, -.060]) + .03, .0080, 60), "metal")
    b = np.linspace(.20, pi - .20, 17)
    p.add("head", "#33242B", cloth(A([np.c_[.226 * k * np.cos(b), np.full(17, 1.338 + d), -.010 - .212 * k * np.sin(b)] for k, d in ((.96, .006), (1.05, .000), (1.13, -.010), (1.18, -.020))]), .012), "gloss")
    at = c + lean @ A([0, .002, -.224])
    p.add("head", GOLD, turn(A([(0, -.004), (.034, -.004), (.036, .004), (.030, .008), (0, .009)]), 20, stand(lean @ -Z), at), "metal")
    t = np.linspace(0, 2 * pi, 15)
    nine = np.r_[np.c_[.0095 * np.cos(t), .008 + .0095 * np.sin(t)], [(.0090, -.004), (.0040, -.019)]]
    p.add("head", maroon, sweep(at + np.c_[-nine[:, 0], nine[:, 1], np.full(len(nine), -.0105)], .0034, .0024, 5, -Z), "satin")
    # A camel duffle coat with wooden toggles.
    body = trunk(1.06, 1.04, .040, .020)
    top(p, body, wool, tris=420, folds=[])
    shape = gown(grow(body, .020), .33, .300, .92, .60)
    gap = lambda y: np.interp(y, [.33, .74, .93], [.006, .006, .080])
    outer = wrap(p, shape, duffle, .325, .925, gap, False, .024, 1600,
                 [((s * x, .54, -.10), (s * x * 1.2, .32, -.18), .026, h) for s in (-1, 1) for x, h in ((.17, .010), (.24, -.009))] + wrinkles(1.06)[2:4])
    f = Face.on(outer, (0, 0, 0))
    for s in (-1, 1):
        flank = Face.on(outer, (s * .165, .455, 0), yaw(-s * .45))
        box = poly([(-.062, -.062), (.062, -.062), (.062, .050), (-.062, .050)], .014, 3)
        p.add("torso", lit(duffle, .05), flank.inlay(box, .015, .10, (0, .5, .8)))
        p.add("torso", seam, flank.stitches(closed(box * .86), .0022, .3, .016, .0155))
        p.add("torso", lit(duffle, .14), flank.inlay(poly([(-.066, .016), (.066, .016), (.066, .058), (-.066, .058)], .010, 3), .023, .10, (0, .6), sink=0))
    y = np.linspace(.335, .885, 24)
    edge_line(p, outer, np.c_[np.full(24, .030), y, np.full(24, -.21)], seam, .0050, .001)
    for y in (.480, .590, .700, .810):
        q, n = f.at(A([-.062, -.024, .020, .066]), A([y, y + .004, y + .004, y]))
        p.add("torso", "#5B3A2A", sweep(q + n * .005, .0055, .0045, 6, n.mean(0)), "satin")
        q, n = f.at(A([-.004, .004, .012]), A([y - .026, y + .004, y + .034]))
        p.add("torso", "#F0C98A", sweep(smooth_path(q + n * .014, 3), A([.007, .0115, .0125, .0125, .0125, .0115, .007]), None, 8, n.mean(0)), "satin")
    a_ = np.radians(np.linspace(0, 360, 49))
    edge_line(p, outer, np.c_[.31 * np.cos(a_), np.full(49, .335), .26 * np.sin(a_)], seam, .0095, .0)
    hood = blend(.03, egg((0, .905, .185), (.150, .070, .075)), egg((0, .860, .215), (.095, .085, .045)))
    p.add("torso", duffle, skin(hood, (-.22, .74, .06), (.22, 1.02, .32), .0125, 260))
    # The scarf his daughter knitted: too long, and striped.
    long_scarf(p, body, teal, CREAM)
    for x0, x1, low in ((-.050, -.082, .585),):
        q = [(x0, .960, -.135), (x1, .915, -.205), (x1 - .006, .830, -.250), (x1 - .004, .710, -.268), (x1 - .002, low, -.272)]
        tail(p, q, teal, CREAM, (.036, .046, .052))
        path = smooth_path(q, 4)
        for k in (5, 8, 11, 14):
            if k < len(path) - 1:
                w = np.interp(k / len(path), [0, .3, 1], (.036, .046, .052))
                p.add("torso", (CREAM, "#F2A65A")[k % 2], sweep([path[k] + [-w * .98, 0, -.008], path[k] + [0, 0, -.014], path[k] + [w * .98, 0, -.012]], .0130, .0060, 6, -Z))
    # The flask, on a strap.
    c = A([.302, .520, -.030])
    p.add("torso", "#3F7F92", turn(A([(0, -.100), (.044, -.100), (.050, -.092), (.050, .052), (.044, .064), (.034, .070)]), 18, np.eye(3), c), "gloss")
    for v in (-.060, .030):
        p.add("torso", CREAM, turn(A([(.0500, v), (.0530, v + .002), (.0530, v + .014), (.0500, v + .016)]), 18, np.eye(3), c), "satin")
    p.add("torso", "#E9D3A4", turn(A([(.034, .066), (.040, .068), (.040, .104), (.034, .110), (0, .112)]), 16, np.eye(3), c), "satin")
    q = smooth_path([(.285, .580, -.085), (.170, .690, -.215), (-.020, .815, -.225), (-.120, .890, -.120), (-.140, .935, .0), (-.050, .850, .17), (.140, .680, .22), (.285, .580, .035)], 5)
    shell_ = grow(outer, .010)
    near = settle(shell_, q, 30)
    k = np.minimum(1, np.minimum(np.arange(len(q)), np.arange(len(q))[::-1]) / 3)[:, None]
    q = q + (near - q) * k
    p.add("torso", "#5B3A2A", sweep(q, .0120, .0055, 6, slope(shell_, q, 2e-3)), "satin")
    # One hand on the walking stick, and the other raised to his cap's height to say good day.
    grip_at = A([.345, .520, -.245])
    arm(p, 1, (.372, .655, -.030), grip_at + [.006, .066, .064], (-.10, -.34, -.90), (-.20, -1, .1), duffle, "long", teal, (.58, .60, .64, .68), 1.30, .55, .04, 1.10, 1.08)
    lift = -p.up
    stick = smooth_path([(.375, .012 + lift, -.300), (.362, .25, -.275), (.350, .45, -.252), grip_at], 3)
    p.add("arm_r__Stick", "#8A5A33", sweep(stick, .0155, .0155, 9, X), "satin")
    p.add("arm_r__Stick", "#2E2723", turn(A([(0, 0), (.021, 0), (.023, .008), (.021, .038), (.014, .040)]), 12, np.eye(3), (.375, lift, -.300)), "satin")
    p.add("arm_r__Stick", GOLD, turn(A([(.014, 0), (.022, .002), (.022, .024), (.014, .026)]), 12, np.eye(3), (.351, .440, -.253)), "metal")
    p.add("arm_r__Stick", "#6B4226", sweep(smooth_path([grip_at + [0, -.045, .068], grip_at + [0, -.022, .046], grip_at, grip_at + [0, -.010, -.054], grip_at + [0, -.042, -.070]], 4), A([.016] + [.0235] * 15 + [.015]), None, 9, X), "satin")
    arm(p, -1, (-.432, .735, -.050), (-.392, .905, -.165), (-.16, .95, -.12), (.25, .05, -1), duffle, "long", teal, (.06, .06, .08, .14), 1.30, .10, .10, 1.10, 1.08)
    for s in (-1, 1):
        leg(p, s, wool, "#6B3F2A", "#2C201B", "#B97A4B", GOLD, teal, tall=.17, low=.165, shoe=1.08, wide=1.06, r=1.0, stitch=lit(wool, .35))
    return p


# ---------------------------------------------------------------- Imogen Vale, who paints Mars

def imogen():
    denim, cream, stripe, coral = "#50689A", "#FFF0D6", "#E2694F", "#F2B53C"
    hair, hair_lit = "#6E2B2B", "#A5443A"
    p = Folk("imogen", "#C98A5E", "#CC5A46", hip=.515, wide=.94, head=.99)
    solid = skull(.99, 1.0, .98)
    front = face(p, solid, (1.05, 1.0, 1.05), True, .70, "#9C5B36", GOLD)
    Eyes(p, front, .075, .008, .044, .051, iris="#4A7A55", ink="#150F0B", lash="#2A1513", lashes=3, big=.90, pupil=.70, smile=.12)
    brows(p, front, lit(hair, -.25), [(.026, .084), (.055, .099), (.090, .092), (.118, .068)], .0145)
    mouth(p, front, "grin", .054, -.074, .042)
    tip = np.concatenate([b[2] for b in p.bits if b[0] == "head" and b[1] == "skin"]) - [0, p.up, 0]
    tip = tip[tip[:, 2].argmin()] + [.004, .010, .002]  # Blue paint on the nose, and orange on one cheek.
    p.add("head", "#4FB0CE", skin(egg(tip, (.0150, .0110, .0060), pitch(.35)), tip - .03, tip + .03, .0050, 90), "satin")
    for u, v, w, h, tone in ((.112, -.040, .020, .010, "#F58A3C"), (.096, -.058, .009, .006, "#F58A3C")):
        p.add("head", tone, front.inlay(oval((u, v), w, h, 14, .3), .0035, .05, (0, .6), bulge=.001), "satin")
    # Big dark red curls under a yellow kerchief.
    mass = blend(.05, egg((0, 1.262, .040), (.226, .184, .206)), egg((.160, 1.15, .060), (.100, .130, .120)), egg((-.160, 1.15, .060), (.100, .130, .120)), egg((0, 1.10, .130), (.180, .150, .108)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 440)
    spots = [(d, 33) for d in (-52, -28, 2, 30, 54)] + [(s * d, e) for s in (-1, 1) for d, e in ((74, 14), (80, -12), (86, -38), (104, 2), (108, -26), (114, -50), (132, 6), (136, -20), (144, -46), (164, -4), (168, -32))]
    spots += [(d, 26) for d in range(96, 270, 29)]
    for i, at in enumerate(spots):
        q, n = lay(mass, [at], .010)
        p.add("head", (hair_lit, hair)[i % 2], snail(q[0], n[0], .066 + .006 * (i % 3), 1 if i % 3 else -1, i * 1.7, 1.25, 12, 5), "satin")
    for s in (-1, 1):
        for i, (x, y, z) in enumerate(((.176, 1.085, -.070), (.214, 1.060, .010), (.196, 1.020, .100), (.110, .985, .170))):
            p.add("head", (hair, hair_lit)[i % 2], ringlet(A([s * x, y, z]), A([s * (x + .018), y - .150 + .012 * i, z + .012]), .020, .024, 1.9, i * 1.3, s), "satin")
    kerchief(p, mass, coral, cream)
    # A striped jersey with the sleeves pushed up, and dungarees that were once all blue.
    body = trunk(.95, .95)
    top(p, body, cream, tris=640)
    bands(p, body, stripe, (.650, .705, .760, .815, .870), .0120)
    t = np.linspace(0, 2 * pi, 25)
    p.add("torso", stripe, loop(np.c_[.100 * np.cos(t), .930 + .006 * np.sin(t), .094 * np.sin(t) + .004], .021, .017, 8))
    dungarees(p, body, denim)
    seat(p, body, denim, .50)
    f = Face.on(grow(body, .018), (0, .70, 0))
    for u, v, w, h, tone in ((-.082, -.068, .020, .014, "#F58A3C"), (-.060, -.092, .010, .008, "#F58A3C"), (.088, -.090, .017, .013, "#4FB0CE"), (.078, .052, .012, .010, "#F7D774"), (-.090, .030, .010, .012, "#E2694F")):
        p.add("torso", tone, f.inlay(oval((u, v), w, h, 14, u * 9), .0050, .06, (0, .6), bulge=.001), "satin")
    # A loaded palette on one arm and a brush in the other hand.
    _, hold = arm(p, -1, (-.318, .672, -.070), (-.222, .722, -.262), (.50, .10, -.80), (.10, 1, .15), cream, "rolled", stripe, (.30, .34, .38, .44), 1.26, .60, .05, 1.10, 1.06)
    c = hold((.006, -.080, -.040)) + A([0, .046, 0])
    rot = spin(.14) @ pitch(-.20)
    o = poly([(-.150, -.030), (-.110, -.098), (.010, -.112), (.120, -.080), (.150, .010), (.100, .092), (-.020, .104), (-.062, .050), (-.118, .046)], .040, 5)
    g = [np.c_[o[:, 0] * k, np.full(len(o), h), o[:, 1] * k] @ rot.T + c for k, h in ((.02, -.008), (.95, -.008), (1, -.003), (1, .004), (.96, .008), (.02, .008))]
    p.add("arm_l__Palette", "#D59A5C", sheet(g, True, None, None, c), "satin")
    for i, (x, z, r, tone) in enumerate(((-.100, -.050, .022, "#C9432F"), (-.052, -.080, .024, "#F58A3C"), (.006, -.084, .022, "#F7B64A"), (.062, -.066, .023, "#FFF6E0"), (.104, -.026, .021, "#4FB0CE"), (.106, .030, .020, "#7A4A6B"), (.050, .020, .030, "#E9824A"))):
        q = c + rot @ A([x, .010, z])
        p.add("arm_l__Palette", tone, skin(egg(q, (r, .011, r * .86), rot), q - .045, q + .045, .0085, 90), "gloss")
    _, hold = arm(p, 1, (.345, .690, -.085), (.262, .858, -.262), (-.25, .62, -.66), (-.80, .10, -.50), cream, "rolled", stripe, (.66, .70, .74, .78), 1.26, .66, .04, 1.14, 1.10)
    c = hold((-.046, -.086, -.006))
    way = unit(A([-.34, .80, -.42]))
    p.add("arm_r__Brush", "#B97A4B", sweep(smooth_path([c - way * .150, c - way * .05, c + way * .070, c + way * .120], 3), A([.0050, .0075, .0095, .0105, .0110, .0105, .0095, .0085, .0080, .0085])[:10], None, 8, X), "satin")
    p.add("arm_r__Brush", "#E3DED2", turn(A([(.0095, 0), (.0115, .002), (.0135, .034), (.0110, .038)]), 12, stand(way), c + way * .112), "metal")
    p.add("arm_r__Brush", "#3F2A26", lock([c + way * .140, c + way * .172, c + way * .196], .0165, .8, 3, 8, Z, root=.8, belly=.3), "satin")
    p.add("arm_r__Brush", "#F58A3C", lock([c + way * .165, c + way * .192, c + way * .214], .0165, .8, 3, 8, Z, root=.8, belly=.3), "gloss")
    for s in (-1, 1):
        leg(p, s, denim, "#E2694F", "#FFF0D6", lit("#E2694F", .3), cream, lit(denim, .30), tall=.19, low=.205, cuff_high=.060, wide=1.02, r=1.06, stitch=lit(denim, .45))
    return p


# ---------------------------------------------------------------- what they bring along

P = "prop"


def prop(name):
    return Person(name, {P: (0, 0, 0)})


def far_easel():
    """Three wooden legs, a picture of Mars that is nearly done, and a box of paints on the ground."""
    p = prop("far_easel")
    wood, dark = "#C98F55", "#8A5A33"
    for a, b in (((-.30, 0, -.06), (-.05, 1.50, .10)), ((.30, 0, -.06), (.05, 1.50, .10)), ((0, 0, .52), (0, 1.44, .12))):
        p.add(P, wood, sweep(smooth_path([a, (A(a, float) + b) / 2, b], 3), .024, .018, 8, Z), "satin")
        p.add(P, dark, turn(A([(0, 0), (.030, 0), (.032, .010), (.028, .050), (.020, .054)]), 10, np.eye(3), a), "satin")
    p.add(P, dark, sweep([(-.36, .610, -.045), (0, .610, -.045), (.36, .610, -.045)], .020, .034, 8, Y), "satin")
    p.add(P, GOLD, skin(ball((0, 1.47, .095), .030), (-.05, 1.42, .04), (.05, 1.52, .15), .010, 80), "metal")
    lean = pitch(.11)
    at = A([0, .985, -.030])
    _, f = plate(p, P, at, lean, (.350, .345), .020, "#FFF3DA", round_=.010)
    sky = poly([(-.318, -.312), (.318, -.312), (.318, .312), (-.318, .312)], .020, 3)
    p.add(P, "#3B3358", f.inlay(sky, .0215, .04, (0, .6)), "satin")
    # Mars in broad strokes: each strip its own orange, and a bare patch where she has still to paint.
    R, mid = .250, A([.020, -.020])
    tones = ["#F9C27A", "#F2A65A", "#E98745", "#D96E38", "#EE9450", "#C9592F", "#B04A2C", "#8E3B2C"]
    edges = np.linspace(-1, 1, len(tones) + 1)
    for i, tone in enumerate(tones[::-1]):
        lo, hi = edges[i], edges[i + 1]
        u = np.linspace(lo, hi, 7)
        w = np.sqrt(np.clip(1 - u**2, 0, 1))
        wave = .035 * np.sin(np.linspace(-3, 3, 13))
        low_x, high_x = np.linspace(-1, 1, 13) * np.sqrt(max(1 - lo**2, 1e-4)), np.linspace(-1, 1, 13) * np.sqrt(max(1 - hi**2, 1e-4))
        inner = lambda x, e: np.clip(e + np.interp(x, np.linspace(-1, 1, 13), wave) * (abs(e) < .99), -np.sqrt(np.clip(1 - x**2, 0, 1)), np.sqrt(np.clip(1 - x**2, 0, 1)))
        o = np.r_[np.c_[low_x, inner(low_x, lo)], np.c_[w[1:-1], u[1:-1]], np.c_[high_x, inner(high_x, hi)][::-1], np.c_[-w[1:-1], u[1:-1]][::-1]]
        p.add(P, tone, f.inlay(mid + o * R, .0250 + .0008 * (i % 2), .03, (0, .6)), "satin")
    p.add(P, "#FFF6E6", f.inlay(oval(mid + [.010, R * .93], .070, .020, 16), .0275, .03, (0, .6)), "satin")
    for u, v, w, h, tone in ((-.07, .05, .050, .020, "#A8452B"), (.10, -.06, .070, .022, "#8E3B2C"), (-.05, -.13, .040, .014, "#F9C27A"), (.03, .13, .060, .012, "#FFD79A")):
        p.add(P, tone, f.inlay(oval(mid + [u, v], w, h, 16, .2), .0275, .03, (0, .6)), "satin")
    for u, v, r in ((-.255, .240, .010), (.255, .205, .008), (-.265, -.215, .008), (.270, -.235, .011), (-.280, .060, .007), (.215, .285, .007)):
        p.add(P, "#FFF6E6", f.inlay(oval((u, v), r, r, 10), .0245, .03, (0, .6)), "satin")
    for s in (-1, 1):
        q, n = f.at(s * .15, -.335)
        p.add(P, GOLD, skin(ball(q[0] - Z * .035, .014), q[0] - Z * .035 - .03, q[0] - Z * .035 + .03, .0085, 60), "metal")
    # The paint box, open, with its tubes, and a jar of brushes.
    c = A([.62, .0, -.16])
    turn_ = yaw(-.35)
    at = lambda q: A(q, float) @ turn_.T + c
    p.add(P, "#7A4630", skin(block(at((0, .050, 0)), (.170, .050, .115), .016, turn_), c - [.25, .02, .25], c + [.25, .13, .25], .0125, 320), "satin")
    p.add(P, "#F3DDB4", skin(block(at((0, .096, 0)), (.150, .010, .096), .006, turn_), c + [-.25, .06, -.25], c + [.25, .13, .25], .0100, 200), "satin")
    lid = turn_ @ pitch(-.30)
    p.add(P, "#7A4630", skin(block(at((0, .195, .150)), (.170, .110, .014), .010, lid), c + [-.3, .04, -.1], c + [.3, .36, .35], .0125, 260), "satin")
    for i, tone in enumerate(("#C9432F", "#F58A3C", "#F7B64A", "#FFF6E0", "#4FB0CE", "#4F8F6B", "#7A4A6B")):
        x = -.126 + i * .042
        p.add(P, tone, sweep([at((x, .118, -.070)), at((x, .118, 0)), at((x, .114, .062))], A([.0150, .0165, .0120]), .0110, 8, Y), "gloss")
        p.add(P, "#3A2A33", turn(A([(0, 0), (.0080, 0), (.0080, .016), (0, .018)]), 8, stand(turn_ @ -Z), at((x, .118, -.070))), "satin")
    c = A([.36, 0, -.34])
    p.add(P, "#BFE0E6", turn(A([(0, .002), (.050, .002), (.056, .010), (.056, .120), (.050, .126), (.047, .118), (.047, .080), (0, .080)]), 18, np.eye(3), c), "gloss")
    for i, (x, z, tone) in enumerate(((.03, .01, "#F58A3C"), (-.03, .02, "#4FB0CE"), (.0, -.035, "#FFF6E0"), (-.02, -.01, "#C9432F"))):
        top_ = c + A([x * 2.0, .250 + .014 * i, z * 2.0])
        p.add(P, ("#B97A4B", "#8A5A33")[i % 2], sweep([c + [x * .5, .05, z * .5], top_], .0070, .0070, 6, X), "satin")
        p.add(P, tone, lock([top_ - [0, .004, 0], top_ + [0, .022, 0], top_ + [x * .2, .046, 0]], .0150, .8, 3, 7, Z, root=.8, belly=.3), "gloss")
    return p


def far_mail():
    """A full canvas mailbag, open at the top, with two parcels and a few letters laid out beside it."""
    p = prop("far_mail")
    canvas, dark = "#E0BC7C", "#8A5A33"
    sag = lambda q: blend(.08, egg((0, .20, 0), (.300, .215, .235)), egg((.015, .40, .0), (.235, .200, .185)))(q)
    bag = cut(.020, keep(.012, sag, lambda q: -q[:, 1] + .004, lambda q: q[:, 1] - .540), egg((.015, .62, 0), (.175, .170, .130)))
    p.add(P, canvas, skin(creased(bag, [((-.20, .42, -.16), (.16, .30, -.24), .030, .016), ((.20, .44, -.12), (.05, .22, -.25), .028, -.014), ((-.24, .26, -.12), (.10, .14, -.26), .030, .014)]), (-.36, -.02, -.30), (.36, .60, .30), .0160, 1100), "cloth")
    a = np.linspace(0, 2 * pi, 33)
    p.add(P, dark, loop(np.c_[.015 + .198 * np.cos(a), .535 + .012 * np.sin(a * 3), .152 * np.sin(a)], .017, .015, 7), "satin")
    for t in np.linspace(0, 2 * pi, 8, endpoint=False):
        at = A([.015 + .214 * cos(t), .528, .168 * sin(t)])
        p.add(P, GOLD, skin(ball(at, .0140), at - .03, at + .03, .0085, 50), "metal")
    f = Face.on(bag, (0, .255, 0))
    p.add(P, "#3F7FA3", f.inlay(oval((.0, .0), .092, .070, 28), .006, .10, (0, .6)), "satin")
    env = poly([(-.055, -.036), (.055, -.036), (.055, .036), (-.055, .036)], .006, 2)
    p.add(P, CREAM, f.inlay(env, .010, .08, (0, .6)), "satin")
    p.add(P, "#CF4632", f.line([(-.052, .032), (0, -.006), (.052, .032)], .0045, .0120, 5), "satin")
    tones = ("#FFF1D2", "#BFE0E6", "#FFFAEC", "#F8C9A8", "#FFF1D2", "#D8E6B8", "#FFFAEC")
    for i, tone in enumerate(tones):
        x = -.120 + i * .043
        letter(p, P, A([x, .545 + .030 * sin(i * 2.3), -.052 + .034 * (i % 3)]), yaw(.25 * sin(i * 1.7)) @ spin(.30 * sin(i * 2.9)), (.064, .085), tone, ("#CF4632", "#F6A03E", "#3F7FA3")[i % 3])
    for c, half, rot, tone, tie in ((A([.47, .095, -.02]), (.145, .095, .110), yaw(.30), "#C98F5B", "#CF4632"), (A([.455, .255, -.01]), (.095, .065, .080), yaw(-.15), "#E7C79A", "#3F7FA3"), (A([-.455, .070, -.08]), (.120, .070, .100), yaw(-.40), "#F3DDB4", "#4F8F6B")):
        p.add(P, tone, skin(block(c, half, .012, rot), c - .22, c + .22, .0120, 260), "satin")
        for axis in (0, 2):
            w, h = half[axis] + .003, half[1] + .003
            x = rot @ (X if axis == 0 else Z)
            ring = A([(w, h), (-w, h), (-w, -h), (w, -h), (w, h)], float)
            p.add(P, tie, sweep(c + np.outer(ring[:, 0], x) + np.outer(ring[:, 1], Y), .0055, .0055, 6, rot @ (Z if axis == 0 else X)), "satin")
        bow_tie(p, P, tie, c + Y * (half[1] + .014), rot @ pitch(1.35), .046, tails=True)
    for i, (x, z, r) in enumerate(((-.30, -.36, .2), (-.12, -.40, -.3), (.07, -.38, .12), (.24, -.33, -.2))):  # Sorted so far.
        letter(p, P, A([x, .012, z]), yaw(r) @ pitch(-pi / 2), (.066, .046), tones[i + 1], ("#CF4632", "#3F7FA3")[i % 2])
    return p


def far_flask():
    """A flat stone to sit by with a flask of tea and two cups on a checked cloth, and the little pile of stones he starts from."""
    p = prop("far_flask")
    rock = lambda c, half, k: lambda q: egg(c, half)(q) + .014 * np.sin(q[:, 0] * 13 + k) * np.sin(q[:, 1] * 17 + k * 2) * np.sin(q[:, 2] * 15 + k)
    slab = keep(.030, rock(A([0, .11, 0]), (.420, .300, .300), 1.0), lambda q: q[:, 1] - .300 - .02 * q[:, 0], lambda q: -q[:, 1])
    p.add(P, "#9A8D97", skin(slab, (-.50, -.02, -.40), (.50, .40, .40), .0200, 760), "cloth", lambda q, n: .90 + .16 * n[:, 1].clip(0) + .06 * np.sin(q[:, 0] * 9 + q[:, 2] * 7))
    n_ = 9
    for i in range(n_):  # The cloth, in two colors.
        for j in range(7):
            x, z = -.225 + i * .050, -.150 + j * .050
            o = A([(x, z), (x + .050, z), (x + .050, z + .050), (x, z + .050)])
            y = .306 + .02 * o[:, 0] + .003 * np.sin(o[:, 0] * 22) + .003 * np.sin(o[:, 1] * 25)
            pos = np.c_[o[:, 0], y, o[:, 1]]
            p.add(P, ("#CF4632", "#FFF0D6")[(i + j) % 2], (pos, np.tile(Y, (4, 1)).astype(float), A([[0, 2, 1], [0, 3, 2]])), "cloth")
    c = A([.085, .312, .050])
    p.add(P, "#3F7F92", turn(A([(0, 0), (.052, 0), (.058, .008), (.058, .180), (.050, .196), (.040, .202)]), 20, np.eye(3), c), "gloss")
    for v in (.040, .140):
        p.add(P, CREAM, turn(A([(.0580, v), (.0615, v + .002), (.0615, v + .016), (.0580, v + .018)]), 20, np.eye(3), c), "satin")
    p.add(P, "#E9D3A4", turn(A([(.036, .198), (.046, .200), (.046, .240), (.040, .248), (0, .250)]), 18, np.eye(3), c), "satin")
    for c, tone in ((A([-.060, .308, -.040]), "#F2B53C"), (A([-.150, .306, .055]), "#F58A6A")):
        p.add(P, tone, turn(A([(0, .002), (.030, .002), (.036, .008), (.042, .070), (.039, .074), (.036, .068), (.034, .056)]), 18, np.eye(3), c), "gloss")
        p.add(P, "#8A4A22", turn(A([(.035, .056), (.02, .058), (0, .058)]), 14, np.eye(3), c), "gloss")
        a = np.linspace(-1.3, 1.3, 9)
        p.add(P, tone, sweep(np.c_[c[0] - .038 - .024 * np.cos(a), c[1] + .038 + .022 * np.sin(a), np.full(9, c[2])], .0070, .0070, 6, Z), "gloss")
    y = 0.0
    for k, (r, h, tone) in enumerate(((.150, .075, "#8C7F8D"), (.115, .060, "#A79AA2"), (.088, .050, "#7D7080"), (.060, .040, "#B5A7AC"), (.036, .030, "#CF4632"))):
        c = A([.62 + .012 * sin(k * 2.2), y + h * .86, -.10 + .012 * cos(k * 3.1)])
        p.add(P, tone, skin(rock(c, (r, h, r * .84), k + 2.0), c - r * 1.3, c + r * 1.3, .0130 if r > .07 else .0085, 260 if r > .07 else 120), "cloth", lambda q, n: .92 + .14 * n[:, 1].clip(0))
        y += h * 1.66
    return p


def far_parcels():
    """Three crates of parcels on a hand cart's board, each with its label, and a list on a clip."""
    p = prop("far_parcels")
    for c, half, rot, tone in ((A([0, .175, 0]), (.290, .165, .220), yaw(.0), "#C98F55"), (A([.03, .480, .01]), (.225, .130, .180), yaw(.18), "#DDB377"), (A([-.53, .130, .03]), (.190, .125, .175), yaw(-.22), "#B97A4B")):
        board(p, P, c, A(half) - .010, lit(tone, -.28), rot)
        rows = 3 if half[1] > .14 else 2
        for side in range(4):
            r = rot @ yaw(side * pi / 2)
            w, d = (half[0], half[2]) if side % 2 == 0 else (half[2], half[0])
            for i in range(rows):
                y = -half[1] + (i + .5) * 2 * half[1] / rows
                q = c + r @ A([0, y, -d + .004])
                board(p, P, q, (w - .004, half[1] / rows - .005, .012), lit(tone, .05 * (i % 2)), r)
            for s in (-1, 1):
                q = c + r @ A([s * (w - .020), 0, -d - .006])
                board(p, P, q, (.024, half[1], .012), lit(tone, -.14), r)
        for i in range(4):
            z = -half[2] + (i + .5) * half[2] / 2
            q = c + rot @ A([0, half[1] - .006, z])
            board(p, P, q, (half[0] + .004, .012, half[2] / 4 - .005), lit(tone, .10 if i % 2 else .02), rot)
        _, f = plate(p, P, c + rot @ A([.0, .010, -half[2] - .024]), rot, (.080, .056), .005, "#FFF6DF", round_=.006)
        for v in (.022, .002, -.018):
            p.add(P, "#8C7A66", f.line([(-.056, v), (0, v), (.050 - .04 * (v < 0), v)], .0034, .0058, 4), "satin")
        p.add(P, "#CF4632", f.inlay(oval((.052, -.026), .014, .014, 14), .0068, .03, (0, .6)), "satin")
    at = A([.03, .636, -.03])
    f, _ = plate(p, P, at, yaw(.45) @ pitch(-1.35), (.090, .120), .009, "#5F4A3C", round_=.010)
    f, _ = plate(p, P, at + [0, .011, 0], yaw(.45) @ pitch(-1.35), (.078, .104), .004, "#FFF6DF", round_=.004)
    for i in range(6):
        p.add(P, "#8C7A66", f.line([(-.040, .070 - i * .026), (0, .070 - i * .026), (.056, .070 - i * .026)], .0030, .0050, 4), "satin")
        p.add(P, "#4F8F6B", f.inlay(oval((-.058, .070 - i * .026), .0080, .0080, 8), .0060, .03, (0, .6)), "satin")
    return p


MAKERS = [winifred, alf, imogen, far_easel, far_mail, far_flask, far_parcels]

if __name__ == "__main__":
    asked = [a for a in sys.argv[1:] if not a.startswith("-")]
    for make in MAKERS:
        if not asked or make.__name__ in asked:
            made = make()
            if P in made.joints:  # A thing on the ground: nothing of it may reach below.
                for bit in made.bits:
                    bit[2][:, 1] = np.maximum(bit[2][:, 1], 0)
            made.write(standing=P not in made.joints)
