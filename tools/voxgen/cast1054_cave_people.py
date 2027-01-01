"""Slice 1054: the three people one sometimes meets in the underground places and at the Belt.

    python tools/voxgen/cast1054_cave_people.py [name ...]

Made from slice 503's pieces of clothing and hair, each with a build, hair and clothes of their own."""


from cute503_truck_people import *


def stand(up):
    """A frame whose y is `up`, for turned things held in a hand."""
    up = unit(A(up, float))
    x = unit(np.cross(up, Z))
    return np.column_stack([x, up, np.cross(x, up)])


def crows_feet(p, front, size=1.0):
    line = lit(p.tone, -.20)
    for s in (-1, 1):
        for v, r in ((.012, .010), (-.004, .012), (-.020, .010)):
            p.add("head", line, front.line([(s * .130, v), (s * (.130 + r * .8), v * 1.25), (s * (.130 + r * 1.6), v * 1.7)], A([.0007, .0022 * size, .0007]), .0006, 5), "skin")


def bottle(p, part, at, up, k, water, stopper, sides=16):
    """A little sample bottle with a stopper and a paper label."""
    rot, at = stand(up), A(at, float)
    p.add(part, water, turn(A([(0, -.050), (.022, -.050), (.027, -.045), (.028, .012), (.024, .024), (.013, .032), (.013, .040)]) * k, sides, rot, at), "gloss")
    p.add(part, "#FFF6DF", turn(A([(.0285, -.032), (.0300, -.031), (.0300, -.002), (.0285, -.001)]) * k, sides, rot, at), "satin")
    p.add(part, stopper, turn(A([(.014, .036), (.018, .038), (.018, .056), (.013, .060), (0, .061)]) * k, 12, rot, at), "satin")


# ---------------------------------------------------------------- Ilse Varga, who teaches with rocks

def ilse():
    coat, seam, mustard, plum = "#6F8F63", "#48613F", "#E5A93B", "#6B4358"
    hair, hair_lit, silver = "#8A4A2C", "#AF6738", "#D8CCC4"
    p = Folk("ilse", "#F3C4A0", "#E5695A", hip=.50, wide=.90, head=1.0)
    solid = skull(.99, 1.02, .98)
    front = face(p, solid, (1.05, 1.05, 1.05), True, .55, "#CC8359", mustard)
    Eyes(p, front, .074, .008, .041, .048, iris="#4E7F55", ink="#1A1510", lash="#4A2A1C", lashes=2, big=.88, pupil=.70, smile=.25)
    brows(p, front, lit(hair, -.12), [(.028, .084), (.056, .098), (.088, .092), (.114, .072)], .0118)
    mouth(p, front, "grin", .052, -.074, .038)
    crows_feet(p, front)
    glasses(p, front, "#3D6E78", r=.061, h=.056)
    mass = blend(.05, egg((0, 1.258, .032), (.220, .184, .202)), egg((.145, 1.16, .045), (.090, .120, .112)), egg((-.145, 1.16, .045), (.090, .120, .112)), egg((0, 1.12, .11), (.160, .130, .098)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 440)
    part = -22
    for i, (path, size) in enumerate((([(part, 78), (4, 56), (30, 42), (54, 24), (68, 4)], .048), ([(part, 70), (-8, 50), (14, 39), (38, 28)], .034),
                                      ([(part, 78), (-42, 54), (-58, 32), (-70, 8)], .046), ([(part, 84), (40, 66), (68, 42), (82, 14)], .050), ([(part, 86), (-70, 60), (-82, 36), (-90, 10)], .048))):
        strand(p, mass, path, size, (silver if i == 1 else hair_lit, hair)[i % 2 if i != 1 else 0], lift=.007)
    for s in (-1, 1):
        for i, (a, e) in enumerate(((80, 4), (86, -18), (90, -38))):
            strand(p, mass, [(s * a, e + 16), (s * (a + 24), e + 10), (s * (a + 54), e + 14), (s * 168, 10 - i * 8)], .046, (hair_lit, hair)[i % 2], lift=.004)
        for i, a in enumerate((106, 136, 162)):
            strand(p, mass, [(s * a * .6, 82), (s * a, 62), (s * (a + 8), 40), (s * 170, 22)], .054, (hair, hair_lit)[i % 2], lift=.004)
        p.add("head", hair_lit, lock([(s * .174, 1.205, -.100), (s * .200, 1.130, -.112), (s * .188, 1.060, -.118), (s * .206, 1.010, -.130)], .017, .7, 3, 6, X * s, groove=.07), "satin")
    bun = A([0, 1.345, .225])
    p.add("head", hair, skin(egg(bun, (.094, .088, .076)), bun - .13, bun + .13, .0125, 180), "satin")
    a = np.linspace(0, 1, 30)
    for t0, tone in ((0, hair_lit), (pi, hair)):
        t = t0 + a * 1.5 * 2 * pi
        r = np.interp(a, [0, .1, .6, 1], [.088, .086, .050, .010])
        p.add("head", tone, sweep(bun + np.c_[r * np.cos(t), r * np.sin(t), .024 + .056 * a**.8], .025 * np.interp(a, [0, .1, .85, 1], [.4, 1, .9, .4]), .021, 7, Z), "satin")
    pen(p, "head", (-.150, 1.300, .215), (.140, 1.400, .250), mustard)
    # A mustard jumper under a field coat with big pockets.
    body = trunk(.90, .95)
    top(p, body, mustard, tris=460)
    roll_neck(p, lit(mustard, .12), .932, .108, .030)
    seat(p, body, plum, .50)
    shape = gown(grow(body, .020), .27, .276, .86, .62)
    gap = lambda y: np.interp(y, [.27, .50, .74, .93], [.085, .052, .040, .100])
    outer = wrap(p, shape, coat, .262, .922, gap, False, .021, 1700,
                 [((s * x, .54, -.10), (s * x * 1.2, .26, -.18), .026, h) for s in (-1, 1) for x, h in ((.15, .011), (.225, -.010))]
                 + [((x, .54, .15), (x * 1.25, .26, .22), .028, h) for x, h in ((-.13, .012), (0, .013), (.13, .012))] + wrinkles(.90)[2:4])
    for s in (-1, 1):
        y = np.linspace(.272, .905, 24)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(24, -.21)], seam, .0085, -.002)
        lapel(p, outer, s, coat, seam, gap)
        flank = Face.on(outer, (s * .165, .430, 0), yaw(-s * .55))
        box = poly([(-.060, -.060), (.060, -.060), (.060, .048), (-.060, .048)], .014, 3)
        p.add("torso", coat, flank.inlay(box, .015, .10, (0, .5, .8)))
        p.add("torso", seam, flank.stitches(closed(box * .86), .0020, .3, .016, .0155))
        flap = poly([(-.064, .012), (0, .002), (.064, .012), (.064, .056), (-.064, .056)], .010, 3)
        p.add("torso", lit(coat, .14), flank.inlay(flap, .023, .10, (0, .6), sink=0))
        q, n = flank.at(0, .020)
        button(p, "torso", GOLD, lit(GOLD, -.3), q[0] + n[0] * .022, n[0], .0130)
    a_ = np.radians(np.linspace(-68, 248, 57))
    edge_line(p, outer, np.c_[.285 * np.cos(a_), np.full(57, .272), .24 * np.sin(a_)], seam, .0095, .0)
    p.add("torso", coat, collar_roll(.120, .946, .027))
    satchel(p, outer, "#94552F", GOLD)
    chest = Face.on(outer, (0, .72, 0))
    for u, v, tone in ((.118, .020, "#D9655A"), (.146, -.006, "#5B9DB0")):  # Two pins her class made.
        p.add("torso", tone, chest.dot(u, v, .0150, .014, sides=12), "gloss")
    # One hand on the strap; the other holds up a find, with its paper tag.
    arm(p, -1, (-.292, .662, -.050), (-.128, .742, -.236), (.80, .56, -.10), (.10, 0, 1), coat, "long", lit(mustard, .12), (.60, .64, .68, .72), 1.20, .50, .04, .98, .94)
    _, hold = arm(p, 1, (.322, .668, -.062), (.262, .790, -.262), (-.30, .55, -.62), (-.45, .80, .10), coat, "long", lit(mustard, .12), (.34, .38, .42, .48), 1.22, .45, .07, 1.0, .94)
    c = hold((-.022, -.098, -.040)) + A([0, .020, 0])
    rock = lambda q: np.maximum(block(c, (.044, .034, .038), .012, yaw(.5) @ pitch(.4))(q), block(c, (.040, .040, .046), .012, yaw(1.2) @ spin(.6))(q))
    p.add("arm_r__Find", "#7C6A78", skin(rock, c - .07, c + .07, .0085, 260), "satin")
    for d, size in (((-.3, .7, -1), .020), ((.5, .5, -.8), .016), ((-.8, .2, -.6), .014), ((.1, 1, -.1), .017)):
        n = unit(A(d, float))
        rot = stand(n)
        p.add("arm_r__Find", "#A9E4E0", turn(A([(size * .55, 0), (size * .55, size * 1.1), (0, size * 2.0)]), 5, rot, c + n * .030), "gloss")
    string = smooth_path([c + [.030, -.006, -.028], c + [.046, -.040, -.040], c + [.044, -.066, -.046]], 4)
    p.add("arm_r__Find", CREAM, sweep(string, .0024, .0024, 5, X))
    f, _ = plate(p, "arm_r__Find", c + A([.044, -.096, -.050]), yaw(.15) @ spin(.14), (.024, .032), .0050, "#FFF6DF", round_=.005)
    for v in (.010, -.002, -.014):
        p.add("arm_r__Find", "#8C7A66", f.line([(-.014, v), (0, v + .001), (.013, v)], .0018, .0056, 4), "satin")
    for s in (-1, 1):
        leg(p, s, plum, "#8A5A34", "#35261D", lit("#8A5A34", .3), mustard, lit(plum, .18), tall=.20, low=.19, wide=.96, r=.98, stitch=lit(plum, .35))
    return p


# ---------------------------------------------------------------- Noor Haddad, who bottles water

def noor():
    teal, teal_dark, cream, coral = "#2F8C97", "#1F6570", "#FFF0D6", "#F0785F"
    hair, hair_lit, navy = "#231A22", "#43313D", "#3A4568"
    p = Folk("noor", "#B9794D", "#CF5646", hip=.475, wide=.88, head=1.0)
    solid = skull(.97, 1.0, .94)
    front = face(p, solid, (1.0, 1.05, 1.1), False, .75)
    Eyes(p, front, .074, .008, .044, .051, iris="#6A3F1D", ink="#150D10", lash="#1A1014", lashes=3, big=.90, pupil=.72, smile=.15)
    brows(p, front, hair, [(.026, .084), (.055, .097), (.090, .091), (.118, .068)], .0135)
    mouth(p, front, "smile", .050, -.072)
    mass = blend(.05, egg((0, 1.250, .034), (.214, .176, .198)), egg((.140, 1.14, .035), (.086, .120, .108)), egg((-.140, 1.14, .035), (.086, .120, .108)), egg((0, 1.11, .10), (.160, .125, .098)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 420)
    for i, (path, size) in enumerate((([(4, 52), (-16, 38), (-40, 26), (-60, 6)], .040), ([(4, 52), (22, 38), (44, 26), (62, 6)], .040), ([(10, 50), (0, 38), (-10, 32)], .026))):
        strand(p, mass, path, size, (hair_lit, hair, hair_lit)[i], lift=.008)
    for s in (-1, 1):
        for i, (d, e) in enumerate(((74, 6), (84, -16), (98, 0), (122, -4), (150, -8))):
            strand(p, mass, [(s * d, e + 26), (s * (d + 2), e + 6), (s * (d + 1), e - 14), (s * (d * .9 + 8), -44)], .046, (hair_lit, hair)[i % 2], lift=.004)
        braid(p, [(s * .176, 1.060, -.030), (s * .196, .985, -.095), (s * .166, .900, -.190), (s * .142, .800, -.262), (s * .136, .700, -.286)], .036, hair, hair_lit, coral)
    beanie(p, coral, lit(coral, -.2), cream, 1.0, cream)
    # A thick cream jumper, and a quilted vest with a belt of sample bottles.
    body = trunk(.90, .95)
    top(p, body, cream, tris=480)
    roll_neck(p, lit(coral, .1), .930, .114, .036)
    seat(p, body, navy, .48)
    base = grow(blend(.04, body, egg((0, .54, 0), (.244, .16, .196))), .020)
    shape = lambda q: base(q) - .0125 * np.abs(np.sin((q[:, 1] - .44) * pi / .082))**.6
    gap = lambda y: np.interp(y, [.44, .70, .92], [.016, .016, .085])
    outer = wrap(p, shape, teal, .445, .905, gap, False, .024, 1900)
    for s in (-1, 1):
        y = np.linspace(.452, .895, 22)
        edge_line(p, base, np.c_[s * (gap(y) + .004), y, np.full(22, -.25)], teal_dark, .0100, .006)
    a = np.radians(np.linspace(-86, 266, 49))
    edge_line(p, base, np.c_[.30 * np.cos(a), np.full(49, .452), .25 * np.sin(a)], teal_dark, .0120, .002)
    q = smooth_path([(-.150, .880, .02), (-.140, .850, -.12), (-.060, .735, -.225), (.060, .620, -.240), (.200, .530, -.170), (.262, .500, .0), (.180, .580, .18), (.0, .740, .215), (-.120, .870, .11), (-.150, .880, .02)], 5)
    strap = settle(grow(base, .016), q, 30)
    p.add("torso", "#8A5232", sweep(strap, .0190, .0065, 6, slope(base, strap, 2e-3)), "satin")
    way = unit(A([.70, -.66, 0]))
    for i, (u, v) in enumerate(((-.090, .775), (-.030, .702), (.030, .646), (.095, .595))):
        at, n = Face.on(base, (0, 0, 0)).at(u, v)
        c = at[0] + n[0] * .034
        bottle(p, "torso", c, unit(A([.35, .94, 0]) - .0 * way), .86, ("#8FD8E6", "#BDEBDD", "#7FB7E0", "#D9F1F4")[i], ("#C58B55", CREAM, "#C58B55", CREAM)[i], 12)
    # One bottle up to the light, and a hand in the pocket's warmth.
    _, hold = arm(p, 1, (.330, .690, -.090), (.262, .860, -.262), (-.18, .92, -.30), (-.85, -.05, -.40), cream, "long", coral, (.62, .66, .70, .74), 1.22, .62, .04, 1.05, 1.0)
    bottle(p, "arm_r__Bottle", hold((-.052, -.080, .004)) + A([0, .026, -.006]), (.10, 1, .02), 1.35, "#8FE0EC", "#C58B55")
    arm(p, -1, (-.352, .690, .030), (-.248, .560, -.110), (.55, -.55, -.60), (1, .1, .45), cream, "long", coral, (.36, .40, .44, .48), 1.22, .55, .05, 1.05, 1.0)
    for s in (-1, 1):
        leg(p, s, navy, "#D9A45A", "#5B3B26", CREAM, coral, cream, tall=.22, low=.205, cuff_high=.060, wide=1.02, r=1.0, stitch=lit(navy, .35))
    return p


# ---------------------------------------------------------------- Mungo Reyes, who flies freight

def mungo():
    rust, rust_dark, fleece, navy = "#A8502F", "#74341E", "#FBE9C8", "#34506E"
    hair, hair_lit, stone = "#8F8A8C", "#BDB6B4", "#8B7A5E"
    p = Folk("mungo", "#A96B45", "#C04D3B", hip=.445, wide=1.12, head=1.03)
    solid = skull(1.05, 1.05, 1.15, .005)
    front = face(p, solid, (1.45, 1.25, 1.25), True, .55)
    Eyes(p, front, .075, .010, .039, .045, iris="#5A3A20", ink="#140D0B", lash="#2A1A14", lashes=0, big=.90, pupil=.70, smile=.35, lid=.92)
    brows(p, front, hair, [(.026, .076), (.056, .092), (.092, .087), (.122, .062)], .0180)
    mouth(p, front, "grin", .050, -.086, .034)
    crows_feet(p, front, 1.2)
    for s in (-1, 1):  # A wide gray moustache, brushed out to the sides.
        for i, (end, size) in enumerate((((.108, -.072), .026), ((.090, -.088), .020))):
            u = A([(.004, -.050 - i * .006), (.036, -.054 - i * .010), (.074, -.068 - i * .006), end])
            q, n = front.at(u[:, 0] * s, u[:, 1])
            p.add("head", (hair_lit, hair)[i], lock(q + n * [[.010], [.016], [.012], [.006]], size, .62, 3, 7, n.mean(0), groove=.08), "satin")
    mass = blend(.05, egg((0, 1.235, .034), (.214, .160, .190)), egg((0, 1.13, .09), (.186, .120, .108)))
    cap_of_hair(p, mass, blend(.05, FACE_WINDOW, egg((0, 1.20, -.15), (.30, .20, .13))), hair, 340)
    for s in (-1, 1):
        for i, d in enumerate((80, 100, 122, 146, 170)):
            strand(p, mass, [(s * (d - 4), 16), (s * d, -6), (s * (d + 3), -28), (s * (d + 6), -46)], .044, (hair_lit, hair)[i % 2], lift=.004)
    cap(p, navy, "#F2C76B", CREAM)
    # A flying jacket with a fleece collar, knitted at the hem, over a striped jersey.
    body = trunk(1.10, 1.06, .030)
    top(p, body, CREAM, tris=520, folds=[])
    bands(p, body, "#3E7F8C", (.585, .645, .705, .765, .825), .0130)
    seat(p, body, stone, .475)
    shape = grow(blend(.04, body, egg((0, .56, 0), (.290, .15, .236))), .022)
    gap = lambda y: np.interp(y, [.48, .70, .92], [.052, .058, .105])
    outer = wrap(p, shape, rust, .500, .905, gap, False, .024, 1400, wrinkles(1.1))
    a = np.radians(np.linspace(-78, 258, 57))
    for k, y in enumerate((.486, .508)):
        edge_line(p, outer, np.c_[.33 * np.cos(a), np.full(57, y), .28 * np.sin(a)], navy if k == 0 else lit(navy, .15), .0165, .0)
    for s in (-1, 1):
        y = np.linspace(.495, .860, 20)
        edge_line(p, outer, np.c_[s * (gap(y) + .002), y, np.full(20, -.26)], GOLD, .0062, .001, "metal")
        q = smooth_path([(s * .050, .800, -.235), (s * .092, .850, -.190), (s * .134, .900, -.110), (s * .146, .935, .0), (s * .098, .955, .100), (0, .960, .135)], 5)
        shag = .034 + .0035 * np.sin(np.arange(len(q)) * 2.1)
        shag[:3] = (.014, .024, .031)
        p.add("torso", fleece, sweep(q, shag, shag * .82, 9, Y))
        flank = Face.on(outer, (s * .165, .585, 0), yaw(-s * .45))
        slot = poly([(-.050, -.016), (.050, -.016), (.050, .016), (-.050, .016)], .008, 3)
        p.add("torso", rust_dark, flank.inlay(tilted(slot, (0, 0), -s * .45), .012, .10, (0, .6)), "satin")
    chest = Face.on(outer, (0, .72, 0))
    wing = A([(0, .006), (.018, .012), (.044, .016), (.036, .004), (.024, -.006), (0, -.010)])
    for s in (-1, 1):  # His pilot's wings.
        o = wing * [s, 1] + [-.158, .030]
        p.add("torso", GOLD, chest.inlay(o if s > 0 else o[::-1], .010, .10, (0, .6)), "metal")
    p.add("torso", "#C94F3D", chest.dot(-.158, .031, .0105, .015, sides=10), "gloss")
    # A steaming mug he brought himself, and a thumb in the pocket.
    _, hold = arm(p, 1, (.368, .668, -.065), (.268, .738, -.270), (-.55, .10, -.80), (-.82, .05, .45), rust, "long", navy, (.52, .55, .58, .62), 1.32, .55, .04, 1.15, 1.12)
    c = hold((-.058, -.078, -.002))
    rot = stand((.02, 1, .02))
    p.add("arm_r__Mug", "#F3D27A", turn(A([(0, -.050), (.038, -.050), (.044, -.044), (.046, .046), (.043, .052), (.038, .048), (.037, .030)]), 20, rot, c), "gloss")
    p.add("arm_r__Mug", "#5A2D1A", turn(A([(.038, .032), (.02, .034), (0, .034)]), 16, rot, c), "gloss")
    p.add("arm_r__Mug", "#C94F3D", turn(A([(.0445, -.012), (.0485, -.010), (.0490, .008), (.0450, .010)]), 20, rot, c), "gloss")
    arm(p, -1, (-.412, .690, .035), (-.300, .570, -.105), (.45, -.55, -.70), (1, .1, .45), rust, "long", navy, (.34, .36, .40, .44), 1.32, .60, .05, 1.15, 1.12)
    for s in (-1, 1):
        leg(p, s, stone, "#4B3A33", "#241C19", "#8A6A4A", GOLD, lit(stone, .16), tall=.19, low=.18, shoe=1.05, wide=1.06, r=1.02, stitch=lit(stone, .4))
    return p


MAKERS = [ilse, noor, mungo]

if __name__ == "__main__":
    asked = [a for a in sys.argv[1:] if not a.startswith("-")]
    for make in MAKERS:
        if not asked or make.__name__ in asked:
            make().write()
