"""Farm lab and climate plant. Coordinates are 20 cm units, Y up, door towards -Z."""
import json
import struct
from math import cos, pi, sin, tau

import numpy as np

from cute_fill_plants import _strips, _turned
from cute_mesh_glb import MeshModel, rotation_to, sphere, superquadric, tube
from cute_structures import CREAM, INK, SAGE, TEAL, YELLOW, Shell, _lab
from voxlib import Model

CYAN, AMBER, DIAGNOSTIC = "#38E1C6", "#F5A623", "#1A7F8E"
FRONT = rotation_to((0, 0, -1))


def _oval(center, radii, profile=1, section=1, rot=None, lat=10, lon=24):
    """Snap the superquadric seam and poles before converting to float32."""
    p, n, f = superquadric(center, radii, profile, section, rot, lat, lon)
    axis = np.array([0, 1, 0]) if rot is None else rot[:, 1]
    for a in (p, n):
        a[lon::lon+1] = a[::lon+1]
    for row, sign in ((slice(0, lon+1), -1), (slice(-lon-1, None), 1)):
        n[row] = sign * axis
        p[row] = center + radii[1] * n[row]
    return p, n, f


def _ring(center, radius, width, height, sides, steps=12):
    """Turn a closed oval section with a common normal across the seam."""
    t = np.linspace(0, tau, steps+1)
    a = np.arange(sides) * tau / sides
    radial = np.column_stack((np.cos(a), np.zeros(sides), np.sin(a)))
    up = np.array([0, 1, 0])
    p = [center + (radius + width*cos(b))*radial + height*sin(b)*up for b in t]
    n = [cos(b)*radial / width + sin(b)*up / height for b in t]
    normals = np.vstack(n)
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    return np.vstack(p), normals, _strips(steps+1, sides)


def _foundation(s):
    # The outside kerb rises to the original canopy's equator at y=6.
    s.add("shell", CREAM, _turned([
        (21.7, .65), (23, .5), (23.75, .8), (23.92, 1.45), (23.92, 4.75),
        (23.78, 5.4), (23.3, 5.83), (22.6, 5.9), (22, 5.6), (21.7, 5),
        (21.7, .65)], 128))
    s.add("shell", SAGE, _ring((0, 1, 0), 23.35, 1.65, 1, 128))
    s.add("emit_base_ring", CYAN, _ring((0, 2.5, 0), 23.87, .4, .5, 128))
    s.add("floor", CREAM, _turned([(0, 0), (22.2, 0), (22.2, 1), (0, 1)], 96))
    s.add("floor", SAGE, _ring((0, .7, 0), 21.4, .9, .41, 96, 8))
    s.add("floor", SAGE, _ring((0, .97, 0), 5.5, .45, .16, 64, 8))
    for y in (1.5, 13.5):
        s.add("shell", SAGE, _oval((0, y, 0), (2.3, .66, 2.3), .55))
    s.add("emit_core", CYAN, _oval((0, 7.5, 0), (1, 5.5, 1), .36))


def _arch_body(radius, spring, bottom, front, back, roll):
    """Extrude a semicircular roof with a rolled lip around the face."""
    corners = [(0, spring, radius, 0, pi, 40),
               (-radius+roll, bottom+roll, roll, pi, 1.5*pi, 6),
               (radius-roll, bottom+roll, roll, 1.5*pi, tau, 6)]
    outline = [(x, y, r, cos(a), sin(a)) for x, y, r, start, end, steps in corners
               for a in np.linspace(start, end, steps+1)]
    positions, normals = [], []
    angles = np.linspace(0, pi/2, 7)
    for z, sign, arc in ((front, -1, angles), (back, 1, angles[::-1])):
        for a in arc:
            inset = roll*(1-sin(a))
            for x, y, r, dx, dy in outline:
                positions.append((x+(r-inset)*dx, y+(r-inset)*dy, z-sign*roll*(1-cos(a))))
                normals.append((sin(a)*dx, sin(a)*dy, sign*cos(a)))
    count = len(outline)
    faces = _strips(2*len(angles), count)
    last = len(positions)-count
    for start, z, sign in ((0, front, -1), (last, back, 1)):
        center = len(positions)
        positions.append((0, spring, z))
        normals.append((0, 0, sign))
        faces.extend((center, start+i, start+(i+1) % count) for i in range(count))
    return positions, normals, faces


def _porch(s):
    s.add("shell", SAGE, _oval((0, .56, -25.1), (9, .56, 4.9), .44, .48, lon=48))
    s.add("shell", CREAM, _arch_body(8, 7.25, .65, -28.1, -19.7, 1.55))
    s.add("shell", SAGE, _arch_body(5.65, 8, .95, -28.46, -27, .54))
    # Sweep the luminous arch in XZ so the tube frame can't twist at the shoulders.
    path = [(5.5, 0, 1.5)] + [(5.5*cos(t), 0, 8+5.5*sin(t))
                              for t in np.linspace(0, pi, 41)] + [(-5.5, 0, 1.5)]
    for p, n, f in tube(path, .5):
        s.add("emit_airlock_ring", CYAN, (p[:, [0, 2, 1]]+(0, 0, -28.5), n[:, [0, 2, 1]], f))

    s.add("porthole", INK, _oval((-.5, 6.5, -28.5), (3.5, .53, 3.5), .56, 1, FRONT, lon=48))
    s.add("porthole", TEAL, _oval((-.5, 6.5, -28.97), (2.5, .42, 2.5), .8, 1, FRONT, lon=48))
    s.add("shell", CREAM, _oval((.48, 7.65, -29.31), (.46, .1, .33), rot=FRONT, lat=6, lon=16))
    s.add("shell", YELLOW, _oval((3.88, 6.5, -28.55), (.39, 1.13, .43), .62))
    s.add("shell", YELLOW, _oval((0, 15.1, -26.05), (2.3, 1.4, 1.55), .62, .68))
    s.add("emit_status", AMBER, _oval((0, 15.5, -27.5), (1, .5, .5), .7, .65))


def _screen_frame(width, height):
    """A narrow open bezel so switched-off panels still show clear glass."""
    a = np.arange(32)*tau/32
    edge = np.column_stack((np.cos(a), np.zeros(32), np.sin(a)))
    outline = np.sign(edge) * np.abs(edge)**.47 * (width/2+.18, 0, height/2+.18)
    outward = np.sign(edge) * np.abs(edge)**1.53 / (width, 1, height)
    outward /= np.linalg.norm(outward, axis=1, keepdims=True)
    section = [outward*cos(t) + (0, sin(t), 0) for t in np.linspace(0, tau, 9)]
    return np.vstack([outline+.38*n for n in section]), np.vstack(section), np.array(_strips(9, 32))


def _screen(center, width, height, radius=22.45, frame=False):
    """Curve a soft-edged screen just inside the glass, tangent at its old centre."""
    up = np.array([0, 1, 0])
    normal = np.subtract(center, (0, 6, 0))
    normal /= np.linalg.norm(normal)
    right = np.cross(normal, up)
    right /= np.linalg.norm(right)
    basis = np.column_stack((right, normal, np.cross(right, normal)))
    if frame:
        p, n, f = _screen_frame(width, height)
    else:
        p, n, f = _oval((0, 0, 0), (width/2, .36, height/2), .52, .47, lat=8, lon=32)
    p[:, 1] += radius - (p[:, 0]**2+p[:, 2]**2)/(2*radius)
    n[:, [0, 2]] += n[:, 1:2]*p[:, [0, 2]]/radius
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return p @ basis.T + (0, 6, 0), n @ basis.T, f


def geodesic_lab():
    # With an empty voxel layer the original builder emits just the smooth
    # canopy, four cream ribs, equator collar and mast. Keep those verbatim.
    empty = Model("geodesic_lab")
    s = Shell(empty)
    _lab(s, empty, 0)
    s.add("emit_beacon", AMBER, sphere((0, 37, 0), 1))
    _foundation(s)
    _porch(s)
    # Each level lights a pair. The first pair shares the bay above the porch.
    s.add("shell", SAGE, _screen((0., 19.9, -17.6), 10.8, 11.2, 21.96))
    for level, center, w, h in (
        (1, (0., 17.5, -19.), 8.8, 3), (1, (0., 21.5, -16.), 8.5, 5),
        (2, (-11.34, 20.44, -13.02), 8, 8), (2, (11.09, 23.91, -8.14), 7, 8),
        (3, (.2, 13.85, 21.18), 9, 8.5), (3, (-4.33, 23.92, 13.05), 8, 7),
    ):
        if level > 1:
            s.add("shell", SAGE, _screen(center, w, h, 22.58, frame=True))
        s.add(f"emit_lab_l{level}", CYAN, _screen(center, w, h))
    return s


class _Chiller(MeshModel):
    """Use vertex tint on the cream surface for copper and amber accents.

    The old prop has just ink, sage and cream materials. Keep all three
    surfaces and leave both independent emissive materials untouched.
    """
    def __init__(self):
        super().__init__("dome_hvac_chiller")
        self.tints = []

    def enamel(self, shape, tint=(255, 255, 255)):
        self.add("prop", CREAM, shape)
        self.tints.append(bytes((*tint, 255))*len(shape[0]))

    def write_glb(self, path):
        super().write_glb(path)
        data = path.read_bytes()
        length, = struct.unpack_from("<I", data, 12)
        doc = json.loads(data[20:20+length])
        blob = data[28+length:]
        prop = next(m for m in doc["meshes"] if m["name"] == "prop")
        # Godot 4.7.2 only enables tint on the cream material if a preceding
        # surface also has COLOR_0. Give the other housing surfaces white.
        for prim in prop["primitives"]:
            attrs = prim["attributes"]
            count = doc["accessors"][attrs["POSITION"]]["count"]
            material = doc["materials"][prim["material"]]["name"]
            colors = b"".join(self.tints) if material == CREAM[1:] else b"\xff" * (4*count)
            assert len(colors) == 4*count
            attrs["COLOR_0"] = len(doc["accessors"])
            doc["accessors"].append(dict(bufferView=len(doc["bufferViews"]), componentType=5121,
                                         normalized=True, type="VEC4", count=count))
            doc["bufferViews"].append(dict(buffer=0, byteOffset=len(blob),
                                           byteLength=len(colors), target=34962))
            blob += colors
        doc["buffers"][0]["byteLength"] = len(blob)
        js = json.dumps(doc, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28+len(js)+len(blob), len(js), b"JSON")
                         + js + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def dome_hvac_chiller():
    s = _Chiller()
    cx = -.8
    s.add("prop", SAGE, _oval((cx, .85, .5), (4.2, .85, 3.5), .45, lon=40))
    s.enamel(_oval((cx, 4.13, .72), (3.8, 3.1, 3.25), .47, lat=12, lon=40))

    # Three rounded bars sink into a rolled grille rim.
    s.add("prop", INK, _oval((cx, 7.2, .72), (2.38, .2, 2.38), .5, lat=6, lon=32))
    s.add("prop", SAGE, _ring((cx, 7.32, .72), 2.31, .32, .37, 36, 8))
    for z in (-1.05, 0, 1.05):
        x = (2.29**2-z**2)**.5
        bar = [(cx+x*t, 7.53-.16*t*t, .72+z) for t in np.linspace(-1, 1, 5)]
        s.enamel(tube(bar, .185, 8)[0])
    s.add("prop", SAGE, _oval((cx, 7.63, .72), (.58, .37, .58), .65, lat=6, lon=16))

    # The chiller is turned 90 degrees on the farm. Put the copper return
    # on +X so the loop faces the camera, with both elbows buried in the tank.
    arch = [(3.55, 4.69+1.37*sin(t), 1.25-1.37*cos(t)) for t in np.linspace(0, pi, 15)]
    elbow = [(1.9, 2.91)] + [(2.7+.85*sin(t), 3.76-.85*cos(t)) for t in np.linspace(0, pi/2, 6)]
    path = [(x, y, -.12) for x, y in elbow] + arch + [(x, y, 2.62) for x, y in elbow[::-1]]
    # Use a diagonal reference so no tangent is parallel to tube's up axis.
    rot = rotation_to((1, 0, 1))
    p, n, f = tube(np.array(path) @ rot, .45, 8)[0]
    s.enamel((p @ rot.T, n @ rot.T, f), (223, 62, 27))
    for x, z in ((2.71, -.12), (2.16, 2.62)):
        s.add("prop", SAGE, _oval((x, 2.91, z), (.63, .36, .63), .56, 1,
                                  rotation_to((1, 0, 0)), 6, 12))

    # Soft faceplate with a warm bezel around the dimmer diagnostic.
    s.enamel(_oval((-.04, 5.38, -1.1), (3.59, 1.5, 1.42), .65, .72, FRONT, 8, 24))
    s.add("prop", INK, _oval((-.04, 5.44, -2.12), (3.36, .57, 1.12), .52, .72, FRONT, 8))
    s.enamel(_oval((-2, 5.5, -2.63), (.88, .17, .82), .6, 1, FRONT, 6, 16), (235, 124, 10))
    s.add("emit_diagnostic", DIAGNOSTIC, _oval((-2, 5.5, -2.5), (.59, .5, .52), .45, 1, FRONT, 8, 16))
    s.add("emit_status_bar", CYAN, _oval((1.5, 5.5, -2.5), (1.5, .5, .5), .58, .64, FRONT, 8, 20))
    return s


NEAR_LAB = {"geodesic_lab": geodesic_lab, "dome_hvac_chiller": dome_hvac_chiller}
