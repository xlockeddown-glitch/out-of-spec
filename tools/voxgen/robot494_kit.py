"""Clay for the farm's robots: panels, rivets, wheels, glass faces and trellis, on top of cast_sculpt.

A robot stands still, so its parts share one bake group, called robot__<Part>:
  Body  the panels that take the player's paint: near-white, one surface, tinted by the game;
  Frame everything with colors of its own;
  Lamp  the status lamp, which the game lights teal or amber.
The eyes are eyes and eyes_shut, so a robot can blink.
"""
from cast_sculpt import *

PAINT, SEAM, CHIP = "#FFFFFF", "#6B5847", "#B9A184"
STEEL, STEEL_DARK, BRASS, BRASS_DARK, COPPER = "#7F878C", "#4B5359", "#C6963F", "#8F6622", "#C0704A"
RUBBER, RUBBER_LIT, GLASS, GASKET = "#2F2B2C", "#4A4344", "#0E1519", "#39434A"
WOOD, WOOD_DARK = "#B98654", "#8A5E38"
DUST = "#C88E68"
LIE_X, LIE_Z = spin(pi / 2), pitch(pi / 2)  # a lathe's axis laid along x, along z
BODY, FRAME, LAMP = "robot__Body", "robot__Frame", "robot__Lamp"


def drum(c, r, half, soft, belly=0.0, taper=0.0):
    """A standing round tank with soft edges; `belly` swells its middle, `taper` widens its top."""
    c = A(c, float)

    def f(p):
        q = p - c
        t = (q[:, 1] / half).clip(-1, 1)
        x = np.hypot(q[:, 0], q[:, 2]) - (r + belly * (1 - t * t) + taper * t) + soft
        y = np.abs(q[:, 1]) - half + soft
        return np.hypot(x.clip(0), y.clip(0)) + np.maximum(x, y).clip(None, 0) - soft
    return f


def put(shape, at, rot=np.eye(3)):
    return shape[0] @ rot.T + A(at), shape[1] @ rot.T, shape[2]


def even(outline, n):
    """The same outline with n points spread evenly along it."""
    o = closed(outline)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]
    t = np.arange(n) / n * far[-1]
    return np.c_[np.interp(t, far, o[:, 0]), np.interp(t, far, o[:, 1])]


def plate(outline, half, edge=.004, mid=None):
    """A flat piece cut to `outline`, `half` thick each way along z, its rim rolled."""
    o = A(outline, float)
    if (o[:, 0] * np.roll(o[:, 1], -1) - o[:, 1] * np.roll(o[:, 0], -1)).sum() > 0:
        o = o[::-1]  # the rim's own turning decides which way it faces
    c = o.mean(0) if mid is None else A(mid, float)
    size = np.linalg.norm(o - c, axis=1).mean()
    k = 1 - edge / size
    grid = [np.c_[c + (o - c) * s, np.full(len(o), z)] for s, z in
            ((0, -half), (k * .97, -half), (k, -half), (1, -half + edge), (1, half - edge), (k, half), (k * .97, half), (0, half))]
    return sheet(grid, True, -Z, Z)


def cog(r, teeth, deep=.2):
    """The outline of a gear."""
    out = []
    for i in range(teeth):
        for a, k in ((-.32, 1 - deep), (-.17, 1), (.17, 1), (.32, 1 - deep)):
            t = (i + a) * 2 * pi / teeth
            out.append((r * k * cos(t), r * k * sin(t)))
    return A(out)


class Robot(Person):
    def __init__(self, name):
        super().__init__(name, {"robot": (0, 0, 0), "eyes": (0, 0, 0), "eyes_shut": (0, 0, 0)}, (.46, .36, .38))

    def paint(self, shape, dust=.35, seed=0.0, part=BODY):
        """A panel that takes the player's paint: a little uneven, dusty toward the ground."""
        def worn(p, n):
            warm = A(hex_rgb("#D9BFA6")) / 255
            k = dust * np.clip((.42 - p[:, 1]) / .34, 0, 1)**1.3
            k = k + .05 + .05 * np.sin(p[:, 0] * 17 + seed + 3 * np.sin(p[:, 1] * 11)) * np.sin(p[:, 1] * 23 + p[:, 2] * 9)
            return 1 + (warm - 1) * k.clip(0, 1)[:, None]
        self.add(part, PAINT, shape, "satin", worn)

    def frame(self, color, shape, finish="satin", tint=None):
        self.add(FRAME, color, shape, finish, tint)

    def stud(self, at, out, r, color=BRASS, sides=7):
        """A rivet: a small dome on its washer."""
        z = unit(A(out, float))
        x = unit(np.cross(z, Y if abs(z[1]) < .9 else X))
        rot = np.column_stack([x, z, np.cross(x, z)])
        self.frame(color, turn([(r * 1.05, -r * .3), (r, r * .28), (r * .62, r * .58), (0, r * .70)], sides, rot, at), "metal")

    def studs_round(self, solid, y, n, r, color=BRASS, lift=0.0, turned=0.0):
        p, out = ring_on(solid, (0, y, 0), n=n + 1, start=turned, end=turned + 2 * pi)
        for i in range(n):
            self.stud(p[i] + out[i] * lift, out[i], r, color)

    def hoop(self, solid, y, r=.011, depth=.007, color=BRASS, finish="metal", n=57, lift=.003, sides=6):
        """A band round a solid at height y."""
        p, _ = ring_on(solid, (0, y, 0), n=n)
        up = slope(solid, p, 3e-3)
        self.frame(color, loop(p + up * lift, r, depth, sides, up), finish)

    def seam(self, solid, y, n=57):
        self.hoop(solid, y, .0042, .0026, SEAM, "satin", n, .0008, 5)

    def chips(self, face, spots, seed=1):
        """Bare spots where the paint has gone: (u, v, size)."""
        rng = np.random.default_rng(seed)
        t = np.arange(7) * 2 * pi / 7
        for u, v, r in spots:
            o = np.c_[u + np.cos(t) * r * rng.uniform(.6, 1.3, 7), v + np.sin(t) * r * rng.uniform(.5, 1.1, 7)]
            self.frame(CHIP, face.inlay(o, .0009, .3, (0,)))

    def hatch(self, face, c, w, h, color=PAINT):
        """A service door: a raised panel with a seam round it, four screws and a finger pull."""
        o = even(tilted(poly([(-w, -h), (w, -h), (w, h), (-w, h)], .022, 4), c), 40)
        shape = face.inlay(o, .010, .10, (0, .4, .75))
        self.paint(shape) if color == PAINT else self.frame(color, shape)
        q = closed(even(tilted(poly([(-w, -h), (w, -h), (w, h), (-w, h)], .024, 4), c, 0, 1.04), 40))
        self.frame(SEAM, face.line(q, .0036, .0006, 5, .0022))
        for x in (-1, 1):
            for y in (-1, 1):
                p, n = face.at([c[0] + x * (w - .022)], [c[1] + y * (h - .022)])
                self.stud(p[0] + n[0] * .010, n[0], .0068, STEEL)
        self.frame(GASKET, face.inlay(oval((c[0], c[1] + h * .38), w * .34, .011, 16, 0, .7), .0125, .2, (0,)))

    def pipe(self, points, r, color=STEEL_DARK, sides=12, steps=5, finish="satin", ribs=0):
        """A bent pipe; with `ribs` it is a corrugated hose."""
        p = smooth_path(A(points, float), steps)
        w = np.full(len(p), float(r)) if np.isscalar(r) else np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(r)), r)
        if ribs:
            far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
            t = np.linspace(0, far[-1], ribs * 4 + 1)
            w = np.interp(t, far, w) * np.tile([1, 1.0, .80, .80], ribs + 1)[:len(t)]
            p = np.c_[tuple(np.interp(t, far, p[:, i]) for i in range(3))]
        d = unit(p[-1] - p[0])
        side = unit(np.cross(d, X if abs(d[0]) < .7 else Z))
        self.frame(color, sweep(p, w, w, sides, side), finish)
        return p

    def collar(self, at, along, r, half, color=BRASS, finish="metal", sides=16):
        """A ring clamped round a pipe."""
        z = unit(A(along, float))
        x = unit(np.cross(z, Y if abs(z[1]) < .9 else X))
        self.frame(color, turn([(0, -half), (r * .9, -half), (r, -half * .7), (r, half * .7), (r * .9, half), (0, half)], sides, np.column_stack([x, z, np.cross(x, z)]), at), finish)

    def wheel(self, at, r, half, side=1, rot=np.eye(3), hub=True, n=40):
        """A fat rubber wheel with real tread, and a painted cap held by a brass nut."""
        a = np.arange(n) * 2 * pi / n
        lug = np.where(np.arange(n) % 4 < 2, 1.0, .925 if n > 24 else 1.0)  # a small wheel is smooth
        rows = []
        for x, k, t in ((-1, .56, 0), (-1.02, .72, 0), (-.93, .88, .5), (-.62, 1.0, 1), (-.10, 1.0, 1), (-.04, .93, 0),
                        (.04, .93, 0), (.10, 1.0, 2), (.62, 1.0, 2), (.93, .88, .5), (1.02, .72, 0), (1, .56, 0)):
            m = 1 + (np.roll(lug, 2 if t == 2 else 0) - 1) * min(t, 1)
            rows.append(np.c_[np.full(n, x * half), r * k * m * np.cos(a), r * k * m * np.sin(a)])
        def dusty(p, m):
            k = np.clip((np.hypot(p[:, 1] - at[1], p[:, 2] - at[2]) / r - .86) / .14, 0, 1)[:, None] * .5
            return A(hex_rgb(RUBBER_LIT)) / 255 * (1 - k) + A(hex_rgb("#8A6654")) / 255 * k
        self.frame(RUBBER, put(sheet(rows, True, None, None, (0, 0, 0)), at, rot), "cloth", dusty)
        lie = spin(-side * pi / 2)
        cap = [(0, .10), (.58, .10), (.60, .55), (.54, .86), (.40, .98), (.30, 1.12), (0, 1.16)]
        self.paint(put(turn([(k * r, y * half) for k, y in cap], n // 2, lie), at, rot))
        self.frame(STEEL_DARK, put(turn([(.59 * r, -half * .9), (.61 * r, half * .62), (.57 * r, half * .80)], n // 2, lie), at, rot), "metal")
        self.frame(STEEL_DARK, put(turn([(.62 * r, -half * .60), (.62 * r, -half * .80), (.30 * r, -half * .90), (0, -half * .92)], n // 2, lie), at, rot))
        if hub:
            out = rot @ A([side, 0, 0])
            self.stud(A(at) + out * half * 1.14, out, r * .17, BRASS, 6)
            for i in range(5):
                q = i * 2 * pi / 5 + .3
                self.stud(A(at) + rot @ A([side * half * .90, r * .46 * cos(q), r * .46 * sin(q)]), out, r * .06, STEEL)

    def trellis(self, at, rot, w, h, cells=(3, 3), r=.008, color=WOOD, frame=True):
        """The sign of the family: a small wooden lattice, pinned where it crosses. `at` is its middle."""
        nx, ny = cells
        step = w / nx
        for way, z in ((1, -.0035), (-1, .0035)):
            for k in range(-ny, nx + ny + 1):
                x0 = -w / 2 + k * step
                slope_ = h / (ny * step)
                ends = []
                for y in np.linspace(-h / 2, h / 2, 41):
                    x = x0 + way * (y + h / 2) / slope_
                    if -w / 2 - 1e-6 <= x <= w / 2 + 1e-6:
                        ends.append((x, y, z))
                if len(ends) > 3:
                    self.frame(color, put(sweep(A([ends[0], ends[len(ends) // 2], ends[-1]]), r, r * .55, 6, Z), at, rot), "cloth",
                               lambda p, n: 1 + .07 * np.sin(p[:, 0] * 90 + p[:, 1] * 70))
        for j in range(ny * 2 + 1):
            for i in range(nx * 2 + 1):
                if (i + j) % 2 == 0 and 0 < j < ny * 2 and 0 < i < nx * 2:
                    self.stud(A(at) + rot @ A([-w / 2 + i * step / 2, -h / 2 + j * h / ny / 2, -.0085]), rot @ -Z, r * .55, BRASS, 6)
        if frame:
            o = closed(poly([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .02, 3))
            self.frame(WOOD_DARK, put(loop(np.c_[o, np.zeros(len(o))], r * 1.35, r * 1.2, 8, Z), at, rot), "cloth")

    def screen(self, solid, at, rot, w, h, power=.88, deep=.034, rim=.024, rim_color=PAINT, trim=GASKET):
        """A glass face sunk behind a thick rolled rim. Returns the glass to draw on, and its lift."""
        look = Face.on(solid, at, rot, start=.7)
        glass = Face.on(grow(solid, -deep), at, rot, start=.7)
        self.frame(GLASS, glass.inlay(oval((0, 0), w + .014, h + .014, 40, 0, power), .0, .04, (0, .3, .6, .85), bulge=.012), "gloss")
        o = closed(oval((0, 0), w + rim * .66, h + rim * .66, 44, 0, power))
        p, n = look.at(o[:, 0], o[:, 1])
        shape = loop(p + n * .004, rim, rim * .84, 8, n)
        self.paint(shape) if rim_color == PAINT else self.frame(rim_color, shape, "metal")
        i = closed(oval((0, 0), w - .003, h - .003, 44, 0, power))
        p, n = look.at(i[:, 0], i[:, 1])
        self.frame(trim, loop(p - n * .008, .0085, .0110, 6, n))
        for v in np.linspace(-.78, .78, max(5, int(h / .016))):
            x = (w - .022) * max(.05, 1 - abs(v)**(2 / power))**(power / 2)
            self.frame("#17272F", glass.line([(u, v * h) for u in np.linspace(-x, x, 7)], .0015, .0126 - .012 * v * v * .9, 3, .0008))
        return glass, lambda u, v: .012 * (1 - min(1, (u / w)**2 + (v / h)**2)) + .0015

    def well(self, solid, at, rot, w, h, power=.88, deep=.040):
        """The hollow to cut out of a panel for that screen."""
        def hole(p):
            q = (p - A(at)) @ rot
            k = (np.abs(q[:, 0] / (w + .012))**(2 / power) + np.abs(q[:, 1] / (h + .012))**(2 / power))**(power / 2)
            return np.maximum((k - 1) * min(w, h), q[:, 2] + .02)
        return keep(.004, hole, lambda p: -(solid(p) + deep))

    def lit_eye(self, glass, lit, c, w, h, color, core, low, tilt=0.0, lid=1.0):
        """A glowing eye with depth: a dark bed, the light, a brighter heart."""
        base = lit(*c)
        self.add("eyes", low, glass.inlay(oval(c, w * 1.38, h * 1.30, 22, tilt, 1, lid), base + .0008, .3, (0, .6)), "satin")
        self.add("eyes", color, glass.inlay(oval(c, w, h, 22, tilt, 1, lid), base + .0036, .16, (0, .6), bulge=.002), "glow")
        self.add("eyes", core, glass.inlay(oval((c[0], c[1] + h * .26 * lid), w * .44, h * .42, 16, tilt, 1, lid), base + .0062, .2, (0,), bulge=.001), "glow")

    def shut_eye(self, glass, lit, c, w, color, up=1, r=.0075):
        t = np.linspace(.15, pi - .15, 11)
        arc = np.c_[c[0] + w * 1.15 * np.cos(t), c[1] - .008 * up + w * .8 * up * np.sin(t)]
        self.add("eyes_shut", color, glass.line(arc, r * (.6 + .4 * np.sin(t)), lit(*c) + .0045, 6, .0036), "glow")

    def stroke(self, glass, lift, path, r, color, finish="glow", steps=3, part=FRAME):
        q = smooth_path(np.c_[A(path, float), np.zeros(len(path))], steps)[:, :2]
        t = np.linspace(0, 1, len(q))
        self.add(part, color, glass.line(q, r * (.45 + .55 * np.sin(pi * t)), lift, 6, r * .6), finish)

    def glint(self, glass, path, r=.0048):
        q = smooth_path(np.c_[A(path, float), np.zeros(len(path))], 3)[:, :2]
        self.frame("#7E98A2", glass.line(q, r * np.sin(np.linspace(.3, pi - .3, len(q))), .0056, 5, .0014), "gloss")

    def lamp(self, at, r=.034, high=.075, cage=True):
        """The status lamp under its little cage."""
        at = A(at, float)
        self.frame(BRASS, turn([(0, -.012), (r * 1.35, -.012), (r * 1.42, .0), (r * 1.30, .010), (r * .9, .016)], 18, at=at), "metal")
        dome = [(r, .008), (r * 1.02, high * .45), (r * .86, high * .74), (r * .48, high * .93), (0, high)]
        self.add(LAMP, "#FFFFFF", turn(dome, 16, at=at), "gloss", lambda p, n: .80 + .20 * np.clip((p[:, 1] - at[1]) / high * 1.4, 0, 1))
        if cage:
            for q in (pi / 4, 3 * pi / 4):
                t = np.linspace(0, pi, 11)
                arc = np.c_[np.cos(t) * r * 1.22 * cos(q), .004 + np.sin(t) * high * 1.10, np.cos(t) * r * 1.22 * sin(q)]
                self.frame(BRASS, sweep(arc + at, .0042, sides=5, normal=A([-sin(q), 0, cos(q)])), "metal")

    def save(self, file, scale=1.0):
        """Bake, then write assets/voxels_cute/<file>.glb; `scale` is for a model placed in voxel units."""
        self.bake()
        if scale != 1.0:
            for b in self.bits:
                b[2] = b[2] * scale
        self.write(bake=False)
        (OUT / f"cast_{self.name}.glb").replace(OUT / f"{file}.glb")
