"""Regenerates tools/voxgen/sheets_cute/*.txt (Lane 358 cute creatures) from rounded shapes.

Drawn at 0.05 m voxels (double the shipped 0.1 m) so the bodies read round; the builder
writes the GLBs at half scale so every creature keeps the shipped world size and the
0.1 model scale.  The sheets are the source of truth and can be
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
