"""A mint enamel ore cup on four salvaged tires. Units are 0.1 m, front is -Z."""
from math import cos, sin, tau

import numpy as np

from cute799_first_wheels import GOLD, INK, JAM, RUBBER, parts, write
from cute_mesh_glb import MeshModel, rotation_to, superquadric, tube

MINT, JADE, PINE = "#73EDB4", "#35B58A", "#205353"
MILK, CORAL, PEACH = "#FFF5DE", "#FF614F", "#FFA174"
WOOD, HONEY, LAMP = "#A9512E", "#EB963C", "#FFF4B8"
SLATE, SILVER = "#536180", "#A6C9DF"
RADIUS = 1.25


def tire(model, roll, part, side):
    roll(part, INK, (0, 0, 0), 1.17, .66)
    for i in range(12):
        a = tau * i / 12
        c, s = cos(a), sin(a)
        # Broad tread blocks, rounded off at the rolling circle.
        p, n, faces = superquadric((0, 1.11 * c, 1.11 * s), (.61, .15, .23),
                                   .54, .58, rotation_to((0, c, s)), 4, 12)
        p[:, 1:] /= np.maximum(1, np.linalg.norm(p[:, 1:], axis=1, keepdims=True) / RADIUS)
        model.add(part, RUBBER, (p, n, faces))
    paint = CORAL if part == "wheel_1" else JADE
    for color, x, r, width in [(MILK, .62, .85, .09), (paint, .69, .71, .09),
                               (PINE, .76, .42, .08), (GOLD, .82, .28, .09)]:
        roll(part, color, (x * side, 0, 0), r, width)
    for i in range(5):
        a = tau * i / 5
        at = (.78 * side, .55 * cos(a), .55 * sin(a))
        model.add(part, MILK, superquadric(at, (.055, .08, .08), lat=4, lon=8))


def cup(model, pipe):
    # Roll the enamel over the wheel wells and back down into a deep footwell.
    # Dip the sides under the elbows and the back under the pack.
    a = np.linspace(0, tau, 64, endpoint=False)
    x = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .54
    z = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .54
    lip = 5.24 - .64 * x ** 6 - .35 * np.maximum(z, 0) ** 6

    def ring(w, length, height):
        return np.stack((w * x, np.broadcast_to(height, x.shape), length * z - .54), axis=1)

    rows = np.array([ring(2.83, 3.52, .86), ring(2.87, 3.61, 2.49),
                     ring(3.48, 3.76, 2.59), ring(3.79, 3.89, 2.85),
                     ring(3.97, 3.98, 3.37), ring(4.06, 4.02, lip - .38),
                     ring(4.03, 4.01, lip), ring(3.79, 3.79, lip),
                     ring(3.76, 3.73, lip - .36), ring(3.58, 3.65, 3.09),
                     ring(3.3, 3.56, 2.79), ring(2.78, 3.5, 2.65),
                     ring(2.7, 3.45, 1.04)])
    # Widen the well between the axles for the outside edges of the boot heels.
    for row in (rows[0], rows[1], rows[-1], rows[-2]):
        row[:, 0] += .55 * x * np.clip((2.33 - np.abs(row[:, 2])) / .93, 0, 1)
    normals = np.cross(np.gradient(rows, axis=0), np.roll(rows, -1, axis=1) - np.roll(rows, 1, axis=1))
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    count = len(a)
    faces = []
    for i in range(count):
        j = (i + 1) % count
        faces.extend([(i, j, j + count), (i, j + count, i + count)])
    for i, paint in enumerate([PINE, PINE, JADE, JADE, MINT, MINT, JADE, MILK, MILK, MILK, MILK, MILK]):
        model.add("body", paint, (np.vstack(rows[i:i + 2]), np.vstack(normals[i:i + 2]), faces))
    for paint, row, radius in [(MILK, rows[5], .075), (JAM, rows[6], .18),
                               (CORAL, ring(3.94, 3.94, lip + .09), .24)]:
        pipe(paint, np.vstack((row, row[0])), radius)


def build() -> None:
    model = MeshModel("mine_cart")
    pivots = {}
    pad, roll, _ = parts(model, pivots)

    def pipe(paint, path, radius, part="body"):
        model.add(part, paint, tube(path, radius, 8)[0])

    def soft(paint, at, half, shape=.68):
        model.add("body", paint, superquadric(at, half, shape, shape, None, 6, 16))

    for z in (-3.06, 3.06):
        roll("body", PINE, (0, RADIUS, z), .31, 3.6)
        for side in (-1, 1):
            part = f"wheel_{len(pivots)}"
            pivots[part] = (side * 3.6, RADIUS, z)
            tire(model, roll, part, side)

    cup(model, pipe)
    soft(PINE, (0, .89, -.54), (2.89, .23, 3.61), .46)
    soft(PINE, (0, .89, 0), (3.44, .22, 1.96), .5)
    # A bowed bumper guards the footwell. Brass ferrules hold a tow ring.
    pipe(INK, [(-2.47, 1.72, -3.63), (-1.87, 1.64, -4.09), (-.7, 1.51, -4.31),
               (.7, 1.51, -4.31), (1.87, 1.64, -4.09), (2.47, 1.72, -3.63)], .2)
    for side in (-1, 1):
        roll("body", GOLD, (side * .52, 1.51, -4.31), .24, .1)
        roll("body", JADE, (side * 3.26, 1.86, 0), .67, .24)
        roll("body", PINE, (side * 3.49, 1.86, 0), .47, .08)
        roll("body", GOLD, (side * 3.56, 1.86, 0), .25, .08)
    pipe(GOLD, [(.34 * sin(a), 1.34 + .31 * cos(a), -4.43 + .09 * cos(a)) for a in np.linspace(0, tau, 17)], .09)
    # The short legs fold back over the heels. Leave the front of the cushion open.
    soft(JADE, (0, 2.04, 2.27), (2.59, 1.03, .84))
    soft(JAM, (0, 3.26, 2.29), (2.76, .38, .83))
    soft(CORAL, (0, 3.64, 2.41), (2.74, .36, .64))
    soft(PEACH, (0, 3.62, 2.4), (2.78, .076, .65))
    soft(CORAL, (0, 4.13, 2.68), (2.63, .74, .41))
    for x in (-1.42, 0, 1.42):
        soft(JAM, (x, 4.42, 2.29), (.115, .115, .07), 1)
    for side in (-1, 1):
        # Match the pitch and outward cant of each sole in WalkerMotion.ride.
        tilt = rotation_to((0, cos(.52), sin(.52))) @ rotation_to((-side * sin(.18), cos(.18), 0))
        step = np.array((side * 1.71, 2.7, -1.84))
        for paint, drop, half in [(JADE, .37, (1.1, .24, 2.05)), (INK, .14, (1.05, .14, 2))]:
            model.add("body", paint, superquadric(step + tilt @ (0, -drop, 0), half, .44, .5, tilt, 6, 16))
        soft(PINE, (side * 1.63, 1.72, -2.29), (.72, 1.02, .8))

    # The column hangs from the dash, above the toes.
    soft(MILK, (0, 5.1, -3.53), (.82, .21, .99))
    soft(PINE, (0, 5.26, -2.72), (.54, .23, .55))
    pivots["stem"] = (0, 5.26, -2.65)
    pad("stem", GOLD, (0, .65, 0), (.25, .81, .25), 1)
    pad("stem", PINE, (0, 1.35, 0), (.57, .37, .4))
    pad("stem", CORAL, (0, 1.68, 0), (.29, .15, .29), 1)
    for side in (-1, 1):
        pipe(PINE, [(0, 1.3, 0), (.79 * side, 1.36, 0), (1.32 * side, 1.94, 0),
                    (2.76 * side, 1.94, 0)], .18, "stem")
        roll("stem", CORAL, (side * 2.08, 1.94, 0), .36, .77)
        for x in (1.39, 2.77):
            roll("stem", GOLD, (side * x, 1.94, 0), .39, .1)

    # One big lamp in a brass bezel with a scallop of enamel underneath.
    for paint, z, r, depth in [(PINE, -4.4, 1.32, .36), (GOLD, -4.65, 1.19, .22),
                               (WOOD, -4.8, .98, .13), (LAMP, -4.87, .88, .24)]:
        lens = superquadric((0, 4.23, z), (r, depth, r), .81, 1, rotation_to((0, 0, -1)), 8, 24)
        model.add("emit_headlight" if paint == LAMP else "body", paint, lens)
    for side in (-1, 1):
        soft(CORAL, (side * 2.03, 3.79, -4.43), (.44, .18, .14), .94)
        soft(MILK, (side * 2.11, 3.84, -4.56), (.13, .05, .035), 1)
    pipe(PINE, [(-1.79, 2.87, -4.26), (-1.19, 2.62, -4.48), (0, 2.47, -4.59),
                (1.19, 2.62, -4.48), (1.79, 2.87, -4.26)], .16)

    # Bicycle bell with a thumb striker and a little finial.
    for paint, y, r, h in [(PINE, 5.4, .33, .29), (HONEY, 5.66, .52, .12),
                           (GOLD, 5.77, .47, .45), (WOOD, 6.21, .12, .09)]:
        soft(paint, (-2.02, y, -4.48 - .42 * (y - 5.4)), (r, h, r), .97)
    pipe(PINE, [(-2.17, 5.53, -4.56), (-2.67, 5.82, -4.65)], .075)
    soft(GOLD, (-2.67, 5.82, -4.65), (.15, .15, .15), 1)

    # Riveted patch and a cut-down pick handle in brass sockets.
    soft(PINE, (4.006, 3.7, -.79), (.13, .68, 1.17), .46)
    soft(JADE, (4.09, 3.7, -.79), (.105, .61, 1.09), .48)
    for z in (-1.59, .01):
        for y in (3.33, 4.07):
            soft(GOLD, (4.19, y, z), (.068, .1, .1), 1)
    for z in (-.15, 1.84):
        roll("body", PINE, (-4.03, 3.89, z), .24, .32)
        soft(GOLD, (-4.28, 3.89, z), (.23, .24, .19))
    soft(WOOD, (-4.28, 3.89, .85), (.19, .19, 1.42), .43)
    for z in (.34, .59, .84):
        soft(HONEY, (-4.28, 3.89, z), (.21, .21, .076))

    # A low pannier fits beneath the rider's pack. Polished bits of ore peek over the lip.
    soft(PINE, (0, 3.19, 3.96), (2.52, .77, 1.15), .52)
    soft(JADE, (0, 3.42, 3.99), (2.55, .55, 1.1), .52)
    soft(GOLD, (0, 3.92, 4.06), (2.62, .14, 1.05), .48)
    soft(INK, (0, 4.01, 4.06), (2.41, .1, .91), .55)
    for x, z, r, paint in [(-1.62, 4.21, .69, SILVER), (-.62, 4.45, .53, SLATE),
                           (.46, 4.17, .91, HONEY), (1.64, 4.29, .65, SLATE)]:
        soft(paint, (x, 4.11, z), (r, r * .86, r * .92), .83)
        soft(GOLD if paint == HONEY else MILK, (x - r * .24, 4.11 + .72 * r, z + r * .43),
             (.29 * r, .11 * r, .16 * r), 1)
    for side in (-1, 1):
        soft(CORAL, (side * 1.6, 3.31, 5), (.45, .24, .11))
    write(model, pivots)


if __name__ == "__main__":
    build()
