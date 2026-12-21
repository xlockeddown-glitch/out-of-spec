"""Soft sandstone and columnar basalt for the optional farm look. Units are voxels."""
from math import pi

import numpy as np

from cute_mesh_glb import superquadric

LANDFORMS = {
    "dry_gulch_straight": (10, 6, 10),
    "gulch_bend_corner": (10, 6, 10),
    "gulch_culvert_bridge": (10, 6, 10),
    "plateau_rim_straight": (10, 10, 10),
    "plateau_rim_corner": (10, 10, 10),
    "mesa_butte_stack": (12, 14, 12),
    "mesa_arch_span": (14, 12, 10),
    "mesa_dry_stump": (8, 6, 7),
    "rim_inner_corner": (10, 10, 10),
    "rim_overhang_shelf": (10, 10, 10),
    "retaining_wall_endcap": (6, 9, 10),
    "terrace_mid_deck": (10, 7, 10),
    "terrace_upper_bluff": (10, 14, 10),
    "terrace_switchback_block": (12, 12, 12),
    "terrace_ramp_block": (10, 9, 10),
    "basalt_column_cluster": (10, 14, 10),
    "zone_basalt_pillar_stub": (8, 8, 8),
    "env_basalt_rubble_variant": (14, 6, 12),
}

PLUM, RUSSET, CLAY, CORAL, APRICOT, SAND = (
    "#965D69", "#B96A60", "#D57B62", "#E58B69", "#EFA377", "#F6BC8A")


def power(v, exponent):
    return np.sign(v) * np.abs(v)**exponent


def bed(m, limits, bottom, top, color, phase):
    """Sweep a rolled stratum. The two end sections have zero warp and slope."""
    bend = m.name.endswith("corner")
    mirror = m.name == "gulch_bend_corner"
    t = np.linspace(0, 1, 17)[:, None]
    a = np.arange(32) * (pi / 16)
    lo, hi = limits
    side = power(np.cos(a), .59)
    rise = (1 + power(np.sin(a), .59)) / 2
    fade = np.sin(pi*t)**2
    if bend and hi > 4 and lo > 0:
        fade *= .26
    wave = fade * (.76 + .42*np.sin(2*pi*t + phase))
    z = (hi + lo + (hi - lo)*side) / 2
    z = z + wave*(.39*np.sin(phase + 2*rise) - .43*side)
    y = bottom + (top-bottom)*rise
    y = y - wave*(.52 + .26*np.cos(phase + side*3))*rise
    if bottom:
        y -= .28*fade*(1-rise)
    # Walk the rim from -X to +Z. The wash enters at +X instead.
    if bend:
        angle = t*pi/2
        x, z = -5 + (5-z)*np.sin(angle), 5 - (5-z)*np.cos(angle)
        tangent = np.stack([np.cos(angle), t*0, np.sin(angle)], axis=2)
    else:
        x = np.broadcast_to(t*10-5, z.shape)
        tangent = np.array([[[1., 0., 0.]]])
        if m.name == "gulch_culvert_bridge" and bottom:
            # Recess the banks beneath the planks, leaving the joint intact.
            y *= 1 - .235*np.clip((4.98-np.abs(x)) / 1.65, 0, 1)
    grid = np.stack([x, y, z], axis=2)
    along = np.gradient(grid, axis=0)
    along[0], along[-1] = tangent[0], tangent[-1]
    if mirror:
        grid[:, :, 0] *= -1
        along[:, :, 1:] *= -1
    around = np.roll(grid, -1, 1) - np.roll(grid, 1, 1)
    normals = np.cross(along, around)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    rows, cols = grid.shape[:2]
    i = np.arange((rows-1)*cols).reshape(-1, cols)
    j = np.roll(i, -1, 1)
    faces = np.stack([i, j, i+cols, j, j+cols, i+cols], axis=2)
    m.put(color, (grid.reshape(-1, 3), normals.reshape(-1, 3), faces))
    # Close the exposed ends independently to keep their normals off the seam.
    for ring, normal in ((grid[0], -tangent[0]), (grid[-1], tangent[-1])):
        cap = np.vstack([ring, ring.mean(axis=0)])
        n = np.tile(normal, (cols+1, 1))
        if mirror:
            n[:, 0] *= -1
        m.put(color, (cap, n, np.stack([i[0], j[0], i[0]*0+cols], axis=1)))


def wall(m):
    if "gulch" in m.name:
        bed(m, (-5, 5), 0, 2.13, APRICOT, 0)
        for side in (-1, 1):
            for i, (lo, hi, base, crown, tint) in enumerate((
                    (1.55, 5, .66, 3.83, RUSSET),
                    (1.89, 4.84, 2.88, 5.27, CLAY),
                    (2.13, 4.95, 4.32, 6, APRICOT))):
                bed(m, sorted((side*lo, side*hi)), base, crown, tint, 2*i+side)
        if m.name == "gulch_culvert_bridge":
            m.put("#505873", superquadric((0, 4.68, 0), (3.45, .44, 4.88), .38, .32, lat=8, lon=16))
            for x in (-3.17, 3.17):
                m.put("#606781", superquadric((x, 4.94, 0), (.56, .94, 5), .4, .36, lat=10, lon=20))
            for i in range(7):
                m.put(("#DB9560", "#F1B776")[i % 2],
                      superquadric((0, 5.47, (i-3)*1.41), (2.97, .53, .68), .38, .32, lat=8, lon=16))
        elif not m.name.endswith("corner"):
            m.oval(CORAL, (-1.36, 2.29, 1.46), (1.26, 1.09, .76), .78)
            m.oval(CLAY, (.33, 2.12, 1.13), (.74, .56, .64), .82)
    else:
        for i, layer in enumerate((
                ((-5, 5), 0, 2.78, RUSSET),
                ((-4.26, 4.86), 1.36, 5.43, CLAY),
                ((-3.21, 4.64), 4.14, 6.1, APRICOT),
                ((-2.67, 4.65), 5.09, 8.86, CORAL),
                ((-2.39, 4.83), 7.65, 10, APRICOT))):
            bed(m, *layer, i*1.84)


def rock(m, center, radii, base, height, profile, phase, lean=(0, 0), slope=(0, 0), basalt=False):
    """Sloping crowns, soft fracture planes and irregular flowing colour boundaries.

    Each profile row gives elevation, radius and the colour up to the next row.
    """
    a = np.arange(36)*pi/18
    u = a + phase
    facet = np.arccos(.91*np.cos(6*u))/6
    outline = .9/np.cos(facet) * (1 + .055*np.cos(3*u) + .027*np.sin(5*u))
    x, z = np.cos(a)*outline, np.sin(a)*outline
    if not basalt:
        x, z = power(x, .79), power(z, .79)
    grid = []
    for t, r, _ in profile:
        wave = .029*np.sin(2*u + t*4) + .017*np.cos(3*u - t*2)
        warp = (slope[0]*x + slope[1]*z)*t + wave*min(1, 5*t)
        y = base + height*(t + warp*r)
        if m.name == "terrace_ramp_block":
            y *= 1 + .66*r*z
        grid.append(np.stack([center[0] + lean[0]*t + radii[0]*x*r,
                              y,
                              center[1] + lean[1]*t + radii[1]*z*r], axis=1))
    colors = np.repeat([[c] for _, _, c in profile[:-1]], len(a), axis=1)
    m.rings(np.array(grid), colors)


def sandstone(m, center, radii, base, height, phase, lean=(0, 0), slope=(0, 0), flare=0):
    profile = [
        (0, .0001, PLUM), (0, .78, PLUM), (.046, .93, RUSSET), (.14, 1, RUSSET),
        (.27, .97, CLAY), (.36, .91, CLAY), (.44, .9, APRICOT), (.53, .88, CORAL),
        (.59, .845, CORAL), (.74, .81+flare, CORAL), (.8, .83+flare, APRICOT),
        (.875, .85+flare, APRICOT), (.945, .8+flare, APRICOT), (.983, .69+flare, APRICOT),
        (1, .5, APRICOT), (1.006, .0001, None),
    ]
    rock(m, center, radii, base, height, profile, phase, lean, slope)


def mesa(m):
    if m.name == "mesa_butte_stack":
        sandstone(m, (0, 0), (6, 5.8), 0, 5.2, .28, (.27, .1), (.07, -.04))
        sandstone(m, (.26, .12), (4.65, 4.46), 3.5, 10.4, 1.5, (.77, -.47), (.074, .08), .16)
        sandstone(m, (-3.19, 1.3), (2.26, 2.54), 1.1, 7.2, 3.4, (.42, -.07), (-.12, 0))
    elif m.name == "mesa_arch_span":
        sandstone(m, (0, 0), (7, 5), 0, 1.2, 1.6)
        for side in (-1, 1):
            sandstone(m, (4.65*side, 0), (2.77, 4.1), .5, 9.5, 1.6+side,
                      (-.77*side, .28), (-.14*side, .04), .21)
        sandstone(m, (0, .2), (6.55, 4), 7.3, 4.55, .8, (-.31, .14), (.14, -.09), .13)
    elif m.name == "mesa_dry_stump":
        sandstone(m, (0, 0), (4, 3.5), 0, 1.14, 1.33)
        for x, z, r, h, dx in ((0, 0, 1.4, 5.6, -.32), (1, .4, .71, 3.69, 1.2),
                                (-1, -.3, .79, 2.65, -1.26)):
            rock(m, (x, z), (r, r), .37, h, [
                (0, .0001, PLUM), (0, 1.41, PLUM), (.12, 1.35, "#975E49"),
                (.41, .87, "#AF7051"), (.79, .72, "#AF7051"), (.95, .79, "#BC835F"),
                (.995, .69, SAND), (1, .48, "#DCA065"), (1, .33, SAND), (1, .0001, None)
            ], dx, (dx, .24), (.12, .02))
    else:
        w, h, d = LANDFORMS[m.name]
        if m.name == "terrace_ramp_block":
            sandstone(m, (0, 0), (5, 5), 0, h, 1.47, (0, .18), (.01, .04), .08)
            return
        if m.name == "rim_inner_corner":
            sandstone(m, (0, 0), (5, 5), 0, 3.3, .47)
            for i, at in enumerate(((1.14, -1.05), (-1.54, -1.6), (1.45, 1.58))):
                sandstone(m, at, (3.36, 3.25), 1.6, h-1.6-i*.86, i+.39, (.28, -.3), (.09, -.08))
            return
        # The downhill lip faces -Z. The bluff and shelf extend above a lower apron.
        apron, depth, flare = {
            "rim_overhang_shelf": (.26, .96, .36),
            "terrace_mid_deck": (.42, .81, .07),
            "terrace_upper_bluff": (.51, .69, .04),
            "retaining_wall_endcap": (.64, .59, .02),
            "terrace_switchback_block": (.56, .51, .06),
        }[m.name]
        sandstone(m, (0, 0), (w/2, d/2), 0, h*apron, 1.17, (0, .36), (.05, .16))
        sandstone(m, (0, d*(1-depth)/2), (w*.49, d*depth/2), h*(apron-.23),
                  h*(1.23-apron), depth*4, (.12, .24), (-.055, .1), flare)
        if m.name == "terrace_switchback_block":
            sandstone(m, (-2.6, -.55), (2.7, 4.55), 2.9, 5.8, .13, (0, .71), (-.1, .38))


def columns(m):
    # Offset, width, depth, height. Keep a broken skyline at farm camera scale.
    stones = {
        "basalt_column_cluster": [
            (-.45, .43, 2.39, 2.32, 14), (2.45, -1.58, 2.15, 2.08, 10.7),
            (-3.09, -1.78, 1.85, 2.09, 8.21), (.1, -2.87, 1.86, 1.75, 6.4),
            (2.52, 2.02, 2, 2.3, 7.53), (-2.74, 2.67, 1.93, 1.83, 4.66)],
        "zone_basalt_pillar_stub": [
            (-.55, .37, 3.12, 3.09, 8), (1.67, -1.64, 2.02, 2.07, 4.32),
            (2.1, 1.98, 1.52, 1.69, 2.8)],
        "env_basalt_rubble_variant": [
            (-2.23, .81, 4.2, 3.52, 5.78), (2.86, -.35, 3.61, 3.3, 4.83),
            (-.61, -2.96, 3.53, 2.47, 2.86), (2.78, 3.31, 2.54, 2.34, 2.6),
            (-4.86, -2.12, 2, 1.8, 1.84), (5.38, -3.72, 1.45, 1.45, 1.49)],
    }[m.name]
    for i, (x, z, w, d, h) in enumerate(stones):
        body = ("#857FA1", "#938BAC", "#787B9C")[i % 3]
        top = ("#B9B1CF", "#C7B7D3", "#ABAAC9")[i % 3]
        rock(m, (x, z), (w, d), 0, h, [
            (0, .0001, "#575875"), (0, .79, "#575875"), (.055, .96, "#575875"),
            (.17, 1, body), (.38, .96, body), (.75, .91, body), (.84, .89, body),
            (.91, .85, top), (.96, .77, top), (.988, .66, top), (1, .47, top),
            (1.006, .0001, None),
        ], .77*i, (.11*x, -.14*z), (.08*(-1)**i, .054), basalt=True)


def landform(m):
    if "basalt" in m.name:
        columns(m)
    elif "gulch" in m.name or m.name.startswith("plateau_"):
        wall(m)
    else:
        mesa(m)
    m.fit(LANDFORMS[m.name])
    if m.name == "mesa_dry_stump":
        m.offset = (0, 0, -.5)
    return m
