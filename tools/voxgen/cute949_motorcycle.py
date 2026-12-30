"""A butter-yellow electric scrambler and its bath-toy sidecar. 0.1 m units, front -Z."""
from math import cos, sin, tau

import numpy as np

from cute799_first_wheels import INK, OAT, RED, RUBBER, parts, write
from cute_mesh_glb import MeshModel, rotation_to, superquadric, tube

BUTTER, NAVY, BRASS = "#FFDF64", "#203454", "#E99739"
DENIM, SKY, LAMP = "#49719B", "#92DDF4", "#FFF4B8"
SADDLE, PIPING = "#93432F", "#EE8651"
RADIUS, AXLE, TUB = 2.25, 5.7, 9.4


def wheel(model, roll, part):
    roll(part, INK, (0, 0, 0), 2.13, .94)
    for i in range(16):
        a = tau * i / 16
        for side in (-1, 1):
            # Stagger the shoulder lugs and trim them to the same rolling circle.
            angle = a + (.09 if side > 0 else 0)
            c, s = cos(angle), sin(angle)
            p, n, faces = superquadric((side * .42, 2.07 * c, 2.07 * s), (.42, .18, .29),
                                       .56, .54, rotation_to((0, c, s)), 4, 8)
            p[:, 1:] /= np.maximum(1, np.linalg.norm(p[:, 1:], axis=1, keepdims=True) / RADIUS)
            model.add(part, RUBBER, (p, n, faces))
    for side in (-1, 1):
        for paint, x, r, depth in [(BRASS, .88, 1.51, .13), (BUTTER, .96, 1.36, .12),
                                   (NAVY, 1.02, 1.11, .12), (DENIM, 1.09, .65, .13)]:
            roll(part, paint, (x * side, 0, 0), r, depth)
        for i in range(6):
            a = tau * i / 6
            at = (side * 1.14, .86 * cos(a), .86 * sin(a))
            model.add(part, OAT, superquadric(at, (.075, .105, .105), lat=4, lon=8))


def mudguard(model, part, center):
    # Bend a rounded, two-tone blade around the wheel, including its normals.
    for paint, r, width, depth in [(NAVY, 2.51, 1.15, .13), (BUTTER, 2.68, 1.12, .15)]:
        p, n, faces = superquadric((0, r, 0), (width, depth, 1), .65, .62, None, 6, 32)
        a = p[:, 2] * 1.03
        c, s = np.cos(a), np.sin(a)
        n[:, 2] /= 1.03 * p[:, 1]
        n[:, 1], n[:, 2] = c * n[:, 1] - s * n[:, 2], s * n[:, 1] + c * n[:, 2]
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        p[:, 1], p[:, 2] = c * p[:, 1], s * p[:, 1]
        model.add(part, paint, (p + center, n, faces))


def sidecar(model, pad, roll, pipe):
    # Loft a hollow tub. The keel sweeps up behind the footwell to clear the third tire.
    a = np.linspace(0, tau, 64, endpoint=False)
    x = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .56
    z = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .56
    lip = 5.68 + .87 * z ** 6
    base = 2.48 + 2.18 * np.clip((z - .38) * 2.85, 0, 1)

    def ring(width, length, height):
        return np.stack((TUB + width * x, height, length * z), axis=1)

    rows = np.array([ring(2.63, 4.97, base), ring(3, 5.38, base + .14),
                     ring(3.18, 5.57, base + .52), ring(3.25, 5.62, lip - .43),
                     ring(3.17, 5.61, lip), ring(2.98, 5.33, lip),
                     ring(2.95, 5.28, lip - .36), ring(2.86, 5.15, base + .55),
                     ring(2.6, 4.94, base + .32)])
    normal = np.cross(np.gradient(rows, axis=0), np.roll(rows, -1, axis=1) - np.roll(rows, 1, axis=1))
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    count = len(a)
    faces = []
    for i in range(count):
        j = (i + 1) % count
        faces.extend([(i, j, j + count), (i, j + count, i + count)])
    for i, paint in enumerate([NAVY, NAVY, BUTTER, BRASS, NAVY, NAVY, DENIM, DENIM]):
        model.add("body", paint, (np.vstack(rows[i:i + 2]), np.vstack(normal[i:i + 2]), faces))
    pipe(NAVY, np.vstack((rows[4], rows[4, 0])), .18)
    pipe(OAT, np.vstack((rows[3], rows[3, 0])), .075)

    # The boots rest at 3. The seated thighs hang 1.38 below the hips, so
    # scoop out the cushion in front of the raised back over the wheel.
    pad("body", NAVY, (TUB, 2.36, -1.21), (3.04, .55, 4.17))
    pad("body", DENIM, (TUB, 2.83, -1.96), (2.95, .17, 3.29))
    pad("body", NAVY, (TUB, 3, 1.76), (2.98, .39, 1.46))
    pad("body", SADDLE, (TUB, 3.38, 1.94), (2.89, .24, 1.63))
    pad("body", NAVY, (TUB, 4.66, 4.18), (2.91, .12, 1.36))
    pad("body", SADDLE, (TUB, 4.27, 3.81), (2.86, .75, .72))
    pad("body", PIPING, (TUB, 5.29, 4.68), (2.56, .87, .51), .73)
    for dx in (-1.28, 0, 1.28):
        pad("body", SADDLE, (TUB + dx, 5.58, 4.24), (.11, .11, .07), 1)
    roll("body", NAVY, (10.8, RADIUS, 5.25), .29, 1.8)
    pipe(NAVY, [(9.8, 2.49, 2.22), (9.8, RADIUS, 5.25)], .26)
    roll("body", BRASS, (12.54, RADIUS, 5.25), .4, .14)
    mudguard(model, "body", (11.29, RADIUS, 5.25))
    # The strut passes behind the driver's heel.
    roll("body", NAVY, (4.6, 2.57, 2.97), .32, 3.45)
    for dx in (1.95, 5.98):
        roll("body", BRASS, (dx, 2.57, 2.97), .44, .22)
    pipe(DENIM, [(5.8, 2.57, 2.97), (6.76, 4.94, 2.97)], .29)

    # A bowed windscreen with a brass edge and a pair of reflected streaks.
    p, n, faces = superquadric((0, 0, 0), (2.78, 1.19, .13), .6, .65, None, 10, 32)
    p[:, 2] += .138 * p[:, 0] ** 2 + .22 * p[:, 1]
    n[:, 0] -= .276 * p[:, 0] * n[:, 2]
    n[:, 1] -= .22 * n[:, 2]
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    model.add("body", SKY, (p + (TUB, 7.13, -5.27), n, faces))
    arc = [(TUB + dx, 8.31 - .013 * dx ** 4, -5.02 + .138 * dx ** 2) for dx in np.linspace(-2.65, 2.65, 25)]
    pipe(BRASS, arc, .088)
    for dx, h in [(-1.26, .53), (-.79, .29)]:
        pipe(OAT, [(TUB + dx, 7.06, -5.42 + .138 * dx ** 2),
                   (TUB + dx + .29, 7.06 + h, -5.42 + .138 * (dx + .29) ** 2 + .22 * h)], .071)
    for side in (-1, 1):
        pipe(NAVY, [(TUB + side * 2.56, 5.85, -4.22), (TUB + side * 2.64, 7.75, -4.03)], .12)
        pad("body", RED, (TUB + side * 1.62, 5.31, 5.39), (.51, .25, .2), .85)

    # A salvaged panel, one replacement screw and a wooden peg pinching the rim.
    pad("body", DENIM, (TUB, 4.38, -5.54), (1.34, .69, .14))
    for dx in (-.99, .99):
        for dy in (-.39, .39):
            paint = RED if dx < 0 and dy > 0 else BRASS
            pad("body", paint, (TUB + dx, 4.38 + dy, -5.68), (.14, .14, .08), 1)
    pipe(OAT, [(TUB - .56, 4.46, -5.69), (TUB, 4.2, -5.69), (TUB + .56, 4.46, -5.69)], .085)
    for side in (-1, 1):
        tilt = rotation_to((-side * .24, 1, 0))
        at = (TUB + 2.79 + side * .2, 6.19, -4.31)
        model.add("body", PIPING, superquadric(at, (.12, .72, .18), .42, .5, tilt, 6, 12))
    pad("body", NAVY, (TUB + 2.79, 6.27, -4.31), (.17, .17, .23), 1)


def build() -> None:
    model = MeshModel("motorcycle")
    pivots = {}
    pad, roll, _ = parts(model, pivots)

    def pipe(paint, path, radius, part="body"):
        model.add(part, paint, tube(path, radius, 8)[0])

    for i, center in enumerate([(0, RADIUS, -AXLE), (0, RADIUS, AXLE), (11.29, RADIUS, 5.25)]):
        part = f"wheel_{i}"
        pivots[part] = center
        wheel(model, roll, part)
    mudguard(model, "body", (0, RADIUS, AXLE))
    roll("body", BRASS, (0, RADIUS, AXLE), .41, 1.66)
    # Battery cassette with blue cooling fins inside the frame rails.
    pad("body", NAVY, (0, 3.04, -.19), (1.21, 1.38, 2.19))
    for y in (2.33, 2.79, 3.25, 3.71):
        pad("body", DENIM, (0, y, -.36), (1.37, .115, 1.83))
    for side in (-1, 1):
        x = side * 1.28
        pipe(NAVY, [(x, RADIUS, AXLE), (x, 1.57, 1.88), (x, 1.55, -1.86),
                    (x, 2.13, -2.52), (x, 5.43, -3.14)], .22)
        pipe(BRASS, [(x, RADIUS, AXLE), (x, 4.59, 2.76)], .2)
        roll("body", BUTTER, (x, 3.22, 1.65), .69, .17)
        roll("body", NAVY, (side * 1.45, 3.22, 1.65), .35, .08)
        # Match the boot's pitch and outward cant around its sole center.
        tilt = rotation_to((0, cos(.52), sin(.52))) @ rotation_to((-side * sin(.18), cos(.18), 0))
        step = np.array((side * 3.5, 2.5, -1))
        pipe(NAVY, [(x, 1.74, -.7), step + tilt @ (0, -.39, 0)], .24)
        for paint, drop, radii in [(BRASS, .35, (.48, .19, 1.31)), (INK, .14, (.46, .14, 1.26))]:
            model.add("body", paint, superquadric(step + tilt @ (-side * .25, -drop, 0), radii, .48, .53, tilt, 6, 12))

    # Taper the tank toward the saddle, then add a brass cap and piped upholstery.
    p, n, faces = superquadric((0, 0, 0), (1.54, 1.23, 1.97), .81, .85, None, 12, 24)
    taper = 1 - .16 * p[:, 2]
    n[:, 0] /= taper
    n[:, 2] += .16 * p[:, 0] * n[:, 0]
    p[:, 0] *= taper
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    model.add("body", BUTTER, (p + (0, 5.25, -3.33), n, faces))
    pad("body", NAVY, (0, 6.42, -3.46), (.56, .14, .54), 1)
    pad("body", BRASS, (0, 6.56, -3.46), (.37, .09, .36), 1)
    pad("body", NAVY, (0, 4.45, 1.6), (1.28, .42, 3.34))
    pad("body", SADDLE, (0, 5.02, 1.66), (1.21, .48, 3.17))
    pad("body", PIPING, (0, 5.12, 1.66), (1.24, .094, 3.17))
    pad("body", NAVY, (0, 4.71, 6.74), (.89, .43, .57))
    pad("body", RED, (0, 4.74, 7.21), (.63, .3, .22), .85)

    # Steering axis runs through the front axle. Sweep the bars back to the palms.
    pivots["stem"] = (0, RADIUS, -AXLE)
    mudguard(model, "stem", (0, 0, 0))
    roll("stem", BRASS, (0, 0, 0), .39, 1.73)
    for side in (-1, 1):
        x = 1.43 * side
        pipe(NAVY, [(x, 0, 0), (x, 5.04, .73)], .24, "stem")
        pipe(BRASS, [(x, .51, .074), (x, 2.25, .326)], .29, "stem")
        for y in (2.47, 2.78, 3.09, 3.4):
            pad("stem", NAVY, (x, y, y * .145), (.34, .12, .34), 1)
        pipe(NAVY, [(0, 5.44, .72), (side, 5.64, .82), (side * 1.62, 7.1, .9),
                    (side * 2.65, 7.1, .9)], .24, "stem")
        roll("stem", SADDLE, (side * 2.65, 7.1, .9), .42, 1.11)
        for dx in (1.64, 3.66):
            roll("stem", BRASS, (side * dx, 7.1, .9), .46, .12)
    pad("stem", NAVY, (0, 4.96, .74), (1.67, .61, .43))
    pad("stem", BUTTER, (0, 5.63, .84), (.75, .51, .6))
    # Fixed headlight bucket with an emissive lens.
    for paint, z, r, depth in [(NAVY, -5.92, 1.56, 1.2), (BUTTER, -6.63, 1.54, .64),
                               (BRASS, -7.15, 1.32, .31), (LAMP, -7.39, 1.09, .36)]:
        lens = superquadric((0, 6.87, z), (r, depth, r), .76, 1, rotation_to((0, 0, -1)), 8, 24)
        model.add("emit_headlight" if paint == LAMP else "body", paint, lens)
    sidecar(model, pad, roll, pipe)
    write(model, pivots)


if __name__ == "__main__":
    build()
