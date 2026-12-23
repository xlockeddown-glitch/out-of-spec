"""The slowest elevator's five floors: what stands on each, and the odds and ends that make it somebody's home.
Written to assets/voxels_cute/elevator_<id>.glb. Run: python tools/voxgen/prop541b_floors.py [id ...]
A floor's own piece ("f1") lies round the room's middle and leaves the wall free for prop541a's shared pieces."""
from prop541b_kit import *


# --- The allotment ------------------------------------------------------------------------

def tray(p, c, wide, deep, high, kind, seed):
    """A wooden tray of soil with a row of young plants."""
    rng = np.random.default_rng(seed)
    with p.on(c):
        p.paint("#C98A55", rbox((0, high * .44, 0), (wide, high * .88, deep), .012))
        w, d = wide / 2 - .018, deep / 2 - .018
        p.paint("#DDA36C", sweep([(-w, high * .9, -d), (w, high * .9, -d), (w, high * .9, d), (-w, high * .9, d), (-w, high * .9, -d)], .022, None, 5, Y))
        p.put(SOIL, rbox((0, high * .42, 0), (wide - .05, high * .94, deep - .05), .02), "cloth", tint=lambda q, n: 1 + .16 * noise(q, 22))
        many = 3
        for i in range(many):
            x = (i + .5) / many * (wide - .12) - (wide - .12) / 2
            at = (x, high * .78, rng.uniform(-.015, .015))
            turn_ = rng.uniform(0, 6)
            if kind == 0:
                rosette(p, at, .200, ["#8FC957", "#A5D867", "#78B94A"], ((6, .45), (2, 1.05)), .78, .34, turn_)
            elif kind == 1:
                rosette(p, at, .245, ["#4F9240", "#5FA548"], ((5, .95), (2, 1.35)), .42, .4, turn_)
            elif kind == 2:
                rosette(p, at, .195, ["#B34A5E", "#C95F6C", "#8FC957"], ((6, .5), (2, 1.1)), .74, .34, turn_)
            else:
                rosette(p, at, .220, ["#6FAE45", "#8FC957"], ((5, .75), (2, 1.3)), .50, .4, turn_)
                p.put("#F0583C", ball((x + .06, high * .78 + .075, .07), (.045, .042, .045), 5, 8), "gloss")
        x = wide / 2 - .10
        p.put(WHITE, plate(pill(.075, .10, .012, 2), 0, .012, .003, at=(x, high + .07, deep / 2 - .045)), "satin")
        p.put("#C98A55", rod((x, high * .4, deep / 2 - .043), (x, high + .06, deep / 2 - .043), .008, sides=5), "cloth")


def seed_trays():
    """Two steps of seed trays under a rail of five warm lamps."""
    p = Piece("seed_trays", {"lamps": (0, 0, 0)}, 2.6)
    for x in (-1.62, 0, 1.62):
        for z, h in ((.62, .46), (-.02, .72), (-.62, .72)):
            p.paint("#A8683F", rbox((x, h / 2, z), (.09, h, .09), .015))
        p.paint("#8E5533", rbox((x, .20, 0), (.07, .07, 1.30), .012))
    p.paint("#B87746", rbox((0, .47, .35), (3.54, .055, .66), .014))
    p.paint("#B87746", rbox((0, .73, -.33), (3.54, .055, .68), .014))
    p.paint("#A8683F", rbox((0, .60, .0), (3.40, .24, .035), .01))
    for i, kind in enumerate((0, 2, 0)):
        tray(p, ((i - 1) * 1.17, .49, .36), 1.13, .52, .13, kind, i)
    for i, kind in enumerate((1, 3, 1)):
        tray(p, ((i - 1) * 1.17, .75, -.35), 1.13, .52, .13, kind, i + 5)
    # The rail, and its lamps.
    for s in (-1, 1):
        p.brass(pipe([(s * 1.70, .02, -.62), (s * 1.70, 1.90, -.62), (s * 1.62, 2.08, -.45), (s * 1.45, 2.12, -.14)], .032, 3, 6, Z))
        p.turned(BRASS, [(0, 0), (.085, 0), (.085, .02), (.04, .05), (.033, .07)], (s * 1.70, 0, -.62), sides=12)
    p.brass(rod((-1.52, 2.12, -.13), (1.52, 2.12, -.13), .030, sides=9))
    for x in (-1.24, -.62, 0, .62, 1.24):
        p.brass(rod((x, 1.90, -.13), (x, 2.12, -.13), .012, sides=6), BRASS_LIT)
        p.turned("#4F9A54", [(.045, .15), (.075, .13), (.20, .02), (.215, 0), (.195, .005), (.06, .11), (0, .12)], (x, 1.78, -.13), sides=16, e=0)
        p.turned(BRASS, [(0, .12), (.05, .13), (.05, .16), (0, .19)], (x, 1.78, -.13), sides=8, e=0)
        p.put(GLOW, ball((x, 1.80, -.13), (.115, .115, .115), 6, 10), "glow", "lamps")
    # What waits underneath.
    pot(p, (-.75, 0, .30), .16, .24, CLAY, False, 10)
    p.put("#CDA877", puff((1.18, .15, .22), (.24, .16, .16), .55, turned(.3)), "cloth", tint=soft)
    p.done()


def watering_can():
    """The allotment's one big green can, its brass rose worn bright."""
    p = Piece("watering_can", None, 1.0)
    green = "#4F9A54"
    p.put(green, turn(crisp([(0, .0), (.15, 0), (.165, .02), (.165, .30), (.150, .33), (.11, .335), (.11, .315), (0, .31)], .006), 24, at=(-.06, 0, 0)), "gloss", tint=soft)
    for y in (.045, .285):
        p.brass(hoop((-.06, y, 0), .166, .010, n=24, sides=5))
    p.put("#6FAEB8", turn([(.112, .322), (0, .322)], 18, at=(-.06, 0, 0)), "gloss")
    p.put(green, pipe([(.06, .10, 0), (.17, .15, 0), (.24, .28, 0), (.30, .38, 0)], .028, 4, 10, Z), "gloss", tint=soft)
    way = turned(-.75, 2)
    p.turned(BRASS, [(0, 0), (.03, 0), (.036, .03), (.075, .085), (.078, .10), (.06, .112), (0, .118)], (.285, .355, 0), way, 18, .003)
    for k in range(9):
        a, r = k * 2 * pi / 8, .042 * (k < 8)
        p.put(INK, ball(A([.285, .355, 0]) + way @ A([r * cos(a), .113, r * sin(a)]), (.006,) * 3, 3, 5), "satin")
    p.brass(pipe([(-.20, .27, 0), (-.30, .34, 0), (-.25, .47, 0), (-.08, .49, 0), (.05, .42, 0), (.045, .315, 0)], .016, 5, 8, Z), BRASS_LIT)
    p.brass(pipe([(.09, .27, 0), (.16, .27, 0), (.215, .235, 0)], .009, 3, 6, Z))
    for z in (-1, 1):  # a daisy on each side
        with p.on((-.06, .17, z * .163), turned(0 if z > 0 else pi)):
            for k in range(7):
                a = k * 2 * pi / 7
                p.put(WHITE, ball((.034 * cos(a), .034 * sin(a), .004), (.020, .020, .008), 4, 7), "satin")
            p.put("#F2B53A", ball((0, 0, .008), (.020, .020, .010), 4, 8), "satin")
    p.done()


def bean_wall():
    """Climbing beans up the wall: the tallest green in the house."""
    p = Piece("bean_wall", None, 2.6)
    rng = np.random.default_rng(3)
    for s in (-1, 1):
        p.paint("#B87746", rbox((0, .21, s * .20), (2.36, .40, .05), .014))
        p.paint("#A8683F", rbox((s * 1.17, .22, 0), (.06, .44, .46), .014))
    p.paint("#8E5533", rbox((0, .06, .215), (2.40, .10, .05), .012))
    p.put(SOIL, rbox((0, .24, 0), (2.30, .28, .37), .03), "cloth", tint=lambda q, n: 1 + .16 * noise(q, 20))
    for k in range(7):
        x = -1.05 + .35 * k
        p.put("#D9B077", rod((x, .30, -.09), (x + .03 * (-1)**k, 2.36, -.13), .017, sides=6), "cloth")
    for y in (.95, 1.60, 2.22):
        p.put("#D9B077", rod((-1.13, y, -.115), (1.13, y, -.115), .015, sides=6), "cloth")
    for k in range(7):
        x = -1.05 + .35 * k
        top = (2.30, 2.44, 2.20, 2.46, 2.26, 2.40, 2.14)[k]
        t = np.linspace(0, 1, 13)
        vine = np.c_[x + .055 * np.sin(t * 15 + k), .34 + (top - .36) * t, -.095 + .045 * np.cos(t * 15 + k)]
        p.put("#5E9A3C", sweep(vine, .012, None, 4, Z), "satin")
        for i in range(12):
            y = .46 + (top - .52) * i / 11
            side = (-1)**i
            root = (x + .05 * np.sin((y - .34) / (top - .36) * 15 + k), y, -.06)
            way = (side * rng.uniform(.55, 1.0), rng.uniform(-.45, .25), rng.uniform(.55, 1.0))
            p.put(LEAVES[rng.integers(4)], leaf(root, way, rng.uniform(.22, .30), rng.uniform(.18, .23), .22, 5, 7), "satin", tint=grown, vary=.05)
        for y in rng.uniform(.8, top - .2, 2):
            root = A([x + rng.uniform(-.08, .08), y, .03])
            p.put("#D8E08A", sweep([root + [0, .05, -.06], root, root + [.012, -.10, .015], root + [.03, -.19, .01]], .016, .013, 5, Z), "gloss")
        y = rng.uniform(1.0, top - .25)
        for d in ((0, 0), (.045, .03), (-.03, .045)):
            p.put("#F2604A", ball((x + .12 + d[0], y + d[1], .075), (.036, .030, .026), 4, 7), "satin")
        p.put("#5E9A3C", rod((x + .02, y + .02, -.09), (x + .12, y + .02, .06), .010, sides=4), "satin")
    p.done()


def planter():
    """A raised bed: cabbages, carrots, and a scarecrow's worth of labels."""
    p = Piece("planter", None, 2.4)
    rng = np.random.default_rng(8)
    for s in (-1, 1):
        for y in (.14, .38):
            p.paint("#C98A55" if y > .2 else "#B87746", rbox((0, y, s * .56), (3.0, .235, .06), .02))
            p.paint("#B87746", rbox((s * 1.47, y, 0), (.06, .235, 1.10), .02))
        for x in (-1.47, 0, 1.47):
            p.paint("#8E5533", rbox((x, .27, s * .575), (.12, .54, .10), .02))
    p.put(SOIL, rbox((0, .28, 0), (2.92, .42, 1.10), .04), "cloth", tint=lambda q, n: 1 + .15 * noise(q, 14))
    for i, x in enumerate((-1.12, -.50, .10)):
        for z in (-.27, .27):
            c = (x + .05 * (z > 0), .47, z)
            tone = ["#9CCB62", "#86BD52", "#B2D67C"] if (i + (z > 0)) % 2 else ["#6DB08C", "#83C29D", "#A3D6B2"]
            rosette(p, c, .30, tone, ((7, .30), (5, .85)), .86, .26, rng.uniform(0, 6))
            p.put(tone[2], ball((c[0], .60, z), (.125, .115, .125), 6, 10), "satin", tint=grown)
    for x in (.62, .92, 1.22):
        for z in (-.36, 0, .36):
            p.put("#F08A3C", ball((x, .485, z), (.052, .045, .052), 5, 8), "satin")
            for k in range(5):
                p.put(LEAVES[k % 4], leaf((x, .50, z), aim(k * 1.26 + x * 9, 1.0 + .12 * (k % 2)), .24, .06, .7, 4, 5), "satin", tint=grown)
    for x, color in ((-1.36, "#F2604A"), (.36, "#F2B53A")):
        p.put("#C98A55", rod((x, .30, .46), (x, .76, .46), .014, sides=6), "cloth")
        p.put(WHITE, plate(pill(.17, .13, .02, 3), 0, .018, .005, turned(-.25, 0), (x, .76, .462)), "satin")
        p.put(color, ball((x, .76, .482), (.036, .036, .010), 4, 8), "satin")
    p.done()


def wall_lamp():
    """A warm globe on the wall."""
    p = Piece("wall_lamp", None, 1.2)
    p.lamp((0, 0, 0), 1.35)
    p.done()


def shelf(p, at, wide, rot, color=WOOD, deep=.26):
    """A board on two brass brackets; its things are put on the bench this returns."""
    with p.on(at, rot):
        p.paint(color, rbox((0, 0, deep / 2), (wide, .045, deep), .012))
        for s in (-1, 1):
            p.brass(pipe([(s * wide * .36, -.02, deep * .85), (s * wide * .36, -.06, deep * .4), (s * wide * .36, -.20, .012)], .014, 3, 6, X))


def f1():
    """The allotment's odds and ends: a runner of straw, pots on a shelf, the hose, a barrow of soil."""
    p = Piece("f1", None, 2.4)
    rug(p, (.2, 3.0), (1.9, .85), [(.40, "#E9D9A6"), (.58, "#6FAE45"), (.86, "#E9D9A6"), (1.0, "#4F9240")], 40)
    shelf(p, (-7, 1.12, -1.35), 2.1, WEST)
    with p.on((-7, 1.143, -1.35), WEST):
        for i, x in enumerate((-.84, -.42, .0, .42, .84)):
            pot(p, (x, 0, .13), .105, .16, (CLAY, "#5FA59A", "#E9B04C")[i % 3])
            bush(p, (x, .13, .13), .15, .27, (LEAVES, ["#6DB08C", "#83C29D"], ["#8FC957", "#B4DC72"])[i % 3], 7, i)
    # A hose on its hook, by the stairs.
    with p.on((-7, 1.05, 3.05), WEST):
        p.brass(rod((0, .14, .0), (0, .14, .20), .024, sides=8))
        p.brass(ball((0, .14, .20), (.045, .045, .03), 5, 9))
        for k in range(4):
            p.put("#F2B53A", hoop((0, -.09 - .012 * k, .045 + .038 * k), .235 + .010 * (k % 2), .024, FRONT, 18, 5), "gloss")
        p.put("#F2B53A", pipe([(.23, -.06, .16), (.25, -.35, .18), (.18, -.62, .16), (.22, -.80, .15)], .024, 4, 6, Z), "gloss")
        p.brass(rod((.22, -.78, .15), (.235, -.96, .15), .030, .018, 8))
    # Soil, and a stack of empty pots, out of the way in the corner.
    with p.on((6.35, 0, -1.2)):
        for x, z, y, t in ((0, .1, .16, .2), (.02, -.45, .16, -.3), (.0, -.16, .43, .5)):
            p.put("#D9BF92", puff((x, y, z), (.36, .17, .25), .5, turned(t), 7, 14), "cloth", tint=soft)
            p.put("#6FAE45", puff((x, y + .10, z), (.13, .085, .13), .6, turned(t), 5, 10), "cloth")
    with p.on((6.45, 0, 3.4)):
        for x, z, n in ((0, 0, 3), (-.36, .12, 2), (-.08, -.36, 1)):
            for k in range(n):
                pot(p, (x, .075 * k, z), .155, .21, (CLAY, "#D98A5C")[k % 2], k == n - 1)
    bush(p, (6.45, .32, 3.4), .22, .40, LEAVES, 9, 4)
    p.done()


# --- The Summit Hotel ---------------------------------------------------------------------

DESK_WOOD, MOSS, OAT = "#7A3B2C", "#7F9A62", "#F2E6CB"


def front_desk():
    """A bowed counter with plum panels, a brass rail, and everything a hotel needs but guests."""
    p = Piece("front_desk", None, 2.4)
    r, half, mid = 2.3, .86, (0, -1.72)

    def at(a, out, y):
        return A([(r + out) * sin(a), y, mid[1] + (r + out) * cos(a)])
    p.paint(DESK_WOOD, bowed(r, [(-.42, .04), (0, .04), (0, .98), (-.42, .98)], half, 20, mid))
    p.paint("#5E2B22", bowed(r, [(-.40, 0), (.045, 0), (.045, .13), (-.40, .13)], half + .008, 20, mid))
    p.paint("#5E2B22", bowed(r, [(-.40, .87), (.045, .87), (.045, .96), (-.40, .96)], half + .008, 20, mid))
    p.paint("#A5543A", bowed(r, [(-.50, .975), (.12, .975), (.14, 1.00), (.12, 1.045), (-.50, 1.045)], half + .03, 24, mid), "gloss")
    many = 7
    for k in range(many):
        a = (k - (many - 1) / 2) * 2 * half / many
        with p.on(at(a, 0, .50), turned(a)):
            p.panel((0, 0, .004), .43, .56, PLUM, .07, .030, .014, "satin", .010, 3)
    for k in range(many + 1):
        a = (k - many / 2) * 2 * (half - .015) / many
        p.brass(rod(at(a, .02, .30), at(a, .115, .30), .016, sides=6))
        p.brass(ball(at(a, .115, .30), (.030, .030, .030), 4, 8), BRASS_LIT)
    p.brass(sweep([at(a, .115, .30) for a in np.linspace(-half, half, 26)], .024, None, 8, Y), BRASS_LIT)
    # On top: a bell, a lamp, a cloth with tassels, a trailing plant. The book lies at its marker.
    with p.on(at(.10, -.18, 1.043)):
        p.paint(INK, turn(crisp([(0, 0), (.105, 0), (.105, .025), (.085, .035), (0, .035)], .004), 18), "gloss")
        p.turned(BRASS_LIT, [(.085, .035), (.088, .055), (.070, .095), (.035, .118), (.014, .121), (.014, .140), (.026, .150), (.020, .165), (0, .169)], sides=18, e=0)
    with p.on(at(-.62, -.20, 1.043)):
        p.paint("#7FA08C", turn(crisp([(0, 0), (.13, 0), (.13, .03), (.10, .05), (.045, .075), (.040, .12)], .005), 18), "gloss")
        p.brass(rod((0, .10, 0), (0, .17, 0), .022, sides=8))
        p.put(GLOW, turn([(.05, .15), (.13, .18), (.165, .24), (.15, .31), (.07, .355), (0, .36)], 18), "glow")
        p.brass(hoop((0, .24, 0), .166, .009, n=20, sides=4))
        p.turned(BRASS, [(0, .355), (.05, .355), (.035, .385), (.012, .40), (0, .41)], sides=10, e=0)
    a = -.36
    with p.on(at(a, 0, 0), turned(a)):
        g = np.stack([[(x, y, z) for x in np.linspace(-.19, .19, 7)] for y, z in ((1.052, -.30), (1.053, -.05), (1.052, .10), (1.035, .160), (.96, .166), (.86, .166))])
        g[-1, :, 1] -= .12 * (1 - np.abs(np.linspace(-1, 1, 7)))
        p.put(OAT, cloth(g, .012), "cloth", tint=soft)
        for x, y in ((-.19, .86), (0, .74), (.19, .86)):
            p.put(MOSS, ball((x, y, .166), (.022, .022, .022), 4, 7), "cloth")
            p.put(MOSS, turn([(.012, .012), (.026, -.06), (0, -.06)][::-1], 7, at=(x, y - .02, .166)), "cloth")
    a = .72
    c = at(a, -.20, 1.043)
    pot(p, c, .13, .17, "#C9A24A")
    bush(p, c + [0, .14, 0], .16, .24, ["#9DB47A", "#7F9A62", "#B9CB93"], 9, 2)
    for k in range(3):  # trailing over the edge
        q = a + .035 * (k - 1) * 1.8
        line = smooth_path([at(q, -.15, 1.20), at(q, .10, 1.17), at(q, .17, 1.00), at(q, .165, .74 - .12 * (k == 1))], 4)
        p.put("#7F9A62", sweep(line, .007, None, 4, X), "satin")
        for i, s in enumerate(line[2::2]):
            p.put(("#9DB47A", "#B9CB93")[i % 2], ball(s + A([.022 * (-1)**i, 0, .012]), (.032, .028, .018), 4, 7), "satin")
    p.done(14000)


def mesa(p, x, top, wide, low, z, tones, lean=.28, bands=4, seed=0):
    """A stepped rock tower for a view, `wide` at its top and wider below; its bands lie one before the other."""
    rng = np.random.default_rng(seed)
    y, w = top, wide
    ys = np.linspace(top, low, bands + 1)
    for k in range(bands):
        nxt = w + lean * (ys[k] - ys[k + 1]) * 2
        off = rng.uniform(-.02, .02) * wide
        pts = [(x - w / 2 + off, ys[k]), (x + w / 2 + off, ys[k]), (x + nxt / 2, ys[k + 1] - .02), (x - nxt / 2, ys[k + 1] - .02)]
        p.put(tones[k % len(tones)], cutout(pts, z + .0025 * k), "glow")
        # The sunny side.
        s = w * .30
        p.put(mix(tones[k % len(tones)], "#FFF0D0", .34), cutout([(x + w / 2 - s + off, ys[k]), (x + w / 2 + off, ys[k]), (x + nxt / 2, ys[k + 1] - .01), (x + nxt / 2 - s * 1.2, ys[k + 1] - .01)], z + .0025 * k + .0012), "glow")
        w = nxt * 1.05


def clipped(points, half, spring, rise, low):
    """Keeps a view inside its window's opening."""
    p = A(points, float).copy()
    p[:, 0] = p[:, 0].clip(-half, half)
    lim = spring + rise * np.sqrt((1 - (p[:, 0] / half)**2).clip(0))
    p[:, 1] = np.minimum(p[:, 1].clip(low), lim)
    return p


def window_frame(p, half, spring, rise, sill, color, posts, deep=.17, fat=.085, trim=True, bar=None):
    """The round-topped frame and its bars, standing in front of the wall at z -d."""
    line = path(brow(half + fat * .8, spring, rise + fat * .8, 24, sill), deep / 2)
    p.paint(color, sweep(line, fat, deep * .62, 9, Z), "gloss")
    if trim:
        p.brass(sweep(path(brow(half + .01, spring, rise + .01, 24, sill), deep * .97), .020, None, 5, Z))
    for x in posts:
        top = spring + rise * sqrt(1 - (x / half)**2)
        p.brass(rod((x, sill, deep * .72), (x, top + .03, deep * .72), .024, sides=6)) if bar is None else p.paint(bar, rbox((x, (sill + top) / 2, deep * .70), (.05, top - sill + .05, .05), .012))


def hotel_window():
    """The summit view: a real window, 2.6 km up, that looks down. The awning keeps off the sky, and the question."""
    p = Piece("hotel_window", {"view": (0, 0, 0)}, 2.6)
    half, spring, rise, sill, back = 1.92, 1.62, .64, .42, -.42
    with p.on((0, 0, back)):
        with p.on(part="view"):
            tall = spring + rise
            # From the far rim down to the hazy floor, then the near ledges.
            rows = [(tall + .02, "#A9604F"), (1.86, "#BC7258"), (1.62, "#CF8A66"), (1.40, "#DEA279"), (1.18, "#E8B78C"), (.98, "#D99A72"), (.40, "#B8694F")]
            for (hi, c0), (lo, c1) in zip(rows, rows[1:]):
                xs = np.linspace(-half, half, 21)
                g = np.stack([clipped(np.c_[xs, np.full(21, y)], half, spring, rise, sill) for y in (hi, (hi + lo) / 2, lo)])
                g = np.concatenate([g, np.full((3, 21, 1), .020)], 2)
                a, b = rgb(c0), rgb(c1)
                pos, nor, idx = sheet(g, False)
                nor = np.tile(Z, (len(pos), 1)).astype(float)
                p.put(c0, (pos, nor, idx), "glow", tint=lambda q, n, a=a, b=b, hi=hi, lo=lo: a + (b - a) * ((hi - q[:, 1]) / (hi - lo)).clip(0, 1)[:, None])
            far = ["#A5647A", "#B9777F", "#94566F", "#C48A86"]
            midt = ["#C96F55", "#E0A07E", "#B65F4C", "#D98A68"]
            near = ["#A8472F", "#D98B5C", "#8E3A2C", "#C2663F"]
            for x, top, w, s in ((-1.45, 1.50, .34, 1), (-.72, 1.40, .24, 2), (.10, 1.47, .40, 3), (.92, 1.38, .22, 4), (1.52, 1.52, .30, 5)):
                mesa(p, x, top, w, 1.08, .024, far, .15, 3, s)
            for x, top, w, s in ((-1.18, 1.24, .30, 6), (.48, 1.18, .30, 7), (1.36, 1.22, .22, 8)):
                mesa(p, x, top, w, .74, .040, midt, .17, 4, s)
            # The road by which anybody ever came here: a thread, very far down.
            thread = smooth_path([(-.62, 1.10, .036), (-.30, 1.02, .037), (-.44, .93, .038), (-.05, .85, .039), (-.22, .74, .040), (.10, .60, .041), (-.02, .42, .042)], 5)
            side = np.linspace(.006, .034, len(thread))[:, None] * X
            g = np.stack([thread - side, thread + side], 1)
            pos, nor, idx = sheet(g, False)
            p.put("#FFF1DC", (pos, np.tile(Z, (len(pos), 1)).astype(float), idx), "glow")
            for x, top, w, s in ((-1.55, .92, .34, 9), (.98, .86, .36, 10), (1.72, .98, .14, 12)):
                mesa(p, x, top, w, .40, .058, near, .08, 4, s)
            # Small clouds, below.
            for x, y, w in ((-.92, .985, .20), (-.78, .955, .15), (.30, .93, .17), (.42, .90, .12), (1.18, 1.02, .15)):
                p.put("#FFF7EC", cutout([(x + w * cos(t), y + w * .22 * sin(t)) for t in np.linspace(0, 2 * pi, 13)[:-1]], .074), "glow")
        # The view is flat; its frame is not.
        p.paint(PLUM_DARK, rbox((0, .21, .13), (4.10, .42, .26), .03))
        for k in range(5):
            p.panel((-1.60 + .80 * k, .215, .258), .66, .26, PLUM, .05, .014, .011, n=3)
        p.paint(DESK_WOOD, rbox((0, .435, .19), (4.24, .07, .38), .025), "gloss")
        window_frame(p, half, spring, rise, sill, PLUM, (-1.15, -.39, .39, 1.15), .16)
        for s in (-1, 1):
            for y in (.70, 1.05, 1.40):
                p.rivet((s * (half + .068), y, .130), .020)
        # The awning, five stripes of moss to four of oat, its hem scalloped, a patch on one.
        many, wide = 13, 4.24
        for k in range(many):
            x0 = -wide / 2 + wide * k / many
            w = wide / many
            u = np.linspace(0, 1, 5)
            drop = np.sin(pi * u) * .085
            rows = [np.c_[x0 + w * u, np.full(5, 2.62), np.full(5, .02)], np.c_[x0 + w * u, 2.46 + .012 * np.sin(pi * u), np.full(5, .28)],
                    np.c_[x0 + w * u, 2.21 + .016 * np.sin(pi * u), np.full(5, .55)], np.c_[x0 + w * u, 2.17 + 0 * u, np.full(5, .585)],
                    np.c_[x0 + w * u, 2.09 - drop * .5, np.full(5, .590)], np.c_[x0 + w * u, 2.03 - drop, np.full(5, .588)]]
            color = MOSS if k % 2 == 0 else OAT
            p.put(color, cloth(np.stack(rows), .014), "cloth", tint=lambda q, n: 1 + .05 * noise(q, 9))
        p.brass(rod((-wide / 2, 2.185, .57), (wide / 2, 2.185, .57), .020, sides=6))
        p.brass(rod((-wide / 2 - .01, 2.62, .035), (wide / 2 + .01, 2.62, .035), .034, sides=8))
        for s in (-1, 1):
            p.brass(rod((s * 2.09, 1.72, .10), (s * 2.09, 2.185, .57), .016, sides=6))
        p.put("#A9BF87", plate(pill(.15, .13, .02, 2), 0, .012, .004, turned(-.75, 0) , (-.98, 2.345, .42)), "cloth")
    p.done(14000)


def armchair():
    """A plum chair with a rolled back, buttoned by somebody patient."""
    p = Piece("armchair", None, 1.6)
    p.paint("#5E2B22", rbox((0, .19, 0), (.74, .10, .70), .03))
    for x in (-1, 1):
        for z in (-1, 1):
            p.turned(DESK_WOOD, [(0, 0), (.028, 0), (.045, .06), (.035, .15), (0, .15)], (x * .33, 0, z * .30), sides=10)
    p.put(PLUM, puff((0, .36, .04), (.31, .115, .36), .45, lat=9, lon=16), "cloth", tint=soft)
    p.put(PLUM_LIT, puff((0, .465, .06), (.29, .075, .32), .5, lat=7, lon=16), "cloth", tint=soft)
    for s in (-1, 1):
        p.put(PLUM, puff((s * .365, .40, .02), (.095, .20, .38), .5, lat=9, lon=14), "cloth", tint=soft)
        p.put(PLUM_LIT, rod((s * .375, .58, -.34), (s * .375, .58, .40), .105, sides=14), "cloth", tint=soft)
        p.brass(turn([(.075, 0), (.06, .012), (0, .018)], 12, FRONT, (s * .375, .58, .395)))
        for y in (.26, .36, .46):
            p.rivet((s * .375, y, .385), .013)
    tilt = turned(-.13, 0)
    p.put(PLUM, puff((0, .66, -.32), (.42, .33, .11), .45, tilt, 9, 18), "cloth", tint=soft)
    for i in range(4):
        for j in range(3):
            p.put(PLUM_LIT, puff((-.255 + .17 * i, .56 + .135 * j, -.225 - .018 * j), (.090, .075, .05), .75, tilt, 5, 8), "cloth", tint=soft)
    for i in range(3):
        for j in range(2):
            p.brass(ball((-.17 + .17 * i, .628 + .135 * j, -.186 - .018 * j), (.013, .013, .010), 4, 7), BRASS_LIT)
    p.put(PLUM_LIT, rod((-.43, .95, -.385), (.43, .95, -.385), .095, sides=14), "cloth", tint=soft)
    p.put(OAT, puff((.10, .62, -.10), (.17, .15, .07), .55, turned(-.35, 0) @ turned(.3, 2), 7, 12), "cloth", tint=soft)
    p.put(MOSS, puff((-.14, .60, -.12), (.15, .14, .06), .55, turned(-.35, 0) @ turned(-.2, 2), 7, 12), "cloth", tint=soft)
    p.done()


def towel_shelf():
    """Thirty towels for no guests, every one folded in three and warm."""
    p = Piece("towel_shelf", None, 2.2)
    rng = np.random.default_rng(6)
    for s in (-1, 1):
        p.paint(DESK_WOOD, rbox((s * .92, 1.05, 0), (.07, 2.10, .44), .02))
        p.brass(ball((s * .92, 2.12, 0), (.045, .045, .045), 5, 9), BRASS_LIT)
    p.paint("#5E2B22", rbox((0, 1.06, -.205), (1.80, 2.04, .03), .008))
    p.paint(DESK_WOOD, rbox((0, 2.05, .01), (1.98, .07, .50), .02))
    for y in (.12, .62, 1.10, 1.57):
        p.paint("#A5543A", rbox((0, y, 0), (1.80, .05, .44), .014))
        p.brass(rod((-.89, y + .085, .205), (.89, y + .085, .205), .010, sides=5))
    for row, y in enumerate((.145, .645, 1.125, 1.595)):
        for col in range(3):
            x = -.58 + .58 * col
            high = 3 if (row + col) % 3 else 4
            t = .082 if row < 3 else .080
            for k in range(high):
                even = (k + row + col) % 2
                main, stripe = (OAT, MOSS) if even else (MOSS, OAT)
                folded(p, "body", (x + rng.uniform(-.012, .012), y + t * (k + .5) - .002 * k, .0), (.50 - .012 * k, t * 1.03, .34), main, stripe, [(.52, .60), (.68, .76)] if k % 2 else [(-.74, -.62)], turned(pi + rng.uniform(-.04, .04)))
    p.done()


def key_cabinet():
    """Pigeonholes behind the desk: every key is in."""
    p = Piece("key_cabinet", None, 2.2)
    w, h = 2.1, 1.12
    p.paint("#5E2B22", rbox((0, .36, 0), (w, .72, .40), .03))
    for k in range(3):
        p.panel((-.68 + .68 * k, .37, .200), .58, .48, "#A5543A", .05, .020, .012, n=3)
        p.rivet((-.68 + .68 * k, .37, .218), .030)
    p.paint(DESK_WOOD, rbox((0, .74, .01), (w + .08, .06, .46), .02), "gloss")
    p.paint("#4A231E", rbox((0, .76 + h / 2, -.14), (w - .06, h, .05), .01))
    for s in (-1, 1):
        p.paint(DESK_WOOD, rbox((s * (w / 2 - .035), .76 + h / 2, -.02), (.07, h, .30), .02))
    for k in range(1, 5):
        p.paint(DESK_WOOD, rbox((-w / 2 + .05 + (w - .10) * k / 5, .76 + h / 2, -.03), (.035, h, .26), .008))
    for k in range(1, 3):
        p.paint(DESK_WOOD, rbox((0, .76 + h * k / 3, -.03), (w - .10, .035, .26), .008))
    p.paint(DESK_WOOD, rbox((0, .76 + h, 0), (w + .10, .08, .40), .025), "gloss")
    for i in range(5):
        for j in range(3):
            x = -w / 2 + .05 + (w - .10) * (i + .5) / 5
            y = .76 + h * (j + 1) / 3 - .085
            p.brass(rod((x, y, -.125), (x, y, -.02), .008, sides=5))
            p.brass(rod((x, y + .005, -.030), (x, y - .07, -.030), .007, sides=5), BRASS_LIT)
            p.brass(ball((x, y - .115, -.030), (.052, .060, .014), 5, 10), BRASS_LIT)
            if (i * 2 + j) % 4 == 1:
                p.put(OAT, rbox((x + .04, y - .205, -.05), (.16, .10, .10), .01, turned(.18, 2)), "cloth")
    p.done()


def hotel_sign():
    """The board over the desk, in a ring of small warm bulbs."""
    p = Piece("hotel_sign", None, 2.2)
    out = [(1.06 * cos(t) if abs(cos(t)) < .985 else 1.06 * np.sign(cos(t)), .22 * np.sign(sin(t)) * abs(sin(t))**.55) for t in np.linspace(0, 2 * pi, 41)[:-1]]
    p.paint(PLUM_DARK, plate([(x * 1.06, y * 1.24) for x, y in out], 0, .045, .012))
    p.brass(bead([(x * 1.06, y * 1.24) for x, y in out], .020, .040, 6))
    p.paint("#F2C357", plate([(x * .93, y * .84) for x, y in out], .03, .070, .010))
    p.brass(bead([(x * .93, y * .84) for x, y in out], .011, .060, 5), BRASS_LIT)
    for x, y in out[::2]:
        p.brass(turn([(.026, 0), (.026, .018), (.014, .024), (0, .024)], 8, FRONT, (x * .995, y * 1.05, .040)))
        p.put(GLOW, ball((x * .995, y * 1.05, .074), (.022, .022, .022), 5, 8), "glow")
    for s in (-1, 1):
        p.brass(rod((s * .55, .18, .02), (s * .55, .345, .02), .012, sides=6))
        p.brass(ball((s * .55, .345, .02), (.022, .022, .018), 4, 8))
    p.done()


def f2():
    """The Summit Hotel's rug, table, plants and wall lamps, and one guest's worth of luggage."""
    p = Piece("f2", None, 2.6)
    rug(p, (.8, 2.75), (3.0, 1.55), [(.22, "#7F9A62"), (.36, OAT), (.52, PLUM), (.60, "#E3B04C"), (.84, OAT), (.93, "#7F9A62"), (1.0, PLUM)], 48, .012)
    # Between the armchairs.
    with p.on((-6.2, 0, -2.35)):
        p.turned(BRASS, [(0, 0), (.20, 0), (.21, .025), (.06, .06), (.032, .12), (.050, .30), (.028, .40), (.06, .50), (0, .50)], sides=14)
        p.paint("#A5543A", turn(crisp([(0, .49), (.33, .49), (.345, .515), (.33, .54), (0, .54)], .005), 24), "gloss")
        p.turned(BRASS, [(0, .54), (.085, .54), (.085, .565), (.05, .58)], sides=12)
        p.put(TEAL_GLOW, turn([(.055, .575), (.095, .63), (.100, .70), (.06, .76), (0, .765)], 14), "glow")
        p.turned(BRASS, [(0, .75), (.055, .755), (.03, .79), (.010, .80), (0, .82)], sides=10, e=0)
        with p.on((.17, .54, .12)):
            p.put(WHITE, turn([(0, .005), (.03, .0), (.045, .035), (.050, .07), (.044, .07), (.038, .02), (0, .015)], 12), "gloss")
            p.put(PLUM, hoop((0, .055, 0), .0495, .004, n=12, sides=4), "gloss")
    for x, z, r, h, tone, s in ((-8.45, 1.45, .27, .42, "#C9A24A", 1), (8.35, -1.8, .29, .46, "#7FA08C", 2), (-8.4, 4.35, .24, .34, CLAY, 3)):
        pot(p, (x, 0, z), r, h, tone, sides=16)
        bush(p, (x, h * .80, z), .36, .62, ["#9DB47A", "#7F9A62", "#B9CB93"], 13, s)
    # Arrived this spring, and stayed.
    with p.on((7.9, 0, 3.4), turned(-.25)):
        trunk(p, (0, 0, 0), (1.05, .42, .55), PLUM, kind=1)
        trunk(p, (-.06, .42, 0), (.82, .32, .46), "#7F9A62", kind=0, rot=turned(.12))
        trunk(p, (.05, .74, .0), (.50, .20, .34), OAT, kind=1, rot=turned(-.2))
    mat(p, (-8.05, 0.0), (1.05, 1.3), [PLUM, "#E3B04C"], pi)
    p.done()


# --- Left luggage -------------------------------------------------------------------------

TRUNKS = ["#A8432F", "#7B3152", "#C4643C", "#5F7F5A", "#8E3A2C", "#D29A3C", "#94506A", "#4F6E86", "#B5523A", "#C98A55"]


def trunk_wall():
    """Forty trunks and nobody's name on any: five shelves of eight."""
    p = Piece("trunk_wall", None, 2.8)
    rng = np.random.default_rng(12)
    w, d = 4.16, .42
    p.paint("#5A2F28", rbox((0, 1.19, -d / 2 + .012), (w, 2.36, .024), .006))
    for k in range(5):
        x = -w / 2 + .04 + (w - .08) * k / 4
        p.paint("#8A4A33", rbox((x, 1.20, -.01), (.065, 2.40, d - .01), .012))
    ys = (.09, .56, 1.03, 1.48, 1.92)
    for y in ys:
        p.paint("#A8603F", rbox((0, y - .025, -.005), (w - .05, .05, d - .02), .010))
    p.paint("#8A4A33", rbox((0, 2.40, 0), (w + .04, .07, d), .02))
    n = 0
    for row, y in enumerate(ys):
        for bay in range(4):
            x0 = -w / 2 + .04 + (w - .08) * bay / 4 + .045
            room = (w - .08) / 4 - .09
            cut_ = rng.uniform(.42, .58)
            for part, span in ((0, cut_), (1, 1 - cut_)):
                wide = room * span - .02
                x = x0 + (room * cut_ * part) + room * span / 2
                high = min(rng.uniform(.27, .37), wide * 1.05)
                trunk(p, (x, y - .002, .010 + rng.uniform(-.008, .008)), (wide, high, .34), TRUNKS[(n * 7 + row) % len(TRUNKS)], kind=n + row)
                n += 1
    assert n == 40
    p.done(14000)


def luggage_desk():
    """The counter: brass-edged, tag drawers in front, worn pale where forty trunks were set down."""
    p = Piece("luggage_desk", None, 2.2)
    w, d = 2.7, .84
    p.paint("#8E3A2C", rbox((0, .44, 0), (w - .10, .78, d - .10), .03))
    p.paint("#5A2F28", rbox((0, .06, 0), (w - .04, .12, d - .04), .025))
    p.paint("#C07A4C", rbox((0, .855, 0), (w, .07, d), .025), "gloss")
    p.put("#DDA878", rbox((.0, .890, .02), (1.55, .012, .55), .005), "satin")
    p.brass(sweep([(-w / 2 - .004, .855, -d / 2), (-w / 2 - .004, .855, d / 2 + .004), (w / 2 + .004, .855, d / 2 + .004), (w / 2 + .004, .855, -d / 2)], .016, None, 6, Y))
    for i in range(6):
        for j in range(2):
            x, y = -1.04 + .416 * i, .30 + .30 * j
            p.panel((x, y, d / 2 - .052), .36, .25, "#B5523A", .025, .022, .008, "satin", n=2)
            p.brass(rbox((x, y + .035, d / 2 - .028), (.16, .075, .012), .004))
            p.put(OAT, rbox((x, y + .035, d / 2 - .022), (.125, .048, .006), .002), "cloth")
            p.brass(ball((x, y - .060, d / 2 - .020), (.026, .026, .022), 5, 8), BRASS_LIT)
    for s in (-1, 1):  # labels waiting on their hooks
        with p.on((s * (w / 2 - .052), .60, 0), turned(s * pi / 2)):
            for k in range(3):
                x = -.22 + .22 * k
                p.brass(rod((x, .10, 0), (x, .10, .05), .008, sides=5))
                p.put(("#F2C357", OAT, "#E58C6A")[k], plate([(-.04, -.12), (.04, -.12), (.04, .05), (.015, .085), (-.015, .085), (-.04, .05)], .018, .034, .004, at=(x, .015, 0)), "cloth")
    p.done()


def tips_jar():
    """TIPS: a sweet jar, half full. She leaves them where they are."""
    p = Piece("tips_jar", {"glass": (0, 0, 0)}, 1.0)
    rng = np.random.default_rng(2)
    p.paint("#5A2F28", turn(crisp([(0, 0), (.118, 0), (.118, .018), (.10, .026), (0, .026)], .004), 20), "gloss")
    p.put(BRASS, ball((0, .070, 0), (.086, .055, .086), 6, 16), "metal", tint=worn)
    for i in range(26):
        a, r = rng.uniform(0, 2 * pi), .080 * sqrt(rng.random())
        y = .030 + .092 * sqrt(max(0, 1 - (r / .090)**2)) + rng.uniform(-.004, .006)
        tilt = turned(rng.uniform(-.5, .5), 0) @ turned(rng.uniform(-.5, .5), 2)
        p.put((BRASS_LIT, "#D8D3C8", BRASS)[i % 3], turn([(0, 0), (.022, 0), (.024, .003), (.022, .007), (0, .007)], 9, tilt, (r * .85 * cos(a), y - .004, r * .85 * sin(a))), "metal")
    with p.on(part="glass"):
        p.put("#E8F6F2", turn([(.100, .020), (.108, .05), (.110, .15), (.104, .195), (.078, .222), (.078, .245)], 22), "glass")
    p.turned(BRASS, [(.076, .238), (.088, .238), (.090, .250), (.080, .262), (.070, .258)], sides=20, e=0)
    p.put(OAT, turn([(.1125, .075), (.1130, .078), (.1130, .148), (.1125, .151)], 22), "cloth")
    for y in (.080, .146):
        p.put("#B5523A", hoop((0, y, 0), .1125, .0028, n=22, sides=4), "cloth")
    for k in range(4):
        a = k * pi / 2 + .5
        p.brass(rod((.106 * cos(a), .018, .106 * sin(a)), (.112 * cos(a), .080, .112 * sin(a)), .004, sides=5))
        p.brass(rod((.112 * cos(a), .146, .112 * sin(a)), (.082 * cos(a), .244, .082 * sin(a)), .004, sides=5))
    p.done()


def bell_case():
    """Mrs. Bell's house: deep warm soil, a dish of water, a lamp, a lid with a bell. She and her bark are slice 540's."""
    p = Piece("bell_case", {"glass": (0, 0, 0), "bulb": (0, 0, 0), "lid": (0, .655, -.285)}, 1.4)
    green = "#7F9A78"
    # The tray, on four brass feet.
    for x in (-1, 1):
        for z in (-1, 1):
            p.turned(BRASS, [(0, 0), (.045, 0), (.05, .012), (.03, .03), (0, .03)], (x * .49, 0, z * .20), sides=12)
    p.paint(green, rbox((0, .062, 0), (1.20, .078, .60), .03, seg=2), "gloss")
    p.brass(sweep(np.c_[pill(1.196, .596, .035, 4)[:, 0], np.full(16, .100), pill(1.196, .596, .035, 4)[:, 1]][list(range(16)) + [0]], .007, None, 5, Y))
    p.panel((0, .064, .297), .22, .046, BRASS_DARK, .018, .008, .004, "metal")
    for k in range(6):
        p.put(TEAL_GLOW, rbox((-.060 + .024 * k, .064, .3055), (.011, .030, .005), .002), "glow")
    for s in (-1, 1):
        p.panel((s * .515, .064, .295), .11, .056, CREAM, .018, .008, .003)
        p.rivet((s * .515, .064, .301), .009, color=BRASS)
    # Soil in three layers behind the glass, and level on top: the marker needs it clear.
    for y0, y1, color in ((.090, .122, "#8A4B34"), (.119, .150, "#6E3B2B"), (.147, .176, "#5B3024")):
        p.put(color, rbox((0, (y0 + y1) / 2, 0), (1.146, y1 - y0, .546), .012), "cloth", tint=lambda q, n: 1 + .16 * noise(q, 38))
    rng = np.random.default_rng(4)
    for i in range(30):
        s = rng.uniform(.010, .020)
        p.put(("#8A4B34", "#A8603F", "#6E3B2B")[i % 3], rough((rng.uniform(-.53, .53), .172, rng.uniform(-.24, .24)), (s, .008, s), i, lat=4, lon=6), "cloth")
    p.put("#9DBB9A", turn(crisp([(.055, .166), (.105, .168), (.108, .176), (.100, .1825), (.086, .1815), (.080, .172)], .001), 20, at=(-.40, 0, .13)), "gloss")
    p.put("#8FD8DE", turn([(.084, .1765), (0, .1765)], 18, at=(-.40, 0, .13)), "gloss")
    for x, z in ((.47, .19), (.42, .215), (-.50, -.19)):
        for k in range(4):
            p.put(LEAVES[k % 4], ball((x + .018 * cos(k * 1.6), .172, z + .018 * sin(k * 1.6)), (.016, .009, .016), 4, 6), "satin")
    # Corner posts, thin, so that nothing stands before her.
    for x in (-1, 1):
        for z in (-1, 1):
            p.brass(rod((x * .585, .09, z * .285), (x * .585, .650, z * .285), .009, sides=6))
    top = pill(1.17, .57, .02, 3)
    p.brass(sweep(np.c_[top[:, 0], np.full(12, .640), top[:, 1]][list(range(12)) + [0]], .010, None, 5, Y))
    with p.on(part="glass"):
        for z, s in ((.285, 1), (-.285, -1)):
            p.put("#EAF7F4", rbox((0, .37, z), (1.16, .54, .006), .002), "glass")
        for x in (-1, 1):
            p.put("#EAF7F4", rbox((x * .585, .37, 0), (.006, .54, .56), .002), "glass")
    # The lid: a frame, open in the middle but for its lamp and the bell's shelf, so she is seen from above.
    with p.on(part="lid"):
        for z in (-1, 1):
            p.paint(CREAM, rbox((0, .668, z * .268), (1.20, .034, .064), .014))
        for x in (-1, 1):
            p.paint(CREAM, rbox((x * .568, .668, 0), (.064, .034, .59), .014))
        p.paint(green, rbox((-.40, .668, 0), (.17, .028, .50), .012), "gloss")
        p.paint(green, rbox((.38, .668, 0), (.22, .028, .50), .012), "gloss")
        for k in range(3):
            p.put(INK, rbox((.38 - .06 + .06 * k, .680, .15), (.022, .008, .12), .003), "satin")
        for x in (-1, 1):
            p.brass(rod((x * .30 - .05, .665, -.285), (x * .30 + .05, .665, -.285), .012, sides=7))
        p.brass(ball((0, .672, .302), (.03, .014, .010), 4, 8), BRASS_LIT)
        # The lamp sits in the lid and shines through.
        p.turned(BRASS, [(.085, .640), (.098, .642), (.090, .680), (.062, .715), (.030, .730), (.030, .745), (.014, .752), (0, .752)], (.38, 0, -.07), sides=18, e=0)
        with p.on((-.40, .682, .02)):
            p.paint("#5A2F28", turn(crisp([(0, 0), (.058, 0), (.058, .012), (.048, .018), (0, .018)], .003), 16), "gloss")
            p.turned(BRASS_LIT, [(.044, .017), (.047, .028), (.038, .052), (.018, .063), (.008, .065), (.008, .074), (.014, .080), (.010, .088), (0, .090)], sides=16, e=0)
    with p.on(part="bulb"):
        p.put(GLOW, ball((.38, .659, -.07), (.078, .022, .078), 5, 14), "glow")
    p.done()


def f3():
    """Left Luggage's odds and ends: a brick runner, a barrow, more trunks, a set of scales."""
    p = Piece("f3", None, 2.6)
    mat(p, (.2, 2.55), (3.6, 1.5), ["#B5523A", OAT, "#D29A3C"])
    with p.on((-3.95, 0, -3.62)):  # the late ones, against the wall
        trunk(p, (-.42, 0, 0), (1.20, .56, .56), "#8E3A2C", kind=1)
        trunk(p, (.72, 0, .02), (.82, .70, .52), "#5F7F5A", kind=0)
        trunk(p, (-.50, .56, -.02), (.92, .46, .48), "#D29A3C", kind=3)
        trunk(p, (.70, .70, .0), (.70, .40, .44), "#A8432F", kind=1, rot=turned(-.08))
        trunk(p, (-.44, 1.02, -.02), (.74, .36, .42), "#7B3152", kind=1, rot=turned(.10))
        trunk(p, (.66, 1.10, .0), (.52, .28, .36), "#4F6E86", kind=2, rot=turned(.10))
    # A sack barrow with two more, low, in the corner.
    with p.on((5.9, 0, 2.9), turned(-.5)):
        for s in (-1, 1):
            p.put(INK, turn(crisp([(0, -.03), (.15, -.03), (.15, .03), (0, .03)], .01), 18, turned(pi / 2, 2), (s * .40, .15, -.32)), "satin")
            p.brass(ball((s * .435, .15, -.32), (.02, .04, .04), 4, 8))
            p.paint(WOOD, rod((s * .30, .13, -.36), (s * .30, .86, -.62), .028, sides=7))
            p.brass(ball((s * .30, .87, -.625), (.042, .042, .042), 5, 8))
        p.brass(rod((-.42, .15, -.32), (.42, .15, -.32), .018, sides=6))
        for y, z in ((.40, -.455), (.66, -.548)):
            p.paint(WOOD, rod((-.31, y, z), (.31, y, z), .022, sides=6))
        p.paint(WOOD, rbox((0, .085, -.03), (.74, .05, .66), .015))
        for s in (-1, 1):
            p.paint(WOOD, rbox((s * .28, .04, .24), (.07, .08, .07), .01))
        trunk(p, (0, .11, -.02), (.78, .36, .48), "#C4643C", kind=1)
        trunk(p, (.03, .47, -.02), (.60, .28, .40), "#7B3152", kind=0, rot=turned(.14))
    # The scales: everything is weighed, by the kilogram.
    with p.on((6.35, 0, -1.3)):
        p.paint("#5A2F28", rbox((0, .08, 0), (.72, .16, .60), .03))
        p.brass(rbox((0, .175, .06), (.60, .035, .44), .012), BRASS_LIT)
        p.brass(rod((0, .14, -.24), (0, 1.12, -.24), .035, sides=9))
        p.turned(BRASS, [(0, -.045), (.20, -.045), (.215, -.02), (.215, .03), (.195, .045), (0, .045)], (0, 1.25, -.23), FRONT, 22)
        p.put(OAT, turn([(.180, .052), (0, .052)], 20, FRONT, (0, 1.25, -.23)), "satin")
        for k in range(9):
            a = -2.2 + k * .55
            p.put(INK, rbox((.145 * sin(a), 1.25 + .145 * cos(a), -.175), (.010, .034, .006), .002, turned(-a, 2)), "satin")
        p.put("#B5523A", rod((0, 1.25, -.168), (-.085, 1.33, -.168), .008, sides=5), "satin")
        p.rivet((0, 1.25, -.172), .018)
    with p.on((-7, 1.0, 3.05), WEST):  # a claim board: every hook still has its ticket
        p.paint("#8A4A33", rbox((0, .35, .02), (1.20, .86, .04), .015))
        for i in range(5):
            for j in range(3):
                x, y = -.46 + .23 * i, .64 - .27 * j
                p.brass(rod((x, y, .03), (x, y, .075), .008, sides=5))
                p.put(("#F2C357", OAT, "#E58C6A", "#9DBB9A")[(i + 2 * j) % 4], plate(pill(.10, .15, .015, 2), 0, .014, .004, turned(.08 * (-1)**i, 2), (x, y - .055, .048)), "cloth")
    p.done()


# --- The band room ------------------------------------------------------------------------

BLUE, BLUE_LIT, BLUE_DARK, NIGHT = "#3F6FA8", "#5C8FC6", "#2C4E7C", "#243A5E"


def padded_door():
    """A closed door, buttoned like a sofa, with the light of a rehearsal under it."""
    p = Piece("padded_door", {"light": (0, 0, 0)}, 2.4)
    w, h = 2.0, 2.02
    p.paint(NIGHT, rbox((0, 1.12, -.10), (2.40, 2.24, .10), .02))
    for s in (-1, 1):
        p.paint(WOOD_DARK, rbox((s * 1.12, 1.10, .02), (.20, 2.20, .24), .035))
        p.brass(rbox((s * 1.12, .10, .03), (.24, .20, .27), .025))
    p.paint(WOOD_DARK, rbox((0, 2.23, .02), (2.46, .20, .27), .04))
    p.brass(rod((-1.10, 2.23, .158), (1.10, 2.23, .158), .014, sides=6))
    for s in (-1, 1):
        x0 = s * w / 4
        p.put(BLUE_DARK, rbox((x0, .11 + h / 2 - .02, -.03), (w / 2 - .012, h - .06, .07), .02), "cloth")
        for i in range(3):
            for j in range(6):
                if j == 3 and i == 1:
                    continue
                c = (x0 + (i - 1) * .315, .285 + j * .325, .012)
                p.put((BLUE, BLUE_LIT)[(i + j) % 2], puff(c, (.166, .172, .060), .62, lat=7, lon=12), "cloth", tint=soft)
        for i in range(2):
            for j in range(5):
                p.brass(ball((x0 + (i - .5) * .315, .4475 + j * .325, .038), (.026, .026, .018), 4, 8), BRASS_LIT)
        # A porthole, curtained from inside.
        p.turned(BRASS, [(.112, 0), (.150, 0), (.156, .022), (.140, .040), (.116, .036)], (x0, .285 + 3 * .325, .034), FRONT, 22, 0)
        p.put("#F2B66C", turn([(.118, .012), (0, .014)], 18, FRONT, (x0, .285 + 3 * .325, .034)), "glow")
        for k in range(4):
            p.put("#C4643C", rod((x0 - .075 + .05 * k, 1.17, .058), (x0 - .075 + .05 * k, 1.35 - .03 * (k in (0, 3)), .058), .022, sides=6), "cloth")
        p.brass(rod((s * .075, .92, .10), (s * .075, 1.36, .10), .020, sides=8), BRASS_LIT)
        for y in (.95, 1.33):
            p.brass(rod((s * .075, y, .0), (s * .075, y, .10), .016, sides=6))
    p.brass(rbox((0, .012, .06), (2.02, .024, .30), .006))
    with p.on(part="light"):
        p.put(GLOW, rbox((0, .058, .02), (1.98, .055, .05), .012), "glow")
    p.done()


def note(p, x, y, z, s=1.0, color=INK):
    """A note of music on a page."""
    p.put(color, cutout([(x + .012 * s * cos(t), y + .009 * s * sin(t)) for t in np.linspace(0, 2 * pi, 7)[:-1]], z), "satin")
    p.put(color, cutout([(x + .008 * s, y), (x + .012 * s, y), (x + .012 * s, y + .042 * s), (x + .008 * s, y + .042 * s)], z), "satin")


def music_stands():
    """Three stands, three parts, and three stools at the height each player likes."""
    p = Piece("music_stands", None, 1.8)
    rng = np.random.default_rng(5)
    for k, (x, z, yaw, top) in enumerate(((-.86, .02, .28, .98), (0, -.16, 0, 1.06), (.86, .02, -.28, .92))):
        with p.on((x, 0, z), turned(yaw + pi)):
            for i in range(3):
                a = i * 2 * pi / 3 + pi / 2
                p.brass(pipe([(0, .20, .30), (.10 * cos(a), .13, .30 + .10 * sin(a)), (.22 * cos(a), .018, .30 + .22 * sin(a))], .013, 3, 6, Y))
                p.put(INK, ball((.22 * cos(a), .018, .30 + .22 * sin(a)), (.022, .018, .022), 4, 7), "satin")
            p.brass(rod((0, .16, .30), (0, top - .10, .30), .017, sides=8))
            p.brass(rod((0, top * .55, .30), (0, top * .55 + .06, .30), .026, sides=8), BRASS_LIT)
            lean = turned(.42 + pi, 0) @ turned(pi, 2)
            with p.on((0, top, .28), turned(-.42, 0) @ turned(pi)):
                p.paint(BLUE_DARK, plate(pill(.56, .40, .05, 4), -.012, .012, .006), "gloss")
                p.brass(bead(pill(.56, .40, .05, 4), .010, .0, 5))
                p.brass(rbox((0, -.185, .03), (.50, .018, .06), .006))
                for s in (-1, 1):
                    p.put(WHITE, plate(pill(.235, .31, .01, 2), .008, .020, .003, turned(s * .02, 2), (s * .122, .005, 0)), "cloth")
                    for j in range(4):
                        y = .105 - .068 * j
                        p.put("#9A8C90", cutout([(s * .122 - .095, y - .002), (s * .122 + .095, y - .002), (s * .122 + .095, y + .002), (s * .122 - .095, y + .002)], .0215), "satin")
                        for i in range(3):
                            note(p, s * .122 - .07 + .065 * i, y + rng.uniform(-.012, .012), .0235, 1.15, (INK, BLUE)[k % 2])
        with p.on((x * 1.02, 0, z + .42 if k != 1 else .32)):
            high = (.50, .62, .44)[k]
            for i in range(3):
                a = i * 2 * pi / 3 + .4
                p.paint(WOOD, rod((.17 * cos(a), .0, .17 * sin(a)), (.07 * cos(a), high - .05, .07 * sin(a)), .022, sides=7))
            p.brass(hoop((0, .17, 0), .135, .010, n=16, sides=4))
            p.put((BLUE_LIT, "#D6A23C", "#C4643C")[k], puff((0, high, 0), (.19, .060, .19), .75, lat=7, lon=14), "cloth", tint=soft)
    p.done()


def body_of(points, z0, z1, n=3):
    """A flat, waisted box: an outline that may turn inward, with round edges."""
    q = np.r_[A(points, float), A(points[:1], float)]
    o = smooth_path(np.c_[q, 0 * q[:, 0]], n)[:-1, :2]
    t = np.roll(o, -1, 0) - np.roll(o, 1, 0)
    out = unit(np.c_[t[:, 1], -t[:, 0]])
    if ((o - o.mean(0)) * out).sum() < 0:
        out = -out
    d, e = z1 - z0, .045
    rows = [(e * 2.2, z0), (e * .3, z0 + e * .4), (0, z0 + e), (0, z1 - e), (e * .3, z1 - e * .4), (e * 2.2, z1)]
    g = np.stack([np.c_[o - out * k, np.full(len(o), z)] for k, z in rows])
    n_ = [(.15, -1), (.7, -.7), (1, 0), (1, 0), (.7, .7), (.15, 1)]
    nor = np.stack([np.c_[out * a, np.full(len(o), b)] for a, b in n_])
    return rings(g, unit(nor)), o, out


def instrument_cases():
    """A double bass, a trombone and a fiddle, in their cases; hats on the top."""
    p = Piece("instrument_cases", None, 2.0)
    bass = [(0, 0), (.36, .05), (.44, .30), (.38, .55), (.27, .72), (.31, .92), (.27, 1.12), (.14, 1.25), (.10, 1.50), (.10, 1.78), (.0, 1.86), (-.10, 1.78), (-.10, 1.50), (-.14, 1.25), (-.27, 1.12), (-.31, .92), (-.27, .72), (-.38, .55), (-.44, .30), (-.36, .05)]
    with p.on((-.62, .0, -.02), turned(-.07, 0)):
        shell, o, out = body_of(bass, -.17, .17)
        p.put(BLUE, shell, "satin", tint=soft)
        # Front and back, drawn in to the middle line.
        for z, s in ((.17, 1), (-.17, -1)):
            rim = o - out * .099
            core = np.c_[rim[:, 0] * .12, rim[:, 1] * .86 + .13]
            g = np.stack([np.c_[rim, np.full(len(rim), z)], np.c_[(rim + core) / 2, np.full(len(rim), z + s * .012)], np.c_[core, np.full(len(rim), z + s * .016)]])
            pos, nor, idx = sheet(g, True)
            nor = np.tile(Z * s, (len(pos), 1)).astype(float)
            p.put(BLUE_LIT, (pos, nor, idx), "satin", tint=soft)
            p.put(BLUE_LIT, rod((0, .16, z + s * .004), (0, 1.70, z + s * .004), .045, .020, 6), "satin")
        p.brass(sweep(np.c_[o, np.full(len(o), 0)][list(range(len(o))) + [0]] + np.c_[out, np.zeros(len(o))][list(range(len(o))) + [0]] * .004, .014, None, 5, Z))
        for y, x in ((.32, .44), (.98, .30), (1.55, .10)):
            p.brass(rbox((x, y, 0), (.05, .09, .10), .012), BRASS_LIT)
        p.put(NIGHT, sweep([(-.30, .72, .02), (-.40, .78, .03), (-.41, .98, .03), (-.31, 1.03, .02)], .022, None, 6, Z), "satin")
        p.put(OAT, plate(pill(.20, .13, .02, 2), .18, .198, .004, turned(.12, 2), (.05, .42, 0)), "cloth")
        p.put("#C4643C", plate(disc(.075, 12), .18, .200, .004, at=(-.13, .60, 0)), "cloth")
    with p.on((.18, .0, .02), turned(-.08, 0)):
        horn = [(0, 0), (.22, .03), (.25, .22), (.17, .42), (.12, .62), (.12, 1.28), (.0, 1.34), (-.12, 1.28), (-.12, .62), (-.17, .42), (-.25, .22), (-.22, .03)]
        shell, o, out = body_of(horn, -.12, .12)
        p.put("#7B3152", shell, "satin", tint=soft)
        rim = o - out * .099
        for z, s in ((.12, 1), (-.12, -1)):
            core = np.c_[rim[:, 0] * .1, rim[:, 1]]
            g = np.stack([np.c_[rim, np.full(len(rim), z)], np.c_[core, np.full(len(rim), z + s * .012)]])
            pos, nor, idx = sheet(g, True)
            p.put("#96466A", (pos, np.tile(Z * s, (len(pos), 1)).astype(float), idx), "satin", tint=soft)
        p.brass(sweep(np.c_[o, np.full(len(o), 0)][list(range(len(o))) + [0]] + np.c_[out, np.zeros(len(o))][list(range(len(o))) + [0]] * .004, .012, None, 5, Z))
        for y in (.30, .92):
            p.brass(rbox((.205 if y < .5 else .122, y, 0), (.04, .07, .08), .010), BRASS_LIT)
        p.put(NIGHT, sweep([(-.115, .74, .02), (-.18, .78, .03), (-.18, .94, .03), (-.115, .98, .02)], .018, None, 6, Z), "satin")
    trunk(p, (.80, 0, .02), (.60, .24, .30), "#D6A23C", kind=1)
    trunk(p, (.80, .24, .02), (.54, .17, .27), "#4F7DA6", kind=0, rot=turned(.08))
    with p.on((.80, .41, .02), turned(.4)):  # somebody's hat
        p.put(NIGHT, turn(crisp([(0, .0), (.19, 0), (.195, .012), (.12, .022), (.115, .10), (.095, .125), (0, .12)], .004), 20), "cloth", tint=soft)
        p.put("#D6A23C", hoop((0, .036, 0), .118, .012, n=18, sides=4), "cloth")
    p.done()


def f4():
    """The band room's odds and ends: a round rug, quilted wall, bench for whoever listens."""
    p = Piece("f4", None, 2.4)
    rug(p, (1.0, -.75), (1.95, 1.15), [(.30, BLUE_LIT), (.40, OAT), (.72, BLUE), (.80, "#D6A23C"), (1.0, NIGHT)], 44)
    # A quilted wall: it keeps the music in, mostly.
    with p.on((-7, 1.46, -1.55), WEST):
        p.paint(NIGHT, rbox((0, 0, .02), (3.10, 1.12, .04), .015))
        for i in range(9):
            for j in range(3):
                p.put((BLUE, BLUE_LIT, BLUE_DARK)[(i + j) % 3], puff((-1.36 + .34 * i, -.35 + .35 * j, .042), (.168, .172, .050), .55, lat=5, lon=12), "cloth", tint=soft)
        for i in range(8):
            for j in range(2):
                p.brass(ball((-1.19 + .34 * i, -.175 + .35 * j, .062), (.024, .024, .016), 4, 7), BRASS_LIT)
    # A bench along the near side, low, with cushions, facing the door.
    with p.on((4.5, 0, 2.9), turned(pi)):
        p.paint(WOOD, rbox((0, .36, 0), (2.3, .07, .52), .02))
        for s in (-1, 1):
            p.paint(WOOD_DARK, rbox((s * .98, .17, 0), (.10, .34, .44), .02))
        p.paint(WOOD_DARK, rbox((0, .16, 0), (1.90, .06, .08), .015))
        for k in range(3):
            p.put((BLUE, "#D6A23C", BLUE)[k], puff((-.74 + .74 * k, .435, 0), (.35, .065, .25), .45, lat=7, lon=14), "cloth", tint=soft)
        p.put("#C4643C", puff((.92, .60, -.04), (.17, .15, .08), .55, turned(-.35, 2) @ turned(.4), 7, 12), "cloth", tint=soft)
    # A drum nobody has collected.
    with p.on((-5.9, 0, 3.0)):
        p.put("#C4643C", turn([(.42, .06), (.43, .10), (.43, .56), (.42, .60)], 24), "gloss")
        for y in (.08, .58):
            p.brass(hoop((0, y, 0), .432, .026, n=26, sides=6))
        p.put(OAT, turn([(.425, .60), (.40, .615), (0, .618)], 24), "cloth", tint=soft)
        p.put(INK, turn([(0, 0), (.42, 0), (.42, .07)], 24), "satin")
        for k in range(12):
            a, b = k * pi / 6, (k + .5) * pi / 6
            p.put(OAT, rod((.438 * cos(a), .58, .438 * sin(a)), (.438 * cos(b), .08, .438 * sin(b)), .009, sides=4), "cloth")
            p.put(OAT, rod((.438 * cos(a + pi / 6), .58, .438 * sin(a + pi / 6)), (.438 * cos(b), .08, .438 * sin(b)), .009, sides=4), "cloth")
        for s in (-1, 1):
            p.paint(WOOD, rod((-.20, .632, s * .06 - .02), (.24, .632, s * .10 + .04), .011, .008, 6))
            p.paint(WOOD, ball((.25, .634, s * .10 + .04), (.024, .017, .017), 4, 7))
    p.done()


# --- The radio shack ----------------------------------------------------------------------

VIOLET, VIOLET_LIT, VIOLET_DARK, DIAL = "#7D5BA6", "#A483C9", "#523A73", "#FFD27A"


def aerial():
    """The aerial: a lattice mast, a copper dish, and a lamp for shuttles that do not come this way."""
    p = Piece("aerial", None, 3.0)
    p.paint(VIOLET_DARK, rbox((0, .07, 0), (1.30, .14, .86), .035))
    for x in (-1, 1):
        for z in (-1, 1):
            p.rivet((x * .57, .138, z * .35), .030, UP)
    wide = [.40, .335, .27, .205, .14]
    ys = [.12, .82, 1.50, 2.14, 2.70]

    def leg(k, sx, sz):
        return A([sx * wide[k], ys[k], sz * wide[k] * .72 - .10])
    corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for sx, sz in corners:
        p.brass(rod(leg(0, sx, sz), leg(4, sx, sz), .034, .024, 7))
    for k in range(4):
        for i in range(4):
            a, b = corners[i], corners[(i + 1) % 4]
            p.brass(rod(leg(k + 1, *a), leg(k + 1, *b), .017, sides=5), BRASS_DARK)
            p.brass(rod(leg(k, *a), leg(k + 1, *b), .013, sides=5), BRASS_LIT)
            p.brass(rod(leg(k, *b), leg(k + 1, *a), .013, sides=5), BRASS_LIT)
    p.brass(rod((0, 2.60, -.10), (0, 3.16, -.10), .026, .018, 8))
    p.paint(VIOLET, turn(crisp([(0, 2.66), (.17, 2.66), (.17, 2.72), (.06, 2.76), (0, 2.76)], .006), 14, at=(0, 0, -.10)))
    # Cross arms: a comb for picking voices out of static.
    for y, w in ((2.86, .72), (3.00, .54), (3.12, .36)):
        p.brass(rod((-w, y, -.10), (w, y, -.10), .015, sides=6), BRASS_LIT)
        for s in (-1, 1):
            p.paint(VIOLET_LIT, ball((s * w, y, -.10), (.034, .034, .034), 5, 8), "gloss")
    p.brass(turn([(0, 3.15), (.05, 3.15), (.05, 3.18), (0, 3.18)], 10, at=(0, 0, -.10)))
    p.put("#FF7A5C", ball((0, 3.235, -.10), (.058, .068, .058), 6, 12), "glow")
    # The dish looks up and out into the room, where the wall would be if it were outside.
    look = turned(.42) @ turned(-.62, 0)
    with p.on((.02, 1.78, .16), look):
        r = .66
        prof = [(r * t, .28 * t * t) for t in (0, .2, .4, .6, .8, .95, 1.0)]
        inner = turn([(a, b + .02) for a, b in prof][::-1], 30, FRONT)
        p.put("#E9A36B", (inner[0], -inner[1], inner[2]), "metal", tint=worn)
        p.put(VIOLET, turn(prof, 30, FRONT), "gloss", tint=soft)
        p.brass(hoop((0, 0, .29), r, .026, FRONT, 32, 7), BRASS_LIT)
        for k in range(8):
            a = k * pi / 4
            p.brass(sweep([(r * t * cos(a), r * t * sin(a), .28 * t * t + .026) for t in (.12, .4, .7, .97)], .010, None, 4, Z), BRASS)
        for k in range(3):
            a = k * 2 * pi / 3 + pi / 2
            p.brass(rod((r * .92 * cos(a), r * .92 * sin(a), .26), (0, 0, .62), .011, sides=5), BRASS_LIT)
        p.paint(VIOLET_DARK, turn(crisp([(0, .50), (.075, .50), (.085, .56), (.06, .64), (0, .65)], .006), 14, FRONT), "gloss")
        p.brass(ball((0, 0, .505), (.05, .05, .03), 5, 10), BRASS_LIT)
        p.brass(rod((0, 0, -.30), (0, 0, .03), .055, sides=9))
    # Its cable, on to the bench.
    p.put(INK, pipe([(.18, .16, .20), (.30, .30, .30), (.46, .16, .36), (.62, .045, .40)], .022, 4, 6, Y), "satin")
    p.done()


def radio(p, c, size, color, kind=0):
    """An old radio: a round-topped case, a lit dial, two knobs and a cloth front."""
    w, h, d = size
    with p.on(c):
        shape = brow(w / 2, h * (.50 if kind != 1 else .88), h * (.50 if kind != 1 else .12), 9)
        p.paint(color, plate(shape, -d / 2, d / 2, .022), "gloss")
        p.brass(bead(shape, .011, d / 2 - .008, 5))
        y = h * .30
        if kind == 1:  # a long one
            p.put(DIAL, plate(pill(w * .50, h * .42, .03, 3), 0, .012, .004, at=(w * .16, h * .52, d / 2 - .002)), "glow")
            p.put("#C4643C", rbox((w * .22, h * .52, d / 2 + .012), (.008, h * .36, .006), .002), "satin")
            for k in range(5):
                p.put(INK, rbox((w * (.0 + .08 * k), h * .60, d / 2 + .011), (.006, h * .10, .005), .0015), "satin")
            for k in range(5):
                p.put(mix(color, "#FFF0D0", .55), rod((-w * .40 + w * .055 * k, h * .30, d / 2), (-w * .40 + w * .055 * k, h * .74, d / 2), .010, sides=5), "cloth")
            y = h * .18
        else:
            p.put(DIAL, turn([(w * .22, 0), (w * .20, .012), (0, .016)], 18, FRONT, (0, h * .64, d / 2 - .002)), "glow")
            p.brass(hoop((0, h * .64, d / 2 + .004), w * .23, .011, FRONT, 16, 4), BRASS_LIT)
            p.put("#C4643C", rod((-w * .02, h * .62, d / 2 + .016), (w * .13, h * .73, d / 2 + .016), .006, sides=4), "satin")
            for k in range(3):
                p.put(mix(color, "#FFF0D0", .55), rod((-w * .28, h * (.24 + .08 * k), d / 2), (w * .28, h * (.24 + .08 * k), d / 2), .012, sides=5), "cloth")
            y = h * .11
        for s in (-1, 1):
            p.turned(BRASS_LIT, [(0, 0), (.030, 0), (.032, .012), (.026, .030), (0, .032)], (s * w * .30, y, d / 2 - .004), FRONT, 12, .003)


def radio_bench():
    """The bench: four old radios, all on, none agreed on the station. The headphones hang on their hook."""
    p = Piece("radio_bench", None, 2.2)
    p.paint("#8E5533", rbox((0, .765, 0), (2.70, .07, .80), .025), "gloss")
    p.brass(sweep([(-1.354, .765, -.40), (-1.354, .765, .404), (1.354, .765, .404), (1.354, .765, -.40)], .014, None, 5, Y))
    for s in (-1, 1):
        p.paint(VIOLET_DARK, rbox((s * 1.02, .37, -.02), (.50, .74, .68), .03))
        for k in range(3):
            p.panel((s * 1.02, .16 + .225 * k, .318), .42, .185, VIOLET, .03, .020, .009, n=2)
            p.brass(rod((s * 1.02 - .07, .16 + .225 * k, .358), (s * 1.02 + .07, .16 + .225 * k, .358), .012, sides=6), BRASS_LIT)
            for q in (0,):
                p.brass(rod((s * 1.02 + q * .06, .16 + .225 * k, .33), (s * 1.02 + q * .06, .16 + .225 * k, .358), .009, sides=5))
    p.paint("#74452F", rbox((0, .45, -.34), (1.60, .60, .04), .012))
    radio(p, (-.95, .80, -.10), (.56, .62, .34), "#A8603F")
    radio(p, (-.22, .80, -.14), (.78, .40, .32), VIOLET, 1)
    radio(p, (-.22, 1.20, -.14), (.42, .40, .28), "#D98A5C")
    radio(p, (.98, .80, -.10), (.50, .52, .32), "#5FA59A")
    # A coil, valves, a morse key and a notebook.
    with p.on((.44, .80, -.16)):
        p.paint("#5A2F28", rbox((0, .03, 0), (.34, .06, .28), .015))
        for k in range(8):
            p.put("#D98A4C", hoop((-.10 + .028 * k, .155, .0), .085, .011, turned(pi / 2, 2), 11, 4), "metal")
        p.brass(rod((-.14, .075, 0), (.14, .075, 0), .013, sides=6))
        for s in (-1, 1):
            p.brass(rod((s * .13, .05, 0), (s * .13, .25, 0), .010, sides=6))
        for k in range(2):
            p.put("#FFC27A", ball((-.06 + .13 * k, .10, .115), (.030, .055, .030), 6, 9), "glow")
    with p.on((.30, .80, .22)):
        p.paint(INK, rbox((0, .012, 0), (.24, .024, .13), .008))
        p.brass(rod((-.09, .045, 0), (.085, .055, 0), .010, sides=6))
        p.brass(rbox((-.02, .032, 0), (.03, .05, .05), .006))
        p.paint(VIOLET_DARK, turn([(0, 0), (.026, 0), (.026, .014), (0, .018)], 10, at=(.085, .056, 0)), "gloss")
    p.put(WHITE, plate(pill(.26, .20, .01, 2), 0, .020, .004, UP @ turned(.2, 2), (-.30, .80, .24)), "cloth")
    for k in range(3):
        p.put("#9A8C90", rbox((-.30, .8205, .19 + .045 * k), (.17, .003, .006), .001, turned(.2)), "satin")
    p.brass(pipe([(.68, .79, .30), (.68, 1.00, .30), (.70, 1.14, .30), (.70, 1.18, .24)], .012, 3, 6, X))
    p.brass(ball((.70, 1.18, .235), (.022, .022, .022), 5, 8), BRASS_LIT)
    p.turned(BRASS, [(0, 0), (.06, 0), (.06, .012), (.02, .02), (0, .02)], (.68, .80, .30), sides=12)
    # Wires, all of them needed.
    for a, b, c in (((-.95, 1.38, -.24), (-.60, 1.62, -.26), (-.30, 1.56, -.24)), ((.10, 1.10, -.25), (.30, .92, -.32), (.44, .84, -.26)), ((.58, .84, -.24), (.72, .96, -.30), (.86, .92, -.24))):
        p.put(INK, pipe([a, b, c], .011, 5, 5, Y), "satin")
    p.done()


def headphones():
    """Lenore's headphones: two big cushions on a sprung band, hung from the middle of the band."""
    p = Piece("headphones", None, 1.0)
    arc_ = [(.115 * cos(t), -.128 + .125 * sin(t), 0) for t in np.linspace(pi * 1.02, -pi * .02, 21)]
    p.brass(sweep(arc_, .006, .020, 8, Z), BRASS_LIT)
    p.put(VIOLET_DARK, sweep(arc_[6:15], .013, .028, 8, Z), "cloth", tint=soft)
    for s in (-1, 1):
        with p.on((s * .115, -.150, 0), turned(s * pi / 2)):
            p.brass(hoop((0, -.012, .010), .058, .006, FRONT, 18, 6))
            p.paint("#E8694A", turn(crisp([(0, .050), (.032, .050), (.050, .040), (.056, .012), (.056, -.004), (0, -.004)][::-1], .004), 22, FRONT, (0, -.012, 0)), "gloss")
            p.turned(BRASS_LIT, [(0, .004), (.024, .004), (.020, .012), (0, .014)], (0, -.012, .045), FRONT, 14, 0)
            p.put(OAT, hoop((0, -.012, -.020), .040, .024, FRONT, 20, 8), "cloth", tint=soft)
            p.brass(rod((0, .030, .012), (0, .085, .004), .008, sides=6))
    p.put(INK, pipe([(-.150, -.215, 0), (-.155, -.27, .01), (-.09, -.31, .02), (0, -.28, .02), (.02, -.24, .015), (.06, -.27, .02), (.08, -.33, .02)], .007, 5, 6, Z), "satin")
    p.brass(rod((.080, -.325, .02), (.086, -.375, .02), .010, .006, 8))
    p.done()


def f5():
    """The radio shack's odds and ends: cards from everywhere, a sky chart, cable, and a stool at the bench's end."""
    p = Piece("f5", None, 2.4)
    rug(p, (.2, 2.7), (2.1, 1.05), [(.26, "#F2C357"), (.38, VIOLET_DARK), (.74, VIOLET_LIT), (.84, OAT), (1.0, VIOLET)], 40, .02)
    with p.on((-7, 1.38, -1.75), WEST):  # the sky, as far as anybody has answered from
        p.paint(WOOD, rbox((0, 0, .02), (2.1, 1.30, .04), .015))
        p.put(NIGHT, plate(pill(1.98, 1.18, .03, 2), .03, .052, .005), "satin")
        rng = np.random.default_rng(9)
        for k, r in enumerate((.18, .34, .50)):
            p.put(VIOLET_LIT, hoop((-.12, -.02, .053), r, .007, FRONT, 26, 4), "satin")
        spots = [(-.12, -.02, .07, "#F2C357")] + [(-.12 + r * cos(a), -.02 + r * sin(a), s, c) for r, a, s, c in ((.18, .7, .035, "#5FA59A"), (.34, 2.6, .048, "#D9704A"), (.50, 5.4, .062, "#E9C9A0"))]
        for x, y, r, c in spots:
            p.put(c, ball((x, y, .054), (r, r, r * .5), 5, 12), "gloss")
        for i in range(16):
            p.put(WHITE, ball((rng.uniform(-.92, .92), rng.uniform(-.52, .52), .053), (.011, .011, .005), 3, 5), "satin")
        for i, (x, y, t) in enumerate(((.62, .36, .12), (.70, .06, -.10), (.60, -.28, .06), (-.78, .34, -.08), (-.76, -.32, .10))):
            p.put((OAT, "#F2C357", "#E58C6A", "#9DBB9A", OAT)[i], plate(pill(.32, .22, .012, 2), 0, .012, .003, turned(t, 2), (x, y, .054)), "cloth")
            p.put("#C4643C", ball((x, y + .085, .068), (.015, .015, .010), 4, 7), "gloss")
    # A drum of cable, and a crate of valves.
    with p.on((6.1, 0, 2.95), turned(.5)):
        for z in (-.22, .22):
            p.paint(WOOD, turn(crisp([(0, -.03), (.46, -.03), (.46, .03), (0, .03)], .01), 22, FRONT, (0, .46, z)))
            p.brass(ball((0, .46, z * 1.15), (.06, .06, .02), 4, 9))
        for k in range(6):
            p.put(VIOLET_DARK, hoop((0, .46, -.165 + .066 * k), .30 + .014 * (k % 2), .040, FRONT, 22, 6), "satin")
        p.paint(WOOD, turn([(.24, -.21), (.24, .21)], 16, FRONT, (0, .46, 0)))
    with p.on((6.35, 0, -1.2)):
        p.paint("#A8683F", rbox((0, .20, 0), (.62, .40, .52), .02))
        p.put(OAT, rbox((0, .395, 0), (.54, .04, .44), .012), "cloth")
        for i in range(3):
            for j in range(2):
                p.put("#CFE8F2", ball((-.17 + .17 * i, .50, -.10 + .20 * j), (.050, .095, .050), 6, 10), "gloss")
                p.brass(turn([(.040, .40), (.046, .43), (.038, .455)], 10, at=(-.17 + .17 * i, 0, -.10 + .20 * j)))
    with p.on((4.75, 0, -.60)):  # Lenore's stool
        for i in range(4):
            a = i * pi / 2 + pi / 4
            p.paint(WOOD, rod((.20 * cos(a), 0, .20 * sin(a)), (.12 * cos(a), .47, .12 * sin(a)), .024, sides=7))
        p.brass(hoop((0, .17, 0), .165, .010, n=16, sides=4))
        p.put(VIOLET_LIT, puff((0, .50, 0), (.21, .065, .21), .75, lat=7, lon=16), "cloth", tint=soft)
    # The aerial's cable, along the wall to the bench.
    p.put(INK, pipe([(-3.4, .03, -2.95), (-2.6, .024, -2.3), (-1.0, .024, -2.05), (.6, .024, -1.6), (1.6, .024, -1.25)], .022, 5, 6, Y), "satin")
    p.done()


MAKERS = {"wall_lamp": wall_lamp, "seed_trays": seed_trays, "watering_can": watering_can, "bean_wall": bean_wall, "planter": planter, "f1": f1,
          "front_desk": front_desk, "hotel_window": hotel_window, "armchair": armchair, "towel_shelf": towel_shelf, "key_cabinet": key_cabinet,
          "hotel_sign": hotel_sign, "f2": f2,
          "trunk_wall": trunk_wall, "luggage_desk": luggage_desk, "tips_jar": tips_jar, "bell_case": bell_case, "f3": f3,
          "padded_door": padded_door, "music_stands": music_stands, "instrument_cases": instrument_cases, "f4": f4,
          "aerial": aerial, "radio_bench": radio_bench, "headphones": headphones, "f5": f5}

if __name__ == "__main__":
    faults = 0
    for name in [a for a in sys.argv[1:] if a in MAKERS] or MAKERS:
        try:
            MAKERS[name]()
        except AssertionError as fault:
            print("FAULT", name, str(fault)[:200])
            faults += 1
    sys.exit(1 if faults else 0)
