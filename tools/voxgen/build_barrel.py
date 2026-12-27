"""Rebuild the Marmalade Patch pump and scale (slice 385) with python tools/voxgen/build_barrel.py.

Add --preview to render the contact sheet with Pillow 10.1 or later.
"""
import build_models as bm
from math import hypot
from pathlib import Path

from build_marmalade import (AMBER, BARK, BISCUIT, BRASS, BRONZE, CREAM, GOLD, INK,
                             IRON, JAM, LEAF, MILK, MOSS, ORANGE, PEEL, RED, RUST, SAGE)
from build_maybe import disc, preview, stack
from build_models import OUT
from voxlib import Model

DIAL = (0, 20, -15)


def wellhead(m):
    # Raised bronze rim around the orange well cap, with pairs of anchor bolts.
    stack(m, "flange", 0, 0, 0, [(1, 13.5, BARK), (2, 14, BRONZE), (1, 13.6, BRASS)])
    stack(m, "cap", 0, 0, 3, [(1, 10.8, RUST), (1, 10.3, PEEL), (1, 9.8, ORANGE),
                              (1, 9.1, JAM)])
    for x, z in ((-6, -11), (6, -11), (-6, 11), (6, 11),
                 (-11, -6), (-11, 6), (11, -6), (11, 6)):
        m.box("bolts", x - 1, x, 4, 4, z - 1, z, BRONZE)
        m.box("bolts", x - 1, x, 5, 5, z - 1, z, GOLD)
    stack(m, "gland", 0, 0, 7, [(1, 4.7, BRONZE), (1, 4, BRASS), (3, 3, IRON)])
    for x in (-8, 8):
        stack(m, "shoes", x, 0, 4, [(2, 4.2, BARK), (2, 4.2, RUST), (1, 3.7, BRASS)])
        for y in range(9, 15):
            u = x - (y - 9)//2 * (1 if x > 0 else -1)
            m.box("legs", u - 3, u + 2, y, y, -3, 2, MOSS)
            m.box("legs", u - 2, u + 1, y, y, -4, -3, SAGE)
        m.box("shoes", x - 1, x, 7, 7, -5, -5, GOLD)


def cowling(m):
    # Soft shoulders, pale rolled edge and side vents.
    for x in range(-9, 9):
        for z in range(-7, 7):
            d = hypot(max(0, abs(x + .5) - 5), max(0, abs(z + .5) - 3))
            if d > 4:
                continue
            # Drop the shoulders early enough for the counterweight at full tilt.
            h = 24 - int(d + .5)
            m.box("body", x, x, 12, 12, z, z, MOSS)
            m.box("body", x, x, 13, 14, z, z, SAGE)
            m.box("body", x, x, 15, h - 1, z, z, CREAM)
            m.put("body", x, h, z, MILK)
    for x in (-9, 8):
        for z in (-3, 0, 3):
            m.box("vents", x, x, 16, 19, z, z, IRON)
            m.put("vents", x, 16, z, BRONZE)
    for x in (-7, 6):
        for z in (-7, 6):
            m.put("body", x, 20, z, BRASS)
    # Small bolted access cover on the back.
    m.box("cover", -5, 4, 16, 21, 7, 7, BISCUIT)
    m.box("cover", -4, 3, 17, 21, 7, 7, MILK)
    for x in (-4, 3):
        m.put("cover", x, 20, 7, BRASS)
        m.box("cover", x, x, 15, 16, 7, 7, BRONZE)
    # Cast outlet sweeps up behind the horse-head, outside its rocking plane.
    stack(m, "elbow", -9, 6, 14, [(2, 3.1, BRONZE), (1, 3.1, BRASS), (7, 2.3, SAGE)])
    m.disc_x("elbow", -12, -9, 24, 6, 2.3, SAGE)
    m.disc_x("elbow", -12, -12, 24, 6, 3.1, BRONZE)
    m.disc_x("elbow", -14, -13, 24, 6, 3.1, BRASS)
    m.disc_x("elbow", -14, -14, 24, 6, 1.9, INK)


def handwheel(m):
    disc(m, "stem", 0, 17, 4, -8, -7, BRONZE)
    disc(m, "stem", 0, 17, 2.5, -11, -9, IRON)
    for x in range(-7, 7):
        for y in range(10, 24):
            u, v = abs(x + .5), abs(y - 16.5)
            r = hypot(u, v)
            if r <= 6.9 and (r > 4.8 or min(u, v) < 1):
                m.box("wheel", x, x, y, y, -12, -11, RUST)
                m.put("wheel", x, y, -12, RED)
    m.box("wheel", -2, 1, 23, 23, -12, -12, PEEL)
    disc(m, "wheel", 0, 17, 2.3, -13, -11, BRASS)
    disc(m, "wheel", 0, 17, 1.4, -14, -14, GOLD)


def fork(m):
    # Six voxels of daylight between the ears. Both bearings centre on (0, 30, 0).
    for z, step in ((-4, -1), (3, 1)):
        for y in range(24, 31):
            r = 5 if y < 26 else 4
            m.box("fork", -r, r - 1, y, y, z, z + 2*step, MOSS if y == 25 else SAGE)
        disc(m, "fork", 0, 30, 4, z, z + 2*step, SAGE)
        for i, r, c in ((3, 3.4, BRONZE), (4, 2.8, BRASS), (5, 1.5, GOLD)):
            disc(m, "bearing", 0, 30, r, z + i*step, z + i*step, c)


def barrel_pump() -> Model:
    m = Model("barrel_pump")
    wellhead(m)
    cowling(m)
    handwheel(m)
    fork(m)
    return m


def barrel_beam() -> Model:
    # Centre the odd-height and odd-depth casting on its pivot, including the pin.
    m = Model("barrel_beam", offset=(0, -.5, -.5))
    m.box("arm", -9, 8, -1, 1, -1, 1, CREAM)
    m.box("arm", -9, 8, 1, 1, -1, 1, MILK)
    m.box("arm", -9, 8, -1, -1, -1, 1, SAGE)
    disc(m, "journal", 0, .5, 2.7, -2, 2, MOSS)
    for z in (-2, 2):
        disc(m, "journal", 0, .5, 1.4, z, z, BRASS)
    # Curved orange shoe, with a darker running surface and a pinned cheek.
    for y, (left, right) in enumerate(((-11, -10), (-12, -10), (-12, -9), (-12, -8),
                                       (-12, -8), (-11, -8), (-10, -9)), -3):
        m.box("head", left, right, y, y, -2, 2, ORANGE if y < 2 else JAM)
        m.box("head", left, left, y, y, -2, 2, PEEL)
    m.box("head", -10, -9, 0, 1, -2, 2, BRASS)
    m.box("head", -10, -9, 3, 3, -2, 2, AMBER)
    # Short, heavy sage counterweight, held by a brass strap.
    for x in range(7, 12):
        r = 1 if x in (7, 11) else 2
        m.box("counterweight", x, x, -r - 1, r, -2, 2, MOSS if x == 11 else SAGE)
        m.box("counterweight", x, x, r, r, -2, 2, LEAF)
    m.box("strap", 9, 9, -3, 2, -2, 2, BRASS)
    m.box("strap", 9, 9, 2, 2, -2, 2, GOLD)
    return m


def platform(m):
    # Recess the iron plinth under a square enamel lip with clipped corners.
    for x in range(-16, 16):
        cut = max(0, int(abs(x + .5)) - 12)
        m.box("scale", x, x, 2, 2, -16 + cut, 15 - cut, MOSS)
        m.box("scale", x, x, 3, 3, -16 + cut, 15 - cut, SAGE)
        if -15 <= x < 15:
            m.box("scale", x, x, 0, 1, -14 + cut, 13 - cut, IRON)
    for x in (-12, 12):
        for z in (-12, 12):
            m.box("scale", x - 1, x, 3, 3, z - 1, z, BRASS)
    for x in (-8, 8):
        for z in (-8, 8):
            stack(m, "legs", x, z, 4, [(1, 3.6, BARK), (2, 3.3, RUST), (1, 2.8, BRASS),
                                       (3, 2.5, MOSS), (1, 3, SAGE)])
    # J-hook tucked under the front lip, with an open throat above the bend.
    m.clear_box(8, 12, 2, 3, -16, -16)
    m.clear_box(8, 12, 2, 2, -15, -15)
    m.box("hook", 6, 7, 0, 3, -16, -15, BRASS)
    m.box("hook", 8, 11, 0, 0, -16, -15, BRASS)
    m.box("hook", 11, 11, 1, 1, -16, -15, GOLD)
    m.box("hook", 6, 7, 3, 3, -16, -15, BRONZE)


def vessel(m):
    # Rolled bottom seam, rounded cream belly and a wide band of marmalade.
    stack(m, "tank", 0, 1, 9, [(1, 10, BRONZE), (1, 12, BISCUIT), (1, 13.1, CREAM),
                               (1, 14, MOSS), (2, 14.5, SAGE), (4, 13.9, CREAM),
                               (1, 14.1, PEEL), (3, 14.1, ORANGE), (1, 14.1, JAM),
                               (6, 13.9, CREAM), (1, 14.4, MOSS), (2, 14.5, SAGE),
                               (1, 14.1, LEAF)])
    # Brass rivets pressed into the two hoops.
    for sx in (-1, 1):
        for sz in (-1, 1):
            for u, v in ((3, 14), (8, 12), (12, 8), (14, 3)):
                for y in (13, 31):
                    m.box("rivets", sx*u - 1, sx*u, y, y, 1 + sz*v - 1, 1 + sz*v, BRASS)
    # Uneven runs of wax below the band, with a glint caught on each shoulder.
    for x, z, length in ((9, -10, 2), (10, -9, 1), (-12, -8, 1), (-13, -6, 3),
                         (6, 13, 1), (7, 12, 2)):
        m.box("wax", x, x, 19 - length, 19, z, z, ORANGE)
        m.put("wax", x, 19 - length, z, PEEL)
        m.put("wax", x, 22, z, AMBER)
    # Domed lid and capped filler neck offset to +X.
    stack(m, "lid", 0, 1, 33, [(1, 13.5, BISCUIT), (1, 12.8, CREAM), (1, 11.4, CREAM),
                              (1, 9.5, MILK), (1, 6, MILK)])
    for x in (-6, 0):
        m.box("handle", x, x + 1, 38, 39, 0, 1, BRONZE)
    m.box("handle", -6, 1, 40, 40, 0, 1, BRASS)
    stack(m, "filler", 11, 0, 34, [(1, 4.1, BRONZE), (1, 3.9, BRASS), (2, 2.9, MOSS),
                                   (1, 3.7, PEEL), (1, 3.7, ORANGE), (1, 3.1, JAM)])
    m.box("filler", 9, 12, 41, 41, -1, 0, BRASS)


def scale_dial(m):
    x, y, z = DIAL
    # Leave the entire ten-voxel enamel face clear for the game's needle.
    disc(m, "dial", x, y, 8, z + 3, z + 5, MOSS)
    disc(m, "dial", x, y, 7.75, z + 1, z + 2, BRONZE)
    disc(m, "dial", x, y, 7.3, z, z, BRASS)
    disc(m, "dial", x, y, 5, z, z, MILK)
    for u in range(-7, 7):
        for v in range(-7, 7):
            if 5 < hypot(u + .5, v + .5) <= 6.5:
                m.put("bezel", x + u, y + v, z - 1, GOLD if v >= 3 else BRASS)
    for u in (-5, 4):
        for v in (-5, 4):
            m.put("bezel", x + u, y + v, z - 1, BRONZE)


def barrel_tank() -> Model:
    m = Model("barrel_tank")
    platform(m)
    vessel(m)
    scale_dial(m)
    return m


def barrel_weight() -> Model:
    m = Model("barrel_weight")
    stack(m, "bell", 0, 0, 0, [(1, 3.1, BRONZE), (1, 3.1, BRASS), (1, 2.85, BRASS),
                               (1, 2.5, BRASS), (1, 2, BRASS)])
    m.box("stamp", -1, 0, 2, 3, -3, -3, GOLD)
    for x in (-2, 1):
        m.box("ring", x, x, 5, 6, -1, 0, BRONZE)
    m.box("ring", -2, 1, 7, 7, -1, 0, GOLD)
    return m


def preview_sheet(models):
    from PIL import Image, ImageDraw, ImageFont

    views = (("Barrel pump", 6, 6, 660, 760, -28, 21),
             ("Nodding beam", 672, 6, 590, 280, -20, 16),
             ("Wax tank", 1268, 6, 700, 760, 23, 16),
             ("Test weight", 672, 356, 590, 410, 27, 17))
    sheet = Image.new("RGB", (1974, 836), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=32)
    for model, (title, left, top, width, height, yaw, tilt) in zip(models, views):
        sheet.paste(preview(model, width, height, yaw, tilt), (left, top))
        draw.text((left + 18, top + height + 14), title, fill=BARK, font=font)
    sheet.save(Path(__file__).parent / "sheets" / "barrel.png")


if __name__ == "__main__":
    models = (barrel_pump(), barrel_beam(), barrel_tank(), barrel_weight())
    out, explicit, rest = bm.parse_out_arg(None, OUT, ("--preview",))
    for model in models:
        if bm.skip_contracted(model.name, out, explicit):
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, model.size(), "voxels,", tuple(n / 20 for n in model.size()), "m")
    print("Blank dial face centre", tuple(n / 20 for n in DIAL), "m")
    if "--preview" in rest:
        preview_sheet(models)
