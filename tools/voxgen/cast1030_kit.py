"""What the flying Tollivers share: a body that swings from its shoulders and hips, bends at the elbow and the knee,
and is dressed in satin, tights and soft boots. Everybody is modelled at one height and scaled at the end."""
from cast474_kit import *
from cast_sculpt import outward as facing

GOLD, GOLD_DARK, CREAM, CREAM_DARK, CHALK = "#F2B53C", "#B97A22", "#FFF0D2", "#D9BC8C", "#F4EFE6"
FLIP_X = A([-1, 1, 1])
HY = 1.268  # The middle of the skull. Heads are modelled around the origin.
SIDES = ((-1, "l"), (1, "r"))


def star(at, r, inner=.46, turn_by=0.0, points=5):
    a = pi / 2 + turn_by + np.arange(points * 2) * pi / points
    k = np.where(np.arange(points * 2) % 2 == 0, r, r * inner)
    return poly(np.c_[at[0] + k * np.cos(a), at[1] + k * np.sin(a)], r * .10, 2)


def glow(base, warm, spots):
    """Skin with a bloom at each (place, reach, how much)."""
    b, w = A(hex_rgb(base)) / 255, A(hex_rgb(warm)) / 255

    def tint(p, n):
        k = np.zeros(len(p))
        for c, r, much in spots:
            k = np.maximum(k, much * np.exp(-(np.linalg.norm(p - A(c), axis=1) / r)**2))
        return b + (w - b) * k[:, None]
    return tint


class Tolliver:
    """levels: the trunk's rings (cast474_kit.trunk). wide: how far out the shoulders are. arm, leg: how stout the limbs."""

    def __init__(self, name, skin_color, warm, levels, wide=.176, arm=1.0, leg=1.0, size=1.0, things=None):
        self.skin, self.warm, self.size, self.fat, self.stout = skin_color, warm, size, arm, leg
        self.hip, self.knee, self.ankle = A([.088 * (.4 + .6 * leg), .545, 0]), A([.103 * (.4 + .6 * leg), .302, -.006]), A([.106 * (.4 + .6 * leg), .076, .012])
        self.shoulder = A([wide, .950, .004])
        self.elbow, self.wrist = self.shoulder + [.064, -.190, .002], self.shoulder + [.092, -.360, -.026]
        joints = {"torso": (0, .545, 0), "head": (0, 1.050, .010)} | (things or {})
        for s, side in SIDES:
            k = A([s, 1, 1])
            joints |= {f"arm_{side}": self.shoulder * k, f"fore_{side}": self.elbow * k, f"leg_{side}": self.hip * k, f"shin_{side}": self.knee * k}
        self.who = Person(name, joints)
        self.add = self.who.add
        self.body = Quick(blend(.045, trunk(levels, 2.15), limb([(-wide * .84, .942, .004), (wide * .84, .942, .004)], [.066 * (.5 + .5 * arm)] * 2)), (-.40, .40, -.34), (.40, 1.15, .34))
        self.suit = self.body.grown(.008)

    # ------------------------------------------------------------ dressing
    def torso(self, color, neck, tights, strap=None, legs=(.455, .92), trim=None, tris=620):
        """A leotard. neck: how far a point is inside the opening at the neck (below zero is open). strap: half width at
        the top of a singlet that leaves the shoulders bare. legs: where it ends in the middle, and how steeply it rises."""
        top = lambda p: p[:, 1] - 1.004
        solid = cut(.005, self.suit, neck)
        solid = keep(.004, solid, top)
        if strap:
            solid = keep(.010, solid, lambda p: np.abs(p[:, 0]) - np.interp(p[:, 1], [.80, .88, .96], [.40, strap + .030, strap]))
        edge = lambda x: legs[0] + legs[1] * np.maximum(np.abs(x) - .030, 0)
        solid = keep(.003, solid, lambda p: (edge(p[:, 0]) - p[:, 1]) / np.hypot(1, legs[1]))
        low = .40
        hips = keep(.003, self.body, lambda p: p[:, 1] - .66)
        self.add("torso", tights, skin(hips, (-.37, .38, -.32), (.37, .70, .32), .0110, 420), "satin")
        if trim:
            x = np.linspace(-1, 1, 41) * (self.half_at(.56) * .985)
            for z in (-1, 1):
                q, m = lay(self.suit, np.c_[x, edge(x), np.full(41, z * .13) * np.sqrt(np.clip(1 - (x / self.half_at(.56))**2, 0, 1)) + z * .01], .001, 1)
                self.add("torso", trim, sweep(q, .0060, .0048, 7, m), "satin")
        self.add("torso", color, skin(solid, (-.37, low - .03, -.32), (.37, 1.03, .32), .0120, tris), "satin")
        bare = keep(.004, self.body, lambda p: .74 - p[:, 1])
        self.add("torso", self.skin, skin(bare, (-.37, .72, -.30), (.37, 1.14, .30), .0120, 460), "skin", glow(self.skin, self.warm, [((0, 1.0, -.11), .05, .18)]))
        self.front = look(self.suit, (0, 0, 0))
        self.back = look(self.suit, (0, 0, 0), yaw(pi))

    def half_at(self, y):
        x = np.linspace(.05, .40, 200)
        return x[np.argmin(np.abs(self.suit(np.c_[x, np.full(200, y), np.zeros(200)])))]

    def piping(self, color, points, r=.0066, closed_=True):
        """A cord laid round the neck: rough points in space, front to shoulder to back."""
        p = A(points, float)
        p = np.vstack([p, p[:1]]) if closed_ else p
        q, m = lay(self.suit, p, .001, 2)
        self.add("torso", color, sweep(q, r, r * .85, 7, m), "satin")

    def trim(self, color, path, r=.0066, back=False, lift=.0012):
        q = smooth_path(np.c_[A(path, float), np.zeros(len(path))], 3)[:, :2]
        self.add("torso", color, (self.back if back else self.front).line(q, r, lift, 7), "satin")

    def belt(self, color, y, high, thick=.010, edge=None, solid=None):
        mid, out = ring_on(solid or self.suit, (0, y, 0), n=57)
        self.add("torso", color, loop(mid, high, thick, 8, unit(out)), "satin")
        if edge:
            for k in (-.86, .86):
                q, w = ring_on(solid or self.suit, (0, y + high * k, 0), n=57)
                self.add("torso", edge, loop(q + w * thick * .55, .0046, .0046, 6), "metal")

    # ------------------------------------------------------------ limbs
    def limbs(self, sleeve, long, tights, boots, trim, sole="#4A2F2C", wrap=CHALK, curl=((.30, .34, .40, .48), (.30, .34, .40, .48)), thumb=.40, boot_top=.200):
        """long: 0 leaves the arms bare, 1 a short sleeve, 2 a sleeve to the wrist."""
        for (s, side), bend in zip(SIDES, curl):
            self._arm(s, side, sleeve, long, trim, wrap, bend, thumb)
            self._leg(s, side, tights, boots, trim, sole, boot_top)

    def _put(self, part, color, f, low, high, s, cell, tris, finish="satin", tint=None):
        low, high = A(low, float), A(high, float)
        if s < 0:
            low, high = low * [1, 1, 1], high * [1, 1, 1]
            low[0], high[0] = -high[0], -low[0]
        g = f if s > 0 else (lambda p: f(p * FLIP_X))
        self.add(part, color, skin(g, low, high, cell, tris), finish, tint)

    def _arm(self, s, side, sleeve, long, trim, wrap, bend, thumb):
        a, b, w, f = self.shoulder, self.elbow, self.wrist, self.fat
        k = A([s, 1, 1])
        way, down = unit(b - a), unit(w - b)
        lo, hi = (a[0] - .13, .36, -.20), (w[0] + .17, 1.08, .17)
        # The shoulder is a ball in the arm itself, so it stays round with the arms straight up.
        upper = limb([a, a + way * .075 + [.004 * f, 0, 0], a + way * .135, b], A([.0700, .0660, .0600, .0560]) * f)
        self._put(f"arm_{side}", self.skin if not long else sleeve, upper if not long else grow(upper, .004), lo, hi, s, .0092, 470, "skin" if not long else "satin", None if long else glow(self.skin, self.warm, [(b * k + A([s * .02, 0, .05]), .05, .22)]))
        if long == 1:
            c = a + way * .108
            cut_ = lambda p: (p - c) @ way
            # A short puffed sleeve over a bare arm.
            puff = keep(.008, blend(.03, limb([a, c], A([.079, .080]) * f), limb([a, c], A([.074, .076]) * f)), cut_)
            self.who.bits.pop()
            self._put(f"arm_{side}", self.skin, upper, lo, hi, s, .0092, 380, "skin")
            self._put(f"arm_{side}", sleeve, puff, lo, hi, s, .0098, 420)
            cuffed(self.who, f"arm_{side}", trim, c * k, way * k, .0705 * f, .024, .0130, "satin", sides=20, seed=3)
        turned = np.column_stack([np.cross(down, unit(-Z + down * down[2])), -down, -unit(-Z + down * down[2])])
        palm = moved(hand(1.24 * (.55 + .45 * f), bend, thumb, .055, 1, 1.20), w + down * .004, turned)
        fore = limb([b, b + (w - b) * .30, b + (w - b) * .72, w], A([.0560, .0580, .0490, .0415]) * f)
        whole = blend(.020, fore, palm)
        warm = [((w + down * (.075 + i * .001)) * k + A([s * .03, 0, -.03 + i * .024]), .018, .22) for i in range(3)]
        if long == 2:
            self._put(f"fore_{side}", self.skin, blend(.012, palm, limb([w - down * .03, w], A([.038, .0400]) * f)), lo, hi, s, .0064, 640, "skin", glow(self.skin, self.warm, warm))
            cloth_ = keep(.004, grow(fore, .005), lambda p: (p - w) @ down + .004)
            self._put(f"fore_{side}", sleeve, cloth_, lo, hi, s, .0092, 300)
            cuffed(self.who, f"fore_{side}", trim, (w - down * .008) * k, down * k, .0440 * f, .030, .0090, "satin", sides=18, seed=4)
        else:
            self._put(f"fore_{side}", self.skin, whole, lo, hi, s, .0066, 800, "skin", glow(self.skin, self.warm, warm + [(b * k + A([s * .02, 0, .05]), .05, .22)]))
            # Wrist wraps: three turns of white tape, dusty with chalk.
            for i in range(3):
                q = w - down * (.010 + i * .0225)
                cuffed(self.who, f"fore_{side}", wrap, q * k, unit(down * k + A([.10 * (-1)**i, 0, .05])), (.0425 + i * .0022) * f, .027, .0068, "cloth", .0012, 18, i)

    def _leg(self, s, side, tights, boots, trim, sole, boot_top):
        h, n, a, f = self.hip, self.knee, self.ankle, self.stout
        k = A([s, 1, 1])
        way = unit(n - h)
        lo, hi = (-.06, -.02, -.24), (.29, .70, .19)
        r = A([.0880, .0900, .0820, .0700]) * f
        thigh = blend(.012, limb([h + way * .012, h + way * .07, h + way * .15, n], r), egg(n + [0, 0, -.020 * f], A([.056, .058, .056]) * f))
        self._put(f"leg_{side}", tights, thigh, lo, hi, s, .0100, 480)
        rot = yaw(-.20)
        put = lambda q: A(q) @ rot.T + A([a[0], 0, 0])
        shin = limb([n, n + [.002, -.06, .010], n + [.003, -.12, .014], a + [0, .05, .002], a], A([.0700, .0700, .0640, .0510, .0460]) * f)
        shin = blend(.012, shin, egg(n + [0, 0, -.020 * f], A([.056, .058, .056]) * f))
        self._put(f"shin_{side}", tights, keep(.003, shin, lambda p: boot_top - .025 - p[:, 1]), lo, hi, s, .0100, 300)
        # Soft boots with a pointed cuff and a thin sole.
        foot = blend(.034, egg(put((0, .046, .010)), (.054, .046, .062), rot), egg(put((.003, .042, -.072)), (.062, .041, .078), rot))
        boot_ = blend(.030, grow(shin, .009), foot)
        cuff = lambda p: p[:, 1] - boot_top - .034 * np.clip(1 - np.abs(p[:, 0] - n[0]) / .055, 0, 1) * (p[:, 2] < .01)
        boot_ = keep(.005, boot_, cuff, lambda p: .010 - p[:, 1])
        boot_ = creased(boot_, [((a[0] - .06, .098, -.035), (a[0] + .06, .098, -.035), .010, -.0035), ((a[0] - .06, .125, -.030), (a[0] + .06, .125, -.030), .010, .0025)])
        self._put(f"shin_{side}", boots, boot_, lo, hi, s, .0082, 760)
        slab = keep(.004, grow(foot, .0045), lambda p: p[:, 1] - .020, lambda p: .0005 - p[:, 1])
        self._put(f"shin_{side}", sole, slab, lo, hi, s, .0088, 240, "satin")
        # Piping round the cuff and up the laces.
        t = np.linspace(0, 2 * pi, 49)
        out = np.c_[np.cos(t), np.zeros(49), np.sin(t)]
        c = A([n[0], boot_top, .008])
        p = c + out * .16
        g = grow(shin, .009)
        for _ in range(40):
            p[:, 1] = boot_top + .034 * np.clip(1 - np.abs(p[:, 0] - n[0]) / .055, 0, 1) * (p[:, 2] < .01)
            p = p - out * (g(p) * .8)[:, None]
        self.add(f"shin_{side}", trim, loop(p * k, .0062, .0058, 7), "satin")
        ankle = Face.on(lambda p: boot_(p * k), (s * n[0], .15, 0), yaw(-s * .10))
        for i in range(4):
            v = boot_top - .234 + i * .021
            w_ = .017 + .002 * i
            for q in (-1, 1):
                self.add(f"shin_{side}", trim, ankle.line([(q * w_, v), (0, v + .010), (-q * w_, v + .020)], .0032, .0022, 4), "satin")

    # ------------------------------------------------------------ head
    def head(self, skull, nose, ears=(.205, -.052, .004), ear_size=1.0, cheeks=(.126, -.080, -.150), much=.62, creases=(), inner="#9A4A36", tris=1300):
        whole = blend(.027, blend(.012, skull, nose), limb([(0, -.300, .034), (0, -.13, .014)], [.066 * (.5 + .5 * self.fat), .072 * (.5 + .5 * self.fat)]))
        whole = creased(whole, creases)
        tip = [(A([0, -.060, -.226]), .034, .42)]
        self.add("head", self.skin, skin(whole, (-.27, -.36, -.275), (.27, .25, .25), .0092, tris), "skin",
                 glow(self.skin, self.warm, [(A(cheeks) * [s, 1, 1], .060, much) for s in (-1, 1)] + tip))
        for s in (-1, 1):
            ear(self.who, self.skin, inner, ears, ear_size, s)
        self.skull = skull
        return look(Quick(skull, (-.27, -.27, -.26), (.27, .26, .26)), (0, 0, 0))

    def set_head(self, tip=0.0, lean=0.0, turn_by=0.0):
        rot = roll(lean) @ yaw(turn_by) @ pitch(tip)
        for bit in self.who.bits:
            if bit[0].split("__")[0] in ("head", "eyes", "eyes_shut"):
                bit[2][:] = bit[2] @ rot.T + [0, HY, -.006]
                bit[3][:] = bit[3] @ rot.T
        for name in self.who.joints:
            if name.startswith("head__"):
                self.who.joints[name] = rot @ self.who.joints[name] + [0, HY, -.006]

    def write(self):
        for bit in self.who.bits:
            bit[2] = bit[2] * self.size
        self.who.joints = {k: v * self.size for k, v in self.who.joints.items()}
        self.who.write()


def feathers(who, center, dome):
    """A way to lay locks by compass: (degrees round from the front toward +X, degrees up, how far off the head)."""
    tuft = tresses(who, center)

    def lay_(color, rows, size, flat=.56, steps=2, sides=8, **more):
        points = []
        for a, e, lift in rows:
            a, e = np.radians([a, e])
            points.append(A(center) + (A(dome) + lift) * A([sin(a) * cos(e), sin(e), -cos(a) * cos(e)]))
        tuft(color, points, size, flat, steps, sides, **({"root": .5, "tip": .06, "groove": .09} | more))
    return lay_
