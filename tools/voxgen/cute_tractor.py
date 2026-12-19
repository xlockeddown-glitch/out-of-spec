"""Toy rover, in the same 10 cm grid as the production tractor.

Front is -Z (build_models.tractor, rover_controller forward = -basis.z).
The gameplay camera sits at the rear-right and above (iso yaw 45, pitch -35),
so it sees +Y, +X and +Z. The face is a pair of domes on the hood top, aimed
up and toward that camera, not a grille on the hidden -Z nose.
"""
import math

import build_models as bm
from voxlib import Model

ORANGE, GOLD, INK = "#FF8748", "#FFC857", "#22263A"
TYRE, HUB, HUB_LIT, CREAM = "#303447", "#E4EBF3", "#F7F8F4", "#FFF5DF"
GLASS = "#408992"


def _squircle(x: int, z: int, hx: float, z0: float, z1: float) -> bool:
    zmid = (z0 + z1) * 0.5
    zrad = max((z1 - z0) * 0.5, 0.5)
    nx = (x + 0.5) / hx
    nz = (z + 0.5 - zmid) / zrad
    return nx * nx * nx * nx + nz * nz * nz * nz <= 1.0


def _fill(m: Model, y: int, hx: float, z0: float, z1: float, color: str) -> None:
    for x in range(math.floor(-hx - 1), math.ceil(hx + 1)):
        for z in range(math.floor(z0 - 1), math.ceil(z1 + 1)):
            if not _squircle(x, z, hx, z0, z1):
                continue
            # Dish, post and hitch stay where the production model put them.
            if y >= 15 and z > 0 and (x, y, z) in m.voxels:
                continue
            m.put("body", x, y, z, color)


def _dome_eye(m: Model, cx: float, cy: float, cz: float) -> None:
    """Raised lens: cream ring, ink pupil, one white catchlight. Diameter ~4.5."""
    radius = 2.25
    # Toward the iso camera (+X right, +Y up, +Z rear).
    aim = (0.48, 0.74, 0.47)
    norm = math.sqrt(sum(v * v for v in aim))
    aim = tuple(v / norm for v in aim)
    # Horizontal axis across the eye, then the eye's up axis.
    ux, uy, uz = -aim[2], 0.0, aim[0]
    ul = math.sqrt(ux * ux + uz * uz)
    u = (ux / ul, uy / ul, uz / ul)
    v = (
        u[1] * aim[2] - u[2] * aim[1],
        u[2] * aim[0] - u[0] * aim[2],
        u[0] * aim[1] - u[1] * aim[0],
    )
    pupil: list[tuple[tuple[int, int, int], float]] = []
    for x in range(math.floor(cx - radius), math.ceil(cx + radius) + 1):
        for y in range(math.floor(cy - radius), math.ceil(cy + radius) + 1):
            for z in range(math.floor(cz - radius), math.ceil(cz + radius) + 1):
                offset = (x + 0.5 - cx, y + 0.5 - cy, z + 0.5 - cz)
                dist = math.sqrt(sum(p * p for p in offset))
                if dist > radius or dist < 1e-4:
                    continue
                facing = sum(offset[i] * aim[i] for i in range(3)) / dist
                # Back of the dome stays orange so the bump reads as hood.
                if facing < 0.18:
                    m.put("body", x, y, z, ORANGE)
                    continue
                pu = sum(offset[i] * u[i] for i in range(3))
                pv = sum(offset[i] * v[i] for i in range(3))
                if math.hypot(pu, pv) <= 1.05:
                    m.put("lenses", x, y, z, INK)
                    pupil.append(((x, y, z), pv + 0.35 * pu))
                else:
                    m.put("lenses", x, y, z, CREAM)
    if pupil:
        spot = max(pupil, key=lambda item: item[1])[0]
        m.put("lenses", spot[0], spot[1], spot[2], "#FFFFFF")


def _wheel(m: Model, side: int, outer: int, cy: float, cz: float, radius: float, hub: float) -> None:
    def lateral(i: int) -> int:
        return i if side > 0 else -i - 1

    inner, edge = lateral(5), lateral(outer - 1)
    m.disc_x("wheels", min(inner, edge), max(inner, edge), cy, cz, radius, TYRE)
    # Outer slice is the full disc the iso camera sees, not a small cap on a block.
    m.disc_x("wheels", lateral(outer), lateral(outer), cy, cz, radius - 0.2, TYRE)
    m.disc_x("wheels", lateral(outer), lateral(outer), cy, cz, hub, HUB)
    m.disc_x("wheels", lateral(outer), lateral(outer), cy, cz, hub * 0.48, HUB_LIT)
    m.disc_x("wheels", lateral(outer), lateral(outer), cy, cz, max(0.55, hub * 0.18), GOLD)


def _track(m: Model, side: int) -> None:
    def lateral(i: int) -> int:
        return i if side > 0 else -i - 1

    def stadium(y: int, z: int, r: float) -> bool:
        dy = y + 0.5 - 4.3
        for cz in (-7.2, 7.2):
            if dy * dy + (z + 0.5 - cz) ** 2 <= r * r:
                return True
        return -7.2 <= z + 0.5 <= 7.2 and abs(dy) <= r

    for i in range(5, 11):
        radius = 4.15 if i == 10 else 4.55
        for y in range(0, 10):
            for z in range(-11, 12):
                if stadium(y, z, radius):
                    m.put("wheels", lateral(i), y, z, TYRE)
    for cy, cz, hub in ((4.3, 7.2, 2.15), (4.3, -7.2, 1.75), (3.4, 0.0, 1.25)):
        m.disc_x("wheels", lateral(10), lateral(10), cy, cz, hub, HUB)
        m.disc_x("wheels", lateral(10), lateral(10), cy, cz, hub * 0.42, HUB_LIT)


def tractor(wide: bool) -> Model:
    # Keep the uplink dish, its post and the hitch. Front of the model is -Z.
    m = bm.tractor(wide)
    m.voxels = {p: v for p, v in m.voxels.items()
                if (p[1] >= 15 and p[2] > 0) or p[2] == 12}
    m.border_protect.add(("lenses", None))
    m.glass_parts.add("glass")

    # Loaf body. Corners are a squircle so the roof and bonnet aren't slabs.
    # The cab sits back at +Z; the hood top (toward -Z) is what the camera looks down on.
    for y, hx, z0, z1, color in (
        (3, 3.3, -7, 6, GOLD),
        (4, 4.3, -10, 8, GOLD),
        (5, 4.8, -11, 9, GOLD),
        (6, 5.0, -12, 10, ORANGE),
        (7, 5.0, -12, 10, ORANGE),
        (8, 4.9, -11, 9, ORANGE),
        (9, 4.7, -10, 8, ORANGE),
        (10, 4.4, -9, 7, ORANGE),
        (11, 4.0, -8, 5, ORANGE),
        (12, 3.5, -6, 4, ORANGE),
        (13, 4.4, 1, 8, ORANGE),
        (14, 3.8, 2, 7, ORANGE),
    ):
        _fill(m, y, hx, z0, z1, color)
    for x in range(-4, 4):
        if not _squircle(x, 0, 4.2, -1, 7):
            continue
        for y in range(10, 14):
            for z in range(0, 7):
                if _squircle(x, z, 4.0, 0, 6):
                    m.put("glass", x, y, z, GLASS)
    m.box("emit_beacon", -1, 0, 16, 16, -1, 0, bm.TEAL)

    for side in (-1, 1):
        if wide:
            _track(m, side)
        else:
            _wheel(m, side, 7, 5.15, 6.3, 5.15, 2.7)
            _wheel(m, side, 6, 3.45, -8.2, 3.45, 1.85)

    # Domes on the top-front of the hood, high enough to clear the set-back cab.
    for cx in (-2.15, 2.15):
        _dome_eye(m, cx, 12.15, -6.4)
    # Smile on the hood top, closer to the camera than the eyes (+Z, lower on screen).
    for x in range(-3, 3):
        droop = 1 if abs(x) <= 1 else 0
        for y, z in ((12, -4 + droop), (13, -4 + droop)):
            pos = (x, y, z)
            if pos not in m.voxels or m.voxels[pos][0] != "lenses":
                m.put("body", x, y, z, INK)
    # Short curve on the right flank (+X), the side the iso camera sees.
    for z, y in ((-7, 11), (-6, 10), (-5, 10), (-4, 11)):
        if (4, y, z) not in m.voxels or m.voxels[(4, y, z)][0] != "lenses":
            m.put("body", 4, y, z, INK)
    for x in (-3, 2):
        m.put("emit_headlights", x, 6, -12, bm.AMBER)
    return m
