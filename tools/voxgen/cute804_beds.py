"""Run python tools/voxgen/cute804_beds.py for the four beds and their sheets."""
from pathlib import Path

import numpy as np

from build_substrates import APRICOT, MOSS, PEACH, SHALE, SHALE_EDGE, SLATE, SPORE
from cute_mesh_glb import MeshModel
from cute_round_buildings import sheet as proof
from prop497_kit import ball, turned

# In the room, in tank voxels. Each outline goes round the bowl, the doorway
# and the taller stones, and every point of it is in plain sight of its middle.
# The end pieces (place along the side, radius, height) reach the full size of the floor.
# The one at the back stays below the silk at a burrow's door.
STANDARD = {
    "size": (6, 4),
    "foot": 2.915,  # The soil slopes down to 2.92 at its rim.
    "ends": {"left": (.45, .36, .17), "right": (.2, .44, .22), "back": (1.3, .44, -.11), "front": (.1, .58, .27)},
    "middle": (2.2, .7),
    "outline": ((.22, -3.55), (1.3, -3.66), (2.5, -3.5), (2.75, -2.95), (3.6, -2.72), (4.4, -2.65),
                (5.0, -2.35), (5.5, -1.4), (5.6, 0), (5.52, 1.2), (5.15, 2.35), (4.3, 3.2),
                (3.3, 3.5), (3.02, 2.85), (2.45, 2.68), (1.7, 2.92), (1.2, 3.35), (.4, 3.64), (-.9, 3.66),
                (-2.1, 3.6), (-2.2, 3.3), (-1.82, 2.8), (-1.68, 1.9), (-1.86, 1.1), (-2.35, .45),
                (-2.2, .14), (-1, .1), (.0, -.2), (.2, -.8), (.2, -2)),
    # The front and the right side rise. She, her roach and her places keep to the low part.
    "rise": lambda x, z: np.maximum(ramp(z, 2.55, 3.3), ramp(x, 4.95, 5.5)),
    "cushions": ((5.05, 1.95, .62, .3), (4.55, 2.65, .5, .22), (5.3, -.55, .4, .2), (3.75, 3.1, .42, .17),
                 (-.72, 3.3, .42, .19), (.88, 3.3, .3, .14), (-1.6, 3.35, .3, .15)),
    "sprigs": ((5.05, 1.95, .3), (.1, 3.5, .27), (5.3, -.55, .2), (-1.6, 3.35, .15)),
    "stones": ((4.75, 2.35, .52, .27), (5.18, 1.72, .27, .16), (-.75, 3.3, .34, .2)),
}
CRIB = {
    "size": (5, 4),
    "foot": 3,
    "ends": {"left": (.42, .24, .14), "right": (.7, .34, .32), "back": (2.72, .2, .12), "front": (.4, .6, .27)},
    "middle": (3.1, 1.75),
    "outline": ((2.62, -3.3), (2.95, -3.4), (3.12, -2.9), (3.5, -2.25), (4.25, -2.05), (4.72, -1.6),
                (4.8, 0), (4.76, 1.6), (4.6, 2.7), (4.0, 2.95), (3.75, 3.3), (3.5, 3.72), (2.4, 3.8),
                (.8, 3.72), (-.7, 3.8), (-1.75, 3.7), (-1.98, 3.3), (-1.9, 2.5), (-1.98, 1.75),
                (-1.7, 1.12), (-.8, .98), (.8, .86), (2.2, .8), (2.52, .45), (2.58, -1.2)),
    "rise": lambda x, z: np.maximum(ramp(z, 2.95, 3.5), ramp(x, 4.35, 4.75)),
    "cushions": ((-.38, 3.45, .4, .18), (1.15, 3.45, .36, .16), (-1.55, 3.3, .32, .2),
                 (2.9, 3.4, .45, .2), (4.5, 1.6, .33, .24), (4.55, -1.25, .24, .15)),
    "sprigs": ((4.5, 1.6, .24), (.4, 3.48, .27), (-1.55, 3.3, .2)),
    "stones": ((-.9, 3.4, .42, .24), (2.75, 3.42, .34, .2), (4.48, 1.4, .24, .17)),
}
CREST = "#FFD6A4"
SHADE, SUN = "#4A8B58", "#79B75C"  # Close to the middle green, so the patches stay soft.
LOW = 3.06  # On top of the soil's own swell, and below the board at a burrow's door.


def ramp(v: np.ndarray, start: float, end: float) -> np.ndarray:
    t = np.clip((v - start) / (end - start), 0, 1)
    return t * t * (3 - 2*t)


def edge(place: dict):
    """The rounded outline: its distance from the middle by angle."""
    p = np.array(place["outline"]) - place["middle"]
    for _ in range(3):
        q = np.roll(p, -1, axis=0)
        p = np.stack((.75*p + .25*q, .25*p + .75*q), axis=1).reshape(-1, 2)
    angle, far = np.arctan2(p[:, 1], p[:, 0]), np.hypot(*p.T)
    order = np.argsort(angle)
    return lambda a: np.interp(a, angle[order], far[order], period=2*np.pi)


def cut(points: np.ndarray, faces: np.ndarray, side: np.ndarray, field) -> tuple:
    """Split triangles where `field` changes sign, with its values in `side`. Both halves share the new points."""
    side = np.where(abs(side) < .005, 0, side)
    points, new, halves = list(points), {}, ([], [])

    def between(i: int, j: int) -> int:
        key = (min(i, j), max(i, j))
        if key not in new:
            i, j = key
            low, high = 0., 1.
            for _ in range(24):
                t = (low + high)/2
                p = points[i] + t*(points[j] - points[i])
                if field(p[None])[0]*side[i] > 0:
                    low = t
                else:
                    high = t
            new[key] = len(points)
            points.append(p)
        return new[key]

    for face in faces:
        if not side[face].any():
            halves[1].append(face)
            continue
        for sign, half in zip((1, -1), halves):
            part: list[int] = []
            for i, j in zip(face, np.roll(face, -1)):
                if side[i]*sign >= 0:
                    part.append(i)
                if side[i]*side[j] < 0:
                    part.append(between(i, j))
            if any(k >= len(side) or side[k]*sign > 0 for k in part):
                half.extend((part[0], part[k], part[k+1]) for k in range(1, len(part)-1))
    return np.array(points), *(np.array(half, dtype=int).reshape(-1, 3) for half in halves)


def carpet(m: MeshModel, place: dict, points: np.ndarray, faces: np.ndarray, height, paint, rim: str,
           relief: float) -> None:
    """One thin layer: its top cut to the outline, a rolled edge that ends in the soil, and a base."""
    middle, far = np.array(place["middle"]), edge(place)

    def inside(p: np.ndarray) -> np.ndarray:
        d = p - middle
        return far(np.arctan2(d[:, 1], d[:, 0])) - np.hypot(*d.T)

    side = inside(points)
    # Move the nearest points onto the line, so that no thin splinters are left.
    near = abs(side) < .01
    d = points[near] - middle
    points[near] += d * (side[near] / np.hypot(*d.T))[:, None]
    points, faces, _ = cut(points, faces, np.where(near, 0, side), inside)

    def lay(p: np.ndarray, tris: np.ndarray, color: str) -> None:
        used, tris = np.unique(tris, return_inverse=True)
        x, z = p[used].T
        e = .02
        slope = [(height(x+e*i, z+e*j) - height(x-e*i, z-e*j)) / (2*e) for i, j in ((1, 0), (0, 1))]
        n = np.c_[-relief*slope[0], np.ones(len(x)), -relief*slope[1]]
        m.add("bed", color, (np.c_[x, height(x, z), z], n / np.linalg.norm(n, axis=1)[:, None], tris.reshape(-1, 3)))

    points = paint(points, faces, lay)
    # Paint may add points on the outline, so walk it in the finished top.
    ways: set[tuple] = set()
    exact = {}
    for colors in m.parts["bed"].values():
        for p, _, tris in colors:
            exact.update(zip(map(tuple, p.round(9)), p))
            for tri in p[tris].round(9):
                for i in range(3):
                    s, t = tuple(tri[i]), tuple(tri[(i+1) % 3])
                    if (t, s) in ways:
                        ways.remove((t, s))
                    else:
                        ways.add((s, t))
    after = dict(ways)
    loop = [min(after)]
    while after[loop[-1]] != loop[0]:
        loop.append(after[loop[-1]])
    assert len(loop) == len(ways), "The outline pinches or leaves a hole."
    top = np.array([exact[point] for point in loop])
    # Straight away from the middle, so that the roll can't fold over itself.
    away = (top - (middle[0], 0, middle[1])) * (1, 0, 1)
    away /= np.linalg.norm(away, axis=1)[:, None]
    rows = [top]
    for off, down in ((.07, .3), (.11, 1)):
        row = top + off*away
        row[:, 1] += (place["foot"] - top[:, 1])*down
        rows.append(row)
    n, i = len(top), np.arange(len(top))
    j = (i+1) % n
    pos = np.vstack(rows)
    tris = np.vstack([np.r_[np.c_[i, j, i+n], np.c_[j, j+n, i+n]] + k*n for k in (0, 1)])
    p, q, r = pos[tris].transpose(1, 0, 2)
    face = np.cross(q-p, r-p)
    face *= np.sign(np.sum(face[:n]*away))
    nor = np.zeros_like(pos)
    for corner in tris.T:
        np.add.at(nor, corner, face / np.linalg.norm(face, axis=1)[:, None])
    nor /= np.linalg.norm(nor, axis=1)[:, None]
    m.add("bed", rim, (pos, nor, tris))
    foot = np.vstack([rows[-1], (middle[0], place["foot"], middle[1])])
    m.add("bed", rim, (foot, np.tile((0., -1, 0), (n+1, 1)), np.c_[i, j, np.full(n, n)]))


def grid(xs: np.ndarray, rows: int) -> np.ndarray:
    n = len(xs)
    i = (np.arange(rows-1)[:, None]*n + np.arange(n-1)).ravel()
    return np.stack((np.c_[i, i+1, i+n], np.c_[i+1, i+n+1, i+n]), axis=1).reshape(-1, 3)


def domes(m: MeshModel, place: dict, spots: tuple, paints: tuple) -> None:
    """Cushions or stones, sunk a little so that a foot is hidden in the layer or the soil."""
    foot = place["foot"]
    for i, (x, z, r, h) in enumerate(spots):
        m.add("bed", paints[i % 2], ball((x, foot, z), (r, 3+h+.09-foot, r*.86), 7, 14, turned(x*3 + z), 0))
    for i, (side, (at, r, h)) in enumerate(place["ends"].items()):
        out = -1 if side in ("left", "back") else 1
        x, z = (out*(place["size"][0] - r), at) if side in ("left", "right") else (at, out*(place["size"][1] - r*.86))
        if foot < 3:  # Where the soil slopes away, a whole egg rests on it.
            half = (3+h+.2-foot)/2
            egg = ball((x, foot+half, z), (r, half, r*.86), 7, 12)
        else:
            egg = ball((x, foot, z), (r, h+.09, r*.86), 7, 12, low=0)
        m.add("bed", paints[i % 2], egg)


def moss(m: MeshModel, place: dict) -> None:
    def height(x, z):
        swell = np.sin(1.9*x + .6*z) * np.sin(1.7*z - .5*x + 1)
        return LOW + .012*swell + place["rise"](x, z)*(.08 + .05*np.sin(2.6*x + 1.3*z))

    def paint(points, faces, lay):
        def patches(p):
            x, z = p.T
            return np.sin(1.35*x + .7*z + .4) + np.sin(1.6*z - .8*x + 1.1) + .35*np.sin(2.9*x - 2.1*z)
        points, light, rest = cut(points, faces, patches(points) - .72, lambda p: patches(p) - .72)
        points, base, dark = cut(points, rest, patches(points) + .85, lambda p: patches(p) + .85)
        for tris, color in ((light, SUN), (base, MOSS[2]), (dark, SHADE)):
            lay(points, tris, color)
        return points

    xs, zs = np.arange(-2.7, 6.4, .43), np.arange(-3.9, 4.3, .37)
    x, z = np.meshgrid(xs, zs)
    x = x + np.where(np.arange(len(zs)) % 2, xs[1]/2 - xs[0]/2, 0)[:, None]
    carpet(m, place, np.c_[x.ravel(), z.ravel()], grid(xs, len(zs)), height, paint, SHADE, 4)
    domes(m, place, place["cushions"], (MOSS[2], SUN))
    for i, (x, z, h) in enumerate(place["sprigs"]):
        for side in (-1, 1):
            m.add("bed", MOSS[4], ball((x+side*.1, 3+h+.13, z), (.065, .2, .06), 5, 8, turned(-side*.6, 2)))
        if i < 2:
            top = 3+h+.64 if i else 5  # One stalk stands up to the full height.
            low = 3+h-.1
            m.add("bed", MOSS[4], ball((x, (low+top)/2 - .05, z-.03), (.035, (top-low)/2 - .05, .035), 6, 6))
            m.add("bed", SPORE, ball((x, top-.1, z-.03), (.09, .1, .09), 5, 8))


def sand(m: MeshModel, place: dict) -> None:
    wave, step = .66, 6

    def bend(x):
        return .34*np.sin(.75*x + .5) + .1*np.sin(1.9*x)

    def height(x, z):
        turn = 2*np.pi*(z + bend(x))/wave
        rise = place["rise"](x, z)
        return LOW + .05*rise + (.016 + .035*rise)*(np.cos(turn) + .2*np.sin(2*turn))

    # Rows of triangles follow the ripples, so that crest and trough have clean edges.
    xs = np.arange(-2.7, 6.5, .7)
    rows = np.arange(-41, 45) + .5
    x, v = np.meshgrid(xs, rows*wave/step)
    points = np.c_[x.ravel(), (v - bend(x)).ravel()]

    def paint(points, faces, lay):
        x, z = points[faces].mean(axis=1).T
        band = np.floor((z + bend(x))*step/wave + .5).astype(int) % step
        for color, those in ((CREST, band == 0), (APRICOT, band == 3), (PEACH, (band != 0) & (band != 3))):
            lay(points, faces[those], color)
        return points

    carpet(m, place, points, grid(xs, len(rows)), height, paint, PEACH, 4)
    domes(m, place, place["stones"], (SHALE_EDGE, SHALE))
    # Two smaller stones balance on the first one, up to the full height.
    x, z, r, h = place["stones"][0]
    for at, size, paint in ((3.53, (.34, .23, .3), SHALE), (3.86, (.2, .14, .17), SHALE_EDGE)):
        m.add("bed", paint, ball((x, at, z), size, 7, 12, turned(at)))


def bed(crib: bool, damp: bool) -> MeshModel:
    name = "substrate_" + ("frontier_moss" if damp else "rust_sand")
    m = MeshModel(name + ("_crib" if crib else ""))
    (moss if damp else sand)(m, CRIB if crib else STANDARD)

    # The crib slot is turned about. Its own drawing turns back, the bed does not.
    direction = np.array([-1, 1, -1]) if crib else np.ones(3)
    for chunks in m.parts["bed"].values():
        for points, normals, _ in chunks:
            points *= 2 * direction
            normals *= direction
    return m


if __name__ == "__main__":
    for small in (False, True):
        for green in (True, False):
            model = bed(small, green)
            model.write_glb(Path(__file__).resolve().parents[2]/"assets"/"voxels_cute"/(model.name+".glb"))
            proof(model, 205 if small else 25, 640)
