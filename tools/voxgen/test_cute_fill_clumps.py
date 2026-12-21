"""Verify the exported garden clumps, including their metre-scale placement."""
import contextlib
import io
import tempfile
import unittest
from pathlib import Path

import numpy as np

import build_cute_fill_clumps as cli
import cute_nature
import cute_structures
from cute_fill_clumps import CLUMPS
from test_cute_fill_props import read_glb

TARGETS = {
    "cute_fill_bush_a": (1.5, .95, 1.3),
    "cute_fill_bush_b": (1.3, .65, 1.1),
    "cute_fill_tall_grass": (.95, .95, .95),
    "cute_fill_flower_mound": (1.1, .5, 1),
    "cute_fill_ground_cover": (1.8, .16, 1.5),
    "cute_fill_pot_tree": (1.3, 2.1, 1.3),
    "cute_fill_sapling": (1, 1.6, 1),
    "cute_fill_beehive": (.8, 1.1, .8),
    "cute_fill_seedling_rack": (1.8, 1.1, .8),
}
FEATURES = {"cute_fill_pot_tree", "cute_fill_beehive", "cute_fill_seedling_rack"}


class TestClumps(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            cli.main(["--out", directory])
            cls.files = {p.stem: p.read_bytes() for p in Path(directory).glob("*.glb")}

    def test_exports(self):
        self.assertEqual(CLUMPS.keys(), TARGETS.keys())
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
                self.assertLessEqual(triangles, 4000 if name in FEATURES else 700)
                for material in doc["materials"]:
                    self.assertIn("#"+material["name"], cute_structures.PALETTE | cute_nature.PALETTE)
                    self.assertNotIn("emissiveFactor", material)
                    self.assertEqual(material["pbrMetallicRoughness"]["baseColorFactor"][3], 1)

    def test_deterministic_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            for name, builder in CLUMPS.items():
                with self.subTest(name=name):
                    path = Path(directory) / (name+".glb")
                    builder().write_glb(path)
                    self.assertEqual(path.read_bytes(), self.files[name])

    def test_refuses_shipped_assets_and_unknown_names(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            for out in (cli.SHIPPED, cli.SHIPPED / "sub"):
                with self.assertRaises(SystemExit):
                    cli.main(["cute_fill_bush_a", "--out", str(out)])
            with self.assertRaises(SystemExit):
                cli.main(["cute_fill_bush_a", "unknown", "--out", directory])
            self.assertFalse(list(Path(directory).iterdir()))


if __name__ == "__main__":
    unittest.main()
