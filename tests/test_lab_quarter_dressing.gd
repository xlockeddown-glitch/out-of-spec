extends RefCounted


const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")

func test_lab_quarter_pads_and_antennas() -> String:
	var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var dressing := farm.get_node_or_null("WorldView/WorldViewport/World/LabQuarterDressing") as LabQuarterDressing
	var problem: String = "The farm scene is missing its Lab Quarter dressing"
	if dressing != null:
		dressing.get_parent().remove_child(dressing)
		var saved_dug: Dictionary[Vector2i, int] = GameState.dug
		var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
		GameState.dug = {}
		GameState.stone_pieces = {}
		(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
		problem = _check_dressing(dressing)
		dressing.free()
		GameState.dug = saved_dug
		GameState.stone_pieces = saved_stone
		GameState.terrain_changed.emit()
		GameState.stone_changed.emit()
	farm.free()
	return problem


func _check_dressing(dressing: LabQuarterDressing) -> String:
	if not LabQuarterDressing.all_clear():
		return "A Lab Quarter pad fails its placement checks"
	var feet: Dictionary[String, Rect2] = LabQuarterDressing.landmark_footprints()
	if feet.size() != 8 or dressing.get_child_count() != 8:
		return "Expected four pads and four antennas"
	for forbidden: String in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		if not dressing.find_children("*", forbidden, true, false).is_empty():
			return "Lab Quarter dressing contains %s" % forbidden
	var previous_side: float = 0.0
	for i: int in range(4):
		var pad := dressing.get_node_or_null("Pad_%d" % i) as Node3D
		var antenna := dressing.get_node_or_null("Antenna_%d" % i) as Node3D
		if pad == null or antenna == null:
			return "Missing pad or antenna %d" % i
		var pad_foot: Rect2 = feet[String(pad.name)]
		var antenna_foot: Rect2 = feet[String(antenna.name)]
		var side: float = signf(pad_foot.get_center().dot(Terrain.RELAY_WAY.orthogonal()))
		if side == previous_side:
			return "Pads must alternate sides of the relay road"
		previous_side = side
		if not pad_foot.encloses(antenna_foot) or not is_equal_approx(antenna.position.y, pad.position.y + LabQuarterDressing.PAD_DECK_M):
			return "Antenna %d is off its pad" % i
		if _road_gap(antenna_foot.get_center()) <= _road_gap(pad_foot.get_center()):
			return "Antenna %d is too close to the road side of its pad" % i
		if not is_equal_approx(pad.position.y, Terrain.height(pad_foot.get_center(), {}, true)):
			return "Pad %d is off its natural seat" % i
		for piece: Node3D in [pad, antenna]:
			var at := Vector2(piece.position.x, piece.position.z)
			var gap: float = _road_gap(at)
			if BiomeData.biome_at(at) != &"lab_quarter" or gap < 2.5 or gap > 8.0:
				return "%s sits outside the Lab Quarter relay roadside" % piece.name
			var meshes: Array[Node] = piece.find_children("*", "MeshInstance3D", true, false)
			if meshes.is_empty():
				return "%s has no imported model" % piece.name
			for mesh: Node in meshes:
				if (mesh as MeshInstance3D).visibility_range_end != LandmarkDressing.RANGE_M:
					return "%s has the wrong visibility range" % piece.name
		var pad_pose: Transform3D = pad.transform
		var antenna_pose: Transform3D = antenna.transform
		var edit: Dictionary[Vector2i, int] = {Terrain.cell_at(pad_foot.position): 1}
		GameState.dug = edit
		GameState.terrain_changed.emit()
		if pad.visible or antenna.visible:
			return "Pad %d and its antenna should hide over a dug corner" % i
		GameState.stone_pieces = edit
		GameState.stone_changed.emit()
		GameState.dug = {}
		GameState.terrain_changed.emit()
		if pad.visible or antenna.visible:
			return "Pad %d and its antenna should hide under stone" % i
		GameState.stone_pieces = {}
		GameState.stone_changed.emit()
		if not pad.visible or not antenna.visible or pad.transform != pad_pose or antenna.transform != antenna_pose:
			return "Pad %d and its antenna did not return to their exact seats" % i
	return ""


func _road_gap(at: Vector2) -> float:
	return BiomeData.segment_gap(at, Vector2.ZERO, Terrain.RELAY)


func test_lab_quarter_reserves_small_scatter() -> String:
	var reserved: Dictionary[Vector2i, bool] = {}
	for foot: Rect2 in LabQuarterDressing.landmark_footprints().values():
		var first: Vector2i = Terrain.cell_at(foot.position - Vector2.ONE)
		var last: Vector2i = Terrain.cell_at(foot.end + Vector2.ONE)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				reserved[Vector2i(x, z)] = true
	for world_seed: int in range(10):
		for drive: bool in [false, true]:
			# A fresh cache must still reserve the pads, for both slope sets.
			SurfaceScatter.reset()
			var blocked: Dictionary[Vector2i, bool] = SurfaceScatter.keep_clear(world_seed, drive)
			for cell: Vector2i in reserved:
				if not blocked.has(cell):
					return "Small scatter keep-clear omits %s (drive %s)" % [cell, drive]
		SurfaceScatter.reset()
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			for cell: Vector2i in prop["cells"]:
				if reserved.has(cell):
					return "Small scatter overlaps %s in seed %d" % [cell, world_seed]
	return ""


func test_big_scatter_matches_network_layout() -> String:
	# SHA-256 of the full, ordered BigScatter.props output at a873f34.
	# Slice 205 retook seeds 0 and 99: big clutter now keeps off the branch roads.
	# Slice 206 retook all four for the near pad lanes.
	# Slice 213 retook seed(s) 0: big clutter now keeps off the exit signposts.
	# Slice 250 retook seed 0: big clutter now keeps off the relay mast, arch hill and arch clutter.
	# Slice 302 retook seed 424242: big clutter keeps off the Basalt Ridge road.
	# Slice 310 retook seeds 7 and 424242: no block stands against the wind sock or a beacon.
	# Slice 324 retook seeds 7, 99 and 424242: big clutter keeps off the colony ruin's entrance.
	# Slice 334 retook seeds 0, 7 and 99: scatter keeps off plazas (the props that went stood at the Works Yard and East Post).
	# Slice 335 keeps big clutter clear of the network.
	# Seed-history fix retook 7, 99 and 424242: pinned with their own rocks, not seed 0's.
	# Slice 381 retook seeds 0, 7 and 99: one block each stood on the Marmalade Patch.
	# Slice 388 retook seeds 0 and 7: one block each stood by the west river.
	# Slice 406 retook seeds 0 and 99: one block each stood on Orin's survey pins.
	# Slice 420 retook seed 0: one block stood on the B Shift hatch.
	# Slice 418 retook seed 99: one block stood on the Groundfall camp's yard.
	# Slice 510 retook seed 424242: one ledge stood on Burrow End's site.
	var expected: Dictionary[int, String] = {
		0: "ea2406560c89938850d86927cd23913fccc4d79fbfdd8003658057d4934e6200",
		7: "609a1fc0455d319353e2c7c7b65287ba649400e3698770caa4aebdea505866e2",
		99: "6cc0288e37a28070af5c0e0b618235d4e1949f75a82c4cf83822a3e1062a1840",
		424242: "19f9695fda47c9468f87c6a30be6fce54bf624c6f3ae68ac29c25503c88878f5",
	}
	# Slice 480: these are the layouts without the pucker lake. With it, the same props stand
	# in the same order, less those that touch its clearing.
	var original: Dictionary[int, Array] = {}
	var problem: String = OldLand.before_pucker(func() -> String:
		var changed: Array[String] = []
		for world_seed: int in expected:
			original[world_seed] = BigScatter.props(world_seed)
			var got: String = JSON.stringify(original[world_seed]).sha256_text()
			if got != expected[world_seed]:
				changed.append("seed %d: %s" % [world_seed, got])
		return "" if changed.is_empty() else "Big scatter changed for " + ", ".join(changed))
	if problem != "":
		return problem
	var gone: int = 0
	for world_seed: int in expected:
		var kept: Array = original[world_seed].filter(func(prop: Dictionary) -> bool: return not prop.cells.any(PuckerLake.clear_cell))
		if BigScatter.props(world_seed) != kept:
			return "Big props changed away from the pucker for seed %d" % world_seed
		gone += original[world_seed].size() - kept.size()
	return "" if gone > 0 else "The pucker cleared no big prop"


func test_big_keep_clear_ignores_pads() -> String:
	# Save-pose nudging uses BigScatter.keep_clear; the visual pads must not change it.
	for drive: bool in [false, true]:
		SurfaceScatter.reset()
		var big: Dictionary[Vector2i, bool] = BigScatter.keep_clear(7, drive)
		var shared: Dictionary[Vector2i, bool] = SurfaceScatter.shared_keep_clear(7, drive)
		BigScatter.mark_keep_clear(shared)
		# Slice 785: big clutter keeps off the rod bench too.
		SurfaceScatter._mark_footprints(shared, Fishing.landmark_footprints())
		if big.size() != shared.size():
			return "BigScatter.keep_clear picked up Lab Quarter cells (drive %s)" % drive
		var only_pads: int = 0
		for cell: Vector2i in SurfaceScatter.lab_quarter_blocked():
			if not big.has(cell):
				only_pads += 1
		if only_pads == 0:
			return "Expected some pad cells outside BigScatter.keep_clear"
	return ""


func test_protocol_pin() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Expected co-op protocol %d" % ProtocolPin.EXPECTED
