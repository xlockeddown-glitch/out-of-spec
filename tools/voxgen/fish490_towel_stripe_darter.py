"""Towel-stripe Darter: a slim fish in beach-towel stripes, eyes shut and propped up on its fins."""
from fish490_kit import *

CORAL, TEAL, CREAM, SUN, INKY = "#F2705A", "#2FB6B0", "#FFF0D2", "#FFC83D", "#6B2C2A"
fish = Fish("towel_stripe_darter", {"body": (0, 0, 0), "dorsal": (0, .050, .012), "tail": (0, 0, .090), "fin_l": (-.034, -.032, -.034), "fin_r": (.034, -.032, -.034)})
BODY = blend(.035, egg((0, 0, 0), (.042, .048, .086)), egg((0, .002, .074), (.022, .030, .042)), egg((0, -.004, -.074), (.030, .030, .030)))
BANDS = [CORAL, CREAM, TEAL, CREAM, SUN, CREAM]
WID = .0225


def stripes(p, n):
    k = np.floor((p[:, 2] + .12) / WID).astype(int)
    out = A([A(hex_rgb(BANDS[i % len(BANDS)])) / 255 for i in k])
    head = p[:, 2] < -.072
    out[head] = A(hex_rgb(CORAL)) / 255
    return out * (.90 + .12 * np.clip(n[:, 1], -1, 1)[:, None])


fish.clay("body", CORAL, BODY, 1700, finish="cloth", tint=stripes)
# a fringe of towel threads at the tail end ties it all together
for s in (-1, 1):
    way = unit(A([s * .68, .24, -.70]))
    at = sit(BODY, way * .09) - way * .007
    # eyes shut: a happy arc, lashes down
    b = Face.on(BODY, (0, 0, 0), turned(unit(A([s * .62, .30, -.72]))))
    xs = np.linspace(-1, 1, 9)
    fish.add("body", INKY, b.line(np.c_[xs * .015, .0070 * (1 - xs * xs) - .004], np.r_[.0008, .0020, .0030, .0034, .0036, .0034, .0030, .0020, .0008], .0012, 5), "satin")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .86, -.18, -.48])), .0120, .0100, "#FF8F8A")
smile(fish, "body", BODY, (0, -.020, -.098), np.eye(3), .012, .008, lift=.0035, mouth="#5B2330", tongue="#F27D90")
fan(fish, "dorsal", (0, .050, .016), (0, .80, .60), (0, .60, -.80), .048, .90, 4, [TEAL, CREAM, SUN, CREAM], None, stem=.55, thick=.0075, tall=lambda q: 1 - .3 * q * q)
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .094), (0, s * .36, .93), (0, s * .93, -.36), .070, .50, 3, [CORAL, CREAM, TEAL], None, stem=.35, thick=.0080)
# fins propped straight down like two little arms
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .034, -.032, -.034), (s * .30, -.94, .10), (s * .95, -.20, .24), .056, .58, 3, [SUN, CREAM, CORAL], None, stem=.45, thick=.0075, curl=.06 * s)
fish.done()
