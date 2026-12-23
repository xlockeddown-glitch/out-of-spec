"""Blue-hour Trout: a deep blue evening fish with little lights along its side that glow."""
from fish490_kit import *

NAVY, DEEP, BELLY, FIN, FIN_LIT, LAMP = "#1F3F9A", "#142A70", "#6F8FDB", "#2A3F9E", "#8CB0FF", "#8DF3FF"
fish = Fish("blue_hour_trout", {"body": (0, 0, 0), "dorsal": (0, .064, .004), "tail": (0, 0, .134), "fin_l": (-.046, -.028, -.034), "fin_r": (.046, -.028, -.034),
                                "body__Lights": (0, 0, 0)})
BODY = blend(.05, egg((0, 0, 0), (.050, .066, .118)), egg((0, .002, .106), (.022, .034, .050)), egg((0, -.004, -.098), (.034, .040, .040)))


def tint(p, n):
    return mix(BELLY, mix(NAVY, DEEP, np.clip(.5 * n[:, 1] + .3, 0, 1)), .5 + .5 * np.tanh((n[:, 1] + .22) * 3.6))


fish.clay("body", NAVY, BODY, 1900, finish="satin", tint=tint)
for s in (-1, 1):
    way = unit(A([s * .64, .30, -.70]))
    at = sit(BODY, A([s * .03, .03, -.11]) + way * .06) - way * .007
    eye(fish, "body", at, way, .0245, iris="#3FB6D8")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .88, -.20, -.44])), .0120, .0100, "#7A8CF0")
smile(fish, "body", BODY, (0, -.020, -.128), np.eye(3), .014, .008, lift=.005, mouth="#101840", tongue=None)
# the lights: a row of round lamps down each flank, a pair up on the brow
rng = np.random.RandomState(3)
lamps = []
for s in (-1, 1):
    for z in np.linspace(-.062, .074, 8):
        lamps.append(A([s * .12, -.004 + .010 * np.sin(z * 50) * 0, z]))
    for z in (-.080, -.058):
        lamps.append(A([s * .08, .030, z]) if z > -.07 else A([s * .06, .030, z]))
for p in lamps:
    at = sit(BODY, p)
    nrm = slope(BODY, at[None])[0]
    x = unit(np.cross(Y if abs(nrm[1]) < .9 else X, nrm))
    rot = np.column_stack([x, nrm, np.cross(x, nrm)])
    r = .0090
    fish.add("body__Lights", LAMP, turn([(.0, -.0010), (r, -.0010), (r * 1.04, .0012), (r * .85, .0042), (r * .45, .0068), (0, .0078)], 9, rot, at), "lit")
fan(fish, "dorsal", (0, .066, .008), (0, .76, .64), (0, .64, -.76), .062, .90, 4, FIN, FIN_LIT, stem=.55, thick=.0085, tall=lambda q: 1 - .3 * q * q)
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .138), (0, s * .52, .86), (0, s * .86, -.52), .094, .60, 3, FIN, FIN_LIT, stem=.30, thick=.0085)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .046, -.028, -.034), (s * .72, -.30, .56), (s * .10, .84, .50), .052, .80, 3, FIN, FIN_LIT, stem=.4, thick=.0070, curl=.10 * s)
fish.done()
