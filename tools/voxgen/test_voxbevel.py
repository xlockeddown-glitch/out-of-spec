"""Geometry checks for the optional bevelled GLB writer."""
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

import build_models as bm
import cute_tractor
from voxbevel import bevel_geometry
from voxlib import Model


def cube(x=0):
    model = Model("cube")
    model.box("body", 0, x, 0, 0, 0, 0, "#ABCDEF")
    return model


def geometry(model):
    positions, normals, indices = bevel_geometry(model, 0.12)["body"]["#ABCDEF"]
    return np.array(positions), np.array(normals), np.array(indices).reshape(-1, 3)


def open_inset_edges(model, bevel=0.12):
    """Edges of flat face quads that are pulled in from the voxel boundary but have no strip."""
    open_edges = []
    for colors in bevel_geometry(model, bevel).values():
        for positions, normals, indices in colors.values():
            key = [tuple(round(c, 6) for c in v) for v in positions]
            tris = [tuple(indices[k:k+3]) for k in range(0, len(indices), 3)]
            polygons, t = [], 0
            while t < len(tris):
                s = tris[t][0]
                if t + 1 < len(tris) and tris[t+1] == (s, s+2, s+3):
                    polygons.append(list(range(s, s+4)))
                    t += 2
                else:
                    polygons.append(list(range(s, s+3)))
                    t += 1
            chamfer_edges = set()
            for poly in polygons:
                if len({tuple(normals[v]) for v in poly}) > 1:
                    for a, b in zip(poly, poly[1:] + poly[:1]):
                        chamfer_edges.add(frozenset((key[a], key[b])))
            for poly in polygons:
                if len(poly) != 4 or len({tuple(normals[v]) for v in poly}) != 1:
                    continue
                for a, b in zip(poly, poly[1:] + poly[:1]):
                    pa, pb = np.array(positions[a]), np.array(positions[b])
                    fixed = [i for i in range(3) if np.isclose(pa[i], pb[i]) and normals[a][i] == 0]
                    inset = any(abs(pa[i] - model.offset[i] - round(pa[i] - model.offset[i])) > 1e-6
                                for i in fixed)
                    if inset and frozenset((key[a], key[b])) not in chamfer_edges:
                        open_edges.append((positions[a], positions[b]))
    return open_edges


def main():
    model = Model("cube")
    model.box("body", 0, 2, 0, 2, 0, 2, "#ABCDEF")
    with TemporaryDirectory() as directory:
        path = Path(directory) / "cube.glb"
        model.write_glb(path, bevel=0)
        # Captured from the unmodified writer for this exact model.
        assert hashlib.sha256(path.read_bytes()).hexdigest() == "c58468fbdd4d8f83ac38b7d4dcaeb909e7b4aa5fc694d67b47b66de08a6f296b"
        original = path.read_bytes()
        model.write_glb(path)
        assert path.read_bytes() == original
        model.write_glb(path, bevel=0.12)
        assert path.read_bytes() != original

    p, n, i = geometry(model)
    assert np.isfinite(p).all() and np.isfinite(n).all()
    assert np.allclose(np.linalg.norm(n, axis=1), 1.0)
    assert len(p) > 6 * 9 * 4
    triangles = p[i]
    cross = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    assert (np.sum(cross * n[i].mean(axis=1), axis=1) > 0).all()

    p, n, i = geometry(cube())
    assert len(p) == 6*4 + 12*4 + 8*3
    assert len(i) == 6*2 + 12*2 + 8

    p, n, i = geometry(cube(1))
    # Both top faces reach x=1 with identical edge endpoints and flat normals.
    top = p[np.all(n == (0, 1, 0), axis=1) & np.isclose(p[:, 1], 1)]
    seam = top[np.isclose(top[:, 0], 1)]
    unique, counts = np.unique(seam, axis=0, return_counts=True)
    assert len(unique) == 2 and np.all(counts >= 2)
    assert np.allclose(sorted(unique[:, 2]), [0.12, 0.88])
    assert not np.any(np.isclose(p[:, 0], 1) & (np.abs(n[:, 0]) > 0.5))

    # Opaque voxel against an emit_ voxel and against a glass voxel: every inset face edge
    # must meet a chamfer strip; faces drawn toward the drawn-through neighbour stay flush.
    for neighbour_part, glass in (("emit_lamp", False), ("window", True)):
        model = Model("pair")
        model.box("body", 0, 0, 0, 0, 0, 0, "#ABCDEF")
        model.box(neighbour_part, 0, 0, 1, 1, 0, 0, "#FFEE88")
        model.box(neighbour_part, 1, 1, 0, 0, 0, 0, "#FFEE88")
        if glass:
            model.glass_parts.add(neighbour_part)
        assert open_inset_edges(model) == [], neighbour_part
        p, n, i = geometry(model)
        top = p[np.all(n == (0, 1, 0), axis=1)]
        assert len(top) == 4 and np.allclose(sorted(set(top[:, 0])), [0, 1]), neighbour_part
    assert open_inset_edges(cube()) == []
    for wide in (False, True):
        original = bm.tractor(wide)
        cute = cute_tractor.tractor(wide)
        assert cute.offset == original.offset
        lo, hi = cute.bounds()
        # Same pivot: wheels on the ground, centred on x like the voxel model.
        assert abs(lo[1]) < 1e-6 and abs(lo[0] + hi[0]) < 1e-6, (lo, hi)
        ratio = (hi - lo) / (np.ptp(list(original.voxels), axis=0) + 1)
        assert np.all((ratio >= 0.85) & (ratio <= 1.15)), ratio
        # Parts the game finds by name.
        for part in ("emit_headlights", "emit_beacon", "wheels", "body"):
            assert part in cute.parts, part
        assert ("emit_roof_lights" in cute.parts) == wide
        for part, colors in cute.parts.items():
            for color in colors:
                p, n, i = cute.merged(part, color)
                assert np.isfinite(p).all() and np.allclose(np.linalg.norm(n, axis=1), 1.0), part
                t = p[i]
                face = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
                assert (np.sum(face * n[i].sum(axis=1), axis=1) > 0).all(), part
        with TemporaryDirectory() as directory:
            path = Path(directory) / "rover.glb"
            cute.write_glb(path)
            data = path.read_bytes()
            assert data[:4] == b"glTF" and int.from_bytes(data[8:12], "little") == len(data)
            size = int.from_bytes(data[12:16], "little")
            gltf = json.loads(data[20:20 + size])
            names = {node["name"] for node in gltf["nodes"]}
            assert {"emit_headlights", "emit_beacon", "wheels"} <= names
            # Every emit_* node (headlights, beacon, the wide model's roof lights) glows
            # on each of its own primitives; no other node does.
            emit_nodes = [node for node in gltf["nodes"] if node["name"].startswith("emit_")]
            assert {node["name"] for node in emit_nodes} == {p for p in cute.parts if p.startswith("emit_")}
            for node in gltf["nodes"]:
                if "mesh" not in node:
                    continue
                for prim in gltf["meshes"][node["mesh"]]["primitives"]:
                    mat = gltf["materials"][prim["material"]]
                    glows = node["name"].startswith("emit_")
                    assert ("emissiveFactor" in mat) == glows, (node["name"], mat["name"])
                    assert mat["name"].startswith("emit_") == glows, (node["name"], mat["name"])
            # Smooth but cheap: round 4 reached ~33k triangles.
            triangles = sum(gltf["accessors"][prim["indices"]]["count"] // 3
                            for mesh in gltf["meshes"] for prim in mesh["primitives"])
            assert triangles <= 12000, triangles
    print("voxbevel tests passed")


if __name__ == "__main__":
    main()
