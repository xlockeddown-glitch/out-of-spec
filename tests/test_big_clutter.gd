extends RefCounted

# [PLACEHOLDER] Fixed regression seeds and the design's per-biome tuning ceiling.
const SEEDS: Array[int] = [0, 7, 99, 424242]
const MAX_PER_BIOME: int = 40
const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func test_small_layout_matches_slice_73() -> String:
	# Signatures from the small-only implementation at cc333bb.
	var expected: Dictionary[int, int] = {0: 2536482418, 7: 1838034759, 99: 972869124, 424242: 3898598514}
	for seed_value: int in SEEDS:
		if SurfaceScatter.signature(SurfaceScatter.props(seed_value)) != expected[seed_value]:
			return "The small layout changed for seed %d" % seed_value
	return ""


func test_big_layout_is_repeatable_and_within_budget() -> String:
	for seed_value: int in SEEDS:
		var layout: Array[Dictionary] = BigScatter.props(seed_value)
		if layout.is_empty() or layout != BigScatter.props(seed_value):
			return "Seed %d has an empty or unstable big layout" % seed_value
		var counts: Dictionary[StringName, int] = {}
		var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(seed_value)
		for prop: Dictionary in layout:
			var biome: StringName = prop["biome"]
			var at: Vector2 = prop["at"]
			var grade: int = SurfaceScatter.grade_for(at)
			if grade < 3 or grade > 5 or not BigScatter.RECIPES.has(prop["kind"]):
				return "Unexpected big prop at %s in grade %d" % [at, grade]
			var cell := Vector2i((at / SurfaceScatter.CELL_M).floor())
			if not SurfaceScatter.cell_props(seed_value, cell.x, cell.y).is_empty():
				return "Big prop overlaps small scatter at %s" % at
			for footprint_cell: Vector2i in prop["cells"]:
				if blocked.has(footprint_cell):
					return "Big prop overlaps keep-clear cell %s" % footprint_cell
			counts[biome] = counts.get(biome, 0) + 1
			if counts[biome] > MAX_PER_BIOME:
				return "Seed %d exceeds the big clutter budget in %s" % [seed_value, biome]
	return ""


func test_all_surface_routes_stay_open() -> String:
	var farm: Node = (load(LandMeasure.SCENE_PATH) as PackedScene).instantiate()
	var world: Node3D = farm.get_node("WorldView/WorldViewport/World")
	var fixed: Dictionary[Vector2i, String] = _fixed_obstacles(world)
	var targets: Dictionary[String, Vector2] = _targets(world)
	farm.free()
	var lane: Dictionary[Vector2i, bool] = BigScatter.lane_cells()
	# Landmark posts are visual only, so the BFS skips them, but none may stand in a lane or turning circle.
	var post_problem: String = _post_in_lane()
	if not post_problem.is_empty():
		return post_problem
	for seed_value: int in SEEDS:
		var obstacles: Dictionary[Vector2i, String] = fixed.duplicate()
		for prop: Dictionary in BigScatter.props(seed_value):
			var size: Vector3 = prop["size"]
			_box(obstacles, prop["at"], Vector2(size.x, size.z) * 0.5, str(prop["kind"]))
		for cell: Vector2i in lane:
			if obstacles.has(cell):
				return "Seed %d has %s in lane/turning cell %s (world %s)" % [seed_value, obstacles[cell], cell, _centre(cell)]
		var visited: Dictionary[Vector2i, bool] = _reachable(obstacles)
		for label: String in targets:
			var at: Vector2 = targets[label]
			if not _has_approach(visited, at):
				var cell: Vector2i = Terrain.cell_at(at)
				return "Seed %d cannot reach %s at %s (%s)" % [seed_value, label, at, obstacles.get(cell, "disconnected")]
		for cell: Vector2i in lane:
			if not visited.has(cell):
				return "Seed %d cannot reach lane/turning cell %s" % [seed_value, cell]
	return ""


func _post_in_lane() -> String:
	var feet: Dictionary[String, Rect2] = BasaltDressing.landmark_footprints()
	for label: String in feet:
		if not label.begins_with("LaneMarker"):
			continue
		var foot: Rect2 = feet[label]
		for biome: StringName in BiomeData.ids():
			for live: Dictionary in DensityData.lanes(BiomeData.density(biome)):
				var points: Array[Vector2] = live["points"]
				for i: int in range(points.size() - 1):
					# Posts stand on the strip edge, so only a post centre inside the strip fails.
					if BiomeData.segment_gap(foot.get_center(), points[i], points[i + 1]) < float(live["half_m"]) - 0.01:
						return "%s at %s stands in a lane strip" % [label, foot.get_center()]
				for end: Vector2 in [points.front(), points.back()]:
					if foot.get_center().distance_to(end) < BigScatter.TURN_RADIUS_M + BasaltDressing.LANE_MARK_HALF_M:
						return "%s at %s is inside a turning circle" % [label, foot.get_center()]
	return ""


func _fixed_obstacles(world: Node3D) -> Dictionary[Vector2i, String]:
	var result: Dictionary[Vector2i, String] = {}
	var half_cell: float = Terrain.CELL_M * 0.5
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, Terrain.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var cell := Vector2i(x, z)
			if SurfaceScatter._rough_ground(cell, Terrain.PAD_STEP_M):
				_box(result, _centre(cell), Vector2.ONE * half_cell, "steep/deep ground")
	for rock: Vector2i in HillDressing.ROCKS:
		_box(result, Vector2(rock), HillDressing.rock_half_m(rock), "hill rock")
	_scene_colliders(result, world, Transform3D.IDENTITY)
	# Runtime-built surface colliders (the scene is never in the tree here, so _ready does
	# not run): HillDressing rocks are above; the Ford's deep-water blockers are these.
	# Pit water and stone pieces are save state, which the BFS ignores (layout_density §2.3).
	for block: Rect2 in Ford.blocks():
		_box(result, block.get_center(), block.size * 0.5, "ford deep water")
	# These authored footprints are also treated as obstacles for clear routes.
	for fissure: Node3D in world.get_node("Fissures").get_children():
		_box(result, _xz(fissure.position), Vector2.ONE * OreFissure.FOOTPRINT_HALF_M, str(fissure.name))
	for biome: StringName in BiomeMarkers.spoke_ids():
		var sign: Vector2 = BiomeData.marker(biome) + Vector2.RIGHT * BiomeMarkers.SIGN_OFFSET_M
		_box(result, sign, Vector2(BiomeMarkers.BOARD_SIZE.x, BiomeMarkers.SIGN_DEPTH_M) * 0.5, "sign")
		for lamp: Vector2 in RoadLamps.spots(biome):
			_box(result, lamp, Vector2.ONE * RoadLamps.HEAD_SIZE_M * 0.5, "road lamp")
	# Landing slab edge lights are low, noncolliding parts of the slab dressing.
	return result


func _scene_colliders(out: Dictionary[Vector2i, String], node: Node3D, parent_pose: Transform3D) -> void:
	var pose: Transform3D = parent_pose * node.transform
	if node is CollisionShape3D and node.get_parent() is StaticBody3D and not node.disabled:
		var collider: CollisionShape3D = node
		var label: String = str(node.get_parent().name) + "/" + str(node.name)
		if collider.shape is BoxShape3D:
			var size: Vector3 = (collider.shape as BoxShape3D).size
			var bounds: AABB = pose * AABB(-size * 0.5, size)
			_box(out, _xz(bounds.get_center()), _xz(bounds.size) * 0.5, label)
		elif collider.shape is CylinderShape3D:
			var radius: float = (collider.shape as CylinderShape3D).radius
			_box(out, _xz(pose.origin), Vector2.ONE * radius, label, true)
	for child: Node in node.get_children():
		if child is Node3D:
			_scene_colliders(out, child, pose)


func _targets(world: Node3D) -> Dictionary[String, Vector2]:
	var result: Dictionary[String, Vector2] = {}
	for biome: StringName in BiomeData.ids():
		result["%s pad" % biome] = BiomeData.marker(biome)
		var density: Dictionary = BiomeData.density(biome)
		for clearing: Dictionary in DensityData.clearings(density):
			result[clearing["id"]] = clearing["at"]
		for lane: Dictionary in DensityData.lanes(density):
			var points: Array[Vector2] = lane["points"]
			for i: int in points.size():
				result["%s waypoint %d" % [lane["id"], i]] = points[i]
		for zone: StringName in BiomeData.zones(biome):
			var at: Variant = BiomeData.entrance_at(biome, zone)
			if at is Vector2:
				# The mouth has a solid back and sides. Its surface approach is the parking pad.
				result["%s way in" % zone] = _xz(GameState.TUNNEL_PAD) if zone == &"lava_tubes" else at
	for entry: Vector3 in BigScatter.surface_ways_in():
		result["surface way in %s" % entry] = _xz(entry)
	for pad: String in ["FieldCalPad", "TunnelPad", "BramBay"]:
		result[pad] = _xz((world.get_node(pad) as Node3D).position)
	result["landing slab"] = LandingDressing.SLAB_AT
	result["shuttle arrival"] = Shuttle.RETURN_AT
	# Lifts begin below the surface. Their surface routes lead to the zone entrances above.
	return result


func _box(out: Dictionary[Vector2i, String], at: Vector2, half: Vector2, label: String, circle: bool = false) -> void:
	var grow: float = BigScatter.ROVER_HALF_M
	var extent: Vector2 = half + Vector2.ONE * grow
	var first: Vector2i = Terrain.cell_at(at - extent)
	var last: Vector2i = Terrain.cell_at(at + extent)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var offset: Vector2 = (_centre(cell) - at).abs()
			var distance: float = offset.length() - half.x if circle else (offset - half).max(Vector2.ZERO).length()
			if distance <= grow:
				out[cell] = label


func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## At a cell boundary, either adjacent rover centre can serve the destination.
func _has_approach(visited: Dictionary[Vector2i, bool], at: Vector2) -> bool:
	var radius: float = BigScatter.CELL_CORNER_M
	var low: Vector2i = Terrain.cell_at(at - Vector2.ONE * radius)
	var high: Vector2i = Terrain.cell_at(at + Vector2.ONE * radius)
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var cell := Vector2i(x, z)
			if visited.has(cell) and _centre(cell).distance_squared_to(at) <= radius * radius:
				return true
	return false


func _reachable(obstacles: Dictionary[Vector2i, String]) -> Dictionary[Vector2i, bool]:
	var start: Vector2i = Terrain.cell_at(BiomeData.centre(BiomeData.FARM))
	if obstacles.has(start):
		return {}
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var pending: Array[Vector2i] = [start]
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, Terrain.CELL_M)
	var cursor: int = 0
	while cursor < pending.size():
		var cell: Vector2i = pending[cursor]
		cursor += 1
		for step: Vector2i in DIRECTIONS:
			var next: Vector2i = cell + step
			if next.x < -edge or next.x >= edge or next.y < -edge or next.y >= edge:
				continue
			if not obstacles.has(next) and not seen.has(next):
				seen[next] = true
				pending.append(next)
	return seen


func test_big_collision_and_uplink_while_digging_and_refilling() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	GameState.dug = {}
	GameState.stone_pieces = {}
	var holder: Node3D = LandMeasure.physics_land(tree, Terrain.HALF_M)["holder"]
	await tree.physics_frame
	await tree.physics_frame
	var before: Dictionary = LandMeasure.dead_spots(holder, Terrain.HALF_M, SurfaceScatter.CELL_M)
	var scatter := SurfaceScatter.new()
	# Build with a fixed seed while still connecting the normal edit signals.
	holder.add_child(scatter)
	scatter.build(SEEDS[0])
	var result: String = await _collision_problem(tree, holder, scatter, before)
	holder.free()
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	GameState.terrain_changed.emit()
	GameState.stone_changed.emit()
	return result


func _collision_problem(tree: SceneTree, holder: Node3D, scatter: SurfaceScatter, before: Dictionary) -> String:
	await tree.physics_frame
	await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = holder.get_world_3d().direct_space_state
	if before != LandMeasure.dead_spots(holder, Terrain.HALF_M, SurfaceScatter.CELL_M):
		return "Big clutter changed the measured uplink"
	for body: StaticBody3D in scatter.big._bodies:
		if body.collision_layer != 1 or body.collision_layer & LandMeasure.LOS_MASK:
			return "Big clutter is on an unexpected collision layer"
	var prop: Dictionary = BigScatter.props(SEEDS[0])[0]
	var cell: Vector2i = prop["cells"].back()
	for footprint_cell: Vector2i in prop["cells"]:
		if scatter.big_props_at(footprint_cell) != PackedInt32Array([0]):
			return "Big prop is missing from footprint cell %s" % footprint_cell
	var body: StaticBody3D = scatter.big._bodies[0]
	var original: Transform3D = body.transform
	# [PLACEHOLDER] Probe through the centre of the box, above natural ground.
	var ray := PhysicsRayQueryParameters3D.create(body.position + Vector3.UP * 4.0, body.position, BigScatter.WORLD_LAYER)
	if space.intersect_ray(ray).get("collider") != body:
		return "Visible big prop has no physics collider"
	GameState.dug[cell] = 1
	GameState.terrain_changed.emit()
	await tree.physics_frame
	await tree.physics_frame
	if body.visible or space.intersect_ray(ray).get("collider") == body:
		return "Digging failed to hide the prop and disable collision"
	GameState.dug.clear()
	GameState.terrain_changed.emit()
	await tree.physics_frame
	await tree.physics_frame
	if not body.visible or body.transform != original or space.intersect_ray(ray).get("collider") != body:
		return "Refilling failed to restore the prop and its collider in place"
	GameState.stone_pieces[cell] = 0
	GameState.stone_changed.emit()
	await tree.physics_frame
	await tree.physics_frame
	if body.visible or space.intersect_ray(ray).get("collider") == body:
		return "Stone failed to hide the prop and disable collision"
	GameState.stone_pieces.clear()
	GameState.stone_changed.emit()
	await tree.physics_frame
	await tree.physics_frame
	if not body.visible or body.transform != original or space.intersect_ray(ray).get("collider") != body:
		return "Clearing the stone failed to restore the prop and its collider in place"
	return ""


func test_build_over_existing_edits_disables_big_props_out_of_tree() -> String:
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	var cells: Array[Vector2i] = BigScatter.props(SEEDS[0])[0]["cells"]
	var result: String = ""
	for edit: int in 3:
		GameState.dug = {}
		GameState.stone_pieces = {}
		if edit == 0:
			GameState.dug[cells[0]] = 1
		elif edit == 1:
			GameState.stone_pieces[cells.back()] = 0
		else:
			GameState.dug[cells[0]] = 1
			GameState.stone_pieces[cells.back()] = 0
		var scatter := SurfaceScatter.new()
		scatter.build(SEEDS[0])
		if scatter.big._bodies[0].visible or not scatter.big._shapes[0].disabled:
			result = "Building over an existing edit (%d) left the big prop visible or solid" % edit
		scatter.free()
		if not result.is_empty():
			break
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	return result


func test_clearing_dig_keeps_big_prop_hidden_while_stone_covers_it() -> String:
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	var cells: Array[Vector2i] = BigScatter.props(SEEDS[0])[0]["cells"]
	GameState.dug = {cells[0]: 1}
	GameState.stone_pieces = {cells.back(): 0}
	var scatter := SurfaceScatter.new()
	scatter.build(SEEDS[0])
	var body: StaticBody3D = scatter.big._bodies[0]
	var shape: CollisionShape3D = scatter.big._shapes[0]
	var result: String = ""
	GameState.dug.clear()
	scatter._refresh()
	if body.visible or not shape.disabled:
		result = "Clearing the dug cell revealed a prop that stone still covers"
	GameState.stone_pieces.clear()
	scatter._refresh()
	if result.is_empty() and (not body.visible or shape.disabled):
		result = "Clearing the last edit failed to restore the prop"
	scatter.free()
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	return result


## Guards the BFS's obstacle list: every script that builds a surface StaticBody3D at
## runtime must be one the BFS models (or save state it may ignore).
func test_runtime_surface_colliders_are_all_modelled() -> String:
	var known: Array[String] = ["big_scatter.gd", "ford.gd", "hill_dressing.gd", "pit_water_view.gd", "stone_pieces_view.gd"]
	var farm: String = FileAccess.get_file_as_string(LandMeasure.SCENE_PATH)
	var dir := DirAccess.open("res://scripts/world")
	for file: String in dir.get_files():
		if not file.ends_with(".gd") or known.has(file):
			continue
		var source: String = FileAccess.get_file_as_string("res://scripts/world/" + file)
		if source.contains("StaticBody3D.new()") and farm.contains("res://scripts/world/" + file):
			return "%s builds a surface collider the route BFS does not model" % file
	return ""
