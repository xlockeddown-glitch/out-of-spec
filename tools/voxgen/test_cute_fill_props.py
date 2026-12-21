"""Verify the exported place props, including their metre-scale placement."""
import contextlib
import io
import json
import struct
import tempfile
import unittest
from pathlib import Path

import numpy as np

import build_cute_fill_props as cli
import cute_nature
import cute_structures
from cute_fill_props import PROPS

TARGETS = {
    "cute_fill_picnic_table": (1.9, .8, 1.6),
    "cute_fill_picnic_blanket": (1.8, .45, 1.5),
    "cute_fill_parasol": (1.7, 2, 1.7),
    "cute_fill_rover_wreck": (2.6, 1.5, 1.9),
    "cute_fill_rover_wheel": (.8, .5, .8),
    "cute_fill_toolbox": (.6, .4, .4),
    "cute_fill_pipe_straight": (2, .6, .6),
    "cute_fill_pipe_elbow": (.9, .6, .9),
    "cute_fill_pipe_valve": (1.2, 1.1, .6),
    "cute_fill_bench_telescope": (1.9, 1.5, 1.2),
    "cute_fill_wind_spinner": (.9, 1.9, .4),
    "cute_fill_supply_drop": (2.4, 1, 2),
    "cute_fill_camp_stool": (.9, .5, .6),
}


def read_glb(data):
    magic, version, total, length, tag = struct.unpack_from("<4sIII4s", data)
    assert (magic, version, total, tag) == (b"glTF", 2, len(data), b"JSON")
    doc = json.loads(data[20:20+length])
    binary = memoryview(data)[28+length:]

    def read(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        dtype = {5126: "<f4", 5125: "<u4"}[accessor["componentType"]]
        count = accessor["count"]
        return np.frombuffer(binary, dtype, view["byteLength"]//4, view["byteOffset"]).reshape(count, -1)

    positions = []
    triangles = 0
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            pos = read(primitive["attributes"]["POSITION"])
            normals = read(primitive["attributes"]["NORMAL"])
            indices = read(primitive["indices"]).reshape(-1, 3)
            assert np.isfinite(pos).all()
            np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-5)
            positions.append(pos[indices.ravel()])
            triangles += len(indices)
    return doc, np.concatenate(positions), triangles


class TestPlaceProps(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            cli.main(["--out", directory])
            cls.files = {p.stem: p.read_bytes() for p in Path(directory).glob("*.glb")}

    def test_exports(self):
        self.assertEqual(PROPS.keys(), TARGETS.keys())
        self.assertEqual(self.files.keys(), TARGETS.keys())
        for name, target in TARGETS.items():
            with self.subTest(name=name):
                doc, points, triangles = read_glb(self.files[name])
                self.assertEqual(doc["nodes"][0]["name"], name)
                low, high = points.min(0), points.max(0)
                np.testing.assert_allclose(high-low, target, rtol=.15)
                self.assertAlmostEqual(low[1], 0, places=6)
                np.testing.assert_allclose((low+high)[[0, 2]], 0, atol=1e-6)
                self.assertGreater(triangles, 0)
                self.assertLessEqual(triangles, 6000 if name == "cute_fill_rover_wreck" else 2500)
                for material in doc["materials"]:
                    self.assertIn("#"+material["name"], cute_structures.PALETTE | cute_nature.PALETTE)
                    self.assertNotIn("emissiveFactor", material)
                    self.assertEqual(material["pbrMetallicRoughness"]["baseColorFactor"][3], 1)

    def test_matching_pipe_mouths(self):
        # Both rims have the same bore and lip. Elbow joints face -X and +Z.
        for kind, ends in {
            "straight": [(0, -1, 0), (0, 1, 0)],
            "valve": [(0, -.6, 0), (0, .6, 0)],
            "elbow": [(0, -.45, -.16), (2, .45, .16)],
        }.items():
            _, points, _ = read_glb(self.files["cute_fill_pipe_"+kind])
            for axis, end, lateral in ends:
                with self.subTest(kind=kind, end=end):
                    rim = points[np.isclose(points[:, axis], end)]
                    radii = np.hypot(rim[:, 1]-.35, rim[:, 2-axis]-lateral)
                    np.testing.assert_allclose([min(radii), max(radii)], [.187, .253], atol=1e-6)
                    self.assertTrue(np.all(np.isclose(radii, .187) | np.isclose(radii, .253)))

    def test_deterministic_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            for name, builder in PROPS.items():
                with self.subTest(name=name):
                    path = Path(directory) / (name+".glb")
                    builder().write_glb(path)
                    self.assertEqual(path.read_bytes(), self.files[name])

    def test_refuses_shipped_assets_and_unknown_names(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            for out in (cli.SHIPPED, cli.SHIPPED / "sub"):
                with self.assertRaises(SystemExit):
                    cli.main(["cute_fill_parasol", "--out", str(out)])
            with self.assertRaises(SystemExit):
                cli.main(["cute_fill_parasol", "unknown", "--out", directory])
            self.assertFalse(list(Path(directory).iterdir()))


if __name__ == "__main__":
    unittest.main()
