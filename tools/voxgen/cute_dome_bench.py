"""Run python tools/voxgen/cute_dome_bench.py [names...] for models and sheets."""
import json
import struct
import sys
from math import cos, sin
from pathlib import Path

import numpy as np

from cute413_shuttle import Hopper, X, Y, Z
from cute_fill_plants import _turned
from cute_round_buildings import sheet

STEEL, SLATE, INK, MAT, GOLD = "#4A607A", "#6C7A89", "#2E3844", "#3A4E5C", "#D9A13B"
MILK, TIN, BLUE, YELLOW, DARK = "#D4DAE0", "#8D99AE", "#3B5978", "#E5B53B", "#1D222B"
SHINE, TEAL, COPPER = "#ECF7FA", "#38E1C6", "#E0A96D"
P = "body"


class Tool(Hopper):
    """Work in the sheet grid, front at -Z. DomePropArt reads bare meshes in meters."""

    def __init__(self, name: str, unit: float = 1.) -> None:
        super().__init__(name)
        self.unit = unit

    def add(self, part: str, color: str, shape: tuple) -> None:
        # As in front_to_minus_z, sheet right is room right after the slot turns.
        p, n, f = shape
        super().add(part, color, (p*[-1, 1, 1], n*[-1, 1, 1], f))

    def merged(self, part: str, color: str) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        p, n, f = super().merged(part, color)
        return p*self.unit, n, f

    def write_glb(self, path: Path) -> None:
        super().write_glb(path)
        data = path.read_bytes()
        size, = struct.unpack_from("<I", data, 12)
        doc = json.loads(data[20:20+size])
        # ModelSlot and the shed take whole scenes, so restore grid units on the nodes.
        for node in doc["nodes"][1:]:
            node["scale"] = [1/self.unit]*3
        for mat in doc["materials"]:
            if "#"+mat["name"] in (BLUE, SHINE, DARK):
                mat["pbrMetallicRoughness"]["roughnessFactor"] = .2
        chunk = json.dumps(doc, separators=(",", ":")).encode()
        chunk += b" " * (-len(chunk) % 4)
        rest = data[20+size:]
        path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 20+len(chunk)+len(rest),
                                     len(chunk), b"JSON") + chunk + rest)

    def bar(self, part: str, paint: str, a: tuple, b: tuple, r: float, sides: int = 8) -> None:
        """Closed ends even on the tiny ticks of a gauge."""
        delta = np.subtract(b, a)
        h = np.linalg.norm(delta)
        self.add(part, paint, _turned([(0, 0), (r, 0), (r, h), (0, h)], sides, a, delta))

    def screen(self, x: float, y: float, z: float, w: float, h: float, part: str = "display") -> None:
        self.box(part, INK, (x, y, z), (w, h, .4), .42, .14, steps=3)
        self.box(part, DARK, (x, y, z-.19), (w-.52, h-.5, .14), .22, .06)
        self.bar(part, SLATE, (x-w*.29, y+h*.21, z-.26), (x-w*.18, y+h*.21, z-.26), .065)


def lab_calibration_bench() -> Tool:
    m = Tool("lab_calibration_bench", .1)
    for x in (-8.5, 8.5):
        for z in (-5.5, 5.5):
            m.add(P, INK, _turned([(0, 0), (.74, 0), (.87, .13), (.87, .36),
                                    (.71, .56), (0, .56)], 20, (x, 0, z)))
            m.disc(P, GOLD, (x, .57, z), Y, .72, .26)
            m.bar(P, STEEL, (x, .61, z), (x, 8, z), .63, 16)
            m.disc(P, SLATE, (x, 7.35, z), Y, .82, .76)
        m.deck(P, STEEL, (x, 1.56, 0), (1.22, .88, 11.8), .59, .25)
    m.deck(P, MAT, (0, 1.56, 4.7), (17, .81, 1.2), .56, .24)
    m.deck(P, INK, (0, 7.92, 0), (19.7, .75, 13.7), 1.25, .26)
    m.deck(P, SLATE, (0, 8.53, .06), (20, .9, 13.88), 1.22, .28, 5)
    m.deck(P, MAT, (0, 8.94, -.25), (19, .12, 12.92), .95, .05, 5)
    # Keep the rail behind the well and both feet of the station.
    m.deck(P, STEEL, (0, 9.38, 6.55), (18.6, 1.24, .88), .42, .29)
    for x in (-4, 4):
        m.box(P, STEEL, (x, 6, -1), (7.76, 3.4, 10), .78, .44, steps=4, roll=2)
        m.box(P, INK, (x, 6, -6), (7.52, 3.03, .44), .58, .18)
        m.box(P, SLATE, (x, 6, -6.2), (7.18, 2.72, .45), .54, .2)
        m.box(P, STEEL, (x, 6.4, -6.44), (3.66, .92, .2), .43, .08)
        m.bar(P, GOLD, (x-1.45, 6.34, -6.58), (x+1.45, 6.34, -6.58), .18, 12)
        for s in (-1, 1):
            m.disc(P, GOLD, (x+s*1.44, 6.34, -6.49), Z, .26, .48)
        m.box(P, MILK, (x, 5.34, -6.42), (1.86, .42, .1), .19, .04)
    m.disc(P, GOLD, (-8, 8.55, -6.74), Z, .36, .44)
    m.disc(P, INK, (-8, 8.55, -6.96), Z, .16, .08)
    # Brass rule let into the front lip.
    m.box(P, GOLD, (.51, 8.55, -6.89), (15.3, .5, .14), .21, .055)
    for i in range(15):
        x = i-6.5
        m.bar(P, INK, (x, 8.72, -6.96), (x, 8.38 if i % 5 == 0 else 8.53, -6.96), .037, 4)
    m.disc(P, GOLD, (7.5, 9.44, 6.12), Z, .38, .26)
    return m


def dry_well_calibrator() -> Tool:
    m = Tool("dry_well_calibrator")
    m.deck(P, INK, Y*.51, (10, 1.02, 10), 1.55, .35)
    m.box(P, MILK, (0, 5.35, .31), (9.96, 9.4, 9.34), 2, 1.34, steps=5, roll=3)
    m.box(P, INK, (0, 3.57, -4.065), (9.44, 5.4, 1.22), 1.15, .49, steps=4)
    m.screen(-1.86, 3.65, -4.675, 4.66, 2.62)
    for x in (1.5, 2.65, 3.8):
        for y in (2.8, 4.04):
            m.disc(P, TIN if x < 3 else YELLOW, (x, y, -4.675), Z, .42, .34, 12)
    m.box(P, YELLOW, (0, 5.54, -4.665), (7.62, .32, .18), .15, .06)
    for x in (-4.84, 4.84):
        for z in (-1.9, -.52, .86, 2.24):
            m.oval(P, SLATE, (x, 7.09, z), (.16, 1.46, .28), .48, lat=4, lon=8)
    # The central opening follows the original two-cell bore all the way down.
    m.add("well", TIN, _turned([(0, 9.6), (3.9, 9.6), (4.4, 10.12), (4.4, 12.3),
                               (4.18, 12.79), (3.76, 13), (1.21, 13), (1.21, 10.2), (0, 10.2)], 32))
    m.add("well", YELLOW, _turned([(1.14, 12.83), (2.16, 12.83), (2.16, 13.67),
                                  (1.96, 14), (1.38, 14), (1.14, 13.8), (1.14, 12.83)], 28))
    m.add("well", DARK, _turned([(0, 10.11), (1.2, 10.11), (1.2, 12.9), (1.08, 12.9),
                                (1.08, 10.34), (0, 10.34)], 24))
    return m


def env_chamber_cart() -> Tool:
    m = Tool("env_chamber_cart", .1)
    for x in (-5.7, 5.7):
        for z in (-3.76, 3.76):
            m.disc(P, INK, (x, .86, z), Z, .86, 1.07, 12)
            m.disc(P, GOLD, (x, .86, z-.53), Z, .43, .16, 8)
            m.bar(P, SLATE, (x, .99, z), (x, 2.14, z), .39)
    m.deck(P, BLUE, (0, 2.1, .1), (14, 1.05, 9.8), 1.1, .33)
    m.box(P, MILK, (0, 8.56, .63), (13.83, 12.58, 8.72), 1.48, .97, steps=3, roll=2)
    m.deck(P, BLUE, Y*14.59, (13.98, .82, 10), 1.12, .34)
    m.deck(P, TIN, (-3, 15.4, 3.5), (5.5, 1.2, 2.1), .95, .4)
    m.disc(P, GOLD, (4.7, 15.38, 2.93), Y, .78, 1.12)
    m.box(P, TIN, (-2, 8.5, -3.78), (9, 10.9, 1.27), 1.24, .5, steps=4)
    for z, r, color in [(-4.38, 3.75, MILK), (-4.56, 3.35, INK), (-4.72, 3.08, BLUE)]:
        m.disc(P, color, (-2, 8.9, z), Z, r, .42, 24)
    m.oval(P, SHINE, (-.54, 10.36, -4.87), (.47, .09, .79), .78, axis=Z)
    m.disc(P, MILK, (-1.5, 11, -4.92), Z, .22, .12, 12)
    m.bar(P, GOLD, (-3.9, 4.18, -4.58), (-.1, 4.18, -4.58), .26, 12)
    m.box(P, INK, (4.36, 8.5, -3.89), (3.49, 10.85, 1.18), .96, .45)
    m.screen(4.36, 10.87, -4.56, 2.94, 3.88, P)
    for y in (5, 7.25):
        m.disc(P, TIN, (4.36, y, -4.51), Z, .86, .7, 12)
        m.bar(P, GOLD, (4.36, y, -4.86), (4, y+.44, -4.86), .09)
    for sign in (-1, 1):
        for y in (4, 4.75, 5.5):
            m.oval(P, INK, (6.89*sign, y, .64), (.1, .2, 2.73), lat=4, lon=6)
    return m


def md2p_humidity_generator() -> Tool:
    m = Tool("md2p_humidity_generator", .1)
    p = "robot__Frame"
    for x in (-2.18, 2.18):
        for z in (-1.72, 1.72):
            m.disc(p, INK, (x, .64, z), Z, .64, 1.1, 12)
    m.deck(p, STEEL, (0, 1.37, .04), (7, .88, 5.92), 1.27, .36)
    m.oval("robot__Body", "#FFFFFF", (0, 4.4, .2), (3.38, 3.52, 2.73), .54, .69, lat=8, lon=20)
    m.box(p, STEEL, (0, 4.42, -2.12), (5.57, 4.17, .98), 1.22, .45, steps=4)
    for sign in (-1, 1):
        x = sign*1.28
        for z, r, color in [(-2.63, 1.19, COPPER), (-2.78, .99, MILK)]:
            m.disc(p, color, (x, 4.92, z), Z, r, .31, 16)
        for a in np.linspace(-1.2, 1.2, 5):
            v = sin(a)*X+cos(a)*Y
            at = np.array([x, 4.92, -2.93])
            m.bar(p, INK, at+.61*v, at+.83*v, .048, 5)
        m.bar(p, "#C85A2A", (x, 4.78, -2.92), (x+sign*.42, 5.37, -2.92), .08)
        m.disc(p, INK, (x, 4.78, -2.94), Z, .15, .11, 10)
    m.box("emit_display", TEAL, (-.47, 3.15, -2.61), (2.61, .54, .22), .25, .09)
    m.disc("robot__Lamp", "#FFFFFF", (1.58, 3.15, -2.62), Z, .39, .25, 12)
    m.disc("emit_standby_led", "#F5A623", (1.58, 3.15, -2.75), Z, .24, .12, 12)
    m.disc(p, COPPER, Y*7.39, Y, 2.42, .77, 20)
    m.box(p, SLATE, (0, 8.87, .06), (5.53, 3.48, 4.72), 1.41, .99, steps=3, roll=2)
    m.box(p, DARK, (0, 8.95, -2.31), (4.8, 2.48, .74), 1.16, .31, steps=4)
    for x in (-1.08, 1.08):
        m.oval("eyes", TEAL, (x, 9, -2.69), (.29, .49, .11), .8, lat=4, lon=10)
        m.bar("eyes_shut", TEAL, (x-.29, 9, -2.7), (x+.29, 9, -2.7), .08)
    m.disc(p, GOLD, Y*10.57, Y, 3, .49, 28)
    m.oval(p, COPPER, Y*10.63, (2.56, 1.37, 2.56), .83, lat=6, lon=20)
    return m


def chilled_mirror_hygrometer() -> Tool:
    m = Tool("chilled_mirror_hygrometer")
    m.deck(P, INK, Y*.47, (13.87, .94, 11.67), 1.62, .4)
    m.box(P, MILK, (0, 2.73, .39), (14, 4.18, 11.22), 1.41, .93, steps=5, roll=3)
    m.deck(P, TIN, (0, 4.72, .73), (13.52, .54, 10.38), 1.68, .23)
    m.box(P, BLUE, (0, 2.91, -4.74), (13.46, 3.76, 1.34), 1, .46, steps=4)
    m.screen(-2.3, 3.02, -5.43, 7.46, 2.67)
    for x in (3.3, 5.39):
        m.disc(P, GOLD, (x, 3, -5.51), Z, .91, .88)
        m.disc(P, DARK, (x, 3, -5.92), Z, .52, .16)
    for y, r, d, color in [(5.16, 3.34, .65, BLUE), (5.53, 2.81, .71, GOLD),
                           (5.87, 2.34, .12, DARK), (5.94, 2.18, .12, SHINE)]:
        m.disc("mirror", color, (2, y, -.38), Y, r, d, 32)
    for z in (-2, -.55, .9, 2.35, 3.8):
        m.oval(P, SLATE, (-4.08, 4.98, z), (1.22, .14, .27), .46, lat=4, lon=12)
    return m


def ref_meter_ls85() -> Tool:
    m = Tool("ref_meter_ls85")
    m.deck(P, INK, Y*.43, (15.7, .86, 13.5), 1.58, .36)
    m.box(P, MILK, (0, 2.91, .47), (16, 4.87, 13.06), 1.45, 1.03, steps=5, roll=3)
    m.deck(P, TIN, (0, 5.28, .7), (14.3, .53, 10.98), 1.3, .22)
    m.box(P, INK, (0, 3.15, -6.01), (15.61, 5.7, 1.32), 1.04, .51, steps=4)
    m.screen(-3.16, 3.32, -6.675, 7.79, 3.36)
    m.box(P, YELLOW, (0, 5.48, -6.62), (13.47, .47, .21), .22, .08)
    for x in (2.07, 3.66, 5.25, 6.84):
        for y in (2.2, 3.97):
            m.disc(P, SLATE if x < 5 else YELLOW, (x, y, -6.66), Z, .58, .47, 12)
    # Probe clipped across the lid, with a brass pin and two finger stops.
    for x in (-4.5, 1.55):
        m.deck(P, SLATE, (x, 5.53, -.8), (1, .44, 1.5), .46, .2)
    m.bar("probe", DARK, (-5.8, 5.52, -.8), (2.25, 5.52, -.8), .46, 12)
    for x in (-4.9, 2.22):
        m.disc("probe", YELLOW, (x, 5.37, -.8), X, .63, .53)
    m.bar("probe", GOLD, (2.1, 5.58, -.8), (6, 5.58, -.8), .2)
    for x in (-3, -1.5, 0, 1.5, 3):
        m.oval(P, SLATE, (x, 5.55, 3.29), (.23, .09, 1.41), .5, lat=4, lon=8)
    return m


def fm3_field_meter_case() -> Tool:
    m = Tool("fm3_field_meter_case")
    m.deck(P, STEEL, (0, .49, .045), (6, .98, 3.91), .63, .26, 5)
    m.deck(P, INK, (0, .89, -.18), (5.65, .34, 3.27), .47, .14)
    m.box(P, STEEL, (0, 1.74, 1.68), (5.98, 2.52, .64), .52, .26, steps=5)
    m.box(P, DARK, (0, 1.86, 1.38), (5.53, 1.91, .34), .47, .15)
    for x in range(-2, 3):
        m.box(P, SLATE, (x, 1.91, 1.22), (.89, 1.59, .22), .43, .09)
    for x in (-1.78, 1.78):
        m.disc(P, GOLD, (x, 1.05, 1.28), X, .22, .8, 12)
        m.box(P, GOLD, (x, .52, -1.94), (.57, .56, .12), .15, .05)
    m.deck("meter", YELLOW, (-1.07, 1.32, -.22), (1.93, .75, 2.52), .42, .31, 4)
    m.deck("meter", DARK, (-1.07, 1.69, .26), (1.57, .13, .97), .24, .06)
    m.disc("meter", INK, (-1.07, 1.78, -.81), Y, .41, .44)
    m.bar("meter", TIN, (-1.2, 1.98, -.97), (-.94, 1.98, -.65), .06)
    for x in (.75, 1.72):
        m.bar("leads", TIN, (x, 1.13, -1.38), (x, 1.13, .35), .26, 12)
        m.disc("leads", MILK, (x, 1.13, .41), Z, .31, .31, 12)
        m.bar("leads", GOLD, (x, 1.13, .5), (x, 1.13, .96), .09)
    return m


def mug_ring() -> Tool:
    m = Tool("mug_ring")
    # The handle side stayed dry. Taper both ends and leave two pale patches.
    rows = []
    for i in range(61):
        a = (i-4)*np.pi/32
        radial = cos(a)*X + sin(a)*Z
        width = (.23+.05*cos(4*a))*min(1, .22+.28*min(i, 60-i))
        rows.append([(2.22+width*cos(t))*radial + (.04+.04*sin(t))*Y
                     for t in np.arange(8)*np.pi/4])
    m.skin("stain", [(12, "#5A3A22"), (21, "#7A5434"), (44, "#5A3A22"),
                     (52, "#7A5434"), (60, "#5A3A22")], rows, ends=True)
    return m


MODELS = (lab_calibration_bench, dry_well_calibrator, env_chamber_cart,
          md2p_humidity_generator, chilled_mirror_hygrometer,
          ref_meter_ls85, fm3_field_meter_case, mug_ring)

if __name__ == "__main__":
    unknown = set(sys.argv[1:]) - {build.__name__ for build in MODELS}
    if unknown:
        sys.exit("No such model: "+", ".join(sorted(unknown)))
    for build in MODELS:
        if len(sys.argv) == 1 or build.__name__ in sys.argv[1:]:
            model = build()
            model.write_glb(Path(__file__).resolve().parents[2]/"assets"/"voxels_cute"/(model.name+".glb"))
            sheet(model, 150, 540)
