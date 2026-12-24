"""Hester Loveday, 71. Thirty-one missed eclipses and still handing out badges.
Run python tools/voxgen/cast572_hester.py to make her standing cast model.
"""
from cast474_kit import *

SKIN, FLUSH, LINE = "#AD694A", "#E05741", "#783C31"
WHITE, PEARL, SILVER, SHADE = "#FFF9E9", "#F1F0EC", "#DADDE1", "#B3B7C1"
FRAME, BRASS = "#233843", "#DE9E48"
GOLD, HONEY, SEAM = "#E0A12E", "#FFC462", "#864116"
PINE, MOSS, SOCK = "#295051", "#467779", "#F4DCB1"
TWILL, TAPE = "#584252", "#977179"
TIN, RIM, ENAMEL = "#426D79", "#D0D9D9", "#8EBAB7"
PINS = ("#DB423B", "#238D99", "#FAE4AC", "#8262AD", "#EF7960", "#68B685")
HY = 1.286
TRAY = "arm_l__BadgeTin"
CENTER, TILT = A([-.300, .730, -.364]), yaw(.065) @ pitch(-.24)
hester = Person("hester", {"torso": (0, .518, 0), "head": (0, 1.043, 0),
                           "arm_l": (-.166, .957, 0), "arm_r": (.166, .957, 0),
                           "leg_l": (-.105, 0, 0), "leg_r": (.105, 0, 0), TRAY: CENTER})
add = hester.add


def smile(f):
    # Her right corner goes up first. Keep the tongue inside the curve of the lip.
    def lip(t, depth):
        bow = np.cos(t*pi/2).clip(0)
        high = -.112 + t*.005 - .016*bow
        return np.c_[.072*t, high-.032*depth*bow**.68]

    t = np.linspace(-1, 1, 19)
    upper, lower = lip(t, 0), lip(t, 1)
    outline = np.vstack([upper, lower[-2:0:-1]])
    add("head", "#511C23", f.inlay(outline, .003, .08, (0, .65), middle=(0, -.140)), "satin")
    # Round off the corners of the band of white.
    u = t[1:-1]
    teeth = []
    for v, lift in ((-.06, .001), (.07, .0051), (.32, .0065), (.53, .0056), (.57, .002)):
        path = lip(u, .07+(v-.07)*(1-.94*(u/u[-1])**6))
        p, n = f.at(*path.T)
        teeth.append(p+n*lift)
    add("head", "#FFF6E4", sheet(teeth, False, out=(0, -.14, 0)), "gloss")
    u = np.linspace(-.45, .45, 11)
    tongue = np.vstack([lip(u, .75+.25*(u/.45)**2), lip(u[-2:0:-1], 1.00)])
    add("head", "#BF5260", f.inlay(tongue, .005, .10, (0,)), "satin")
    for edge, color, width in ((upper, "#79332C", .0024), (lower, "#A4463E", .0046)):
        add("head", color, f.line(edge, .0017+width*(1-t*t), .0026, 6), "skin")


def head():
    # Full cheeks lifted by the smile, chin well forward.
    skull = blend(.093, egg((0, .008, .012), (.208, .205, .197)),
                  *[egg((s*.086, -.097, -.045), (.121, .103, .130)) for s in (-1, 1)],
                  egg((0, -.160, -.074), (.116, .064, .103)))
    nose = blend(.016, egg((0, -.074, -.206), (.033, .025, .033)),
                 egg((0, -.050, -.185), (.019, .041, .024), pitch(.36)),
                 *[egg((s*.024, -.080, -.196), (.016, .014, .019)) for s in (-1, 1)])
    whole = blend(.025, blend(.012, skull, nose), limb([(0, -.313, .049), (0, -.14, .017)], [.065, .074]))
    whole = creased(whole, [((s*.052, -.080, -.187), (s*.087, -.124, -.175), .013, -.004) for s in (-1, 1)])
    add("head", SKIN, skin(whole, (-.25, -.40, -.265), (.25, .236, .24), .010, 1470), "skin",
        blushed(SKIN, FLUSH, [((.128, -.092, -.155), [.061, .040, .086], .60, 3),
                             ((0, -.076, -.232), [.036, .026, .036], .44, 3)]))
    f = look(Quick(skull, (-.25, -.26, -.24), (.25, .24, .25)), (0, 0, 0))
    Eyes(hester, f, .083, -.018, .043, .049, iris="#95612C", ink="#251721", lash="#331E26",
         lid=.78, smile=.18, pupil=.69, big=.98, tilt=.07, look=(.003, .005), line=.006)
    smile(f)
    for s in (-1, 1):
        ear(hester, SKIN, "#7E3F38", (.212, -.067, .003), 1.08, s)
        high = .017 if s == -1 else -.010
        brow(hester, f, SILVER, [(s*.032, .057+.38*high), (s*.067, .071+high), (s*.102, .068+high),
                                 (s*.139, .044)], .011, lift=.005)
        for path, r, color in (
                ([(.038, .017), (.064, .033), (.098, .035), (.125, .021)], .0035, "#8D5037"),
                ([(.056, -.065), (.079, -.071), (.102, -.066), (.120, -.054)], .0028, "#874534"),
                ([(.137, -.019), (.151, -.014), (.16, -.014)], .002, LINE),
                ([(.135, -.029), (.148, -.031), (.162, -.038)], .0021, LINE),
                ([(.050, -.084), (.075, -.101), (.085, -.119), (.081, -.134)], .0025, LINE)):
            q = smooth_path(np.c_[A(path)*[s, 1], np.zeros(len(path))], 2)[:, :2]
            add("head", color, f.line(q, .0006+r*np.sin(np.linspace(0, pi, len(q))), .0009, 5), "skin")
        for x, y, r in ((.106, -.093, .0038), (.127, -.078, .0032), (.143, -.087, .0047), (.134, -.097, .0024)):
            add("head", "#914032", f.dot(s*x, y+.005*s, r, .0015, sides=5), "skin")
    hair()
    spectacles()
    # Turn up to check the sky even while offering the tin.
    rot = roll(-.047) @ yaw(-.075) @ pitch(.145)
    for _, _, p, n, _, _ in hester.bits:
        p[:] = p @ rot.T + [0, HY, -.012]
        n[:] = n @ rot.T


def hair():
    center, dome = A([0, .031, .037]), A([.225, .207, .215])
    tuft = tresses(hester, center)
    roots = cut(.018, egg(center, dome*.99), egg((0, -.060, -.207), (.213, .210, .218)))
    add("head", SHADE, skin(roots, (-.26, -.21, -.21), (.26, .26, .28), .015, 316), "satin")

    # Short overlapping feathers, each caught by the same gust.
    def feather(color, rows, size):
        points = []
        for a, e, lift in rows:
            a, e = np.radians([a, e])
            d = A([sin(a)*cos(e), sin(e), -cos(a)*cos(e)])
            points.append(center + (dome + lift)*d)
        tuft(color, points, size, .56, 2, 6 if size < .06 else 8, root=.50, tip=.065, groove=.095)

    for i, a in enumerate(range(65, 306, 23)):
        depth = sin((a-65)*pi/240)
        drift = -11 + 9*sin(i*2.2)
        feather((PEARL, SILVER, PEARL)[i % 3],
                [(a, 18, -.009), (a+3, 2, .010), (a, -14-5*depth, .019),
                 (a+drift*.5, -21-12*depth, .026), (a+drift, -22-18*depth+5*cos(i*3), .033+.008*sin(i*2))], .056)
    for i, a in enumerate(range(61, 314, 21)):
        feather((WHITE, PEARL, SILVER, WHITE)[i % 4],
                [(a+16, 76, -.010), (a+10, 53, .016), (a+6, 30, .022),
                 (a, 10+6*sin(i), .023), (a-16, -3+9*sin(i*1.5), .051+.019*cos(i*2))], .062)
    for i, (z, h, end) in enumerate(((.112, .211, .178), (.052, .249, .206), (-.009, .255, .235),
                                       (-.064, .240, .215), (-.103, .207, .153), (-.140, .170, .103))):
        tuft((PEARL, WHITE, PEARL, WHITE)[i % 4],
             [(-.153, h-.100, z+.012), (-.086, h-.020, z), (.015, h, z-.012),
              (.110, h-.026, z), (.178, h-.064, z+.021), (.170+.016*sin(i), end-.077, z+.055)], .053, .51, 2)
    for s in (-1, 1):
        for i in range(2):
            tuft(WHITE if i else PEARL, A([(.118, .134, -.102), (.181, .093, -.102+i*.04),
                 (.202+i*.021, .034, -.093+i*.051), (.187+i*.063, -.062+i*.083, -.110+i*.137)])*[s, 1, 1],
                 .041, .55, 3)
        # A soft curl follows the front of each ear.
        tuft(PEARL, A([(.169, .070, -.103), (.206, .023, -.098),
                       (.212, -.035, -.078), (.198, -.075, -.060)])*[s, 1, 1],
             .034, .50, 2, 8, root=.40, tip=.07)
    tuft(WHITE, [(-.108, .161, -.122), (-.065, .139, -.166), (.020, .120, -.181),
                 (.100, .097, -.183)], .034, .62, 3)

    # The longer top locks lift over the part. A few fine ends turn up in the breeze.
    for col, w, points in [
            (WHITE, .041, [(-.120,.195,-.028), (-.033,.248,-.037), (.059,.264,-.035), (.146,.247,-.012), (.212,.265,.023)]),
            (PEARL, .053, [(-.008,.217,.064), (.094,.238,.064), (.178,.196,.076), (.238,.161,.105), (.278,.179,.123)]),
            (WHITE, .028, [(.108,.187,-.010), (.176,.183,-.002), (.228,.143,.025), (.272,.134,.054), (.303,.153,.077)]),
            (PEARL, .031, [(-.142,.099,-.074), (-.203,.120,-.051), (-.253,.098,.003), (-.275,.102,.047)]),
            (WHITE, .022, [(-.084,.208,.096), (-.070,.265,.075), (-.023,.293,.056), (.038,.287,.047), (.078,.298,.058)]),
            (WHITE, .018, [(.155,.120,-.096), (.192,.080,-.093), (.209,.022,-.083), (.198,-.030,-.092)])]:
        tuft(col, points, w, .62, 2, 8, tip=.055, belly=.44)


def spectacles():
    ends = []
    for s in (-1, 1):
        c = A([s*.092, .166, -.187])
        rot = pitch(.645) @ yaw(-s*.27)
        ring = c + np.c_[oval((0, 0), .076, .076, 28), np.zeros(28)] @ rot.T
        add("head", FRAME, loop(closed(ring), .0082, .0075, 5, rot @ Z), "gloss")
        lens = np.vstack([ring, c-rot@Z*.003])
        add("head", "#A5C7CE", (lens, np.tile(-rot@Z, (29, 1)),
                               [(28, i, (i+1)%28) for i in range(28)]), "glass")
        ends.append(c + rot @ [-s*.076, .006, 0])
        hinge = c + rot @ [s*.076, .003, 0]
        path = smooth_path(A([hinge, hinge+[s*.020, -.009, .008], [s*.248, .080, -.087],
                              [s*.256, .013, -.008], [s*.225, -.025, .032]]), 3)
        add("head", FRAME, sweep(path, .0085, .005, 5, X), "gloss")
        add("head", BRASS, sweep(path[:3], .009, .007, 6, X), "metal")
        for x, w in ((.019, .0053), (.003, .0020)):
            glint = c + A([(x-.012, .020, -.003), (x+.009, .049, -.002)]) @ rot.T
            add("head", "#FBFFFF", sweep(glint, w, .0015, 4, rot @ Z), "gloss")
    add("head", BRASS, sweep(smooth_path([ends[0], [0, .182, -.208], ends[1]], 4), .006, None, 6), "metal")


# Each column traces a fall of wool from the neck to the hem, in mm.
# The two elbows lift it in different places. The long corners hang behind.
FRONT = [
    [(0,987,-131), (0,895,-185), (0,690,-208), (0,453,-230)],
    [(41,987,-128), (49,898,-182), (55,698,-205), (48,469,-213)],
    [(79,989,-119), (85,900,-164), (94,711,-191), (107,504,-185)],
    [(110,991,-111), (123,902,-155), (142,729,-193), (159,523,-209)],
    [(140,995,-100), (156,905,-147), (179,753,-166), (197,551,-164)],
    [(165,998,-90), (183,906,-145), (209,772,-150), (225,579,-123)]]
LEFT = [
    [(186,995,-81), (212,910,-126), (231,796,-143), (236,657,-159)],
    [(205,988,-72), (244,899,-133), (264,821,-162), (259,778,-205)],
    [(220,983,-54), (277,895,-126), (299,835,-154), (314,774,-201)],
    [(227,979,-30), (303,890,-97), (342,813,-138), (366,736,-182)],
    [(230,976, -5), (316,888,-58), (365,780,-88), (394,610,-127)],
    [(222,981, 22), (309,877,-24), (388,729,-16), (409,534,-50)],
    [(209,986, 45), (289,871, 33), (341,707, 46), (353,484, 48)]]
RIGHT = [
    [(185,995,-82), (220,912,-131), (258,778,-147), (277,631,-179)],
    [(208,990,-72), (258,914,-117), (293,827,-155), (331,803,-182)],
    [(224,983,-53), (281,925,-102), (334,890,-117), (382,897,-155)],
    [(233,978,-33), (305,925,-69), (365,884,-93), (432,891,-129)],
    [(235,976, -8), (320,909,-38), (395,836,-66), (469,770,-111)],
    [(225,982, 20), (315,882, 8), (397,749, 0), (443,555,-35)],
    [(204,989, 49), (296,872, 45), (352,705, 60), (377,496, 49)]]
BACK = [
    [(179,999, 80), (249,881, 94), (283,687,113), (316,441, 96)],
    [(150,1004,94), (198,889,116), (234,671,162), (260,415,187)],
    [(118,1007,111), (160,890,120), (181,676,147), (181,393,150)],
    [(78,1009,119), (106,893,147), (125,675,194), (120,392,220)],
    [(41,1010,126), (53,893,152), (71,668,180), (66,363,201)],
    [(0,1010,129), (0,894,154), (0,659,171), (0,351,192)]]


def falls(s):
    sections = []
    for i, path in enumerate(FRONT + (LEFT if s < 0 else RIGHT) + BACK):
        a = i*pi/18
        neck = (76*sin(a), 1040-10*cos(a), 5-72*cos(a))
        p = smooth_path([neck, *path], 3)
        sections.append(p)
    g = np.stack([smooth_path(row, 2) for row in np.swapaxes(sections, 0, 1)])
    g *= [s*.001, .001, .001]
    # Ease the cloth into loose flutes, broad at the hem.
    i = np.linspace(0, pi, g.shape[1])
    for j, t in enumerate(np.linspace(0, 1, len(g))):
        pleat = (.016*np.sin(16*i+t*3+s) + .011*np.sin(10*i-2*t)) * t**1.3 * np.sin(i)**.55
        g[j] += np.c_[s*np.sin(i), 0*i, -np.cos(i)]*pleat[:, None]
        g[j, :, 1] += .009*s*np.sin(i*4)*t**2
    return g


def panel(part, g):
    # The facing turns under. Cut the hem band across the falls at a
    # constant distance, even where the wool is gathered over a wrist.
    g = g[[0, 2, 3, 4, 6, 8, 9, 12]]
    hem = g[-1]
    q = unit(g[-2]-hem)
    scale = np.minimum(np.linalg.norm(g[-2]-hem, axis=1)/.071, 1)[:, None]
    g = np.concatenate([g[:-1], [hem+q*scale*d for d in (.051, .042, .033, .018, .006, 0)]])
    n = outward(g)
    outer = g + .008*n
    inner = g - .008*n
    colors = [GOLD]*7 + ["#D18924", "#F7C66A", "#FFC85F", "#EDAD43", "#D18224", "#AF5A1D"]
    tint = np.repeat(A([hex_rgb(c) for c in colors])/255, g.shape[1], axis=0)
    p, _, idx = sheet(outer, False)
    add(part, GOLD, (p, n.reshape(-1, 3), idx), "cloth", lambda p, v: tint)
    # Carry a coarser lining right out to the edge, with the same boundary.
    ids = np.arange(np.prod(inner.shape[:2])).reshape(inner.shape[:2])
    strips = [0, 2, 4, 6, 9, 12]
    idx = []
    for i, j in zip(strips, strips[1:]):
        for k in range(ids.shape[1]-1):
            a, b = ids[i, k:k+2]
            c, d = ids[j, k:k+2]
            if k == 0:
                idx.extend((b, ids[t, k], ids[t+1, k]) for t in range(i, j))
            else:
                idx.append((a, b, c))
            if k == ids.shape[1]-2:
                idx.extend((c, ids[t, k+1], ids[t+1, k+1]) for t in range(i, j))
            else:
                idx.append((b, c, d))
    used, index = np.unique(idx, return_inverse=True)
    add(part, "#C37A20", (inner.reshape(-1, 3)[used], -n.reshape(-1, 3)[used], index.reshape(-1, 3)))
    for a, b, d in ((outer[-1], inner[-1], -q), (outer[0], inner[0], g[0]-g[1]),
                    (outer[:, 0], inner[:, 0], g[:, 0]-g[:, 1]),
                    (outer[:, -1], inner[:, -1], g[:, -1]-g[:, -2])):
        p, _, idx = sheet([a, b], False)
        add(part, "#B66B1D", (p, np.tile(unit(d), (2, 1)), idx))
    add(part, SEAM, run(outer[-3]+n[-3]*.0008, n[-3], .0027, .021, .30, .0016))
    return outer


def chest(grid):
    """Locate buttons, pins and the pocket on the actual triangles of the front."""
    vertices, normals, tri = sheet(grid, False)
    if normals[:, 2].mean() > 0:
        normals = -normals
    a, b, c = vertices[tri, :2].transpose(1, 0, 2)
    inverse = np.linalg.pinv(np.stack([b-a, c-a], -1))

    def find(x, y):
        delta = np.c_[x, y][:, None]-a
        uv = np.einsum('ijk,nik->nij', inverse, delta)
        weights = np.dstack([1-uv.sum(2), uv])
        i = weights.min(2).argmax(1)
        w = weights[np.arange(len(x)), i, :, None]
        return (vertices[tri[i]]*w).sum(1), unit((normals[tri[i]]*w).sum(1))

    f = Quilt(find)
    # A deep handwarmer, with a turned lip and a little give in the middle.
    u = np.linspace(-1, 1, 17)
    rows = []
    for v, w, lift in ((.685, .115, .020), (.660, .119, .021), (.625, .120, .022),
                       (.592, .118, .019), (.570, .102, .013), (.560, .081, .003), (.557, .076, -.003)):
        p, n = f.at(u*w, v + .015*u*u)
        out = lift*(1-.40*u**4) + .008*(1-u*u)*sin((v-.56)*21)
        edge = np.abs(u)**16
        rows.append(p+n*(out*(1-edge)-.006*edge)[:, None])
    g = A(rows)
    add("torso", "#DE9628", sheet(g, False, out=(0, .64, 0)))
    seam = np.vstack([g[:5, 1], g[4, 2:-2], g[4::-1, -2]])
    add("torso", SEAM, run(seam, np.tile(-Z, (len(seam), 1)), .002, .017, .32, .002))
    x = np.linspace(-.118, .118, 17)
    y = .684+.015*(x/.118)**2
    p, n = f.at(x, y)
    add("torso", "#89411C", sweep(p+n*.009, .012, .007, 5, n))
    add("torso", HONEY, sweep(p+n*.019-Y*.006, .014, .008, 6, n))
    add("torso", SEAM, run(p+n*.027-Y*.008, n, .002, .017))
    # One folded corner of her picnic napkin.
    for dx, h, color in ((.0, .739, "#B7503A"), (.026, .748, "#FFE8BD")):
        o = poly([(-.113+dx, .689), (-.083+dx, h), (-.017+dx, .687)], .007, 2)
        add("torso", color, f.inlay(o, .008+.16*dx, .18, (0, .5), sink=.002))
    add("torso", "#B7503A", f.line([(-.063, .727), (-.045, .712), (-.024, .694)], .0028, .013, 4))
    for x, y, r, col in ((.119, .847, .035, PINS[1]), (.067, .796, .030, PINS[0])):
        at, rot = f.frame(x, y)
        badge("torso", at-rot@Z*.004, rot@pitch(-pi/2), r, col)
    return f.frame(0, .926)


def poncho():
    a, b = falls(-1), falls(1)
    # The shoulder pieces lap under the front and back.
    for part, grid in (("arm_l", a), ("arm_r", b)):
        g = grid[:, 8:29].copy()
        # Fold both returns inwards by more than the travel of the elbow.
        allowance = .020 + .170*np.maximum(.957-g[:, :, 1], 0)
        lap = np.interp(np.arange(21), [0, 3, 5, 15, 17, 20], [1, .72, 0, 0, .83, 1])
        g[:, :, 2] += allowance*lap*np.sign(10-np.arange(21))
        # The projecting elbows put two ridges in the loose cloth behind them.
        side = np.sign(g[5, 10, 0])
        fold = np.interp(np.arange(21), [0, 10, 12, 13, 15, 17, 20], [0, 0, .010, -.005, .023, .007, 0])
        g[:, :, 0] += side*fold*np.exp(-((g[:, :, 1]-.725)/.146)**2)
        g[:, :, 1] += lap*.092*np.clip((.83-g[:, :, 1])/.39, 0, 1)
        g[:, :, 1] -= .010*np.clip((g[:, :, 1]-.86)/.09, 0, 1)
        panel(part, g)
    front = np.concatenate([a[:, 11:0:-1], b[:, :12]], 1)
    back = np.concatenate([b[:, 24:36], a[:, 36:23:-1]], 1)
    # Leave some extra space behind the elbows.
    for i in (0, -1):
        back[:, i, 2] += .013*np.clip((.90-back[:, i, 1])/.36, 0, 1)
    # Roll the overlap over the rear pleats instead of letting them meet edge-on.
    back[:, [1, -2], 2] += .028*np.clip((.97-back[:, [1, -2], 1])/.31, 0, 1)
    # Inside each rear seam a folded gusset covers the changing distance
    # between the moving sleeve and the long stationary tail.
    for i, side in ((0, 1), (-1, -1)):
        edge = back[[4, 6, 8, 9, 12], i]
        reach = np.clip((.98-edge[:, 1])/.45, 0, 1)[:, None]
        fold = A([edge + reach*[side*x, y, z] for x, y, z in
                  ((-.004, .003, .002), (-.042, .008, -.040), (-.065, .042, -.093), (-.089, .084, -.118))])
        add("torso", "#BB711A", cloth(fold.transpose(1, 0, 2), .009))
    at, frame = chest(panel("torso", front))
    panel("torso", back)
    for g in (front, back):
        n = outward(g)
        for i in (1, -2):
            add("torso", SEAM, run(g[3:, i]+n[3:, i]*.0075, n[3:, i], .002, .019, .35, .001))

    # Fold the collar back from a standing roll. The points spread round the button.
    rows = []
    for a in np.linspace(.16, 2*pi-.16, 25):
        fall = max(0, cos(a))**3
        rows.append([(r*sin(a+flare*sin(a*2)), y-drop*fall-.022*max(0, -cos(a))**2, .006-d*cos(a)) for r, d, y, drop, flare in
                     ((.056, .055, 1.041, .028, 0), (.092, .096, 1.073, .034, .04),
                      (.144, .146, 1.047, .050, .11), (.186, .184, 1.020, .108, .18),
                      (.205, .191, .992, .104, .23))])
    g = np.swapaxes(A(rows), 0, 1)
    add("torso", HONEY, cloth(g, .016))
    m = outward(g)
    add("torso", SEAM, run(.72*g[-1]+.28*g[-2]+m[-1]*.009, m[-1], .002, .017))
    c = at-frame@Z*.009
    rot = frame@pitch(-pi/2)
    profile = [(0, -.014), (.038, -.012), (.042, -.004), (.042, .009),
               (.037, .014), (.031, .014), (.028, .009), (0, .009)]

    # The turned rim is polished lighter than the grain across the button.
    def grain(p, n):
        x, y, z = ((p-c)@rot).T
        return 1+.09*np.cos(400*x+90*z)+.18*(y>.011)

    add("torso", "#904928", turn(profile, 20, rot, c), "satin", grain)
    for x in (-.012, .012):
        add("torso", "#401E1A", turn([(.006, 0), (.006, .010), (0, .010)], 7, rot, c+rot@X*x))
    add("torso", SOCK, sweep(A([[-.012, .009, 0], [0, .016, 0], [.012, .009, 0]])@rot.T+c, .003, None, 5))


def badge(part, at, rot, r, color):
    add(part, RIM, turn([(0, -.006), (r, -.004), (r, .002), (0, .002)], 14, rot, at), "metal")
    add(part, color, turn([(r*.96, .002), (r*.88, .008), (r*.61, .013), (0, .015)], 14, rot, at), "gloss")
    gleam = A([(.12*r, .0127, .66*r), (.33*r, .0129, .56*r), (.49*r, .0124, .45*r)])
    add(part, "#FFF4D9", sweep(gleam@rot.T+at, A([.001, .0022, .0007]), .0009, 4, rot@Y), "gloss")


def tin():
    # Two pressed pans, the shallower one tipped back on a piano hinge.
    for lid in (False, True):
        r = TILT @ pitch(-1.00 if lid else 0)
        c = CENTER if not lid else CENTER+TILT@[0, .023, .079]-r@[0, .012, -.079]
        rim = poly([(-.119, -.080), (.119, -.080), (.119, .080), (-.119, .080)], .034, 4)
        h = .012 if lid else .023

        def row(k, y):
            return c + np.c_[rim[:, 0]*k, np.full(len(rim), y), rim[:, 1]*k] @ r.T

        g = [row(k, y) for k, y in ((0, -.005), (.91, -.005), (.99, 0), (1, h-.003),
                                     (.995, h), (.954, h), (.93, .002), (0, .002))]
        p, n, idx = sheet(g, True, -r@Y, r@Y)
        n[-2*len(rim):] = r@Y
        n[:2*len(rim)] = -r@Y
        add(TRAY, TIN, (p, n, idx), "metal",
            lambda p, n: np.repeat(A([hex_rgb(x) for x in [TIN, TIN, TIN, TIN, RIM, RIM, ENAMEL, ENAMEL]])/255, len(rim), axis=0))
        if lid:
            # A shallow pressed bead inside the lid, and the rolled tab for opening it.
            add(TRAY, "#ACCDCA", loop(closed(row(.79, .0023)), .0034, .0022, 5, r@Y), "metal")
            tab = A([[-.024, .007, .078], [-.016, .009, .083], [.016, .009, .083], [.024, .007, .078]])
            add(TRAY, RIM, sweep(c+tab@r.T, .004, .0035, 6, r@Y), "metal")
    add(TRAY, RIM, sweep(CENTER+A([[-.079, .023, .079], [.079, .023, .079]])@TILT.T, .006, None, 7), "metal")
    for i, color in enumerate(PINS):
        c = CENTER + TILT @ [((i % 3)-1)*.070, .008, (i//3-.5)*.068]
        badge(TRAY, c, TILT, .032, color)


def ribbed(part, color, c, along, radius, height, sides=24):
    n = unit(along)
    x = unit(np.cross(n, Z if abs(n[2]) < .8 else X))
    rot = np.column_stack([x, n, np.cross(x, n)])
    prof = [(radius*w, height*h) for w, h in ((.76,-.4), (1,-.5), (1.08, -.32),
                                                (1.08, .32), (1, .5), (.76, .4))]
    if color == SOCK:
        prof[3:3] = [(radius*1.09, height*h) for h in (-.17, -.14, -.015, .015)]
    pos, nor, idx = turn(prof, sides)
    k = np.arange(len(pos)) % 2
    pos *= np.where(k, 1.024, .976)[:, None]**A([1, 0, 1])
    yarn = np.tile(A(hex_rgb(color))/255, (len(pos), 1))
    if color == SOCK:
        yarn[4*sides:6*sides] = A(hex_rgb(MOSS))/255
    add(part, color, (pos@rot.T+c, nor@rot.T, idx), "cloth", lambda p, n: yarn*np.where(k, 1.06, .78)[:, None])


def plate_hand():
    # In the frame of the tin. Fingers splayed underneath, the thumb over its side.
    palm = blend(.015, egg((-.035, -.033, .046), (.049, .029, .055)),
                 limb([(-.016, -.044, .101), (-.031, -.038, .053)], [.032, .033]))
    digits = []
    for i, length in enumerate((.091, .099, .092, .080)):
        x = -.074 + .026*i
        z = .015-length
        d = (i-1.5)*.008
        digits.append(limb([(x, -.029, .033), (x+d*.4, -.026, -.009),
                            (x+d, -.021, z+.020), (x+d, -.014, z)], [.016, .014, .013, .012]))
    thumb = limb([(-.062, -.033, .056), (-.102, -.023, .047), (-.128, .002, .034),
                  (-.129, .024, .019), (-.113, .033, .004)], [.022, .020, .017, .016, .014])
    return moved(blend(.012, palm, thumb, blend(.004, *digits)), CENTER, TILT)


def arm(s):
    if s < 0:
        part, elbow = "arm_l", A([-.280, .709, -.071])
        wrist = CENTER + TILT @ [-.016, -.044, .101]
        grip, c = plate_hand(), CENTER + [-.035, 0, .022]
    else:
        part, elbow = "arm_r", A([.300, .750, -.055])
        wrist = A([.420, .824, -.192])
        rot = aim((.60, .72, -.37), (-.034, .36, -.94))
        grip = moved(hand(1.37, (.17, .25, .35, .45), .12, .19, 1, 1.04), wrist, rot)
        c = wrist + [.035, .045, -.070]
    a = hester.joints[part] - [0, .043, 0]
    way = unit(wrist-elbow)
    sleeve = limb([a, elbow, wrist-way*.043], [.054, .059, .048])
    points = A([a, elbow, wrist])
    add(part, PINE, skin(sleeve, points.min(0)-.09, points.max(0)+.09, .014, 284))
    ribbed(part, MOSS, wrist-way*.038, way, .054, .064)
    solid = blend(.012, grip, limb([wrist-way*.03, wrist+way*.016], [.035, .032]))
    warm = CENTER+TILT@[-.124, .027, .020] if s < 0 else wrist-rot@Y*.115
    add(part, SKIN, skin(solid, c-.140, c+.140, .0047, 968), "skin",
        blushed(SKIN, FLUSH, [(warm, [.060, .053, .060], .26, 2)]))


def walking(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s*.107
    toe = .24 if s < 0 else .12
    upper = boot(hester, part, x, s, .956, 1.03, .168, "#854A33", "#39262A", "#B76B37",
                 "#F1C078", "#DEA650", toe, tris=334)
    # The bed under the leather runs right to the welt, including the broad toe.
    rot = yaw(-s*toe)
    o = oval((0, -.030), .083*1.03, .137, 32, power=.80)
    sine = np.sin(np.arange(32)*pi/16)
    o[:, 1] = -.030+.137*np.sign(sine)*abs(sine)**.86
    o[:, 0] *= np.interp(o[:, 1], [-.17, -.09, .02, .11], [1.02, 1.08, .92, .95])
    edge = np.c_[.97*o[:, 0], np.full(32, .031), -.030+.97*(o[:, 1]+.030)]
    bed = np.vstack([edge, [0, .031, -.030]])*.956 @ rot.T + [x, 0, 0]
    add(part, "#6C3925", (bed, np.tile(Y, (33, 1)), [(32, i, (i+1)%32) for i in range(32)]), "satin")
    # Stitches across the toe cap.
    u = np.linspace(-.070, .070, 15)
    q = np.c_[u, .122-.057*(u/.07)**2, -.106+.030*(u/.07)**2] @ rot.T + [x, 0, 0]
    p, n = lay(upper, q, .001, 1)
    add(part, "#E0A564", run(p, n, .0019, .015, .29))
    ribbed(part, SOCK, [x-s*.006, .201, .029], Y, .079, .079, 26)
    leg = limb([(x-s*.006, .203, .029), (x, .286, .010), (x, .366, -.006),
                (.090*s, .543, .008)], [.061, .088, .091, .105])
    solid = creased(leg, [((x-.067, .258, -.063), (x+.061, .286, -.054), .017, -.012),
                          ((x-.036, .293, -.08), (x+.074, .322, -.056), .020, .010),
                          ((x-.061, .37, .065), (x+.060, .33, .081), .020, -.011)])
    add(part, TWILL, skin(solid, (x-.15, .116, -.16), (x+.15, .674, .175), .013, 392))
    p, n = lay(solid, [(x+s*.080, y, .015) for y in (.251, .303, .38, .475, .530)], .0005, 2)
    add(part, TAPE, run(p, n, .0024, .019))
    if s < 0:
        for name, _, pos, _, _, _ in hester.bits:
            if name == part:
                pos[:, 2] -= .047*np.clip((.52-pos[:, 1])/.25, 0, 1)


def under():
    body = trunk([(.449, .130, .103, .011), (.526, .189, .130, .010),
                  (.707, .175, .142, .004), (.858, .180, .135, .004),
                  (.951, .160, .109, .004), (1.033, .068, .070, 0)])
    add("torso", PINE, skin(body, (-.23, .40, -.2), (.23, 1.074, .2), .017, 346),
        tint=lambda p, n: np.where((p[:, 1]<.60)[:, None], A(hex_rgb(TWILL)), A(hex_rgb(PINE)))/255)


head()
under()
poncho()
tin()
for side in (-1, 1):
    arm(side)
    walking(side)
hester.write()
