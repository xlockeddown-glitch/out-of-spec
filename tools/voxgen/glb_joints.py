"""Moves a finished cute GLB's nodes onto their joints and turns voxel units into meters.

A generator models each part around a pivot in voxel units (1 = 0.2 m) and stores the pivot
as the node's translation. The game hangs the parts on joints and measures their bounds, so
it wants plain meters, and some joints elsewhere: pass those as {node name: (x, y, z)} in
voxel units from the model's origin, or "center" for the middle of the part's own bounds.
"""
from __future__ import annotations

import json
import struct
from pathlib import Path

import numpy as np

VOXEL_M = 0.2


def _read(path: Path) -> tuple[dict, bytearray]:
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + size]), bytearray(raw[20 + size + 8:])


def _write(path: Path, doc: dict, blob: bytearray) -> None:
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + 8 + len(blob))
                     + struct.pack("<II", len(text), 0x4E4F534A) + text
                     + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def lift(path: Path, parts: dict[str, dict[str, float]]) -> None:
    """Gives some colours of some parts a little light of their own: {node: {"FFB784": 0.3}}.

    For a face that sits in the shadow of a hood. The same colour elsewhere stays as it was.
    """
    doc, blob = _read(path)
    for node in doc["nodes"]:
        for shape in doc["meshes"][node["mesh"]]["primitives"] if node.get("name") in parts else []:
            look = doc["materials"][shape["material"]]
            share = parts[node["name"]].get(look["name"])
            if share is None:
                continue
            base = look["pbrMetallicRoughness"]["baseColorFactor"][:3]
            shape["material"] = len(doc["materials"])
            doc["materials"].append({**look, "name": f"{look['name']}_lifted",
                                     "emissiveFactor": [round(c * share, 6) for c in base]})
    _write(path, doc, blob)


def rejoint(path: Path, pivots: dict[str, tuple[float, float, float] | str] | None = None) -> None:
    doc, blob = _read(path)
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        spots = sorted({p["attributes"]["POSITION"] for p in doc["meshes"][node["mesh"]]["primitives"]})
        old = np.array(node.get("translation", (0.0, 0.0, 0.0)))
        new = (pivots or {}).get(node["name"], old)
        if isinstance(new, str):
            low = np.min([doc["accessors"][i]["min"] for i in spots], axis=0)
            high = np.max([doc["accessors"][i]["max"] for i in spots], axis=0)
            new = old + (low + high) / 2.0
        new = np.array(new, dtype=float)
        for i in spots:
            accessor = doc["accessors"][i]
            view = doc["bufferViews"][accessor["bufferView"]]
            at = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
            points = np.frombuffer(bytes(blob[at:at + accessor["count"] * 12]), "<f4").reshape(-1, 3)
            moved = ((points + old - new) * VOXEL_M).astype("<f4")
            blob[at:at + accessor["count"] * 12] = moved.tobytes()
            accessor["min"] = [float(v) for v in moved.min(axis=0)]
            accessor["max"] = [float(v) for v in moved.max(axis=0)]
        node["translation"] = [round(float(v) * VOXEL_M, 6) for v in new]
    _write(path, doc, blob)
