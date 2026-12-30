"""A wool wrap for the rounded operator. Run python tools/voxgen/cute576_operator_poncho.py."""
from math import pi

import numpy as np

import cute414_operator as op
from cute414_operator import A, MeshModel, Y, Z, rings, sweep, unit
from cute414_operator_wear import ROOT, SLATE, WHITE, compact, oval_ring
from glb_joints import _read, _write, rejoint

WOOL, BINDING, THREAD = WHITE, "#B3B3B3", op.CREAM


def sheet(m, part, color, p, n):
    rows, cols = p.shape[:2]
    i = np.arange((rows-1)*cols)
    i = i[i % cols != cols-1]
    f = np.vstack((np.c_[i, i+1, i+cols], np.c_[i+1, i+cols, i+cols+1]))
    m.add(part, color, (p.reshape(-1, 3), unit(n.reshape(-1, 3)), f))


def finish(m, part, g, flip=1):
    """Turn the bottom edge under and pick out the binding in little running stitches."""
    hem = g[-1]
    up = unit(g[-2]-hem) * np.minimum(1, np.linalg.norm(g[-2]-hem, axis=1, keepdims=True)/.22)
    g = np.concatenate([g[:-1], [hem+up*h for h in (.18, .13, .048, .014, 0)]])
    n = flip*unit(np.cross(np.gradient(g, axis=1), np.gradient(g, axis=0)))
    g[-1] -= .027*n[-1]
    sheet(m, part, WOOL, g[:-4], n[:-4])
    sheet(m, part, BINDING, g[-5:-3], n[-5:-3])
    sheet(m, part, WOOL, g[-4:], n[-4:])
    # A coarser lining closes the silhouette when a hand goes up.
    inner = g - n*.067
    lining_rows = [0, *range(1, len(g)-1, 2), len(g)-1]
    sheet(m, part, BINDING, inner[lining_rows], -n[lining_rows])
    for edge, lining, normal in [(g[-1], inner[-1], -up),
                                 (g[:, 0], inner[:, 0], g[:, 0]-g[:, 1]),
                                 (g[:, -1], inner[:, -1], g[:, -1]-g[:, -2])]:
        sheet(m, part, BINDING, A([edge, lining]), A([normal, normal]))
    row = g[-4]+up*.024+n[-4]*.009
    for a, b, v in zip(row, row[1:], n[-4]):
        m.add(part, THREAD, sweep([.82*a+.18*b, .18*a+.82*b], .016, .013, 4, v))


def fall(m, back=False, lap=False):
    # Shape the front over the belt, and tuck the back behind the pack straps.
    u = np.linspace(-1, 1, 29)
    rows = [(4.74, 1.09, .84), (4.55, 1.48, 1.09), (4.29, 1.73, 1.23),
            (3.99, 1.79, 1.29)]
    if lap:
        rows += [(3.88, 1.77, 1.25), (3.78, 1.76, 1.17), (3.72, 1.74, 1.13),
                 (3.66, 1.73, 1.16), (3.63, 1.71, 1.21), (3.55, 1.69, 1.43)]
    else:
        rows += [(3.65, 1.77, 1.34), (3.28, 1.72, 1.38), (2.95, 1.69, 1.44),
                 (2.68, 1.71, 1.49), (2.36, 1.73, 1.54), (2.01, 1.76, 1.57)]
    g = []
    for j, (y, w, d) in enumerate(rows):
        t = j/(len(rows)-1)
        # Folds fan from the collar and pull towards different corners of the hem.
        fold = (.087*np.sin(13*u+2*t)+.062*np.cos(19*u-3*t)+.052*np.sin(8*u-.4))*t
        point = (.56*abs(u)**1.45+.061*np.sin(9*u+.8)+.052*u)*t**3
        x = w*u+.05*t*np.sin(5*u+t)
        depth = d*(1-.17*u**2-.37*u**8)+fold
        height = y+point-.13*(1-t)*u**4
        if back:
            depth = depth*.81
            height -= .17*t*t
        if lap and j >= 4:
            # Gather the two sides into the gap between the knees and the boot tops.
            f = (j-3)/6
            knee = np.sin(pi*u)**2
            height = y+fold*f*.35-.36*f*u**6+(.04+.25*knee)*f
            depth = d*(1-.15*u**2-.31*u**8)+fold*(1-f)*.65-.028*knee*f
        g.append(np.c_[x, height, depth if back else -depth])
    part = "poncho_back" if back else "poncho_lap" if lap else "poncho_front"
    finish(m, part, A(g), -1 if back else 1)


def shoulder(m, side, sign):
    # A shallow cap covers the arm patch. Let the outside corner drop past the elbow.
    a = np.linspace(0, 2*pi, 23)
    x, z = np.cos(a), np.sin(a)
    g = []
    for y, center, rx, rz, t in [(4.86, 1.37, .22, .28, 0), (4.81, 1.42, .48, .54, .1),
                                 (4.68, 1.46, .65, .74, .24), (4.42, 1.49, .76, .89, .42),
                                 (4.12, 1.52, .81, .94, .61), (3.76, 1.58, .85, .96, .8),
                                 (3.34, 1.63, .91, 1.00, 1)]:
        fold = t*(.076*np.sin(6*a+sign*t)+.053*np.cos(4*a-t))
        drop = t*t*(.16*x+.083*np.cos(3*a+sign)+.10*z)
        g.append(np.c_[sign*(center+x*(rx+fold)), y-drop, z*(rz+fold)])
    part = "poncho_"+side
    g = A(g)
    finish(m, part, g, sign)
    m.add(part, WOOL, rings(A([g[0], g[0]*[0, 1, 0]+[sign*1.37, .018, 0]]),
                            np.tile(Y, (2, len(a), 1))))


def collar(m):
    # A doubled standing roll, dipping under the chin.
    a = np.arange(32)*pi/16
    dip = .25*np.maximum(-np.cos(a), 0)**4+.044*np.sin(3*a)
    rows = A([oval_ring(w, y-dip, d, -.03, .89) for w, y, d in
              [(1.59, 4.46, 1.33), (1.62, 4.58, 1.39), (1.54, 4.73, 1.33),
               (1.46, 4.91, 1.26), (1.40, 4.96, 1.20), (1.27, 4.94, 1.08),
               (1.02, 4.65, .87), (.89, 4.42, .73)]])
    normals = np.cross(np.roll(rows, -1, 1)-np.roll(rows, 1, 1), np.gradient(rows, axis=0))
    m.add("poncho_back", WOOL, rings(rows, normals))
    seam = rows[1]+unit(normals[1])*.009
    m.add("poncho_back", BINDING, sweep(np.vstack([seam, seam[0]]), .032, sides=5, normal=Y, caps=False))
    # A dark enamel disk in a fine bright bezel.
    angle = np.arange(24)*pi/12
    radial = np.c_[np.cos(angle), np.sin(angle), 0*angle]
    center = A([-.52, 3.99, -1.31])
    rot = op.yaw(.12)
    m.add("poncho_back", SLATE, op.superquadric(center, (.261, .261, .085), .50, 1, rot, 6, 24))
    rim = center+(.223*radial-.077*Z)@rot.T
    m.add("poncho_back", op.WHITE, sweep(np.vstack([rim, rim[0]]), .024, sides=6, caps=False))


def walking_folds(path):
    """Two blend shapes per fall. Each advancing knee lifts only its own side."""
    doc, blob = _read(path)

    def vectors(index):
        acc = doc["accessors"][index]
        start = doc["bufferViews"][acc["bufferView"]]["byteOffset"]
        return np.frombuffer(bytes(blob), "<f4", acc["count"]*3, start).reshape(-1, 3)

    def delta(values):
        data = values.astype("<f4").tobytes()
        view = len(doc["bufferViews"])
        doc["bufferViews"].append(dict(buffer=0, byteOffset=len(blob), byteLength=len(data), target=34962))
        blob.extend(data)
        doc["accessors"].append(dict(bufferView=view, componentType=5126, type="VEC3", count=len(values),
                                     min=values.min(0).tolist(), max=values.max(0).tolist()))
        return len(doc["accessors"])-1

    for node in doc["nodes"]:
        if node["name"] not in ("poncho_front", "poncho_back"):
            continue
        front = node["name"] == "poncho_front"
        mesh = doc["meshes"][node["mesh"]]
        mesh["extras"] = {"targetNames": ["Left", "Right"]}
        mesh["weights"] = [0, 0]
        for prim in mesh["primitives"]:
            p = vectors(prim["attributes"]["POSITION"])+node["translation"]
            n = vectors(prim["attributes"]["NORMAL"])
            prim["targets"] = []
            for _, sign in op.SIDES:
                # Ease from the still shoulder to a turned hem, fading across the other thigh.
                t = np.clip((.795-p[:, 1])/.40, 0, 1)
                side = .5+.5*np.tanh(sign*p[:, 0]*9)
                bend = (.78 if front else -.54)*side*t
                c, s = np.cos(bend), np.sin(bend)
                offset = np.c_[0*t, 1-c, -s]*(.795-p[:, 1:2])
                x, y, z = n.T
                normal = np.c_[x, c*y-s*z, s*y+c*z]
                prim["targets"].append(dict(POSITION=delta(offset), NORMAL=delta(normal-n)))
    doc["buffers"][0]["byteLength"] = len(blob)
    _write(path, doc, blob)


def main():
    model = MeshModel("operator_poncho")
    pivots = dict.fromkeys(("poncho_front", "poncho_back", "poncho_lap"), op.BODY)
    for side, sign in op.SIDES:
        shoulder(model, side, sign)
        pivots["poncho_"+side] = op.PIVOTS[f"arm_{side}_suit"]
    fall(model)
    fall(model, back=True)
    fall(model, lap=True)
    collar(model)
    compact(model)
    total = sum(len(f) for colors in model.parts.values() for chunks in colors.values()
                for _, _, f in chunks)
    print(total, "triangles", "bounds in meters", A(model.bounds())*.2)
    assert total <= 9000
    path = ROOT/"assets/voxels_cute/operator_poncho.glb"
    model.write_glb(path)
    rejoint(path, pivots)
    walking_folds(path)


if __name__ == "__main__":
    main()
