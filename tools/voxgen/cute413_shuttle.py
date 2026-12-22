"""Cargo hopper and pad furniture. Run with python tools/voxgen/cute413_shuttle.py.

Metres, Y up. The door swings around the sill at (y, z) = (.95, 2.05).
"""
import json
import struct
from math import asin, cos, pi, sin, tau
from pathlib import Path

import numpy as np

from cute_fill_plants import _strips, _turned
from cute_mesh_glb import MeshModel, rotation_to, tube
from cute_near_lab import _oval, _ring

CREAM, MILK, OLIVE, DEEP = "#F6E3BF", "#FFF7DA", "#7F9455", "#5F7443"
CORAL, GOLD, TEAL, VISOR = "#EE6941", "#FFBD50", "#59EAD4", "#1F4A60"
INK, LEATHER, HONEY, SILVER = "#364869", "#8A5238", "#E0A458", "#C8D6DC"
RUBBER, SEAM, TRIM, WARM = "#413A42", "#D3B990", "#FFCF91", "#FFD27A"
PANEL = "#E6D0A4"
PEARL = "#EAFBCE"
X, Y, Z = np.eye(3)
H, D, C, L = "hull", "door", "cabin", "level"


def unit(a):
    return a / np.maximum(1e-12, np.linalg.norm(a, axis=-1, keepdims=True))


def outline(w, h, r, steps=4, nx=1, ny=1):
    """CCW rounded rectangle with optional intermediate points along the flats."""
    pts = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        x, y = sx*(w/2-r), sy*(h/2-r)
        for a in np.linspace(i*pi/2, (i+1)*pi/2, steps+1):
            pts.append((x+r*cos(a), y+r*sin(a)))
        for t in np.arange(1, nx if i % 2 == 0 else ny) / (nx if i % 2 == 0 else ny):
            pts.append((x*(1-2*t), sy*h/2) if i % 2 == 0 else (sx*w/2, y*(1-2*t)))
    return np.array(pts)


class Hopper(MeshModel):
    def write_glb(self, path):
        # Keep the windshield and bubble glossy without changing the hull.
        super().write_glb(path)
        data = path.read_bytes()
        size, = struct.unpack_from("<I", data, 12)
        doc = json.loads(data[20:20+size])
        for mat in doc["materials"]:
            if mat["name"] in (VISOR[1:], PEARL[1:]):
                mat["pbrMetallicRoughness"]["roughnessFactor"] = .17
        chunk = json.dumps(doc, separators=(",", ":")).encode()
        chunk += b" " * (-len(chunk) % 4)
        rest = data[20+size:]
        path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 20+len(chunk)+len(rest),
                                     len(chunk), b"JSON") + chunk + rest)

    def oval(self, part, color, at, radii, profile=.5, section=1, axis=Y, lat=6, lon=12):
        self.add(part, color, _oval(at, radii, profile, section, rotation_to(axis), lat, lon))

    def disc(self, part, color, at, axis, r, depth, sides=16):
        self.oval(part, color, at, (r, depth/2, r), .35, axis=axis, lat=4, lon=sides)

    def skin(self, part, colors, rows, sign=1, ends=False):
        """Loft closed sections. Each paint band shares its edge normals with the next."""
        p = np.array(rows)
        count, sides, _ = p.shape
        along = unit(np.diff(p, axis=0))
        along = np.vstack([along[:1], along[:-1]+along[1:], along[-1:]])
        edge = unit(np.roll(p, -1, axis=1)-p)
        n = sign*unit(np.cross(edge + np.roll(edge, 1, axis=1), along))
        if np.all(p[-1] == p[-1, 0]):
            # A dome closing to a point has no edge tangent at the pole.
            n[-1] = unit(n[-2].mean(0))
        if ends:
            for j, direction in ((0, -1), (-1, 1)):
                n[j] = direction*sign*unit(np.cross(edge[j], np.roll(edge[j], -1, axis=0)).sum(0))
        if isinstance(colors, str):
            colors = [(count-1, colors)]
        start = 0
        for end, color in colors:
            if color:
                faces = _strips(end-start+1, sides)
                for j in (0, end-start) if ends else ():
                    if (j == 0 and start == 0) or (j != 0 and end == count-1):
                        k = j*sides
                        faces.extend((k, k+i, k+i+1) for i in range(1, sides-1))
                self.add(part, color, (p[start:end+1].reshape(-1, 3),
                                       n[start:end+1].reshape(-1, 3), faces))
            start = end

    def patch(self, part, colors, shape, project, sign=1):
        """Fill a rounded rim with matching boundary vertices, even on a curved face."""
        w, h, r, steps, nx, ny = shape
        arc = np.linspace(0, pi/2, steps+1)
        v = h/2-r + r*np.sin(arc)
        half = w/2-r + r*np.cos(arc)
        y = np.r_[-v[::-1], np.linspace(-v[0], v[0], ny+1)[1:-1], v]
        x = np.r_[half[::-1], np.full(ny-1, w/2), half]
        u = x[:, None]*np.linspace(-1, 1, nx+1)
        p = project(u, np.broadcast_to(y[:, None], u.shape))
        n = sign*unit(np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0)))
        groups = {}
        for j in range(len(y)-1):
            color = colors if isinstance(colors, str) else colors((y[j]+y[j+1])/2)
            faces = groups.setdefault(color, [])
            for k in range(j*(nx+1), j*(nx+1)+nx):
                faces.extend([(k, k+1, k+nx+1), (k+1, k+nx+1, k+nx+2)])
        for color, faces in groups.items():
            used, idx = np.unique(faces, return_inverse=True)
            self.add(part, color, (p.reshape(-1, 3)[used], n.reshape(-1, 3)[used], idx))

    def box(self, part, color, center, size, r=.1, bevel=.04, rot=None, steps=2, roll=1):
        """Rounded XY footprint with rolled edges at each Z end."""
        w, h, d = size
        b = min(bevel, .48*d, .85*r)
        rows = []
        profile = [(-d/2+b*(1-cos(a)), b*(1-sin(a))) for a in np.linspace(0, pi/2, roll+1)]
        for z, inset in profile + [(-z, i) for z, i in reversed(profile)]:
            xy = outline(w-2*inset, h-2*inset, r-inset, steps)
            row = np.c_[xy, np.full(len(xy), z)]
            rows.append(center + (row if rot is None else row @ rot.T))
        self.skin(part, color, rows, ends=True)

    def deck(self, part, color, center, size, r=.14, bevel=.04, steps=3, rot=None):
        basis = np.array([X, -Z, Y]).T
        self.box(part, color, center, (size[0], size[2], size[1]), r, bevel,
                 basis if rot is None else rot @ basis, steps)

    def pipe(self, part, color, points, radius, sides=8):
        self.add(part, color, tube(points, radius, sides)[0])


# Stations at the ends of the barrel. The extra girth fades away at the
# sill, so the fixed hinge needn't move when the shoulders swell out.
HEIGHT, WIDTH = np.array([
    (.63, .74), (.64, .96), (.67, 1.21), (.73, 1.43), (.82, 1.63),
    (.95, 1.77), (1.10, 1.946), (1.27, 2.038), (1.43, 2.07),
    (1.60, 2.077), (1.66, 2.081), (1.88, 2.089), (2.12, 2.09),
    (2.36, 2.086), (2.57, 2.07), (2.77, 2.04), (2.94, 2.0),
    (3.08, 1.947), (3.20, 1.89), (3.32, 1.806), (3.43, 1.71),
    (3.54, 1.59), (3.64, 1.455), (3.73, 1.29), (3.81, 1.098),
    (3.87, .89), (3.92, .62), (3.95, .32), (3.96, 0)
]).T
BOW, TAIL = 2.58, -2.8


def width(y):
    return np.interp(y, HEIGHT, WIDTH)


def fullness(x):
    return np.maximum(0, 1-(x/np.where(x < 0, TAIL, BOW))**2)


def flank(x, y):
    f = fullness(x)
    # Invert the rise of the roof to sample the original transverse profile.
    v = y - np.maximum(0, y-2.12)*(.35*f)/(1.84+.35*f)
    gain = np.interp(v, [.95, 1.1, 1.27, 1.6, 1.88, 2.12, 2.57, 3.2, 3.96],
                     [0, .097, .174, .236, .254, .26, .25, .22, .17])
    return width(v)*(1+f*gain/2.09)


def roof(x, z):
    # Match fittings to the same section as the shell beneath them.
    x, z = np.broadcast_arrays(x, z)
    f = fullness(x)
    crown = HEIGHT[HEIGHT >= 2.12]
    heights = crown + (crown-2.12)*(.35/1.84)*f[..., None]
    widths = flank(x[..., None], heights)
    t = np.clip((widths[..., :-1]-abs(z)[..., None]) / -np.diff(widths), 0, 1)
    return heights[..., 0]+np.sum(t*np.diff(heights), axis=-1)


def reach(y):
    return 1.12 + np.interp(y, [.63, .82, .95, 1.1, 1.27, 1.43, 1.60, 1.88],
                            [.22, .154, .118, .076, .043, .024, .011, 0])


def bow(u, y, extra=0):
    a = np.asarray(u)/2.16
    w = width(y) + extra
    return np.stack((BOW + reach(y)*w*np.cos(a), y, w*np.sin(a)), axis=-1)


# Depth of the outer face. At the preview angle the top bevel is tangent
# to the step, with the lock and the rolled lower edge clear of the pad.
SWING = pi/2 + asin((.95-.66)/2.1)
TIP_Y = 3.2-.072
TIP_Z = 2.05 + (.95-.6201 + (TIP_Y-.95)*cos(SWING))/sin(SWING)


def door_depth(y):
    return TIP_Z + .11*(TIP_Y-y)-.15*np.maximum(0, 2.36-y)**2


def body(m):
    front = np.linspace(-pi/2, pi/2, 41)
    rear = np.linspace(pi/2, 3*pi/2, 29)
    spans = [2.55, 2.49, 2.3, 2., 1.65, 1.3, .95, .67, .43, .37, 0., -.38,
             -.76, -1.1, -1.44, -1.78, -2.12, -2.41, -2.63, -2.69]
    xs = np.array(spans)
    count = len(front)+len(rear)+2*len(xs)
    side = slice(len(front), len(front)+len(xs))
    tail = slice(side.stop, -len(xs))
    jambs = range(side.start+spans.index(2.3), side.start+spans.index(-1.1))
    rings = []
    for y in HEIGHT:
        w = width(y)
        x = np.r_[BOW+reach(y)*w*np.cos(front), xs, TAIL+w*np.cos(rear), xs[::-1]]
        # Lift the paint break progressively as it wraps around the stern.
        sweep = 1.06*np.sin(np.clip((-x-1.05)/3.42, 0, 1)*pi/2)**1.55
        h = y + sweep*np.interp(y, [.95, 1.6, 1.66, 2.94], [0, 1, 1, 0])
        h += .35*fullness(x)*max(0, y-3.2)/.76
        z = np.r_[w*np.sin(front), flank(xs, h[side]),
                  width(h[tail])*np.sin(rear),
                  -flank(xs[::-1], h[-len(xs):])]
        # Keep the tail elliptical even where the olive belt climbs the curve.
        x[tail] = TAIL+width(h[tail])*np.cos(rear)
        rings.append(np.c_[x, h, z])

    rings = np.array(rings)
    # Roll the shell into the frame. The cut edges tuck under the rim
    # where the round barrel would otherwise stand proud of the door.
    x, y, z = rings.transpose(2, 0, 1)
    gap = np.maximum(abs(x-.6)-1.70, abs(y-2.075)-1.125)
    roll = (z > 0)*np.clip(1-gap/.245, 0, 1)
    z -= roll*np.maximum(0, z-door_depth(y)+.055)
    edge = unit(np.roll(rings, -1, axis=1)-rings)
    along = unit(np.diff(rings, axis=0))
    normals = np.empty_like(rings)
    normals[1:-1] = unit(np.cross(along[1:]+along[:-1],
                                 (edge + np.roll(edge, 1, axis=1))[1:-1]))
    normals[0], normals[-1] = -Y, Y
    groups = {}
    breaks = [spans.index(x) for x in (2.55, .43, -2.63)]
    seams = {side.start+i for i in breaks} | {count-2-i for i in breaks}
    for j, face in enumerate(_strips(len(rings), count)):
        i, k = divmod(j//2, count)
        y = HEIGHT[i]
        if .95 <= y < 3.2 and k in jambs:
            continue
        color = OLIVE if y < 1.6 else CREAM
        if k < len(front)-1 and y < 1.88:
            color = CORAL
        elif y == 1.6 or (k in seams and y >= 1.66):
            color = SEAM
        groups.setdefault(color, []).append(face)
    groups.setdefault(DEEP, []).extend((0, i, i+1) for i in range(1, count-1))
    for color, faces in groups.items():
        used, idx = np.unique(faces, return_inverse=True)
        m.add(H, color, (rings.reshape(-1, 3)[used], normals.reshape(-1, 3)[used], idx))


def panels(m):
    def panel(x, y, w, h, col, surface, studs=False, side=1):
        # For the roof use -Z as the second coordinate to keep the face up.
        def point(u, v, d):
            a, b = x+side*u, y+v
            if surface is roof:
                return np.stack((a, surface(a, -b)+d, -b), axis=-1)
            return np.stack((a, b, side*(surface(a, b)+d)), axis=-1)

        def shape(i):
            return w-2*i, h-2*i, .22-i, 4, 6, 4

        rows = [point(*outline(*shape(i)).T, d) for i, d in
                ((0, -.052), (0, .015), (.055, .024), (.075, .057), (.11, .069))]
        m.skin(H, [(2, SEAM), (4, col)], rows)
        m.patch(H, col, shape(.11), lambda u, v: point(u, v, .069))
        if studs:
            for u in (w/2-.21, .21-w/2):
                for v in (h/2-.21, .21-h/2):
                    normal = unit(np.cross(point(u+.01, v, 0)-point(u-.01, v, 0),
                                           point(u, v+.01, 0)-point(u, v-.01, 0)))
                    m.disc(H, SILVER, point(u, v, .075), normal, .087, .08, 12)

    panel(.36, -1.12, 1.92, 1.01, PANEL, roof, True)
    panel(-.05, 1.19, 2.42, 1.12, PANEL, roof)
    panel(-1.08, 2.73, 2.25, 1.25, PANEL, flank, side=-1)
    panel(-1.935, 2.843, 1.045, .90, GOLD, flank, True)
    m.disc(H, "#94E6C8", (-2.95, 2.681, width(2.681)), (-.07, .156, 1), .218, .07, 28)


def sheet(m, part, color, p):
    """Smooth open grid, with no closing strip between the two sides."""
    rows, cols = p.shape[:2]
    n = unit(np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1)))
    k = np.arange((rows-1)*cols).reshape(-1, cols)[:, :-1]
    faces = k[..., None] + [0, cols, 1, 1, cols, cols+1]
    m.add(part, color, (p.reshape(-1, 3), n.reshape(-1, 3), faces))


def stickers(m):
    # Local +v points up the roof. Slightly offset the ink layers along Y
    # so they follow the riveted plate even across the bends in its surface.
    def badge(x, z, angle, height, background, peel=False):
        def project(uv, layer):
            u, v = uv.T
            a = x + u*cos(angle) - v*sin(angle)
            b = z - .94*(v*cos(angle) + u*sin(angle))
            return np.c_[a, roof(a, b)+height+.005*layer, b]

        def paint(color, uv, layer, center=(0, 0), steps=1):
            uv = np.array(uv)
            # Subdivide the long sides of the peak to follow the curve.
            uv = np.linspace(uv, np.roll(uv, -1, axis=0), steps,
                             axis=1, endpoint=False).reshape(-1, 2)
            m.skin(H, color, [project(center + t*(uv-center), layer)
                              for t in (1, .75, .5, .25, 0)])

        def spot(color, x, y, rx, ry, layer):
            a = np.arange(20)*tau/20
            paint(color, np.c_[x+rx*np.cos(a), y+ry*np.sin(a)], layer, (x, y))

        a = np.arange(36)*tau/36
        edge = np.c_[np.cos(a), np.sin(a)]
        rows = []
        for r in (.312, .293, .275, .26, .19, .12, .06, 0):
            row = project(r*edge, 0)
            if peel:
                # Curl the lower right lip back, exposing the paper underneath.
                fold = np.maximum(0, r*np.cos(a+1.13)-.23)
                row += fold[:, None]**2 * (-11*X + 15*Y - 3*Z)
            rows.append(row)
        m.skin(H, [(3, MILK), (7, background)], rows)
        if peel:
            m.skin(H, PANEL, rows[:4], -1)
        return paint, spot, project

    # Cratered moon.
    _, spot, _ = badge(-.132, 1.13, .23, .087, INK)
    spot(SILVER, 0, 0, .213, .213, 1)
    for x, y, r in ((-.078, .06, .084), (.098, -.054, .057), (-.046, -.119, .035)):
        spot("#74818E", x, y, r, r*.88, 2)

    # Snow cap over a blue shadow.
    paint, _, _ = badge(.85, 1.12, .62, .087, "#8CCCE4", True)
    paint("#FFFFFF", [(-.217, -.091), (.185, -.091), (-.012, .215)], 1, steps=6)
    paint("#4887B7", [(-.021, -.091), (.185, -.091), (.091, .055), (.037, .012)],
          2, (.064, -.015), steps=3)

    # A potato with a tilted orbit, on top of both neighbours.
    paint, _, project = badge(.36, 1.205, .27, .104, "#315F6B")
    a = np.linspace(0, pi, 17)
    for side, layer in ((1, 1), (-1, 3)):
        arc = project(np.c_[.246*np.cos(a), side*.114*np.sin(a)], layer)
        inner = project(np.c_[.202*np.cos(a), side*.051*np.sin(a)], layer)
        sheet(m, H, GOLD, np.array([inner, arc] if side == 1 else [arc, inner]))
    paint("#AB5C39", [(-.152, -.083), (-.105, -.156), (-.018, -.18), (.126, -.091),
                     (.17, .027), (.123, .134), (.031, .166), (-.131, .102), (-.17, .028)], 2)


def canopy(m):
    # Unroll the screen into (arc length, height), then curl the rolled rim
    # and painted reflections around the very same nose sections.
    def reflection(color, u0, y0, w, h, r, skew=0):
        m.patch(H, color, (w, h, r, 4, 12, 2),
                lambda u, v: bow(u0+u+skew*v, y0+v, .151), -1)

    rows = []
    for inset, lift in ((-.12, -.035), (-.10, .045), (-.04, .082), (.02, .086),
                        (.06, .077), (.105, .12), (.14, .137)):
        u, y = outline(6.55-2*inset, 1.65-2*inset, .48-inset, 6, 48, 8).T
        rows.append(bow(u, y+2.625, lift))
    m.skin(H, [(3, CREAM), (5, RUBBER), (6, VISOR)], rows, -1)
    m.patch(H, VISOR, (6.27, 1.37, .34, 6, 48, 8), lambda u, v: bow(u, 2.625+v, .137), -1)
    reflection("#6298A6", 1.7, 3.035, 1.61, .141, .07, -.6)
    reflection("#BEE8DD", 2.745, 3.01, .22, .16, .079)
    reflection("#78AFBD", -.41, 2.84, .286, .54, .141, -.57)


# The far eye comes round the bow so its lens is visible past the curved screen.
# Each hinge runs from the centre towards the viewer's right in the eye frame.
EYES = (("lid_a", (4.37, 2.075, 1.65), .74), ("lid_b", (4.955, 1.93, -.365), .45))
LID_REST = 17*pi/180
# At 70 degrees the lip has passed the lowest ray of the lens
# (17 degrees + atan(.303/.25)), leaving the lower bezel visible.
LID_TRAVEL = 70*pi/180


def eye_frame(lid, yaw):
    right = sin(yaw)*X - cos(yaw)*Z
    forward = unit(cos(yaw)*X + .58*Y + sin(yaw)*Z)
    up = np.cross(forward, right)
    roll = .24 if lid == "lid_a" else .045
    hinge = cos(roll)*right + sin(roll)*up
    return hinge, np.cross(forward, hinge), forward


def eyes(m):
    for lid, pivot, yaw in EYES:
        right, up, forward = eye_frame(lid, yaw)
        center = np.array(pivot)

        def turn(part, color, profile, axis=forward, sides=24):
            m.add(part, color, _turned(profile, sides, center, axis))

        # Nest the gasket, cream bezel and amber lens within a .43 m sphere.
        turn(H, RUBBER, [(.21, -.35), (.37, -.20), (.424, -.05), (.425, .038)])
        turn(H, MILK, [(.425, .038), (.41, .115), (.37, .202), (.33, .254), (.312, .249)])
        turn(H, LEATHER, [(.312, .249), (.298, .267), (.29, .245)])
        turn("emit_headlight", WARM, [(.303, .25), (.27, .316), (.194, .373),
                                      (.10, .408), (0, .42)])
        gaze = unit(forward-.108*up)
        m.disc(H, "#202C40", center+.404*gaze, gaze, .157, .041)
        m.disc(H, MILK, center+.426*gaze+.054*up-.053*right, gaze, .054, .022, 10)

        # The leading edge rolls in slightly. Even the inside of its chord
        # stays outside the bezel throughout the turn about 'right'.
        pole = cos(LID_REST)*up - sin(LID_REST)*forward
        turn(lid, RUBBER, [(.455, 0), (.461, .007), (.462*cos(.115), .462*sin(.115))], pole, 28)
        turn(lid, CORAL, [(.462*cos(a), .462*sin(a)) for a in
                          np.linspace(.115, pi/2, 9)], pole, 28)

    # A shallow smile let into the coral paint.
    u = np.linspace(-.258, .258, 14)
    line = bow(.755+u, 1.388+1.29*u*u, .015)
    m.add(H, "#702F32", tube(line, .038, 8))


def porthole(m):
    # Follow the curved leaf. Taper the relief towards the top, where the
    # clearance beneath the open door drops to just over a centimetre.
    def relief(color, shape):
        p, n, faces = shape
        x, y, d = p.T
        y = y+2.065
        z = door_depth(y) + d*np.clip(.46-(y-2.065)*.66, .16, .77)
        m.add(D, color, (np.c_[x+.6, y, z], n, faces))

    def ring(color, profile):
        relief(color, _turned(profile, 32, axis=Z))

    ring(LEATHER, [(.49, -.015), (.493, .026), (.476, .048)])
    ring(CORAL, [(.476, .048), (.446, .068), (.402, .068), (.377, .045), (.374, .019)])
    ring(VISOR, [(.38, .018), (.26, .021), (.13, .023), (0, .024)])

    def leaf(color, x, y, length, radius, angle, d):
        rot = np.array([[cos(angle), -sin(angle), 0], [sin(angle), cos(angle), 0], Z])
        relief(color, _oval((x, y, d), (length, radius, .009), .9, 1, rot, 6, 16))

    leaf("#9DD64E", -.127, .109, .187, .086, -.46, .032)
    leaf("#73BE41", .117, .134, .174, .094, .71, .032)
    leaf("#FF4028", -.007, -.111, .20, .177, .05, .042)
    for s in (-1, 1):
        leaf("#AAD941", s*.057, .044, .086, .033, -.34*s, .051)
    leaf("#FFAD72", -.113, -.081, .046, .026, 1.12, .053)
    leaf("#ACEDE3", -.145, .259, .086, .022, .48, .032)


def doorway(m):
    # The coaming bridges the square cut in the barrel to the radiused opening.
    def shape(inset):
        return 3.4-2*inset, 2.25-2*inset, .40-inset, 6, 6, 10

    def surround(part, colors, profile):
        rows = []
        for inset, depth in profile:
            x, y = outline(*shape(inset)).T
            x += .6
            y += 2.075
            z = depth(x, y) if callable(depth) else np.full_like(y, depth)
            rows.append(np.c_[x, y, z])
        m.skin(part, colors, rows)

    def lip(d, blend=0):
        def depth(x, y):
            base = door_depth(y)-.092*np.clip((1.42-y)/.36, 0, 1)
            return base+d+blend*np.maximum(0, flank(x, y)-base)
        return depth

    surround(H, [(4, CREAM), (6, TRIM), (8, LEATHER)], [
        (-.225, lambda x, y: flank(x, y)-.195), (-.22, lambda x, y: flank(x, y)+.025),
        (-.19, lip(.049, .94)), (-.14, lip(.066, .72)), (-.085, lip(.069, .42)),
        (-.03, lip(.047, .12)), (0, lip(.012)),
        (0, 1.84), (-.045, 1.72)])
    surround("emit_cabin", WARM, [(-.01, 1.866), (.009, 1.839), (.009, 1.80), (-.01, 1.78)])
    for x in (-1.055, 2.255):
        m.disc(H, SILVER, (x, 3.155, lip(.07, .47)(x, 3.155)), Z, .078, .083, 12)
    for x in (-1.23, 2.43):
        m.box(H, OLIVE, (x, .966, 1.845), (.28, .391, .447), .135, .085)
        m.disc(H, LEATHER, (x, .95, 2.05), X, .165, .30)
        for s in (-1, 1):
            m.disc(H, TRIM, (x+s*.07, .95, 2.05), X, .179, .129)
        m.disc(H, SILVER, (x+np.sign(x)*.15, .95, 2.05), X, .106, .061, 12)

    # Keep the tread surface 157 mm behind the painted face.
    thickness = .157

    def inner(y):
        return door_depth(y)-thickness

    def offset(d):
        return lambda x, y: door_depth(y)+d

    surround(D, [(2, TRIM), (4, OLIVE), (6, CREAM)], [
        (.17, offset(-thickness)), (.093, offset(-thickness)), (.049, offset(.021-thickness)),
        (.03, offset(.055-thickness)), (.03, offset(-.055)), (.047, offset(-.023)), (.072, offset(0))])

    def leaf(z):
        return lambda x, v: np.stack([x+.6, v+2.075, z(v+2.075)], axis=-1)

    m.patch(D, lambda v: CREAM if v > -.48 else OLIVE, shape(.072), leaf(door_depth))
    m.patch(D, "#784938", shape(.17), leaf(inner), -1)
    porthole(m)
    for x in (-.978, 2.178):
        for y in (1.322, 2.828):
            m.disc(D, SILVER, (x, y, inner(y)), Z, .064, .064, 10)
    for y in np.linspace(1.32, 2.83, 6):
        m.box(D, CREAM, (.6, y, inner(y)-.015), (2.86, .146, .077), .07)
        m.box(D, "#B7754E", (.6, y, inner(y)-.054), (2.75, .092, .054), .045)


def landing_gear(m):
    for x in (-2.9, 3.1):
        for s in (-1, 1):
            at = np.array((x, 0, s*1.54))
            m.add("legs", RUBBER, _turned([(0, 0), (.395, 0), (.46, .026), (.47, .1),
                                          (.442, .158), (.39, .17), (0, .17)], 16, at))
            m.add("legs", OLIVE, _turned([(.43, .12), (.431, .18), (.385, .27),
                                         (.31, .305), (.16, .31)], 16, at))
            m.add("legs", CREAM, _turned([(.378, .236), (.38, .278), (.354, .337),
                                          (.315, .362), (.16, .365)], 16, at))
            m.oval("legs", CREAM, at+[0, .53, -s*.04], (.25, .32, .24), .28, .72,
                   (0, 1, -s*.19))
            m.disc("legs", DEEP, at+[0, 1.05, -s*.24], (0, 1, -s*.29), .245, .75)
            knee = at+[0, .788, -s*.05]
            m.disc("legs", CREAM, knee, Z, .30, .55)
            m.disc("legs", LEATHER, knee+s*Z*.245, Z, .177, .14, 12)
            m.disc("legs", SILVER, knee+s*Z*.31, Z, .134, .095, 12)


def fins_and_engines(m):
    for s in (-1, 1):
        # Tapered, swept tips with a pill-shaped running light.
        rows = []
        for z, x, w, h in ((1.4, -2.94, 1.84, .54), (2.36, -3.04, 1.64, .47),
                            (2.78, -3.2, 1.21, .39), (2.89, -3.23, 1.1, .34),
                            (2.935, -3.24, .95, .226)):
            q = outline(w, h, h*.46, 3)
            rows.append(np.c_[q+[x, 1.8+.12*(z-1.88)], np.full(len(q), s*z)])
        m.skin(H, [(1, CREAM), (4, OLIVE)], rows, s, True)
        m.box("emit_lamp_a", TEAL, (-3.24, 1.928, s*2.936), (.68, .18, .115), .086)
        m.oval(H, OLIVE, (-3.72, 3.09, s*1.48), (.61, .64, .68), .46, .5,
               (0, .68, s*.74), lat=10, lon=24)
        # Each pod is its own part: in flight the game swivels it about `center`.
        side = "_a" if s > 0 else "_b"
        center = np.array([-4.355, 3.39, 1.88*s])
        axis = unit(np.array([-.45, 0., .9*s]))
        rot = rotation_to(axis)

        def turned(part, col, profile, sides=40):
            m.add(part, col, _turned(profile, sides, center, axis))

        turned("pod"+side, CREAM, [(0, -1.04), (.185, -1.038), (.36, -1.02), (.499, -.977),
                                    (.62, -.91), (.725, -.825), (.81, -.72), (.881, -.599),
                                    (.93, -.46), (.962, -.326), (.975, -.19), (.975, 0)])
        turned("pod"+side, OLIVE, [(.975, 0), (.977, .32), (.965, .611), (.94, .728),
                                    (.896, .8), (.836, .829), (.773, .827), (.723, .797)])
        turned("pod"+side, DEEP, [(.723, .797), (.709, .765), (.71, .72), (.68, .71)])
        turned("emit_thruster"+side, TEAL, [(.712, .734), (.596, .781), (.466, .812),
                                        (.26, .829), (0, .834)])
        for a in np.arange(10)*tau/10:
            blade = np.array([[r*cos(a+b), z, r*sin(a+b)] for r, z, b in
                              ((.155, .845, 0), (.45, .83, .062), (.707, .752, .255),
                               (.707, .752, .457), (.45, .83, .344), (.155, .845, .49))])
            m.add("pod"+side, "#207C79", (center+blade@rot.T, np.tile(axis, (6, 1)),
                                          [(0, 1, 4), (0, 4, 5), (1, 2, 3), (1, 3, 4)]))
        m.disc("pod"+side, DEEP, center+.84*axis, axis, .219, .125)
        m.disc("emit_thruster"+side, TEAL, center+.887*axis, axis, .161, .105)
        # The flame at full burn. The game hides it on the ground and scales it about `center`.
        turned("emit_flame"+side, MILK, [(.42, .8), (.53, 1.), (.55, 1.22), (.49, 1.46)], 20)
        turned("emit_flame"+side, TEAL, [(.49, 1.46), (.38, 1.75), (.23, 2.05), (.1, 2.24), (0, 2.31)], 20)
        rim_normal = unit(X + .51*s*Z + .77*Y)
        m.disc("pod"+side, SILVER, center+.27*axis+.975*rim_normal,
               rim_normal, .099, .103, 12)
    m.disc(H, RUBBER, (-3.53, 3.87, 0), Y, .315, .19)
    m.oval("emit_lamp_b", CORAL, (-3.53, 4.052, 0), (.237, .215, .237), .67, lon=16)


def bubble(m, center, axis, up):
    # Wrap the rim onto the tube and bow the centre out towards the viewer.
    normal = unit(up+Z)
    tangent = np.cross(normal, axis)
    a = np.arange(36)*tau/36
    rows = []
    for scale, radius in ((1, .242), (1, .295), (.92, .317), (.83, .331),
                          (.74, .344), (.54, .36), (.29, .372), (0, .377)):
        u = .49*scale*np.cos(a)
        v = .218*scale*np.sin(a)
        h = np.sqrt(radius**2-v*v)
        rows.append(center + u[:, None]*axis + v[:, None]*tangent + h[:, None]*normal)
    m.skin("bubble", [(2, "#427D35"), (3, "#91C855"), (7, PEARL)], rows)
    # A streak of reflected light follows the upper shoulder of the dome.
    glint = []
    for t in (1, .5, 0):
        u = -.11 + .149*t*np.cos(a)
        v = .085 + .026*t*np.sin(a) - .36*u**2
        h = .382 - .26*u**2 - 2.7*v**2
        glint.append(center + u[:, None]*axis + v[:, None]*tangent + h[:, None]*normal)
    m.skin("bubble", "#FFFFFF", glint)


def level(m):
    # Work in the tilted beam frame until the webbing meets the roof.
    angle = -pi/60
    rot = np.array([[cos(angle), -sin(angle), 0], [sin(angle), cos(angle), 0], Z])
    origin = np.array([-.23, 4.73, -.1])

    def beam(col, at, size, r=.1):
        m.box(L, col, origin+rot@at, size, r, .075 if col == RUBBER else .055, rot,
              steps=6 if col == RUBBER else 4, roll=4 if col == RUBBER else 1)

    # Recess the tail stop towards its strap for the full half metre of travel.
    beam("#FFB31E", (-.12, -.08, -.208), (3.72, .621, .392))
    beam("#345A1C", (-.12, .047, -.027), (3.57, .562, .158))
    beam("#537F1C", (-.12, -.141, .195), (3.58, .112, .36), .05)
    beam(GOLD, (-.12, .23, -.224), (3.70, .32, .351))
    beam(GOLD, (-.12, -.27, .23), (3.70, .27, .35))
    beam(GOLD, (-2.24, 0, 0), (.80, .798, .821))
    beam(GOLD, (2.12, 0, 0), (1.04, .798, .821))
    for s in (-1, 1):
        beam(RUBBER, (2.676*s, 0, 0), (.31, .818, .855), .12)
    vial = origin+rot@[0, .093, .22]
    axis = rot@X
    m.glass_parts.add("emit_vial")
    m.oval("emit_vial", "#A6E22E", vial-.12*axis, (.268, 1.835, .268), .29,
           axis=axis, lat=8, lon=20)
    for s in (-1, 1):
        m.add(L, "#242733", _turned([(.25, -.0615), (.279, -.0615), (.288, -.048),
                                    (.288, .048), (.279, .0615), (.25, .0615)], 24,
                                    vial+s*.17*axis, axis))
    m.disc(L, "#BD771B", vial+1.592*axis, axis, .29, .156, 20)
    m.disc(L, "#BD771B", vial-1.84*axis, axis, .29, .07, 20)
    # The window runs from -1.805 to -.2315 along the beam. Centre the
    # .98 m bubble in that span, leaving .047 m at each travel limit.
    bubble(m, vial-1.018*axis, axis, rot@Y)

    for x in (-2.01, 2.01):
        base = origin+rot@[x, -.42, 0]
        foot = base[0]
        low = roof(foot, .54)-.1
        m.deck(L, LEATHER, (foot, (base[1]+low)/2, -.1),
               (.55, base[1]-low+.089, .86))
        path = [(x, -.33, -.443), (x, .304, -.443), (x, .401, -.408), (x, .438, -.32),
                (x, .438, .32), (x, .401, .408), (x, .304, .443), (x, -.33, .443)]
        points = [origin+rot@q for q in path]
        # A continuous web follows both sides of the saddle down to the roof.
        for s in (-1, 1):
            tail = []
            bend = (.48, .57) if s > 0 else (.622,)
            for z in (*bend, .68, .84, 1., 1.16, 1.3, 1.425):
                lift = .047 + max(0, .65-z)**2*2.45
                tail.append((foot, roof(foot, s*z)+lift, s*z))
            if s < 0:
                points = tail[::-1]+points
            else:
                points.extend(tail)
        rows = []
        for p, tangent in zip(points, unit(np.gradient(points, axis=0))):
            a, b = outline(.32, .112, .047, 2).T
            rows.append(p + a[:, None]*X + b[:, None]*np.cross(tangent, X))
        m.skin(L, LEATHER, rows, ends=True)
        slope = unit(np.array([0, roof(foot, 1.)-roof(foot, .68), .32]))
        normal = np.cross(slope, X)
        buckle = np.array([foot, roof(foot, .84)+.111, .84])
        for s in (-1, 1):
            m.disc(L, SILVER, buckle+s*.186*X, slope, .044, .406, 8)
            m.disc(L, SILVER, buckle+s*.172*slope, X, .046, .435, 8)
        m.disc(L, SILVER, buckle+.023*normal, slope, .033, .344, 8)
        for s in (-1, 1):
            m.disc(L, SILVER, (foot, roof(foot, 1.247)+.121, s*1.247),
                   (0, 1, s*.53), .10, .088, 12)


def crate(m, part, x, y, z, w=.85, h=.535, d=.68):
    m.box(part, OLIVE, (x, y+h/2, z), (w, h, d), .092, .064)
    for s in (-1, 1):
        m.box(part, CREAM, (x+s*w*.323, y+h/2, z), (.125, h+.013, d+.055), .055)
    m.box(part, DEEP, (x, y+h*.7, z+d/2), (w*.37, .112, .067), .054)


def sack(m, part, x, y, z, k=1):
    profile = [(0, 0), (.22, 0), (.302, .066), (.32, .24), (.293, .44),
               (.215, .574), (.113, .614), (.18, .711), (.15, .76), (0, .743)]
    m.add(part, CREAM, _turned(np.array(profile)*k, 12, (x, y, z)))
    m.disc(part, LEATHER, (x, y+.622*k, z), Y, .154*k, .102*k, 10)


def pantry(m):
    # Full box behind the opening, including returns under the curved jambs.
    m.box("emit_cabin", "#D68C42", (.6, 2.08, .45), (3.83, 2.7, .174))
    for x in (-1.195, 2.395):
        m.box("emit_cabin", "#D39654", (x, 2.065, 1.157), (.178, 2.55, 1.31), .078)
    for x in (-.94, .2, 1.34, 2.12):
        m.box(C, TRIM, (x, 2.065, .549), (.15, 2.56, .208), .065)
    m.deck(C, LEATHER, (.6, 3.275, 1.132), (3.68, .15, 1.34))
    m.deck(C, LEATHER, (.6, .841, 1.185), (3.74, .15, 1.47))
    for i in range(4):
        m.deck(C, HONEY if i % 2 else "#F0B963", (.6, .898, .707+i*.33),
               (3.66, .104, .327), .09)
    for x in (-.245, 1.445):
        m.box(C, LEATHER, (x, 3.105, 1.591), (.848, .231, .369))
        m.box("emit_cabin", WARM, (x, 3.024, 1.737), (.676, .157, .267), .076)
    for x in (-.77, -.22):
        for y in (1.215, 1.76):
            m.disc(C, HONEY, (x, y, 1.818), Z, .061, .058, 10)
    for i in range(2):
        crate(m, C, -.495, .955+.544*i, 1.444)
    for x, z, k in ((1.244, 1.426, 1.08), (1.836, 1.594, .845)):
        sack(m, C, x, .95, z, k)
    m.deck(C, LEATHER, (.646, 1.842, 1.096), (1.284, .134, 1.085))
    for x, color in ((.405, TRIM), (.969, CORAL)):
        m.oval(C, color, (x, 2.102, 1.49), (.203, .211, .2), .38)
        m.disc(C, DEEP, (x, 2.311, 1.49), Y, .171, .12, 12)
    # Banded willow basket with a rolled rim and a crown of tomato leaves.
    at = np.array([.421, .95, 1.375])
    m.add(C, LEATHER, _turned([(0, 0), (.303, 0), (.427, .461), (0, .48)], 16, at))
    for i in range(4):
        m.add(C, HONEY, _ring(at+Y*(.081+i*.119), .325+.031*i, .045, .054, 16, 6))
    for a in np.arange(12)*tau/12:
        radial = np.array([cos(a), 0, sin(a)])
        m.oval(C, "#B67740", at+.38*radial+.248*Y, (.035, .214, .035),
               .43, axis=Y+.24*radial, lat=4, lon=6)
    for i in range(5):
        a = tau*i/5
        p = at+[.244*cos(a), .525, .231*sin(a)]
        m.oval(C, "#E64927", p, (.157, .14, .156), .81, lat=5, lon=10)
        m.oval(C, DEEP, p+[0, .133, 0], (.121, .045, .076), .85, lat=4, lon=8)
    m.oval(C, CORAL, at+Y*.65, (.157, .141, .156), .89)
    for s in (-1, 1):
        m.oval(C, OLIVE, at+[s*.114, .789, 0], (.077, .165, .071), .88, axis=(s, .6, 0))


def dock():
    m = Hopper("env_shuttle_dock")

    # Roll the cream cushion under itself above the olive foot. The .581 m
    # shoulder still spans all four corners of the leaf's resting area.
    rows = []
    for y, inset, radius in ((0, .25, .38), (.035, .16, .45), (.12, .105, .48),
                             (.24, .10, .48), (.29, .14, .45), (.31, .09, .49),
                             (.36, .033, .52), (.43, 0, .54), (.50, 0, .54),
                             (.581, .022, .50), (.603, .10, .42), (.586, .19, .33)):
        x, z = outline(4.02-2*inset, 2.02-2*inset, radius, 8).T
        rows.append(np.c_[1+x, np.full_like(x, y), 3.62-z])
    m.skin("step", [(2, DEEP), (4, OLIVE), (11, CREAM)], rows, ends=True)

    # Each board has a toasted edge and two plugs just proud of the grain.
    for i in range(4):
        color = HONEY if i % 2 == 0 else "#F8C473"
        length = 3.22 if i in (0, 3) else 3.58
        z = 3.02+.4*i
        rows = []
        for y, inset in ((.56, 0), (.592, 0), (.611, .027), (.616, .056)):
            u, v = outline(length-2*inset, .36-2*inset, .175-inset, 4).T
            rows.append(np.c_[1+u, np.full_like(u, y), z-v])
        m.skin("step", [(2, "#C87D40"), (3, color)], rows, ends=True)
        for side in (-1, 1):
            at = (1+side*(length/2-.21), .62, z)
            m.add("step", "#AF693C", _turned([(.077, -.01), (.068, 0), (0, 0)], 10, at))

    # Only the lower tread leans up on the shim. Its lamps follow the tilt.
    tilt = pi/120
    rot = np.array([[cos(tilt), -sin(tilt), 0], [sin(tilt), cos(tilt), 0], Z])
    center = np.array([1, .235, 4.55])
    m.box("step", CORAL, center, (3.82, 1.1, .25), .535, .12,
          rot @ np.array([X, -Z, Y]).T, steps=6, roll=3)
    m.deck("step", OLIVE, (-.26, .06, 4.55), (.83, .12, .86), .40, .05)
    up = rot @ Y
    for x in (-.75, 0, .75):
        m.deck("step", "#FF9961", center + rot @ [x, .13, .275],
               (.62, .042, .17), .084, .02, 2, rot)
    for side in (-1, 1):
        at = center + rot @ [side*1.42, .125, .29]
        m.add("step", LEATHER, _turned([(.215, -.069), (.225, .013), (.21, .048),
                                        (.175, .05)], 16, at, up))
        m.add("emit_step", TEAL, _turned([(.186, .033), (.18, .072), (.131, .112),
                                          (0, .128)], 16, at, up))

    # The cut end of the shim shows a stripe of pale grain.
    rows = []
    for t, inset in ((0, .024), (.12, 0), (.36, 0), (.55, 0), (.86, 0), (1, .031)):
        x, v = outline(.59-2*inset, .68-2*inset, .064-inset, 2).T
        rows.append(np.c_[2.66+x-.45*v, t*(.16-.19*v), 4.9-v])
    m.skin("step", [(2, LEATHER), (3, HONEY), (4, LEATHER), (5, "#B7754E")], rows, ends=True)

    part = "cargo"
    for x in (-.578, .905, 2.39):
        m.deck(part, LEATHER, (x, .088, -3.528), (.39, .176, 2.388))
    for i in range(5):
        m.deck(part, HONEY, (.918, .203, -4.51+i*.49), (3.687, .143, .48))
    for x in (-.193, 1.017):
        crate(m, part, x, .281, -4.004, 1.13, .883, 1.195)
    for x, z, size in ((-.43, -2.94, 1.18), (.311, -2.977, 1), (2.124, -4.14, 1.26),
                       (2.18, -3.397, .94)):
        sack(m, part, x, .274, z, size)

    at = np.array([1.34, .274, -2.804])
    m.oval(part, CORAL, at+Y*.325, (.399, .332, .324), .32, .69)
    m.disc(part, DEEP, at+Y*.663, Y, .176, .074, 12)
    m.pipe(part, CORAL, at+np.array([[.3, .18, 0], [.568, .197, 0], [.621, .45, 0],
                                     [.518, .61, 0], [.271, .56, 0]]), .075)
    m.pipe(part, CORAL, at+np.array([[-.295, .542, 0], [-.28, .803, 0], [-.193, .907, 0],
                                     [.174, .907, 0], [.28, .797, 0], [.294, .549, 0]]), .064)
    spout = unit(np.array([-.57, .76, 0]))
    m.add(part, CORAL, _turned([(.148, 0), (.08, .607), (.18, .71)], 12,
                                at+[-.19, .262, 0], spout))
    m.disc(part, SILVER, at+[-.19, .262, 0]+.721*spout, spout, .19, .105, 12)
    return m


def pad():
    m = Hopper("env_shuttle_pad")
    slate, repair, joint = "#44646A", "#537478", "#2E464E"
    mint = "#94E6C8"
    bumpers = (58, 135, 238, 315)

    def radial(a):
        return np.stack((np.cos(a), np.zeros_like(a), np.sin(a)), axis=-1)

    # A rolled cream lip over a darker foot. The inner return continues
    # under the plates so the channels between them have a solid floor.
    circle = radial(np.arange(128)*tau/128)
    # Give the shallow lip the shading of a much deeper roll.
    profile = [(8.54, 0, 100, RUBBER), (8.56, .025, 90, LEATHER),
               (8.50, .052, 73, SEAM), (8.39, .077, 52, CREAM),
               (8.27, .094, 25, CREAM), (8.16, .10, 0, CREAM),
               (7.45, .10, 0, CREAM), (7.34, .092, -27, PANEL),
               (7.27, .065, -60, joint), (7.24, .04, -65, None)]
    rows = [(r*circle+y*Y, cos(t*pi/180)*Y+sin(t*pi/180)*circle, color)
            for r, y, t, color in profile]
    for (p, n, color), (q, b, _) in zip(rows, rows[1:]):
        m.add("deck", color, (np.vstack([p, q]), np.vstack([n, b]), _strips(2, len(circle))))
    m.add("deck", joint, _turned([(7.24, .04), (0, .04)], len(circle)))

    def plate(inset, y):
        # Each end fillet is tangent to both the straight seam and the arc.
        corner = .32-inset
        a = asin(.38/6.88)
        arc = radial(np.linspace(a, pi/2-a, 33))
        return y*Y + np.vstack([
            .38*(X+Z) + corner*radial(np.linspace(pi, 1.5*pi, 6)),
            6.88*arc[0] + corner*radial(np.linspace(-pi/2, a, 6)),
            (7.2-inset)*arc[1:-1],
            6.88*arc[-1] + corner*radial(np.linspace(pi/2-a, pi, 6))])

    def fill(color, p):
        faces = [(0, i, i+1) for i in range(1, len(p)-1)]
        m.add("deck", color, (p, np.tile(Y, (len(p), 1)), faces))

    def stripe(color, angle, r, w, h, rounding, steps=1, skew=0):
        def project(u, v):
            return (r+v)[..., None]*radial(angle+(u+skew*v)/r)+.108*Y
        m.patch("deck", color, (w, h, rounding, 3, steps, 1), project)

    def fastener(at, slotted):
        m.add("deck", joint, _turned([(.20, .1), (.15, .108)], 20, at))
        head = at+.15*radial(np.arange(20)*tau/20)+.108*Y
        if slotted:
            fill(SILVER, head[1:10])
            fill(SILVER, head[11:])
            fill(joint, head[[19, 0, 1, 9, 10, 11]])
        else:
            fill(SILVER, head)

    for i in range(4):
        a = i*pi/2
        rot = np.array([radial(a), Y, radial(a+pi/2)])
        color = slate if i else repair
        rows = [plate(d, y)@rot for d, y in ((0, .04), (.017, .076), (.06, .098),
                                             (.12, .1), (.14, .1))]
        m.skin("deck", [(1, joint), (4, color)], rows, -1)
        fill(color, rows[-1])

        for angle in (a+.085, a+pi/2-.085):
            fastener(6.65*radial(angle), i == 0)
        if i == 0:
            fastener(.56*(X+Z), True)

        # Leave a gap for each arrowhead.
        stripe(CREAM, a+.97, 5.9, 6.26, .225, .11, 22)
        direction = a+.245
        # Two halves meet at the tip and share the same inside corner.
        bend = .68
        tip = np.linspace(0, bend, 4)
        cap = np.linspace(bend, bend+pi, 9)
        u = np.r_[0, .17*np.sin(tip), .58+.17*np.sin(cap)]
        v = np.r_[.17/cos(bend), -.17*np.cos(tip), .58*np.tan(bend)-.17*np.cos(cap)]
        for side in (-1, 1):
            fill(CREAM, (5.77+v)[:, None]*radial(direction)
                 + side*u[:, None]*radial(direction+pi/2)+.108*Y)

    for angle in range(0, 360, 15):
        if all(abs(angle-b) > 7 for b in bumpers):
            stripe(CORAL, angle*pi/180, 7.81, 1.12, .66, .235, 3, .46)

    # The inspector passed the crooked graduation.
    for i in range(-5, 6):
        a = (55+3.6*i)*pi/180
        if i == 0:
            stripe(CORAL, a, 6.56, .21, .74, .1, skew=.44)
        else:
            h = .33 if i % 2 else .68
            stripe(CREAM, a, 7.04-h/2, .18, h, .088)
    fill(mint, 6.34*radial(51*pi/180)+.19*radial(np.arange(20)*tau/20)+.108*Y)

    for x, slope in ((3.1, .09), (-2.9, -.36)):
        for dx, dz, length in ((.14, 2.17, .93), (.29, 2.44, .46)):
            u, v = outline(length, .16, .079).T
            fill("#8CA4A3", (x+dx+u)[:, None]*X+(dz+v+slope*u)[:, None]*Z+.108*Y)

    for angle in bumpers:
        at = 7.8*radial(angle*pi/180)
        m.add("deck", RUBBER, _turned([(.45, .09), (.46, .15), (.44, .214),
                                       (.39, .262), (.34, .278), (.30, .277)], 28, at))
        m.add("deck", "#207C79", _turned([(.30, .277), (.25, .274), (.225, .24)], 28, at))
        m.add("emit_pad", TEAL, _turned([(.25, .25), (.247, .295), (.212, .321),
                                         (.152, .332), (0, .334)], 24, at))
    return m


def drift():
    m = Hopper("env_shuttle_drift")

    def crescent(which, start, end, steps, size, waves):
        t = np.linspace(0, 1, steps+1)[:, None]
        angle = (start+(end-start)*t)*pi/180
        phase = waves*t*tau
        taper = np.sin(pi*t).clip(0)**.93
        inner = taper*size*(.87+.15*np.sin(phase+.4)+.08*np.sin(1.7*phase-.8))
        outer = taper*size*(.92+.09*np.sin(phase-.8)+.055*np.cos(1.5*phase))
        crest = taper**.68*(.85+.13*np.sin(phase)+.073*np.cos(1.7*phase))
        # Sweep an arched section across the band, down through the ground.
        # The high line meanders separately from the two rolled edges.
        u = np.linspace(-pi/2, pi/2, 19)
        width = np.where(u < 0, inner, outer)
        r = 8.4 + .15*taper*np.cos(phase)*np.cos(u)**2 + (.012+1.44*width)*np.sin(u)
        y = .055 + .365*crest/crest.max()*np.cos(u)**.68 - .10*np.maximum(0, np.sin(u))**3
        p = np.stack([r*np.cos(angle), y, r*np.sin(angle)], axis=-1)
        sheet(m, "drift_" + which, "#FAFAFA", p)

    crescent("a", 150, 222, 66, 1, 4.5)
    crescent("b", 254, 300, 44, .91, 3.5)
    crescent("c", 92, 118, 28, .73, 2.3)
    for degrees, r, y, size in ((157, 9.01, 0, .21), (160, 9.36, 0, .14),
                                (185, 7.17, .17, .22), (213, 9.08, 0, .24),
                                (265, 9.39, 0, .18), (286, 7.29, .11, .215),
                                (290, 7.45, .11, .135), (112, 9.13, 0, .20)):
        a = degrees*pi/180
        which = "c" if degrees < 120 else "a" if degrees < 230 else "b"
        m.oval("stones_" + which, "#CDCDCD", (r*cos(a), y, r*sin(a)),
               size*np.array([1, .79, .87]), .78, .84, (.26*cos(a), 1, .26*sin(a)))
    return m


# A common tilted frame above the windscreen. Positive side points towards
# the door. Sink the inside edge of each brim into the curved roof.
HAT_UP = unit(.29*X + Y - .094*Z)
SIDE = unit(np.cross(X+.55*Z, HAT_UP))
FRONT = np.cross(HAT_UP, SIDE)
CROWN = np.array([3.608, 3.883, .181])


def hat_at(front, height, side=0):
    return CROWN + front*FRONT + height*HAT_UP + side*SIDE


def bow_top(x, z):
    u = np.hypot(np.maximum(x-BOW, 0)/1.12, z)
    return np.interp(u, WIDTH[:10:-1], HEIGHT[:10:-1])


def brim(m, part, colors, profile, sides=36, shape=None):
    a = np.arange(sides)*tau/sides
    rows = []
    for r, h in profile:
        x, y, z = r*np.cos(a), np.full_like(a, h), -r*np.sin(a)
        if shape:
            x, y, z = shape(x, y, z, a, r, h)
        p = hat_at(x[:, None], y[:, None], z[:, None])
        if h < .19:
            # Flatten the lower edge against the elliptical sections of the bow.
            top = bow_top(p[:, 0], p[:, 2])
            p[:, 1] += np.clip((.19-h)/.23, 0, 1)*(top-p[:, 1]+y)
        rows.append(p)
    m.skin(part, colors, rows)


def hard_hat(m):
    part = "hat_phobos"
    yellow, amber = "#FFCF27", "#EA8C17"

    def peak(x, y, z, a, r, h):
        return x+.154*np.maximum(x, 0)**4, y, z

    brim(m, part, [(2, amber), (5, yellow), (6, amber), (12, yellow)],
         [(.64, -.13), (.86, -.035), (.966, .03), (.974, .103),
          (.914, .15), (.795, .157), (.758, .235), (.74, .354), (.702, .563),
          (.602, .723), (.435, .828), (.22, .88), (0, .9)], shape=peak)
    # Raised spine along the crown.
    rows = []
    for a in np.linspace(-1.42, 1.29, 15):
        x, z = outline(.267, .195, .068, 2).T
        normal = sin(a)*FRONT + cos(a)*HAT_UP
        rows.append(hat_at(.756*sin(a), .35+.615*cos(a)) + x[:, None]*SIDE + z[:, None]*normal)
    m.skin(part, "#FFDF63", rows, -1, ends=True)
    axis = unit(FRONT+.54*HAT_UP)
    at = hat_at(.735, .533)
    for color, profile in ((RUBBER, [(.222, -.18), (.282, -.058), (.284, .086), (.262, .13)]),
                           (SILVER, [(.262, .13), (.23, .158), (.205, .15), (.198, .128)])):
        m.add(part, color, _turned(profile, 24, at, axis))
    m.add("emit_hat_phobos", WARM, _turned([(.205, .13), (.188, .17), (.122, .202),
                                           (0, .216)], 24, at, axis))


def disguise(m):
    part = "hat_deimos"
    plum = "#613957"

    def pinch(x, y, z, a, r, h):
        if r > .73:
            y += .265*z*z-.089*x
        elif h > .4:
            z *= 1-.78*np.maximum(x, 0)
            y += .135*np.cos(2*a)*r
        return x, y, z

    brim(m, part, [(3, "#3C253F"), (6, plum), (9, CREAM), (14, plum), (16, "#422843")],
         [(.56, -.15), (.89, -.042), (1.07, .009), (1.11, .063),
          (1.08, .125), (.95, .151), (.713, .155), (.705, .204), (.678, .376),
          (.65, .392), (.625, .677), (.606, .824), (.552, .89), (.471, .902),
          (.385, .852), (.292, .731), (0, .686)], 44, pinch)
    # Fold the ribbon into a little bow at the side.
    out = unit(SIDE+.5*FRONT)
    across = np.cross(HAT_UP, out)
    for s in (-1, 1):
        m.oval(part, TRIM, hat_at(0, .276)+.69*out+.124*s*across,
               (.112, .156, .085), .64, axis=across+.27*s*HAT_UP)
    m.disc(part, GOLD, hat_at(0, .276)+.759*out, out, .082, .093)

    # Two swept curls fastened to the chin with one strip of masking tape.
    def chin(u, y, d):
        return bow(.756+u, y, d)

    for s in (-1, 1):
        path = [(0, 1.535, .055), (.103, 1.545, .154), (.241, 1.495, .145),
                (.362, 1.437, .105), (.491, 1.437, .079), (.567, 1.533, .055),
                (.562, 1.626, .042), (.514, 1.667, .032), (.471, 1.657, .01)]
        rows = []
        a = np.arange(12)*tau/12
        for (u, y, r), (du, dy) in zip(path, unit(np.gradient(np.array(path)[:, :2], axis=0))):
            rows.append(chin(s*(u-r*dy*np.cos(a)), y+r*du*np.cos(a), .149+r*np.sin(a)))
        m.skin(part, "#372436", rows, -s, ends=True)

    def tape(u, v):
        d = np.interp(v, [-.24, -.16, -.07, .04, .12, .24], [0, .254, .314, .314, .26, .047])
        return chin(u-.24*v, 1.575+v, d)

    m.patch(part, MILK, (.156, .48, .02, 2, 2, 12), tape, -1)


def saucepan(m):
    part = "hat_belt"
    copper, rim = "#CF683C", "#FFAC66"

    def dent(x, y, z, a, r, h):
        y -= .182*np.exp(-((x-.22)**2+(z+.18)**2)/.052)
        return x, y, z

    brim(m, part, [(2, LEATHER), (5, rim), (8, copper), (10, rim), (18, copper)],
         [(.64, -.16), (.825, -.057), (.9, .027), (.91, .114), (.86, .178),
          (.804, .182), (.777, .218), (.764, .651), (.752, .72), (.725, .777),
          (.661, .808), (.58, .82), (.49, .82), (.411, .82), (.345, .82),
          (.274, .82), (.2, .82), (.12, .82), (0, .82)], shape=dent)
    m.oval(part, "#697083", hat_at(.22, .786, -.18), (.177, .169, .202), .68, .72,
           axis=HAT_UP+.41*SIDE, lat=5, lon=8)

    axis = unit(SIDE+.29*HAT_UP+.083*FRONT)
    at = hat_at(0, .376, .702)
    for color, profile in ((LEATHER, [(.19, -.07), (.186, .104), (.116, .23), (.108, .396)]),
                           (rim, [(.121, .286), (.146, .32), (.146, .431), (.12, .454)]),
                           ("#914628", [(.114, .432), (.128, .62), (.175, 1.209),
                                       (.175, 1.322), (.122, 1.393), (0, 1.419)])):
        m.add(part, color, _turned(profile, 16, at, axis))
    peg = unit(HAT_UP-axis*np.dot(axis, HAT_UP))
    m.disc(part, GOLD, at+1.244*axis+.165*peg, peg, .086, .06)

    def strap_x(z):
        return 3.18-.37*(z-.88)

    rows = []
    for z in np.linspace(.88, 1.84, 14):
        x, h = outline(.212, .093, .038, 2).T
        x += strap_x(z)
        y = bow_top(x, z)
        rows.append(np.c_[x, y+h+.042, np.full_like(x, z)])
    m.skin(part, LEATHER, rows, ends=True)
    z = 1.655
    x = strap_x(z)
    m.disc(part, GOLD, (x, bow_top(x, z)+.103, z), (.12, 1, .91), .091, .083)


def bobble_hat(m):
    part = "hat_frostline"

    def ribs(x, y, z, a, r, h):
        k = 1+.022*np.cos(24*a) if h <= .338 else 1+.012*np.cos(12*a)
        return x*k, y, z*k

    brim(m, part, [(2, "#BA4131"), (6, CORAL), (9, MILK), (11, CORAL),
                   (13, MILK), (15, CORAL)],
         [(.61, -.18), (.848, -.051), (.941, .047), (.971, .166), (.946, .269),
          (.872, .332), (.805, .338), (.811, .394), (.793, .464), (.755, .529),
          (.716, .623), (.659, .68), (.563, .762), (.434, .824), (.27, .872), (0, .9)],
         96, ribs)
    at = hat_at(-.13, 1.035, -.135)
    m.oval(part, MILK, at, (.296, .278, .29), .85)
    for i in range(9):
        a = tau*i/9
        p = at+.223*(cos(a)*SIDE+sin(a)*FRONT)+.105*(-1)**i*HAT_UP
        m.oval(part, MILK, p, (.133, .147, .137), .9, lat=5, lon=8)
    for a, length in ((-.012, .501), (.388, .401)):
        at = hat_at(.966*cos(a), .147, .966*sin(a))
        m.add(part, "#8DE7FF", _turned([(.109, 0), (.114, .092), (.059, length*.76),
                                         (.028, length), (0, length+.012)], 10, at, .54*FRONT-Y))


def sun_hat(m):
    part = "hat_farm"
    straw, wheat = "#FCC365", "#FFE598"

    def bite(x, y, z, a, r, h):
        if r > .72:
            # Three overlapping scallops interrupt the rolled straw edge.
            cut = np.maximum.reduce([np.sqrt(np.maximum(0, radius**2-(a-t)**2))
                                     for t, radius in ((.61, .198), (.885, .266), (1.195, .173))])
            k = 1-cut*np.clip((r-.72)/.32, 0, 1)
            return x*k, y+.062*np.sin(3*a)*r, z*k
        return x, y, z

    brim(m, part, [(3, HONEY), (5, wheat), (7, straw), (10, DEEP),
                   (12, straw), (13, wheat), (15, straw)],
         [(.555, -.143), (.921, -.03), (1.067, .017), (1.115, .062), (1.095, .109),
          (1.035, .121), (.858, .125), (.649, .16), (.658, .229), (.642, .398),
          (.618, .425), (.605, .508), (.546, .596), (.438, .661), (.282, .698),
          (0, .714)], 64, bite)
    root = hat_at(0, .665)
    m.pipe(part, DEEP, [root, root+.21*Y, root+.326*Y+.077*SIDE], .048)
    for s, color in ((1, "#76B739"), (-1, "#A1D744")):
        axis = unit(s*SIDE+(.71+.265*s)*Y)
        m.oval(part, color, root+.226*Y+.213*axis, (.138, .27, .112),
               .91, axis=axis, lat=8, lon=12)


def hats():
    m = Hopper("env_shuttle_hats")
    for build in (hard_hat, disguise, saucepan, bobble_hat, sun_hat):
        build(m)
    return m


def shuttle():
    m = Hopper("env_shuttle")
    for build in (body, panels, canopy, eyes, doorway, landing_gear, fins_and_engines, level, pantry, stickers):
        build(m)
    return m


if __name__ == "__main__":
    folder = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (shuttle(), hats(), dock(), pad(), drift()):
        path = folder / (model.name + ".glb")
        model.write_glb(path)
        total = 0
        for name, colors in model.parts.items():
            chunks = [c for group in colors.values() for c in group]
            pts = np.concatenate([p for p, _, _ in chunks])
            tris = sum(len(f) for _, _, f in chunks)
            total += tris
            print(name, tris, pts.min(0).round(3), pts.max(0).round(3))
        print(path.name, total, "triangles,", path.stat().st_size, "bytes")
