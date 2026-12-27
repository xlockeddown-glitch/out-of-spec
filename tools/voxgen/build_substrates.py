"""Original tank grids. Export with --out outside assets. See cute804_beds.py for the drawings."""
import math
import random

from build_models import CRIB, OUT, SHADOW, parse_out_arg, sentinel_crib, skip_contracted, terrarium
from voxlib import Model

MOSS = ("#295A49", "#377B56", "#5E9F5B", "#8BC65E", "#C0E580")
SPORE = "#ABF5DF"
SLATE, SLATE_EDGE = "#384555", "#627385"
RUST, CLAY, APRICOT, PEACH = "#B74D31", "#DA693E", "#F28D50", "#FFBA79"
SHALE, SHALE_EDGE = "#754647", "#B27C6B"

# Half-voxel coordinates, with the same origin and orientation as the tank.
# Crib sheet (X, Y, Z) -> (6-X, Z, Y-6). Inside the rim X=2..11, Y=2..9,
# and the last layer of soil is Z=2. Both beds start on its upper face.
SOIL_Y = 6
TERRARIUM_SOIL = (-12, 11, -8, 7)
CRIB_SOIL = (-10, 9, -8, 7)

# Cushion centers and radii. A few of the outer crowns bear a single spore.
CUSHIONS = [
    (-9, -6, 3), (-4, -4, 3), (1, -6, 3), (7, -5, 3), (10, -4, 2),
    (3, -2, 3), (0, 0, 2), (9, 2, 3), (5, 3, 2), (-10, 1, 2),
    (-3, 2, 3), (-5, 6, 2), (0, 5, 3), (9, 6, 3),
]
CRIB_CUSHIONS = [
    (-8, -6, 3), (-2, -6, 3), (2, -4, 2), (8, -2, 3),
    (-5, -3, 2), (-8, 0, 3), (-3, 0, 3), (0, 1, 2), (0, 6, 3),
]
TIPS = {(1, -6), (7, -5), (-10, 1), (0, 5), (9, 6)}
CRIB_TIPS = {(-8, -6), (-2, -6), (8, -2), (0, 6)}


def moss(x, z, crib, rng):
    cushions = CRIB_CUSHIONS if crib else CUSHIONS
    tips = CRIB_TIPS if crib else TIPS
    # Overlapping domes, with dark damp seams and lime on the sunlit crowns.
    d = min(math.hypot(x - cx, z - cz) / r for cx, cz, r in cushions)
    shade = max(0, min(4, round(4 - 3 * d + rng.uniform(-0.55, 0.55))))
    height = 1 + (d < 0.83) + (d < 0.46)
    column = [MOSS[max(0, shade - level)] for level in reversed(range(height))]
    if (x, z) in tips:
        column.append(SPORE)
    return column


def sand(x, z, rng):
    # The rake turns slightly across the bed. Break the crests into short drifts.
    ridge = (z + round(1.6 * math.sin(x * 0.30 + z * 0.09))) % 5
    color = (RUST, CLAY, APRICOT, PEACH, CLAY)[ridge]
    if ridge == 3 and rng.random() < 0.82:
        return [APRICOT, PEACH]
    if rng.random() < 0.12:
        color = CLAY if ridge < 3 else APRICOT
    return [color]


def stones(crib, damp):
    # Compact chipped slate in the moss, longer thin flakes in the rake marks.
    pieces = {}
    if damp:
        chips = [(-5, -7), (4, -3), (-10, 3), (-2, 5)] if crib else [
            (4, -7), (9, -1), (-4, 5), (2, 5)]
        for i, (x, z) in enumerate(chips):
            pieces[x, z] = SLATE_EDGE
            pieces[x + 1, z] = SLATE
            pieces[x + i % 2, z + 1] = SLATE
    else:
        flakes = [(-8, -6), (8, -4), (-2, 6)] if crib else [
            (3, -6), (10, 0), (-3, 6)]
        for i, (x, z) in enumerate(flakes):
            for u, v in ((0, 0), (1, 0), (2, 0), (2, -1), (3, -1)):
                dx, dz = (v, u) if i == 1 else (u, v)
                pieces[x + dx, z + dz] = SHALE_EDGE if u < 2 else SHALE
    return pieces


def bed(name, *, crib, damp) -> Model:
    m = Model(name)
    tank = sentinel_crib() if crib else terrarium()
    x0, x1, z0, z1 = CRIB_SOIL if crib else TERRARIUM_SOIL
    ox, oy, oz = map(int, tank.offset)
    rng = random.Random(382 + 10 * crib + damp)
    rocks = stones(crib, damp)
    gaps = [(-6, -4), (1, -2), (-4, 1), (-1, 4)] if crib else [
        (-2, -3), (5, -4), (7, 2), (1, 3), (-10, 4)]
    bare = {(x + dx, z + dz) for x, z in gaps for dx, dz in ((0, 0), (1, 0), (0, 1))}

    for z in range(z0, z1 + 1):
        for x in range(x0, x1 + 1):
            # Only cover exposed soil. This also leaves the crib's flush foliage
            # and hide entrance visible, and keeps the dish and pebbles clear.
            tx, ty, tz = x // 2 - ox, SOIL_Y // 2 - oy, z // 2 - oz
            part, color = tank.voxels[tx, ty - 1, tz]
            soil = color == CRIB["T1"] if crib else part == "substrate"
            if not soil or (tx, ty, tz) in tank.voxels:
                continue
            edge = min(x - x0, x1 - x, z - z0, z1 - z)
            if (x, z) not in rocks:
                if edge == 0 and rng.random() < 0.4:
                    continue
                if (x, z) in bare:
                    continue

            column = moss(x, z, crib, rng) if damp else sand(x, z, rng)
            if (x, z) in rocks:
                column = [SHADOW if damp else CLAY, rocks[x, z]]
            # Keep the middle low for the spider, and tuck under the log arch.
            if edge >= 3 or (tx, ty + 1, tz) in tank.voxels:
                column = column[-1:]
            for level, color in enumerate(column):
                m.put("bed", x, SOIL_Y + level, z, color)

    for x, y, z in m.voxels:
        assert x0 <= x <= x1 and z0 <= z <= z1 and SOIL_Y <= y < SOIL_Y + 4
        assert (x // 2 - ox, y // 2 - oy, z // 2 - oz) not in tank.voxels
        if x0 + 3 <= x <= x1 - 3 and z0 + 3 <= z <= z1 - 3:
            assert y == SOIL_Y
    return m


MODELS = [
    lambda: bed("substrate_frontier_moss", crib=False, damp=True),
    lambda: bed("substrate_rust_sand", crib=False, damp=False),
    lambda: bed("substrate_frontier_moss_crib", crib=True, damp=True),
    lambda: bed("substrate_rust_sand_crib", crib=True, damp=False),
]


def main(argv: list[str] | None = None) -> None:
    out, explicit, _ = parse_out_arg(argv, OUT)
    x0, x1, z0, z1 = CRIB_SOIL
    print(f"Crib soil: x {x0 // 2}..{x1 // 2}, z {z0 // 2}..{z1 // 2}, top y={SOIL_Y // 2}"
          f" -> half voxels x {x0}..{x1}, z {z0}..{z1}, start y={SOIL_Y}")
    for build in MODELS:
        model = build()
        if skip_contracted(model.name, out, explicit):
            print(f"Skipped {model.name} (has model contract)")
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, model.size())


if __name__ == "__main__":
    main()
