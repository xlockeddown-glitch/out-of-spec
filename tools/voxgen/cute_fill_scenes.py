"""Small street scenes and overgrown colony relics. Metres, Y up, +Z front."""
from math import cos, pi, sin

import numpy as np

from cute_fill_plants import Garden, _turned
from cute_fill_props import Prop, wheel
from cute_mesh_glb import rotation_to, superquadric
from cute_nature import (CLAY, CREAM, DEEP_TEAL, HONEY, ICE, ORANGE, SAGE, SAGE_DARK,
                         SAGE_LIGHT, SAND, SOIL, SOIL_DARK, TEAL, TEAL_DARK_LIGHT)


class Scene(Prop, Garden):
    """Use the garden's closed poles for the prop shapes, including wheel hubs."""

    def body(self, color, center, radii, profile=.36, section=.42, rot=None, lat=5, lon=12):
        axis = (0, 1, 0) if rot is None else rot[:, 1]
        self.oval(color, center, radii, profile, section, lat, lon, axis)

    def paint(self, color, shape):
        self.add("prop", color, shape)


def shelter():
    s = Scene("shelter")
    s.body(CREAM, (0, .895, -.61), (1.255, .895, .126), .32, .45, lat=10, lon=24)
    for side in (-1, 1):
        x = 1.14 * side
        s.disc(DEEP_TEAL, (x, .11, .49), .15, .11, lon=16)
        s.disc(CREAM, (x, .969, .49), .094, .917)
        s.body(CLAY, (.73*side, .23, -.06), (.097, .23, .28))
    s.body(ORANGE, (0, .49, .015), (1.01, .105, .374), lat=8, lon=20)
    s.oval(ORANGE, (0, .845, -.407), (1.01, .22, .105), .36, .42, axis=(0, 1, -.18))
    # Bend the whole roof, including the contrasting rolled underside.
    lon = 40
    for color, y, h, width in ((SAGE_DARK, 1.909, .083, 1.39), (SAGE, 2, .137, 1.4)):
        p, n, i = superquadric((0, y, 0), (width, h, .8), .44, .37, lat=10, lon=lon)
        # Collapse both end rings exactly before curving the slab.
        p[:lon+1] = (0, y-h, 0)
        p[-lon-1:] = (0, y+h, 0)
        p[lon::lon+1] = p[::lon+1]
        p[:, 1] -= .43*p[:, 2]**2
        n[:, 2] += .86*p[:, 2]*n[:, 1]
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        s.paint(color, (p, n, i))
    return s.grounded()


def parcel_cart():
    s = Scene("parcel_cart")
    for x in (-.41, .41):
        for side in (-1, 1):
            wheel(s, (x, .155, side*.381), (0, 0, side), .155)
    s.body(DEEP_TEAL, (0, .308, 0), (.67, .067, .395), lat=6, lon=16)
    for z in (-.31, .31):
        s.rod(TEAL_DARK_LIGHT, .044, [(-.599, .32, z), (-.757, .903, z)], caps=True)
    s.rod(ORANGE, .061, [(-.757, .903, -.31), (-.757, .903, .31)], caps=True)
    for color, x, y, z, w, h, d in (
            (CLAY, -.26, .559, 0, .333, .194, .34),
            (SAGE, .36, .602, -.01, .274, .236, .327),
            (CREAM, -.216, .918, .018, .323, .172, .275)):
        s.body(color, (x, y, z), (w, h, d), .37, .36, lat=8, lon=16)
        string = CREAM if color == CLAY else SOIL_DARK
        s.body(string, (x, y, z), (.028, h+.012, d+.014), .37, .36, lat=8)
        s.body(string, (x, y, z), (w+.014, h+.013, .028), .37, .36, lat=8)
        s.bead(string, (x, y+h, z), .041)
    return s.grounded()


def hoop_ruin():
    s = Scene("hoop_ruin")
    edge = [.42]*6 + [-.3, -.13, -.47, -.39, -.44, -.11, -.31, -.04, -.28, -.09, .19, .23, .42]
    angles = np.linspace(0, pi, len(edge))

    def arch(x, a):
        return (x, .095+1.306*sin(a), -.96*cos(a))

    for x in (-1.4, -.53, .43):
        s.rod(CREAM, .08, [arch(x, a) for a in angles], 10, caps=True)
    s.rod(CREAM, .081, [(1.34-.19*sin(a)**2, .085+.36*sin(a)-.175*sin(2*a), -.96*cos(a))
                         for a in angles], 10, caps=True)
    for side in (-1, 1):
        s.rod(CLAY, .1, [(-1.4, .1, side*.96), (1.39, .1, side*.96)], caps=True)
    # Ragged edge pulled away from the third rib.
    s.patch(ICE, [[arch(-1.4, a), arch(-.53, a), arch(x, a)]
                  for x, a in zip(edge, angles)], lined=True)
    # Turn each fan independently to grow through the openings between ribs.
    for x, z, size, fan in ((.76, -.21, 1, (10, 150, 276, 65, 315, 114)),
                               (.21, .36, .81, (23, 156, 246, 102, 183, 55)),
                               (.87, .46, .55, (-76, 150, 213, 72, 320, 112))):
        root = (x, .066, z)
        s.oval(SAGE_DARK, (x, .093*size, z), (.52*size, .093*size, .42*size))
        for i, (reach, rise) in enumerate(((.68, .88), (.48, 1.02), (.55, 1.19),
                                           (.62, .64), (.23, 1.42), (.38, .95))):
            s.leaf((SAGE, SAGE_DARK, SAGE_LIGHT)[i%3], root, fan[i], reach*size, rise*size,
                   .23*size, .093*size, .21*size, sides=8, steps=7)
    return s.grounded()


def old_dish():
    s = Scene("old_dish")
    s.disc(CLAY, (.121, .135, -.177), .478, .135, lon=20)
    s.disc(DEEP_TEAL, (.056, .352, -.129), .18, .191, lon=16)
    center = np.array((0, .543, 0))
    axis = (-.327, .548, .77)
    rot = rotation_to(axis)
    # One continuous shell swept from the hub, over the lip and into the bowl.
    s.paint(CREAM, _turned([(0, -.09), (.22, -.064), (.46, .017), (.7, .173),
                            (.892, .37), (.936, .45), (.927, .497), (.882, .516),
                            (.836, .487), (.66, .279), (.44, .136), (.22, .06), (0, .041)],
                           36, center, axis))

    def local(x, y, z):
        return center + rot @ (x, y, z)

    s.disc(SAND, local(0, .07, 0), .18, .07, axis, 20)
    s.rod(DEEP_TEAL, .054, [center, local(0, .928, 0)], 10)
    for z in (-.69, .69):
        s.rod(DEEP_TEAL, .039, [local(-.31, .324, z), local(0, .92, 0)])
    s.disc(CLAY, local(0, .91, 0), .129, .113, axis, 16)
    s.disc(SAND, local(0, 1.01, 0), .107, .039, axis)
    # The moss follows the curvature of the reflector so it stays inside.
    for x, z, r in ((.32, .30, .295), (.55, .065, .224), (.06, .53, .232)):
        p, n, i = superquadric((x, .065, z), (r, .115, r), .87, 1, lat=8, lon=16)
        p[:, 1] += .58*(p[:, 0]**2 + p[:, 2]**2)
        n[:, [0, 2]] -= 1.16*p[:, [0, 2]]*n[:, 1:2]
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        s.paint(SAGE_DARK, (p @ rot.T+center, n @ rot.T, i))
    for i, (a, reach, rise) in enumerate(((0, .34, .29), (80, .37, .31), (172, .28, .33),
                                          (308, .32, .61), (110, .19, .63))):
        s.leaf((SAGE, SAGE_LIGHT)[i%2], local(.34, .25, .3), a, reach, rise,
               .137, .061, .11, sides=8, steps=6)
    return s.grounded()


def old_tank():
    s = Scene("old_tank")
    axis = (1, 0, 0)
    s.paint(CREAM, _turned([(0, -1.05), (.27, -1.03), (.48, -.966), (.56, -.854),
                            (.59, -.66), (.59, .58), (.57, .736), (.51, .846),
                            (.31, .925), (0, .94)], 32, axis=axis))
    s.paint(CLAY, _turned([(.57, -.615), (.609, -.602), (.614, -.563),
                           (.614, -.321), (.609, -.282), (.57, -.269)], 32, axis=axis))
    s.oval(CLAY, (.958, 0, 0), (.28, .093, .28), .36, 1, 6, 20, axis)
    s.oval(DEEP_TEAL, (1.062, 0, 0), (.163, .081, .163), .35, 1, 6, 16, axis)
    # Wrap low overlapping cushions of moss around the barrel.
    for x, a, w, d, color in ((-.704, .32, .206, .63, SAGE_DARK),
                               (-.51, .64, .201, .53, SAGE_DARK),
                               (-.385, .14, .311, .44, SAGE),
                               (-.208, .54, .196, .32, SAGE)):
        p, n, i = superquadric((x, .596, a), (w, .062, d), .8, 1, lat=6, lon=20)
        shoulder = np.minimum(0, p[:, 0]+.66)
        r = p[:, 1]-1.2*shoulder**2
        n[:, 0] += 2.4*shoulder*n[:, 1]
        c, b = np.cos(p[:, 2]), np.sin(p[:, 2])
        p[:, 1], p[:, 2] = r*c, r*b
        n[:, 2] /= r
        n[:, 1], n[:, 2] = n[:, 1]*c-n[:, 2]*b, n[:, 1]*b+n[:, 2]*c
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        s.paint(color, (p, n, i))
    # Subdivide along the circumference to keep the crack above the shell.
    for path in (((.38, -.25, .005), (.17, .31, .037), (.355, .54, .039),
                  (.075, 1.09, .046), (.198, 1.5, .033), (.03, 1.95, .001)),
                 ((.215, .81, .028), (.49, 1.02, .021), (.534, 1.31, .002))):
        samples = [np.linspace(start, end, 6, endpoint=False) for start, end in zip(path, path[1:])]
        s.patch(SOIL_DARK, [[(x+dx, .595*cos(a), .595*sin(a)) for dx in (-w, w)]
                            for x, a, w in np.vstack([*samples, path[-1]])])
    return s.grounded()


def flower_cart():
    s = Scene("flower_cart")
    s.body(SOIL, (0, .635, -.048), (.864, .166, .424), lat=6, lon=16)
    s.body(SOIL_DARK, (0, .761, -.048), (.9, .059, .445))
    s.rod(SOIL_DARK, .104, [(0, .407, -.505), (0, .407, .505)])
    for side in (-1, 1):
        z = side*.507
        axis = (0, 0, side)
        s.disc(SOIL_DARK, (0, .407, z), .407, .083, axis, 20)
        for angle in (0, pi/3, -pi/3):
            s.rod(SAND, .045, [(r*cos(angle), .407+r*sin(angle), z+side*.057)
                               for r in (-.305, .305)], sides=6, caps=True)
        s.disc(CLAY, (0, .407, z+side*.099), .128, .064, axis)
        s.rod(SOIL_DARK, .057, [(.74*side, .75, -.343), (.74*side, 1.789, -.343)])
    s.rod(SOIL_DARK, .051, [(-.88, 1.793, -.343), (.88, 1.793, -.343)], caps=True)
    # Broad stripes run over the crown and down into hanging scallops.
    for k in range(5):
        rows = []
        for z, y, dip in ((-.646, 1.49, .1), (-.64, 1.66, 0), (-.5, 1.802, 0),
                          (-.253, 1.895, 0), (0, 1.884, 0), (.24, 1.77, 0),
                          (.373, 1.629, 0), (.385, 1.51, .13)):
            rows.append([(-1+.4*(k+t), y-dip*sin(pi*t), z+.029*sin(pi*t))
                         for t in np.linspace(0, 1, 7)])
        s.patch((CREAM, CLAY)[k%2], rows, lined=True)
    for k, x in enumerate((-.534, 0, .534)):
        s.disc(TEAL_DARK_LIGHT, (x, .924, .176), .219, .151)
        s.disc(DEEP_TEAL, (x, 1.038, .176), .24, .042)
        s.body(SAGE_DARK, (x, 1.129, .21), (.275, .156, .261), .84, 1)
        for dx, h, z in ((-.134, 1.227, .372), (.097, 1.27, .205), (.106, 1.168, .473)):
            center = np.array((x+dx, h, z))
            rot = rotation_to((dx*2, .7, .8))
            p, n, i = superquadric((0, 0, 0), (.154, .08, .154), .77, 1, lat=4, lon=20)
            p[:, [0, 2]] *= (1+.198*np.cos(5*np.arctan2(p[:, 2], p[:, 0])))[:, None]
            s.paint((CREAM, ORANGE)[k%2], (p @ rot.T+center, n @ rot.T, i))
            s.disc(HONEY, center+.084*rot[:, 1], .062, .035, rot[:, 1], 8)
    return s.grounded()


def bunting():
    s = Scene("bunting")
    for x in (-1.47, 1.47):
        s.body(CLAY, (x, .114, 0), (.137, .114, .2), .51, .8)
        s.disc(CREAM, (x, .981, 0), .071, .869)
        s.bead(DEEP_TEAL, (x, 1.813, 0), .095)

    def line(x):
        return 1.33+.182*x*x

    s.rod(SOIL_DARK, .036, [(x, line(x), 0) for x in np.linspace(-1.47, 1.47, 25)])
    for k, color in enumerate((CREAM, ORANGE, TEAL, ORANGE, CREAM)):
        x = (k-2)*.541
        rows = []
        for t in (0, .1, .43, .75, 1):
            rows.append([(x+u*(1-.88*t)+.055*t, line(x+u)-.615*t,
                          .053*sin(t*pi)+.25*u*t) for u in np.linspace(-.247, .247, 7)])
        s.patch(color, rows, lined=True)
    return s.grounded()


def basket():
    s = Scene("basket")
    for i, r in enumerate((.208, .236, .257, .267)):
        s.disc((SOIL, SAND)[i%2], (-.13, .048+.064*i, -.064), r, .048, lon=20)
    s.disc(SOIL_DARK, (-.13, .282, -.064), .235, .018, lon=20)
    s.handle(SOIL_DARK, .029, [(-.13+.245*cos(a), .234+.252*sin(a), -.067)
                                for a in np.linspace(0, pi, 17)])
    # Gather the cloth into soft waves, dropping one corner over the front.
    rows = []
    for z, y, width, drop in ((-.262, .26, .066, 0), (-.203, .317, .155, 0),
                              (-.065, .347, .225, 0), (.122, .331, .19, 0),
                              (.219, .289, .165, .018), (.236, .242, .153, .114),
                              (.222, .216, .134, .133)):
        rows.append([(-.13+width*t, y-drop*(1-abs(t))+.014*cos(7*t+4*z),
                      z-.043*t*t+.009*sin(7*t)) for t in np.linspace(-1, 1, 13)])
    s.patch(SAGE, rows[:-1], lined=True)
    s.patch(SAGE_LIGHT, rows[-2:], lined=True)
    for i, color in enumerate((TEAL_DARK_LIGHT, DEEP_TEAL, TEAL_DARK_LIGHT)):
        s.body(color, (.269-.009*i, .046+.067*i, .084+.013*i), (.137, .046, .245),
               .52, .39, lat=6, lon=16)
    s.body(CREAM, (.251, .197, .238), (.141, .043, .067), .58, .42)
    return s.grounded()


SCENES = {
    "cute_fill_" + fn.__name__: fn for fn in
    (shelter, parcel_cart, hoop_ruin, old_dish, old_tank, flower_cart, bunting, basket)
}
