"""Rounded ground props, in the source models' decimetre grids."""
import numpy as np

from cute_mesh_glb import rotation_to, superquadric


def _outline(angle, radius):
    """Keep the irregular shoreline inside the original box on both axes."""
    plan = np.column_stack((np.cos(angle), np.sin(angle))) * radius[:, None]
    return 2 * (plan - plan.min(0)) / np.ptp(plan, axis=0) - 1


def _loft(s, center, plan, rings, bands):
    """Sweep from the underside up and over the lip into the hollow.

    Each ring gives its radius and height, which can vary along the outline.
    Adjacent colour bands share the same tangents for a continuous curve.
    """
    sides = len(plan)
    p = np.empty((len(rings), sides, 3))
    for i, (r, y) in enumerate(rings):
        p[i, :, ::2] = center + np.asarray(r)[..., None] * plan
        p[i, :, 1] = y
    step = np.diff(p, axis=0)
    step /= np.linalg.norm(step, axis=2, keepdims=True)
    around = np.roll(p, -1, axis=1) - np.roll(p, 1, axis=1)
    n = np.empty_like(p)
    n[0], n[-1] = (0, -1, 0), (0, 1, 0)
    n[1:-1] = np.cross(step[:-1] + step[1:], around[1:-1])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    first = 0
    for last, part, color in bands:
        rows = np.arange(first, last + 1)
        a = np.arange((last - first) * sides)
        b = a + 1 - sides * ((a + 1) % sides == 0)
        faces = np.column_stack((a, b, b+sides, a, b+sides, a+sides))
        s.add(part, color, (p[rows].reshape(-1, 3), n[rows].reshape(-1, 3), faces))
        first = last


def _vent(s):
    a = np.arange(48) * (2*np.pi/48)
    plan = np.column_stack((np.cos(a), np.sin(a)))
    # A broad, uneven skirt tapers to a circular mouth directly under the steam.
    radius = 1 + .028*np.sin(2*a)**2 * np.sin(3*a+.2)
    ripple = .28*np.sin(3*a + .6) + .14*np.cos(2*a)
    _loft(s, (8, 8), plan, [
        (0, 0), (6.9*radius, 0), (7.65*radius, .18), (8*radius, .68),
        (7.94*radius, 1.14), (7.52*radius, 1.98), (6.5*radius, 2.79+ripple),
        (5.3*radius, 3.45+ripple), (4.45, 4.04+.7*ripple),
        (3.85, 4.22+.4*ripple), (3.36, 4.13), (3.04, 3.86),
        (2.88, 3.34), (2.63, 3.18), (2.07, 3.22), (0, 3.28),
    ], [(4, "vent", "#534863"), (7, "vent", "#82718C"),
        (11, "vent", "#B298A9"), (12, "vent", "#65475F"),
        (14, "emit_throat", "#F58C46"), (15, "emit_throat", "#FFC857")])

    # Three amber nodules with rounded butter-yellow tips.
    for x, y, z, r, h in ((2.35, 2.3, 6.2, 1.26, 1.33), (10, 2.52, 13.6, 1, 1.13),
                          (12.5, 3.4, 5.7, 1.18, 1.6)):
        p, n, f = superquadric((x, y, z), (r, h, r), .9, .95, lat=10, lon=16)
        tip = p[f, 1].min(1) > y + .25*h
        for mask, color in ((tip, "#FFE1A0"), (~tip, "#F0A363")):
            s.add("emit_crystal", color, (p, n, f[mask]))


def _pond(s):
    a = np.arange(80) * (2*np.pi/80)
    plan = _outline(a, 1 - .082*np.sin(3*a) - .01*np.cos(5*a)) * (21.5, 16)
    # The snow gathers in soft drifts, bulging inward where the cap is high.
    drift = .55*np.sin(3*a+.5) + .45*np.cos(5*a-.7)
    drift = (drift - drift.min()) / np.ptp(drift)
    edge = .855 - .08*drift
    s.roughness.update({"#A6E2EA": .46, "#72C9DB": .46})
    _loft(s, (22.5, 20), plan, [
        (0, 0), (.92, 0), (.977, .25), (1, .93), (.997, 1.72),
        (.979, 2.36+.54*drift), (.951, 2.74+.94*drift),
        (.916-.02*drift, 2.88+1.12*drift), (edge+.03, 2.69+.96*drift),
        (edge, 2.23+.47*drift), (edge-.026, 2.04),
        (.61-.055*drift, 2.04), (0, 2.04),
    ], [(3, "pond", "#92AACA"), (5, "pond", "#CBDFF1"),
        (10, "pond", "#F9FAFF"), (11, "pond", "#A6E2EA"), (12, "pond", "#72C9DB")])
    # Round-ended streaks reflected in the ice, parallel at the game camera.
    c = np.sqrt(.5)
    turn = np.array([[c, 0, c], [0, 1, 0], [-c, 0, c]])
    for x, z, length, width in ((18.4, 17.3, 4.9, .81), (20.8, 18.2, 3.1, .48),
                                (26, 24, 3.4, .67), (29.6, 20.4, .78, .61)):
        s.add("pond", "#DEF9F7", superquadric((x, 2.04, z), (length, .115, width),
                                              1, .63, turn, lat=6, lon=24))


def _hematite(s):
    a = np.arange(40) * (2*np.pi/40)
    plan = _outline(a, 1 + .047*np.sin(3*a+.6) + .02*np.cos(4*a))
    _loft(s, (6, 6), plan, [
        (0, 0), (4.65, 0), (5.62, .14), (6, .36), (5.76, .59),
        (5.1, .71), (3.7, .8), (0, .89),
    ], [(3, s.part, "#776B89"), (7, s.part, "#AB98AB")])
    # A loose handful pressed into the rock. Paint a glint even on the
    # vertex-colour scatter instances that share a single clay material.
    blue, slate, pale = "#587798", "#486382", "#7797B3"
    s.roughness.update({color: .28 for color in (blue, slate, pale)})
    shine = np.array([-.42, .88, .22])
    shine /= np.linalg.norm(shine)
    for x, y, z, r, color in (
        (5.52, 1.5, 5.85, 1.76, blue), (2.63, 1.35, 4.62, 1.43, slate),
        (5.1, 1.32, 2.73, 1.49, pale), (8.14, 1.47, 3.95, 1.68, slate),
        (9.06, 1.28, 7, 1.33, pale), (6.54, 1.42, 9.02, 1.63, blue),
        (3.31, 1.33, 8.22, 1.42, blue),
    ):
        center = np.array([x, y, z])
        radii = np.array([r, min(y, r), r])
        s.add(s.part, color, superquadric(center, radii, lat=10, lon=16))
        s.add(s.part, "#C8E4F4", superquadric(center + .97*radii*shine, r*np.array([.26, .08, .19]),
                                             rot=rotation_to(shine), lat=6, lon=10))


def _snow_pebbles(s):
    a = np.arange(24) * (2*np.pi/24)
    # A tilted snow line leaves a crescent of blue stone on the windy side.
    for x, z, rx, rz, h, phase, stone in (
        (3.5, 3, 2.5, 2, 1.86, .7, "#91A4BD"),
        (8.5, 6.5, 2.5, 2.5, 2, 2.5, "#807D9F"),
        (11, 2.5, 2, 1.5, 1.47, -.4, "#B3CADE"),
        (3, 7.5, 2, 1.5, 1.32, 3.8, "#9999B8"),
    ):
        plan = _outline(a, 1 + .055*np.cos(3*a + phase) + .08*np.sin(2*a - phase)) * (rx, rz)
        snow = h * (.33 + .13*np.cos(a + phase) + .045*np.sin(3*a))
        _loft(s, (x, z), plan, [
            (0, 0), (.71, 0), (.91, .07*h), (.98, .64*snow), (1, snow),
            (.977, .72*snow+.24*h), (.89, .46*snow+.54*h),
            (.72, .2*snow+.79*h), (.45, .95*h), (0, h),
        ], [(4, "stones", stone), (9, "stones", "#F7FBFF")])


def _fissure(s, path):
    # Round the bends and narrow the ends of a dark seam in the crater floor.
    p = np.asarray(path)
    for _ in range(3):
        quarter = .75*p[:-1] + .25*p[1:]
        rest = .25*p[:-1] + .75*p[1:]
        p = np.vstack((p[0], np.stack((quarter, rest), axis=1).reshape(-1, 3), p[-1]))
    tangent = np.gradient(p[:, :2], axis=0)
    side = tangent[:, ::-1] * (-1, 1) / np.linalg.norm(tangent, axis=1, keepdims=True)
    # Bury the edges so the fine tips meet the surface cleanly.
    vertices = np.empty((len(p), 3, 3))
    across = (side*p[:, 2:])[:, None, :] * np.array([[-1], [0], [1]])
    vertices[:, :, ::2] = (15, 16) + p[:, None, :2] + across
    vertices[:, :, 1] = (.98, 1.055, .98)
    vertices[p[:, 2] == 0, :, 1] = 1
    normals = np.zeros_like(vertices)
    normals[:, :, 1] = 1
    i = (3*np.arange(len(p)-1)[:, None] + [0, 1]).ravel()
    faces = np.column_stack((i, i+1, i+3, i+3, i+1, i+4))
    s.add("bowl", "#534258", (vertices.reshape(-1, 3), normals.reshape(-1, 3), faces))


def _crater(s):
    a = np.arange(160) * (2*np.pi/160)
    # The four breaks in the lip line up with the fissures below.
    breaks = sum(np.exp(-135*(1-np.cos(a-t))) for t in (.16, 1.82, 3.29, 4.99))
    plan = _outline(a, 1 - .038*np.cos(5*a) + .021*np.sin(3*a) - .065*breaks)
    rise = (1 + .16*np.sin(7*a+.4) + .09*np.cos(3*a)) * (1 - .96*breaks)
    rise *= 3/rise.max()
    crest = 11.84 + .42*np.sin(4*a)
    _loft(s, (15, 16), plan, [
        (0, 0), (13.9, 0), (14.72, .18), (15, .59), (14.91, .92+.12*rise),
        (14.42, 1+.43*rise), (13.63, 1+.74*rise), (crest+.86, 1+.94*rise),
        (crest, 1+rise), (crest-.95, 1+.93*rise), (10.15, 1+.75*rise),
        (9.53, 1+.44*rise), (8.95, 1+.15*rise), (8.28, 1+.03*rise), (7.4, 1), (0, 1),
    ], [(4, "bowl", "#976E72"), (6, "bowl", "#BA8879"), (10, "bowl", "#DDA784"),
        (12, "bowl", "#B7877B"), (15, "bowl", "#976E72")])
    _fissure(s, [(-11, -1.6, 0), (-6, -1, .56), (-4.1, .55, .72), (-1, -.65, .75),
                 (2.7, 1.5, .84), (5.6, .55, .52), (11, 1.8, 0)])
    _fissure(s, [(3, -11, 0), (.65, -6.1, .51), (1.52, -3.8, .64), (-1, -.55, .81),
                 (-.45, 2.6, .67), (-2.8, 4.3, .55), (-2.2, 7.3, .36), (-3, 11, 0)])
    _fissure(s, [(2.6, 1.35, .53), (4.12, 3, .37), (3.91, 4.3, .28), (5.4, 5.7, 0)])
    _fissure(s, [(-4, .35, .43), (-4.6, -2.3, .34), (-6.5, -4.1, 0)])


SCULPTS = {"steam_vent": _vent, "frozen_pond": _pond,
           "snow_pebbles": _snow_pebbles, "cracked_crater": _crater}
NATURE_SCULPTS = {"env_hematite_blueberries": _hematite}
