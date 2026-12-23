"""The Commodore: a pearl of a fish as big as a melon, and very serious. Every fin is a part of its own, so
scripts/npc/pucker_commodore.gd can move them. He stands on y = 0, looking along -Z."""
from cast_sculpt import *

PEARL, LILAC, ROSE, SKY = "#E4D8E0", "#B9A3D2", "#EDA5B6", "#B4CEDF"
CORAL, CORAL_LIT, CORAL_DARK, CHEEK, INK = "#EC6F6E", "#F79A90", "#BE454F", "#F4767C", "#15121C"
MID, RAD = A([0, .150, 0]), A([.156, .148, .160])
fish = Person("commodore", {"body": (0, .150, 0), "dorsal": (0, .285, .030), "tail": (0, .150, .150), "fin_l": (-.140, .105, -.010), "fin_r": (.140, .105, -.010),
                            "body__Bubble": (0, .135, -.200)}, shade=(.62, .46, .52))
BODY = blend(.05, egg(MID, RAD), egg(MID + [0, -.004, .105], (.075, .080, .075)))


def mix(a, b, k):
    a, b = (A(hex_rgb(c)) / 255 if isinstance(c, str) else c for c in (a, b))
    return a + (b - a) * np.clip(k, 0, 1)[:, None]


def pearl(p, n):
    """Lilac below, rose along the sides and a cool light on top, in slow bands like the inside of a shell."""
    c = mix(PEARL, LILAC, .15 + .75 * np.clip(-n[:, 1] + .1, 0, 1))
    c = mix(c, ROSE, .55 * np.exp(-((n[:, 1] + .05 + .25 * np.sin(n[:, 2] * 4)) / .30)**2))
    c = mix(c, SKY, .50 * np.exp(-((n[:, 1] - .62 + .15 * np.sin(n[:, 0] * 5 + 1)) / .16)**2))
    return mix(c, "#FFFFFF", .35 * np.clip(n[:, 1], 0, 1)**4)


def spot(x, y, solid=BODY):
    """A place on his front, and a turn whose +Z looks into him."""
    return Face.on(solid, (0, .150, 0)).frame(x, y)


def body():
    fish.add("body", PEARL, skin(BODY, (-.18, -.02, -.19), (.18, .32, .21), .0085, 2600), "gloss", pearl)
    face = Face.on(BODY, (0, .150, 0))
    for s in (-1, 1):
        way = unit(A([s * .60, .24, -.76]))
        at = MID + way * RAD * .93
        eye = egg(at, (.0400, .0430, .0400))
        fish.add("body", INK, skin(eye, at - .055, at + .055, .0070, 420), "gloss")
        front = Face.on(eye, at, turned(way), .1)
        fish.add("body", "#FFFFFF", front.inlay(oval((-.0110, .0035), .0100, .0118, 12, .3), .0008, .3, (0, .6), sink=.001), "glow")
        fish.add("body", "#FFFFFF", front.inlay(oval((.0140, -.0150), .0045, .0050, 8), .0008, .3, (0,), sink=.001), "glow")
        fish.add("body", "#4A4B78", front.inlay(oval((.004, -.024), .0190, .0060, 12, .1), .0004, .4, (0, .6), sink=.001), "gloss")
        # The lid that makes him an officer: level, and a third of the way down.
        lid = keep(.003, egg(at + way * .0015, (.0450, .0470, .0450)), lambda p, at=at, s=s: (at[1] + .0185 + (p[:, 0] - at[0]) * s * .16) - p[:, 1])
        fish.add("body", PEARL, skin(lid, at - .06, at + .06, .0052, 460), "gloss", lambda p, n: mix(mix(PEARL, LILAC, .55 - .5 * n[:, 1]), ROSE, np.full(len(p), .45)))
        c = Face.on(BODY, (0, .150, 0), turned(unit(A([s * .72, -.10, -.70]))))
        fish.add("body", CHEEK, c.inlay(oval((0, -.042), .0290, .0270, 18), .0016, .16, (0, .6), sink=.002), "satin")
    # Lips: pursed, round, about to say something.
    at, rot = face.frame(0, -.012)
    a = np.linspace(0, 2 * pi, 27)
    lip = np.c_[.0245 * np.cos(a), .0265 * np.sin(a), np.full(27, -.010)]
    fat = .0150 * (1 + .10 * np.cos(a * 2 + pi))
    pos, nor, idx = loop(lip @ rot.T + at, fat, fat * 1.15, sides=10, normal=-rot @ Z)
    fish.add("body", CORAL, (pos, nor, idx), "gloss", lambda p, n: 1 + .14 * np.clip(n[:, 1], -.6, 1))
    fish.add("body", CORAL_DARK, skin(blend(.02, egg(at, (.034, .036, .014), rot)), at - .05, at + .05, .0080, 120), "satin")
    fish.add("body", "#4B1622", sheet([np.c_[.0165 * np.cos(a[:-1]) * k, .0185 * np.sin(a[:-1]) * k, np.full(26, z)] @ rot.T + at for k, z in ((1, -.0150), (.5, -.0144), (0, -.0143))], True, None, -rot @ Z, at + rot @ Z), "satin")
    # Three gill lines a side, and a waterline of small scales.
    for s in (-1, 1):
        side = Face.on(BODY, MID, turned(unit(A([s, 0, .10]))))
        for i in range(2):
            v = np.linspace(-.036, .040, 7)
            u = .006 + i * .017 + .012 * (1 - (v / .040)**2)
            fish.add("body", "#D79DB4", side.line(np.c_[u * side_sign(side), v], A([.0006, .0020, .0026, .0028, .0026, .0020, .0006]), .0004, 5), "gloss")


    # Scales, only just there, over the back half.
    a = np.linspace(-1.1, 1.1, 6)
    for s in (-1, 1):
        side = Face.on(BODY, MID, turned(unit(A([s, .22, .62]))))
        k = side_sign(side)
        for i in range(4):
            for j in range(4 - i % 2):
                u, v = -.052 + i * .034, (j - (1.5 if i % 2 == 0 else 1)) * .040
                fish.add("body", "#D9B4CB", side.line(np.c_[k * (u + .016 * np.cos(a)), v + .018 * np.sin(a)], .0018 * np.cos(a * 1.25) + .0003, .0002, 4), "gloss")


def side_sign(face):
    """+1 when the face's +u runs toward the tail."""
    p, _ = face.at(A([0, .02]), A([0, 0]))
    return (1 if p[1, 2] > p[0, 2] else -1)


def turned(way):
    z = -unit(way)
    x = unit(np.cross(Y, z))
    return np.column_stack([x, np.cross(z, x), z])


def fan(part, root, long_way, wide_way, reach, spread, ribs, stem=.35, thick=.0105, curl=.0, tall=lambda q: 1.0, turn_by=0.0):
    """A scalloped fin: ribs fanning out of `root` along `long_way`, opening toward `wide_way`, one lobe a rib."""
    d, w = unit(A(long_way, float)), A(wide_way, float)
    w = unit(w - d * (w @ d))
    n = np.cross(d, w)
    per = 6
    cols = ribs * per + 1
    q = np.linspace(-1, 1, cols)
    f = np.arange(cols) % per / per
    lobe = np.sin(pi * f)**.65
    lobe[-1] = 0
    ang = q * spread + turn_by
    far = reach * np.vectorize(tall)(q) * (1 + .13 * (lobe - .5))
    rows, shade = [], []
    for t in (0, .14, .32, .55, .78, .92, 1.0):
        r = far * (stem * .12 + t * (1 - stem * .12))
        open_ = np.interp(t, [0, .3, 1], [stem, .80, 1])
        a = ang * open_
        base = A(root) + np.outer(r * np.cos(a), d) + np.outer(r * np.sin(a), w) + np.outer(curl * t**2 * reach * np.cos(q * 1.4), n)
        fat = thick * np.interp(t, [0, .14, .78, .92, 1], [1.1, 1.0, .68, .52, .0]) * (.42 + .72 * lobe)
        rows.append(np.concatenate([base + np.outer(fat, n), (base - np.outer(fat, n))[::-1]]))
        c = (.74 + .34 * lobe) * np.interp(t, [0, .5, 1], [.92, 1, 1.12])
        shade.append(np.concatenate([c, c[::-1]]))
    g = np.stack(rows)
    pos, nor, idx = sheet(g, True)
    mid = np.concatenate([np.concatenate([(r_[:cols] + r_[cols:][::-1]) / 2, ((r_[:cols] + r_[cols:][::-1]) / 2)[::-1]]) for r_ in rows])
    if ((pos - mid) * nor).sum() < 0:
        nor = -nor
    edge = np.concatenate([np.full(2 * cols, max(0, (t - .72) / .28)) for t in (0, .14, .32, .55, .78, .92, 1.0)])
    fish.add(part, CORAL, (pos, nor, idx), "satin", lambda p, m: mix(CORAL, CORAL_LIT, .85 * edge) * np.concatenate(shade)[:, None])


def fins():
    fan("dorsal", (0, .268, .012), (0, .80, .52), (0, .52, -.80), .150, .92, 7, stem=.62, thick=.0125, tall=lambda q: 1.0 - .22 * q * q + .10 * -q)
    for s in (-1, 1):  # the tail's two halves
        fan("tail", (0, .150 + s * .004, .148), (0, s * .52, .86), (0, s * .86, -.52), .165, .50, 4, stem=.35, thick=.0125, tall=lambda q: 1.0 + .06 * q)
    for s, side in ((-1, "fin_l"), (1, "fin_r")):
        fan(side, (s * .134, .108, -.012), (s * .72, -.30, .55), (s * .10, .85, .42), .105, .80, 5, stem=.40, thick=.0105, curl=.10 * s)


def bubble():
    at = A([0, .135, -.215])
    fish.add("body__Bubble", "#EAF6FA", turn([(.030 * cos(e), .030 * sin(e)) for e in np.linspace(-pi / 2, pi / 2, 11)], 18, np.eye(3), at), "glass")
    front = Face.on(egg(at, (.030, .030, .030)), at, np.eye(3), .08)
    fish.add("body__Bubble", "#FFFFFF", front.inlay(oval((-.011, .013), .0055, .0075, 9, .6), .0006, .4, (0,), sink=.0008), "glow")
    fish.add("body__Bubble", "#FFFFFF", front.inlay(oval((.012, -.013), .0028, .0040, 7, .6), .0006, .4, (0,), sink=.0008), "glow")


body()
fins()
bubble()
fish.write()
(OUT / "cast_commodore.glb").replace(OUT / "pucker_commodore.glb")  # he is not one of the cast's joints
