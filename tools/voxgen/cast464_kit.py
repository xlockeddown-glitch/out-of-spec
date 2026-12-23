"""Shared modelling tools for the main cast (Bram, Kestrel, Lin and Captain Quill).

Bodies, faces and hands are smooth distance fields, skinned with rings where a shape has an
axis and with surface nets where it doesn't. Pockets, stitches and painted features are laid
onto those fields, so they follow the cloth. A last pass bakes soft contact shading into the
vertex colors. Units are voxel units (1 = 0.2 m) from the ground, figure facing -Z, and its
own left hand is at -X. The game wants meters around joints, see scripts/npc/cast_art.gd.
"""
from __future__ import annotations

import json
import struct
from math import cos, pi, sin
from pathlib import Path

import numpy as np

from cute414_operator import A, X, Y, Z, rings, smooth_path, spin, sweep, unit, yaw
from cute_mesh_glb import rotation_to, superquadric
from voxlib import _srgb_to_linear, hex_rgb

UNIT_M = 0.2
OUT = Path(__file__).resolve().parents[2] / "assets/voxels_cute"
MIRROR = np.diag([-1.0, 1.0, 1.0])


def pitch(t):
    return A([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]])


# --- Distance fields: functions from points (n, 3) to a value, negative inside ---

def ell(center, radii, rot=None):
    c, r = A(center, float), A(np.broadcast_to(radii, 3), float)

    def f(p):
        q = p - c if rot is None else (p - c) @ rot
        k = np.linalg.norm(q / r, axis=-1)
        g = np.linalg.norm(q / r**2, axis=-1).clip(1e-6)
        return np.where(k < 1e-4, -r.min(), k * (k - 1) / g)
    return f


def box(center, half, r, rot=None):
    c, h = A(center, float), A(half, float) - r

    def f(p):
        q = np.abs(p - c if rot is None else (p - c) @ rot) - h
        return np.linalg.norm(q.clip(0), axis=-1) + q.max(-1).clip(None, 0) - r
    return f


def chain(points, radii):
    """A rounded limb through points, its thickness blending from joint to joint."""
    pts = A(points, float)
    rad = np.broadcast_to(radii, len(pts))

    def f(p):
        best = np.full(p.shape[:-1], 1e9)
        for a, b, ra, rb in zip(pts, pts[1:], rad, rad[1:]):
            t = (((p - a) @ (b - a)) / ((b - a) @ (b - a))).clip(0, 1)
            best = np.minimum(best, np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1) - ra - t * (rb - ra))
        return best
    return f


def blend(k, *fields):
    def f(p):
        out = fields[0](p)
        for g in fields[1:]:
            d = g(p)
            h = (.5 + .5 * (d - out) / k).clip(0, 1)
            out = d + (out - d) * h - k * h * (1 - h)
        return out
    return f


def carve(k, field, *holes):
    def f(p):
        out = field(p)
        for g in holes:
            d = -g(p)
            h = (.5 - .5 * (d - out) / k).clip(0, 1)
            out = d + (out - d) * h + k * h * (1 - h)
        return out
    return f


def inflate(field, amount):
    return lambda p: field(p) - amount


def placed(field, origin, rot=np.eye(3)):
    return lambda p: field((p - A(origin)) @ rot)


def loft(rows):
    """A body along Y. Rows of (y, center x, center z, half width, front, back, squareness 2..4)."""
    t = A(rows, float)
    slope = np.gradient(t[:, 1:], t[:, 0], axis=0)

    def f(p):
        y = p[..., 1].clip(t[0, 0], t[-1, 0])
        i = (np.searchsorted(t[:, 0], y, side="right") - 1).clip(0, len(t) - 2)
        h = t[i + 1, 0] - t[i, 0]
        s = ((y - t[i, 0]) / h)[..., None]
        h = h[..., None]
        v = ((1 - 3*s**2 + 2*s**3) * t[i, 1:] + s*(1-s)**2 * h * slope[i]
             + (3*s**2 - 2*s**3) * t[i + 1, 1:] + s**2*(s-1) * h * slope[i + 1])
        x, z = p[..., 0] - v[..., 0], p[..., 2] - v[..., 1]
        rz = np.where(z < 0, v[..., 3], v[..., 4])
        e = v[..., 5]
        k = (np.abs(x / v[..., 2])**e + np.abs(z / rz)**e)**(1 / e)
        out = (k - 1) * np.minimum(v[..., 2], rz)
        return out + np.abs(p[..., 1] - y)
    return f


def folds(field, *creases):
    """Raises soft ridges (or sinks them) along lines: (points, half width, height)."""
    def f(p):
        out = field(p)
        for pts, wide, high in creases:
            pts = A(pts, float)
            near = np.full(p.shape[:-1], 1e9)
            along = np.zeros(p.shape[:-1])
            for i, (a, b) in enumerate(zip(pts, pts[1:])):
                t = (((p - a) @ (b - a)) / ((b - a) @ (b - a))).clip(0, 1)
                d = np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1)
                along = np.where(d < near, (i + t) / (len(pts) - 1), along)
                near = np.minimum(near, d)
            out = out - high * np.exp(-(near / wide)**2) * (.25 + .75 * np.sin(pi * along))
        return out
    return f


def slope_of(field, p, e=.012):
    return np.stack([field(p + e*d) - field(p - e*d) for d in np.eye(3)], -1) / (2 * e)


def hug(field, points, lift=0.0, steps=7):
    """Slides points to the nearest skin of a field, then lifts them off it."""
    p = A(points, float)
    for _ in range(steps):
        g = slope_of(field, p)
        p = p - (field(p) / (g * g).sum(-1).clip(.05))[..., None].clip(-.4, .4) * g
    n = unit(slope_of(field, p))
    return p + n * (lift if np.ndim(lift) == 0 else A(lift)[..., None]), n


def shoot(field, origins, dirs, far, steps=48, last=False):
    """Where rays starting inside a field come out (`last`: the outermost way out)."""
    o, d = np.broadcast_arrays(A(origins, float), A(dirs, float))
    t = np.linspace(0, far, steps)
    inside = field(o[..., None, :] + t[:, None] * d[..., None, :]) < 0
    if last:
        k = steps - 1 - np.argmax(inside[..., ::-1], -1)
        k = np.where(inside.any(-1), k, 0)
    else:
        k = np.argmax(~inside, -1) - 1
    lo = t[k.clip(0, steps - 2)]
    hi = t[k.clip(0, steps - 2) + 1]
    for _ in range(14):
        mid = (lo + hi) / 2
        ins = field(o + mid[..., None] * d) < 0
        lo, hi = np.where(ins, mid, lo), np.where(ins, hi, mid)
    return o + np.where(k < 0, 0, lo)[..., None] * d


# --- Skins ---

def skin(grid, caps=False, normals=None):
    """Triangles over a grid of closed rings, with normals from the grid itself."""
    g = A(grid, float)
    if normals is None:
        around = np.roll(g, -1, 1) - np.roll(g, 1, 1)
        normals = np.cross(np.gradient(g, axis=0), around)
        out = g - g.mean(1, keepdims=True)
        if (normals * out).sum() < 0:
            normals = -normals
        flat = np.linalg.norm(normals, axis=-1).max(1) < 1e-7
        for i in np.flatnonzero(flat):
            j = 1 if i == 0 else i - 1
            normals[i] = normals[j].mean(0)
    pos, nor, faces = rings(g, normals)
    if caps:
        rows, sides, _ = g.shape
        for i, j in ((0, 1), (rows - 1, rows - 2)):
            face = unit(g[i].mean(0) - g[j].mean(0))
            k = np.arange(1, sides - 1)
            start = len(pos)
            pos = np.vstack([pos, g[i]])
            nor = np.vstack([nor, np.tile(face, (sides, 1))])
            faces = np.vstack([faces, np.c_[0*k, k, k+1] + start])
    return pos, nor, faces


def wrap(field, axis, sides=24, far=3.0, turn=0.0, last=False):
    """Rings around an axis (points from end to end), grown out to a field's skin."""
    c = A(axis, float)
    t = unit(np.gradient(c, axis=0))
    ref = Z if abs(t[:, 2]).max() < .75 else X
    u = unit(np.cross(t, ref))
    v = np.cross(t, u)
    a = np.arange(sides) * 2 * pi / sides + turn
    d = u[:, None] * np.cos(a)[:, None] + v[:, None] * np.sin(a)[:, None]
    g = shoot(field, c[:, None], d, far, last=last)
    return rings(g, slope_of(field, g))


def upright(field, ys, sides=28, x=0.0, z=0.0, far=3.0, front=0.0, last=False):
    """Level rings around a standing axis. `front` crowds the columns towards the face."""
    a = np.arange(sides) * 2 * pi / sides
    a = a + front * np.sin(a)
    ys = A(ys, float)
    xs = np.interp(ys, *x) if isinstance(x, tuple) else np.full(len(ys), x)
    zs = np.interp(ys, *z) if isinstance(z, tuple) else np.full(len(ys), z)
    c = np.c_[xs, ys, zs]
    d = np.c_[np.sin(a), 0*a, -np.cos(a)]
    # Columns crowd around angle pi, so that is where the front goes.
    d = -d if front else d
    g = shoot(field, c[:, None], d[None], far, last=last)
    return rings(g, slope_of(field, g))


def star(field, center, rows=20, sides=32, far=3.0, front=0.0):
    """A closed skin seen from one point inside, with poles above and below."""
    lat = np.linspace(-pi/2, pi/2, rows + 1)
    a = np.arange(sides) * 2 * pi / sides
    a = a + front * np.sin(a)
    d = np.stack([np.cos(lat)[:, None] * -np.sin(a), np.broadcast_to(np.sin(lat)[:, None], (rows + 1, sides)),
                  np.cos(lat)[:, None] * np.cos(a)], -1)
    g = shoot(field, A(center, float), d, far)
    return rings(g, slope_of(field, g))


def nets(field, low, high, cell=.07):
    """Surface nets: an even skin over any field, for hands, ears and tools."""
    low, high = A(low, float), A(high, float)
    n = np.ceil((high - low) / cell).astype(int) + 1
    axes = [low[i] + cell * np.arange(n[i]) for i in range(3)]
    pts = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    v = field(pts.reshape(-1, 3)).reshape(n)
    s = v < 0
    total = np.zeros(tuple(n - 1) + (3,))
    count = np.zeros(tuple(n - 1))
    for ax in range(3):
        b, c = [i for i in range(3) if i != ax]
        lo = [slice(None)] * 3
        hi = [slice(None)] * 3
        lo[ax], hi[ax] = slice(0, -1), slice(1, None)
        va, vb = v[tuple(lo)], v[tuple(hi)]
        cross = (va < 0) != (vb < 0)
        t = np.where(cross, va / np.where(cross, va - vb, 1), 0)
        p = pts[tuple(lo)] + (t * cell)[..., None] * np.eye(3)[ax]
        for db in (0, 1):
            for dc in (0, 1):
                cut = [slice(None)] * 3
                cut[b] = slice(db, n[b] - 1 + db)
                cut[c] = slice(dc, n[c] - 1 + dc)
                w = cross[tuple(cut)]
                total += p[tuple(cut)] * w[..., None]
                count += w
    live = count > 0
    index = np.full(live.shape, -1)
    index[live] = np.arange(live.sum())
    pos = total[live] / count[live][:, None]
    quads = []
    for ax in range(3):
        b, c = [i for i in range(3) if i != ax]
        lo = [slice(None)] * 3
        hi = [slice(None)] * 3
        lo[ax], hi[ax] = slice(0, -1), slice(1, None)
        cross = np.argwhere(s[tuple(lo)] != s[tuple(hi)])
        ok = (cross[:, b] > 0) & (cross[:, c] > 0) & (cross[:, b] < n[b] - 1) & (cross[:, c] < n[c] - 1)
        cross = cross[ok]
        corner = []
        for db, dc in ((1, 1), (0, 1), (0, 0), (1, 0)):
            q = cross.copy()
            q[:, b] -= db
            q[:, c] -= dc
            corner.append(index[tuple(q.T)])
        quads.append(np.stack(corner, -1))
    q = np.concatenate(quads)
    for _ in range(3):
        g = slope_of(field, pos)
        pos = pos - (field(pos) / (g * g).sum(-1).clip(.2))[:, None].clip(-cell/2, cell/2) * g
    return pos, unit(slope_of(field, pos, .02)), np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])


def slab(grid, thick):
    """A sheet of cloth or leather with rounded edges from a grid of points on its outer face."""
    g = A(grid, float)
    n = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
    n = unit(n)
    h = np.broadcast_to(thick, g.shape[:2])[..., None] / 2
    side = unit(np.gradient(g, axis=1))
    top = g + n*h*.8
    low = (g - n*h*.8)[:, ::-1]
    left, right = g[:, :1] - side[:, :1]*h[:, :1]*.8, g[:, -1:] + side[:, -1:]*h[:, -1:]*.8
    ring = np.concatenate([left, top, right, low], 1)
    out = np.concatenate([-side[:, :1], n, side[:, -1:], -n[:, ::-1]], 1)
    ends, turned = [], []
    for i, j in ((0, 1), (-1, -2)):
        mid = np.concatenate([g[i, :1], g[i], g[i, -1:], g[i, ::-1]])
        away = unit(mid - np.concatenate([g[j, :1], g[j], g[j, -1:], g[j, ::-1]]))
        ends.append((mid + away*h[i, 0]*.8)[None])
        turned.append((away + .3*out[i])[None])
    return rings(np.concatenate([ends[0], ring, ends[1]]), unit(np.concatenate([turned[0], out, turned[1]])))


def lathe(profile, sides=24):
    """Turned around Y from (radius, height) pairs, with soft normals along the profile."""
    p = A(profile, float)
    a = np.arange(sides) * 2 * pi / sides
    radial = np.c_[np.cos(a), 0*a, np.sin(a)]
    d = np.gradient(p, axis=0)
    pos = A([r*radial + y*Y for r, y in p])
    nor = A([dy*radial - dr*Y for dr, dy in d])
    for i in (0, -1):
        if p[i, 0] < 1e-6:
            nor[i] = np.sign(d[i, 0]) * (-Y) if i == 0 else -np.sign(d[i, 0]) * Y
    return pos, unit(nor)


# --- The figure ---

class Cast:
    def __init__(self, name, joints):
        self.name = name
        self.joints = {k: A(v, float) for k, v in joints.items()}
        self.parts = {}
        self.rough = {}
        self.metal = {}
        self.glow = {}

    def part(self, name, origin=(0, 0, 0), rot=np.eye(3)):
        return Pen(self, name, A(origin, float), rot)

    def joint(self, name):
        return self.joints[name if name in self.joints else name.split("__")[0]]


class Pen:
    """Draws into one part, optionally from a frame of its own."""
    def __init__(self, cast, name, origin, rot):
        self.cast, self.name, self.origin, self.rot = cast, name, origin, rot

    def at(self, origin, rot=np.eye(3)):
        return Pen(self.cast, self.name, self.origin + self.rot @ A(origin, float), self.rot @ rot)

    def add(self, color, shape, tone=1.0):
        """`tone` multiplies the color: a number, one a vertex, or a function of local points."""
        for pos, nor, idx, *own in shape if isinstance(shape, list) else [shape]:
            pos, idx = A(pos, float), A(idx).reshape(-1, 3)
            shade = tone(pos) if callable(tone) else A(tone, float)
            if own:
                shade = shade * own[0] if np.ndim(shade) < 2 or np.ndim(own[0]) == 2 else shade * own[0][:, None]
            if np.ndim(shade) == 1 and len(shade) == len(pos):
                shade = shade[:, None]
            shade = np.broadcast_to(shade, (len(pos), 3))
            world, n = pos @ self.rot.T + self.origin, unit(nor @ self.rot.T)
            face = np.cross(world[idx[:, 1]] - world[idx[:, 0]], world[idx[:, 2]] - world[idx[:, 0]])
            keep = np.linalg.norm(face, axis=1) > 1e-8
            idx, face = idx[keep], face[keep]
            flip = (face * n[idx].sum(1)).sum(1) < 0
            idx[flip] = idx[flip][:, ::-1]
            self.cast.parts.setdefault(self.name, {}).setdefault(color.upper(), []).append((world, n, idx, shade))

    def oval(self, color, center, radii, rot=None, lat=8, lon=14, tone=1.0):
        r = A(np.broadcast_to(radii, 3), float)
        e = np.linspace(-pi/2, pi/2, lat + 1)[:, None]
        a = np.arange(lon) * 2 * pi / lon
        n = np.stack([np.cos(e)*np.cos(a), np.sin(e) + 0*a, np.cos(e)*np.sin(a)], -1)
        p, n = n * r, n / r
        if rot is not None:
            p, n = p @ rot.T, n @ rot.T
        self.add(color, rings(p + A(center), n), tone)

    def block(self, color, center, half, soft=.35, rot=None, lat=8, lon=20, tone=1.0):
        """A rounded box: half sizes along X, Y and Z."""
        self.add(color, superquadric(center, half, soft, soft, rot, lat, lon), tone)

    def turned(self, profile, colors, sides=24, tone=1.0):
        """A lathe shape around Y, one color a step of the profile."""
        pos, nor = lathe(profile, sides)
        for i, color in enumerate(colors):
            self.add(color, rings(pos[i:i+2], nor[i:i+2]), tone)

    def line(self, color, points, radius, depth=None, sides=6, normal=Z, tone=1.0):
        self.add(color, sweep(points, radius, depth, sides, normal), tone)

    def loop(self, color, points, radius, depth=None, sides=8, normal=Z, tone=1.0):
        """A closed ring through points; the last must repeat the first."""
        self.add(color, sweep(points, radius, depth, sides, normal, caps=False), tone)

    def stitches(self, color, path, normals=None, dash=.13, gap=.085, radius=.02, lift=.006):
        """Even dashes along a dense path."""
        p = A(path, float)
        n = np.broadcast_to(Z if normals is None else A(normals, float), p.shape)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        count = max(1, round((far[-1] + gap) / (dash + gap)))
        step = far[-1] / count
        for i in range(count):
            at = i * step + step * A([gap/2, gap/2 + dash*.5, gap/2 + dash]) / (dash + gap)
            q = np.stack([np.interp(at, far, p[:, k]) for k in range(3)], -1)
            m = unit(np.stack([np.interp(at, far, n[:, k]) for k in range(3)], -1))
            self.dash(color, q + m*lift, m, radius, radius*.9)

    def dash(self, color, line, normals, width, high=0.0):
        """One raised stitch, or with no height a hair painted flat onto the skin."""
        a, b = line[0], line[-1]
        n = unit(normals[len(normals)//2])
        side = unit(np.cross(b - a, n))
        if not high:
            m = line[len(line)//2]
            self.add(color, ([a, m + side*width, b, m - side*width], [n]*4, [[0, 1, 2], [0, 2, 3]]))
            return
        e = (b - a)*.16
        pos = [a - side*width, a + side*width, b + side*width, b - side*width, a + e + n*high, b - e + n*high]
        self.add(color, (pos, unit(A([-side + n*.3, side + n*.3, side + n*.3, -side + n*.3, n, n])),
                         [[0, 4, 5], [0, 5, 3], [1, 2, 5], [1, 5, 4], [0, 1, 4], [2, 3, 5]]))

    def patch(self, color, field, center, w, h, thick=.05, corner=.35, up=Y, sides=24, tone=1.0, bend=None):
        """A flat piece laid over a field. Returns path(inset) -> points and normals on its face.

        `corner`: 1 is an oval, small is square. `bend(u, v)` moves its outline.
        """
        c, n = hug(field, A([center], float))
        n = n[0]
        side = unit(np.cross(up, n))
        rise = np.cross(n, side)
        a = (np.arange(sides) + .5) * 2 * pi / sides
        cu, sv = np.cos(a), np.sin(a)
        cu, sv = np.sign(cu)*abs(cu)**corner, np.sign(sv)*abs(sv)**corner

        def lay(scale, lift, inset=0.0):
            u, v = cu * scale * (w - inset), sv * scale * (h - inset)
            if bend:
                u, v = bend(u, v)
            return hug(field, c[0] + u[:, None]*side + v[:, None]*rise + n*.02, lift)
        rows, nor = [], []
        out = cu[:, None]/w*side + sv[:, None]/h*rise
        out = unit(out)
        for scale, lift, roll in ((0, 1, 0), (.8, 1, .05), (.965, .82, .7), (1, .4, 2.0), (1, -.6, 4)):
            p, m = lay(scale, thick*lift)
            rows.append(p)
            nor.append(m + roll*out)
        self.add(color, rings(A(rows), A(nor)), tone)

        def path(inset=.07, lift=0.0):
            p, m = lay(1, thick + lift, inset)
            return np.vstack([p, p[:1]]), np.vstack([m, m[:1]])
        return path

    def decal(self, color, field, x, y, w, h, lift=.012, curve=0.0, outline=None, sides=24, tone=1.0, dome=0.0, far=-5.0):
        """Paint on a face, seen from the front: an oval, or outline(angles) -> x, y in -1..1."""
        a = np.arange(sides) * 2 * pi / sides
        dx, dy = (np.cos(a), np.sin(a)) if outline is None else outline(a)
        rows, nor = [], []
        for r, up, roll in ((0, 1, 0), (.5, .8, .5), (.82, .4, .9), (.965, .12, 1.2), (1, -.5, 2)):
            u = dx * r
            p = in_front(field, x + w*u, y + h*dy*r + curve*u**2, far)
            m = unit(slope_of(field, p))
            rows.append(p + m*(lift*(1 if r < .97 else -.6) + dome*up*(r < .97)))
            nor.append(m + roll*(.12 + dome*3)*np.c_[dx, dy, 0*dx])
        self.add(color, rings(A(rows), A(nor)), tone)

    def lock(self, color, control, width, flat=.5, guide=Z, rows=9, groove=.16, shape=None, dark=.72, smooth=3, sides=10):
        """A lock of hair: strands along it, plump in the middle and swept to a tip."""
        p = smooth_path(control, smooth)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        t = np.linspace(0, 1, rows)
        p = np.stack([np.interp(t*far[-1], far, p[:, k]) for k in range(3)], -1)
        p[1:-1] = (p[:-2] + 2*p[1:-1] + p[2:]) / 4
        at, wide = shape or ((0, .12, .35, .62, .82, .94, 1), (.55, .8, 1, .9, .6, .28, .03))
        w = width * np.interp(t, at, wide)
        tangent = unit(np.gradient(p, axis=0))
        n = guide(p) if callable(guide) else np.broadcast_to(guide, p.shape)
        u = unit(np.cross(tangent, n))
        n = np.cross(u, tangent)
        a = np.arange(sides) * 2 * pi / sides
        cut = np.where(np.sin(a) > -.1, .5 - .5*np.cos(np.arange(sides)*pi), 0)
        r = 1 - groove*cut*np.interp(t, (0, .2, .8, 1), (.7, 1, 1, .2))[:, None]
        grid = p[:, None] + (w[:, None]*r*np.cos(a))[..., None]*u[:, None] + (w[:, None]*flat*r*np.sin(a))[..., None]*n[:, None]
        tone = (1.06 - .3*cut) * np.interp(t, (0, .4, 1), (dark, 1, 1.1))[:, None]
        pos, nor, idx = skin(grid)
        self.add(color, (pos, nor, idx, tone.reshape(-1)))

    def buckle(self, color, center, w, h, r=.05, rot=np.eye(3), pin=True, corner=.3):
        b = self.at(center, rot)
        a = np.linspace(0, 2*pi, 17) + pi/8
        c, s = np.cos(a), np.sin(a)
        pts = np.c_[w/2*np.sign(c)*abs(c)**corner, h/2*np.sign(s)*abs(s)**corner, 0*a]
        pts[-1] = pts[0]
        b.loop(color, pts, r, r*.85, 6)
        if pin:
            b.line(color, [(-w/2, 0, -r*.5), (-w*.2, 0, -r*1.1), (w*.18, 0, -r*.9)], r*.6)

    def stud(self, color, center, normal, r=.06, high=.6, lon=10):
        self.oval(color, center, (r, r*high, r), rotation_to(tuple(normal)), 5, lon)


def in_front(field, x, y, far=-5.0):
    """The first skin met from the front at these x and y."""
    x, y = np.broadcast_arrays(A(x, float), A(y, float))
    o = np.stack([x, y, np.full(x.shape, far)], -1)
    return shoot(lambda p: -field(p), o, Z, 9.0, 90)


def limb(pen, color, field, axis, low, high, cell=.075, sides=14, tone=1.0):
    """A bare arm: rings along `axis` (from inside the sleeve to the wrist), and a finely cut hand
    between the corners `low` and `high`, both on one field so that no seam shows."""
    pen.add(color, wrap(field, axis, sides, 1.2), tone)
    pen.add(color, nets(field, low, high, cell), tone)


def close(points):
    return np.vstack([points, points[:1]])


def resample(points, count, smooth=4):
    p = smooth_path(points, smooth)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    t = np.linspace(0, far[-1], count)
    return np.stack([np.interp(t, far, p[:, k]) for k in range(3)], -1)


# --- Hands ---

class Hand:
    """A hand's field, and where the lines between its fingers run."""
    def __init__(self, field, digits, size, origin=(0, 0, 0), rot=np.eye(3)):
        self.field, self.digits, self.size, self.origin, self.rot = field, digits, size, A(origin, float), rot

    def __call__(self, p):
        return self.field((p - self.origin) @ self.rot / self.size) * self.size

    def placed(self, origin, rot=np.eye(3)):
        return Hand(self.field, self.digits, self.size, origin, rot)

    def tone(self, p, dark=(.62, .42, .4)):
        q = (p - self.origin) @ self.rot / self.size
        d = np.sort([f(q) for f in self.digits], 0)
        line = np.exp(-((d[1] - d[0])/.035)**2) * np.exp(-(d[0].clip(0)/.05)**2)
        return 1 - line[:, None]*(1 - A(dark))


def open_hand(size=1.0, curl=.35, thumb=.9, slim=1.0):
    """A relaxed hand hanging from the wrist: palm towards -X, thumb forward (-Z)."""
    palm = blend(.16, ell((.0, -.34, .0), (.2*slim, .34, .345)), ell((0, -.05, .02), (.19*slim, .2, .235)))
    hand = palm
    digits = []
    for i, (z, long, r) in enumerate(((-.265, .5, .1), (-.088, .58, .106), (.092, .55, .102), (.262, .43, .09))):
        a = curl * (1 + .16*i)
        p = [A([0.02, -.44, z*.92])]
        for k, part in enumerate((.42, .32, .26)):
            bend = a * (k + .55)
            p.append(p[-1] + long * part * A([-sin(bend), -cos(bend), .22*z]))
        digits.append(chain(p, [r*1.02, r*1.05, r, r*.86]))
        hand = blend(.022, hand, digits[-1])
    t = [(-.03, -.14, -.2), (-.08, -.32, -.41*thumb), (-.14, -.52, -.46*thumb), (-.2, -.66, -.44*thumb)]
    hand = blend(.06, hand, chain(t, [.13, .13, .115, .1]))
    return Hand(hand, digits, size)


def fist(grip=.17, size=1.0):
    """A hand closed around a bar standing along Y: knuckles forward (-Z), back of it at +X."""
    r = .112
    digits = []
    hand = ell((.27, -.02, .06), (.2, .4, .33))
    for i, y in enumerate((.32, .108, -.104, -.31)):
        far = (grip + r*.86) * (1 - .03*i)
        turn = A([.1, -.32, -.8, -1.35, -1.95, -2.55])*1.08
        pts = [(far*1.18*cos(t), y - .015*k, far*1.16*sin(t)) for k, t in enumerate(turn)]
        digits.append(chain(pts, r * A([1.05, 1.1, 1.08, 1.02, .98, .84]) * (1 - .05*i)))
        hand = blend(.03, hand, digits[-1])
    thumb = [(.2, .2, .32), (-.02, .33, .36), (-.24, .36, .2), (-.33, .35, -.02)]
    hand = blend(.06, hand, chain(thumb, [.15, .14, .13, .115]))
    return Hand(hand, digits, size)


def pointing(fingers, palm):
    """Turns a hanging `open_hand`: where its fingers point and where its palm looks."""
    f = unit(A(fingers, float))
    n = A(palm, float)
    n = unit(n - (n @ f)*f)
    return np.column_stack([-n, -f, np.cross(n, f)])


# --- Finish ---

def _shade(verts, normals, spots, faces, areas, reach=1.5, strength=1.25):
    out = np.zeros(len(verts), np.float32)
    v, n = verts.astype(np.float32), normals.astype(np.float32)
    c, m, a = (q.astype(np.float32) for q in (spots, faces, areas))
    for i in range(0, len(v), 400):
        d = c[None] - v[i:i+400, None]
        r2 = (d*d).sum(-1) + 1e-6
        r = np.sqrt(r2)
        take = np.einsum("ijk,ik->ij", d, n[i:i+400]) / r
        give = -np.einsum("ijk,jk->ij", d, m) / r
        part = take.clip(0) * give.clip(0) * a / (pi*r2 + a) * (1 - r/reach).clip(0)
        out[i:i+400] = part.sum(1)
    return (out * strength).clip(0, .8)


def bake(cast, light=("eyes", "eyes_shut"), warm=(.34, .22, .26)):
    """Soft contact shading: folds, hair roots, under the chin and beside pockets."""
    tris = {}
    for name, colors in cast.parts.items():
        if name.split("__")[0] in light:
            continue
        got = [(p[i], n[i].mean(1)) for chunks in colors.values() for p, n, i, _ in chunks]
        t = np.concatenate([q[0] for q in got])
        face = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        area = np.linalg.norm(face, axis=1) / 2
        tris[name] = (t.mean(1), unit(np.concatenate([q[1] for q in got])), area)
    for name, colors in cast.parts.items():
        joint = name.split("__")[0]
        if joint in light:
            continue
        near = [k for k in tris if k.split("__")[0] == joint or (joint == "torso" and k.startswith("head"))
                or (joint[:3] == "leg" and k == "torso")]
        c, m, a = (np.concatenate([tris[k][i] for k in near]) for i in range(3))
        for chunks in colors.values():
            for k, (p, n, i, shade) in enumerate(chunks):
                dark = _shade(p, n, c, m, a)[:, None]
                chunks[k] = (p, n, i, shade * (1 - dark + dark*A(warm)))


def first_colors(parts):
    """The color that leads each mesh. The engine's import does not turn on vertex tones for the material of a
    mesh's first surface, only for the later ones, so each leading color must also be a later one somewhere
    (materials are shared) or be plain enough to need no tones."""
    names = sorted(parts)
    loss = {n: {c: max(abs(np.clip(k[3], 0, 1) - 1).max() for k in v) for c, v in parts[n].items()} for n in names}
    best = {}

    def cost(pick):
        return sum(loss[n][c] for n, c in pick.items()
                   if not any(c in loss[m] and pick[m] != c for m in names))

    for n in names:
        best[n] = min(loss[n], key=loss[n].get)
    for _ in range(4):
        for n in names:
            best[n] = min(loss[n], key=lambda c: (round(cost({**best, n: c}), 3), loss[n][c]))
    for n, c in best.items():
        if cost(best) > .02 and loss[n][c] > .02 and not any(c in loss[m] and best[m] != c for m in names):
            print(f"  {n}: {c} leads and loses its tones ({loss[n][c]:.2f})")
    return best


def write(cast, limit=30000):
    """Writes assets/voxels_cute/cast_<name>.glb and says what it costs."""
    doc = {"asset": {"version": "2.0", "generator": "out-of-spec voxgen (cast)"}, "scene": 0,
           "scenes": [{"nodes": [0]}], "nodes": [{"name": f"cast_{cast.name}", "children": []}],
           "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": []}
    blob = bytearray()
    looks = {}

    def store(data, kind, shape, target, **more):
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": kind,
                                 "count": len(data), "type": shape, **more})
        return len(doc["accessors"]) - 1

    def look(color):
        if color not in looks:
            lin = [_srgb_to_linear(v / 255) for v in hex_rgb(color[:7])]
            mat = {"name": color[1:], "pbrMetallicRoughness": {
                "baseColorFactor": lin + [1.0], "metallicFactor": cast.metal.get(color, 0.0),
                "roughnessFactor": cast.rough.get(color, .75)}}
            if color in cast.glow:
                mat["emissiveFactor"] = [min(1.0, v * cast.glow[color]) for v in lin]
            doc["materials"].append(mat)
            looks[color] = len(doc["materials"]) - 1
        return looks[color]

    first = first_colors(cast.parts)
    tris = faces = 0
    low, high = np.full(3, 9e9), np.full(3, -9e9)
    for name in sorted(cast.parts):
        at = cast.joint(name)
        prims = []
        for color, chunks in sorted(cast.parts[name].items(), key=lambda item: (item[0] != first[name], item[0])):
            start = np.cumsum([0] + [len(c[0]) for c in chunks[:-1]])
            pos = np.concatenate([c[0] for c in chunks])
            low, high = np.minimum(low, pos.min(0)), np.maximum(high, pos.max(0))
            p = ((pos - at) * UNIT_M).astype("<f4")
            n = np.concatenate([c[1] for c in chunks]).astype("<f4")
            # Tones above 1 are kept by a small margin: the brightest a vertex color can be is 1.
            s = np.concatenate([c[3] for c in chunks]).clip(0, 1)
            s = np.c_[(s*255).round(), np.full(len(s), 255)].astype("u1")
            i = np.concatenate([c[2] + b for c, b in zip(chunks, start)]).astype("<u4").reshape(-1)
            tris += len(i) // 3
            faces += 1
            prims.append({"attributes": {
                "POSITION": store(p, 5126, "VEC3", 34962, min=p.min(0).tolist(), max=p.max(0).tolist()),
                "NORMAL": store(n, 5126, "VEC3", 34962),
                "COLOR_0": store(s, 5121, "VEC4", 34962, normalized=True)},
                "indices": store(i, 5125, "SCALAR", 34963), "material": look(color)})
        doc["meshes"].append({"name": name, "primitives": prims})
        doc["nodes"].append({"name": name, "mesh": len(doc["meshes"]) - 1,
                             "translation": [round(float(v) * UNIT_M, 6) for v in at]})
        doc["nodes"][0]["children"].append(len(doc["nodes"]) - 1)
    blob.extend(b"\0" * (-len(blob) % 4))
    doc["buffers"].append({"byteLength": len(blob)})
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path = OUT / f"cast_{cast.name}.glb"
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON")
                     + text + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
    print(f"cast_{cast.name}: {tris:,} triangles, {faces} surfaces, {path.stat().st_size:,} bytes, "
          f"y {low[1]:.3f} to {high[1]:.3f}, x {low[0]:.2f} to {high[0]:.2f}, z {low[2]:.2f} to {high[2]:.2f}")
    assert tris <= limit and faces <= 64 and abs(low[1]) < .02 and path.stat().st_size < 2_000_000


# --- Shared pieces ---

def boot(pen, leather, sole, tall=1.05, wide=1.0, long=1.0, ankle=.5, tread=9, lugs=True, toe=1.0):
    """A stout boot at the pen's origin, its toe towards -Z. Returns the leather's field."""
    leg = [(0, .45, .16), (0, tall, .1)]
    shape = blend(.2, ell((0, .43*toe, -.78*long), (.6*wide, .43*toe, .56*long)),
                  ell((0, .36*toe, -.1), (.55*wide, .5*toe, .82)), chain(leg, [ankle*1.05, ankle]))
    shape = folds(shape, ([(-.5, .62, -.42), (0, .82, -.52), (.5, .62, -.42)], .07, -.035),
                  ([(-.5, .78, -.3), (0, .97, -.4), (.5, .78, -.3)], .07, -.03))
    solid = lambda p: np.maximum(np.maximum(shape(p), .17 - p[..., 1]), p[..., 1] - tall)
    pen.add(leather, star(solid, (0, .4, -.15), 12, 22))
    a = ((np.arange(tread)[:, None] + A([.12, .6, .68, 1.04])) * 2 * pi / tread).ravel()
    lug = np.tile([True, True, False, False], tread)
    tread *= 4
    if not lugs:
        tread = 20
        a, lug = np.arange(tread) * 2 * pi / tread, np.ones(tread, bool)
    s, c = np.sin(a), np.cos(a)
    half = wide * (.6 - .07*c - .05*c*c)
    out = np.c_[np.sign(s)*abs(s)**.8*half, 0*a,
                np.where(c < 0, -.2 + 1.2*long*np.sign(c)*abs(c)**.8, -.2 + .92*np.sign(c)*abs(c)**.8)]
    mid = A([0, 0, -.2])
    rows = [(.86, .1*(~lug)), (.985, .1*(~lug)), (np.where(lug, 1.03, .97), .02 + .08*(~lug)),
            (1.03, .12), (1.03, .21), (.92, .25)]
    grid = A([mid + (out - mid)*np.broadcast_to(k, tread)[:, None] + np.broadcast_to(y, tread)[:, None]*Y for k, y in rows])
    flat = np.tile(-Y, (tread, 1))
    side = unit(out - mid)
    nor = A([flat, flat + side*.4, side, side, side + Y*.3, np.tile(Y, (tread, 1))])
    pen.add(sole, rings(grid, unit(nor), True))
    return shape


def ear(pen, skin_color, side, center, size=1.0, tone=1.0, inner=(.9, .62, .56)):
    """An ear with a rolled rim and a hollow, on the figure's `side` (-1 or 1)."""
    f = carve(.07, blend(.1, ell((0, .02, 0), (.17, .42, .33)), ell((0, -.27, -.05), (.14, .2, .2))),
              ell((.2, .03, -.05), (.15, .27, .2)))
    f = blend(.05, f, chain([(.03, -.02, -.24), (.07, -.12, -.2)], [.08, .06]))
    p, n, i = nets(lambda q: f(q / size) * size, A((-.24, -.54, -.4))*size, A((.24, .5, .4))*size, .095*size)
    deep = np.exp(-(((p/size - A([.06, .02, -.04])) / A([.12, .26, .2]))**2).sum(-1))[:, None]
    shade = (1 - deep) + deep*A(inner)
    e = pen.at(center, np.diag([side, 1, 1]) @ yaw(.42) @ spin(-.12))
    e.add(skin_color, (p, n, i, shade * tone))


def glint(pen, color, field, x, y, r):
    pen.decal(color, field, x, y, r, r*1.15, .035, sides=10, dome=.01)
