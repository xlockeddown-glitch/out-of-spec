"""Taddy Marrow, the keeper of Burrow End: sixty-one, a night nurse for thirty years, and still up. A long plum cardigan
over her old tunic, felt shoes that make no noise, the visitors' notebook against her chest and a red lamp held low."""
from cast474_kit import *

SKIN, WARM, FOLD = "#DDA883", "#C4583F", "#A9704F"
HAIR, HAIR_LIT, HAIR_DARK, BROW = "#A79FA3", "#C9C1C2", "#857C83", "#7E7478"
PLUM, PLUM_DARK, PLUM_LIT = "#875E72", "#50343F", "#9F7285"
TUNIC, TUNIC_DARK, TUNIC_LIT, PEARL = "#AFC7C0", "#7C9A93", "#C3D2C8", "#F6EFE6"
HOSE, FELT, FELT_DARK, FELT_LIT = "#8F7A78", "#B99B7C", "#6E5546", "#D8BE9F"
BRASS, STEEL = "#D09A45", "#C9C4BC"
BOOK, BOOK_DARK, BOOK_LIT, PAGE = "#2F4A6B", "#1E3049", "#5E7FA3", "#F0E2C0"
SHADE, SHADE_DARK, SHADE_LIT = "#D23A28", "#9A2119", "#F07A4E"
HY = 1.304
LOW = .325  # The cardigan's hem; the tunic shows below it.

GRIP = A([.300, .580, -.118])  # Where her right hand closes on the lamp's handle.
BOOK_AT, BOOK_ROT = A([-.036, .852, -.218]), roll(-.16) @ pitch(.13)
HALF = (.094, .126, .019)

taddy = Person("taddy", {"torso": (0, .520, 0), "head": (0, HY - .225, 0), "arm_l": (-.166, .960, 0), "arm_r": (.166, .960, 0),
                         "leg_l": (-.085, 0, 0), "leg_r": (.085, 0, 0), "arm_l__NightBook": tuple(BOOK_AT), "arm_r__NightLamp": tuple(GRIP)})
taddy.lit = (.62, .055, .025)

SHOULDERS = limb([(-.122, .952, .008), (0, .985, .008), (.122, .952, .008)], [.062, .064, .062])
COAT = Quick(blend(.045, trunk([(.26, .232, .200, .016), (.34, .243, .210, .016), (.46, .252, .216, .012), (.58, .246, .206, .008), (.70, .224, .188, .002), (.80, .202, .174, -.006), (.88, .188, .164, -.008),
                                (.950, .150, .124, .004), (1.010, .096, .088, .010), (1.12, .064, .064, .010)], 2.05), SHOULDERS), (-.34, .20, -.31), (.34, 1.18, .31), .010)
SKULL = blend(.09, egg((0, HY, .012), (.178, .172, .166)), egg((-.074, HY - .104, -.050), (.106, .086, .106)),
              egg((.074, HY - .104, -.050), (.106, .086, .106)), egg((0, HY - .154, -.066), (.084, .052, .080)))
DRAPE = Drape(COAT)
DOME_AT, DOME = A([0, HY + .026, .030]), A([.200, .188, .196])
add = tresses(taddy, tuple(DOME_AT))
CLOTH = lambda p, n: .95 + .10 * (1 - np.abs(n[:, 2])) * (n[:, 1] > -.2)


def fine(points, s=1):
    return smooth2(A(points) * [s, 1], 4)


def taper(n, thick, thin=.0006):
    return thin + (thick - thin) * np.sin(np.linspace(0, pi, n))**.8


def smooth2(points, steps=5):
    return smooth_path(A([(u, v, 0) for u, v in points], float), steps)[:, :2]


def head():
    nose = blend(.010, egg((0, HY - .070, -.194), (.028, .021, .028)), egg((0, HY - .042, -.172), (.014, .032, .016), pitch(.25)))
    whole = blend(.022, blend(.010, SKULL, nose), limb([(0, HY - .34, .012), (0, HY - .14, .010)], [.056, .060]))
    whole = creased(whole, [((s * .044, HY - .078, -.18), (s * .074, HY - .124, -.17), .011, -.0034) for s in (-1, 1)])
    taddy.add("head", SKIN, skin(whole, (-.24, HY - .39, -.26), (.24, HY + .20, .22), .0088, 1250), "skin",
              blushed(SKIN, WARM, [((.114, HY - .092, -.13), [.054, .038, .1], .55, 3), ((0, HY - .070, -.216), [.027, .022, .026], .36, 4),
                                   ((.070, HY - .062, -.17), [.040, .013, .06], .16, 3)]))
    for s in (-1, 1):
        ear(taddy, SKIN, "#A85F44", (s * .190 * s, HY - .062, .004), .92, s)
    face = Face.on(SKULL, (0, HY - .026, 0))
    # Awake, but it has been a long night: heavy lids, and a look that has already counted you.
    Eyes(taddy, face, .072, .010, .036, .042, iris="#8A5630", ink="#22161A", lash="#3A2A2E", lashes=2, look=(.002, -.002), lid=.63, big=1.06, pupil=.66, line=.0062, tilt=-.05)
    for s in (-1, 1):
        for color, path, thick, lift in (
                ("#C18561", [(.032, .046), (.052, .057), (.078, .058), (.108, .043)], .0040, .0008),
                # Under the eyes, thirty years of nights.
                ("#C08868", [(.048, -.047), (.066, -.054), (.086, -.053), (.102, -.045)], .0026, .0004),
                (FOLD, [(.119, .003), (.128, .007), (.139, .008)], .0016, .0004), (FOLD, [(.119, -.007), (.128, -.010), (.138, -.016)], .0016, .0004),
                ("#B0694E", [(.041, -.087), (.047, -.092), (.049, -.100)], .0024, .0006)):
            q = fine(path, s)
            taddy.add("head", color, face.line(q, taper(len(q), thick), lift, 5), "skin")
        brow(taddy, face, BROW, [(s * .026, .092), (s * .054, .101), (s * .088, .092), (s * .118, .068)], .0104, lift=.005)
    q = fine([(-.034, .120), (0, .116), (.034, .120)])
    taddy.add("head", "#BC8264", face.line(q, taper(len(q), .0018), .0004, 4), "skin")
    # A small closed smile.
    t = np.linspace(-1, 1, 13)
    taddy.add("head", "#7E3732", face.line(np.c_[.038 * t, -.105 + .011 * t * t], A([.0010] + [.0030] * 11 + [.0010]), .0016, 5), "satin")
    taddy.add("head", "#C0675A", face.line(np.c_[.026 * t, -.1130 + .008 * t * t], A([.0008] + [.0052] * 11 + [.0008]), .0006, 6), "satin")
    taddy.add("head", "#B85C50", face.line(np.c_[.026 * t, -.0995 + .008 * t * t ], A([.0008] + [.0034] * 11 + [.0008]), .0006, 6), "satin")


def way(az, el):
    az, el = np.radians(az), np.radians(el)
    return A([sin(az) * cos(el), sin(el), -cos(az) * cos(el)])


def on_dome(rows, puff):
    """A path over the head through (turn, height) places in degrees, `puff` above the skull."""
    q = smooth_path(A([way(a, e) for a, e in rows]), 3)
    k = np.linspace(0, 1, len(q))
    return DOME_AT + unit(q) * (1 / np.linalg.norm(unit(q) / DOME, axis=1) + puff * (.45 + .55 * np.sin(pi * k**.8)))[:, None]


BUN = A([-.062, HY - .118, .236])


def hair():
    cap = egg(DOME_AT, DOME * .985)
    cap = cut(.018, blend(.03, cap, egg((0, HY - .060, .090), (.158, .110, .108))), egg((0, HY - .066, -.190), (.170, .192, .180)))
    taddy.add("head", HAIR_DARK, skin(cap, (-.24, HY - .20, -.22), (.24, HY + .24, .26), .0125, 420), "satin")
    tones = (HAIR, HAIR_LIT, HAIR, HAIR, HAIR_LIT)
    part = -9  # She parts it a little to one side.
    front = {1: [(part, 46), (34, 35), (64, 17), (88, -8), (122, -27), (160, -30)], -1: [(part, 46), (-42, 32), (-67, 14), (-89, -9), (-122, -27), (-158, -30)]}
    n = 8
    for s in (-1, 1):
        for i in range(n):
            t = i / (n - 1)
            top = 46 + 61 * t
            a0 = (part, top) if top <= 90 else (180 + part, 180 - top)
            last = [(s * 172, 52), (s * 176, 28), (s * 178, 4), (s * 178, -14), (s * 178, -28)]
            rows = [a0]
            for (a, e), (b, f) in zip(front[s][1:], last):
                rows.append((a + (b - a) * t**.85, e + (f - e) * t + 16 * sin(pi * t) * (abs(a) < 80)))
            path = on_dome(rows, .020 + .006 * (i % 2))
            size = .052 if i else .056
            add(tones[(i + (s > 0) * 2) % 5], path, size, .52, 1, 8, root=.40, tip=.22, belly=.42, groove=.16)
    # The bun: a loose twist, low and off to one side, with her pencil through it.
    taddy.add("head", HAIR_DARK, skin(egg(BUN, (.074, .070, .058)), BUN - .10, BUN + .10, .016, 110), "satin")
    out = unit(A([-.30, -.12, 1.0]))
    x = unit(np.cross(Y, out))
    y = np.cross(out, x)
    for k in range(5):
        a0 = k * 2 * pi / 5
        pts = []
        for t in np.linspace(0, 1, 7):
            a = a0 + t * 2.9
            r = .082 * (1 - t**1.6 * .86)
            pts.append(BUN + (x * cos(a) + y * sin(a)) * r + out * (.012 + .058 * sin(t * pi / 2) + (.006 if k % 2 else 0)))
        q = smooth_path(A(pts), 2)
        taddy.add("head", tones[k], lock(pts, .036, .72, 2, 8, unit(q - BUN), root=.55, tip=.14, belly=.40, groove=.12), "satin")
    tip, end = BUN + A([-.128, .062, .026]), BUN + A([.108, -.040, .026])
    d = unit(end - tip)
    taddy.add("head", "#D9912F", sweep(A([tip + d * .026, end - d * .020]), .0074, .0074, 6, Y), "satin")
    taddy.add("head", "#E8CFA2", sweep(A([end - d * .020, end]), A([.0074, .0014]), None, 6, Y), "satin")
    taddy.add("head", "#C75B4E", sweep(A([tip, tip + d * .026]), .0080, .0080, 6, Y), "satin")
    # What has come loose since midnight.
    loose = [
        ([(.126, HY + .096, -.140), (.178, HY + .030, -.130), (.196, HY - .050, -.108), (.186, HY - .118, -.112), (.172, HY - .160, -.128), (.180, HY - .186, -.128)], .0200, HAIR_LIT),
        ([(-.130, HY + .092, -.138), (-.184, HY + .020, -.126), (-.198, HY - .058, -.104), (-.184, HY - .116, -.106), (-.176, HY - .146, -.118)], .0190, HAIR),
        ([(-.020, HY + .184, -.110), (.026, HY + .168, -.160), (.062, HY + .124, -.182), (.070, HY + .084, -.186), (.056, HY + .062, -.190)], .0150, HAIR_LIT),
        ([(-.050, HY + .196, .040), (-.092, HY + .224, .050), (-.132, HY + .216, .064)], .0100, HAIR_LIT),
        ([(.040, HY + .204, .030), (.086, HY + .224, .056), (.118, HY + .206, .082)], .0095, HAIR),
        ([BUN + [-.040, -.050, .010], BUN + [-.066, -.092, .012], BUN + [-.062, -.128, -.006], BUN + [-.078, -.150, -.010]], .0130, HAIR_LIT),
        ([BUN + [.050, -.040, .010], BUN + [.082, -.080, .004], BUN + [.084, -.112, -.012]], .0120, HAIR)]
    for pts, size, color in loose:
        add(color, pts, size, .62, 3, 6, root=.5, tip=.08, belly=.40)


# ---------------------------------------------------------------- the clothes

def gap(y):
    """Half the width of the cardigan's opening."""
    return np.interp(y, [.26, .34, .50, .66, .80, .90, .96, 1.0], [.108, .098, .080, .070, .068, .070, .064, .058])


def tunic():
    solid = keep(.010, grow(COAT, -.013), lambda p: .262 - p[:, 1], lambda p: p[:, 1] - 1.035)
    taddy.add("torso", TUNIC, skin(solid, (-.32, .24, -.29), (.32, 1.07, .29), .0135, 620), "cloth", CLOTH)
    q = Quick(grow(COAT, -.013), (-.34, .20, -.31), (.34, 1.18, .31), .010)
    front = look(q, (0, .60, 0))
    ring, out = ring_on(q, (0, .272, 0), n=49)
    taddy.add("torso", TUNIC_LIT, loop(ring, .0110, .0060, 6, unit(out)))
    ring, out = ring_on(q, (0, .296, 0), n=61)
    taddy.add("torso", TUNIC_DARK, run(ring, unit(out), .0018, .020, .34, .001))
    taddy.add("torso", TUNIC_LIT, front.line([(0, -.325), (0, -.1), (0, .10), (0, .30)], .0165, .0004, 6, .0050))
    for u in (-.0125, .0125):
        taddy.add("torso", TUNIC_DARK, front.stitches([(u, -.320), (u, .10)], .0014, .36, .020, .0056))
    for v in (-.275, -.200, -.125, -.050):
        taddy.add("torso", PEARL, front.dot(0, v, .0105, .0105, sides=10), "satin")
        taddy.add("torso", TUNIC_DARK, front.dot(0, v, .0034, .0118, sides=5), "satin")
    # Its round collar lies on the tunic under her chin.
    for s in (-1, 1):
        rows = []
        for t in np.linspace(0, 1, 9):
            a = .10 + 1.02 * t
            rows.append([DRAPE.at([a], [1.020 - .012 * (1 - t) - f * (.062 * (1 - .35 * t)) * (sin(min(1, .30 + t * 4) * pi / 2))], .016 + .008 * sin(f * pi) + .004 * f)[0] for f in (0, .4, .8, 1)])
        g = A(rows) * [s, 1, 1]
        n = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
        if (n * (g - [0, .95, 0])).sum() < 0:
            g = g[:, ::-1]
        taddy.add("torso", TUNIC_LIT, cloth(g, .009))


def edge_turn(y, more=0.0):
    """The turn from the front at which the opening's edge lies at a height."""
    return np.arctan2(gap(y) + more, np.interp(y, [.26, .5, .7, .9, 1.0], [.205, .200, .186, .170, .110]))


def cable(turn_at, low, high, wide, loops, r=.0125, per=8):
    """A twisted cable up the knit: two cords that change places."""
    n = loops * per + 1
    t = np.linspace(0, 1, n)
    y = low + (high - low) * t
    mid = turn_at(y)
    for k in (0, 1):
        a = t * loops * pi + k * pi
        p = DRAPE.at(mid + np.sin(a) * wide / .22, y)
        p = p + slope(COAT, p, 2.5e-3) * (.0045 + .0052 * np.cos(a))[:, None]
        ends = np.interp(t, [0, .06, .92, 1], [.5, 1, 1, .25])
        taddy.add("torso", PLUM_LIT, sweep(p, r * ends, r * .62 * ends, 5, slope(COAT, p, 2.5e-3)), "cloth")
    for k in (-1, 1):
        p = DRAPE.at((mid + 0 * y)[::4] + k * wide * 2.05 / .22, y[::4], .0010)
        taddy.add("torso", PLUM_DARK, sweep(p, taper(len(p), .0030), taper(len(p), .0026), 4, slope(COAT, p, 2.5e-3)), "cloth")


def cardigan():
    folds = [f for s in (-1, 1) for f in (((s * .095, .34, .22), (s * .075, .66, .19), .024, -.011), ((s * .165, .34, .16), (s * .135, .58, .15), .020, .008),
                                          ((s * .235, .34, .05), (s * .205, .66, .02), .024, -.010), ((s * .19, .34, -.14), (s * .165, .46, -.12), .020, -.007),
                                          ((s * .06, .90, .17), (s * .15, .80, .13), .016, -.006))]
    solid = keep(.010, creased(COAT, folds), lambda p: LOW - p[:, 1], lambda p: p[:, 1] - 1.030)
    solid = cut(.008, solid, lambda p: np.maximum(np.abs(p[:, 0]) - gap(p[:, 1]), p[:, 2] + .0))
    taddy.add("torso", PLUM, skin(solid, (-.33, LOW - .03, -.30), (.33, 1.06, .30), .0110, 1180), "cloth", CLOTH)

    # The ribbed band: up one side of the opening, round behind her neck as a collar, and down the other.
    half = 58
    t = np.linspace(0, 1, half)
    y = np.interp(t, [0, .66, .84, 1], [LOW + .004, .900, 1.012, 1.040])
    a = np.where(y < .93, edge_turn(y, .010), 0)
    k = np.searchsorted(-(y < .93).astype(int), 0)
    a[k:] = np.interp(np.linspace(0, 1, half - k + 1)[1:], [0, .35, 1], [a[k - 1], 1.15, pi])
    a = np.convolve(np.r_[[a[0]] * 3, a, [pi] * 3], np.ones(7) / 7, "valid")
    y = np.convolve(np.r_[[y[0]] * 3, y, [y[-1]] * 3], np.ones(7) / 7, "valid")
    a[-1], y[0] = pi, LOW + .001
    spine = DRAPE.at(a, y, .004)
    n = slope(COAT, spine, 3e-3)
    side = unit(np.cross(unit(np.gradient(spine, axis=0)), n))
    wide = np.interp(t, [0, .52, .74, 1], [.027, .027, .047, .043])
    grid = []
    for f, up in ((-1, -.004), (-.92, .010), (-.45, .016), (.10, .0165), (.62, .0145), (1.0, .009), (1.04, -.004)):
        p = spine + side * (wide * f)[:, None]
        for _ in range(8):
            p = p - slope(COAT, p, 3e-3) * ((COAT(p) - .001) * .7).clip(-.03, .03)[:, None]
        grid.append(p + slope(COAT, p, 3e-3) * (up + .0016 * np.where(np.arange(half) % 2, 1, -1))[:, None])
    g = np.stack(grid, 1)
    whole = np.concatenate([g, (g * [-1, 1, 1])[::-1][1:]])
    shades = np.repeat(np.where(np.arange(len(whole)) % 2, 1.06, .80), whole.shape[1])
    s = sheet(whole, False)
    if (s[1] * slope(COAT, s[0], 3e-3)).sum() < 0:
        s = sheet(whole[:, ::-1], False)
    taddy.add("torso", PLUM_LIT, s, "cloth", lambda p, n: shades)
    # Its inside, where it stands up behind her neck.
    back = whole[k - 2:len(whole) - k + 2]
    top = back[:, 0] if back[:, 0, 1].mean() > back[:, -1, 1].mean() else back[:, -1]
    neck = A([0, 0, .012])
    low = (top - neck) * [.62, 0, .62] + neck + [0, 1.004, 0]
    inner = np.stack([top + [0, .003, 0], (top + low) / 2 + [0, .010, 0], low], 1)[::2]
    s = sheet(inner, False)
    if s[1][:, 1].sum() < 0:
        s = sheet(inner[:, ::-1], False)
    taddy.add("torso", PLUM, s, "cloth")

    # The ribbed hem.
    cols = 97
    e = float(edge_turn(LOW, .030))
    turns = np.linspace(e, 2 * pi - e, cols)
    rib = np.where(np.arange(cols) % 2, 1, -1)
    rows = [DRAPE.at(turns, np.full(cols, LOW + dy), up) + np.zeros(3) for dy, up in ((.060, -.003), (.056, .0055), (.028, .0075), (.002, .0060), (-.006, -.004))]
    d = np.stack([np.sin(turns), 0 * turns, -np.cos(turns)], 1)
    g = A([r + d * (.0018 * rib)[:, None] for r in rows])
    tone = np.tile(np.where(rib > 0, 1.06, .78), len(rows))
    s = sheet(g, False)
    if (s[1] * d[None].repeat(len(rows), 0).reshape(-1, 3)).sum() < 0:
        s = (s[0], -s[1], s[2][:, ::-1])
    taddy.add("torso", PLUM_LIT, s, "cloth", lambda p, n: tone)

    for s in (-1, 1):
        cable(lambda y, s=s: s * (edge_turn(y) + .52), .586, .880, .017, 4, .0120, 6)
    cable(lambda y: pi + 0 * y, .400, .950, .021, 7, .0140, 6)
    for s in (-1, 1):  # The seams at the side, and where the sleeves are set in.
        yy = np.linspace(LOW + .06, .86, 8)
        p = DRAPE.at(np.full(8, s * 1.62), yy, .0006)
        taddy.add("torso", PLUM_DARK, sweep(p, .0024, .0020, 4, slope(COAT, p, 2.5e-3)))

    # Sagging pockets, each with a ribbed lip that no longer closes.
    for s in (-1, 1):
        f = look(COAT, (0, .535, 0), yaw(-s * .98))
        o = A([(-.062, .052), (-.030, .044), (0, .041), (.030, .044), (.062, .052), (.067, .0), (.062, -.048), (.040, -.068), (0, -.076), (-.040, -.068), (-.062, -.048), (-.067, .0)])
        o = smooth_path(np.c_[closed(o), np.zeros(13)], 2)[:-1, :2]
        taddy.add("torso", PLUM, f.inlay(o, .0110, .12, (0, .45, .8), middle=(0, -.012), bulge=.013))
        c = A([0, -.012])
        taddy.add("torso", PLUM_LIT, f.stitches(c + (o[6:] - c) * .90, .0019, .34, .019, .0120))
        u = np.linspace(-.064, .064, 23)
        lip = np.c_[u, .050 - .013 * (1 - (u / .064)**2)]
        p, m = f.at(lip[:, 0], lip[:, 1])
        up = unit(np.gradient(p, axis=0))
        up = np.cross(m, up)
        up = up * np.sign(up[:, 1:2])
        rib = np.where(np.arange(23) % 2, 1, -1)
        g = A([p + up * h + m * (z + .0014 * rib)[:, None] for h, z in ((-.016, .008 + 0 * u), (-.013, .019 + .004 * np.cos(u * 24)), (.004, .023 + .006 * np.cos(u * 24)), (.012, .018 + .006 * np.cos(u * 24)), (.009, .004 + 0 * u))])
        one = sheet(g, False)
        if (one[1] * np.tile(m, (5, 1))).sum() < 0:
            one = (one[0], -one[1], one[2][:, ::-1])
        taddy.add("torso", PLUM_LIT, one, "cloth", lambda p, n, r=rib: np.tile(np.where(r > 0, 1.06, .80), 5))
        if s < 0:  # A handkerchief, folded once.
            h = A([(-.040, .040), (-.030, .074), (-.012, .066), (.006, .086), (.022, .066), (.034, .040)])
            taddy.add("torso", TUNIC_LIT, f.inlay(h, .0125, .14, (0, .6), middle=(0, .050)))
    watch()


def watch():
    """Pinned upside down, so that only she can read it."""
    f = look(COAT, (0, .880, 0), yaw(-.70))
    c = A([.018, .052])
    taddy.add("torso", STEEL, f.line([c + [-.026, 0], c + [.026, 0]], .0062, .0215, 6), "metal")
    taddy.add("torso", "#B8433A", f.inlay(poly([c + [-.013, -.002], c + [-.013, -.034], c + [.013, -.034], c + [.013, -.002]], .003, 2), .0200, .15, (0,)), "satin")
    d = c + [0, -.058]
    taddy.add("torso", BRASS, f.dot(d[0], d[1], .0290, .0215, sides=18), "metal")
    taddy.add("torso", PEARL, f.dot(d[0], d[1], .0220, .0255, sides=16), "satin")
    for a, r in ((2.5, .0145), (4.4, .011)):
        taddy.add("torso", "#33262E", f.line([d, d + A([sin(a), cos(a)]) * r], .0021, .0310, 4), "satin")


def ribbed(part, at, along, r, high, thick, sides=30, tones=(1.06, .78)):
    """A knitted cuff round a limb: ribs that stand up out of it."""
    n = unit(A(along, float))
    x = unit(np.cross(n, Z if abs(n[2]) < .8 else X))
    rot = np.column_stack([x, n, np.cross(x, n)])
    prof = [(r - thick, -high * .46), (r, -high * .50), (r + thick * .9, -high * .40), (r + thick * 1.1, 0), (r + thick * .9, high * .40), (r, high * .50), (r - thick, high * .46)]
    pos, nor, idx = turn(prof, sides)
    k = np.arange(len(pos)) % sides % 2
    pos = pos * np.where(k, 1.018, .982)[:, None] ** A([1, 0, 1])
    taddy.add(part, PLUM_LIT, (pos @ rot.T + A(at), nor @ rot.T, idx), "cloth", lambda p, n: np.where(k, tones[0], tones[1]))


def arm(s):
    part = "arm_r" if s > 0 else "arm_l"
    if s > 0:  # Down at her side, carrying the lamp low and a little in front.
        a, e, w = A([.156, .952, .006]), A([.254, .800, .006]), A([.296, .672, -.092])
    else:  # Folded across, with the notebook under it.
        a, e, w = A([-.156, .952, .006]), A([-.262, .786, -.058]), A([-.122, .806, -.254])
    along = unit(w - e)
    sleeve = limb([a, a + (e - a) * .5 + [s * .010, .006, 0], e, e + (w - e) * .55, w - along * .030], [.070, .074, .070, .062, .049])
    if s > 0:
        folds = [(e + [-.07, .045, -.06], e + [.05, .015, -.07], .015, .007), (e + [-.06, .005, -.07], e + [.06, -.025, -.06], .014, -.007), (e + [-.07, .10, -.05], e + [.05, .07, -.06], .016, -.005),
                 (w - along * .070 + [-.05, 0, -.03], w - along * .066 + [.05, .010, -.04], .014, .007)]
    else:
        folds = [(e + [.07, .06, -.06], e + [-.03, -.03, -.08], .015, .007), (e + [.06, .02, -.09], e + [0, -.06, -.08], .014, -.007), (e + [.06, .11, -.06], e + [-.05, .05, -.05], .015, -.005),
                 (w - along * .070 + [0, .05, -.03], w - along * .066 + [0, -.05, -.03], .014, .007)]
    sleeve = creased(sleeve, folds)
    lo, hi = np.minimum.reduce([a, e, w]) - .10, np.maximum.reduce([a, e, w]) + .10
    taddy.add(part, PLUM, skin(sleeve, lo, hi, .0105, 430), "cloth", CLOTH)
    ring = [a + unit(e - a) * .012 + A([0, cos(q) * .0755, sin(q) * .0755]) @ roll(-s * .45).T for q in np.linspace(0, 2 * pi, 25)]
    p, n = lay(sleeve, ring, .0004, 1)
    taddy.add(part, PLUM_DARK, sweep(p, .0024, .0020, 4, n))
    ribbed(part, w - along * .040, along, .049, .066, .0085)
    # Her patched elbow.
    back = Face.on(sleeve, e, yaw(pi - s * .55))
    o = oval((0, 0), .036, .044, 18)
    taddy.add(part, "#6B7A5E", back.inlay(o, .0055, .14, (0, .6)))
    taddy.add(part, "#C9C49A", back.stitches(closed(o * .84), .0016, .34, .015, .0060))
    if s > 0:
        rot = aim((.05, -1, -.18), (-.78, 0, .62), 1)
        grip = moved(hand(1.20, (.86, .88, .90, .94), .74, .02, 1, 1.16), w, rot)
    else:
        rot = aim((1, .10, .03), (.0, .02, 1), -1)
        grip = moved(hand(1.30, (.17, .16, .18, .22), .05, .10, -1, 1.0), w + A([.012, 0, -.004]), rot)
    c = w + along * .055 if s > 0 else w + A([.080, 0, .0])
    taddy.add(part, SKIN, skin(blend(.012, grip, limb([w - along * .02, w + along * .03], [.032, .031])), c - [.12, .12, .11], c + [.12, .12, .11], .0054 if s > 0 else .0048, 700 if s > 0 else 860), "skin",
              blushed(SKIN, WARM, [((0, -9, 0), [1, 1, 1], 0, 2)]))
    return w, rot


def notebook():
    part = "arm_l__NightBook"
    put = lambda q: A(q) @ BOOK_ROT.T + BOOK_AT
    w, h, d = HALF

    def plate(color, outline, z0, z1, finish="cloth", soft=.0022):
        o = A(outline)
        mid = o.mean(0)
        inner = mid + (o - mid) * (1 - soft / np.linalg.norm(o - mid, axis=1))[:, None]
        n = len(o)
        for z, flat, look_ in ((z0, inner, -1), (z1, inner, 1)):
            q = np.vstack([np.c_[flat, np.full(n, z)], [[*mid, z]]])
            taddy.add(part, color, (put(q), np.tile(BOOK_ROT @ A([0, 0, look_]), (n + 1, 1)), [(i, (i + 1) % n, n) for i in range(n)]), finish)
        taddy.add(part, color, sheet([put(np.c_[r, np.full(n, z)]) for r, z in ((inner, z0), (o, z0 + soft), (o, z1 - soft), (inner, z1))], True), finish)
    cover = poly([(-w, -h), (w, -h), (w, h), (-w, h)], .014, 4)
    for z in (-1, 1):
        plate(BOOK, cover, z * (d - .004) - .0045, z * (d - .004) + .0045)
    plate(PAGE, poly([(-w + .006, -h + .006), (w - .006, -h + .006), (w - .006, h - .006), (-w + .006, h - .006)], .010, 3), -d + .008, d - .008, soft=.0012)
    f = -d - .0006
    # A cloth spine on the side by her arm, stitched, and a loop of elastic that keeps it shut.
    strip = poly([(-w - .001, -h - .001), (-w + .030, -h - .001), (-w + .030, h + .001), (-w - .001, h + .001)], .008, 3)
    plate(BOOK_DARK, strip, f - .0020, d + .0026)
    q = put([(-w + .025, -h + .010, f - .0022), (-w + .025, 0, f - .0022), (-w + .025, h - .010, f - .0022)])
    taddy.add(part, BOOK_LIT, run(q, np.tile(BOOK_ROT @ -Z, (3, 1)), .0016, .0165, .36, .0008))
    u = w - .022
    band_ = poly([(u - .0045, -h - .0022), (u + .0045, -h - .0022), (u + .0045, h + .0022), (u - .0045, h + .0022)], .002, 1)
    plate("#C0392F", band_, f - .0026, d + .0030, soft=.0010)
    # A moon on the cover, and one star.
    m = A([-.006, .058])
    a = np.linspace(pi * .30, pi * 1.70, 19)
    ends = cos(a[0])
    rim, hollow = np.c_[np.cos(a), np.sin(a)], np.c_[ends - (ends + .42) * np.sin(np.linspace(0, pi, 19))**.8, np.sin(a[0]) * np.cos(np.linspace(0, pi, 19))]
    flat = [put(np.c_[m + q @ A([[cos(.35), sin(.35)], [-sin(.35), cos(.35)]]) * .029, np.full(19, f - .0026)]) for q in (rim, hollow)]
    g = np.stack([flat[0] + BOOK_ROT @ Z * .003, flat[0], flat[1], flat[1] + BOOK_ROT @ Z * .003])
    pos, nor, idx = sheet(g, False, out=BOOK_AT + BOOK_ROT @ Z)
    taddy.add(part, "#EBC977", (pos, np.tile(BOOK_ROT @ -Z, (len(pos), 1)), idx if (np.cross(pos[idx[20][1]] - pos[idx[20][0]], pos[idx[20][2]] - pos[idx[20][0]]) @ (BOOK_ROT @ -Z)) > 0 else idx[:, ::-1]), "satin")
    k = np.arange(10)
    star = np.c_[np.sin(k * pi / 5), np.cos(k * pi / 5)] * np.where(k % 2, .0042, .0100)[:, None]
    plate("#EBC977", m + [.020, .006] + star, f - .0030, f + .002, "satin", .0004)
    taddy.add(part, "#C0392F", sweep(smooth_path(put([(-.040, -h + .010, 0), (-.042, -h - .022, -.004), (-.036, -h - .044, -.002)]), 3), .0070, .0014, 4, BOOK_ROT @ -Z), "satin")


def lamp():
    """Red, because red does not wake anybody: a pleated shade over a brass foot, on a handle."""
    part = "arm_r__NightLamp"
    at = GRIP + A([0, -.170, 0])
    x = unit(A([.62, 0, .78]))  # The way the handle runs through her fist.
    put = lambda q: A(q) + at
    foot = [(0, -.0905), (.050, -.0905), (.054, -.086), (.053, -.080), (.036, -.074), (.020, -.066), (.014, -.054), (.019, -.044), (.027, -.038), (.026, -.032), (.012, -.028), (.010, .040), (0, .041)]
    pos, nor, idx = turn(foot, 18)
    taddy.add(part, BRASS, (put(pos), nor, idx), "metal")
    sides = 32
    prof = [(.0700, -.036), (.0785, -.040), (.0800, -.034), (.0740, -.010), (.0630, .020), (.0500, .045), (.0400, .058), (.030, .060)]
    pos, nor, idx = turn(prof, sides)
    pleat = np.arange(len(pos)) % sides % 2
    pos = pos * np.where(pleat, 1.030, .965)[:, None] ** A([1, 0, 1])
    high = np.interp(pos[:, 1], [-.04, .06], [1.10, .78])
    taddy.add(part, SHADE, (put(pos), nor, idx), "lit", lambda p, n: np.where(pleat, 1.0, .66) * high)
    inside = turn([(.0790, -.0395), (.066, -.028), (.040, .030), (0, .040)], 20)
    taddy.add(part, SHADE_LIT, (put(inside[0]), -inside[1], inside[2][:, ::-1]), "lit")
    a = np.linspace(0, 2 * pi, 33)
    ring = np.c_[np.cos(a), 0 * a, np.sin(a)]
    taddy.add(part, BRASS, loop(put(ring * .0800 + [0, -.0365, 0]), .0036, .0036, 5, ring), "metal")
    cap = turn([(.040, .052), (.0425, .058), (.036, .066), (.018, .072), (.010, .080), (0, .082)], 16)
    taddy.add(part, BRASS, (put(cap[0]), cap[1], cap[2]), "metal")
    bulb = turn([(0, -.034), (.014, -.030), (.022, -.016), (.018, .0), (0, .010)], 10)
    taddy.add(part, "#FFD98A", (put(bulb[0]), bulb[1], bulb[2]), "glow")
    # The wire handle, and the wooden grip in her hand.
    bow = [x * u + Y * v for u, v in ((-.040, .058), (-.060, .078), (-.066, .112), (-.056, .150), (-.040, .170), (0, .170), (.040, .170), (.056, .150), (.066, .112), (.060, .078), (.040, .058))]
    taddy.add(part, BRASS, sweep(put(smooth_path(A(bow), 2)), .0036, .0036, 5, unit(np.cross(x, Y))), "metal")
    taddy.add(part, "#7A4A2C", sweep(put([x * u + Y * .170 for u in (-.046, -.042, 0, .042, .046)]), A([.006, .0110, .0125, .0110, .006]), None, 8, Y), "satin")


def leg(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s * .086
    # She stands on her right leg; the left is a little in front, turned out and resting.
    fore = -.050 if s < 0 else .010
    out = .42 if s < 0 else .10
    taddy.add(part, HOSE, skin(limb([(x, .07, .020 + fore), (x, .20, .012 + fore * .9), (s * .080, .42, .010)], [.044, .055, .066]), (x - .10, .0, -.14), (x + .10, .50, .13), .013, 170), "cloth")
    rot = yaw(-s * out)
    put = lambda q: A(q) @ rot.T + A([x + s * (.012 if s < 0 else 0), 0, fore])

    def lay_in(shape):
        return [(put(q[0]), q[1] @ rot.T, q[2]) for q in (shape if isinstance(shape, list) else [shape])]
    upper = blend(.040, egg((0, .040, -.088), (.066, .058, .078)), egg((0, .046, .030), (.054, .062, .062)), limb([(0, .05, .022), (0, .098, .024)], [.054, .055]))
    upper = keep(.006, upper, lambda p: .010 - p[:, 1], lambda p: p[:, 1] - .100)
    upper = creased(upper, [((-.05, .088, -.050), (.05, .088, -.050), .012, -.004)])
    taddy.add(part, FELT, lay_in(skin(upper, (-.10, -.01, -.20), (.10, .13, .13), .0088, 360)), "cloth")
    a = np.arange(24) * 2 * pi / 24
    sole = np.c_[np.cos(a) * .064, np.sin(a) * .124 - .026]
    sole[:, 0] *= np.interp(sole[:, 1], [-.15, -.08, .02, .10], [1.02, 1.10, .90, .94])
    row = lambda y, g: np.c_[sole[:, 0] * (1 + g), np.full(24, y), (sole[:, 1] + .026) * (1 + g * .5) - .026]
    taddy.add(part, FELT_DARK, lay_in(sheet([row(0, -1), row(0, -.04), row(.004, .03), row(.014, .04), row(.018, -.02)], True, -Y, None, (0, .010, -.026))), "satin")
    ring, o = ring_on(upper, (0, .0225, -.026), n=41)
    taddy.add(part, FELT_LIT, lay_in(run(ring, unit(o), .0019, .017, .34, .001)))
    ring, o = ring_on(upper, (0, .096, .022), pitch(.10), n=25)
    taddy.add(part, FELT_LIT, lay_in(loop(ring, .0120, .0105, 7, Y)))
    top = Face.on(upper, (0, .05, -.060), pitch(pi / 2 - .35))
    taddy.add(part, PLUM, lay_in(top.dot(0, .030, .0150, .0080, sides=10)))  # A felt button.
    taddy.add(part, FELT_LIT, lay_in(top.dot(0, .030, .0050, .0120, sides=6)))


def settle_in():
    """Weight on her right leg and her head on one side, as if somebody had called from down the hall."""
    for bit in taddy.bits:
        part, p, n = bit[0], bit[2], bit[3]
        if part.startswith(("head", "eyes")):
            neck, r = A(taddy.joints["head"]), roll(.085) @ pitch(-.02)
            p[:] = (p - neck) @ r.T * 1.11 + neck - [0, .034, 0]  # A big head, close on her shoulders.
            n[:] = n @ r.T
        elif not part.startswith("leg"):
            y = p[:, 1]
            hip = np.interp(y, [.24, .62, .98], [0, 1, 2])
            p[:, 0] += .020 * np.sin(hip * pi / 2)
            lean = np.interp(y, [.70, .98], [0, 1])
            p[:, 1] -= .060 * p[:, 0] * lean


head()
hair()
tunic()
cardigan()
notebook()
lamp()
for one in (-1, 1):
    arm(one)
    leg(one)
settle_in()
taddy.write()
