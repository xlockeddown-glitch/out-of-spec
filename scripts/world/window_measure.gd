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


## Samples global rendering counters (which include any SubViewport) and the
## world SubViewport's own visible draw-call count.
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
	var p95_idx: int = clampi(ceili(0.95 * float(n)) - 1, 0, n - 1)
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


## Formats one fixed-width measurement line for a spot and scatter state.
static func format_row(spot: String, scatter_on: bool, stats: Dictionary) -> String:
	var state: String = "ON " if scatter_on else "OFF"
	return "SPOT %-14s [%s]  ms: med %6.2f p95 %6.2f mean %6.2f max %6.2f  |  draw: tot %4d world %4d obj %5d prim %7d" % [
		spot,
		state,
		float(stats.get("median_ms", 0.0)),
		float(stats.get("p95_ms", 0.0)),
		float(stats.get("mean_ms", 0.0)),
		float(stats.get("max_ms", 0.0)),
		int(stats.get("draw_calls", 0)),
		int(stats.get("world_draw_calls", 0)),
		int(stats.get("objects", 0)),
		int(stats.get("primitives", 0)),
	]


## Shows or hides the SurfaceScatter Node3D under `world` (matched by class or
## the name "SurfaceScatter"). Hidden Node3Ds are not drawn, so `on = false`
## means scatter is not drawn; it does not remove BigScatter's colliders.
static func set_scatter_visible(world: Node, on: bool) -> void:
	var scatter: Node3D = _find_scatter(world)
	if scatter != null:
		scatter.visible = on


static func _find_scatter(node: Node) -> Node3D:
	if node == null:
		return null
	for child: Node in node.get_children():
		if child is Node3D and (child is SurfaceScatter or child.name == &"SurfaceScatter"):
			return child as Node3D
	for child: Node in node.get_children():
		var found: Node3D = _find_scatter(child)
		if found != null:
			return found
	return null
