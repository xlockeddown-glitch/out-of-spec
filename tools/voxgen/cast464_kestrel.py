"""Kestrel, the travelling trader. Run python tools/voxgen/cast464_kestrel.py."""
from math import sqrt

from cast464_kit import *

PLUM, LILAC, SEAM = "#54223F", "#845890", "#7A3C5E"
FACE, GLOW, HALO, LID = "#0B080A", "#25D0AE", "#17695F", "#1FA595"
GLOVE, BOOT, SOLE, CLOTH = "#3D2D27", "#4A382F", "#372A25", "#2A1F20"
LEATHER, DARK, THREAD, BRASS = "#6C3A27", "#46271D", "#A9704A", "#C08F38"
WOOD, FRAME, GRAIN = "#A5672F", "#8F5426", "#6B3B1B"
WOOL, KNIT, FOLD = "#6C7546", "#525C35", "#414A2A"
GEM, YARN, BONE, JADE, TASSEL = "#7B47AE", "#A4566F", "#D9B98C", "#5E7F56", "#8A3F50"

SHOULDER = A([1.42, 4.12, .05])
c = Cast("kestrel", {"torso": (0, 2.7, 0), "head": (0, 4.75, .1), "eyes": (0, 4.75, .1), "eyes_shut": (0, 4.75, .1),
                     "arm_l": SHOULDER*[-1, 1, 1], "arm_r": SHOULDER, "leg_l": (-.72, 2.0, 0), "leg_r": (.72, 2.0, 0)})
c.rough.update({BRASS: .36, GEM: .18, GLOVE: .62, BOOT: .58, LEATHER: .6, WOOD: .58, FRAME: .55, FACE: .8, PLUM: .92, LILAC: .9, WOOL: .95})
c.metal.update({BRASS: .3})
c.glow.update({GLOW: .75, LID: .7})
a_ = np.linspace(0, 2*pi, 29)


def facets(points, faces):
    """Flat cut faces, for gems and the brooch."""
    p = A(points, float)
    pos, nor, idx = [], [], []
    mid = p.mean(0)
    for f in faces:
        q = p[list(f)]
        n = unit(np.cross(q[1] - q[0], q[2] - q[0]))
        n = n*np.sign(n @ (q.mean(0) - mid))
        idx += [[len(pos), len(pos) + k, len(pos) + k + 1] for k in range(1, len(f) - 1)]
        pos += list(q)
        nor += [n]*len(f)
    return A(pos), A(nor), idx


def plate(w, h, d, r, bevel, axis=Z, corner=4):
    """A rounded slab: half sizes w and h across, half depth d along `axis` (Z or Y)."""
    q = np.concatenate([np.linspace(k*pi/2, (k+1)*pi/2, corner) for k in range(4)])
    k = np.repeat(np.arange(4), corner)
    sx, sy = A([1, -1, -1, 1])[k], A([1, 1, -1, -1])[k]
    out = np.c_[np.cos(q), np.sin(q)]
    rows, nor = [], []
    for inset, z, tip in ((9, -d, -9), (bevel, -d, -9), (bevel*.3, -d + bevel*.3, -1), (0, -d + bevel, 0), (0, d - bevel, 0), (bevel*.3, d - bevel*.3, 1), (bevel, d, 9), (9, d, 9)):
        e = min(inset, r) if inset < 9 else r
        p = np.c_[sx*(w - r), sy*(h - r)]*(1 if inset < 9 else 0) + out*(r - e if inset < 9 else 0)
        rows.append(np.c_[p, 0*q + z])
        nor.append(unit(np.c_[out, 0*q + tip]))
    g, n = A(rows), A(nor)
    if axis is Y:
        g, n = g[..., [0, 2, 1]], n[..., [0, 2, 1]]
    return rings(g, n)


def shift(shape, by):
    return shape[0] + A(by), shape[1], shape[2]


def slerp_rings(center, start, field, ts, far=4.0):
    """Skins the back of a hood: from the ring of its opening round to a pole behind."""
    d0 = unit(start - center)
    ang = np.arccos((d0 @ Z).clip(-1, 1))[:, None]
    g = [start]
    for t in ts:
        d = (np.sin((1-t)*ang)*d0 + np.sin(t*ang)*Z)/np.sin(ang)
        g.append(shoot(field, center, unit(d), far))
    return A(g)


# --- Hood and the dark face in it ---
hood = loft([(4.25, 0, .1, .9, .85, .85, 2.1), (4.7, 0, .05, 1.6, 1.42, 1.15, 2.5), (5.2, 0, 0, 1.98, 1.72, 1.36, 2.7), (5.75, 0, 0, 2.05, 1.76, 1.44, 2.6),
             (6.5, 0, .02, 1.9, 1.68, 1.4, 2.4), (7.2, 0, .06, 1.6, 1.5, 1.24, 2.2), (7.85, 0, .12, 1.17, 1.14, .96, 2.1),
             (8.3, 0, .18, .72, .72, .66, 2), (8.58, 0, .24, .34, .34, .34, 2), (8.66, 0, .26, .08, .08, .08, 2)])
drape = []
for s in (-1, 1):
    drape += [([(s*1.75, 6.9, -.7), (s*1.95, 6.0, .1), (s*1.4, 5.1, 1.0)], .15, .075), ([(s*1.2, 7.7, -.4), (s*1.6, 6.9, .5), (s*1.2, 5.8, 1.3)], .16, .07),
              ([(s*2.0, 5.5, -.8), (s*1.95, 5.05, 0), (s*1.4, 4.75, .8)], .12, .08), ([(s*.5, 8.0, .8), (s*.7, 7.0, 1.3), (s*.45, 5.6, 1.45)], .16, .055)]
hood = folds(hood, *drape)
half = A([(0, 7.5), (.4, 7.42), (.85, 7.14), (1.35, 6.62), (1.7, 6.0), (1.8, 5.55), (1.62, 5.16), (1.1, 4.89), (.5, 4.72), (.17, 4.6), (0, 4.5)])
half = resample(np.c_[half, 0*half[:, 0]], 21)[:, :2]
outline = np.vstack([half, half[-2:0:-1]*[-1, 1]])
rim = in_front(hood, outline[:, 0], outline[:, 1])
middle = A([0, 6.0, .05])
head = c.part("head")
grid = slerp_rings(middle, rim, hood, np.r_[.05, np.linspace(.14, .92, 10), 1])
head.add(PLUM, rings(grid, slope_of(hood, grid)))
edge = close(rim)
n = unit(slope_of(hood, edge)*.7 + unit(edge - middle)*.3 - Z*.35)
wide = .235 + .02*np.cos(np.linspace(0, 6*pi, len(edge)))
wide[[0, -1]] = wide.mean()
head.loop(LILAC, edge + n*.0, wide, .215, 10, n)
# The lining falls back into shadow.
rows = [mid + (edge[:-1] - mid)*A([k, k, 0]) + A([0, 0, 1])*edge[:-1]*A([0, 0, 1]) + [0, 0, z] for mid in [A([0, 5.95, 0])]
        for k, z in ((.97, .05), (.9, .22), (.86, .6), (.8, 1.1))]
g = A(rows)
inward = unit(A([0, 5.95, -1.2]) - g)
shade = np.repeat(A([1, .86, .4, .1]), g.shape[1])
head.add(LILAC, rings(g, inward), shade)
face = blend(.25, ell((0, 5.98, -.12), (1.66, 1.56, 1.3)), ell((0, 5.6, -.3), (1.2, .8, 1.05)))
head.add(FACE, star(face, (0, 5.95, -.1), 11, 22))
# A seam runs over the top of the hood and down its back.
y = np.r_[7.7, 8.1, 8.5]
p = np.vstack([in_front(hood, 0*y, y), [[0, 8.7, .25]], shoot(hood, A([[0, k, .1] for k in (8.45, 8.0, 7.3, 6.5, 5.7, 5.0)]), Z, 3)])
p, n = hug(hood, resample(p, 34), .0)
head.stitches(SEAM, p, n, .15, .1, .024, .004)

eyes, shut = c.part("eyes"), c.part("eyes_shut")
for s in (-1, 1):
    x, y = s*.57, 6.08
    # Rings of their own, each a step darker: one flat fading oval loses its fade when the engine thins far meshes.
    a = np.arange(18) * 2 * pi / 18
    steps = ((.38, .9), (.5, .62), (.62, .4), (.74, .22), (.87, .09), (1, 0))
    for (r0, t0), (r1, t1) in zip(steps, steps[1:]):
        g = A([in_front(face, x + .4*r*np.cos(a), y + .56*r*np.sin(a)) for r in (r0, r1)])
        n = slope_of(face, g.reshape(-1, 3)).reshape(g.shape)
        eyes.add(HALO, rings(g + n*.012, n), np.repeat(A([t0, t1]), 18))
    eyes.decal(GLOW, face, x, y, .175, .315, .035, sides=24, dome=.05)
    eyes.decal("#B9FFF2", face, x - .045, y + .13, .05, .08, .088, sides=12)
    t = np.linspace(0, pi, 11)
    lid, n = hug(face, in_front(face, x + .22*np.cos(t), y + .03 - .1*np.sin(t)), .02)
    shut.line(LID, lid, .042*np.r_[.4, np.ones(9), .4], .03, 6, n)

# --- Cloak ---
cloak = loft([(.7, 0, .06, 2.2, 1.78, 1.82, 2.2), (1.1, 0, .06, 2.14, 1.72, 1.76, 2.2), (1.9, 0, .05, 1.88, 1.52, 1.56, 2.2), (2.8, 0, .04, 1.62, 1.33, 1.36, 2.3),
              (3.5, 0, .03, 1.5, 1.22, 1.22, 2.4), (4.05, 0, .03, 1.42, 1.08, 1.08, 2.4), (4.45, 0, .03, 1.12, .88, .9, 2.2), (4.9, 0, .03, .7, .6, .65, 2)])
pleats = []
for az, top, tall in ((.62, 3.0, .1), (1.15, 2.9, .11), (1.75, 3.0, .13), (2.3, 2.9, .13), (2.85, 3.0, .14), (-.62, 2.9, .1), (-1.15, 3.1, .11), (-1.75, 2.9, .13), (-2.3, 3.0, .13)):
    pts = [A([sin(az*k), 0, -cos(az*k)])*r + [0, y, 0] for y, r, k in ((top, 1.45, .96), (2.0, 1.75, 1), (.8, 2.05, 1.02))]
    pleats.append((pts, .2, tall))
pleats += [([(s*.25, 4.2, -1.05), (s*.6, 3.7, -1.2), (s*.95, 3.0, -1.25)], .1, .06) for s in (-1, 1)]
flat = cloak
cloak = folds(cloak, *pleats)


def low(az):
    """How far down the cloak hangs at an angle from the front: it is cut away over the legs."""
    k = abs((az + pi) % (2*pi) - pi)
    return np.interp(k, [0, .06, .15, .3, .5, .8, 1.3, 2, pi], [2.95, 2.45, 1.98, 1.6, 1.36, 1.2, 1.08, 1.02, 1.0])


body = c.part("torso")
az = np.r_[0, .06, .14, .26, .4, np.linspace(.57, pi, 17)]
az = np.r_[az, 2*pi - az[-2:0:-1]]
d = np.c_[np.sin(az), 0*az, -np.cos(az)]


def cape(field, ks, top):
    ys = top + (low(az)[None] - top)*A(ks)[:, None]
    return shoot(field, np.stack([0*ys, ys, 0*ys], -1), d[None], 3.2)


g = cape(cloak, np.linspace(0, 1, 11), 4.75)
body.add(PLUM, rings(g, slope_of(cloak, g)))
inner = inflate(cloak, -.13)
g = cape(inner, [0, .4, .75, 1], 3.2)
body.add(PLUM, rings(g, -slope_of(inner, g)), .42)
# The padded edge: down from the clasp, then away to each side and round the back.
fine = np.linspace(0, 1, 27)[1:]**1.35*pi
halves = []
for s in (-1, 1):
    ys = np.linspace(3.95, 3.05, 5)
    down = in_front(cloak, 0*ys + s*.03, ys)
    q = np.stack([0*fine, low(fine), 0*fine], -1)
    around = shoot(cloak, q, np.c_[s*np.sin(fine), 0*fine, -np.cos(fine)], 3.2)
    halves.append(resample(np.vstack([down, around]), 32, 2))
path = np.vstack([halves[0], halves[1][-2::-1]])
body.line(LILAC, path, .185, .16, 8, unit(slope_of(flat, path)))

# The hood's folds gather at the neck.
for k, (y, rx, rz, w, dip) in enumerate(((4.5, 1.22, 1.06, .27, .22), (4.24, 1.38, 1.12, .2, .3))):
    p = np.c_[rx*np.sin(a_), y - dip*np.exp(-((a_ + pi) % (2*pi) - pi)**2/.35) + .03*np.sin(3*a_ + k), .03 - rz*np.cos(a_)]
    p[-1] = p[0]
    body.loop(PLUM, p, w, w*.85, 7, np.c_[np.sin(a_), .5 + 0*a_, -np.cos(a_)])

# The clasp: a cut brass diamond in a frame.
pin = body.at((0, 4.2, -1.5), pitch(.1))
ring = [(0, 1), (1, 0), (0, -1), (-1, 0)]
def kite(w, h, z): return [(x*w, y*h, z) for x, y in ring]
p = kite(.4, .55, .12) + kite(.43, .59, -.02) + kite(.37, .51, -.13) + kite(.29, .4, -.13) + kite(.26, .36, -.07) + [(0, 0, -.27)]
for lo in range(4):
    for k in range(4):
        q = [lo*4 + k, lo*4 + (k+1) % 4, lo*4 + 4 + (k+1) % 4, lo*4 + 4 + k]
        v = A([p[i] for i in q])
        m = v.mean(0)
        n = unit(np.cross(v[1] - v[0], v[3] - v[0]))
        want = A([m[0], m[1], -.4 if lo < 2 else -9]) if lo < 3 else A([-m[0], -m[1], -.3])
        n = n*np.sign(n @ want)
        pin.add(BRASS, (v, np.tile(n, (4, 1)), [[0, 1, 2], [0, 2, 3]]), .8 if lo == 3 else 1)
for k in range(4):
    v = A([p[16 + k], p[16 + (k+1) % 4], p[20]])
    n = unit(np.cross(v[1] - v[0], v[2] - v[0]))
    pin.add(BRASS, (v, np.tile(n*np.sign(-n[2]), (3, 1)), [[0, 1, 2]]))

# Shoulder straps with buckles.
for s in (-1, 1):
    way = A([(.92, 4.75, .75), (.98, 4.8, .1), (1.02, 4.62, -.6), (1.06, 4.2, -1.0), (1.12, 3.6, -1.2), (1.3, 3.0, -1.15), (1.62, 2.72, -.5), (1.72, 2.75, .2), (1.55, 3.0, .95), (1.4, 3.2, 1.6)])*[s, 1, 1]
    p = resample(way, 30)
    on = p[:, 2] < .95
    q, n = hug(cloak, p[on], .06)
    q = np.vstack([q, p[~on][-3:]])
    n = np.vstack([n, np.repeat(n[-1:], 3, 0)])
    q[1:-1] = (q[:-2] + 2*q[1:-1] + q[2:])/4
    body.line(LEATHER, q, .235, .075, 8, n)
    side = unit(np.cross(np.gradient(q, axis=0), n))
    show = slice(4, 19)
    for e in (-1, 1):
        body.stitches(THREAD, (q + side*e*.165)[show], n[show], .1, .08, .016, .07)
    k = np.argmin(abs(q[:, 1] - 3.72) + (q[:, 2] > 0)*9)
    t = unit(q[k-1] - q[k+1])
    turn = np.column_stack([np.cross(t, n[k]), t, n[k]])
    body.buckle(BRASS, q[k] + n[k]*.1, .6, .54, .055, turn)
    body.block(DARK, q[k+2] + n[k+2]*.08, (.27, .07, .05), .4, np.column_stack([np.cross(t, n[k]), t, n[k]]), 5, 12)

# --- Legs ---
for name, s in (("leg_l", -1), ("leg_r", 1)):
    leg = c.part(name, rot=np.diag([s, 1, 1]))
    cloth = chain([(.73, .95, .16), (.7, 1.5, .1), (.7, 2.2, 0)], [.42, .42, .42])
    cloth = folds(cloth, ([(.4, 1.85, -.35), (.72, 1.77, -.45), (1.1, 1.9, -.3)], .07, .05))
    leg.add(CLOTH, upright(cloth, [1.1, 1.3, 1.45, 1.58, 1.75, 1.9, 2.1, 2.45], 16, .72, .08))
    foot = leg.at((.74, 0, .08), yaw(-.08))
    leather = boot(foot, BOOT, SOLE, 1.2, 1.0, .88, .5, lugs=False)
    a = np.linspace(0, 2*pi, 21)
    out = np.c_[np.sin(a), 0*a, -np.cos(a)]
    foot.loop(BOOT, A([0, 1.2, .1]) + out*.5, .13, .09, 7, out, 1.0)
    foot.loop(BOOT, A([0, .92, .1]) + out*.52, .05, .05, 6, out, .9)

# --- Arms ---
for name, s in (("arm_l", -1), ("arm_r", 1)):
    arm = c.part(name, rot=np.diag([s, 1, 1]))
    cuff = A([2.06, 3.02, -.16])
    d = unit(cuff - SHOULDER)
    side = unit(np.cross(d, Z))
    front = np.cross(side, d)
    cloth = chain([SHOULDER - d*.05, SHOULDER + d*.6, cuff + d*.3], [.47, .52, .66])
    cloth = folds(cloth, *[([SHOULDER + d*.25 + side*cos(q)*.45 + front*sin(q)*.45, SHOULDER + d*.8 + side*cos(q+.2)*.55 + front*sin(q+.2)*.55, cuff + d*.2 + side*cos(q+.25)*.62 + front*sin(q+.25)*.62], .12, .07)
                           for q in (.6, 1.9, 3.3, 4.6, 5.6)])
    axis = [SHOULDER - d*k for k in (.5, .45, .33, .16)] + [SHOULDER + (cuff - SHOULDER)*k for k in np.linspace(.05, 1, 8)]
    arm.add(PLUM, wrap(cloth, axis, 24, 2.0))
    roll = arm.at(cuff, np.column_stack([side, d, np.cross(side, d)]))
    a = np.linspace(0, 2*pi, 25)
    out = np.c_[np.cos(a), 0*a, np.sin(a)]
    roll.loop(LILAC, out*.6 + .025*np.sin(2*a + 1)[:, None]*Y, .19, .15, 9, out)
    roll.add(PLUM, skin(A([out[:-1]*r + y*Y for r, y in ((.55, .1), (.5, -.1), (.44, -.35), (.1, -.4))]), normals=np.repeat((-out[:-1])[None], 4, 0)), .35)
    wrist = cuff + d*.12
    hand = open_hand(1.32, .2, .95, 1.15).placed(wrist + [0, .04, 0], spin(.1) @ yaw(.95) @ pitch(.12))
    bare = blend(.14, chain([cuff - d*.4, wrist], [.36, .34]), hand)
    arm.add(GLOVE, nets(bare, (1.3, 1.5, -1.0), (2.9, cuff[1] + .22, .8), .086), lambda p, h=hand: 1 - (1 - h.tone(p))*.75)

# --- The pack ---
pack = c.part("torso__TraderPack")
MID = A([0, 5.08, 2.3])
W, H, D = 2.12, 2.06, .78


def board(pen, color, center, rot, w, h, nu=12, nv=3, thick=.06, seed=0, grain=.2):
    """A planed board facing the local -Z, its grain along Y."""
    b = pen.at(center, rot)
    u, v = np.linspace(-w, w, nu), np.linspace(-h, h, nv)
    g = A([[(x, y, 0) for x in u] for y in v])
    pos, nor, idx = slab(g[:, ::-1], thick)
    rng = np.random.default_rng(seed)
    k, f1, f2 = rng.uniform(0, 6, 3)
    tone = 1 - grain*(.5 + .5*np.sin(pos[:, 0]*17 + 1.3*np.sin(pos[:, 1]*1.1 + f1) + k)) * (.6 + .4*np.sin(pos[:, 0]*7 + f2))
    b.add(color, (pos, nor, idx), tone)
    return b


pack.add(FRAME, shift(plate(W, D, H, .2, .08, Y), MID))
pack.add(FRAME, shift(plate(W*.8, D*.7, .3, .15, .1, Y), MID + [0, -H - .1, 0]), .8)
for y in (H - .03, -H + .06):
    pack.add(WOOD, shift(plate(W + .09, D + .09, .13, .24, .08, Y), MID + [0, y, 0]))
# The front board beside the hood, then the planked back.
for s in (-1, 1):
    board(pack, WOOD, MID + [s*1.5, 0, -D - .01], np.eye(3), .5, H - .22, 8, 3, .08, 3 + s)
for k in range(4):
    board(pack, WOOD, MID + [(k - 1.5)*.98, 0, D + .01], yaw(pi), .465, H - .2, 9, 3, .08, 10 + k)
for y in (1.22, -1.3):
    band = [(-W - .05, y, -D*.95), (-W - .07, y, 0), (-W - .05, y, D*.9), (-W*.9, y, D + .07), (0, y, D + .09), (W*.9, y, D + .07), (W + .05, y, D*.9), (W + .07, y, 0), (W + .05, y, -D*.95)]
    if y > 0:
        band = band[2:-2]
    n = unit(A(band)*[1, 0, 1.6] - A([0, 0, 0]))
    p = MID + A(band)
    pack.line(LEATHER, p, .16, .05, 8, n)
    for x in (-1.5, 1.5) if y > 0 else (-1.5, -.5, .5, 1.5):
        pack.stud(BRASS, MID + [x, y, D + .14], Z, .06, .6, 6)
pack.buckle(BRASS, MID + [0, 1.22, D + .16], .5, .46, .05)

# A brass moon and star let into the back.
a = np.linspace(-2.2, 2.2, 15)
pack.line(BRASS, MID + np.c_[.42*np.sin(a + 2.0) - .12, .42*np.cos(a + 2.0) - .02, 0*a + D + .06], .13*np.cos(a/2.3).clip(.05), .05, 8, Z)
star5 = pack.at(MID + [.26, 0, D + .09])
for k in range(10):
    r0, r1 = (.22, .1) if k % 2 == 0 else (.1, .22)
    v = A([(r0*sin(k*pi/5), r0*cos(k*pi/5), 0), (r1*sin(k*pi/5 + pi/5), r1*cos(k*pi/5 + pi/5), 0), (0, 0, .08)])
    n = unit(np.cross(v[1] - v[0], v[2] - v[0]))
    star5.add(BRASS, (v, np.tile(n*np.sign(n[2]), (3, 1)), [[0, 1, 2]]))
# Three drawers in each side.
for s in (-1, 1):
    turn = yaw(pi/2 if s > 0 else -pi/2)
    turn = turn if (turn @ -Z)[0]*s > 0 else yaw(-s*pi/2)
    face_ = pack.at(MID + [s*(W + .01), 0, .06], turn)
    for k, y in enumerate((1.12, .0, -1.12)):
        d_ = face_.at((0, y, 0))
        d_.add(GRAIN, plate(.63, .52, .04, .1, .02, Z, 2), .8)
        d_.add(FRAME, shift(plate(.57, .46, .09, .1, .05), (0, 0, -.07)))
        board(d_.at((0, 0, 0), spin(pi/2)), WOOD, (0, 0, -.165), np.eye(3), .36, .47, 8, 3, .05, 30 + k + s, .24)
        knob = d_.at((0, 0, -.18), rotation_to((0, 0, -1)))
        knob.turned([(.13, 0), (.075, .04), (.075, .1), (.14, .14), (.15, .19), (.11, .25), (0, .27)], [BRASS]*6, 9)

# The bedroll, knitted and strapped on top.
ROLL, R0 = MID + A([0, H + .72, -.05]), .66
xs = A([-2.08, -2.06, -1.98, -1.55, -1.32, -1.1, -.4, .4, 1.1, 1.32, 1.55, 1.98, 2.06, 2.08])
rs = A([.5, .6, .66, .69, .6, .69, .7, .7, .69, .6, .69, .66, .6, .5])
q = np.arange(26)*2*pi/26
sag = lambda x, a: 1 + .02*np.sin(3*a + x*2)
g = A([[(x, -r*cos(a)*sag(x, a), r*sin(a)*sag(x, a)) for a in q] for x, r in zip(xs, rs)]) + ROLL
pack.add(WOOL, skin(g))
for i, x in enumerate(np.arange(-1.92, 1.93, .16)):
    if abs(abs(x) - 1.32) < .2:
        continue
    r = np.interp(x, xs, rs)
    for a in np.arange(-.25, 4.4, .245) + 0.0:
        lean = .075*(1 if i % 2 else -1)
        pts = A([(x - lean, r*sin(a - .12), r*cos(a - .12)), (x, r*sin(a), r*cos(a)), (x + lean, r*sin(a + .12), r*cos(a + .12))])
        pts[:, 1:] *= 1.0
        n = A([[0, sin(a), cos(a)]]*3)
        # a runs from the back, over the top, to the front.
        pack.dash(KNIT, ROLL + pts*[1, 1, 1] + n*.022, n, .045)
for s in (-1, 1):
    end = pack.at(ROLL + [s*2.06, 0, 0], np.diag([s, 1, 1]))
    end.add(FOLD, skin(A([[(x, r*sin(a), r*cos(a)) for a in q] for x, r in ((-.03, .6), (.0, .55), (.0, .05))])))
    t = np.linspace(0, 1, 36)
    a = t*2.7*2*pi + .8
    r = .07 + .5*t
    end.line(WOOL, np.c_[.05 - .03*t, r*np.sin(a), r*np.cos(a)], .083, .1, 6, X, tone=1.05)
    x = s*1.32
    a = np.linspace(0, 2*pi, 25)
    out = np.c_[0*a, np.cos(a), -np.sin(a)]
    pack.loop(LEATHER, ROLL + [x, 0, 0] + out*.68, .17, .055, 6, out)
    for e in (-1, 1):
        pack.stitches(THREAD, (ROLL + [x + e*.12, 0, 0] + out*.68)[1:12], out[1:12], .13, .11, .015, .052)
    k = 4
    o = unit(A([0, .55, -1]))
    t = np.cross(X, o)
    pack.buckle(BRASS, ROLL + [x, 0, 0] + o*.79, .5, .46, .05, np.column_stack([X, np.cross(o, X), o]))
    # Straps down over the lid.
    pack.line(LEATHER, [ROLL + [x, -.3, -.66], ROLL + [x, -.62, -.8], MID + [x, H - .1, -D - .12], MID + [x, H - .45, -D - .08]], .15, .05, 7, -Z)


# --- Charms on cords ---
def bead(pen, color, y, r, high=.9):
    pen.oval(color, (0, y, 0), (r, r*high, r), lat=5, lon=8)


for s in (-1, 1):
    top = MID + A([s*(W - .1), H + .1, -D + .1])
    hang = top + A([s*.42, -.55, -.12])
    pack.line(DARK, [top, top + [s*.2, .1, -.03], top + [s*.38, -.08, -.08], hang + [0, .1, 0], hang + [0, -.08, 0]], .055, .055, 5)
    t = np.linspace(0, 1, 12)
    for ph in (0, pi):
        pack.line(LEATHER, np.c_[hang[0] + .05*np.cos(t*9 + ph), hang[1] - .1 - .6*t, hang[2] + .05*np.sin(t*9 + ph)], .05, .05, 5)
    a = np.linspace(0, 2*pi, 13)
    pack.loop(BRASS, hang + np.c_[.12*np.cos(a), -.02 + .12*np.sin(a), 0*a], .03, .03, 6)
    p = pack.at(hang + [0, -.7, 0], yaw(s*.35))
    p.line(DARK, [(0, 0, 0), (0, -1.0, 0), (0, -1.95, 0)], .025, .025, 5)
    if s > 0:
        bead(p, JADE, -.1, .13)
        p.turned([(.05, -.2), (.1, -.24), (.13, -.32), (.2, -.42), (.24, -.55), (.2, -.6), (0, -.6)], [BRASS]*6, 14)
        bead(p, BONE, -.66, .17, .6)
        hexa = [(cos(k*pi/3), sin(k*pi/3)) for k in range(6)]
        pts = [(x*.2, -.76, z*.2) for x, z in hexa] + [(x*.27, -.95, z*.27) for x, z in hexa] + [(x*.23, -1.2, z*.23) for x, z in hexa] + [(0, -1.45, 0)]
        p.add(GEM, facets(pts, [[r*6 + k, r*6 + (k+1) % 6, r*6 + 6 + (k+1) % 6, r*6 + 6 + k] for r in (0, 1) for k in range(6)] + [[12 + k, 12 + (k+1) % 6, 18] for k in range(6)]),
              lambda q: 1.0 - .25*((q[:, 1] > -.8) | (q[:, 1] < -1.4)))
        bead(p, TASSEL, -1.56, .11)
        for k in range(8):
            a = k*pi/4
            p.line(TASSEL, [(.05*cos(a), -1.62, .05*sin(a)), (.12*cos(a), -1.85, .12*sin(a)), (.14*cos(a), -2.2, .14*sin(a))], [.05, .055, .045], .05, 5, tone=.85 if k % 2 else 1)
        p.oval(TASSEL, (0, -1.9, 0), (.12, .28, .12), lat=5, lon=8, tone=.7)
        a = np.linspace(0, 2*pi, 11)
        p.loop(BONE, np.c_[.1*np.cos(a), 0*a - 1.68, .1*np.sin(a)], .03, .03, 5)
    else:
        bead(p, BONE, -.08, .12)
        a = np.linspace(-2.25, 2.25, 19)
        p.line(BRASS, np.c_[.27*np.cos(a + 2.75) + .02, .27*np.sin(a + 2.75) - .5, 0*a], .125*np.cos(a/2.4).clip(.1), .1*np.cos(a/2.4).clip(.12), 8)
        bead(p, JADE, -.98, .14)
        bead(p, BONE, -1.17, .09)
        ball = A([0, -1.53, 0])
        p.oval(YARN, ball, .32, lat=6, lon=12, tone=.8)
        for axis in ((1, .4, .2), (-.3, 1, .5), (.3, -.4, 1), (1, -1, -.6)):
            m = unit(A(axis, float))
            u = unit(np.cross(m, [.3, .2, .9]))
            v = np.cross(m, u)
            for off in (-.08, .08):
                a = np.linspace(0, 2*pi, 13)
                rr = sqrt(.325**2 - off**2)
                w = unit(np.outer(np.cos(a), u) + np.outer(np.sin(a), v))
                p.loop(YARN, ball + w*rr + m*off, .035, .025, 4, w)

if __name__ == "__main__":
    bake(c)
    write(c)
