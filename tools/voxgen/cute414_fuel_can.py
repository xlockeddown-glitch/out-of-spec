"""Carryable jerrycan. Run python tools/voxgen/cute414_fuel_can.py.

The slot supplies the scale (0.05 m per unit). Keep the base at the origin.
"""
import json
from itertools import groupby
from math import cos, pi, sin
from pathlib import Path
import struct

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, superquadric

RED, RIM, CORAL = "#D94D39", "#A4362D", "#EE694B"
BRASS, CREAM = "#BC8048", "#FFE1AA"
CAP, GRIP = "#38343A", "#5D5150"
UP = np.array([0, 1, 0])


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def shell(model, part, colors, points, normals, ends=None):
    """Join closed profiles. Each band can have its own paint colour."""
    p, n = np.array(points), unit(np.array(normals))
    assert len(colors) == len(p)-1
    count = p.shape[1]
    i = np.arange(count)
    j = (i+1) % count
    faces = np.vstack([np.c_[i, j, i+count], np.c_[j, j+count, i+count]])
    # Share the rings between adjacent bands of the same colour.
    start = 0
    for color, bands in groupby(colors):
        length = len(list(bands))
        rows = slice(start, start+length+1)
        idx = np.vstack([faces+k*count for k in range(length)])
        model.add(part, color, (p[rows].reshape(-1, 3), n[rows].reshape(-1, 3), idx))
        start += length
    if ends is not None:
        for k, normal in zip((0, -1), ends):
            model.add(part, colors[k], (p[k], np.tile(normal, (count, 1)),
                                        np.c_[i[1:-1]*0, i[1:-1], i[2:]]))


def tank(m):
    # Half-width, depth and corner radius change around the rolled foot and shoulder.
    # Last angle is the outward normal's elevation at the rim of each band.
    profile = [
        (0, 3.60, 1.60, .54, -90), (.065, 3.82, 1.82, .76, -47),
        (.225, 3.97, 1.97, .91, -20), (.38, 4, 2, .94, 0),
        (.51, 3.96, 1.96, .90, 32), (.61, 3.84, 1.84, .78, 51),
        (.68, 3.79, 1.79, .73, 0), (6.11, 3.79, 1.79, .73, 0),
        (6.37, 3.74, 1.74, .74, 21), (6.64, 3.58, 1.58, .72, 43),
        (6.84, 3.31, 1.31, .63, 67), (6.93, 2.93, .93, .48, 90)]
    a = np.concatenate([np.linspace(k*pi/2, (k+1)*pi/2, 6) for k in range(4)])
    dx, dz = np.cos(a), np.sin(a)
    sx = np.repeat([1, -1, -1, 1], 6)
    sz = np.repeat([1, 1, -1, -1], 6)
    p, n = [], []
    for y, w, d, r, angle in profile:
        t = angle*pi/180
        p.append(np.c_[sx*(w-r)+r*dx, a*0+y, sz*(d-r)+r*dz])
        n.append(np.c_[cos(t)*dx, a*0+sin(t), cos(t)*dz])
    shell(m, "tank", [RIM]*5+[RED]*6, p, n, (-UP, UP))

    for side in (-1, 1):
        pressing(m, side)
    m.add("tank", CREAM, superquadric((0, 5.748, 1.79), (1.015, .083, .438),
                                      .68, .38, rotation_to((0, 0, 1)), 6, 16))


def pressing(m, side):
    # A single continuous pressed X, with rolled edges and a flat crown.
    # Build one arm, then rotate it around the centre of the pressing.
    arm = np.array([(0, .65), (.26, .71), (1.84, 2.27), (2.04, 2.36),
                    (2.24, 2.29), (2.33, 2.10), (2.25, 1.88), (.71, .26)])
    turn = np.array([[0, -1], [1, 0]])
    xy = np.vstack([arm @ np.linalg.matrix_power(turn, k) for k in range(4)])
    outward = unit((np.roll(xy, 1, 0)-np.roll(xy, -1, 0)) @ turn)
    p, n = [], []
    for inset, depth, tilt in [(-.095, 1.77, 0), (0, 1.833, .84),
                               (.10, 1.946, .64), (.23, 1.989, 0)]:
        edge = (xy-outward*inset)*[1.14, 1]+[0, 3.496]
        p.append(np.c_[edge, np.full(len(edge), depth*side)])
        n.append(np.c_[outward*tilt, np.full(len(edge), side*(1-tilt**2)**.5)])
    shell(m, "tank", [RED, CORAL, CORAL], p, n)
    i = np.arange(len(xy))
    m.add("tank", CORAL, (np.vstack([p[-1], [0, 3.496, side*1.989]]),
                          np.tile([0, 0, side], (len(i)+1, 1)),
                          np.c_[i, (i+1) % len(i), i*0+len(i)]))


def handle(m):
    # Sweep a rounded rectangular grip round two quarter-circle bends.
    path = [(-1.45, 6.58, 0, .589), (-1.45, 7.19, 0, .53)]
    for t in np.linspace(0, pi/2, 6):
        path.append((-.64-.81*cos(t), 8.62+.81*sin(t), t, .485))
    path.extend([(-.604, 9.43, pi/2, .543), (-.518, 9.43, pi/2, .57)])
    path += [(.94-x, y, pi-t, r) for x, y, t, r in path[::-1]]
    a = np.arange(16)*pi/8
    u, v = np.cos(a), np.sin(a)
    off = np.sign(u)*abs(u)**.72
    z = np.sign(v)*abs(v)**.72
    p, n = [], []
    for x, y, t, r in path:
        radial = np.array([-cos(t), sin(t), 0])
        p.append([x, y, 0]+r*off[:, None]*radial+np.c_[0*v, 0*v, (r+.132)*z])
        n.append((np.sign(u)*abs(u)**1.28)[:, None]*radial/r
                 +np.c_[0*v, 0*v, np.sign(v)*abs(v)**1.28/(r+.132)])
    shell(m, "handle", [RED]*7+[CORAL]*5+[RED]*7, p, n, (-UP, -UP))
    for x in (-1.45, 2.39):
        m.add("handle", RIM, superquadric((x, 6.895, 0), (.742, .249, .85), .71, .68,
                                          lat=6, lon=16))


def cap(m):
    # Brass spout and knurled charcoal screw cap, angled out from the shoulder.
    rot = rotation_to((-.28, 1, 0))
    pivot = np.array([-2.74, 6.758, 0])
    a = np.arange(24)*pi/12
    radial = np.c_[np.cos(a), a*0, np.sin(a)]
    profile = [(.773, -.57), (.773, .145), (.731, .264), (.617, .314),
               (.617, .776), (.794, .804), (.84, .876), (.84, 1.32),
               (.8, 1.413), (.697, 1.46), (.578, 1.46), (.527, 1.394), (.453, 1.383)]
    p = [(r*radial+y*UP) @ rot.T+pivot for r, y in profile]
    n = [(dy*radial-dr*UP) @ rot.T for dr, dy in np.gradient(profile, axis=0)]
    n[-1] = np.tile(rot @ UP, (len(a), 1))
    shell(m, "cap", [RIM]*3+[BRASS]+[CAP]*7+[GRIP], p, n, (-rot @ UP, rot @ UP))
    m.add("cap", BRASS, superquadric(pivot+rot @ (.539*UP), (.705, .101, .705),
                                     .68, 1, rot, 4, 20))
    for direction in radial[::2]:
        center = pivot+rot @ (.831*direction+1.103*UP)
        frame = rot @ np.column_stack([np.cross(UP, direction), UP, direction])
        m.add("cap", GRIP, superquadric(center, (.112, .248, .069), .69, .65, frame, 4, 8))


def write(m, path):
    """Put the tank mesh on the root so only cap and handle are children."""
    m.write_glb(path)
    data = path.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+length])
    root, cap_node, handle_node, body = doc["nodes"]
    assert [n["name"] for n in doc["nodes"]] == ["fuel_can", "cap", "handle", "tank"]
    root.update(mesh=body["mesh"], children=[1, 2])
    doc["nodes"] = [root, cap_node, handle_node]
    doc["meshes"][body["mesh"]]["name"] = "fuel_can"
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" "*(-len(js) % 4)
    path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, len(data)+len(js)-length, len(js), 0x4E4F534A)
                     +js+data[20+length:])
    tris = sum(doc["accessors"][p["indices"]]["count"]//3
               for mesh in doc["meshes"] for p in mesh["primitives"])
    size = path.stat().st_size
    print(f"fuel_can: {tris:,} triangles, {size:,} bytes, bounds {m.bounds()}")
    assert tris <= 4000 and size <= 200_000
    assert np.allclose(m.bounds(), [[-4, 0, -2], [4, 10, 2]])


def main():
    m = MeshModel("fuel_can")
    m.roughness = .75
    tank(m)
    handle(m)
    cap(m)
    write(m, Path(__file__).resolve().parents[2]/"assets/voxels_cute/fuel_can.glb")


if __name__ == "__main__":
    main()
