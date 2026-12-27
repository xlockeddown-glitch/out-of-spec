"""Check rounded scatter GLBs against shipped bounds and expected cute surfaces."""
import contextlib
import hashlib
import io
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np

import build_cute_near_nature as cli
from cute_near_nature import NEAR_NATURE
from test_cute_fill_props import read_glb

CONTRACTS = json.loads((Path(__file__).resolve().parent / "model_contracts.json").read_text(encoding="utf-8"))

# Original min/max in voxel units and material names in primitive order.
TARGETS = {
    "env_greenhouse_moss_patch": (
        (-7, 0, -6), (7, 6, 6), ["594E66", "7E9A5C", "887581", "A8BE78", "C4D690", "FFC857"]),
    "env_dust_drift": (
        (-8, 0, -5), (8, 4, 5), ["C99070", "F0C894", "FFE4AC"]),
    "env_crater_rim_small": (
        (-10, 0, -5), (10, 6, 5), ["594E66", "887581", "A693A1", "A8BE78"]),
    "zone_valles_layered_slab": (
        (-4, 0, -3), (4, 6, 3), ["594E66", "887581", "A693A1", "FFE4AC"]),
    **{name: ((-12, 0, -6), (12, 1, 6), ["E3B489", "EABC90", "F0C597"])
       for name in ("env_dust_devil_track", "env_dust_devil_track_b", "env_dust_devil_track_c")},
}


class TestNearNature(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            cli.main(["--out", directory])
            cls.files = {p.stem: p.read_bytes() for p in Path(directory).glob("*.glb")}

    def test_geometry(self):
        self.assertEqual(NEAR_NATURE.keys(), TARGETS.keys())
        self.assertEqual(self.files.keys(), TARGETS.keys())
        for name, (low, high, _) in TARGETS.items():
            with self.subTest(name=name):
                contract = CONTRACTS["env_dust_devil_track" if name.startswith("env_dust_devil_track") else name]
                doc, points, triangles = read_glb(self.files[name])
                np.testing.assert_array_equal(points.min(0), low)
                np.testing.assert_array_equal(points.max(0), high)
                np.testing.assert_array_equal(points.min(0), np.asarray(contract["min"], dtype="<f4"))
                np.testing.assert_array_equal(points.max(0), np.asarray(contract["max"], dtype="<f4"))
                self.assertNotEqual(hashlib.sha256(self.files[name]).hexdigest(), contract["sha256"])
                vertices = sum(doc["accessors"][p["attributes"]["POSITION"]]["count"]
                               for p in doc["meshes"][0]["primitives"])
                self.assertLess(vertices, 65535)
                self.assertGreater(triangles, 0)
                self.assertLessEqual(triangles, 3500)
                a, b, c = points.reshape(-1, 3, 3).transpose(1, 0, 2)
                area = np.linalg.norm(np.cross(b-a, c-a), axis=1)
                self.assertGreater(area.min(), 0)

    def test_three_broad_pale_swirls(self):
        shapes = set()
        for suffix in ("", "_b", "_c"):
            doc, points, _ = read_glb(self.files["env_dust_devil_track" + suffix])
            shapes.add(points.tobytes())
            rgb = np.array([m["pbrMetallicRoughness"]["baseColorFactor"][:3]
                            for m in doc["materials"]])
            light = rgb @ [.2126, .7152, .0722]
            self.assertGreater(light.min(), .45)
            self.assertLess(np.ptp(light), .14)
            # A broad footprint with a raised centre, even between the curls.
            a, b, c = points.reshape(-1, 3, 3).transpose(1, 0, 2)
            up = np.cross(b-a, c-a)[:, 1]
            self.assertGreater(up[up > 0].sum() / 2, 24 * 12 * .6)
            middle = np.linalg.norm(points[:, [0, 2]] / [12, 6], axis=1) < .42
            top = points[middle & (points[:, 1] > 0), 1]
            self.assertGreater(len(top), 100)
            self.assertGreater(top.min(), .52)
        self.assertEqual(len(shapes), 3)

    def test_scatter_layout(self):
        for name, (_, _, colors) in TARGETS.items():
            with self.subTest(name=name):
                doc, _, _ = read_glb(self.files[name])
                self.assertEqual(doc["nodes"], [{"name": name, "children": [1]},
                                                {"name": "prop", "mesh": 0}])
                self.assertEqual([mesh["name"] for mesh in doc["meshes"]], ["prop"])
                primitives = doc["meshes"][0]["primitives"]
                self.assertEqual([p["material"] for p in primitives], list(range(len(colors))))
                self.assertEqual([m["name"] for m in doc["materials"]], colors)
                for p, mat in zip(primitives, doc["materials"]):
                    self.assertEqual(set(p["attributes"]), {"POSITION", "NORMAL"})
                    self.assertEqual(p.get("mode", 4), 4)
                    self.assertGreater(doc["accessors"][p["indices"]]["count"], 0)
                    self.assertEqual(mat.get("alphaMode", "OPAQUE"), "OPAQUE")
                    self.assertFalse(mat.get("doubleSided", False))
                    self.assertNotIn("emissiveFactor", mat)
                    pbr = mat["pbrMetallicRoughness"]
                    self.assertEqual(pbr["baseColorFactor"][3], 1)
                    self.assertEqual(pbr["metallicFactor"], 0)
                    self.assertEqual(pbr["roughnessFactor"], .85)

    def test_deterministic_bytes(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            for name in TARGETS:
                with self.subTest(name=name):
                    cli.main([name, "--out", directory])
                    target = Path(directory) / (name + ".glb")
                    self.assertEqual(target.read_bytes(), self.files[name])
                    cute = cli.SHIPPED.parent / "voxels_cute" / target.name
                    self.assertEqual(cute.read_bytes(), self.files[name])

    def test_refuses_shipped_assets_and_unknown_names(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(cli.SHIPPED, (Path(__file__).resolve().parents[2] / "assets/voxels").resolve())
            shipped = Path(directory) / "voxels"
            with patch.object(cli, "SHIPPED", shipped.resolve()):
                for out in (shipped, shipped / "sub"):
                    with self.assertRaises(SystemExit):
                        cli.main(["env_dust_drift", "--out", str(out)])
            with self.assertRaises(SystemExit):
                cli.main(["env_dust_drift", "unknown", "--out", directory])
            self.assertFalse(list(Path(directory).iterdir()))

    def test_refuses_linked_files(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            source = Path(directory) / "original.glb"
            source.write_bytes(b"original")
            try:
                os.link(source, Path(directory) / "env_dust_drift.glb")
            except OSError as error:
                self.skipTest(f"Hard links unavailable: {error}")
            with self.assertRaises(SystemExit):
                cli.main(["env_dust_drift", "--out", directory])
            self.assertEqual(source.read_bytes(), b"original")


if __name__ == "__main__":
    unittest.main()
