"""Shared pressure gauge. WellSite and RiverPumpSite supply the live needle."""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from check_cute_model import check_classic
from cute392_maybe_robot import oval, turn
from cute392_river_pump_house import (
    BACK, BLUE, CREAM, DEEP, FRONT, GOLD, HONEY, INK, MILK, RED, UP,
)
from cute392_well_rig import DEEP as TEAL
from cute392_well_rig import ENAMEL
from cute_fill_plants import _turned
from cute_mesh_glb import MeshModel, Y_TO_X, tube
from cute_near_lab import _ring

CENTER = np.array([0, 22, 0])
SIDE = (1, 0, 0)


def dial(m):
    # Roll the enamel shell back from a recessed seam, then step up to
    # a brass bullnose with a dark rubber seal inside it.
    turn(m, "dial", CENTER, FRONT, 72, (0, -4),
         (DEEP, [(3.75, -4), (4.48, -3.79)]),
         (ENAMEL, [(6.22, -3.19), (7.42, -2.28), (7.91, -1.28), (8, -.34),
                   (8, .65), (7.88, 1.18), (7.54, 1.55)]),
         (DEEP, [(7.35, 1.66), (7.35, 2.04)]))
    turn(m, "bezel", CENTER, FRONT, 72, (7.35, 2.04),
         (DEEP, [(7.35, 2.36)]),
         (HONEY, [(7.71, 2.47), (7.93, 2.74)]),
         (GOLD, [(8, 3.14), (8, 3.91), (7.89, 4.46), (7.63, 4.83),
                 (7.31, 5), (7.04, 4.97), (6.84, 4.78)]),
         (DEEP, [(6.71, 4.56), (6.54, 4.48)]),
         (INK, [(6.42, 4.37), (6.38, 4.16), (6.38, 4)]))

    # Flat porcelain to the seal. Five soft teal marks divide the needle's
    # 270-degree sweep into quarters, leaving the centre clear to radius 5.
    m.add("dial", MILK, _turned([(6.38, 4), (0, 4)], 72, CENTER, FRONT))
    for a in np.linspace(-pi/4, 5*pi/4, 5):
        axis = np.array([cos(a), sin(a), 0])
        center = CENTER + 5.56*axis + (0, 0, -4)
        oval(m, "bezel", TEAL, center, (.32, .55, .13), .65, .82, 6, 12, axis)


def stand(m):
    turn(m, "post", (0, 0, 0), UP, 24, (0, 0),
         (INK, [(3.55, 0), (3.92, .25), (4, .89)]),
         (DEEP, [(3.97, 1.55), (3.72, 1.92)]),
         (ENAMEL, [(3.36, 2.36), (2.46, 2.98)]),
         (CREAM, [(2.12, 3.47), (2.12, 7.51)]),
         (GOLD, [(2.61, 7.87), (2.69, 8.71)]),
         (DEEP, [(2.69, 12.26), (2.55, 12.78)]),
         (GOLD, [(2.31, 13.08), (2.31, 15.6)]))
    turn(m, "stub", (0, 3, 0), BACK, 20, (1.86, 1),
         (BLUE, [(1.86, 3.46)]),
         (HONEY, [(2.39, 3.7), (2.49, 4.42)]),
         (GOLD, [(2.31, 4.86), (1.68, 5)]),
         (INK, [(1.36, 4.84), (1.28, 4.31), (0, 4.31)]))

    # Small three-spoke stopcock on the viewer's left, clear of the scale.
    at = np.array([6, 11, 0])
    turn(m, "stem", at, SIDE, 16, (1.05, -4),
         (HONEY, [(1.05, -2.43)]), (GOLD, [(1.28, -2.19), (1.28, -1.6)]),
         (DEEP, [(.93, -1.4), (.93, 1.08)]))
    p, n, f = _ring((0, 0, 0), 3.22, .78, .96, 24, 8)
    m.add("valve", RED, (p @ Y_TO_X.T + at, n @ Y_TO_X.T, f))
    for a in np.arange(3)*tau/3:
        v = np.array([0, cos(a), sin(a)])
        m.add("valve", RED, tube([at, at + 3.2*v], .56, 8)[0])
    turn(m, "valve", at, SIDE, 16, (0, -1.03),
         (RED, [(1.14, -1.03), (1.39, -.68), (1.39, .76), (1.14, 1.12), (0, 1.12)]))
    turn(m, "stem", at, SIDE, 6, (.91, 1),
         (HONEY, [(.97, 1.71)]), (GOLD, [(.82, 2), (0, 2)]))


def well_gauge():
    m = MeshModel("well_gauge")
    m.roughness = .72
    dial(m)
    stand(m)
    return m


if __name__ == "__main__":
    model = well_gauge()
    check_classic(model)
    model.write_glb(Path(__file__).resolve().parents[2] / "assets/voxels_cute/well_gauge.glb")
