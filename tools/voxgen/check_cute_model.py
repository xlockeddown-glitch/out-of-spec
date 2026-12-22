"""Check a voxel-scale MeshModel against its classic GLB before export."""
import json
from pathlib import Path

import numpy as np


def check_classic(model):
    path = Path(__file__).resolve().parents[2] / "assets/voxels" / (model.name + ".glb")
    with path.open("rb") as f:
        f.seek(12)
        size = int.from_bytes(f.read(4), "little")
        assert f.read(4) == b"JSON"
        doc = json.loads(f.read(size))

    # Both writers bake positions and use a single root with one child per part.
    names = [node["name"] for node in doc["nodes"]]
    assert [model.name, *sorted(model.parts)] == names, (model.name, names, sorted(model.parts))
    positions = [doc["accessors"][prim["attributes"]["POSITION"]]
                 for mesh in doc["meshes"] for prim in mesh["primitives"]]
    expected = (np.min([p["min"] for p in positions], axis=0),
                np.max([p["max"] for p in positions], axis=0))
    bounds = model.bounds()
    assert np.allclose(bounds, expected, rtol=0, atol=1e-5), (model.name, bounds, expected)
