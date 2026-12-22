"""Three Rings (slice 455): one post of Captain Quill's ping set, the case the four posts come
in, the flag for the spot marked on the map, and Nana Bea's supply pod with its door open and
the teapot out. Each origin is on the ground under the middle and every front faces -Z."""
from math import cos, pi, sin

import numpy as np

from cute408_quills import yaw
from cute425_coffee_truck import UP, Truck, pitch, roll
from cute425_coffee_wheel import OUT

HULL, SHADE, SAGE, PINE = "#F1E6CB", "#D8C6A2", "#8FB08C", "#5F8468"
DARK, STEEL, BRASS = "#3A3946", "#8D90A0", "#CBA450"
SILVER, PEWTER, SHINE = "#C9CED9", "#A3A9B8", "#F4F7FB"
ROSE, NAVY, PAPER = "#C98478", "#2F3D6B", "#FBF4DF"
WOOD, BARK, FELT, PLUM = "#B08D62", "#7A5C3E", "#6B5B4A", "#7B5A86"
SAND = "#C98B62"


def post():
    m = Truck("ping_post")
    m.roughness = .6
    # Three short feet, a stem, a small cream box with a dial, and a dish on top.
    for i in range(3):
        a = pi/2 + i*2*pi/3
        m.pin(WOOD, (4.6*cos(a), .5, 4.6*sin(a)), (.7*cos(a), 6.2, .7*sin(a)), .6, sides=8)
        m.bun(PINE, (4.6*cos(a), .6, 4.6*sin(a)), (1.1, .7, 1.1), .8)
    m.pin(STEEL, (0, 5, 0), (0, 17, 0), .55, sides=8)
    m.bun(HULL, (0, 9.6, -.4), (3.6, 3.1, 2.2), .42)
    m.bun(SAGE, (0, 12.6, -.4), (3.2, .5, 1.9), .5)
    m.pin(BRASS, (0, 9.9, -2.4), (0, 9.9, -2.95), 2.1, sides=18)
    m.pin(PAPER, (0, 9.9, -2.8), (0, 9.9, -3.1), 1.7, sides=18)
    m.pin(ROSE, (-.2, 9.6, -3.2), (.8, 10.9, -3.2), .2, sides=6)
    for s in (-1, 1):
        m.bun(NAVY, (s*2.6, 7.5, -2.5), (.42, .42, .35), 1)
    tilt = pitch(-.5)
    c = np.array([0, 18.6, -.2])
    along = tilt @ np.array([0, 0, -1.0])
    m.bun(BRASS, c + along*.2, (1.2, 1.2, 1.2), 1)
    for i, r in enumerate((2.0, 3.1, 4.0, 4.6)):
        m.pin(HULL if i % 2 == 0 else SHADE, c + along*(.4 + i*.45), c + along*(.95 + i*.45), r, sides=20)
    m.pin(PAPER, c + along*2.2, c + along*2.35, 4.1, sides=20)
    m.pin(STEEL, c + along*1, c + along*4.6, .22, sides=6)
    m.bun(ROSE, c + along*4.8, (.62, .62, .62), 1)
    return m


def case():
    m = Truck("ping_case")
    m.roughness = .7
    m.bun(PINE, (0, 3.2, 0), (10.5, 3.2, 6), .3)
    m.bun(FELT, (0, 5.9, 0), (9.5, .8, 5.1), .3)
    for s in (-1, 1):
        for z in (-5.7, 5.7):
            m.bun(BRASS, (s*9.3, 3.2, z), (1.1, 2.9, .55), .6)
    m.bun(BRASS, (0, 4.4, -6), (1.4, 1, .5), .6)
    # The lid stands open behind, with a sheet of instructions nobody has read.
    lean = pitch(.22)
    c = np.array([0, 11.4, 6.9])
    m.bun(PINE, c, (10.5, 5.7, 1), .3, lean)
    m.bun(FELT, c + lean @ np.array([0, 0, -.7]), (9.5, 4.8, .6), .3, lean)
    m.bun(PAPER, c + lean @ np.array([-3.6, .3, -1.4]), (3.4, 2.9, .2), .3, lean @ roll(.08))
    for i in range(3):
        m.bun(NAVY, c + lean @ np.array([-3.6, 1.7 - i*1.2, -1.65]), (2.3, .2, .12), .6, lean @ roll(.08))
    # Four posts lying folded: a box and a dish each.
    for i in range(4):
        x = -6.9 + i*4.6
        m.bun(HULL, (x, 7, 1.8), (1.7, 1.2, 2), .45)
        m.pin(BRASS, (x, 8, 1.8), (x, 8.35, 1.8), .9, sides=14)
        m.pin(SHADE, (x, 6.6, -2.4), (x, 7.6, -2.4), 1.9, sides=16)
        m.bun(ROSE, (x, 7.9, -2.4), (.5, .5, .5), 1)
    return m


def flag():
    m = Truck("ping_flag")
    m.roughness = .7
    m.bun(BARK, (0, .4, 0), (2.4, .8, 2.4), .9)
    m.pin(WOOD, (0, 0, 0), (0, 24, 0), .5, sides=8)
    m.bun(BRASS, (0, 24.3, 0), (.8, .8, .8), 1)
    for i in range(9):
        h = 3.7 - i*.36
        m.bun(PLUM, (1.1 + i*1.05, 20 - i*.1, .5*sin(i*.8)), (.95, h, .35), .5)
    m.pin(PAPER, (3.3, 20, -.7), (3.3, 20, -.1), 1.5, sides=18)
    m.pin(PLUM, (3.3, 20, -.9), (3.3, 20, -.1), .8, sides=14)
    return m


def pod():
    m = Truck("supply_pod")
    m.roughness = .38
    # It came down on its side a little and stayed that way.
    lean = roll(-.1) @ pitch(.05)
    c = np.array([0, 13.2, 3])

    def on(x, y, z):
        return c + lean @ np.array([x, y, z], float)

    m.roughness = .38
    m.bun(SILVER, c, (15, 14.2, 13.5), 1, lean, detail=26)
    m.bun(PEWTER, on(0, 0, 0), (15.35, 1.1, 13.85), 1, lean, detail=26)
    for a in np.arange(0, 2*pi, pi/8):
        if abs(a - 3*pi/2) > .9:  # rivets round the seam, but not across the door
            m.bun(STEEL, on(15.3*cos(a), 0, 13.8*sin(a)), (.5, .5, .5), 1)
    # Dents, each with a crease of light under it.
    for x, y, z, r in ((9.8, 7.8, -6.4, 2.9), (-10.8, 7.4, -4.6, 2.3), (11.8, -5, -5.9, 2.2), (-3, 13, -3.4, 2.4)):
        n = np.array([x/15**2, y/14.2**2, z/13.5**2])
        n /= np.linalg.norm(n)
        p = on(x, y, z)
        m.pin(PEWTER, p - lean @ n*1.5, p + lean @ n*.25, r, sides=18)
        m.pin(STEEL, p - lean @ n*1.5, p + lean @ n*.4, r*.62, sides=16)
    # The doorway: a round brass frame, dark inside, a quilt and a lamp.
    m.pin(BRASS, on(-1, -1.5, -10.2), on(-1, -1.5, -13.6), 8.3, sides=30)
    m.pin(DARK, on(-1, -1.5, -11), on(-1, -1.5, -13.9), 7.2, sides=30)
    m.bun(ROSE, on(-1, -6.3, -13.6), (5, 1.6, 1), .7, lean)
    for i in range(4):
        m.bun(PAPER if i % 2 else PLUM, on(-4 + i*2, -6.1, -14.4), (.85, 1.1, .4), .6, lean)
    m.bun(HULL, on(-1, 3.4, -13.9), (1.3, 1.3, .6), 1)
    # The door, wide open on its hinge at the right, with the note stuck on it.
    turn = lean @ yaw(-.95)
    d = on(12.6, -1.5, -16.2)
    m.pin(SILVER, d - turn @ np.array([0, 0, .8]), d + turn @ np.array([0, 0, .8]), 8, sides=30)
    m.pin(PEWTER, d - turn @ np.array([0, 0, 1.1]), d + turn @ np.array([0, 0, .7]), 6.7, sides=30)
    for y in (-3.5, 3.5):
        m.pin(BRASS, on(6.6, y - 1.5, -12.4), on(8.1, y - 1.5, -12.9), .8, sides=10)
    m.bun(PAPER, d + turn @ np.array([0, .8, -1.4]), (3.7, 4.2, .25), .3, turn @ roll(.07))
    for i in range(5):
        m.bun(NAVY, d + turn @ np.array([(-.3 if i == 4 else 0), 3.3 - i*1.25, -1.7]), (2.7 if i < 4 else 1.4, .32, .14), .6, turn @ roll(.07))
    # The aerial on top, bent, and its loose end.
    m.pin(STEEL, on(3, 13.5, 2), on(4.2, 19, 2), .4, sides=8)
    m.pin(STEEL, on(4.2, 19, 2), on(7.4, 21.6, 1.4), .32, sides=8)
    m.bun(ROSE, on(7.6, 21.8, 1.4), (.8, .8, .8), 1)
    # Sand it pushed up when it landed.
    for i in range(16):
        a = i*2*pi/16
        if abs(a - 3*pi/2) > .75:
            m.bun(SAND, (13.2*cos(a), .3, 3 + 12*sin(a)), (4.2, 1.5 + .7*sin(i*2.3), 3.6), .95)
    teapot(m, np.array([-8.2, 0, -17.5]))
    return m


def teapot(m, at):
    """On a crate: a teapot in a knitted cosy, tied on with a great deal of aerial cable."""
    m.bun(WOOD, at + (0, 2.4, 0), (5.2, 2.4, 4.2), .3)
    for s in (-1, 1):
        m.bun(BARK, at + (s*3, 2.4, -.1), (.6, 2.5, 4.3), .4)
    c = at + (0, 8.1, 0)
    m.bun(PAPER, c, (3.6, 3.1, 3.4), .95)
    m.pin(PAPER, c + (-2.6, -.6, -.4), c + (-5.4, 1.9, -.9), .75, sides=10)
    for i in range(9):
        a = -1.2 + i*2.4/8
        m.bun(PAPER, c + (3.2 + 1.9*cos(a), 2*sin(a), 0), (.55, .6, .55), 1)
    # Knitting: rows of stitches, wool colors in turn.
    for row in range(5):
        y = -1.3 + row*1.0
        r = 3.75*(1 - (max(y, 0)/4.4)**2)**.5
        for i in range(18):
            a = (i + .5*(row % 2))*2*pi/18
            if row < 3 and (abs(a - pi) < .3 or min(a, 2*pi - a) < .3):
                continue  # room for the spout and the handle
            m.bun((ROSE, HULL, PLUM)[row % 3], c + (r*cos(a), y, r*.95*sin(a)), (.78, .66, .78), .95)
    m.bun(ROSE, c + (0, 3.6, 0), (1.9, .8, 1.8), 1)
    m.bun(PLUM, c + (0, 4.8, 0), (1.25, 1.15, 1.25), 1)
    # Three turns of navy cable round the lot, and the tail that runs back to the pod.
    last = None
    for i in range(61):
        a = i*6*pi/60
        p = c + (4.45*cos(a), -1.9 + 3.6*i/60 + .35*sin(a*1.5), 4.25*sin(a))
        if last is not None:
            m.pin(NAVY, last, p, .27, sides=6)
        last = p
    path = [last, at + (6.2, 5, 1.5), at + (7.4, .5, 2.4), at + (9, .35, 5), at + (6.4, 3.6, 7.6)]
    for a, b in zip(path, path[1:]):
        m.pin(NAVY, a, b, .3, sides=6)
        m.bun(NAVY, b, (.32, .32, .32), 1)


if __name__ == "__main__":
    for build in (post, case, flag, pod):
        model = build()
        model.write_glb(OUT / (model.name + ".glb"))
        print(model.name, np.round(np.array(model.bounds()), 1).tolist())
