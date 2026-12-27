"""Run python tools/voxgen/cute803_silk_skein.py for the dome pickup and sheet."""
import sys
from math import tau
from pathlib import Path

import numpy as np

from cute413_shuttle import Hopper, unit
from cute_round_buildings import sheet

SILK, RIBBON, GOLD, LEATHER, INK = "#E8DEC0", "#5CA8A3", "#D4A359", "#6B4D30", "#1D222B"


def tarantula_silk_skein() -> Hopper:
    m = Hopper("tarantula_silk_skein")
    m.roughness = .9
    # One continuous bundle. Twelve cords twist together and tuck into the binding.
    # Distance along the bundle, fullness, depth of the grooves, colour up to here.
    half = [
        (.36, .77, 0, RIBBON), (.46, .77, 0, GOLD), (.52, .75, 0, LEATHER),
        (.56, .72, .02, LEATHER), (.86, .86, .06, SILK), (1.3, .97, .08, SILK),
        (1.7, 1, .08, SILK), (2.14, .97, .08, SILK), (2.5, .88, .08, SILK),
        (2.78, .71, .07, SILK), (2.94, .47, .04, SILK), (3, .2, 0, SILK),
    ]
    rows: list[np.ndarray] = []
    paints: list[str] = []
    angle = np.arange(48) * tau / 48
    for side in (-1, 1):
        for z, width, depth, paint in (reversed(half) if side < 0 else half):
            phase = angle + side*(z-1.7)*.22
            r = width - depth*(1-np.cos(12*angle))**2/4
            rows.append(np.column_stack((3*r*np.cos(phase), 2+2*r*np.sin(phase),
                                         np.full(len(angle), side*z))))
            paints.append(paint)
    # Keep the stripe boundaries welded, with the same normal on either side.
    strips = paints[:len(half)] + paints[len(half)+1:]
    bands = [(i+1, color) for i, color in enumerate(strips)
             if i+1 == len(strips) or strips[i+1] != color]
    m.skin("prop", bands, rows, ends=True)

    # Two gold threads slip out from under the tie and follow the twist.
    for side in (-1, 1):
        path = []
        for z, width, _, _ in half[3:-1]:
            spin = 2*tau/12 + side*(z-1.7)*.22
            r = width - (.06 if z in (.56, 2.94) else 0)
            path.append((3*r*np.cos(spin), 2+2*r*np.sin(spin), side*min(z, 2.86)))
        centers = np.array(path)
        along = unit(np.gradient(centers, axis=0))
        across = unit(np.cross(along, (0, 1, 0)))
        up = np.cross(along, across)
        t = np.arange(8)[:, None]*tau/8
        m.skin("prop", GOLD, [c+.065*(np.cos(t)*a+np.sin(t)*b)
                              for c, a, b in zip(centers, across, up)], ends=True)

    # A honey-coloured button with a thread through two dark eyelets.
    m.oval("prop", LEATHER, (0, 3.53, 0), (.49, .13, .49), lat=4, lon=16)
    m.oval("prop", GOLD, (0, 3.66, 0), (.43, .13, .43), lat=5, lon=16)
    for side in (-1, 1):
        m.oval("prop", INK, (.16*side, 3.784, 0), (.092, .022, .092), lat=4, lon=8)
    m.oval("prop", SILK, (0, 3.81, 0), (.17, .055, .045), lat=4, lon=8)
    return m


MODELS = (tarantula_silk_skein,)


def main(names: list[str]) -> None:
    unknown = set(names) - {build.__name__ for build in MODELS}
    if unknown:
        sys.exit("No such model: " + ", ".join(sorted(unknown)))
    for build in MODELS:
        if not names or build.__name__ in names:
            model = build()
            model.write_glb(Path(__file__).resolve().parents[2]/"assets"/"voxels_cute"/(model.name+".glb"))
            sheet(model, 150, 540)


if __name__ == "__main__":
    main(sys.argv[1:])
