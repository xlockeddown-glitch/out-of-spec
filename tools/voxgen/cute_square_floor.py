"""Market Square paving. One kit of interchangeable pieces in meters, Y up.

Each stone stays inside a square meter of the terrain mesh. The game bends it
over that square, tints the clay and chooses which joints have moss in them.
"""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import MeshModel, superquadric
from cute_nature import CREAM, HONEY, HONEY_LIGHT, ROCK, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT, SAND


def stone(model, name, depth):
    """A rolled lip, a gently crowned face and a buried skirt. No underside."""
    outline = []
    for k in range(4):
        angle = k*pi/2
        for step in range(4):
            a = angle + step*pi/6
            outline.append((.35*cos(angle+pi/4)*2**.5, (depth-.12)*sin(angle+pi/4)*2**.5, cos(a), sin(a)))
    points, normals, faces = [], [], []
    count = len(outline)
    for radius, y, tilt in [(.12, -.009, pi/2), (.119, .006, .78), (.087, .012, .12), (.054, .013, 0)]:
        for i, (x, z, dx, dz) in enumerate(outline):
            # Thumb marks in the edge. Keep the broad face smooth for the inlays.
            r = radius + .007*sin(2.4*i+.6)
            points.append((x+r*dx, y, z+r*dz))
            normals.append((dx*sin(tilt), cos(tilt), dz*sin(tilt)))
            a = len(points)-1
            b = a+1 if i+1 < count else a+1-count
            if a >= count:
                faces.extend([(a-count, b-count, b), (b, a, a-count)])
    top = len(points)
    points.append((0, .014, 0))
    normals.append((0, 1, 0))
    for i in range(count):
        faces.append((top, top-count+i, top-count+(i+1) % count))
    model.add(name, "#FFFFFF", (points, normals, faces))


def inlays(model):
    def oval(part, color, center, radii, turn=0., section=1., sides=10):
        c, s = cos(turn), sin(turn)
        rot = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
        model.add(part, color, superquadric(center, radii, .72, section, rot, 4, sides))

    # The same flower as on the way to the market, pressed into the clay.
    for k in range(6):
        a = tau*k/6+.2
        oval("flower", CREAM, (.19*cos(a), .014, .19*sin(a)), (.127, .004, .071), a)
    oval("flower", HONEY, (0, .016, 0), (.098, .004, .098))
    for side in (-1, 1):
        oval("flower", SAGE_DARK, (.29*side, .014, .29), (.103, .004, .047), -.72*side)

    # A salvaged brass collar with drain slots and a little amber lens.
    oval("drain", ROCK_SHADOW, (0, .012, 0), (.361, .004, .361), sides=20)
    oval("drain", ROCK, (0, .015, 0), (.316, .003, .316), sides=20)
    for side in (-1, 1):
        oval("drain", ROCK_SHADOW, (0, .017, .193*side), (.19, .003, .043), section=.48)
        oval("drain", SAND, (.244*side, .017, 0), (.035, .004, .035))
    oval("drain", HONEY, (0, .017, 0), (.161, .004, .112), section=.52)
    oval("emit_lens", HONEY_LIGHT, (0, .02, 0), (.122, .004, .079), section=.64)

    # Shallow cushions in the open corner between four stones.
    for x, z, r, color in [(.428, .431, .062, SAGE_DARK), (.369, .464, .032, SAGE),
                            (.451, .365, .039, SAGE_LIGHT), (.289, .477, .019, SAND)]:
        oval("moss", color, (x, .006, z), (r, .013, r*.86), sides=7)


def kit():
    model = MeshModel("cute_square_floor_market")
    stone(model, "stone", .47)
    stone(model, "brick", .222)
    inlays(model)
    return model


if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    paving = kit()
    paving.write_glb(out / (paving.name + ".glb"))
    print(paving.name, paving.bounds())
