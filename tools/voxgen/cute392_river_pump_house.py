"""West bank pump house. Run python tools/voxgen/cute392_river_pump_house.py.

Model coordinates are voxels, front at -Z. The wheel is a separate game asset.
"""
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, superquadric, tube

MILK, CREAM, HONEY = "#FFF6D9", "#FFE4AC", "#EBA458"
GOLD, ORANGE, RED = "#FFC857", "#FF8748", "#F04D40"
TILE, PEEL, RUSSET = "#F46A42", "#FF9C58", "#BF4938"
INK, BLUE, DEEP = "#303447", "#39647B", "#245065"
JADE, SEA, MINT = "#239DAD", "#4DDFCB", "#BEF6E2"
PINE, SAGE, LEAF = "#408479", "#85C8AB", "#A6DCB5"
WOOD, DOCK = "#CF8152", "#E8A46D"
UP, FRONT, BACK = (0, 1, 0), (0, 0, -1), (0, 0, 1)
MOUNT = (-13.5, 18, -3)


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def strips(rows, count):
    """Quad strips joining closed rings."""
    i = np.arange((rows - 1) * count)
    j = i + 1 - count * ((i + 1) % count == 0)
    return np.column_stack((i, j, j + count, i, j + count, i + count)).reshape(-1, 3)


def loaf(radii, profile, section, lat, lon):
    p, n, f = superquadric((0, 0, 0), radii, profile, section, lat=lat, lon=lon)
    # Snap cardinal points before bending the shells. Small powers amplify sin(pi).
    p[np.abs(n) < 1e-12] = 0
    p[::lon + 1] = p[lon::lon + 1]
    n[::lon + 1] = n[lon::lon + 1]
    return p, n, f


class House(MeshModel):
    def oval(self, part, color, center, radii, profile=1, section=1, lat=6, lon=12, rot=None):
        p, n, f = loaf(radii, profile, section, lat, lon)
        if rot is not None:
            p, n = p @ rot.T, n @ rot.T
        self.add(part, color, (p + center, n, f))

    def pad(self, part, color, center, size, radius, bevel, axis=UP, steps=2):
        """Rounded rectangular moulding with a flat centre and rolled edges."""
        x, y, z = np.array(size) * .5
        corners, edges = [], []
        for k, (u, v) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for a in np.linspace(k*pi/2, (k+1)*pi/2, steps+1):
                corners.append((u*(x-radius), 0, v*(z-radius)))
                edges.append((cos(a), 0, sin(a)))
        edges = np.array(edges)
        p, n = [], []
        for sign, inset in ((-1, 1), (-1, 0), (1, 0), (1, 1)):
            p.append(corners + edges*(radius-inset*bevel) + (0, sign*(y-(1-inset)*bevel), 0))
            n.append(edges if not inset else np.tile((0, sign, 0), (len(edges), 1)))
        count = len(edges)
        i = np.arange(1, count - 1)
        caps = np.column_stack((i*0, i, i+1))
        rot = rotation_to(axis)
        self.add(part, color, (np.vstack(p) @ rot.T + center, np.vstack(n) @ rot.T,
                               np.vstack((strips(4, count), caps, caps+3*count))))

    def turn(self, part, color, origin, axis, profile, sides=16):
        """Spin a (radius, distance) outline. Optional list of colours, one per strip."""
        a = np.arange(sides) * tau/sides
        radial = np.column_stack((np.cos(a), np.zeros(sides), np.sin(a)))
        p, n = [], []
        for (r, h), (dr, dh) in zip(profile, np.gradient(profile, axis=0)):
            p.append(r*radial + (0, h, 0))
            n.append((dh if r else 0)*radial - (0, dr, 0))
        rot = rotation_to(axis)
        p = np.vstack(p) @ rot.T + origin
        n = unit(np.vstack(n)) @ rot.T
        if isinstance(color, str):
            self.add(part, color, (p, n, strips(len(profile), sides)))
        else:
            assert len(color) == len(profile) - 1
            for i, paint in enumerate(color):
                sl = slice(i*sides, (i+2)*sides)
                self.add(part, paint, (p[sl], n[sl], strips(2, sides)))

    def disc(self, part, color, origin, axis, lo, hi, r, roll=.4, sides=16):
        self.turn(part, color, origin, axis, [
            (0, lo), (r-roll, lo), (r, lo+roll), (r, hi-roll), (r-roll, hi), (0, hi)
        ], sides)

    def band(self, part, color, xs, low, high, z, depth, roll):
        """Extrude a curved fascia along the front elevation."""
        p, n = [], []
        for x in xs:
            for edge, sign in ((low, -1), (high, 1)):
                slope = (edge(x+.01) - edge(x-.01))/.02
                for direction, inset in ((-1, 1), (-1, 0), (1, 0), (1, 1)):
                    dz = -sign*direction
                    p.append((x, edge(x)-sign*inset*roll, z+dz*(depth/2-(1-inset)*roll)))
                    n.append((0, 0, dz) if inset else (-sign*slope, sign, 0))
        self.add(part, color, (p, unit(np.array(n)), strips(len(xs), 8)))
        for end, sign in ((p[:8], -1), (p[-8:], 1)):
            self.add(part, color, (end, [(sign, 0, 0)]*8, [(0, i, i+1) for i in range(1, 7)]))


def pitch(x):
    # A bell roof, flattening into a broad brim.
    return 35.7 + 17.1*(1-(x/40)**2)**2


def canopy(m):
    xs = np.linspace(-38, 38, 25)
    m.band("roof", RUSSET, xs, lambda x: pitch(x)-2.6, pitch, 10, 41.5, .8)
    for z in (-10, 29.8):
        m.band("trim", CREAM, xs, lambda x: pitch(x)-4.4, lambda x: pitch(x)-.1, z, 4.4, 1.2)
    for x in (-37.75, 37.75):
        m.pad("trim", CREAM, (x, 33.72, 9.9), (4.5, 4.56, 44.1), 2.22, 1.32, steps=4)

    # Stagger three courses of convex clay scales. Each lower end lifts over
    # the next course. Bend the normals with the inverse transpose of the shear.
    # Sun-bleached near the ridge, deeper red at the scalloped edge.
    paints = ((PEEL, ORANGE, PEEL, ORANGE), (ORANGE, TILE, ORANGE, ORANGE, TILE),
              (TILE, "#E4553D", TILE, "#FA7842"))
    for side in (-1, 1):
        for row, (start, end) in enumerate(((0, 15.8), (11, 28.8), (24, 40))):
            cuts = (-12, -1, 10, 21, 32) if row != 1 else (-12, -5, 5, 15, 25, 32)
            for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
                rx, rz = (end-start)/2, (b-a)/2
                p, n, f = loaf((rx, 2.34, rz), .62, .63, 8, 16)
                # Ease the two outer corners of each tile uphill, leaving a
                # scallop at the lip and a straight edge tucked under its neighbour.
                u, v = (p[:, 0]+rx)/(2*rx), p[:, 2]/rz
                curl = 2.65 if row == 2 else 2
                p[:, 0] = side*(start + (2*rx-curl*v*v)*u)
                n[:, 0] /= 1-curl*v*v/(2*rx)
                n[:, 2] += n[:, 0]*2*curl*u*v/rz
                x = p[:, 0]
                p[:, 1] += pitch(x) + .12 + 2.45*(abs(x)-start)/(2*rx)
                p[:, 2] += (a+b)/2
                slope = -4*17.1*x/1600*(1-(x/40)**2) + side*2.45/(2*rx)
                n[:, 0] = side*n[:, 0] - slope*n[:, 1]
                m.add("roof", paints[row][i if side < 0 else -i-1], (p, unit(n), f))

    m.pad("ridge", RUSSET, (0, 54.4, 10), (7.6, 5.4, 44), 3.4, 1.6, steps=3)
    for z in (1, 17, 28):
        m.pad("ridge", HONEY, (0, 54.7, z), (8.6, 2.2, 6.35), 2.84, .52, BACK, 3)
    # Lip of the relief valve sits under RiverPumpSite.RELIEF_STEAM_AT.
    m.turn("ridge", [HONEY, GOLD, GOLD, GOLD, INK, INK], (0, 0, -10), UP,
           [(3.6, 53), (3.6, 56.6), (3.3, 57.7), (2.8, 58), (2.1, 57.9),
            (1.9, 57.4), (0, 57.4)])
    vent(m)


def sailor_cap(m, head, yaw):
    # Set the cap at a rakish angle. Its high shoulder defines the 64-voxel
    # height limit. The brim, band and stud all follow the tilt of the crown.
    tilt = .16
    basis = rotation_to((sin(tilt), cos(tilt), 0)) @ yaw
    axis = basis[:, 1]
    origin = head + yaw @ (.85, 0, .18)
    origin[1] = 64 - 5.36*sin(tilt) - 3*cos(tilt)
    crown = [(0, -1.1), (4.8, -1.1), (5.32, -.67), (5.35, .83), (6.16, 1.53),
             (6.14, 2.41), (5.36, 3), (3, 3.32), (0, 3.51)]
    m.turn("vent", [INK]*3 + [MILK]*5, origin, axis, crown, 28)
    m.oval("vent", INK, origin + basis @ (0, -.02, -4.55), (5.1, .56, 3.27),
           .8, 1, 6, 20, basis)
    m.disc("vent", GOLD, origin + basis @ (0, 1.31, -5.94), -basis[:, 2],
           -.76, .75, 1.35, .27, 12)


def vent(m):
    # A rubber duck in charge of river traffic. The dark strip of vent is
    # tucked between its belly and the copper flashing on the downhill side.
    x, z = 28.25, 10.7
    m.turn("vent", [RUSSET, RUSSET, HONEY, CREAM, DEEP, JADE], (x, 0, z), UP,
           [(0, 37), (6.65, 37), (6.65, 41.14), (6, 41.85), (5.5, 42.3), (5.5, 44.9),
            (7.2, 45.9)], 24)
    for a in np.arange(6)*tau/6:
        m.oval("vent", GOLD, (x+5.5*cos(a), 43.6, z+5.5*sin(a)), (.56, 1.55, .56), .4, 1, 4, 6)

    # Run the rings along the body so the last few follow the upturned tail.
    p, n, f = loaf((8.6, 11.2, 5.1), 1, .94, 18, 24)
    p, n = p[:, [0, 2, 1]], n[:, [0, 2, 1]]
    tail = np.maximum(0, p[:, 2]/11.2)
    taper = 1-.36*tail**3
    n[:, 0] /= taper
    n[:, 2] += (1.08*tail**2*p[:, 0]*n[:, 0] - 3*6.1*tail**2*n[:, 1])/11.2
    p[:, 0] *= taper
    p[:, 1] += 6.1*tail**3
    m.add("vent", GOLD, (p + (x, 48.52, z), unit(n), f))
    # One wing tucked along the roof, the other waving over the river.
    butter = "#FFDD77"
    m.oval("vent", butter, (x-6.98, 49.48, z+2.74), (2.48, 3.33, 5.68),
           lat=10, lon=16, rot=rotation_to((0, 1, -.45)))
    m.oval("vent", butter, (x+8.66, 52.69, z-3.58), (1.86, 7.15, 3.46),
           .87, 1, 12, 16, rotation_to((.35, 1, -.47)))

    # Tip the bill up towards the overhead camera.
    a = .21
    yaw = np.array([[cos(a), 0, sin(a)], [0, 1, 0], [-sin(a), 0, cos(a)]])
    rot = yaw @ rotation_to((0, 1, .24))

    head = np.array((x, 54.83, z-4.6))
    m.oval("vent", GOLD, head, (8.15, 6.55, 7.9), .88, 1, 16, 32)
    # A striped sailor collar dipping under the chin.
    m.turn("vent", [DEEP, DEEP, JADE, MILK, JADE, DEEP, DEEP],
           head + (0, -2.8, .79), (0, 1, -.25),
           [(5.4, -1.1), (7.28, -1.23), (7.86, -.9), (8.08, -.36),
            (8.1, .24), (7.89, .95), (7.55, 1.14), (5.2, 1.04)], 32)
    sailor_cap(m, head, yaw)

    # Raise the corners of both halves of the bill into a smile.
    for color, radii, offset in (("#9F3735", (3.19, .97, 3.28), (0, -3.32, -8.45)),
                                 ("#FF612B", (3.62, 1.09, 3.56), (0, -2.09, -8.92))):
        p, n, f = loaf(radii, .88, 1, 8, 20)
        p[:, 1] += .05*p[:, 0]**2
        n[:, 0] -= .1*p[:, 0]*n[:, 1]
        m.add("vent", color, ((p + offset) @ rot.T + head, unit(n) @ rot.T, f))

    # Shallow eye and cheek inlays tangent to the dome. Keep their long axes
    # upright and horizontal respectively as they wrap around the head.
    def tangent(normal):
        out = unit(np.array(normal))
        across = unit(np.cross(out, UP))
        return rot @ np.column_stack((across, np.cross(across, out), -out))

    for side in (-1, 1):
        eye = head + rot @ (side*4.44, .63, -6.53)
        plane = tangent((side*.65, .17, -1))
        m.oval("vent", INK, eye, (1.86, 2.06, .69), lat=8, lon=16, rot=plane)
        glint = eye + plane @ (.41, .66, -.61)
        m.oval("vent", MILK, glint, (.68, .71, .28), lat=6, lon=8, rot=plane)
        cheek = head + rot @ (side*6.26, -1.79, -4.82)
        m.oval("vent", "#FF8663", cheek, (1.72, .94, .48), lat=6, lon=12,
               rot=tangent((side*1.3, -.3, -1)))


def arch(x):
    return 25 + 15*sqrt(max(0, 1-(x/32)**2))


def structure(m):
    m.pad("stone", BLUE, (0, .94, 6), (74, 1.88, 46), 5, .64, steps=4)
    m.pad("deck", WOOD, (0, 1.73, 6), (73, 1.12, 45), 4.5, .5, steps=3)
    for i in range(5):
        m.pad("deck", DOCK, (0, 2.18, -11+8*i), (66, .54, 7.8), 1, .21, steps=1)

    # Keep the inside cool and dark behind the pump. Match the top of each
    # bulkhead to the underside of the roof all the way to the corner posts.
    m.band("back", SAGE, np.linspace(-33, 33, 13), lambda x: 2.1,
           lambda x: pitch(x)-1, 26.2, 4, .7)
    for y, c, h in ((5.4, PINE, 5.3), (8, CREAM, 1.5), (32.8, LEAF, 2.8)):
        m.pad("rails", c, (0, y, 26.6), (66, h, 5.4), 2, .55)
    # Pair of louvres just under the rear eaves.
    for y, width in ((38.4, 21), (42.7, 14)):
        m.pad("rails", PINE, (0, y, 28.24), (width, 1.4, 3.4), 1.68, .52, BACK, 3)
        m.pad("rails", LEAF, (0, y+.86, 28.93), (width, 1.84, 1.65), .8, .49, BACK)
    xs = np.linspace(-30.9, 30.9, 25)
    m.band("gable", PINE, xs, arch, lambda x: pitch(x)-1.4, -6.2, 4, .7)
    for a, b, part in ((-30.9, -18, "braces"), (-18, 18, "lintel"), (18, 30.9, "braces")):
        m.band(part, HONEY, np.linspace(a, b, 9), lambda x: arch(x)-1.44,
               lambda x: arch(x)+1.25, -6.3, 4.1, .72)
    for s in (-1, 1):
        m.pad("siding", SAGE, (s*33, 18.65, 10), (4.5, 33.3, 30), 2, .85)
        m.pad("siding", PINE, (s*33, 5.2, 10), (5.4, 5.6, 30), 2.1, .82)
        for z in (-5, 25):
            x = s*32.5
            m.pad("posts", CREAM, (x, 19.1, z), (7.1, 34.4, 7.5), 3.2, .8, steps=3)
            m.pad("shoes", TILE, (x, 5.6, z), (9, 7, 9), 3.65, 1.1)
            m.pad("shoes", GOLD, (x, 9, z), (8.1, 1.85, 8.2), 3.45, .6)
        porthole(m, s)
    level(m)
    crest(m)


def crest(m):
    # The centre of the arch is the station's enamel water badge.
    m.turn("crest", [HONEY, GOLD, GOLD, CREAM, DEEP, DEEP], (0, 45, 0), FRONT,
           [(8.2, 7.5), (8.2, 12.7), (7.9, 13.8), (7.1, 14.5), (6.1, 14.45),
            (5.9, 14.05), (0, 14.05)], 32)
    # Roll the belly of the drop into a drawn-out tip.
    m.turn("crest", SEA, (0, 44, -14.1), UP,
           [(0, -4.08), (1.33, -3.89), (2.5, -3.34), (3.31, -2.53),
            (3.77, -1.5), (3.88, -.52), (3.72, .46), (3.25, 1.49),
            (2.41, 2.61), (1.49, 3.91), (.8, 5.18), (.37, 5.97), (0, 6.15)], 24)
    m.oval("crest", MILK, (1.76, 44.6, -17.35), (.86, 1.29, .58), lat=6, lon=12)


def water(m, part, center, across, radius, flat=0):
    """Two waves clipped to a circular or capsule-shaped sight glass."""
    normal = np.cross(across, UP)
    for layer, color in enumerate((JADE, SEA)):
        p = []
        for x in np.linspace(-flat-radius, flat+radius, 37 if flat else 25):
            h = sqrt(max(0, radius**2 - max(0, abs(x)-flat)**2))
            wave = (.85 if layer == 0 else -1.65) + 1.14*sin(.46*x + layer*2.7)
            for y in (-h, np.clip(wave, -h, h)):
                p.append(center + x*np.array(across) + y*np.array(UP) + normal*layer*.11)
        faces = [(i, i+1, i+2) for i in range(len(p)-2)]
        m.add(part, color, (p, [normal]*len(p), faces))


def lifebuoy(m, s):
    """A round, candy-striped bumper framing the sight glass on each end."""
    # Put the four coral bands in the same surface as the cream rubber.
    # That keeps their edges clean even on the far side of the building.
    a = np.arange(40) * tau/40
    b = np.linspace(0, tau, 9)[:, None, None]
    axis = np.array((s, 0, 0))
    radial = np.column_stack((np.zeros(len(a)), np.cos(a), np.sin(a)))
    normals = np.cos(b)*radial + np.sin(b)*axis
    points = (s*37, 20, 10) + 10.12*radial + 1.68*normals
    triangles = strips(len(b), len(a))
    sector = triangles[:, 0] % 10
    coral = (sector >= 3) & (sector < 7)
    for paint, mask in ((MILK, ~coral), (RED, coral)):
        used, indices = np.unique(triangles[mask].ravel(), return_inverse=True)
        m.add("porthole", paint, (points.reshape(-1, 3)[used], normals.reshape(-1, 3)[used],
                                  indices.reshape(-1, 3)))


def minnow(m, s):
    # Twin fins and a round gold body in shallow relief on the pane. Both
    # fish swim towards the pump controls at the open end of the building.
    def bead(color, x, y, z, radii, tilt=0, lat=6, lon=12):
        m.oval("pane", color, (s*x, y, z), radii, lat=lat, lon=lon,
               rot=rotation_to((0, 1, tilt)))

    for d in (-1, 1):
        bead(ORANGE, 37.48, 18.66+d*1.23, 14.4, (.51, 1.15, 2.21), -d*.84)
    bead(GOLD, 37.69, 19.66, 9.12, (1.06, 3.1, 4.18), .23, 8, 16)
    bead(ORANGE, 38.52, 19.3, 10.48, (.48, 1.04, 1.7), -.32)
    bead(INK, 38.57, 20.54, 7.22, (.42, .84, .84))
    for y, z, r in ((21.35, 4.04, .75), (24.17, 6.32, 1.27), (25.6, 9.64, .61)):
        bead(MILK, 37.52, y, z, (.44, r, r), lat=4, lon=10)


def porthole(m, s):
    axis = (s, 0, 0)
    m.turn("porthole", [PINE, HONEY, GOLD, DEEP, DEEP], (0, 20, 10), axis,
           [(12.05, 34), (12.05, 35.4), (11.74, 36.6), (8.3, 37.22),
            (8, 37.04), (0, 37.04)], 32)
    lifebuoy(m, s)
    water(m, "pane", (s*37.1, 20, 10), (0, 0, -s), 8.06)
    minnow(m, s)
    # Glazing is also visible from inside the open bay.
    m.turn("porthole", [DEEP, CREAM, PINE], (0, 20, 10), axis,
           [(0, 30), (7.7, 29.8), (9.4, 30.1), (9.6, 31.2)], 20)


def level(m):
    # On the back a little floating duck is the pointer of a giant level gauge.
    for c, z, w, h, d, edge in ((PINE, 28.1, 49, 22, 2.8, .8),
                                (CREAM, 28.94, 47.4, 20.5, 3.18, 1.15),
                                (DEEP, 30.22, 42, 16.6, 1.2, .5)):
        m.pad("rails", c, (0, 20, z), (w, d, h), h/2-.02, edge, BACK, 7)
    water(m, "pane", (0, 20, 30.88), (1, 0, 0), 8.04, 12.7)
    for s in (-1, 1):
        x = 24.5*s
        m.pad("rails", PINE, (x, 20, 28.55), (7.35, 2.7, 8), 3.55, .87, BACK, 3)
        m.disc("rails", GOLD, (x+s*.76, 20, 0), BACK, 29.6, 31.44, 2.07, .51, 12)
        for y, w in ((16, 1.49), (20, 2.93), (24, 1.49)):
            m.oval("pane", MILK, (15.75*s, y, 31.08), (w, .61, .35), .52, .65, 4, 12)

    # A kicked-up tail, a paddle wing and a little wake below the float.
    p, n, f = loaf((7.44, 3.28, .78), .97, 1, 8, 20)
    tail = np.maximum(0, -p[:, 0]/7.44)
    p[:, 1] += 3.69*tail**4
    n[:, 0] += 4*3.69/7.44*tail**3*n[:, 1]
    m.add("pane", GOLD, (p + (-.65, 19.59, 31.1), unit(n), f))
    m.oval("pane", GOLD, (3.63, 23.24, 31.22), (3.79, 3.65, .75), lat=8, lon=16)
    m.oval("pane", ORANGE, (7.85, 22.56, 31.28), (2.33, 1.1, .55), .8, 1, 6, 12)
    m.oval("pane", INK, (4.64, 24, 31.82), (.86, .95, .18), lat=6, lon=12)
    m.oval("pane", ORANGE, (-1.96, 20, 31.8), (3.13, 1.74, .2), rot=rotation_to((.25, 1, 0)))
    for x, y, w in ((-5.65, 16.14, 2.3), (1.06, 15.33, 3.82)):
        m.oval("pane", MINT, (x, y, 31.01), (w, .45, .24), .66, .8, 4, 12)


def pipe_curve(m, color, path):
    """Sweep each pipe in a local frame so the two elbows meet without a twist."""
    angles = np.arange(20)*tau/20
    p, n = [], []
    for center, u, v in path:
        normal = np.cos(angles)[:, None]*u + np.sin(angles)[:, None]*v
        p.append(center + normal*3.1)
        n.append(normal)
    m.add("branch", color, (np.vstack(p), np.vstack(n), strips(len(path), 20)))


def return_bend(m, x, z):
    # A short sight tube on the exposed return. A cream elbow delivers the
    # flow straight into the side of the pump, above the coloured water line.
    m.turn("branch", [HONEY, GOLD, CREAM, SEA, JADE, DEEP, CREAM, GOLD, HONEY],
           (x, 0, z), UP, [(3.1, 9.5), (4, 9.85), (4, 11.1), (3.47, 11.58),
                           (3.47, 14.23), (3.47, 15.12), (3.47, 17.3), (4, 17.65),
                           (4, 18.9), (3.1, 19.25)], 20)
    m.oval("branch", MILK, (x+1.22, 15.14, z-3.17), (.53, 1.52, .31),
           lat=6, lon=8)
    # Aim slightly aft so the end disappears inside the casting, leaving
    # its front flange and fasteners unobstructed.
    # A single 20-gon step also matches the rim vertices of the sight tube.
    inward = np.array((-cos(tau/20), 0, sin(tau/20)))
    across = np.cross(inward, UP)
    corner = np.array((x, 19.25, z)) + inward*4.35
    bend = []
    for a in np.linspace(0, pi/2, 9):
        radial = -inward*cos(a) + np.array(UP)*sin(a)
        bend.append((corner + radial*4.35, radial, across))
    outlet = corner + (0, 4.35, 0)
    bend.append((outlet+inward*8, UP, across))
    pipe_curve(m, CREAM, bend)
    m.disc("branch", GOLD, outlet, inward, .25, 2.2, 3.66, .47, 16)


def pipework(m):
    # The intake rises well behind the wheel, including the outer corners
    # of its voxel rim (which sweep slightly past the nominal radius of six).
    for s, x, riser_z in ((-1, 10, 8.2), (1, 17.8, .65)):
        # The centre and bore at each boundary meet the existing pipe run.
        stripe = 22.5 if s < 0 else 28.5
        # Roll the edges of the colour-coded sleeves over the hose.
        m.turn("main", [BLUE, CREAM, CREAM, CREAM, SEA if s < 0 else ORANGE,
                        CREAM, CREAM, CREAM, BLUE, HONEY, GOLD, GOLD, GOLD, INK],
               (0, 5, -14), (s, 0, 0), [
            (3.1, x+4.5), (3.1, stripe-4.7), (3.6, stripe-4.39), (3.8, stripe-3.91),
            (3.8, stripe-2.72), (3.8, stripe+2.72), (3.8, stripe+3.91),
            (3.6, stripe+4.39), (3.1, stripe+4.7), (3.1, 36), (4, 36.7), (4, 39.4),
            (3.55, 40), (2.24, 40), (0, 40)], 20)
        # Two quarter circles in perpendicular planes. Keep a circular bore
        # even at the tangencies to the long straight run.
        path = []
        for a in np.linspace(0, pi/2, 8):
            path.append(((s*(x+4.5-4.5*sin(a)), 5, -9.5-4.5*cos(a)),
                         (s*sin(a), 0, cos(a)), UP))
        for a in np.linspace(0, pi/2, 8):
            path.append(((s*x, 9.5-4.5*cos(a), riser_z-4.5+4.5*sin(a)),
                         (s, 0, 0), (0, cos(a), -sin(a))))
        pipe_curve(m, BLUE, path)
        m.disc("branch", GOLD, (s*x, 5, 0), BACK, -6.5, -4, 3.69, .47, 16)
        if s > 0:
            return_bend(m, x, riser_z)
        else:
            m.turn("branch", [HONEY, GOLD, CREAM, BLUE, BLUE, BLUE, BLUE],
                   (-x, 0, riser_z), UP, [(3.1, 9.5), (3.8, 10), (3.8, 11.45), (3.35, 12.4),
                                          (3.35, 17.9), (3.01, 19.35), (2, 20.45), (0, 21.1)], 20)


def pressure_gauge(m):
    # Tilt the dial towards the overhead camera and offset it away from the wheel.
    center = np.array((.94, 19.45, -8.8))
    face = unit(np.array([0, .44, -1]))
    vertical = np.cross((1, 0, 0), face)
    m.turn("bearing", [HONEY, HONEY, GOLD, DEEP, INK, DEEP, MILK], center, face,
           [(0, -3.85), (4.3, -3.85), (7.3, -2.3), (7.65, -.8), (7.6, .36),
            (6.95, 1.14), (6.25, .87), (0, .87)], 32)

    def point(x, y, z):
        return center + (x, 0, 0) + vertical*y + face*z

    # On the -Z face the positive X end of the scale is on the left.
    for color, start, end, steps in ((JADE, -.13, 2.14, 16), (RED, 2.21, pi+.13, 8)):
        marks = [point(r*cos(a), r*sin(a), .95)
                 for a in np.linspace(start, end, steps+1) for r in (3.74, 5.65)]
        m.add("bearing", color, (marks, [face]*len(marks),
                                 [(i, i+1, i+2) for i in range(2*steps)]))
    for a in (.14, .85, pi/2, 2.86):
        marks = [point(r*cos(t), r*sin(t), 1.02)
                 for r in (4.57, 5.83) for t in (a-.067, a+.067)]
        m.add("bearing", MILK, (marks, [face]*4, [(0, 1, 2), (2, 1, 3)]))
    pointer = point(-1.98, 4.73, 1.36) - point(0, -1, 1.36)
    m.turn("bearing", INK, point(0, -1, 1.36), pointer,
           [(.81, 0), (.42, 5.65), (0, 6.27)], 12)
    m.disc("bearing", INK, point(0, -1, 1.35), face, -.5, .78, 1.68, .31, 16)
    m.disc("bearing", GOLD, point(0, -1, 1.35), face, .63, 1, .76, .16, 12)


def pump(m):
    m.pad("bed", DEEP, (0, 3.8, 15.8), (31, 3.6, 18), 3.6, .78)
    for x in (-6, 6):
        m.pad("feet", PINE, (x, 9, 15), (6, 8, 14), 2.5, 1.1, steps=1)
    at = (0, 18, 0)
    m.turn("motor", [PINE, SAGE, SAGE, PINE, PINE, SAGE, SAGE, PINE, PINE], at, BACK,
           [(9, 12), (9, 14), (10.6, 14.5), (10.6, 16), (9, 16.5), (9, 18.5),
            (10.6, 19), (10.6, 20.5), (9, 21), (9, 25)], 16)
    m.pad("motor", LEAF, (0, 28.6, 17), (9, 4.6, 8), 2.3, 1, steps=1)
    m.add("cable", INK, tube([(-31, 4, -5), (-31, 4, 13), (-29, 4, 16),
                              (-15, 4, 16), (-12, 7, 16), (-12, 14, 16),
                              (-9, 16, 16)], 1.14, 8)[0])

    # Keep the casing cool behind the separate orange wheel.
    m.turn("casting", [DEEP, BLUE, JADE, CREAM, MILK, CREAM, DEEP, BLUE, JADE],
           at, FRONT, [(0, -13.6), (10, -13.6), (11.6, -11.4), (11.6, -8.9),
                       (11.6, -5.25), (10.45, -2.4), (8.8, -1.45), (7.3, -1.65),
                       (6.85, -2.2), (0, -2.2)], 24)
    for a in np.arange(6)*tau/6 + pi/6:
        m.disc("bolts", GOLD, (9.22*cos(a), 18+9.22*sin(a), 0), FRONT, -2.6, -.45, 1.24, .32, 6)
    m.turn("bearing", [DEEP, HONEY, GOLD, CREAM, CREAM],
           at, FRONT, [(5.65, -2.55), (5.65, -1.3), (5, -.5), (4.6, .5),
                       (3.84, 1.2), (3.84, 7.15)], 16)
    pressure_gauge(m)
    wx, wy, wz = MOUNT
    axle = (0, wy, wz)
    m.turn("bearing", [DEEP, GOLD, GOLD, PINE], axle, (1, 0, 0),
           [(0, -6.4), (2.8, -6.4), (3.5, -6.1), (3.5, -4.35), (3.2, 0)], 12)
    m.turn("shaft", [BLUE, GOLD, GOLD, BLUE], axle, (1, 0, 0),
           [(1.6, wx+1.5), (1.6, -10.9), (2.2, -10.7), (2.2, -9), (1.6, -6.35)], 12)


def fittings(m):
    # The brass guards follow the belly of the milk-glass globe.
    x, z = 24.15, -6.94
    glass = [(2.69, 20.62), (3.65, 21.43), (4.13, 22.92), (4.16, 24.88),
             (3.88, 26.54), (3.24, 27.75)]
    m.turn("lamp", [TILE, ORANGE, GOLD, GOLD] + [MILK]*5 +
           [GOLD, HONEY, TILE, ORANGE, ORANGE, GOLD, DEEP], (x, 0, z), UP,
           [(0, 18.45), (2.84, 19.12), (3.3, 19.77), (3.14, 20.36), *glass,
            (4.36, 27.78), (4.69, 28.32), (4.52, 28.92), (3.56, 29.94),
            (1.7, 30.47), (1.08, 30.79), (1.08, 36)], 20)
    # Start vertically inside the foot so tube() uses a horizontal reference
    # throughout the bend. Bury the other open end inside the shade.
    ribs = [(2.58, 19.87), *glass, (3.24, 28.42)]
    for side in (-1, 1):
        guard = [(x+side*.8*r, y, z-.6*r) for r, y in ribs]
        m.add("lamp", HONEY, tube(guard, .46, 6)[0])

    m.pad("switch", HONEY, (-31, 21, -9), (13, 5.4, 19.6), 4.5, 1.1, FRONT, 3)
    m.pad("switch", CREAM, (-31, 21, -11.1), (12.6, 3.5, 19), 4, 1.15, FRONT, 3)
    m.turn("controls", [INK, INK, RED, RED, RED, RED], (-31, 24.4, 0), FRONT,
           [(4.45, 12), (4.45, 13.45), (3.64, 13.9), (3.64, 15.65),
            (3.17, 16.6), (2.4, 16.95), (0, 17)], 16)
    m.oval("controls", MILK, (-29.65, 26, -16.87), (.68, .53, .24), lat=4, lon=8)
    m.pad("controls", INK, (-31, 16.48, -13), (7.6, 1.65, 3.68), 1.8, .48, FRONT)
    m.pad("controls", SEA, (-31, 16.48, -13.81), (5, .78, 1.63), .8, .25, FRONT)
    m.disc("conduit", BLUE, (-31, 0, -8.62), UP, 7.2, 13.6, 1.64, .38, 10)


def river_pump_house():
    m = House("river_pump_house")
    m.roughness = .72
    structure(m)
    canopy(m)
    pipework(m)
    pump(m)
    fittings(m)
    return m


if __name__ == "__main__":
    model = river_pump_house()
    count = sum(len(f) for colors in model.parts.values() for shapes in colors.values()
                for _, _, f in shapes)
    print(model.name, count, "triangles", model.bounds())
    assert np.allclose(model.bounds(), [[-40, 0, -18], [40, 64, 32]])
    model.write_glb(Path(__file__).resolve().parents[2] / "assets/voxels_cute/river_pump_house.glb")
