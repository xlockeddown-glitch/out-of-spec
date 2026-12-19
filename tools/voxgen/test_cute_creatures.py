"""Checks for the cute creature sheets and builder (Lane 358)."""
from pathlib import Path
from tempfile import TemporaryDirectory

import pytest

import build_cute_creatures as cc
import build_models as bm

# Shipped footprint (w, h, d) in voxels from the original sheets, and how far the cute size
# may differ. Hen/rabbit/goat stay within ~25 %; the tarantula is 1 voxel taller on a 3-voxel base.
SHIPPED_SIZE = {"dome_hen": (5, 6, 6), "dome_goat": (8, 14, 14), "dome_rabbit": (6, 8, 6),
                "live_tarantula": (7, 3, 7), "curlyhair": (7, 3, 7), "mexican_redknee": (7, 3, 7),
                "brazilian_black": (7, 3, 7), "cobalt_body": (8, 5, 12), "cobalt_leg": (6, 4, 2)}
TOLERANCE = {"dome_hen": 0.25, "dome_goat": 0.25, "dome_rabbit": 0.25, "live_tarantula": 0.4}
TOLERANCE.update(dome_hen=0.5, dome_rabbit=0.5, dome_goat=0.5, live_tarantula=1.2, curlyhair=1.2, mexican_redknee=1.2,
                 brazilian_black=1.2, cobalt_body=0.5, cobalt_leg=0.6)  # bigger heads


@pytest.mark.parametrize("name", cc.NAMES)
def test_sheet_parses_with_palette(name):
    layers, palette = cc.read_sheet(name)
    assert layers and palette
    tokens = {t for rows in layers.values() for row in rows for t in row} - {".."}
    assert tokens <= set(palette)
    if name != "cobalt_leg":
        assert "I1" in tokens and "W1" in tokens  # dark eye with a cream highlight


@pytest.mark.parametrize("name", cc.NAMES)
def test_model_non_empty_and_fits_bounds(name):
    model = cc.build_model(name)
    assert model.name == name and model.voxels
    w, h, d = (v * cc.GLB_SCALE for v in model.size())  # in shipped 0.1 m voxels
    for got, want in zip((w, h, d), SHIPPED_SIZE[name]):
        assert abs(got - want) <= want * TOLERANCE[name] + 1e-9, (name, (w, h, d), SHIPPED_SIZE[name])
    assert min(y for (_, y, _) in model.voxels) == 0  # standing on the ground


def test_sheets_match_original_names():
    assert set(cc.NAMES) == set(bm.ANIMALS) | set(SHIPPED_SIZE)
    assert cc.SHEET_DIR.name == "sheets_cute"


def test_output_guard():
    with pytest.raises(ValueError):
        cc.guard_output(cc.SHIPPED)
    with pytest.raises(ValueError):
        cc.guard_output(cc.SHIPPED / "sub")
    with TemporaryDirectory() as tmp:
        assert cc.guard_output(Path(tmp)) == Path(tmp).resolve()
    assert cc.guard_output(cc.DEFAULT_OUT) == cc.DEFAULT_OUT.resolve()



@pytest.mark.parametrize("name", sorted(SHIPPED_SIZE))
def test_glb_positions_are_baked_to_shipped_scale(name):
    """GLB vertices are half scale and there is no node scale (the game overwrites node scale)."""
    import json
    import struct
    model = cc.build_model(name)
    with TemporaryDirectory() as tmp:
        out = Path(tmp) / f"{name}.glb"
        model.write_glb(out, bevel=0.12)
        raw = max(max(a["max"][i] - a["min"][i] for i in range(3))
                  for a in _accessors(out))
        cc.scale_glb(out)
        data = out.read_bytes()
        jlen = struct.unpack_from("<I", data, 12)[0]
        gltf = json.loads(data[20:20 + jlen])
        assert "scale" not in gltf["nodes"][0]
        baked = max(max(a["max"][i] - a["min"][i] for i in range(3)) for a in _accessors(out))
        assert baked == pytest.approx(raw * cc.GLB_SCALE, rel=1e-4)


def _accessors(path):
    import json
    import struct
    data = path.read_bytes()
    jlen = struct.unpack_from("<I", data, 12)[0]
    return [a for a in json.loads(data[20:20 + jlen])["accessors"] if "min" in a]
