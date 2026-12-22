"""The plaza stop echoes the truck's canopy and cold-store door."""
from build_coffee import BISCUIT, CREAM, GOLD, JADE, LIGHT, MILK, MINT, PINE, STEEL
from check_cute_model import check_classic
from cute425_coffee_cup import takeaway
from cute425_coffee_truck import FRONT, UP, Truck, pitch
from cute425_coffee_wheel import OUT


def coffee_stop():
    m = Truck("coffee_stop")
    m.roughness = .68
    m.turn("body", [PINE, PINE, JADE, MINT, MINT, LIGHT, MINT], (0, 0, 0), UP,
           [(0, 0), (6.4, 0), (6.92, .38), (7, 1.05), (6.83, 2.2),
            (5.95, 3.1), (4.1, 3.55), (0, 3.55)], 32)
    m.disc("body", CREAM, (0, 0, 0), UP, 3.32, 35.6, 2.05, .45, 24)
    for y, radius, c, h in ((3.29, 3.57, JADE, 2.21), (5.16, 2.87, LIGHT, 1.16),
                            (15.65, 2.61, MINT, 1.34), (16.8, 2.41, GOLD, .66),
                            (33.7, 3.32, JADE, 1.39), (34.9, 5.17, STEEL, 1.03)):
        m.disc("body", c, (0, y, 0), UP, 0, h, radius, min(h*.31, .45), 24)
    # A clear 12 by 14 writing surface. The mouldings sit behind its plane.
    m.panel(JADE, (0, 25, -.48), (14, 16, 3.34), 2.28, .74, FRONT, 5)
    m.panel(BISCUIT, (0, 25, -2.12), (12.83, 14.87, .86), 1.8, .39, FRONT, 4)
    m.panel(MILK, (0, 25, -2.56), (12, 14, .62), 1.29, .26, FRONT, 4)
    for i in range(7):
        x = (i-3)*1.98
        c = MINT if i%2 == 0 else MILK
        m.panel(c, (x, 33.5, -2.69), (1.996, 1.13, 5.86), .46, .31, rot=pitch(-.21))
        m.panel(c, (x, 32.93, -5.42), (1.996, 1.82, .98), .81, .35, FRONT)
    # On the path home the ice crystal is visible instead of the timetable.
    m.panel(MINT, (0, 25, 1.01), (12.59, 14.56, 2.35), 1.86, .53, FRONT, 4)
    for x, y in ((0, 5.2), (4.72, 0), (3.35, 3.35), (-3.35, 3.35)):
        m.pin(MILK, (-x, 25-y, 2.19), (x, 25+y, 2.19), .43)
    m.bun(MILK, (0, 25, 2.22), (1.24, 1.24, .6), .88)
    for x in (-5.13, 5.13):
        for y in (19.13, 30.87):
            m.bun(GOLD, (x, y, 2.17), (.53, .53, .26), .92)
    takeaway(m, (0, 35.78, 0), 6.43, 14.22)
    return m


if __name__ == "__main__":
    model = coffee_stop()
    check_classic(model)
    model.write_glb(OUT / "coffee_stop.glb")
