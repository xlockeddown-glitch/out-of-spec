"""Rebuild the tractor fuel props with python tools/voxgen/build_fuel.py."""
import build_models as bm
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


def farm_fuel_tank() -> Model:
    m = Model("farm_fuel_tank", offset=(-20, 0, -11))
    # Two flared saddles. The barrel cuts the curve into their upper edges.
    for x in (7, 28):
        m.box("saddles", x - 2, x + 3, 0, 0, 2, 19, IRON)
        m.box("saddles", x - 1, x + 2, 1, 5, 4, 17, STEEL)
        m.box("saddles", x - 1, x + 2, 5, 8, 3, 18, STEEL)
        for z in (3, 18):
            m.box("saddles", x, x + 1, 2, 5, z, z, IRON)
            m.box("saddles", x, x + 1, 3, 3, z, z, BRASS)

    # Dished ends, a faded crown and a cream stripe around both cheeks.
    radii = (4.5, 7, 8.5, 9.5, 10)
    for x in range(37):
        m.disc_x("tank", x, x, 15, 11, radii[min(x, 36 - x, 4)], TEAL)
    for (x, y, z), (part, _) in m.voxels.items():
        if part == "tank":
            if y < 10:
                m.put(part, x, y, z, DEEP)
            elif y in (16, 17):
                m.put(part, x, y, z, CREAM if y == 17 else SAND)
            elif y >= 21:
                m.put(part, x, y, z, SEA)
    for x in (7, 28):
        m.disc_x("straps", x, x + 1, 15, 11, 11, STEEL)
        for z in (0, 21):
            m.box("straps", x, x + 1, 12, 13, z, z, IRON)
            m.box("straps", x, x + 1, 13, 13, z, z, BRASS)
            m.box("straps", x, x + 1, 18, 18, z, z, EDGE)
        m.box("straps", x, x + 1, 25, 25, 8, 13, EDGE)

    # Painted drop medallion and a brass-ended sight tube on +Z.
    for y, half in enumerate((1, 3, 4, 4, 4, 4, 4, 3, 1), 11):
        m.box("badge", 17 - half, 17 + half, y, y, 20, 20, DEEP)
    for y, half in enumerate((1, 2, 2, 1, 1, 0, 0), 12):
        m.box("badge", 17 - half, 17 + half, y, y, 20, 20, GOLD)
    m.box("badge", 16, 16, 14, 15, 20, 20, GLINT)
    for y in (9, 20):
        m.box("gauge", 23, 25, y, y, 18, 21, BRASS)
        m.put("gauge", 24, y, 21, GLINT)
    m.box("gauge", 24, 24, 10, 19, 21, 21, CREAM)
    m.box("gauge", 24, 24, 10, 15, 21, 21, GOLD)
    for y in range(11, 20, 2):
        m.put("gauge", 23, y, 20, DEEP)

    # Red filler cap and a short flanged outlet on the pump end.
    m.disc_y("cap", 13, 11, 3, 24, DEEP)
    m.disc_y("cap", 13, 11, 2, 25, BRASS)
    m.disc_y("cap", 13, 11, 3, 26, OXIDE)
    m.disc_y("cap", 13, 11, 2.5, 27, RED)
    m.box("cap", 11, 14, 27, 27, 10, 10, LIGHT)
    m.disc_x("outlet", 35, 36, 12, 11, 3, STEEL)
    m.disc_x("outlet", 37, 38, 12, 11, 1.5, BRASS)
    m.disc_x("outlet", 39, 39, 12, 11, 2.2, GOLD)
    m.disc_x("outlet", 39, 39, 12, 11, 1, IRON)
    return m


def farm_fuel_pump() -> Model:
    m = Model("farm_fuel_pump", offset=(-6, 0, -5))

    # Round off the cast base, narrow pedestal and broad meter housing.
    def course(y, width, depth, color):
        x0, z0 = 6 - width // 2, 5 - depth // 2
        m.box("enamel", x0, 11 - x0, y, y, z0, 9 - z0, color)
        for x in (x0, 11 - x0):
            for z in (z0, 9 - z0):
                m.clear(x, y, z)

    course(0, 12, 10, IRON)
    course(1, 12, 10, STEEL)
    course(2, 10, 8, WINE)
    for y in range(3, 14):
        course(y, 8, 8, OXIDE if y < 5 else RED)
    course(14, 10, 8, BRASS)
    course(15, 10, 8, GOLD)
    for y in range(16, 23):
        course(y, 10, 8, RED)
    course(23, 8, 8, LIGHT)
    course(24, 6, 6, RED)
    # Leave the whole cream window clear for the game's numbers.
    m.box("bezel", 1, 10, 16, 22, 8, 9, IRON)
    m.box("meter", 2, 9, 17, 21, 9, 9, CREAM)
    for x in (1, 10):
        for y in (16, 22):
            m.clear(x, y, 9)
            m.put("bezel", x, y, 8, GOLD)
    # Repeat the tank's drop on the service door.
    m.box("enamel", 3, 3, 5, 13, 8, 8, LIGHT)
    for y, half in enumerate((1, 2, 2, 2, 1, 1), 6):
        m.box("enamel", 6 - half, 5 + half, y, y, 8, 8, CREAM if y > 6 else SAND)
    m.put("enamel", 5, 8, 8, GLINT)
    m.disc_y("globe", 6, 5, 2, 25, BRASS)
    for y, radius in enumerate((2, 3, 3, 2), 26):
        m.disc_y("globe", 6, 5, radius, y, SAND if y == 26 else CREAM)

    # Rubber hose hangs in a U on +X, with the nozzle hooked into its cradle.
    m.box("hose", 10, 11, 18, 19, 2, 3, BRASS)
    m.box("hose", 11, 11, 6, 17, 2, 2, IRON)
    m.box("hose", 11, 11, 5, 6, 2, 3, IRON)
    m.box("hose", 11, 11, 4, 5, 3, 6, IRON)
    m.box("hose", 11, 11, 5, 6, 6, 7, IRON)
    m.box("hose", 11, 11, 6, 11, 7, 7, IRON)
    m.box("nozzle", 11, 11, 12, 12, 7, 8, GOLD)
    m.box("nozzle", 11, 11, 13, 16, 8, 8, TEAL)
    m.box("nozzle", 11, 11, 13, 15, 6, 6, STEEL)
    m.box("nozzle", 11, 11, 13, 13, 6, 8, STEEL)
    m.box("nozzle", 11, 11, 16, 17, 6, 8, SEA)
    m.box("nozzle", 10, 11, 17, 17, 5, 6, EDGE)
    # Crank with a turned wooden grip on the opposite side.
    m.disc_x("lever", 0, 1, 13, 5, 1.5, BRASS)
    m.box("lever", 0, 0, 13, 16, 5, 5, STEEL)
    m.box("lever", 0, 0, 16, 18, 5, 6, EDGE)
    m.box("lever", 0, 0, 18, 19, 6, 9, WOOD)
    m.box("lever", 0, 0, 19, 19, 7, 9, HONEY)
    return m


def prover_can() -> Model:
    m = Model("prover_can", offset=(-4, 0, -4))
    # Rolled brass foot, polished steel belly and sloping shoulders.
    m.disc_y("body", 4, 4, 3.5, 0, BRASS)
    for y, radius in enumerate((4, 4, 4, 3.5, 2.8), 1):
        m.disc_y("body", 4, 4, radius, y, STEEL if y == 1 else EDGE)
    for z in (0, 7):
        m.box("body", 3, 3, 2, 3, z, z, CREAM)
        m.box("body", 5, 5, 1, 3, z, z, STEEL)
    for x in (0, 7):
        m.box("body", x, x, 2, 3, 4, 4, CREAM)
    m.disc_y("body", 4, 4, 3, 5, GOLD)
    # Narrow neck with an open lip and alternating long and short graduations.
    for y in range(6, 10):
        m.disc_y("neck", 4, 4, 2.2, y, EDGE)
        m.put("sight", 3, y, 6, TEAL if y < 8 else SEA)
        m.box("sight", 4, 5 if y % 2 == 0 else 4, y, y, 6, 6, IRON)
    m.disc_y("neck", 4, 4, 1.5, 9, IRON)
    m.disc_y("neck", 4, 4, 3, 10, GOLD, hollow=1.5)
    m.box("neck", 2, 3, 10, 10, 6, 6, GLINT)
    m.box("handle", 0, 0, 4, 8, 3, 4, BRASS)
    m.box("handle", 0, 2, 8, 8, 3, 4, GOLD)
    m.box("seal", 6, 6, 5, 6, 5, 6, BRASS)
    m.box("seal", 6, 7, 4, 5, 7, 7, RED)
    m.put("seal", 6, 5, 7, LIGHT)
    return m


def main(argv=None):
    out, explicit_out, _ = bm.parse_out_arg(argv, OUT)
    for model in (fuel_can(), fuel_dipstick(), bram_fuel_stand(),
                  farm_fuel_tank(), farm_fuel_pump(), prover_can()):
        if bm.skip_contracted(model.name, out, explicit_out):
            print(f"Skipped {model.name} (has model contract)")
            continue
        (out / "source").mkdir(parents=True, exist_ok=True)
        model.write_glb(out / f"{model.name}.glb")
        model.write_vox(out / "source" / f"{model.name}.vox")
        print(model.name, model.size())


if __name__ == "__main__":
    main()
