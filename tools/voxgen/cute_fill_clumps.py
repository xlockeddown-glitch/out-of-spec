"""Rounded landscape masses and garden features. Metres, Y up, +Z front."""
from math import cos, sin, tau

import numpy as np

from cute_fill_plants import Garden, _strips, _turned
from cute_mesh_glb import rotation_to, sphere, tube
from cute_nature import (
    CLAY, CREAM, DEEP_TEAL, HONEY, HONEY_LIGHT, ORANGE, ROCK, ROCK_LIGHT,
    SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, SOIL_TOP, TEAL, WILT,
)


def _bloom(s, color, center, axis, radius):
    """One scalloped five-petal cushion, with a contrasting button in the middle."""
    rot = rotation_to(axis)
    points, normals = [], []
    for r, h, slope in ((0, -.48, -1), (1, 0, 0), (.79, .32, .8), (0, .4, 1)):
        for j in range(20):
            a = j*tau/20
            reach = r * (.7 if j % 4 == 0 else 1)
            points.append((reach*cos(a), h, reach*sin(a)))
            normals.append((r*cos(a), slope, r*sin(a)))
    normals = normals @ rot.T
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    s.paint(color, (radius * (points @ rot.T) + center, normals, _strips(4, 20)))
    s.oval(HONEY, center + radius*.4*rot[:, 1], radius*np.array([.36, .21, .36]),
           lat=2, lon=6, axis=axis)


def bush_a():
    s = Garden("cute_fill_bush_a")
    for color, center, radii in (
        (SAGE_DARK, (.02, .35, -.23), (.55, .35, .42)),
        (SAGE, (-.34, .36, .04), (.41, .36, .49)),
        (SAGE, (.36, .32, .09), (.39, .32, .43)),
        (SAGE, (-.02, .31, .32), (.43, .31, .33)),
        (SAGE_LIGHT, (.05, .59, -.06), (.48, .36, .46)),
    ):
        s.oval(color, center, radii, .87)
    return s.finish()


def bush_b():
    s = Garden("cute_fill_bush_b")
    s.oval(SAGE_DARK, (0, .29, -.04), (.65, .29, .51), .75, lat=6, lon=16)
    s.oval(SAGE_DARK, (-.23, .21, .23), (.38, .21, .333), .8, lat=5)
    s.oval(SAGE_DARK, (.28, .2, .19), (.32, .2, .32), .8, lat=5)
    _bloom(s, CREAM, (-.3, .5, .12), (-.45, 1, .45), .18)
    _bloom(s, CREAM, (.08, .565, -.14), (.1, 1, -.26), .155)
    _bloom(s, CREAM, (.35, .45, .23), (.6, 1, .65), .17)
    return s.finish()


def _blade(s, color, angle, height, reach):
    """Sweep a broad blade from a flared foot, through a waist, to a rolled tip."""
    out = np.array([cos(angle), 0, sin(angle)])
    across = np.array([-sin(angle), 0, cos(angle)])
    up = np.array([0., 1., 0.])
    root = reach*.36
    # Section centres are (distance from axis, fraction of blade height).
    path = [(root, 0), (root*.88, .29), (root, .65), (reach*.59, .91),
            (reach*.83, 1), (reach, 1.07-.55*reach)]
    widths = (.125, .15, .155, .129, .081, 0)
    points, normals = [], []
    for (r, y), (dr, dy), width in zip(path, np.gradient(path, axis=0), widths):
        # Keep the bottom section level with the soil.
        tangent = dr*out + height*dy*up if y else up
        tangent = tangent / np.linalg.norm(tangent)
        face = np.cross(across, tangent)
        for j in range(6):
            b = tau*j/6
            edge = cos(b)*across + .51*sin(b)*face
            points.append(r*out + y*height*up + width*edge)
            normal = cos(b)*across + sin(b)*face/.51 if width else tangent
            normals.append(normal / np.linalg.norm(normal))
    s.paint(color, (points, normals, _strips(len(path), 6)))


def tall_grass():
    s = Garden("cute_fill_tall_grass")
    for count, color, height, reach, phase in (
        (6, WILT, .54, .492, .26),
        (4, HONEY, .75, .36, .94),
        (2, HONEY_LIGHT, .92, .18, .32),
    ):
        for i in range(count):
            _blade(s, color, tau*i/count + phase, height*(1 - .12*sin(2*i)**2), reach)
    return s.finish()


def flower_mound():
    s = Garden("cute_fill_flower_mound")
    s.oval(SAGE, (0, .2, 0), (.55, .2, .513), .74, lat=6, lon=14)
    for i in range(5):
        a = tau*i/5+.25
        _bloom(s, (ORANGE, CLAY)[i % 2], (.345*cos(a), .342, .308*sin(a)),
               (.63*cos(a), 1, .63*sin(a)), .202)
    _bloom(s, ORANGE, (0, .38, 0), (0, 1, 0), .21)
    return s.finish()


def ground_cover():
    s = Garden("cute_fill_ground_cover")
    # Offset the low lobes so the highlights break the outside contour.
    for x, z, rx, rz in ((-.43, -.08, .485, .45), (.02, -.32, .62, .444),
                         (.47, .145, .445, .36), (-.17, .3, .51, .465)):
        s.oval(SAGE_DARK, (x, .051, z), (rx, .051, rz), .64, lat=5, lon=12)
    for x, z, rx, rz, h in ((-.32, .24, .415, .34, .074), (.13, -.13, .53, .46, .08),
                            (.49, .29, .265, .27, .054)):
        s.oval(SAGE, (x, .08, z), (rx, h, rz), .76, lat=5, lon=12)
    return s.finish()


def _pot(s, x, z, scale, sides):
    origin = (x, 0, z)
    profile = [(0, 0), (.24, 0), (.29, .025), (.35, .13), (.39, .31),
               (.38, .44), (.35, .53), (0, .53)]
    s.paint(CLAY, _turned(np.array(profile)*scale, sides, origin))
    for color, y, r, h in ((SAND, .49, .406, .076), (SOIL_DARK, .54, .308, .032)):
        s.oval(color, (x, y*scale, z), (r*scale, h*scale, r*scale), .55, lat=6, lon=sides)


def pot_tree():
    s = Garden("cute_fill_pot_tree")
    _pot(s, 0, 0, 1, 24)
    s.paint(SOIL_DARK, tube([(0, .53, 0), (-.05, .95, 0), (.01, 1.4, 0)], .093, 12)[0])
    s.paint(SOIL_DARK, tube([(-.05, .91, 0), (.28, 1.27, .08)], .067, 10)[0])
    s.oval(SAGE_DARK, (-.22, 1.455, .09), (.43, .385, .56), .91, lat=12, lon=24)
    s.oval(SAGE, (.245, 1.44, -.085), (.405, .41, .565), .91, lat=12, lon=24)
    s.oval(SAGE_LIGHT, (-.075, 1.71, -.065), (.49, .39, .505), .91, lat=12, lon=24)
    return s.finish()


def sapling():
    s = Garden("cute_fill_sapling")
    for i in range(8):
        a = tau*i/8
        s.oval(ROCK_LIGHT if i % 3 else ROCK, (.385*cos(a), .069, .401*sin(a)),
               (.132, .069, .132), lat=3, lon=6)
    s.stem(SOIL_DARK, [(0, 0, 0), (.022, .62, 0), (-.05, 1.15, 0)], .059, 8)
    s.oval(SAND, (-.165, .364, .108), (.052, .364, .052), .32, lat=4, lon=8)
    s.oval(DEEP_TEAL, (-.068, .474, .055), (.196, .057, .127), .45, lat=4, lon=8)
    s.oval(SAGE, (.025, 1.23, 0), (.455, .37, .45), .85, lat=5, lon=12)
    for x, y, z in ((-.26, 1.38, .28), (.21, 1.49, .24), (.31, 1.29, -.285)):
        _bloom(s, CREAM, (x, y, z), (x, y-1.2, z), .111)
    return s.finish()


def beehive():
    s = Garden("cute_fill_beehive")
    for x in (-.19, .19):
        for z in (-.19, .19):
            s.oval(SOIL_DARK, (x, .11, z), (.064, .11, .064), .45, lat=6, lon=10)
    for color, y, r, h in (
        (CREAM, .29, .35, .138), (TEAL, .4, .375, .061),
        (CREAM, .535, .36, .113), (ORANGE, .655, .376, .065),
        (CREAM, .77, .346, .099),
    ):
        s.oval(color, (0, y, 0), (r, h, r), .51, lat=8, lon=24)
    s.paint(CREAM, _turned([(0, .81), (.36, .81), (.378, .83), (.385, .865),
                            (.371, .93), (.29, 1.015), (.17, 1.075), (0, 1.1)], 28))
    s.oval(DEEP_TEAL, (0, .296, .346), (.148, .056, .039), .71, lat=6)
    s.oval(SAND, (0, .215, .36), (.19, .036, .105), .53, .52)
    return s.finish()


def seedling_rack():
    s = Garden("cute_fill_seedling_rack")
    for x in (-.81, .33):
        for z, h in ((-.205, .82), (.245, .315)):
            s.oval(SOIL_TOP, (x, h/2, z), (.057, h/2, .055), .36, lat=6, lon=10)
        s.paint(SOIL_TOP, tube([(x, .07, .245), (x, .795, -.205)], .051, 8)[0])
    for y, z in ((.32, .142), (.798, -.142)):
        s.oval(CREAM, (-.24, y, z), (.66, .119, .245), .47, .38, 6, 16)
        s.oval(DEEP_TEAL, (-.24, y+.081, z), (.674, .052, .258), .55, .38, 6, 16)
        s.oval(SOIL_DARK, (-.24, y+.123, z), (.61, .032, .206), .55, .48, 4, 16)
        for i, radius in enumerate((.124, .14, .119, .134)):
            x = -.68+.293*i
            side = 1 if i % 2 == 0 else -1
            s.paint(SAGE, sphere((x, y+.162, z-.033), radius, lat=6, lon=10))
            s.oval(SAGE_LIGHT, (x+.041*side, y+.202, z+.08), (.08, .104, .072),
                   lat=5, lon=8, axis=(side, .72, .75))
    _pot(s, .676, .13, .516, 14)
    return s.finish()


CLUMPS = {"cute_fill_" + build.__name__: build for build in (
    bush_a, bush_b, tall_grass, flower_mound, ground_cover, pot_tree, sapling,
    beehive, seedling_rack,
)}
