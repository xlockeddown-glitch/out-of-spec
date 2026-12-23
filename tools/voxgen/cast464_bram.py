"""Bram, the workshop's engineer. Run python tools/voxgen/cast464_bram.py."""
from cast464_kit import *

NAVY, THREAD, PATCH, CREAM = "#2B3154", "#CB904E", "#554740", "#E6D2B2"
SKIN, LIP, INK, WHITE = "#EAA377", "#7A3A2B", "#231512", "#FFFFFF"
HAIR, BROW, STUBBLE = "#5F3623", "#46281C", "#80523C"
BOOT, SOLE = "#523B30", "#372A25"
BELT, HIDE, BRASS, DARK = "#5A3522", "#75442C", "#C08F38", "#3E261C"
LENS, SHINE = "#74ABC0", "#DDF1F6"
STEEL, RED, YELLOW = "#92989B", "#BA3127", "#E2A32B"

SHOULDER = A([1.24, 4.42, 0])
c = Cast("bram", {"torso": (0, 2.85, 0), "head": (0, 5.0, .05), "eyes": (0, 5.0, .05), "eyes_shut": (0, 5.0, .05),
                  "arm_l": SHOULDER*[-1, 1, 1], "arm_r": SHOULDER, "leg_l": (-.8, 2.4, 0), "leg_r": (.8, 2.4, 0)})
c.rough.update({BRASS: .38, LENS: .12, STEEL: .4, RED: .4, INK: .2, SKIN: .68, HAIR: .6, YELLOW: .45, BOOT: .6, BELT: .6, HIDE: .62})
c.metal.update({BRASS: .25, STEEL: .3})


# --- Head ---
nose = ell((0, 6.02, -1.27), (.33, .255, .3))
skull = blend(.45, ell((0, 6.7, .08), (1.2, 1.2, 1.16)), ell((0, 5.72, -.06), (1.25, .8, 1.08)))
skull = blend(.3, skull, ell((0, 5.42, -.62), (.66, .4, .5)), ell((.68, 5.82, -.68), (.46, .4, .4)), ell((-.68, 5.82, -.68), (.46, .4, .4)))
# A heavy brow over the eyes.
skull = blend(.2, skull, chain([(-.66, 6.68, -.96), (0, 6.62, -1.02), (.66, 6.68, -.96)], .15))
face = skull


def soft(p, x, y, w, h):
    return np.exp(-((abs(p[:, 0]) - x)/w)**2 - ((p[:, 1] - y)/h)**2) * (p[:, 2] < 0)


def complexion(p):
    front = p[:, 2] < .1
    rosy = (.75*soft(p, .82, 5.86, .3, .24) + .55*np.exp(-((p - A([0, 6.0, -1.45]))**2).sum(-1)/.12))[:, None]
    beard = 1/(1 + np.exp((p[:, 1] - 5.78 + .1*np.cos(p[:, 0]*3))/.055))
    beard = np.maximum(beard, .9*np.exp(-((p[:, 1] - 5.79)/.09)**2 - (p[:, 0]/.5)**8))
    beard = (beard * front * np.exp(-((p[:, 1] - 5.62)/.075)**2 * 0) * .55)[:, None]
    return (1 - rosy*A([0, .42, .45])) * (1 - beard*A([.3, .3, .26]))


head = c.part("head")
head.add(SKIN, star(face, (0, 6.1, -.1), 21, 34, front=-.42), complexion)
head.add(SKIN, star(nose, (0, 6.02, -1.27), 9, 16), complexion)
for s in (-1, 1):
    ear(head, SKIN, s, (s*1.34, 5.95, .12), 1.1)
    brow = resample(in_front(skull, s*A([.17, .3, .55, .8, .9]), A([6.62, 6.69, 6.75, 6.7, 6.6])) + [0, 0, -.03], 9)
    head.lock(BROW, brow, .155, .62, -Z, 10, .13, ((0, .1, .4, .8, 1), (.62, 1, 1.05, .8, .3)), .95, 2, 12)

eyes, shut = c.part("eyes"), c.part("eyes_shut")
for s in (-1, 1):
    eyes.decal(INK, face, s*.45, 6.3, .135, .2, .03, sides=20, dome=.045)
    eyes.decal(WHITE, lambda p: face(p) - .05, s*.45 - .035, 6.385, .05, .062, .018, sides=12, dome=.012)
    t = np.linspace(0, pi, 11)
    lid, n = hug(face, in_front(face, s*.45 + .19*np.cos(t), 6.33 - .11*np.sin(t)), .012)
    shut.line(INK, lid, .036*np.r_[.5, np.ones(9), .5], .025, 6, n)

# A closed, one-sided smile with a dimple at each end.
t = np.linspace(-1, 1, 17)
mouth, n = hug(face, in_front(face, .5*t, 5.61 + .15*t**2 + .03*t), .004)
head.line(LIP, mouth, .034*(1.05 - .75*t**4), .024, 6, n)
for s in (-1, 1):
    y = 5.61 + .15 + .03*s
    dimple, n = hug(face, in_front(face, s*A([.485, .52, .53]), y + A([.045, .01, -.035])), .004)
    head.line(LIP, dimple, [.01, .018, .01], .012, 5, n)
rng = np.random.default_rng(7)
spots = []
while len(spots) < 66:
    x, y = rng.uniform(-1.05, 1.05), rng.uniform(5.08, 5.9)
    line = 5.61 + .15*min(1, abs(x)/.5)**2
    if (y > 5.72 and abs(x) > .72 + (5.9-y)) or (abs(y - line) < .07 and abs(x) < .62) or (y > line and abs(x) > .5 and y > 5.75):
        continue
    if np.ptp(hug(face, in_front(face, [x*.98, x, x*1.02], [y + .035, y, y - .035]))[0][:, 2]) > .12 or in_front(face, x, y)[2] < -2:
        continue
    if all((x-a)**2 + (y-b)**2 > .013 for a, b in spots):
        spots.append((x, y))
for x, y in spots:
    p, n = hug(face, in_front(face, [x - .1*x*.12, x, x + .1*x*.12], [y + .035, y, y - .035]), .001)
    head.dash(STUBBLE, p + n*.004, n, .014)

# Hair: a full cap first, then tousled locks that lift at the tips.
crown = A([0, 6.8, .16])
size = A([1.3, 1.2, 1.2])
head.add(HAIR, star(ell(crown, size), crown, 10, 20), .62)


def tuft(az, el, long, lift, width, swing=0.0, flat=.55, root=.0):
    """A lock rooted at an angle round the head (0 is the front) and a height above its middle."""
    n = A([sin(az)*cos(el), sin(el), -cos(az)*cos(el)])
    down = A([sin(az)*sin(el), -cos(el), -cos(az)*sin(el)])
    side = np.cross(n, down)
    r = crown + size*n
    pts = [r - n*.12 - down*.16, r + n*(.13 + root) + down*long*.22, r + n*(.2 + root) + down*long*.58 + side*swing*.3,
           r + n*(.2 + root + lift*.38) + down*long*.86 + side*swing*.85, r + n*(.2 + root + lift) + down*long*1.02 + side*swing*1.35]
    head.lock(HAIR, pts, width, flat, lambda p: unit((p - crown)/size**2), 8, sides=8)


D = pi/180
for az, el, long, lift, w, sw in [
        # nape
        (118, -8, .85, .2, .27, .12), (142, -14, .9, .22, .28, -.1), (165, -16, .95, .2, .29, .12), (188, -16, .95, .24, .29, -.14),
        (212, -14, .9, .2, .28, .1), (238, -9, .85, .22, .27, -.12),
        # around the ears
        (96, 13, .72, .34, .27, .2), (128, 14, .85, .32, .3, -.18), (158, 13, .9, .3, .31, .2), (192, 13, .9, .32, .31, -.2),
        (226, 14, .88, .3, .3, .16), (262, 12, .74, .36, .27, -.2),
        # the temples, under and over the strap
        (62, 22, .6, .3, .24, .16), (-62, 22, .6, .3, .24, -.16), (60, 50, .62, .36, .27, .2), (-60, 50, .62, .36, .27, -.2),
        # the back of the crown
        (112, 66, .95, .36, .32, .2), (150, 66, .95, .4, .34, -.2), (188, 66, .95, .38, .34, .2), (226, 66, .95, .4, .33, -.18),
        # above the strap
        (78, 42, .72, .42, .29, .22), (108, 40, .8, .4, .31, -.22), (142, 40, .85, .36, .33, .2), (178, 40, .9, .36, .34, -.18),
        (214, 40, .85, .38, .33, .2), (250, 40, .8, .42, .31, -.22), (281, 43, .7, .4, .29, -.18)]:
    tuft(az*D, el*D, long, lift, w, sw)
# The crown: thick swoops that rise and fall over to one side.
for a, b, c1, d, w in [
        ((.1, 7.75, -.72), (.02, 8.12, -1.02), (.42, 8.3, -.9), (.72, 8.12, -.72), .27),
        ((-.25, 7.75, -.7), (-.38, 8.16, -.95), (-.05, 8.36, -.88), (.2, 8.28, -.66), .28),
        ((-.55, 7.7, -.55), (-.85, 8.02, -.75), (-.72, 8.27, -.62), (-.5, 8.36, -.46), .25),
        ((.55, 7.72, -.5), (.72, 8.05, -.62), (1.0, 8.05, -.45), (1.22, 7.92, -.25), .27),
        ((.2, 7.85, -.25), (.3, 8.22, -.35), (.62, 8.3, -.2), (.86, 8.2, .02), .29),
        ((-.35, 7.85, -.2), (-.55, 8.2, -.25), (-.85, 8.28, -.05), (-1.12, 8.14, .12), .29),
        ((-.1, 7.85, .1), (-.08, 8.2, .2), (-.3, 8.28, .5), (-.42, 8.12, .82), .31),
        ((.4, 7.8, .2), (.6, 8.1, .35), (.62, 8.1, .72), (.8, 7.92, 1.0), .3),
        ((-.75, 7.6, .2), (-1.05, 7.82, .32), (-1.12, 7.82, .7), (-1.3, 7.66, .9), .28)]:
    head.lock(HAIR, [a, b, c1, d], w, .62, lambda p: unit(p - A([0, 6.9, .1])), 8, sides=8)
# Under the goggles: a short fringe, and a sideburn before each ear.
for pts, w in (([(.16, 7.42, -.98), (.2, 7.3, -1.2), (.12, 7.08, -1.27), (-.06, 6.96, -1.24)], .17),
               ([(-.1, 7.42, -.98), (-.16, 7.32, -1.22), (-.2, 7.15, -1.27), (-.36, 7.06, -1.22)], .15),
               ([(.42, 7.35, -.95), (.62, 7.22, -1.12), (.76, 7.05, -1.12), (.98, 6.98, -1.0)], .17),
               ([(-.42, 7.35, -.95), (-.66, 7.22, -1.1), (-.84, 7.04, -1.08), (-1.04, 7.0, -.94)], .17)):
    head.lock(HAIR, pts, w, .55, -Z, 9)
for s in (-1, 1):
    side = lambda p: A([s, 0, -.45])
    head.lock(HAIR, [(s*1.08, 7.1, -.62), (s*1.24, 6.75, -.66), (s*1.27, 6.35, -.5), (s*1.2, 5.92, -.52)], .23, .5, unit(A([s, 0, -.45])), 10)
    head.lock(HAIR, [(s*1.12, 7.15, -.4), (s*1.36, 6.85, -.42), (s*1.42, 6.5, -.3), (s*1.56, 6.3, -.42)], .22, .55, unit(A([s, 0, -.3])), 10)

# Goggles pushed up, their strap over the hair.
a = np.linspace(0, 2*pi, 33)
band = np.c_[1.47*np.sin(a), 7.2 + .2*np.cos(a), .16 - 1.4*np.cos(a)]
out = unit(np.c_[np.sin(a), .22 + 0*a, -np.cos(a)])
head.loop(DARK, band, .17, .06, 6, out)
for s in (-1, 1):
    k = np.argmin(abs(a - (pi/2 - .42 if s > 0 else 3*pi/2 + .42)))
    t = unit(band[k+1] - band[k-1])
    head.buckle(BRASS, band[k] + out[k]*.07, .3, .46, .05, np.column_stack([t, np.cross(out[k], t), out[k]]))
    lens = head.at((s*.62, 7.47, -1.26), .84*rotation_to(unit(A([s*.22, .46, -1]))))
    lens.turned([(.38, -.2), (.5, -.16), (.545, -.05), (.545, .06), (.575, .1), (.575, .18), (.53, .23), (.46, .235), (.425, .2), (.41, .13), (.3, .18), (.16, .21), (0, .22)],
                [DARK]*2 + [BRASS]*7 + [LENS]*3, 18)
    for q in range(4):
        lens.stud(BRASS, (.56*cos(q*pi/2 + .8), -.01, .56*sin(q*pi/2 + .8)), (cos(q*pi/2 + .8), 0, sin(q*pi/2 + .8)), .045, .7, 6)
    for r, w0, w1, wide in ((.27, 1.9, 2.9, .035), (.15, 2.1, 2.7, .025)):
        lens.line(SHINE, [(r*cos(q), .215 - r*r*.35, r*sin(q)) for q in np.linspace(w0, w1, 7)], wide*A([.4, .9, 1, 1, 1, .9, .4]), .012, 5, Y)
bridge = [(-.24, 7.42, -1.27), (0, 7.45, -1.3), (.24, 7.42, -1.27)]
head.line(DARK, bridge, .13, .06, 8, unit(A([0, .3, -1])))

# --- Body ---
chest = loft([(2.6, 0, 0, 1.24, .92, .88, 2.5), (2.95, 0, 0, 1.27, .98, .9, 2.5), (3.4, 0, 0, 1.33, 1.08, .95, 2.5),
              (3.95, 0, 0, 1.34, 1.04, .96, 2.5), (4.45, 0, .02, 1.22, .88, .88, 2.4), (4.85, 0, .05, .95, .68, .72, 2.2),
              (5.15, 0, .08, .55, .5, .55, 2)])
chest = folds(chest, ([(-1.2, 3.2, -.55), (-.7, 3.14, -.95), (-.3, 3.22, -1.05)], .07, .04), ([(1.2, 3.24, -.55), (.75, 3.12, -.95), (.35, 3.16, -1.05)], .07, .045),
              ([(-1.15, 4.1, -.7), (-.95, 3.7, -.9), (-1.05, 3.4, -.8)], .08, -.035), ([(1.15, 4.1, -.7), (.95, 3.7, -.9), (1.05, 3.4, -.8)], .08, -.035),
              ([(-1.1, 3.3, .6), (0, 3.18, .95), (1.1, 3.3, .6)], .09, .05), ([(-.9, 3.6, .8), (0, 3.45, 1.0), (.9, 3.62, .8)], .08, .035))
body = c.part("torso")
body.add(NAVY, upright(chest, np.r_[2.75, 2.95, np.linspace(3.1, 4.9, 12), 5.05], 30))
hips = blend(.3, ell((0, 2.62, 0), (1.27, .7, .92)), ell((.55, 2.3, 0), (.7, .45, .8)), ell((-.55, 2.3, 0), (.7, .45, .8)))
body.add(NAVY, star(hips, (0, 2.5, 0), 9, 20))
body.line(THREAD, hug(hips, in_front(hips, 0*A([1, 1, 1, 1]), [2.75, 2.55, 2.35, 2.15]), .004)[0], .014, .01, 4)
# Neck and undershirt.
body.add(SKIN, upright(blend(.1, chain([(0, 4.6, .05), (0, 5.55, .05)], .66)), np.linspace(4.75, 5.5, 5), 18), A([.94, .82, .8]))
shirt = ell((0, 4.72, -.18), (.62, .44, .56))
body.add(CREAM, star(shirt, (0, 4.72, -.18), 8, 16))
a = np.linspace(-1.9, 1.9, 15)
body.line(CREAM, np.c_[.6*np.sin(a), 4.98 + .06*np.cos(a)*-1, .0 - .66*np.cos(a)], .05, .04, 6, np.c_[np.sin(a), 0*a, -np.cos(a)])


def collar(sign):
    """Half of the folded collar, from the middle of the back to its point in front."""
    rows = []
    for t in np.linspace(0, 1, 10):
        az = pi - t*(pi - .36)
        dirn = A([sign*sin(az), 0, -cos(az)])
        front = max(0, (t - .55)/.45)
        inner = dirn*A([.72, 0, .74]) + A([0, 5.22 - .3*front**1.5, .04 - .05*front])
        tip = dirn*A([1.05 + .02*front, 0, 1.0 + .1*front]) + A([sign*.3*front**2, 4.92 - .37*front**1.3, .04])
        roll = dirn*A([.86, 0, .86]) + A([sign*.08*front, 5.27 - .27*front**1.5, .04 - .06*front])
        w = np.linspace(0, 1, 6)[:, None]
        rows.append((1-w)**2*inner + 2*w*(1-w)*(roll*1.0 + A([0, .1, 0])) + w**2*tip)
    g = A(rows)
    return g if sign > 0 else g[:, ::-1]


# The undershirt in the open neck.
panel = [hug(chest, in_front(chest, A([-1, -.5, 0, .5, 1])*w, np.full(5, y)), .02)[0] for y, w in ((4.9, .46), (4.7, .4), (4.45, .26), (4.2, .06))]
body.add(CREAM, slab(A(panel), .03))
for s in (-1, 1):
    g = collar(s)
    body.add(NAVY, slab(g, .09))
    edge = g[:, 4] if s > 0 else g[:, 1]
    n = unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))[:, 4 if s > 0 else 1]
    n = n*np.sign((n*(edge - [0, 4.4, 0])).sum(-1))[:, None]
    body.stitches(THREAD, edge, n, lift=.05)
    # The open front below it, turned back like a lapel.
    lapel = []
    for t in np.linspace(0, 1, 6):
        base = A([s*(.36*(1 - t) + .07), 4.82 - .62*t, 0])
        p, _ = hug(chest, in_front(chest, base[0] + s*A([0, .1, .2, .3])*(1 - .55*t), np.full(4, base[1])), .05)
        lapel.append(p if s > 0 else p[::-1])
    body.add(NAVY, slab(A(lapel), .07))

# Placket, seams and pockets.
ys = np.linspace(4.12, 3.12, 14)
for x in (-.17, .17):
    p, n = hug(chest, in_front(chest, 0*ys + x, ys), .035)
    body.stitches(THREAD, p, n)
edge, n = hug(chest, in_front(chest, 0*ys - .23, ys), .012)
body.line(NAVY, edge, .035, .025, 6, n, tone=.8)
body.patch(NAVY, chest, in_front(chest, 0, 3.62), .235, .58, .035, .25, sides=20)
for s in (-1, 1):
    pocket = body.patch(NAVY, chest, in_front(chest, s*.7, 3.68), .33, .36, .1, .3)
    body.stitches(THREAD, *pocket(.07))
    # The yoke's seam over each shoulder.
    p, n = hug(chest, [(s*1.12, 4.55, -.5), (s*1.08, 4.3, -.75), (s*1.1, 3.95, -.8)], .004)
    body.stitches(THREAD, resample(p, 12), np.repeat(n, 4, 0)[:12])
upper = inflate(chest, .08)
flap = body.patch(NAVY, upper, in_front(upper, .7, 3.94), .36, .15, .05, .4, bend=lambda u, v: (u, v - .06*(1 - abs(u)/.36)*(v < 0)))
body.stitches(THREAD, *flap(.05))
spot, n = hug(upper, in_front(upper, .7, 3.86).reshape(1, 3), .06)
body.stud(BRASS, spot[0], n[0], .065)
for x, color, r, top in ((-.56, YELLOW, .095, 4.28), (-.82, RED, .07, 4.2)):
    p = in_front(chest, x, 3.95) + [0, 0, .0]
    body.add(color, sweep([p + [0, -.15, .12], p + [0, .1, -.02], [p[0] - .01, top - .06, p[2] + .02], [p[0] - .01, top, p[2] + .03]], [r, r, r, r*.55], sides=10))
top, n = hug(chest, in_front(chest, np.linspace(-.95, -.45, 6), np.full(6, 4.0)), .1)
body.line(NAVY, top, .035, .03, 6, n)

# Belt, buckle, loops and two pouches.
a = np.linspace(0, 2*pi, 33)
ring = shoot(chest, A([0, 2.87, 0]), np.c_[np.sin(a), 0*a, -np.cos(a)], 3)
out = np.c_[np.sin(a), 0*a, -np.cos(a)]
ring = ring + out*.03
ring[-1] = ring[0]
body.loop(BELT, ring, .2, .075, 6, out)
for x in (-.62, .62, -.42, .42):
    p = in_front(chest, x, 2.87)
    body.stud(DARK, p + [0, 0, -.1], (x*.3, 0, -1), .035, .4, 8)
body.buckle(BRASS, (0, 2.87, -1.13), .62, .56, .06, yaw(pi))
for s, az, tilt in ((1, 1.0, .14), (-1, 1.02, -.05)):
    d = A([s*sin(az), 0, -cos(az)])
    p = shoot(chest, A([0, 2.87, 0]), d, 3)
    turn = yaw(-s*az*.92)
    pouch = body.at(p + d*.16 + A([0, -.55, 0]), turn @ spin(tilt))
    pouch.block(HIDE, (0, -.05, 0), (.34, .38, .19), .38, lat=6, lon=16)
    pouch.block(HIDE, (0, .16, -.05), (.365, .22, .19), .42, lat=6, lon=16, tone=.93)
    t = np.linspace(0, pi, 12)
    pouch.stitches(THREAD, np.c_[.29*np.cos(t), .12 - .1*np.sin(t), -.225 - .012*np.sin(t)], -Z, .09, .06, .018)
    pouch.stitches(THREAD, [(-.25, -.34, -.17), (0, -.36, -.185), (.25, -.34, -.17)], -Z, .09, .06, .018)
    pouch.stud(BRASS, (0, .06, -.245), -Z, .055)
    pouch.line(BELT, [(0, .28, .02), (0, .52, .03), (0, .78, .03)], .12, .05, 8, -Z)
    pouch.stitches(THREAD, [(.08, .38, -.035), (.08, .56, -.03), (.08, .76, -.03)], -Z, .08, .06, .015)

# --- Legs ---
for name, s in (("leg_l", -1), ("leg_r", 1)):
    leg = c.part(name, rot=np.diag([s, 1, 1]))
    x = .8
    cloth = loft([(.6, .84, 0, .54, .58, .58, 2.2), (.95, .83, 0, .6, .64, .62, 2.3), (1.2, .82, 0, .64, .68, .66, 2.3), (1.55, .8, 0, .62, .7, .66, 2.3),
                  (2.0, .76, 0, .62, .68, .68, 2.3), (2.45, .7, 0, .55, .62, .62, 2.2), (2.75, .66, 0, .3, .35, .35, 2)])
    cloth = folds(cloth, ([(.3, 1.28, -.5), (.8, 1.17, -.66), (1.35, 1.3, -.4)], .08, .1), ([(1.4, 1.2, -.3), (1.45, 1.12, .2), (1.1, 1.2, .6)], .08, .09),
                  ([(.3, 2.12, -.55), (.7, 1.98, -.66), (1.2, 2.06, -.55)], .09, .08), ([(.3, 1.5, .55), (.8, 1.4, .68), (1.3, 1.52, .5)], .08, .09),
                  ([(.3, 1.75, .55), (.8, 1.66, .68), (1.3, 1.78, .5)], .07, .08))
    leg.add(NAVY, upright(cloth, np.r_[np.linspace(.8, 2.6, 13), 2.7], 24, x=([.6, 2.75], [.84, .66])))
    # A deep rolled cuff.
    a = np.linspace(0, 2*pi, 21)
    out = np.c_[np.sin(a), 0*a, -np.cos(a)]
    hem = A([.835, .93, 0]) + out*A([.62, 0, .66])
    hem[:, 1] += .015*np.sin(3*a)
    leg.loop(NAVY, hem, .17, .1, 6, out, tone=lambda p: 1.0 - .12*(p[:, 1] < .86))
    leg.stitches(THREAD, hem + [0, .11, 0], out, lift=.09, radius=.016, dash=.1)
    knee = leg.patch(PATCH, cloth, in_front(cloth, .84, 1.62), .37, .37, .05, .48)
    leg.stitches(THREAD, *knee(.07))
    ys = np.linspace(2.35, 1.12, 14)
    seam, n = hug(cloth, np.c_[1.4 + 0*ys, ys, 0*ys - .1], .004)
    leg.stitches(THREAD, seam, n, radius=.016)
    foot = leg.at((.84, 0, .1), yaw(-.1))
    leather = boot(foot, BOOT, SOLE, 1.0, 1.02, .92, .47)
    t = np.linspace(-1, 1, 15)
    cap, n = hug(leather, np.c_[.56*t, .62 - .28*t**2, -.62 + .3*t**2], .004)
    foot.stitches(THREAD, cap, n, .09, .06, .018)
    tongue, n = hug(leather, np.c_[.3*np.sin(t*2.4), .82 + .13*np.cos(t*2.4), -.42 + .1*np.cos(t*2.4)], .004)
    foot.stitches(THREAD, tongue, n, .08, .055, .016)


# --- Arms ---
def sleeve(pen, elbow):
    d = unit(elbow - SHOULDER)
    cloth = blend(.2, chain([SHOULDER, SHOULDER + d*.5, elbow], [.56, .57, .56]))
    side = unit(np.cross(d, Z))
    cloth = folds(cloth, ([SHOULDER + d*.35 + side*.5 - Z*.2, SHOULDER + d*.5 - Z*.6, SHOULDER + d*.3 - side*.5 - Z*.2], .07, .08),
                  ([SHOULDER + d*.65 + side*.5 - Z*.3, SHOULDER + d*.55 - Z*.6, SHOULDER + d*.7 - side*.5 - Z*.2], .06, .07),
                  ([SHOULDER + d*.6 + side*.5 + Z*.2, SHOULDER + d*.45 + Z*.6, SHOULDER + d*.6 - side*.5 + Z*.2], .07, .04))
    top = [SHOULDER - d*k for k in (.55, .5, .38, .2)]
    axis = top + [SHOULDER + (elbow - SHOULDER)*k for k in np.linspace(.05, 1, 8)]
    pen.add(NAVY, wrap(cloth, axis, 22, 2.0))
    # The armhole's seam, then the sleeve rolled twice.
    turn = np.column_stack([side, d, np.cross(side, d)])
    a = np.linspace(0, 2*pi, 21)
    ring = np.c_[np.cos(a), 0*a, np.sin(a)]
    roll = pen.at(elbow, turn)
    roll.loop(NAVY, ring*.58 + [0, -.02, 0] + .015*np.sin(2*a)[:, None]*Y, .2, .1, 7, ring, tone=.95)
    roll.loop(NAVY, ring*.63 + [0, -.13, 0] + .02*np.cos(3*a)[:, None]*Y, .1, .075, 7, ring)
    inside = [(.6, .1), (.5, .16), (.4, .12), (.2, .0)]
    roll.add(NAVY, skin(A([ring[:-1]*r + y*Y for r, y in inside])), .5)


def hairy(pen, field, points):
    for p in points:
        q, n = hug(field, A(p) + A([[0, .05, 0], [.005, 0, 0], [.02, -.05, .02]]), .003)
        pen.dash(HAIR, q + n*.004, n, .012)


arm = c.part("arm_l", rot=MIRROR)
elbow = A([1.74, 3.72, -.02])
sleeve(arm, elbow)
wrist = A([1.98, 2.82, -.12])
inner = elbow + (SHOULDER - elbow)*.3
flesh = chain([inner, elbow, elbow*.5 + wrist*.5 + [.04, 0, 0], wrist], [.4, .44, .46, .35])
hand = open_hand(1.26, .3, 1.0, 1.15).placed(wrist + [0, .12, 0], spin(.04) @ yaw(.95) @ pitch(.06))
bare = blend(.16, flesh, hand)
limb(arm, SKIN, bare, resample([inner, elbow, wrist, wrist - [0, .12, 0]], 9, 2), (1.2, 1.4, -.95), (2.8, 2.85, .75), .09, tone=hand.tone)
hairy(arm, flesh, [(2.42, 3.36 - .08*(i % 7) - .03*(i % 2), -.42 + .1*((i*4) % 9)) for i in range(18)])

arm = c.part("arm_r")
elbow = A([1.78, 3.78, -.14])
sleeve(arm, elbow)
hold = A([1.96, 3.12, -1.0])
lean = spin(-.1) @ pitch(-.12)
wrist = hold + lean @ A([.26, .02, .42])
inner = elbow + (SHOULDER - elbow)*.3
flesh = chain([inner, elbow, elbow*.45 + wrist*.55 + [.04, -.08, 0], wrist], [.4, .44, .45, .35])
hand = fist(.15, 1.25).placed(hold, lean)
bare = blend(.16, flesh, hand)
limb(arm, SKIN, bare, resample([inner, elbow, wrist*.92 + elbow*.08], 8, 2), (1.2, 2.3, -1.8), (2.75, 4.1, -.15), .105, tone=hand.tone)
hairy(arm, flesh, [(2.42, 3.62 - .07*(i % 7) - .03*(i % 2), -.02 - .08*((i*4) % 9)) for i in range(18)])

# The big wrench: one open jaw, a red grip with a hole to hang it by.
tool = c.part("arm_r__PipeWrench", hold, lean @ yaw(.35))
grip = blend(.08, box((0, -.35, 0), (.19, .95, .13), .12), box((0, -1.12, 0), (.25, .3, .13), .12))
grip = carve(.05, grip, chain([(0, -1.16, -1), (0, -1.16, 1)], .1))
tool.add(RED, nets(grip, (-.35, -1.5, -.22), (.35, .68, .22), .11))
neck = box((0, .85, 0), (.15, .5, .09), .06)
jaw = blend(.12, ell((0, 1.38, 0), (.52, .46, .3)), neck)
jaw = lambda p, f=jaw: np.maximum(f(p), abs(p[..., 2]) - .135) - .02
gap = box((.03, 1.75, 0), (.18, .42, 1), .1, spin(-.18))
jaw = carve(.05, jaw, gap)
tool.add(STEEL, nets(jaw, (-.65, .4, -.2), (.65, 1.95, .2), .095))

if __name__ == "__main__":
    bake(c)
    write(c)
