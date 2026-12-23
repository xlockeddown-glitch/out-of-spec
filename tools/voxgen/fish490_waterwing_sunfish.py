"""Waterwing Sunfish: a tall gold disc that has put orange arm floats on its fins, to be safe."""
from fish490_kit import *

GOLD, GOLD_LIT, BELLY, FIN, FIN_LIT = "#F4C334", "#FFE27A", "#FFF0B0", "#E8A92A", "#FFDB6A"
FLOAT, FLOAT_LIT, FLOAT_DARK, WHITE = "#FF7A1C", "#FFA550", "#D4500E", "#FFF8EA"
fish = Fish("waterwing_sunfish", {"body": (0, 0, 0), "dorsal": (0, .082, .020), "tail": (0, 0, .084), "fin_l": (-.050, -.010, -.012), "fin_r": (.050, -.010, -.012)})
BODY = blend(.03, egg((0, 0, 0), (.044, .086, .078)), egg((0, .0, .070), (.020, .034, .030)))


def tint(p, n):
    ring = np.clip(np.sin(p[:, 1] * 90) * np.sin(p[:, 2] * 80) - .65, 0, 1) * 1.2
    return mix(mix(BELLY, GOLD, .5 + .5 * np.tanh((n[:, 1] + .35) * 3.4)), "#D99A1E", ring * .5)


fish.clay("body", GOLD, BODY, 1800, finish="satin", tint=tint)
for s in (-1, 1):
    way = unit(A([s * .55, .30, -.78]))
    at = sit(BODY, way * .10) - way * .008
    eye(fish, "body", at, way, .0270, iris="#6A4515")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .82, -.28, -.50])), .0135, .0115, "#FF8A6A")
# a small round "oh!" mouth: it is looking at its floats
face = Face.on(BODY, (0, -.030, -.090), np.eye(3), .1)
fish.add("body", "#5A2A1E", face.inlay(oval((0, 0), .0085, .0095, 14), .0008, .2, (0, .5), sink=.0012), "satin")
fish.add("body", "#F27D90", face.inlay(oval((0, -.0030), .0050, .0042, 10), .0010, .2, (0,), sink=.0010), "satin")
# the arm floats: two puffed rings standing on its flanks, each with a valve and a white stripe
R, tube = .031, .0150
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    c = fish.joints[side] + A([s * .016, 0, 0])
    t = np.linspace(0, 2 * pi, 33)
    ring = np.c_[np.full(33, c[0]), c[1] + R * np.cos(t), c[2] + R * np.sin(t)]
    pos, nor, idx = loop(ring, tube, tube * .96, sides=12, normal=X)

    def stripe(p, n, c=c):
        a = np.arctan2(p[:, 2] - c[2], p[:, 1] - c[1])
        return mix(mix(FLOAT_DARK, FLOAT, .55 + .45 * np.clip(n[:, 1] * .6 + .5, 0, 1)), WHITE, np.clip(.5 - np.abs(np.sin(a * 3 + 1.0)) * 4.0, 0, 1) * .85)
    fish.add(side, FLOAT, (pos, nor, idx), "gloss", lambda p, n, c=c: mix(FLOAT_DARK, FLOAT_LIT, .5 + .5 * np.clip(n[:, 1] * .8 + (p[:, 1] - c[1]) * 10, -1, 1)))
    top = c + A([0, R + tube * .9, 0])
    fish.add(side, WHITE, turn([(.0075, 0), (.0070, .0070), (.0092, .0100), (.0092, .0135), (.0045, .0145)], 8, np.eye(3), top - A([0, .0020, 0])), "gloss")
    fish.add(side, GOLD, skin(egg(c + A([-s * .008, -.002, -.002]), (.006, .017, .016)), c - .04, c + .04, .0028, 120), "satin")
    fan(fish, side, c + A([-s * .010, -.012, .010]), (s * .70, -.44, .56), (s * .10, .82, .56), .022, .74, 3, FIN, FIN_LIT, stem=.4, thick=.0055)
fan(fish, "dorsal", (0, .084, .024), (0, .84, .54), (0, .54, -.84), .060, .90, 5, FIN, FIN_LIT, stem=.55, thick=.0090, tall=lambda q: 1 - .34 * q * q)
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .086), (0, s * .52, .86), (0, s * .86, -.52), .056, .50, 3, FIN, FIN_LIT, stem=.35, thick=.0085)
fish.done()
