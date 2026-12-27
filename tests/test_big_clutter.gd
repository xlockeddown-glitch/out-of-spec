extends RefCounted

const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")

# [PLACEHOLDER] Fixed regression seeds and the design's per-biome tuning ceiling.
const SEEDS: Array[int] = [0, 7, 99, 424242]
const MAX_PER_BIOME: int = 40


func test_small_layout_signatures() -> String:
	# Slice 103 removes one Lab Quarter prop at seed 7 and two at 424242.
	# Slice 204 moved the Aquifer and Mine ways in, so the clearings round them moved too.
	# Slice 205 keeps clutter off the branch roads, so all four moved.
	# Slice 206 added the near pad lanes: 0, 7 and 99 moved.
	# Slice 225 placed four more ways in: 0 and 424242 moved.
	# Slice 233 moved Valles' pad lamps: 99 moved.
	# Slice 302 put a road and lamps on the Basalt Ridge: all four moved.
	# Slice 304 gave the bare Basalt Ridge of seed 7 one prop.
	# Slice 316: seed 7 scatter keeps off the seeded Frost Flats features.
	# Slice 318: seeded farm boulders reserve their ground (all non-zero seeds).
	# Slice 324: the colony ruin's footprint (re-sized after review) keeps scatter clear: 0, 99 and 424242 moved.
	# slice 376: The Maybe shed site keeps scatter clear: seed 7 moved.
	# Seed-history fix: 7, 99 and 424242 were pinned against seed 0's rocks; now as a farm on that seed has them.
	# Slice 381: the Marmalade Patch and its claim post keep scatter clear (props only went, none moved): all four moved.
	# Slice 388: the props that stood in or by the west river went, and no others: all four moved.
	# Slice 389: the props that stood on the river pump station or its plant pad went, and no others: 0, 7 and 424242 moved.
	# Slice 406: the props that stood on Orin's survey crosses and pins went, and no others: all four moved.
	# Slice 416: the 20 props that stood on the Groundfall camp went (3, 10, 1 and 6), and no others: all four moved.
	# Slice 420: the 17 props that stood on the B Shift hatch went (3, 5, 2 and 7), and no others: all four moved.
	# Slice 425: the two glass shards that stood on the coffee truck's way went, and no others: 99 moved.
	# Slice 421: the 57 props that stood on the cold gap went (10, 10, 21 and 16), and no others: all four moved.
	# Slice 418: the 6 props that stood on the camp's yard went (0, 2, 1 and 3), and no others: 7, 99 and 424242 moved.
	# Slice 422: the one ice chip that stood on the Quiet House plot went, and no others: 424242 moved.
	# Slice 510: the 55 props that stood on Burrow End and its footpath went (16, 19, 10 and 10), and no others: all four moved.
	# Slice 761: the four glass shards by the Works lane went when Bram's bay turned east, and no others: 424242 moved.
	var expected: Dictionary[int, int] = {0: 3910968892, 7: 2857710985, 99: 1911251864, 424242: 1856174926}  # slice 335: lab pads moved off the path, so seed 7's clutter moved with them
	# Slice 480. Keep every old signature and check the entire resulting list,
	# including order. Only clusters touching the bare ground should disappear.
	var original: Dictionary[int, Array] = {}
	var problem: String = OldLand.before_pucker(func() -> String:
		SurfaceScatter.reset()
		for seed_value: int in SEEDS:
			original[seed_value] = SurfaceScatter.props(seed_value)
			var got: int = SurfaceScatter.signature(original[seed_value])
			if got != expected[seed_value]:
				return "The small layout before the pucker changed for seed %d: %d" % [seed_value, got]
		return "")
	SurfaceScatter.reset()
	if problem != "":
		return problem
	for seed_value: int in SEEDS:
		if SurfaceScatter.props(seed_value) != original[seed_value].filter(_outside_pucker):
			return "Small props changed away from the pucker for seed %d." % seed_value
	return ""


func _outside_pucker(prop: Dictionary) -> bool:
	var cluster := Vector2i((prop.at / SurfaceScatter.CELL_M).floor())
	var first: Vector2i = Terrain.cell_at(Vector2(cluster * SurfaceScatter.CELL_M))
	@warning_ignore("integer_division")
	var across: int = SurfaceScatter.CELL_M / Terrain.CELL_M
	for x: int in across:
		for z: int in across:
			if PuckerLake.clear_cell(first + Vector2i(x, z)):
				return false
	return true


func test_big_layout_is_repeatable_and_within_budget() -> String:
	var lanes: Dictionary[Vector2i, bool] = BigScatter.lane_cells(
		BigScatter.ROVER_HALF_M + BigScatter.LANE_MARGIN_M + BigScatter.CELL_CORNER_M)
	for seed_value: int in SEEDS:
		var layout: Array[Dictionary] = BigScatter.props(seed_value)
		if layout.is_empty() or layout != BigScatter.props(seed_value):
			return "Seed %d has an empty or unstable big layout" % seed_value
		var counts: Dictionary[StringName, int] = {}
		var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(seed_value)
		var drive_blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(seed_value, true)
		for prop: Dictionary in layout:
			var biome: StringName = prop["biome"]
			var at: Vector2 = prop["at"]
			var grade: int = SurfaceScatter.grade_for(at)
			if grade < 3 or grade > 5 or not BigScatter.RECIPES.has(prop["kind"]):
				return "Unexpected big prop at %s in grade %d" % [at, grade]
			var cell := Vector2i((at / SurfaceScatter.CELL_M).floor())
			if not SurfaceScatter.cell_props(seed_value, cell.x, cell.y).is_empty():
				return "Big prop overlaps small scatter at %s" % at
			var clearance: Dictionary[Vector2i, bool] = drive_blocked if grade == 5 else blocked
			for footprint_cell: Vector2i in prop["cells"]:
				if clearance.has(footprint_cell) or lanes.has(footprint_cell):
					return "Big prop overlaps keep-clear cell %s" % footprint_cell
				if SurfaceScatter._rough_ground(footprint_cell, Terrain.PAD_STEP_M):
					return "Big prop overlaps steep or deep ground at %s" % footprint_cell
				if grade < 5 and SurfaceScatter._rough_ground(footprint_cell, HillDressing.SLOPE):
					return "Grade %d big prop overlaps plant-steep ground at %s" % [grade, footprint_cell]
				var centre: Vector2 = (Vector2(footprint_cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
				if SurfaceScatter.in_open_band(centre, BiomeData.biome_at(centre)):
					return "Big prop overlaps an open band at %s" % centre
				if not ReferenceBlock.at(seed_value, footprint_cell).is_empty():
					return "Big prop overlaps a reference block at %s" % footprint_cell
			counts[biome] = counts.get(biome, 0) + 1
			if counts[biome] > MAX_PER_BIOME:
				return "Seed %d exceeds the big clutter budget in %s" % [seed_value, biome]
	return ""


func test_basalt_big_props_cluster_in_packed_patches() -> String:
	for seed_value: int in SEEDS:
		var patches: Dictionary[Vector2i, int] = {}
		var basalt: int = 0
		var packed: int = 0
		for prop: Dictionary in BigScatter.props(seed_value):
			if prop["biome"] != &"basalt_ridge":
				continue
			basalt += 1
			var at: Vector2 = prop["at"]
			if SurfaceScatter.grade_for(at) == 5:
				var patch := Vector2i((at / 12.0).floor())
				patches[patch] = patches.get(patch, 0) + 1
				packed += 1
		# 12 is seed 99 with its own rocks (15 held only against seed 0's).
		if basalt < 12 or basalt > MAX_PER_BIOME:
			return "Seed %d generated %d Basalt big props" % [seed_value, basalt]
		var neighbours: int = 0
		for count: int in patches.values():
			if count > 1:
				neighbours += count
		if packed == 0 or neighbours * 2 < packed:
			return "Seed %d has only %d of %d packed props sharing a patch" % [seed_value, neighbours, packed]
	return ""


func test_big_prop_on_plant_steep_ground_is_indexed() -> String:
	var world_seed: int = SEEDS[0]
	var rough_cells: Array[Vector2i] = []
	for prop: Dictionary in BigScatter.props(world_seed):
		for cell: Vector2i in prop["cells"]:
			if SurfaceScatter._rough_ground(cell, HillDressing.SLOPE):
				rough_cells.append(cell)
	if rough_cells.is_empty():
		return "No big prop uses the newly eligible ground"
	var scatter := BigScatter.new()
	scatter.build(world_seed)
	var edits: Dictionary[Vector2i, int] = {}
	var result: String = ""
	var checked_dig: bool = false
	for cell: Vector2i in rough_cells:
		var centre: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		var pose := Transform3D(Basis.IDENTITY, Vector3(centre.x, Terrain.height(centre, edits), centre.y))
		if scatter.big_props_at(cell).is_empty():
			result = "Big prop missing from the footprint index at %s" % cell
		elif Terrain.can_dig(cell) and Terrain.dig_problem(cell, edits, world_seed, {}) != "A boulder is in the way.":
			result = "Digging was not refused by the big prop at %s" % cell
		elif SurfaceScatter.nudge_saved_pose(pose, world_seed, edits, edits) == pose:
			result = "Saved pose stayed on the big prop at %s" % cell
		if not result.is_empty():
			break
		checked_dig = checked_dig or Terrain.can_dig(cell)
	if result.is_empty() and not checked_dig:
		result = "No diggable cell under a big prop on the newly eligible ground"
	scatter.free()
	return result


func test_all_surface_routes_stay_open() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	# Landmark posts are visual only, so the BFS skips them, but none may stand in a lane or turning circle.
	var post_problem: String = _post_in_lane()
	if not post_problem.is_empty():
		return post_problem
	for seed_value: int in SEEDS:
		var result: Dictionary = LayoutSweep.lane_result(seed_value, context)
		var problem: String = result["problem"]
		if not problem.is_empty():
			return problem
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
	var known: Array[String] = ["big_scatter.gd", "bram_bay.gd", "ford.gd", "hill_dressing.gd", "pit_water_view.gd", "stone_pieces_view.gd", "west_river.gd"]
	var farm: String = FileAccess.get_file_as_string(LandMeasure.SCENE_PATH)
	var dir := DirAccess.open("res://scripts/world")
	for file: String in dir.get_files():
		if not file.ends_with(".gd") or known.has(file):
			continue
		var source: String = FileAccess.get_file_as_string("res://scripts/world/" + file)
		if source.contains("StaticBody3D.new()") and farm.contains("res://scripts/world/" + file):
			return "%s builds a surface collider the route BFS does not model" % file
	return ""
