"""Farm entrances in metres and Lab Quarter models in their original voxel units."""
from math import cos, pi, sin
from pathlib import Path

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, superquadric, tube

OUT = Path(__file__).resolve().parents[2] / "assets/voxels_cute"
INK, CREAM, CORAL, GOLD = "#43516B", "#FFE6B6", "#F57951", "#FFBD50"
JADE, WHITE = "#499797", "#FFF4DC"


class FarmModel(MeshModel):
    def shell(self, color, at, radii, profile=.4, section=1., axis=None, lit=False):
        rot = rotation_to(axis) if axis is not None else None
        self.add("emit_light" if lit else "prop", color,
                 superquadric(at, radii, profile, section, rot, 10, 20))

    def disc(self, color, y, r, h, **kwargs):
        self.shell(color, (0, y, 0), (r, h / 2, r), **kwargs)

    def rod(self, color, a, b, radius):
        self.add("prop", color, tube([a, b], radius, 10))


def tunnel():
    m = FarmModel("tunnel_mouth")
    # A sequence of smaller archways, painted on the back wall. The brighter
    # centre and converging sleepers suggest depth behind the collision plane.
    for i, color in enumerate(("#73465A", "#9B5151", "#CB6948", "#FF9747", "#FFD071")):
        r = 2.06 - .34*i
        z = -.8 + .045*i
        arch = [(r*cos(a), .42*r + r*sin(a), z) for a in np.linspace(0, pi, 33)]
        edge = [(r, 0, z), *arch, (-r, 0, z)]
        points = [(0, 0, z), *edge]
        faces = [(0, j, j+1) for j in range(1, len(edge))]
        m.add("emit_light" if i > 1 else "prop", color,
              (points, [(0, 0, 1)] * len(points), faces))
    m.shell("#865062", (0, 1.25, -.96), (2.25, 1.36, .15), .32, .35)
    for j in range(4):
        m.shell("#AF6E52", (0, .04, -.45 + .52*j), (.64 + .17*j, .06, .145), .28, .24)
    for side in (-1, 1):
        m.rod(GOLD, (.35*side, .1, -.56), (.85*side, .1, 1.35), .048)
        m.shell("#B36561", (side*2.55, .51, .16), (.94, .67, 1.33), .48, .51)
        m.shell("#D48468", (side*2.41, 1.4, 0), (.79, .68, 1.21), .49, .52,
                axis=(side*.1, 1, .03))
        # Small brass-capped lamps set into each cheek.
        x = side*2.22
        m.shell(INK, (x, 1.42, 1.16), (.28, .41, .2))
        m.shell("#FFCA60", (x, 1.43, 1.32), (.22, .28, .2), .7, lit=True)
        m.shell(GOLD, (x, 1.7, 1.29), (.28, .095, .26), .8)
        for j in range(3):
            m.shell("#F5A275", (side*(2.78 + j*.21), .13, 1.29 - j*.08),
                    (.22, .26 - .04*j, .23), .65, .73)
    # Tapered shoulders and a slightly proud central keystone.
    for i in range(-3, 4):
        a = i*.425
        color = ("#F5AA78", "#DE8A69", "#C57368", "#E7946D")[abs(i)]
        m.shell(color, (2.24*sin(a), 1.78 + 1.55*cos(a), -.09 + .04*sin(i)),
                (.67 if i else .62, .62 if i else .72, 1.21 if i else 1.35),
                .49, .47, (sin(a), cos(a), .045*sin(3*i)))
    # A small sprig on the crown echoes the mossy farm stones.
    for i in (-1, 0, 1):
        m.shell(JADE if i else "#99C96C", (-.89 + i*.17, 3.82, .15),
                (.11, .35, .15), .88, axis=(i*.94, 1, .32))
    return m


def colony_hab():
    """Metres relative to ColonyRuin.ENTRANCE_AT. The long axis runs north-south."""
    m = FarmModel("colony_hab")
    rust, clay, sand = "#AA5954", "#D88564", "#E89B6C"
    axis = (0, 0, 1)

    # Buried pressure vessel with rolled end caps and faded hoop bands.
    def barrel(color, z, radius, depth):
        m.add("prop", color, superquadric((1.5, .25, z), (radius, depth, radius),
                                         .32, 1, rotation_to(axis), 12, 40))

    barrel("#F1D197", 0, 2.36, 3.22)
    for z in (-2.32, 2.32):
        barrel(rust, z, 2.38, .23)
        barrel(CORAL, z, 2.43, .15)
    barrel(INK, -.86, 2.39, .10)
    barrel(JADE, -.86, 2.44, .066)

    # Sunken airlock on the west face, opening onto the existing rover pad.
    for x, radius, depth, color in [(-.86, 1.31, .42, INK), (-1.1, 1.23, .24, CORAL),
                                    (-1.2, 1.02, .18, INK), (-1.38, .74, .06, "#704655")]:
        m.shell(color, (x, .3, 0), (radius, depth, radius), axis=(-1, 0, 0))
    m.shell("#FB9547", (-1.34, .3, 0), (.86, .07, .86), axis=(-1, 0, 0), lit=True)
    m.shell(GOLD, (-1.43, .68, 0), (.09, .06, .35), axis=(-1, 0, 0), lit=True)

    # Remains of the approach, sunk almost flush with the sand.
    for x, z, tilt in [(-1.79, 0, .07), (-2.32, -.11, -.07), (-2.86, .18, .045)]:
        m.shell("#B87B60", (x, 0, z), (.22, .11, .83), .33, .27, (0, 1, tilt))
        m.shell(GOLD, (x, .107, z), (.056, .019, .51), .35, .35, (0, 1, tilt))

    # The camera sees the opposite side. Give the south end a deep brass-rimmed light.
    for z, r, depth, color in [(3.12, 1.09, .16, rust), (3.23, 1., .11, GOLD),
                               (3.34, .82, .07, INK)]:
        m.shell(color, (1.65, 1.04, z), (r, depth, r), axis=axis)
    m.shell("#FA9144", (1.65, 1.04, 3.39), (.64, .085, .64), axis=axis, lit=True)
    for a in np.arange(8)*pi/4:
        m.shell(rust, (1.65+.91*sin(a), 1.04+.91*cos(a), 3.33), (.065,)*3, 1)
    m.rod(INK, (1.65, .4, 3.47), (1.65, 1.68, 3.47), .055)
    m.rod(INK, (1.02, 1.04, 3.47), (2.28, 1.04, 3.47), .055)

    # Roof details follow the curve of the hull. Jagged split under a riveted repair.
    def hull(a, z, r=2.36):
        return (1.5+r*sin(a), .25+r*cos(a), z)

    for path in [[(-.32, 1.35), (.04, 1.12), (.09, 1.32), (.36, .88), (.39, 1.1),
                  (.58, .74), (.81, .9), (.84, .66), (1.18, .93)],
                 [(.09, 1.32), (.16, 1.69), (.32, 1.9)]]:
        m.add("prop", INK, tube([hull(a, z) for a, z in path], .049, 8))
    normal = (sin(.56), cos(.56), 0)
    m.shell(rust, hull(.56, .82), (.55, .105, .68), .21, .23, normal)
    m.shell(CORAL, hull(.56, .82, 2.44), (.49, .064, .62), .23, .25, normal)
    for s in (-1, 1):
        for t in (-1, 1):
            m.shell(GOLD, hull(.56+s*.14, .82+t*.46, 2.53), (.08,)*3, 1)
    for z in (.62, .82, 1.02):
        m.rod(rust, hull(.46, z, 2.51), hull(.66, z, 2.51), .036)

    # Clouded side glass, a glint and a dusty sill.
    normal = (sin(1.03), cos(1.03), 0)
    for r, width, color in [(2.31, .70, INK), (2.4, .61, JADE), (2.48, .47, "#37546B")]:
        m.shell(color, hull(1.03, -1.59, r), (width, .105, width), .55, axis=normal)
    glint = [hull(.92, -1.61, 2.575), hull(.93, -1.45, 2.575), hull(.98, -1.34, 2.575)]
    m.add("prop", "#95D9CC", tube(glint, .052, 8))
    m.shell(clay, hull(1.2, -1.59, 2.52), (.088, .05, .32), .85, axis=normal)

    # Paint chips and run-off under the seals.
    for a, z, length, width in [(.71, 2.05, .23, .085), (.82, 1.89, .09, .05),
                                 (.93, 2.0, .17, .065), (.13, -.61, .18, .08),
                                 (.04, -.46, .07, .04), (1.15, -.64, .24, .09),
                                 (1.23, -.43, .11, .06), (.48, -1.71, .12, .065)]:
        m.shell(clay, hull(a, z, 2.345), (length, .036, width), .84, axis=(sin(a), cos(a), 0))

    # The mast buckled at the joint. Its unlit marker hangs over the far shoulder.
    m.shell(INK, (2.42, 2.41, -2.35), (.46, .35, .46))
    m.shell(GOLD, (2.42, 2.73, -2.35), (.36, .12, .36))
    elbow, tip = (2.29, 3.65, -2.32), (3.5, 3.24, -2.97)
    m.rod(INK, (2.42, 2.8, -2.35), elbow, .095)
    m.rod(INK, elbow, tip, .074)
    m.rod(GOLD, (3.11, 3.37, -2.76), (3.22, 3.34, -2.82), .097)
    m.shell(rust, elbow, (.15,)*3, 1)
    m.shell(CORAL, tip, (.24,)*3, 1)

    # Wind-packed sand. Steepen the crest against the wall and flatten the toes
    # where the banks meet the ground. Transform normals by the inverse slope.
    def drift(color, x, z, width, height, length):
        p, n, faces = superquadric((0, 0, 0), (width, 1, length), lat=14, lon=20)
        n[:, 1] /= height * (.1 + 2.7*p[:, 1]**2)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        p[:, 1] = height * (.1*p[:, 1] + .9*p[:, 1]**3)
        m.add("prop", color, (p + (x, -.14, z), n, faces))

    drift(sand, .48, 3.04, 1.35, 1.58, 1.48)
    drift(sand, 1.16, 3.35, 1.6, .63, 1.04)
    drift(clay, 2.81, 2.5, 1.55, .91, 1.24)
    drift(sand, 3.27, 1.86, 1.14, 1.49, 2.33)
    drift(sand, 3.54, .71, .83, .64, 2.17)
    drift(sand, 3.31, -2.6, 1.04, 1.19, 1.54)
    drift(clay, -1.26, -3.24, 1.13, 1.08, 1.19)
    drift(sand, -.61, -2.31, 1.47, .89, 1.71)
    drift(sand, -.47, 1.98, 1.37, .85, 1.56)
    for x, z, r in [(.1, 4.16, .19), (-.27, 4.01, .12), (2.4, 3.49, .21),
                    (2.71, 3.42, .14), (4.1, -.6, .23), (4.12, -1.05, .14)]:
        m.shell(clay, (x, .05, z), (r, r*.78, r*.9), .68, .76)
    return m


def pad():
    m = FarmModel("lab_quarter_pad")
    # Deck top at 2, with the taller fittings clear of all four antenna seats.
    m.disc(INK, .68, 12, 1.36, section=.26, profile=.26)
    m.disc(CORAL, 1.22, 11.91, 1.0, section=.26, profile=.2)
    m.disc(CREAM, 1.55, 11.23, .9, section=.25, profile=.18)
    for s in (-1, 1):
        for x, z in [(0, 11*s), (11*s, 0)]:
            m.shell(JADE, (x, 2, z), (1 if x else 4, 1, 1 if z else 4), .55, .5)
            for j in (-1, 1):
                m.shell(GOLD, (x or j*5.3, 2, z or j*5.3), (.59, .57, .59), .8)
    # The lab seal is a dotted orbit with a small gold nucleus.
    m.disc(JADE, 2, 4.6, .1)
    m.disc(WHITE, 2.06, 4, .08)
    m.disc(CORAL, 2.12, 1.42, .1)
    for a in (0, 2*pi/3, 4*pi/3):
        m.shell(GOLD, (4.27*cos(a), 2.14, 4.27*sin(a)), (.73, .12, .73))
    return m


def tower(kind, height, accent):
    m = FarmModel("lab_quarter_" + kind)
    m.disc(INK, .62, 5, 1.24, section=.32)
    m.disc(CORAL, 1.44, 4.65, 1.12, section=.34)
    m.disc(CREAM, 2, 4.18, .8, section=.34)
    if kind == "antenna":
        # Tapered open truss with alternating braces.
        for s in (-1, 1):
            for t in (-1, 1):
                m.rod(CREAM, (s*3, 2, t*3), (s, 28, t), .53)
            for i in range(4):
                r, u = 3 - i*.5, 2.5 - i*.5
                y = 2 + 6.5*i
                d = (-1)**i
                m.rod(JADE, (s*r, y, d*r), (s*u, y+6.5, -d*u), .35)
                m.rod(JADE, (d*r, y, s*r), (-d*u, y+6.5, s*u), .35)
        for y, r in [(8.5, 3.9), (21.5, 2.95), (28, 3.8)]:
            m.disc(CORAL, y, r, 1.3, section=.35)
        m.disc(INK, 30, 2.35, 3.7)
        m.disc(GOLD, 32, 2.8, 1.1)
    elif kind == "radar":
        m.disc(JADE, 6, 3.47, 8)
        m.disc(INK, 9.6, 5, 1.6)
        m.disc(accent, 10.6, 4.46, .86, lit=True)
        m.disc(WHITE, 12, 4.72, 10, profile=.87)
        m.disc(CORAL, 11.4, 4.88, .87)
    elif kind == "mast":
        m.disc(CREAM, 27, 1.05, 50)
        for y in (4, 13, 22, 31, 40, 49):
            m.disc(CORAL, y, 1.74, 1.6)
        for s in (-1, 1):
            for t in (-1, 1):
                m.rod(INK, (s*3.4, 2, t*3.4), (s*.67, 13, t*.67), .23)
            for i in range(3):
                y = 27 + i*8
                x, z = (s, 0) if i % 2 == 0 else (0, s)
                m.rod(INK, (0, y, 0), (3*x, y, 3*z), .54)
                m.shell(JADE, (3*x, y, 3*z), (1.34, 3.23, 1.34))
                m.shell(accent, (3*x, y+2, 3*z), (1.39, .43, 1.39), lit=True)
    else:
        m.shell(JADE, (0, 6, 0), (4.4, 4, 3.8), .38, .48)
        m.disc(CREAM, 10, 4.95, 1.8, section=.4)
        for s in (-1, 1):
            for x in (-2, 0, 2):
                m.shell(accent, (x, 7, s*3.7), (.49, .48, .42), .9, lit=True)
            x = 1.81*s
            m.rod(INK, (x, 10, 0), (x, 21, 0), .68)
            axis = (0, .32, s)
            m.shell(CORAL, (x, 21, s*1.5), (3.13, 1.6, 3.13), .91, axis=axis)
            m.shell(WHITE, (x, 21.36, s*2.65), (3.08, .69, 3.08), .68, axis=axis)
            m.rod(GOLD, (x, 21, s*2), (x, 22, s*4.38), .23)
            m.shell(accent, (x, 22, s*4.38), (.58,)*3, 1, lit=True)
        m.rod(GOLD, (-2, 15, 0), (2, 15, 0), .44)
    if kind != "relay":
        m.disc(INK, height-3, 1.57, 1.7)
        m.disc(accent, height-1.4, 1.57, 2.8, profile=.85, lit=True)
    else:
        for s in (-1, 1):
            m.shell(accent, (s*1.81, height-.7, s*1.4), (.7,)*3, 1, lit=True)
    return m


if __name__ == "__main__":
    entrance = tunnel()
    entrance.write_glb(OUT / "tunnel_mouth.glb")
    colony_hab().write_glb(OUT / "colony_hab.glb")
    deck = pad()
    deck.write_glb(OUT / "lab_quarter_pad.glb")
    for name, height, led in [("antenna", 36, "#38E1C6"), ("radar", 19, "#F5A623"),
                              ("mast", 54, "#C45CFF"), ("relay", 25, "#4CE07A")]:
        model = tower(name, height, led)
        lo, hi = model.bounds()
        np.testing.assert_allclose([lo, hi], [(-5, 0, -5), (5, height, 5)], atol=.001)
        model.write_glb(OUT / (model.name + ".glb"))
