"""The Ice Point in moulded enamel. Run after build_coffee.py.

Coordinates are in the truck grid. The standing room, wheels and ground are
deliberately absent. The two luminous parts are controlled by ModelSlot.
"""
from math import cos, pi, sin, sqrt, tau

import numpy as np

from build_coffee import (
    AMBER, AXLES, BISCUIT, BLUE_ICE, BREW, CORE, CARAMEL, COFFEE, COPPER, CREAM, FROST,
    GLASS, GLINT, GOLD, ICE, INK, JADE, LATTE, LIGHT, MAPLE, MILK, MINT,
    NAVY, ORANGE, PEARL, PINE, SILVER, SKY, STEEL, WALNUT, WOOD,
    DUST, HAZE, MARS, OXIDE, RUST, SAND, SEAL, dust_height,
)
from check_cute_model import check_classic
from cute392_river_pump_house import House, loaf, strips, unit
from cute425_coffee_wheel import OUT
from cute_mesh_glb import rotation_to

UP, SIDE, FRONT, BACK = (0, 1, 0), (1, 0, 0), (0, 0, -1), (0, 0, 1)


def pitch(a):
    return np.array([[1, 0, 0], [0, cos(a), -sin(a)], [0, sin(a), cos(a)]])


def roll(a):
    return np.array([[cos(a), -sin(a), 0], [sin(a), cos(a), 0], [0, 0, 1]])


def closed(p, n, rings, count):
    """Join a series of convex sections, keeping the two end faces flat."""
    faces = strips(rings, count)
    i = np.arange(1, count-1)
    cap = np.column_stack((0*i, i, i+1))
    return np.vstack(p), np.vstack(n), np.vstack((faces, cap, cap+(rings-1)*count))


def painted(m, p, n, faces, colors):
    """Keep the same welded shell across all the enamel and dust boundaries."""
    for color in dict.fromkeys(colors):
        subset = faces[np.asarray(colors) == color]
        ids, remap = np.unique(subset, return_inverse=True)
        m.add("body", color, (p[ids], n[ids], remap.reshape(-1, 3)))


class Truck(House):
    def bun(self, color, center, radii, power=.54, rot=None, part="body", detail=12):
        p, n, f = loaf(radii, power, power, 6, detail)
        if rot is not None:
            p, n = p @ rot.T, n @ rot.T
        self.add(part, color, (p+center, n, f))

    def panel(self, color, center, size, r, bevel, axis=UP, steps=3,
              part="body", rot=None, slope=0, coat=None):
        """Rounded rectangle with rolling shoulders. Size is in world order
        before optional rotation. Slope shears the front of the cab aft."""
        basis = rotation_to(axis)
        w, h, d = np.abs(basis.T @ size)*.5
        assert 0 < bevel < min(h, r) and r < min(w, d)
        a = np.concatenate([np.linspace(i*pi/2, (i+1)*pi/2, steps+1) for i in range(4)])
        radial = np.column_stack((np.cos(a), a*0, np.sin(a)))
        corners = np.repeat([[w-r, 0, d-r], [r-w, 0, d-r], [r-w, 0, r-d],
                             [w-r, 0, r-d]], steps+1, axis=0)
        p, n = [], []
        for sign in (-1, 1):
            if sign == 1 and coat == "tail":
                for level in (7.78, 9.43, 10.37):
                    row = corners + radial*r
                    row[:, 1] = level-center[1]+.43*np.sin(row[:, 0]*.9)
                    p.append(row)
                    n.append(radial)
            angles = (pi/2, pi/4, 0) if steps >= 3 else (pi/2, 0)
            for t in (angles if sign == -1 else reversed(angles)):
                normal = radial*cos(t) + (0, sign*sin(t), 0)
                p.append(corners + radial*(r-bevel) + (0, sign*(h-bevel), 0) + normal*bevel)
                n.append(normal)
        p, n, f = closed(p, n, len(p), len(a))
        if rot is not None:
            basis = rot @ basis
        p, n = p @ basis.T, n @ basis.T
        p[:, 2] += slope*p[:, 1]
        n[:, 1] -= slope*n[:, 2]
        if coat is None:
            self.add(part, color, (p+center, unit(n), f))
            return
        # The two bevel rows catch a lighter powder at the top of the bumper.
        count = len(a)
        colors = [color]*len(f)
        if coat == "corners":
            for i in range(count):
                if i % (steps+1) == steps:
                    continue
                for row, c in ((3, SAND), (4, HAZE)):
                    k = 2*(row*count+i)
                    colors[k:k+2] = [c, c]
        else:
            bands = ((RUST, RUST, DUST, SAND, color) if coat == "bumper" else
                     (RUST, RUST, RUST, DUST, SAND, MINT, MINT, MINT))
            for row, c in enumerate(bands):
                colors[2*count*row:2*count*(row+1)] = [c]*(2*count)
            colors[-2*(count-2):] = [RUST]*(count-2) + [color]*(count-2)
        painted(self, p+center, unit(n), f, colors)

    def pin(self, color, start, end, radius, part="body", sides=10):
        axis = np.subtract(end, start)
        length = np.linalg.norm(axis)
        self.disc(part, color, start, axis, 0, length, radius, min(radius*.46, length*.31), sides)

    def collar(self, corners, section, side=False):
        """Sweep a rolled, closed profile around the hull or the bar opening."""
        p, n = [], []
        section = np.array(section)
        delta = np.roll(section, -1, axis=0)-np.roll(section, 1, axis=0)
        for i, (u, v, radius) in enumerate(corners):
            for a in np.linspace(i*pi/2, (i+1)*pi/2, 7):
                for (dr, h), (du, dh) in zip(section, delta):
                    r = radius+dr
                    if side:
                        # Ease the lower return under the oak counter.
                        k = .63 if v < 19 else 1
                        p.append((h, v+k*r*sin(a), u+r*cos(a)))
                        n.append((-du, dh*sin(a)/k, dh*cos(a)))
                    else:
                        p.append((u+r*cos(a), h, v+r*sin(a)))
                        n.append((dh*cos(a), -du, dh*sin(a)))
        count = len(section)
        f = strips(len(p)//count+1, count) % len(p)
        self.add("body", SEAL, (p, unit(np.array(n)), f))


def skirt(m, s):
    # One continuous lower edge, with real cutouts for the rotating wheels.
    stations = [(-19.8, 7.15), (-19.35, 5.42)]
    for z in AXLES:
        if z == 3.5:
            stations.extend((k, 4.89) for k in range(-9, 0))
        for t in np.linspace(-1.42, 1.42, 15):
            stations.append((z+4.51*sin(t), 4.2+4.51*cos(t)))
    stations += [(19.4, 5.1), (20.35, 6.2)]
    p, n = [], []
    for (z, y), (dz, dy) in zip(stations, np.gradient(stations, axis=0)):
        edge = min(10.96, max(dust_height(z), y+1.04))
        fade = min(.88, (edge-y-.44)*.32)
        for x, h, nx, ny in ((7.88, y+.34, -1, 0), (8.2, y, 0, -1),
                             (9.76, y, 0, -1), (10.25, y+.44, 1, 0),
                             (10.25, edge-2.45*fade, 1, 0),
                             (10.25, edge-fade, 1, 0), (10.25, edge, 1, 0),
                             (10.25, 11.63, 1, 0), (9.98, 11.98, 0, 1),
                             (8.22, 11.98, 0, 1), (7.88, 11.66, -1, 0)):
            # In the hatch the sill starts at x=9.
            if s > 0 and z >= -5:
                x = 9 + (x-7.88)*1.25/2.37
            p.append((s*x, h, z))
            n.append((s*nx, ny, dy/dz if ny == -1 else 0))
    p, n, f = closed(p, n, len(stations), 11)
    # Give the broad end faces their own normals.
    n[:11], n[-11:] = FRONT, BACK
    row = [PINE, RUST, RUST, RUST, DUST, SAND, MINT, MINT, MINT, MINT, PINE]
    colors = np.repeat(row, 2).tolist()*(len(stations)-1) + [DUST]*18
    painted(m, p, unit(n), f, colors)

    for z in AXLES:
        p, n = [], []
        for a in np.linspace(-1.43, 1.43, 17):
            for b in np.arange(8)*tau/8:
                r = 4.97+.49*cos(b)
                p.append((s*(10.19+.81*sin(b)), 4.2+r*cos(a), z+r*sin(a)))
                n.append((s*sin(b)/.81, cos(b)*cos(a)/.49, cos(b)*sin(a)/.49))
        p, n, f = closed(p, n, 17, 8)
        n[:8], n[-8:] = (0, -.99, -.14), (0, -.99, .14)
        # A little of the original bright lip shows through at the crown.
        rim = [RUST, RUST, DUST, DUST, SAND, LIGHT, LIGHT, LIGHT,
               LIGHT, LIGHT, SAND, DUST, DUST, RUST, RUST, RUST]
        painted(m, p, unit(n), f, np.repeat(rim, 16).tolist()+[RUST]*12)


def coachwork(m):
    m.panel(INK, (0, 4.98, 0), (15.72, 3.96, 39.6), 2.3, 1.18)
    m.panel(PINE, (0, 7.06, 0), (15.99, 1.88, 40.7), 1.6, .6)
    for s in (-1, 1):
        skirt(m, s)
    m.panel(MINT, (0, 9.2, 19.34), (19.9, 5.8, 3.5), 1.55, .7, coat="tail")
    m.collar([(8, 18.84, 2.5), (-8, 18.84, 2.5), (-6, -16.46, 4.5), (6, -16.46, 4.5)],
             [(-1.31, 11.65), (-.19, 11.65), (0, 11.84), (0, 12.72),
              (-.19, 12.91), (-1.31, 12.91)])
    # The roof has a generous rolled edge, with separate ends and an open side.
    m.panel(CREAM, (0, 28.5, 6.24), (20.64, 3, 29.96), 3.42, 1.42, steps=5, coat="corners")
    m.panel(CREAM, (0, 19.83, 18.03), (20.54, 16.27, 6.06), 2.45, .6, steps=4)
    m.panel(CREAM, (0, 19.87, -6.24), (20.57, 16.26, 4.48), 1.54, .51)
    m.panel(CREAM, (-8.92, 19.84, .12), (2.7, 16.14, 10.68), .91, .42, steps=2)
    m.panel(CREAM, (-8.9, 25.35, 10.4), (2.7, 5.2, 11.72), .87, .38)
    m.panel(PINE, (-8.12, 17.11, 10.16), (1.23, 12.78, 11.3), .49, .22)
    m.panel(WOOD, (-7.51, 16.62, 5.5), (.4, 17.3, 20.5), .78, .16, SIDE, 2)
    m.panel(MAPLE, (-7.26, 20.9, 5.5), (.24, 8.82, 20.42), .58, .09, SIDE, 2)
    m.panel(WALNUT, (-7.1, 16.59, 5.5), (.47, .58, 20.6), .21, .15, steps=2)
    m.panel(WALNUT, (0, 7.75, 5.5), (15.96, .49, 21), .84, .15, steps=2)
    for z in (-3.97, 14.97):
        m.panel(BISCUIT, (.44, 16.72, z), (14.98, 17.38, .27), .45, .1, FRONT, 2)

    # Satin bumpers and recessed bolts.
    for end in (-1, 1):
        m.panel(SILVER, (0, 5.48, 20.2*end), (20, 3.14, 3.6), 1.77, 1.29, steps=4, coat="bumper")
        for s in (-1, 1):
            m.bun(STEEL, (s*6.56, 5.43, 21.86*end), (.57, .57, .14), 1)
            m.bun(PEARL, (s*6.56, 5.54, 21.93*end), (.39, .35, .07), 1)


def cab(m):
    # Wide chin, swept glass, mint refrigeration bonnet.
    m.panel(CREAM, (0, 11.93, -14.15), (18.96, 6.56, 13.14), 3.34, 1.7, steps=5)
    m.panel(DUST, (0, 8.12, -19.64), (17.94, 4.29, 2.14), 1.02, .88, steps=4)
    m.panel(CREAM, (0, 19.42, -13.14), (18.85, 15.58, 12.05), 2.88, 2.32,
            steps=5, slope=.172)
    m.panel(MINT, (0, 26.62, -12.15), (17.25, 2.83, 11.44), 2.94, 1.28, steps=4, coat="corners")
    lean = pitch(.17)
    for c, w, h, d, z, r in (
            (BISCUIT, 16.72, 11.47, 1.26, -19.12, 2.61),
            (PEARL, 16.5, 11.16, 1.26, -19.3, 2.51),
            (NAVY, 15.95, 10.69, 1.08, -19.57, 2.39),
            (GLASS, 15.17, 9.91, .84, -19.8, 2.18)):
        m.panel(c, (0, 19.55, z), (w, h, d), r, d*.46, FRONT, 5, rot=lean)
    # One long reflection with a shorter echo in the rounded windscreen.
    for x, y, w, l, c in ((4.2, 1.49, .88, 5.28, SKY), (5.68, 2.14, .45, 2.24, GLINT),
                          (-4.61, -2.7, .49, 2.75, SKY)):
        center = (0, 19.55, -19.8) + lean @ (x, y, -.41)
        m.bun(c, center, (w/2, l/2, .065), .58, lean @ roll(-.42))

    for s in (-1, 1):
        for c, x, h, d, r in ((BISCUIT, 9.31, 10.58, 7.46, 1.9),
                              (NAVY, 9.48, 9.92, 6.8, 1.79),
                              (GLASS, 9.63, 9.08, 6.04, 1.6)):
            m.panel(c, (s*x, 19.36, -12.47), (.55, h, d), r, .24, SIDE, 4, slope=.11)
        m.bun(SKY, (s*9.9, 20.56, -13.59), (.06, 2.29, .46), .6, pitch(.32))
        m.bun(GLINT, (s*9.9, 21.52, -12.39), (.06, 1.07, .19), .63, pitch(.32))
        m.bun(STEEL, (s*9.5, 13.4, -10.86), (.37, .4, 1.26))
        m.bun(PEARL, (s*9.68, 13.52, -10.86), (.34, .24, 1.18))
        m.pin(STEEL, (s*8.71, 13.7, -17.62), (s*9.95, 16.68, -18.04), .39)
        m.bun(SILVER, (s*9.66, 17.04, -18.16), (1.34, 1.9, 1.16), .81)
        m.bun(SKY, (s*9.72, 17.1, -17.43), (1.03, 1.56, .57), .83)
        # Headlights sit proud of the nose, with champagne rims and amber cheeks.
        m.turn("body", [STEEL, STEEL, SILVER, PEARL, COPPER], (s*5.98, 10.95, -19), FRONT,
               [(0, .12), (2.46, .12), (2.62, 1.49), (2.53, 2.19), (2.21, 2.52), (0, 2.5)], 24)
        m.turn("emit_headlamps", AMBER, (s*5.98, 10.95, -19), FRONT,
               [(0, 2.32), (2.07, 2.37), (2.02, 2.64), (1.65, 2.81), (0, 3)], 24)
        m.bun(ORANGE, (s*6.54, 7.96, -20.63), (.83, .72, .51), .9)
    m.panel(INK, (0, 9.83, -20.52), (6.68, 5.47, .97), 1.47, .46, FRONT)
    for y in (8.13, 9.79, 11.44):
        m.bun(SILVER, (0, y, -21.11), (3.26, .53, .51), .45, detail=16)


def hatch(m):
    m.collar([(15, 26.42, 0), (-4, 26.42, 0), (-4, 13, 0), (15, 13, 0)],
             [(.12, 9.55), (2.23, 9.55), (2.59, 9.96), (2.59, 10.46),
              (2.43, 10.79), (2.12, 10.94), (.51, 10.94), (.22, 10.8),
              (.06, 10.51), (.06, 9.78)], side=True)
    # Oak plank and two brass supports. The worktop stops exactly at y=13.
    m.panel(WOOD, (10, 12.19, 5.5), (2, 1.26, 21.24), .59, .34)
    m.panel(MAPLE, (10, 12.71, 5.5), (1.96, .58, 21.16), .57, .23)
    for z in (-2.35, 13.35):
        m.pin(PINE, (9.63, 9.72, z), (10.46, 11.98, z), .53)
        m.bun(GOLD, (10.46, 10.53, z), (.21, .29, .29), 1)
    # Sloping canopy; seven individually rolled scallops.
    for i in range(7):
        c = MILK if i%2 else MINT
        z = -3.5 + 3*i
        m.panel(c, (11.68, 32.07, z), (8.95, .86, 3.02), .41, .18, steps=2,
                part="awning", rot=roll(.87))
        m.panel(c, (14.6, 33.77, z), (.8, 4.12, 2.994), 1.43, .23,
                SIDE, 4, part="awning")
        m.panel(c, (14.57, 34.88, z), (.82, 1.84, 3.005), .42, .21,
                SIDE, 3, part="awning")
    for z in (-5.07, 16.07):
        m.bun(SILVER, (9.8, 29.38, z), (.74, .74, .74), 1, part="awning")


def bar(m):
    # Set the jars back from the raised hand, and tuck the lamp by the jamb.
    m.panel(WALNUT, (2.32, 16.34, -2.71), (6.96, .86, 3.12), .62, .32)
    for x, c, h in ((.48, LATTE, 2.39), (3.63, BREW, 2.93)):
        m.turn("body", [WALNUT, c, c, c, GOLD, COPPER], (x, 16.65, -2.62), UP,
               [(0, 0), (1.16, 0), (1.26, .44), (1.24, h-.66),
                (.91, h-.26), (1.12, h+.18), (0, h+.23)], 12)
        m.bun(MILK, (x+.76, 17.79, -1.66), (.21, .56, .14), .7)
    m.pin(INK, (6.73, 23.2, -2.63), (6.73, 27.26, -2.63), .22)
    m.turn("body", [COPPER, GOLD, COPPER, COPPER], (6.73, 22.62, -2.63), UP,
           [(0, 0), (1.59, 0), (1.55, .33), (1.12, 1.09), (0, 1.51)], 16)
    m.bun(AMBER, (6.73, 22.64, -2.63), (1.27, .68, 1.27), .9, part="emit_lamp")

    # Rounded espresso maker, bean hopper, group head, porcelain cup and handle.
    m.panel(WOOD, (4.19, 10.21, 13.34), (7.45, 5.3, 4.56), .92, .46)
    m.panel(MAPLE, (4.17, 12.92, 13.32), (8.19, .91, 4.58), .66, .36)
    m.panel(JADE, (5.15, 13.89, 13.07), (6.33, 1.28, 4.1), .94, .49)
    m.panel(PINE, (3.32, 16.84, 13.07), (2.41, 6.4, 3.99), .78, .58)
    m.panel(MINT, (5.11, 19.01, 13.08), (6.6, 3.19, 4.12), 1.19, .95)
    m.turn("body", [STEEL, BREW, COFFEE, SILVER], (4.25, 20.43, 13.02), UP,
           [(0, 0), (1.5, 0), (1.91, 1.51), (1.92, 2.02), (0, 2.21)])
    m.pin(SILVER, (6.21, 16.72, 13.02), (6.21, 17.84, 13.02), 1.05)
    m.pin(WALNUT, (6.2, 17.02, 13.01), (7.07, 17, 11.43), .31)
    m.bun(GOLD, (8.36, 19.07, 12.94), (.42, .74, .74), .86)
    m.turn("body", [CREAM, MILK, MILK, BREW], (6.15, 14.46, 13.02), UP,
           [(0, 0), (.64, 0), (.99, .44), (1.02, 1.11), (0, 1.08)], 12)
    m.bun(CREAM, (6.13, 15.16, 12.11), (.23, .38, .58))


def planet(m, center, normal, up, radius):
    """A shallow enamel medallion. Ripple the polar boundary around the globe."""
    center = np.array(center)
    right = np.cross(up, normal)
    basis = np.column_stack((right, up, normal))
    m.disc("body", NAVY, center, normal, -.19, .13, radius, .12, 36)
    r = radius*.88
    count = 40
    a = np.arange(count)*tau/count
    p, n = [], []
    for latitude in (-pi/2, -1.11, -.8, -.38, 0, .36, .52, .94, 1.27, pi/2):
        wave = (.09*np.cos(6*a+.1)+.035*np.sin(10*a)) if .3 < latitude < .6 else 0
        # Fade the wave to zero at the rim of the flattened globe.
        u = latitude + wave*np.sin(a)**2
        x, y, z = np.cos(a)*np.cos(u), np.sin(u)+a*0, np.sin(a)*np.cos(u)
        p.append(np.column_stack((x*r, y*r, z*.18+.12)) @ basis.T + center)
        n.append(unit(np.column_stack((x/r, y/r, z/.18))) @ basis.T)
    colors = [OXIDE, OXIDE, MARS, MARS, MARS, CORE, BLUE_ICE, BLUE_ICE, FROST]
    painted(m, np.vstack(p), np.vstack(n), strips(len(p), count), np.repeat(colors, 2*count))
    for u, v, size in ((-.47, -.34, .16), (-.13, -.49, .09), (.49, .04, .19)):
        m.bun(OXIDE, center+basis @ (u*r, v*r, .26), (size*r, size*r*.82, .058),
              1, basis, detail=10)
    # Tilt the straw and give its elbow a rounded junction.
    for u, v, w, h, angle in ((.26, .99, .14, .45, -.27), (.65, 1.31, .45, .14, 0)):
        m.bun(PINE, center+basis @ (u*r, v*r, .19), (w*r, h*r, .36), .42,
              basis @ roll(angle))


def cold_store(m):
    planet(m, (-10.42, 19.77, -.89), (-1, 0, 0), UP, 6.62)
    planet(m, (4, 28.1, -13.25), UP, (-1, 0, 0), 4.29)
    # Recessed pressure bottles with rolled safety bands and short valve caps.
    for z in (7.77, 12.61):
        origin = (-8.68, 9.74, z)
        m.turn("body", [BISCUIT, CREAM, MILK, MILK, MILK, CREAM, STEEL, STEEL, SILVER],
               origin, UP, [(0, 0), (1.41, 0), (2, .51), (2.16, 1.47), (2.16, 9.67),
                            (1.92, 10.61), (1.15, 11.15), (.69, 11.23), (.69, 12), (0, 12)], 20)
        for h in (4.47, 8.35):
            m.disc("body", SEAL, origin, UP, h-.77, h+.77, 2.32, .17, 20)
        m.disc("body", SILVER, origin, UP, 11.85, 12.53, 1.05, .19)

    # Thick spun airlock collar with a recessed cream door and inspection port.
    m.turn("body", [PINE, COPPER, SEAL, ORANGE, SEAL, COPPER, PINE, MILK],
           (0, 20.17, 21), BACK,
           [(0, -.47), (7.44, -.47), (7.86, .25), (7.71, .78), (7.36, 1),
            (5.88, 1), (5.54, .64), (5.11, .27), (0, .27)], 40)
    m.turn("body", [STEEL, SILVER, NAVY, GLASS, SKY], (0, 23.27, 21.21), BACK,
           [(0, 0), (2.06, 0), (1.99, .49), (1.71, .55), (1.39, .47), (0, .54)], 24)
    m.bun(GLINT, (-.67, 23.67, 21.76), (.27, .68, .055), .66, roll(-.51))
    # Three spokes under a continuous round grip.
    hub = np.array([0, 18.03, 21.62])
    a, b = np.meshgrid(np.arange(24)*tau/24, np.arange(8)*tau/8, indexing="ij")
    out = np.column_stack((np.cos(a.ravel()), np.sin(a.ravel()), a.ravel()*0))
    n = out*np.cos(b.ravel())[:, None]
    n[:, 2] = np.sin(b.ravel())
    m.add("body", NAVY, (hub+out*2.33+n*(.44, .44, .36), n, strips(25, 8) % len(n)))
    for i in range(3):
        a = tau*i/3+pi/2
        m.pin(NAVY, hub, hub+(2.4*cos(a), 2.4*sin(a), 0), .34)
    m.disc("body", SEAL, hub, BACK, -.43, .38, .94, .21)
    for x in (-6.74, 6.74):
        m.bun(INK, (x, 9.21, 21.12), (1.6, 1.63, .47), .72)
        m.bun(ORANGE, (x, 9.21, 21.49), (1.22, 1.27, .51), .76)


def drink(m, *, roof_ice=False):
    # A conical liquid surface with undulating colour boundaries. Twist the
    # rows together slightly so the milk feathers curl up into the espresso.
    count = 64
    a = np.arange(count)*tau/count
    center = np.array([0., 0., 3.5])
    m.turn("cup", [STEEL, SILVER, PEARL, STEEL], center, UP,
           [(0, 29.75), (6.23, 29.75), (6.18, 30.43), (5.78, 30.97), (0, 30.97)], 32)
    p, n = [], []
    for h, amp, twist in ((30.84, 0, 0), (32.34, 1, -.14), (32.72, 1.04, -.1),
                          (33.68, 1.53, .14), (34.23, 1.57, .19), (35.18, 1.52, .03),
                          (37.4, 0, -.08)):
        u = a - twist*.48
        wave = .73*np.sin(4*u+.8)+.28*np.sin(7*u-1)+.2*np.cos(2*u)
        y = h + amp*wave
        r = 4.63 + (y-30.84)*.195
        u = a
        p.append(np.column_stack((r*np.cos(u), y, r*np.sin(u)))+center)
        n.append(unit(np.column_stack((np.cos(u), np.full(count, -.195), np.sin(u)))))
    for i, c in enumerate((LATTE, MILK, LATTE, CARAMEL, COFFEE, BREW)):
        m.add("cup", c, (np.vstack(p[i:i+2]), np.vstack(n[i:i+2]), strips(2, count)))
    for i, sign in ((0, -1), (-1, 1)):
        j = np.arange(count)
        m.add("cup", COFFEE, (np.vstack((p[i], center+(0, p[i][0, 1], 0))),
                              [(0, sign, 0)]*(count+1),
                              np.column_stack((j, (j+1)%count, j*0+count))))
    m.turn("cup", [COFFEE, BISCUIT, MILK, PEARL, BREW], center, UP,
           [(0, 37.16), (6.19, 37.16), (6.47, 37.36), (6.46, 37.87),
            (5.91, 38.05), (0, 38.05)], 36)
    # Tinted clear dome over individually tumbled cubes, with a rolled foot.
    m.glass_parts.add("glass")
    if roof_ice:
        m.turn("glass", FROST, center, UP,
               [(0, 37.93), (6.12, 37.93), (6.08, 39.53), (5.84, 40.36),
                (5.17, 40.97), (3.46, 41.24), (0, 41.36)], 40)
        # Leave dark gaps between the blocks so each reads through the dome.
        for i in range(5):
            t = tau*i/5-.45
            rot = pitch(.29*cos(3*t)) @ roll(.28*sin(4*t))
            origin = center+(3.61*cos(t), 38.77+.24*sin(5*t+2*i), 3.61*sin(t))
            m.panel(BLUE_ICE if i%2 else CORE, origin, (3.19, 3.18, 3.16),
                    .59, .46, steps=3, rot=rot, part="cup")
            m.bun(FROST, origin+rot @ (.44, 1.56, -.71), (.85, .09, .38), .51, rot, "cup", 8)
    else:
        # The standalone cup and timetable still use the original recipe.
        m.turn("glass", FROST, center, UP,
               [(0, 37.93), (6.03, 37.93), (5.94, 38.57), (5.39, 39.48),
                (4.33, 40.24), (2.5, 40.71), (0, 40.88)], 32)
        for i in range(6):
            t = tau*i/6-.28
            rot = pitch(.39*cos(4*t)) @ roll(.28*sin(3*t)+.28)
            origin = center+(3.53*cos(t), 38.46+.21*sin(5*t), 3.53*sin(t))
            m.panel(ICE if i%2 else "#FFD397", origin, (2.57, 2.4, 2.54),
                    .54, .44, steps=2, rot=rot, part="cup")
            m.bun(FROST, origin+rot @ (.42, 1.18, -.36), (.57, .075, .54), .5, rot, "cup", 8)
    # Bright glints on the cup sides continue the shape of the lid.
    for i in range(3):
        a = .14+i*tau/3
        rot = roll(-.193)
        yaw = np.array([[cos(a), 0, -sin(a)], [0, 1, 0], [sin(a), 0, cos(a)]])
        m.bun(MILK, center+yaw @ (5.44, 35.04, 0), (.08, 1.53, .18),
              .62, yaw @ rot, "cup")
        m.bun(BISCUIT, center+yaw @ (5., 32.72, 0), (.08, .48, .17),
              .71, yaw @ rot, "cup")
    # The horizontal outlet has a recessed dark bore.
    m.pin(JADE, (.2, 37.85, 3.5), (.2, 42.14, 5.54), .83, "cup", 16)
    m.bun(MINT, (.2, 42.06, 5.57), (.91, .94, .96), .94, part="cup", detail=16)
    m.turn("cup", [JADE, MINT, MINT, LIGHT, PINE, INK], (.2, 42.15, 5.56), BACK,
           [(0, -.26), (.84, -.26), (.85, 1.03), (.85, 5.42),
            (.53, 5.42), (.52, 4.37), (0, 4.37)], 16)


def expedition_kit(m):
    # Shallow spun dish, aimed out over the windscreen.
    m.disc("body", STEEL, (-4, 28, -13), UP, -.35, .71, 2.35, .32)
    m.pin(SILVER, (-4, 28, -13), (-4, 31.8, -13), 1.15)
    axis = unit(np.array([.49, .83, -.43]))
    origin = np.array([-4., 30.55, -13.])
    m.turn("body", [STEEL, COPPER, ORANGE, GOLD, GOLD, MILK, CREAM], origin, axis,
           [(0, 0), (1.38, 0), (3.34, .83), (4.4, 1.96), (4.31, 2.34),
            (3.94, 2.38), (2.63, 1.39), (0, .86)], 28)
    m.pin(STEEL, origin, origin+axis*4.11, .32)
    m.bun(ORANGE, origin+axis*4.22, (.82, .82, .82), .93)

    # Two saddles span the roof under the auger and the sample tubes.
    for x in (-6.88, 5.84):
        m.panel(PINE, (x, 30.58, 14.89), (1.54, 1.85, 9.52), .62, .36)
    base = (0, 33.08, 13.08)
    m.turn("body", [STEEL, ORANGE, ORANGE, GOLD, STEEL, STEEL, SILVER, PEARL],
           base, SIDE, [(0, -9.7), (2.29, -9.7), (2.88, -9.13), (2.88, -6.22),
                        (2.85, -5.45), (1.57, -5.35), (1.57, 6.86),
                        (1.4, 7.49), (0, 9.91)], 24)
    # Sweep a blunt-edged helical flight around the dark cutter shaft.
    angles = np.linspace(0, tau*2.67, 81)
    profile = [(-.86, 1.33), (-.8, 2.65), (-.49, 3.05),
               (.49, 3.05), (.8, 2.65), (.86, 1.33)]
    p = np.array([[(-5.07+a*.688+x, r*cos(a), r*sin(a))
                   for x, r in profile] for a in angles]) + base
    n = unit(np.cross(np.gradient(p, axis=0), np.roll(p, -1, 1)-np.roll(p, 1, 1)))
    m.add("body", MILK, (np.vstack(p), np.vstack(n), strips(len(p), len(profile))))
    for i, sign in ((0, -1), (-1, 1)):
        normal = sign*np.array([0, -sin(angles[i]), cos(angles[i])])
        m.add("body", MILK, (p[i], np.tile(normal, (6, 1)),
                             [(0, j, j+1) for j in range(1, 5)]))
    for x in (-4.05, 4.05):
        m.turn("body", [STEEL, GOLD, CORE, BLUE_ICE, CORE, GOLD, STEEL],
               (x, 32.34, 18.02), SIDE,
               [(0, -3.94), (1.64, -3.94), (1.64, -3.28), (1.56, -3.23),
                (1.56, 3.23), (1.64, 3.28), (1.64, 3.94), (0, 3.94)], 16)
        m.bun(FROST, (x, 33.63, 18.85), (2.86, .18, .37), .53)


def coffee_truck():
    m = Truck("coffee_truck")
    m.roughness = .68
    for build in (coachwork, cab, hatch, bar, cold_store, expedition_kit):
        build(m)
    drink(m, roof_ice=True)
    return m


if __name__ == "__main__":
    model = coffee_truck()
    check_classic(model)
    model.write_glb(OUT / "coffee_truck.glb")
