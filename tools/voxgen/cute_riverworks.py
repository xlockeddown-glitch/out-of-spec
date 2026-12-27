"""Run python tools/voxgen/cute_riverworks.py [names...] for the models and sheets."""
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

import build_fuel as f
import build_short_measure as b
import build_marmalade as c
import build_river_bridge as stone
import build_river_plants as bank
from cute392_river_pump_house import House
from cute413_shuttle import Hopper, X, Y, Z, outline, unit
from cute_mesh_glb import rotation_to
from cute_near_lab import _ring
from cute_round_buildings import sheet


def dial(m: Hopper, at: np.ndarray, radius: float, axis: np.ndarray = Z,
         needle: bool = True) -> None:
    up = -Z if axis[1] else Y
    for depth, r, paint in [(-.13, 1, b.INK), (-.06, .92, b.GOLD), (0, .81, b.MILK)]:
        m.disc("dial", paint, at+depth*radius*axis, axis, radius*r, radius*.15, 28)
    for a in np.linspace(-1.32, 1.32, 7):
        v = (cos(a)*up+sin(a)*X)*radius
        m.pipe("dial", b.INK, [at+t*v+.078*radius*axis for t in (.55, .72)], .036*radius, 6)
    if needle:
        # Painted for show, so not red: red means out of band.
        hub = at+radius*(.11*axis-.15*up)
        m.pipe("dial", b.INK, [hub, hub+radius*(.47*up-.33*X)], .06*radius)
        m.disc("dial", b.BRASS, hub, axis, radius*.15, radius*.12)


def drop(m: Hopper, at: np.ndarray, size: float, paint: str,
         part: str = "badge", axis: np.ndarray = Z, sides: int = 16) -> None:
    side = np.cross(Y, axis)
    a = np.arange(sides)*2*pi/sides
    ring = np.outer(np.cos(a), side)-np.outer(.24*np.sin(a), axis)
    m.skin(part, paint, [at+size*(r*ring+y*Y) for y, r in
                            [(-1, .06), (-.9, .39), (-.62, .62), (-.29, .67),
                             (.02, .58), (.8, .12), (1, .04)]], ends=True)
    m.oval(part, b.MILK, at+size*(-.3*side-.47*Y+.13*axis),
           size*(.1*abs(side)+.17*Y+.06*abs(axis)), lon=sides*3//4)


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


def socket(m: Hopper, at: np.ndarray, axis: np.ndarray) -> None:
    # Each flange ends in a flat ring, flush with its mate.
    House.turn(m, "socket", [c.BRONZE, c.BRASS, c.GOLD, c.GOLD, c.INK], at, axis,
               [(3, -3), (4, -2.5), (4, -.5), (3.55, 0), (2.24, 0), (0, 0)], 20)


def run(m: Hopper, half: int) -> None:
    m.pipe("pipe", c.CREAM, [5*Y-(half-3)*X, 5*Y+(half-3)*X], 3, 20)
    for s in (-1, 1):
        socket(m, 5*Y+s*half*X, s*X)


def river_pipe() -> Hopper:
    m = Hopper("river_pipe")
    run(m, 20)
    m.disc("band", c.ORANGE, 5*Y, X, 3.26, 4, 20)
    for x in (-11, 11):
        m.deck("saddles", c.HIDE, (x, 1, 0), (6, 2, 10), 1.6, .55)
        m.deck("saddles", c.CEDAR, (x, 2.36, 0), (4, 2, 8), 1.4, .52)
        m.disc("saddles", c.GOLD, (x, 2.2, 0), Z, .57, 8.3)
    return m


def river_pipe_tee() -> Hopper:
    m = Hopper("river_pipe_tee")
    run(m, 10)
    m.pipe("pipe", c.CREAM, [5*Y-12*Z, 5*Y], 3, 20)
    socket(m, 5*Y-15*Z, -Z)
    for z, r, paint in [(-5, 4, c.BRASS), (-9, 3.27, c.ORANGE)]:
        m.disc("collar", paint, (0, 5, z), Z, r, 2, 20)
    m.deck("saddles", c.HIDE, (0, 1, 2), (7, 2, 26), 2, .6)
    return m


def bend(m: Hopper, path: list[np.ndarray], normal: np.ndarray, radius: float,
         part: str = "pipe", paint: str = c.CREAM) -> None:
    angle = np.arange(20)*pi/10 if part == "pipe" else np.arange(8)*pi/4
    rows = []
    for center, tangent in zip(path, np.gradient(path, axis=0)):
        side = np.cross(unit(tangent), normal)
        rows.append(center+radius*(np.outer(np.cos(angle), normal)+np.outer(np.sin(angle), side)))
    m.skin(part, paint, rows)


def river_pipe_dive() -> Hopper:
    m = Hopper("river_pipe_dive")
    socket(m, -10*X+5*Y, -X)
    arc = [4*sin(a)*X+(1+4*cos(a))*Y for a in np.linspace(0, pi/2, 11)]
    bend(m, [-7*X+5*Y, -X+5*Y, *arc, 4*X], Z, 3)
    m.disc("band", c.ORANGE, (-4.5, 5, 0), X, 3.24, 2)
    m.disc("stone", c.TIN, (4, .8, 0), Y, 6, 1.6, 24)
    m.disc("seat", c.BRONZE, (4, 1.5, 0), Y, 4, 1.7, 20)
    return m


def river_flow_meter() -> Hopper:
    m = Hopper("river_flow_meter")
    run(m, 10)
    m.deck("plinth", c.MOSS, Y, (13, 2, 12), 3, .6)
    m.disc("meter", c.BRASS, 7*Y, Y, 5.7, 11, 24)
    m.disc("crest", c.DEEP, (0, 6, -5.5), Z, 3.5, 1.55)
    m.disc("crest", c.SKY, (0, 6, -6.46), Z, 1.84, 1.08)
    m.box("counter", c.SAGE, (0, 17, 0), (15, 11, 9), 3.6, 1.9, steps=4, roll=2)
    m.deck("hood", c.LEAF, (0, 21.6, -.8), (16, 2.8, 10), 3, 1.2)
    m.box("window", c.PINE, (0, 17, -4.2), (12, 6, 1.2), 2, .4)
    m.box("window", c.CREAM, (0, 17, -4.6), (10, 5, .8), 1.5, .3)
    return m


def river_outfall() -> Hopper:
    m = Hopper("river_outfall")
    socket(m, -16*X+5*Y, -X)
    lower = [(-12+4*sin(a))*X+(9-4*cos(a))*Y for a in np.linspace(0, pi/2, 9)]
    upper = [(-2-6*cos(a))*X+(23+6*sin(a))*Y for a in np.linspace(0, pi, 21)]
    bend(m, [-13*X+5*Y, *lower, *upper, 4*X+21*Y], Z, 3)
    m.disc("lip", c.BRASS, (4, 21.5, 0), Y, 4, 3, 20)
    m.disc("pipe", c.ORANGE, (-8, 17, 0), Y, 3.32, 2)
    m.disc("stone", c.TIN, (-8, 1, 0), Y, 6, 2)
    # A hollow stone curb leaves the stream and drain visible from above.
    House.turn(m, "stone", c.SILVER, 2*X, Y, [(14, 0), (14, 3), (13.3, 4),
               (11.5, 4), (11, 3.5), (11, 0)], 32)
    m.disc("grate", c.IRON, (2, .55, 0), Y, 11.3, 1.1, 24)
    for x in range(-6, 11, 3):
        end = (121-(x-2)**2)**.5
        # The bars stop at the pipe's round foot instead of running through it.
        foot = max(0, 36-(x+8)**2)**.5
        for s in (-1, 1) if foot else (0,):
            m.disc("grate", c.TIN, (x, 1.1, s*(end+foot)/2), Z, .4, end-foot if foot else 2*end)
    for x, z in [(-5, 10), (10, 9), (8, -11)]:
        m.oval("moss", c.MOSS, (x, 4, z), (1.6, .75, 1.2))
    return m


def river_spout() -> Hopper:
    m = Hopper("river_spout")
    House.turn(m, "clamp", c.BRASS, 5*Y, X, [(3, -3), (3.7, -3), (4, -2.7),
               (4, 2.7), (3.7, 3), (3, 3), (3, -3)], 20)
    m.disc("valve", c.BRONZE, 13*Y, Y, 3, 10)
    m.disc("stem", c.GOLD, (5, 15, 0), X, 1.5, 6)
    m.add("wheel", c.SAGE, _ring((0, 0, 0), 5, 1, 1, 24, 6))
    for p, n, _ in m.parts["wheel"][c.SAGE]:
        p[:] = p @ rotation_to(X).T + (6, 15, 0)
        n[:] = n @ rotation_to(X).T
    for v in (Y, Z):
        m.pipe("wheel", c.SAGE, [6*X+15*Y+s*5*v for s in (-1, 1)], .57)
    left = [(26.83+6*sin(a))*Y+(6*cos(a)-6)*Z for a in np.linspace(0, pi/2, 10)]
    right = [(28.83+4*cos(a))*Y-(44+4*sin(a))*Z for a in np.linspace(0, pi/2, 10)]
    bend(m, [17*Y, *left, *right, 28*Y-48*Z], X, 2)
    m.disc("lip", c.BRASS, (0, 28.5, -48), Y, 3, 3)
    for z in (-40, -11):
        m.disc("bands", c.ORANGE, (0, 32.83, z), Z, 2.17, 2)
    m.pipe("brace", c.MOSS, [(0, 17, 0), (0, 32, -22)], 1)
    return m


def tub(m: Hopper, r: float, h: float, base: float) -> None:
    m.disc("bottom", c.BISCUIT, (0, base/2, 0), Y, r, base, 32)
    House.turn(m, "staves", c.CREAM, Y*0, Y, [(r-.5, base-.8), (r, base), (r, h-.65),
               (r-.55, h), (r-1.6, h), (r-2, h-.45), (r-2, base)], 32)
    for y in (base+2, h-4):
        House.turn(m, "hoops", c.BRASS, y*Y, Y, [(r-.1, -1), (r+.5, -.75),
                   (r+.5, .75), (r-.1, 1)], 32)


def river_plant_drum() -> Hopper:
    m = Hopper("river_plant_drum")
    tub(m, 6.5, 20, 2)
    # Flatten the hoops behind the scale, which has to stay inside the old depth.
    for points, _, _ in m.parts["hoops"][c.BRASS]:
        points[:, 2] = np.maximum(points[:, 2], -6.6)
    m.disc("water", c.SKY, (0, 11.6, 0), Y, 4.8, .8, 24)
    m.box("scale", c.DEEP, (0, 10, -6.2), (4, 18, 1.2), 1, .17)
    for y in range(2, 20, 2):
        m.disc("scale", c.GOLD if y == 10 else c.MILK, (0, y, -6.85), X, .15, 3.6 if y == 10 else 2)
    m.disc("stub", c.BRASS, (5.5, 4, -5), X, 2, 3)
    arc = [(3.9+1.9*cos(a), 16+3*sin(a), -3.4-1.6*cos(a)) for a in np.linspace(0, pi, 11)]
    m.pipe("hose", c.DEEP, [(5.8, 4, -5), *arc, (2, 14, -1.8)], .89, 12)
    m.disc("cuffs", c.ORANGE, (5.8, 8, -5), Y, 1.2, 1.45)
    return m


def tap(m: Hopper, y: float) -> None:
    m.disc("tap", c.BRASS, (0, y, -16), Z, 1.65, 7)
    m.disc("tap", c.GOLD, (0, y-1, -19), Y, 2, 6)
    m.disc("tap", c.ORANGE, (0, y+2.5, -19), X, 1, 6)


def river_weigh_tank() -> Hopper:
    m = Hopper("river_weigh_tank")
    m.deck("scale", c.IRON, (0, 1, 0), (36, 2, 36), 5, .6)
    m.deck("scale", c.HONEY, (0, 2.5, 0), (35, 1.5, 35), 5, .5)
    tub(m, 14, 24, 6)
    tap(m, 10)
    m.disc("post", c.MOSS, (11, 17, 13), Y, 2.5, 30)
    m.disc("bezel", c.SAGE, (11, 34, 14), Z, 8, 8, 28)
    dial(m, np.array([11, 34, 10]), 8, -Z, False)
    m.disc("adjuster", c.ORANGE, (11, 43, 14), Y, 2.3, 4)
    return m


def river_plant_filter() -> Hopper:
    m = Hopper("river_plant_filter")
    for s, z in [(-1, 3), (1, 0)]:
        socket(m, (s*10, 5, z), s*X)
        m.pipe("pipe", c.CREAM, [(s*7, 5, z), (0, 5, z)], 3, 20)
        m.pipe("tubes", c.BRASS, [(s*6, 6, z), (s*6, 7, -5), (s*6, 9, -6),
                                  (s*6, 23, -6), (s*5, 25, -6), (s*3, 25, -6)], .53)
        for t in (-1, 1):
            m.disc("stand", c.MOSS, (s*4, 3, t*5), Y, 2.55, 6)
            m.disc("clamps", c.BRASS, (s*6, 32, t*5), Y, 1.4, 5)
    m.disc("drain", c.BRASS, (-7, 4, -6), X, 1.85, 6)
    m.disc("hinge", c.BRONZE, (0, 32, 7.5), X, 1.5, 6)
    for y, r, h, paint in [(7, 7.6, 4, c.SAGE), (20, 7, 24, c.CREAM), (10, 7.5, 2, c.BRASS),
                           (14, 7.2, 2, c.ORANGE), (32, 8, 2, c.BRASS), (37, 2, 2, c.ORANGE)]:
        House.turn(m, "cartridge", paint, y*Y, Y, [(0, -h/2), (r-.45, -h/2), (r, .4-h/2),
                   (r, h/2-.4), (r-.45, h/2), (0, h/2)], 24)
    m.oval("lid", c.SAGE, 33*Y, (7.8, 3.8, 7.8), .77, lon=24)
    dial(m, np.array([0, 26, -7.83]), 5, -Z, False)
    return m


def river_plant_panel() -> Hopper:
    m = Hopper("river_plant_panel")
    m.deck("plinth", c.PINE, 2*Y, (22, 4, 10), 3, 1)
    m.box("cabinet", c.SAGE, 18*Y, (20, 32, 9), 3, 2, steps=4, roll=2)
    m.deck("roof", c.MOSS, 33*Y, (22, 3, 10), 3, 1)
    m.box("screen", c.IRON, (0, 27, -4.7), (17, 10, 1.5), 2, .61)
    m.box("screen", c.DEEP, (0, 27, -5.25), (15, 8, .7), 1.35, .27)
    m.box("test", c.CREAM, (0, 11, -4.7), (16, 12, 1.4), 2, .6)
    m.box("test", c.DEEP, (0, 14, -5.25), (8, 3.4, .7), .91, .28)
    for x, paint in [(-5, c.ORANGE), (0, c.MILK), (5, c.SKY)]:
        m.disc("buttons", paint, (x, 19.5, -5), Z, 1.95, 2)
    for x, paint in [(-4, c.RED), (4, c.INK)]:
        m.disc("test", paint, (x, 9, -5.32), Z, 2.14, 1.18)
        m.disc("test", c.TIN, (x, 9, -5.76), Z, 1, .48)
    m.disc("beacon", c.BRASS, (-6, 34.5, 0), Y, 2.95, 1.7)
    m.oval("beacon", c.AMBER, (-6, 36, 0), (2.35, 2, 2.35))
    return m


def level_window(m: Hopper) -> None:
    """A framed glass with a graduated strip above and below it, all proud of the hoops."""
    m.box("level", c.DEEP, (0, 22, -15.5), (9, 6.6, 2), 1.2, .1)
    m.skin("level", c.PINE, [[(x, 22+y, z) for x, y in outline(w, h, 1.5)] for w, h, z in [
        (10.4, 7.8, -14.5), (10.4, 7.8, -16.8), (10, 7.4, -17.2), (9, 6.4, -17.2),
        (8.6, 6, -16.9), (8.6, 6, -16.3)]], -1)
    for s in (-1, 1):
        m.disc("level", c.GOLD, (s*4.75, 22, -17.1), Z, .55, .7, 8)
    for low, high, end in [(11, 18.4, 11.6), (25.6, 33.6, 33)]:
        y, h = (low+high)/2, high-low
        m.box("strip", c.DEEP, (0, y, -16.1), (4.6, h, 2.4), .9, .3)
        m.box("strip", c.SKY, (-.8, y, -17.1), (1.6, h-1.4, .8), .6, .2, steps=1)
        for t in np.arange(low+1.6, high-1, 1.6):
            m.skin("strip", c.MILK, [[(x, t+y, z) for x, y in [(.4, -.25), (1.7, -.25), (1.7, .25), (.4, .25)]]
                                     for z in (-17, -17.45)], -1, True)
        m.disc("strip", c.GOLD, (0, end, -17.2), Z, .8, .7, 8)


def river_plant_tank() -> Hopper:
    m = Hopper("river_plant_tank")
    for x in (-11, 11):
        for z in (-11, 11):
            m.disc("feet", c.MOSS, (x, 3, z), Y, 3.7, 6, 12)
    # Inlet on the back, 14 units off centre after the quarter turn.
    socket(m, (14, 5, 17), Z)
    m.pipe("pipe", c.CREAM, [(14, 5, 14), (14, 5, 5)], 3, 20)
    socket(m, (20, 5, 0), X)
    m.pipe("pipe", c.CREAM, [(17, 5, 0), (10, 5, 0)], 3, 20)
    House.turn(m, "shell", c.CREAM, 0*Y, Y, [(0, 4), (14, 4), (16, 6), (16, 35), (0, 36)], 32)
    for y, r, h, paint in [(9, 16.4, 6, c.SKY), (6, 17, 2, c.BRASS),
                           (13, 17, 2, c.BRASS), (33, 17, 2, c.BRASS)]:
        House.turn(m, "bands", paint, y*Y, Y, [(15.8, -h/2), (r, .28-h/2), (r, h/2-.28), (15.8, h/2)], 32)
    m.oval("lid", c.SAGE, 35*Y, (17, 5, 17), .79, lon=32)
    for y, r, h, paint in [(40, 2.9, 2, c.BRASS), (42, 1.1, 5, c.IRON), (43.8, 2.4, 1.2, c.SEA),
                           (44.6, 2.9, 1.1, c.SKY), (45.4, 2, 1.2, c.MINT)]:
        m.disc("mast", paint, (7, y, 4), Y, r, h, 12)
    m.disc("port", c.BRONZE, (-6, 39.2, -6), Y, 4, 2.4)
    m.disc("port", c.ORANGE, (-6, 41, -6), Y, 3.6, 2)
    m.box("port", c.GOLD, (-6, 41.2, -9.6), (2.4, 1, 2), .5, .3)
    m.box("hinge", c.BRASS, (-6.5, 40.6, -2), (2, 3.4, 1.8), .5, .3)
    m.disc("hinge", c.IRON, (-6.5, 41.8, -2), X, 1.3, 4.4)
    # A water-drop medallion on each side.
    for s in (-1, 1):
        m.disc("crest", c.BRASS, (s*15.2, 23, 0), X, 6.6, 2.2, 20)
        m.disc("crest", c.DEEP, (s*15.4, 23, 0), X, 5.6, 2, 20)
        drop(m, np.array([s*16.3, 22.8, 0]), 3.6, c.SKY, "crest", s*X, 12)
    level_window(m)
    tap(m, 6)
    return m


def river_bridge_wall() -> Hopper:
    """Three open drains under a continuous sloping coping."""
    m = Hopper("river_bridge_wall")
    p = "prop"
    for i, (left, right) in enumerate([(-51.5, -33.2), (-26.8, -3.2), (3.2, 26.8), (33.2, 51.5)]):
        x = (left+right)/2
        m.box(p, stone.SANDSTONE[i], (x, 10.5, 0), (right-left, 21, 4.5), 1.18, .53)
        m.box(p, stone.DAMP[i], (x, 14, 0), (right-left, 4.7, 4.64), 1.5, .46)
        for z in (-2.18, 2.18):
            m.oval(p, stone.MOSS, (x+3, 16, z), (2.1, 1.15, .32))
    for x in (-30, 0, 30):
        for i in range(9):
            angles = np.linspace(i*pi/9, (i+1)*pi/9, 4)
            rows = []
            for a in angles:
                rows.append([(x+r*cos(a), 16.3+r*sin(a), z)
                             for r, z in [(3.2, -2.4), (5.55, -2.4), (5.55, 2.4), (3.2, 2.4)]])
            m.skin(p, stone.KEYSTONE if i == 4 else stone.ARCH[i%2], rows, -1, True)
    # Shear the two upper courses and cap to follow the road, leaving the sill level.
    for y, h, depth, paint in [(23, 5.6, 4.55, stone.SANDSTONE[1]), (27.5, 5, 4.43, stone.SANDSTONE[0]),
                               (30, 2.8, 4.8, stone.CAP)]:
        m.box(p, paint, (0, y, 0), (103, h, depth), 1.12, .56, steps=4)
        points, normals, _ = m.parts[p][paint][-1]
        grade = .082*(np.clip((points[:, 1]-20)/5, 0, 1))
        points[:, 1] += grade*(points[:, 0]+30)
        normals[:, 0] -= grade*normals[:, 1]
        normals[:] = unit(normals)
    # The courses end inside the posts, and each post stands a little inside its capstone.
    for x, h in [(-52.5, 31), (52.5, 40)]:
        m.deck(p, stone.SANDSTONE[2], (x, h/2-1, 0), (4.9, h-2, 4.9), 1.6, .64)
        m.deck(p, stone.KEYSTONE, (x, h-1.6, 0), (5, 3.2, 5), 1.6, 1)
    return m


def river_leaper() -> Hopper:
    m = Hopper("river_leaper")
    p = "prop"
    a = np.arange(32)*pi/16
    ring = np.c_[4.27*np.cos(a), a*0, -1.92*np.sin(a)]
    m.skin(p, [(6, stone.CREAM), (14, stone.COPPER)],
           [1.23*X+2.75*(1+sin(t))*Y+cos(t)*ring for t in np.linspace(-pi/2, pi/2, 15)])
    m.oval(p, stone.TEAL, (.55, 5.03, 0), (1.37, .97, .55), .84)
    for s in (-1, 1):
        m.pipe(p, stone.TEAL, [(-2.1, 2.77, 0), (-4.52, 2.77+s*1.05, 0)], .72)
        m.oval(p, stone.TEAL, (-4.55, 2.77+s*1.05, 0), (.95, 1.03, .66), .86)
        m.oval(p, stone.TEAL, (0, 2.25, s*1.65), (1.15, .61, .35), .78)
        m.oval(p, stone.EYE, (3.12, 3.25, 1.62*s), (.51, .6, .35), .92, lon=16)
        m.oval(p, b.MILK, (3.29, 3.49, 1.91*s), (.13, .13, .09))
        m.oval(p, f.LIGHT, (2.56, 2.6, s*1.83), (.38, .17, .14))
    m.pipe(p, stone.EYE, [(5.43-.37*t*t, 2.5+.26*t*t, t*.8)
                           for t in np.linspace(-1, 1, 11)], .07)
    return m


def blades(m: Hopper, tall: bool) -> None:
    # Four narrow folded sections per blade. The outer leaves arch over their neighbours.
    for i in range(12):
        a = i*pi/6
        out = cos(a)*X+sin(a)*Z
        side = np.cross(Y, out)
        h = (11 if tall else 5)+i%3*(4 if tall else 1)
        rows = []
        for t, width in [(0, .56), (.41, .92), (.8, .68), (1, 0)]:
            p = out*(1+6*t*t) + Y*(h*t*(2-t)-2*t**4)
            # Keep the thickness square to the leaf where it bends over.
            fold = .36*unit(np.cross(out*12*t + Y*(h*(2-2*t)-8*t**3), side))
            rows.append([p+width*v for v in (side, fold, -side, -fold)])
        m.skin("prop", bank.GREENS[1+i%3], rows, -1)


def river_reeds() -> Hopper:
    m = Hopper("river_reeds")
    blades(m, True)
    for x, z, h in [(-5, -2, 18), (0, -5, 20), (5, 1, 18), (3, 5, 22), (-1, 0, 23)]:
        m.pipe("prop", bank.GREENS[1], [(x*.4, .3, z*.4), (x, h+1, z)], .35, 5)
        m.oval("prop", bank.VELVET, (x, h+2, z), (1, 2.6, 1), .65, lat=4, lon=6)
        m.oval("prop", bank.PEACH, (x, h+4.5, z), (.41, .5, .41), lat=2, lon=5)
    return m


def river_sedge() -> Hopper:
    m = Hopper("river_sedge")
    blades(m, False)
    for x, y, z in [(-3, 8, -1), (1, 10, -3), (3, 8, 2)]:
        m.pipe("prop", bank.GREENS[1], [(0, .4, 0), (x, y, z)], .32, 5)
        for v in [X, Z, -X, -Z]:
            m.oval("prop", bank.PEACH if x != 1 else bank.APRICOT, (x, y, z)+v*.85,
                   (.87, .62, .87), .87, lat=3, lon=5)
        m.oval("prop", bank.CREAM, (x, y+.49, z), (.56, .51, .56), lat=2, lon=5)
    return m


def river_pebbles() -> Hopper:
    m = Hopper("river_pebbles")
    for x, z, r, h in [(-3, -2, 4.5, 6), (5, -3.5, 3, 4), (-9.5, 0, 1.5, 2),
                       (-8, -6, 2.5, 3), (0, 5, 3.75, 4), (7.5, 2.5, 3.5, 3), (-6, 5, 2.5, 3)]:
        paint = bank.SHALE[1] if x in (5, -9.5, -6) else bank.SLATE[1]
        m.oval("prop", paint, (x, h/2, z), (r, h/2, .8*r), .81, lat=4, lon=8)
    m.oval("prop", bank.GREENS[2], (-4, 6, -2), (2, 1, 1.6), .81, lat=4, lon=8)
    return m


def claim_board() -> Hopper:
    m = Hopper("claim_board")
    for x in (-9, 21):
        m.deck("posts", c.CEDAR, (x, 21, 2), (4, 42, 4), 1.7, .52)
        m.disc("shoe", c.IRON, (x, 2, 2), Y, 3.24, 4, 10)
        for y in (13, 37):
            m.deck("straps", c.BRONZE, (x, y, 2), (5, 2, 5), 1.5, .57)
            m.disc("straps", c.GOLD, (x, y, -.7), Z, .76, 1, 8)
    m.box("back", c.HONEY, (6, 26, 1), (31, 31, 3), 2, .85)
    m.box("map", c.BISCUIT, (4, 26.5, -1), (22, 21, 2.5), 1, .46)
    m.box("map", c.MILK, (4, 26.5, -2), (20, 19, 2), .8, .38)
    for y, paper, pin in [(18, c.THREAD, c.SEA), (25, c.LEAF, c.GOLD), (32, c.CREAM, c.RED)]:
        m.box("scraps", paper, (17.5, y, -1), (5, 6, 1.36), .75, .34)
        m.disc("scraps", pin, (17.5, y+2, -1.86), Z, .69, .94)
    # Six scallops on each pitch, tucked beneath the ridge.
    pitch = 7-(3.7+.68*.66)/np.hypot(1, .66)
    for i in range(6):
        x = -9.75+6.5*i
        for s in (-1, 1):
            m.box("roof", (c.MOSS, c.SAGE, c.LEAF)[i%3], (x, 42.5, 1+pitch*s), (6.5, 4, 7.4), 1.8, 1.32,
                  rot=rotation_to((0, 1, .66*s)), steps=2, roll=1)
    m.disc("ridge", c.HIDE, (6.5, 46.5, 1), X, 1.5, 39)
    m.disc("arm", c.IRON, (-14, 41, 0), X, 1.3, 14)
    m.disc("arm", c.BRONZE, (-19.5, 39, 0), Y, .87, 5)
    m.disc("scale", c.IRON, (-19.5, 32.5, 0), Z, 6.5, 5, 24)
    dial(m, np.array([-19.5, 32.5, -2.7]), 6.5, -Z)
    hook = [(-19+2.4*cos(a), 20+2.4*sin(a), 0) for a in np.linspace(pi, 2*pi, 8)]
    stem = [(-19.5, 27, 0), (-19.7, 25.8, 0), (-20.45, 24.5, 0), (-21.2, 23.2, 0), (-21.4, 21.6, 0)]
    bend(m, np.array([*stem, *hook, (-16.6, 21.6, 0)]), Z, .8, "hook", c.IRON)
    m.oval("hook", c.IRON, (-16.6, 21.6, 0), (.86, .86, .86))
    House.turn(m, "pail", c.TIN, (-18, 0, -3), Y, [(0, 0), (3.8, 0), (5, 9), (4.4, 10), (0, 9)], 20)
    m.disc("emit_wax", c.AMBER, (-18, 9.8, -3), Y, 3.8, .9)
    m.oval("emit_wax", c.LEMON, (-19, 10.2, -5), (.94, .38, .44))
    bend(m, [np.array([-18+5*cos(a), 8+5*sin(a), -3]) for a in np.linspace(0, pi, 13)], Z, .42, "bail", c.IRON)
    return m


def flag(m: Hopper, wide: bool) -> None:
    # Carry the hem round the folds, with the two tails cut from one piece.
    rows = []
    for t in np.linspace(0, 1, 17):
        row = []
        for u in (0, .09, .49, .91, 1):
            x = (6+5*u)*(1-t) - t*(16-8*min(u, 1-u)*1.8) if wide else 3-10*t
            y = 58+20*u+1.5*sin(t*7) if wide else 24+(u-.5)*(10-9*t)+sin(t*7)
            row.append((x, y, -1.6+1.45*sin(8*t)))
        rows.append(row+[(x, y, z+.62) for x, y, z in reversed(row)])
    m.skin("flag", [(2, c.PEEL), (4, c.AMBER), (16, c.ORANGE)], rows, -1)


def on_flag(x: float, y: float, lift: float) -> np.ndarray:
    """A point the given height in front of the wide flag's cloth."""
    t = 0
    for _ in range(8):
        u = (y-58-1.5*sin(t*7))/20
        t = (6+5*u-x)/(22+5*u-14.4*min(u, 1-u))
    return np.array([x, y, -1.6+1.45*sin(8*t)-lift])


def patch_sign() -> Hopper:
    m = Hopper("patch_sign")
    m.disc("shoe", c.MOSS, 3*Y, Y, 6, 6, 24)
    m.pipe("pole", c.CEDAR, [(0, 4, 1), (-3, 21, 1), (-3, 30, 1), (12, 82, 1)], 2, 12)
    for x, y in [(-1, 10), (3, 51), (6, 60), (10.5, 76)]:
        m.disc("ties", c.BISCUIT, (x, y, 1), Y, 3, 3)
    m.disc("cap", c.GOLD, (12, 82, 1), Y, 3.5, 4)
    flag(m, True)
    m.box("board", c.OAK, (0, 37, -3), (32, 18, 4), 3, 1.2, steps=4, roll=2)
    m.box("board", c.GRAIN, (0, 37, -5), (29, 15, 2), 2, .62)
    # The leather follows the folds of the cloth under it.
    rows = []
    for x in np.linspace(-3, 3, 13):
        h = 2.5-.9*max(0, abs(x)-2)**2
        rows.append([on_flag(x-4, 66+y*h, lift) for y, lift in
                     [(-1, -.2), (-1, .2), (-.88, .4), (0, .4), (.88, .4), (1, .2), (1, -.2)]])
    m.skin("patch", c.HIDE, rows, 1, True)
    for x in (-6, -4, -2):
        for y in (64.4, 67.6):
            m.pipe("patch", c.MILK, [on_flag(x+d, y, .43) for d in (-.5, 0, .5)], .17)
    return m


def claim_stake() -> Hopper:
    m = Hopper("claim_stake")
    m.deck("posts", c.CEDAR, (3, 15, 0), (4, 30, 4), 1.4, .78)
    m.deck("shoe", c.OAK, (3, 2, 1), (8, 4, 12), 2, .8)
    m.disc("cap", c.GOLD, (3, 31.5, 0), Y, 3.8, 5)
    for y in (20, 28):
        m.disc("ties", c.RUST, (3, y, 0), Y, 3, 1.6)
    flag(m, False)
    m.box("plate", c.MOSS, (1.5, 14, -3.6), (11, 7, 4), 1.4, .78)
    m.box("plate", c.MILK, (1.5, 14, -6), (10, 6, 2), 1, .63)
    return m


def check_post() -> Hopper:
    m = Hopper("check_post")
    m.disc("concrete", c.TIN, 3*Y, Y, 6, 6, 24)
    m.disc("rod", c.BRASS, 7*Y, Y, 3.8, 4)
    colors = [c.INK, c.MILK, c.ORANGE, c.MILK]*2
    House.turn(m, "rod", colors, Y*0, Y, [(2.2, 8+i*4.25) for i in range(9)])
    for i, paint in enumerate((c.BRASS, c.INK, c.MILK, c.RED)):
        m.disc("target", paint, (0, 46, i), Z, (6, 5, 3.65, 2)[i], 5-i, 24)
    return m


MODELS = (
    farm_fuel_pump, farm_fuel_tank, bram_fuel_stand, bram_bench, buying_meter, river_plant_drum,
    river_plant_filter, river_plant_panel, river_plant_tank, river_outfall, river_pipe, river_pipe_tee,
    river_pipe_dive, river_spout, river_weigh_tank, river_flow_meter, river_bridge_wall, river_leaper,
    river_reeds, river_sedge, river_pebbles, claim_board, patch_sign, check_post, claim_stake,
)

if __name__ == "__main__":
    unknown = set(sys.argv[1:])-{build.__name__ for build in MODELS}
    if unknown:
        sys.exit("No such model: "+", ".join(sorted(unknown)))
    for build in MODELS:
        if len(sys.argv) == 1 or build.__name__ in sys.argv[1:]:
            model = build()
            model.write_glb(Path(__file__).resolve().parents[2]/"assets"/"voxels_cute"/(model.name+".glb"))
            sheet(model, 45 if build in (farm_fuel_pump, farm_fuel_tank, bram_fuel_stand, check_post) else 150, 520)
