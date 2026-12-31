"""Jeweler's open display and loose stones. Front +Z, ten units to the meter."""
import json
from io import BytesIO

import numpy as np
from PIL import Image

from cute970_gems import mix, xyz
from cute971_refractometer import Bench, GOLD, HONEY, OAK, WALNUT
from cute973_gem_wheel import save
from glb_joints import _read, _write
from prop497_kit import FRONT, OUT, flat, pill, plate, rgb, rings, unit

DATA = OUT.parents[1] / "data"
PITCH = 1.22
COLUMNS = np.arange(-3, 4) * PITCH
SHELVES = (11.80, 9.53)
PAD_HEIGHT = .36
PAD_Z = .79
VELVET = "#105048"


class Cabinet(Bench):
    def bake(self):
        super().bake()
        for _, finish, p, n, _, color in self.bits:
            if finish == "metal":
                # Two bright windows reflected in the brass, even deep inside the hood.
                gleam = (n @ unit(np.array([-.38, .4, .84]))).clip(0, 1)**12
                gleam += (n @ unit(np.array([.65, .26, .72]))).clip(0, 1)**20
                color[:] = (color * [1.16, 1.06, .78] + gleam[:, None]*[.84, .72, .5]).clip(0, 1)

    def stand(self):
        # Long turned shanks between the bench's matching collars and spoon feet.
        for x in (-4.27, 4.27):
            for z in (-1.08, 1.08):
                at = (x, 0, z)
                self.lathe(OAK, [(0, 0), (.24, 0), (.3, .14), (.19, .51),
                                 (.28, 1.18), (.32, 1.67), (.22, 1.88),
                                 (.18, 2.55), (.27, 6.32), (.37, 6.6), (.32, 6.86), (.32, 7.52)],
                           at, sides=10, e=0, tint=lambda p, n: 1 + .22*n[:, 0])
                for y, r in [(.21, .30), (1.77, .29), (6.82, .36)]:
                    self.lathe(GOLD, [(r-.04, y), (r, y+.03), (r, y+.14), (r-.04, y+.16)],
                               at, sides=10, e=0, finish="metal")
                self.lathe(GOLD, [(.31, 8.66), (.37, 8.72), (.38, 8.94), (.33, 9.01)],
                           (x*.91, 0, z*.86), sides=10, e=0, finish="metal")
        self.box(WALNUT, (0, 1.32, 0), (9.04, .34, 2.7), .16)
        self.molding(OAK, (0, 1.44, 0), 8.97, 2.63, .38, .14, .08)
        self.box(WALNUT, (0, 7.54, 0), (9.22, 1.13, 2.78), .23)
        for x in (-2.07, 2.07):
            self.box(OAK, (x, 7.52, 1.41), (4.03, .88, .18), .09)
            self.put(WALNUT, plate(pill(3.72, .6, .2, 4), 1.49, 1.55, .049, at=(x, 7.52, 0)))
            self.stud((x, 7.52, 1.54), .132)
        self.box(OAK, (0, 8.25, 0), (10.24, .58, 3.32), .28, seg=2)
        self.molding(GOLD, (0, 8.23, 0), 10.28, 3.36, .32, .09, .035, "metal")
        self.molding(HONEY, (0, 8.49, 0), 10.18, 3.26, .43, .18, .12)
        self.molding(WALNUT, (0, 8.65, 0), 9.84, 2.94, .37, .04, .02)

    def frame(self):
        # Sweep a bullnose around four quarter circles. Each successive contour
        # follows the same corner centers, including the inset brass bead.
        mid = (0, 11.72, 0)

        def molding(profile, color, finish):
            rows = np.array([xyz(*pill(10-2*d, 5.56-2*d, 1.15-d, 7).T, z)
                             for d, z in profile])
            tangent = unit(np.roll(rows, -1, 1)-rows) + unit(rows-np.roll(rows, 1, 1))
            normals = np.cross(tangent, np.gradient(rows, axis=0))
            self.put(color, rings(rows + mid, normals), finish,
                     tint=lambda p, n: .94 + .16*n[:, 1] + .09*n[:, 2])

        molding([(.48, -1.39), (.15, -1.39), (.04, -1.34), (0, -1.21),
                 (0, 1.18), (.04, 1.31), (.13, 1.4), (.25, 1.43),
                 (.38, 1.4), (.48, 1.33), (.51, 1.19), (.51, 1.02)], "#854032", "satin")
        molding([(.37, 1.39), (.4, 1.445), (.46, 1.45), (.50, 1.4), (.51, 1.29)], GOLD, "metal")
        molding([(.51, 1.03), (.51, -.74)], VELVET, "cloth")
        self.put(WALNUT, plate(pill(9.32, 4.88, .81, 8), .64, 1.39, .1,
                               np.diag([1, 1, -1]), mid))
        for x in (-3.79, 3.79):
            for y in (9.14, 14.30):
                self.stud((x, y, 1.40), .103)
        for w, h, y, z in [(.94, .34, 9.34, 1.52), (.38, .46, 9.22, 1.62)]:
            self.put(GOLD, plate(pill(w, h, .147, 5), 1.36, z, .069, at=(0, y, 0)), "metal")
        for x in (-.32, .32):
            self.stud((x, 9.34, 1.51), .069)

    def stud(self, at, radius):
        self.lathe(GOLD, radius*np.array([(1, 0), (.97, .5), (.65, .91), (0, 1.03)]),
                   at, FRONT, 8, "metal", 0)

    def shelf(self, y):
        if y == SHELVES[0]:
            self.box(OAK, (0, y-.14, .32), (9.11, .17, 2.04), .08, seg=2)
            self.box(GOLD, (0, y-.13, 1.34), (9.03, .055, .056), .027, "metal")
        self.box(VELVET, (0, y-.051, .32), (8.99, .102, 2.03), .05, "cloth")
        u, v = np.meshgrid([-4.54, 4.54], [0, 2.27])
        self.put("#FFFFFF", flat(xyz(u, y+v, .06), (0, 0, 1)), "gloss")
        for x in COLUMNS:
            at = (x, y, PAD_Z)
            self.lathe(GOLD, [(.50, -.01), (.555, .018), (.555, .093), (.52, .113)],
                       at, sides=14, finish="metal", e=0)
            self.lathe(VELVET, [(.51, .09), (.543, .131), (.53, .265), (.482, .332),
                                (.37, PAD_HEIGHT), (0, PAD_HEIGHT)], at, sides=14, finish="cloth", e=0,
                       tint=lambda p, n: .72+.74*n[:, 1]**2)
            self.lathe(GOLD, [(.152, 1.9), (.197, 1.93), (.2, 2.064), (.16, 2.23)],
                       at, sides=10, finish="metal", e=0)
            self.lathe("#FFF3CA", [(0, 1.823), (.121, 1.84), (.158, 1.911)],
                       at, sides=10, finish="glow", e=0)


def texture(doc, blob, material, uv, paint, emission=0):
    """Store a color map in the GLB. Use the same coordinates for reflected and emitted light."""
    def append(data):
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        blob.extend(data)
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["buffers"][0]["byteLength"] = len(blob)
        return len(doc["bufferViews"]) - 1

    mat = doc["materials"][material]
    image = BytesIO()
    Image.fromarray(np.round(paint.clip(0, 1)*255).astype("u1")).save(image, format="PNG")
    images = doc.setdefault("images", [])
    images.append({"bufferView": append(image.getvalue()), "mimeType": "image/png"})
    textures = doc.setdefault("textures", [])
    textures.append({"source": len(images)-1})
    source = {"index": len(textures)-1}
    mat["pbrMetallicRoughness"]["baseColorTexture"] = source
    if emission:
        mat.update(emissiveFactor=[emission]*3, emissiveTexture=source)
    index = len(doc["accessors"])
    doc["accessors"].append({"bufferView": append(uv.astype("<f4").tobytes()),
                             "componentType": 5126, "count": len(uv), "type": "VEC2"})
    for surface in doc["meshes"][0]["primitives"]:
        if surface["material"] == material:
            surface["attributes"]["TEXCOORD_0"] = index


def finishes(case, doc, blob):
    # Warm cones repeat behind the lamps, without fourteen live lights in the dome.
    for i, mat in enumerate(doc["materials"]):
        name = mat["name"]
        if name == "glow":
            mat["emissiveFactor"] = [1, .68, .24]
            mat["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": 3}}
            doc["extensionsUsed"] = ["KHR_materials_emissive_strength"]
        elif name == "gloss":
            mat["name"] = "lining"
            mat["pbrMetallicRoughness"]["roughnessFactor"] = .95
            pos = np.concatenate([b[2] for b in case.bits if b[1] == name])
            uv = np.c_[.5+pos[:, 0]/PITCH, 1-(pos[:, 1]-SHELVES[1])/2.27]
            v, u = np.mgrid[:128, :64]
            depth = (v+.5)/128
            dx = (u-31.5)/64
            pool = np.exp(-(dx/(.068+.48*depth))**2 - ((depth-.16)/.32)**2)
            light = mix(rgb("#09332F"), rgb("#FFA346"), pool*np.minimum(1, 10*depth))
            texture(doc, blob, i, uv, light, .32)
        elif name == "satin":
            # Run the grain along the legs and around the corner of the walnut frame.
            coords = []
            for _, finish, p, _, _, _ in case.bits:
                if finish != name:
                    continue
                x, y, z = p.T
                if y.min() < .01:
                    coords.append(np.c_[y*.4, x+z])
                elif y.max() > 14.4:
                    inward = np.maximum(np.abs(p[:, :2]-[0, 11.72])-[3.85, 1.63], 0)
                    coords.append(np.c_[(x+y)*.25, np.linalg.norm(inward, axis=1)+.25*z])
                else:
                    coords.append(np.c_[x*.32, y+.48*z])
            v, u = np.mgrid[:128, :128]*np.pi/64
            fiber = v*14 + 1.5*np.sin(u+2*v) + .7*np.sin(3*u-v)
            grain = .86+.062*np.sin(fiber)+.055*np.cos(2*fiber+u)+.036*np.sin(4*fiber)
            texture(doc, blob, i, np.concatenate(coords), grain)


def build_case():
    case = Cabinet("gem_case")
    case.stand()
    case.frame()
    for y in SHELVES:
        case.shelf(y)
    save(case, 14000)
    path = OUT / "gem_case.glb"
    doc, blob = _read(path)
    finishes(case, doc, blob)
    _write(path, doc, blob)

    slots = [[round(float(x), 2), round(y+PAD_HEIGHT, 2), PAD_Z] for y in SHELVES for x in COLUMNS]
    about = "Cushion tops [x, y, z] in gems.json order. Top row first, left to right from +Z. Ten units per meter."
    rows = ",\n\t\t".join(map(json.dumps, slots))
    layout = '{\n\t"_about": %s,\n\t"slots": [\n\t\t%s\n\t]\n}\n' % (json.dumps(about), rows)
    path = DATA / "gem_case.json"
    temp = path.with_suffix(".json.tmp")
    temp.write_text(layout, encoding="utf-8")
    temp.replace(path)


if __name__ == "__main__":
    build_case()
