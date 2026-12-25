"""Build The Ice Point. Run with --preview for the classic contact sheet.

Godot units. Truck coordinates are relative to ground between the axles,
wheel coordinates to the hub. The wheel grid has twice the resolution.
"""
from collections import defaultdict
from math import atan2, cos, exp, hypot, sin
from pathlib import Path
import sys

import numpy as np

import build_models as bm
from cute_mesh_glb import MeshModel
from voxlib import Model, _FACES

OUT = Path(__file__).resolve().parents[2] / "assets/voxels"
AXLES = (-14, 3.5, 13.5)
CREAM, MILK, BISCUIT = "#FFE5B9", "#FFF5DA", "#E5AD77"
MINT, LIGHT, PINE, JADE = "#73C6A0", "#AFE6BF", "#35766B", "#4BA78A"
INK, TYRE, TREAD = "#302B3B", "#433948", "#594955"
STEEL, SILVER, PEARL = "#776878", "#BAADAD", "#F2DEC8"
NAVY, GLASS, SKY, GLINT = "#25354D", "#39526B", "#577995", "#AEDADC"
COPPER, ORANGE, GOLD, AMBER = "#A15131", "#F67C39", "#FFBF58", "#F5A623"
WALNUT, WOOD, MAPLE = "#683935", "#B6643A", "#E89950"
BREW, COFFEE, CARAMEL, LATTE = "#562526", "#903C20", "#D56A2E", "#FFBE73"
CORE, BLUE_ICE = "#75C4EA", "#B5EBFF"
ICE, FROST = "#A4E4DC", "#E5FFF2"
MARS, OXIDE, SEAL = "#ED4935", "#B62F29", "#FF7125"
RUST, DUST, SAND, HAZE = "#B94E31", "#DC7044", "#EFA374", "#EEC399"
RUBBER_DUST = "#744040"


def dust_height(z):
    """The wind carries a plume aft of each axle, collecting at the tail."""
    wake = sum(exp(-((z-axle-3.5)/2.5)**2) for axle in AXLES)
    return 8.68 + .42*sin(.93*z) + 1.57*wake + .8*max(0, (z-16)/5)


def coffee_wheel():
    m = Model("coffee_wheel")
    # Double sided, with a cream hub, four bolts and alternating recessed tread.
    for x in range(-3, 3):
        for y in range(-8, 8):
            for z in range(-8, 8):
                a, b = sorted((abs(y+.5), abs(z+.5)))
                r = hypot(a, b)
                cleat = (a, b) in {(.5, 7.5), (1.5, 7.5), (3.5, 6.5),
                                    (4.5, 6.5), (5.5, 5.5)}
                # Shoulder slots separate the diagonal pair of lugs in silhouette.
                if (a, b) == (5.5, 5.5) and x in (-3, -2, 1, 2):
                    continue
                if r > 7.28 and not cleat:
                    continue
                # Clean contact patches, with clay packed into the grooves.
                color = TREAD if cleat else DUST if r > 6.25 else TYRE
                if x in (-3, 2):
                    if cleat:
                        color = RUBBER_DUST
                    elif 5.85 < r <= 6.25:
                        color = RUST
                    if r < 5.1:
                        color = INK
                    if r < 4.5:
                        color = BISCUIT if r > 4 else CREAM
                    if a < 1 and 2.8 < b < 4:
                        color = COPPER
                    if r < 2:
                        color = SILVER if a < 1 else STEEL
                    if b < 1:
                        color = PEARL
                m.put("wheel", x, y, z, color)
    return m


def shell(m):
    # Cast undertray, wheel wells cut all the way through the side skirts.
    m.box("body", -7, 6, 3, 6, -19, 19, INK)
    for x in range(-11, 11):
        u = abs(x+.5)
        for z in range(-21, 21):
            d = min(abs(z+.5-k) for k in AXLES)
            for y in range(4, 30):
                h = y+.5
                if h < 12:
                    r = hypot(max(h-4.2, 0), d)
                    if u > 8 and hypot(max(y-4.2, 0), max(d-.5, 0)) < 4.23:
                        continue
                    if hypot(max(u-7, 0), max(abs(z+.5)-17, 0)) > 3.4:
                        continue
                    if u > 10 and r > 6.26:
                        continue
                    c = MINT if h > 5 else JADE
                    if u > 9 and r < 6.26:
                        c = LIGHT if r > 5 else JADE
                    if z < -18 and u < 9:
                        c = CREAM
                    if -7 <= x < 9 and -5 <= z < 16 and h > 8:
                        continue
                elif z < -8:
                    # Raked front glass and a stepped brow.
                    nose = -21 + max(0, (y-14)//4) + max(0, y-24)
                    if u > 9 or z < nose + max(0, int(u-7)) or y >= 28:
                        continue
                    c = CREAM
                    if 14 <= y <= 24 and z < -15 and u < 8:
                        if u + max(0, abs(y-19)-4) <= 8:
                            c = NAVY if u > 7 or y in (14, 24) else GLASS
                            if y in (15, 16) and u < 7:
                                c = SKY
                            if x in (y//3-3, y//3-2) and 17 <= y <= 22:
                                c = SKY
                            if (x, y) in ((4, 22), (3, 21), (3, 20), (5, 22)):
                                c = GLINT
                    if u > 7 and -15 <= z < -9 and 15 <= y <= 23:
                        c = NAVY if z in (-15, -10) or y in (15, 23) else GLASS
                        if y in (16, 17) and -15 < z < -10:
                            c = SKY
                        if z == -14 and y in (20, 21):
                            c = GLINT
                    if y >= 26:
                        c = MINT if y == 27 else JADE
                else:
                    edge = max(u-7, 0)
                    if hypot(edge, max(-5.5-z, z-17.5, 0)) > 3.28:
                        continue
                    if hypot(edge, max(h-27, 0)) > 3.23 or y+z > 47:
                        continue
                    c = CREAM
                    if y >= 29:
                        c = MILK
                    if y < 27:
                        if -5 <= z < 16 and -7 <= x < 9:
                            continue
                        if x >= 9 and -4 <= z < 15:
                            continue
                        if x == -8 or (z in (-6, 16) and -9 < x < 9):
                            c = WOOD if y < 17 else MAPLE
                        if x >= 8 and z in (-5, 15):
                            c = BISCUIT
                m.put("body", x, y, z, c)

    m.box("body", -8, 7, 7, 7, -5, 15, WALNUT)
    for x in (-11, 10):
        m.box("body", x, x, 10, 10, -4, 14, MINT)
        for z in (-17, -10, 0, 10, 17):
            m.put("body", x, 9, z, SILVER)
    for (x, y, z), (_, c) in m.voxels.items():
        u, h, v = abs(x+.5), y+.5, z+.5
        if y in (12, 13) and (u >= 8 or abs(v) > 18):
            m.put("body", x, y, z, SEAL)
        elif y < 11 and (u > 8 or abs(v) > 18) and c != INK:
            height = dust_height(v)
            if v > 18:
                height = 10.26 + .5*sin(.88*u)
            depth = height-h
            if depth > 0:
                color = SAND if depth < .8 else DUST if depth < 2.7 else RUST
                m.put("body", x, y, z, color)
        elif (y >= 28 and u > 6 and (v < -4 or v > 16)) or (
                y == 27 and u > 6 and v < -14):
            m.put("body", x, y, z, HAZE if u+abs(v) < 26 else SAND)
    # Rolled chrome bumpers wrapping each corner.
    for z in (-22, 21):
        for x in range(-10, 10):
            inset = max(int(abs(x+.5))-7, 0)
            end = z + (inset if z < 0 else -inset)
            inner = -20 if z < 0 else 19
            m.box("body", x, x, 4, 6, end, inner, DUST)
            m.put("body", x, 4, end, RUST)
            m.put("body", x, 6, end, SAND if inset or z > 0 else PEARL)
            if abs(x+.5) == 6.5:
                m.put("body", x, 5, end, STEEL)


def cab(m):
    for x in range(-9, 9):
        for y in range(8, 14):
            d = hypot(abs(x+.5)-6, y-10.5)
            if d <= 3.1:
                m.box("body", x, x, y, y, -21, -19, STEEL)
                m.put("body", x, y, -22, PEARL if y > 10 else SILVER)
            if d < 2:
                m.put("emit_headlamps", x, y, -22, AMBER)
    m.box("body", -3, 2, 7, 11, -21, -21, INK)
    for y in (7, 9, 11):
        m.box("body", -3, 2, y, y, -22, -22, SILVER)
    for s in (-1, 1):
        m.box("body", s*6, s*6-1, 7, 7, -21, -21, ORANGE)
        x = 9 if s > 0 else -10
        # Bring the belt over the step between the narrower cab and its skirt.
        m.box("body", x, x, 12, 13, -17, -9, SEAL)
        m.box("body", x, x, 13, 17, -17, -17, STEEL)
        m.box("body", x, x-s, 13, 13, -17, -17, SILVER)
        m.box("body", x, x+s, 16, 19, -18, -17, SILVER)
        m.box("body", x, x+s, 17, 18, -16, -16, SKY)
        m.box("body", x, x+s, 19, 19, -18, -17, PEARL)
        m.box("body", x, x, 13, 13, -12, -10, STEEL)


def cafe(m):
    # A stepped pressure gasket follows the outside of the clear aperture.
    for y in range(11, 29):
        for z in range(-7, 18):
            a, b = max(13-y, y-25, 0), max(-4-z, z-14, 0)
            if 0 < hypot(a, b) <= 3.61:
                m.put("body", 10, y, z, SEAL if max(a, b) < 3 else ORANGE)
                if y < 28 and (b == 1 or a >= 1 and not b):
                    m.put("body", 9, y, z, COPPER)
    # The sill stays entirely outside the vendor's standing room.
    m.box("body", 9, 10, 11, 11, -5, 15, WOOD)
    m.box("body", 9, 10, 12, 12, -5, 15, MAPLE)
    for z in (-3, 13):
        m.box("body", 10, 10, 9, 10, z, z, COPPER)
        m.put("body", 10, 10, z, GOLD)

    m.box("body", 0, 5, 16, 16, -5, -2, WALNUT)
    for x, c in ((0, LATTE), (4, BREW)):
        m.box("body", x, x+1, 17, 19, -4, -3, c)
        m.box("body", x, x+1, 20, 20, -4, -3, GOLD)
        m.put("body", x+1, 19, -3, MILK)
    # Pendant hangs in front of the shelf. The opposite end has a portafilter.
    m.box("body", 6, 6, 24, 27, -3, -3, INK)
    m.box("body", 5, 7, 23, 23, -4, -2, COPPER)
    m.box("emit_lamp", 5, 7, 22, 22, -4, -2, AMBER)
    m.box("body", 2, 7, 8, 12, 11, 15, WOOD)
    m.box("body", 2, 7, 13, 13, 11, 15, BISCUIT)
    m.box("body", 3, 7, 14, 14, 11, 14, JADE)
    m.box("body", 3, 4, 15, 19, 11, 14, PINE)
    m.box("body", 3, 7, 18, 20, 11, 14, MINT)
    m.box("body", 4, 6, 21, 21, 12, 13, BREW)
    m.box("body", 5, 6, 17, 17, 12, 13, STEEL)
    m.box("body", 5, 6, 15, 15, 12, 13, MILK)
    m.put("body", 8, 19, 12, GOLD)
    for i in range(7):
        z = -5 + 3*i
        c = MINT if i%2 == 0 else MILK
        for x, h in enumerate((29, 30, 31, 32, 33, 34), 9):
            m.box("awning", x, x, h-1, h, z, z+2, c)
        m.box("awning", 14, 14, 32, 35, z, z+2, c)
        m.put("awning", 14, 31, z+1, c)


def station_badges(m):
    # Draw the same drink at two pixel densities. Both straws bend to the right
    # when seen from the serving side (roof) or the street side (wall).
    palette = dict(N=NAVY, R=MARS, B=CORE, I=BLUE_ICE, D=OXIDE, S=PINE, T=LIGHT)
    wall = (
        "........SSSSS",
        ".......SSTTTT",
        ".......SS....",
        "....NNNSS....",
        "..NNIIIISNN..",
        ".NIIIIIIIIIN.",
        ".NBBIIIBBBRN.",
        "NRRRBBRRRRRRN",
        "NRRRRRRRRRRRN",
        "NRRRRRRRDDRRN",
        "NRRRRRRRDDRRN",
        "NRRDDRRRRRRDN",
        ".NRRRRRRRRDN.",
        ".NDRRRRRRDDN.",
        "..NNDDDDDNN..",
        "....NNNNN....",
    )
    roof = (
        ".....NNNN",
        "...NNN...",
        ".NIIININ.",
        "NIIIIIBBN",
        "NRRBBRRRN",
        "NRRRRRDRN",
        "NRRDRRRDN",
        ".NDRRDDN.",
        "...NNN...",
    )
    for row, line in enumerate(wall):
        for col, key in enumerate(line):
            if key != ".":
                m.put("body", -11, 28-row, col-7, palette[key])
    for row, line in enumerate(roof):
        for col, key in enumerate(line):
            if key != ".":
                m.put("body", row, 28, -9-col, palette[key])


def cold_store(m):
    station_badges(m)
    # Set the two flasks into the wall just above the mudguards.
    m.box("body", -10, -10, 10, 22, 5, 15, PINE)
    for z in (8, 13):
        for y in range(10, 21):
            width = 1 if y in (10, 20) else 2
            color = SEAL if y in (13, 14, 17, 18) else MILK
            m.box("body", -10, -10, y, y, z-width, z+width-1, ORANGE if color == SEAL else CREAM)
            m.box("body", -11, -11, y, y, z-width+1, z+width-1, color)
        m.box("body", -11, -10, 21, 21, z, z, STEEL)
        m.box("body", -11, -10, 22, 22, z-1, z+1, SILVER)
    for x in (-6, 5):
        m.box("body", x, x+1, 8, 10, 20, 21, INK)
        m.box("body", x, x+1, 9, 10, 21, 21, ORANGE)

    # Locking collar, blue inspection port and three-spoke handwheel.
    grip = (".NNNN.", "N.NN.N", "N.OO.N", "NNOONN", "N....N", ".NNNN.")
    for x in range(-8, 8):
        for y in range(12, 28):
            u, v = x+.5, y+.5-20
            d = hypot(u, v)
            if d > 8:
                continue
            c = COPPER if d > 7.55 else SEAL if d > 5.6 else PINE if d > 5.05 else MILK
            port = hypot(u, v-3)
            if port < 2.1:
                c = NAVY if port > 1.3 else SKY
                if (u, v) == (-.5, 3.5):
                    c = GLINT
            if -3 <= x < 3 and 15 <= y < 21:
                c = {"N": NAVY, "O": SEAL, ".": MILK}[grip[20-y][x+3]]
            m.put("body", x, y, 21, c)


def sundae(m):
    # Large caramel billows break up the three bands of coffee.
    for y, r in enumerate((6, 5, 5, 5.4, 5.6, 5.8, 6, 6.6), 30):
        for x in range(-7, 7):
            for z in range(-3, 11):
                d = hypot(x+.5, z-3.5)
                if d > r:
                    continue
                a = atan2(z-3.5, x+.5)
                h = y + 1.45*sin(4*a + .84*y) + .6*cos(7*a)
                c = LATTE if h < 33 else CARAMEL if h < 34.5 else COFFEE
                if y == 30:
                    c = SILVER if d > 4.4 else STEEL
                if y == 37:
                    c = MILK if d > 5.3 else BREW
                m.put("cup", x, y, z, c)
    # Four separated blocks with blue submerged edges and frosty facets.
    m.disc_y("glass", 0, 3.5, 5.4, 38, FROST)
    for x, z, h in ((-4, 0, 41), (1, -1, 40), (3, 4, 41), (-4, 5, 40)):
        m.box("cup", x, x+2, 38, h-1, z, z+2, CORE)
        m.box("cup", x, x+2, 39, h-1, z, z+2, BLUE_ICE)
        m.box("cup", x, x+1, h-1, h-1, z, z, FROST)
    m.box("cup", 0, 1, 38, 41, 3, 4, JADE)
    m.box("cup", 0, 1, 40, 42, 4, 5, JADE)
    m.box("cup", 0, 1, 41, 42, 6, 9, MINT)
    m.box("cup", 0, 1, 41, 42, 10, 10, PINE)


def expedition_kit(m):
    # Cab dish with a stepped bowl and amber feed.
    for y, r, c in ((28, 2.6, STEEL), (29, 2, SILVER), (30, 1.6, INK), (31, 1.6, INK), (32, 1.6, INK)):
        m.disc_y("body", -4, -13, r, y, c)
    for x in range(-7, 3):
        for z in range(-18, -8):
            r = hypot(x+2.5, z+13.5)
            if r <= 4.88:
                h = 34 + (-x-1)//3 + int(r > 3.25)
                m.box("body", x-2, x-2, h-2, h-1, z, z, ORANGE)
                m.put("body", x-2, h, z, GOLD if r > 3.25 else MILK)
    m.box("body", -5, -4, 32, 36, -14, -13, STEEL)
    m.box("body", -4, -3, 37, 38, -14, -13, ORANGE)

    # Crosswise screw, with a dark shank between the bright flights.
    for x in (-7, 5):
        m.box("body", x, x+1, 30, 31, 11, 18, PINE)
    for x in range(-9, 9):
        for y in range(30, 36):
            for z in range(10, 16):
                a, b = y-32.5, z-12.5
                r = hypot(a, b)
                phase = cos(atan2(b, a) - 1.42*x)
                if x < -5:
                    if r < 3:
                        m.put("body", x, y, z, GOLD if x == -6 else ORANGE)
                elif r < 1.64 or (x < 6 and r < 2.95 and phase > .12):
                    c = SILVER if x > 5 else INK
                    if x < 6 and phase > .12:
                        c = MILK if r > 1.64 else PEARL
                    m.put("body", x, y, z, c)
    m.box("body", 9, 9, 32, 33, 12, 13, PEARL)
    for x in range(-8, 8):
        band = x in (-8, -1, 0, 7)
        m.box("body", x, x, 31, 33, 16, 18, STEEL if band else CORE)
        m.box("body", x, x, 33, 33, 16, 18, GOLD if band else BLUE_ICE)
        if not band:
            m.put("body", x, 33, 18, FROST)


def coffee_truck():
    m = Model("coffee_truck")
    m.glass_parts.add("glass")
    shell(m)
    cab(m)
    cafe(m)
    cold_store(m)
    sundae(m)
    expedition_kit(m)
    return m


# Maple's hair has a warmer silver shadow than the truck's brightwork.
HAIR, CURL, SHADOW = "#ECE1DC", "#FFEEE0", "#B5A9B4"
SKIN, NOSE, ROSE = "#FFBA84", "#FF8D64", "#FE7870"
EYE, SMILE, TONGUE = "#2B2028", "#632732", "#FF7774"
SHIRT, CUFF = "#DC542D", "#FFA35A"
NECK, SHOULDER = (0, 19, 0), (-5, 17, 0)


def coffee_cup():
    m = Model("coffee_cup")
    m.glass_parts.add("glass")
    # Two steps in the taper, a pale rolled rim and a frosted snap lid.
    for y, r in enumerate((2.18, 2.18, 2.18, 2.58, 2.58, 2.97)):
        for x in range(-3, 3):
            for z in range(-3, 3):
                d = hypot(x+.5, z+.5)
                if d > r:
                    continue
                a = atan2(z+.5, x+.5)
                h = y + 1.12*sin(4*a + .84*y) + .32*cos(7*a)
                c = LATTE if h < 1.65 else CARAMEL if h < 2.8 else COFFEE
                if .65 < h < 1.29:
                    c = MILK
                if y == 5:
                    c = MILK if d > 2.2 else BREW
                m.put("cup", x, y, z, c)
    m.disc_y("glass", 0, 0, 2.54, 6, FROST)
    m.put("cup", 1, 6, 1, ICE)
    for x, z in ((-2, -1), (0, -2), (1, 0), (0, 1)):
        m.put("cup", x, 5, z, ICE)
        m.put("cup", x, 6, z, FROST if x in (-2, 1) else ICE)
    m.box("cup", 0, 0, 5, 8, 0, 0, JADE)
    m.box("cup", 0, 1, 8, 8, 0, 0, MINT)
    m.put("cup", 1, 8, 0, PINE)
    return m


def coffee_stop():
    m = Model("coffee_stop")
    m.glass_parts.add("glass")
    for y in range(36):
        m.disc_y("body", 0, 0, 2.2, y, CREAM)
    for y, r, c in ((0, 6.7, PINE), (1, 7, JADE), (2, 6.6, MINT), (3, 5.5, LIGHT),
                    (4, 3.6, JADE), (5, 3, LIGHT), (15, 2.7, MINT), (16, 2.5, GOLD),
                    (33, 3, JADE), (34, 3.5, JADE), (35, 5.3, STEEL)):
        m.disc_y("body", 0, 0, r, y, c)
    for x in range(-7, 7):
        for y in range(17, 33):
            a, b = abs(x+.5), abs(y-25+.5)
            if a+b > 13:
                continue
            m.box("body", x, x, y, y, -2, 1, JADE)
            if a < 6 and b < 7:
                m.put("body", x, y, -3, MILK)
                c = MILK if min(a, b) < 1 or a == b < 4 else MINT
                if a == 5.5 and b == 5.5:
                    c = GOLD
                m.put("body", x, y, 1, c)
                if min(a, b) < 1:
                    m.put("body", x, y, 2, c)
        c = MINT if (x+7)//2 % 2 == 0 else MILK
        m.box("body", x, x, 33, 33, -5, -1, c)
        m.box("body", x, x, 32, 32, -6, -2, c)
    # Repeat the roof sculpture's recipe with a taller paper cone.
    for y, r in enumerate((4.7, 5, 5, 5.4, 5.6, 5.8, 6, 6, 6.6), 36):
        for x in range(-7, 7):
            for z in range(-7, 7):
                d = hypot(x+.5, z+.5)
                if d > r:
                    continue
                a = atan2(z+.5, x+.5)
                h = y + 1.45*sin(4*a + .84*y) + .6*cos(7*a)
                c = LATTE if h < 39 else CARAMEL if h < 40.5 else COFFEE
                if 37.5 < h < 38.25:
                    c = MILK
                if y == 44:
                    c = MILK if d > 5.3 else BREW
                m.put("cup", x, y, z, c)
    for x, z, h in ((-4, -1, 2), (0, -4, 2), (3, -2, 1), (2, 3, 2), (-2, 3, 1)):
        m.box("cup", x-1, x+1, 45, 44+h, z-1, z+1, ICE)
        m.box("cup", x-1, x, 44+h, 44+h, z-1, z, FROST)
    m.disc_y("glass", 0, 0, 4.6, 47, FROST)
    m.box("cup", -1, 0, 45, 48, -1, 0, JADE)
    m.box("cup", 0, 1, 47, 49, -1, 0, JADE)
    m.box("cup", 2, 4, 48, 49, -1, 0, MINT)
    m.box("cup", 5, 5, 48, 49, -1, 0, PINE)
    return m


def coffee_vendor():
    m = Model("coffee_vendor")
    # Cuffed trousers and soft walking shoes.
    for x in (-3, 2):
        m.box("body", x-1, x+1, 2, 7, -2, 1, GLASS)
        m.box("body", x-1, x+1, 2, 3, -2, 1, SKY)
        m.box("body", x-1, x+1, 0, 1, -3, 1, WALNUT)
        m.box("body", x-1, x+1, 0, 0, -3, 1, TYRE)
        m.box("body", x-1, x+1, 1, 1, -4, -3, COPPER)
    # Cream pinafore and brass buttons above the counter.
    for y, w in enumerate((4, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 5, 4), 5):
        for x in range(-w, w):
            a = abs(x+.5)
            d = (5 if 7 <= y < 16 else 4) - int(a > w-1)
            m.box("body", x, x, y, y, -d, d-1, SHIRT if y < 8 else ORANGE)
            if (y < 16 and a < 4) or (y >= 16 and 2 < a < 4):
                m.put("body", x, y, -d-1, CREAM if y == 5 else MILK)
            if y == 12:
                m.box("body", x, x, y, y, -d, d-1, CREAM)
            if 2 < a < 4 and y >= 12:
                m.put("body", x, y, d, MILK)
    m.box("body", -2, 1, 8, 10, -7, -7, MINT)
    m.box("body", -2, 1, 10, 10, -7, -7, LIGHT)
    for x in (-3, 2):
        m.put("body", x, 15, -6, GOLD)
    m.box("body", -2, 1, 11, 13, 5, 5, MILK)
    m.box("body", -1, 0, 12, 12, 5, 5, BISCUIT)
    m.box("body", -2, 1, 18, 18, -2, 1, SKIN)
    m.box("body", 5, 8, 12, 17, -3, 1, ORANGE)
    m.box("body", 5, 8, 11, 14, -5, -4, CUFF)
    m.box("body", 5, 8, 11, 13, -8, -6, SKIN)
    m.box("body", 4, 5, 12, 14, -7, -6, SKIN)

    # Her right arm reaches to -X. Keep the straw on the outer edge.
    m.box("arm_wave", -8, -6, 14, 17, -3, 1, ORANGE)
    m.box("arm_wave", -10, -8, 14, 17, -4, -1, ORANGE)
    m.box("arm_wave", -11, -9, 14, 17, -5, -4, CUFF)
    m.box("arm_wave", -12, -9, 15, 17, -8, -6, SKIN)
    m.box("arm_wave", -10, -9, 17, 18, -8, -7, SKIN)
    m.box("arm_wave", -13, -11, 17, 18, -8, -6, LATTE)
    m.box("arm_wave", -13, -10, 19, 20, -9, -6, COFFEE)
    m.box("arm_wave", -13, -10, 21, 21, -9, -6, MILK)
    m.put("arm_wave", -12, 19, -9, LATTE)
    m.put("arm_wave", -11, 19, -9, CARAMEL)
    m.box("arm_wave", -12, -11, 21, 21, -8, -7, BREW)
    m.box("arm_wave", -11, -11, 22, 22, -8, -7, BLUE_ICE)
    m.box("arm_wave", -12, -12, 22, 24, -7, -7, JADE)
    m.put("arm_wave", -13, 24, -7, MINT)

    # The chin projects forward and the forehead steps back. Paint the
    # features on those steps so both eyes read from the high camera.
    rows = [(5, -6, 3), (7, -8, 4), (8, -9, 5), (9, -9, 6),
            (9, -9, 7), (10, -9, 7), (10, -9, 8), (10, -8, 8),
            (10, -8, 8), (10, -7, 8), (10, -7, 8), (10, -6, 8),
            (10, -6, 8), (10, -6, 7), (9, -5, 6), (8, -4, 5),
            (6, -3, 4), (4, -1, 3)]
    for y, (w, front, back) in enumerate(rows, 19):
        for x in range(1-w, 1+w):
            a = int(abs(x-.5))
            inset = max(0, a-w+4) + int(a == w-1)
            z0 = front+inset
            for z in range(z0, back-inset):
                h = y + (z+6)//3
                c = SKIN
                if z >= 1 or a >= 8 or h >= 30 or (a >= 6 and h >= 29):
                    c = SHADOW if y < 24 else HAIR
                    if z == z0 and (a in (1, 2, 7) or y == 30):
                        c = CURL
                if h >= 32:
                    c = JADE if h >= 35 else LIGHT if (x if a < 8 else z)%2 else MINT
                if z == z0:
                    if a in (2, 3) and 26 <= y <= 28:
                        c = EYE
                    if 4 <= a <= 7 and 23 <= y <= 25 and (a in (5, 6) or y == 24):
                        c = ROSE
                    if a == 0 and y == 25:
                        c = NOSE
                    if (a < 3 and y == 23) or (a == 2 and y == 24) or (a < 2 and y == 22):
                        c = SMILE
                    if a < 1 and y == 22:
                        c = TONGUE
                m.put("head", x, y, z, c)
    # A silver forelock curls out under the brim.
    m.box("head", -2, 0, 30, 31, -7, -6, CURL)
    m.box("head", -1, 1, 29, 29, -7, -7, HAIR)
    for y, r in ((31, 2.5), (32, 3.5), (33, 3.9), (34, 3.9),
                 (35, 3.9), (36, 3.25), (37, 2.25)):
        m.disc_y("head", -2, 5, r, y, CURL if y >= 36 else HAIR)
    return m


def source_sheet(m, folder=None):
    """Layer tokens follow the same axes as the .vox, preserving part names."""
    lo, hi = m.bounds()
    keys = sorted(set(m.voxels.values()))
    tokens = {key: f"{i:02X}" for i, key in enumerate(keys)}
    lines = [m.name, "Layer Z goes up. Rows run rear to front. Columns run from +X to -X.",
             f"First cell of layer 0 in Godot voxel indices = ({hi[0]}, {lo[1]}, {hi[2]})",
             "Empty = .."]
    for (part, color), token in tokens.items():
        lines.append(f"{token} = {color}  {part}")
    for y in range(lo[1], hi[1]+1):
        lines.extend(("", f"Z = {y-lo[1]}"))
        for z in range(hi[2], lo[2]-1, -1):
            cells = [tokens.get(m.voxels.get((x, y, z)), "..") for x in range(hi[0], lo[0]-1, -1)]
            lines.append(f"Y={z-lo[2]:02d}  " + " ".join(cells))
    sheet_dir = Path(__file__).parent / "sheets" if folder is None else Path(folder)
    sheet_dir.mkdir(parents=True, exist_ok=True)
    path = sheet_dir / (m.name+".txt")
    path.write_text("\n".join(lines)+"\n", encoding="utf-8")


def export(m, out=None):
    """Close each part independently, including the hidden faces behind lamps."""
    explicit_out = out is not None
    target = OUT if out is None else Path(out)
    if bm.skip_contracted(m.name, target, explicit_out):
        print(f"Skipped {m.name} (has model contract)")
        return
    mesh = MeshModel(m.name)
    mesh.glass_parts = m.glass_parts
    groups = defaultdict(lambda: ([], [], []))
    for (x, y, z), key in m.voxels.items():
        p, n, f = groups[key]
        for (a, b, c), corners in _FACES:
            if m.voxels.get((x+a, y+b, z+c), (None,))[0] == key[0]:
                continue
            i = len(p)
            for dx, dy, dz in corners:
                p.append((x+dx, y+dy, z+dz))
                n.append((a, b, c))
            f.extend([(i, i+1, i+2), (i, i+2, i+3)])
    for (part, color), (p, n, f) in groups.items():
        p = np.array(p, dtype=float)
        if m.name == "coffee_wheel":
            # Ease only the outermost tread corners onto the rolling envelope.
            yz = p[:, 1:]
            yz[abs(yz) == 8] *= 1.05
            yz *= np.minimum(1., 8.4 / np.maximum(1., np.linalg.norm(yz, axis=1)))[:, None]
        if m.name == "coffee_cup":
            # As for the tyre, ease the stepped rim onto its circular envelope.
            xz = p[:, ::2]
            xz *= np.minimum(1., 2.5 / np.maximum(1., np.linalg.norm(xz, axis=1)))[:, None]
        mesh.add(part, color, (p, n, f))
    target.mkdir(parents=True, exist_ok=True)
    mesh.write_glb(target / (m.name + ".glb"))
    (target / "source").mkdir(parents=True, exist_ok=True)
    m.write_vox(target / "source" / (m.name + ".vox"))
    source_sheet(m, None if target.resolve() == OUT.resolve() else target / "sheets")


def preview_sheet(truck, wheel):
    from PIL import Image
    from build_maybe import preview
    # Display assembly on the finer wheel grid. Omit the transparent lid here.
    rig = Model("rig")
    for (x, y, z), (part, c) in truck.voxels.items():
        if part != "glass":
            rig.box(part, 2*x, 2*x+1, 2*y, 2*y+1, 2*z, 2*z+1, c)
    for s in (-1, 1):
        for z in AXLES:
            for (i, j, k), (_, c) in wheel.voxels.items():
                rig.put("wheel", s*19+i, 8+j, 2*z+k, c)
    sheet = Image.new("RGB", (2048, 1040), "#FFEAD3")
    for model, x, y, w, h, yaw, tilt in (
            (rig, 0, 0, 1040, 1040, 58, 21), (rig, 1040, 0, 640, 610, -132, 34),
            (wheel, 1680, 0, 368, 610, 56, 22), (truck, 1040, 610, 504, 430, 90, 0),
            (truck, 1544, 610, 504, 430, 0, 8)):
        view = preview(model, w, h, yaw, tilt)
        sheet.paste(view.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (x, y))
    sheet.save(Path(__file__).parent / "sheets/coffee.png")


def main(argv=None):
    out, explicit_out, rest = bm.parse_out_arg(argv, OUT, ("--preview",))
    models = coffee_truck(), coffee_wheel()
    for model in (*models, coffee_vendor(), coffee_cup(), coffee_stop()):
        export(model, out if explicit_out else None)
    if "--preview" in rest:
        preview_sheet(*models)


if __name__ == "__main__":
    main()
