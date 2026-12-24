"""Maple Brimble. The three children share a foot origin, as in the voxel rig."""
from math import tau

import numpy as np

from build_coffee import (
    BISCUIT, BLUE_ICE, BREW, CARAMEL, COFFEE, COPPER, CREAM, CUFF, CURL, EYE, GLASS, GOLD, HAIR,
    JADE, LATTE, LIGHT, MILK, MINT, NECK, NOSE, ORANGE, ROSE, SHADOW, SHIRT,
    SHOULDER, SKIN, SKY, SMILE, STEEL, TONGUE, TYRE, WALNUT,
)
from check_cute_model import check_classic
from cute392_river_pump_house import loaf, strips, unit
from cute425_coffee_truck import UP, Truck, pitch, roll
from cute425_coffee_wheel import OUT
from cute_mesh_glb import rotation_to


def dress(m):
    for s in (-1, 1):
        x = s*2.38
        m.bun(GLASS, (x, 4.76, .05), (1.82, 2.83, 1.95), .56)
        m.bun(SKY, (x, 3.11, .05), (1.95, .54, 2.03), .5)
        m.panel(TYRE, (x, .47, -.73), (4.32, .94, 6.21), 1.97, .41)
        m.oval("body", WALNUT, (x, 1.47, -.71), (2.11, 1.19, 3.07), .68, .8, 8, 16)
        m.bun(COPPER, (x, 2.3, .02), (2, .55, 2.16), .6)
        m.bun(GOLD, (x+s*1.93, 2.35, -.47), (.18, .39, .38), .88)
    m.oval("body", SHIRT, (0, 8.19, 0), (5.58, 3.44, 4.16), .57, .9, 10, 24)
    m.oval("body", ORANGE, (0, 11.71, 0), (5.33, 5.58, 4.11), .74, .92, 12, 24)
    # Curve the pinafore and pocket around her waist. The bib turns back
    # towards the shoulders above the waistline.
    def cloth(c, center, dims, power, rot=None):
        p, n, f = loaf(dims, power, power, 10, 24)
        if rot is not None:
            p, n = p @ rot.T, n @ rot.T
        p += center
        x, y = p[:, 0], np.maximum(p[:, 1]-11, 0)
        p[:, 2] += .081*x*x + .052*y*y
        n[:, 0] -= .162*x*n[:, 2]
        n[:, 1] -= .104*y*n[:, 2]
        m.add("body", c, (p, unit(n), f))

    m.bun(CREAM, (0, 10.47, .22), (5.58, .84, 4.06), .79, detail=24)
    cloth(MILK, (0, 9.46, -4.05), (4.47, 4.48, .53), .39)
    cloth(CREAM, (0, 5.81, -4.45), (4.29, .36, .23), .92)
    cloth(MINT, (0, 8.54, -4.55), (2.35, 1.42, .28), .59)
    cloth(LIGHT, (0, 9.64, -4.77), (2.39, .34, .22), .86)
    for s in (-1, 1):
        m.bun(CUFF, (s*1.2, 15.16, -3.34), (1.23, .82, .56), .52, roll(s*.45))
        cloth(MILK, (s*2.91, 14.63, -4.08), (.68, 2.2, .53), .54, roll(-s*.16))
        cloth(COPPER, (s*2.74, 13.35, -4.67), (.56, .56, .22), .9)
        cloth(GOLD, (s*2.74, 13.43, -4.84), (.47, .47, .22), .9)
        m.bun(MILK, (s*2.7, 13.62, 3.19), (.66, 3.28, .55), .52, pitch(-.26))
        m.bun(MILK, (s*1.16, 10.55, 4.23), (1.34, .89, .58), .77, roll(s*.35))
        m.bun(CREAM, (s*.92, 9.58, 4.18), (.53, 1.4, .32), .52, roll(s*.52))
    m.bun(BISCUIT, (0, 10.54, 4.52), (.73, .72, .51), .8)

    # Raise the bib and shoulders with the taller stance.
    scale = np.array([1.15, 1.15, 1.13])
    for chunks in m.parts["body"].values():
        for p, n, _ in chunks:
            p *= scale
            n[:] = unit(n/scale)
    m.bun(SKIN, NECK, (2.54, .95, 2.42), .82)


def arms(m):
    m.bun(ORANGE, (6.04, 15.44, -.58), (2.49, 3.24, 2.56), .84, pitch(.44))
    m.bun(CUFF, (6.63, 14.25, -3.16), (2.17, 2.18, 1.32), .66, pitch(-.41))
    m.bun(SKIN, (6.55, 13.56, -5.14), (1.97, 1.87, 2.66), .85, roll(.21))
    m.bun(SKIN, (5.19, 14.32, -6.38), (.94, .87, 1.13), .94)

    # A short sleeve meets the shoulder at the inboard end. The hand
    # cradles the base of the drink instead of wrapping around the rim.
    arm = "arm_wave"
    m.bun(ORANGE, (-7.15, 16.81, -.49), (2.54, 2.28, 2.35), .84, part=arm)
    m.bun(ORANGE, (-8.83, 16.44, -2.08), (2.19, 2.88, 2.14), .83,
          rotation_to((-.64, -.12, -.77)), arm)
    m.bun(CUFF, (-9.56, 16.35, -3.85), (2.18, .97, 2.19), .73,
          rotation_to((-.38, .18, -.94)), arm)
    m.bun(SKIN, (-10.28, 16.42, -5.91), (1.97, 1.86, 2.38), .83, part=arm)
    m.bun(SKIN, (-9.35, 17.73, -7.54), (.85, 1.38, .93), .88, roll(-.34), arm)
    cup = (-11, 17.12, -7)
    m.turn(arm, [LATTE, LATTE, CARAMEL, COFFEE, MILK, BREW], cup, UP,
           [(0, 0), (1.44, 0), (1.57, 1.71), (1.72, 2.16),
            (1.94, 4.25), (2, 4.87), (0, 4.88)])
    for x, z in ((-11.9, -7.71), (-10.26, -7.69), (-10.68, -6.07)):
        m.bun(BLUE_ICE, (x, 22.11, z), (.48, .51, .48), .38, roll(.23), arm)
    m.pin(JADE, (-11.18, 21.89, -6.87), (-11.65, 24.74, -6.87), .39, arm)
    m.pin(MINT, (-11.46, 24.48, -6.87), (-12.94, 24.48, -6.87), .39, arm)


def face(m):
    # Broad, fairly flat cheeks keep the far eye visible at either diagonal.
    center = np.array([.88, 25.64, -1.25])
    rx, ry, rz = 9.19, 6.87, 7.19
    tilt = pitch(.41)
    face_power = .69
    m.oval("head", SKIN, center, (rx, ry, rz), face_power, face_power, 24, 48, tilt)

    def feature(color, x, y, z, radii, curve=0, power=1, angle=0):
        p, n, f = loaf(radii, power, power, 8, 16)
        rot = roll(angle)
        p, n = p @ rot.T, n @ rot.T
        p[:, 1] += curve*p[:, 0]**2
        n[:, 0] -= 2*curve*p[:, 0]*n[:, 1]
        p += (x, y, z)
        a, b = p[:, 0]/rx, p[:, 1]/ry
        # Project the applique and its normals onto the superellipsoid.
        k = 2/face_power
        t = 1 - abs(a)**k - abs(b)**k
        p[:, 2] -= rz*t**(1/k)
        for i, u, r in ((0, a, rx), (1, b, ry)):
            n[:, i] -= n[:, 2]*(rz/r)*u*abs(u)**(k-2)*t**(1/k-1)
        m.add("head", color, (p @ tilt.T+center, unit(n) @ tilt.T, f))

    for s in (-1, 1):
        feature(ROSE, s*5.74, -1.52, -.035, (2.08, 1.75, .31))
        feature(EYE, s*3.22, .48, -.1, (1.02, 1.51, .48), power=.91)
        feature(MILK, s*3.22+.24, 1.04, -.54, (.26, .29, .13))
        feature(STEEL, s*3.47, 3.08, -.09, (1.19, .29, .22), -.29, angle=-.11*s)
        m.bun(SKIN, (.88+s*8.97, 25.23, -2.17), (1.21, 1.87, 1.53), .93, part="head")
        m.bun(GOLD, (.88+s*9.11, 23.88, -2.72), (.69, .69, .68), .95, part="head")
    feature(NOSE, 0, -.77, -.14, (.9, .72, .65))
    feature(SMILE, 0, -2.99, -.14, (2.54, 1.45, .4), .163, .76)
    feature(TONGUE, 0, -3.72, -.48, (1.72, .61, .14), .137)


def hair(m):
    m.oval("head", SHADOW, (.86, 26.25, 1.58), (9.39, 6.63, 6.47), .86, .9, 14, 32)
    for i in range(-2, 3):
        m.oval("head", HAIR if i%2 else "#D3C7C9",
               (.87+3.14*i, 25.06+.22*i*i, 5.77-.5*i*i),
               (2.99, 3.97, 3.09), .93, .93, 10, 16, roll(-i*.31))
    for s in (-1, 1):
        m.bun(HAIR, (.89+s*7.87, 24.95, 2.18), (2.24, 3.16, 2.71), .94, part="head")
        m.bun(HAIR, (.88+s*7.87, 28.59, -3.24), (1.95, 4.01, 2.52),
              .86, roll(s*.31), "head", 16)
        m.bun(CURL, (.88+s*6.61, 31.54, -4.79), (1.69, 3.56, 1.86),
              .89, roll(s*.83), "head", 16)
    for x, y, a, c in ((-2.21, 33.75, -.71, HAIR), (-.14, 33.54, -.56, CURL),
                       (2.04, 33.92, -.7, HAIR)):
        m.bun(c, (x+.76, y, -5.52), (1.68, 2.09, 1.23), .9, roll(a), "head", 16)
    # A broad silver coil emerges through the back of the beanie.
    for dx, h, c in ((-2.32, 2.74, SHADOW), (-1.19, 3.47, HAIR),
                     (0, 3.91, CURL), (1.27, 3.59, HAIR), (2.38, 2.81, SHADOW)):
        m.oval("head", c, (-2.81+dx, 34.09, 5.06), (1.88, h, h),
               .83, .97, 12, 20)


def cap(m):
    # Knit ribs are modelled into a single folded brim. Tilt the fold back
    # above her eyes so the camera can still see them under the awning.
    count = 96
    a = np.arange(count)*tau/count
    rows = []
    profile = [(4.8, -1.05, 0), (5.96, -1.27, .36), (6.23, -.94, .77),
               (6.31, -.51, 1), (6.31, .57, 1), (6.18, .94, .85),
               (5.84, 1.23, .36), (5.71, 1.22, 0), (5.59, 1.93, 0),
               (4.99, 2.91, 0), (4.07, 3.74, 0), (2.51, 4.48, 0), (1.24, 4.7, 0)]
    for r, h, knit in profile:
        radius = r + knit*.16*np.cos(24*a-.39*h)
        z = 1.28*radius*np.sin(a)
        y = 31.04 + h*1.24 - .45*z*min(1, (4.83-h)/2.9)
        rows.append(np.column_stack((1.55*radius*np.cos(a)+.88, y, z+1.02)))
    p = np.array(rows)
    n = unit(np.cross(np.gradient(p, axis=0), np.roll(p, -1, 1)-np.roll(p, 1, 1)))
    for i in range(len(profile)-1):
        c = JADE if i in (0, 7, 8, 9, 10, 11) else MINT
        m.add("head", c, (np.vstack(p[i:i+2]), np.vstack(n[i:i+2]), strips(2, count)))
    j = np.arange(count)
    for i, sign, h in ((0, -1, 30.6), (-1, 1, 37.03)):
        m.add("head", JADE, (np.vstack((p[i], (.88, h, 1.02))),
                            np.vstack((n[i], (0, sign, 0))),
                            np.column_stack((j, (j+1)%count, j*0+count))))


def coffee_vendor():
    m = Truck("coffee_vendor")
    m.roughness = .69
    for build in (dress, arms, face, hair, cap):
        build(m)
    # Match the voxel silhouette exactly, including the tucked-back bun.
    head = [chunk for chunks in m.parts["head"].values() for chunk in chunks]
    points = np.vstack([p for p, _, _ in head])
    low = points.min(0)
    scale = (20, 19, 18) / np.ptp(points, axis=0)
    for p, n, _ in head:
        p[:] = (p - low)*scale + (-9, 19, -9)
        n[:] = unit(n/scale)
    return m


if __name__ == "__main__":
    model = coffee_vendor()
    check_classic(model)
    model.write_glb(OUT / "coffee_vendor.glb")
