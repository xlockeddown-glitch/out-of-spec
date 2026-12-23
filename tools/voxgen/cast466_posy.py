"""Posy: the smallest of them, under the biggest hat, with one seedling in a jar that she never puts down."""
from cast466_kit import *

SKIN, WARM, DEEP, FRECKLE = "#E8AE84", "#DC5C44", "#944A30", "#B4683E"
HAIR, HAIR_LIT, TIE = "#54301D", "#6C4026", "#C08A3C"
CLOTH, CLOTH_DARK, SEAM = "#4D6029", "#3D4C20", "#B4BC78"
PANTS, PANTS_SEAM, FLAP = "#7D6440", "#C9B48A", "#A98F64"
CREAM, CREAM_SEAM, BAND = "#C6B48D", "#8C7750", "#5C6D3A"
LEAF, STEM, SOIL, SOIL_LIT = "#5FA41C", "#6FAE34", "#6B4026", "#8E5C3A"

posy = Person("posy", {"torso": (0, .42, 0), "head": (0, .800, .01), "arm_l": (-.145, .692, 0), "arm_r": (.145, .692, 0),
                       "leg_l": (-.085, .42, 0), "leg_r": (.085, .42, 0)})
SKULL = blend(.07, egg((0, 1.020, .005), (.182, .164, .166)), egg((-.050, .925, -.040), (.108, .086, .104)), egg((.050, .925, -.040), (.108, .086, .104)))
JACKET = blend(.05, form([(.355, .222, .182, .182), (.46, .196, .162, .164), (.56, .170, .142, .142), (.67, .150, .118, .122), (.745, .108, .090, .096), (.80, .070, .066, .070)],
                         2.2, [(5, .2, .045), (3, 1.0, .03)]), limb([(-.118, .694, 0), (.118, .694, 0)], [.070, .070]))
JACKET = creased(JACKET, [((-.17, .50, -.08), (-.05, .47, -.16), .016, -.005), ((.17, .51, -.08), (.05, .475, -.16), .016, -.005),
                          ((-.16, .52, .10), (.10, .48, .17), .018, .006), ((.16, .55, .10), (-.08, .52, .16), .018, .006)])
C, R = A([0, 1.030, .016]), A([.194, .172, .180])


def head():
    neck = limb([(0, .755, .012), (0, .90, .010)], [.052, .054])
    head_on(posy, SKULL, ((0, .950, -.166), (.021, .018, .021)), neck, SKIN, WARM, (.186, .945, .010, .92, .5), (.108, .915, -.12),
            (-.23, .74, -.24), (.23, 1.21, .20), ear_dark="#9A4A30")
    front = Face.on(SKULL, (0, .965, 0))
    Eyes(posy, front, .073, .022, .039, .049, iris="#5A3018", ink="#1C0E08", lash="#2A150D", lashes=2, look=(.0, .0), big=1.0, pupil=.68, line=.0048, smile=.12)
    brow(posy, front, HAIR, [(-.040, .082), (-.066, .092), (-.094, .088), (-.114, .074)], .0092, lift=.004)
    brow(posy, front, HAIR, [(.040, .082), (.066, .092), (.094, .088), (.114, .074)], .0092, lift=.004)
    smile(posy, front, [(-.040, -.064), (-.022, -.076), (.0, -.081), (.022, -.076), (.040, -.064)], "#9C4430", .0044)
    rng = np.random.default_rng(3)
    for s in (-1, 1):
        for u, v in ((.050, -.036), (.068, -.030), (.086, -.037), (.060, -.049), (.078, -.051), (.098, -.050), (.104, -.031), (.044, -.052)):
            posy.add("head", FRECKLE, front.inlay(oval((s * u + .004 * rng.random(), v + .004 * rng.random()), .0040, .0036, 6), .0008, .5, (0,), sink=.0004), "skin")
    for u, v in ((-.008, -.006), (.009, -.002), (.001, -.016)):
        posy.add("head", FRECKLE, front.dot(u, v, .0036, .0010, sides=6), "skin")


def hair():
    cap = cut(.02, egg(C, R), egg((0, .925, -.19), (.158, .178, .165)))
    posy.add("head", HAIR, skin(cap, (-.23, .82, -.18), (.23, 1.22, .22), .0130, 160), "satin")

    def on(az, y, out):
        k = max(0.05, 1 - ((y - C[1]) / R[1])**2)**.5 if y > C[1] - .02 else 1
        return A([sin(az) * (R[0] * k + out), y, C[2] - cos(az) * (R[2] * k + out)])
    # Waves from under the hat down past the jaw, kicked out at the ends; longest at the back.
    rng = np.random.default_rng(12)
    for i, az in enumerate(np.linspace(1.02, 2 * pi - 1.02, 12)):
        back = 1 - abs(az - pi) / 2.2
        low = .845 - .055 * back - .02 * rng.random()
        sway = .035 * (1 if i % 2 else -1)
        pts = [on(az, 1.065 - .030 * back, -.045), on(az + sway, 1.015 - .022 * back, .012), on(az - sway, .945, .016), on(az + sway * .6, low + .035, .010), on(az + sway * 2.2, low - .012, .046)]
        posy.add("head", HAIR_LIT if i % 3 == 1 else HAIR, comb(pts, .050, [sin(az), 0, -cos(az)], .52, 8, 3, .12, belly=.3), "satin")
    # The fringe: parted on her left, swept across both ways over the brow.
    for a, b, c, d, size in (((.055, 1.105, -.110), (-.010, 1.090, -.176), (-.085, 1.068, -.190), (-.140, 1.022, -.150), .046),
                             ((.060, 1.100, -.110), (.030, 1.086, -.182), (-.020, 1.060, -.206), (-.062, 1.046, -.204), .038),
                             ((.060, 1.090, -.100), (.100, 1.062, -.164), (.142, 1.028, -.156), (.166, .985, -.128), .044),
                             ((-.095, 1.080, -.110), (-.156, 1.042, -.130), (-.176, .980, -.112), (-.170, .900, -.112), .042),
                             ((.105, 1.055, -.095), (.172, 1.010, -.104), (.186, .960, -.086), (.172, .885, -.098), .042)):
        posy.add("head", HAIR_LIT if size in (.038, .044) else HAIR, comb([a, b, c, d], size, A([(b[0] + c[0]) / 2, .05, -.16]), .50, 9, 4, .12, belly=.3), "satin")
    # The braid, over her right shoulder.
    path = smooth_path(A([(.176, .935, -.020), (.206, .860, -.062), (.198, .770, -.112), (.176, .690, -.150), (.168, .625, -.164)]), 4)
    n = 9
    for i in range(n):
        k = i / (n - 1) * (len(path) - 3)
        j = int(k)
        m = path[j] + (path[j + 1] - path[j]) * (k - j)
        way = unit(path[min(j + 2, len(path) - 1)] - path[j])
        side = unit(np.cross(way, A([.5, .1, -1])))
        out = unit(np.cross(side, way))
        s = 1 if i % 2 else -1
        fat = .040 - .010 * i / n
        q = [m - way * fat * .9 + side * s * fat * .72, m + side * s * fat * .55 + out * fat * .30, m + way * fat * .9 - side * s * fat * .10 + out * fat * .10, m + way * fat * 1.75 - side * s * fat * .40 - out * fat * .2]
        posy.add("head__SideBraid", HAIR_LIT if i % 2 else HAIR, comb(q, fat * .95, out, .62, 8, 3, .22, root=.45, tip=.25, belly=.5), "satin")
    end, way = path[-2], unit(path[-1] - path[-4])
    x = unit(np.cross(way, X))
    y = np.cross(way, x)
    t = np.linspace(0, 2 * pi, 15)
    for k in (-.007, .007):
        posy.add("head__SideBraid", TIE, loop(end + way * k + np.outer(np.cos(t), x) * .031 + np.outer(np.sin(t), y) * .031, .0095, sides=6, normal=way), "satin")
    for dx, dz, k in ((-.018, -.008, 0), (.018, -.004, 1), (.0, -.020, 0), (.002, .014, 1)):
        posy.add("head__SideBraid", HAIR_LIT if k else HAIR, comb([end, end + way * .030 + [dx, 0, dz], end + way * .062 + [dx * 1.3, 0, dz], end + way * .088 + [dx * .5, 0, dz - .008]], .024, [dx, 0, dz - .02], .7, 7, 3, .1), "satin")


def hat():
    """Canvas, floppy, washed a hundred times: a crown in six pieces, a green band, a brim with a life of its own."""
    part = "head__SunHat"
    tip = pitch(.17) @ spin(-.06)
    mid = A([0, 1.075, .012])
    a = np.linspace(0, 2 * pi, 49) + pi / 2
    front = np.maximum(0, -np.sin(a))**2
    sides = np.abs(np.cos(a))**2
    grid = []
    for r, y, wave in ((.004, .212, 0), (.060, .208, 0), (.106, .189, 0), (.143, .155, 0), (.166, .110, 0), (.177, .068, 0), (.184, .030, 0), (.196, .004, .0), (.232, -.012, .25), (.278, -.030, .62), (.322, -.056, .95), (.348, -.082, 1.15)):
        deep = r * (1 - .03 * (r < .19))
        up = y + wave * (.012 * np.sin(3 * a + .8) + .009 * np.sin(5 * a + 2.0) + .058 * front - .030 * sides)
        lump = 1 + (.012 * np.cos(6 * a) if .05 < r < .18 else 0)
        grid.append(np.c_[np.cos(a) * r * lump, up * np.ones(49), np.sin(a) * deep * lump * (1 - .10 * wave * front)] @ tip.T + mid)
    g = A(grid)
    posy.add(part, CREAM, cloth(g[::-1], .0100))
    n = unit(np.cross(np.gradient(g, axis=1), np.gradient(g, axis=0)))
    n *= np.sign((n[3] * (g[3] - mid)).sum(1).mean())

    def along(row, lift):
        i = int(row)
        k = row - i
        j = min(i + 1, len(g) - 1)
        return g[i] * (1 - k) + g[j] * k + n[i] * lift, n[i]
    for row in (9.6, 10.7):
        q, m = along(row, .0062)
        posy.add(part, CREAM_SEAM, run(q, m, .0020, .026))
    # The band, with an edge to it.
    rows = []
    for row, lift in ((4.45, .002), (4.5, .012), (5.4, .013), (6.35, .013), (6.4, .002)):
        rows.append(along(row, lift)[0])
    posy.add(part, BAND, sheet(rows, False, out=mid))
    for row in (4.7, 6.2):
        q, m = along(row, .0145)
        posy.add(part, SEAM, run(q, m, .0018, .024))
    for i in range(6):
        col = 4 + i * 8
        q = np.stack([along(r, .0062)[0][col] for r in np.linspace(.6, 4.4, 7)])
        m = np.stack([along(r, 0)[1][col] for r in np.linspace(.6, 4.4, 7)])
        posy.add(part, CREAM_SEAM, run(q, m, .0018, .022))
    posy.add(part, CREAM, skin(egg(g[0].mean(0) + [0, .006, 0], (.017, .010, .017)), g[0].mean(0) - .03, g[0].mean(0) + .03, .008, 50))
    # Rivets where the brim folds.
    for col in (19, 32):
        q, m = along(9.0, .004)
        rot = lean(Y, m[col])
        for r, h, color in ((.0135, .005, STUD), (.0060, .009, STEEL_DARK)):
            posy.add(part, color, skin(egg(q[col], (r, h, r), rot), q[col] - .022, q[col] + .022, .0055, 60), "metal")


def torso():
    hole = egg((0, .800, -.040), (.056, .080, .056))
    posy.add("torso", CLOTH, skin(cut(.006, keep(.006, JACKET, above(.385), below(.765)), hole), (-.27, .36, -.23), (.27, .80, .23), .0115, 620))
    p, n = girdle(JACKET, .396, 45)
    posy.add("torso", CLOTH_DARK, loop(p + n * .001, .012, .0075, 6, n))
    posy.add("torso", SEAM, run(p + n * .009 + [0, .002, 0], n))
    collar(posy, CLOTH, (0, .758, .008), .070, .068, .054, .036, .40, .85, seam=SEAM)
    front = Face.on(JACKET, (0, .56, 0))
    posy.add("torso", CLOTH, front.inlay(poly([(-.020, -.160), (.022, -.160), (.020, .170), (-.018, .170)], .004, 2), .006, .12, (0, .6)))
    for s in (-1, 1):
        posy.add("torso", SEAM, front.stitches([(s * .013, -.152), (s * .013, .16)], .0019, .36, .024, .0068))
    for v in (-.125, -.060, .120):
        posy.add("torso", STUD, front.dot(.001, v, .0098, .012, sides=10, base=.005), "metal")
    for s in (-1, 1):
        pocket(posy, "torso", Face.on(JACKET, (0, .455, 0), yaw(-s * .60)), (0, .002), .056, .044, CLOTH, SEAM, FLAP, puff=.015)
        q, m = lay(JACKET, [(s * .055, .755, -.09), (s * .09, .725, -.10), (s * .128, .70, -.075)], 4)
        posy.add("torso", SEAM, run(q + m * .001, m))
    q, m = lay(JACKET, [(-.13, .69, .09), (-.07, .675, .12), (0, .67, .125), (.07, .675, .12), (.13, .69, .09)], 4)
    posy.add("torso", SEAM, run(q + m * .001, m))
    back = Face.on(JACKET, (0, .52, 0), yaw(pi))
    patch(posy, "torso", back, tilted(box(.040, .036, .010), (.070, -.040), .15), FLAP, "#6B5636", .006, long=.026, seed=4)
    # A pouch on her right hip, on a strap across the hem.
    side = Face.on(blend(.02, JACKET, egg((0, .40, 0), (.215, .16, .176))), (0, .43, 0), yaw(-1.38))
    pocket(posy, "torso", side, (.0, -.020), .040, .052, "#6A6B36", SEAM, "#54562A", puff=.050)
    posy.add("torso", "#54562A", side.inlay(poly([(-.011, .02), (.011, .02), (.011, .078), (-.011, .078)], .003, 2), .008, .2, (0, .6)))


JAR = A([0, .478, -.268])


def jar():
    part = "torso__SeedlingJar"
    a = np.linspace(0, 2 * pi, 21)[:-1]

    def turned(rows, wob=0.0):
        return [np.c_[np.cos(a) * r * (1 + wob * np.sin(3 * a + y * 90)), np.full(20, y), np.sin(a) * r * (1 + wob * np.sin(3 * a + y * 90))] + JAR for r, y in rows]
    glass = [(.001, .0), (.050, .0), (.060, .008), (.062, .030), (.062, .082), (.055, .098), (.049, .104), (.049, .112)]
    posy.add(part, "#3E5C58", sheet(turned(glass), True, -Y, None, JAR + [0, .05, 0]), "glass")
    ring = np.linspace(0, 2 * pi, 21)
    for y, r, fat in ((.112, .050, .0055), (.102, .052, .0040)):
        posy.add(part, "#CFE6E0", loop(JAR + np.c_[np.cos(ring) * r, np.full(21, y), np.sin(ring) * r], fat, sides=6), "gloss")
    posy.add(part, "#CFE6E0", loop(JAR + np.c_[np.cos(ring) * .055, np.full(21, .004), np.sin(ring) * .055], .0045, sides=5), "gloss")
    for u, r in ((-2.10, .0040), (-1.86, .0024)):
        q = JAR + np.c_[np.cos(u) * .0635 * np.ones(4), np.linspace(.030, .080, 4), np.sin(u) * .0635 * np.ones(4)]
        posy.add(part, "#FFFFFF", sweep(q, r, .0014, 5, A([cos(u), 0, sin(u)])), "gloss")
    # Soil, crumbs and all, and the one seedling.
    posy.add(part, SOIL, sheet(turned([(.001, .006), (.050, .006), (.057, .014), (.057, .052), (.048, .060), (.024, .064), (.001, .066)], .025), True, -Y, Y, JAR + [0, .03, 0]))
    rng = np.random.default_rng(2)
    for i in range(9):
        k, r = rng.random() * 6.28, .046 * rng.random()**.5
        q = JAR + [cos(k) * r, .061, sin(k) * r]
        s = .006 + .004 * rng.random()
        posy.add(part, SOIL_LIT if i % 2 else SOIL, skin(egg(q, (s, s * .8, s)), q - .015, q + .015, .0055, 26))
    for i in range(7):
        k = -pi / 2 + (rng.random() - .5) * 2.6
        q = JAR + [cos(k) * .0565, .016 + .034 * rng.random(), sin(k) * .0565]
        posy.add(part, SOIL_LIT, skin(egg(q, (.006, .004, .006)), q - .012, q + .012, .0050, 24))
    top = JAR + [.003, .150, -.004]
    posy.add(part, STEM, sweep(smooth_path(A([JAR + [0, .058, 0], JAR + [-.004, .100, -.002], top]), 4), [.0068] * 4 + [.0060] * 5, None, 7), "satin")
    for s, big, droop in ((-1, 1.0, .10), (1, .92, .22)):
        rot = yaw(.25 * s) @ spin(s * (.42 - droop))
        c = top + rot @ A([s * .040 * big, .004, -.004])
        leaf = blend(.012, egg(c, A([.036, .0085, .025]) * big, rot), egg(c - rot @ A([s * .024, 0, 0]), A([.020, .0085, .013]) * big, rot))
        leaf = creased(leaf, [(c - rot @ A([s * .034, -.008, 0]), c + rot @ A([s * .028, .008, 0]), .005, -.0045)])
        posy.add(part, LEAF, skin(leaf, c - .058, c + .058, .0055, 170), "satin")
    t = np.linspace(0, 1, 22)
    turn_ = 2 * pi * 1.45 * t**1.2
    wide = .020 * (1 - .75 * t)
    curl = np.c_[top[0] + .020 + .010 * t - np.cos(turn_) * wide, top[1] + .074 * np.minimum(1, t * 2.2)**.8 + np.sin(turn_) * wide * (t > .1), np.full(22, top[2]) - .004 * t]
    curl[0] = top
    posy.add(part, STEM, sweep(curl, .0044 - .0020 * t, None, 6), "satin")


def limbs():
    for s in (-1, 1):
        sleeve_arm(posy, s, (s * .136, .690, 0), (s * .226, .520, -.070), (s * .094, .497, -.206), aim((-s * .42, -.02, -.90), (-s * .80, .60, 0), s), CLOTH, CREAM, SKIN, DEEP,
                   r=(.066, .062, .064, .058), size=1.12, curl=(.40, .44, .48, .52), thumb=.10, spread=.05, cuff_r=.056, cuff_high=.056, cuff_thick=.016, seam=SEAM)
        trouser_leg(posy, s, [(.082, .44, 0), (.104, .300, -.004), (.110, .190, .004)], [.106, .098, .090], PANTS, PANTS_SEAM, None, None,
                    PANTS, FLAP, pocket_at=(0, .012), pocket_size=(.050, .046), top=.56, low=.145)
        work_boot(posy, "leg_r" if s > 0 else "leg_l", s * .114, s, 1.04, 1.08, .175)


head()
hair()
hat()
torso()
jar()
limbs()
bigger_head(posy, 1.20, (0, .800, .01), .012, 11)
lit_skin(posy, SKIN)
posy.write()
