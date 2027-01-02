"""Build the street kit's rounded models in metres."""
from __future__ import annotations

import argparse
from pathlib import Path

from cute_station_fronts import STATION_FRONTS
from cute_station_lanes import STATION_LANES
from cute_street_kit import KIT as STREET

KIT = STREET | STATION_LANES | STATION_FRONTS
SHIPPED = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()


def inside_shipped(path: Path) -> bool:
    path = path.resolve()
    return path == SHIPPED or SHIPPED in path.parents


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="model names (default all)")
    parser.add_argument("--out", type=Path, default=SHIPPED.parent / "voxels_cute")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if inside_shipped(out):
        parser.error("output must be outside assets/voxels")
    unknown = sorted(set(args.names) - KIT.keys())
    if unknown:
        parser.error("unknown model " + ", ".join(unknown))
    out.mkdir(parents=True, exist_ok=True)
    for name in args.names or KIT:
        target = out / f"{name}.glb"
        if inside_shipped(target) or target.is_symlink():
            parser.error(f"unsafe output path {target}")
        made = KIT[name]()
        made.write_glb(target)
        low, high = made.bounds()
        size = " x ".join(f"{v:.3f}" for v in high - low)
        triangles = sum(len(i) for colors in made.parts.values()
                        for chunks in colors.values() for _, _, i in chunks)
        print(f"{name}  {size} m  {triangles} triangles")


if __name__ == "__main__":
    main()
