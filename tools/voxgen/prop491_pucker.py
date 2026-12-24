"""The things on Pucker Lake's south beach and at the North Drain, for scripts/world/pucker_props.gd.
Run it for all of them, or name some: python prop491_pucker.py chair hut. Rounded, worn and cared for:
somebody has painted that chair every spring for eleven years."""
from prop491_kit import *

MAKERS = {}


def prop(f):
    MAKERS[f.__name__] = f
    return f


def life_ring(p, c, rot, size=.27, part="body"):
    torus(p, part, [CORAL, WHITE], c, size, size * .27, rot, 8, 3, 9)
    a = np.linspace(0, 2 * pi, 33)
    r = size * 1.27 + .022 * np.abs(np.sin(a * 2))
    p.put(ROPE, loop(np.c_[r * np.cos(a), 0 * a, r * np.sin(a)] @ rot.T + A(c), .010, sides=5, normal=rot @ Y), "cloth", part)


@prop
def chair():
    p = Prop("chair", shade=(.76, .66, .68))
    # Four splayed legs. The front pair carries the armrests, the back pair the back.
    for s in (-1, 1):
        p.put(WHITE, beam((s * .72, .03, -.60), (s * .41, 1.70, -.14), .10, .10, .018))
        p.put(WHITE, beam((s * .72, .03, .78), (s * .41, 1.70, .38), .10, .10, .018))
        for z in (-.60, .78):  # feet, worn to the wood
            p.put(WOOD, slab((s * .72, .035, z), (.20, .07, .20), .022))
        side = lambda y, back: A([s * (.72 - .31 * (y - .03) / 1.67), y, (.78 - .40 * (y - .03) / 1.67) if back else (-.60 + .46 * (y - .03) / 1.67)])
        p.put(WHITE, beam(side(.34, 0), side(1.12, 1), .035, .075))
        p.put(WHITE, beam(side(.34, 1) + [s * .03, 0, 0], side(1.12, 0) + [s * .03, 0, 0], .035, .075))
        for y in (.26, 1.19):
            p.put(WHITE, beam(side(y, 0), side(y, 1), .040, .085))
        p.put(WHITE, beam(side(1.375, 0), side(1.375, 1), .085, .040))  # what the seat lies on
        # The armrest, its paint rubbed off where a hand lies.
        p.put(WHITE, slab((s * .355, 1.725, .02), (.135, .050, .66), .018))
        p.put(WOOD_LIT, slab((s * .345, 1.7485, -.15), (.088, .0030, .17), .0012), vary=0)
        p.put(WHITE, beam((s * .385, 1.40, .30), (s * .37, 2.10, .43), .065, .055, .016))
        for y, z in ((1.725, -.325), (.26, -.60)):
            p.put(STEEL, turn([(.022, 0), (.020, .010), (0, .014)], 8, FWD, side(.26, 0) + [0, 0, -.052] if y < 1 else (s * .355, y, z + .015)), "metal")
    p.put(WHITE, beam((-.66, .40, .69), (.66, .40, .69), .085, .040))
    p.put(WHITE, beam((-.52, 1.16, .51), (.52, 1.16, .51), .085, .040))
    p.put(WHITE, beam((-.51, 1.17, -.30), (.51, 1.17, -.30), .085, .040))
    for i in range(4):  # the seat, worn pale
        p.put(WHITE, slab((0, 1.425, -.075 + i * .125), (.98, .050, .118), .016))
    p.put(WHITE, slab((0, 1.355, -.13), (.93, .090, .036)))
    for i in range(3):  # the footrest: bare in the middle after eleven years of the same two boots
        p.put(WHITE, slab((0, 1.228, -.395 + i * .115), (.98, .044, .108), .014))
        p.put(WOOD_LIT, slab((0, 1.2495, -.395 + i * .115), (.46 - .05 * abs(i - 1), .0030, .088), .0012), vary=.03)
    for i in range(5):  # the back's slats, the middle one tallest
        x = (i - 2) * .135
        top = 2.27 - 1.6 * x * x
        p.put(WHITE, beam((x, 1.46, .335), (x, top, .455 + .14 * (top - 2.2)), .118, .032, .016))
    arc = np.linspace(-1, 1, 9)
    p.put(WHITE, sweep(np.c_[arc * .40, 2.12 - .10 * arc**2, .475 - .02 * arc**2], .045, .024, 8, Z))
    # The ladder up to the footrest.
    for s in (-1, 1):
        p.put(WHITE, beam((s * .25, .0, -.93), (s * .25, 1.27, -.47), .055, .075, .014))
    for i in range(5):
        t = (i + .75) / 5.4
        p.put(WOOD_LIT if i in (1, 2) else WHITE, slab((0, 1.27 * t, -.93 + .46 * t), (.50, .038, .085), .014))
    # The umbrella leans back, so it shades her and shows her.
    p.put(WOOD_DARK, pole((0, 1.10, .555), (0, 3.52, .60), .030, .026, 9))
    for y in (1.16, 1.98):
        p.put(STEEL_DARK, turn([(.036, -.03), (.044, -.024), (.044, .024), (.036, .03)], 12, I3, (0, y, .56)), "metal")
    tip = pitch(.24)
    canopy(p, "body", [CORAL, WHITE], (0, 3.08, .62), 1.00, .40, 10, tip, .13)
    for i in range(10):
        a = i * 2 * pi / 10
        rib = A([[0, .375, 0], [.55 * cos(a), .235, .55 * sin(a)], [.975 * cos(a), -.018, .975 * sin(a)]]) @ tip.T + [0, 3.08, .62]
        p.put(WOOD_DARK, sweep(rib, .008, None, 4, Y))
    p.put(WOOD, turn([(.02, 0), (.045, .03), (.035, .075), (0, .092)], 10, tip, A([0, .385, 0]) @ tip.T + [0, 3.08, .62]))
    # A towel on the arm, a ring on the side, and the pot of white from this spring.
    x, c = stripes(.115, ((-.80, -.55), (-.35, .35), (.55, .80)), "#4FA3A0", WHITE)
    path = A([(-.293, 1.55), (-.286, 1.70), (-.300, 1.758), (-.355, 1.762), (-.420, 1.752), (-.434, 1.68), (-.440, 1.50), (-.452, 1.30)])
    striped(p, "body", np.stack([np.c_[np.full(len(x), u), np.full(len(x), v), x + .19] for u, v in path]), .014, c)
    life_ring(p, (.665, .74, .10), spin(-pi / 2 + .18), .25)
    p.put(STEEL, turn([(0, 0), (.070, 0), (.074, .008), (.074, .125), (.080, .132), (.080, .142), (.066, .142), (.064, .110)], 14, I3, (-.44, 0, -.52)), "metal")
    p.put(WHITE, turn([(.066, 0), (.03, .003), (0, .004)], 14, I3, (-.44, .112, -.52)), "gloss")
    p.put(WHITE, turn([(.0750, 0), (.0765, .02), (.0765, .06), (.0750, .075)], 14, I3, (-.44, .062, -.52)))
    p.put(WOOD, pole((-.41, .10, -.50), (-.33, .27, -.44), .013, .010, 6))
    p.done()


@prop
def hut():
    p = Prop("hut", {"flame": (.70, 1.555, -.64)}, shade=(.68, .56, .57))
    W, D, H = .60, .54, 1.92
    p.put(WOOD_DARK, slab((0, .05, 0), (1.34, .10, 1.24), .025))
    p.put("#4B3A38", slab((0, 1.0, .06), (1.12, 1.84, .90), .01), "cloth")  # the dark inside
    stripe = lambda i: "#58A5A1" if i % 2 else WHITE
    for i in range(9):  # the back
        x = (i - 4) * .133
        p.put(stripe(i), slab((x, .10 + (H + .36 * (1 - abs(x) / .62)) / 2, D - .01), (.126, H + .36 * (1 - abs(x) / .62), .040), .013))
        if abs(i - 4) >= 3:  # the front, either side of the hatch
            p.put(stripe(i), slab((x, .10 + H / 2, -D + .01), (.126, H, .040), .013))
        else:
            gable = .36 * (1 - abs(x) / .62)
            p.put(stripe(i), slab((x, 1.755 + (.26 + gable) / 2, -D + .01), (.126, .26 + gable, .040), .013))
            p.put(stripe(i), slab((x, .53, -D + .015), (.126, .88, .040), .013))
    for s in (-1, 1):
        for i in range(8):
            p.put(stripe(i), slab((s * W, .10 + H / 2, (i - 3.5) * .134), (.040, H, .126), .013))
        for z in (-D, D):
            p.put(WHITE, slab((s * W, .10 + H / 2, z), (.080, H, .080), .020))
        p.put(WOOD, slab((s * .355, 1.36, -D - .015), (.060, .80, .060), .016))  # the hatch's frame
    p.put(WOOD, slab((0, 1.765, -D - .015), (.77, .065, .065), .016))
    for s in (-1, 1):  # Boards up the slope of the roof, over the ends of the others.
        for z in (-D - .012, D + .012):
            p.put(WHITE, beam((s * .01, 2.435, z), (s * .635, 2.007, z), .150, .034))
    for y in (.24, .80):
        p.put(WHITE, slab((0, y, -D - .018), (.64, .075, .028)))
    p.put(WHITE, beam((-.27, .27, -D - .018), (.27, .77, -D - .018), .075, .026))
    p.put(STEEL, turn([(.026, 0), (.022, .02), (.030, .035), (.020, .05), (0, .054)], 10, FWD, (.25, .60, -D - .003)), "metal")
    # Inside the hatch: a shelf of log books, one a year, and her mug.
    p.put("#6A5148", slab((0, 1.36, -.40), (.66, .74, .02), .004), "cloth")
    p.put(WOOD, slab((0, 1.40, -.455), (.66, .026, .115), .008))
    for i in range(11):
        k = 1 if i < 10 else .92
        p.put([CORAL, "#4F8E8C", CREAM, SUN][i * 3 % 4], slab((-.25 + i * .040, 1.413 + .085 * k, -.46), (.033, .17 * k, .10), .006, spin(-.10 if i == 10 else 0)))
    # The sill, the radio on it, and the mug.
    p.put(WOOD_LIT, slab((0, .985, -D - .075), (.80, .045, .20), .018))
    at = A([-.13, 1.094, -D - .085])
    p.put(CORAL, slab(at, (.27, .175, .105), .030), "gloss")
    p.put(CREAM, slab(at + [-.045, .005, -.052], (.135, .110, .010), .004))
    for i in range(4):
        p.put(WOOD_DARK, slab(at + [-.045, -.030 + i * .023, -.058], (.105, .0075, .006), .002), vary=0)
    for y in (.030, -.032):
        p.put(CREAM, turn([(.025, 0), (.022, .016), (0, .019)], 12, FWD, at + [.080, y, -.050]), "gloss")
    p.put(STEEL, pole(at + [.105, .07, .02], at + [.205, .33, .03], .0055, .004, 5), "metal")
    p.put(STEEL, sweep(at + smooth_path(A([[-.09, .085, 0], [-.085, .122, 0], [0, .132, 0], [.05, .122, 0], [.055, .085, 0]]), 2), .008, None, 5, Z), "metal")
    p.put(WHITE, turn([(0, 0), (.034, 0), (.038, .008), (.038, .075), (.033, .078), (.031, .05), (0, .048)], 12, I3, (.20, 1.007, -D - .085)), "gloss")
    p.put(WHITE, hoop((.245, 1.045, -D - .085), .021, .007, pitch(pi / 2), 10), "gloss")
    # The board over the hatch: the number and the lake's word are painted later.
    p.put(WOOD, slab((0, 1.985, -D - .035), (.70, .33, .030), .014))
    p.put(CREAM, slab((0, 1.985, -D - .050), (.64, .27, .022), .010), vary=0)
    # The roof: two slopes of round shingles.
    drop = .60
    for s in (-1, 1):
        lean = spin(-s * drop)
        way, up = A([s * cos(drop), -sin(drop), 0]), A([s * sin(drop), cos(drop), 0])
        top = A([0, 2.545, 0])
        p.put(WOOD_DARK, slab(top + way * .455, (.92, .034, 1.42), .012, lean))
        for z in (-.725, .725):
            p.put(WHITE, slab(top + way * .455 + up * .01 + [0, 0, z], (.95, .085, .036), .012, lean))
        for row in range(5):
            for i in range(8 + row % 2):
                z = (i - (7 + row % 2) / 2) * .178
                wide = .168 if row % 2 == 0 or 0 < i < 8 else .085
                z += 0 if wide > .1 else (.042 if i == 0 else -.042)
                far = .81 - row * .19
                tone = dim(CORAL, 1 + p.rng.uniform(-.12, .10) + .02 * row)
                p.put(tone, slab(top + way * far + up * (.030 + .004 * (i % 2)), (.245, .028, wide), .012, lean @ spin(s * .055)), vary=0)
    p.put(WHITE, slab((0, 2.565, 0), (.13, .060, 1.50), .022))
    # The lantern on its bracket.
    x, z = .70, -.64
    p.put(STEEL_DARK, rope([(.60, 1.80, -.55), (.62, 1.87, -.57), (.68, 1.88, -.62), (x, 1.83, z)], .011), "metal")
    p.put(STEEL_DARK, hoop((x, 1.785, z), .040, .007, pitch(pi / 2) @ spin(0), 12), "metal")
    p.put(STEEL_DARK, turn([(.018, .245), (.040, .235), (.078, .190), (.084, .180), (.060, .176), (0, .176)][::-1], 14, I3, (x, 1.51, z)), "metal")
    p.put(STEEL_DARK, turn([(0, -.045), (.070, -.045), (.078, -.035), (.074, 0), (.050, .006), (0, .006)], 14, I3, (x, 1.51, z)), "metal")
    p.put("#FFF2D0", turn([(.052, 0), (.066, .05), (.066, .12), (.050, .18)], 14, I3, (x, 1.512, z)), "glass")
    for i in range(4):
        a = i * pi / 2 + .4
        p.put(STEEL_DARK, sweep([(x + .056 * cos(a), 1.51, z + .056 * sin(a)), (x + .074 * cos(a), 1.60, z + .074 * sin(a)), (x + .056 * cos(a), 1.69, z + .056 * sin(a))], .006, None, 4, Y), "metal")
    p.put(STEEL_DARK, pole((x, 1.510, z), (x, 1.548, z), .008, sides=6), "metal")  # the wick
    p.add("flame", "#FFC860", turn([(.0, .0), (.024, .012), (.032, .040), (.020, .080), (.006, .115), (0, .120)], 10, I3, (x, 1.530, z)), "glow")
    p.done()


@prop
def towel_rack():
    p = Prop("towel_rack", room=2.0, shade=(.68, .56, .57))
    for s in (-1, 1):
        for z in (-.25, .25):
            p.put(WHITE, slab((s * .74, .80, z), (.060, 1.56, .060), .016))
            p.put(WOOD, slab((s * .74, .022, z), (.092, .044, .092), .014))
        for y in (.20, 1.52):
            p.put(WHITE, slab((s * .74, y, 0), (.040, .060, .50)))
    for z in (-.25, .25):
        p.put(WHITE, slab((0, 1.545, z), (1.52, .065, .045)))
    rail = np.linspace(-.76, .76, 9)
    p.put(CORAL, sweep(np.c_[rail, 1.555 + .06 * np.cos(rail / .76 * pi / 2), 0 * rail], .10, .012, 8, Y), vary=0)
    kinds = [("#4FA3A0", WHITE), (WHITE, CORAL), (SUN, WHITE), (WHITE, "#4FA3A0"), (CORAL, WHITE)]
    bands = [((-.72, -.52), (.52, .72)), ((-.75, -.60), (-.45, .45), (.60, .75)), ((-.25, .25),)]
    n = 0
    for row in range(4):  # four shelves, five piles a shelf, two towels a pile: forty
        y = .235 + row * .335
        for z in (-.125, .125):
            p.put(WOOD_LIT, slab((0, y, z), (1.44, .030, .215), .010))
        for pile in range(5):
            main, second = kinds[(pile + row * 2) % 5]
            for k in range(2):
                folded(p, "body", ((pile - 2) * .283, y + .014 + .052 + k * .103, -.005), (.262, .104, .430), main, second, bands[(pile + row) % 3])
                n += 1
    assert n == 40
    p.done()


@prop
def sign():
    p = Prop("sign", room=2.5, shade=(.70, .60, .60))
    for s in (-1, 1):
        p.put(WHITE, slab((s * .52, .84, .03), (.095, 1.68, .105), .022))
        p.put(CORAL, turn([(.030, 0), (.062, .035), (.058, .075), (.025, .108), (0, .112)], 12, I3, (s * .52, 1.675, .03)))
        for i in range(5):
            a = i * 1.257 + s
            p.put("#B9A79A", stone((s * .52 + .085 * cos(a), .035, .03 + .085 * sin(a)), (.055, .040, .050), i + 9 * (s > 0), .8, 6, 9), "cloth", vary=.10)
    for i in range(4):
        p.put(CREAM, slab(((i % 2) * .012 - .006, .855 + i * .201, -.045), (1.23, .194, .040), .013), vary=.025)
    for y in (.735, 1.578):
        p.put(TEAL, slab((0, y, -.050), (1.32, .062, .060), .018))
    for s in (-1, 1):
        p.put(TEAL, slab((s * .635, 1.156, -.050), (.062, .86, .060), .018))
        for y in (.735, 1.578):
            p.put(STEEL, turn([(.020, 0), (.018, .010), (0, .014)], 9, FWD, (s * .635, y, -.080)), "metal")
    # A crest of five little waves, and a whistle on a nail for whoever is on duty.
    for i in range(5):
        x = (i - 2) * .20
        a = np.linspace(0, pi, 11)
        crest = np.stack([np.c_[x + .098 * k * np.cos(a), 1.60 + .105 * k * np.sin(a) * (1.15 - .06 * abs(i - 2)), np.full(11, -.045)] for k in (.05, .55, 1.0)])
        p.put("#58A5A1", cloth(crest, .034))
        p.put(WHITE, sweep(np.c_[x + .066 * np.cos(a), 1.605 + .070 * np.sin(a) * (1.15 - .06 * abs(i - 2)), np.full(11, -.063)], .010, None, 5, Z), vary=0)
    p.put(CORAL, rope([(.60, .724, -.081), (.555, .56, -.095), (.60, .453, -.095), (.645, .56, -.095), (.60, .724, -.081)], .006), "cloth")
    p.put(STEEL, stone((.60, .435, -.095), (.036, .026, .016), 3, .9, 6, 10, 0), "metal")
    p.put(STEEL, slab((.628, .447, -.095), (.045, .018, .020), .005), "metal")
    p.done()


@prop
def float_line():
    p = Prop("float_line", room=2.0)
    x = np.linspace(-2.93, 2.93, 49)
    rope_y = .095 - .012 * np.cos(x * 2 * pi / .45)
    p.put(ROPE, sweep(np.c_[x, rope_y, .05 * np.sin(x * 1.1)], .013, None, 5, Y), "cloth")
    dyes = [CORAL, WHITE, "#4FA3A0", SUN, WHITE]
    for i in range(13):
        at = A([(i - 6) * .45, .105, .05 * sin((i - 6) * .495)])
        big = 1.0 if i % 2 == 0 else .82
        way = SIDE @ spin(.10 * sin(i * 2.4)) @ I3
        prof = A([(.020, -.150), (.050, -.146), (.088, -.105), (.105, -.045), (.105, .045), (.088, .105), (.050, .146), (.020, .150)]) * big
        shape = turn(prof, 14, way, at)
        dye = dyes[i % 5]
        p.put(dye, shape, "satin", tint=lambda q, n: 1 + .10 * n[:, 1])
        p.put(WHITE if dye != WHITE else CORAL, turn([(.1045 * big, -.030 * big), (.1085 * big, -.024 * big), (.1085 * big, .024 * big), (.1045 * big, .030 * big)], 14, way, at))
        for s in (-1, 1):
            p.put(ROPE, stone(at + way @ A([0, s * .165 * big, 0]), (.026, .026, .026), i, 1, 5, 7, 0), "cloth")
    low = min(b[2][:, 1].min() for b in p.bits)
    for b in p.bits:
        b[2][:, 1] -= low
    for s in (-1, 1):
        p.put(STEEL, hoop((s * 2.945, .095 - low, .05 * sin(s * 3.2)), .040, .010, pitch(pi / 2), 14), "metal")
    p.done()


@prop
def buoy():
    p = Prop("buoy", room=2.0)
    p.put(TEAL, turn([(0, 0), (.10, 0), (.17, .030), (.235, .110), (.250, .200), (.250, .218)], 24), "satin")
    p.put(WHITE, turn([(.250, .216), (.262, .222), (.264, .250), (.262, .278), (.245, .288)], 24))
    p.put(CORAL, turn([(.246, .286), (.238, .30), (.170, .50), (.125, .62), (.110, .640), (.062, .652)], 24), "satin", tint=lambda q, n: 1 + .08 * n[:, 1])
    p.put(WHITE, turn([(.1705, .497), (.180, .500), (.156, .562), (.145, .564)], 24))
    p.put(STEEL, turn([(.062, .645), (.060, .690), (.034, .705), (0, .708)], 14), "metal")
    p.put(STEEL, hoop((0, .765, 0), .058, .014, pitch(pi / 2), 16, 6), "metal")
    lean = pitch(.327)
    for back in (0, 1):
        r = yaw(pi * back)
        at = A([0, .395, -.224])
        p.put(WHITE, turn([(.093, -.03), (.096, .004), (.086, .013), (0, .014)], 20, r @ lean @ FWD, r @ at), vary=0)
        p.put(STEEL_DARK, hoop(r @ (at + lean @ A([0, 0, -.006])), .091, .008, r @ lean @ FWD, 20), "metal")
    a = np.linspace(0, 2 * pi, 41)
    dip = .262 + .018 * np.abs(np.sin(a * 2))
    p.put(ROPE, loop(np.c_[dip * np.cos(a), .252 - .040 * np.abs(np.sin(a * 2)), dip * np.sin(a)], .013, sides=5), "cloth")
    for i in range(4):
        p.put(STEEL, stone((.268 * cos(i * pi / 2), .252, .268 * sin(i * pi / 2)), (.022, .022, .022), i, 1, 5, 8, 0), "metal")
    p.done()


@prop
def settling_pan():
    p = Prop("settling_pan", room=2.5)
    W, D, H = 1.16, .68, .34
    p.put(STEEL_DARK, slab((0, .035, 0), (2.30, .05, 1.36), .02), "metal")
    for z in (-.45, .45):
        p.put(WOOD_DARK, slab((0, .035, z), (2.42, .07, .12), .018))
    lean = .16
    for s in (-1, 1):
        p.put(STEEL, slab((0, H / 2 + .05, s * D), (2.36, H - .02, .034), .010, pitch(s * lean)), "metal")
        p.put(STEEL, slab((s * W, H / 2 + .05, 0), (.034, H - .02, 1.40), .010, spin(-s * lean)), "metal")
        for i in range(5):
            y, z = .20, -D - .018
            p.put(STEEL_DARK, slab(((i - 2) * .52, y, s * (D + .020)), (.050, .27, .030), .010, pitch(s * lean)), "metal")
    rim = poly([(-W - .035, -D - .035), (W + .035, -D - .035), (W + .035, D + .035), (-W - .035, D + .035)], .10, 4)
    rim = np.c_[rim[:, 0], np.full(len(rim), H + .035), rim[:, 1]]
    p.put(STEEL, loop(np.vstack([rim, rim[:1]]), .034, .026, 8), "metal", tint=lambda q, n: mix(STEEL, RUST_LIT, .55 * (np.sin(q[:, 0] * 5 + 1) * np.sin(q[:, 2] * 6) > .35)))
    for s in (-1, 1):
        for t in (-1, 1):
            p.put(STEEL_DARK, stone((s * W, .19, t * D), (.062, .165, .062), 1, .8, 6, 8, 0), "metal")
    # Mud, dried in lines: every fill has left its own tidemark round the last puddle.
    nx, nz = 57, 33
    x, z = np.meshgrid(np.linspace(-1.16, 1.16, nx), np.linspace(-.68, .68, nz), indexing="ij")
    far = np.sqrt(((x - .28) / 1.02)**2 + ((z + .06) / .56)**2) + .055 * np.sin(x * 3.1 + 1) * np.cos(z * 4.2) + .03 * np.sin(x * 7 - z * 5)
    step = far * 6.0
    y = .125 + .085 * np.clip(far - .28, 0, 1.2)**.9 + .012 * np.cos(step * 2 * pi)
    g = np.stack([x, y, z], -1)
    pos, nor, idx = sheet(g, False)
    if nor[:, 1].mean() < 0:
        nor = -nor
    f = far.ravel()
    mud = mix(mix("#7E3424", "#C96A35", np.clip(f * 1.05, 0, 1)), "#EBB274", np.clip(np.cos(step.ravel() * 2 * pi) * 1.5 - .5, 0, 1) * np.clip(f * 1.4, 0, .85))
    p.add("body", RUST, (pos, nor, idx), "satin", lambda q, n: mud)
    a = np.linspace(0, 2 * pi, 29)[:-1]
    pool = [np.c_[.28 + k * (.33 + .02 * np.sin(a * 3)) * np.cos(a), np.full(28, .1335), -.06 + k * (.175 + .012 * np.cos(a * 2)) * np.sin(a)] for k in (0, .6, 1)]
    p.put("#C2483F", sheet(np.stack(pool), True, Y, Y, (.28, 0, -.06)), "gloss")
    # What lets it in and what lets it out, and the rake that lies across.
    p.put(STEEL_DARK, turn([(.070, 0), (.070, .20), (.092, .205), (.092, .24), (.060, .24), (.058, .10), (0, .10)], 14, SIDE, (-1.27, .305, .30)), "metal")
    p.put(RUST_LIT, slab((-1.07, .245, .30), (.11, .10, .06), .03, spin(.5)))
    p.put(STEEL_DARK, turn([(.050, 0), (.050, .07), (.066, .075), (.066, .10), (0, .10)], 12, FWD, (.80, .17, -.66)), "metal")
    p.put(CORAL, hoop((.80, .285, -.715), .052, .012, I3, 14), "satin")
    p.put(STEEL, pole((.80, .19, -.715), (.80, .285, -.715), .012, sides=6), "metal")
    p.put(WOOD_LIT, pole((-.95, .405, -.66), (.02, .400, .74), .020, .020, 7))
    way = across((-.95, 0, -.66), (.02, 0, .74))
    at = A([-.86, .405, -.53])
    d = way[:, 1]
    q = unit(np.cross(d, Y))
    p.put(WOOD, beam(at - q * .21, at + q * .21, .050, .050, .014))
    for i in range(6):
        t = at + q * (i - 2.5) * .075
        p.put(WOOD_DARK, pole(t, t - [0, .10, 0], .011, .008, 5))
    p.done()


@prop
def drum():
    axle = A([-.12, .86, 0])
    p = Prop("drum", {"wheel": axle, "stones": axle, "trickle": (.86, 1.4, .1)}, room=2.5)
    # Two trestles and an outer one for the wheel's end.
    for x in (-.92, .60, 1.06):
        for s in (-1, 1):
            p.put(WOOD, beam((x, .03, s * .62), (x, .92, s * .07), .085, .085, .018))
            p.put(WOOD_DARK, slab((x, .03, s * .62), (.14, .06, .17), .018))
        p.put(WOOD, slab((x, .27, 0), (.055, .080, .98)))
        p.put(STEEL_DARK, turn([(.050, -.05), (.082, -.045), (.082, .045), (.050, .05)], 14, SIDE, (x, .86, 0)), "metal")
    for s in (-1, 1):
        p.put(WOOD_DARK, slab((.07, .125, s * .565), (2.12, .080, .060)))
    p.add("wheel", STEEL_DARK, pole((-1.02, .86, 0), (1.17, .86, 0), .036, sides=10), "metal")
    n = 11
    for i in range(n):  # the drum's staves, with room between them to look in
        a = i * 2 * pi / n
        out = A([0, cos(a), sin(a)])
        rot = np.column_stack([X, out, np.cross(X, out)])
        p.put(WOOD_LIT if i % 2 else WOOD, slab(axle + out * .475, (1.30, .038, .125), .012, rot), part="wheel")
    for x in (-.735, -.12, .495):
        p.add("wheel", STEEL, hoop((x, .86, 0), .505, .017, SIDE, 28, 6, .040), "metal")
    for x in (-.755, .515):
        p.put(STEEL_DARK, turn([(.10, -.02), (.10, .02), (.04, .03)], 12, SIDE, (x, .86, 0)), "metal", "wheel")
        for i in range(5):
            a = i * 2 * pi / 5
            p.put(WOOD_DARK, beam((x, .86, 0), (x, .86 + .48 * cos(a), .48 * sin(a)), .040, .060), part="wheel")
    # The water wheel.
    for x in (.70, .955):
        p.add("wheel", TEAL, hoop((x, .86, 0), .52, .026, SIDE, 28, 6, .040), "satin")
        for i in range(4):
            a = i * pi / 2 + .39
            p.put(TEAL, beam((x, .86, 0), (x, .86 + .52 * cos(a), .52 * sin(a)), .030, .050), part="wheel")
    for i in range(8):
        a = i * pi / 4
        out = A([0, cos(a), sin(a)])
        rot = np.column_stack([X, out, np.cross(X, out)]) @ pitch(.45)
        p.put(CORAL if i == 0 else WHITE, slab(A([.8275, .86, 0]) + out * .565, (.235, .165, .024), .008, rot), part="wheel")
    # Limestone, lying at the bottom however fast it turns.
    k = 0
    for x in np.linspace(-.60, .36, 6):
        for z, y in ((-.17, -.305), (.02, -.335), (.20, -.295), (.0, -.17)):
            if y > -.2 and k % 2:
                k += 1
                continue
            j = p.rng.uniform(-.02, .02, 3)
            big = p.rng.uniform(.080, .112)
            pos, nor, idx = stone(A([x, y, z]) + j, (big, big * .86, big), 40 + k, .72, 6, 9, .08)
            down = unit(A([0, y, z]))  # settled on the staves, or on the stones that are
            if y > -.2:
                pos += down * .065
            else:
                skin = np.concatenate([pos, pos[idx].mean(1), pos[idx[:, :2]].mean(1), pos[idx[:, 1:]].mean(1)])
                while True:
                    on = [(skin @ A([0, cos(a), sin(a)]) > .460) & (abs(skin @ A([0, -sin(a), cos(a)])) < .054) for a in np.arange(n) * 2 * pi / n]
                    if np.any(on) or np.hypot(skin[:, 1], skin[:, 2]).max() > .49:
                        break
                    pos, skin = pos + down * .002, skin + down * .002
            p.put("#EDE3CE", (pos + axle, nor, idx), "cloth", "stones", vary=.07)
            k += 1
    # The chute brings the drain's own water to it.
    lean = pitch(-.10)
    p.put(WOOD, slab((.8275, 1.475, .42), (.20, .030, .95), .010, lean))
    for s in (-1, 1):
        p.put(WOOD_LIT, slab((.8275 + s * .105, 1.515, .42), (.030, .110, .95), .010, lean))
        p.put(WOOD_DARK, beam((.8275 + s * .13, .0, .84), (.8275 + s * .09, 1.51, .74), .055, .055))
    p.add("trickle", "#D98A72", slab((.8275, 1.500, .42), (.17, .016, .94), .006, lean), "gloss")
    fall = smooth_path(A([(0, 1.452, -.04), (0, 1.445, -.115), (0, 1.38, -.165), (0, 1.27, -.185), (0, 1.17, -.19)]), 3)
    q = np.linspace(-1, 1, 6)
    p.add("trickle", "#E2A088", cloth(np.stack([np.c_[.8275 + q * .078 * (1 - .035 * i), np.full(6, f[1]), f[2] + .010 * np.cos(q * 6 + i)] for i, f in enumerate(fall)]), .020), "gloss")
    p.done()


@prop
def raft():
    p = Prop("raft", {"reel": (.45, .90, .60)}, room=2.5)
    for x in (-.66, .66):
        for z in (-.48, .48):
            paint = CORAL if x * z > 0 else TEAL
            p.put(paint, turn([(0, -.43), (.165, -.43), (.180, -.418), (.205, -.20), (.212, 0), (.205, .20), (.180, .418), (.165, .43), (0, .43)], 18, FWD, (x, .212, z)))
            for t in (-.28, .28):
                p.put(STEEL_DARK, turn([(.196, -.022), (.2085, -.018), (.2085, .018), (.196, .022)], 18, FWD, (x, .212, z + t)), "metal")
    for x in (-.60, 0, .60):
        p.put(WOOD_DARK, slab((x, .395, 0), (.10, .085, 1.92), .020))
    for i in range(10):
        p.put([WOOD, WOOD_LIT, WOOD][i % 3], slab((.015 * sin(i * 2.6), .465, (i - 4.5) * .2), (1.96 + .02 * sin(i * 4), .062, .188), .020), vary=.09)
    for x in (-.86, .86):  # lashings
        for z in (-.80, -.10, .10, .80):
            r = poly([(-.075, .372), (.075, .372), (.075, .510), (-.075, .510)], .03, 2)
            for k in (-1, 1):
                q = np.c_[np.full(len(r), x + k * .016), r[:, 1], z + r[:, 0]]
                p.put(ROPE, loop(np.vstack([q, q[:1]]), .013, sides=4, normal=X), "cloth")
    # The reel, its line, and the little crane that lets the lead down clear of the edge.
    for s in (-1, 1):
        p.put(WOOD_LIT, beam((.45 + s * .21, .49, .50), (.45 + s * .21, .95, .60), .050, .065))
        p.put(WOOD_LIT, beam((.45 + s * .21, .49, .76), (.45 + s * .21, .95, .60), .050, .065))
        p.put(STEEL_DARK, turn([(.045, -.035), (.045, .035)], 10, SIDE, (.45 + s * .21, .90, .60)), "metal")
        p.put(CORAL, turn([(0, -.012), (.165, -.012), (.172, 0), (.165, .012), (0, .012)], 20, SIDE, (.45 + s * .145, .90, .60)), part="reel")
    p.add("reel", ROPE, turn([(.10, -.135), (.125, -.13)] + [(.125 + .012 * (i % 2), -.12 + i * .02) for i in range(13)] + [(.10, .135)], 16, SIDE, (.45, .90, .60)), "cloth")
    p.add("reel", STEEL_DARK, pole((.18, .90, .60), (.75, .90, .60), .018, sides=7), "metal")
    p.add("reel", STEEL_DARK, beam((.74, .90, .60), (.74, 1.03, .60), .025, .035), "metal")
    p.add("reel", WOOD, pole((.74, 1.02, .60), (.85, 1.02, .60), .022, sides=8), "satin")
    p.put(WOOD_DARK, sweep(smooth_path(A([(.45, .49, .16), (.45, .92, .12), (.45, 1.18, -.18), (.45, 1.22, -.62), (.45, 1.21, -.90)]), 3), .032, .032, 7, X))
    p.put(WOOD_DARK, beam((.45, .52, .40), (.45, 1.02, .02), .045, .045))
    p.put(STEEL, turn([(.050, -.018), (.036, 0), (.050, .018)], 14, SIDE, (.45, 1.155, -.90)), "metal")
    p.put(ROPE, rope([(.45, 1.02, .58), (.45, 1.19, .05), (.45, 1.262, -.40), (.45, 1.225, -.86), (.45, 1.18, -.948), (.45, 1.06, -.948), (.45, .88, -.948)], .008, normal=X), "cloth")
    p.put(STEEL_DARK, turn([(0, 0), (.036, .008), (.044, .05), (.028, .14), (.016, .162), (0, .168)], 12, I3, (.45, .74, -.948)), "metal")
    # Something to sit on, and the book for the depths.
    for i in range(3):
        p.put(WHITE, slab((-.48, .545 + i * .100, .42), (.44, .102, .36), .014))
    p.put(WOOD_LIT, slab((-.48, .812, .42), (.50, .034, .42), .012))
    p.put(TEAL, slab((-.50, .842, .40), (.20, .030, .26), .008, yaw(.35)))
    life_ring(p, (-.45, .555, -.42), I3, .235)
    p.done()


@prop
def headwall():
    HINGE = (1.565, 0, -.285)
    p = Prop("headwall", {"door": HINGE, "moss": (0, 0, 0)}, room=4.0, shade=(.46, .36, .36))
    rng = np.random.default_rng(91)
    pipes = [(-1.42, .80), (-.60, .80), (.22, .80)]
    zc = .12

    def stained(q, base):
        """Rust runs down from every mouth."""
        k = np.zeros(len(q))
        for x, y in pipes:
            down = np.clip((y - .05 - q[:, 1]) / .75, 0, 1)
            k = np.maximum(k, np.exp(-((q[:, 0] - x) / (.17 + .10 * down))**2) * (q[:, 1] < y) * (q[:, 2] < .1) * .95)
        return mix(base, "#C8703A", k)
    tones = ["#BFA98F", "#AF9A85", "#CDB79B", "#A6978A", "#B8A08C"]
    y = 0.0
    count = 0
    for row, high in enumerate((.42, .38, .36, .36, .30)):
        for a, b in (((-2.0, .77), (1.60, 2.0)) if y < 1.45 else ((-2.0, 2.0),)):
            wide = b - a
            many = max(1, round(wide / (.50 if high > .32 else .56)))
            cuts = np.linspace(a, b, many + 1)
            if many > 1:
                cuts[1:-1] += rng.uniform(-.075, .075, many - 1) + (.10 if row % 2 else -.10)
            for l, r in zip(cuts[:-1], cuts[1:]):
                half = A([(r - l) / 2 + .008, high / 2 + .010, .355 + rng.uniform(-.03, .035)])
                c = A([(l + r) / 2, y + high / 2, zc])
                base = A(hex_rgb(dim(tones[count % 5], rng.uniform(.93, 1.07)))) / 255
                pos, nor, idx = stone(c, half, 100 + count, .42, 6, 12, .030)
                pos[:, 1] = pos[:, 1].clip(0, None)
                p.add("body", tones[0], (pos, nor, idx), "cloth", lambda q, n, base=base: stained(q, base))
                count += 1
        y += high
    # The coping: long flat stones, a little proud.
    x = -2.03
    for i, w in enumerate((.86, .74, .90, .72, .84)):
        p.put("#D3C0A6", stone((x + w / 2, 1.895, zc), (w / 2 + .006, .100, .425), 200 + i, .36, 6, 12, .018), "cloth", vary=.05)
        x += w
    p.put("#5F534C", slab((-.62, .90, zc), (2.74, 1.78, .56), .05), "cloth")
    p.put("#5F534C", slab((1.80, .90, zc), (.34, 1.78, .56), .05), "cloth")
    p.put("#5F534C", slab((1.18, 1.63, zc), (.90, .34, .56), .05), "cloth")
    # Behind the door it is dark, with one step going down.
    p.put("#2A2428", slab((1.185, .74, .36), (.86, 1.48, .06), .01), "cloth", vary=0)
    p.put("#6E625A", slab((1.185, .045, .02), (.80, .09, .36), .02), "cloth")
    for s in (-1, 1):
        p.put(STEEL_DARK, slab((1.185 + s * .405, .74, -.235), (.075, 1.48, .070), .014), "metal")
    p.put(STEEL_DARK, slab((1.185, 1.49, -.235), (.885, .080, .070), .014), "metal")
    # Three pipes, flanged and riveted.
    for i, (x, py) in enumerate(pipes):
        long = (.52, .60, .54)[i]
        base = A([x, py, -.16])
        p.put(STEEL, turn([(.235, 0), (.235, long - .07), (.236, long - .066), (.290, long - .064), (.296, long - .055), (.296, long - .008), (.288, long), (.226, long), (.215, long - .008), (.212, .16), (0, .16)], 18, FWD, base), "metal",
              tint=lambda q, n, x=x, py=py, z=-.16 - long: mix(mix(STEEL, RUST_LIT, .8 * np.exp(-((q[:, 0] - x) / .16)**2) * (q[:, 1] < py)), "#2B2326", (n[:, 2] > -.5) * (np.hypot(q[:, 0] - x, q[:, 1] - py) < .22) * np.clip((q[:, 2] - z) / .22, .25, 1)))
        p.put(STEEL_DARK, turn([(.30, .03), (.335, .036), (.340, .05), (.340, .090), (.330, .10), (.23, .10)], 18, FWD, base), "metal")
        for k in range(8):
            a = k * pi / 4 + .39
            p.put(RUST_LIT if k == 5 else STEEL, turn([(.026, 0), (.022, .016), (0, .022)], 7, FWD, base + [.288 * cos(a), .288 * sin(a), -.095]), "metal")
        # What has run out for years has left a tongue behind.
        run = smooth_path(A([(x, py - .205, -.16 - long + .10), (x, py - .215, -.155 - long), (x + .01, py - .34, -.180 - long), (x, py - .44, -.172 - long)]), 2)
        p.put("#D0793F", sweep(run, np.linspace(.115, .045, len(run)), np.linspace(.022, .012, len(run)), 8, -Z), "gloss")
    # The door. It has not opened for a long time.
    d = lambda c, shape, finish="metal", **k: p.put(c, shape, finish, "door", **k)
    rusty = lambda q, n: mix("#7D8A8C", "#B0613A", .15 + .75 * (np.sin(q[:, 0] * 9 + 2) * np.sin(q[:, 1] * 6) > .2) * (q[:, 1] < .9) + .3 * (q[:, 1] < .25))
    for i in range(4):
        d("#7D8A8C", slab((.893 + i * .195, .74, -.285), (.190, 1.40, .050), .012, rows=6), tint=rusty)
    for y in (.30, 1.16):
        d(STEEL_DARK, slab((1.20, y, -.318), (.72, .085, .024), .008))
        for i in range(5):
            d(STEEL, turn([(.022, 0), (.019, .014), (0, .019)], 7, FWD, (.90 + i * .15, y, -.328)))
        d(STEEL_DARK, pole((1.565, y - .075, -.300), (1.565, y + .075, -.300), .036, sides=9))
    d(RUST, hoop((1.02, .74, -.375), .115, .017, FWD, 18, 6))
    for i in range(3):
        a = i * pi / 3 + .3
        d(RUST, pole((1.02 - .11 * cos(a), .74 - .11 * sin(a), -.372), (1.02 + .11 * cos(a), .74 + .11 * sin(a), -.372), .011, sides=5))
    d(STEEL_DARK, pole((1.02, .74, -.30), (1.02, .74, -.385), .030, sides=8))
    # Moss: soft cushions on the coping, hanging in the joints, and a few first flowers.
    greens = ["#6F9A4E", "#86AE58", "#5C8A4C"]
    m = lambda c, shape, **k: p.put(c, shape, "cloth", "moss", **k)
    for i in range(17):
        x = -1.90 + i * .237 + rng.uniform(-.05, .05)
        z = zc + rng.uniform(-.26, .16)
        m(greens[i % 3], stone((x, 1.975 + rng.uniform(-.01, .012), z), (rng.uniform(.14, .23), .055, rng.uniform(.13, .20)), 300 + i, .85, 6, 10, .10))
    for i in range(17):  # over the edge and down the joints
        x = -1.92 + i * .235 + rng.uniform(-.06, .06)
        y = 1.88 - abs(rng.normal()) * .16
        if .74 < x < 1.62 and y < 1.60:
            y = 1.70
        m(greens[i % 3], stone((x, y, -.285 + .02 * rng.random()), (rng.uniform(.10, .16), rng.uniform(.09, .18), .070), 340 + i, .9, 7, 9, .12))
    for i, (x, y) in enumerate([(-1.02, .42), (-1.03, .80), (-.20, .42), (-.19, 1.17), (-1.82, .42), (-1.80, 1.16), (.60, .80), (.60, .10), (-1.0, .06), (-.2, .05), (1.80, .42), (1.82, .82), (-1.85, .06)]):
        m(greens[(i + 1) % 3], stone((x, max(y, .06), -.210), (rng.uniform(.08, .14), rng.uniform(.045, .075), .075), 380 + i, .9, 5, 7, .12))
    for i in range(7):
        c = A([-1.75 + i * .57, 2.028, -.12 + .10 * sin(i * 2.2)])
        m("#5C8A4C", pole(c - [0, .04, 0], c + [0, .066, 0], .007, sides=4))
        for k in range(5):
            a = k * 2 * pi / 5
            m([WHITE, "#F2B7B0", SUN][i % 3], stone(c + [.027 * cos(a), .062, .027 * sin(a)], (.024, .010, .024), k, 1, 4, 6, 0))
        m(SUN if i % 3 != 2 else WHITE, stone(c + [0, .070, 0], (.013, .010, .013), 1, 1, 4, 6, 0))
    p.done()


@prop
def fan():
    MID = A([0, 1.00, 0])
    p = Prop("fan", {"blades": MID}, room=2.5)
    DARK, BLUE, PALE = "#3E6F6B", "#2F88FF", "#A6D2FF"
    # A cream rim, so the blue stands off the dark behind it. Thin and shallow: the farm's camera
    # looks in from one side, and a deep rim hides half the blades. Its inside is dark for the same reason.
    worn = lambda q, n: mix(WHITE, RUST_LIT, .55 * (np.sin(q[:, 0] * 7 + 1) * np.sin(q[:, 1] * 5 + 2) * np.cos(q[:, 2] * 9) > .50) + .20 * (q[:, 1] < .30))
    p.put(WHITE, turn([(.828, -.155), (.832, -.180), (.866, -.182), (.886, -.155), (.878, -.12), (.858, -.09), (.858, .10), (.874, .13), (.880, .155), (.866, .178), (.834, .180), (.828, .155), (.828, -.155)], 40, FWD, MID), "satin", tint=worn)
    p.put("#24505E", turn([(.819, -.150), (.836, -.150), (.836, .150), (.819, .150), (.819, -.150)], 40, FWD, MID), "satin")
    for i in range(8):
        a = i * pi / 4 + .26
        p.put(STEEL, turn([(.018, 0), (.015, .010), (0, .014)], 7, FWD, MID + [.852 * cos(a), .852 * sin(a), -.178]), "metal")
    for s in (-1, 1):  # its feet
        p.put(DARK, beam((s * .74, .05, 0), (s * .69, .48, 0), .11, .28, .025))
        p.put(DARK, slab((s * .74, .035, 0), (.24, .07, .56), .024))
    p.put(DARK, slab((0, .09, .12), (1.36, .085, .10), .02))
    # The motor behind, held by three arms.
    p.put(DARK, turn([(0, .0), (.150, .0), (.180, .02), (.185, .16), (.165, .20), (.034, .21)][::1], 20, FWD, MID + [0, 0, .38]), "satin")
    for i in range(3):
        a = i * 2 * pi / 3 + pi / 2
        p.put(DARK, beam(MID + [.12 * cos(a), .12 * sin(a), .225], MID + [.84 * cos(a), .84 * sin(a), .170], .07, .030))
    # The guard: few wires, or from far off they hide the blades. One was bent long ago.
    for z, radii, spokes, thick in ((-.190, (.25, .54), 6, .0085), (.200, (.36, .60), 6, .0085)):
        bulge = lambda r: z * (1 + .26 * (1 - (r / .84)**2))
        for r in radii:
            p.put(STEEL, hoop(MID + [0, 0, bulge(r)], r, thick, FWD, 30 if r > .3 else 18, 5), "satin")
        for i in range(spokes):
            a = i * 2 * pi / spokes + .13
            pts = A([[r * cos(a + (.09 * sin(r * 6) if i == 4 and z < 0 else 0)), r * sin(a), bulge(r)] for r in (.25 if z < 0 else .12, .40, .62, .85)])
            p.put(STEEL, sweep(MID + pts, thick, None, 5, Z), "satin")
    # Six broad petals, bright and pale by turns, and one round nose that comes out through the guard.
    for i in range(6):
        rot = spin(i * pi / 3)
        rows = []
        for t in np.linspace(0, 1, 9):
            r = .13 + .665 * t
            q = np.linspace(-1, 1, 7)
            wide = np.interp(t, [0, .25, .55, .78, .90, 1], [.090, .175, .245, .250, .205, .105])
            tilt = .72 - .34 * t
            rows.append(np.c_[wide * q * cos(tilt) + .05 * t, np.full(7, r) - .02 * q * q, wide * q * sin(tilt) + .025 * (1 - q * q)])
        p.add("blades", PALE if i % 2 else BLUE, cloth(np.stack(rows) @ rot.T + MID, .024), "satin", lambda q, n: .86 + .20 * np.clip((np.linalg.norm((q - MID)[:, :2], axis=1) - .15) / .5, 0, 1))
    p.put(CORAL, turn([(.030, -.112), (.185, -.11), (.205, -.09), (.212, .05), (.195, .105), (.146, .158), (.095, .196), (.045, .216), (0, .22)], 24, FWD, MID), "satin", "blades")
    p.add("blades", STEEL_DARK, pole(MID + [0, 0, .28], MID + [0, 0, -.155], .035, sides=8), "metal")
    # The tag on its string.
    t = A([.44, .545, -.265])
    p.put(ROPE, rope([MID + [.424, -.263, -.211], t + [.03, .135, .035], t + [0, .075, .004]], .006), "cloth")
    p.put(ROPE, rope([MID + [.455, -.213, -.211], t + [.04, .135, .035], t + [0, .075, .004]], .006), "cloth")
    p.put("#F3E4C0", slab(t, (.27, .17, .012), .005, spin(.06)), "cloth", vary=0)
    p.put(CORAL, turn([(.020, 0), (.018, .003), (.008, .0035)], 10, FWD, t + [0, .066, -.006]), "cloth")
    p.done()


@prop
def dock():
    p = Prop("dock", room=4.0)
    H = .72
    for i in range(22):
        z = -2.80 + i * .266
        skew = .012 * sin(i * 2.3)
        p.put([WOOD, WOOD_LIT, "#B27F52"][i * 2 % 3], slab((skew, H - .03, z + .10), (1.52 + .02 * sin(i * 5.1), .060, .246), .020, yaw(.006 * sin(i * 3.7))), vary=.09)
        for s in (-1, 1):
            p.put(STEEL_DARK, turn([(.013, 0), (.010, .005), (0, .006)], 5, I3, (s * .50, H - .001, z + .10)), "metal")
    for x in (-.50, .50):
        p.put(WOOD_DARK, slab((x, H - .115, .06), (.10, .11, 5.76), .02))
    for j, z in enumerate((-2.72, -.92, .92, 2.72)):
        p.put(WOOD_DARK, slab((0, H - .22, z), (1.36, .10, .10), .02))
        for s in (-1, 1):
            top = H + (.40 if j in (0, 3) else .20)
            p.put(WOOD, turn([(0, 0), (.080, 0), (.084, .03), (.078, .5), (.074, top - .03), (.055, top), (0, top + .004)], 12, I3, (s * .712, 0, z)), tint=lambda q, n: np.interp(q[:, 1], [0, .18, .30, .6], [.55, .62, .92, 1.0]))
            p.put(ROPE, wrap((s * .712, H + .10, z), .080, .015, 3 if j in (0, 3) else 2, sides=12), "cloth", vary=.03)
            if j in (0, 3):
                p.put(TEAL, turn([(.071, top - .05), (.080, top - .045), (.080, top - .005), (.060, top + .012), (0, top + .016)], 12, I3, (s * .712, 0, z)))
    for s in (-1, 1):  # a rope along either side, and the bare end where you go in
        for a, b in ((-2.72, -.92), (-.92, .92), (.92, 2.72)):
            y0 = H + .10
            t = np.linspace(0, 1, 7)
            p.put(ROPE, sweep(np.c_[np.full(7, s * .712), y0 - .10 * np.sin(pi * t) * .8, a + (b - a) * t], .014, None, 5, X), "cloth")
    # The ladder down, for a lake nobody goes into.
    for s in (-1, 1):
        rail = A([(s * .22, 0, -2.955), (s * .22, H + .10, -2.955), (s * .22, H + .33, -2.93), (s * .22, H + .36, -2.82), (s * .22, H + .20, -2.72), (s * .22, H - .02, -2.70)])
        p.put(WHITE, sweep(smooth_path(rail, 3), .024, None, 7, X))
    for i in range(3):
        p.put(WHITE, slab((0, .12 + i * .20, -2.945), (.44, .036, .075), .013))
    p.done()


@prop
def umbrella():
    joints = {f"{k}_{i}": (0, 0, 0) for k in ("open", "furled", "towel") for i in range(3)}
    p = Prop("umbrella", joints)
    p.put("#CBA36C", turn([(0, 0), (1.02, 0), (1.06, .008), (1.05, .020), (1.0, .024), (0, .024)], 24), "cloth",
          tint=lambda q, n: 1.0 + 0 * q[:, 0])
    for r, c in ((1.02, "#A87C4C"), (.86, "#DDB982"), (.68, "#B88B58"), (.50, "#DDB982")):
        p.put(c, hoop((0, .024, 0), r, .020, I3, 24, 3, .009), "cloth", vary=0)
    p.put("#B9A48C", stone((0, .05, 0), (.17, .075, .17), 5, .7, 6, 12, .04), "cloth")
    p.put(WOOD_DARK, pole((0, .03, 0), (0, 2.36, 0), .030, .024, 9))
    p.put(STEEL, turn([(.024, 0), (.040, .006), (.040, .05), (.024, .056)], 10, I3, (0, 1.12, 0)), "metal")
    p.put(WOOD_LIT, turn([(.024, 0), (.050, .03), (.040, .080), (0, .100)], 10, I3, (0, 2.328, 0)))
    for i, (a, b) in enumerate(((TEAL, WHITE), (CORAL, WHITE), (SUN, "#F7EBD2"))):
        canopy(p, f"open_{i}", [a, b], (0, 1.97, 0), 1.12, .38, 10, I3, .13, seed=i + 2)
        for k in range(3):
            t = k * 2 * pi / 3
            p.put(WOOD_DARK, sweep(A([[.03 * cos(t), 1.80, .03 * sin(t)], [.32 * cos(t), 2.02, .32 * sin(t)], [.60 * cos(t), 2.17, .60 * sin(t)]]), .008, None, 4, Y), part=f"open_{i}")
        furled(p, f"furled_{i}", [a, b], 1.10, 2.35, .125)
        x, c = stripes(.29, ((-.82, -.62), (-.30, .30), (.62, .82)), b, a)
        z = np.linspace(-.80, .52, 4)
        lie = np.stack([np.c_[x + .43, np.full(len(x), .037) + .006 * np.sin(x * 9 + v * 5), np.full(len(x), v)] for v in z])
        lie = lie @ yaw(.12).T
        striped(p, f"towel_{i}", lie, .016, c)
        roll = turn([(0, -.27), (.055, -.268), (.074, -.255), (.076, 0), (.074, .255), (.055, .268), (0, .27)], 8, SIDE, (.36, .104, .53))
        p.put(b, roll, "cloth", f"towel_{i}")
        for s in (-1, 1):
            p.put(a, turn([(.075, -.035), (.079, -.03), (.079, .03), (.075, .035)], 8, SIDE, (.36 + s * .15, .104, .53)), "cloth", f"towel_{i}", vary=0)
    # Sandals, side by side, that nobody has worn.
    for s in (-1, 1):
        at = A([-.50 + s * .075, .034, -.40])
        a = np.arange(12) * 2 * pi / 12
        o = np.c_[(.045 + .008 * np.cos(a - pi / 2)) * np.cos(a), .108 * np.sin(a)]
        grid = [np.c_[at[0] + o[:, 0] * k, np.full(12, at[1] + y), at[2] + o[:, 1] * k] for k, y in ((0, -.010), (1, -.010), (1.04, .004), (.96, .018), (0, .018))]
        p.put(WOOD, sheet(np.stack(grid), True, -Y, Y, at))
        for t in (-1, 1):
            p.put(CORAL, rope([at + [t * .044, .014, -.005], at + [t * .024, .042, -.035], at + [0, .024, -.070]], .009))
    p.done()


@prop
def float_ring():
    p = Prop("float_ring", room=2.0)
    torus(p, "body", [SUN, WHITE], (0, .180, 0), .425, .180, I3, 12, 4, 14, "gloss", 1.0, .055)
    for i in range(4):
        a = i * pi / 2 + pi / 12
        way = A([cos(a), 0, sin(a)])
        rot = np.column_stack([np.cross(Y, way), Y, way]) @ spin(pi / 2)
        q = np.linspace(-.05, 2 * pi - .05, 23)
        ring = np.stack([way * (.425 + .186 * cos(t)) + Y * (.180 + .186 * sin(t) * (.972 if sin(t) < 0 else 1)) for t in q])
        p.put(CORAL, loop(np.vstack([ring, ring[:1]]), .040, .007, 6, np.cross(Y, way)), "satin", vary=0)
    a = np.linspace(0, 2 * pi, 49)
    r = .612 + .030 * np.abs(np.sin((a - pi / 12) * 2))
    p.put(ROPE, loop(np.c_[r * np.cos(a), .215 - .060 * np.abs(np.sin((a - pi / 12) * 2)), r * np.sin(a)], .013, sides=5), "cloth")
    at = A([.27, .335, -.27])
    p.put(WHITE, turn([(.022, 0), (.018, .020), (.026, .026), (.024, .042), (0, .045)], 10, I3, at))
    low = min(b[2][:, 1].min() for b in p.bits)
    for b in p.bits:
        b[2][:, 1] -= low
    p.done()


@prop
def bathing_cap():
    """Its origin is where the crown of a head sits; it comes down over a hood 0.37 m to a side."""
    p = Prop("bathing_cap", room=1.6, shade=(.66, .55, .60))
    C, R = A([0, -.350, .015]), A([.420, .415, .430])
    WHITE_, SHADE = "#F6F0E8", "#DCCFD6"
    a = np.arange(36) * 2 * pi / 36

    def rim(t):
        """How far down the cap comes: high over the brow, low at the nape."""
        return np.interp(-np.sin(t), [-1, -.2, .5, 1], [-.36, -.30, .02, .10])

    def at(t, up, out=1.0):
        e = np.arcsin(np.clip(up, -1, 1))
        return C + np.stack([np.cos(e) * np.cos(t), np.sin(e), np.cos(e) * np.sin(t)], -1) * R * np.asarray(out)[..., None]
    levels = np.linspace(0, 1, 9)
    dome = np.stack([at(a, rim(a) + (1 - rim(a)) * sin(k * pi / 2)) for k in levels])
    pos, nor, idx = sheet(dome, True, None, Y, C)
    p.put(WHITE_, (pos, nor, idx), "satin", vary=0)
    lining = np.stack([at(a, rim(a) + (1 - rim(a)) * sin(k * pi / 2), .965) for k in levels])
    pos, nor, idx = sheet(lining, True, None, Y, C)
    p.put(SHADE, (pos, -nor, idx), "cloth", vary=0)
    # Petals in rows, each over the next, like the one Odile wears.
    for row, (lift, many, size) in enumerate(((.12, 17, .088), (.36, 15, .085), (.58, 12, .080), (.77, 8, .072))):
        for i in range(many):
            t = (i + .5 * (row % 2)) * 2 * pi / many
            base = rim(A([t]))[0]
            up = base + (1 - base) * sin(lift * pi / 2)
            c = at(A([t]), A([up]))[0]
            n = unit((c - C) / R**2)
            x = unit(np.cross(Y, n))
            y = np.cross(n, x)
            q = np.linspace(-1, 1, 5)
            rows = []
            for v, wide, out in ((.55, .55, .004), (.10, .95, .016), (-.40, 1.05, .030), (-.85, .72, .040)):
                rows.append(c + np.outer(q * size * wide, x) + np.outer(size * (v - .25 * q * q * (v < 0) * -1), y) + np.outer(out - (q * q) * .012, n))
            p.put(WHITE_, cloth(np.stack(rows), .010), "satin", vary=.025)
    # A frill at the rim and one coral flower over the ear.
    m = 72
    b = np.linspace(0, 2 * pi, m + 1)
    wave = np.sin(b * 18)
    edge = at(b, rim(b), 1.012 + .012 * wave)
    p.put(WHITE_, loop(edge, .020, .013, 6), "satin", vary=0)
    c = at(A([-.42]), A([.30]), 1.05)[0]
    n = unit(c - C)
    x = unit(np.cross(Y, n))
    y = np.cross(n, x)
    for i in range(6):
        t = i * pi / 3
        w = np.cos(t) * x + np.sin(t) * y
        p.put(CORAL, stone(c + w * .052 + n * .012, (.040, .018, .034), i, 1, 6, 9, 0, np.column_stack([w, n, np.cross(w, n)])), "satin")
    p.put(SUN, stone(c + n * .026, (.026, .026, .026), 1, 1, 6, 9, 0), "satin")
    p.done(False)


if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in MAKERS] or MAKERS:
        MAKERS[name]()
