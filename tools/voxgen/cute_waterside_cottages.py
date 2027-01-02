"""Painted homes above the lake. Run this file to rebuild both street kit meshes in meters."""
from math import cos, pi, sin, sqrt
from pathlib import Path

import numpy as np

from cute_nature import (BERRY, CLAY, CREAM, DEEP_TEAL, HONEY, INK, PINK,
                         ROCK, ROCK_LIGHT, ROCK_SHADOW, SAGE, SAGE_DARK, SAGE_LIGHT,
                         SAND, SOIL_DARK, TEAL_DARK_LIGHT)
from cute_station_fronts import Front

MILK = "#FFF0CC"
RED = ("#AD4540", "#C45443", "#B94940")
OCHRE = ("#E6A046", "#F2B755", "#EBA947")
MOSS = "#58775B"


class Cottage(Front):
    def __init__(self, name, wide, deep, rise, boards, barrel=False):
        super().__init__(name)
        self.name = "cute_waterside_cottage_" + name
        self.w, self.d, self.rise, self.barrel = wide, deep, rise, barrel
        # The stone skirt sinks into the hillside. There is no doorstep.
        for k in range(5):
            self.body((ROCK_SHADOW, ROCK)[k % 2], (0, -.10-.28*k, 0),
                      (wide-.04+.02*(k % 2), .15, deep-.03), .32, .18, lat=6, lon=24)
            for side in (-1, 1):
                for i in range(3):
                    f = (i-1)*.48+.10*(-1)**k
                    self.rod(ROCK_SHADOW, .014, [(wide*f, y, side*(deep-.03)) for y in (-.18-.28*k, -.02-.28*k)], 5)
                    self.rod(ROCK_SHADOW, .014, [(side*(wide-.04+.02*(k % 2)), y, deep*f) for y in (-.18-.28*k, -.02-.28*k)], 5)
        self.body(SOIL_DARK, (0, .08, 0), (wide+.025, .095, deep+.025), .3, .18, lon=24)
        # Individual upright boards cut to the underside of the roof.
        n = 11 if barrel else 13
        for k in range(n):
            x = wide*((2*k+1)/n-1)
            top = self.height(x) - .035
            self.body(boards[k % 3], (x, top/2+.04, 0), (wide/n*1.04, top/2, deep),
                      .22, .18, lat=8, lon=16)
        for side in (-1, 1):
            for k in range(10):
                self.body(boards[(k+1) % 3], (side*wide, 1.02, deep*((2*k+1)/10-1)),
                          (.047, .93, deep*.105), .26, .25)
            for end in (-1, 1):
                self.body(MILK, (side*(wide-.037), 1.04, end*(deep-.03)), (.104, .99, .098), .26, .36)
        self.roof()

    def height(self, x):
        # A softened ridge on Rowan, a low continuous arch on Honey.
        u = x/(self.w+.13)
        if self.barrel:
            return 1.81+self.rise*sqrt(1-.94*u*u)
        return 1.88+self.rise*(1.09-sqrt(.01+u*u))

    def roof(self):
        edge = self.w+.13
        xs = np.linspace(-edge, edge, 25)
        d = self.d+.15
        base = DEEP_TEAL if self.barrel else MOSS
        # Folded roof with a rounded fascia on both ends and a rolled gutter at each eave.
        for dy, reverse in ((.08, False), (-.06, True)):
            self.patch(base, [[(x, self.height(x)+dy, z) for x in xs] for z in (-d, 0, d)], reverse)
        for side in (-1, 1):
            self.rod(MILK, .095, [(x, self.height(x), side*d) for x in xs], 10, True)
            self.rod(base, .086, [(side*edge, self.height(edge), z) for z in (-d, d)], 9, True)
        for z in np.linspace(-d, d, 6)[1:-1]:
            self.rod(TEAL_DARK_LIGHT if self.barrel else SAGE_DARK, .029,
                     [(x, self.height(x)+.08, z) for x in xs], 6)
        if self.barrel:
            # Six small curved cells with raised edges and a thin silver collector.
            for a in (-1.17, -.40, .37):
                for z in (-.25, .47):
                    for color, gap, dy in ((ROCK_LIGHT, 0, .127), (INK, .045, .135), (TEAL_DARK_LIGHT, .08, .14)):
                        self.patch(color, [[(x, self.height(x)+dy, v) for x in np.linspace(a+gap, a+.72-gap, 6)]
                                           for v in (z+gap, z+.65-gap)], lined=True)
                    for v in (z, z+.65):
                        self.rod(ROCK_LIGHT, .026, [(x, self.height(x)+.129, v)
                                                   for x in np.linspace(a, a+.72, 7)], 6, True)
                    for x in (a, a+.72):
                        self.rod(ROCK_LIGHT, .026, [(x, self.height(x)+.129, v) for v in (z, z+.65)], 6)
                    self.rod(ROCK_LIGHT, .012, [(x, self.height(x)+.155, z+.32)
                                               for x in np.linspace(a+.06, a+.66, 6)], 5)
        else:
            for i in range(26):
                x = (1 if i % 2 else -1)*(.18+1.34*(.5+.5*sin(4.12*i)))
                z = .96*cos(2.34*i)
                if x < -.55 and z < 0:
                    continue
                self.body((SAGE_DARK, SAGE, SAGE_LIGHT)[i % 3], (x, self.height(x)+.08, z),
                          (.24, .15, .26+.07*sin(i)), .89, 1, lat=5, lon=9)
            self.rod(MOSS, .13, [(0, self.height(0)+.02, z) for z in (-d, d)], 10, True)

    def door(self, x, color):
        z = self.d
        self.body(MILK, (x, .94, z), (.49, .85, .085), .28, .38, lat=10, lon=16)
        self.body(color, (x, .89, z+.07), (.397, .795, .064), .3, .32, lat=10, lon=16)
        self.body(SOIL_DARK, (x, 1.28, z+.135), (.29, .26, .035), .45)
        for k in range(6):
            self.body((SAND, CREAM)[k % 2], (x+(k-2.5)*.08, 1.28, z+.168),
                      (.049, .198, .036), .48, .7, lon=8)
        self.rod(CREAM, .026, [(x-.26, 1.49, z+.18), (x+.26, 1.49, z+.18)], 6, True)
        self.bead(HONEY, (x+.285, .76, z+.15), .055)

    def garden(self, x, flower):
        self.window(x, 1.16, .38, .39, self.d+.025, MILK)
        self.body(CREAM, (x, .68, self.d+.06), (.51, .052, .125), .42, .32)
        # A stone ledge carries the pots. It sinks into the hillside with the skirt.
        for k in range(5):
            self.body((ROCK_SHADOW, ROCK)[k % 2], (x, -.035-.28*k, self.d+.16), (.52, .15, .24), .32, .22, lat=6, lon=20)
        for j in (-1, 1):
            z = self.d+.19
            u = x+j*.24
            self.rod(ROCK_SHADOW, .042, [(u, .11, self.d), (u, .11, z+.145), (u, .20, z+.163)], 7, True)
            self.turned(CLAY, [(.01, .12), (.15, .13), (.19, .42), (.16, .45), (.01, .45)], (u, z))
            self.turned(SAND, [(.18, .36), (.21, .39), (.20, .43), (.16, .44)], (u, z))
            self.tuft((u, .42, z), .28, 9)
            self.flowers((u, .43, z), .37, 8, flower, j)

    def can(self, x, z):
        # A salvaged fuel can with crimped seams, handle and an elbow under the rain cap.
        y = self.height(x)
        self.turned(ROCK_SHADOW, [(.2, y-.16), (.2, y+.25), (.14, y+.29), (.14, y+.69)], (x, z))
        self.body(CLAY, (x, y+.47, z), (.185, .26, .166), .42, .42, lat=8)
        for h in (.28, .65):
            self.body(SAND, (x, y+h, z), (.193, .03, .177), .45)
        self.rod(ROCK_SHADOW, .03, [(x+.14, y+h, z) for h in (.31, .35)] +
                 [(x+.27, y+.39, z), (x+.27, y+.57, z), (x+.14, y+.62, z)], 7)
        self.rod(ROCK, .105, [(x, y+.68, z), (x, y+.78, z), (x-.08, y+.83, z), (x-.08, y+.92, z)])
        self.body(ROCK_SHADOW, (x-.08, y+.94, z), (.214, .079, .214), .68, 1)

    def aerial(self, x, z):
        y = self.height(x)
        self.rod(ROCK_SHADOW, .033, [(x, y-.09, z), (x, y+1.04, z)], 7, True)
        self.lashing((x, y+.16, z), .052, 3, .045)
        for h, r in ((.68, .37), (.94, .24)):
            self.rod(ROCK_LIGHT, .024, [(x-r, y+h-.08, z), (x+r, y+h+.08, z)], 6, True)
            self.bead(HONEY, (x, y+h, z), .05)

    def washing(self, side):
        # A short sagging line between brackets, kept under the eaves.
        x = side*(self.w+.18)
        for z in (-.88, .88):
            self.rod(SOIL_DARK, .048, [(side*self.w, 1.39, z), (x, 1.62, z)], 7, True)
        self.rod(CREAM, .019, [(x, 1.46+.205*z*z, z) for z in np.linspace(-.88, .88, 13)], 6)
        for i, color in enumerate((PINK, CREAM, TEAL_DARK_LIGHT)):
            z = (i-1)*.51
            def fold(u, t):
                return (x+side*(.033*sin(u*14)+.038*t), 1.46+.205*(z+u)**2-t*(.56-.13*(i % 2)), z+u)
            widths = np.linspace(-.19, .19, 9)
            self.patch(color, [[fold(u, t) for u in widths] for t in (0, .4, 1)], lined=True)
            self.rod(SAND if i == 1 else CREAM, .018, [fold(u, .85) for u in widths], 6, True)
            self.rod(color, .022, [fold(u, 1.) for u in widths], 6, True)
            for u in (-.14, .14):
                self.body(HONEY, (x, 1.46+.205*(z+u)**2, z+u), (.04, .075, .027), .38, .45)


def rowan():
    home = Cottage("rowan", 1.53, 1.03, .94, RED)
    home.door(.68, DEEP_TEAL)
    home.garden(-.62, CREAM)
    home.porthole((0, 2.22, 1.03), .16, frame=MILK)
    home.can(-.95, -.5)
    home.aerial(1.08, -.69)
    home.washing(1)
    return home


def honey():
    home = Cottage("honey", 1.255, 1.14, .70, OCHRE, True)
    home.door(-.557, MOSS)
    home.garden(.52, BERRY)
    home.can(.87, -.88)
    home.aerial(-.87, -.88)
    home.washing(-1)
    return home


if __name__ == "__main__":
    folder = Path(__file__).resolve().parents[2] / "assets/voxels_cute"
    for house in (rowan(), honey()):
        house.write_glb(folder / (house.name + ".glb"))
        print(house.name, house.bounds())
