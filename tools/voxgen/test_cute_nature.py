"""Checks for the cuter nature models (cute_nature.py, build_cute_nature.py)."""
import ast
import hashlib
import json
import struct
import subprocess
from pathlib import Path

import numpy as np
import pytest

import build_cute_nature as bcn
import cute_nature as cn
from cute_props import PROPS

ROOT = Path(__file__).resolve().parents[2]
CONTRACTS = json.loads((Path(__file__).resolve().parent / "model_contracts.json").read_text(encoding="utf-8"))
SEASON = ("_mossy", "_rain", "_snow", "_overrun")


def contract_bounds(name):
    contract = CONTRACTS[name]
    return tuple(contract["min"]) + tuple(contract["max"])


@pytest.fixture(scope="module")
def bases():
    return {name: cn.base_model(name)[0] for name in cn.NATURE}


def emit_voxels(model):
    return {p: v for p, v in model.voxels.items() if v[0].startswith("emit_")}


def glass_cells(model):
    return {p: part for p, (part, _) in model.voxels.items() if part in model.glass_parts}


def existing_cute_names():
    """Names build_cute.py already owns: its 357 model list, plus tractor_wide.

    build_cute.py adds tractor_wide whenever the list contains tractor.
    """
    listed = ROOT / "docs" / "design" / "cute_look_357" / "after" / "models.txt"
    names = {Path(line.strip()).stem for line in listed.read_text(encoding="utf-8").splitlines() if line.strip()}
    if "tractor" in names:
        names.add("tractor_wide")
    return names


def test_every_nature_model_resolves(bases):
    assert len(set(cn.NATURE)) == len(cn.NATURE)
    assert set(bases) == set(cn.NATURE)
    for name, model in bases.items():
        assert model.name == name and model.voxels
        assert not name.endswith(SEASON)


def cute_structure_names():
    """Slice 359's STRUCTURES, read from its branch; None when that ref is not fetched."""
    try:
        source = subprocess.run(
            ["git", "show", "origin/feat/cute-structures:tools/voxgen/cute_structures.py"],
            cwd=ROOT, capture_output=True, text=True, encoding="utf-8", check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return None
    for node in ast.parse(source).body:
        if isinstance(node, ast.Assign) and any(getattr(t, "id", None) == "STRUCTURES" for t in node.targets):
            return set(ast.literal_eval(node.value))
    return None


def test_names_are_disjoint_from_build_cute():
    owned = existing_cute_names()
    assert owned
    assert not set(cn.NATURE) & owned


def test_names_are_disjoint_from_cute_structures():
    structures = cute_structure_names()
    if structures is None:
        pytest.skip("origin/feat/cute-structures not available")
    assert structures
    assert not set(cn.NATURE) & structures


def test_cutify_keeps_bounds_and_does_not_split(bases):
    for name, model in bases.items():
        if name in cn.HEROES:
            continue
        cute = cn.cutify(model)
        assert cute.bounds() == model.bounds(), name
        assert cute.offset == model.offset and cute.glass_parts == model.glass_parts, name
        assert emit_voxels(model).items() <= cute.voxels.items(), name
        assert glass_cells(cute) == glass_cells(model), name
        assert cn._components(set(cute.voxels)) <= cn._components(set(model.voxels)), name
        for part, color in cute.voxels.values():
            if not cn.protected_part(cute, part):
                assert color in cn.PALETTE, (name, color)


def test_full_build_keeps_bounds_lit_and_glass(bases):
    for name in cn.NATURE:
        model, scale = cn.build_nature(name)
        base = bases[name]
        assert scale == cn.base_model(name)[1]
        assert model.name == name and model.offset == base.offset, name
        assert model.bounds() == base.bounds(), name
        assert model.glass_parts == base.glass_parts, name
        assert model.hidden_parts == base.hidden_parts, name
        assert emit_voxels(base).items() <= model.voxels.items(), name
        assert glass_cells(model) == glass_cells(base), name
        for part, color in model.voxels.values():
            if not cn.protected_part(model, part):
                assert color in cn.PALETTE, (name, color)


def test_build_is_deterministic(bases):
    for name in ("crop_stage_3", "ore_fissure", "env_layered_outcrop", "polar_ice_spire"):
        first, scale = cn.build_nature(name)
        second, scale2 = cn.build_nature(name)
        assert scale == scale2
        assert list(first.voxels.items()) == list(second.voxels.items())
        assert bases[name].voxels  # the base object was not emptied


def test_cutify_is_pure(bases):
    model = bases["env_ventifact_rock"]
    snapshot = dict(model.voxels)
    cn.cutify(model)
    assert model.voxels == snapshot


def test_heroes_change_the_shape_and_stay_one_piece(bases):
    for name in cn.HEROES:
        base = bases[name]
        hero = cn.build_hero(base)
        built, _ = cn.build_nature(name)
        assert list(hero.voxels.items()) == list(built.voxels.items())
        assert hero.bounds() == base.bounds()
        assert set(hero.voxels) != set(base.voxels)
        assert cn._components(set(hero.voxels)) == 1


def _count(model, color):
    return sum(c == color for _, c in model.voxels.values())


def test_crop_stages_stay_readable():
    stages = [cn.build_nature(f"crop_stage_{i}")[0] for i in range(4)]
    heights = [m.bounds()[1][1] - m.bounds()[0][1] for m in stages]
    assert heights[0] < heights[1] < heights[2] < heights[3]
    honey = [_count(m, cn.HONEY) for m in stages]
    assert honey[0] == 0 and honey[1] == 0
    assert honey[3] > honey[2] > 0
    assert _count(stages[0], cn.SAGE) > 0
    assert _count(stages[3], cn.SAGE) > _count(stages[1], cn.SAGE)
    wilt, _ = cn.build_nature("crop_stage_wilted")
    assert _count(wilt, cn.HONEY) == 0
    assert _count(wilt, cn.SAGE) < _count(stages[3], cn.SAGE)
    top = max(y for _, y, _ in wilt.voxels)
    side = [y for x, y, z in wilt.voxels if x >= wilt.bounds()[1][0] - 2]
    assert side and min(side) <= top - 3


def test_tubers_fruit_then_wilt():
    young, _ = cn.build_nature("tuber_stage_0")
    mature, _ = cn.build_nature("tuber_stage_3")
    wilt, _ = cn.build_nature("tuber_stage_wilted")
    assert _count(mature, cn.HONEY) > _count(young, cn.HONEY) > 0
    assert mature.bounds()[1][0] - mature.bounds()[0][0] > mature.bounds()[1][1] - mature.bounds()[0][1]
    assert _count(wilt, cn.HONEY) == 0
    assert _count(wilt, cn.CLAY) + _count(wilt, cn.GROUND) > _count(wilt, cn.SAGE)


@pytest.mark.parametrize("name", [f"{s}_stage_{i}" for s in ("crop", "tuber") for i in (1, 2, 3)])
def test_grown_heroes_are_not_flat(name):
    # bounds() is pinned to the shipped box, so measure the sculpted voxels themselves:
    # a flat disc plus a one-voxel spike has few layers and almost nothing up top.
    model, _ = cn.build_nature(name)
    ys = [y for _, y, _ in model.voxels]
    assert len(set(ys)) >= 3, name
    middle = (min(ys) + max(ys)) / 2
    assert sum(y > middle for y in ys) >= 0.15 * len(ys), name


def test_plants_have_round_fruit_or_flowers():
    shrub, _ = cn.build_nature("bitterberry_shrub")
    poppy, _ = cn.build_nature("plateau_poppy")
    assert _count(shrub, cn.HONEY) > 0 and _count(shrub, cn.ORANGE) > 0
    assert _count(poppy, cn.HONEY) > _count(poppy, cn.INK) > 0
    moss, _ = cn.build_nature("env_greenhouse_moss_patch")
    dormant, _ = cn.build_nature("env_greenhouse_moss_patch_dormant")
    assert _count(moss, cn.SAGE) > _count(dormant, cn.SAGE)
    assert _count(dormant, cn.CREAM) > _count(moss, cn.CREAM)


def test_crystals_keep_their_glow(bases):
    for name in ("ore_fissure", "cavern_crystal_grotto"):
        built, _ = cn.build_nature(name)
        assert emit_voxels(bases[name]) == {p: v for p, v in emit_voxels(built).items() if p in bases[name].voxels}
        assert emit_voxels(bases[name]).items() <= built.voxels.items()
        assert any(part.startswith("emit_") for part, _ in built.voxels.values())


@pytest.mark.parametrize("name", cn.ORE_CLUSTER_NAMES)
def test_ore_clusters_glow_in_their_real_shapes(name, tmp_path):
    """The cluster meshes come from ORE_SPECS, not from the voxel guide, so read the written file."""
    model, _ = cn.build_nature(name)
    target = tmp_path / f"{name}.glb"
    cn.write_nature(model, target, 0.12)
    data = target.read_bytes()
    length, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + length])
    verts = {}
    emissive = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            count = doc["accessors"][prim["attributes"]["POSITION"]]["count"]
            verts[node["name"]] = verts.get(node["name"], 0) + count
            glows = "emissiveFactor" in doc["materials"][prim["material"]]
            emissive.setdefault(node["name"], set()).add(glows)
    gems, stumps = cn.ORE_SPECS[name][3], cn.ORE_SPECS[name][4]
    assert verts["emit_crystals"] == 42 * len(gems)  # six faces: one quad and one triangle fan each
    assert verts["stumps"] == 30 * len(stumps)
    assert emissive["emit_crystals"] == {True}
    assert emissive["rock"] == {False} and emissive["stumps"] == {False}


def test_output_refuses_shipped_assets(tmp_path):
    shipped = ROOT / "assets" / "voxels"
    before = sorted(p.name for p in shipped.iterdir())
    for bad in (shipped, shipped / "sub"):
        with pytest.raises(SystemExit):
            bcn.main(["crop_stage_0", "--out", str(bad)])
    assert sorted(p.name for p in shipped.iterdir()) == before
    assert not (shipped / "sub").exists()
    bcn.main(["crop_stage_0", "--out", str(tmp_path)])
    assert (tmp_path / "crop_stage_0.glb").stat().st_size > 0


def glb_bounds(path):
    data = Path(path).read_bytes()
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


@pytest.mark.parametrize("name", cn.NATURE)
def test_committed_glb_bounds_match_shipped(name):
    cute = ROOT / "assets" / "voxels_cute" / (name + ".glb")
    assert cute.exists(), name
    assert glb_bounds(cute) == pytest.approx(contract_bounds(name), abs=1e-5)


def assert_same_geometry(first, second):
    """Compare mesh data numerically so libm rounding differences are harmless."""
    def unpack(path):
        data = path.read_bytes()
        length, = struct.unpack_from("<I", data, 12)
        doc = json.loads(data[20:20 + length])
        arrays = []
        for acc in doc["accessors"]:
            view = doc["bufferViews"][acc["bufferView"]]
            start = 28 + length + view["byteOffset"] + acc.get("byteOffset", 0)
            dtype = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[acc["componentType"]]
            size = {"VEC3": 3, "SCALAR": 1}[acc["type"]]
            arrays.append(np.frombuffer(data, dtype, acc["count"] * size, start))
            for key in ("min", "max"):
                if key in acc:
                    arrays.append(np.asarray(acc.pop(key)))
        return doc, arrays

    a, left = unpack(first)
    b, right = unpack(second)
    assert a == b
    for x, y in zip(left, right, strict=True):
        if x.dtype.kind == "f":
            np.testing.assert_allclose(x, y, atol=1e-5, rtol=1e-6)
        else:
            np.testing.assert_array_equal(x, y)


CROP_MODELS = [f"{kind}_stage_{stage}" for kind in ("crop", "pod", "reed", "vine", "tuber")
               for stage in ("0", "1", "2", "3", "wilted")]


@pytest.mark.parametrize("name", CROP_MODELS)
def test_shipped_crop_is_the_present_build(name, tmp_path):
    """A changed crop must be rebuilt, and built from its own sculpt.

    Only the wilted tuber is still a cute_props.py model."""
    assert (name in PROPS) == (name == "tuber_stage_wilted")
    shipped = ROOT / "assets/voxels_cute" / (name + ".glb")
    bcn.main([name, "--out", str(tmp_path / "tool")])
    assert_same_geometry(tmp_path / "tool" / shipped.name, shipped)
    if name not in PROPS:
        # Straight from the sculpt, so a detour in the build tool shows too.
        model, _ = cn.build_nature(name)
        cn.write_nature(model, tmp_path / shipped.name, bevel=0.12)
        assert_same_geometry(tmp_path / shipped.name, shipped)


@pytest.mark.parametrize("name", cn.NATURE)
def test_export_bounds_and_determinism(name, tmp_path):
    first, second = tmp_path / "first", tmp_path / "second"
    bcn.main([name, "--out", str(first)])
    bcn.main([name, "--out", str(second)])
    filename = name + ".glb"
    assert_same_geometry(first / filename, second / filename)
    assert_same_geometry(first / filename, ROOT / "assets/voxels_cute" / filename)
    assert glb_bounds(first / filename) == pytest.approx(contract_bounds(name), abs=1e-5)


@pytest.mark.parametrize("name", cn.NATURE)
def test_export_parts_and_geometry(name):
    model, _ = cn.build_nature(name)
    expected = set(emit_voxels(model).values())
    data = (ROOT / "assets/voxels_cute" / (name + ".glb")).read_bytes()
    length, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20 + length])
    emitted = set()
    emit_indices = 0
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            if node["name"].startswith("emit_"):
                mat = doc["materials"][prim["material"]]
                assert any(mat["emissiveFactor"])
                emitted.add((node["name"], "#" + mat["name"].removeprefix("emit_")))
                emit_indices += doc["accessors"][prim["indices"]]["count"]
            for attr in ("POSITION", "NORMAL"):
                acc = doc["accessors"][prim["attributes"][attr]]
                view = doc["bufferViews"][acc["bufferView"]]
                offset = 28 + length + view["byteOffset"] + acc.get("byteOffset", 0)
                values = np.frombuffer(data, "<f4", 3 * acc["count"], offset).reshape(-1, 3)
                assert np.isfinite(values).all()
                if attr == "NORMAL":
                    assert np.allclose(np.linalg.norm(values, axis=1), 1, atol=1e-5)
    assert emitted == expected
    if name in cn.GEMS and expected:
        # Each crystal has six side quads and six crown triangles.
        assert emit_indices == cn.gem_count(name) * (6 * 2 + 6) * 3


@pytest.mark.parametrize("name", cn.NATURE)
def test_committed_glb_is_not_a_copy_of_shipped(name):
    cute = (ROOT / "assets" / "voxels_cute" / (name + ".glb")).read_bytes()
    assert hashlib.sha256(cute).hexdigest() != CONTRACTS[name]["sha256"], name
