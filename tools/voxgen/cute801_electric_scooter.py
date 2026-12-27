"""Electric scooter in 0.1 m units. The hinge and grips match the kick scooter."""
from math import cos, sin

from cute799_first_wheels import GOLD, INK, OAT, RUBBER, parts, write
from cute_mesh_glb import MeshModel, rotation_to, superquadric

PLUM, IRIS, LILAC = "#613D85", "#A678ED", "#E3C8FF"


def build() -> None:
    m = MeshModel("electric_scooter")
    pivots = {}
    pad, roll, wheel = parts(m, pivots)
    wheel((0, 1.7, -5.9), 1.7, .82, INK)
    wheel((0, 1.7, 5.9), 1.7, .82, INK)
    pad("deck", PLUM, (0, .99, 0), (2.25, .61, 3.76))
    pad("deck", IRIS, (0, 1.54, 0), (2.56, .36, 4.38))
    pad("deck", LILAC, (0, 1.88, 0), (2.39, .12, 4.16))
    pad("deck", PLUM, (0, 2.58, -4.2), (.74, 1.26, 1.22))
    for side in (-1, 1):
        pad("deck", GOLD, (side * 2.23, .98, 0), (.07, .14, 1.84))
        pad("deck", PLUM, (side * 1.18, 1.65, 4.76), (.24, .34, 1.58))
        pad("deck", PLUM, (side * 1.09, 2.33, 5.06), (.15, .93, .21))
        pad("stem", PLUM, (side * 1.18, 2.72, -.5), (.26, 1.31, .45))
        roll("stem", RUBBER, (side * 3.5, 10.85, .55), .53, 1.2)
        roll("stem", GOLD, (side * 4.59, 10.85, .55), .57, .18)

    # Overlapping rounded panels follow the rear tire.
    for angle in (-.7, -.35, 0, .35, .7, 1.05):
        center = (0, 1.7 + 1.96 * cos(angle), 5.9 + 1.96 * sin(angle))
        turn = rotation_to((0, cos(angle), sin(angle)))
        m.add("deck", IRIS, superquadric(center, (1.1, .22, .56), .52, .52, turn, 6, 12))

    pivots["stem"] = (0, 0, -5.4)
    pad("stem", IRIS, (0, 3.77, -.43), (1.48, .46, .61))
    pad("stem", PLUM, (0, 7.19, .08), (.61, 3.87, .61), 1)
    pad("stem", IRIS, (0, 5.39, -.13), (.78, 1.94, .76), 1)
    pad("stem", GOLD, (0, 7.16, -.1), (.81, .16, .8), 1)
    roll("stem", PLUM, (0, 10.85, .55), .41, 3)
    pad("stem", IRIS, (0, 10.32, .02), (1.23, 1.22, .94), 1)
    for paint, z, radius in [(GOLD, -.79, 1.06), (OAT, -1.06, .84)]:
        face = rotation_to((0, 0, -1))
        m.add("stem", paint, superquadric((0, 10.32, z), (radius, .34, radius), .7, 1, face, 6, 16))
    write(m, pivots)


if __name__ == "__main__":
    build()
