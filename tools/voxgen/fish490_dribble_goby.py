"""Dribble Goby: a flat mint disc with frog eyes, a smile, and a drip that never stops."""
from fish490_kit import *

MINT, MINT_LIT, BELLY, SPOT, FIN, FIN_LIT = "#6FD6AE", "#A6EFD0", "#DDF8EA", "#3FA985", "#47B994", "#9AE8C8"
DROP = "#A9E6F7"
fish = Fish("dribble_goby", {"body": (0, 0, 0), "dorsal": (0, .070, .010), "tail": (0, 0, .092), "fin_l": (-.036, -.014, -.020), "fin_r": (.036, -.014, -.020),
                             "drip_a": (-.014, -.070, -.040), "drip_b": (.016, -.071, .030)})
base = blend(.03, egg((0, 0, 0), (.040, .072, .084)), egg((0, .004, .078), (.020, .030, .036)))
BODY = blend(.016, base, egg((-.024, .064, -.030), (.024, .024, .026)), egg((.024, .064, -.030), (.024, .024, .026)))


def tint(p, n):
    spots = np.clip(np.sin(p[:, 2] * 120 + p[:, 1] * 40) * np.sin(p[:, 1] * 150 - p[:, 2] * 30) - .55, 0, 1) * 2.2
    top = mix(MINT, SPOT, spots * .6)
    return mix(BELLY, top, .5 + .5 * np.tanh((n[:, 1] + .45) * 4))


fish.clay("body", MINT, BODY, 1900, finish="satin", tint=tint, hi=(.45, .35, .45))


def tear(c, r, h):
    c = A(c, float)
    return blend(.010, egg(c, (r, r * 1.05, r)), egg(c + A([0, h * .52, 0]), (r * .36, h * .52, r * .36)))


for s in (-1, 1):
    way = unit(A([s * .46, .88, -.42]))
    at = sit(BODY, A([s * .024, .064, -.030]) + way * .05) - way * .003
    eye(fish, "body", at, way, .0235, iris="#2B5A66")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .95, -.18, -.40])), .013, .011, "#F58FA8")
# a wide smile on the lip, and a dimple at each end
smile(fish, "body", BODY, (0, -.016, -.100), np.eye(3), .022, .016, lift=.007, mouth="#3B3A52", tongue="#F27D90")
curve_line(fish, "body", BODY, (0, -.016, -.100), np.eye(3), np.c_[np.linspace(-1, 1, 9) * .030, .004 + .020 * np.linspace(-1, 1, 9)**2 - .016], np.r_[.0006, .0014, .0018, .0020, .0020, .0020, .0018, .0014, .0006], "#3FA985", lift=.0006)
# beads of water clinging to the rim (still ones)
for (x, y, z, r, h) in ((-.028, -.050, -.048, .0105, .024), (.030, -.058, -.010, .0125, .028), (-.022, -.064, .052, .0095, .022), (.034, .032, -.066, .0085, .019)):
    c = sit(BODY, A([x, y, z]) * 1.6)
    fish.add("body", DROP, skin(tear(c - A([0, .002, 0]), r, h), c - .03, c + .04, r / 3.2, 120), "glass")
# the two drips that fall
for nm, r, h in (("drip_a", .0135, .032), ("drip_b", .0120, .028)):
    c = fish.joints[nm] + A([0, -.018, 0])
    fish.add(nm, DROP, skin(tear(c, r, h), c - .03, c + .045, r / 3.4, 130), "glass")
    f = Face.on(tear(c, r, h), c + A([0, 0, -.02]), np.eye(3), .1)
    fish.add(nm, "#FFFFFF", f.inlay(oval((-r * .35, r * .2), r * .26, r * .45, 8), .0006, .3, (0,), sink=.0008), "glow")
fan(fish, "dorsal", (0, .070, .014), (0, .78, .62), (0, .62, -.78), .060, .85, 4, FIN, FIN_LIT, stem=.55, thick=.0085, tall=lambda q: 1 - .3 * q * q)
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .096), (0, s * .42, .91), (0, s * .91, -.42), .062, .50, 3, FIN, FIN_LIT, stem=.35, thick=.0085)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .036, -.014, -.020), (s * .70, -.40, .60), (s * .10, .82, .56), .046, .80, 3, FIN, FIN_LIT, stem=.4, thick=.0075, curl=.10 * s)
fish.done()
