"""Roz: a stout phone fixer with a big grin, a floppy patched straw hat and three phones on her belt."""
from cast_sculpt import *

SKIN, WARM, CURLS, CURLS_LIT = "#DD8C57", "#E2694B", "#4A2A24", "#5E372D"
STRAW, STRAW_DARK, ROPE = "#DFA548", "#B4762A", "#C98F3B"
COAT, COAT_DARK, SHIRT, BELT, PANTS, THREAD = "#BF8420", "#8A5A14", "#E6D2AE", "#4E2A21", "#5C3427", "#D08A45"
BRASS, BOOT = "#C9A15C", "#75422F"

roz = Person("roz", {"torso": (0, .47, 0), "head": (0, .955, 0), "arm_l": (-.235, .885, 0), "arm_r": (.235, .885, 0),
                     "leg_l": (-.185, .43, 0), "leg_r": (.185, .43, 0)})


def under_hat(p):
    """Below zero where a head still shows under the hat."""
    return (p - HAT_AT) @ HAT_ROT @ Y - .012


def head():
    skull = blend(.09, egg((0, 1.185, .01), (.187, .185, .17)), egg((-.088, 1.087, -.045), (.112, .1, .112)),
                  egg((.088, 1.087, -.045), (.112, .1, .112)), egg((0, 1.045, -.05), (.10, .072, .1)))
    nose = egg((0, 1.137, -.182), (.030, .023, .026))
    face = blend(.018, skull, nose)
    neck = limb([(0, .9, .02), (0, 1.04, .015)], [.082, .08])
    whole = keep(.01, blend(.03, face, neck), under_hat)
    front = Face.on(skull, (0, 1.17, 0))

    def glow(p, n):
        base = A(hex_rgb(SKIN)) / 255
        warm = A(hex_rgb(WARM)) / 255
        d = np.minimum(np.linalg.norm((p - A([.112, 1.088, -.13])) / [.066, .046, .1], axis=1),
                       np.linalg.norm((p - A([-.112, 1.088, -.13])) / [.066, .046, .1], axis=1))
        k = np.exp(-d**4) * .75
        k = np.maximum(k, .5 * np.exp(-(np.linalg.norm((p - A([0, 1.137, -.2])) / .032, axis=1))**4))
        return base + (warm - base) * k[:, None]
    roz.add("head", SKIN, skin(whole, (-.27, .86, -.25), (.27, 1.41, .23), .0095, 2000), "skin", glow)
    for s in (-1, 1):
        ear = blend(.01, egg((s * .197, 1.13, .005), (.02, .042, .03), yaw(s * .3)))
        roz.add("head", SKIN, skin(ear, (s * .197 - .05, 1.07, -.05), (s * .197 + .05, 1.19, .06), .008, 120), "skin")

    Eyes(roz, front, .076, .008, .040, .047, iris="#4A241A", ink="#1E100D", lash="#2C1713", lashes=3, look=(-.004, 0), big=.98, pupil=.7)
    brow(roz, front, CURLS, [(.030, .070), (.062, .093), (.098, .090), (.122, .066)], .0105)
    brow(roz, front, CURLS, [(-.026, .064), (-.060, .078), (-.098, .078), (-.124, .056)], .0105)

    # The grin: a dark bowl, one band of teeth, a lip fold and a dimple at either end.
    t = np.linspace(0, 1, 15)
    w = .092
    top = np.c_[-w + 2 * w * t, -.066 - .016 * np.sin(pi * t)]
    low = np.c_[w - 2 * w * t, -.066 - .068 * np.sin(pi * t)**.72]
    grin = np.vstack([top, low[1:-1]])
    roz.add("head", "#4E1F1C", front.inlay(grin, .0025, .05, middle=(0, -.108)), "satin")
    teeth = A([0, -.106]) + (grin - A([0, -.106])) * [.93, .88]
    roz.add("head", "#FFF9EC", front.inlay(teeth, .0062, .08, middle=(0, -.106), bulge=.002), "gloss")
    roz.add("head", "#E3D3C2", front.line([(0, -.0875), (0, -.105), (0, -.126)], .0007, .0082, 4), "satin")
    roz.add("head", "#B25A3C", front.line(closed(grin)[14:29], A([.002] + [.0042] * 13 + [.002]), .001, 6), "skin")
    for s in (-1, 1):
        roz.add("head", "#A9502F", front.line([(s * .088, -.053), (s * .099, -.061), (s * .100, -.075)], A([.001, .0036, .001]), .001, 5), "skin")


def hair():
    cap = keep(.01, under_hat, cut(.03, egg((0, 1.21, .035), (.215, .2, .19)), egg((0, 1.13, -.16), (.178, .2, .16))))
    roz.add("head", CURLS, skin(cap, (-.25, .98, -.2), (.25, 1.44, .26), .013, 300), "satin")
    curls = []
    for s in (-1, 1):
        curls += [ringlet((s * .150, 1.315, -.135), (s * .192, 1.185, -.120), .034, .017, 1.15, 0, s),
                  ringlet((s * .195, 1.24, -.085), (s * .222, 1.075, -.085), .036, .020, 1.4, 1.5, s),
                  ringlet((s * .205, 1.17, -.03), (s * .262, 1.02, -.045), .037, .021, 1.4, 3.0, s),
                  ringlet((s * .215, 1.23, .0), (s * .285, 1.085, .0), .038, .021, 1.4, .4, s),
                  ringlet((s * .205, 1.15, .07), (s * .245, .98, .055), .039, .022, 1.5, 2.0, -s),
                  ringlet((s * .19, 1.22, .12), (s * .225, 1.07, .13), .040, .021, 1.4, 1.1, s)]
    for s in (-1, 1):
        curls += [ringlet((s * .150, 1.12, .13), (s * .170, .955, .13), .040, .022, 1.5, .8, s, 5, 10),
                  ringlet((s * .055, 1.12, .17), (s * .062, .945, .165), .042, .022, 1.5, 2.8, -s, 5, 10),
                  ringlet((s * .105, 1.2, .19), (s * .125, 1.03, .2), .040, .021, 1.4, 2.2, -s, 5, 10)]
    for i, c in enumerate(curls):
        roz.add("head", CURLS_LIT if i % 3 == 1 else CURLS, c, "satin")
    # The forelock drops out of the hat, sweeps aside and hooks round on the brow.
    roz.add("head", CURLS, lock([(-.085, 1.345, -.13), (-.035, 1.352, -.175), (.020, 1.325, -.202), (.040, 1.285, -.212), (.018, 1.262, -.214),
                                 (-.004, 1.274, -.212), (.002, 1.291, -.21)], .030, .75, 4, 10, belly=.4, tip=.2), "satin")
    roz.add("head", CURLS_LIT, lock([(.03, 1.355, -.13), (.075, 1.342, -.165), (.118, 1.312, -.17), (.150, 1.265, -.158), (.158, 1.232, -.15)], .029, .75, 4, 8, belly=.4), "satin")
    roz.add("head", CURLS, lock([(-.03, 1.36, -.14), (-.085, 1.34, -.168), (-.128, 1.305, -.166), (-.155, 1.258, -.155), (-.158, 1.225, -.148)], .028, .75, 4, 8, belly=.4), "satin")


HAT_AT, HAT_ROT = A([0, 1.322, .012]), spin(-.07) @ pitch(.37)


def brim(r, a):
    """The brim's middle surface in the hat's own frame: r 0..1 out from the crown, a round it."""
    front = -np.sin(a)
    reach = .5 + .03 * np.sin(a * 2 + .6) - .035 * front + .02 * np.cos(a)
    d = .19 + (reach - .19) * r
    drop = -.055 * r**2 * (1 - .75 * front.clip(0, 1)) - .035 * r**1.5 * np.abs(np.cos(a))**2
    drop = drop + .018 * r**2 * np.sin(a * 3 + .9) + .012 * r**2 * np.sin(a * 5 + 2.1)
    return np.stack([d * np.cos(a), drop, d * np.sin(a) * 1.0], -1)


def straw(p, n, rows, sides, seed):
    """Woven rows: dark between the plaits, every straw a little lighter or darker than the next."""
    rng = np.random.default_rng(seed)
    light, dark = A(hex_rgb(STRAW)) / 255, A(hex_rgb(STRAW_DARK)) / 255
    k = np.zeros((rows, sides))
    k[1::2] = .62
    k += rng.random((rows, sides)) * .3
    k[::2] += ((np.arange(sides) // 2 + np.arange(rows)[::2, None] // 2) % 2) * .16
    return light + (dark - light) * k.reshape(-1, 1).clip(0, 1)


def hat():
    sides = 40
    a = np.arange(sides) * 2 * pi / sides

    def put(q):
        return q @ HAT_ROT.T + HAT_AT
    for up, rows, seed in ((1, 9, 1), (-1, 13, 2)):
        r = np.linspace(0, 1, rows)
        g = np.stack([brim(np.full(sides, k), a) for k in r])
        g[..., 1] += up * np.where(np.arange(rows) % 2 == 0, .0085, .0055)[:, None]
        shape = sheet(put(g), True)
        want = HAT_ROT @ (Y * up)
        if (shape[1] @ want).mean() < 0:
            shape = (shape[0], -shape[1], shape[2])
        roz.add("head__SunHat", STRAW, shape, "cloth", lambda p, n: straw(p, n, rows, sides, seed))
    edge = brim(np.ones(49), np.linspace(0, 2 * pi, 49))
    r = .0125 * np.where(np.arange(49) % 2 == 0, 1.1, .86)
    roz.add("head__SunHat", ROPE, loop(put(edge), r, sides=5, normal=HAT_ROT @ Y))

    lining = [put(np.c_[k * np.cos(a), np.full(sides, -.004), k * np.sin(a)]) for k in (0, .204)]
    roz.add("head__SunHat", "#7A4B22", sheet(lining, True, -HAT_ROT @ Y, -HAT_ROT @ Y, put(A([0, .5, 0]))))

    # The crown: tall, dented, its tip slumped over to one side.
    path = smooth_path([(0, -.02, 0), (0, .05, 0), (.012, .108, -.005), (.055, .143, -.014), (.112, .148, -.024), (.152, .110, -.030)], 5)
    n = 19
    path = np.stack([np.interp(np.linspace(0, len(path) - 1, n), np.arange(len(path)), path[:, i]) for i in range(3)], 1)
    t = np.linspace(0, 1, n)
    rad = np.interp(t, [0, .12, .35, .55, .75, .88, .96, 1], [.212, .206, .172, .126, .084, .066, .040, 0])
    d = unit(np.gradient(path, axis=0))
    grid = []
    for i in range(n):
        u = unit(np.cross(d[i], Z))
        v = np.cross(u, d[i])
        dent = 1 - .16 * np.exp(-((t[i] - .55) / .16)**2) * np.exp(-((a - 1.9 * pi / 1.27) / .45)**2)
        dent = dent + .045 * np.sin(a * 3 + t[i] * 9) * t[i] + .03 * np.sin(a * 2 - t[i] * 5)
        rr = rad[i] * dent * (1 if i % 2 == 0 else .972)
        grid.append(path[i] + np.outer(rr * np.cos(a), u) + np.outer(rr * np.sin(a) * .97, v))
    grid = put(A(grid))
    roz.add("head__SunHat", STRAW, sheet(grid, True, None, HAT_ROT @ d[-1], put(path[n // 3])), "cloth", lambda p, q: straw(p, q, n, sides, 3))

    # A plaited cord sits where the crown meets the brim.
    turned = np.linspace(0, 2 * pi, 37)
    cord = put(np.c_[.207 * np.cos(turned), np.full(37, .013), .203 * np.sin(turned)])
    roz.add("head__SunHat", STRAW_DARK, loop(cord, .013 * np.where(np.arange(37) % 2 == 0, 1.12, .84), sides=5, normal=HAT_ROT @ Y))

    # Patches: ochre on the crown, green under the brim.
    def crown(u, v):
        i = (v * (n - 1)).clip(0, n - 1.001)
        j = (u / (2 * pi) * sides) % sides
        i0, j0 = i.astype(int), j.astype(int)
        fi, fj = (i - i0)[:, None], (j - j0)[:, None]
        j1 = (j0 + 1) % sides
        return ((grid[i0, j0] * (1 - fj) + grid[i0, j1] * fj) * (1 - fi) + (grid[i0 + 1, j0] * (1 - fj) + grid[i0 + 1, j1] * fj) * fi)

    def patch(face, outline, color, seams, seed):
        rng = np.random.default_rng(seed)
        middle = outline.mean(0)
        roz.add("head__SunHat", color, face.inlay(outline, .012, .07, (0, .4, .75), sink=.002))
        c = closed(outline)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
        for i in range(seams - 2):
            s = (i + .5) / (seams - 2) * far[-1]
            q = A([np.interp(s, far, c[:, k]) for k in (0, 1)])
            way = (q - middle)
            way = way / np.linalg.norm(way / np.ptp(outline, 0)) * 0.085 * (.9 + .3 * rng.random())
            p, m = face.at([q[0] - way[0], q[0], q[0] + way[0]], [q[1] - way[1], q[1], q[1] + way[1]])
            roz.add("head__SunHat", SHIRT, sweep(p + m * A([.011, .0165, .005])[:, None], .0042, None, 4, m))
    face = Face.over(crown)
    probe = face.at([4.5], [.3])
    if (probe[1][0] @ (probe[0][0] - put(path[8]))) < 0:
        face = Face(lambda u, v, f=face.find: (f(u, v)[0], -f(u, v)[1]))
    # Find the side the patch belongs on: the front, away from the slumped tip.
    around = np.linspace(0, 2 * pi, 60, endpoint=False)
    pts = face.at(around, np.full(60, .24))[0]
    u0 = around[np.argmax(-pts[:, 2] - .75 * pts[:, 0])]
    patch(face, poly([(u0 - .36, .12), (u0 + .34, .10), (u0 + .40, .37), (u0 - .33, .40)], .05, 3), "#C27F1C", 14, 5)

    def under(u, v):
        q = brim(v, u)
        q[:, 1] -= .007
        return put(q)
    low = Face.over(under)
    if low.at([.3], [.7])[1][0] @ (HAT_ROT @ Y) > 0:
        low = Face(lambda u, v, f=low.find: (f(u, v)[0], -f(u, v)[1]))
    patch(low, poly([(.10, .56), (.50, .52), (.46, .92), (.14, .94)], .05, 3), "#66703F", 13, 6)
    top = Face.over(lambda u, v: put(brim(v, u) + [0, .007, 0]))
    if top.at([.3], [.7])[1][0] @ (HAT_ROT @ Y) < 0:
        top = Face(lambda u, v, f=top.find: (f(u, v)[0], -f(u, v)[1]))
    patch(top, poly([(1.75, .40), (2.15, .42), (2.10, .74), (1.78, .72)], .05, 3), "#A9552F", 12, 7)
    for u, v in ((3.45, .72), (3.0, .55), (.35, .60), (5.6, .8)):
        roz.add("head__SunHat", "#8F5B25", low.dot(u, v, .055, .004, .028, 7, .003))


BODY = blend(.07, egg((0, .655, -.022), (.248, .175, .205)), egg((0, .80, .0), (.215, .145, .158)), limb([(-.17, .848, .01), (.17, .848, .01)], [.068, .068]))
OPEN = lambda y: np.interp(y, [.42, .56, .66, .76, .86, .93], [.235, .205, .150, .108, .082, .070])


def coat_solid(p):
    hem = blend(.06, BODY, egg((0, .53, .0), (.262, .2, .205)))
    folds = creased(hem, [((s * .27, .80, -.05), (s * .17, .70, -.2), .022, .007) for s in (-1, 1)]
                    + [((s * .25, .69, -.06), (s * .24, .52, -.12), .02, .008) for s in (-1, 1)]
                    + [((s * .10, .78, .2), (s * .14, .52, .22), .022, .008) for s in (-1, 1)] + [((0, .8, .2), (0, .5, .23), .02, -.006)])
    d = shell(grow(folds, .008), .02)(p)
    gap = OPEN(p[:, 1]) - np.abs(p[:, 0])
    gap = np.where(p[:, 2] < .0, gap, -1.)
    hemline = .425 + .02 * np.sin(p[:, 0] * 9 + 1) - p[:, 1]
    neck = .112 - np.linalg.norm((p - A([0, 0, .02]))[:, [0, 2]], axis=1) * 1
    neck = np.where(p[:, 1] > .85, neck, -1.)
    from numpy import maximum as m
    return m(m(m(d, gap), hemline), neck)


def torso():
    front = Face.on(BODY, (0, .75, 0))
    shirt = creased(BODY, [((-.12, .735, -.19), (.12, .735, -.19), .016, -.007), ((-.15, .60, -.2), (-.05, .585, -.23), .012, .004),
                           ((.16, .62, -.2), (.06, .60, -.23), .012, .004)])
    roz.add("torso", SHIRT, skin(shirt, (-.29, .44, -.27), (.29, .98, .23), .013, 420))
    placket = poly([(-.021, .055), (.021, .055), (.021, .165), (-.021, .165)], .006, 2)
    roz.add("torso", "#EEDDBE", front.inlay(placket, .0065, .12, (0, .5)))
    roz.add("torso", "#CDB48F", front.stitches(closed(placket * [.74, 1] + [0, 0])[2:-2], .0012, .4, .012, .0075))
    for v in (.075, .115):
        roz.add("torso", "#C79A62", front.dot(0, v, .0115, .0125, sides=12), "satin")
        roz.add("torso", "#7C5430", front.dot(.003, v, .0022, .0152, sides=4))
        roz.add("torso", "#7C5430", front.dot(-.003, v, .0022, .0152, sides=4))
    neckline(SHIRT, .098, .955, .045, .070, .42, .011, .020)
    roz.add("torso", COAT, skin(coat_solid, (-.33, .37, -.29), (.33, .98, .27), .0095, 1200))
    neckline(COAT, .128, .962, .066, .062, .80, .016, .044)
    over = Face.on(grow(BODY, .028), (0, .75, 0))
    for s in (-1, 1):
        c = A([s * .158, .032])
        box = tilted(poly([(-.047, -.052), (.047, -.052), (.050, .045), (-.050, .045)], .012, 3), c, s * .10)
        roz.add("torso", COAT, over.inlay(box, .010, .10, (0, .5, .8)))
        roz.add("torso", COAT_DARK, over.stitches(closed(c + (box - c) * .84)[:13], .0021, .3, .016, .0108))
        flap = tilted(poly([(-.053, .012), (0, .000), (.053, .012), (.053, .052), (-.053, .052)], .008, 3), c, s * .10)
        roz.add("torso", COAT, over.inlay(flap, .018, .10, (0, .6), sink=0))
        roz.add("torso", COAT_DARK, over.stitches(closed(c + A([0, .003]) + (flap - c) * .86)[:12], .0021, .3, .016, .0185))
        roz.add("torso", "#8E8578", over.dot(*(c + [0, .020]), .0125, .025, sides=12), "metal")
        y = np.linspace(-.20, .15, 14)
        x = OPEN(y + .75) + .016
        roz.add("torso", COAT_DARK, over.stitches(np.c_[s * x, y], .0022, .3, .019, .0015))
    # A seam and a yoke line across the back.
    back = Face.on(grow(BODY, .028), (0, .75, 0), yaw(pi))
    roz.add("torso", COAT_DARK, back.stitches([(-.19, .075), (0, .06), (.19, .075)], .0022, .3, .019, .0015))
    roz.add("torso", COAT_DARK, back.stitches([(.006, .05), (.006, -.08)], .0022, .3, .019, .0015))
    belt()
    seat = blend(.05, egg((0, .50, .0), (.222, .11, .175)), egg((.10, .47, .01), (.125, .085, .15)), egg((-.10, .47, .01), (.125, .085, .15)))
    seat = creased(seat, [((0, .44, -.17), (0, .54, -.19), .01, -.004)])
    roz.add("torso", PANTS, skin(seat, (-.26, .36, -.22), (.26, .63, .22), .013, 340))


def neckline(color, r, y, fall, point, opening, t, lift):
    """A turned-down collar: from one front point round the neck to the other."""
    m = 19
    a = np.linspace(-pi / 2 + opening, 1.5 * pi - opening, m)
    ends = np.abs(np.linspace(-1, 1, m))
    rows = []
    for k in np.linspace(0, 1, 4):
        out = r + (fall * .95 + (point * .55) * ends**5) * k
        high = y + .012 * sin(pi * k) - k**1.2 * (fall * .62 + point * .85 * ends**4) - .035 * ends**2.5
        inward = opening * .55 * ends**6 * np.sign(np.linspace(-1, 1, m)) * k * .35
        x, z = out * np.cos(a - inward), out * np.sin(a - inward) * .92 + .015
        rows.append(np.c_[x, np.broadcast_to(high, m), z])
    g = A(rows)
    # Lie on the chest, never inside it.
    q = g.reshape(-1, 3)
    d = BODY(q)
    n = slope(BODY, q, 2e-3)
    q = q + n * (lift - d).clip(0)[:, None]
    roz.add("torso", color, cloth(q.reshape(g.shape), t))


def belt():
    a = np.linspace(0, 2 * pi, 33)
    solid = grow(blend(.06, BODY, egg((0, .53, .0), (.262, .2, .205))), .030)

    def round_at(y):
        out = np.c_[np.cos(a), np.zeros(33), np.sin(a)]
        p = out * .45 + [0, y, 0]
        for _ in range(60):
            p = p - out * (solid(p) * .8)[:, None]
        return p
    mid = round_at(.592)
    roz.add("torso", BELT, loop(mid, .041, .009, 6, unit(np.c_[mid[:, 0], np.zeros(33), mid[:, 2]] * [1, 0, 1.4])), "satin")
    face = Face.on(grow(solid, .008), (0, .592, 0))
    for v in (-.031, .031):
        roz.add("torso", "#8A5638", face.stitches(np.c_[np.linspace(-.21, .21, 12), np.full(12, v)], .0021, .3, .018, .0005))
    for s in (-1, 1):
        side = Face.on(grow(solid, .008), (0, .592, 0), yaw(-s * 1.02))
        buckle(roz, "torso", BRASS, side.frame(s * .02, 0), .060, .082, .0062)
    for x, color, light in ((.142, "#B7402F", "#CE5A44"), (.0, "#EBCF93", "#F5E2B4"), (-.142, "#2F7F79", "#429C94")):
        phone(face, x, color, light)


def phone(face, u, color, light):
    at, rot = face.frame(u, -.045, 0)
    rot = rot @ spin(.06 if u > 0 else -.05 if u < 0 else .015)
    at = at - rot @ Z * .030

    def put(shape):
        return shape[0] @ rot.T + at, shape[1] @ rot.T, shape[2]
    # Local frame: +Z into the belly, so the dial looks along -Z.
    body = keep(.012, block((0, -.012, 0), (.058, .050, .030), .016), egg((0, -.045, .012), (.070, .115, .052)))
    body = blend(.012, body, block((-.022, .042, .004), (.007, .018, .012), .005), block((.022, .042, .004), (.007, .018, .012), .005))
    roz.add("torso", color, put(skin(body, (-.08, -.08, -.055), (.08, .08, .05), .0065, 330)), "gloss")
    bar = blend(.014, limb([(-.040, .064, -.004), (0, .069, -.004), (.040, .064, -.004)], .0125),
                egg((-.050, .056, -.004), (.021, .019, .023)), egg((.050, .056, -.004), (.021, .019, .023)))
    roz.add("torso", light, put(skin(bar, (-.09, .02, -.045), (.09, .1, .04), .0065, 250)), "gloss")
    near = Face.on(body, (0, -.014, 0), start=.12)
    roz.add("torso", "#F6E9CD", put(near.inlay(oval((0, 0), .029, .029, 12), .005, .14, (0,))), "satin")
    for i in range(9):
        a = .5 + i * 2 * pi / 10.5
        roz.add("torso", "#5B3A30", put(near.dot(.0195 * cos(a), .0195 * sin(a), .0046, .0058, sides=5, base=.002)))
    roz.add("torso", color, put(near.dot(0, 0, .0085, .0085, sides=8)), "satin")
    # The leather loop it hangs on, over the belt, with its snap.
    p, n = face.at([u] * 5, [.058, .044, .02, .0, -.012])
    roz.add("torso", BELT, sweep(p + n * A([.004, .012, .014, .016, .020])[:, None], .021, .0055, 8, n), "satin")
    roz.add("torso", BRASS, face.dot(u, .030, .0105, .024, sides=10), "metal")


def arm(s):
    part = "arm_r" if s > 0 else "arm_l"
    a, b, c = A([s * .232, .872, .0]), A([s * .322, .752, -.004]), A([s * .392, .612, -.030])
    palm = hand(1.32, (.24, .30, .36, .44), .25, .07, s, 1.12)
    turned = spin(s * .20) @ pitch(-.10) @ yaw(s * .35)
    bare = blend(.03, limb([b, b + (c - b) * .45, c], [.066, .069, .046]), moved(palm, c, turned))
    lo, hi = A([.27, .40, -.17]), A([.55, .84, .10])
    if s < 0:
        lo[0], hi[0] = -.55, -.27
    roz.add(part, SKIN, skin(bare, lo, hi, .0068, 760), "skin")
    sleeve = limb([a + [s * -.01, .0, 0], a + (b - a) * .5, b], [.088, .092, .088])
    fold = [(a + (b - a) * .55 + [s * -.08, .02, -.06], a + (b - a) * .75 + [s * .07, .05, -.07], .017, .009),
            (a + (b - a) * .30 + [s * -.06, .00, -.08], a + (b - a) * .45 + [s * .09, .04, -.05], .015, .007),
            (a + (b - a) * .6 + [s * -.02, -.02, .09], a + (b - a) * .7 + [s * .09, .05, .05], .017, .008)]
    sleeve = creased(sleeve, fold)
    lo, hi = A([.10, .63, -.14]), A([.46, 1.0, .14])
    if s < 0:
        lo[0], hi[0] = -.46, -.10
    roz.add(part, COAT, skin(sleeve, lo, hi, .0105, 340))
    way = b - a
    cuffed(roz, part, SHIRT, b + unit(way) * .030, way, .082, .078, .021, wobble=.0035, seed=int(3 + s))


def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    x = s * .205
    cloth_ = blend(.05, limb([(s * .135, .415, 0), (s * .175, .34, -.004), (x, .245, -.004)], [.135, .140, .122]), egg((x, .232, -.002), (.135, .052, .13)))
    cloth_ = creased(cloth_, [((x - .12, .275, -.09), (x + .13, .262, -.08), .016, -.010), ((x - .12, .31, -.08), (x + .02, .29, -.14), .015, .009),
                              ((x + .12, .32, -.07), (x + .01, .30, -.14), .015, .008), ((x - .1, .275, .09), (x + .1, .29, .1), .018, -.010),
                              ((s * .05, .40, -.12), (s * .16, .36, -.15), .016, .007)])
    lo, hi = (min(0, s) * .37 - .02, .15, -.19), (max(0, s) * .37 + .02, .58, .19)
    roz.add(part, PANTS, skin(cloth_, lo, hi, .0125, 400))
    side = Face.on(cloth_, (s * .2, .345, -.0), yaw(-s * 1.05))
    box = tilted(poly([(-.050, -.058), (.050, -.058), (.050, .045), (-.050, .045)], .01, 3), (s * .0, 0), 0)
    roz.add(part, PANTS, side.inlay(box, .014, .10, (0, .5, .8)))
    roz.add(part, THREAD, side.stitches(closed(box * .84), .0024, .3, .018, .0145))
    flap = poly([(-.056, .018), (.056, .018), (.056, .058), (-.056, .058)], .008, 3)
    roz.add(part, "#744434", side.inlay(flap, .023, .10, (0, .6), sink=0))
    roz.add(part, THREAD, side.stitches(closed(A([0, .038]) + (flap - A([0, .038])) * .84), .0024, .3, .018, .0235))
    near = Face.on(cloth_, (s * .17, .34, 0))
    roz.add(part, THREAD, near.stitches([(s * .045, .085), (s * .050, .02), (s * .075, -.05), (s * .13, -.075)], .0024, .3, .019, .001))
    roz.add(part, THREAD, near.stitches([(-s * .075, .03), (-s * .055, -.03), (-s * .02, -.10)], .0024, .3, .019, .001))
    cuffed(roz, part, "#4C2A1F", (x + s * .004, .208, .006), Y, .112, .034, .014, sides=16, wobble=.002)
    boot(roz, part, s * .222, s, 1.0, 1.08, .215, BOOT, "#4A2C22", "#B9773F", "#D99B55", BRASS, .16)


head()
hair()
hat()
torso()
for one in (-1, 1):
    arm(one)
    leg(one)
roz.write()
