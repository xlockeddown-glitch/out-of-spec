"""Rounded operator wardrobe. Run python tools/voxgen/cute414_operator_wear.py
Add --preview to also build dressed operator GLBs in _preview/.
"""
import argparse
import json
from math import cos, pi, sin
from pathlib import Path
import struct

import numpy as np

import cute414_operator as op
from glb_joints import rejoint
from cute414_operator import (A, X, Y, Z, MeshModel, Part, unit, yaw, spin, rings,
                              rotation_to, sweep, BELT, HIDE, SOLE, GOLD, SHINE,
                              CREAM, THREAD, GREY, LENS, SKY)

ROOT = Path(__file__).resolve().parents[2]
HEADS = ("mechanic_cap_goggles", "sun_brim_hat", "canyon_respirator_hood")
TOPS = ("calibration_lab_coat", "mechanic_coverall", "botanist_field_vest")
LEGS = ("mechanic_workpants", "thermal_basalt_greaves", "botanist_waders")
PANELS = ("back_panel", "left_panel", "right_panel")
SLEEVES = ("sleeve_l", "sleeve_r")
# Each of these tops brings its own blanket for the bedroll on the pack.
ROLLS = tuple(f"{name}_roll" for name in TOPS[1:])
LAB_SLEEVES = tuple(f"{TOPS[0]}_{name}" for name in SLEEVES)
# The lower half of each sleeve, on the forearm.
CUFFS = ("cuff_l", "cuff_r")
LAB_CUFFS = tuple(f"{TOPS[0]}_{name}" for name in CUFFS)
# Fixed attachment points of the original panels, in modelling units.
# A change to the cut must not move the rig's rotation centres.
PANEL_PIVOTS = {
    "back_panel": (0, 2.672455, 1.45412),
    "left_panel": (-1.40897, 3.102515, -.06349),
    "right_panel": (1.40897, 3.102515, -.06349),
}
# Finished lower edges, including the rolls, in the seated rig.
LAB_FRONT, LAB_REAR = 1.814914, 1.050823
PANEL_FRONT, PANEL_REAR = 1.816069, .834824
STRAW, BRAID = "#D3B377", "#B08D55"
RUST, PAPER, BAND, LEAF = "#9C4728", "#DCD0B8", "#8A5A3A", "#6E8A4E"
CLAY, SLATE, LAB, BLUE = "#C66240", "#2E3846", "#F3EBDD", "#3F5268"
GREEN, PANTS, OLIVE, WHITE = "#5C7F4F", "#3A4656", "#4F6E48", "#FFFFFF"
SAGE, DENIM, OXBLOOD = "#9BAD71", "#7891A1", "#703529"
BOTH = (-1, 1)


def operator():
    """Build the same surfaces as remote_operator without writing the body file."""
    m = MeshModel("fitting")
    op.hood(m)
    op.portrait(m)
    op.scarf(m)
    op.torso(m)
    for side, sign in op.SIDES:
        op.limbs(m, side, sign)
    op.pack(m)
    del m.parts["eyes_shut"]
    return m


def surface(body, name, columns):
    # The first suit primitive is the unadorned base, before seams and pockets.
    p, n, _ = body.parts[name][op.SUIT][0]
    return (p + op.PIVOTS[name]).reshape(-1, columns, 3), n.reshape(-1, columns, 3)


def radii(grid, y):
    """Interpolate across the body's horizontal superquadric sections."""
    half = np.ptp(grid, axis=1)/2
    return A([np.interp(y, grid[:, 0, 1], half[:, i]) for i in (0, 2)])


def spow(a, e):
    return np.sign(a)*np.abs(a)**e


def angles(count):
    return np.arange(count)*2*pi/count


def oval_ring(rx, y, rz, z=0, e=1, sides=32):
    t = angles(sides)
    return np.c_[rx*spow(np.sin(t), e), np.broadcast_to(y, t.shape),
                 rz*spow(np.cos(t), e)+z]


def loft(d, color, rows, caps=True):
    """Rows travel from bottom to top, starting at the back (+Z)."""
    p = A(rows)
    n = np.cross(np.roll(p, -1, 1)-np.roll(p, 1, 1), np.gradient(p, axis=0))
    if caps:
        n[0], n[-1] = -Y, Y
    elif np.all(p[-1] == p[-1, 0]):
        n[-1] = n[-2].mean(axis=0)
    d.add(color, rings(p, n, caps))


def loop(d, color, path, radius, depth=None, normal=Y, sides=6):
    d.add(color, sweep(np.vstack((path, path[0])), radius, depth, sides, normal, False))


def hat_slope(t):
    # Dip over the ears without lowering the front edge across the eyebrows.
    z = np.cos(t)
    return z+.273*np.exp(-((z+.071)/.503)**2)


def hat_profile(hood, width_scale=1):
    """A shared sweatband shape, high over the brows and low at the nape."""
    w = (hood[:, :, 0].max()+.224)*width_scale
    depth = np.ptp(hood[:, :, 2])*.5+.511
    fall = hat_slope(angles(32))

    def row(y, scale, slope=0, drift=0):
        return oval_ring(w*scale, y-slope*fall, depth*scale, -.035, .84)+width_scale*drift*X

    return row


def goggles(hat, crown):
    # Use a single continuous band on the crown, including the bridge.
    # The eyecups sink into it at the back and land on the peak below.
    band = crown[3]*.62+crown[4]*.38
    loop(hat, BELT, band*[1.015, 1, 1.015], .088, .173, sides=8)
    for s in BOTH:
        d = hat.at((s*.665, 7.414, -2.042), rotation_to((s*.29, .62, -1)))
        # The deep leather skirt reaches the crown even at the higher,
        # slouched corner. Its lower arc beds into the root of the peak.
        profile = [(0, -.51), (.54, -.49), (.608, -.243), (.61, -.068),
                   (.569, -.035), (.576, .104), (.537, .184), (.464, .191),
                   (.433, .153), (.382, .195), (.248, .246), (0, .269)]
        t = angles(20)
        r = np.c_[np.sin(t), 0*t, np.cos(t)]
        p = A([a*r+b*Y for a, b in profile])
        n = A([b*r-a*Y for a, b in np.gradient(profile, axis=0)])
        n[0], n[-1] = -Y, Y
        for i, color in enumerate([SOLE, BELT, HIDE, SOLE, GOLD, GOLD, SHINE, SOLE,
                                   LENS, LENS, LENS]):
            d.add(color, rings(p[i:i+2], n[i:i+2]))
        d.line(SKY, [(.308*sin(t), .234, .308*cos(t))
                     for t in np.linspace(-1.4, -.32, 6)], .043, 6, Y)
        for a in (0, 2.1, 4.2):
            d.dot(SHINE, (.573*sin(a), .042, .573*cos(a)), .054, 6)


def mechanic_cap(d, hood):
    row = hat_profile(hood, .92)

    # The band follows the hood. The soft top falls to one side.
    crown = [row(5.93, .83, .776), row(5.99, .96, .805), row(6.15, .99, .8),
             row(6.42, 1, .707), row(6.729, 1.042, .466, .031),
             row(6.955, 1.091, .291, .145), row(7.247, 1.049, .136, .264),
             row(7.524, .909, .043, .346), row(7.71, .74, .008, .402),
             row(7.788, .46, 0, .521), row(7.805, .203, 0, .633)]
    for r, sag in zip(crown[4:], (.096, .203, .176, .072, -.059, -.043, -.015)):
        r[:, 1] -= sag*np.sin(angles(len(r)))
    loft(d, RUST, crown)
    loop(d, OXBLOOD, row(6.018, .959, .803), .064)
    # The peak arches over the hair and dips towards the tip.
    t = angles(32)

    def peak(k, dy):
        return oval_ring(1.58*k, 6.866-.208*np.sin(t)**2*k*k+.081*k*np.cos(t)+dy,
                         .869*k, -1.818, .84)
    loft(d, RUST, [peak(.27, -.127), peak(.89, -.103), peak(1, -.045),
                   peak(.994, .039), peak(.884, .101), peak(.27, .125)])
    loop(d, OXBLOOD, peak(1, -.022), .044)
    button = (.582, 7.817, -.035)
    d.oval(OXBLOOD, button, (.18, .083, .18))
    for i in (-5, 5, 16):
        path = [button]+[r[i] for r in crown[:3:-1]]+[row(6.686, 1.015, .579)[i]]
        d.line(RUST, path, .039, 6, X)
    goggles(d, crown)
    tab = d.at((0, 5.86, 2.072), spin(-.18))
    tab.pad(OXBLOOD, (0, 0, 0), (.523, .4, .111), .72, 16)
    badge = tab.at((0, 0, .135), spin(-.933))
    badge.pad(SHINE, (0, -.079, 0), (.079, .298, .049), .84)
    badge.pad(SHINE, (0, -.301, 0), (.109, .11, .05), 1)
    badge.pad(OXBLOOD, (0, -.301, .047), (.043, .043, .015), 1, 8)
    badge.line(SHINE, [(.155*cos(t), .226+.155*sin(t), 0)
                       for t in np.linspace(.57, -pi-.57, 10)], .075, 7)


def sun_hat(d, hood):
    row = hat_profile(hood)

    crown = [row(5.988, .94, .81), row(6.132, 1, .81),
             row(6.537, 1, .671), row(6.891, .977, .52),
             row(7.18, .921, .338), row(7.494, .833, .177),
             row(7.713, .677, .072), row(7.885, .392, .023), row(7.942, .206)]
    # Ease the crown over the high curl on the right.
    t = angles(32)
    slant = np.maximum(0, np.sin(t+.13))**3
    for r, height in zip(crown[4:], (.223, .291, .179, .05, 0)):
        r[:, 1] += height*slant
        r[:, 0] += .741*height*slant
    loft(d, STRAW, crown)
    # Follow the crown upwards at the temples without dipping through
    # the underside of the raised brim.
    ribbon = row(6.728, .999, .494)
    ribbon[:, 1] += .113*np.sin(t)**4
    loop(d, "#603829", ribbon, .084, .299, sides=10)
    loop(d, HIDE, ribbon*[.993, 1, .993]+.234*Y, .048)

    # A continuous oval in plan. Blend the sloping sweatband into a
    # shallower outer wave, curled up at the nape and dipped at the brow.
    a = angles(56)
    z = np.cos(a)
    root = 6.243-.726*z+.026*z*z
    edge = 6.527-.376*z-.068*z*z+.099*np.sin(2*a)-.068*np.sin(a)

    def brim(k, dy):
        y = root+(edge-root)*k**1.85+dy
        return oval_ring(1.91+.29*k, y, 1.865+.738*k, -.035-.063*k, .84-.065*k, len(a))

    # Roll the binding into the brim itself so the silhouette has no knots.
    lip = A([brim(0, -.08), brim(.53, -.107), brim(.89, -.093),
             brim(.982, -.056), brim(1, 0), brim(.968, .065),
             brim(.874, .102), brim(.53, .115), brim(0, .09)])
    n = np.cross(np.roll(lip, -1, 1)-np.roll(lip, 1, 1), np.gradient(lip, axis=0))
    for start, stop, col in [(0, 3, STRAW), (3, 5, BRAID), (5, 8, STRAW)]:
        d.add(col, rings(lip[start:stop+1], n[start:stop+1]))

    def plait(path, tilt):
        # Wind two thick strands around the same closed centreline.
        radial = np.c_[np.sin(t), 0*t, np.cos(t)]
        outward = sin(tilt)*Y+cos(tilt)*radial
        across = unit(np.cross(outward, np.gradient(path, axis=0)))
        path = path+.014*outward
        twist = .05*(np.sin(8*t)[:, None]*outward+np.cos(8*t)[:, None]*across)
        loop(d, BRAID, path+twist, .066, sides=5)
        loop(d, BRAID, path-twist, .066, sides=5)

    for i, tilt in ((4, .48), (6, .99), (7, 1.37)):
        plait(crown[i], tilt)
    sprig = d.at((1.155, 6.169, 1.878), yaw(.565)@spin(-.594))
    sprig.line("#52583B", [(0, 0, 0), (0, .42, .107), (.144, .933, .131)], .064, 6)
    for i, (x, y, a) in enumerate([(-.226, .415, 1.15), (.323, .569, -1.29),
                                   (-.128, .853, .65), (.211, 1.122, -.21)]):
        sprig.oval(LEAF if i%2 else SAGE, (x, y, .117), (.242, .427, .157),
                   .88, .95, 6, 10, spin(a))
    sprig.pad(GOLD, (0, .086, .145), (.156, .16, .076), 1)


def canyon(d, hood, normals):
    # Offset along the actual slouched hood normals, including the tucked nape.
    shell = hood+normals*.144
    # Size from the original cut, independently of the body's own rim.
    # This keeps the two opening enlargements from accumulating.
    t = angles(32)
    radial = np.c_[np.sin(t), np.cos(t), 0*t]
    rim = radial*[1.646, 1.455, 0]
    rim[:, 0] *= 1-.108*np.cos(t)
    rim += [0, 5.911, -1.278]+.15*unit(rim)
    rim[:, 2] += .204*np.maximum(0, -np.cos(t))**6
    shell[0] = rim
    # Blend into the unchanged crown at the temples. Derive the first
    # three normals from this cut, independent of the hood's inner roll.
    shell[2] = hood[2]+.144*unit(radial-.22*Z)
    shell[1] = .63*rim+.37*shell[2]
    around = np.roll(shell, -1, 1)-np.roll(shell, 1, 1)
    normals = normals.copy()
    normals[:3] = unit(np.cross(np.gradient(shell, axis=0)[:3], around[:3]))
    d.add(CLAY, rings(shell, normals))
    # The chin recedes behind the mask. Subdivide the binding for a
    # smooth curve in profile and along the temples.
    mid = (rim+np.roll(rim, -1, 0))*.5
    roll = np.stack((rim, mid+.008*radial), axis=1).reshape(-1, 3)
    loop(d, CREAM, roll-.087*Z, .145, .169, Z, 10)
    path = np.vstack((shell[:-1, 0], shell[::-1, 16]))
    guide = np.vstack((normals[:-1, 0], normals[::-1, 16]))
    d.strap(CREAM, path+.006*guide, .344, guide, .052)
    # The mask band climbs above the ears before meeting at the rear keeper.
    for s in BOTH:
        idx = s*A([10, 10, 9, 8, 8, 8, 8, 8, 8, 8, 8])
        k = np.arange(len(idx))
        ns = normals[k, idx]
        pts = shell[k, idx]+ns*.052
        pts[2, 1] += .051
        pts[3, 1] -= .091
        d.strap(BELT, pts, .342, ns, .095)
        d.strap(HIDE, [pts[0], (1.388*s, 5.448, -1.5), (.88*s, 5.312, -1.792),
                       (.596*s, 5.291, -1.897)], .265, Z, .079)
    d.pad(HIDE, (0, 5.89, 2.105), (.487, .237, .091))
    d.buckle((0, 5.89, 2.207), .671, .439, .078)
    # Scalloped cape yoke, cut short at the bedroll.
    t = np.linspace(-2.43, 2.43, 27)
    def cape(a, u):
        r = 1.34+.428*u+.056*cos(a*6)*u
        return A([sin(a)*r, 5.416-.82*u+.73*max(0, cos(a))**1.2*u
                  +.056*cos(a*6)*u+.247*sin(a)**10*u, cos(a)*(r+.063)])
    grid = A([[cape(a, u) for a in t] for u in (0, .34, .75, 1)])
    sheet(d, CLAY, grid, Z)
    d.line(OXBLOOD, grid[-1], .071, 6, Y)
    d.stitches(lambda u: cape((u-.5)*4.86, .886)+.044*Y, 31, .031, CREAM, Y)
    d.pad(SLATE, (0, 5.286, -1.839), (.649, .403, .288), .76, 16)
    d.oval(SLATE, (0, 5.54, -1.817), (.31, .225, .227))
    for k in range(3):
        d.pad("#162531", (0, 5.129+.128*k, -2.131), (.171, .038, .021), .8, 8)
    for s in BOTH:
        f = d.at((s*.632, 5.226, -1.967), yaw(-s*.386))
        for col, z, r, dep in [(SLATE, 0, .36, .212), (GOLD, -.188, .315, .091),
                                (GREY, -.263, .253, .049), (SLATE, -.309, .19, .027)]:
            f.pad(col, (0, 0, z), (r, r, dep), 1, 16)
        for k in BOTH:
            f.pad(GREY, (.062*k, 0, -.339), (.023, .163, .019), .7, 8)


def sheet(d, color, p, outward):
    """Lined patch with smooth normals derived from the draped grid."""
    rows, cols, _ = p.shape
    n = unit(np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0)))
    if n[rows//2, cols//2]@outward < 0:
        n = -n
    i = np.arange((rows-1)*cols).reshape(-1, cols)[:, :-1].ravel()
    f = np.vstack((np.c_[i, i+1, i+cols], np.c_[i+1, i+cols+1, i+cols]))
    d.add(color, (p.reshape(-1, 3), n.reshape(-1, 3), f))
    # The inner face can be seen under the hem when the player sits.
    lining = p-.028*n
    d.add(color, (lining.reshape(-1, 3), -n.reshape(-1, 3), f))


def snap(d, center, radius=.088):
    d.pad(GOLD, center, (radius, radius, radius*.5), 1, 8)
    d.pad(SHINE, A(center)-Z*radius*.43, (radius*.67, radius*.67, radius*.245), 1, 7)


def outer_pocket(d, col, flap, x, y, z, width=.357, height=.294):
    p = d.at((x, y, z))
    p.pad(col, (0, 0, 0), (width, height, .145), .51, 9)
    p.pad(flap, (0, height*.556, -.125), (width*1.018, height*.49, .072), .56, 9)
    snap(p, (0, height*.313, -.192), .073)


def gusset(d, color, front, back):
    # A high armhole and a short vent over the swinging cargo pocket.
    u = np.linspace(0, 1, 6)[None, :, None]
    p = (1-u)*front[3:7, None, :] + u*back[2:6, None, :]
    curve = np.sin(pi*u[0, :, 0])
    p[:, :, 0] += .014*curve
    p[:, :, 1] += A([-.31, -.08, .035, .14])[:, None]*curve
    sheet(d, color, p, X)
    for edge in (p[0], p[-1]):
        d.line(color, edge, .045, 5, X)


def shoulder(d, color, front, back, height):
    # Bridge the two actual neck edges under the scarf. The entire rounded
    # shoulder travels with the arm, including during a high reach.
    u = np.linspace(0, 1, 7)[:, None, None]
    cloth = (1-u)*front+u*back[-len(front):]
    cloth += np.sin(pi*u)*(.056*X+height*Y)
    sheet(d, color, cloth, Y)


def sleeve(d, outer):
    # In the tilted frame of the upper-arm superellipsoid. The turned
    # cuff is longer at the back, cut high on the inside of the elbow.
    t = angles(32)
    front = np.clip(.18-np.cos(t), 0, 1)
    scoop = .6*front**.9
    rows = []
    # The last two columns offset the outer coat radially at the roll,
    # then vertically over the shoulder to separate the layers at the pole.
    for y, radius, rise, dr, dy in [
            (-.494, .676, 1, .201, -.022), (-.526, .707, 1, .175, -.021),
            (-.485, .753, 1, .147, -.014), (-.416, .772, 1, .133, 0),
            (-.228, .763, .951, .135, 0), (-.161, .73, .937, .141, .021),
            (-.144, .701, .931, .157, .064), (-.072, .692, .874, .148, .069),
            (.142, .693, .642, .127, .052), (.463, .646, .27, .117, .052),
            (.684, .587, .087, .109, .066), (.854, .503, 0, .094, .083),
            (.99, .385, 0, .064, .106), (1.078, .217, 0, .043, .114),
            (1.105, .081, 0, .014, .12), (1.11, 0, 0, 0, .12)]:
        r = radius+dr*outer
        rows.append(oval_ring(r, y+dy*outer+rise*scoop, r, sides=len(t)))
    p = A(rows)
    n = np.cross(np.roll(p, -1, 1)-np.roll(p, 1, 1), np.gradient(p, axis=0))
    n[-1] = Y
    cuff = WHITE if outer else "#FFF9ED"
    # Show the inside of the roll on raised arms.
    d.add(cuff, rings(p[:7], n[:7]))
    lining = p[:7]-.009*unit(n[:7])
    lining[0] = p[0]
    d.add(cuff, rings(lining, -n[:7]))
    d.add(WHITE if outer else LAB, rings(p[6:], n[6:]))


def cuff(d, outer):
    # In the tilted frame of the forearm. It starts inside the upper sleeve
    # and ends in a turned cuff over most of the suit's fleece.
    rows = [oval_ring(radius+.06*outer, y, radius+.06*outer, sides=24) for y, radius in [
        (-.31, .7), (-.41, .715), (-.45, .745), (-.4, .777), (-.17, .777),
        (-.09, .762), (-.05, .726), (.12, .68), (.3, .632), (.42, .57)]]
    loft(d, WHITE if outer else "#FFF9ED", rows[:6], False)
    loft(d, WHITE if outer else LAB, rows[5:], False)


def elbow(d, outer):
    # In the frame of the upper arm, but it turns with the forearm. It fills the
    # cutout of the upper sleeve on a straight arm and slides up inside when it bends.
    t = np.linspace(.42*pi, 1.58*pi, 12)
    ring = np.c_[np.sin(t), 0*t, np.cos(t)]
    p = A([(.72+.08*outer)*ring+y*Y for y in (.3, -.16, -.62)])
    n = np.broadcast_to(ring, p.shape)
    i = np.arange(2*len(t)).reshape(2, -1)[:, :-1].ravel()
    f = np.vstack((np.c_[i, i+len(t), i+1], np.c_[i+1, i+len(t), i+len(t)+1]))
    a, b, c = p.reshape(-1, 3)[f[0]]
    if np.cross(b-a, c-a)@ring[0] < 0:
        f = f[:, ::-1]
    d.add(WHITE if outer else LAB, (p.reshape(-1, 3), n.reshape(-1, 3), f))


def blanket(d, color, stripe):
    """Wraps the bedroll between its two straps, which stay on top."""
    for low, high in [(-1.45, -.98), (-.62, .62), (.98, 1.45)]:
        middle, half = (low+high)/2, (high-low)/2
        fold = [(-1, .9), (-1, .97), (-.93, 1), (.93, 1), (1, .97), (1, .9)]
        for tint, width, radius, outline in [(color, half, op.ROLL_R+.035, fold),
                                             (stripe, half*.36, op.ROLL_R+.045, [(-1, 1), (1, 1)])]:
            a = angles(24)
            loft(d, tint, [np.c_[0*a+middle+x*width, op.ROLL_Y+r*radius*np.cos(a),
                                 op.ROLL_Z+r*radius*np.sin(a)] for x, r in outline], False)


def jacket(d, torso, col, opening, hem, back):
    """Rounded fronts tuck under the scarf and cut away at the thigh."""
    for s in BOTH:
        half = d.at((0, 0, 0), np.diag([s, 1, 1]))
        rows = []
        for y, extra, ease in [(4.404, .089, .247), (4.139, .103, .245),
                               (3.831, .073, .245), (3.53, .054, .362),
                               (3.26, .055, .43), (2.913, .074, .426),
                               (2.63, .14, .5), (2.305, .157, .553),
                               (hem, .139, .56)]:
            w, r = radii(torso, max(y, 2.56))
            edge = opening+.177*max(0, y-3.43)+.76*max(0, 2.384-y)
            t = np.linspace(0, 1, 10)
            x = edge+(w+extra-edge)*np.sin(t*pi/2)
            cutaway = np.clip((3.552-y)*1.507, 0, 1)
            z = -(r+ease)*(1-.067*t**2-(.46-.28*cutaway)*t**8)
            height = y+(.13*t**6+.24*(1-t)**3)*(y==hem)-.21*t**4*(y>4.3)
            rows.append(np.c_[x, height, z])
        p = A(rows)
        sheet(half, col, p, -Z)
        gusset(half, col, p[:, -1], back[:, -1])
        half.line(col, p[:, 0], .055, 6, Z)
        half.line(col, p[-1], .061, 7, Y)
        half.line(col, p[:, -1], .047, 6, X)
        half.line(col, p[0], .046, 6, Y)


def tails(d, col, hem, panel=False, roll=False):
    """Drape both halves over the belt and open a vent below the pack."""
    t = np.linspace(0, 1, 12 if roll else 16)
    # Concentrate samples at the vent and let the last few turn under the arms.
    a = t**1.48*pi/2
    rows = []
    sections = [(4.415, 1.04, .88), (4.03, 1.23, .97),
                (3.53, 1.34, 1.024), (3.26, 1.39, 1.052),
                (2.913, 1.423, 1.086), (2.63, 1.433, 1.069),
                (2.36, 1.446, 1.015), (2.08, 1.453, 1.044)]
    if not roll:
        sections.append((1.643, 1.466, 1.028))
        sections.append((1.372, 1.478, 1.031))
    else:
        sections.append(((2.08+hem)/2, 1.453, 1.032))
    sections.append((hem, 1.458 if roll else 1.496, 1.038))
    for y, width, depth in sections:
        drop = np.clip((2.38-y)/(2.38-hem), 0, 1)
        # Cut back at the armhole and at the swinging thigh pocket.
        if panel:
            width = np.clip(width+.242, 1.54, 1.676)
            depth += .288+.121*np.clip((2.74-y)/.38, 0, 1)
            side = np.interp(y, [1.63, 2.36, 2.913, 3.62, 4.108], [.935, .878, .46, .46, .905])
        elif not roll:
            width = np.interp(y, [1.1, 2.36, 2.91, 3.26, 3.53, 4.03, 4.415],
                              [1.405, 1.411, 1.493, 1.406, 1.34, 1.23, 1.04])
            side = np.interp(y, [1.1, 1.64, 2.36, 2.63, 2.91], [.855, .998, .963, .68, .28])
        else:
            side = np.interp(y, [2.038, 2.6], [.74, .28])
        gap = (.15 if panel else .1)*drop**1.13
        x = gap+(width-gap)*np.sin(a)**.79
        z = side+(depth-side)*np.cos(a)**.72
        if roll:
            z += drop**1.6*(.062*np.sin(4*pi*t-.78)-.008)*np.cos(a)
            height = y+drop**3*(.12*(1-t)**6+.286*t**6-.036*np.sin(4*pi*t-.78))
        else:
            # Sweep the tails back from the hip. Hold the side seam in
            # under the tool bags, then let it billow once past the bags.
            flare = np.clip((2.63-y)/1.52, 0, 1)
            ease = np.clip((1.5-x)/.55, 0, 1)
            ease = ease*ease*(3-2*ease)
            z += (.612+.128*panel)*flare*ease
            if not panel:
                z += np.interp(y, [1.1, 1.37, 1.85, 2.36, 2.63], [.033, .11, .139, .078, 0])
            z += (1-ease)*np.interp(y, [1.1, 1.65, 2.1, 2.63],
                                    [.493, .176, .11, 0])
            if panel:
                z += .176*np.clip((1.83-y)/.42, 0, 1)*(1-ease)
                z += .076*np.clip((2.64-y)/.4, 0, 1)*ease
            # Broad folds start faintly at the waist, and round over
            # towards the outer corner as the tails separate.
            fold = np.sin(3.25*pi*t-.94)
            z += flare**1.12*(.165*fold+.051)*np.cos(a)
            z -= .044*drop**2*ease
            height = y+drop**3*(.147*(1-t)**5+.166*t**4-.072*fold)
        rows.append(np.c_[x, height, z])
    p = A(rows)
    if not roll:
        p[0, :, 1] = 4.121+.048*panel-(.235-.1*panel)*t**3
        p[0, :, 2] += .062*(1-t*t)
        p[1, :, 1] = 3.826+.088*panel-.1*t**2
        finish_hem(p, PANEL_REAR if panel else LAB_REAR, .078)
    for s in BOTH:
        half = d.at((0, 0, 0), np.diag([s, 1, 1]))
        sheet(half, col, p, Z)
        half.line(col, p[-1], .066 if roll else .078, 7, Y)
        if roll:
            half.line(col, p[6:, 0], .044, 6)
        else:
            half.line(col, p[6:, 0], .058, 7, X)
            half.line(col, np.vstack((p[0, ::2], p[0, -1])), .053, 6, Y)
        half.line(col, p[:, -1], .036, 6, X)
        if roll:
            half.line(SAGE, p[-1]+.074*Y, .04, 6, Y)
    return p


def finish_hem(grid, bottom, radius):
    """Set the bottom of the rolled edge, including its rounded section."""
    hem = grid[-1]
    edge, _, _ = sweep(hem, radius, sides=7, normal=Y)
    hem[:, 1] += bottom-edge[:, 1].min()


def coat_front(d, back, outer):
    """Shared cut for the lab coat and the larger, dyeable overcoat."""
    col = WHITE if outer else LAB
    # Centre opening, fullness over the belt and turn under the arm.
    t = np.linspace(0, 1, 13)
    a = t*pi/2
    fold = np.sin(3.16*pi*t+.063)
    rows = []
    for y, edge, width, depth, side in [
            (4.31, .914, 1.26, 1.016, .596),
            (3.968, .86, 1.311, 1.141, .504),
            (3.679, .807, 1.362, 1.214, .368),
            (3.53, .741, 1.407, 1.269, .332),
            (3.26, .695, 1.417, 1.33, .325),
            (2.913, .692, 1.446, 1.377, .322),
            (2.63, .691, 1.47, 1.394, .321),
            (2.328, .712, 1.485, 1.409, .612),
            (2.091, .783, 1.503, 1.436, .738),
            (1.872, .902, 1.518, 1.472, .814)]:
        flare = np.clip((2.64-y)/.77, 0, 1)
        if outer:
            width = min(1.761, width+.259)
            edge += -.009+.034*flare
            depth += np.interp(y, [1.88, 2.86, 3.67, 4.31], [.469, .477, .638, .79])
            side += .211+.177*max(0, y-3.4)
        else:
            width += np.interp(y, [2.33, 2.63, 2.91, 3.26], [-.053, .015, .05, 0])
            side += np.interp(y, [1.872, 2.328, 2.63, 2.91], [.41, .561, .558, 0])
            depth += np.interp(y, [1.872, 2.328, 2.63], [.101, .074, 0])
        edge -= .1
        x = edge+(width-edge)*np.sin(a)
        z = -depth+(depth-side)*(1-np.cos(a))**1.74
        z -= .061*np.sin(2*a)+flare**1.25*.07*fold*np.cos(a)
        height = y+flare**3*(.227*(1-t)**5+.196*t**5)
        # Scoop the neckline away from the scarf.
        neck = np.clip((y-3.53)/.78, 0, 1)
        height -= neck*(.437-.145*outer+(.357+.116*outer)*(1-t)**3)
        z -= neck*(.372-.219*outer)*(1-t)**2
        x += neck*(.098 if outer else .058)*(1-t)**2
        if not outer:
            z -= .121*np.exp(-((y-3.51)/.33)**2)*(1-t)**2
        rows.append(np.c_[x, height, z])
    p = A(rows)
    finish_hem(p, PANEL_FRONT if outer else LAB_FRONT, .076)
    sheet(d, col, p, -Z)
    # End the side seam above the cargo pocket, with an arched vent.
    u = np.linspace(0, 1, 7)[None, :, None]
    side = (1-u)*p[3:6, None, -1]+u*back[2:5, None, -1]
    side += np.sin(pi*u)*(.028*X+A([-.31, -.04, .043])[:, None, None]*Y)
    sheet(d, col, side, X)
    for seam in [side[0], side[-1]]:
        d.line(col, seam, .045, 6, X)
    shoulder(d, col, p[0, 8::2], back[0], .034 if outer else .019)
    d.line(col, p[:, 0], .071, 7, Z)
    d.line(col, p[-1], .076, 7, Y)
    d.line(col, p[:, -1], .046, 6, X)
    d.line(col, p[0], .054, 6, Y)

    # Roll the lapel forward below the wrap (underside y = 3.94).
    # Taper it back into the opening above the pocket.
    lapel = A([(1.35, 3.409, -1.026), (1.271, 3.439, -1.219),
               (1.111, 3.421, -1.379), (.976, 3.321, -1.438),
               (.856, 3.163, -1.471), (.773, 2.997, -1.462),
               (.725, 2.901, -1.417)])
    if outer:
        lapel += [.047, 0, -.606]
    collar = sweep(lapel, [.065, .12, .166, .225, .181, .092, .04],
                   [.093, .129, .144, .149, .131, .102, .062], 12, Z)
    assert collar[0][:, 1].max() <= 3.9396-.35
    d.add(WHITE if outer else "#FFF9ED", collar)

    # Drape the pocket over the actual panel, including the turned top.
    def patch(y, width, height, offset, color):
        angle = angles(16)
        rows = []
        for scale, puff in [(1, -.051), (.992, .044), (.87, .097), (.52, .118), (0, .132)]:
            x = 1.076+.072*outer+scale*width*spow(np.sin(angle), .6)
            h = y+scale*height*spow(np.cos(angle), .6)+.093*(x-1)
            depth = A([np.interp(x, row[:, 0], row[:, 2]) for row in p])
            z = A([np.interp(v, p[::-1, 5, 1], zrow[::-1]) for v, zrow in zip(h, depth.T)])
            rows.append(np.c_[x, h, z-offset-puff])
        loft(d, color, rows, caps=False)

    patch(2.561, .321, .323, 0, col)
    patch(2.817, .342, .087, .062, WHITE if outer else "#DED3BE")


def lab_coat(d):
    back = tails(d, LAB, 1.118)
    for s in BOTH:
        half = d.at((0, 0, 0), np.diag([s, 1, 1]))
        coat_front(half, back, False)
        p = half.at((1.079, 2.565, -1.464), spin(.065))
        if s < 0:
            pencil = p.at((.043, .387, .022), spin(-.14))
            pencil.line(CLAY, [(0, -.195, 0), (0, .327, 0)], .075, 8, X)
            pencil.line(GOLD, [(0, .268, 0), (0, .357, 0)], .081, 8, X)
            pencil.dot("#C9796C", (0, .369, 0), .078)
        else:
            tape = p.at((0, .332, -.014), spin(.158))
            tape.pad(GOLD, (0, 0, 0), (.269, .21, .091))
            tape.pad(THREAD, (0, 0, -.073), (.212, .178, .06))
            for i in range(-2, 3):
                tape.line(BELT, [(.073*i, .053, -.137), (.073*i, .146, -.137)], .016, 4)


def coverall(d, torso):
    w, r = radii(torso, 3.4)
    d.pad(BLUE, (0, 3.212, -r-.203), (w*1.049, .575, .191), .41, 20)
    d.pad(BLUE, (0, 2.594, -1.041), (1.365, .385, .225), .44, 16)
    outer_pocket(d, BLUE, "#536B81", 0, 3.351, -1.314, .434, .228)
    for s in BOTH:
        half = d.at((0, 0, 0), np.diag([s, 1, 1]))
        half.strap(BLUE, [(1.013, 4.45, -.49), (.974, 4.25, -.92), (.886, 3.943, -1.08),
                          (.756, 3.675, -1.296), (.688, 3.484, -1.346)], .46, Z, .094)
        snap(half, (.714, 3.547, -1.423), .162)
    # Flatten the belt against the lumbar curve under the outer panel.
    belt = oval_ring(1.406, 2.71, 1.314, -.054, .61)
    belt[:, 2] -= .212*np.maximum(belt[:, 2], 0)
    loop(d, BELT, belt, .103, .214, sides=8)
    d.pad(HIDE, (0, 2.71, -1.459), (.375, .206, .066))
    d.buckle((0, 2.71, -1.536), .619, .363, .069)
    for s in BOTH:
        outer_pocket(d, HIDE, BAND, .935*s, 2.43, -1.293, .367, .32)


def vest(d, torso):
    back = tails(d, GREEN, 1.74, roll=True)
    jacket(d, torso, GREEN, .143, 2.023, back)
    for s in BOTH:
        half = d.at((0, 0, 0), np.diag([s, 1, 1]))
        half.strap(SAGE, [(.59, 4.332, -1.031), (.387, 3.906, -1.176),
                          (.172, 3.536, -1.287), (.166, 2.916, -1.336)], .135)
        outer_pocket(half, OLIVE, LEAF, .796, 3.355, -1.294, .392, .258)
        outer_pocket(half, GREEN, LEAF, .819, 2.539, -1.344, .453, .332)
        outer_pocket(half, OLIVE, GREEN, .243, 2.484, -1.377, .189, .304)
        packet = half.at((.844, 3.691, -1.303), spin(s*.171))
        packet.pad(PAPER, (0, 0, 0), (.225, .234, .05), .29)
        packet.pad(CLAY if s>0 else GOLD, (0, .178, -.046), (.209, .047, .019))
        packet.oval(LEAF, (0, .049, -.051), (.108, .065, .029), rot=spin(.573))


def panels(m):
    back = tails(Part(m, PANELS[0]), WHITE, .902, panel=True)
    for name, s in zip(PANELS[1:], BOTH):
        half = Part(m, name, rot=np.diag([s, 1, 1]))
        coat_front(half, back, True)


def trouser(d, leg, color, top, extra, start=.877):
    # Ease towards the outside of the thigh, keeping a channel between legs.
    rows = []
    for y, puff in [(.877, -.071), (.982, -.025), (1.213, .024), (1.423, .071),
                    (1.751, .098), (2.097, .092), (top-.065, .051), (top, -.007)]:
        if y < start:
            continue
        w, r = radii(leg, np.clip(y, 1.378, 2.39))
        ease = puff+extra
        ring = oval_ring(w+ease, y, r+ease+.038, -.026, .761, 24)
        ring[:, 0] = np.maximum(ring[:, 0], -.706)
        rows.append(ring)
    loft(d, color, rows)
    # Enclose the raised cargo pocket of the suit.
    pocket = d.at((.597, 1.841, -.344), yaw(.55))
    pocket.oval(color, (0, 0, 0), (.321, .431, .431), .44, .42, 6, 12)


def workpants(d, leg):
    trouser(d, leg, PANTS, 2.729, .021)
    d.oval(DENIM, (.075, 1.028, -.011), (.79, .248, .862), .48, .876, 6, 20)
    loop(d, "#ADBFBE", oval_ring(.791, 1.132, .855, -.011, e=.876, sides=20)+.075*X, .058)
    d.pad(SLATE, (-.037, 1.665, -.761), (.443, .416, .174), .649, 16)
    d.pad("#566575", (-.037, 1.661, -.884), (.381, .341, .088), .653, 16)
    d.line(DENIM, [(-.34, 1.639, -.959), (-.037, 1.612, -.979),
                   (.266, 1.639, -.959)], .031)
    # Tuck the loose end under the coat vent.
    d.strap(HIDE, [(.339, 2.226, .701), (.48, 1.864, .723), (.57, 1.503, .639),
                   (.756, 1.697, .365), (.822, 1.866, .121), (.733, 2.163, .012)],
            .241, Z, .077)
    d.dot(SHINE, (.397, 2.174, .73), .079)


def boot_section(y, width, toe, heel, offset=.05):
    """Asymmetric instep and heel, centred on the operator's boot."""
    row = oval_ring(width, y, (heel+toe)/2, (heel-toe)/2, .76, 24)
    row[:, 0] += offset
    return row


def greaves(d, leg):
    # Tuck the trousers under a single wrap which narrows at the ankle.
    trouser(d, leg, OXBLOOD, 2.682, .008, start=1.213)
    # The rim dips at the sides over the original boot buckle.
    a = angles(24)
    dip = .225*np.exp(-((np.cos(a)+.514)/.402)**2)
    cuff = boot_section(.724-dip, .747, 1.328, .716, .024)
    loft(d, RUST, [boot_section(.643-dip, .642, 1.199, .647), cuff,
                   boot_section(.825, .762, 1.266, .761, .021),
                   boot_section(1.064, .779, 1.087, .803),
                   boot_section(1.274, .788, .966, .838),
                   boot_section(1.55, .814, .925, .86),
                   boot_section(1.725, .835, .904, .878),
                   boot_section(1.795, .761, .857, .803)])
    loop(d, SOLE, cuff, .058, .089, sides=8)
    # One wide canvas strap passes behind the round knee cup.
    strap = boot_section(1.45-.321*np.cos(a), .874, .937, .843, .089)
    loop(d, CREAM, strap, .067, .183, sides=10)
    d.pad(BELT, (.13, 1.123, .911), (.342, .19, .052))
    d.buckle((.13, 1.123, .975), .523, .328, .074)
    d.oval(SOLE, (0, 1.719, -.885), (.649, .636, .259), .9, 1, 8, 20)
    d.oval(RUST, (0, 1.734, -1.005), (.56, .563, .268), .92, 1, 8, 20)
    for s in BOTH:
        d.dot(SHINE, (s*.552, 1.613, -1.088), .076, 8)


def waders(d, leg):
    trouser(d, leg, GREEN, 2.552, .014, start=1.751)
    # Fold the cuff over a broad leather cinch. Offset the brass keeper
    # towards the outside of the knee to clear the front pouch.
    loft(d, SAGE, [boot_section(1.73, .81, .922, .875, .072),
                   boot_section(1.802, .853, .964, .89, .079),
                   boot_section(2.114, .85, .959, .89, .079),
                   boot_section(2.22, .807, .897, .825, .073)])
    strap = boot_section(1.877, .854, .975, .904, .079)
    strap[:, 1] -= .092*strap[:, 0]
    loop(d, BELT, strap, .061, .148, sides=8)
    keeper = d.at((.492, 1.83, -.916), yaw(-.399)@spin(-.087))
    keeper.pad(BELT, (0, 0, 0), (.314, .166, .077), .64, 10)
    keeper.buckle((0, 0, -.093), .498, .293, .062)

    # Cinch above the heel, then bell out around the underlying wool cuff.
    a = angles(24)
    ankle = boot_section(.794-.12*np.cos(a), .73, 1.13, .713, .024)
    # The cap shares its boundary with the upper, so it has no loose
    # corners and follows the rise of the instep in side view.
    foot = A([boot_section(.325, .741, 1.631, .771, .027),
              boot_section(.455, .756, 1.689, .811, .026),
              boot_section(.569, .751, 1.676, .817, .024),
              boot_section(.676-.048*np.cos(a), .741, 1.586, .802, .023),
              boot_section(.748-.081*np.cos(a), .729, 1.403, .767, .023),
              ankle])
    normals = np.cross(np.roll(foot, -1, 1)-np.roll(foot, 1, 1), np.gradient(foot, axis=0))
    points, normals, faces = rings(foot, normals)
    sector = faces[:, 0] % len(a)
    toe = (sector >= 7) & (sector < 17)
    d.add("#C69970", (points, normals, faces[toe]))
    d.add(GREEN, (points, normals, faces[~toe]))
    loft(d, OLIVE, [ankle, boot_section(.89+.086*np.maximum(0, -np.cos(a)),
                                       .673, 1.048, .683, .022),
                    boot_section(1.062, .775, .987, .789, .042),
                    boot_section(1.345, .812, .95, .853),
                    boot_section(1.818, .853, .929, .872)], caps=False)
    d.pad(SAGE, (.057, 1.395, .822), (.35, .227, .083), .64, rot=spin(.143))

    # A pale welt over a chocolate tread.
    welt = boot_section(.37, .779, 1.717, .853, .031)
    loft(d, op.BOOT, [boot_section(.006, .714, 1.596, .81, .026),
                      boot_section(.097, .768, 1.681, .858, .026),
                      boot_section(.26, .784, 1.72, .869, .03),
                      welt, boot_section(.396, .742, 1.62, .806)])
    loop(d, CREAM, welt, .052, .074, sides=6)
    d.pad(op.TOE, (.054, .598, .759), (.524, .201, .127), .683)


def make(m, body):
    hood, n = surface(body, "hood_suit", 32)
    torso, _ = surface(body, "torso_suit", 21)
    mechanic_cap(Part(m, HEADS[0]), hood)
    sun_hat(Part(m, HEADS[1]), hood)
    canyon(Part(m, HEADS[2]), hood, n)
    lab_coat(Part(m, TOPS[0]))
    coverall(Part(m, TOPS[1]), torso)
    vest(Part(m, TOPS[2]), torso)
    blanket(Part(m, ROLLS[0]), BLUE, DENIM)
    blanket(Part(m, ROLLS[1]), GREEN, SAGE)
    for side, s in op.SIDES:
        leg, _ = surface(body, f"leg_{side}_suit", 17)
        for name, build in zip(LEGS, (workpants, greaves, waders)):
            key = f"{name}_{side}"
            build(Part(m, key, (.72*s, 0, 0), np.diag([s, 1, 1])), leg)
            # Do not cross the midline even at the thickest rolled seams.
            for chunks in m.parts[key].values():
                for p, _, _ in chunks:
                    p[:, 0] = s*np.maximum(-.71, s*p[:, 0])
    panels(m)
    for outer, names in enumerate((LAB_SLEEVES, SLEEVES)):
        for name, (_, s) in zip(names, op.SIDES):
            arm = Part(m, name, rot=np.diag([s, 1, 1]))
            sleeve(arm.at((1.535, 3.733, 0), spin(.16)), outer)
    for outer, names in enumerate((LAB_CUFFS, CUFFS)):
        for name, (_, s) in zip(names, op.SIDES):
            arm = Part(m, name, rot=np.diag([s, 1, 1]))
            cuff(arm.at((1.728, 2.995, -.024), spin(.299)), outer)
            elbow(arm.at((1.535, 3.733, 0), spin(.16)), outer)


def compact(m):
    """Weld coincident superquadric poles and seams, keeping shading splits.
    Test faces at the actual GLB precision so no zero-area triangles survive.
    """
    for name, palette in m.parts.items():
        for color in palette:
            p, n, f = m.merged(name, color)
            _, first, mapping = np.unique(np.c_[p, n].round(5), axis=0,
                                          return_index=True, return_inverse=True)
            p, n, f = p[first].astype("<f4"), n[first], mapping.reshape(-1)[f]
            a, b, c = p[f].transpose(1, 0, 2)
            keep = np.linalg.norm(np.cross(b-a, c-a), axis=1) > 1e-10
            used, indices = np.unique(f[keep], return_inverse=True)
            palette[color] = [(p[used], n[used], indices.reshape(-1, 3))]


def preview(body, m):
    folder = ROOT/"_preview"
    folder.mkdir(exist_ok=True)
    sets = [("lab", HEADS[2], TOPS[0], LEGS[1]),
            ("shop", HEADS[0], TOPS[1], LEGS[0]),
            ("field", HEADS[1], TOPS[2], LEGS[2])]
    for label, head, top, legs in sets:
        outfit = [head, top]+[legs+"_"+s for s, _ in op.SIDES]
        if top == TOPS[0]:
            outfit.extend(LAB_SLEEVES+LAB_CUFFS)
        else:
            outfit.append(top+"_roll")
        for overlay in (False, True):
            scene = MeshModel("fitting")
            scene.roughness = m.roughness
            scene.parts.update({k: v for k, v in body.parts.items() if k != "goggles"})
            for name in outfit+(list(PANELS+SLEEVES+CUFFS) if overlay else []):
                scene.parts[name] = m.parts[name]
            suffix = "_panels" if overlay else ""
            op.write(scene, folder/f"wear_{label}{suffix}.glb")


def clearance(a, b, gap=.08):
    """Certify layer spacing with conservative triangle projection bounds.
    First discard pairs separated along X, Y or Z. For the rest, test face
    normals and edge cross products, including oblique pocket corners.
    """
    lo, hi = b.min(1).T, b.max(1).T
    pairs = []
    for i, (low, high) in enumerate(zip(a.min(1)-gap, a.max(1)+gap)):
        near = ((lo[0] < high[0]) & (hi[0] > low[0]) &
                (lo[1] < high[1]) & (hi[1] > low[1]) &
                (lo[2] < high[2]) & (hi[2] > low[2]))
        j = np.flatnonzero(near)
        if len(j):
            pairs.append(np.c_[i+0*j, j])
    if not pairs:
        return
    i, j = np.vstack(pairs).T
    p, q = a[i], b[j]
    u, v = np.roll(p, 1, 1)-p, np.roll(q, 1, 1)-q
    axes = np.concatenate([np.cross(u[:, :1], u[:, 1:2]), np.cross(v[:, :1], v[:, 1:2]),
                           np.cross(u[:, :, None], v[:, None, :]).reshape(len(p), 9, 3)], axis=1)
    directions = unit(axes).transpose(0, 2, 1)
    x, y = p@directions, q@directions
    dist = np.maximum(x.min(1)-y.max(1), y.min(1)-x.max(1)).max(1)
    assert dist.min() >= gap, f"Layer clearance bound {dist.min():.5f} below {gap}"


def body_triangles(body, name):
    return np.vstack([p[f] for chunks in body.parts[name].values()
                      for p, _, f in chunks])+op.PIVOTS[name]


def check_sleeves(surfaces, body):
    # Both sleeves and the arm have the same pivot. Any shoulder rotation
    # preserves their distances, so only the elbow needs a sweep.
    for (side, _), lab, outer in zip(op.SIDES, LAB_SLEEVES, SLEEVES):
        clearance(surfaces[lab], surfaces[outer])
        cloth = np.vstack((surfaces[lab], surfaces[outer]))
        for part in ("suit", "detail"):
            clearance(body_triangles(body, f"arm_{side}_{part}"), cloth, .01)
        joint = A(op.PIVOTS[f"forearm_{side}_suit"])
        lower = np.vstack([body_triangles(body, f"forearm_{side}_{p}")
                           for p in ("suit", "detail")])-joint
        # Bound the travel to the nearest sample by the corresponding arc
        # length, including the tips of the gloves.
        bends, step = np.linspace(0, 1.3, 27, retstep=True)
        margin = np.linalg.norm(lower[:, :, 1:], axis=2).max()*step/2
        for a in bends:
            turn = A([[1, 0, 0], [0, cos(a), -sin(a)], [0, sin(a), cos(a)]])
            clearance(lower@turn.T+joint, cloth, margin)
    print("Both sleeve layers >= 0.08 apart. Arms clear through 0.8 swing, 1.9 lift and 1.3 elbow bend")


def check(path, pivots, body):
    data = path.read_bytes()
    magic, ver, size, length, kind = struct.unpack_from("<4sIII4s", data)
    assert (magic, ver, size, kind) == (b"glTF", 2, len(data), b"JSON")
    doc = json.loads(data[20:20+length])
    nodes = [node for node in doc["nodes"] if "mesh" in node]
    assert len(nodes) == 25 and {n["name"] for n in nodes} == pivots.keys()
    print("25 wearable nodes. Pivots in modelling units before conversion to metres, then triangles")
    materials = doc["materials"]
    for mat in materials:
        assert "emissiveFactor" not in mat and mat.get("alphaMode", "OPAQUE") == "OPAQUE"
        assert mat["pbrMetallicRoughness"]["baseColorFactor"][3] == 1
        assert mat["name"] not in ("38E1C6", "F5A623", op.SUIT[1:])

    def vectors(prim, attr):
        acc = doc["accessors"][prim["attributes"][attr]]
        start = doc["bufferViews"][acc["bufferView"]]["byteOffset"]+length+28
        return np.frombuffer(data, "<f4", acc["count"]*3, start).reshape(-1, 3)

    def triangles(prim):
        acc = doc["accessors"][prim["indices"]]
        start = doc["bufferViews"][acc["bufferView"]]["byteOffset"]+length+28
        assert acc["componentType"] == 5125
        idx = np.frombuffer(data, "<u4", acc["count"], start)
        return vectors(prim, "POSITION")[idx].reshape(-1, 3, 3)

    bounds, surfaces = {}, {}
    total = 0
    for node in nodes:
        name = node["name"]
        trans = A(node["translation"])
        prims = doc["meshes"][node["mesh"]]["primitives"]
        count = sum(doc["accessors"][p["indices"]]["count"]//3 for p in prims)
        total += count
        assert 0 < count <= 6000, (name, count)
        xyz = np.vstack([vectors(p, "POSITION") for p in prims])
        normals = np.vstack([vectors(p, "NORMAL") for p in prims])
        assert np.allclose(np.linalg.norm(normals, axis=1), 1), name
        lo, hi = xyz.min(0), xyz.max(0)
        bounds[name] = (lo+trans, hi+trans)
        assert lo[1]+trans[1] >= 0 and hi[1]+trans[1] <= 8.6, name
        assert np.array_equal(trans, pivots[name])
        surfaces[name] = np.vstack([triangles(p) for p in prims])+trans
        if name in PANELS+TOPS:
            front = surfaces[name].reshape(-1, 3)
            assert np.all(front[front[:, 2] < 0, 1] >= 1.5), name
        if name in PANELS+SLEEVES+CUFFS:
            assert {materials[p["material"]]["name"] for p in prims} == {"FFFFFF"}
            assert materials[prims[0]["material"]]["pbrMetallicRoughness"]["baseColorFactor"] == [1]*4
        print(f"{name:30} {str(trans.round(5).tolist()):35} {count:5}",
              "#FFFFFF only" if name in PANELS+SLEEVES+CUFFS else "")
    # Report the cloth below the side vents.
    for name in (PANELS[0], TOPS[0], TOPS[2]):
        x, y, z = surfaces[name].reshape(-1, 3).T
        hem = (y < 2.16) & (z > 0)
        print(f"{name:25} back hem width {np.ptp(x[hem]):.4f}, bottom y {min(y[hem]):.4f}")
        assert np.max(np.abs(x[hem])) <= .72+.687+.35
    for panel in PANELS:
        for top in TOPS:
            clearance(surfaces[panel], surfaces[top])
    print("All nine panel / upper garment clearances >= 0.08")
    for hat in HEADS:
        for part in ("pack", "wrench"):
            clearance(surfaces[hat], body_triangles(body, part), .08)
    scarf = body_triangles(body, "scarf")
    for name in (TOPS[0], *PANELS):
        clearance(surfaces[name], scarf, .01)
    print("All hats clear pack and wrench by >= 0.08. Both coat cuts clear the scarf.")
    check_sleeves(surfaces, body)
    # Include the rolled edges when measuring the openings and seated hems.
    # At least 1 voxel of the suit color shows, so co-op players stay distinct.
    lab = surfaces[TOPS[0]].reshape(-1, 3)
    lab_gap = 2*np.abs(lab[lab[:, 2] < 0, 0]).min()
    assert lab_gap >= 1
    print(f"Lab coat front opening {lab_gap:.4f}")
    for name, front, rear in [(TOPS[0], LAB_FRONT, LAB_REAR), (PANELS[0], None, PANEL_REAR),
                              (PANELS[1], PANEL_FRONT, None), (PANELS[2], PANEL_FRONT, None)]:
        _, y, z = surfaces[name].reshape(-1, 3).T
        if front is not None:
            assert abs(y[z < 0].min()-front) < 1e-5, name
        if rear is not None:
            assert abs(y[z > 0].min()-rear) < 1e-5, name
    gap = bounds["right_panel"][0][0]-bounds["left_panel"][1][0]
    print(f"Minimum front opening {gap:.4f}, highest point {max(b[1][1] for b in bounds.values()):.4f}")
    assert gap >= 1 and total <= 54000 and size <= 3_200_000
    return total


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", action="store_true")
    args = parser.parse_args()
    body = operator()
    m = MeshModel("operator_wear")
    m.roughness = .75
    pivots = dict.fromkeys(HEADS, op.HEAD)
    pivots.update(dict.fromkeys(TOPS, op.BODY))
    pivots.update({f"{name}_{side}": op.PIVOTS[f"leg_{side}_suit"]
                   for name in LEGS for side, _ in op.SIDES})
    pivots.update(PANEL_PIVOTS)
    pivots.update(dict.fromkeys(ROLLS, op.PIVOTS["pack"]))
    for names in (SLEEVES, LAB_SLEEVES):
        for name, (side, _) in zip(names, op.SIDES):
            pivots[name] = op.PIVOTS[f"arm_{side}_suit"]
    for names in (CUFFS, LAB_CUFFS):
        for name, (side, _) in zip(names, op.SIDES):
            pivots[name] = op.PIVOTS[f"forearm_{side}_suit"]
    # Reuse Part and the body's JSON translation patch without retaining rig changes.
    original = op.PIVOTS
    try:
        op.PIVOTS = {**original, **pivots}
        make(m, body)
        compact(m)
        path = ROOT/"assets/voxels_cute/operator_wear.glb"
        op.write(m, path)
        if args.preview:
            preview(body, m)
        total = check(path, pivots, body)
        rejoint(path, {})
        print(f"Final GLB has {total:,} triangles, {path.stat().st_size:,} bytes")
    finally:
        op.PIVOTS = original


if __name__ == "__main__":
    main()
