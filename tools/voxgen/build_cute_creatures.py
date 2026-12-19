"""Builds the optional cute creature GLBs (Lane 358) from tools/voxgen/sheets_cute/.

Same model names, 0.1 m voxels and origin convention as the shipped creatures; only the
sheets differ. Writes assets/voxels_cute/<name>.glb with bevelled edges and never touches
assets/voxels.  Run from the repo root:  python tools/voxgen/build_cute_creatures.py
"""
import argparse
import re
from pathlib import Path

import build_models as bm

HERE = Path(__file__).resolve().parent
SHEET_DIR = HERE / "sheets_cute"
SHIPPED = (HERE.parents[1] / "assets" / "voxels").resolve()
DEFAULT_OUT = HERE.parents[1] / "assets" / "voxels_cute"
NAMES = ("dome_hen", "dome_goat", "dome_rabbit", "live_tarantula", "curlyhair", "mexican_redknee",
         "brazilian_black", "cobalt_body", "cobalt_leg")
GLB_SCALE = 0.5  # sheets are drawn at 0.05 m voxels; the vertices are baked to half, matching the shipped size
PART = "spider"  # same part name the shipped creatures use


def read_sheet(name: str, sheet_dir: Path = SHEET_DIR) -> tuple[dict[int, list[list[str]]], dict[str, str]]:
    """Token layer grid (same format as bm.token_sheet) plus the palette from its header line."""
    text = (sheet_dir / f"{name}.txt").read_text(encoding="utf-8")
    layers: dict[int, list[list[str]]] = {}
    current: list[list[str]] | None = None
    palette: dict[str, str] = {}
    for line in text.splitlines():
        if line.startswith("Palette:"):
            palette = {k: v.upper() for k, v in re.findall(r"(\w+)\s*=\s*(#[0-9A-Fa-f]{6})", line)}
        header = re.match(r"Z\s*=\s*(\d+)(?:\.\.(\d+))?", line)
        row = re.match(r"Y=\d+\s+(.*)", line)
        if header:
            first = int(header.group(1))
            current = []
            for z in range(first, int(header.group(2) or first) + 1):
                layers[z] = current
        elif row and current is not None:
            current.append(row.group(1).split("<-")[0].split())
    w, d = len(layers[0][0]), len(layers[0])
    for z, rows in layers.items():
        assert len(rows) == d and all(len(r) == w for r in rows), f"{name}: Z={z} is not {w} x {d}"
    return layers, palette


def build_model(name: str, sheet_dir: Path = SHEET_DIR) -> bm.Model:
    layers, palette = read_sheet(name, sheet_dir)
    w, d = len(layers[0][0]), len(layers[0])
    cells = {(x, d - 1 - row_i, z): cell
             for z, rows in layers.items() for row_i, row in enumerate(rows)
             for x, cell in enumerate(row) if cell != ".."}
    unknown = {c for c in cells.values() if c not in palette}
    assert not unknown, f"{name}: tokens without a palette colour: {sorted(unknown)}"
    model = bm.front_to_minus_z(name, cells, w, d, palette, PART)
    model.border_lit(bm.SHADOW, bm.BORDER_MAX_PART_VOXELS)
    return model


def scale_glb(path: Path, scale: float = GLB_SCALE) -> None:
    """Bakes a uniform scale into the POSITION data of a written GLB.

    Baked (not a node transform) because the game assigns Node3D.scale absolutely from
    model_scale, which would discard a root-node scale.
    """
    import json
    import struct
    data = path.read_bytes()
    jlen, jtype = struct.unpack_from("<II", data, 12)
    assert jtype == 0x4E4F534A
    gltf = json.loads(data[20:20 + jlen])
    binoff = 20 + jlen
    blen, btype = struct.unpack_from("<II", data, binoff)
    assert btype == 0x004E4942
    blob = bytearray(data[binoff + 8:binoff + 8 + blen])
    done = set()
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            ai = prim["attributes"]["POSITION"]
            if ai in done:
                continue
            done.add(ai)
            acc = gltf["accessors"][ai]
            bv = gltf["bufferViews"][acc["bufferView"]]
            start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
            vals = list(struct.unpack_from("<%df" % (acc["count"] * 3), blob, start))
            struct.pack_into("<%df" % len(vals), blob, start, *[v * scale for v in vals])
            acc["min"] = [m * scale for m in acc["min"]]
            acc["max"] = [m * scale for m in acc["max"]]
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    tail = data[binoff + 8 + blen:]
    total = 12 + 8 + len(js) + 8 + len(blob) + len(tail)
    out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js
    out += struct.pack("<II", len(blob), 0x004E4942) + bytes(blob) + tail
    path.write_bytes(out)


def guard_output(out: Path) -> Path:
    """Refuses any directory inside (or equal to) assets/voxels."""
    out = Path(out).resolve()
    if out == SHIPPED or SHIPPED in out.parents:
        raise ValueError(f"output must be outside assets/voxels: {out}")
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bevel", type=float, default=0.12)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    try:
        out = guard_output(args.out)
    except ValueError as err:
        parser.error(str(err))
    out.mkdir(parents=True, exist_ok=True)
    for name in NAMES:
        model = build_model(name)
        model.write_glb(out / f"{name}.glb", bevel=args.bevel)
        scale_glb(out / f"{name}.glb")
        w, h, d = model.size()
        print(f"{name:15} {w} x {h} x {d} voxels (x, y up, z), {len(model.voxels)} voxels")


if __name__ == "__main__":
    main()
