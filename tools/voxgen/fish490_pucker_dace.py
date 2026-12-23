"""Pucker Dace: the Commodore's kind, but younger and slimmer. Silver-pink, big surprised eyes, lips in a permanent kiss."""
from fish490_kit import *

PEARL, LILAC, ROSE, SKY = "#F2E4EB", "#C9B2DA", "#F2A8BC", "#BFD6E6"
PINK, PINK_LIT, PINK_DARK, CHEEK = "#F4728C", "#FFA7B3", "#C84D66", "#F77F8A"
fish = Fish("pucker_dace", {"body": (0, 0, 0), "dorsal": (0, .062, .012), "tail": (0, 0, .108), "fin_l": (-.050, -.026, -.012), "fin_r": (.050, -.026, -.012)})
RAD = A([.060, .072, .090])
BODY = blend(.05, egg((0, 0, -.004), RAD), egg((0, -.002, .066), (.034, .042, .052)), egg((0, -.006, -.088), (.040, .040, .030)))


def pearl(p, n):
    c = mix(PEARL, LILAC, .12 + .72 * np.clip(-n[:, 1] + .1, 0, 1))
    c = mix(c, ROSE, .62 * np.exp(-((n[:, 1] + .05 + .25 * np.sin(n[:, 2] * 4)) / .30)**2))
    c = mix(c, SKY, .45 * np.exp(-((n[:, 1] - .62 + .15 * np.sin(n[:, 0] * 5 + 1)) / .16)**2))
    return mix(c, "#FFFFFF", .35 * np.clip(n[:, 1], 0, 1)**4)


fish.clay("body", PEARL, BODY, 1800, finish="gloss", tint=pearl)
front = Face.on(BODY, (0, 0, 0))
kiss(fish, "body", BODY, front, -.010, .66)
for s in (-1, 1):
    way = unit(A([s * .58, .26, -.76]))
    at = sit(BODY, way * .09) - way * .010
    eye(fish, "body", at, way, .0300, iris="#5A5C86")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .78, -.20, -.58])), .0185, .0170, CHEEK)
    # Raised brows: it is surprised.
    b = Face.on(BODY, (0, 0, 0), turned(unit(A([s * .58, .62, -.52]))))
    brow = np.c_[s * np.linspace(-.016, .016, 7), .004 * np.sin(np.linspace(0, pi, 7))]
    fish.add("body", PINK_DARK, b.line(brow + [0, 0], np.r_[.0008, .0020, .0026, .0028, .0026, .0020, .0008], .0010, 5), "satin")
# gill lines and a few scales
for s in (-1, 1):
    side = Face.on(BODY, (0, 0, 0), turned(unit(A([s, 0, .12]))))
    v = np.linspace(-.026, .028, 6)
    for i in range(2):
        u = (.002 + i * .011 + .008 * (1 - (v / .028)**2)) * s * -1
        fish.add("body", "#D79DB4", side.line(np.c_[u, v], A([.0005, .0014, .0018, .0018, .0014, .0005]), .0004, 5), "gloss")
fan(fish, "dorsal", (0, .060, .014), (0, .80, .52), (0, .52, -.80), .092, .85, 5, PINK, PINK_LIT, stem=.62, thick=.0095, tall=lambda q: 1 - .22 * q * q - .10 * q)
for s in (-1, 1):
    fan(fish, "tail", (0, s * .003, .108), (0, s * .52, .86), (0, s * .86, -.52), .098, .50, 3, PINK, PINK_LIT, stem=.35, thick=.0095)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .048, -.024, -.010), (s * .72, -.30, .55), (s * .10, .85, .42), .066, .80, 4, PINK, PINK_LIT, stem=.40, thick=.008, curl=.10 * s)
fish.done()
