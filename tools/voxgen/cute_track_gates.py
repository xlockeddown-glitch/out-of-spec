"""Farm ends of the zone tracks. Run this file to rebuild just the street kit pieces below."""
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np

from cute_mesh_glb import rotation_to
from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, ICE, ICE_LIGHT, INK, ORANGE,
                         POD_BLUE, ROCK, ROCK_LIGHT, ROCK_SHADOW, SAND, SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_lanes import Lane

SNOW = "#F6FBFF"
DRIFT = "#E3EDF4"  # A shade under the caps, so the sun leaves its shape visible.


def post(cold):
    """A reclaimed boiler with a pressure dial, a bent return pipe and a tied-on cable spool."""
    s = Lane("polar_post" if cold else "olympus_post")
    shell, trim = (TEAL_DARK_LIGHT, DEEP_TEAL) if cold else (CLAY, INK)
    s.turned(trim, [(0, -.16), (.57, -.16), (.59, .12), (.52, .24), (.42, .28)])
    s.turned(shell, [(.41, .19), (.46, .41), (.44, 1.56), (.37, 1.72),
                     (.25, 1.82), (.23, 3.86), (.16, 4.01), (0, 4.04)])
    for y, r in ((.48, .47), (1.48, .46), (2.54, .27), (3.59, .29)):
        s.turned(trim, [(r-.06, y-.10), (r+.03, y-.065), (r+.03, y+.065), (r-.06, y+.10)])
        s.disc(HONEY, (0, y, 0), r+.038, .023)
    for k in range(8):
        a = tau*k/8
        s.bead(SAND, (.485*cos(a), .48, .485*sin(a)), .05)
    s.rod(trim, .103, [(.31, .75, 0), (.57, .75, 0), (.65, .86, 0), (.65, 2.8, 0),
                       (.60, 2.94, 0), (.48, 2.99, 0), (.14, 2.99, 0)], 10)
    for y in (1.16, 2.5):
        s.disc(HONEY, (.65, y, 0), .15, .063)
    for color, r, z in ((trim, .37, .42), (HONEY, .31, .49), (CREAM, .26, .54)):
        s.disc(color, (0, 1.08, z), r, .06, (0, 0, 1), 18)
    s.rod(BERRY, .029, [(0, 1.08, .603), (.13, 1.2, .603)], 6, True)
    s.bead(trim, (0, 1.08, .61), .062)
    s.lashing((0, 3.18, 0), .25, 4, .062)
    s.disc(trim, (0, 3.89, 0), .41, .10)
    if cold:
        s.lantern_at((0, 2.18, .36), 1.94)
        s.body(SNOW, (-.04, 4.00, 0), (.47, .20, .45), .8, 1)
        for x, y, r in ((-.24, .22, .44), (.21, .18, .32), (.56, 3.10, .22)):
            s.body(ICE_LIGHT, (x, y, .21 if y < 1 else 0), (r, r*.64, r*.89), .9, 1)
    else:
        for k in range(6):
            a = k*pi/3
            s.on("emit_coal", ORANGE, (.235*cos(a), 2.14, .235*sin(a)), (.055, .22, .055), .7, 1)
        s.turned(INK, [(.30, 3.96), (.38, 4.09), (.34, 4.18), (.24, 4.16), (.22, 4.03)])
        s.on("emit_coal", HONEY, (0, 4.065, 0), (.25, .04, .25), .7, 1)
        s.gear(HONEY, (0, 3.0, .26), .29, .115, 8)
    return s


def mound(s, color, center, spread, height, wobble=.12, seed=0., rings=7, sides=22, turn=0.):
    """A heap with a wavy outline whose edge runs out into the ground, so it never looks dropped there."""
    a = np.linspace(0, tau, sides+1)
    edge = 1+wobble*(.6*np.sin(2*a+seed)+.55*np.sin(3*a+seed*1.7)+.35*np.sin(5*a+seed*2.3))
    t = np.linspace(0, 1, rings+1)[:, None]
    lift = (1-t**2)**1.35*(1+.16*np.sin(3*a+seed*1.3)*t*(1-t)*4)
    x, z = t*edge*spread[0]*np.cos(a), t*edge*spread[1]*np.sin(a)
    x, z = x*cos(turn)-z*sin(turn), x*sin(turn)+z*cos(turn)
    pos = np.stack((center[0]+x, lift*(height+.05)-.05, center[1]+z), 2)
    out, along = np.gradient(pos, axis=0), np.gradient(pos, axis=1)
    along[:, [0, -1]] = (pos[:, 1]-pos[:, -2])[:, None]/2
    nor = np.cross(along, out)
    nor[0] = (0, 1, 0)
    nor *= np.where(nor[..., 1:2] < 0, -1, 1)
    nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-9)
    w = sides+1
    q = (np.arange(rings)[:, None]*w+np.arange(sides)).ravel()
    s.add("prop", color, (pos.reshape(-1, 3), nor.reshape(-1, 3),
                          np.vstack((np.stack((q, q+1, q+w+1), 1), np.stack((q, q+w+1, q+w), 1)))))


def drift(s, center, spread, humps, wobble=.10, seed=0., base=True):
    """Plump snow on an icy foot. `humps` are (x, z, width, height) and melt into each other.
    The sides go well below ground, so a bend in the slope never shows a gap."""
    a = np.linspace(0, tau, 25)
    edge = 1+wobble*(.6*np.sin(2*a+seed)+.5*np.sin(3*a+seed*1.7)+.3*np.sin(5*a+seed*2.3))
    for color, grow in ((ICE, 1.07), (DRIFT, 1.)) if base else ((DRIFT, 1.),):
        t = np.array([0, .2, .4, .58, .72, .84, .93, .98, 1, 1])[:, None]
        x, z = t*edge*spread[0]*grow*np.cos(a), t*edge*spread[1]*grow*np.sin(a)
        high = .09+sum(h*np.exp(-((x-hx)**2+(z-hz)**2)/w**2) for hx, hz, w, h in humps)
        y = np.sqrt(np.maximum(1-t**4, 0))*(high if color == DRIFT else np.full_like(x, .07))
        y[-1] = -.3
        pos = np.stack((center[0]+x, y, center[1]+z), 2)
        out, along = np.gradient(pos, axis=0), np.gradient(pos, axis=1)
        along[:, [0, -1]] = (pos[:, 1]-pos[:, -2])[:, None]/2
        nor = np.cross(along, out)
        nor[0] = (0, 1, 0)
        nor[1:] *= np.where(np.sum(nor[1:]*np.stack((np.cos(a), np.full_like(a, .6), np.sin(a)), 1), axis=2, keepdims=True) < 0, -1, 1)
        nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-9)
        q = (np.arange(len(t)-1)[:, None]*25+np.arange(24)).ravel()
        s.add("prop", color, (pos.reshape(-1, 3), nor.reshape(-1, 3),
                              np.vstack((np.stack((q, q+1, q+26), 1), np.stack((q, q+26, q+25), 1)))))


def crystal(s, x, z, r, tall, lean):
    """A stubby ice crystal with a soft tip."""
    turn = rotation_to((lean[0], 1, lean[1]))
    s.body(POD_BLUE, (x, tall*.38, z), (r, tall*.62, r*.9), .45, .8, turn, 7, 10)
    s.body(ICE_LIGHT, (x+lean[0]*tall*.3-.02, tall*.58, z+lean[1]*tall*.3+r*.32), (r*.42, tall*.30, r*.6), .7, .9, turn, 5, 8)


def snowbank():
    """A plump drift with an icy foot and three ice crystals poking through the back."""
    s = Lane("snowbank")
    drift(s, (0, 0), (1.0, .74), ((-.34, -.08, .42, .33), (.36, .10, .34, .19)), .10, 1.1)
    for x, z, r, tall, lean in ((.22, -.30, .13, .62, (.16, -.10)), (.43, -.22, .095, .42, (.40, -.03)), (.03, -.38, .085, .40, (-.20, -.2))):
        crystal(s, x, z, r, tall, lean)
    return s


def frost_pipe():
    s = Lane("frost_pipe")
    s.rod(DEEP_TEAL, .153, [(-.72, -.13, 0), (-.72, .41, 0), (-.65, .54, 0), (-.49, .60, 0),
                           (.49, .60, 0), (.65, .54, 0), (.72, .41, 0), (.72, -.13, 0)], 12)
    for side in (-1, 1):
        s.disc(POD_BLUE, (.72*side, .25, 0), .22, .12)
        s.disc(HONEY, (.42*side, .6, 0), .205, .062, (1, 0, 0))
        drift(s, (.70*side, .03), (.42, .38), ((0, 0, .26, .13),), .07, side+1.4)
    s.body(SNOW, (-.08, .76, 0), (.66, .112, .20), .78, .86)
    # A little valve wheel, so it reads as plumbing.
    s.rod(HONEY, .035, [(.0, .60, .10), (.0, .60, .27)], 7)
    s.disc(CLAY, (.0, .60, .28), .165, .045, (0, 0, 1), 16)
    s.bead(HONEY, (.0, .60, .325), .05)
    for x, length in ((-.30, .115), (-.22, .07), (.22, .18), (.31, .11)):
        s.body(ICE, (x, .71-length, .14), (.055, length, .058), 1, 1)
    return s


def column(s, x, z, r, tall, color, turn=0.):
    """A six-sided basalt column with a worn, rounded top."""
    a = np.arange(6)*tau/6+turn
    lean = rotation_to((x*.16, 1, z*.16))
    # Six overlapping soft ribs keep the corners visible without a hard edge.
    for k in range(6):
        s.body(color, (x+r*.42*cos(a[k]), tall*.42, z+r*.42*sin(a[k])), (r*.60, tall*.58, r*.60), .32, .8, lean, 6, 9)
    s.body(ROCK_LIGHT if color == ROCK else ROCK, (x+x*.08, tall*.955, z+z*.08), (r*.66, .05, r*.66), .5, .9, lean, 4, 10)


def cinders():
    """A clump of basalt columns standing in ash."""
    s = Lane("cinders")
    mound(s, SOIL_DARK, (0, 0), (.78, .68), .05, .10, .9)
    mound(s, ROCK_SHADOW, (0, 0), (.62, .54), .09, .12, 2.1)
    for x, z, r, tall, color in ((-.08, -.16, .20, .66, ROCK_SHADOW), (.25, -.06, .17, .46, ROCK), (-.36, .02, .16, .38, ROCK),
                                 (.05, .18, .17, .30, ROCK_SHADOW), (-.22, .30, .12, .17, ROCK), (.37, .24, .12, .19, ROCK_SHADOW)):
        column(s, x, z, r, tall, color, x*3)
    for x, z, r in ((.58, .02, .07), (-.56, .30, .06), (.14, .48, .055)):
        s.body(ROCK, (x, .05, z), (r, r*.7, r*.9), .8, .9, None, 5, 8)
    return s


def steam_pot():
    s = Lane("steam_pot")
    mound(s, SOIL_DARK, (0, 0), (.80, .72), .05, .09, 1.9)
    for k in range(6):
        a = k*tau/6
        r = .24 + .07*cos(2*a)
        s.body((ROCK_SHADOW, INK, ROCK)[k % 3], (.39*cos(a), .04, .34*sin(a)),
               (r, r*.84, r*.87), .64, .72, rotation_to((.28*cos(a), 1, .24*sin(a))), 5, 9)
    s.turned(INK, [(.36, -.12), (.35, .23), (.25, .32), (.25, .45),
                   (.31, .49), (.29, .55), (.19, .55), (.18, .42)])
    s.disc(CLAY, (0, .34, 0), .283, .052)
    s.on("emit_coal", ORANGE, (0, .48, 0), (.19, .046, .19), .7, 1)
    return s


def firebrick():
    """A patch of heat-proof tiles bedded in ash, worn round, with warm light in the gaps."""
    s = Lane("firebrick")
    mound(s, SOIL_DARK, (0, 0), (.98, .80), .055, .07, 1.2)
    s.on("emit_coal", ORANGE, (0, .03, 0), (.56, .035, .40), .6, .5)
    k = 0
    for row, count in enumerate((3, 4, 3)):
        for n in range(count):
            x, z = (n-(count-1)/2)*.385, (row-1)*.385
            y = .07+.02*((k*3) % 4)/2
            lean = rotation_to((.08*sin(k*2.1), 1, .08*cos(k*1.7)))
            base, top = ((ROCK_SHADOW, ROCK), (INK, ROCK_SHADOW), (SOIL_DARK, CLAY))[(0, 1, 0, 2, 0, 1, 0, 1, 2, 0)[k]]
            s.body(base, (x, y, z), (.182, .09, .182), .45, .42, lean, 6, 14)
            s.body(top, (x, y+.066, z), (.142, .044, .142), .6, .5, lean, 5, 14)
            k += 1
    return s


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[2] / "assets" / "voxels_cute"
    for model in (post(True), post(False), snowbank(), frost_pipe(), cinders(), steam_pot(), firebrick()):
        model.write_glb(target / (model.name + ".glb"))
