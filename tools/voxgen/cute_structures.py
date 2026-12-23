"""Toy machinery in the shipped models’ coordinate systems.

build_cute_structures.py builds the STRUCTURES names, which build_cute.py skips.
Slice 357 owns tractor and tractor_wide through build_cute.py and cute_tractor.
"""
from __future__ import annotations

from itertools import groupby
from collections import deque
from functools import lru_cache

import numpy as np
from cute_mesh_glb import MeshModel, superquadric, tube
from voxbevel import bevel_geometry

import build_models as bm
import cute_basalt
import cute_landing
import cute_survey
import cute_terrain
from voxlib import Model, hex_rgb

STRUCTURES = (
    "scatter_pebbles_cluster", "field_survey_tripod", "steering_encoder_jig",
    "bram_bay", "drop_pod", "aud1t", "relay_mast",
    "geodesic_lab", "dome_room", "dome_bench", "cal_station", "dome_hvac_chiller",
    "cal_pad_sign", "water_cistern", "solar_array_skid", "twin_column_air_dryer",
    "portable_core_drill", "px1_rotary_table", "seismic_thumper", "rover_docking_pad",
    "ore_sorting_skip", "plateau_weather_mast", "irrigation_junction", "harvest_crate",
    "shipping_pallet", "terrarium", "env_wind_sock_mast",
    *cute_landing.SCULPTS,
    *cute_survey.SCULPTS,
    *cute_basalt.SCULPTS,
    *cute_terrain.SCULPTS,
)

CREAM, SAGE, CLAY, ORANGE = "#FFE4AC", "#A8BE78", "#CD8065", "#FF8748"
TEAL, CELL, INK, YELLOW = "#4DDFCB", "#355E70", "#303447", "#FFC857"
PORTHOLE = "#A9E6DC"
PALETTE = frozenset({CREAM, SAGE, CLAY, ORANGE, TEAL, CELL, INK, YELLOW, PORTHOLE})

PAINT = {
    "water_cistern": {
        "#1D222B": INK, "#2E3844": CLAY, "#4A607A": SAGE,
        "#6C7A89": CREAM, "#D9A13B": ORANGE,
    },
    "dome_hvac_chiller": {
        "#14181D": INK, "#1D222B": SAGE, "#3A4150": CELL,
        "#6B7078": CREAM, "#C86D3B": ORANGE,
    },
    "solar_array_skid": {
        "#1D222B": INK, "#243B55": CELL, "#2E3844": SAGE,
        "#6C7A89": CREAM, "#A8422B": ORANGE, "#D9A13B": YELLOW,
    },
    "twin_column_air_dryer": {
        "#1D222B": INK, "#2E3844": SAGE, "#3B5978": PORTHOLE,
        "#8D99AE": CLAY, "#D4DAE0": CREAM, "#D9A13B": ORANGE,
    },
    "portable_core_drill": {
        "#1D222B": INK, "#2E3844": CELL, "#4A607A": SAGE,
        "#6C7A89": CREAM, "#C84B31": ORANGE, "#D9A13B": YELLOW,
    },
    "plateau_weather_mast": {
        "#1D222B": INK, "#2E3844": SAGE, "#8D99AE": TEAL,
        "#D9A13B": YELLOW, "#EBF0F5": CREAM,
    },
    # Round 3. Each shipped material maps to one cute colour; shadow borders
    # that are the whole read of a small prop become the body colour.
    "geodesic_lab": {
        "#4A5262": CREAM, "#3A4150": SAGE, "#3F4756": CREAM, "#6B7078": CREAM,
        "#2F3540": CREAM, "#14181D": INK, "#1D222B": INK,
    },
    "drop_pod": {
        "#E85D25": ORANGE, "#C94E1E": ORANGE, "#4F5D73": CREAM, "#2A211C": CLAY,
        "#3A2A20": CLAY, "#3A4150": INK, "#1D222B": INK,
    },
    "bram_bay": {
        "#8A857A": CREAM, "#5A3A2A": CREAM, "#6B4A2A": CLAY, "#8A4A2A": CREAM,
        "#6E3A22": CLAY, "#6B4A3A": CREAM, "#553A2E": CLAY, "#8C8C8C": CREAM,
        "#707070": CLAY, "#8B6A3F": SAGE, "#8C96A6": SAGE, "#D99B78": CREAM,
        "#2B3C65": SAGE, "#6B3F1F": INK, "#B0392B": ORANGE, "#2A3A40": TEAL,
        "#1D222B": INK,
    },
    "relay_mast": {
        "#526075": CREAM, "#5C6067": SAGE, "#E1E8F0": CREAM, "#C48F2B": YELLOW,
        "#1D222B": INK,
    },
    "aud1t": {"#F0F4F8": CREAM, "#D8DEE6": CREAM, "#1D222B": INK},
    "cal_pad_sign": {"#3A4150": CREAM, "#6B7078": SAGE, "#1D222B": CREAM},
    "px1_rotary_table": {
        "#4A607A": SAGE, "#6C7A89": CREAM, "#2E3844": SAGE, "#B8C4CE": CREAM,
        "#D9A13B": YELLOW, "#1D222B": INK,
    },
    "ore_sorting_skip": {
        "#4A607A": SAGE, "#6C7A89": CREAM, "#2E3844": CREAM, "#8E3522": CLAY,
        "#2A8F85": TEAL, "#6EC8BE": TEAL, "#1D222B": SAGE,
    },
    "seismic_thumper": {
        "#6C7A89": SAGE, "#2E3844": CREAM, "#E5B53B": YELLOW, "#D9A13B": ORANGE,
        "#1D222B": SAGE,
    },
    "rover_docking_pad": {
        "#2E3844": SAGE, "#6C7A89": CREAM, "#E5B53B": YELLOW, "#D9A13B": ORANGE,
        "#A8422B": CLAY, "#1D222B": INK,
    },
    "irrigation_junction": {
        "#4A607A": SAGE, "#6C7A89": CREAM, "#2E3844": CREAM, "#D9A13B": YELLOW,
        "#1D222B": SAGE,
    },
    "harvest_crate": {
        "#E85D25": ORANGE, "#B54414": ORANGE, "#2E3844": CREAM, "#D9A13B": YELLOW,
        "#F2C96B": YELLOW, "#1D222B": SAGE,
    },
    "shipping_pallet": {
        "#8C6742": CREAM, "#6B4D30": CLAY, "#2E3844": SAGE, "#1D222B": INK,
    },
    "dome_room": {
        "#4A5262": CREAM, "#3A4150": SAGE, "#6B7078": SAGE, "#3F4756": CREAM,
        "#62676F": CLAY, "#2F3540": INK, "#8C96A6": YELLOW, "#1D222B": INK,
    },
    "dome_bench": {
        "#9AA0A8": CREAM, "#4F5D73": SAGE, "#3A4150": SAGE, "#5A5F68": CLAY,
    },
    "cal_station": {
        "#D4D9DE": CREAM, "#8C96A6": CREAM, "#4F5D73": SAGE, "#8B6A3F": CLAY,
        "#E2E8F0": CREAM, "#C9962E": YELLOW, "#1D222B": INK,
    },
    "terrarium": {
        "#1D222B": CREAM, "#3B2314": CLAY, "#5A3A22": CLAY, "#634E3A": CLAY,
        "#8A6A4A": YELLOW, "#8C96A6": CREAM, "#D4D9DE": CREAM, "#6B5A4A": SAGE,
        "#2E5A6B": TEAL,
    },
}

LAMPS = {"cal_station"}  # the other DRESS models place their own lamps
DETAIL_PARTS = {"porthole", "cute_lamp", "emit_cute_lamp"}

NEIGHBOURS = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
PLUS = ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1))  # 3x3 minus corners


# --- base models -----------------------------------------------------------
@lru_cache(maxsize=1)
def _index() -> dict[str, tuple]:
    """Structure name -> (build function, voxel size in metres)."""
    wanted, found = set(STRUCTURES), {}
    for build, voxel_m in bm.MODELS:
        name = build().name
        if name in wanted and name not in found:
            found[name] = (build, voxel_m)
    # The scatter sheet is outside the main build_models registry.
    colors = dict(M1=SAGE, M2=CREAM, M3=CLAY, B1=YELLOW, T1=TEAL, T2=CREAM, T3=SAGE, S=INK)
    found["env_wind_sock_mast"] = (lambda: bm.prop_sheet("env_wind_sock_mast", colors), 3 / 16)
    for name, scale in cute_survey.SHEET_SCALES.items():
        found[name] = (lambda n=name: cute_survey.source_model(n), scale)
    for name in cute_landing.SOURCE_LIGHTS:
        found[name] = (lambda n=name: cute_landing.source_model(bm.OUT / "source", n), .2)
    return found


def base_model(name: str) -> tuple[Model, float]:
    """The shipped model (border_lit applied, as in build_cute.py) and its voxel size."""
    build, voxel_m = _index()[name]
    model = build()
    if model.name not in bm.BORDER_SKIP:
        model.border_lit(bm.SHADOW, bm.BORDER_MAX_PART_VOXELS)
    return model, voxel_m


def build_structure(name: str) -> tuple[Model, float]:
    model, voxel_m = base_model(name)
    if name in DRESS or name in HEROES:
        return build_hero(model), voxel_m
    model = add_details(cutify(model))
    if name == "dome_bench":
        _round_top(model, 2)
    elif name == "cal_station":
        # The reference standard shares its part with several separate tools.
        # Trim two front-edge columns (min z, the -Z face) to soften the silhouette.
        front_z = model.bounds()[0][2]
        for x in (-7, -3):
            for y in range(1, 6):
                model.clear(x, y, front_z)
    return model, voxel_m


def copy_model(model: Model) -> Model:
    out = Model(model.name, model.offset)
    out.voxels = dict(model.voxels)
    out.glass_parts = set(model.glass_parts)
    out.hidden_parts = set(model.hidden_parts)
    out.border_protect = set(model.border_protect)
    return out


def protected_part(model: Model, part: str) -> bool:
    return part.startswith("emit_") or part in model.glass_parts


# --- palette ---------------------------------------------------------------
def classify(h: str) -> str:
    """A cute-palette colour for a hex that has no explicit material row."""
    r, g, b = hex_rgb(h)
    mx = max(r, g, b)
    if mx < 50:
        return INK
    if r > 180 and g > 140 and b < 120:
        return YELLOW
    if r > g + 30 and r > b + 30 and r > 140:
        return ORANGE
    if r > g + 20 and r > b + 20 and r > 90:
        return CLAY
    if g > r and b > r and mx > 80:
        return TEAL if mx > 150 else CELL
    if g >= r and g >= b and mx > 90:
        return SAGE
    if mx > 165:
        return CREAM
    if mx > 100:
        return SAGE
    return INK


@lru_cache(maxsize=None)
def remap_color(h: str, name: str = "") -> str:
    paint = PAINT.get(name, {})
    key = h.upper()
    if key in paint:
        return paint[key]
    return classify(key)


def recolor(model: Model) -> None:
    for pos, (part, color) in model.voxels.items():
        if not protected_part(model, part):
            model.voxels[pos] = (part, remap_color(color, model.name))


def _add(p, d, k=1):
    return (p[0] + d[0] * k, p[1] + d[1] * k, p[2] + d[2] * k)


def _components(cells: set) -> int:
    seen, count = set(), 0
    for start in sorted(cells):
        if start in seen:
            continue
        count += 1
        seen.add(start)
        queue = deque([start])
        while queue:
            p = queue.popleft()
            for d in NEIGHBOURS:
                q = _add(p, d)
                if q in cells and q not in seen:
                    seen.add(q)
                    queue.append(q)
    return count


def part_cells(model: Model) -> dict[str, set]:
    parts: dict[str, set] = {}
    for pos, (part, _) in model.voxels.items():
        parts.setdefault(part, set()).add(pos)
    return parts


def _rounded(x0, x1, z0, z1, radius=None):
    """Yield a rounded footprint shared by every layer of an extrusion."""
    w = min(x1 - x0, z1 - z0) + 1
    if radius is None:
        radius = 0 if w < 5 else 1 if w < 8 else 2 if w < 14 else 3 if w <= 20 else round(w / 5)
    for x in range(x0, x1 + 1):
        for z in range(z0, z1 + 1):
            dx = max(0, radius - min(x - x0, x1 - x))
            dz = max(0, radius - min(z - z0, z1 - z))
            if dx * dx + dz * dz <= radius * radius:
                yield x, z


SOFT_PARTS = {"body", "housing", "hull", "prop", "shell", "frame", "bench", "kit",
              "floor", "mast", "roof", "props"}


def _same_bounds(cells, bounds) -> bool:
    if not cells:
        return False
    (x0, y0, z0), (x1, y1, z1) = bounds
    xs, ys, zs = zip(*cells)
    return (min(xs), min(ys), min(zs), max(xs), max(ys), max(zs)) == (
        int(x0), int(y0), int(z0), int(x1), int(y1), int(z1))


def soften(model: Model) -> int:
    """Round stacks of identical solid rectangles, and wide slabs, whose corners are free.

    A cut that would shrink the model's bounding box is skipped."""
    removed = 0
    if not model.voxels:
        return 0
    original = model.bounds()
    for part, cells in part_cells(model).items():
        if protected_part(model, part) or part not in SOFT_PARTS:
            continue
        layers = {}
        for x, y, z in cells:
            layers.setdefault(y, set()).add((x, z))
        for footprint, rows in groupby(sorted(layers), layers.get):
            ys = list(rows)
            xs, zs = zip(*footprint)
            w, d = max(xs) - min(xs) + 1, max(zs) - min(zs) + 1
            tall = len(ys) >= 3 and ys[-1] - ys[0] + 1 == len(ys)
            slab = len(ys) == 1 and min(w, d) >= 12
            if not tall and not slab:
                continue
            if len(footprint) != w * d:
                continue
            corners = footprint.difference(_rounded(min(xs), max(xs), min(zs), max(zs),
                                                    1 if slab else None))
            drop = {(x, y, z) for x, z in corners for y in ys}
            if not drop:
                continue
            # Skip the whole cut if a rail, lid or other attachment rests on it.
            if any((q := _add(p, n)) in model.voxels and
                   (q not in cells or q[1] not in ys) for p in drop for n in NEIGHBOURS):
                continue
            if not _same_bounds(set(model.voxels) - drop, original):
                continue
            for p in drop:
                del model.voxels[p]
            removed += len(drop)
    return removed


def cutify(model: Model) -> Model:
    """A softened, re-coloured copy of `model` (same name, offset and bounding box)."""
    out = copy_model(model)
    soften(out)
    recolor(out)
    return out


# --- friendly details ------------------------------------------------------
def _front_map(model: Model) -> dict:
    """(x, y) -> smallest z (the front face, which looks toward -Z)."""
    front: dict = {}
    for x, y, z in model.voxels:
        if z < front.get((x, y), z + 1):
            front[(x, y)] = z
    return front


def _stamp(model: Model, part: str, cells: list, color: str, add: bool,
           front: dict, min_z: int) -> dict | None:
    """Edits that put `cells` (x, y) on the model's front (-Z) face, or None if they don't fit.

    add=True: new voxels in front of a flat patch, inside the bounding box.
    add=False: recolour the front surface voxels in place (their part is kept).
    Lit and glass voxels are never covered or recoloured."""
    fronts = [front.get(c) for c in cells]
    if any(z is None for z in fronts):
        return None
    surface = [(x, y, z) for (x, y), z in zip(cells, fronts)]
    if any(protected_part(model, model.voxels[p][0]) or model.voxels[p][0] in DETAIL_PARTS
           for p in surface):
        return None
    if not add:
        return {p: (model.voxels[p][0], color.upper()) for p in surface}
    if len(set(fronts)) != 1 or fronts[0] - 1 < min_z:
        return None
    return {(x, y, z - 1): (part, color.upper()) for x, y, z in surface}


def _place(model: Model, pieces: list, spots: list) -> bool:
    """Try each (x, y) spot for all `pieces` (part, offsets, colour) together:
    first as additions, then as paint. All pieces land, or none do."""
    front, min_z = _front_map(model), model.bounds()[0][2]
    for add in (True, False):
        for sx, sy in spots:
            edits: dict = {}
            for part, shape, color in pieces:
                cells = [(sx + dx, sy + dy) for dx, dy in shape]
                got = _stamp(model, part, cells, color, add, front, min_z)
                if got is None or edits.keys() & got.keys():
                    break
                edits.update(got)
            else:
                model.voxels.update(edits)
                return True
    return False


def _spots(cx: int, cy: int, reach: int = 3) -> list:
    """(cx, cy) first, then nearby spots, nearest first, in a fixed order."""
    near = [(cx + dx, cy + dy) for dy in range(-reach, reach + 1) for dx in range(-reach, reach + 1)]
    return sorted(near, key=lambda s: (abs(s[0] - cx) + abs(s[1] - cy), s[1], s[0]))


def add_lamp(model: Model) -> bool:
    lo, hi = model.bounds()
    lit = any(p.startswith("emit_") for p, _ in model.voxels.values())
    part = "emit_cute_lamp" if lit else "cute_lamp"
    cx = (lo[0] + hi[0]) // 2
    xs = sorted(range(lo[0], hi[0] + 1), key=lambda x: (abs(x - cx), x))
    top_rows = range(hi[1], lo[1] + (hi[1] - lo[1]) // 2 - 1, -1)
    return _place(model, [(part, ((0, 0),), YELLOW)], [(x, y) for y in top_rows for x in xs])


def add_details(model: Model) -> Model:
    """Small friendly additions, in place; returns the model for chaining."""
    if model.name in LAMPS:
        add_lamp(model)
    return model


# Hero coordinates are inclusive, Y up, with the instrument face toward -Z.
def _box(m, x0, x1, y0, y1, z0, z1, color, radius=None, part="prop"):
    for x, z in _rounded(x0, x1, z0, z1, radius):
        m.box(part, x, x, y0, y1, z, z, color)


def _drum(m, x, z, y0, y1, radius, color):
    for y in range(y0, y1 + 1):
        m.disc_y("prop", x, z, radius, y, color)


def _lens(m, x, y, z, color=TEAL, large=False, part="prop"):
    # The compact version shares its upper rim pixel with the glint.
    r = 2 if large else 1
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1):
            d = dx * dx + dy * dy
            if d <= (5 if large else 1):
                m.put(part, x + dx, y + dy, z, color if d <= r - 1 else INK)
    m.put(part, x - int(large), y + 1, z, CREAM)


def water_cistern(m, paint):
    _drum(m, 8, 8, 0, 1, 7, paint["#2E3844"])
    _drum(m, 8, 8, 2, 12, 8, paint["#4A607A"])
    for y, radius in enumerate((8, 7, 5), 13):
        m.disc_y("prop", 8, 8, radius, y, CREAM)
    _drum(m, 8, 8, 16, 17, 2.3, paint["#D9A13B"])
    for dy, half in enumerate((1, 2, 3, 3, 3, 2, 1), -3):
        m.box("prop", 7-half, 7+half, 10+dy, 10+dy, 0, 1, CREAM)
    _lens(m, 7, 10, 0, large=True)
    m.box("prop", 11, 13, 3, 4, 0, 3, YELLOW)
    m.box("prop", 12, 13, 2, 2, 0, 1, CELL)
    m.box("prop", 11, 13, 5, 5, 1, 2, ORANGE)


def dome_hvac_chiller(m, paint):
    """Rounded cream housing with two identical raised sage fan covers."""
    cream, sage = paint["#6B7078"], paint["#1D222B"]
    _box(m, 0, 8, 0, 1, 1, 7, sage, 2)
    _box(m, 0, 8, 2, 6, 1, 7, cream, 2)
    m.box("prop", 2, 6, 4, 5, 1, 1, INK)  # visor; the teal lenses are the emit strips
    for cx in (2, 6):
        m.disc_y("prop", cx + 0.5, 4.5, 1.3, 7, sage)
        m.put("prop", cx, 7, 4, cream)


def solar_array_skid(m, paint):
    for x in (1, 11):
        _box(m, x, x+3, 0, 1, 0, 11, SAGE, 1)
        m.box("prop", x+1, x+2, 2, 7, 7, 8, CREAM)
        m.box("prop", x+1, x+2, 2, 3, 2, 3, CREAM)
    for x, z in _rounded(0, 15, 0, 11):
        y = 3 + (z * 8 + 5) // 11
        grid = x in (0, 5, 10, 15) or z in (0, 11, 5)
        m.put("prop", x, y-1, z, CREAM)
        m.put("prop", x, y, z, CREAM if grid else paint["#243B55"])
    for x in (0, 14):
        m.disc_x("prop", x, x+1, 7.5, 7.5, 1.45, ORANGE)


def twin_column_air_dryer(m, paint):
    _box(m, 0, 9, 0, 1, 1, 7, SAGE)
    for x in (2, 8):
        _drum(m, x, 4, 2, 9, 2.2, paint["#3B5978"])
        _drum(m, x, 4, 10, 10, 2.2, CREAM)
        _drum(m, x, 4, 11, 11, 1.6, CREAM)
        _drum(m, x, 4, 12, 13, 1, ORANGE)
    m.box("prop", 2, 7, 13, 13, 4, 4, ORANGE)
    m.box("prop", 2, 7, 6, 9, 1, 3, CREAM)
    _lens(m, 4, 8, 0, YELLOW)


def portable_core_drill(m, paint):
    for x, z in ((0, 0), (8, 0), (4, 8)):
        _box(m, x, x+3, 0, 1, z, z+3, INK, 1)
        m.line("prop", (x+1, 1, z+1), (5, 11, 5), CREAM, 2)
    m.box("prop", 5, 6, 0, 8, 5, 6, CELL)
    _drum(m, 6, 6, 8, 10, 5, paint["#C84B31"])
    _drum(m, 6, 6, 11, 14, 4, CREAM)
    _drum(m, 6, 6, 15, 15, 3, SAGE)
    _lens(m, 5, 12, 2)


def plateau_weather_mast(m, paint):
    _box(m, 1, 8, 0, 2, 1, 8, paint["#2E3844"])
    _drum(m, 5, 5, 3, 4, 3, SAGE)
    m.box("prop", 4, 5, 5, 16, 4, 5, CREAM)
    _box(m, 2, 7, 9, 13, 2, 6, CREAM)
    _lens(m, 4, 11, 2, paint["#8D99AE"])
    for x, z in ((1, 4), (8, 4), (4, 7)):
        m.line("prop", (4, 16, 4), (x, 16, z), CLAY)
        _drum(m, x+.5, z+.5, 15, 15, 1, YELLOW)
        _drum(m, x+.5, z+.5, 16, 17, 1.5, YELLOW)
        m.put("prop", x, 17, z, ORANGE)


HEROES = {
    "water_cistern": water_cistern, "dome_hvac_chiller": dome_hvac_chiller,
    "solar_array_skid": solar_array_skid, "twin_column_air_dryer": twin_column_air_dryer,
    "portable_core_drill": portable_core_drill, "plateau_weather_mast": plateau_weather_mast,
}


def _kept(model: Model) -> dict:
    """Emit voxels, and glass voxels already recolored when the caller did that."""
    return {p: v for p, v in model.voxels.items() if protected_part(model, v[0])}


def _clip_to(model: Model, bounds) -> None:
    (x0, y0, z0), (x1, y1, z1) = bounds
    x0, y0, z0, x1, y1, z1 = (int(v) for v in (x0, y0, z0, x1, y1, z1))
    for p in list(model.voxels):
        x, y, z = p
        if x < x0 or x > x1 or y < y0 or y > y1 or z < z0 or z > z1:
            del model.voxels[p]


def _recolor(model: Model, name: str) -> None:
    paint = PAINT[name]
    for pos, (part, color) in list(model.voxels.items()):
        if not protected_part(model, part):
            model.voxels[pos] = (part, paint.get(color, classify(color)))


def _circle(model, part, cx, cy, z, radius, color):
    r2 = radius * radius
    for dx in range(-radius, radius + 1):
        for dy in range(-radius, radius + 1):
            if dx * dx + dy * dy <= r2:
                model.put(part, cx + dx, cy + dy, z, color)


def dress_geodesic(m):
    """Cream and sage ribs, bright teal glass, a rounded airlock hut."""
    bounds = m.bounds()
    for pos, (part, _) in list(m.voxels.items()):
        if part in m.glass_parts:
            m.voxels[pos] = (part, TEAL)
    kept = _kept(m)
    _recolor(m, m.name)
    for pos in list(m.voxels):
        x, y, z = pos
        if (-9 <= x <= 8 and 0 <= y <= 16 and -30 <= z <= -22
                and not protected_part(m, m.voxels[pos][0])):
            del m.voxels[pos]
    _box(m, -9, 8, 0, 0, -30, -22, SAGE, 3, "shell")          # stoop
    _box(m, -8, 7, 1, 9, -29, -22, CREAM, 3, "shell")         # hut
    _box(m, -5, 4, 10, 12, -28, -23, CREAM, 2, "shell")
    _box(m, -3, 2, 13, 14, -27, -24, CREAM, 1, "shell")
    _circle(m, "porthole", -1, 6, -29, 3, INK)
    _circle(m, "porthole", -1, 6, -29, 2, TEAL)
    _box(m, -2, 1, 14, 16, -28, -26, YELLOW, 1, "shell")      # honey lamp over the door
    for pos, (part, _) in list(m.voxels.items()):
        x, y, z = pos
        if y == 0 and not protected_part(m, part) and (x + 0.5) ** 2 + (z + 0.5) ** 2 >= 22 ** 2:
            m.voxels[pos] = (part, SAGE)                      # ground ring
    _clip_to(m, bounds)
    m.voxels.update(kept)


def dress_drop_pod(m):
    """Orange body and legs, a smooth cap, a cream hatch, chunky cream feet."""
    bounds = m.bounds()
    slate = {p for p, (part, color) in m.voxels.items()
             if color == "#4F5D73" and not protected_part(m, part)}
    kept = _kept(m)
    _recolor(m, m.name)
    corners = {(x + dx, z + dz) for x, z in ((-6, -6), (-6, 4), (4, -6), (4, 4))
               for dx in (0, 1) for dz in (0, 1)}
    for p in slate:
        if 1 <= p[1] <= 6 and (p[0], p[2]) not in corners:
            m.voxels[p] = ("hull", ORANGE)                   # splayed legs stay orange
    for pos in list(m.voxels):
        if pos[1] >= 13 and not protected_part(m, m.voxels[pos][0]):
            del m.voxels[pos]
    for i, radius in enumerate((5.0, 4.7, 4.0, 3.4, 2.7, 2.0, 1.1)):
        color = YELLOW if i >= 5 else ORANGE                # honey collar under the beacon
        m.disc_y("hull", 0, 0, radius, 13 + i, color)
    for x, y in ((x, y) for x in range(-2, 2) for y in range(6, 11)):
        if (x, y, 5) in m.voxels and not protected_part(m, m.voxels[(x, y, 5)][0]):
            m.voxels[(x, y, 5)] = ("hull", CREAM)
    _circle(m, "porthole", 0, 8, 5, 1, TEAL)
    for pos, (part, _) in list(m.voxels.items()):
        if pos[1] == 0 and not protected_part(m, part):
            m.voxels[pos] = (part, CREAM)
    _round_feet(m, bounds)
    _clip_to(m, bounds)
    m.voxels.update(kept)


def dress_bram(m):
    """Cream and clay bay, rounded corner posts, a honey cord and a round sign."""
    bounds = m.bounds()
    kept = _kept(m)
    _recolor(m, m.name)
    for x, z in ((-12, -10), (11, -10), (-12, 9), (11, 9)):
        ix, iz = (1 if x < 0 else -1), (1 if z < 0 else -1)
        top = 16 if z < 0 else 13
        for y in range(1, top):
            m.clear(x, y, z)
            for dx, dz in PLUS:
                m.put("frame", x + ix + dx, y, z + iz + dz, CREAM)
        # The cross-section meets the existing rafters at the top.
        m.put("frame", x + ix, top, z, CREAM)
        m.put("frame", x, top, z + iz, CREAM)
    for x in range(-6, 4):
        m.put("props", x, 16, -4, YELLOW)                   # string between the work lamps
    for x in (-6, 3):
        for y in range(12, 17):
            pos = (x, y, -4)
            if pos in m.voxels and not protected_part(m, m.voxels[pos][0]):
                m.voxels[pos] = ("props", YELLOW)
    _circle(m, "props", 0, 11, 9, 2, CLAY)
    _circle(m, "props", 0, 11, 9, 1, CREAM)
    m.put("props", 0, 11, 9, TEAL)
    _clip_to(m, bounds)
    m.voxels.update(kept)


def dress_relay(m):
    """Cream lattice, sage plinth with rounded corners, honey cap, teal dish lens."""
    bounds = m.bounds()
    dish = [p for p, (part, color) in m.voxels.items()
            if color == "#E1E8F0" and not protected_part(m, part)]
    kept = _kept(m)
    _recolor(m, m.name)
    for y, lo, hi, radius in ((0, -5, 4, 2), (1, -4, 3, 1)):
        keep = set(_rounded(lo, hi, lo, hi, radius))
        for x in range(lo, hi + 1):
            for z in range(lo, hi + 1):
                pos = (x, y, z)
                if (x, z) not in keep and pos in m.voxels and not protected_part(m, m.voxels[pos][0]):
                    del m.voxels[pos]
    if dish:
        cx = sum(p[0] for p in dish) / len(dish)
        cy = sum(p[1] for p in dish) / len(dish)
        cz = sum(p[2] for p in dish) / len(dish)
        near = sorted(dish, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2 + (p[2] - cz) ** 2)
        for p in near[:7]:
            if p in m.voxels and not protected_part(m, m.voxels[p][0]):
                m.voxels[p] = (m.voxels[p][0], TEAL)
    for pos, (part, _) in list(m.voxels.items()):
        x, y, z = pos
        if protected_part(m, part):
            continue
        if y >= 32 and abs(x) <= 1 and abs(z) <= 1:
            m.voxels[pos] = (part, YELLOW)
        elif y == 31 and -3 <= x <= 2 and -3 <= z <= 2:
            m.voxels[pos] = (part, SAGE)
        elif y >= 30 and x >= 4 and z >= 4 and m.voxels[pos][1] == INK:
            m.voxels[pos] = (part, TEAL)  # the forward-facing feed horn
    _clip_to(m, bounds)
    m.voxels.update(kept)


def _round_top(model, radius):
    """Round the highest solid layer when a skirt below it is what holds the bounding box."""
    bounds = model.bounds()
    y = int(bounds[1][1])
    cells = {(x, z) for (x, yy, z), (part, _) in model.voxels.items()
             if yy == y and not protected_part(model, part)}
    if len(cells) < 16:
        return
    xs, zs = zip(*cells)
    keep = set(_rounded(min(xs), max(xs), min(zs), max(zs), radius))
    drop = {(x, y, z) for x, z in cells if (x, z) not in keep}
    if drop and _same_bounds(set(model.voxels) - drop, bounds):
        for p in drop:
            del model.voxels[p]


def _round_feet(model, bounds):
    """Two-layer round foot pads, within the original landing footprint."""
    (x0, _, z0), (x1, _, z1) = bounds
    for cx in (int(x0) + 1, int(x1) - 1):
        for cz in (int(z0) + 1, int(z1) - 1):
            for dx in (-1, 1):
                for dz in (-1, 1):
                    model.clear(cx + dx, 0, cz + dz)
            for dx, dz in PLUS:
                model.box("hull", cx + dx, cx + dx, 0, 1, cz + dz, cz + dz, CREAM)


DRESS = {
    "geodesic_lab": dress_geodesic,
    "drop_pod": dress_drop_pod,
    "bram_bay": dress_bram,
    "relay_mast": dress_relay,
}


def build_hero(base: Model) -> Model:
    out = copy_model(base)
    if base.name in DRESS:
        DRESS[base.name](out)
        return out
    out.voxels.clear()
    HEROES[base.name](out, PAINT[base.name])
    for pos, voxel in base.voxels.items():
        if protected_part(base, voxel[0]):
            out.voxels[pos] = voxel
    return out


class Shell(MeshModel):
    """Smooth render layer in the source grid. Keep interactive parts independently addressable."""

    def __init__(self, model):
        super().__init__(model.name, model.offset)
        self.glass_parts = set(model.glass_parts)
        self.part = "prop"
        self.lights = {p: c for p, c in model.voxels.values() if p.startswith("emit_")}

    def body(self, color, center, radii, profile=.32, section=.4, part=None):
        self.add(part or self.part, color, superquadric(center, radii, profile, section,
                                                       lat=16, lon=32))

    def drum(self, color, x, z, bottom, top, radius, profile=.32):
        self.body(color, (x, (bottom + top) / 2, z), (radius, (top - bottom) / 2, radius),
                  profile, 1)

    def light(self, part, center, radii, profile=.55, section=.55):
        self.body(self.lights[part], center, radii, profile, section, part)

    def pipe(self, color, radius, points):
        self.add(self.part, color, tube(points, radius))

    def ring(self, color, x, y, z, radius, width):
        self.pipe(color, width, [(x + radius*np.cos(t), y, z + radius*np.sin(t))
                                 for t in np.linspace(0, 2*np.pi, 49)])

    def retain(self, model, bevel, keep):
        fragment = copy_model(model)
        fragment.offset = (0, 0, 0)
        fragment.voxels = {p: v for p, v in model.voxels.items() if keep(*p, v[0])}
        for part, colors in bevel_geometry(fragment, bevel).items():
            for color, shape in colors.items():
                self.add(part, color, shape)


def _cobbles(s):
    # Low river stones with a few pale chips around the larger pair.
    for x, z, w, h, d, color in (
        (2.35, 2.1, 2.35, 1.5, 2.1, "#E39A77"),
        (7.9, 2.85, 2.1, 1.18, 1.85, "#B8736B"),
        (4.45, 6.25, 2.25, .93, 1.75, "#F1B588"),
        (8.5, 6.45, .88, .56, .73, "#DD8B71"),
        (1.12, 5.44, .7, .43, .65, "#FFCEA0"),
    ):
        s.body(color, (x, h, z), (w, h, d), .8, .86)


def _tripod(s):
    for x, z in ((.74, 6.26), (6.26, 6.26), (3.5, .74)):
        s.drum(CELL, x, z, 0, .95, .74, .55)
        foot = np.array([x, .72, z])
        hub = np.array([3.5, 9, 3.5])
        joint = .62*foot + .38*hub
        s.pipe(CREAM, .37, [foot, joint])
        s.pipe(ORANGE, .51, [joint, hub])
        s.body(YELLOW, joint, (.59, .59, .59), 1, 1)
    s.drum(CELL, 3.5, 3.5, 8.55, 9.52, 2.04)
    s.drum(YELLOW, 3.5, 3.5, 9.45, 10.33, 1.43)
    s.body(CREAM, (3.5, 11.94, 3.5), (2.28, 2.06, 1.81), .56, .55)
    # Sight barrel, turquoise objective and a small glint in the glass.
    s.body(CELL, (3.5, 11.95, 5.29), (1.64, 1.64, .85), .83, .7)
    s.body(TEAL, (3.5, 11.95, 6), (1.27, 1.27, .49), 1, 1)
    s.body("#FFFBEA", (3.94, 12.46, 6.4), (.33, .33, .12), 1, 1)
    s.body(ORANGE, (5.8, 11.9, 3.5), (.43, .85, .85), .77, .8)


def _encoder(s):
    s.body(CELL, (3, .62, 3), (3, .62, 3), .48, .39)
    s.body(CREAM, (3, 1.22, 3), (2.88, .51, 2.88))
    s.drum(ORANGE, 3, 3, 1.59, 2.47, 2.12)
    s.drum(INK, 3, 3, 2.41, 2.8, 1.78)
    for a in np.arange(8)*np.pi/4:
        s.drum(YELLOW, 3+1.39*np.cos(a), 3+1.39*np.sin(a), 2.76, 2.92, .18)
    s.drum(TEAL, 3, 3, 2.74, 3.43, .94)
    s.drum(CREAM, 3, 3, 3.34, 4, .54)
    for x in (.78, 5.22):
        s.drum(SAGE, x, .84, 1.6, 2.47, .39)
        s.drum(TEAL, x, .84, 2.4, 2.66, .29, .7)


def _tank(s):
    # Keep the +Z face clear for the live sight glass at z = 8 + 6.2.
    s.drum(CELL, 8, 8, 0, 1.52, 8)
    s.drum("#81C5BB", 8, 8, 1.22, 15.56, 6.08, .39)
    s.drum(CREAM, 8, 8, 1.19, 2.04, 6.64)
    s.drum(CREAM, 8, 8, 13.99, 16.56, 6.42, .66)
    s.ring(YELLOW, 8, 14.28, 8, 6.07, .35)
    s.drum(CELL, 8, 8, 16.28, 17.22, 2.8)
    s.drum(ORANGE, 8, 8, 17.03, 18, 2.37, .55)
    for x in (4.85, 11.15):
        s.pipe(CREAM, .34, [(x, 2, 13.32), (x, 14.13, 13.32)])
    # Return hose and handwheel.
    s.pipe(YELLOW, .55, [(1, 3.2, 8), (1, 11, 8)])
    for y in (3.2, 11):
        s.pipe(YELLOW, .55, [(1, y, 8), (3, y, 8)])
    s.ring(ORANGE, 1.23, 11.96, 8, .93, .26)
    s.drum(CELL, 1.23, 8, 11.3, 12.23, .42)
    s.pipe(ORANGE, .2, [(1.23, 11.96, 7.1), (1.23, 11.96, 8.9)])


def _solar(s):
    for x in (2.6, 13.4):
        s.body(SAGE, (x, .87, 6), (1.68, .87, 6), .52, .41)
        s.pipe(CELL, .74, [(x, 1.2, 8.9), (x, 6.71, 6)])
        s.pipe(CREAM, .63, [(x, 1.3, 2), (x, 6.71, 6)])
    s.pipe(ORANGE, .86, [(.86, 6.48, 6), (15.14, 6.48, 6)])

    # Tilt the complete panel as one piece, seating its upper lip at y=12.
    c, sn = .8, .6
    tilt = np.array([[1, 0, 0], [0, c, sn], [0, -sn, c]])
    panel = superquadric((0, 0, 0), (8, .76, 6.58), .32, .27, tilt, 12, 32)
    center = np.array([8, 12-panel[0][:, 1].max(), 6.18])
    s.add(s.part, CREAM, (panel[0]+center, *panel[1:]))
    for x in (-4.93, 0, 4.93):
        for z in (-3, 3):
            at = center + tilt @ (x, .73, z)
            s.add(s.part, "#467DA0" if z < 0 else "#568CB0",
                  superquadric(at, (2.29, .22, 2.82), .4, .29, tilt, 8, 24))
            s.pipe(PORTHOLE, .067, [at + tilt @ (0, .22, d) for d in (-2.57, 2.57)])


def _crate(s):
    s.body(CLAY, (5, 2, 4), (4.25, 2, 3.8))
    for y in (1, 2.45):
        s.body(ORANGE, (5, y, 4), (4.45, .64, 4))
    s.body(CREAM, (5, 3.55, 4), (4.55, .42, 4))
    s.body(ORANGE, (5, 3.74, 4), (4.45, 2.26, 3.94), .8, .46)
    for side in (-1, 1):
        x = 5 + side*4.6
        s.pipe(YELLOW, .4, [(x, 3.24-1.65*np.sin(t), 4+2.15*np.cos(t))
                             for t in np.linspace(0, np.pi, 17)])
        for z in (1.85, 6.15):
            s.body(CELL, (x-side*.3, 3.15, z), (.51, .54, .54), .8, 1)
        s.body(INK, (5, 3.56, 4 + side*3.77), (.88, .83, .23))
        s.body(YELLOW, (5, 3.66, 4 + side*3.9), (.56, .54, .1))


def _pallet(s):
    for x in (1.7, 7, 12.3):
        for z in (1.6, 6, 10.4):
            s.drum(CLAY, x, z, 0, 1.55, 1.38)
        s.body(SAGE, (x, 1.6, 6), (1.45, .48, 6))
    for i in range(4):
        z = 1.32 + 3.12*i
        s.body(CREAM if i in (1, 2) else YELLOW, (7, 2.49, z), (7, .51, 1.32), .52, .36)
        for x in (1.7, 12.3):
            s.drum(CLAY, x, z, 2.92, 3, .24)


def _sign(s):
    s.body(SAGE, (4, .6, 2.5), (2.4, .6, 1.5))
    s.drum(ORANGE, 4, 2.5, .8, 5, 1.05)
    s.drum(CELL, 4, 2.5, 1, 1.65, 1.3)
    s.body(CREAM, (4, 6, 2.5), (3, 2.15, 1.12), .54, .48)
    s.body(INK, (4, 6, 1.72), (2.6, 1.72, .51), .56)
    s.light("emit_display", (4, 6, 1.46), (2.19, 1.28, .34))
    s.pipe(INK, .21, [(3, 6, 1.21), (5, 6, 1.21)])
    for y in (6.66, 5.34):
        s.pipe(INK, .21, [(4.36, y, 1.21), (5, 6, 1.21)])
    s.light("emit_beacon", (2, 8.13, 2.5), (.62, .87, .62), .85, 1)


def _junction(s):
    s.drum(SAGE, 6, 6, 0, 4, 3)
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        s.pipe(CREAM, 1.22, [(6 + dx*r, y, 6 + dz*r)
                             for r, y in [(1, 3.5)] + [(2.6+2*np.sin(t), 1.5+2*np.cos(t))
                                               for t in np.linspace(0, np.pi/2, 10)]])
        s.drum(TEAL, 6 + 4.6*dx, 6 + 4.6*dz, 0, 1.67, 1.4)
    s.drum(INK, 6, 6, 3, 7.25, .9)
    s.ring(ORANGE, 6, 7.34, 6, 4.15, .66)
    for a in np.arange(3)*np.pi/3:
        dx, dz = 4.15*np.cos(a), 4.15*np.sin(a)
        s.pipe(ORANGE, .43, [(6-dx, 7.34, 6-dz), (6+dx, 7.34, 6+dz)])
    s.drum(YELLOW, 6, 6, 6.8, 8, 1.15)


def _dock(s):
    s.body(SAGE, (11, .68, 13), (11, .68, 13))
    s.body(INK, (11, 1.3, 13), (10.2, .4, 12.2))
    for x in (2.7, 19.3):
        s.body(CREAM, (x, 2, 13), (1.22, .86, 10))
        for z in (5, 21):
            s.body(ORANGE, (x, 2.51, z), (1.28, .49, 1.4))
    for z in (3.7, 22.3):
        s.pipe(CREAM, .45, [(8, 1.77, z), (11, 1.77, z+(13-z)*.18), (14, 1.77, z)])
    s.ring(TEAL, 11, 1.75, 13, 5.6, .63)
    s.pipe(YELLOW, .78, [(12.4, 1.95, 9.5), (9, 1.95, 13), (13, 1.95, 13), (9.6, 1.95, 16.5)])


def _rotary(s):
    s.drum(SAGE, 3, 3, 0, 1.35, 3)
    s.light("emit_display", (3, .63, .25), (1, .42, .25))
    s.drum(INK, 3, 3, 1.28, 2.3, 2.7)
    s.ring(YELLOW, 3, 2.27, 3, 2.38, .24)
    s.drum(TEAL, 3, 3, 2.24, 2.55, .72)
    s.drum(INK, 3, 3, 2.52, 2.59, .43)
    for angle in np.arange(3)*2*np.pi/3:
        dx, dz = np.cos(angle), np.sin(angle)
        s.pipe(CREAM, .43, [(3+r*dx, 2.57, 3+r*dz) for r in (1.12, 2.05)])
        s.drum(ORANGE, 3+1.1*dx, 3+1.1*dz, 2.32, 3, .46)


def _thumper(s):
    s.drum(SAGE, 4, 4, 0, 1.69, 4)
    s.drum(INK, 4, 4, 1.5, 6, 1.72)
    s.pipe(YELLOW, .41, [(4+2.15*np.cos(t), 1.46+t*.21, 4+2.15*np.sin(t))
                          for t in np.linspace(0, 6*np.pi, 109)])
    s.drum(ORANGE, 4, 4, 5.35, 9.2, 3.77)
    s.drum(CREAM, 4, 4, 8, 10, 3.7, .76)
    for x in (.65, 7.35):
        s.drum(CREAM, x, 4, .9, 8, .64)


def _drill(s):
    s.ring(SAGE, 6, 1, 6, 5, 1)
    for x in (1.3, 10.7):
        s.drum(CREAM, x, 6, 1, 13, .82)
        s.drum(INK, x, 6, 1, 3, 1.27)
    s.body(YELLOW, (6, 11, 6), (5.9, 1, 1.6))
    s.drum(ORANGE, 6, 6, 8, 16, 3.45, .63)
    s.drum(INK, 6, 6, 7, 9, 2.55)
    s.drum(CELL, 6, 6, .3, 8, 1.07)
    s.drum(YELLOW, 6, 6, 12.2, 13.1, 3.51)
    s.pipe(CREAM, .69, [(6+1.58*np.cos(t), .8+t/3, 6+1.58*np.sin(t))
                         for t in np.linspace(0, 6*np.pi, 96)])


def _skip(s):
    s.body(INK, (7, .67, 6), (6.6, .67, 6))
    # Flared hopper with a forward discharge chute over two sorting bins.
    p, n, faces = superquadric((0, 4.55, 0), (6.4, 3.4, 3.42), .28, .47)
    width = .52 + .06*p[:, 1]
    n[:, (0, 2)] /= width[:, None]
    n[:, 1] -= .06*(p[:, 0]*n[:, 0]+p[:, 2]*n[:, 2])
    p[:, (0, 2)] *= width[:, None]
    s.add(s.part, SAGE, (p+(7, 0, 8.2), n/np.linalg.norm(n, axis=1)[:, None], faces))
    s.body(CREAM, (7, 7.72, 8.2), (7, .64, 3.8))
    s.body(INK, (7, 8.09, 8.2), (6.25, .37, 3.1))
    for x, r, color in ((3.6, 1.39, CELL), (6.7, 1.8, TEAL), (10, 1.57, YELLOW)):
        s.body(color, (x, 8.2, 8.2), (r, r, r), .77, .8)
    for x, color in ((3.7, TEAL), (10.3, YELLOW)):
        s.drum(ORANGE, x, 2.69, .7, 4.12, 2.5)
        s.ring(CREAM, x, 4.06, 2.69, 2.28, .37)
        s.drum(CELL, x, 2.69, 4, 4.15, 2)
        s.drum(color, x, 2.69, 4.12, 4.24, 1.42)
        for offset in (-.61, 0, .61):
            s.pipe(CLAY if offset == 0 else CREAM, .47,
                   [(x+offset, 6.5, 6.1), (x+offset, 4.7, 3.6)])


def _tower(s, x, z, radius, height):
    s.drum(SAGE, x, z, 0, height*.14, radius, .51)
    s.drum(ORANGE, x, z, height*.085, height*.18, radius*.78)
    # Taper the shaft and transform its normals by the inverse transpose.
    p, n, faces = superquadric((0, height*.52, 0), (radius*.52, height*.39, radius*.52), .26)
    scale = 1.1 - .72*p[:, 1]/height
    n[:, 1] += .72*(p[:, (0, 2)]*n[:, (0, 2)]).sum(1)/height/scale
    n[:, (0, 2)] /= scale[:, None]
    p[:, (0, 2)] *= scale[:, None]
    s.add(s.part, CREAM, (p + (x, 0, z), n/np.linalg.norm(n, axis=1)[:, None], faces))
    for h in (.37, .68):
        s.drum(SAGE, x, z, height*h, height*(h+.06), radius*(.75-.42*h))
    s.drum(YELLOW, x, z, height*.84, height, radius*.59, .83)


def _weather(s):
    _tower(s, 5, 5, 4, 18)
    # Four bright cups make the anemometer legible from above.
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        x, z = 5+3.8*dx, 5+2.8*dz
        s.pipe(INK, .34, [(5, 14, 5), (x, 14, z)])
        s.body(TEAL, (x, 14, z), (1.2, 1.55, 1.2), .82, 1)
        s.ring(CREAM, x, 14.91, z, .89, .22)
        s.drum(CELL, x, z, 15.35, 15.57, .68)


def _windsock(s):
    _tower(s, 9, 3, 3, 20)
    s.body(CLAY, (13, 1, 3), (1, 1, 1.55))
    s.pipe(INK, .27, [(13, 1.5, 3), (9, 12, 3)])
    s.pipe(YELLOW, .42, [(9, 17, 3), (6, 17, 3)])
    # Hollow fabric sleeve with a drooping centreline and a rolled mouth.
    t, angle = np.meshgrid(np.linspace(0, 1, 21), np.linspace(0, 2*np.pi, 33), indexing="ij")
    radius = 2.35 - 1.46*t
    grid = np.stack((7*(1-t), 17-4*t*t + radius*np.cos(angle),
                     3 + radius*np.sin(angle)), axis=-1)
    normals = np.cross(*np.gradient(grid, axis=(0, 1)))
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    for i in range(5):
        j = (np.arange(4)[:, None] * 33 + np.arange(32)).ravel()
        faces = np.vstack((np.column_stack((j, j+1, j+33)), np.column_stack((j+33, j+1, j+34))))
        band = slice(4*i, 4*i+5)
        points = grid[band].reshape(-1, 3)
        n = normals[band].reshape(-1, 3)
        color = ORANGE if i % 2 == 0 else CREAM
        s.add("prop", color, [(points, n, faces), (points, -n, faces)])
    _arch(s, YELLOW, 7, 17, 3, 2.35, 2.35, .23, np.pi/2)
    _arch(s, YELLOW, 7, 17, 3, 2.35, -2.35, .23, np.pi/2)


def _relay(s):
    s.part = "mast"
    _tower(s, 0, 0, 5, 34)
    s.light("emit_beacon", (0, 34, 0), (1, 1, 1), 1, 1)
    s.body(SAGE, (2, 7, 0), (3, 2.4, 2.35))
    s.light("emit_bay_lamp", (4, 7.5, -1.55), (.73, .65, .64))
    s.pipe(CLAY, .66, [(2, 8, 1), (3.5, 10, 3), (3.5, 26, 3), (0, 31, 0)])
    s.add("emit_fiber", s.lights["emit_fiber"], tube([(4, 10, 3.4), (4, 26, 3.4), (1, 30, .4)], .38))
    s.pipe(INK, .88, [(0, 22, 0), (2, 25, 3)])
    s.body(CREAM, (2, 25, 3.5), (5, 5, 2), 1, 1)
    s.body(TEAL, (2, 25, 4.32), (4.27, 4.27, 1.5), 1, 1)
    s.pipe(YELLOW, .69, [(2, 25, 5), (2, 25, 6.31)])


def _pod(s):
    s.part = "hull"
    for x in (-7.4, 7.4):
        for z in (-7.4, 7.4):
            s.drum(CREAM, x, z, 0, 2, 1.6)
            s.pipe(CLAY, 1, [(x, 1, z), (.49*x, 5, .49*z)])
    s.drum(INK, 0, 0, 2, 5, 7)
    s.drum(ORANGE, 0, 0, 3, 19.2, 6.18, .79)
    s.ring(CREAM, 0, 12.4, 0, 5.94, .52)
    s.drum(YELLOW, 0, 0, 17.7, 20.22, 3.7, .82)
    s.light("emit_beacon", (0, 20, 0), (1, 1, 1), 1, 1)
    s.body(CREAM, (0, 8, 5.4), (3.72, 4.62, 1.26), .54)
    s.light("emit_hatch", (0, 8, 6.37), (3.1, 3.93, .63))
    s.body(INK, (0, 9, 6.9), (2, 2, .45), 1, 1, "porthole")
    s.body(TEAL, (0, 9, 7.15), (1.56, 1.56, .41), 1, 1, "porthole")


def _audit(s):
    s.part = "shell"
    s.body(CREAM, (.5, .68, .5), (2.5, 2.32, 2.5), .77, .86)
    s.body(INK, (.5, .48, 2.1), (2.21, 1.49, .74), .76, .8)
    s.light("emit_eye", (1, .5, 2.6), (1.09, 1.09, .4), 1, 1)
    s.light("emit_lift_ring", (.5, -1.52, .5), (1.62, .48, 1.62), .5, 1)


def _station(s):
    s.part = "kit"
    s.body(SAGE, (-.5, .48, 0), (6.5, .48, 4))
    s.body(CREAM, (-4.36, 3, -.64), (2.64, 2.95, 2.45), .57)
    s.body(INK, (-4.36, 3.5, 1.5), (2.29, 1.87, .6))
    s.light("emit_screen", (-4.36, 3.5, 1.96), (1.93, 1.47, .33))
    s.light("emit_meter", (-4.36, 1.25, 2.52), (1.57, .46, .69))
    s.drum(CLAY, 2.3, 0, .7, 2, 3)
    s.drum(CREAM, 2.3, 0, 1.6, 7.9, 2.34, .76)
    s.ring(ORANGE, 2.3, 4.1, 0, 2.34, .38)
    s.drum(INK, .5, -2.5, .7, 7.28, .41)
    s.light("emit_cute_lamp", (.5, 7.35, -2.5), (.66, .65, .66), 1, 1)


def _arch(s, color, cx, y, z, rx, ry, width, angle=0):
    # Generate in XZ so tube's reference axis stays perpendicular to the curve.
    c, a = np.cos(angle), np.sin(angle)
    rotation = np.array([[c, a, 0], [0, 0, 1], [a, -c, 0]])
    path = [(rx*np.cos(t), 0, ry*np.sin(t)) for t in np.linspace(0, np.pi, 49)]
    for p, n, f in tube(path, width):
        s.add(s.part, color, (p @ rotation.T + (cx, y, z), n @ rotation.T, f))


def _canopy(s, center, radii, color=TEAL):
    # One double-sided skin, without a second transparent layer below the rim.
    p, n, f = superquadric(center, radii, lat=40, lon=64)
    s.glass_parts.add("glass")
    faces = f[(p[f, 1] >= center[1]).all(1)]
    used, indices = np.unique(faces, return_inverse=True)
    s.add("glass", color, (p[used], n[used], indices.reshape(-1, 3)))


def _lab(s, m, bevel):
    s.part = "shell"
    s.retain(m, bevel, lambda x, y, z, part: part != "glass" and (
        part != "shell" or y < 6 or (-8 <= x < 8 and z <= -21 and y < 17)
        or (y == 13 and -2 <= x < 2 and -2 <= z < 2)))
    _canopy(s, (0, 6, 0), (23.3, 23.3, 23.3))
    s.ring(SAGE, 0, 6, 0, 23.42, 1.13)
    for angle in np.arange(4)*np.pi/4 + np.pi/8:
        _arch(s, CREAM, 0, 6, 0, 23.53, 23.53, 1.03, angle)
    s.drum(SAGE, 0, 0, 28, 31, 4.15, .74)
    s.drum(CREAM, 0, 0, 30, 36.5, 1.03)
    s.drum(YELLOW, 0, 0, 34.5, 36.4, 1.88)


def _terrarium(s, m, bevel):
    s.part = "frame"
    s.retain(m, bevel, lambda x, y, z, part: part in ("decor", "substrate", "emit_heat_lamp"))
    s.body(CREAM, (0, 1.36, 0), (7, 1.36, 5))
    _canopy(s, (0, 2.5, 0), (6.5, 9.75, 4.5), PORTHOLE)
    _arch(s, CREAM, 0, 2.5, 0, 6.53, 9.86, .45)
    _arch(s, CREAM, 0, 2.5, 0, 4.53, 9.86, .45, np.pi/2)
    s.body(SAGE, (0, 13.74, 0), (3.72, 1.26, 3.72), .85, 1, "lamp")


def _room(s, m, bevel):
    s.part = "shell"
    # The airlock is a part of its own, so that a modelled one can take its place.
    own = copy_model(m)
    own.voxels = {p: ("airlock" if v[0] == "shell" and p[0] < 11 else v[0], v[1]) for p, v in m.voxels.items()}
    s.retain(own, bevel, lambda x, y, z, part: part not in ("shell", "airlock") or
             (z > -20 and z <= -17 and -11 <= x <= 13 and y <= 16))
    # An open-ended barrel vault, with a solid half-ellipse behind the airlock.
    t = np.linspace(0, np.pi, 65)
    curve = np.column_stack((34.5*np.cos(t), 27.5*np.sin(t), np.zeros_like(t)))
    normal = curve / (34.5**2, 27.5**2, 1)
    normal /= np.linalg.norm(normal, axis=1)[:, None]
    i = np.arange(64)
    back = np.vstack((curve, (0, 0, 0)))
    s.add("shell", CREAM, (back - (0, 0, 20), np.tile((0, 0, 1), (66, 1)),
                            np.column_stack((i, i+1, i*0+65))))
    s.glass_parts.add("glass")
    faces = np.vstack((np.column_stack((i, i+1, i+65)), np.column_stack((i+65, i+1, i+66))))
    s.add("glass", PORTHOLE, (np.vstack((curve-(0, 0, 20), curve+(0, 0, 30))),
                              np.vstack((normal, normal)), faces))
    for x, z in ((-14.5, .5), (.5, -4.5), (15.5, .5)):
        top = 27.5*np.sqrt(1-(x/34.5)**2)
        s.add("lamps", INK, tube([(x, 21, z), (x, top, z)], .32))
    for z in (-18.5, 5, 28.5):
        _arch(s, SAGE, 0, .6, z, 34.5, 26.9, 1.5)


def _bay(s, m, bevel):
    s.retain(m, bevel, lambda x, y, z, part: part != "roof")
    s.body(CREAM, (0, 15.98, -5), (12, 2.02, 5), .8, .27, "roof")
    s.body(ORANGE, (0, 15.44, -.55), (11.9, .55, .55), .63, .36, "roof")


SCULPTS = {
    "scatter_pebbles_cluster": _cobbles, "field_survey_tripod": _tripod,
    "steering_encoder_jig": _encoder, "water_cistern": _tank, "solar_array_skid": _solar,
    **cute_landing.SCULPTS,
    **cute_survey.SCULPTS,
    **cute_basalt.SCULPTS,
    **cute_terrain.SCULPTS,
    "harvest_crate": _crate, "shipping_pallet": _pallet, "cal_pad_sign": _sign,
    "irrigation_junction": _junction, "rover_docking_pad": _dock,
    "px1_rotary_table": _rotary, "seismic_thumper": _thumper,
    "portable_core_drill": _drill, "ore_sorting_skip": _skip,
    "plateau_weather_mast": _weather, "env_wind_sock_mast": _windsock,
    "relay_mast": _relay, "drop_pod": _pod, "aud1t": _audit, "cal_station": _station,
}
CANOPIES = {"geodesic_lab": _lab, "dome_room": _room, "terrarium": _terrarium, "bram_bay": _bay}


def write_structure(model, target, bevel):
    if model.name not in SCULPTS and model.name not in CANOPIES:
        model.write_glb(target, bevel=bevel)
        return
    shell = Shell(model)
    if model.name in SCULPTS:
        SCULPTS[model.name](shell)
    else:
        CANOPIES[model.name](shell, model, bevel)
    lo, hi = model.bounds()
    expected = np.array([lo, np.add(hi, 1)]) + model.offset
    if not np.allclose(shell.bounds(), expected, atol=1e-5, rtol=0):
        raise ValueError(f"{model.name}: render bounds {shell.bounds()} differ from {expected}")
    shell.write_glb(target)
