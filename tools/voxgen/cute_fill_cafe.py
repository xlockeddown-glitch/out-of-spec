"""A round café table and its stool for the plazas, in the cute look (slice 369).

Metres, origin on the ground. The shapes are Grok's, kept from its run at this slice, with a
smoother rim. Run this file to write assets/voxels_cute/cute_fill_cafe_*.glb. It never writes
to assets/voxels, and replaces an existing file only with --force.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

from cute_mesh_glb import MeshModel, superquadric, tube

CREAM = "#FFE4AC"
CLAY = "#CD8065"
SOIL = "#C99070"
PALETTE = frozenset({CREAM, CLAY, SOIL})
SHIPPED = (Path(__file__).resolve().parents[2] / "assets/voxels").resolve()
CUTE = SHIPPED.parent / "voxels_cute"


def _disc(y: float, radius: float, half_height: float, e1: float, around: int = 28):
    return superquadric((0.0, y, 0.0), (radius, half_height, radius), e1, 1.0, None, 8, around)


def table() -> MeshModel:
    model = MeshModel("cute_fill_cafe_table")
    model.add("top", CREAM, _disc(0.52, 0.52, 0.045, 0.45))
    model.add("rim", CLAY, _disc(0.48, 0.48, 0.03, 0.5))
    model.add("stem", SOIL, _disc(0.26, 0.09, 0.24, 1.0, 12))
    model.add("foot", CLAY, _disc(0.04, 0.28, 0.04, 0.6, 20))
    return model


def stool() -> MeshModel:
    model = MeshModel("cute_fill_cafe_stool")
    model.add("seat", CREAM, _disc(0.38, 0.17, 0.035, 0.55, 20))
    for yaw in (40.0, 160.0, 280.0):
        a = math.radians(yaw)
        model.add("legs", SOIL, tube([(0.0, 0.36, 0.0), (0.13 * math.cos(a), 0.02, -0.13 * math.sin(a))], 0.02, 8))
    return model


def build() -> list[MeshModel]:
    """Both models, with the lowest point on the ground."""
    models = [table(), stool()]
    for model in models:
        model.offset = (0.0, -float(model.bounds()[0][1]), 0.0)
    return models


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=CUTE)
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if out == SHIPPED or SHIPPED in out.parents:
        parser.error("output must be outside assets/voxels")
    out.mkdir(parents=True, exist_ok=True)
    for model in build():
        target = out / f"{model.name}.glb"
        if target.exists() and not args.force:
            parser.error(f"{target} exists; pass --force to replace it")
        model.write_glb(target)
        print(f"Built {target.name}")


if __name__ == "__main__":
    main()
