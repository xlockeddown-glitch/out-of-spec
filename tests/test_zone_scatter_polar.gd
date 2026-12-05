extends RefCounted

const ZONE: String = PolarDepth.ZONE
const WEIGHTS: Dictionary = {
	"ice_column": 2.0, "ice_block": 2.0, "frozen_probe": 1.0,
	"polar_ice_spire": 2.0, "polar_frost_drift": 1.0,
}
const MODEL_KINDS: Array[StringName] = [&"polar_ice_spire", &"polar_frost_drift"]


func test_density() -> String:
	if ZONE not in ZoneScatter.ZONES:
		return "Polar Caps is missing from ZoneScatter.ZONES"
	var density: Dictionary = ZoneData.density(StringName(ZONE))
	if DensityData.grade(density) != 2 or DensityData.deeper(density) != -1:
		return "Polar Caps density should read grade 2 and deeper -1"
	var weights: Dictionary = {}
	for entry: Dictionary in DensityData.clutter(density):
		weights[entry["kind"]] = entry["weight"]
	return "" if weights == WEIGHTS else "Unexpected Polar Caps clutter weights: %s" % [weights]


func test_hub_scatter_and_depth_one() -> String:
	var grid: PackedStringArray = PolarDepth.hub_grid()
	var cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(ZONE, 0, {}, 0, 0)
	var hatch: Vector2i = ZoneDepth.DESCENT_CELL
	var fixtures: Array[Vector2i] = [
		hatch, hatch + Vector2i.DOWN, PolarDepth.SIGN_CELL, PolarDepth.CENTRE_CELL,
		Vector2i(11, 18), ZoneDepth.UP_CELL, ZoneScatter.BEACON_CELL,
	]
	if Camp.CELLS.has(ZONE):
		fixtures.append(Camp.CELLS.get(ZONE))
	for cell: Vector2i in ZoneScatter.with_margin(fixtures):
		if not keep.has(cell):
			return "Polar Caps fixture margin missing cell %s" % cell
	var decor: Array[Vector2i] = [hatch + Vector2i.RIGHT]
	for entry: Array in PolarHub.SPIRES + PolarHub.LAYERS:
		decor.append(entry[0])
	for cell: Vector2i in decor:
		if not keep.has(cell):
			return "Polar Caps decor missing keep-clear cell %s" % cell
	var kinds: Dictionary = {}
	for world_seed: int in range(40):
		var props: Array[Dictionary] = ZoneScatter.zone_props(ZONE, 0, world_seed, 0)
		if props.is_empty() or props.size() > ZoneScatter.BUDGET:
			return "Polar Caps hub seed %d has %d props" % [world_seed, props.size()]
		if props != ZoneScatter.zone_props(ZONE, 0, world_seed, 9):
			return "Polar Caps hub scatter changed when rebuilt for seed %d" % world_seed
		for prop: Dictionary in props:
			var cell: Vector2i = prop["cell"]
			if cell not in cells or keep.has(cell):
				return "Polar Caps seed %d scattered on excluded cell %s" % [world_seed, cell]
			var offset: Vector2i = prop["offset"]
			var half_ticks: int = ZoneScatter.half_ticks(prop["kind"], prop["scale_parts"])
			if maxi(absi(offset.x), absi(offset.y)) + half_ticks > (ZoneScatter.CELL_TICKS >> 1):
				return "Polar Caps prop leaves its cell %s" % cell
			kinds[prop["kind"]] = true
		for day: int in [0, 1, 9]:
			if not ZoneScatter.zone_props(ZONE, 1, world_seed, day).is_empty():
				return "Polar Caps depth 1 has scatter for seed %d day %d" % [world_seed, day]
			if not ZoneScatter.props(ZONE, 1, cells, {}, world_seed).is_empty():
				return "The generic roll scattered in Polar Caps depth 1"
	for kind: StringName in MODEL_KINDS:
		if not kinds.has(kind):
			return "Polar Caps never scattered %s" % kind
	return ""


func test_depth_decor_kept_clear() -> String:
	var layout: Dictionary = PolarDepth.layout(7, 1, 2)
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(ZONE, 1, layout, 7, 2)
	if not keep.has(Vector2i(9, 17)):
		return "Polar Caps depth drift has no keep-clear cell"
	for room: Rect2i in layout["rooms"]:
		if not keep.has(room.position):
			return "Polar Caps depth spire has no keep-clear cell at %s" % room.position
	var landing: Rect2i = PolarDepth.LANDING
	for y: int in range(landing.position.y, landing.end.y):
		for x: int in range(landing.position.x, landing.end.x):
			if not keep.has(Vector2i(x, y)):
				return "Polar Caps depth landing has a gap at %s" % Vector2i(x, y)
	return ""


func test_model_drawings() -> String:
	var props: Array[Dictionary] = ZoneScatter.zone_props(ZONE, 0, 7, 0)
	var root: Node3D = ZoneScatter.build_scatter(null, props)
	var problem: String = _drawing_problem(root, props.size())
	root.free()
	return problem


func _drawing_problem(root: Node3D, expected_count: int) -> String:
	for forbidden: String in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		if not root.find_children("*", forbidden, true, false).is_empty():
			return "Polar Caps scatter contains %s" % forbidden
	var drawn: int = 0
	for child: Node in root.get_children():
		var drawing := child as MultiMeshInstance3D
		if drawing == null or drawing.multimesh.mesh == null:
			return "Polar Caps scatter has a child without a mesh"
		drawn += drawing.multimesh.instance_count
	for kind: StringName in MODEL_KINDS:
		var drawing := root.get_node_or_null(NodePath(str(kind))) as MultiMeshInstance3D
		if drawing == null or not drawing.multimesh.mesh is ArrayMesh:
			return "Polar Caps scatter did not draw the imported mesh for %s" % kind
	if drawn != expected_count:
		return "Polar Caps scatter drew %d of %d props" % [drawn, expected_count]
	return ""


func test_signature_pin() -> String:
	var signature: int = ZoneScatter.signature(ZoneScatter.zone_props(ZONE, 0, 7, 0))
	return "" if signature == 2125272304 else "Polar Caps hub seed 7 signature was %d" % signature
