"""Regenerates tools/voxgen/sheets_cute/*.txt (Lane 358 cute creatures) from rounded shapes.

Drawn at 0.05 m voxels (double the shipped 0.1 m) so the bodies read round; the builder
writes the GLBs at half scale so every creature keeps the shipped world size and the
0.1 model_scale in data/animals.json.  The sheets are the source of truth and can be
hand-edited; this script only makes the first draft.
Usage: python tools/voxgen/gen_cute_sheets.py [out_dir]
"""
import sys
from pathlib import Path

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent / "sheets_cute"
INK_C, HI_C, BLUSH_C = "#303447", "#FFF3DC", "#F2A3A0"
INK, HI, BLUSH = "I1", "W1", "P1"


class G:
    def __init__(s, name, w, d, h, pal, desc):
        s.name, s.w, s.d, s.h, s.pal, s.desc, s.c = name, w, d, h, pal, desc, {}

    def ell(s, c, r, tok):
        """Fills an ellipsoid; tok is a token or fn(x, y, z) -> token or None (keep)."""
        for x in range(s.w):
            for y in range(s.d):
                for z in range(s.h):
                    if ((x + .5 - c[0]) / r[0]) ** 2 + ((y + .5 - c[1]) / r[1]) ** 2 + ((z + .5 - c[2]) / r[2]) ** 2 <= 1.0:
                        t = tok(x, y, z) if callable(tok) else tok
                        if t:
                            s.c[(x, y, z)] = t

    def tiers(s, cx, cy, base, profiles, token):
        """Stack oval sections, sharing a contour across adjacent layers."""
        for height, rx, ry in profiles:
            for x in range(s.w):
                for y in range(s.d):
                    if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                        for z in range(base, base + height):
                            s.c[x, y, z] = token
            base += height

    def front(s, x, z):
        ys = [y for (xx, y, zz) in s.c if xx == x and zz == z]
        return min(ys) if ys else None

    def face(s, x, z, t):
        y = s.front(x, z)
        if y is not None:
            s.c[(x, y, z)] = t

    def eye(s, x, z):
        """2 wide x 3 tall ink eye with a cream highlight in the top-left voxel."""
        for dx in (0, 1):
            for dz in (0, 1, 2):
                s.face(x + dx, z + dz, INK)
        s.face(x, z + 2, HI)

    def cheek(s, x, z):
        for dx in (0, 1):
            s.face(x + dx, z, BLUSH)

    def write(s, notes=None):
        s.pal = {**s.pal, "I1": INK_C, "W1": HI_C, "P1": BLUSH_C}
        pal = ", ".join(k + " = " + v for k, v in s.pal.items())
        L = [f"{s.name} - {s.w} x {s.d} x {s.h} ({s.desc}).",
             "X: left to right, Y: rear (+Y) to front (-Y), first row = highest Y.",
             "Palette: " + pal, "", ""]
        for z in range(s.h):
            L.append(f"Z = {z}")
            for y in range(s.d - 1, -1, -1):
                L.append(f"Y={y:02d}  " + " ".join(f"{s.c.get((x, y, z), '..'):2}" for x in range(s.w)))
            L.append("")
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / f"{s.name}.txt").write_text("\n".join(L), encoding="utf-8")
        print(s.name, s.w, s.d, s.h, len(s.c), sorted(set(s.c.values())))


DESC = "cute redraw at 0.05 m voxels, Lane 358"

# ---------------- hen
g = G("dome_hen", 14, 15, 17, dict(R1="#D07040", R2="#9A5230", C1="#F6E8CC", K1="#E0544E", B1="#EDB142"), DESC)
for fx in (4, 8):                                   # stubby feet
    g.ell((fx + 1, 6.5, 1.0), (1.4, 1.8, 1.0), "B1")
g.ell((7, 8.5, 6.2), (5.6, 5.4, 4.6), "R1")                                    # round body
g.ell((7, 6.3, 5.4), (3.8, 3.2, 3.2), "C1")                                    # cream belly
g.ell((3.2, 8.5, 6.8), (1.6, 3.2, 2.8), "R2")                                  # wings
g.ell((10.8, 8.5, 6.8), (1.6, 3.2, 2.8), "R2")
g.ell((7, 12.8, 9.0), (2.0, 1.8, 3.0), "R2")                                   # tail tuft
g.ell((7, 5.0, 11.2), (4.4, 3.8, 4.0), lambda x, y, z: "C1" if z < 13 else None)
g.tiers(7, 5, 13, [(1, 3.2, 2.8), (1, 2.3, 1.9)], "C1")
g.ell((7, 5.0, 15.2), (2.2, 1.7, 1.8), "K1")                                   # comb
g.ell((7, 1.4, 10.4), (1.4, 1.3, 1.0), "B1")                                   # beak
g.eye(4, 10); g.eye(9, 10)
g.cheek(3, 9); g.cheek(10, 9)
g.write()

# ---------------- rabbit
g = G("dome_rabbit", 14, 16, 24, dict(C1="#D9B67E", C2="#B48B58", B1="#F4ECDA"), DESC)
for fx in (3, 9):
    g.ell((fx + 1, 6.2, 1.3), (1.9, 2.4, 1.3), "B1")                           # front paws
    g.ell((fx + 1, 7.6, 3.4), (1.6, 2.0, 2.6), "B1")                           # forelegs join paws to chest
g.ell((7, 10, 6.0), (5.2, 5.0, 4.8), "C1")                                     # round body
g.ell((7, 7.0, 5.0), (3.0, 2.6, 3.4), "B1")                                    # chest
g.ell((3.0, 11, 4.2), (2.4, 3.0, 3.2), "C2")                                   # haunches
g.ell((11.0, 11, 4.2), (2.4, 3.0, 3.2), "C2")
g.ell((7, 14.2, 5.2), (2.3, 2.0, 2.3), "B1")                                   # cotton tail
g.ell((7, 5.6, 11.6), (4.8, 4.0, 4.2), "C1")                                   # big head
for cx in (4, 10):
    # Keep the rim continuous around the pink lining.
    g.tiers(cx, 7.5, 14, [(2, 1.6, 1.4), (6, 2.2, 1.6), (1, 1.8, 1.3), (1, 1.1, .9)], "C1")
    for z in range(16, 22):
        for x in (cx - 1, cx):
            g.face(x, z, BLUSH)
g.eye(4, 11); g.eye(9, 11)
g.cheek(3, 10); g.cheek(10, 10)
g.face(6, 10, "P1"); g.face(7, 10, "P1")                                        # nose
g.write()

# ---------------- goat
g = G("dome_goat", 18, 24, 28, dict(C1="#EBDCC2", C2="#CDBA9C", D1="#6A6670", H1="#C89E62", D2="#8A7660"), DESC)
for lx, ly in ((4, 6), (11, 6), (4, 15), (11, 15)):                             # stubby legs
    g.ell((lx + 1.5, ly + 1.5, 2.8), (2.0, 2.0, 3.0), "C2")
    g.ell((lx + 1.5, ly + 1.5, 0.9), (2.1, 2.1, 1.0), "D1")                     # hooves
g.tiers(9, 12.5, 4, [(1, 3.5, 4.5), (2, 5.5, 7), (1, 6, 7.7), (3, 6.6, 8.2), (1, 6, 7.7),
                     (2, 5.5, 7), (1, 3.5, 4.5)], "C1")
g.ell((9, 20.2, 10.4), (2.0, 2.0, 2.2), "C1")                                  # tail tuft
g.ell((9, 6.0, 17.6), (5.8, 5.0, 5.2), "C1")                                   # big head
g.ell((9, 2.0, 15.8), (3.0, 2.6, 2.6), "C2")                                   # muzzle
g.ell((9, 3.4, 11.4), (1.6, 1.4, 2.8), "D2")                                   # beard
g.ell((9, 3.6, 9.8), (1.0, 1.0, 1.4), "D2")
for hx, s_ in ((4.4, -1), (13.6, 1)):                                           # horns swept back in a smooth arc
    for k in range(9):                                                         # tapering arc, small steps
        t = k / 8.0
        r = 2.0 - 1.2 * t
        g.ell((hx - s_ * 0.5 * t, 7.4 + 5.2 * t, 22.2 + 2.2 * (1 - (2 * t - 1) ** 2) * 0.6 + 0.4 * t), (r, r, r), "H1")
for ex, s_ in ((2.0, -1), (16.0, 1)):                                            # floppy ears
    g.ell((ex, 7.0, 18.2), (1.3, 2.4, 1.7), "C2")
g.eye(5, 17); g.eye(11, 17)
g.cheek(4, 15); g.cheek(12, 15)
g.face(8, 15, INK); g.face(9, 15, INK)                                          # nose
g.write()

# ---------------- tarantulas (friendly round fuzzballs on chunky banded legs)
def spider(name, body, body2, tip, stripe=None, fluffy=False, heavy=False, knee=None, wide=1.0):
    pal = dict(B1=body, B2=body2, E2=tip, C1="#F6E8CC", K1=knee or body2)
    g = G(name, 17, 17, 9, pal, DESC)
    def abd(x, y, z):
        if stripe and abs(x + .5 - 8.5) < 1.1 and z > 5.2 and y > 9:
            return "E2"
        return "B1"
    if stripe:
        g.ell((8.5, 11.8, 5.2), (4.3, 5.1, 3.8), abd)
    elif heavy:
        g.tiers(8.5, 11, 1, [(1, 4, 4), (4, 6, 5.8), (2, 5.3, 5.2), (1, 3.8, 3.8)], "B1")
    else:
        g.ell((8.5, 11.4, 4.8), (4.8, 4.8, 3.4), abd)
    if fluffy:
        # Overlapping curls break the skyline in broad copper scallops.
        for dx, y, z in ((0, 14, 7), (-3, 13, 7), (3, 13, 7),
                         (-4, 10, 6), (4, 10, 6), (0, 10, 7)):
            g.ell((8.5 + dx, y, z), (2.3, 2.2, 2.1), "K1")
    g.ell((8.5, 5.8, 4.4), (4.0, 3.6, 3.0), "B2")
    for side in (-1, 1):
        for i, ly in enumerate((4.2, 6.8, 9.6, 12.4)):
            sp = 0.6 * (1 if i in (1, 2) else 0)
            yo = (-2.2, -0.8, 0.8, 2.2)[i] * wide                              # feet fan out front and back
            if heavy:
                g.ell((8.5 + side * 6.2, ly + yo * .7, 3.6), (2.1, 1.24, 2.6), "B1")
                g.ell((8.5 + side * 7, ly + yo, 1.2), (1.6, 1.2, 1.3), "B2")
                g.ell((8.5 + side * 6.4, ly + yo * .7, 5.5), (1.4, 1, .7), "E2")
                continue
            if fluffy:
                g.ell((8.5 + side * 6.5, ly + yo * .65, 6.3), (2, 1.6, 1.9), "K1")
            g.ell((8.5 + side * 4.2, ly, 5.2), (1.9, 1.3, 1.3), "B2")
            g.ell((8.5 + side * (6.0 + sp), ly + yo * 0.5, 6.0), (1.5, 1.3, 1.3), "K1")
            g.ell((8.5 + side * (7.2 + sp), ly + yo, 3.4), (1.2, 1.2, 2.4), "B2")
            g.ell((8.5 + side * (7.4 + sp), ly + yo, 1.0), (1.3, 1.3, 1.1), "E2")
    g.eye(5, 4); g.eye(10, 4)
    g.cheek(4, 3); g.cheek(11, 3)
    g.write()


spider("live_tarantula", "#5A4030", "#7E5A42", "#E5B45E", stripe=True, wide=1.3)
spider("curlyhair", "#4A2E20", "#6A4430", "#D4A359", fluffy=True, knee="#A56A40", wide=1.3)
spider("mexican_redknee", "#3E3A42", "#5C5254", "#D8B794", knee="#D44E1C", wide=1.3)
spider("brazilian_black", "#202338", "#414964", "#596888", heavy=True, wide=1.3)

# ---------------- Cobalt Sentinel rig parts (drawn at 2x; the builder bakes vertices to half, so GLB units match the shipped parts and the rig's VOXEL_M scale applies unchanged)
cobalt = dict(B1="#193E81", B2="#3377CE", H1="#46F5EF", F1="#243153")
g = G("cobalt_body", 16, 24, 10, cobalt, DESC)
g.ell((8, 14, 4.6), (7.4, 9.8, 4.6), lambda x, y, z: "B2" if z >= 6 else "B1")
g.tiers(8, 5, 1, [(1, 4, 4), (5, 5.6, 5), (1, 5, 4), (1, 4, 3)], "B2")
for x in (5, 9):
    g.eye(x, 4)
    for dx in (0, 1):
        g.face(x + dx, 7, "H1")
g.write()
g = G("cobalt_leg", 12, 4, 8, cobalt, DESC)
for t_, (x, z, r) in enumerate(((1.8, 3.4, 1.8), (3.6, 5.2, 1.8), (6.2, 5.8, 1.7), (8.6, 4.2, 1.5), (10.0, 2.2, 1.3))):
    g.ell((x, 2.0, z), (r, 1.8, r), ("B2", "B2", "H1", "B1", "B1")[t_])
g.ell((10.3, 2.0, 1.0), (1.4, 1.8, 1.1), "F1")
g.write()
