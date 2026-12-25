"""Check the actual coffee GLBs, welding coincident paint and normal seams per node."""
from collections import Counter
import hashlib
import json
from pathlib import Path
import struct
import numpy as np

from build_coffee import NECK, SHOULDER


CONTRACTS = json.loads((Path(__file__).resolve().parent / "model_contracts.json").read_text(encoding="utf-8"))
MODELS = {
    name: (tuple(CONTRACTS[name]["min"]), tuple(CONTRACTS[name]["max"]), list(CONTRACTS[name]["parts"]))
    for name in ("coffee_truck", "coffee_wheel", "coffee_vendor", "coffee_cup", "coffee_stop")
}
# A -90 degree Y rotation takes the vendor's -Z to the serving side (+X).
HATCH_ROTATION = np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]])
HATCH_FEET = np.array([5.5, 8, 4.5])


def read(path):
    data = path.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+length])

    def array(index):
        a = doc["accessors"][index]
        v = doc["bufferViews"][a["bufferView"]]
        return np.frombuffer(data, "<f4" if a["type"] == "VEC3" else "<u4",
                             a["count"] * (3 if a["type"] == "VEC3" else 1),
                             28+length+v["byteOffset"]).reshape(-1, 3)

    contract = CONTRACTS[path.stem]
    assert doc["nodes"][0]["name"] == contract["root"] == path.stem
    assert doc["nodes"][0]["children"] == list(range(1, len(doc["nodes"])))
    assert [n["name"] for n in doc["nodes"][1:]] == MODELS[path.stem][2]
    for node in doc["nodes"]:
        assert not {"matrix", "scale", "rotation", "translation"}.intersection(node)
    for node in doc["nodes"][1:]:
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            idx = array(prim["indices"])
            p, n = (array(prim["attributes"][k]) for k in ("POSITION", "NORMAL"))
            mat = doc["materials"][prim["material"]]
            yield node["name"], p[idx], n[idx], mat


def check(path):
    nodes = {}
    board = []
    for name, tri, normals, mat in read(path):
        assert name.startswith("emit_") == ("emissiveFactor" in mat)
        assert (name == "glass") == (mat.get("alphaMode") == "BLEND")
        assert np.allclose(np.linalg.norm(normals, axis=2), 1, atol=1e-5)
        nodes.setdefault(name, []).append(tri)
        if path.stem == "coffee_stop" and name == "body" and mat["name"] == "FFF5DA":
            board.append(tri)
    low, high, parts = MODELS[path.stem]
    assert list(nodes) == parts
    for name, chunks in nodes.items():
        t = np.vstack(chunks).astype(float)
        vertices, ids = np.unique(t.reshape(-1, 3), axis=0, return_inverse=True)
        faces = ids.reshape(-1, 3)
        edges = Counter((int(a), int(b)) for row in faces for a, b in zip(row, row[[1, 2, 0]]))
        bad = [(vertices[a], vertices[b], n, edges[b, a]) for (a, b), n in edges.items()
               if n != 1 or edges[b, a] != 1 or a == b]
        assert not bad, (name, len(bad), bad[:5])
        a, b, c = t.transpose(1, 0, 2)
        cross = np.cross(b-a, c-a)
        assert np.all(np.linalg.norm(cross, axis=1) > 1e-9)
        assert (a*cross).sum() > 0
        x, y, z = vertices.T
        if path.stem == "coffee_vendor":
            placed = vertices @ HATCH_ROTATION.T * .5 + HATCH_FEET
            # The cup reaches into the end bay and the face into the open hatch.
            assert (placed >= (1, 8, -2)).all() and (placed <= (10, 27, 10)).all()
            if name != "arm_wave":
                assert x.min() >= -11
            # The two halves of each joint must reach the rotation centre
            # to within one cell, including the stepped voxel neckline.
            for part, pivot in (("arm_wave", SHOULDER), ("head", NECK)):
                if name in (part, "body"):
                    assert np.linalg.norm(vertices-pivot, axis=1).min() <= 1.00001
            if name == "arm_wave":
                assert x.max() < 0 and y.max() > 22 and x.min() == -13
            if name == "head":
                assert 18 <= np.ptp(y) <= 20 and 19 <= np.ptp(x) <= 22
        elif path.stem == "coffee_cup":
            assert np.hypot(x, z).max() <= 2.50001
        elif path.stem == "coffee_stop":
            if name == "body":
                # Blank milk-coloured panel, separate from rear decoration.
                cream = np.vstack(board)
                panel = cream[(cream[:, :, 1].min(1) < 32) &
                              (cream[:, :, 2].max(1) < 0)].reshape(-1, 3)
                assert np.allclose(panel.min(0)[:2], (-6, 18))
                assert np.allclose(panel.max(0)[:2], (6, 32))
                assert panel[:, 2].max() <= -2
        elif path.stem == "coffee_wheel":
            assert np.hypot(y, z).max() <= 8.40001
        elif name == "awning":
            assert y.min() >= 25 and (y >= x + 16).all()
        else:
            assert x.max() <= 11
            # No triangle may enter the open vendor box or cross the window plane.
            for lo, hi in (((-1, 8, -1), (9, 27, 11)), ((9, 13, -4), (11, 25, 15))):
                assert not ((t.min(1) < hi) & (t.max(1) > lo)).all(1).any(), name
            # Over the full tyre width, every low triangle must lie outside at
            # least one tangent of each swept circle. Both sides are symmetric.
            near = t[(np.abs(t[:, :, 0]).max(1) > 8) & (t[:, :, 1].min(1) < 8.4)]
            angles = np.arange(128)*np.pi/64
            directions = np.array([np.cos(angles), np.sin(angles)])
            for axle in (-14, 3.5, 13.5):
                separation = (near[:, :, 1:] - [4.2, axle]) @ directions
                assert (separation.min(1).max(1) >= 4.2).all(), (name, axle)
    points = np.vstack([t for group in nodes.values() for t in group]).reshape(-1, 3)
    bounds = np.array([points.min(0), points.max(0)], dtype=float)
    expected = [low, high]
    assert np.allclose(bounds, expected, atol=1e-5, rtol=0)
    print(path.parent.name, path.stem, bounds.round(4).tolist(), list(nodes), len(points)//3, "closed")
    return list(nodes)


if __name__ == "__main__":
    assets = Path(__file__).resolve().parents[2] / "assets"
    for model in MODELS:
        cute_path = assets / "voxels_cute" / (model + ".glb")
        assert hashlib.sha256(cute_path.read_bytes()).hexdigest() != CONTRACTS[model]["sha256"]
        cute = check(cute_path)
        assert cute == CONTRACTS[model]["parts"]
    print("Vendor rotation centres in model space", {"arm_wave": SHOULDER, "head": NECK})
