"""Rebuild Short Measure (slice 407) with python tools/voxgen/build_short_measure.py.

Add --preview to render the contact sheet with Pillow 10.1 or later.
"""
import sys
from math import hypot
from pathlib import Path

from build_marmalade import (BARK, BRASS, BRONZE, CEDAR, CREAM, DEEP, GOLD, GRAIN,
                             HONEY, INK, IRON, MILK, OAK, ORANGE, PEEL, RED,
                             RUST, SEA, SKY)
from build_maybe import disc, preview, stack
from build_models import OUT
from voxlib import Model


def weighing_pan(m):
    # Recess the iron foot beneath the lip of the enamel casting.
    for y, w, d, color in ((0, 15, 9, INK), (1, 16, 10, IRON), (2, 16, 10, PEEL)):
        for x in range(-w, w):
            cut = max(0, int(abs(x + .5)) - w + 3)
            front = -8 if abs(x + .5) < 9 else -d + cut
            m.box("base", x, x, y, y, front, d - cut - 1, color)
    # Load from the back. The 14-voxel drum sits between z = -4 and z = 10.
    stack(m, "pan", 0, 3, 3, [(1, 5, INK), (1, 6.5, BRONZE), (1, 7.3, BRASS),
                               (1, 7.3, GOLD)])
    m.disc_y("pan", 0, 3, 6, 6, IRON)
    m.clear_box(-3, 2, 5, 6, -4, -4)  # Keep the rim clear of the cabinet sill.
    for x in (-12, 12):
        for z in (0, 6):
            m.box("bolts", x - 1, x, 3, 3, z - 1, z, BRASS)
    # A separate hook for the test weight, hanging in the front recess.
    m.box("socket", -9, 8, 2, 6, -8, -6, INK)
    m.box("hook", 1, 2, 2, 6, -10, -9, BRASS)
    m.box("hook", -2, 1, 1, 2, -10, -9, GOLD)
    m.box("hook", -3, -2, 2, 3, -10, -9, BRASS)
    m.box("hook", -3, -2, 4, 4, -10, -9, GOLD)
    m.box("hook", 0, 3, 6, 6, -10, -9, BRONZE)


def cabinet(m):
    # Twin cast uprights flare out beneath the overhanging head.
    for x in (-13, 13):
        for y, w, color in ((3, 3, RUST), (4, 3, BRASS), (5, 2, PEEL), (6, 2, ORANGE)):
            m.box("posts", x - w, x + w - 1, y, y, -9, -4, color)
        for y, z in enumerate((-4, -4, -4, -3, -3, -2, -1, 0, 2, 5), 19):
            m.box("posts", x - 2, x + 1, y, y, -4, z, PEEL)
    for x in range(-16, 16):
        u = int(abs(x + .5))
        front = -9 if u == 15 else -10
        m.box("frame", x, x, 7, 7, front, -5, BRASS)
        m.box("frame", x, x, 8, 28, front, -9, PEEL)
        m.box("frame", x, x, 8, 28, -8, -5, ORANGE)
        # Roll off both shoulders and the two back corners.
        for z in range(front, 10):
            r = hypot(max(0, abs(x + .5) - 10), max(0, z + .5 - 4))
            if r > 6:
                continue
            top = 40 - round(max(0, r - 1)**2 / 5)
            m.box("hood", x, x, 29, 30, z, z, PEEL)
            m.put("hood", x, 31, z, ORANGE)
            m.put("hood", x, 32, z, BRASS)
            m.box("hood", x, x, 33, top - 1, z, z, PEEL)
            m.put("hood", x, top, z, ORANGE)
    # Brass bosses, cream wings beside the name and two vertical drum guides.
    for s in (-1, 1):
        x = -16 if s < 0 else 15
        m.box("trim", x, x, 33, 34, -8, 3, CREAM)
        m.disc_x("trim", x, x, 34, 1, 2.6, RUST)
        m.disc_x("trim", x, x, 34, 1, 2, BRASS)
        m.disc_x("trim", x, x, 34, 1, 1, GOLD)
        edge = -15 if s < 0 else 14
        m.box("trim", edge, edge - 4*s, 36, 36, -10, -10, MILK)
        m.box("trim", edge - s, edge - 4*s, 34, 34, -10, -10, CREAM)
        m.box("guides", 8*s - 1, 8*s, 7, 28, -4, -3, RUST)
        m.box("guides", 8*s - 1, 8*s, 9, 26, -3, -3, BRASS)
        for y in (8, 30):
            m.put("bolts", edge, y, -10, BRASS)
            m.put("bolts", edge, y + 1, -10, GOLD)
    m.box("liner", -7, 6, 7, 28, -5, -5, CREAM)
    for y in (33, 35):
        m.box("vents", -7, 6, y, y, 9, 9, RUST)
        m.box("vents", -6, 5, y, y, 9, 9, INK)
    # The game supplies the sticker and the lettering on these two planes.
    m.box("sticker", -14, 13, 8, 31, -10, -10, CREAM)
    m.box("name", -10, 9, 33, 38, -10, -10, INK)


def meter_dial(m):
    # An oversize brass bezel and a red needle, deliberately shy of its tick.
    stack(m, "dial", 0, 0, 41, [(1, 9, INK), (1, 8.6, BRONZE), (1, 8.4, BRASS)])
    m.disc_y("dial", 0, 0, 7.8, 43, GOLD)
    m.disc_y("dial", 0, 0, 7, 43, MILK)
    for x in (-6, 5):
        m.box("ticks", x, x, 43, 43, 0, 1, INK)
    for x in (-5, 4):
        m.box("ticks", x, x, 43, 43, 3, 4, INK)
    m.box("ticks", -1, 0, 43, 43, 5, 5, INK)
    for z, x in enumerate((-1, -1, -1, -2, -2, -3, -3), -2):
        m.box("needle", x, x + 1, 43, 43, z, z, RED)
    m.disc_y("needle", 0, -2, 2, 43, INK)
    m.disc_y("needle", 0, -2, 1, 43, BRASS)


def buying_meter() -> Model:
    m = Model("buying_meter")
    weighing_pan(m)
    cabinet(m)
    meter_dial(m)
    return m


def seat(m):
    # Daylight between three boards. A few long streaks follow the grain.
    for z, color in ((-7, HONEY), (-3, CEDAR), (1, HONEY)):
        m.box("slats", -16, 15, 7, 7, z, z + 2, OAK)
        m.box("slats", -16, 15, 8, 8, z, z + 2, color)
    for x, z, length, color in ((-11, -6, 7, GRAIN), (4, -5, 5, CEDAR),
                                 (-3, -3, 9, HONEY), (7, -2, 4, HONEY),
                                 (-8, 2, 5, CEDAR), (0, 1, 7, GRAIN)):
        m.box("grain", x, x + length - 1, 8, 8, z, z, color)
    for x in (-12, 11):
        for z in (-6, -2, 2):
            m.put("bolts", x, 8, z, IRON)
    m.box("rail", -13, 12, 5, 6, 1, 2, DEEP)


def arm_gear(m, x):
    # An eight-tooth handwheel on the plug of each elbow.
    disc(m, "gear", x, 14, 3, -6, -5, BRASS)
    for dx, dy in ((-3, 0), (3, 0), (0, -3), (0, 3),
                   (-2, -2), (-2, 2), (2, -2), (2, 2)):
        u = x + dx
        y = 14 + dy
        m.box("gear", u - 1, u, y - 1, y, -6, -5, BRASS)
    disc(m, "hub", x, 14, 2.5, -6, -6, BRONZE)
    disc(m, "hub", x, 14, 2, -6, -6, INK)
    disc(m, "hub", x, 14, 1, -7, -7, GOLD)


def pipe_frame(m, x):
    # Flared feet, a saddle under the slats and a continuous rear upright.
    for z in (-4, 4):
        stack(m, "legs", x, z, 0, [(1, 2.3, INK), (1, 2.1, SEA), (1, 1.5, BRASS),
                                    (2, 1.5, DEEP)])
    inner = x + 2 if x < 0 else x - 3
    outer = x - 2 if x < 0 else x + 1
    m.box("saddle", inner, outer, 5, 6, -6, 5, SEA)
    m.box("posts", x - 1, x, 7, 17, 4, 6, DEEP)
    stack(m, "posts", x, 5, 17, [(1, 2, SEA), (1, 2, BRASS), (1, 1.5, GOLD)])
    # A bent pipe with a coupling at each end and a bolted cap.
    m.box("socket", x - 2, x + 1, 7, 8, -4, -4, DEEP)
    stack(m, "arms", x, -4, 9, [(1, 2, SEA), (5, 1.5, DEEP)])
    disc(m, "arms", x, 14, 1.5, -5, 4, SEA)
    m.box("arms", x - 1, x, 14, 14, -4, 3, SKY)
    for z in (-4, 2):
        disc(m, "arms", x, 14, 2.1, z, z + 1, DEEP)
        disc(m, "arms", x, 14, 2.1, z, z, SEA)
    arm_gear(m, x)


def backrest(m):
    # A gently crowned plank with brass coach bolts.
    for x in range(-13, 13):
        u = abs(x + .5)
        top = 19 - (u > 9)
        m.box("back", x, x, 12, 12, 4, 5, OAK)
        m.box("back", x, x, 13, top - 1, 4, 5, CEDAR)
        m.box("back", x, x, top, top, 4, 5, HONEY)
    m.box("back", -7, 6, 19, 19, 4, 5, GRAIN)
    for x in (-12, 11):
        m.box("straps", x - 1, x + 1, 13, 17, 6, 6, SEA)
        for y in (13, 17):
            m.put("bolts", x, y, 3, GOLD)
            m.put("bolts", x, y, 6, BRASS)
    # The game draws the dedication on the flat 18 by 4 brass face.
    m.box("mount", -10, 9, 13, 18, 3, 3, BARK)
    m.box("mount", -9, 8, 13, 13, 3, 3, BRONZE)
    m.box("plaque", -9, 8, 14, 17, 2, 2, BRASS)


def bram_bench() -> Model:
    m = Model("bram_bench")
    seat(m)
    for x in (-14, 14):
        pipe_frame(m, x)
    backrest(m)
    return m


def preview_sheet(models):
    from PIL import Image, ImageDraw, ImageFont

    meter, bench = models
    views = ((meter, "Buying meter", 700, 28, 31),
             (meter, "Drum platform", 660, -144, 17),
             (bench, "Bram's bench", 1000, -24, 23))
    sheet = Image.new("RGB", (sum(v[2] + 6 for v in views) + 6, 836), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=32)
    left = 6
    for m, title, width, yaw, tilt in views:
        sheet.paste(preview(m, width, 760, yaw, tilt), (left, 6))
        draw.text((left + 18, 780), title, fill=BARK, font=font)
        left += width + 6
    sheet.save(Path(__file__).parent / "sheets" / "short_measure.png")


if __name__ == "__main__":
    models = (buying_meter(), bram_bench())
    for model in models:
        model.write_glb(OUT / f"{model.name}.glb")
        print(model.name, model.size(), "voxels,", tuple(n / 20 for n in model.size()), "m")
    if "--preview" in sys.argv:
        preview_sheet(models)
