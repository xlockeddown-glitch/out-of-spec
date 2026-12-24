"""Umbra Society excursionists. Three portraits share a poncho, two gloves and a cup of tea.
Run python tools/voxgen/cast572_member.py to write cast_umbra_member.glb.
"""
from cast474_kit import *

WOOL, FACING, SEAM = "#F3F3F3", "#FDFDFD", "#B3B3B3"
OAT, SOCK, STRIPE = "#EED6AE", "#F7E4BE", "#467174"
TWILL, TAPE = "#705044", "#B38565"
TIN, RIM, BRASS = "#819FA4", "#E4EFF0", "#DF9F41"
GLOVE = "#3F6264"
MUG = "arm_l__Mug"
CUP = A([-.451, .723, -.340])
NECK = A([0, 1.043, 0])
member = Person("umbra_member", {"torso": (0, .518, 0), "arm_l": (-.166, .957, 0),
                                 "arm_r": (.166, .957, 0), "leg_l": (-.074, .515, .008),
                                 "leg_r": (.119, .515, .008), MUG: CUP})
add = member.add
FINISH["poncho"] = FINISH["cloth"]


def wool(part, color, shape, tint=None):
    add(part, color, shape, "poncho", tint)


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
    [(186,995,-81), (217,903,-121), (231,770,-134), (248,611,-168)],
    [(205,988,-72), (244,899,-133), (263,792,-156), (274,677,-188)],
    [(220,983,-54), (265,885,-125), (295,766,-161), (311,684,-196)],
    [(227,979,-30), (292,875,-92), (327,765,-131), (356,658,-164)],
    [(230,976, -5), (303,881,-53), (353,740,-83), (378,570,-105)],
    [(222,981, 22), (296,870,-16), (369,713,-20), (396,514,-31)],
    [(209,986, 45), (283,870, 39), (338,690, 56), (351,481, 51)]]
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
    colors = [WOOL]*7 + ["#DEDEDE", FACING, FACING, WOOL, "#D9D9D9", "#CBCBCB"]
    tint = np.repeat(A([hex_rgb(c) for c in colors])/255, g.shape[1], axis=0)
    p, _, idx = sheet(outer, False)
    wool(part, WOOL, (p, n.reshape(-1, 3), idx), lambda p, v: tint)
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
    wool(part, "#D3D3D3", (inner.reshape(-1, 3)[used], -n.reshape(-1, 3)[used], index.reshape(-1, 3)))
    for a, b, d in ((outer[-1], inner[-1], -q), (outer[0], inner[0], g[0]-g[1]),
                    (outer[:, 0], inner[:, 0], g[:, 0]-g[:, 1]),
                    (outer[:, -1], inner[:, -1], g[:, -1]-g[:, -2])):
        p, _, idx = sheet([a, b], False)
        wool(part, "#C5C5C5", (p, np.tile(unit(d), (2, 1)), idx))
    wool(part, SEAM, run(outer[-3]+n[-3]*.0008, n[-3], .0027, .021, .30, .0016))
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
    wool("torso", "#E9E9E9", sheet(g, False, out=(0, .64, 0)))
    seam = np.vstack([g[:5, 1], g[4, 2:-2], g[4::-1, -2]])
    wool("torso", SEAM, run(seam, np.tile(-Z, (len(seam), 1)), .002, .017, .32, .002))
    x = np.linspace(-.118, .118, 17)
    y = .684+.015*(x/.118)**2
    p, n = f.at(x, y)
    wool("torso", "#BDBDBD", sweep(p+n*.009, .012, .007, 5, n))
    wool("torso", FACING, sweep(p+n*.019-Y*.006, .014, .008, 6, n))
    wool("torso", SEAM, run(p+n*.027-Y*.008, n, .002, .017))
    at, rot = f.frame(.147, .837)
    r = rot @ pitch(-pi/2)
    add("torso", BRASS, turn([(0,-.007), (.033,-.005), (.036,.002), (.034,.009),
                             (.029,.011), (.026,.008), (0,.012)], 18, r, at-rot@Z*.005), "metal")
    viewers()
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
        # The fold over each upper sleeve needs room even at the back of a step.
        fullness = np.exp(-((g[:, :7, 1]-.827)/.112)**2)
        g[:, :7, 2] -= fullness * [.002,.009,.014,.020,.019,.010,.003]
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
        wool("torso", "#D2D2D2", cloth(fold.transpose(1, 0, 2), .009))
    # Short returns behind the front seams taper away under the collar.
    # The right one reaches farther down to meet the lower wrist.
    for i, side in ((0,-1), (-1,1)):
        last = 9 if side < 0 else 11
        edge = front[[4,6,8,last],i]
        reach = np.clip((.979-edge[:,1])/.13, .12, 1)[:,None]
        fold = A([edge + reach*[side*x, y, z] for x,y,z in
                  ((-.010,-.002,.004),(.008,.0,.027),(.029,.002,.061))])
        wool("torso", "#D6D6D6", cloth(fold.transpose(1,0,2), .008))
    at, frame = chest(panel("torso", front))
    panel("torso", back)
    for g in (front, back):
        n = outward(g)
        for i in (1, -2):
            wool("torso", SEAM, run(g[3:, i]+n[3:, i]*.0075, n[3:, i], .002, .019, .35, .001))

    # Fold the collar back from a standing roll. The points spread round the button.
    rows = []
    for a in np.linspace(.16, 2*pi-.16, 25):
        fall = max(0, cos(a))**3
        rows.append([(r*sin(a+flare*sin(a*2)), y-drop*fall-.022*max(0, -cos(a))**2, .006-d*cos(a)) for r, d, y, drop, flare in
                     ((.056, .055, 1.041, .028, 0), (.092, .096, 1.073, .034, .04),
                      (.144, .146, 1.047, .050, .11), (.186, .184, 1.020, .108, .18),
                      (.205, .191, .992, .104, .23))])
    g = np.swapaxes(A(rows), 0, 1)
    wool("torso", FACING, cloth(g, .016))
    m = outward(g)
    wool("torso", SEAM, run(.72*g[-1]+.28*g[-2]+m[-1]*.009, m[-1], .002, .017))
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
        yarn[4*sides:6*sides] = A(hex_rgb(STRIPE))/255
    add(part, color, (pos@rot.T+c, nor@rot.T, idx), "cloth", lambda p, n: yarn*np.where(k, 1.06, .78)[:, None])


def walking(s):
    part, x = ("leg_r" if s > 0 else "leg_l"), -.125 if s < 0 else .091
    toe = .38 if s < 0 else .08
    upper = boot(member, part, x, s, .956, 1.03, .168, "#854A33", "#39262A", "#B76B37",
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
    ribbed(part, SOCK, [x-s*.006, .201, .029], Y, .079, .079, 22)
    leg = limb([(x-s*.006, .203, .029), (x, .286, .010), (x, .366, -.006),
                (.095*s+.029, .543, .008)], [.061, .088, .091, .105])
    solid = creased(leg, [((x-.067, .258, -.063), (x+.061, .286, -.054), .017, -.012),
                          ((x-.036, .293, -.08), (x+.074, .322, -.056), .020, .010),
                          ((x-.061, .37, .065), (x+.060, .33, .081), .020, -.011)])
    add(part, TWILL, skin(solid, (x-.15, .116, -.16), (x+.18, .674, .175), .013, 392))
    p, n = lay(solid, [(x+s*.080, y, .015) for y in (.251, .303, .38, .475, .530)], .0005, 2)
    add(part, TAPE, run(p, n, .0024, .019))
    if s < 0:
        for name, _, pos, _, _, _ in member.bits:
            if name == part:
                pos[:, 2] -= .062*np.clip((.52-pos[:, 1])/.25, 0, 1)


def under():
    ribbed("torso", OAT, [0,1.049,.006], Y, .080, .086, 24)
    body = trunk([(.449, .130, .103, .011), (.526, .189, .130, .010),
                  (.707, .175, .142, .004), (.858, .180, .135, .004),
                  (.951, .160, .109, .004), (1.033, .068, .070, 0)])
    add("torso", OAT, skin(body, (-.23, .40, -.2), (.23, 1.074, .2), .017, 216),
        tint=lambda p, n: np.where((p[:, 1]<.60)[:, None], A(hex_rgb(TWILL)), A(hex_rgb(OAT)))/255)


def viewers():
    # Cardboard rims tipped against the wool, the foil caught between them.
    paper = "#FFE1A1"
    at = A([0, .773, -.218])
    rot = roll(-.064) @ pitch(.125)
    r = rot @ pitch(-pi/2)
    for s in (-1, 1):
        c = at+rot@[s*.060, 0, 0]
        hanging = c+rot@[s*.042, .028, 0]
        path = A([[s*.069, 1.004, -.103], [s*.107, .911, -.162],
                  [s*.111, .874, -.190], hanging])
        add("torso", "#573531", sweep(smooth_path(path, 3), .0046, None, 5))
        add("torso", paper, turn([(.033,-.005), (.050,-.005), (.053,-.003), (.053,.004),
                                  (.050,.006), (.034,.006), (.033,-.005)], 22, r, c), "satin")
        add("torso", "#27374B", turn([(0,-.003), (.035,-.003), (.035,.004), (0,.004)], 22, r, c), "metal")
        for x, w in ((-.012, .004), (.001, .0016)):
            glint = c+A([(x-.010, -.006, -.005), (x+.010, .021, -.005)])@rot.T
            add("torso", "#95C9D0", sweep(glint, w, .0007, 4, rot@Z), "gloss")
        add("torso", BRASS, turn([(.005,0), (.006,.007), (0,.008)], 8, r, hanging), "metal")
    bridge = A([[-.015, .010, 0], [0, .013, 0], [.015, .010, 0]])
    add("torso", paper, sweep(bridge@rot.T+at, .011, .004, 6, rot@Z), "satin")


def mug():
    # A rolled lip, the seam where the bottom was crimped on and tea well below the rim.
    profile = [(0,-.078), (.067,-.078), (.074,-.082), (.080,-.080), (.080,-.073),
               (.077,-.069), (.081,.066), (.086,.070), (.086,.077), (.081,.080),
               (.076,.076), (.075,.069), (.073,-.065), (0,-.065)]
    colors = ["#627D84", TIN, "#B4D4D4", "#3D6065", "#42676E", TIN, TIN, "#264550", RIM, RIM,
              "#91ADB0", "#65858F", "#39535C", "#354A52"]
    col = np.repeat(A([hex_rgb(x) for x in colors])/255, 32, axis=0)
    # Narrow reflections along the drawn metal. Keep the rolled rim silver.
    a = np.arange(32)*pi/16
    glint = .90+.31*np.cos(3*a+.4)**8+.32*np.cos(5*a-.3)**22
    col[5*32:7*32] *= np.tile(glint,2)[:,None]
    add(MUG, TIN, turn(profile, 32, at=CUP), "metal", lambda p, n: col)
    add(MUG, "#A95720", turn([(.075,-.009), (.068,-.013), (0,-.013)], 32, at=CUP), "gloss")
    t = np.linspace(.18, 1.46, 10)
    add(MUG, "#FFBF63", sweep(CUP+np.c_[.062*np.cos(t), 0*t-.012, .062*np.sin(t)],
                              .0025, .0009, 5, Y), "gloss")
    for h in (.057,-.049):
        weld = CUP+[.079+.025*h,h,0]
        add(MUG, "#66858C", turn([(.020,-.002),(.021,.002),(.017,.005),(0,.005)],
                                10,roll(-pi/2),weld), "metal")
    handle = [(.079,.057,0), (.127,.063,0), (.151,.049,0),
              (.152,.000,0), (.151,-.043,0), (.128,-.057,0), (.076,-.049,0)]
    add(MUG, "#B4C6C6", sweep(CUP+smooth_path(handle, 2), .010, .015, 8), "metal")


def clasp():
    # The fingers come through the handle from behind and curl round its upright.
    grip = CUP + [.152, 0, 0]
    palm = egg((.019, .0, .030), (.037, .054, .042), yaw(-.33))
    digits = []
    for i in range(4):
        y = .038-i*.025
        x = -.026 + .002*abs(i-1)
        digits.append(limb([(.010,y,.031), (x+.005,y,.022), (x,y,-.006),
                            (-.012,y,-.029), (.016-.004*i,y+.001,-.026)],
                           [.016,.015,.014,.0135,.012]))
    thumb = limb([(.034,.018,.032), (.037,.042,.002), (.020,.061,-.019),
                  (-.015,.054,-.029)], [.024,.021,.018,.016])
    return moved(blend(.014, palm, thumb, blend(.004, *digits)), grip), grip


def hook():
    # The thumb holds up the edge while the other fingers hang loose below it.
    palm = egg((.302,.627,-.186), (.055,.053,.031), roll(-.12))
    thumb = limb([(.273,.639,-.191), (.264,.662,-.215), (.279,.690,-.218),
                  (.302,.703,-.209)], [.025,.021,.018,.015])
    digits = []
    for i, y in enumerate((.553,.544,.552,.570)):
        x = .260 + .026*i
        splay = .004*(i-1.5)
        digits.append(limb([(x,.615,-.190), (x-.005+splay,y+.034,-.206),
                            (x-.008+splay,y+.011,-.199), (x-.012+splay,y,-.180),
                            (x-.014+splay,y+.005,-.165)],
                           [.016,.0135,.0128,.012,.0105]))
    return blend(.014, palm, thumb, blend(.004, *digits)), A([.300,.627,-.192])


def arm(s):
    if s < 0:
        part, elbow = "arm_l", A([-.272,.700,-.053])
        wrist = A([-.289,.719,-.249])
        hand_form, c = clasp()
    else:
        part, elbow = "arm_r", A([.288,.694,-.023])
        wrist = A([.306,.635,-.144])
        hand_form, c = hook()
    shoulder = member.joints[part] - [0, .043, 0]
    way = unit(wrist-elbow)
    sleeve = limb([shoulder, elbow, wrist-way*.044], [.054, .059, .048])
    points = A([shoulder, elbow, wrist])
    add(part, OAT, skin(sleeve, points.min(0)-.09, points.max(0)+.09, .014, 238))
    ribbed(part, "#F9E6C6", wrist-way*.043, way, .053, .072)
    solid = blend(.015, hand_form, limb([wrist-way*.043, wrist, c+Z*.021], [.036, .036, .033]))
    add(part, GLOVE, skin(solid, c-.133, c+.158, .0042, 1120), "satin")
    # Three raised seams on the backs of the leather gloves.
    for i in (-1,0,1):
        if s < 0:
            guide = c + A([[.026,i*.014,.068],[.052,i*.019,.042],[.061,i*.023,.011]])
        else:
            guide = [[.309+i*.015,.654,-.218],[.308+i*.018,.627,-.221],
                     [.300+i*.021,.594,-.216]]
        p,n = lay(solid, guide, .0007, 2)
        add(part, "#C9B58C", sweep(p, A([.0008,.0021,.0023,.002,.0006]),.0016,4,n), "satin")
    cuffed(member, part, "#2F4E50", wrist-way*.004, way, .038, .020, .005, "satin", sides=14)


def smile(f):
    # The right corner goes up first. Keep the tongue inside the curve of the lip.
    def lip(t, depth):
        bow = np.cos(t*pi/2).clip(0)
        high = -.100 + t*.004 - .013*bow
        return np.c_[.067*t, high-.057*depth*bow**.68]

    t = np.linspace(-1, 1, 19)
    upper, lower = lip(t, 0), lip(t, 1)
    outline = np.vstack([upper, lower[-2:0:-1]])
    add("head", "#511C23", f.inlay(outline, .003, .08, (0, .65), middle=(0, -.140)), "satin")
    # Round off the corners of the band of white.
    u = t[1:-1]
    teeth = []
    for v, lift in ((-.06, .001), (.07, .0051), (.21, .0065), (.33, .0056), (.38, .002)):
        path = lip(u, .07+(v-.07)*(1-.94*(u/u[-1])**6))
        p, n = f.at(*path.T)
        teeth.append(p+n*lift)
    add("head", "#FFF6E4", sheet(teeth, False, out=(0, -.14, 0)), "gloss")
    u = np.linspace(-.45, .45, 11)
    tongue = np.vstack([lip(u, .67+.33*(u/.45)**2), lip(u[-2:0:-1], 1.00)])
    add("head", "#BF5260", f.inlay(tongue, .005, .10, (0,)), "satin")
    for edge, color, width in ((upper, "#79332C", .0024), (lower, "#A4463E", .0046)):
        add("head", color, f.line(edge, .0017+width*(1-t*t), .0026, 6), "skin")


def stroke(f, color, path, width, lift=.001, side=1):
    q = smooth_path(np.c_[A(path)*[side, 1], np.zeros(len(path))], 2)[:, :2]
    w = .0007 + width*np.sin(np.linspace(0, pi, len(q)))**.72
    add("head", color, f.line(q, w, lift, 5), "skin")


def cheeks(width, depth, height, jaw, chin):
    x, y, z, w, h, d = jaw
    return blend(.085, egg((0, .006, .012), (width, height, depth)),
                 *[egg((s*x, y, z), (w, h, d)) for s in (-1, 1)], egg(*chin))


def portrait(key, at, scale, rot, skull, nose, tone, warm, ear_x, tip, details):
    # Each neck goes back to the same spot inside the roll of the sweater.
    start = len(member.bits)
    neck = (NECK-at) @ rot / scale
    neck_form = limb([neck-.032*Y, (0,-.133,.018)], [.059,.074])
    whole = blend(.032, blend(.015, skull, nose), neck_form)
    add("head", tone, skin(whole, (-.26,-.425,-.300), (.26,.255,.27), .010, 1580), "skin",
        blushed(tone, warm, [((.123,-.088,-.148), [.063,.040,.078], .65, 3),
                             ((0,tip[0],tip[1]), [.049,.036,.039], tip[2], 3)]))
    for s in (-1, 1):
        ear(member, tone, warm, (ear_x,-.060,.001), 1.08, s)
    f = look(Quick(skull, (-.25,-.30,-.25), (.25,.25,.25)), (0,0,0))
    details(f)
    for bit in member.bits[start:]:
        bit[0] += "_" + key
        member.joints[bit[0]] = NECK.copy()
        bit[2] = bit[2] @ rot.T * scale + at
        bit[3] = bit[3] @ rot.T


def knit():
    # Folded cuff, then the soft crown slouching back to one side.
    for cuff, color, profile in [
            (True, "#F0DBB7", [(.201,.045), (.225,.035), (.239,.040), (.246,.055),
                               (.244,.107), (.238,.123), (.228,.127), (.212,.116)]),
            (False, "#DBC198", [(.174,.066), (.228,.093), (.232,.125), (.225,.162), (.218,.208),
                                (.201,.246), (.168,.278), (.116,.300), (.059,.306), (0,.301)])]:
        count = 88 if cuff else 64
        rib = np.arange(count) % 2
        a = np.arange(count)*2*pi/count
        rows = []
        for radius,y in profile:
            t = np.clip((y-.126)/.185, 0, 1)
            angle = a + .15*t
            r = radius*(.983+.034*rib)
            x = np.sin(angle)*r-.039*t*t
            z = -.971*np.cos(angle)*r
            drop = .350*z + .012*x + radius*.027*np.sin(3*a+.6)
            rows.append(np.c_[x, y-drop+.014*(1-t), z+.021+.058*t*t])
        shades = np.tile(.79+.27*rib if cuff else .86+.18*rib, len(rows))
        add("head", color, sheet(rows, last=None if cuff else Y, out=(0,.127,.03)), "cloth",
            lambda p, n: shades)


def delighted(f):
    Eyes(member, f, .083,-.014,.047,.054, iris="#447272", ink="#1E1A23", lash="#392125",
         lid=1.0, smile=.045, pupil=.70, big=1.02, look=(-.003,.005), line=.006, lashes=1)
    smile(f)
    for s in (-1, 1):
        brow(member, f, "#713424", [(s*.035,.054), (s*.062,.069), (s*.095,.072+s*.005),
                                     (s*.132,.052)], .0108)
        stroke(f, "#954C39", [(.053,.038),(.078,.049),(.103,.046),(.122,.031)],.002,side=s)
        stroke(f, "#993B2F", [(.061,-.096),(.069,-.100),(.073,-.111)],.002,side=s)
        for x,y,r in ((.103,-.087,.004), (.124,-.078,.0035), (.139,-.095,.005), (.119,-.100,.002)):
            add("head", "#95422F", f.dot(x*s,y+.004*s,r,.0017,sides=6), "skin")
    knit()
    # Tousled ends under the turn-up. Alternate broad auburn curls with finer tips.
    center = A([0,.012,.027])
    tuft = tresses(member, center)
    colors = ("#843B22", "#AB532B", "#914125", "#BB612F")
    for s in (-1, 1):
        tuft(colors[2], A([(.175,.072,-.012),(.211,.037,-.015),(.219,.003,-.017),
                           (.215,-.045,-.047)])*[s,1,1],.035,.55,2,6)
        tuft(colors[0], A([(.178,.053,.010),(.213,.003,.031),(.199,-.046,.046),
                           (.178,-.095,.061)])*[s,1,1],.058,.49,2)
    for i,a in enumerate(np.linspace(1.26, 5.02, 14)):
        back = .5-.5*cos(a)
        q = []
        for h,r,turn in ((.055,.178,0), (-.018,.181,.06), (-.078,.189,0),
                         (-.126,.204,-.09), (-.165,.221,-.18)):
            u = a+turn+.04*sin(i*4)
            q.append([sin(u)*r,h*back+.013*cos(i*2),.024-cos(u)*r])
        tuft(colors[i%4], q, .056, .59, 2, 8, root=.73, tip=.10)
    for s in (-1, 1):
        for i in range(2):
            q = A([(.126,.120,-.091), (.177,.070,-.108), (.199,.014,-.091),
                   (.206,-.039,-.078), (.190,-.086,-.091)]) * [s,1,1]
            q[:,2] += i*.037
            q[:,0] += i*s*.015
            q[-1] += [s*i*.032,i*.038,i*.036]
            tuft(colors[1+i], q, .041, .57, 2)
    for i,path in enumerate([
            [(-.103,.134,-.116),(-.137,.092,-.134),(-.163,.058,-.142),(-.173,.026,-.131)],
            [(-.084,.152,-.139),(-.098,.128,-.150),(-.133,.107,-.158),(-.169,.071,-.143)],
            [(-.039,.154,-.142),(-.055,.125,-.166),(-.042,.090,-.187),(-.011,.061,-.196)],
            [(-.016,.162,-.153),(.034,.133,-.163),(.094,.117,-.159),(.142,.102,-.143)],
            [(.097,.149,-.122),(.132,.108,-.145),(.172,.080,-.133),(.184,.026,-.126)]]):
        tuft(colors[i%4], path, .029, .51, 3, root=.50)
    for s in (-1, 1):
        tuft(colors[3], A([(.185,.082,-.107),(.218,.030,-.078),(.228,-.007,-.047),
                           (.246,-.031,-.068)])*[s,1,1], .021, .64, 3)


def head_a():
    skull = cheeks(.204,.195,.204, (.089,-.091,-.045,.124,.105,.132),
                   ((0,-.154,-.076), (.121,.069,.104)))
    nose = blend(.014, egg((0,-.067,-.205), (.030,.021,.029)),
                 egg((0,-.049,-.187), (.016,.037,.019), pitch(.35)))
    portrait("a", A([0,1.292,-.012]), 1.09, roll(.059) @ yaw(.06) @ pitch(.128),
             skull, nose, "#D79365", "#E65647", .210, (-.066,-.228,.53), delighted)


def hair_up():
    # Each wave runs from the hairline up to the elastic, over a sloping crown.
    center = A([0,.018,.020])
    colors = ["#231D28", "#322736", "#292331", "#40313C"]
    axis = unit(A([-.09,.81,.59]))
    across = unit(np.cross(axis, Z))
    back = np.cross(across, axis)

    def wave(a, t, puff):
        angle = a + .31*t
        h = -.35+.31*cos(a)+.28*cos(2*a) + .034*sin(3*a)
        h += (1.31-h)*t
        u = (sin(angle)*across - cos(angle)*back)*cos(h)+axis*sin(h)
        return center + u*(A([.205,.216,.210])+puff)

    rows = [[wave(a,t,0) for a in np.arange(32)*pi/16] for t in np.linspace(0,1,9)]
    rows.insert(0, center + .78*(A(rows[0])-center))
    add("head", "#18151F", sheet(rows, out=center), "satin")
    tuft = tresses(member,center)
    for i in range(18):
        a = i*pi/9
        q = [wave(a,t,-.014+.032*sin(pi*t)**.5) for t in np.linspace(.0,1,8)]
        tuft(colors[i%4],q,.047,.55,1,8,root=.36,tip=.17,belly=.31)
    # Fine arcs break the edge of the bun, where the wind caught the shorter hair.
    for s in (-1, 1):
        for i in range(2):
            a = s*(.30+i*.59)
            q = [wave(a+.12*cos(t*pi),t,.050*sin(t*pi)-.008) for t in np.linspace(0,.91,9)]
            tuft(colors[(i+1)%4],q,.019,.61,1,8,root=.22)
    bun = center+axis*.247
    r = np.column_stack([across,axis,back])
    add("head", "#AB6334", turn([(.081,-.016),(.102,-.009),(.103,.013),(.076,.024)],
                                24, r, center+axis*.213), "satin")
    twist = tresses(member,bun)
    for i in range(9):
        q = []
        for t in np.linspace(0,1,10):
            a = i*2*pi/9 + 2.2*t
            radius = .118*sin(.39+2.72*t)**.8
            q.append(bun + r@[cos(a)*radius, -.060+.134*t, sin(a)*radius*.92])
        twist(colors[(i+2)%4], q, .056,.73,1,8,root=.43,tip=.20,belly=.43)
    for i in range(3):
        a = i*2*pi/3
        q = [bun+r@[.087*(1-t)*cos(a+2*t), .052+.031*t, .087*(1-t)*sin(a+2*t)] for t in np.linspace(0,1,7)]
        twist(colors[i],q,.031,.60,1,8)
    tuft(colors[1], [(-.115,.161,-.052),(-.083,.163,-.118),(-.034,.162,-.151),
                     (.025,.143,-.157),(.046,.110,-.164),(.034,.087,-.168)],.016,.65,3,6)
    tuft(colors[3], [(.115,.124,-.104),(.178,.083,-.120),(.202,.017,-.109),
                     (.205,-.053,-.098),(.222,-.069,-.100)],.012,.68,3,6)
    for s in (-1, 1):
        q = A([(.126,.140,-.113), (.180,.068,-.102), (.196,.008,-.100),
               (.177,-.046,-.125), (.193,-.108,-.104), (.182,-.146,-.083)])*[s,1,1]
        q[:,1] += s*.020
        tuft(colors[2],q,.024,.61,3,8)
        q[:,2] += .034
        q[:,0] += s*.013
        q[-2:,0] -= s*.027
        tuft(colors[1],q[:-1],.016,.61,3,6)


def wry(f):
    Eyes(member, f, .078,-.019,.044,.047, iris="#AE6832", ink="#180F18", lash="#1F131D",
         lid=.72, tilt=.09, smile=.12, pupil=.70, big=.973, look=(.004,.003), line=.0068, lashes=1)
    for s in (-1, 1):
        rise = .031 if s < 0 else 0
        brow(member, f, "#211522", [(s*.029,.042+rise*.43), (s*.060,.054+rise),
                                     (s*.098,.058+rise), (s*.140,.035)],.011)
        stroke(f, "#4D2320", [(.036,.011),(.061,.024),(.096,.027),(.123,.012)],.003,side=s)
        stroke(f, "#622927", [(.052,-.066),(.073,-.073),(.096,-.071),(.114,-.059)],.002,side=s)
        c = A([s*.213,-.103,-.012])
        add("head", BRASS, turn([(0,-.008),(.011,-.003),(.012,.004),(.009,.010),(0,.012)],
                                 12, pitch(-pi/2), c), "metal")
        ring = c + np.c_[oval((0,-.018), .015,.019,16),np.zeros(16)]@yaw(s*.46).T
        add("head", BRASS, loop(closed(ring),.0045,None,5, yaw(s*.46)@Z), "metal")
    line = [(-.070,-.124),(-.037,-.145),(.005,-.151),(.040,-.147),(.063,-.137)]
    stroke(f, "#B4584C", A(line)*[.86,1]-[0,.009], .010,.003)
    stroke(f, "#742D30", A(line)*[.91,1]+[0,.005], .006,.004)
    stroke(f, "#391621", line, .005,.009)
    stroke(f, "#502023", [(-.066,-.116),(-.071,-.123),(-.070,-.135)],.0027)
    add("head", "#441E21", f.dot(.129,-.095,.005,.0018,sides=7),"skin")
    hair_up()


def head_b():
    skull = cheeks(.189,.188,.213, (.073,-.101,-.050,.112,.113,.121),
                   ((0,-.178,-.082), (.103,.074,.101)))
    nose = blend(.014, egg((0,-.079,-.198),(.035,.026,.031)),
                 limb([(0,-.021,-.168),(0,-.077,-.191)],[.016,.022]),
                 *[egg((s*.026,-.085,-.190),(.018,.016,.021)) for s in (-1, 1)])
    portrait("b", A([0,1.322,-.013]), 1.075, roll(-.060) @ yaw(-.076) @ pitch(.068),
             skull, nose, "#844631", "#B44238", .192, (-.080,-.222,.35), wry)


def sunhat():
    # Sun-softened canvas. The edge dips over one ear and turns back at the other.
    def circle(r, y, flex=0, sides=48):
        a = np.arange(sides)*2*pi/sides
        wave = .024*np.sin(2*a+.6) + .015*np.cos(3*a+.4) + .026*np.sin(a)
        wave += .052*np.maximum(np.cos(a),0)**3
        # Two thumb dents where the crown gets grabbed.
        pinch = np.maximum(np.cos(4*a),0)**3 * max(0,1-abs(y-.21)/.076)
        width = r*(1+.03*flex*np.cos(3*a)-.052*pinch)
        return np.c_[width*np.sin(a), y+flex*wave+.024*np.cos(a)*r/.23,
                     .020-.97*width*np.cos(a)]

    rows = [circle(r,y,t) for r,y,t in [
        (.154,.067,0),(.232,.060,.03),(.289,.041,.29),(.347,.019,.74),(.365,.020,1),
        (.370,.027,1),(.367,.036,1),(.352,.037,.84),(.298,.052,.34),(.232,.085,.02),
        (.222,.101,0),(.214,.174,0),(.210,.209,0),(.192,.242,0),(.168,.255,0),(.141,.254,0),
        (.107,.240,0),(.058,.233,0),(0,.236,0)]]
    colors = (["#B78B55"]*4 + ["#99643F","#CC8D4E","#F0BD78","#E6B774"] +
              ["#F7D597"]*7 + ["#EFC888","#D9AD72","#D9AB6B","#E7BE7E"])
    add("head", OAT, sheet(rows, last=Y, out=(0,.14,0)), "cloth",
        lambda p,n: np.repeat(A([hex_rgb(c) for c in colors])/255,48,axis=0))
    for i in (7,14):
        add("head", "#A97040", run(closed(rows[i]), np.tile(Y,(49,1)),.0024,.022,.27,.0014))
    # Narrow woven ridges on the straw, following the wave in the brim.
    for w in (.60,.28):
        path = closed(w*rows[7] + (1-w)*rows[8] + Y*.0007)
        add("head", "#DCA25C", loop(path,.0026,.0016,4,Y))
    # The ribbon is cut on the bias and flattened into two tails at the join.
    band_rows = [circle(r,y,0,32) for r,y in [
        (.221,.085),(.231,.087),(.230,.097),(.224,.134),(.221,.143),(.211,.144)]]
    add("head", "#366365", sheet(band_rows, out=(0,.12,.02)))
    add("head", "#72A09A", loop(closed(band_rows[2]),.0032,.0025,5,Y))
    p = A([[-.215,.084,-.043],[-.229,.095,-.044],[-.229,.139,-.044],[-.217,.143,-.044]])
    add("head", "#578784", sweep(p,.017,.007,8,X))
    for s in (-1, 1):
        p = A([[-.210,.12,-.049],[-.237,.109,-.029],[-.250,.095,.020],
               [-.236,.092+s*.008,.068+s*.022]])
        add("head", "#497977" if s<0 else "#305254", sweep(p,.018,.004,6,X))


def hopeful(f):
    Eyes(member, f, .083,-.015,.042,.046, iris="#658394", ink="#24212B", lash="#553434",
         lid=.75, smile=.21, pupil=.67, big=.93, look=(-.003,.006), line=.0058,lashes=0)
    white = ("#D5D3CF", "#EFECE1", "#FFFDF0", "#E3E1DA")
    tuft = tresses(member,(0,0,.017))
    stroke(f,"#7A3431",[(-.071,-.135),(-.041,-.155),(0,-.162),(.041,-.153),(.071,-.131)],.004,.004)
    stroke(f,"#C36753",[(-.042,-.163),(.0,-.172),(.042,-.161)],.005)
    for s in (-1, 1):
        for path, width in [
                ([(.039,.010),(.066,.029),(.097,.029),(.124,.014)],.003),
                ([(.044,-.056),(.070,-.065),(.102,-.062),(.126,-.042)],.0023),
                ([(.132,-.013),(.145,-.007),(.157,-.006)],.0019),
                ([(.132,-.021),(.148,-.021),(.163,-.026)],.0021),
                ([(.131,-.031),(.143,-.038),(.153,-.049)],.0016),
                ([(.070,-.088),(.095,-.106),(.103,-.136),(.098,-.148)],.0028)]:
            stroke(f,"#B3674E",path,width,side=s)
        for x,y,r in ((.111,-.090,.004),(.146,-.073,.003),(.137,-.093,.0025),(.159,-.087,.004)):
            add("head", "#BC7251", f.dot(x*s,y+.004*s,r,.0013,sides=5), "skin")
        for i in range(3):
            q = A([(.019,.049),(.054,.065),(.082,.071),(.115,.059),(.148,.042)])
            q[:,1] += .008*i+.006*s
            q[:,0] += (i-1)*.008
            p,n = f.at(q[:,0]*s,q[:,1])
            tuft(white[i],p+n*(.004+.003*i),.017,.64,2,8,root=.17)
        # The upper lip is brushed outwards in short overlapping waves.
        for i,(path,r,lift) in enumerate([
                ([(-.004,-.107),(.042,-.114),(.078,-.130),(.105,-.139),(.125,-.134)],.037,.017),
                ([(-.002,-.122),(.034,-.126),(.065,-.136),(.090,-.146),(.115,-.148)],.027,.021),
                ([(-.004,-.107),(.037,-.110),(.079,-.124),(.118,-.123),(.150,-.098)],.031,.030),
                ([(.012,-.100),(.042,-.104),(.084,-.115),(.116,-.111),(.134,-.096)],.022,.031),
                ([(-.004,-.116),(.034,-.119),(.075,-.135),(.106,-.139),(.132,-.121)],.015,.047)]):
            q = A(path)
            p,n = f.at(q[:,0]*s,q[:,1])
            out = lift + .008*np.sin(np.linspace(0,pi,5))
            tuft(white[(i+2)%4], p+n*out[:,None], r,.72,3,8,root=.46,tip=.05)
    sunhat()


def head_c():
    skull = cheeks(.206,.201,.202, (.082,-.099,-.039,.121,.104,.133),
                   ((0,-.167,-.079), (.123,.073,.114)))
    nose = blend(.015, egg((0,-.074,-.218),(.045,.034,.045)),
                 limb([(0,.001,-.177),(0,-.063,-.208)], [.018,.027]),
                 *[egg((s*.034,-.082,-.201),(.020,.018,.025)) for s in (-1, 1)])
    portrait("c", A([0,1.301,-.013]), 1.09, roll(.045) @ yaw(.065) @ pitch(.244),
             skull, nose, "#F0B58A", "#E25642", .210, (-.076,-.249,.76), hopeful)


def stand():
    # Settle the weight over the straight leg and let the relaxed boot turn out.
    def place(part, p):
        if not part.startswith("leg"):
            t = np.interp(p[:,1],[.38,.57,1.03],[.014,.030,.039])
            p[:,0] += t
        p *= 1.036

    for part, _, p, _, _, _ in member.bits:
        place(part, p)
    for part, joint in member.joints.items():
        place(part, joint.reshape(1,3))


def write():
    # Remove the warm cast of the contact shadows before the game dyes the wool.
    member.bake()
    for _, finish, _, _, _, colors in member.bits:
        if finish == "poncho":
            colors[:] = colors.mean(axis=1, keepdims=True)
    member.write(bake=False)
    for key in "abc":
        bits = [b for b in member.bits if not b[0].startswith(("head","eyes")) or b[0].endswith("_"+key)]
        surfaces = len({(b[0],b[1]) for b in bits})
        extent = np.ptp(np.concatenate([b[2] for b in bits]), axis=0)
        print(f"  {key} including blink: {sum(len(b[4]) for b in bits):,} triangles, "
              f"{surfaces} surfaces, {extent.round(4)} m")


if __name__ == "__main__":
    head_a()
    head_b()
    head_c()
    under()
    poncho()
    mug()
    for side in (-1, 1):
        arm(side)
        walking(side)
    stand()
    write()
