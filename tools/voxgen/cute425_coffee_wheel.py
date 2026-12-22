"""The Ice Point's reversible half-scale rover tyre. Run after build_coffee.py."""
from math import sin, cos, tau
from pathlib import Path

import numpy as np

from build_coffee import (
    BISCUIT, COPPER, CREAM, DUST, INK, PEARL, RUBBER_DUST, RUST, SILVER, STEEL, TREAD, TYRE,
)
from check_cute_model import check_classic
from cute392_river_pump_house import House, loaf

OUT = Path(__file__).resolve().parents[2] / "assets/voxels_cute"


def coffee_wheel():
    m = House("coffee_wheel")
    m.roughness = .72
    # Clay fills the tread valleys, fading to clean rubber next to the hub.
    coat = [TYRE, TYRE, RUST, DUST, DUST]
    m.turn("wheel", coat + coat[::-1], (0, 0, 0), (1, 0, 0),
           [(0, -2.48), (4.8, -2.48), (6.1, -2.68), (7.1, -2.42),
            (7.58, -1.68), (7.68, 0), (7.58, 1.68), (7.1, 2.42),
            (6.1, 2.68), (4.8, 2.48), (0, 2.48)], 32)
    # Broad marshmallow cleats follow the crown, then hook down the shoulders.
    # Map arc length onto the tread so even the corners stay inside R=8.4.
    for i in range(16):
        p, n, f = loaf((2.69, .81, 1.14), .51, .46, 6, 12)
        x, y, z = p.T
        a = i*tau/16 + z/8
        radius = 7.59 + y - .91*(x/2.69)**4
        nx, ny, nz = n.T
        nx += ny * 3.64*x**3/2.69**4
        nz *= 8/radius
        n = np.column_stack((nx, ny*np.cos(a)-nz*np.sin(a), ny*np.sin(a)+nz*np.cos(a)))
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        p = np.column_stack((x, radius*np.cos(a), radius*np.sin(a)))
        # The rolling face wears clean first. Dust clings to both shoulders.
        dusty = np.abs(x[f].mean(axis=1)) > 2.1
        for color, mask in ((TREAD, ~dusty), (RUBBER_DUST, dusty)):
            ids, faces = np.unique(f[mask], return_inverse=True)
            m.add("wheel", color, (p[ids], n[ids], faces.reshape(-1, 3)))

    for s in (-1, 1):
        m.turn("wheel", [INK, INK, BISCUIT, CREAM, CREAM, CREAM, COPPER, SILVER, PEARL],
               (0, 0, 0), (s, 0, 0),
               [(0, 2.2), (4.66, 2.2), (4.65, 2.59), (4.33, 2.79),
                (3.96, 2.83), (2, 2.83), (1.8, 2.72), (1.59, 2.78),
                (1.28, 2.91), (0, 3)], 24)
        for i in range(4):
            a = i*tau/4
            m.turn("wheel", [COPPER, STEEL, SILVER], (0, 3.26*cos(a), 3.26*sin(a)), (s, 0, 0),
                   [(0, 2.72), (.51, 2.77), (.39, 2.94), (0, 2.98)], 8)
    return m


if __name__ == "__main__":
    model = coffee_wheel()
    check_classic(model)
    model.write_glb(OUT / "coffee_wheel.glb")
