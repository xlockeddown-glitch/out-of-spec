"""Build the cuter structure GLBs (cute_structures.STRUCTURES) for the optional cute look."""
from __future__ import annotations

import argparse
from pathlib import Path

from cute_near_lab import NEAR_LAB
import cute_structures as cs

SHIPPED = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()


def inside_shipped(path: Path) -> bool:
    path = path.resolve()
    return path == SHIPPED or SHIPPED in path.parents


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="structure names (default: all)")
    parser.add_argument("--bevel", type=float, default=0.12)
    parser.add_argument("--out", type=Path, default=SHIPPED.parent / "voxels_cute")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if inside_shipped(out):
        parser.error("output must be outside assets/voxels")
    unknown = sorted(set(args.names) - set(cs.STRUCTURES))
    if unknown:
        parser.error("not a structure: " + ", ".join(unknown))
    out.mkdir(parents=True, exist_ok=True)
    for name in args.names or cs.STRUCTURES:
        model, voxel_m = cs.build_structure(name)
        target = out / f"{model.name}.glb"
        if inside_shipped(target):
            parser.error(f"output points into shipped assets: {target}")
        # The rounder rebuild replaces the bevelled one.
        if name in NEAR_LAB:
            NEAR_LAB[name]().write_glb(target)
        else:
            cs.write_structure(model, target, bevel=args.bevel * (0.5 if voxel_m <= 0.025 else 1.0))
        print(f"Built {model.name}")


if __name__ == "__main__":
    main()
