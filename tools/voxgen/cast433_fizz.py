"""Fizz, the catalogue's fastest talker. Run python tools/voxgen/cast433_fizz.py."""
from cast464_kit import *

SKIN, LIP, INK, WHITE, IRIS = "#F0B892", "#A8402F", "#231512", "#FFFDF6", "#2F7FB8"
MOUTH, TONGUE, FRECKLE = "#641A2A", "#E0606A", "#C9784E"
HAIR, BROW = "#DE6A1E", "#A8460F"
MUSTARD, MAGENTA, TEAL, CREAM = "#E8A91F", "#CF2C83", "#17857F", "#F4E6C6"
GOLD, PANTS, STRIPE, ROLL = "#D09A34", "#7B3C9E", "#57267A", "#C9A3A6"
BOOT, SOLE, SEAM = "#F2C31F", "#1E7D78", "#B98F5A"

SHOULDER = A([.72, 5.42, 0])
NECK = (0, 6.0, .03)
c = Cast("fizz", {"torso": (0, 3.5, 0), "head": NECK, "eyes": NECK, "eyes_shut": NECK,
                  "arm_l": SHOULDER*[-1, 1, 1], "arm_r": SHOULDER, "leg_l": (-.42, 3.3, 0), "leg_r": (.42, 3.3, 0)})
c.rough.update({GOLD: .32, INK: .2, IRIS: .25, WHITE: .35, SKIN: .64, HAIR: .5, MUSTARD: .85, MAGENTA: .8, TEAL: .55, CREAM: .88, PANTS: .85, BOOT: .42, TONGUE: .4})
c.metal.update({GOLD: .3})
a_ = np.linspace(0, 2*pi, 33)
ring_ = np.c_[np.sin(a_), 0*a_, -np.cos(a_)]
hoop = np.c_[np.cos(a_), 0*a_, np.sin(a_)]


def checked(pen, shape, across, cell, tone=1.0):
    """Adds a grid skin a face at a time: `cell(row, column)` names the color of each."""
    pos, nor, idx = shape[0], shape[1], A(shape[2]).reshape(-1, 3)
    row, col = idx//across, idx % across
    j = np.where(np.ptp(col, axis=1) > 1, across - 1, col.min(1))
    pick = A([cell(*k) for k in zip(row.min(1), j)])
    for color in np.unique(pick):
        faces = idx[pick == color]
        used, faces = np.unique(faces, return_inverse=True)
        pen.add(str(color), (pos[used], nor[used], faces.reshape(-1, 3)), tone)


def burst(pen, color, center, r, frame, points=8, inner=.5, thick=.03, turn=0.0):
    """A flat star standing a little off a wall; `frame` has its right, up and out as columns."""
    q = np.arange(points*2)*pi/points + pi/2 + turn
    far = np.where(np.arange(points*2) % 2, inner, 1 - .12*(np.arange(points*2) % 4 == 2))*r
    rim = np.c_[far*np.cos(q), far*np.sin(q), 0*q]
    n = points*2
    pos = np.vstack([[0, 0, thick], rim + [0, 0, thick*.7], rim*1.03 + [0, 0, -.02]])
    nor = np.vstack([[0, 0, 1], np.tile(Z, (n, 1)), unit(rim)])
    k = np.arange(n)
    idx = np.vstack([np.c_[0*k, 1 + k, 1 + (k + 1) % n], np.c_[1 + k, 1 + n + k, 1 + n + (k + 1) % n], np.c_[1 + k, 1 + n + (k + 1) % n, 1 + (k + 1) % n]])
    pen.at(center, frame).add(color, (pos, nor, idx))


def pointing(fingers, palm):
    """Turns the kit's hanging hand: where its fingers point and where its palm looks."""
    f = unit(A(fingers, float))
    n = A(palm, float)
    n = unit(n - (n @ f)*f)
    return np.column_stack([-n, -f, np.cross(n, f)])


# --- Face: long, open and delighted ---
skull = blend(.3, ell((0, 7.16, .05), (.95, .92, .93)), ell((0, 6.62, -.12), (.78, .56, .76)))
face = blend(.24, skull, ell((0, 6.24, -.42), (.4, .3, .4)), ell((.46, 6.74, -.5), (.34, .28, .32)), ell((-.46, 6.74, -.5), (.34, .28, .32)))
NZ = in_front(face, 0, 6.92) + [0, 0, -.1]


def soft(p, x, y, w, h):
    return np.exp(-((abs(p[:, 0]) - x)/w)**2 - ((p[:, 1] - y)/h)**2) * (p[:, 2] < 0)


def complexion(p):
    rosy = (.6*soft(p, .66, 6.72, .2, .16) + .6*np.exp(-((p - NZ - [0, 0, -.1])**2).sum(-1)/.035))[:, None]
    return 1 - rosy*A([0, .42, .42])


head = c.part("head")
head.add(SKIN, star(face, (0, 6.9, -.1), 19, 28, front=-.42), complexion)
head.add(SKIN, star(ell(NZ, (.185, .17, .19)), NZ, 8, 14), complexion)
for s in (-1, 1):
    ear(head, SKIN, s, (s*1.0, 6.86, .06), .92)
    brow = resample(in_front(skull, s*A([.15, .27, .42, .56, .64]), A([7.6, 7.69, 7.7, 7.63, 7.52])) + [0, 0, -.03], 11)
    head.lock(BROW, brow, .085, .6, -Z, 11, .12, ((0, .1, .4, .8, 1), (.55, .95, 1, .65, .15)), .95, 3, 9)
    for x, y in ((.45, 6.9), (.57, 6.95), (.53, 6.82), (.68, 6.88)):
        p, n = hug(face, in_front(face, s*x, y).reshape(1, 3), -.004)
        head.stud(FRECKLE, p[0], n[0], .026, .45, 6)

eyes, shut = c.part("eyes"), c.part("eyes_shut")
EY = 7.18
on = lambda k: (lambda p: face(p) - k)
for s in (-1, 1):
    eyes.decal(WHITE, face, s*.34, EY, .215, .265, .014, sides=28, dome=.03)
    eyes.decal(IRIS, on(.034), s*.325, EY - .015, .15, .18, .012, sides=22, dome=.014)
    eyes.decal(INK, on(.052), s*.323, EY - .015, .1, .125, .01, sides=18, dome=.006)
    eyes.decal(WHITE, on(.068), s*.323 - .05, EY + .06, .045, .052, .012, sides=10, dome=.006)
    q = np.linspace(.12, pi - .12, 13)
    lash, n = hug(face, in_front(face, s*.34 + .223*np.cos(q), EY + .277*np.sin(q)), .02)
    eyes.line(INK, lash, .026*np.sin(np.linspace(.25, pi - .25, 13)) + .004, .026, 5, n)
    # Laughing shut: two high arches.
    q = np.linspace(.1, pi - .1, 13)
    lid, n = hug(face, in_front(face, s*.34 + .21*np.cos(q), EY - .08 + .17*np.sin(q)), .014)
    shut.line(INK, lid, .036*np.r_[.4, np.ones(11), .4], .028, 6, n)


# A great open laugh: the dark of it, a row of teeth, the tongue, and a lip round the lot.
def grin(a):
    x, y = np.cos(a), np.sin(a)
    return np.sign(x)*abs(x)**.8, np.where(y > 0, .22*abs(y)**.4, -abs(y)**.9)


MY, MW, MH, UP = 6.52, .47, .36, .62
head.decal(MOUTH, face, 0, MY, MW, MH, .016, UP*MW**2, grin, 34)
head.decal(TONGUE, on(.02), 0, MY - .235, .24, .12, .008, .02, lambda a: (np.cos(a), np.where(np.sin(a) > 0, np.sin(a), .75*np.sin(a))), 20, dome=.03)
head.decal(WHITE, on(.02), 0, MY - .01, MW*.92, .085, .01, UP*(MW*.92)**2, lambda a: (np.sign(np.cos(a))*abs(np.cos(a))**.7, np.sign(np.sin(a))*abs(np.sin(a))**.5*np.where(np.sin(a) > 0, .9, 1)), 28, dome=.012)
q = np.linspace(0, 2*pi, 33)
gx, gy = grin(q)
rim, n = hug(face, in_front(face, MW*gx, MY + MH*gy + UP*(MW*gx)**2), .012)
rim[-1], n[-1] = rim[0], n[0]
head.loop(LIP, rim, .02, .02, 5, n)
for s in (-1, 1):
    y = MY + UP*MW**2
    p, n = hug(face, in_front(face, s*A([.5, .545, .55]), y + A([.085, .02, -.06])), .003)
    head.line(LIP, p, [.006, .017, .006], .014, 5, n)

# --- Hair: a wave combed off the forehead, up and over, flicking out behind ---
crown, size = A([0, 7.28, .24]), A([1.0, .88, .95])
cap = blend(.18, ell(crown, size), ell((0, 6.85, .42), (.86, .64, .7)))
head.add(HAIR, star(cap, crown, 8, 16), .68)
out = lambda p: unit((p - A([0, 7.1, .2]))/A([1.0, 1.0, 1.0])**2)
WAVE = ((0, .12, .4, .7, .9, 1), (.6, .92, 1, .82, .45, .05))
for pts, w in [
        # the quiff: up off the brow, over to one side, and flicked out at the tips
        ([(-.62, 7.6, -.5), (-.84, 7.86, -.62), (-.84, 8.16, -.5), (-.58, 8.36, -.2), (-.2, 8.4, .1), (.2, 8.36, .4)], .26),
        ([(-.44, 7.7, -.66), (-.62, 8.0, -.86), (-.52, 8.34, -.82), (-.14, 8.55, -.5), (.36, 8.55, -.16), (.8, 8.36, .1), (1.02, 8.42, .22)], .27),
        ([(-.16, 7.78, -.72), (-.3, 8.08, -.98), (-.14, 8.4, -1.0), (.26, 8.58, -.74), (.72, 8.5, -.44), (1.04, 8.3, -.24), (1.26, 8.4, -.14)], .27),
        ([(.12, 7.8, -.72), (.06, 8.03, -.98), (.26, 8.28, -1.04), (.62, 8.36, -.86), (.95, 8.18, -.6), (1.18, 8.0, -.44), (1.36, 8.08, -.36)], .24),
        ([(.4, 7.72, -.66), (.44, 7.88, -.86), (.66, 8.0, -.84), (.92, 7.92, -.6), (1.1, 7.7, -.34), (1.28, 7.7, -.2)], .2),
        ([(.0, 8.1, -.1), (.2, 8.36, .1), (.55, 8.34, .3), (.85, 8.08, .5), (1.06, 8.02, .7)], .27)]:
    head.lock(HAIR, pts, w, .6, lambda p: unit(p - A([.1, 7.7, -.2])), 13, .16, WAVE, .78, sides=9)
# One curl breaks forward off the crest.
head.lock(HAIR, [(-.3, 8.25, -.1), (-.3, 8.5, -.4), (-.08, 8.62, -.72), (.2, 8.56, -1.02), (.36, 8.38, -1.14), (.3, 8.24, -1.12), (.19, 8.28, -1.08)], .17, .65, lambda p: unit(p - A([.05, 8.2, -.6])), 13, .15, WAVE, .9, sides=8)
for s in (-1, 1):
    for pts, w in [
            # over the temple and the ear, flicking up behind
            ([(s*.74, 7.56, -.52), (s*.98, 7.6, -.3), (s*1.08, 7.42, .1), (s*1.02, 7.16, .52), (s*1.08, 6.96, .84), (s*1.2, 6.92 + .08*s, 1.0)], .22),
            ([(s*.84, 7.36, -.52), (s*1.0, 7.34, -.3), (s*1.08, 7.2, .02), (s*1.05, 6.95, .4), (s*1.08, 6.76, .66), (s*1.24, 6.7 - .06*s, .78)], .17),
            ([(s*.6, 7.95, -.1), (s*.84, 7.86, .22), (s*.86, 7.56, .62), (s*.8, 7.2, .92), (s*.88, 6.98, 1.08), (s*1.02, 6.92, 1.22)], .27),
            ([(s*.3, 8.02, .3), (s*.46, 7.9, .7), (s*.44, 7.55, .98), (s*.42, 7.1, 1.06), (s*.5, 6.78, 1.12), (s*.62, 6.66, 1.26)], .28),
            ([(s*.78, 7.05, .5), (s*.76, 6.7, .74), (s*.66, 6.45, .86), (s*.7, 6.26 - .06*s, .94), (s*.8, 6.16, 1.04)], .22),
            ([(s*.32, 7.2, .95), (s*.32, 6.75, 1.02), (s*.26, 6.42, .98), (s*.27, 6.18 + .06*s, 1.0), (s*.34, 6.04 + .08*s, 1.1)], .23)]:
        head.lock(HAIR, pts, w, .55, out, 9, .15, WAVE, .78, sides=8)
    # A sideburn.
    head.lock(HAIR, [(s*.9, 7.3, -.42), (s*.96, 7.05, -.4), (s*.93, 6.82, -.4), (s*.86, 6.66, -.44)], .13, .5, unit(A([s, 0, -.4])), 8, .12, sides=8)
head.lock(HAIR, [(0, 8.05, .35), (0, 7.86, .85), (0, 7.45, 1.12), (0, 7.0, 1.16), (.03, 6.62, 1.16), (.1, 6.42, 1.28)], .29, .55, out, 11, .15, WAVE, .8, sides=10)

# --- Shirt, bow tie and trousers' seat ---
torso = c.part("torso")
chest = loft([(3.3, 0, 0, .56, .46, .5, 2.3), (3.7, 0, 0, .55, .46, .48, 2.3), (4.3, 0, 0, .58, .48, .46, 2.3), (4.9, 0, 0, .64, .5, .46, 2.3), (5.3, 0, .01, .6, .42, .42, 2.3), (5.55, 0, .02, .46, .34, .37, 2.1), (5.78, 0, .03, .3, .29, .3, 2)])
torso.add(CREAM, upright(chest, np.linspace(3.5, 5.74, 8), 20))
torso.add(SKIN, upright(chain([(0, 5.4, .03), (0, 6.5, .02)], .25), np.linspace(5.5, 6.4, 5), 16), A([.94, .84, .82]))
hips = blend(.2, ell((0, 3.42, 0), (.66, .62, .52)), ell((.36, 3.2, 0), (.38, .42, .44)), ell((-.36, 3.2, 0), (.38, .42, .44)))
torso.add(PANTS, star(hips, (0, 3.3, 0), 10, 22))
# The shirt front: a frill down each side of the buttons.
for s in (-1, 1):
    y = np.linspace(5.4, 4.0, 19)
    p, n = hug(chest, in_front(chest, s*(.14 + .022*np.cos(np.arange(19)*pi)), y), .012)
    torso.line(CREAM, p, .045, .03, 5, n, tone=1.0)
for y in (5.2, 4.86, 4.52, 4.18):
    p, n = hug(chest, in_front(chest, 0, y).reshape(1, 3), .01)
    torso.stud(GOLD, p[0], n[0], .062, .5, 10)
# The shirt's wing collar, and the bow.
for s in (-1, 1):
    rows = []
    for t in np.linspace(0, 1, 8):
        q = pi - t*(pi - .2)
        d = A([s*sin(q), 0, -cos(q)])
        f = max(0, (t - .5)/.5)
        top = d*A([.31, 0, .31]) + A([0, 6.02 - .16*f**1.5, .04 - .05*f])
        tip = d*A([.43, 0, .43]) + A([s*.16*f**2, 5.82 - .26*f**1.3, .03 - .07*f])
        w = np.linspace(0, 1, 5)[:, None]
        rows.append((1-w)**2*top + 2*w*(1-w)*((top + tip)/2 + d*.06 + [0, .06, 0]) + w**2*tip)
    g = A(rows)
    torso.add(CREAM, slab(g if s > 0 else g[:, ::-1], .05), 1.0)
bow = torso.at((0, 5.68, -.62), pitch(.08))


def wing(p):
    """Half a bow: pinched at the knot, flaring to a soft, open end."""
    t = (p[..., 0]/.62).clip(0, 1)
    high, deep = .1 + .21*t**.8, .09 + .07*np.sin(pi*t**.7*.8)
    end = .6 + .05*np.cos(p[..., 1]*9)
    body = (((abs(p[..., 1])/high)**2.6 + (abs(p[..., 2])/deep)**2.6)**(1/2.6) - 1)*deep
    return np.maximum(body, (p[..., 0] - end)*.9)


wing = folds(wing, *[([(.02, y*.25, z*.6), (.24, y*.8, z), (.44, y, z)], .04, -.045) for y in (.11, -.1) for z in (-.15, .15)])
for s in (-1, 1):
    half = bow.at((0, 0, 0), np.diag([s, 1, 1]) @ yaw(.22) @ spin(.06))
    half.add(TEAL, nets(wing, (-.1, -.4, -.22), (.75, .42, .22), .086), lambda p: np.clip(.7 + .7*p[:, 0], 0, 1.05))
knot = folds(box((0, 0, -.03), (.13, .16, .13), .08), ([(-.04, -.14, -.17), (-.03, .14, -.17)], .025, -.02), ([(.05, -.14, -.17), (.04, .14, -.17)], .025, -.02))
bow.add(TEAL, star(knot, (0, 0, -.03), 8, 14))

# --- The catalogue apron: a flared skirt with three pockets ---
skirt = loft([(2.2, 0, 0, .98, .98, .9, 2.3), (2.6, 0, 0, .9, .86, .8, 2.3), (3.1, 0, 0, .8, .82, .66, 2.3), (3.6, 0, 0, .67, .64, .56, 2.3), (3.95, 0, 0, .61, .52, .52, 2.3)])
flat = skirt
skirt = folds(skirt, *[([hug(flat, [(x*.6, 3.7, -.6)], 0)[0][0], hug(flat, [(x, 2.9, -.8)], 0)[0][0], hug(flat, [(x*1.25, 2.2, -.95)], 0)[0][0]], .1, .06) for x in (-.72, .72)])
rows = []
for y in np.r_[np.linspace(2.28, 3.5, 6), 3.7, 3.88]:
    q = np.linspace(-2.15, 2.15, 23)
    dip = .1*np.clip((3.2 - y)/.9, 0, 1)*(abs(q)/2.15)**3
    rows.append(shoot(skirt, np.c_[0*q, y + dip, 0*q], np.c_[np.sin(q), 0*q, -np.cos(q)], 3))
g = A(rows)
probe = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
g = g if (probe*(g*[1, 0, 1])).sum() > 0 else g[:, ::-1]
torso.add(CREAM, slab(g, .06), lambda p: np.where(flat(p) < -.01, .7, .97))
skirt = inflate(skirt, .028)
q = np.linspace(-2.03, 2.03, 58)
p = shoot(skirt, np.c_[0*q, 2.38 + .1*(abs(q)/2.15)**3, 0*q], np.c_[np.sin(q), 0*q, -np.cos(q)], 3)
torso.stitches(SEAM, p, slope_of(skirt, p), .2, .13, .018)
band = shoot(blend(.03, skirt, hips), np.tile(A([0, 3.86, 0]), (33, 1)), ring_, 3) + ring_*.01
band[-1] = band[0]
torso.loop(CREAM, band, .1, .045, 8, ring_, tone=.92)
for x, color, tip, lean in ((-.45, TEAL, 3.52, .1), (0, MAGENTA, 3.62, -.03), (.45, MUSTARD, 3.5, -.1)):
    seat = in_front(skirt, x, 2.98)
    d = yaw(-x*.75)
    # A rolled catalogue, cream at the end with its pages wound inside.
    roll = torso.at(seat + d @ A([0, 0, -.09]), d @ spin(lean) @ pitch(.2))
    e = tip - 2.98
    roll.turned([(.13, .06), (.15, .1), (.15, e - .03), (.142, e)], [color]*3, 14)
    roll.turned([(.142, e), (.12, e + .012), (.105, e - .06), (.08, e - .06), (.07, e + .0), (.045, e), (.03, e - .08), (0, e - .08)], [CREAM]*7, 14, lambda p, e=e: np.where(p[:, 1] < e - .02, .55, 1.0))
    if color == TEAL:
        roll.oval(MUSTARD, (0, .28, -.135), (.07, .07, .035), lat=6, lon=10)
        t = np.linspace(0, 2*pi, 15)
        roll.loop(MUSTARD, np.c_[.115*np.cos(t), .28 + .035*np.sin(t) + .04*np.cos(t), -.152 - .02*np.sin(-t)], .01, .01, 4, Z)
    elif color == MAGENTA:
        burst(roll, CREAM, (0, .34, -.148), .1, yaw(pi), 8, .5, .02)
    else:
        for y in (.2, .3):
            t = np.linspace(-.65, .65, 11)
            roll.line(TEAL, np.c_[.155*np.sin(t), y + .02*np.sin(t*9), -.155*np.cos(t)], .017, .012, 5, np.c_[np.sin(t), 0*t, -np.cos(t)])
    pocket = torso.patch(CREAM, skirt, in_front(skirt, x*1.04, 2.76), .222, .27, .27, .3, sides=14, bend=lambda u, v: (u*(1 + .16*v), v), tone=lambda p: np.where(p[:, 1] > 3.0, .9, 1.0))
    torso.stitches(SEAM, *pocket(.045, -.01), .12, .09, .014)
# Tied behind in a floppy bow, below the jacket.
tie = torso.at((0, 3.24, .66), pitch(.12))
for s in (-1, 1):
    loop = [(0, 0, 0), (s*.22, .16, .06), (s*.46, .16, .06), (s*.5, -.02, .06), (s*.3, -.1, .08), (0, 0, .04)]
    tie.line(CREAM, smooth_path(loop, 3), .1, .035, 5, Z, tone=.97)
    tie.line(CREAM, smooth_path([(0, 0, .04), (s*.14, -.22, .1), (s*.2, -.5, .14), (s*.32, -.8, .16)], 3), .1, .03, 5, Z, tone=.93)
tie.oval(CREAM, (0, 0, .06), (.1, .1, .08), lat=6, lon=10)

# --- The jacket: checks cut away over the apron ---
coat = loft([(3.2, 0, .02, .92, .78, .78, 2.35), (3.6, 0, .01, .8, .68, .68, 2.3), (4.05, 0, 0, .72, .61, .59, 2.3), (4.5, 0, 0, .74, .62, .57, 2.3), (4.95, 0, 0, .79, .6, .56, 2.3),
             (5.25, 0, .01, .76, .53, .52, 2.3), (5.45, 0, .02, .62, .43, .46, 2.2), (5.7, 0, .03, .42, .36, .4, 2)])
flat = coat
sink = lambda pts: hug(flat, A(pts, float), 0)[0]
drape = [([(s*.7, 4.0, z), (s*.85, 3.5, z*1.4), (s*.95, 3.15, z*1.7)], .14, .06) for s in (-1, 1) for z in (.3, -.3)]
drape += [([(s*.72, 4.3, -.3), (s*.55, 4.12, -.5), (s*.35, 4.14, -.58)], .06, .035) for s in (-1, 1)]
coat = folds(coat, *[(sink(p), w, h) for p, w, h in drape])
OPEN = (A([3.2, 3.6, 4.0, 4.4, 5.0, 5.4, 5.7]), A([.72, .6, .47, .36, .34, .32, .28]))
COLS = 25
rows = []
for y in np.linspace(3.25, 5.59, 14):
    x0 = np.interp(y, *OPEN)
    q0 = np.arctan2(x0, -in_front(flat, x0, y)[2])
    q = q0 + (2*pi - 2*q0)*np.linspace(0, 1, COLS)
    # The front corners are cut round, and a vent opens behind.
    lift = .16*np.clip((3.75 - y)/.5, 0, 1)*np.exp(-(np.minimum(q - q0, 2*pi - q0 - q)/.22)**2)
    rows.append(shoot(coat, np.c_[0*q, y + lift, 0*q], np.c_[np.sin(q), 0*q, -np.cos(q)], 3))
g = A(rows)
probe = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
turned = (probe*(g*[1, 0, 1])).sum() < 0
g = g[:, ::-1] if turned else g


def weave(i, k):
    """Checks on the face of the cloth, two rows by two columns; plain inside."""
    if not 1 <= k <= COLS - 1:
        return MUSTARD if k in (0, COLS) else MAGENTA
    return MUSTARD if (max(i - 1, 0)//2 + (k - 1)//2) % 2 else MAGENTA


checked(torso, slab(g, .08), 2*COLS + 2, weave, lambda p: np.where(flat(p) < -.04, .55, .88 + np.clip(3*flat(p), -.08, .16)))
coat = inflate(coat, .04)
y = np.linspace(4.5, 3.3, 9)
for s in (-1, 1):
    # The edge of the opening, piped in magenta.
    y = np.linspace(4.6, 3.5, 12)
    p, n = hug(flat, in_front(flat, s*np.interp(y, *OPEN), y), .0)
    torso.line(MAGENTA, p, .035, .05, 6, n)
    pocket = torso.patch(MUSTARD, coat, hug(coat, [(s*.78, 3.78, -.42)])[0][0], .19, .1, .05, .35, up=Y)
    torso.stitches(CREAM, *pocket(.03, -.004), .07, .05, .011)
    p, n = hug(coat, [(s*.78, 3.75, -.42)], .05)
    torso.stud(GOLD, p[0], n[0], .05, .5, 10)
    # The turned collar.
    rows = []
    for t in np.linspace(0, 1, 10):
        q = pi - t*(pi - .66)
        d = A([s*sin(q), 0, -cos(q)])
        f = max(0, (t - .5)/.5)
        top = d*A([.4, 0, .4]) + A([0, 5.92 - .22*f**1.5, .05 - .06*f])
        tip = d*A([.62, 0, .6]) + A([s*.1*f, 5.6 - .1*f, .04 - .08*f])
        roll = d*A([.52, 0, .52]) + A([0, 6.0 - .2*f**1.5, .05 - .08*f])
        w = np.linspace(0, 1, 6)[:, None]
        rows.append((1-w)**2*top + 2*w*(1-w)*roll + w**2*tip)
    g = A(rows)
    torso.add(MAGENTA, slab(g if s > 0 else g[:, ::-1], .08), 1.0)
    # Broad lapels.
    rows = []
    for t in np.linspace(0, 1, 9):
        y = 5.54 - 1.05*t
        x0 = np.interp(y, *OPEN) - .03
        w = np.interp(t, [0, .1, .16, .3, .7, 1], [.16, .22, .36, .35, .2, .05])
        up = np.linspace(0, 1, 5)
        p, _ = hug(flat, in_front(flat, s*(x0 + w*up), y + .1*up*(t > .12)), .085 - .03*t)
        rows.append(p if s > 0 else p[::-1])
    torso.add(MAGENTA, slab(A(rows)[::-1], .07), 1.0)

# --- Legs: slim striped trousers, turned up over the boots ---
for name, s in (("leg_l", -1), ("leg_r", 1)):
    leg = c.part(name, rot=np.diag([s, 1, 1]))
    cloth = chain([(.42, 3.3, 0), (.44, 2.2, -.03), (.46, 1.6, 0), (.47, .9, .02)], [.31, .325, .3, .33])
    cloth = folds(cloth, ([(.15, 1.3, -.22), (.47, 1.2, -.34), (.75, 1.32, -.2)], .06, .05), ([(.2, 1.42, .25), (.47, 1.34, .34), (.75, 1.45, .2)], .06, .045),
                  ([(.15, 2.26, .2), (.45, 2.16, .33), (.75, 2.26, .2)], .06, .035))
    ys = np.r_[1.1, np.linspace(1.25, 3.0, 10), 3.25, 3.42, 3.52]
    leg.add(PANTS, upright(cloth, ys, 18, x=([.9, 1.6, 2.2, 3.3], [.47, .46, .44, .42])))
    for q in np.arange(7)*pi/3.5 + .2:
        y = np.linspace(1.2, 3.3, 8)
        x = np.interp(y, [.9, 1.6, 2.2, 3.3], [.47, .46, .44, .42])
        p = shoot(cloth, np.c_[x, y, 0*y], A([sin(q), 0, -cos(q)]), 2)
        leg.line(STRIPE, p, .028, .008, 4, slope_of(cloth, p))
    hem = A([.47, 1.12, .02]) + ring_[::2]*A([.4, 0, .41]) + .015*np.sin(3*a_[::2])[:, None]*Y
    leg.loop(ROLL, hem, .15, .075, 8, ring_[::2], tone=lambda p: 1 - .16*(p[:, 1] < 1.04))
    foot = leg.at((.5, 0, .06), yaw(-.16))
    shape = boot(foot, BOOT, SOLE, 1.0, .78, .84, .35, 10, toe=.86)
    t = np.linspace(-1, 1, 13)
    cap, n = hug(shape, np.c_[.43*t, .55 - .26*t**2, -.62 + .26*t**2], .004)
    foot.line(BOOT, cap, .022, .02, 5, n, tone=.8)
    for y, z in ((.58, -.5), (.7, -.4), (.83, -.32)):
        p, n = hug(shape, [(-.2, y - .03, z), (-.08, y + .03, z - .02), (.08, y + .03, z - .02), (.2, y - .03, z)], .02)
        foot.line(CREAM, p, .03, .025, 6, n)
        for k in (0, -1):
            foot.stud(GOLD, p[k], n[k], .045, .6, 8)


# --- Arms ---
def sleeve(arm, elbow, wrist, twist=0.0):
    d1, d2 = unit(elbow - SHOULDER), unit(wrist - elbow)
    end = elbow + d2*(np.linalg.norm(wrist - elbow) - .34)
    cloth = blend(.1, chain([SHOULDER - d1*.04, elbow], [.3, .29]), chain([elbow, end], [.29, .3]))
    inner = unit(d2 - d1)
    side = unit(np.cross(d1, d2))
    cloth = folds(cloth, *[([elbow + inner*.26 + side*.2 + d1*k, elbow + inner*.3 + d1*k*.6, elbow + inner*.26 - side*.2 + d1*k], .05, .04) for k in (-.16, .02)],
                  ([elbow - inner*.24 + side*.2 - d1*.2, elbow - inner*.32 - d1*.12, elbow - inner*.24 - side*.2 - d1*.2], .06, .04),
                  ([SHOULDER + d1*.5 + side*.22, SHOULDER + d1*.42 - inner*.28, SHOULDER + d1*.5 - side*.22], .06, .035))
    bend = np.arccos(np.clip(d1 @ d2, -1, 1))
    out = unit(-inner)
    turn = [elbow - out*.02 + .12*(d2*np.sin(q) - d1*np.cos(q)) for q in np.linspace(.35, 1.2, 3)]
    axis = [SHOULDER - d1*k for k in (.3, .26, .17, .04)] + [SHOULDER + (elbow - SHOULDER)*k for k in (.14, .28, .42, .56, .7, .83)] + turn + [elbow + (end - elbow)*k for k in (.36, .52, .68, .84, 1)]
    shape = wrap(cloth, axis, 18, 2.0)
    checked(arm, shape, 18, lambda i, j: MUSTARD if (i//2 + j//3) % 2 else MAGENTA)
    across = unit(np.cross(d2, Z if abs(d2[2]) < .8 else Y))
    k = arm.at(end, np.column_stack([across, d2, np.cross(across, d2)]) @ yaw(twist))
    prof = [(.27, -.02), (.34, -.09), (.375, -.05), (.4, .1), (.415, .24), (.39, .3), (.33, .27), (.28, .14), (.2, .0)]
    k.add(CREAM, skin(A([hoop[:-1:2]*r + y*Y for r, y in prof])), np.repeat(A([.8, .95, 1, 1, 1, 1, .8, .55, .45]), 16))
    k.stitches(SEAM, hoop*.41 + [0, .2, 0], hoop, .09, .07, .012)
    k.stud(GOLD, (.39, .07, 0), X, .062, .5, 10)
    return end, d2


# His right hand holds up the goods.
arm = c.part("arm_r")
elbow, wrist = A([1.44, 4.54, -.08]), A([1.9, 5.24, -.42])
end, d = sleeve(arm, elbow, wrist, .6)
F = unit(A([.42, .1, -.9]))
hand = open_hand(.92, .06, 1.0, .9).placed(wrist, pointing(F, (0, 1, .1)))
bare = blend(.1, chain([end, wrist + F*.05], [.2, .175]), hand)
arm.add(SKIN, nets(bare, (1.3, 4.7, -1.75), (2.85, 5.7, .25), .083), lambda p, h=hand: 1 - (1 - h.tone(p))*.8)
FLOOR = 5.34
goods = c.part("arm_r__StarredBox", (2.16, FLOOR + .1, -.95), yaw(.24) @ spin(-.03))
H = A([.6, .43, .42])
goods.block(MAGENTA, (0, H[1], 0), H, .1, lat=6, lon=20)
goods.block(MAGENTA, (0, 2*H[1] - .04, 0), (.635, .125, .455), .12, lat=6, lon=20, tone=.9)
wall = lambda out, up=Y: np.column_stack([np.cross(up, out), up, out])
burst(goods, CREAM, (0, .4, -H[2] - .002), .33, wall(-Z), 8, .5)
burst(goods, CREAM, (H[0] + .002, .4, 0), .28, wall(X), 8, .5)
burst(goods, CREAM, (-H[0] - .002, .4, 0), .28, wall(-X), 8, .5)
burst(goods, CREAM, (0, .4, H[2] + .002), .33, wall(Z), 8, .5)
for x in (-1, 1):
    for z in (-1, 1):
        goods.block(MUSTARD, (x*(H[0] - .075), .075, z*(H[2] - .075)), (.09, .09, .09), .2, lat=4, lon=8)
        goods.block(MUSTARD, (x*(.635 - .07), 2*H[1] + .005, z*(.455 - .07)), (.085, .1, .085), .2, lat=4, lon=8)
top = 2*H[1] + .09
goods.line(CREAM, [(0, top - .25, -.468), (0, top - .05, -.468), (0, top, -.43), (0, top + .002, 0), (0, top, .43), (0, top - .05, .468), (0, top - .25, .468)], .1, .02, 6,
           [(0, 0, -1), (0, .3, -1), (0, 1, -.6), (0, 1, 0), (0, 1, .6), (0, .3, 1), (0, 0, 1)])

# The left one presents them.
arm = c.part("arm_l", rot=MIRROR)
elbow, wrist = A([1.34, 4.42, -.3]), A([.72, 4.5, -1.08])
end, d = sleeve(arm, elbow, wrist, 2.4)
F = unit(A([-.86, .32, -.3]))
hand = open_hand(.9, .1, 1.05, .9).placed(wrist, pointing(F, (.3, .8, -.45)))
bare = blend(.1, chain([end, wrist + F*.05], [.2, .175]), hand)
arm.add(SKIN, nets(bare, (-.5, 4.0, -1.9), (1.2, 5.3, -.55), .083), lambda p, h=hand: 1 - (1 - h.tone(p))*.8)

if __name__ == "__main__":
    bake(c)
    write(c)
