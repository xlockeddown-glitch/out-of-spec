"""Run python tools/voxgen/cute799_first_wheels.py. Units are 0.1 m, forward is -Z."""
import json
from pathlib import Path
import struct

from cute_mesh_glb import MeshModel, rotation_to, superquadric

OUT = Path(__file__).resolve().parents[2] / "assets/voxels_cute"
INK, RUBBER, OAT = "#393342", "#534552", "#FFEAC6"
MINT, TEAL, GOLD = "#89E0C6", "#208583", "#FFB543"
RED, JAM, BLUE = "#F46549", "#AC3843", "#487FA4"
X = rotation_to((1, 0, 0))


def parts(m: MeshModel, pivots: dict):
    def pad(part, paint, center, radii, roundness=.42):
        m.add(part, paint, superquadric(center, radii, .48, roundness, None, 6, 12))

    def roll(part, paint, center, radius, width):
        m.add(part, paint, superquadric(center, (radius, width, radius), .44, 1, X, 6, 16))

    def wheel(at, radius, width, paint):
        part = f"wheel_{len(pivots)}"
        pivots[part] = at
        roll(part, paint, (0, 0, 0), radius, width)
        roll(part, OAT, (0, 0, 0), radius * .63, width + .06)
        roll(part, INK, (0, 0, 0), radius * .29, width + .14)
        # A brass stud on each face makes the spin visible.
        for sign in (-1, 1):
            pad(part, JAM, (sign * (width + .06), .46 * radius, 0), (.05, .12, .12), 1)

    return pad, roll, wheel


def write(m: MeshModel, pivots: dict) -> None:
    # Meshes are built around their own axles so the game only turns the nodes.
    path = OUT / f"{m.name}.glb"
    m.write_glb(path)
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    for node in doc["nodes"]:
        if node["name"] in pivots:
            node["translation"] = pivots[node["name"]]
    data = json.dumps(doc, separators=(",", ":")).encode()
    data += b" " * (-len(data) % 4)
    path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, len(raw) + len(data) - size, len(data), 0x4E4F534A)
                     + data + raw[20 + size:])


def build(scooter: bool) -> None:
    m = MeshModel("kick_scooter" if scooter else "skateboard")
    pivots = {}

    pad, roll, wheel = parts(m, pivots)
    if scooter:
        wheel((0, 1.4, -5.4), 1.4, .58, INK)
        wheel((0, 1.4, 5.4), 1.4, .58, INK)
        pad("deck", TEAL, (0, 1.35, 0), (2.12, .46, 4.15))
        pad("deck", MINT, (0, 1.8, 0), (1.96, .2, 4.02))
        for sign in (-1, 1):
            pad("deck", TEAL, (sign * .92, 1.4, 4.22), (.25, .38, 1.54))
            pad("deck", GOLD, (sign * 2.08, 1.35, .45), (.08, .19, 1.92))
            pad("stem", TEAL, (sign * .92, 2.25, 0), (.25, 1.14, .44))
            roll("stem", RED, (sign * 3.5, 10.85, .55), .5, 1.2)
            roll("stem", JAM, (sign * 4.59, 10.85, .55), .54, .18)
        pivots["stem"] = (0, 0, -5.4)
        pad("deck", TEAL, (0, 2.35, -4.15), (.65, 1, 1.5))
        pad("deck", RED, (0, 2.99, 5.25), (.87, .23, 1.21))
        pad("stem", TEAL, (0, 3.27, 0), (1.15, .45, .5))
        pad("stem", OAT, (0, 7, .28), (.34, 3.99, .43), 1)
        pad("stem", MINT, (0, 4.86, .12), (.53, 1.98, .57), 1)
        pad("stem", GOLD, (0, 6.74, .14), (.58, .19, .6), 1)
        roll("stem", TEAL, (0, 10.85, .55), .32, 3)
        pad("stem", TEAL, (0, 10.77, .55), (.7, .64, .58))
        pad("stem", GOLD, (-1.65, 11.32, .55), (.52, .43, .52), 1)
    else:
        # Rolled nose and tail, maple ply along the edge and two grip patches.
        pad("deck", JAM, (0, 2.35, 0), (2.63, .37, 6.68))
        pad("deck", OAT, (0, 2.56, 0), (2.65, .19, 6.69))
        pad("deck", RED, (0, 2.76, 0), (2.64, .18, 6.68))
        for end in (-1, 1):
            z = 4.05 * end
            pad("deck", RED, (0, 2.94, end * 6.06), (2.52, .33, 1.08), .68)
            pad("deck", RUBBER, (0, 2.94, end * 2.65), (2.31, .06, 1.96))
            pad("deck", BLUE, (0, 1.87, z), (1.37, .45, .68))
            roll("deck", INK, (0, 1.1, z), .31, 2.23)
            for side in (-1, 1):
                wheel((side * 2.18, 1.1, z), 1.1, .66, GOLD if side == end == -1 else TEAL)
                pad("deck", GOLD, (side * 2.58, 2.42, end * 2.35), (.13, .27, .36))
        pad("deck", OAT, (0, 2.94, 0), (1.02, .06, .59), 1)
        pad("deck", GOLD, (0, 1.97, 0), (1.38, .12, 1.38), 1)
        pad("deck", RED, (0, 1.89, 0), (2.08, .12, .26))

    write(m, pivots)


if __name__ == "__main__":
    build(False)
    build(True)
