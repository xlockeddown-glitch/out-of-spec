"""The Quills (slice 408): their ship with one bent leg, Captain Ondine Quill, her son Pim
and the round robot Ballast. The ship is in 0.1 m voxels and the three in 0.05 m voxels.
Every origin is on the ground under the middle, and every front faces -Z."""
from math import cos, pi, sin

import numpy as np

from cute392_river_pump_house import unit
from cute425_coffee_truck import FRONT, UP, Truck, pitch, roll
from cute425_coffee_wheel import OUT

HULL, SHADE, SAGE, PINE = "#F1E6CB", "#D8C6A2", "#8FB08C", "#5F8468"
GLASS, SHINE, LIGHT = "#BFE3F2", "#F4FBFF", "#A9D8F5"
DARK, STEEL, BRASS = "#3A3946", "#8D90A0", "#CBA450"
ROSE, NAVY, CREAM = "#C98478", "#2F3D6B", "#F3EAD3"
SKIN, BLUSH, HAIR, CURL = "#B9773F", "#C8664E", "#4A2E22", "#6A4230"
OLIVE, BOOT, PENCIL, PAPER = "#6F7A45", "#5A3A28", "#F2D24B", "#FBF4DF"
SHIRT, BIB, MUSTARD = "#7C93B5", "#7FA98A", "#DDBF58"


def yaw(a):
    return np.array([[cos(a), 0, sin(a)], [0, 1, 0], [-sin(a), 0, cos(a)]])


def on_face(center, radii, power, dx, dy, lift=0.0):
    """The point on the front of a rounded head, dx to the side and dy up from its middle."""
    k = 2/power
    t = max(1e-4, 1 - abs(dx/radii[0])**k - abs(dy/radii[1])**k)
    return (center[0]+dx, center[1]+dy, center[2] - radii[2]*t**(1/k) - lift)


def face(m, center, radii, power, eye_x, eye_y, eye=(1.0, 1.35), smile=True):
    for s in (-1, 1):
        m.bun(DARK, on_face(center, radii, power, s*eye_x, eye_y, -.25), (eye[0], eye[1], .55), 1, part="head")
        m.bun(SHINE, on_face(center, radii, power, s*eye_x+.3, eye_y+.5, .2), (.3, .34, .2), 1, part="head")
        m.bun(BLUSH, on_face(center, radii, power, s*(eye_x+1.7), eye_y-1.9, -.3), (1.25, .8, .5), 1, part="head")
    if smile:
        for dx, dy in ((-1.1, -2.55), (-.55, -2.85), (0, -2.95), (.55, -2.85), (1.1, -2.55)):
            m.bun(HAIR, on_face(center, radii, power, dx, eye_y+dy, -.1), (.42, .3, .3), 1, part="head")


def ship():
    m = Truck("quill_ship")
    m.roughness = .62
    c, r = np.array([0, 19.5, 0.0]), np.array([15, 12, 14.0])

    def skin(u, inset=0.0):
        u = unit(np.array(u, float))
        return c + r*u*(1-inset)

    m.oval("body", HULL, c, r, 1, 1, 18, 36)
    m.oval("body", SHADE, c+(0, -1.2, 0), r*(.93, .93, .93), 1, 1, 12, 36)
    m.oval("body", HULL, c+(0, .5, 0), r*(1.005, .97, 1.005), 1, 1, 18, 36)
    m.oval("body", SAGE, (0, 16.4, 0), (15.3, 1.5, 14.3), .7, 1, 6, 36)
    for i in range(14):
        a = (i+.5)*2*pi/14
        m.bun(BRASS, (15.5*cos(a), 16.4, 14.5*sin(a)), (.6, .6, .6), 1)
    m.turn("body", DARK, (0, 4.6, 0), UP, [(0, 0), (4.6, 0), (5.8, 1), (4.4, 4), (0, 4)])
    m.turn("body", PINE, (0, 7.6, 0), UP, [(0, 0), (6.6, 0), (7, .6), (6.6, 1.2), (0, 1.2)])
    # The glass dome on its collar, a little forward, with the captain's chair inside.
    m.disc("body", PINE, (0, 28.9, -1), UP, 0, 1.7, 8.3, .6, 24)
    m.oval("body", GLASS, (0, 30.2, -1), (7.1, 5.8, 7.1), 1, 1, 12, 28)
    m.bun(SHINE, (-2.6, 33.9, -5.25), (1.9, .8, .7), 1, roll(.5))
    m.bun(SHINE, (-4.5, 32.2, -5.2), (.6, .5, .4), 1)
    # A round door with its window and handle, and one step under it.
    m.disc("body", SHADE, (0, 18.8, -12.9), FRONT, 0, 1.5, 4.5, .5, 24)
    m.disc("body", PINE, (0, 18.8, -13.2), FRONT, 0, 1.4, 5.1, .4, 24)
    m.disc("body", SHADE, (0, 18.8, -13.4), FRONT, 0, 1.5, 4.4, .5, 24)
    m.disc("body", BRASS, (0, 20, -14.2), FRONT, 0, .8, 2.1, .3, 16)
    m.disc("body", GLASS, (0, 20, -14.4), FRONT, 0, .8, 1.5, .3, 16)
    m.bun(BRASS, (2.9, 17.3, -14.9), (.7, .7, .6), 1)
    m.bun(SAGE, (0, 12.6, -13.2), (3.4, .7, 2), .6)
    for s in (-1, 1):
        m.disc("body", BRASS, (s*13.6, 21.5, -1.5), (s, .12, 0), 0, 1.3, 2.9, .4, 20)
        m.disc("body", GLASS, (s*13.9, 21.54, -1.5), (s, .12, 0), 0, 1.3, 2.1, .4, 20)
        m.bun(SAGE, (s*16.6, 13.6, 6.5), (4.6, 6.2, 1.3), .72, roll(-s*.32))
        m.bun(PINE, (s*20.2, 9.4, 6.5), (1.3, 1.6, 1.6), .8)
    m.bun(SAGE, (0, 14.2, 15.6), (1.3, 6.4, 4.6), .72, pitch(-.3))
    # Patches from other landings: one rose, one navy, each with its rivets.
    for u, color in (((-.62, .3, -.72), ROSE), ((.5, -.16, -.85), NAVY), ((-.9, -.1, .42), ROSE)):
        out = unit(np.array(u)/r)
        side = unit(np.cross(UP, out))
        up = np.cross(out, side)
        frame = np.column_stack([side, up, out])
        at = skin(u) + out*.15
        # A flat square plate with a paler rim, a rivet in each corner and a row of stitches.
        m.bun(SHADE, at - out*.12, (3.5, 3.5, .4), .3, frame)
        m.bun(color, at + out*.1, (3.05, 3.05, .4), .3, frame)
        for a in (-1, 1):
            for b in (-1, 1):
                m.bun(BRASS, at + side*a*2.35 + up*b*2.35 + out*.5, (.42, .42, .3), 1)
            for t in (-1.1, 0, 1.1):
                m.bun(CREAM, at + side*t + up*a*2.4 + out*.5, (.36, .13, .12), .8, frame)
    m.pin(STEEL, (6.2, 28, 7), (7.4, 37.6, 8), .45)
    m.bun(BRASS, (6.3, 29.4, 7.1), (1, .7, 1), 1)
    m.bun(LIGHT, (7.5, 38.3, 8.1), (1.25, 1.25, 1.25), 1)
    # The hull leans over its bent leg.
    lean = roll(-np.deg2rad(7))
    pivot = np.array([0, 8.0, 0])
    for chunks in m.parts["body"].values():
        for p, n, _ in chunks:
            p[:] = (p-pivot) @ lean.T + pivot
            n[:] = n @ lean.T

    def leaned(at):
        return (np.array(at)-pivot) @ lean.T + pivot

    for u, foot in (((-.74, -.52, -.44), (-19.5, 0, -13.5)), ((0, -.52, .86), (0, 0, 20.5))):
        top = leaned(skin(u, .08))
        foot = np.array(foot, float)
        m.pin(STEEL, top, foot+(0, 1, 0), 1.25, "legs")
        m.pin(PINE, top, top+(foot-top)*.48, 1.95, "legs")
        m.bun(BRASS, top+(foot-top)*.5, (2.2, .7, 2.2), 1, part="legs")
        m.disc("legs", DARK, foot, UP, 0, 1.5, 3.4, .5, 20)
    # The bent one: out to a knee, then folded back in under the hull.
    top = leaned(skin((.74, -.52, -.44), .08))
    knee, foot = np.array([22.2, 8.2, -15.2]), np.array([15.2, .5, -11.5])
    m.pin(PINE, top, knee, 1.95, "legs")
    m.pin(STEEL, knee, foot+(0, 1, 0), 1.25, "legs")
    m.bun(ROSE, knee, (2.7, 2.5, 2.7), .9, part="legs")
    m.bun(CREAM, knee+(.9, .3, -1.5), (1.7, .5, 1.2), .8, roll(.5), "legs")
    m.bun(CREAM, knee+(.9, .3, -1.5), (1.7, .5, 1.2), .8, roll(-.6), "legs")
    m.disc("legs", DARK, foot+(-.3, -.5, 0), (-.34, 1, .1), 0, 1.5, 3.4, .5, 20)
    return m


def ondine():
    m = Truck("quill_ondine")
    m.roughness = .7
    for s in (-1, 1):
        m.bun(BOOT, (s*2.3, 1.5, -.7), (2.05, 1.5, 3), .7)
        m.bun(OLIVE, (s*2.2, 4.6, 0), (1.9, 3.2, 2.1), .75)
    # A long navy coat with cream trim, a belt and two rows of brass buttons.
    m.oval("body", NAVY, (0, 14.4, 0), (5.5, 7.6, 4.3), .72, .9, 12, 24)
    m.oval("body", NAVY, (0, 9, 0), (6.3, 3.6, 4.9), .7, .9, 10, 24)
    m.oval("body", CREAM, (0, 6.1, 0), (6.45, .8, 5.05), .6, .9, 6, 24)
    m.oval("body", BOOT, (0, 12.4, 0), (5.85, .75, 4.6), .6, .9, 6, 24)
    m.bun(BRASS, (0, 12.4, -4.5), (1, .95, .5), .6)
    m.bun(CREAM, (0, 16.3, -4.1), (.55, 3.4, .5), .7)
    m.oval("body", CREAM, (0, 21.2, 0), (4.4, 1.3, 3.7), .8, .9, 6, 24)
    for s in (-1, 1):
        for y in (14.6, 16.6, 18.6):
            m.bun(BRASS, (s*1.9, y, -4.25 + (y-14.6)*.1), (.5, .5, .4), 1)
        m.bun(CREAM, (s*4.6, 20.4, -.2), (1.9, .9, 2.4), .8, roll(-s*.35))
    # Her left arm hangs; her right holds the chart out in front.
    m.bun(NAVY, (6.4, 15.6, 0), (1.75, 4.9, 1.95), .8, roll(.16))
    m.bun(CREAM, (7.15, 11.5, 0), (1.9, .8, 2.1), .8, roll(.16))
    m.bun(SKIN, (7.35, 10.1, -.1), (1.5, 1.4, 1.6), .9)
    m.bun(NAVY, (-6.2, 17.6, -.8), (1.75, 3.2, 1.95), .8, pitch(.5))
    m.bun(NAVY, (-5.9, 15.3, -3.6), (1.7, 1.75, 3), .8)
    m.bun(CREAM, (-5.7, 15.3, -5.9), (1.85, 1.9, .8), .8)
    m.bun(SKIN, (-5.4, 15.4, -7), (1.4, 1.4, 1.3), .9)
    chart = pitch(-.5) @ yaw(.25)
    m.bun(PAPER, (-2.6, 15.6, -8.3), (4.4, 3.2, .35), .45, chart)
    for dx, dy, color, size in ((-1.6, .9, SAGE, (1.6, .28, .2)), (.6, 0, SHIRT, (2.2, .28, .2)), (-.8, -1, SAGE, (1.9, .28, .2)),
            (2.2, 1.3, BLUSH, (.55, .55, .25))):
        m.bun(color, np.array([-2.6, 15.6, -8.3]) + np.array([dx, dy, -.42]) @ chart.T, size, .8, chart)
    # Head, hair in a big bun, and a pencil behind each ear.
    c, r, power = (0, 27.6, -.3), (7.4, 6.5, 6.5), .76
    m.bun(SKIN, (0, 21.6, 0), (2.2, 1.4, 2.1), .85)
    m.oval("head", SKIN, c, r, power, power, 18, 36)
    face(m, c, r, power, 2.9, -.2)
    for s in (-1, 1):
        m.bun(HAIR, on_face(c, r, power, s*2.9, 2.1, -.1), (1.3, .3, .35), .8, roll(-s*.12), "head")
        m.bun(SKIN, (s*7.3, 26.9, -.4), (1.1, 1.6, 1.4), .93, part="head")
        m.bun(BRASS, (s*7.6, 25.6, -.6), (.5, .5, .5), 1, part="head")
        # Each pencil is as thick as her arm and sticks out past brow and bun, so it reads from the path.
        m.pin(PENCIL, (s*8.7, 26.4, 5.4), (s*8.5, 31.3, -7.6), 1.2, "head", 8)
        m.pin(ROSE, (s*8.72, 26.05, 6.5), (s*8.7, 26.4, 5.3), 1.28, "head", 8)
        m.pin(BRASS, (s*8.7, 26.5, 5.4), (s*8.69, 26.75, 4.7), 1.3, "head", 8)
        m.pin(CREAM, (s*8.5, 31.3, -7.5), (s*8.47, 31.75, -8.9), .85, "head", 8)
        m.bun(DARK, (s*8.46, 31.95, -9.5), (.5, .5, .75), 1, part="head")
        m.bun(HAIR, (s*6.3, 29.2, .8), (1.9, 4.2, 4.8), .9, part="head")
    m.oval("head", HAIR, (0, 28.9, 1.5), (7.6, 5.9, 6.1), .85, .9, 14, 28)
    for i in range(-2, 3):
        m.bun(HAIR if i % 2 else CURL, (i*2.7, 32.6-.16*i*i, -4.2+.3*i*i), (2.2, 1.9, 2.2), .95, roll(-i*.3), "head", 16)
    m.oval("head", HAIR, (0, 35.6, 1.6), (3.9, 3.4, 3.7), 1, 1, 12, 20)
    m.oval("head", CURL, (.9, 36.5, .5), (2.2, 2, 2.2), 1, 1, 10, 16)
    m.oval("head", ROSE, (0, 33.4, 1.6), (3.1, .7, 3), .8, 1, 6, 20)
    return m


def pim():
    m = Truck("quill_pim")
    m.roughness = .7
    for s in (-1, 1):
        m.bun(BOOT, (s*2.1, 1.3, -.6), (1.95, 1.3, 2.7), .7)
        m.bun(BIB, (s*2, 3.8, 0), (1.9, 2.5, 2), .75)
    m.bun(MUSTARD, (-2.2, 3.6, -1.75), (1.15, 1.05, .5), .6)
    m.oval("body", SHIRT, (0, 9.4, 0), (4.5, 3.6, 3.7), .75, .9, 10, 24)
    m.oval("body", BIB, (0, 7.6, 0), (4.75, 3.4, 3.95), .7, .9, 10, 24)
    m.bun(BIB, (0, 10.3, -3.4), (2.7, 2, .7), .6)
    m.bun(ROSE, (1.5, 7.3, -3.9), (1.15, 1.05, .45), .6)
    for s in (-1, 1):
        m.bun(BIB, (s*2.2, 11.6, -1.4), (.6, 2.2, 2.6), .7, pitch(-.5))
        m.bun(BRASS, (s*2.2, 11.4, -3.75), (.5, .5, .4), 1)
    # One hand holds his map of everything; the other has the crayon.
    m.bun(SHIRT, (5.2, 10.2, -.9), (1.5, 2.6, 1.6), .8, pitch(.6))
    m.bun(SKIN, (5.3, 8.9, -3.3), (1.3, 1.3, 1.3), .9)
    m.pin(BLUSH, (5.3, 8.6, -4), (5.5, 11.2, -4.8), .45, sides=8)
    m.bun(SHIRT, (-5.2, 10.2, -.9), (1.5, 2.6, 1.6), .8, pitch(.6))
    m.bun(SKIN, (-5.2, 8.9, -3.3), (1.3, 1.3, 1.3), .9)
    sheet = pitch(.75) @ yaw(.2)
    at = np.array([-1.6, 9.9, -6.6])
    m.bun(SHADE, at + np.array([0, 0, .2]) @ sheet.T, (5.3, 4.1, .3), .35, sheet)
    m.bun(PAPER, at, (5, 3.8, .3), .35, sheet)
    # One bold route across it, and a cross where the colony should be.
    for dx, dy, color, size, turn in ((-1.4, -.3, DARK, (2.6, .42, .2), .35), (1.1, .5, DARK, (1.5, .42, .2), -.3),
            (3, 1.3, BLUSH, (1.05, .36, .22), .8), (3, 1.3, BLUSH, (1.05, .36, .22), -.8)):
        m.bun(color, at + np.array([dx, dy, -.36]) @ sheet.T, size, .8, sheet @ roll(turn))
    c, r, power = (0, 18.7, -.3), (7.9, 6.9, 6.9), .76
    m.oval("head", SKIN, c, r, power, power, 18, 36)
    face(m, c, r, power, 3.2, -.4, (1.1, 1.5))
    for s in (-1, 1):
        m.bun(SKIN, (s*7.8, 17.9, -.3), (1.1, 1.6, 1.4), .93, part="head")
    m.bun(BLUSH, on_face(c, r, power, 0, -1.5, -.2), (.6, .45, .5), 1, part="head")
    # A mop of curls: a dark cap with lighter coils all over it.
    m.oval("head", HAIR, (0, 20.4, 1.3), (8.2, 6, 6.6), .88, .92, 14, 28)
    rng = np.random.default_rng(408)
    for i in range(34):
        a = i*2.39996
        h = .12 + .88*(i+.5)/34
        ring = (1-h*h)**.5
        at = np.array([8.3*ring*cos(a), 20.6 + 6.3*h, 1.2 + 6.9*ring*sin(a)])
        if at[2] < -5.6 and at[1] < 23.4:
            continue
        size = 1.9 + .5*rng.random()
        m.bun(CURL if i % 3 == 0 else HAIR, at, (size, size, size), 1, part="head")
    for i in range(-2, 3):
        m.bun(HAIR if i % 2 else CURL, (i*2.9, 24.1-.2*i*i, -4.9+.33*i*i), (2.1, 1.8, 2), 1, part="head")
    return m


def ballast():
    m = Truck("quill_ballast")
    m.roughness = .6
    for s in (-1, 1):
        m.bun(DARK, (s*4.6, 1.3, -1.2), (3.1, 1.3, 4.2), .7)
        m.bun(HULL, (s*11, 11.6, -.6), (1.8, 3.3, 2.1), .85, roll(s*.22))
        m.bun(DARK, (s*11.75, 8.3, -.7), (1.9, 1.5, 2.1), .9)
    m.oval("body", HULL, (0, 12.6, 0), (10.6, 10.4, 10.2), .9, .96, 18, 36)
    m.oval("body", SHADE, (0, 8.6, 0), (10.2, 6.2, 9.8), .9, .96, 10, 36)
    m.oval("body", HULL, (0, 13.2, 0), (10.62, 9.6, 10.22), .9, .96, 18, 36)
    # A dark visor with two pale eyes, and a cheek on either side.
    m.bun(DARK, (0, 15.6, -8.2), (7.4, 3.6, 2.2), .62)
    for s in (-1, 1):
        m.bun(LIGHT, (s*3, 15.8, -10.25), (1.45, 1.9, .5), .9)
        m.bun(SHINE, (s*3+.45, 16.6, -10.6), (.42, .5, .25), 1)
        m.bun(BLUSH, (s*7.9, 13, -6.2), (1.2, .85, .9), 1)
    # A sage cap with a brass knob and a little lamp.
    m.oval("body", SAGE, (0, 21.6, 0), (7.4, 2.6, 7.1), .8, .96, 8, 28)
    m.oval("body", PINE, (0, 20.3, 0), (8.1, .8, 7.8), .7, .96, 6, 28)
    m.bun(BRASS, (0, 24.1, 0), (1.3, .8, 1.3), .9)
    m.pin(STEEL, (0, 24.4, 0), (0, 26.6, 0), .35, sides=8)
    m.bun(LIGHT, (0, 27.2, 0), (.95, .95, .95), 1)
    # A belt of brass weights, and a pouch for the errors it has rounded off.
    m.oval("body", BOOT, (0, 8.2, 0), (10.55, .9, 10.15), .8, .96, 6, 36)
    for i in range(-2, 3):
        a = -pi/2 + i*.52
        at = np.array([10.5*cos(a), 6.5, 10.1*sin(a)])
        m.bun(BRASS, at, (1.9, 2.2, 1.5), .6, yaw(-i*.52))
        m.bun(SHADE, at + (0, 2.1, 0), (.5, .5, .5), 1)
    m.bun(SAGE, (9.3, 10.4, -4.4), (2.2, 2.7, 2.5), .7, yaw(-.9))
    m.bun(PINE, (9.5, 12.2, -4.6), (2.35, 1, 2.65), .7, yaw(-.9))
    m.bun(BRASS, (10.75, 11.6, -5.9), (.5, .5, .5), 1)
    m.bun(ROSE, (-6.2, 19.2, -5.9), (1.9, 1.5, 1.2), .7, yaw(.6))
    return m


if __name__ == "__main__":
    for build in (ship, ondine, pim, ballast):
        model = build()
        model.write_glb(OUT / (model.name + ".glb"))
        print(model.name, np.round(np.array(model.bounds()), 1).tolist())
