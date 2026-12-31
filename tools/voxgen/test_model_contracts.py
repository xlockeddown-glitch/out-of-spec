"""Contract checks decoupling cute model verification from old assets/voxels GLBs."""
from __future__ import annotations

import hashlib
import json
import re
import runpy
import struct
import sys
from pathlib import Path

import numpy as np
import pytest

import build_coffee
import build_fuel
import build_maybe
import build_models as bm
import build_new_sheets
import build_rig
import build_river_pump
import cute803_silk_skein
import cute804_beds
import cute804_tanks
import cute_structures
import cute_dome_bench
import cute_riverworks
import cute_marmalade as shop
from check_cute_model import check_classic
from cute_mesh_glb import MeshModel

VOXGEN = Path(__file__).resolve().parent
ROOT = VOXGEN.parents[1]
OLD_DIR = ROOT / "assets" / "voxels"
CUTE_DIR = ROOT / "assets" / "voxels_cute"
CONTRACTS_PATH = VOXGEN / "model_contracts.json"
CONTRACTS: dict[str, dict] = json.loads(CONTRACTS_PATH.read_text(encoding="utf-8"))

# Intentional root node name changes in cute replacements.
ALLOWED_ROOT_DIFFS: dict[str, str] = {
    # Slice 501 robot501_painter.py exports through cast_sculpt.Person.write ("cast_<name>").
    "maybe_robot": "cast_maybe_robot",
}

# Intentional part (child node) differences in cute replacements, listed explicitly by model name.
ALLOWED_PART_DIFFS: dict[str, list[str]] = {
    "fm3_field_meter_case": ["body", "leads", "meter"],
    "ref_meter_ls85": ["body", "display", "probe"],
    "chilled_mirror_hygrometer": ["body", "display", "mirror"],
    "dry_well_calibrator": ["body", "display", "well"],
    "lab_calibration_bench": ["body"],
    "bram_fuel_stand": ["awning", "badge", "cans", "drum", "pump", "rack", "sign"],
    "buying_meter": ["base", "bolts", "dial", "frame", "hood", "name", "pan", "posts", "sticker", "trim"],
    "farm_fuel_pump": ["badge", "bezel", "dial", "enamel", "globe", "hose", "lever", "meter", "nozzle"],
    "river_outfall": ["grate", "lip", "moss", "pipe", "socket", "stone"],
    "river_pipe_tee": ["collar", "pipe", "saddles", "socket"],
    "river_plant_drum": ["bottom", "cuffs", "hoops", "hose", "scale", "staves", "stub", "water"],
    "river_plant_filter": ["cartridge", "clamps", "dial", "drain", "hinge", "lid", "pipe", "socket", "stand", "tubes"],
    "river_plant_panel": ["beacon", "buttons", "cabinet", "plinth", "roof", "screen", "test"],
    "claim_board": ["arm", "back", "bail", "dial", "emit_wax", "hook", "map", "pail", "posts", "ridge", "roof", "scale", "scraps", "shoe", "straps"],
    "claim_stake": ["cap", "flag", "plate", "posts", "shoe", "ties"],
    "patch_sign": ["board", "cap", "flag", "patch", "pole", "shoe", "ties"],
    "maybe_shed": ["awning", "door", "roof", "sign", "sill", "stacks", "walls", "windows"],
    "relay_mast": ["dish", "emit_bay_lamp", "emit_beacon", "emit_fiber", "mast", "receiver"],
    # Single-"Body" mesh exports from cute_nature.py and cute_props.py (for HillDressing / scatter loaders).
    "basalt_column_cluster": ["Body"],
    "boulder_a": ["Body"],
    "boulder_a_mossy": ["Body"],
    "boulder_a_overrun": ["Body"],
    "boulder_a_rain": ["Body"],
    "boulder_a_snow": ["Body"],
    "boulder_b": ["Body"],
    "boulder_b_mossy": ["Body"],
    "boulder_b_overrun": ["Body"],
    "boulder_b_rain": ["Body"],
    "boulder_b_snow": ["Body"],
    "boulder_c": ["Body"],
    "boulder_c_mossy": ["Body"],
    "boulder_c_overrun": ["Body"],
    "boulder_c_rain": ["Body"],
    "boulder_c_snow": ["Body"],
    "boulder_d": ["Body"],
    "boulder_d_mossy": ["Body"],
    "boulder_d_overrun": ["Body"],
    "boulder_d_rain": ["Body"],
    "boulder_d_snow": ["Body"],
    "dry_gulch_straight": ["Body"],
    "env_basalt_rubble_variant": ["Body"],
    "env_frost_rock": ["Body"],
    "env_layered_outcrop": ["Body"],
    "env_lichen_crust_rock": ["Body"],
    "env_ventifact_rock": ["Body"],
    "env_ventifact_rock_b": ["Body"],
    "gulch_bend_corner": ["Body"],
    "gulch_culvert_bridge": ["Body"],
    "mesa_arch_span": ["Body"],
    "mesa_butte_stack": ["Body"],
    "mesa_dry_stump": ["Body"],
    "mesa_scrub_bush": ["Body"],
    "plateau_rim_corner": ["Body"],
    "plateau_rim_straight": ["Body"],
    "retaining_wall_endcap": ["Body"],
    "rim_inner_corner": ["Body"],
    "rim_overhang_shelf": ["Body"],
    "terrace_mid_deck": ["Body"],
    "terrace_ramp_block": ["Body"],
    "terrace_switchback_block": ["Body"],
    "terrace_upper_bluff": ["Body"],
    "tuber_stage_wilted": ["Body"],
    "zone_basalt_pillar_stub": ["Body"],
    "zone_moon_regolith_boulder": ["Body"],
    "zone_phobos_grooved_rock": ["Body"],
    # Added cute detail / functional nodes in cute_structures.py and cute_near_lab.py.
    "cal_station": ["emit_cute_lamp", "emit_meter", "emit_screen", "kit"],
    "dome_room": [
        "airlock", "emit_airlock_ring", "emit_lamps", "emit_panel",
        "floor", "glass", "lamps", "shell",
    ],
    "drop_pod": ["emit_beacon", "emit_hatch", "hull", "porthole"],
    "geodesic_lab": [
        "emit_airlock_ring", "emit_base_ring", "emit_beacon", "emit_core",
        "emit_lab_l1", "emit_lab_l2", "emit_lab_l3", "emit_status",
        "floor", "glass", "porthole", "shell",
    ],
    # cute414_fuel_can.py attaches the tank mesh directly to root node "fuel_can".
    "fuel_can": ["cap", "handle"],
    # cute_tractor.py splits cab glass into face, lenses, and windows.
    "tractor": ["body", "emit_beacon", "emit_headlights", "face", "lenses", "wheels", "windows"],
    "tractor_wide": [
        "body", "emit_beacon", "emit_headlights", "emit_roof_lights",
        "face", "lenses", "wheels", "windows",
    ],
    # robot501_painter.py uses the Robot rig parts read by RobotArt.
    "maybe_robot": ["eyes", "eyes_shut", "robot__Body", "robot__Frame", "robot__Lamp"],
}

# Intentional signed bounding-box deltas (lo_x, lo_y, lo_z, hi_x, hi_y, hi_z) in voxel units.
ALLOWED_BOUNDS_DELTAS: dict[str, tuple[float, float, float, float, float, float]] = {
    # Thin stain, lifted above the mat at the slot.
    "mug_ring": (0., 0., 0., 0., -.92, 0.),
    # Slice 357 smooth tractors (test_cute_structures.py): round tyres and omitted rear hitch.
    "tractor": (-0.832, 0.0, -0.2, 0.832, -0.47232, -1.5),
    "tractor_wide": (-0.35, 0.0, -0.2, 0.35, -0.47232, -1.7),
    # Slice 501 robot501_painter.py: modelled rail-trolley painter fitting the 28x32x24 slot.
    "maybe_robot": (0.0, 0.0, 0.5, 0.0, -0.593267, -0.5),
}

# Lane 358 cute creature fractional size tolerances (test_cute_creatures.py).
CREATURE_TOLERANCE: dict[str, float] = {
    "live_tarantula": 0.5,
    # curlyhair also moved its origin from the center to the ground (see FLOOR_ORIGIN).
    "curlyhair": 0.5,
    "mexican_redknee": 0.5,
    "brazilian_black": 0.5,
    "cobalt_body": 0.3,
    "cobalt_leg": 0.3,
}

# Every cute creature stands on the ground. Only these old models had their origin elsewhere.
FLOOR_ORIGIN: frozenset[str] = frozenset({"curlyhair"})

# Contract grid sizes that differ from the old mesh: cobalt_body's sheet is 8 wide, its body 6.
GRID_WIDER_THAN_MESH: dict[str, list[float]] = {"cobalt_body": [6.0, 5.0, 12.0]}

# Models tested with exact zero-tolerance bounds in test_cute_near_nature.py.
EXACT_BOUNDS_MODELS: frozenset[str] = frozenset({
    "env_greenhouse_moss_patch",
    "env_dust_drift",
    "env_crater_rim_small",
    "zone_valles_layered_slab",
    "env_dust_devil_track", "env_dust_devil_track_b", "env_dust_devil_track_c",
})

# Intentional glowing-material differences in cute replacements.
ALLOWED_GLOW_DIFFS: dict[str, list[str]] = {
    # cute_structures.py remaps lava and scrapyard indicators into the cute palette.
    "basalt_arch": ["emit_FF713B", "emit_FFCB69"],
    "basalt_fault": ["emit_FF713B", "emit_FFCB69"],
    "basalt_organ": ["emit_FF713B", "emit_FFCB69"],
    "city_farm_pumping_engine": ["emit_FFBD50"],
    "woodlands_generator": ["emit_78DECB"],
    # cute_structures.py adds emit_cute_lamp (#FFC857).
    "cal_station": ["emit_38E1C6", "emit_FFC857"],
    # build_cute_farm.py Lattice tower uses only its teal kind accent (#38E1C6).
    "lab_quarter_antenna": ["emit_38E1C6"],
    # cute_props.py bakes a single non-emissive Body mesh for HillDressing.
    "terrace_switchback_block": [],
    "terrace_upper_bluff": [],
    # robot501_painter.py uses cast_sculpt's "glow" finish for the screen eyes.
    "maybe_robot": ["glow"],
}


def inspect_glb_bytes(data: bytes) -> dict:
    assert data[:4] == b"glTF"
    magic, version, total, jlen, jtag = struct.unpack_from("<4sIII4s", data, 0)
    assert (magic, version, total, jtag) == (b"glTF", 2, len(data), b"JSON")
    doc = json.loads(data[20:20 + jlen])
    nodes = doc["nodes"]
    assert nodes[0].get("children", []) == list(range(1, len(nodes)))

    lo = [float("inf")] * 3
    hi = [float("-inf")] * 3
    triangles = 0
    for node in nodes:
        if "mesh" not in node:
            continue
        t = node.get("translation", (0.0, 0.0, 0.0))
        sc = node.get("scale", (1.0, 1.0, 1.0))
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            for i in range(3):
                for v in (acc["min"][i], acc["max"][i]):
                    w = v * sc[i] + t[i]
                    lo[i] = min(lo[i], w)
                    hi[i] = max(hi[i], w)
            if "indices" in prim:
                triangles += doc["accessors"][prim["indices"]]["count"] // 3
            else:
                triangles += acc["count"] // 3

    glowing = sorted({
        mat.get("name", "")
        for mat in doc.get("materials", [])
        if any(v > 0 for v in mat.get("emissiveFactor", (0, 0, 0)))
    })
    return {
        "sha256": hashlib.sha256(data).hexdigest(),
        "bytes": len(data),
        "doc": doc,
        "root": nodes[0]["name"],
        "parts": [n["name"] for n in nodes[1:]],
        "min": lo,
        "max": hi,
        "triangles": triangles,
        "glowing_materials": glowing,
    }


def validate_cute_glb(name: str, data: bytes, contract: dict) -> None:
    info = inspect_glb_bytes(data)
    assert info["sha256"] != contract["sha256"], f"{name} is a byte copy of the old file"

    expected_root = ALLOWED_ROOT_DIFFS.get(name, contract["root"])
    assert info["root"] == expected_root, (name, info["root"], expected_root)

    expected_parts = ALLOWED_PART_DIFFS.get(name, contract["parts"])
    assert info["parts"] == expected_parts, (name, info["parts"], expected_parts)

    c_min = np.asarray(contract["min"], dtype=float)
    c_max = np.asarray(contract["max"], dtype=float)
    g_min = np.asarray(info["min"], dtype=float)
    g_max = np.asarray(info["max"], dtype=float)

    if "render_bounds" in contract:
        # The old plinth extended outside the tower's hover box.
        assert np.allclose(np.r_[g_min, g_max], contract["render_bounds"], atol=1e-5, rtol=0), name
        assert g_min[1] == c_min[1] == 0 and g_max[1] == c_max[1]
        assert np.all(g_min >= c_min) and np.all(g_max <= c_max)
    elif name in CREATURE_TOLERANCE:
        tol = CREATURE_TOLERANCE[name]
        want_size = np.asarray(contract["size_voxels"], dtype=float)
        got_size = g_max - g_min
        assert abs(g_min[1]) <= 1e-5, (name, g_min)
        assert (abs(c_min[1]) > 1e-5) == (name in FLOOR_ORIGIN), (name, c_min)
        for got, want in zip(got_size, want_size):
            assert abs(got - want) <= want * tol + 1e-9, (name, got_size.tolist(), want_size.tolist())
    elif name in ALLOWED_BOUNDS_DELTAS:
        delta = np.asarray(ALLOWED_BOUNDS_DELTAS[name], dtype=float)
        got = np.concatenate([g_min, g_max])
        base = np.concatenate([c_min, c_max])
        assert abs(g_min[1]) <= 1e-5 and abs(c_min[1]) <= 1e-5, (name, g_min, c_min)
        assert np.isclose(g_min[0] + g_max[0], c_min[0] + c_max[0], rtol=0, atol=1e-5), name
        assert np.allclose(got - base, delta, rtol=0, atol=1e-5), (name, (got - base).tolist(), delta.tolist())
    elif name in EXACT_BOUNDS_MODELS:
        assert np.array_equal(g_min.astype("<f4"), c_min.astype("<f4")), (name, g_min, c_min)
        assert np.array_equal(g_max.astype("<f4"), c_max.astype("<f4")), (name, g_max, c_max)
    else:
        assert np.allclose(g_min, c_min, rtol=0, atol=1e-5), (name, g_min, c_min)
        assert np.allclose(g_max, c_max, rtol=0, atol=1e-5), (name, g_max, c_max)

    if "triangle_budget" in contract:
        assert 0 < info["triangles"] <= contract["triangle_budget"], (
            name, info["triangles"], contract["triangle_budget"]
        )
    if "byte_budget" in contract:
        assert info["bytes"] <= contract["byte_budget"], (name, info["bytes"], contract["byte_budget"])

    expected_glow = ALLOWED_GLOW_DIFFS.get(name, contract.get("glowing_materials", []))
    assert info["glowing_materials"] == expected_glow, (name, info["glowing_materials"], expected_glow)


def validate_old_glb(name: str, data: bytes, contract: dict) -> None:
    info = inspect_glb_bytes(data)
    assert info["sha256"] == contract["sha256"], name
    assert info["root"] == contract["root"], name
    assert info["parts"] == contract["parts"], name
    assert info["min"] == contract["min"], name
    assert info["max"] == contract["max"], name
    assert info["glowing_materials"] == contract.get("glowing_materials", []), name
    if "size_m" in contract and "unit" in contract:
        span_m = [(hi - lo) * contract["unit"] for lo, hi in zip(info["min"], info["max"])]
        # Sheet-envelope sizes (e.g. dome_hvac_chiller, cal_pad_sign) bound the occupied voxels.
        assert all(g <= s + 1e-6 for g, s in zip(span_m, contract["size_m"])), (name, span_m, contract["size_m"])


def _rewrite_glb_json(data: bytes, mutate) -> bytes:
    jlen, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + jlen])
    mutate(doc)
    raw_json = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    raw_json += b" " * (-len(raw_json) % 4)
    tail = data[20 + jlen:]
    total = 20 + len(raw_json) + len(tail)
    return struct.pack("<4sIII4s", b"glTF", 2, total, len(raw_json), b"JSON") + raw_json + tail


@pytest.mark.parametrize("suffix", ["_b", "_c"])
def test_new_dust_swirls_share_the_track_footprint(suffix):
    # Only the original had an old file. Both siblings inherit its full contract.
    name = "env_dust_devil_track" + suffix
    contract = dict(CONTRACTS["env_dust_devil_track"], root=name)
    validate_cute_glb(name, (CUTE_DIR / f"{name}.glb").read_bytes(), contract)


DUST = 1e-6  # Rounding differs a little between PCs; a real edit moves far more.


def _glb_parts(data: bytes) -> tuple[dict, list, list[tuple[int, np.ndarray]]]:
    """The description without its ranges, the ranges, and each accessor's numbers with their type."""
    jlen, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + jlen])
    body = data[28 + jlen:]
    ranges, numbers = [], []
    for accessor in doc["accessors"]:
        ranges.append([accessor.pop("min", []), accessor.pop("max", [])])
        view = doc["bufferViews"][accessor["bufferView"]]
        assert "byteStride" not in view and "sparse" not in accessor
        kind = accessor["componentType"]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[accessor["type"]]
        numbers.append((kind, np.frombuffer(body, {5126: "<f4", 5125: "<u4", 5123: "<u2"}[kind], accessor["count"] * width,
                                            view.get("byteOffset", 0) + accessor.get("byteOffset", 0))))
    return doc, ranges, numbers


def _same_model(a: bytes, b: bytes) -> bool:
    """Whole numbers and words must match exactly, decimals to within DUST."""
    (doc_a, ranges_a, numbers_a), (doc_b, ranges_b, numbers_b) = _glb_parts(a), _glb_parts(b)
    if doc_a != doc_b or len(a) - struct.unpack_from("<I", a, 12)[0] != len(b) - struct.unpack_from("<I", b, 12)[0]:
        return False
    for pair_a, pair_b in zip(ranges_a, ranges_b):
        for x, y in zip(pair_a, pair_b):
            if len(x) != len(y) or not np.allclose(x, y, rtol=0, atol=DUST):
                return False
    return all(np.allclose(x, y, rtol=0, atol=DUST) if kind == 5126 else np.array_equal(x, y)
               for (kind, x), (_, y) in zip(numbers_a, numbers_b))


def test_riverworks_rebuild_matches_shipped_files(tmp_path: Path) -> None:
    for build in cute_riverworks.MODELS:
        model = build()
        file = model.name + ".glb"
        model.write_glb(tmp_path / file)
        assert _same_model((tmp_path / file).read_bytes(), (CUTE_DIR / file).read_bytes()), file


@pytest.mark.parametrize("build", cute_dome_bench.MODELS + cute803_silk_skein.MODELS)
def test_bench_closed_and_repeatable(build, tmp_path: Path) -> None:
    model = build()
    path = tmp_path / (model.name + ".glb")
    model.write_glb(path)
    assert _same_model(path.read_bytes(), (CUTE_DIR / path.name).read_bytes())
    _check_closed(model, closed_chunks=True)


def _check_closed(model: MeshModel, *, closed_chunks: bool) -> None:
    for paints in model.parts.values():
        # Weld seam twins, including a change of color across one continuous surface.
        triangles = []
        for chunks in paints.values():
            for points, normals, faces in chunks:
                a, b, c = points[faces].transpose(1, 0, 2)
                cross = np.cross(b-a, c-a)
                assert (np.sum(cross*normals[faces].sum(1), axis=1) > 0).all()
                if closed_chunks:
                    assert np.sum(cross*a) > 0
                triangles.append(points[faces])
        verts = np.concatenate(triangles)
        ids = np.unique(verts.reshape(-1, 3).round(6), axis=0, return_inverse=True)[1].reshape(-1, 3)
        edges = np.stack((ids, np.roll(ids, 1, axis=1)), axis=-1).reshape(-1, 2)
        assert sorted(map(tuple, edges)) == sorted(map(tuple, edges[:, ::-1]))
        a, b, c = verts.transpose(1, 0, 2)
        assert np.sum(np.cross(b-a, c-a)*a) > 0  # Positive enclosed volume.


@pytest.mark.parametrize("crib", [False, True])
@pytest.mark.parametrize("damp", [False, True])
def test_bed_rebuild(crib: bool, damp: bool, tmp_path: Path) -> None:
    model = cute804_beds.bed(crib, damp)
    path = tmp_path / (model.name + ".glb")
    model.write_glb(path)
    assert _same_model(path.read_bytes(), (CUTE_DIR / path.name).read_bytes())
    # A bed's colors meet across one continuous surface.
    _check_closed(model, closed_chunks=False)


def test_tank_rebuild(tmp_path: Path) -> None:
    model, _ = cute_structures.build_structure("terrarium")
    path = tmp_path / "terrarium.glb"
    cute_structures.write_structure(model, path, .12)
    assert _same_model(path.read_bytes(), (CUTE_DIR / path.name).read_bytes())
    drawing = MeshModel("terrarium")
    cute804_tanks.furniture(drawing, bm.AMBER)
    # The end cuts and shell meet along a change of paint.
    _check_closed(drawing, closed_chunks=False)


def test_same_model_forgives_dust_only() -> None:
    data = (CUTE_DIR / "river_pipe.glb").read_bytes()
    jlen, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + jlen])

    def start(kind: int) -> int:
        accessor = next(a for a in doc["accessors"] if a["componentType"] == kind)
        return 28 + jlen + doc["bufferViews"][accessor["bufferView"]].get("byteOffset", 0)

    def nudged(by: float) -> bytes:
        out = bytearray(data)
        struct.pack_into("<f", out, start(5126), struct.unpack_from("<f", data, start(5126))[0] + by)
        return bytes(out)

    def ranged(by: float) -> bytes:
        def mutate(d: dict) -> None:
            next(a for a in d["accessors"] if "min" in a)["min"][0] += by
        return _rewrite_glb_json(data, mutate)

    swapped = bytearray(data)
    first, second = struct.unpack_from("<2I", data, start(5125))
    assert first != second
    struct.pack_into("<2I", swapped, start(5125), second, first)
    assert _same_model(data, data)
    assert _same_model(data, ranged(1e-9))
    assert not _same_model(data, nudged(0.001))
    assert not _same_model(data, ranged(0.001))
    assert not _same_model(data, bytes(swapped))
    assert not _same_model(data, _rewrite_glb_json(data, lambda d: d["nodes"][-1].update(name="other")))


def test_contracts_file_layout_and_completeness():
    raw_text = CONTRACTS_PATH.read_text(encoding="utf-8")
    loaded = json.loads(raw_text)
    keys = list(loaded.keys())
    assert len(keys) == 263
    assert {"smith_forge", "smith_anvil", "hardness_tester", "smith_pickaxe", "smith_hoe",
            "smith_watering_can", "smith_lantern"} <= set(keys)
    assert "gem_case" in keys
    assert "gem_carat_balance" in keys
    assert "gem_refractometer" in keys
    assert {"gem_wash_bowl", "gem_wheel"} <= set(keys)
    gems = json.loads((ROOT / "data/gems.json").read_text(encoding="utf-8"))["gems"]
    assert {f"gem_rough_{gem}" for gem in gems} == {key for key in keys if key.startswith("gem_rough_")}
    assert {f"gem_cut_{gem}" for gem in gems} == {key for key in keys if key.startswith("gem_cut_")}
    assert "operator_poncho" in keys
    assert {"skateboard", "kick_scooter", "electric_scooter", "trail_board", "golf_cart", "atv", "motorcycle", "mine_cart"} <= set(keys)
    assert keys == sorted(keys)
    assert set(ALLOWED_ROOT_DIFFS) <= set(keys)
    assert set(ALLOWED_PART_DIFFS) <= set(keys)
    assert set(ALLOWED_BOUNDS_DELTAS) <= set(keys)
    assert set(CREATURE_TOLERANCE) <= set(keys)
    assert set(ALLOWED_GLOW_DIFFS) <= set(keys)
    if OLD_DIR.exists():
        shared_now = {p.stem for p in OLD_DIR.glob("*.glb")} & {p.stem for p in CUTE_DIR.glob("*.glb")}
        assert shared_now <= set(keys)


@pytest.mark.parametrize("name", sorted(CONTRACTS))
def test_every_contract_has_cute_model_meeting_facts(name):
    cute_path = CUTE_DIR / f"{name}.glb"
    assert cute_path.exists(), f"Missing cute model for contract: {name}"
    validate_cute_glb(name, cute_path.read_bytes(), CONTRACTS[name])


@pytest.mark.parametrize("name", sorted(CONTRACTS))
def test_contract_matches_old_file_while_present(name):
    old_path = OLD_DIR / f"{name}.glb"
    if not old_path.exists():
        return
    validate_old_glb(name, old_path.read_bytes(), CONTRACTS[name])


def test_catches_wrong_size():
    name = "coffee_truck"
    contract = CONTRACTS[name]
    good = (CUTE_DIR / f"{name}.glb").read_bytes()

    def inflate_bounds(doc):
        for acc in doc["accessors"]:
            if "max" in acc and len(acc["max"]) == 3:
                acc["max"][1] += 1.5

    bad = _rewrite_glb_json(good, inflate_bounds)
    with pytest.raises(AssertionError):
        validate_cute_glb(name, bad, contract)

    # Also verify creature tolerance catches an oversized creature, and check_classic catches wrong bounds.
    creature_name = "curlyhair"
    creature_good = (CUTE_DIR / f"{creature_name}.glb").read_bytes()

    def inflate_creature(doc):
        for acc in doc["accessors"]:
            if "max" in acc and len(acc["max"]) == 3:
                acc["max"][1] += 10.0

    with pytest.raises(AssertionError):
        validate_cute_glb(creature_name, _rewrite_glb_json(creature_good, inflate_creature), CONTRACTS[creature_name])

    cup = MeshModel("coffee_cup")
    cup.add("cup", "#FFE5B9", ([(-2.5, 0.0, -2.5), (2.5, 9.5, 2.5), (0.0, 0.0, 0.0)],
                               [(0.0, 1.0, 0.0)] * 3, [(0, 1, 2)]))
    cup.add("glass", "#AEDADC", ([(0.0, 0.0, 0.0), (1.0, 1.0, 1.0), (0.0, 1.0, 0.0)],
                                 [(0.0, 1.0, 0.0)] * 3, [(0, 1, 2)]))
    with pytest.raises(AssertionError):
        check_classic(cup)


def test_catches_missing_part():
    name = "coffee_vendor"
    contract = CONTRACTS[name]
    good = (CUTE_DIR / f"{name}.glb").read_bytes()

    def drop_last_part(doc):
        doc["nodes"].pop()
        doc["nodes"][0]["children"] = list(range(1, len(doc["nodes"])))

    bad = _rewrite_glb_json(good, drop_last_part)
    with pytest.raises(AssertionError):
        validate_cute_glb(name, bad, contract)

    cup = MeshModel("coffee_cup")
    cup.add("cup", "#FFE5B9", ([(-2.5, 0.0, -2.5), (2.5, 9.0, 2.5), (0.0, 0.0, 0.0)],
                               [(0.0, 1.0, 0.0)] * 3, [(0, 1, 2)]))
    with pytest.raises(AssertionError):
        check_classic(cup)


def test_catches_renamed_part():
    name = "coffee_vendor"
    contract = CONTRACTS[name]
    good = (CUTE_DIR / f"{name}.glb").read_bytes()

    def rename_part(doc):
        doc["nodes"][1]["name"] = "wrong_joint_name"

    bad = _rewrite_glb_json(good, rename_part)
    with pytest.raises(AssertionError):
        validate_cute_glb(name, bad, contract)

    cup = MeshModel("coffee_cup")
    cup.add("cup", "#FFE5B9", ([(-2.5, 0.0, -2.5), (2.5, 9.0, 2.5), (0.0, 0.0, 0.0)],
                               [(0.0, 1.0, 0.0)] * 3, [(0, 1, 2)]))
    cup.add("lid_renamed", "#AEDADC", ([(0.0, 0.0, 0.0), (1.0, 1.0, 1.0), (0.0, 1.0, 0.0)],
                                       [(0.0, 1.0, 0.0)] * 3, [(0, 1, 2)]))
    with pytest.raises(AssertionError):
        check_classic(cup)


def test_grid_sizes_match_recorded_bounds():
    for name, contract in CONTRACTS.items():
        if "size_voxels" in contract:
            mesh = np.asarray(contract["max"], dtype=float) - np.asarray(contract["min"], dtype=float)
            want = GRID_WIDER_THAN_MESH.get(name, contract["size_voxels"])
            assert mesh.tolist() == pytest.approx(want), name


# Every script that takes its folder from build_models, found by its import.
OLD_FOLDER_SCRIPTS = sorted(
    p.name for p in VOXGEN.glob("*.py")
    if re.search(r"^from build_models import .*\bOUT\b", p.read_text(encoding="utf-8"), re.M)
    and not p.name.startswith("test_"))


def test_old_folder_scripts_are_found():
    assert {"build_maybe.py", "build_fuel.py", "build_rig.py", "build_substrates.py"} <= set(OLD_FOLDER_SCRIPTS)


@pytest.mark.parametrize("script", OLD_FOLDER_SCRIPTS)
def test_script_never_writes_contracted_models_into_assets(script, tmp_path, monkeypatch):
    fake_assets = tmp_path / "assets"
    (fake_assets / "voxels" / "source").mkdir(parents=True)
    monkeypatch.setattr(bm, "ASSETS", fake_assets)
    monkeypatch.setattr(bm, "OUT", fake_assets / "voxels")
    monkeypatch.setattr(sys, "argv", [script])
    runpy.run_path(str(VOXGEN / script), run_name="__main__")
    written = {p.stem for p in fake_assets.rglob("*") if p.suffix in (".glb", ".vox")}
    if not written:
        # A fully contracted set must still export the originals outside assets.
        outside = tmp_path / "export"
        monkeypatch.setattr(sys, "argv", [script, "--out", str(outside)])
        runpy.run_path(str(VOXGEN / script), run_name="__main__")
        exported = {p.stem for p in outside.glob("*.glb")}
        assert exported and exported <= set(CONTRACTS)
        assert not list(fake_assets.rglob("*.glb"))
    assert not written & set(CONTRACTS), sorted(written & set(CONTRACTS))


def test_out_argument_is_read_the_same_everywhere(tmp_path, monkeypatch):
    default = tmp_path / "default"
    assert bm.parse_out_arg([], default) == (default, False, [])
    for args in (["--out", "x"], ["--out=x"]):
        assert bm.parse_out_arg(args, default) == (Path("x"), True, [])
    assert bm.parse_out_arg(["--preview", "--out=x"], default, ("--preview",)) == (Path("x"), True, ["--preview"])
    for args in (["--out"], ["--out="], ["--out", "--preview"], ["--uot=x"], ["x"]):
        with pytest.raises(SystemExit) as stop:
            bm.parse_out_arg(args, default, ("--preview",))
        assert stop.value.code
    assert bm.parse_out_arg(["name:0.2"], default, None) == (default, False, ["name:0.2"])

    monkeypatch.setattr(bm, "OUT", default)
    for module in (build_coffee, build_fuel, build_maybe, build_rig, build_river_pump):
        monkeypatch.setattr(module, "OUT", default)
    for module in (bm, build_coffee, build_fuel, build_maybe, build_new_sheets, build_rig, build_river_pump):
        with pytest.raises(SystemExit) as stop:
            module.main(["--uot=x"])
        assert stop.value.code, module.__name__
    # Only build_new_sheets takes plain words; elsewhere a forgotten `--out` must stop the script.
    for module in (bm, build_coffee, build_fuel, build_maybe, build_rig, build_river_pump):
        with pytest.raises(SystemExit) as stop:
            module.main(["some_folder"])
        assert stop.value.code, module.__name__
    assert not default.exists()


def test_generators_skip_contracted_by_default_and_write_outside_assets(tmp_path, monkeypatch, capsys):
    fake_assets = tmp_path / "assets"
    fake_voxels = fake_assets / "voxels"
    outside = tmp_path / "outside_export"

    monkeypatch.setattr(bm, "ASSETS", fake_assets)
    monkeypatch.setattr(bm, "OUT", fake_voxels)
    monkeypatch.setattr(build_coffee, "OUT", fake_voxels)
    monkeypatch.setattr(build_fuel, "OUT", fake_voxels)
    monkeypatch.setattr(build_rig, "OUT", fake_voxels)
    monkeypatch.setattr(build_river_pump, "OUT", fake_voxels)

    # 1. build_rig: all three now have contracts.
    build_rig.main([])
    out_text = capsys.readouterr().out
    assert "well_rig" in out_text and "well_gauge" in out_text
    assert not (fake_voxels / "well_rig.glb").exists()
    assert not (fake_voxels / "well_gauge.glb").exists()
    assert not (fake_voxels / "well_pipe.glb").exists()
    assert not (fake_voxels / "source" / "well_pipe.vox").exists()

    # Even with explicit --out inside assets/, contracted models remain skipped.
    inside_sub = fake_assets / "other_sub"
    build_rig.main(["--out", str(inside_sub)])
    assert not (inside_sub / "well_rig.glb").exists()
    assert not (inside_sub / "well_pipe.glb").exists()

    # With --out outside assets/, contracted models are written too.
    rig_ext = outside / "rig"
    build_rig.main(["--out", str(rig_ext)])
    assert (rig_ext / "well_rig.glb").exists()
    assert (rig_ext / "well_gauge.glb").exists()
    assert (rig_ext / "well_pipe.glb").exists()
    assert (rig_ext / "source" / "well_pipe.vox").exists()

    # `--out=DIR` does the same, and build_maybe writes its robot only out there.
    build_rig.main([f"--out={outside / 'rig2'}"])
    assert (outside / "rig2" / "well_rig.glb").exists()
    build_maybe.main([f"--out={outside / 'maybe'}"])
    assert (outside / "maybe" / "maybe_robot.glb").exists()
    assert (outside / "maybe" / "maybe_shed.glb").exists()
    capsys.readouterr()

    # 2. build_fuel: only the dipstick and prover can are uncontracted.
    fuel_default = fake_assets / "voxels_fuel"
    monkeypatch.setattr(build_fuel, "OUT", fuel_default)
    build_fuel.main([])
    fuel_text = capsys.readouterr().out
    assert "fuel_can" in fuel_text
    assert not (fuel_default / "fuel_can.glb").exists()
    for kept in ("fuel_dipstick", "prover_can"):
        assert (fuel_default / f"{kept}.glb").exists(), kept
    fuel_ext = outside / "fuel"
    build_fuel.main(["--out", str(fuel_ext)])
    for name in ("fuel_can", "bram_fuel_stand", "farm_fuel_tank", "farm_fuel_pump"):
        assert not (fuel_default / f"{name}.glb").exists()
        assert (fuel_ext / f"{name}.glb").exists()

    # 3. build_river_pump: skips both contracted models by default, writes outside assets/.
    pump_default = fake_assets / "voxels_pump"
    monkeypatch.setattr(build_river_pump, "OUT", pump_default)
    build_river_pump.main([])
    pump_text = capsys.readouterr().out
    assert "river_pump_house" in pump_text and "river_pump_wheel" in pump_text
    assert not (pump_default / "river_pump_house.glb").exists()
    assert not (pump_default / "river_pump_wheel.glb").exists()
    pump_ext = outside / "pump"
    build_river_pump.main(["--out", str(pump_ext)])
    assert (pump_ext / "river_pump_house.glb").exists()
    assert (pump_ext / "river_pump_wheel.glb").exists()

    # 4. build_coffee: export() and main() skip all 5 contracted coffee models unless outside assets/.
    coffee_default = fake_assets / "voxels_coffee"
    monkeypatch.setattr(build_coffee, "OUT", coffee_default)
    build_coffee.main([])
    coffee_text = capsys.readouterr().out
    for cname in ("coffee_truck", "coffee_wheel", "coffee_vendor", "coffee_cup", "coffee_stop"):
        assert cname in coffee_text
        assert not (coffee_default / f"{cname}.glb").exists()
    coffee_ext = outside / "coffee"
    build_coffee.export(build_coffee.coffee_cup(), out=coffee_ext)
    assert (coffee_ext / "coffee_cup.glb").exists()
    assert (coffee_ext / "sheets" / "coffee_cup.txt").exists()

    # 5. build_new_sheets: skips contracted sheet unless --out is outside assets/, writes uncontracted sheet.
    sheets_default = fake_assets / "voxels_sheets"
    monkeypatch.setattr(bm, "OUT", sheets_default)
    with pytest.raises(SystemExit) as exc:
        build_new_sheets.main(["env_ventifact_rock", "zone_aquifer_walkway"])
    assert exc.value.code == 0
    sheets_text = capsys.readouterr().out
    assert "SKIP env_ventifact_rock" in sheets_text
    assert not (sheets_default / "env_ventifact_rock.glb").exists()
    assert (sheets_default / "zone_aquifer_walkway.glb").exists()

    sheets_ext = outside / "sheets"
    with pytest.raises(SystemExit) as exc2:
        build_new_sheets.main(["env_ventifact_rock", "--out", str(sheets_ext)])
    assert exc2.value.code == 0
    assert (sheets_ext / "env_ventifact_rock.glb").exists()

    # 6. build_models: skips contracted entries by default, writes uncontracted entries, writes all outside assets/.
    models_default = fake_assets / "voxels_models"
    monkeypatch.setattr(bm, "OUT", models_default)
    subset = [
        (bm.tarantula_exuvia, 0.1),
        (bm.mug_ring, 0.025),
        (bm.aud1t, 0.2),
    ]
    monkeypatch.setattr(bm, "MODELS", subset)
    bm.main([])
    models_text = capsys.readouterr().out
    assert "aud1t" in models_text
    assert not (models_default / "aud1t.glb").exists()
    assert "mug_ring" in models_text
    assert not (models_default / "mug_ring.glb").exists()
    assert (models_default / "tarantula_exuvia.glb").exists()

    models_ext = outside / "models"
    bm.main(["--out", str(models_ext)])
    assert (models_ext / "aud1t.glb").exists()
    assert (models_ext / "mug_ring.glb").exists()
    assert (models_ext / "tarantula_exuvia.glb").exists()


def test_check_classic_works_for_cute_generators():
    import cute395_river_pump_wheel
    import cute425_coffee_cup

    check_classic(cute425_coffee_cup.coffee_cup())
    check_classic(cute395_river_pump_wheel.river_pump_wheel())


def test_skein_rejects_unknown_names() -> None:
    with pytest.raises(SystemExit) as stop:
        cute803_silk_skein.main(["missing"])
    assert stop.value.code != 0


def test_marmalade_rejects_unknown_names() -> None:
    with pytest.raises(SystemExit) as stop:
        shop.main(["missing"])
    assert stop.value.code != 0


@pytest.mark.parametrize("name", sorted(shop.MODELS))
def test_marmalade_rebuild(name: str, tmp_path: Path) -> None:
    target = tmp_path / (name + ".glb")
    shop.MODELS[name]().write_glb(target)
    old, new = (CUTE_DIR / target.name).read_bytes(), target.read_bytes()
    docs = [inspect_glb_bytes(data)["doc"] for data in (old, new)]
    for a, b in zip(*(doc["accessors"] for doc in docs), strict=True):
        arrays = []
        for doc, data, acc in zip(docs, (old, new), (a, b)):
            view = doc["bufferViews"][acc["bufferView"]]
            start = 28 + struct.unpack_from("<I", data, 12)[0] + view["byteOffset"]
            dtype = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[acc["componentType"]]
            arrays.append(np.frombuffer(data[start:start+view["byteLength"]], dtype))
        if a["componentType"] == 5126:
            np.testing.assert_allclose(*arrays, atol=1e-5, rtol=0)
            for key in ("min", "max"):
                np.testing.assert_allclose(a.pop(key, []), b.pop(key, []), atol=1e-5, rtol=0)
        else:
            np.testing.assert_array_equal(*arrays)
    assert docs[0] == docs[1]


@pytest.mark.parametrize("name", sorted(shop.MODELS))
def test_marmalade_closed_surfaces(name: str) -> None:
    from collections import Counter

    for part, paints in shop.MODELS[name]().parts.items():
        # Weld across paint boundaries. Each edge must return in reverse.
        edges: Counter = Counter()
        volume = 0.0
        for chunks in paints.values():
            for points, normals, faces in chunks:
                assert np.allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-5)
                xyz = points.astype("<f4")
                vertices = list(map(tuple, xyz))
                for a, b, c in faces:
                    edges.update([(vertices[a], vertices[b]), (vertices[b], vertices[c]), (vertices[c], vertices[a])])
                tri = xyz[faces]
                volume += np.sum(tri[:, 0] * np.cross(tri[:, 1], tri[:, 2])) / 6
        assert volume > 0 and all(edges[b, a] == n for (a, b), n in edges.items()), part
