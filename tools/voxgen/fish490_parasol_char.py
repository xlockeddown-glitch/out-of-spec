"""Parasol Char: a long teal fish, calm in half-shut eyes, who carries its own parasol for a dorsal fin."""
from fish490_kit import *

TEAL, TEAL_LIT, BELLY, SPOT, FIN, FIN_LIT = "#2DA79E", "#62D2C4", "#F6E2C4", "#FFF0D0", "#1F857F", "#7ADBCB"
RED, CREAM, POLE = "#E24840", "#FFF3DC", "#C7A56A"
fish = Fish("parasol_char", {"body": (0, 0, 0), "dorsal": (0, .056, -.002), "tail": (0, 0, .134), "fin_l": (-.044, -.024, -.040), "fin_r": (.044, -.024, -.040)})
BODY = blend(.045, egg((0, 0, 0), (.046, .056, .112)), egg((0, .002, .108), (.024, .032, .052)), egg((0, -.004, -.096), (.034, .038, .036)))


def tint(p, n):
    spots = np.clip(np.sin(p[:, 2] * 150 + p[:, 0] * 30) * np.sin(p[:, 1] * 160 + p[:, 2] * 40 + 1) - .62, 0, 1) * 3.0
    top = mix(mix(TEAL, "#1F8680", .5 - .5 * n[:, 1]), SPOT, np.clip(spots, 0, 1) * (n[:, 1] > -.2))
    return mix(BELLY, top, .5 + .5 * np.tanh((n[:, 1] + .26) * 4.0))


fish.clay("body", TEAL, BODY, 1800, finish="satin", tint=tint)
for s in (-1, 1):
    way = unit(A([s * .62, .30, -.72]))
    at = sit(BODY, A([s * .03, .03, -.11]) + way * .06) - way * .006
    eye(fish, "body", at, way, .0235, lid=(.12, 0.0), lid_tint=vgrad("#1F8680", "#2DA79E"), iris="#1F4A50")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .88, -.22, -.44])), .0125, .0105, "#F58C7A")
smile(fish, "body", BODY, (0, -.020, -.130), np.eye(3), .015, .008, lift=.006, mouth="#3E2430", tongue=None)
# the parasol: a ribbed canopy on a pole, tipped back a little; the whole thing is the dorsal
rot = pitch(-.30)
canopy = [(0, .004), (.030, .002), (.070, -.004), (.074, -.001), (.070, .006), (.056, .020), (.036, .030), (.016, .037), (.004, .040), (0, .0435)]
root = A([0, .056, -.002])
pole = np.c_[np.zeros(6), np.linspace(-.012, .062, 6), np.zeros(6)] @ rot.T + root
w = np.full(6, .0030)
fish.add("dorsal", POLE, sweep(pole, w, w, 7, X), "satin")
at = root + rot @ A([0, .060, 0])


def umbrella(p, n):
    q = p - at
    k = np.floor((np.arctan2(q[:, 0], q[:, 2]) + pi) / (2 * pi) * 8).astype(int)
    c = mix(CREAM, RED, (k % 2).astype(float))
    return c * (.92 + .1 * np.clip(n[:, 1], -1, 1)[:, None])


fish.add("dorsal", RED, turn(canopy, 16, rot, at), "cloth", umbrella)
fish.add("dorsal", "#F2C94C", skin(egg(at + rot @ A([0, .046, 0]), (.0045, .0055, .0045)), at - .02 + rot @ A([0, .04, 0]), at + .02 + rot @ A([0, .05, 0]), .0020, 60), "metal")
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .136), (0, s * .40, .92), (0, s * .92, -.40), .088, .60, 3, FIN, FIN_LIT, stem=.30, thick=.0085)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .044, -.024, -.040), (s * .72, -.30, .56), (s * .10, .84, .50), .050, .80, 3, FIN, FIN_LIT, stem=.4, thick=.0070, curl=.10 * s)
fish.done()
