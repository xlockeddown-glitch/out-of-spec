"""Slice 1265: the four people of Nearly, the village in the canyon.

    python tools/voxgen/cast1265_nearly_people.py [name ...]

Made from slice 503's pieces of clothing and hair, each with a build, hair and clothes of their own."""

from cute503_truck_people import *
from cast1054_cave_people import crows_feet, stand
from cast1081_far_people import wrinkled


def pot(p, part, tone, rim, line, at, rot, sides=22, finish="gloss"):
    """Something round that was turned on a wheel, with a lit edge where its line says so."""
    p.add(part, tone, turn(A(line), sides, rot, at), finish)
    if rim:
        r, h, thick = rim[1:]
        a = np.linspace(0, 2 * pi, 29)
        ring = np.c_[r * np.cos(a), np.full(29, h), r * np.sin(a)] @ rot.T + at
        p.add(part, rim[0], loop(ring, thick, thick, 7, rot @ Y), finish)


# ---------------------------------------------------------------- Mabs Dollop, who bakes

def mabs():
    dress, seam, apron, berry, sock = "#E4785F", "#A9473B", "#FFF3DC", "#8C3A5A", "#F3BE4B"
    hair, hair_lit = "#A4502C", "#D27A42"
    p = Folk("mabs", "#F2BE9A", "#EC6F5E", hip=.415, wide=1.16, head=1.06)
    solid = skull(1.12, 1.24, 1.08)
    front = face(p, solid, (1.1, .95, 1.05), True, 1.15, freckles="#C98258")
    Eyes(p, front, .076, .006, .044, .051, iris="#5E8A4E", ink="#15100C", lash="#5A2E1E", lashes=3, big=.90, pupil=.72, smile=.34)
    brows(p, front, hair, [(.027, .084), (.057, .104), (.090, .099), (.118, .076)], .0135)
    mouth(p, front, "grin", .062, -.076, .050, "#C2434B")
    crows_feet(p, front)
    # Red-brown hair in a big soft bun, with a curl on each side and a wooden spoon to hold it.
    mass = blend(.05, egg((0, 1.246, .034), (.226, .168, .200)), egg((0, 1.13, .09), (.196, .120, .108)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 440)
    for i, path in enumerate(([(-6, 54), (-30, 42), (-54, 27), (-72, 8)], [(-2, 60), (24, 46), (48, 30), (70, 8)], [(-20, 66), (-52, 50), (-76, 34), (-92, 12)], [(14, 68), (46, 54), (74, 36), (92, 12)])):
        strand(p, mass, path, .046, (hair_lit, hair)[i % 2], lift=.008)
    for s in (-1, 1):
        for i, d in enumerate((94, 116, 140, 164)):
            strand(p, mass, [(s * (d + 6), -34), (s * d, -10), (s * (d - 2), 18), (s * (d + 8), 48)], .048, (hair, hair_lit)[i % 2], lift=.005)
        q, n = lay(mass, [(s * 74, -18)], .010)
        p.add("head", hair_lit, snail(q[0], n[0], .046, s, .4, 1.25, 12, 5), "satin")
    bun = A([0, 1.470, .070])
    knot = egg(bun, (.118, .096, .112))
    p.add("head", hair, skin(knot, bun - .15, bun + .15, .011, 260), "satin")
    for i, d in enumerate((-150, -90, -30, 30, 90, 150)):
        t = np.radians(d)
        q = bun + np.stack([A([.106 * np.sin(t + b * 1.1) * np.cos(b), .098 * np.sin(b), -.102 * np.cos(t + b * 1.1) * np.cos(b)]) for b in np.linspace(-.5, 1.35, 7)])
        p.add("head", (hair_lit, hair)[i % 2], lock(q, .044, .55, 6, 7, unit(q[3] - bun), groove=.06), "satin")
    a, b = bun + A([-.200, .060, -.020]), bun + A([.150, -.040, .020])
    p.add("head", "#D9A56A", sweep(np.stack([a, (a + b) / 2, b]), .0100, .0100, 8, Y), "satin")
    p.add("head", "#D9A56A", skin(egg(a, (.044, .026, .020), spin(-.28)), a - .06, a + .06, .007, 110), "satin")
    tie_, _ = ring_on(grow(egg(bun - A([0, .070, 0]), (.100, .060, .096)), .002), bun - A([0, .075, 0]), n=29)
    p.add("head", sock, loop(tie_, .014, .014, 7, Y))
    # A coral dress under a large cream apron with a cherry on its pocket.
    body = trunk(1.16, 1.10, .066, .012)
    top(p, body, dress, tris=620)
    shape = gown(grow(body, .010), .285, .345, .94, .60)
    p.add("torso", dress, skin(shape, (-.44, .27, -.44), (.44, .66, .44), .0125, 900))
    a_ = np.linspace(0, 2 * pi, 57)
    edge_line(p, shape, np.c_[.36 * np.cos(a_), np.full(57, .305), .35 * np.sin(a_)], seam, .0100, .0)
    hang = grow(shape, .012)
    half = lambda y: np.interp(y, [.33, .58, .64, .84], [.205, .180, .132, .104])
    bib = lambda q: np.maximum.reduce([hang(q), np.abs(q[:, 0]) - half(q[:, 1]), .345 - q[:, 1], q[:, 1] - .600, q[:, 2] + .03])
    p.add("torso", apron, skin(bib, (-.26, .32, -.46), (.26, .63, 0), .0115, 700))
    chest = Face.on(grow(shape, .006), (0, .70, 0))
    plate_ = poly([(-.128, -.125), (.128, -.125), (.100, .120), (-.100, .120)], .022, 4)
    p.add("torso", apron, chest.inlay(plate_, .015, .07, (0, .4, .75)))
    p.add("torso", berry, chest.stitches(closed(plate_ * .88), .0024, .3, .018, .0155))
    y = np.linspace(.360, .585, 16)
    for s in (-1, 1):
        edge_line(p, hang, np.c_[s * (half(y) - .014), y, np.full(16, -.30)], berry, .0045, .001)
    x = np.linspace(-.188, .188, 19)
    edge_line(p, hang, np.c_[x, np.full(19, .360), np.full(19, -.36)], berry, .0045, .001)
    q, out = ring_on(grow(body, .016), (0, .598, 0), n=37)
    p.add("torso", berry, loop(q, .017, .008, 6, out))
    for s in (-1, 1):
        q = smooth_path([(s * .088, .805, -.19), (s * .106, .885, -.12), (s * .108, .930, .0), (s * .086, .870, .14), (s * .060, .600, .22)], 4)
        q = settle(grow(body, .010), q, 30)
        p.add("torso", apron, sweep(q, .018, .0080, 6, slope(grow(body, .010), q, 2e-3)))
    bow_tie(p, "torso", apron, (0, .600, .262), yaw(pi), .105)
    sack = Face.on(hang, (.098, .470, 0), yaw(-.34))
    box = poly([(-.060, -.056), (.060, -.056), (.060, .046), (-.060, .046)], .020, 4)
    p.add("torso", lit(apron, -.07), sack.inlay(box, .014, .10, (0, .5, .8)))
    for u, v in ((-.017, -.014), (.018, -.020)):
        at, n = sack.at(u, v)
        c = at[0] + n[0] * .016
        p.add("torso", "#D93B46", skin(ball(c, .0175), c - .025, c + .025, .0065, 80), "gloss")
        p.add("torso", "#4E8A4A", sweep(np.stack([c + [0, .014, -.004], c + [(.004 - u) * .5, .032, -.008], sack.at(.006, .030)[0][0] + n[0] * .020]), .0030, .0026, 5, X), "satin")
    p.add("torso", apron, collar_roll(.124, .946, .028))
    bow_tie(p, "torso", sock, (0, .905, -.190), pitch(-.20), .056, tails=False)
    # A bowl of pudding in the bend of one arm, and a whisk in the other hand.
    _, hold = arm(p, -1, (-.392, .668, -.090), (-.236, .628, -.318), (.75, .20, -.58), (.15, .92, .30), dress, "rolled", apron, (.22, .26, .30, .34), 1.30, .45, .06, 1.20, 1.16)
    c = hold((.020, -.050, -.034)) + A([.014, .075, .000])
    rot = stand((.10, 1, -.16))
    pot(p, "arm_l__Bowl", "#6FB6B0", ("#FFF3DC", .1140, .066, .0085), [(0, -.066), (.046, -.066), (.052, -.056), (.082, -.030), (.104, .010), (.114, .060), (.108, .066), (.098, .010), (.05, -.04), (0, -.05)], c, rot)
    p.add("arm_l__Bowl", "#FFF3DC", turn(A([(.0985, -.004), (.1055, .010), (.1085, .024), (.1030, .024)]), 24, rot, c), "gloss")
    swirl = [(0, .098), (.012, .092), (.022, .080), (.040, .078), (.050, .066), (.074, .062), (.088, .050), (.100, .044)][::-1]
    p.add("arm_l__Bowl", "#F7D283", turn(A(swirl), 24, rot, c), "gloss")
    q = c + rot @ A([0, .108, 0])
    p.add("arm_l__Bowl", "#D93B46", skin(ball(q, .0165), q - .024, q + .024, .0065, 80), "gloss")
    _, hold = arm(p, 1, (.396, .700, -.070), (.332, .880, -.262), (-.55, .25, -.80), (-.60, -.25, .75), dress, "rolled", apron, (.60, .64, .68, .72), 1.30, .55, .04, 1.18, 1.12)
    c = hold((-.046, -.080, -.006))
    way = unit(A([.12, .94, -.30]))
    rot = stand(way)
    p.add("arm_r__Whisk", "#D9A56A", turn(A([(0, -.082), (.014, -.080), (.0175, -.066), (.0135, .030), (.0165, .058), (.010, .064), (0, .064)]), 12, rot, c), "satin")
    for k in range(6):
        t = k * pi / 6
        side = rot @ A([np.cos(t), 0, np.sin(t)])
        u = np.linspace(-1, 1, 13)
        q = c + way * .060 + np.outer(.056 * np.sin(u * pi / 2) * np.cos(u * pi / 2)**.35 * 1.05, side) + np.outer(.140 * np.cos(u * pi / 2)**.60, way)
        p.add("arm_r__Whisk", "#DCE3EA", sweep(q, .0034, .0034, 5, np.cross(side, way)), "metal")
    q = c + way * .172
    p.add("arm_r__Whisk", "#F7D283", skin(blend(.02, ball(q, .026), egg(q + way * .026, (.014, .022, .014))), q - .06, q + .06, .0075, 120), "gloss")
    for s in (-1, 1):
        leg(p, s, apron, berry, "#4A2236", lit(berry, .3), sock, sock, tall=.17, low=.16, cuff_high=.036, shoe=1.06, wide=1.08, r=1.0, stitch=lit(berry, .45))
    return p


# ---------------------------------------------------------------- Tobin Pockett, who brings the tea

def tobin():
    jacket, seam, vest, stripe, pants = "#3F8F86", "#245C58", "#F2C14E", "#C98B22", "#5B4A70"
    hair, hair_lit, cream = "#3A2A2C", "#5C4444", "#FFF3DC"
    p = Folk("tobin", "#C98A5C", "#C9543F", hip=.575, wide=.86, head=.98)
    solid = skull(.92, .88, 1.10, .006)
    front = face(p, solid, (1.25, 1.45, 1.40), True, .60)
    Eyes(p, front, .070, .012, .038, .049, iris="#3E6E86", ink="#120D0C", lash="#20151A", lashes=0, big=.88, pupil=.66, smile=.05)
    brows(p, front, hair, [(.022, .100), (.050, .122), (.084, .118), (.112, .094)], .0150)
    mouth(p, front, "smile", .050, -.096)
    for s in (-1, 1):  # A thin mustache whose ends curl up.
        u = A([(.003, -.056), (.026, -.060), (.052, -.060), (.074, -.050), (.090, -.030), (.086, -.016)])
        at, n = front.at(u[:, 0] * s, u[:, 1])
        p.add("head", hair, lock(at + n * A([.006, .008, .010, .016, .022, .024])[:, None], .0150, .75, 4, 7, n.mean(0), groove=.05), "satin")
    # Dark hair combed flat to both sides, with one piece at the back that never stays down.
    mass = blend(.05, egg((0, 1.252, .034), (.200, .160, .196)), egg((0, 1.14, .09), (.172, .125, .106)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 420)
    for s in (-1, 1):
        for i, (a, b) in enumerate(((6, 60), (18, 66), (34, 72))):
            strand(p, mass, [(s * a, b), (s * (a + 24), b - 12), (s * (a + 46), b - 30), (s * (a + 62), b - 56)], .046, (hair_lit, hair)[i % 2], lift=.007)
        for i, d in enumerate((96, 120, 146, 170)):
            strand(p, mass, [(s * (d - 4), 34), (s * d, 10), (s * (d + 4), -14), (s * (d + 8), -40)], .046, (hair, hair_lit)[i % 2], lift=.004)
    for i, (x, back) in enumerate(((-.030, .060), (.006, .030), (.036, .070))):
        p.add("head", (hair, hair_lit)[i % 2], lock([(x * .5, 1.380, .060), (x, 1.440, .070 + back * .2), (x * 1.8, 1.492, .090 + back * .6), (x * 2.4, 1.500, .120 + back)], .032, .66, 6, 7, X, root=.5, groove=.05), "satin")
    # A short teal jacket, a yellow striped vest and a bow tie that is a little too big.
    body = trunk(.86, .92)
    top(p, body, cream, tris=460)
    seat(p, body, pants, .52)
    under = keep(.010, grow(body, .008), lambda q: .520 - q[:, 1])
    vee = lambda q: np.maximum.reduce([under(q), q[:, 1] - .850 - .42 * np.abs(q[:, 0]), .0 * q[:, 1] - 1])
    p.add("torso", vest, skin(vee, (-.26, .50, -.26), (.26, .93, .26), .0115, 620))
    for x in (-.090, -.054, -.020, .020, .054, .090):
        y = np.linspace(.540, .835, 16)
        edge_line(p, under, np.c_[np.full(16, x), y, np.full(16, -.24)], stripe, .0042, .001)
    for y in (.590, .660, .730, .800):
        q, n = Face.on(under, (0, 0, 0)).at(0, y)
        button(p, "torso", cream, lit(cream, -.3), q[0] + n[0] * .006, n[0], .0115)
    base = grow(body, .020)
    gap = lambda y: np.interp(y, [.50, .62, .80, .92], [.150, .124, .104, .088])
    outer = wrap(p, base, jacket, .535, .910, gap, False, .021, 1200, wrinkles(.86)[2:4])
    for s in (-1, 1):
        lapel(p, outer, s, lit(jacket, .14), seam, gap)
        y = np.linspace(.545, .690, 12)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(12, -.24)], seam, .0070, -.001)
        for k, tail_y in enumerate((.30,)):  # Two short tails at the back.
            q = smooth_path([(s * .085, .600, .190), (s * .098, .480, .238), (s * .100, .380, .262), (s * .088, tail_y, .262)], 4)
            p.add("torso", jacket, sweep(q, np.interp(np.linspace(0, 1, len(q)), [0, .5, 1], [.070, .074, .040]), .014, 9, Z))
    a_ = np.radians(np.linspace(-50, 230, 41))
    edge_line(p, outer, np.c_[.30 * np.cos(a_), np.full(41, .545), .25 * np.sin(a_)], seam, .0080, .0)
    p.add("torso", cream, collar_roll(.106, .944, .024))
    bow_tie(p, "torso", "#D9503F", (0, .905, -.178), pitch(-.16), .072, tails=False)
    q, n = Face.on(outer, (0, 0, 0)).at(-.150, .755)
    c = q[0] + n[0] * .012
    for k in range(6):  # A paper flower in the buttonhole.
        t = k * pi / 3
        d = c + A([.018 * np.cos(t), .018 * np.sin(t), 0])
        p.add("torso", "#F6A7B5", skin(egg(d, (.012, .012, .008)), d - .018, d + .018, .006, 40), "satin")
    p.add("torso", GOLD, skin(ball(c - [0, 0, .006], .010), c - .02, c + .02, .006, 40), "satin")
    # A tray with a teapot and two cups, and a folded cloth over the other arm.
    _, hold = arm(p, -1, (-.330, .690, -.080), (-.214, .745, -.322), (.50, .10, -.86), (.05, .98, .10), jacket, "long", cream, (.12, .14, .16, .20), 1.24, .55, .07, 1.04, 1.00)
    c = hold((.010, -.060, -.022)) + A([.022, .040, -.050])
    flat = stand((0, 1, 0))
    pot(p, "arm_l__Tray", "#B86B3C", ("#E3A15E", .1560, .010, .0090), [(0, -.006), (.150, -.006), (.158, .004), (.158, .014), (.148, .012), (.144, .002), (0, .002)], c, flat, 30, "satin")
    tea = c + A([.030, .066, .030])
    pot(p, "arm_l__Tray", "#F6E9CF", ("#D9503F", .0420, .052, .0060), [(0, -.064), (.040, -.064), (.046, -.056), (.070, -.024), (.072, .008), (.058, .038), (.040, .052), (.024, .062), (.012, .068), (0, .070)], tea, flat)
    k = tea + A([0, .082, 0])
    p.add("arm_l__Tray", "#D9503F", skin(ball(k, .0145), k - .022, k + .022, .0065, 60), "gloss")
    q = smooth_path([(.060, -.020, 0), (.092, -.006, 0), (.106, .026, 0), (.126, .044, 0)], 4) @ yaw(.5).T + tea
    p.add("arm_l__Tray", "#F6E9CF", sweep(q, np.linspace(.018, .0085, len(q)), None, 8, Z), "gloss")
    t = np.linspace(-1.25, 1.25, 11)
    q = np.c_[-.058 - .050 * np.cos(t), .042 * np.sin(t) - .004, 0 * t] @ yaw(.5).T + tea
    p.add("arm_l__Tray", "#D9503F", sweep(q, .0080, .0080, 7, Z), "gloss")
    for dx, dz, tone in ((-.088, -.030, "#7CC4B8"), (-.020, -.096, "#F2C14E")):
        cup = c + A([dx, .010, dz])
        pot(p, "arm_l__Tray", tone, ("#FFF8EA", .0330, .052, .0040), [(0, .0), (.018, .0), (.021, .006), (.031, .028), (.034, .052), (.030, .052), (.026, .030), (0, .026)], cup, flat, 18)
        p.add("arm_l__Tray", "#8E4A24", turn(A([(.031, .044), (0, .045)]), 16, flat, cup), "gloss")
        t = np.linspace(-1.3, 1.3, 9)
        q = np.c_[-.030 - .018 * np.cos(t), .030 + .014 * np.sin(t), 0 * t] + cup
        p.add("arm_l__Tray", tone, sweep(q, .0045, .0045, 6, Z), "gloss")
    _, hold = arm(p, 1, (.328, .668, -.040), (.238, .610, -.240), (-.60, -.20, -.76), (-.80, .10, .55), jacket, "long", cream, (.42, .46, .50, .54), 1.24, .55, .05, 1.04, 1.00)
    mid = A([.292, .640, -.130])
    for lift, tone, wide in ((.0, cream, .046), (.010, lit(cream, -.06), .034)):
        q = smooth_path([mid + [-.070, -.170, -.020], mid + [-.066, -.060, -.016], mid + [-.040, .050 + lift, -.010], mid + [.020, .062 + lift, .010], mid + [.066, -.010, .022], mid + [.072, -.120, .026]], 4)
        p.add("arm_r__Cloth", tone, sweep(q, wide, .0085, 8, Y))
    for s in (-1, 1):
        leg(p, s, pants, "#7A4630", "#2E1F1B", "#C98B5A", vest, lit(pants, .2), tall=.15, low=.14, shoe=1.10, wide=.90, r=.90, stitch=lit(pants, .35))
    return p


# ---------------------------------------------------------------- Bettina Thrum, who looks after the fan

def bettina():
    suit, seam, shirt, sun, teal = "#5D7FB8", "#35507F", "#F6DFAE", "#F0A93B", "#2F8F8A"
    hair, hair_lit = "#CFCBD8", "#F7F3F4"
    p = Folk("bettina", "#8C5A3C", "#B4483C", hip=.440, wide=1.00, head=1.02)
    solid = skull(1.02, 1.06, 1.00)
    front = face(p, solid, (1.2, 1.0, 1.1), True, .55)
    Eyes(p, front, .076, .008, .043, .049, iris="#4A3018", ink="#0F0A08", lash="#231515", lashes=2, big=.90, pupil=.70, smile=.28, lid=.94)
    brows(p, front, hair, [(.026, .082), (.056, .102), (.092, .096), (.122, .070)], .0155)
    mouth(p, front, "grin", .058, -.078, .042, "#A83F42")
    wrinkled(p, front)
    glasses(p, front, sun, r=.064, h=.060)
    # Silver hair that the fan has blown to one side for thirty years.
    mass = blend(.05, egg((.010, 1.252, .036), (.216, .172, .200)), egg((0, 1.13, .09), (.186, .124, .108)))
    cap_of_hair(p, mass, FACE_WINDOW, hair, 420)
    swept = ((-.150, 1.250, -.110), (-.110, 1.312, -.120), (-.060, 1.352, -.100), (-.125, 1.330, .000), (-.060, 1.395, .000), (.010, 1.410, -.030), (-.110, 1.330, .110), (-.030, 1.392, .110), (.050, 1.392, .070))
    for i, root in enumerate(swept):
        r = A(root)
        far = 1 + .16 * (i % 3)
        q = [r, r + A([.070, .050, .000]), r + A([.170 * far, .070, .012]), r + A([.265 * far, .046 + .02 * (i % 2), .030]), r + A([.330 * far, .066 + .03 * (i % 2), .046])]
        p.add("head", (hair_lit, hair)[i % 2], lock(q, .066, .62, 9, 9, Y, root=.55, groove=.06), "satin")
    for i, d in enumerate((84, 104, 126, 150, 174, 198, 222, 246, 268)):
        strand(p, mass, [(d - 10, 32), (d, 10), (d + 2, -12), (d - 8, -38)], .050, (hair, hair_lit)[i % 2], lift=.005)
    headphones(p, teal, "#2C3552")
    # Overalls with the sleeves of a warm striped shirt, and a belt with tools.
    body = trunk(1.02, 1.00, .020)
    top(p, body, shirt, tris=560)
    bands(p, body, sun, (.690, .745, .800, .855), .0100)
    dungarees(p, body, suit)
    roll_neck(p, sun, .930, .110, .032)
    q, out = ring_on(grow(body, .020), (0, .545, 0), n=41)
    p.add("torso", "#7A4A2E", loop(q, .020, .009, 6, out), "satin")
    buckled = Face.on(grow(body, .020), (0, .545, 0))
    at, n = buckled.at(0, 0)
    p.add("torso", GOLD, skin(block(at[0] + n[0] * .010, (.030, .024, .008), .008), at[0] - .05, at[0] + .05, .007, 90), "metal")
    for s, tone in ((-1, "#D9503F"), (1, sun)):  # A screwdriver and a feather duster in two loops.
        f = Face.on(grow(body, .022), (s * .190, .520, 0), yaw(-s * .85))
        at, n = f.at(0, 0)
        c = at[0] + n[0] * .020
        p.add("torso", tone, turn(A([(0, -.010), (.014, -.008), (.016, .034), (.011, .050), (0, .054)]), 10, stand((s * .10, 1, 0)), c), "gloss")
        p.add("torso", "#C9D2DC", turn(A([(.005, -.090), (.005, -.008), (0, -.008)]), 8, stand((s * .10, 1, 0)), c), "metal")
    # A small oil can in one hand; the other holds up a paper windmill to see how the air is.
    _, hold = arm(p, -1, (-.352, .672, -.050), (-.268, .640, -.250), (.55, -.05, -.83), (.82, .05, .45), shirt, "rolled", sun, (.54, .58, .62, .66), 1.28, .55, .04, 1.08, 1.02)
    c, rot = hold((.052, -.078, -.006)), stand((.0, 1, .05))
    pot(p, "arm_l__OilCan", "#D9503F", (GOLD, .0480, -.052, .0055), [(0, -.056), (.046, -.056), (.050, -.048), (.050, .010), (.040, .030), (.016, .052), (.012, .066), (0, .068)], c, rot, 20, "gloss")
    q = smooth_path([c + [0, .060, 0], c + [.006, .100, -.020], c + [.022, .140, -.070], c + [.030, .160, -.120]], 4)
    p.add("arm_l__OilCan", GOLD, sweep(q, np.linspace(.0090, .0038, len(q)), None, 8, X), "metal")
    _, hold = arm(p, 1, (.366, .700, -.050), (.318, .880, -.238), (-.50, .30, -.80), (-.62, -.15, .76), shirt, "rolled", sun, (.62, .66, .70, .74), 1.28, .55, .04, 1.08, 1.02)
    c = hold((-.044, -.080, -.006))
    way = unit(A([.10, .98, -.12]))
    p.add("arm_r__Windmill", "#D9A56A", turn(A([(0, -.100), (.0085, -.098), (.0085, .200), (0, .202)]), 9, stand(way), c), "satin")
    hub = c + way * .190 + A([0, 0, -.020])
    for k in range(8):
        t = k * pi / 4
        d, side = A([np.cos(t), np.sin(t), 0]), A([-np.sin(t), np.cos(t), 0])
        rows = []
        for v, w, bend in ((.010, .010, .0), (.045, .036, .010), (.080, .044, .018), (.104, .030, .014)):
            rows.append([hub + d * v + side * w * u + A([0, 0, -.014 * u - bend * max(u, 0)]) for u in np.linspace(-.35, 1, 6)])
        p.add("arm_r__Windmill", ("#F06A5A", "#FFF3DC", "#F2C14E", "#4FB0A6")[k % 4], cloth(A(rows), .004), "satin")
    f = hub + A([0, 0, -.018])
    p.add("arm_r__Windmill", GOLD, skin(ball(f, .0135), f - .02, f + .02, .006, 60), "gloss")
    for s in (-1, 1):
        leg(p, s, suit, "#9A5B34", "#3B261D", lit("#9A5B34", .3), sun, lit(suit, .25), tall=.20, low=.19, cuff_high=.046, shoe=1.06, wide=1.02, r=1.02, stitch=lit(suit, .45))
    return p


# ---------------------------------------------------------------- Osric Fenn, the night watchman

def osric():
    coat, seam, gown_, pale, moon = "#4B4A86", "#2E2D5C", "#EFE3F2", "#B9A8D6", "#F6C85A"
    hair, hair_lit = "#8A8494", "#B7B0BE"
    p = Folk("osric", "#EFC0A4", "#E67B6C", hip=.450, wide=1.10, head=1.05)
    solid = skull(1.08, 1.20, 1.10)
    front = face(p, solid, (1.35, 1.25, 1.35), True, 1.10)
    Eyes(p, front, .076, .004, .040, .046, iris="#5B6E9A", ink="#14110F", lash="#54484C", lashes=0, big=.88, pupil=.74, smile=.10, lid=.60)
    brows(p, front, hair, [(.026, .094), (.056, .112), (.092, .098), (.122, .066)], .0190)
    mouth(p, front, "smile", .046, -.090)
    for s in (-1, 1):  # A walrus mustache.
        u = A([(.003, -.052), (.030, -.056), (.058, -.072), (.074, -.100), (.072, -.122)])
        at, n = front.at(u[:, 0] * s, u[:, 1])
        p.add("head", hair_lit, lock(at + n * .0110, .0290, .66, 5, 9, n.mean(0), groove=.07), "satin")
    mass = blend(.05, egg((0, 1.235, .034), (.222, .160, .196)), egg((0, 1.13, .09), (.192, .120, .108)))
    cap_of_hair(p, mass, blend(.05, FACE_WINDOW, egg((0, 1.20, -.15), (.30, .20, .13))), hair, 360)
    for s in (-1, 1):
        for i, d in enumerate((80, 100, 122, 148, 172)):
            strand(p, mass, [(s * (d - 4), 12), (s * d, -8), (s * (d + 5), -28), (s * (d - 4), -46)], .050, (hair_lit, hair)[i % 2], lift=.006)
    # A long striped nightcap with a bobble, because he is always ready.
    line = smooth_path([(0, 1.330, .010), (.010, 1.440, .020), (.060, 1.530, .050), (.150, 1.545, .085), (.232, 1.470, .110), (.258, 1.360, .120)], 6)
    k = len(line)
    size = np.interp(np.linspace(0, 1, k), [0, .18, .42, .70, 1], [.212, .182, .120, .070, .034])
    p.add("head", coat, sweep(line, size, size * .95, 20, Z))
    for i in range(3, k - 2, 4):
        p.add("head", pale, sweep(line[i:i + 2] + 0, size[i:i + 2] + .0035, size[i:i + 2] * .95 + .0035, 20, Z))
    q, out = ring_on(grow(egg((0, 1.245, .020), (.220, .165, .205)), .004), (0, 1.318, .010), n=41)
    q[:, 1] += .030 * (-q[:, 2] / .2)
    p.add("head", gown_, loop(q, .036, .024, 9, Y))
    bob = line[-1] + A([.004, -.046, .002])
    p.add("head", moon, skin(lambda q_: ball(bob, .046)(q_) + .004 * np.sin(q_[:, 0] * 170) * np.sin(q_[:, 1] * 150) * np.sin(q_[:, 2] * 160), bob - .07, bob + .07, .0085, 300), "cloth")
    # A watchman's greatcoat over a nightshirt.
    body = trunk(1.12, 1.10, .056, .012)
    top(p, body, gown_, tris=460, folds=[])
    low = gown(grow(body, .008), .315, .300, .92, .60)
    p.add("torso", gown_, skin(low, (-.38, .30, -.38), (.38, .66, .38), .0125, 620))
    for x in (-.080, -.040, .0, .040, .080):
        y = np.linspace(.335, .885, 24)
        edge_line(p, blend(.01, low, body), np.c_[np.full(24, x), y, np.full(24, -.30)], pale, .0036, .002)
    shape = gown(grow(body, .024), .270, .345, .94, .60)
    gap = lambda y: np.interp(y, [.27, .50, .74, .93], [.135, .118, .104, .120])
    outer = wrap(p, shape, coat, .275, .918, gap, False, .026, 1700,
                 [((s * x, .54, -.10), (s * x * 1.2, .28, -.18), .028, h) for s in (-1, 1) for x, h in ((.20, .011), (.27, -.010))] + wrinkles(1.12)[2:4])
    for s in (-1, 1):
        lapel(p, outer, s, lit(coat, .16), seam, gap)
        y = np.linspace(.285, .690, 22)
        edge_line(p, outer, np.c_[s * (gap(y) + .004), y, np.full(22, -.28)], seam, .0085, -.001)
        for y in (.460, .560, .660):  # Two rows of moon-yellow buttons.
            at, n = Face.on(outer, (0, 0, 0)).at(s * .160, y)
            button(p, "torso", moon, lit(moon, -.3), at[0] + n[0] * .004, n[0], .0165)
        flank = Face.on(outer, (s * .245, .415, 0), yaw(-s * .80))
        flap = poly([(-.060, -.020), (.060, -.020), (.060, .022), (-.060, .022)], .010, 3)
        p.add("torso", lit(coat, .12), flank.inlay(flap, .017, .10, (0, .6), sink=0))
    a_ = np.radians(np.linspace(-62, 242, 57))
    edge_line(p, outer, np.c_[.36 * np.cos(a_), np.full(57, .290), .35 * np.sin(a_)], seam, .0100, .0)
    p.add("torso", lit(coat, .16), collar_roll(.130, .946, .034))
    at, n = Face.on(outer, (0, 0, 0)).at(-.170, .765)
    star = [(.030 * (1 if i % 2 == 0 else .50) * np.sin(i * pi / 5), .030 * (1 if i % 2 == 0 else .50) * np.cos(i * pi / 5)) for i in range(10)]
    f = Face.on(outer, (-.170, .765, 0), yaw(.45))
    p.add("torso", moon, f.inlay(poly(star, .003, 2), .012, .10, (0, .6), sink=0), "metal")
    # A lantern held up, and a pillow under the other arm.
    _, hold = arm(p, -1, (-.392, .700, -.080), (-.330, .860, -.280), (.40, .10, -.90), (.75, -.30, .60), coat, "long", lit(coat, .2), (.60, .64, .68, .72), 1.32, .50, .05, 1.16, 1.10)
    ring_ = hold((.044, -.084, -.006))
    c = ring_ + A([0, -.155, 0])
    flat = stand((0, 1, 0))
    t = np.linspace(0, pi, 15)
    p.add("arm_l__Lantern", "#8A6A3A", sweep(np.c_[.050 * np.cos(t), .062 + .090 * np.sin(t), 0 * t] + c, .0050, .0050, 6, Z), "metal")
    p.add("arm_l__Lantern", "#8A6A3A", turn(A([(0, -.074), (.056, -.074), (.060, -.066), (.056, -.054), (.046, -.050)]), 20, flat, c), "metal")
    p.add("arm_l__Lantern", "#8A6A3A", turn(A([(.050, .048), (.058, .050), (.050, .066), (.024, .082), (.014, .096), (0, .098)]), 20, flat, c), "metal")
    p.add("arm_l__Lantern", "#FFD978", turn(A([(.044, -.052), (.052, -.030), (.054, .000), (.052, .030), (.046, .050)]), 20, flat, c), "gloss")
    for k in range(4):
        t = k * pi / 2 + pi / 4
        d = A([np.cos(t), 0, np.sin(t)])
        p.add("arm_l__Lantern", "#8A6A3A", sweep(np.stack([c + d * r + [0, h, 0] for r, h in ((.050, -.056), (.057, 0), (.050, .054))]), .0044, .0044, 5, np.cross(d, Y)), "metal")
    arm(p, 1, (.398, .640, -.020), (.300, .520, -.190), (-.55, -.05, -.82), (-.70, .30, .60), coat, "long", lit(coat, .2), (.30, .34, .38, .42), 1.32, .45, .06, 1.16, 1.10)
    c, rot = A([.352, .520, -.030]), yaw(.10) @ spin(.12)
    half_ = A([.055, .100, .150])

    def pillow(q):
        u = (q - c) @ rot / half_
        puff = .30 + .70 * np.clip(1 - np.maximum(np.abs(u[:, 1]), np.abs(u[:, 2]))**2, 0, 1)
        return np.maximum.reduce([np.abs(u[:, 0]) - puff, np.abs(u[:, 1]) - 1 + .05 * u[:, 2]**2 * 0, np.abs(u[:, 2]) - 1]) * .050
    p.add("arm_r__Pillow", "#FFF8EA", skin(pillow, c - .20, c + .20, .0110, 420))
    edge = []
    for a, b in (((-1, -1), (-1, 1)), ((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1))):
        for t in np.linspace(0, 1, 9)[:-1]:
            v, w = np.array(a) * (1 - t) + np.array(b) * t
            edge.append(c + rot @ A([0, v * .099, w * .149]))
    edge.append(edge[0])
    p.add("arm_r__Pillow", pale, loop(A(edge), .0080, .0080, 6, rot @ X))
    for s in (-1, 1):
        leg(p, s, pale, "#D98AA0", "#8A4A60", "#F7C6D2", gown_, lit(pale, .2), tall=.12, low=.11, shoe=1.16, wide=1.08, r=1.0, laced=False, stitch=None)
    return p


MAKERS = [mabs, tobin, bettina, osric]

if __name__ == "__main__":
    asked = [a for a in sys.argv[1:] if not a.startswith("-")]
    for make in MAKERS:
        if not asked or make.__name__ in asked:
            make().write()
