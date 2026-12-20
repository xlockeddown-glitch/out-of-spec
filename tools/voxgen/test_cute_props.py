"""The whole prop must survive HillDressing's first-mesh-only loader."""
import json
import struct

import numpy as np
import pytest

from build_cute_props import OUT, PROPS, write_prop


def bounds(doc):
    positions = [doc["accessors"][prim["attributes"]["POSITION"]]
                 for mesh in doc["meshes"] for prim in mesh["primitives"]]
    return np.array([np.min([a["min"] for a in positions], axis=0),
                     np.max([a["max"] for a in positions], axis=0)])


@pytest.mark.parametrize("name", PROPS)
def test_prop(name, tmp_path):
    target = tmp_path / (name + ".glb")
    write_prop(name, target)
    data = target.read_bytes()
    assert len(data) < 320_000
    length, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + length])
    shipped = (OUT.parent / "voxels" / target.name).read_bytes()
    size, = struct.unpack_from("<I", shipped, 12)
    assert np.allclose(bounds(doc), bounds(json.loads(shipped[20:20 + size])))
    # Not byte-for-byte: sin/cos differ slightly between platforms.
    committed = (OUT / target.name).read_bytes()
    count, = struct.unpack_from("<I", committed, 12)
    saved = json.loads(committed[20:20 + count])
    assert [a["count"] for a in saved["accessors"]] == [a["count"] for a in doc["accessors"]]
    assert np.allclose(bounds(saved), bounds(doc), atol=1e-4)
    mesh, = doc["meshes"]
    assert len(mesh["primitives"]) >= 2
    for primitive in mesh["primitives"]:
        for attr in ("POSITION", "NORMAL"):
            acc = doc["accessors"][primitive["attributes"][attr]]
            view = doc["bufferViews"][acc["bufferView"]]
            offset = 28 + length + view["byteOffset"] + acc.get("byteOffset", 0)
            vec = np.frombuffer(data, "<f4", 3 * acc["count"], offset).reshape(-1, 3)
            assert np.isfinite(vec).all()
            if attr == "NORMAL":
                assert np.allclose(np.linalg.norm(vec, axis=1), 1)
            else:
                assert vec[:, 1].min() >= 0
