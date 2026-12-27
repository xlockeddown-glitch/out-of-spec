"""Build the bridge wall (0.1 m) and leaper (0.05 m) with python tools/voxgen/build_river_bridge.py."""
import math
import random

from build_models import OUT, parse_out_arg, skip_contracted
from voxlib import Model

SANDSTONE = ("#A8654A", "#B57355", "#97573F", "#AC6B4F")
DAMP = ("#89513F", "#955C46", "#814B39", "#905743")
JOINT, MOSS, SHADOW = "#7E4735", "#4F8A84", "#2A1C1A"
ARCH = ("#D49A72", "#BF805E")
CAP, CAP_JOINT, KEYSTONE = "#D9AF86", "#B98765", "#F1CB99"
COPPER, CREAM, TEAL, EYE = "#C9743F", "#FFF1CB", "#4FA39B", "#1D222B"


def arch(m):
    """Cut matching shallow mouths, leaving the full foundation under the water."""
    for x in range(36, 74):
        dx = abs(x + 0.5 - 55)
        for y in range(22):
            dy = max(0, y + 0.5 - 10)
            if (dx / 17) ** 2 + (dy / 10) ** 2 <= 1:
                m.box("prop", x, x, y, y, 1, 3, SHADOW)
                for z in (0, 4):
                    if y == 0:
                        m.put("prop", x, y, z, SHADOW)
                    else:
                        m.clear(x, y, z)
            elif (dx / 19) ** 2 + (dy / 12) ** 2 <= 1:
                # Alternate wedge stones around the curve and square blocks below.
                angle = math.atan2(dy / 11, dx / 18)
                stone = int(angle * 10 / math.pi) if dy else y // 5
                for z in (0, 4):
                    m.put("prop", x, y, z, ARCH[stone % 2])
    for z in (0, 4):
        m.box("prop", 54, 55, 20, 21, z, z, KEYSTONE)
        m.box("prop", 53, 56, 22, 23, z, z, KEYSTONE)


def river_bridge_wall() -> Model:
    m = Model("river_bridge_wall", offset=(-55, 0, -2.5))
    rng = random.Random(388)
    # Exclusive end of each run and height including its cap. Plain square end posts.
    runs = [(5, 31), (20, 27), (37, 29), (55, 31), (73, 32), (90, 34), (105, 36), (110, 40)]
    heights = []
    cap_joints = set()
    for end, height in runs:
        length = end - len(heights)
        if length > 5:
            cap_joints.add(len(heights) + length // 2)
        heights.extend([height] * length)

    shades = [[rng.randrange(len(SANDSTONE)) for _ in range(12)] for _ in range(9)]
    for y in range(max(heights)):
        course, row = divmod(y + 1, 5)
        palette = DAMP if 13 <= y <= 17 else SANDSTONE
        for x, height in enumerate(heights):
            if y >= height:
                continue
            block, column = divmod(x + 5 * (course % 2), 10)
            color = palette[shades[course][block]]
            if x < 5 or x >= 105:
                color = palette[course % 2] if row else JOINT
            elif not row or not column or x in (5, 104):
                color = JOINT
            if y == height - 1:
                color = CAP_JOINT if x in cap_joints else CAP
            m.box("prop", x, x, y, y, 0, 4, color)

    arch(m)
    for x, y, width in [(9, 15, 4), (24, 13, 3), (31, 16, 3), (76, 14, 4),
                        (87, 16, 3), (99, 13, 4)]:
        for z in (0, 4):
            m.box("prop", x, x + width - 1, y, y, z, z, MOSS)
            m.put("prop", x + 1, y + 1, z, MOSS)
    return m


def river_leaper() -> Model:
    m = Model("river_leaper", offset=(-5.5, 0, -2))
    # Forked tail and a narrow waist. The rounded snout points along +X.
    for y in (1, 4):
        m.box("prop", 0, 1, y, y, 1, 2, TEAL)
    m.box("prop", 1, 2, 2, 3, 1, 2, TEAL)
    for y, left, right, color in [
        (0, 5, 7, CREAM), (1, 4, 9, CREAM), (2, 3, 10, CREAM),
        (3, 3, 10, COPPER), (4, 4, 9, COPPER), (5, 5, 6, TEAL),
    ]:
        m.box("prop", left, right, y, y, 1, 2, color)
        if 1 <= y <= 4:
            m.box("prop", left + 1, right - 1, y, y, 0, 3, color)
    for z in (0, 3):
        m.box("prop", 5, 6, 2, 2, z, z, TEAL)
        m.put("prop", 5, 1, z, TEAL)
        m.put("prop", 8, 3, z, EYE)
    return m


MODELS = [river_bridge_wall, river_leaper]


def main() -> None:
    out, explicit, _ = parse_out_arg(None, OUT)
    for build in MODELS:
        model = build()
        if skip_contracted(model.name, out, explicit):
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, model.size(), len(model.voxels), "voxels")


if __name__ == "__main__":
    main()
