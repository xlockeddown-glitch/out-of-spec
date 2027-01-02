"""The canyon road and sinkhole approaches. Run this file to rebuild their street kit models."""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from build_models import TEAL
from cute_mesh_glb import rotation_to
from cute_nature import (CREAM, DEEP_TEAL, HONEY, ICE, ROCK, ROCK_LIGHT, ROCK_SHADOW, SAGE, SAGE_DARK,
                         SAGE_LIGHT, SAND, SOIL_DARK, SOIL_TOP, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane
from cute_terrain import _loft
from cute_track_gates import mound

# The red and sunlit faces of RoadLandmarks' slot canyon.
SHALE, COPPER = "#B75949", "#DC7955"


def sandstone(s, x, z, width, height):
    """Eroded shelves. The cream seam follows the same dip around the whole stone."""
    a = np.arange(14)*tau/14
    plan = np.column_stack((np.cos(a), .82*np.sin(a)))
    plan *= (width*(1 + .07*np.sin(3*a+x) + .04*np.cos(5*a)))[:, None]
    dip = .085*np.sin(a+.5) + .035*np.cos(3*a)
    _loft(s, (x, z), plan, [
        (0, -.36), (.88, -.36), (1, .12*height), (.97, height*(.29+dip)),
        (.81, height*(.37+dip)), (.82, height*(.51+dip)), (.9, height*(.58+dip)),
        (.88, height*(.76+dip)), (.78, height*(.89+dip)), (.53, height*(.96+.4*dip)), (0, height),
    ], [(3, "prop", SHALE), (4, "prop", COPPER), (5, "prop", CREAM),
        (7, "prop", SHALE), (10, "prop", COPPER)])


def canyon_post():
    """A trail marker braced in rock, with wind chimes cut from three lengths of tubing."""
    s = Lane("canyon_post")
    sandstone(s, 0, 0, .58, 1.36)
    sandstone(s, -.4, .23, .31, .57)
    s.turned(SOIL_DARK, [(0, 1), (.25, 1), (.2, 3.9), (.16, 4.06), (0, 4.1)])
    s.lashing((0, 1.38, 0), .25, 4, .078)
    s.lashing((0, 3.63, 0), .215, 4, .07)
    for y in (3.53, 3.94):
        s.disc(SHALE, (0, y, 0), .34, .086)
    s.body(SAND, (0, 4.05, 0), (.31, .16, .3), .82, 1)
    s.rod(SOIL_TOP, .095, [(0, 3.24, 0), (0, 3.36, .48)], 10, True)
    s.rod(SOIL_DARK, .08, [(-.49, 3.35, .46), (.49, 3.35, .46)], 9, True)
    s.lashing((0, 3.1, 0), .225, 4, .067)
    for x, bottom in ((-.32, 2.42), (0, 2.09), (.32, 2.26)):
        s.rod(SAND, .023, [(x, 3.35, .46), (x, bottom, .46)], 6)
        s.turned(HONEY, [(.067, bottom+.17), (.1, bottom+.09), (.106, bottom+.16),
                         (.079, 3.08), (.06, 3.14), (0, 3.14)], (x, .46), 10)
        s.bead(DEEP_TEAL, (x, bottom, .46), .072)
    s.lantern_at((0, 1.75, .32), 1.48)
    return s


def hoodoo(s, x, z, width, height, turn=0.):
    """A soft pillar worn into three layers. Each layer stands back from the one below, so the
    cream seams also show from the game's high camera."""
    a = np.arange(18)*tau/18
    plan = np.column_stack((np.cos(a), .88*np.sin(a)))
    plan *= (width*(1 + .06*np.sin(3*a+turn) + .035*np.cos(5*a+turn*2)))[:, None]
    dip = .022*np.sin(a+turn)
    rings = [(1.04, .06), (1.03, .21), (.97, .28), (.86, .32), (.80, .36), (.80, .42), (.88, .46), (.91, .54),
             (.87, .62), (.76, .67), (.69, .70), (.68, .76), (.74, .80), (.73, .88), (.62, .95), (.36, .99)]
    _loft(s, (x, z), plan, [(0, -.36), (.98, -.36), *((r, height*(y+dip)) for r, y in rings), (0, height)],
          [(5, "prop", SHALE), (7, "prop", CREAM), (11, "prop", COPPER), (13, "prop", CREAM), (18, "prop", SHALE)])


def canyon_stones():
    """Three banded pillars of different heights, standing in their own red sand."""
    s = Lane("canyon_stones")
    mound(s, SHALE, (.02, .05), (.80, .66), .07, .10, .7)
    hoodoo(s, -.20, -.12, .40, 1.12, .4)
    hoodoo(s, .36, -.02, .31, .70, 2.1)
    hoodoo(s, .04, .37, .23, .40, 4.)
    for x, z, r in ((-.54, .26, .09), (.44, .42, .07)):
        s.body(COPPER, (x, .06, z), (r, r*.75, r*.9), .8, .9, None, 5, 9)
    return s


def rope_rail():
    s = Lane("rope_rail")
    for x in (-.87, .87):
        sandstone(s, x, 0, .21, .26)
        s.turned(SOIL_TOP, [(.12, -.09), (.105, .92), (.125, 1.04), (.1, 1.1), (0, 1.13)], (x, 0), 10)
        s.disc(SHALE, (x, .98, 0), .14, .06)
        s.lashing((x, .77, 0), .115, 3, .052)
    for y, sag in ((.82, .19), (.51, .14)):
        s.rod(SAND, .048, [(.87*t, y-sag*(1-t*t), .046*sin(pi*t)) for t in np.linspace(-1, 1, 11)])
    return s


def moss(s, x, z, r, stone=ROCK):
    """A gray stone with moss lying over its crown."""
    s.body(stone, (x, .12*r, z), (r, .72*r, .87*r), .77, .8, lat=7, lon=13)
    for dx, dz, size, color in ((-.16, -.06, .74, SAGE_DARK), (.30, .18, .50, SAGE), (-.08, .46, .30, SAGE_LIGHT)):
        s.body(color, (x+dx*r, .6*r, z+dz*r), (size*r, size*r*.40, size*r*.82),
               .86, 1, rotation_to((dx, 1, dz)), 5, 9)


def moss_stones():
    s = Lane("moss_stones")
    mound(s, SAGE_DARK, (.04, .04), (.72, .56), .035, .12, 1.6)
    moss(s, -.2, -.02, .47)
    moss(s, .36, -.08, .33, ROCK_LIGHT)
    moss(s, .12, .36, .19, ROCK_SHADOW)
    s.tuft((.50, .02, .24), .34, 6)
    return s


def mushroom(s, x, z, r):
    s.turned(ICE, [(.44*r, -.05), (.45*r, .6*r), (.27*r, 1.3*r), (.4*r, 1.7*r)], (x, z), 10)
    s.body(TEAL_DARK_LIGHT, (x, 1.6*r, z), (r, .37*r, r), .74, 1)
    s.on("emit_caps", TEAL, (x, 1.85*r, z), (1.05*r, .61*r, 1.05*r), .95, 1, lat=7)
    for a in (0, 2, 4):
        s.body(ICE, (x+.61*r*cos(a), 2.33*r, z+.61*r*sin(a)), (.2*r, .07*r, .2*r),
               1, 1, rotation_to((.48*cos(a), 1, .48*sin(a))), 4, 7)


def glowcaps():
    s = Lane("glowcaps")
    mound(s, SAGE_DARK, (0, .02), (.52, .46), .035, .12, .3)
    moss(s, .15, -.17, .30)
    for x, z, r in ((-.22, -.07, .29), (.19, .11, .2), (-.09, .29, .14)):
        mushroom(s, x, z, r)
    return s


def handwheel(s, y, z):
    s.disc(DEEP_TEAL, (0, y, z-.12), .09, .14, (0, 0, 1))
    s.rod(SHALE, .047, [(.25*cos(a), y+.25*sin(a), z) for a in np.linspace(0, tau, 17)])
    for a in (pi/4, -pi/4):
        s.rod(COPPER, .033, [(d*cos(a), y+d*sin(a), z) for d in (-.25, .25)], 6)
    s.disc(HONEY, (0, y, z), .088, .07, (0, 0, 1))


def aquifer_post():
    """A narrow standpipe with a glowing water level and a brass-capped valve."""
    s = Lane("aquifer_post")
    s.turned(DEEP_TEAL, [(0, -.36), (.43, -.36), (.43, .19), (.38, .3), (.29, .34),
                         (.26, 1.55), (.19, 1.66), (.18, 3.98), (0, 4.01)])
    for y, r in ((.43, .31), (1.46, .31), (1.8, .25), (2.98, .25), (3.55, .31), (3.92, .31)):
        s.disc(COPPER, (0, y, 0), r, .095)
        s.disc(HONEY, (0, y, 0), r+.012, .025)
    handwheel(s, 1, .34)
    s.rod(COPPER, .076, [(-.14, 1.27, 0), (-.31, 1.4, 0), (-.35, 1.55, 0),
                         (-.35, 3.02, 0), (-.3, 3.15, 0), (0, 3.21, 0)], 10)
    s.on("emit_water", TEAL, (0, 2.39, .18), (.107, .54, .107), .48, 1)
    for y in (2.08, 2.36, 2.64):
        s.disc(DEEP_TEAL, (0, y, .18), .127, .026)
    s.lashing((0, 3.65, 0), .188, 4, .058)
    s.body(COPPER, (0, 4.02, 0), (.295, .185, .295), .84, 1)
    s.bead(HONEY, (0, 4.2, 0), .089)
    return s


def drip_barrel():
    s = Lane("drip_barrel")
    mound(s, SAGE_DARK, (0, .02), (.57, .48), .03, .12, 2.4)
    s.body(SOIL_DARK, (.09, -.035, 0), (.35, .094, .35), .64, 1)
    s.barrel((.09, 0), .39, .84)
    s.disc(TEAL_DARK_LIGHT, (.09, .805, 0), .289, .021)
    s.lashing((.09, .71, 0), .36, 2, .047)
    s.rod(COPPER, .084, [(-.43, -.14, 0), (-.43, 1.14, 0), (-.39, 1.28, 0), (-.25, 1.34, 0),
                         (-.04, 1.34, 0), (.06, 1.29, 0), (.09, 1.17, 0)], 10)
    for x, y in ((-.43, .23), (-.43, .95), (.09, 1.17)):
        s.disc(DEEP_TEAL, (x, y, 0), .12, .059)
    s.body(TEAL, (.09, 1.02, 0), (.058, .087, .058), 1, 1)
    s.rod(ICE, .014, [(.09+.14*cos(a), .828, .14*sin(a)) for a in np.linspace(0, tau, 13)], 6)
    moss(s, -.28, .2, .24)
    return s


def water_pipe():
    s = Lane("water_pipe")
    for side in (-1, 1):
        mound(s, SAGE_DARK, (side*.56, .03), (.25, .25), .05, .12, side+2.)
    s.rod(COPPER, .136, [(-.58, -.16, 0), (-.58, .36, 0), (-.51, .5, 0), (-.37, .56, 0),
                         (.37, .56, 0), (.51, .5, 0), (.58, .36, 0), (.58, -.16, 0)], 12)
    for side in (-1, 1):
        s.disc(DEEP_TEAL, (side*.58, .17, 0), .19, .101)
        s.disc(HONEY, (side*.34, .56, 0), .17, .043, (1, 0, 0))
    handwheel(s, .56, .27)
    s.tuft((-.43, -.04, .22), .38, 6)
    return s


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (canyon_post(), canyon_stones(), rope_rail(), aquifer_post(),
                  moss_stones(), glowcaps(), drip_barrel(), water_pipe()):
        model.write_glb(target / (model.name + ".glb"))
