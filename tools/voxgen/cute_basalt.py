"""Basalt Ridge sculpts for cute_structures.Shell, in the original 10 cm grids."""
import numpy as np

from cute_mesh_glb import Y_TO_X, superquadric

FOOT, INK, PLUM, SLATE = "#433C58", "#514965", "#685875", "#605B79"
RIM, CAP = "#89748B", "#A08A9E"
MAGMA, HONEY = "#FF713B", "#FFCB69"


def _column(s, x, z, r, top, stone, *, base=0, hot=False, spill=False, stretch=1):
    """Loft a soft six-lobed section. Roll the shoulder into the crown and
    share normals across the colour changes, including the pool of lava."""
    sides = 64 if spill else 24
    a = np.arange(sides) * (2*np.pi / sides)
    phase = x + .7*z
    radius = 1 + .035*np.cos(6*a + phase) + .055*np.sin(3*a - phase)
    plan = radius[:, None] * np.column_stack((np.cos(a), np.sin(a)))
    # Keep the widest ring on the exact footprint, independent of its rotation.
    plan = 2*(plan - plan.min(0)) / np.ptp(plan, axis=0) - 1
    tilt = .15*r*np.cos(a + phase)
    # Height, radius and slope of each ring, from the sole to the centre of the cap.
    rings = [
        (base, 0, 0), (base, .80, 0), (base + .07*r, .94, 0),
        (base + .22*r, 1, 0), (base + .52*r, 1, 0),
        (top - .88*r, .92, 1), (top - .53*r, .90, 1),
        (top - .32*r, .84, 1), (top - .17*r, .71, .85),
        (top - .11*r, .57, .6), (top - .05*r, .34, .25), (top, 0, 0),
    ]
    if base:
        # Sample the underside more evenly where it curves above the arch.
        rings[1:5] = [(base, .35, 0), (base + .02*r, .66, 0),
                      (base + .13*r, .90, 0), (base + .49*r, 1, 0)]
    points = np.empty((len(rings), sides, 3))
    for i, (y, width, slope) in enumerate(rings):
        points[i, :, 0::2] = (x, z) + r*width*plan*(stretch, 1)
        points[i, :, 1] = y + slope*tilt
    if base:
        # The hanging stones follow the curve of the opening along the XZ diagonal.
        distance = (points[:5, :, 0] - points[:5, :, 2]) / np.sqrt(2)
        points[:5, :, 1] -= 6*(1 - np.exp(-.045*distance**2))
    if spill:
        # Let the pool overflow on both faces of the keystone. Carry the rim
        # down with it so the molten streaks are part of the surface.
        flow = np.cos(a - np.pi/4)**32
        points[5:10, :, 1] -= np.array([6, 6.5, 6.5, 6.4, 2])[:, None]*flow
        points[7:10, :, 0::2] += np.array([.06, .18, .27])[:, None, None]*r*flow[:, None]*plan

    # Average unit tangents so the long shaft doesn't flatten the short bevels.
    step = np.diff(points, axis=0)
    step /= np.linalg.norm(step, axis=2, keepdims=True)
    across = np.roll(points, -1, axis=1) - np.roll(points, 1, axis=1)
    normals = np.empty_like(points)
    normals[1:-1] = np.cross(step[:-1] + step[1:], across[1:-1])
    normals[0], normals[-1] = (0, -1, 0), (0, 1, 0)
    if base:
        slope = -.27*(x-z)*np.exp(-.045*(x-z)**2/2)
        normals[0] = (slope, -1, -slope)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)

    def band(first, last, color, part=s.part):
        rows = slice(first, last + 1)
        u = np.arange((last - first)*sides)
        v = u + 1 - sides*((u + 1) % sides == 0)
        faces = np.column_stack((u, v, v+sides, u, v+sides, u+sides))
        s.add(part, color, (points[rows].reshape(-1, 3), normals[rows].reshape(-1, 3), faces))

    band(0, 3, FOOT)
    band(3, 7, stone)
    band(7, 8, RIM)
    if hot:
        band(8, 10, MAGMA, "emit_lava")
        band(10, 11, HONEY, "emit_lava")
    else:
        band(8, 11, CAP)


def _organ(s):
    s.part = "pipes"
    _column(s, 8.2, 5.6, 4.6, 51, INK, hot=True)
    _column(s, 13.35, 8.1, 3.65, 37, SLATE, hot=True)
    _column(s, 4, 9, 4, 29, PLUM, hot=True)
    _column(s, 9.6, 11.4, 3.6, 19, SLATE)
    _column(s, 3.2, 3.9, 2.9, 14, PLUM)
    _column(s, 14.4, 4, 2.6, 10, INK, hot=True)


def _arch(s):
    s.part = "arch"
    # Stagger the shoulders on either side of the diagonal opening.
    _column(s, 9, 23, 5.2, 41, INK)
    _column(s, 23, 9, 5.2, 45, SLATE)
    _column(s, 6, 26, 3, 26, PLUM)
    _column(s, 26, 6, 3, 32, PLUM)
    _column(s, 12.2, 25.6, 3.4, 17, SLATE)
    _column(s, 25.6, 12.2, 3.4, 23, INK)
    _column(s, 6.4, 19.8, 3.4, 30, SLATE)
    _column(s, 19.8, 6.4, 3.4, 14, PLUM)
    _column(s, 12, 20, 4.5, 45, SLATE, base=33)
    _column(s, 20, 12, 4.5, 50, PLUM, base=33)
    _column(s, 16, 16, 5.2, 47.5, INK, base=33, hot=True, spill=True)


def _fault(s):
    s.part = "crust"
    s.body(FOOT, (10, .72, 8), (10, .72, 8), .64, 1)
    # Bend both layers of the molten seam together, carrying their normals
    # through the same shear. The wider orange edge peeks out on both banks.
    for color, length, width, y in ((MAGMA, 9.7, 2.6, 1.48), (HONEY, 9.25, 1, 1.73)):
        p, n, f = superquadric((10, y, 8), (1.32, length, width), .91, .9,
                               Y_TO_X, lat=44, lon=16)
        angle = (p[:, 0] - 10)*.43
        p[:, 2] += 1.2*np.sin(angle)
        n[:, 0] -= n[:, 2]*1.2*.43*np.cos(angle)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        s.add("emit_lava", color, (p, n, f))

    s.part = "logs"
    _column(s, 12.3, 3.1, 3.1, 7, INK, stretch=1.68)
    _column(s, 5.5, 11.7, 3, 5.4, PLUM, stretch=1.34)
    _column(s, 12, 13.2, 2.65, 4.3, SLATE, stretch=1.56)
    _column(s, 5.4, 3.8, 2.15, 3.7, SLATE, stretch=1.46)
    _column(s, 16.9, 12.6, 1.9, 3.4, PLUM, stretch=1.1)


SCULPTS = {"basalt_organ": _organ, "basalt_arch": _arch, "basalt_fault": _fault}
