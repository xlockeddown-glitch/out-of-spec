"""Build the rounded canyon post, sinkhole and small scatter in metres."""
from __future__ import annotations

import argparse
from pathlib import Path

from build_cute_fill_props import SHIPPED, inside_shipped
from cute_near_small import MODELS


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="model names (default all)")
    parser.add_argument("--out", type=Path, default=SHIPPED.parent / "voxels_cute")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if inside_shipped(out):
        parser.error("output must be outside assets/voxels")
    unknown = sorted(set(args.names) - MODELS.keys())
    if unknown:
        parser.error("unknown model " + ", ".join(unknown))
    out.mkdir(parents=True, exist_ok=True)
    for name in args.names or MODELS:
        target = out / f"{name}.glb"
        if (target.is_symlink() or inside_shipped(target)
                or (target.exists() and target.stat().st_nlink > 1)):
            parser.error(f"unsafe output path {target}")
        model = MODELS[name]()
        model.write_glb(target)
        low, high = model.bounds()
        size = " x ".join(f"{v:.3f}" for v in high - low)
        triangles = sum(len(i) for colors in model.parts.values()
                        for chunks in colors.values() for _, _, i in chunks)
        print(f"{name}  {size} m  {triangles} triangles")


if __name__ == "__main__":
    main()
