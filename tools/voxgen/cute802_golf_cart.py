"""A two-seat cart with an open sunroof. Units are 0.1 m, forward is -Z."""
from math import cos, sin, tau

from cute799_first_wheels import GOLD, INK, JAM, MINT, OAT, RUBBER, TEAL, X, write
from cute_mesh_glb import MeshModel, rotation_to, superquadric, tube


def build() -> None:
    m = MeshModel("golf_cart")
    pivots = {}

    def pad(color, at, half, part="body", rot=None, roundness=.38, sides=12):
        m.add(part, color, superquadric(at, half, .44, roundness, rot, 4, sides))

    pad(TEAL, (0, 3, 0), (6.8, .9, 10.5))
    pad(OAT, (0, 3.9, 0), (6.9, .3, 10.7))
    pad(MINT, (0, 5.9, -7.95), (6.8, 2.2, 2.95))
    pad(TEAL, (0, 4.5, -10.4), (6.4, .45, .6))
    pad(MINT, (0, 5.1, 6.1), (6.7, 1, 4.4))
    for x in (-1, 1):
        for z in (-1, 1):
            part = f"wheel_{len(pivots)}"
            pivots[part] = (x * 5.75, 2.25, z * 7.2)
            pad(INK, (0, 0, 0), (2.25, 1.12, 2.25), part, X, 1, 16)
            pad(OAT, (x * 1.06, 0, 0), (1.42, .15, 1.42), part, X, 1)
            pad(TEAL, (x * 1.19, 0, 0), (.76, .06, .76), part, X, 1)
            pad(GOLD, (x * 1.22, .96, 0), (.03, .23, .23), part)
            pad(TEAL, (x * 6.12, 12, z * 6), (.24, 7, .24))
        pad(JAM, (x * 3.28, 5.2, 2.25), (3.16, .98, 2.7))
        pad(GOLD, (x * 3.28, 6, 2.25), (3.16, .36, 2.7))
        pad(GOLD, (x * 3.28, 8, 5.3), (3.16, 2.22, .58))
        pad(OAT, (x * 6.28, 18.7, 0), (.72, .46, 7.6))
        pad(GOLD, (0, 18.7, x * 6.76), (7, .6, 1.52))
        pad(RUBBER, (x * 5.35, 7.1, 8.4), (.28, 1.35, 2.18))
        pad(RUBBER, (0, 7.1 + x * .8, 10.36), (5.55, .34, .27))
    for z, color, r in [(-10.48, TEAL, 1.72), (-10.79, OAT, 1.36)]:
        pad(color, (0, 6.36, z), (r, .21, r), "body", rotation_to((0, 0, -1)), 1)
    pad(INK, (-3.6, 7.9, -3.25), (.32, 2.3, .32), rot=rotation_to((0, 1, 1)))
    rim = [(-3.6 + 2.8 * cos(a), 10 + 1.9 * sin(a), -1.15 - 1.6 * sin(a))
           for a in (tau * i / 16 for i in range(17))]
    m.add("body", RUBBER, tube(rim, .25, 6)[0])
    pad(INK, (-3.6, 10, -1.15), (2.8, .22, .22))
    write(m, pivots)


if __name__ == "__main__":
    build()
