"""Captain Ondine Quill, a tall, calm surveyor. Run python tools/voxgen/cast464_ondine.py."""
from cast464_kit import *

SKIN, LIP, INK, WHITE, IRIS = "#A96239", "#6E3022", "#20120F", "#F4ECE2", "#4F2A18"
HAIR, BROW = "#4E2D28", "#3A201B"
NAVY, CLOTH, CREAM, SHIRT = "#1C2860", "#1A2452", "#DCC49C", "#E8D9BF"
GOLD, BELT, BOOT, SOLE = "#C48C34", "#5E3524", "#74412B", "#40241A"
PAPER, PRINT = "#E0C48E", "#3F434F"
YELLOW, WOOD, LEAD = "#D9962C", "#DDB483", "#2B2628"

SHOULDER = A([.66, 5.86, 0])
NECK = (0, 6.5, .03)
c = Cast("ondine", {"torso": (0, 3.6, 0), "head": NECK, "eyes": NECK, "eyes_shut": NECK,
                    "arm_l": SHOULDER*[-1, 1, 1], "arm_r": SHOULDER, "leg_l": (-.48, 2.3, 0), "leg_r": (.48, 2.3, 0)})
c.rough.update({GOLD: .3, INK: .2, IRIS: .25, WHITE: .35, SKIN: .62, HAIR: .5, NAVY: .85, CLOTH: .9, CREAM: .85, SHIRT: .9, BOOT: .5, BELT: .5, PAPER: .9, YELLOW: .45})
c.metal.update({GOLD: .35})
a_ = np.linspace(0, 2*pi, 33)
ring_ = np.c_[np.sin(a_), 0*a_, -np.cos(a_)]


def front(f, s, pts, lift=.012):
    pts = A(pts, float)
    return hug(f, in_front(f, s*pts[:, 0], pts[:, 1]), lift)


# --- Face ---
skull = blend(.3, ell((0, 7.66, .05), (.98, .96, .95)), ell((0, 7.14, -.12), (.82, .5, .78)))
face = blend(.24, skull, ell((0, 6.8, -.42), (.36, .25, .36)), ell((.42, 7.05, -.52), (.32, .27, .3)), ell((-.42, 7.05, -.52), (.32, .27, .3)))
NZ = in_front(face, 0, 7.17)


def soft(p, x, y, w, h):
    return np.exp(-((abs(p[:, 0]) - x)/w)**2 - ((p[:, 1] - y)/h)**2) * (p[:, 2] < 0)


def complexion(p):
    rosy = (.42*soft(p, .56, 7.08, .22, .14) + .32*np.exp(-((p - NZ)**2).sum(-1)/.03))[:, None]
    lids = (.22*soft(p, .39, 7.53, .2, .07))[:, None]
    return 1 - rosy*A([-.12, .3, .3]) - lids*A([.5, .8, .8])


head = c.part("head")
head.add(SKIN, star(face, (0, 7.2, -.1), 19, 30, front=-.42), complexion)
nose = blend(.06, ell(NZ + [0, 0, .0], (.11, .095, .125)), ell(NZ + [.105, -.03, .04], (.065, .058, .085)), ell(NZ + [-.105, -.03, .04], (.065, .058, .085)))
head.add(SKIN, star(nose, NZ, 8, 14), complexion)
for s in (-1, 1):
    ear(head, SKIN, s, (s*1.0, 7.12, .08), .74)
    brow = resample(in_front(skull, s*A([.13, .24, .4, .54, .62]), A([7.77, 7.82, 7.835, 7.785, 7.69])) + [0, 0, -.025], 13)
    head.lock(BROW, brow, .066, .6, -Z, 13, .1, ((0, .08, .4, .8, 1), (.55, .95, 1, .6, .12)), .95, 3, 9)

eyes, shut = c.part("eyes"), c.part("eyes_shut")
EY = 7.37
for s in (-1, 1):
    # Almond eyes under calm, heavy lids.
    def almond(a, s=s):
        x, y = np.cos(a), np.sin(a)
        return x, np.where(y > 0, .74*abs(y)**.8, -.86*abs(y)**1.1) + .16*s*x
    eyes.decal(WHITE, face, s*.39, EY, .205, .155, .012, outline=almond, sides=26, dome=.02)

    def under(top):
        return lambda a: (np.cos(a), np.minimum(np.sin(a), top))
    on = lambda k: (lambda p: face(p) - k)
    eyes.decal(IRIS, on(.026), s*.38, EY + .005, .128, .14, .012, outline=under(.72), sides=24, dome=.012)
    eyes.decal(INK, on(.042), s*.38, EY + .008, .076, .088, .01, sides=16, dome=.004)
    eyes.decal("#FFFFFF", on(.058), s*.38 - .04, EY + .055, .034, .038, .012, sides=10, dome=.006)
    lash, n = front(face, s, resample(A([(.185, EY - .01, 0), (.25, EY + .085, 0), (.38, EY + .125, 0), (.5, EY + .1, 0), (.585, EY + .045, 0), (.68, EY + .1, 0)]), 15), .03)
    eyes.line(INK, lash, np.interp(np.linspace(0, 1, 15), [0, .2, .5, .8, 1], [.012, .032, .04, .045, .006]), .035, 6, n)
    crease, n = front(face, s, [(.24, EY + .16), (.32, EY + .2), (.42, EY + .205), (.53, EY + .165)], .0)
    head.line(SKIN, crease, [.006, .013, .013, .006], .012, 5, n, tone=.6)
    lid, n = front(face, s, resample(A([(.18, EY + .0, 0), (.27, EY - .065, 0), (.38, EY - .09, 0), (.5, EY - .06, 0), (.6, EY + .01, 0), (.68, EY + .05, 0)]), 13), .012)
    shut.line(INK, lid, np.interp(np.linspace(0, 1, 13), [0, .2, .8, 1], [.012, .03, .036, .006]), .028, 6, n)

t = np.linspace(-1, 1, 17)
mouth, n = hug(face, in_front(face, .27*t, 6.86 + .1*abs(t)**2.2), .004)
head.line(LIP, mouth, .027*(1.05 - .7*t**4), .02, 6, n)
lower, n = hug(face, in_front(face, .1*t[::4], 6.79 + .012*t[::4]**2), -.002)
head.line(SKIN, lower, [.004, .014, .018, .014, .004], .012, 5, n, tone=A([.74, .62, .6]))

# --- Hair: swept up from a middle parting into a wound bun ---
crown, size = A([0, 7.74, .24]), A([1.05, .9, .97])
cap = blend(.18, ell(crown, size), ell((0, 7.25, .46), (.84, .62, .68)))
head.add(HAIR, star(cap, crown, 11, 22), .7)
KNOT = A([0, 8.42, .44])
mid = A([0, 7.6, .28])
for az in np.linspace(66, 294, 13):
    q = az*pi/180
    low = A([1.02*sin(q), 7.35 - .6*max(0, -cos(q)), .3 - 1.0*cos(q)])
    first = shoot(cap, mid, unit(low - mid), 3)
    path = [first - unit(low - mid)*.04]
    goal = KNOT + A([.26*sin(q), 0, -.26*cos(q)])
    for k in (.25, .5, .75):
        d = unit(low*(1-k) + goal*k - mid)
        path.append(shoot(cap, mid, d, 3) + d*.045)
    path.append(goal + [0, .1, 0])
    head.lock(HAIR, path, .3, .42, lambda p: unit((p - mid)/size**2), 9, .13, ((0, .12, .4, .75, 1), (.45, .85, 1, .85, .6)), .82, sides=9)
out = lambda p: unit((p - A([0, 7.55, .2]))/A([1.05, 1.0, 1.0])**2)
SWEEP = ((0, .1, .35, .65, .88, 1), (.55, .85, 1, .95, .6, .15))
for s in (-1, 1):
    for pts, w in (([(.02, 8.66, .1), (.5, 8.6, .02), (.88, 8.24, .1), (1.08, 7.78, .3), (1.02, 7.36, .62)], .28),
                   ([(.02, 8.6, -.3), (.42, 8.5, -.42), (.82, 8.16, -.36), (1.06, 7.72, -.08), (1.07, 7.32, .24)], .28),
                   ([(.0, 8.4, -.62), (.3, 8.27, -.84), (.62, 7.99, -.82), (.9, 7.64, -.56), (1.06, 7.32, -.2)], .32)):
        head.lock(HAIR, A(pts)*[s, 1, 1], w, .48, out, 11, .15, SWEEP, .8, sides=10)
    head.lock(HAIR, [(s*.9, 7.72, -.46), (s*.94, 7.25, -.6), (s*.86, 6.88, -.64), (s*.88, 6.62, -.62), (s*1.0, 6.48, -.56)], .105, .6, unit(A([s*.6, 0, -1])), 12, .1,
              ((0, .25, .5, .8, 1), (.5, 1, .95, .6, .05)), .9, sides=8)
# The forelock rolls over at the parting.
head.lock(HAIR, [(-.16, 8.6, -.2), (-.16, 8.72, -.5), (.02, 8.72, -.82), (.24, 8.55, -1.0), (.29, 8.36, -1.04), (.17, 8.23, -1.04), (.0, 8.21, -1.03), (-.1, 8.28, -1.0)], .25, .5, lambda p: unit(p - A([.05, 8.35, -.6])), 14, .16,
          ((0, .15, .4, .7, .9, 1), (.6, .9, 1, .85, .55, .15)), .8, sides=10)
head.lock(HAIR, [(.1, 8.6, -.35), (-.12, 8.66, -.66), (-.27, 8.5, -.88), (-.27, 8.3, -.95), (-.14, 8.17, -.98), (.0, 8.13, -.99)], .23, .5, lambda p: unit(p - A([-.05, 8.3, -.5])), 11, .16,
          ((0, .15, .45, .8, 1), (.6, .9, 1, .6, .1)), .8, sides=10)
head.oval(HAIR, (.1, 8.4, -.93), (.17, .17, .13), lat=5, lon=10)
bun = head.at(KNOT + A([.0, .22, .06]), rotation_to(unit(A([.02, .95, .28]))))
lat = np.linspace(-pi/2, pi/2, 13)
az = np.arange(48)*2*pi/48
groove = (.5 + .5*np.cos(8*(az[None] + .7*np.sin(lat)[:, None])))**3 * np.cos(lat)[:, None]**.5
r = 1 - .15*groove
g = np.stack([.7*r*np.cos(lat)[:, None]*np.cos(az), .43*r*np.sin(lat)[:, None], .7*r*np.cos(lat)[:, None]*np.sin(az)], -1)
pos, nor, idx = skin(g)
bun.add(HAIR, (pos, nor, idx), (1.05 - .5*groove).reshape(-1))
hoop = np.c_[np.cos(a_), 0*a_, np.sin(a_)]
bun.loop(HAIR, hoop*.5 + [0, -.3, 0] + np.c_[0*a_, .02*np.sin(3*a_), 0*a_], .1, .1, 8, hoop, tone=lambda p: 1.02 - .22*(np.cos(np.arctan2(p[:, 2], p[:, 0])*10 + p[:, 1]*30) > .5))

# A pencil behind each ear.
pencils = c.part("head__Pencils")
for s in (-1, 1):
    p = pencils.at((s*.98, 7.38, .02), rotation_to(unit(A([s*.84, .36, .4]))))
    p.turned([(.0, -.42), (.098, -.42), (.098, .28), (.045, .46), (.0, .55)], [YELLOW, YELLOW, WOOD, LEAD], 6)

# --- Her coat: a fitted double-breasted front, and long open skirts ---
torso = c.part("torso")
bodice = loft([(3.5, 0, 0, .62, .68, .56, 2.5), (4.2, 0, 0, .57, .57, .5, 2.4), (4.7, 0, 0, .52, .47, .44, 2.3), (4.97, 0, 0, .5, .43, .41, 2.3), (5.35, 0, 0, .56, .49, .45, 2.3),
               (5.7, 0, 0, .63, .5, .46, 2.3), (5.98, 0, .01, .62, .42, .42, 2.3), (6.16, 0, .02, .5, .35, .37, 2.1), (6.34, 0, .03, .33, .3, .32, 2)])
bodice = folds(bodice, *[([(s*.55, 5.12, -.2), (s*.35, 5.16, -.42), (s*.12, 5.13, -.45)], .05, .025) for s in (-1, 1)],
               *[([(s*.56, 5.5, -.15), (s*.42, 5.62, -.42), (s*.3, 5.8, -.46)], .06, .025) for s in (-1, 1)])
torso.add(NAVY, upright(bodice, np.r_[3.5, 3.56, np.linspace(3.8, 6.3, 13)], 30), lambda p: .92 + .1*np.clip((p[:, 1] - 3.8)/2, 0, 1))
hem = shoot(bodice, np.tile(A([0, 3.52, 0]), (33, 1)), ring_, 3)
hem[-1] = hem[0]
torso.loop(NAVY, hem, .035, .03, 6, ring_)
torso.add(SKIN, upright(chain([(0, 6.0, .03), (0, 7.0, .02)], .25), np.linspace(6.1, 6.9, 5), 16), A([.94, .84, .82]))
# Shaping seams, and the edge where the front laps over.
for s in (-1, 1):
    p, n = front(bodice, s, resample(A([(.52, 5.95, 0), (.47, 5.55, 0), (.38, 5.1, 0), (.4, 4.6, 0), (.47, 4.0, 0), (.5, 3.55, 0)]), 16), .0)
    torso.line(NAVY, p, .014, .012, 4, n, tone=.62)
p, n = front(bodice, 1, resample(A([(-.02, 5.86, 0), (-.03, 5.3, 0), (-.03, 4.6, 0), (-.03, 3.55, 0)]), 14), .0)
torso.line(NAVY, p, .018, .016, 5, n, tone=.66)
for y, x in ((5.72, .27), (5.36, .215), (4.55, .21), (4.05, .24)):
    for s in (-1, 1):
        p, n = front(bodice, s, [(x, y)], .0)
        torso.stud(GOLD, p[0], n[0], .115, .55, 14)
# The open shirt and its collar inside the great cream collar.
rows = []
for y in np.linspace(6.34, 5.8, 7):
    w = np.interp(y, [5.8, 6.1, 6.34], [.015, .2, .3])
    p, _ = hug(bodice, in_front(bodice, np.linspace(-w, w, 7), np.full(7, y)), .03)
    rows.append(p)
torso.add(SHIRT, slab(A(rows)[:, ::-1], .03), .86)
torso.add(SHIRT, upright(chain([(0, 6.1, .03), (0, 6.5, .03)], .31), A([6.12, 6.3, 6.44]), 18), .9)


def collar(color, neck, reach, high, drop, low, close, thick, wide=0.0):
    """A turned collar on both sides: from the nape round to its front points."""
    for s in (-1, 1):
        rows = []
        for t in np.linspace(0, 1, 11):
            q = pi - t*(pi - close)
            d = A([s*sin(q), 0, -cos(q)])
            f = max(0, (t - .45)/.55)
            side = np.exp(-((t - .62)/.2)**2)
            top = d*A([neck, 0, neck*.96]) + A([0, high - drop*f**1.4, .03 - .1*f])
            tip = d*A([reach + wide*side, 0, reach*.92]) + A([0, high - .32 - (low - .32)*f**1.2 + .03*side, .04 - .08*f])
            roll = (top + tip)/2 + d*.05 + [0, .11, 0]
            w = np.linspace(0, 1, 6)[:, None]
            rows.append((1-w)**2*top + 2*w*(1-w)*roll + w**2*tip)
        g = A(rows)
        torso.add(color, slab(g if s > 0 else g[:, ::-1], thick), 1.02)


collar(SHIRT, .29, .4, 6.62, .36, .62, .2, .035)
collar(CREAM, .35, .64, 6.62, .44, .74, .36, .07, .1)

coat = loft([(1.95, 0, .02, 1.36, 1.54, 1.6, 2.4), (2.4, 0, .02, 1.27, 1.45, 1.52, 2.35), (2.8, 0, .01, 1.15, 1.26, 1.33, 2.3), (3.2, 0, 0, 1.02, 1.03, 1.08, 2.25), (3.6, 0, 0, .9, .84, .87, 2.25), (4.1, 0, 0, .75, .67, .67, 2.25),
             (4.5, 0, 0, .62, .54, .53, 2.3), (4.85, 0, 0, .535, .455, .445, 2.3), (5.05, 0, 0, .52, .45, .44, 2.3)])
flat = coat
sink = lambda pts: hug(flat, A(pts, float), 0)[0]
drape = [([(s*.55, 4.6, z), (s*.95, 3.4, z*2.2), (s*1.32, 1.95, z*3.2)], .15, .09) for s in (-1, 1) for z in (.28, -.2)]
drape += [([(x, 4.6, .5), (x*2, 3.4, 1.0), (x*3, 1.95, 1.5)], .15, .09) for x in (-.24, .24)]
coat = folds(coat, *[(sink(p), w, h) for p, w, h in drape])
OPEN = (A([1.95, 2.6, 3.6, 4.2, 4.6, 5.0]), A([.6, .55, .46, .38, .33, .32]))
rows = []
for y in A([1.95, 2.08, 2.45, 2.85, 3.2, 3.55, 3.9, 4.2, 4.5, 4.75, 4.95]):
    x0 = np.interp(y, *OPEN)
    q0 = np.arctan2(x0, -in_front(flat, x0, y)[2])
    q = q0 + (2*pi - 2*q0)*np.linspace(0, 1, 36)
    d = np.c_[np.sin(q), 0*q, -np.cos(q)]
    rows.append(shoot(coat, np.c_[0*q, y + 0*q, 0*q], d, 3))
g = A(rows)
probe = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
g = g if (probe*(g*[1, 0, 1])).sum() > 0 else g[:, ::-1]
torso.add(NAVY, slab(g, .09), lambda p: np.where(flat(p) < -.05, .6, .86 + np.clip(3*flat(p), -.08, .22)))
coat = inflate(coat, .036)
for s in (-1, 1):
    # Cream piping down the front edges.
    y = np.linspace(4.62, 1.97, 18)
    p = in_front(flat, s*np.interp(y, *OPEN), y)
    n = slope_of(flat, p)
    torso.line(CREAM, p + n*.02 + A([-s*.035, 0, 0]), .03, .042, 6, n)
    flap = torso.patch(NAVY, coat, in_front(coat, s*.56, 4.36), .2, .13, .06, .35, up=Y + A([s*.12, 0, 0]), tone=1.08)
    torso.line(NAVY, *(lambda e: (e[0], .012, .01, 4, e[1]))(flap(.035, -.002)), tone=.7)
y = np.linspace(4.7, 2.0, 13)
p = shoot(coat, np.c_[0*y, y, 0*y], np.tile(Z, (13, 1)), 3)
torso.line(NAVY, p, .02, .012, 5, slope_of(coat, p), tone=.6)
for s in (-1, 1):
    p, n = hug(coat, [(s*.2, 4.66, .6)], .0)
    torso.stud(GOLD, p[0], n[0], .08, .5, 10)
belted = blend(.03, inflate(bodice, .0), coat)
belt = shoot(belted, np.tile(A([0, 4.95, 0]), (33, 1)), ring_, 3) + ring_*.03
belt[-1] = belt[0]
torso.loop(BELT, belt, .125, .05, 8, ring_)
torso.buckle(GOLD, (0, 4.95, belt[0, 2] - .05), .44, .36, .042, yaw(pi))
x = A([.3, .36, .42])
k = shoot(belted, np.tile(A([0, 4.95, 0]), (3, 1)), unit(np.c_[x, 0*x, -.45 + 0*x]), 3)
torso.line(BELT, [k[1] + unit(k[1]*[1, 0, 1])*.075 + [0, v, 0] for v in (-.15, 0, .15)], .04, .025, 6, unit(k[1]*[1, 0, 1]), tone=1.25)
# The thighs stay with her, deep enough in the legs for her hops of joy.
for s in (-1, 1):
    thigh = chain([(s*.49, 1.95, 0), (s*.46, 2.6, 0), (s*.3, 3.8, 0)], [.31, .37, .37])
    torso.add(CLOTH, upright(thigh, A([1.82, 2.1, 2.5, 2.9, 3.3, 3.7]), 16, x=([1.95, 2.6, 3.8], [s*.49, s*.46, s*.3])))

# --- Legs: full breeches in tall cuffed boots ---
for name, s in (("leg_l", -1), ("leg_r", 1)):
    leg = c.part(name, rot=np.diag([s, 1, 1]))
    cloth = loft([(1.62, .5, 0, .3, .3, .3, 2), (1.8, .5, 0, .39, .4, .4, 2), (1.95, .49, 0, .42, .43, .42, 2.1), (2.12, .48, 0, .4, .4, .4, 2.1), (2.26, .48, 0, .35, .33, .33, 2.1), (2.33, .48, 0, .27, .25, .25, 2)])
    cloth = folds(cloth, ([(.12, 1.95, -.3), (.42, 1.85, -.45), (.85, 1.97, -.25)], .06, .05),
                  ([(.12, 1.95, .3), (.42, 1.86, .45), (.85, 1.97, .25)], .06, .05))
    leg.add(CLOTH, upright(cloth, np.r_[np.linspace(1.7, 2.2, 7), 2.28, 2.325], 20, x=([1.62, 1.95, 2.33], [.5, .49, .48])))
    foot = leg.at((.52, 0, .05), yaw(-.16))
    shape = boot(foot, BOOT, SOLE, .8, .74, .76, .33, lugs=False, toe=.84)
    shaft = chain([(0, .6, .1), (0, 1.0, .06), (0, 1.55, -.03)], [.318, .315, .35])
    shaft = folds(shaft, ([(-.3, .95, -.12), (0, .86, -.28), (.3, .95, -.12)], .05, .035), ([(-.3, .95, .25), (0, .88, .4), (.3, .95, .25)], .05, .03))
    foot.add(BOOT, upright(shaft, np.linspace(.68, 1.5, 9), 20, z=([.6, 1.0, 1.55], [.1, .06, -.03])))
    lip = foot.at((0, 1.6, -.04))
    lip.add(BOOT, rings(*lathe([(.33, -.16), (.38, -.2), (.415, -.17), (.415, -.1), (.425, .12), (.405, .19), (.36, .2), (.3, .16)], 22)), 1.12)
    lip.stitches(BELT, hoop*.41 + [0, -.1, 0], hoop, .09, .07, .012)

# --- Sleeves with deep cream cuffs, and bare hands ---


def cuff(pen, at, d, turn=0.0):
    across = unit(np.cross(d, Z))
    across, fore = cos(turn)*across + sin(turn)*np.cross(across, d), None
    k = pen.at(at, np.column_stack([across, d, np.cross(across, d)]))
    prof = [(.27, .2), (.33, .27), (.375, .24), (.375, .12), (.355, -.12), (.35, -.21), (.32, -.255), (.27, -.22), (.24, -.05), (.2, .1)]
    k.add(CREAM, skin(A([hoop[:-1:2]*r + y*Y for r, y in prof])), np.repeat(A([.85, 1, 1.03, 1.03, 1.02, 1, .85, .6, .5, .4]), 16))
    k.line(CREAM, [(0.0, .23, -.38), (0.0, 0, -.368), (0.0, -.22, -.352)], .016, .014, 5, -Z, tone=.72)
    k.stud(GOLD, (.36*cos(.62), .02, -.36*sin(.62)), unit(A([cos(.62), 0, -sin(.62)])), .095, .55, 12)


arm = c.part("arm_r")
end = A([1.12, 4.42, -.04])
d = unit(end - SHOULDER)
across = unit(np.cross(d, Z))
cloth = chain([SHOULDER - d*.04, SHOULDER + d*.6, end], [.285, .265, .29])
bend = [([SHOULDER + d*k + across*.26 - Z*.15, SHOULDER + d*(k + .1) - Z*.28, SHOULDER + d*k - across*.26 - Z*.15], .06, .045) for k in (.6, .84)]
bend += [([SHOULDER + d*k + across*.26 + Z*.15, SHOULDER + d*(k - .08) + Z*.28, SHOULDER + d*k - across*.26 + Z*.15], .06, .045) for k in (.66, .9)]
arm.add(NAVY, wrap(folds(cloth, *bend), [SHOULDER - d*k for k in (.29, .25, .17, .06)] + [SHOULDER + (end - SHOULDER)*k for k in np.linspace(.08, 1, 10)], 18, 2.0))
cuff(arm, end, d)
wrist = end + d*.36
hand = open_hand(.84, .24, .95, 1.05).placed(wrist, spin(.04) @ yaw(.8) @ pitch(.06))
bare = blend(.08, chain([end - d*.05, wrist + d*.02], [.19, .185]), hand)
arm.add(SKIN, nets(bare, (.8, 2.9, -.8), (1.9, end[1] - .02, .6), .064), lambda p: 1 - (1 - hand.tone(p))*.8)

def clasp(roll):
    """Four fingers and a thumb closed smoothly around a wide roll that stands along Y."""
    q = np.linspace(.15, -2.75, 12)
    digits = []
    for i, y in enumerate((.275, .095, -.085, -.255)):
        far = roll + .085 - .006*i
        digits.append(chain(np.c_[far*np.cos(q), y - .015*np.linspace(0, 1, 12), far*np.sin(q)], .112*np.linspace(1.06, .88, 12)*(1 - .04*i)))
    thumb = chain([(.22, .12, .3), (.0, .26, .34), (-.2, .3, .25), (-.31, .3, .08)], [.13, .12, .11, .095])
    return Hand(blend(.05, ell((.3, 0, .05), (.15, .32, .28)), *digits, thumb), digits, 1.0)


# The left arm is bent to hold a rolled star chart against her side.
arm = c.part("arm_l", rot=MIRROR)
HOLD, LEAN = A([.9, 4.9, -.84]), unit(A([.24, 1, .06]))
elbow, end = A([1.24, 5.0, .16]), A([1.26, 4.93, -.32])
d1, d2 = unit(elbow - SHOULDER), unit(end - elbow)
cloth = blend(.1, chain([SHOULDER - d1*.04, elbow], [.285, .265]), chain([elbow, end], [.265, .275]))
cloth = folds(cloth, ([elbow + [.05, .28, -.2], elbow + [-.2, .2, -.22], elbow + [-.3, .05, -.1]], .06, .045), ([elbow + [.25, .1, -.1], elbow + [.1, .28, -.14], elbow + [-.1, .3, -.16]], .06, .04),
              ([SHOULDER + d1*.5 + [.2, .1, -.2], SHOULDER + d1*.6 - Z*.27, SHOULDER + d1*.5 + [-.2, -.1, -.2]], .06, .04))
turn = [elbow + A([.02, -.0, .0]) + .1*(d2*np.sin(q) - d1*np.cos(q)) for q in np.linspace(.3, 1.3, 3)]
arm.add(NAVY, wrap(cloth, [SHOULDER - d1*k for k in (.29, .25, .17, .06)] + [SHOULDER + (elbow - SHOULDER)*k for k in (.12, .3, .45, .6, .75)] + turn + [elbow + (end - elbow)*k for k in (.5, .75, 1)], 18, 2.0))
cuff(arm, end, d2, -.5)
grasp = np.column_stack([unit(np.cross(LEAN, Z)), LEAN, np.cross(unit(np.cross(LEAN, Z)), LEAN)])
hand = clasp(.24).placed(HOLD, grasp @ yaw(.7))
bare = blend(.12, chain([end, HOLD + A([.38, -.02, .06])], [.18, .185]), hand)
arm.add(SKIN, nets(bare, (.3, 4.3, -1.5), (1.7, 5.5, -.3), .065), lambda p, h=hand: 1 - (1 - h.tone(p))*.8)
roll = c.part("arm_l__Chart", rot=MIRROR).at(HOLD, grasp)
wide = lambda y: .25 + .07*np.clip(y, 0, 2)
roll.add(PAPER, rings(*lathe([(.0, -.5), (.1, -.5), (.12, -.56), (.17, -.56), (.19, -.5), (.21, -.5), (wide(-.58) - .02, -.58), (wide(-.55), -.55), (wide(-.1), -.1), (wide(.4), .4), (wide(.9), .9), (wide(1.27), 1.27), (wide(1.3) - .015, 1.3),
                      (wide(1.3) - .05, 1.29), (.265, 1.2), (.24, 1.2), (.225, 1.27), (.185, 1.27), (.165, 1.18), (.14, 1.18), (.125, 1.24), (.09, 1.24), (.07, 1.05), (0, 1.05)], 24)),
         lambda p: np.where((np.hypot(p[:, 0], p[:, 2]) < .25) & (p[:, 1] < 1.21) & (p[:, 1] > 1), .6, 1.0))


def sky(u, y, lift=.004):
    q = u/.32
    return A([(wide(y) + lift)*sin(q), y, -(wide(y) + lift)*cos(q)])


roll.line(PAPER, [sky(.42, y, .0) for y in np.linspace(-.54, 1.27, 9)], .018, .014, 5, unit(sky(.42, 0)*[1, 0, 1]), tone=.72)
for chain_ in ([(-.2, 1.02), (.02, .9), (.2, .96)], [(-.24, .66), (-.05, .5), (.1, .62), (.27, .55)], [(-.05, .5), (-.02, .34)], [(.02, .9), (.1, .62)]):
    for a, b in zip(chain_, chain_[1:]):
        ps = [sky(a[0] + (b[0]-a[0])*k, a[1] + (b[1]-a[1])*k) for k in (0, .5, 1)]
        roll.line(PRINT, ps, .008, .005, 4, unit(ps[1]*[1, 0, 1]))
for u, y, r in ((-.2, 1.02, .03), (.02, .9, .03), (.2, .96, .03), (-.24, .66, .028), (-.05, .5, .035), (.1, .62, .03), (.27, .55, .028), (-.02, .34, .026), (.24, .76, .018), (-.14, .84, .018), (-.26, .42, .018), (.14, .4, .018), (.1, 1.1, .018)):
    roll.stud(PRINT, sky(u, y, .0), unit(sky(u, y)*[1, 0, 1]), r, .35, 6)
for q in (0, pi/3, 2*pi/3):
    roll.line(PRINT, [sky(-.06 + .06*cos(q)*k, 1.13 + .06*sin(q)*k) for k in (-1, 0, 1)], .007, .005, 4, unit(sky(-.06, 1.13)*[1, 0, 1]))

if __name__ == "__main__":
    bake(c)
    write(c)
