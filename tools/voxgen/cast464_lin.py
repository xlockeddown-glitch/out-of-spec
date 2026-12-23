"""Dr. Lin, the soil scientist. Run python tools/voxgen/cast464_lin.py."""
from cast464_kit import *

SKIN, LIP, INK, WHITE, NOSE = "#EFB48E", "#8A4636", "#231512", "#FFFFFF", "#EFB48E"
HAIR, BROW, RIM = "#452E27", "#3A2620", "#1E1718"
MINT, SEAM, SHIRT, BUTTON = "#79C09E", "#438B6C", "#1F4F49", "#9FB3A0"
CLOTH, BOOT, SOLE, GLOVE = "#5A4D4E", "#54403A", "#3A2C29", "#46352F"
LEATHER, DARK, BRASS, THREAD = "#7B4029", "#54291B", "#B98A3C", "#B47645"
TIE, LEAF, STEM = "#6E9C34", "#86BC30", "#9CC747"

SHOULDER = A([.74, 4.98, 0])
NECK = (0, 5.5, .05)
c = Cast("lin", {"torso": (0, 3.3, 0), "head": NECK, "eyes": NECK, "eyes_shut": NECK,
                 "arm_l": SHOULDER*[-1, 1, 1], "arm_r": SHOULDER, "leg_l": (-.42, 2.9, 0), "leg_r": (.42, 2.9, 0)})
c.rough.update({BRASS: .38, RIM: .3, INK: .2, SKIN: .68, HAIR: .55, MINT: .9, CLOTH: .92, BOOT: .6, GLOVE: .62, LEATHER: .58, LEAF: .5, BUTTON: .4})
c.metal.update({BRASS: .25})
a_ = np.linspace(0, 2*pi, 33)
ring_ = np.c_[np.sin(a_), 0*a_, -np.cos(a_)]


# --- Face ---
skull = blend(.4, ell((0, 7.0, .05), (1.3, 1.2, 1.2)), ell((0, 6.32, -.1), (1.2, .74, 1.08)))
face = blend(.3, skull, ell((0, 5.98, -.5), (.6, .36, .5)), ell((.6, 6.2, -.6), (.46, .38, .42)), ell((-.6, 6.2, -.6), (.46, .38, .42)))
nose = ell((0, 6.34, -1.2), (.135, .12, .14))
NZ = in_front(face, 0, 6.34)


def soft(p, x, y, w, h):
    return np.exp(-((abs(p[:, 0]) - x)/w)**2 - ((p[:, 1] - y)/h)**2) * (p[:, 2] < 0)


def complexion(p):
    rosy = (.62*soft(p, .84, 6.17, .3, .2) + .4*np.exp(-((p - NZ)**2).sum(-1)/.03))[:, None]
    return 1 - rosy*A([0, .4, .42])


head = c.part("head")
head.add(SKIN, star(face, (0, 6.55, -.1), 18, 28, front=-.42), complexion)
head.add(SKIN, star(ell(NZ + [0, 0, .02], (.14, .125, .13)), NZ, 7, 12), complexion)
for s in (-1, 1):
    ear(head, SKIN, s, (s*1.33, 6.28, .1), .96)
    brow = in_front(face, s*A([.26, .36, .52, .68, .76]), A([7.12, 7.19, 7.22, 7.16, 7.09])) + [0, 0, -.02]
    head.lock(BROW, brow, .058, .6, -Z, 9, .06, ((0, .15, .45, .8, 1), (.5, .95, 1, .7, .2)), .95, 2, 8)

eyes, shut = c.part("eyes"), c.part("eyes_shut")
for s in (-1, 1):
    eyes.decal(INK, face, s*.485, 6.6, .128, .215, .03, sides=22, dome=.045)
    eyes.decal(WHITE, lambda p: face(p) - .05, s*.485 - .03, 6.7, .048, .06, .018, sides=12, dome=.012)
    t = np.linspace(0, pi, 11)
    lid, n = hug(face, in_front(face, s*.485 + .18*np.cos(t), 6.62 - .1*np.sin(t)), .012)
    shut.line(INK, lid, .034*np.r_[.5, np.ones(9), .5], .025, 6, n)
t = np.linspace(-1, 1, 15)
mouth, n = hug(face, in_front(face, .21*t, 6.0 + .07*t**2), .004)
head.line(LIP, mouth, .026*(1.05 - .6*t**4), .02, 6, n)

# Round glasses, resting on the nose, their arms over the ears.
for s in (-1, 1):
    mid = A([s*.56, 6.57, -1.37])
    lens = head.at(mid, yaw(s*-.2))
    b_ = np.linspace(0, 2*pi, 27)
    rim = np.c_[.45*np.sin(b_), .45*np.cos(b_), 0*b_]
    lens.loop(RIM, rim[::-1], .04, .04, 7, unit(rim[::-1]))
    lens.line(WHITE, [(-.3*cos(q), .3*sin(q), -.0) for q in np.linspace(.75, 1.25, 5)], .018*A([.3, 1, 1, 1, .3]), .008, 4, Z)
    hinge = mid + yaw(s*-.2) @ A([s*.45, .08, 0])
    head.line(RIM, [hinge, hinge + [s*.1, .01, .06], (s*1.24, 6.63, -.75), (s*1.36, 6.6, -.2), (s*1.4, 6.5, .1)], .038, .038, 6, Y)
    head.block(RIM, hinge + A([s*.03, 0, .01]), (.05, .06, .05), .5, lat=5, lon=8)
bridge = mid[2]
head.line(RIM, [(-.125, 6.62, -1.44), (-.06, 6.68, -1.47), (.06, 6.68, -1.47), (.125, 6.62, -1.44)], .036, .036, 7, Y)

# --- Hair: a cap, combed up from the nape, and two big swoops from a parting ---
crown, size = A([0, 7.04, .3]), A([1.42, 1.25, 1.26])
cap = blend(.2, ell(crown, size), ell((0, 6.5, .55), (1.18, .78, .9)))
head.add(HAIR, star(cap, crown, 11, 22), .7)
KNOT = A([.03, 8.04, .56])
for az in np.r_[np.linspace(66, 294, 13)]:
    q = az*pi/180
    back = max(0, -cos(q))
    low = A([1.36*sin(q), 6.55 - .72*back, .36 - 1.18*cos(q)*.92])
    path = [low]
    for k in (.25, .5, .75):
        m = low*(1 - k) + (KNOT + A([.3*sin(q), 0, -.3*cos(q)]))*k
        d = unit(m - A([0, 6.7, .35]))
        path.append(shoot(cap, A([0, 6.7, .35]), d, 3) + d*.05)
    path.append(KNOT + A([.3*sin(q), .1, -.3*cos(q)]))
    path[0] = shoot(cap, A([0, 6.9, .35]), unit(low - A([0, 6.9, .35])), 3) - unit(low - A([0, 6.9, .35]))*.04
    head.lock(HAIR, path, .39, .4, lambda p: unit((p - A([0, 6.8, .35]))/size**2), 9, .13, ((0, .12, .4, .75, 1), (.45, .85, 1, .85, .6)), .82, sides=9)
out = lambda p: unit((p - A([0, 6.85, .25]))/A([1.45, 1.3, 1.25])**2)
SWOOP = ((0, .1, .35, .65, .88, 1), (.5, .82, 1, .95, .6, .12))
for pts, w, flat in [
        # over her right side, the larger half
        ([(-.3, 8.06, -.4), (.35, 8.26, -.42), (1.02, 8.0, -.25), (1.43, 7.46, .12), (1.46, 6.88, .55), (1.24, 6.5, .9)], .4, .5),
        ([(-.36, 7.95, -.75), (.25, 8.02, -.98), (.92, 7.66, -.84), (1.4, 7.14, -.4), (1.52, 6.72, .02), (1.42, 6.45, .4)], .4, .5),
        ([(-.42, 7.78, -.98), (.08, 7.86, -1.2), (.66, 7.6, -1.16), (1.18, 7.14, -.88), (1.5, 6.74, -.5), (1.6, 6.5, -.1)], .4, .46),
        # over her left
        ([(-.34, 8.1, -.35), (-.8, 8.14, -.32), (-1.26, 7.76, -.02), (-1.48, 7.16, .38), (-1.4, 6.72, .74), (-1.18, 6.48, .98)], .38, .5),
        ([(-.4, 7.98, -.72), (-.82, 7.86, -.85), (-1.22, 7.48, -.6), (-1.48, 7.0, -.16), (-1.5, 6.66, .2)], .36, .5),
        ([(-.44, 7.8, -.95), (-.76, 7.7, -1.08), (-1.08, 7.42, -.96), (-1.4, 6.98, -.62), (-1.56, 6.62, -.24), (-1.58, 6.46, .05)], .32, .48),
        # combed straight back from the parting
        ([(-.36, 7.86, -.85), (-.32, 8.12, -.6), (-.2, 8.2, -.1), (-.08, 8.18, .4), (0, 8.14, .7)], .34, .45),
        ([(.0, 8.04, -.72), (.28, 8.18, -.45), (.4, 8.22, .0), (.3, 8.18, .4), (.1, 8.14, .7)], .34, .45),
        ([(-.6, 7.95, -.7), (-.72, 8.08, -.35), (-.62, 8.12, .1), (-.4, 8.12, .5), (-.15, 8.12, .75)], .32, .45)]:
    head.lock(HAIR, pts, w, flat, out, 11, .15, SWOOP, .8, sides=10)
# Loose wisps before the ears.
for s in (-1, 1):
    head.lock(HAIR, [(s*1.16, 6.95, -.62), (s*1.2, 6.5, -.72), (s*1.1, 6.1, -.78), (s*1.13, 5.76, -.78), (s*1.32, 5.55, -.7), (s*1.5, 5.6, -.62)], .13, .6, unit(A([s*.6, 0, -1])), 12, .1,
              ((0, .2, .5, .8, 1), (.8, 1, .95, .6, .05)), .9, sides=8)
head.lock(HAIR, [(.95, 6.2, .95), (.85, 5.86, 1.12), (.9, 5.66, 1.2), (1.0, 5.56, 1.2)], .1, .6, unit(A([.6, 0, 1])), 8, .1, sides=6)
# The bun: strands wound round a leaning ball, tied in green.
lean = rotation_to(unit(A([.04, .93, .34])))
bun = head.at(KNOT + A([.02, .4, .15]), lean)
lat = np.linspace(-pi/2, pi/2, 13)
az = np.arange(42)*2*pi/42
wave = 7*(az[None] + .5*np.sin(lat)[:, None])
groove = (.5 + .5*np.cos(wave))**3 * np.cos(lat)[:, None]**.6
r = .6*(1 - .11*groove)
g = np.stack([r*np.cos(lat)[:, None]*np.cos(az), .9*r*np.sin(lat)[:, None], r*np.cos(lat)[:, None]*np.sin(az)], -1)
pos, nor, idx = skin(g)
bun.add(HAIR, (pos, nor, idx), (1.05 - .5*groove).reshape(-1))
out = np.c_[np.cos(a_), 0*a_, np.sin(a_)]
bun.loop(TIE, out*.52 + [0, -.27, 0], .13, .13, 8, out, tone=lambda p: 1 - .16*(np.cos(np.arctan2(p[:, 2], p[:, 0])*16) > 0))

# --- Shirt, belt and trousers ---
chest = loft([(3.7, 0, 0, .68, .6, .58, 2.3), (4.2, 0, 0, .7, .6, .56, 2.3), (4.7, 0, 0, .7, .52, .52, 2.3), (5.0, 0, .02, .6, .42, .46, 2.2), (5.3, 0, .04, .36, .32, .36, 2), (5.5, 0, .05, .26, .26, .28, 2)])
chest = folds(chest, ([(-.4, 4.1, -.6), (-.1, 4.02, -.66), (.3, 4.12, -.6)], .06, .035), ([(-.3, 4.35, -.6), (0, 4.24, -.66), (.35, 4.3, -.6)], .06, .03))
body = c.part("torso")
body.add(SHIRT, upright(chest, np.linspace(3.75, 5.36, 11), 26))
body.add(SKIN, upright(chain([(0, 5.0, .05), (0, 6.2, .05)], .25), np.linspace(5.1, 5.95, 5), 16), A([.95, .84, .82]))
hips = blend(.25, loft([(2.5, 0, 0, .6, .32, .32, 2.3), (3.0, 0, 0, .74, .45, .5, 2.4), (3.5, 0, 0, .74, .58, .6, 2.4), (3.95, 0, 0, .68, .58, .58, 2.3)]), ell((0, 2.9, 0), (.6, .4, .36)))
hips = folds(hips, ([(-.6, 3.2, -.35), (-.3, 3.05, -.5), (-.05, 3.1, -.52)], .06, .04), ([(.6, 3.2, -.35), (.3, 3.05, -.5), (.05, 3.1, -.52)], .06, .04))
body.add(CLOTH, upright(hips, np.linspace(2.55, 3.85, 9), 24))
for s in (-1, 1):
    # The thighs stay with her, deep enough in the legs for her hops of joy; the legs step
    # out below them, inside the flare of the coat.
    thigh = chain([(s*.42, 1.45, 0), (s*.42, 2.0, 0), (s*.4, 2.8, 0)], [.325, .345, .36])
    body.add(CLOTH, upright(thigh, A([1.5, 1.95, 2.3, 2.7]), 14, x=([1.9, 2.8], [s*.42, s*.4])))
fly, n = hug(hips, in_front(hips, 0*np.linspace(0, 1, 6) - .02, np.linspace(3.7, 2.7, 6)), .0)
body.line(CLOTH, fly, .03, .02, 5, n, tone=.7)
belt = shoot(blend(.05, chest, hips), A([0, 3.84, 0]), ring_, 3) + ring_*.025
belt[-1] = belt[0]
body.loop(DARK, belt, .115, .05, 6, ring_)
body.buckle(BRASS, (0, 3.84, -.7), .32, .28, .035, yaw(pi))
# The placket with its buttons, and a small pointed collar.
ys = np.linspace(4.95, 4.0, 10)
edge, n = hug(chest, in_front(chest, 0*ys - .1, ys), .008)
body.line(SHIRT, edge, .022, .018, 5, n, tone=.75)
for y in (4.86, 4.62, 4.38, 4.14):
    p, n = hug(chest, in_front(chest, 0, y).reshape(1, 3), .015)
    body.stud(BUTTON, p[0], n[0], .045, .5, 10)
for s in (-1, 1):
    rows = []
    for t in np.linspace(0, 1, 8):
        q = pi - t*(pi - .22)
        d = A([s*sin(q), 0, -cos(q)])
        f = max(0, (t - .5)/.5)
        top = d*A([.31, 0, .31]) + A([0, 5.5 - .3*f**1.4, .05 - .06*f])
        tip = d*A([.42, 0, .42]) + A([s*.17*f**2, 5.38 - .47*f**1.3, .03 - .06*f])
        roll = (top + tip)/2 + d*.06 + [0, .06, 0]
        w = np.linspace(0, 1, 5)[:, None]
        rows.append((1-w)**2*top + 2*w*(1-w)*roll + w**2*tip)
    g = A(rows)
    body.add(SHIRT, slab(g if s > 0 else g[:, ::-1], .055), 1.12)

# --- The lab coat: a thick open shell ---
coat = loft([(1.72, 0, 0, 1.27, 1.5, 1.5, 2.3), (2.1, 0, 0, 1.21, 1.39, 1.39, 2.3), (2.5, 0, 0, 1.13, 1.22, 1.22, 2.25), (3.0, 0, 0, 1.02, .99, 1.0, 2.25), (3.8, 0, 0, .86, .76, .74, 2.3), (4.4, 0, 0, .86, .7, .68, 2.3),
             (4.85, 0, 0, .86, .6, .62, 2.3), (5.1, 0, .02, .74, .5, .54, 2.2), (5.3, 0, .04, .5, .4, .46, 2.1), (5.45, 0, .05, .38, .34, .4, 2)])
flat = coat
sink = lambda pts: hug(flat, A(pts), 0)[0]
drape = [([(s*.95, 3.5, z), (s*1.12, 2.6, z*1.25), (s*1.24, 1.8, z*1.45)], .18, .1) for s in (-1, 1) for z in (.35, -.3)]
drape += [([(x, 3.6, .7), (x*1.3, 2.6, 1.05), (x*1.6, 1.8, 1.28)], .18, .1) for x in (-.4, .4)]
drape += [([(s*.75, 4.05, -.55), (s*.5, 3.85, -.74), (s*.3, 3.9, -.76)], .07, .035) for s in (-1, 1)]
drape += [([(s*.8, 4.0, .45), (s*.4, 3.82, .7), (0, 3.86, .74)], .08, .04) for s in (-1, 1)]
coat = folds(coat, *[(sink(pts), wide, high) for pts, wide, high in drape])
OPEN = (A([1.7, 2.6, 3.4, 3.9, 4.3, 4.8, 5.2, 5.5]), A([.33, .29, .24, .22, .2, .3, .33, .3]))
ys = A([1.72, 1.86, 2.1, 2.6, 3.1, 3.5, 3.8, 4.05, 4.4, 4.7, 4.92, 5.08, 5.25, 5.42])
rows = []
for y in ys:
    x0 = np.interp(y, *OPEN)
    front = -in_front(flat, x0, y)[2]
    q0 = np.arctan2(x0, front)
    q = q0 + (2*pi - 2*q0)*np.linspace(0, 1, 32)
    d = np.c_[np.sin(q), 0*q, -np.cos(q)]
    rows.append(shoot(coat, np.tile(A([0, y, 0]), (32, 1)), d, 3))
g = A(rows)
probe = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
g = g if (probe*(g*[1, 0, 1])).sum() > 0 else g[:, ::-1]
body.add(MINT, slab(g, .11), lambda p: np.where((flat(p) < -.07) & (p[:, 1] < 5), .62, .85 + np.clip(3*flat(p), -.08, .22)))
coat = inflate(coat, .045)  # from here on, the cloth's outer face
for s in (-1, 1):
    # Rows of stitching up the front edge and round the hem.
    y = np.linspace(3.7, 2.02, 16)
    p, n = hug(coat, in_front(coat, s*(np.interp(y, *OPEN) + .2), y), .0)
    body.stitches(SEAM, p, n, .13, .08, .017)
q = np.linspace(.42, 2*pi - .42, 60)
p = shoot(coat, np.tile(A([0, 1.98, 0]), (60, 1)), np.c_[np.sin(q), 0*q, -np.cos(q)], 3)
body.stitches(SEAM, p, slope_of(coat, p), .13, .08, .017)
# A seam down the back, with a half belt on two buttons.
y = np.linspace(5.1, 2.0, 16)
p = shoot(coat, np.c_[0*y, y, 0*y], np.tile(Z, (16, 1)), 3)
body.line(MINT, p, .022, .012, 5, slope_of(coat, p), tone=.74)
q = np.linspace(-.62, .62, 11)
p = shoot(coat, np.tile(A([0, 3.72, 0]), (11, 1)), np.c_[np.sin(q), 0*q, np.cos(q)], 3)
n = slope_of(coat, p)
body.line(MINT, p + n*.03, .13, .045, 8, n)
for k in (1, -2):
    body.stud(BUTTON, p[k] + n[k]*.07, n[k], .06, .5, 10)
# The turned collar and the lapels below it.
for s in (-1, 1):
    rows = []
    for t in np.linspace(0, 1, 10):
        q = pi - t*(pi - .62)
        d = A([s*sin(q), 0, -cos(q)])
        f = max(0, (t - .5)/.5)
        top = d*A([.42, 0, .42]) + A([0, 5.55 - .2*f**1.5, .06 - .08*f])
        tip = d*A([.68, 0, .66]) + A([s*.13*f, 5.24 - .16*f, .05 - .12*f])
        roll = d*A([.55, 0, .56]) + A([0, 5.6 - .2*f**1.5, .06 - .1*f]) + A([0, .06, 0])
        w = np.linspace(0, 1, 6)[:, None]
        rows.append((1-w)**2*top + 2*w*(1-w)*roll + w**2*tip)
    g = A(rows)
    body.add(MINT, slab(g if s > 0 else g[:, ::-1], .1), 1.04)
    rows = []
    for t in np.linspace(0, 1, 9):
        y = 5.2 - 1.05*t
        x0 = np.interp(y, *OPEN) - .02
        w = np.interp(t, [0, .1, .16, .3, .7, 1], [.2, .27, .42, .4, .22, .07])
        up = np.linspace(0, 1, 5)
        p, _ = hug(flat, in_front(flat, s*(x0 + w*up), y + .1*up*(t > .12)), .09 - .03*t)
        rows.append(p if s > 0 else p[::-1])
    body.add(MINT, slab(A(rows)[::-1], .075), 1.03)
    # Her satchel covers the right side, so one patch pocket will do.
    if s > 0:
        continue
    pocket = body.patch(MINT, coat, in_front(coat, s*.68, 2.92), .29, .44, .06, .3, bend=lambda u, v: (u*(1 - .06*v), v))
    body.stitches(SEAM, *pocket(.07, -.004), .12, .08, .016)
    p, n = hug(coat, in_front(coat, s*.68 + np.linspace(-.27, .27, 7), np.full(7, 3.29)), .07)
    body.line(MINT, p, .06, .035, 7, n, tone=1.04)

# --- The specimen satchel on her right hip, its strap over the other shoulder ---
bag = c.part("torso__SpecimenSatchel")
hull = blend(.12, coat, chest)
seat = in_front(coat, .82, 3.2)
turn = yaw(-.42)
MID = seat + turn @ A([.03, 0, -.3])
b = bag.at(MID, turn @ spin(.03))
b.block(LEATHER, (0, -.02, 0), (.47, .56, .23), .32, lat=10, lon=24)
b.loop(DARK, [(.475*np.sign(cos(q))*abs(cos(q))**.36, -.02 + .565*np.sign(sin(q))*abs(sin(q))**.36, -.13) for q in np.linspace(0, 2*pi, 33)], .025, .025, 6, Z)
flap = []
for y, z, w in ((.5, .16, .43), (.585, .06, .46), (.6, -.1, .475), (.54, -.24, .485), (.36, -.285, .485), (.14, -.29, .47), (.0, -.285, .4), (-.07, -.28, .27)):
    x = np.linspace(-1, 1, 9)
    flap.append(np.c_[x*w, y - .02*x**2, z + .05*x**4])
b.add(LEATHER, slab(A(flap)[:, ::-1], .05), 1.1)
q = np.linspace(0, pi, 16)
b.stitches(THREAD, np.c_[.41*np.sign(np.cos(q))*abs(np.cos(q))**.5, .28 - .27*np.sin(q)**.6, -.32 + .03*abs(np.cos(q))**4], -Z, .08, .06, .014)
b.stitches(THREAD, [(-.38, -.3, -.225), (-.3, -.44, -.215), (0, -.47, -.225), (.3, -.44, -.215), (.38, -.3, -.225)], -Z, .08, .06, .014)
b.line(LEATHER, [(0, .22, -.32), (0, .05, -.335), (0, -.2, -.3), (0, -.29, -.27)], .085, .03, 8, -Z, tone=.86)
b.buckle(BRASS, (0, -.03, -.35), .26, .28, .034, yaw(pi))
b.stud(BRASS, (0, .16, -.35), -Z, .055, .6)
b.stud(BRASS, (0, -.23, -.31), -Z, .035, .6)
# A sprout looks out of it.
b.line(STEM, [(.0, .4, .02), (.02, .68, .0), (0, .92, -.03)], [.06, .05, .045], None, 8)
for s, tip in ((1, .1), (-1, 0)):
    b.lock(LEAF, [(0, .88, -.03), (s*.13, 1.0, -.07), (s*.3, 1.1 + tip, -.09), (s*.5, 1.12 + tip, -.04)], .15, .24, unit(A([-s*.35, 1, -.55])), 11, .22,
           ((0, .15, .45, .75, .92, 1), (.3, .72, 1, .85, .45, .06)), .85, sides=10)
side = {}
for s in (-1, 1):
    # A ring in a leather tab at each top corner.
    b.block(DARK, (s*.44, .45, .0), (.05, .14, .1), .4, lat=6, lon=12)
    b.stud(BRASS, (s*.49, .4, 0), A([s, 0, 0]), .035, .6)
    hoop = [(s*.46 + .11*cos(q), .64 + .11*sin(q), 0) for q in np.linspace(0, 2*pi, 14)]
    b.loop(BRASS, hoop, .032, .032, 5, Z)
    side[s] = b.origin + b.rot @ A([s*.47, .74, 0])
line = [side[-1], (.3, 4.05, -1), (-.08, 4.5, -1), (-.46, 4.98, -.8), (-.68, 5.22, -.35)]
front, n = hug(hull, resample(line[1:], 16), .06)
front = np.vstack([side[-1], front])
back = resample([(-.68, 5.22, -.35), (-.68, 5.26, .1), (-.58, 5.05, .6), (-.1, 4.5, .9), (.4, 3.98, .9), (.8, 3.85, .55), (.98, 3.85, 0)], 22)
back, m = hug(hull, back, .06)
strap = np.vstack([front, back[1:], [side[1]]])
up = np.vstack([n[:1], n, m[1:], m[-1:]])
for _ in range(2):
    strap[1:-1] = (strap[:-2] + 2*strap[1:-1] + strap[2:])/4
# It lies over the lapel and round the collar.
strap += up*(.1*np.clip((strap[:, 1] - 4.1)/.35, 0, 1) + .1*np.clip((strap[:, 1] - 4.75)/.25, 0, 1))[:, None]*np.clip((.75 - strap[:, 2])/.4, 0, 1)[:, None]
bag.line(LEATHER, strap, .115, .04, 8, up)
cross = unit(np.cross(np.gradient(strap, axis=0), up))
for s in (-1, 1):
    bag.stitches(THREAD, (strap + cross*.085*s + up*.034)[1:-1], up[1:-1], .1, .08, .012)
k = 8
bag.buckle(BRASS, strap[k] + up[k]*.05, .32, .34, .036, np.column_stack([cross[k], np.cross(up[k], cross[k]), up[k]]))
bag.line(DARK, [strap[k-3] - cross[k-3]*.125 + up[k-3]*.03, strap[k-3] + up[k-3]*.055, strap[k-3] + cross[k-3]*.125 + up[k-3]*.03], .045, .02, 6, up[k-3])

# --- Legs ---
for name, s in (("leg_l", -1), ("leg_r", 1)):
    leg = c.part(name, rot=np.diag([s, 1, 1]))
    cloth = loft([(.72, .44, 0, .3, .33, .33, 2.2), (.95, .44, 0, .37, .4, .4, 2.2), (1.25, .43, 0, .36, .38, .39, 2.3), (1.9, .42, 0, .355, .38, .37, 2.3), (2.04, .42, 0, .365, .375, .375, 2.2), (2.12, .42, 0, .32, .33, .33, 2)])
    cloth = folds(cloth, ([(.1, 1.12, -.25), (.45, 1.04, -.4), (.8, 1.14, -.2)], .06, .055), ([(.1, 1.3, .25), (.45, 1.2, .4), (.8, 1.3, .2)], .06, .05), ([(.78, 1.42, -.2), (.5, 1.34, -.38), (.2, 1.42, -.3)], .06, .04))
    leg.add(CLOTH, upright(cloth, np.r_[np.linspace(.9, 1.95, 8), 2.05, 2.1], 17, x=([.7, 3.0], [.44, .4])))
    hem = shoot(cloth, A([.44, .93, 0]), ring_[::2], 2)
    hem[-1] = hem[0]
    leg.loop(CLOTH, hem, .04, .04, 6, ring_[::2], tone=.95)
    y = np.linspace(1.98, 1.0, 7)
    crease, n = hug(cloth, in_front(cloth, .42 + 0*y, y), .0)
    leg.line(CLOTH, crease, .016, .012, 4, n, tone=.82)
    foot = leg.at((.45, 0, .06), yaw(-.08))
    boot(foot, BOOT, SOLE, .92, .74, .84, .37, 12, toe=.78)

# --- Sleeves, rolled cuffs and gloves ---
for name, mirror in (("arm_l", MIRROR), ("arm_r", np.eye(3))):
    arm = c.part(name, rot=mirror)
    cuff = A([1.36, 3.66, -.04])
    d = unit(cuff - SHOULDER)
    across = unit(np.cross(d, Z))
    fore = np.cross(across, d)
    cloth = chain([SHOULDER - d*.04, SHOULDER + d*.6, cuff], [.32, .355, .385])
    cloth = folds(cloth, ([SHOULDER + d*.62 + across*.3 - Z*.2, SHOULDER + d*.72 - Z*.36, SHOULDER + d*.6 - across*.3 - Z*.2], .07, .055),
                  ([SHOULDER + d*.85 + across*.3 - Z*.2, SHOULDER + d*.95 - Z*.38, SHOULDER + d*.88 - across*.3 - Z*.2], .07, .05),
                  ([SHOULDER + d*.7 + across*.3 + Z*.2, SHOULDER + d*.6 + Z*.38, SHOULDER + d*.75 - across*.3 + Z*.2], .07, .05))
    axis = [SHOULDER - d*k for k in (.33, .29, .2, .08)] + [SHOULDER + (cuff - SHOULDER)*k for k in np.linspace(.08, 1, 9)]
    arm.add(MINT, wrap(cloth, axis, 18, 2.0))
    roll = arm.at(cuff, np.column_stack([across, d, np.cross(across, d)]))
    a = np.linspace(0, 2*pi, 21)
    out = np.c_[np.cos(a), 0*a, np.sin(a)]
    # The cuff: a deep band with rounded lips, one end tucked over the other.
    prof = [(.33, .1), (.4, .17), (.45, .13), (.465, 0), (.46, -.18), (.43, -.255), (.37, -.22), (.33, -.1), (.3, .1), (.12, .16)]
    roll.add(MINT, skin(A([out[:-1]*r + (y + .012*np.sin(2*a[:-1]))[:, None]*Y for r, y in prof])), np.repeat(A([.9, 1, 1.04, 1.04, 1.04, 1, .7, .5, .4, .3]), 20))
    roll.stitches(SEAM, out*.462 + [0, -.13, 0], out, .1, .07, .014)
    wrist = cuff + d*.52
    hand = open_hand(.98, .2, .95, 1.15).placed(wrist, spin(.02) @ yaw(.85) @ pitch(.08))
    bare = blend(.1, chain([cuff - d*.1, wrist + d*.02], [.24, .235]), hand)
    arm.add(GLOVE, nets(bare, (1.0, 1.7, -.9), (2.2, cuff[1] - .02, .6), .072), lambda p, h=hand: 1 - (1 - h.tone(p))*.8)
    lip = arm.at(cuff + d*.4, np.column_stack([across, d, np.cross(across, d)]))
    lip.loop(GLOVE, out*.25, .035, .035, 6, out)

if __name__ == "__main__":
    bake(c)
    write(c)
