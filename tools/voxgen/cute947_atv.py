"""A patchwork trail quad. Units are 0.1 m, forward is -Z."""
from math import cos, sin, tau

import numpy as np

from cute799_first_wheels import GOLD, INK, MINT, OAT, RED, RUBBER, TEAL, parts, write
from cute_mesh_glb import MeshModel, rotation_to, superquadric, tube

LEATHER, HONEY, PETROL = "#934936", "#F79537", "#175860"
RADIUS = 2.15
LAMP = "#FFF4B8"


def fender(model, x, z):
    # Wrap the painted shell and its piping around the axle, leaving room to steer.
    for paint, radius, thick, width in [(PETROL, 2.51, .14, 1.56), (OAT, 2.69, .24, 1.6),
                                        (TEAL, 2.86, .19, 1.54)]:
        p, n, faces = superquadric((0, radius, 0), (width, thick, 1.0), .55, .48, None, 6, 32)
        angle = p[:, 2] * .86
        c, s = np.cos(angle), np.sin(angle)
        n[:, 2] /= .86 * p[:, 1]
        n[:, 1], n[:, 2] = c * n[:, 1] - s * n[:, 2], s * n[:, 1] + c * n[:, 2]
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        p[:, 1], p[:, 2] = c * p[:, 1], s * p[:, 1]
        model.add("body", paint, (p + (x, RADIUS, z), n, faces))


def build() -> None:
    model = MeshModel("atv")
    pivots = {}
    pad, roll, _ = parts(model, pivots)

    def shell(paint, at, half, roundness=.56):
        pad("body", paint, at, half, roundness)

    def pipe(paint, path, radius, part="body"):
        model.add(part, paint, tube(path, radius, 8)[0])

    # A pinched waist between the boots, with a piped saddle above it.
    shell(PETROL, (0, 2.06, 0), (1.46, .86, 5.96))
    shell(TEAL, (0, 3.53, 0), (1.57, 1.34, 5.48))
    shell(OAT, (0, 4.42, .43), (1.53, .44, 3.22))
    shell(LEATHER, (0, 4.96, .46), (1.47, .53, 3.08))
    shell(HONEY, (0, 5.08, .46), (1.5, .1, 3.05))
    shell(RUBBER, (0, 5.22, .46), (1.48, .28, 3.04))
    for side in (-1, 1):
        # The step faces the boot sole, pitched forward and splayed out from the saddle.
        pitch, lean = .52, side * .18
        tilt = rotation_to((0, cos(pitch), sin(pitch))) @ rotation_to((-sin(lean), cos(lean), 0))
        step = np.array([side * 3.5, 2.5, -1])
        for paint, offset, half in [(TEAL, (0, -.36, 0), (1.61, .21, 2.42)),
                                    (INK, (0, -.14, 0), (1.5, .14, 2.31)),
                                    (GOLD, (side * 1.59, -.35, 0), (.09, .12, 1.71))]:
            model.add("body", paint, superquadric(step + tilt @ offset, half, .44, .42, tilt, 4, 16))
        roll("body", PETROL, (side * 1.78, 1.78, -.7), .42, .68)
        roll("body", OAT, (side * 1.46, 3.16, .82), .86, .22)
        roll("body", GOLD, (side * 1.61, 3.16, .82), .57, .16)
        roll("body", PETROL, (side * 1.73, 3.16, .82), .26, .1)

    for end in (-1, 1):
        z = end * 5.3
        roll("body", INK, (0, RADIUS, z), .38, 3.65)
        shell(TEAL, (0, 4.4, z), (2.95, .66, 1.35))
        for side in (-1, 1):
            x = side * 3.72
            fender(model, side * 3.5, z)
            # Exposed shocks between the nose or tail and the inner tire walls.
            sx, sz = side * 2.01, z + end * .32
            shell(INK, (sx, 3, sz), (.18, 1.18, .18), 1)
            coil = []
            for i in range(37):
                a = tau * i / 10
                coil.append((sx + .34 * cos(a), 2.08 + i * .05, sz + .34 * sin(a)))
            pipe(GOLD, coil, .105)

            wheel = f"wheel_{len(pivots)}"
            pivots[wheel] = (x, RADIUS, z)
            roll(wheel, INK, (0, 0, 0), 2, 1.12)
            for i in range(14):
                a = tau * i / 14
                for row in (-1, 1):
                    turn = rotation_to((0, cos(a), sin(a)))
                    slant = row * .27
                    turn = turn @ [[cos(slant), 0, sin(slant)], [0, 1, 0], [-sin(slant), 0, cos(slant)]]
                    at = (row * .52, 1.96 * cos(a), 1.96 * sin(a))
                    p, n, faces = superquadric(at, (.49, .19, .31), .54, .5, turn, 4, 8)
                    # Trim the tread corners to the rolling radius.
                    p[:, 1:] /= np.maximum(1, np.linalg.norm(p[:, 1:], axis=1, keepdims=True) / RADIUS)
                    model.add(wheel, RUBBER, (p, n, faces))
            roll(wheel, OAT, (side * 1.03, 0, 0), 1.38, .15)
            roll(wheel, TEAL, (side * 1.15, 0, 0), 1.12, .12)
            roll(wheel, GOLD, (side * 1.25, 0, 0), .56, .15)
            for i in range(5):
                a = tau * i / 5
                paint = RED if i == 0 and side == end else OAT
                at = (side * 1.28, .84 * cos(a), .84 * sin(a))
                model.add(wheel, paint, superquadric(at, (.08, .13, .13), lat=4, lon=8))

    # Cream cowl, brass lamp bezel and a curved grille over the bumper.
    shell(OAT, (0, 5.04, -4.79), (2.33, 1.45, 2.11), .78)
    shell(TEAL, (0, 5.89, -4.8), (1.92, .91, 1.74), .85)
    for paint, z, r, depth in [(PETROL, -6.48, 1.45, .61), (GOLD, -6.97, 1.28, .31),
                               (LAMP, -7.22, 1.04, .34)]:
        lamp = superquadric((0, 5.63, z), (r, depth, r), .8, 1, rotation_to((0, 0, -1)), 8, 24)
        model.add("emit_headlight" if paint == LAMP else "body", paint, lamp)
    shell(PETROL, (0, 3.28, -6.1), (1.45, 1.01, .6))
    for y, w in [(2.95, .82), (3.48, 1.08)]:
        pipe(MINT, [(-w, y + .2, -6.65), (0, y, -6.78), (w, y + .2, -6.65)], .1)
    pipe(INK, [(-1.25, 2, -5.66), (-1.67, 2.25, -6.91), (0, 2, -7.18),
               (1.67, 2.25, -6.91), (1.25, 2, -5.66)], .24)
    shell(GOLD, (0, 2.02, -7.15), (.65, .33, .34))
    # A riveted mint repair on one mudguard.
    shell(MINT, (3.64, 5.2, -5.3), (.89, .09, .63))
    for side in (-1, 1):
        shell(GOLD if side < 0 else INK, (3.64 + side * .56, 5.29, -5.3), (.12, .07, .12), 1)

    # Local handlebar coordinates, centered on the steering column.
    pivots["stem"] = (0, 6.5, -4)
    pad("stem", PETROL, (0, .81, 0), (.31, 1.07, .31), 1)
    pad("stem", GOLD, (0, 1.1, 0), (.42, .17, .42), 1)
    pad("stem", TEAL, (0, 1.82, 0), (.76, .46, .56))
    for side in (-1, 1):
        pipe(PETROL, [(0, 1.75, 0), (side, 1.85, 0), (side * 1.7, 2.5, 0),
                      (side * 2.8, 2.5, 0)], .23, "stem")
        roll("stem", LEATHER, (side * 2.8, 2.5, 0), .43, 1.08)
        for x in (1.85, 3.75):
            roll("stem", GOLD, (side * x, 2.5, 0), .46, .12)

    # Tail lamps and a honey-colored bedroll lashed to the luggage rack.
    shell(OAT, (0, 4.18, 5.47), (2.59, .85, 1.47))
    for side in (-1, 1):
        shell(RED, (side * 1.55, 4.19, 6.82), (.56, .34, .23))
        shell(PETROL, (side * 2.15, 5.14, 5.74), (.16, .43, 1.51))
        roll("body", INK, (0, 5.39, 6.04 + side * .94), .18, 2.86)
    roll("body", HONEY, (0, 6.26, 6.51), .96, 2.85)
    for side in (-1, 1):
        roll("body", OAT, (side * 2.29, 6.26, 6.51), .98, .12)
        roll("body", LEATHER, (side * 1.61, 6.26, 6.51), 1.04, .21)
        shell(GOLD, (side * 1.61, 6.23, 7.53), (.25, .19, .08))
        spiral = []
        for i in range(25):
            a, r = tau * i / 16, .1 + .027 * i
            spiral.append((side * 2.84, 6.26 + r * cos(a), 6.51 + r * sin(a)))
        pipe(OAT, spiral, .083)
    write(model, pivots)


if __name__ == "__main__":
    build()
