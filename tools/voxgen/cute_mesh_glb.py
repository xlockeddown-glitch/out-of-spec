"""Smooth-mesh models written as .glb, with the same node and material layout as voxlib.

voxlib.write_glb only takes voxel boxes. The cute rover needs round shells, so this
builds parametric shapes (superquadrics, tubes) with smooth normals and writes them
the way voxlib does: one child node per part, one primitive per colour, plain
colour materials (emit_* parts get an emissive factor), so ModelSlot.apply_emission
and set_part_visible treat the result like any voxel model.

Units are voxel units (ModelSlot.model_scale turns them into meters), x right,
y up, front of the model at -Z.
"""
from __future__ import annotations

import json
import math
import struct
from pathlib import Path

import numpy as np

from voxlib import GLASS_ALPHA, _srgb_to_linear, hex_rgb


def _spow(base: np.ndarray, exponent: float) -> np.ndarray:
    return np.sign(base) * np.abs(base) ** exponent


def rotation_to(axis: tuple[float, float, float]) -> np.ndarray:
    """Matrix turning +Y onto `axis` (shortest arc)."""
    a = np.array([0.0, 1.0, 0.0])
    b = np.array(axis, dtype=float)
    b /= np.linalg.norm(b)
    v = np.cross(a, b)
    c = float(np.dot(a, b))
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3) if c > 0 else np.diag([1.0, -1.0, -1.0])
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k * (1.0 / (1.0 + c))


Y_TO_X = np.array([[0.0, 1.0, 0.0], [-1.0, 0.0, 0.0], [0.0, 0.0, 1.0]])


def superquadric(center, radii, e1: float = 1.0, e2: float = 1.0, rot: np.ndarray | None = None,
                 lat: int = 24, lon: int = 40):
    """Superellipsoid around +Y. e1 shapes the profile along Y, e2 the cross-section
    in XZ (1 = round, small = boxy). Returns positions, normals, triangle indices."""
    rx, ry, rz = radii
    eta = np.linspace(-math.pi / 2, math.pi / 2, lat + 1)
    omega = np.linspace(-math.pi, math.pi, lon + 1)
    ee, oo = np.meshgrid(eta, omega, indexing="ij")
    ce, se = np.cos(ee), np.sin(ee)
    co, so = np.cos(oo), np.sin(oo)
    x = rx * _spow(ce, e1) * _spow(co, e2)
    y = ry * _spow(se, e1)
    z = rz * _spow(ce, e1) * _spow(so, e2)
    # Normal of a superellipsoid: same parametrisation with 2 - e exponents over the radii.
    nx = _spow(ce, 2 - e1) * _spow(co, 2 - e2) / rx
    ny = _spow(se, 2 - e1) / ry
    nz = _spow(ce, 2 - e1) * _spow(so, 2 - e2) / rz
    pos = np.stack([x, y, z], -1).reshape(-1, 3)
    nor = np.stack([nx, ny, nz], -1).reshape(-1, 3)
    # Poles: the formula collapses to zero length; point straight along the axis.
    length = np.linalg.norm(nor, axis=1)
    pole = length < 1e-9
    nor[pole] = np.c_[np.zeros(pole.sum()), np.sign(pos[pole, 1]), np.zeros(pole.sum())]
    nor /= np.linalg.norm(nor, axis=1, keepdims=True)
    idx = []
    cols = lon + 1
    for i in range(lat):
        for j in range(lon):
            a, b = i * cols + j, i * cols + j + 1
            c, d = (i + 1) * cols + j + 1, (i + 1) * cols + j
            idx += [(a, b, c), (a, c, d)]
    if rot is not None:
        pos = pos @ rot.T
        nor = nor @ rot.T
    return pos + np.array(center, dtype=float), nor, np.array(idx)


def sphere(center, radius: float, lat: int = 16, lon: int = 24):
    return superquadric(center, (radius, radius, radius), 1.0, 1.0, None, lat, lon)


def tube(points, radius: float, sides: int = 12):
    """Round tube along a polyline, closed with half-sphere caps."""
    pts = np.array(points, dtype=float)
    tangents = np.gradient(pts, axis=0)
    tangents /= np.linalg.norm(tangents, axis=1, keepdims=True)
    ref = np.array([0.0, 1.0, 0.0])
    if abs(np.dot(ref, tangents[0])) > 0.9:
        ref = np.array([1.0, 0.0, 0.0])
    pos, nor = [], []
    for p, t in zip(pts, tangents):
        side = np.cross(t, ref)
        side /= np.linalg.norm(side)
        up = np.cross(side, t)
        for k in range(sides + 1):
            a = 2 * math.pi * k / sides
            n = side * math.cos(a) + up * math.sin(a)
            pos.append(p + n * radius)
            nor.append(n)
    idx = []
    cols = sides + 1
    for i in range(len(pts) - 1):
        for k in range(sides):
            a, b = i * cols + k, i * cols + k + 1
            c, d = (i + 1) * cols + k + 1, (i + 1) * cols + k
            idx += [(a, b, c), (a, c, d)]
    shapes = [(np.array(pos), np.array(nor), np.array(idx))]
    for end in (pts[0], pts[-1]):
        shapes.append(sphere(end, radius, max(4, sides // 2), sides))
    return shapes


class MeshModel:
    """Parts of coloured smooth meshes; part names follow voxlib (emit_* glows)."""

    def __init__(self, name: str, offset: tuple[float, float, float] = (0.0, 0.0, 0.0)):
        self.name = name
        self.offset = offset
        self.glass_parts: set[str] = set()
        self.roughness: dict[str, float] = {}
        # part -> colour -> [positions, normals, indices] chunks
        self.parts: dict[str, dict[str, list]] = {}

    def add(self, part: str, color: str, shape) -> None:
        """Add (positions, normals, indices), or a list of them. Each triangle is
        wound counter-clockwise seen from the side its vertex normals point to."""
        shapes = shape if isinstance(shape, list) else [shape]
        for pos, nor, idx in shapes:
            pos = np.asarray(pos, dtype=float)
            nor = np.asarray(nor, dtype=float)
            idx = np.asarray(idx, dtype=np.int64).reshape(-1, 3)
            tri = pos[idx]
            face = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            area = np.linalg.norm(face, axis=1)
            idx = idx[area > 1e-10]
            face = face[area > 1e-10]
            flip = np.sum(face * nor[idx].sum(axis=1), axis=1) < 0
            idx[flip] = idx[flip][:, [0, 2, 1]]
            self.parts.setdefault(part, {}).setdefault(color.upper(), []).append((pos, nor, idx))

    def merged(self, part: str, color: str):
        pos, nor, idx = [], [], []
        base = 0
        for p, n, i in self.parts[part][color]:
            pos.append(p)
            nor.append(n)
            idx.append(i + base)
            base += len(p)
        return np.concatenate(pos), np.concatenate(nor), np.concatenate(idx)

    def bounds(self) -> tuple[np.ndarray, np.ndarray]:
        allp = np.concatenate([p for colors in self.parts.values() for chunks in colors.values()
                               for p, _, _ in chunks]) + np.array(self.offset)
        return allp.min(0), allp.max(0)

    def write_glb(self, path: Path) -> None:
        gltf: dict = {
            "asset": {"version": "2.0", "generator": "out-of-spec voxgen (mesh)"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"name": self.name, "children": []}],
            "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": [],
        }
        blob = bytearray()
        material_index: dict[tuple[str, bool, bool], int] = {}

        def add_view(data: bytes, target: int) -> int:
            while len(blob) % 4:
                blob.append(0)
            gltf["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
            blob.extend(data)
            return len(gltf["bufferViews"]) - 1

        def material(color: str, emit: bool, glass: bool) -> int:
            # Same material layout as voxlib.Model.write_glb.
            key = (color, emit, glass)
            if key in material_index:
                return material_index[key]
            r, g, b = (v / 255.0 for v in hex_rgb(color))
            lin = [_srgb_to_linear(r), _srgb_to_linear(g), _srgb_to_linear(b)]
            mat: dict = {
                "name": ("emit_" if emit else "") + color.lstrip("#"),
                "pbrMetallicRoughness": {"baseColorFactor": lin + [GLASS_ALPHA if glass else 1.0],
                                         "metallicFactor": 0.0, "roughnessFactor": 0.1 if glass else 0.85},
            }
            if color in self.roughness:
                mat["pbrMetallicRoughness"]["roughnessFactor"] = self.roughness[color]
            if glass:
                mat["alphaMode"] = "BLEND"
                mat["doubleSided"] = True
            if emit:
                mat["emissiveFactor"] = lin
            gltf["materials"].append(mat)
            material_index[key] = len(gltf["materials"]) - 1
            return material_index[key]

        for part in sorted(self.parts):
            prims = []
            for color in sorted(self.parts[part]):
                pos, nor, idx = self.merged(part, color)
                p = (pos + np.array(self.offset)).astype(np.float32)
                n = nor.astype(np.float32)
                ind = idx.astype(np.uint32).reshape(-1)
                pv = add_view(p.tobytes(), 34962)
                gltf["accessors"].append({"bufferView": pv, "componentType": 5126, "count": len(p), "type": "VEC3",
                                          "min": p.min(0).tolist(), "max": p.max(0).tolist()})
                pa = len(gltf["accessors"]) - 1
                nv = add_view(n.tobytes(), 34962)
                gltf["accessors"].append({"bufferView": nv, "componentType": 5126, "count": len(n), "type": "VEC3"})
                na = len(gltf["accessors"]) - 1
                iv = add_view(ind.tobytes(), 34963)
                gltf["accessors"].append({"bufferView": iv, "componentType": 5125, "count": len(ind), "type": "SCALAR"})
                ia = len(gltf["accessors"]) - 1
                prims.append({"attributes": {"POSITION": pa, "NORMAL": na}, "indices": ia,
                              "material": material(color, part.startswith("emit_"), part in self.glass_parts)})
            gltf["meshes"].append({"name": part, "primitives": prims})
            gltf["nodes"].append({"name": part, "mesh": len(gltf["meshes"]) - 1})
            gltf["nodes"][0]["children"].append(len(gltf["nodes"]) - 1)

        while len(blob) % 4:
            blob.append(0)
        gltf["buffers"].append({"byteLength": len(blob)})
        js = json.dumps(gltf, separators=(",", ":")).encode()
        js += b" " * ((4 - len(js) % 4) % 4)
        out = bytearray()
        out += struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
        out += struct.pack("<II", len(js), 0x4E4F534A) + js
        out += struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
        path.write_bytes(bytes(out))
