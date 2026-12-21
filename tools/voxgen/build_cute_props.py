"""Run with no arguments to refresh the full cute prop set."""
from pathlib import Path
from cute_props import PROPS, build

OUT = Path(__file__).resolve().parents[2] / "assets/voxels_cute"


def write_prop(name, path):
    if name not in PROPS or "voxels" in path.resolve().parts:
        raise ValueError(path)
    model = build(name)
    model.write_glb(path)


if __name__ == "__main__":
    for name in PROPS:
        write_prop(name, OUT / (name + ".glb"))
