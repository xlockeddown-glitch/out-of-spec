"""Desmond Oakes, 49. The Umbra Society's treasurer has brought the accounts again."""
from cast474_kit import *

SKIN, FLUSH, FOLD = "#D29770", "#D56347", "#995538"
DARK, HAIR, SHEEN, LIGHT = "#261D24", "#362830", "#483439", "#4F393B"
BLUE, DEEP, SLATE, SKY = "#293660", "#172442", "#405482", "#7388AA"
OAT, RIB, LINEN = "#DFCA9F", "#C5A77F", "#F6E6C9"
TWILL, PRESS = "#514854", "#645B65"
HIDE, CORDOVAN, BRASS = "#773733", "#A74733", "#D59E55"
HEAD = A([0, 1.708, -.170])
LS, RS = A([-.207, 1.302, -.044]), A([.207, 1.301, -.048])
BOOK = A([-.233, .918, -.110])
ORIENT = yaw(1.245) @ roll(.17)
LEDGER = "arm_l__Ledger"

desmond = Person("desmond", {"torso": (0, .739, .027), "head": (0, 1.432, -.094),
                             "arm_l": LS, "arm_r": RS, "leg_l": (-.102, .725, 0),
                             "leg_r": (.102, .725, 0), LEDGER: BOOK})
desmond.lit = (.24, .076, .018)
add = desmond.add


def fine(points, s=1, steps=3):
    return smooth_path(np.c_[A(points) * [s, 1], np.zeros(len(points))], steps)[:, :2]


def taper(n, thick, thin=.0006):
    return thin + (thick - thin) * np.sin(np.linspace(0, pi, n))**.8


# Work around the brow line, then tip the whole portrait forward over the collar.
SKULL = blend(.078, egg((0, 0, .006), (.182, .181, .173)),
              egg((-.069, -.094, -.049), (.108, .096, .112)),
              egg((.069, -.094, -.049), (.108, .096, .112)),
              egg((0, -.142, -.079), (.106, .076, .095)))
DOME = A([0, .014, .024])
comb = tresses(desmond, DOME)


def portrait():
    nose = blend(.012, egg((0, -.078, -.199), (.034, .025, .031)),
                 limb([(0, -.015, -.162), (0, -.073, -.195)], [.014, .021]),
                 *[egg((s * .024, -.082, -.188), (.017, .014, .018)) for s in (-1, 1)])
    whole = blend(.018, SKULL, nose, limb([(0, -.278, .084), (0, -.130, .024)], [.060, .068]))
    add("head", SKIN, skin(whole, (-.22, -.36, -.25), (.22, .20, .22), .010, 1420), "skin",
        blushed(SKIN, FLUSH, [((.117, -.086, -.125), [.051, .037, .075], .64, 3),
                              ((0, -.080, -.222), [.040, .027, .038], .49, 3),
                              ((.076, -.064, -.15), [.048, .014, .06], .25, 3)]))
    face = Face.on(SKULL, (0, 0, 0))
    Eyes(desmond, face, .076, -.022, .041, .044, iris="#90542B", ink="#24171A",
         lash="#352129", lashes=0, look=(.002, -.001), lid=.63, big=1.035, pupil=.68,
         line=.0063, tilt=-.095, smile=.065)
    for s in (-1, 1):
        ear(desmond, SKIN, "#A6563C", (.188, -.062, .001), 1.06, s)
        for col, path, r in [
                ("#AC664A", [(.036, .012), (.055, .023), (.081, .022), (.114, .006)], .0033),
                ("#A36046", [(.048, -.065), (.070, -.074), (.096, -.073), (.112, -.063)], .0025),
                (FOLD, [(.120, -.026), (.130, -.024), (.140, -.020)], .0018),
                (FOLD, [(.119, -.034), (.128, -.036), (.136, -.043)], .0016)]:
            q = fine(path, s, 2)
            add("head", col, face.line(q, taper(len(q), r), .0007, 5), "skin")
        # His right eyebrow goes up just a little further when he checks the sum.
        q = fine([(.023, .056 + s * .006), (.049, .063 + s * .006), (.096, .045), (.133, .021)], s)
        t = np.linspace(0, 1, len(q))
        size = .016 * np.interp(t, [0, .12, .44, .8, 1], [.47, 1, .90, .65, .11])
        add("head", HAIR, face.line(q, size, .005, 8, size * .62), "satin")
        add("head", SHEEN, face.line(q[:-2] + [0, .005], taper(len(q)-2, .0038), .013, 5), "satin")
    q = fine([(-.044, .096), (-.019, .093), (.012, .096), (.041, .094)])
    add("head", "#B17250", face.line(q, taper(len(q), .0016), .0004, 4), "skin")
    t = np.linspace(-1, 1, 15)
    lip = np.c_[.051 * t, -.142 + .013 * t**2 - .005 * t]
    add("head", "#AF5C48", face.line(lip * [.76, 1] - [0, .005], taper(len(t), .008), .003, 6), "skin")
    add("head", "#57272B", face.line(lip, taper(len(t), .0042, .0016), .007, 5), "satin")
    beard(face)
    hair()
    tilt = roll(.037) @ yaw(-.048) @ pitch(-.072)
    for part, _, p, n, _, _ in desmond.bits:
        if part not in ("head", "eyes", "eyes_shut"):
            continue
        p[:] = p @ tilt.T * 1.33 + HEAD
        n[:] = n @ tilt.T


def beard(face):
    # Each line of the comb starts high by the ear or just below the lip.
    def jaw(a):
        u, c = sin(a), cos(a)
        return A([(.172*u, -.175 + .098*u*u, -.035 - .135*c),
                  (.175*u, -.196 + .071*u*u, -.022 - .156*c),
                  (.158*u, -.221 + .049*u*u, -.018 - .154*c),
                  (.122*u, -.249 + .037*u*u, -.031 - .121*c),
                  (.084*u, -.259 + .027*u*u, -.048 - .070*c)])

    g = A([jaw(a) for a in np.linspace(-1.78, 1.78, 23)]).transpose(1, 0, 2)
    mid = A([0, -.155, -.040])
    add("head", DARK, sheet(np.concatenate([g, [g[-1] * [.8, .90, .32]]]), False, out=mid), "satin")
    for i in range(-7, 8):
        a = i * .235
        q = jaw(a)
        q[:, 0] += .013 * np.sin(np.linspace(0, pi, 5) + a) - .009*sin(1.2*a)
        q[-1, 1] += .003 * sin(4 * i)
        q[0, 1] += .006 * cos(3*i)
        q[:, 2] -= .004*sin(2*i)
        if abs(i) >= 3:
            q[0] += [0, .009 * abs(sin(a)), 0]
        color = [HAIR, SHEEN, HAIR, "#402E32"][i % 4] if i != -2 else "#ADA59F"
        comb(color, q, .035 if i%2 else .033, .58, 2, 8 if abs(i) < 4 else 6, root=.43, tip=.14, belly=.40)
    for s in (-1, 1):
        comb(HAIR, A([(.153, .034, -.052), (.180, -.023, -.057), (.174, -.085, -.064),
                      (.156, -.152, -.082), (.125, -.187, -.097)]) * [s, 1, 1], .034, .6, 2, tip=.15)
        # Two soft wings of moustache, leaving the smile clear.
        for i in range(2):
            q = fine([(.000, -.106 + i*.007), (.029, -.109 + i*.006),
                      (.064, -.121 + i*.007), (.079 + .017*i, -.150 + i*.014)], s, 2)
            p, n = face.at(q[:, 0], q[:, 1])
            comb((HAIR, SHEEN)[i], p + n * (.016 - i*.008), .019, .77, 1, root=.58, tip=.12)


def hair():
    radii = A([.194, .184, .189])
    under = cut(.022, blend(.04, egg(DOME, radii), egg((0, -.044, .085), (.164, .106, .110))),
                egg((0, -.059, -.178), (.193, .205, .219)))
    add("head", DARK, skin(under, (-.23, -.20, -.22), (.23, .22, .24), .014, 300), "satin")

    def waves(path, color, size, puff, steps=2, sides=8):
        a, e = np.radians(A(path)).T
        q = smooth_path(np.c_[np.sin(a)*np.cos(e), np.sin(e), -np.cos(a)*np.cos(e)], steps)
        t = np.linspace(0, 1, len(q))
        d = unit(q)
        r = 1 / np.linalg.norm(d / radii, axis=1) + puff * (.36 + .75 * np.sin(pi * t**.75))
        comb(color, DOME + d * r[:, None], size, .52, 1, sides, root=.39, tip=.09, belly=.42, groove=.05)

    # A low part at the left temple, a broad wave swept up over the forehead.
    for s in (-1, 1):
        for i in range(6):
            t = i/5
            path = [(-29, 49 + t*60),
                    (s*(10 + 112*t) - (21 if s < 0 else 0), 43 + 23*t + (10 if s > 0 else -3)),
                    (s*(49 + 92*t), 29 + 17*t + (5 if s > 0 else -3)),
                    (s*(80 + 84*t), 10 + 10*t), (s*(116 + 62*t), -7 - 6*t)]
            waves(path, (HAIR, SHEEN, "#3D2C33")[i % 3], .055, .019 + .005*(i % 2), 3 if i in (0, 4, 5) else 2)
        for j in range(5):
            a = 90 + j*19
            waves([(s*(a-14), 27), (s*a, 8), (s*(a+9), -18),
                   (s*(a+14), -31 - 5*j)], (SHEEN, HAIR)[j % 2], .046, .017, 2, 6)
    waves([(160, 72), (151, 51), (158, 27), (166, -1)], HAIR, .041, .019)
    waves([(-163, 74), (-163, 46), (-178, 20), (171, -9), (163, -38)], SHEEN, .048, .018)
    waves([(-26, 47), (-10, 43), (19, 37), (46, 32), (67, 10)], SHEEN, .035, .035, 4)
    waves([(-23, 46), (-7, 35), (18, 34), (38, 36)], LIGHT, .014, .033, 3, 6)
    waves([(-26, 44), (-16, 35), (-6, 29), (-4, 20)], HAIR, .013, .020, 3, 6)
    waves([(-38, 42), (-54, 25), (-63, 2), (-68, -13)], SHEEN, .024, .018)


# The two fronts are cut up quite differently. The right elbow lifts the cloth in
# front, the book pushes the left fold out and the far corner drops behind it.
def mantle(s):
    right = s > 0
    neck = []
    for a in np.linspace(0, pi, 19):
        neck.append((.099*sin(a), 1.423 - .033*cos(a), -.081 - .097*cos(a)))
    shoulder = [
        (0, 1.305, -.223), (.065, 1.314, -.221), (.121, 1.328, -.208), (.164, 1.334, -.192),
        (.207, 1.337, -.164), (.248, 1.338, -.150), (.272, 1.337, -.138),
        (.293, 1.337, -.113), (.303, 1.341, -.078), (.307, 1.337, -.044),
        (.294, 1.342, -.003), (.285, 1.344, .027), (.264, 1.349, .062),
        (.225, 1.355, .081), (.193, 1.361, .100), (.152, 1.365, .118),
        (.103, 1.367, .140), (.053, 1.370, .138), (0, 1.373, .152)]
    hem = [
        (0, .894, -.197), (.077, .924, -.187), (.145, .957, -.172),
        (.183, 1.022, -.194), (.211, 1.121, -.207), (.252, 1.157, -.212),
        (.316, 1.131, -.225), (.376, 1.081, -.203), (.414, 1.027, -.177),
        (.423, .973, -.108), (.437, .939, -.048), (.405, .919, -.001),
        (.408, .894, .061), (.367, .937, .121), (.297, .923, .141),
        (.234, .909, .205), (.155, .895, .193), (.079, .855, .244), (0, .833, .229)]
    if not right:
        hem[1:15] = [
            (.073, .935, -.211), (.111, 1.020, -.196), (.119, 1.120, -.219),
            (.176, 1.167, -.246), (.239, 1.136, -.227), (.276, 1.089, -.165),
            (.362, 1.055, -.148), (.433, 1.018, -.096), (.471, .957, -.018),
            (.460, .924, .054), (.441, .905, .097), (.412, .864, .172),
            (.364, .897, .169), (.302, .868, .221)]
    top, edge, end = [smooth_path(A(row), 2) for row in (neck, shoulder, hem)]
    # Round the shoulder before the nearly vertical fall. Folds widen away from the neck.
    a = np.linspace(0, pi, len(top))
    d = np.c_[np.sin(a), 0*a, -np.cos(a)]
    high = top*.49 + edge*.51 + Y*(.021 - .006*np.sin(a))[:, None]
    mid = edge*.65 + end*.35 + d*.013
    mid[:, 2] -= .021*np.cos(a)
    mid[:, 1] += .020*np.sin(a)
    g = np.stack([smooth_path([p, q, r, u, v], 2) for p, q, r, u, v in zip(top, high, edge, mid, end)], 1)
    f = np.linspace(0, 1, len(g))[:, None]
    ripple = np.sin(16*a + .5*s + 2*f + .6*np.sin(6*a - 3*f))
    g += d[None] * (.019 * ripple * f * np.minimum(1, 3*np.sin(a))**2)[..., None]
    # The fabric pulls diagonally from the elbow. Two hollows either side of
    # the shoulder blade spread into the loose cloth below the arm.
    drop = np.maximum((f-.32)/.68, 0)
    for start, stop, depth, width in [(1.68, 1.94, .023, .16), (1.95, 2.18, -.024, .14),
                                      (2.43, 2.63, .037, .16), (2.58, 2.86, -.022, .13),
                                      (.86, 1.17, .019, .16), (1.10, 1.39, -.013, .13)]:
        centre = start + (stop-start)*drop + .08*s*drop
        pull = depth * drop**.65 * np.exp(-((a-centre)/width)**2)
        g += d[None] * pull[..., None]
    return g * [s, 1, 1]


def panel(part, g):
    # Turn under the lower edge, with two woven stripes and a line of saddle stitch.
    up = unit(g[-2] - g[-1])
    rows = [g[-1] + up*h for h in (.048, .038, .026, .015, .009)]
    g = np.concatenate([g[:-1], rows, g[-1:]])
    n = outward(g)
    if (np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)) * n).sum() < 0:
        g, n = g[:, ::-1], n[:, ::-1]
    colors = [BLUE] * (len(g)-6) + [BLUE, SLATE, DEEP, BLUE, SKY, SLATE]
    c = A([hex_rgb(col) for col in colors], float) / 255
    c = np.vstack([c[0], c, c[-1]])
    light = np.ones((len(g)+2, 2*g.shape[1]))
    light[:, g.shape[1]:] *= .60
    light[1:-1, :g.shape[1]] *= .82 + .24 * np.abs(n[:, :, 2]) + .14 * n[:, :, 1]
    tint = (light[..., None] * c[:, None]).reshape(-1, 3)
    # The lining needn't duplicate every colour change on the face.
    pos, normal, faces = cloth(g, .014)
    cols = g.shape[1]
    index = np.arange(len(pos)).reshape(-1, 2*cols)
    index[-7:-2, cols+1:-1] = index[-2, cols+1:-1]
    index[2:5:2, cols+1:-1] = index[1:4:2, cols+1:-1]
    used, idx = np.unique(index.ravel()[faces], return_inverse=True)
    add(part, BLUE, (pos[used], normal[used], idx.reshape(-1, 3)), "cloth", lambda p, m: tint[used])
    add(part, "#C79E73", run(g[-3] + n[-3]*.0074, n[-3], .0022, .021, .32, .0015))


def poncho():
    left, right = mantle(-1), mantle(1)
    # A full fold overlaps the arm at either side of the yoke. Its seam is hidden
    # in the return, so the panels are free to swing from the shoulder.
    for part, g in (("arm_l", left), ("arm_r", right)):
        side = g[:, 7:30].copy()
        n = outward(side)
        side += n * np.interp(np.arange(23), [0, 3, 19, 22], [-.034, .001, .001, -.034])[None, :, None]
        panel(part, side)
    front = np.concatenate([left[:, 10:0:-1], right[:, :11]], 1)
    back = np.concatenate([left[:, 26:-1], right[:, :25:-1]], 1)
    for g in (front, back):
        panel("torso", g)
        n = outward(g)
        for j in (0, -1):
            add("torso", SLATE, sweep(g[:, j] + n[:, j]*.004, .006, .005, 5, n[:, j]))
            k = 1 if j == 0 else -2
            add("torso", SKY, run(g[:, k] + n[:, k]*.007, n[:, k], .0018, .020))
    # Pointed collar, folded over from a narrow stand and trimmed at its free edge.
    a = np.linspace(.20, 2*pi-.20, 33)
    tip = np.abs(np.linspace(-1, 1, len(a)))**9
    base = np.c_[.093*np.sin(a), 1.461-.031*np.cos(a), -.083-.098*np.cos(a)]
    turn = np.c_[.126*np.sin(a), 1.473-.029*np.cos(a), -.077-.134*np.cos(a)]
    fall = np.c_[.265*np.sin(a), 1.420-.035*np.cos(a)-.158*tip-.062*np.minimum(np.cos(a), 0)**2,
                 -.044-.220*np.cos(a)-.006*tip]
    g = A([base - .064*Y, base, turn, .52*turn+.48*fall+.012*Y, fall])
    add("torso", SLATE, cloth(g, .018))
    n = outward(g)
    add("torso", BLUE, sweep(fall, .010, .010, 6, n[-1]))
    add("torso", SKY, run(fall*.83 + g[-2]*.17 + n[-1]*.009, n[-1], .0020, .017))
    fastenings(front)


def fastenings(g):
    # Project onto the actual cloth triangles so the bulging pocket follows every fold.
    p, _, tri = sheet(g, False)
    v = p[tri]
    a, b, c = v[:, 0], v[:, 1]-v[:, 0], v[:, 2]-v[:, 0]
    det = b[:, 0]*c[:, 1] - b[:, 1]*c[:, 0]

    def find(x, y):
        dx, dy = x[:, None]-a[:, 0], y[:, None]-a[:, 1]
        u = (dx*c[:, 1]-dy*c[:, 0])/det
        w = (dy*b[:, 0]-dx*b[:, 1])/det
        z = a[:, 2] + u*b[:, 2] + w*c[:, 2]
        i = np.minimum(np.minimum(u, w), 1-u-w).argmax(1)
        return np.c_[x, y, z[np.arange(len(x)), i]-.006], np.tile(-Z, (len(x), 1))

    f = Quilt(find)
    # A leather keeper and two brass buttons just below the points of the collar.
    tab = fine([(-.068, 1.206), (-.026, 1.201), (.023, 1.201), (.068, 1.206)], steps=2)
    add("torso", "#874633", f.line(tab, .014, .004, 8, .006), "satin")
    for sign in (-1, 1):
        add("torso", BRASS, f.dot(.056*sign, 1.205, .011, .015, sides=10, base=.005), "metal")

    # Sew the pocket around the light, carrying the colour out onto the cloth.
    o = poly([(-.086, 1.142), (.014, 1.130), (.152, 1.148), (.151, 1.000),
              (.112, .974), (.007, .952), (-.071, .986)], .022, 3)
    center = A([-.010, 1.022])
    # Subdivide long edges to keep a round falloff even at the corners.
    o = np.vstack([np.linspace(a, b, max(1, int(np.ceil(np.linalg.norm(a-b)/.028))),
                               endpoint=False) for a, b in zip(o, np.roll(o, -1, axis=0))])
    ray = o-center
    radius = np.linalg.norm(ray, axis=1)
    rows = []
    for k, lift in [(0, .032), (.014, .031), (.026, .029), (.041, .026),
                    (.057, .023), (radius*.90, .016), (radius*.97, .012), (radius, -.003)]:
        q = center + ray*np.broadcast_to(k/radius, len(o))[:, None]
        pos, _ = f.at(*q.T)
        rows.append(pos - Z*lift)
    # Just the centre emits. The rest is a warm dye gradient in the same mesh.
    for start, stop, colors, finish in [
            (0, 3, ["#FFCF85", "#F4A65C", "#CD784C"], "lit"),
            (2, 8, ["#CD784C", "#774F5C", SLATE, SLATE, BLUE, DEEP], "cloth")]:
        shade = np.repeat(A([hex_rgb(col) for col in colors])/255, len(o), 0)
        add("torso", SLATE, sheet(rows[start:stop], True, -Z, out=[0, 1, 0]), finish, lambda p, n: shade)
    add("torso", SKY, f.stitches(closed(center + ray*.90), .0020, .35, .016, .017))
    lip = fine([(-.083, 1.136), (.018, 1.121), (.088, 1.127), (.148, 1.139)])
    add("torso", DEEP, f.line(lip, .012, .013, 6, .008))
    add("torso", SKY, f.line(lip + [0, .006], .007, .018, 6, .005))


def sweater():
    # A little surplus knit gathers on the ribbed waistband.
    wool = trunk([(.761, .196, .148, .025), (.802, .202, .150, .026), (.841, .212, .161, .021),
                  (.914, .193, .153, .012), (1.028, .181, .146, .002), (1.18, .196, .153, -.024),
                  (1.294, .180, .135, -.043), (1.360, .117, .096, -.070), (1.414, .084, .080, -.080)])
    wool = creased(wool, [(a, b, .021, h) for a, b, h in [
        ((-.17, .845, -.09), (.060, .873, -.146), .011), ((.02, .830, -.126), (.173, .878, -.095), -.015),
        ((.18, .888, .088), (-.05, .838, .179), .012), ((.087, .889, .151), (.17, .947, .112), -.009)]])
    add("torso", OAT, skin(wool, (-.25, .73, -.2), (.25, 1.44, .23), .014, 690))
    a = np.arange(68)*2*pi/68
    rib = np.arange(68) % 2
    out = np.c_[np.sin(a), 0*a, -np.cos(a)]
    out *= [.208, 0, .158]
    out *= (np.abs(np.sin(a))**2.5 + np.abs(np.cos(a))**2.5)[:, None]**(-.4)
    rows = [out * (1 + w + rib*.017)[:, None] + [0, y, .025]
            for w, y in [(-.125, .775), (.019, .746), (.040, .758), (.041, .802), (-.038, .817)]]
    add("torso", OAT, sheet(rows, out=(0, .78, .025)), "cloth",
        lambda p, n: np.tile(.73 + .31*rib, len(rows)))
    add("torso", RIB, run(closed(rows[3]), unit(closed(out)), .0018, .020, .30, .001))


def leg(s):
    part = "leg_l" if s < 0 else "leg_r"
    x = .121 if s > 0 else .134
    z = -.066 if s < 0 else .041
    bend = -.073 if s < 0 else -.031
    # Pressed front and back, with a soft break on the instep.
    levels = [(.150, x, .082, .088, z+.039), (.162, x, .091, .093, z+.034),
              (.186, x, .091, .096, z+.026), (.201, x, .085, .090, z+.032),
              (.223, x, .089, .091, z+.022), (.252, x, .081, .086, z+.012),
              (.365, .114, .082, .093, bend+.032), (.424, .111, .084, .095, bend+.004),
              (.456, .112, .087, .097, bend), (.488, .110, .084, .095, bend+.018),
              (.571, .108, .094, .110, bend*.37), (.653, .104, .098, .122, .015),
              (.720, .096, .106, .123, .027), (.792, .089, .098, .108, .025)]
    a = np.radians([0, 7, 35, 64, 90, 117, 145, 172, 180, 188, 215, 243, 270, 296, 325, 353])
    ridge = np.cos(a)**220
    rows = []
    for j, (y, u, r, d, back) in enumerate(levels):
        fold = .008*sin(j*1.92)*np.sin(a+.65) if j in (2, 3, 4, 7, 8, 9) else 0
        rows.append(np.c_[s*u + r*np.sin(a), y+fold+0*a, back-(d + .008*ridge)*np.cos(a)])
    inner = rows[0]*.68 + A([s*x, .167, z+.038])*.32
    rows.insert(0, inner)
    rows.append(np.tile([s*.089, .792, .025], (16, 1)))
    light = np.outer([.55, .82, 1, 1, .80, 1, .94, 1, .95, 1, .90, 1, 1, .92, .72, .6],
                     .96 + .34*ridge - .10*np.roll(ridge, -1))
    add(part, TWILL, sheet(rows, last=Y, out=(s*x, .43, 0)), "cloth", lambda p, n: light.ravel())
    add(part, PRESS, run(closed(rows[3]), unit(closed(rows[3])-[s*x, .186, z+.026]), .0016, .022))
    add(part, "#403644", sweep(A(rows)[2:-1, 4*s], .0026, .0019, 4, X))

    shoe(part, (s*x, 0, z), .26 if s < 0 else -.11)


def shoe(part, at, angle):
    # Low walking shoes, with a burnished toe cap and waxed crossing laces.
    start = len(desmond.bits)
    rot = yaw(angle)
    upper = blend(.043, egg((0, .066, -.101), (.098, .067, .104)),
                  egg((0, .072, .041), (.077, .072, .080)),
                  limb([(0, .070, -.062), (0, .157, .035)], [.070, .068]))
    upper = keep(.008, upper, lambda p: .019-p[:, 1], lambda p: p[:, 1]-.187)
    add(part, "#794738", skin(upper, (-.13, 0, -.23), (.13, .22, .15), .010, 350), "satin",
        lambda p, n: np.interp(p[:, 2], [-.20, -.14, -.10, 0, .10], [.86, 1.13, .97, .84, .98]))

    a = np.arange(24)*pi/12
    outline = np.c_[np.cos(a), 0*a, np.sin(a)]
    outline[:, 0] *= .103 - .020*np.clip((outline[:, 2]+.35)*1.5, 0, 1)
    outline[:, 2] *= .165
    sole = [outline*r + [0, y, -.041] for y, r in
            [(0, 0), (0, .98), (.008, 1.025), (.029, 1.025), (.036, 1.04), (.040, .90)]]
    col = np.repeat(A([hex_rgb(k) for k in ["#382931"]*3 + ["#493031", "#AE6941", "#995533"]])/255, 24, 0)
    add(part, HIDE, sheet(sole, True, -Y, None, (0, .024, -.041)), "satin", lambda p, n: col)
    face = Face.on(upper, (0, .090, -.095), pitch(1.03))
    u = np.linspace(-1, 1, 11)
    add(part, "#BC8056", face.stitches(np.c_[u*.084, -.046+.032*u*u], .002, .27, .015, .001))
    for i in range(3):
        v = -.007 + i*.025
        for s in (-1, 1):
            add(part, BRASS, face.dot(s*.042, v, .007, .004, sides=6), "metal")
            if i < 2:
                path = [(s*.042, v), (s*.015, v+.008), (-s*.015, v+.017), (-s*.042, v+.025)]
                add(part, "#E5BD83", face.line(path, .0051, .005+.002*s, 5))
    for b in desmond.bits[start:]:
        b[2][:] = b[2] @ rot.T + at
        b[3][:] = b[3] @ rot.T


def book_at(q):
    return A(q) @ ORIENT.T + BOOK


def ledger():
    w, h = .159, .178

    def plate(color, outline, z0, z1, finish="cloth", soft=.002):
        o = A(outline)
        mid = o.mean(0)
        inner = mid + (o-mid)*(1-soft/np.linalg.norm(o-mid, axis=1))[:, None]
        n = len(o)
        for z, side in ((z0, -1), (z1, 1)):
            p = np.vstack([np.c_[inner, np.full(n, z)], [[*mid, z]]])
            add(LEDGER, color, (book_at(p), np.tile(ORIENT @ Z*side, (n+1, 1)),
                                [(i, (i+1)%n, n) for i in range(n)]), finish)
        add(LEDGER, color, sheet([book_at(np.c_[r, np.full(n, z)]) for r, z in
                                  ((inner, z0), (o, z0+soft), (o, z1-soft), (inner, z1))],
                                 True, out=BOOK + ORIENT @ Z*((z0+z1)/2)), finish)

    def corners(u, v, r=.014):
        return poly([(-u, -v), (u, -v), (u, v), (-u, v)], r, 2)

    for s in (-1, 1):
        plate(CORDOVAN, corners(w, h), s*.039-.005, s*.039+.005, "satin")
    plate("#F2DAA9", corners(w-.008, h-.008), -.035, .035)
    plate(HIDE, poly([(.115, -h-.001), (w+.004, -h-.001), (w+.004, h+.001), (.115, h+.001)], .009, 2), -.046, .046, "satin")
    add(LEDGER, "#D69F62", run(book_at([(.106, -h+.014, -.0448), (.106, h-.014, -.0448)]),
                                 np.tile(ORIENT @ -Z, (2, 1)), .0019, .018))
    for y in (-.140, .120):
        plate(BRASS, poly([(.117, y), (.166, y), (.166, y+.010), (.117, y+.010)], .004, 1),
              -.047, .047, "metal", .001)
    # A blind rule pressed around the cover and small brass corner guards.
    q = closed(poly([(-.143, -.162), (.092, -.162), (.092, .162), (-.143, .162)], .014, 3))
    add(LEDGER, "#CD7550", loop(book_at(np.c_[q, np.full(len(q), -.0445)]),
                                 .0023, .0015, 4, ORIENT @ Z), "satin")
    for s in (-1, 1):
        corner = poly([(-.158, s*.176), (-.158, s*.131), (-.115, s*.176)], .006, 2)
        plate(BRASS, corner, -.046, -.041, "metal", .001)
    for v in (-.019, .006, .021):
        edge = book_at([(-.151, -.159, v), (-.151, .159, v)])
        add(LEDGER, "#C3A077", sweep(edge, .0018, .001, 4, ORIENT @ X))
    # The pencil runs through a pair of leather loops at the spine.
    def pencil(col, a, b, r, r2, finish="satin"):
        add(LEDGER, col, sweep(book_at([(.171, a, 0), (.171, b, 0)]), A([r, r2]), None, 8, ORIENT @ Z), finish)

    pencil("#E9A337", -.131, .146, .011, .011)
    pencil("#F7D29B", -.162, -.131, .003, .011)
    pencil(DARK, -.168, -.157, .001, .004)
    pencil(BRASS, .143, .162, .012, .012, "metal")
    pencil("#D76A5A", .162, .182, .011, .010)
    for y in (-.095, .061):
        pencil(HIDE, y, y+.032, .017, .017)
    ribbon = smooth_path(book_at([(.102, -.158, .006), (.106, -.190, .005),
                                 (.117, -.234, -.002), (.114, -.276, -.014)]), 3)
    add(LEDGER, "#B92C38", sweep(ribbon, .014, .0028, 4, ORIENT @ Z), "satin")


def sleeve(part, a, e, w):
    d = unit(w-e)
    fabric = limb([a, e, e*.40+w*.60, w-d*.070], [.074, .067, .062, .049])
    fabric = keep(.006, fabric, lambda p: (p-w) @ d + .062)
    across = unit(np.cross(d, Y))
    folds = []
    for f, height in ((.19, .006), (.31, -.004), (.45, .005), (.61, -.004)):
        mid = e + (w-e)*f + across*(.064 if part == "arm_r" else -.064)
        up = unit(np.cross(across, d))
        folds.append((mid-up*.058-d*.023, mid+up*.057+d*.023, .024, height))
    fabric = creased(fabric, folds)
    if part == "arm_l":
        # The thick boards press a flat into the wool on the inside of his arm.
        fabric = cut(.016, fabric, block(BOOK, (.169, .19, .046), .014, ORIENT))
    lo, hi = A([a, e, w]).min(0)-.10, A([a, e, w]).max(0)+.10
    add(part, OAT, skin(fabric, lo, hi, .0098, 720 if part == "arm_l" else 555))
    cuffed(desmond, part, RIB, w-d*.074, d, .060, .039, .009, sides=14, wobble=.003)
    cuffed(desmond, part, LINEN, w-d*.026, d, .049, .079, .007, sides=16)
    a = np.linspace(0, 2*pi, 25)
    out = np.outer(np.cos(a), across) + np.outer(np.sin(a), np.cross(d, across))
    add(part, RIB, run(w+out*.056, out, .0017, .015))
    n = unit(np.cross(d, Y))
    if n[2] > 0:
        n = -n
    if part == "arm_l":
        n = unit(n - Y*.40 + d*(.40*d[1]))
    at = w-d*.020+n*.054
    add(part, BRASS, sweep(A([at, at+n*.006]), .009, None, 8, d), "metal")
    return d


def hands():
    w = A([.204, 1.051, -.270])
    d = sleeve("arm_r", RS, A([.340, .989, -.104]), w)
    rot = aim((-.98, .19, -.058), (.10, .165, 1))
    palm = moved(hand(1.44, (.061, .061, .076, .115), .03, .108, 1, 1.01), w, rot)
    grip = blend(.017, palm, limb([w-d*.043, w, w+rot @ (-Y*.046)], [.043, .037, .035]))
    add("arm_r", SKIN, skin(grip, (-.025, .95, -.35), (.302, 1.205, -.125), .0051, 1180), "skin")

    # With his palm under the lower board, the fingers come up the inside and
    # the thumb pins the cover. Make this hand in the book's own frame.
    w = A([-.014, -.182, -.121])
    d = sleeve("arm_l", LS, A([-.374, .981, -.004]), book_at(w))
    palm = blend(.024, limb([w-ORIENT.T @ d*.052, w, (.012, -.205, -.058)], [.042, .037, .033]),
                 egg((.025, -.204, -.033), (.060, .028, .054), roll(.08)))
    thumb = limb([(.050, -.195, -.059), (.077, -.163, -.064), (.085, -.121, -.058)], [.023, .020, .016])
    fingers = []
    for i in range(4):
        x = .070-i*.029
        y = (-.144, -.135, -.144, -.163)[i]
        fingers.append(limb([(x, -.207, -.016), (x+.004, -.202, .032),
                             (x+.009, -.184, .056), (x+.012, y, .055)], [.016, .0155, .014, .013]))
    grip = blend(.014, palm, thumb, blend(.005, *fingers))
    pos, n, idx = skin(grip, (-.143, -.269, -.187), (.16, -.072, .10), .0050, 1040)
    add("arm_l", SKIN, (book_at(pos), n @ ORIENT.T, idx), "skin")


portrait()
sweater()
poncho()
ledger()
hands()
for side in (-1, 1):
    leg(side)
desmond.write()
