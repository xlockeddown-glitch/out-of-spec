"""The whole prop must survive HillDressing's first-mesh-only loader."""
import hashlib
import json
from pathlib import Path
import struct

import numpy as np
import pytest

from build_cute_props import OUT, PROPS, write_prop

CONTRACTS = json.loads((Path(__file__).resolve().parent / "model_contracts.json").read_text(encoding="utf-8"))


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
    contract = CONTRACTS[name]
    assert np.allclose(bounds(doc), np.array([contract["min"], contract["max"]], dtype=float))
    # Not byte-for-byte: sin/cos differ slightly between platforms.
    committed = (OUT / target.name).read_bytes()
    assert hashlib.sha256(committed).hexdigest() != contract["sha256"]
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


def wall_section(name, axis, end, reverse=False):
    """Collect the exposed skin in the local frame of the adjoining straight."""
    from cute_props import build

    section = {}
    for color, chunks in build(name).parts["Body"].items():
        for p, n, _ in chunks:
            # Both ends of a bend touch at the inside corner. Skip planar caps.
            if np.allclose(n, n[0]):
                continue
            mask = np.isclose(p[:, axis], end) & np.isclose(n[:, axis], 0, atol=1e-6)
            if mask.any():
                cross = 2 - axis
                sign = -1 if reverse else 1
                section.setdefault(color, []).extend(zip(
                    p[mask, 1], sign*p[mask, cross], n[mask, 1], sign*n[mask, cross]))
    return section


@pytest.mark.parametrize("straight, other, axis, end, reverse", [
    ("dry_gulch_straight", "dry_gulch_straight", 0, 5, False),
    ("dry_gulch_straight", "gulch_culvert_bridge", 0, -5, False),
    ("dry_gulch_straight", "gulch_culvert_bridge", 0, 5, False),
    ("dry_gulch_straight", "gulch_bend_corner", 0, 5, False),
    ("dry_gulch_straight", "gulch_bend_corner", 2, 5, False),
    ("plateau_rim_straight", "plateau_rim_straight", 0, 5, False),
    ("plateau_rim_straight", "plateau_rim_corner", 0, -5, False),
    ("plateau_rim_straight", "plateau_rim_corner", 2, 5, True),
])
def test_wall_joints(straight, other, axis, end, reverse):
    expected = wall_section(straight, 0, -5)
    actual = wall_section(other, axis, end, reverse)
    assert expected and actual.keys() == expected.keys()
    for color, section in expected.items():
        np.testing.assert_allclose(actual[color], section, atol=1e-5)
