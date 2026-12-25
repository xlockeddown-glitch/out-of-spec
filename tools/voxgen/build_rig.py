"""Rebuild the Marmalade Patch drill rig (slice 384) with python tools/voxgen/build_rig.py.

Add --preview to render the contact sheet with Pillow 10.1 or later.
"""
import sys
from math import atan2, hypot, pi
from pathlib import Path

from build_marmalade import (AMBER, BARK, BISCUIT, BRASS, BRONZE, CREAM, GOLD, HIDE, INK,
                             IRON, JAM, LEAF, MILK, MOSS, ORANGE, PEEL, RED, RUST, SAGE,
                             SILVER, THREAD, TIN)
from build_maybe import disc, preview, stack
import build_models as bm
from build_models import OUT
from voxlib import Model


def base_plate(m):
    # Rolled steel edging, clipped corners and a notch for the hose coupling.
    for x in range(-30, 30):
        u = abs(x + .5)
        end = min(29, 54 - int(u))
        nose = -end - 1 + max(0, min(6, 12 - int(u)))
        m.box("deck", x, x, 0, 0, nose, end, INK)
        m.box("deck", x, x, 1, 2, nose, end, IRON)
        for z in range(nose, end + 1):
            d = hypot(x + .5, z + .5)
            if d < 5:
                m.clear_box(x, x, 0, 2, z, z)
                continue
            edge = min(29 - int(u), z - nose, end - z)
            c = TIN if edge > 1 else MOSS if edge else SAGE
            if edge > 1 and (int(u) == 13 or z in (-12, 11)):
                c = IRON
            m.put("deck", x, 3, z, c)
    for side in (-1, 1):
        for z in (-24, 24):
            x = side * 24
            stack(m, "bolts", x, z, 4, [(1, 4.3, IRON), (1, 3.8, BRONZE),
                                       (1, 3, BRASS), (1, 2.8, GOLD)])
            m.box("bolts", x - 1, x, 7, 7, z - 1, z, BRONZE)
        for z in (-16, -10, 9, 16):
            m.box("deck", side*29 - 1, side*29, 1, 2, z, z + 1, BRONZE)
        for z in range(15, 26, 3):
            m.box("deck", side*4, side*10, 4, 4, z, z, IRON)

    # Open annular flange. Leave daylight between the auger and the throat.
    for y, (radius, c) in enumerate(((12, IRON), (11.6, SAGE), (10.5, CREAM),
                                    (9.6, MILK), (8.5, BRONZE), (8.5, BRASS)), 4):
        m.disc_y("collar", 0, 0, radius, y, c, hollow=5)
        m.disc_y("collar", 0, 0, 6, y, INK if y < 9 else IRON, hollow=5)
    for x, z in ((-7, 0), (7, 0), (0, -7), (0, 7), (-5, -5), (5, -5), (-5, 5), (5, 5)):
        m.box("collar", x - 1, x, 10, 10, z - 1, z, GOLD)


def mast(m):
    for side in (-1, 1):
        # Broad enamel shoes and a second, raking pair of legs behind the bore.
        for x, z in ((21*side, 0), (16*side, 16)):
            stack(m, "shoes", x, z, 4, [(1, 6.5, BARK), (1, 6.5, RUST), (2, 5.8, CREAM),
                                        (1, 5.3, MILK), (1, 4.8, BRONZE)])
            for dx in (-3, 2):
                m.put("shoes", x + dx, 7, z - 5, BRASS)
        for y in range(9, 54):
            t = (y - 9) / 44
            x, z = side * round(16 - 11*t), round(16 - 13*t)
            m.box("braces", x - 2, x + 1, y, y, z - 2, z + 1, MOSS)
            m.box("braces", x - 2, x + 1, y, y, z + 1, z + 1, SAGE)
            if y in (14, 15, 29, 30):
                m.box("braces", x - 1, x, y, y, 0, z, BRONZE)
                m.box("braces", x - 1, x, y, y, z + 2, z + 2, BRASS)
            x = side * round(21 - 16*t)
            m.box("mast", x - 3, x + 2, y, y, -3, 2, MOSS)
            m.box("mast", x - 3, x + 2, y, y, -3, -2, SAGE)
            m.box("mast", x - 3, x - 3, y, y, -3, 2, LEAF)
            if y in (12, 13, 14, 27, 28, 29, 44, 45, 46):
                m.box("bands", x - 4, x + 3, y, y, -4, 3, BRONZE if y % 3 == 2 else RUST)
                m.box("bands", x - 1, x, y, y, -5, -5, GOLD if y % 3 == 1 else BRASS)
        m.line("braces", (side*15 - 1, 15, 13), (side*13 - 1, 30, 1), SAGE, 2)
    for z in (-5, 6):
        m.box("tie", -13, 12, 34, 37, z, z + 1, MOSS)
        m.box("tie", -13, 12, 37, 37, z, z + 1, LEAF)
        for x in (-11, 11):
            m.box("tie", x - 1, x, 35, 36, z - 1, z + 2, BRASS)

    # Saddle leather sewn over a split in the -X leg.
    for i in range(8):
        x = -18 + i//3
        for j in range(-3, 3):
            if j in (-3, 2) and i in (0, 7):
                continue
            stitch = (j in (-3, 2) and i % 2) or (i in (0, 7) and j % 2)
            m.put("patch", x + j, 17 + i, -4, THREAD if stitch else HIDE)


def crown(m):
    for x in range(-11, 11):
        cut = max(0, int(abs(x + .5)) - 7)
        m.box("crown", x, x, 49, 50, -6 + cut, 5 - cut, RUST)
        m.box("crown", x, x, 51, 57 - cut, -6 + cut, 5 - cut, CREAM)
        m.box("crown", x, x, 58 - cut, 58 - cut, -5 + cut, 4 - cut, MILK)
    for x in range(-3, 5):
        for z in range(-3, 3):
            edge_x, edge_z = x in (-3, 4), z in (-3, 2)
            if edge_x and edge_z:
                continue
            stitch = (edge_x and z % 2) or (edge_z and x % 2)
            m.put("patch", x, 59, z, THREAD if stitch else SAGE)
    # Exposed sheave and its through-pin.
    for z, step in ((-7, -1), (6, 1)):
        for i, radius, c in ((0, 6.3, IRON), (1, 5.5, BRONZE), (2, 5.1, BRASS),
                             (2, 3.8, RUST), (3, 2.6, GOLD), (4, 1.6, BRONZE)):
            disc(m, "pulley", 0, 54, radius, z + i*step, z + i*step, c)
        for x in (-7, 6):
            m.put("crown", x, 53, z, BRASS)

    # A folded orange pennant on a short brass staff.
    m.box("staff", -8, -7, 57, 66, -1, 0, BRONZE)
    m.box("staff", -8, -7, 67, 67, -1, 0, GOLD)
    for i, z in enumerate((-1, -1, -2, -2, -2, -1, -1, 0, 0, 0, -1, -1, -2)):
        x = -9 - i
        y = 62 + int(2 <= i <= 5) + int(i >= 11)
        r = 3 - i//4
        m.box("flag", x, x, y - r, y + r + 1, z, z + 1, JAM if z == -2 else ORANGE)
        m.box("flag", x, x, y - r, y - r, z, z + 1, PEEL)
        m.box("flag", x, x, y + r + 1, y + r + 1, z, z + 1, AMBER)
        if i == 1:
            m.box("flag", x, x, y - r, y + r + 1, z, z + 1, THREAD)


def drill(m):
    # The point meets the ground at (0, 0, 0). Wind a cutting lip around the core.
    stack(m, "bit", 0, 0, 0, [(2, 1.4, SILVER), (20, 2.1, IRON)])
    for y in range(2, 22):
        for x in range(-4, 4):
            for z in range(-4, 4):
                angle = atan2(z + .5, x + .5)
                flight = (y - 7 * angle / (2*pi)) % 7
                if flight < 2.5 and hypot(x + .5, z + .5) <= min(4, 1 + y/2):
                    m.put("bit", x, y, z, SILVER if flight > 1.4 else TIN)
    stack(m, "rod", 0, 0, 22, [(1, 3.4, BRONZE), (2, 3.4, BRASS), (1, 3, GOLD),
                               (14, 2.2, TIN), (1, 3, IRON), (2, 4, BRASS),
                               (4, 4.4, RUST), (2, 5, BRONZE)])
    m.box("rod", -1, -1, 26, 39, -2, -2, SILVER)


def motor(m):
    # Round the cowling down over the side vents, like the rover's bonnet.
    for x in range(10, 28):
        for z in range(-19, -5):
            d = hypot(max(0, abs(x - 18.5) - 5), max(0, abs(z + 12.5) - 3))
            if d > 4.2:
                continue
            h = 21 - int((d/2)**2)
            m.box("motor", x, x, 4, 5, z, z, RUST)
            m.box("motor", x, x, 6, 7, z, z, SAGE)
            m.box("motor", x, x, 8, h - 1, z, z, CREAM)
            m.put("motor", x, h, z, MILK)
    for x in (10, 27):
        for z in (-15, -12, -9):
            m.box("vents", x, x, 10, 15, z, z, BRONZE)
            m.box("vents", x, x, 11, 15, z, z, IRON)
    stack(m, "cap", 22, -11, 22, [(1, 3, BRONZE), (1, 2.5, BRASS)])
    for x, z in ((14, -13), (14, -12), (15, -12), (19, -16)):
        m.put("motor", x, 21, z, BISCUIT)

    # Brass flywheel on a dark backplate, with a dogleg crank and wooden grip.
    disc(m, "motor", 19, 14, 7.7, -20, -19, IRON)
    for x in range(12, 26):
        for y in range(7, 21):
            u, v = x - 18.5, y - 13.5
            r = hypot(u, v)
            if r <= 7.1 and (r > 5 or min(abs(u), abs(v)) < 1):
                m.box("flywheel", x, x, y, y, -22, -21, BRONZE)
                m.put("flywheel", x, y, -22, GOLD if r > 6 and v > 0 else BRASS)
    disc(m, "flywheel", 19, 14, 2.7, -23, -20, BRASS)
    for i in range(7):
        m.box("crank", 17 + i, 19 + i, 13 + i, 15 + i, -25, -24, RUST)
        m.box("crank", 18 + i, 19 + i, 13 + i, 14 + i, -25, -25, RED)
    disc(m, "crank", 19, 14, 1.5, -26, -25, GOLD)
    disc(m, "crank", 25, 20, 1.6, -30, -26, BARK)
    disc(m, "crank", 25, 20, 1.6, -29, -27, HIDE)
    disc(m, "crank", 25, 20, 1, -30, -30, BRASS)


def hose(m):
    for i, x in enumerate((0, 0, 0, -1, -2, -3, -4, -5, -6, -6, -6,
                           -6, -5, -4, -3, -2, -1, 0, 0, 0)):
        y = 6 + max(0, 3 - i//2) - max(0, i - 15)
        z = -8 - i
        disc(m, "hose", x, y, 2.2, z, z, IRON if i % 4 else INK)
        if i in (9, 10):
            disc(m, "hose", x, y, 2.5, z, z, ORANGE)
        if i in (0, 1, 2, 14, 15):
            disc(m, "hose", x, y, 2.8, z, z, BRASS if i == 1 else BRONZE)
    disc(m, "hose", 0, 3, 3, -30, -27, BRONZE)
    disc(m, "hose", 0, 3, 3, -30, -29, BRASS)
    disc(m, "hose", 0, 3, 1.6, -30, -30, INK)


def well_rig() -> Model:
    m = Model("well_rig")
    base_plate(m)
    mast(m)
    crown(m)
    drill(m)
    motor(m)
    hose(m)
    return m


def well_pipe() -> Model:
    m = Model("well_pipe")
    # Matching flush ends, including the open bore, on a 20-voxel pitch.
    stack(m, "pipe", 0, 0, 0, [(1, 3, BRONZE), (2, 3, BRASS), (1, 2.6, GOLD),
                                (5, 2.1, IRON), (1, 2.1, CREAM), (2, 2.1, ORANGE),
                                (1, 2.1, MILK), (3, 2.1, IRON), (1, 2.6, BRONZE),
                                (2, 3, BRASS), (1, 3, GOLD)])
    m.clear_box(-1, 0, 0, 19, -1, 0)
    return m


def well_gauge() -> Model:
    m = Model("well_gauge")
    stack(m, "post", 0, 0, 0, [(1, 4.3, IRON), (1, 4.3, BRONZE), (1, 3.6, SAGE),
                               (1, 3, LEAF), (4, 2.1, CREAM), (1, 2.6, BRASS),
                               (4, 2.6, MOSS), (1, 2.6, BRASS), (3, 2, BRONZE)])
    disc(m, "stub", 0, 3, 2, 1, 4, RUST)
    disc(m, "stub", 0, 3, 2.6, 4, 4, BRASS)
    disc(m, "stub", 0, 3, 1.5, 4, 4, INK)

    # The handwheel turns about +X, with its rim centred at (6, 11, 0).
    m.disc_x("stem", 2, 5, 11, 0, 1.5, BRONZE)
    for y in range(7, 15):
        for z in range(-4, 4):
            u, v = abs(y - 10.5), abs(z + .5)
            r = hypot(u, v)
            if r <= 4.35 and (r > 3.2 or min(u, v) < 1):
                m.box("valve", 5, 6, y, y, z, z, RED)
    m.disc_x("stem", 7, 7, 11, 0, 1.4, GOLD)

    # Blank enamel at z = -4. The game draws the needle about (0, 22, -4).
    for radius, z0, z1, c in ((4.6, 3, 3, MOSS), (6.4, 2, 2, SAGE),
                              (7.75, -1, 1, BRONZE), (7.3, -3, -2, BRASS),
                              (6.5, -4, -4, BRASS), (5, -4, -4, MILK)):
        disc(m, "dial", 0, 22, radius, z0, z1, c)
    for x in range(-7, 7):
        for y in range(15, 29):
            if 5 < hypot(x + .5, y - 21.5) <= 6.5:
                m.put("bezel", x, y, -5, GOLD if y >= 25 else BRASS)
    for x, y in ((-5, 18), (-5, 25), (4, 18), (4, 25)):
        m.put("bezel", x, y, -5, BRONZE)
    return m


def preview_sheet(models):
    from PIL import Image, ImageDraw, ImageFont

    views = (("Well rig", 860, -24, 23), ("Well pipe", 380, -21, 18), ("Well gauge", 580, 37, 12))
    sheet = Image.new("RGB", (sum(v[1] + 6 for v in views) + 6, 836), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=32)
    left = 6
    for model, (title, width, yaw, tilt) in zip(models, views):
        sheet.paste(preview(model, width, 760, yaw, tilt), (left, 6))
        draw.text((left + 18, 780), title, fill=BARK, font=font)
        left += width + 6
    sheet.save(Path(__file__).parent / "sheets" / "rig.png")


def main(argv=None):
    out, explicit_out, rest = bm.parse_out_arg(argv, OUT, ("--preview",))
    models = (well_rig(), well_pipe(), well_gauge())
    for model in models:
        if bm.skip_contracted(model.name, out, explicit_out):
            print(f"Skipped {model.name} (has model contract)")
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, model.size())
    if "--preview" in rest:
        preview_sheet(models)


if __name__ == "__main__":
    main()
