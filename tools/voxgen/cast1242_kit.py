"""Slice 1242: the three main characters, Mika, Timo and Tuss, as the game wears them.

    hero = Hero("mika", JOINTS, suit="#7F6BE0")
    hero.add("torso", hero.suit, skin(...))     # cloth of the suit: the game dyes it in the player's color
    hero.write()                                # assets/voxels_cute/hero_mika.glb

Everything in the suit's own color, its dark or its light shade comes out as gray cloth of the finish `suit`, which
`HeroBody` paints. The leather of the boots, if `boot` names its color, is gray too, of the finish `boot`. `hands` gives a hanging hand and a closed one (`grip_*`), and the game shows one of the two.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cast_sculpt  # noqa: E402
from cast_sculpt import *  # noqa: E402,F401,F403
from cast_sculpt import FINISH, Person, hand, hex_rgb, skin  # noqa: E402

FINISH["suit"] = .86
FINISH["boot"] = .55
# How light the three shades of the suit are. The plain one leaves room above it for the light one.
SHADE = {"plain": "#D9D9D9", "dark": "#9A9A9A", "light": "#FFFFFF"}


def both(joints):
    """Adds the right side to joints given for the left: `arm_l` at -x also makes `arm_r` at +x."""
    out = dict(joints)
    for name, (x, y, z) in joints.items():
        if name.endswith("_l"):
            out[name[:-1] + "r"] = (-x, y, z)
    return out


class Hero(Person):
    short = True

    def __init__(self, name, joints, suit, dark=None, light=None, boot=None):
        for side in "lr":
            joints[f"grip_{side}"] = joints[f"hand_{side}"]
        joints["straps"] = joints["torso"]
        super().__init__(name, joints)
        self.dyed = {suit: SHADE["plain"], dark: SHADE["dark"], light: SHADE["light"]}
        self.boot = boot

    def add(self, part, color, shape, finish="cloth", tint=None):
        if color in self.dyed:
            color, finish = self.dyed[color], "suit"
        elif color == self.boot and part.startswith(("foot_", "shin_")):
            color, finish = SHADE["plain"], "boot"
        super().add(part, color, shape, finish, tint)

    def write(self, bake=True, standing=True):
        super().write(bake, standing)
        path = cast_sculpt.OUT / f"hero_{self.name}.glb"
        (cast_sculpt.OUT / f"cast_{self.name}.glb").replace(path)
        triangles, surfaces = sum(len(b[4]) for b in self.bits), len({b[:2].__repr__() for b in self.bits})
        assert triangles <= 30000 and surfaces <= 60 and path.stat().st_size <= 1_200_000, (triangles, surfaces)
        return 0
