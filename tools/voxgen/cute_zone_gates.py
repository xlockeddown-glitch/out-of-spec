"""Street kit pieces for the two tunnel mouths. Run this file to build the four GLBs."""
from math import cos, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import rotation_to
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, ICE, ICE_LIGHT, INK,
                         ROCK, ROCK_SHADOW, SAND, SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane
from cute_track_gates import DRIFT, SNOW, drift

COPPER = "#DE7742"


def lip(cold):
    """Roll down into the uneven rock. The kit sits on the nearly level crown at y = 0."""
    s = Lane("ice_lip" if cold else "basalt_lip")
    s.body(ICE if cold else INK, (0, -.64, 0), (.95, .68, .91), .57, .91, lat=9, lon=18)
    s.body(DRIFT if cold else ROCK_SHADOW, (-.06, -.28, .02), (.95, .35, .94),
           .58, .87, rotation_to((.05, 1, -.06)), 8, 18)
    for k in range(7):
        a = tau*k/7
        r = .22+.05*sin(3*a)
        s.body((SNOW if k % 2 else DRIFT) if cold else (ROCK if k % 2 else INK),
               (.77*cos(a), -.28+.075*cos(2*a), .72*sin(a)), (r, .25, r),
               .77 if cold else .51, .84, rotation_to((.22*sin(a), 1, .2*cos(a))), 5, 9)
    if cold:
        # StreetKit can pick just one art_* part, in the coordinates of the matching kit piece.
        s.on("art_lamp", SNOW, (-.03, 1.209, 0), (.19, .106, .188), .81, 1)
        s.on("art_lamp", DRIFT, (.12, .076, .06), (.305, .17, .236), .84, 1)
        s.on("art_pole", SNOW, (-.09, 3.324, .103), (.647, .085, .107), .8, .91)
        s.on("art_pole", SNOW, (0, 1.822, .18), (.19, .078, .151), .8, .93)
        for side in (-1, 1):
            s.on("art_sign", SNOW, (.435*side, 1.7, .02), (.417, .104, .136), .77, .9)
            s.on("art_sign", ICE_LIGHT, (.62*side, 1.92, 0), (.112, .084, .115), .86, 1)
            # Quilted sleeves between the brass bands and the bend of the farm's pipe.
            for i in range(3):
                s.on("art_frost_pipe", CREAM if i == 1 else ICE_LIGHT, (side*(.159+.072*i), .6, 0),
                     (.198, .047, .198), .59, 1, rotation_to((1, 0, 0)))
    return s


def windbreak():
    """A bowed, quilted screen laced to a pair of old coolant lines."""
    s = Lane("windbreak")
    drift(s, (0, .06), (1.23, .38), ((-.71, 0, .47, .31), (.63, .06, .38, .17)))
    for side in (-1, 1):
        x = side*.98
        s.turned(DEEP_TEAL, [(.14, -.21), (.14, .28), (.092, .36), (.084, 1.43),
                             (.12, 1.47), (.11, 1.54), (0, 1.56)], (x, 0))
        s.body(SNOW, (x, 1.54, 0), (.156, .103, .146), .79, .93)
        for y in (.36, 1.17):
            s.lashing((x, y, 0), .103, 3, .048)
            s.rod(HONEY, .039, [(x, y+.04, .1), (.77*side, y+.04, .1)])
    for i in range(-3, 4):
        x = i*.236
        z = -.14*(1-x*x)
        s.body(TEAL_DARK_LIGHT if i != -2 else BERRY, (x, .82, z),
               (.142, .57-.1*z, .117), .49, .76, lat=7, lon=10)
        for y in (.44, 1.18):
            s.bead(SAND, (x, y, z+.104), .035)
    seam = [(x, 1.38-.074*(1-x*x), -.14*(1-x*x)) for x in np.linspace(-.93, .93, 12)]
    s.rod(DEEP_TEAL, .095, seam, 9)
    s.rod(SNOW, .093, [(x, y+.093, z-.01) for x, y, z in seam[:-2]], 9, True)
    return s


def copper_rail():
    """Twisted salvage rope knotted to copper sleeves on two short basalt pins."""
    s = Lane("copper_rail")
    for x in (-1.12, 1.12):
        s.turned(INK, [(.18, -.21), (.2, .14), (.103, .26), (.1, 1.03), (0, 1.06)], (x, 0))
        s.turned(COPPER, [(.11, .21), (.155, .25), (.145, .32), (.106, .37),
                          (.107, .95), (.156, .98), (.148, 1.06), (.082, 1.125), (0, 1.14)], (x, 0))
        s.disc(HONEY, (x, .98, 0), .158, .026)
        s.lashing((x, .74, 0), .126, 3, .065)
        s.lashing((x, .4, 0), .113, 2, .044, SOIL_DARK)
        s.bead(CLAY, (x, .61, .099), .05)
    for y, sag, r, colors in ((.814, .215, .04, (SAND, CREAM)), (.431, .167, .026, (CLAY, SOIL_DARK))):
        for i, color in enumerate(colors):
            pts = []
            for t in np.linspace(0, 1, 49):
                a = tau*(t*8+i*.5)
                pts.append((2.24*t-1.12, y-sag*4*t*(1-t)+r*.61*sin(a), r*.61*cos(a)))
            s.rod(color, r, pts, 6)
    return s


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (lip(True), lip(False), windbreak(), copper_rail()):
        model.write_glb(target / (model.name + ".glb"))
