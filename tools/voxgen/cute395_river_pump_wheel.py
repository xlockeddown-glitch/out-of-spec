"""Pump handwheel. The shaft meets the hub at +X and the wheel spins about X."""
from math import cos, sin, tau
from pathlib import Path

import numpy as np

from check_cute_model import check_classic
from cute392_maybe_robot import turn
from cute392_river_pump_house import MILK, RED
from cute392_well_rig import Rig
from cute_near_lab import _oval


def rim(m):
    # Full-width tread with rolled shoulders. Keep the inner lip narrow
    # enough to leave open windows between the spokes at an oblique view.
    profile = [(6, 0), (6, .67), (5.93, 1.06), (5.73, 1.36), (5.39, 1.5),
               (5.08, 1.49), (4.79, 1.34), (4.57, 1.03), (4.48, .6),
               (4.48, -.6), (4.57, -1.03), (4.79, -1.34), (5.08, -1.49),
               (5.39, -1.5), (5.73, -1.36), (5.93, -1.06), (6, -.67), (6, 0)]

    # Six shallow finger grooves catch the light even when seen edge-on.
    # Each occupies the first 30 degrees of a 60-degree sector, so all
    # four cardinal points retain the full six-voxel radius.
    a = -np.arange(96)*tau/96
    groove = .12*(1 - np.cos(12*np.minimum(a % (tau/6), tau/12)))
    rows = []
    for radius, x in profile:
        r = radius - groove*(radius - 4.48)/(6 - 4.48)
        rows.append(np.column_stack((np.full_like(a, x), r*np.cos(a), r*np.sin(a))))
    m.sweep("rim", [(len(rows)-1, RED)], np.array(rows))


def river_pump_wheel():
    m = Rig("river_pump_wheel")
    m.roughness = .72
    rim(m)

    # Bring the Y forward on the shaft side (+X), with two arms reaching
    # past the edge of the badge when the pump is idle.
    for i in range(3):
        a = (i/3 - 1/12)*tau
        radial = np.array([0, cos(a), sin(a)])
        tangent = (0, sin(a), -cos(a))
        rot = np.column_stack((tangent, radial, (1, 0, 0)))
        m.add("spokes", MILK, _oval(3.28*radial + (.46, 0, 0), (1.16, 1.87, .83),
                                    .42, .63, rot, 10, 16))

    # A broad porcelain boss remains visible around the radius-1.6 shaft.
    turn(m, "hub", (0, 0, 0), (1, 0, 0), 48, (0, -1.5),
         (MILK, [(1.37, -1.5), (1.83, -1.42), (2.18, -1.22), (2.4, -.89),
                 (2.5, -.45), (2.5, .87), (2.43, 1.17), (2.22, 1.4),
                 (1.94, 1.5), (1.59, 1.5), (0, 1.5)]))
    return m


if __name__ == "__main__":
    model = river_pump_wheel()
    check_classic(model)
    model.write_glb(Path(__file__).resolve().parents[2] / "assets/voxels_cute/river_pump_wheel.glb")
