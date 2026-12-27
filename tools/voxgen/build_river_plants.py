"""Build river-bank props at 0.05 m per voxel with python tools/voxgen/build_river_plants.py."""
import math
import random

from build_models import OUT, parse_out_arg, skip_contracted
from voxlib import Model

GREENS = ("#295A49", "#377B56", "#5E9F5B", "#8BC65E")
HUSK, VELVET = "#7A4028", "#A8613A"
APRICOT, PEACH, CREAM = "#F28D50", "#FFBA79", "#FFF1CB"
SLATE = ("#384555", "#627385", "#8493A3")
SHALE = ("#754647", "#B27C6B")


def blade(m, root, tip, height, *, droop=0, bright=True):
    """Curve out from a vertical root. Arch the longer leaves over at the tip."""
    x0, z0 = root
    x1, z1 = tip
    x, y, z = x0, 0, z0
    steps = 4 * max(height, abs(x1 - x0), abs(z1 - z0))
    for i in range(steps + 1):
        t = i / steps
        u = t * t
        nx = round(x0 + (x1 - x0) * u)
        nz = round(z0 + (z1 - z0) * u)
        ny = round(height * t if not droop else height * (2 * t - u) - droop * u)
        shade = int(t >= 0.18) + int(t >= 0.49) + int(bright and t >= 0.82)
        # Bridge simultaneous steps one axis at a time so even bends share faces.
        if nx != x:
            x = nx
            m.put("prop", x, y, z, GREENS[shade])
        if nz != z:
            z = nz
            m.put("prop", x, y, z, GREENS[shade])
        y = ny
        m.put("prop", x, y, z, GREENS[shade])


def river_reeds() -> Model:
    m = Model("river_reeds")
    # Root, top of stem, height of first brown voxel, length of seed head.
    # Stagger the heads across the clump, leaving windows between the stalks.
    heads = [
        ((-3, -2), (-7, -2), 16, 5),
        ((0, -3), (0, -7), 17, 4),
        ((2, -1), (5, -1), 15, 5),
        ((1, 2), (5, 5), 21, 5),
        ((-2, 2), (-3, 5), 16, 4),
        ((-1, 0), (-1, -1), 22, 5),
    ]
    stems = [
        ((-2, -3), (-4, -6), 15), ((2, -3), (4, -5), 17),
        ((3, 1), (6, 2), 13), ((0, 3), (1, 6), 18),
        ((-4, 1), (-7, 2), 14), ((0, -1), (2, -2), 21),
    ]
    for root, tip, height in stems:
        blade(m, root, tip, height)
    for root, (x, z), height, length in heads:
        blade(m, root, (x, z), height - 1, bright=False)
        # Dark foot, warm sunlit shoulder and a single pale spike.
        m.put("prop", x, height, z, HUSK)
        for y in range(height + 1, height + length):
            m.box("prop", x, x + 1, y, y, z, z + 1, HUSK)
            m.put("prop", x, y, z, VELVET)
            if y >= height + length - 2:
                m.put("prop", x + 1, y, z, VELVET)
                m.put("prop", x, y, z + 1, VELVET)
        m.put("prop", x, height + length, z, PEACH)

    for root, tip, height in [
        ((-3, -2), (-7, -5), 12), ((0, -3), (-1, -7), 16),
        ((2, -1), (6, -4), 10), ((1, 2), (5, 6), 14),
        ((-2, 2), (-3, 6), 11), ((-4, 1), (-7, 4), 15),
    ]:
        blade(m, root, tip, height, droop=4)
    return m


def river_sedge() -> Model:
    m = Model("river_sedge")
    rng = random.Random(388)
    # Nested fans, with the short outer leaves rolling down towards the bank.
    for count, radius, height, droop in [(16, 6.5, 7, 3), (11, 4.8, 8, 2), (6, 2.7, 8, 0)]:
        for i in range(count):
            angle = math.tau * i / count + rng.uniform(-0.1, 0.1)
            dx, dz = math.cos(angle), math.sin(angle)
            root = math.floor(radius * dx / 3), math.floor(radius * dz / 3)
            tip = math.floor(radius * dx), math.floor(radius * dz)
            blade(m, root, tip, height + rng.randint(-1, 1), droop=droop, bright=i % 3 != 1)

    flowers = [
        (-4, 8, -1, PEACH), (1, 10, -3, APRICOT),
        (3, 8, 2, PEACH), (-2, 9, 3, APRICOT),
    ]
    for x, y, z, petal in flowers:
        blade(m, (x // 2, z // 2), (x, z), y - 1)
        m.put("prop", x, y, z, CREAM)
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            m.put("prop", x + dx, y, z + dz, petal)
    return m


def river_pebbles() -> Model:
    m = Model("river_pebbles")
    rng = random.Random(389)
    # Center, radii, height, palette and optional moss patch on the crown.
    stones = [
        (-3, -2, 4.4, 3.7, 6, SLATE, (-4, -2)),
        (5, -3.5, 3, 2.5, 4, SHALE, None),
        (-9.5, 0, 1.5, 2, 2, SHALE, None),
        (-8.5, -6, 2.3, 1.6, 3, SLATE, None),
        (0, 5, 3.2, 2.8, 4, SLATE, None),
        (7.5, 2.5, 3.5, 2.5, 3, SLATE, (7, 1)),
        (-6.5, 4.5, 2.5, 2, 3, SHALE, None),
        (1.5, -7, 1.5, 1.1, 2, SLATE, None),
    ]
    for cx, cz, rx, rz, height, palette, moss in stones:
        # Tilt each oval slightly, keeping the wet highlight on the same side.
        tilt = rng.uniform(-0.55, 0.55)
        for x in range(math.floor(cx - rx), math.ceil(cx + rx)):
            for z in range(math.floor(cz - rz), math.ceil(cz + rz)):
                dx, dz = (x + 0.5 - cx) / rx, (z + 0.5 - cz) / rz
                d2 = dx * dx + dz * dz + tilt * dx * dz
                if d2 >= 1:
                    continue
                top = max(1, round(height * (1 - d2) ** 0.42))
                for y in range(top):
                    light = (y + 0.5) / height - 0.13 * (dx + dz)
                    shade = int(light > 0.38) + int(light > 0.87 and palette == SLATE)
                    m.put("prop", x, y, z, palette[shade])
                if moss and (x - moss[0], z - moss[1]) in ((0, 0), (1, 0), (0, 1)):
                    m.put("prop", x, top, z, GREENS[2])
    return m


MODELS = [river_reeds, river_sedge, river_pebbles]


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
