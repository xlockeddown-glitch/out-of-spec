"""Who Is Lost? (slice 453): Captain Quill's star scope, the stand it sits on, and the sign
Pim paints for the colony's datum, with Orin's hat hung on the post. All three are in 0.05 m
voxels. The stand and the sign have their origin on the ground under the middle; the scope's
is under its base, which goes on top of the stand. Every front faces -Z."""
from math import cos, pi, sin

import numpy as np

from cute408_quills import yaw
from cute425_coffee_truck import UP, Truck, pitch, roll
from cute425_coffee_wheel import OUT

HULL, SHADE, SAGE, PINE = "#F1E6CB", "#D8C6A2", "#8FB08C", "#5F8468"
GLASS, SHINE = "#BFE3F2", "#F4FBFF"
DARK, STEEL, BRASS = "#3A3946", "#8D90A0", "#CBA450"
ROSE, NAVY, PAPER = "#C98478", "#2F3D6B", "#FBF4DF"
WOOD, BARK, FELT, BAND = "#B08D62", "#7A5C3E", "#6B5B4A", "#3F4E63"

STAND_TOP = 23.0  # where the scope's base sits, in voxels above the ground


def stand():
    m = Truck("star_scope_stand")
    m.roughness = .7
    for i in range(3):
        a = pi/2 + i*2*pi/3
        foot = (8.5*cos(a), .9, 8.5*sin(a))
        m.pin(WOOD, foot, (1.2*cos(a), STAND_TOP-2.2, 1.2*sin(a)), .85, sides=8)
        m.bun(PINE, foot, (1.5, .9, 1.5), .8)
        m.bun(BRASS, (4.6*cos(a), 11.3, 4.6*sin(a)), (.75, .75, .75), 1)
    m.turn("body", BRASS, (0, STAND_TOP-3, 0), UP, [(0, 0), (2.5, 0), (3, .7), (3, 2.2), (2.4, 3), (0, 3)])
    m.turn("body", SAGE, (0, STAND_TOP-3.6, 0), UP, [(0, 0), (3.5, 0), (3.7, .4), (3.5, .8), (0, .8)])
    return m


def scope():
    m = Truck("star_scope")
    m.roughness = .5
    # A brass turntable, a sage yoke, and a cream tube looking up at the sky.
    m.turn("body", BRASS, (0, 0, 0), UP, [(0, 0), (3.6, 0), (4, .6), (4, 1.5), (3.3, 2.1), (0, 2.1)])
    for i in range(12):
        a = i*2*pi/12
        m.bun(DARK, (3.95*cos(a), 1.05, 3.95*sin(a)), (.22, .5, .22), .8)
    for s in (-1, 1):
        m.bun(SAGE, (s*3.1, 5.2, 0), (.9, 3.6, 1.7), .6)
        m.bun(BRASS, (s*4.05, 7.2, 0), (.55, 1.1, 1.1), 1)
    tilt = pitch(-.62)
    mid = np.array([0, 7.6, 0.0])
    along = tilt @ np.array([0, 0, -1.0])
    m.pin(HULL, mid - 6.2*along, mid + 6.6*along, 2.1, sides=14)
    m.pin(SHADE, mid + 5.2*along, mid + 7.4*along, 2.5, sides=14)
    m.pin(GLASS, mid + 7.3*along, mid + 7.7*along, 2.0, sides=14)
    m.bun(SHINE, mid + 7.75*along + (.7, .6, 0), (.5, .5, .25), 1, tilt)
    m.pin(DARK, mid - 7.6*along, mid - 6*along, 1.3, sides=10)
    m.pin(NAVY, mid - 1.2*along, mid + 1.2*along, 2.3, sides=14)
    # The level: a little glass tube on top, and it does not sit quite straight.
    top = mid + (tilt @ np.array([0, 2.9, 0.0]))
    crook = tilt @ yaw(.3) @ roll(.12)
    m.bun(BRASS, top, (2.5, .6, .95), .6, crook)
    m.bun(GLASS, top + (0, .5, 0), (1.9, .5, .6), .9, crook)
    m.bun(SHINE, top + (.7, .75, 0), (.45, .3, .35), 1, crook)
    return m


def sign():
    m = Truck("pim_sign")
    m.roughness = .75
    m.bun(BARK, (0, .5, 0), (3.4, .9, 3), .9)
    m.pin(WOOD, (0, 0, 0), (0, 31.5, 0), 1.05, sides=8)
    m.bun(WOOD, (0, 31.8, 0), (1.25, .7, 1.25), .9)
    # The board leans a little: Pim hung it by himself.
    lean = roll(.06)
    c = np.array([0, 22.5, -1.3])

    def on(x, y, out=.75):
        return c + lean @ np.array([x, y, -out])

    m.bun(SHADE, c + (0, 0, .25), (11.6, 7.6, .55), .32, lean)
    m.bun(PAPER, c, (11, 7, .6), .32, lean)
    for s in (-1, 1):
        m.bun(BRASS, on(s*9.6, 5.7), (.45, .45, .35), 1)
    # A small house: navy walls, a rose roof, a lit window. And the arrow that points at it.
    m.bun(NAVY, on(-5.6, -1.6), (2.7, 2.2, .3), .4, lean)
    for i in range(5):
        m.bun(ROSE, on(-5.6, 1.1 + i*.62), (3.5 - i*.75, .45, .32), .5, lean)
    m.bun(PAPER, on(-5.6, -1.4, 1.0), (.75, .85, .2), .5, lean)
    m.bun(NAVY, on(-3.4, 3.3), (.45, 1.1, .3), .5, lean)
    for i in range(7):
        m.bun(ROSE, on(1.2 + i*1.05, -1.5 + .12*sin(i*1.3)), (.62, .5, .3), .7, lean)
    for i in range(4):
        m.bun(ROSE, on(.2 + i*.75, -1.5 + i*.7), (.55, .45, .3), .7, lean)
        m.bun(ROSE, on(.2 + i*.75, -1.5 - i*.7), (.55, .45, .3), .7, lean)
    # Three dots where the words go; the game writes the words above the sign.
    for i in range(6):
        m.bun(NAVY, on(-.6 + i*1.75, 3.6 + .15*cos(i*2.1)), (.62, .42, .25), .6, lean)
    for i in range(4):
        m.bun(NAVY, on(1.2 + i*1.75, -4.8 + .12*cos(i*1.7)), (.6, .4, .25), .6, lean)
    # Orin's hat, hung on the top of the post, and the paint pots Pim left behind.
    tip = roll(-.3) @ pitch(.16)
    hat = np.array([.9, 32.6, -.2])
    m.bun(FELT, hat, (5.6, .55, 5.2), .9, tip)
    m.bun(FELT, hat + tip @ np.array([0, 1.9, 0.0]), (3.1, 2.3, 2.9), .75, tip)
    m.bun(BAND, hat + tip @ np.array([0, .95, 0.0]), (3.3, .55, 3.1), .8, tip)
    m.bun(BRASS, hat + tip @ np.array([0, 1, -3.05]), (.5, .5, .3), 1, tip)
    for x, tint in ((5.4, ROSE), (7.9, NAVY)):
        m.turn("body", STEEL, (x, 0, -2.6 + (x-5.4)*.5), UP, [(0, 0), (1.15, 0), (1.25, 1.9), (0, 1.9)])
        m.bun(tint, (x, 1.95, -2.6 + (x-5.4)*.5), (1, .3, 1), .9)
    m.pin(WOOD, (6.2, 2.1, -2.4), (4.3, 3.6, -3.8), .22, sides=6)
    return m


if __name__ == "__main__":
    for build in (stand, scope, sign):
        model = build()
        model.write_glb(OUT / (model.name + ".glb"))
        print(model.name, np.round(np.array(model.bounds()), 1).tolist())
