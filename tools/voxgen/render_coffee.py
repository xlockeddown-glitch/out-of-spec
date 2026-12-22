"""Orthographic GLB proofs. Use --truck for vehicle sheets only. Needs Pillow and embreex."""
from pathlib import Path
from math import cos, sin, radians
import sys

import numpy as np
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene
from PIL import Image, ImageFilter

from build_coffee import AXLES
from check_coffee import HATCH_FEET, HATCH_ROTATION, read
from cute392_river_pump_house import unit

ROOT = Path(__file__).resolve().parents[2]
SHEETS = Path(__file__).parent / "sheets"
PAPER = np.array([255, 237, 216])


def scene(folder, subject):
    geometry = [[], [], [], []]

    def add(model, scale=1, offset=(0, 0, 0), rot=np.eye(3)):
        for name, t, n, mat in read(ROOT / "assets" / folder / ("coffee_"+model+".glb")):
            paint = mat["pbrMetallicRoughness"]["baseColorFactor"]
            color = [*paint, float(name.startswith("emit_"))]
            geometry[0].append(t @ rot.T * scale + offset)
            geometry[1].append(n @ rot.T)
            geometry[2].append(np.tile(color, (len(t), 1)))
            geometry[3].append(np.full((len(t), 1), name == "glass"))

    if subject == "truck":
        add("truck")
        for x in (-9.5, 9.5):
            for z in AXLES:
                add("wheel", .5, (x, 4.2, z))
        add("vendor", .5, HATCH_FEET, HATCH_ROTATION)
    else:
        add(subject)
    points, normals, colors, glass = [np.vstack(g) for g in geometry]
    mask = glass.ravel()
    solid, clear = EmbreeScene(), EmbreeScene()
    TriangleMesh(solid, points[~mask].astype("f"))
    if mask.any():
        TriangleMesh(clear, points[mask].astype("f"))
    return solid, clear if mask.any() else None, points, normals[~mask], colors[~mask], colors[mask]


def view(data, size, yaw, tilt, focus=None, span=None, samples=28, aa=2):
    solid, clear, points, normals, colors, glass_colors = data
    w, h = (i*aa for i in size)
    a, b = radians(yaw), radians(tilt)
    eye = np.array([sin(a)*cos(b), sin(b), -cos(a)*cos(b)])
    right = np.array([-cos(a), 0, -sin(a)])
    up = np.cross(eye, right)
    if focus is None:
        uv = points.reshape(-1, 3) @ np.stack([right, up]).T
        center = (uv.min(0)+uv.max(0))/2
        focus = center[0]*right+center[1]*up
        span = max(np.ptp(uv, axis=0)/[1, h/w])*1.12
    rows, shadows, masks = [], [], []
    light = unit(.68*eye-.46*right+.82*up)
    for j in range(0, h, 128):
        y, x = np.mgrid[j:min(j+128,h), :w]
        origins = (focus + eye*100 + ((x.ravel()[:, None]+.5-w/2)*right +
                   (h/2-.5-y.ravel()[:, None])*up)*span/w).astype("f")
        ray = -eye[None].astype("f")
        hits = solid.run(origins, ray, output=1)
        hit = hits["primID"] >= 0
        idx = hits["primID"][hit]
        image = np.tile((PAPER/255)**2.2, (len(hit), 1))
        # Project a soft contact shadow from the actual shoe and tyre heights.
        floor = origins - origins[:, 1:2]*eye/eye[1]
        floor[:, 1] = -.01
        dist = solid.run(floor.astype("f"), np.array([[0, 1, 0]], dtype="f"), output=1)["tfar"]
        shadows.append(np.exp(-dist.reshape(-1, w)/(span*.09)))
        masks.append(hit.reshape(-1, w))
        if len(idx):
            u, v = hits["u"][hit], hits["v"][hit]
            n = unit(np.einsum("ij,ijk->ik", np.stack([1-u-v, u, v], 1), normals[idx]))
            p = origins[hit] - hits["tfar"][hit, None]*eye
            base = colors[idx]
            start = (p+unit(hits["Ng"][hit])*.002).astype("f")
            ambient = np.zeros(len(idx))
            for k in range(samples):
                z = (k+.5)*2/samples-1
                direction = np.array([cos(2.4*k)*np.sqrt(1-z*z), z, sin(2.4*k)*np.sqrt(1-z*z)])
                weight = (n @ direction).clip(0)
                d = solid.run(start, direction[None].astype("f"), output=1)["tfar"]
                ambient += weight*np.exp(-d/(span*.065))
            ao = 1-.45*np.minimum(1, 4*ambient/samples)
            diffuse = (n @ light).clip(0)
            half = unit(light+eye)
            shine = (n @ half).clip(0)**34
            lit = np.array([.61, .57, .62]) + diffuse[:, None]*[.61, .57, .48]
            rgb = (lit*base[:, :3] + .082*shine[:, None])*ao[:, None]
            rgb[base[:, 4] > 0] = (1.65, .68, .19)
            image[hit] = rgb
        if clear is not None:
            lid = clear.run(origins, ray, output=1)
            front = (lid["primID"] >= 0) & (lid["tfar"] < hits["tfar"])
            n = unit(lid["Ng"][front])
            gloss = (n @ unit(light+eye)).clip(0)**44
            tint = glass_colors[lid["primID"][front]]
            alpha = tint[:, 3:4]
            image[front] = image[front]*(1-alpha) + tint[:, :3]*alpha*.86 + gloss[:, None]*.46
        rows.append(image.reshape(-1, w, 3))
    shadow = Image.fromarray(np.uint8(np.vstack(shadows)*255))
    shade = np.array(shadow.filter(ImageFilter.GaussianBlur(w*.024)))/255
    pixels = np.vstack(rows)
    pixels *= 1 - .38*(shade*~np.vstack(masks))[:, :, None]
    rgb = np.uint8(np.clip(pixels, 0, 1)**(1/2.2)*255+.5)
    return Image.fromarray(rgb).resize(size, Image.Resampling.LANCZOS)


def plaza_sheet():
    lineup = Image.new("RGB", (2200, 1440))
    for i, folder in enumerate(("voxels_cute", "voxels")):
        vendor, cup, stop = [scene(folder, key) for key in ("vendor", "cup", "stop")]
        for model, x, w, yaw, tilt in ((vendor, 0, 440, 8, 13), (vendor, 440, 420, -29, 36),
                                      (vendor, 860, 380, 149, 21), (cup, 1240, 335, 26, 27),
                                      (stop, 1575, 315, -20, 18), (stop, 1890, 310, 150, 32)):
            lineup.paste(view(model, (w, 720), yaw, tilt), (x, 720*i))
    lineup.save(SHEETS / "coffee_plaza.png")


def truck_sheets():
    assembled = Image.new("RGB", (1920, 1680))
    hatch = Image.new("RGB", (1920, 1600))
    # Width limits the fit even for the rear view. At 1:4 the vehicle spans
    # 146 / 1.12 = 130 pixels in each column, with the same lighting as above.
    w, h = 146*4, 228*4
    station = Image.new("RGB", (3*w, 2*h))
    for i, folder in enumerate(("voxels_cute", "voxels")):
        truck = scene(folder, "truck")
        for j, yaw in enumerate((65, -74, 157)):
            station.paste(view(truck, (w, h), yaw, 35), (j*w, i*h))
        hatch.paste(view(truck, (900, 800), 67, 35), (0, 800*i))
        # Two diagonals at the game's pitch. Use the same assembled geometry
        # for the tight crops, including both the awning and the held drink.
        for j, yaw in enumerate((45, 135)):
            assembled.paste(view(truck, (960, 840), yaw, 35), (960*j, 840*i))
            detail = view(truck, (1020, 400), yaw, 35, (9, 20, 4.5), 28)
            hatch.paste(detail, (900, 800*i+400*j))
    station.save(SHEETS / "coffee_station.png")
    station.resize((3*w//4, 2*h//4), Image.Resampling.LANCZOS).save(SHEETS / "coffee_station_130.png")
    assembled.save(SHEETS / "coffee_assembled.png")
    hatch.save(SHEETS / "coffee_hatch.png")


if __name__ == "__main__":
    if "--truck" not in sys.argv:
        plaza_sheet()
    truck_sheets()
