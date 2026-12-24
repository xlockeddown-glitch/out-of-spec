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
    grin(hester, f, (0, -.113), .070, .015, .045, .56, "#853831", lift_end=.005)
    for s in (-1, 1):
        ear(hester, SKIN, "#7E3F38", (.212, -.067, .003), 1.08, s)
        high = .022 if s == -1 else 0
        brow(hester, f, SILVER, [(s*.032, .062), (s*.067, .071+high), (s*.102, .068+high),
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
    add("head", SHADE, skin(roots, (-.26, -.21, -.21), (.26, .26, .28), .015, 350), "satin")

    # Short overlapping feathers, each caught by the same gust.
    def feather(color, rows, size):
        points = []
        for a, e, lift in rows:
            a, e = np.radians([a, e])
            d = A([sin(a)*cos(e), sin(e), -cos(a)*cos(e)])
            points.append(center + (dome + lift)*d)
        tuft(color, points, size, .56, 2, 8, root=.50, tip=.065, groove=.095)

    for i, a in enumerate(range(65, 306, 23)):
        depth = sin((a-65)*pi/240)
        drift = -13 + 4*sin(i*3)
        feather((PEARL, SILVER, PEARL)[i % 3],
                [(a, 18, -.009), (a+3, 2, .010), (a, -14-5*depth, .019),
                 (a+drift*.5, -21-12*depth, .026), (a+drift, -25-18*depth, .034)], .056)
    for i, a in enumerate(range(61, 314, 21)):
        feather((WHITE, PEARL, SILVER, WHITE)[i % 4],
                [(a+16, 76, -.010), (a+10, 53, .016), (a+6, 30, .022),
                 (a, 10+6*sin(i), .023), (a-15, -3+7*sin(i), .045+.012*cos(i))], .062)
    for i, (z, h, end) in enumerate(((.112, .211, .178), (.052, .249, .206), (-.009, .255, .235),
                                       (-.064, .240, .215), (-.103, .207, .153), (-.140, .170, .103))):
        tuft((PEARL, WHITE, PEARL, WHITE)[i % 4],
             [(-.153, h-.100, z+.012), (-.086, h-.020, z), (.015, h, z-.012),
              (.110, h-.026, z), (.178, h-.064, z+.021), (.173+.015*sin(i), end+.012, z+.060)], .053, .51, 2)
    for s in (-1, 1):
        for i in range(2):
            tuft(WHITE if i else PEARL, A([(.118, .134, -.102), (.181, .093, -.102+i*.04),
                 (.202+i*.021, .034, -.093+i*.051), (.196+i*.035, -.048+i*.053, -.103+i*.100)])*[s, 1, 1],
                 .041, .55, 3)
    tuft(WHITE, [(-.108, .161, -.122), (-.065, .139, -.166), (.020, .120, -.181),
                 (.102, .110, -.174)], .034, .62, 3)


def spectacles():
    ends = []
    for s in (-1, 1):
        c = A([s*.092, .166, -.187])
        rot = pitch(.645) @ yaw(-s*.27)
        ring = c + np.c_[oval((0, 0), .076, .076, 28), np.zeros(28)] @ rot.T
        add("head", FRAME, loop(closed(ring), .0082, .0075, 6, rot @ Z), "gloss")
        lens = np.vstack([ring, c-rot@Z*.003])
        add("head", "#C2DDE2", (lens, np.tile(-rot@Z, (29, 1)),
                               [(28, i, (i+1)%28) for i in range(28)]), "glass")
        ends.append(c + rot @ [-s*.076, .006, 0])
        hinge = c + rot @ [s*.076, .003, 0]
        path = smooth_path(A([hinge, hinge+[s*.020, -.009, .008], [s*.235, .082, -.090],
                              [s*.245, .017, -.008], [s*.221, -.020, .032]]), 3)
        add("head", FRAME, sweep(path, .0085, .005, 6, X), "gloss")
        add("head", BRASS, sweep(path[:3], .009, .007, 6, X), "metal")
        for x, w in ((.022, .004), (.009, .0018)):
            glint = c + A([(x-.012, .028, -.004), (x+.009, .051, -.004)]) @ rot.T
            add("head", "#E7FFFF", sweep(glint, w, .0015, 4, rot @ Z), "gloss")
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
        pleat = (.009*np.sin(19*i+t*3+s) + .006*np.sin(12*i-2*t)) * t**1.3 * np.sin(i)**.55
        g[j] += np.c_[s*np.sin(i), 0*i, -np.cos(i)]*pleat[:, None]
        g[j, :, 1] += .009*s*np.sin(i*4)*t**2
    return g


def panel(part, g):
    g = np.delete(g, [1, 5, 10], axis=0)
    # A folded facing, with the darker inside visible below the elbows.
    hem = g[-1]
    q = unit(g[-2]-hem)
    g = np.concatenate([g[:-1], [hem+q*.028, hem+q*.020, hem+q*.009, hem]])
    m = outward(g)
    shape = cloth(g, .014)
    tone = np.ones(g.shape[:2]+(3,))
    tone[-4:] *= A([[1.08, 1.06, 1.03], [1.10, 1.10, 1.25], [.98, .86, .89], [.85, .76, .80]])[:, None]
    tone = np.concatenate([tone, tone[:, ::-1]], 1)
    tone = np.concatenate([tone[:1], tone, tone[-1:]])
    tint = A(hex_rgb(GOLD))/255 * tone.reshape(-1, 3)
    add(part, GOLD, shape, "cloth", lambda p, v: tint)
    add(part, SEAM, run(g[-3]+m[-3]*.0078, m[-3], .0027, .021, .30, .0016))


def poncho():
    a, b = falls(-1), falls(1)
    # The shoulder pieces lap under the front and back.
    for part, grid in (("arm_l", a), ("arm_r", b)):
        g = grid[:, 8:29].copy()
        g -= outward(g)*np.interp(np.arange(21), [0, 3, 5, 15, 17, 20], [.025, .015, 0, 0, .015, .025])[None, :, None]
        panel(part, g)
    front = np.concatenate([a[:, 11:0:-1], b[:, :12]], 1)
    back = np.concatenate([b[:, 25:36], a[:, 36:24:-1]], 1)
    panel("torso", front)
    panel("torso", back)
    for g in (front, back):
        n = outward(g)
        for i in (1, -2):
            add("torso", SEAM, run(g[:, i]+n[:, i]*.0075, n[:, i], .002, .019, .35, .001))

    # Fold the collar back from a standing roll. The points spread round the button.
    rows = []
    for a in np.linspace(.16, 2*pi-.16, 31):
        fall = max(0, cos(a))**3
        rows.append([(r*sin(a+flare*sin(a*2)), y-drop*fall-.039*max(0, -cos(a))**2, .006-d*cos(a)) for r, d, y, drop, flare in
                     ((.067, .069, 1.037, .028, 0), (.092, .096, 1.073, .034, .04),
                      (.144, .146, 1.047, .050, .11), (.186, .184, 1.020, .108, .18),
                      (.201, .194, .993, .105, .23))])
    g = np.swapaxes(A(rows), 0, 1)
    add("torso", HONEY, cloth(g, .016))
    m = outward(g)
    add("torso", SEAM, run(.72*g[-1]+.28*g[-2]+m[-1]*.009, m[-1], .002, .017))
    c = A([0, .926, -.188])
    rot = pitch(-1.15)
    add("torso", "#834224", turn([(0, -.014), (.038, -.012), (.042, -.004), (.042, .009),
                                (.037, .014), (.031, .014), (.028, .009), (0, .009)], 20, rot, c), "satin")
    for x in (-.012, .012):
        add("torso", "#401E1A", turn([(.006, 0), (.006, .010), (0, .010)], 7, rot, c+X*x))
    add("torso", SOCK, sweep(A([[-.012, .009, 0], [0, .016, 0], [.012, .009, 0]])@rot.T+c, .003, None, 5))
    for c, r, col in (([.119, .847, -.185], .035, PINS[1]), ([.067, .800, -.198], .030, PINS[0])):
        badge("torso", A(c), yaw(-.26) @ pitch(-1.40), r, col)


def badge(part, at, rot, r, color):
    add(part, RIM, turn([(0, -.006), (r, -.004), (r, .002), (0, .002)], 14, rot, at), "metal")
    add(part, color, turn([(r*.96, .002), (r*.88, .008), (r*.61, .011), (0, .012)], 14, rot, at), "gloss")


def tin():
    # Two pressed pans, the shallower one tipped back on a piano hinge.
    for lid in (False, True):
        r = TILT @ pitch(2.12 if lid else 0)
        c = CENTER if not lid else CENTER+TILT@[0, .023, .079]-r@[0, .012, .079]
        rim = poly([(-.119,-.080), (.119,-.080), (.119,.080), (-.119,.080)], .034, 4)
        h = .012 if lid else .023
        def row(k, y):
            return c + np.c_[rim[:, 0]*k, np.full(len(rim), y), rim[:, 1]*k] @ r.T
        g = [row(k, y) for k, y in ((0, -.005), (.91, -.005), (.99, 0), (1, h-.003),
                                     (.995, h), (.954, h), (.93, .002), (0, .002))]
        add(TRAY, TIN, sheet(g, True, -r@Y, r@Y), "metal",
            lambda p, n: np.repeat(A([hex_rgb(x) for x in [TIN, TIN, TIN, TIN, RIM, RIM, ENAMEL, ENAMEL]])/255, len(rim), axis=0))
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
    pos, nor, idx = turn(prof, sides)
    k = np.arange(len(pos)) % 2
    pos *= np.where(k, 1.024, .976)[:, None]**A([1, 0, 1])
    add(part, color, (pos@rot.T+c, nor@rot.T, idx), "cloth", lambda p, n: np.where(k, 1.06, .78))


def plate_hand():
    # In the frame of the tin. Fingers splayed underneath, the thumb over its side.
    palm = blend(.015, egg((-.035, -.033, .046), (.049, .029, .055)),
                 limb([(-.016, -.044, .101), (-.031, -.038, .053)], [.032, .033]))
    digits = []
    for i, length in enumerate((.091, .098, .091, .073)):
        x = -.074 + .026*i
        z = .023-length
        d = (i-1.5)*.008
        digits.append(limb([(x, -.029, .033), (x+d*.4, -.026, -.009),
                            (x+d, -.021, z+.020), (x+d, -.017, z)], [.016, .014, .013, .012]))
    thumb = limb([(-.062, -.033, .056), (-.102, -.023, .047), (-.128, .002, .034),
                  (-.129, .024, .019), (-.113, .033, .004)], [.022, .020, .017, .016, .014])
    return moved(blend(.012, palm, thumb, blend(.004, *digits)), CENTER, TILT)


def arm(s):
    if s < 0:
        part, elbow = "arm_l", A([-.290, .704, -.053])
        wrist = CENTER + TILT @ [-.016, -.044, .101]
        grip, c = plate_hand(), CENTER + [-.035, 0, .022]
    else:
        part, elbow = "arm_r", A([.320, .740, -.030])
        wrist = A([.420, .824, -.192])
        rot = aim((.56, .72, -.50), (-.44, .51, -.74))
        grip = moved(hand(1.37, (.23, .30, .40, .48), .16, .17, 1, 1.04), wrist, rot)
        c = wrist + [.035, .045, -.070]
    a = hester.joints[part] - [0, .043, 0]
    way = unit(wrist-elbow)
    sleeve = limb([a, elbow, wrist-way*.043], [.054, .064, .048])
    points = A([a, elbow, wrist])
    add(part, PINE, skin(sleeve, points.min(0)-.09, points.max(0)+.09, .014, 308))
    ribbed(part, MOSS, wrist-way*.038, way, .054, .064)
    solid = blend(.012, grip, limb([wrist-way*.03, wrist+way*.016], [.035, .032]))
    add(part, SKIN, skin(solid, c-.140, c+.140, .0052, 874), "skin")


def walking(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), s*.107
    boot(hester, part, x, s, .956, 1.03, .168, "#854A33", "#39262A", "#B76B37",
         "#F1C078", "#DEA650", .24 if s<0 else .12, tris=334)
    ribbed(part, SOCK, [x-s*.006, .201, .029], Y, .079, .079, 30)
    leg = limb([(x-s*.006, .203, .029), (x, .286, .010), (x, .366, -.006),
                (.090*s, .543, .008)], [.061, .088, .091, .105])
    solid = creased(leg, [((x-.067, .258, -.063), (x+.061, .286, -.054), .017, -.012),
                          ((x-.036, .293, -.08), (x+.074, .322, -.056), .020, .010),
                          ((x-.061, .37, .065), (x+.060, .33, .081), .020, -.011)])
    add(part, TWILL, skin(solid, (x-.15, .116, -.16), (x+.15, .674, .175), .013, 410))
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
    add("torso", PINE, skin(body, (-.23, .40, -.2), (.23, 1.074, .2), .017, 376),
        tint=lambda p, n: np.where((p[:, 1]<.60)[:, None], A(hex_rgb(TWILL)), A(hex_rgb(PINE)))/255)


head()
under()
poncho()
tin()
for side in (-1, 1):
    arm(side)
    walking(side)
hester.write()
