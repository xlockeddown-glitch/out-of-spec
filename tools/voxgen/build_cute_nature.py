"""Build the cuter nature GLBs (cute_nature.NATURE) for the optional cute look."""
from __future__ import annotations

import argparse
from pathlib import Path

from cute_near_nature import NEAR_NATURE
import cute_nature as cn
from build_cute_props import PROPS, write_prop

SHIPPED = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()


def inside_shipped(path: Path) -> bool:
    path = path.resolve()
    return path == SHIPPED or SHIPPED in path.parents


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="nature model names (default: all)")
    parser.add_argument("--bevel", type=float, default=0.12)
    parser.add_argument("--out", type=Path, default=SHIPPED.parent / "voxels_cute")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if inside_shipped(out):
        parser.error("output must be outside assets/voxels")
    unknown = sorted(set(args.names) - set(cn.NATURE))
    if unknown:
        parser.error("not a nature model: " + ", ".join(unknown))
    out.mkdir(parents=True, exist_ok=True)
    for name in args.names or cn.NATURE:
        if name in PROPS:
            write_prop(name, out / f"{name}.glb")
            continue
        model, voxel_m = cn.build_nature(name)
        target = out / f"{model.name}.glb"
        if inside_shipped(target):
            parser.error(f"output points into shipped assets: {target}")
        # The rounder rebuild replaces the bevelled one.
        if name in NEAR_NATURE:
            NEAR_NATURE[name]().write_glb(target)
        else:
            cn.write_nature(model, target, bevel=args.bevel * (0.5 if voxel_m <= 0.025 else 1.0))
        print(f"Built {model.name}")


if __name__ == "__main__":
    main()
