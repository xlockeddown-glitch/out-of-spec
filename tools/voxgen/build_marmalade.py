"""Rebuild the Marmalade Patch props (slice 381) with python tools/voxgen/build_marmalade.py.

Add --preview to render the contact sheet with Pillow 10.1 or later.
"""
import build_models as bm
from math import cos, hypot, sin, sqrt
from pathlib import Path

from build_maybe import disc, preview, stack
from build_models import OUT, parse_out_arg, skip_contracted
from voxlib import Model

# Cream enamel, baked clay, patched saddle leather and dusty sage.
MILK, CREAM, BISCUIT = "#FFF2CF", "#FFDBA5", "#DBA372"
BARK, RUST, HIDE, THREAD = "#58302A", "#954632", "#C46C38", "#FFD082"
OAK, CEDAR, HONEY, GRAIN = "#864129", "#AE5932", "#D58447", "#EB9D58"
PINE, SAGE, LEAF, MOSS = "#405849", "#829B65", "#ABC17C", "#617950"
BRONZE, BRASS, GOLD = "#A45E32", "#E7983E", "#FFD465"
INK, IRON, TIN, SILVER = "#302633", "#544756", "#898392", "#D3C6B8"
DEEP, SEA, SKY, TEAL, MINT = "#173947", "#26606B", "#519495", "#28E7C8", "#ACFFDE"
PEEL, ORANGE, JAM, AMBER, LEMON = "#D9551A", "#FF7817", "#FF9715", "#FFBF22", "#FFE583"
RED = "#E53930"


def load_bed(m):
    m.box("bed", -10, 9, 4, 5, 0, 16, RUST)
    m.box("bed", -9, 8, 6, 6, 0, 16, OAK)
    for x in (-10, 9):
        m.box("bed", x, x, 6, 8, 0, 16, SAGE)
        m.box("bed", x, x, 9, 9, 0, 16, LEAF)
        m.box("bed", x, x, 11, 11, 0, 16, BISCUIT)
        for z in (1, 8, 15):
            m.box("bed", x, x, 6, 11, z, z, RUST)
            m.put("bed", x, 11, z, BRASS)
    m.box("bed", -9, 8, 6, 9, 16, 16, SAGE)
    m.box("bed", -9, 8, 9, 9, 16, 16, LEAF)
    m.box("bed", -9, 8, 4, 5, 17, 17, BRONZE)
    for x in (-9, 7):
        m.box("bed", x, x + 1, 7, 8, 17, 17, RED)


def cask(m, x, z, base):
    # Bulging staves, two iron hoops and a recessed lid with a bung.
    for y in range(11):
        hoop = y in (2, 8, 10)
        r = 4.6 if hoop else 4.3 if 2 < y < 8 else 3.9
        for dx in range(-4, 5):
            for dz in range(-4, 5):
                d = hypot(dx, dz)
                if d <= r:
                    c = CEDAR if (dx + dz*2) % 5 == 0 else HONEY
                    if y == 10 and d < 3.6:
                        c = HIDE if dx in (-1, 2) else GRAIN
                    elif hoop:
                        c = IRON
                    m.put("casks", x + dx, y + base, z + dz, c)
    m.put("casks", x - 2, base + 11, z - 1, BARK)


def wheels(m):
    for side in (-1, 1):
        x = 9 if side > 0 else -10
        for z in (-11, 11):
            m.disc_x("tyres", x - 2, x + 2, 3, z, 5.2, INK)
            for dz, h in ((-5, 5), (-4, 6), (-2, 7), (1, 7), (3, 6), (4, 5)):
                m.box("tyres", x - 2, x + 2, h - 1, h, z + dz, z + dz, IRON)
            outer = x + 3*side
            m.disc_x("tyres", outer, outer, 3, z, 4.8, INK)
            m.disc_x("tyres", outer, outer, 3, z, 3.2, BRONZE)
            m.disc_x("tyres", outer, outer, 3, z, 2.3, BISCUIT)
            m.disc_x("tyres", outer, outer, 3, z, 1.5, IRON)
            for dz in range(-6, 6):
                h = 9 - max(0, int(abs(dz + .5)) - 3)
                m.box("arches", x - 2, x + 2, h - 1, h - 1, z + dz, z + dz, RUST)
                m.box("arches", x - 2, x + 2, h, h, z + dz, z + dz, CREAM)


def bonnet(m):
    # Domed hood, rolled bumper, and three inset slots like the little truck in Roz's yard.
    for x in range(-9, 9):
        u = abs(x + .5)
        h = 12 - int((u / 4.5)**2)
        nose = -16 + max(0, int(u) - 5)
        m.box("bonnet", x, x, 4, h - 1, nose, -7, CREAM)
        m.box("bonnet", x, x, h, h, nose + 1, -7, MILK)
        m.box("bonnet", x, x, 4, 5, -18 + int(u > 6), -15, RUST)
        m.put("bonnet", x, 5, -18 + int(u > 6), BRONZE)
        if u < 4:
            m.box("grille", x, x, 6, 10 - int(u > 3), -17, -16, BRONZE)
    for x in (-3, 0, 3):
        m.box("grille", x, x, 6, 9, -17, -17, DEEP)
        m.box("grille", x, x, 7, 9, -17, -17, "#65C8B1")
    for x in (-8, 7):
        disc(m, "lamps", x + .5, 8.5, 3.2, -16, -14, RUST)
        disc(m, "lamps", x + .5, 8.5, 3, -17, -17, BRASS)
        disc(m, "lamps", x + .5, 8.5, 2.6, -18, -18, DEEP)
        disc(m, "emit_lights", x + .5, 8.5, 1.5, -18, -18, TEAL)
        m.put("emit_lights", x, 9, -18, MINT)
        m.put("bonnet", x, 5, -18, GOLD)
    for x, z in ((-5, -12), (-4, -12), (4, -9), (6, -14)):
        m.put("bonnet", x, 12 - int(((x + .5) / 4.5)**2), z, BISCUIT)


def cab(m):
    m.box("cab", -8, 7, 4, 17, -8, 0, CREAM)
    m.box("cab", -7, 6, 11, 17, -9, -9, DEEP)
    m.box("cab", -6, 5, 12, 16, 0, 0, SEA)
    for x in range(-6, 6):
        for y in range(13, 17):
            glint = x - y in (-18, -17, -10)
            m.put("cab", x, y, -9, SKY if glint else SEA)
    for side in (-1, 1):
        x = 8 if side > 0 else -9
        m.box("cab", x, x, 4, 11, -8, 0, MOSS)
        m.box("cab", x, x, 5, 10, -7, -1, SAGE)
        m.box("cab", x, x, 11, 11, -7, -1, LEAF)
        m.box("cab", x, x, 12, 17, -7, -1, DEEP)
        m.box("cab", x, x, 13, 16, -6, -2, SEA)
        m.line("cab", (x, 14, -6), (x, 16, -4), SKY)
        m.box("cab", x + side, x + side, 10, 10, -3, -2, BRONZE)
        m.box("cab", x, x + 2*side, 12, 12, -7, -7, IRON)
        m.box("cab", x + 2*side, x + 2*side, 12, 14, -8, -7, BISCUIT)
        m.box("cab", x + 2*side, x + 2*side, 13, 14, -7, -7, SKY)
        m.box("cab", x, x + 2*side, 4, 4, -6, 1, BRONZE)
    # A padded roof with a saddle repair, visible even from directly overhead.
    for x in range(-10, 10):
        for z in range(-10, 2):
            d = hypot(max(0, abs(x + .5) - 6), max(0, abs(z + 4.5) - 2))
            if d > 3.55:
                continue
            m.put("roof", x, 18, z, RUST)
            m.put("roof", x, 19, z, BISCUIT if d > 3 else CREAM)
            if d <= 2.15:
                m.put("roof", x, 20, z, MILK)
    for x in range(-5, 3):
        for z in range(-7, -1):
            edge_x, edge_z = x in (-5, 2), z in (-7, -2)
            if edge_x and edge_z:
                continue
            stitch = (edge_x and z % 2) or (edge_z and x % 2)
            m.put("patch", x, 21, z, THREAD if stitch else HIDE)
    for x, z in ((5, -8), (6, -7), (6, -8), (4, -2)):
        m.put("roof", x, 20, z, BISCUIT)


def puddle(m):
    # Overlapping lobes and long, low rivulets. Trace broken reflections just
    # inside the edge, leaving broad stretches of flat wax between them.
    lobes = ((0, 0, 24, 21), (6, -11, 16, 15), (-11, -10, 12, 10), (-3, -17, 7, 9),
             (-20, -3, 10, 8), (-16, 11, 11, 9), (-6, 18, 10, 10),
             (12, 15, 11, 8), (21, 4, 8, 10), (19, -14, 8, 8),
             (13, -23, 5, 6), (-23, 7, 6, 3), (6, 18, 4, 7))
    for x in range(-30, 30):
        for z in range(-30, 30):
            d = max((1 - hypot((x + .5 - u) / a, (z + .5 - v) / b)) * min(a, b)
                    for u, v, a, b in lobes)
            if d < 0:
                continue
            m.put("wax", x, 0, z, PEEL if d < .9 else ORANGE)
            if d < 1.7:
                continue
            gleam = sin(x * .43 + z * .26) + cos(.33 * z)
            if 2 < d < 3.3 and gleam > -.5:
                m.put("emit_wax", x, 1, z, LEMON if gleam > 1.3 else AMBER)
            elif 5.5 < d < 7 and gleam > .5:
                m.put("emit_wax", x, 1, z, AMBER)
            else:
                m.put("wax", x, 1, z, JAM if d < 5 or gleam < -.3 else ORANGE)
    for x, z, r in ((-25, -13, 2.2), (-28, -15, 1), (-19, 22, 1.5),
                    (1, 28, 2.2), (4, 27, 1), (22, 20, 1.6), (28, -6, 2),
                    (-12, -24, 2.3), (-8, -26, 1), (3, -28, 2)):
        m.disc_y("wax", x, z, r, 0, ORANGE)
        m.put("emit_wax", x, 0, z, AMBER)
    for x, z, r in ((-19, -4, 3), (-15, -8, 1.5), (-12, 11, 2),
                    (-7, 17, 1.2), (11, 14, 3), (16, 12, 1.5),
                    (22, 4, 2), (20, -11, 1.5), (-4, -19, 2),
                    (0, -22, 1.2), (-9, -12, 1.2)):
        m.disc_y("wax", x, z, r + 1, 1, PEEL)
        m.disc_y("emit_wax", x, z, r + .5, 1, AMBER)
        for y in range(int(r)):
            radius = sqrt(r*r - (y + .5)**2)
            m.disc_y("wax" if y == 0 else "emit_wax", x + .5, z + .5, radius,
                     2 + y, JAM if y == 0 else AMBER)
        m.put("emit_wax", x + 1, 1 + int(r), z, LEMON)


def marmalade_rover() -> Model:
    m = Model("marmalade_rover")
    puddle(m)
    truck = Model("truck")
    truck.box("frame", -7, 6, 2, 4, -14, 15, IRON)
    load_bed(truck)
    wheels(truck)
    bonnet(truck)
    cab(truck)
    # Settle the nose and one side a few voxels lower. The truck sits NE
    # of centre, keeping the south (+Z) and west (-X) approaches clear.
    for (x, y, z), (part, color) in truck.voxels.items():
        roll = -1 if x < -5 else 1 if x >= 5 else 0
        pitch = -1 if z < -12 else 1 if z >= 9 else 0
        h = y + roll + pitch
        if h >= 2:
            m.put(part, x + 5, h, z - 5, color)
    # Each cask sits level on its own section of the tilted bed.
    for x, z, base in ((0, 0, 6), (9, 0, 7), (5, 8, 8)):
        cask(m, x, z, base)
    # A broken tide line around the running boards and tyres.
    for x, side in ((-5, -1), (14, 1)):
        for z, h in enumerate((4, 5, 4, 6, 8, 5, 4, 5, 4), -11):
            m.box("wax", x, x + side, 2, h, z, z, ORANGE)
            m.put("emit_wax", x + side, h, z, AMBER)
            m.put("wax", x + 2*side, 2, z, JAM)
        m.put("wax", x, 8, -9, JAM)
        for z in (-16, 6):
            for dz, h in ((-3, 2), (-2, 3), (2, 2), (3, 3), (4, 2)):
                m.box("wax", x + 3*side, x + 4*side, 2, h, z + dz, z + dz, JAM)
    for x in (-5, -4, -3):
        m.put("wax", x, 2, -23, JAM)
    m.put("emit_wax", -4, 3, -23, AMBER)
    return m


def timber(m, x, z, top):
    m.box("posts", x - 2, x + 1, 0, top, z - 2, z + 1, CEDAR)
    m.box("posts", x - 2, x - 2, 0, top, z - 2, z + 1, OAK)
    for y, length in ((4, 3), (14, 5), (24, 3), (31, 6)):
        if y + length < top:
            m.box("posts", x, x, y, y + length, z - 2, z - 2, HONEY)
            m.box("posts", x + 1, x + 1, y + 2, y + length, z, z, OAK)
    for y, color in enumerate((IRON, IRON, TIN, IRON, BRONZE)):
        m.disc_y("shoe", x, z, 3.2, y, color)
    m.put("shoe", x, 2, z - 3, GOLD)


def noticeboard(m):
    for x in (-9, 21):
        timber(m, x, 2, 41)
        for y in (12, 37):
            m.box("straps", x - 2, x + 1, y, y + 2, -1, 4, BARK)
            m.box("straps", x - 2, x + 1, y + 1, y + 1, -1, -1, BRONZE)
            m.put("straps", x, y + 1, -2, GOLD)
        # Raking braces behind the panel.
        dx = 8 if x < 0 else -8
        m.line("posts", (x, 5, 2), (x + dx, 13, 2), OAK, 2)
    for y, c in enumerate((CEDAR, HONEY, CEDAR, HONEY, CEDAR, OAK, HONEY)):
        m.box("back", -7, 18, 12 + 4*y, 15 + 4*y, 0, 2, c)
        m.box("back", -7, 18, 12 + 4*y, 12 + 4*y, 0, 2, OAK)
    for y in (11, 39):
        m.box("frame", -12, 23, y, y + 1, -1, 3, OAK)
        m.box("frame", -12, 23, y + 1, y + 1, -2, 3, HONEY)
    # Map face spans x [-6,14), y [17,36) at z = -3. Keep pins off the drawable area.
    m.box("map", -7, 14, 16, 36, -1, -1, BARK)
    m.box("map", -7, 14, 16, 36, -2, -2, BISCUIT)
    m.box("map", -6, 13, 17, 35, -3, -2, MILK)
    for x in (-7, 14):
        for y in (16, 36):
            m.put("map", x, y, -3, BRASS)
    for x, y, w, h, paper, pin in ((15, 29, 6, 7, CREAM, RED), (16, 22, 5, 5, LEAF, GOLD),
                                  (15, 15, 6, 5, THREAD, SEA), (6, 13, 6, 3, CREAM, RED)):
        for row in range(h):
            shift = int(row < h // 2)
            m.box("scraps", x + shift, x + w - 1 + shift, y + row, y + row, -2, -1, paper)
        m.put("scraps", x + w, y, -2, BISCUIT)
        m.put("scraps", x + w//2, y + h - 1, -3, pin)
        if h > 4:
            m.box("scraps", x + 2, x + w - 2, y + 2, y + 2, -2, -2, MOSS if paper == LEAF else HIDE)


def shingles(m):
    # Short saddle roof. Stagger the tiles on both pitches and round their ends.
    for x in range(-13, 26):
        for z in range(-6, 8):
            d = min(abs(z), abs(z - 1))
            h = 46 - d
            row = d // 3
            tile, u = divmod(x + 13 + 3*(row % 2), 6)
            c = (SAGE, MOSS, SAGE, LEAF, MOSS)[(tile + 2*row) % 5]
            m.put("roof", x, h - 2, z, BARK)
            m.put("roof", x, h - 1, z, PINE)
            if u != 0 or d % 3 != 2:
                m.put("roof", x, h, z, c if u else MOSS)
            if d == 6 and u not in (0, 5):
                m.put("roof", x, h - 1, z, c)
                m.put("roof", x, h, z, LEAF)
    m.box("ridge", -13, 25, 46, 47, 0, 1, RUST)
    m.box("ridge", -13, 25, 47, 47, 0, 1, HIDE)
    for x in (-12, 0, 12, 24):
        m.box("ridge", x, x, 46, 47, -1, 2, BRASS)


def hanging_scale(m):
    # Screen right when looking at the -Z face is -X.
    m.box("arm", -21, -9, 40, 41, -2, 0, IRON)
    m.box("arm", -21, -9, 42, 42, -2, 0, TIN)
    m.line("arm", (-11, 35, -1), (-16, 40, -1), IRON, 2)
    for x in (-20, -14, -10):
        m.put("arm", x, 41, -3, BRASS)
    m.box("arm", -20, -19, 37, 39, -2, -1, BRONZE)
    # Enamel dial with a brass bezel and a sweep of calibration marks.
    for r, z, color in ((6.5, -2, BRONZE), (6.4, -3, BRASS), (5.15, -3, MILK)):
        disc(m, "scale", -19.5, 32.5, r, z, z, color)
    disc(m, "scale", -19.5, 32.5, 6.5, -1, 1, IRON)
    disc(m, "scale", -19.5, 32.5, 4.6, 2, 2, TIN)
    disc(m, "scale", -19.5, 32.5, 2, 3, 3, BRONZE)
    for dx, dy in ((-4, 0), (-3, 3), (0, 4), (3, 3), (4, 0)):
        m.put("scale", -20 + dx, 32 + dy, -3, INK)
    m.line("scale", (-19.5, 31.5, -3), (-21.5, 35.5, -3), RED)
    m.put("scale", -20, 31, -4, IRON)
    m.box("scale", -21, -19, 29, 29, -3, -3, BISCUIT)
    # Swivel and forged J-hook, open towards the post.
    m.box("hook", -21, -19, 25, 26, -2, 0, BRONZE)
    m.box("hook", -21, -19, 25, 25, -2, 0, GOLD)
    for x0, x1, y0, y1 in ((-21, -20, 22, 24), (-22, -21, 18, 22),
                           (-21, -18, 17, 18), (-18, -17, 18, 19), (-17, -16, 19, 21)):
        m.box("hook", x0, x1, y0, y1, -2, -1, IRON)
    m.box("hook", -21, -18, 18, 18, -2, -2, TIN)
    m.put("hook", -17, 21, -2, SILVER)


def bucket(m):
    stack(m, "pail", -18, -3, 0, [(1, 4, IRON), (3, 3.7, TIN), (1, 4.1, SILVER),
                                 (3, 4.3, TIN), (1, 4.6, IRON), (1, 4.8, SILVER)])
    m.disc_y("wax", -18, -3, 3.7, 9, JAM)
    m.disc_y("emit_wax", -18, -3, 2.4, 9, AMBER)
    for x, low in ((-20, 8), (-19, 5), (-18, 7)):
        m.box("wax", x, x, low, 9, -8, -6, ORANGE)
    m.put("emit_wax", -19, 9, -7, LEMON)
    for x, step in ((-23, 1), (-14, -1)):
        m.box("bail", x, x, 7, 10, -3, -2, IRON)
        m.put("bail", x, 7, -4, BRASS)
        m.box("bail", x, x + step, 10, 11, -2, -2, IRON)
        m.box("bail", x + step, x + 2*step, 11, 12, -2, -2, IRON)
    m.box("bail", -21, -16, 12, 12, -2, -2, IRON)
    m.box("bail", -20, -17, 13, 13, -2, -2, HIDE)


def claim_board() -> Model:
    m = Model("claim_board")
    noticeboard(m)
    shingles(m)
    hanging_scale(m)
    bucket(m)
    return m


def claim_stake() -> Model:
    m = Model("claim_stake")
    timber(m, 3, 0, 30)
    # Wedges and a sloping heel brace the timber against the pull of the flag.
    for x, z, h in ((0, -1, 7), (5, -1, 5), (2, -4, 4)):
        m.box("wedges", x, x + 1, 0, h, z, z + 1, OAK)
        m.box("wedges", x, x + 1, h, h, z, z + 1, HONEY)
    for z in range(2, 7):
        m.box("wedges", 2, 3, 0, 8 - z, z, z, OAK)
        m.box("wedges", 2, 3, 9 - z, 9 - z, z, z, HONEY)
    m.box("wedges", 1, 4, 6, 7, -2, 1, BARK)
    # Brass cap with a rolled edge and dents left by the mallet.
    stack(m, "cap", 3, 0, 30, [(1, 3, BRONZE), (1, 3.6, BRASS),
                              (1, 3.6, GOLD), (1, 2.9, BRASS)])
    for x, z in ((1, -2), (3, 0), (4, 0), (2, 1)):
        m.put("cap", x, 33, z, GOLD)
    m.put("cap", 2, 31, -4, BRONZE)
    # The pennant ripples in depth but keeps its triangle when seen head on.
    for y in (20, 28):
        m.box("ties", 0, 5, y, y, -3, 2, RUST)
        m.box("ties", 1, 4, y, y, -3, -3, THREAD)
        m.put("ties", 0, y, -3, GOLD)
    for i, z in enumerate((-3, -3, -4, -4, -3, -2, -2, -3, -3)):
        x = 1 - i
        wave = (0, 0, 1, 1, 1, 0, 0, 1, 2)[i]
        low, high = 19 + i//2 + wave, 29 - i//2 + wave
        m.box("flag", x, x, low, high, z, z + 1, PEEL if i in (0, 5) else ORANGE)
        m.box("flag", x, x, low, low, z, z + 1, RED)
        m.box("flag", x, x, high, high, z, z + 1, AMBER)
        if i == 2:
            m.box("flag", x, x, low + 1, high - 1, z, z + 1, GOLD)
    # Blank enamel insert and two brass screws.
    m.box("plate", 1, 4, 12, 15, -4, -3, OAK)
    m.box("plate", -4, 6, 11, 16, -5, -5, BARK)
    m.box("plate", -4, 6, 11, 16, -6, -6, MOSS)
    m.box("plate", -3, 5, 12, 15, -7, -6, MILK)
    for x in (-4, 6):
        m.put("plate", x, 14, -7, GOLD)
    return m


def sighting_mark() -> Model:
    m = Model("sighting_mark")
    # Wheel centres match the rover's 1.9 m track. Flush entry, rolled stops at -Z.
    for side in (-1, 1):
        for i in range(14):
            x = side * (12 + i) - int(side < 0)
            edge = min(i, 13 - i)
            end = 35 - max(0, 2 - edge)
            m.box("rails", x, x, 0, 0, -27, end, BARK)
            for z in range(-27, end + 1):
                color = ORANGE if (z + i // 2) % 14 < 7 else MILK
                wear = (x * 23 + z * 7 + x * z + z*z) % 53
                if edge == 0:
                    color = BRASS if z in (-19, 1, 21, 31) else BRONZE
                elif wear < 4 or (edge == 1 and z % 11 < 3):
                    color = RUST if wear == 0 else BISCUIT
                m.put("rails", x, int(z <= 32), z, color)
            for z, h in enumerate((2, 3, 4, 4, 3, 2), -28):
                m.box("stops", x, x, 0, h - 1, z, z, PINE)
                m.put("stops", x, h, z, LEAF if z == -26 else SAGE)
        for z in (-25, 27):
            x = 26 if side > 0 else -27
            for j in range(6):
                w = 3 - max(0, j - 3)
                m.box("anchors", x + side*j, x + side*j, 0, 0, z - w, z + w, IRON)
            stack(m, "anchors", side * 29, z, 1, [(1, 2, BRONZE), (1, 1.5, BRASS)])
        for u in (14, 23):
            x = side * u - int(side < 0)
            m.box("stops", x - 1, x + 1, 3, 4, -25, -25, BRONZE)
            m.put("stops", x, 4, -25, GOLD)

    # Paint sits one voxel off the ground, with a broken tail and scuffed edges.
    for z in range(-20, 23):
        if z in (12, 13, 18, 19):
            continue
        half = min(10, 1 + (z + 20) * 3 // 4) if z < -6 else 3
        for x in range(-half, half):
            edge = x in (-half, half - 1) or z == -7 and abs(x + .5) > 3
            color = ORANGE if edge else MILK
            m.put("arrow", x, 0, z, BISCUIT if (x*7 - z*3) % 37 == 0 else color)

    stack(m, "post", 23, -32, 0, [(2, 4, IRON), (1, 4, BRASS), (8, 2.5, MOSS),
                                  (2, 3, BRONZE), (6, 2.5, SAGE)])
    m.box("plate", 14, 31, 13, 21, -30, -29, PINE)
    m.box("plate", 15, 30, 14, 20, -28, -28, MILK)
    for x in (14, 31):
        m.put("plate", x, 17, -28, GOLD)
    return m


def check_post() -> Model:
    m = Model("check_post")
    stack(m, "concrete", 0, 0, 0, [(1, 6.2, TIN), (4, 6.2, "#B0A49F"), (1, 5.5, SILVER)])
    for x, z in ((-4, -3), (-3, 3), (3, -4), (3, 2)):
        m.put("concrete", x, 6, z, IRON)
    stack(m, "rod", 0, 0, 6, [(2, 4, IRON), (1, 3.5, BRASS), (2, 3, BRONZE)]
          + [(4, 2.2, c) for c in (INK, MILK, ORANGE, MILK, INK, MILK, ORANGE)]
          + [(1, 3, BRASS), (3, 2.5, INK)])
    # A recessed enamel bullseye in a brass bezel, with a dark back.
    for r, z0, z1, c in ((4, -3, -2, MOSS), (6.1, -1, 0, BRONZE), (6.1, 1, 2, BRASS),
                         (5, 2, 2, INK), (3.6, 2, 2, MILK), (2, 2, 2, RED)):
        disc(m, "target", 0, 46, r, z0, z1, c)
    for x in range(-6, 6):
        for y in range(40, 52):
            if 5 < hypot(x + .5, y - 45.5) <= 6.1:
                m.put("target", x, y, 3, GOLD if y >= 49 else BRASS)
    return m


def patch_sign() -> Model:
    m = Model("patch_sign")
    # The lower timber bows left, then a lashed extension leans into the wind.
    for y in range(81):
        x = -(min(y, 24) // 6) + max(0, y - 30) // 3
        m.box("pole", x - 2, x + 1, y, y, -1, 2, CEDAR)
        m.box("pole", x - 2, x - 2, y, y, -1, 2, OAK)
        m.put("pole", x, y, -1, HONEY)
        if y in (9, 10, 48, 50, 51):
            m.box("lashings", x - 3, x + 2, y, y, -2, 3, BISCUIT if y % 2 else HIDE)
    stack(m, "shoe", 0, 0, 0, [(2, 5.7, IRON), (4, 5, MOSS), (1, 5, LEAF), (1, 4, BRONZE)])
    stack(m, "cap", 12, 1, 80, [(1, 3, BRONZE), (2, 3.2, BRASS), (1, 2.2, GOLD)])
    for y, x in ((60, 6), (76, 11)):
        m.box("ties", x - 3, x + 2, y, y + 1, -3, 3, BARK)
        m.put("ties", x, y + 1, -3, GOLD)
    # A broad waving fly, torn into unequal tails. The sun catches the top hem.
    for row, tear in enumerate((0, 1, 3, 6, 3, 2, 2, 1, 0, 2, 4, 7, 5, 4, 3, 2, 3, 1, 0, 0)):
        for x in range(-16 + tear, 5 + row // 3):
            y = 58 + row + round(2 * sin((x + 5) / 4))
            z = round(2 * sin(x / 3)) - 1
            color = PEEL if z > -1 else ORANGE if z > -3 else JAM
            if row == 19:
                color = AMBER
            elif row == 0:
                color = RED
            elif x == 2 + row // 3:
                color = THREAD
            m.box("flag", x, x, y, y, z, z + 1, color)
            if -6 <= x <= 0 and 4 <= row <= 9:
                stitch = (x in (-6, 0) and row % 2) or (row in (4, 9) and x % 2)
                m.put("patch", x, y, z - 1, MILK if stitch else HIDE)

    # A clear, flat panel on the -Z side. Keep grain and nails on the surround.
    for y in (28, 34, 40):
        m.box("board", -16, 15, y, y + 5, -5, -2, HONEY)
        m.box("board", -16, 15, y, y, -5, -2, OAK)
        for x in (-16, 14):
            m.box("board", x, x + 1, y + 1, y + 5, -6, -5, CEDAR)
            m.put("board", x + 1, y + 3, -6, BRASS)
    m.box("board", -14, 13, 30, 43, -6, -6, GRAIN)
    for x, y, width in ((-13, 44, 6), (-9, 45, 5), (5, 45, 7), (2, 29, 5), (-8, 29, 3)):
        m.box("board", x, x + width, y, y, -5, -5, CEDAR)
    for x, y in ((-16, 28), (14, 45), (13, 28), (-14, 45)):
        m.clear_box(x, x + 2, y, y, -6, -2)
    return m


def preview_sheet(models):
    from PIL import Image, ImageDraw, ImageFont

    views = (("Roz’s rover", 980, 36, 35), ("Claim board", 780, -14, 17), ("Claim stake", 470, -20, 19),
             ("Sighting mark", 1100, 157, 49), ("Check post", 470, 160, 12), ("Patch sign", 660, -17, 11))
    sheet = Image.new("RGB", (2254, 1666), "#FFF6E9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=32)
    for i, (model, (title, width, yaw, tilt)) in enumerate(zip(models, views)):
        if i % 3 == 0:
            left = 6
        top = i // 3 * 830
        sheet.paste(preview(model, width, 760, yaw, tilt), (left, top + 6))
        draw.text((left + 18, top + 780), title, fill=BARK, font=font)
        left += width + 6
    sheet.save(Path(__file__).parent / "sheets" / "marmalade.png")


if __name__ == "__main__":
    models = (marmalade_rover(), claim_board(), claim_stake(), sighting_mark(), check_post(), patch_sign())
    out, explicit, _ = parse_out_arg(None, OUT, ("--preview",))
    out, explicit, rest = bm.parse_out_arg(None, OUT, ("--preview",))
    for model in models:
        if skip_contracted(model.name, bm.skip_contracted(model.name, out, explicit):
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, model.size())
    if "--preview" in rest:
        preview_sheet(models)
