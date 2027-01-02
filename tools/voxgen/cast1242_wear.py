"""Slice 1242: the clothes of Mika, Timo and Tuss, cut from the clothes that the game already has.

    py tools/voxgen/cast1242_wear.py            # assets/voxels_cute/hero_<name>_wear.glb for all three

The old body's clothes (`operator_wear.glb`, `operator_poncho.glb`) keep every pocket, stitch and buckle. Each corner
of the cloth is measured from the old body (how far along the bone, which way round it, how far off the skin) and put
at the same place on the new one. A trouser leg becomes a thigh, a shin and a foot, because the new bodies have knees.
Tuss gets a bound hole in each thing that his ears or his tail go through.
Run it again after a change to one of the three bodies. The part names are those of the old clothes, and a leg's
pieces end in `_shin_l`, `_foot_l` and so on.
"""
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cast1242_coat as tailor  # noqa: E402
import numpy as np  # noqa: E402
from cast_sculpt import OUT, egg, loop, skin  # noqa: E402

A = np.array
# Where the old and the new body are alike, in meters over the ground: shoe, knee, hip, shoulder, neck, crown.
OLD_LEG = [A([.144, .46, 0]), A([.144, .30, 0]), A([.144, .12, -.01])]
OLD_LEVELS = [0, .12, .30, .44, .85, .955]
# The old cloth is thick and the new bodies are slim.
THICK = {"mika": .72, "timo": .74, "tuss": .80}
GAP = .005
LEG_GAP = .014  # over a leg, which has cuffs of its own
SLEEVE_GAP = .022
# How far off the skin the cloth goes at most.
MOST = {"body": .085, "coat": .062, "poncho": .12, "leg": .05, "sleeve": .034}
# Where the wader's boot is cut off its leg, over the old ankle.
BOOT_TOP = .165
# Headgear keeps its shape. Size, and where the old middle between the eyes (EYES) comes to.
EYES = A([0, 1.183, .065])
HATS = {
    "mika": ((.83, .88, .88), (0, 1.243, .032)),
    "timo": ((.78, .78, .80), (0, 1.206, .020)),
    "tuss": ((.78, .74, .78), (0, 1.128, .024)),
}
HEADS = ("mechanic_cap_goggles", "sun_brim_hat", "canyon_respirator_hood")
LOWERS = ("mechanic_workpants", "thermal_basalt_greaves", "botanist_waders")
WHOLE = ("torso", "leg_l", "leg_r", "shin_l", "shin_r")
BINDING = "F1DFC0"


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


class Model:
    """Parts of a glb: name -> its joint and its surfaces (material, points, normals, triangles, shapes)."""

    def __init__(self, path):
        raw = path.read_bytes()
        size = struct.unpack("<I", raw[12:16])[0]
        self.doc = json.loads(raw[20:20 + size])
        self.blob = raw[28 + size:]
        self.parts, self.at, self.shapes = {}, {}, {}
        for node in self.doc["nodes"]:
            if "mesh" not in node:
                continue
            mesh, at = self.doc["meshes"][node["mesh"]], A(node.get("translation", [0, 0, 0]))
            self.at[node["name"]] = at
            self.shapes[node["name"]] = mesh.get("extras", {}).get("targetNames", [])
            self.parts[node["name"]] = [(
                self.doc["materials"][p["material"]], self.read(p["attributes"]["POSITION"]) + at,
                unit(self.read(p["attributes"]["NORMAL"]).astype(float)), self.read(p["indices"]).reshape(-1, 3).astype(int),
                [self.read(t["POSITION"]) for t in p.get("targets", [])]) for p in mesh["primitives"]]

    def read(self, i):
        a = self.doc["accessors"][i]
        view = self.doc["bufferViews"][a["bufferView"]]
        kind = np.dtype({5120: "i1", 5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]])
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        step = view.get("byteStride", kind.itemsize * wide)
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        rows = np.ndarray((a["count"], wide), kind, self.blob, start, (step, kind.itemsize))
        return rows.reshape(-1).copy() if wide == 1 else rows.astype(float)

    def cloud(self, names, many=60000):
        """Points spread evenly over the named parts."""
        corners = np.concatenate([p[t] for n in names for _, p, _, t, _ in self.parts[n]])
        area = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
        rng = np.random.default_rng(1242)
        pick = corners[rng.choice(len(corners), many, p=area / area.sum())]
        u, v = rng.random((2, many))
        u, v = np.where(u + v > 1, 1 - u, u), np.where(u + v > 1, 1 - v, v)
        return pick[:, 0] + (pick[:, 1] - pick[:, 0]) * u[:, None] + (pick[:, 2] - pick[:, 0]) * v[:, None]


class Trunk:
    """How far the body reaches from its middle, at each height and each way round. Heights run over `levels`."""
    ROUND, TALL = 48, 60

    def __init__(self, points, levels, hip):
        self.levels = A(levels, float)
        self.rows = np.linspace(0, len(levels) - 1, self.TALL)
        tall = np.interp(self.rows, range(len(levels)), self.levels)
        ways = np.arange(self.ROUND) * 2 * np.pi / self.ROUND
        reach = np.zeros((self.TALL, self.ROUND))
        self.mid = np.zeros(self.TALL)
        for i, y in enumerate(tall):
            near = points[np.abs(points[:, 1] - y) < .022][:, [0, 2]]
            if len(near) < 20:
                reach[i], self.mid[i] = reach[i - 1], self.mid[i - 1]
                continue
            self.mid[i] = near[:, 1].min() * .5 + near[:, 1].max() * .5
            near = near - [0, self.mid[i]]
            # The hull, as far as its flat sides let a line from the middle go.
            out = A([np.cos(ways), np.sin(ways)])
            far = np.quantile(near @ out, .995, axis=0)
            turned = np.cos(ways[:, None] - ways[None])
            reach[i] = np.min(np.where(turned > .2, far[None] / np.maximum(turned, .2), 9), axis=1)
        # A coat falls straight from the hips. It doesn't cling to the knees.
        at_hip = reach[np.argmin(np.abs(tall - hip))]
        self.mid[tall < hip] = self.mid[np.argmin(np.abs(tall - hip))]
        reach[tall < hip] = np.maximum(reach[tall < hip], at_hip * .97)
        for _ in range(3):
            pad = np.vstack([reach[:1], reach, reach[-1:]])
            reach = (pad[:-2] + 2 * reach + pad[2:]) / 4
            reach = (np.roll(reach, 1, 1) + 2 * reach + np.roll(reach, -1, 1)) / 4
            pad = np.r_[self.mid[0], self.mid, self.mid[-1]]
            self.mid = (pad[:-2] + 2 * self.mid + pad[2:]) / 4
        self.reach = reach

    def level(self, y):
        row = np.interp(y, self.levels, range(len(self.levels)))
        over, under = np.maximum(y - self.levels[-1], 0), np.minimum(y - self.levels[0], 0)
        return row, over + under

    def look(self, row, way):
        """The reach at a row and a way round, between the samples."""
        r = np.clip(row / self.rows[-1] * (self.TALL - 1), 0, self.TALL - 1.001)
        w = (way / (2 * np.pi) % 1) * self.ROUND
        i, j = r.astype(int), w.astype(int) % self.ROUND
        a, b = r - i, w - w.astype(int)
        k = (j + 1) % self.ROUND
        return ((self.reach[i, j] * (1 - b) + self.reach[i, k] * b) * (1 - a)
                + (self.reach[i + 1, j] * (1 - b) + self.reach[i + 1, k] * b) * a)

    def middle(self, row):
        return np.interp(row, self.rows, self.mid)


def off_skin(r, old, new, thick, most, p, gap=GAP):
    """A new distance from the middle. Cloth that stood far off comes in nearer than cloth that lay close, with
    `most` as the measure, and what is raised on it (a pocket, a strap, a buckle) keeps its height over the cloth."""
    off = r - old
    some = np.arange(0, len(p), max(1, len(p) // 900))
    far = (p ** 2).sum(1)[:, None] - 2 * p @ p[some].T + (p[some] ** 2).sum(1)
    by = np.exp(-far / .035 ** 2) + 1e-12
    base = by @ off[some] / by.sum(1)
    flat = np.maximum(base, 0)
    out = most * np.log1p(flat * thick / most) + np.minimum(base, 0) + (off - base)
    return np.where(off > 0, new + gap + np.maximum(out, 0), (new + gap) * r / old)


def on_trunk(old, new, thick, most):
    def to(p):
        row, rest = old.level(p[:, 1])
        x, z = p[:, 0], p[:, 2] - old.middle(row)
        way = np.arctan2(z, x)
        r = off_skin(np.hypot(x, z), old.look(row, way), new.look(row, way), thick, most, p)
        y = np.interp(row, range(len(new.levels)), new.levels) + rest
        return np.c_[r * np.cos(way), y, r * np.sin(way) + new.middle(row)]
    return to


class Bone:
    """A limb from one joint to the next, with its reach each way round."""
    ROUND, TALL = 24, 14

    def __init__(self, a, b, points):
        self.a, self.long = A(a, float), np.linalg.norm(A(b) - a)
        down = unit(A(b, float) - a)
        side = unit(np.cross(down, [0, 0, 1]))
        self.axes = A([side, -down, np.cross(side, -down)])
        q = (points - self.a) @ self.axes.T
        t, way, r = -q[:, 1] / self.long, np.arctan2(q[:, 2], q[:, 0]), np.hypot(q[:, 0], q[:, 2])
        keep = (t > -.15) & (t < 1.15)
        i = np.clip((t[keep] * self.TALL).astype(int), 0, self.TALL - 1)
        j = (way[keep] / (2 * np.pi) % 1 * self.ROUND).astype(int) % self.ROUND
        self.reach = np.zeros((self.TALL, self.ROUND))
        np.maximum.at(self.reach, (i, j), r[keep])
        for row in self.reach:
            row[row == 0] = np.median(row[row > 0]) if (row > 0).any() else 0
        for k in range(1, self.TALL):
            if not self.reach[k].any():
                self.reach[k] = self.reach[k - 1]
        for _ in range(2):
            pad = np.vstack([self.reach[:1], self.reach, self.reach[-1:]])
            self.reach = np.maximum(self.reach, (pad[:-2] + 2 * self.reach + pad[2:]) / 4)
            self.reach = (np.roll(self.reach, 1, 1) + 2 * self.reach + np.roll(self.reach, -1, 1)) / 4

    def measure(self, p):
        q = (p - self.a) @ self.axes.T
        return -q[:, 1] / self.long, np.arctan2(q[:, 2], q[:, 0]), np.hypot(q[:, 0], q[:, 2])

    def look(self, t, way):
        r = np.clip(t * self.TALL - .5, 0, self.TALL - 1.001)
        w = (way / (2 * np.pi) % 1) * self.ROUND - .5
        i, j = r.astype(int), np.floor(w).astype(int)
        a, b = r - i, w - j
        j, k = j % self.ROUND, (j + 1) % self.ROUND
        return ((self.reach[i, j] * (1 - b) + self.reach[i, k] * b) * (1 - a)
                + (self.reach[i + 1, j] * (1 - b) + self.reach[i + 1, k] * b) * a)

    def place(self, t, way, r):
        return self.a + np.c_[r * np.cos(way), -t * self.long, r * np.sin(way)] @ self.axes


def on_bone(old, new, thick, most, tucked=False, gap=GAP, elbow=None):
    """`tucked`: what lies over the joint goes in under the piece before it.
    `elbow`: the end of the bone (0 or 1) where the cloth closes round the joint, so that no edge stands out of a bent arm."""
    def to(p):
        t, way, r = old.measure(p)
        out = off_skin(r, old.look(t, way), new.look(t, way), thick, most, p, gap)
        if elbow is not None:
            over = np.maximum((t - elbow) * (1 if elbow else -1), 0) * new.long
            ball = np.maximum(out, .03)
            near = .8 * ball * (1 - np.exp(-over / (.8 * ball)))
            out = out * np.sqrt(1 - (near / ball) ** 2)
            t = np.where(over > 0, elbow + (1 if elbow else -1) * near / new.long, t)
        return new.place(t, way, out * (1 - .09 * np.clip((.12 - t) / .12, 0, 1)) if tucked else out)
    return to


def through(to, p, n):
    """Points and normals after `to`, which bends space."""
    side = unit(np.cross(n, np.where(np.abs(n[:, 1:2]) < .8, [[0, 1, 0]], [[1, 0, 0]])))
    other = np.cross(n, side)
    e = 2e-3
    a, b = to(p + side * e) - to(p - side * e), to(p + other * e) - to(p - other * e)
    return to(p), unit(np.cross(a, b))


def only(piece, height, over):
    """The part of `piece` over (or under) a height, cut straight."""
    sign, out = 1 if over else -1, []
    for look, p, n, t, shapes in piece:
        off = (p[:, 1] - height) * sign
        points, normals, triangles, new = [p], [n], [t[(off[t] >= 0).all(1)]], len(p)
        for tri in t[(off[t] >= 0).any(1) & (off[t] < 0).any(1)]:
            tri = np.roll(tri, -next(i for i in range(3) if (off[tri[i]] >= 0) != (off[tri[i - 1]] >= 0) and (off[tri[i]] >= 0) != (off[tri[(i + 1) % 3]] >= 0)))
            lone, b, c = tri
            at = [off[lone] / (off[lone] - off[k]) for k in (b, c)]
            points.append(A([p[lone] + (p[k] - p[lone]) * u for k, u in zip((b, c), at)]))
            normals.append(A([n[lone] + (n[k] - n[lone]) * u for k, u in zip((b, c), at)]))
            triangles.append([[lone, new, new + 1]] if off[lone] >= 0 else [[new, b, c], [new, c, new + 1]])
            new += 2
        t = np.concatenate(triangles)
        if len(t):
            used, t = np.unique(t, return_inverse=True)
            out.append((look, np.concatenate(points)[used], unit(np.concatenate(normals)[used]), t.reshape(-1, 3), []))
    return out


def pads(piece, height):
    """Takes apart what goes over the knee and is no trouser leg, such as a knee pad or a strap. Returns it and the rest."""
    wide = np.ptp(np.concatenate([s[1] for s in piece]), 0)
    out = ([], [])
    for look, p, n, t, _ in piece:
        _, same = np.unique(np.round(p, 5), axis=0, return_inverse=True)
        same = same.ravel()
        shell, before = np.arange(same.max() + 1), None
        while before is None or (shell != before).any():
            before = shell.copy()
            low = shell[same[t]].min(1)
            for corner in range(3):
                np.minimum.at(shell, same[t[:, corner]], low)
            shell = shell[shell]
        shell = shell[same]
        pad = np.zeros(len(p), bool)
        for i in np.unique(shell):
            on = shell == i
            long = np.ptp(p[on], 0)
            pad |= on & bool(p[on, 1].min() < height < p[on, 1].max() and (long[1] < .2 or min(long[0] / wide[0], long[2] / wide[2]) < .6))
        for into, those in zip(out, (pad, ~pad)):
            if those.any():
                into.append((look, p[those], n[those], (np.cumsum(those) - 1)[t[those[t[:, 0]]]], []))
    return out


def moved(piece, to):
    out = []
    for look, p, n, t, shapes in piece:
        q, m = through(to, p, n)
        out.append((look, q, m, t, [to(p + s) - q for s in shapes]))
    return out


def even_hem(piece, powers):
    """Brings the lower edge of a poncho to one curve, the same left and right. The cloth over it gives way."""
    cloud = np.concatenate([p for _, p, *_ in piece])
    wide = np.abs(cloud[:, 0]).max()
    xs = np.linspace(-.9, .9, 25) * wide
    low = A([cloud[np.abs(cloud[:, 0] - x) < wide / 20][:, 1].min() for x in xs])
    low = (low + low[::-1]) / 2, low
    fit = np.linalg.lstsq(np.stack([(xs / wide) ** k for k in powers], 1), low[0], rcond=None)[0]
    off = sum(c * (xs / wide) ** k for c, k in zip(fit, powers)) - low[1]
    for _ in range(2):
        off = np.convolve(np.pad(off, 1, mode="edge"), [.25, .5, .25], "valid")
    top = cloud[:, 1].max()

    def to(p):
        x = np.interp(p[:, 0], xs, off)
        edge = np.interp(p[:, 0], xs, low[1])
        t = np.clip((top - .12 - p[:, 1]) / (top - .12 - edge), 0, 1)
        return p + np.c_[0 * x, x * t * t * (3 - 2 * t), 0 * x]
    return moved(piece, to)


def hits(piece, start, way):
    """How far along `way` each line from `start` last meets the piece, or nan."""
    tri = np.concatenate([p[t] for _, p, _, t, _ in piece])
    far = np.full(len(start), np.nan)
    a, e, f = tri[:, 0], tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    for i, (s, w) in enumerate(zip(start, np.broadcast_to(way, start.shape))):
        h = np.cross(w, f)
        d = np.einsum("ij,ij->i", e, h)
        ok = np.abs(d) > 1e-10
        k = 1 / np.where(ok, d, 1)
        g = s - a
        u = np.einsum("ij,ij->i", g, h) * k
        q = np.cross(g, e)
        v, l = q @ w * k, np.einsum("ij,ij->i", f, q) * k
        ok &= (u > -1e-6) & (v > -1e-6) & (u + v < 1 + 1e-6) & (l > 0)
        if ok.any():
            far[i] = l[ok].max()
    return far


def outward(p, n, t):
    """Turns each triangle so that its front is on the side of its normals. The sculpt tools leave that to the writer."""
    t = A(t).reshape(-1, 3)
    face = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    back = np.einsum("ij,ij->i", face, n[t].sum(1)) < 0
    return p, n, np.where(back[:, None], t[:, ::-1], t)


def bound_hole(piece, root, way, limb, r=.012):
    """A rolled edge on `piece` where a limb comes out of it: `limb` is the points of the ear or the tail."""
    way = unit(A(way, float))
    out = hits(piece, A([root]), way)[0]
    if np.isnan(out):
        return piece
    side = unit(np.cross(way, [1, 0, 0]))
    other = np.cross(way, side)
    q = limb - root
    near = q[np.abs(q @ way - out) < .025]
    if len(near) < 8:
        return piece
    at = A([near @ side, near @ other])
    mid = at.min(1) * .5 + at.max(1) * .5
    wide = (at.max(1) - at.min(1)) * .5 + r * .7
    turn = np.linspace(0, 2 * np.pi, 21)
    ring = root + np.outer(mid[0] + wide[0] * np.cos(turn), side) + np.outer(mid[1] + wide[1] * np.sin(turn), other)
    far = hits(piece, ring - way * .05, way) - .05
    far = np.where(np.isnan(far), np.nanmin(far) if (~np.isnan(far)).any() else out, far)
    far = np.clip(far, out - .05, out + .05)
    for _ in range(3):
        far[:-1] = (np.roll(far[:-1], 1) + 2 * far[:-1] + np.roll(far[:-1], -1)) / 4
        far[-1] = far[0]
    p, n, t = outward(*loop(ring + far[:, None] * way, r, None, 7, way)[:3])
    return piece + [(paint(BINDING), p, n, t, [p * 0] * len(piece[0][4]))]


def bound_ear(piece, ear, r):
    """A rolled edge on a hat, along the line where the ear comes out of it."""
    middle = np.concatenate([s[1] for s in piece]).mean(0)
    edges = np.concatenate([p[t[:, k]] for p, t in ((s[1], s[3]) for s in ear) for k in ((0, 1), (1, 2), (2, 0))])
    ends = edges.reshape(-1, 3)
    off = np.linalg.norm(ends - middle, axis=1)
    out = (off - hits(piece, np.broadcast_to(middle, ends.shape), unit(ends - middle))).reshape(-1, 2)
    cross = out[:, 0] * out[:, 1] < 0
    if cross.sum() < 8:
        return piece
    share = (out[cross, 0] / (out[cross, 0] - out[cross, 1]))[:, None]
    met = edges[cross, 0] + (edges[cross, 1] - edges[cross, 0]) * share
    center = met.min(0) * .5 + met.max(0) * .5
    way = unit(A([center - middle]))[0]
    side = unit(np.cross(way, [1, 0, 0]))
    other = np.cross(way, side)
    flat = met - center
    turns, wide = np.arctan2(flat @ other, flat @ side), np.hypot(flat @ side, flat @ other)
    turn = np.linspace(-np.pi, np.pi, 25)
    size = A([wide[np.cos(turns - k) > np.cos(.3)].max(initial=0) for k in turn[:-1]])
    size[size == 0] = np.median(size[size > 0])
    for _ in range(2):
        size = (np.roll(size, 1) + 2 * size + np.roll(size, -1)) / 4
    size = np.r_[size, size[0]] + r * .4
    ring = center + np.outer(np.cos(turn) * size, side) + np.outer(np.sin(turn) * size, other)
    lines = unit(ring - middle)
    far = hits(piece, np.broadcast_to(middle, ring.shape), lines)
    far = np.where(np.isnan(far), np.nanmedian(far), far)
    for _ in range(2):
        far[:-1] = (np.roll(far[:-1], 1) + 2 * far[:-1] + np.roll(far[:-1], -1)) / 4
        far[-1] = far[0]
    return piece + [(paint(BINDING), *outward(*loop(middle + lines * far[:, None], r, None, 7, way)[:3]), [])]


def paint(color):
    rgb = A([int(color[i:i + 2], 16) for i in (0, 2, 4)]) / 255
    line = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055)**2.4)
    return {"name": color, "pbrMetallicRoughness": {"baseColorFactor": [*map(float, line), 1.0],
            "metallicFactor": 0.0, "roughnessFactor": .86}}


def ball(piece, bone, size, lining=False):
    """Cloth over a knee or an elbow, so that a bent limb shows no gap between its two pieces.
    `lining`: cloth all along the bone, under a piece that has splits."""
    area = {}
    for look, p, _, t, _ in piece:
        area[look["name"]] = area.get(look["name"], 0) + np.linalg.norm(
            np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1).sum()
    main = max(area, key=area.get)
    look = next(s[0] for s in piece if s[0]["name"] == main)
    size += float(np.percentile(bone.reach if lining else bone.reach[0], 85))
    at = bone.place(A([0.0]), A([0.0]), A([0.0]))[0]
    sizes = A([size, size, size])
    if lining:
        at, sizes = bone.place(A([.5]), A([0.0]), A([0.0]))[0], A([size, bone.long * .8, size])
    got = skin(egg(at, tuple(sizes)), at - sizes * 1.2, at + sizes * 1.2, size / 7, 260)
    return piece + [(look, *outward(*got[:3]), [])]


def write(name, parts):
    """`parts`: name -> (joint, surfaces, shape names)."""
    doc = {"asset": {"version": "2.0", "generator": "out-of-spec cast wear"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": [{"name": f"hero_{name}_wear", "children": []}], "meshes": [], "materials": [], "accessors": [],
           "bufferViews": [], "extensionsUsed": ["KHR_mesh_quantization"]}
    blob, looks, total = bytearray(), {}, 0

    def view(a, kind, comp, target, **more):
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        if comp == 5120:
            doc["bufferViews"][-1]["byteStride"] = 4
        blob.extend(a.tobytes())
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp,
                                 "count": a.size if kind == "SCALAR" else len(a), "type": kind, **more})
        return len(doc["accessors"]) - 1

    def points(a):
        a = a.astype("<f4")
        return view(a, "VEC3", 5126, 34962, min=a.min(0).tolist(), max=a.max(0).tolist())

    for part, (at, piece, shapes) in sorted(parts.items()):
        prims, merged = [], {}
        for look, *rest in piece:
            looks.setdefault(look["name"], (len(looks), look))
            merged.setdefault(look["name"], []).append(rest)
        for color, chunks in merged.items():
            base = np.cumsum([0] + [len(c[0]) for c in chunks])
            p, n = np.concatenate([c[0] for c in chunks]) - at, unit(np.concatenate([c[1] for c in chunks]))
            t = np.concatenate([c[2] + k for c, k in zip(chunks, base)])
            assert np.isfinite(p).all() and np.isfinite(n).all() and len(p) < 65535, part
            total += len(t)
            prims.append({"attributes": {"POSITION": points(p), "NORMAL": view(
                np.c_[np.round(n * 127), np.zeros(len(n))].astype("i1"), "VEC3", 5120, 34962, normalized=True)},
                "indices": view(t.reshape(-1).astype("<u2"), "SCALAR", 5123, 34963), "material": looks[color][0]})
            if len(chunks[0]) > 4:  # which bones it follows
                prims[-1]["attributes"].update(JOINTS_0=view(np.concatenate([c[4][0] for c in chunks]).astype("u1"), "VEC4", 5121, 34962),
                                               WEIGHTS_0=view(np.concatenate([c[4][1] for c in chunks]).astype("<f4"), "VEC4", 5126, 34962))
            if shapes:
                prims[-1]["targets"] = [{"POSITION": points(np.concatenate([c[3][k] for c in chunks]))} for k in range(len(shapes))]
        doc["meshes"].append({"name": part, "primitives": prims})
        if shapes:
            doc["meshes"][-1].update(extras={"targetNames": shapes}, weights=[0] * len(shapes))
        doc["nodes"].append({"name": part, "mesh": len(doc["meshes"]) - 1, "translation": [round(float(v), 6) for v in at]})
        doc["nodes"][0]["children"].append(len(doc["nodes"]) - 1)
    doc["materials"] = [look for _, look in looks.values()]
    blob.extend(b"\0" * (-len(blob) % 4))
    doc["buffers"] = [{"byteLength": len(blob)}]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path = OUT / f"hero_{name}_wear.glb"
    path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A) + text
                     + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    print(f"{path.name}: {len(parts)} parts, {total:,} triangles, {path.stat().st_size:,} bytes")


def coats(hero, cloud, hip, tail):
    """The white lab coat, and the one in a color."""
    at, done = hero.at, {}
    trunk = Trunk(cloud, [*np.linspace(0, hip, 4), at["arm_r"][1], at["arm_r"][1] + .075], hip)

    def cloth(pieces, plain):
        return [({**paint("FFFFFF" if plain else color), "name": "FFFFFF" if plain else color}, *rest, []) for color, *rest in pieces]

    for plain in (False, True):
        more = tailor.DYED_GAP if plain else 0
        cut = tailor.Coat(trunk, at, more, None if tail is None else at["torso__loose_Tail"])
        left, right, back = cut.panels()
        whole = {"left_panel": left, "right_panel": right, "back_panel": back} if plain else {
            "calibration_lab_coat": left + right + back + cut.mended()}
        for part, piece in whole.items():
            piece = cloth(piece, plain)
            if tail is not None:
                piece = bound_hole(piece, at["torso__loose_Tail"] - [0, 0, .12], (0, .12, 1), tail)
            done[part] = (at["torso"], [(*s, cut.weights(s[1])) for s in piece], [])
        for side in ("_l", "_r"):
            bones = [Bone(at[a + side], at[b + side], hero.cloud([a + side])) for a, b in (("arm", "fore"), ("fore", "hand"))]
            upper, lower, cuff = tailor.sleeve(*bones, more)
            head = "" if plain else "calibration_lab_coat_"
            done[head + "sleeve" + side] = (at["arm" + side], cloth([(tailor.CLOTH, *upper)], plain), [])
            done[head + "cuff" + side] = (at["fore" + side], cloth([(tailor.CLOTH, *lower), (tailor.TRIM, *cuff)], plain), [])
    return done


def dress(name):
    body, hero = Model(OUT / "remote_operator.glb"), Model(OUT / f"hero_{name}.glb")
    wear, poncho = Model(OUT / "operator_wear.glb"), Model(OUT / "operator_poncho.glb")
    at, thick, done = hero.at, THICK[name], {}
    levels = [0, at["foot_r"][1], at["shin_r"][1], at["torso"][1] + .005, at["arm_r"][1], at["head"][1] + .01]
    old_cloud, new_cloud = body.cloud(["torso_suit", "leg_l_suit", "leg_r_suit", "boot_l", "boot_r"]), hero.cloud(WHOLE)
    drape = on_trunk(Trunk(old_cloud, OLD_LEVELS, .44), Trunk(new_cloud, levels, levels[3]), thick, MOST["body"])
    wide = on_trunk(Trunk(old_cloud, OLD_LEVELS, .44), Trunk(new_cloud, levels, levels[3]), thick, MOST["poncho"])
    tail = np.concatenate([s[1] for s in hero.parts["torso__loose_Tail"]]) if name == "tuss" else None

    def on_body(part, piece):
        piece = moved(piece, wide if "poncho" in part else drape)
        if "poncho" in part:
            piece = even_hem(piece, (0, 2, 4) if "lap" in part else (0, 2))
        # The poncho ends above the tail, so it needs no hole.
        return piece if tail is None or "poncho" in part else bound_hole(piece, at["torso__loose_Tail"] - [0, 0, .12], (0, .12, 1), tail)

    size, eyes = map(A, HATS[name])
    for part, piece in {**wear.parts, **poncho.parts}.items():
        old_at = {**wear.at, **poncho.at}[part]
        shapes = {**wear.shapes, **poncho.shapes}[part]
        side = part[-2:]
        s = -1 if side == "_l" else 1
        if part.endswith("_roll"):
            continue  # It lies on the pack, which is the same one.
        if part.startswith("calibration_lab_coat") or "panel" in part or part[:-2] in ("sleeve", "cuff"):
            continue  # The coat is cut new.
        if part in HEADS:
            piece = moved(piece, lambda p: (p - EYES) * size + eyes)
            if name == "tuss":
                for ear in ("EarLeft", "EarRight"):
                    ear = f"head__loose_{ear}"
                    piece = bound_ear(piece, hero.parts[ear], .013)
            done[part] = (at["head"], piece, [])
        elif part[:-2] in LOWERS:
            hip, knee, ankle = (A(p) * [s, 1, 1] for p in OLD_LEG)
            new = [at[n + side] for n in ("leg", "shin", "foot")]
            old_points, new_points = body.cloud(["leg%s_suit" % side, "boot" + side]), hero.cloud(["leg" + side, "shin" + side])
            bones = [(Bone(a, b, old_points), Bone(c, d, new_points)) for a, b, c, d in
                     ((hip, knee, *new[:2]), (knee, ankle, *new[1:]))]
            has_boot = part.startswith("botanist_waders")
            on_shin = on_bone(*bones[1], thick, MOST["leg"], True, LEG_GAP)
            pad, piece = pads(piece, knee[1])
            thigh = moved(only(piece, knee[1] - .012, True), on_bone(*bones[0], thick, MOST["leg"], False, LEG_GAP))
            shin = only(piece, knee[1] + .024, False)
            if name == "tuss":  # his own trousers are put away: they are wider than these
                thigh = ball(thigh, bones[0][1], .012 if has_boot else -.004, True)
            done[part] = (new[0], thigh, [])
            done[part[:-2] + "_shin" + side] = (new[1], ball(moved(only(shin, BOOT_TOP - .006, True) if has_boot else shin, on_shin), bones[1][1], LEG_GAP + (.024 if has_boot else .006)) + moved(pad, on_bone(*bones[1], thick, MOST["leg"], False, LEG_GAP)), [])
            if has_boot:
                foot = only(piece, BOOT_TOP, False)
                old_box = np.concatenate([x[1] for x in foot])
                new_box = np.concatenate([x[1] for x in hero.parts["foot" + side]])
                low, high = old_box.min(0), old_box.max(0)
                to_low, to_high = new_box.min(0) - [.008, 0, .010], new_box.max(0) + [.008, 0, .008]
                to_high[1] = on_shin(A([[hip[0], BOOT_TOP, 0]]))[0, 1]

                def on_foot(p):
                    up = np.clip((p[:, 1:2] - .09) / (BOOT_TOP - .09), 0, 1)
                    up = up * up * (3 - 2 * up)
                    return (to_low + (p - low) / (high - low) * (to_high - to_low)) * (1 - up) + on_shin(p) * up
                done[part[:-2] + "_foot" + side] = (new[2], moved(foot, on_foot), [])
        elif "sleeve" in part or "cuff" in part or part in ("poncho_l", "poncho_r"):
            upper = "cuff" not in part
            a, b = ("arm%s_suit", "forearm%s_suit") if upper else ("forearm%s_suit", None)
            start = body.at[a % side]
            end = body.at[b % side] if upper else A([s * .365, .44, 0])
            names = ("arm", "fore") if upper else ("fore", "hand")
            bones = (Bone(start, end, body.cloud([a % side])), Bone(at[names[0] + side], at[names[1] + side], hero.cloud([names[0] + side])))
            loose = "poncho" in part
            to = on_bone(*bones, thick, MOST["poncho" if loose else "sleeve"], False, GAP if loose else SLEEVE_GAP,
                         None if loose else 1 if upper else 0)
            piece = moved(piece, to)
            done[part] = (at[names[0] + side], piece if upper else ball(piece, bones[1], .012), shapes)
        else:
            done[part] = (at["torso"], on_body(part, piece), shapes)
    done.update(coats(hero, new_cloud, levels[3], tail))
    write(name, done)


if __name__ == "__main__":
    for who in sys.argv[1:] or HATS:
        dress(who)
