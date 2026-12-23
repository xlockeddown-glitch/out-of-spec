"""The room at the top of the slowest elevator: Constance kept it ready for two. A window for the blue sunrise, a chair
for two before it, a made bed, a kettle, two cups, and a lamp that was never lit.
Written to assets/voxels_cute/elevator_<id>.glb. Run: python tools/voxgen/prop541b_top.py [id ...]"""
from prop541b_kit import *

PALE, PALE_LIT, HONEY, HONEY_LIT, HONEY_DARK = "#F3E8D4", "#FFFAEF", "#C98A55", "#E0A872", "#8E5533"
QUILT = ["#6FAE45", "#E3AE3C", "#B5523A", "#4F7DB5", "#8A66B5"]


def hill(xs, ys, low, z, color, lit, half, spring, rise):
    """A strip of land from its skyline down, lighter along the top."""
    lim = spring + rise * np.sqrt((1 - (xs / half)**2).clip(0))
    ys = np.minimum(ys, lim)
    g = np.stack([np.c_[xs, ys, np.full(len(xs), z)], np.c_[xs, np.maximum(ys - .07, low), np.full(len(xs), z)], np.c_[xs, np.full(len(xs), low), np.full(len(xs), z)]])
    pos, nor, idx = sheet(g, False)
    n = len(xs)
    a, b = A(hex_(lit)), A(hex_(color))
    col = np.r_[np.tile(a, (n, 1)), np.tile(b, (n, 1)), np.tile(b * .82, (n, 1))]
    return (pos, np.tile(Z, (len(pos), 1)).astype(float), idx), lambda q, m: col


def hex_(c):
    return [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def sunrise_window():
    """A window as wide as the wall will let it be. The sky and the land behind it take their colors from `sky`."""
    p = Piece("sunrise_window", {"sky": (0, 0, 0), "land": (0, 0, 0), "homes": (0, 0, 0)}, 2.8)
    half, spring, rise, sill = 1.92, 1.42, 1.28, .52
    with p.on(part="sky"):
        o = brow(half + .02, spring, rise + .02, 40, sill)
        p.put(WHITE, cutout(o, .012), "glow")
    rng = np.random.default_rng(11)
    xs = np.linspace(-half, half, 61)
    with p.on(part="land"):
        def table(x, mid, wide, high, soft_=.05):
            return high * np.clip((wide / 2 + soft_ - np.abs(x - mid)) / soft_, 0, 1)
        far = 1.02 + sum(table(xs, m, w, h, .07) for m, w, h in ((-1.5, .50, .16), (-1.42, .22, .07), (-.62, .30, .10), (1.36, .62, .20), (1.50, .24, .08))) + .012 * np.sin(xs * 9)
        shape, tint = hill(xs, far, sill, .030, "#B98A93", "#E3B7AE", half, spring, rise)
        p.put("#B98A93", shape, "glow", tint=tint)
        midt = .90 + sum(table(xs, m, w, h, .08) for m, w, h in ((-1.10, .34, .13), (.98, .26, .10), (1.75, .30, .16))) + .02 * np.sin(xs * 5 + 1)
        shape, tint = hill(xs, midt, sill, .050, "#A85F4E", "#D98E6C", half, spring, rise)
        p.put("#A85F4E", shape, "glow", tint=tint)
        near = .70 + .055 * np.sin(xs * 2.2 + .6) + .02 * np.sin(xs * 7) + .10 * np.clip(np.abs(xs) - 1.2, 0, 1)
        shape, tint = hill(xs, near, sill, .072, "#7C3B31", "#C06B48", half, spring, rise)
        p.put("#7C3B31", shape, "glow", tint=tint)
    with p.on(part="homes"):  # three domes far below, with somebody up early in each
        for x, y, r in ((-.34, .765, .070), (-.17, .755, .048), (.42, .758, .058)):
            p.put("#FFD79A", cutout([(x + r * cos(t), y + r * .8 * sin(t)) for t in np.linspace(0, pi, 9)], .062), "glow")
    # The frame, a deep honey sill, white panels under it.
    p.paint(PALE, rbox((0, .24, .11), (4.10, .48, .22), .03))
    for k in range(5):
        p.panel((-1.60 + .80 * k, .245, .218), .66, .30, PALE_LIT, .05, .014, .011, n=3)
        p.rivet((-1.60 + .80 * k, .245, .230), .020)
    p.paint(HONEY, rbox((0, .515, .20), (4.24, .075, .42), .028), "gloss")
    fat = .095
    line = path(brow(half + fat * .8, spring, rise + fat * .8, 30, sill), .10)
    p.paint(HONEY, sweep(line, fat, .11, 10, Z), "gloss")
    p.brass(sweep(path(brow(half + .012, spring, rise + .012, 30, sill), .185), .018, None, 5, Z), BRASS_LIT)
    for x in (-.96, .96):
        top = spring + rise * sqrt(1 - (x / half)**2)
        p.paint(HONEY_LIT, rbox((x, (sill + top) / 2, .125), (.055, top - sill + .05, .055), .012))
    p.paint(HONEY_LIT, rbox((0, spring + .02, .125), (2 * half + .04, .050, .050), .012))
    for x in (-.96, .96):
        p.brass(ball((x, spring + .02, .158), (.040, .040, .020), 5, 10), BRASS_LIT)
    # Linen curtains, tied back.
    for s in (-1, 1):
        rows = []
        for y, mid, wide in ((1.98, 1.80, .40), (1.70, 1.84, .38), (1.36, 1.92, .26), (1.18, 1.965, .15), (1.02, 1.94, .21), (.80, 1.92, .27), (.60, 1.92, .29)):
            u = np.linspace(-.5, .5, 13)
            rows.append(np.c_[s * (mid + wide * u), np.full(13, y), .275 + .032 * np.sin(u * 5 * 2 * pi) * (wide / .4)**.5])
        p.put(LINEN, cloth(np.stack(rows), .016), "cloth", tint=lambda q, n: .98 + 1.1 * (q[:, 2] - .275))
        p.put("#E3AE3C", hoop((s * 1.965, 1.18, .275), .088, .018, n=16, sides=5), "cloth")
        p.brass(rod((s * 2.06, 1.18, .02), (s * 2.06, 1.18, .26), .014, sides=6))
    p.brass(rod((-2.09, 2.00, .275), (-1.52, 2.00, .275), .020, sides=8), BRASS_LIT)
    p.brass(rod((2.09, 2.00, .275), (1.52, 2.00, .275), .020, sides=8), BRASS_LIT)
    for s in (-1, 1):
        for x in (2.09, 1.52):
            p.brass(ball((s * x, 2.00, .275), (.034, .034, .034), 5, 9))
        p.brass(rod((s * 2.02, 2.00, .06), (s * 2.02, 2.00, .275), .014, sides=6))
    # On the sill, one small green thing that likes the light.
    with p.on((1.30, .552, .27)):
        pot(p, (0, 0, 0), .085, .12, "#5FA59A")
        bush(p, (0, .10, 0), .12, .20, LEAVES, 7, 3)
    p.done(14000)


def love_seat():
    """A chair for two, never sat in by more than one. Its left cushion is a little flatter."""
    p = Piece("love_seat", None, 1.9)
    body, light = "#5B8DBE", "#7FACD6"
    p.paint(HONEY_DARK, rbox((0, .17, 0), (1.42, .09, .70), .03))
    for x in (-1, 1):
        for z in (-1, 1):
            p.turned(HONEY, [(0, 0), (.028, 0), (.045, .05), (.036, .14), (0, .14)], (x * .63, 0, z * .29), sides=10)
    p.put(body, puff((0, .30, .02), (.68, .10, .36), .35, lat=9, lon=20), "cloth", tint=soft)
    for s in (-1, 1):
        p.put(light, puff((s * .315, .415 - .012 * (s < 0), .05), (.315, .078 - .014 * (s < 0), .32), .45, lat=9, lon=18), "cloth", tint=soft)
        p.put(body, puff((s * .70, .36, .01), (.095, .19, .37), .5, lat=9, lon=14), "cloth", tint=soft)
        p.put(light, rod((s * .71, .53, -.33), (s * .71, .53, .37), .095, sides=14), "cloth", tint=soft)
        p.paint(HONEY, turn([(.070, 0), (.055, .014), (0, .020)], 14, FRONT, (s * .71, .53, .365)))
    tilt = turned(-.16, 0)
    p.put(body, puff((0, .50, -.31), (.74, .24, .10), .35, tilt, 9, 22), "cloth", tint=soft)
    for s in (-1, 1):
        p.put(light, puff((s * .315, .575, -.225), (.30, .19, .085), .5, tilt, 9, 16), "cloth", tint=soft)
        p.brass(ball((s * .315, .575, -.140), (.016, .016, .010), 4, 7), BRASS_LIT)
    p.put(light, rod((-.72, .70, -.355), (.72, .70, -.355), .075, sides=14), "cloth", tint=soft)
    p.put("#E3AE3C", puff((-.40, .57, -.05), (.16, .15, .065), .55, turned(-.42, 0) @ turned(.25, 2), 7, 12), "cloth", tint=soft)
    p.put("#F2E6CB", puff((.42, .58, -.05), (.16, .15, .065), .55, turned(-.42, 0) @ turned(-.2, 2), 7, 12), "cloth", tint=soft)
    # One blanket for two pairs of knees, over the back.
    u = np.linspace(-.24, .24, 9)
    prof = [(.33, -.452), (.45, -.450), (.58, -.452), (.70, -.446), (.768, -.410), (.795, -.355), (.778, -.295), (.715, -.232), (.64, -.180)]
    strips = 8
    g = np.stack([np.c_[u, np.full(9, y) + (.01 * np.sin(u * 22) if i in (0, 8) else 0), np.full(9, z)] for i, (y, z) in enumerate(prof)])
    for k in range(strips):
        p.put((QUILT[2], "#F2E6CB", QUILT[2], "#D98A68")[k % 4], cloth(g[k:k + 2], .016), "cloth")
    for x in np.linspace(-.22, .22, 9):
        p.put("#F2E6CB", rod((x, .335, -.452), (x + .005, .265, -.455), .009, sides=4), "cloth")
    p.done()


def kettle():
    """The stove is small, white and has been warm every morning. The kettle is the color of the sunrise."""
    p = Piece("kettle", {"steam": (.195, 1.145, .02)}, 1.6)
    p.paint(PALE, rbox((0, .44, 0), (.86, .74, .56), .05), "gloss")
    for x in (-1, 1):
        for z in (-1, 1):
            p.turned(BRASS, [(0, 0), (.035, 0), (.045, .05), (.035, .09), (0, .09)], (x * .34, 0, z * .20), sides=10)
    p.paint(HONEY_DARK, rbox((0, .825, 0), (.94, .05, .62), .02), "gloss")
    p.panel((-.17, .42, .278), .40, .42, PALE_LIT, .06, .022, .014)
    p.put("#FFB45E", plate(pill(.24, .16, .04, 4), 0, .014, .004, at=(-.17, .47, .292)), "glow")
    p.brass(sweep(path(pill(.25, .17, .045, 4), .306) + A([-.17, .47, 0]), .010, None, 5, Z))
    for k in range(3):
        p.brass(rod((-.23 + .06 * k, .40, .309), (-.23 + .06 * k, .54, .309), .006, sides=4))
    p.brass(rod((-.29, .29, .325), (-.05, .29, .325), .013, sides=7), BRASS_LIT)
    for x in (-.27, -.07):
        p.brass(rod((x, .29, .28), (x, .29, .325), .010, sides=5))
    for k in range(3):
        p.turned(BRASS_LIT, [(0, 0), (.036, 0), (.038, .014), (.028, .034), (0, .036)], (.26, .26 + .16 * k, .276), FRONT, 12, .003)
    p.brass(rod((-.43, .76, .32), (.43, .76, .32), .012, sides=6))  # and its towel
    for x in (-.41, .41):
        p.brass(rod((x, .76, .27), (x, .76, .32), .010, sides=5))
    p.put(INK, turn(crisp([(0, .845), (.17, .845), (.17, .862), (0, .866)], .004), 20, at=(-.02, 0, .02)), "satin")
    # The kettle itself.
    blue = "#4F8FCB"
    with p.on((-.02, .862, .02)):
        p.put(blue, turn(crisp([(0, 0), (.145, 0), (.165, .03), (.158, .10), (.120, .165), (.070, .190), (0, .195)], .010), 24), "gloss", tint=soft)
        p.put(PALE_LIT, hoop((0, .045, 0), .1655, .007, n=24, sides=5), "gloss")
        p.turned(BRASS_LIT, [(0, .19), (.075, .186), (.070, .200), (.030, .212), (.012, .216), (.012, .228), (.022, .240), (.014, .252), (0, .254)], sides=16, e=0)
        p.put(blue, sweep(smooth_path([(.13, .075, 0), (.185, .12, 0), (.205, .185, 0), (.235, .215, 0)], 4), .024, None, 9, Z), "gloss")
        p.brass(rod((.226, .206, 0), (.246, .226, 0), .024, .027, 10), BRASS_LIT)
        for s in (-1, 1):
            p.brass(rod((s * .115, .155, 0), (s * .125, .29, 0), .008, sides=5))
        p.paint(HONEY, sweep(smooth_path([(-.128, .28, 0), (-.08, .345, 0), (.08, .345, 0), (.128, .28, 0)], 5), .017, None, 8, Z))
    # Steam: three soft curls that grow as they go up.
    with p.on((.195, 1.133, .02), part="steam"):
        for k in range(3):
            t = np.linspace(0, 1, 9)
            line = np.c_[.02 + .035 * k + .055 * np.sin(t * 5 + k * 2) + .08 * t, .012 + (.36 - .05 * k) * t, .03 * (k - 1) * t + .02 * np.cos(t * 4 + k)]
            r_ = .044 * np.sin(pi * (t * .86 + .10)) + .006
            for i in range(8):
                p.put("#FFFFFF", rod(line[i], line[i + 1], r_[i], r_[i + 1], 7), "glass")
    g = np.stack([[(x, y, z) for x in np.linspace(.13, .37, 6)] for y, z in ((.60, .300), (.70, .302), (.772, .318), (.70, .338), (.50, .340))])
    p.put(LINEN, cloth(g, .012), "cloth", tint=soft)
    for y in (.53, .57):
        p.put("#4F7DB5", rbox((.25, y, .3475), (.236, .014, .004), .001), "cloth")
    p.done()


def cups():
    """Two cups on a small table. They do not match; she decided that was better."""
    p = Piece("cups", None, 1.1)
    p.turned(HONEY, [(0, 0), (.19, 0), (.20, .025), (.07, .06), (.035, .11), (.050, .25), (.030, .36), (.07, .44), (0, .44)], sides=16)
    p.paint(HONEY_LIT, turn(crisp([(0, .43), (.31, .43), (.325, .455), (.31, .48), (0, .48)], .005), 28), "gloss")
    p.put(PALE_LIT, turn([(.255, .481), (.255, .4865), (0, .4865)], 24), "cloth")
    p.put("#E3AE3C", hoop((0, .484, 0), .256, .006, n=28, sides=4), "cloth")
    for x, z, tone, band, turn_ in ((-.12, .045, "#FFFAEF", "#4F7DB5", 2.4), (.13, .075, "#F2C24E", "#FFFAEF", .6)):
        with p.on((x, .4865, z), turned(turn_)):
            p.put(tone, turn([(0, .008), (.050, .004), (.092, .020), (.094, .026), (.050, .014), (0, .014)], 18), "gloss")
            p.put(tone, turn([(.030, .010), (.036, .018), (.058, .050), (.064, .098), (.059, .100), (.052, .055), (.0, .025)], 18), "gloss", tint=soft)
            p.put(band, hoop((0, .076, 0), .0625, .005, n=18, sides=5), "gloss")
            p.put("#8A4B34", turn([(.058, .086), (0, .086)], 16), "gloss")
            p.put(tone, sweep(smooth_path([(.054, .082, 0), (.100, .078, 0), (.098, .040, 0), (.050, .038, 0)], 4), .0085, None, 7, Z), "gloss")
    with p.on((.0, .4865, -.13)):  # marmalade, of course
        p.put("#F08A2C", turn(crisp([(0, .002), (.050, .002), (.056, .012), (.056, .080), (.046, .092), (0, .092)], .004), 16), "gloss")
        p.put(OAT_, turn([(.0572, .024), (.0572, .066)], 16), "cloth")
        p.put(QUILT[2], turn([(.066, .078), (.060, .100), (.040, .110), (0, .112)], 16), "cloth")
        p.brass(rod((.045, .098, .02), (.135, .012, .06), .006, sides=5), BRASS_LIT)
    p.done()


OAT_ = "#F2E6CB"


def bed():
    """A bed for two, made this morning. The quilt at its foot has one stripe for every floor below."""
    p = Piece("bed", None, 2.4)
    w, long = 1.56, 2.0
    for s in (-1, 1):
        p.turned(HONEY, [(0, 0), (.045, 0), (.055, .05), (.045, .30), (.055, .62), (.045, .80), (.060, .84), (.045, .90), (0, .92)], (s * w / 2, 0, -long / 2), sides=12, e=0)
        p.brass(ball((s * w / 2, .955, -long / 2), (.055, .055, .055), 6, 10), BRASS_LIT)
        p.turned(HONEY, [(0, 0), (.045, 0), (.055, .05), (.045, .30), (.055, .46), (.040, .50), (0, .51)], (s * w / 2, 0, long / 2), sides=12, e=0)
        p.brass(ball((s * w / 2, .535, long / 2), (.045, .045, .045), 5, 9), BRASS_LIT)
        p.paint(HONEY, rbox((s * (w / 2 - .01), .27, 0), (.06, .20, long), .02))
    o = [(-w / 2, .30)] + [(x, .80 + .17 * cos(x / (w / 2) * pi / 2)) for x in np.linspace(-w / 2, w / 2, 13)] + [(w / 2, .30)]
    p.paint(HONEY_LIT, plate(o, -.030, .030, .012, at=(0, 0, -long / 2)))
    for k in range(5):
        x = -.56 + .28 * k
        p.paint(HONEY, plate(pill(.20, .30 + .06 * (2 - abs(k - 2)) / 2, .05, 3), .02, .042, .006, at=(x, .66, -long / 2)))
    p.paint(HONEY_LIT, rbox((0, .33, long / 2), (w - .04, .28, .05), .02))
    p.put(PALE_LIT, puff((0, .40, .0), (w / 2 - .035, .115, long / 2 - .045), .22, lat=9, lon=24), "cloth", tint=soft)
    for s in (-1, 1):
        p.put("#FFFFFF", puff((s * .365, .575, -.70), (.325, .088, .215), .5, turned(-.24, 0) @ turned(s * -.03), 9, 18), "cloth", tint=soft)
        p.put(("#E3AE3C", "#4F7DB5")[s > 0], puff((s * .36, .640, -.555), (.205, .070, .135), .5, turned(-.50, 0), 7, 14), "cloth", tint=soft)

    def over(z0, z1, rise_, hang, n=5):
        x = w / 2 - .02
        prof = [(-x - .055, hang), (-x - .060, .40), (-x - .015, .515), (-x * .75, .535), (0, .545), (x * .75, .535), (x + .015, .515), (x + .060, .40), (x + .055, hang)]
        prof = smooth_path(np.c_[A(prof), np.zeros(len(prof))], 2)
        out = A([.0, 1.0])
        rows = []
        for i, z in enumerate(np.linspace(z0, z1, n)):
            wave = .006 * np.sin(np.arange(len(prof)) * 1.7 + i * 1.3)
            rows.append(np.c_[prof[:, 0] * (1 + rise_), prof[:, 1] + rise_ + wave * (prof[:, 1] < .5), np.full(len(prof), z)])
        return np.stack(rows)
    p.put("#FBF3E2", cloth(over(-.42, .94, .004, .17, 9)[::-1], .030), "cloth", tint=lambda q, n: 1 + .035 * np.sin(q[:, 0] * 17) * np.sin(q[:, 2] * 15))
    p.put("#BFD6EA", cloth(over(-.47, -.27, .022, .20, 4)[::-1], .022), "cloth")
    for k in range(5):
        z = .20 + .125 * k
        p.put(QUILT[k], cloth(over(z, z + .126, .028, .14, 3)[::-1], .022), "cloth", tint=lambda q, n: 1 + .05 * noise(q, 12))
    p.done()


def lamp():
    """The lamp by the chair. It has oil, a wick and a match beside it, and has never been lit."""
    p = Piece("lamp", {"shade": (0, 0, 0), "bulb": (0, 0, 0)}, 1.8)
    p.turned(BRASS, [(0, 0), (.17, 0), (.18, .02), (.16, .04), (.05, .07), (.025, .12), (0, .12)], sides=22)
    p.brass(rod((0, .10, 0), (0, 1.28, 0), .017, sides=9), BRASS_LIT)
    for y in (.52, .92):
        p.turned(BRASS, [(.017, -.03), (.034, -.012), (.034, .012), (.017, .03)], (0, y, 0), sides=12, e=0)
    p.turned(BRASS, [(0, 1.18), (.04, 1.19), (.075, 1.22), (.075, 1.235), (.03, 1.25), (0, 1.25)], sides=14, e=0)
    p.brass(rod((.05, 1.215, 0), (.05, 1.02, .0), .003, sides=4))
    p.brass(ball((.05, 1.01, 0), (.013, .018, .013), 5, 7), BRASS_LIT)
    with p.on(part="bulb"):
        p.put("#FFE9C0", turn([(.022, 1.245), (.045, 1.28), (.050, 1.32), (.030, 1.37), (0, 1.385)], 12), "glow")
    with p.on(part="shade"):
        k = 24
        a = np.arange(k) * 2 * pi / k
        rows = [np.c_[(r + .006 * (np.arange(k) % 2)) * np.cos(a), np.full(k, y), (r + .006 * (np.arange(k) % 2)) * np.sin(a)] for r, y in ((.215, 1.235), (.225, 1.24), (.150, 1.53), (.140, 1.535), (.140, 1.52), (.215, 1.235))]
        pos, nor, idx = sheet(np.stack(rows), True)
        p.put("#F6E7C8", (pos, nor, idx), "cloth")
    p.brass(hoop((0, 1.24, 0), .224, .007, n=28, sides=5), BRASS_LIT)
    p.brass(hoop((0, 1.53, 0), .147, .006, n=22, sides=5), BRASS_LIT)
    for i in range(3):
        t = i * 2 * pi / 3
        p.brass(rod((0, 1.50, 0), (.147 * cos(t), 1.525, .147 * sin(t)), .005, sides=4))
    p.brass(rod((0, 1.23, 0), (0, 1.58, 0), .007, sides=5))
    p.brass(ball((0, 1.59, 0), (.018, .022, .018), 5, 8), BRASS_LIT)
    p.done()


def top():
    """What else makes the room a home: a warm rug, two hooks, two pairs of slippers, books, and something green."""
    p = Piece("top", None, 2.4)
    rug(p, (-4.45, -1.55), (1.62, 1.22), [(.24, "#E3AE3C"), (.36, PALE_LIT), (.62, "#D98A68"), (.72, PALE_LIT), (1.0, "#C4704E")], 40, .02)
    mat(p, (4.0, .95), (2.6, 1.15), ["#7FA6CC", PALE_LIT, "#E3AE3C"])
    # A bedside chest, with a book kept open face down.
    with p.on((5.55, 0, -1.72)):
        p.paint(HONEY, rbox((0, .27, 0), (.62, .46, .46), .03))
        p.paint(HONEY_LIT, rbox((0, .515, 0), (.70, .05, .54), .02), "gloss")
        for x in (-1, 1):
            p.paint(HONEY_DARK, rbox((x * .24, .03, 0), (.07, .06, .36), .012))
        for y in (.17, .37):
            p.panel((0, y, .228), .50, .16, HONEY_LIT, .03, .016, .008, n=2)
            p.brass(ball((0, y, .250), (.024, .024, .020), 5, 8), BRASS_LIT)
        for k, (c, t) in enumerate((("#B5523A", .1), ("#4F7DB5", -.12), ("#6FAE45", .22))):
            p.put(c, rbox((-.10, .560 + .042 * k, .0), (.27 - .02 * k, .040, .20), .006, turned(t)), "satin")
            p.put(WHITE, rbox((-.097, .560 + .042 * k, .006), (.262 - .02 * k, .028, .20), .003, turned(t)), "cloth")
    # Books, low, under the west wall; a globe of Mars on them.
    with p.on((-6.82, 0, 2.95), WEST):
        p.paint(HONEY, rbox((0, .42, -.13), (1.7, .84, .03), .008))
        for x in (-.85, 0, .85):
            p.paint(HONEY, rbox((x, .42, 0), (.05, .84, .30), .012))
        for y in (.05, .43, .82):
            p.paint(HONEY_LIT, rbox((0, y, 0), (1.76, .045, .32), .012))
        rng = np.random.default_rng(6)
        for y in (.072, .452):
            for bay in (-.82, .035):
                x = bay
                while x < bay + .70:
                    w = rng.uniform(.060, .100)
                    h = rng.uniform(.22, .31)
                    p.put(("#B5523A", "#4F7DB5", "#E3AE3C", "#6FAE45", "#8A66B5", "#F2E6CB", "#5FA59A")[rng.integers(7)], cut(rbox((x + w / 2, y + h / 2, .01), (w - .004, h, .21), .008), (-9, y, -9), (9, 9, 9)), "satin")
                    x += w
        with p.on((.45, .842, 0)):
            p.turned(BRASS, [(0, 0), (.08, 0), (.08, .012), (.02, .03), (.012, .06), (0, .06)], sides=14)
            p.put("#C4643C", ball((0, .175, 0), (.115, .115, .115), 8, 13), "gloss", tint=lambda q, n: 1 + .22 * noise(q, 14))
            p.brass(hoop((0, .175, 0), .125, .006, turned(.4, 2) @ FRONT, 24, 5), BRASS_LIT)
        with p.on((-.40, .842, 0)):
            pot(p, (0, 0, 0), .10, .14, "#4F7DB5")
            bush(p, (0, .115, 0), .14, .22, LEAVES, 8, 7)
    # Two hooks by the stove: her coat on one. The other has always been free.
    with p.on((-4.75, 1.55, -4)):
        p.paint(HONEY, rbox((0, 0, .022), (.96, .16, .044), .02), "gloss")
        for s in (-1, 1):
            p.brass(pipe([(s * .28, .02, .04), (s * .28, .0, .11), (s * .28, .05, .15)], .013, 4, 7, X), BRASS_LIT)
            p.brass(ball((s * .28, .055, .152), (.024, .024, .024), 5, 8), BRASS_LIT)
        rows = []
        for y, w, z in ((.03, .06, .11), (-.04, .17, .12), (-.12, .27, .13), (-.40, .29, .15), (-.75, .34, .16)):
            u = np.linspace(-.5, .5, 15)
            rows.append(np.c_[-.28 + w * u * 1.2, np.full(15, y), .05 + (z - .02) * np.cos(u * pi)**.6 + .012 * np.sin(u * 22) * (y < -.2)])
        p.put("#E3AE3C", cloth(np.stack(rows), .02), "cloth", tint=soft)
        p.put("#C98A2C", hoop((-.28, -.03, .12), .075, .024, turned(.3, 0), 14, 6), "cloth")
        for k in range(3):
            p.brass(ball((-.28, -.22 - .13 * k, .185), (.016, .016, .010), 4, 7), BRASS_LIT)
    # Slippers: two pairs, side by side, toes out.
    for x, tone in ((3.18, "#B5523A"), (3.18, "#4F7DB5")):
        for s in (-1, 1):
            z = (.42 if tone == "#B5523A" else .84) + s * .075
            with p.on((x - .52, .0, z), turned(-pi / 2)):
                p.put(HONEY_DARK, puff((0, .016, 0), (.050, .016, .125), .7, lat=5, lon=10), "cloth")
                p.put(tone, puff((0, .042, .045), (.052, .038, .080), .75, lat=6, lon=10), "cloth", tint=soft)
                p.put(PALE_LIT, puff((0, .036, -.050), (.042, .014, .060), .8, lat=5, lon=9), "cloth")
    p.done()


MAKERS = {"sunrise_window": sunrise_window, "love_seat": love_seat, "kettle": kettle, "cups": cups, "bed": bed, "lamp": lamp, "top": top}

if __name__ == "__main__":
    faults = 0
    for name in [a for a in sys.argv[1:] if a in MAKERS] or MAKERS:
        try:
            MAKERS[name]()
        except AssertionError as fault:
            print("FAULT", name, str(fault)[:200])
            faults += 1
    sys.exit(1 if faults else 0)
