"""Build the decorative garden props and ground cover for the cute map."""
from __future__ import annotations

import argparse
from pathlib import Path

from cute_fill_plants import PLANTS

SHIPPED = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()


def inside_shipped(path: Path) -> bool:
    path = path.resolve()
    return path == SHIPPED or SHIPPED in path.parents


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="model names (default: all)")
    parser.add_argument("--out", type=Path, default=SHIPPED.parent / "voxels_cute")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if inside_shipped(out):
        parser.error("output must be outside assets/voxels")
    unknown = sorted(set(args.names) - PLANTS.keys())
    if unknown:
        parser.error("unknown plant or garden prop: " + ", ".join(unknown))
    out.mkdir(parents=True, exist_ok=True)
    for name in args.names or PLANTS:
        target = out / f"{name}.glb"
        if inside_shipped(target):
            parser.error(f"output points into shipped assets: {target}")
        PLANTS[name]().write_glb(target)
        print(f"Built {name}")


if __name__ == "__main__":
    main()
