"""Build the garden banks with the Station Lanes kit. Metres, Y up, +Z toward shore."""
from math import cos, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import rotation_to
from cute_nature import (CLAY, CREAM, DEEP_TEAL, HONEY, ICE_LIGHT, PINK, ROCK_SHADOW, SAGE,
                         SAGE_DARK, SAGE_LIGHT, SAND, SOIL, SOIL_DARK, SOIL_TOP)
from cute_station_lanes import Lane


def jetty():
    """A short landing with a rope across the shore end and a coiled line on the boards."""
    s = Lane("jetty")
    # The piles reach below the bed. A dark tide mark and a salvaged collar on each one.
    for x in (-.68, .68):
        s.body(SOIL_DARK, (x, .16, 0), (.09, .09, .96))
        for z in (-.78, .78):
            s.turned(SOIL_TOP, [(.105, -1), (.11, .22), (.116, .91), (.105, .96), (0, .96)], (x, z), 10)
            s.turned(DEEP_TEAL, [(.11, -.05), (.123, -.02), (.122, .10), (.10, .12)], (x, z), 10)
            s.turned(CREAM, [(.11, .85), (.12, .87), (.117, .96), (.09, .99), (0, 1)], (x, z), 10)
            s.lashing((x, .68, z), .12, 3, .046)
    for i in range(7):
        z = (i-3)*.28
        s.body((SOIL, CLAY, SOIL, SAND)[i % 4], (.012*sin(i*3), .29, z),
               (.796+.014*cos(i), .064, .133), .38, .24, lat=6, lon=16)
        if abs(i-3) < 2:
            for x in (-.68, .68):
                s.disc(ROCK_SHADOW, (x, .35, z), .028, .012, lon=7)
    for start, end in [((-.68, .78), (.68, .78)), ((-.68, -.78), (-.68, .78)), ((.68, -.78), (.68, .78))]:
        a, b = np.array(start), np.array(end)
        rope = []
        for t in np.linspace(0, 1, 10):
            x, z = a+(b-a)*t
            rope.append((x, .75-.74*t*(1-t), z))
        s.rod(CREAM, .042, rope, 7)
    for r in (.104, .18, .256):
        s.rod(SOIL_DARK, .041, [(.22+r*cos(a), .392, -.38+r*.8*sin(a)) for a in np.linspace(0, tau, 17)], 6)
    s.rod(SOIL_DARK, .041, [(.476, .392, -.38), (.55, .392, -.54), (.58, .53, -.71), (.60, .72, -.78)], 6)
    s.lantern_at((-.68, 1.25, -.78), 1.55)
    return s


def birch():
    """White bark with broken charcoal seams and one soft crown, dark below and light on top."""
    s = Lane("birch")
    s.turned(ICE_LIGHT, [(.20, -.24), (.185, .02), (.134, .24), (.115, 1.4),
                         (.08, 2.25), (.05, 2.92), (0, 2.96)], sides=10)
    for i in range(12):
        y = .19+i*.139
        a = i*2.39
        r = .14-.018*y
        s.body(ROCK_SHADOW, (r*cos(a), y, r*sin(a)), (.03, .026+.011*cos(i), .087),
               .8, 1, np.array([[cos(a), 0, -sin(a)], [0, 1, 0], [sin(a), 0, cos(a)]]), 4, 8)
    for i in range(4):
        a = i*tau/4+.5
        s.rod(ICE_LIGHT, .06, [(0, 1.25+.1*i, 0), (.3*cos(a), 1.7, .3*sin(a)), (.5*cos(a), 2.1, .5*sin(a))], 8)
    # Wide lobes sink well into each other, so the crown reads as one shape with a wavy edge.
    for count, ring, y, size, color, turn in [(5, .52, 2.12, (.55, .46, .55), SAGE_DARK, .3),
                                              (5, .40, 2.62, (.56, .48, .56), SAGE, .95),
                                              (3, .20, 3.06, (.50, .46, .50), SAGE, .2)]:
        for i in range(count):
            a = i*tau/count+turn
            s.body(color, (ring*cos(a), y+.06*sin(i*2.7), ring*sin(a)), size, 1, 1, lat=8, lon=14)
    s.body(SAGE_LIGHT, (.03, 3.37, -.02), (.42, .40, .42), 1, 1, lat=8, lon=14)
    # Thin ends hang from the lower rim, as they do on an old birch.
    for i in range(9):
        a = i*tau/9+.15
        r = .86+.05*sin(i*2.3)
        long = .30+.07*cos(i*1.9)
        s.body(SAGE_DARK if i % 3 else SAGE, (r*cos(a), 1.86-.3*long, r*sin(a)), (.125, long, .125), 1, 1,
               rotation_to((-.16*cos(a), 1, -.16*sin(a))), 6, 8)
    return s


def meadow():
    """Three overlapping tufts with oat-colored tips, two daisies and a pink bloom."""
    s = Lane("meadow")
    for i, (x, z, size) in enumerate([(-.29, .05, .41), (.03, -.11, .55), (.31, .13, .32)]):
        for j in range(9):
            a = j*2.4+i
            lean = .28+.11*j
            s.leaf((SAGE_DARK, SAGE, SAGE_LIGHT)[j % 3], (x+.06*cos(a), -.09, z+.06*sin(a)),
                   (lean*cos(a), 1, lean*sin(a)), size*(1+.15*sin(3*a)), .066, 4, 6)
    for x, y, z, color in [(-.28, .41, .15, CREAM), (.12, .52, .02, PINK), (.33, .34, .16, CREAM)]:
        s.rod(SAGE_DARK, .016, [(x*.78, -.06, z), (x, y, z)], 5)
        for j in range(5):
            a = j*tau/5
            s.body(color, (x+.07*cos(a), y-.018*sin(a), z+.07*sin(a)), (.054, .034, .054), .9, 1, lat=4, lon=6)
        s.body(HONEY, (x, y+.025, z), (.059, .041, .059), .9, 1, lat=4, lon=8)
    return s


if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets/voxels_cute"
    for build in (jetty, birch, meadow):
        model = build()
        model.write_glb(out / f"{model.name}.glb")
        points = np.concatenate([p for colors in model.parts.values() for chunks in colors.values() for p, _, _ in chunks])
        print(model.name, model.bounds(), "radius", np.linalg.norm(points[:, [0, 2]], axis=1).max())
