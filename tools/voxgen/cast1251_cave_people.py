"""Slice 1251: four more people one sometimes meets underground, so that no cave always has the same visitor.

    python tools/voxgen/cast1251_cave_people.py [name ...]

Made from slice 503's pieces of clothing and hair, each with a build, hair and clothes of their own."""


from cute503_truck_people import *
from cast1054_cave_people import crows_feet, stand
from cast1081_far_people import wrinkled


def beard(p, solid, color, thick, rough=.0, tris=900):
    """A beard that grows out of the cheeks and the chin, up to the ears, and leaves the mouth free."""
    line = lambda x: 1.18 + np.interp(np.abs(x), [0, .034, .066, .100, .140, .178], [-.110, -.108, -.092, -.062, -.018, .034])
    skin_ = grow(solid, thick)

    def f(q):
        hair = skin_(q) + rough * np.sin(q[:, 0] * 90) * np.sin(q[:, 1] * 80 + 30 * q[:, 2])
        edge = np.maximum((q[:, 1] - line(q[:, 0])) * .75, (q[:, 2] - .030) * .9)
        k = thick * 1.2  # A round edge.
        h = np.maximum(k - np.abs(hair - edge), 0) / k
        return np.maximum(hair, edge) + h * h * k * .25
    p.add("head", color, skin(f, (-.27, .90, -.27), (.27, 1.24, .08), .0095, tris), "satin")


# ---------------------------------------------------------------- Marit Solberg, who sailed a ferry

def marit():
    oil, seam, wool, wool_dark, navy, red = "#F4B62F", "#B97A1B", "#E9DCC3", "#3F5F83", "#33445F", "#D2503C"
    hair, hair_lit = "#D8D3CC", "#FFFAEE"
    p = Folk("marit", "#EDB48E", "#DA5F4C", hip=.445, wide=1.04, head=1.02)
    solid = skull(1.04, 1.10, 1.02)
    front = face(p, solid, (1.15, 1.1, 1.15), True, .85)
    Eyes(p, front, .074, .007, .039, .045, iris="#4B87A6", ink="#15130F", lash="#6B5346", lashes=2, big=.90, pupil=.70, smile=.40, lid=.92)
    brows(p, front, "#B7ADA4", [(.027, .080), (.056, .098), (.090, .092), (.118, .066)], .0140)
    mouth(p, front, "grin", .056, -.078, .040)
    wrinkled(p, front)
    mass = blend(.05, egg((0, 1.248, .034), (.220, .174, .200)), egg((.148, 1.15, .040), (.086, .116, .110)), egg((-.148, 1.15, .040), (.086, .116, .110)), egg((0, 1.10, .11), (.166, .124, .100)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 420)
    for i, (path, size) in enumerate((([(-8, 50), (-30, 38), (-54, 22), (-70, 2)], .042), ([(-6, 52), (20, 39), (46, 25), (66, 4)], .042))):
        strand(p, mass, path, size, (hair_lit, hair)[i], lift=.008)
    for s in (-1, 1):
        for i, (d, e) in enumerate(((78, 4), (92, -14), (110, 0), (130, -12), (154, -4))):
            strand(p, mass, [(s * (d - 6), e + 30), (s * d, e + 8), (s * (d + 2), e - 14), (s * (d + 8), e - 34)], .048, (hair_lit, hair)[i % 2], lift=.005)
    # One thick gray braid over the shoulder, tied with a bit of red net string.
    braid(p, [(.168, 1.060, .050), (.206, .985, -.050), (.190, .905, -.168), (.178, .840, -.226), (.172, .790, -.246)], .041, hair, hair_lit, red)
    # The cap she wore on the bridge for thirty years.
    cap(p, navy, GOLD, CREAM)
    # A patterned sweater under a yellow oilskin that reaches her knees.
    body = trunk(1.03, 1.02, .020)
    top(p, body, wool, tris=520, folds=[])
    bands(p, body, wool_dark, (.640, .700, .760, .820), .0110)
    roll_neck(p, wool_dark, .934, .114, .034)
    seat(p, body, navy, .47)
    shape = gown(grow(body, .022), .30, .305, .90, .60)
    gap = lambda y: np.interp(y, [.30, .50, .74, .93], [.100, .075, .065, .112])
    outer = wrap(p, shape, oil, .300, .922, gap, False, .024, 1700,
                 [((s * x, .54, -.10), (s * x * 1.2, .29, -.18), .028, h) for s in (-1, 1) for x, h in ((.16, .012), (.235, -.010))]
                 + [((x, .54, .15), (x * 1.25, .29, .22), .030, h) for x, h in ((-.13, .012), (0, .013), (.13, .012))] + wrinkles(1.03)[2:4])
    for s in (-1, 1):
        y = np.linspace(.310, .900, 24)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(24, -.21)], seam, .0085, -.002)
        flank = Face.on(outer, (s * .180, .450, 0), yaw(-s * .55))
        box = poly([(-.062, -.064), (.062, -.064), (.062, .046), (-.062, .046)], .016, 3)
        p.add("torso", oil, flank.inlay(box, .015, .10, (0, .5, .8)), "satin")
        p.add("torso", seam, flank.stitches(closed(box * .86), .0021, .3, .016, .0155))
        flap = poly([(-.067, .010), (.067, .010), (.067, .056), (-.067, .056)], .012, 3)
        p.add("torso", lit(oil, .22), flank.inlay(flap, .023, .10, (0, .6), sink=0), "satin")
        q, n = flank.at(0, .030)
        button(p, "torso", navy, lit(navy, -.3), q[0] + n[0] * .022, n[0], .0125)
    for y in (.560, .660, .760):
        q, n = Face.on(outer, (0, 0, 0)).at(.104, y)
        button(p, "torso", navy, lit(navy, -.3), q[0] + n[0] * .004, n[0], .0160)
    a_ = np.radians(np.linspace(-66, 246, 57))
    edge_line(p, outer, np.c_[.30 * np.cos(a_), np.full(57, .312), .25 * np.sin(a_)], seam, .0095, .0)
    p.add("torso", oil, collar_roll(.134, .944, .032), "satin")
    # A short rod over the shoulder, with a reel and a float, and a thermos in the other hand.
    _, hold = arm(p, -1, (-.352, .668, -.060), (-.258, .742, -.256), (.60, .35, -.70), (.20, .75, .55), oil, "long", wool_dark, (.62, .66, .70, .74), 1.30, .60, .04, 1.12, 1.08)
    c = hold((.030, -.090, -.006))
    way = unit(A([-.36, .84, .40]))
    a, b = c - way * .17, c + way * .78
    t = np.linspace(0, 1, 12)[:, None]
    rod = a + (b - a) * t + A([0, -.05, .05]) * t**3
    p.add("arm_l__Rod", "#7C4A2E", sweep(rod, np.interp(t[:, 0], [0, .3, 1], [.0120, .0085, .0042]), None, 8, X), "satin")
    p.add("arm_l__Rod", "#D9A56A", turn(A([(.010, 0), (.0190, .004), (.0200, .110), (.0165, .132), (.009, .134)]), 12, stand(way), a), "satin")
    side = unit(np.cross(way, X))
    reel = c + way * .085 - side * .034
    rot = np.column_stack([way, X, np.cross(way, X)])
    p.add("arm_l__Rod", "#3F5F83", turn(A([(0, -.020), (.034, -.020), (.036, -.014), (.022, -.012), (.022, .012), (.036, .014), (.034, .020), (0, .020)]), 18, rot, reel), "metal")
    p.add("arm_l__Rod", GOLD, sweep([reel + X * -.022, reel + X * -.034 + way * .016, reel + X * -.040 + way * .030], .0050, .0050, 6, side), "metal")
    for k in (5, 8, 11):
        p.add("arm_l__Rod", GOLD, turn(A([(.0060, -.006), (.0090, -.004), (.0090, .004), (.0060, .006)]), 8, stand(way), rod[k]), "metal")
    tip, low = rod[-1], rod[-1] + A([-.016, -.235, -.010])
    p.add("arm_l__Rod", CREAM, sweep(smooth_path([tip, (tip + low) / 2 + [-.006, 0, 0], low], 3), .0022, .0022, 5, X), "satin")
    for tone, lo, hi in ((red, -.002, .032), (CREAM, -.036, .001)):
        prof = [(0, lo)] + [(.0235 * np.sqrt(max(0, 1 - (h / .036)**2)) + .001, h) for h in np.linspace(lo, hi, 7)] + [(0, hi)]
        p.add("arm_l__Rod", tone, turn(A(prof), 14, np.eye(3), low - [0, .034, 0]), "gloss")
    _, hold = arm(p, 1, (.368, .668, -.062), (.262, .735, -.268), (-.55, .10, -.80), (-.82, .05, .45), oil, "long", wool_dark, (.52, .55, .58, .62), 1.30, .55, .04, 1.12, 1.08)
    c, rot = hold((-.056, -.078, -.002)), stand((.02, 1, .02))
    p.add("arm_r__Flask", "#3E7F8C", turn(A([(0, -.082), (.036, -.082), (.041, -.076), (.041, .060), (.036, .070), (.028, .074)]), 20, rot, c), "gloss")
    for h in (-.056, .040):
        p.add("arm_r__Flask", CREAM, turn(A([(.0410, h), (.0435, h + .002), (.0435, h + .010), (.0410, h + .012)]), 20, rot, c), "satin")
    p.add("arm_r__Flask", red, turn(A([(.028, .070), (.035, .072), (.036, .104), (.031, .110), (0, .112)]), 18, rot, c), "gloss")
    for s in (-1, 1):
        leg(p, s, navy, "#3F7C6C", "#25463F", lit("#3F7C6C", .25), red, lit(navy, .16), tall=.24, low=.225, cuff_high=.040, shoe=1.06, wide=1.05, r=1.02, laced=False, stitch=lit(navy, .35))
    return p


# ---------------------------------------------------------------- Ravi Menon, who draws the maps

def ravi():
    shirt, seam, vest, vest_dark, sand = "#C95A3A", "#F1A578", "#4E6B5A", "#33493E", "#C7A878"
    hair, hair_lit = "#1E1A20", "#352D35"
    p = Folk("ravi", "#A9693F", "#B94A3C", hip=.525, wide=.96, head=.99)
    solid = skull(.98, .98, 1.04, .004)
    front = face(p, solid, (1.15, 1.2, 1.2), True, .50)
    Eyes(p, front, .075, .008, .041, .048, iris="#5A351C", ink="#120C0B", lash="#1A1012", lashes=0, big=.90, pupil=.70, smile=.12)
    brows(p, front, hair, [(.024, .082), (.054, .100), (.090, .096), (.122, .070)], .0185)
    mouth(p, front, "smile", .046, -.084)
    # A short trimmed beard, and a mustache over it.
    beard(p, solid, hair, .0095)
    for s in (-1, 1):
        u = A([(.003, -.050), (.026, -.053), (.050, -.066), (.064, -.086)])
        at, n = front.at(u[:, 0] * s, u[:, 1])
        p.add("head", hair, lock(at + n * .0060, .0165, .60, 3, 7, n.mean(0), groove=.05), "satin")
    # Black hair that stands up in front, where he keeps pushing it back.
    mass = blend(.05, egg((0, 1.262, .032), (.208, .166, .196)), egg((0, 1.14, .09), (.178, .125, .106)))
    cap_of_hair(p, mass, blend(.05, FACE_WINDOW, egg((0, 1.14, -.13), (.30, .12, .11))), hair, 420)
    for i, (x, high, lean_) in enumerate(((-.110, .030, -.040), (-.058, .052, -.016), (.0, .064, .016), (.056, .056, .040), (.106, .034, .056))):
        p.add("head", (hair_lit, hair)[i % 2], lock([(x * .90, 1.290, -.090), (x * .95, 1.335, -.142), (x + lean_ * .3, 1.378 + high * .5, -.160), (x + lean_, 1.398 + high, -.110), (x + lean_ * 1.5, 1.402 + high * .8, -.030), (x + lean_ * 1.7, 1.385 + high * .4, .050)], .054, .66, 8, 9, Y, root=.50, groove=.05), "satin")
    for s in (-1, 1):
        for i, (d, e) in enumerate(((76, 30), (98, 26), (122, 30), (148, 24), (172, 30))):
            strand(p, mass, [(s * d, e + 30), (s * (d + 3), e + 8), (s * (d + 5), e - 14), (s * (d + 8), e - 42)], .048, (hair, hair_lit)[i % 2], lift=.004)
        strand(p, mass, [(s * 66, 52), (s * 74, 34), (s * 82, 18), (s * 84, 2)], .034, hair, lift=.004)
    # A warm shirt, and a vest that is mostly pockets.
    body = trunk(.94, .95)
    top(p, body, shirt, tris=560)
    p.add("torso", shirt, collar_roll(.112, .944, .026))
    seat(p, body, sand, .50)
    base = grow(blend(.04, body, egg((0, .56, 0), (.250, .15, .200))), .018)
    gap = lambda y: np.interp(y, [.44, .70, .92], [.030, .034, .085])
    outer = wrap(p, base, vest, .470, .905, gap, False, .022, 1300, wrinkles(.94)[2:4])
    for s in (-1, 1):
        y = np.linspace(.478, .895, 22)
        edge_line(p, base, np.c_[s * (gap(y) + .004), y, np.full(22, -.25)], vest_dark, .0090, .006)
        for (u, v), (w, h) in (((.150, .565), (.056, .050)), ((.128, .745), (.040, .034))):
            f = Face.on(outer, (s * u, v, 0), yaw(-s * u * 3.2))
            box = poly([(-w, -h), (w, -h), (w, h * .8), (-w, h * .8)], .010, 3)
            p.add("torso", lit(vest, .10), f.inlay(box, .017, .10, (0, .5, .8)))
            p.add("torso", sand, f.stitches(closed(box * .84), .0020, .3, .015, .0172))
            p.add("torso", lit(vest, .24), f.inlay(poly([(-w * 1.06, h * .30), (w * 1.06, h * .30), (w * 1.06, h), (-w * 1.06, h)], .008, 3), .024, .10, (0, .6), sink=0))
            at, n = f.at(0, h * .52)
            button(p, "torso", GOLD, lit(GOLD, -.3), at[0] + n[0] * .022, n[0], .0100)
    a = np.radians(np.linspace(-82, 262, 49))
    edge_line(p, base, np.c_[.30 * np.cos(a), np.full(49, .478), .25 * np.sin(a)], vest_dark, .0105, .002)
    chest = Face.on(outer, (0, 0, 0))
    for i, (u, tone, high) in enumerate(((-.150, "#F2B53C", .062), (-.128, "#5B9DB0", .050), (-.106, "#D9655A", .068))):  # The pencils he still has.
        at, n = chest.at(u, .768)
        foot = at[0] + n[0] * .020
        pen(p, "torso", foot, foot + A([.004 * (i - 1), high, .006]), tone, .0078)
    # A tape measure on his belt.
    at, n = Face.on(grow(body, .012), (.235, .500, 0), yaw(-1.0)).at(0, 0)
    c = at[0] + n[0] * .016
    face_ = np.column_stack([unit(np.cross(Y, n[0])), n[0], Y])
    p.add("torso", "#F2B53C", turn(A([(0, -.020), (.044, -.020), (.048, -.014), (.048, .014), (.042, .020), (0, .020)]), 20, face_, c), "gloss")
    p.add("torso", "#33293A", turn(A([(.026, .018), (.025, .024), (0, .024)]), 16, face_, c), "satin")
    # A map that he unrolls with both hands; its contour lines are his own.
    _, hold_r = arm(p, 1, (.318, .668, -.100), (.214, .720, -.292), (-.40, .30, -.80), (-.90, .20, .10), shirt, "rolled", seam, (.56, .60, .64, .70), 1.28, .60, .04, 1.10, 1.06)
    _, hold_l = arm(p, -1, (-.318, .668, -.100), (-.214, .720, -.292), (.40, .30, -.80), (.90, .20, .10), shirt, "rolled", seam, (.56, .60, .64, .70), 1.28, .60, .04, 1.10, 1.06)
    a, b = hold_l((.050, -.088, -.010)), hold_r((-.050, -.088, -.010))
    mid = (a + b) / 2
    up = unit(A([0, .80, .60]))
    out = unit(np.cross(X, up))
    out = out if out[2] < 0 else -out
    w = (b - a)[0] / 2 - .006
    rows = []
    for v in np.linspace(-.096, .096, 7):
        x = np.linspace(-w, w, 15)
        rows.append(mid + np.outer(x, X) + up * v + np.outer(-.020 * np.cos(x / w * pi / 2), out))
    grid = A(rows)
    p.add("arm_r__Map", "#F6E6BE", cloth(grid, .005), "satin")
    at = lambda u, v, lift=.0055: mid + X * (u * w) + up * v + out * (-.020 * np.cos(u * pi / 2) + lift)
    for tone, loops in (("#B5703C", ((-.35, .030, 1.0), (-.35, .030, .66), (-.35, .030, .34), (.45, -.034, .80), (.45, -.034, .42))),):
        for side in (1, -1):
            for cu, cv, k in loops:
                t = np.linspace(0, 2 * pi, 19)
                r = k * (1 + .16 * np.sin(t * 3 + cu * 4))
                q = A([at(np.clip(cu + .42 * r_ * np.cos(t_), -.95, .95), np.clip(cv + .050 * r_ * np.sin(t_), -.088, .088), side * .0050) for r_, t_ in zip(r, t)])
                p.add("arm_r__Map", tone, sweep(q, .0023, .0016, 4, out * side), "satin")
    for side in (1, -1):
        q = A([at(u, v, side * .0056) for u, v in ((-.85, -.070), (-.55, -.050), (-.15, -.062), (.05, -.020), (.20, .030), (.55, .046), (.80, .074))])
        p.add("arm_r__Map", "#3E7F9C", sweep(smooth_path(q, 3), .0036, .0018, 5, out * side), "satin")
    for s in (-1, 1):
        x = mid + X * s * (w + .010)
        q = np.stack([x + up * v for v in (-.108, -.10, 0, .10, .108)])
        p.add("arm_r__Map", lit("#F6E6BE", -.10), sweep(q, A([.016, .019, .019, .019, .016]), None, 12, X), "satin")
    for s in (-1, 1):
        leg(p, s, sand, "#7A4A30", "#2F221C", "#B97A4B", "#F2B53C", lit(sand, .15), tall=.20, low=.19, wide=.98, r=1.0, stitch=lit(sand, -.3))
    return p


# ---------------------------------------------------------------- Delphine Okoro, who records the sounds

def delphine():
    rain, seam, lilac, plum, sun = "#3FA79B", "#26736C", "#F3D9E6", "#54406E", "#F7B23B"
    hair, hair_lit, dark = "#2A1B1E", "#54363A", "#3A3550"
    p = Folk("delphine", "#7B4A30", "#A83E3C", hip=.50, wide=.90, head=1.0)
    solid = skull(.97, 1.02, .94)
    front = face(p, solid, (1.15, .98, 1.0), True, .60)
    Eyes(p, front, .075, .008, .045, .053, iris="#4A2716", ink="#0F0908", lash="#140B0C", lashes=3, big=.90, pupil=.72, smile=.18)
    brows(p, front, "#1D1214", [(.026, .086), (.055, .102), (.090, .096), (.118, .072)], .0135)
    mouth(p, front, "grin", .056, -.076, .044, "#B5444A")
    at, n = front.at(.034, -.034)  # A gold stud in the nose.
    p.add("head", GOLD, skin(ball(at[0] + n[0] * .002, .0060), at[0] - .016, at[0] + .016, .0045, 40), "metal")
    # Short coils in front, a big soft puff at the back, and a yellow band between them.
    mass = blend(.05, egg((0, 1.240, .030), (.204, .158, .192)), egg((0, 1.11, .10), (.168, .116, .096)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 420)
    spots = [(d, 36) for d in (-58, -35, -12, 12, 35, 58)] + [(d, 55) for d in (-66, -24, 24, 66)] + [(s * d, e) for s in (-1, 1) for d, e in ((72, 14), (118, 8), (124, -20), (148, 2), (152, -28), (112, 36))] + [(180, -14)]
    for i, where in enumerate(spots):
        q, n = lay(mass, [where], .007)
        p.add("head", (hair, hair_lit)[i % 2], snail(q[0], n[0], .050 + .005 * (i % 3), 1 if i % 3 else -1, i * 1.7, 1.25, 12, 5), "satin")
    puff = A([0, 1.415, .165])
    ball_ = egg(puff, (.165, .140, .140))
    p.add("head", hair, skin(ball_, puff - .20, puff + .20, .0125, 260), "satin")
    k = np.arange(30) + .5
    lat, lon = np.arccos(1 - 2 * k / 30), pi * (1 + 5**.5) * k
    for i, d in enumerate(np.c_[np.cos(lon) * np.sin(lat), np.cos(lat), np.sin(lon) * np.sin(lat)]):
        if d @ unit(A([0, -.75, -.60])) > .70:
            continue
        at = puff + d * [.163, .138, .138]
        p.add("head", (hair_lit, hair)[i % 2], snail(at, unit(d / [.165, .140, .140]), .060 + .006 * (i % 3), 1 if i % 2 else -1, i * 2.1, 1.25, 12, 5), "satin")
    headphones(p, sun, dark)
    # A sea-green raincoat with its hood down, over a pale sweater.
    body = trunk(.90, .95)
    top(p, body, lilac, tris=460)
    roll_neck(p, lilac, .932, .108, .032)
    seat(p, body, plum, .50)
    shape = gown(grow(body, .021), .37, .288, .86, .60)
    gap = lambda y: np.interp(y, [.37, .55, .74, .93], [.040, .020, .024, .100])
    outer = wrap(p, shape, rain, .365, .922, gap, False, .022, 1700,
                 [((s * x, .56, -.10), (s * x * 1.2, .36, -.18), .026, h) for s in (-1, 1) for x, h in ((.15, .010), (.225, -.009))]
                 + [((x, .56, .15), (x * 1.25, .36, .22), .028, h) for x, h in ((-.12, .011), (.12, .011))] + wrinkles(.90)[2:4])
    for s in (-1, 1):
        y = np.linspace(.375, .900, 24)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(24, -.21)], seam, .0085, -.002)
        flank = Face.on(outer, (s * .165, .490, 0), yaw(-s * .55))
        flap = poly([(-.056, -.014), (.056, -.014), (.056, .016), (-.056, .016)], .008, 3)
        p.add("torso", lit(rain, .18), flank.inlay(tilted(flap, (0, 0), -s * .35), .014, .10, (0, .6), sink=0), "satin")
        q = smooth_path([(s * .060, .905, -.150), (s * .072, .840, -.215), (s * .066, .775, -.240)], 4)  # Cords of the hood.
        p.add("torso", CREAM, sweep(settle(grow(outer, .008), q, 20), .0050, .0050, 6, X), "satin")
        end = settle(grow(outer, .010), q, 20)[-1]
        p.add("torso", sun, skin(ball(end, .0115), end - .02, end + .02, .0060, 50), "gloss")
    for y in (.560, .660, .760):
        q, n = Face.on(outer, (0, 0, 0)).at(.052, y)
        button(p, "torso", sun, lit(sun, -.3), q[0] + n[0] * .004, n[0], .0145)
    a_ = np.radians(np.linspace(-78, 258, 57))
    edge_line(p, outer, np.c_[.30 * np.cos(a_), np.full(57, .378), .25 * np.sin(a_)], seam, .0095, .0)
    p.add("torso", rain, collar_roll(.128, .944, .030), "satin")
    hood = blend(.03, egg((0, .910, .180), (.150, .072, .078)), egg((0, .862, .212), (.096, .088, .046)))
    p.add("torso", rain, skin(hood, (-.22, .74, .05), (.22, 1.02, .32), .0125, 260), "satin")
    # The recorder on its strap, with a big reel and a small one.
    satchel(p, outer, "#6A4A78", GOLD)
    side = lambda y, z: A([.342, y, z])
    flat = spin(-pi / 2)
    for y, z, size in ((.500, -.045, .046), (.462, .048, .026)):
        p.add("torso", CREAM, turn(A([(0, 0), (size, 0), (size + .001, .005), (size - .003, .008), (0, .008)]), 20, flat, side(y, z)), "satin")
        p.add("torso", "#D9655A", turn(A([(size * .36, .007), (size * .72, .007), (size * .72, .010), (size * .36, .010)]), 20, flat, side(y, z)), "satin")
        p.add("torso", sun, skin(ball(side(y, z) + A([.008, 0, 0]), size * .2), side(y, z) - .02, side(y, z) + .03, .0045, 40), "gloss")
    # A microphone in a furry cover, held out in front of her, and a hand at one ear.
    _, hold = arm(p, 1, (.322, .660, -.090), (.226, .735, -.290), (-.50, .40, -.75), (-.60, .50, .45), rain, "long", lilac, (.58, .62, .66, .70), 1.24, .58, .04, 1.02, .98)
    c = hold((-.046, -.082, -.006))
    way = unit(A([-.30, .62, -.72]))
    rot = stand(way)
    p.add("arm_r__Microphone", dark, turn(A([(0, -.090), (.014, -.090), (.0175, -.084), (.0175, .060), (.024, .072), (.024, .084), (0, .086)]), 14, rot, c), "satin")
    p.add("arm_r__Microphone", sun, turn(A([(.0175, .040), (.0205, .042), (.0205, .054), (.0175, .056)]), 14, rot, c), "gloss")
    fur = c + way * .150
    core = egg(fur, (.048, .078, .048), rot)
    shag = lambda q: core(q) + .0060 * np.sin(q[:, 0] * 150) * np.sin(q[:, 1] * 130) * np.sin(q[:, 2] * 150)
    p.add("arm_r__Microphone", "#B9A7B4", skin(shag, fur - .11, fur + .11, .0080, 900), "cloth")
    k = np.arange(46) + .5
    lat, lon = np.arccos(1 - 2 * k / 46), pi * (1 + 5**.5) * k
    for i, d in enumerate(np.c_[np.cos(lon) * np.sin(lat), np.cos(lat), np.sin(lon) * np.sin(lat)]):
        if d[1] < -.85:
            continue
        at = fur + rot @ (d * [.046, .076, .046])
        n = rot @ unit(d / [.048, .078, .048])
        p.add("arm_r__Microphone", ("#D9CBD3", "#A491A0")[i % 2], lock([at - n * .006, at + n * .010 - way * .006, at + n * .014 - way * .024], .016, .7, 2, 5, np.cross(n, way) + 1e-3, groove=.05), "cloth")
    arm(p, -1, (-.372, .800, .000), (-.292, 1.030, -.058), (.25, .90, -.10), (1, -.05, .05), rain, "long", lilac, (.16, .20, .26, .32), 1.22, .25, .05, 1.02, .98)
    for s in (-1, 1):
        leg(p, s, plum, sun, "#7A4A22", lit(sun, .3), CREAM, lit(plum, .2), tall=.23, low=.215, cuff_high=.040, wide=.98, r=.98, laced=False, stitch=lit(plum, .35))
    return p


# ---------------------------------------------------------------- Lowell Dunn, who bakes at night

def lowell():
    parka, seam, fleece, apron, blue = "#8E4B5E", "#5F2E40", "#FBEBD0", "#E9D3A8", "#4F7FA6"
    hair, hair_lit, slate = "#B5703A", "#DA9857", "#4A5064"
    p = Folk("lowell", "#F0BE9C", "#E4705C", hip=.455, wide=1.16, head=1.05)
    solid = skull(1.09, 1.20, 1.10)
    front = face(p, solid, (1.35, 1.15, 1.25), True, 1.0)
    Eyes(p, front, .075, .006, .039, .045, iris="#6B8A56", ink="#17110D", lash="#6A4030", lashes=0, big=.90, pupil=.72, smile=.35, lid=.84)
    brows(p, front, hair, [(.026, .078), (.056, .096), (.092, .090), (.122, .064)], .0165)
    mouth(p, front, "smile", .054, -.084)
    crows_feet(p, front)
    for s in (-1, 1):  # A soft ginger beard, short at the sides.
        u = A([(.003, -.056), (.028, -.058), (.054, -.070), (.070, -.090)])
        at, n = front.at(u[:, 0] * s, u[:, 1])
        p.add("head", hair_lit, lock(at + n * .0065, .0190, .62, 3, 7, n.mean(0), groove=.06), "satin")
    beard(p, solid, hair, .0240, .0040, 1200)
    mass = blend(.05, egg((0, 1.235, .034), (.222, .160, .196)), egg((0, 1.13, .09), (.194, .120, .110)))
    cap_of_hair(p, mass, blend(.05, FACE_WINDOW, egg((0, 1.20, -.15), (.30, .20, .13))), hair, 360)
    for s in (-1, 1):
        for i, d in enumerate((82, 102, 124, 148, 172)):
            strand(p, mass, [(s * (d - 4), 16), (s * d, -6), (s * (d + 4), -28), (s * (d + 9), -46)], .048, (hair_lit, hair)[i % 2], lift=.005)
    beanie(p, blue, lit(blue, -.2), fleece, 1.02, fleece)
    # An old parka with a fleece edge, open over the apron he forgot to take off.
    body = trunk(1.16, 1.12, .060, .010)
    top(p, body, "#DDB26B", tris=460, folds=[])
    seat(p, body, slate, .475)
    hang = gown(grow(body, .010), .33, .318, .94, .60)
    half = lambda y: np.interp(y, [.38, .60, .66, .82], [.170, .165, .130, .098])
    bib = lambda q: np.maximum.reduce([hang(q), np.abs(q[:, 0]) - half(q[:, 1]), .395 - q[:, 1], q[:, 1] - .815, q[:, 2] + .03])
    p.add("torso", apron, skin(bib, (-.24, .36, -.42), (.24, .85, 0), .0115, 700))
    for s in (-1, 1):
        y = np.linspace(.410, .800, 20)
        edge_line(p, hang, np.c_[s * (half(y) - .012), y, np.full(20, -.25)], lit(blue, .1), .0042, .001)
    x = np.linspace(-.158, .158, 17)
    edge_line(p, hang, np.c_[x, np.full(17, .408), np.full(17, -.25)], lit(blue, .1), .0042, .001)
    roll_neck(p, lit(blue, .12), .930, .120, .036)
    shape = gown(grow(body, .024), .33, .345, .94, .60)
    gap = lambda y: np.interp(y, [.33, .50, .74, .93], [.150, .125, .100, .125])
    outer = wrap(p, shape, parka, .340, .915, gap, False, .026, 1700,
                 [((s * x, .54, -.10), (s * x * 1.2, .33, -.18), .028, h) for s in (-1, 1) for x, h in ((.20, .010), (.27, -.009))] + wrinkles(1.16)[2:4])
    for s in (-1, 1):
        y = np.linspace(.350, .850, 24)
        q = np.c_[s * (gap(y) + .010), y, np.full(24, -.30)]
        q = settle(grow(outer, .004), q, 30)
        shag = .0200 + .0024 * np.sin(np.arange(24) * 2.1)
        p.add("torso", fleece, sweep(q, shag, shag * .85, 8, Y))
        flank = Face.on(outer, (s * .215, .480, 0), yaw(-s * .70))
        box = poly([(-.060, -.064), (.060, -.064), (.060, .046), (-.060, .046)], .016, 3)
        p.add("torso", parka, flank.inlay(box, .015, .10, (0, .5, .8)))
        p.add("torso", seam, flank.stitches(closed(box * .86), .0021, .3, .016, .0155))
        p.add("torso", lit(parka, .16), flank.inlay(poly([(-.065, .010), (.065, .010), (.065, .056), (-.065, .056)], .012, 3), .023, .10, (0, .6), sink=0))
    a_ = np.radians(np.linspace(-58, 238, 57))
    q = settle(grow(outer, .004), np.c_[.35 * np.cos(a_), np.full(57, .352), .30 * np.sin(a_)], 30)
    shag = .0200 + .0024 * np.sin(np.arange(57) * 2.1)
    p.add("torso", fleece, sweep(q, shag, shag * .85, 8, Y))
    q = smooth_path([(-.140, .850, -.190), (-.156, .905, -.110), (-.168, .945, .0), (-.112, .965, .112), (0, .972, .150), (.112, .965, .112), (.168, .945, .0), (.156, .905, -.110), (.140, .850, -.190)], 5)
    shag = .038 + .0040 * np.sin(np.arange(len(q)) * 2.1)
    p.add("torso", fleece, sweep(q, shag, shag * .84, 9, Y))
    # A paper bag of rolls on one arm, and one roll held out to you.
    _, hold = arm(p, -1, (-.392, .668, -.090), (-.236, .640, -.318), (.75, .25, -.55), (.20, .90, .30), parka, "long", fleece, (.30, .34, .38, .42), 1.34, .45, .06, 1.18, 1.14)
    c = hold((.020, -.070, -.040)) + A([.010, .100, -.010])
    rot = yaw(.25) @ spin(.06)
    a = np.linspace(0, 2 * pi, 28, endpoint=False)
    rows = []
    for h, k in ((-.088, .02), (-.088, .92), (-.080, 1.0), (.0, 1.03), (.060, 1.06), (.076, 1.12), (.072, 1.02), (.040, .94), (.036, .02)):
        x = np.sign(np.cos(a)) * np.abs(np.cos(a))**.55 * .078 * k
        z = np.sign(np.sin(a)) * np.abs(np.sin(a))**.55 * .052 * k
        rows.append(np.c_[x, h + .006 * np.sin(a * 5) * (h > .05), z] @ rot.T + c)
    p.add("arm_l__Rolls", "#D8A56B", sheet(rows, True, None, None, c), "satin")
    f = Face.on(block(c, (.078, .088, .052), .012, rot), c, rot)
    p.add("arm_l__Rolls", lit(blue, .1), f.inlay(oval((0, -.016), .030, .026, 18), .004, .06, (0, .6)), "satin")
    p.add("arm_l__Rolls", apron, f.line([(-.016, -.020), (-.006, -.010), (.004, -.022), (.016, -.010)], .0032, .0062, 5), "satin")
    crust, light = "#C97A36", "#F2C98C"

    def roll_(part, at, r, rot_):
        at = A(at, float)
        p.add(part, crust, skin(egg(at, (r, r * .70, r * .92), rot_), at - r * 1.4, at + r * 1.4, r * .17, 200), "gloss")
        for d in (-.36, 0, .36):  # Three cuts across the top, pale with flour.
            g = np.linspace(-.62, .62, 7)
            q = np.c_[g * r, .70 * r * np.sqrt(np.clip(1 - g**2 - d**2, 0, 1)), np.full(7, d * .92 * r)] @ rot_.T + at
            p.add(part, light, sweep(q, A([.03, .07, .10, .11, .10, .07, .03]) * r, .035 * r, 6, rot_ @ Y), "satin")
    for dx, dy, dz, r, t in ((-.038, .078, .006, .044, .3), (.040, .080, .004, .045, 1.1), (.0, .104, -.010, .043, 2.0)):
        roll_("arm_l__Rolls", c + rot @ A([dx, dy, dz]), r, yaw(t) @ pitch(-.25))
    _, hold = arm(p, 1, (.402, .672, -.085), (.290, .760, -.300), (-.30, .35, -.85), (-.15, .95, -.10), parka, "long", fleece, (.24, .28, .32, .36), 1.34, .35, .07, 1.18, 1.14)
    roll_("arm_r__Roll", hold((-.006, -.084, -.030)) + A([0, .034, 0]), .054, yaw(.5) @ pitch(-.20))
    for s in (-1, 1):
        leg(p, s, slate, "#8A5A34", "#35261D", lit("#8A5A34", .3), blue, lit(slate, .18), tall=.20, low=.19, shoe=1.10, wide=1.10, r=1.06, stitch=lit(slate, .35))
    return p


MAKERS = [marit, ravi, delphine, lowell]

if __name__ == "__main__":
    asked = [a for a in sys.argv[1:] if not a.startswith("-")]
    for make in MAKERS:
        if not asked or make.__name__ in asked:
            make().write()
