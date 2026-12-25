"""Rebuild The Maybe with python tools/voxgen/build_maybe.py.

Add --preview for the contact sheet (Pillow 10.1 or later).
"""
from math import atan2, cos, exp, hypot, pi, sin
from pathlib import Path

import build_models as bm
from build_models import OUT
from voxlib import Model

# Voxel sizes: 0.1 m for the shed, 0.05 m for machines, 0.025 m for handheld props.
INK, WALNUT, OAK, CEDAR, MAPLE = "#392835", "#63372C", "#8D4930", "#BA6236", "#DF8546"
PATINA, COPPER, BRASS, GOLD, SUN = "#764331", "#BF5934", "#D48A36", "#FFBC48", "#FFE18B"
TOAST, BISCUIT, CREAM, MILK = "#C78853", "#E8B67D", "#FFDBA1", "#FFF1CB"
PINE, MOSS, LEAF, LIME = "#49553C", "#778142", "#99A654", "#C6CE65"
SLATE, STEEL, SILVER = "#423849", "#736779", "#B4A5A1"
DEEP, SEA, JADE, MINT, WHITE = "#164351", "#197677", "#3BD4B1", "#93FAD1", "#FFFFEC"
BERRY, PEACH = "#DF405C", "#FF8D78"

# Machine enamel, timber and trim, shaded with the shed colors above.
IVORY, WOOD, HONEY, POLISHED = "#FFF0CE", "#935435", "#E4A761", "#E7AA47"
TEAL, BEAN, RED, IRON = "#369C98", "#508456", "#C34843", "#453443"
PLUM, MAUVE, ICE, SCARLET, WINE = "#833E70", "#B86691", "#C1F3F1", "#EC4646", "#642535"


def disc(m, part, cx, cy, r, z0, z1, color):
    """A round face, looking down -Z."""
    for x in range(int(cx - r) - 1, int(cx + r) + 1):
        for y in range(int(cy - r) - 1, int(cy + r) + 1):
            if hypot(x + .5 - cx, y + .5 - cy) <= r:
                m.box(part, x, x, y, y, z0, z1, color)


def stack(m, part, x, z, y, layers):
    for count, radius, color in layers:
        for _ in range(count):
            m.disc_y(part, x, z, radius, y, color)
            y += 1


def roof_height(x, z):
    # A high brow over the sign, with dips just above the windows.
    return round(38 - 11 * (x / 30)**2 - 9 * (z / 26)**2
                 + 6 * exp(-(x / 11)**2) * max(0, -z / 26)
                 - 4 * exp(-((abs(x) - 22) / 6)**2) + .8 * sin((z - x) / 8))


def shell(m):
    for x in range(-30, 30):
        for z in range(-23, 29):
            u, v = x + .5, z - 2.5
            r = hypot(u / 30, v / 26)
            if r > 1:
                continue
            h = roof_height(u, v)
            if hypot(u / 26, v / 22) <= 1:
                for a, b, c in ((0, 1, WALNUT), (2, 4, CEDAR), (5, 5, BISCUIT),
                                (6, h - 8, CREAM), (h - 7, h - 6, BISCUIT), (h - 5, h - 3, OAK)):
                    m.box("walls", x, x, a, b, z, z, c)
            m.put("roof", x, h - 2, z, PINE)
            m.put("roof", x, h - 1, z, MOSS)
            m.put("roof", x, h, z, LEAF if r > .93 else MOSS)
            # Lapped panels and a hand-sewn seam.
            if x == 7 and z < 1:
                m.put("roof", x, h, z, PINE)
            if 6 <= x <= 8 and z in (-17, -13, -9, -5):
                m.put("roof", x, h + 1, z, GOLD)
            for px, pz, cloth in ((15, -11, BISCUIT), (-18, -7, LEAF), (-8, 18, TOAST)):
                a, b = x - px, z - pz
                if abs(a) <= 4 and abs(b) <= 3 and abs(a) + abs(b) < 7:
                    stitch = (abs(a) == 4 and b % 3 == 1) or (abs(b) == 3 and a % 3 == 0)
                    m.put("roof", x, h + 1, z, GOLD if stitch else cloth)
            if 21 <= x <= 25 and -10 <= z <= -6:
                rivet = x in (21, 25) and z in (-10, -6)
                m.put("roof", x, h + 1, z, GOLD if rivet else STEEL)
    for x in (-13, 13):
        m.box("walls", x - 1, x + 1, 0, 25, -18, -14, OAK)
        m.line("walls", (x, 20, -18), (x * 1.45, 26, -14), CEDAR, 2)
        for y in (6, 21):
            m.put("walls", x, y, -19, BRASS)


def chimneys(m):
    # Tall enamel stack, riveted kettle and crooked elbow. Leave the throats dark.
    stack(m, "stacks", 1, 5, 36, [(3, 5.6, PATINA), (3, 5, COPPER), (1, 5, BRASS),
                                  (5, 4, CREAM), (1, 5, PATINA), (1, 5, BRASS)])
    stack(m, "stacks", 16, 1, 31, [(3, 3.5, COPPER), (1, 4, PATINA), (2, 4.5, STEEL),
                                   (2, 5, SLATE), (2, 4.5, STEEL), (1, 3, PATINA),
                                   (2, 2.6, COPPER), (1, 3.5, GOLD)])
    for i in range(10):
        a = i * pi / 5
        x, z = round(15.5 + 5*cos(a)), round(.5 + 5*sin(a))
        m.box("stacks", x, x, 37, 38, z, z, BRASS)
        m.put("stacks", round(.5 + 5*cos(a)), 40, round(4.5 + 5*sin(a)), GOLD)
    stack(m, "stacks", -14, 6, 32, [(4, 3.3, STEEL), (1, 4, BRASS)])
    for i in range(10):
        x = -14 - min(max(i - 2, 0), 5)
        band = i in (3, 8, 9)
        m.disc_y("stacks", x, 6, 3.5 if band else 2.7, 37 + i, BRASS if band else COPPER)
    for x, y, z, r in ((1, 49, 5, 3.5), (16, 44, 1, 2), (-19, 46, 6, 2)):
        m.disc_y("stacks", x, z, r, y, INK)


def entrance(m):
    # Round oak door with a flat sill.
    for x in range(-11, 11):
        for y in range(1, 22):
            d = hypot(x + .5, y - 10.5)
            if d <= 11.2:
                m.box("door", x, x, y, y, -21, -16, WALNUT)
                if d > 9.2:
                    m.put("door", x, y, -22, TOAST)
                else:
                    board = (CEDAR, MAPLE, CEDAR, COPPER, CEDAR)[(x + 9) // 4]
                    m.put("door", x, y, -21, board)
    for x, y in ((-6, 3), (-4, 15), (2, 5), (6, 8)):
        m.box("door", x, x, y, y + 1, -21, -21, COPPER if x < 0 else MAPLE)
    for x in (-10, 9):
        for y in (6, 10, 14):
            m.put("door", x, y, -23, GOLD)
    for y in (6, 13):
        m.box("door", 7, 9, y, y + 1, -23, -21, STEEL)
        m.put("door", 7, y, -24, SILVER)
    disc(m, "door", -6, 9, 1.6, -23, -22, BRASS)
    disc(m, "door", -6, 9, 1.1, -24, -24, GOLD)
    disc(m, "door", 0, 13, 4, -22, -22, WALNUT)
    disc(m, "door", 0, 13, 3.5, -23, -23, BRASS)
    disc(m, "door", .5, 13.5, 3, -23, -23, JADE)
    m.box("door", 0, 0, 11, 15, -23, -23, OAK)
    m.box("door", -2, 2, 13, 13, -23, -23, OAK)
    m.put("door", 1, 14, -23, WHITE)
    # The label goes on the blank face, centered at (0, 2.6, -2.4) m.
    for x in (-7, 7):
        m.box("sign", x, x, 29, 33, -23, -22, WALNUT)
        for y in (29, 31, 33):
            m.put("sign", x, y, -24, GOLD)
    for x in range(-10, 10):
        cut = int(abs(x + .5) > 9)
        m.box("sign", x, x, 22 + cut, 29 - cut, -23, -22, TOAST)
        m.box("sign", x, x, 23 + cut, 28 - cut, -24, -24, MILK)
        if cut:
            m.put("sign", x, 26, -24, BRASS)
    m.box("sill", -7, 6, 0, 0, -23, -18, BISCUIT)
    for cx, cz, width in ((1, -25.5, 5), (-1, -30.5, 4.4)):
        for x in range(-6, 7):
            for z in range(-33, -23):
                d = hypot((x + .5 - cx) / width, (z + .5 - cz) / 2.2)
                if d <= 1:
                    m.put("stones", x, 0, z, BISCUIT if d > .86 else CREAM)


def windows(m):
    for cx, cy, cz, side in ((18, 15, -14, -1), (-8, 14, 25, 1), (10, 14, 24, 1)):
        for u in range(-5, 6):
            for v in range(-5, 6):
                d = hypot(u, v)
                if d > 5.4:
                    continue
                z = cz + (round(u * .8) if side < 0 else 0)
                x, y = cx + u, cy + v
                m.box("windows", x, x, y, y, z, z - 5 * side, OAK)
                if d > 4.2:
                    m.put("windows", x, y, z + side, BRASS if u*v == 0 else CEDAR)
                elif u == 0 or v == 0:
                    m.put("windows", x, y, z + side, WALNUT)
                else:
                    c = SEA if v >= 3 else JADE if v > -2 else MINT
                    m.put("windows", x, y, z, WHITE if (u, v) == (2, 2) else c)
    # A caged porch light and a big bubbling sight glass.
    m.box("lamp", -14, -14, 20, 20, -21, -16, SLATE)
    stack(m, "lamp", -13.5, -20.5, 13, [(1, 1.5, PATINA), (4, 1.7, MINT),
                                        (1, 2.5, PATINA), (1, 1.5, BRASS)])
    m.box("lamp", -14, -14, 14, 17, -23, -22, OAK)
    m.box("tank", -27, -26, 3, 16, -9, -8, STEEL)
    for y in (3, 16):
        m.box("tank", -27, -18, y, y + 1, -10, -9, STEEL)
    stack(m, "tank", -26, -9, 5, [(1, 3, PATINA), (1, 3.6, BRASS), (6, 3.2, JADE),
                                  (1, 3.6, BRASS), (1, 3, SEA), (1, 2, PATINA)])
    m.box("tank", -25, -25, 9, 11, -12, -12, MINT)


def lean_to(m):
    for x in range(21, 37):
        y = 22 - (x - 21) // 4
        m.box("awning", x, x, y - 1, y, -12, 9, MOSS)
        m.box("awning", x, x, y - 2, y, -12, -12, LEAF)
        if x % 4 != 0:
            m.put("awning", x, y - 3, -12, LEAF)
    for z in (-10, 6):
        m.box("posts", 33, 34, 0, 18, z, z + 1, CEDAR)
        m.box("posts", 33, 34, 0, 2, z, z + 1, PATINA)
        m.box("posts", 22, 34, 16, 17, z, z + 1, OAK)
        m.put("posts", 33, 17, z - 1, GOLD)
    for x, z in ((25, -8), (29, 2), (-25, -17)):
        m.box("crates", x - 3, x + 3, 0, 5, z - 2, z + 2, TOAST)
        for y in (0, 5):
            m.box("crates", x - 3, x + 3, y, y, z - 3, z + 3, MAPLE)
            for dx in (-3, 3):
                m.put("crates", x + dx, y, z - 3, STEEL)
        stack(m, "jars", x + .5, z + .5, 6, [(3, 2, CREAM), (1, 1, PATINA), (1, 1.5, GOLD)])


def scrap(m):
    for cx, cy, z, r, teeth, color in ((23, 7, -18, 6.5, 8, GOLD),
                                       (16, 4, -22, 4.5, 7, COPPER),
                                       (27, 3, -23, 3.6, 6, SILVER)):
        for x in range(-7, 8):
            for y in range(-cy, 8):
                d = hypot(x, y) / r
                tip = cos(atan2(y, x) * teeth) > 0
                if .34 < d <= (1.05 if tip else .81):
                    m.box("gears", cx + x, cx + x, cy + y, cy + y, z, z + 2, PATINA)
                    m.put("gears", cx + x, cy + y, z, BRASS if d < .48 else color)
    for cx, cz, r, turns in ((31, -15, 2.5, 4), (10, -24, 1.5, 2)):
        for i in range(32 * turns):
            a = i * pi / 16
            x, z = round(cx + r*cos(a)), round(cz + r*sin(a))
            y = i // 8
            m.box("springs", x, x + 1, y, y + 1, z, z, STEEL if sin(a) > 0 else SILVER)
    for x, z in ((-19, -19), (29, -19), (-31, -10), (-28, 7), (7, 26), (24, 16)):
        for dx, dz, h, color in ((0, 0, 4, LEAF), (2, -1, 2, MOSS), (-2, 0, 3, MOSS), (0, -2, 1, LIME)):
            m.line("leaves", (x, 0, z), (x + dx, h, z + dz), color, 2)


def maybe_shed() -> Model:
    m = Model("maybe_shed")
    shell(m)
    chimneys(m)
    entrance(m)
    windows(m)
    lean_to(m)
    scrap(m)
    return m


def pipe(m):
    # The collar sits flush on the +Z wall. Sweep the elbow into the upright.
    disc(m, "pipe", -7, 12, 9, 10, 11, PATINA)
    disc(m, "pipe", -7, 12, 8.5, 9, 9, BRASS)
    for y in range(6, 21):
        for z in range(-7, 10):
            bend = hypot(21.5 - y, 8.5 - z) - 10
            for x in range(-13, -1):
                if hypot(x + 7.5, bend) <= 6:
                    m.put("pipe", x, y, z, CREAM)
    stack(m, "pipe", -7, -1, 21, [(1, 7, PATINA), (2, 7, BRASS), (1, 6.5, GOLD),
                                  (8, 6, CREAM), (1, 6.5, PATINA), (2, 7, COPPER),
                                  (1, 7.5, GOLD)])
    # Wide rolled lip with a dark throat.
    for y, r, color in ((36, 8, BRASS), (37, 8.5, BRASS), (38, 9, GOLD), (39, 9.5, GOLD),
                        (40, 10, BRASS), (41, 11, BRASS), (42, 11, GOLD), (43, 10.5, SUN)):
        m.disc_y("mouth", -7, -1, r, y, color, r - 2)
        m.disc_y("mouth", -7, -1, r - 2, y, OAK if y < 41 else COPPER, r - 3)
    m.disc_y("mouth", -7, -1, 6, 35, INK)
    for i in range(10):
        a = i * pi / 5
        m.put("pipe", round(-7.5 + 7 * cos(a)), 34, round(-1.5 + 7 * sin(a)), SUN)
    # Tiny sealed envelope on the pipe.
    m.box("mail", -11, -4, 25, 30, -7, -6, OAK)
    m.box("mail", -10, -5, 26, 29, -7, -7, MILK)
    for i in range(3):
        for x in (-10 + i, -5 - i):
            m.put("mail", x, 29 - i, -7, TOAST if i < 2 else BERRY)


def scale(m):
    stack(m, "scale", 8, -2, 0, [(1, 8.5, DEEP), (2, 9, SEA), (1, 8, JADE),
                                 (7, 7.5, SEA), (2, 6.5, SEA), (1, 5.5, DEEP),
                                 (2, 3.5, BRASS), (1, 5, PATINA)])
    # Ivory dial with a berry-red needle.
    disc(m, "dial", 8, 8, 7.7, -9, -6, PATINA)
    disc(m, "dial", 8, 8, 7.7, -11, -10, BRASS)
    disc(m, "dial", 8, 8, 7.5, -12, -12, GOLD)
    disc(m, "dial", 8, 8, 6.5, -12, -12, WALNUT)
    disc(m, "dial", 8, 8, 5.8, -12, -12, MILK)
    for x in (3, 12):
        for y in (6, 8, 10):
            m.put("dial", x, y, -12, COPPER if y == 6 else INK)
    for x in (5, 7, 8, 10):
        m.put("dial", x, 12, -12, INK)
    m.line("dial", (7, 7, -12), (5, 10, -12), BERRY)
    disc(m, "dial", 8, 8, 1, -12, -12, WALNUT)
    m.box("dial", 6, 9, 4, 4, -12, -12, TOAST)
    stack(m, "pan", 8, -2, 17, [(1, 6, COPPER), (1, 8, BRASS), (1, 9.5, GOLD)])
    # A shallow wooden parcel tray nestles in the pan.
    m.box("tray", 0, 17, 20, 20, -9, 5, OAK)
    for x in (0, 17):
        m.box("tray", x, x, 21, 22, -9, 5, MAPLE)
    for z in (-9, 5):
        m.box("tray", 0, 16, 21, 22, z, z, MAPLE)
        m.box("tray", 6, 10, 22, 22, z, z, OAK)
        for x in (0, 16):
            m.put("tray", x, 21, z, SUN)


def parcel(m):
    m.box("parcel", 1, 14, 21, 29, -7, 3, TOAST)
    m.box("parcel", 1, 14, 28, 28, -7, 3, CEDAR)
    m.box("parcel", 1, 14, 29, 29, -7, 3, "#E2A361")
    for z in (-7, 3):
        m.box("string", 7, 7, 21, 29, z, z, MILK)
    for x in (1, 14):
        m.box("string", x, x, 21, 29, -2, -2, MILK)
    m.box("string", 7, 7, 29, 29, -7, 3, MILK)
    m.box("string", 1, 14, 29, 29, -2, -2, MILK)
    for s in (-1, 1):
        m.box("string", 7, 7 + 3*s, 30, 30, -2, -2, CREAM)
        m.box("string", 7 + 3*s, 7 + 3*s, 31, 31, -2, -2, MILK)
        m.box("string", 7 + 2*s, 7 + 3*s, 32, 32, -2, -2, MILK)
        m.put("string", 7 + s, 31, -2, MILK)
        m.line("string", (7, 30, -2), (7 + 2*s, 30, -5), MILK)
    m.put("string", 7, 31, -2, GOLD)
    m.box("tag", 2, 5, 24, 27, -8, -8, CREAM)
    m.box("tag", 3, 4, 25, 26, -8, -8, BERRY)
    m.box("tag", 5, 7, 28, 28, -8, -8, MILK)


def maybe_chute() -> Model:
    m = Model("maybe_chute")
    pipe(m)
    scale(m)
    parcel(m)
    return m


def rail(m):
    for x in (-13, -5, 3, 11):
        m.box("ties", x, x + 2, 0, 0, -8, 9, OAK)
        for z in (-8, 9):
            m.put("ties", x + 1, 0, z, BRASS)
    for z in (-6, 6):
        m.box("rail", -14, 13, 1, 1, z, z + 1, SLATE)
        m.box("rail", -14, 13, 2, 2, z, z + 1, SILVER)
    m.box("cart", -4, 10, 4, 6, -5, 6, DEEP)
    for x in (-1, 7):
        for z in (-7, 5):
            disc(m, "rollers", x, 5.5, 2.7, z, z + 2, SLATE)
            disc(m, "rollers", x, 5.5, 1.7, z, z + 2, BRASS)
            disc(m, "rollers", x, 5.5, 1, z, z + 2, SUN)


def body(m):
    stack(m, "shell", 3, 2, 6, [(1, 6, SEA), (1, 7, JADE), (1, 7.5, SEA),
                                (1, 8, BISCUIT), (2, 8.5, CREAM), (4, 9, MILK),
                                (2, 9, PATINA), (3, 9, MILK), (1, 8.5, CREAM),
                                (1, 8, CREAM), (1, 7, CREAM), (1, 5.5, BISCUIT)])
    for y in (11, 13, 15):
        m.box("vents", 0, 5, y, y, 10, 11, SLATE)
    m.disc_x("ear", 11, 12, 16, 2, 3.2, COPPER)
    m.disc_x("ear", 13, 13, 16, 2, 2.3, GOLD)
    m.disc_x("ear", 13, 13, 16, 2, 1.1, PATINA)
    # One big goggle, looking at the loaded brush.
    disc(m, "eye", 3, 18, 6.2, -7, -4, PATINA)
    disc(m, "eye", 3, 18, 6, -8, -8, BRASS)
    disc(m, "eye", 3, 18, 5.8, -9, -9, GOLD)
    disc(m, "eye", 3, 18, 5.1, -9, -9, DEEP)
    disc(m, "eye", 3, 18, 4.6, -10, -10, JADE)
    disc(m, "eye", 3, 18.5, 4.2, -10, -10, SEA)
    disc(m, "eye", 2, 18.5, 3.4, -11, -10, "#212039")
    m.box("eye", 2, 3, 19, 20, -11, -11, WHITE)
    m.put("eye", 0, 17, -11, MINT)
    for x in (-3, 7):
        m.box("cheeks", x, x + 1, 11, 11, -6, -5, PEACH)
    m.box("smile", 2, 3, 9, 9, -7, -6, WALNUT)
    for x in (1, 4):
        m.put("smile", x, 10, -7, WALNUT)


def paint_pot(m):
    # Bucket hat with a folded wire bail.
    stack(m, "pot", 5, 2, 24, [(1, 6, PATINA), (1, 5, COPPER), (4, 5.5, SEA),
                              (1, 6, DEEP), (1, 6, BRASS)])
    m.disc_y("paint", 5, 2, 4.8, 31, JADE)
    m.box("paint", 5, 7, 31, 31, 3, 3, MINT)
    m.box("bail", 0, 9, 26, 26, 7, 7, STEEL)
    for x in (-1, 10):
        m.box("bail", x, x, 28, 28, 1, 3, GOLD)
        m.line("bail", (x, 28, 3), (x, 26, 7), STEEL)
    for x, length in ((1, 1), (2, 3), (3, 2), (4, 1), (5, 4), (6, 1)):
        z = -3 if x == 1 else -4
        m.box("paint", x, x, 31 - length, 31, z, z + 2, JADE)
    m.put("paint", 8, 28, -2, JADE)


def brush_arm(m):
    # Round shoulder and elbow caps, then a mitten around the handle.
    disc(m, "arm", -5, 14, 3.4, -2, 2, DEEP)
    disc(m, "arm", -5, 14, 2.6, -3, -3, GOLD)
    m.line("arm", (-6, 13, -1), (-12, 9, -2), COPPER, 3)
    disc(m, "arm", -11, 9, 3, -4, 0, PATINA)
    disc(m, "arm", -11, 9, 2.3, -5, -5, BRASS)
    disc(m, "arm", -11, 9, 1.3, -6, -6, GOLD)
    m.line("arm", (-12, 10, -3), (-10, 15, -9), STEEL, 3)
    m.box("handle", -10, -9, 10, 18, -10, -9, MAPLE)
    m.box("handle", -11, -10, 18, 20, -10, -9, MAPLE)
    disc(m, "mitt", -9, 15, 2.7, -11, -8, SEA)
    for y in (14, 16):
        m.box("mitt", -11, -9, y, y, -12, -12, JADE)
    m.box("mitt", -8, -7, 15, 16, -12, -12, MINT)
    m.box("brush", -13, -9, 20, 22, -11, -8, BRASS)
    m.box("brush", -13, -9, 22, 22, -11, -8, GOLD)
    for x, depth in enumerate((2, 4, 3, 2, 2, 6, 3), -14):
        m.box("brush", x, x, 23, 27, -11, -8, CREAM if x % 2 else BISCUIT)
        m.box("paint", x, x, 28 - depth, 27 + int(x in (-13, -12, -9)), -11, -8, BERRY)
    m.box("paint", -13, -12, 27, 27, -11, -11, PEACH)


def maybe_robot() -> Model:
    m = Model("maybe_robot")
    rail(m)
    body(m)
    paint_pot(m)
    brush_arm(m)
    # Three colors of spilled paint.
    for x, y, z, c in ((9, 20, -4, BERRY), (10, 19, -3, BERRY), (9, 18, -4, BERRY),
                       (9, 19, -4, BERRY), (10, 21, -2, BERRY), (11, 19, -1, BERRY),
                       (11, 11, -1, GOLD), (11, 10, 0, GOLD), (11, 12, 0, GOLD),
                       (11, 12, 2, GOLD), (12, 13, 1, GOLD), (11, 13, 0, GOLD)):
        m.put("paint", x, y, z, c)
    m.box("paint", 9, 10, 10, 11, -4, -3, GOLD)
    m.put("paint", 9, 12, -4, GOLD)
    m.put("paint", 11, 11, -2, GOLD)
    for x, c in ((-12, BERRY), (1, GOLD), (10, JADE)):
        m.box("paint", x, x + 2, 2, 2, -6, -5, c)
        m.put("paint", x + 1, 1, -6, c)
    return m


def stove(m):
    for x in (-9, 9):
        for z in (-4, 8):
            stack(m, "feet", x, z, 0, [(1, 2.8, IRON), (1, 2.6, POLISHED), (2, 2.2, DEEP)])

    # Round the corners and shoulders of the casting, keeping the rear flush.
    for y in range(3, 25):
        inset = max(0, 5 - y, y - 21)
        color = {3: DEEP, 4: SEA, 5: POLISHED, 20: SEA, 21: DEEP, 22: SEA}.get(y, TEAL)
        for x in range(-13 + inset, 13 - inset):
            for z in range(-7 + inset, 12):
                if hypot(max(0, abs(x + .5) - 8), max(0, abs(z - 2) - 4.5)) <= 5 - inset:
                    m.put("stove", x, y, z, color)
    for x in (-14, 13):
        for z in (-1, 2, 5):
            m.box("fins", x, x, 8, 17, z, z + 1, SEA)
            m.box("fins", x, x, 17, 18, z, z + 1, TEAL)
    stack(m, "flue", 6, 5, 24, [(1, 5.2, DEEP), (1, 5, BRASS), (1, 4.6, POLISHED),
                                (3, 3.6, POLISHED), (1, 4.8, BRASS), (1, 4.8, SUN)])
    m.disc_y("flue", 6, 5, 3.4, 31, PATINA)
    m.disc_y("flue", 6, 5, 2.9, 31, IRON)
    stack(m, "knob", -6, 5, 25, [(1, 3.8, DEEP), (1, 3.4, POLISHED), (2, 2.9, RED)])
    m.box("knob", -6, -6, 28, 28, 3, 4, IVORY)

    # A few glowing coals behind the bars.
    m.box("grille", -10, 10, 4, 10, -8, -5, DEEP)
    m.box("grille", -9, 9, 5, 9, -8, -8, IRON)
    for x in range(-8, 9, 2):
        m.box("coals", x, x, 5, 6 + (x // 2) % 3, -8, -8, RED)
        m.put("coals", x, 5, -8, HONEY)
    for x in range(-9, 10, 2):
        m.box("grille", x, x, 5, 9, -9, -9, POLISHED)
    for y in (4, 10):
        m.box("grille", -9, 9, y, y, -9, -8, BRASS)
        for x in (-9, 9):
            m.put("grille", x, y, -9, SUN)


def thermometer(m):
    # Tip the face up toward the camera. Five whole divisions, no minor ticks.
    for y in range(9, 27):
        z = -12 + (y >= 12) + (y >= 15) + (y >= 25)
        for x in range(-9, 9):
            r = hypot(x + .5, y - 17.5)
            if r > 8.9:
                continue
            m.box("dial", x, x, y, y, z + 1, -4, PATINA)
            color = POLISHED if r > 7.3 else IVORY
            m.put("dial", x, y, z, color)
            if r > 7.8 and y > 21:
                m.put("dial", x, y, z, SUN)
            if (4 <= abs(x + .5) <= 6 and y in (15, 16, 20, 21)
                    or x in (-1, 0) and y in (23, 24)):
                m.put("dial", x, y, z, IRON)
    for y, x in enumerate((-1, -2, -2, -3, -3), 17):
        m.box("needle", x, x + 1, y, y, -10, -10, RED)
    disc(m, "needle", 0, 17, 1.6, -11, -10, IRON)
    disc(m, "needle", 0, 17, 1.1, -11, -11, POLISHED)
    m.box("dial", -2, 1, 13, 13, -11, -11, HONEY)


def maybe_heater() -> Model:
    m = Model("maybe_heater")
    stove(m)
    thermometer(m)
    return m


def trestle(m):
    # Splayed timber cheeks on two runners with a flat rear crosspiece.
    m.box("stand", -11, 12, 1, 4, 8, 11, WOOD)
    m.box("stand", -11, 12, 4, 4, 8, 11, HONEY)
    m.box("stand", -9, 10, 1, 3, -6, -4, WOOD)
    for x in (-5, 6):
        m.put("stand", x, 2, -7, POLISHED)
    for x in (-9, 10):
        m.box("runners", x - 2, x + 2, 0, 2, -9, 11, WALNUT)
        m.box("runners", x - 2, x + 2, 2, 3, -9, 11, HONEY)
        for z in (-8, 9):
            m.box("straps", x - 2, x + 2, 1, 3, z, z + 1, SEA)
            m.put("straps", x, 3, z, SUN)
        for y in range(4, 15):
            span = 8 - (y - 3) // 2
            m.box("stand", x - 1, x + 1, y, y, 1 - span, 1 + span, WOOD)
            m.box("stand", x - 1, x + 1, y, y, 1 - span, 2 - span, HONEY)
        m.disc_x("stand", x - 1, x + 1, 14, 1.5, 3.8, WOOD)
        side = 1 if x > 0 else -1
        for d, r, color in ((1, 4.5, DEEP), (2, 3.6, TEAL), (3, 2, POLISHED)):
            u = x + d * side
            m.disc_x("pivot", u, u, 14, 1.5, r, color)


def barrel(m):
    # Project voxel centers onto the bore axis (0, 4, -3) and its cross section.
    for y in range(3, 30):
        for z in range(-12, 12):
            dy, dz = y - 13.5, z - 1
            t, v = .8 * dy - .6 * dz, .6 * dy + .8 * dz
            if not -8 <= t <= 12:
                continue
            for x in range(-9, 11):
                u = x - .5
                r = hypot(u, v)
                if t > 9:
                    radius, color = 7.9, SUN if t > 11 else POLISHED
                elif t > 7:
                    radius, color = 7, BRASS
                elif t < -6:
                    radius, color = 5.5, PATINA
                else:
                    radius, color = 6.3, POLISHED
                if r <= radius:
                    if r < 5 and t > 1:
                        if r >= 4.1:
                            m.put("bore", x, y, z, PATINA if t < 9 else BRASS)
                    else:
                        m.put("barrel", x, y, z, IRON if r < 5 else color)
                # Dark gasket on either side of a split brass band.
                if abs(t) <= 3.5 and 6 <= r <= 7.1:
                    m.put("gasket", x, y, z, DEEP)
                if abs(t) <= 2.4 and 6.3 <= r <= 9 and (v > 0 or abs(u) > 1):
                    m.put("clamp", x, y, z, SUN if abs(t) > 1.5 else POLISHED)
    for x in (-3, 2):
        m.box("clamp", x, x + 2, 7, 11, -8, -4, POLISHED)
        m.box("clamp", x, x + 2, 11, 11, -8, -5, SUN)
    m.box("bolt", -5, 6, 9, 9, -7, -7, IRON)
    m.disc_x("bolt", 5, 6, 9.5, -6.5, 2.5, IRON)
    m.disc_x("bolt", 7, 7, 9.5, -6.5, 1.7, SILVER)
    m.disc_x("bolt", -5, -4, 9.5, -6.5, 1.7, STEEL)
    disc(m, "sight", 9.5, 19.5, 2.7, -8, -3, DEEP)
    disc(m, "sight", 9.5, 19.5, 2.7, -9, -9, IRON)
    disc(m, "emit_aim", 9.5, 19.5, 1.6, -10, -10, RED)
    m.put("emit_aim", 10, 20, -10, PEACH)


def hopper(m):
    # Feed pipe and flared enamel bowl carried to one side of the muzzle.
    m.line("feed", (-4, 13, 4), (-9, 18, 4), SEA, 4)
    stack(m, "hopper", -7, 5, 18, [(3, 3.4, TEAL), (1, 4, BRASS), (1, 4.5, SEA),
                                   (1, 5, TEAL), (1, 5.5, TEAL), (2, 6, TEAL),
                                   (1, 6.5, DEEP), (1, 6.8, POLISHED), (1, 6.8, SUN)])
    m.disc_y("hopper", -7, 5, 5.6, 29, WALNUT)
    for x, y, z, color in ((-10, 29, 2, BEAN), (-6, 29, 2, RED), (-4, 29, 5, HONEY),
                            (-11, 29, 5, RED), (-10, 29, 8, IVORY), (-6, 29, 8, BEAN),
                            (-8, 30, 5, BEAN)):
        m.box("beans", x - 1, x + 2, y, y + 1, z, z + 1, color)
        m.box("beans", x, x + 1, y, y + 1, z - 1, z - 1, color)
        m.put("beans", x, y + 1, z + 1, LIME if color == BEAN else CREAM)


def maybe_cannon() -> Model:
    m = Model("maybe_cannon")
    trestle(m)
    barrel(m)
    hopper(m)
    return m


def door_frame(m):
    # Broad runners with a pair of knees bracing each upright.
    for x in (-12, 11):
        m.box("feet", x - 2, x + 2, 0, 1, -11, 11, WALNUT)
        m.box("feet", x - 1, x + 1, 0, 1, -12, -12, WOOD)
        m.box("feet", x - 2, x + 2, 2, 2, -10, 11, HONEY)
        for z in (-9, 8):
            m.box("feet", x - 2, x + 2, 1, 2, z, z + 1, SEA)
            m.put("feet", x, 3, z, POLISHED)
        for i in range(4):
            m.box("braces", x - 1, x + 1, 3 + i, 3 + i, -7 + i, 6 - i, WOOD)
            m.put("braces", x, 3 + i, -7 + i, HONEY)
        m.box("frame", x - 1, x + 1, 3, 28, -3, 2, WOOD)
        m.box("frame", x - 1, x + 1, 3, 28, -3, -3, HONEY)
        for y in (8, 25):
            m.box("straps", x - 1, x + 1, y, y + 1, -4, 3, SEA)
            m.put("straps", x, y + 1, -5, POLISHED)
    m.box("frame", -14, 13, 28, 30, -4, 3, WOOD)
    m.box("frame", -14, 13, 29, 30, -4, -4, HONEY)
    m.box("frame", -13, 12, 31, 31, -3, 2, HONEY)
    for x in (-12, 11):
        m.put("frame", x, 30, -5, BRASS)

    # Steel floor track and overhead rail with two hanging rollers.
    m.box("rail", -10, 9, 0, 0, -4, 3, WALNUT)
    m.box("rail", -10, 9, 1, 1, -4, 3, SLATE)
    m.box("rail", -10, 9, 2, 2, -3, 1, SILVER)
    m.box("rail", -12, 11, 27, 28, -5, -4, SLATE)
    m.box("rail", -12, 11, 28, 28, -5, -5, SILVER)
    for x in (-6, 6):
        m.box("rollers", x - 1, x, 24, 27, -6, -3, STEEL)
        disc(m, "rollers", x, 28, 1.9, -7, -6, IRON)
        disc(m, "rollers", x, 28, 1, -8, -8, POLISHED)
        m.box("rollers", x - 1, x, 25, 25, -6, -6, GOLD)


def maybe_door() -> Model:
    m = Model("maybe_door")
    door_frame(m)
    # Keep x = -10 open all the way from the sill to the top rail.
    m.box("panel", -9, 9, 3, 26, -2, 0, STEEL)
    m.box("panel", -9, 9, 4, 25, -2, -2, SILVER)
    for x in (-8, 8):
        for y in (5, 24):
            m.put("panel", x, y, -3, STEEL)

    # Yellow sun decal with eight stubby rays.
    disc(m, "sun", 2.5, 18.5, 2.6, -2, -2, GOLD)
    disc(m, "sun", 2.5, 18.5, 1.5, -2, -2, SUN)
    for s in (-1, 1):
        m.put("sun", 2 + 4*s, 18, -2, GOLD)
        m.put("sun", 2, 18 + 4*s, -2, GOLD)
        for t in (-1, 1):
            m.put("sun", 2 + 3*s, 18 + 3*t, -2, GOLD)

    # Slim edge thermometer with a round red bulb and a brass bezel.
    m.box("thermometer", -8, -4, 8, 20, -3, -3, POLISHED)
    m.box("thermometer", -7, -5, 21, 21, -3, -3, GOLD)
    m.box("thermometer", -7, -5, 9, 19, -3, -3, IVORY)
    for y in (12, 15, 18):
        m.put("thermometer", -5, y, -3, IRON)
    disc(m, "thermometer", -5.5, 8.5, 2.5, -3, -3, BRASS)
    disc(m, "thermometer", -5.5, 8.5, 1.5, -4, -4, BERRY)
    m.box("thermometer", -6, -6, 10, 16, -4, -4, BERRY)
    for y in (7, 12):
        disc(m, "handle", 6, y, 1.7, -3, -3, PATINA)
        disc(m, "handle", 6, y, 1.1, -5, -4, BRASS)
    m.box("handle", 5, 6, 6, 12, -6, -6, POLISHED)
    m.box("handle", 5, 6, 12, 12, -6, -6, SUN)
    return m


def duel_stand(m):
    # Rounded enamel platform with a straight rear edge.
    for y, inset, color in ((0, 2, DEEP), (1, 0, SEA), (2, 0, TEAL),
                            (3, 0, POLISHED), (4, 1, SEA)):
        for x in range(-14 + inset, 14 - inset):
            corner = max(0, abs(x + .5) - 10)
            front = -10 + inset + round(corner**2 / 4)
            m.box("base", x, x, y, y, front, 11, color)
    stack(m, "post", 0, 5, 5, [(1, 6, DEEP), (1, 5.5, POLISHED), (2, 5, SEA),
                                (5, 3.5, TEAL), (1, 4, BRASS), (9, 3.5, SEA)])

    # The beam sits forward of the post, one pan a hair lower than the other.
    for x, y, flag in ((-9, 7, BERRY), (9, 8, TEAL)):
        m.box("beam", 0, x, y, y + 1, -4, -2, BRASS)
        m.box("beam", 0, x, y + 1, y + 1, -4, -4, GOLD)
        stack(m, "pan", x, -3, y, [(2, 2, PATINA), (1, 3.4, COPPER),
                                    (1, 4.6, BRASS), (1, 5.2, GOLD)])
        m.disc_y("pan", x, -3, 4.1, y + 4, HONEY)
        turnip(m, x, y + 5, flag)
    disc(m, "pivot", 0, 9, 3.2, -5, 3, DEEP)
    disc(m, "pivot", 0, 9, 2.5, -6, -6, POLISHED)
    disc(m, "pivot", 0, 9, 1.1, -7, -7, WALNUT)


def duel_dial(m):
    disc(m, "dial", 0, 24, 8.2, 3, 8, DEEP)
    disc(m, "dial", 0, 24, 8.2, 1, 2, BRASS)
    disc(m, "dial", 0, 24, 8.2, 0, 0, GOLD)
    disc(m, "dial", 0, 24, 7.2, 0, 0, IVORY)
    for x in (-6, 5):
        for y in (24, 26):
            m.put("dial", x, y, 0, IRON)
    for x in (-5, 4):
        m.put("dial", x, 22, 0, RED)
        m.put("dial", x, 28, 0, IRON)
    m.box("dial", -1, 0, 29, 29, 0, 0, IRON)
    m.box("dial", -2, 1, 19, 19, 0, 0, HONEY)
    for y, x in enumerate((-1, -2, -2, -3, -3), 23):
        m.box("needle", x, x + 1, y, y, -1, -1, BERRY)
    disc(m, "needle", 0, 23, 1.7, -1, -1, IRON)
    disc(m, "needle", 0, 23, 1.1, -2, -2, POLISHED)


def turnip(m, x, y, flag):
    # Cream roots taper into the pans, with pink shoulders under the leaves.
    stack(m, "turnip", x, -3, y, [(1, 1.5, CREAM), (1, 2.6, IVORY), (1, 3.5, IVORY),
                                   (1, 3.9, WHITE), (1, 3.9, PEACH), (1, 3.5, BERRY),
                                   (1, 2.5, BERRY)])
    m.box("turnip", x, x + 1, y + 4, y + 4, -7, -7, WHITE)
    m.box("leaves", x - 1, x, y + 7, y + 10, -3, -2, LEAF)
    m.box("leaves", x - 1, x, y + 10, y + 10, -3, -2, LIME)
    m.box("leaves", x - 2, x + 1, y + 7, y + 8, -5, -4, BEAN)
    for u in (x - 3, x + 1):
        m.box("leaves", u, u + 1, y + 8, y + 9, -5, -4, LEAF)

    # Pennant planted behind the root, flying outward.
    side = 1 if x > 0 else -1
    pole = x + (1 if x > 0 else -2)
    m.box("flags", pole, pole, y, y + 13, 1, 1, WOOD)
    m.put("flags", pole, y + 14, 1, GOLD)
    m.box("flags", pole + side, pole + 3*side, y + 11, y + 13, 1, 1, flag)
    m.put("flags", pole + 2*side, y + 12, 1, IVORY)


def maybe_scale() -> Model:
    m = Model("maybe_scale")
    duel_stand(m)
    duel_dial(m)

    # Winner's rosette on a plump cushion with gold piping.
    m.box("cushion", -4, 3, 5, 5, -10, -7, RED)
    m.box("cushion", -5, 4, 6, 6, -11, -7, GOLD)
    m.box("cushion", -4, 3, 7, 7, -10, -7, IVORY)
    for x in (-3, 1):
        m.box("ribbons", x, x + 1, 2, 5, -11, -11, RED)
    disc(m, "rosette", 0, 6, 3, -11, -11, BERRY)
    disc(m, "rosette", 0, 6, 1.9, -12, -12, GOLD)
    disc(m, "rosette", 0, 6, 1, -12, -12, SUN)
    return m


def choir_stand(m):
    # Honey boards with projecting nosings, flush against the rear wall.
    for bottom, top, front in ((0, 3, -6), (4, 16, 3)):
        m.box("riser", -13, 12, bottom, top - 1, front + 1, 11, WOOD)
        for y in range(bottom + 1, top - 1, 3):
            m.box("riser", -13, 12, y, min(y + 1, top - 2), front + 1, 11, TOAST)
        m.box("riser", -14, 13, top - 1, top - 1, front, 11, CEDAR)
        m.box("riser", -14, 13, top, top, front, 11, HONEY)
        for x in (-12, 11):
            m.put("studs", x, top - 2, front, POLISHED)

    # Empty velvet seat, centered at z = -9 with its flat top at y = 6.
    for y, width, depth, color in ((0, 5, 2, INK), (1, 6, 3, PLUM), (2, 6, 3, PLUM),
                                   (3, 6, 3, MAUVE), (4, 6, 3, PLUM), (5, 5, 2, MAUVE)):
        for x in range(-width, width):
            cut = int(abs(x + .5) == 5.5)
            m.box("cushion", x, x, y, y, -9 - depth + cut, -10 + depth - cut, color)
    for x, side in ((-7, -1), (6, 1)):
        for z in (-12, -7):
            m.box("tassels", x, x + side, 1, 1, z, z, GOLD)
            m.put("tassels", x, 2, z, BRASS)
            m.box("tassels", x, x - side, 3, 3, z, z, GOLD)
            m.put("tassels", x, 4, z, SUN)


def singer(m, x, y, z, wool, stitch, side):
    # Rosy cheeks on the round reservoir, just below the scarf.
    stack(m, "bulbs", x + .5, z + .5, y, [(1, 1.8, RED), (1, 2.5, SCARLET),
                                          (2, 2.9, SCARLET), (1, 2.5, SCARLET), (1, 1.8, SCARLET)])
    m.put("bulbs", x + 1, y + 5, z - 1, PEACH)
    for s in (-1, 1):
        m.put("faces", x + s, y + 4, z - 2, INK)
        m.put("faces", x + 2*s, y + 3, z - 2, PEACH)
    # One round open mouth: two rows of dots read as strawberry seeds.
    m.box("faces", x, x, y + 1, y + 2, z - 2, z - 2, WINE)

    stack(m, "scarves", x + .5, z + .5, y + 6, [(2, 2.9, wool)])
    for dx in range(-2, 3):
        m.put("scarves", x + dx, y + 7 - dx % 2, z - 2, stitch)
    tail = x + side*3
    m.box("scarves", tail, tail, y + 3, y + 6, z - 2, z - 1, wool)
    m.put("scarves", tail, y + 4, z - 2, stitch)

    # Every reading ends on the same tick, measured from its own step.
    stack(m, "tubes", x + .5, z + .5, y + 8, [(6, 1.5, ICE), (1, 1, WHITE)])
    m.box("thread", x, x, y + 8, y + 11, z - 1, z - 1, SCARLET)
    for tick in (9, 11, 13):
        m.put("ticks", x - 1, y + tick, z - 1, SEA)
    m.box("glints", x + 1, x + 1, y + 11, y + 13, z - 1, z - 1, WHITE)


def maybe_choir() -> Model:
    m = Model("maybe_choir")
    choir_stand(m)
    for y, z, scarves in ((4, -1, ((TEAL, MINT), (GOLD, MILK), (BEAN, LIME), (PLUM, MAUVE))),
                          (17, 8, ((RED, PEACH), (IVORY, BISCUIT), (SEA, JADE), (LEAF, LIME)))):
        for x, (wool, stitch) in zip((-11, -4, 3, 10), scarves):
            singer(m, x, y, z, wool, stitch, 1 if x > 0 else -1)
    return m


def maybe_kettle() -> Model:
    m = Model("maybe_kettle")
    for x in (-7, 1):
        for z in (-4, 4):
            stack(m, "feet", x, z, 0, [(1, 1.5, PATINA), (2, 1.5, BRASS)])
    stack(m, "enamel", -3, 0, 2, [(1, 6, DEEP), (1, 7, SEA), (1, 7.6, SEA),
                                  (4, 8, TEAL), (1, 7.5, TEAL), (1, 6.5, TEAL)])
    # Hand-painted daisy and a flash of light on the enamel.
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        m.put("flower", -4 + dx, 7 + dy, -8, IVORY)
    m.put("flower", -4, 7, -8, GOLD)
    m.put("flower", -3, 5, -8, LIME)
    m.put("flower", -5, 5, -8, BEAN)
    m.box("shine", 1, 2, 8, 8, -7, -6, JADE)
    m.put("shine", 1, 9, -6, MINT)
    stack(m, "lid", -3, 0, 11, [(1, 5.3, BRASS), (1, 4.5, GOLD), (1, 1, PATINA),
                                (1, 2.2, POLISHED), (1, 1.5, SUN)])

    # Upturned spout and a little hinged whistle with a red thumb tab.
    for x, y, r in ((3, 6, 3.2), (4, 6.5, 2.8), (5, 7, 2.4), (6, 8, 2),
                    (7, 9, 1.9), (8, 10, 1.8), (9, 11, 1.6)):
        m.disc_x("spout", x, x, y, 0, r, POLISHED if x > 4 else BRASS)
    stack(m, "whistle", 9, 0, 11, [(1, 2.2, PATINA), (1, 2.2, GOLD), (1, 2.2, POLISHED)])
    m.box("whistle", 8, 9, 13, 13, -1, 0, INK)
    m.box("lever", 6, 7, 13, 13, -1, 0, PATINA)
    m.box("lever", 6, 7, 14, 14, -1, 0, BERRY)

    # Brass bail, with a coil wound around one hinge.
    for x in range(-11, 5):
        for y in range(10, 20):
            r = hypot(x + 3.5, max(y - 11.5, 0))
            if 6 <= r <= 8:
                m.box("handle", x, x, y, y, -1, 0, GOLD if r > 7 else BRASS)
    for x in (-10, 3):
        disc(m, "hinges", x + .5, 10.5, 1.6, -2, 1, PATINA)
        m.put("hinges", x, 10, -2, SUN)
    m.box("hinges", -10, -9, 11, 15, -1, 0, PATINA)
    for y in (11, 13, 15):
        m.box("spring", -11, -10, y, y, -2, -2, SUN)
        m.put("spring", -9, y, -2, BRASS)
        m.box("spring", -9, -8, y + 1, y + 1, -2, -2, GOLD)
        m.box("spring", -8, -8, y + 1, y + 1, -1, 1, BRASS)
        m.box("spring", -11, -9, y + 1, y + 1, 1, 1, POLISHED)
        m.box("spring", -11, -11, y, y, -1, 1, GOLD)
    return m


def maybe_old_thermometer() -> Model:
    m = Model("maybe_old_thermometer", offset=(-.5, 0, 0))
    # Burnished bevel, worn through to darker brass at the edges.
    for y in range(17):
        w = 1 if y in (0, 16) else 2 if y in (1, 15) else 3
        m.box("plate", -w, w, y, y, 0, 1, BRASS)
        m.box("plate", -w, w, y, y, -1, -1, POLISHED)
        if 2 <= y <= 14:
            m.box("scale", -2, 2, y, y, -1, -1, IVORY)
    for y in (4, 10, 11, 14):
        m.put("plate", 3, y, -1, SUN)
    for x, y in ((-3, 3), (-3, 11), (2, 1)):
        m.put("plate", x, y, -1, PATINA)
    for s in (-1, 1):
        m.box("ring", 2*s, 2*s, 17, 18, 0, 0, BRASS)
        m.put("ring", s, 18, 0, GOLD)
        m.put("ring", s, 17, 0, POLISHED)
    m.box("ring", -1, 1, 19, 19, 0, 0, SUN)
    m.put("plate", 0, 16, -1, PATINA)

    for y in range(6, 15, 2):
        m.put("ticks", -2, y, -1, IRON)
        if y % 4 == 2:
            m.put("ticks", 2, y, -1, IRON)
    m.box("tube", -1, 1, 5, 15, -1, -1, ICE)
    m.box("thread", 0, 0, 5, 15, -2, -2, SCARLET)
    m.box("gap", 0, 0, 12, 13, -2, -2, WHITE)
    disc(m, "bulb", .5, 3.5, 2.25, -1, -1, RED)
    disc(m, "bulb", .5, 3.5, 2, -2, -2, SCARLET)
    m.put("bulb", 1, 4, -2, PEACH)
    return m


def preview(m, width, height, yaw, tilt):
    """Orthographic view of the same exposed faces as the GLB."""
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    from voxlib import _FACES, hex_rgb

    a, b = yaw * pi / 180, tilt * pi / 180
    right = np.array([-cos(a), 0, -sin(a)])
    down = np.array([sin(a)*sin(b), -cos(b), -cos(a)*sin(b)])
    eye = np.cross(down, right)
    project = np.stack((right, down), axis=1)
    voxels = np.array(list(m.voxels))
    centers = (voxels + .5) @ project
    w, h = 2 * width, 2 * height
    scale = min(.94 * w / (np.ptp(centers[:, 0]) + 2), .91 * h / (np.ptp(centers[:, 1]) + 2))
    origin = [w * .5, h * .48] - (centers.min(0) + centers.max(0)) * scale * .5
    image = Image.new("RGB", (w, h), "#FFEAD3")
    for depth, blur in ((.4, 1.3), (.08, .55)):
        shadow = Image.new("L", (w, h))
        brush = ImageDraw.Draw(shadow)
        for x, y, z in voxels[voxels[:, 1] <= depth * m.size()[1]]:
            u, v = [x + .5 - .2*y, 0, z + .5 + .15*y] @ project * scale + origin
            brush.ellipse((u - scale, v - scale/2, u + scale, v + scale/2), fill=116)
        image.paste("#BD6945", (0, 0, w, h), shadow.filter(ImageFilter.GaussianBlur(float(blur * scale))))

    # Paint from back to front. Darken the corners between neighboring faces.
    draw = ImageDraw.Draw(image)
    faces = [(n, (np.array(corners) - .5) @ project * scale)
             for n, corners in _FACES if eye @ n > 0]
    for i in np.argsort(voxels @ eye):
        x, y, z = voxels[i].tolist()
        color = hex_rgb(m.voxels[x, y, z][1])
        for (dx, dy, dz), corners in faces:
            u, v, t = x + dx, y + dy, z + dz
            if (u, v, t) in m.voxels:
                continue
            near = sum((u + j, v + k, t + l) in m.voxels for (j, k, l), _ in _FACES) - 1
            light = (1.09 if dy else 1 if dz < 0 else .78) * (1 - .095 * near)
            rgb = tuple(min(255, round(c * light)) for c in color)
            points = (centers[i] * scale + origin + corners).round().astype(int)
            draw.polygon([tuple(p) for p in points.tolist()], fill=rgb)
    return image.resize((width, height), Image.Resampling.LANCZOS)


def preview_sheet(models):
    from PIL import Image, ImageDraw, ImageFont

    # [PLACEHOLDER] Sheet captions and viewing angles.
    views = (("The Maybe", 960, 26, 20), ("Parcel chute", 610, -22, 21), ("Mural robot", 660, 17, 14),
             ("Greenhouse heater", 680, 22, 24), ("Seed cannon", 680, 24, 30),
             ("Noon door", 650, 7, 16), ("Duel scale", 680, 13, 18),
             ("Thermometer choir", 730, 9, 25), ("Kettle", 800, 15, 15),
             ("Old thermometer", 420, 12, 9))
    sheet = Image.new("RGB", (sum(v[1] + 6 for v in views) + 6, 836), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=32)
    left = 6
    for m, (title, width, yaw, tilt) in zip(models, views):
        sheet.paste(preview(m, width, 760, yaw, tilt), (left, 6))
        draw.text((left + 18, 780), title, fill=WALNUT, font=font)
        left += width + 6
    sheet.save(Path(__file__).parent / "sheets" / "maybe.png")


def main(argv=None):
    out, explicit_out, rest = bm.parse_out_arg(argv, OUT, ("--preview",))
    models = (maybe_shed(), maybe_chute(), maybe_robot(), maybe_heater(), maybe_cannon(),
              maybe_door(), maybe_scale(), maybe_choir(), maybe_kettle(), maybe_old_thermometer())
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
