"""Rustwhisker Mudminnow: stubby, brown, orange whiskers, and rust worn like a scarf."""
from fish490_kit import *

BROWN, TAN, CREAM, ORANGE, ORANGE_LIT = "#8F5C38", "#B07B4C", "#F3DDB2", "#EE8A2E", "#F6B24F"
RUST, RUST_DARK, RUST_LIT = "#BA4A20", "#8C3216", "#DD7A33"
fish = Fish("rustwhisker_mudminnow", {"body": (0, 0, 0), "dorsal": (0, .062, .020), "tail": (0, 0, .118), "fin_l": (-.052, -.024, -.040), "fin_r": (.052, -.024, -.040),
                                     "whisker_l": (-.036, -.022, -.098), "whisker_r": (.036, -.022, -.098), "scarf": (.040, .020, -.050)})
BODY = blend(.05, egg((0, 0, 0), (.060, .066, .104)), egg((0, .002, .082), (.036, .046, .058)), egg((0, -.006, -.088), (.046, .046, .042)))


def coat(p, n):
    top = mix(BROWN, TAN, .5 + .5 * np.sin(p[:, 2] * 70) * np.sin(p[:, 0] * 90 + 1))
    blot = np.clip(np.sin(p[:, 2] * 95 + 2 * np.sin(p[:, 0] * 60)) * np.sin(p[:, 1] * 110 + p[:, 2] * 40) - .35, 0, 1)
    top = mix(top, "#5E3A22", .8 * blot)
    return mix(CREAM, top, .5 + .5 * np.tanh((n[:, 1] + .38) * 4.0))


fish.clay("body", BROWN, BODY, 1700, finish="satin", tint=coat)
face = Face.on(BODY, (0, 0, 0))
smile(fish, "body", BODY, (0, -.020, -.112), np.eye(3), .028, .020, lift=.005, mouth="#4B1622")
for s in (-1, 1):
    way = unit(A([s * .62, .36, -.70]))
    at = sit(BODY, way * .09) - way * .008
    eye(fish, "body", at, way, .0245, iris="#5A3A2A")
    blush(fish, "body", BODY, A([0, 0, 0]), unit(A([s * .80, -.15, -.58])), .0150, .0135, "#E88A62")
    brow = np.c_[s * np.linspace(-.014, .014, 7), .0035 * np.sin(np.linspace(0, pi, 7))]
    b = Face.on(BODY, (0, 0, 0), turned(unit(A([s * .50, .66, -.56]))))
    fish.add("body", "#5E3A22", b.line(brow, np.r_[.0008, .0020, .0026, .0028, .0026, .0020, .0008], .0010, 5), "satin")
# Rust worn like a scarf: a fat ring behind the head, a knot at the side, two ends that stream behind.
z0 = -.028
t = np.linspace(0, 2 * pi, 40)
cross = lambda z, k: (BODY(A([[0, .2, z]])) , None)
ring = np.c_[np.sin(t) * .0645, np.cos(t) * .0725, np.full(40, z0)]
ring = A([sit(BODY, p * 1.0 + A([0, 0, 0])) if False else p for p in ring])
ring_pos, ring_nor, ring_idx = loop(np.vstack([ring, ring[:1]]), .0155, .0170, sides=9, normal=-Z)


def rusty(p, n):
    k = np.clip(.5 + .5 * np.sin(p[:, 0] * 160 + p[:, 1] * 120) * np.sin(p[:, 2] * 200), 0, 1)
    c = mix(RUST, RUST_DARK, .55 * k)
    return mix(c, RUST_LIT, .5 * np.clip(n[:, 1], 0, 1)**2 * (1 - k))


fish.add("body", RUST, (ring_pos, ring_nor, ring_idx), "cloth", rusty)
fish.add("body", RUST, skin(egg((.043, .018, z0 - .002), (.019, .018, .016)), (.015, -.01, z0 - .03), (.07, .05, z0 + .03), .0034, 120), "cloth", rusty)
for k, (end, down, wob) in enumerate(((.120, .046, .014), (.088, .026, -.016))):
    pts = A([(.044, .020, z0 + .004), (.049 + wob * .4, .012 - down * .30, z0 + end * .38), (.052 + wob, .006 - down * .75, z0 + end * .76), (.050 + wob * 1.3, .004 - down, z0 + end)])
    path = smooth_path(pts, 6)
    w = np.interp(np.linspace(0, 1, len(path)), [0, .15, 1], [.0105, .0125, .0150])
    pos, nor, idx = sweep(path, w, w * .22, 6, -X)
    fish.add("scarf", RUST, (pos, nor, idx), "cloth", rusty)
# Whiskers: long orange curls from the corners of the mouth.
for s, nm in ((-1, "whisker_l"), (1, "whisker_r")):
    pts = A([(s * .034, -.020, -.100), (s * .060, -.026, -.114), (s * .090, -.040, -.104), (s * .106, -.066, -.080), (s * .096, -.086, -.056), (s * .074, -.082, -.052), (s * .066, -.064, -.060)])
    path = smooth_path(pts, 6)
    w = np.interp(np.linspace(0, 1, len(path)), [0, .5, 1], [.0050, .0036, .0026])
    fish.add(nm, ORANGE, sweep(path, w, w, 6, Y), "satin", lambda p, n: mix(ORANGE, ORANGE_LIT, np.clip(n[:, 1] * .8, 0, 1)))
fan(fish, "dorsal", (0, .062, .028), (0, .50, .87), (0, .87, -.50), .085, .92, 5, BROWN, "#C28A56", stem=.55, thick=.0095, tall=lambda q: 1 - .25 * q * q)
for s in (-1, 1):
    fan(fish, "tail", (0, 0, .120), (0, s * .30, .95), (0, s * .95, -.30), .090, .46, 3, BROWN, "#C28A56", stem=.35, thick=.0095)
for s, side in ((-1, "fin_l"), (1, "fin_r")):
    fan(fish, side, (s * .050, -.024, -.040), (s * .72, -.30, .55), (s * .10, .85, .42), .060, .80, 4, "#9A6A42", ORANGE_LIT, stem=.40, thick=.008, curl=.10 * s)
fish.done()
