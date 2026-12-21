"""Check the exported scenery at map scale."""
import contextlib
import io
import tempfile
import unittest
from pathlib import Path

import numpy as np

import build_cute_fill_scenes as cli
import cute_nature
import cute_structures
from cute_fill_scenes import SCENES
from test_cute_fill_props import read_glb

TARGETS = {
    "cute_fill_shelter": (2.8, 2.1, 1.6),
    "cute_fill_parcel_cart": (1.5, 1.1, .9),
    "cute_fill_hoop_ruin": (3, 1.5, 2.1),
    "cute_fill_old_dish": (1.8, 1.7, 1.6),
    "cute_fill_old_tank": (2.2, 1.2, 1.3),
    "cute_fill_flower_cart": (2, 1.9, 1.3),
    "cute_fill_bunting": (3.2, 1.9, .4),
    "cute_fill_basket": (.8, .5, .7),
}


class TestScenes(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            cli.main(["--out", directory])
            cls.files = {p.stem: p.read_bytes() for p in Path(directory).glob("*.glb")}

    def test_exports(self):
        self.assertEqual(SCENES.keys(), TARGETS.keys())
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
                small = name in ("cute_fill_basket", "cute_fill_bunting")
                self.assertLessEqual(triangles, 2500 if small else 5000)
                # Thin pole triangles can collapse during the float32 conversion.
                a, b, c = points.reshape(-1, 3, 3).transpose(1, 0, 2)
                area = np.linalg.norm(np.cross(b-a, c-a), axis=1)
                self.assertGreater(area.min(), 0)
                for material in doc["materials"]:
                    self.assertIn("#"+material["name"], cute_structures.PALETTE | cute_nature.PALETTE)
                    self.assertNotIn("emissiveFactor", material)
                    self.assertEqual(material["pbrMetallicRoughness"]["baseColorFactor"][3], 1)

    def test_deterministic_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            for name, builder in SCENES.items():
                with self.subTest(name=name):
                    path = Path(directory) / (name+".glb")
                    builder().write_glb(path)
                    self.assertEqual(path.read_bytes(), self.files[name])

    def test_refuses_shipped_assets_and_unknown_names(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            for out in (cli.SHIPPED, cli.SHIPPED / "sub"):
                with self.assertRaises(SystemExit):
                    cli.main(["cute_fill_shelter", "--out", str(out)])
            with self.assertRaises(SystemExit):
                cli.main(["cute_fill_shelter", "unknown", "--out", directory])
            self.assertFalse(list(Path(directory).iterdir()))


if __name__ == "__main__":
    unittest.main()
