"""Joinery for the dome's furniture: round-edged boxes, lathe work, plates and draped cloth.
Everything is in meters, x right, y up, the front at +Z, standing on the floor at y 0."""
from cast_sculpt import *

I3 = np.eye(3)
FRONT = np.array([[1.0, 0, 0], [0, 0, -1], [0, 1, 0]])  # a lathe's top looks to the front
SIDE = np.array([[0, 1.0, 0], [-1, 0, 0], [0, 0, 1]])  # a lathe's top looks to +X
CREAM, WOOD, WOOD_LIT, WOOD_DARK = "#F1DFBB", "#BC7F4C", "#D79F66", "#84543A"
TEAL, TEAL_DARK, CORAL, BRASS = "#3E9A92", "#2D6C6C", "#DB6A50", "#DDA63F"
STEEL, SLATE, LEAF, LEAF_LIT = "#93A5A8", "#4C5E67", "#5E9C47", "#93C55A"
CLAY, INK, SOIL, GLASS, LIT = "#C9714B", "#34343C", "#6A4632", "#BFE8E4", "#4BE6CF"
ROUGH = {"satin": .55, "cloth": .9, "metal": .34, "gloss": .22, "glow": .4, "glass": .1, "clear": .1, "water": .12}
SEE = {"glass": .20, "clear": .09, "water": .60}


def rgb(color):
    return A(hex_rgb(color), float) / 255


def turned(a, axis=1):
    """A turn by `a` radians about one axis."""
    c, s = cos(a), sin(a)
    i, j = [(1, 2), (2, 0), (0, 1)][axis]
    m = np.eye(3)
    m[i, i], m[i, j], m[j, i], m[j, j] = c, -s, s, c
    return m


def crisp(profile, e=.006):
    """Doubles each inner corner of a lathe profile, so that it catches the light as an edge."""
    p = A(profile, float)
    if not e:
        return p
    out = [p[0]]
    for i in range(1, len(p) - 1):
        for q in (p[i - 1], p[i + 1]):
            d = q - p[i]
            out.append(p[i] + d * min(.34, e / max(np.linalg.norm(d), 1e-9)))
    return A(out + [p[-1]])


def rbox(c, size, r=.02, rot=I3, seg=1):
    """A box with round edges: 60 triangles with seg 1, 144 with seg 2."""
    h = A(size, float) / 2
    r = min(r, h.min() * .98)
    a = np.concatenate([np.linspace(0, pi / 2, seg + 1) + k * pi / 2 for k in range(4)])
    e = np.concatenate([np.linspace(-pi / 2, 0, seg + 1), np.linspace(0, pi / 2, seg + 1)])
    way = np.stack([np.outer(np.cos(e), np.cos(a)), np.outer(np.sin(e), np.ones(len(a))), np.outer(np.cos(e), np.sin(a))], -1)
    q = np.repeat([[1, 1], [-1, 1], [-1, -1], [1, -1]], seg + 1, 0)
    s = np.stack([np.tile(q[:, 0], (len(e), 1)), np.repeat(np.repeat([-1, 1], seg + 1)[:, None], len(a), 1), np.tile(q[:, 1], (len(e), 1))], -1)
    pos, nor = (s * (h - r) + way * r).reshape(-1, 3), way.reshape(-1, 3)
    n, idx = len(a), []
    for i in range(len(e) - 1):
        for j in range(n):
            p, k = i * n + j, i * n + (j + 1) % n
            idx += [(p, p + n, k), (k, p + n, k + n)]
    for base in (0, (len(e) - 1) * n):
        c4 = [base + k * (seg + 1) for k in range(4)]
        idx += [(c4[0], c4[1], c4[2]), (c4[0], c4[2], c4[3])]
    return pos @ rot.T + A(c, float), nor @ rot.T, A(idx)


def ball(c, half, lat=7, lon=12, rot=I3, low=-1.0):
    """An egg. `low` cuts it flat below that share of its height."""
    e = np.linspace(-pi / 2, pi / 2, lat)[:, None]
    a = np.arange(lon)[None] * 2 * pi / lon
    d = np.stack([np.cos(e) * np.cos(a), np.sin(e) * np.ones_like(a), np.cos(e) * np.sin(a)], -1)
    n = unit(d / A(half, float))
    d[..., 1] = d[..., 1].clip(low)
    pos, nor, idx = rings(d * A(half, float), n)
    return pos @ rot.T + A(c, float), nor @ rot.T, idx


def rod(a, b, r0, r1=None, sides=8):
    a, b = A(a, float), A(b, float)
    r1 = r0 if r1 is None else r1
    d = unit(b - a)
    e = min(r0, r1) * .4
    pos, nor, idx = sweep([a, a + d * .0001, a + d * e, b - d * e, b - d * .0001, b], [r0 * .02, r0 * .72, r0, r1, r1 * .72, r1 * .02], None, sides,
                          Z if abs(d[2]) < .8 else X)
    return pos, nor, idx


def pipe(points, r, steps=4, sides=7, normal=Z):
    return sweep(smooth_path(A(points, float), steps), r, None, sides, normal)


def hoop(c, r, thick, rot=I3, n=24, sides=6, depth=None, arc=(0, 2 * pi)):
    a = np.linspace(*arc, n + 1)
    p = np.c_[r * np.cos(a), 0 * a, r * np.sin(a)] @ rot.T + A(c, float)
    whole = arc[1] - arc[0] > 2 * pi - 1e-6
    return loop(p, thick, depth, sides, rot @ Y) if whole else sweep(p, thick, depth, sides, rot @ Y)


def plate(outline, z0, z1, bevel=.015, rot=I3, at=(0, 0, 0)):
    """A flat piece seen from +Z: a convex outline, its front edge softened."""
    o = A(outline, float)
    mid = o.mean(0)
    after = np.roll(o, -1, 0)
    if (o[:, 0] * after[:, 1] - o[:, 1] * after[:, 0]).sum() < 0:
        o = o[::-1]
    t = np.roll(o, -1, 0) - np.roll(o, 1, 0)
    n = unit(np.c_[t[:, 1], -t[:, 0]])
    k = len(o)
    rows = [(o, z0, 1, 0), (o, z1 - bevel, 1, 0), (o - n * bevel * .35, z1 - bevel * .35, .7, .7), (o - n * bevel, z1, .15, 1)]
    pos = np.concatenate([np.c_[p, np.full(k, z)] for p, z, _, _ in rows] + [[[*mid, z1]]])
    nor = np.concatenate([np.c_[n * a, np.full(k, b)] for _, _, a, b in rows] + [[[0, 0, 1.0]]])
    idx = []
    for i in range(3):
        for j in range(k):
            p, q = i * k + j, i * k + (j + 1) % k
            idx += [(p, q, p + k), (q, q + k, p + k)]
    idx += [(3 * k + j, 3 * k + (j + 1) % k, 4 * k) for j in range(k)]
    return pos @ rot.T + A(at, float), unit(nor) @ rot.T, A(idx)


def pill(w, h, r, n=5):
    """The outline of a round-cornered card."""
    a = np.concatenate([np.linspace(0, pi / 2, n) + k * pi / 2 for k in range(4)])
    s = np.repeat([[1, 1], [-1, 1], [-1, -1], [1, -1]], n, 0)
    return s * (w / 2 - r, h / 2 - r) + np.c_[np.cos(a), np.sin(a)] * r


def disc(r, n=20):
    a = np.arange(n) * 2 * pi / n
    return np.c_[np.cos(a), np.sin(a)] * r


def flat(grid, up=(0, 1, 0)):
    """An open sheet, one side, facing `up`."""
    pos, nor, idx = sheet(grid, False)
    if (nor @ A(up, float)).sum() < 0:
        nor = -nor
    return pos, nor, idx


def drape(points, wide, thick=.004, cols=9, wave=.0, at_x=0.0):
    """A runner over an edge: `points` are (y, z) from the back to the hanging end."""
    path = smooth_path(np.c_[np.zeros(len(points)), A(points, float)], 3)
    x = np.linspace(-wide / 2, wide / 2, cols)
    fall = np.linspace(0, 1, len(path))**4
    g = np.stack([np.c_[at_x + x, np.full(cols, p[1]), p[2] + wave * f * np.sin(x * 40)] for p, f in zip(path, fall)])
    return cloth(g, thick)


class Prop(Person):
    def __init__(self, name, seed=1):
        super().__init__(name, {}, (.50, .40, .42))
        self.rng = np.random.default_rng(seed)

    def put(self, color, shape, finish="satin", part="body", tint=None, vary=.0):
        c = (rgb(color) * (1 + self.rng.uniform(-vary, vary))).clip(0, 1) * 255
        self.add(part, "#%02X%02X%02X" % tuple(c.astype(int)), shape, finish, tint)

    def box(self, color, c, size, r=.02, finish="satin", rot=I3, seg=1, vary=.0, part="body"):
        self.put(color, rbox(c, size, r, rot, seg), finish, part, None, vary)

    def lathe(self, color, profile, at=(0, 0, 0), rot=I3, sides=16, finish="satin", e=.006, part="body", tint=None):
        self.put(color, turn(crisp(profile, e), sides, rot, at), finish, part, tint)

    def knob(self, at, r=.018, color=BRASS, rot=FRONT):
        self.lathe(color, [(0, 0), (r * .45, 0), (r * .45, r * .7), (r, r * 1.0), (r * .85, r * 1.7), (0, r * 1.9)], at, rot, 9, "metal", 0)

    def planks(self, color, x, y, z, along, count, thick, gap=.004, r=.012, vary=.07, axis=2):
        """Boards side by side from the low to the high end of `axis`; x, y, z are (low, high) pairs."""
        low, high = A([x[0], y[0], z[0]], float), A([x[1], y[1], z[1]], float)
        step = (high[axis] - low[axis]) / count
        for i in range(count):
            a, b = low.copy(), high.copy()
            a[axis], b[axis] = low[axis] + step * i + gap / 2 * (i > 0), low[axis] + step * (i + 1) - gap / 2 * (i < count - 1)
            self.box(color, (a + b) / 2, b - a, r, vary=vary)

    def bake(self):
        """The cast's contact shade over a longer reach, warm toward the floor."""
        every = np.concatenate([b[2] for b in self.bits])
        room = max(1.6, np.ptp(every, 0).max() * 1.5)
        for b in self.bits:
            b[2] = b[2] / room
        held = [b for b in self.bits if b[1] == "glow" or b[1] in SEE]
        self.bits = [b for b in self.bits if b[1] != "glow" and b[1] not in SEE]
        super().bake(strength=.9)
        self.bits += held
        for b in self.bits:
            b[2] = b[2] * room

    def write(self, most=8000, trim=(1, 1, 1), room=250):
        """`trim` takes a hair off a side whose knobs or leaves pass the old piece's size."""
        self.bake()
        for b in self.bits:
            b[2] = b[2] * trim
        doc = {"asset": {"version": "2.0", "generator": "out-of-spec dome props"}, "scene": 0, "scenes": [{"nodes": [0]}],
               "nodes": [{"name": self.name, "children": []}], "meshes": [], "materials": [], "accessors": [], "bufferViews": []}
        blob, finishes, tris = bytearray(), [], 0

        def view(a, kind, comp, target, **more):
            blob.extend(b"\0" * (-len(blob) % 4))
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
            blob.extend(a.tobytes())
            doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp,
                                     "count": a.size if kind == "SCALAR" else len(a), "type": kind, **more})
            return len(doc["accessors"]) - 1
        for part in sorted({b[0] for b in self.bits}):
            prims = []
            for finish in sorted({b[1] for b in self.bits if b[0] == part}):
                chunk = [b for b in self.bits if b[0] == part and b[1] == finish]
                base = np.cumsum([0] + [len(b[2]) for b in chunk])
                pos = np.concatenate([b[2] for b in chunk]).astype("<f4")
                nor = np.concatenate([b[3] for b in chunk])
                size = np.linalg.norm(nor, axis=1)
                assert (size > 1e-6).all(), (self.name, part, finish)
                nor = (nor / size[:, None]).astype("<f4")
                col = np.concatenate([b[5] for b in chunk])
                col = np.c_[np.round(col * 255), np.full(len(col), 255)].astype("u1")
                idx = np.concatenate([b[4] + k for b, k in zip(chunk, base)])
                assert np.isfinite(pos).all() and len(pos) < 65535
                if finish not in finishes:
                    finishes.append(finish)
                    look = {"name": finish, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, SEE.get(finish, 1)],
                            "metallicFactor": 0.0, "roughnessFactor": ROUGH[finish]}}
                    if finish in SEE:
                        look["alphaMode"] = "BLEND"
                    doc["materials"].append(look)
                prims.append({"attributes": {"POSITION": view(pos, "VEC3", 5126, 34962, min=pos.min(0).tolist(), max=pos.max(0).tolist()),
                                             "NORMAL": view(nor, "VEC3", 5126, 34962), "COLOR_0": view(col, "VEC4", 5121, 34962, normalized=True)},
                              "indices": view(idx.reshape(-1).astype("<u2"), "SCALAR", 5123, 34963), "material": finishes.index(finish)})
                tris += len(idx)
            doc["meshes"].append({"name": part, "primitives": prims})
            doc["nodes"].append({"name": part, "mesh": len(doc["meshes"]) - 1})
            doc["nodes"][0]["children"].append(len(doc["nodes"]) - 1)
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["buffers"] = [{"byteLength": len(blob)}]
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        path = OUT / f"{self.name}.glb"
        path.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A) + text
                         + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
        every = np.concatenate([b[2] for b in self.bits if b[0] == "body"] or [b[2] for b in self.bits])
        low, high = every.min(0), every.max(0)
        print(f"{path.name}: {tris:,} triangles, {sum(len(m['primitives']) for m in doc['meshes'])} surfaces, {path.stat().st_size // 1024} KB, "
              f"x {low[0]:.3f}..{high[0]:.3f}, y {low[1]:.3f}..{high[1]:.3f}, z {low[2]:.3f}..{high[2]:.3f}")
        assert tris <= most and path.stat().st_size < room * 1024
