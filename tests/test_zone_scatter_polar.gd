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
	for world_seed: int in range(40):
		var grid: PackedStringArray = PolarDepth.hub_grid_for(world_seed)
		var cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
		var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(ZONE, 0, {}, world_seed, 0)
		var spec: Dictionary = PolarDepth.plan_for(world_seed)
		var hatch: Vector2i = spec["hatch"]
		var hatch_at: Vector3 = TunnelRock.at_in(grid, hatch)
		var drift: Vector2i = AquiferDepth.cell_in(grid, hatch_at + PolarHub.DRIFT_OFFSET)
		var fixtures: Array[Vector2i] = [
			hatch, hatch + Vector2i.DOWN, spec["sign"], spec["centre"],
			ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneScatter.BEACON_CELL, drift,
		]
		if Camp.CELLS.has(ZONE):
			fixtures.append(Camp.CELLS.get(ZONE))
		for cell: Vector2i in ZoneScatter.with_margin(fixtures):
			if not keep.has(cell):
				return "Polar Caps seed %d fixture margin missing cell %s" % [world_seed, cell]
		for entry: Array in spec["spires"] + spec["layers"]:
			if not keep.has(entry[0]):
				return "Polar Caps seed %d decor missing keep-clear cell %s" % [world_seed, entry[0]]
		var props: Array[Dictionary] = ZoneScatter.zone_props(ZONE, 0, world_seed, 0)
		if props.is_empty() or props.size() > ZoneScatter.BUDGET:
			return "Polar Caps hub seed %d has %d props" % [world_seed, props.size()]
		if props != ZoneScatter.zone_props(ZONE, 0, world_seed, 9):
			return "Polar Caps hub scatter differs between day 0 and day 9 for seed %d" % world_seed
		for prop: Dictionary in props:
			var cell: Vector2i = prop["cell"]
			if cell not in cells or keep.has(cell):
				return "Polar Caps seed %d scattered on excluded cell %s" % [world_seed, cell]
			var offset: Vector2i = prop["offset"]
			var half_ticks: int = ZoneScatter.half_ticks(prop["kind"], prop["scale_parts"])
			if maxi(absi(offset.x), absi(offset.y)) + half_ticks > (ZoneScatter.CELL_TICKS >> 1):
				return "Polar Caps prop leaves its cell %s" % cell
		for day: int in [0, 1, 9]:
			if not ZoneScatter.zone_props(ZONE, 1, world_seed, day).is_empty():
				return "Polar Caps depth 1 has scatter for seed %d day %d" % [world_seed, day]
			if not ZoneScatter.props(ZONE, 1, cells, {}, world_seed).is_empty():
				return "The generic roll scattered in Polar Caps depth 1"
	return ""


func test_deep_scatter_keeps_hatches_finds_and_way_up_clear() -> String:
	for depth: int in [2, 3]:
		var layout: Dictionary = PolarDepth.layout(7, depth, 1)
		var cells: Array[Vector2i] = ZoneScatter.floor_cells(layout["grid"])
		var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(ZONE, depth, layout, 7, 1)
		var fixtures: Array[Vector2i] = [
			ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneScatter.BEACON_CELL, PolarHub.DEPTH_DRIFT_CELL,
		]
		if PolarDepth.has_way_down(depth):
			fixtures.append(ZoneDepth.HATCH_CELL)
			fixtures.append(ZoneDepth.HATCH_CELL + Vector2i.DOWN)
		for find: Dictionary in layout["finds"]:
			fixtures.append(find["cell"])
		for cell: Vector2i in ZoneScatter.with_margin(fixtures):
			if not keep.has(cell):
				return "Depth %d leaves fixture margin %s exposed to scatter." % [depth, cell]
		for room: Rect2i in layout["rooms"]:
			if not keep.has(room.position):
				return "Depth %d leaves the hall spire cell exposed to scatter." % depth
		var props: Array[Dictionary] = ZoneScatter.zone_props(ZONE, depth, 7, 1, layout)
		if props.is_empty() or props != ZoneScatter.zone_props(ZONE, depth, 7, 1):
			return "Depth %d has missing or inconsistent scatter." % depth
		for prop: Dictionary in props:
			if prop["cell"] not in cells or keep.has(prop["cell"]):
				return "Depth %d scattered on excluded cell %s." % [depth, prop["cell"]]
	return ""


func test_hub_decor_helper_matches_every_polar_plan() -> String:
	for world_seed: int in range(40):
		var expected: Array[Vector2i] = []
		for entry: Array in PolarDepth.plan_for(world_seed)["spires"] + PolarDepth.plan_for(world_seed)["layers"]:
			expected.append(entry[0])
		if ZoneScatter.polar_hub_decor(world_seed) != expected:
			return "polar_hub_decor differs from the plan for seed %d" % world_seed
	return ""


func test_both_model_kinds_scatter() -> String:
	var kinds: Dictionary = {}
	for world_seed: int in range(40):
		for prop: Dictionary in ZoneScatter.zone_props(ZONE, 0, world_seed, 0):
			kinds[prop["kind"]] = true
	for kind: StringName in MODEL_KINDS:
		if not kinds.has(kind):
			return "Polar Caps never scattered %s" % kind
	return ""


func test_scatter_independent_of_cache() -> String:
	var before: Array[Dictionary] = ZoneScatter.zone_props(ZONE, 0, 7, 0)
	ZoneScatter.reset()
	var after: Array[Dictionary] = ZoneScatter.zone_props(ZONE, 0, 7, 0)
	return "" if before == after else "Polar Caps hub props changed after ZoneScatter.reset()"


func test_model_drawings() -> String:
	var props: Array[Dictionary] = _props_with_both_kinds()
	if props.is_empty():
		return "No seed under 200 scatters both model kinds"
	var root: Node3D = ZoneScatter.build_scatter(null, props)
	var problem: String = _drawing_problem(root, props)
	root.free()
	return problem


func _props_with_both_kinds() -> Array[Dictionary]:
	for world_seed: int in range(200):
		var props: Array[Dictionary] = ZoneScatter.zone_props(ZONE, 0, world_seed, 0)
		var found: Dictionary = {}
		for prop: Dictionary in props:
			found[prop["kind"]] = true
		if found.has(MODEL_KINDS[0]) and found.has(MODEL_KINDS[1]):
			return props
	return []


func _drawing_problem(root: Node3D, props: Array[Dictionary]) -> String:
	for forbidden: String in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		if not root.find_children("*", forbidden, true, false).is_empty():
			return "Polar Caps scatter contains %s" % forbidden
	var drawn: int = 0
	for child: Node in root.get_children():
		var drawing := child as MultiMeshInstance3D
		if drawing == null or drawing.multimesh.mesh == null:
			return "Polar Caps scatter has a child without a mesh"
		drawn += drawing.multimesh.instance_count
	if drawn != props.size():
		return "Polar Caps scatter drew %d of %d props" % [drawn, props.size()]
	for kind: StringName in MODEL_KINDS:
		var drawing := root.get_node_or_null(NodePath(str(kind))) as MultiMeshInstance3D
		if drawing == null or not drawing.multimesh.mesh is ArrayMesh:
			return "Polar Caps scatter did not draw the imported mesh for %s" % kind
		var mine: Array[Dictionary] = []
		for prop: Dictionary in props:
			if prop["kind"] == kind:
				mine.append(prop)
		var size: Vector3 = Vector3(ZoneScatter.RECIPES[kind][1]) / ZoneScatter.PARTS
		var multi: MultiMesh = drawing.multimesh
		# The headless renderer does not keep instance transforms, so the fit is read from
		# model_fit (what _drawing applies) and combined with transform_of.
		var fit: Transform3D = ZoneScatter.model_fit(kind)
		for prop: Dictionary in mine:
			var wanted: Transform3D = ZoneScatter.transform_of(prop)
			var box: AABB = (wanted * fit) * multi.mesh.get_aabb()
			# Compare in the prop's own frame so the yaw does not matter.
			var local: AABB = (wanted.affine_inverse() * (wanted * fit)) * multi.mesh.get_aabb()
			if local.size.distance_to(size) > 0.01:
				return "%s drawn size %s is not the recipe %s" % [kind, local.size, size]
			var middle: Vector3 = box.get_center()
			var expect: Vector3 = wanted.origin
			if absf(middle.x - expect.x) > 0.01 or absf(middle.z - expect.z) > 0.01:
				return "%s is not centred on its position" % kind
			if absf(box.position.y - (expect.y - size.y * wanted.basis.get_scale().y * 0.5)) > 0.01:
				return "%s does not stand on the floor" % kind
	return ""


func test_model_fallback_and_reset() -> String:
	var kind: StringName = &"test_missing_model"
	var mesh: Mesh = ZoneScatter._model_mesh(kind, "res://assets/voxels/does_not_exist.glb")
	if mesh != null:
		return "A missing model path gave a mesh"
	if not ZoneScatter._model_meshes.has(kind):
		return "The missing model was not cached"
	ZoneScatter.reset()
	if ZoneScatter._model_meshes.has(kind) or not ZoneScatter._model_meshes.is_empty():
		return "reset() did not clear the model cache"
	var primitive: Mesh = ZoneScatter._mesh(ZoneScatter.RECIPES[MODEL_KINDS[0]], null)
	return "" if primitive is PrimitiveMesh else "The primitive fallback is not a PrimitiveMesh"


func test_signature_pin() -> String:  # seed 7 gets the third outline (S-shape), so its hub scatter differs from the old pin
	var signature: int = ZoneScatter.signature(ZoneScatter.zone_props(ZONE, 0, 7, 0))
	return "" if signature == 2714143009 else "Polar Caps hub seed 7 signature was %d" % signature
