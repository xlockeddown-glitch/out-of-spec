"""Shop work for the slowest elevator: worn brass, plum enamel, cream panels and canyon stone.
In meters, x right, y up, the front at +Z. What hangs on a wall has the wall at z 0."""
from contextlib import contextmanager

import prop497_kit as kit
from prop497_kit import *

BRASS, BRASS_LIT, BRASS_DARK, BRASS_DULL = "#D9A043", "#F6CE70", "#A06E30", "#7F6238"
PLUM, PLUM_LIT, PLUM_DARK = "#7B3152", "#96466A", "#532038"
CREAM, CREAM_DARK, INK, WOOD, WOOD_DARK = "#F3E3C0", "#D9BF92", "#3A2A33", "#A8683F", "#74452F"
GLOW, TEAL_GLOW, IRON, IRON_LIT, ROPE = "#FFDC94", "#8FF0DC", "#4F4A55", "#746D78", "#CDA877"
FLOORS = ["#6E9A55", "#D6A23C", "#B4533A", "#4F7DA6", "#8563A6"]
# The canyon wall's own colors, one to every 1.2 m (VallesLook.BANDS).
BANDS = ["#9E4D38", "#CCBDAD", "#8C4729", "#807A78", "#C78F47", "#E6E0D6"]
WEST = turned(pi / 2)  # what faced +Z faces +X
UP = turned(-pi / 2, 0)  # what faced +Z faces up


def noise(p, k=5.0):
    return (np.sin(p[:, 0] * k + 1.3 * np.sin(p[:, 1] * k * 1.7)) + np.sin(p[:, 1] * k * 1.3 + 2 * np.sin(p[:, 2] * k)) + np.sin(p[:, 2] * k * 1.9 + p[:, 0] * k * .6)) / 3


def worn(p, n):
    """Brass that has been polished for years: lighter on top, darker in the turns."""
    return 1.0 + .07 * noise(p, 7) + .10 * n[:, 1].clip(0) - .16 * (-n[:, 1]).clip(0)


def soft(p, n):
    return 1.0 + .035 * noise(p, 3)


def cut(shape, low, high):
    """Pushes what stands out of a box back to its side."""
    pos, nor, idx = shape
    return np.clip(pos, low, high), nor, idx


def bead(outline, r, z=0.0, sides=5, flat=None):
    """A round trim along a closed outline."""
    o = A(outline, float)
    p = np.c_[np.r_[o, o[:1]], np.full(len(o) + 1, z)]
    return loop(p, r, flat, sides, Z)


def arch(half, spring, n=16, low=0.0):
    """Up the left side, over a round top, down the right."""
    a = np.linspace(pi, 0, n + 1)
    return A([(-half, low), (-half, low + (spring - low) * .5)] + [(half * cos(t), spring + half * sin(t)) for t in a] + [(half, low + (spring - low) * .5), (half, low)])


def path(points, z=0.0):
    p = A(points, float)
    return np.c_[p, np.full(len(p), z)]


def rough(c, half, seed, rot=I3, lat=7, lon=10, boxy=.5, much=.06):
    """A worn stone."""
    rng = np.random.default_rng(seed)
    f, ph = rng.normal(size=(4, 3)) * 1.6, rng.random(4) * 6
    e = np.linspace(-pi / 2, pi / 2, lat)[:, None]
    a = np.arange(lon)[None] * 2 * pi / lon + rng.random()
    d = np.stack([np.cos(e) * np.cos(a), np.sin(e) * np.ones_like(a), np.cos(e) * np.sin(a)], -1)
    g = np.sign(d) * np.abs(d)**boxy * (1 + much * np.sin(d @ f.T + ph).sum(-1, keepdims=True)) * A(half, float)
    g[0], g[-1] = g[0].mean(0), g[-1].mean(0)
    pos, nor, idx = sheet(g, True, -Y, Y, (0, 0, 0))
    return pos @ rot.T + A(c, float), nor @ rot.T, idx


class Piece(kit.Prop):
    """One piece: named meshes, each on its own joint; written as elevator_<id>.glb."""
    short = True

    def __init__(self, name, joints=None, room=None, seed=1):
        super().__init__("elevator_" + name, seed)
        self.joints = {"body": A([0, 0, 0.0]), **{k: A(v, float) for k, v in (joints or {}).items()}}
        self.room, self.here, self.part = room, [], "body"

    @contextmanager
    def on(self, at=(0, 0, 0), rot=I3, part=None):
        """Work on a bench of its own: everything put in here is turned and moved together."""
        was = self.part
        self.here.append((A(at, float), rot))
        self.part = part or was
        yield
        self.part = was
        self.here.pop()

    def add(self, part, color, shape, finish="cloth", tint=None):
        part = self.part if part == "body" else part
        for pos, nor, idx in shape if isinstance(shape, list) else [shape]:
            nor = np.nan_to_num(nor)
            lost = np.linalg.norm(nor, axis=1) < 1e-3
            if lost.any():
                own, tri = np.zeros_like(pos), pos[idx]
                face = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
                face[(face * nor[idx].sum(1)).sum(1) < 0] *= -1
                for k in range(3):
                    np.add.at(own, idx[:, k], face)
                nor = np.where(lost[:, None], unit(own + 1e-9), nor)
            for at, rot in reversed(self.here):
                pos, nor = pos @ rot.T + at, nor @ rot.T
            super().add(part, color, (pos, nor, idx), finish, tint)

    def brass(self, shape, color=BRASS, part="body"):
        self.put(color, shape, "metal", part, worn)

    def paint(self, color, shape, finish="satin", part="body"):
        self.put(color, shape, finish, part, soft)

    def turned(self, color, profile, at=(0, 0, 0), rot=I3, sides=16, e=.004, part="body"):
        self.put(color, turn(crisp(profile, e), sides, rot, at), "metal", part, worn)

    def rivet(self, at, r=.016, rot=FRONT, color=BRASS_LIT):
        self.put(color, turn([(r, 0), (r * .78, r * .6), (0, r * .9)], 7, rot, at), "metal", tint=worn)

    def panel(self, c, w, h, color, r=.06, thick=.02, trim=.014, finish="satin", rivets=0, n=4):
        """A round-cornered panel in a brass trim, facing +Z from c."""
        with self.on(c):
            self.paint(color, plate(pill(w, h, r, n), -.01, thick, .006), finish)
            if trim:
                self.brass(bead(pill(w, h, r, n), trim, thick * .7, 4))
            if rivets:
                for x in (-1, 1):
                    for y in (-1, 1):
                        self.rivet((x * (w / 2 - r * .95), y * (h / 2 - r * .95), thick - .002), rivets)

    def lamp(self, at, size=1.0, arm=.13):
        """The car's wall lamp: a ribbed milky globe between two brass caps."""
        with self.on(at):
            s = size
            self.brass(plate(pill(.11 * s, .30 * s, .05 * s, 3), 0, .022, .008))
            for y in (-1, 1):
                self.rivet((0, y * .115 * s, .02), .012 * s)
            self.brass(pipe([(0, -.03 * s, .02), (0, -.06 * s, arm * .6), (0, -.115 * s, arm)], .014 * s, 2, 5, X))
            self.put(GLOW, turn([(.042 * s, -.085 * s), (.078 * s, -.05 * s), (.094 * s, 0), (.082 * s, .05 * s), (.048 * s, .085 * s)], 12, at=(0, 0, arm)), "glow")
            self.turned(BRASS, [(0, -.125 * s), (.02 * s, -.12 * s), (.045 * s, -.10 * s), (.058 * s, -.075 * s), (.05 * s, -.066 * s), (0, -.066 * s)], (0, 0, arm), sides=10, e=0)
            self.turned(BRASS, [(0, .066 * s), (.06 * s, .066 * s), (.06 * s, .082 * s), (.04 * s, .105 * s), (.016 * s, .115 * s), (0, .13 * s)], (0, 0, arm), sides=10, e=0)
            for k in range(4):
                a = k * pi / 2 + pi / 4
                way = A([cos(a), 0, sin(a)])
                self.brass(sweep([way * r * s + A([0, y * s, arm]) for r, y in ((.056, -.075), (.088, -.045), (.099, 0), (.090, .045), (.056, .075))], .006 * s, None, 3, np.cross(way, Y), caps=True))

    def bake(self):
        every = np.concatenate([b[2] for b in self.bits])
        room = self.room or max(1.0, np.ptp(every, 0).max() * 1.5)
        for b in self.bits:
            b[2] = b[2] / room
        held = [b for b in self.bits if b[1] in ("glow", "glass")]
        self.bits = [b for b in self.bits if b[1] not in ("glow", "glass")]
        Person.bake(self, strength=.9)
        self.bits += held
        for b in self.bits:
            b[2] = b[2] * room

    def done(self, most=8000):
        Person.write(self, standing=False)
        file = OUT / f"{self.name}.glb"
        (OUT / f"cast_{self.name}.glb").replace(file)
        tris = sum(len(b[4]) for b in self.bits)
        assert tris <= most and file.stat().st_size < 300_000, (self.name, tris, file.stat().st_size)
