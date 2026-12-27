"""Furniture inside the standard dome tank. Coordinates in tenths of a meter."""
import numpy as np

from cute413_shuttle import outline
from cute_mesh_glb import MeshModel
from prop497_kit import ball, sheet, turn

CLAY, HONEY, SAGE, CREAM, TEAL = "#CD8065", "#FFC857", "#A8BE78", "#FFE4AC", "#4DDFCB"


def soil(m: MeshModel) -> None:
    # Roll the lip down into the cream base. Only the very edge slopes away.
    rim = outline(12, 8, 2.4, steps=3, nx=4, ny=2)
    rows: list[np.ndarray] = []
    for scale, y in ((0, 2.1), (.98, 2.1), (1, 2.7), (.99, 2.88), (.94, 2.96),
                     (.66, 2.96), (.32, 2.96), (0, 3)):
        x, z = (rim * scale).T
        lift = .04 * np.sin(1.6*x + z) * np.cos(2*z) if y == 2.96 else 0
        rows.append(np.c_[x, np.full(len(x), y) + lift, z])
    m.add("substrate", CLAY, sheet(rows, first=(0, -1, 0), last=(0, 1, 0)))


def log(m: MeshModel) -> None:
    # Like the crib's pot, with two open ends. Sweep a closed bark section
    # over the arch. A pair of narrow honey rings frames the cut at either end.
    section = [(-6, 1.93), (-6, 1.97), (-5.95, 2), (-5.66, 2), (-5.6, 2),
               (-1.4, 2), (-1.34, 2), (-1.05, 2), (-1, 1.97), (-1, 1.93),
               (-1.05, 1.9), (-5.95, 1.9)]
    x, r = np.array(section).T
    rows: list[np.ndarray] = []
    for angle in np.linspace(0, np.pi, 15):
        # The back of the log follows the curved glass. Bury both feet.
        along = -1 + (x + 1) * (1 - .56 * np.sin(angle/2)**4)
        y = 3 + r*np.sin(angle) - .34*abs(np.cos(angle))**16
        rows.append(np.c_[along, y, -2 + .965*r*np.cos(angle)])
    pos, nor, idx = sheet(rows)
    # Close the two feet under the soil. Split their normals at the cut.
    for row in (rows[0], rows[-1]):
        n = len(row)
        i = np.arange(n)
        m.add("decor", CLAY, (np.vstack([row, row.mean(0)]), np.tile((0, -1, 0), (n+1, 1)),
                              np.c_[i, (i+1) % n, np.full(n, n)]))
    ends = np.ptp(x[idx % len(x)], axis=1) < 1
    for mask, color in ((ends, HONEY), (~ends, CLAY)):
        used, faces = np.unique(idx[mask], return_inverse=True)
        m.add("decor", color, (pos[used], -nor[used], faces.reshape(-1, 3)))
    for angle, along, length in ((.46, -4.1, 1.42), (.78, -2.9, 1.32), (1.22, -3.8, 1.6)):
        at = (along, 3 + 1.98*np.sin(angle), -2 + 1.91*np.cos(angle))
        m.add("decor", CLAY, ball(at, (length, .105, .12), 5, 8))


def furniture(m: MeshModel, amber: str) -> None:
    soil(m)
    log(m)
    # The live bowl stands on this rim. Set the still pool just below its foot.
    at = (-3.5, 0, 2)
    m.add("decor", CREAM, turn([(0, 2.87), (1.12, 2.87), (1.29, 3.1), (1.46, 3.62),
                                (1.6, 3.78), (1.56, 3.94), (1.42, 4), (1.26, 3.94),
                                (1.18, 3.65), (0, 3.65)], 20, at=at))
    m.add("decor", TEAL, turn([(0, 3.71), (1.24, 3.71), (1.26, 3.87), (0, 3.87)], 20, at=at))
    for x, z, size in ((2.45, 3.38, .58), (1.7, 3.5, .31), (4.99, -2.99, .44), (-5.12, 2.86, .44)):
        m.add("decor", SAGE, ball((x, 3.04, z), (size, .72*size, .84*size), 5, 9))
    for x, z, r in ((3.61, -3.4, .59), (4.16, -3.28, .37), (3.13, -3.49, .32)):
        m.add("decor", SAGE, ball((x, 2.94, z), (r, .75*r, .8*r), 5, 8))
    m.add("emit_heat_lamp", amber, ball((0, 13, 0), (3, 1, 3), 7, 16))


if __name__ == "__main__":
    from cute_round_buildings import sheet as proof
    from build_models import AMBER

    # Look inside, without the opaque proof renderer painting over it with glass.
    sample = MeshModel("terrarium")
    furniture(sample, AMBER)
    del sample.parts["emit_heat_lamp"]
    proof(sample, 28, 680)
