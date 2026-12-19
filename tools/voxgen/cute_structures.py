"""Toy machinery in the shipped models’ coordinate systems."""
from __future__ import annotations

from itertools import groupby
from collections import deque
from functools import lru_cache

import build_models as bm
from voxlib import Model, hex_rgb

STRUCTURES = (
    "tractor", "tractor_wide", "bram_bay", "drop_pod", "aud1t", "relay_mast",
    "geodesic_lab", "dome_room", "dome_bench", "cal_station", "dome_hvac_chiller",
    "cal_pad_sign", "water_cistern", "solar_array_skid", "twin_column_air_dryer",
    "portable_core_drill", "px1_rotary_table", "seismic_thumper", "rover_docking_pad",
    "ore_sorting_skip", "plateau_weather_mast", "irrigation_junction", "harvest_crate",
    "shipping_pallet", "terrarium",
)

CREAM, SAGE, CLAY, ORANGE = "#FFE4AC", "#A8BE78", "#CD8065", "#FF8748"
TEAL, CELL, INK, YELLOW = "#4DDFCB", "#355E70", "#303447", "#FFC857"
PORTHOLE = "#A9E6DC"
PALETTE = frozenset({CREAM, SAGE, CLAY, ORANGE, TEAL, CELL, INK, YELLOW, PORTHOLE})

TRACTOR_PAINT = {
    "#101216": INK, "#2A2F38": CELL, "#8C96A6": CREAM, "#1D222B": INK,
    "#C85A2A": ORANGE, "#C9962E": YELLOW, "#E2E8F0": CREAM,
}
PAINT = {
    "tractor": TRACTOR_PAINT,
    "tractor_wide": TRACTOR_PAINT,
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

PORTHOLES = {"geodesic_lab", "bram_bay"}
LAMPS = {"relay_mast", "cal_station", "drop_pod"}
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
        # Round its rear corners while preserving the screen and front bezel.
        for x in (-7, -3):
            for y in range(1, 6):
                model.clear(x, y, -4)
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


def add_portholes(model: Model) -> int:
    lo, hi = model.bounds()
    w, h = hi[0] - lo[0] + 1, hi[1] - lo[1] + 1
    cy = lo[1] + round(0.55 * (h - 1))
    xs = [lo[0] + round(f * (w - 1)) for f in ((0.3, 0.7) if w >= 12 else (0.5,))]
    return sum(_place(model, [("porthole", PLUS, PORTHOLE)], _spots(x, cy)) for x in xs)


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
    if model.name in PORTHOLES:
        add_portholes(model)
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


def tractor(m, paint):
    wide = m.name == "tractor_wide"
    span = 10 if wide else 8
    orange = paint["#C85A2A"]
    m.box("body", -4, 3, 3, 5, -10, 12, CELL)
    _box(m, -5, 4, 5, 9, -12, 0, orange, part="body")
    _box(m, -4, 3, 10, 10, -11, -3, orange, part="body")
    _box(m, -5, 4, 6, 8, -2, 9, orange, part="body")
    for x in (-5, 4):
        for z in (-2, 7):
            m.box("body", x, x, 9, 13, z, z, CREAM)
    m.box("body", -3, 2, 9, 11, 4, 5, CLAY)
    _box(m, -6, 5, 14, 14, -4, 9, CREAM, part="body")
    _box(m, -5, 4, 15, 15, -1, 8, CREAM, part="body")
    m.box("body", -1, 0, 15, 17, 5, 6, ORANGE)
    m.box("body", -1, 0, 18, 18, 5, 6, YELLOW)
    for side in (-1, 1):
        lo, hi = (-span, -5) if side < 0 else (4, span-1)
        hub = lo if side < 0 else hi
        for z, r in ((-8, 4), (7, 6)):
            m.disc_x("wheels", lo, hi, r, z, r, paint["#101216"])
            m.disc_x("wheels", hub, hub, r, z, r*.62, CREAM)
            m.disc_x("wheels", hub, hub, r, z, 1.3, ORANGE)
    _box(m, -5, 4, 6, 10, -12, -9, CREAM, 1, "body")
    for x in (-3, 2):
        _lens(m, x, 8, -12, YELLOW, large=True, part="body")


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
    "tractor": tractor, "tractor_wide": tractor,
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
