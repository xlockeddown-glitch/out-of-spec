"""Export, placement and runtime surface contracts for the two farm lab models."""
import contextlib
import io
import json
import struct
import tempfile
import unittest
from pathlib import Path

import numpy as np

import build_cute_near_lab as cli
from cute_near_lab import NEAR_LAB

LAB = "geodesic_lab"
CHILLER = "dome_hvac_chiller"
BOUNDS = {
    LAB: ((-25, 0, -30), (25, 38, 25)),
    CHILLER: ((-5, 0, -3), (4, 8, 4)),
}
CYAN = ("emit_38E1C6",)
AMBER = ("emit_F5A623",)
SURFACES = {
    LAB: {
        "emit_airlock_ring": CYAN, "emit_base_ring": CYAN, "emit_beacon": AMBER,
        "emit_core": CYAN, "emit_lab_l1": CYAN, "emit_lab_l2": CYAN, "emit_lab_l3": CYAN,
        "emit_status": AMBER, "floor": ("A8BE78", "FFE4AC"), "glass": ("4DDFCB",),
        "porthole": ("303447", "4DDFCB"), "shell": ("A8BE78", "FFC857", "FFE4AC"),
    },
    CHILLER: {
        "emit_diagnostic": ("emit_1A7F8E",), "emit_status_bar": CYAN,
        "prop": ("303447", "A8BE78", "FFE4AC"),
    },
}


def read_glb(data):
    magic, version, total, length, tag = struct.unpack_from("<4sIII4s", data)
    assert (magic, version, total, tag) == (b"glTF", 2, len(data), b"JSON")
    doc = json.loads(data[20:20+length])
    binary = memoryview(data)[28+length:]

    def read(index):
        a = doc["accessors"][index]
        view = doc["bufferViews"][a["bufferView"]]
        dtype = {5121: "u1", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        count = a["count"]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(binary, dtype, count*width, view["byteOffset"]).reshape(count, width)

    return doc, read


class TestNearLab(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            cli.main(["--out", directory])
            cls.files = {f.stem: f.read_bytes() for f in Path(directory).glob("*.glb")}

    def test_reproducible_cute_files(self):
        self.assertEqual(NEAR_LAB.keys(), BOUNDS.keys())
        self.assertEqual(self.files.keys(), BOUNDS.keys())
        for name, data in self.files.items():
            with self.subTest(name=name):
                path = cli.SHIPPED.parent / "voxels_cute" / (name+".glb")
                self.assertTrue(path.read_bytes() == data, f"Rebuild {name} with build_cute_near_lab.py")

    def test_import_layout(self):
        for name, expected in SURFACES.items():
            doc, _ = read_glb(self.files[name])
            nodes = [{"name": name, "children": list(range(1, len(expected)+1))}]
            nodes.extend({"name": part, "mesh": i} for i, part in enumerate(expected))
            self.assertEqual(doc["nodes"], nodes)
            self.assertEqual([m["name"] for m in doc["meshes"]], list(expected))
            for mesh in doc["meshes"]:
                part = mesh["name"]
                mats = [doc["materials"][p["material"]] for p in mesh["primitives"]]
                self.assertEqual(tuple(m["name"] for m in mats), expected[part])
                for mat in mats:
                    rgba = mat["pbrMetallicRoughness"]["baseColorFactor"]
                    if part.startswith("emit_"):
                        self.assertEqual(mat["emissiveFactor"], rgba[:3])
                    else:
                        self.assertNotIn("emissiveFactor", mat)
                    if part == "glass":
                        self.assertTrue(mat["doubleSided"])
                        self.assertEqual(mat["alphaMode"], "BLEND")
                        self.assertEqual(rgba[3], .25)
                    else:
                        self.assertEqual(rgba[3], 1)

    def test_geometry(self):
        for name, limit in ((LAB, 45000), (CHILLER, 5000)):
            doc, read = read_glb(self.files[name])
            points = []
            for mesh in doc["meshes"]:
                for prim in mesh["primitives"]:
                    p = read(prim["attributes"]["POSITION"])
                    n = read(prim["attributes"]["NORMAL"])
                    i = read(prim["indices"]).reshape(-1, 3)
                    self.assertTrue(np.isfinite(p).all())
                    np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=1e-5)
                    tri = p[i].astype(float)
                    face = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
                    self.assertTrue(((face*n[i].sum(1)).sum(1) > 0).all(), mesh["name"])
                    points.append(p[i.ravel()])
            points = np.concatenate(points)
            np.testing.assert_allclose([points.min(0), points.max(0)], BOUNDS[name], atol=1e-5)
            self.assertLessEqual(len(points)//3, limit)

    def test_fixtures_and_panels(self):
        for name, centers in (
            (LAB, {"emit_airlock_ring": (0, 7.5, -28.5), "emit_beacon": (0, 37, 0),
                   "emit_core": (0, 7.5, 0), "emit_status": (0, 15.5, -27.5),
                   "porthole": (-.5, 6.5, -28.5)}),
            (CHILLER, {"emit_diagnostic": (-2, 5.5, -2.5), "emit_status_bar": (1.5, 5.5, -2.5)}),
        ):
            model = NEAR_LAB[name]()
            for part, center in centers.items():
                color = sorted(model.parts[part])[0]
                p, _, _ = model.merged(part, color)
                np.testing.assert_allclose((p.min(0)+p.max(0))/2, center, atol=1e-5)
        lab = NEAR_LAB[LAB]()
        for level in range(1, 4):
            pair = lab.parts[f"emit_lab_l{level}"]["#38E1C6"]
            self.assertEqual(len(pair), 2)
            for p, _, _ in pair:
                radius = np.linalg.norm(p-(0, 6, 0), axis=1)
                self.assertTrue(((radius > 22) & (radius < 23.3)).all())
                self.assertTrue((p[:, 2] > 0).all() if level == 3 else (p[:, 2] < 0).all())

    def test_band_runs_all_the_way_round(self):
        p, _, _ = NEAR_LAB[LAB]().merged("emit_base_ring", "#38E1C6")
        np.testing.assert_allclose([p[:, 1].min(), p[:, 1].max()], [2, 3])
        rim = p[np.hypot(p[:, 0], p[:, 2]) > 24.2]
        angles = np.sort(np.arctan2(rim[:, 2], rim[:, 0]))
        self.assertLess(np.diff(np.r_[angles, angles[0]+2*np.pi]).max(), .06)

    def test_chiller_vertex_tints(self):
        doc, read = read_glb(self.files[CHILLER])
        prop = next(m for m in doc["meshes"] if m["name"] == "prop")
        for prim in prop["primitives"]:
            attrs = prim["attributes"]
            self.assertTrue(doc["accessors"][attrs["COLOR_0"]]["normalized"])
            rgba = read(attrs["COLOR_0"])
            self.assertEqual(len(rgba), len(read(attrs["POSITION"])))
            self.assertTrue((rgba[:, 3] == 255).all())
            if doc["materials"][prim["material"]]["name"] == "FFE4AC":
                self.assertEqual(len(np.unique(rgba, axis=0)), 3)
            else:
                self.assertTrue((rgba == 255).all())

    def test_cli_output_guard(self):
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stderr(io.StringIO()):
            for out in (cli.SHIPPED, cli.SHIPPED / "sub"):
                with self.assertRaises(SystemExit):
                    cli.main([LAB, "--out", str(out)])
            with self.assertRaises(SystemExit):
                cli.main([LAB, "unknown", "--out", directory])
            self.assertFalse(list(Path(directory).iterdir()))
            target = Path(directory) / (CHILLER+".glb")
            target.symlink_to(Path(directory) / "elsewhere.glb")
            with self.assertRaises(SystemExit):
                cli.main([CHILLER, "--out", directory])
            self.assertFalse(target.exists())
            target.unlink()
            original = Path(directory) / "original.glb"
            original.write_bytes(b"shipped")
            target.hardlink_to(original)
            with self.assertRaises(SystemExit):
                cli.main([CHILLER, "--out", directory])
            self.assertEqual(original.read_bytes(), b"shipped")


if __name__ == "__main__":
    unittest.main()
