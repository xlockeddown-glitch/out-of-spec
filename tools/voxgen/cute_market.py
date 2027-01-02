"""Produce stalls and insulated freight for the street kit. Metres, Y up, front +Z."""
from math import cos, pi, sin
from pathlib import Path

import numpy as np

from cute_nature import BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, ROCK_SHADOW, SAGE, SAND, SOIL_DARK
from cute_station_lanes import Lane, _crate


def canopy(s, stripe):
    """Seven padded gores over two bent hoops, with a scallop at each end."""
    for x in (-1.05, 1.05):
        for z in (-.57, .57):
            s.rod(SOIL_DARK, .066, [(x, 0, z), (x, 2.12, z)])
            s.disc(CLAY, (x, .10, z), .105, .10)
            s.lashing((x, 1.83, z), .07, 3, .041)
        s.rod(ROCK_SHADOW, .045, [(x, 2.02+.36*cos(a), .76*sin(a))
                                   for a in np.linspace(-pi/2, pi/2, 13)])
    for i in range(7):
        left = (i-3.5)*.36
        color = stripe if i % 2 == 0 else CREAM
        cloth = []
        for a in np.linspace(-pi/2, pi/2, 15):
            cloth.append([(left+.36*u, 2.02+(.43+.04*sin(pi*u))*cos(a), (.82+.03*sin(pi*u))*sin(a))
                          for u in np.linspace(0, 1, 7)])
        s.patch(color, cloth, lined=True)
        for side in (-1, 1):
            s.body(color, (left+.18, 1.965, side*.815), (.181, .145, .047), .53, .61, lat=8)
    for side in (-1, 1):
        s.rod(SAND, .028, [(side*1.26, 2.02+.43*cos(a), .82*sin(a))
                           for a in np.linspace(-pi/2, pi/2, 15)], caps=True)


def stall(greens):
    s = Lane("market_greens" if greens else "market_fruit")
    canopy(s, SAGE if greens else BERRY)
    # Thick turned rails and a bowed counter, with slats on both faces.
    for z in (-.55, .51):
        for i in range(9):
            x = (i-4)*.224
            s.body(CLAY if i % 2 else SAND, (x, .43, z), (.112, .34, .048), .38, .55)
        for y in (.15, .7):
            s.rod(SOIL_DARK, .056, [(-1.05, y, z), (1.05, y, z)], caps=True)
    s.body(SAND, (0, .78, 0), (1.1, .095, .68), .34, .24, lat=8, lon=20)
    for x, veg in zip((-.65, 0, .65), ("carrot", "cabbage", "tomato") if greens else
                      ("tomato", "carrot", "tomato")):
        _crate(s, (x, .87, .31), -.03*x, veg, (.285, .15, .24))
    # Jars on the high shelf and a salvaged hand lamp each side.
    s.body(SOIL_DARK, (0, 1.05, -.31), (.99, .19, .26), .34, .3, lon=16)
    for i in range(5):
        x = (i-2)*.35
        s.turned((HONEY, BERRY, SAGE)[i % 3], [(0, 1.24), (.118, 1.24), (.138, 1.31),
                 (.138, 1.46), (.09, 1.51), (0, 1.51)], (x, -.31), 10)
        s.disc(CREAM, (x, 1.525, -.31), .115, .036)
    for x in (-.9, .9):
        s.rod(ROCK_SHADOW, .023, [(x, 2.16, .54), (x, 1.78, .54)])
        s.lantern_at((x, 1.57, .54), 1.15)
    return s


def cargo():
    """Two pressure bags and a smaller parcel, with webbing and brass clasps."""
    s = Lane("market_cargo")
    for z in (-.32, .32):
        s.body(SOIL_DARK, (0, .075, z), (.87, .075, .105), .4, .38)
    for i in range(5):
        s.body(SAND, ((i-2)*.36, .19, 0), (.175, .05, .55), .36, .32)
    for x, y, color in ((-.45, .525, DEEP_TEAL), (.45, .525, CLAY), (-.11, 1.09, HONEY)):
        s.body(color, (x, y, 0), (.44, .29, .49), .58, .53, lat=10, lon=20)
        for side in (-1, 1):
            xx = x+side*.245
            s.body(SOIL_DARK, (xx, y, 0), (.048, .296, .499), .51, .25, lat=10, lon=16)
            s.body(HONEY, (xx, y, .49), (.073, .067, .023))
            s.body(ROCK_SHADOW, (xx, y, .512), (.044, .033, .012))
        s.handle(CREAM, .023, [(x-.114, y+.038, .49), (x-.084, y-.04, .54),
                                 (x+.084, y-.04, .54), (x+.114, y+.038, .49)])
    return s


if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (stall(False), stall(True), cargo()):
        model.write_glb(out / (model.name + ".glb"))
        print(model.name, model.bounds())
