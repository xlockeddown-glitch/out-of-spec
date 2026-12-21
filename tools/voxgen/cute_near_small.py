"""Metre-scale canyon and aquifer landmarks and one-surface MultiMesh scatter."""
from __future__ import annotations

import json
import struct
from math import cos, sin, tau
from pathlib import Path

import numpy as np

from cute_fill_plants import Garden, _strips, _turned
from cute_mesh_glb import rotation_to, superquadric, tube
from cute_nature import (CLAY, CREAM, DEEP_TEAL, ICE_LIGHT, ORANGE, ROCK_LIGHT,
                         SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, SOIL_TOP)
from voxlib import _srgb_to_linear, hex_rgb


class Small(Garden):
    """Use Garden's rounded MeshModel shapes, baking the paint into COLOR_0."""

    def write_glb(self, path: Path) -> None:
        vertices, triangles = [], []
        base = 0
        for part, colors in self.parts.items():
            for color in colors:
                p, n, i = self.merged(part, color)
                rgb = [_srgb_to_linear(c / 255) for c in hex_rgb(color)]
                vertices.append(np.column_stack((p + self.offset, n, np.tile(rgb, (len(p), 1)))))
                triangles.append(i + base)
                base += len(p)

        # Weld repeated pole and seam vertices, keeping different paints separate.
        data = np.vstack(vertices)
        data[np.abs(data) < 1e-9] = 0
        v, inverse = np.unique(data.astype("<f4"), axis=0, return_inverse=True)
        assert len(v) <= 65535, "too many points for 16-bit indices"
        indices = inverse.ravel()[np.vstack(triangles)].astype("<u2")
        blob = bytearray()
        views, accessors = [], []

        def append(data, kind):
            index = kind == "SCALAR"
            views.append(dict(buffer=0, byteOffset=len(blob), byteLength=data.nbytes,
                              target=34963 if index else 34962))
            blob.extend(data.tobytes())
            accessors.append(dict(bufferView=len(views)-1, componentType=5123 if index else 5126,
                                  count=len(data), type=kind))

        append(v[:, :3], "VEC3")
        accessors[0].update(min=v[:, :3].min(0).tolist(), max=v[:, :3].max(0).tolist())
        append(v[:, 3:6], "VEC3")
        append(v[:, 6:], "VEC3")
        append(indices.ravel(), "SCALAR")
        primitive = dict(attributes=dict(POSITION=0, NORMAL=1, COLOR_0=2), indices=3, material=0)
        doc = dict(asset=dict(version="2.0", generator="out-of-spec voxgen"),
                   scene=0, scenes=[dict(nodes=[0])],
                   nodes=[dict(name=self.name, children=[1]), dict(name="body", mesh=0)],
                   meshes=[dict(name=self.name, primitives=[primitive])],
                   materials=[dict(pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.85))],
                   accessors=accessors, bufferViews=views, buffers=[dict(byteLength=len(blob))])
        header = json.dumps(doc, separators=(",", ":")).encode()
        header += b" " * (-len(header) % 4)
        blob.extend(b"\0" * (-len(blob) % 4))
        path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28+len(header)+len(blob),
                                     len(header), b"JSON") + header
                         + struct.pack("<I4s", len(blob), b"BIN\0") + blob)

    def bands(self, profile, sides, runs, origin=(0, 0, 0), axis=(0, 1, 0)):
        """Continuous surface of revolution. Paint runs end at the given ring."""
        p, n, _ = _turned(profile, sides, origin, axis)
        start = 0
        for end, color in runs:
            rows = slice(start*sides, (end+1)*sides)
            self.paint(color, (p[rows], n[rows], _strips(end-start+1, sides)))
            start = end

    def cord(self, color, points, radius):
        p, n, i = tube(points, radius, 8)[0]
        self.paint(color, (p, n, i))
        # Reuse the tube's frame at each end so the octagons meet exactly.
        for ring, end, adjacent in ((n[:8], points[0], points[1]), (n[-9:-1], points[-1], points[-2])):
            axis = np.subtract(end, adjacent)
            axis /= np.linalg.norm(axis)
            cap = np.vstack((ring, (ring + axis) / 2**.5, np.tile(axis, (8, 1))))
            self.paint(color, (end + radius*cap, cap, _strips(3, 8)))


def banded_post():
    s = Small("cute_banded_post")
    for color, x, y, z, radius, height, lean, profile in (
        ("#D77054", 0, .414, 0, .31, .414, 0, .46),
        ("#C69F9C", -.013, 1.14, .012, .297, .407, .04, .52),
        ("#F2AE55", .009, 1.86, -.013, .299, .403, -.043, .51),
        (CREAM, -.007, 2.585, .008, .296, .415, .017, .61),
    ):
        s.oval(color, (x, y, z), (radius, height, radius), profile, .93,
               10, 20, axis=(lean, 1, -lean*.45))
    return s.finish()


def _water(s, radius, sides):
    # Each half-disc surrounds one glint. Join the two contours in the plane
    # of the water so the reflections never flicker, even at a distance.
    arc = np.linspace(0, tau/2, sides//2+1)
    edge = np.column_stack((np.cos(arc), np.sin(arc)))
    edge[[0, -1], 1] = 0
    chord = np.column_stack((np.linspace(-1, 1, 33)[1:-1], np.zeros(31)))
    boundary = radius * np.vstack((edge, chord))
    count = len(boundary)
    angle = -.59
    turn = np.array([[cos(angle), -sin(angle)], [sin(angle), cos(angle)]])
    normals = np.tile((0, 1, 0), (count*2, 1))
    for sign, center, width in ((1, (.55, .49), .226), (-1, (-.61, -.48), .357)):
        outer = sign * boundary
        rays = outer - center
        rays /= np.linalg.norm(rays, axis=1, keepdims=True)
        oval = center + (rays @ turn * (width, .072)) @ turn.T
        for color, contour in ((DEEP_TEAL, outer), (ICE_LIGHT, np.tile(center, (count, 1)))):
            points = np.insert(np.vstack((oval, contour)), 1, .06, axis=1)
            s.paint(color, (points, normals, _strips(2, count)))


def sinkhole():
    s = Small("cute_sinkhole")
    # Trace the bank from the ground up, over the crest and into the pool.
    profile = [(2.60, 0), (2.587, .039), (2.54, .078), (2.46, .108),
               (2.33, .133), (2.19, .154), (2.07, .183), (1.985, .197),
               (1.92, .19), (1.86, .165), (1.80, .113), (1.74, .074),
               (1.70, .06), (1.47, .06)]
    s.bands(profile, 96, [(9, "#E49D73"), (12, "#8E5550"), (13, "#56B8B0")])
    _water(s, 1.47, 96)

    # Small groups with gaps between them, embedded in the outer shoulder.
    for angle, radius, size, color in (
        (4, 2.27, .20, CREAM), (12, 2.38, .095, CLAY), (16, 2.22, .105, ROCK_LIGHT),
        (57, 2.29, .215, CLAY), (66, 2.18, .112, CREAM), (90, 2.4, .12, ROCK_LIGHT),
        (124, 2.32, .16, CREAM), (141, 2.23, .105, CLAY), (149, 2.33, .204, ROCK_LIGHT),
        (197, 2.31, .105, CREAM), (205, 2.23, .192, ROCK_LIGHT), (214, 2.36, .128, CLAY),
        (253, 2.25, .185, CLAY), (261, 2.37, .13, CREAM), (307, 2.25, .213, ROCK_LIGHT),
        (316, 2.36, .145, CREAM),
    ):
        a = angle*tau/360
        center = (radius*cos(a), .143-.15*(radius-2.25), radius*sin(a))
        rot = rotation_to((.15*cos(a), 1, .15*sin(a)))
        s.paint(color, superquadric(center, (size, .063, .74*size), .81, .87, rot, 6, 12))
    return s.finish()


def scrub():
    s = Small("cute_scatter_scrub")
    s.oval(SAGE_DARK, (.122, .132, -.086), (.19, .132, .244), .86, lat=5, lon=10)
    s.oval(SAGE, (-.09, .195, -.081), (.23, .195, .23), .9, lon=10)
    s.oval(SAGE_LIGHT, (.032, .147, .115), (.21, .147, .209), .88, lat=5, lon=10)
    for center in ((-.156, .381, -.026), (.105, .275, .165)):
        s.oval(CREAM, center, (.061, .059, .061), lat=4, lon=7)
    return s.finish()


def dig_spoil():
    s = Small("cute_scatter_dig_spoil")
    # A broad skirt against the ground, tapering to a soft crown.
    for color, x, z, width, height, depth, sides in (
        ("#AD6042", -.13, -.063, .34, .25, .278, 14),
        ("#D78250", .172, .076, .247, .163, .207, 12),
    ):
        p, n, i = _turned([(1, 0), (.955, .18), (.79, .54), (.55, .815),
                           (.30, .95), (0, 1)], sides)
        scale = np.array([width, height, depth])
        n /= scale
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        s.paint(color, (p*scale + (x, 0, z), n, i))
    for x, z, r, color in ((.42, -.119, .071, SOIL_DARK), (-.26, .287, .088, CLAY),
                           (-.017, .314, .052, SOIL_TOP)):
        s.oval(color, (x, r*.61, z), (r, r*.61, r*.92), lat=3, lon=5)
    return s.finish()


def low_fence():
    s = Small("cute_scatter_low_fence")
    for x, h, lean in ((-.395, .38, -.11), (.402, .344, .06)):
        s.bands([(0, 0), (.071, 0), (.084, .038), (.082, h-.056),
                 (.076, h-.016), (.057, h-.005), (0, h)], 10,
                [(4, "#A16D55"), (6, SAND)], (x, 0, 0), (lean, 1, 0))
    s.cord("#D5A073", [(x, .16+.39*x*x-.03*x, .017) for x in np.linspace(-.505, .505, 7)], .06)
    return s.finish()


def survey_stake():
    s = Small("cute_scatter_survey_stake")
    s.bands([(0, 0), (.07, 0), (.08, .028), (.082, .448), (.092, .463), (.095, .48),
             (.095, .591), (.088, .613), (.087, .666), (.079, .702), (.047, .737),
             (0, .75)], 12, [(4, CREAM), (7, ORANGE), (11, CREAM)])
    return s.finish()


def instrument_case():
    s = Small("cute_scatter_instrument_case")
    s.oval("#329395", (0, .102, 0), (.28, .102, .19), .47, .52, 6, 20)
    # Sweep the arch in XY with the tube's reference vector along Z.
    path = [(-.123, .18), (-.123, .238), (-.111, .267), (-.082, .279),
            (.082, .279), (.111, .267), (.123, .238), (.123, .18)]
    p, n, i = tube([(x, 0, y) for x, y in path], .031, 10)[0]
    s.paint(CREAM, (p[:, [0, 2, 1]], n[:, [0, 2, 1]], i))
    return s.finish()


def cable_run():
    s = Small("cute_scatter_cable_run")
    # Lift only the section under the clip, letting both ends rest on the soil.
    path = [(x, .047 + .013*max(0, 1-((x-.2)/.23)**2), .051*sin(7.5*x))
            for x in np.linspace(-.579, .579, 13)]
    s.cord("#825961", path, .047)
    s.oval(CREAM, (.20, .060, .05), (.060, .083, .057), .43, 1, 4, 10, (1, 0, 0))
    return s.finish()


def scrap():
    s = Small("cute_scatter_scrap")
    for color, x, y, z, angle, length, bend in (
        ("#B75E44", -.046, .035, -.032, -.24, .313, .067),
        ("#F88C51", .078, .109, .052, .43, .246, .056),
    ):
        # Sample along each sheet's length and curl the ends upwards.
        p, n, i = superquadric((0, 0, 0), (.173, length, .035), .61, .49, lat=8, lon=10)
        p, n = p[:, [1, 2, 0]], n[:, [1, 2, 0]]
        t = p[:, 0]/length
        p[:, 1] += bend * t**2 * (1 + .42*t)
        n[:, 0] -= bend/length * (2*t + 1.26*t**2) * n[:, 1]
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        rot = np.array([[cos(angle), 0, -sin(angle)], [0, 1, 0], [sin(angle), 0, cos(angle)]])
        s.paint(color, (p @ rot.T + (x, y, z), n @ rot.T, i))
    return s.finish()


MODELS = {
    "cute_banded_post": banded_post,
    "cute_sinkhole": sinkhole,
    "cute_scatter_scrub": scrub,
    "cute_scatter_dig_spoil": dig_spoil,
    "cute_scatter_low_fence": low_fence,
    "cute_scatter_survey_stake": survey_stake,
    "cute_scatter_instrument_case": instrument_case,
    "cute_scatter_cable_run": cable_run,
    "cute_scatter_scrap": scrap,
}
