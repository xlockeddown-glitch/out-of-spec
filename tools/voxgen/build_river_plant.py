"""Rebuild the clean water plant (slice 390) with python tools/voxgen/build_river_plant.py.

Add --preview for the contact sheet. One voxel is 0.05 m. Blank faces look down -Z.
    Filter dial (0, 1.30, -0.42) m, diameter 0.34 m.
    PLC screen (0, 1.35, -0.28) m, 0.60 x 0.36 m.
    Test current (0, 0.70, -0.28) m, 0.30 x 0.12 m.
    Tank level (0, 1.10, -0.82) m, 0.30 x 0.20 m.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

from build_marmalade import (AMBER, BISCUIT, BRASS, BRONZE, CREAM, DEEP, GOLD, INK,
                             IRON, LEAF, MILK, MINT, MOSS, ORANGE, PEEL, PINE, RED,
                             SAGE, SEA, SKY, TIN)
from build_maybe import disc, preview, stack
from build_models import OUT, parse_out_arg, skip_contracted
from build_river_pipes import enamel, socket
from build_river_pump import compact_glb
from voxlib import Model


def filter_stand(m):
    # The inlet is three cells behind the outlet centreline.
    for x in (-4, 4):
        for z in (-5, 5):
            stack(m, "stand", x, z, 0, [(1, 3, INK), (1, 2.8, MOSS),
                                        (4, 2, SAGE), (1, 2.3, BRONZE)])
            m.put("stand", x, 1, z + (2 if z > 0 else -3), GOLD)
    stack(m, "stand", 0, 0, 5, [(1, 6, PINE), (2, 7, MOSS), (1, 7.4, SAGE)])
    inlet = Model("inlet")
    enamel(inlet, -7, -2)
    socket(inlet, -10, 1)
    for (x, y, z), value in inlet.voxels.items():
        m.voxels[x, y, z + 3] = value
    enamel(m, -2, 6)
    socket(m, 9, -1)


def pressure_gauge(m):
    # Short saddle behind the gauge. The two copper lines leave opposite
    # sides of the case and turn back to the takeoffs on the pipe stubs.
    m.box("bracket", -2, 1, 19, 24, -8, -6, MOSS)
    m.box("bracket", -1, 0, 19, 19, -8, -8, BRASS)
    for side in (-1, 1):
        x = 6 if side > 0 else -7
        z = 0 if side > 0 else 3
        m.box("tubes", 3*side, x, 24, 24, -7, -7, BRASS)
        m.box("tubes", x, x, 8, 24, -7, -7, BRASS)
        m.box("tubes", x, x, 7, 7, -7, z, BRASS)
        for y in (8, 17, 23):
            m.box("tubes", x, x, y, y, -7, -6, BRONZE)
            m.put("tubes", x, y, -7, GOLD)
        m.box("tubes", x, x, 6, 8, z - 2, z, BRONZE)
    disc(m, "case", 0, 26, 5.4, -8, -6, BRONZE)
    disc(m, "dial", 0, 26, 5.35, -9, -9, BRASS)
    disc(m, "dial", 0, 26, 3.85, -9, -9, MILK)
    # The corner bolts and rim highlights also keep the merged quads
    # split at the edges of the dial for fit_readouts.
    for y in (21, 30):
        m.box("dial", -2, 1, y, y, -9, -9, GOLD)
    for x in (-5, 4):
        m.box("dial", x, x, 24, 27, -9, -9, GOLD)
    for x in (-4, 3):
        for y in (22, 29):
            m.put("dial", x, y, -9, BRONZE)


def river_plant_filter() -> Model:
    m = Model("river_plant_filter")
    filter_stand(m)
    stack(m, "cartridge", 0, 0, 8, [(1, 7.4, BRONZE), (1, 7.5, BRASS),
                                      (1, 7, BISCUIT), (2, 7, CREAM),
                                      (2, 7, ORANGE), (16, 7, CREAM)])
    for x in (-5, 4):
        for z in (-5, 4):
            m.box("ribs", x, x, 15, 30, z, z, MILK)
    # Split clamp, domed cover and a little orange bleed screw.
    stack(m, "lid", 0, 0, 31, [(1, 8, BRONZE), (1, 8, BRASS), (1, 7.6, MOSS),
                                (1, 6.5, SAGE), (1, 4.5, LEAF),
                                (1, 2.6, PEEL), (1, 2, ORANGE)])
    for x, z in ((-8, 0), (8, 0), (-5, -6), (5, -6), (-5, 6), (5, 6)):
        stack(m, "clamps", x, z, 30, [(1, 1.5, IRON), (3, 1.6, BRONZE), (1, 1.4, GOLD)])
    # The cover hinges back when the cartridge is changed.
    m.box("hinge", -2, 1, 29, 33, 6, 7, MOSS)
    m.disc_x("hinge", -3, 2, 32, 8, 1.4, BRONZE)
    m.box("hinge", -1, 0, 31, 32, 8, 8, BRASS)
    pressure_gauge(m)
    return m


def cabinet(m):
    # Folded edges around a recessed door, with a rolled rain lip above.
    for x in range(-11, 11):
        cut = max(0, int(abs(x + .5)) - 8)
        m.box("plinth", x, x, 0, 0, -5 + cut, 4 - cut, INK)
        m.box("plinth", x, x, 1, 1, -5 + cut, 4 - cut, IRON)
        m.box("roof", x, x, 32, 32, -5 + cut, 4 - cut, PINE)
        m.box("roof", x, x, 33, 33, -6 + cut, 4 - cut, SAGE)
    m.box("plinth", -9, 8, 2, 3, -4, 3, MOSS)
    m.box("cabinet", -10, 9, 4, 31, -4, 3, MOSS)
    m.box("cabinet", -9, 8, 5, 30, 4, 4, SAGE)
    m.box("door", -10, 9, 4, 31, -5, -5, PINE)
    m.box("door", -9, 8, 5, 31, -5, -5, SAGE)
    m.box("door", -9, 8, 5, 5, -5, -5, LEAF)
    for y in (7, 25):
        m.box("hinges", 9, 9, y, y + 3, -6, -4, BRONZE)
        m.box("hinges", 9, 9, y + 1, y + 2, -6, -4, BRASS)
    m.box("latch", -10, -10, 16, 20, -6, -5, IRON)
    m.box("latch", -10, -10, 17, 19, -6, -6, GOLD)
    for y in (8, 10, 12):
        for x in (-10, 9):
            m.box("louvres", x, x, y, y, -3, 1, PINE)
            m.box("louvres", x, x, y + 1, y + 1, -3, 1, SAGE)
    for x in (-8, 7):
        for y in (6, 29):
            m.put("cabinet", x, y, 4, BRASS)
    m.box("conduit", -11, -10, 1, 28, 3, 4, IRON)
    m.box("conduit", -10, -10, 2, 27, 4, 4, TIN)
    for y in (3, 15, 27):
        m.box("conduit", -11, -9, y, y + 1, 2, 4, BRONZE)
        m.box("conduit", -11, -10, y + 1, y + 1, 4, 4, BRASS)
    stack(m, "beacon", -6, 0, 34, [(1, 3, BRONZE), (1, 2.7, BRASS),
                                    (1, 2.5, AMBER), (1, 1.8, MILK)])


def river_plant_panel() -> Model:
    m = Model("river_plant_panel")
    cabinet(m)
    for x in range(-8, 8):
        cut = int(x in (-8, 7))
        m.box("screen", x, x, 22 + cut, 31 - cut, -6, -6, IRON)
        m.box("test", x, x, 6 + cut, 16 - cut, -6, -6, CREAM)
    m.box("screen", -6, 5, 23, 30, -6, -6, DEEP)
    for y in (22, 31):
        m.box("screen", -6, 5, y, y, -6, -6, INK)
    m.box("test", -4, 3, 12, 15, -6, -6, PINE)
    m.box("test", -3, 2, 13, 14, -6, -6, DEEP)
    for y in (12, 15):
        m.box("test", -3, 2, y, y, -6, -6, IRON)
    for x in (-7, 6):
        for y in (15, 24, 29):
            m.put("test" if y < 16 else "screen", x, y, -6, BRASS)
    for x, color, glint in ((-5, ORANGE, AMBER), (0, CREAM, MILK), (5, SKY, MINT)):
        disc(m, "buttons", x, 19.5, 2.2, -5, -5, PINE)
        disc(m, "buttons", x, 19.5, 1.6, -6, -6, color)
        m.box("buttons", x - 1, x, 20, 20, -6, -6, glint)
    for x, color in ((-4.5, INK), (4.5, RED)):
        disc(m, "test", x, 9.5, 2.3, -6, -6, color)
        disc(m, "test", x, 9.5, 1.1, -6, -6, TIN if color == INK else BRONZE)
        m.put("test", int(x - .5), 9, -6, INK)
    return m


def vessel(m):
    for x in (-11, 11):
        for z in (-11, 11):
            stack(m, "feet", x, z, 0, [(1, 4.2, INK), (1, 4, IRON),
                                       (2, 3.5, MOSS), (1, 3.5, SAGE)])
    # Closed, hollow shell. Roll the shoulders in under the stepped lid.
    m.disc_y("shell", 0, 0, 15.5, 4, PINE)
    for y in range(5, 36):
        color = SKY if 7 <= y <= 11 else SEA if y == 6 else CREAM
        m.disc_y("shell", 0, 0, 16, y, color, hollow=14.4)
    for y in (5, 12, 32):
        for i, color in enumerate((BRONZE, BRASS, GOLD)):
            m.disc_y("bands", 0, 0, 16.7, y + i, color, hollow=15)
        for x in (-10, 9):
            for z in (-15, 14):
                m.box("bands", x, x, y, y + 2, z, z, BRONZE)
                m.put("bands", x, y + 1, z, GOLD)
    for y, radius, hole, color in ((35, 17, 14, PINE), (36, 16.5, 13, MOSS),
                                   (37, 15, 10, SAGE), (38, 12.5, 7, SAGE),
                                   (39, 9, -1, LEAF)):
        m.disc_y("lid", 0, 0, radius, y, color, hollow=hole)
    # The pump house water drop on both sides of the clean tank.
    for side in (-1, 1):
        x = 16 if side > 0 else -17
        m.disc_x("crest", x, x, 23, 0, 6.6, BRASS)
        m.disc_x("crest", x, x, 23, 0, 5.6, DEEP)
        for i, w in enumerate((2, 3, 3, 3, 2, 2, 1, 1)):
            m.box("crest", x, x, 19 + i, 19 + i, -w, w - 1, SKY)
        m.box("crest", x, x, 20, 21, -2, -2, MINT)
    enamel(m, 14, 16)
    socket(m, 19, -1)


def lid_fittings(m):
    stack(m, "mast", 7, 4, 38, [(1, 3.5, BRONZE), (1, 3, BRASS), (3, 1.4, IRON),
                                (1, 2.6, SEA), (1, 3, SKY), (1, 2, MINT)])
    # Hinged dipstick cap with a contrasting thumb tab at the front.
    stack(m, "port", -6, -6, 38, [(2, 4, BRONZE), (1, 3.6, GOLD), (1, 3.2, INK),
                                   (1, 4, PEEL), (1, 3.4, ORANGE)])
    m.disc_x("hinge", -8, -5, 42, -2, 1.4, IRON)
    m.box("hinge", -7, -6, 41, 42, -3, -2, BRASS)
    m.box("port", -7, -6, 42, 42, -11, -9, GOLD)


def sight_strip(m):
    m.box("strip", -2, 1, 11, 32, -16, -16, DEEP)
    m.box("strip", -1, 0, 11, 32, -16, -16, SKY)
    m.box("strip", 0, 0, 11, 32, -16, -16, MINT)
    for y in range(12, 33, 2):
        m.box("strip", 1, 2 if y % 4 == 0 else 1, y, y, -16, -16, MILK)
    for y in (11, 32):
        m.box("strip", -3, 2, y, y, -17, -16, BRONZE)
        m.box("strip", -2, 1, y, y, -17, -17, GOLD)
    for x in range(-5, 5):
        cut = int(x in (-5, 4))
        m.box("level", x, x, 19 + cut, 24 - cut, -17, -17, PINE)
    m.box("level", -3, 2, 20, 23, -17, -17, DEEP)
    for x in (-5, 4):
        m.put("level", x, 22, -17, GOLD)


def tap(m):
    disc(m, "tap", 0, 6, 3.4, -17, -15, BRONZE)
    disc(m, "tap", 0, 6, 2.6, -18, -17, BRASS)
    disc(m, "tap", 0, 6, 1.6, -20, -18, BRASS)
    stack(m, "tap", 0, -19, 2, [(1, 2, BRONZE), (1, 2, GOLD), (4, 1.6, BRASS),
                                (1, 1.4, BRONZE)])
    m.disc_y("tap", 0, -19, 1.4, 2, INK)
    m.box("tap", -3, 2, 9, 9, -20, -19, PEEL)
    m.box("tap", -2, 1, 10, 10, -20, -19, ORANGE)
    m.box("tap", -1, 0, 10, 10, -20, -19, GOLD)


def river_plant_tank() -> Model:
    m = Model("river_plant_tank")
    vessel(m)
    lid_fittings(m)
    sight_strip(m)
    tap(m)
    return m


def fit_readouts(path):
    """Fit the flat faces and their bezels after integer-grid quad merging.

    The VOX file uses whole cells. Move the front plane and its shared
    colour boundaries together so the game can place overlays in metres.
    """
    depth = {"dial": -8.4, "screen": -5.6, "test": -5.6, "level": -16.4}
    data = bytearray(path.read_bytes())
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    for mesh in doc["meshes"]:
        part = mesh["name"]
        if part not in depth:
            continue
        for prim in mesh["primitives"]:
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            offset = doc["bufferViews"][acc["bufferView"]]["byteOffset"]
            p = np.frombuffer(data, "<f4", acc["count"]*3, 28 + length + offset).reshape(-1, 3)
            x, y, z = p.T
            front = z == np.floor(depth[part])
            z[front] = depth[part]
            if part == "dial":
                x[front & (abs(x) == 4) & (abs(y - 26) <= 2)] *= .85
                edge = front & (abs(y - 26) == 4) & (abs(x) <= 2)
                y[edge] = 26 + (y[edge] - 26)*.85
            elif part == "screen":
                y[front & (y == 23) & (abs(x) <= 6)] = 23.4
                y[front & (y == 31) & (abs(x) <= 6)] = 30.6
            elif part == "test":
                y[front & (y == 13) & (abs(x) <= 3)] = 12.8
                y[front & (y == 15) & (abs(x) <= 3)] = 15.2
            acc.update(min=p.min(0).tolist(), max=p.max(0).tolist())
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    size = len(data) - length + len(header)
    path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, size, len(header), b"JSON") +
                     header + data[20 + length:])
    positions = [a for a in doc["accessors"] if "min" in a]
    return tuple(round((max(a["max"][i] for a in positions) -
                        min(a["min"][i] for a in positions)) / 20, 3) for i in range(3))


def preview_sheet(cartridge, panel, tank):
    from PIL import Image

    sheet = Image.new("RGB", (1624, 1500), "#FFF6E9")
    for model, x, width, yaw, rear in ((cartridge, 6, 460, -28, 208), (panel, 472, 500, -23, 157),
                                 (tank, 978, 640, 31, 211)):
        for y, height, angle, tilt in ((6, 634, yaw, 18), (646, 430, 0, 0),
                                       (1082, 412, rear, 32)):
            sheet.paste(preview(model, width, height, angle, tilt), (x, y))
    sheet.save(Path(__file__).parent / "sheets" / "river_plant.png")


if __name__ == "__main__":
    models = (river_plant_filter(), river_plant_panel(), river_plant_tank())
    out, explicit, _ = parse_out_arg(None, OUT, ("--preview",))
    for model in models:
        if skip_contracted(model.name, out, explicit):
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        assert len(model.voxels) < 14000
        path = out / f"{model.name}.glb"
        model.write_glb(path)
        compact_glb(path)
        size = fit_readouts(path)
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, "x/y/z (m)", size, len(model.voxels), "voxels", path.stat().st_size, "bytes")
    print(__doc__.split("\n\n", 1)[1].strip())
    if "--preview" in sys.argv:
        preview_sheet(*models)
