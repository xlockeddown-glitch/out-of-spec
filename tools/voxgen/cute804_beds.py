"""Run python tools/voxgen/cute804_beds.py for the four beds and their sheets."""
from pathlib import Path

import numpy as np

from build_substrates import APRICOT, CLAY, MOSS, PEACH, RUST, SHALE, SHALE_EDGE, SLATE, SPORE
from cute_mesh_glb import MeshModel
from cute_round_buildings import sheet as proof
from prop497_kit import ball, sheet, turned

# In the room, in tank voxels. Work around the bowl at front left, the
# pebbles and the roach track. Leave the center and both doorsteps bare.
# Each lobe has a center, two radii and room for a crown.
STANDARD = (
    (1.39, -3.43, 1.19, .57, .64), (.47, -3.48, .39, .44, .33),
    (2.14, -3.38, .56, .41, .42), (5.53, -.35, .47, 1.15, .46),
    (5.37, 1.12, .55, 1.17, .41), (5.3, -1.78, .4, .65, .32),
    (4.06, 2.96, 1, .78, .47), (4.97, 2.35, .55, .62, .34),
    (.04, 3.07, 1.25, .93, .38), (-1.12, 3.04, .73, .79, .41),
    (-1.34, 1.73, .47, .88, .22), (-5.49, .8, .51, .66, .38),
    (-5.57, 1.95, .35, .56, .27),
)
CRIB = (
    (.04, -3.48, .88, .52, .56), (1.14, -3.51, .96, .42, .24),
    (2.29, -3.36, .71, .46, .32), (4.66, -.55, .34, 1.05, .38),
    (4.7, 1.02, .3, .98, .34), (4.64, 2.38, .29, .6, .18),
    (2.4, 3.34, .88, .56, .36), (1.02, 3.21, 1.08, .79, .32),
    (-.46, 3.11, 1.03, .82, .48), (-1.27, 2.28, .69, .73, .37),
    (-1.13, 1.31, .62, .55, .23), (-4.89, 1.62, .11, .31, .14),
)


def cushion(m: MeshModel, x: float, z: float, w: float, d: float, h: float, paint: str) -> None:
    # A nearly flat underside with one low point, even on the crib's flat floor.
    a = np.arange(12) * np.pi / 6
    rows: list[np.ndarray] = []
    for r, up in ((0, 0), (.91, .04), (1, .25), (.89, .65), (.57, .92), (0, 1)):
        rows.append(np.c_[x+w*r*np.cos(a), np.full(len(a), 3+h*up), z+d*r*np.sin(a)])
    m.add("bed", paint, sheet(rows, first=(0, -1, 0), last=(0, 1, 0)))


def sprig(m: MeshModel, x: float, z: float, h: float) -> None:
    for side in (-1, 1):
        m.add("bed", MOSS[3], ball((x+side*.12, 3+h+.23, z), (.1, .39, .09),
                                    6, 8, turned(-side*.69, 2)))
    # One tuft at the back carries the tall spore of the old bed.
    m.add("bed", MOSS[1], ball((x, 4.1, z), (.044, .74, .044), 5, 6))
    m.add("bed", SPORE, ball((x, 4.86, z), (.11, .14, .11), 5, 8))


def ripple(m: MeshModel, x: float, z: float, w: float, d: float, paint: str) -> None:
    # Two bent dunes with a long shallow windward side and a short lee.
    for side, color in ((-1, paint), (1, APRICOT)):
        a = np.arange(12) * np.pi / 6
        rows: list[np.ndarray] = []
        for r, up, shift in ((0, 0, 0), (.8, .012, 0), (1, .05, 0), (.77, .13, .06),
                             (.41, .19, .105), (0, .21, .14)):
            u = r*np.cos(a)
            v = side*.44 + r*.56*np.sin(a) + .12*u*u + shift
            dx, dz = (u, v) if w >= d else (-v, u)
            rows.append(np.c_[x+w*dx, np.full(len(a), 3+up), z+d*dz])
        m.add("bed", color, sheet(rows, first=(0, -1, 0), last=(0, 1, 0)))


def bed(crib: bool, damp: bool) -> MeshModel:
    name = "substrate_" + ("frontier_moss" if damp else "rust_sand")
    m = MeshModel(name + ("_crib" if crib else ""))
    for i, (x, z, w, d, h) in enumerate(CRIB if crib else STANDARD):
        if damp:
            cushion(m, x, z, w, d, h, MOSS[1 + i % 2])
            cushion(m, x+.22*w, z+.17*d, w*.53, d*.56, h*1.12, MOSS[3])
            if i == 0:
                sprig(m, x, z, h)
            elif i in (3, 8):
                for side in (-1, 1):
                    m.add("bed", MOSS[3], ball((x+side*.13, 3+h, z), (.09, .27, .1),
                                                5, 8, turned(-side*.59, 2)))
        else:
            ripple(m, x, z, w, d, CLAY if i % 2 else RUST)
            if i % 2 == 0:
                for j in range(3):
                    m.add("bed", PEACH, ball((x+w*(.5-j*.23), 3.16, z+d*(.55-j*.11)),
                                              (.105, .071, .075), 4, 6))
        if i in (0, 4, 8):
            high = 1 if not damp and i == 0 else .36
            wide = .53 if high == 1 else .29
            m.add("bed", SLATE if damp else SHALE, ball((x-w*.47, 3+high/2, z-d*.28),
                                                        (wide, high/2, wide*.68), 7, 10))
            if not damp:
                m.add("bed", SHALE_EDGE, ball((x-w*.16, 3.14, z-d*.51), (.18, .14, .14), 5, 8))

    # The crib slot is turned about. Its own drawing turns back, the bed does not.
    direction = np.array([-1, 1, -1]) if crib else np.ones(3)
    for chunks in m.parts["bed"].values():
        for points, normals, _ in chunks:
            points *= 2 * direction
            normals *= direction
    return m


if __name__ == "__main__":
    for small in (False, True):
        for green in (True, False):
            model = bed(small, green)
            model.write_glb(Path(__file__).resolve().parents[2]/"assets"/"voxels_cute"/(model.name+".glb"))
            proof(model, 205 if small else 25, 640)
