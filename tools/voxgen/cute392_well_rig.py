"""Marmalade Patch well rig. Run with python tools/voxgen/cute392_well_rig.py.

Local units are 5 cm. The pipe string and bit share the Y axis, with the
handle and outlet pointing forward (-Z).
"""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from check_cute_model import check_classic
from cute_fill_plants import _strips, _turned
from cute_mesh_glb import MeshModel, rotation_to, tube
from cute_near_lab import _oval, _ring
from cute_structures import CELL, CREAM, INK, ORANGE, TEAL, YELLOW

ENAMEL, DEEP, DECK = "#83D3C4", "#27888C", "#56768F"
MILK, STEEL, CORAL, BLUSH = "#FFF7DA", "#C8E4EA", "#ED5940", "#FF9680"
GOLD = "#FFB33B"
FRONT = rotation_to((0, 0, -1))
SIDE = rotation_to((1, 0, 0))


def rounded_tube(path, radius, sides):
    """Continue the tube's end rings into hemispheres with matching seams."""
    points = np.asarray(path, dtype=float)
    _, normals, _ = tube(points, radius, sides)[0]
    rings = list(normals.reshape(len(points), sides+1, 3)[:, :-1])
    centers = list(points)
    for i, j in ((0, 1), (-1, -2)):
        tangent = points[i] - points[j]
        tangent /= np.linalg.norm(tangent)
        # Keep the two original rings as the equators of the caps.
        equator = rings[i]
        for angle in np.linspace(0, pi/2, 1 + max(2, sides//4))[1:]:
            ring = cos(angle)*equator + sin(angle)*tangent
            if i == 0:
                rings.insert(0, ring)
                centers.insert(0, points[i])
            else:
                rings.append(ring)
                centers.append(points[i])
    normals = np.array(rings)
    p = np.array(centers)[:, None, :] + radius*normals
    return p.reshape(-1, 3), normals.reshape(-1, 3), _strips(len(rings), sides)


class Rig(MeshModel):
    def oval(self, part, color, center, radii, profile=.4, section=1, rot=None, lat=6, lon=16):
        self.add(part, color, _oval(center, radii, profile, section, rot, lat, lon))

    def link(self, part, color, a, b, radius, sides=10):
        a, b = np.array(a), np.array(b)
        self.oval(part, color, (a+b)/2, (radius, np.linalg.norm(b-a)/2, radius),
                  .32, 1, rotation_to(b-a), 4, sides)

    def lathe(self, part, colors, profile, sides, origin=(0, 0, 0)):
        """Turn one continuous skin across adjoining bands of paint."""
        a = np.arange(sides)*tau/sides
        circle = np.column_stack((np.cos(a), np.zeros(sides), np.sin(a)))
        rows = np.array([r*circle + [0, y, 0] for r, y in profile])
        self.sweep(part, colors, rows + origin)

    def sweep(self, part, colors, points, along=False):
        """Skin closed sections. Paint across the path, or along it for the flight."""
        rows, sides, _ = points.shape
        across = np.roll(points, -1, axis=1) - np.roll(points, 1, axis=1)
        normals = np.cross(np.gradient(points, axis=0), across)
        normals /= np.linalg.norm(normals, axis=2, keepdims=True)
        faces = np.array(_strips(rows, sides)).reshape(rows-1, sides, 2, 3)
        if along:
            faces = faces.swapaxes(0, 1)
        start = 0
        for end, color in colors:
            used, indices = np.unique(faces[start:end], return_inverse=True)
            self.add(part, color, (points.reshape(-1, 3)[used],
                                   normals.reshape(-1, 3)[used], indices))
            start = end


def platform(m):
    # Rolled bumper, with a curved recess for the hose. Run the horizontal
    # surfaces all the way to the open bore so the deck has no centre plug.
    outline, outward = [], []
    for i, (x, z) in enumerate(((21, 21), (-21, 21), (-21, -21), (21, -21))):
        if i == 3:
            for u in np.linspace(-12, 12, 11):
                outline.append((u, -27 + 3*cos(pi*u/12)))
                outward.append((-.25*pi*sin(pi*u/12), -1))
        else:
            # Subdivide the long sides so their projections on the bore stay round.
            nx, nz = cos(i*pi/2), sin(i*pi/2)
            for u in (-10.5, 0, 10.5):
                outline.append((30*nx - u*nz, 30*nz + u*nx))
                outward.append((nx, nz))
        for a in np.linspace(i*pi/2, (i+1)*pi/2, 6):
            outline.append((x + 9*cos(a), z + 9*sin(a)))
            outward.append((cos(a), sin(a)))
    outline, outward = np.array(outline), np.array(outward)
    radial = outline / np.linalg.norm(outline, axis=1, keepdims=True)
    profile = [(1.6, 0), (.4, .5), (.4, 1.65), (0, 2.56),
               (.22, 3.25), (.83, 3.8), (1.9, 4), (2.5, 4)]

    def level(edge, y):
        return np.column_stack((edge[:, 0], np.full(len(edge), y), edge[:, 1]))

    rows = [level(5.4*radial, 0)]
    for inset, y in profile:
        rows.append(level(outline - inset*outward, y))
    rows.extend([level(5.4*radial, 4), level(5.4*radial, 0)])
    m.sweep("deck", [(3, INK), (7, ENAMEL), (10, DECK)], np.array(rows))

    for s in (-1, 1):
        for z in (-24, 24):
            x = 24*s
            m.oval("bolts", INK, (x, 4.23, z), (4.03, .73, 4.03), .42, lat=4, lon=12)
            m.oval("bolts", STEEL, (x, 5.61, z), (3.14, 1.3, 3.14), .37, lat=4, lon=8)
            m.oval("bolts", CELL, (x, 6.86, z), (1.78, .16, .55), .55, .55, lat=4, lon=8)
    for z in (16, 19.5, 23, 26.5):
        m.oval("deck", CELL, (6, 4.1, z), (3.8, .38, .83), .5, .45, lat=4, lon=8)

    # Flared porcelain guide with a safety-orange lip.
    m.lathe("collar", [(5, CREAM), (10, ORANGE), (13, INK)],
            [(11, 3.8), (11.7, 4.2), (11.6, 5.5), (10.2, 7.7), (9.75, 8),
             (9.65, 8.15), (9.85, 8.8), (9.27, 9.77), (7.6, 10.27), (6.3, 10.12),
             (5.58, 9.6), (5, 9.35), (5, 3.5), (5.65, 3.5)], 24)
    for a in np.arange(6)*tau/6:
        m.oval("collar", YELLOW, (7.8*cos(a), 10, 7.8*sin(a)), (1.18, .84, 1.18),
               .32, lat=4, lon=8)


def frame(m):
    # Sweep the knees back to open a sightline to the screw from the sides.
    for s in (-1, 1):
        for x, z, r in ((s*21, 0, 6.5), (s*16, 16, 5.6)):
            profile = [(.91, 3.8), (1, 4.65), (1, 5.38), (.94, 6), (.93, 7.65),
                       (.84, 8.63), (.73, 8.92), (.74, 9.68), (.67, 10.65),
                       (.56, 10.96), (.25, 10.96)]
            m.lathe("shoes", [(3, INK), (6, CREAM), (10, ORANGE)],
                    [(k*r, y) for k, y in profile], 16, (x, 0, z))

        def spar(y):
            t = (y-9)/41
            bow = sin(pi*t)
            return np.array((s*(21 - 15*t + 4*bow), y, 2.55*bow**2))

        def rear(y):
            t = (y-9)/41
            bow = sin(pi*t)
            return np.array((s*(16-10*t+3.7*bow), y, 16-12*t+1.5*bow))

        a = np.arange(12)*tau/12
        section = np.column_stack((np.cos(a), np.zeros_like(a), np.sin(a)))
        section = np.sign(section) * np.abs(section)**.68
        section[:, 2] *= .88  # Leave a clearer view of the bit from the sides.
        rows = [spar(y) + section*(3.72 - .024*(y-9)) for y in np.linspace(8, 51, 11)]
        m.sweep("mast", [(10, ENAMEL)], np.array(rows))
        m.add("braces", DEEP, tube([rear(y) for y in np.linspace(8, 51, 10)], 2.47, 12)[0])
        for a, b, color in ((15, 15, CELL), (15, 31, CREAM), (31, 31, CELL)):
            m.add("braces", color, tube([rear(a), spar(b)], 1.32, 10)[0])
        for y in (15, 31):
            m.link("braces", ENAMEL, rear(y-2), rear(y+2), 3.07)
        for y, color in ((13, CELL), (35, DEEP), (44, CELL)):
            rot = rotation_to(spar(y+1)-spar(y-1))
            r = 4.31 - .021*(y-9)
            m.oval("bands", color, spar(y), (r, 1.9, r), .32, .62, rot, 4, 12)
            if y != 35:
                m.oval("bands", YELLOW, spar(y)+[0, 0, -r], (1.32, .56, 1.32),
                       .45, 1, FRONT, 4, 10)

        if s == -1:
            # A sticking plaster with two crossed stitches, wrapped over the shin.
            rot = rotation_to(spar(23)-spar(21))
            at = spar(22) + [0, 0, -3.03]
            m.oval("patch", ORANGE, at, (3, 4.15, .72), .48, .6, rot, 6, 12)
            for slope in (-1, 1):
                v = rot @ [1.34, 1.65*slope, 0]
                m.link("patch", MILK, at-v+[0, 0, -.73], at+v+[0, 0, -.73], .43, 8)

    # Arched tie in front of the spindle, second spreader between rear legs.
    for z, end, rise, color in ((-5.2, 15.2, 3.95, DEEP), (12.6, 13.1, -1.65, ENAMEL)):
        points = [(x, 35 + 1.85*(1-(x/end)**2), z + rise*(x/end)**2)
                  for x in np.linspace(-end, end, 9)]
        m.add("tie", color, rounded_tube(points, 2.16, 12))
        for s in (-1, 1):
            normal = np.array((s*abs(2*rise/end), 0, np.sign(z)))
            center = (s*end, 35, z+rise) + 2*normal/np.linalg.norm(normal)
            m.oval("tie", YELLOW, center, (1.66, .93, 1.66),
                   .47, 1, rotation_to(normal), 4, 10)
    m.oval("tie", INK, (0, 36.75, -7.1), (4.46, 1.19, 4.46), .48, 1, FRONT, 6, 16)
    water_mark(m, "tie", (0, 36.75, -8.13), 1)


def auger(m):
    m.add("bit", INK, _turned([(0, 0), (1.1, .8), (2.08, 3.2), (2.08, 22.6),
                                (0, 22.6)], 16))
    # Flare the flight only after it clears the throat. The bright edge makes
    # the individual turns readable against the dark core from above.
    section = [(1.65, 1.32), (3.76, 1.22), (4.54, .94), (4.78, .4),
               (4.78, -.46), (4.55, -.76), (3.95, -.92), (1.65, -1.27)]
    rows = []
    for y in np.linspace(1.85, 26.5, 61):
        a = tau*(y-1.3)/8.65 + 1.8
        scale = min((y-1.3)/3.7, 1 + .1*np.clip((y-10.5)/3, 0, 1), .55 + .33*(26.5-y))
        rows.append([(r*cos(a)*scale, y+h, r*sin(a)*scale) for r, h in section])
    m.sweep("bit", [(2, STEEL), (4, MILK), (8, "#7CA6BA")], np.array(rows), along=True)
    m.lathe("rod", [(2, INK), (6, YELLOW), (9, ORANGE), (10, CELL),
                    (14, YELLOW), (17, ORANGE), (19, INK)],
            [(2, 22), (2.24, 22.6), (2.24, 25.4), (3.22, 25.55),
             (3.65, 26.23), (3.65, 27.8), (3.25, 28.45), (3.17, 29.35),
             (2.86, 29.9), (2.24, 30), (2.24, 38.95), (3.19, 39),
             (3.7, 39.5), (3.7, 40.4), (3.53, 40.85), (4.18, 41.6),
             (4.18, 44.6), (3.95, 45.23), (4.65, 45.8), (4.65, 49)], 16)


def water_mark(m, part, center, size):
    """Raised drop and glint on the outward face of a badge."""
    section = [(0, -3.04), (1.45, -2.75), (2.49, -1.72), (2.64, -.6),
               (2.31, .48), (.44, 3.21), (0, 3.84)]
    p, n, f = _turned(section, 12)
    p[:, 2] *= .54
    n[:, 2] /= .54
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    m.add(part, TEAL, (p*size + center, n, f))
    side = np.sign(center[2])
    glint = np.array(center) + size*np.array([-.93*side, .65, 1.23*side])
    m.oval(part, MILK, glint, size*np.array([.62, .91, .4]), .92, lat=4, lon=8)


def visor(m):
    # Bend the whole display around a cylinder, then tip it up. The two eyes
    # look slightly outwards so the near one still reads in profile.
    rot = rotation_to((0, .4, -1))
    face = np.array([0, 52.16, -8.13])
    radius = 19

    def wrap(color, shape):
        p, n, f = shape
        theta = p[:, 0] / radius
        r = radius + p[:, 1]
        c, s = np.cos(theta), np.sin(theta)
        p[:, 0], p[:, 1] = r*s, r*c-radius
        # The outer surface is stretched by r/radius along the bend.
        nx, ny = n[:, 0]*radius/r, n[:, 1]
        n[:, 0], n[:, 1] = c*nx+s*ny, c*ny-s*nx
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        m.add("crown", color, (p @ rot.T + face, n @ rot.T, f))

    wrap(INK, _oval((0, 0, 0), (12.6, 2.26, 5.58), .53, .67, lat=10, lon=36))
    for s in (-1, 1):
        x = s*4.91
        wrap(TEAL, _oval((x, 2.1, .3), (1.93, .67, 2.73), .73, .87, lat=6, lon=16))
        wrap(MILK, _oval((x+.5, 2.69, 1.32), (.78, .31, .84), .92, lat=4, lon=12))
        wrap(BLUSH, _oval((s*8.15, 1.99, -1.86), (1.56, .37, .89), .9, lat=4, lon=12))
    smile = [(x, 2.32, -2.16+.34*x*x) for x in np.linspace(-2.02, 2.02, 9)]
    wrap(MILK, rounded_tube(smile, .61, 8))


def crown(m):
    def dome(x, radii, profile, section, sides, color=ORANGE):
        # Cut each shell at its equator so its edge sits inside the yellow brim.
        steps = 5
        p, n, f = _oval((x, 57.88, 0), radii, profile, section, lat=2*steps, lon=sides)
        base = steps*(sides+1)
        m.add("crown", color, (p[base:], n[base:], f[2*steps*sides:]-base))

    m.oval("crown", CREAM, (0, 53.3, 0), (12.55, 7.17, 7.8), .58, .75, lat=10, lon=28)
    m.oval("crown", YELLOW, (0, 57.88, -1.07), (13.52, 1.05, 9.72), .39, .7, lat=8, lon=36)
    dome(0, (12.68, 4.13, 8.21), .73, .69, 36)
    dome(0, (2.35, 5.12, 7.95), .61, .54, 20, GOLD)
    visor(m)
    for s in (-1, 1):
        dome(s*5.44, (1.25, 4.69, 7.12), .68, .66, 16)
        m.oval("pulley", DEEP, (s*11.83, 52.68, 0), (4.5, 1.64, 4.5), .44, 1, SIDE, 4, 16)
        m.oval("pulley", YELLOW, (s*13.26, 52.68, 0), (3.2, .97, 3.2), .51, 1, SIDE, 4, 12)
        m.link("pulley", ORANGE, (s*14.19, 51.03, 1.65), (s*14.19, 54.33, -1.65), .64, 8)

    # The rear sheave carries a water-drop badge in its deep hub.
    m.oval("pulley", CELL, (0, 53.6, 7.36), (6.57, 1.5, 6.57), .4, 1, FRONT, 6, 20)
    p, n, f = _ring((0, 0, 0), 5.31, .93, 1.1, 20, 8)
    m.add("pulley", YELLOW, (p @ FRONT.T + [0, 53.6, 8.78], n @ FRONT.T, f))
    water_mark(m, "pulley", (0, 53.6, 8.73), 1.12)


def pennant(m):
    m.add("staff", CELL, tube([(-8, 59, 0), (-8, 67, 0)], .84, 10)[0])
    m.oval("staff", YELLOW, (-8, 66.62, 0), (1.38, 1.38, 1.38), 1, lon=12)
    # Curl the tip toward the front so the flag still reads from the crank side.
    a = np.arange(8)*tau/8
    rows = []
    for t in np.linspace(0, 1, 19):
        mid = 61.64 + 1.71*sin(tau*t-.51) + 3.31*t
        half = 1.86*(1-t) + 2.3
        y = mid + half*np.sign(np.cos(a))*np.abs(np.cos(a))**.51
        z = 1.95*sin(1.83*pi*t) - 3.9*t + .64*np.sign(np.sin(a))*np.abs(np.sin(a))**.57
        rows.append(np.column_stack((np.full_like(a, -8.16 - 20.85*t), y, z)))
    # Round and seal the fly edge.
    center = rows[-1].mean(axis=0)
    edge = rows[-1]-center
    rows.append(center + [-.5, 0, 0] + edge*[0, .94, .71])
    rows.append(center + [-.72, 0, 0] + edge*[0, .84, .26])
    m.sweep("flag", [(2, DEEP), (5, MILK), (13, TEAL), (15, MILK), (20, TEAL)], np.array(rows))
    m.add("flag", TEAL, (rows[-1], np.tile([-1, 0, 0], (8, 1)),
                         [(0, i, i+1) for i in range(1, 7)]))


def motor(m):
    # Low enamel engine with a recessed starter wheel, tucked against the +X foot.
    m.oval("motor", CELL, (19, 5.67, -12.65), (9.61, 1.93, 7.59), .41, .47, lat=4, lon=20)
    m.oval("motor", ORANGE, (19, 8, -12.65), (9.45, 2.03, 7.36), .42, .52, lat=4, lon=20)
    m.oval("motor", CREAM, (19, 14.95, -12.65), (9.2, 7.2, 7.07), .45, .56, lat=10, lon=24)
    for s in (-1, 1):
        for z in (-15.4, -12.65, -9.9):
            m.oval("vents", CELL, (19 + 9*s, 14.14, z), (.46, 3.14, .76),
                   .49, 1, lat=4, lon=8)
    m.oval("cap", CELL, (22, 22, -11), (3.28, .82, 3.28), lat=4, lon=12)
    m.oval("cap", ORANGE, (22, 23.15, -11), (2.83, 1.2, 2.83), .52, lat=4, lon=12)

    m.oval("motor", INK, (19, 14, -19), (7.78, 1.5, 7.78), .32, 1, FRONT, 4, 24)
    p, n, f = _ring((0, 0, 0), 5.97, 1.27, 1.31, 24, 8)
    m.add("flywheel", YELLOW, (p @ FRONT.T + [19, 14, -21.37], n @ FRONT.T, f))
    at = np.array([19, 14, -21.28])
    for a in np.arange(3)*tau/3 + .25*pi:
        v = np.array([cos(a), sin(a), 0])*6
        m.add("flywheel", YELLOW, tube([at, at+v], 1.13, 8)[0])
    m.oval("flywheel", YELLOW, (19, 14, -21.84), (2.75, 1.94, 2.75), .45, 1, FRONT, 4, 12)
    m.add("crank", CORAL, rounded_tube([(19, 14, -24), (25, 20, -24)], 1.68, 12))
    m.oval("crank", MILK, (19, 14, -25.43), (1.14, .54, 1.14), .6, 1, FRONT, 4, 10)
    m.oval("crank", CELL, (25, 20, -27.08), (2.22, 2.76, 2.22), .52, 1, FRONT, 6, 12)
    m.oval("crank", YELLOW, (25, 20, -29.36), (1.78, .64, 1.78), .65, 1, FRONT, 4, 12)


def hose(m):
    # A soft bend between two rigid hose tails, dropping into the nose recess.
    path = []
    for t in np.linspace(0, 1, 31):
        drop = np.clip((t-.76)/.24, 0, 1)
        y = 8.32 - 2.43*t - 2.89*drop*drop*(3-2*drop) - .94*max(0, 1-10*t)
        path.append((-5.9*sin(pi*t)**2, y, -8.6-19.4*t))
    m.add("hose", INK, tube(path[::2], 2.03, 10)[0])
    for i, color, r in ((2, ORANGE, 2.59), (10, ENAMEL, 2.36),
                        (20, ENAMEL, 2.36), (25, ORANGE, 2.57)):
        m.link("hose", color, path[i-1], path[i+1], r)
    m.link("hose", YELLOW, path[13], path[17], 2.61, 12)
    m.add("hose", YELLOW, _turned([(1.4, 0), (2.53, 0), (3, .48), (3, 3.18),
                                    (2.62, 3.64), (1.65, 3.64), (1.4, 3.35), (1.4, 0)],
                                   16, (0, 3, -26.36), (0, 0, -1)))
    m.oval("hose", INK, (0, 3, -28.83), (1.61, .39, 1.61), .5, 1, FRONT, 4, 12)


def puddle(m):
    # A small leak at the hose has already attracted a rubber duck.
    a = np.arange(40)*tau/40
    r = 1 + .105*np.cos(4*a+.6) + .085*np.cos(3*a-.3) + .04*np.sin(7*a)
    # Scallop the pool away from the nearest bolt.
    r -= .17*np.exp(-((a-4.02)/.27)**2)
    rows = []
    # The inner edge of the water surface is buried in the duck's belly.
    for scale, y in ((.97, 3.9), (1, 4.23), (.97, 4.54), (.89, 4.66), (.1, 4.66)):
        rows.append(np.column_stack((-17.2 + 10.1*scale*r*np.cos(a), np.full_like(a, y),
                                     -15.6 + 8.6*scale*r*np.sin(a))))
    m.sweep("deck", [(1, DEEP), (4, TEAL)], np.array(rows))
    for start, end in ((.51, 1.54), (3.41, 4.06), (4.49, 5.45)):
        arc = [(-18+7.1*cos(t), 4.7, -15.2+6.28*sin(t)) for t in np.linspace(start, end, 6)]
        m.add("deck", MILK, rounded_tube(arc, .35, 6))

    # The bill points at the loose end of the hose.
    turn, size = .7, 1.1
    origin = np.array([-18.3, 4.52, -15.2])
    rot = np.array([[cos(turn), 0, sin(turn)], [0, 1, 0], [-sin(turn), 0, cos(turn)]])

    def duck(color, center, radii, profile=1, lat=6, lon=12, tilt=0):
        pos = origin + size*(rot @ center)
        axis = rot @ rotation_to((-sin(tilt), cos(tilt), 0))
        m.oval("deck", color, pos, size*np.array(radii), profile, 1, axis, lat, lon)

    duck(YELLOW, (0, 2.03, 0), (5.28, 3.2, 4.35), .83, 8, 16)
    duck(YELLOW, (-4.23, 3.72, 0), (1.71, 1.67, 2.22), .85)
    duck(YELLOW, (1.78, 6.19, 0), (3.71, 3.61, 3.71), .92, 8, 16)
    duck(CORAL, (5.23, 5.63, 0), (2.35, .95, 2.16), .66, 6, 12)
    for s in (-1, 1):
        duck(GOLD, (-.87, 2.27, 3.89*s), (2.91, 1.75, .78), .9)
        duck(INK, (3.82, 6.95, 2.74*s), (.8, .91, .8), .91, 6, 10)
        duck(MILK, (4.05, 7.24, 3.36*s), (.3, .3, .3), 1, 4, 8)
    # Same safety gear as the driller.
    duck(ORANGE, (1.11, 8.62, 0), (3.44, 2.59, 3.44), .75, 8, 20, .19)
    duck(GOLD, (1.01, 9.19, 0), (3.32, 2.58, .84), .71, 8, 16, .19)
    duck(CORAL, (1.57, 8.37, 0), (4.39, .62, 3.96), .6, 6, 20, .19)


def sample_tap(m):
    # A sampling tap on the rear leg. Leave the middle of the deck clear
    # so the flight can be seen between the bucket and the opposite brace.
    x, z = -4.5, 22
    path = [(-15.8, 23.7, 13)]
    path += [(-11.8-4*cos(a), 23.7, 18+4*sin(a)) for a in np.linspace(0, pi/2, 6)]
    path += [(x-2.8+2.8*sin(a), 20.9+2.8*cos(a), z) for a in np.linspace(0, pi/2, 6)]
    m.add("hose", YELLOW, tube(path, 1.65, 10)[0])
    m.oval("hose", CELL, (-15.8, 23.7, 15.68), (2.8, 1.24, 2.8), .43, 1, FRONT, 4, 12)
    m.oval("hose", ORANGE, (x, 20.85, z), (2.26, 1, 2.26), .41, lat=4, lon=12)
    m.add("hose", CELL, tube([(-10.25, 23.7, z), (-10.25, 27.4, z)], 1.11, 8)[0])
    m.oval("hose", CORAL, (-10.25, 27.52, z), (3.52, 1.16, 1.61), .57, .65, lon=12)
    m.oval("hose", MILK, (-10.25, 28.62, z), (.92, .38, .92), .6, lat=4, lon=8)
    m.add("hose", TEAL, _turned([(0, 13.93), (1.3, 14.28), (1.97, 15.11),
                                 (2, 16.09), (1.63, 17.2), (.68, 18.9), (.52, 20.3)],
                                12, (x, 0, z)))
    m.oval("hose", MILK, (x-.38, 16.45, z+1.89), (.55, .78, .42), .96, lat=4, lon=8)

    # Tapered enamel pail, rolled rim and a folded bail with a rubber grip.
    m.add("deck", ORANGE, _turned([(4.1, 3.93), (4.65, 4.31), (4.87, 4.95),
                                   (5.79, 11.35), (5.14, 11.35)], 20, (x, 0, z)))
    m.add("deck", CREAM, _ring((x, 11.45, z), 5.55, .83, .82, 20, 8))
    m.add("deck", TEAL, _turned([(5.35, 10.69), (4.95, 11.19), (0, 11.19)], 20, (x, 0, z)))
    m.add("deck", MILK, _ring((x, 11.17, z), 2.58, .32, .26, 16, 6))
    for s in (-1, 1):
        m.oval("deck", CELL, (x+s*5.68, 9.45, z), (1.26, .9, 1.26), .43, 1, SIDE, 4, 12)
    arc = [(x+6*cos(t), 9.45-2.1*sin(t), z+6*sin(t)) for t in np.linspace(0, pi, 13)]
    m.add("deck", STEEL, tube(arc, .49, 6)[0])
    m.link("deck", CELL, (x-2.49, 7.35, z+6), (x+2.49, 7.35, z+6), .88)


def well_rig():
    m = Rig("well_rig")
    m.roughness = .72
    platform(m)
    frame(m)
    auger(m)
    crown(m)
    pennant(m)
    motor(m)
    hose(m)
    puddle(m)
    sample_tap(m)
    return m


if __name__ == "__main__":
    rig = well_rig()
    check_classic(rig)
    rig.write_glb(Path(__file__).resolve().parents[2] / "assets/voxels_cute/well_rig.glb")
