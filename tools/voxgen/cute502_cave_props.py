"""Props of the caves, mines and ruins for the cute look, written to assets/voxels_cute/cave_<id>.glb.
One family: worn painted metal and old wood in big shapes. A thing the player can use carries one
lit accent; scenery carries none. A part that moves is modelled around its own joint, and
scripts/world/cave_props.gd holds the joints.
Run: python tools/voxgen/cute502_cave_props.py [id ...]"""
from math import atan2
from prop497_kit import *

RED, SUN, MINT, ICE_BLUE = "#FF5A3C", "#FFC93F", "#5CF0C8", "#CDEBFA"
PAINT, PAINT_DARK = "#4FA7A2", "#2F6F72"
RUST, IRON, PALE = "#B0623A", "#5E6E76", "#E9E2CF"
SIGHT = unit(A([.62, .60, .50]))  # toward the camera, for the light painted into lit parts


def lit(p, color, shape, part="body"):
    """Lit paint has no shading of its own, so its roundness is painted in."""
    p.put(color, shape, "glow", part, lambda pos, nor: .66 + .34 * (nor @ SIGHT).clip(0, 1))


def dusty(low, high):
    """Dust and wear: the paint darkens a little toward the floor."""
    return lambda pos, nor: .74 + .26 * ((pos[:, 1] - low) / (high - low)).clip(0, 1)**.7


def slab(p, color, c, size, r=.03, finish="satin", seg=2, part="body", rot=I3, wear=None):
    p.put(color, rbox(c, size, r, rot, seg), finish, part, wear)


def rivets(p, points, r=.016, rot=FRONT, color=BRASS, part="body"):
    for q in points:
        p.lathe(color, [(0, 0), (r, 0), (r * .8, r * .7), (0, r)], q, rot, 7, "metal", 0, part)


def chips(p, spots, part="body"):
    """Bare metal where the paint has gone: (center, size) of thin flakes."""
    for c, size in spots:
        p.put(RUST, rbox(c, size, min(size) * .45), "cloth", part)


def bolt_feet(p, w, d, h=.05, color=IRON, inset=.0):
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(color, (sx * (w / 2 - .05 - inset), h / 2, sz * (d / 2 - .05 - inset)), (.10, h, .10), .015, "metal", vary=.05)


def latch(p, at, r=.075, part="body"):
    """The mark of a cache: a brass ring round a lit keyhole plate."""
    at = A(at, float)
    p.lathe(BRASS, [(0, 0), (r * 1.25, 0), (r * 1.25, .018), (r, .032), (0, .032)], at, FRONT, 18, "metal", part=part)
    lit(p, SUN, turn(crisp([(0, 0), (r * .86, 0), (r * .8, .014), (0, .018)]), 16, FRONT, at + Z * .026), part)
    p.put(INK, ball(at + A([0, r * .18, .044]), (r * .24, r * .24, .008), 5, 10), "satin", part)
    p.box(INK, at + A([0, -r * .22, .044]), (r * .24, r * .62, .012), .003, "satin", part=part)


def strap(p, x, w, path, wide=.07, thick=.018, color=BRASS, finish="metal", part="body"):
    """A band over a chest: `path` is (y, z) from the back foot over the lid to the front foot."""
    for (y0, z0), (y1, z1) in zip(path[:-1], path[1:]):
        a, b = A([x, y0, z0]), A([x, y1, z1])
        long = np.linalg.norm(b - a)
        turn_x = turned(-atan2(b[1] - a[1], b[2] - a[2]), 0)
        p.box(color, (a + b) / 2, (wide, thick, long + thick * .7), .007, finish, turn_x, part=part)


# --- Caches -----------------------------------------------------------------------------

def cache_a():
    """A painted strongbox: a rounded lid, two brass straps, a lit keyhole."""
    p = Prop("cave_cache_a", 1)
    bolt_feet(p, .84, .52, .06)
    slab(p, PAINT, (0, .235, 0), (.84, .37, .50), .045, wear=dusty(.05, .4))
    slab(p, PAINT_DARK, (0, .425, 0), (.88, .045, .54), .018)
    slab(p, "#5DBBB4", (0, .505, -.005), (.84, .15, .50), .065, seg=4)
    path = [(.06, -.262), (.50, -.262), (.578, -.19), (.592, 0), (.578, .18), (.50, .253), (.06, .262)]
    for x in (-.27, .27):
        strap(p, x, .07, path)
        rivets(p, [(x, y, .270) for y in (.12, .23, .34)], .014)
    slab(p, SLATE, (0, .375, .258), (.24, .23, .035), .015, "metal")
    latch(p, (0, .37, .264), .082)
    for s in (-1, 1):
        p.put(IRON, pipe([(s * .42, .24, -.10), (s * .443, .30, -.10), (s * .443, .30, .10), (s * .42, .24, .10)], .013, 3, 6, X), "metal")
        for sz in (-.24, .24):
            slab(p, IRON, (s * .41, .235, sz), (.055, .37, .055), .015, "metal", 1)
    chips(p, [((-.10, .16, .251), (.09, .035, .006)), ((-.06, .13, .251), (.05, .03, .006)), ((.13, .085, .251), (.07, .025, .006)), ((-.05, .578, .10), (.10, .008, .05))])
    p.write(6000, (1, 1, .95))


def cache_b():
    """A violet chest, so it is no crate in the dark, with a barrel lid, iron corners and the same lit keyhole."""
    p = Prop("cave_cache_b", 2)
    p.planks("#8A7FCB", (-.41, .41), (.04, .36), (-.24, .25), X, 6, .05, .010, .016, .10, 0)
    slab(p, "#6A60A8", (0, .05, 0), (.86, .07, .54), .02)
    n = 7
    for k in range(n):
        a = pi * (k + .5) / n
        slab(p, "#A79CE4" if k % 2 else "#968BD6", (0, .36 + .205 * sin(a), .235 * cos(a)), (.82, .035, .118), .012, "satin", 1, rot=turned(pi / 2 - a, 0))
    for s in (-1, 1):
        a = np.linspace(0, pi, 9)
        pts = [(.36 + .20 * sin(t), .235 * cos(t)) for t in a]
        for (y0, z0), (y1, z1) in zip(pts[:-1], pts[1:]):
            p.put("#6A60A8", plate(A([(0, 0), (z0, y0 - .36), (z1, y1 - .36)]), -.01, .01, .004, turned(pi / 2), (s * .395, .36, 0)), "satin")
    path = [(.05, -.262), (.36, -.262)] + [(.36 + .235 * sin(t), .262 * cos(t)) for t in np.linspace(pi, 0, 9)][1:] + [(.05, .268)]
    for x in (-.36, 0, .36):
        strap(p, x, .075, path, .075, .016, IRON if x else BRASS)
        rivets(p, [(x, y, .276) for y in (.10, .20)], .014, color=PALE)
    slab(p, SLATE, (0, .33, .272), (.23, .21, .03), .015, "metal")
    latch(p, (0, .33, .274), .080)
    p.write(6000, (1, 1, .95))


def cache_c():
    """A field trunk: cream paint, coral corners, a carrying bar on top and the lit keyhole."""
    p = Prop("cave_cache_c", 3)
    bolt_feet(p, .84, .54, .05)
    slab(p, CREAM, (0, .24, 0), (.84, .38, .50), .035, wear=dusty(.05, .42))
    slab(p, CREAM, (0, .505, 0), (.84, .12, .50), .04, seg=3)
    slab(p, TEAL_DARK, (0, .438, 0), (.866, .026, .526), .01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for y, h in ((.10, .13), (.515, .125)):
                slab(p, CORAL, (sx * .375, y, sz * .208), (.13, h, .12), .03, "satin", 2)
    for y in (.20, .27, .34):
        for x in (-.20, .20):
            slab(p, "#D8C79C", (x, y, .252), (.17, .028, .016), .007, "satin", 1)
    p.put(IRON, pipe([(-.16, .56, 0), (-.14, .598, 0), (.14, .598, 0), (.16, .56, 0)], .017, 4, 7, Z), "metal")
    for s in (-1, 1):
        slab(p, IRON, (s * .16, .568, 0), (.05, .02, .07), .008, "metal", 1)
        slab(p, BRASS, (s * .20, .44, .258), (.06, .11, .026), .01, "metal", 2)
    slab(p, SLATE, (0, .385, .256), (.22, .22, .032), .015, "metal")
    latch(p, (0, .38, .260), .080)
    chips(p, [((.30, .515, .272), (.05, .04, .006)), ((-.28, .13, .252), (.06, .05, .006))])
    p.write(6000, (1, 1, .96))


# --- Things to pull, turn and press ------------------------------------------------------

def lever():
    """A slotted post. `handle` hangs on the joint (0, .60, -.04): a bar with a red ball, up or down."""
    p = Prop("cave_lever", 4)
    slab(p, SLATE, (0, .035, 0), (.30, .07, .30), .022, "metal")
    slab(p, IRON, (0, .09, -.02), (.25, .05, .24), .018, "metal")
    for s in (-1, 1):  # Two cheeks with the slot between them.
        slab(p, PAINT, (s * .088, .54, -.10), (.075, .88, .10), .024, wear=dusty(.1, .7))
        slab(p, BRASS, (s * .088, .60, -.048), (.082, .16, .022), .009, "metal", 1)
        rivets(p, [(s * .088, y, -.051) for y in (.20, .32, .88)], .015)
        p.lathe(BRASS, [(0, 0), (.042, 0), (.042, .012), (.030, .022), (0, .024)], (s * .122, .60, -.085), SIDE if s > 0 else turned(pi) @ SIDE, 14, "metal")
    slab(p, INK, (0, .54, -.115), (.11, .86, .05), .01)
    slab(p, "#5DBBB4", (0, .975, -.10), (.27, .05, .125), .022, wear=None)
    lit(p, SUN, plate([(-.034, .035), (.034, .035), (0, -.03)], -.01, .012, .004, I3, (0, .165, -.086)))
    chips(p, [((-.088, .43, -.050), (.03, .07, .006)), ((.09, .74, -.050), (.035, .04, .006))])
    p.put(STEEL, rod((0, -.05, 0), (0, .27, 0), .022, .018, 10), "metal", "handle")
    p.lathe(BRASS, [(0, -.06), (.045, -.06), (.045, .06), (0, .06)], (0, 0, 0), SIDE, 14, "metal", part="handle")
    p.lathe(IRON, [(0, .255), (.032, .255), (.036, .275), (.030, .295), (0, .295)], sides=12, finish="metal", part="handle")
    lit(p, RED, ball((0, .345, 0), (.085, .085, .085), 11, 18), "handle")
    p.write(6000)


def fan_switch():
    """The same post for a fan: a small caged fan on its head. Same joint."""
    p = Prop("cave_fan_badge", 5)
    p.lathe(IRON, [(0, 0), (.05, 0), (.045, .03), (0, .03)], sides=12, finish="metal")
    p.put(PALE, hoop((0, .055, 0), .125, .016, n=26, sides=7), "satin")
    for k in range(3):
        a = k * 2 * pi / 3
        grid = [[A([(.028 + .082 * u) * cos(a + v * (.35 + .5 * u)), .055 + .022 * v, (.028 + .082 * u) * sin(a + v * (.35 + .5 * u))]) for v in np.linspace(-1, 1, 7)] for u in np.linspace(0, 1, 6)]
        p.put(PALE, cloth(A(grid), .008), "satin")
    p.lathe(BRASS, [(0, .03), (.032, .03), (.032, .075), (.02, .088), (0, .09)], sides=12, finish="metal")
    p.write(6000)


def valve():
    """A pipe stand. `wheel` turns on the joint (0, .60, .035), leaning 45 degrees to the viewer;
    the lit spoke shows how far round it is against the pips on the collar."""
    p = Prop("cave_valve", 6)
    p.lathe(IRON, [(0, 0), (.165, 0), (.165, .03), (.15, .045), (.085, .05), (.085, .10), (0, .10)], sides=20, finish="metal")
    for k in range(6):
        a = k * pi / 3 + .3
        p.lathe(BRASS, [(0, 0), (.018, 0), (.016, .016), (0, .018)], (.128 * cos(a), .043, .128 * sin(a)), I3, 6, "metal", 0)
    p.lathe(PAINT, [(0, .08), (.072, .08), (.072, .40), (.10, .41), (.10, .46), (.078, .47), (.07, .50), (0, .52)], sides=18, tint=dusty(.0, .4))
    for y in (.16, .30):
        p.lathe(BRASS, [(.07, y - .02), (.088, y - .018), (.088, y + .018), (.07, y + .02)], sides=18, finish="metal")
    p.put(PAINT, pipe([(-.05, .24, 0), (-.13, .24, 0), (-.175, .19, 0), (-.175, .06, 0), (-.175, .0, 0)], .042, 5, 10, Z), "satin")
    p.lathe(IRON, [(0, 0), (.062, 0), (.062, .03), (0, .03)], (-.175, 0, 0), I3, 12, "metal")
    lean = turned(pi / 4, 0)
    at = A([0, .60, .035])
    p.lathe(IRON, [(0, -.17), (.05, -.17), (.05, -.06), (.095, -.055), (.095, -.03), (0, -.03)], at, lean, 16, "metal")
    p.put(TEAL_DARK, turn(crisp([(0, -.052), (.150, -.052), (.150, -.040), (0, -.036)]), 24, lean, at), "satin")
    # The wheel, flat round its own axle (y); the game leans it.
    p.put(CORAL, hoop((0, .02, 0), .180, .025, n=30, sides=8), "gloss", "wheel")
    for k in range(1, 5):
        a = k * 2 * pi / 5
        p.put(CORAL, rod((.03 * sin(a), .02, .03 * -cos(a)), (.17 * sin(a), .02, .17 * -cos(a)), .017, .015, 8), "gloss", "wheel")
    lit(p, SUN, rod((0, .022, -.03), (0, .022, -.175), .021, .021, 9), "wheel")
    lit(p, SUN, ball((0, .03, -.180), (.040, .036, .036), 8, 12), "wheel")
    p.lathe(BRASS, [(0, -.03), (.042, -.03), (.046, .035), (.030, .052), (0, .055)], sides=14, finish="metal", part="wheel")
    p.write(6000)


def plate_prop():
    """A floor plate in a frame. `top` rides on the joint (0, .05, 0) and drops when pressed; the
    four `clips` lie over its corners once it is held down."""
    p = Prop("cave_plate", 7)
    for s in (-1, 1):
        slab(p, SLATE, (0, .025, s * .645), (1.40, .05, .11), .018, "metal", 2)
        slab(p, SLATE, (s * .645, .025, 0), (.11, .05, 1.20), .018, "metal", 2)
        for t in (-1, 1):
            p.lathe(BRASS, [(0, 0), (.034, 0), (.030, .012), (0, .014)], (s * .64, .048, t * .64), I3, 10, "metal")
    slab(p, INK, (0, .006, 0), (1.24, .012, 1.24), .005, "satin", 1)
    slab(p, PALE, (0, 0, 0), (1.14, .05, 1.14), .022, "satin", 3, "top")
    for k in range(4):
        a = k * pi / 2 + pi / 4
        rot = turned(a)
        lit(p, SUN, rbox(rot @ A([0, .026, .52]), (.34, .012, .055), .005, rot), "top")
    # Two boot prints say what it is for.
    for s in (-1, 1):
        p.put(TEAL_DARK, ball((s * .15, .024, -.10), (.095, .012, .150), 5, 16), "satin", "top")
        p.put(TEAL_DARK, ball((s * .15, .024, .165), (.075, .012, .080), 5, 14), "satin", "top")
        for z in (-.18, -.11, -.04):
            p.box(PALE, (s * .15, .037, z), (.13, .006, .022), .002, part="top")
    for x in np.linspace(-.42, .42, 4):
        for z in (-.42, .42):
            p.lathe(STEEL, [(0, 0), (.026, 0), (.02, .012), (0, .014)], (x, .024, z), I3, 7, "metal", 0, "top")
    for k in range(4):
        rot = turned(k * pi / 2 + pi / 4)
        p.put(CORAL, rbox(rot @ A([0, .062, .74]), (.20, .028, .30), .012, rot, 2), "satin", "clips")
        p.lathe(BRASS, [(0, 0), (.035, 0), (.030, .018), (0, .020)], rot @ A([0, .074, .80]), I3, 10, "metal", 0, "clips")
    p.write(6000)


def pair_switch():
    """One of two switches: a plunger with a wide grip on the joint (0, .80, 0). Two pegs on its
    plate, one lit, say that somebody else has to hold the other."""
    p = Prop("cave_switch", 8)
    slab(p, SLATE, (0, .035, 0), (.30, .07, .30), .022, "metal")
    slab(p, CREAM, (0, .37, 0), (.22, .60, .20), .035, wear=dusty(.05, .6))
    slab(p, CORAL, (0, .655, 0), (.27, .07, .25), .025)
    slab(p, CORAL, (0, .115, 0), (.25, .06, .23), .02)
    p.lathe(BRASS, [(0, .685), (.06, .685), (.056, .715), (.036, .72), (0, .72)], sides=16, finish="metal")
    slab(p, SLATE, (0, .42, .104), (.17, .26, .02), .009, "metal")
    for s in (-1, 1):
        q = A([s * .042, .40, .118])
        put = (lambda c, sh: lit(p, SUN, sh)) if s < 0 else (lambda c, sh: p.put(STEEL, sh, "metal"))
        put(0, ball(q + A([0, .072, 0]), (.027, .027, .014), 7, 12))
        put(0, rbox(q + A([0, -.01, 0]), (.052, .10, .022), .010, I3, 2))
    p.put(STEEL, rod((0, -.30, 0), (0, .12, 0), .026, .026, 10), "metal", "plunger")
    p.put(IRON, rod((-.125, .145, 0), (.125, .145, 0), .024, .024, 12), "metal", "plunger")
    for s in (-1, 1):
        lit(p, RED, rod((s * .035, .145, 0), (s * .145, .145, 0), .042, .042, 14), "plunger")
    p.lathe(BRASS, [(0, .09), (.045, .09), (.045, .19), (0, .195)], sides=12, finish="metal", part="plunger")
    p.write(6000)


def breaker():
    """A fuse cabinet on legs. `arm` throws on the joint (.0, .86, .075): down is off, up is on;
    the `sign` slides behind the window on the joint (0, 1.215, .10)."""
    p = Prop("cave_breaker", 9)
    for s in (-1, 1):
        slab(p, IRON, (s * .20, .25, -.05), (.07, .50, .07), .015, "metal", 1)
        slab(p, SLATE, (s * .20, .02, -.02), (.14, .04, .22), .012, "metal")
    slab(p, PAINT, (0, .89, -.05), (.58, .86, .20), .035, wear=dusty(.3, .9))
    slab(p, PAINT_DARK, (0, .89, .052), (.50, .78, .020), .010)
    slab(p, "#5DBBB4", (0, 1.325, -.045), (.60, .05, .23), .02)
    slab(p, INK, (0, .84, .066), (.13, .50, .016), .007)
    for s in (-1, 1):
        slab(p, BRASS, (s * .080, .84, .070), (.022, .50, .020), .006, "metal", 1)
        for y in (.62, 1.06):  # The copper jaws the arm lands in.
            slab(p, "#D98A4E", (s * .046, y, .082), (.020, .07, .040), .006, "metal", 1)
        rivets(p, [(s * .225, y, .060) for y in (.54, .80, 1.24)], .015)
    for k, y in enumerate((.60, .74, .88, 1.02)):
        p.lathe(PALE, [(0, 0), (.034, 0), (.034, .025), (.024, .035), (0, .036)], (.175, y, .06), FRONT, 10, "satin")
        p.box(INK, (.175, y, .098), (.036, .010, .006), .002)
    slab(p, SUN, (-.175, .70, .064), (.11, .16, .010), .005, "satin", 1)
    p.put(INK, plate([(-.022, .0), (.020, .055), (.004, .006)], 0, .006, .001, I3, (-.175, .70, .068)), "satin")
    p.put(INK, plate([(.022, .0), (-.020, -.055), (-.004, -.006)], 0, .006, .001, I3, (-.175, .70, .068)), "satin")
    slab(p, INK, (0, 1.215, .062), (.24, .10, .012), .005)
    for y in (1.158, 1.272):
        slab(p, BRASS, (0, y, .068), (.28, .018, .022), .006, "metal", 1)
    for x in (-.14, .14):
        p.put(IRON, pipe([(x, .47, -.06), (x, .30, -.06), (x * .8, .16, -.05), (x * .8, 0, -.05)], .022, 4, 8, Z), "metal")
    chips(p, [((-.225, .96, .061), (.05, .09, .006)), ((-.18, 1.28, .062), (.08, .03, .006))])
    # The arm points up from its joint; the game turns it down.
    for s in (-1, 1):
        slab(p, "#D98A4E", (s * .046, .10, 0), (.014, .25, .030), .005, "metal", 1, "arm")
    p.lathe(BRASS, [(0, -.075), (.032, -.075), (.032, .075), (0, .075)], (0, 0, 0), SIDE, 12, "metal", part="arm")
    lit(p, RED, rod((-.095, .235, .012), (.095, .235, .012), .036, .036, 14), "arm")
    # On: a lit bar and tick marks. It is only there once the breaker is thrown.
    lit(p, MINT, rbox((0, 0, -.026), (.20, .066, .012), .005, I3, 2), "sign")
    p.write(6000, (.99, 1, .985))


def keypad():
    """A keypad on a post. `ask` (three dashes) and `ok` (a tick) take turns on its lit window."""
    p = Prop("cave_keypad", 10)
    slab(p, SLATE, (0, .025, 0), (.30, .05, .20), .018, "metal")
    slab(p, IRON, (0, .35, -.03), (.10, .64, .08), .025, "metal", wear=dusty(0, .6))
    p.put(INK, pipe([(.03, .05, .02), (.075, .20, .02), (.06, .45, .02), (.02, .68, .0)], .012, 4, 6, Z), "satin")
    lean = turned(-.32, 0)

    def on(q):
        return A([0, .88, -.012]) + lean @ A(q, float)
    slab(p, CREAM, on((0, 0, -.01)), (.40, .50, .09), .035, rot=lean, wear=dusty(.5, 1))
    slab(p, TEAL_DARK, on((0, 0, .036)), (.345, .445, .012), .005, rot=lean)
    slab(p, INK, on((0, .145, .044)), (.29, .115, .012), .005, rot=lean)
    for r in range(4):
        for c in range(3):
            q = on(((c - 1) * .098, .045 - r * .070, .046))
            col = CORAL if (r, c) == (3, 0) else TEAL if (r, c) == (3, 2) else PALE
            p.put(col, rbox(q, (.074, .050, .026), .010, lean, 2), "satin")
    for s in (-1, 1):
        rivets(p, [on((s * .182, y, .034)) for y in (-.225, .225)], .012, lean @ FRONT)
    for k in (-1, 0, 1):
        p.put(SUN, rbox((k * .082, 0, 0), (.054, .024, .008), .003), "glow", "ask")
    p.put(MINT, rbox((-.030, -.012, 0), (.026, .062, .008), .003, turned(.78, 2)), "glow", "ok")
    p.put(MINT, rbox((.022, .004, 0), (.026, .105, .008), .003, turned(-.62, 2)), "glow", "ok")
    p.write(6000)


def jack():
    """The bulkhead heaver: a bottle jack. `ram` climbs on the joint (0, .56, 0) with every heave;
    `bar` pumps on the joint (0, .34, .07)."""
    p = Prop("cave_jack", 11)
    slab(p, SLATE, (0, .035, 0), (.30, .07, .30), .022, "metal")
    p.lathe(CORAL, [(0, .06), (.118, .06), (.118, .10), (.108, .12), (.108, .46), (.095, .50), (.072, .52), (.072, .56), (0, .56)], sides=22, tint=dusty(0, .5))
    for y in (.17, .43):
        p.lathe(BRASS, [(.10, y - .018), (.120, y - .016), (.120, y + .016), (.10, y + .018)], sides=22, finish="metal")
    p.box(INK, (.0, .27, .105), (.075, .11, .018), .006)
    for k in range(3):
        p.box(PALE, (0, .24 + k * .03, .116), (.05, .008, .006), .002)
    slab(p, IRON, (0, .34, .100), (.10, .07, .06), .012, "metal")
    # Five rings on the ram count the heaves.
    p.lathe(STEEL, [(0, -.36), (.052, -.36), (.052, .05), (0, .05)], sides=16, finish="metal", part="ram")
    for k in range(5):
        lit(p, SUN, turn(crisp([(.045, -.035 - k * .062), (.058, -.033 - k * .062), (.058, -.012 - k * .062), (.045, -.010 - k * .062)]), 16), "ram")
    p.lathe(IRON, [(0, .04), (.09, .04), (.115, .07), (.115, .10), (0, .10)], sides=18, finish="metal", part="ram")
    for k in range(8):
        a = k * pi / 4
        p.box(IRON, (.085 * cos(a), .108, .085 * sin(a)), (.035, .022, .035), .006, "metal", part="ram")
    p.put(STEEL, rod((.145, 0, 0), (.145, .40, 0), .018, .016, 9), "metal", "bar")
    p.put(IRON, rod((-.05, 0, 0), (.150, 0, 0), .024, .024, 9), "metal", "bar")
    lit(p, RED, rod((.145, .34, 0), (.145, .46, 0), .030, .030, 12), "bar")
    p.write(6000, (.9, 1, 1))


def slate_prop():
    """A log on a reading stand. `cover` is hinged on the joint (0, .80, -.185): open while the log
    is new, shut over the page once it is read."""
    p = Prop("cave_log", 12)
    p.lathe(IRON, [(0, 0), (.15, 0), (.15, .025), (.06, .05), (0, .05)], sides=20, finish="metal")
    p.lathe(WOOD, [(0, .04), (.046, .04), (.036, .20), (.036, .52), (.055, .68), (0, .70)], sides=12)
    for y in (.12, .60):
        p.lathe(BRASS, [(.035, y - .016), (.056, y - .014), (.056, y + .014), (.035, y + .016)], sides=12, finish="metal")
    slab(p, WOOD_DARK, (0, .725, 0), (.30, .05, .24), .015)
    slab(p, TEAL_DARK, (0, .770, 0), (.50, .045, .40), .018)
    lit(p, "#FFE7A8", rbox((0, .795, .005), (.42, .014, .32), .005))
    for k, w in enumerate((.30, .34, .26, .32, .18)):
        p.box(TEAL_DARK, (-.17 + w / 2, .804, -.105 + k * .054), (w, .005, .018), .002)
    # The cover reaches forward from its hinge; the game stands it up.
    slab(p, CORAL, (0, .012, .185), (.50, .026, .38), .011, part="cover")
    for s in (-1, 1):
        for z in (.03, .34):
            slab(p, BRASS, (s * .215, .014, z), (.072, .036, .066), .010, "metal", 2, "cover")
        p.put(BRASS, rod((s * .10, 0, 0), (s * .20, 0, 0), .016, .016, 9), "metal", "cover")
    p.lathe(BRASS, [(0, 0), (.055, 0), (.050, .012), (0, .014)], (0, .024, .19), I3, 16, "metal", part="cover")
    p.write(6000)


def ladder():
    """A real ladder: two rails, eight rungs, hooks at the top and a lit cap on each rail."""
    p = Prop("cave_ladder", 13)
    for s in (-1, 1):
        slab(p, WOOD, (s * .285, 1.06, 0), (.075, 2.10, .085), .022, wear=dusty(0, 1.2))
        slab(p, IRON, (s * .285, .05, 0), (.095, .10, .12), .02, "metal")
        for y in (.55, 1.65):
            slab(p, BRASS, (s * .285, y, 0), (.090, .06, .100), .012, "metal")
        lit(p, SUN, rbox((s * .285, 2.135, 0), (.105, .10, .125), .03, I3, 3))
        p.put(IRON, pipe([(s * .285, 1.98, -.03), (s * .285, 2.05, -.055), (s * .285, 2.0, -.07), (s * .285, 1.90, -.07)], .016, 4, 7, X), "metal")
    for k in range(8):
        y = .20 + k * .245
        p.put(WOOD_LIT, rod((-.30, y, 0), (.30, y, 0), .030, .030, 11), "satin")
        for s in (-1, 1):
            p.lathe(BRASS, [(0, 0), (.024, 0), (.018, .012), (0, .014)], (s * .285, y, .040), FRONT, 8, "metal", 0)
    p.write(6000)


def air_tank():
    """An air bottle in a stand, with a gauge, a hose and a mask."""
    p = Prop("cave_air_tank", 14)
    slab(p, SLATE, (0, .03, 0), (.46, .06, .46), .02, "metal")
    p.lathe(ICE_BLUE, [(0, .05), (.170, .05), (.180, .08), (.180, .74), (.165, .83), (.12, .90), (.06, .935), (0, .94)], (0, 0, -.02), sides=26, finish="gloss", tint=dusty(-.2, .4))
    p.lathe(TEAL, [(.179, .56), (.184, .562), (.184, .698), (.179, .70)], (0, 0, -.02), sides=26)
    for y in (.20, .47):
        p.lathe(BRASS, [(.178, y - .022), (.194, y - .02), (.194, y + .02), (.178, y + .022)], (0, 0, -.02), sides=26, finish="metal")
    p.lathe(BRASS, [(0, .93), (.05, .93), (.05, .98), (.03, .99), (.03, 1.04), (0, 1.04)], (0, 0, -.02), sides=14, finish="metal")
    p.put(CORAL, hoop((0, 1.065, -.02), .075, .018, n=20, sides=7), "gloss")
    for k in range(3):
        a = k * 2 * pi / 3
        p.put(CORAL, rod((0, 1.065, -.02), (.075 * cos(a), 1.065, -.02 + .075 * sin(a)), .012, sides=7), "gloss")
    at = A([0, .345, .165])
    p.lathe(BRASS, [(0, 0), (.088, 0), (.088, .03), (.076, .040), (0, .040)], at, FRONT, 22, "metal")
    lit(p, MINT, turn([(0, .0), (.070, .0), (.066, .008), (0, .010)], 20, FRONT, at + Z * .036))
    p.put(INK, rod(at + A([-.004, -.010, .050]), at + A([.040, .036, .050]), .008, .003, 6), "satin")
    hose = [(.04, .96, -.02), (.13, .97, .02), (.205, .86, .08), (.205, .60, .12), (.205, .36, .13), (.18, .20, .14), (.10, .13, .19)]
    p.put(INK, pipe(hose, .020, 5, 8, X), "satin")
    p.put(CORAL, ball((.055, .125, .185), (.075, .065, .040), 8, 14), "gloss")
    # A big plus for air, on the shoulder band.
    p.box(PALE, (0, .63, .163), (.10, .034, .012), .005, seg=2)
    p.box(PALE, (0, .63, .163), (.034, .10, .012), .005, seg=2)
    p.write(6000)


def map_terminal():
    """A map desk: a leaning screen with the tunnels lit on it, and a shelf of keys."""
    p = Prop("cave_map_terminal", 15)
    slab(p, SLATE, (0, .03, 0), (.86, .06, .28), .02, "metal")
    for s in (-1, 1):
        slab(p, IRON, (s * .30, .15, -.03), (.09, .22, .10), .02, "metal")
    slab(p, PAINT, (0, .46, -.055), (.94, .52, .15), .045, seg=3, wear=dusty(.1, .7))
    slab(p, INK, (0, .49, .022), (.80, .38, .02), .009)
    slab(p, PAINT_DARK, (0, .245, .06), (.86, .05, .16), .02)
    for x in np.linspace(-.32, .32, 7):
        p.put(PALE if abs(x) > .01 else CORAL, rbox((x, .277, .075), (.075, .024, .065), .010, I3, 2), "satin")

    def line(points, w=.020, color=MINT):
        for (x0, y0), (x1, y1) in zip(points[:-1], points[1:]):
            a, b = A([x0, y0, .034]), A([x1, y1, .034])
            p.put(color, rbox((a + b) / 2, (abs(x1 - x0) + w, abs(y1 - y0) + w, .006), .002), "glow")
    line([(-.33, .36), (-.33, .56), (-.17, .56), (-.17, .43), (.02, .43), (.02, .62), (.20, .62), (.20, .40), (.34, .40)])
    line([(-.17, .56), (-.17, .64), (-.06, .64)])
    line([(.20, .50), (.33, .50), (.33, .60)])
    p.put(SUN, rbox((.02, .43, .040), (.05, .05, .010), .004), "glow")
    p.put(RED, rbox((-.33, .36, .040), (.05, .05, .010), .004, turned(.785, 2)), "glow")
    for s in (-1, 1):
        rivets(p, [(s * .435, y, .020) for y in (.30, .66)], .016)
        slab(p, BRASS, (s * .455, .46, -.055), (.03, .30, .165), .012, "metal")
    p.put(IRON, rod((.36, .70, -.06), (.36, .72, -.06), .02), "metal")
    chips(p, [((-.30, .712, .015), (.12, .012, .012)), ((.22, .247, .139), (.09, .02, .006))])
    p.write(6000)


# --- Beam, bridge and thaw ----------------------------------------------------------------

def heater():
    """A stove to carry: a round grille with lit bars, a handle over the top."""
    p = Prop("cave_heater", 16)
    bolt_feet(p, .54, .50, .06, inset=.02)
    slab(p, CORAL, (0, .235, -.01), (.54, .36, .46), .085, seg=4, wear=dusty(.0, .35))
    slab(p, CREAM, (0, .235, .215), (.44, .27, .03), .013, seg=2)
    slab(p, INK, (0, .235, .228), (.37, .205, .02), .008)
    for k in range(4):
        lit(p, "#FF9A33", rod((-.155, .165 + k * .047, .243), (.155, .165 + k * .047, .243), .014, sides=8))
    for x in (-.12, 0, .12):
        p.put(STEEL, rod((x, .135, .262), (x, .335, .262), .009, sides=6), "metal")
    for s in (-1, 1):
        p.lathe(BRASS, [(0, 0), (.036, 0), (.036, .02), (0, .022)], (s * .262, .32, -.01), SIDE if s > 0 else turned(pi) @ SIDE, 12, "metal")
        for z in np.linspace(-.13, .11, 5):
            slab(p, "#B9523C", (s * .268, .21, z), (.012, .13, .022), .005, "satin", 1)
    p.put(IRON, pipe([(-.272, .32, -.01), (-.265, .42, -.01), (-.15, .478, -.01), (.15, .478, -.01), (.265, .42, -.01), (.272, .32, -.01)], .015, 5, 8, Z), "metal")
    p.put(WOOD, rod((-.12, .478, -.01), (.12, .478, -.01), .028, sides=12), "satin")
    for z in (-.12, -.04, .04):
        slab(p, INK, (0, .417, z), (.30, .010, .026), .004, "satin", 1)
    p.write(6000, (1, 1, .945))


def beam_lamp():
    """The lamp that throws the beam, looking along +Z; the game turns it to its own way."""
    p = Prop("cave_beam_lamp", 17)
    for k in range(3):
        a = k * 2 * pi / 3 + pi / 2
        foot = A([.215 * cos(a), 0, .215 * sin(a)])
        p.put(WOOD, rod(foot + Y * .015, (0, .47, 0), .026, .022, 9), "satin")
        p.lathe(IRON, [(0, 0), (.034, 0), (.034, .03), (0, .035)], foot, I3, 9, "metal", 0)
    p.put(BRASS, hoop((0, .20, 0), .125, .010, n=20, sides=6), "metal")
    p.lathe(IRON, [(0, .43), (.055, .43), (.055, .50), (0, .52)], sides=14, finish="metal")
    at = A([0, .64, -.02])
    p.lathe(PAINT, [(0, -.19), (.07, -.185), (.125, -.13), (.150, -.03), (.150, .11), (0, .11)], at, FRONT, 24)
    p.lathe(BRASS, [(.140, .09), (.172, .095), (.172, .15), (.158, .175), (.140, .17)], at, FRONT, 24, "metal")
    lit(p, "#FFF0A8", ball(at + Z * .125, (.145, .145, .07), 9, 22))
    for z in (-.10, -.04, .02):
        p.lathe(PAINT_DARK, [(.14, z - .010), (.160, z - .008), (.160, z + .008), (.14, z + .010)], at, FRONT, 24)
    slab(p, PAINT_DARK, (0, .805, .03), (.18, .02, .20), .008)
    for s in (-1, 1):
        p.lathe(BRASS, [(0, 0), (.032, 0), (.032, .02), (0, .024)], at + A([s * .148, 0, 0]), SIDE if s > 0 else turned(pi) @ SIDE, 10, "metal")
        slab(p, IRON, (s * .172, .575, -.02), (.018, .17, .045), .006, "metal", 1)
    slab(p, IRON, (0, .492, -.02), (.36, .02, .05), .007, "metal", 1)
    p.write(6000, (1, 1, 1))


def mirror():
    """A dish mirror on a stand. `head` turns on the joint (0, .62, 0): its glass and its lit
    pointer look along the way the light leaves."""
    p = Prop("cave_mirror", 18)
    p.lathe(IRON, [(0, 0), (.215, 0), (.215, .03), (.19, .055), (.075, .065), (0, .07)], sides=24, finish="metal")
    p.lathe(PAINT, [(0, .05), (.055, .05), (.042, .14), (.042, .26), (.075, .30), (.075, .335), (0, .335)], sides=16, tint=dusty(0, .3))
    for k in range(4):  # The four ways it can look.
        a = k * pi / 2
        p.box(BRASS, (.165 * sin(a), .056, .165 * cos(a)), (.05, .022, .05), .008, "metal")
    p.lathe(BRASS, [(0, -.285), (.062, -.285), (.062, -.25), (.03, -.24), (.03, -.18), (0, -.18)], sides=14, finish="metal", part="head")
    for s in (-1, 1):
        p.put(IRON, pipe([(0, -.215, 0), (s * .16, -.19, 0), (s * .235, -.08, 0), (s * .235, .02, 0)], .016, 5, 8, Z), "metal", "head")
        p.lathe(BRASS, [(0, 0), (.030, 0), (.030, .016), (0, .018)], (s * .225, .01, 0), SIDE if s > 0 else turned(pi) @ SIDE, 10, "metal", 0, "head")
    p.lathe(CORAL, [(0, -.045), (.175, -.040), (.212, -.02), (.218, .012), (.205, .032), (.185, .030)], (0, .01, 0), FRONT, 30, "gloss", part="head")
    p.lathe("#EAF7FF", [(.190, .026), (.12, .016), (0, .010)], (0, .01, 0), FRONT, 30, "gloss", 0, "head", lambda pos, nor: .80 + .20 * ((pos[:, 0] + pos[:, 1]) * 9 % 1 < .45))
    # The pointer: a stem and an arrow, read from above.
    p.put(STEEL, rod((0, -.225, .03), (0, -.225, .34), .013, sides=7), "metal", "head")
    lit(p, SUN, plate([(-.095, 0), (0, .15), (.095, 0)], -.018, .018, .006, FRONT @ np.diag([1, -1, -1]), (0, -.225, .32)), "head")
    p.write(6000)


def receiver():
    """The eye the beam must strike: a crystal in a cradle. `lit` replaces `dark` when it is hit."""
    p = Prop("cave_receiver", 19)
    slab(p, SLATE, (0, .035, 0), (.66, .07, .66), .025, "metal")
    p.lathe(PAINT, [(0, .06), (.24, .06), (.22, .12), (.15, .17), (.15, .22), (.20, .26), (.20, .28), (0, .28)], sides=24, tint=dusty(0, .25))
    p.lathe(BRASS, [(.19, .245), (.225, .25), (.225, .285), (.19, .29)], sides=24, finish="metal")
    for k in range(4):
        a = k * pi / 2 + pi / 4
        w = A([cos(a), 0, sin(a)])
        p.put(BRASS, pipe([w * .20 + Y * .27, w * .275 + Y * .36, w * .275 + Y * .52, w * .19 + Y * .61], .022, 5, 8, Y * .01 + X), "metal")
        p.lathe(BRASS, [(0, 0), (.03, 0), (.024, .02), (0, .024)], (w[0] * .40, .068, w[2] * .40), I3, 9, "metal", 0)
        p.box(PALE, turned(a) @ A([0, .075, .27]), (.12, .012, .05), .005, rot=turned(a))
    p.put(BRASS, hoop((0, .455, 0), .245, .014, n=30, sides=7), "metal")
    gem = [(0, -.20), (.12, -.13), (.175, 0), (.12, .13), (0, .20)]

    def cut(part, color, finish, shade):
        pos, nor, idx = turn(A(gem), 8, I3, (0, .47, 0))
        tri = pos[idx].reshape(-1, 3)
        face = np.repeat(unit(np.cross(tri[1::3] - tri[::3], tri[2::3] - tri[::3]) + 1e-9), 3, 0)
        out = np.sign((face * (tri - A([0, .47, 0]))).sum(1))[:, None]
        face = face * np.where(out == 0, 1, out)
        size = np.linalg.norm(np.cross(tri[1::3] - tri[::3], tri[2::3] - tri[::3]), axis=1).repeat(3) > 1e-9
        tri, face = tri[size], face[size]
        p.put(color, (tri, face, np.arange(len(tri)).reshape(-1, 3)), finish, part, shade)
    cut("dark", "#4F9C86", "gloss", None)
    cut("lit", MINT, "glow", lambda pos, nor: .60 + .45 * (nor @ SIGHT).clip(0, 1))
    for k in range(8):
        a = k * pi / 4
        w = A([cos(a), .0, sin(a)])
        lit(p, SUN, rod(w * .275 + Y * .47, w * .335 + Y * .47, .017, .008, 7), "lit")
    p.write(6000)


def drop_ladder():
    """The head of the ladder that is let down: a hatch frame, with the ladder as `fold` stacked on
    it until it drops."""
    p = Prop("cave_drop_ladder", 20)
    for s in (-1, 1):
        slab(p, IRON, (0, .045, s * .405), (.90, .09, .09), .02, "metal")
        slab(p, IRON, (s * .405, .045, 0), (.09, .09, .74), .02, "metal")
        for t in (-1, 1):
            p.lathe(BRASS, [(0, 0), (.03, 0), (.025, .016), (0, .018)], (s * .40, .088, t * .40), I3, 9, "metal", 0)
        slab(p, SLATE, (s * .33, .13, -.36), (.07, .16, .07), .015, "metal")
    p.put(IRON, rod((-.37, .19, -.36), (.37, .19, -.36), .022, sides=10), "metal")
    slab(p, INK, (0, .010, 0), (.76, .02, .76), .005, "satin", 1)
    for k in range(3):
        y, z = .135 + k * .075, -.02 + k * .02
        for s in (-1, 1):
            slab(p, WOOD if k % 2 else WOOD_LIT, (s * .27, y, z), (.075, .055, .72), .018, part="fold")
        for j in range(5):
            p.put(WOOD_LIT if k % 2 else WOOD, rod((-.27, y, z - .28 + j * .14), (.27, y, z - .28 + j * .14), .023, sides=9), "satin", "fold")
    for z in (-.18, .20):
        slab(p, BRASS, (0, .32, z), (.64, .016, .055), .006, "metal", 1, "fold")
    lit(p, SUN, rbox((0, .345, .20), (.17, .045, .10), .018, I3, 3), "fold")
    p.write(6000)


def rungs():
    """The ladder laid over one 1.8 m cell of ledge."""
    p = Prop("cave_rungs", 21)
    for s in (-1, 1):
        slab(p, WOOD, (s * .78, .10, 0), (.16, .17, 1.80), .035)
        for z in (-.72, 0, .72):
            slab(p, IRON, (s * .78, .10, z), (.18, .19, .08), .012, "metal")
    for k in range(7):
        z = -.78 + k * .26
        p.put(WOOD_LIT, rod((-.74, .115, z), (.74, .115, z), .062, sides=12), "satin")
        for s in (-1, 1):
            p.put(BRASS, hoop((s * .56, .115, z), .066, .010, SIDE, 14, 6), "metal")
    p.write(6000)


def winch():
    """A rope drum between two cheeks. `crank` turns on the joint (.26, .55, 0), about X."""
    p = Prop("cave_winch", 22)
    slab(p, WOOD_DARK, (0, .05, 0), (.68, .10, .68), .025)
    for s in (-1, 1):
        p.put(PAINT, plate([(-.27, .08), (.27, .08), (.13, .76), (-.13, .76)], -.032, .032, .014, turned(pi / 2), (s * .205, 0, 0)), "satin", tint=dusty(0, .5))
        p.put(PAINT, plate([(-.27, .08), (.27, .08), (.13, .76), (-.13, .76)], -.032, .032, .014, turned(-pi / 2), (s * .205, 0, 0)), "satin", tint=dusty(0, .5))
        rivets(p, [(s * .205 + .033, .16, z) for z in (-.19, .19)], .018, SIDE)
        slab(p, BRASS, (s * .205, .775, 0), (.09, .05, .30), .015, "metal")
    p.put(IRON, rod((-.17, .55, 0), (.17, .55, 0), .10, sides=16), "metal")
    for k in range(7):
        p.put("#E3C58B" if k % 2 else "#D3B074", hoop((-.132 + k * .044, .55, 0), .135, .025, SIDE, 22, 6), "cloth")
    p.put("#E3C58B", pipe([(.0, .42, -.05), (.0, .30, -.16), (.0, .16, -.26), (.0, .11, -.33)], .022, 5, 7, X), "cloth")
    p.lathe(BRASS, [(0, 0), (.055, 0), (.055, .03), (0, .034)], (.235, .55, 0), SIDE, 14, "metal")
    # The crank points up from its axle; its lit grip is what you see go round.
    p.put(STEEL, rod((-.03, 0, 0), (.035, 0, 0), .028, sides=10), "metal", "crank")
    p.put(STEEL, rbox((.030, .125, 0), (.030, .30, .055), .012, I3, 2), "metal", "crank")
    lit(p, RED, rod((.032, .245, 0), (.088, .245, 0), .044, .044, 14), "crank")
    p.lathe(BRASS, [(0, 0), (.040, 0), (.034, .018), (0, .020)], (.045, 0, 0), SIDE, 12, "metal", part="crank")
    p.write(6000)


def bridge():
    """The winch's bridge over one 1.8 m cell: worn boards on two ropes."""
    p = Prop("cave_bridge", 23)
    p.planks(WOOD_LIT, (-.86, .86), (.028, .080), (-.90, .90), Z, 7, .05, .030, .016, .13, 2)
    for s in (-1, 1):
        slab(p, WOOD_DARK, (s * .62, .015, 0), (.12, .03, 1.80), .01)
        p.put("#E3C58B", rod((s * .80, .080, -.90), (s * .80, .080, .90), .026, sides=8), "cloth")
        for k in range(7):
            z = -.90 + 1.8 * (k + .5) / 7
            p.put("#C9A468", hoop((s * .80, .078, z), .034, .012, FRONT, 10, 5), "cloth")
            for x in (.56, .66):
                p.lathe(IRON, [(0, 0), (.017, 0), (.012, .008), (0, .009)], (s * x, .078, z), I3, 7, "metal", 0)
    p.write(6000, (1, .85, 1))


def sled():
    """The push sled: a loaded skid with a bar to lean on. The area's accent paints nothing here."""
    p = Prop("cave_sled", 24)
    for s in (-1, 1):
        p.put(IRON, pipe([(-.43, .13, s * .30), (-.40, .05, s * .30), (-.30, .034, s * .30), (.30, .034, s * .30), (.40, .05, s * .30), (.43, .13, s * .30)], .032, 4, 9, Z), "metal")
        for x in (-.26, .26):
            slab(p, IRON, (x, .10, s * .30), (.07, .11, .06), .012, "metal", 1)
    p.planks(WOOD, (-.42, .42), (.145, .195), (-.37, .37), X, 5, .05, .012, .014, .12, 2)
    slab(p, CORAL, (0, .40, 0), (.62, .40, .56), .045, seg=3, wear=dusty(.15, .55))
    slab(p, CREAM, (0, .405, 0), (.632, .09, .572), .018)
    for x in (-.20, .20):
        slab(p, SLATE, (x, .405, 0), (.055, .425, .590), .014, "metal")
    # An arrow each way: it slides.
    for s in (-1, 1):
        lit(p, SUN, plate([(-.065, -.055), (.065, -.055), (0, .055)], -.004, .010, .004, turned(-s * pi / 2, 2), (s * .085, .52, .285)))
        lit(p, SUN, rbox((s * .085, .607, 0), (.09, .014, .24), .006, I3, 2))
        p.put(STEEL, pipe([(s * .37, .19, -.28), (s * .415, .62, -.28), (s * .415, .70, -.20), (s * .415, .70, .20), (s * .415, .62, .28), (s * .37, .19, .28)], .022, 5, 8, X), "metal")
        p.put(WOOD, rod((s * .415, .702, -.15), (s * .415, .702, .15), .032, sides=11), "satin")
    p.write(6000, (.975, 1, 1))


def sled_pad():
    """Where the sled must end: a framed bay with four lit corners. `rail` is one meter of track
    along X, stretched by the game."""
    p = Prop("cave_sled_pad", 25)
    for s in (-1, 1):
        slab(p, SLATE, (0, .022, s * .745), (1.60, .045, .11), .015, "metal")
        slab(p, SLATE, (s * .745, .022, 0), (.11, .045, 1.40), .015, "metal")
    slab(p, "#6F5A50", (0, .008, 0), (1.42, .016, 1.42), .006, "satin", 1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            lit(p, SUN, rbox((sx * .50, .024, sz * .64), (.30, .018, .075), .007, I3, 2))
            lit(p, SUN, rbox((sx * .64, .024, sz * .50), (.075, .018, .30), .007, I3, 2))
            p.lathe(BRASS, [(0, 0), (.036, 0), (.030, .012), (0, .014)], (sx * .74, .043, sz * .74), I3, 10, "metal", 0)
    for z in (-.30, .30):
        slab(p, IRON, (0, .026, z), (1.40, .026, .055), .009, "metal", 1)
    for x in np.linspace(-.54, .54, 5):
        slab(p, WOOD_DARK, (x, .018, 0), (.10, .014, .80), .005, "satin", 1)
    slab(p, CREAM, (0, .030, 0), (.42, .016, .36), .006, "satin", 2)
    slab(p, CORAL, (0, .034, 0), (.32, .016, .26), .006, "satin", 2)
    for s in (-1, 1):
        for k in range(5):
            if s > 0:
                p.box(WOOD_DARK, (-.4 + k * .2, .010, 0), (.055, .018, .20), .005, part="rail")
        p.box(IRON, (0, .026, s * .075), (1.0, .024, .035), .008, "metal", part="rail")
    p.write(6000, (1, 1, 1))


# --- Doors ----------------------------------------------------------------------------------

def door():
    """A pressure door filling one cell, 2.0 x 1.5 x 0.8, its floor at y 0. `frost` lies over it
    while it is frozen shut."""
    p = Prop("cave_door", 26)
    for s in (-1, 1):
        slab(p, SLATE, (s * .90, .75, 0), (.20, 1.50, .80), .05, "metal", 2)
        slab(p, SUN, (s * .90, .62, .392), (.13, .62, .014), .006, "satin", 1)
        for k in range(4):
            p.box(INK, (s * .90, .37 + k * .16, .397), (.115, .055, .012), .004, rot=turned(s * .5, 2))
    slab(p, SLATE, (0, 1.41, 0), (1.90, .17, .80), .05, "metal", 2)
    slab(p, CORAL, (0, 1.488, 0), (1.52, .024, .50), .010)  # Seen from above, the door shows here.
    for k in range(-3, 4):
        slab(p, CREAM, (k * .20, 1.491, 0), (.085, .026, .40), .008, "satin", 1, rot=turned(.5))
    slab(p, IRON, (0, .035, 0), (1.70, .07, .74), .02, "metal")
    for s in (-1, 1):
        x = s * .395
        slab(p, CORAL, (x, .69, 0), (.765, 1.28, .44), .06, seg=2, wear=dusty(-.1, .9))
        slab(p, "#EC8A6C", (x, .97, .215), (.60, .52, .05), .024, seg=2)
        slab(p, "#C4583F", (x, .36, .215), (.60, .42, .05), .024, seg=2)
        for dx in (-.24, 0, .24):
            slab(p, "#D9765A", (x + dx, .36, .240), (.055, .34, .035), .014, "satin", 1)
        rivets(p, [(x + dx, y, .240) for dx in (-.255, .255) for y in (.76, 1.18)], .024)
        slab(p, BRASS, (s * .055, .66, .245), (.075, 1.05, .055), .018, "metal")
    p.lathe(IRON, [(0, 0), (.075, 0), (.075, .05), (0, .05)], (0, .80, .262), FRONT, 16, "metal")
    p.put(CREAM, hoop((0, .80, .325), .195, .030, FRONT, 28, 7), "gloss")
    for k in range(3):
        a = k * pi / 3 + .3
        w = A([cos(a), sin(a), 0]) * .19
        p.put(CREAM, rod(A([0, .80, .32]) - w, A([0, .80, .32]) + w, .020, sides=8), "gloss")
    p.lathe(BRASS, [(0, 0), (.05, 0), (.045, .03), (0, .036)], (0, .80, .325), FRONT, 12, "metal")
    chips(p, [((-.62, 1.24, .222), (.12, .06, .008)), ((.60, .10, .222), (.16, .05, .008)), ((.28, 1.27, .222), (.07, .04, .008))])
    # Frost: a crust along the top, a skin over the leaves and icicles across the front.
    q = "#E4F5FF"
    rng = np.random.default_rng(9)
    p.put(q, rbox((0, 1.49, 0), (1.98, .10, .80), .045, I3, 3), "satin", "frost")
    for k in range(13):
        x = -.90 + k * .15
        long = .20 + .42 * rng.random()
        p.put(q if k % 2 else "#BFE2F7", rod((x, 1.46, .345), (x + .01, 1.46 - long, .355), .055, .008, 7), "gloss", "frost")
    for x, y, a, b in ((-.55, .22, .34, .24), (.50, .18, .40, .20), (.10, .16, .30, .18), (-.62, .75, .20, .24), (.60, .62, .19, .30), (.0, .86, .24, .20)):
        p.put("#D3ECFB", ball((x, y, .25), (a, b, .085), 6, 12), "satin", "frost")
    for s in (-1, 1):
        p.put(q, ball((s * .82, .10, .25), (.17, .20, .13), 6, 12), "satin", "frost")
    p.write(6500, (1, 1, .99))


# --- Scenery: no accent anywhere ------------------------------------------------------------

def crate_a():
    """A slatted crate with a cross brace."""
    p = Prop("cave_crate_a", 27)
    slab(p, "#5B4232", (0, .39, 0), (.70, .70, .70), .01, "cloth", 1)
    for rot in (I3, turned(pi / 2), turned(pi), turned(-pi / 2)):
        for k in range(4):
            c = rot @ A([0, .135 + k * .175, .355])
            p.put(WOOD, rbox(c, (.70, .155, .035), .012, rot), "satin", tint=dusty(-.2, .5), vary=.12)
        for s in (-1, 1):
            p.put(WOOD_LIT, rbox(rot @ A([s * .325, .40, .378]), (.115, .76, .04), .014, rot, 2), "satin", vary=.06)
        p.put(WOOD_LIT, rbox(rot @ A([0, .40, .374]), (.085, .80, .03), .012, rot @ turned(.80, 2), 2), "satin", vary=.06)
        rivets(p, [rot @ A([s * .325, y, .398]) for s in (-1, 1) for y in (.13, .66)], .013, rot @ FRONT, IRON)
    p.planks(WOOD, (-.375, .375), (.735, .770), (-.375, .375), X, 4, .04, .014, .012, .12, 0)
    for z in (-.29, .29):
        slab(p, WOOD_LIT, (0, .782, z), (.76, .030, .09), .012)
    p.write(6000)


def crate_b():
    """An open crate of old sacks and pipe ends."""
    p = Prop("cave_crate_b", 28)
    slab(p, "#5B4232", (0, .22, 0), (.68, .38, .68), .01, "cloth", 1)
    for rot in (I3, turned(pi / 2), turned(pi), turned(-pi / 2)):
        for k in range(3):
            p.put(WOOD_DARK if k == 0 else WOOD, rbox(rot @ A([0, .10 + k * .19, .36]), (.74, .16, .036), .012, rot), "satin", vary=.12)
        for s in (-1, 1):
            p.put(WOOD_LIT, rbox(rot @ A([s * .345, .31, .35]), (.07, .60, .07), .016, rot, 2), "satin")
    for c, h, col in (((-.15, .54, -.13), (.20, .17, .19), "#C9B48A"), ((.17, .52, .13), (.18, .15, .20), "#B59C70"), ((-.14, .52, .17), (.17, .14, .15), "#D3C09A"), ((.16, .53, -.17), (.17, .16, .15), "#BDA67C")):
        p.put(col, ball(c, h, 9, 14), "cloth")
        p.put("#7E6546", hoop(A(c) + Y * h[1] * .82, .045, .016, n=12, sides=5), "cloth")
        p.put(col, ball(A(c) + Y * (h[1] + .02), (.05, .045, .05), 6, 9), "cloth")
    for x, z, t in ((.02, -.02, .10), (.07, .02, -.12)):
        a, b = A([x, .40, z]), A([x + t, .795, z - .05])
        p.put(STEEL, rod(a, b, .030, sides=10), "metal")
    p.write(6000)


def crate_c():
    """A steel-cornered case with a smaller one on its lid."""
    p = Prop("cave_crate_c", 29)
    slab(p, "#8D9A8C", (0, .27, 0), (.74, .46, .74), .04, seg=2, wear=dusty(-.1, .5))
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(p, IRON, (sx * .345, .27, sz * .345), (.11, .50, .11), .022, "metal")
    for y in (.17, .27, .37):
        for rot in (I3, turned(pi / 2)):
            p.put("#7B8A7D", rbox(rot @ A([0, y, .37]), (.52, .045, .03), .012, rot, 2), "satin")
    slab(p, "#7B8A7D", (0, .515, 0), (.78, .05, .78), .018)
    rot = turned(.28)
    p.put(WOOD, rbox((-.06, .665, -.04), (.46, .25, .40), .02, rot, 2), "satin", tint=dusty(.3, .7))
    for x in (-.15, .15):
        p.put(IRON, rbox(A([-.06, .665, -.04]) + rot @ A([x, 0, 0]), (.05, .262, .415), .012, rot), "metal")
    p.put("#9C8360", hoop((.24, .565, .22), .09, .026, n=20, sides=7), "cloth")
    p.put("#8D7553", hoop((.24, .605, .215), .085, .024, n=20, sides=7), "cloth")
    p.write(6000)


def console():
    """A dead control desk: dark screens, a slope of keys and dials."""
    p = Prop("cave_console", 30)
    for s in (-1, 1):
        slab(p, IRON, (s * .56, .31, -.02), (.20, .62, .50), .03, "metal", wear=dusty(-.1, .5))
        slab(p, SLATE, (s * .56, .03, 0), (.24, .06, .58), .015, "metal")
    slab(p, "#8A9BA0", (0, .30, -.16), (.96, .46, .10), .02, wear=dusty(-.1, .5))
    lean = turned(.42, 0)
    slab(p, "#A9B6B4", (0, .665, .06), (1.38, .09, .48), .03, rot=lean, seg=3)
    slab(p, "#8A9BA0", (0, .85, -.20), (1.36, .46, .18), .04, seg=3)
    for x, w in ((-.43, .40), (0, .36), (.43, .40)):
        slab(p, SLATE, (x, .87, -.108), (w, .30, .03), .013, "metal")
        slab(p, "#27323B", (x, .87, -.092), (w - .06, .24, .012), .005, "gloss")
        p.put("#3E505B", rbox((x - .04, .90, -.084), (.04, .20, .004), .001, turned(-.5, 2)), "gloss")
    for r in range(3):
        for c in range(9):
            q = A([0, .665, .06]) + lean @ A([-.36 + c * .09, .05, -.08 + r * .085])
            p.put(PALE if (r + c) % 4 else "#A8645A", rbox(q, (.062, .026, .055), .009, lean), "satin", vary=.08)
    for s in (-1, 1):
        for z in (-.09, .08):
            q = A([0, .665, .06]) + lean @ A([s * .56, .045, z])
            p.lathe(INK, [(0, 0), (.055, 0), (.045, .035), (0, .038)], q, lean, 14)
    p.put(IRON, pipe([(.5, .6, -.27), (.62, .4, -.27), (.6, .0, -.26)], .022, 5, 7, Z), "metal")
    p.put(RUST, rbox((-.30, 1.082, -.18), (.22, .010, .10), .004), "cloth")
    p.write(6000, (1, 1, 1))


def rubble():
    """Broken stone round a bent beam."""
    p = Prop("cave_rubble", 31)
    rng = np.random.default_rng(31)
    for x, z, r, h in ((-.28, .08, .19, .30), (.02, .14, .20, .24), (.27, .06, .18, .26), (-.10, -.16, .20, .36), (.18, -.20, .17, .30), (-.38, -.16, .11, .15), (.40, .24, .09, .11), (-.12, .30, .10, .11), (.14, .33, .06, .08), (-.36, .29, .08, .09), (.39, -.22, .09, .14)):
        pos, nor, idx = ball((0, 0, 0), (r, h, r), 7, 10)
        d = unit(pos + 1e-9)
        pos = pos * (.94 + .13 * np.sin(d @ rng.uniform(1.5, 3.2, 3) + rng.random() * 6)[:, None])
        pos = pos @ turned(rng.random() * 6).T + (x, 0, z)
        pos[:, 1] = pos[:, 1].clip(0)
        tri = pos[idx].reshape(-1, 3)
        face = np.cross(tri[1::3] - tri[::3], tri[2::3] - tri[::3])
        size = np.linalg.norm(face, axis=1)
        keep = size > 1e-7
        face = np.repeat(face[keep] / size[keep][:, None], 3, 0)
        tri = tri.reshape(-1, 3, 3)[keep].reshape(-1, 3)
        out = np.sign((face * (tri - A([x, .02, z]))).sum(1))[:, None]
        face = face * np.where(out == 0, 1, out)
        c = ("#9C8878", "#B09A86", "#857468")[int(rng.integers(3))]
        p.put(c, (tri, face, np.arange(len(tri)).reshape(-1, 3)), "cloth", vary=.06)
    rot = turned(.42) @ turned(.34, 2)
    p.put(RUST, rbox((.02, .22, -.02), (.92, .028, .115), .008, rot, 2), "satin")
    p.put(RUST, rbox(A([.02, .22, -.02]) + rot @ A([0, .060, 0]), (.92, .115, .024), .008, rot, 2), "satin")
    p.put(RUST, rbox(A([.02, .22, -.02]) + rot @ A([0, .120, 0]), (.92, .028, .115), .008, rot, 2), "satin")
    p.write(6000, (.93, 1, .95))


def bunk():
    """A bunk left made: frame, mattress, a turned-down blanket and a pillow."""
    p = Prop("cave_bunk", 32)
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(p, IRON, (sx * .85, .24 if sx > 0 else .33, sz * .40), (.075, .48 if sx > 0 else .66, .075), .02, "metal")
            p.put(BRASS, ball((sx * .85, .49 if sx > 0 else .665, sz * .40), (.045, .035, .045), 6, 10), "metal")
        for y in ((.30, .44) if sx > 0 else (.30, .46, .60)):
            p.put(IRON, rod((sx * .85, y, -.40), (sx * .85, y, .40), .022, sides=8), "metal")
    slab(p, SLATE, (0, .235, 0), (1.66, .07, .80), .02, "metal")
    slab(p, PALE, (0, .335, 0), (1.62, .15, .78), .06, "cloth", 4)
    slab(p, "#6E8FA6", (.20, .352, 0), (1.22, .155, .83), .065, "cloth", 4)
    slab(p, "#8FAEC2", (-.34, .385, 0), (.22, .115, .835), .05, "cloth", 3)
    for z in (-.22, .22):
        slab(p, "#5C7B92", (.22, .424, z), (1.14, .018, .07), .008, "cloth", 1)
    p.put("#F3EBDA", rbox((-.625, .445, 0), (.29, .13, .54), .06, turned(.06), 4), "cloth")
    slab(p, WOOD, (.30, .13, .30), (.62, .14, .20), .02)
    p.lathe(IRON, [(0, 0), (.02, 0), (.02, .02), (0, .024)], (.30, .13, .40), FRONT, 9, "metal")
    p.write(6000)


def bench():
    """A work bench: thick top, drawers, a vise and a few tools."""
    p = Prop("cave_bench", 33)
    p.planks(WOOD_LIT, (-.79, .79), (.66, .74), (-.34, .34), X, 4, .08, .010, .018, .10, 2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(p, IRON, (sx * .70, .33, sz * .27), (.09, .66, .09), .02, "metal", wear=dusty(-.1, .5))
        slab(p, IRON, (sx * .70, .17, 0), (.06, .06, .50), .012, "metal", 1)
    slab(p, WOOD_DARK, (0, .17, 0), (1.44, .045, .50), .014)
    slab(p, "#8A9BA0", (.38, .52, .02), (.52, .26, .56), .025)
    for y in (.455, .58):
        slab(p, "#A9B6B4", (.38, y, .302), (.46, .105, .025), .010)
        slab(p, IRON, (.38, y + .01, .322), (.16, .022, .025), .008, "metal", 1)
    slab(p, "#8D9A8C", (-.36, .275, .02), (.40, .16, .32), .03)
    slab(p, "#A8645A", (-.52, .775, .16), (.20, .08, .16), .02)
    for z in (.10, .235):
        slab(p, "#A8645A", (-.52, .84, z), (.17, .09, .045), .014)
    p.put(STEEL, rod((-.52, .81, .23), (-.52, .81, .335), .016, sides=8), "metal")
    p.put(STEEL, rod((-.60, .81, .322), (-.44, .81, .322), .010, sides=7), "metal")
    p.put(WOOD, rod((-.12, .762, .16), (.12, .762, .04), .018, sides=8), "satin")
    p.put(IRON, rbox((.13, .775, .035), (.06, .06, .15), .014, turned(.46), 2), "metal")
    p.lathe(STEEL, [(0, 0), (.055, 0), (.055, .13), (.045, .13), (.045, .02), (0, .02)], (.55, .74, -.12), I3, 16, "metal")
    for a in (.2, 1.9, 3.6):
        p.put("#C9925E", rod((.55 + .02 * cos(a), .76, -.12 + .02 * sin(a)), (.55 + .05 * cos(a), .895, -.12 + .05 * sin(a)), .010, sides=6), "satin")
    p.write(6000)


def planter():
    """A planting bed gone dry: boards, cracked soil and brown stalks."""
    p = Prop("cave_planter", 34)
    for rot in (I3, turned(pi / 2), turned(pi), turned(-pi / 2)):
        for k in range(2):
            p.put(WOOD, rbox(rot @ A([0, .085 + k * .135, .655]), (1.30, .12, .055), .018, rot, 2), "satin", tint=dusty(-.15, .3), vary=.10)
        p.put(IRON, rbox(rot @ A([.655, .16, .655]), (.09, .32, .09), .02, rot, 2), "metal")
    slab(p, SOIL, (0, .17, 0), (1.26, .16, 1.26), .05, "cloth", 2)
    rng = np.random.default_rng(34)
    for k in range(22):
        x, z = rng.uniform(-.54, .54, 2)
        p.put("#7B543C" if k % 2 else "#5E3E2D", ball((x, .245, z), (rng.uniform(.05, .11), .035, rng.uniform(.05, .11)), 5, 8), "cloth")
    for k in range(9):
        x, z = (k % 3 - 1) * .38 + rng.uniform(-.06, .06), (k // 3 - 1) * .38 + rng.uniform(-.06, .06)
        a, tall = rng.random() * 6.28, rng.uniform(.13, .20)
        tip = A([x + .10 * cos(a), .25 + tall, z + .10 * sin(a)])
        p.put("#A98A4E", pipe([(x, .22, z), (x + .01, .25 + tall * .7, z), tip, tip + A([.05 * cos(a), -.05, .05 * sin(a)])], .012, 4, 6, X), "cloth")
        for t in (1.6, -1.4):
            w = A([cos(a + t), 0, sin(a + t)])
            q = A([x, .25 + tall * .45, z])
            p.put("#BFA25C", ball(q + w * .06, (.062, .010, .030), 5, 8, turned(-(a + t))), "cloth")
    p.write(6000, (.985, 1, .985))


# --- Mines and moons --------------------------------------------------------------------------

def pallet(p, w, d, color=WOOD_DARK):
    for z in (-d * .36, d * .36):
        slab(p, IRON, (0, .04, z), (w - .04, .08, .13), .015, "metal")
    p.planks(color, (-w / 2, w / 2), (.08, .135), (-d / 2, d / 2), X, 6, .05, .014, .012, .10, 0)


def prop_crate():
    """The mine's crate of shoring timbers."""
    p = Prop("cave_prop_crate", 35)
    pallet(p, 1.44, 1.06)
    for rot, w, z in ((I3, 1.16, .42), (turned(pi), 1.16, .42), (turned(pi / 2), .84, .58), (turned(-pi / 2), .84, .58)):
        for k in range(4):
            p.put(WOOD, rbox(rot @ A([0, .22 + k * .165, z]), (w, .150, .04), .014, rot), "satin", tint=dusty(-.1, .6), vary=.12)
    slab(p, "#5B4232", (0, .46, 0), (1.12, .60, .80), .01, "cloth", 1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(p, RUST, (sx * .575, .475, sz * .42), (.12, .70, .12), .022, "satin")
    slab(p, CREAM, (0, .50, .445), (.54, .26, .025), .010)
    for x in (-.15, 0, .15):  # Three posts and a cap: what is in the crate.
        slab(p, TEAL_DARK, (x, .47, .460), (.045, .14, .012), .004, "satin", 1)
    slab(p, TEAL_DARK, (0, .565, .460), (.40, .045, .012), .004, "satin", 1)
    for i in range(3):
        x = -.36 + .36 * i
        slab(p, (WOOD, WOOD_LIT, WOOD)[i], (x, .895, 0), (.20, .17, 1.04), .035, seg=3)
        for z in (-.521, .521):
            p.put("#E6BE86", rbox((x, .895, z), (.14, .11, .006), .002), "satin")
            p.put(WOOD_DARK, hoop((x, .895, z * 1.003), .034, .005, FRONT, 12, 4), "satin")
    for z in (-.27, .27):
        slab(p, IRON, (0, .987, z), (1.04, .022, .075), .008, "metal", 1)
    p.put(WOOD_LIT, plate([(-.12, 0), (.12, 0), (.12, .09)], -.07, .07, .008, turned(.3), (.16, .985, .0)), "satin")
    lit(p, SUN, rbox((.40, .75, .452), (.10, .06, .02), .008, I3, 2))
    p.write(6000, (1, 1, .985))


def dead_lamp():
    """An unlit mine lamp. Its top is at y 0 and it hangs down; `rod` is one meter of cable."""
    p = Prop("cave_dead_lamp", 36)
    p.lathe("#8C7A66", [(.0, -.012), (.07, -.012), (.09, -.05), (.17, -.10), (.235, -.17), (.24, -.19), (.225, -.19), (.16, -.12), (.08, -.075), (0, -.07)][::-1], (0, .10, 0), I3, 24, "satin")
    p.lathe(BRASS, [(0, .055), (.075, .055), (.075, .085), (.045, .10), (.045, .13), (0, .135)], sides=16, finish="metal")
    p.put("#8FA09E", ball((0, -.125, 0), (.105, .115, .105), 11, 18), "gloss")
    for k in range(4):
        a = k * pi / 2 + .4
        w = A([cos(a), 0, sin(a)])
        p.put(BRASS, pipe([w * .150 + Y * -.045, w * .140 + Y * -.17, w * .085 + Y * -.255, w * .01 + Y * -.275], .010, 5, 6, Y * .01 + X), "metal")
    for y, r in ((-.09, .148), (-.18, .138)):
        p.put(BRASS, hoop((0, y, 0), r, .008, n=24, sides=5), "metal")
    p.lathe(IRON, [(0, -.29), (.035, -.285), (.035, -.268), (0, -.262)], sides=10, finish="metal")
    p.lathe(IRON, [(0, -.05), (.08, -.05), (.08, -.02), (.05, 0), (0, 0)], sides=14, finish="metal", part="hook")
    p.put(INK, rod((0, -1, 0), (0, 0, 0), .022, sides=8), "cloth", "rod")
    p.write(6000)


def pump_crate():
    """The aquifer's pump on a pallet: a round housing, a coil of hose, a big gauge."""
    p = Prop("cave_pump_crate", 37)
    pallet(p, 1.42, 1.04, "#6B7F78")
    slab(p, PAINT, (.06, .42, -.02), (1.06, .55, .76), .07, seg=3, wear=dusty(-.1, .6))
    slab(p, BRASS, (.06, .46, -.02), (1.09, .08, .79), .02, "metal")
    p.lathe(PAINT_DARK, [(0, -.62), (.23, -.62), (.27, -.57), (.27, .30), (.24, .34), (0, .34)], (.10, .74, -.10), SIDE, 26)
    for x in (-.40, -.10, .20):
        p.lathe(BRASS, [(.265, x - .025), (.292, x - .022), (.292, x + .022), (.265, x + .025)], (.10, .74, -.10), SIDE, 26, "metal")
    p.lathe(IRON, [(0, 0), (.15, 0), (.15, .05), (.09, .06), (.09, .15), (0, .15)], (.44, .74, -.10), SIDE, 18, "metal")
    for k in range(4):
        p.put(INK if k % 2 else "#4A4A55", hoop((-.32, .42 + .0 * k, .40 + k * .028), .215 - k * .022, .030, FRONT, 26, 7), "satin")
    p.lathe(BRASS, [(0, 0), (.05, 0), (.05, .10), (0, .10)], (-.32, .42, .41), FRONT, 12, "metal")
    p.put(IRON, rod((.34, .60, .25), (.34, .90, .25), .030, sides=10), "metal")
    at, lean = A([.34, 1.03, .24]), turned(-.45, 0)
    p.lathe(BRASS, [(0, -.03), (.165, -.03), (.165, .03), (.145, .05), (0, .05)], at, lean @ FRONT, 24, "metal")
    lit(p, "#FFF0C4", turn([(0, .0), (.135, .0), (.13, .008), (0, .010)], 22, lean @ FRONT, at + lean @ Z * .046))
    p.put(RED, rod(at + lean @ A([-.03, -.03, .064]), at + lean @ A([.07, .075, .064]), .012, .004, 6), "satin")
    for k in range(5):
        a = pi * (.1 + .2 * k)
        p.put(INK, rbox(at + lean @ A([.105 * cos(a), .105 * sin(a), .058]), (.012, .030, .006), .002, lean @ turned(a - pi / 2, 2)), "satin")
    chips(p, [((.30, .27, .361), (.16, .05, .008)), ((.50, .62, .361), (.07, .04, .008))])
    p.write(6000)


def seal_valve():
    """The aquifer's open seal: a standpipe with a wheel (`wheel`, joint (0, .88, 0)) and a brass
    spout (`spout`, joint (0, .48, 0), along +Z)."""
    p = Prop("cave_seal_valve", 38)
    p.lathe(IRON, [(0, 0), (.24, 0), (.24, .04), (.22, .06), (.13, .07), (.13, .11), (0, .11)], sides=22, finish="metal")
    for k in range(8):
        a = k * pi / 4
        p.lathe(BRASS, [(0, 0), (.022, 0), (.018, .018), (0, .02)], (.185 * cos(a), .058, .185 * sin(a)), I3, 6, "metal", 0)
    p.lathe(PAINT, [(0, .08), (.105, .08), (.105, .62), (.14, .64), (.14, .70), (.09, .73), (.06, .78), (0, .80)], sides=20, tint=dusty(-.1, .5))
    p.lathe(PAINT, [(.10, .36), (.150, .39), (.165, .48), (.150, .57), (.10, .60)], sides=20)
    p.lathe(RUST, [(.10, .20), (.135, .205), (.135, .265), (.10, .27)], sides=20)
    p.put(STEEL, rod((0, .76, 0), (0, .89, 0), .030, sides=10), "metal")
    p.put(CORAL, hoop((0, 0, 0), .215, .028, n=32, sides=8), "gloss", "wheel")
    for k in range(5):
        a = k * 2 * pi / 5
        w = A([.20 * cos(a), 0, .20 * sin(a)])
        p.put(CORAL, rod(w * .15, w, .019, .017, 8), "gloss", "wheel")
    p.lathe(BRASS, [(0, -.03), (.055, -.03), (.055, .03), (.035, .05), (0, .055)], sides=14, finish="metal", part="wheel")
    lit(p, SUN, turn(crisp([(0, .05), (.034, .05), (.028, .064), (0, .068)]), 12), "wheel")
    p.lathe(BRASS, [(0, .06), (.075, .06), (.075, .20), (.095, .21), (.095, .26), (.07, .26), (.07, .22), (0, .22)], (0, 0, 0), FRONT, 18, "metal", part="spout")
    p.write(6000)


def heater_crate():
    """The ice hub's crate of heaters: three warm cartridges standing in an insulated case."""
    p = Prop("cave_heater_crate", 39)
    for z in (-.36, .36):
        slab(p, SLATE, (0, .045, z), (1.38, .09, .15), .025, "metal")
    slab(p, CORAL, (0, .42, 0), (1.26, .64, .84), .07, seg=2, wear=dusty(-.1, .6))
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(p, SLATE, (sx * .60, .42, sz * .385), (.13, .72, .13), .03, "metal")
    slab(p, CREAM, (0, .755, 0), (1.32, .09, .90), .035, seg=2)
    for c, h in (((-.48, .80, -.30), (.22, .055, .15)), ((.50, .80, .28), (.19, .05, .16)), ((.52, .80, -.32), (.15, .045, .12)), ((-.53, .795, .32), (.13, .04, .11))):
        p.put("#F2FAFF", ball(c, h, 7, 14), "satin")
    slab(p, SLATE, (0, .42, .425), (.78, .40, .04), .018, "metal")
    slab(p, INK, (0, .42, .440), (.68, .31, .02), .008)
    for k in range(4):
        lit(p, "#FF9A33", rod((-.31, .31 + k * .073, .456), (.31, .31 + k * .073, .456), .017, sides=8))
    for i in range(3):
        x = -.36 + .36 * i
        p.lathe(SLATE, [(0, .79), (.155, .79), (.155, .85), (.135, .87), (0, .87)], (x, 0, 0), sides=16, finish="metal")
        lit(p, "#FF8A2B", turn(crisp([(0, .86), (.115, .86), (.115, 1.24), (0, 1.24)], .02), 16, I3, (x, 0, 0)))
        for y in (.96, 1.06, 1.16):
            p.put("#C9502F", hoop((x, y, 0), .117, .011, n=16, sides=5), "satin")
        p.lathe(SLATE, [(0, 1.23), (.128, 1.23), (.128, 1.28), (.09, 1.31), (.04, 1.315), (.04, 1.335), (0, 1.335)], (x, 0, 0), sides=16, finish="metal")
    p.write(7000)


def moon_lock(p):
    """A bar and a padlock, for a crate that is locked."""
    slab(p, SLATE, (0, 0, -.035), (1.0, .10, .05), .018, "metal", part="lock")
    p.put(STEEL, pipe([(-.062, .04, .005), (-.062, .115, .005), (0, .16, .005), (.062, .115, .005), (.062, .04, .005)], .018, 5, 8, Z), "metal", "lock")
    slab(p, BRASS, (0, -.02, .005), (.23, .20, .075), .03, "metal", 3, "lock")
    lit(p, SUN, turn(crisp([(0, 0), (.055, 0), (.050, .010), (0, .012)]), 16, FRONT, (0, -.015, .040)), "lock")
    p.box(INK, (0, -.025, .054), (.016, .045, .006), .002, part="lock")


def moon_crate():
    """Deimos: a lost standard crate. `lock` is on it only while it is locked, joint (0, .44, .45)."""
    p = Prop("cave_moon_crate", 40)
    slab(p, "#C98F4E", (0, .37, 0), (1.02, .64, .80), .055, seg=3, wear=dusty(-.1, .6))
    slab(p, "#E3B271", (0, .735, 0), (1.08, .10, .87), .035, seg=3)
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(p, SLATE, (sx * .47, .37, sz * .36), (.12, .72, .12), .03, "metal")
    for z in (.402, -.402):
        for x in (-.21, .21):
            slab(p, "#B47B40", (x, .32, z), (.32, .36, .03), .013, "satin", 2)
    for z in (-.22, 0, .22):
        slab(p, "#C98F4E", (0, .788, z), (.80, .022, .06), .009, "satin", 1)
    for s in (-1, 1):
        p.put(IRON, pipe([(s * .51, .40, -.12), (s * .545, .46, -.12), (s * .545, .46, .12), (s * .51, .40, .12)], .016, 4, 7, X), "metal")
    chips(p, [((.33, .60, .403), (.10, .04, .008)), ((-.30, .11, .403), (.14, .04, .008))])
    moon_lock(p)
    p.write(6000)


def moon_stock():
    """Deimos: a smuggler's case with a drum beside it. Same `lock`, same joint."""
    p = Prop("cave_moon_stock", 41)
    slab(p, "#8B7BA8", (0, .39, 0), (.93, .70, .84), .05, seg=3, wear=dusty(-.1, .6))
    for x in (-.30, .30):
        slab(p, BRASS, (x, .39, 0), (.09, .745, .87), .02, "metal")
        rivets(p, [(x, y, .434) for y in (.12, .62)], .018, color=PALE)
    slab(p, "#A696C2", (0, .735, 0), (.95, .07, .89), .025, seg=2)
    slab(p, "#6C5E88", (0, .345, .422), (.46, .05, .02), .009, "satin", 1)
    p.lathe("#C98F4E", [(0, 0), (.215, 0), (.225, .02), (.225, .22), (.24, .24), (.225, .26), (.225, .46), (.24, .48), (.225, .50), (.225, .70), (.205, .72), (.205, .70), (0, .70)], (.68, 0, .10), sides=24)
    p.lathe(IRON, [(0, 0), (.035, 0), (.035, .02), (0, .022)], (.74, .70, .15), I3, 9, "metal")
    moon_lock(p)
    p.write(6000)


def moon_cache():
    """Deimos: the smugglers' stack of three, set round the cache's own spot. `lid` lies on the big
    crate (joint (-.70, 1.04, -.50), at its back edge), `lock` hangs before it (joint (-.70, .72, .56)),
    `inside` is the warm liner, seen once the lid is up."""
    p = Prop("cave_moon_cache", 42)
    for (x, y, z), (w, h, d), c, trim in (((-.70, .50, 0), (1.14, .98, .94), "#C98F4E", "#B47B40"), ((.70, .45, .20), (.95, .89, .95), "#8B7BA8", "#6C5E88"), ((.65, .40, -.85), (1.05, .79, .86), "#D9A765", "#B47B40")):
        slab(p, c, (x, y, z), (w, h, d), .055, seg=2, wear=dusty(-.2, .8))
        for sx in (-1, 1):
            for sz in (-1, 1):
                slab(p, SLATE, (x + sx * (w / 2 - .04), y, z + sz * (d / 2 - .04)), (.12, h + .01, .12), .028, "metal")
            slab(p, trim, (x + sx * w * .22, y - .04, z + d / 2 + .005), (w * .36, h * .54, .025), .011, "satin", 2)
            slab(p, trim, (x + w / 2 + .005, y - .04, z + sx * d * .22), (.025, h * .54, d * .36), .011, "satin", 2)
    slab(p, "#A696C2", (.70, .905, .20), (.99, .05, .99), .02)
    for zz in (-.10, .50):
        slab(p, BRASS, (.70, .935, zz), (1.0, .02, .08), .008, "metal", 1)
    # A coil of line and a tin left on the stack.
    for k in range(3):
        p.put("#E3C58B", hoop((.62, .97 + k * .045, .18), .17 - k * .012, .027, n=20, sides=6), "cloth")
    p.lathe(TEAL, [(0, 0), (.11, 0), (.11, .22), (.09, .25), (.05, .26), (.05, .29), (0, .29)], (1.0, .79, -.85), I3, 18)
    lit(p, "#FFD98A", rbox((0, 0, 0), (1.0, .03, .80), .012, I3, 2), "inside")
    for x, z, c in ((-.28, .12, CORAL), (.02, -.10, TEAL), (.30, .14, CREAM), (-.10, .22, BRASS), (.24, -.20, CORAL)):
        p.put(c, rbox((x, .06, z), (.24, .12, .20), .03, turned(x * 2), 2), "satin", "inside")
    slab(p, "#E3B271", (0, .045, .50), (1.20, .09, 1.0), .035, seg=2, part="lid")
    for x in (-.36, .36):
        slab(p, SLATE, (x, .047, .50), (.11, .105, 1.02), .02, "metal", part="lid")
    slab(p, "#8A5E33", (0, .0, .50), (1.02, .02, .82), .008, "satin", 1, "lid")
    p.put(STEEL, pipe([(-.075, .04, 0), (-.075, .13, 0), (0, .185, 0), (.075, .13, 0), (.075, .04, 0)], .021, 5, 8, Z), "metal", "lock")
    slab(p, BRASS, (0, -.03, 0), (.27, .23, .08), .032, "metal", 3, "lock")
    lit(p, SUN, turn(crisp([(0, 0), (.066, 0), (.060, .010), (0, .012)]), 16, FRONT, (0, -.02, .038)), "lock")
    p.box(INK, (0, -.03, .053), (.02, .055, .006), .002, part="lock")
    p.write(7000)


EVERY = {f.__name__: f for f in (
    cache_a, cache_b, cache_c, lever, fan_switch, valve, plate_prop, pair_switch, breaker, keypad, jack, slate_prop, ladder, air_tank,
    map_terminal, heater, beam_lamp, mirror, receiver, drop_ladder, rungs, winch, bridge, sled, sled_pad, door, crate_a, crate_b, crate_c,
    console, rubble, bunk, bench, planter, prop_crate, dead_lamp, pump_crate, seal_valve, heater_crate, moon_crate, moon_stock, moon_cache)}

if __name__ == "__main__":
    for name in sys.argv[1:] or EVERY:
        EVERY[name]()
