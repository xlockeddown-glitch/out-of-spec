"""Scruffy field technician. Run python tools/voxgen/cute414_operator.py."""
import json
from math import cos, pi, sin
from pathlib import Path
import struct

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, sphere, superquadric, tube
from glb_joints import _read, _write, lift, rejoint

SUIT, BOOT, TOE, SOLE, GLOVE = "#D9772B", "#7D5540", "#8F6650", "#4A3429", "#5F4437"
DARK = "#51392F"
CREAM, WHITE, WOOL = "#F1DFC0", "#FFF6DF", "#FFDCAC"
CANVAS, FLAP, OLIVE = "#7A5E48", "#BC9668", "#7E8757"
BELT, HIDE, GOLD, SHINE = "#6B4732", "#85553B", "#A87B44", "#DAA566"
HAIR, RUSSET, SKIN, BLUSH = "#9A4522", "#6E2F18", "#FFB784", "#F17D66"
INK, LENS, SKY = "#361F20", "#2F6B78", "#BBD8CF"
METAL, GREY = "#A69E94", "#7A736F"

THREAD = HIDE

HEAD = (0, 4.65, 0)
BODY = (0, 2.3, 0)
PIVOTS = dict.fromkeys(("hood_suit", "head_detail", "hair_out", "eyes", "eyes_shut", "goggles"), HEAD)
PIVOTS.update(torso_suit=BODY, torso_detail=BODY, scarf=BODY, pack=(0, 4.6, .8),
              scarf_tail=(1.13, 4.59, 2.619), needle=(.5, 2.98, 2.66),
              tag=(-.86, 3.45, 2.43), meter=(0, 0, 0))
# The dial on the pack leans back to face the game's high camera. The game turns the
# needle about the dial, so it is drawn upright.
DIAL_TILT = .5
SIDES = (("l", -1), ("r", 1))
for name, sign in SIDES:
    for kind in ("suit", "detail"):
        PIVOTS[f"arm_{name}_{kind}"] = (1.45*sign, 4.25, 0)
        PIVOTS[f"forearm_{name}_{kind}"] = (1.62*sign, 3.15, 0)
        PIVOTS[f"leg_{name}_{kind}"] = (.72*sign, 2.3, 0)
    PIVOTS[f"boot_{name}"] = PIVOTS[f"boot_{name}_detail"] = (.72*sign, 2.3, 0)

X, Y, Z = np.eye(3)
A = np.array


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True).clip(1e-9)


def yaw(t):
    return A([[cos(t), 0, sin(t)], [0, 1, 0], [-sin(t), 0, cos(t)]])


def spin(t):
    return A([[cos(t), -sin(t), 0], [sin(t), cos(t), 0], [0, 0, 1]])


def rings(pos, normals, cap=False):
    rows, sides, _ = pos.shape
    i = np.arange((rows-1)*sides)
    j = i + 1 - sides*((i+1) % sides == 0)
    faces = np.vstack((np.c_[i, j, j+sides], np.c_[i, i+sides, j+sides]))
    if cap:
        k = np.arange(1, sides-1)
        ends = np.c_[0*k, k, k+1]
        faces = np.vstack((faces, ends, ends+(rows-1)*sides))
    return pos.reshape(-1, 3), unit(normals.reshape(-1, 3)), faces


def sweep(points, width, depth=None, sides=7, normal=Z, caps=True):
    """Oval cross sections with an outward guide to keep a ribbon from twisting."""
    p = A(points, float)
    t = unit(np.gradient(p, axis=0))
    if not caps:
        t[0] = t[-1] = unit(p[1]-p[-2])
    u = unit(np.cross(t, normal))
    v = np.cross(u, t)
    a = np.arange(sides)*2*pi/sides
    dx = u[:, None]*np.cos(a)[:, None]
    dy = v[:, None]*np.sin(a)[:, None]
    w = np.broadcast_to(width, len(p))[:, None, None]
    d = w if depth is None else np.broadcast_to(depth, len(p))[:, None, None]
    pos = p[:, None]+dx*w+dy*d
    n = unit(dx/w+dy/d)
    n -= t[:, None]*(n*np.gradient(pos, axis=0)).sum(-1, keepdims=True) / np.linalg.norm(
        np.gradient(p, axis=0), axis=1)[:, None, None]
    if caps:
        n[0] -= t[0]*.6
        n[-1] += t[-1]*.6
    else:
        n[0] = n[-1] = (n[0]+n[-1])/2
    return rings(pos, n, caps)


class Part:
    """Draw in world space, optionally using a local frame for tilted accessories."""
    def __init__(self, model, name, origin=(0, 0, 0), rot=np.eye(3)):
        self.model, self.name = model, name
        self.origin, self.rot = A(origin), rot

    def at(self, origin, rot=np.eye(3)):
        return Part(self.model, self.name, self.origin+self.rot@origin, self.rot@rot)

    def add(self, color, shape):
        for pos, nor, idx in shape if isinstance(shape, list) else [shape]:
            self.model.add(self.name, color, (pos@self.rot.T + self.origin-PIVOTS[self.name],
                                               nor@self.rot.T, idx))

    def oval(self, color, center, radii, e=1, f=1, lat=6, lon=12, rot=None):
        self.add(color, superquadric(center, radii, e, f, rot, lat, lon))

    def dot(self, color, center, radius, sides=7):
        self.add(color, sphere(center, radius, 4, sides))

    def pad(self, color, center, radii, softness=.46, sides=12, rot=None):
        """Padded rectangle facing along local Z."""
        r = rotation_to(Z)
        self.oval(color, center, A(radii)[[0, 2, 1]], .46, softness, 4, sides,
                  r if rot is None else rot@r)

    def line(self, color, points, radius, sides=5, normal=Z):
        self.add(color, sweep(points, radius, sides=sides, normal=normal))

    def strap(self, color, path, width, normal=Z, thick=.055):
        self.add(color, sweep(path, width/2, thick, 8, normal))

    def lock(self, color, control, size, flat=.72, steps=8, normal=Z):
        """Sweep a tuft with a plump root and an upturned, finely tapered tip."""
        t = np.linspace(0, 1, steps)
        b = 1-t
        path = np.c_[b**3, 3*b*b*t, 3*b*t*t, t**3] @ control
        w = size*(.04 + (1-t**2)*(.48+.64*np.sin(pi*t)))
        self.add(color, sweep(path, w, w*flat, 8, normal))

    def buckle(self, center, w=.37, h=.32, r=.045, rot=np.eye(3)):
        part = self.at(center, rot)
        a, b = w/2, h/2
        pts = [(a-r, b), (-a+r, b), (-a, b-r), (-a, -b+r), (-a+r, -b),
               (a-r, -b), (a, -b+r), (a, b-r), (a-r, b)]
        part.add(SHINE, sweep([(x, y, 0) for x, y in pts], r, sides=6, caps=False))
        part.line(GOLD, [(-a, 0, 0), (-a*.25, 0, 0)], r*.81)

    def stitches(self, path, count, radius=.023, color=SHINE, normal=Z):
        for i in range(count):
            self.line(color, [path((i+k)/count) for k in (.16, .84)], radius, 4, normal)


def hood(m):
    hood = Part(m, "hood_suit")
    detail = Part(m, "head_detail")
    # The opening sweeps back into a slightly bottom-heavy, slouching crown.
    sections = A([(-1.18, 1.58, 1.36, 5.92), (-1.06, 1.65, 1.4, 5.94),
                  (-.72, 1.75, 1.48, 5.98), (-.23, 1.84, 1.58, 6.0),
                  (.28, 1.83, 1.59, 6.01), (.76, 1.72, 1.51, 6.0),
                  (1.13, 1.52, 1.35, 5.96), (1.46, 1.18, 1.08, 5.92),
                  (1.69, .73, .68, 5.9), (1.8, .34, .32, 5.88), (1.83, 0, 0, 5.87)])

    def shell(t, z):
        rx, ry, y = (np.interp(z, sections[:, 0], col) for col in sections.T[1:])
        # Tuck in the nape to leave the collar visible above the bedroll.
        tuck = max(0, -cos(t))**1.65 * min(1, max(0, (z+.74)/1.6), (rx/1.27)**1.9)
        return A([rx*sin(t)*(1-.11*cos(t)), y+ry*cos(t)+.413*tuck, z-.109*tuck])

    grid = A([[shell(t, z) for t in np.arange(32)*pi/16] for z in sections[:, 0]])
    normals = np.cross(np.gradient(grid, axis=0), np.roll(grid, -1, 1)-np.roll(grid, 1, 1))
    normals[-1] = Z
    hood.add(SUIT, rings(grid, normals))
    ridge = [shell(0, z) for z in sections[:-1, 0]] + [shell(pi, z) for z in sections[::-1, 0]]
    # Keep the raised piping independent of the dyeable shell.
    ridge = A(ridge[1:-1])
    detail.line(CREAM, ridge+.016*unit(np.cross(np.gradient(ridge, axis=0), X)), .052, 8, X)

    # One continuous roll, lightly pinched at the panel joins.
    angles = np.linspace(0, 2*pi, 65)
    # It is deep, and its sides sweep back, so it wraps round the face.
    rim = [shell(t, -1.18)*(1.035, 1, 1)+Z*(.157*max(0, -cos(t))**6-.24+.3*sin(t)**2)+.05*cos(t)*Y
           for t in angles]
    radius = np.full(len(rim), .235)
    radius[[0, 10, 20, 44, 54, 64]] = .21
    detail.add(WOOL, sweep(rim, radius, radius+.13, 12, caps=False))
    detail.oval(DARK, (0, 5.9, -1.05), (1.53, 1.32, .49), .81, .86, 8, 24)

    def soften(p):
        # Round the bends between the sparse construction stations.
        pairs = np.stack(((3*p[:-1]+p[1:])/4, (p[:-1]+3*p[1:])/4), axis=1)
        return np.vstack((p[0], pairs.reshape(-1, 3), p[-1]))

    g = Part(m, "goggles")
    for s in (-1, 1):
        path = [shell(s*(1.02+.33*z), z) for z in sections[:-1, 0]]
        path.append(shell(pi/2, 1.83))
        n = unit(A([[s*(1-max(0, p[2]/1.83)**3), .43-.23*p[2], max(0, p[2]/1.83)**3] for p in path]))
        band = A(path)+.035*n
        band_path = soften(band)
        guide = unit(soften(n))
        up = s*unit(np.cross(np.gradient(band_path, axis=0), guide))
        g.strap(DARK, band_path, .34, guide, .103)
        g.line(CREAM, band_path+.208*up, .047, 8, guide)
        tangent = unit(band[4]-band[2])
        vertical = unit(np.cross(tangent, n[3]))*s
        outward = unit(np.cross(vertical, tangent))*s
        anchor = band[3]+n[3]*.088
        g.buckle(anchor, .4, .413, .056, np.column_stack([tangent, vertical, outward]))

    target(g, shell)
    g.pad(DARK, (0, 5.87, 1.88), (.39, .208, .074))
    g.buckle((0, 5.87, 1.968), .57, .38, .065)
    g.strap(DARK, [(-.53, 7.48, -.48), (-.16, 7.586, -.46), (0, 7.611, -.46),
                   (.16, 7.586, -.46), (.53, 7.48, -.48)], .4, Y, .119)
    for s in (-1, 1):
        axis = unit(A([s*.21, 1, -.23]))
        lens = g.at((s*.735, 7.46, -.38), rotation_to(axis))
        # A continuous turned rim, rolled lip, inset and convex lens.
        profile = [(0, -.24), (.58, -.24), (.715, -.207), (.746, -.126), (.729, -.044),
                   (.671, -.015), (.705, .032), (.701, .143), (.657, .207), (.581, .215),
                   (.553, .198), (.541, .173), (.475, .256), (.316, .314), (0, .346)]
        colors = [BELT]*5+[GOLD]*3+[SHINE]*2+[DARK]+[LENS]*3
        a = np.arange(24)*pi/12
        radial = np.c_[np.cos(a), a*0, np.sin(a)]
        p = A([r*radial+y*Y for r, y in profile])
        n = A([dy*radial-dr*Y for dr, dy in np.gradient(A(profile), axis=0)])
        n[0], n[-1] = -Y, Y
        for k, color in enumerate(colors):
            lens.add(color, rings(p[k:k+2], n[k:k+2]))
        for side in (-1, 1):
            lens.line(SKY, [(.346*cos(t), .302, side*.346*sin(t)) for t in np.linspace(.49, 1.59, 6)], .055, 6, Y)
        for angle in (-1.57, 0 if s==1 else pi, 1.57):
            lens.dot(SHINE, (.693*cos(angle), .059, .693*sin(angle)), .068, 6)


def portrait(m):
    d = Part(m, "head_detail")
    eyes = Part(m, "eyes")
    shut = Part(m, "eyes_shut")
    d.oval(SKIN, (0, 5.84, -1.14), (1.34, 1.15, .7), .95, .95, 16, 32)

    def face(x, y, lift=0):
        k = (1-abs((y-5.84)/1.15)**(2/.95))**(.95/2)
        return A([x, y, -1.14-.7*max(0, k**(2/.95)-abs(x/1.34)**(2/.95))**(.95/2)-lift])

    def paint(part, color, x, y, w, h, lift, curve=0, sides=16):
        # Keep the artwork on the curved cheeks, including the smiling lower lids.
        a = np.arange(sides)*2*pi/sides
        dx, dy = np.cos(a), np.sin(a)
        if part is eyes:
            dy = np.maximum(dy, dy*.64)
        # Form a shallow dome and roll its edge into the cheek. The last
        # ring sits below the face so there's no daylight under the inlay.
        rows = [(0, lift+.011, 0), (.63, lift+.009, .11),
                (.96, lift+.005, .28), (1, lift-.003, .72), (.98, -.03, 1)]
        if w < .1:
            rows = [rows[0], rows[2], rows[-1]]
        pos, normals = [], []
        for r, z, slope in rows:
            pos.append([face(x+w*r*u, y+h*r*v+curve*(r*u)**2, z) for u, v in zip(dx, dy)])
            normals.append(np.c_[slope*dx, slope*dy, (slope-1)*np.ones_like(dx)])
        part.add(color, rings(A(pos), A(normals)))

    for s in (-1, 1):
        paint(d, BLUSH, s*.869, 5.51, .216, .112, .003)
        for x, y in ((.762, 5.541), (.875, 5.568), (.675, 5.478), (.54, 5.53), (.978, 5.51)):
            paint(d, HAIR, s*x, y, .019, .019, .019, sides=6)
        paint(eyes, WHITE, s*.568, 5.836, .4, .345, .014, -.028, 24)
        paint(eyes, RUSSET, s*.496, 5.81, .199, .272, .029, -.011, 20)
        paint(eyes, INK, s*.493, 5.848, .136, .182, .044)
        paint(eyes, WHITE, s*.493+.074, 5.975, .061, .061, .061, sides=12)
        eyes.line(INK, [face(s*(.568+.398*cos(t)), 5.808+.373*sin(t), .022)
                        for t in np.linspace(-.08, 2.92, 14)], .041, 6)
        shut.line(INK, [face(s*(.568+.335*cos(t)), 5.81+.167*sin(t), .024)
                        for t in np.linspace(0, pi, 11)], .051, 6)
        for part, y in ((eyes, 5.966), (shut, 5.85)):
            start = .92 if part is eyes else .88
            part.line(INK, [face(s*start, y, .025), face(s*(start+.118), y+.075, .021)], .034)
        d.lock(RUSSET, [face(s*x, y, .042) for x, y in
                      ((.3, 6.55), (.42, 6.68), (.7, 6.6), (.86, 6.37))], .1)
    d.oval(SKIN, face(0, 5.621, .003), (.125, .09, .104))
    paint(d, INK, 0, 5.203, .449, .256, .012, .174, 24)
    paint(d, WHITE, 0, 5.397, .34, .076, .031, .041)
    paint(d, BLUSH, 0, 5.102, .27, .11, .029, .002)

    for s in (-1, 1):
        # A single curved lock at the cheek and a swept temple clear of the brow.
        d.lock(HAIR, [(s*x, y, z) for x, y, z in
                      ((1.127, 6.361, -1.37), (1.331, 5.769, -1.541),
                       (1.194, 5.251, -1.594), (.913, 5.328, -1.61))], .195, .87)
        d.lock(HAIR, [(s*x, y, z) for x, y, z in
                      ((.263, 7.008, -1.398), (.955, 7.095, -1.66),
                       (1.01, 6.213, -1.687), (1.379, 6.103, -1.457))], .221)
    # Sweep the parting to one side with the shorter bang tucked underneath.
    d.lock(HAIR, [(.383, 6.957, -1.513), (.224, 6.94, -1.716), (.273, 6.694, -1.805),
                    (.054, 6.45, -1.867)], .214)
    d.lock(HAIR, [(-.4, 6.913, -1.414), (-.035, 7.171, -1.687), (-.111, 6.566, -1.984),
                  (.197, 6.32, -1.894)], .273)
    d.lock(HAIR, [(.431, 6.94, -1.41), (.107, 7.098, -1.663), (.311, 6.728, -1.941),
                  (.087, 6.483, -1.943)], .184)
    d.lock(HAIR, [(-.136, 6.921, -1.596), (-.309, 7.28, -1.666), (-.569, 7.193, -1.46),
                  (-.592, 7.027, -1.36)], .14)
    outer_hair(m)


def smooth_path(points, steps):
    """Cubic interpolation with shared tangents at the bends."""
    p = A(points)
    slope = np.gradient(p, axis=0)
    t = np.arange(steps)[:, None]/steps
    weights = np.hstack([1-3*t**2+2*t**3, t*(1-t)**2, 3*t**2-2*t**3, t**2*(t-1)])
    segments = np.stack([p[:-1], slope[:-1], p[1:], slope[1:]], axis=1)
    return np.vstack([(weights@segments).reshape(-1, 3), p[-1]])


def outer_hair(m):
    hair = Part(m, "hair_out")
    for _, s in SIDES:
        cheek = hair.at((0, 0, 0), np.diag([s, 1, 1]))
        cheek.lock(HAIR, [(.387, 6.971, -1.436), (.941, 7.091, -1.754),
                          (1.112, 6.235, -1.819), (1.594, 6.544+.05*s, -1.498)], .218)

    # Each tuft bends back first, then turns at the tip. Keep the volume
    # through the bend, tapering as the tips separate in silhouette.
    def curl(color, size, points):
        path = smooth_path(points, 2)
        if path[0, 0] < 0:
            radius = size*A([.56, .85, 1, .98, .88, .74, .54, .278, .047])
            hair.add(color, sweep(path, radius, radius*.85, 8, X))
        else:
            radius = size*A([.77, .93, 1, .985, .94, .823, .651, .393, .09])
            hair.add(color, sweep(path, radius, radius*.904, 10, Y))

    curl(RUSSET, .168, [(-1.32, 6.36, -1.18), (-1.686, 6.331, -1.074), (-1.925, 6.23, -.92),
                        (-2.031, 6.047, -.76), (-2.008, 5.897, -.702)])
    curl(HAIR, .158, [(-1.27, 6.55, -1.18), (-1.574, 6.473, -1.095), (-1.765, 6.422, -.939),
                      (-1.922, 6.469, -.806), (-1.974, 6.61, -.715)])

    # Overlap the roots and carry most of the volume around the bend.
    curl(RUSSET, .327, [(1.337, 6.21, -1.148), (1.689, 6.138, -.962), (1.881, 5.967, -.631),
                        (1.973, 5.797, -.303), (1.879, 5.603, -.115)])
    curl(HAIR, .331, [(1.351, 6.296, -1.151), (1.73, 6.235, -.976), (2.015, 6.037, -.684),
                      (2.112, 5.898, -.37), (2.041, 5.633, -.102)])
    curl(HAIR, .33, [(1.331, 6.429, -1.173), (1.796, 6.428, -.917), (2.019, 6.242, -.579),
                     (2.143, 6.114, -.121), (2.064, 5.834, .204)])
    curl(HAIR, .303, [(1.263, 6.548, -1.16), (1.614, 6.635, -.952), (1.851, 6.62, -.588),
                      (2.074, 6.493, -.241), (2.317, 6.568, -.024)])
    curl(HAIR, .234, [(1.19, 6.648, -1.182), (1.494, 6.766, -1.03), (1.682, 6.838, -.766),
                      (1.836, 6.869, -.481), (1.938, 7.092, -.124)])


def target(d, shell):
    """A crash-test marker on the crown, where the game's camera looks most."""
    z = np.linspace(-.2, 1.75, 60)
    y = [shell(0, k) for k in z]
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(y, axis=0), axis=1))]
    middle = np.interp(.93, z, along)

    def lay(radius, angle, height):
        u, v = radius*cos(angle), radius*sin(angle)
        k = np.interp(middle+v, along, z)
        w = u/np.interp(k, z, [q[1]-5.98 for q in y])
        e = 1e-3
        n = unit(np.cross(shell(w, k+e)-shell(w, k-e), shell(w+e, k)-shell(w-e, k)))
        return shell(w, k)+height*n, n

    def disc(color, spans, start, stop, steps):
        a = np.linspace(start, stop, steps)
        pts = [[lay(rad, k, high) for k in a] for rad, high in spans]
        pos = A([[q[0] for q in row] for row in pts])
        nor = A([[q[1] for q in row] for row in pts])
        rows, cols, _ = pos.shape
        i = (np.arange(rows-1)[:, None]*cols+np.arange(cols-1)).ravel()
        faces = np.vstack((np.c_[i, i+cols, i+1], np.c_[i+1, i+cols, i+cols+1]))
        d.add(color, (pos.reshape(-1, 3), nor.reshape(-1, 3), faces))

    disc(CREAM, [(0, .11), (.34, .11), (.6, .105), (.67, .06), (.68, -.01)], 0, 2*pi, 25)
    for k in (0, 1):
        disc(INK, [(.01, .125), (.26, .125), (.5, .122)], k*pi+.2, k*pi+pi/2+.2, 7)


def tag(d, center, round_tag, scale=1, slant=0):
    t = d.at(center, spin(slant))
    r = .357*scale
    h = r if round_tag else r*1.23
    if round_tag:
        t.pad(WOOL, (0, 0, 0), (r, h, .077), 1, 20)
    else:
        t.pad(WOOL, (0, 0, 0), (r*.87, h, .077))
    t.pad(GOLD, (0, h*.68, .078), (.085, .085, .028), 1, 8)
    t.pad(DARK, (0, h*.68, .106), (.045, .045, .018), 1, 6)
    hook = A([0, h+.38, -.11])
    t.line(SHINE, [(0, h*.68, .118), (.037, h*1.11, .095), hook,
                    (-.05, h*1.08, -.075), (0, h*.68, 0)], .038, 6)


def big_tag(m):
    """One big calibration tag with a check mark, on a ring under the bedroll's strap."""
    d = Part(m, "tag")
    t = d.at((-.94, 2.76, 2.5), spin(-.1))
    t.pad(RUSSET, (0, 0, 0), (.42, .6, .1))
    t.dot(DARK, (0, .42, .085), .085, 8)
    t.line(WOOL, [(-.2, -.1, .115), (-.06, -.3, .115), (.22, .18, .115)], .075, 6)
    hook = spin(.1)@(PIVOTS["tag"]-A((-.94, 2.76, 2.5)))
    t.line(SHINE, [(0, .42, .13), (.05, .62, .08), hook, (-.06, .6, -.06), (0, .42, -.02)], .045, 6)


def scarf_band(part, path, width, folds=0):
    """A soft strip with broad chevrons moulded into the outside of the bend."""
    p = A(path)
    tangent = unit(np.gradient(p, axis=0))
    # Turn the hanging end in around the edge of the flap.
    turn = np.clip((4.36-p[:, 1])/.8, 0, 1)
    axis = X-.064*turn[:, None]*Z if folds else -X
    face = unit(np.cross(tangent, axis))
    across = np.cross(face, tangent)
    # Retreat at the edges to follow the roll. The underside stays smooth.
    profile = A([(1, 0), (.94, .74), (.73, 1), (.3, 1.06), (0, 1.07),
                 (-.3, 1.06), (-.73, 1), (-.94, .74), (-1, 0), (-.91, -.78),
                 (-.68, -1), (.68, -1), (.91, -.78)])
    u, v = profile.T[:, :, None]
    distance = np.r_[0, np.linalg.norm(np.diff(p+.116*face, axis=0), axis=1).cumsum()]
    phase = 2*pi*folds*distance[:, None, None]/distance[-1]+2.52*abs(u)
    relief = .079*(1-(.5+.5*np.cos(phase))**3) if folds else 0
    height = .122*v+relief*np.maximum(0, v)
    if folds:
        # Cup the outer edge over the round end of the bedroll, then
        # curve it back out onto the raised gusset of the pocket.
        bend = np.interp(p[:, 1], [2.78, 3.18, 3.61, 3.96, 4.24], [.073, .178, .151, -.015, -.088])
        height += bend[:, None, None]*np.maximum(0, u)**2
    pos = p[:, None]+across[:, None]*u*width/2+face[:, None]*height
    normals = unit(np.cross(np.roll(pos, -1, 1)-np.roll(pos, 1, 1), np.gradient(pos, axis=0)))
    normals[-1] += .65*tangent[-1]
    part.add(WOOL, rings(pos, normals, True))

    for i in range(-2, 3):
        base = p[-1]+across[-1]*width*i*.19
        if folds:
            base += face[-1]*(.014+.023*i*i)
        tip = base+.169*tangent[-1]+across[-1]*i*.012
        if folds:
            tip -= .034*face[-1]
        r = width*.11
        part.line(WOOL, [base-.067*tangent[-1], base+.056*tangent[-1],
                         tip-.045*tangent[-1], tip], [r*.79, r, r*1.04, r*.62], 7, face[-1])


def scarf(m):
    d = Part(m, "scarf")
    d.oval(WOOL, (0, 4.61, .116), (1.184, .429, 1.145), .74, 1, 4, 12)
    # Tuck the root of the hanging end into the gap between the turns
    # and the bedroll, so the wool stays in contact around the bend.
    d.oval(WOOL, (.897, 4.523, 1.361), (.39, .165, .297), .8, .81, 4, 10)
    # Five pairs of soft folds per turn. Bias the cross sections in
    # opposite directions to keep the creases aligned along each braid.
    t = np.linspace(0, 2*pi, 61)[:, None]
    a = np.arange(12)*pi/6
    for j in (-1, 1):
        angle = t+j*(.138*np.sin(a)+.035)
        back = np.maximum(0, np.cos(angle))
        front = np.maximum(0, -np.cos(angle))
        radius = 1.33+(.032 if j < 0 else -.103)*back
        y = 4.707+.1*np.cos(angle)-.42*front**5+j*(.207+.066*np.sin(angle))
        crease = (.5+.5*np.cos(10*t))**3
        r = .306-.069*crease
        radial = radius+r*np.cos(a)
        pos = np.stack([radial*np.sin(angle), y+r*np.sin(a), radial*np.cos(angle)], axis=-1)
        normals = np.cross(np.roll(pos, 1, 1)-np.roll(pos, -1, 1), np.gradient(pos, axis=0))
        normals[0] = normals[-1] = (normals[0]+normals[-1])/2
        d.add(WOOL, rings(pos, normals))

    scarf_band(d, [(.392, 4.14, -1.324), (.398, 3.914, -1.24), (.396, 3.73, -1.133),
                   (.418, 3.518, -1.046), (.445, 3.321, -1.039)], .615)


def scarf_tail(m):
    # Keep the underside against the roll, then follow the step onto the flap.
    tail = Part(m, "scarf_tail")
    guide = A([(.683, 4.812, 1.103), (.764, 4.795, 1.321), (.862, 4.81, 1.512),
               (.949, 4.934, 1.682), (1.028, 5.007, 1.861), (1.064, 5.039, 2.041),
               (1.096, 5.002, 2.251), (1.12, 4.875, 2.466), (1.13, 4.654, 2.628),
               (1.143, 4.386, 2.704), (1.155, 4.141, 2.673), (1.16, 3.928, 2.556),
               (1.161, 3.748, 2.487)])
    scarf_band(tail, smooth_path(guide, 3), .726, folds=5)


def torso(m):
    body = Part(m, "torso_suit")
    p, n, f = superquadric((0, 0, 0), (1.29, 1.38, .92), .72, .81, lat=12, lon=20)
    p[:, 0] *= 1-.098*p[:, 1]
    n[:, 1] += .098*n[:, 0]*p[:, 0]
    body.add(SUIT, (p+[0, 3.4, 0], unit(n), f))
    d = Part(m, "torso_detail")
    d.oval(BELT, (0, 2.91, 0), (1.385, .182, .974), .34, .8, 4, 24)
    for x in (-.562, .562):
        d.pad(HIDE, (x, 2.921, -.913), (.079, .214, .062))
    d.buckle((0, 2.91, -.994), .52, .341, .056)
    # The chest curves away towards the shoulder. Embed the back of the
    # patch and tilt its face to follow that slope.
    d.pad(CREAM, (-.46, 3.5, -.86), (.209, .174, .032), .35,
          rot=yaw(.186)@rotation_to((0, 1, .049)))
    d.line(HIDE, [(0, 3.07, -.904), (0, 3.65, -.92), (0, 4.22, -.82)], .038)
    d.stitches(lambda t:(-.086, 3.11+t*.93, -.931+.066*t*t), 6, .026, THREAD)
    for s in (-1, 1):
        d.strap(BELT, [(.93*s, 4.54, .87), (.99*s, 4.68, 0), (.94*s, 4.28, -.67),
                      (.91*s, 3.88, -.839), (.88*s, 3.27, -.845), (.94*s, 2.81, -.787)], .335)
        d.buckle((.91*s, 3.89, -.918), .352, .317)
        tag(d.at((1.02*s, 3.179, -1.04), np.diag([-1, 1, -1])), (0, 0, 0), s<0, .76, s*.1)
    pouch = d.at((-.979, 2.461, -.805), spin(.16))
    pouch.pad(CANVAS, (0, 0, 0), (.399, .329, .222))
    pouch.pad(FLAP, (0, .135, -.19), (.401, .194, .084))
    pouch.dot(SHINE, (0, .063, -.281), .073)
    pouch.stitches(lambda t:(.62*t-.31, -.181, -.222), 4)


def boot_upper(shoe):
    """Continuous leather from the heel through the instep to the ankle."""
    # Height, half-width, toe and heel. The heel stays almost vertical
    # while the front rolls sharply back under the tongue.
    profile = [(.224, .574, -1.228, .58), (.341, .632, -1.283, .635),
               (.512, .627, -1.27, .622), (.613, .594, -1.188, .596),
               (.673, .564, -1.025, .58), (.722, .546, -.824, .568),
               (.817, .54, -.701, .563), (.976, .539, -.664, .559),
               (1.146, .505, -.617, .522)]
    a = np.arange(16)*pi/8
    x, z = np.cos(a), np.sin(a)
    x = np.sign(x)*abs(x)**.77
    z = np.sign(z)*abs(z)**.77
    p = A([np.c_[x*w, y+0*x, (front+back)/2+z*(back-front)/2] for y, w, front, back in profile])
    n = np.cross(np.gradient(p, axis=0), np.roll(p, -1, 1)-np.roll(p, 1, 1))
    n[0] -= .035*Y
    n[-1] += .06*Y
    shoe.add(BOOT, rings(p, n, True))


def limbs(m, name, s):
    mirror = np.diag([s, 1, 1])

    def part(label):
        return Part(m, label.format(name), rot=mirror)

    sleeve = part("arm_{}_suit")
    sleeve.oval(SUIT, (1.535, 3.733, 0), (.564, 1.016, .557), .74, 1, 10, 16, spin(.16))
    # A rolled hem hides the ragged line where the two halves of the sleeve cross.
    hem = sleeve.at((1.535, 3.733, 0), spin(.16))
    hem.add(SUIT, sweep([(.53*sin(t), -.44, .53*cos(t)) for t in np.linspace(0, 2*pi, 17)],
                        [.085]*17, sides=5, normal=Y, caps=False))
    patch = part("arm_{}_detail").at((1.948, 3.737, -.336), spin(.15)@yaw(-.88))
    patch.pad(HIDE, (0, 0, 0), (.268, .245, .079), .49, 12)
    patch.stitches(lambda t:(.19, .16-.32*t, -.075), 3)
    patch.stitches(lambda t:(.34*t-.17, -.16, -.079), 3)
    forearm = part("forearm_{}_suit")
    forearm.oval(SUIT, (1.728, 2.995, -.024), (.559, .632, .568), .7, 1, 8, 16, spin(.299))
    hand = part("forearm_{}_detail").at((.108, 0, -.05))
    hand.oval(WOOL, (1.714, 2.734, .024), (.682, .265, .687), .56, 1, 6, 16, spin(.29))
    hand.oval(SKIN, (1.9, 2.421, -.095), (.32, .374, .34))
    hand.oval(GLOVE, (1.957, 2.268, -.129), (.428, .157, .441), .68, 1, 4, 12, spin(.23))
    hand.oval(GLOVE, (2.035, 2.002, -.143), (.424, .391, .49), .83, .9, 8, 16, spin(.21))
    for k in range(3):
        z = -.428+k*.29
        hand.add(GLOVE, sweep([(2.204, 1.972, z), (2.237, 1.709, z), (2.163, 1.527, z),
                               (2.04, 1.458, z), (1.913, 1.492, z), (1.847, 1.581, z)],
                              [.217, .208, .185, .154, .119, .04], [.163, .169, .167, .159, .131, .043], 10))
    hand.add(GLOVE, sweep([(1.88, 2.099, -.392), (1.652, 1.956, -.477), (1.567, 1.761, -.498),
                          (1.588, 1.661, -.492), (1.624, 1.615, -.49)], [.189, .183, .16, .119, .044], sides=10))
    hand.pad(FLAP, (2.426, 2.056, .047), (.223, .186, .065), .56, 12, spin(.22)@yaw(1.196))

    leg = part("leg_{}_suit")
    leg.oval(SUIT, (.72, 1.89, 0), (.687, 1.053, .695), .59, .87, 10, 16)
    detail = part("leg_{}_detail")
    detail.oval(WOOL, (.777, 1.162, 0), (.767, .226, .796), .46, 1, 6, 16, spin(.058))
    detail.pad(BOOT, (.681, 1.613, -.65), (.328, .334, .085), .67)
    detail.stitches(lambda t:(.681+.266*cos(2*pi*t), 1.613+.268*sin(2*pi*t), -.728), 11)
    pocket = detail.at((1.282, 1.857, -.34), yaw(.55))
    pocket.oval(CANVAS, (0, 0, 0), (.189, .373, .352), .45, .45, 4, 12)
    pocket.oval(FLAP, (.052, .166, 0), (.202, .16, .372), .47, .43, 4, 12)
    pocket.dot(SHINE, (.244, .152, 0), .069)

    # Keep the dyeable main leather separate from the fixed cap and hardware.
    boot_upper(part("boot_{}").at((.72, 0, 0)))
    sole = part("boot_{}_detail").at((.72, 0, 0))
    sole.oval(TOE, (0, .432, -1.027), (.614, .269, .436), .71, .77, 6, 16)
    sole.oval(SOLE, (0, .22, -.394), (.672, .109, 1.096), .37, .68, 4, 20)
    # Split the tread at the heel, and cut wide gaps along the sides. One bar
    # goes across the front, since three lugs there look like toes.
    sole.oval(SOLE, (0, .091, -1.27), (.5, .091, .165), .32, .49, 3, 12)
    for i in (-1, 0, 1):
        sole.oval(SOLE, (.385*i, .091, .529-.096*abs(i)), (.16, .091, .165), .32, .49, 3, 8)
    for z, w in ((-.818, .644), (-.394, .62), (.03, .641)):
        sole.oval(SOLE, (0, .091, z), (w, .091, .159), .32, .35, 3, 8)
    sole.pad(TOE, (0, .762, .569), (.129, .234, .035), .41, 8)
    if s == -1:
        for i in (-1, 1):
            pts = [(i*.261, .947, -.649), (-i*.257, .801, -.714), (i*.263, .704, -1.046)]
            sole.line(WOOL, pts, .043, 6, Y)
            for point in (pts[0], pts[-1]):
                sole.dot(GOLD, point, .073, 5)
            sole.line(WOOL, [(0, .974, -.739), (i*.174, 1.087, -.76),
                             (i*.321, 1.129, -.775), (i*.379, 1.029, -.783),
                             (i*.283, .977, -.778), (i*.142, .987, -.769),
                             (0, .975, -.751), (-i*.386, .752, -.947)], .042, 6)
        sole.dot(WOOL, (0, .976, -.79), .096)
    else:
        sole.strap(TOE, [(-.566, .563, -.518), (-.514, .711, -.639), (-.323, .795, -.736),
                         (0, .836, -.754), (.323, .795, -.736), (.514, .711, -.639),
                         (.566, .563, -.518)], .386, unit(A([0, .8, -.6])), .067)
        sole.buckle((.279, .838, -.827), .39, .347, .058, yaw(-.31)@rotation_to((0, .65, .76)))


def tool_pocket(pack, s):
    """A deep canvas cup with a turned leather cuff and a recessed lining."""
    # The base tucks in along the path of the swinging glove. The lip is
    # wider and stands out just beyond the end of the bedroll.
    # Each section gives height, distance from centre, depth and two radii.
    profile = [(2.51, 1.309, 2.123, .217, .119), (2.616, 1.358, 2.113, .285, .181),
               (2.832, 1.419, 2.128, .303, .221),
               (3.044, 1.568, 2.228, .359, .28), (3.265, 1.679, 2.233, .452, .324),
               (3.512, 1.712, 2.201, .49, .37), (3.817, 1.723, 2.162, .474, .365),
               (3.938, 1.735, 2.147, .455, .35), (3.97, 1.741, 2.147, .479, .387),
               (4.092, 1.75, 2.147, .482, .393), (4.146, 1.75, 2.147, .462, .365),
               (4.158, 1.771, 2.147, .417, .304), (4.117, 1.777, 2.147, .392, .27),
               (3.922, 1.747, 2.147, .367, .254), (3.825, 1.71, 2.147, .237, .181)]
    a = np.arange(16)*pi/8
    radial = np.c_[s*np.cos(a), a*0, np.sin(a)]
    p = A([[s*x, y, z]+radial*[w, 0, d] for y, x, z, w, d in profile])
    # Ease the inner gusset into the pack under the flap and scarf.
    p[:7, :, 0] += s*.094*np.minimum(0, np.cos(a))
    p[:7, :, 2] += .211*np.minimum(0, np.cos(a))*np.maximum(0, np.sin(a))
    n = unit(s*np.cross(np.gradient(p, axis=0), np.roll(p, -1, 1)-np.roll(p, 1, 1)))
    n[0] -= Y
    n[-1] += Y
    pack.add(CANVAS, rings(p[:8], n[:8]))
    pack.add(HIDE, rings(p[7:13], n[7:13]))
    pack.add(DARK, rings(p[12:], n[12:]))
    for edge, color in ((0, CANVAS), (-1, DARK)):
        k = np.arange(1, len(a)-1)
        pack.add(color, (p[edge], unit(n[edge]), np.c_[0*k, k, k+1]))


def tools(pack):
    # Both shafts extend well inside the pockets, with the heads above
    # the rolled cuff. A shallow outward lean clears the bedroll.
    wrench = pack.at((-1.666, 3.382, 2.161), spin(.307)@yaw(.325))
    brush = pack.at((1.679, 3.384, 2.161), spin(-.335)@yaw(.07))
    wrench.pad(GREY, (0, .591, 0), (.194, .934, .161))
    wrench.pad(METAL, (0, .723, .055), (.157, .81, .131))
    # Paired outer and inner contours from the throat to one jaw tip.
    # A broad flat face and rolled bevel keep the open end clear from above.
    jaw = A([[(0, 1.15), (0, 1.625)], [(-.263, 1.21), (-.139, 1.64)],
             [(-.493, 1.381), (-.236, 1.702)], [(-.594, 1.589), (-.266, 1.789)],
             [(-.568, 1.816), (-.266, 1.91)], [(-.468, 2.004), (-.266, 2.024)],
             [(-.335, 2.118), (-.266, 2.118)]])
    jaw[:, :, 0] *= .932
    jaw = np.concatenate([jaw[:0:-1]*[-1, 1], jaw])
    tangent = np.gradient(jaw, axis=0)
    outer, inner = unit(np.stack([-tangent[..., 1], tangent[..., 0]], axis=-1)).transpose(1, 0, 2)
    # Normal to each contour, with a small roll onto the two end faces.
    outer = np.c_[outer, np.zeros(len(jaw))]
    inner = np.c_[inner, np.zeros(len(jaw))]
    pos, normals = [], []
    for u, z, nx, nz in [(0, .118, 1, 0), (.06, .171, .64, .77), (.17, .188, 0, 1),
                          (.83, .188, 0, 1), (.94, .171, -.64, .77), (1, .118, -1, 0)]:
        edge = jaw[:, 0]*(1-u)+jaw[:, 1]*u
        pos.append(np.c_[edge, np.full(len(jaw), z)])
        normal = nx*(outer if u < .5 else inner)+nz*Z
        normal[[0, -1]] += .65*Y
        normals.append(normal)
    pos += [row*[1, 1, -1] for row in pos[::-1]]
    normals += [row*[1, 1, -1] for row in normals[::-1]]
    wrench.add(METAL, rings(np.stack(pos, 1), np.stack(normals, 1), True))

    brush.add(HIDE, sweep([(0, -.32, 0), (0, .73, 0), (0, 1.01, 0), (0, 1.24, 0)],
                          [.172, .183, .237, .389], .192, 10))
    brush.pad(GREY, (0, 1.246, 0), (.453, .208, .222), .35)
    brush.pad(METAL, (0, 1.258, 0), (.465, .146, .243), .32)
    # A few broad, splayed bundles keep the brush edge legible at a distance.
    for i in range(-2, 3):
        h = .405-.014*abs(i)
        brush.pad(FLAP if abs(i)==2 else SHINE, (i*.184, 1.76, 0),
                  (.124, h, .184), .36, 8, spin(-.063*i))
        brush.line(CREAM, [(i*.167, 1.438, .157), (i*.203, 2.036-.015*abs(i), .166)], .025)
    for s in (-1, 1):
        brush.dot(GOLD, (s*.322, 1.258, .238), .073, 5)
        brush.dot(GOLD, (s*.322, 1.258, -.238), .073, 5)


def dial(m, pack):
    """The big gauge that says what the job is, with a needle that never sits still."""
    lean = A([[1, 0, 0], [0, cos(DIAL_TILT), sin(DIAL_TILT)], [0, -sin(DIAL_TILT), cos(DIAL_TILT)]])
    d = pack.at(PIVOTS["needle"], lean)
    d.oval(DARK, (0, 0, -.38), (.84, .3, .84), .4, 1, 6, 24, rotation_to(Z))
    a = np.linspace(0, 2*pi, 25)
    ring = np.c_[.78*np.cos(a), .78*np.sin(a), 0*a-.05]
    d.add(SHINE, sweep(ring, .11, sides=8, caps=False))
    d.oval(CREAM, (0, 0, -.06), (.75, .05, .75), .5, 1, 4, 24, rotation_to(Z))
    for k in (-2, 0):
        c, s = cos(pi/2-k*.62), sin(pi/2-k*.62)
        d.line(INK, [(.44*c, .44*s, .0), (.6*c, .6*s, .0)], .06, 6)
    # The far end of the scale, where the needle likes to go.
    d.line(HAIR, [(.5*cos(t), .5*sin(t), .0) for t in np.linspace(.75, -.55, 9)], .125, 6)
    hand = Part(m, "needle").at(PIVOTS["needle"])
    hand.line(INK, [(0, -.24, .08), (0, .1, .08), (0, .56, .08)], .085, 6)
    hand.dot(SHINE, (0, 0, .09), .15, 8)


def pack(m):
    d = Part(m, "pack")
    # Round the forward corners inward to clear the cuffs at full swing.
    p, n, f = superquadric((0, 3.199, 1.496), (1.367, 1.276, .744), .432, .286, lat=8, lon=24)
    inset = np.maximum(0, 2.037-p[:, 2])
    scale = 1-.323*inset
    n[:, 0] /= scale
    n[:, 2] -= .323*n[:, 0]*p[:, 0]*(inset > 0)
    p[:, 0] *= scale
    d.add(CANVAS, (p, unit(n), f))
    d.pad(HIDE, (0, 3.807, 2.17), (1.319, .664, .169), .49, 20)
    for s in (-1, 1):
        tool_pocket(d, s)
    tools(d)
    dial(m, d)
    d.oval(OLIVE, (0, 4.34, 2.008), (.58, 1.495, .58), .25, 1, 8, 20, rotation_to(X))
    for s in (-1, 1):
        d.oval(DARK, (s*1.484, 4.34, 2.008), (.478, .037, .478), .43, 1, 4, 16, rotation_to(X))
        pts = [(s*1.53, 4.34+(.061+.038*t)*sin(t), 2.008+(.061+.038*t)*cos(t))
               for t in np.linspace(0, 10.4, 27)]
        d.line(OLIVE, pts, .094, 6, X)
        angles = np.linspace(-1.82, 2.18, 14)
        normals = A([(0, cos(t), sin(t)) for t in angles])
        strap = [.655*s, 4.34, 2.008]+.602*normals
        d.strap(BELT, strap, .324, normals, .065)
        d.strap(BELT, [strap[-3], strap[-2], (.655*s, 3.492, 2.361)], .274)
    d.buckle((-.655, 4.234, 2.676), .43, .36, .068)
    d.dot(GOLD, PIVOTS["tag"], .1)
    big_tag(m)


def meter(m):
    d = Part(m, "meter", rot=rotation_to((0, 1, -.26)))
    d.pad(GREY, (0, .32, 0), (.475, .721, .225), .506, 16)
    d.pad(CREAM, (0, .473, .21), (.42, .49, .055), .428, 16)
    d.pad(DARK, (0, .634, .259), (.345, .242, .033))
    d.pad(SKY, (0, .634, .297), (.311, .209, .029))
    d.add(INK, tube([(0, .468, .335), (.173, .771, .335)], .024, 6))
    d.dot(INK, (0, .467, .336), .054)
    d.oval(BELT, (0, .191, .315), (.119, .095, .119), .52, 1, 4, 12, rotation_to(Z))
    d.pad(SHINE, (.021, .228, .409), (.021, .057, .011), rot=spin(-.4))
    d.oval(HIDE, (.591, .48, 0), (.095, .299, .095), .48, 1, 6, 10)
    d.oval(METAL, (.591, .821, 0), (.057, .154, .057), .63, 1, 4, 10)
    coil = [(.591, .213, 0)]+[(.591+.067*cos(t), .146-.017*t, .067*sin(t))
                            for t in np.linspace(0, 6*pi, 37)]
    d.line(DARK, coil+[(.566, -.301, 0), (.441, -.332, 0), (.292, -.253, 0)], .032, 5)


def write(m, path):
    """Insert pivot translations, preserving the complete original BIN chunk."""
    m.write_glb(path)
    data = path.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+length])
    for node in doc["nodes"][1:]:
        node["translation"] = PIVOTS[node["name"]]
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" "*(-len(js)%4)
    path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, len(data)+len(js)-length, len(js), 0x4E4F534A)
                     +js+data[20+length:])


def check(path):
    """Read the exported GLB and check the rig, materials and actual vertex bounds."""
    data = path.read_bytes()
    magic, version, size, length, chunk = struct.unpack_from("<4sIII4s", data)
    assert (magic, version, size, chunk) == (b"glTF", 2, len(data), b"JSON")
    assert length % 4 == 0 and data[24+length:28+length] == b"BIN\0"
    doc = json.loads(data[20:20+length])
    nodes = [n for n in doc["nodes"] if "mesh" in n]
    assert len(nodes) == len(PIVOTS) and {n["name"] for n in nodes} == PIVOTS.keys()
    materials = doc["materials"]
    assert len(materials) <= 28
    for material in materials:
        pbr = material["pbrMetallicRoughness"]
        assert pbr["roughnessFactor"] == .75 and pbr["baseColorFactor"][3] == 1
        assert "emissiveFactor" not in material

    def vectors(index):
        acc = doc["accessors"][index]
        offset = doc["bufferViews"][acc["bufferView"]]["byteOffset"]
        return np.frombuffer(data, "<f4", acc["count"]*3, 28+length+offset).reshape(-1, 3)

    tris = 0
    limits = {}
    print(f"All {len(nodes)} mesh nodes present. Checked translations and materials")
    for node in nodes:
        name = node["name"]
        assert tuple(node["translation"]) == PIVOTS[name], name
        prims = doc["meshes"][node["mesh"]]["primitives"]
        colors = {"#"+materials[p["material"]]["name"] for p in prims}
        if name.endswith("_suit"):
            assert colors == {SUIT}, name
        else:
            assert SUIT not in colors, name
        if name in ("boot_l", "boot_r"):
            assert colors == {BOOT}, name
        if name in ("boot_l_detail", "boot_r_detail"):
            assert {TOE, SOLE} <= colors, name
        if name == "hair_out":
            assert colors == {HAIR, RUSSET}, name
        for p in prims:
            normals = vectors(p["attributes"]["NORMAL"])
            assert np.allclose(np.linalg.norm(normals, axis=1), 1), name
            tris += doc["accessors"][p["indices"]]["count"]//3
        xyz = np.vstack([vectors(p["attributes"]["POSITION"]) for p in prims])
        assert np.isfinite(xyz).all(), name
        y = xyz[:, 1].astype(float) + node["translation"][1]
        limits[name] = (y.min(), y.max())
        print(f"  {name:19} {str(node['translation']):23}", SUIT if name.endswith("_suit") else "")

    for foot in ("boot_l", "boot_r"):
        low = min(limits[foot][0], limits[foot+"_detail"][0])
        assert abs(low) <= .01
        print(f"{foot} sole world y = {low:.5f}")
    # The unattached meter is in grip coordinates, including its cable below zero.
    low, high = np.array([b for n, b in limits.items() if n != "meter"]).T
    print(f"Standing world y = {low.min():.5f} to {high.max():.5f}")
    print(f"{tris:,} triangles, {size:,} bytes, {len(materials)} colours")
    assert low.min() >= -.00001 and high.max() <= 7.95
    assert limits["pack"][1] <= 6
    assert limits["hair_out"][1] < limits["goggles"][1]
    assert tris <= 36000 and size <= 2_200_000


# How much of its own colour each face colour gives off, so the face reads in the hood's shadow.
FACE = {"FFB784": .38, "F17D66": .3, "FFF6DF": .45, "EAC28C": .3, "85553B": .2, HAIR[1:]: .22}
EYES = {"FFF6DF": .5, "85553B": .3, "EAC28C": .3}


def settle(path):
    """Puts the parts on the game's joints, in meters."""
    joints = {}
    for name, s in SIDES:
        joints[f"leg_{name}_suit"] = joints[f"leg_{name}_detail"] = (s*.72, 1.15, 0)
        joints[f"boot_{name}"] = joints[f"boot_{name}_detail"] = (s*.72, .6, -.2)
    rejoint(path, joints)
    lift(path, {"head_detail": FACE, "eyes": EYES})

    # Only lifted copies of blush and white are used. Remove the orphaned
    # originals, retaining both strengths of white for the eyes and teeth.
    doc, blob = _read(path)
    prims = [p for mesh in doc["meshes"] for p in mesh["primitives"]]
    used = sorted({p["material"] for p in prims})
    remap = {old: new for new, old in enumerate(used)}
    doc["materials"] = [doc["materials"][i] for i in used]
    for p in prims:
        p["material"] = remap[p["material"]]
    assert len(used) <= 28
    _write(path, doc, blob)
    print(f"Final GLB has {len(used)} materials and {path.stat().st_size:,} bytes")


def main():
    m = MeshModel("remote_operator")
    m.roughness = .75
    hood(m)
    portrait(m)
    scarf(m)
    torso(m)
    for name, s in SIDES:
        limbs(m, name, s)
    pack(m)
    scarf_tail(m)
    meter(m)
    path = Path(__file__).resolve().parents[2]/"assets/voxels_cute/remote_operator.glb"
    write(m, path)
    check(path)
    settle(path)


if __name__ == "__main__":
    main()
