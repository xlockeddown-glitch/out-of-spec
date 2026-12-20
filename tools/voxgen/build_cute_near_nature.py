"""Build the rounded nearby nature props in voxel units."""
from __future__ import annotations

import argparse
from pathlib import Path

from cute_near_nature import NEAR_NATURE

SHIPPED = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()


def inside_shipped(path: Path) -> bool:
    path = path.resolve()
    return path == SHIPPED or SHIPPED in path.parents


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="nature model names (default all)")
    parser.add_argument("--out", type=Path, default=SHIPPED.parent / "voxels_cute")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if inside_shipped(out):
        parser.error("output must be outside assets/voxels")
    unknown = sorted(set(args.names) - NEAR_NATURE.keys())
    if unknown:
        parser.error("unknown nature model " + ", ".join(unknown))
    out.mkdir(parents=True, exist_ok=True)
    for name in args.names or NEAR_NATURE:
        target = out / f"{name}.glb"
        # A hard link to a shipped GLB would survive a path-only check.
        if target.is_symlink() or inside_shipped(target) or (target.exists() and target.stat().st_nlink > 1):
            parser.error(f"unsafe output path {target}")
        model = NEAR_NATURE[name]()
        model.write_glb(target)
        low, high = model.bounds()
        size = " x ".join(f"{v:.3f}" for v in high - low)
        triangles = sum(len(i) for colors in model.parts.values()
                        for chunks in colors.values() for _, _, i in chunks)
        print(f"{name}  {size} voxels  {triangles} triangles")


if __name__ == "__main__":
    main()
