"""Build optional bevelled GLBs from a list of existing voxel model names."""
import argparse
from pathlib import Path

import build_models as bm
import cute_tractor
import cute_terrain
from cute_structures import STRUCTURES as OWNED
from cute_props import PROPS

ROCK_PREFIXES = ("boulder_", "mesa_", "plateau_", "rim_", "terrace_", "basalt_")


def split_owned(names: set) -> tuple[set, set]:
    """Split names into (build here, owned by build_cute_structures.py)."""
    skipped = {n for n in names if n in OWNED}
    skipped.update(names.intersection(cute_terrain.NATURE_SCULPTS))
    return names - skipped, skipped


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", type=Path)
    parser.add_argument("--bevel", type=float, default=0.12)
    parser.add_argument("--out", type=Path, default=Path("assets/voxels_cute"))
    args = parser.parse_args()
    shipped = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()
    out = args.out.resolve()
    if out == shipped or shipped in out.parents:
        parser.error("output must be outside assets/voxels")
    names = {Path(line.strip()).stem for line in args.models.read_text().splitlines() if line.strip()}
    if "tractor" in names:
        names.add("tractor_wide")
    names.difference_update(PROPS)  # Owned by build_cute_props.py
    names, skipped = split_owned(names)
    nature = skipped.intersection(cute_terrain.NATURE_SCULPTS)
    if nature:
        print("Skipping (owned by build_cute_nature.py):", ", ".join(sorted(nature)))
        skipped -= nature
    if skipped:
        print("Skipping (owned by build_cute_structures.py):", ", ".join(sorted(skipped)))
    out.mkdir(parents=True, exist_ok=True)
    found = set()
    for build, voxel_m in bm.MODELS:
        model = build()
        if model.name not in names:
            continue
        target = out / f"{model.name}.glb"
        if shipped in target.resolve().parents:
            parser.error(f"output points into shipped assets: {target}")
        if model.name in ("tractor", "tractor_wide"):
            # Smooth mesh, not bevelled voxels: see cute_tractor.
            cute_tractor.tractor(model.name == "tractor_wide").write_glb(target)
            found.add(model.name)
            print(f"Built {model.name} (mesh)")
            continue
        if model.name not in bm.BORDER_SKIP:
            model.border_lit(bm.SHADOW, bm.BORDER_MAX_PART_VOXELS)
        bevel = args.bevel * (0.5 if voxel_m <= 0.025 else 1.0)
        if model.name.startswith(ROCK_PREFIXES):
            bevel = 0.18
        model.write_glb(target, bevel=bevel)
        found.add(model.name)
        print(f"Built {model.name}")
    print("Not found:", ", ".join(sorted(names - found)) or "(none)")


if __name__ == "__main__":
    main()
