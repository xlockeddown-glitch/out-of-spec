"""Rock shoulders, windsock and spring at the canyon and aquifer gates. Meters, Y up."""
from math import cos, sin, tau
from pathlib import Path

import numpy as np

from build_models import TEAL
from cute_mesh_glb import rotation_to
from cute_nature import (BERRY, CREAM, DEEP_TEAL, HONEY, ICE, INK, SAGE_DARK, SAND,
                         SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane
from cute_terrain import _loft
from cute_track_gates_2 import COPPER, SHALE, sandstone

WET = "#294554"
JADE = "#338C89"
# Matched on screen to the walls of each hub, where the farm's own copper and teal stood out like plates.
DRY_ROCK = ("#8F5D4E", "#A06A58", "#C4A48C", "#A06A58", "#B18677")
WET_ROCK = ("#2F4A50", "#3E5C60", "#5B8085", "#3E5C60", "#4F7378")


def piece(name):
    s = Lane(name)
    s.name = "cute_zone_" + name
    return s


def shoulder(s, wet, x=0, z=0, size=1, root=.9):
    """The toes sink into the uneven wall. The tones are those of the rock around it."""
    a = np.arange(18)*tau/18
    plan = np.column_stack((np.cos(a), .94*np.sin(a)))
    plan *= size*(.94 + .036*np.sin(3*a) + .02*np.cos(5*a))[:, None]
    dip = .062*np.sin(2*a) + .02*np.cos(3*a)
    colors = WET_ROCK if wet else DRY_ROCK
    _loft(s, (x, z), plan, [
        (0, -root), (.67, -root), (.96, -.73*root), (1, -.43+dip), (.92, -.32+dip),
        (.9, -.28+dip), (.95, -.24+dip), (.99, -.18+dip), (.96, -.09+dip*.5),
        (.87, -.033), (.72, 0), (0, 0),
    ], [(end, "prop", color) for end, color in zip((3, 4, 5, 8, 11), colors)])
    for k in range(5):
        t = tau*k/5+.3
        s.body(colors[k % 2], (x+.8*size*cos(t), -.35, z+.77*size*sin(t)),
               (.19*size, .25, .17*size), .63, .85, rotation_to((.25*sin(t), 1, .2*cos(t))), 5, 9)


def lip(wet):
    """The level crown that the street pieces sit on."""
    s = piece("aquifer_lip" if wet else "valles_lip")
    shoulder(s, wet)
    return s


def windsock():
    """A bent mast, a wire hoop and a tapered, open sleeve sewn from alternating scraps."""
    s = piece("valles_windsock")
    x = -.63
    shoulder(s, False, x, 0, .62, 1.5)
    sandstone(s, x, 0, .37, .39)
    s.rod(DEEP_TEAL, .082, [(x, .19, 0), (x, 1.93, 0), (x+.04, 2.06, 0), (-.42, 2.13, 0)], 10, True)
    s.lashing((x, .44, 0), .092, 4, .048)
    for y in (.78, 1.74, 1.93):
        s.disc(COPPER, (x, y, 0), .112, .048)
    s.bead(HONEY, (-.43, 2.13, 0), .103)

    def ring(t):
        r = .31 - .18*t + .024*sin(tau*t)
        return [(-.12 + 1.22*t, 2.13-.34*t*t+.078*sin(tau*t)+r*cos(a),
                 .13*sin(tau*t)+r*sin(a)) for a in np.linspace(0, tau, 17)]

    for i, color in enumerate((BERRY, CREAM, BERRY, CREAM, BERRY)):
        s.patch(color, [ring(t) for t in np.linspace(i/5, (i+1)/5, 5)], lined=True)
    for t in (0, 1):
        s.rod(HONEY, .026, ring(t), 6)
    for i in (0, 5, 11):
        s.rod(SAND, .019, [(-.42, 2.13, 0), ring(0)[i]], 6)
    return s


def spring():
    """A pocket of water in a dished stone, with an uneven rim and luminous seed heads."""
    s = piece("aquifer_pool")
    a = np.arange(20)*tau/20
    plan = np.column_stack((np.cos(a), .76*np.sin(a)))
    plan *= (.94+.058*np.cos(3*a)+.045*np.sin(4*a))[:, None]
    _loft(s, (0, 0), plan, [
        (0, -.64), (.76, -.64), (.97, -.27), (1, .035), (.95, .12+.05*np.sin(3*a)),
        (.81, .14+.04*np.cos(4*a)), (.73, .087), (.65, .062), (.48, .061), (0, .061),
    ], [(3, "prop", INK), (5, "prop", WET), (6, "prop", DEEP_TEAL),
        (7, "prop", TEAL_DARK_LIGHT), (8, "shine_water", JADE), (9, "shine_water", DEEP_TEAL)])
    for x, z, r in ((-.54, -.21, .33), (-.26, -.5, .2), (.61, .35, .21), (.36, .5, .13)):
        s.body(WET, (x, .11, z), (r, .84*r, .91*r), .69, .85)
        s.body(TEAL_DARK_LIGHT, (x, .91*r+.1, z), (.55*r, .095*r, .34*r), .8, 1)
    s.tuft((-.42, .2, -.3), .55, 7, (SAGE_DARK, JADE, TEAL_DARK_LIGHT))
    for k, (x, h) in enumerate(((-.74, .67), (-.46, .91), (-.23, .61))):
        z = .035-.13*k
        s.rod(JADE, .03, [(-.49, .13, -.19), (x, h*.78, z), (x, h, z)], 7)
        s.on("emit_reeds", TEAL, (x, h, z), (.084, .164, .084), .88, 1, lat=6, lon=9)
        s.bead(ICE, (x, h+.14, z), .046)
    for k, r in enumerate((.14, .31)):
        s.rod(ICE, .015, [(.25+r*cos(t), .075, .06+r*sin(t))
                         for t in np.linspace(k*3, k*3+2.8, 12)], 6, True)
    return s


def pump():
    """A scrap cylinder on a spring. The long handle is lashed down to a stake."""
    s = spring()
    s.name = "cute_zone_aquifer_pump"
    x, z = -.29, .26
    s.turned(DEEP_TEAL, [(.34, -.21), (.35, .17), (.32, .27), (.2, .34), (.17, 1.09),
                         (.235, 1.18), (.24, 1.28), (.17, 1.37), (0, 1.39)], (x, z))
    for y, r in ((.32, .26), (.54, .213), (1.13, .238), (1.28, .263)):
        s.disc(COPPER, (x, y, z), r, .055)
        s.disc(HONEY, (x, y+.025, z), r+.008, .016)
    s.rod(INK, .069, [(x, 1.33, z), (x, 1.65, z)])
    s.gear(SOIL_DARK, (x, 1.62, z+.064), .199, .064, 8)
    s.disc(HONEY, (x, 1.62, z+.115), .078, .068, (0, 0, 1))
    s.rod(COPPER, .072, [(-.59, 1.52, z), (x, 1.62, z), (.06, 1.58, z),
                         (.23, 1.43, z), (.58, .93, z), (.8, .88, z)], 9, True)
    s.rod(SOIL_DARK, .092, [(.57, .93, z), (.9, .86, z)], 9, True)
    s.rod(DEEP_TEAL, .067, [(.71, .14, z+.1), (.71, 1.04, z+.1)], 8, True)
    s.lashing((.71, .81, z+.04), .132, 4, .058)
    s.rod(COPPER, .091, [(x, .89, z), (-.09, .89, z), (.13, .89, .08),
                         (.22, .86, .06), (.25, .78, .06), (.25, .67, .06)], 10)
    s.disc(DEEP_TEAL, (.25, .65, .06), .129, .054)
    for y, r in ((.565, .05), (.29, .067)):
        s.on("shine_water", TEAL, (.25, y, .06), (r, r*1.57, r), 1, 1, lat=6, lon=9)
    return s


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (lip(False), lip(True), windsock(), spring(), pump()):
        model.write_glb(target / (model.name + ".glb"))
