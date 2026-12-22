"""Rebuild Short Measure (slice 407) with python tools/voxgen/build_short_measure.py.

Add --preview to render the contact sheet with Pillow 10.1 or later.
"""
import sys
from math import cos, hypot, radians, sin
from pathlib import Path

from build_marmalade import BARK, BRASS, BRONZE, CREAM, GOLD, INK, MILK, SEA
from build_maybe import TEAL, WALNUT, disc, preview, stack
from build_models import OUT
from voxlib import Model, hex_rgb

# Vermilion enamel with a darker return on the underside of each casting.
ENAMEL, EDGE, OXBLOOD = "#E53719", "#FF5927", "#96202A"
PETROL, AQUA = "#124453", "#64C6B2"
HONEY, AMBER, GRAIN = "#F7BE64", "#CE7935", "#FFE19A"
ESPRESSO, POLISH = "#412434", "#905038"


def weighing_pan(m):
    # The rolled cream lip continues around to the loading side.
    for y, w, d, color in ((0, 15, 9, OXBLOOD), (1, 16, 10, BRASS),
                           (2, 16, 10, MILK), (3, 15, 9, ENAMEL)):
        for x in range(-w, w):
            cut = max(0, int(abs(x + .5)) - w + 3)
            m.box("base", x, x, y, y, -d + cut, d - cut - 1, color)
    # Leave a 14-voxel drum clear between z = -4 and z = 10.
    stack(m, "pan", 0, 3, 4, [(1, 5.5, PETROL), (1, 7.3, BRASS), (1, 7.3, GOLD)])
    m.disc_y("pan", 0, 3, 6, 6, SEA)
    m.clear_box(-3, 2, 5, 6, -4, -4)
    for x in (-12, 12):
        for z in (0, 6):
            m.box("bolts", x - 1, x, 4, 4, z - 1, z, GOLD)

    # Test weight hook against a shallow enamel recess.
    m.box("socket", -7, 6, 1, 6, -9, -5, SEA)
    m.clear_box(-7, 6, 1, 2, -10, -10)
    m.box("hook", -2, 3, 1, 1, -10, -10, BRASS)
    m.box("hook", -3, -2, 2, 6, -10, -10, GOLD)
    m.box("hook", -1, 2, 2, 2, -10, -10, GOLD)
    m.box("hook", 3, 4, 2, 3, -10, -10, GOLD)
    m.box("hook", -4, -1, 6, 6, -10, -10, BRASS)
    m.box("hook", 3, 4, 4, 4, -10, -10, MILK)


def cabinet(m):
    # Red boots and cream corner castings outside the sticker border.
    m.box("frame", -14, 13, 8, 28, -9, -5, ENAMEL)
    m.box("liner", -7, 6, 7, 28, -5, -5, CREAM)
    m.box("sill", -16, 15, 7, 7, -10, -5, BRASS)
    for s in (-1, 1):
        x = 12*s
        m.box("boots", x - 4, x + 3, 3, 4, -10, -5, ENAMEL)
        m.box("boots", x - 4, x + 3, 5, 6, -10, -5, EDGE)
        inner = 7 if s > 0 else -8
        m.box("boots", inner, inner, 3, 6, -10, -5, OXBLOOD)
        m.box("boots", x - 2, x + 1, 4, 5, -10, -10, GOLD)
        m.box("posts", 15*s - 1, 15*s, 8, 28, -10, -5, MILK)
        m.box("posts", 13*s - 2, 13*s + 1, 5, 28, -5, -3, ENAMEL)
        for y, z in enumerate((-2, -2, -1, -1, 0, 1, 2, 4, 6), 20):
            m.box("posts", 13*s - 2, 13*s + 1, y, y, -2, z, ENAMEL)
        m.box("guides", 8*s - 1, 8*s, 7, 28, -4, -3, OXBLOOD)
        m.box("guides", 8*s - 1, 8*s, 9, 26, -3, -3, BRASS)

    # A stepped bonnet with two ivory ribs rolling over its shoulders.
    for x in range(-16, 16):
        u = abs(x + .5)
        for z in range(-10, 10):
            r = hypot(max(0, u - 10), max(0, z + .5 - 4))
            if r > 6:
                continue
            top = 39 - round(max(0, r - 1)**2 / 6)
            m.box("hood", x, x, 29, top, z, z, ENAMEL)
            m.put("hood", x, 29, z, OXBLOOD)
            m.put("hood", x, 32, z, BRASS)
            m.put("hood", x, top, z, MILK if 11 < u < 14 and z < 8 else EDGE)
    for s in (-1, 1):
        outer = 15 if s > 0 else -16
        # Wide louvres on the side of each leg, below the brass winding knob.
        m.box("vents", outer, outer - s, 12, 25, -8, -2, ENAMEL)
        for y in (14, 18, 22):
            m.clear_box(outer, outer, y, y + 1, -7, -3)
            m.box("vents", outer - s, outer - s, y, y + 1, -7, -3, PETROL)
            m.box("vents", outer, outer, y + 2, y + 2, -7, -3, CREAM)
        m.disc_x("trim", outer, outer, 33, 1, 3.5, OXBLOOD)
        m.disc_x("trim", outer, outer, 33, 1, 3, BRASS)
        m.disc_x("trim", outer, outer, 33, 1, 2, GOLD)
        # Cream wings on either end of the nameplate.
        edge = outer - s
        m.box("trim", edge, edge - 4*s, 36, 36, -10, -10, MILK)
        m.box("trim", edge - s, edge - 4*s, 34, 34, -10, -10, CREAM)
    for y in (33, 35):
        m.box("vents", -7, 6, y, y, 9, 9, OXBLOOD)
        m.box("vents", -6, 5, y, y, 9, 9, INK)

    # The game supplies the sticker and the lettering on these two planes.
    m.box("sticker", -14, 13, 8, 31, -10, -10, CREAM)
    m.box("name", -10, 9, 33, 38, -10, -10, INK)


def meter_dial(m):
    # Broad dark case around a stepped brass bezel and a pale ceramic dial.
    stack(m, "dial", 0, 0, 40, [(1, 9, OXBLOOD), (2, 10, INK), (1, 9, BRASS)])
    m.disc_y("dial", 0, 0, 8.2, 43, GOLD)
    m.disc_y("dial", 0, 0, 7, 43, MILK)
    for x in (-6, 5):
        m.box("ticks", x, x, 43, 43, 0, 1, INK)
    for x in (-5, 4):
        m.box("ticks", x, x, 43, 43, 3, 4, INK)
    m.box("ticks", -1, 0, 43, 43, 5, 6, INK)
    for z, x in enumerate((-1, -1, -1, -2, -2, -3, -3), -2):
        m.box("needle", x, x + 1, 43, 43, z, z, "#E51929")
    m.disc_y("needle", 0, -2, 2, 43, INK)
    m.disc_y("needle", 0, -2, 1, 43, BRASS)


def buying_meter() -> Model:
    m = Model("buying_meter")
    weighing_pan(m)
    cabinet(m)
    meter_dial(m)
    return m


def seat(m):
    # Two deep boards, a shadow in the joint and a rounded honey-coloured nose.
    m.box("seat", -17, 16, 6, 7, -6, 4, AMBER)
    m.box("seat", -17, 16, 7, 8, -7, -3, HONEY)
    m.box("seat", -17, 16, 8, 8, -1, 4, HONEY)
    m.box("seat", -16, 15, 8, 8, -7, -7, GRAIN)
    for x, z, length in ((-9, -5, 8), (5, -4, 6), (-5, 0, 4), (1, 1, 9)):
        m.box("grain", x, x + length - 1, 8, 8, z, z, GRAIN)


def arm_gear(m, x):
    # Recess the seat under the wheel so all eight teeth show.
    m.clear_box(x - 4, x + 3, 7, 8, -7, -7)
    m.box("saddle", x - 4, x + 3, 7, 8, -6, -6, SEA)
    disc(m, "gear", x, 12, 3.7, -6, -6, BRONZE)
    disc(m, "gear", x, 12, 3.7, -7, -7, GOLD)
    for dx, dy in ((-4, 0), (4, 0), (0, -4), (0, 4),
                   (-3, -3), (-3, 3), (3, -3), (3, 3)):
        u, v = x + dx, 12 + dy
        m.box("gear", u - 1, u, v - 1, v, -6, -6, BRONZE)
        m.box("gear", u - 1, u, v - 1, v - 1, -7, -7, BRASS)
        m.box("gear", u - 1, u, v, v, -7, -7, GOLD)
    disc(m, "hub", x, 12, 2.6, -7, -7, PETROL)
    m.box("hub", x - 1, x, 11, 11, -7, -7, BRASS)
    m.box("hub", x - 1, x, 12, 12, -7, -7, MILK)


def pipe_frame(m, x):
    # Flared cast feet and thick pipe elbows at either end of the timber.
    for z in (-3.5, 3.5):
        stack(m, "legs", x, z, 0, [(1, 3.8, SEA), (1, 3.8, TEAL), (3, 2.9, PETROL)])
    m.box("saddle", x - 3, x + 2, 5, 5, -6, 5, TEAL)
    m.box("saddle", x - 3, x + 2, 6, 6, -6, 5, SEA)
    m.box("posts", x - 2, x + 1, 6, 17, 3, 6, PETROL)
    m.box("arms", x - 2, x + 1, 9, 12, -5, -2, SEA)
    disc(m, "arms", x, 12, 2.3, -5, 0, TEAL)
    m.box("arms", x - 1, x, 13, 13, -5, 0, AQUA)
    m.box("arms", x - 2, x + 1, 10, 12, 1, 2, PETROL)
    arm_gear(m, x)


def backrest(m):
    # A thick walnut rail with clipped corners and a polished crown.
    for x in range(-18, 18):
        u = abs(x + .5)
        top = 23 - (u > 14) - (u > 16)
        m.box("back", x, x, 12, top, 3, 6, WALNUT)
        m.box("back", x, x, top, top, 4, 6, POLISH)
    m.box("rail", -14, 13, 14, 14, 6, 6, ESPRESSO)
    m.box("rail", -14, 13, 20, 20, 6, 6, POLISH)
    for s in (-1, 1):
        x = 16*s
        m.box("straps", x - 2, x + 1, 12, 20, 6, 6, SEA)
        m.box("straps", x - 2, x + 1, 20, 21, 6, 6, BRASS)
        for y in (14, 20):
            m.box("bolts", x - 1, x, y, y, 2, 2, BRASS)
            m.box("bolts", x - 1, x, y + 1, y + 1, 2, 2, GOLD)
            m.box("bolts", x - 1, x, y, y + 1, 6, 6, BRASS)

    # A seven-voxel plate needs a half-step up to centre it at y = 18.
    # The border sits flush with it, clear of the armrests.
    for x in range(-15, 15):
        for y in range(13, 22):
            rim = x in (-15, 14) or y in (13, 21)
            m.voxels[x, y + .5, 2] = ("mount", ESPRESSO) if rim else ("plaque", MILK)


def bram_bench() -> Model:
    m = Model("bram_bench")
    seat(m)
    for x in (-13, 13):
        pipe_frame(m, x)
    backrest(m)
    return m


def front_view(models, width, height, scale):
    """Compare the two silhouettes on grass at the same pixels per voxel."""
    from PIL import Image, ImageDraw

    image = Image.new("RGB", (width, height), "#89AE58")
    draw = ImageDraw.Draw(image)
    up, back = scale * cos(radians(35)), scale * sin(radians(35))
    baseline = height / 2 + 18 * up
    for m, centre in zip(models, (-20, 18)):
        cx = width / 2 + centre * scale
        rx = m.size()[0] * scale * .52
        ry = m.size()[2] * back * .52
        draw.ellipse((cx - rx, baseline - ry, cx + rx, baseline + ry), fill="#749648")
        # With no yaw each visible face projects to a rectangle.
        for x, y, z in sorted(m.voxels, key=lambda p: (p[2], -p[1]), reverse=True):
            left, right = round(cx - (x + 1)*scale), round(cx - x*scale) - 1
            base = baseline - y*up - z*back
            top = round(base - up)
            rgb = hex_rgb(m.voxels[x, y, z][1])
            if (x, y, z - 1) not in m.voxels:
                draw.rectangle((left, top, right, round(base) - 1),
                               fill=tuple(round(c * .82) for c in rgb))
            if (x, y + 1, z) not in m.voxels:
                draw.rectangle((left, round(base - up - back), right, top - 1),
                               fill=tuple(min(255, round(c * 1.12)) for c in rgb))
    return image


def preview_sheet(models):
    from PIL import Image, ImageDraw, ImageFont

    meter, bench = models
    views = ((meter, "Buying meter", 590, 28, 31),
             (meter, "Drum platform", 530, -144, 19),
             (bench, "Bram's bench", 846, -24, 28))
    sheet = Image.new("RGB", (sum(v[2] + 6 for v in views) + 492, 734), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=28)
    left = 6
    for m, title, width, yaw, tilt in views:
        sheet.paste(preview(m, width, 660, yaw, tilt), (left, 6))
        draw.text((left + 18, 684), title, fill=BARK, font=font)
        left += width + 6
    for title, y, height, scale in (("Close view", 6, 344, 5.6), ("Game distance", 418, 248, 2.8)):
        sheet.paste(front_view(models, 480, height, scale), (left, y))
        draw.text((left + 18, y + height + 18), title, fill=BARK, font=font)
    sheet.save(Path(__file__).parent / "sheets" / "short_measure.png")


if __name__ == "__main__":
    models = (buying_meter(), bram_bench())
    for model in models:
        model.write_glb(OUT / f"{model.name}.glb")
        print(model.name, model.size(), "voxels,", tuple(n / 20 for n in model.size()), "m")
    if "--preview" in sys.argv:
        preview_sheet(models)
