"""Market Square paving. One kit of interchangeable pieces in meters, Y up.

Each stone stays inside a square meter of the terrain mesh. The game bends it
over that square, tints the clay and chooses which joints have moss in them.
"""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import MeshModel, superquadric
from cute_nature import CREAM, HONEY, HONEY_LIGHT, ROCK, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT, SAND

# The ground's own orange in the sun, so a drift looks like the land coming back.
DRIFT = "#D98E62"


def stone(model, name, width, depth, steps=4):
    """A wide, soft bevel over a gently crowned face, and a buried skirt. No underside.

    The normals lean out further than the face does: at the size of the game's
    picture that is what makes two centimeters of clay look round.
    """
    outline = []
    for k in range(4):
        angle = k*pi/2
        for step in range(steps):
            a = angle + step*pi/2/(steps-1)
            outline.append(((width-.12)*sign(cos(angle+pi/4)), (depth-.12)*sign(sin(angle+pi/4)), cos(a), sin(a)))
    points, normals, faces = [], [], []
    count = len(outline)
    for radius, y, tilt in [(.12, -.009, pi/2), (.117, .009, 1.0), (.086, .016, .62), (.036, .0195, .2)]:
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
    points.append((0, .0205, 0))
    normals.append((0, 1, 0))
    for i in range(count):
        faces.append((top, top-count+i, top-count+(i+1) % count))
    model.add(name, "#FFFFFF", (points, normals, faces))


def sign(value):
    return 1 if value > 0 else -1


def bed(model, name, half):
    """Packed sand under and between the stones, a few millimeters over the ground."""
    points, normals, faces = [(0, .005, 0)], [(0, 1, 0)], []
    for k in range(4):
        angle = k*pi/2
        for step in range(3):
            a = angle + step*pi/4
            r = .07
            points.append(((half-r)*sign(cos(angle+pi/4))+r*cos(a), .005, (half-r)*sign(sin(angle+pi/4))+r*sin(a)))
            normals.append((0, 1, 0))
    for i in range(12):
        faces.append((0, 1+i, 1+(i+1) % 12))
    model.add(name, "#FFFFFF", (points, normals, faces))


def inlays(model):
    def oval(part, color, center, radii, turn=0., section=1., sides=10):
        c, s = cos(turn), sin(turn)
        rot = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
        model.add(part, color, superquadric(center, radii, .72, section, rot, 4, sides))

    # The same flower as on the way to the market, pressed into the clay.
    for k in range(6):
        a = tau*k/6+.2
        oval("flower", CREAM, (.19*cos(a), .0205, .19*sin(a)), (.127, .003, .071), a)
    oval("flower", HONEY, (0, .0215, 0), (.098, .003, .098))
    for side in (-1, 1):
        oval("flower", SAGE_DARK, (.29*side, .0205, .29), (.103, .003, .047), -.72*side)

    # A salvaged brass collar with drain slots and a little amber lens.
    oval("drain", ROCK_SHADOW, (0, .0185, 0), (.361, .003, .361), sides=20)
    oval("drain", ROCK, (0, .0205, 0), (.316, .003, .316), sides=20)
    for side in (-1, 1):
        oval("drain", ROCK_SHADOW, (0, .0215, .193*side), (.19, .003, .043), section=.48)
        oval("drain", SAND, (.244*side, .0215, 0), (.035, .003, .035))
    oval("drain", HONEY, (0, .0215, 0), (.161, .003, .112), section=.52)
    oval("emit_lens", HONEY_LIGHT, (0, .0225, 0), (.122, .002, .079), section=.64)

    # Cushions in the joints: one long seam, a corner, and a few flowers on it.
    for x, z, rx, rz, color in [(.47, .12, .045, .2, SAGE), (.465, .36, .05, .13, SAGE_DARK), (.4, .465, .14, .045, SAGE),
                                (.2, .47, .1, .035, SAGE_LIGHT), (.475, -.14, .03, .1, SAGE_LIGHT)]:
        # Stay inside the stone's own square meter, or a hole next door shows a sliver.
        rx, rz = min(rx, .4995-x), min(rz, .4995-z)
        oval("moss", color, (x, .01, z), (rx, .013, rz), sides=8)
    for x, z in [(.44, .42), (.46, .2)]:
        oval("moss", CREAM, (x, .0215, z), (.024, .003, .024), sides=6)
    for x, z, rx, rz, color in [(.215, .05, .035, .12, SAGE), (.19, .2, .06, .05, SAGE_DARK), (.05, .215, .1, .035, SAGE_LIGHT)]:
        oval("moss_small", color, (x, .01, z), (rx, .013, rz), sides=7)


def verge(model):
    """Where the paving ends: plump moss and blown sand over the lip at +Z.

    The game turns them to the open side of the last stones. They stay inside
    the stone's own square too, so they leave with it.
    """
    def dome(part, color, x, z, rx, ry, rz):
        rx, rz = min(rx, .4995-abs(x)), min(rz, .4995-z)
        points, normals, faces = superquadric((x, 0, z), (rx, ry, rz), 1, 1, None, 8, 12)
        points[:, 1] = np.maximum(points[:, 1], -.009)
        faces = [f for f in faces if max(points[i][1] for i in f) > -.009]
        model.add(part, color, (points, normals, faces))

    for x, z, rx, ry, rz, color in [(-.29, .32, .209, .1, .179, SAGE), (-.04, .29, .2, .14, .2, SAGE_LIGHT),
                                    (.2, .33, .17, .1, .169, SAGE), (.37, .36, .129, .065, .139, SAGE_DARK)]:
        dome("tuft", color, x, z, rx, ry, rz)
    for x, y, z in [(-.09, .135, .33), (.02, .137, .27), (-.31, .098, .34), (.22, .097, .36)]:
        model.add("tuft", CREAM, superquadric((x, y, z), (.036, .012, .036), 1, 1, None, 6, 8))
    for x, z, rx, ry, rz, color in [(-.1, .14, .14, .075, .109, SAGE), (.09, .135, .145, .095, .114, SAGE_LIGHT)]:
        dome("tuft_small", color, x, z, rx, ry, rz)
    for x, z, rx, ry, rz in [(-.16, .3, .339, .06, .199), (.23, .34, .269, .045, .159)]:
        dome("drift", DRIFT, x, z, rx, ry, rz)
    dome("drift_small", DRIFT, 0, .14, .24, .048, .109)


def kit():
    model = MeshModel("cute_square_floor_market")
    stone(model, "stone", .47, .47)
    stone(model, "brick", .47, .222)
    stone(model, "cobble", .228, .228, 3)
    bed(model, "bed", .4995)
    bed(model, "bed_small", .2495)
    inlays(model)
    verge(model)
    return model


if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    paving = kit()
    paving.write_glb(out / (paving.name + ".glb"))
    print(paving.name, paving.bounds())
