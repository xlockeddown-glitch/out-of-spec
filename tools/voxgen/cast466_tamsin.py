"""Tamsin: a head of twisted locks, a yellow jacket, and a clipboard she hugs so nobody else counts the crates."""
from cast466_kit import *

SKIN, WARM, DEEP = "#7A4629", "#A03A28", "#3A1A10"
HAIR, HAIR_LIT = "#2A1B17", "#3B2721"
CLOTH, CLOTH_DARK, SEAM = "#BC7E10", "#96600C", "#F0C870"
PANTS, PANTS_DARK, PANTS_SEAM = "#4F5430", "#3F4426", "#A6A070"
PATCH, PATCH_SEAM, BOARD = "#A48C68", "#5E4A34", "#7A5434"

tamsin = Person("tamsin", {"torso": (0, .56, 0), "head": (0, .985, .01), "arm_l": (-.178, .872, 0), "arm_r": (.178, .872, 0),
                           "leg_l": (-.09, .56, 0), "leg_r": (.09, .56, 0)})
SKULL = blend(.07, egg((0, 1.222, .005), (.166, .162, .156)), egg((0, 1.120, -.040), (.118, .092, .108)))
JACKET = blend(.05, form([(.520, .206, .166, .166), (.62, .190, .152, .152), (.74, .172, .140, .138), (.85, .166, .124, .128), (.93, .115, .092, .100), (.985, .074, .068, .072)],
                         2.2, [(5, .4, .03), (3, 1.4, .02)]), limb([(-.145, .872, 0), (.145, .872, 0)], [.072, .072]))
JACKET = creased(JACKET, [((-.17, .66, -.10), (-.06, .63, -.17), .016, -.006), ((.17, .67, -.10), (.05, .635, -.17), .016, -.006),
                          ((-.16, .70, .10), (.10, .66, .17), .018, .006), ((.16, .73, .10), (-.08, .70, .16), .018, .006)])


def head():
    neck = limb([(0, .93, .012), (0, 1.08, .010)], [.056, .058])
    head_on(tamsin, SKULL, ((0, 1.150, -.160), (.024, .021, .024)), neck, SKIN, WARM, (.166, 1.146, .010, .92, .5), (.098, 1.112, -.10),
            (-.21, .92, -.23), (.21, 1.42, .20), ear_dark="#3E1A10")
    front = Face.on(SKULL, (0, 1.165, 0))
    Eyes(tamsin, front, .067, .020, .036, .045, iris="#3A1E12", ink="#140A07", lash="#1C0F0B", lashes=2, look=(.0, 0), big=1.0, pupil=.72, line=.0050, smile=.15)
    brow(tamsin, front, HAIR, [(-.036, .090), (-.062, .103), (-.092, .100), (-.114, .084)], .0105, lift=.004)
    brow(tamsin, front, HAIR, [(.036, .094), (.062, .110), (.092, .108), (.114, .092)], .0105, lift=.004)
    smile(tamsin, front, [(-.040, -.068), (-.020, -.080), (.002, -.084), (.026, -.079), (.046, -.062)], "#3E160E", .0046)


def hair():
    c, r = A([0, 1.235, .022]), A([.176, .160, .164])
    cap = cut(.02, egg(c, r), egg((0, 1.135, -.17), (.150, .168, .150)))
    tamsin.add("head", HAIR, skin(cap, (-.21, 1.03, -.18), (.21, 1.43, .22), .0125, 260), "satin")
    rng = np.random.default_rng(8)
    part = A([-.045, 0, -.03])

    def twist(az, high, low, hang, size, puff, curl=.5):
        """One twisted lock: out of the parting, over the scalp, and down; its end turns in."""
        pts = []
        for i, el in enumerate(np.linspace(high, low, 4)):
            d = A([sin(az) * cos(el), sin(el), -cos(az) * cos(el)])
            pts.append(c + part * max(0, sin(el))**4 + d * (r + size * .55 + puff * sin(pi * min(1, i / 3 + .15))))
        d = A([sin(az), 0, -cos(az)])
        end = pts[-1]
        if hang > 0:
            pts += [end + d * .012 - [0, hang * .55, 0], end + d * (.012 - curl * .03) - [0, hang, 0]]
        else:
            pts += [end + d * .020 - [0, .016, 0]]
        tamsin.add("head", HAIR_LIT if rng.random() < .4 else HAIR, rope(pts, size, 1.5 + .4 * rng.random(), 3, 5, 2, rng.random() * 6, (.7, .62)), "satin")

    # Under: round the back and the sides, down to the jaw.
    for az in np.linspace(1.18, 2 * pi - 1.18, 11):
        back = abs(az - pi) / 2
        twist(az, .75, .02, .125 + .025 * rng.random() - .02 * back, .034, .016)
    # Over them: a shorter layer, shoulders of the bob.
    for az in np.linspace(1.05, 2 * pi - 1.05, 9) + .14:
        twist(az, 1.25, .22, .045 + .03 * rng.random(), .034, .040)
    # Across the brow, out of the parting to both sides, clear of the eyes.
    for az, low, hang in ((-1.02, .26, .045), (-.62, .54, 0), (-.18, .72, 0), (.26, .72, 0), (.66, .50, .015), (-.86, .30, .03), (.88, .30, .035), (1.06, .26, .05)):
        twist(az, 1.30, low, hang, .033, .034)
    # Over the crown, so the top is round and not combed flat.
    for a, b, d in (((-.09, .150, -.06), (-.01, .205, -.07), (.085, .160, -.075)), ((-.10, .150, .01), (-.01, .212, .0), (.095, .158, .0)),
                    ((-.09, .145, .08), (.0, .198, .08), (.09, .150, .075)), ((-.05, .165, -.10), (-.085, .150, -.03), (-.09, .150, .05))):
        tamsin.add("head", HAIR_LIT, rope([c + a, c + b, c + d], .034, 1.4, 4, 5, 2, rng.random() * 6, (.6, .6)), "satin")


def torso():
    tamsin.add("torso", CLOTH, skin(cut(.006, keep(.006, JACKET, above(.545), below(.952)), egg((0, .985, -.045), (.060, .085, .060))), (-.25, .52, -.21), (.25, 1.0, .21), .0115, 820))
    p, n = girdle(JACKET, .556, 45)
    tamsin.add("torso", CLOTH_DARK, loop(p + n * .001, .013, .0075, 6, n))
    tamsin.add("torso", SEAM, run(p + n * .009 + [0, .002, 0], n))
    collar(tamsin, CLOTH, (0, .942, .008), .074, .072, .060, .034, .42, .75, seam=SEAM)
    front = Face.on(JACKET, (0, .75, 0))
    placket = poly([(-.020, -.200), (.022, -.200), (.020, .190), (-.018, .190)], .004, 2)
    tamsin.add("torso", CLOTH, front.inlay(placket, .006, .12, (0, .6)))
    for s in (-1, 1):
        tamsin.add("torso", SEAM, front.stitches([(s * .013, -.19), (s * .013, -.09)], .0019, .36, .022, .0068))
    for v in (-.170, -.105):
        tamsin.add("torso", STUD, front.dot(.001, v, .0100, .012, sides=10, base=.005), "metal")
    low = Face.on(JACKET, (0, .630, 0))
    for s in (-1, 1):
        pocket(tamsin, "torso", Face.on(JACKET, (0, .622, 0), yaw(-s * .62)), (0, .0), .050, .045, CLOTH, SEAM, CLOTH_DARK, puff=.014)
        # Yoke seams over the shoulders.
        q, m = lay(JACKET, [(s * .055, .93, -.09), (s * .11, .895, -.10), (s * .150, .87, -.075)], 4)
        tamsin.add("torso", SEAM, run(q + m * .001, m))
    q, m = lay(JACKET, [(-.15, .86, .09), (-.08, .845, .13), (0, .84, .135), (.08, .845, .13), (.15, .86, .09)], 4)
    tamsin.add("torso", SEAM, run(q + m * .001, m))
    # A belt pouch on her right hip, hung from a strap.
    side = Face.on(blend(.02, JACKET, egg((0, .53, 0), (.200, .16, .160))), (0, .585, 0), yaw(-1.30))
    pocket(tamsin, "torso", side, (.0, -.018), .042, .058, "#5C5A38", "#A6A070", "#474628", puff=.050)
    tamsin.add("torso", "#474628", side.inlay(poly([(-.012, .03), (.012, .03), (.012, .085), (-.012, .085)], .003, 2), .008, .2, (0, .6)))


def board():
    """Hugged to the chest, clip up."""
    rot = pitch(-.10) @ spin(-.05)
    at = A([.004, .770, -.172])
    slab = block((0, 0, 0), (.118, .150, .0085), .007)
    pos, nor, idx = skin(slab, (-.14, -.17, -.02), (.14, .17, .02), .0075, 150)

    def put(shape):
        return [(q[0] @ rot.T + at, q[1] @ rot.T, q[2]) for q in (shape if isinstance(shape, list) else [shape])]
    part = "torso__Clipboard"
    tamsin.add(part, BOARD, put((pos, nor, idx)), "satin")
    face = Face.on(slab, (0, 0, 0))
    tamsin.add(part, "#5E3D24", put(face.line(closed(poly([(-.108, -.140), (.108, -.140), (.108, .140), (-.108, .140)], .012, 3)), .0022, .0, 4)), "satin")
    clip = blend(.006, block((0, .138, -.012), (.052, .015, .010), .006), block((0, .158, -.010), (.030, .014, .007), .006))
    ring = lambda p: np.hypot(np.linalg.norm((p - A([0, .180, -.009]))[:, :2], axis=1) - .014, p[:, 2] + .009) - .0055
    tamsin.add(part, STEEL, put(skin(blend(.006, clip, ring), (-.07, .11, -.035), (.07, .21, .012), .0055, 420)), "metal")
    for x in (-.036, .036):
        tamsin.add(part, STEEL_DARK, put(face.dot(x, .138, .0065, .0165, sides=8, base=.012)), "metal")


def limbs():
    sleeve_arm(tamsin, 1, (.170, .872, 0), (.262, .662, -.055), (.050, .712, -.252), aim((-.94, .20, .10), (0, .05, 1), 1), CLOTH, CLOTH, SKIN, DEEP,
               elbow=PATCH, elbow_seam=PATCH_SEAM, seam=SEAM, curl=(.22, .26, .30, .36), thumb=.15, spread=.05)
    sleeve_arm(tamsin, -1, (-.170, .872, 0), (-.262, .648, -.055), (-.045, .626, -.252), aim((.95, -.02, .12), (0, .05, 1), -1), CLOTH, CLOTH, SKIN, DEEP,
               elbow=PATCH, elbow_seam=PATCH_SEAM, seam=SEAM, curl=(.22, .26, .30, .36), thumb=.15, spread=.05)
    for s in (-1, 1):
        trouser_leg(tamsin, s, [(.078, .575, 0), (.102, .375, -.004), (.112, .222, .004)], [.106, .096, .088], PANTS, PANTS_SEAM, PATCH, PATCH_SEAM,
                    PANTS, PANTS_DARK, pocket_at=(0, .050), top=.70)
        work_boot(tamsin, "leg_r" if s > 0 else "leg_l", s * .120, s, 1.10, 1.06, .200)


head()
hair()
torso()
board()
limbs()
bigger_head(tamsin, 1.34, (0, .985, .01), .022, 9)
lit_skin(tamsin, SKIN)
tamsin.write()
