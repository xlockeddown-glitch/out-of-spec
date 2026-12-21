# Cute paths, slice 364

## Drawing and gameplay

Cute play bakes a single outline onto the ground. RoadSurface expands rounded strokes and plaza discs by 0.70 m, unions them and measures back from the exposed contour. The smaller sweep keeps forks rounded while allowing soil gaps wider than 1.4 m to remain open. Selected short spurs have a 1.25 m half-width. The Badlands and field calibration spurs branch a little farther along the adjoining road to separate crowded joins.

Only the drawing copies move. Gameplay roads and plaza radii still govern travel, digging restrictions, lamps and scatter. The original look retains its five ribbon bands. Each ground latches its mode at creation.

The airlock cut follows the 5 m cylindrical dome. Pad approaches aim at a face centre. The terminal apron ends against its north screen. The two staggered joins, bay, board, field pad and airlock depend on the current layout and scene dimensions.

## Surface

- Plaza radii are 62.5% of the layout value with a 3 m minimum. A normalized radial mask fades staggered warm paving into the paths. A cream diamond sits in a clay centre stone.
- Two scales of world-space noise displace the shoulder by up to 12 cm. The lip uses the fixed noon sun direction for consistent shading through the day. The highlight stays inside the paving.
- Sparse broad sand patches remain at gameplay zoom. Grain and rounded flecks fade over 0.024–0.065 m per pixel.
- Three 960 × 960 single-channel textures use about 2.64 MiB on the GPU. Terrain changes refresh just the cutout texture for roads. There is no per-frame CPU pass.

## Verification

Godot 4.7.2 headless on Linux measured a median 76 ms across five warm RoadSurface builds after Ground was ready, excluding GPU work. Round one measured 101 ms in the paired run.

The six images in `after/` use seed 357, clear noon, 1600 × 900 and `cute_look=1`. A temporary copy of `tools/cute_paths_capture.gd` kept both 90-frame waits and rendered the last three frames of each wait on llvmpipe. The earlier comparison sheet shows round one.
