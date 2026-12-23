"""The dome's last boxes, made over: the Cobalt Sentinel's tank, the silk winder and the mister kit.
Meters, the front at +Z; see prop497_kit. Run it alone for every prop, or with the names of some."""
import sys

from prop497_kit import *

COBALT, COBALT_LOW, SKY, DUNE, DUNE_LOW, MOSS, MOSS_LIT, SAND = "#4468B0", "#304C86", "#F3D2A4", "#D98A5E", "#B8623F", "#6E8F3C", "#9DBB52", "#8A6040"
FLOOR = .1875  # Where her feet, her dish and her webs are placed: three of the old model's voxels up.
SLOT = A([1.45, 1.25, 1.25])  # The tank's place in the scene is stretched; the model is pressed to match.


def sentinel_crib():
    """A traveling case in cobalt and brass, glass on three sides, with a painted desert behind her.
    In parts, for the close view: the glass and its frame go from the picture, the rest stays."""
    p = Prop("prop_sentinel_crib")
    named = 0

    def part(name):
        """Everything made since the last call is this part's."""
        nonlocal named
        for b in p.bits[named:]:
            b[0] = name
        named = len(p.bits)

    for x in (-1, 1):
        for z in (-1, 1):
            p.lathe(BRASS, [(.030, 0), (.042, .012), (.040, .026), (.030, .040)], (x * .400, 0, z * .285), I3, 12, "metal", 0)
    p.box(CREAM, (0, .085, 0), (.985, .108, .735), .036, seg=2)
    p.box(COBALT, (0, .149, 0), (.900, .036, .655), .016)
    # The ground: a dark layer, a sandy one, and the floor she walks on, flat.
    p.box("#5A3A2A", (0, .163, 0), (.765, .020, .540), .004, "cloth")
    p.box(SAND, (0, .179, 0), (.763, .017, .538), .004, "cloth")
    for x, z, r, c in ((.315, .215, .022, CLAY), (.268, .232, .014, STEEL), (-.345, .060, .016, STEEL)):
        p.put(c, ball((x, FLOOR + r * .30, z), (r, r * .62, r * .84), 5, 9))
    part("body")
    # Corner posts with brass feet and caps; glass between them.
    for x in (-1, 1):
        for z in (-1, 1):
            at = (x * .388, 0, z * .275)
            p.put(COBALT, rod((at[0], .160, at[2]), (at[0], .585, at[2]), .026, sides=8))
            for y in (.166, .540):
                p.lathe(BRASS, [(.026, 0), (.035, .004), (.035, .022), (.026, .027)], (at[0], y, at[2]), I3, 9, "metal", 0)
    p.box(GLASS, (0, .372, .275), (.730, .390, .006), .002, "glass")
    for x in (-1, 1):
        p.box(GLASS, (x * .388, .372, 0), (.006, .390, .505), .002, "glass")
    part("glass")
    # The back is a board with a dusk painted on it.
    p.box(COBALT, (0, .370, -.283), (.740, .420, .018), .006)
    p.put(SKY, plate(pill(.728, .392, .012), 0, .006, .002, at=(0, .372, -.275)))
    p.put("#FBE7BE", plate(disc(.052, 18), 0, .003, 0, at=(.120, .462, -.270)))
    hills = [(DUNE, .0028, [(-.36, .372), (-.30, .420), (-.21, .446), (-.13, .428), (-.05, .392), (.04, .384), (.12, .404), (.22, .420), (.30, .402), (.36, .386)]),
             (DUNE_LOW, .0056, [(-.36, .330), (-.26, .350), (-.16, .344), (-.04, .322), (.08, .330), (.18, .356), (.27, .372), (.36, .352)])]
    for color, lift, top in hills:
        t = smooth_path(np.c_[A(top), np.zeros(len(top))], 2)[:, :2]
        rows = [np.c_[t[:, 0], np.full(len(t), .182), np.full(len(t), -.269 + lift)], np.c_[t, np.full(len(t), -.269 + lift)], np.c_[t[:, 0], t[:, 1] + .001, np.full(len(t), -.270)]]
        p.put(color, flat(A(rows), (0, 0, 1)))
    part("back")
    # The top rail, the lid with its two round vents, and the handle she was carried in by.
    for z in (-1, 1):
        p.box(COBALT, (0, .590, z * .285), (.850, .044, .060), .018)
        p.box(CREAM, (0, .628, z * .276), (.830, .040, .074), .017, seg=2)
    for x in (-1, 1):
        p.box(COBALT, (x * .395, .590, 0), (.060, .044, .560), .018)
        p.box(CREAM, (x * .382, .628, 0), (.074, .040, .560), .017, seg=2)
    p.box(GLASS, (0, .630, 0), (.710, .008, .500), .003, "glass")
    for x in (-.215, .215):
        p.put(BRASS, hoop((x, .640, 0), .088, .011, n=20, sides=5, depth=.013), "metal")
        for k in (-2.25, -.75, .75, 2.25):
            r = (.088**2 - (k * .024)**2)**.5
            p.put(STEEL, rod((x + k * .024, .641, -r), (x + k * .024, .641, r), .0042, .0042, 4), "metal")
            p.put(STEEL, rod((x - r, .646, k * .024), (x + r, .646, k * .024), .0042, .0042, 4), "metal")
    p.box(CREAM, (0, .634, 0), (.094, .030, .520), .013, seg=2)
    for z in (-1, 1):
        p.lathe(BRASS, [(0, 0), (.022, 0), (.024, .008), (.014, .016), (0, .018)], (0, .648, z * .120), I3, 12, "metal", 0)
    p.put(BRASS, pipe([(0, .655, -.120), (0, .700, -.116), (0, .728, -.080), (0, .732, 0), (0, .728, .080), (0, .700, .116), (0, .655, .120)], .0085, 2, 7, X), "metal")
    p.put(WOOD, rod((0, .731, -.062), (0, .731, .062), .0185, sides=10))
    # The heat lamp's shade under the lid; the game lights it.
    p.lathe(BRASS, [(.046, .566), (.052, .566), (.036, .594), (.020, .612), (.018, .624), (0, .624)], (0, 0, 0), I3, 18, "metal", 0)
    p.put("#FFF0C8", ball((0, .578, 0), (.030, .024, .030), 6, 12), "gloss")
    # Clasps on the front.
    for x in (-.270, .270):
        p.box(BRASS, (x, .606, .318), (.046, .062, .012), .005, "metal")
        p.knob((x, .594, .322), .012, STEEL)
    part("glass")
    # A card holder with her likeness, a dial, and the lamp's socket.
    p.box(BRASS, (0, .086, .368), (.250, .082, .012), .006, "metal")
    p.put(CREAM, plate(pill(.232, .066, .010), 0, .005, .002, at=(0, .086, .372)))
    z = .379
    for s in (-1, 1):
        for k, (a, b, c) in enumerate((((.012, .010), (.034, .026), (.050, .016)), ((.014, .004), (.040, .010), (.060, -.002)), ((.014, -.002), (.040, -.006), (.058, -.020)), ((.012, -.008), (.030, -.018), (.040, -.029)))):
            p.put(COBALT_LOW, pipe([(s * a[0], .088 + a[1], z), (s * b[0], .088 + b[1], z + .002), (s * c[0], .088 + c[1], z)], .0040, 2, 4, Z))
    p.put(COBALT, ball((0, .080, z), (.017, .020, .007), 6, 12))
    p.put(COBALT_LOW, ball((0, .102, z), (.012, .011, .006), 6, 10))
    p.lathe(BRASS, [(0, 0), (.040, 0), (.043, .006), (.040, .014), (.034, .014), (.033, .010), (0, .010)], (-.330, .086, .364), FRONT, 20, "metal", 0)
    p.put("#FFF6DF", plate(disc(.032, 18), 0, .003, .001, at=(-.330, .086, .373)))
    p.put(CORAL, rod((-.336, .080, .378), (-.316, .102, .378), .0032, .0016, 5))
    p.put(INK, ball((-.330, .086, .377), (.006, .006, .004), 5, 8))
    p.lathe(BRASS, [(0, 0), (.040, 0), (.042, .008), (.036, .022), (.030, .022), (.027, .010), (0, .008)], (.450, .051, .362), FRONT, 16, "metal", 0)
    for x in (-1, 1):
        for q in (-.085, .085):
            p.lathe(BRASS, [(0, 0), (.018, 0), (.018, .008), (.010, .014), (0, .015)], (x * .488, .112, q), SIDE if x > 0 else SIDE @ turned(pi, 0), 10, "metal", 0)
        p.put(BRASS, pipe([(x * .496, .112, -.085), (x * .508, .082, -.078), (x * .511, .070, -.040), (x * .511, .070, .040), (x * .508, .082, .078), (x * .496, .112, .085)], .0065, 2, 6, X), "metal")
    part("body")
    # Her hide: half a flowerpot, lying where the old one stood.
    pot(p, (-.215, FLOOR - .004, -.012))
    # Moss and an air plant, out of the way of the feeder roach.
    for x, z, r, h in ((.300, -.205, .050, .030), (.340, -.165, .032, .022), (.255, -.232, .034, .024), (-.352, -.232, .026, .040), (-.055, -.245, .022, .016)):
        p.put(MOSS, ball((x, FLOOR - .004, z), (r, h, r * .84), 6, 10, low=0), "cloth", vary=.08)
        p.put(MOSS_LIT, ball((x + r * .2, FLOOR + h * .55, z + r * .25), (r * .55, h * .55, r * .48), 5, 8, low=0), "cloth", vary=.08)
    for i in range(8):
        a = i * 2 * pi / 8 + .2
        long = .070 + .016 * (i % 3)
        d = A([cos(a), 0, sin(a) * .62])
        base = A([.306, FLOOR + .030, -.205])
        path = smooth_path(A([base, base + d * long * .25 + Y * long * .55, base + d * long * .55 + Y * long * .95, base + d * long * .72 + Y * long * 1.02]), 2)
        p.put(LEAF_LIT if i % 2 else LEAF, sweep(path, np.linspace(.0085, .0014, len(path)), None, 4, Z if abs(d[0]) > .4 else X))
    part("bed")
    for b in p.bits:
        b[3] = b[3] * SLOT
    p.write(trim=1 / SLOT)


def pot(p, at):
    """Half a clay flowerpot on its side, its mouth to the front."""
    at = A(at)
    n = 12
    a = np.linspace(0, pi, n)
    # (radius, how far back): over the outside from the bottom to the rim, then back in along the inside.
    rows = [(.004, -.226), (.084, -.226), (.092, -.218), (.112, -.044), (.127, -.042), (.131, -.036), (.131, -.006), (.127, 0), (.113, 0), (.109, -.006), (.107, -.050), (.080, -.206), (.004, -.208)]
    grid = A([np.c_[r * np.cos(a), r * np.sin(a), np.full(n, z)] for r, z in rows]) + at
    pos, nor, idx = sheet(grid, False)
    k = 3 * n + n // 2
    if nor[k] @ Y < 0:
        nor = -nor
    dark = lambda q, m: np.where((np.hypot(q[:, 0] - at[0], q[:, 1] - at[1]) < .110 + .0) & (q[:, 2] < at[2] - .004) & (((q - at) * [1, 1, 0] * m).sum(1) < 0), .42, 1.0)
    p.put(CLAY, (pos, nor, idx), "cloth", tint=dark)
    p.put("#E9A37C", sweep(np.c_[.1335 * np.cos(a), .1335 * np.sin(a), np.full(n, -.021)] + at, .003, .005, 5, Z), "cloth")


def silk_winder():
    """The hand-crank reel on the long bench: a fat bobbin of silk between two wooden cheeks."""
    p = Prop("prop_silk_winder")
    p.box(WOOD_DARK, (0, .012, 0), (.188, .020, .194), .008, seg=2)
    for x in (-1, 1):
        p.put(WOOD if x < 0 else WOOD_LIT, plate(A([(-.044, 0), (.044, 0), (.036, .040), (.024, .108), (.017, .126), (0, .134), (-.017, .126), (-.024, .108), (-.036, .040)]), -.006, .006, .003, turned(pi / 2), (x * .061, .020, 0)))
        p.lathe(BRASS, [(.015, 0), (.015, .004), (.010, .008), (0, .009)], (x * .067, .126, 0), SIDE if x > 0 else SIDE @ turned(pi, 0), 12, "metal", 0)
        for z in (-.074, .074):
            p.lathe(BRASS, [(.008, 0), (.007, .003), (0, .004)], (x * .062, .021, z), I3, 8, "metal", 0)
    # The bobbin: coral cheeks, and silk laid in ridges, a little fuller in the middle.
    for x in (-1, 1):
        p.lathe(CORAL, [(0, -.004), (.063, -.004), (.067, -.001), (.067, .002), (.063, .005), (0, .005)], (x * .046, .130, 0), SIDE, 28, e=.001)
    wound = [(.052 + .004 * cos(k * pi / 16 - pi / 2) + (.0016 if k % 2 else 0), -.042 + k * .00525) for k in range(17)]
    p.lathe("#DDF3EA", wound, (0, .130, 0), SIDE, 26, "gloss", 0, tint=lambda q, n: np.where(np.round((q[:, 0] + .042) / .00525).astype(int) % 2 == 0, .82, 1.0))
    p.put("#DDF3EA", pipe([(.010, .076, .012), (.012, .058, .050), (.014, .052, .080)], .0016, 3, 5, X), "gloss")
    # The eye the thread comes in through, on its post at the front.
    p.put(BRASS, rod((.014, .018, .080), (.014, .044, .080), .0036, sides=7), "metal")
    p.put(BRASS, hoop((.014, .052, .080), .008, .0026, FRONT, 12, 5), "metal")
    # The crank.
    p.put(BRASS, rod((.066, .126, 0), (.082, .126, 0), .0052, sides=8), "metal")
    p.put(BRASS, rod((.080, .132, -.004), (.080, .078, .034), .0050, .0042, 8), "metal")
    p.put(TEAL, rod((.079, .078, .034), (.100, .078, .034), .0098, .0080, 10))
    p.put(STEEL, ball((.080, .126, 0), (.005, .007, .007), 5, 8), "metal")
    p.write()


def mister_kit():
    """A perfume-style mister with a rubber bulb, and the feeding tongs, on their tray."""
    p = Prop("prop_mister_kit")
    p.put(TEAL_DARK, plate(pill(.196, .146, .030), 0, .010, .003, turned(-pi / 2, 0), (0, 0, 0)))
    rim = pill(.188, .138, .026)
    rim = np.r_[rim, rim[:1]]
    p.put(TEAL, sweep(np.c_[rim[:, 0], np.full(len(rim), .013), rim[:, 1]], .0050, .0050, 6, Y))
    # The bottle: water below, clear above, a brass collar, a sprayer with its nozzle to the left.
    at = (.030, .010, -.024)
    p.lathe("#4FA9C4", [(0, 0), (.032, 0), (.039, .006), (.041, .016), (.041, .066)], at, I3, 20, "gloss", 0)
    p.lathe("#A9E0E6", [(.041, .066), (.040, .082), (.034, .098), (.022, .110), (.015, .114), (.015, .122)], at, I3, 20, "gloss", 0)
    p.lathe(CREAM, [(.0416, .024), (.0424, .026), (.0424, .052), (.0416, .054)], at, I3, 20, "satin", 0)
    p.put("#4FA9C4", plate(A([(0, .012), (.005, .003), (.007, -.003), (.004, -.009), (0, -.010), (-.004, -.009), (-.007, -.003), (-.005, .003)])[::-1], 0, .002, 0, I3, (.030, .049, -.024 + .0418)))
    p.lathe(BRASS, [(.018, .118), (.020, .121), (.020, .132), (.016, .137), (.009, .140), (.009, .154), (.013, .158), (.013, .172), (.008, .178), (0, .180)], at, I3, 14, "metal", 0)
    p.put(BRASS, rod((.022, .175, -.022), (-.012, .175, -.010), .0062, .0050, 9), "metal")
    p.put(BRASS, rod((-.010, .175, -.0107), (-.020, .175, -.0072), .0085, .0095, 9), "metal")
    p.put(SLATE, pipe([(.040, .174, -.024), (.066, .172, -.018), (.074, .140, .000), (.070, .090, .020), (.066, .052, .034)], .0042, 4, 7, X))
    p.put(BRASS, rod((.066, .056, .033), (.0655, .044, .036), .0072, sides=9), "metal")
    p.put(CORAL, ball((.064, .032, .040), (.021, .0215, .020), 9, 14))
    # The tongs, lying across the front, wide apart as they were put down.
    for s in (-1, 1):
        p.put(STEEL, pipe([(.040, .015, .048 + s * .002), (.012, .017, .046 + s * .010), (-.034, .016, .036 + s * .013), (-.074, .015, .022 + s * .008)], .0036, 3, 6, Y), "metal")
        p.put(CORAL, ball((-.077, .016, .021 + s * .008), (.0095, .0060, .0050), 6, 9))
    # A lid of holes with a cricket's worth of moss: what the kit is for.
    p.lathe(CLAY, [(.020, 0), (.024, .024), (.027, .025), (.027, .032), (.023, .032), (.021, .026), (0, .026)], (-.056, .010, -.034), I3, 16, "cloth", 0)
    for x, z, r in ((-.064, -.036, .013), (-.048, -.040, .012), (-.054, -.024, .012)):
        p.put(MOSS, ball((x, .037, z), (r, .009, r), 6, 9), "cloth", vary=.08)
    for a, h in ((-.5, .034), (.3, .046), (1.1, .036)):
        base = A([-.056, .040, -.034])
        p.put(LEAF_LIT, sweep(smooth_path(A([base, base + [a * .012, h * .7, .003], base + [a * .026, h, .008]]), 2), A([.0040, .0044, .0036, .0022, .0008]), .0014, 5, Z))
    p.write()


ALL = [sentinel_crib, silk_winder, mister_kit]

if __name__ == "__main__":
    for make in ALL:
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
