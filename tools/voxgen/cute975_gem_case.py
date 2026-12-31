"""Jeweler's open display and loose stones. Front +Z, ten units to the meter."""
import json
from io import BytesIO

import numpy as np
from PIL import Image

from cute970_gems import angles, mix, ramp, xyz
from cute971_refractometer import Bench, GOLD, HONEY, OAK, WALNUT
from cute973_gem_wheel import save
from glb_joints import _read, _write
from prop497_kit import FRONT, OUT, Prop, flat, pill, plate, rgb, rings, unit

DATA = OUT.parents[1] / "data"
PITCH = 1.22
COLUMNS = np.arange(-3, 4) * PITCH
SHELVES = (11.80, 9.53)
ROW_HEIGHT = SHELVES[0] - SHELVES[1]
PAD_HEIGHT = .36
PAD_Z = .79
VELVET = "#0F4947"


class Cabinet(Bench):
    def bake(self):
        super().bake()
        for _, finish, _, n, _, color in self.bits:
            if finish == "metal":
                # Two bright windows reflected in the brass, even deep inside the hood.
                gleam = (n @ unit(np.array([-.38, .4, .84]))).clip(0, 1)**12
                gleam += (n @ unit(np.array([.65, .26, .72]))).clip(0, 1)**20
                color[:] = (color * [1.12, .87, .64] + gleam[:, None]*[.93, .84, .67]).clip(0, 1)

    def stand(self):
        # Long turned shanks between the bench's matching collars and spoon feet.
        for x in (-4.27, 4.27):
            for z in (-1.08, 1.08):
                at = (x, 0, z)
                self.lathe(OAK, [(0, 0), (.24, 0), (.3, .14), (.19, .51),
                                 (.28, 1.18), (.32, 1.67), (.22, 1.88),
                                 (.18, 2.55), (.27, 6.32), (.37, 6.6), (.32, 6.86), (.32, 7.52)],
                           at, sides=10, e=0, tint=lambda p, n: 1 + .22*n[:, 0])
                for y, r in [(.21, .30), (1.77, .29), (6.82, .36)]:
                    self.lathe(GOLD, [(r-.04, y), (r, y+.03), (r, y+.14), (r-.04, y+.16)],
                               at, sides=10, e=0, finish="metal")
                self.lathe(GOLD, [(.31, 8.66), (.37, 8.72), (.38, 8.94), (.33, 9.01)],
                           (x*.91, 0, z*.86), sides=10, e=0, finish="metal")
        self.box(WALNUT, (0, 1.32, 0), (9.04, .34, 2.7), .16)
        self.molding(OAK, (0, 1.44, 0), 8.97, 2.63, .38, .14, .08)
        self.box(WALNUT, (0, 7.54, 0), (9.22, 1.13, 2.78), .23)
        for x in (-2.07, 2.07):
            self.box(OAK, (x, 7.52, 1.41), (4.03, .88, .18), .09)
            self.put(WALNUT, plate(pill(3.72, .6, .2, 4), 1.49, 1.55, .049, at=(x, 7.52, 0)))
            self.stud((x, 7.52, 1.54), .132)
        self.box(OAK, (0, 8.25, 0), (10.24, .58, 3.32), .28, seg=2)
        self.molding(GOLD, (0, 8.23, 0), 10.28, 3.36, .32, .09, .035, "metal")
        self.molding(HONEY, (0, 8.49, 0), 10.18, 3.26, .43, .18, .12)
        self.molding(WALNUT, (0, 8.65, 0), 9.84, 2.94, .37, .04, .02)

    def frame(self):
        # Sweep a bullnose around four quarter circles. Each successive contour
        # follows the same corner centers, including the inset brass bead.
        mid = (0, 11.72, 0)

        def molding(profile, color, finish):
            rows = np.array([xyz(*pill(10-2*d, 5.56-2*d, 1.15-d, 7).T, z)
                             for d, z in profile])
            tangent = unit(np.roll(rows, -1, 1)-rows) + unit(rows-np.roll(rows, 1, 1))
            normals = np.cross(tangent, np.gradient(rows, axis=0))
            self.put(color, rings(rows + mid, normals), finish,
                     tint=lambda p, n: .94 + .16*n[:, 1] + .09*n[:, 2])

        molding([(.48, -1.39), (.15, -1.39), (.04, -1.34), (0, -1.21),
                 (0, 1.18), (.04, 1.31), (.13, 1.4), (.25, 1.43),
                 (.38, 1.4), (.48, 1.33), (.51, 1.19), (.51, 1.02)], "#854032", "satin")
        molding([(.37, 1.39), (.4, 1.445), (.46, 1.45), (.50, 1.4), (.51, 1.29)], GOLD, "metal")
        molding([(.51, 1.03), (.51, -.74)], VELVET, "cloth")
        self.put(WALNUT, plate(pill(9.32, 4.88, .81, 8), .64, 1.39, .1,
                               np.diag([1, 1, -1]), mid))
        for x in (-3.79, 3.79):
            for y in (9.14, 14.30):
                self.stud((x, y, 1.40), .103)
        for w, h, y, z in [(.94, .34, 9.34, 1.52), (.38, .46, 9.22, 1.62)]:
            self.put(GOLD, plate(pill(w, h, .147, 5), 1.36, z, .069, at=(0, y, 0)), "metal")
        for x in (-.32, .32):
            self.stud((x, 9.34, 1.51), .069)

    def stud(self, at, radius):
        self.lathe(GOLD, radius*np.array([(1, 0), (.97, .5), (.65, .91), (0, 1.03)]),
                   at, FRONT, 8, "metal", 0)

    def shelf(self, y):
        if y == SHELVES[0]:
            self.box(OAK, (0, y-.14, .32), (9.11, .17, 2.04), .08, seg=2)
            self.box(GOLD, (0, y-.13, 1.34), (9.03, .055, .056), .027, "metal")
        self.box(VELVET, (0, y-.051, .32), (8.99, .102, 2.03), .05, "cloth")
        u, v = np.meshgrid([-4.54, 4.54], [0, ROW_HEIGHT])
        self.put("#FFFFFF", flat(xyz(u, y+v, .06), (0, 0, 1)), "gloss")
        for x in COLUMNS:
            at = (x, y, PAD_Z)
            self.cushion(at)
            self.lathe(GOLD, [(.152, 1.9), (.207, 1.93), (.207, 2.041), (.167, 2.23)],
                       at, sides=10, finish="metal", e=0)
            self.lathe("#FFF3CA", [(0, 1.823), (.127, 1.85), (.158, 1.911)],
                       at, sides=10, finish="glow", e=0)

    def cushion(self, at):
        # Brush the velvet toward the rim, leaving a shadow in the seat of each stone.
        def nap(p, n):
            radius = np.hypot(p[:, 0]-at[0], p[:, 2]-at[2])
            return .64+.50*n[:, 1]**2+.48*beam(radius-.39, .098)-.25*beam(radius, .25)

        self.lathe(GOLD, [(.50, -.01), (.555, .018), (.555, .093), (.52, .113)],
                   at, sides=14, finish="metal", e=0)
        self.lathe(VELVET, [(.51, .09), (.543, .131), (.53, .265), (.482, .332),
                            (.37, PAD_HEIGHT), (0, PAD_HEIGHT)], at, sides=14, finish="cloth", e=0,
                   tint=nap)


def texture(doc, blob, material, uv, paint, emission=0):
    """Store a color map in the GLB. Use the same coordinates for reflected and emitted light."""
    def append(data):
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        blob.extend(data)
        blob.extend(b"\0" * (-len(blob) % 4))
        doc["buffers"][0]["byteLength"] = len(blob)
        return len(doc["bufferViews"]) - 1

    mat = doc["materials"][material]
    image = BytesIO()
    Image.fromarray(np.round(paint.clip(0, 1)*255).astype("u1")).save(image, format="PNG")
    images = doc.setdefault("images", [])
    images.append({"bufferView": append(image.getvalue()), "mimeType": "image/png"})
    textures = doc.setdefault("textures", [])
    textures.append({"source": len(images)-1})
    source = {"index": len(textures)-1}
    mat["pbrMetallicRoughness"]["baseColorTexture"] = source
    if emission:
        mat.update(emissiveFactor=[emission]*3, emissiveTexture=source)
    index = len(doc["accessors"])
    doc["accessors"].append({"bufferView": append(uv.astype("<f4").tobytes()),
                             "componentType": 5126, "count": len(uv), "type": "VEC2"})
    for surface in doc["meshes"][0]["primitives"]:
        if surface["material"] == material:
            surface["attributes"]["TEXCOORD_0"] = index


def finishes(case, doc, blob):
    # Warm cones repeat behind the lamps, without fourteen live lights in the dome.
    for i, mat in enumerate(doc["materials"]):
        name = mat["name"]
        if name == "glow":
            mat["emissiveFactor"] = [1, .68, .24]
            mat["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": 3}}
            doc["extensionsUsed"] = ["KHR_materials_emissive_strength"]
        elif name == "gloss":
            mat["name"] = "lining"
            mat["pbrMetallicRoughness"]["roughnessFactor"] = .95
            pos = np.concatenate([b[2] for b in case.bits if b[1] == name])
            uv = np.c_[.5+pos[:, 0]/PITCH, 1-(pos[:, 1]-SHELVES[1])/ROW_HEIGHT]
            v, u = np.mgrid[:128, :64]
            depth = (v+.5)/128
            dx = (u-31.5)/64
            pool = np.exp(-(dx/(.057+.54*depth))**2 - ((depth-.16)/.32)**2)
            light = mix(rgb("#09332F"), rgb("#FFA346"), pool*np.minimum(1, 7*depth))
            light *= case.rng.normal(1, .034, (*depth.shape, 1))
            texture(doc, blob, i, uv, light, .34)
        elif name == "satin":
            # Run the grain along the legs and around the corner of the walnut frame.
            coords = []
            for _, finish, p, _, _, _ in case.bits:
                if finish != name:
                    continue
                x, y, z = p.T
                if y.min() < .01:
                    coords.append(np.c_[y*.4, x+z])
                elif y.max() > 14.4:
                    inward = np.maximum(np.abs(p[:, :2]-[0, 11.72])-[3.85, 1.63], 0)
                    coords.append(np.c_[(x+y)*.25, np.linalg.norm(inward, axis=1)+.25*z])
                else:
                    coords.append(np.c_[x*.32, y+.48*z])
            v, u = np.mgrid[:128, :128:2]*np.pi/64
            fiber = v*14 + 1.5*np.sin(u+2*v) + .7*np.sin(3*u-v)
            grain = .86+.062*np.sin(fiber)+.055*np.cos(2*fiber+u)+.036*np.sin(4*fiber)
            texture(doc, blob, i, np.concatenate(coords), grain)


def build_case():
    case = Cabinet("gem_case")
    case.stand()
    case.frame()
    for y in SHELVES:
        case.shelf(y)
    save(case, 14000)
    path = OUT / "gem_case.glb"
    doc, blob = _read(path)
    finishes(case, doc, blob)
    _write(path, doc, blob)

    slots = [[round(float(x), 2), round(y+PAD_HEIGHT, 2), PAD_Z] for y in SHELVES for x in COLUMNS]
    about = "Cushion tops [x, y, z] in gems.json order. Top row first, left to right from +Z. Ten units per meter."
    rows = ",\n\t\t".join(map(json.dumps, slots))
    layout = '{\n\t"_about": %s,\n\t"slots": [\n\t\t%s\n\t]\n}\n' % (json.dumps(about), rows)
    path = DATA / "gem_case.json"
    temp = path.with_suffix(".json.tmp")
    temp.write_text(layout, encoding="utf-8")
    temp.replace(path)


def outline(look, count):
    """Trace the convex envelope from the card, keeping sharp corners in polygon cuts."""
    if "corners" in look:
        return np.array(look["corners"][::-1])
    a = angles(count) + np.pi/2
    rays = np.c_[np.cos(a), np.sin(a)]
    if "wide" in look:
        return rays * [look["wide"], 1]

    # Intersect each ray with the nearest supporting tangent of the round lobes.
    t = angles(512)
    normals = np.c_[np.cos(t), np.sin(t)]
    support = np.maximum.reduce([normals @ [x, y]+r for x, y, r in look["balls"]])
    return rays * np.min(support / (rays @ normals.T).clip(1e-6), axis=1)[:, None]


def courses(name, look):
    """Profile from culet to table. Staggered rings give alternating kite and star facets."""
    style = look["cut"]
    if style == "dome":
        # Broad, shallow star dome, full opal oval and a steep, high cat's-eye.
        depth, power = {"star_sapphire": (.62, .84), "opal": (.72, 1), "cats_eye": (.81, 1.13)}[name]
        return [(np.cos(t)**power, depth*np.sin(t), 0) for t in np.linspace(-np.pi/2, np.pi/2, 13)]
    if style == "step":
        return [(0, -.68, 0), (.32, -.665, 0), (.63, -.5, 0), (.85, -.29, 0),
                (1, -.055, 0), (1, .055, 0), (.89, .21, 0), (.75, .325, 0),
                (.59, .395, 0), (0, .395, 0)]
    if style == "rose":
        return [(0, -.44, 0), (.53, -.34, -.44), (.86, -.19, 0), (1, -.06, 0),
                (1, .05, 0), (.82, .245, -.48), (.59, .38, -.96), (.37, .46, -1.44),
                (.18, .50, -1.92), (0, .52, 0)]
    if style == "slab":
        return [(0, -.24, 0), (.77, -.24, 0), (1, -.115, 0), (1, .09, 0),
                (.91, .185, 0), (.76, .22, 0), (0, .22, 0)]
    if style == "rim":
        return [(0, -.58, 0), (.58, -.41, .48), (1, -.05, 0), (1, .055, 0),
                (.89, .217, -.46), (.75, .29, -.92), (0, .29, 0)]
    if name == "emberheart":
        return [(0, -.68, 0), (.62, -.41, 0), (1, -.055, 0), (1, .055, 0),
                (.64, .34, 0), (0, .42, 0)]
    return [(0, -.77, 0), (.51, -.51, .44), (.84, -.23, 0), (1, -.05, 0), (1, .05, 0),
            (.84, .224, -.47), (.61, .362, -.94), (.45, .409, -1.41), (0, .409, 0)]


class Jewel(Prop):
    def __init__(self, name, look):
        super().__init__("gem_cut_"+name)
        sides = {"ruby": 16, "alexandrite": 20, "peridot": 18, "dustrose": 14,
                 "watermelon_tourmaline": 24, "frostlight": 20, "tidestone": 22}.get(name, 24)
        edge = outline(look, sides)
        rows = []
        for r, z, shift in courses(name, look):
            step = int(np.floor(shift))
            row = np.roll(edge, -step, axis=0)
            row = mix(row, np.roll(row, -1, axis=0), shift-step)
            rows.append(xyz(*(row*r).T, z))
        points = np.array(rows)
        p, _, f = rings(points, points)
        a, b, c = p[f].transpose(1, 0, 2)
        cross = np.cross(b-a, c-a)
        keep = np.linalg.norm(cross, axis=1) > 1e-8
        f, cross = f[keep], cross[keep]
        # Orient each normal away from the stone's interior before smoothing.
        inward = ((a[keep]-p.mean(0))*cross).sum(axis=1) < 0
        cross[inward] *= -1
        if look["cut"] == "dome":
            n = np.zeros_like(p)
            for corner in f.T:
                np.add.at(n, corner, cross)
            # All the copies of a pole share a single tangent plane.
            n[:sides], n[-sides:] = [0, 0, -1], [0, 0, 1]
            n = unit(n)
        else:
            p = p[f].reshape(-1, 3)
            n = np.repeat(unit(cross), 3, axis=0)
            f = np.arange(len(p)).reshape(-1, 3)
        # Map mineral zones through the crown and pavilion. Leave a gutter at the girdle.
        coords = p[:, :2].copy()
        if name == "opal":
            # Wrap the flecks around the curved flanks instead of streaking at the equator.
            coords *= 1-.40*abs(p[:, 2:3])
        elif look["cut"] != "dome":
            # Give the narrow vertical belt a strip of color of its own.
            coords[p[:, 2] < 0] *= .94
        self.uv = .5 + coords*[1, -1]/2.12
        self.paint = mineral(name, look, edge, points)
        h = {"duskglass": .745, "ringlight": .84, "dustrose": .84, "peridot": .91,
             "emberheart": .93, "frostlight": .91}.get(name, .88)
        center = (p.min(0)+p.max(0))*.5
        center[1] = p[:, 1].min()
        self.put("#FFFFFF", ((p-center)*(h/np.ptp(p[:, 1])), n, f), "gloss",
                 tint=lambda p, n: .74+.26*abs(n[:, 2]))

    def bake(self):
        # Light comes through the pavilion. Use facet reflections instead of contact shade.
        for _, _, _, normal, _, color in self.bits:
            window = (normal @ unit(np.array([.52, .53, .68]))).clip(0, 1)**24
            color[:] = np.minimum(1, color + .21*window[:, None])

    def write_stone(self):
        save(self, 600)
        path = OUT / (self.name+".glb")
        doc, blob = _read(path)
        texture(doc, blob, 0, self.uv, self.paint, .52)
        doc["materials"][0]["pbrMetallicRoughness"]["roughnessFactor"] = .16
        _write(path, doc, blob)


def beam(distance, width):
    return np.exp(-(distance/width)**2)


def facet_light(x, y, points, style):
    """Project each crown triangle, with a narrow flash along the polished junctions."""
    light = np.zeros_like(x)
    glint = np.zeros_like(x)
    rng = np.random.default_rng(975)

    def side(p, q):
        return (q[0]-p[0])*(y-p[1])-(q[1]-p[1])*(x-p[0])

    start = np.argmax(points[:, 0, 2] > 0)
    for tier, (a, b) in enumerate(zip(points[start:], points[start+1:])):
        for i in range(len(a)):
            for u, v, w in [(a[i-1], a[i], b[i]), (a[i-1], b[i], b[i-1])]:
                normal = np.cross(v-u, w-u)
                if normal[2] < 1e-7:
                    continue
                n = unit(normal)
                # Barycentric coordinates in the face, before dividing by area.
                s, t, h = side(u, v), side(v, w), side(w, u)
                mask = (s >= 0) & (t >= 0) & (h >= 0)
                if not mask.any():
                    continue
                k = s[mask]/normal[2]
                if style == "step":
                    tone = .46 + .24*np.cos(i*2.5+tier*3.1)+.18*(k-.5)
                else:
                    tone = rng.uniform(.14, .83) + .26*(k-.5)
                light[mask] = tone
                highlight = max(n @ [-.43, .39, .815], n @ [.61, .24, .755], 0)**45
                seam = np.minimum.reduce([s[mask]/np.linalg.norm(v-u), t[mask]/np.linalg.norm(w-v),
                                          h[mask]/np.linalg.norm(u-w)])
                # A broad table is a single plane, with no spokes between triangles.
                if n[2] < .999:
                    glint[mask] = .84*highlight+.14*beam(seam, .005)
    return light, glint


def cabochon(name, x, y, r, a):
    """Silk in sapphire and chrysoberyl, shifting patches of fire in black opal."""
    if name == "star_sapphire":
        silk = .022*np.sin(91*a+.6*r)+.018*np.cos(149*a)
        light = .32+.19*y+.31*r**5+silk+.32*beam(r, .39)
        color = ramp("#131748 #1E319E #4E68E8 #899DFF #E3F4FF", light)
        spoke = r*np.cos(3*a+.13)
        flare = (beam(spoke, .043)+.53*beam(spoke, .17)+.77*beam(r, .22)) * (1-r**3)
        color = mix(color, rgb("#FFFFFF"), flare)
    elif name == "cats_eye":
        silk = .038*np.sin(y*103+6*x*x)+.022*np.cos(y*221+x*4)
        dx = x+.092-.046*y*y
        light = .42+.15*y+.18*r**4+silk+.24*beam(dx, .22)-.12*np.sin(6*x)
        color = ramp("#5A1906 #9B4105 #E78C10 #FFCA3F #FFF5AA", light)
        color = mix(color, rgb("#FFFEDE"), beam(dx, .029)+.47*beam(dx, .103))
    else:
        # Fold the spectrum into irregular seams, then split it into minute flecks.
        rng = np.random.default_rng(97)
        grain = rng.normal(0, .046, x.shape)
        vein = 7*y-6*x+1.2*np.sin(5*x+3*y)+.45*np.sin(17*y-11*x)+.26*np.cos(39*x+22*y)
        vein += .19*np.cos(57*x-63*y)+.17*np.sin(81*y+12*x)
        fire = .5+.43*np.sin(vein)+grain
        hue = .5+.42*np.sin(5*x+4*y+.66*np.cos(9*y-5*x))+.1*np.sin(vein)+grain
        flash = ramp("#9624ED #1944FF #00DEEF #26F56F #FFDC27 #FF490C #DE1266", hue)
        color = mix(rgb("#12113D"), flash, fire**2 + .13)
        color = mix(color, rgb("#FFF6B3"), np.maximum(0, grain-.057)*4*fire)
    # A window reflection wrapping the shoulder of the convex dome.
    gleam = beam(r-.87, .05)*beam(a-2.09, .51) + .50*beam(r-.78, .16)*beam(a-2.23, .55)
    return mix(color, rgb("#FFFBEF"), gleam)


def frost(x, y):
    # Three fern fronds with paired, tapered leaflets and a finer fringe of ice.
    ice = np.zeros_like(x)
    for left, lean, length in [(-.13, .31, 1.35), (-.10, -.41, .91), (.08, .46, .69)]:
        up = (y+.74)/length
        offset = abs(x-left-lean*up**2)/length
        reach = .31*(1-up)*np.clip(7*up, 0, 1)
        stem = beam(offset, .013)
        vein = (up-.83*offset)*10
        width = np.clip(1-offset/np.maximum(reach, .001), 0, 1)
        leaf = beam(vein-np.round(vein), .045+.21*width)*(offset < reach)
        fringe = beam(vein-np.round(vein), .38)*np.cos(130*(up+offset))**2*(offset < reach)
        ice = np.maximum(ice, (stem+leaf+.64*fringe)*(up > 0)*(up < 1))
    return ice


def breaker(x, y):
    # The foam runs along the swell and turns back on itself in a narrowing curl.
    dx, dy = x-.13, y-.035
    turn = np.arctan2(dy, dx)+np.pi
    gap = np.hypot(dx, dy)-(.083+.053*turn)
    crest = (beam(gap, .018+.012*turn)+.62*beam(gap+.088, .019))*np.minimum(turn, 1)
    swell = y+.21+.12*np.sin(3.9*x+.7)
    lower = y+.45-.103*np.sin(4*x+.37)
    foam = np.maximum.reduce([crest, beam(swell, .049), .79*beam(lower, .038)])
    spray = np.sin(57*x+18*y)*np.cos(29*y-31*x)+np.cos(104*y+52*x)
    froth = beam(gap-.1, .065)*np.maximum(0, spray-1.07)
    return foam*(1+.19*spray)+.58*beam(swell+.081, .017)+froth


def mineral(name, look, edge, points):
    # Local card coordinates. Measure depth from the actual outline so color bands
    # follow the softened corners of the slice as well as the straight step cuts.
    axis = (np.arange(256)-127.5)*2.12/256
    x, y = np.meshgrid(axis, -axis)
    a = np.arctan2(y, x)
    tangent = np.roll(edge, -1, axis=0)-edge
    normals = np.c_[tangent[:, 1], -tangent[:, 0]]
    r = np.maximum.reduce([(u*x+v*y)/(u*p+v*q) for (u, v), (p, q) in zip(normals, edge)])
    style = look["cut"]
    if style == "dome":
        return cabochon(name, x, y, r, a)

    base, inside, pale = map(rgb, look["colors"])
    facets, glint = facet_light(x, y, points, style)
    # Smaller reflected facets under the table, with light pooling opposite the crown.
    rays = a*len(edge)/2
    fire = np.cos(rays+.55*np.sin(rays*2))*.19 + .08*np.cos(29*r+3*a)
    table = .15+.55*facets+.16*r+fire*.31+.06*np.cos(4*a+1.3)
    light = np.where(r < .45, table, facets) + .16*beam(y+.68, .24)
    color = mix(base*.25, base, light*1.39)
    white = rgb("#FFFDFA")
    if name in ("ruby", "peridot", "alexandrite"):
        if name == "alexandrite":
            change = np.clip(.5+1.86*x-.6*y, 0, 1)
            color = mix(base, inside, change) * (.32+1.08*light[..., None])
        color = mix(color, white, (light-.75)*1.78)
    elif style == "step":
        if name == "duskglass":
            color = ramp("#FFE584 #FF9442 #F14192 #8323C9 #321271", .45+.82*y)
            hall = .72+.22*beam(y+.24, .074)+.19*beam(y-.31, .042)
        else:
            # Long mirrored facets converge on the keel of the emerald.
            color = mix(rgb("#026330"), rgb("#11F976"), .52-.34*y)
            ridge = np.maximum(abs(x), abs(y)-.23)
            hall = .44+.36*ridge+.29*beam(y+.47, .15)+.16*beam(ridge-.31, .042)
            glint += .19*beam(ridge-.40, .009)
        value = np.where(r < .59, hall, .12+1.47*facets)
        color = color*value[..., None]
        glint += .35*beam(r-.59, .012)+.17*beam(r-.89, .009)
    elif name == "dustrose":
        curl = 7*a+10*np.log(r.clip(.03))
        petal = (curl/(2*np.pi)) % 1
        light = .25*facets+.50*petal+.23*r-.16*y
        color = ramp("#83142A #CC382D #FF7756 #FFB08A #FFF1D8", light)
    elif name == "watermelon_tourmaline":
        color = ramp("#A10E44 #DF145B #FF608C #FFD0AA", .48+.26*r+.19*np.cos(3*a)+.23*fire)
        color = mix(color, pale, np.clip((r-.66)*15, 0, 1))
        color = mix(color, base*(.57+facets[..., None]), np.clip((r-.78)*22, 0, 1))
        glint += .17*beam(np.sin(6*a)*r, .012)
    elif name == "frostlight":
        color = mix(rgb("#3068A8"), base, .21-.19*y+.43*facets)
        color = mix(color, inside, .22*beam(r, .58))
        color = mix(color, white, frost(x, y)*1.14)
    elif name == "tidestone":
        color = mix(rgb("#075564"), base, .27-.39*y+.51*facets+.09*np.sin(11*y+4*x))
        color = mix(color, pale, breaker(x, y))
    elif name == "ringlight":
        color = mix(rgb("#2B123C"), base, .16+.48*facets+.36*r)
        orbit = np.hypot(.97*x-.24*y, 1.86*(.24*x+.97*y))
        for i, radius in enumerate([.13, .31, .49, .67]):
            halo = beam(orbit-radius, .019)+.24*beam(orbit-radius, .062)
            color = mix(color, pale if i % 2 else inside, halo)
    elif name == "emberheart":
        color = mix(rgb("#280E1F"), base, 1.24*facets)
        up = np.clip((y+.54)/1.14, 0, 1)
        flame = np.zeros_like(x)
        for offset, width, twist in [(0, .142, .07), (.183, .049, -.09), (-.18, .041, .08)]:
            curve = offset+.17*np.sin(9*y+twist*12)*(.13+up)
            heat = beam(x-curve, .004+width*np.sin(np.pi*up**.76))
            flame += heat*np.sin(np.pi*up)**.55
        color = mix(color, inside, flame+.39*beam(r, .7))
        color = mix(color, pale, .93*flame**2)
        sparks = np.random.default_rng(975).random(x.shape)
        glint += beam(r, .58)*np.clip((sparks-.992)*99, 0, 1)
    glint += .31*beam(1-r, .017)
    return mix(color, white, glint)


def build():
    build_case()
    catalog = json.loads((DATA / "gems.json").read_text(encoding="utf-8"))
    for name in catalog["gems"]:
        Jewel(name, catalog["looks"][name]).write_stone()


if __name__ == "__main__":
    build()
