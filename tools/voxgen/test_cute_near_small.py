"""Check the actual GLB payloads used by the close-up scenery and scatter."""
import contextlib
import io
import json
import struct
import tempfile
import unittest
from pathlib import Path

import numpy as np

import build_cute_near_small as cli
from cute_near_small import MODELS


TARGETS = {
    "cute_banded_post": ((.62, 3, .62), 1500),
    "cute_sinkhole": ((5.2, .22, 5.2), 5000),
    "cute_scatter_scrub": ((.62, .44, .62), 350),
    "cute_scatter_dig_spoil": ((.94, .25, .69), 300),
    "cute_scatter_low_fence": ((1.12, .38, .16), 350),
    "cute_scatter_survey_stake": ((.19, .75, .19), 250),
    "cute_scatter_instrument_case": ((.56, .31, .38), 350),
    "cute_scatter_cable_run": ((1.25, .12, .2), 300),
    "cute_scatter_scrap": ((.69, .19, .5), 300),
}


def read_glb(data):
    magic, version, total, length, tag = struct.unpack_from("<4sIII4s", data)
    assert (magic, version, total, tag) == (b"glTF", 2, len(data), b"JSON")
    doc = json.loads(data[20:20+length])
    size, tag = struct.unpack_from("<I4s", data, 20+length)
    binary = memoryview(data)[28+length:]
    assert (size, tag) == (len(binary), b"BIN\0")

    def read(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        dtype = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[accessor["componentType"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[accessor["type"]]
        offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        count = accessor["count"]
        return np.frombuffer(binary, dtype, count*width, offset).reshape(count, width)

    mesh, = doc["meshes"]
    surface, = mesh["primitives"]
    attributes = {name: read(index) for name, index in surface["attributes"].items()}
    return doc, attributes, read(surface["indices"]).reshape(-1, 3)


class TestNearSmall(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            cli.main(["--out", directory])
            cls.files = {p.stem: p.read_bytes() for p in Path(directory).glob("*.glb")}

    def test_exports(self):
        self.assertEqual(MODELS.keys(), TARGETS.keys())
        self.assertEqual(self.files.keys(), TARGETS.keys())
        for name, (target, budget) in TARGETS.items():
            with self.subTest(name=name):
                doc, attrs, faces = read_glb(self.files[name])
                self.assertEqual(doc["nodes"][0]["name"], name)
                self.assertEqual([n["mesh"] for n in doc["nodes"] if "mesh" in n], [0])
                self.assertEqual(len(doc["materials"]), 1)
                self.assertNotIn("emissiveFactor", doc["materials"][0])
                self.assertNotIn("textures", doc)
                self.assertNotIn("images", doc)
                self.assertEqual(set(attrs), {"POSITION", "NORMAL", "COLOR_0"})
                p, n, c = attrs["POSITION"], attrs["NORMAL"], attrs["COLOR_0"]
                self.assertTrue(np.isfinite(p).all())
                self.assertEqual(n.shape, p.shape)
                self.assertEqual(len(c), len(p))
                self.assertTrue(((c >= 0) & (c <= 1)).all())
                self.assertGreater(len(np.unique(c, axis=0)), 1)
                np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=1e-5)
                self.assertGreater(len(faces), 0)
                self.assertLessEqual(len(faces), budget)
                triangles = p[faces]
                low, high = triangles.min((0, 1)), triangles.max((0, 1))
                np.testing.assert_allclose(high-low, target, rtol=.10)
                np.testing.assert_allclose((low+high)[[0, 2]], 0, atol=1e-6)
                self.assertAlmostEqual(low[1], 0, places=6)
                a, b, d = triangles.transpose(1, 0, 2)
                cross = np.cross(b-a, d-a)
                self.assertTrue(((cross*n[faces].sum(1)).sum(1) > 0).all())

    def test_sinkhole_water(self):
        _, attrs, faces = read_glb(self.files["cute_sinkhole"])
        points = attrs["POSITION"]
        self.assertLessEqual(points[:, 1].max(), .22)
        radius = np.hypot(points[:, 0], points[:, 2])
        np.testing.assert_allclose(points[radius < 1.701, 1], .06, atol=1e-6)
        rim = np.unique(points[np.isclose(radius, 1.7)], axis=0)
        self.assertGreaterEqual(len(rim), 64)
        # The two glints are part of the flat disc. Check its coverage.
        pool = points[faces[(radius[faces] < 1.701).all(1)]]
        a, b, c = pool.transpose(1, 0, 2)
        area = np.cross(b-a, c-a)[:, 1].sum() / 2
        expected = .5 * len(rim) * 1.7**2 * np.sin(2*np.pi/len(rim))
        self.assertAlmostEqual(area, expected, places=5)

    def test_deterministic_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            for name, builder in MODELS.items():
                with self.subTest(name=name):
                    path = Path(directory) / (name+".glb")
                    builder().write_glb(path)
                    self.assertEqual(path.read_bytes(), self.files[name])

    def test_cli(self):
        name = "cute_scatter_scrub"
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            for out in (cli.SHIPPED, cli.SHIPPED / "sub"):
                with self.assertRaises(SystemExit):
                    cli.main([name, "--out", str(out)])
            with self.assertRaises(SystemExit):
                cli.main([name, "unknown", "--out", directory])
            self.assertFalse(list(Path(directory).iterdir()))
            with contextlib.redirect_stdout(io.StringIO()):
                cli.main([name, "--out", directory])
            self.assertEqual([p.stem for p in Path(directory).iterdir()], [name])


if __name__ == "__main__":
    unittest.main()
