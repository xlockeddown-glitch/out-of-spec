"""Rebuild the river fittings (slice 389) with python tools/voxgen/build_river_pipes.py.

Add --preview for the sheet. One voxel is 0.05 m. Local anchors in metres, Y up:
    Flow counter window (0, 0.85, -0.25), facing -Z. The inset pane is flat.
    Scale dial face (0.55, 1.70, 0.50), facing -Z.
    Tank inside radius 0.60, floor y = 0.30, rim y = 1.20.
    Outfall mouth (0.20, 1.00, 0), facing down. Basin water y = 0.075.
    Filling arm mouth (0, 1.35, -2.40), facing down.
"""
import sys
from math import atan2, hypot, pi
from pathlib import Path

from build_marmalade import (BISCUIT, BRASS, BRONZE, CEDAR, CREAM, DEEP, GOLD, HIDE,
                             HONEY, INK, IRON, LEAF, MILK, MINT, MOSS, OAK, ORANGE,
                             PEEL, PINE, RUST, SAGE, SILVER, SKY, TIN)
from build_maybe import disc, preview, stack
from build_models import OUT, parse_out_arg, skip_contracted
from build_river_pump import compact_glb
from voxlib import Model


def socket(m, edge, step):
    # Same three turned rings and dark bore as the pump house outlets.
    for i, c in enumerate((GOLD, BRASS, BRONZE)):
        x = edge + i*step
        m.disc_x("socket", x, x, 5, 0, 4, c)
        m.disc_x("socket", x, x, 5, 0, 2.2, INK)


def enamel(m, x0, x1):
    m.disc_x("pipe", x0, x1, 5, 0, 3, CREAM)
    m.box("pipe", x0, x1, 7, 7, -2, 1, MILK)
    m.box("pipe", x0, x1, 2, 2, -2, 1, BISCUIT)


def elbow(m, cx, cy, reach, sx, sy, arm=False):
    # A quarter torus, measured from the corner of the two tangent planes.
    # On the filling arm the bend runs in ZY instead of XY.
    radius = 2 if arm else 3
    for i in range(reach + radius):
        for j in range(reach + radius):
            d = hypot(i + .5, j + .5) - reach
            for k in range(-radius, radius):
                if hypot(d, k + .5) > radius:
                    continue
                x = cx + sx*i - int(sx < 0)
                y = cy + sy*j - int(sy < 0)
                c = MILK if sy*d > radius - 1 and j >= i else CREAM
                m.put("pipe", k if arm else x, y, x if arm else k, c)


def river_pipe() -> Model:
    m = Model("river_pipe")
    for x in (-11, 11):
        m.box("saddles", x - 3, x + 2, 0, 0, -5, 4, RUST)
        m.box("saddles", x - 3, x + 2, 1, 1, -5, 4, HIDE)
        m.box("saddles", x - 2, x + 1, 2, 3, -4, 3, CEDAR)
        for z in (-4, 3):
            m.box("saddles", x - 2, x + 1, 3, 3, z, z, HONEY)
            m.box("saddles", x - 1, x, 2, 2, z, z, BRASS)
            lip = 4 if z > 0 else -5
            m.box("saddles", x - 1, x, 1, 1, lip, lip, HONEY)
    enamel(m, -17, 16)
    m.disc_x("band", -2, 1, 5, 0, 3, ORANGE)
    socket(m, -20, 1)
    socket(m, 19, -1)
    return m


def river_pipe_dive() -> Model:
    m = Model("river_pipe_dive")
    stack(m, "stone", 4, 0, 0, [(1, 6, TIN), (1, 5.8, SILVER)])
    for x, z in ((4, -5), (3, 4), (8, 0), (9, 0), (-2, -1), (-1, -1)):
        m.put("stone", x, 1, z, TIN)
    m.disc_y("seat", 4, 0, 4, 2, BRONZE)
    m.disc_y("pipe", 4, 0, 3, 0, CREAM)
    enamel(m, -7, -1)
    m.disc_x("band", -4, -3, 5, 0, 3, ORANGE)
    elbow(m, 0, 1, 4, 1, 1)
    socket(m, -10, 1)
    return m


def counter(m):
    # Step the case back above the chin. Keep the entire 8 x 4 pane on
    # one plane so the digits can sit flush, clear of the rolled visor.
    for y in range(12, 22):
        front = -5 + (y - 15)//4
        cut = max(0, abs(y - 16.5) - 2.5)
        w = 7 - int(cut)
        m.box("counter", -w, w - 1, y, y, front, front + 7, MOSS)
        m.box("counter", -w, w - 1, y, y, front, front + 4, SAGE)
        if 14 <= y <= 19:
            m.box("counter", -5, 4, y, y, front, front, PINE)
    m.box("window", -4, 3, 15, 18, -5, -5, CREAM)
    for x in (-6, 5):
        for y in (14, 19):
            m.put("counter", x, y, -5 + (y - 15)//4, GOLD)
    for x in range(-8, 8):
        cut = max(0, int(abs(x + .5)) - 5)
        m.box("hood", x, x, 21 - cut, 21, -6 + cut, 3 - cut, SAGE)
        if cut < 2:
            m.box("hood", x, x, 22, 22, -5 + cut, 2 - cut, LEAF)


def river_flow_meter() -> Model:
    m = Model("river_flow_meter")
    for x in range(-6, 6):
        cut = int(abs(x + .5) > 5)
        m.box("plinth", x, x, 0, 0, -5 + cut, 4 - cut, INK)
        m.box("plinth", x, x, 1, 1, -5 + cut, 4 - cut, MOSS)
    enamel(m, -7, 6)
    socket(m, -10, 1)
    socket(m, 9, -1)
    stack(m, "meter", 0, 0, 2, [(1, 5, BRONZE), (2, 5.5, BRASS), (3, 5.8, BRASS),
                                (1, 5.6, GOLD), (1, 5, BRASS), (1, 4.5, BRONZE),
                                (2, 3.2, IRON)])
    # A miniature of the blue water drop on the pump house gable.
    disc(m, "crest", 0, 6, 3.6, -6, -5, BRONZE)
    disc(m, "crest", 0, 6, 3.2, -7, -7, DEEP)
    for y, w in enumerate((1, 2, 2, 1, 1), 4):
        m.box("crest", -w, w - 1, y, y, -7, -7, SKY)
    m.put("crest", 1, 5, -7, MINT)
    counter(m)
    return m


def platform(m):
    for x in range(-18, 18):
        cut = max(0, int(abs(x + .5)) - 14)
        for z in range(-18 + cut, 18 - cut):
            m.put("scale", x, 0, z, INK)
            m.put("scale", x, 1, z, IRON)
            board, u = divmod(z + 16, 5)
            c = (HONEY, HIDE, CEDAR)[board % 3] if u else OAK
            if max(abs(x + .5), abs(z + .5)) > 16 or abs(x + .5) + abs(z + .5) > 29:
                c = IRON
            m.put("scale", x, 2, z, c)
    for x in (-15, 14):
        for z in (-15, 14):
            m.put("scale", x, 2, z, GOLD)
    for x in (-12, 11):
        m.box("scale", x - 1, x + 1, 1, 2, -18, -18, BRONZE)
        m.put("scale", x, 1, -18, GOLD)


def tank(m):
    stack(m, "bottom", 0, 0, 3, [(1, 13.5, OAK), (1, 14, BISCUIT), (1, 14, CREAM)])
    for x in range(-14, 14):
        for z in range(-14, 14):
            u, v = x + .5, z + .5
            r = hypot(u, v)
            if not 12 < r <= 14:
                continue
            # Radial joints keep the edges of each stave aligned over the lip.
            angle = atan2(v, u) * 8/pi + .5
            seam = abs(angle - round(angle)) < .09
            c = BISCUIT if seam else MILK if int(angle + 16) % 3 == 0 else CREAM
            m.box("staves", x, x, 6, 22, z, z, c)
            m.put("staves", x, 23, z, CREAM if seam else MILK)
    for y in (6, 18):
        for i, c in enumerate((BRONZE, BRASS, GOLD)):
            m.disc_y("hoops", 0, 0, 14.45, y + i, c, hollow=13)
        for x in (-8, 7):
            m.box("hoops", x, x, y, y + 2, -13, -13, BRONZE)
            m.put("hoops", x, y + 1, -13, GOLD)


def scale_dial(m):
    # Keep the post to one side so the filling arm clears the dial when
    # its mouth is centred over the tank.
    stack(m, "post", 11, 13, 3, [(1, 4, IRON), (2, 3.5, BRASS), (20, 2.4, MOSS),
                                 (1, 3, BRONZE), (1, 3, BRASS), (5, 2.5, SAGE)])
    m.box("post", 10, 11, 6, 25, 11, 11, SAGE)
    for r, z0, z1, c in ((6, 17, 17, MOSS), (7, 16, 16, SAGE), (8, 13, 15, SAGE),
                         (8.3, 12, 12, BRONZE), (8, 11, 11, BRASS),
                         (7.4, 10, 10, GOLD), (6, 10, 10, MILK)):
        disc(m, "dial", 11, 34, r, z0, z1, c)
    for x in (6, 15):
        for y in (29, 38):
            m.put("bezel", x, y, 10, BRONZE)
    # Knurled zero adjuster above the case.
    stack(m, "adjuster", 11, 14, 42, [(1, 2, BRONZE), (1, 2.6, PEEL),
                                       (1, 2.3, ORANGE)])


def drain(m):
    disc(m, "tap", 0, 10, 3.3, -15, -14, BRONZE)
    disc(m, "tap", 0, 10, 2.6, -16, -15, BRASS)
    disc(m, "tap", 0, 10, 1.6, -19, -16, BRASS)
    stack(m, "tap", 0, -19, 6, [(1, 2, BRONZE), (1, 2.3, GOLD), (4, 1.6, BRASS),
                                (2, 1.4, BRONZE)])
    m.box("tap", -4, 3, 14, 14, -20, -19, PEEL)
    m.box("tap", -3, 2, 15, 15, -20, -19, ORANGE)
    m.box("tap", -1, 0, 15, 15, -20, -19, GOLD)


def river_weigh_tank() -> Model:
    m = Model("river_weigh_tank")
    platform(m)
    tank(m)
    scale_dial(m)
    drain(m)
    return m


def basin(m):
    # The stream falls between two bars. Set the water halfway up the
    # ironwork to keep its surface clear of the top faces of the grate.
    for x in range(-8, 16):
        for z in range(-14, 14):
            u, v = abs(x - 3.5), abs(z + .5)
            edge = min(12 - u, 14 - v, (21 - u - v)*.75)
            if edge < 0:
                continue
            if edge < 3:
                joint = (x + 6) % 7 == 0 if v > 11 else (z + 3) % 6 == 0
                m.box("stone", x, x, 0, 1, z, z, IRON if joint else TIN)
                m.box("stone", x, x, 2, 3, z, z, TIN if joint else SILVER)
            elif edge < 4 or x % 3 == 2:
                m.put("grate", x, 1, z, IRON)
            if edge >= 3 and z in (-6, 5):
                m.put("grate", x, 0, z, INK)
    for x in (-4, 11):
        for z in (-9, 8):
            m.put("grate", x, 1, z, BRASS)
    # A few sprigs growing in the damp joints of the coping stones.
    for x, z in ((12, -12), (1, 12), (-6, 8)):
        m.box("moss", x - 1, x, 3, 3, z, z + 1, MOSS)
        m.box("moss", x, x, 4, 5, z, z, SAGE)
        m.box("moss", x - 1, x - 1, 4, 4, z, z + 1, LEAF)
    stack(m, "stone", -8, 0, 0, [(1, 6, TIN), (2, 5.6, SILVER)])
    m.disc_y("seat", -8, 0, 4, 3, BRONZE)


def river_outfall() -> Model:
    m = Model("river_outfall")
    basin(m)
    socket(m, -16, 1)
    enamel(m, -13, -13)
    elbow(m, -12, 9, 4, 1, -1)
    stack(m, "pipe", -8, 0, 9, [(2, 3, CREAM), (1, 3.7, BRONZE), (1, 3.7, BRASS),
                                (6, 3, CREAM), (2, 3, ORANGE), (2, 3, CREAM)])
    elbow(m, -2, 23, 6, -1, 1)
    elbow(m, -2, 23, 6, 1, 1)
    stack(m, "lip", 4, 0, 20, [(1, 4, BRASS), (1, 4, GOLD), (1, 3.8, BRONZE)])
    m.disc_y("lip", 4, 0, 2.2, 20, INK)
    return m


def valve(m):
    # A split clamp with a radius-three clearance right through the casting.
    for x in range(-3, 4):
        c = BRONZE if abs(x) == 3 else BRASS
        m.disc_x("clamp", x, x, 5, 0, 4.4, c)
        for y in range(2, 8):
            for z in range(-3, 3):
                if hypot(y - 4.5, z + .5) <= 3:
                    m.clear(x, y, z)
    stack(m, "valve", 0, 0, 8, [(2, 3.5, BRASS), (1, 3.5, GOLD), (5, 3, BRONZE),
                                 (1, 3.2, BRASS)])
    m.disc_x("stem", 2, 5, 15, 0, 1.6, BRASS)
    # A thick painted wheel, with an open space between the four spokes.
    for y in range(9, 21):
        for z in range(-6, 6):
            u, v = abs(y - 14.5), abs(z + .5)
            r = hypot(u, v)
            if r <= 6 and (r > 4.5 or min(u, v) < 1):
                m.box("wheel", 5, 6, y, y, z, z, MOSS)
                m.put("wheel", 6, y, z, LEAF if y >= 18 else SAGE)
    m.disc_x("stem", 6, 6, 15, 0, 2, BRONZE)
    m.disc_x("stem", 7, 7, 15, 0, 1.4, GOLD)


def river_spout() -> Model:
    m = Model("river_spout")
    valve(m)
    stack(m, "pipe", 0, 0, 17, [(9, 2, CREAM)])
    elbow(m, -6, 26, 6, 1, 1, arm=True)
    disc(m, "pipe", 0, 32, 2, -45, -7, CREAM)
    m.box("pipe", -1, 0, 33, 33, -45, -7, MILK)
    elbow(m, -45, 29, 3, -1, 1, arm=True)
    stack(m, "lip", 0, -48, 27, [(1, 3, BRASS), (1, 2.8, GOLD), (1, 2.5, BRONZE)])
    m.disc_y("lip", 0, -48, 1.6, 27, INK)
    for z in (-41, -12):
        disc(m, "bands", 0, 32, 2, z, z + 2, ORANGE)
    # A diagonal strut pinned between two bands, under the cantilever.
    for i in range(22):
        y = 17 + round(i*.58)
        m.box("brace", -1, 0, y, y + 2, -i, -i, MOSS)
        m.put("brace", 0, y + 2, -i, SAGE)
    stack(m, "brace", 0, 0, 17, [(1, 2.8, BRONZE), (2, 2.8, BRASS)])
    disc(m, "brace", 0, 32, 2.8, -22, -20, BRASS)
    for y, z in ((18, -2), (30, -21)):
        m.disc_x("brace", -2, 1, y, z, 1.5, BRONZE)
        m.disc_x("brace", 2, 2, y, z, 1, GOLD)
    return m


def preview_sheet(pipe, dive, meter, tank, outfall, spout):
    from PIL import Image

    # Show the return elbow turned through 180 degrees and the arm mounted
    # on a run. The six exported meshes remain independent.
    run = Model("run")
    for model, dx in ((dive, -60), (pipe, -30), (meter, 0), (pipe, 30), (outfall, 66)):
        for (x, y, z), value in model.voxels.items():
            if model is dive:
                x, z = -x - 1, -z - 1
            run.voxels[x + dx, y, z] = value
    fill = Model("fill")
    fill.voxels.update(pipe.voxels)
    fill.voxels.update(spout.voxels)
    for (x, y, z), value in tank.voxels.items():
        fill.voxels[x, y, z - 48] = value

    sheet = Image.new("RGB", (1660, 1450), "#FFF6E9")
    for model, x, y, w, h, yaw, tilt in (
            (pipe, 6, 6, 690, 388, -26, 21),
            (dive, 702, 6, 440, 388, 23, 18),
            (meter, 1148, 6, 506, 388, -24, 13),
            (tank, 6, 400, 550, 654, -26, 23),
            (outfall, 562, 400, 500, 654, -30, 26),
            (spout, 1068, 400, 586, 654, 65, 20),
            (run, 6, 1060, 1056, 384, 14, 24),
            (fill, 1068, 1060, 586, 384, 47, 24)):
        sheet.paste(preview(model, w, h, yaw, tilt), (x, y))
    sheet.save(Path(__file__).parent / "sheets" / "river_pipes.png")


if __name__ == "__main__":
    models = (river_pipe(), river_pipe_dive(), river_flow_meter(),
              river_weigh_tank(), river_outfall(), river_spout())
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
