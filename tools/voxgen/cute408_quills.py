"""The Quills' ship (slice 408) with one bent leg, in 0.1 m voxels. The origin is on the ground
under the middle, and the front faces -Z. The crew's own bodies are cast464_ondine.py,
cast493_pim.py and cast493_ballast.py."""
from math import cos, pi, sin

import numpy as np

from cute392_river_pump_house import unit
from cute425_coffee_truck import FRONT, UP, Truck, pitch, roll
from cute425_coffee_wheel import OUT

HULL, SHADE, SAGE, PINE = "#F1E6CB", "#D8C6A2", "#8FB08C", "#5F8468"
GLASS, SHINE, LIGHT = "#BFE3F2", "#F4FBFF", "#A9D8F5"
DARK, STEEL, BRASS = "#3A3946", "#8D90A0", "#CBA450"
ROSE, NAVY, CREAM = "#C98478", "#2F3D6B", "#F3EAD3"


def yaw(a):
    return np.array([[cos(a), 0, sin(a)], [0, 1, 0], [-sin(a), 0, cos(a)]])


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


if __name__ == "__main__":
    model = ship()
    model.write_glb(OUT / (model.name + ".glb"))
    print(model.name, np.round(np.array(model.bounds()), 1).tolist())
