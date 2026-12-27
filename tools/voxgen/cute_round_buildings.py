"""Smooth farm landmarks. Use build_cute_structures.py to export."""
from math import pi

import numpy as np

from cute413_shuttle import Hopper, X, Y, Z, unit
from cute_mesh_glb import rotation_to

CREAM, SAGE, CLAY, ORANGE = "#FFE4AC", "#A8BE78", "#CD8065", "#FF8748"
TEAL, CELL, GOLD = "#4DDFCB", "#355E70", "#FFC857"


def relay() -> Hopper:
    """Half-meter grid. The brass receiver sits on the scene's uplink marker."""
    m = Hopper("relay_mast")
    m.roughness = .88
    p = "mast"
    m.deck(p, CELL, (0, .26, 0), (6, .52, 6), .74, .14, 5)
    m.deck(p, SAGE, (0, .61, 0), (5.8, .38, 5.8), .66, .13, 5)

    # Open bays with a continuous taper. Small collars cover the joints.
    corners = [X+Z, Z-X, -X-Z, X-Z]
    for i, corner in enumerate(corners):
        other = corners[(i+1) % 4]
        m.pipe(p, CREAM, [corner*2.12 + .8*Y, corner*.56 + 28*Y], .205, 12)
        for y in (1, 7.7, 14.4, 21.1):
            a = 2.12 - (y-.8)*1.56/27.2
            b = a - 6.7*1.56/27.2
            left, right = corner*a+y*Y, other*a+y*Y
            m.pipe(p, SAGE, [left, right], .135)
            if y == 1:
                left, right = corner*1.89+4.77*Y, other*1.89+4.77*Y
            m.pipe(p, CLAY, [left, other*b+(y+6.7)*Y], .105)
            m.pipe(p, CLAY, [right, corner*b+(y+6.7)*Y], .105)
            m.disc(p, ORANGE, left, Y, .29, .51)
        # Rail around the service deck, leaving a gap at the ladder.
        foot = 1.53*corner+28*Y
        m.pipe(p, CELL, [foot, foot+1.55*Y], .082)
        if i != 0:
            m.pipe(p, GOLD, [foot+1.55*Y, 1.53*other+29.55*Y], .096)
        m.oval(p, GOLD, foot+1.55*Y, (.12,)*3, 1, lat=4, lon=8)
    m.deck(p, CELL, (0, 27.88, 0), (3.6, .4, 3.6), .54, .12)
    m.deck(p, ORANGE, (0, 28.12, 0), (3.64, .18, 3.64), .54, .08)
    for x in (-.49, .49):
        m.pipe(p, CELL, [(x, .76, 2.69), (x, 29.55, 1.89)], .086)
        for y in (7.7, 14.4, 21.1, 27.9):
            m.pipe(p, CELL, [(x, y, 2.71-.028*y), (x, y, 2.17-.057*y)], .074)
    for y in np.linspace(1.36, 28.1, 32):
        m.pipe(p, GOLD, [(-.49, y, 2.71-.028*y), (.49, y, 2.71-.028*y)], .068, 6)

    # Recessed spool and vent slots on the east face.
    m.box(p, SAGE, (0, 2.73, 0), (3.86, 3.88, 3.74), .62, .45, steps=4, roll=3)
    m.deck(p, ORANGE, (0, 4.62, 0), (4.35, .52, 4.29), .72, .22)
    for color, x, radius in ((CREAM, 1.94, 1.17), (CELL, 2.06, .99)):
        m.disc(p, color, (x, 2.99, 0), X, radius, .24, 24)
    for z in (-.8, -.4, 0, .4, .8):
        m.oval(p, CELL, (1.93, 1.49, z), (.045, .31, .095), .48, lat=4, lon=8)
    m.disc("emit_bay_lamp", "#F5A623", (2.19, 3, 0), X, .29, .1)
    for x, r in ((2.22, .75), (2.42, .56), (2.62, .75)):
        m.disc("emit_fiber", "#38E1C6", (x, 3, 0), X, r, .14 if r > .6 else .32)
    m.pipe("emit_fiber", "#38E1C6", [(2, 4.69, 1.71), (.74, 27.8, .74)], .08)

    m.pipe(p, CREAM, [28*Y, 34.38*Y], .31, 16)
    m.disc(p, CELL, 33.88*Y, Y, .65, .52)
    m.disc(p, GOLD, 34.12*Y, Y, .7, .27)
    m.oval("emit_beacon", "#38E1C6", 34.47*Y, (.53,)*3, .79, lat=8, lon=20)
    # A rigid enamel pennant, pointing away from the arm.
    m.box(p, ORANGE, (-1.19, 32.76, 0), (2.1, .95, .15), .25, .055)
    m.disc(p, CREAM, (-1.8, 32.76, .08), Z, .23, .04)

    axis = unit(np.array([1., .65, .08]))
    feed = np.array([4., 31., 4.])
    hub = feed-1.33*axis
    for y in (28.4, 30.6):
        m.pipe(p, CELL, [y*Y, hub], .18)
    m.disc(p, ORANGE, hub, axis, .72, .76)
    # Turn a shallow bowl from its back to its lip, then down to the throat.
    a = np.arange(40)*pi/20
    ring = np.c_[np.cos(a), a*0, -np.sin(a)] @ rotation_to(axis).T
    profile = [(.25, -1.31), (.9, -1.23), (1.75, -1.02), (2.55, -.64),
               (2.65, -.51), (2.63, -.4), (2.51, -.36), (2.36, -.43),
               (1.8, -.72), (1.1, -.92), (.45, -1.02), (0, -1.03)]
    m.skin("dish", [(3, SAGE), (7, CREAM), (10, "#A9E6DC"), (11, CELL)],
           [feed+r*ring+d*axis for r, d in profile])
    for v in ring[::10]:
        m.pipe("dish", CELL, [feed+2.4*v-.49*axis, feed], .047, 6)
    m.disc("receiver", GOLD, feed, axis, .33, .45, 20)
    m.disc("dish", TEAL, feed+.23*axis, axis, .22, .07)
    return m


def sheet(m: Hopper, yaw: float, width: int) -> None:
    """Two orthographic proofs with interpolated normals, including the farm view."""
    from pathlib import Path
    from PIL import Image

    height = 660
    views = []
    for angle, tilt in ((yaw, 35.264), (yaw+82, 14)):
        a, b = np.radians([angle, tilt])
        eye = np.array([np.sin(a)*np.cos(b), np.sin(b), np.cos(a)*np.cos(b)])
        right = unit(np.cross(Y, eye))
        basis = np.stack([right, np.cross(right, eye), eye]).T
        light = unit(basis @ [-.45, -.76, .66])
        parts = [(p @ basis, n, idx, bytes.fromhex(color[1:])) for colors in m.parts.values()
                 for color, chunks in colors.items() for p, n, idx in chunks]
        xy = np.vstack([p[:, :2] for p, *_ in parts])
        size = np.array([width, height])*2
        scale = .92*min(size/np.ptp(xy, axis=0))
        mid = (xy.min(0)+xy.max(0))/2
        canvas = np.full((size[1], size[0], 3), (250, 232, 208), dtype=np.uint8)
        depth = np.full(canvas.shape[:2], -np.inf)
        for points, normals, faces, paint in parts:
            points[:, :2] = (points[:, :2]-mid)*scale+size/2
            for tri in faces:
                vertices = points[tri]
                uv = vertices[:, :2]
                if np.linalg.det(uv[1:]-uv[0]) >= -1e-6:
                    continue
                x, y = uv.min(0).astype(int)
                w, h = uv.max(0).astype(int)+1
                j, i = np.mgrid[y:h, x:w]
                weights = (np.stack([i, j], -1)-uv[0]) @ np.linalg.inv(uv[1:]-uv[0])
                bary = np.dstack([1-weights.sum(2), weights])
                z = bary @ vertices[:, 2]
                draw = (bary.min(2) >= 0) & (z > depth[y:h, x:w])
                depth[y:h, x:w][draw] = z[draw]
                shade = .77 + .31*np.maximum(0, unit(bary[draw] @ normals[tri]) @ light)
                canvas[y:h, x:w][draw] = np.minimum(255, shade[:, None]*list(paint))
        views.append(canvas)
    proof = Image.fromarray(np.hstack(views)).resize((width*2, height), Image.Resampling.LANCZOS)
    proof.save(Path(__file__).parent / "sheets" / (m.name+".png"))


def shed() -> Hopper:
    """The Maybe. Tenth-meter grid, front on -Z. Keep the three smoke origins."""
    import build_maybe as c
    from cute413_shuttle import outline

    m = Hopper("maybe_shed")
    m.roughness = .91
    m.deck("walls", c.WALNUT, (0, 1.5, 1), (57, 3, 45), 11, .7, 6)
    m.deck("walls", c.CREAM, (0, 16, 1), (56, 28, 44), 11, 1.7, 6)
    for y, tint in ((4, c.CEDAR), (28, c.OAK)):
        m.deck("walls", tint, (0, y, 1), (57, 2.9, 45), 11.5, .66, 6)

    # A rolled moss cap pulled down over one ear. The brow lifts above the door.
    rows: list[np.ndarray] = []
    for y, scale in ((27, .86), (27, .97), (28, 1), (29.6, 1), (31, .97),
                     (34, .82), (36.4, .61), (37.6, .38), (38, .12)):
        x, z = outline(66, 53, 18, 8, 6, 3).T*scale
        rise = np.exp(-((x/14)**2))*np.maximum(z, 0)/6 - x/14
        rows.append(np.stack([x, y+rise*scale, 2.5-z], axis=1))
    m.skin("roof", [(2, c.PINE), (4, c.LEAF), (8, c.MOSS)], rows, ends=True)
    # The old sewn patch follows the slope of the roof above the locker.
    patch = np.array([17., 35.77, -9.])
    tilt = rotation_to(unit(np.array([.277, 1., -.122])))
    m.deck("roof", c.BISCUIT, patch, (10, 1.2, 8), 1.55, .35, rot=tilt)
    for side in (-1, 1):
        for z in (-2, 0, 2):
            m.oval("roof", c.GOLD, patch+tilt @ [4*side, .61, z], (.69, .25, .28), lat=4, lon=8)
    for i, (x, z, top, r) in enumerate(((-19, 6, 47, 2.55), (1, 5, 50, 4), (16, 1, 45, 3))):
        for y, radius, h, tint in ((top-6, r, 10, [c.COPPER, c.CREAM, c.STEEL][i]),
                                   (top-7, r+1, 2, c.PATINA), (top-2, r+.85, 2, c.BRASS),
                                   (top-.8, r+.65, 1.6, c.WALNUT), (top-.2, r-.5, .4, c.INK)):
            m.disc("stacks", tint, (x, y, z), Y, radius, h, 16)
    # Different sizes, different tilts. Even the panes can't agree on square.
    for x, y, r, angle in ((-17.5, 14.7, 4.7, -.24), (17.5, 16, 5.6, .34)):
        center = np.array([x, y, -21.3])
        for tint, size, depth in ((c.WALNUT, r, 0), (c.BRASS, r-.6, 1), (c.SEA, r-1.25, 1.5)):
            m.disc("windows", tint, center-depth*Z, Z, size, 2, 24)
        for a in (angle, angle+pi/2):
            reach = (r-1)*(X*np.cos(a)+Y*np.sin(a))
            m.pipe("windows", c.MAPLE, [center-reach-2.55*Z, center+reach-2.55*Z], .4)
        m.box("windows", c.OAK, (x, y-r, -22), (2*r+1, 1.35, 5), .6, .44)
        m.disc("windows", c.MINT, center+X*1.4+Y*2.3-Z*2.51, Z, .58, .2, 10)

    # One sill has a tiny pot with a pair of leaves.
    m.disc("windows", c.COPPER, (20, 11.9, -24), Y, 1.42, 2.2)
    m.disc("windows", c.GOLD, (20, 12.92, -24), Y, 1.6, .52)
    for side in (-1, 1):
        m.oval("windows", c.LEAF if side < 0 else c.LIME, (20+side, 14, -24),
               (.67, 1.83, .72), .9, axis=(side, 1, 0), lon=8)

    # An arched door with a little ship's wheel for a window.
    for tint, w, h, z in ((c.WALNUT, 19, 22, -21.4), (c.TOAST, 17.5, 21, -22.6),
                          (c.CEDAR, 15, 20, -23.25)):
        m.box("door", tint, (0, h/2+1, z), (w, h, 2.1), w*.49, .43, steps=6)
    for tint, r, z in ((c.WALNUT, 4.5, -24), (c.GOLD, 3.87, -24.5), (c.SEA, 3.06, -25)):
        m.disc("door", tint, (0, 14, z), Z, r, 1.4, 24)
    for v in (X, Y):
        m.pipe("door", c.MAPLE, [Y*14-Z*25.8-v*3.3, Y*14-Z*25.8+v*3.3], .35)
    m.oval("door", c.GOLD, (5.35, 8, -24.6), (1.12,)*3, 1)
    for y, w, z, tint in ((.7, 20, -28, c.TOAST), (2, 18, -25, c.BISCUIT)):
        m.deck("sill", tint, (0, y, z), (w, 1.4, 10), 2.7, .45)
    for tint, z, w, h in ((c.WALNUT, -23, 24, 8.5), (c.MILK, -25, 22.6, 7.6)):
        m.box("sign", tint, (0, 26, z), (w, h, 2.6), 2, .55, steps=4)
    for side in (-1, 1):
        m.disc("sign", c.BRASS, (side*10, 26, -26.3), Z, .56, .32, 10)

    # Tool locker under the short side roof, with a brass latch and air vents.
    m.deck("awning", c.PINE, (30, 21, 1), (14, 2.7, 27), 4, .8)
    m.deck("awning", c.LEAF, (30, 22.3, 1), (14, 1.6, 27), 4, .54)
    m.deck("walls", c.OAK, (28, 9.9, 1), (6, 19.8, 20), 2, .8)
    m.deck("walls", c.COPPER, (30, 11, 1), (3, 15, 16), 1.3, .65)
    for y in (12, 14, 16):
        m.box("walls", c.PATINA, (31.55, y, 1), (.65, 1, 10), .31, .24)
    m.disc("walls", c.GOLD, (31.75, 8, 1), X, 1.3, 1.4)
    return m


if __name__ == "__main__":
    sheet(relay(), 45, 380)
    sheet(shed(), 135, 700)
