"""Rounded map furniture and salvage. Metres, Y up, front towards +Z."""
from math import cos, pi, sin, tau

import numpy as np

from cute_mesh_glb import MeshModel, rotation_to, sphere, superquadric, tube
from cute_nature import (CLAY, CREAM, DEEP_TEAL, HONEY, ICE, INK, ORANGE, ROCK_SHADOW,
                         SAGE, SAGE_DARK, SAGE_LIGHT, SAND, SOIL_DARK, TEAL,
                         TEAL_DARK_LIGHT)


class Prop(MeshModel):
    def __init__(self, name):
        super().__init__("cute_fill_" + name)

    def body(self, color, center, radii, profile=.36, section=.42, rot=None, lat=5, lon=12):
        self.add("prop", color, superquadric(center, radii, profile, section, rot, lat, lon))

    def bead(self, color, center, radius):
        self.add("prop", color, sphere(center, radius, lat=5, lon=10))

    def rod(self, color, radius, points, sides=8, caps=False):
        # Omit the hemispheres when both ends meet another solid.
        shapes = tube(points, radius, sides)
        self.add("prop", color, shapes if caps else shapes[0])

    def handle(self, color, radius, points):
        # Keep the tube reference axis perpendicular to an upright arch.
        p, n, i = tube(np.asarray(points)[:, [0, 2, 1]], radius, 8)[0]
        self.add("prop", color, (p[:, [0, 2, 1]], n[:, [0, 2, 1]], i))

    def disc(self, color, center, radius, half, axis=(0, 1, 0), lon=12):
        self.body(color, center, (radius, half, radius), .33, 1, rotation_to(axis), 4, lon)

    def patch(self, color, rows, reverse=False, lined=False):
        """Smooth a grid of cloth or curved metal, optionally lining the back."""
        p = np.array(rows)
        u, v = np.gradient(p, axis=(0, 1))
        n = np.cross(u, v)
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        if reverse:
            n *= -1
        w = p.shape[1]
        a = np.arange(p.shape[0]*w).reshape(-1, w)[:-1, :-1].ravel()
        idx = np.vstack((np.stack((a, a+1, a+w+1), 1), np.stack((a, a+w+1, a+w), 1)))
        for sign in ((1, -1) if lined else (1,)):
            self.add("prop", color, (p.reshape(-1, 3), sign*n.reshape(-1, 3), idx))

    def grounded(self):
        lo, hi = self.bounds()
        self.offset = (-(lo[0]+hi[0])/2, -lo[1], -(lo[2]+hi[2])/2)
        return self


def picnic_table():
    s = Prop("picnic_table")
    for z in (-.236, 0, .236):
        s.body(CREAM, (0, .735, z), (.95, .066, .113), lat=6, lon=16)
    for side in (-1, 1):
        s.body(SAGE, (0, .404, side*.663), (.946, .063, .152))
        x = side*.62
        s.body(CLAY, (x, .315, 0), (.071, .065, .765))
        s.body(CLAY, (x, .65, 0), (.074, .056, .34))
        for d in (-1, 1):
            s.rod(SOIL_DARK, .067, [(x, .067, d*.51), (x, .65, d*.17)], caps=True)
            s.disc(HONEY, (x+side*.07, .315, d*.36), .048, .022, (1, 0, 0), 8)
    s.rod(CLAY, .066, [(-.62, .31, 0), (.62, .31, 0)])
    return s.grounded()


def picnic_blanket():
    s = Prop("picnic_blanket")

    def fold(x, z):
        return .048 + .018*sin(11*x+4*z) + .012*cos(15*z-3*x) + .009*sin(19*x-6*z)

    # A continuous woven surface with shared samples across the checks.
    for i in range(6):
        for j in range(5):
            rows = []
            for z in np.linspace(-.75+.3*j, -.45+.3*j, 4):
                row = []
                for x in np.linspace(-.9+.3*i, -.6+.3*i, 3):
                    corner = max(0, (abs(x)+abs(z)-1.54)*.52)
                    row.append((x*(1-corner)+.017*sin(8*z), fold(x, z), z*(1-corner)+.015*cos(9*x)))
                rows.append(row)
            s.patch(((CREAM, SAND), (SAND, CLAY))[i%2][j%2], rows, lined=True)
    s.body(SOIL_DARK, (-.47, .152, -.27), (.277, .132, .2))
    s.body(CLAY, (-.47, .192, -.27), (.287, .078, .21))
    s.body(HONEY, (-.47, .277, -.27), (.292, .043, .216))
    s.body(SOIL_DARK, (-.47, .309, -.27), (.24, .018, .166))
    s.rod(SAND, .031, [(-.47, .283+.174*sin(t), -.27+.185*cos(t))
                       for t in np.linspace(0, pi, 9)])
    for x, z, color in ((.42, -.32, DEEP_TEAL), (-.39, .29, SAGE_DARK)):
        s.disc(color, (x, .134, z), .112, .109)
        s.disc(CREAM, (x, .236, z), .113, .015)
        s.disc(SOIL_DARK, (x, .249, z), .087, .009)
        s.handle(color, .025, [(x+.09+.082*sin(t), .15+.058*cos(t), z)
                                for t in np.linspace(0, pi, 7)])
    s.disc(DEEP_TEAL, (.26, .09, .23), .242, .033, lon=16)
    s.disc(ICE, (.26, .113, .23), .213, .021, lon=16)
    return s.grounded()


def parasol():
    s = Prop("parasol")
    s.disc(DEEP_TEAL, (0, .057, 0), .244, .057, lon=16)
    s.disc(SAGE, (0, .117, 0), .168, .071)
    s.rod(SOIL_DARK, .046, [(0, .12, 0), (0, 1.88, 0)], 10)
    tilt = rotation_to((-.19, 1, .12))
    for k in range(10):
        rows = []
        for r, y in ((.039, .07), (.32, .029), (.614, -.087), (.825, -.26),
                     (.848, -.334), (.844, -.40)):
            row = []
            for f in np.linspace(0, 1, 7):
                a = tau*(k+f)/10
                fullness = sin(pi*f)
                h = y + (.032*r if y > -.3 else -.093 if y < -.38 else -.02)*fullness
                row.append(tilt @ (r*cos(a), h, r*sin(a)) + (0, 1.86, 0))
            rows.append(row)
        s.patch((CLAY, CREAM)[k%2], rows, lined=True)
    s.bead(HONEY, (0, 1.936, 0), .079)
    return s.grounded()


def lathe(s, center, axis, profile, sides=16):
    """Turn a (radius, axial distance, colour to next sample) profile around an axis."""
    rot = rotation_to(axis)
    angles = np.linspace(0, tau, sides+1)
    rings = [np.array([(r*cos(a), h, r*sin(a)) for a in angles]) @ rot.T + center
             for r, h, _ in profile]
    # Share normals along each run of paint, retaining crisp lips on colour changes.
    start = 0
    for j in range(1, len(profile)):
        color = profile[j-1][2]
        if profile[j][2] != color:
            s.patch(color, rings[start:j+1], reverse=True)
            start = j


def wheel(s, center, axis, radius, loose=False):
    center = np.array(center)
    axis = np.array(axis, dtype=float)
    axis /= np.linalg.norm(axis)
    tread = [(.50, .29), (.68, .37), (.9, .33), (1, .19), (1, -.19), (.9, -.33), (.5, -.3)]
    profile = [(r*radius, h*radius, INK if i < len(tread)-1 else None)
               for i, (r, h) in enumerate(tread)]
    lathe(s, center, axis, profile, 20 if loose else 16)
    s.disc(SAND, center, radius*.573, radius*.32, axis, 16)
    s.disc(DEEP_TEAL, center+axis*.31*radius, radius*.41, radius*.064, axis)
    s.disc(ORANGE, center+axis*.385*radius, radius*.207, radius*.08, axis)
    if loose:
        rot = rotation_to(axis)
        for a in np.arange(12)*tau/12:
            radial = rot @ (cos(a), 0, sin(a))
            s.body(ROCK_SHADOW, center+radius*.96*radial, (.052, .037, .108),
                   .5, .5, np.column_stack((np.cross(radial, axis), radial, axis)), 4, 8)


def rover_wheel():
    s = Prop("rover_wheel")
    wheel(s, (0, 0, 0), (.14, 1, -.36), .386, True)
    return s.grounded()


def rover_wreck():
    s = Prop("rover_wreck")
    # The right front suspension has collapsed. Keep the detached wheel on the ground.
    tilt = rotation_to((.147, 1, .22))

    def chassis(color, xyz, radii, profile=.39, section=.45, rot=None):
        s.body(color, tilt @ xyz + (0, .494, 0), radii, profile, section,
               tilt if rot is None else tilt @ rot)

    chassis(DEEP_TEAL, (0, -.108, 0), (.518, .18, .83))
    chassis(CLAY, (0, .047, 0), (.57, .2, .913))
    chassis(CREAM, (0, .19, 0), (.587, .103, .896))
    chassis(ORANGE, (0, .335, -.34), (.527, .192, .505))
    chassis(DEEP_TEAL, (0, .516, -.34), (.503, .395, .471), .67, .63)
    chassis(CREAM, (0, .802, -.37), (.478, .138, .418), .54, .64)
    for side in (-1, 1):
        chassis(CREAM, (side*.477, .554, -.51), (.042, .225, .048))
        chassis(HONEY, (side*.362, .083, .876), (.118, .086, .069), .62)
        wheel(s, (side*.593, .374, -.56), (side, 0, 0), .374)
    wheel(s, (-.616, .328, .606), (-1, 0, 0), .328)
    chassis(INK, (.559, -.044, .601), (.063, .183, .207), .92, .85)
    chassis(SAND, (.626, -.044, .601), (.073, .099, .1), .91, .97)
    wheel(s, (1.423, .163, .564), (.12, 1, .09), .354, True)
    chassis(INK, (0, .297, .542), (.453, .068, .353))
    bonnet = rotation_to((0, .18, .98))
    chassis(ORANGE, (0, .644, .228), (.501, .065, .386), rot=bonnet)
    chassis(SOIL_DARK, (0, .655, .29), (.392, .023, .28), rot=bonnet)
    for x in (-.191, .191):
        chassis(CLAY, (x, .655, .315), (.041, .022, .235), rot=bonnet)
    chassis(DEEP_TEAL, (0, .077, .9), (.201, .086, .05))
    chassis(SAND, (0, .018, -.909), (.497, .063, .077))
    for x, y, z, r in [(.18, .869, -.687, .15), (.263, .911, -.541, .14),
                       (.378, .883, -.455, .117), (.061, .371, .651, .26),
                       (.242, .314, .791, .149), (.37, .353, .552, .161)]:
        chassis(SAGE_DARK, (x, y, z), (r, r*.55, r), 1, 1)
    for d, color in [((.013, .655, .09), SAGE_LIGHT), ((.056, .272, .338), SAGE),
                     ((.32, .323, -.095), SAGE), ((-.294, .452, .14), SAGE_DARK)]:
        chassis(color, np.array((0, .377, .604))+np.array(d)*.47,
                (.111, np.linalg.norm(d)*.56, .083), 1, 1, rotation_to(d))
    return s.grounded()


def toolbox():
    s = Prop("toolbox")
    s.body(CLAY, (0, .103, .04), (.299, .103, .159))
    s.body(ORANGE, (0, .171, .04), (.303, .045, .164))
    s.body(INK, (0, .202, .04), (.265, .022, .128))
    s.body(HONEY, (0, .146, .198), (.056, .041, .019))
    lid = rotation_to((0, 1, .25))
    s.body(ORANGE, (0, .276, -.15), (.299, .143, .034), rot=lid)
    s.body(SOIL_DARK, (0, .282, -.118), (.251, .108, .014), rot=lid)
    s.handle(DEEP_TEAL, .025, [(-.098, .35, -.176), (-.095, .405, -.19),
                            (.095, .405, -.19), (.098, .35, -.176)])
    s.rod(ICE, .032, [(-.15, .216, .099), (.144, .306, .038)])
    s.disc(ICE, (-.18, .22, .101), .063, .028)
    s.disc(DEEP_TEAL, (-.18, .245, .101), .031, .007)
    s.rod(ICE, .033, [(.224, .34, -.04), (.142, .317, -.03), (.107, .305, .031),
                      (.152, .313, .092), (.239, .334, .08)], caps=True)
    return s.grounded()


PIPE_Y = .35


def flange(s, mouth, axis):
    # From the recessed bore around the rolled rim and back to the clay barrel.
    lathe(s, mouth, axis, [(.155, -.151, INK), (.155, -.043, DEEP_TEAL),
                            (.17, -.012, SAND), (.187, 0, SAND), (.253, 0, SAND),
                            (.28, -.016, CLAY), (.29, -.039, CLAY), (.29, -.112, CLAY),
                            (.267, -.138, SOIL_DARK), (.214, -.14, None)], 20)


def foot(s, x, z):
    s.body(DEEP_TEAL, (x, .089, z), (.113, .089, .232))
    s.body(TEAL_DARK_LIGHT, (x, .143, z), (.098, .05, .187))


def straight(s, length):
    inner = length/2-.122
    s.rod(CLAY, .218, [(-inner, PIPE_Y, 0), (inner, PIPE_Y, 0)], 20)
    bore = length/2-.151
    p, n, i = tube([(-bore, PIPE_Y, 0), (bore, PIPE_Y, 0)], .155, 20)[0]
    s.add("prop", INK, (p, -n, i))
    for d in (-1, 1):
        flange(s, (d*length/2, PIPE_Y, 0), (d, 0, 0))
        foot(s, d*length*.286, 0)


def pipe_straight():
    s = Prop("pipe_straight")
    straight(s, 2)
    return s.grounded()


def pipe_elbow():
    s = Prop("pipe_elbow")
    flange(s, (-.45, PIPE_Y, -.16), (-1, 0, 0))
    flange(s, (.16, PIPE_Y, .45), (0, 0, 1))
    bend = [(-.29+.45*sin(a), PIPE_Y, .29-.45*cos(a)) for a in np.linspace(0, pi/2, 10)]
    s.rod(CLAY, .218, [(-.328, PIPE_Y, -.16)] + bend + [(.16, PIPE_Y, .328)], 20)
    p, n, i = tube([(-.299, PIPE_Y, -.16)] + bend + [(.16, PIPE_Y, .299)], .155, 20)[0]
    s.add("prop", INK, (p, -n, i))
    foot(s, .028, -.028)
    return s.grounded()


def pipe_valve():
    s = Prop("pipe_valve")
    straight(s, 1.2)
    s.disc(SOIL_DARK, (0, .534, 0), .183, .109)
    s.disc(SAND, (0, .625, 0), .19, .049)
    s.disc(DEEP_TEAL, (0, .796, 0), .076, .164)
    # Pad by one sample at each end for a continuous tangent at the seam.
    loop = [(.264*cos(a), .965, .264*sin(a)) for a in np.arange(-1, 22)*tau/20]
    p, n, i = tube(loop, .052, 10)[0]
    s.add("prop", ORANGE, (p, n, i[20:-20]))
    for a in (0, pi/2):
        s.rod(ORANGE, .036, [(d*cos(a), .965, d*sin(a)) for d in (-.266, .266)])
    s.disc(HONEY, (0, .98, 0), .09, .072)
    return s.grounded()


def bench_telescope():
    s = Prop("bench_telescope")
    for z in (.238, .457):
        s.body(SAND, (-.485, .429, z), (.525, .062, .104))
    for x in (-.859, -.104):
        s.body(SOIL_DARK, (x, .193, .347), (.066, .193, .192))
        s.rod(SOIL_DARK, .047, [(x, .32, .195), (x, .7, .069)])
    s.body(SAGE, (-.485, .703, .093), (.523, .123, .054), rot=rotation_to((0, 1, -.28)))
    pivot = np.array((.548, .892, -.196))
    for a in (.3, .3+tau/3, .3+2*tau/3):
        end = (.548+.404*cos(a), .053, -.196+.404*sin(a))
        s.rod(SOIL_DARK, .039, [pivot, end])
        s.bead(DEEP_TEAL, end, .053)
    s.bead(HONEY, pivot, .125)
    axis = np.array((.672, .597, -.437))
    axis /= np.linalg.norm(axis)
    for d, r, half, color in ((-.362, .072, .146, DEEP_TEAL), (-.494, .099, .044, INK),
                              (-.118, .124, .203, CREAM), (.123, .169, .298, TEAL),
                              (.386, .19, .073, DEEP_TEAL), (.453, .134, .022, ICE)):
        s.disc(color, pivot+(0, .196, 0)+axis*d, r, half, axis, 16)
    return s.grounded()


def wind_spinner():
    s = Prop("wind_spinner")
    s.disc(DEEP_TEAL, (0, .045, .05), .136, .045)
    s.disc(SAGE, (0, .103, .04), .105, .088)
    s.rod(SOIL_DARK, .039, [(0, .1, 0), (0, 1.456, 0)])
    # Raked axle presents the blades to the high camera.
    axle = np.array((0, .28, .96))
    origin = np.array((0, 1.456, .105))
    for k, color in enumerate((ORANGE, CREAM, DEEP_TEAL, ORANGE, CREAM, DEEP_TEAL)):
        rows = []
        for r, width, twist in ((.05, .14, 0), (.23, .37, .14), (.39, .39, .35),
                                (.46, .29, .45), (.475, .11, .54)):
            row = []
            for f in np.linspace(-1, 1, 9):
                a = tau*k/6 + twist + width*f
                h = r*sin(a)
                row.append(origin+(r*cos(a), .96*h, -.28*h)+axle*(.04*(1-f*f)+.032*f))
            rows.append(row)
        s.patch(color, rows, lined=True)
    s.disc(DEEP_TEAL, origin, .106, .118, axle)
    s.bead(HONEY, origin+axle*.112, .093)
    return s.grounded()


def supply_drop():
    s = Prop("supply_drop")
    s.body(DEEP_TEAL, (0, .367, .139), (.777, .367, .562))
    s.body(TEAL_DARK_LIGHT, (0, .659, .139), (.803, .13, .58))
    for x in (-.547, .547):
        s.body(SAND, (x, .4, .137), (.081, .401, .591))
        s.body(SOIL_DARK, (x, .488, .727), (.107, .081, .027))
    s.body(CREAM, (0, .387, .707), (.177, .096, .019))
    # The canopy has fallen across the lid with its trailing edge pooled behind.
    def canopy(u, z, height, width, billow=0):
        # Keep the folds clear of the top corners before they turn down.
        overhang = max(0, abs(u)-.75)*4
        hem = max(0, (z-.45)/.17)
        x = u*width + .043*sin(6*z+3*u)
        x += np.sign(u)*(.86-.75*width)*min(1, abs(u)/.75)**3
        y = height+.089*billow+.044*cos(7*u+z)-.608*overhang**1.45
        y -= hem*(.036+.057*cos(6*u))
        return (x, max(.017, y), z+.064*sin(4*u)+.055*billow)

    edge = (.636, .903, 1.153)
    for k in range(8):
        rows = []
        for z, height, width in ((-1, .061, 1.19), (-.846, .176, 1.16), (-.666, .321, 1.064),
                                 (-.594, .71, .955), (-.491, .868, .92), (-.161, .926, .94),
                                 (.189, .89, .971), (.408, .879, 1.039), (.55, .872, 1.121), edge):
            rows.append([canopy((k+f)/4-1, z, height, width, sin(pi*f))
                         for f in np.linspace(0, 1, 5)])
        s.patch((ORANGE, CREAM)[k%2], rows, lined=True)
    for d in (-1, 1):
        knot = (d*.547, .488, .75)
        s.rod(SOIL_DARK, .031, [canopy(d, *edge), (d*1.081, .061, .785),
                               (d*.975, .037, .898), (d*.837, .062, .927),
                               (d*.703, .194, .879), knot])
        s.rod(SOIL_DARK, .029, [canopy(d*.5, *edge), (d*.578, .75, .789),
                               (d*.566, .61, .814), knot])
        s.bead(SAND, knot, .058)
    return s.grounded()


def camp_stool():
    s = Prop("camp_stool")
    for z in (-.231, .151):
        for d in (-1, 1):
            s.rod(DEEP_TEAL, .032, [(-.227+.193*d, .032, z),
                                    (-.227-.193*d, .431, z)], 6, True)
        s.disc(HONEY, (-.227, .237, z), .052, .047, (0, 0, 1))
    s.body(SAGE, (-.227, .442, -.04), (.229, .058, .242))
    for z in (-.257, .177):
        s.body(SAGE_DARK, (-.227, .438, z), (.23, .054, .049))
    s.body(CLAY, (.238, .124, .092), (.216, .124, .19))
    s.body(ORANGE, (.238, .239, .092), (.221, .052, .195))
    for x in (.112, .364):
        s.body(CREAM, (x, .202, .279), (.032, .052, .017))
    s.handle(INK, .021, [(.146, .277, .08), (.146, .353, .08),
                       (.33, .353, .08), (.33, .277, .08)])
    return s.grounded()


PROPS = {
    "cute_fill_" + build.__name__: build
    for build in (picnic_table, picnic_blanket, parasol, rover_wreck, rover_wheel,
                  toolbox, pipe_straight, pipe_elbow, pipe_valve, bench_telescope,
                  wind_spinner, supply_drop, camp_stool)
}
