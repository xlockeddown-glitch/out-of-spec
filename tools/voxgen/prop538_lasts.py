"""What stays in the slowest elevator after the last stop: Ansel's seed trunk, and what Hugo's trio leaves in the
car at dusk: three open cases and a music stand. Written to assets/voxels_cute/elevator_<id>.glb.
Run: python tools/voxgen/prop538_lasts.py [id ...]"""
from prop541b_kit import *
from prop541b_floors import note

OAT = "#EBDCC2"
LEATHER, LEATHER_DARK, SQUASH, SQUASH_LIT = "#7A4530", "#4A2A26", "#F0A03C", "#FFCB62"


def evened(points, n, steps=5):
    """A closed outline as n points at even steps, from its right-hand end round the +Z side; and its ways out."""
    o = smooth_path(np.c_[np.r_[A(points, float), A(points[:1], float)], np.zeros(len(points) + 1)], steps)[:, :2]
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]
    s = np.linspace(0, long[-1], n, endpoint=False)
    o = np.c_[np.interp(s, long, o[:, 0]), np.interp(s, long, o[:, 1])]
    t = np.roll(o, -1, 0) - np.roll(o, 1, 0)
    out = unit(np.c_[t[:, 1], -t[:, 0]])
    return o, -out if ((o - o.mean(0)) * out).sum() < 0 else out


def level(rows):
    """(outline, height) rows as a grid lying down."""
    return np.stack([np.c_[o[:, 0], np.full(len(o), y), o[:, 1]] for o, y in rows])


def skin_of(p, color, rows, out, finish, tint=soft, inward=False):
    """A skin over the rows; with `inward` it is seen from within."""
    g = level(rows)
    pos, nor, idx = sheet(g, True)
    out = np.tile(np.c_[out[:, 0], 0 * out[:, 0], out[:, 1]], (len(rows), 1))
    way = np.gradient(g, axis=0)
    around = np.roll(g, -1, 1) - np.roll(g, 1, 1)
    nor = unit(np.cross(way, around).reshape(-1, 3) + 1e-12)
    flat = np.abs(nor[:, 1]) > .8
    side = (out * nor).sum(1)
    flip = np.where(flat, nor[:, 1] < 0 if inward else nor[:, 1] > 0, side > 0 if inward else side < 0)
    p.put(color, (pos, np.where(flip[:, None], -nor, nor), idx), finish, tint=tint)


def bed(p, color, o, y, n=40):
    """A level floor inside an outline that may be waisted."""
    xs = np.linspace(o[:, 0].min() + 1e-4, o[:, 0].max() - 1e-4, n)
    a, b = o, np.roll(o, -1, 0)
    rows = []
    for x in xs:
        over = (a[:, 0] <= x) != (b[:, 0] <= x)
        z = a[over, 1] + (x - a[over, 0]) / (b[over, 0] - a[over, 0]) * (b[over, 1] - a[over, 1])
        rows.append([(x, y, z.min()), (x, y, z.max())])
    pos, nor, idx = sheet(A(rows).transpose(1, 0, 2), False)
    p.put(color, (pos, np.tile(Y, (len(pos), 1)).astype(float), idx), "cloth", tint=soft)


def tub(p, outline, high, color, lining, wall=.020, hollow=None, deep=.04, n=56):
    """Half a case, open upward: a round-edged shell, a brass rim, a stuffed lining, and the hollow its instrument lies in."""
    o, out = evened(outline, n)
    middle = lambda k: (o - o.mean(0)) * k + o.mean(0)
    skin_of(p, color, [(middle(.02), 0), (o - out * .040, 0), (o - out * .012, .010), (o, .036), (o, high - .012)], out, "satin")
    skin_of(p, color, [(o, high - .012), (o - out * .004, high), (o - out * wall, high)], out, "satin", inward=True)
    ring = o + out * .002
    p.brass(sweep(np.c_[ring[:, 0], np.full(n, high - .012), ring[:, 1]][list(range(n)) + [0]], .0085, None, 5, Y))
    top = high - .016
    inner = o - out * wall
    if hollow is None:
        skin_of(p, lining, [(inner, high), (inner - out * .012, top - deep - .002)], out, "cloth", inward=True)
        bed(p, lining, inner + out * .006, top - deep)
        return o, out
    h, away = evened(hollow, n)
    skin_of(p, lining, [(inner, high - .001), (inner - out * .010, top), ((inner + h) / 2, top + .004), (h + away * .010, top), (h, top - .008)], out, "cloth", inward=True)
    dark = mix(lining, "#2A1620", .38)
    skin_of(p, dark, [(h, top - .008), (h - away * .004, top - deep - .002)], away, "cloth", inward=True)
    bed(p, dark, h + away * .005, top - deep)
    return o, out


def case(name, outline, hollow, color, lining, high=.13, buttons=5, extras=None, patches=()):
    """A case lying open, its lid up behind it against the wall. The outline is (x, z), its straight back at z 0."""
    p = Piece(name, None, 1.4)
    long = np.ptp(A(outline)[:, 0])
    front = max(z for _, z in outline)
    with p.on((0, .012, -.105)):
        o, _ = tub(p, outline, high, color, lining, hollow=hollow)
        reach = lambda x: o[o[:, 1] > front * .35][np.abs(o[o[:, 1] > front * .35][:, 0] - x).argmin()][1]
        for s in (-1, 1):
            x = s * long * .30
            for z in (.06, reach(x) - .06):  # Small round feet.
                p.put(INK, ball((x, .002, z), (.022, .014, .022), 4, 8), "satin")
        for s in (-1, 1):  # Latches, undone, and the handle.
            x = s * long * .27
            with p.on((x, high - .030, reach(x) + .004)):
                p.brass(rbox((0, -.004, 0), (.046, .040, .014), .006))
                p.brass(rbox((0, -.030, .012), (.028, .034, .008), .003, turned(-.5, 0)), BRASS_LIT)
        z = min(reach(-.06), reach(0), reach(.06))
        for s in (-1, 1):
            p.brass(hoop((s * .062, high * .52, reach(s * .062) + .003), .013, .0045, FRONT, 10, 4), BRASS_LIT)
        p.put(LEATHER, sweep([(-.062, high * .50, z + .006), (-.050, high * .30, z + .024), (0, high * .24, z + .028), (.050, high * .30, z + .024), (.062, high * .50, z + .006)], .011, None, 6, Z), "satin")
        if extras:
            extras(p, high)
        # The lid: the same outline, turned up about the hinge.
        lean = .10
        with p.on((0, high + .006, -.004), A([[1, 0, 0], [0, sin(lean), cos(lean)], [0, cos(lean), -sin(lean)]])):
            tub(p, outline, .075, color, lining, deep=.030)
            rng = np.random.default_rng(len(name))
            for i in range(buttons):  # Its lining, buttoned down.
                x = (i + .5) / buttons * long * .84 - long * .42
                for z in ((reach(x) * .34, reach(x) * .66) if i % 2 else (reach(x) * .5,)):
                    p.brass(ball((x, .034, z), (.0085, .006, .0085), 4, 7), BRASS_LIT)
            for x, z, w, d, tone, yaw in patches:  # Pictures and tickets under the band.
                p.put(WHITE, rbox((x, .031, z), (w, .008, d), .002, turned(yaw)), "cloth")
                p.put(tone, rbox((x, .035, z), (w - .016, .003, d - .016), .001, turned(yaw)), "satin")
        for s in (-1, 1):  # The arms that hold it up.
            x = s * long * .36
            z = reach(x) * .45
            p.brass(rod((x, high - .004, z), (x, high + .13, .012), .0045, sides=5))
            p.brass(ball((x, high - .004, z), (.009, .009, .009), 4, 6), BRASS_LIT)
        for s in (-1, 0, 1):
            p.brass(rod((s * long * .30 - .022, high + .002, -.004), (s * long * .30 + .022, high + .002, -.004), .008, sides=6))
    p.done()


def rosin(p, high):
    """A lump of rosin on its cloth."""
    p.put("#D6A23C", rbox((.195, high - .010, .215), (.070, .012, .050), .005, turned(.3)), "cloth", tint=soft)
    p.put("#B5662C", ball((.195, high + .004, .215), (.016, .012, .016), 5, 8), "gloss")


def oil(p, high):
    """A bottle of slide oil, lying down, and a rag."""
    p.put(OAT, puff((.40, high - .004, .245), (.055, .014, .030), .6, turned(.3), 5, 10), "cloth", tint=soft)
    p.put("#4F7DA6", rod((.36, high + .018, .245), (.42, high + .018, .238), .013, sides=8), "gloss")
    p.brass(rod((.42, high + .018, .238), (.437, high + .018, .236), .007, sides=6))


def mutes(p, high):
    """Two mutes for the soft songs."""
    for x, z, tone in ((.300, .105, "#D8D3C8"), (.300, .200, BRASS_LIT)):
        p.put(tone, turn(crisp([(0, 0), (.036, 0), (.036, .008), (.013, .050), (.013, .058), (0, .058)], .003), 12, at=(x, high - .020, z)), "metal")


def fiddle_case():
    """Hugo's own: 0.6 m, honey brown outside and gold within."""
    outline = [(.275, .10), (.245, .02), (.12, 0), (-.05, 0), (-.20, .035), (-.275, .075), (-.280, .155), (-.275, .215), (-.20, .260), (-.05, .295), (.12, .300), (.245, .285), (.275, .20)]
    hollow = [(.185, .15), (.170, .085), (.105, .068), (.065, .098), (.030, .100), (.000, .080), (-.050, .092), (-.072, .133), (-.150, .137), (-.215, .134), (-.230, .150),
              (-.215, .166), (-.150, .163), (-.072, .167), (-.050, .208), (.000, .220), (.030, .200), (.065, .202), (.105, .232), (.170, .215)]
    case("fiddle_case", outline, hollow, "#8E4F2E", "#D9A43F", .12, 4, rosin, ((-.10, .150, .085, .060, "#7DAEC0", .2), (.02, .165, .060, .080, "#C4643C", -.15)))


def slide_case():
    """The trombone's: 1.2 m, long and narrow, with a wide end for the bell."""
    outline = [(.580, .15), (.560, .04), (.44, 0), (.20, 0), (-.10, 0), (-.40, 0), (-.565, .015), (-.585, .085), (-.565, .165), (-.40, .195), (-.10, .200), (.10, .235), (.24, .290), (.44, .310), (.560, .27)]
    hollow = [(.330, .155), (.325, .070), (.300, .052), (.262, .092), (.160, .108), (-.10, .075), (-.45, .050), (-.515, .060), (-.530, .098), (-.515, .138), (-.45, .148), (-.10, .150), (.120, .180), (.262, .218), (.300, .258), (.325, .240)]
    case("slide_case", outline, hollow, "#28565A", "#A8475A", .13, 7, oil, ((.30, .150, .120, .085, "#E9B44C", -.12), (.42, .175, .060, .090, "#7B8FC0", .2)))


def horn_case():
    """The cornet's: 0.8 m, plum with a green lining."""
    outline = [(.378, .15), (.365, .025), (.24, 0), (.0, 0), (-.22, 0), (-.36, .02), (-.380, .13), (-.36, .235), (-.22, .275), (.0, .290), (.24, .300), (.365, .275)]
    hollow = [(.215, .150), (.190, .118), (.080, .110), (.050, .070), (-.080, .070), (-.110, .108), (-.200, .096), (-.250, .060), (-.285, .058), (-.300, .145), (-.285, .235), (-.250, .232), (-.200, .192), (-.110, .182), (-.080, .225), (.050, .225), (.080, .185), (.190, .178)]
    case("horn_case", outline, hollow, PLUM, "#4F8F7E", .14, 5, mutes, ((-.17, .155, .070, .095, "#E58C6A", .15), (-.05, .15, .095, .065, "#D9C27A", -.2)))


def music_stand():
    """One stand with the evening's sheets, and a small warm lamp clipped to its top."""
    p = Piece("music_stand", None, 1.8)
    rng = np.random.default_rng(538)
    top = 1.02
    for i in range(3):
        a = i * 2 * pi / 3 + pi / 2
        c, s = cos(a), sin(a)
        p.brass(pipe([(0, .24, 0), (.075 * c, .16, .075 * s), (.165 * c, .020, .165 * s)], .013, 4, 7, Y))
        p.put(INK, ball((.165 * c, .018, .165 * s), (.022, .018, .022), 5, 8), "satin")
        p.brass(rod((0, .10, 0), (.110 * c, .105, .110 * s), .007, sides=5))
    p.brass(rod((0, .08, 0), (0, top - .06, 0), .016, sides=9))
    p.turned(BRASS, [(0, .21), (.030, .21), (.034, .235), (.024, .27), (0, .27)], sides=12)
    p.turned(BRASS_LIT, [(0, .56), (.024, .56), (.027, .59), (.024, .62), (0, .62)], sides=12)
    p.brass(rod((0, .59, 0), (.048, .59, 0), .007, sides=5))
    p.brass(ball((.052, .59, 0), (.013, .016, .013), 5, 8), BRASS_LIT)
    p.brass(rod((0, top - .07, 0), (0, top + .02, -.030), .013, sides=7))
    with p.on((0, top + .030, -.012), turned(-.42, 0)):
        p.paint("#33406E", plate(pill(.385, .300, .045, 5), -.012, .010, .006), "gloss")
        p.brass(bead(pill(.385, .300, .045, 5), .009, .0, 6))
        p.brass(rbox((0, -.138, .026), (.350, .014, .050), .006))
        p.brass(rbox((0, -.128, .050), (.350, .030, .006), .003), BRASS_LIT)
        for s in (-1, 1):
            page = .018 + .002 * s
            p.put((OAT, None, WHITE)[s + 1], plate(pill(.165, .235, .008, 2), .008, page, .002, turned(-s * .03, 2), (s * .083, -.006, 0)), "cloth")
            for j in range(4):
                y = .078 - .050 * j
                for line in (-.006, .006):
                    p.put("#9A8C90", cutout([(s * .083 - .066, y + line - .0012), (s * .083 + .066, y + line - .0012), (s * .083 + .066, y + line + .0012), (s * .083 - .066, y + line + .0012)], page + .0004), "satin")
                for i in range(3):
                    note(p, s * .083 - .046 + .044 * i, y + rng.uniform(-.008, .008), page + .0008, .82, INK)
        p.put("#C4643C", rod((-.120, -.112, .040), (.010, -.112, .040), .006, sides=6), "satin")  # A pencil on the ledge.
        # The clip lamp, bent over the sheets.
        p.brass(rbox((0, .150, .0), (.050, .036, .030), .008))
        p.brass(pipe([(0, .160, .004), (0, .205, .010), (0, .222, .050), (0, .205, .085)], .007, 5, 6, X))
        with p.on((0, .200, .092), turned(-.35, 0)):
            p.turned("#4F9A54", [(.013, .034), (.030, .030), (.062, .0), (.066, -.008), (.058, -.006), (.022, .018), (0, .020)], sides=18, e=0)
            p.put(GLOW, ball((0, -.002, 0), (.026, .022, .026), 6, 10), "glow")
    p.done()


def squash(p, at, r, rot=I3):
    """A round, ribbed suncatch squash with a stalk, seen from its side."""
    with p.on(at, rot):
        for i in range(7):
            a = i * 2 * pi / 7
            p.put((SQUASH, SQUASH_LIT)[i % 2], ball((.42 * r * cos(a), r * .72, .42 * r * sin(a)), (.62 * r, .70 * r, .62 * r), 6, 9), "satin", tint=grown)
        p.put(LEAVES[2], pipe([(0, r * 1.25, 0), (r * .06, r * 1.62, 0), (r * .35, r * 1.80, r * .05)], r * .14, 3, 6, Z), "satin")
        p.put(LEAVES[0], leaf((0, r * 1.36, 0), (-.8, .35, .4), r * 1.1, r * .8, .3), "satin", tint=grown)


def seed_trunk():
    """Ansel's: a round-topped trunk 1.0 m wide, two belts, brass corners, and packets of seeds under the straps."""
    p = Piece("seed_trunk", None, 1.4)
    w, d, line = .93, .530, .375
    green, green_dark, slat = "#4F7F5C", "#35593F", "#B5773F"
    p.paint(green, rbox((0, line / 2 + .022, 0), (w, line, d), .035, seg=2))
    p.paint(slat, rbox((0, .040, 0), (w + .018, .052, d + .018), .016))
    p.paint(slat, rbox((0, line - .006, 0), (w + .018, .046, d + .018), .014))

    def dome(grow, low=line + .022):
        a = np.linspace(0, pi, 17)
        half, rise = d / 2 + .004 + grow, .185 + grow
        return A([(half, low), (-half, low)] + [(half * cos(t), low + .035 + rise * sin(t)) for t in a[::-1]])
    p.paint(green, plate(dome(0), -w / 2, w / 2, .022, WEST))
    p.paint(slat, rbox((0, line + .044, 0), (w + .020, .038, d + .026), .012))
    for t in (.62, 1.10, pi / 2, pi - 1.10, pi - .62):  # Slats along the top.
        z, y = (d / 2 + .004) * cos(t), line + .057 + .185 * sin(t)
        p.paint(slat, rbox((0, y, z), (w - .040, .018, .052), .007, turned(np.arctan2(cos(t) * .185, sin(t) * d / 2), 0)))
    for s in (-1, 1):
        # Belts, all the way round, with a buckle in front.
        with p.on((s * .285, 0, 0)):
            p.put(LEATHER, plate(A([(d / 2 + .025, .022), (-d / 2 - .025, .022)] + dome(.021)[2:].tolist()), -.032, .032, .006, WEST), "satin", tint=soft)
            for e in (-1, 1):
                p.put(LEATHER_DARK, sweep([(e * .025, .06, d / 2 + .027), (e * .025, line + .05, d / 2 + .027)], .0022, None, 4, Z), "cloth")
            with p.on((0, .270, d / 2 + .031)):
                p.brass(bead(pill(.084, .068, .016, 3), .0075, 0, 5))
            p.brass(rod((0, .240, d / 2 + .034), (0, .300, d / 2 + .034), .005, sides=5), BRASS_LIT)
            for k in range(3):
                p.put(LEATHER_DARK, ball((0, .205 - .035 * k, d / 2 + .025), (.006, .006, .004), 4, 6), "satin")
        # Corners, and a rope handle on each end.
        for z in (-1, 1):
            for y in (.045, line + .005):
                p.put(BRASS, puff((s * (w / 2 - .020), y, z * (d / 2 - .020)), (.038, .042, .038), .5, I3, 6, 12), "metal", tint=worn)
                p.rivet((s * (w / 2 - .022), y, z * (d / 2 + .017)), .008, FRONT if z > 0 else turned(pi) @ FRONT)
        p.put(ROPE, sweep([(s * (w / 2 + .002), .275, -.085), (s * (w / 2 + .024), .235, -.070), (s * (w / 2 + .026), .218, 0), (s * (w / 2 + .024), .235, .070), (s * (w / 2 + .002), .275, .085)], .011, None, 6, X), "cloth")
        for z in (-.085, .085):
            p.brass(ball((s * (w / 2 + .004), .278, z), (.014, .020, .020), 5, 8))
    # The lock plate, its hasp open: nobody ever locked it.
    with p.on((0, line - .004, d / 2 + .010)):
        p.brass(plate(pill(.100, .110, .030, 4), -.004, .012, .004))
        p.brass(rbox((0, .060, .014), (.044, .080, .012), .005), BRASS_LIT)
        p.put(INK, plate(disc(.010, 10), .010, .0145, .001, at=(0, -.022, 0)), "satin")
        p.put(INK, rbox((0, -.037, .0125), (.006, .022, .004), .001), "satin")
    # A painted squash on the front, worn by years of knees.
    with p.on((0, .190, d / 2 + .001)):
        p.put(CREAM, plate(disc(.092, 26), -.006, .006, .003), "satin")
        p.brass(hoop((0, 0, .004), .092, .005, FRONT, 26, 4))
        for k, x in enumerate((-.034, .034, 0)):
            p.put((SQUASH, SQUASH, SQUASH_LIT)[k], ball((x, -.012, .007), (.034 if k < 2 else .026, .042, .007), 5, 12), "satin")
        p.put(LEAVES[2], rod((0, .028, .008), (.012, .056, .008), .006, sides=5), "satin")
        p.put(LEAVES[0], ball((-.024, .046, .007), (.022, .011, .005), 4, 8, turned(-.4, 2)), "satin")
    # Seed packets under a belt, and one squash he grew himself.
    for x, yaw, tone in ((-.175, .22, "#F2C357"), (-.105, -.10, "#8FC957")):
        t = 1.02
        z, y = (d / 2 + .004) * cos(t), line + .057 + .185 * sin(t)
        with p.on((x, y + .012, z + .010), turned(-.72, 0) @ turned(yaw, 2)):
            p.put(WHITE, plate(pill(.105, .140, .008, 2), .0, .010, .003), "cloth")
            p.put(tone, plate(pill(.085, .080, .006, 2), .006, .012, .002, at=(0, -.018, 0)), "cloth")
            p.put(SQUASH, ball((0, -.020, .013), (.022, .020, .005), 5, 10), "satin")
            p.put(INK, rbox((0, .045, .0105), (.060, .007, .002), .0008), "satin")
    squash(p, (.125, line + .232, .030), .060, turned(.5))
    p.done()


MAKERS = {"seed_trunk": seed_trunk, "horn_case": horn_case, "slide_case": slide_case, "fiddle_case": fiddle_case, "music_stand": music_stand}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in MAKERS] or MAKERS:
        MAKERS[name]()
