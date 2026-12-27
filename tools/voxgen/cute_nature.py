"""Cute crops, plants, rocks, ice and crystals in the shipped models' boxes.

build_cute_nature.py is authoritative for the NATURE names: it writes their GLBs into
assets/voxels_cute. assets/voxels/ is never written. Placement stays put because every
model keeps the shipped name, offset and bounding box.

The voxel guides for crops, tubers and key plants use chunky leaves and a dark
soil cup so they sit on the ground, and clear growth steps. The rocks, ice and zone
props are rebuilt from the shipped silhouette as smooth rounded mounds (column heights
blurred, plan corners rounded) and painted in a few flat bands: cool lilac rock with a
light upper half, a shadow foot and a cream or sage topper. Crystal models keep their
glowing voxels. write_nature fits smooth plant and ice shells and faceted crystals
to these guides, carrying the emission parts and colours onto the crystal faces.
"""
from __future__ import annotations

import math
from collections import deque
from functools import lru_cache

import numpy as np
from cute_mesh_glb import MeshModel, superquadric, tube

import build_models as bm
import build_new_sheets as sheets
import cute_terrain
from voxlib import Model, hex_rgb

# Width, height and depth in voxels, from seed through wilt.
FIELD_SIZES: dict[str, tuple[int, int, int]] = {
    f"{kind}_stage_{stage}": size
    for kind, sizes in {
        "reed": [(6, 4, 6), (7, 8, 7), (9, 12, 9), (11, 16, 11), (11, 9, 11)],
        "pod": [(6, 3, 6), (9, 6, 9), (10, 7, 10), (12, 9, 12), (11, 5, 11)],
        "vine": [(5, 6, 5), (6, 10, 6), (9, 13, 9), (11, 17, 11), (10, 13, 10)],
    }.items() for stage, size in zip(("0", "1", "2", "3", "wilted"), sizes, strict=True)
}

NATURE = (
    *FIELD_SIZES,
    "crop_stage_0", "crop_stage_1", "crop_stage_2", "crop_stage_3", "crop_stage_wilted",
    "tuber_stage_0", "tuber_stage_1", "tuber_stage_2", "tuber_stage_3", "tuber_stage_wilted",
    "bitterberry_shrub", "plateau_poppy",
    "env_greenhouse_moss_patch", "env_greenhouse_moss_patch_dormant",
    "env_hematite_blueberries", "env_lichen_crust_rock",
    "env_ventifact_rock", "env_ventifact_rock_b", "env_frost_rock",
    "env_layered_outcrop", "env_basalt_rubble_variant", "env_crater_rim_small",
    "env_ice_cliff_chunk", "env_frost_patch", "env_dust_drift",
    "polar_ice_spire", "polar_frost_drift",
    "zone_basalt_pillar_stub", "zone_moon_regolith_boulder", "zone_phobos_grooved_rock",
    "zone_valles_layered_slab", "zone_lava_glass_shard", "zone_olympus_lava_bomb",
    "zone_polar_co2_slab", "zone_salt_crust", "zone_belt_ore_chunk",
    "zone_aquifer_mineral_crust",
    "crystal_ore_fissure", "crystal_ore_fan", "crystal_ore_split",
    "crystal_ore_seam", "crystal_ore_arch",
    "crystal_ore_fissure_depleted", "ore_fissure",
    "cavern_crystal_grotto",
)

ORE_CLUSTER_NAMES = (
    "crystal_ore_fissure",
    "crystal_ore_fan",
    "crystal_ore_split",
    "crystal_ore_seam",
    "crystal_ore_arch",
)

# 0.2 m voxels (README). Everything else in NATURE that is not in MODELS is 0.1 m.
_SHEET_SCALE = {
    "zone_basalt_pillar_stub": 0.2,
    "zone_moon_regolith_boulder": 0.2,
    "zone_phobos_grooved_rock": 0.2,
    "zone_valles_layered_slab": 0.2,
}

# Direction palette (docs/design/cute_look_357/direction.md) ...
SOIL, SAGE, GROUND = "#C99070", "#A8BE78", "#D98268"
ROCK, CREAM, INK = "#887581", "#FFE4AC", "#303447"
TEAL, HONEY, CLAY = "#4DDFCB", "#FFC857", "#CD8065"
ORANGE = "#FF8748"
# ... plus the tones that keep nature readable on the clay-orange ground.
ROCK_SHADOW, DEEP_TEAL = "#594E66", "#355E70"
SOIL_DARK, SOIL_TOP = "#8B5A44", "#A0684C"
SAGE_LIGHT, SAGE_DARK = "#C4D690", "#7E9A5C"
ROCK_LIGHT, ICE, ICE_LIGHT = "#A693A1", "#BFE3DA", "#E2F4EE"
HONEY_LIGHT, SAND = "#FFDD8A", "#F0C894"
WILT, WILT_DARK = "#C4AA7A", "#957C5D"
TEAL_DARK_LIGHT = "#4F8497"
# Ice from the truck and berry shades from the shed.
POD_BLUE, BERRY, PINK = "#75C4EA", "#F23964", "#FF95A4"
PALETTE = frozenset({
    SOIL, SAGE, GROUND, ROCK, CREAM, INK, TEAL, HONEY, CLAY, ORANGE,
    ROCK_SHADOW, DEEP_TEAL, SOIL_DARK, SOIL_TOP, SAGE_LIGHT, SAGE_DARK,
    ROCK_LIGHT, ICE, ICE_LIGHT, HONEY_LIGHT, SAND, WILT, WILT_DARK, TEAL_DARK_LIGHT, POD_BLUE, BERRY, PINK,
})

NEIGHBOURS = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
HORIZ = ((1, 0), (-1, 0), (0, 1), (0, -1))
DIAG = ((1, 1), (1, -1), (-1, 1), (-1, -1))


# --- base models -----------------------------------------------------------
@lru_cache(maxsize=1)
def _index() -> dict[str, tuple]:
    """Nature name -> (build function, voxel size in metres) for rows in MODELS."""
    wanted, found = set(NATURE), {}
    for build, voxel_m in bm.MODELS:
        name = build().name
        if name in wanted and name not in found:
            found[name] = (build, voxel_m)
    return found


def base_model(name: str) -> tuple[Model, float]:
    """Shipped model after border_lit, and its voxel size.

    Names registered in build_models.MODELS use that builder. The later nature
    sheets are built the same way as tools/voxgen/build_new_sheets.py.
    """
    if name in FIELD_SIZES:
        w, h, d = FIELD_SIZES[name]
        guide = Model(name, (-w/2, 0, -d/2))
        guide.disc_y("crop", w/2, d/2, w/2, 0, SOIL)
        guide.box("crop", w//2, w//2, 1, h-1, d//2, d//2, SAGE)
        return guide, .1
    if name in ORE_CLUSTER_NAMES and name not in _index():
        guide = Model(name, (-5, 0, -5))
        guide.disc_y("rock", 5, 5, 5, 0, ROCK)
        guide.box("rock", 3, 6, 1, 3, 3, 6, ROCK)
        guide.box("emit_crystals", 4, 5, 4, 7, 4, 5, bm.TEAL)
        return guide, .2
    if name in _index():
        build, voxel_m = _index()[name]
        model = build()
    else:
        colors, parts = sheets.palette(name)
        model = bm.prop_sheet(name, colors, "prop", parts)
        voxel_m = _SHEET_SCALE.get(name, 0.1)
    if model.name not in bm.BORDER_SKIP:
        model.border_lit(bm.SHADOW, bm.BORDER_MAX_PART_VOXELS)
    return model, voxel_m


def build_nature(name: str) -> tuple[Model, float]:
    model, voxel_m = base_model(name)
    if name in FIELD_SIZES:
        return model, voxel_m
    if name in HEROES:
        return build_hero(model), voxel_m
    return cutify(model), voxel_m


def copy_model(model: Model) -> Model:
    out = Model(model.name, model.offset)
    out.voxels = dict(model.voxels)
    out.glass_parts = set(model.glass_parts)
    out.hidden_parts = set(model.hidden_parts)
    out.border_protect = set(model.border_protect)
    return out


def protected_part(model: Model, part: str) -> bool:
    return part.startswith("emit_") or part in model.glass_parts


def _blank(model: Model) -> Model:
    """Same name and offset, keeping only emissive and glass voxels."""
    out = Model(model.name, model.offset)
    out.glass_parts = set(model.glass_parts)
    out.hidden_parts = set(model.hidden_parts)
    out.border_protect = set(model.border_protect)
    for pos, value in model.voxels.items():
        if protected_part(model, value[0]):
            out.voxels[pos] = value
    return out


def _body_part(model: Model) -> str:
    counts: dict[str, int] = {}
    for part, _ in model.voxels.values():
        if not protected_part(model, part):
            counts[part] = counts.get(part, 0) + 1
    return max(counts, key=counts.get) if counts else "prop"


# --- palette ---------------------------------------------------------------
@lru_cache(maxsize=None)
def classify(h: str) -> str:
    """Posterise one shipped hex onto the cute palette (used only for accent spots)."""
    r, g, b = hex_rgb(h)
    mx, mn = max(r, g, b), min(r, g, b)
    sat = mx - mn
    if b > r + 20 and g + 15 >= b and mx > 140 and sat > 30:
        return TEAL
    if g > r + 8 and g + 12 >= b and g > 70 and r < 170:
        return SAGE
    if r > 165 and g > 115 and b < 130 and r + 8 >= g:
        return HONEY
    if r > g + 40 and r > b + 40 and r > 170:
        return ORANGE
    return ROCK


# --- small voxel helpers ---------------------------------------------------
def _add(p, d):
    return (p[0] + d[0], p[1] + d[1], p[2] + d[2])


def _groups(cells: set) -> list[list]:
    seen, groups = set(), []
    for start in sorted(cells):
        if start in seen:
            continue
        group = []
        seen.add(start)
        queue = deque([start])
        while queue:
            p = queue.popleft()
            group.append(p)
            for d in NEIGHBOURS:
                q = _add(p, d)
                if q in cells and q not in seen:
                    seen.add(q)
                    queue.append(q)
        groups.append(group)
    return groups


def _components(cells: set) -> int:
    return len(_groups(cells))


def part_cells(model: Model) -> dict[str, set]:
    parts: dict[str, set] = {}
    for pos, (part, _) in model.voxels.items():
        parts.setdefault(part, set()).add(pos)
    return parts


def _ints(bounds) -> tuple[int, int, int, int, int, int]:
    (x0, y0, z0), (x1, y1, z1) = bounds
    return tuple(int(v) for v in (x0, y0, z0, x1, y1, z1))


def _inside(p, bounds) -> bool:
    x0, y0, z0, x1, y1, z1 = _ints(bounds)
    x, y, z = p
    return x0 <= x <= x1 and y0 <= y <= y1 and z0 <= z <= z1


def _same_bounds(cells, bounds) -> bool:
    if not cells:
        return False
    x0, y0, z0, x1, y1, z1 = _ints(bounds)
    xs, ys, zs = zip(*cells)
    return (min(xs), min(ys), min(zs), max(xs), max(ys), max(zs)) == (x0, y0, z0, x1, y1, z1)


def _plan_corner(p, cells) -> bool:
    """Outer corner of one horizontal slice: two perpendicular sides open, both backs filled."""
    x, y, z = p
    missing = [(dx, dz) for dx, dz in HORIZ if (x + dx, y, z + dz) not in cells]
    for i, a in enumerate(missing):
        for b in missing[i + 1:]:
            if a[0] * b[0] + a[1] * b[1] != 0:
                continue
            if (x - a[0], y, z - a[1]) in cells and (x - b[0], y, z - b[1]) in cells:
                return True
    return False


def chamfer(model: Model, passes: int = 2) -> int:
    """Knock block corners off each layer. Bounds, lit voxels and part connectivity stay."""
    removed = 0
    if not model.voxels:
        return 0
    original = model.bounds()
    for _ in range(passes):
        cells = set(model.voxels)
        victims = []
        for p in sorted(cells):
            part = model.voxels[p][0]
            if protected_part(model, part) or not _plan_corner(p, cells):
                continue
            if any(_add(p, d) in cells and model.voxels[_add(p, d)][0].startswith("emit_") for d in NEIGHBOURS):
                continue
            victims.append(p)
        if not victims:
            break
        for p in victims:
            if p not in model.voxels:
                continue
            trial = set(model.voxels) - {p}
            if not _same_bounds(trial, original) or _components(trial) > _components(set(model.voxels)):
                continue
            del model.voxels[p]
            removed += 1
    return removed


# --- rounded rocks, ice and props ------------------------------------------
# theme: body, light (upper half), foot (bottom layer), topper (top surface cap)
ROCKY = (ROCK, ROCK_LIGHT, ROCK_SHADOW, CREAM)
MOSSY = (ROCK, ROCK_LIGHT, ROCK_SHADOW, SAGE)
BASALT = (ROCK_SHADOW, ROCK, DEEP_TEAL, ROCK_LIGHT)
ICY = (ICE, ICE_LIGHT, DEEP_TEAL, CREAM)
DUSTY = (SAND, CREAM, SOIL, CREAM)
SALTY = (ROCK_LIGHT, CREAM, ROCK, CREAM)

# name -> (theme, style). style: "dome" round mound, "layered" strata bands,
# "lichen" sage + cream patches on top, "accent" keeps shipped honey/teal spots.
THEMES = {
    "env_lichen_crust_rock": (MOSSY, "lichen"),
    "env_ventifact_rock": (ROCKY, "dome"),
    "env_ventifact_rock_b": (MOSSY, "dome"),
    "env_frost_rock": (ROCKY, "dome"),
    "env_layered_outcrop": (MOSSY, "layered"),
    "env_basalt_rubble_variant": (BASALT, "dome"),
    "env_crater_rim_small": (MOSSY, "dome"),
    "env_ice_cliff_chunk": (ICY, "dome"),
    "env_frost_patch": (ICY, "dome"),
    "env_dust_drift": (DUSTY, "dome"),
    "polar_frost_drift": (ICY, "dome"),
    "zone_basalt_pillar_stub": (BASALT, "dome"),
    "zone_moon_regolith_boulder": (ROCKY, "dome"),
    "zone_phobos_grooved_rock": (ROCKY, "layered"),
    "zone_valles_layered_slab": (ROCKY, "layered"),
    "zone_olympus_lava_bomb": (BASALT, "accent"),
    "zone_polar_co2_slab": (ICY, "dome"),
    "zone_salt_crust": (SALTY, "dome"),
    "zone_belt_ore_chunk": (ROCKY, "accent"),
    "zone_aquifer_mineral_crust": (SALTY, "accent"),
    "crystal_ore_fissure": (ROCKY, "crystal"),
    "crystal_ore_fan": (ROCKY, "crystal"),
    "crystal_ore_split": (ROCKY, "crystal"),
    "crystal_ore_seam": (ROCKY, "crystal"),
    "crystal_ore_arch": (ROCKY, "crystal"),
    "crystal_ore_fissure_depleted": (ROCKY, "dome"),
    "ore_fissure": (ROCKY, "crystal"),
    "cavern_crystal_grotto": (ROCKY, "crystal"),
}


def _round_plan(cols: dict, bounds) -> dict:
    """Drop outer plan corners of the column footprint while x/z bounds survive."""
    x0, _, z0, x1, _, z1 = _ints(bounds)
    for _ in range(2):
        cut = []
        for (x, z) in sorted(cols):
            missing = [(dx, dz) for dx, dz in HORIZ if (x + dx, z + dz) not in cols]
            corner = any(a[0] * b[0] + a[1] * b[1] == 0 for i, a in enumerate(missing) for b in missing[i + 1:])
            if corner and len(missing) == 2:
                cut.append((x, z))
        for key in cut:
            trial = {k: v for k, v in cols.items() if k != key}
            xs = [k[0] for k in trial]
            zs = [k[1] for k in trial]
            if trial and (min(xs), max(xs), min(zs), max(zs)) == (x0, x1, z0, z1):
                cols = trial
    return cols


def _smooth(model: Model) -> dict:
    """Column-height blur: a rounded mound in the shipped footprint and bounds."""
    bounds = model.bounds()
    x0, y0, z0, x1, y1, z1 = _ints(bounds)
    cols: dict = {}
    for (x, y, z), (part, _) in model.voxels.items():
        if protected_part(model, part):
            continue
        lo, hi = cols.get((x, z), (y, y))
        cols[(x, z)] = (min(lo, y), max(hi, y))
    cols = _round_plan(cols, bounds)
    floor = y0 - 1.5
    tops = {k: v[1] for k, v in cols.items()}
    for _ in range(2 if y1 - y0 >= 5 else 1):
        tops = _blur(cols, tops, floor)
    if max(tops.values()) < y1:
        peak = max(sorted(cols), key=lambda k: cols[k][1])
        tops[peak] = y1
        for dx, dz in HORIZ:
            k = (peak[0] + dx, peak[1] + dz)
            if k in tops:
                tops[k] = max(tops[k], y1 - 1)
    cells = {}
    for (x, z), top in tops.items():
        for y in range(cols[(x, z)][0], top + 1):
            cells[(x, y, z)] = True
    return cells


def _blur(cols: dict, heights: dict, floor: float) -> dict:
    tops = {}
    for (x, z), (lo, hi) in cols.items():
        hi = heights[(x, z)]
        total, weight = 4.0 * hi, 4.0
        for dx, dz in HORIZ:
            total += 2.0 * heights.get((x + dx, z + dz), floor)
            weight += 2.0
        for dx, dz in DIAG:
            total += heights.get((x + dx, z + dz), floor)
            weight += 1.0
        tops[(x, z)] = max(lo, min(hi + 1, int(math.floor(total / weight + 0.5))))
    return tops


def _paint(model: Model, cells: dict, theme, style: str, source: Model) -> None:
    body, light, foot, topper = theme
    part = _body_part(source)
    ys = [p[1] for p in cells]
    lo, hi = min(ys), max(ys)
    height = hi - lo + 1
    for (x, y, z) in sorted(cells):
        top = (x, y + 1, z) not in cells
        rel = (y - lo) / max(height - 1, 1)
        if height >= 3 and y == lo:
            color = foot
        elif style == "layered" and not (top and rel >= 0.55):
            color = (body, light)[((y - lo) // 2) % 2]
        elif top and (rel >= 0.62 or height <= 3):
            color = topper
            if style == "lichen" and ((x // 2) + (z // 3)) % 3 == 0:
                color = CREAM
        elif rel >= 0.45:
            color = light
        else:
            color = body
        if style == "accent" and (x, y, z) in source.voxels:
            spot = classify(source.voxels[(x, y, z)][1])
            if spot in (HONEY, TEAL, ORANGE) and not top:
                color = spot
            elif spot in (HONEY, TEAL, ORANGE):
                color = HONEY if spot == ORANGE else spot
        model.voxels[(x, y, z)] = (part, color)


def _crystal_rock(model: Model, theme) -> None:
    """Shape kept, corners chamfered; banded lilac with a deep-teal lining at the glow."""
    chamfer(model)
    body, light, foot, topper = theme
    rock = [p for p, (part, _) in model.voxels.items() if not protected_part(model, part)]
    if not rock:
        return
    ys = [p[1] for p in rock]
    lo, hi = min(ys), max(ys)
    height = hi - lo + 1
    cells = set(model.voxels)
    for p in sorted(rock):
        part = model.voxels[p][0]
        x, y, z = p
        top = (x, y + 1, z) not in cells
        rel = (y - lo) / max(height - 1, 1)
        near = any(
            (v := model.voxels.get((x + dx, y + dy, z + dz))) is not None and v[0].startswith("emit_")
            for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1)
        )
        if near:
            color = DEEP_TEAL
        elif height >= 3 and y == lo:
            color = foot
        elif top and rel >= 0.6 and height >= 4:
            color = topper
        elif rel >= 0.4:
            color = light
        else:
            color = body
        model.voxels[p] = (part, color)


def cutify(model: Model) -> Model:
    """A rounder, re-coloured copy. Same name, offset and bounding box."""
    theme, style = THEMES.get(model.name, (ROCKY, "dome"))
    if style == "crystal":
        out = copy_model(model)
        _crystal_rock(out, theme)
        return out
    out = _blank(model)
    cells = _smooth(model)
    for p in list(cells):
        if p in out.voxels:
            del cells[p]
    _paint(out, cells, theme, style, model)
    if out.bounds() != model.bounds() or _components(set(out.voxels)) > _components(set(model.voxels)):
        out = copy_model(model)  # never expected; keep the shipped shape, cute colours
        _crystal_rock(out, theme)
    return out


# --- hero sculpting ---------------------------------------------------------
class Sculpt:
    """Places voxels in local coordinates (0,0,0 = the model's min corner)."""

    def __init__(self, m: Model, b, part: str):
        self.m, self.part = m, part
        self.o = b[:3]
        self.w, self.h, self.d = b[3] - b[0] + 1, b[4] - b[1] + 1, b[5] - b[2] + 1

    def cell(self, x, y, z, color):
        p = (self.o[0] + x, self.o[1] + y, self.o[2] + z)
        cur = self.m.voxels.get(p)
        if cur is not None and protected_part(self.m, cur[0]):
            return
        self.m.put(self.part, *p, color)

    def get(self, x, y, z):
        v = self.m.voxels.get((self.o[0] + x, self.o[1] + y, self.o[2] + z))
        return None if v is None else v[1]

    def box(self, x0, x1, y0, y1, z0, z1, color):
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                for z in range(z0, z1 + 1):
                    self.cell(x, y, z, color)

    def slab(self, x0, x1, z0, z1, y, color, cut=1):
        """One rounded-rectangle layer: `cut` cells clipped off each corner."""
        for x in range(x0, x1 + 1):
            for z in range(z0, z1 + 1):
                ex = min(x - x0, x1 - x)
                ez = min(z - z0, z1 - z)
                if ex + ez < cut:
                    continue
                self.cell(x, y, z, color)

    def ball(self, cx, cy, cz, rx, ry, rz, color, only=None):
        for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
            for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
                for z in range(math.floor(cz - rz), math.ceil(cz + rz) + 1):
                    nx = (x + 0.5 - cx) / rx
                    ny = (y + 0.5 - cy) / ry
                    nz = (z + 0.5 - cz) / rz
                    if nx * nx + ny * ny + nz * nz <= 1.0 + 1e-6:
                        if only is None or self.get(x, y, z) in only:
                            self.cell(x, y, z, color)

    def capsule(self, a, b, r, color, steps=12):
        for i in range(steps + 1):
            t = i / steps
            c = [a[k] + (b[k] - a[k]) * t for k in range(3)]
            self.ball(c[0], c[1], c[2], r, r, r, color)

    def recolor_top(self, src, dst, min_y=-99):
        """Top-exposed cells of colour src at or above min_y become dst."""
        for (x, y, z), (part, c) in list(self.m.voxels.items()):
            ly = y - self.o[1]
            if c == src and ly >= min_y and (x, y + 1, z) not in self.m.voxels:
                self.m.voxels[(x, y, z)] = (part, dst)

    def recolor_below(self, src, dst, max_y):
        for (x, y, z), (part, c) in list(self.m.voxels.items()):
            if c == src and y - self.o[1] <= max_y:
                self.m.voxels[(x, y, z)] = (part, dst)

    def shine(self, src, dst, count=1):
        """Highest, most camera-facing (-x -z) cells of src get a highlight."""
        cells = [(p, v) for p, v in self.m.voxels.items() if v[1] == src
                 and (p[0], p[1] + 1, p[2]) not in self.m.voxels]
        cells.sort(key=lambda pv: (-pv[0][1], pv[0][0] + pv[0][2], pv[0]))
        for p, (part, _) in cells[:count]:
            self.m.voxels[p] = (part, dst)


def _cup(s: Sculpt, x0, x1, z0, z1, cut0=2, cut1=2):
    """Dark soil cup: a rounded base layer and a smaller lighter top layer."""
    s.slab(x0, x1, z0, z1, 0, SOIL_DARK, cut0)
    s.slab(x0 + 1, x1 - 1, z0 + 1, z1 - 1, 1, SOIL_TOP, cut1)


# --- crops ------------------------------------------------------------------
def crop_stage_0(m, b):
    """Sprout: two round seed leaves on a little soil cup."""
    s = Sculpt(m, b, "crop")
    _cup(s, 0, 5, 0, 5, 1, 1)
    s.box(2, 3, 1, 1, 2, 3, SAGE_DARK)
    s.box(1, 2, 2, 2, 3, 4, SAGE)
    s.box(3, 4, 2, 2, 1, 2, SAGE_LIGHT)


def crop_stage_1(m, b):
    """Seedling: a stub stem and two big round leaves."""
    s = Sculpt(m, b, "crop")
    _cup(s, 0, 7, 0, 5, 2, 1)
    s.box(3, 4, 1, 4, 2, 3, SAGE_DARK)
    s.ball(2.2, 4.0, 3.9, 2.0, 0.95, 1.7, SAGE)
    s.ball(5.8, 4.6, 2.1, 2.0, 0.95, 1.7, SAGE_LIGHT)


def crop_stage_2(m, b):
    """Leafy: four low leaves, two upper ones and a small honey bud."""
    s = Sculpt(m, b, "crop")
    _cup(s, 1, 8, 1, 8)
    s.box(4, 5, 1, 7, 4, 5, SAGE_DARK)
    s.ball(2.1, 3.4, 5.0, 2.2, 0.95, 1.7, SAGE_DARK)
    s.ball(7.9, 3.4, 5.0, 2.2, 0.95, 1.7, SAGE)
    s.ball(5.0, 3.0, 2.1, 1.7, 0.95, 2.2, SAGE)
    s.ball(5.0, 3.0, 7.9, 1.7, 0.95, 2.2, SAGE_DARK)
    s.ball(3.4, 5.8, 6.4, 1.7, 0.85, 1.5, SAGE_LIGHT)
    s.ball(6.6, 6.2, 3.6, 1.7, 0.85, 1.5, SAGE_LIGHT)
    s.ball(5.0, 8.4, 5.0, 1.3, 1.45, 1.3, HONEY)
    s.shine(HONEY, CREAM, 1)


def crop_stage_3(m, b):
    """Fruiting: a wide leaf skirt and one big round honey fruit with a stalk."""
    s = Sculpt(m, b, "crop")
    _cup(s, 2, 9, 2, 9)
    s.box(5, 6, 1, 7, 5, 6, SAGE_DARK)
    s.ball(2.4, 3.0, 6.0, 2.6, 1.0, 2.0, SAGE_DARK)
    s.ball(9.6, 3.0, 6.0, 2.6, 1.0, 2.0, SAGE)
    s.ball(6.0, 3.0, 2.4, 2.0, 1.0, 2.6, SAGE)
    s.ball(6.0, 3.0, 9.6, 2.0, 1.0, 2.6, SAGE_DARK)
    s.ball(4.0, 5.6, 7.0, 1.9, 0.9, 1.6, SAGE_LIGHT)
    s.ball(8.0, 5.9, 5.0, 1.9, 0.9, 1.6, SAGE_LIGHT)
    s.ball(6.0, 9.6, 6.0, 2.9, 2.7, 2.9, HONEY)
    s.recolor_below(HONEY, ORANGE, 7)
    s.shine(HONEY, CREAM, 2)
    s.box(5, 6, 12, 12, 5, 6, SAGE_DARK)
    s.box(6, 7, 13, 13, 6, 6, SAGE)


def crop_stage_wilted(m, b):
    """Droopy: the stem hooks over, the faded head hangs and the leaves flop to the soil."""
    s = Sculpt(m, b, "crop")
    _cup(s, 2, 9, 2, 9)
    s.capsule((5.5, 3.6, 5.5), (1.4, 1.8, 6.6), 0.9, WILT_DARK)
    s.ball(1.5, 1.6, 6.6, 1.4, 0.7, 1.2, WILT)
    s.capsule((5.5, 3.0, 5.5), (6.2, 1.6, 1.2), 0.9, WILT_DARK)
    s.ball(6.2, 1.4, 1.3, 1.2, 0.7, 1.3, WILT)
    s.capsule((5.5, 2.6, 6.0), (6.4, 1.8, 10.6), 0.9, WILT_DARK)
    s.ball(6.4, 1.6, 10.4, 1.2, 0.7, 1.3, WILT)
    s.capsule((5.5, 1.5, 5.5), (5.8, 6.5, 5.5), 1.0, WILT_DARK)
    s.capsule((5.8, 6.5, 5.5), (7.2, 8.6, 5.5), 1.0, WILT_DARK)
    s.capsule((7.2, 8.6, 5.5), (9.4, 8.3, 5.5), 1.0, WILT_DARK)
    s.capsule((9.4, 8.3, 5.5), (10.4, 6.4, 5.5), 1.0, WILT_DARK)
    s.ball(10.6, 5.0, 5.8, 1.35, 1.5, 1.35, CREAM)
    s.ball(10.6, 4.0, 5.8, 1.0, 0.8, 1.0, WILT)


# --- tubers -----------------------------------------------------------------
def tuber_stage_0(m, b):
    """A honey tuber top peeking out of the soil with a tiny clover."""
    s = Sculpt(m, b, "crop")
    _cup(s, 0, 5, 0, 5, 1, 1)
    s.box(2, 3, 1, 1, 2, 3, HONEY)
    s.cell(2, 2, 3, SAGE)
    s.cell(1, 2, 3, SAGE)
    s.cell(3, 2, 2, SAGE_LIGHT)
    s.cell(3, 2, 1, SAGE_LIGHT)


def tuber_stage_1(m, b):
    s = Sculpt(m, b, "crop")
    _cup(s, 0, 5, 0, 5, 1, 1)
    s.box(2, 3, 1, 2, 2, 3, HONEY)
    s.box(2, 3, 3, 3, 2, 3, SAGE_DARK)
    s.ball(1.6, 3.9, 4.2, 1.5, 0.8, 1.4, SAGE)
    s.ball(4.4, 3.9, 1.8, 1.5, 0.8, 1.4, SAGE_LIGHT)
    s.ball(4.4, 3.6, 4.4, 1.2, 0.7, 1.2, SAGE_DARK)


def tuber_stage_2(m, b):
    s = Sculpt(m, b, "crop")
    _cup(s, 1, 8, 1, 8)
    s.ball(3.4, 2.0, 3.4, 1.7, 1.3, 1.7, HONEY)
    s.ball(6.4, 1.8, 2.6, 1.4, 1.1, 1.4, HONEY)
    s.box(4, 5, 2, 5, 4, 5, SAGE_DARK)
    s.ball(2.0, 4.2, 6.2, 2.1, 0.9, 1.6, SAGE)
    s.ball(8.0, 4.2, 5.0, 2.1, 0.9, 1.6, SAGE_DARK)
    s.ball(5.6, 4.6, 8.0, 1.6, 0.9, 2.1, SAGE_DARK)
    s.ball(6.2, 4.4, 2.0, 1.5, 0.8, 2.1, SAGE)
    s.ball(4.0, 6.5, 5.6, 1.1, 1.4, 0.9, SAGE_LIGHT)
    s.ball(6.0, 5.9, 4.4, 1.1, 1.3, 0.9, SAGE_LIGHT)
    s.shine(HONEY, HONEY_LIGHT, 2)


def tuber_stage_3(m, b):
    """Ripe: three fat round tubers bulging out of the front of the cup, leaves behind."""
    s = Sculpt(m, b, "crop")
    _cup(s, 1, 10, 1, 10, 3, 2)
    s.box(5, 6, 2, 5, 5, 6, SAGE_DARK)
    s.ball(9.4, 4.4, 6.4, 2.4, 1.0, 2.0, SAGE_DARK)
    s.ball(6.4, 4.4, 9.4, 2.0, 1.0, 2.4, SAGE)
    s.ball(8.4, 5.7, 8.4, 2.0, 0.95, 2.0, SAGE_LIGHT)
    s.ball(6.4, 5.0, 6.4, 1.6, 1.0, 1.6, SAGE)
    s.ball(3.6, 2.7, 3.6, 2.0, 1.8, 2.0, HONEY)
    s.ball(2.0, 2.2, 7.6, 1.9, 1.6, 1.7, ORANGE)
    s.ball(7.6, 2.2, 2.0, 1.7, 1.6, 1.9, ORANGE)
    s.shine(HONEY, HONEY_LIGHT, 2)
    s.shine(ORANGE, HONEY, 2)


def tuber_stage_wilted(m, b):
    """Shrivelled clay tubers under limp straw leaves flopped flat on the soil."""
    s = Sculpt(m, b, "crop")
    _cup(s, 1, 10, 1, 10, 3, 2)
    s.ball(3.6, 2.0, 3.8, 1.7, 1.1, 1.5, CLAY)
    s.ball(7.0, 1.8, 3.0, 1.3, 0.9, 1.2, CLAY)
    s.ball(1.8, 1.9, 7.4, 2.2, 0.7, 1.6, WILT_DARK)
    s.ball(10.0, 1.9, 5.6, 2.2, 0.7, 1.6, WILT)
    s.ball(5.2, 1.8, 1.8, 1.6, 0.7, 2.0, WILT)
    s.ball(6.4, 1.8, 10.2, 1.6, 0.7, 2.0, WILT_DARK)
    s.capsule((6.0, 2.0, 6.0), (6.6, 4.0, 6.0), 0.9, WILT_DARK)
    s.capsule((6.6, 4.0, 6.0), (8.6, 2.6, 6.2), 0.9, WILT_DARK)
    s.ball(8.8, 2.4, 6.2, 1.0, 0.8, 1.0, CREAM)


# --- plants -----------------------------------------------------------------
def bitterberry_shrub(m, b):
    """A round sage cloud bush with chunky honey and orange berries."""
    s = Sculpt(m, b, "prop")
    s.slab(2, 7, 2, 7, 0, SOIL_DARK, 2)
    s.ball(5.0, 3.4, 5.0, 4.7, 2.6, 4.7, SAGE_DARK)
    s.ball(3.6, 5.2, 4.0, 2.8, 2.4, 2.6, SAGE)
    s.ball(6.6, 5.4, 6.2, 2.8, 2.4, 2.6, SAGE)
    s.ball(5.0, 6.6, 5.0, 2.4, 2.0, 2.4, SAGE)
    s.recolor_top(SAGE, SAGE_LIGHT, 6)
    berries = ((0.6, 4.2, 3.0, HONEY), (2.4, 2.8, 0.8, ORANGE), (1.2, 5.4, 6.4, ORANGE),
               (5.2, 6.0, 1.4, HONEY), (3.4, 7.4, 2.6, ORANGE), (8.4, 3.6, 1.8, HONEY),
               (1.6, 2.4, 8.0, HONEY))
    for cx, cy, cz, color in berries:
        s.ball(cx, cy, cz, 1.1, 1.1, 1.1, color)


def plateau_poppy(m, b):
    """A leaf rosette, one tall honey poppy with an ink eye and a smaller bud."""
    s = Sculpt(m, b, "prop")
    s.slab(1, 6, 1, 6, 0, SAGE_DARK, 2)
    s.ball(1.8, 0.9, 4.2, 1.9, 0.9, 1.5, SAGE)
    s.ball(6.2, 0.9, 3.8, 1.9, 0.9, 1.5, SAGE)
    s.ball(4.2, 0.9, 1.8, 1.5, 0.9, 1.9, SAGE)
    s.ball(3.8, 0.9, 6.2, 1.5, 0.9, 1.9, SAGE)
    s.box(3, 4, 1, 2, 3, 4, SAGE_DARK)
    s.box(4, 4, 3, 7, 4, 4, SAGE_DARK)
    s.cell(3, 5, 4, SAGE)
    s.ball(4.5, 8.6, 4.5, 2.4, 1.3, 2.4, HONEY)
    s.box(4, 5, 9, 9, 4, 5, ORANGE)
    s.box(4, 4, 10, 10, 4, 4, INK)
    s.box(5, 5, 1, 4, 5, 5, SAGE_DARK)
    s.ball(5.5, 5.3, 5.5, 1.3, 0.9, 1.3, HONEY)
    s.cell(5, 5, 5, ORANGE)


def _moss(m, b, living: bool):
    s = Sculpt(m, b, "prop")
    top = s.h - 1
    s.ball(9.0, 1.4, 7.0, 5.0, 2.4, 4.75, ROCK)
    s.recolor_below(ROCK, ROCK_SHADOW, 0)
    cushion, light = (SAGE, SAGE_LIGHT) if living else (WILT, CREAM)
    s.ball(4.4, 1.2, 4.6, 4.4, 2.4, 4.2, cushion)
    s.ball(8.6, top + 0.5 - 2.25, 6.2, 3.6, 2.3, 3.4, cushion)
    s.ball(11.0, 1.4, 9.2, 2.6, 1.6, 2.2, cushion)
    s.recolor_top(cushion, light, top - 1)
    s.recolor_below(cushion, SAGE_DARK if living else WILT_DARK, 0)
    if living:
        for x, z in ((3, 3), (6, 6), (9, 4)):
            for y in range(top, -1, -1):
                if s.get(x, y, z) is not None:
                    s.cell(x, y, z, HONEY)
                    break


def env_greenhouse_moss_patch(m, b):
    _moss(m, b, True)


def env_greenhouse_moss_patch_dormant(m, b):
    _moss(m, b, False)


def env_hematite_blueberries(m, b):
    """A pale sand patch dotted with round deep-teal 'blueberries'."""
    s = Sculpt(m, b, "prop")
    s.slab(0, 11, 2, 9, 0, ROCK_LIGHT, 2)
    s.slab(2, 9, 0, 11, 0, ROCK_LIGHT, 2)
    s.slab(1, 10, 1, 10, 0, ROCK_LIGHT, 3)
    spots = ((2.5, 4.5), (5.5, 2.5), (8.5, 4.5), (4.5, 7.5), (7.5, 8.5), (9.5, 7.0),
             (2.5, 8.5), (6.0, 5.5))
    for cx, cz in spots:
        s.ball(cx, 1.5, cz, 1.05, 1.05, 1.05, DEEP_TEAL)
    s.recolor_top(DEEP_TEAL, TEAL_DARK_LIGHT, 2)
    for cx, cz in ((4.0, 4.0), (8.0, 2.0), (3.5, 10.0), (10.5, 5.0)):
        s.cell(int(cx), 1, int(cz), DEEP_TEAL)


def polar_ice_spire(m, b):
    """Three stacked snowballs and a round tip, pale ice with a teal belly. Not a cone."""
    s = Sculpt(m, b, "prop")
    w, h = s.w, s.h
    c = w / 2
    s.ball(c, 1.2, c, w / 2 + 0.05, 3.0, w / 2 + 0.05, DEEP_TEAL)
    s.ball(c, 3.6, c, w / 2 - 0.6, 3.6, w / 2 - 0.6, ICE)
    s.ball(c, 10.8, c, 4.2, 4.2, 4.2, TEAL)
    s.ball(c, 11.0, c, 3.6, 3.8, 3.6, ICE)
    s.ball(c, 16.8, c, 2.8, 3.2, 2.8, ICE)
    s.ball(c, h - 1.9, c, 1.7, 1.9, 1.7, CREAM)
    s.recolor_top(ICE, ICE_LIGHT)


def zone_lava_glass_shard(m, b):
    """Chunky teal glass shards leaning out of a lilac rock socket."""
    s = Sculpt(m, b, "prop")
    s.ball(4.5, 1.2, 4.5, 3.9, 2.2, 3.6, ROCK)
    s.recolor_below(ROCK, ROCK_SHADOW, 0)
    s.capsule((4.4, 2.5, 5.2), (2.4, 9.8, 8.3), 1.9, DEEP_TEAL)
    s.capsule((5.4, 2.5, 3.8), (8.5, 6.0, 1.9), 1.6, DEEP_TEAL)
    s.capsule((3.6, 2.0, 3.6), (1.5, 4.4, 2.6), 1.3, DEEP_TEAL)
    s.recolor_top(DEEP_TEAL, TEAL)
    s.shine(TEAL, CREAM, 3)


HEROES = {
    "crop_stage_0": crop_stage_0,
    "crop_stage_1": crop_stage_1,
    "crop_stage_2": crop_stage_2,
    "crop_stage_3": crop_stage_3,
    "crop_stage_wilted": crop_stage_wilted,
    "tuber_stage_0": tuber_stage_0,
    "tuber_stage_1": tuber_stage_1,
    "tuber_stage_2": tuber_stage_2,
    "tuber_stage_3": tuber_stage_3,
    "tuber_stage_wilted": tuber_stage_wilted,
    "bitterberry_shrub": bitterberry_shrub,
    "plateau_poppy": plateau_poppy,
    "env_greenhouse_moss_patch": env_greenhouse_moss_patch,
    "env_greenhouse_moss_patch_dormant": env_greenhouse_moss_patch_dormant,
    "env_hematite_blueberries": env_hematite_blueberries,
    "polar_ice_spire": polar_ice_spire,
    "zone_lava_glass_shard": zone_lava_glass_shard,
}


# --- hero finishing ---------------------------------------------------------
def _clip(model: Model, bounds) -> None:
    for p in list(model.voxels):
        if not _inside(p, bounds) and not protected_part(model, model.voxels[p][0]):
            del model.voxels[p]


def _unify(model: Model, part: str) -> None:
    """Join separate clumps with a short face-connected bridge so a plant stays one piece."""
    while True:
        groups = _groups(set(model.voxels))
        if len(groups) <= 1:
            return
        anchor = groups[0]
        best = None
        for group in groups[1:]:
            for p in anchor:
                for other in group:
                    dist = abs(p[0] - other[0]) + abs(p[1] - other[1]) + abs(p[2] - other[2])
                    if best is None or dist < best[0]:
                        best = (dist, p, other)
        start, end = best[1], best[2]
        owned, color = model.voxels[start]
        if protected_part(model, owned):
            owned, color = part, ROCK
        cursor = list(start)
        for axis in (0, 1, 2):
            step = 1 if end[axis] > cursor[axis] else -1
            while cursor[axis] != end[axis]:
                cursor[axis] += step
                pos = tuple(cursor)
                current = model.voxels.get(pos)
                if current is None or not protected_part(model, current[0]):
                    model.put(owned, *pos, color)


def _pin_bounds(model: Model, bounds, part: str) -> None:
    """Stamp a face-connected bridge out to any bounding face the sculpt missed."""
    x0, y0, z0, x1, y1, z1 = _ints(bounds)
    for axis, val in ((0, x0), (0, x1), (1, y0), (1, y1), (2, z0), (2, z1)):
        if any(p[axis] == val for p in model.voxels):
            continue
        nearest = min(model.voxels, key=lambda p: (abs(p[axis] - val), p[1], p[0], p[2]))
        owned, color = model.voxels[nearest]
        if protected_part(model, owned):
            owned, color = part, ROCK
        step = 1 if val > nearest[axis] else -1
        cursor = list(nearest)
        while cursor[axis] != val:
            cursor[axis] += step
            pos = tuple(cursor)
            current = model.voxels.get(pos)
            if current is None or not protected_part(model, current[0]):
                model.put(owned, *pos, color)


def _finish(base: Model, sculpted: Model) -> Model:
    bounds = base.bounds()
    part = _body_part(base)
    _clip(sculpted, bounds)
    _unify(sculpted, part)
    _pin_bounds(sculpted, bounds, part)
    _unify(sculpted, part)
    for pos, value in base.voxels.items():
        if protected_part(base, value[0]):
            sculpted.voxels[pos] = value
    return sculpted


def sculpt_report(name: str) -> tuple:
    """(bounds before finishing, shipped bounds, clumps before finishing) for tuning heroes."""
    base, _ = base_model(name)
    out = _blank(base)
    HEROES[name](out, _ints(base.bounds()))
    _clip(out, base.bounds())
    return out.bounds(), base.bounds(), _components(set(out.voxels))


def build_hero(model: Model) -> Model:
    out = _blank(model)
    HEROES[model.name](out, _ints(model.bounds()))
    return _finish(model, out)


# Smooth render shells. The source grid remains authoritative for placement and parts.
ICE_FORMS = {
    # Main lobe centre, horizontal radii, shoulder height, profile exponent.
    "polar_ice_spire": (.52, .56, .29, .32, .51, .97),
    "polar_frost_drift": (.36, .55, .36, .43, .62, 1),
    "env_ice_cliff_chunk": (.61, .59, .38, .4, .76, .64),
    "zone_polar_co2_slab": (.47, .49, .46, .45, .47, .56),
}
GEMS = {"zone_lava_glass_shard", *ORE_CLUSTER_NAMES, "crystal_ore_fissure_depleted",
        "ore_fissure", "cavern_crystal_grotto"}
PLANTS = FIELD_SIZES.keys() | {name for name in HEROES if "_stage_" in name} | {"bitterberry_shrub", "plateau_poppy"}


class NatureShell(MeshModel):
    def __init__(self, model):
        super().__init__(model.name, model.offset)
        self.part = _body_part(model)
        self.glass_parts = set(model.glass_parts)
        # Each sculpted cluster shares one material across all its guide crystals.
        materials = {v for v in model.voxels.values() if v[0].startswith("emit_")}
        if len(materials) > 1:
            raise ValueError(f"{model.name} needs per-crystal material mapping")
        self.glow = materials.pop() if materials else None

    def blob(self, color, center, radii, profile=1):
        self.add(self.part, color, superquadric(center, radii, profile, .96, lat=12, lon=20))

    def fit(self, bounds):
        # Fit the whole composition once, including off-centre and buried origins.
        low, high = np.asarray(self.bounds()) - self.offset
        scale = (np.subtract(bounds[1], bounds[0]) + 1) / (high - low)
        for colors in self.parts.values():
            for chunks in colors.values():
                for p, n, _ in chunks:
                    p[:] = (p - low) * scale + bounds[0]
                    n /= scale
                    n /= np.linalg.norm(n, axis=1, keepdims=True)


def _ice(s):
    x, z, rx, rz, shoulder, profile = ICE_FORMS[s.name]
    s.blob(TEAL_DARK_LIGHT, (.5, .11, .5), (.5, .11, .5))
    s.blob(ICE, (.5, .175, .5), (.49, .17, .49))
    # A continuous taper with a slight sideways curl at the crest.
    p, n, faces = superquadric((0, .55, 0), (rx, .45, rz), profile, .89)
    y = p[:, 1]
    taper = .83 if s.name == "polar_ice_spire" else .34
    width = 1 + taper*(.5-y)
    n[:, (0, 2)] /= width[:, None]
    n[:, 1] += taper*(p[:, 0]*n[:, 0] + p[:, 2]*n[:, 2]) - .27*y*n[:, 0]
    p[:, 0] = x + width*p[:, 0] + .135*y*y
    p[:, 2] = z + width*p[:, 2]
    crest = y[faces].mean(axis=1) > .79
    for mask, color in ((crest, ICE_LIGHT), (~crest, ICE)):
        s.add(s.part, color, (p.copy(), n.copy(), faces[mask]))
    for u, v, h, r in ((.2, .46, shoulder, .19), (.74, .35, .7*shoulder, .22),
                       (.38, .23, .48*shoulder, .18)):
        s.blob(ICE_LIGHT, (u, .15+h/2, v), (r, h/2, r), .88)


def _gem(s, x, z, dx, dz, height, radius, base=.15):
    """Six flat sides and a bevelled crown."""
    def ring(t, r):
        return np.array([(x+t*dx+r*radius*math.cos(a), base+t*(height-base),
                          z+t*dz+r*radius*math.sin(a)) for a in np.arange(6)*math.pi/3])

    foot, rim = ring(0, 1), ring(.71, .66)
    tip = ring(1, 0)[0]
    for i in range(6):
        a, b, c, d = foot[i-1], foot[i], rim[i], rim[i-1]
        for points, color in (([a, d, c, b], (DEEP_TEAL, TEAL_DARK_LIGHT, ICE,
                                             TEAL_DARK_LIGHT, DEEP_TEAL, ICE)[i]),
                              ([d, tip, c], ICE_LIGHT if i % 2 else ICE)):
            part = s.part
            if s.glow:
                part, color = s.glow
            normal = np.cross(points[1]-points[0], points[2]-points[0])
            normal /= np.linalg.norm(normal)
            faces = [(0, 1, 2)] if len(points) == 3 else [(0, 1, 2), (0, 2, 3)]
            s.add(part, color, (points, [normal]*len(points), faces))


def _grotto(s):
    # Face -Z. Recess the opening behind two staggered basalt buttresses.
    s.blob("#453664", (.5, .065, .46), (.51, .075, .49), .48)
    s.blob("#201636", (.5, .39, .72), (.48, .53, .27), .57)
    s.blob("#100D29", (.5, .31, .51), (.34, .42, .09), .72)
    for x, y, z, w, h, color in (
            (.11, .23, .47, .16, .23, "#655689"),
            (.14, .55, .51, .14, .21, "#8875AE"),
            (.86, .31, .53, .14, .32, "#76649E"),
            (.80, .68, .54, .18, .19, "#9684BD"),
            (.27, .77, .52, .21, .16, "#A292C6"),
            (.53, .85, .55, .24, .15, "#8272AD")):
        s.blob(color, (x, y, z), (w, h, .31), .46)
    for x, dx, height in ((.12, -.09, .39), (.21, .04, .26), (.72, -.06, .23),
                          (.81, -.01, .42), (.90, .1, .32)):
        _gem(s, x, .16, dx, -.06, height, .075, base=.06)


def _crystals(s):
    if s.name == "cavern_crystal_grotto":
        return _grotto(s)
    spent = s.name.endswith("depleted")
    s.blob(ROCK, (.5, .14, .5), (.5, .14, .5))
    s.blob(ROCK_SHADOW, (.49, .21, .52), (.38, .09, .29))
    for x, z, r in ((.21, .33, .14), (.66, .22, .1), (.78, .64, .17), (.36, .81, .09)):
        s.blob(ROCK_LIGHT, (x, .19, z), (r, .83*r, r))
    if spent:
        s.blob(INK, (.49, .27, .5), (.28, .04, .14))
        for x, z in ((.24, .55), (.64, .32), (.72, .56)):
            s.blob(TEAL_DARK_LIGHT, (x, .29, z), (.08, .08, .07), .68)
        return
    lava = s.name == "zone_lava_glass_shard"
    lean = -1 if s.name == "ore_fissure" else 1
    for x, z, dx, dz, h, r in ((.51, .6, .14, .09, 1, .16), (.39, .51, -.24, .04, .74, .13),
                               (.63, .46, .26, -.11, .61, .12), (.48, .36, -.09, -.19, .52, .105),
                               (.29, .63, -.14, .17, .46, .08)):
        if lava:
            dx, dz = -1.56*dx, -.8*dz
            if h < 1:
                h *= .81
        _gem(s, .5+lean*(x-.5), z, lean*dx, dz, .2+(h-.2), r)


def _leaf(s, angle, y, length, rise, drop, wilt):
    # Bend a thin oval along its midrib, keeping a shared edge at the pale tip.
    p, n, faces = superquadric((.5, 0, 0), (.5, .038, .24), 1, 1.23, lat=8, lon=20)
    t = p[:, 0].copy()
    p[:, 1] += rise*t - drop*t*t
    n[:, 0] -= (rise-2*drop*t)*n[:, 1]
    c, b = math.cos(angle), math.sin(angle)
    rot = np.array([[c, 0, b], [0, 1, 0], [-b, 0, c]])
    pale = t[faces].mean(axis=1) > .76
    for mask, color in ((pale, WILT if wilt else SAGE_LIGHT), (~pale, WILT_DARK if wilt else SAGE)):
        s.add(s.part, color, (p @ rot * length + (.5, y, .5), n @ rot, faces[mask]))


def _field_plant(s: NatureShell, stage: str) -> None:
    wilt = stage == "wilted"
    ripe = stage == "3"
    fruit = stage in ("2", "3", "wilted")
    dark, light = (WILT_DARK, WILT) if wilt else (SAGE_DARK, SAGE_LIGHT)

    def stem(points: list[tuple[float, float, float]], radius: float, color: str) -> None:
        s.add(s.part, color, tube(points, radius, 8))

    def bead(color: str, x: float, y: float, z: float, r: float) -> None:
        s.add(s.part, color, superquadric((x, y, z), (r, r, r), lat=8, lon=12))

    if s.name.startswith("reed"):
        # Fan across the camera so even the short outer shoots break the skyline.
        for i, (d, h) in enumerate(((0, .96), (-.23, .72), (.23, .81), (-.11, .86), (.11, .66))):
            if i >= (1 if stage == "0" else 5 if ripe else 3):
                break
            x, z = .5+d, .5-.7*d
            line = [(.5+d*.38, .12, .5-d*.3), (x, h, z)]
            if wilt:
                x += .2
                h -= .32
                line.extend([(x-.06, h+.27, z), (x, h, z)])
            stem(line, .045, dark if i % 2 else light)
            if fruit:
                r = .087 if ripe else .058
                s.blob(WILT if wilt else HONEY_LIGHT if ripe else CREAM,
                       (x, h, z), (r, r*1.78, r), .65)
        if stage != "0":
            for a in (2.4, -.74):
                _leaf(s, a, .15, .46, .92, .78, wilt)
    elif s.name.startswith("pod"):
        if stage == "0":
            for d in (-.1, .1):
                s.blob(ICE_LIGHT, (.5+d, .225, .5-d), (.125,)*3)
            return
        for d, y in ((-.23, .31), (.23, .31), (0, .44)):
            s.blob(dark if d else light, (.5+d, y, .5-d*.6), (.29, .24, .29))
        if fruit:
            # Two rows face the farm camera. A blue rim keeps the pale centres legible.
            for y, count in ((.34, 4), (.55, 3)):
                for i in range(count if ripe or wilt else 1):
                    d = (i-(count-1)*.5)*.18 if ripe or wilt else 0
                    x, z = .68+d, .68-d
                    r = .127 if ripe else .077
                    bead(WILT_DARK if wilt else POD_BLUE, x, y, z, r)
                    bead(WILT if wilt else ICE_LIGHT, x+.28*r, y+.32*r, z+.28*r, .83*r)
    elif s.name.startswith("vine"):
        stem([(.5, .08, .5), (.5, 1, .5)], .061, ROCK)
        if stage == "0":
            _leaf(s, -.7, .15, .31, 1.3, .7, False)
            return
        top = .91 if fruit else .53
        stem([(.5+.083*math.cos(t*12), .13+t*(top-.13), .5+.083*math.sin(t*12))
              for t in np.linspace(0, 1, 25)], .037, dark)
        for i in range(4 if fruit else 2):
            _leaf(s, -.7+i*math.pi, .23+i*.18, .4 if fruit else .64, .85, 1.25 if wilt else .8, wilt)
        if fruit:
            for i in range(4 if ripe else 2):
                x, y, z = .61+(-1)**i*.13, .83-.166*i, .61-(-1)**i*.13
                r = .132 if ripe else .075
                stem([(.5, y+.04, .5), (x, y, z)], .026, dark)
                bead(WILT if wilt else BERRY, x, y, z, r)
                if not wilt:
                    bead(PINK, x+.25*r, y+.28*r, z+.25*r, .81*r)
                    bead(ICE_LIGHT, x+.22*r, y+.88*r, z+.62*r, .24*r)
    else:
        # A squash hugs the ground, even when its fruit fills the leaf skirt.
        for i in range(2 if not fruit else 6):
            _leaf(s, -.76+i*(math.pi if not fruit else math.pi/3), .16,
                  .77 if stage == "1" else .53, .53, .46, False)
        if fruit:
            r = .35 if ripe else .15
            s.blob(HONEY, (.5, .17+r, .5), (r, r, r), .83)
            s.blob(CREAM, (.5+.54*r, .17+1.74*r, .5+.46*r), (.16*r,)*3)
            stem([(.5, .14+2*r, .5), (.56, .24+2*r, .5)], .037, dark)


def _plant(s):
    stage = s.name.split("_")[-1]
    wilt = stage == "wilted"
    tuber = s.name.startswith("tuber")
    young = stage in ("0", "1")
    r = .49 if young else .39
    s.blob(SOIL_TOP, (.5, .08, .5), (r, .08, r))
    for x, z, size in ((.34, .39, .57), (.64, .55, .62), (.45, .7, .4)):
        s.blob(SOIL, (x, .09, z), (size*r, .085, size*r))
    if s.name in FIELD_SIZES or s.name.startswith("crop_stage"):
        _field_plant(s, stage)
        return
    s.blob(ROCK, (.31, .138, .27), (.065, .04, .05))
    s.blob(ROCK_LIGHT, (.68, .134, .3), (.045, .032, .038))
    if s.name == "bitterberry_shrub":
        for x, y, z in ((.32, .42, .4), (.66, .45, .6), (.49, .65, .5)):
            s.blob(SAGE, (x, y, z), (.35, .33, .39))
        for i in range(9):
            a = i*2.4
            s.blob(HONEY if i%2 else ORANGE, (.5+.41*math.cos(a), .42+.16*(i%3),
                                               .5+.38*math.sin(a)), (.1, .11, .1))
        return
    poppy = s.name == "plateau_poppy"
    stem = .27 if tuber and wilt else .2 if young or tuber else .56 if wilt else .73
    s.add(s.part, WILT_DARK if wilt else SAGE_DARK, tube([(.5, .1, .5), (.5, stem, .5)], .034))
    count = {"0": 2, "1": 3, "2": 5}.get(stage, 7)
    for i in range(count):
        y = .16 + (stem-.16)*i/count if not poppy else .16
        if wilt:
            y += .065
        _leaf(s, .32+i*2.4, y, .46+.08*math.cos(i*1.7),
              .76 if wilt else .9+i*.08, .91 if wilt else .81, wilt)
    if tuber:
        for i, (x, z) in enumerate(((.4, .28), (.71, .4), (.25, .62))):
            if i and (young or (stage == "2" and i == 2)):
                break
            size = .085 if young else .145
            s.blob(CLAY if wilt else HONEY if i == 0 else ORANGE,
                   (x, .17, z), (size, size*.91, size*.87))
    elif poppy:
        for a in np.arange(6)*math.pi/3:
            s.blob(HONEY, (.5+.17*math.cos(a), .76, .5+.17*math.sin(a)), (.14, .09, .14))
        s.blob(INK, (.5, .81, .5), (.1, .09, .1))


ORE_SPECS = {
    # mound: (rx, rz, mh, lobe3, lobe5, phase)
    # cracks: (x, y, z, rx, ry, rz, yaw)
    # stones: (x, y, z, rx, ry, rz, yaw, pitch, color)
    # gems:   (x, z, dx, dz, height, radius, spin)
    # stumps: (x, z, dx, dz, height, radius, spin)
    "crystal_ore_fissure": (
        (4.55, 4.15, .72, .08, .04, .3),
        ((-.35, .52, -.18, 1.45, .26, .42, 28), (.75, .50, .34, 1.25, .24, .38, 22)),
        (
            (-2.35, .20, 1.45, .92, .48, .74, 24, 9, SOIL_TOP),
            (2.45, .18, -1.25, .86, .45, .68, -35, -8, CLAY),
            (1.55, .26, 1.95, .78, .46, .62, 52, 11, ROCK),
            (-1.65, .24, -1.95, .72, .44, .58, -18, -10, ROCK_LIGHT),
            (3.65, .10, .85, .58, .38, .48, 15, 7, SOIL_DARK),
            (-3.45, .10, -.95, .54, .36, .45, -42, 6, ROCK_SHADOW),
            (5.35, .04, 1.75, .36, .34, .31, 33, 8, ROCK),
            (-5.15, .04, 2.05, .33, .34, .30, -27, -6, CLAY),
            (2.15, .04, -5.25, .35, .34, .31, 61, 5, ROCK_LIGHT),
            (-3.95, .04, -4.10, .32, .33, .29, 12, -7, SOIL_TOP),
        ),
        (
            (.12, .08, .82, .42, 5.20, .86, .18),
            (-.88, .36, -.66, .28, 2.82, .54, .72),
            (.86, -.44, .44, -.54, 2.34, .46, 1.24),
            (-.36, -.52, -.30, -.36, 1.62, .35, .45),
        ),
        (
            (.12, .08, .18, .10, 1.38, .74, .18),
            (-.86, .34, -.16, .08, 1.12, .48, .72),
            (.84, -.42, .12, -.14, 1.00, .40, 1.24),
        ),
    ),
    "crystal_ore_fan": (
        (5.05, 3.95, .64, .07, .05, 1.1),
        ((-.85, .48, .15, 1.40, .24, .44, -16), (.85, .48, -.10, 1.45, .24, .42, 18)),
        (
            (-2.95, .18, -1.35, .96, .45, .72, -22, 8, CLAY),
            (2.85, .18, 1.30, .90, .44, .70, 31, -9, SOIL_TOP),
            (-.35, .22, -2.15, .82, .46, .64, 14, 10, ROCK),
            (1.75, .20, -1.85, .68, .42, .56, -48, -7, ROCK_LIGHT),
            (-3.85, .09, 1.25, .56, .37, .46, 38, 6, SOIL_DARK),
            (3.95, .09, -.95, .52, .36, .44, -19, 8, ROCK_SHADOW),
            (-5.55, .04, -.65, .35, .34, .30, 19, -5, ROCK_LIGHT),
            (5.45, .04, 1.55, .34, .34, .30, -41, 7, CLAY),
            (.85, .04, 5.15, .36, .34, .32, 54, -6, ROCK),
            (-1.95, .04, -4.95, .32, .33, .29, -12, 6, SOIL_TOP),
        ),
        (
            (-.32, .06, -.46, .24, 4.15, .66, .10),
            (.38, -.04, .56, -.18, 3.92, .64, .64),
            (-.92, .42, -.84, .88, 3.28, .52, 1.15),
            (.88, -.38, .78, -.86, 3.12, .50, .38),
            (-1.32, -.10, -1.36, -.12, 2.94, .55, .88),
            (1.30, .14, 1.38, .16, 2.78, .53, 1.42),
            (.08, .56, .14, 1.02, 2.24, .42, .52),
        ),
        (
            (-1.26, -.08, -.28, -.04, 1.04, .48, .88),
            (-.44, .16, -.12, .08, 1.24, .58, .10),
            (.36, -.06, .14, -.06, 1.18, .56, .64),
            (.86, -.34, .18, -.18, 1.02, .44, .38),
            (1.26, .12, .28, .04, .96, .46, 1.42),
        ),
    ),
    "crystal_ore_split": (
        (4.50, 4.45, .66, .06, .05, 2.0),
        ((-.10, .58, -.65, .52, .32, 1.45, 8), (.08, .58, .68, .50, .32, 1.40, -6)),
        (
            (-1.28, .82, -.12, 1.18, 1.36, 1.56, 10, -20, ROCK),
            (-1.52, .54, .65, .88, .92, .96, 24, -14, ROCK_LIGHT),
            (1.32, .76, .14, 1.14, 1.24, 1.48, -12, 22, ROCK_SHADOW),
            (1.48, .50, -.72, .84, .86, .92, -28, 15, ROCK),
            (-.25, .22, 2.35, .78, .44, .62, 42, 8, SOIL_TOP),
            (.30, .20, -2.40, .74, .42, .58, -36, -9, CLAY),
            (-3.45, .10, -1.65, .56, .37, .46, 19, 7, ROCK_LIGHT),
            (3.55, .10, 1.55, .54, .36, .45, -24, -6, SOIL_DARK),
            (-5.25, .04, 1.85, .36, .34, .31, -33, 6, ROCK),
            (5.15, .04, -2.05, .34, .34, .30, 47, -7, ROCK_LIGHT),
            (1.45, .04, 5.35, .35, .34, .31, 15, 5, CLAY),
            (-1.65, .04, -5.20, .32, .33, .29, -52, 6, SOIL_TOP),
        ),
        (
            (-.06, -.12, -.24, -.16, 4.55, .72, .26),
            (.10, .36, .30, .34, 3.78, .60, .84),
            (-.14, -.86, -.18, -.62, 3.02, .50, 1.36),
            (.14, .96, .22, .68, 2.56, .46, .52),
            (-.04, 1.42, -.12, .74, 2.12, .38, 1.04),
        ),
        (
            (-.12, -.84, -.06, -.14, 1.10, .44, 1.36),
            (-.05, -.12, -.08, -.05, 1.42, .62, .26),
            (.09, .36, .09, .10, 1.28, .52, .84),
            (.12, .98, .06, .16, 1.04, .40, .52),
        ),
    ),
    "crystal_ore_seam": (
        (5.45, 3.35, .60, .05, .04, .8),
        (
            (-2.15, .45, -.24, 1.35, .24, .38, 14),
            (-.65, .48, .12, 1.30, .25, .40, -10),
            (.95, .48, -.08, 1.30, .25, .40, 12),
            (2.35, .44, .22, 1.25, .23, .36, -14),
        ),
        (
            (-2.65, .20, 1.15, .86, .44, .62, 18, 9, SOIL_TOP),
            (-.85, .22, -1.25, .88, .46, .64, -14, -10, ROCK),
            (1.15, .22, 1.20, .84, .45, .60, 22, 8, CLAY),
            (2.85, .18, -1.05, .78, .42, .56, -26, -8, ROCK_LIGHT),
            (-4.15, .10, -.55, .56, .37, .46, 35, 6, ROCK_SHADOW),
            (4.25, .10, .65, .54, .36, .44, -31, 7, SOIL_DARK),
            (-5.75, .04, .95, .35, .34, .30, -18, 6, ROCK),
            (5.80, .04, -1.10, .34, .34, .30, 29, -5, CLAY),
            (.45, .04, 4.65, .36, .34, .31, 64, 6, ROCK_LIGHT),
            (-1.25, .04, -4.55, .32, .33, .29, -44, -6, SOIL_TOP),
        ),
        (
            (-2.45, -.22, -.52, -.18, 2.15, .42, .20),
            (-1.45, .06, -.24, .32, 3.16, .52, .74),
            (-.40, .14, -.12, -.28, 4.35, .68, 1.28),
            (.68, -.06, .18, .26, 3.82, .60, .44),
            (1.72, .08, .34, -.24, 2.86, .50, .96),
            (2.62, .24, .56, .20, 1.96, .38, 1.48),
        ),
        (
            (-2.38, -.20, -.12, -.05, .96, .38, .20),
            (-1.42, .06, -.06, .08, 1.14, .46, .74),
            (-.38, .12, -.04, -.08, 1.30, .58, 1.28),
            (.68, -.05, .06, .08, 1.20, .52, .44),
            (1.88, .12, .12, -.06, 1.00, .42, .96),
        ),
    ),
    "crystal_ore_arch": (
        (4.70, 4.55, .68, .09, .05, 2.7),
        ((-.48, .50, -.24, 1.35, .26, .44, 34), (1.35, .46, .95, 1.05, .23, .38, -28)),
        (
            (-2.15, .24, -1.55, .94, .50, .74, -28, 10, ROCK),
            (-.25, .22, 1.95, .86, .46, .66, 19, 9, SOIL_TOP),
            (2.45, .20, -.95, .82, .44, .64, 41, -8, CLAY),
            (2.55, .18, 2.05, .72, .42, .56, -34, 8, ROCK_LIGHT),
            (-3.65, .10, 1.15, .58, .38, .48, 26, -7, SOIL_DARK),
            (.85, .10, -3.35, .54, .36, .44, -15, 6, ROCK_SHADOW),
            (-5.30, .04, -.85, .36, .34, .31, 37, -6, ROCK_LIGHT),
            (5.10, .04, 1.95, .34, .34, .30, -23, 6, ROCK),
            (-.95, .04, 5.25, .35, .34, .31, -55, 5, CLAY),
            (2.35, .04, -5.05, .32, .33, .29, 14, -6, SOIL_TOP),
        ),
        (
            (-.68, -.32, -1.06, -.44, 4.95, .74, .14),
            (-.18, -.14, 1.12, -.52, 4.42, .68, .78),
            (1.48, .92, .34, .42, 2.46, .45, 1.22),
            (1.92, .74, .56, -.28, 2.08, .39, .48),
            (1.36, 1.34, -.26, .48, 1.74, .34, .94),
        ),
        (
            (-.66, -.30, -.22, -.10, 1.38, .64, .14),
            (-.18, -.14, .24, -.12, 1.28, .58, .78),
            (1.48, .92, .08, .10, .98, .40, 1.22),
            (1.86, .82, .12, -.06, .90, .35, .48),
        ),
    ),
}


def gem_count(name: str) -> int:
    return len(ORE_SPECS[name][3]) if name in ORE_SPECS else 5


def _tilt_rot(yaw_deg: float, pitch_deg: float = 0.0) -> np.ndarray:
    y, p = math.radians(yaw_deg), math.radians(pitch_deg)
    cy, sy, cp, sp = math.cos(y), math.sin(y), math.cos(p), math.sin(p)
    return np.array([[cy, sy * sp, sy * cp], [0.0, cp, -sp], [-sy, cy * sp, cy * cp]])


def _ore_gem(s: NatureShell, x: float, z: float, dx: float, dz: float,
             height: float, radius: float, spin: float = 0.0, base: float = .14) -> None:
    angles = spin + np.arange(6) * (math.pi / 3)

    def ring(t: float, r: float) -> np.ndarray:
        return np.array([(x + t * dx + r * radius * math.cos(a),
                          base + t * (height - base),
                          z + t * dz + r * radius * math.sin(a)) for a in angles])

    foot, rim = ring(0.0, 1.0), ring(.71, .66)
    tip = np.array([x + dx, height, z + dz])
    part, color = s.glow if s.glow else (s.part, TEAL)
    for i in range(6):
        a, b, c, d = foot[i - 1], foot[i], rim[i], rim[i - 1]
        for points, axis_t in (([a, d, c, b], .35), ([d, tip, c], .85)):
            pts = np.asarray(points, dtype=float)
            normal = np.cross(pts[1] - pts[0], pts[2] - pts[0])
            normal /= np.linalg.norm(normal)
            axis_pt = np.array([x + axis_t * dx, base + axis_t * (height - base), z + axis_t * dz])
            if np.dot(normal, pts.mean(0) - axis_pt) < 0:
                normal = -normal
            faces = [(0, 1, 2)] if len(pts) == 3 else [(0, 1, 2), (0, 2, 3)]
            s.add(part, color, (pts, [normal] * len(pts), faces))


def _ore_stump(s: NatureShell, x: float, z: float, dx: float, dz: float,
               height: float, radius: float, spin: float = 0.0, base: float = .08) -> None:
    angles = spin + np.arange(6) * (math.pi / 3)
    foot = np.array([(x + radius * math.cos(a), base, z + radius * math.sin(a)) for a in angles])
    top = np.array([(
        x + dx + .86 * radius * math.cos(a),
        height + .20 * radius * math.cos(a - spin - .45),
        z + dz + .86 * radius * math.sin(a),
    ) for a in angles])
    for i in range(6):
        pts = np.array([foot[i - 1], top[i - 1], top[i], foot[i]])
        normal = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        normal /= np.linalg.norm(normal)
        axis_pt = np.array([x + .5 * dx, .5 * (base + height), z + .5 * dz])
        if np.dot(normal, pts.mean(0) - axis_pt) < 0:
            normal = -normal
        s.add("stumps", ROCK if i % 2 else ROCK_SHADOW, (pts, [normal] * 4, [(0, 1, 2), (0, 2, 3)]))
    cap_n = np.cross(top[2] - top[0], top[4] - top[0])
    cap_n /= np.linalg.norm(cap_n)
    if cap_n[1] < 0:
        cap_n = -cap_n
    s.add("stumps", ROCK_LIGHT, (top, [cap_n] * 6, [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5)]))


ORE_STONE_FLOOR = -6.0   # deeper than one dig step (0.5 m), so dug ground never shows under a stone
ORE_STONE_LAT, ORE_STONE_LON = 10, 14


def _ore_stone(sx, sy, sz, rx, ry, rz, yaw, pitch):
    """A loose stone: its shape above the ground (model y 0) is the plain superquadric;
    below the ground the rows drop straight down to ORE_STONE_FLOOR in one piece with
    it, ending in a flat bottom, so ground dug away beside the cluster never leaves it
    floating. All of that part is underground on the ground as it was."""
    pos, nor, idx = superquadric((sx, sy, sz), (rx, ry, rz), .88, .92, _tilt_rot(yaw, pitch),
                                 lat=ORE_STONE_LAT, lon=ORE_STONE_LON)
    cols = ORE_STONE_LON + 1
    pos = pos.reshape(ORE_STONE_LAT + 1, cols, 3).copy()
    nor = nor.reshape(ORE_STONE_LAT + 1, cols, 3).copy()
    centre = np.array([sx, 0.0, sz])
    for j in range(cols):
        above = [i for i in range(ORE_STONE_LAT + 1) if pos[i, j, 1] >= 0.0]
        i0 = above[0] if above else 0
        if i0 < 2:
            continue
        edge = pos[i0, j].copy()           # the lowest vertex of this column at or above the ground
        side = edge - centre
        side[1] = 0.0
        side /= max(np.linalg.norm(side), 1e-9)
        for i in range(1, i0):
            pos[i, j] = (edge[0], edge[1] + (ORE_STONE_FLOOR - edge[1]) * (i0 - i) / (i0 - 1), edge[2])
            nor[i, j] = side
        pos[0, j] = (sx, ORE_STONE_FLOOR, sz)
        nor[0, j] = (0.0, -1.0, 0.0)
    return pos.reshape(-1, 3), nor.reshape(-1, 3), idx


def _ore_cluster(s: NatureShell) -> None:
    (rx, rz, mh, lobe3, lobe5, phase), cracks, stones, gems, stumps = ORE_SPECS[s.name]
    a = np.arange(48) * (2 * math.pi / 48)
    rad = 1.0 + lobe3 * np.sin(3 * a + phase) + lobe5 * np.cos(5 * a - .7 * phase)
    plan = np.column_stack((rx * rad * np.cos(a), rz * rad * np.sin(a)))
    rip = .08 * np.sin(3 * a + .6 + phase) + .05 * np.cos(4 * a - phase)
    cute_terrain._loft(s, (0.0, 0.0), plan, [
        # A straight skirt reaches ~0.9 m down (a dug step is 0.5 m, and the spot sits on a slope) so ground dug away beside the
        # cluster never shows a gap under the rim.
        (0.0, -6.0), (.7, -5.98), (.97, -5.8), (1.0, -4.4), (.99, -2.2),
        (.96, -.42), (1.0, -.15 + .35 * rip), (.86, .08 + .7 * rip),
        (.66, .48 * mh + rip), (.44, .86 * mh + .8 * rip),
        (.26, mh + .4 * rip), (.14, .62 * mh), (0.0, .48 * mh),
    ], [(7, "rock", GROUND), (8, "rock", CLAY), (9, "rock", SOIL),
        (10, "rock", SOIL_TOP), (11, "rock", SOIL_DARK), (12, "rock", INK)])
    for cx, cy, cz, sx, sy, sz, yaw in cracks:
        s.add("rock", INK, superquadric((cx, cy, cz), (sx, sy, sz), .72, .78, _tilt_rot(yaw), lat=8, lon=14))
    for sx, sy, sz, rx_s, ry_s, rz_s, yaw, pitch, col in stones:
        s.add("rock", col, _ore_stone(sx, sy, sz, rx_s, ry_s, rz_s, yaw, pitch))
    for gx, gz, dx, dz, h, r, spin in gems:
        _ore_gem(s, gx, gz, dx, dz, h, r, spin)
    for tx, tz, dx, dz, h, r, spin in stumps:
        _ore_stump(s, tx, tz, dx, dz, h, r, spin)


def write_nature(model, target, bevel):
    if model.name in ORE_SPECS:
        shell = NatureShell(model)
        shell.offset = (0.0, 0.0, 0.0)
        _ore_cluster(shell)
        shell.write_glb(target)
        return
    if model.name in cute_terrain.NATURE_SCULPTS:
        shell = NatureShell(model)
        cute_terrain.NATURE_SCULPTS[model.name](shell)
        shell.fit(model.bounds())
        shell.write_glb(target)
        return
    if model.name not in PLANTS | GEMS | ICE_FORMS.keys():
        model.write_glb(target, bevel=bevel)
        return
    shell = NatureShell(model)
    if model.name in PLANTS:
        _plant(shell)
    elif model.name in GEMS:
        _crystals(shell)
    else:
        _ice(shell)
    shell.fit(model.bounds())
    shell.write_glb(target)
