"""Rebuild the river pump house (slice 389) with python tools/voxgen/build_river_pump.py.

Wheel centre in house coordinates = (-0.675, 0.900, -0.150) metres. Spin about X.
Add --preview for the contact sheet. One voxel is 0.05 m in the game.
"""
import json
import struct
import sys
from math import atan2, hypot, pi
from pathlib import Path

import numpy as np

from build_marmalade import (AMBER, BARK, BISCUIT, BRASS, BRONZE, CEDAR, CREAM, DEEP,
                             GOLD, HIDE, HONEY, INK, IRON, JAM, LEAF, MILK,
                             MINT, MOSS, OAK, ORANGE, PEEL, PINE, RED, RUST, SAGE,
                             SEA, SILVER, SKY, THREAD, TIN)
from build_maybe import disc, preview, stack
import build_models as bm
from build_models import OUT
from voxlib import Model

MOUNT = (-13.5, 18, -3)


def floor(m):
    # A course of river stones with a flush plank deck. Clip the four corners.
    for x in range(-37, 37):
        cut = max(0, int(abs(x + .5)) - 33)
        for z in range(-17 + cut, 29 - cut):
            joint = (x + 4) % 9 == 0 if z <= -15 or z >= 26 else z % 8 == 0
            m.put("stone", x, 0, z, IRON if joint else TIN)
            if abs(x + .5) >= 34 or z < -15 or z > 26:
                c = TIN if joint else SILVER
            else:
                board, u = divmod(z + 15, 6)
                c = (HONEY, HIDE, CEDAR)[board % 3] if u else OAK
                if (x + board * 11) % 29 == 0:
                    c = OAK
            m.put("deck", x, 1, z, c)


def porthole(m, side):
    # Recess the blue pane between two turned brass rims.
    for i, radius, color in ((0, 10, BARK), (1, 9.5, BRONZE), (2, 9, BRASS),
                             (2, 7.6, CREAM), (2, 6.4, DEEP)):
        x = side * (34 + i) - int(side < 0)
        m.disc_x("porthole", x, x, 20, 10, radius, color)
    x = 36 if side > 0 else -37
    for y in range(-9, 9):
        for z in range(-9, 9):
            r = hypot(y + .5, z + .5)
            if r < 5.6:
                glint = z - y in (-5, -4, 0)
                c = MINT if glint and y >= 1 else SKY if glint or y < -2 else SEA
                m.put("pane", x, 20 + y, 10 + z, c)
            elif 7 < r < 8.7 and min(abs(y + .5), abs(z + .5)) < 1:
                m.put("porthole", x + side, 20 + y, 10 + z, GOLD)
    x = side * 30 - int(side < 0)
    m.disc_x("porthole", x, x, 20, 10, 9, BRONZE)
    m.disc_x("porthole", x, x, 20, 10, 8, BISCUIT)
    m.disc_x("pane", x, x, 20, 10, 6.6, SEA)
    for i in range(-4, 2):
        m.box("pane", x, x, 21 + i, 22 + i, 8 + i, 8 + i, SKY)


def roofline(x):
    # Steeper near the ridge, easing into a little kick at the eaves.
    u = abs(x + .5)
    return 55 - round(min(u, 28)*.58 + max(0, u - 28)*.32) + int(u > 37)


def walls(m):
    # Keep the inside in shade so the cream casting stands out.
    for x in range(-34, 34):
        h = roofline(x)
        m.box("back", x, x, 2, h, 25, 27, PINE)
        m.box("back", x, x, 2, h, 27, 27, SAGE if x % 6 else MOSS)
        if x % 6 == 0:
            m.box("back", x, x, 3, h - 2, 25, 25, MOSS)
        if h >= 42:
            m.box("gable", x, x, 40, h - 2, -8, -6, MOSS if x % 5 else PINE)
    for y in (4, 33):
        m.box("rails", -34, 33, y, y + 2, 24, 28, OAK)
        m.box("rails", -34, 33, y + 2, y + 2, 28, 28, HONEY)
    for side in (-1, 1):
        x = side * 33
        for y in range(2, 36):
            u = (y - 2) % 6
            c = PINE if not u else MOSS if u == 1 else SAGE
            m.box("siding", x - 2, x + 1, y, y, -5, 25, c)
        for z in (-5, 25):
            m.box("posts", x - 3, x + 2, 2, 36, z - 3, z + 2, CEDAR)
            m.box("posts", x - 2, x + 1, 2, 36, z - 3, z + 2, HONEY)
            for y in (3, 31):
                m.box("shoes", x - 4, x + 3, y, y + 3, z - 4, z + 3, BRONZE)
                m.box("shoes", x - 4, x + 3, y + 3, y + 3, z - 4, z + 3, BRASS)
                m.box("shoes", x - 1, x, y + 1, y + 2, z - 5, z - 5, GOLD)
                outer = side * 37 - int(side < 0)
                m.box("shoes", outer, outer, y + 1, y + 2, z - 1, z, GOLD)
            m.box("posts", x + 1, x + 1, 10, 15, z - 3, z - 3, CEDAR)
            m.box("posts", x - 1, x - 1, 22, 26, z - 3, z - 3, CEDAR)
        # Arched knee braces under the front gable.
        for i in range(16):
            y = 26 + round((15*i)**.5 * .87)
            u = side * (31 - i) - int(side < 0)
            m.box("braces", u, u, y, roofline(u) - 2, -7, -4, OAK)
            m.box("braces", u, u, y, y + 2, -8, -6, HONEY)
        porthole(m, side)
    m.box("lintel", -24, 23, 38, 40, -9, -6, CEDAR)
    m.box("lintel", -24, 23, 38, 38, -10, -6, HONEY)


def roof(m):
    # Stagger the half-round clay shingles. Each lip stands proud of the row below.
    for x in range(-40, 40):
        h = roofline(x)
        row, run = divmod(int(abs(x + .5)), 8)
        for z in range(-12, 32):
            tile, u = divmod(z + 12 + 5*(row % 2), 11)
            end = min(u, 10 - u)
            if row == 4 and run >= 6 + end:
                continue
            m.box("roof", x, x, h - 3, h - 2, z, z, BARK)
            m.box("roof", x, x, h - 1, h, z, z, RUST)
            c = (HIDE, CEDAR, HONEY, HIDE, CEDAR, PEEL, HIDE)[(tile + 3*row + int(x > 0)) % 7]
            if run < 6 + end:
                m.put("roof", x, h, z, c if u else RUST)
                if run >= 4 and u:
                    m.put("roof", x, h + 1, z, c)
        for z in (-12, 30):
            m.box("trim", x, x, h - 4, h - 1, z, z + 1, CREAM)
            m.box("trim", x, x, h - 2, h - 2, z, z + 1, MILK)
            m.box("trim", x, x, h - 5, h - 5, z, z + 1, OAK)
    for z in range(-13, 32):
        strap = z in (-13, -3, 8, 19, 30)
        m.box("ridge", -3, 2, 54, 55, z, z, BRONZE if strap else RUST)
        m.box("ridge", -2, 1, 56, 56 + int(strap), z, z, BRASS if strap else HIDE)

    # Brass-trimmed mushroom vent on the far pitch.
    stack(m, "vent", 16, 16, 43, [(6, 5.5, RUST), (1, 5.2, BRONZE), (1, 5, BRASS),
                                   (5, 4, CREAM), (1, 4.5, BRASS), (3, 3.5, INK),
                                   (1, 6.3, BRONZE), (1, 6.2, ORANGE), (1, 5, JAM),
                                   (1, 3.7, AMBER)])
    for x in (12, 19):
        m.box("vent", x, x, 56, 59, 15, 16, BRASS)

    # A blue water drop set into the gable, under the ridge cap.
    disc(m, "crest", 0, 45, 7.2, -12, -8, OAK)
    disc(m, "crest", 0, 45, 6.6, -13, -13, BRASS)
    disc(m, "crest", 0, 45, 5.4, -14, -14, DEEP)
    for i, w in enumerate((2, 3, 3, 3, 2, 2, 1, 1)):
        m.box("crest", -w, w - 1, 41 + i, 41 + i, -15, -15, SKY)
    m.box("crest", 1, 1, 43, 44, -15, -15, MINT)


def lantern(m):
    # A warm work light tucked into the left knee brace.
    m.box("lamp", 25, 26, 30, 36, -7, -6, BRONZE)
    stack(m, "lamp", 26, -6, 19, [(1, 2, BRONZE), (1, 3.3, BRASS), (1, 3, AMBER),
                                  (5, 3.2, MILK), (1, 3, AMBER), (1, 4.3, BRONZE),
                                  (1, 4, BRASS), (1, 2.5, GOLD)])
    for x in (23, 28):
        m.box("lamp", x, x, 21, 27, -8, -8, BRASS)


def switch_box(m):
    # Looking at the -Z front, -X is on the viewer's right.
    x = -31
    for i in range(-6, 6):
        cut = max(0, int(abs(i + .5)) - 3)
        m.box("switch", x + i, x + i, 12 + cut, 29 - cut, -10, -7, BRONZE)
        m.box("switch", x + i, x + i, 13 + cut, 29 - cut, -12, -11, CREAM)
        if not cut:
            m.put("switch", x + i, 29, -12, MILK)
    for y, layers in ((25, ((3.7, IRON), (2.5, RUST), (3.2, RED), (2.6, RED))),
                      (17, ((3.5, BRASS), (2.8, INK), (2.3, IRON)))):
        for i, (radius, c) in enumerate(layers):
            disc(m, "controls", x, y, radius, -13 - i, -13 - i, c)
    m.put("controls", x + 1, 26, -16, THREAD)
    m.box("controls", x, x, 17, 18, -15, -15, MILK)
    for u in (x - 5, x + 4):
        for y in (15, 26):
            m.put("switch", u, y, -12, BRASS)
    m.box("conduit", x - 1, x, 7, 12, -9, -7, IRON)
    m.box("conduit", x - 1, x, 10, 11, -9, -7, BRASS)


def pipework(m):
    # Same height and flush sockets at both boundary planes. Stop either
    # pipe at its elbow, leaving x = -8..8 open across the front.
    for side in (-1, 1):
        for i in range(9 if side > 0 else 8, 40):
            x = side * i - int(side < 0)
            r, c = 3, IRON
            if i >= 37:
                r, c = 4, (BRONZE, BRASS, GOLD)[i - 37]
            elif i in (14, 15, 31, 32):
                r, c = 3.5, BRONZE if i % 2 else BRASS
            elif i in (18, 22):
                c = CREAM
            elif 18 < i < 22:
                c = ORANGE if side > 0 else SAGE
            m.disc_x("main", x, x, 5, -14, r, c)
            if i >= 37:
                m.disc_x("main", x, x, 5, -14, 2.2, INK)
        x = side * 9
        end = 9 if side > 0 else 4
        disc(m, "branch", x, 5, 3, -14, end, IRON)
        disc(m, "branch", x, 5, 3.7, -6, -6, BRONZE)
        disc(m, "branch", x, 5, 3.7, -5, -5, BRASS)
        stack(m, "branch", x, end, 3, [(5, 3, IRON), (1, 3.7, BRONZE), (1, 3.7, BRASS),
                                       (3, 3, CREAM), (1, 3.8, BRASS), (5, 3, ORANGE)])
    m.clear_box(-8, 8, 2, 7, -17, -11)


def pump(m):
    # Bedplate and two pairs of splayed feet.
    for x in range(-15, 15):
        cut = max(0, int(abs(x + .5)) - 12)
        m.box("bed", x, x, 2, 3, 7 + cut, 24 - cut, INK)
        m.box("bed", x, x, 4, 4, 7 + cut, 24 - cut, MOSS)
    for x in (-12, 12):
        for z in (11, 21):
            stack(m, "bed", x, z, 5, [(1, 2, BRONZE), (1, 1.5, GOLD)])
    for x in (-6, 6):
        m.box("feet", x - 3, x + 2, 5, 6, 8, 22, SAGE)
        m.box("feet", x - 2, x + 1, 7, 13, 8, 21, MOSS)

    # Finned motor, with a ceramic terminal block and an armoured cable.
    for z in range(13, 24):
        fin = z in (14, 16, 18, 20)
        disc(m, "motor", 0, 18, 11 if fin else 9, z, z, SAGE if fin else PINE)
    m.box("motor", -5, 4, 26, 30, 15, 21, SAGE)
    m.box("motor", -4, 3, 31, 31, 15, 21, LEAF)
    for x in (-3, 2):
        m.put("motor", x, 31, 16, GOLD)
    m.box("cable", -31, -10, 3, 4, 15, 16, INK)
    m.box("cable", -31, -30, 3, 4, -5, 15, INK)
    m.box("cable", -13, -12, 4, 13, 15, 16, INK)
    m.box("cable", -13, -9, 13, 14, 15, 16, INK)
    for x in (-24, -18):
        m.box("cable", x, x, 2, 5, 14, 17, BRONZE)

    # Volute winds out to the tangential discharge on +X. Roll the
    # enamel over the lip and leave a raised orange scroll on its cover.
    for x in range(-12, 12):
        for y in range(6, 30):
            u, v = x + .5, y - 17.5
            r = hypot(u, v)
            edge = 12 - 3 * ((atan2(v, u) / (2*pi)) % 1) - r
            if edge < 0:
                continue
            bevel = int(edge < 1) + int(edge < 2)
            m.box("casting", x, x, y, y, 3 + bevel, 12 - bevel, CREAM)
            m.box("casting", x, x, y, y, 6, 8, PEEL)
            m.put("casting", x, y, 3 + bevel, MILK if edge < 3.5 else ORANGE)
            if 3.5 <= edge < 5:
                m.put("casting", x, y, 2, JAM)
    for x, y in ((1, 27), (8, 22), (6, 13), (-1, 11), (-7, 15), (-6, 23)):
        disc(m, "bolts", x, y, 1.6, 3, 5, BRONZE)
        m.box("bolts", x - 1, x, y - 1, y, 2, 2, GOLD)

    # Right-angle drive on the nose. The shaft ends flush against the wheel hub.
    for z, radius, c in ((2, 5, RUST), (1, 4.7, BRASS), (0, 4, CREAM),
                         (-1, 3.5, MILK), (-2, 3, BRONZE)):
        disc(m, "bearing", 0, 18, radius, z, z, c)
    wx, wy, wz = MOUNT
    m.disc_x("bearing", -5, 1, wy, wz, 3.2, MOSS)
    m.disc_x("bearing", -6, -5, wy, wz, 3.5, BRASS)
    disc(m, "bearing", 0, 18, 3, -6, -3, CREAM)
    disc(m, "bearing", 0, 18, 2.3, -7, -7, BRONZE)
    disc(m, "bearing", 0, 18, 1.5, -8, -8, GOLD)
    m.disc_x("shaft", int(wx + 1.5), -7, wy, wz, 1.6, IRON)
    m.disc_x("shaft", -11, -10, wy, wz, 2, GOLD)


def river_pump_house() -> Model:
    m = Model("river_pump_house")
    floor(m)
    walls(m)
    roof(m)
    lantern(m)
    switch_box(m)
    pipework(m)
    pump(m)
    return m


def river_pump_wheel() -> Model:
    # Three layers across X, centred halfway through the middle layer.
    m = Model("river_pump_wheel", offset=(-.5, 0, 0))
    for y in range(-6, 6):
        for z in range(-6, 6):
            u, v = y + .5, z + .5
            r = hypot(u, v)
            angle = atan2(v, u)
            spoke = abs((angle + pi/5) % (2*pi/5) - pi/5) * r < .8
            if 4.45 < r <= 6.1:
                m.box("rim", -1, 1, y, y, z, z, ORANGE)
                m.put("rim", -1, y, z, GOLD if r > 5.4 else BRASS)
            elif r <= 4.45 and spoke:
                m.box("spokes", -1, 0, y, y, z, z, BRASS)
    m.disc_x("hub", -1, 1, 0, 0, 2.1, PEEL)
    m.disc_x("hub", -1, -1, 0, 0, 1.5, GOLD)
    return m


def rectangles(cells):
    """Join a plane of unit squares into rectangles, preserving its exact outline."""
    for u, v in sorted(cells):
        if (u, v) not in cells:
            continue
        end = v + 1
        while (u, end) in cells:
            end += 1
        row = u
        while all((row, j) in cells for j in range(v, end)):
            for j in range(v, end):
                cells.remove((row, j))
            row += 1
        yield u, v, row - u, end - v


def compact_glb(path):
    """Coalesce the house’s integer-grid quads within each voxlib part and material."""
    data = path.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    source = memoryview(data)[28 + length:]
    blob = bytearray()

    def view(index):
        return doc["bufferViews"][doc["accessors"][index]["bufferView"]]

    def replace(index, array):
        view(index).update(byteOffset=len(blob), byteLength=array.nbytes)
        doc["accessors"][index]["count"] = len(array)
        blob.extend(array.tobytes())

    basis = np.eye(3)
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            a = prim["attributes"]
            pos, normal = a["POSITION"], a["NORMAL"]
            count = doc["accessors"][pos]["count"]
            points = np.frombuffer(source, "<f4", count*3, view(pos)["byteOffset"]).reshape(-1, 4, 3)
            normals = np.frombuffer(source, "<f4", count*3, view(normal)["byteOffset"]).reshape(-1, 4, 3)
            # Cycle XYZ to put the normal axis first, preserving winding.
            planes = {}
            for (x, y, z), n in zip(points.min(1).astype(int).tolist(), normals[:, 0].tolist()):
                axis = next(i for i, value in enumerate(n) if value)
                d, u, v = ((x, y, z), (y, z, x), (z, x, y))[axis]
                planes.setdefault((axis, n[axis], d), set()).add((u, v))
            vertices, directions = [], []
            for (axis, sign, d), cells in planes.items():
                for u, v, w, h in rectangles(cells):
                    corners = [(d, u, v), (d, u + w, v), (d, u + w, v + h), (d, u, v + h)]
                    if sign < 0:
                        corners.reverse()
                    for p in corners:
                        vertices.append(p[-axis:] + p[:-axis])
                    directions.extend([basis[axis] * sign] * 4)
            indices = np.arange(0, len(vertices), 4)[:, None] + [0, 1, 2, 0, 2, 3]
            replace(pos, np.array(vertices, dtype="<f4"))
            replace(normal, np.array(directions, dtype="<f4"))
            replace(prim["indices"], indices.astype("<u4").ravel())

    doc["buffers"][0]["byteLength"] = len(blob)
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(header) + len(blob),
                                len(header), b"JSON") + header +
                     struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def preview_sheet(house, wheel):
    from PIL import Image

    # Mount only for the sheet. The two game meshes stay independent.
    assembled = Model("assembled")
    assembled.voxels.update(house.voxels)
    dx, dy, dz = MOUNT
    for (x, y, z), value in wheel.voxels.items():
        assembled.voxels[int(x + dx - .5), y + dy, z + dz] = value
    detail = Model("detail")
    parts = {"bed", "feet", "motor", "casting", "bolts", "bearing", "shaft", "rim", "spokes", "hub"}
    for (x, y, z), (part, c) in assembled.voxels.items():
        if part in parts or (part == "branch" and z >= -6):
            detail.put(part, x, y, z, c)
    sheet = Image.new("RGB", (1680, 1138), "#FFF6E9")
    for model, x, y, w, h, yaw, tilt in (
            (assembled, 6, 6, 962, 758, -33, 19),
            (house, 974, 6, 700, 576, 0, 4),
            (house, 974, 588, 700, 544, 132, 27),
            (wheel, 6, 770, 364, 362, -71, 9),
            (detail, 376, 770, 592, 362, -45, 24)):
        sheet.paste(preview(model, w, h, yaw, tilt), (x, y))
    sheet.save(Path(__file__).parent / "sheets" / "river_pump.png")


def main(argv=None):
    out, explicit_out, rest = bm.parse_out_arg(argv, OUT, ("--preview",))
    models = (river_pump_house(), river_pump_wheel())
    for model in models:
        if bm.skip_contracted(model.name, out, explicit_out):
            print(f"Skipped {model.name} (has model contract)")
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        path = out / f"{model.name}.glb"
        model.write_glb(path)
        if model.name == "river_pump_house":
            compact_glb(path)
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, "x/y/z (m)", tuple(n / 20 for n in model.size()), path.stat().st_size, "bytes")
    print("Wheel centre (m)", tuple(n / 20 for n in MOUNT))
    if "--preview" in rest:
        preview_sheet(*models)


if __name__ == "__main__":
    main()
