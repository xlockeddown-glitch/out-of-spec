"""Three small things to do outdoors: a parcel table, a river gauge and a shore skink. Metres, Y up, front +Z.

They join the street kit and share its one material. The gauge's float, the finished parcel and the
parts of the skink are their own models, so the game can move them. The skink faces +X with its
feet on the ground, and every part of it is drawn around the joint it turns on.
"""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import rotation_to, superquadric
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, HONEY_LIGHT, INK, ORANGE, PINK, ROCK,
                         ROCK_LIGHT, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane


def bow(s, center, size, color):
    """A tied ribbon: two plump loops, two tails and a knot."""
    x, y, z = center
    for side in (-1, 1):
        s.body(color, (x+side*size*.62, y+size*.16, z), (size*.58, size*.24, size*.34), .8, .9,
               rotation_to((-side*.42, 1, 0)), 6, 12)
        s.body(color, (x+side*size*.42, y-size*.02, z+size*.52), (size*.17, size*.09, size*.46), .7, .8,
               rotation_to((side*.1, 1, .12)), 5, 8)
    s.body(HONEY, (x, y+size*.17, z), (size*.25, size*.23, size*.25), .9, 1, None, 6, 10)


def lantern(s, at, size=1.0):
    """A plump jar lantern. Its glass glows when the lamps come on. `at` is the middle of its foot."""
    x, y, z = at
    s.body(CLAY, (x, y+.018*size, z), (.060*size, .018*size, .060*size), .5, 1, None, 5, 14)
    s.add("emit_lantern", HONEY_LIGHT, superquadric((x, y+.085*size, z), (.054*size, .062*size, .054*size), .8, 1, None, 8, 14))
    s.body(CLAY, (x, y+.150*size, z), (.050*size, .020*size, .050*size), .7, 1, None, 5, 14)
    arc = [(x+.046*size*cos(a), y+(.150+.055*sin(a))*size, z) for a in np.linspace(0, pi, 9)]
    s.rod(SOIL_DARK, .007*size, arc, 6, True)


def table():
    """A packing table: an open box of soft goods, a lid, a roll of ribbon, paper rolls and a little awning."""
    s = Lane("pastime_table")
    for x in (-.58, .58):
        for z in (-.25, .27):
            s.turned(CLAY, [(0, 0), (.062, 0), (.07, .03), (.056, .12), (.05, .5), (.06, .64), (0, .66)], (x, z), 10)
    s.rod(SOIL_DARK, .028, [(-.58, .2, -.25), (.58, .2, -.25)], 7)
    s.body(SOIL_DARK, (0, .655, .01), (.70, .05, .37), .3, .25, lat=6, lon=24)
    s.body(CLAY, (0, .70, .01), (.72, .035, .385), .4, .25, lat=6, lon=24)
    # A scalloped cloth hangs over the front edge.
    for k in range(7):
        x = -.57+.19*k
        s.body((PINK, CREAM)[k % 2], (x, .655, .392), (.098, .085, .018), .7, .7, lat=6, lon=10)
    # The open box and what is in it so far.
    s.body(SAND, (-.20, .755, .05), (.25, .03, .20), .3, .2, lat=5, lon=18)
    for a, b in (((-.45, .05), (.022, .09, .20)), ((.05, .05), (.022, .09, .20)),
                 ((-.20, -.14), (.25, .09, .022)), ((-.20, .24), (.25, .09, .022))):
        s.body(HONEY_LIGHT, (a[0], .815, a[1]), b, .25, .3, lat=5, lon=14)
    for side in (-1, 1):
        s.body(HONEY_LIGHT, (-.20+side*.32, .885, .05), (.085, .014, .19), .4, .3, rotation_to((side*.38, 1, 0)), 5, 12)
    s.body(PINK, (-.32, .845, .05), (.10, .075, .15), .7, .7, lat=7, lon=14)
    s.body(SAGE_LIGHT, (-.10, .84, .13), (.105, .068, .085), .8, .8, lat=7, lon=14)
    s.body(ORANGE, (-.10, .84, -.045), (.10, .07, .075), .9, 1, lat=7, lon=14)
    for z in (-.02, .05, .12):
        s.body(CREAM, (-.32, .918, z), (.088, .008, .014), .8, .8, lat=4, lon=10)
    # Ribbon on a spool, with a loose end.
    s.turned(CREAM, [(0, .735), (.085, .735), (.09, .75), (.085, .765), (.04, .767)], (.27, .17), 14)
    s.turned(BERRY, [(.04, .765), (.072, .77), (.074, .82), (.04, .825)], (.27, .17), 14)
    s.turned(CREAM, [(.04, .823), (.085, .825), (.09, .84), (.085, .855), (0, .857)], (.27, .17), 14)
    s.rod(BERRY, .013, [(.33, .80, .20), (.37, .765, .25), (.42, .75, .24), (.47, .752, .29)], 6, True)
    lantern(s, (.13, .735, -.20), 1.15)
    # The pot is turned on the ground, then set on the table.
    pot = Lane("pot")
    pot.pot(TEAL_DARK_LIGHT, (.52, -.12), .10, .16)
    for color, chunks in pot.parts["prop"].items():
        s.add("prop", color, [(p+np.array((0, .735, 0)), n, i) for p, n, i in chunks])
    rolls(s, (.52, .735, -.12))
    return s


def rolls(s, at):
    """Rolls of wrapping paper standing in a pot."""
    x0, y0, z0 = at
    for x, z, tall, lean, color in ((-.035, .02, .40, -.10, PINK), (.04, .02, .34, .12, HONEY), (0, -.04, .47, .02, SAGE_LIGHT)):
        def point(t):
            return x0+x+lean*t, y0+t, z0+z
        s.rod(color, .036, [point(.06), point(tall)], 10, True)
        s.rod(CREAM, .038, [point(tall*.74), point(tall*.82)], 10, True)


def parcel():
    """One finished parcel, wrapped in paper and tied with a bow."""
    s = Lane("pastime_parcel")
    s.body(HONEY_LIGHT, (0, .085, 0), (.17, .085, .125), .3, .28, lat=8, lon=22)
    s.body(BERRY, (0, .087, 0), (.030, .090, .130), .3, .35, lat=8, lon=16)
    s.body(BERRY, (0, .087, 0), (.175, .090, .026), .3, .35, lat=8, lon=16)
    bow(s, (0, .17, 0), .082, BERRY)
    s.body(CREAM, (.095, .172, .07), (.042, .007, .028), .5, .4, lat=4, lon=10)
    return s


def gauge():
    """A staff gauge: a tall glass tube on a painted board, with shells and reeds at its foot."""
    s = Lane("pastime_gauge")
    s.rocks([(-.26, .10, .20), (.24, .14, .17), (.02, -.20, .22), (-.06, .26, .12), (.34, -.10, .12)])
    s.turned(SOIL_DARK, [(0, 0), (.085, 0), (.08, .4), (.072, 1.62), (.05, 1.68), (0, 1.69)], (0, -.07), 12)
    s.lashing((0, .46, -.07), .088, 4, .038)
    # The board, with a rounded head like a loaf.
    s.body(CREAM, (0, 1.02, .03), (.25, .53, .045), .2, .2, lat=8, lon=22)
    s.body(TEAL_DARK_LIGHT, (0, 1.02, .012), (.285, .565, .042), .2, .2, lat=8, lon=22)
    # Marks: long ones every other step, painted in the same colors as the page.
    for k in range(11):
        y = .60+.084*k
        long = .085 if k % 5 == 0 else .05
        s.stroke("prop", BERRY if k % 5 == 0 else SOIL_DARK, [(.20-long, y), (.20, y)], .024 if k % 5 == 0 else .016, .07, .01)
    # The tube and its caps. The float is its own model.
    s.body(TEAL_DARK_LIGHT, (-.07, 1.02, .095), (.062, .47, .035), .25, .5, lat=8, lon=16)
    s.add("emit_water", SAGE_LIGHT, superquadric((-.07, .78, .118), (.046, .20, .022), .35, .6, None, 7, 14))
    for y in (.53, 1.51):
        s.body(HONEY, (-.07, y, .10), (.082, .042, .058), .5, .6, lat=6, lon=14)
    # A small roof with a tin duck-tail vane keeps rain off the board.
    for side in (-1, 1):
        s.body(ORANGE, (side*.17, 1.67, .03), (.215, .035, .15), .35, .3, rotation_to((side*.48, 1, 0)), 6, 16)
    s.body(CLAY, (0, 1.755, .03), (.04, .04, .165), .6, .8, lat=6, lon=10)
    # A lantern hangs from a bent arm, so the marks can be read at night.
    s.rod(SOIL_DARK, .018, [(.06, 1.46, -.07), (.30, 1.50, -.02), (.43, 1.47, .03)], 7, True)
    lantern(s, (.43, 1.47-.205*1.3, .03), 1.3)
    for x, z, size, seed in ((-.34, -.06, .34, .3), (.22, -.22, .40, 1.1)):
        s.tuft((x, .02, z), size, 7, seed=seed)
    for x, z in ((.16, .30), (-.22, .32)):
        s.body(PINK, (x, .035, z), (.055, .032, .045), .8, 1, rotation_to((.2, 1, .2)), 6, 10)
    return s


def gauge_float():
    """A cork float shaped like a small duck. Its middle is the water line."""
    s = Lane("pastime_float")
    s.body(HONEY, (0, .012, 0), (.056, .040, .046), .9, 1, lat=8, lon=14)
    s.body(HONEY, (.026, .066, .004), (.034, .034, .034), 1, 1, lat=8, lon=12)
    s.body(ORANGE, (.062, .060, .006), (.020, .010, .016), .9, 1, lat=5, lon=8)
    s.body(HONEY, (-.056, .034, 0), (.022, .014, .020), .9, 1, rotation_to((-.5, 1, 0)), 5, 8)
    s.bead(INK, (.040, .076, .032), .0075)
    return s


def den():
    """A warm stone arch with a dark way in at the front, a flat basking rock and shore plants."""
    s = Lane("pastime_den")
    s.body(ROCK_SHADOW, (-.33, .15, -.12), (.23, .19, .25), .75, .8, rotation_to((.14, 1, .05)), 8, 14)
    s.body(ROCK, (.33, .14, -.12), (.22, .18, .25), .75, .8, rotation_to((-.12, 1, .08)), 8, 14)
    s.body(ROCK_SHADOW, (0, .15, -.34), (.34, .20, .16), .75, .8, None, 8, 14)
    s.body(SOIL_DARK, (0, .13, -.17), (.25, .14, .15), .8, .9, None, 7, 14)
    s.body(ROCK_LIGHT, (.01, .36, -.13), (.47, .105, .33), .7, .75, rotation_to((.05, 1, .10)), 8, 20)
    s.body(SAGE, (-.14, .445, -.20), (.20, .040, .15), .8, .9, rotation_to((.05, 1, .10)), 6, 14)
    s.body(SAGE_LIGHT, (-.24, .46, -.12), (.10, .038, .09), .8, .9, None, 6, 12)
    # A welcome mat of smooth pebbles, and a snail shell on the roof.
    for k, (x, z, r) in enumerate(((-.16, .24, .065), (.02, .30, .075), (.18, .23, .06), (-.30, .30, .05), (.31, .34, .05), (.10, .42, .045), (-.10, .43, .05))):
        s.body((SAND, CREAM, ROCK_LIGHT)[k % 3], (x, .016, z), (r, .022, r*.8), .8, 1, None, 5, 10)
    s.body(PINK, (.24, .50, -.06), (.072, .062, .052), .9, 1, None, 7, 12)
    s.body(CREAM, (.245, .505, -.012), (.040, .036, .014), .9, 1, None, 5, 10)
    s.body(PINK, (.245, .507, .002), (.019, .018, .008), .9, 1, None, 5, 8)
    lantern(s, (-.50, 0, .26), 1.05)
    s.tuft((-.55, .0, .04), .36, 8, seed=.5)
    s.tuft((.54, .0, -.20), .44, 9, seed=1.7)
    s.flowers((.50, .02, .16), .22, 4, CREAM, .4)
    return s


# The skink is fresh green, so it shows up on the red shore.
SKIN, BELLY, BACK, STRIPE = "#B9E28A", "#FFF3C9", "#5FB878", "#2C7A63"


def skink_body():
    """The long body, from neck (+X) to hips, with soft stripes along the back."""
    s = Lane("pastime_skink_body")
    s.body(SKIN, (0, .052, 0), (.150, .044, .060), .9, 1, None, 8, 18)
    s.body(BELLY, (.005, .041, 0), (.140, .036, .054), .9, 1, None, 7, 16)
    s.body(BACK, (-.005, .072, 0), (.132, .029, .030), .9, 1, None, 7, 16)
    for side in (-1, 1):
        s.rod(STRIPE, .0085, [(.115, .074, side*.030), (.05, .086, side*.040), (-.04, .085, side*.040), (-.115, .070, side*.028)], 6, True)
    for k in range(5):
        s.bead(HONEY_LIGHT, (.085-.043*k, .0995-.0012*(k-2)**2, 0), .0085)
    return s


def skink_head():
    """A broad, round head on a short neck. It turns on the neck at the middle."""
    s = Lane("pastime_skink_head")
    s.body(SKIN, (.015, .010, 0), (.050, .038, .046), .9, 1, None, 7, 12)
    s.body(SKIN, (.078, .022, 0), (.066, .046, .058), .9, 1, None, 9, 16)
    s.body(BELLY, (.084, .007, 0), (.062, .032, .052), .9, 1, None, 7, 14)
    s.body(BACK, (.066, .050, 0), (.046, .020, .032), .9, 1, None, 6, 12)
    for side in (-1, 1):
        s.body(CREAM, (.092, .042, side*.042), (.0235, .0235, .0155), 1, 1, None, 7, 12)
        s.body(INK, (.095, .043, side*.049), (.0180, .0190, .0125), 1, 1, None, 7, 12)
        s.bead(CREAM, (.103, .050, side*.0605), .0052)
        s.body(PINK, (.092, .013, side*.050), (.0135, .0085, .0060), 1, 1, None, 5, 8)
        s.bead(SOIL_DARK, (.1425, .027, side*.012), .0032)
    # A small smile.
    s.rod(SOIL_DARK, .0030, [(.118, .009, -.0430), (.139, .006, -.024), (.1465, .0055, 0), (.139, .006, .024), (.118, .009, .0430)], 5, True)
    return s


def skink_tail(name, color, light):
    s = Lane("pastime_skink_"+name)
    points = np.array([(0, .046, 0), (-.06, .043, .006), (-.12, .036, .022), (-.18, .029, .030), (-.24, .022, .018), (-.29, .018, -.008), (-.32, .017, -.030)])
    for k in range(18):
        t = k/17*(len(points)-1)
        i = min(int(t), len(points)-2)
        p = points[i]+(points[i+1]-points[i])*(t-i)
        r = .040*(1-k/17)**.8+.012
        s.body(SKIN if k < 2 else light if k % 4 == 1 else color, tuple(p), (.024, r*.92, r), .95, 1, None, 6, 10)
    return s


def skink_legs(name, pair):
    """Two opposite feet, which step together."""
    s = Lane("pastime_skink_"+name)
    for x, side in pair:
        ahead = .020 if x > 0 else -.012
        s.rod(SKIN, .0165, [(x, .046, side*.040), (x+ahead*.4, .040, side*.082), (x+ahead, .014, side*.100)], 8, True)
        s.body(CREAM, (x+ahead+.010, .011, side*.104), (.022, .011, .017), .9, 1, None, 5, 8)
        for k in (-1, 0, 1):
            s.bead(CREAM, (x+ahead+.032-.003*abs(k), .009, side*.104+k*.012), .0072)
    return s


def models():
    yield table()
    yield parcel()
    yield gauge()
    yield gauge_float()
    yield den()
    yield skink_body()
    yield skink_head()
    yield skink_tail("tail_0", DEEP_TEAL, TEAL_DARK_LIGHT)
    yield skink_tail("tail_1", PINK, CREAM)
    yield skink_tail("tail_2", HONEY, ORANGE)
    yield skink_legs("legs_0", ((.085, 1), (-.085, -1)))
    yield skink_legs("legs_1", ((.085, -1), (-.085, 1)))


if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets/voxels_cute"
    for model in models():
        model.write_glb(out / f"{model.name}.glb")
        points = np.concatenate([p for colors in model.parts.values() for chunks in colors.values() for p, _, _ in chunks])
        print(model.name, "triangles", sum(len(i) for colors in model.parts.values() for chunks in colors.values() for _, _, i in chunks),
              "reach", np.abs(points[:, [0, 2]]).max().round(3), "top", points[:, 1].max().round(3))
