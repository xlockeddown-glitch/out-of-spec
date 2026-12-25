"""Builds layer-grid sheets that build_models.py does not register yet (the art library).

    python tools/voxgen/build_new_sheets.py <name>[:<voxel_m>] ... [--out DIR]

Each sheet is tools/voxgen/sheets/<name>.txt with a "Palette: T1 = #RRGGBB, ..." line.
Tokens in "Emit: T1, T2" (optional line) go in the emit part emit_light; "T1=emit_beacon"
names the part instead. The voxel size
defaults to 0.1 m and only labels the printed size (the glb is in voxel units; the game applies
model_scale). Writes <out>/<name>.glb and <out>/source/<name>.vox (out defaults to
assets/voxels). Untracked helper: models stay "not placed" until a slice registers them.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_models as bm  # noqa: E402

SHEETS = Path(__file__).parent / "sheets"


def palette(name: str) -> tuple[dict[str, str], dict[str, str]]:
    text = (SHEETS / f"{name}.txt").read_text(encoding="utf-8")
    pal = re.search(r"^Palette:(.*)$", text, re.M)
    if not pal:
        raise ValueError(f"{name}.txt has no Palette: line")
    colors = dict(re.findall(r"([A-Za-z0-9]+)\s*=\s*(#[0-9A-Fa-f]{6})", pal.group(1)))
    emit = re.search(r"^Emit:(.*)$", text, re.M)
    parts = ({t: (n or "emit_light") for t, n in
              re.findall(r"([A-Za-z0-9]+)(?:\s*=\s*(emit_[a-z0-9_]+))?", emit.group(1))} if emit else None)
    return colors, parts


def main(argv: list[str] | None = None) -> None:
    out, explicit_out, args = bm.parse_out_arg(argv, bm.OUT, None)
    failed = 0
    skipped: list[str] = []
    for arg in args:
        name, _, scale = arg.partition(":")
        voxel_m = float(scale) if scale else 0.1
        if bm.skip_contracted(name, out, explicit_out):
            skipped.append(name)
            print(f"SKIP {name}: has model contract")
            continue
        try:
            colors, parts = palette(name)
            m = bm.prop_sheet(name, colors, "prop", parts)
            m.border_lit(bm.SHADOW, bm.BORDER_MAX_PART_VOXELS)
            (out / "source").mkdir(parents=True, exist_ok=True)
            m.write_glb(out / f"{name}.glb")
            m.write_vox(out / "source" / f"{name}.vox")
            w, h, d = m.size()
            print(f"OK {name}: {w} x {h} x {d} voxels at {voxel_m} m = "
                  f"{w * voxel_m:.2f} x {h * voxel_m:.2f} x {d * voxel_m:.2f} m, {len(m.voxels)} voxels")
        except Exception as e:  # noqa: BLE001 - report and keep going
            failed += 1
            print(f"FAIL {name}: {type(e).__name__}: {e}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
