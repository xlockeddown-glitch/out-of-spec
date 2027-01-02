"""Checks for the cuter structure models (cute_structures.py, build_cute_structures.py)."""
import hashlib
import json
import struct
from pathlib import Path

import numpy as np
import pytest

import build_cute
import build_cute_structures as bcs
import build_models as bm
import cute_structures as cs
from voxlib import Model

ROOT = Path(__file__).resolve().parents[2]
CONTRACTS = json.loads((Path(__file__).resolve().parent / "model_contracts.json").read_text(encoding="utf-8"))


def contract_bounds(name):
    contract = CONTRACTS[name]
    if "render_bounds" in contract:
        return tuple(contract["render_bounds"])
    return tuple(contract["min"]) + tuple(contract["max"])


@pytest.fixture(scope="module")
def bases():
    return {name: cs.base_model(name)[0] for name in cs.STRUCTURES}


def protected_voxels(model):
    return {p: v for p, v in model.voxels.items() if cs.protected_part(model, v[0])}


def emit_voxels(model):
    return {p: v for p, v in model.voxels.items() if v[0].startswith("emit_")}


def glass_cells(model):
    return {p: part for p, (part, _) in model.voxels.items() if part in model.glass_parts}


def test_every_structure_resolves(bases):
    assert set(bases) == set(cs.STRUCTURES)
    for name, model in bases.items():
        assert model.name == name and model.voxels


def test_cutify_keeps_bounds_lit_glass_and_parts(bases):
    for name, model in bases.items():
        cute = cs.cutify(model)
        assert cute.name == model.name and cute.offset == model.offset, name
        assert cute.bounds() == model.bounds(), name
        assert protected_voxels(cute) == protected_voxels(model), name
        before, after = cs.part_cells(model), cs.part_cells(cute)
        assert set(after) == set(before), name
        for part, cells in after.items():
            assert cells, (name, part)
            assert cs._components(cells) <= cs._components(before[part]), (name, part)


def test_cutify_softens_and_recolours(bases):
    removed = sum(len(m.voxels) - len(cs.cutify(m).voxels) for m in bases.values())
    assert removed > 0
    bay = cs.cutify(bases["bram_bay"])
    assert set(bay.colors()) != set(bases["bram_bay"].colors())


def test_cutify_is_deterministic_and_pure(bases):
    model = bases["geodesic_lab"]
    snapshot = dict(model.voxels)
    a, b = cs.cutify(model), cs.cutify(model)
    assert a.voxels == b.voxels
    assert list(a.voxels) == list(b.voxels)
    assert model.voxels == snapshot


def test_box_corners_round_but_box_stays():
    model = Model("box")
    model.box("body", 0, 7, 0, 5, 0, 7, "#808080")
    model.box("emit_led", 3, 3, 6, 6, 3, 3, "#FFEE88")
    cute = cs.cutify(model)
    assert (0, 0, 0) not in cute.voxels and (7, 5, 7) not in cute.voxels
    assert (1, 0, 0) not in cute.voxels  # radius two along the entire upright
    assert cute.bounds() == model.bounds()
    assert cute.voxels[(3, 6, 3)] == ("emit_led", "#FFEE88")


def test_small_part_is_never_emptied():
    model = Model("tiny")
    model.box("body", 0, 1, 0, 1, 0, 1, "#808080")
    assert len(cs.cutify(model).voxels) == 8


def test_full_build_keeps_bounds(bases):
    for name in cs.STRUCTURES:
        model, _ = cs.build_structure(name)
        base = bases[name]
        assert model.bounds() == base.bounds(), name
        assert model.offset == base.offset and model.glass_parts == base.glass_parts, name
        assert emit_voxels(base).items() <= model.voxels.items(), name
        assert glass_cells(model) == glass_cells(base), name
        if name == "geodesic_lab":
            glass = {c for part, c in model.voxels.values() if part in model.glass_parts}
            assert glass == {cs.TEAL}
        else:
            assert protected_voxels(base).items() <= model.voxels.items(), name


def test_details_land():
    geo, _ = cs.build_structure("geodesic_lab")
    assert "porthole" in cs.part_cells(geo)
    cal, _ = cs.build_structure("cal_station")
    assert any(part == "emit_cute_lamp" and c == cs.YELLOW for part, c in cal.voxels.values())
    assert cs.INK in {c for _, c in cs.build_structure("water_cistern")[0].voxels.values()}


def test_add_lamp_on_plain_model():
    model = Model("lamp_probe")
    model.box("body", 0, 7, 0, 7, 0, 7, cs.CREAM)
    assert cs.add_lamp(model)
    lamps = [p for p, (_, c) in model.voxels.items() if c == cs.YELLOW]
    assert len(lamps) == 1  # bbox is protected, so the lamp paints the front face
    assert lamps[0][2] == 0 and lamps[0][1] >= 4


def test_structure_names_are_authoritative_here():
    assert len(set(cs.STRUCTURES)) == len(cs.STRUCTURES)
    kept, skipped = build_cute.split_owned(set(cs.STRUCTURES) | {"boulder_a"})
    assert kept == {"boulder_a"}
    assert skipped == set(cs.STRUCTURES)
    assert not kept & set(cs.STRUCTURES)


def test_tractor_ownership():
    tractors = {"tractor", "tractor_wide"}
    assert tractors.isdisjoint(cs.STRUCTURES)
    assert build_cute.split_owned(tractors) == (tractors, set())


def test_every_cute_model_has_one_builder():
    cute = {path.stem for path in (ROOT / "assets/voxels_cute").glob("*.glb")}
    models = {build().name for build, _ in bm.MODELS} & cute
    remaining, skipped = build_cute.split_owned(models)
    structures = set(cs.STRUCTURES) & models
    assert skipped == structures
    assert structures.isdisjoint(remaining)
    assert structures | remaining == models


def test_output_refuses_shipped_assets(tmp_path):
    shipped = ROOT / "assets" / "voxels"
    before = sorted(p.name for p in shipped.iterdir())
    for bad in (ROOT / "assets" / "voxels", ROOT / "assets" / "voxels" / "sub"):
        with pytest.raises(SystemExit):
            bcs.main(["harvest_crate", "--out", str(bad)])
    assert sorted(p.name for p in shipped.iterdir()) == before
    assert not (shipped / "sub").exists()
    bcs.main(["harvest_crate", "--out", str(tmp_path)])
    assert (tmp_path / "harvest_crate.glb").stat().st_size > 0


def glb_bounds(path):
    data = path.read_bytes()
    assert data[:4] == b"glTF"
    length, = struct.unpack_from("<I", data, 12)
    document = json.loads(data[20:20 + length])
    lo, hi = [float("inf")] * 3, [float("-inf")] * 3
    for node in document["nodes"]:
        if "mesh" not in node:
            continue
        t, sc = node.get("translation", (0, 0, 0)), node.get("scale", (1, 1, 1))
        for prim in document["meshes"][node["mesh"]]["primitives"]:
            acc = document["accessors"][prim["attributes"]["POSITION"]]
            for i in range(3):
                for v in (acc["min"][i], acc["max"][i]):
                    w = v * sc[i] + t[i]
                    lo[i], hi[i] = min(lo[i], w), max(hi[i], w)
    return tuple(lo) + tuple(hi)


@pytest.mark.parametrize("name", cs.STRUCTURES)
def test_committed_glb_bounds_match_shipped(name):
    cute = ROOT / "assets" / "voxels_cute" / (name + ".glb")
    assert cute.exists(), name
    assert hashlib.sha256(cute.read_bytes()).hexdigest() != CONTRACTS[name]["sha256"], name
    assert glb_bounds(cute) == pytest.approx(contract_bounds(name), abs=1e-5)


# Slice 357's smooth tractors have round tyres and omit the rear hitch.
# Pin the signed changes in voxel units while preserving the ground and X pivot.
@pytest.mark.parametrize("name, delta", [
    ("tractor", (-0.832, 0, -0.2, 0.832, -0.47232, -1.5)),
    ("tractor_wide", (-0.35, 0, -0.2, 0.35, -0.47232, -1.7)),
])
def test_tractor_bounds_and_origin_vs_shipped(name, delta):
    filename = name + ".glb"
    cute_path = ROOT / "assets/voxels_cute" / filename
    assert hashlib.sha256(cute_path.read_bytes()).hexdigest() != CONTRACTS[name]["sha256"], name
    cute = glb_bounds(cute_path)
    shipped = contract_bounds(name)
    assert cute[1] == shipped[1] == 0
    assert cute[0] + cute[3] == pytest.approx(shipped[0] + shipped[3], abs=1e-5)
    assert tuple(c - s for c, s in zip(cute, shipped)) == pytest.approx(delta, abs=1e-5)


def settled(glb: bytes) -> bytes:
    """The file with its float noise around zero made zero. cos(90 degrees) is 6e-17 with one maths
    library and 1e-16 with the next, so that noise differs by computer. Every other byte stays."""
    length, = struct.unpack_from("<I", glb, 12)
    doc = json.loads(glb[20:20 + length])
    out = bytearray(glb)
    for accessor in doc["accessors"]:
        if accessor["componentType"] == 5126:
            view = doc["bufferViews"][accessor["bufferView"]]
            values = np.frombuffer(out, "<f4", view["byteLength"] // 4, 28 + length + view.get("byteOffset", 0))
            values[np.abs(values) < 1e-12] = 0
    return bytes(out)


@pytest.mark.parametrize("name", cs.STRUCTURES)
def test_export_bounds_and_determinism(name, tmp_path):
    first, second = tmp_path / "first", tmp_path / "second"
    bcs.main([name, "--out", str(first)])
    bcs.main([name, "--out", str(second)])
    filename = name + ".glb"
    exported = (first / filename).read_bytes()
    assert settled(exported) == settled((ROOT / "assets/voxels_cute" / filename).read_bytes())
    assert exported == (second / filename).read_bytes()
    assert glb_bounds(first / filename) == pytest.approx(contract_bounds(name), abs=1e-5)


@pytest.mark.parametrize("name", cs.HEROES)
def test_hero_rebuild(name, bases):
    base = bases[name]
    hero = cs.build_hero(base)
    built, scale = cs.build_structure(name)
    assert scale == cs.base_model(name)[1]
    assert (hero.name, hero.offset, hero.bounds()) == (name, base.offset, base.bounds())
    assert list(hero.voxels.items()) == list(built.voxels.items())
    assert protected_voxels(hero) == protected_voxels(base)
    assert hero.glass_parts == base.glass_parts
    assert cs._components(set(hero.voxels)) == 1
    assert set(hero.voxels) != set(base.voxels)
    for part, color in base.voxels.values():
        if not cs.protected_part(base, part):
            assert color in cs.PAINT[name]


def test_paint_is_material_specific():
    assert cs.remap_color("#C84B31", "portable_core_drill") == cs.ORANGE
    assert cs.remap_color("#243B55", "solar_array_skid") == cs.CELL
    for color in ("#101216", "#C85A2A", "#243B55", "#808080"):
        assert max(cs.hex_rgb(cs.remap_color(color))) > max(cs.hex_rgb(color))


ROUND3 = (
    "geodesic_lab", "drop_pod", "bram_bay", "relay_mast", "dome_hvac_chiller",
    "aud1t", "cal_pad_sign", "px1_rotary_table", "ore_sorting_skip", "seismic_thumper",
    "rover_docking_pad", "irrigation_junction", "harvest_crate", "shipping_pallet",
    "dome_room", "dome_bench", "cal_station", "terrarium", "env_wind_sock_mast",
)


def test_round3_is_deterministic_and_in_palette(bases):
    for name in ROUND3:
        base = bases[name]
        first, scale = cs.build_structure(name)
        second, scale2 = cs.build_structure(name)
        assert scale == scale2 == cs.base_model(name)[1]
        assert list(first.voxels.items()) == list(second.voxels.items())
        assert first.bounds() == base.bounds()
        assert first.offset == base.offset
        assert first.hidden_parts == base.hidden_parts
        assert cs._components(set(first.voxels)) <= cs._components(set(base.voxels))
        assert emit_voxels(base).items() <= first.voxels.items()
        assert glass_cells(first) == glass_cells(base)
        for part, color in first.voxels.values():
            if not cs.protected_part(first, part):
                assert color in cs.PALETTE, (name, color)


def test_geodesic_is_cream_sage_with_a_hut():
    model, _ = cs.build_structure("geodesic_lab")
    counts = {}
    for part, color in model.voxels.values():
        if part.startswith("emit_") or part in model.glass_parts:
            continue
        counts[color] = counts.get(color, 0) + 1
    light = counts.get(cs.CREAM, 0) + counts.get(cs.SAGE, 0)
    assert light / sum(counts.values()) > 0.75
    assert "porthole" in cs.part_cells(model)
    assert cs.YELLOW in counts
    ring = [c for (x, y, z), (_, c) in model.voxels.items()
            if y == 0 and (x + 0.5) ** 2 + (z + 0.5) ** 2 >= 22 ** 2]
    assert ring and set(ring) <= {cs.SAGE}


def test_drop_pod_has_a_round_cap_cream_hatch_and_feet():
    model, _ = cs.build_structure("drop_pod")
    cap = {c for (x, y, z), (part, c) in model.voxels.items()
           if y >= 18 and not cs.protected_part(model, part)}
    feet = {c for (x, y, z), (_, c) in model.voxels.items() if y == 0}
    assert cs.YELLOW in cap
    assert feet == {cs.CREAM}
    assert "porthole" in cs.part_cells(model)
    for y in range(13, 20):
        layer = {(x, z) for x, yy, z in model.voxels if yy == y}
        assert layer == {(-1 - x, -1 - z) for x, z in layer}
    for cx in (-8, 7):
        for cz in (-8, 7):
            for dx, dz in cs.PLUS:
                assert model.voxels[(cx + dx, 1, cz + dz)][1] == cs.CREAM
    assert cs._components(set(model.voxels)) == 1


def test_bram_and_relay_pick_up_honey_and_teal():
    bay, _ = cs.build_structure("bram_bay")
    mast, _ = cs.build_structure("relay_mast")
    assert cs.YELLOW in {c for _, c in bay.voxels.values()}
    assert cs.YELLOW in {c for _, c in mast.voxels.values()}
    assert cs.TEAL in {c for _, c in mast.voxels.values()}
    assert cs._components(set(bay.voxels)) == 1
    base, _ = cs.base_model("relay_mast")
    assert cs._components(set(mast.voxels)) <= cs._components(set(base.voxels))


def test_hvac_roof_is_two_clean_fans():
    model, _ = cs.build_structure("dome_hvac_chiller")
    roof = {(x, z): c for (x, y, z), (_, c) in model.voxels.items() if y == 7}
    assert cs.CELL not in set(roof.values())
    assert set(roof) == {(cx + dx, 4 + dz) for cx in (2, 6) for dx, dz in cs.PLUS}
    assert roof[(2, 4)] == roof[(6, 4)] == cs.CREAM
    assert {c for p, c in roof.items() if p not in {(2, 4), (6, 4)}} == {cs.SAGE}
    for y in range(7):
        assert (0, y, 1) not in model.voxels
        assert (8, y, 7) not in model.voxels
    assert cs._components(set(model.voxels)) == 1


@pytest.mark.parametrize("width,radius", [(5, 1), (8, 2), (14, 3), (25, 5)])
def test_rounding_runs_full_height(width, radius):
    model = Model("housing")
    model.box("body", 0, width-1, 0, 6, 0, width-1, cs.CREAM)
    model.box("rail", 0, width-1, 7, 7, 0, 0, cs.INK)
    assert cs.soften(model) == 0  # Attached rail blocks the entire cut.
    model.clear_box(0, width-1, 7, 7, 0, 0)
    assert cs.soften(model) > 0
    for y in range(7):
        assert min(x for x, row, z in model.voxels if row == y and z == 0) == radius


def test_slab_rounding_and_symmetry():
    model = Model("slab")
    model.box("floor", 0, 13, 0, 0, 0, 13, cs.CREAM)
    assert cs.soften(model) == 4  # radius 1 trims one corner voxel each
    xs = {x for x, y, z in model.voxels if z == 0}
    assert min(xs) == 1 and max(xs) == 12  # symmetric in x
    assert (0, 0, 0) not in model.voxels and (13, 0, 13) not in model.voxels
    assert (0, 0, 13) not in model.voxels and (13, 0, 0) not in model.voxels



@pytest.mark.parametrize("name", [*cs.SCULPTS, *cs.CANOPIES, "relay_mast", "maybe_shed"])
def test_smooth_export_parts_and_geometry(name):
    import numpy as np

    model, _ = cs.build_structure(name)
    data = (ROOT / "assets/voxels_cute" / (name + ".glb")).read_bytes()
    length, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + length])
    parts = {mesh["name"]: mesh["primitives"] for mesh in doc["meshes"]}
    if name == "maybe_shed":
        # The smooth shed is its own drawing: the voxel yard props are not parts of it.
        assert set(parts) == {"awning", "door", "roof", "sign", "sill", "stacks", "walls", "windows"}
    else:
        assert set(cs.part_cells(model)) <= parts.keys()
    for part, primitives in parts.items():
        for prim in primitives:
            mat = doc["materials"][prim["material"]]
            if part.startswith("emit_"):
                assert any(mat["emissiveFactor"])
            if part in model.glass_parts or part == "glass":
                assert mat["alphaMode"] == "BLEND" and mat["doubleSided"]
                assert 0 < mat["pbrMetallicRoughness"]["baseColorFactor"][3] < 1
            for attr in ("POSITION", "NORMAL"):
                acc = doc["accessors"][prim["attributes"][attr]]
                view = doc["bufferViews"][acc["bufferView"]]
                values = np.frombuffer(data, "<f4", 3 * acc["count"],
                                       28 + length + view["byteOffset"]).reshape(-1, 3)
                assert np.isfinite(values).all()
                if attr == "NORMAL":
                    assert np.allclose(np.linalg.norm(values, axis=1), 1, atol=1e-5)
