"""Rebuild Short Measure (slice 407) with python tools/voxgen/build_short_measure.py.

Add --preview to render the contact sheet with Pillow 10.1 or later.
"""
import sys
from math import cos, hypot, radians, sin
from pathlib import Path

from build_marmalade import BARK, BRASS, CREAM, GOLD, INK, MILK, SEA
from build_maybe import TEAL, preview, stack
from build_models import OUT, parse_out_arg, skip_contracted
from voxlib import Model, hex_rgb

# Vermilion enamel with a darker return on the underside of each casting.
ENAMEL, EDGE, OXBLOOD = "#E53719", "#FF5927", "#96202A"
PETROL = "#124453"

# Oiled timber, with a lighter lip on the front of the seat.
CHESTNUT, CEDAR, APRICOT = "#B15A35", "#D46B30", "#FF9E4C"
PIPE = "#19656B"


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
    # Three planks with open joints at z = -4 and 0. Shade the two
    # recessed edges so the seams survive the high front camera.
    for z in (-7, -3, 1):
        m.box("seat", -18, 17, 7, 7, z, z + 2, CHESTNUT)
        m.box("seat", -18, 17, 8, 8, z, z, CHESTNUT)
        m.box("seat", -18, 17, 8, 8, z + 1, z + 2, CEDAR)
    # Roll the front edge under and ease the corners.
    m.clear_box(-18, 17, 7, 8, -7, -7)
    m.box("seat", -17, 16, 8, 8, -7, -7, APRICOT)
    for x in (-18, 17):
        m.clear_box(x, x, 7, 8, -6, -6)


def arm_gear(m, x):
    # Six teeth cut from one flat casting, with the timber axle showing.
    profile = ("...##...", "##.##.##", "########", ".##++##.")
    for y, row in enumerate(profile + profile[::-1], 9):
        for u, cell in enumerate(row, x - 4):
            if cell != ".":
                m.put("gear", u, y, -6, GOLD if cell == "#" else CHESTNUT)


def pipe_frame(m, side):
    # Stagger the legs so the rear pair shows between the front pipes.
    front, rear = 14 * side, 9 * side
    for x, z, radius in ((front, -5, 2.05), (rear, 1.5, 2.25)):
        stack(m, "legs", x, z, 0, [(2, radius, PIPE), (5, radius, TEAL)])
    m.box("support", front - 1, front, 6, 6, -5, 3, PIPE)
    m.box("support", min(front, rear) - 1, max(front, rear), 6, 6, 1, 3, PIPE)

    arm = 15 * side
    m.box("arms", front - 1, front, 9, 11, -5, -4, CHESTNUT)
    m.box("arms", arm - 2, arm + 1, 12, 13, -5, 3, CHESTNUT)
    m.box("arms", arm - 2, arm + 1, 14, 14, -4, 2, CEDAR)
    arm_gear(m, front)


def backrest(m):
    # A shallow arched rail between two posts, open below the plaque.
    for x, outer in ((-18, -18), (15, 17)):
        m.box("posts", x, x + 2, 7, 22, 3, 6, CHESTNUT)
        m.clear_box(outer, outer, 22, 22, 3, 6)
        m.clear_box(outer, outer, 7, 21, 6, 6)
    m.box("back", -15, 14, 14, 20, 3, 4, CHESTNUT)
    m.box("back", -15, 14, 21, 22, 3, 5, CHESTNUT)
    m.box("back", -11, 10, 23, 23, 3, 5, CHESTNUT)

    # A seven-voxel plate needs a half-step up to centre it at y = 18.
    # The border sits flush with it, clear of the armrests.
    for x in range(-15, 15):
        for y in range(13, 22):
            rim = x in (-15, 14) or y in (13, 21)
            m.voxels[x, y + .5, 2] = ("mount", BRASS) if rim else ("plaque", MILK)


def bram_bench() -> Model:
    m = Model("bram_bench")
    seat(m)
    for side in (-1, 1):
        pipe_frame(m, side)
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
    out, explicit, _ = parse_out_arg(None, OUT, ("--preview",))
    for model in models:
        if skip_contracted(model.name, out, explicit):
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        print(model.name, model.size(), "voxels,", tuple(n / 20 for n in model.size()), "m")
    if "--preview" in sys.argv:
        preview_sheet(models)
