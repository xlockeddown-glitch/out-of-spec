"""Takeaway and sign sizes of the roof sculpture, without the mounting plate."""
import numpy as np

from build_coffee import COFFEE, FROST, STEEL
from check_cute_model import check_classic
from cute392_river_pump_house import unit
from cute425_coffee_truck import Truck, UP, drink
from cute425_coffee_wheel import OUT


def takeaway(m, bottom, radius, height, part="cup", lid=True):
    template = Truck("roof")
    drink(template)
    # Keep the rolled lip, the swirling liquid, ice and bent straw. Discard
    # the metal plinth (all four strips end at or below the deck at 30.97).
    scale = np.array([radius/6.47, height/(43-30.84), radius/6.47])
    for group, paints in template.parts.items():
        if group == "glass" and not lid:
            continue
        for color, chunks in paints.items():
            for p, n, f in chunks:
                if p[:, 1].max() <= 30.97 and (color == STEEL or p[:, 1].min() < 30.84):
                    continue
                p = p - (0, 30.84, 3.5)
                if m.name == "coffee_cup":
                    p[:, 1] += .13*np.maximum(0, 1-p[:, 1]/6.56)
                # Shorten the horizontal run to stay inside the rim radius.
                if p[:, 1].min() > 10:
                    p[:, 2] -= .47*np.maximum(0, p[:, 2]-5)
                # Turn the spout towards +X so it reads in a front view.
                p = p[:, [2, 1, 0]]
                n = n[:, [2, 1, 0]]
                p[:, 2] *= -1
                n[:, 2] *= -1
                m.add("glass" if group == "glass" else part, color,
                      (bottom + p*scale, unit(n/scale), f))
    if lid:
        m.glass_parts.add("glass")
    if m.name == "coffee_cup":
        # Coffee-tinted clear wall beneath the colourless snap lid. Raise
        # the liquid slightly so the two bottom surfaces never coincide.
        profile = [(0, 0), (4.59, 0), (4.81, .17), (6.05, 6.39), (0, 6.45)]
        m.turn("glass", [FROST, FROST, COFFEE, COFFEE], bottom, UP, [(r*scale[0], y*scale[1]) for r, y in profile], 32)


def coffee_cup():
    m = Truck("coffee_cup")
    takeaway(m, (0, 0, 0), 2.5, 9)
    return m


if __name__ == "__main__":
    model = coffee_cup()
    check_classic(model)
    model.write_glb(OUT / "coffee_cup.glb")
