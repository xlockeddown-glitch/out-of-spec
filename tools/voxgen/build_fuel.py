"""Rebuild the tractor fuel props with python tools/voxgen/build_fuel.py."""
from build_models import OUT, SHADOW
from voxlib import Model

# Bram's timber, tool steel and oxide red, with sun-faded paint and brass.
POST, WOOD, PLANK, HONEY = "#5A3A2A", "#8B6A3F", "#B57D4C", "#DCA664"
STEEL, EDGE, IRON = "#54606A", "#8C96A6", "#2A2F38"
OXIDE, RED, LIGHT, WINE = "#B0392B", "#DC4933", "#F56B46", "#892F29"
CREAM, SAND = "#FFE5AD", "#E6B979"
BRASS, GOLD, GLINT = "#C58A35", "#EDB84E", "#FFDC80"
TEAL, SEA, DEEP = "#4A7A82", "#66A39B", "#31545B"


def fuel_can() -> Model:
    m = Model("fuel_can", offset=(-4, 0, -2))
    for y, color in enumerate((WINE, OXIDE, RED, RED, RED, CREAM, RED)):
        m.box("tank", 0, 7, y, y, 0, 3, color)
        for x in (0, 7):
            for z in (0, 3):
                m.clear(x, y, z)
    # Pressed ribs on both cheeks, with wear along the shoulders.
    for z in (0, 3):
        for x in (1, 6):
            m.put("tank", x, 4, z, LIGHT)
            m.put("tank", x, 5, z, SAND)
            m.put("tank", x, 6, z, OXIDE)
        for x in (2, 5):
            m.put("tank", x, 2, z, OXIDE)
            m.put("tank", x, 4, z, OXIDE)
            m.put("tank", x, 1, z, WINE)
        m.box("tank", 3, 4, 3, 3, z, z, OXIDE)
        m.box("tank", 2, 3, 6, 6, z, z, LIGHT)
    m.box("cap", 0, 1, 7, 7, 1, 2, BRASS)
    m.box("cap", 0, 1, 8, 8, 1, 2, IRON)
    for x in (3, 7):
        m.box("handle", x, x, 7, 8, 2, 2, OXIDE)
    m.box("handle", 3, 7, 9, 9, 2, 2, RED)
    m.box("handle", 4, 5, 9, 9, 2, 2, LIGHT)
    return m


def fuel_dipstick() -> Model:
    m = Model("fuel_dipstick", offset=(-0.5, 0, -0.5))
    m.box("blade", 0, 0, 0, 4, 0, 0, "#48302A")
    m.put("blade", 0, 4, 0, "#76472E")
    m.box("blade", 0, 0, 5, 13, 0, 0, GOLD)
    for y in range(2, 13, 3):
        m.put("blade", 0, y, 0, SHADOW)
    m.put("grip", 0, 14, 0, BRASS)
    m.box("grip", -2, 2, 15, 15, 0, 0, GOLD)
    for x in (-2, 2):
        m.box("grip", x, x, 14, 15, 0, 0, BRASS)
    m.put("grip", -1, 15, 0, GLINT)
    return m


def bram_fuel_stand() -> Model:
    m = Model("bram_fuel_stand", offset=(-7, 0, -4))
    # Reclaimed pallet with steel shoes and a mismatched front board.
    for x in (0, 7):
        for z in (1, 6):
            m.box("rack", x, x, 0, 2, z, z, POST)
            m.put("rack", x, 0, z, STEEL)
        m.box("rack", x, x, 1, 1, 1, 6, WOOD)
    for z, color in enumerate((WOOD, PLANK, WOOD, PLANK, HONEY, PLANK), 1):
        m.box("rack", 0, 8, 3, 3, z, z, color)
    m.box("rack", 0, 7, 2, 2, 6, 6, POST)
    m.box("rack", 4, 6, 2, 2, 6, 6, STEEL)
    for x in (0, 12):
        m.box("rack", x, x, 0, 14, 0, 0, POST)
        m.box("rack", x, x, 0, 1, 0, 0, STEEL)
        m.box("rack", x, x, 13, 13, 0, 4, WOOD)
    for y in (4, 6, 12):
        m.box("rack", 1, 11, y, y, 0, 0, WOOD)
    # Store the cans narrow end out, filler caps nearest the customer.
    for x in (0, 3, 6):
        for y, color in enumerate((OXIDE, RED, CREAM, RED), 4):
            m.box("cans", x, x + 1, y, y, 3, 6, color)
        m.box("cans", x, x + 1, 8, 8, 6, 6, IRON)
        m.box("cans", x, x, 8, 8, 3, 4, LIGHT)
    # Banded drum, plunger and bent delivery spout.
    for y in range(8):
        color = STEEL if y in (0, 2, 6, 7) else TEAL
        m.disc_y("drum", 11.5, 5.5, 2.3, y, color)
    for y in (2, 6):
        m.box("drum", 10, 12, y, y, 7, 7, EDGE)
    m.box("drum", 10, 10, 3, 5, 7, 7, SEA)
    m.disc_y("drum", 11.5, 5.5, 1.5, 7, DEEP)
    m.box("pump", 11, 11, 8, 9, 5, 5, BRASS)
    m.put("pump", 11, 10, 5, EDGE)
    m.box("pump", 10, 12, 11, 11, 5, 5, IRON)
    m.box("pump", 11, 11, 9, 9, 6, 7, GOLD)
    m.put("pump", 11, 8, 7, IRON)
    # Blank board hangs one link lower on the right.
    for x in range(1, 8):
        y = 11 if x < 5 else 10
        m.box("sign", x, x, y, y + 2, 5, 5, HONEY)
        m.put("sign", x, y, 5, PLANK)
        if x in (2, 7):
            m.box("sign", x, x, y + 2, 13, 5, 5, STEEL)
    # Short awning keeps the merchandise visible from above.
    for x in range(14):
        color = (TEAL, SEA, SEA, CREAM, CREAM)[x % 5]
        m.box("awning", x, x, 15, 15, 0, 2, color)
        m.box("awning", x, x, 14, 14, 2, 4, color)
        if x % 5 != 0:
            m.put("awning", x, 13, 4, color)
    m.box("awning", 8, 10, 15, 15, 0, 2, PLANK)
    m.box("awning", 8, 9, 15, 15, 1, 2, HONEY)
    m.put("awning", 8, 15, 0, SAND)
    m.put("awning", 10, 15, 2, SAND)
    return m


if __name__ == "__main__":
    for model in (fuel_can(), fuel_dipstick(), bram_fuel_stand()):
        model.write_glb(OUT / f"{model.name}.glb")
        model.write_vox(OUT / "source" / f"{model.name}.vox")
        print(model.name, model.size())
