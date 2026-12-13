"""Draw the surface layout map from tools/layout_dump.gd's JSON.

python tools/layout_map.py <dump.json> <out.png> [title]

Ground is shaded by height, biomes are tinted rings, roads are white lines,
pads and named sites are dots with labels. If the dump has a "_layout" entry
(scripts/world/station_layout.gd), districts, plazas and junction nodes are
drawn too.
"""
import json
import sys

from PIL import Image, ImageDraw, ImageFont

PX = 5  # pixels per metre
MARGIN = 40


def main() -> None:
    src, out = sys.argv[1], sys.argv[2]
    title = sys.argv[3] if len(sys.argv) > 3 else "Out of Spec surface layout"
    d = json.load(open(src, encoding="utf-8"))
    half, step = d["half"], d["step"]
    size = half * 2 * PX + MARGIN * 2
    img = Image.new("RGB", (size, size + 50), (24, 20, 18))
    dr = ImageDraw.Draw(img, "RGBA")
    try:
        font = ImageFont.truetype("arial.ttf", 13)
        big = ImageFont.truetype("arialbd.ttf", 18)
    except OSError:
        font = big = ImageFont.load_default()

    def px(x: float, z: float) -> tuple[float, float]:
        return (MARGIN + (x + half) * PX, MARGIN + 50 + (z + half) * PX)

    hs = [h for row in d["heights"] for h in row]
    lo, hi = min(hs), max(hs)
    for zi, row in enumerate(d["heights"]):
        for xi, h in enumerate(row):
            t = (h - lo) / max(hi - lo, 0.01)
            c = (int(120 + 100 * t), int(62 + 60 * t), int(40 + 40 * t))
            x0, y0 = px(-half + xi * step - step / 2, -half + zi * step - step / 2)
            dr.rectangle([x0, y0, x0 + step * PX, y0 + step * PX], fill=c)
    # Grid every 20 m.
    for m in range(-half, half + 1, 20):
        dr.line([px(m, -half), px(m, half)], fill=(0, 0, 0, 40))
        dr.line([px(-half, m), px(half, m)], fill=(0, 0, 0, 40))
        dr.text(px(m - 3, -half - 5), str(m), fill=(200, 200, 200), font=font)
    for b in d["biomes"]:
        cx, cz = b["centre"]
        r = b["reach"]
        tint = b["tint"]
        rgb = tuple(int(tint[i:i + 2], 16) for i in (1, 3, 5))
        dr.ellipse([px(cx - r, cz - r), px(cx + r, cz + r)], outline=rgb + (230,), width=3)
        dr.text(px(cx - 8, cz - 3), b["name"], fill=rgb, font=big)
    for line in d["roads"]:
        pts = [px(p[0], p[1]) for p in line if p]
        if len(pts) > 1:
            dr.line(pts, fill=(240, 240, 240, 200), width=4)
    for s in d["spots"]:
        x, z, hx, hz = s
        dr.rectangle([px(x - hx, z - hz), px(x + hx, z + hz)], outline=(30, 30, 30, 200), width=1)
    layout = d["sites"].pop("_layout", None)
    for name, p in d["sites"].items():
        x, y = px(p[0], p[1])
        dr.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(80, 200, 255), outline=(0, 0, 0))
        dr.text((x + 7, y - 7), name.replace("_PAD", "").replace("_", " ").title(), fill=(255, 255, 255), font=font)
    if layout:
        for dist in layout.get("districts", []):
            cx, cz = dist["centre"]
            r = dist["radius_m"]
            dr.ellipse([px(cx - r, cz - r), px(cx + r, cz + r)], outline=(255, 220, 90, 255), width=2)
            dr.text(px(cx - r * 0.6, cz + r - 6), dist["name"].upper(), fill=(255, 230, 120), font=big)
        for pl in layout.get("plazas", []):
            cx, cz = pl["at"]
            r = pl["radius_m"]
            dr.ellipse([px(cx - r, cz - r), px(cx + r, cz + r)], fill=(200, 200, 190, 120), outline=(255, 255, 255))
        for node in layout.get("junctions", []):
            x, y = px(*node["at"])
            dr.rectangle([x - 5, y - 5, x + 5, y + 5], fill=(255, 90, 60), outline=(0, 0, 0))
            dr.text((x + 7, y + 2), node["id"], fill=(255, 170, 150), font=font)
        for link in layout.get("links", []):
            nodes = {n["id"]: n["at"] for n in layout.get("junctions", [])}
            nodes.update({s["id"]: s["at"] for s in layout.get("sites", [])})
            if link[0] in nodes and link[1] in nodes:
                dr.line([px(*nodes[link[0]]), px(*nodes[link[1]])], fill=(255, 90, 60, 110), width=2)
        for s in layout.get("sites", []):
            x, y = px(*s["at"])
            dr.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(255, 255, 255), outline=(0, 0, 0))
    hx, hy = px(-half, -half)
    dr.text((MARGIN, 8), title + "   (north is up, -z; 1 grid square = 20 m)", fill=(255, 255, 255), font=big)
    img.save(out)
    print("MAP", out)


if __name__ == "__main__":
    main()
