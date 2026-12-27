"""Rebuild the plant fittings (slice 390) with python tools/voxgen/build_river_plant_small.py.

Add --preview for the sheet. One voxel is 0.05 m. Local anchors in metres, Y up:
    Tee flanges at (±0.50, 0.25, 0) and (0, 0.25, -0.75).
    Drum scale faces -Z. Waste inlet faces +X at y = 0.20, water surface y = 0.60.
"""
import sys
from math import hypot
from pathlib import Path

from build_marmalade import (BISCUIT, BRASS, BRONZE, CEDAR, CREAM, DEEP, GOLD, HIDE,
                             HONEY, INK, IRON, MILK, MINT, ORANGE, RUST, SEA, SKY, TEAL)
from build_maybe import disc, preview, stack
from build_models import OUT, parse_out_arg, skip_contracted
from build_river_pipes import enamel, river_pipe, socket
from build_river_pump import compact_glb
from voxlib import Model


def river_pipe_tee() -> Model:
    m = Model("river_pipe_tee")
    # A long sleeper anchors the branch, with a transverse saddle under the run.
    for y, color in enumerate((RUST, HIDE)):
        m.box("saddles", -3, 2, y, y, -11, 14, color)
        m.box("saddles", -7, 6, y, y, -4, 3, color)
    for z in (-10, 12):
        m.box("saddles", -3, 2, 1, 1, z, z + 1, CEDAR)
        for x in (-3, 2):
            m.put("saddles", x, 2, z, BRASS)
    for x in (-5, 4):
        m.box("saddles", x - 1, x + 1, 2, 3, -4, 3, CEDAR)
        for z in (-4, 3):
            m.box("saddles", x - 1, x + 1, 3, 3, z, z, HONEY)
            m.put("saddles", x, 2, z, BRASS)

    enamel(m, -7, 6)
    socket(m, -10, 1)
    socket(m, 9, -1)
    # Turn the same pipe and socket a quarter turn about Y.
    branch = Model("branch")
    enamel(branch, -12, -1)
    branch.disc_x("band", -10, -9, 5, 0, 3, ORANGE)
    socket(branch, -15, 1)
    for (x, y, z), value in branch.voxels.items():
        m.voxels[-z - 1, y, x] = value
    for z, color in ((-4, BRONZE), (-5, BRASS)):
        disc(m, "collar", 0, 5, 4, z, z, color)
    for x, y in ((-2, 8), (1, 8), (-4, 6), (3, 6), (-4, 3), (3, 3), (-3, 2), (2, 2)):
        m.put("bolts", x, y, -6, GOLD)
    return m


def drain_hose(m):
    # Tuck the riser into the front-right corner. A notch in the lip lets
    # the hose turn down inside without adding height above the rim.
    m.disc_x("stub", 3, 4, 4, -5, 1.5, IRON)
    m.disc_x("stub", 5, 5, 4, -5, 2.2, BRONZE)
    m.disc_x("stub", 6, 6, 4, -5, 2.2, BRASS)
    m.disc_x("stub", 6, 6, 4, -5, 1.4, INK)
    for y in (2, 5):
        for z in (-7, -4):
            m.put("stub", 6, y, z, GOLD)
    m.box("hose", 5, 6, 6, 17, -6, -5, DEEP)
    m.box("hose", 5, 5, 6, 17, -6, -6, SEA)
    for y in (6, 16):
        m.box("cuffs", 5, 6, y, y, -6, -5, ORANGE)
    for i in range(5):
        m.box("hose", 5 - i, 6 - i, 17, 18, -6 + i, -5 + i, DEEP)
        if 1 <= i <= 3:
            m.box("hose", 5 - i, 6 - i, 19, 19, -6 + i, -5 + i, SEA)
    m.box("hose", 1, 2, 14, 17, -2, -1, DEEP)
    m.disc_y("cuffs", 2, -1, 1.6, 15, BRASS)
    m.disc_y("hose", 2, -1, 1.4, 14, INK)


def river_plant_drum() -> Model:
    m = Model("river_plant_drum")
    stack(m, "bottom", 0, 0, 0, [(1, 6, IRON), (1, 6.4, BISCUIT)])
    for x in range(-7, 7):
        for z in range(-7, 7):
            if 5 < hypot(x + .5, z + .5) <= 6.45:
                color = BISCUIT if min(abs(x + .5), abs(z + .5)) == 2.5 else CREAM
                m.box("staves", x, x, 2, 18, z, z, color)
    for y in (3, 14):
        for i, color in enumerate((BRONZE, BRASS, GOLD)):
            m.disc_y("hoops", 0, 0, 7, y + i, color, hollow=6)
    m.disc_y("rim", 0, 0, 6.8, 19, MILK, hollow=5)
    # The upper edge of each graduation marks a tenth of a metre.
    m.box("scale", -2, 1, 1, 19, -7, -7, DEEP)
    for x in (-3, 2):
        m.box("scale", x, x, 2, 18, -7, -7, SEA)
        for y in (1, 19):
            m.put("scale", x, y, -7, BRASS)
    for y in range(1, 20, 2):
        m.box("scale", -2, 1 if y == 9 else -1, y, y, -7, -7, GOLD if y == 9 else MILK)
    drain_hose(m)
    # Glass keeps the inner wall faces intact when the game hides the water.
    m.glass_parts.add("water")
    m.disc_y("water", 0, 0, 5, 11, SKY)
    m.disc_y("water", 0, 0, 4.3, 11, TEAL)
    m.box("water", -3, -2, 11, 11, 1, 1, MINT)
    m.put("water", -1, 11, 2, MINT)
    return m


def preview_sheet(tee, drum):
    from PIL import Image

    run = Model("run")
    run.voxels.update(tee.voxels)
    for (x, y, z), value in river_pipe().voxels.items():
        for dx in (-30, 30):
            run.voxels[x + dx, y, z] = value
        run.voxels[-z - 1, y, x - 35] = value
    empty = Model("empty")
    empty.voxels = {p: v for p, v in drum.voxels.items() if v[0] != "water"}

    sheet = Image.new("RGB", (1518, 1042), "#FFF6E9")
    for model, x, y, w, h, yaw, tilt in (
            (tee, 6, 6, 660, 510, -42, 30),
            (drum, 672, 6, 414, 510, 22, 15),
            (drum, 1092, 6, 420, 510, -60, 63),
            (run, 6, 522, 1080, 514, 19, 34),
            (empty, 1092, 522, 420, 514, 157, 63)):
        sheet.paste(preview(model, w, h, yaw, tilt), (x, y))
    sheet.save(Path(__file__).parent / "sheets" / "river_plant_small.png")


if __name__ == "__main__":
    models = (river_pipe_tee(), river_plant_drum())
    out, explicit, _ = parse_out_arg(None, OUT, ("--preview",))
    for model in models:
        if skip_contracted(model.name, out, explicit):
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        path = out / f"{model.name}.glb"
        model.write_glb(path)
        compact_glb(path)
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, "x/y/z (m)", tuple(n / 20 for n in model.size()), path.stat().st_size, "bytes")
    print(__doc__.split("\n\n", 1)[1].strip())
    if "--preview" in sys.argv:
        preview_sheet(*models)
