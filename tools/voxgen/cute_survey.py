"""Landing Field markers and survey equipment in their original sheet grids."""
import numpy as np

import build_models as bm
import build_new_sheets as sheets
from cute_landing import CREAM, CORAL, GOLD, MINT, TEAL, Z_AXIS
from cute_mesh_glb import Y_TO_X, rotation_to, superquadric, tube

# These scatter sheets live outside bm.MODELS. Keep their named light parts.
SHEET_SCALES = {"env_storm_marker_beacon": 4 / 16, "env_survey_stake_flag": 1 / 16,
                "env_old_lander_debris": 1 / 16}


def source_model(name):
    colors, parts = sheets.palette(name)
    return bm.prop_sheet(name, colors, parts=parts)


def _disc(s, color, center, radius, half_length, axis=None, profile=.48):
    s.add(s.part, color, superquadric(center, (radius, half_length, radius),
                                      profile, 1, axis, lat=8, lon=20))


def _beacon(s):
    # A flared boot and matching brim frame the light-coloured barrel.
    s.drum(TEAL, 3, 3, 0, 1.68, 3, .55)
    s.drum(CORAL, 3, 3, .95, 3.64, 2.76, .85)
    s.drum(CREAM, 3, 3, 2.45, 11.5, 1.92, .39)
    s.drum(GOLD, 3, 3, 3.22, 4.04, 2.17, .57)
    s.drum(TEAL, 3, 3, 9.64, 11.37, 2.17, .55)
    s.drum(CORAL, 3, 3, 10.43, 12.4, 2.93, .72)
    s.drum(CREAM, 3, 3, 11.74, 12.77, 2.71, .55)
    s.light("emit_beacon", (3, 13.4, 3), (2.28, 2.6, 2.28), .83, 1)
    for side in (-1, 1):
        normal = np.array([side*.25, .65, side*.72])
        _disc(s, "#FFF5D6", (3, 13.4, 3) + 2.55*normal, .46, .14,
              rotation_to(normal), .95)
    # Paired brass studs on each side of the post.
    for side in (-1, 1):
        z = 3 + side*1.84
        s.body(TEAL, (3, 6.83, z), (.83, 1.51, .22), .8, 1)
        for y in (6.28, 7.38):
            _disc(s, GOLD, (3, y, z+side*.2), .38, .16, Z_AXIS, .88)


def _pennant(s):
    # Bend a padded, tapered pennant around the mast. The cream stripe follows
    # the same folds on both faces and wraps over the rolled edges.
    sides = 20
    t, a = np.meshgrid(np.linspace(0, 1, 25), np.linspace(0, 2*np.pi, sides, endpoint=False),
                       indexing="ij")
    roll = np.sqrt(np.clip(1 - (2*t-1)**10, 0, 1))
    wave = np.sin(2*np.pi*t)
    fold = (3.7 - 3.3*t)*wave*np.sin(np.pi*t)
    grid = np.stack((4.68*(1-t),
                     12.44 + .44*wave + (2.78-1.73*t)*roll*np.cos(a),
                     4.3 - fold + .44*roll*np.sin(a)), axis=-1)
    along = np.gradient(grid, axis=0)
    across = np.roll(grid, -1, axis=1) - np.roll(grid, 1, axis=1)
    normals = np.cross(along, across)
    normals[0], normals[-1] = (1, 0, 0), (-1, 0, 0)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    for start, end, color in ((0, 13, CORAL), (13, 16, CREAM), (16, 24, CORAL)):
        i = np.arange((end-start)*sides)
        j = i + 1 - sides*((i+1) % sides == 0)
        faces = np.column_stack((i, j, i+sides, i+sides, j, j+sides))
        rows = slice(start, end+1)
        s.add(s.part, color, (grid[rows].reshape(-1, 3), normals[rows].reshape(-1, 3), faces))


def _flag(s):
    # The offset stake sits against a fat coil of survey tape.
    x, z = 4.3, 4.3
    s.drum(TEAL, x, z, 0, 2.25, 1.7, .52)
    s.drum(CORAL, x, z, 1.55, 3.31, 1.48, .75)
    for y, color in ((.71, GOLD), (1.57, CREAM)):
        s.ring(color, 2.32, y, 2.32, 1.62, .7)
    s.drum(CREAM, x, z, 2.34, 16.48, .97)
    s.drum(GOLD, x, z, 3.06, 4.07, 1.14, .58)
    _pennant(s)
    for y in (10.04, 14.85):
        _disc(s, TEAL, (x, y, z), 1.12, .4)
    s.drum(GOLD, x, z, 15.06, 15.99, 1.5, .65)
    s.light("emit_flag_light", (x, 16.52, z), (1.32, 1.48, 1.32), .93, 1)


def _tripod(s):
    # Constant-angle legs with sliding cuffs, planted on three flat soles.
    hub = np.array([3.5, 8, 3.5])
    for x, z in ((.86, .86), (6.14, .86), (3.5, 6.14)):
        foot = np.array([x, .64, z])
        leg = hub - foot
        axis = rotation_to(leg)
        _disc(s, TEAL, foot, .86, .64)
        s.pipe(CREAM, .52, [foot, hub])
        _disc(s, CORAL, foot + .28*leg, .64, .26*np.linalg.norm(leg), axis, .26)
        _disc(s, GOLD, foot + .51*leg, .71, .42, axis)
    _disc(s, TEAL, hub, 1.89, .82)
    _disc(s, GOLD, (3.5, 8.69, 3.5), 1.51, .45)
    # Soft theodolite case, side pivots and a bright sight on either end.
    # Sweep the cradle in the horizontal plane, then stand it upright.
    cradle = [(2.42*np.cos(t), 0, 2.42*np.sin(t)) for t in np.linspace(0, np.pi, 21)]
    for p, n, faces in tube(cradle, .46):
        s.add(s.part, CORAL, (p @ Z_AXIS.T + (3.5, 11.84, 3.5), n @ Z_AXIS.T, faces))
    _disc(s, CREAM, (3.5, 11.84, 3.5), 2.16, 1.84, Z_AXIS, .6)
    for side in (-1, 1):
        _disc(s, CORAL, (3.5+side*2.4, 11.84, 3.5), .9, .49, Y_TO_X)
        _disc(s, GOLD, (3.5+side*2.87, 11.84, 3.5), .58, .27, Y_TO_X)
        _disc(s, TEAL, (3.5, 11.84, 3.5+side*1.81), 1.55, .47, Z_AXIS)
        _disc(s, "#275775", (3.5, 11.84, 3.5+side*2.14), 1.17, .48, Z_AXIS, .93)
        _disc(s, MINT, (2.99, 12.3, 3.5+side*2.51), .34, .16, Z_AXIS, .95)


def _lander_debris(s):
    paint, _ = sheets.palette(s.name)

    def plate(key, center, radii, rot=None, profile=.68, section=.63):
        sides = 32 if max(radii) > 3 else 20
        p, n, faces = superquadric(center, radii, profile, section, rot, lat=8, lon=sides)
        # Snap each pole to its axis before export. Fractional powers leave
        # a microscopic ring that would collapse on conversion to float32.
        axis = np.array([0, 1, 0]) if rot is None else rot[:, 1]
        p[:sides+1] = center - radii[1]*axis
        p[-sides-1:] = center + radii[1]*axis
        s.add(s.part, paint[key], (p, n, faces))

    def drum(key, center, r, half, rot=None):
        plate(key, center, (r, half, r), rot, .48, 1)

    # Two overlapping drifts bury the lower edges of the wreck.
    plate("P2", (8, .42, 6), (8, .42, 5.76), section=.92)
    plate("P1", (8.3, .62, 6), (7.7, .61, 6), section=.94)
    plate("D1", (11.48, 1, 7.35), (4.52, .98, 4.32), profile=.94, section=1)
    plate("D1", (4.1, 1.1, 6.82), (3.86, 1.08, 4.25), profile=.95, section=1)

    # The broken array leans out of the sand. Seat the blue cells in a rolled
    # silver surround, leaving a dark empty socket at the broken corner.
    tilt = rotation_to((.8, .6, 0))
    panel = np.array([2.96, 3.05, 7.32])
    plate("M3", panel, (3.54, .78, 3.81), tilt, .5, .46)
    plate("M2", panel + .55*tilt[:, 1], (3.51, .45, 3.78), tilt, .58, .48)
    plate("C1", panel + .93*tilt[:, 1], (3.13, .24, 3.42), tilt, .5, .46)
    for u, v in ((-1.48, 0), (-1.48, 2.1), (1.48, -2.1), (1.48, 0), (1.48, 2.1)):
        plate("C2", panel + tilt @ (u, 1.15, v), (1.29, .14, .91), tilt, .56, .52)

    # A squat engine drum with a rolled flange and a buckled foil strut.
    for key, y, r, half in (("M3", 2.02, 3.33, 1.55), ("M2", 3.12, 3.24, .84),
                            ("S", 3.84, 2.54, .35), ("F2", 4.08, 1.92, .38)):
        drum(key, (11.37, y, 7.73), r, half)
    plate("N1", (11.13, 2.65, 4.48), (.92, .41, .16))
    elbow = np.array([10.61, 6.58, 7.73])
    base = np.array([11.94, 3.86, 7.73])
    drum("F1", (base+elbow)/2, 1.19, 1.79, rotation_to(elbow-base))
    drum("F2", elbow, 1.3, .78, Y_TO_X)
    drum("F1", (9.04, 6.58, 7.73), 1.18, 1.69, Y_TO_X)
    for key, x, r, half in (("M3", 7.94, 1.28, .27), ("M2", 7.4, 1.42, .4),
                            ("S", 7.02, .88, .2)):
        drum(key, (x, 6.58, 7.73), r, half, Y_TO_X)

    # A low loop of cable between the two pieces, still wearing its clamp.
    arc = np.linspace(0, np.pi, 21)
    s.pipe(paint["K1"], .58, [(8.94 + 4.04*np.cos(t), 1.66 + .91*np.cos(t)**2,
                               5.5 - 3.72*np.sin(t)) for t in arc])
    drum("M3", (8.94, 1.66, 1.78), .74, .69, Y_TO_X)
    drum("M3", (4.9, 2.57, 5.5), .81, .42, tilt)


SCULPTS = {
    "env_old_lander_debris": _lander_debris,
    "env_storm_marker_beacon": _beacon,
    "env_survey_stake_flag": _flag,
    "field_survey_tripod": _tripod,
}
