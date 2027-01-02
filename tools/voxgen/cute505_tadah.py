"""The town of Ta-Dah for the cute look: homes, tower, stall, signs, yard, heap, wall, lamps, ground and rocks.
Meters, x right, y up, the front at +Z, each thing standing on the floor at y 0 where the game puts it.
One model holds many parts, and scripts/world/hullabaloo_town.gd picks them by name. No words in any of them.
Run: python cute505_tadah.py [homes gantry stall signs yard heap wall ground rocks house]
"""
from contextlib import contextmanager

from prop497_kit import *

# The town's own paints (HullabalooTown).
FLOOR, SAND, TEAL, MAGENTA, MUSTARD = "#D98F80", "#F6DDB8", "#22A79C", "#E0307C", "#F5B921"
CREAM, PLUM, SAGE, ORANGE, RUST = "#FFE9C4", "#8E4A8C", "#8FB798", "#E8743B", "#B9502F"
WOOD, INK, LIT, BULB, BRASS = "#A86A3E", "#3A2440", "#7FF0E0", "#FFE08A", "#E9A92C"
DEEP, MOSS, SHADE, DUST, IRON = "#137068", "#6E9A7B", "#6E2A5C", "#C9776B", "#8FA3A0"
EMIT = {"glow": (.05, .42, .36), "bulb": (.42, .26, .05)}
ROUGH = {"satin": .7, "metal": .4, "cloth": .95, "glow": .4, "bulb": .4}


class Town(Prop):
    def __init__(self, name, seed=1):
        super().__init__(name, seed)
        self.shade = A((.42, .30, .42))
        self.kept = []
        self.now, self.turn, self.move = "body", I3, np.zeros(3)

    def part(self, name):
        self.now = name
        return self

    @contextmanager
    def at(self, move=(0, 0, 0), rot=I3, size=1.0):
        """Everything put inside stands at `move`, turned and scaled. A size of (-1, 1, 1) is its mirror."""
        old = self.turn, self.move
        self.move = self.move + self.turn @ A(move, float)
        self.turn = self.turn @ A(rot) @ np.diag(np.broadcast_to(A(size, float), 3))
        yield
        self.turn, self.move = old

    def add(self, part, color, shape, finish="satin", tint=None):
        for pos, nor, idx in shape if isinstance(shape, list) else [shape]:
            pos, nor = A(pos, float), A(nor, float)
            light = None if tint is None else tint(pos, nor)
            done = pos @ self.turn.T + self.move, unit(nor @ np.linalg.inv(self.turn)), idx
            super().add(self.now if part == "body" else part, color, done, finish, None if tint is None else lambda p, n: light)

    def stud(self, at, rot=I3, r=.055, color=BRASS):
        """A rivet; its head looks along the turned +Z."""
        prof = A([(1.0, -.35), (.80, .55), (0, .85)]) * r
        self.put(color, turn(prof, 5, rot @ FRONT, at), "metal")

    def bulb(self, at, r=.10, rot=I3):
        self.put(BRASS, turn(A([(1.15, -.5), (1.15, .1), (.8, .35)]) * r, 8, rot @ FRONT, at), "metal")
        self.put(BULB, ball(A(at, float) + rot @ (0, 0, r * .55), (r, r, r), 5, 8), "bulb")

    def lit(self, at, w, h, rot=I3, frame=CREAM, thick=.07, r=None, deep=.05, fine=4, seam=None):
        """A lit window in a round frame, and the shine on its glass."""
        r = min(w, h) / 2 * (.98 if r is None else r)
        with self.at(at, rot):
            line = pill(w, h, r, fine)
            self.put(LIT, plate(line * .97, -.10, deep * .35, .012), "glow", tint=lambda p, n: .84 + .16 * (p[:, 1] > 0))
            ring = np.c_[line, np.full(len(line), deep * .35)]
            self.put(frame, rolled(ring, thick * .5, thick * .8, min(fine + 1, 5), Z, seam=seam))

    def awning(self, w, deep, drop, one, two=CREAM, count=7, hang=.24, thick=.05):
        """A striped roof of cloth from its back edge at (y 0, z 0) out to z `deep`, with a scalloped hem."""
        t = np.linspace(0, 1, 3)
        top = np.c_[-drop * t**1.35, deep * t]
        each = w / count
        for i in range(count):
            x0 = -w / 2 + each * i
            u = np.linspace(-1, 1, 5)
            rows = [np.c_[x0 + each / 2 + u * each / 2, np.full(5, y), np.full(5, z)] for y, z in top]
            for k in (.5, 1.0):
                low = hang * k * np.sqrt((1 - (u * .98)**2).clip(0)) ** (1.2 if k > .5 else .6)
                rows.append(np.c_[x0 + each / 2 + u * each / 2, top[-1, 0] - np.maximum(low, hang * .22 * k), np.full(5, deep + .02 + .02 * k)])
            self.put(one if i % 2 == 0 else two, cloth(A(rows), thick), "cloth")

    @contextmanager
    def bright(self):
        """What is put in here keeps its color: a wide flat face takes the shade of its corners all over."""
        first = len(self.bits)
        yield
        self.kept += self.bits[first:]

    def write(self, most, big_kb=900):
        colors = [bit[5].copy() for bit in self.kept]
        self.bake()
        for bit, color in zip(self.kept, colors):
            assert len(bit[5]) == len(color)
            bit[5] = color
        doc = {"asset": {"version": "2.0", "generator": "out-of-spec town"}, "scene": 0, "scenes": [{"nodes": [0]}],
               "nodes": [{"name": self.name, "children": []}], "meshes": [], "materials": [], "accessors": [], "bufferViews": []}
        blob, finishes, tris, said = bytearray(), [], 0, []

        def view(a, kind, comp, target, **more):
            blob.extend(b"\0" * (-len(blob) % 4))
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
            blob.extend(a.tobytes())
            doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp,
                                     "count": a.size if kind == "SCALAR" else len(a), "type": kind, **more})
            return len(doc["accessors"]) - 1
        for part in sorted({b[0] for b in self.bits}):
            prims, mine = [], 0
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
                    look = {"name": finish, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": ROUGH[finish]}}
                    if finish in EMIT:
                        look["emissiveFactor"] = EMIT[finish]
                    doc["materials"].append(look)
                prims.append({"attributes": {"POSITION": view(pos, "VEC3", 5126, 34962, min=pos.min(0).tolist(), max=pos.max(0).tolist()),
                                             "NORMAL": view(nor, "VEC3", 5126, 34962), "COLOR_0": view(col, "VEC4", 5121, 34962, normalized=True)},
                              "indices": view(idx.reshape(-1).astype("<u2"), "SCALAR", 5123, 34963), "material": finishes.index(finish)})
                mine += len(idx)
            tris += mine
            every = np.concatenate([b[2] for b in self.bits if b[0] == part])
            said.append(f"  {part}: {mine:,} in {len(prims)}, from {every.min(0).round(2)} to {every.max(0).round(2)}")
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
        print(f"{path.name}: {tris:,} triangles, {path.stat().st_size // 1024} KB", *said, sep="\n")
        assert tris <= most and path.stat().st_size < big_kb * 1024


def rolled(points, *more, seam=None):
    """`loop` for an outline that does not name its first point twice. It starts halfway along an edge, so the seam lies straight."""
    p = A(points, float)
    if np.allclose(p[0], p[-1]):
        p = p[:-1]
    k = np.linalg.norm(np.roll(p, -1, 0) - p, axis=1).argmax() if seam is None else seam
    p = np.roll(p, -k - 1, 0)
    mid = (p[0] + p[-1]) / 2
    return loop(np.r_[[mid], p, [mid]], *more)


def star(n, out, inn, start=pi / 2):
    a = start + np.arange(2 * n) * pi / n
    return np.c_[np.cos(a), np.sin(a)] * np.where(np.arange(2 * n) % 2, inn, out)[:, None]


def away(profile, y, angle):
    """Where a turned wall is at height y, `angle` from the front, and a frame whose +Z looks out of it."""
    p = A(profile, float)
    k = int(np.clip(np.searchsorted(p[:, 1], y) - 1, 0, len(p) - 2))
    s = (y - p[k, 1]) / max(p[k + 1, 1] - p[k, 1], 1e-9)
    r = p[k, 0] + (p[k + 1, 0] - p[k, 0]) * s
    lean = np.arctan2(p[k, 0] - p[k + 1, 0], p[k + 1, 1] - p[k, 1])
    return A([r * sin(angle), y, r * cos(angle)]), turned(angle) @ turned(-lean, 0)


def blossom(b, at, color, r=.09):
    b.put(color, ball(at, (r, r * .85, r), 4, 6), "cloth")


def planter(b, w, colors, seed=1):
    """A flower box, its back at z 0."""
    rng = np.random.default_rng(seed)
    b.box(WOOD, (0, 0, .11), (w, .20, .22), .03)
    b.box(BRASS, (0, .03, .225), (w * .9, .05, .02), .008, "metal")
    many = max(3, round(w / .15))
    for i in range(many):
        x = (i + .5) * w / many - w / 2
        b.put(MOSS, ball((x, .11, .11), (.10, .09, .11), 4, 6), "cloth")
        blossom(b, (x + rng.uniform(-.03, .03), .20 + .05 * (i % 2), .13 + rng.uniform(-.04, .05)), colors[i % len(colors)], .075)


def door(b, trim, color=TEAL, tall=1.45, wide=.92):
    """A round-topped door in its frame, with a step, a lit pane and a knob. The wall is at z 0."""
    def arch(w, h):
        a = np.linspace(0, pi, 11)
        return np.r_[[[w / 2, 0]], np.c_[np.cos(a) * w / 2, h - w / 2 + np.sin(a) * w / 2], [[-w / 2, 0]]]
    out = arch(wide + .20, tall + .12)
    b.put(INK, plate(arch(wide, tall), -.50, -.02, .01))
    b.put(color, plate(arch(wide * .94, tall - .02), -.02, .035, .02))
    for x in (-.17, .17):
        b.put(color, rod((x, .08, .036), (x, tall * .93, .036), .014, sides=5), tint=lambda p, n: np.full(len(p), .62))
    b.put(trim, sweep(np.c_[out, np.full(len(out), .02)], .085, .13, 6, Z))
    b.lit((0, tall * .68, .04), .40, .30, frame=CREAM, thick=.075, deep=.03)
    b.knob((wide * .33, tall * .43, .035), .055)
    a = np.linspace(-pi / 2, pi / 2, 12)
    for r, y0, y1 in ((.80, 0, .09), (.62, .09, .18)):
        half = np.c_[np.sin(a) * r, -np.cos(a) * r * .62]
        b.put(SAND, plate(half, y0, y1, .025, turned(-pi / 2, 0)))


def chimney(b, at, high, color, cap=RUST, r=.15):
    x, y, z = at
    b.lathe(color, [(r * 1.15, y - .15), (r * 1.15, y + .06), (r, y + .10), (r * .92, y + high)], (x, 0, z), sides=10)
    b.lathe(cap, [(r * 1.0, y + high - .02), (r * 1.5, y + high), (r * 1.5, y + high + .08), (r * .9, y + high + .10)], (x, 0, z), sides=10)
    b.lathe(cap, [(0, y + high + .16), (r * 1.7, y + high + .17), (r * 1.55, y + high + .22), (0, y + high + .38)], (x, 0, z), sides=10)
    for a in range(3):
        c, s = cos(a * 2.1), sin(a * 2.1)
        b.put(INK, rod((x + c * r * .9, y + high, z + s * r * .9), (x + c * r * .9, y + high + .2, z + s * r * .9), .02, sides=4))


def mast(b, at, high, color=BRASS, r=.13):
    """A thin pole with a lit ball, as on every roof in town."""
    x, y, z = at
    b.put(color, rod((x, y - .05, z), (x, y + high, z), .035, .028, 6), "metal")
    b.lathe(color, [(0, y - .03), (.12, y - .02), (.10, y + .06), (.03, y + .10)], (x, 0, z), sides=9, finish="metal")
    b.put(color, hoop((x, y + high * .55, z), .06, .025, n=8, sides=5), "metal")
    b.lathe(color, [(.03, y + high - .04), (r * .75, y + high), (r * .8, y + high + .05)], (x, 0, z), sides=9, finish="metal")
    b.put(LIT, ball((x, y + high + r * .95, z), (r, r, r), 7, 10), "glow")


def roof(b, profile, color, sides=26, ribs=8, dark=None, start=0.0):
    """Each house keeps its cap. A sage rim and a scalloped cream cord bind the panels together."""
    p = A(profile, float)
    b.lathe(color, p, sides=sides, e=0, tint=lambda q, n: .86 + .2 * (n[:, 1] > .75))
    r, y = p[0]
    b.put(dark or MOSS, hoop((0, y, 0), r, .085, n=sides, sides=5, depth=.105))
    # The cord rises at each seam, then dips over the panel between seams. Six steps a wave keep it round.
    angle = np.linspace(0, 2 * pi, ribs * 6 + 1)
    height = y + .05 * np.cos(ribs * angle)
    edge = np.c_[(r + .068) * np.cos(start + angle), height, (r + .068) * np.sin(start + angle)]
    b.put(CREAM, loop(edge, .043, .047, 4))
    for i in range(ribs):
        a = start + 2 * pi * i / ribs
        line = [(r * cos(a), y + .004, r * sin(a)) for r, y in p[:-1]]
        b.put(color, sweep(A(line), .035, .025, 5, A([-sin(a), 0, cos(a)])), tint=lambda q, n: np.full(len(q), .70))


def rivets(b, profile, y, many, r=.05, color=BRASS, skip=(), start=0.0):
    for i in range(many):
        a = start + 2 * pi * i / many
        if not any(abs((a - s + pi) % (2 * pi) - pi) < w for s, w in skip):
            b.stud(*away(profile, y, a), r, color)


def dome_curve(r, high, low, power=1.0, n=9, top=pi / 2):
    a = np.linspace(0, top, n)
    return [(r * cos(t)**power, low + high * sin(t)) for t in a]


def pipework(b, points, r=.07, color=BRASS):
    b.put(color, pipe(points, r, 3, 7), "metal")


def home_dome(b, trim, flower, extra):
    """The round one: a white dome with a sage cap, as in the brochure."""
    wall = [(1.70, 0), (1.70, .22), (1.64, .26), (1.64, .95)] + dome_curve(1.64, 1.45, .95, .92, 9)[1:]
    b.lathe(SAGE, [(1.60, 0), (1.73, .02), (1.73, .24), (1.62, .28)], sides=28)
    body = wall[2:]
    cut_ = 7
    b.lathe(CREAM, body[:cut_ + 2], sides=30, e=0)
    cap = [(r + .035, y + .02) for r, y in dome_curve(1.64, 1.45, .95, .92, 9) if y > 1.75]
    cap[-1] = (0, cap[-1][1])
    roof(b, cap, MAGENTA if extra else TEAL, 28, 7, start=.25)
    rivets(b, body, 1.05, 11, skip=((0, .75),), start=.2)
    b.put(trim, hoop((0, .80, 0), 1.655, .045, n=30, sides=5, depth=.035, arc=(-pi / 2 + .5 + pi, 3 * pi / 2 - .5 + pi)))
    with b.at((0, 0, 1.60)):
        door(b, trim)
        with b.at((0, 2.03, -.42)):
            b.awning(1.60, .86, .30, trim, count=7, hang=.18)
        for s in (-1, 1):
            b.put(BRASS, rod((s * .78, 1.30, -.12), (s * .78, 1.60, .50), .03, sides=6), "metal")
    for s in (-1, 1):
        p, R = away(body, 1.36, s * .92)
        b.lit(p + R @ (0, 0, .03), .78, .54, R, SAGE, .12)
        p, R = away(body, .80, s * .92)
        with b.at(p, R):
            planter(b, .72, flower, 3 + s)
    for a in (-.42, .42):
        p, R = away(body, 2.16, a)
        b.lit(p + R @ (0, 0, .045), .36, .16, R, MOSS, .06)
    chimney(b, (-.72, 2.02, -.5), .62, CREAM, RUST)
    mast(b, (.0, 2.42, 0), .42)
    pipework(b, [(1.62, .35, -.45), (1.80, .55, -.50), (1.72, 1.25, -.52), (1.45, 1.75, -.5), (1.1, 2.05, -.46)], .065)
    if extra:
        p, R = away(body, .62, -1.55)
        with b.at(p, R):
            b.box(RUST, (0, 0, .02), (.6, .5, .05), .02)
            for x in (-.24, .24):
                for y in (-.19, .19):
                    b.stud((x, y, .045), r=.035)


def home_tall(b, trim, flower, roof_color):
    """The tall one: two floors of drum, a gallery, and a hat."""
    wall = [(1.46, 0), (1.46, .3), (1.38, .34), (1.34, 1.80), (1.30, 1.86), (1.18, 1.9), (1.14, 2.95), (1.10, 3.05)]
    b.lathe(PLUM if roof_color == MUSTARD else DEEP, [(1.38, 0), (1.52, .02), (1.52, .26), (1.38, .32)], sides=24)
    b.lathe(CREAM, wall[2:4], sides=28, e=0)
    b.lathe(CREAM, [(1.18, 1.85), (1.13, 3.0)], sides=26, e=0)
    # The gallery round the upper floor.
    b.lathe(trim, [(1.30, 1.70), (1.60, 1.78), (1.62, 1.90), (1.10, 1.91)], sides=28)
    b.put(BRASS, hoop((0, 2.28, 0), 1.55, .04, n=28, sides=5), "metal")
    for i in range(14):
        a = 2 * pi * (i + .5) / 14
        b.put(CREAM, rod((1.55 * cos(a), 1.88, 1.55 * sin(a)), (1.55 * cos(a), 2.28, 1.55 * sin(a)), .032, sides=5))
    hat = [(1.27, 2.94), (1.20, 3.10), (.94, 3.42), (.56, 3.68), (.26, 3.78), (0, 3.80)]
    roof(b, hat, roof_color, 26, 8, start=.2)
    b.lathe(CREAM, [(1.10, 2.92), (1.23, 2.93), (1.27, 2.96)], sides=26, e=0)
    rivets(b, wall, .48, 11, skip=((0, .8),), start=.17)
    rivets(b, wall, 1.58, 11, skip=((0, .8),), start=.17)
    with b.at((0, 0, 1.36)):
        door(b, trim)
        with b.at((0, 1.80, .02)):
            b.awning(1.5, .66, .16, roof_color if roof_color != MUSTARD else trim, count=7, hang=.16)
    for a in (-1.02, 1.02):
        p, R = away(wall, 1.08, a)
        b.lit(p + R @ (0, 0, .03), .60, .60, R, trim, .12)
    for a in (-.82, 0, .82):
        p, R = away([(1.18, 1.85), (1.13, 3.0)], 2.40, a)
        b.lit(p + R @ (0, 0, .04), .50, .52, R, trim, .10)
    for a in (-.40, .40):
        with b.at(*away([(1.58, 1.5), (1.58, 2.4)], 1.98, a)):
            planter(b, .62, flower, 7)
    # A pipe that goes up the side, takes a turn for the fun of it, and goes in again.
    pipework(b, [(-1.40, .4, .35), (-1.62, .55, .38), (-1.62, 1.35, .38), (-1.66, 1.7, .36), (-1.70, 2.35, .34), (-1.45, 2.62, .3), (-1.12, 2.62, .24)], .075)
    for y in (.75, 1.25):
        b.put(RUST, hoop((-1.62, y, .38), .085, .035, n=8, sides=5, depth=.03))
    chimney(b, (.62, 3.35, -.42), .50, CREAM, trim)
    mast(b, (0, 3.74, 0), .46)


def home_twin(b, trim, flower):
    """The double one: a big dome with a small one grown out of it, and a terrace on top."""
    big = [(1.22, .26), (1.22, 1.15)] + dome_curve(1.22, 1.20, 1.15, .9, 8)[1:]
    small = [(.86, .20), (.86, .68)] + dome_curve(.86, .78, .68, .9, 7)[1:]
    with b.at((-.42, 0, -.12)):
        b.lathe(SAGE, [(1.20, 0), (1.32, .02), (1.32, .24), (1.20, .29)], sides=26)
        b.lathe(CREAM, big[:6], sides=26, e=0)
        cap = [(r + .035, y + .02) for r, y in dome_curve(1.22, 1.20, 1.15, .9, 8) if y > 1.65]
        cap[-1] = (0, cap[-1][1])
        roof(b, cap, SAGE, 24, 7, start=.1)
        rivets(b, big, 1.26, 10, skip=((0, .8),), start=.2)
        with b.at((0, 0, 1.20)):
            door(b, trim)
            with b.at((0, 1.98, -.20)):
                b.awning(1.45, .80, .26, trim, count=7, hang=.18)
        for a in (-1.12,):
            p, R = away(big, 1.02, a)
            # This frame sets the house's collision width. Equal chords can tie differently across platforms.
            b.lit(p + R @ (0, 0, .03), .62, .62, R, trim, .12, seam=6)
        p, R = away(big, 2.02, -.55)
        b.lit(p + R @ (0, 0, .045), .34, .16, R, MOSS, .06)
        p, R = away(big, 2.02, .35)
        b.lit(p + R @ (0, 0, .045), .34, .16, R, MOSS, .06)
        mast(b, (0, 2.34, 0), .46)
        chimney(b, (-.62, 1.95, -.35), .6, CREAM, RUST)
    with b.at((.80, 0, .10)):
        b.lathe(trim, [(.84, 0), (.94, .02), (.94, .18), (.84, .23)], sides=22)
        b.lathe(CREAM, small[:5], sides=22, e=0)
        cap = [(r + .03, y + .015) for r, y in dome_curve(.86, .78, .68, .9, 7) if y > 1.0]
        cap[-1] = (0, cap[-1][1])
        roof(b, cap, trim, 20, 6, start=.3)
        p, R = away(small, .76, .30)
        b.lit(p + R @ (0, 0, .03), .70, .44, R, SAGE, .11)
        p, R = away(small, .36, .30)
        with b.at(p, R):
            planter(b, .70, flower, 5)
        b.lit(A([.0, 1.50, 0]), .34, .34, turned(-pi / 2, 0), CREAM, .09)
    pipework(b, [(.42, 1.75, -.55), (.62, 2.05, -.55), (1.02, 2.0, -.55), (1.18, 1.65, -.5), (1.2, 1.2, -.42)], .07)


def homes():
    b = Town("tadah_homes", 505)
    b.part("teal_tall")
    home_tall(b, TEAL, [MAGENTA, MUSTARD, CREAM], ORANGE)
    b.part("magenta_dome")
    home_dome(b, MAGENTA, [MUSTARD, ORANGE, CREAM], True)
    b.part("plum_twin")
    home_twin(b, PLUM, [MUSTARD, MAGENTA])
    b.part("mustard_tall")
    with b.at(size=(-1, 1, 1)):
        home_tall(b, MAGENTA, [MUSTARD, CREAM, TEAL], MUSTARD)
    b.part("teal_dome")
    with b.at(size=(-1, 1, 1)):
        home_dome(b, TEAL, [MAGENTA, MUSTARD, CREAM], False)
    b.write(38500, 1500)


def bead(b, at, r=.11, rot=I3):
    """A small bulb in its cup, for the long rows: the front half only."""
    b.put(BULB, turn(A([(1.05, -.2), (.86, .6), (0, 1.0)]) * r, 7, rot @ FRONT, at), "bulb")


def frame(b, w, h, r, trim, face, bulbs, thick=.24, deep=.10, back=.16):
    """A board with a thick painted frame and bulbs all round it. Its face is at z `deep`, its middle at 0."""
    line = pill(w - thick, h - thick, max(r - thick / 2, .05), 6)
    with b.bright():
        b.put(face, plate(line, -back, deep, .01))
    b.put(trim, rolled(np.c_[line, np.full(len(line), .02)], thick / 2, (back + deep + .16) * .62, 8, Z))
    ends = np.r_[line, line[:1]]
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(ends, axis=0), axis=1))]
    for i in range(bulbs):
        s = far[-1] * (i + .5) / bulbs
        b.put(BULB, turn(A([(1.05, -.2), (.86, .6), (0, 1.0)]) * .10, 7, FRONT,
                         (np.interp(s, far, ends[:, 0]), np.interp(s, far, ends[:, 1]), deep + .155)), "bulb")


def lattice(b, x, high, color, foot=MUSTARD, wide=.52, z=-.08):
    """A leg for a big board: two posts with crossed braces, a prop behind, and round feet."""
    for s in (-1, 1):
        px = x + s * wide / 2
        b.put(color, rod((px, 0, z), (px, high, z), .065, sides=6))
        b.lathe(foot, [(.19, 0), (.19, .06), (.13, .14), (.05, .17)], (px, 0, z), sides=9)
    n = max(2, round(high / .62))
    for i in range(n):
        y0, y1 = .16 + (high - .2) * i / n, .16 + (high - .2) * (i + 1) / n
        s = 1 if i % 2 else -1
        b.put(foot, rod((x - s * wide / 2, y0, z + .03), (x + s * wide / 2, y1, z + .03), .038, sides=5))
    b.put(color, rod((x, high + .5, z - .10), (x, .05, z - 1.0), .06, sides=6))
    b.lathe(foot, [(.17, 0), (.17, .06), (.05, .12)], (x, 0, z - 1.0), sides=8)


def emblem(b, points, color, z0, z1, at=(0, 0), bevel=.03):
    b.put(color, plate(A(points) + A(at), z0, z1, bevel))


def signs():
    b = Town("tadah_signs", 5052)
    # The three big ones: 5.6 by 3.0, their middle 3.1 up. The words go on the right, at z .14.
    b.part("board_star")
    for x in (-1.9, 1.9):
        lattice(b, x, 1.75, CREAM)
    with b.at((0, 3.1, 0)):
        frame(b, 5.6, 3.0, .55, CREAM, MAGENTA, 24)
        at = (-1.68, .26)
        emblem(b, star(12, 1.42, 1.02), ORANGE, .20, .30, at)
        emblem(b, star(8, 1.20, .66, pi / 2), CREAM, .28, .38, at)
        emblem(b, star(5, .80, .40), MUSTARD, .36, .48, at)
        for x, y, r in ((-2.72, -1.12, .20), (-.62, 1.32, .22), (2.45, -1.30, .24)):
            emblem(b, star(4, r * 1.6, r * .5), MUSTARD, .22, .34, (x, y))
    b.part("board_rings")
    for x in (-1.9, 1.9):
        lattice(b, x, 1.75, CREAM, MAGENTA)
    with b.at((0, 3.1, 0)):
        frame(b, 5.6, 3.0, 1.15, ORANGE, DEEP, 24)
        with b.at((-1.62, .22, .30), turned(.38)):
            u = np.linspace(-pi / 2, pi / 2, 7)
            for i, color in enumerate((ORANGE, MUSTARD, CREAM, MUSTARD, ORANGE, MAGENTA)):
                b.put(color, turn(A([(cos(t) * .84, sin(t) * .84) for t in np.linspace(u[i], u[i + 1], 3)]), 20, turned(.25, 0)))
            ring = np.linspace(0, 2 * pi, 33)
            for r0, r1, color, lift in ((1.42, 1.16, CREAM, 0), (1.13, 1.0, MAGENTA, .004)):
                rows = [np.c_[np.cos(ring) * r, np.sin(ring) * r * .24, np.sin(ring) * -r * .55 + lift] for r in (r0, r1)]
                b.put(color, cloth(A(rows), .05))
        for x, y, r in ((-.42, 1.12, .20), (-2.42, -1.05, .16), (2.2, 1.12, .15), (2.35, -1.0, .2)):
            emblem(b, star(4, r * 1.6, r * .5), CREAM, .22, .32, (x, y))
    b.part("board_waves")
    for x in (-1.9, 1.9):
        lattice(b, x, 1.75, CREAM, TEAL)
    with b.at((0, 3.1, 0)):
        frame(b, 5.6, 3.0, .35, CREAM, MUSTARD, 24)
        emblem(b, star(14, .98, .74), ORANGE, .20, .30, (-1.72, .86))
        b.put(CREAM, plate(disc(.58, 20) + A((-1.72, .86)), .29, .37, .03))
        up = np.linspace(0, pi, 10)
        for row, many in enumerate((1, 2, 3, 8)):
            for k in range(many):
                at = A((-2.16 + .62 * k + (.31 if row in (0, 2) else 0) * (row != 3) - .1, -.02 - .37 * row))
                z = .10 + .07 * row
                for r, color, lift in ((.40, (PLUM, TEAL)[row % 2], 0), (.29, CREAM, .025), (.21, (PLUM, TEAL)[row % 2], .05)):
                    b.put(color, plate(np.c_[np.cos(up), np.sin(up)] * r + at, z, z + .07 + lift, 0))
    # The town's name: 4.4 by 1.4, its middle 3.5 up.
    b.part("board_town")
    for s in (-1, 1):
        for i in range(7):
            y0, y1 = .16 + i * .42, .16 + (i + 1) * .42
            b.lathe(MAGENTA if i % 2 else CREAM, [(.13, y0), (.13, y1)], (s * 1.7, 0, -.04), sides=10, e=0)
        b.lathe(MUSTARD, [(.34, 0), (.34, .10), (.22, .18), (.15, .30)], (s * 1.7, 0, -.04), sides=12)
        b.put(BRASS, pipe([(s * 1.7, 1.9, -.04), (s * 2.10, 2.0, -.04), (s * 2.18, 2.45, -.04), (s * 1.85, 2.72, -.04)], .05, 3, 6), "metal")
    with b.at((0, 3.5, 0)):
        frame(b, 4.7, 1.72, .80, MAGENTA, CREAM, 20, .26)
        for s in (-1, 1):
            emblem(b, star(5, .52, .25, pi / 2 + s * .25), MUSTARD, .04, .30, (s * 2.12, .72))
        emblem(b, star(7, .62, .36), ORANGE, -.06, .16, (0, 1.02))
        emblem(b, star(5, .40, .19), MUSTARD, .14, .30, (0, 1.04))
    # Small ones for the wall's top: 2.6 by 1.2, their middle at 0 and two legs below.
    for name, trim, face, r in (("small_arch", TEAL, CREAM, .58), ("small_square", MAGENTA, CREAM, .22), ("small_plum", PLUM, "#FFD86B", .40)):
        b.part(name)
        for x in (-.8, .8):
            b.put(CREAM, rod((x, -1.25, -.06), (x, -.5, -.06), .06, sides=6))
            b.lathe(MUSTARD, [(.14, -1.25), (.14, -1.19), (.05, -1.12)], (x, 0, -.06), sides=8)
        frame(b, 2.8, 1.36, r, trim, face, 12, .18, .06, .10)
        if name == "small_arch":
            emblem(b, star(5, .34, .16), MAGENTA, .0, .26, (-1.22, .58))
        elif name == "small_square":
            emblem(b, star(8, .34, .20), MUSTARD, .0, .26, (1.24, .56))
        else:
            b.put(MAGENTA, plate(disc(.20, 14) + A((1.26, .52)), 0, .27, .03))
    b.write(26000, 900)


def gantry():
    b = Town("tadah_gantry", 5051)
    b.part("tower")
    top = 4.80

    def corner(sx, sz, y):
        half = 1.12 - .30 * y / top
        return A([sx * half, y, sz * half])
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.lathe(MUSTARD, [(.34, 0), (.34, .12), (.24, .22), (.17, .34)], (sx * 1.12, 0, sz * 1.12), sides=10)
            b.put(CREAM, rod(corner(sx, sz, .1), corner(sx, sz, top), .125, .105, 8))
    levels = [.30, 1.75, 3.15, 4.55]
    for a in range(4):
        R = turned(a * pi / 2)
        for i, y in enumerate(levels):
            p, q = R @ corner(-1, 1, y), R @ corner(1, 1, y)
            if i:
                b.put(MAGENTA, rod(p, q, .085, sides=6))
                for end in (p, q):
                    b.put(TEAL, ball(end, (.20, .16, .20), 5, 8))
        for i in range(3):
            lo, hi = levels[i], levels[i + 1]
            for s in (-1, 1):
                b.put(ORANGE if a in (0, 3) else RUST, rod(R @ corner(-s, 1, lo), R @ corner(s, 1, hi), .05, sides=5))
            mid = R @ ((corner(-1, 1, lo) + corner(1, 1, hi)) / 2)
            b.put(BRASS, turn(A([(.17, -.07), (.17, .06), (0, .09)]), 9, R @ FRONT, mid), "metal")
    # Stairs up the front, back and forth.
    for i in range(3):
        y0, y1 = (levels[i] if i else 0), levels[i + 1]
        s = 1 if i % 2 == 0 else -1
        half0, half1 = 1.0 - .30 * y0 / top, 1.0 - .30 * y1 / top
        z = 1.36 - .30 * (y0 + y1) / 2 / top
        a, c = A([-s * half0, y0, z]), A([s * half1, y1, z])
        for k in (-.02, .40):
            b.put(TEAL, rod(a + (0, .02, k), c + (0, 0, k), .045, sides=5))
        for k in range(8):
            p = a + (c - a) * (k + .7) / 8
            b.box(CREAM, p + (0, .03, .19), (.24, .05, .42), .012)
        b.put(BRASS, rod(a + (0, .55, .40), c + (0, .55, .40), .03, sides=5), "metal")
        for k in (.05, .5, .95):
            p = a + (c - a) * k + (0, 0, .40)
            b.put(BRASS, rod(p, p + (0, .55, 0), .024, sides=4), "metal")
        b.box(TEAL, c + (s * .10, .0, .19), (.44, .07, .50), .02)
    # The platform, its rail, and bulbs round its edge.
    deck = pill(3.0, 3.0, .55, 5)
    b.put(TEAL, plate(deck, top, top + .24, .05, turned(-pi / 2, 0)))
    b.put(CREAM, plate(deck * .955, top + .24, top + .262, .01, turned(-pi / 2, 0)))
    line = np.c_[deck[:, 0] * .94, np.full(len(deck), top + .86), deck[:, 1] * .94]
    b.put(MUSTARD, rolled(line, .05, .05, 6, Y))
    ends = np.r_[deck, deck[:1]]
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(ends, axis=0), axis=1))]
    for i in range(20):
        s = far[-1] * (i + .5) / 20
        x, z = np.interp(s, far, ends[:, 0]), np.interp(s, far, ends[:, 1])
        out = turned(np.arctan2(x, z))
        bead(b, (x, top + .12, z), .11, out)
        if i % 2:
            b.put(MUSTARD, rod((x * .94, top + .25, z * .94), (x * .94, top + .84, z * .94), .035, sides=5))
    # Two long banners with a star, hung in front of the back corners.
    for s in (-1, 1):
        with b.at((s * 1.34, top + .02, 1.40)):
            u = np.linspace(-1, 1, 7)
            rows = [np.c_[u * .36, np.full(7, -y - .22 * k * (1.1 - np.abs(u))), .06 * np.sin(u * 4 + y * 2.2)] for y, k in ((0, 0), (.6, 0), (1.2, 0), (1.75, 0), (1.75, 1))]
            b.put(MAGENTA if s < 0 else PLUM, cloth(A(rows), .05), "cloth")
            b.put(CREAM, plate(star(5, .28, .125) + A((0, -.80)), .06, .13, .015))
            b.put(BRASS, rod((-.46, .02, 0), (.46, .02, 0), .045, sides=6), "metal")
    # What the horn turns on: a yoke, a drum, and the crank.
    b.lathe(PLUM, [(.62, 5.05), (.62, 5.20), (.42, 5.30), (.30, 5.34), (.27, 5.62)], (-.5, 0, 0), sides=14)
    with b.at((-.5, 6.0, 0), turned(np.radians(-28))):
        for s in (-1, 1):
            b.put(PLUM, pipe([(0, -.42, s * .10), (0, -.40, s * .44), (0, -.2, s * .60), (0, .06, s * .60)], .085, 3, 7))
            b.put(BRASS, turn(A([(.15, -.05), (.15, .08), (0, .12)]), 9, turned(0 if s > 0 else pi), (0, 0, s * .62)), "metal")
    b.box(ORANGE, (.72, 5.36, .55), (.62, .60, .46), .05)
    b.lit((.72, 5.42, .79), .34, .20, frame=CREAM, thick=.06)
    b.put(BRASS, hoop((1.12, 5.50, .55), .24, .05, turned(pi / 2), 14, 5), "metal")
    b.put(BRASS, rod((1.0, 5.50, .55), (1.16, 5.50, .55), .05, sides=6), "metal")
    b.knob((1.18, 5.72, .55), .08, MAGENTA)
    # The horn in its own space: the bell opens along +Y, its mouth at 2.2.
    b.part("horn")
    y = np.linspace(-.95, 2.12, 12)
    r = .24 + 1.52 * ((y + .95) / 3.07) ** 3.1
    b.lathe(BRASS, [(0, -1.02), (.20, -1.0)] + list(zip(r, y)), sides=28, finish="metal", e=0)
    inner = list(zip(r - .07, y))[::-1]
    deep, bright = A((.26, .08, .22)), rgb(MUSTARD)
    b.lathe(MUSTARD, inner + [(0, inner[-1][1] + .02)], sides=28, finish="metal", e=0,
            tint=lambda p, n: deep + (bright - deep) * np.clip((p[:, 1:2] + .1) / 2.1, 0, 1) ** 1.3)
    b.put(ORANGE, hoop((0, 2.14, 0), 1.76, .10, n=28, sides=7))
    for at, thick in ((.15, .05), (1.05, .06), (-.45, .05)):
        b.put(MAGENTA, hoop((0, at, 0), np.interp(at, y, r) + .012, thick, n=22, sides=6))
    b.lathe(RUST, [(0, -1.42), (.30, -1.38), (.40, -1.22), (.36, -1.05), (.24, -.95)], sides=14)
    b.write(15000, 500)


def clock(b, at, r, color):
    with b.at(at, turned(-.35, 0)):
        b.put(color, plate(disc(r, 16), -.14, .02, .03))
        b.put(CREAM, plate(disc(r * .78, 16), .02, .035, .006))
        b.put(INK, rod((0, 0, .045), (0, r * .55, .045), .02, sides=4))
        b.put(INK, rod((0, 0, .045), (r * .4, r * .1, .045), .02, sides=4))
        for s in (-1, 1):
            b.put(BRASS, ball((s * r * .62, r * .95, -.05), (r * .32,) * 3, 5, 7), "metal")


def duck(b, at, s=1.0, color=MUSTARD, turn_=.4):
    with b.at(at, turned(turn_), s):
        b.put(color, ball((0, .15, 0), (.24, .15, .17), 7, 11))
        b.put(color, ball((.15, .36, 0), (.125, .125, .12), 7, 10))
        b.put(color, ball((-.22, .24, 0), (.10, .08, .08), 4, 7))
        b.put(ORANGE, ball((.29, .34, 0), (.08, .035, .07), 4, 7))
        for z in (-.08, .08):
            b.put(INK, ball((.23, .41, z), (.024,) * 3, 4, 5))


def gear(b, at, r, color, rot=I3, teeth=9):
    t = np.arange(teeth * 4) * 2 * pi / (teeth * 4)
    k = np.where(np.arange(teeth * 4) % 4 < 2, 1.0, .78) * r
    with b.at(at, rot):
        b.put(color, plate(np.c_[np.cos(t) * k, np.sin(t) * k], -.05, .05, .012), "metal")
        b.put(INK, plate(disc(r * .32, 10), .05, .056, .002))
        b.put(color, hoop((0, 0, .05), r * .40, .03, turned(pi / 2, 0), 12, 5), "metal")


def globe(b, at, r):
    x, y, z = at
    b.lathe(PLUM, [(r * .95, y), (r * .95, y + .08), (r * .7, y + .16)], (x, 0, z), sides=12)
    b.put("#BDF3EA", ball((x, y + .12 + r * .85, z), (r,) * 3, 8, 12), "metal")
    b.lathe(SAGE, [(r * .55, y + .30), (0, y + .30 + r)], (x + .02, 0, z + r * .62), sides=7)


def trumpet(b, at, rot):
    with b.at(at, rot):
        b.lathe(BRASS, [(.045, 0), (.05, .5), (.09, .66), (.22, .78)], sides=11, finish="metal")
        b.lathe(ORANGE, [(.21, .775), (.06, .70)], sides=11, finish="metal")
        b.put(BRASS, hoop((.10, .28, 0), .11, .03, turned(pi / 2, 0), 12, 5), "metal")


def teapot(b, at, s=1.0, color=TEAL):
    with b.at(at, size=s):
        b.lathe(color, [(.14, 0), (.24, .08), (.25, .20), (.15, .32)], sides=13)
        b.lathe(CREAM, [(.16, .31), (.10, .37), (0, .39)], sides=10)
        b.knob((0, .42, 0), .045)
        b.put(color, pipe([(.20, .12, 0), (.34, .18, 0), (.40, .32, 0)], .045, 3, 6))
        b.put(color, hoop((-.27, .19, 0), .10, .03, turned(pi / 2, 0), 10, 5))


def basket(b, at, w, color, fruit, rows=2, seed=1, rot=I3, d=.62):
    """A slatted crate with fruit heaped in it."""
    rng = np.random.default_rng(seed)
    with b.at(at, rot):
        b.put(WOOD, rbox((0, .15, 0), (w, .30, d), .02), tint=lambda p, n: np.where(n[:, 1] > .5, .55, 1.0))
        for z in (d / 2, -d / 2):
            for y in (.09, .23):
                b.box(color, (0, y, z), (w + .05, .10, .05), .012)
        for x in (-w / 2, w / 2):
            for z in (-d / 2, d / 2):
                b.box(WOOD, (x, .17, z), (.07, .36, .07), .012)
        n = max(2, round(w / .24))
        for j in range(rows + 1):
            for i in range(n - (j == rows)):
                r = .135
                x = (i + .5 + (.5 if j == rows else 0)) * w / n - w / 2
                z = [.15, -.15, 0][j if rows == 2 else j] if j < rows else 0
                b.put(fruit[(i + j) % len(fruit)], ball((x * .92, .36 + (.17 if j == rows else rng.uniform(0, .03)), z), (r, r * .95, r), 5, 8))


def stall():
    b = Town("tadah_stall", 5053)
    b.part("stall")
    # The counter: planks, a cloth with a scalloped edge, and lit panes in its front.
    b.box(WOOD, (0, .50, 0), (3.2, .92, 1.1), .03)
    for i in range(9):
        x = -1.42 + i * .355
        b.box("#C4854E" if i % 2 else WOOD, (x, .50, .565), (.32, .90, .06), .015)
    b.box(TEAL, (0, .06, .02), (3.34, .12, 1.22), .03)
    for x in (-1.05, 0, 1.05):
        b.lit((x, .44, .62), .56, .36, frame=MUSTARD, thick=.09, r=.17)
    b.box(CREAM, (0, 1.04, .02), (3.44, .12, 1.32), .04)
    u = np.linspace(-1, 1, 5)
    for i in range(9):
        x = -1.53 + i * .3825
        rows = [np.c_[x + u * .191, np.full(5, y), np.full(5, z)] for y, z in ((1.11, .40), (1.11, .70), (.98, .72))]
        rows.append(np.c_[x + u * .191, .96 - .16 * np.sqrt(1 - (u * .97)**2), np.full(5, .73)])
        b.put(MAGENTA if i % 2 == 0 else CREAM, cloth(A(rows), .03), "cloth")
    # Posts, the back cloth, the roof, its bulbs.
    for s in (-1, 1):
        for i in range(6):
            b.lathe(MAGENTA if i % 2 else CREAM, [(.08, .12 + i * .48), (.08, .60 + i * .48)], (s * 1.62, 0, -.52), sides=8, e=0)
        b.put(CREAM, rod((s * 1.62, 1.10, .52), (s * 1.62, 2.70, .58), .055, sides=7))
        b.put(BRASS, ball((s * 1.98, 3.04, -.56), (.13,) * 3, 6, 8), "metal")
    b.box(PLUM, (0, 2.02, -.56), (3.16, 1.84, .06), .02)
    for x, y, r in ((-1.1, 1.55, .16), (-.4, 1.75, .13), (.35, 1.52, .17), (1.05, 1.72, .14)):
        b.put(MUSTARD, plate(star(5, r, r * .46) + A((x, y)), -.53, -.50, .006))
    with b.at((0, 3.02, -.56)):
        b.awning(3.9, 1.34, .34, TEAL, count=11, hang=.22, thick=.06)
    b.put(MUSTARD, rod((-1.98, 3.04, -.56), (1.98, 3.04, -.56), .07, sides=7))
    # What is for sale. Nobody asks what it does.
    clock(b, (-1.35, 1.42, .05), .26, MAGENTA)
    teapot(b, (-.86, 1.11, .30), .95, TEAL)
    globe(b, (-.42, 1.11, .0), .24)
    duck(b, (-.10, 1.12, .40), 1.0)
    gear(b, (.28, 1.40, -.02), .29, ORANGE, turned(-.3, 0))
    trumpet(b, (.72, 1.12, .02), turned(-.45) @ turned(-.30, 0))
    b.lathe(LIT, [(.17, 1.11), (.19, 1.18), (.19, 1.42), (.12, 1.50)], (1.12, 0, .22), sides=12, finish="glow")
    b.lathe(RUST, [(.15, 1.49), (.15, 1.56), (0, 1.58)], (1.12, 0, .22), sides=10)
    duck(b, (.62, 1.12, .48), .72, MAGENTA, 2.6)
    b.lathe(PLUM, [(.10, 1.11), (.06, 1.20), (.05, 1.34), (.17, 1.44), (.15, 1.62), (.17, 1.63)], (1.42, 0, -.12), sides=11)
    b.put(MUSTARD, ball((1.42, 1.66, -.12), (.14, .10, .14), 5, 8))
    for i in range(12):
        bead(b, (-1.81 + i * .329, 2.735, .80), .085)
    # And a crate of more of it.
    basket(b, (2.32, 0, .3), .95, ORANGE, [MAGENTA, MUSTARD, TEAL], 2, 4, d=.85)
    b.box(WOOD, (2.32, .30, .3), (.90, .06, .80), .01)
    b.write(11000, 400)


def parasol(b, one, two, fruit, seed):
    """A tiny market stand under a big striped shade: a round counter in a skirt, bowls of fruit, two stools."""
    b.lathe(TEAL, [(.66, 0), (.66, .07), (.58, .10)], sides=18)
    b.lathe(CREAM, [(.55, .06), (.55, .70)], sides=18, e=0)
    b.lathe(WOOD, [(.55, .68), (.72, .70), (.72, .78), (0, .785)], sides=20)
    for i in range(10):
        a = 2 * pi * i / 10
        u = np.linspace(-1, 1, 4)
        rows = [np.c_[np.sin(a + u * pi / 10) * r, np.full(4, y) - k * np.sqrt(1 - (u * .96)**2), np.cos(a + u * pi / 10) * r] for r, y, k in ((.735, .775, 0), (.745, .60, 0), (.75, .56, .14))]
        b.put(one if i % 2 else two, cloth(A(rows), .025), "cloth")
    b.put(CREAM, rod((0, .75, 0), (0, 2.75, 0), .055, sides=8))
    rng = np.random.default_rng(seed)
    for k, a in enumerate((-.75, .75, 2.3, -2.3)):
        x, z = .40 * sin(a), .40 * cos(a)
        b.lathe((ORANGE, TEAL, MAGENTA, PLUM)[k], [(.10, .78), (.22, .86), (.23, .92), (.19, .91)], (x, 0, z), sides=10)
        for j in range(4):
            c = j * 2 * pi / 3
            r = .095
            at = (x, 1.05, z) if j == 3 else (x + cos(c) * .10, .95, z + sin(c) * .10)
            b.put(fruit[(k + j // 3) % len(fruit)], ball(at, (r,) * 3, 5, 7))
    with b.at((0, 2.62, 0), turned(.10, 0) @ turned(-.08, 2)):
        for i in range(10):
            a = 2 * pi * (i + .5) / 10
            u = np.linspace(-1, 1, 5)
            rows = []
            for r, y in ((.02, .10), (.50, .0), (.95, -.22), (1.30, -.50)):
                rows.append(np.c_[np.sin(a + u * pi / 10) * r, np.full(5, y), np.cos(a + u * pi / 10) * r])
            rows.append(np.c_[np.sin(a + u * pi / 10) * 1.32, -.53 - .20 * np.sqrt(1 - (u * .97)**2), np.cos(a + u * pi / 10) * 1.32])
            b.put(one if i % 2 else two, cloth(A(rows), .045), "cloth")
        b.put(BRASS, ball((0, .19, 0), (.12,) * 3, 6, 9), "metal")
    for s in (-1, 1):
        b.lathe(TEAL, [(.16, 0), (.10, .10), (.09, .34), (.24, .38)], (s * 1.02, 0, .30), sides=10)
        b.lathe(one, [(.27, .37), (.28, .44), (.22, .49), (0, .50)], (s * 1.02, 0, .30), sides=12, finish="cloth")


def yard():
    b = Town("tadah_yard", 5054)
    b.part("parasol_magenta")
    parasol(b, MAGENTA, CREAM, [MUSTARD, ORANGE, SAGE], 1)
    b.part("parasol_mustard")
    parasol(b, MUSTARD, CREAM, [MAGENTA, PLUM, ORANGE], 2)
    # What came with the fruit: each a meter wide, for the game to size.
    b.part("crate_fruit")
    basket(b, (0, 0, 0), .98, TEAL, [ORANGE, ORANGE, MUSTARD], 2, 3, d=.86)
    b.box(WOOD, (0, .02, 0), (1.04, .04, .92), .01)
    b.part("crate_stack")
    for y, w, turn_, one, two in ((0, 1.0, 0, "#C4854E", MAGENTA), (.62, .70, .4, WOOD, MUSTARD)):
        with b.at((0, y, 0), turned(turn_)):
            b.box(one, (0, w * .31, 0), (w * .94, w * .60, w * .84), .02)
            for x in (-1, 1):
                for z in (-1, 1):
                    b.box(two, (x * w * .46, w * .31, z * w * .41), (w * .12, w * .62, w * .12), .02)
            for z in (-1, 1):
                b.put(two, rod((-w * .42, w * .08, z * w * .43), (w * .42, w * .54, z * w * .43), .04, sides=4))
    duck(b, (0, 1.04, .02), 1.1, MUSTARD, -.5)
    b.part("crate_barrel")
    b.lathe(WOOD, [(.34, 0), (.45, .26), (.46, .46), (.36, .76), (.30, .765), (.30, .66)], sides=14)
    for y, r in ((.13, .405), (.60, .435)):
        b.put(BRASS, hoop((0, y, 0), r, .035, n=16, sides=5, depth=.05), "metal")
    for i in range(8):
        a, r = i * 2.4, .11 + .13 * (i % 2)
        b.put(MOSS, ball((cos(a) * r, .76, sin(a) * r), (.15, .13, .15), 5, 7), "cloth")
        blossom(b, (cos(a) * r * 1.2, .90 + .05 * (i % 3), sin(a) * r * 1.2 + .03), (MAGENTA, CREAM, MUSTARD)[i % 3], .10)
    b.write(12000, 400)


def heap():
    b = Town("tadah_heap", 5055)
    b.part("heap")
    rng = np.random.default_rng(12)
    # The crater it is heaped in, and the hill under it all.
    b.lathe("#C97E6C", [(3.42, 0), (3.22, .20), (3.02, .26), (2.80, .16), (2.60, .02)], sides=34, e=0)
    for i in range(11):
        a = i * 2 * pi / 11 + .2
        b.put(DUST, ball((3.12 * cos(a), .12, 3.12 * sin(a)), (.26, .20, .24), 4, 7))
    b.lathe(RUST, [(2.55, 0), (2.35, .42), (1.75, .92), (1.0, 1.38), (.4, 1.62), (0, 1.66)], sides=18, e=0,
            tint=lambda p, n: .72 + .18 * np.sin(p[:, 0] * 5) * np.sin(p[:, 2] * 4.3))
    # Half a rocket, nose up. The other half is in the brochure.
    with b.at((.70, .55, -.25), turned(-.42, 2) @ turned(-.12, 0), 1.18):
        b.lathe(CREAM, [(.62, 0), (.66, .6), (.62, 1.25), (.48, 1.75)], sides=16, e=0)
        b.lathe(MAGENTA, [(.49, 1.72), (.52, 1.78), (.30, 2.25), (.08, 2.52), (0, 2.55)], sides=16)
        b.put(MUSTARD, hoop((0, 1.24, 0), .635, .06, n=16, sides=5))
        b.lit((0, .82, .66), .54, .54, frame=TEAL, thick=.13)
        b.lit((.50, .82, .42), .40, .40, turned(.87), TEAL, .10)
        for a in (-.9, .9, 2.4):
            fin = A([(.5, -.1), (1.12, -.25), (1.12, .22), (.62, .82), (.5, .82)])
            b.put(ORANGE, plate(fin, -.05, .05, .02, turned(a)))
    # Signs that did not last.
    with b.at((-1.05, 1.42, .62), turned(.32) @ turned(.30, 2) @ turned(-.25, 0), 1.2):
        frame(b, 1.9, 1.05, .30, MUSTARD, TEAL, 10, .16, .05, .08)
        emblem(b, star(5, .40, .18), CREAM, .05, .13, (-.35, 0))
        b.put(MAGENTA, rod((.10, .16, .07), (.68, .16, .07), .05, sides=5))
        b.put(CREAM, rod((.10, -.10, .07), (.50, -.10, .07), .05, sides=5))
    with b.at((.62, .84, 1.62), turned(-.22) @ turned(-.30, 2) @ turned(-.5, 0), 1.2):
        b.put(MAGENTA, plate(A([(-.85, -.32), (.45, -.32), (.45, -.55), (.98, 0), (.45, .55), (.45, .32), (-.85, .32)]), -.05, .05, .02))
        for i in range(5):
            bead(b, (-.65 + i * .27, 0, .05), .085)
    with b.at((-.55, 2.42, -.70), turned(.2, 2)):
        b.put(WOOD, rod((0, -1.2, 0), (0, .4, 0), .07, sides=6))
        emblem(b, star(8, .78, .42), CREAM, .0, .10, (0, .52))
        emblem(b, star(8, .46, .24), MUSTARD, .09, .16, (0, .52))
    # A wheel, a gear, pipes, a spring, a screen that still works, and the duck.
    with b.at((-1.80, .72, 1.32), turned(-.35) @ turned(-.35, 0), 1.2):
        b.put(INK, hoop((0, 0, 0), .52, .17, turned(pi / 2, 0), 18, 7))
        b.put(CREAM, turn(A([(.38, -.08), (.38, .06), (.12, .12), (0, .13)]), 12, FRONT))
        b.put(MAGENTA, ball((0, 0, .12), (.11, .11, .07), 4, 7))
    gear(b, (1.80, .86, .85), .64, MUSTARD, turned(.5) @ turned(-.55, 0), 10)
    for pts, color, r in (([(-2.1, .2, -.2), (-1.7, 1.2, -.3), (-1.1, 1.9, -.5), (-.9, 2.4, -.9), (-1.2, 2.75, -1.0)], TEAL, .13),
                          ([(2.2, .15, .2), (1.95, .9, .1), (2.1, 1.35, -.2), (1.8, 1.8, -.5)], BRASS, .11),
                          ([(-.7, .45, 2.2), (0, .62, 2.05), (.35, .95, 1.75)], IRON, .11)):
        b.put(color, pipe(pts, r, 3, 8), "metal")
        d = unit(A(pts[-1]) - A(pts[-2]))
        b.put(INK, rod(A(pts[-1]) - d * .02, A(pts[-1]) + d * .012, r * .72, sides=8))
    t = np.linspace(0, 1, 40)
    b.put(IRON, sweep(np.c_[-.55 + .14 * np.cos(t * 25), 1.35 + t * .8, 1.30 + .14 * np.sin(t * 25)], .035, .035, 5, Y), "metal")
    b.put(MAGENTA, ball((-.55, 2.24, 1.30), (.16,) * 3, 6, 9))
    with b.at((-.50, .74, 1.86), turned(.15) @ turned(-.25, 0), 1.3):
        b.box(PLUM, (0, 0, 0), (.80, .60, .42), .06)
        b.lit((-.09, .02, .215), .46, .38, frame=CREAM, thick=.08, r=.12)
        b.knob((.30, .10, .22), .05)
        for s in (-1, 1):
            b.put(BRASS, rod((0, .28, 0), (s * .28, .66, -.05), .018, sides=4), "metal")
            b.put(BRASS, ball((s * .28, .66, -.05), (.04,) * 3, 4, 6), "metal")
    duck(b, (.95, 1.30, 1.02), 1.5, MUSTARD, -.35)
    for i in range(22):
        a = i * 2 * pi / 22
        r = rng.uniform(1.6, 2.2)
        y = np.interp(r, [1.0, 1.75, 2.35, 2.55], [1.38, .92, .42, .1])
        with b.at((r * cos(a), y + .06, r * sin(a)), turned(rng.uniform(0, 6)) @ turned(rng.uniform(-.7, .7), 0)):
            b.box((TEAL, CREAM, ORANGE, PLUM, MUSTARD, SAGE)[i % 6], (0, 0, 0), (rng.uniform(.6, 1.0), rng.uniform(.3, .55), .09), .015)
    b.write(12000, 400)


def wall():
    b = Town("tadah_wall", 5056)
    # A block is .7 thick (x), 1.92 long (z). It shows the same face to the town and to the moon.
    def block(name, color, foot):
        b.part(name)
        b.put(color, rbox((0, .60, 0), (.66, 1.08, 1.93), .05, seg=1))
        b.put(foot, rbox((0, .12, 0), (.84, .24, 1.93), .05, seg=1))
        # The coping: round on top, from one end to the other.
        t = np.linspace(-.25, pi + .25, 6)
        line = np.c_[-np.cos(t) * .47, 1.13 + np.sin(t) * .19]
        half = [np.c_[line, np.full(len(line), z)] for z in (-.965, .965)]
        b.put(CREAM if name == "wall_poster" else TEAL, cloth(A(half), .05))
        return [(s, turned(s * pi / 2)) for s in (-1, 1)]
    for s, R in block("wall_window", SAGE, PLUM):
        b.lit((s * .33, .66, 0), .96, .54, R, CREAM, .13, fine=3)
        for z in (-.74, .74):
            b.put(BRASS, plate(pill(.16, .16, .05, 2), -.02, .03, 0, R, (s * .33, .66, z)), "metal")
    for s, R in block("wall_patch", CREAM, SAGE):
        with b.at((s * .33, .66, .12), R @ turned(.10 * s, 2)):
            b.put(ORANGE, plate(pill(.86, .52, .06, 2), -.02, .05, .012))
            for x in (-.34, .34):
                b.stud((x, .15 * s, .05), r=.06)
        with b.at((s * .33, .60, -.66 * 1), R):
            b.put(RUST, plate(pill(.34, .62, .05, 2), -.02, .03, .01))
    for s, R in block("wall_poster", CREAM, MAGENTA):
        with b.at((s * .33, .67, 0), R):
            b.put(MAGENTA, plate(pill(1.22, .72, .10, 2), -.02, .05, .015))
            with b.bright():
                b.put(MUSTARD, plate(pill(1.06, .56, .06, 2), .045, .062, 0))
            b.put(PLUM, plate(star(6, .26, .13) + A((-.22, 0)), .06, .085, 0))
            for y in (-.11, .10):
                b.put(PLUM, plate(A([(.03, -.035), (.45, -.035), (.45, .035), (.03, .035)]) + A((0, y)), .06, .075, 0))
    b.part("wall_post")
    b.put(MUSTARD, rbox((0, .16, 0), (1.42, .32, .84), .06, seg=1))
    b.put(ORANGE, rbox((0, .78, 0), (1.12, 1.0, .62), .07, seg=1))
    b.put(MUSTARD, rbox((0, 1.36, 0), (1.34, .22, .80), .06, seg=1))
    for s in (-1, 1):
        b.put(CREAM, plate(star(5, .26, .12) + A((0, .80)), .55, .60, .012, turned(s * pi / 2)))
    b.lathe(BRASS, [(.17, 1.46), (.12, 1.54)], sides=9, finish="metal")
    b.put(LIT, ball((0, 1.74, 0), (.25, .25, .25), 7, 11), "glow")
    # A rib of the dome that is not there yet, along +X: from the wall's top to where the money ran out.
    b.part("wall_rib")
    ups = np.radians(np.linspace(3, 32.5, 8))
    path = np.c_[18 * np.cos(ups), 1.0 + np.sin(ups) * 9.6, 0 * ups]
    tan = unit(np.gradient(path, axis=0))
    for i in range(7):
        a, c = path[i], path[i + 1]
        with b.at((a + c) / 2, turned(-float(np.arctan2(c[0] - a[0], c[1] - a[1])), 2)):
            high = np.linalg.norm(c - a)
            b.put(TEAL if i % 3 == 2 else CREAM, rbox((0, 0, 0), (.50, high + .02, .46), .06, seg=1))
            for s in (-1, 1):
                b.put(LIT if i % 3 != 2 else BRASS, plate(pill(.14, high * .56, .06, 2), .225, .245, .004, turned(0 if s > 0 else pi)), "glow" if i % 3 != 2 else "metal")
    with b.at(path[-1] + tan[-1] * .12):
        b.lathe(ORANGE, [(.36, -.30), (.42, -.10), (.36, .08)], sides=11)
        b.put(MUSTARD, ball((0, .26, 0), (.33,) * 3, 7, 11))
    # A lamp: a curled post and a caged light. Flag lines hang from it at 2.45.
    b.part("lamp")
    b.lathe(TEAL, [(.30, 0), (.30, .08), (.20, .16), (.14, .34), (.09, .40)], sides=11)
    b.lathe(CREAM, [(.085, .36), (.07, 2.30)], sides=9, e=0)
    for y in (.75, 1.55, 2.25):
        b.put(MAGENTA, hoop((0, y, 0), .085, .035, n=9, sides=5))
    t = np.linspace(0, 1, 13)
    a = -.5 * pi + t * 2.6 * pi
    r = .30 * (1 - .62 * t)
    for s in (-1, 1):
        b.put(BRASS, sweep(np.c_[s * (.32 + np.cos(a - .5 * pi) * r), 1.98 + np.sin(a - .5 * pi) * r, 0 * a], .035, .035, 5, Z), "metal")
    b.lathe(TEAL, [(.10, 2.26), (.24, 2.34), (.25, 2.40), (.10, 2.42)], sides=11)
    b.put(LIT, ball((0, 2.66, 0), (.28, .29, .28), 8, 12), "glow")
    b.lathe(MAGENTA, [(.27, 2.80), (.20, 2.92), (.07, 3.00), (.05, 3.06), (0, 3.10)], sides=11)
    for i in range(4):
        c = pi / 4 + i * pi / 2
        b.put(BRASS, pipe([(cos(c) * .21, 2.38, sin(c) * .21), (cos(c) * .31, 2.64, sin(c) * .31), (cos(c) * .23, 2.86, sin(c) * .23)], .018, 2, 4), "metal")
    b.write(6000, 300)


def slab(b, color, corners, top, inset=.05, low=0.0, light=1.0):
    """A paving stone with a raised, sloped edge: its outline (x, z), and the height of its top."""
    p = A(corners, float)
    mid = p.mean(0)
    d = p - mid
    inner = mid + d * (1 - inset / np.linalg.norm(d, axis=1).mean())
    n = len(p)
    pos = np.r_[np.c_[inner[:, 0], np.full(n, top), inner[:, 1]], [[mid[0], top, mid[1]]]]
    idx = [(i, (i + 1) % n, n) for i in range(n)]
    share = lambda q, m: np.full(len(q), light)
    b.put(color, (pos, np.tile(Y, (n + 1, 1)), A(idx)), tint=share)
    side = unit(np.c_[d[:, 0], np.full(n, np.linalg.norm(d, axis=1).mean() * .9), d[:, 1]])
    pos = np.r_[np.c_[inner[:, 0], np.full(n, top), inner[:, 1]], np.c_[p[:, 0], np.full(n, low), p[:, 1]]]
    idx = [t for i in range(n) for t in ((i, (i + 1) % n, n + i), ((i + 1) % n, n + (i + 1) % n, n + i))]
    b.put(color, (pos, np.r_[side, side], A(idx)), tint=lambda q, m: np.full(len(q), light * .86))


def sector(r0, r1, a0, a1, gap=.05, n=3):
    a = np.linspace(a0, a1, n)
    out = [((r1 - gap / 2) * cos(t), (r1 - gap / 2) * sin(t)) for t in a + np.linspace(gap / 2 / r1, -gap / 2 / r1, n)]
    inn = [((r0 + gap / 2) * cos(t), (r0 + gap / 2) * sin(t)) for t in a + np.linspace(gap / 2 / r0, -gap / 2 / r0, n)]
    return out + inn[::-1]


def ground():
    b = Town("tadah_ground", 5057)
    rng = np.random.default_rng(3)
    # The ring road: two courses of slabs and a curb on both sides, nowhere above 5 cm.
    b.part("road")
    b.lathe("#C98A6E", [(7.72, .0), (7.72, .012), (10.28, .012), (10.28, .0)][::-1], sides=72, e=0)
    for r0, r1, n, off in ((8.0, 8.95, 40, 0), (8.95, 9.98, 44, .5)):
        for i in range(n):
            slab(b, ("#F6DDB8", "#F1CFA2", "#FBE8CB")[rng.integers(3)], sector(r0, r1, 2 * pi * (i + off) / n, 2 * pi * (i + 1 + off) / n), .048, light=rng.uniform(.95, 1.02))
    for r0, r1, n in ((7.74, 8.0, 52), (9.98, 10.26, 64)):
        for i in range(n):
            slab(b, (TEAL, CREAM)[i % 2] if 1 else CREAM, sector(r0, r1, 2 * pi * i / n, 2 * pi * (i + 1) / n, .03), .05, .03)
    # A way out, along +X from the road, 2.4 wide and 14 long.
    b.part("way")
    b.put("#C98A6E", (A([(9.9, .010, -1.25), (24, .010, -1.25), (24, .010, 1.25), (9.9, .010, 1.25)]), np.tile(Y, (4, 1)), A([(0, 1, 2), (0, 2, 3)])))
    for i in range(14):
        x0, x1 = 10.26 + i * .98, 10.26 + (i + 1) * .98 - .05
        cuts = [-1.0, -.2 + .5 * (i % 2) - .15, 1.0]
        for z0, z1 in zip(cuts[:-1], cuts[1:]):
            slab(b, ("#F6DDB8", "#F1CFA2", "#FBE8CB")[rng.integers(3)], [(x0, z0 + .025), (x1, z0 + .025), (x1, z1 - .025), (x0, z1 - .025)], .046)
        for s in (-1, 1):
            z0, z1 = sorted((s * 1.02, s * 1.24))
            slab(b, (TEAL, CREAM)[i % 2], [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], .05, .03)
    # The square round the tower: a sun in colored stone.
    b.part("plaza")
    b.lathe("#B9705F", [(4.6, .0), (4.6, .010), (0, .011)], sides=48, e=0)
    for i in range(16):
        a0, a1 = 2 * pi * i / 16, 2 * pi * (i + 1) / 16
        mid = (a0 + a1) / 2
        slab(b, MUSTARD if i % 2 else ORANGE, [(3.72 * cos(mid), 3.72 * sin(mid)), (2.0 * cos(a1 - .01), 2.0 * sin(a1 - .01)), (1.0 * cos(mid), 1.0 * sin(mid)), (2.0 * cos(a0 + .01), 2.0 * sin(a0 + .01))][::-1], .040, .04)
        for h0, h1, r in ((a0, mid, a0), (mid, a1, a1)):
            pass
        nxt = mid + 2 * pi / 16
        slab(b, CREAM, [(3.72 * cos(mid + .02), 3.72 * sin(mid + .02)), (3.72 * cos(a1), 3.72 * sin(a1)), (3.72 * cos(nxt - .02), 3.72 * sin(nxt - .02)), (2.12 * cos(a1), 2.12 * sin(a1))], .034, .05)
        slab(b, PLUM if i % 2 else TEAL, sector(3.80, 4.22, a0, a1, .05), .042, .04)
    for i in range(40):
        slab(b, "#F1CFA2", sector(4.26, 4.56, 2 * pi * i / 40, 2 * pi * (i + 1) / 40, .04), .034, .03)
    # Stepping stones, a small crater, pebbles, and the tuft that grows when nobody looks.
    b.part("steps")
    for x, z, r, k in ((0, 0, .46, 7),):
        t = np.arange(k) * 2 * pi / k
        w = r * (1 + .14 * np.sin(t * 2 + .6) + .08 * np.cos(t * 3))
        slab(b, "#F3D3A8", np.c_[x + np.cos(t) * w * 1.15, z + np.sin(t) * w * .85], .040, .07)
    b.part("craterlet")
    b.lathe("#E3A48E", [(1.0, .0), (.90, .030), (.80, .045), (.70, .030), (.66, .012)], sides=18, e=0)
    b.lathe("#A95F55", [(.70, .014), (0, .013)], sides=18, e=0)
    b.part("pebbles")
    for x, z, r, c in ((0, 0, .10, "#E9B79C"), (.26, .10, .07, "#C06A52"), (-.18, .20, .06, "#F0CBAE"), (.10, -.24, .055, "#B65D49"), (-.34, -.08, .05, "#E9B79C")):
        b.put(c, ball((x, .012, z), (r * 1.2, .036, r), 4, 7))
    b.part("tuft")
    for i in range(7):
        a, r = i * 2.4, .03 + .028 * i
        lean = .10 + .05 * i
        p = A([(cos(a) * r, 0, sin(a) * r), (cos(a) * (r + lean * .4), .15, sin(a) * (r + lean * .4)), (cos(a) * (r + lean), .30 - .02 * i, sin(a) * (r + lean))])
        b.put((SAGE, MOSS, "#A9CDAE")[i % 3], sweep(p, A([.045, .035, .006]), A([.03, .02, .006]), 4, Z), "cloth")
        if i % 3 == 0:
            b.put((MAGENTA, MUSTARD, CREAM)[i // 3], ball(p[-1], (.05,) * 3, 4, 6), "cloth")
    b.write(9000, 400)


def crag(b, seed, tiers, colors, sides, dents=0):
    """Layered rock: wobbly shelves, each a little smaller than the last, unit size, standing on the floor."""
    rng = np.random.default_rng(seed)
    t = np.arange(sides) * 2 * pi / sides
    bump = 1 + .13 * np.sin(t * 2 + rng.uniform(0, 6)) + .09 * np.sin(t * 3 + rng.uniform(0, 6)) + rng.uniform(-.05, .05, sides)
    y = -.05
    for k, (r0, r1, high, sx, sz) in enumerate(tiers):
        k_bump = bump * (1 + rng.uniform(-.04, .04, sides))
        rows = [(r0, y), (r0 * 1.03, y + high * .35), (r1, y + high * .82), (r1 * .86, y + high), (0, y + high * 1.05)]
        pos, idx = [], []
        for r, h in rows:
            pos.append(np.c_[np.cos(t) * r * k_bump + sx, np.full(sides, h), np.sin(t) * r * k_bump + sz])
        for j in range(4):
            for i in range(sides):
                n = (i + 1) % sides
                idx += [(j * sides + i, j * sides + n, (j + 1) * sides + i), (j * sides + n, (j + 1) * sides + n, (j + 1) * sides + i)]
        pos = np.concatenate(pos)
        tri = pos[A(idx)]
        face = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        face[(face * (tri.mean(1) - (sx, y + high * .3, sz))).sum(1) < 0] *= -1
        nor = np.zeros_like(pos)
        for c in range(3):
            np.add.at(nor, A(idx)[:, c], face)
        nor[-sides:] = Y
        b.put(colors[k % len(colors)], (pos, unit(nor), A(idx)), tint=lambda p, n: .86 + .22 * (n[:, 1] > .8))
        y += high * .93
    for i in range(dents):
        a = pi / 2 + (i - .5) * 1.1
        r0, r1, high, sx, sz = tiers[0]
        at = (cos(a) * r0 * 1.02 + sx, .32, sin(a) * r0 * 1.02 + sz)
        b.put(colors[1], turn(A([(.20, -.10), (.19, .05), (.13, .06), (.10, -.01), (0, -.02)]), 9, turned(pi / 2 - a) @ turned(-.25, 0) @ FRONT, at))


def rocks():
    b = Town("tadah_rocks", 5058)
    pale, warm = "#F2A65A", "#D9683A"
    for name, seed, tiers, colors, sides, dents in (
            ("crag_mesa", 3, [(1.12, .98, .55, 0, 0), (.90, .78, .42, .05, -.04), (.70, .58, .40, .10, -.06), (.62, .40, .30, .12, -.05)], [warm, RUST, pale, ORANGE], 14, 2),
            ("crag_spire", 8, [(1.10, .92, .48, 0, 0), (.74, .60, .55, -.18, -.05), (.52, .42, .55, -.22, -.08), (.46, .22, .42, -.20, -.08)], [RUST, warm, pale, ORANGE], 13, 1),
            ("crag_twin", 5, [(1.15, 1.0, .42, 0, 0), (.62, .50, .60, -.42, -.10), (.44, .26, .45, -.44, -.12)], [ORANGE, warm, pale], 14, 2),
            ("far_mesa", 11, [(1.25, 1.0, .75, 0, 0), (.80, .55, .65, .1, 0)], [RUST, warm], 9, 0),
            ("far_spire", 14, [(1.10, .75, .80, 0, 0), (.62, .22, .95, -.12, 0)], [warm, pale], 8, 0)):
        b.part(name)
        crag(b, seed, tiers, colors, sides, dents)
        if name == "crag_twin":
            crag(b, 21, [(.44, .36, .40, .55, .30), (.34, .18, .34, .57, .28)], [warm, pale], 10, 0)
    b.part("stone")
    crag(b, 31, [(.55, .40, .42, 0, 0)], [warm], 8, 0)
    b.write(4000, 200)


def house():
    """What is added round the Field House's ball. Its window, its knob and its shell are the game's own."""
    b = Town("tadah_house", 5059)
    b.part("house")
    for i in range(8):
        a = 2 * pi * (i + .5) / 8
        with b.at((3.12 * sin(a), 0, 3.12 * cos(a)), turned(a)):
            b.lathe(ORANGE, [(.34, 0), (.34, .10), (.24, .24), (.17, .56)], sides=10)
    skip = ((0, .55),)
    for i in range(26):
        a = 2 * pi * i / 26
        if min(a, 2 * pi - a) > .40:
            b.stud((3.36 * sin(a), 2.45, 3.36 * cos(a)), turned(a), .075, CREAM)
    for i in range(8):
        a = 2 * pi * (i + .5) / 8
        t = np.linspace(.12, 1.32, 8)
        line = np.c_[np.sin(a) * np.cos(t) * 3.0, 2.55 + np.sin(t) * 1.6, np.cos(a) * np.cos(t) * 3.0]
        b.put(TEAL, sweep(line, .075, .05, 5, A([cos(a), 0, -sin(a)])))
    # The roof's own little lights, and the two round windows lit at last.
    for i in range(8):
        a, t = 2 * pi * i / 8, .62
        n = unit(A([np.sin(a) * np.cos(t) / 3.0, np.sin(t) / 1.6, np.cos(a) * np.cos(t) / 3.0]))
        at = A([np.sin(a) * np.cos(t) * 3.0, 2.55 + np.sin(t) * 1.6, np.cos(a) * np.cos(t) * 3.0])
        R = turned(a) @ turned(-float(np.arcsin(n[1])), 0)
        b.lit(at + n * .05, .62, .40, R, MAGENTA, .12)
    for deg in (-62, 58):
        a = float(np.radians(deg))
        b.lit((sin(a) * 3.13, 1.5, cos(a) * 3.13), .92, .92, turned(a), MUSTARD, .16)
        with b.at((sin(a) * 3.10, .78, cos(a) * 3.10), turned(a)):
            planter(b, 1.05, [MAGENTA, CREAM, MUSTARD], 9)
    # The ramp's rail.
    for s in (-1, 1):
        b.put(BRASS, pipe([(s * 1.06, .62, 3.25), (s * 1.06, .80, 3.4), (s * 1.06, .74, 4.45), (s * 1.06, .05, 4.62)], .05, 3, 7), "metal")
        for z in (3.45, 4.35):
            b.put(CREAM, rod((s * 1.06, .02, z), (s * 1.06, .78, z), .045, sides=6))
    b.write(7000, 250)


MAKE = {k.__name__: k for k in (homes, gantry, stall, signs, yard, heap, wall, ground, rocks, house)}
if __name__ == "__main__":
    for name in sys.argv[1:] or MAKE:
        MAKE[name]()
