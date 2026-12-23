"""Grumble Tetra: tiny, violet, a deep frown, a little round cloud of cross."""
from fish490_kit import *

VIOLET, VIOLET_LIT, VIOLET_DARK, BELLY, FIN, FIN_LIT = "#9A78D0", "#B896EA", "#5E3F9A", "#CDB6F0", "#8A62C6", "#B596E3"
fish = Fish("grumble_tetra", {"body": (0, 0, 0), "dorsal": (0, .046, .010), "tail": (0, 0, .054), "fin_l": (-.046, -.012, -.006), "fin_r": (.046, -.012, -.006)})
BODY = blend(.03, egg((0, 0, 0), (.050, .052, .054)), egg((0, 0, .040), (.026, .030, .030)))


def tint(p, n):
    return mix(BELLY, VIOLET, .5 + .5 * np.tanh((n[:, 1] + .35) * 3.5))


fish.clay("body", VIOLET, BODY, 1500, finish="satin", tint=tint)
# Round studs all over: it bristles.
phi = pi * (3 - 5**.5)
studs = []
for i in range(46):
    y = 1 - 2 * (i + .5) / 46
    r = (1 - y * y)**.5
    d = unit(A([cos(phi * i) * r, y, sin(phi * i) * r]))
    if d[2] < -.45 and abs(d[0]) < .7 and -.3 < d[1] < .55:  # leave the face clear
        continue
    if d[2] > .72:
        continue
    studs.append(d)
for d in studs:
    at = sit(BODY, d * .05)
    nrm = slope(BODY, at[None])[0]
    x = unit(np.cross(Y if abs(nrm[1]) < .9 else X, nrm))
    rot = np.column_stack([x, nrm, np.cross(x, nrm)])
    fish.add("body", VIOLET_LIT, turn([(.0058, -.0020), (.0060, .0008), (.0045, .0036), (.0020, .0054), (0, .0060)], 6, rot, at), "satin")
for s in (-1, 1):
    way = unit(A([s * .56, .26, -.78]))
    at = sit(BODY, way * .06) - way * .006
    eye(fish, "body", at, way, .0165, iris="#4A3A78")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .82, -.20, -.52])), .0100, .0090, "#E58BC8")
    # Cross: a heavy brow, its inner end pulled down toward the nose.
    b = Face.on(BODY, (0, 0, 0), turned(unit(A([s * .42, .62, -.66]))))
    xs = np.linspace(-1, 1, 7)
    brow = np.c_[xs * .020, -s * xs * .0085 + .0015]
    fish.add("body", VIOLET_DARK, b.line(brow, np.r_[.0020, .0040, .0054, .0058, .0054, .0040, .0020], .0014, 5), "satin")
# A deep frown under the eyes: ends turned down.
face = Face.on(BODY, (0, 0, 0), np.eye(3), .1)
x = np.linspace(-1, 1, 11)
fish.add("body", VIOLET_DARK, face.line(np.c_[x * .021, -.019 + .0085 * (1 - x * x)], np.r_[.0010, .0028, .0038, .0044, .0046, .0046, .0046, .0044, .0038, .0028, .0010], .0014, 5), "satin")
fan(fish, "dorsal", (0, .046, .012), (0, .80, .52), (0, .52, -.80), .040, .85, 3, FIN, FIN_LIT, stem=.6, thick=.0055)
for s in (-1, 1):
    fan(fish, "tail", (0, s * .002, .056), (0, s * .52, .86), (0, s * .86, -.52), .044, .50, 2, FIN, FIN_LIT, stem=.35, thick=.0055)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .046, -.012, -.006), (s * .72, -.30, .55), (s * .10, .85, .42), .034, .80, 3, FIN, FIN_LIT, stem=.40, thick=.0050, curl=.10 * s)
fish.done(reach=.02, cell=.0032)
