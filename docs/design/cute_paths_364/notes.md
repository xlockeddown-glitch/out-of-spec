# Cute paths, slice 364

- Cute play draws a single outline on the terrain. RoadSurface expands the rounded strokes and plaza discs by 1.25 m, unions them and measures back from the exposed contour. Soil gaps narrower than 2.5 m close up. The original look keeps its five mesh bands.
- Plaza discs use 62.5% of the layout radius with a 3 m minimum. The shader adds clay and cream rings, a shaded rim, broad sand tones, grain and small rounded flecks. Fine detail fades over 0.024–0.065 m per pixel.
- Drawing copies follow named destinations. Small targets get round ends, open sites get a 2 m landing. Gameplay lines and plaza radii stay intact, so lamps and scatter can sit outside the new outline or on an extended approach.
- Three 960 × 960 single-channel maps use about 2.64 MiB on the GPU. Digging refreshes the cutout map as the terrain rebuilds. Slab and building masks round outward to 0.25 m. The bay, board, field pad and airlock approaches depend on the current scene dimensions.
- Godot 4.7.2 headless on Linux, median of five warm RoadSurface builds after Ground was ready, excluding GPU work, measured 134 ms before and 97 ms after. No per-frame CPU pass.
- Captures use seed 357, clear noon, 1600 × 900 and cute_look=1. A temporary copy of the capture tool kept both 90-frame waits and rendered only the last three frames of each wait on llvmpipe.
