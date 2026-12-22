"""The Maybe Shed's mural painter. Run with python tools/voxgen/cute392_maybe_robot.py."""
from math import cos, degrees, pi, radians, sin, sqrt
from pathlib import Path

import numpy as np

from check_cute_model import check_classic
from cute_fill_plants import _strips, _turned
from cute_mesh_glb import MeshModel, rotation_to, tube
from cute_near_lab import _oval
from cute_structures import CREAM, INK, ORANGE, TEAL, YELLOW

MILK, WHITE, BLUSH = "#FFF0CA", "#FFFEF5", "#FF8D8D"
NAVY, PETROL, SEA = "#20213C", "#27566A", "#16868E"
MINT, BERRY, PINK = "#AAFFE4", "#F23964", "#FF95A4"
COPPER, WOOD, STEEL, SILVER = "#C55532", "#AA6250", "#62617A", "#C2C5CD"
LILAC, OCHRE = "#53547B", "#D98D4F"
UP, FRONT = (0, 1, 0), (0, 0, -1)


def oval(m, part, color, center, radii, profile=1, section=1, lat=6, lon=12, axis=UP):
    m.add(part, color, _oval(center, radii, profile, section, rotation_to(axis), lat, lon))


def turn(m, part, center, axis, sides, start, *bands):
    """Lathe one continuous profile, sharing normals across the paint boundaries."""
    profile = [start]
    for color, points in bands:
        profile.extend(points)
    pos, normal, _ = _turned(profile, sides, center, axis)
    first = 0
    for color, points in bands:
        rows = len(points) + 1
        span = slice(first * sides, (first + rows) * sides)
        m.add(part, color, (pos[span], normal[span], _strips(rows, sides)))
        first += len(points)


def mount(m, assembly, origin, lean, yaw=0, pitch=0):
    """Turn a tool in its grip, then tip it forward or to one side."""
    a = radians(lean)
    rot = np.array([[cos(a), -sin(a), 0], [sin(a), cos(a), 0], [0, 0, 1]])
    t = radians(pitch)
    rot = rot @ np.array([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]])
    b = radians(yaw)
    rot = rot @ np.array([[cos(b), 0, sin(b)], [0, 1, 0], [-sin(b), 0, cos(b)]])
    for part, colors in assembly.parts.items():
        for color, chunks in colors.items():
            for p, n, f in chunks:
                m.add(part, color, (p @ rot.T + origin, n @ rot.T, f))


def beam(center, size, bevel, across=False):
    """Roll the rounded section into the end caps on the rail and its sleepers."""
    w, h, length = size
    points, normals = [], []
    for end, cap in ((-1, True), (-1, False), (1, False), (1, True)):
        z = end * (length if cap else length - bevel)
        radius = bevel * (.24 if cap else 1)
        for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for step in (0, 1):
                a = (i + step)*pi/2
                x = sx*(w-bevel) + radius*cos(a)
                y = sy*(h-bevel) + radius*sin(a)
                points.append((x, y, z))
                normals.append((0, 0, end) if cap else (cos(a), sin(a), 0))
    faces = _strips(4, 8)
    for base in (0, 24):
        faces.extend((base, base+i, base+i+1) for i in range(1, 7))
    rot = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]]) if across else np.eye(3)
    return points @ rot.T + center, normals @ rot.T, faces


def trolley(m):
    for x in (-11.5, -3.5, 4.5, 12.5):
        m.add("ties", WOOD, beam((x, .5, 1), (1.5, .5, 9), .43))
        for z in (-7.05, 9.05):
            turn(m, "ties", (x, 1, z), UP, 8, (.5, -.12),
                 (YELLOW, [(.43, .16), (0, .21)]))
    for z in (-5, 7):
        m.add("rail", STEEL, beam((0, 1.72, z), (.88, .72, 14), .24, True))
        m.add("rail", SILVER, beam((0, 2.56, z), (1.14, .44, 14), .28, True))
        for x in (-1, 7):
            turn(m, "rollers", (x, 5.6, z), (0, 0, np.sign(z)), 18, (0, -1.76),
                 (INK, [(2.42, -1.76), (2.65, -1.38), (2.65, 1.13),
                        (2.36, 1.64), (1.83, 1.73)]),
                 (ORANGE, [(1.54, 1.97)]), (YELLOW, [(.9, 2.04)]),
                 (CREAM, [(.73, 2.29), (0, 2.34)]))
    oval(m, "cart", PETROL, (3, 5.6, 1), (7.6, 1.55, 5.35), .4, .35, 4, 16)
    oval(m, "cart", SEA, (3, 7.45, 1.5), (8, 1.25, 6.8), .55, .63, 6, 20)

    # A big spill directly below the brush has reached the sleeper.
    for x, color, w, dx, length in ((-11.36, BERRY, 2.14, -.49, 1.13),
                                    (2.87, YELLOW, 1.45, .26, .55),
                                    (11.43, TEAL, 1.94, .55, .84)):
        oval(m, "paint", color, (x, 2.95, -5), (w, .35, 1.39), .7, 1, 4, 12)
        oval(m, "paint", color, (x+dx, 3.14-length, -6.04), (.34*w, length, .52), .71, 1, 4, 8)
    oval(m, "paint", BERRY, (-10.8, 2.79, -6.04), (.52, .54, .48), lat=4, lon=8)
    oval(m, "paint", BERRY, (-11.67, 1.03, -6.72), (1.21, .3, 1.16), .7, 1, 4, 10)
    oval(m, "paint", BERRY, (-8.61, 3, -5.51), (.46, .19, .42), lat=3, lon=8)
    oval(m, "paint", PINK, (-12.01, 3.26, -5.24), (.58, .12, .21), lat=3, lon=8)


def goggle(m):
    # The socket tips up so the cheek and mouth are visible below its lower lip.
    center = np.array([3.48, 19.5, -6.48])
    axis = np.array([0., sin(.31), -cos(.31)])
    turn(m, "eye", center, axis, 36, (5.62, -4.5),
         (COPPER, [(6.34, -.4)]),
         (ORANGE, [(6.7, .48), (6.57, 1.4)]),
         (YELLOW, [(6.16, 1.98), (5.68, 2.09)]),
         (INK, [(5.15, 2.26)]),
         (WHITE, [(4.37, 2.88), (3.35, 3.4), (2.1, 3.8), (0, 4)]))

    # A near miss. The wet daub wraps over the brass without hiding the pupil.
    right = np.array([1, 0, 0])
    up = np.cross(right, axis)
    rim = np.column_stack((right*cos(.25) - up*sin(.25), right*sin(.25) + up*cos(.25), -axis))
    for x, h, depth, w, r, d, color in (
        (1.86, 6.19, 1.14, 1.62, .62, 1.13, TEAL),
        (1.46, 5.62, 2.07, .71, 1.21, .62, TEAL),
        (2.63, 5.54, 1.95, .6, .72, .48, TEAL),
        (-.43, 6.52, 1.08, .41, .33, .43, TEAL),
        (1.54, 6.48, 1.95, .45, .22, .27, MINT),
    ):
        rot = rim @ rotation_to((x, h, 0))
        m.add("paint", color, _oval(center + rim @ [x, h, -depth], (w, r, d), .78, 1, rot, 5, 12))

    # Spherical cap with the pupil displaced towards the brush. The glints
    # ride the same curved surface as the iris, even in profile.
    pivot = center - 4.6 * axis
    look = axis + np.array([-.17, .085, .025])
    look /= np.linalg.norm(look)
    cap = rotation_to(look)
    turn(m, "eye", pivot, look, 32, (4.04, 7.24),
         (PETROL, [(4.04, 7.78)]), (SEA, [(3.8, 7.96)]), (TEAL, [(3.46, 8.14)]),
         (NAVY, [(2.7, 8.44), (1.5, 8.72), (0, 8.86)]))
    for x, y, r, color in ((1.16, 1.48, 1.27, WHITE), (-1.72, -.66, .61, MINT)):
        direction = cap @ [x, sqrt(8.86**2 - x*x - y*y), y] / 8.86
        oval(m, "eye", color, pivot + direction * 8.83, (r, .25, r), .72, 1, 4, 14, direction)
    # Cooler reflection of the floor along the bottom of the lens.
    reflection = [pivot + cap @ [2.76*sin(a), 8.35, -2.76*cos(a)] for a in np.linspace(-.43, .83, 9)]
    m.add("eye", LILAC, tube(reflection, .22, 5))


SHELL_RADIUS = 9.0  # Nominal radius for wrapping flat artwork around the bell.
SHELL = (
    (CREAM, [(5.7, 7.1), (7.33, 7.83), (8.29, 8.5), (8.91, 9.23)]),
    (MILK, [(9.35, 10.72), (9.54, 12.6), (9.54, 15.36)]),
    (ORANGE, [(9.54, 17.18)]),
    (MILK, [(9.38, 19.27), (8.82, 21.4), (7.9, 23), (6.49, 24.3), (4.55, 25.12), (0, 25.55)]),
)


def decal(m, part, color, angle, height, x, y, thickness=0):
    """Drape a soft-edged shape over the changing radius of the shell."""
    radius, level = np.array([p for _, profile in SHELL for p in profile]).T
    rows = []
    # Only the broad mural needs extra rings to follow the dome.
    rings = [(0, .21)]
    if max(np.ptp(x), np.ptp(y)) > 6:
        rings.extend([(.4, .21), (.74, .2)])
    if len(x) >= 12 or thickness:
        rings.append((.92, .18))
    # Sink the perimeter into the layer below, including the tongue,
    # cheek highlights and the different coats of the painted portrait.
    rings.append((1, -.14))
    for scale, lift in rings:
        a = radians(angle) + scale*x/SHELL_RADIUS
        h = height + scale*y
        d = np.interp(h, level, radius) + lift + thickness
        rows.append(np.column_stack((3 + d*np.sin(a), h, 1.55 - d*np.cos(a))))
    grid = np.array(rows)
    tangent = np.roll(grid, -1, 1) - np.roll(grid, 1, 1)
    normals = np.cross(tangent, np.gradient(grid, axis=0))
    normals[0] = np.mean(normals[1], axis=0)
    if len(rows) == 2:
        normals[1] = normals[0]
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    m.add(part, color, (grid.reshape(-1, 3), normals.reshape(-1, 3), _strips(len(rows), len(x))))


def splat(m, color, angle, height, width, length, phase=None):
    count = 40 if phase is not None else 10
    t = np.arange(count) * 2*pi/count
    r = 1 if phase is None else 1 + .25*np.sin(5*t+phase) + .14*np.cos(3*t)
    decal(m, "paint", color, angle, height, r*np.cos(t)*width, r*np.sin(t)*length)


def portrait(m):
    """A wet practice copy of the Maybe Shed mural, right down to Vance's extra nose."""
    def dab(color, dx, dy, w, h, layer, sides=12):
        t = np.arange(sides)*2*pi/sides
        r = 1 + .034*np.sin(5*t+.6) + .027*np.sin(3*t) if layer < 2 else 1
        decal(m, "paint", color, 169 + degrees(dx/SHELL_RADIUS), 20.71 + dy + .09*dx,
              w*r*np.cos(t), h*r*np.sin(t), layer*.23)

    dab(TEAL, 0, 0, 4.4, 3.35, 0, 32)
    dab(TEAL, 1.61, -3.4, .53, 1.54, 0)
    dab(TEAL, 2.73, -2.77, .38, 1.01, 0)
    dab(TEAL, -5.14, .71, .41, .42, 0, 9)
    dab(YELLOW, 0, 0, 3.71, 2.8, 1, 30)
    for x in (-1.58, 1.58):
        dab(INK, x, .82, .42, .48, 2)
    dab(INK, 0, -1.44, 1.1, .22, 2)
    for x, y in ((-.16, -.19), (1.61, -.37)):
        dab(BERRY, x, y, .77, .66, 2, 14)
        dab(PINK, x+.18, y+.2, .24, .16, 3, 8)


def smile(m):
    # An open grin with a peek of pink tongue under the big lens.
    t = np.arange(28)*2*pi/28
    x = np.cos(t)
    decal(m, "smile", NAVY, 3, 10.5, 2.54*x, 1.19*np.sin(t) + .99*x*x - .19*x)
    decal(m, "smile", BLUSH, 3, 10.17, 1.32*x, .48*np.sin(t) + .13*x*x, .24)
    for side in (-1, 1):
        decal(m, "cheeks", BLUSH, 3+side*32, 11.88, 1.81*x, .98*np.sin(t) + side*.24*x)
        decal(m, "cheeks", MILK, 6+side*32, 12.13, .5*x[::4], .22*np.sin(t[::4]), .24)


def body(m):
    # A single cream bell with a soft chin and a band for the monocle.
    turn(m, "shell", (3, 0, 1.55), UP, 36, (0, 7), *SHELL)
    turn(m, "ear", (11.45, 16.25, 1.55), (1, 0, 0), 20, (3.3, -.6),
         (COPPER, [(3.46, .53)]), (ORANGE, [(3.28, 1.59), (2.86, 2)]),
         (YELLOW, [(2.28, 2.23)]), (PETROL, [(1.52, 2.22)]),
         (TEAL, [(1.22, 2.43), (0, 2.55)]))
    for y, w, z in ((11.1, 2.52, 10.65), (12.74, 3.34, 10.92), (14.38, 2.6, 10.89)):
        oval(m, "vents", PETROL, (3, y, z), (w, .5, 12-z), .75, .57, 4, 12)
    smile(m)
    goggle(m)
    splat(m, BERRY, 59, 19.6, 1.97, 1.72, .91)
    splat(m, BERRY, 76, 21.41, .64, .56)
    splat(m, BERRY, 83, 20.39, .29, .32)
    splat(m, YELLOW, 68, 11.89, 1.64, 1.49, -.5)
    splat(m, YELLOW, 85, 11.36, .49, .47)
    splat(m, TEAL, -127, 12.51, 1.99, 1.9, 1.8)
    splat(m, TEAL, -112, 11.92, .61, .58)
    splat(m, TEAL, -115, 10.65, .32, .32)
    portrait(m)


def overflow(pot, angle, width, drops, count):
    """A sheet of paint folding over the rolled rim, with uneven rounded fingers."""
    columns = []
    for t in np.linspace(-1, 1, count):
        a = angle + width*t
        reach = 0
        for x, w, length in drops:
            v = (t - x)/w
            reach += length * np.exp(-.28*v**2 - .85*v**4)
        inset = abs(t)**6
        low = 4.73 - reach
        wall = 4.9 + .09*low
        edge = [(4.2, 5.78), (5.02, 6.52), (5.72, 6.67), (6.28, 6.19),
                (6.25, 5.57), (5.79, 5.09), (wall + .5, low + .17),
                (wall + .42, low - .15), (wall - .17, low - .36)]
        columns.append([((r - .98*inset)*sin(a), y - .55*inset, -(r - .98*inset)*cos(a))
                        for r, y in edge])
    grid = np.array(columns)
    normals = np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1))
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    # Unlike a closed lathe, the two ends disappear separately inside the pail.
    faces = np.array(_strips(count, len(edge))).reshape(count - 1, len(edge), 2, 3)
    pot.add("paint", TEAL, (grid.reshape(-1, 3), normals.reshape(-1, 3), faces[:, :-1]))
    # Small glint on the fold, where the paint catches the light.
    p = grid[count//2, 3]
    oval(pot, "paint", MINT, p, (.73, .23, .24), .8, 1, 4, 8, (sin(angle), 0, -cos(angle)))


def paint_pot(m):
    p = MeshModel("pail")
    turn(p, "pot", (0, 0, 0), UP, 32, (0, -.28),
         (COPPER, [(4.76, -.28), (5.2, .02)]),
         (YELLOW, [(5.22, .59), (4.96, .76)]),
         (PETROL, [(5.37, 5.04)]),
         (YELLOW, [(5.95, 5.39), (5.95, 6.02), (5.54, 6.36), (5.13, 6.28)]),
         (ORANGE, [(4.84, 5.48)]))
    turn(p, "paint", (0, 0, 0), UP, 32, (5.07, 5.58),
         (SEA, [(4.68, 5.89)]), (TEAL, [(3.46, 6.01), (0, 5.81)]))
    overflow(p, -.24, 1.09, [(-.61, .18, 1.87), (-.08, .19, 3.94), (.5, .17, 1.26)], 41)
    overflow(p, 2.58, .69, [(-.33, .29, 2.95), (.39, .23, 1.25)], 23)
    shine = [(3.49*sin(a), 5.96, 3.49*cos(a)) for a in np.linspace(.11, 1.36, 9)]
    p.add("paint", MINT, tube(shine, .28, 5))
    oval(p, "paint", MINT, (-.79, 5.98, 3.38), (.53, .16, .44), lat=4, lon=8)

    # Fold the bail down against the back. The grip sits proud of the bucket.
    arc = [(5.69*cos(a), 3.41 - 2.12*sin(a), 5.83*sin(a)) for a in np.linspace(0, pi, 15)]
    p.add("bail", STEEL, tube(arc, .39, 6)[0])
    oval(p, "bail", ORANGE, (0, 1.34, 5.76), (.79, 2.35, .79), .46, 1, 5, 10, (1, 0, 0))
    for side in (-1, 1):
        oval(p, "bail", YELLOW, (5.32*side, 3.41, 0), (1.02, .74, 1.02),
             .48, 1, 4, 10, (side, 0, 0))
    a = -14
    # Rest the pail on the dome with the highest point on the original Y=32 plane.
    height = max(np.max(pos @ [sin(radians(a)), cos(radians(a)), 0])
                 for colors in p.parts.values() for chunks in colors.values() for pos, _, _ in chunks)
    mount(m, p, (4.77, 32 - height, 2.49), a)


def bristles(brush):
    """Fan of fluted bristles, with a scalloped tip and a heavy bead on one corner."""
    # Put samples at the two comb lines and the edges of the drips. The
    # rounded ends meet at x = +/-1, without a seam across the wet tip.
    across = np.array([-1, -.985, -.95, -.89, -.81, -.7, -.56, -.46, -.38, -.29,
                       -.24, -.17, -.07, .02, .1, .16, .24, .36, .45, .58, .68, .74,
                       .83, .91, .97, 1])
    x = np.r_[across, across[-2:0:-1]]
    count = len(x)
    z = np.sign(np.arange(-count//2, count//2)) * (1-x**4)**.25
    grooves = sum(np.exp(-((x-a)/.105)**2) for a in (-.46, .36))
    tip = 15.27 + .62*x - .37*grooves - 1.14*x**8 + .47*np.cos(7.1*x+.86)
    wet = (12.21 - 3.23*np.exp(-((x+.98)/.25)**4)
           - 2.06*np.exp(-((x+.07)/.2)**4) - 1.25*np.exp(-((x-.85)/.23)**4))
    rows = []
    for w, d, y, flute in [(2.31, 1.03, 8.22, .09), (2.57, 1.18, 8.72, .25),
                           (2.89, 1.37, wet, .32), (3.13, 1.72, wet+.16, .13),
                           (3.19, 1.81, wet+.56, .11), (3.25, 1.86, tip-.88, .19),
                           (3.15, 1.6, tip-.34, .12), (3.04, .96, tip-.05, .07),
                           (3.04, 0, tip+.12, 0)]:
        sweep = .4*np.maximum((y-12)/4, 0)**2
        rows.append(np.column_stack((w*x+sweep, np.broadcast_to(y, x.shape), (d - flute*grooves)*z)))
    grid = np.array(rows)
    normals = np.cross(np.gradient(grid, axis=0), np.roll(grid, -1, 1) - np.roll(grid, 1, 1))
    # Both sides share the tip ridge. Collapse its end triangles into the
    # last full ring so there are no fins along the outside of the brush.
    ends = [0, count//2]
    grid[-1, ends] = grid[-2, ends]
    normals[-1] = UP
    normals[-1, ends] = normals[-2, ends]
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    # Golden hair shows through between tufts below the paint.
    faces = np.array(_strips(3, count)).reshape(2, count, 2, 3)
    groove = (grooves + np.roll(grooves, -1)) > .88
    for mask, color in ((groove, OCHRE), (~groove, CREAM)):
        used, indices = np.unique(faces[:, mask].ravel(), return_inverse=True)
        brush.add("brush", color, (grid.reshape(-1, 3)[used], normals.reshape(-1, 3)[used], indices))
    brush.add("paint", BERRY, (grid[2:].reshape(-1, 3), normals[2:].reshape(-1, 3),
                               _strips(len(rows)-2, count)))
    # One fat run escaping past the edge of the ferrule.
    turn(brush, "paint", (-3.08, 0, 0), UP, 12, (0, 6.76),
         (BERRY, [(.45, 7), (.55, 7.44), (.38, 8.34), (.5, 9.85), (.62, 11.53), (0, 12.44)]))
    for side in (-1, 1):
        oval(brush, "paint", PINK, (-.08, 14.37, side*1.8), (.97, .34, .25),
             lat=4, lon=10, axis=(.23, .97, 0))
        oval(brush, "paint", PINK, (1.48, 13.96, side*1.67), (.37, .31, .24), lat=3, lon=8)


def brush_arm(m):
    # Two joint caps keep the copper linkage readable from either side.
    for x, y, z, r in ((-5.92, 14.05, .28, 3.28), (-10.98, 9.46, -1.91, 2.99)):
        turn(m, "arm", (x, y, z), FRONT, 18, (0, -2.51),
             (YELLOW, [(1.46, -2.48), (1.7, -2.31)]),
             (PETROL, [(r-.47, -2.19), (r, -1.62), (r, 1.61), (r-.47, 2.29)]),
             (ORANGE, [(r-.82, 2.68)]), (YELLOW, [(r-1.52, 2.79), (0, 2.8)]))
    oval(m, "arm", COPPER, (-10.98, 9.46, .59), (.27, .94, .17), .66, 1, 4, 8, (.81, .59, 0))
    oval(m, "arm", ORANGE, (-8.43, 11.88, -.76), (1.99, 3.84, 1.99),
         .42, 1, 4, 12, (5, 4.59, 2.19))
    oval(m, "arm", STEEL, (-10.33, 12.02, -5.03), (1.58, 4.55, 1.58),
         .38, 1, 4, 12, (1.6, 5.54, -7.31))
    oval(m, "mitt", YELLOW, (-9.96, 13.3, -6.95), (2.19, 1.03, 2.19),
         .46, 1, 4, 12, (1.6, 5.54, -7.31))

    grip = MeshModel("grip")
    oval(grip, "mitt", SEA, (-.21, .01, .44), (2.85, 2.57, 2.1), .79, .79, 6, 12)
    for y, half, dy in ((-1.37, 1.66, -.08), (.02, 1.98, .02), (1.41, 1.75, .14)):
        oval(grip, "mitt", TEAL, (-.73, y, -1.41), (.91, half, 1.39),
             .73, .77, 6, 12, (1, dy, 0))
    oval(grip, "mitt", MINT, (1.53, .55, -1.18), (1.1, 1.86, 1.38),
         .92, .93, 6, 12, (-.49, .88, -.2))

    brush = MeshModel("brush")
    turn(brush, "handle", (0, 0, 0), UP, 12, (0, -5.31),
         (COPPER, [(.87, -5.13), (1.14, -4.44)]),
         (ORANGE, [(1.01, -3.05), (.84, 3.51), (1.15, 5.97)]))
    # The ferrule flattens the round wooden handle into a broad paddle.
    oval(brush, "brush", PETROL, (0, 6.22, 0), (2.47, .81, 1.25), .46, .57, 4, 12)
    oval(brush, "brush", YELLOW, (0, 7.26, 0), (2.69, 1.22, 1.44), .34, .48, 5, 16)
    oval(brush, "brush", ORANGE, (0, 8.36, 0), (2.75, .31, 1.51), .58, .5, 4, 12)
    for x in (-1.57, 1.57):
        for z in (-1.36, 1.36):
            oval(brush, "brush", COPPER, (x, 7.22, z), (.4, .2, .4), .7, 1, 3, 8, FRONT)
    bristles(brush)
    mount(grip, brush, (0, 0, .5), 0, yaw=51, pitch=7)
    mount(m, grip, (-9.45, 15.28, -9.2), 6)


def maybe_robot():
    m = MeshModel("maybe_robot")
    m.roughness = .72
    trolley(m)
    body(m)
    paint_pot(m)
    brush_arm(m)
    return m


if __name__ == "__main__":
    model = maybe_robot()
    check_classic(model)
    out = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute" / "maybe_robot.glb"
    model.write_glb(out)
