"""Bathing-cap Bream: a round blue fish in a white dimpled swim cap with a chin strap."""
from fish490_kit import *

BLUE, BLUE_LIT, BELLY, FIN, FIN_LIT = "#3F8FE3", "#78B8F5", "#B4DCF8", "#2F6FCB", "#86BEF2"
CAP, CAP_DIM, GOLD = "#F6F4EE", "#C9D9EA", "#F2C94C"
fish = Fish("bathing_cap_bream", {"body": (0, 0, 0), "dorsal": (0, .078, .026), "tail": (0, 0, .098), "fin_l": (-.066, -.026, -.018), "fin_r": (.066, -.026, -.018)})
BODY = blend(.04, egg((0, 0, 0), (.068, .080, .082)), egg((0, .002, .074), (.032, .040, .040)))


def tint(p, n):
    return mix(BELLY, BLUE, .5 + .5 * np.tanh((n[:, 1] + .28) * 3.6))


fish.clay("body", BLUE, BODY, 1700, finish="satin", tint=tint)
# the cap: a skin over the crown, from the brow back past the gills
shell = cut(.002, keep(.006, grow(BODY, .0085), lambda p: A([-.4, 1, .3]) @ unit(A([0, 1, 0])) * 0 + (.030 - p[:, 1] + (p[:, 2] + .004) * .15), lambda p: p[:, 2] - .036), BODY)
shell = keep(.003, cut(.002, grow(BODY, .0085), BODY), lambda p: (.026 - p[:, 1]) - (p[:, 2] + .01) * .12, lambda p: p[:, 2] - .040)


def dimples(p, n):
    a = np.cos(p[:, 0] * 280) * np.cos(p[:, 2] * 280 + p[:, 0] * 100) + np.cos(p[:, 1] * 290 + 1.2) * .6
    return mix(CAP, CAP_DIM, np.clip((a - .6) * 2.2, 0, 1) * .8)


low, high = box_of(shell)
fish.add("body", CAP, skin(shell, low, high, .0030, 1800), "satin", dimples)
# chin strap: a band round the cheeks and under the chin, with a little gold snap
band = keep(.0015, cut(.001, grow(BODY, .0050), BODY), lambda p: np.abs((p[:, 2] + .040) + p[:, 1] * .55) - .0070, lambda p: p[:, 1] - .030)
low, high = box_of(band)
fish.add("body", "#E9ECF2", skin(band, low, high, .0024, 700), "cloth")
snap = sit(BODY, A([0, -.15, -.060]))
fish.add("body", GOLD, skin(egg(snap, (.0085, .0050, .0085)), snap - .02, snap + .02, .0028, 80), "metal")
for s in (-1, 1):
    way = unit(A([s * .64, .02, -.77]))
    at = sit(BODY, way * .10) - way * .009
    eye(fish, "body", at, way, .0300, iris="#27396B")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .80, -.30, -.52])), .0155, .0135, "#F690A8")
    # a happy lift of the brow under the cap
    b = Face.on(BODY, (0, 0, 0), turned(unit(A([s * .56, .24, -.80]))))
    xs = np.linspace(-1, 1, 7)
    fish.add("body", "#27396B", b.line(np.c_[xs * .016, .018 + .006 * (1 - xs * xs)], np.r_[.0008, .0016, .0020, .0022, .0020, .0016, .0008], .0010, 5), "satin")
smile(fish, "body", BODY, (0, -.032, -.084), np.eye(3), .015, .011, lift=.004, mouth="#3B2744", tongue="#F27D90")
fan(fish, "dorsal", (0, .078, .030), (0, .74, .67), (0, .67, -.74), .070, .90, 4, FIN, FIN_LIT, stem=.55, thick=.0095, tall=lambda q: 1 - .28 * q * q)
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .102), (0, s * .38, .93), (0, s * .93, -.38), .092, .50, 3, FIN, FIN_LIT, stem=.35, thick=.0095)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .066, -.026, -.018), (s * .70, -.34, .60), (s * .10, .84, .54), .064, .80, 4, FIN, FIN_LIT, stem=.40, thick=.0085, curl=.10 * s)
fish.done()
