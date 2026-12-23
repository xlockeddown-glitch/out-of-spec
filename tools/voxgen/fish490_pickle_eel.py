"""Pickle Eel: it is a pickle. Olive, bumpy, a buck-toothed grin, and a tail that curls up like a stalk."""
from fish490_kit import *

OLIVE, OLIVE_LIT, OLIVE_DARK, BELLY, FIN, FIN_LIT = "#7A9B2E", "#A8C84A", "#4F6B1C", "#C9DC7A", "#B9CF4A", "#E4F08A"
fish = Fish("pickle_eel", {"body": (0, 0, 0), "dorsal": (0, .050, .000), "tail": (0, .004, .086), "fin_l": (-.046, -.010, -.050), "fin_r": (.046, -.010, -.050)})
axis = lambda z: A([0, .010 * (1 - (z / .11)**2) - .002, z])
zs = np.array([-.098, -.075, -.040, 0, .040, .070, .090])
rs = np.array([.032, .050, .058, .060, .058, .050, .034])
BODY = limb([axis(z) for z in zs], rs)


def tint(p, n):
    k = .5 + .5 * np.sin(p[:, 2] * 55 + 1.0) * .35
    return mix(BELLY, mix(OLIVE, OLIVE_DARK, k * .6), .5 + .5 * np.tanh((n[:, 1] + .30) * 3.2))


fish.clay("body", OLIVE, BODY, 1300, finish="satin", tint=tint, lo=(-.3, -.2, -.3), hi=(.3, .25, .3))
# warts: a staggered grid of little domes, paler on top
rng = np.random.RandomState(7)
for i, z in enumerate(np.linspace(-.084, .078, 12)):
    for j in range(7):
        a = j * 2 * pi / 7 + (i % 2) * pi / 7 + rng.uniform(-.12, .12)
        if abs(sin(a)) < .12 and cos(a) < -.2:
            continue
        d = A([sin(a), cos(a), 0])
        if cos(a) < -.55 or (z < -.062 and cos(a) > -.1 and abs(sin(a)) < .55):
            continue
        at = sit(BODY, axis(z) + d * .12 + A([0, 0, rng.uniform(-.004, .004)]))
        nrm = slope(BODY, at[None])[0]
        x = unit(np.cross(Y if abs(nrm[1]) < .9 else X, nrm))
        rot = np.column_stack([x, nrm, np.cross(x, nrm)])
        r = .0050 + .0014 * rng.rand()
        fish.add("body", OLIVE_LIT if cos(a) > 0 else OLIVE, turn([(r, -.0015), (r, .0008), (r * .6, .0034), (0, .0046)], 6, rot, at), "satin")
face_z = -.108
for s in (-1, 1):
    way = unit(A([s * .50, .55, -.67]))
    at = sit(BODY, A([s * .03, .035, -.09]) + way * .05) - way * .004
    eye(fish, "body", at, way, .0215, iris="#4C3A1E")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .90, -.10, -.40])), .0120, .0105, "#F0877B")
    b = Face.on(BODY, (0, 0, 0), turned(unit(A([s * .46, .74, -.50]))))
    xs = np.linspace(-1, 1, 5)
    fish.add("body", OLIVE_DARK, b.line(np.c_[xs * .012, .0035 * (1 - xs * xs) + s * xs * .0012], np.r_[.0008, .0020, .0024, .0020, .0008], .0010, 5), "satin")
# the grin, with two big front teeth
smile(fish, "body", BODY, (0, -.020, -.104), np.eye(3), .024, .016, lift=.006, mouth="#43211B", tongue="#EE7A86")
face = Face.on(BODY, (0, -.020, -.104), np.eye(3), .1)
for dx in (-.0058, .0058):
    fish.add("body", "#FFFBEA", face.inlay(oval((dx, -.0022), .0050, .0072, 10, .2), .0010, .3, (0,), sink=.0010), "gloss")
# the tail: the curl of a stalk, rising behind and bending forward
pts = A([(0, .004, .082), (0, .012, .108), (0, .034, .126), (0, .058, .116), (0, .060, .094), (0, .046, .088)])
path = smooth_path(pts, 6)
t = np.linspace(0, 1, len(path))
w = np.interp(t, [0, .35, 1], [.036, .022, .008])
fish.add("tail", OLIVE, sweep(path, w, w, 8, X), "satin", tint)
for z0, k in ((.086, 1.0),):
    fan(fish, "tail", (0, .050, .090), (0, -.70, .70), (0, .70, .70), .034, .70, 3, FIN, FIN_LIT, stem=.4, thick=.0070)
fan(fish, "dorsal", (0, .054, .008), (0, .80, .60), (0, .60, -.80), .036, .85, 4, FIN, FIN_LIT, stem=.6, thick=.0065)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .047, -.010, -.050), (s * .76, -.30, .50), (s * .10, .84, .50), .032, .80, 3, FIN, FIN_LIT, stem=.4, thick=.0060, curl=.10 * s)
fish.done()
