"""Otto, who has measured everything twice. Run python tools/voxgen/cast433_otto.py."""
from cast464_kit import *

SKIN, LIP, INK, WHITE, IRIS = "#9A6040", "#6E2F2B", "#1E1312", "#FFFDF6", "#6B3A1E"
HAIR, BROW = "#CFCBDD", "#B9B4CB"
MUSTARD, MAGENTA, TEAL, CREAM, TURNUP = "#E3A322", "#CB2B7F", "#1E8279", "#EFE2C6", "#7DBDB0"
GOLD, LEATHER, BOOT, SOLE, SEAM, RED = "#D09A34", "#6B4030", "#5E3B2F", "#3A2A28", "#B99A6B", "#D8263C"

SHOULDER = A([.66, 4.0, 0])
NECK = (0, 4.62, .04)
c = Cast("otto", {"torso": (0, 2.6, 0), "head": NECK, "eyes": NECK, "eyes_shut": NECK,
                  "arm_l": SHOULDER*[-1, 1, 1], "arm_r": SHOULDER, "leg_l": (-.38, 2.4, 0), "leg_r": (.38, 2.4, 0)})
c.rough.update({GOLD: .3, INK: .2, IRIS: .25, WHITE: .35, SKIN: .62, HAIR: .55, MUSTARD: .75, MAGENTA: .75, TEAL: .85, CREAM: .88, BOOT: .5, LEATHER: .55, RED: .3})
c.metal.update({GOLD: .35})
a_ = np.linspace(0, 2*pi, 33)
ring_ = np.c_[np.sin(a_), 0*a_, -np.cos(a_)]
hoop = np.c_[np.cos(a_), 0*a_, np.sin(a_)]

# --- Face ---
face = blend(.26, ell((0, 5.72, .05), (1.17, 1.04, 1.07)), ell((0, 5.2, -.12), (.9, .5, .78)), ell((0, 4.9, -.42), (.38, .24, .34)),
             ell((.55, 5.27, -.52), (.4, .32, .34)), ell((-.55, 5.27, -.52), (.4, .32, .34)))
NZ = in_front(face, 0, 5.42) + [0, 0, -.07]


def soft(p, x, y, w, h):
    return np.exp(-((abs(p[:, 0]) - x)/w)**2 - ((p[:, 1] - y)/h)**2) * (p[:, 2] < 0)


def complexion(p):
    rosy = (.6*soft(p, .72, 5.22, .24, .17) + .35*np.exp(-((p - NZ)**2).sum(-1)/.03))[:, None]
    return 1 - rosy*A([-.12, .3, .22])


head = c.part("head")
head.add(SKIN, star(face, (0, 5.4, -.1), 18, 28, front=-.42), complexion)
head.add(SKIN, star(ell(NZ, (.15, .135, .15)), NZ, 8, 14), complexion)
for s in (-1, 1):
    ear(head, SKIN, s, (s*1.16, 5.36, .08), .86)
    head.oval(GOLD, (s*1.24, 4.99, -.02), (.115, .115, .115), lat=8, lon=12)
    # Thin brows, one lifted a little: she has heard that figure before.
    up = .07 if s > 0 else 0
    brow = resample(in_front(face, s*A([.2, .34, .52, .68, .8]), A([6.07, 6.16, 6.19, 6.14, 6.02]) + up) + [0, 0, -.03], 10)
    head.lock(BROW, brow, .058, .6, -Z, 10, .08, ((0, .15, .45, .8, 1), (.5, .95, 1, .7, .15)), 1.0, 2, 8)

eyes, shut = c.part("eyes"), c.part("eyes_shut")
EX, EY = .46, 5.61
on = lambda k: (lambda p: face(p) - k)


def lid_shape(a):
    """The upper part of an eye, cut off straight below."""
    x, y = np.cos(a), np.sin(a)
    return x*1.06, np.where(y > 0, y*1.08, .1*y)


for s in (-1, 1):
    eyes.decal(WHITE, face, s*EX, EY, .27, .275, .014, sides=26, dome=.03)
    eyes.decal(IRIS, on(.034), s*(EX - .02), EY - .01, .19, .21, .012, sides=22, dome=.014)
    eyes.decal(INK, on(.052), s*(EX - .02), EY - .01, .132, .152, .01, sides=18, dome=.006)
    eyes.decal(WHITE, on(.07), s*(EX - .02) - .065, EY + .055, .052, .058, .012, sides=10, dome=.006)
    # A calm upper lid, down over the top of the eye, with its lash line.
    eyes.decal(SKIN, on(.066), s*EX, EY + .155, .27, .15, .03, .0, lid_shape, 24, dome=.03)
    x = np.linspace(-.28, .28, 11)
    lash, n = hug(face, in_front(face, s*(EX + x), EY + .15 - .04*(x/.28)**2 + .03*x), .115 - .06*(x/.28)**2)
    eyes.line(INK, lash, .03*np.interp(x, [-.28, -.17, .28], [.45, 1, 1]), .025, 5, n)
    tip, n = hug(face, in_front(face, s*(EX + A([.26, .32, .37])), EY + A([.125, .15, .2])), .05)
    eyes.line(INK, tip, [.028, .02, .004], .016, 5, n)
    t = np.linspace(.1, pi - .1, 13)
    lid, n = hug(face, in_front(face, s*EX + .22*np.cos(t), EY + .02 - .12*np.sin(t)), .014)
    shut.line(INK, lid, .034*np.r_[.4, np.ones(11), .4], .026, 6, n)
# A small smile, higher at one side.
t = np.linspace(-1, 1, 17)
mouth, n = hug(face, in_front(face, .02 + .34*t, 4.98 + .115*t**2 + .04*t), .004)
head.line(LIP, mouth, .03*(1.05 - .55*t**4), .022, 6, n)
p, n = hug(face, in_front(face, .4 + A([-.03, .015, .02]), 5.13 + A([.06, .02, -.05])), .004)
head.line(LIP, p, [.006, .018, .006], .014, 5, n)
for s in (-1, 1):
    # Laughter lines.
    for k in (0, 1):
        p, n = hug(face, in_front(face, s*(.95 + A([0, .05, .1])), 5.6 - .11*k + A([0, .015, .045 - .05*k])), .003)
        head.line(LIP, p, [.004, .012, .004], .01, 4, n, tone=1.25)

# Big round glasses in gold, their arms over the ears.
for s in (-1, 1):
    mid = A([s*.49, 5.59, -1.25])
    lens = head.at(mid, yaw(s*-.2))
    b_ = np.linspace(0, 2*pi, 27)
    rim = np.c_[.43*np.sin(b_), .43*np.cos(b_), 0*b_]
    lens.loop(GOLD, rim[::-1], 0.046, .046, 6, unit(rim[::-1]))
    hinge = mid + yaw(s*-.2) @ A([s*.43, .1, 0])
    head.line(GOLD, [hinge, hinge + [s*.1, .01, .06], (s*1.12, 5.7, -.66), (s*1.2, 5.68, -.2), (s*1.2, 5.6, .1)], .038, .038, 6, Y)
    head.block(GOLD, hinge + A([s*.03, 0, .01]), (.05, .065, .05), .5, lat=5, lon=8)
head.line(GOLD, [(-.09, 5.63, -1.32), (-.045, 5.69, -1.35), (.045, 5.69, -1.35), (.09, 5.63, -1.32)], .04, .04, 7, Y)

# --- Hair: silver, full, rolled back from the brow under a band, and up into a bun ---
crown, size = A([0, 5.98, .26]), A([1.24, 1.02, 1.1])
cap = blend(.2, ell(crown, size), ell((0, 5.5, .46), (1.04, .68, .8)))
head.add(HAIR, star(cap, crown, 9, 20), .66)
KNOT = A([0, 6.62, .9])
out = lambda p: unit((p - A([0, 5.8, .22]))/A([1.3, 1.15, 1.15])**2)
for az in np.linspace(72, 288, 11):
    q = az*pi/180
    back = max(0, -cos(q))
    low = A([1.2*sin(q), 5.5 - .5*back, .3 - 1.02*cos(q)*.92])
    path = []
    o = A([0, 5.75, .3])
    for k in (0, .25, .5, .75):
        m = low*(1 - k) + (KNOT + A([.28*sin(q), 0, -.25*cos(q)]))*k
        d = unit(m - o)
        path.append(shoot(cap, o, d, 3) + d*(.06 if k else -.04))
    path.append(KNOT + A([.26*sin(q), .06, -.2*cos(q)]))
    head.lock(HAIR, path, .37, .42, lambda p: unit((p - A([0, 5.75, .3]))/size**2), 9, .14, ((0, .12, .4, .75, 1), (.45, .85, 1, .85, .6)), .82, sides=8)
SWOOP = ((0, .1, .35, .65, .88, 1), (.5, .82, 1, .95, .6, .1))
for pts, w, flat in [
        # over her right side, the larger half: up off the parting, down over the temple, a curl at the end
        ([(-.3, 6.74, -.3), (.22, 6.98, -.34), (.8, 6.8, -.2), (1.2, 6.36, .1), (1.3, 5.86, .42), (1.14, 5.5, .74)], .37, .52),
        ([(-.34, 6.62, -.62), (.12, 6.84, -.82), (.72, 6.66, -.76), (1.14, 6.26, -.42), (1.33, 5.84, -.04), (1.3, 5.52, .3)], .37, .54),
        ([(-.38, 6.52, -.84), (-.04, 6.7, -1.02), (.44, 6.66, -1.02), (.92, 6.32, -.82), (1.22, 5.84, -.5), (1.38, 5.6, -.2), (1.5, 5.62, -.04)], .31, .56),
        # over her left
        ([(-.24, 6.78, -.26), (-.68, 6.88, -.26), (-1.08, 6.52, -.02), (-1.3, 6.02, .3), (-1.26, 5.62, .62)], .36, .52),
        ([(-.3, 6.66, -.6), (-.68, 6.62, -.72), (-1.06, 6.28, -.5), (-1.31, 5.84, -.12), (-1.3, 5.54, .2)], .35, .54),
        ([(-.36, 6.56, -.84), (-.66, 6.52, -.92), (-1.0, 6.22, -.76), (-1.24, 5.78, -.46), (-1.38, 5.58, -.18), (-1.5, 5.62, -.02)], .28, .56),
        # rolled back from the parting
        ([(-.34, 6.5, -.84), (-.3, 6.84, -.66), (-.22, 6.98, -.2), (-.12, 6.94, .3), (-.04, 6.8, .7)], .32, .5),
        ([(.02, 6.66, -.8), (.24, 6.88, -.5), (.4, 6.96, -.05), (.34, 6.88, .4), (.14, 6.74, .75)], .32, .5),
        ([(-.55, 6.6, -.66), (-.64, 6.82, -.34), (-.58, 6.88, .08), (-.42, 6.82, .45), (-.18, 6.72, .78)], .3, .5)]:
    head.lock(HAIR, pts, w, flat, out, 11, .16, SWOOP, .8, sides=9)
# The band, from ear to ear.
q = np.linspace(-1.75, 1.75, 31)
o = A([0, 5.72, .2])
d = unit(np.c_[np.sin(q), np.cos(q), .24*np.cos(q)])
path = shoot(cap, np.tile(o, (31, 1)), d, 3)
path = path + d*(.13 + .05*abs(np.sin(q))**3)[:, None]
head.line(MUSTARD, path, .19, .085, 8, d)
for k in range(2, 30, 3):
    head.stud(GOLD, path[k] + d[k]*.075, d[k], .06, .6, 8)
# The bun: strands wound round a leaning ball.
lean = rotation_to(unit(A([.05, .8, .6])))
bun = head.at(KNOT + A([.02, .17, .24]), lean)
lat = np.linspace(-pi/2, pi/2, 13)
az = np.arange(38)*2*pi/38
wave = 7*(az[None] + .75*np.sin(lat)[:, None])
groove = (.5 + .5*np.cos(wave))**3 * np.cos(lat)[:, None]**.6
r = .64*(1 - .12*groove)
g = np.stack([r*np.cos(lat)[:, None]*np.cos(az), .86*r*np.sin(lat)[:, None], r*np.cos(lat)[:, None]*np.sin(az)], -1)
pos, nor, idx = skin(g)
bun.add(HAIR, (pos, nor, idx), (1.05 - .5*groove).reshape(-1))
bun.loop(MUSTARD, hoop*.52 + [0, -.34, 0], .11, .11, 8, hoop, tone=lambda p: 1 - .16*(np.cos(np.arctan2(p[:, 2], p[:, 0])*14) > 0))

# --- Shirt, belt and trousers ---
torso = c.part("torso")
chest = loft([(2.5, 0, 0, .66, .56, .54, 2.3), (3.1, 0, 0, .66, .56, .5, 2.3), (3.6, 0, 0, .64, .48, .46, 2.3), (3.85, 0, .01, .54, .4, .42, 2.2), (4.05, 0, .03, .36, .32, .34, 2), (4.25, 0, .04, .26, .26, .28, 2)])
chest = folds(chest, ([(-.4, 2.95, -.6), (-.1, 2.87, -.66), (.3, 2.97, -.6)], .06, .04), ([(-.3, 3.18, -.6), (0, 3.08, -.66), (.35, 3.14, -.6)], .06, .035))
torso.add(MUSTARD, upright(chest, np.linspace(2.65, 4.2, 9), 22))
torso.add(SKIN, upright(chain([(0, 3.9, .04), (0, 5.0, .04)], .25), np.linspace(4.0, 4.85, 4), 14), A([.94, .86, .84]))
hips = blend(.2, loft([(2.1, 0, 0, .58, .4, .42, 2.3), (2.4, 0, 0, .68, .52, .54, 2.4), (2.8, 0, 0, .65, .56, .55, 2.3)]), ell((.36, 2.05, 0), (.33, .5, .35)), ell((-.36, 2.05, 0), (.33, .5, .35)))
torso.add(TEAL, star(hips, (0, 2.3, 0), 12, 22))
belt = shoot(blend(.05, chest, hips), A([0, 2.72, 0]), ring_, 3) + ring_*.025
belt[-1] = belt[0]
torso.loop(LEATHER, belt, .125, .05, 6, ring_)
torso.buckle(GOLD, (0, 2.72, -.67), .36, .32, .042, yaw(pi))
y = np.linspace(3.75, 2.85, 9)
edge, n = hug(chest, in_front(chest, 0*y - .1, y), .006)
torso.line(MUSTARD, edge, .022, .018, 5, n, tone=.72)
for y in (3.36, 3.02):
    p, n = hug(chest, in_front(chest, 0, y).reshape(1, 3), .015)
    torso.stud(GOLD, p[0], n[0], .05, .5, 8)

# --- The lab coat: a thick open shell, wide at the hem ---
coat = loft([(1.32, 0, 0, 1.24, 1.24, 1.2, 2.3), (1.7, 0, 0, 1.14, 1.12, 1.08, 2.3), (2.2, 0, 0, .99, .9, .88, 2.25), (2.75, 0, 0, .85, .72, .7, 2.3), (3.2, 0, 0, .81, .66, .62, 2.3),
             (3.65, 0, 0, .8, .57, .58, 2.3), (3.88, 0, .01, .7, .48, .5, 2.2), (4.08, 0, .03, .5, .4, .43, 2.1), (4.24, 0, .04, .38, .34, .38, 2)])
flat = coat
sink = lambda pts: hug(flat, A(pts), 0)[0]
drape = [([(s*.9, 2.6, z), (s*1.05, 1.9, z*1.3), (s*1.2, 1.35, z*1.6)], .17, .1) for s in (-1, 1) for z in (.34, -.12)]
drape += [([(x, 2.6, .65), (x*1.4, 1.9, .95), (x*1.7, 1.35, 1.15)], .17, .1) for x in (-.36, .36)]
drape += [([(s*.76, 3.05, -.45), (s*.55, 2.86, -.62), (s*.38, 2.9, -.68)], .07, .04) for s in (-1, 1)]
coat = folds(coat, *[(sink(p), w, h) for p, w, h in drape])
OPEN = (A([1.3, 2.1, 2.7, 3.2, 3.6, 3.95, 4.25]), A([.6, .46, .37, .31, .33, .31, .27]))
COLS = 28
rows = []
for y in A([1.34, 1.46, 1.68, 2.05, 2.4, 2.7, 3.0, 3.3, 3.56, 3.76, 3.94, 4.1, 4.22]):
    x0 = np.interp(y, *OPEN)
    q0 = np.arctan2(x0, -in_front(flat, x0, y)[2])
    q = q0 + (2*pi - 2*q0)*np.linspace(0, 1, COLS)
    rows.append(shoot(coat, np.tile(A([0, y, 0]), (COLS, 1)), np.c_[np.sin(q), 0*q, -np.cos(q)], 3))
g = A(rows)
probe = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
g = g if (probe*(g*[1, 0, 1])).sum() > 0 else g[:, ::-1]
torso.add(CREAM, slab(g, .11), lambda p: np.where((flat(p) < -.07) & (p[:, 1] < 3.9), .62, .88 + np.clip(3*flat(p), -.08, .2)))
coat = inflate(coat, .045)
for s in (-1, 1):
    y = np.linspace(2.75, 1.62, 11)
    p, n = hug(coat, in_front(coat, s*(np.interp(y, *OPEN) + .13), y), .0)
    torso.stitches(SEAM, p, n, .15, .1, .017)
q = np.linspace(.56, 2*pi - .56, 60)
p = shoot(coat, np.tile(A([0, 1.55, 0]), (60, 1)), np.c_[np.sin(q), 0*q, -np.cos(q)], 3)
torso.stitches(SEAM, p, slope_of(coat, p), .17, .11, .017)
y = np.linspace(3.9, 1.6, 12)
p = shoot(coat, np.c_[0*y, y, 0*y], np.tile(Z, (12, 1)), 3)
torso.line(CREAM, p, .022, .012, 5, slope_of(coat, p), tone=.72)
q = np.linspace(-.62, .62, 9)
p = shoot(coat, np.tile(A([0, 2.72, 0]), (9, 1)), np.c_[np.sin(q), 0*q, np.cos(q)], 3)
n = slope_of(coat, p)
torso.line(CREAM, p + n*.03, .13, .045, 8, n)
for k in (1, -2):
    torso.stud(GOLD, p[k] + n[k]*.07, n[k], .06, .5, 10)
for s in (-1, 1):
    # The turned collar and the lapels.
    rows = []
    for t in np.linspace(0, 1, 9):
        q = pi - t*(pi - .7)
        d = A([s*sin(q), 0, -cos(q)])
        f = max(0, (t - .5)/.5)
        top = d*A([.42, 0, .42]) + A([0, 4.36 - .2*f**1.5, .05 - .08*f])
        tip = d*A([.68, 0, .64]) + A([s*.12*f, 4.04 - .12*f, .04 - .1*f])
        roll = d*A([.55, 0, .54]) + A([0, 4.46 - .2*f**1.5, .05 - .1*f])
        w = np.linspace(0, 1, 6)[:, None]
        rows.append((1-w)**2*top + 2*w*(1-w)*roll + w**2*tip)
    g = A(rows)
    torso.add(CREAM, slab(g if s > 0 else g[:, ::-1], .09), 1.02)
    rows = []
    for t in np.linspace(0, 1, 9):
        y = 4.0 - .9*t
        x0 = np.interp(y, *OPEN) - .02
        w = np.interp(t, [0, .1, .16, .3, .7, 1], [.18, .24, .38, .37, .2, .06])
        up = np.linspace(0, 1, 5)
        p, _ = hug(flat, in_front(flat, s*(x0 + w*up), y + .1*up*(t > .12)), .09 - .03*t)
        rows.append(p if s > 0 else p[::-1])
    torso.add(CREAM, slab(A(rows)[::-1], .075), 1.0)
    p, n = hug(coat, in_front(coat, s*.5, 2.9).reshape(1, 3), .02)
    torso.stud(GOLD, p[0], n[0], .075, .5, 10)
# The big pocket on her right: a magenta notebook with a coil, and a teal pen.
AT = in_front(coat, .8, 2.04)
pocket = torso.patch(CREAM, coat, AT, .29, .3, .1, .3, sides=20, bend=lambda u, v: (u*(1 - .06*v), v))
torso.stitches(SEAM, *pocket(.06, -.006), .13, .09, .016)
n = slope_of(coat, AT[None])[0]
side = unit(np.cross(Y, n))
up = np.cross(n, side)
book = torso.at(AT + n*.06 + up*.3, np.column_stack([side, up, n]) @ spin(.06))
book.block(MAGENTA, (-.03, .06, 0), (.2, .24, .055), .15, lat=6, lon=16)
book.block(WHITE, (-.03, .068, 0), (.185, .24, .036), .1, lat=4, lon=12)
for x in np.linspace(-.16, .1, 5):
    t = np.linspace(0, 2*pi, 9)
    book.loop(GOLD, np.c_[0*t + x, .29 + .055*np.cos(t), .07*np.sin(t)], .014, .014, 4, X)
book.line(TEAL, [(.2, -.1, .03), (.215, .3, .03), (.22, .36, .03)], [.045, .045, .03], None, 8)
book.line(GOLD, [(.222, .28, .08), (.216, .1, .08)], .014, .014, 4, Z)
# On her left a small pocket with a flap; a mustard patch by the hem.
AT = in_front(coat, -.76, 2.3)
torso.patch(CREAM, coat, AT, .19, .17, .05, .3, sides=16)
flap = torso.patch(CREAM, coat, AT + A([0, .13, 0]), .215, .075, .09, .3, sides=16)
p, n = hug(coat, (AT + A([0, .1, -.05]))[None], .09)
torso.stud(GOLD, p[0], n[0], .045, .5, 8)
for at, w, h in ((in_front(coat, -.92, 1.78), .19, .15), (shoot(coat, A([[0, 1.86, 0]]), unit(A([[.62, 0, .8]])), 3)[0], .2, .17)):
    path = torso.patch(MUSTARD, coat, at, w, h, .035, .2, sides=16)
    p, n = path(.045, .0)
    for k in range(2, 16, 4):
        torso.stud(GOLD, p[k], n[k], .03, .6, 6)

# --- The neckerchief ---
q = a_
roll = np.c_[.4*np.sin(q), 4.42 - .14*(.5 + .5*np.cos(q)), .04 - .42*np.cos(q)]
roll[-1] = roll[0]
torso.loop(MAGENTA, roll, .12, .12, 9, ring_, tone=lambda p: .97 - .12*(np.cos(np.arctan2(p[:, 0], p[:, 2])*9 + p[:, 1]*14) > .5))
knot = folds(box((0, 4.17, -.52), (.13, .13, .11), .09), ([(-.05, 4.05, -.64), (-.03, 4.3, -.64)], .025, -.02), ([(.05, 4.05, -.64), (.03, 4.3, -.64)], .025, -.02))
torso.add(MAGENTA, star(knot, (0, 4.17, -.52), 8, 14))
TAIL = ((0, .15, .5, .8, .95, 1), (.35, .6, .95, 1, .7, .25))
torso.lock(MAGENTA, [(.03, 4.12, -.57), (.14, 3.92, -.72), (.24, 3.7, -.77), (.3, 3.46, -.78)], .19, .28, unit(A([.2, .2, -1])), 9, .2, TAIL, .8, sides=9)
torso.lock(MAGENTA, [(-.03, 4.12, -.57), (-.12, 3.92, -.73), (-.2, 3.72, -.79), (-.22, 3.54, -.8)], .18, .28, unit(A([-.2, .2, -1])), 9, .2, TAIL, .8, sides=9)

# --- Legs: teal trousers turned up over patched boots ---
for name, s in (("leg_l", -1), ("leg_r", 1)):
    leg = c.part(name, rot=np.diag([s, 1, 1]))
    cloth = chain([(.38, 2.4, 0), (.4, 1.6, 0), (.42, .8, .01)], [.33, .35, .35])
    cloth = folds(cloth, ([(.1, 1.24, -.22), (.42, 1.14, -.36), (.72, 1.26, -.2)], .06, .05), ([(.12, 1.32, .25), (.42, 1.22, .36), (.72, 1.33, .2)], .06, .05))
    leg.add(TEAL, upright(cloth, np.r_[np.linspace(.92, 2.2, 9), 2.42, 2.58], 18, x=([.8, 2.4], [.42, .38])))
    hem = A([.42, .98, .01]) + ring_[::2]*A([.41, 0, .42]) + .014*np.sin(3*a_[::2])[:, None]*Y
    leg.loop(TURNUP, hem, .125, .07, 8, ring_[::2], tone=lambda p: 1 - .16*(p[:, 1] < .92))
    foot = leg.at((.45, 0, .04), yaw(-.14))
    shape = boot(foot, BOOT, SOLE, .88, .76, .82, .36, 10, toe=.8)
    cut = blend(.09, lambda p, f=shape: .03 - f(p), lambda p: -(p[..., 2] + .5 + .3*p[..., 0]**2), lambda p: p[..., 1] - .1)
    cap = lambda p, f=cut: -f(p)
    foot.add(MUSTARD, star(cap, (0, .3, -.66), 10, 20))
    for y, z in ((.5, -.42), (.62, -.36), (.74, -.31)):
        p, n = hug(shape, [(-.2, y - .02, z), (-.08, y + .03, z - .02), (.08, y + .03, z - .02), (.2, y - .02, z)], .02)
        foot.line(MUSTARD, p, .034, .026, 6, n)
        for k in (0, -1):
            foot.stud(GOLD, p[k], n[k], .04, .6, 6)


# --- Arms: sleeves rolled to the elbow ---
def sleeve(arm, elbow, wrist, far=.3, patch=False):
    d1, d2 = unit(elbow - SHOULDER), unit(wrist - elbow)
    end = elbow + d2*far
    cloth = blend(.1, chain([SHOULDER - d1*.04, elbow], [.3, .31]), chain([elbow, end], [.31, .32]))
    inner = unit(d2 - d1)
    side = unit(np.cross(d1, d2))
    cloth = folds(cloth, *[([elbow + inner*.28 + side*.2 + d1*k, elbow + inner*.32 + d1*k*.6, elbow + inner*.28 - side*.2 + d1*k], .05, .045) for k in (-.2, -.02)])
    outer = -inner
    turn = [elbow - outer*.02 + .12*(d2*np.sin(q) - d1*np.cos(q)) for q in np.linspace(.35, 1.2, 3)]
    axis = [SHOULDER - d1*k for k in (.3, .26, .17, .04)] + [SHOULDER + (elbow - SHOULDER)*k for k in (.2, .4, .6, .8)] + turn + [elbow + (end - elbow)*k for k in (.6, 1)]
    arm.add(CREAM, wrap(cloth, axis, 18, 2.0), .97)
    across = unit(np.cross(d2, Z if abs(d2[2]) < .8 else Y))
    k = arm.at(end, np.column_stack([across, d2, np.cross(across, d2)]))
    prof = [(.3, -.06), (.36, -.12), (.4, -.08), (.42, .04), (.415, .16), (.38, .21), (.33, .18), (.29, .06), (.2, -.02)]
    a = a_[:-1:2]
    k.add(CREAM, skin(A([hoop[:-1:2]*r + (y + .012*np.sin(2*a))[:, None]*Y for r, y in prof])), np.repeat(A([.8, .95, 1, 1, 1, 1, .8, .55, .45]), 16))
    k.stitches(SEAM, hoop*.42 + [0, .1, 0], hoop, .13, .09, .014)
    if patch:
        m = SHOULDER + d1*.2
        at = shoot(cloth, m[None], unit(-inner + A([0, .5, -.7]))[None], 2)[0]
        path = arm.patch(MUSTARD, cloth, at, .17, .15, .04, .3, sides=16)
        arm.stitches(CREAM, *path(.035, .0), .08, .06, .012)
    return end, d2


# The right hand holds a thermometer up to the light, clear of her face.
arm = c.part("arm_r")
hold = A([1.78, 4.72, -1.0])
lean = spin(-.1) @ pitch(-.06)
elbow, wrist = A([1.42, 3.42, -.12]), hold + lean @ A([.2, -.12, .34])
end, d = sleeve(arm, elbow, wrist, .3)
hand = fist(.1, .92).placed(hold, lean)
bare = blend(.12, chain([end - d*.05, wrist], [.235, .2]), hand)
limb(arm, SKIN, bare, resample([end - d*.02, end*.5 + wrist*.5, wrist], 6, 2), (.9, 3.2, -1.7), (2.7, 5.4, .1), .087, tone=hand.tone)
glass = c.part("arm_r__Thermometer", hold, lean @ yaw(.12))
prof = [(.0, -.5), (.09, -.49), (.13, -.44), (.13, -.3)]
glass.oval(RED, (0, -.5, 0), (.15, .15, .15), lat=8, lon=14)
glass.block(WHITE, (0, .42, 0), (.15, .84, .075), .6, lat=10, lon=18)
glass.block(GOLD, (0, -.36, 0), (.165, .06, .09), .5, lat=5, lon=14)
glass.oval(GOLD, (0, 1.27, 0), (.07, .05, .06), lat=5, lon=10)
for z, f in ((-1, 1), (1, .9)):
    glass.line(RED, [(0, -.3, z*.074), (0, .4, z*.079), (0, .78, z*.077)], .034, .02, 6, (0, 0, z))
    for i, y in enumerate(np.linspace(.42, 1.08, 7)):
        w = .055 if i % 2 else .085
        glass.line(INK, [(.125, y, z*.07), (.125 - w, y, z*.08)], .012, .012, 4, (0, 0, z))

# The left one rests on her hip.
arm = c.part("arm_l", rot=MIRROR)
elbow, wrist = A([1.62, 3.12, .16]), A([1.2, 2.62, -.18])
end, d = sleeve(arm, elbow, wrist, .2, True)
F = unit(A([-.42, -.3, -.8]))
hand = open_hand(.84, .25, 1.0, 1.0).placed(wrist, pointing(F, (-.85, -.1, .45)))
bare = blend(.1, chain([end - d*.05, wrist], [.23, .19]), hand)
arm.add(SKIN, nets(bare, (.2, 1.6, -1.6), (1.75, 3.2, .4), .078), lambda p, h=hand: 1 - (1 - h.tone(p))*.8)

if __name__ == "__main__":
    bake(c)
    write(c)
