"""The dome's last boxes, made over: the silk winder and the mister kit.
Meters, the front at +Z; see prop497_kit. Run it alone for every prop, or with the names of some."""
import sys

from prop497_kit import *

MOSS = "#6E8F3C"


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


ALL = [silk_winder, mister_kit]

if __name__ == "__main__":
    for make in ALL:
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
