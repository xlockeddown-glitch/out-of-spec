"""Rebuild The Maybe with python tools/voxgen/build_maybe.py (slice 376).

Add --preview for the contact sheet (Pillow 10.1 or later).
"""
import sys
from math import atan2, cos, exp, hypot, pi, sin
from pathlib import Path

from build_models import OUT
from voxlib import Model

# [PLACEHOLDER] Palette and voxel dimensions. The shed uses 0.1 m, the props 0.05 m.
INK, WALNUT, OAK, CEDAR, MAPLE = "#392835", "#63372C", "#8D4930", "#BA6236", "#DF8546"
PATINA, COPPER, BRASS, GOLD, SUN = "#764331", "#BF5934", "#D48A36", "#FFBC48", "#FFE18B"
TOAST, BISCUIT, CREAM, MILK = "#C78853", "#E8B67D", "#FFDBA1", "#FFF1CB"
PINE, MOSS, LEAF, LIME = "#49553C", "#778142", "#99A654", "#C6CE65"
SLATE, STEEL, SILVER = "#423849", "#736779", "#B4A5A1"
DEEP, SEA, JADE, MINT, WHITE = "#164351", "#197677", "#3BD4B1", "#93FAD1", "#FFFFEC"
BERRY, PEACH = "#DF405C", "#FF8D78"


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
    views = (("The Maybe", 960, 26, 20), ("Parcel chute", 610, -22, 21), ("Mural robot", 660, 17, 14))
    sheet = Image.new("RGB", (sum(v[1] for v in views) + 24, 836), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=32)
    left = 6
    for m, (title, width, yaw, tilt) in zip(models, views):
        sheet.paste(preview(m, width, 760, yaw, tilt), (left, 6))
        draw.text((left + 18, 780), title, fill=WALNUT, font=font)
        left += width + 6
    sheet.save(Path(__file__).parent / "sheets" / "maybe.png")


if __name__ == "__main__":
    models = (maybe_shed(), maybe_chute(), maybe_robot())
    for model in models:
        model.write_glb(OUT / f"{model.name}.glb")
        model.write_vox(OUT / "source" / f"{model.name}.vox")
        print(model.name, model.size())
    if "--preview" in sys.argv:
        preview_sheet(models)
