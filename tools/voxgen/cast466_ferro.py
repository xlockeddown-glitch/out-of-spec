"""Ferro: big, broad and laughing, brick-red overalls, a patched laundry sack on his back and a spanner in his fist."""
from cast466_kit import *

SKIN, WARM, HAIR, HAIR_LIT = "#BD7A49", "#C9482E", "#4A2C1E", "#623D28"
SHIRT, CUFF, REDS, REDS_DARK, SEAM = "#7A2A22", "#D9C6A2", "#98352A", "#6E231C", "#D49A6C"
OLIVE, OLIVE_DARK, PATCH, SACK, SACK_DARK, CORD = "#5C6239", "#3F4527", "#B0936A", "#BFA983", "#8E7852", "#B98D55"

ferro = Person("ferro", {"torso": (0, .44, 0), "head": (0, 1.0, .01), "arm_l": (-.262, .895, 0), "arm_r": (.262, .895, 0),
                         "leg_l": (-.135, .43, 0), "leg_r": (.135, .43, 0)})

SKULL = blend(.08, egg((0, 1.232, .005), (.186, .172, .170)), egg((-.086, 1.122, -.045), (.113, .096, .108)),
              egg((.086, 1.122, -.045), (.113, .096, .108)), egg((0, 1.066, -.050), (.116, .074, .104)))
FORM = blend(.06, form([(.39, .205, .160, .165), (.50, .250, .222, .200), (.62, .284, .268, .212), (.74, .284, .252, .208),
                        (.86, .258, .205, .190), (.95, .185, .150, .155), (1.02, .100, .095, .100)], 2.25, [(5, .5, .02), (3, 2, .015)]),
             limb([(-.215, .895, 0), (.215, .895, 0)], [.100, .100]))
FORM = creased(FORM, [((-.27, .80, -.08), (-.14, .74, -.23), .020, .006), ((.27, .80, -.08), (.14, .74, -.23), .020, .006),
                      ((-.26, .56, -.12), (-.10, .50, -.24), .022, -.007), ((.26, .56, -.12), (.10, .50, -.24), .022, -.007)])
WORN = grow(FORM, .013)


def head():
    neck = limb([(0, .93, .015), (0, 1.08, .012)], [.098, .100])
    head_on(ferro, SKULL, ((0, 1.158, -.176), (.036, .029, .034)), neck, SKIN, WARM, (.201, 1.150, .012, 1.05, .5), (.122, 1.118, -.12),
            (-.25, .92, -.26), (.25, 1.43, .20), tris=1250)
    front = Face.on(SKULL, (0, 1.17, 0))
    Eyes(ferro, front, .074, .040, .039, .045, iris="#4A2413", ink="#1A0D09", lash="#2A1510", lashes=0, look=(.002, 0), big=1.0, pupil=.72, line=.0052, smile=.45)
    brow(ferro, front, HAIR, [(-.034, .110), (-.064, .126), (-.100, .122), (-.128, .098)], .0175, lift=.006)
    brow(ferro, front, HAIR, [(.034, .118), (.064, .137), (.100, .134), (.130, .108)], .0175, lift=.006)
    # The laugh: a deep bowl, a band of teeth on top, a tongue at the bottom.
    t = np.linspace(0, 1, 17)
    w = .094
    top = np.c_[-w + 2 * w * t, -.048 - .013 * np.sin(pi * t) + .008 * (2 * t - 1)]
    low = np.c_[w - 2 * w * t, -.048 - .092 * np.sin(pi * t)**.70 + .008 * (1 - 2 * t)]
    mouth = np.vstack([top, low[1:-1]])
    m = A([0, -.092])
    ferro.add("head", "#4B1A16", front.inlay(mouth, .0022, .05, middle=m), "satin")
    k = np.linspace(.05, .95, 13)
    a = np.c_[-w + 2 * w * k, -.051 - .013 * np.sin(pi * k) + .008 * (2 * k - 1)]
    b = np.c_[a[::-1, 0] * .985, a[::-1, 1] - .004 - .024 * np.sin(pi * k)**.6]
    ferro.add("head", "#FFF8EA", front.inlay(np.vstack([a, b[1:-1]]), .0062, .10, bulge=.0018), "gloss")
    ferro.add("head", "#D8605A", front.inlay(oval((.004, -.120), .048, .017, 14, .03), .0056, .22, bulge=.003), "satin")
    ferro.add("head", "#9C4A2C", front.line(low[1:-1], .0046 * np.sin(np.linspace(.3, pi - .3, 15)), .0012, 6), "skin")
    for s in (-1, 1):
        q = A([s * (w + .004), -.046 + .008 * s])
        ferro.add("head", "#8A3E24", front.line([q + [-s * .004, .012], q + [s * .007, .003], q + [s * .006, -.013]], A([.0012, .0040, .0012]), .0008, 5), "skin")


def hair():
    c, r = A([0, 1.250, .030]), A([.194, .180, .178])
    cap = cut(.02, egg(c, r), egg((0, 1.150, -.21), (.180, .185, .175)))
    ferro.add("head", HAIR, skin(cap, (-.23, 1.0, -.20), (.23, 1.46, .24), .0135, 280), "satin")

    def bare(p):
        return p[1] < 1.17 or (p[2] < .035 and p[1] < 1.33) or (p[2] < -.09 and p[1] < 1.40)
    mop(ferro, [HAIR, HAIR_LIT, HAIR], c, r, [(-.30, 11, .3), (.06, 12, .1), (.40, 11, .4), (.70, 9, .2), (.92, 5, .9)], bare, .118, .052, .40, .62, .45, 5, groove=.11, steps=2, sides=5)
    # Up off the brow by hand: two that fall over it, the rest thrown up and out.
    up = [((-.030, 1.392, -.105), (-.075, 1.385, -.185), (-.118, 1.345, -.196), (-.140, 1.330, -.205), .046),
          ((.020, 1.400, -.105), (.010, 1.408, -.190), (-.020, 1.362, -.218), (-.016, 1.318, -.222), .044),
          ((.050, 1.395, -.100), (.085, 1.415, -.180), (.125, 1.372, -.196), (.156, 1.372, -.212), .046),
          ((-.090, 1.375, -.090), (-.150, 1.375, -.140), (-.186, 1.320, -.142), (-.215, 1.318, -.150), .044),
          ((.100, 1.375, -.085), (.160, 1.365, -.135), (.190, 1.305, -.135), (.222, 1.296, -.140), .044),
          ((-.150, 1.325, -.060), (-.196, 1.300, -.095), (-.206, 1.235, -.098), (-.232, 1.216, -.100), .038),
          ((.150, 1.325, -.060), (.198, 1.292, -.095), (.206, 1.228, -.096), (.234, 1.206, -.096), .038),
          ((-.030, 1.410, -.060), (-.050, 1.462, -.110), (-.095, 1.466, -.120), (-.130, 1.448, -.135), .046),
          ((.040, 1.410, -.055), (.045, 1.468, -.105), (.090, 1.482, -.110), (.128, 1.470, -.128), .046),
          ((.030, 1.420, .030), (.020, 1.470, .070), (-.030, 1.466, .125), (-.060, 1.470, .165), .056),
          ((.0, 1.410, .070), (.030, 1.436, .125), (.060, 1.390, .195), (.075, 1.380, .236), .056),
          ((-.030, 1.400, .090), (-.040, 1.410, .160), (-.030, 1.350, .220), (-.050, 1.330, .262), .054),
          ((.0, 1.415, -.020), (.0, 1.478, -.050), (-.030, 1.500, -.050), (-.066, 1.494, -.065), .042)]
    for i, (a, b, d, e, size) in enumerate(up):
        q = A([a, b, d, e])
        out = unit(q[1:3].mean(0) - c)
        ferro.add("head", HAIR_LIT if i % 2 else HAIR, comb(q, size, out, .62, 8, 2, .11, belly=.4), "satin")


def torso():
    neckhole = egg((0, 1.03, .0), (.112, .075, .112))
    ferro.add("torso", SHIRT, skin(cut(.012, keep(.01, FORM, above(.60)), neckhole), (-.34, .57, -.30), (.34, 1.05, .25), .0125, 480))
    mid, out = lay(FORM, [(-.10, .985, .03), (-.085, .985, -.075), (0, .955, -.125), (.085, .985, -.075), (.10, .985, .03), (.075, 1.0, .10), (0, 1.005, .125), (-.075, 1.0, .10), (-.10, .985, .03)], 5)
    ferro.add("torso", SHIRT, loop(mid + out * .004, .0165, .012, 7, out))
    ferro.add("torso", REDS, skin(keep(.012, WORN, below(.672)), (-.34, .36, -.31), (.34, .70, .26), .0125, 600))
    p, n = girdle(WORN, .655, 49)
    ferro.add("torso", REDS, loop(p + n * .002, .024, .0085, 6, n))
    for dy in (-.015, .015):
        ferro.add("torso", SEAM, run(p + n * .0105 + [0, dy, 0], n))
    front = Face.on(grow(FORM, .002), (0, .75, 0))
    bib = poly([(-.168, -.100), (.168, -.100), (.146, .112), (-.146, .112)], .022, 4)
    ferro.add("torso", REDS, front.inlay(bib, .015, .06, (0, .5, .8)))
    ferro.add("torso", SEAM, front.stitches(A([(-.152, -.080), (-.132, .096), (.132, .096), (.152, -.080)]), .0020, .36, .017, .0158))
    pocket(ferro, "torso", front, (-.010, .026), .066, .046, REDS, SEAM, REDS_DARK, puff=.019)
    for s in (-1, 1):
        # The overall's own straps, up over the shoulders, with a clasp.
        ferro.add("torso", "#C9A86C", front.dot(s * .118, .078, .0135, .024, sides=12, base=.014), "metal")
        strap(ferro, "torso", REDS, grow(FORM, .003), [(s * .120, .835, -.22), (s * .128, .93, -.14), (s * .135, .985, -.02), (s * .110, .93, .14), (s * .06, .80, .20), (s * .03, .67, .21)], .024, .007, .004, SEAM)
        # The sack's straps, olive, over those and round under the arms.
        q, m = strap(ferro, "torso", OLIVE, grow(FORM, .016), [(s * .170, .985, .06), (s * .196, .97, -.05), (s * .208, .90, -.14), (s * .214, .80, -.20), (s * .232, .70, -.20), (s * .275, .62, -.10), (s * .280, .60, .05), (s * .20, .62, .20)],
                     .030, .008, .004, "#8B8A58")
        i = 4
        d = unit(q[i + 1] - q[i - 1])
        rot = np.column_stack([np.cross(d, -m[i]), d, -m[i]])
        buckle(ferro, "torso", STUD, (q[i] + m[i] * .015, rot), .082, .060, .0070)
    # Hip pockets with a curved mouth, and the fly seam.
    low = Face.on(WORN, (0, .52, 0))
    for s in (-1, 1):
        ferro.add("torso", REDS_DARK, low.line([(s * .150, .100), (s * .160, .060), (s * .195, .025), (s * .232, .015)], .0042, .0, 5))
        ferro.add("torso", SEAM, low.stitches([(s * .138, .100), (s * .148, .054), (s * .186, .013), (s * .226, .002)], .0020, .36, .016, .0008))
        ferro.add("torso", STUD, low.dot(s * .146, .078, .0075, .005, sides=8), "metal")
    ferro.add("torso", SEAM, low.stitches([(.0, .10), (.002, .0), (.0, -.06)], .0020, .36, .017, .0008))


def limbs(s):
    part = "arm_r" if s > 0 else "arm_l"
    a = A([s * .250, .895, .0])
    if s > 0:  # Right fist closed on the strap at his chest.
        b, w = A([.415, .720, -.060]), A([.292, .742, -.262])
        turned = aim((-.86, .10, -.16), (.1, 0, 1), s)
    else:  # Left fist round the spanner, held up in front.
        b, w = A([-.425, .700, -.050]), A([-.330, .690, -.255])
        turned = aim((.42, .22, -.75), (.86, 0, .4), s)
    size = 1.42
    palm = hand(size, (.80, .84, .88, .92), .95, .02, s, 1.18)
    bare = blend(.03, limb([b + (a - b) * .3, b, b + (w - b) * .45, w], [.070, .074, .074, .052]), moved(palm, w, turned))
    lo, hi = np.minimum(np.minimum(b, w), a) - [.13, .13, .16], np.maximum(np.maximum(b, w), a) + [.13, .03, .10]
    ferro.add(part, SKIN, skin(bare, lo, hi, .0066, 980), "skin", hollows(bare, SKIN, "#6E2F1C"))
    e = a + (b - a) * .80
    sleeve = creased(limb([a + [-s * .02, .005, 0], a + (e - a) * .5, e], [.098, .104, .096]),
                     [(a + [s * .02, .08, -.08], a + (e - a) * .7 + [s * .05, .02, -.09], .016, .008), (a + [s * .06, .02, -.09], a + (e - a) * .95 + [0, -.05, -.08], .016, .008),
                      (a + [s * .06, .06, .07], a + (e - a) * .8 + [s * .06, -.02, .08], .018, .008)])
    lo, hi = np.minimum(a, e) - .13, np.maximum(a, e) + .13
    ferro.add(part, SHIRT, skin(sleeve, lo, hi, .0115, 340))
    way = unit(e - a)
    cuffed(ferro, part, CUFF, e + way * .012, way, .088, .072, .020, wobble=.004, sides=22, seed=5)
    q = e + way * .012
    x = unit(np.cross(way, Z))
    y = np.cross(way, x)
    t = np.linspace(0, 2 * pi, 25)
    ring = q + way * .026 + np.outer(np.cos(t) * .106, x) + np.outer(np.sin(t) * .106, y)
    ferro.add(part, "#A78E62", run(ring, unit(ring - q - way * .02), .0018, .020))
    if s < 0:
        spanner(in_hand(w, turned, s, size), turned)


def spanner(at, turned):
    """Drop-forged: an open jaw on top, a ring below, and a groove down the shank."""
    up = turned @ -Z
    up = unit(up + A([-.22, 0, .02]))
    rot = np.column_stack([unit(np.cross(up, Z)), up, np.cross(unit(np.cross(up, Z)), up)])
    long = .30
    shank = block((0, .065, 0), (.0195, long * .5, .0115), .008)
    ring = lambda p: np.hypot(np.linalg.norm((p - A([0, -.105, 0]))[:, :2], axis=1) - .031, p[:, 2] * 1.0) - .0145
    jaw = blend(.02, egg((0, .245, 0), (.058, .056, .017)), block((0, .205, 0), (.026, .02, .013), .008))
    bite = block((.012, .292, 0), (.0225, .052, .05), .006, spin(-.30))
    solid = blend(.018, shank, ring, cut(.004, jaw, bite))
    for z in (-1, 1):
        solid = cut(.003, solid, block((0, .068, z * .0135), (.0085, .085, .005), .004))
    pos, nor, idx = skin(solid, (-.09, -.17, -.035), (.09, .33, .035), .0062, 540)
    ferro.add("arm_l__Spanner", STEEL, (pos @ rot.T + at, nor @ rot.T, idx), "metal", lambda p, n: 1 - .25 * (np.abs(((p - at) @ rot)[:, 2]) < .007))


def leg(s):
    part = "leg_r" if s > 0 else "leg_l"
    x = s * .160
    pants = blend(.05, limb([(s * .108, .455, .0), (s * .138, .330, -.006), (x, .235, -.002)], [.150, .138, .120]), egg((x, .225, 0), (.128, .050, .126)))
    pants = creased(pants, [((x - .11, .245, -.10), (x + .12, .232, -.09), .015, -.010), ((x - .12, .285, -.08), (x + .02, .262, -.14), .015, .009),
                            ((x + .12, .275, -.07), (x + .02, .262, -.14), .015, .008), ((x - .11, .245, .09), (x + .11, .255, .1), .018, -.010),
                            ((s * .04, .40, -.12), (s * .15, .37, -.15), .016, .007)])
    lo, hi = (min(0, s) * .34 - .07, .14, -.20), (max(0, s) * .34 + .07, .64, .20)
    pants = keep(.004, pants, above(.186))
    ferro.add(part, REDS, skin(pants, lo, hi, .0125, 400))
    side = Face.on(pants, (s * .14, .350, -.0), yaw(-s * .95))
    pocket(ferro, part, side, (0, .005), .068, .058, REDS, SEAM, REDS_DARK, puff=.016)
    near = Face.on(pants, (s * .140, .30, 0), yaw(s * .12))
    patch(ferro, part, near, tilted(box(.052, .056, .012), (-s * .008, -.002), s * .12), PATCH, "#6E4A2C", .007, long=.030)
    ferro.add(part, SEAM, near.stitches([(s * .066, .10), (s * .070, .02), (s * .076, -.07)], .0020, .36, .017, .0008))
    cuffed(ferro, part, REDS_DARK, (x, .200, .0), Y, .116, .050, .018, sides=20, wobble=.003, seed=int(4 + s))
    t = np.linspace(0, 2 * pi, 29)
    ring = np.c_[x + .1365 * np.cos(t), np.full(29, .208), .1365 * np.sin(t)]
    ferro.add(part, SEAM, run(ring, np.c_[np.cos(t), 0 * t, np.sin(t)], .0019, .020))
    work_boot(ferro, part, s * .172, s, 1.10, 1.08, .175)


def sack():
    """Everybody's washing, bent over his right shoulder: patched canvas, roped at the neck."""
    c, neck, top = A([.245, .690, .345]), A([.305, .985, .310]), A([.335, 1.085, .292])
    body = blend(.10, egg(c, (.262, .262, .215)), egg(c + [.01, -.09, .01], (.262, .200, .222)), limb([c + [.03, .16, -.01], neck], [.150, .050]))
    up = unit(top - neck)
    x = unit(np.cross(up, Z))
    y = np.cross(up, x)
    folds = []
    for i in range(9):
        a = i * 2 * pi / 9 + .3
        d = cos(a) * x + sin(a) * y
        folds.append((neck + d * .050, neck - up * (.13 + .03 * (i % 3)) + d * .160, .016, .011 if i % 2 else -.008))
    folds += [(c + [-.10, -.20, -.18], c + [.12, -.23, -.16], .02, .008), (c + [.24, -.12, -.06], c + [.20, -.20, .10], .02, .008), (c + [.1, -.2, .2], c + [-.14, -.18, .17], .022, .008)]
    body = keep(.004, creased(body, folds), lambda p: (p - neck) @ up - .004)
    # Leave room for his back.
    body = cut(.02, body, grow(FORM, .026))
    ferro.add("torso__LaundryBag", SACK, skin(body, (-.06, .38, .06), (.56, 1.06, .63), .0145, 1000), "cloth", lambda p, n: 1 - .20 * (.5 + .5 * np.sin(p[:, 1] * 38 + p[:, 0] * 11))**6)
    # The mouth: a ruffle standing up out of the rope.
    a = np.arange(40) * 2 * pi / 40
    grid = []
    for t, r, deep in ((0, .040, .10), (.25, .052, .20), (.6, .078, .26), (.9, .098, .28), (1.0, .102, .28), (.97, .092, .28), (.6, .062, .26), (.3, .030, .1)):
        rr = r * (1 + deep * np.sin(a * 8 + .5) + .10 * np.sin(a * 3 + 1))
        h = t * .098 * (1 + .14 * np.sin(a * 3 + 2))
        grid.append(neck + np.outer(h, up) + np.outer(rr * np.cos(a), x) + np.outer(rr * np.sin(a), y))
    ferro.add("torso__LaundryBag", SACK, sheet(grid, True))
    t = np.linspace(0, 2 * pi, 21)
    for k, r in ((-.012, .054), (.012, .052)):
        ring = neck + up * k + np.outer(np.cos(t) * r, x) + np.outer(np.sin(t) * r, y)
        ferro.add("torso__LaundryBag", CORD, rope(ring, .0135, 7, 1, 3, ends=(1, 1)))
    out = unit(A([.12, 0, -1.]) - up * (A([.12, 0, -1.]) @ up))
    knot = neck + out * .062
    ferro.add("torso__LaundryBag", CORD, skin(blend(.01, ball(knot, .021), ball(knot + [.014, .010, 0], .015)), knot - .05, knot + .05, .008, 110))
    for long, dx in ((.13, .030), (.09, -.024)):
        end = knot + [dx, -long, -.030]
        ferro.add("torso__LaundryBag", CORD, rope([knot, knot + [dx * .6, -long * .4, -.030], end], .0105, 4, 4, 3))
        ferro.add("torso__LaundryBag", CORD, skin(ball(end, .0145), end - .03, end + .03, .008, 60))
    big = Face.on(body, c, yaw(-.75))
    patch(ferro, "torso__LaundryBag", big, tilted(box(.062, .056, .010), (-.045, .075), .16), OLIVE, "#C9B98C", .006, seed=1)
    side = Face.on(body, c, yaw(-1.35))
    patch(ferro, "torso__LaundryBag", side, tilted(box(.055, .050, .010), (.0, -.075), -.2), "#8A432A", "#C9B98C", .006, seed=2)
    back = Face.on(body, c, yaw(pi - .2))
    patch(ferro, "torso__LaundryBag", back, tilted(box(.075, .062, .012), (.05, .055), -.14), "#A9553A", "#C9B98C", .006, seed=3)
    patch(ferro, "torso__LaundryBag", back, tilted(box(.050, .058, .012), (-.09, -.085), .20), "#7C7A4C", "#C9B98C", .006, seed=4)
    ferro.add("torso__LaundryBag", SACK_DARK, back.stitches([(-.16, .16), (-.12, .05), (-.02, -.05), (.03, -.20)], .0026, .3, .022, .001))


head()
hair()
torso()
sack()
for one in (-1, 1):
    limbs(one)
    leg(one)
longer_legs(ferro, .055)
bigger_head(ferro, 1.12, (0, 1.0, .01), .008, 8)
lit_skin(ferro, SKIN)
ferro.write()
