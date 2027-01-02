"""Check the garden decorations in metres, including the exported GLB data."""
import json
import struct
from pathlib import Path

import numpy as np
import pytest

import build_cute_fill_plants as cli
import cute_nature
import cute_structures
from cute_fill_plants import PLANTS
from voxlib import _srgb_to_linear, hex_rgb

ROOT = Path(__file__).resolve().parents[2]
PROPS = {
    "cute_fill_planter": (1.8, .6, .9),
    "cute_fill_watering_can": (.6, .5, .35),
    "cute_fill_low_fence": (1.6, .55, .15),
    "cute_fill_bird_bath": (.8, .8, .8),
}
FILLER = {
    "cute_fill_grass_a": (.45, .35, .45),
    "cute_fill_grass_b": (.6, .28, .55),
    "cute_fill_flower_a": (.4, .35, .4),
    "cute_fill_flower_b": (.4, .4, .4),
    "cute_fill_succulent": (.4, .22, .4),
    "cute_fill_pebbles_a": (.7, .14, .55),
    "cute_fill_pebbles_b": (.5, .2, .4),
    "cute_fill_fern": (.7, .45, .7),
}
# The field's fence. These stay where their frame puts them: rails off the ground, a post's foot
# under it, a gate leaf with the lantern on one end. So each has its lowest and highest corner here.
FENCE = {
    "cute_field_bay": ((-1, .217, -.083), (1, .823, .083)),
    "cute_field_post": ((-.165, -.01, -.165), (.165, 1.004, .165)),
    "cute_field_gate": ((-1.192, .123, -.41), (1.3, 1.78, .114)),
}
SIZES = {**PROPS, **FILLER, **FENCE}


def test_model_names():
    assert PLANTS.keys() == SIZES.keys()
    for name, build in PLANTS.items():
        assert build().name == name


@pytest.mark.parametrize("name", SIZES)
def test_export(name, tmp_path):
    cli.main([name, "--out", str(tmp_path)])
    path = tmp_path / (name + ".glb")
    data = path.read_bytes()
    cli.main([name, "--out", str(tmp_path)])
    assert path.read_bytes() == data == (ROOT / "assets/voxels_cute" / path.name).read_bytes()
    assert data[:4] == b"glTF"
    length, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20+length])
    assert doc["nodes"][0]["name"] == name
    for mat in doc["materials"]:
        color = "#" + mat["name"]
        assert color in cute_nature.PALETTE | cute_structures.PALETTE
        assert not any(mat.get("emissiveFactor", []))
        rgba = [_srgb_to_linear(c / 255) for c in hex_rgb(color)] + [1]
        assert mat["pbrMetallicRoughness"]["baseColorFactor"] == pytest.approx(rgba)

    def read(index):
        acc = doc["accessors"][index]
        view = doc["bufferViews"][acc["bufferView"]]
        dtype = {5126: "<f4", 5125: "<u4"}[acc["componentType"]]
        return np.frombuffer(data, dtype, view["byteLength"] // 4,
                             28 + length + view["byteOffset"]).reshape(-1, 3)

    positions = []
    triangles = 0
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            p = read(prim["attributes"]["POSITION"])
            n = read(prim["attributes"]["NORMAL"])
            faces = read(prim["indices"])
            assert np.isfinite(p).all()
            assert p.shape == n.shape
            assert np.allclose(np.linalg.norm(n, axis=1), 1, atol=1e-5)
            a, b, c = p[faces].transpose(1, 0, 2)
            cross = np.cross(b-a, c-a)
            assert (np.sum(cross * n[faces].sum(axis=1), axis=1) > 0).all()
            positions.append(p[faces].reshape(-1, 3))
            triangles += len(faces)
    assert 0 < triangles <= (300 if name in FILLER else 2500)
    points = np.concatenate(positions)
    lo, hi = points.min(axis=0), points.max(axis=0)
    if name in FENCE:
        assert lo == pytest.approx(FENCE[name][0], abs=1e-5)
        assert hi == pytest.approx(FENCE[name][1], abs=1e-5)
        return
    assert lo[1] == pytest.approx(0, abs=1e-6)
    assert lo[[0, 2]] == pytest.approx(-hi[[0, 2]], abs=1e-6)
    assert hi - lo == pytest.approx(SIZES[name], rel=.15)


def test_cli_protects_shipped_assets(tmp_path):
    name = "cute_fill_fern"
    for folder in (cli.SHIPPED, cli.SHIPPED / "sub"):
        with pytest.raises(SystemExit):
            cli.main([name, "--out", str(folder)])
    with pytest.raises(SystemExit):
        cli.main([name, "unknown", "--out", str(tmp_path)])
    assert not list(tmp_path.iterdir())
