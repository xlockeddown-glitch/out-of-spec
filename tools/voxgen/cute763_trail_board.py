"""Trail board in 0.1 m units. Each tire turns about its own X axis."""
from math import cos, sin, tau

import numpy as np

from cute799_first_wheels import GOLD, INK, MINT, OAT, RUBBER, TEAL, parts, write
from cute_mesh_glb import MeshModel, rotation_to, superquadric

ORANGE, RUST, AQUA = "#FF8036", "#B64230", "#48F4F0"


def build() -> None:
    model = MeshModel("trail_board")
    pivots = {}
    pad, roll, _ = parts(model, pivots)

    # Bend all three plies together, turning the normals with the surface.
    for paint, y, thickness in [(RUST, 3.02, .34), (OAT, 3.26, .2), (ORANGE, 3.45, .24)]:
        pos, normals, faces = superquadric((0, y, 0), (2.62, thickness, 7.7), .42, .62, None, 8, 32)
        z = pos[:, 2] / 7.7
        pos[:, 1] += .94 * z ** 6
        normals[:, 2] -= normals[:, 1] * (5.64 / 7.7) * z ** 5
        normals /= np.linalg.norm(normals, axis=1, keepdims=True)
        model.add("deck", paint, (pos, normals, faces))

    pad("motor", TEAL, (0, 1.82, 0), (2.32, 1.06, 2.88), .63)
    pad("motor", INK, (0, 1.72, 0), (2.36, .16, 2.8))
    pad("deck", GOLD, (0, 3.7, 0), (1.18, .07, .88), 1)
    pad("emit_crystal", AQUA, (0, 3.86, 0), (.78, .52, .53), 1.55)
    model.glass_parts.add("cap")
    pad("cap", "#CCFAFF", (0, 3.78, 0), (1.02, .78, .74), 1)
    for sign in (-1, 1):
        x = sign * 2.3
        roll("motor", GOLD, (x, 1.83, 0), .82, .17)
        roll("motor", OAT, (x, 1.83, 0), .63, .21)
        turn = rotation_to((0, 1, .7))
        model.add("motor", RUST, superquadric((x + sign * .23, 1.99, .11), (.07, .4, .1), .5, .6, turn, 4, 8))
        roll("motor", INK, (x + sign * .23, 1.83, 0), .16, .09)
        pad("deck", TEAL, (0, 3.7, sign * 2.92), (2.25, .1, 1.86), .68)
        for i in range(3):
            pad("deck", MINT, (0, 3.8, sign * (2.25 + i * .65)), (1.56, .05, .09))
        pad("deck", GOLD, (0, 4.21, sign * 6.78), (1.38, .14, .31))
        z = sign * 4.88
        pad("motor", GOLD, (0, 2.49, z), (1.55, .55, .83))
        roll("motor", TEAL, (0, 1.8, z), .57, 2.59)
        for side in (-1, 1):
            part = f"wheel_{len(pivots)}"
            pivots[part] = (side * 3.29, 1.8, z)
            roll(part, INK, (0, 0, 0), 1.72, 1.04)
            for i in range(12):
                a = i * tau / 12
                normal = (0, cos(a), sin(a))
                at = (0, 1.67 * cos(a), 1.67 * sin(a))
                model.add(part, RUBBER, superquadric(at, (.87, .13, .29), .5, .5, rotation_to(normal), 4, 8))
            roll(part, ORANGE, (side * .94, 0, 0), 1.16, .18)
            roll(part, GOLD, (side * 1.07, 0, 0), .91, .13)
            roll(part, TEAL, (side * 1.18, 0, 0), .54, .17)
            roll(part, MINT, (side * 1.33, 0, 0), .24, .09)
            pad(part, OAT, (side * 1.19, .72, 0), (.09, .13, .13), 1)
    write(model, pivots)


if __name__ == "__main__":
    build()
