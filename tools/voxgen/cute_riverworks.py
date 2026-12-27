"""Run python tools/voxgen/cute_riverworks.py [names...] for the models and sheets."""
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

import build_fuel as f
import build_short_measure as b
from cute413_shuttle import Hopper, X, Y, Z
from cute_round_buildings import sheet


def dial(m: Hopper, at: np.ndarray, radius: float, axis: np.ndarray = Z,
         needle: bool = True) -> None:
    up = np.cross(axis, X)
    for depth, r, paint in [(-.13, 1, b.INK), (-.06, .92, b.GOLD), (0, .81, b.MILK)]:
        m.disc("dial", paint, at+depth*radius*axis, axis, radius*r, radius*.15, 28)
    for a in np.linspace(-1.32, 1.32, 7):
        v = (cos(a)*up+sin(a)*X)*radius
        m.pipe("dial", b.INK, [at+t*v+.078*radius*axis for t in (.55, .72)], .036*radius, 6)
    if needle:
        hub = at+radius*(.11*axis-.15*up)
        m.pipe("dial", b.ENAMEL, [hub, hub+radius*(.47*up-.33*X)], .06*radius)
        m.disc("dial", b.INK, hub, axis, radius*.15, radius*.12)


def drop(m: Hopper, at: np.ndarray, size: float, paint: str) -> None:
    a = np.arange(16)*pi/8
    ring = np.c_[np.cos(a), a*0, -.24*np.sin(a)]
    m.skin("badge", paint, [at+size*(r*ring+y*Y) for y, r in
                            [(-1, .06), (-.9, .39), (-.62, .62), (-.29, .67),
                             (.02, .58), (.8, .12), (1, .04)]], ends=True)
    m.oval("badge", b.MILK, at+size*(-.3*X-.47*Y+.13*Z), size*np.array([.1, .17, .06]))


def farm_fuel_pump() -> Hopper:
    m = Hopper("farm_fuel_pump")
    m.deck("enamel", f.IRON, Y, (12, 2, 10), 2.6, .58)
    m.deck("enamel", f.WINE, 2.5*Y, (9, 1.6, 8), 2, .46)
    m.box("enamel", f.RED, 9*Y, (7.8, 14, 7.3), 2, 1.55, steps=4, roll=3)
    m.deck("enamel", f.GOLD, 15*Y, (9.6, 1.5, 8), 2, .44)
    m.box("enamel", f.RED, 20.7*Y, (10, 12.1, 8), 3.5, 1.55, steps=6, roll=3)
    m.disc("globe", f.BRASS, 26.8*Y, Y, 1.85, 1)
    m.oval("globe", f.CREAM, 28.35*Y, (2.65, 1.65, 2.4), .77, lat=10, lon=24)
    m.box("bezel", f.IRON, (0, 23.5, 3.91), (9.5, 4.6, 1.4), 1.55, .44, steps=4)
    m.box("meter", f.CREAM, (0, 23.65, 4.56), (8.8, 3.55, .88), 1.24, .26, steps=4)
    dial(m, np.array([0, 18.55, 4.55]), 2.55)
    drop(m, (0, 9, 3.6), 3.18, f.CREAM)
    m.disc("lever", f.BRASS, (-4.85, 13, 0), X, 1.27, 2.3)
    m.pipe("lever", f.STEEL, [(-5.36, 13, 0), (-5.36, 17, 1)], .47)
    m.disc("lever", f.HONEY, (-5.36, 17, 2.45), Z, .64, 3.4)
    # A continuous rubber loop. Leave daylight between it and the service door.
    m.disc("hose", f.BRASS, (4.9, 19, -2.6), X, 1, 2)
    loop = [(5.49, 6.75-2.6*cos(a), 2.6*sin(a)) for a in np.linspace(-pi/2, pi/2, 17)]
    m.pipe("hose", f.IRON, [(5.49, 19, -2.6), *loop, (5.49, 12, 2.6)], .46, 12)
    m.disc("nozzle", f.GOLD, (5.46, 12, 2.6), Y, .54, 1.4)
    m.box("nozzle", f.TEAL, (5.27, 14.65, 2.8), (1.46, 4.5, 1.6), .67, .46)
    m.pipe("nozzle", f.EDGE, [(5.3, 13, 2.7), (5.3, 13, .67), (5.3, 16, .67),
                              (5.3, 16.6, 2.85), (4.4, 17.55, 2.85)], .31)
    return m


def farm_fuel_tank() -> Hopper:
    m = Hopper("farm_fuel_tank")
    a = np.arange(32)*pi/16
    ring = np.c_[a*0, np.cos(a), np.sin(a)]
    profile = [(-20, 3), (-19.6, 6), (-18.6, 8.3), (-17, 9.62), (-15, 10)]
    m.skin("tank", f.TEAL, [x*X+15*Y+r*ring for x, r in
                            profile+[(-x-3, r) for x, r in reversed(profile)]], ends=True)
    for x in (-12, 9):
        m.deck("saddles", f.IRON, (x, .64, 0), (6, 1.28, 18), 1, .38)
        m.deck("saddles", f.STEEL, (x, 4.4, 0), (4, 7, 16), 1.4, .7)
        m.disc("straps", f.STEEL, (x, 15, 0), X, 11, 2.6, 32)
        m.disc("saddles", f.BRASS, (x, 4, 8), Z, .84, .5)
    for z in (-1, 1):
        m.box("tank", f.CREAM, (-1.5, 16.5, z*9.62), (32, 2, 1), .84, .28)
    m.disc("badge", f.DEEP, (-3, 15, 9.91), Z, 4.7, 1, 28)
    drop(m, (-3, 15, 10.34), 3.42, f.GOLD)
    for y in (9.5, 20.5):
        m.disc("gauge", f.BRASS, (4.5, y, 9.45), Z, 1.18, 3.1)
    for y, paint in [(12.25, f.GOLD), (17.75, f.CREAM)]:
        m.disc("gauge", paint, (4.5, y, 10.3), Y, .65, 5.65)
    for y, r, paint in [(25, 2, f.BRASS), (27, 3, f.RED)]:
        m.disc("cap", paint, (-7, y, 0), Y, r, 2, 20)
    for x, r, paint in [(16.8, 3, f.STEEL), (18, 1.5, f.BRASS), (19, 2, f.GOLD)]:
        m.disc("outlet", paint, (x, 12, 0), X, r, 2)
    return m


def bram_fuel_stand() -> Hopper:
    m = Hopper("bram_fuel_stand")
    for x in (-6.35, 5.85):
        m.deck("rack", f.POST, (x, 7.6, -3.28), (1.24, 15.2, 1.24), .58, .2)
        m.pipe("rack", f.WOOD, [(x, 11, -3.28), (x, 14, .25)], .4)
    for x in (-6, .7):
        m.deck("rack", f.WOOD, (x, 1.7, 0), (1.3, 3.4, 5), .59, .24)
    m.deck("rack", f.PLANK, (-2.5, 3.5, 0), (9, 1, 6), .84, .26)
    for x in (-5.75, -2.75, .25):
        m.box("cans", f.RED, (x, 6, .9), (2.34, 4, 4), .85, .7, roll=2)
        m.deck("cans", f.CREAM, (x, 6.4, .9), (2.4, .86, 4.05), .7, .12)
        m.disc("cans", f.IRON, (x, 8.12, 1.85), Y, .64, .74)
    for y, r, h, paint in [(4, 2.34, 8, f.TEAL), (1, 2.5, .6, f.EDGE), (7, 2.5, .6, f.EDGE)]:
        m.disc("drum", paint, (4.5, y, 1.5), Y, r, h, 20)
    m.disc("pump", f.BRASS, (4.5, 9.5, 1.5), Y, .44, 4)
    m.disc("pump", f.IRON, (4.5, 11.65, 1.5), X, .37, 3.3)
    m.pipe("pump", f.GOLD, [(4.5, 9.6, 1.5), (4.5, 9.56, 3.2), (4.5, 9.25, 3.5), (4.5, 8.6, 3.55)], .32)
    for i in range(7):
        x, paint = 2*i-6, (f.SEA, f.CREAM)[i%2]
        m.box("awning", paint, (x, 14.9, -1.55), (2, 2.2, 4.9), .5, .42, steps=3)
        m.oval("awning", paint, (x, 13.9, .53), (1, 1.12, .5))
    for x in (-5, 0):
        m.disc("sign", f.STEEL, (x, 12.5, .63), Y, .15, 3)
    m.box("sign", f.HONEY, (-2.5, 10.9, .75), (7.5, 2.8, .8), .94, .29)
    drop(m, (-2.5, 10.9, 1.16), 1.19, f.WINE)
    return m


def bram_bench() -> Hopper:
    m = Hopper("bram_bench")
    for s in (-1, 1):
        for x, z in ((14*s, -5), (9*s, 1.5)):
            m.disc("legs", b.PIPE, (x, 3.8, z), Y, 2, 7.6)
            m.disc("legs", b.TEAL, (x, 1, z), Y, 2, 2)
        m.deck("support", b.PIPE, (12*s, 6.7, -1), (7, 1.6, 9), 2, .6)
        m.box("posts", b.CHESTNUT, (16*s, 15, 5), (4, 16, 4), 1.8, 1.3)
        m.disc("arms", b.CHESTNUT, (15*s, 11, -4), Y, 1.4, 6)
        m.deck("arms", b.CEDAR, (15*s, 13.5, 0), (4, 2.6, 11), 1.9, .87)
        for a in np.arange(6)*pi/3:
            m.disc("gear", b.GOLD, (15*s+2*cos(a), 13+2*sin(a), -5.6), Z, .85, 1)
        m.disc("gear", b.BRASS, (15*s, 13, -5.75), Z, 1.95, 1.2)
    for z in (-5.3, -1.5, 2.3):
        m.deck("seat", b.APRICOT if z < -4 else b.CEDAR, (0, 8, z), (36, 2, 3.4), 1.6, .65)
    m.box("back", b.CEDAR, (0, 18.55, 4.7), (33, 10.9, 3.8), 5, 1.6, steps=5)
    m.box("mount", b.BRASS, (0, 18, 3), (30, 8.5, 1.8), 1.4, .52)
    m.box("plaque", b.MILK, (0, 18, 2.5), (28, 7, 1), .79, .25)
    return m


def buying_meter() -> Hopper:
    m = Hopper("buying_meter")
    m.deck("base", b.ENAMEL, 2*Y, (31.8, 4, 19.8), 5, 1.3)
    m.deck("base", b.MILK, 2*Y, (32, 1, 20), 5, .34)
    m.disc("pan", b.GOLD, (0, 5, 3), Y, 7, 3, 24)
    m.disc("pan", b.SEA, (0, 6.4, 3), Y, 6, 1.2, 24)
    m.box("frame", b.ENAMEL, (0, 17, -6), (30, 30, 6.5), 4, 2.6, steps=4, roll=2)
    for s in (-1, 1):
        m.disc("posts", b.MILK, (14*s, 17, -7.6), Y, 2, 29)
        m.disc("trim", b.BRASS, (15*s, 34, 1), X, 3.4, 2)
        for z in (0, 6):
            m.disc("bolts", b.GOLD, (12*s, 4, z), Y, 1, 1)
    m.box("sticker", b.CREAM, (0, 20, -8.96), (28, 24, 2), 2, .57)
    m.deck("hood", b.ENAMEL, 34*Y, (31.8, 12, 19.5), 6, 2.7, 5)
    m.deck("hood", b.BRASS, 31*Y, (32, 1, 19.9), 6, .34, 5)
    m.box("name", b.INK, (0, 36, -9.5), (20, 6, 1), 2, .4, steps=4)
    dial(m, 42.504*Y, 8.8, Y)
    return m


MODELS = (farm_fuel_pump, farm_fuel_tank, bram_fuel_stand, bram_bench, buying_meter)

if __name__ == "__main__":
    for build in MODELS:
        if len(sys.argv) == 1 or build.__name__ in sys.argv[1:]:
            model = build()
            model.write_glb(Path(__file__).resolve().parents[2]/"assets"/"voxels_cute"/(model.name+".glb"))
            sheet(model, 45 if build in (farm_fuel_pump, farm_fuel_tank, bram_fuel_stand) else 150, 520)
