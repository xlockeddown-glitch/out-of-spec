"""Instruments, mail and workshop salvage for StationPlazas. Metres, Y up, front +Z."""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import rotation_to
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, ICE, INK, ROCK, ROCK_SHADOW,
                         SAGE, SAND, SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane


def pedestal(s, color):
    """The same old wheel hub carries both instruments."""
    s.turned(ROCK_SHADOW, [(0, 0), (.43, 0), (.48, .07), (.46, .16), (.33, .21), (0, .21)])
    s.turned(color, [(.32, .18), (.31, .26), (.17, .41), (.13, .94), (.19, 1), (0, 1)])
    s.lashing((0, .65, 0), .144)
    for a in np.linspace(0, tau, 6, False):
        s.disc(HONEY, (.38*cos(a), .19, .38*sin(a)), .04, .028, lon=6)


def wind_meter():
    """A big needle gauge and a rotor made from three ladles."""
    s = Lane("wind_meter")
    pedestal(s, DEEP_TEAL)
    s.rod(SOIL_DARK, .067, [(0, .93, 0), (0, 1.93, 0)])
    for color, z, r, depth in [(DEEP_TEAL, 0, .37, .19), (HONEY, .16, .35, .067),
                                (CREAM, .22, .295, .036)]:
        s.disc(color, (0, 1.12, z), r, depth, (0, 0, 1), 20)
    for a in np.linspace(-.32, pi+.32, 7):
        s.bead(INK, (.23*cos(a), 1.12+.23*sin(a), .257), .023)
    s.rod(BERRY, .025, [(-.06, 1.07, .272), (.15, 1.24, .272)], caps=True)
    s.bead(INK, (0, 1.12, .28), .05)
    s.bead(HONEY, (0, 1.86, 0), .127)
    for a in np.linspace(0, tau, 3, False):
        x, z = .49*cos(a), .49*sin(a)
        s.rod(ROCK_SHADOW, .035, [(0, 1.85, 0), (x, 1.85, z)])
        # Rolled lip, hollow inside and a domed back.
        cup = []
        for r, h in [(0.01, -.15), (.12, -.10), (.18, 0), (.18, .04), (.15, .04), (.12, -.04), (.01, -.11)]:
            cup.append([(x+r*cos(t)*cos(a)-h*sin(a), 1.85+r*sin(t), z+r*cos(t)*sin(a)+h*cos(a))
                        for t in np.linspace(0, tau, 13)])
        s.patch(CLAY, cup, lined=True)
    return s


def notices():
    """Pinned sky charts beneath a bowed rain hood. A hand lamp hangs from one ear."""
    s = Lane("sky_notices")
    for x in (-.56, .56):
        s.rod(SOIL_DARK, .09, [(x, 0, 0), (x, 1.91, 0)])
        s.disc(DEEP_TEAL, (x, .14, 0), .145, .14)
        s.lashing((x, .74, 0), .094, 3)
    s.body(CLAY, (0, 1.34, 0), (.77, .54, .118), .39, .5, lat=10, lon=20)
    s.body(SOIL_DARK, (0, 1.34, .097), (.69, .45, .052), .38, .46, lat=8, lon=16)
    for x, y, color, tilt in [(-.29, 1.38, DEEP_TEAL, .16), (.26, 1.28, CREAM, -.10)]:
        s.body(color, (x, y, .153), (.226, .268, .02), .3, .4, rotation_to((tilt, 1, 0)), 8)
        s.bead(BERRY, (x+.2*tilt, y+.21, .18), .044)
    chain = [(-.43, 1.33, .18), (-.33, 1.46, .18), (-.26, 1.32, .18), (-.16, 1.39, .18)]
    s.rod(SAND, .012, chain)
    for at in chain:
        s.bead(HONEY, at, .035)
    s.disc(CLAY, (.26, 1.27, .18), .115, .016, (0, 0, 1))
    s.rod(DEEP_TEAL, .016, [(.10, 1.20, .20), (.42, 1.33, .20)], caps=True)
    for z in (-.19, -.02, .15):
        s.rod(DEEP_TEAL, .126, [(x, 2.01-.18*x*x, z) for x in np.linspace(-.82, .82, 11)], caps=True)
    s.rod(HONEY, .022, [(.8, 1.84, .15), (.8, 1.6, .15)])
    s.lantern_at((.8, 1.43, .15))
    return s


def lookout():
    """Twin salvaged lenses on a swivel, with padded eyecups and a focus wheel."""
    s = Lane("lookout")
    pedestal(s, CLAY)
    s.disc(HONEY, (0, 1, 0), .23, .08)
    s.body(SOIL_DARK, (0, 1.15, 0), (.46, .13, .17), .48)
    axis = np.array((0, sin(.25), cos(.25)))
    for side in (-1, 1):
        at = np.array((side*.245, 1.39, 0))
        for color, d, r, half in [(INK, -.43, .15, .09), (CLAY, -.26, .14, .15),
                                   (DEEP_TEAL, .07, .22, .31), (HONEY, .29, .23, .06),
                                   (INK, .40, .24, .095), (TEAL_DARK_LIGHT, .49, .19, .035)]:
            s.disc(color, at+axis*d, r, half, axis, 16)
        s.bead(ICE, at+axis*.52+(-.06, .068, 0), .043)
    s.gear(HONEY, (0, 1.57, -.12), .117, .034, 8, .046)
    s.rod(ROCK_SHADOW, .04, [(0, 1.57, -.19), (0, 1.57, .05), (0, 1.21, .05)], caps=True)
    return s


def parcels():
    """Twine crosses the soft post bags. A folded envelope is tucked under the top knot."""
    s = Lane("parcels")
    for x, y, r, h, color in [(-.35, .25, .36, .25, CLAY), (.36, .29, .34, .29, DEEP_TEAL),
                                (-.16, .72, .38, .22, SAND)]:
        s.body(color, (x, y, 0), (r, h, .39), .55, .56, lat=10, lon=16)
        s.body(CREAM, (x, y, 0), (.029, h+.007, .4), .48, .44, lat=10)
        s.body(CREAM, (x, y, 0), (r+.009, h+.007, .029), .48, .44, lat=10)
        s.body(CREAM, (x+.14, y+.02, .38), (.09, .064, .018))
        s.bead(BERRY, (x+.17, y+.04, .399), .025)
    s.body(CREAM, (-.16, .944, 0), (.21, .018, .143), .32, .29, lon=16)
    s.rod(CLAY, .013, [(-.35, .963, -.12), (-.16, .963, .04), (.03, .963, -.12)])
    s.disc(BERRY, (-.16, .968, .04), .052, .018)
    for side in (-1, 1):
        s.rod(SOIL_DARK, .019, [(-.16+side*.12*(1-cos(t)), .993+.054*sin(t), 0)
                                for t in np.linspace(0, tau, 13)])
    return s


def pipe_rack():
    """Three lengths of pipe cradled in two wooden saddles, with dark bores and brass cuffs."""
    s = Lane("pipe_rack")
    for x in (-.51, .51):
        s.body(SOIL_DARK, (x, .115, 0), (.135, .115, .49), .42, .38)
        s.rod(SAND, .046, [(x, .18, -.44), (x, .55, -.43), (x, .93, -.16),
                            (x, .96, .13), (x, .6, .41), (x, .18, .44)])
    for y, z, r, color in [(.42, -.19, .21, CLAY), (.42, .21, .19, DEEP_TEAL), (.75, 0, .18, ROCK)]:
        s.rod(color, r, [(-.78, y, z), (.78, y, z)], 16)
        for side in (-1, 1):
            s.disc(HONEY, (side*.75, y, z), r+.022, .07, (1, 0, 0), 16)
            s.disc(INK, (side*.816, y, z), r*.76, .01, (1, 0, 0), 16)
    return s


def workbench():
    """Splayed legs, a sturdy plank top, parts on pegs and a red bench vise."""
    s = Lane("parts_bench")
    for x in (-.67, .67):
        for z in (-.36, .36):
            s.rod(SOIL_DARK, .085, [(x, .05, z), (x, .87, z*.58)])
            s.disc(ROCK_SHADOW, (x, .072, z), .115, .072)
        s.rod(SOIL_DARK, .072, [(x, .9, -.32), (x, 1.69, -.32)], caps=True)
    for z in (-.34, 0, .34):
        s.body(SAND, (0, .87, z), (.93, .082, .177), .36, .38, lon=16)
    s.rod(CLAY, .092, [(-.78, 1.45, -.32), (.78, 1.45, -.32)], caps=True)
    for x, r, color in [(-.43, .218, HONEY), (.01, .169, ROCK), (.38, .138, SAGE)]:
        s.rod(ROCK_SHADOW, .058, [(x, 1.45, -.32), (x, 1.45, -.08)], caps=True)
        s.gear(color, (x, 1.45, -.16), r, .076, 9)
    s.disc(ROCK_SHADOW, (.48, 1, .16), .21, .07)
    for x in (.375, .61):
        s.body(BERRY, (x, 1.145, .16), (.088, .129, .16), .42)
        s.body(INK, (x, 1.267, .16), (.09, .034, .175), .42)
    s.rod(ROCK, .04, [(.27, 1.12, .16), (.81, 1.12, .16)], caps=True)
    s.rod(HONEY, .027, [(.81, 1.03, .02), (.81, 1.21, .3)], caps=True)
    for i in range(3):
        s.disc((DEEP_TEAL, CLAY, HONEY)[i], (-.5, 1+i*.096, .16), .17-i*.018, .052)
    return s


if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for make in (wind_meter, notices, lookout, parcels, pipe_rack, workbench):
        model = make()
        model.write_glb(out / (model.name + ".glb"))
        print(model.name, model.bounds())
