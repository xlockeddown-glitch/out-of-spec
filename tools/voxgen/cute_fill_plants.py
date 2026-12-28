"""Non-interactive garden furniture and ground cover. Metres, Y up, +Z front."""
from __future__ import annotations

from math import cos, radians, sin, tau

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, sphere, superquadric, tube
from cute_structures import PORTHOLE
from cute_nature import (
    CLAY, CREAM, DEEP_TEAL, HONEY, ORANGE, ROCK, ROCK_LIGHT, SAGE, SAGE_DARK,
    SAGE_LIGHT, SAND, SOIL_DARK, TEAL, TEAL_DARK_LIGHT, WILT, WILT_DARK,
)


def _strips(rows, sides):
    """Join successive closed rings. MeshModel drops collapsed triangles at poles."""
    faces = []
    for i in range(rows - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            faces.extend(((a, b, b + sides), (a, b + sides, a + sides)))
    return faces


def _turned(profile, sides, origin=(0, 0, 0), axis=(0, 1, 0)):
    """Turn a rounded (radius, height) outline, bottom up and back down inside."""
    rot = rotation_to(axis)
    points, normals = [], []
    for (r, y), (dr, dy) in zip(profile, np.gradient(profile, axis=0)):
        for j in range(sides):
            a = tau * j / sides
            points.append((r * cos(a), y, r * sin(a)))
            normals.append((dy * cos(a), -dr, dy * sin(a)) if r else (0, -dr, 0))
    normals = normals @ rot.T
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    return points @ rot.T + origin, normals, _strips(len(profile), sides)


class Garden(MeshModel):
    def paint(self, color, shape):
        self.add("garden", color, shape)

    def oval(self, color, center, radii, profile=1, section=1, lat=6, lon=12, axis=(0, 1, 0)):
        rot = rotation_to(axis)
        pos, normals, faces = superquadric(center, radii, profile, section, rot, lat, lon)
        # Small exponents magnify trig roundoff at poles and seams. Close
        # them exactly so MeshModel culls slivers before float32 export.
        for values in (pos, normals):
            values[lon::lon+1] = values[::lon+1]
        for row, sign in ((slice(0, lon+1), -1), (slice(-lon-1, None), 1)):
            normals[row] = sign * rot[:, 1]
            pos[row] = center + radii[1] * normals[row]
        self.paint(color, (pos, normals, faces))

    def stem(self, color, points, radius, sides):
        # Both ends are buried. Cut the root level with the soil.
        pos, normals, faces = tube(points, radius, sides)[0]
        pos[:sides+1, 1] = 0
        self.paint(color, (pos, normals, faces))

    def leaf(self, color, root, angle, reach, rise, width, depth, arch=0, sides=5, steps=4, taper=0):
        """Sweep a plump blade out from the root. Width is across the fan."""
        a = radians(angle)
        out = np.array([cos(a), 0, sin(a)])
        across = np.array([-sin(a), 0, cos(a)])
        up = np.array([0., 1., 0.])
        points, normals = [], []
        for i in range(steps + 1):
            t = (1 - cos(i * tau / (2 * steps))) / 2
            center = root + reach * t * out + (rise * t + 4 * arch * t * (1-t)) * up
            tangent = reach * out + (rise + 4 * arch * (1 - 2*t)) * up
            length = np.linalg.norm(tangent)
            tangent /= length
            face = np.cross(across, tangent)
            factor = 1 - taper * (2*t - 1)
            size = 2 * (t * (1-t)) ** .5 * factor
            # Negative derivative of half the squared section scale.
            slope = 2 * factor * ((2*t - 1) * factor + 4*t*(1-t)*taper)
            for j in range(sides):
                b = tau * j / sides
                edge = width * cos(b) * across + depth * sin(b) * face
                points.append(center + size * edge)
                normal = size * (cos(b) * across / width + sin(b) * face / depth)
                normal += slope * tangent / length
                normals.append(normal / np.linalg.norm(normal))
        self.paint(color, (points, normals, _strips(steps + 1, sides)))

    def finish(self):
        lo, hi = self.bounds()
        self.offset = (-(lo[0]+hi[0])/2, -lo[1], -(lo[2]+hi[2])/2)
        return self


def planter():
    s = Garden("cute_fill_planter")
    s.oval(CLAY, (0, .17, 0), (.856, .17, .406), .45, .38, 8, 24)
    s.oval(CREAM, (0, .31, 0), (.9, .068, .45), .56, .36, 8, 24)
    s.oval(SOIL_DARK, (0, .355, 0), (.79, .044, .34), .7, .44, 6, 24)
    for x, z, angle, scale in ((-.56, .04, 30, .93), (-.25, -.11, 93, 1),
                               (.08, .09, 48, .8), (.45, -.05, 15, 1.07)):
        for i, color in enumerate((SAGE, SAGE_DARK, SAGE_LIGHT)):
            s.leaf(color, (x, .37, z), angle + 120*i, (.19-.03*i)*scale,
                   (.13+.045*i)*scale, .081*scale, .045*scale, .04, 8, 6)
    return s.finish()


def watering_can():
    s = Garden("cute_fill_watering_can")
    s.paint(TEAL_DARK_LIGHT, _turned([
        (0, 0), (.115, 0), (.147, .012), (.16, .046), (.16, .20),
        (.149, .26), (.117, .29), (.102, .286), (.10, .245), (0, .245)], 20))
    s.oval(DEEP_TEAL, (0, .249, 0), (.101, .01, .101), .6, lat=4, lon=16)
    s.oval(CREAM, (0, .06, 0), (.167, .032, .167), .45, lat=4, lon=20)
    # Build the arch in YZ so tube's reference stays perpendicular to its tangents.
    arc = [(0, .235 + .23*sin(a), .127*cos(a)) for a in np.linspace(0, np.pi, 15)]
    s.paint(CREAM, tube(arc, .029, 8))
    # Lay the loop flat so tube's Y reference is perpendicular to every
    # tangent, then turn it upright once the cross-sections are complete.
    back = [(-.118 - .132*sin(a), 0, .155 + .09*cos(a)) for a in np.linspace(0, np.pi, 13)]
    turn = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]])
    for p, n, faces in tube(back, .027, 8):
        s.paint(TEAL_DARK_LIGHT, (p @ turn, n @ turn, faces))
    axis = (.78, .625, 0)
    s.paint(TEAL_DARK_LIGHT, _turned([(0, 0), (.067, 0), (.065, .02), (.034, .24), (.032, .26), (0, .26)],
                                     12, (.08, .09, 0), axis))
    s.paint(ORANGE, _turned([(0, .229), (.035, .23), (.073, .275), (.075, .294),
                             (.067, .304), (0, .304)], 16, (.08, .09, 0), axis))
    s.oval(CREAM, (.318, .281, 0), (.061, .012, .061), axis=axis)
    for i in range(5):
        a = tau*i/5
        center = (.318, .281, 0) + rotation_to(axis) @ [.036*cos(a), .011, .036*sin(a)]
        s.paint(DEEP_TEAL, sphere(center, .009, lat=3, lon=6))
    return s.finish()


def low_fence():
    s = Garden("cute_fill_low_fence")
    for y in (.135, .347):
        s.oval(SAND, (0, y, -.044), (.78, .048, .032), .42, .36, 6, 16)
    for i in range(-3, 4):
        end = abs(i) == 3
        h = .49 if end else .425 + .024*abs(i)
        s.oval(CREAM, (i*.233, h/2, .014), (.101 if end else .078, h/2,
               .062 if end else .043), .47, .52, 8, 16)
        if end:
            s.oval(SAGE, (i*.233, .48, .014), (.106, .073, .068), .67, .6)
    return s.finish()


def field_bay() -> Garden:
    s = Garden("cute_field_bay")
    for y in (.32, .72):
        s.oval(CREAM, (0, y, 0), (1, .103, .083), .37, .32, 6, 16)
    return s


def field_post() -> Garden:
    s = Garden("cute_field_post")
    s.oval(SAND, (0, .455, 0), (.143, .465, .143), .26, .42, 8, 12)
    s.oval(SOIL_DARK, (0, .095, 0), (.152, .105, .152), .35, .43)
    s.oval(TEAL, (0, .902, 0), (.165, .102, .165), .65, .55)
    for side in (-1, 1):
        for y in (.32, .72):
            s.oval(SOIL_DARK, (0, y, side*.141), (.043, .043, .019))
    return s


def field_gate() -> Garden:
    s = Garden("cute_field_gate")
    # A braced leaf folded back against the rails. A honey-colored lantern on the hinge post.
    for y in (.21, .52, .83):
        s.oval(TEAL, (0, y, 0), (1.18, .087, .06), .35, .32)
    for x in (-1.11, 1.11):
        s.oval(DEEP_TEAL, (x, .52, .04), (.082, .39, .071), .4, .37)
    s.oval(SAGE_LIGHT, (0, .52, .07), (.065, 1.13, .044), .35, .38, axis=(2.2, .62, 0))
    for y in (.24, .8):
        s.oval(HONEY, (1.13, y, -.07), (.088, .055, .17), .44, .55)
    for y, radius, color in ((1.31, .15, DEEP_TEAL), (1.48, .128, HONEY), (1.64, .17, TEAL)):
        s.oval(color, (1.13, y, -.24), (radius, .15 if color == HONEY else .06, radius), .62, .63)
    s.oval(DEEP_TEAL, (1.13, 1.72, -.24), (.058, .06, .058))
    return s


def bird_bath():
    s = Garden("cute_fill_bird_bath")
    s.paint(ROCK_LIGHT, _turned([
        (0, 0), (.22, 0), (.26, .025), (.26, .068), (.23, .103),
        (.157, .139), (.115, .225), (.105, .393), (.135, .49),
        (.21, .563), (0, .563)], 20))
    s.paint(SAND, _turned([(0, .51), (.15, .51), (.27, .56), (.354, .635),
                           (.392, .711), (.4, .75), (.386, .785), (.36, .8),
                           (.335, .787), (.32, .755), (.3, .69), (0, .69)], 32))
    s.paint(TEAL, _turned([(0, .709), (.32, .726), (.326, .747),
                          (.307, .752), (0, .752)], 32))
    # A still pool with two broad, pale reflections at the far side.
    s.oval(PORTHOLE, (-.192, .752, -.096), (.034, .004, .079), lat=4)
    s.oval(PORTHOLE, (-.119, .752, -.188), (.030, .004, .023), lat=4)
    s.oval(SAND, (0, .145, 0), (.185, .045, .185), .65, lon=20)
    s.oval(ROCK, (.19, .747, -.112), (.091, .065, .071), .88)
    return s.finish()


def grass_a():
    s = Garden("cute_fill_grass_a")
    for i, (a, reach, rise) in enumerate(((8, .21, .14), (61, .22, .2), (112, .23, .115),
            (163, .23, .18), (227, .20, .155), (285, .23, .165), (39, .086, .32),
            (145, .112, .267), (248, .108, .35))):
        s.leaf((SAGE_DARK, SAGE, WILT, SAGE)[i % 4], (0, 0, 0), a, reach, rise,
               .044, .021, .069, sides=4, steps=5, taper=.38)
    return s.finish()


def grass_b():
    s = Garden("cute_fill_grass_b")
    for x, z, scale, skew in ((-.13, -.09, 1, 0), (.13, .111, .84, 20),
                              (-.103, .164, .57, -34)):
        for a, reach, rise, color in ((8, .2, .123, SAGE),
                                     (178, .183, .141, SAGE_DARK), (265, .208, .155, WILT),
                                     (47, .07, .28, SAGE_LIGHT)):
            s.leaf(color, (x, 0, z), a+skew, reach*scale, rise*scale,
                   .041*scale, .021*scale, .063*scale, sides=4, steps=4, taper=.38)
    return s.finish()


def _flowers(s, heads):
    for x, y, z in heads:
        s.stem(SAGE_DARK, [(x*.16, 0, z*.16), (x, y, z)], .017, 5)
    for i, a in enumerate((7, 86, 182, 277)):
        s.leaf((SAGE, SAGE_DARK)[i % 2], (0, 0, 0), a, .2, .085,
               .062, .032, .054, sides=4, steps=4, taper=.23)


def flower_a():
    s = Garden("cute_fill_flower_a")
    heads = [(-.09, .294, .05), (.09, .214, -.046)]
    _flowers(s, heads)
    for x, y, z in heads:
        for i in range(5):
            a = tau*i/5 + x*5
            s.leaf(CREAM, (x, y, z), np.degrees(a), .118, .018, .044, .026,
                   sides=4, steps=3)
        s.oval(HONEY, (x, y+.024, z), (.046, .03, .046), lat=2, lon=6)
    return s.finish()


def flower_b():
    s = Garden("cute_fill_flower_b")
    heads = [(-.078, .235, .057), (.075, .17, -.069)]
    _flowers(s, heads)
    for x, y, z in heads:
        axis = (x*3, 1, .34)
        s.paint(ORANGE, _turned([(0, -.023), (.061, 0), (.075, .086), (.103, .131),
                                 (.079, .134), (.054, .078), (0, .054)], 8, (x, y, z), axis))
        s.oval(HONEY, np.array((x, y, z)) + rotation_to(axis)[:, 1]*.082,
               (.054, .036, .054), lat=2, lon=6, axis=axis)
    return s.finish()


def succulent():
    s = Garden("cute_fill_succulent")
    for count, angle, y, radius, h, w, color in (
            (6, 9, 0, .20, .069, .074, SAGE_DARK),
            (4, 35, .023, .133, .125, .067, SAGE),
            (2, 80, .041, .065, .15, .046, SAGE_LIGHT)):
        for i in range(count):
            s.leaf(color, (0, y, 0), angle + i*360/count, radius, h, w, .036,
                   -.016, sides=4, steps=4, taper=-.24)
    return s.finish()


def pebbles_a():
    s = Garden("cute_fill_pebbles_a")
    for x, z, rx, h, rz, color in (
            (-.147, -.065, .198, .14, .132, WILT_DARK),
            (.157, .056, .135, .10, .102, ROCK_LIGHT),
            (-.076, .195, .113, .071, .076, SAND),
            (.265, -.175, .083, .064, .093, WILT)):
        s.oval(color, (x, h/2, z), (rx, h/2, rz), .82, .88, 5, 9)
    return s.finish()


def pebbles_b():
    s = Garden("cute_fill_pebbles_b")
    for x, z, rx, h, rz, color in (
            (-.066, -.058, .188, .20, .142, ROCK_LIGHT),
            (.14, .081, .11, .112, .111, ROCK),
            (-.143, .134, .076, .071, .061, WILT_DARK)):
        s.oval(color, (x, h/2, z), (rx, h/2, rz), .73, .91, 6, 10)
    return s.finish()


def fern():
    s = Garden("cute_fill_fern")
    # Two opposing pairs of leaflets and a tip on each arched stem.
    for angle, reach, rise, arch, color in (
            (3, .358, .103, .16, SAGE_DARK), (85, .345, .16, .185, SAGE),
            (171, .35, .117, .14, SAGE_DARK), (259, .35, .185, .18, SAGE),
            (118, .216, .397, .146, SAGE_LIGHT)):
        a = radians(angle)
        out = np.array([cos(a), 0, sin(a)])
        across = np.array([-sin(a), 0, cos(a)])
        up = np.array([0., 1., 0.])

        def along(t):
            return reach*t*out + (rise*t + 4*arch*t*(1-t))*up

        # Keep the stem ends inside the ground and terminal leaflet. The
        # uncapped tube and five leaves together use 12 + 4*10 + 8 triangles.
        joint, tip = along(.32), along(.74)
        s.stem(color, [along(0), joint, tip], .021, 3)
        for t, side in ((.32, 1), (.32, -1), (.56, -1), (.56, 1), (.74, 0)):
            start = joint + (tip-joint)*((t-.32)/(.74-.32))
            end = along(t+.26) + .109*side*across
            axis = end - start
            axis /= np.linalg.norm(axis)
            normal = np.cross(across, axis)
            normal /= np.linalg.norm(normal)
            rot = np.column_stack((axis, normal, np.cross(axis, normal)))
            radii = (np.linalg.norm(end-start)*.62, .025, .049)
            s.paint(color, superquadric((start+end)/2, radii, rot=rot, lat=2, lon=5 if side else 4))
    return s.finish()


PLANTS = {
    "cute_field_bay": field_bay,
    "cute_field_post": field_post,
    "cute_field_gate": field_gate,
    "cute_fill_planter": planter,
    "cute_fill_watering_can": watering_can,
    "cute_fill_low_fence": low_fence,
    "cute_fill_bird_bath": bird_bath,
    "cute_fill_grass_a": grass_a,
    "cute_fill_grass_b": grass_b,
    "cute_fill_flower_a": flower_a,
    "cute_fill_flower_b": flower_b,
    "cute_fill_succulent": succulent,
    "cute_fill_pebbles_a": pebbles_a,
    "cute_fill_pebbles_b": pebbles_b,
    "cute_fill_fern": fern,
}
