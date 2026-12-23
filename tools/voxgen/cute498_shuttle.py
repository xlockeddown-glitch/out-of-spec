"""The shuttle, second pass: panels with real grooves, painted shade and wear, a deep warm hold.
Run with python tools/voxgen/cute498_shuttle.py. The same files come out every run.

Metres, Y up, the nose at +X, the door on +Z; the origin is the middle of the pad on the ground.
Every surface is one of a few finishes and takes its color from its corners (COLOR_0, in sRGB:
`ShuttleModel.cute` tells the materials so). Parts named emit_* have one plain color a surface,
because the game lights those by their material color.
"""
from __future__ import annotations

import json
import struct
from math import ceil, cos, pi, sin, tau
from pathlib import Path

import numpy as np

import cute413_shuttle as first
from cute413_shuttle import Hopper, X, Y, Z, outline, unit
from cute_fill_plants import _strips, _turned
from cute_mesh_glb import rotation_to
from voxlib import _srgb_to_linear, hex_rgb

A = np.array
OUT = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
H, D, C, L, G = "hull", "door", "cabin", "level", "legs"

CREAM, SHELL, OLIVE, MOSS = "#F3DDB6", "#EBD0A3", "#74884A", "#586B3A"
CORAL, GOLD, AMBER, TEAL, MINT = "#E4603A", "#F6AE2D", "#E79A3C", "#3FE0C8", "#7DF5DC"
STEEL, IRON, RUBBER, GUTTER = "#B9BDBB", "#77736F", "#39323A", "#4B3A31"
LEAF, PALE, CLOTH, BATTEN = "#558C34", "#8CC63F", "#F4E4C0", "#E0A544"
LEATHER, STRAP, TREAD, TAN, PLANK = "#7A4027", "#95543A", "#7B6557", "#DDBD8C", "#D9933F"
DUST, WARM = "#C9A27C", "#FFD98A"

FINISH = {"paint": (.66, 0.0), "metal": (.34, .55), "glass": (.13, 0.0)}
METAL = {STEEL, IRON}


def rgb(color):
    return A(hex_rgb(color), float) / 255


def mix(a, b, t):
    t = np.asarray(t, float)
    return a + (b - a) * (t[..., None] if t.ndim else t)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def mottle(p, size=1.0, seed=0.0):
    """Soft unevenness, about -1 to 1, the same every run."""
    q = np.asarray(p, float) / size + seed
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    return (np.sin(3.1 * x + 1.7 * np.sin(2.3 * y + .7) + 1.1 * z) + np.sin(2.7 * y + 1.9 * np.sin(2.9 * z + 1.3))
            + np.sin(3.7 * z + 1.3 * np.sin(3.3 * x + 2.1)) + .6 * np.sin(7.1 * x + 5.3 * y + 6.7 * z)) / 3.6


# --- The form of the hull ----------------------------------------------------------------------
# A tubby pill: a barrel between two egg ends, so any rough point finds the surface along the ray
# from the barrel's axis. Afterwards the nose dips and the tail lifts a little (`warp`).

FORE, AFT, LONG_F, LONG_A = 1.2, -1.5, 4.13, 3.42
MID, HALF, UP, DOWN = 2.1, 2.36, 2.18, 1.50
BOX, EGG = 2.45, 2.12


def swell(p):
    x, y, z = p[..., 0], p[..., 1] - MID, p[..., 2]
    u = np.where(x > FORE, (x - FORE) / LONG_F, np.where(x < AFT, (AFT - x) / LONG_A, 0))
    v = np.where(y > 0, y / UP, -y / DOWN)
    r = (np.abs(v) ** BOX + np.abs(z / HALF) ** BOX) ** (1 / BOX)
    return (u ** EGG + r ** EGG) ** (1 / EGG)


def sag(x):
    return .12 * smooth((x - 1.9) / 3.5) ** 1.2 - .16 * smooth((-2.0 - x) / 3.0)


def tuck(x):
    """How much of its depth the hull keeps below MID: the bow sweeps up over a walker's head."""
    return 1 - .42 * smooth((x - 2.9) / 1.8)


def raised(x, y):
    """The height after the warp of what was at (x, y) before it."""
    return np.where(y < MID, MID - (MID - y) * tuck(x), y) - sag(x)


def warp(p):
    q = A(p, float)
    q[..., 1] = raised(q[..., 0], q[..., 1])
    return q


def unwarp(p):
    q = A(p, float)
    y = q[..., 1] + sag(q[..., 0])
    q[..., 1] = np.where(y < MID, MID - (MID - y) / tuck(q[..., 0]), y)
    return q


def onto(p):
    """Rough points -> points on the hull, both before the warp."""
    p = A(p, float)
    axis = np.stack([np.clip(p[..., 0], AFT, FORE), np.full(p.shape[:-1], MID), np.zeros(p.shape[:-1])], -1)
    d = p - axis
    return axis + d / np.maximum(1e-9, swell(p))[..., None]


def normal(p):
    """The way out of the hull at points after the warp."""
    e = 1e-4
    g = [swell(unwarp(p + e * a)) - swell(unwarp(p - e * a)) for a in (X, Y, Z)]
    return unit(np.stack(g, -1))


def skin_at(p, lift=0.0):
    q = warp(onto(p))
    return q + normal(q) * np.asarray(lift, float)[..., None] if np.ndim(lift) else q + normal(q) * lift


def flank(x, y):
    """The hull's half width at (x, y), after the warp."""
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
    y = y + sag(x)
    u = np.where(x > FORE, (x - FORE) / LONG_F, np.where(x < AFT, (AFT - x) / LONG_A, 0))
    r = np.maximum(0, 1 - u ** EGG) ** (1 / EGG)
    v = np.where(y > MID, (y - MID) / UP, (MID - y) / DOWN / tuck(x))
    return HALF * np.maximum(0, r ** BOX - v ** BOX) ** (1 / BOX)


def roof(x, z):
    """The hull's top at (x, z), after the warp."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    u = np.where(x > FORE, (x - FORE) / LONG_F, np.where(x < AFT, (AFT - x) / LONG_A, 0))
    r = np.maximum(0, 1 - u ** EGG) ** (1 / EGG)
    return MID + UP * np.maximum(0, r ** BOX - np.abs(z / HALF) ** BOX) ** (1 / BOX) - sag(x)


def belly(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    u = np.where(x > FORE, (x - FORE) / LONG_F, np.where(x < AFT, (AFT - x) / LONG_A, 0))
    r = np.maximum(0, 1 - u ** EGG) ** (1 / EGG)
    return MID - DOWN * tuck(x) * np.maximum(0, r ** BOX - np.abs(z / HALF) ** BOX) ** (1 / BOX) - sag(x)


def side(x, y, s=1):
    """Before the warp: on the flank."""
    return A([x, y, s * float(flank(x, raised(A(float(x)), A(float(y)))))])


def top(x, z):
    return A([x, float(roof(x, z) + sag(A(float(x)))), z])


def under(x, z):
    return unwarp(A([x, float(belly(x, z)), z]))


def nose(turn, y):
    """Before the warp: the nose at `turn` radians off straight ahead, `y` up."""
    turn, y = np.broadcast_arrays(np.asarray(turn, float), np.asarray(y, float))
    low, high = np.zeros(turn.shape), np.full(turn.shape, 6.0)
    for _ in range(44):
        r = (low + high) / 2
        p = np.stack([FORE + r * np.cos(turn), y, r * np.sin(turn)], -1)
        inside = swell(p) < 1
        low, high = np.where(inside, r, low), np.where(inside, high, r)
    return np.stack([FORE + low * np.cos(turn), y, low * np.sin(turn)], -1)


# --- The model ---------------------------------------------------------------------------------

def weather(p, n, base, wear=0.0):
    """Painted light and use: lighter on top, dust low down, soft mottling, rubbed edges."""
    tone = .95 + .07 * np.clip(n[:, 1], -1, 1) + .035 * mottle(p, .8) + .015 * mottle(p, .23, 4)
    col = np.clip(base * tone[:, None], 0, 1)
    dust = np.clip((1.55 - p[:, 1]) / 1.3, 0, 1) ** 1.4 * (.30 + .12 * mottle(p, .5, 9))
    col = mix(col, rgb(DUST) * (.80 + .2 * np.clip(n[:, 1], 0, 1))[:, None], np.clip(dust, 0, .42))
    if np.any(wear):
        worn = np.clip(wear * (.55 + .9 * mottle(p, .33, 2)), 0, .75)
        col = mix(col, mix(base, A([1.0, .95, .86]), np.full(len(p), .55)), worn)
    return col


class Ship(Hopper):
    def __init__(self, name):
        super().__init__(name)
        self.bits = []
        self.alone = set()  # parts that move: they shade themselves only
        self.even = set()   # bits too coarse to take a shade at their corners

    def add(self, part, color, shape, tint=None, finish=None, plain=False):
        """`tint` may be a share of light (N,) or colors (N, 3)."""
        for pos, nor, idx in shape if isinstance(shape, list) else [shape]:
            pos, nor, idx = A(pos, float), A(nor, float), A(idx, int).reshape(-1, 3)
            tri = pos[idx]
            face = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            some = np.linalg.norm(face, axis=1) > 1e-7
            idx, face = idx[some], face[some]
            flip = (face * nor[idx].sum(1)).sum(1) < 0
            idx[flip] = idx[flip][:, [0, 2, 1]]
            used, back = np.unique(idx, return_inverse=True)
            pos, nor, idx = pos[used], unit(nor[used]), back.reshape(-1, 3)
            if part.startswith("emit_"):
                self.bits.append([part, color, pos, nor, idx, np.repeat(rgb(color)[None], len(pos), 0)])
                continue
            how = finish or ("metal" if color in METAL else "paint")
            base = np.repeat(rgb(color)[None], len(pos), 0)
            t = None if tint is None else A(tint, float)[used]
            if t is not None and t.ndim == 2:
                col = t
            else:
                col = base if plain or how != "paint" else weather(pos, nor, base)
                if t is not None:
                    col = col * t[:, None]
            self.bits.append([part, how, pos, nor, idx, np.clip(col, 0, 1)])

    # -- shade ----------------------------------------------------------------------------------
    def bake(self, reach=.8, cell=.05, strength=.78, shade=(.42, .33, .36)):
        """Soft contact shade into the corner colors."""
        rng = np.random.default_rng(498)
        ways = unit(rng.normal(size=(40, 3)))
        for group in [{b[0]} for b in self.bits if b[0] in self.alone] + [{b[0] for b in self.bits} - self.alone]:
            mine = [b for b in self.bits if b[0] in group]
            if not mine:
                continue
            spots = []
            for b in mine:
                tri = b[2][b[4]]
                area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
                own = np.repeat(np.arange(len(tri)), np.ceil(area / cell ** 2 * 3).astype(int).clip(1, 4000))
                r = rng.random((len(own), 2))
                out = r.sum(1) > 1
                r[out] = 1 - r[out]
                t = tri[own]
                spots.append(t[:, 0] + r[:, :1] * (t[:, 1] - t[:, 0]) + r[:, 1:] * (t[:, 2] - t[:, 0]))
            spots = np.concatenate(spots)
            low = spots.min(0) - 3 * cell
            size = np.ceil((spots.max(0) + 3 * cell - low) / cell).astype(int)
            full = np.zeros(size, bool)
            full[tuple(((spots - low) / cell).astype(int).T)] = True
            for b in mine:
                if b[0].startswith("emit_") or any(b is self.bits[i] for i in self.even):
                    continue
                pos, nor = b[2], b[3]
                dark, weight = np.zeros(len(pos)), np.zeros(len(pos))
                for way in ways:
                    facing = nor @ way
                    aim = np.where(facing[:, None] < 0, way - 2 * facing[:, None] * nor, way)
                    facing = np.abs(facing)
                    hit = np.zeros(len(pos))
                    for step in np.arange(1.2 * cell, reach, cell):
                        q = ((pos + nor * 1.5 * cell + aim * step - low) / cell).astype(int)
                        ok = ((q >= 0) & (q < size)).all(1)
                        q = q.clip(0, size - 1)
                        hit = np.maximum(hit, (full[tuple(q.T)] & ok) * (1 - step / reach) ** .6)
                    dark += hit * facing
                    weight += facing
                sky = 1 - strength * dark / np.maximum(weight, 1e-9)
                sky = np.clip(sky * 1.10, 0, 1)[:, None]
                b[5] = b[5] * (A(shade) + (1 - A(shade)) * sky)

    # -- file -----------------------------------------------------------------------------------
    def write(self):
        doc = {"asset": {"version": "2.0", "generator": "out-of-spec cute498"}, "scene": 0,
               "scenes": [{"nodes": [0]}], "nodes": [{"name": self.name, "children": []}],
               "meshes": [], "materials": [], "accessors": [], "bufferViews": []}
        blob, seen, report = bytearray(), {}, {}

        def view(a, kind, comp, target, **more):
            blob.extend(b"\0" * (-len(blob) % 4))
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
            blob.extend(a.tobytes())
            doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp,
                                     "count": a.size if kind == "SCALAR" else len(a), "type": kind, **more})
            return len(doc["accessors"]) - 1

        for part in sorted({b[0] for b in self.bits}):
            prims, count = [], 0
            glows = part.startswith("emit_")
            for how in sorted({b[1] for b in self.bits if b[0] == part}):
                chunk = [b for b in self.bits if b[0] == part and b[1] == how]
                base = np.cumsum([0] + [len(b[2]) for b in chunk])
                pos = np.concatenate([b[2] for b in chunk]).round(5).astype("<f4")
                nor = np.concatenate([b[3] for b in chunk]).round(4).astype("<f4")
                idx = np.concatenate([b[4] + k for b, k in zip(chunk, base)]).reshape(-1)
                assert np.isfinite(pos).all() and np.isfinite(nor).all(), part
                key = ("emit_" if glows else "") + how.lstrip("#")
                if key not in seen:
                    seen[key] = len(doc["materials"])
                    rough, metal = (.85, 0.0) if glows else FINISH[how]
                    lin = [_srgb_to_linear(float(v)) for v in rgb(how)] if glows else [1, 1, 1]
                    look = {"name": key, "pbrMetallicRoughness": {
                        "baseColorFactor": [round(v, 5) for v in lin] + [1], "metallicFactor": metal, "roughnessFactor": rough}}
                    if glows:
                        look["emissiveFactor"] = [round(v, 5) for v in lin]
                    doc["materials"].append(look)
                at = {"POSITION": view(pos, "VEC3", 5126, 34962, min=pos.min(0).tolist(), max=pos.max(0).tolist()),
                      "NORMAL": view(nor, "VEC3", 5126, 34962)}
                if not glows:
                    col = np.concatenate([b[5] for b in chunk])
                    col = np.c_[np.round(col * 255), np.full(len(col), 255)].astype("u1")
                    at["COLOR_0"] = view(col, "VEC4", 5121, 34962, normalized=True)
                small = len(pos) < 65536
                prims.append({"attributes": at, "material": seen[key], "indices": view(
                    idx.astype("<u2" if small else "<u4"), "SCALAR", 5123 if small else 5125, 34963)})
                count += len(idx) // 3
            doc["meshes"].append({"name": part, "primitives": prims})
            doc["nodes"].append({"name": part, "mesh": len(doc["meshes"]) - 1})
            doc["nodes"][0]["children"].append(len(doc["nodes"]) - 1)
            report[part] = count
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["buffers"] = [{"byteLength": len(blob)}]
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        path = OUT / (self.name + ".glb")
        path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A)
                         + text + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
        faces = sum(len(m["primitives"]) for m in doc["meshes"])
        print(f"{path.name}: {sum(report.values()):,} triangles, {faces} surfaces, {path.stat().st_size:,} bytes")
        print("  " + ", ".join(f"{k} {v}" for k, v in report.items()))

    # -- laying things on the hull --------------------------------------------------------------
    def plate(self, part, color, find, size, r=.07, gap=.03, deep=.075, step=.2, fill=True, wear=1.0,
              swell_by=.012, lift=0.0, back=False, finish=None, rows=None, paint=None, turn=2):
        """A panel with rolled edges. `find(u, v)` puts a flat place, in metres from the panel's
        middle, onto the hull. Between two panels their edges make a groove."""
        w, h = size[0] - 2 * gap, size[1] - 2 * gap
        nx, ny = max(1, ceil((w - 2 * r) / step)), max(1, ceil((h - 2 * r) / step))
        rows = rows or [(0, -deep, 80, 0), (0, -.030, 72, 0), (.012, -.008, 46, 1), (.040, 0, 10, .5)]

        def ring(inset):
            q = outline(w - 2 * inset, h - 2 * inset, max(r - inset, .012), turn, nx, ny)
            return q

        flat, lifts, leans, rub = [], [], [], []
        for inset, depth, lean, worn in rows:
            flat.append(ring(inset)); lifts.append(depth); leans.append(lean); rub.append(worn)
        if fill:
            inner = flat[-1]
            hw, hh = np.abs(inner).max(0)
            seg = A([max(0, hw - hh), max(0, hh - hw)])
            core = np.clip(inner, -seg, seg)
            many = max(1, ceil(min(hw, hh) / step))
            for k in range(1, many + 1):
                t = k / many
                flat.append(mix(inner, core, t)); lifts.append(swell_by * smooth(A(t * 1.6))); leans.append(0); rub.append(0)
        flat = A(flat)
        p = skin_at(find(flat[..., 0], flat[..., 1]))
        n = normal(p)
        inward = skin_at(find(flat[..., 0] * .995, flat[..., 1] * .995))
        out = unit(p - inward + 1e-12)
        out = unit(out - (out * n).sum(-1, keepdims=True) * n + 1e-12)
        a = np.radians(A(leans, float))[:, None, None]
        pos = p + n * (A(lifts, float) + lift)[:, None, None]
        nor = n * np.cos(a) + out * np.sin(a)
        k = flat.shape[1]
        pos, nor = pos.reshape(-1, 3), nor.reshape(-1, 3)
        worn = np.repeat(A(rub, float), k) * wear
        base = np.repeat(rgb(color)[None], len(pos), 0)
        col = weather(pos, nor, base, worn)
        deepest = np.repeat(np.clip(-A(lifts, float) / deep, 0, 1), k)
        col = mix(col, rgb(GUTTER), .62 * deepest)
        if paint:
            col = paint(pos, nor, col)
        self.add(part, color, (pos, nor, _strips(len(flat), k)), col, finish)

    def stud(self, part, at, n, r=.085, h=.05, color=STEEL, sides=8):
        self.add(part, color, _turned([(r, -.02), (r, h * .35), (r * .72, h * .86), (0, h * 1.02)], sides, at, n),
                 A([.62, .82, 1.02, 1.08]).repeat(sides))

    def studs(self, part, places, r=.085, lift=0.0, **more):
        """Rivets on the hull at rough places."""
        for q in places:
            p = skin_at(A(q, float)[None])[0]
            n = normal(p[None])[0]
            self.stud(part, p + n * lift, n, r, **more)

    def pin(self, part, color, at, axis, r, long, sides=16, bevel=.03):
        b = min(bevel, r * .4, long * .4)
        prof = [(0, -long / 2), (r - b, -long / 2), (r - b * .3, -long / 2 + b * .3), (r, -long / 2 + b),
                (r, long / 2 - b), (r - b * .3, long / 2 - b * .3), (r - b, long / 2), (0, long / 2)]
        p, n, f = _turned(prof, sides, at, axis)
        ax = unit(A(axis, float))
        n[:2 * sides], n[-2 * sides:] = -ax, ax
        self.add(part, color, (p, n, f))


def coons(bottom, right, up, left):
    """A patch between four edges, each a list of rough points: bottom and up run left to right,
    left and right run bottom to top. Returns (find, size)."""
    def line(points):
        p = A(points, float)
        if len(p) > 2:  # rounder than the corners it was given
            fine = np.linspace(0, 1, 33)
            ends = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
            k = np.minimum((fine * (len(p) - 1)).astype(int), len(p) - 2)
            f = (fine * (len(p) - 1) - k)[:, None]
            a, b, c, d = ends[k], ends[k + 1], ends[k + 2], ends[k + 3]
            p = .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
        p = onto(np.vstack([p[0] + (p[-1] - p[0]) * t for t in np.linspace(0, 1, 33)]) if len(p) == 2 else p)
        run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        return lambda s: np.stack([np.interp(s * run[-1], run, p[:, i]) for i in range(3)], -1), run[-1]
    (b, bl), (r, rl), (t, tl), (l, ll) = line(bottom), line(right), line(up), line(left)
    w, h = (bl + tl) / 2, (rl + ll) / 2

    def find(u, v):
        s, q = np.clip(u / w + .5, 0, 1), np.clip(v / h + .5, 0, 1)
        S, Q = s[..., None], q[..., None]
        return (b(s) * (1 - Q) + t(s) * Q + l(q) * (1 - S) + r(q) * S
                - (b(0 * s) * (1 - S) + b(0 * s + 1) * S) * (1 - Q) - (t(0 * s) * (1 - S) + t(0 * s + 1) * S) * Q)
    return find, (w, h)


# --- Hull --------------------------------------------------------------------------------------

DOOR_X, DOOR_Y, DOOR_W, DOOR_H = .6, 2.075, 3.4, 2.25
GLASS_TURN, GLASS_LOW, GLASS_HIGH = .85, 2.66, 3.86  # the window: half its sweep, bottom, top


def under_skin(m):
    """What shows at the bottom of the grooves, open where the door is."""
    x = np.r_[AFT - LONG_A * np.sin(np.linspace(pi / 2, 0, 9)), np.linspace(AFT, FORE, 10)[1:-1], FORE + LONG_F * np.sin(np.linspace(0, pi / 2, 11))]
    a = np.linspace(0, tau, 32, endpoint=False)
    rows = []
    for v in x:
        ring = np.stack([np.full(len(a), v), MID + np.sin(a), np.cos(a) * 1.0], -1)
        u = (v - FORE) / LONG_F if v > FORE else (AFT - v) / LONG_A if v < AFT else 0
        r = max(1e-4, 1 - min(1, u) ** EGG) ** (1 / EGG)
        d = ring - [v, MID, 0]
        d[:, 1] *= np.where(d[:, 1] > 0, UP, DOWN)
        d[:, 2] *= HALF
        q = np.abs(np.sin(a)) ** BOX + np.abs(np.cos(a)) ** BOX
        rows.append([v, MID, 0] + d * (r / q ** (1 / BOX))[:, None])
    p = warp(A(rows))
    n = normal(np.where(np.abs(p) < 1e-3, 1e-3, p))
    p = p - n * .07
    faces = []
    k = len(a)
    for i in range(len(x) - 1):
        for j in range(k):
            f = [i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j]
            q = p.reshape(-1, 3)[f]
            c = q.mean(0)
            if c[2] > 0 and abs(c[0] - DOOR_X) < DOOR_W / 2 + .1 and abs(c[1] - DOOR_Y) < DOOR_H / 2 + .1:
                continue
            faces += [(f[0], f[1], f[2]), (f[0], f[2], f[3])]
    m.add(H, GUTTER, (p.reshape(-1, 3), n.reshape(-1, 3), faces), plain=True)


def panels(m):
    for s in (1, -1):
        def sd(x, y):
            return side(x, y, s)

        # Along the roof, under the level.
        for x0, x1 in ((-2.45, -.35), (-.35, 1.95)):
            m.plate(H, CREAM, *coons([sd(x0, 3.42), sd(x1, 3.42)], [sd(x1, 3.42), top(x1, 1.35 * s), top(x1, 0)],
                                     [top(x0, 0), top(x1, 0)], [sd(x0, 3.42), top(x0, 1.35 * s), top(x0, 0)]), step=.34)
        # Over the window, and the cheek behind it.
        crown = [nose(s * t, GLASS_HIGH) for t in (.0, .26, .52, .72)]
        m.plate(H, CREAM, *coons([sd(1.95, 3.42), sd(2.5, 3.40), nose(s * .84, 3.52), nose(s * .74, GLASS_HIGH - .04)],
                                 crown[::-1], [top(1.95, 0), top(3.0, 0), nose(0, GLASS_HIGH)],
                                 [sd(1.95, 3.42), top(1.95, 1.35 * s), top(1.95, 0)]), step=.32)
        m.plate(H, SHELL, *coons([sd(2.35, 1.50), nose(s * .98, 1.68), nose(s * .80, 1.85)],
                                 [nose(s * .80, 1.85), nose(s * .86, 2.4), nose(s * .88, 3.0), nose(s * .78, 3.56)],
                                 [sd(2.35, 3.42), nose(s * .78, 3.56)], [sd(2.35, 1.50), sd(2.35, 3.42)]), step=.32)
        # The olive belly, in front of the door, and behind it with its line rising to the tail.
        m.plate(H, OLIVE, *coons([under(2.35, 0), under(3.85, 0)], [under(3.85, 0), under(3.95, .8 * s), nose(s * .80, 1.83)],
                                 [sd(2.35, 1.50), nose(s * .98, 1.66), nose(s * .80, 1.83)],
                                 [under(2.35, 0), under(2.35, 1.3 * s), sd(2.35, 1.50)]), step=.34)
        m.plate(H, OLIVE, *coons([under(-3.95, 0), under(-1.35, 0)], [under(-1.35, 0), under(-1.35, 1.3 * s), sd(-1.35, 1.42)],
                                 [sd(-3.95, 2.12), sd(-2.7, 1.72), sd(-1.35, 1.42)],
                                 [under(-3.95, 0), under(-3.95, .9 * s), sd(-3.95, 2.12)]), step=.34)
        # The tail's flank and shoulder.
        for x0, y0, x1, y1 in ((-3.95, 2.12, -2.45, 1.655), (-2.45, 1.655, -1.35, 1.42)):
            m.plate(H, SHELL if x0 < -3 else CREAM, *coons([sd(x0, y0), sd(x1, y1)], [sd(x1, y1), sd(x1, 3.42)],
                                     [sd(x0, 3.30 if x0 < -3 else 3.42), sd(x1, 3.42)], [sd(x0, y0), sd(x0, 3.30 if x0 < -3 else 3.42)]), step=.32)
        m.plate(H, CREAM, *coons([sd(-3.95, 3.30), sd(-2.45, 3.42)], [sd(-2.45, 3.42), top(-2.45, 1.35 * s), top(-2.45, 0)],
                                 [top(-3.95, 0), top(-2.45, 0)], [sd(-3.95, 3.30), top(-3.95, .8 * s), top(-3.95, 0)]), step=.32)
        # Under the door; on the far side the flank is whole.
        sill = 1.02 if s > 0 else 1.42
        m.plate(H, OLIVE, *coons([under(-1.35, 0), under(2.35, 0)], [under(2.35, 0), under(2.35, 1.3 * s), sd(2.35, sill)],
                                 [sd(-1.35, sill), sd(2.35, sill)], [under(-1.35, 0), under(-1.35, 1.3 * s), sd(-1.35, sill)]), step=.3)
        if s < 0:
            for x0, x1 in ((-1.35, .5), (.5, 2.35)):
                m.plate(H, CREAM, *coons([sd(x0, 1.42), sd(x1, 1.42)], [sd(x1, 1.42), sd(x1, 3.42)],
                                         [sd(x0, 3.42), sd(x1, 3.42)], [sd(x0, 1.42), sd(x0, 3.42)]), step=.36)
        m.studs(H, [sd(-3.65, 2.35), sd(-2.7, 2.0), sd(-2.7, 3.2), sd(-3.7, 3.12), sd(-1.6, 1.68), sd(-2.2, 1.85),
                    sd(2.62, 3.22), sd(2.66, 1.74), top(-2.15, 1.55 * s), top(-.62, 1.6 * s),
                    top(2.2, 1.35 * s), top(3.05, .95 * s)])
        m.studs(H, [sd(2.62, 1.28), sd(-1.65, 1.2), sd(-3.6, 1.8), under(3.6, 1.3 * s)], color=IRON)
    # The tail cap, one piece over the end.
    k = 40
    rows, lean, lifts, rub = [], [80, 60, 24, 4, 0, 0, 0, 0], [-.075, -.02, -.003, 0, 0, 0, 0, 0], [0, 1, .5, 0, 0, 0, 0, 0]
    for x in (-3.98, -3.982, -4.0, -4.05, -4.25, -4.55, -4.8, -4.9195):
        rows.append([sideways(x, a) for a in np.linspace(0, tau, k, endpoint=False)])
    p = warp(A(rows))
    n = normal(p)
    n[-1] = -X
    a = np.radians(A(lean, float))[:, None, None]
    q = p + n * A(lifts, float)[:, None, None]
    nn = unit(n * np.cos(a) + X * np.sin(a))
    q, nn = q.reshape(-1, 3), nn.reshape(-1, 3)
    m.add(H, SHELL, (q, nn, _strips(len(rows), k)), weather(q, nn, np.repeat(rgb(SHELL)[None], len(q), 0), np.repeat(A(rub, float), k)))


def sideways(x, a):
    """Before the warp: the hull's ring at x, at the angle a from +Z up."""
    u = (x - FORE) / LONG_F if x > FORE else (AFT - x) / LONG_A if x < AFT else 0
    r = max(0.0, 1 - min(1, u) ** EGG) ** (1 / EGG)
    c, b = cos(a), sin(a)
    q = (abs(c) ** BOX + abs(b) ** BOX) ** (1 / BOX)
    return A([x, MID + r * b / q * (UP if b > 0 else DOWN), r * c / q * HALF])


def pane(u, v):
    """A place on the window, u and v from -1 to 1. Its lower edge dips to the middle."""
    turn = u * GLASS_TURN
    low = GLASS_LOW + .10 * u ** 2
    high = GLASS_HIGH - .10 * u ** 2
    return nose(turn, low + (high - low) * (v + 1) / 2)


def window(m):
    """Dark glass, bowed outwards, with the ground and the sky it looks at lying in it."""
    w, h, r = 5.2, 1.60, .66

    def find(x, y):
        return pane(x / (w / 2), y / (h / 2))
    # A rubber bed, then a cream lip round it.
    m.plate(H, CREAM, find, (w, h), r, 0, step=.4, fill=False, wear=.6, turn=5,
            rows=[(-.36, -.055, 0, 0), (-.10, -.02, 0, 0), (-.085, .03, 50, 1), (-.05, .045, 10, .6), (-.02, .02, -60, 0)])
    m.plate(H, RUBBER, find, (w, h), r, 0, step=.4, fill=False, wear=0, turn=5,
            rows=[(-.03, -.075, 80, 0), (-.03, .015, 60, 0), (.0, .045, 25, 0), (.045, .045, -20, 0), (.085, .012, -60, 0), (.09, -.03, -80, 0)])
    many = 73
    s = np.sin(np.linspace(-pi / 2, pi / 2, many))
    s = .45 * s + .55 * np.linspace(-1, 1, many)
    W, HH, R = w / 2 - .06, h / 2 - .06, r - .06
    x = s * W
    over = np.maximum(0, np.abs(x) - (W - R))
    reach = HH - R + np.sqrt(np.maximum(0, R * R - over ** 2))
    # Two ranges of hills across the glass, the near one jagged.
    t = x / W
    far = -.20 + .10 * np.sin(5.1 * t + .6) + .06 * np.sin(11.3 * t + 2) + .03 * np.sin(23 * t)
    saw = lambda q: 2 * np.abs(q - np.floor(q + .5))
    near = -.52 + .22 * saw(2.1 * t + .30) ** 1.5 + .12 * saw(5.3 * t + .1) + .05 * saw(11.7 * t) + .30 * np.exp(-((t - .74) / .16) ** 2) + .24 * np.exp(-((t + .7) / .2) ** 2)
    near = np.clip(near, -.8, .62)
    far = np.maximum(far, near + .04)
    bands = [(-1 + 0 * t, -.74 + .05 * np.sin(4 * t), "#12182A", "#2A2A3A", 3), (-.74 + .05 * np.sin(4 * t), near, "#141A2C", "#101526", 4),
             (near, far, "#24394C", "#386072", 2), (far, 1 + 0 * t, None, None, 9)]
    glass_pos, glass_nor, glass_col, faces, base = [], [], [], [], 0
    for low, high, c0, c1, rows in bands:
        for i in range(rows + 1):
            q = low + (high - low) * i / rows
            y = q * HH
            y = np.clip(y, -reach, reach)
            edge = np.minimum(np.minimum(reach - np.abs(y), W - np.abs(x)), .5)
            bow = .02 + .16 * np.clip(edge / .5, 0, 1) ** .6
            p = skin_at(find(x, y)) 
            n = normal(p)
            p = p + n * bow[:, None]
            if c0:
                col = np.repeat(mix(rgb(c0), rgb(c1), i / rows)[None], many, 0)
                if c0 == "#141A2C":  # the hills' sunny sides
                    slope = np.gradient(near, t)
                    col = mix(col, rgb("#A8623E"), np.clip(slope * .25, 0, .55) * (i / rows))
            else:
                f = np.clip((q - far) / np.maximum(1e-6, 1 - far), 0, 1)
                col = mix(rgb("#5FA3A4"), rgb("#1D5468"), smooth(f / .36))
                col = mix(col, rgb("#0A1C30"), smooth((f - .22) / .5))
                sun = np.exp(-((t - .40) / .16) ** 2) * np.exp(-(f / .34) ** 2)
                col = mix(col, rgb("#FFD98C"), np.clip(1.05 * sun, 0, 1))
                gleam = smooth(1 - np.abs(f - .80 + .1 * t * t) / .085) * smooth((.62 - np.abs(t + .05)) / .12)
                col = mix(col, rgb("#6FA6B2"), .38 * gleam)
            glass_pos.append(p); glass_nor.append(n); glass_col.append(col)
        g = np.arange((rows + 1) * many).reshape(rows + 1, many) + base
        a, b, c, d = g[:-1, :-1].ravel(), g[:-1, 1:].ravel(), g[1:, 1:].ravel(), g[1:, :-1].ravel()
        faces.append(np.vstack([np.c_[a, b, c], np.c_[a, c, d]]))
        base += (rows + 1) * many
    pos = np.concatenate(glass_pos)
    nor = np.concatenate(glass_nor)
    m.add(H, "#0D2438", (pos, nor, np.concatenate(faces)), np.concatenate(glass_col), "glass")


def chin(m):
    """One coral plate under the window from cheek to cheek, with big bolts."""
    ts = (-.79, -.53, -.27, 0, .27, .53, .79)
    edge = [nose(t, GLASS_LOW - .06 + .10 * abs(t) ** 2) for t in ts]
    low = [under(3.95, .8 * -1), under(4.12, -.4), under(4.18, 0), under(4.12, .4), under(3.95, .8)]
    left = [low[0], nose(-.86, 1.32), edge[0]]
    right = [low[-1], nose(.86, 1.32), edge[-1]]
    m.plate(H, CORAL, *coons(low, right, edge, left), r=.16, step=.2, swell_by=.035, lift=.025, wear=1.0)
    m.studs(H, [nose(t, y) for t, y in ((-.70, 2.05), (.73, 2.06), (.72, 1.25), (-.68, 1.2), (.17, 1.15), (.19, 2.08), (-.40, 2.05))], .115, .05, h=.065)


# The pair sits towards the door's side of the nose: that is the side the game looks from.
LAMP_TURN, LAMP_Y, LAMP_R = {1: .47, -1: -.10}, 2.10, .31


def lamp(sign):
    """Where a headlamp stands and looks: (middle, ahead, up, across)."""
    p = skin_at(nose(LAMP_TURN[sign], LAMP_Y)[None])[0]
    n = normal(p[None])[0]
    ahead = unit(n * [1, 0, 1] + [0, .16, 0] + [.10, 0, .16])
    across = unit(np.cross(Y, ahead))
    return p + ahead * .045, ahead, np.cross(ahead, across), across


def lamps(m):
    """The headlamps are its eyes: a hood over each comes down for a blink."""
    for s, name in ((1, "_a"), (-1, "_b")):
        c, ahead, up, across = lamp(s)
        rot = np.stack([across, ahead, up], 1)  # columns: x, y (out), z

        def lathe(part, color, prof, sides=24, **more):
            p, n, f = _turned(prof, sides)
            m.add(part, color, (p @ rot.T + c, n @ rot.T, f), **more)
        R = LAMP_R
        lathe(H, CREAM, [(R * 1.55, -.16), (R * 1.55, .02), (R * 1.47, .075), (R * 1.36, .09), (R * 1.24, .06), (R * 1.2, -.05)], 28)
        lathe(H, RUBBER, [(R * 1.24, .0), (R * 1.0, .0)], 24)
        ball = lambda lo, hi, k, rr=R: [(rr * sin(a), rr * cos(a)) for a in np.linspace(lo, hi, k)][::-1]
        lathe("emit_headlight", "#FFE9B0", ball(.72, 1.62, 5))
        lathe("emit_headlight", "#E08A22", ball(.46, .72, 2))
        lathe("emit_headlight", "#3A2730", ball(0, .46, 3))
        # The hood: half a shell, closed at the back, that turns about `across` through `c`.
        a = np.linspace(-.12, pi + .12, 17)
        rows = []
        for rr, tilt in ((R * 1.03, .70), (R * 1.03, .74), (R * 1.10, .71), (R * 1.16, .75), (R * 1.17, .88), (R * 1.17, 1.15), (R * 1.17, 1.6), (R * 1.17, 2.5)):
            # `tilt` leans the half hoop from straight ahead (0) up and over to the back.
            ring = np.cos(a)[:, None] * across + np.sin(a)[:, None] * (ahead * cos(tilt) + up * sin(tilt))
            rows.append(c + rr * unit(ring))
        g = A(rows)
        n = unit(g - c)
        n[0] = -n[0]
        lip = unit(ahead * cos(-1.0) + up * sin(-1.0))
        n[1:3] = unit(n[1:3] * .5 + lip)
        w = len(a)
        i = (np.arange(len(g) - 1)[:, None] * w + np.arange(w - 1)).ravel()
        m.add("lid" + name, OLIVE, (g.reshape(-1, 3), n.reshape(-1, 3), np.vstack([np.c_[i, i + 1, i + w + 1], np.c_[i, i + w + 1, i + w]])),
              np.repeat([.8, .95, 1.1, 1.1, 1.0, 1.0, 1.0, .9], w), plain=True)
        for q in (-1, 1):
            m.pin(H, STEEL, c + across * q * R * 1.2, across, .055, .09, 10)


def access_plate(m):
    def find(u, v):
        # Lies on the roof's shoulder facing the camera.
        z = 1.42 - .80 * v
        return np.stack([.05 + u, MID + 1.9 + 0 * u, z], -1)
    m.plate(H, SHELL, find, (2.1, .62), .16, 0, step=.2, lift=.045, deep=.06, swell_by=.004)
    m.studs(H, [(.05 + u, MID + 1.9, 1.42 - .8 * v) for u in (-.86, .86) for v in (-.16, .16)], .06, .045)
    def far(u, v):
        return np.stack([.5 + u, 2.45 + v, np.full(np.shape(u), -3.0)], -1)
    m.plate(H, SHELL, far, (2.0, 1.1), .22, 0, step=.34, lift=.045, deep=.06)
    m.studs(H, [(.5 + u, 2.45 + v, -3.0) for u in (-.8, .8) for v in (-.36, .36)], .07, .045)


# --- Door --------------------------------------------------------------------------------------

door_depth = first.door_depth


def surround(m, part, bands, profile, cx=DOOR_X, cy=DOOR_Y, w=DOOR_W, h=DOOR_H, r=.42):
    rows = []
    for inset, depth in profile:
        x, y = outline(w - 2 * inset, h - 2 * inset, min(r - inset, r + .06), 5, 5, 4).T
        x, y = x + cx, y + cy
        rows.append(np.c_[x, y, depth(x, y) if callable(depth) else np.full_like(y, depth)])
    m.skin(part, bands, rows)


def lip(d, blend=0.0):
    """Off the door's face by `d`; `blend` leans it back onto the hull."""
    def depth(x, y):
        base = door_depth(y) - .092 * np.clip((1.42 - y) / .36, 0, 1)
        return base + d + blend * (flank(x, y) - base)
    return depth


def frame(m):
    surround(m, H, [(7, CREAM), (9, IRON), (11, RUBBER)], [
        (-.30, lip(-.12, 1)), (-.30, lip(.045, .97)), (-.285, lip(.085, .88)), (-.24, lip(.118, .62)), (-.17, lip(.135, .35)),
        (-.09, lip(.125, .12)), (-.035, lip(.075)), (-.01, lip(.02)),
        (0, lip(-.03)), (0, lip(-.10)),
        (-.004, lip(-.14)), (-.02, 1.70)])
    spots = [(-1.22, 1.35), (-1.22, 2.10), (-1.22, 2.85), (2.42, 1.42), (2.42, 2.10), (2.42, 2.85), (-.75, 3.32), (.6, 3.32), (1.95, 3.32)]
    for x, y in spots:
        z = float(lip(.13, .35)(A(x), A(y)))
        n = unit(A([0.0, .55 if y > 3 else .0, 1.0]))
        m.stud(H, A([x, y, z]), n, .062, .04)
    # Barrel hinges in steel on heavy brackets.
    for x in (-1.20, 2.40):
        m.box(H, CREAM, (x, .93, 1.86), (.44, .46, .40), .14, .06, steps=3)
        m.pin(H, STEEL, (x, .95, 2.05), X, .185, .36, 20, .035)
        for q in (-.10, .10):
            m.pin(H, IRON, (x + q, .95, 2.05), X, .196, .035, 20, .01)
        m.pin(H, STEEL, (x + np.sign(x) * .20, .95, 2.05), X, .10, .07, 12)


def door(m):
    thick = .165
    inner = lambda y: door_depth(y) - thick
    off = lambda d: (lambda x, y: door_depth(y) + d)
    r = .40
    surround(m, D, [(3, CREAM), (6, MOSS), (8, CREAM)], [
        (.27, off(-thick + .015)), (.255, off(-thick - .012)), (.10, off(-thick - .012)), (.052, off(.018 - thick)),
        (.03, off(.055 - thick)), (.028, off(-.09)), (.03, off(-.05)), (.045, off(-.018)), (.075, off(0))], r=r)

    def leaf(z):
        return lambda x, v: np.stack([x + DOOR_X, v + DOOR_Y, z(v + DOOR_Y)], -1)
    start = len(m.bits)
    m.patch(D, lambda v: CREAM if v > -.50 else OLIVE, (DOOR_W - .15, DOOR_H - .15, r - .075, 5, 5, 4), leaf(door_depth))
    m.even |= set(range(start, len(m.bits)))
    m.patch(D, TREAD, (DOOR_W - .53, DOOR_H - .53, r - .265, 3, 10, 7), leaf(lambda y: inner(y) + .012), -1)
    # Ribs across the tread, worn pale along the top.
    for y in np.linspace(1.38, 2.78, 6):
        m.box(D, TAN, (DOOR_X, y, inner(y) - .012), (2.70, .115, .075), .04, .03, steps=2)
    for y in np.linspace(1.38, 2.78, 6)[:-1] + .14:
        m.box(D, "#6E5A4C", (DOOR_X, y, inner(y) + .004), (2.62, .045, .03), .02, .01, steps=1)
    for x in (-.955, 2.155):
        for y in (1.10, 2.07, 3.05):
            m.stud(D, A([x, y, inner(y) - .01]), -Z, .068, .045)
    # Outside: a sill band, a round window in a steel ring, and a handle.
    y0 = 1.575
    m.box(D, GUTTER, (DOOR_X, y0, door_depth(y0) - .012), (3.22, .035, .035), .015, .01, steps=1)
    c = A([DOOR_X, 2.42, door_depth(2.42)])
    tilt = unit(A([0, -.05, 1.0]))
    m.add(D, CREAM, _turned([(.50, -.04), (.50, .03), (.47, .07), (.41, .08), (.37, .05)], 28, c, tilt))
    m.add(D, IRON, _turned([(.385, .02), (.375, .072), (.34, .072), (.325, .03)], 28, c, tilt))
    p, n, f = _turned([(.335, .03), (.24, .062), (.12, .08), (0, .086)], 28, c, tilt)
    t = np.clip((p[:, 1] - c[1]) / .33 * .5 + .5, 0, 1)
    col = mix(rgb("#2A5E70"), rgb("#0D2438"), t)
    glow = np.exp(-(((p[:, 0] - c[0] + .1) / .13) ** 2 + ((p[:, 1] - c[1] - .12) / .07) ** 2))
    m.add(D, "#0D2438", (p, n, f), mix(col, rgb("#A9DCE0"), .8 * glow), "glass")
    for a in np.arange(8) * tau / 8 + .2:
        m.stud(D, c + A([.44 * cos(a), .44 * sin(a), 0]) + tilt * .07, tilt, .035, .025, sides=6)
    for x in (-.55, 1.75):
        m.box(D, SHELL, (x, 2.42, door_depth(2.42) + .02), (.62, .62, .07), .14, .03, steps=3)
        for q in (-.21, .21):
            for w in (-.21, .21):
                m.stud(D, A([x + q, 2.42 + w, door_depth(2.42) + .05]), Z, .04, .03, sides=6)
    m.box(D, IRON, (1.75, 2.42, door_depth(2.42) + .10), (.34, .10, .08), .045, .03, steps=2)


# --- Legs, fins, pods --------------------------------------------------------------------------

LEG_AT = [(x, s) for x in (-2.9, 3.1) for s in (-1, 1)]


def legs(m):
    for x, s in LEG_AT:
        at = A([x, 0, s * 1.54])
        m.add(G, RUBBER, _turned([(0, 0), (.47, 0), (.53, .03), (.54, .10), (.50, .145), (.45, .15)], 20, at))
        # Two steps of foot; every other quarter of the lower one is olive.
        k = 24
        p, n, f = _turned([(.49, .13), (.495, .20), (.475, .255), (.42, .285), (.385, .29), (.37, .30), (.355, .37), (.32, .41), (.2, .425), (0, .43)], k, at)
        a = np.arctan2(p[:, 2] - at[2], p[:, 0] - at[0])
        q = np.repeat(np.arange(10), k)
        base = np.where(((np.floor((a + pi / 8) / (pi / 4)) % 2 == 0) & (q < 4))[:, None], rgb(OLIVE), rgb(CREAM))
        col = weather(p, n, base, A([0, .2, 1, .4, 0, 0, .3, .8, .1, 0])[q])
        col[(q == 5) | (q == 4)] *= .6
        m.add(G, CREAM, (p, n, f), col)
        for b in np.arange(4) * pi / 2 + pi / 4:
            d = A([cos(b), 0, sin(b)])
            m.stud(G, at + d * .485 + Y * .20, unit(d + .15 * Y), .045, .03, sides=7)
        # The ankle, a shin leaning in, the pin, and a thigh that goes up into its housing.
        m.oval(G, IRON, at + [0, .44, 0], (.17, .13, .17), .9, 1, lat=5, lon=14)
        lean = lambda t: A([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]])
        shin = lean(s * .16)
        m.box(G, CREAM, at + [0, .66, -s * .035], (.40, .44, .36), .10, .05, shin, steps=2)
        m.box(G, IRON, at + [0, .60, s * .16], (.20, .22, .06), .05, .02, shin, steps=2)
        knee = at + [0, .86, -s * .05]
        m.pin(G, CREAM, knee, Z, .275, .50, 18, .05)
        m.pin(G, STEEL, knee + s * Z * .25, Z, .165, .11, 12, .03)
        m.pin(G, IRON, knee + s * Z * .31, Z, .075, .05, 6, .01)
        for q in (-1, 1):
            m.box(G, CREAM, at + [q * .20, 1.10, -s * .16], (.15, .62, .40), .07, .04, lean(-s * .30), steps=2)
        m.pin(G, STEEL, at + [0, 1.16, -s * .16], (0, 1, s * .3), .13, .72, 14)
        # A hooded well in the belly.
        n = normal(skin_at(A([[x, 1.0, s * 1.5]])))[0]
        p0 = skin_at(A([[x, .86, s * 1.42]]))[0]
        m.add(H, MOSS, _turned([(.56, -.14), (.56, .02), (.51, .06), (.44, .05), (.40, -.10)], 22, p0, n))
        m.add(H, RUBBER, _turned([(.42, -.02), (0, -.02)], 20, p0, n), plain=True)


def fins(m):
    for s in (-1, 1):
        rows = []
        for z, x, w, h in ((1.25, -2.92, 1.90, .60), (2.18, -3.02, 1.62, .50), (2.19, -3.02, 1.57, .455), (2.225, -3.025, 1.57, .455), (2.235, -3.03, 1.62, .50),
                           (2.72, -3.2, 1.20, .41), (2.86, -3.23, 1.08, .36), (2.915, -3.24, .98, .29), (2.935, -3.24, .86, .20)):
            q = outline(w, h, h * .46, 4)
            rows.append(np.c_[q + [x, 1.98 + .16 * (z - 1.88)], np.full(len(q), s * z)])
        m.skin(H, [(1, CREAM), (4, GUTTER), (8, OLIVE)], rows, s, True)
        m.box("emit_lamp_a", MINT, (-3.24, 2.15, s * 2.93), (.62, .15, .10), .072, steps=3)
        for x, z in ((-2.6, 1.95), (-3.4, 1.95)):
            m.stud(H, A([x, 1.98 + .16 * (z - 1.88) + .262, s * z]), Y, .055, .035, sides=8)
        # The pylon out to the pod.
        m.oval(H, OLIVE, (-3.72, 3.09, s * 1.42), (.62, .66, .68), .5, .6, (0, .66, s * .75), lat=8, lon=20)
    p = skin_at(A([[-3.40, 6.0, 0.0]]))[0]
    m.pin(H, IRON, p + Y * .02, Y, .30, .16, 18)
    m.pin(H, RUBBER, p + Y * .10, Y, .235, .08, 18)
    m.oval("emit_lamp_b", "#FF7A48", p + Y * .22, (.20, .19, .20), .8, lat=6, lon=16)


def pods(m):
    for s in (-1, 1):
        name = "_a" if s > 0 else "_b"
        part, light = "pod" + name, "emit_thruster" + name
        c = A([-4.355, 3.39, 1.88 * s])
        axis = unit(A([-.45, 0, .9 * s]))
        rot = rotation_to(axis)
        seam = np.arange(4) * pi / 2 + pi / 4
        angles = np.unique(np.concatenate([np.arange(32) * tau / 32] + [seam + d for d in (-.055, -.022, .022, .055)]).round(6))

        def shell_of(color, prof, cuts=True, wear=()):
            pr = A(prof, float)
            d = np.gradient(pr, axis=0)
            near = np.min(np.abs((angles[:, None] - seam + pi) % tau - pi), 1) if cuts else np.ones(len(angles))
            notch = .05 * (near < .03)
            big = np.clip((pr[:, 0] - .30) / .3, 0, 1)[:, None]
            r = pr[:, :1] - notch * big
            ca, sa = np.cos(angles), np.sin(angles)
            pos = np.stack([r * ca, np.repeat(pr[:, 1:], len(angles), 1), r * sa], -1)
            nor = unit(np.stack([d[:, 1:] * ca, np.repeat(-d[:, :1], len(angles), 1), d[:, 1:] * sa], -1) + 1e-9)
            pos, nor = pos.reshape(-1, 3) @ rot.T + c, nor.reshape(-1, 3) @ rot.T
            rub = np.zeros(len(pr))
            for i in wear:
                rub[i] = 1
            col = weather(pos, nor, np.repeat(rgb(color)[None], len(pos), 0), np.repeat(rub, len(angles)))
            dark = (notch * big / .05).ravel()
            m.add(part, color, (pos, nor, _strips(len(pr), len(angles))), mix(col, rgb(GUTTER), .75 * dark))
        shell_of(CREAM, [(0, -1.04), (.20, -1.035), (.40, -1.01), (.62, -.91), (.81, -.72), (.92, -.49), (.97, -.25), (.975, -.05), (.965, -.02), (.93, -.0)], wear=(8,))
        shell_of(OLIVE, [(.93, .0), (.985, .02), (1.0, .05), (1.005, .30), (.995, .60), (.965, .74), (.92, .815), (.86, .845), (.80, .835), (.765, .80)], wear=(2, 6, 7))
        # The bell goes in deep; petals stand up from it, brighter towards the middle.
        shell_of(MOSS, [(.765, .80), (.745, .74), (.735, .62), (.72, .52)], False)
        petals = 14
        for i in range(petals):
            a0 = (i + .5) * tau / petals
            half = tau / petals * .40
            for (r0, h0, r1, h1), color in (((.70, .56, .43, .26), TEAL), ((.43, .26, .16, .12), "#8FFBE6")):
                g = []
                for r, h, k in ((r0, h0, 1.0), ((r0 + r1) / 2, (h0 + h1) / 2 + .02, 1.02), (r1, h1, 1.0)):
                    for q, up in ((-1, -.05), (-.55, .035), (.55, .035), (1, -.05)):
                        a = a0 + q * half * k
                        g.append((r * cos(a), h + up, r * sin(a)))
                g = A(g)
                f = []
                for u in range(2):
                    for v in range(3):
                        b = u * 4 + v
                        f += [(b, b + 1, b + 5), (b, b + 5, b + 4)]
                m.add(light, color, (g @ rot.T + c, np.tile(axis, (len(g), 1)), f))
        m.add(light, "#127C74", _turned([(.74, .52), (.42, .20), (.14, .06), (0, .05)], 28, c, axis))
        m.add(light, "#DFFFF6", _turned([(.19, .08), (.17, .16), (.10, .21), (0, .225)], 16, c, axis))
        m.add("emit_flame" + name, "#E8FFF6", _turned([(.42, .8), (.53, 1.), (.55, 1.22), (.49, 1.46)], 20, c, axis))
        m.add("emit_flame" + name, TEAL, _turned([(.49, 1.46), (.38, 1.75), (.23, 2.05), (.1, 2.24), (0, 2.31)], 20, c, axis))
        for a in np.arange(4) * pi / 2:
            d = rot @ A([cos(a), 0, sin(a)])
            m.stud(part, c + d * .995 + axis * .32, d, .085, .055)


# --- The level on the roof ---------------------------------------------------------------------

def level(m):
    angle = -pi / 60
    # Rolled a little towards the door's side, so that the vial looks up at who is looking down.
    roll = pi / 11
    rot = (A([[cos(angle), -sin(angle), 0], [sin(angle), cos(angle), 0], Z])
           @ A([X, [0, cos(roll), sin(roll)], [0, -sin(roll), cos(roll)]]))
    mid = A([-.23, 4.74, -.1])
    at = lambda q: mid + rot @ A(q, float)
    turned = lambda col, p, size, r=.09, b=.05, steps=3, rounds=2, part=L: m.box(part, col, at(p), size, r, b, rot, steps=steps, roll=rounds)
    turned(GOLD, (0, 0, -.12), (5.0, .80, .58))
    m.deck(L, IRON, (-.23, 4.36, .06), (4.5, .40, .52), .1, .04)  # the bed it lies in
    # The front face: a frame round a long slot with the vial in it.
    w, h, r = 5.0, .80, .09
    x0, W, HH = -.12, 3.72, .54
    rows = []
    n = (4, 14, 2)
    for (ww, hh, rr, cx, z) in ((w, h, r, 0, .10), (w, h, r, 0, .355), (w - .03, h - .03, r - .015, 0, .39), (w - .10, h - .10, .05, 0, .41),
                                (W + .10, HH + .10, .30, x0, .41), (W + .03, HH + .03, .28, x0, .395), (W, HH, .265, x0, .36), (W, HH, .265, x0, .16)):
        q = outline(ww, hh, rr, *n)
        rows.append(A([at((a + cx, b, z)) for a, b in q]))
    g = A(rows)
    lean = A([(1, 0), (1, .1), (.7, .7), (.1, 1), (.0, 1), (-.7, .7), (-1, .1), (-1, 0)], float)
    out = []
    for i, (ww, hh, rr, cx, z) in enumerate([(w, h, r, 0, 0)] * 4 + [(W, HH, .265, x0, 0)] * 4):
        q = outline(ww, hh, rr, *n)
        d = outline(ww + .02, hh + .02, rr + .01, *n) - q
        out.append(np.c_[unit(d) * lean[i, 0], np.full(len(d), lean[i, 1])] @ rot.T)
    pos, nor = g.reshape(-1, 3), unit(A(out).reshape(-1, 3))
    k = g.shape[1]
    base = np.repeat(rgb(GOLD)[None], len(pos), 0)
    col = weather(pos, nor, base, np.repeat(A([0, 0, 1, .4, .1, .9, .1, 0]), k))
    col[6 * k:] *= .72
    m.add(L, GOLD, (pos, nor, _strips(len(g), k)), col)
    turned("#35521D", (x0, 0, .11), (W + .1, HH + .06, .10), .2, .02, 3, 1)
    for s in (-1, 1):
        turned(RUBBER, (2.62 * s, 0, 0), (.36, .90, .92), .15, .09, 4, 3)
        turned("#4B4350", (2.42 * s, 0, 0), (.05, .84, .86), .10, .015, 3, 1)
        turned("#C98320", (1.86 * s, 0, -.12), (.03, .815, .60), .09, .01, 3, 1)
    vial = at((0, .0, .20))
    axis = rot @ X
    # The vial: lime, paler along its upper side, brighter where the light gathers at the ends.
    sides = 20
    prof = [(0, -1.86), (.13, -1.84), (.22, -1.76), (.262, -1.62), (.268, -1.45), (.268, 0), (.268, 1.25), (.262, 1.40), (.22, 1.54), (.13, 1.62), (0, 1.64)]
    p, nn, f = _turned(prof, sides, vial, axis)
    f = A(f)
    tall = nn[f].mean(1) @ unit(rot @ (Y + .3 * Z))
    m.add("emit_vial", "#A4E32A", (p, nn, f[(tall <= .72)]))
    m.add("emit_vial", "#D3F768", (p, nn, f[(tall > .72)]))
    for s in (-1, 1):
        m.add(L, RUBBER, _turned([(.25, -.05), (.281, -.05), (.291, -.036), (.291, .036), (.281, .05), (.25, .05)], 20, vial + s * .17 * axis, axis), plain=True)
    first.bubble(m, vial - 1.018 * axis, axis, rot @ Y)
    straps(m, at)


def straps(m, at):
    for x in (-2.12, 2.02):
        # A saddle under the beam, down to the roof.
        foot = at((x, -.42, 0))
        low = float(roof(foot[0], .54)) - .08
        m.deck(L, IRON, (foot[0], (foot[1] + low) / 2, -.1), (.50, foot[1] - low + .10, .80), .1, .04)
        path = [at((x, y, z)) for y, z in ((-.33, -.455), (.20, -.455), (.35, -.45), (.415, -.415), (.45, -.34), (.455, 0), (.455, .30), (.44, .40), (.40, .45), (.33, .465), (.0, .465), (-.33, .465))]
        for s in (-1, 1):
            tail = []
            for z in ((.50, .58, .68, .80, .94, 1.08, 1.22, 1.36, 1.46) if s > 0 else (.66, .78, .92, 1.08, 1.24, 1.38)):
                tail.append((foot[0], float(roof(foot[0], s * z)) + .075 + max(0, .68 - z) ** 2 * 2.4, s * z))
            path = tail[::-1] + path if s < 0 else path + tail
        path = A(path, float)
        wide, thick = .40, .10
        rows = []
        for p, t in zip(path, unit(np.gradient(path, axis=0))):
            q = outline(wide, thick, .045, 1, 3, 1)
            rows.append(p + q[:, :1] * X + q[:, 1:] * np.cross(t, X))
        g = A(rows)
        k = g.shape[1]
        flat = np.tile(np.abs(outline(wide, thick, .045, 1, 3, 1)[:, 0]) / (wide / 2), len(g))
        # Edges rubbed pale, the middle dark and creased.
        light = .80 + .42 * smooth((flat - .62) / .25) + .05 * np.sin(np.repeat(np.arange(len(g)), k) * 2.1)
        base = mix(rgb(LEATHER), rgb(STRAP), smooth((flat - .5) / .4))
        edge = unit(np.roll(g, -1, 1) - g)
        along = unit(np.gradient(g, axis=0))
        n = unit(np.cross(edge + np.roll(edge, 1, 1), along))
        m.add(L, LEATHER, (g.reshape(-1, 3), n.reshape(-1, 3), caps(len(g), k)), base * light[:, None])
        for s in (-1, 1):
            z = .90
            slope = unit(A([0, float(roof(foot[0], s * 1.0) - roof(foot[0], s * .75)), .25 * s]))
            up = unit(np.cross(slope, X) * (1 if np.cross(slope, X)[1] > 0 else -1))
            b = A([foot[0], float(roof(foot[0], s * z)), s * z]) + up * .145
            for q in (-1, 1):
                m.pin(L, STEEL, b + q * .245 * X, slope, .042, .42, 6, .015)
                m.pin(L, STEEL, b + q * .185 * slope, X, .042, .52, 6, .015)
            m.pin(L, STEEL, b + up * .02, slope, .028, .36, 6, .01)
            tip = 1.30 if s > 0 else 1.24
            m.stud(L, A([foot[0], float(roof(foot[0], s * tip)) + .12, s * tip]), up, .085, .05)


def caps(rows, k):
    f = _strips(rows, k)
    for r in (0, rows - 1):
        f += [(r * k, r * k + i, r * k + i + 1) for i in range(1, k - 1)]
    return f


# --- The hold ----------------------------------------------------------------------------------

def crate(m, x, y, z, w=.86, h=.56, d=.74, body=OLIVE, part=C):
    """Boards in a frame of darker battens with a rivet at each corner."""
    batten = {LEAF: BATTEN, OLIVE: "#8E5A2C"}.get(body, "#8E5226" if part == C else "#A3622B")
    m.box(part, body, (x, y + h / 2, z), (w - .05, h - .04, d - .05), .05, .03, steps=1)
    b = .085
    for s in (-1, 1):
        m.box(part, batten, (x + s * (w - b) / 2, y + h / 2, z + d / 2 - .025), (b, h, .06), .025, .015, steps=1)
        m.box(part, batten, (x, y + h / 2 + s * (h - b) / 2, z + d / 2 - .025), (w - .02, b, .052), .025, .015, steps=1)
        m.box(part, batten, (x + s * (w - b) / 2, y + h - .02, z), (b, .05, d - .04), .02, .001, steps=1, roll=0)
        m.box(part, batten, (x + s * (w / 2 - .02), y + h / 2, z + d / 2 - b / 2), (.05, h, b), .02, .001, steps=1, roll=0)
        for q in (-1, 1):
            m.stud(part, A([x + s * (w - b) / 2, y + h / 2 + q * (h - b) / 2, z + d / 2 + .005]), Z, .027, .02, GOLD, 5)
    m.box(part, batten, (x, y + h - .02, z + d / 2 - .06), (w - .04, .05, b), .02, .001, steps=1, roll=0)
    m.box(part, {LEAF: "#355F22", OLIVE: MOSS}.get(body, "#8E5226" if part == C else "#B9772F"), (x, y + h * .5, z + d / 2 - .02), (w - .2, .018, .02), .008, .001, steps=1, roll=0)


def sack(m, x, y, z, k=1.0, part=C, seed=0):
    prof = A([(0, 0), (.24, 0), (.315, .06), (.345, .20), (.325, .38), (.25, .52), (.13, .585), (.115, .61), (.165, .69), (.175, .74), (.12, .75), (0, .72)]) * k
    sides = 18
    p, n, f = _turned(prof, sides, (0, 0, 0))
    a = np.arctan2(p[:, 2], p[:, 0])
    row = np.repeat(np.arange(len(prof)), sides)
    fold = np.where(row > 3, .05, .015) * np.sin(6 * a + seed)
    p[:, [0, 2]] *= (1 + fold * np.clip(row / 3, 0, 1))[:, None]
    m.add(part, CLOTH if part == C else TAN, (p + [x, y, z], n, f), (.94 + .8 * fold) * np.where((row == 6) | (row == 7), .7, 1))
    m.add(part, "#8E5A2C", _turned(A([(.12, .575), (.155, .585), (.155, .62), (.12, .63)]) * k, 12, (x, y, z)))


def basket(m, at, part=C):
    at = A(at, float)
    # Woven: the wall goes in and out against its neighbors above and below.
    sides, rows = 24, 8
    pos, nor, tint = [], [], []
    for j in range(rows):
        t = j / (rows - 1)
        for i in range(sides):
            a = tau * i / sides
            over = 1 if (i // 2 + j) % 2 else -1
            r = .30 + .11 * t ** .8 + .018 * over
            pos.append((r * cos(a), .46 * t, r * sin(a)))
            nor.append((cos(a), -.15, sin(a)))
            tint.append(1.08 if over > 0 else .72)
    m.add(part, "#C98A45", (A(pos) + at, unit(A(nor, float)), _strips(rows, sides)), tint)
    m.add(part, "#A86A30", first._ring(at + Y * .47, .405, .05, .045, 20, 6))
    m.add(part, "#5A3920", _turned([(.40, .40), (0, .40)], 14, at))
    for i in range(7):
        a = tau * i / 6
        p = at + ([.235 * cos(a), .50, .235 * sin(a)] if i < 6 else [0, .60, 0])
        col = "#E0301A" if i % 3 else "#C9200F"
        m.oval(part, col, p, (.135, .12, .135), .9, 1, lat=5, lon=9)
        m.oval(part, LEAF, p + [0, .115, 0], (.06, .025, .06), .9, 1, lat=3, lon=5)


def greens(m, at, r=.15, part=C):
    """A lettuce: a pale heart in a ruff of leaves."""
    at = A(at, float)
    lon = 14
    prof = A([(.25, 0), (.80, .10), (1.20, .55), (.80, .50), (.72, .95), (.30, .72)])
    pos, nor, col = [], [], []
    for j, (q, y) in enumerate(prof):
        for i in range(lon):
            a = tau * i / lon
            k = q * (1 + (.17 if (i + j // 3) % 2 else -.15) * (j > 1))
            pos.append((r * k * cos(a), r * (y + (.12 if i % 2 else 0) * (j > 1)), r * k * sin(a)))
            nor.append((cos(a), .2 + .35 * j, sin(a)))
            col.append(mix(rgb(LEAF), rgb(PALE), (0, .1, .75, .15, 1, .5)[j] * (1 if (i + j // 3) % 2 else .6)))
    m.add(part, LEAF, (A(pos) + at, unit(A(nor, float)), _strips(len(prof), lon)), A(col))
    m.oval(part, PALE, at + [0, r * .72, 0], (r * .36, r * .30, r * .36), .9, 1, lat=3, lon=7)


def tray(m, x, y, z, w=.86, h=.24, d=.74):
    """An open box of slats, heaped with greens."""
    for s in (-1, 1):
        m.box(C, BATTEN, (x, y + h / 2, z + s * (d / 2 - .03)), (w, h, .06), .03, .015, steps=1)
        m.box(C, BATTEN, (x + s * (w / 2 - .03), y + h / 2, z), (.06, h, d - .1), .02, .015, steps=1)
    m.box(C, "#5A3920", (x, y + h * .4, z), (w - .1, .04, d - .1), .015, .001, steps=1, roll=0)
    for i, (dx, dz) in enumerate(((-.22, .15), (.20, .17), (-.20, -.17), (.22, -.15))):
        greens(m, (x + dx, y + h * .62 + .02 * (i % 2), z + dz), .19)


def hold(m):
    """A room with ribs and boards, lit from its two lamps."""
    x0, x1, floor, back = -1.30, 2.50, .985, -.72
    prof = [(1.92, floor), (back + .10, floor), (back, floor + .10), (back, 2.35), (back + .10, 2.80), (back + .40, 3.16), (back + .85, 3.36), (1.95, 3.40)]
    xs = np.linspace(x0, x1, 14)
    fine = []
    for (z0, y0), (z1, y1) in zip(prof[:-1], prof[1:]):
        k = max(1, ceil(np.hypot(z1 - z0, y1 - y0) / .3))
        for i in range(k + 1):
            t = i / k
            fine.append((z0 + (z1 - z0) * t, y0 + (y1 - y0) * t, *unit(A([y1 - y0, -(z1 - z0)]))))
    fine = A(fine)
    # Inwards: from the wall towards the middle of the room.
    mid = A([.7, 2.2])
    turn = np.sign(((mid - fine[:, :2]) * fine[:, 2:]).sum(1))
    nor2 = fine[:, 2:] * turn[:, None]
    pos = A([[(x, y, z) for x in xs] for z, y in fine[:, :2]])
    nor = A([[(0, n[1], n[0]) for _ in xs] for n in nor2])
    g = np.arange(pos.shape[0] * pos.shape[1]).reshape(pos.shape[:2])
    a, b, c, d = g[:-1, :-1].ravel(), g[:-1, 1:].ravel(), g[1:, 1:].ravel(), g[1:, :-1].ravel()
    pos, nor = pos.reshape(-1, 3), nor.reshape(-1, 3)
    m.add(C, AMBER, (pos, nor, np.vstack([np.c_[a, b, c], np.c_[a, c, d]])), lit(pos, nor, AMBER))
    for x, s in ((x0, 1), (x1, -1)):
        zs, ys = np.meshgrid(np.linspace(back, 1.95, 9), np.linspace(floor, 3.4, 8))
        p = np.stack([np.full(zs.shape, x), ys, zs], -1).reshape(-1, 3)
        n = np.tile(s * X, (len(p), 1))
        g = np.arange(len(p)).reshape(zs.shape)
        a, b, c, d = g[:-1, :-1].ravel(), g[:-1, 1:].ravel(), g[1:, 1:].ravel(), g[1:, :-1].ravel()
        m.add(C, AMBER, (p, n, np.vstack([np.c_[a, b, c], np.c_[a, c, d]])), lit(p, n, AMBER))
    m.even |= {len(m.bits) - k for k in (1, 2, 3)}  # `lit` is the walls' shade: they are what the lamps shine on
    # Boards on the floor with two riveted bands across them.
    for i in range(6):
        z = back + .26 + i * .432
        for q, (cx, w) in enumerate((((x0 + .75 + (i % 2) * .5), 1.48 + (i % 2) * 1.0), (0, 0))):
            if not w:
                a = x0 + 1.5 + (i % 2) * 1.5
                cx, w = (a + x1) / 2, x1 - a
            m.box(C, PLANK if (i + q) % 2 else "#C98234", (cx, floor + .02, z), (w - .03, .06, .405), .025, .015, steps=1)
    for x in (-.42, 1.62):
        m.box(C, "#9A6428", (x, floor + .055, .62), (.15, .03, 2.55), .012, .01, steps=1)
        for z in (.2, .9, 1.6):
            m.stud(C, A([x, floor + .065, z]), Y, .035, .022, GOLD, 6)
    # Ribs up the wall and over.
    arch = [(back + .05, floor), (back + .05, 2.3), (back + .14, 2.76), (back + .43, 3.10), (back + .86, 3.30), (1.80, 3.33)]
    for x in (-.80, .60, 2.0):
        rows = []
        path = A([(x, y, z) for z, y in arch], float)
        for p, t in zip(path, unit(np.gradient(path, axis=0))):
            q = outline(.17, .12, .03, 1)
            rows.append(p + q[:, :1] * X + q[:, 1:] * np.cross(t, X))
        m.skin(C, "#C27A30", rows)
        for y in (1.5, 2.2):
            m.stud(C, A([x, y, back + .115]), Z, .035, .025, GOLD, 6)
    m.pin(C, "#E9B25A", (.6, 2.62, back + .16), X, .035, 3.7, 8)
    for x in (-.28, 1.46):
        m.box(C, "#9A6428", (x, 3.27, 1.12), (.98, .10, .34), .05, .03, steps=2)
        m.box("emit_cabin", "#FFE3A0", (x, 3.215, 1.12), (.84, .09, .22), .043, .03, steps=3)
        m.box(C, "#9A6428", (x, 3.02, 1.70), (.82, .13, .14), .05, .03, steps=2)
        m.box("emit_cabin", "#FFE3A0", (x, 2.985, 1.78), (.70, .085, .10), .04, .03, steps=3)
    # What it carries: crates by the tail, sacks, the basket, a shelf of jars, crates by the nose.
    f = floor + .05
    crate(m, -.62, f, 1.22, body=LEAF); tray(m, -.62, f + .56, 1.20); crate(m, -.60, f, .38, body=PLANK); crate(m, -.62, f + .56, .40, body=LEAF)
    crate(m, 2.02, f, .30, .80, .60, .74, LEAF); crate(m, 2.04, f, 1.30, .72, .50, .66, PLANK)
    sack(m, .16, f, .72, 1.16, seed=1); sack(m, .74, f, .56, 1.06, seed=3); sack(m, .30, f, 1.42, .80, seed=2)
    basket(m, (1.16, f, 1.36))
    m.box(C, "#B9742F", (1.02, 2.20, -.35), (1.72, .08, .60), .03, .02, steps=2)
    for x in (.35, 1.70):
        m.box(C, "#8E5A2C", (x, 2.07, -.42), (.07, .22, .42), .03, .02, steps=1)
    for x, col in ((.42, CLOTH), (.80, "#D8341C")):
        m.add(C, col, _turned([(0, 0), (.14, 0), (.165, .03), (.17, .20), (.14, .27), (.125, .28)], 14, (x, 2.24, -.24)))
        m.add(C, LEAF, _turned([(.135, .265), (.15, .275), (.15, .33), (.12, .35), (0, .352)], 14, (x, 2.24, -.24)))


HOLD_LAMPS = A([[-.28, 3.05, 1.15], [1.46, 3.05, 1.15]])


def lit(p, n, color):
    """The lamps' warmth painted on the walls: gold up high, deep in the low corners."""
    high = smooth((p[:, 1] - .95) / 1.9)
    col = mix(rgb("#8A4818"), rgb("#F2A438"), high)
    near = np.min([np.linalg.norm(p - q, axis=1) for q in HOLD_LAMPS], 0)
    return mix(col, rgb("#FFE092"), smooth((1.9 - near) / 1.5) * .85)


def lamplight(bit):
    """The same light on a thing in the hold. (Its material takes no light in the game.)"""
    pos, nor = bit[2], bit[3]
    light = .60 + .16 * np.clip(nor[:, 2], 0, 1)  # and some day by the door
    for q in HOLD_LAMPS:
        way = q - pos
        far = np.linalg.norm(way, axis=1)
        light = light + .55 * np.clip((nor * way).sum(1) / far, 0, 1) / (1 + (far / 2.2) ** 2)
    low = mix(rgb("#E2C2A0"), np.ones(3), smooth((pos[:, 1] - .9) / .9))
    bit[5] = np.clip(np.clip(bit[5], 0, 1) ** .85 * light[:, None] * low * A([1.06, 1.0, .90]), 0, 1)


def shuttle():
    m = Ship("env_shuttle")
    m.alone = {"door", "bubble", "lid_a", "lid_b", "pod_a", "pod_b"}
    for build in (under_skin, panels, window, chin, lamps, access_plate, frame, door, legs, fins, pods, level, hold):
        build(m)
    m.bake()
    for i, bit in enumerate(m.bits):
        if bit[0] == C and i not in m.even:
            lamplight(bit)
    return m


# --- Hats and dock -----------------------------------------------------------------------------

def hats():
    """The five hats of cute413, sat on the new roof and shaded."""
    first.CROWN = A([3.40, float(roof(3.40, .181)) + .03, .181])
    first.bow_top = roof
    m = Ship("env_shuttle_hats")
    for build in (first.hard_hat, first.disguise, first.saucepan, first.bobble_hat, first.sun_hat):
        build(m)
    m.alone = {b[0] for b in m.bits}
    m.bake(strength=.6)
    return m


def dock():
    """The step and the cargo of cute413, with the hold's own crates and sacks."""
    first.crate = lambda m, part, x, y, z, w, h, d: crate(m, x, y, z, w, h, d, part=part)
    first.sack = lambda m, part, x, y, z, size: sack(m, x, y, z, 1.15 * size, part)
    first.Hopper = Ship
    m = first.dock()
    first.Hopper = Hopper
    m.bake()
    return m


if __name__ == "__main__":
    for s, name in ((1, "_a"), (-1, "_b")):
        c, _, _, across = lamp(s)
        print("lid" + name, c.round(4), across.round(6))
    for model in (shuttle(), hats(), dock()):
        model.write()
