"""Toy rover as a smooth mesh, in the production tractor's 10 cm voxel units.

Round 3 built this from bevelled voxels and the bonnet read as a staircase, so the
shell is now parametric (cute_mesh_glb): a rounded loaf body, a set-back cab with a
teal window band, round tyres with light hubs and two big lens eyes on the hood.

Front is -Z (build_models.tractor, rover_controller forward = -basis.z). The
gameplay camera sits at the rear-right and above (iso yaw 45, pitch -35), so it
sees +Y, +X and +Z: the eyes sit on the hood top with their pupils turned up
toward it, the smile and cheeks between the eyes and the cab.

Kept from the production model: the pivot (ground at y = 0, centred on x), the
uplink dish at the Rover/Antenna marker, and the part names the game uses
(emit_headlights for RoverLights, emit_beacon, emit_roof_lights on the wide one).
The detached rear hitch block and the hood-top instruments are gone.
"""
import math

import numpy as np

import build_models as bm
from cute_mesh_glb import MeshModel, Y_TO_X, rotation_to, sphere, superquadric, tube

ORANGE, GOLD = "#FF8748", "#FFC857"
TYRE, HUB, HUB_LIT = "#303447", "#E4EBF3", "#F7F8F4"
WINDOW, POST, DISH = "#408992", "#4A5068", "#AEB9CC"
SCLERA, PUPIL, SPARK = "#FFFDF7", "#15161F", "#FFFFFF"
MOUTH, CHEEK = "#2A1E2A", "#FF9E9E"

# (center, radii, e1, e2) of the shells other parts sit on.
BODY = ((0.0, 7.2, -1.2), (5.0, 3.4, 10.8), 0.5, 0.45)
ROOF = ((0.0, 13.6, 5.0), (4.8, 0.75, 4.3), 0.5, 0.45)
# Toward the iso camera, tipped up so the eyes look up at the player.
LOOK = np.array([0.52, 0.68, 0.52]) / np.linalg.norm([0.52, 0.68, 0.52])
DISH_CENTER = (2.5, 17.5, 4.5)  # Rover/Antenna marker in the scenes
DISH_NORMAL = (-0.25, 1.0, -0.55)


def _top(shell, x: float, z: float) -> float:
    """Height of an axis-aligned superquadric's upper surface over (x, z)."""
    (cx, cy, cz), (rx, ry, rz), e1, e2 = shell
    across = (abs((x - cx) / rx) ** (2 / e2) + abs((z - cz) / rz) ** (2 / e2)) ** (e2 / e1)
    return cy + ry * max(0.0, 1.0 - across) ** (e1 / 2)


def _shell(m: MeshModel, part: str, color: str, shell, lat: int = 28, lon: int = 48) -> None:
    center, radii, e1, e2 = shell
    m.add(part, color, superquadric(center, radii, e1, e2, None, lat, lon))


def _eye(m: MeshModel, cx: float, cz: float, radius: float) -> None:
    cy = _top(BODY, cx, cz) + 0.9
    center = np.array([cx, cy, cz])
    m.add("lenses", SCLERA, sphere(center, radius, 14, 22))
    pupil_r = radius * 0.56
    pupil = center + LOOK * (radius - pupil_r * 0.55)
    m.add("lenses", PUPIL, superquadric(pupil, (pupil_r, pupil_r * 0.75, pupil_r), 1.0, 1.0,
                                        rotation_to(LOOK), 8, 16))
    # Catchlight up and to the left of the pupil, as the sun sees it.
    side = np.cross(LOOK, [0.0, 1.0, 0.0])
    side /= np.linalg.norm(side)
    up = np.cross(side, LOOK)
    spark_dir = LOOK + up * 0.45 - side * 0.35
    spark_dir /= np.linalg.norm(spark_dir)
    m.add("lenses", SPARK, sphere(pupil + spark_dir * pupil_r * 0.82, radius * 0.17, 4, 8))


def _wheel(m: MeshModel, x: float, cy: float, cz: float, radius: float, half_width: float, hub: float) -> None:
    out = math.copysign(1.0, x)
    m.add("wheels", TYRE, superquadric((x, cy, cz), (radius, half_width, radius), 0.25, 1.0, Y_TO_X, 10, 28))
    face = x + out * half_width
    m.add("wheels", HUB, superquadric((face - out * 0.15, cy, cz), (hub, 0.4, hub), 0.6, 1.0, Y_TO_X, 6, 20))
    m.add("wheels", HUB_LIT, superquadric((face + out * 0.2, cy, cz), (hub * 0.45, 0.25, hub * 0.45),
                                          0.7, 1.0, Y_TO_X, 4, 14))
    m.add("wheels", GOLD, sphere((face + out * 0.4, cy, cz), max(0.35, hub * 0.16), 4, 8))


def _track(m: MeshModel, side: int) -> None:
    x = 7.5 * side
    m.add("wheels", TYRE, superquadric((x, 4.3, 0.0), (4.3, 2.5, 11.3), 0.2, 0.35, Y_TO_X, 10, 40))
    face = x + 2.5 * side
    for cy, cz, hub in ((4.3, 7.2, 2.15), (4.3, -7.2, 1.75), (3.4, 0.0, 1.25)):
        m.add("wheels", HUB, superquadric((face - side * 0.15, cy, cz), (hub, 0.35, hub), 0.6, 1.0, Y_TO_X, 6, 16))
        m.add("wheels", HUB_LIT, superquadric((face + side * 0.15, cy, cz), (hub * 0.42, 0.2, hub * 0.42),
                                              0.7, 1.0, Y_TO_X, 4, 12))


def tractor(wide: bool) -> MeshModel:
    m = MeshModel("tractor_wide" if wide else "tractor")

    # Loaf body with a gold skirt peeking out low, a set-back cab and its roof cap.
    _shell(m, "body", ORANGE, BODY, 20, 36)
    _shell(m, "body", GOLD, ((0.0, 4.9, -1.2), (5.25, 1.3, 11.0), 0.6, 0.45), 10, 32)
    _shell(m, "body", ORANGE, ((0.0, 11.0, 5.0), (4.5, 2.8, 3.9), 0.45, 0.5), 14, 32)
    _shell(m, "windows", WINDOW, ((0.0, 11.8, 5.0), (4.65, 1.25, 4.05), 0.3, 0.5), 10, 32)
    _shell(m, "body", ORANGE, ROOF, 12, 32)

    for side in (-1, 1):
        if wide:
            _track(m, side)
        else:
            _wheel(m, 6.5 * side, 5.2, 6.3, 5.2, 1.5, 2.7)
            _wheel(m, 6.0 * side, 3.5, -8.2, 3.5, 1.25, 1.85)

    # Face on the hood top. Eyes ~43 % of the body width each.
    for cx in (-2.45, 2.45):
        _eye(m, cx, -6.0, 2.15)
    smile = []
    for i in range(13):
        x = -1.6 + 3.2 * i / 12
        z = -2.9 + 0.6 * (1.0 - (x / 1.6) ** 2)
        smile.append((x, _top(BODY, x, z) + 0.05, z))
    m.add("face", MOUTH, tube(smile, 0.36, 8))
    for cx in (-3.5, 3.5):
        cz = -3.0
        m.add("face", CHEEK, superquadric((cx, _top(BODY, cx, cz) - 0.05, cz), (0.95, 0.28, 0.75), 1.0, 1.0, None, 6, 12))

    # Lamps on the nose; RoverLights toggles this part by name.
    for cx in (-3.0, 3.0):
        m.add("emit_headlights", bm.AMBER, superquadric((cx, 7.6, -11.5), (0.95, 0.95, 0.55), 1.0, 1.0, None, 6, 12))

    # Uplink dish on its post at the Antenna marker, beacon at the back-left of the roof.
    roof_y = _top(ROOF, DISH_CENTER[0], DISH_CENTER[2])
    normal = np.array(DISH_NORMAL) / np.linalg.norm(DISH_NORMAL)
    centre = np.array(DISH_CENTER)
    # The post ends inside the dish, and the receiver sits on a short stalk that
    # starts inside the dish too, so nothing floats.
    post_top = centre - normal * 0.1
    m.add("body", POST, tube([(DISH_CENTER[0], roof_y - 0.3, DISH_CENTER[2]), tuple(post_top)], 0.35, 8))
    m.add("body", DISH, superquadric(DISH_CENTER, (2.0, 0.3, 2.0), 1.0, 1.0, rotation_to(normal), 6, 20))
    m.add("body", POST, tube([tuple(centre), tuple(centre + normal * 0.6)], 0.14, 6))
    m.add("body", POST, sphere(centre + normal * 0.75, 0.3, 6, 10))
    m.add("emit_beacon", bm.TEAL, sphere((-2.6, _top(ROOF, -2.6, 6.6) + 0.2, 6.6), 0.75, 8, 12))
    if wide:
        for cx in (-3.6, 3.6):
            m.add("emit_roof_lights", bm.AMBER, sphere((cx, _top(ROOF, cx, 8.0), 8.0), 0.55, 6, 10))
    return m
