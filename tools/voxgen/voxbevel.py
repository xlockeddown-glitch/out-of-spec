"""Convex-edge chamfers for voxel models, with flat faces and interpolated normals."""
from itertools import combinations, product

from voxlib import _FACES

_DIRECTIONS = [normal for normal, _ in _FACES]
_AXIS = {normal: next(i for i, value in enumerate(normal) if value) for normal in _DIRECTIONS}


def bevel_geometry(model, bevel: float) -> dict:
    bevel = min(max(bevel, 0.0), 0.49)
    geo = {}
    for p, (part, color) in model.voxels.items():
        neighbors = {n: model.voxels.get(tuple(p[i] + n[i] for i in range(3))) for n in _DIRECTIONS}
        exposed = {
            n for n, v in neighbors.items()
            if v is None or (v[0] != part and (v[0].startswith("emit_") or v[0] in model.glass_parts))
        }
        if not exposed:
            continue
        empty = {n for n, v in neighbors.items() if v is None}
        positions, normals, indices = geo.setdefault(part, {}).setdefault(color, ([], [], []))

        def point(face, corner):
            # Inset an edge only where a strip will fill it: the strip predicate needs both this
            # face and the in-plane neighbour truly empty. Faces drawn toward emit/glass stay flush.
            axis = _AXIS[face]
            return tuple(
                p[i] + model.offset[i] + corner[i]
                - (bevel * (2 * corner[i] - 1)
                   if i != axis and face in empty
                   and tuple((2 * corner[i] - 1) if j == i else 0 for j in range(3)) in empty
                   else 0.0)
                for i in range(3)
            )

        def polygon(vertices, vertex_normals):
            # glTF winds counter-clockwise viewed from outside.
            a, b, c = vertices[:3]
            u = [b[i] - a[i] for i in range(3)]
            v = [c[i] - a[i] for i in range(3)]
            cross = (u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0])
            outward = [sum(n[i] for n in vertex_normals) for i in range(3)]
            order = list(range(len(vertices)))
            if sum(cross[i] * outward[i] for i in range(3)) < 0:
                order.reverse()
            start = len(positions)
            positions.extend(vertices[i] for i in order)
            normals.extend(vertex_normals[i] for i in order)
            for i in range(1, len(order) - 1):
                indices.extend((start, start+i, start+i+1))

        for face, corners in _FACES:
            if face in exposed:
                polygon([point(face, c) for c in corners], [face]*4)

        for a, b in combinations(_DIRECTIONS, 2):
            if a not in empty or b not in empty or _AXIS[a] == _AXIS[b]:
                continue
            axis = 3 - _AXIS[a] - _AXIS[b]
            corner = [(a[i] + b[i] + 1)//2 for i in range(3)]
            corner[axis] = 0
            low = tuple(corner)
            corner[axis] = 1
            high = tuple(corner)
            polygon([point(a, low), point(a, high), point(b, high), point(b, low)], [a, a, b, b])

        for corner in product((0, 1), repeat=3):
            faces = [tuple((2*corner[i]-1) if j == i else 0 for j in range(3)) for i in range(3)]
            if all(face in empty for face in faces):
                polygon([point(face, corner) for face in faces], faces)
    return geo
