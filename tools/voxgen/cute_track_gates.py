"""Farm ends of the zone tracks. Run this file to rebuild just the street kit pieces below."""
from math import cos, pi, sin, tau
from pathlib import Path

from cute_mesh_glb import rotation_to
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, ICE, ICE_LIGHT, INK, ORANGE,
                         POD_BLUE, ROCK, ROCK_SHADOW, SAND, SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane

SNOW = "#F6FBFF"


def post(cold):
    """A reclaimed boiler with a pressure dial, a bent return pipe and a tied-on cable spool."""
    s = Lane("polar_post" if cold else "olympus_post")
    shell, trim = (TEAL_DARK_LIGHT, DEEP_TEAL) if cold else (CLAY, INK)
    s.turned(trim, [(0, -.16), (.57, -.16), (.59, .12), (.52, .24), (.42, .28)])
    s.turned(shell, [(.41, .19), (.46, .41), (.44, 1.56), (.37, 1.72),
                     (.25, 1.82), (.23, 3.86), (.16, 4.01), (0, 4.04)])
    for y, r in ((.48, .47), (1.48, .46), (2.54, .27), (3.59, .29)):
        s.turned(trim, [(r-.06, y-.10), (r+.03, y-.065), (r+.03, y+.065), (r-.06, y+.10)])
        s.disc(HONEY, (0, y, 0), r+.038, .023)
    for k in range(8):
        a = tau*k/8
        s.bead(SAND, (.485*cos(a), .48, .485*sin(a)), .05)
    s.rod(trim, .103, [(.31, .75, 0), (.57, .75, 0), (.65, .86, 0), (.65, 2.8, 0),
                       (.60, 2.94, 0), (.48, 2.99, 0), (.14, 2.99, 0)], 10)
    for y in (1.16, 2.5):
        s.disc(HONEY, (.65, y, 0), .15, .063)
    for color, r, z in ((trim, .37, .42), (HONEY, .31, .49), (CREAM, .26, .54)):
        s.disc(color, (0, 1.08, z), r, .06, (0, 0, 1), 18)
    s.rod(BERRY, .029, [(0, 1.08, .603), (.13, 1.2, .603)], 6, True)
    s.bead(trim, (0, 1.08, .61), .062)
    s.lashing((0, 3.18, 0), .25, 4, .062)
    s.disc(trim, (0, 3.89, 0), .41, .10)
    if cold:
        s.lantern_at((0, 2.18, .36), 1.94)
        s.body(SNOW, (-.04, 4.00, 0), (.47, .20, .45), .8, 1)
        for x, y, r in ((-.24, .22, .44), (.21, .18, .32), (.56, 3.10, .22)):
            s.body(ICE_LIGHT, (x, y, .21 if y < 1 else 0), (r, r*.64, r*.89), .9, 1)
    else:
        for k in range(6):
            a = k*pi/3
            s.on("emit_coal", ORANGE, (.235*cos(a), 2.14, .235*sin(a)), (.055, .22, .055), .7, 1)
        s.turned(INK, [(.30, 3.96), (.38, 4.09), (.34, 4.18), (.24, 4.16), (.22, 4.03)])
        s.on("emit_coal", HONEY, (0, 4.065, 0), (.25, .04, .25), .7, 1)
        s.gear(HONEY, (0, 3.0, .26), .29, .115, 8)
    return s


def snowbank():
    s = Lane("snowbank")
    for x, z, r in ((-.49, -.08, .53), (.23, .1, .68), (.78, -.24, .32), (-.25, .44, .31)):
        s.body(ICE, (x, -.02, z), (r, r*.37, r*.82), .74, .9, lat=5, lon=10)
        s.body(SNOW, (x+.02, .045, z), (r*.94, r*.38, r*.76), .8, .9, lat=6, lon=11)
    return s


def frost_pipe():
    s = Lane("frost_pipe")
    s.rod(DEEP_TEAL, .153, [(-.72, -.13, 0), (-.72, .41, 0), (-.65, .54, 0), (-.49, .60, 0),
                           (.49, .60, 0), (.65, .54, 0), (.72, .41, 0), (.72, -.13, 0)], 12)
    for side in (-1, 1):
        s.disc(POD_BLUE, (.72*side, .16, 0), .22, .12)
        s.disc(HONEY, (.42*side, .6, 0), .205, .062, (1, 0, 0))
        s.body(ICE_LIGHT, (.69*side, .04, .06), (.35, .18, .36), .8, .91)
    s.body(SNOW, (-.08, .76, 0), (.66, .112, .20), .78, .86)
    for x, length in ((-.24, .115), (.16, .18), (.28, .11)):
        s.body(ICE, (x, .71-length, .14), (.055, length, .058), 1, 1)
    return s


def basalt(vent):
    s = Lane("steam_pot" if vent else "cinders")
    for k in range(6):
        a = k*tau/6
        r = .24 + .07*cos(2*a)
        s.body((ROCK_SHADOW, INK, ROCK)[k % 3], (.39*cos(a), .04, .34*sin(a)),
               (r, r*.84, r*.87), .64, .72, rotation_to((.28*cos(a), 1, .24*sin(a))), 5, 9)
    if vent:
        s.turned(INK, [(.36, -.12), (.35, .23), (.25, .32), (.25, .45),
                       (.31, .49), (.29, .55), (.19, .55), (.18, .42)])
        s.disc(CLAY, (0, .34, 0), .283, .052)
        s.on("emit_coal", ORANGE, (0, .48, 0), (.19, .046, .19), .7, 1)
    else:
        s.body(INK, (-.10, .11, 0), (.41, .29, .32), .66, .73)
    return s


def firebrick():
    """Three overlapping ceramic scales with copper edging and rivets."""
    s = Lane("firebrick")
    for k, x in enumerate((-.48, 0, .48)):
        y = .025*k
        for color, up, width in ((SOIL_DARK, -.01, .32), (ORANGE, .045, .305), (ROCK_SHADOW, .098, .267)):
            s.body(color, (x, y+up, 0), (width, .09, width*1.33),
                   .55, .45, rotation_to((-.19, 1, 0)), 5, 12)
        for z in (-.21, .21):
            s.bead(SAND, (x+.11, y+.19, z), .042)
    return s


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (post(True), post(False), snowbank(), frost_pipe(), basalt(False), basalt(True), firebrick()):
        model.write_glb(target / (model.name + ".glb"))
