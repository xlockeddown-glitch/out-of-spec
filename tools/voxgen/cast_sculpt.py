"""Clay for the main cast: the shared tools the cast46x_<name>.py scripts model people with.

Two ways to make a shape, both in meters, x right, y up, the front at -Z:
  * solids: functions from points (N, 3) to a distance, melted together with `blend` and turned
    into a mesh by `skin` (surface nets, thinned where the form is calm, normals from the solid);
  * sheets: grids and sweeps of points, for hat brims, hair locks, straps and hose.
Small things (eyes, pockets, stitches, freckles) are laid onto a surface through a `Face`, so they
follow its curve. `Person` bakes soft contact shade into the vertex colors and writes the model:
one node a part, standing on its joint, one surface a finish.
"""
from __future__ import annotations

import heapq
import json
import struct
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

from cute414_operator import rings, smooth_path, spin, sweep, unit, yaw
from voxlib import hex_rgb

A = np.array
X, Y, Z = np.eye(3)
OUT = Path(__file__).resolve().parents[2] / "assets/voxels_cute"


def pitch(t):
    """Turns about X: positive tips the top to the back (+Z)."""
    return A([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]])


# ---------------------------------------------------------------- solids

def ball(c, r):
    return lambda p: np.linalg.norm(p - A(c), axis=1) - r


def egg(c, radii, rot=None):
    c, r = A(c, float), A(radii, float)

    def f(p):
        q = p - c if rot is None else (p - c) @ rot
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / r**2, axis=1).clip(1e-9)
        return np.where(k0 < 1e-6, -r.min(), k0 * (k0 - 1) / k1)
    return f


def limb(points, radii, flat=None):
    """A rounded limb through `points`. `flat` = (axis, factor) squeezes it across that axis."""
    pts, r = A(points, float), np.broadcast_to(radii, len(points)).astype(float)

    def f(p):
        best = np.full(len(p), 1e9)
        for a, b, ra, rb in zip(pts[:-1], pts[1:], r[:-1], r[1:]):
            ab = b - a
            t = ((p - a) @ ab / (ab @ ab)).clip(0, 1)
            q = p - a - t[:, None] * ab
            if flat is not None:
                n = A(flat[0], float)
                q = q + np.outer(q @ n, n) * (1 / flat[1] - 1)
            best = np.minimum(best, np.linalg.norm(q, axis=1) - ra - (rb - ra) * t)
        return best
    return f


def block(c, half, r, rot=None):
    c, h = A(c, float), A(half, float) - r

    def f(p):
        q = np.abs(p - c if rot is None else (p - c) @ rot) - h
        return np.linalg.norm(q.clip(0), axis=1) + q.max(1).clip(None, 0) - r
    return f


def blend(k, *fs):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            e = g(p)
            h = (k - np.abs(d - e)).clip(0) / k
            d = np.minimum(d, e) - h * h * k / 4
        return d
    return f


def keep(k, *fs):
    """What all of them share, with an edge rounded by k."""
    return lambda p: -blend(k, *[lambda q, g=g: -g(q) for g in fs])(p)


def cut(k, f, *gs):
    return keep(k, f, *[lambda p, g=g: -g(p) for g in gs])


def grow(f, t):
    return lambda p: f(p) - t


def shell(f, t):
    """A sheet of cloth lying on f, t thick."""
    return lambda p: np.abs(f(p) - t / 2) - t / 2


def moved(f, origin, rot=np.eye(3)):
    return lambda p: f((p - A(origin)) @ rot)


def creased(f, folds):
    """Soft folds: (from, to, width, height); a height below zero is a crease."""
    def g(p):
        d = f(p)
        for a, b, w, h in folds:
            a, b = A(a, float), A(b, float)
            ab = b - a
            t = ((p - a) @ ab / (ab @ ab)).clip(0, 1)
            off = np.linalg.norm(p - a - t[:, None] * ab, axis=1)
            d = d - h * np.exp(-(off / w)**2) * (1 - .55 * (2 * t - 1)**2)
        return d
    return g


def slope(f, p, e=7e-4):
    return unit(np.stack([f(p + e * a) - f(p - e * a) for a in np.eye(3)], 1))


def settle(f, p, times=4):
    for _ in range(times):
        n = slope(f, p)
        p = p - n * f(p)[:, None].clip(-.01, .01)
    return p


def skin(f, low, high, size, tris=None):
    """Surface nets over the box low..high, cells of `size`, thinned to about `tris`."""
    low, high = A(low, float), A(high, float)
    n = np.ceil((high - low) / size).astype(int) + 1
    axes = [low[i] + np.arange(n[i]) * size for i in range(3)]
    p = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    v = np.concatenate([f(q) for q in np.array_split(p, len(p) // 200000 + 1)]).reshape(n)
    v[v == 0] = 1e-9
    m = n - 1
    total, count = np.zeros((*m, 3)), np.zeros(m)
    corner = [A(c) for c in np.ndindex(2, 2, 2)]
    view = {tuple(c): v[c[0]:c[0]+m[0], c[1]:c[1]+m[1], c[2]:c[2]+m[2]] for c in corner}
    for a in corner:
        for ax in range(3):
            if a[ax]:
                continue
            b = a.copy()
            b[ax] = 1
            va, vb = view[tuple(a)], view[tuple(b)]
            hit = (va < 0) != (vb < 0)
            t = np.where(hit, va / np.where(hit, va - vb, 1), 0)
            for k in range(3):
                total[..., k] += np.where(hit, a[k] + (t if k == ax else 0), 0)
            count += hit
    ids = np.full(m, -1)
    live = count > 0
    ids[live] = np.arange(live.sum())
    pos = low + (np.argwhere(live) + total[live] / count[live][:, None]) * size
    faces = []
    for ax in range(3):
        u, w = [(1, 2), (2, 0), (0, 1)][ax]
        s0, s1 = [slice(1, -1)] * 3, [slice(1, -1)] * 3
        s0[ax], s1[ax] = slice(0, -1), slice(1, None)
        at = np.argwhere((v[tuple(s0)] < 0) != (v[tuple(s1)] < 0))
        at[:, u] += 1
        at[:, w] += 1
        du, dw = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[w]
        q = [ids[tuple((at - d).T)] for d in (0 * du, du, du + dw, dw)]
        faces += [np.c_[q[0], q[1], q[2]], np.c_[q[0], q[2], q[3]]]
    faces = np.vstack(faces)
    assert (faces >= 0).all(), "a solid runs out of its box"
    pos = settle(f, pos, 2)
    if tris and len(faces) > tris:
        pos, faces = thin(pos, faces, tris)
        pos = settle(f, pos, 2)
    return pos, slope(f, pos), faces


def thin(pos, faces, target):
    """Takes points out where the form is calm, cheapest first (quadric error)."""
    pts = [tuple(q) for q in pos.tolist()]
    tri = pos[faces]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    area = np.linalg.norm(n, axis=1, keepdims=True)
    n = n / area.clip(1e-12)
    plane = np.c_[n, -(n * tri[:, 0]).sum(1)]
    quad = (plane[:, :, None] * plane[:, None, :]).reshape(-1, 16) * (area + 1e-8)
    q = np.zeros((len(pos), 16))
    for k in range(3):
        np.add.at(q, faces[:, k], quad)
    q = q[:, [0, 1, 2, 3, 5, 6, 7, 10, 11, 15]].tolist()
    face = faces.tolist()
    around = [set() for _ in pts]
    for i, t in enumerate(face):
        for k in t:
            around[k].add(i)
    alive = [True] * len(face)
    stamp = [0] * len(pts)

    def cost(a, b):
        s = [x + y for x, y in zip(q[a], q[b])]
        best = None
        pa, pb = pts[a], pts[b]
        long = sum((i - j)**2 for i, j in zip(pa, pb))
        for c in (pa, pb, tuple((i + j) / 2 for i, j in zip(pa, pb))):
            x, y, z = c
            e = (s[0]*x*x + 2*s[1]*x*y + 2*s[2]*x*z + 2*s[3]*x + s[4]*y*y + 2*s[5]*y*z
                 + 2*s[6]*y + s[7]*z*z + 2*s[8]*z + s[9])
            if best is None or e < best[0]:
                best = (e, c)
        return best[0] + long * 2e-9 + long * long * 3e-6, best[1]

    heap = []

    def push(a, b):
        e, c = cost(a, b)
        heapq.heappush(heap, (e, a, b, stamp[a], stamp[b], c))
    for a, b in {tuple(sorted((t[k], t[(k+1) % 3]))) for t in face for k in range(3)}:
        push(a, b)
    left = len(face)
    while left > target and heap:
        _, a, b, sa, sb, c = heapq.heappop(heap)
        if stamp[a] != sa or stamp[b] != sb:
            continue
        ring_a = {k for i in around[a] for k in face[i]}
        ring_b = {k for i in around[b] for k in face[i]}
        if len(ring_a & ring_b) != 4:
            continue
        shared = around[a] & around[b]
        ok = True
        for i in (around[a] | around[b]) - shared:
            o = [pts[k] for k in face[i]]
            w = [c if k in (a, b) else pts[k] for k in face[i]]
            nn = []
            for t in (o, w):
                u = [t[1][k] - t[0][k] for k in range(3)]
                v = [t[2][k] - t[0][k] for k in range(3)]
                nn.append((u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0]))
            dot = sum(i*j for i, j in zip(*nn))
            if dot <= .25 * (sum(i*i for i in nn[0]) * sum(i*i for i in nn[1]))**.5:
                ok = False
                break
        if not ok:
            continue
        pts[a] = c
        q[a] = [x + y for x, y in zip(q[a], q[b])]
        for i in shared:
            alive[i] = False
            for k in face[i]:
                if k not in (a, b):
                    around[k].discard(i)
        left -= len(shared)
        around[a] = (around[a] | around[b]) - shared
        for i in around[a]:
            face[i] = [a if k == b else k for k in face[i]]
        around[b] = set()
        stamp[a] += 1
        stamp[b] = -1
        for k in {k for i in around[a] for k in face[i]} - {a}:
            push(min(a, k), max(a, k))
    kept = A([t for t, on in zip(face, alive) if on])
    used, back = np.unique(kept, return_inverse=True)
    return A(pts)[used], back.reshape(-1, 3)


# ---------------------------------------------------------------- sheets

def sheet(grid, closed=True, first=None, last=None, out=None):
    """A grid (rows, columns, 3) as a smooth surface. `first`/`last`: the normal of a pole row.
    `out`: a point the surface faces away from; without it, the grid's own turning decides."""
    g = A(grid, float)
    across = np.roll(g, -1, 1) - np.roll(g, 1, 1) if closed else np.gradient(g, axis=1)
    n = np.cross(np.gradient(g, axis=0), across)
    if first is not None:
        n[0] = first
    if last is not None:
        n[-1] = last
    n = unit(n)
    if out is not None and (n * (g - A(out))).sum() < 0:
        n = -n
        if first is not None:
            n[0] = first
        if last is not None:
            n[-1] = last
    rows, cols, _ = g.shape
    if closed:
        return rings(g, n)
    i = (np.arange(rows - 1)[:, None] * cols + np.arange(cols - 1)).ravel()
    return g.reshape(-1, 3), n.reshape(-1, 3), np.vstack((np.c_[i, i+cols, i+1], np.c_[i+1, i+cols, i+cols+1]))


def loop(points, r, depth=None, sides=8, normal=Y):
    """A closed roll: hems, rims, rings. `points` ends where it starts."""
    return sweep(points, r, depth, sides, normal, caps=False)


def lock(points, size, flat=.7, steps=3, sides=8, normal=-Z, root=.7, tip=.05, belly=.35, groove=0.0):
    """A sculpted tuft: plump, bent through `points`, drawn out to a tip, with a combed groove."""
    p = smooth_path(points, steps)
    t = np.linspace(0, 1, len(p))
    w = size * (root + (1 - root) * np.sin(pi * np.minimum(t / (2 * belly), .5))) * (1 - t**2.6) + size * tip
    pos, nor, idx = sweep(p, w, w * flat, sides, normal)
    if groove:
        k = np.arange(len(pos)) % sides
        mid = p[np.arange(len(pos)) // sides]
        pos = mid + (pos - mid) * np.where(k % 2 == 0, 1 + groove, 1 - groove)[:, None]
    return pos, nor, idx


def turn(profile, sides=24, rot=np.eye(3), at=(0, 0, 0)):
    """Turned on a lathe about Y: (radius, height) pairs from the bottom up."""
    prof = A(profile, float)
    a = np.arange(sides) * 2 * pi / sides
    g = np.stack([np.outer(prof[:, 0], np.cos(a)), np.repeat(prof[:, 1:2], sides, 1), np.outer(prof[:, 0], np.sin(a))], -1)
    d = np.gradient(prof, axis=0)
    n = np.stack([np.outer(d[:, 1], np.cos(a)), np.repeat(-d[:, :1], sides, 1), np.outer(d[:, 1], np.sin(a))], -1)
    pos, nor, idx = rings(g, unit(n))
    return pos @ rot.T + A(at), nor @ rot.T, idx


class Face:
    """A patch of surface to draw on: `at(u, v)` gives the points and which way they look."""

    def __init__(self, find):
        self.find = find

    @staticmethod
    def on(solid, origin, rot=np.eye(3), start=.4):
        """Looks at a solid along the local +Z of `rot` from outside: u is local x, v local y."""
        o, ray = A(origin, float), rot @ Z

        def find(u, v):
            p = o + np.outer(u, rot @ X) + np.outer(v, rot @ Y) - ray * start
            gone = np.zeros(len(p))
            for _ in range(70):
                gone += (solid(p + gone[:, None] * ray) * .8).clip(-.02, .05)
            p = p + gone.clip(0, 2 * start)[:, None] * ray
            return p, slope(solid, p, 2.5e-3)
        return Face(find)

    @staticmethod
    def over(sheet_at):
        """Over a parametric surface: sheet_at(u, v) -> points."""
        def find(u, v):
            e = 1e-3
            p = sheet_at(u, v)
            n = np.cross(sheet_at(u + e, v) - sheet_at(u - e, v), sheet_at(u, v + e) - sheet_at(u, v - e))
            return p, unit(n)
        return Face(find)

    def at(self, u, v):
        return self.find(np.atleast_1d(A(u, float)), np.atleast_1d(A(v, float)))

    def inlay(self, outline, lift, edge=.12, rows=(.0, .5, .8), middle=None, sink=.006, bulge=0.0, base=0.0):
        """A pad on the surface inside `outline` (N, 2), its rim rolled down into the surface."""
        o = A(outline, float)
        c = o.mean(0) if middle is None else A(middle, float)
        levels = [(k, lift + bulge * (1 - k * k)) for k in rows]
        levels += [(1 - edge, lift), (1 - edge * .2, lift * .68), (1, -sink)]
        grid = []
        for k, high in levels:
            q = c + (o - c) * k
            p, n = self.at(q[:, 0], q[:, 1])
            grid.append(p + n * (high + base))
        p, n = self.at(c[:1], c[1:])
        return sheet(grid, True, n[0], None, grid[0][0] - n[0] * .5)

    def line(self, path, r, lift=0.0, sides=6, depth=None):
        path = A(path, float)
        p, n = self.at(path[:, 0], path[:, 1])
        return sweep(p + n * lift, r, depth, sides, n)

    def stitches(self, path, r=.0022, gap=.45, long=.016, lift=.0008):
        """A running stitch along `path` (N, 2)."""
        path = A(path, float)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
        count = max(1, round(far[-1] / long))
        out = []
        for i in range(count):
            t = (i + A([gap / 2, .5, 1 - gap / 2])) / count * far[-1]
            q = np.c_[np.interp(t, far, path[:, 0]), np.interp(t, far, path[:, 1])]
            p, n = self.at(q[:, 0], q[:, 1])
            out.append(thread(p, n, r, lift))
        return out

    def dot(self, u, v, w, lift, h=None, sides=8, base=0.0):
        """A small dome: buttons, rivets, freckles, glints."""
        a = np.arange(sides) * 2 * pi / sides
        h = w if h is None else h
        grid = []
        for k, up in ((.62, lift), (1, base - .0015)):
            p, n = self.at(u + np.cos(a) * w * k, v + np.sin(a) * h * k)
            grid.append(p + n * up)
        p, n = self.at(u, v)
        i, j = np.arange(sides), (np.arange(sides) + 1) % sides
        c = np.full(sides, 2 * sides)
        out = unit(grid[1] - p)
        return (np.vstack([grid[0], grid[1], p + n * (lift + w * .16)]), unit(np.vstack([n + out * .45, n * .5 + out, n])),
                np.vstack([np.c_[c, i, j], np.c_[i, i + sides, j], np.c_[j, i + sides, j + sides]]))

    def frame(self, u, v, turn_by=0.0):
        """A place on the surface and a turn whose local +Z looks into it, for `moved` and blocks."""
        p, n = self.at(u, v)
        z = -n[0]
        x = unit(np.cross(Y, z))
        return p[0], np.column_stack([x, np.cross(z, x), z]) @ spin(turn_by)


def outward(face, u, v, away):
    """The same face, turned so that it looks away from the point `away`."""
    p, n = face.at(u, v)
    if n[0] @ (p[0] - A(away)) > 0:
        return face
    return Face(lambda a, b: (face.find(a, b)[0], -face.find(a, b)[1]))


def ring_on(solid, center, rot=np.eye(3), n=33, reach=.45, start=0.0, end=2 * pi):
    """Points where a flat ring round `center` lies on a solid, and the ways out from the middle."""
    a = np.linspace(start, end, n)
    out = np.c_[np.cos(a), np.zeros(n), np.sin(a)] @ rot.T
    p = out * reach + A(center, float)
    for _ in range(60):
        p = p - out * (solid(p) * .8)[:, None]
    return p, out


def thread(p, n, r=.0018, lift=.0008):
    """One stitch: three points on the cloth and the ways out of it there."""
    x = unit(np.cross(n[1], p[2] - p[0])) * r
    m = p[1] + n[1] * lift
    pos = np.stack([p[0] - n[0] * r * .3, m - x, m + x, p[2] - n[2] * r * .3, m + n[1] * r * 1.1])
    nor = unit(np.stack([n[0] - unit(p[1] - p[0]), n[1] * .4 - unit(x), n[1] * .4 + unit(x), n[2] + unit(p[2] - p[1]), n[1]]))
    return pos, nor, A([[0, 1, 4], [1, 3, 4], [3, 2, 4], [2, 0, 4]])


def oval(c, w, h, sides=20, tilt=0.0, power=1.0, top=1.0):
    """An outline; power below 1 is boxier, `top` squeezes the upper half's height."""
    a = np.arange(sides) * 2 * pi / sides
    x = np.sign(np.cos(a)) * np.abs(np.cos(a))**power * w
    y = np.sign(np.sin(a)) * np.abs(np.sin(a))**power * h
    y = np.where(y > 0, y * top, y)
    return np.c_[c[0] + x * cos(tilt) - y * sin(tilt), c[1] + x * sin(tilt) + y * cos(tilt)]


def poly(points, r=.01, steps=3):
    """A closed outline through corner points, each corner rounded by about r."""
    p = A(points, float)
    out = []
    for i in range(len(p)):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        s, e = b + unit(a - b) * r, b + unit(c - b) * r
        for t in np.linspace(0, 1, steps + 1):
            out.append((1 - t)**2 * s + 2 * t * (1 - t) * b + t * t * e)
    return A(out)


def tilted(outline, at, by=0.0, size=1.0):
    return A(at) + A(outline) @ A([[cos(by), sin(by)], [-sin(by), cos(by)]]) * size


def closed(outline):
    return np.vstack([outline, outline[:1]])


# ---------------------------------------------------------------- things people have

def hand(size=1.0, curl=(.5, .55, .6, .7), thumb=.5, spread=.06, side=1, fat=1.0):
    """A right hand hanging from its wrist at the origin: fingers down (-Y), palm to -X, thumb to
    the front (-Z). `side` -1 gives the left. Curl 0 is flat, 1 is a fist."""
    palm = [egg((0, -.037, .001), (.021 * fat, .043, .037)), egg((.002, -.058, 0), (.018 * fat, .026, .038))]
    solids = []
    for i, c in enumerate(curl):
        z = -.0275 + i * .0185
        long = (.046, .052, .048, .038)[i]
        p = A([.002, -.067 + abs(i - 1.3) * .0035, z])
        pts, way = [p], c * .35
        for part in (.42, .34, .24):
            fan = spread * (i - 1.5)
            p = p + long * part * 1.45 * A([-sin(way), -cos(way) * cos(fan), cos(way) * sin(fan)])
            pts.append(p)
            way += c * 1.75
        r = (.0102, .0106, .0103, .0092)[i] * fat
        solids.append(limb(pts, [r * 1.05, r * 1.04, r, r * .9]))
    t = thumb
    base = A([-.006, -.026, -.028])
    knuckle = base + A([-.008 - .012 * t, -.02, -.022 + .010 * t])
    tip = knuckle + A([-.006 - .020 * t, -.024 + .004 * t, -.004 + .014 * t])
    solids.append(limb([base, knuckle, tip], A([.0145, .0125, .0105]) * fat))
    fingers = blend(.0045, *solids)
    whole = blend(.014, blend(.02, *palm, limb([(0, .02, 0), (0, -.02, 0)], [.021 * fat, .022 * fat])), fingers)
    turn_it = A([side, 1, 1])
    return lambda p: whole(p * turn_it / size) * size


def buckle(person, part, color, face_frame, w, h, r=.005, finish="metal"):
    """A rounded frame with its pin, standing on a place found with Face.frame."""
    at, rot = face_frame
    o = closed(poly([(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], min(w, h) * .3, 3))
    person.add(part, color, loop(at + np.c_[o, np.full(len(o), -r * .7)] @ rot.T, r, sides=5, normal=rot @ Z), finish)
    pin = A([(-w/2, 0, -r), (-w * .1, 0, -r * 1.7), (w * .42, 0, -r * 1.4)]) @ rot.T + at
    person.add(part, color, sweep(pin, r * .7, sides=5, normal=rot @ Z), finish)


class Eyes:
    """Big glossy eyes drawn onto a face, and the lids for a blink."""

    def __init__(self, person, face, x, y, w, h, white="#FFF8EC", iris="#5B2F1C", ink="#22140F",
                 look=(0, 0), lash="#2A1712", lashes=2, lid=1.0, tilt=0.0, pupil=.66, line=.0048, smile=.0, big=1.0):
        for s in (-1, 1):
            c = A([s * x, y])
            shape = oval((0, 0), w, h, 24, 0, .94, lid)
            if smile:
                low = shape[:, 1] < 0
                shape[low, 1] *= 1 - smile * (1 - (shape[low, 0] / w)**2)
            shape = tilted(shape, c, s * tilt)
            person.add("eyes", white, face.inlay(shape, .0030, .16, (0, .6), bulge=.0022), "eye")
            g = c + A([-s * w * .13 + look[0], look[1]])
            ih = min(h * .86, w * 1.12) * big
            iw = ih * .84
            person.add("eyes", iris, face.inlay(oval(g, iw, ih, 18, 0, 1, min(1, lid * h * .97 / ih)), .0064, .14, (0, .6), bulge=.0016), "eye")
            person.add("eyes", ink, face.inlay(oval(g + [0, .003 * big], iw * pupil * 1.12, ih * pupil * 1.12, 16, 0, 1, min(1, lid * h * .9 / (ih * pupil * 1.12))), .0092, .16, (0,), bulge=.001), "eye")
            person.add("eyes", "#FFFFFF", face.dot(*(g + [iw * .34, ih * .36]), iw * .25, .0128, ih * .25, 10, .008), "glow")
            person.add("eyes", "#FFFFFF", face.dot(*(g + [-iw * .36, -ih * .40]), iw * .12, .0122, ih * .12, 7, .008), "glow")
            t = np.linspace(-.12, pi + .12, 17)
            rim = np.c_[w * 1.03 * np.cos(t), h * lid * 1.05 * np.sin(t)]
            width = line * (.55 + .75 * np.sin(np.linspace(.35, pi - .35, 17)))
            width *= np.interp(np.cos(t) * s, [-1, 1], [.8, 1.25])
            person.add("eyes", lash, face.line(tilted(rim, c, s * tilt), width, .0032, 6, width * .8), "satin")
            for k in range(lashes):
                a = .12 + k * .36
                root = A([w * 1.02 * cos(a), h * lid * 1.04 * sin(a)])
                tip = root + A([w * .30, h * (.10 + .14 * k)])
                mid = (root + tip) / 2 + A([w * .05, -h * .05])
                p = np.stack([root * [.97, .97], mid, tip]) * [s, 1]
                person.add("eyes", lash, face.line(tilted(p, c, s * tilt), A([line, line * .8, line * .2]), .0036, 5), "satin")
            t = np.linspace(.12, pi - .12, 13)
            shut = np.c_[w * 1.02 * np.cos(t), -h * .42 * np.sin(t) - h * .05]
            width = line * (.5 + .75 * np.sin(np.linspace(.2, pi - .2, 13)))
            person.add("eyes_shut", lash, face.line(tilted(shut, c, s * tilt), width, .0022, 6), "satin")
            for k in range(lashes):
                x0 = w * (.86 - .3 * k)
                y0 = -h * .42 * (1 - (x0 / w / 1.02)**2)**.5 - h * .05
                p = A([(x0, y0), (x0 + w * .12, y0 - h * .1), (x0 + w * .28, y0 - h * .16)]) * [s, 1]
                person.add("eyes_shut", lash, face.line(tilted(p, c, s * tilt), A([line * .9, line * .7, line * .2]), .0024, 5), "satin")


def brow(person, face, color, points, size, part="head", lift=.004):
    """An eyebrow: a combed ridge through points (u, v), thickest a third of the way out."""
    p = smooth_path(np.c_[A(points, float), np.zeros(len(points))], 3)[:, :2]
    t = np.linspace(0, 1, len(p))
    w = size * (.35 + .75 * np.sin(pi * (t * .86 + .12))**.8)
    person.add(part, color, face.line(p, w, lift, 8, w * .55), "satin")


def cloth(grid, t):
    """A cut piece of cloth or leather: an open grid (rows, columns, 3), t thick, edges rolled."""
    g = A(grid, float)
    n = unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))
    ring = np.concatenate([g + n * t / 2, (g - n * t / 2)[:, ::-1]], 1)
    mid = np.concatenate([g, g[:, ::-1]], 1)
    over = unit(g[0] - g[1])[:1] * t * .35, unit(g[-1] - g[-2])[:1] * t * .35
    full = np.concatenate([(mid[:1] + over[0]), ring, (mid[-1:] + over[1])])
    out = np.concatenate([n, -n[:, ::-1]], 1)
    side = unit(g[:, 0] - g[:, 1]) * .8
    out[:, 0] += side
    out[:, -1] += side
    side = unit(g[:, -1] - g[:, -2]) * .8
    c = g.shape[1]
    out[:, c - 1] += side
    out[:, c] += side
    ends = [np.broadcast_to(unit(over[k])[0], ring[0].shape) for k in (0, 1)]
    nor = unit(np.concatenate([ends[0][None], out, ends[1][None]]))
    rows, cols, _ = full.shape
    i = np.arange((rows - 1) * cols)
    j = i // cols * cols + (i + 1) % cols
    return full.reshape(-1, 3), nor.reshape(-1, 3), np.vstack((np.c_[i, i+cols, j], np.c_[j, i+cols, j+cols]))


def ringlet(root, low, size, wide, turns=1.5, start=0.0, way=1, sides=7, steps=14, flat=.85):
    """A fat sausage curl winding down from `root` to `low`."""
    a, b = A(root, float), A(low, float)
    t = np.linspace(0, 1, steps)
    d = unit(b - a)
    u = unit(np.cross(d, Z))
    v = np.cross(d, u)
    ang = start + way * t * turns * 2 * pi
    r = wide * np.interp(t, [0, .2, .8, 1], [.3, 1, .95, .35])
    p = a + np.outer(t, b - a) + np.outer(r * np.cos(ang), u) + np.outer(r * np.sin(ang), v)
    w = size * np.interp(t, [0, .15, .6, .88, .96, 1], [.75, 1, 1, .84, .62, .3])
    return sweep(p, w, w * flat, sides, d)


def snail(at, out, size, way, start, turns=1.45, steps=16, sides=5):
    """One round curl: a fat strand wound in on itself like a snail, its end tucked in the middle."""
    out = unit(A(out, float))
    u = unit(np.cross(out, Y if abs(out[1]) < .9 else X))
    v = np.cross(out, u)
    t = np.linspace(0, 1, steps)
    a = start + way * t * turns * 2 * pi
    r = size * np.interp(t, [0, .5, 1], [.66, .48, .06])
    high = size * np.interp(t, [0, .5, 1], [-.28, .22, .62])
    p = A(at) + np.outer(r * np.cos(a), u) + np.outer(r * np.sin(a), v) + np.outer(high, out)
    w = size * np.interp(t, [0, .12, .5, .9, 1], [.26, .54, .56, .44, .26])
    return sweep(p, w, w * .92, sides, out)


def tube(points, radii, start=0.0, squash=1.0):
    """at(u, v) round a bent tube; u = 0 looks along the reference side."""
    p = smooth_path(A(points, float), 6)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    far /= far[-1]
    d = unit(np.gradient(p, axis=0))
    x = [unit(np.cross(d[0], Y if abs(d[0][1]) < .8 else Z))]
    for way in d[1:]:
        x.append(unit(x[-1] - way * (x[-1] @ way)))
    x = A(x)
    y = np.cross(d, x)

    def at(u, v):
        u, v = np.broadcast_arrays(A(u, float), A(v, float))
        def along(a):
            return np.stack([np.interp(v, far, a[:, i]) for i in range(3)], -1)
        r = np.interp(v, np.linspace(0, 1, len(radii)), radii)[..., None]
        a = (u * -2 * pi + start)[..., None]
        return along(p) + r * (np.cos(a) * along(x) + np.sin(a) * along(y) * squash)
    return at


def boot(person, part, x, side, size=1.0, wide=1.0, tall=.2, leather="#5B3426", sole="#3E271E", welt="#C98A4B",
         lace="#D9A05B", eyelet="#B98B4A", toe_out=.12, shaft=.074, tris=420, lugs=True, laced=True):
    """A stout laced boot standing on the ground at x; returns its solid."""
    rot = yaw(-side * toe_out)
    k = size

    def put(shape):
        return [(q[0] @ rot.T * k + A([x, 0, 0]), q[1] @ rot.T, q[2]) for q in (shape if isinstance(shape, list) else [shape])]
    high = tall / k
    upper = blend(.045, egg((0, .066, -.082), (.079 * wide, .062, .088)), egg((0, .062, .04), (.068 * wide, .062, .07)),
                  limb([(0, .07, .03), (0, high, .034)], [shaft * .97 * wide, shaft * wide]))
    upper = keep(.006, upper, block((0, high / 2 + .012, 0), (.3, high / 2 - .012, .3), .002))
    upper = creased(upper, [((-.07, .10, -.055), (.07, .10, -.055), .012, -.005), ((-.08, .125, .02), (.08, .12, -.02), .012, -.003)])
    person.add(part, leather, put(skin(upper, (-.13, 0, -.21), (.13, high + .03, .15), .0085, tris)), "satin")
    a = np.arange(32) * 2 * pi / 32
    out = np.c_[np.sign(np.cos(a)) * np.abs(np.cos(a))**.8 * .083 * wide, np.sign(np.sin(a)) * np.abs(np.sin(a))**.86 * .137 - .03]
    out[:, 0] *= np.interp(out[:, 1], [-.17, -.09, .02, .11], [1.02, 1.08, .92, .95])
    mid = A([0, -.03])

    def ring(y, grow_by, notch=0.0):
        o = mid + (out - mid) * (1 + grow_by)
        if notch and lugs:
            o = np.where((np.arange(32) % 4 < 2)[:, None], o, mid + (out - mid) * (1 + grow_by - notch))
        return np.c_[o[:, 0], np.full(32, y), o[:, 1]]
    rows = [ring(0, -1), ring(0, -.03, .10), ring(.013, .0, .10), ring(.0135, .02), ring(.026, .02), ring(.031, -.03)]
    person.add(part, sole, put(sheet(rows, True, -Y, Y, (0, .012, -.03))), "satin")
    rim = np.vstack([ring(.033, -.015), ring(.033, -.015)[:1]])
    person.add(part, welt, put(loop(rim, .0052, sides=4)), "satin")
    face = Face.on(upper, (0, .118, -.03), pitch(.72))
    if laced:
        for s in (-1, 1):
            edge = [(s * .033, -.036), (s * .035, .0), (s * .037, .04), (s * .039, .075)]
            person.add(part, sole, put(face.line(A(edge), .0035, 0, 4)), "satin")
        for i in range(4):
            v = -.028 + i * .027
            w = .030 + i * .0015
            for s in (-1, 1):
                person.add(part, eyelet, put(face.dot(s * (w + .008), v, .0065, .003, sides=6)), "metal")
                if i < 3:
                    p = [(s * (w + .008), v), (s * w * .5, v + .009), (-s * w * .5, v + .018), (-s * (w + .008), v + .027)]
                    person.add(part, lace, put(face.line(p, .0043, .0045 + .002 * s, 4)))
        top = -.028 + 3 * .027 + .004
        for s in (-1, 1):
            bow = [(0, top), (s * .018, top + .016), (s * .037, top + .010), (s * .032, top - .008), (s * .012, top - .003), (0, top)]
            person.add(part, lace, put(face.line(smooth_path(np.c_[A(bow), np.zeros(6)], 2)[:, :2], .004, .0065, 4)))
            person.add(part, lace, put(face.line([(0, top), (s * .010, top - .016), (s * .020, top - .034)], .0038, .007, 4)))
        person.add(part, lace, put(face.dot(0, top, .008, .011, sides=6)))
    return lambda p: upper((p - A([x, 0, 0])) @ rot / k) * k


def cuffed(person, part, color, at, way, r, high, thick, finish="cloth", wobble=.0, sides=18, seed=0):
    """A rolled cuff round a limb: `at` its middle, `way` along the limb."""
    rng = np.random.default_rng(seed)
    n = unit(A(way, float))
    x = unit(np.cross(n, Z if abs(n[2]) < .8 else X))
    rot = np.column_stack([x, n, np.cross(x, n)])
    prof = [(r - thick, -high * .42), (r, -high * .5), (r + thick * .8, -high * .38), (r + thick, 0), (r + thick * .8, high * .38), (r, high * .5), (r - thick, high * .42)]
    pos, nor, idx = turn(prof, sides)
    a = np.arctan2(pos[:, 2], pos[:, 0])
    push = wobble * (np.sin(a * 3 + rng.random() * 6) + .6 * np.sin(a * 5 + rng.random() * 6))
    pos = pos + np.c_[np.cos(a) * push, .6 * push, np.sin(a) * push]
    person.add(part, color, (pos @ rot.T + A(at), nor @ rot.T, idx), finish)


# ---------------------------------------------------------------- the person

FINISH = {"cloth": .88, "skin": .62, "satin": .55, "metal": .32, "gloss": .36, "eye": .85, "glow": .4, "glass": .1, "lit": .62}


class Person:
    short = False  # Corners counted in two bytes and normals in one a side, for files that must stay small.

    def __init__(self, name, joints, shade=(.50, .36, .36)):
        self.name, self.joints, self.shade = name, {k: A(v, float) for k, v in joints.items()}, A(shade)
        self.bits = []

    def add(self, part, color, shape, finish="cloth", tint=None):
        """`tint(points, normals)` may return a share of light (N,) or colors (N, 3) of its own."""
        base = A(hex_rgb(color), float) / 255
        for pos, nor, idx in shape if isinstance(shape, list) else [shape]:
            pos, nor, idx = A(pos, float), A(nor, float), A(idx, int)
            tri = pos[idx]
            face = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            some = np.linalg.norm(face, axis=1) > 1e-11
            idx, face = idx[some], face[some]
            flip = (face * nor[idx].sum(1)).sum(1) < 0
            idx[flip] = idx[flip][:, [0, 2, 1]]
            col = np.repeat(base[None], len(pos), 0)
            if tint is not None:
                t = tint(pos, nor)
                col = t if t.ndim == 2 else col * t[:, None]
            self.bits.append([part, finish, pos, nor, idx, col.clip(0, 1)])

    def bake(self, reach=.075, strength=.95, cell=.007):
        """Soft shade where things meet, part by part, since the parts move."""
        rng = np.random.default_rng(4)
        d = unit(rng.normal(size=(26, 3)))
        for group in sorted({b[0].split("__")[0] for b in self.bits}):
            if group.startswith("eyes"):
                continue
            mine = [b for b in self.bits if b[0].split("__")[0] == group]
            spots = []
            for b in mine:
                tri = b[2][b[4]]
                area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
                many = np.ceil(area / (cell * cell) * 2.2).astype(int).clip(1, 400)
                own = np.repeat(np.arange(len(tri)), many)
                r = rng.random((len(own), 2))
                out = r.sum(1) > 1
                r[out] = 1 - r[out]
                t = tri[own]
                spots.append(t[:, 0] + r[:, :1] * (t[:, 1] - t[:, 0]) + r[:, 1:] * (t[:, 2] - t[:, 0]))
            spots = np.concatenate(spots)
            low = spots.min(0) - .12
            size = np.ceil((spots.max(0) + .12 - low) / cell).astype(int)
            full = np.zeros(size, bool)
            full[tuple(((spots - low) / cell).astype(int).T)] = True
            for b in mine:
                pos, nor = b[2], b[3]
                dark = np.zeros(len(pos))
                weight = np.zeros(len(pos))
                for way in d:
                    facing = nor @ way
                    aim = np.where(facing[:, None] < 0, way - 2 * facing[:, None] * nor, way)
                    facing = np.abs(facing)
                    hit = np.zeros(len(pos))
                    for step in np.arange(.013, reach, cell):
                        q = ((pos + nor * .005 + aim * step - low) / cell).astype(int).clip(0, size - 1)
                        hit = np.maximum(hit, full[tuple(q.T)] * (1 - step / reach)**.7)
                    dark += hit * facing
                    weight += facing
                open_sky = 1 - strength * (dark / weight)
                near = np.zeros(len(pos))
                count = np.zeros(len(pos))
                for i, j in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)):
                    np.add.at(near, b[4][:, i], open_sky[b[4][:, j]])
                    np.add.at(count, b[4][:, i], 1)
                open_sky = np.where(count > 0, .5 * open_sky + .5 * near / count.clip(1), open_sky)[:, None]
                open_sky = np.clip(open_sky * 1.12, 0, 1)
                b[5] = b[5] * (self.shade + (1 - self.shade) * open_sky)

    def write(self, bake=True, standing=True):
        if bake:
            self.bake()
        doc = {"asset": {"version": "2.0", "generator": "out-of-spec cast sculpt"}, "scene": 0,
               "scenes": [{"nodes": [0]}], "nodes": [{"name": f"cast_{self.name}", "children": []}],
               "meshes": [], "materials": [], "accessors": [], "bufferViews": []}
        blob, finishes, tris = bytearray(), [], {}

        def view(a, kind, comp, target, **more):
            blob.extend(b"\0" * (-len(blob) % 4))
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
            if comp == 5120:  # Three bytes, and one to fill up.
                doc["bufferViews"][-1]["byteStride"] = 4
            blob.extend(a.tobytes())
            doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp,
                                     "count": a.size if kind == "SCALAR" else len(a), "type": kind, **more})
            return len(doc["accessors"]) - 1

        for part in sorted({b[0] for b in self.bits}):
            at = self.joints.get(part, self.joints.get("head" if part.startswith("eyes") else part.split("__")[0]))
            prims = []
            for finish in sorted({b[1] for b in self.bits if b[0] == part}):
                chunk = [b for b in self.bits if b[0] == part and b[1] == finish]
                base = np.cumsum([0] + [len(b[2]) for b in chunk])
                pos = (np.concatenate([b[2] for b in chunk]) - at).astype("<f4")
                nor = unit(np.concatenate([b[3] for b in chunk])).astype("<f4")
                col = np.concatenate([b[5] for b in chunk])
                col = np.c_[np.round(col * 255), np.full(len(col), 255)].astype("u1")
                idx = np.concatenate([b[4] + k for b, k in zip(chunk, base)]).astype("<u4")
                assert np.isfinite(pos).all() and np.isfinite(nor).all(), part
                if finish not in finishes:
                    finishes.append(finish)
                    look = {"name": finish, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1],
                            "metallicFactor": 0.0, "roughnessFactor": FINISH[finish]}}
                    if finish == "glow":
                        look["emissiveFactor"] = [.5, .5, .5]
                    if finish == "lit":
                        look["emissiveFactor"] = [round(float(x), 3) for x in self.lit]
                    if finish == "glass":
                        look["alphaMode"], look["pbrMetallicRoughness"]["baseColorFactor"][3] = "BLEND", .3
                    doc["materials"].append(look)
                prims.append({"attributes": {
                    "POSITION": view(pos, "VEC3", 5126, 34962, min=pos.min(0).tolist(), max=pos.max(0).tolist()),
                    "NORMAL": view(np.c_[np.round(nor * 127), np.zeros(len(nor))].astype("i1"), "VEC3", 5120, 34962, normalized=True) if self.short else view(nor, "VEC3", 5126, 34962),
                    "COLOR_0": view(col, "VEC4", 5121, 34962, normalized=True)},
                    "indices": view(idx.reshape(-1).astype("<u2"), "SCALAR", 5123, 34963) if self.short and len(pos) < 65535 else view(idx.reshape(-1), "SCALAR", 5125, 34963), "material": finishes.index(finish)})
                tris[part] = tris.get(part, 0) + len(idx)
            doc["meshes"].append({"name": part, "primitives": prims})
            doc["nodes"].append({"name": part, "mesh": len(doc["meshes"]) - 1, "translation": [round(float(v), 6) for v in at]})
            doc["nodes"][0]["children"].append(len(doc["nodes"]) - 1)
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["buffers"] = [{"byteLength": len(blob)}]
        if self.short:  # Byte normals are not in the plain format.
            doc["extensionsUsed"] = ["KHR_mesh_quantization"]
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        path = OUT / f"cast_{self.name}.glb"
        path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A) + text
                         + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
        every = np.concatenate([b[2] for b in self.bits])
        low, high = every.min(0), every.max(0)
        surfaces = sum(len(m["primitives"]) for m in doc["meshes"])
        print(f"{path.name}: {sum(tris.values()):,} triangles, {surfaces} surfaces, {path.stat().st_size:,} bytes, "
              f"x {low[0]:.3f}..{high[0]:.3f}, y {low[1]:.3f}..{high[1]:.3f}, z {low[2]:.3f}..{high[2]:.3f}")
        print("  " + ", ".join(f"{k} {v}" for k, v in tris.items()))
        if "-v" in sys.argv:
            by = {}
            for b in self.bits:
                key = b[0], tuple((b[5].max(0) * 255).astype(int))
                by[key] = by.get(key, 0) + len(b[4])
            for k, v in sorted(by.items(), key=lambda i: -i[1])[:24]:
                print("   ", v, *k)
        assert not standing or abs(low[1]) < .004, "feet at zero"
