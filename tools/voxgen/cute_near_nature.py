"""Rounded scatter models. Voxel units, Y up, origin at the footprint centre."""
from math import cos, sin

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, sphere, superquadric
from cute_nature import (
    CREAM, HONEY, ROCK, ROCK_LIGHT, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT,
    SAND, SOIL,
)


def _fit(model, size):
    """Fit the sampled silhouette and its normals to the original GLB bounds."""
    low, high = model.bounds()
    scale = np.array(size) / (high - low)
    origin = (low + high) / 2
    origin[1] = low[1]
    for chunks in model.parts["prop"].values():
        for points, normals, _ in chunks:
            points -= origin
            points *= scale
            normals /= scale
            normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    return model


def _paint(model, color, points, normals, faces):
    """Keep only the vertices used by this material, with independent storage for _fit."""
    used, order = np.unique(faces.ravel(), return_inverse=True)
    model.add("prop", color, (points.reshape(-1, 3)[used], normals.reshape(-1, 3)[used],
                              order.reshape(-1, 3)))


def _oval(model, color, center, radii, profile=1, section=1, lat=10, lon=20,
          yaw=0, axis=(0, 1, 0), ground=False, cap=None):
    """A tilted superellipsoid, optionally changing colour at a latitude ring."""
    turn = np.array([[cos(yaw), 0, -sin(yaw)], [0, 1, 0], [sin(yaw), 0, cos(yaw)]])
    rot = rotation_to(axis) @ turn
    p, n, faces = superquadric(center, radii, profile, section, rot, lat, lon)
    # Weld the longitude seam and the poles before exporting the curved surface.
    rings = np.arange(len(p)).reshape(lat+1, lon+1)
    rings[:, -1] = rings[:, 0]
    rings[0] = rings[0, 0]
    rings[-1] = rings[-1, 0]
    faces = rings.ravel()[faces]
    if ground:
        p[:, 1] -= p[:, 1].min()

    # Share one latitude of vertices and normals across a colour boundary.
    cut = (cap[0] if cap else lat) * 2 * lon

    _paint(model, color, p, n, faces[:cut])
    if cap:
        _paint(model, cap[1], p, n, faces[cut:])


def _flower(m, center, axis, radius):
    """A tiny pale scallop and a honey button, tilted to sit on the cushion."""
    rot = rotation_to(axis)
    p, n, faces = superquadric((0, 0, 0), (radius, .18, radius), lat=4, lon=20)
    angle = np.arctan2(p[:, 2], p[:, 0])
    p[:, (0, 2)] *= (.88 + .12*np.cos(5*angle))[:, None]
    m.add("prop", SAGE_LIGHT, (p @ rot.T + center, n @ rot.T, faces))
    m.add("prop", HONEY, sphere(center + .14*rot[:, 1], radius*.33, lat=4, lon=8))


def env_greenhouse_moss_patch():
    m = MeshModel("env_greenhouse_moss_patch")
    _oval(m, ROCK_SHADOW, (.57, 1.03, .42), (6.42, 1.03, 5.35), .7, .77, 10, 28,
          yaw=.44, cap=(4, ROCK))
    # One high cushion, low lobes spilling out over the lip.
    _oval(m, SAGE_DARK, (3.6, 1.91, -1.38), (3.14, 1.91, 3.46), .87, lat=8)
    _oval(m, SAGE, (-3.58, 2.31, -.75), (3.6, 2.19, 4.21), .9)
    _oval(m, SAGE, (-.07, 3.26, -1.62), (4.36, 2.74, 4.45), .95, lat=12, lon=24,
          axis=(-.13, 1, -.07), cap=(10, SAGE_LIGHT))
    _oval(m, SAGE_DARK, (-2.13, 1.86, 2.97), (3.39, 1.84, 2.59), .87, lat=8)
    _oval(m, SAGE, (2.18, 2.17, 2.14), (3.52, 2.16, 3.48), .95)
    _flower(m, (-1.95, 3.68, 3.16), (.04, 1, .07), .89)
    _flower(m, (2.1, 5.35, .95), (.44, 1, .54), .94)
    _flower(m, (-4.9, 4.37, -.63), (-.2, 1, 0), .75)
    _flower(m, (4.95, 3.54, -2.67), (.29, 1, -.23), .79)
    for center, radius, axis in (
        ((3.48, 4.11, 2.96), .64, (.24, 1, .15)),
        ((2.51, 3.96, 4.07), .35, (.07, 1, .4)),
        ((-3.33, 3.58, 3.35), .33, (-.16, 1, .09)),
    ):
        _oval(m, SAGE_LIGHT, center, (radius, .19, radius), lat=6, lon=12, axis=axis)
    return _fit(m, (14, 6, 12))


def _grid(m, color, points, normals):
    """Join neighbouring samples of an open rectangular grid."""
    rows, cols = points.shape[:2]
    # Each of the two tip rows converges to a single vertex.
    index = np.arange(rows*cols).reshape(rows, cols)
    index[0] = index[0, 0]
    index[-1] = index[-1, 0]
    a, b = index[:-1, :-1].ravel(), index[:-1, 1:].ravel()
    c, d = index[1:, 1:].ravel(), index[1:, :-1].ravel()
    faces = np.vstack((np.stack((a, b, c), 1), np.stack((a, c, d), 1)))
    _paint(m, color, points, normals, faces)


def _swell(m, x, z, length, width, height, bend, tilt, steps):
    """Bow a tapered ridge in plan, with a short steep lee and a long windward face."""
    u, v = np.meshgrid(np.linspace(-np.pi/2, np.pi/2, steps+1),
                       np.linspace(0, np.pi, 19), indexing="ij")
    t, taper = np.sin(u), np.cos(u)
    points = np.stack((
        x + length*t,
        height * taper**1.42 * (1 - .41*t) * np.sin(v)**2.35,
        z + bend*t*t + tilt*t + width*taper*(np.cos(v) + (.23 - .15*t)*np.sin(v)**2),
    ), axis=-1)
    points[:, (0, -1), 1] = 0
    points[[0, -1]] = points[[0, -1], :1]
    along, across = np.gradient(points, axis=(0, 1))
    normals = np.cross(along, across)
    normals[0] = (-1, .4, 0)
    normals[-1] = (1, .75, 0)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)

    # Cut the colour boundary along the crest, sharing normals on both sides.
    for start, end, color in ((0, 6, SAND), (6, 13, CREAM), (13, 18, SAND)):
        _grid(m, color, points[:, start:end+1], normals[:, start:end+1])
    base = points[:, (0, -1)]
    _grid(m, SAND, base, np.broadcast_to([0., -1., 0.], base.shape))


def env_dust_drift():
    m = MeshModel("env_dust_drift")
    _swell(m, 0, -1.51, 8, 3.91, 4, 4.88, .33, 34)
    _swell(m, 1.66, 2.1, 4.65, 2.51, 2.15, 1.18, .68, 20)
    _oval(m, SOIL, (-4.72, .73, 3.28), (1.24, .73, 1.04), .81, .87, 8, 16, -.45)
    _oval(m, SOIL, (-3.57, .45, 4.65), (.75, .45, .67), .86, .95, 6, 12)
    _oval(m, SOIL, (3.34, .51, 5.23), (1.05, .51, .77), .83, .87, 6, 12, .32)
    return _fit(m, (16, 4, 10))


def _swirl(name: str, curls: int, turn: float, phase: float) -> MeshModel:
    """Turn a broad, shallow patch of dust as it spreads out from the centre."""
    model = MeshModel(name)
    steps = 48
    r, angle = np.meshgrid(np.linspace(0, 1, 16), np.arange(steps) * 2*np.pi/steps,
                           indexing="ij")
    wind = angle + turn*r + phase
    ripple = np.cos(curls*angle)
    radius = r * (1 + .095*r*ripple + .055*np.sin(3*wind + phase))
    height = (1-r*r)**1.35 * (1 + .14*r*ripple)
    points = np.stack((12*radius*np.cos(wind), height, 6*radius*np.sin(wind)), axis=-1)
    along = np.gradient(points, axis=0)
    around = np.roll(points, -1, axis=1) - np.roll(points, 1, axis=1)
    normals = np.cross(around, along)
    normals[0] = (0, 1, 0)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)

    # Share the centre and the seam. The pale sweeps fade into the rim.
    index = np.arange(r.size).reshape(r.shape)
    index[0] = 0
    a, b = index[:-1], index[1:]
    c, d = np.roll(b, -1, axis=1), np.roll(a, -1, axis=1)
    faces = np.stack((a, b, c, a, c, d), axis=-1)
    shade = np.cos(curls * (angle[:-1] + np.pi/steps)) * np.sin(np.pi*r[:-1])
    for color, mask in (("#E3B489", shade < -.28), ("#EABC90", abs(shade) <= .28),
                        ("#F0C597", shade > .28)):
        _paint(model, color, points, normals, faces[mask])
    # Close the underside at soil level.
    base = np.vstack(([0, 0, 0], points[-1]))
    edge = np.arange(1, steps+1)
    model.add("prop", "#E3B489", (base, np.tile([0, -1, 0], (steps+1, 1)),
                                 np.stack((edge*0, edge, np.roll(edge, -1)), axis=1)))
    return _fit(model, (24, 1, 12))


def env_dust_devil_track() -> MeshModel:
    return _swirl("env_dust_devil_track", 3, 1.75, .2)


def env_dust_devil_track_b() -> MeshModel:
    return _swirl("env_dust_devil_track_b", 4, -1.4, .85)


def env_dust_devil_track_c() -> MeshModel:
    return _swirl("env_dust_devil_track_c", 3, -2.05, 1.5)


def zone_valles_layered_slab():
    m = MeshModel("zone_valles_layered_slab")
    # Stagger the outcrops and tilt the bedding slightly under the marker.
    _oval(m, ROCK_SHADOW, (.32, .86, -.15), (3.8, .86, 2.89), .64, .72, 12, 28,
          yaw=-.13)
    _oval(m, ROCK, (-.25, 2, .19), (3.84, .93, 2.63), .62, .68, 12, 28,
          yaw=.12, axis=(.06, 1, -.03))
    _oval(m, ROCK_LIGHT, (-.54, 3.25, -.12), (3.32, .83, 2.35), .67, .74, 12, 28,
          yaw=-.18, axis=(.09, 1, .04))
    _oval(m, CREAM, (-1.51, 4.88, .37), (.73, 1.36, .65), .52, .75, 12, 20,
          yaw=.21, axis=(-.32, 1, .12))
    return _fit(m, (8, 6, 6))


def env_crater_rim_small():
    m = MeshModel("env_crater_rim_small")
    # Stagger the shoulders to make the ridge sweep back at its high point.
    for color, x, z, radii, profile, yaw, lean in (
        (ROCK, -8, 2.92, (2.33, 1.21, 2.02), .82, -.5, -.14),
        (ROCK, -6.12, .35, (2.35, 1.92, 2.45), .67, -.86, .22),
        (ROCK_LIGHT, -3.44, -2.09, (3.06, 2.31, 2.7), .82, -.45, -.26),
        (ROCK, .85, -2.25, (3.41, 3.03, 2.82), .72, .12, .24),
        (ROCK_LIGHT, 4.87, -.47, (2.66, 2.08, 2.55), .71, .66, -.33),
        (ROCK, 7.46, 2.64, (2.99, 1.48, 2.16), .84, .82, -.21),
        (ROCK, -2.94, 1.54, (2.29, 1.44, 2.21), .76, -.15, .21),
        (ROCK_LIGHT, .05, 1.24, (2.01, 1.16, 1.89), .81, .25, -.19),
    ):
        _oval(m, ROCK_SHADOW, (x, 0, z), radii, profile, .81, 10, 20, yaw,
              (lean, 1, .1), ground=True, cap=(4, color))
    _oval(m, SAGE, (-6.16, 3.55, .6), (2.3, 1.15, 2.21), .84, .96, 8, 20,
          axis=(.24, 1, -.16))
    _oval(m, SAGE, (1.42, 5.68, -1.87), (3.01, 1.26, 2.56), .82, .95, 8, 22,
          axis=(.27, 1, .2))
    return _fit(m, (20, 6, 10))


NEAR_NATURE = {build.__name__: build for build in (
    env_greenhouse_moss_patch, env_dust_drift, env_crater_rim_small,
    zone_valles_layered_slab, env_dust_devil_track, env_dust_devil_track_b, env_dust_devil_track_c,
)}
