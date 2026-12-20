"""Landing Field machinery for cute_structures.Shell, in the original voxel grids."""
import struct

import numpy as np

from cute_mesh_glb import Y_TO_X, rotation_to, superquadric, tube
from voxlib import Model

INK, CREAM, CORAL, GOLD = "#43516B", "#FFE6B6", "#F57951", "#FFBD50"
SAGE, TEAL, MINT = "#A5C58B", "#399B9C", "#78DECB"
Z_AXIS = rotation_to((0, 0, 1))

# These two art library sheets only ship as voxlib exports. Restore their
# part names by colour, since MagicaVoxel stores just the palette indices.
SOURCE_LIGHTS = {
    "woodlands_generator": {"#00F0FF": "emit_terminal"},
    "city_farm_pumping_engine": {"#B86B1A": "emit_data_line", "#F5A623": "emit_gauge"},
}


def source_model(folder, name):
    data = (folder / f"{name}.vox").read_bytes()
    # Inverse of voxlib.Model.write_vox (one SIZE, XYZI and RGBA chunk).
    width, depth, _ = struct.unpack_from("<III", data, data.index(b"SIZE") + 12)
    start = data.index(b"XYZI") + 12
    count, = struct.unpack_from("<I", data, start)
    palette = data.index(b"RGBA", start + 4 + 4*count) + 12
    model = Model(name, (-width/2, 0, -depth/2))
    for x, z, y, index in struct.iter_unpack("<4B", data[start+4:start+4+4*count]):
        i = palette + 4*(index-1)
        color = "#" + data[i:i+3].hex().upper()
        model.put(SOURCE_LIGHTS[name].get(color, "prop"), width-1-x, y, z, color)
    return model


def _disc(s, color, center, radius, half_depth, axis=Z_AXIS, part=None):
    s.add(part or s.part, color, superquadric(center, (radius, half_depth, radius),
                                            .36, 1, axis, lat=10, lon=24))


def _bolt(s):
    # Orient the badge along the camera diagonal. Two tapered halves share
    # the narrow waist, with an overhang on each side of the zigzag.
    outline = np.array([(-.15, -2.69), (1.67, -2.69), (.32, -.48),
                        (1.93, -.48), (-1.38, 2.85), (-.28, .48), (-1.94, .48)])
    x, z = outline.T
    top = np.column_stack(((x+z)/np.sqrt(2), np.full(len(x), 9.65), (z-x)/np.sqrt(2)))
    top += (6.1, 0, 5.5)
    faces = [(0, 1, 2), (0, 2, 6), (6, 2, 5), (2, 3, 5), (5, 3, 4)]
    s.add(s.part, GOLD, (top, np.tile((0, 1, 0), (len(top), 1)), faces))
    for a, b in zip(top, np.roll(top, -1, axis=0)):
        down = np.array([0, -.25, 0])
        normal = np.cross(b-a, down)
        normal /= np.linalg.norm(normal)
        s.add(s.part, GOLD, ([a, b, b+down, a+down], np.tile(normal, (4, 1)),
                             [(0, 1, 2), (0, 2, 3)]))


def _generator(s):
    # Two continuous tubular crash bars double as handles above the fuel tank.
    s.body(INK, (7.5, .85, 5.5), (7.5, .85, 5.5))
    s.body(CORAL, (7.5, 4.45, 5.5), (6.55, 3.48, 4.38), .48, .48)
    s.body(CREAM, (7.5, 7.85, 5.5), (6.48, 1.44, 4.4), .62, .52)
    for x in (1.18, 13.82):
        s.pipe(INK, .55, [(x, 1, 1.3), (x, 9, 1.3), (x, 10, 1.75),
                           (x, 10.45, 2.8), (x, 10.45, 8.2), (x, 10, 9.25),
                           (x, 9, 9.7), (x, 1, 9.7)])
        s.pipe(GOLD, .72, [(x, 10.28, 4), (x, 10.28, 7)])
    # High-contrast lightning mark facing the overhead camera.
    s.body(INK, (6.1, 9.23, 5.5), (3.33, .25, 3.18), .5, .7)
    _bolt(s)
    s.drum(INK, 11, 5.5, 9, 9.68, 1.32)
    s.drum(CORAL, 11, 5.5, 9.55, 10.14, 1.08)
    for side in (-1, 1):
        # Recoil grille, terminal panel and paired sockets.
        def z(distance):
            return 5.5 + side*distance

        _disc(s, CREAM, (4.9, 4.45, z(4.23)), 2.62, .46)
        _disc(s, INK, (4.9, 4.45, z(4.62)), 2.18, .32)
        for dy in (-1.1, 0, 1.1):
            span = 1.65 if dy == 0 else 1.3
            s.pipe(SAGE, .23, [(4.9-span, 4.45+dy, z(4.94)),
                                (4.9+span, 4.45+dy, z(4.94))])
        s.body(INK, (10.03, 4.51, z(4.24)), (2.26, 2.33, .48))
        s.body(MINT, (10.03, 5.5, z(4.74)), (1.55, .52, .15), part="emit_terminal")
        for x in (9.1, 11):
            _disc(s, GOLD, (x, 3.65, z(4.76)), .74, .2)
            _disc(s, INK, (x, 3.65, z(4.95)), .43, .14)


def _pump(s):
    s.body(INK, (8, .63, 4), (8, .63, 4))
    s.body(SAGE, (8, 1.17, 4), (7.78, .33, 3.84))
    # Open flywheel on a transverse shaft. Build the hoop flat and turn it
    # upright so tube's reference vector stays perpendicular to the path.
    hub = np.array((4.56, 5.8, 4))
    circle = [(3.55*np.cos(t), 0, 3.55*np.sin(t)) for t in np.linspace(0, 2*np.pi, 49)]
    for p, n, faces in tube(circle, .65):
        s.add(s.part, CORAL, (p @ Z_AXIS.T + hub, n @ Z_AXIS.T, faces))
    for angle in np.arange(3)*np.pi/3 + .22:
        arm = 3.34*np.array([np.cos(angle), np.sin(angle), 0])
        s.pipe(GOLD, .34, [hub-arm, hub+arm])
    _disc(s, INK, hub, .88, 2.68)
    for side in (-1, 1):
        z = 4 + side*1.53
        s.body(TEAL, (4.56, 3.62, z), (.89, 2.38, .5))
        _disc(s, CREAM, (4.56, 5.8, z), 1.02, .55)
        # Crank throw, connecting rod and sliding piston on each side.
        z = 4 + side*2.58
        s.pipe(CORAL, .59, [(4.56, 5.8, z), (5.65, 4.46, z)])
        s.pipe(CREAM, .36, [(5.65, 4.46, z), (9.36, 5.8, z)])
        s.pipe(INK, .39, [(9.36, 5.8, z), (12, 5.8, z)])
        for x, y in ((5.65, 4.46), (9.36, 5.8)):
            _disc(s, GOLD, (x, y, z), .61, .55)
            _disc(s, INK, (x, y, z+side*.54), .27, .11)
        _disc(s, TEAL, (13.34, 5.8, z), 1.29, 2.23, Y_TO_X)
        for x in (11.38, 15.26):
            _disc(s, CREAM, (x, 5.8, z), 1.41, .38, Y_TO_X)
        s.body(CORAL, (13.32, 3.1, z), (1.65, 1.76, .92))
    # Bent return pipe and a raised pressure dial on the manifold.
    s.pipe(TEAL, .69, [(13.4, 5.8, 1.42), (13.4, 7.8, 1.42), (13.4, 8.37, 2.1),
                       (13.4, 8.37, 5.9), (13.4, 7.8, 6.58), (13.4, 5.8, 6.58)])
    s.body(INK, (12.68, 4.15, 4), (1.48, 2.89, 1.68))
    s.body(GOLD, (11.21, 4.24, 4), (.18, .36, 1.5), part="emit_data_line")
    s.drum(INK, 11.5, 4, 6.56, 8.54, 1.65)
    s.body(GOLD, (11.5, 8.52, 4), (1.32, .18, 1.32), .4, 1, "emit_gauge")
    s.pipe(INK, .18, [(11.34, 8.73, 4.23), (12.13, 8.73, 3.25)])


def _cistern(s):
    s.part = "rock"
    s.drum(INK, 5, 5, 0, 1.13, 4.76)
    s.drum(TEAL, 5, 5, .54, 6.28, 4.81, .52)
    for y in (1.28, 5.69):
        s.ring(CREAM, 5, y, 5, 4.51, .49)
    # Open rolled lip, recessed water and a ripple under the downturned spout.
    s.drum(INK, 5, 5, 5.6, 6.48, 4.45)
    s.drum(MINT, 5, 5, 6.27, 6.55, 4.13)
    s.ring(CREAM, 5, 6.53, 5, 4.39, .43)
    s.ring("#C1F5DF", 5, 6.56, 5, 1.32, .115)
    spout = [(1.25, 0, -5.68), (1.25, 0, -7), (1.83, 0, -7.54), (3, 0, -7.54),
             (4.47, 0, -7.54), (5, 0, -7.18), (5, 0, -6.99)]
    for p, n, faces in tube(spout, .46):
        s.add(s.part, INK, (p @ Z_AXIS.T + (0, 0, 5), n @ Z_AXIS.T, faces))
    s.drum(GOLD, 5, 5, 6.87, 7.31, .61)
    for side in (-1, 1):
        z = 5 + side*4.55
        s.body(INK, (5, 3.48, z), (1.09, 1.85, .28))
        s.body(CREAM, (5, 3.48, z+side*.25), (.62, 1.49, .14))
        s.body(MINT, (5, 3.04, z+side*.34), (.5, .94, .11))
    s.drum(INK, 9.1, 5, 5.75, 7.46, .46)
    s.ring(CORAL, 9.1, 7.5, 5, .68, .22)
    s.pipe(CORAL, .19, [(9.1, 7.5, 4.35), (9.1, 7.5, 5.65)])


SCULPTS = {
    "woodlands_generator": _generator,
    "city_farm_pumping_engine": _pump,
    "sub_sump_cistern": _cistern,
}
