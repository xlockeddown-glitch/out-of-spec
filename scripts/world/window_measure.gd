class_name WindowMeasure
extends RefCounted
## Pure helpers and viewport sampling for windowed draw-call and frame-time
## measurement (tools/measure_windowed.gd).

## Named surface points to inspect: the farm middle plus each biome's centre
## from data/biomes.json.
const SPOTS: Array[Dictionary] = [
	{"id": &"farm", "name": "Farm", "at": Vector2(0, 0)},
	{"id": &"lab_quarter", "name": "Lab Quarter", "at": Vector2(-46, -46)},
	{"id": &"badlands", "name": "Badlands", "at": Vector2(75, 18)},
	{"id": &"basalt_ridge", "name": "Basalt Ridge", "at": Vector2(40, -30)},
	{"id": &"frost_flats", "name": "Frost Flats", "at": Vector2(0, -95)},
	{"id": &"landing_field", "name": "Landing Field", "at": Vector2(0, 100)},
]


## Settling before a measurement window (after moving the rover or toggling
## scatter): at least this many physics frames AND at least this much time.
const SETTLE_PHYSICS_FRAMES: int = 4
const SETTLE_MSEC: int = 250
## The camera may drift at most this far (metres, XZ) from its first offset to
## the rover before the tool aborts.
const CAMERA_OFFSET_TOLERANCE_M: float = 1.0
const DEFAULT_WARMUP: int = 120
const DEFAULT_FRAMES: int = 240


## Parses the tool's `key=value` user args into {has_seed, seed, warmup, frames}.
## warmup is clamped to >= 0, frames to >= 1; unknown or junk args are ignored
## (a junk number parses as 0 and then clamps).
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out: Dictionary = {
		"has_seed": false,
		"seed": 0,
		"warmup": DEFAULT_WARMUP,
		"frames": DEFAULT_FRAMES,
	}
	for arg: String in args:
		if arg.begins_with("seed="):
			out["has_seed"] = true
			out["seed"] = int(arg.trim_prefix("seed="))
		elif arg.begins_with("warmup="):
			out["warmup"] = maxi(int(arg.trim_prefix("warmup=")), 0)
		elif arg.begins_with("frames="):
			out["frames"] = maxi(int(arg.trim_prefix("frames=")), 1)
	return out


## Samples global rendering counters (which include any SubViewport) and the
## world SubViewport's own draw-call count. NOTE: 'world_draw_calls' counts only
## the visible pass (RENDER_INFO_TYPE_VISIBLE, no shadow pass), while
## 'draw_calls' (the 'tot' column) is the global total and includes shadows.
static func sample(viewport: Viewport) -> Dictionary:
	var world_draws: int = 0
	if viewport != null:
		world_draws = viewport.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE,
			Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME
		)
	return {
		"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"world_draw_calls": world_draws,
	}


## Summarizes frame durations (in microseconds) as median, p95, mean, and max
## in milliseconds. Returns all zeros when empty.
static func summary(frame_us: PackedInt64Array) -> Dictionary:
	var n: int = frame_us.size()
	if n == 0:
		return {"median_ms": 0.0, "p95_ms": 0.0, "mean_ms": 0.0, "max_ms": 0.0}
	var sorted: PackedInt64Array = frame_us.duplicate()
	sorted.sort()
	var total_us: float = 0.0
	for us: int in sorted:
		total_us += float(us)
	var mid: int = n >> 1
	var median_us: float = float(sorted[mid]) if (n & 1) == 1 else float(sorted[mid - 1] + sorted[mid]) * 0.5
	@warning_ignore("integer_division")
	var p95_idx: int = clampi((95 * n + 99) / 100 - 1, 0, n - 1)
	return {
		"median_ms": median_us / 1000.0,
		"p95_ms": float(sorted[p95_idx]) / 1000.0,
		"mean_ms": (total_us / float(n)) / 1000.0,
		"max_ms": float(sorted[n - 1]) / 1000.0,
	}


## Summarizes integer per-frame counters (e.g. draw calls) with median, min,
## and max. Returns all zeros when empty.
static func count_stats(values: PackedInt32Array) -> Dictionary:
	var n: int = values.size()
	if n == 0:
		return {"median": 0.0, "min": 0, "max": 0}
	var sorted: PackedInt32Array = values.duplicate()
	sorted.sort()
	var mid: int = n >> 1
	var median_val: float = float(sorted[mid]) if (n & 1) == 1 else float(sorted[mid - 1] + sorted[mid]) * 0.5
	return {
		"median": median_val,
		"min": sorted[0],
		"max": sorted[n - 1],
	}


## Formats one fixed-width measurement line for a spot and run label ("ON",
## "OFF" or "ON2"). Draw counters are medians and may end in .5. 'tot' includes
## the shadow pass; 'world' counts only the visible pass (no shadows).
static func format_row(spot: String, label: String, stats: Dictionary) -> String:
	return "SPOT %-14s [%-3s]  ms: med %6.2f p95 %6.2f mean %6.2f max %6.2f  |  draw: tot(+shadow) %7.1f world(visible) %7.1f obj %7.1f prim %9.1f" % [
		spot,
		label,
		float(stats.get("median_ms", 0.0)),
		float(stats.get("p95_ms", 0.0)),
		float(stats.get("mean_ms", 0.0)),
		float(stats.get("max_ms", 0.0)),
		float(stats.get("draw_calls", 0.0)),
		float(stats.get("world_draw_calls", 0.0)),
		float(stats.get("objects", 0.0)),
		float(stats.get("primitives", 0.0)),
	]


## Shows or hides every SurfaceScatter Node3D under `world` (matched by class or
## the name "SurfaceScatter"), recursively. Returns how many it changed. Hidden
## Node3Ds are not drawn, so `on = false` means scatter is not drawn; it does
## not remove BigScatter's colliders.
static func set_scatter_visible(world: Node, on: bool) -> int:
	if world == null:
		return 0
	var changed: int = 0
	for child: Node in world.get_children():
		if child is Node3D and (child is SurfaceScatter or child.name == &"SurfaceScatter"):
			(child as Node3D).visible = on
			changed += 1
		changed += set_scatter_visible(child, on)
	return changed
