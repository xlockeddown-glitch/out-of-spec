"""Geometry checks for the optional bevelled GLB writer."""
import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

from voxbevel import bevel_geometry
from voxlib import Model


def cube(x=0):
    model = Model("cube")
    model.box("body", 0, x, 0, 0, 0, 0, "#ABCDEF")
    return model


def geometry(model):
    positions, normals, indices = bevel_geometry(model, 0.12)["body"]["#ABCDEF"]
    return np.array(positions), np.array(normals), np.array(indices).reshape(-1, 3)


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
    print("voxbevel tests passed")


if __name__ == "__main__":
    main()
