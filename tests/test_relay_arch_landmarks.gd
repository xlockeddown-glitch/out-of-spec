extends RefCounted
## Slice 208: the Lab Quarter relay mast and the Badlands arch hill have hover names,
## stand where the farm scene and the hills already put them, are the same on every
## seed, and keep roads, pads and lanes clear (layout rule 7).

const SEEDS: Array[int] = [0, 7, 99, 424242]

var _nodes: Array[Node] = []


func _built() -> RelayArchLandmarks:
	var landmarks := RelayArchLandmarks.new()
	landmarks.build()
	_nodes.append(landmarks)
	return landmarks


func _cleanup() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


func test_mast_and_arch_stand_where_the_world_puts_them() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var result: String = ""
	var mast := landmarks.get_node("Landmarks/RelayMast") as Node3D
	var arch := landmarks.get_node("Landmarks/ArchHill") as Node3D
	if mast == null or arch == null:
		result = "The mast or the arch landmark is missing"
	elif Vector2(mast.position.x, mast.position.z) != Terrain.RELAY or Terrain.RELAY != Vector2(-70.0, -70.0):
		result = "The mast piece is not at the relay (-70, -70)"
	elif Vector2(arch.position.x, arch.position.z) != Vector2(63.0, 3.0) or HillDressing.ROCKS[Vector2i(63, 3)] != HillDressing.Rock.ARCH:
		result = "The arch piece is not on the arch rock at (63, 3)"
	elif BiomeData.biome_at(Terrain.RELAY) != &"lab_quarter":
		result = "The relay is not in the Lab Quarter"
	elif BiomeData.biome_at(Vector2(63.0, 3.0)) != &"badlands":
		result = "The arch is not in the Badlands"
	_cleanup()
	return result


func test_each_landmark_has_one_hover_name_and_nothing_to_click() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var hints: Dictionary[String, String] = {"RelayMast": "Relay mast", "ArchHill": "Arch hill"}
	var result: String = ""
	for label: String in hints:
		var piece := landmarks.get_node("Landmarks/" + label) as Node3D
		var clicks: Array[Node] = piece.find_children("*", "Area3D", true, false)
		if clicks.size() != 1 or not clicks[0] is Clickable:
			result = "%s should have exactly one Clickable" % label
			break
		var click := clicks[0] as Clickable
		if click.hint != hints[label] or click.collision_layer != 8 or click.collision_mask != 0:
			result = "%s has the wrong hint or collision settings" % label
			break
		if not click.clicked.get_connections().is_empty() or not click.verb.is_empty():
			result = "%s should only be a hover hint" % label
			break
		var shape := click.get_child(0) as CollisionShape3D
		var size: Vector3 = (shape.shape as BoxShape3D).size
		if size.x <= 0.0 or size.y < 2.5 or size.z <= 0.0:
			result = "%s has a hover box that is too small" % label
			break
		if label == "RelayMast" and size.y < 16.0:
			result = "The mast hover box does not reach the dish"
			break
		if click.hint.length() > 20 or click.hint.to_ascii_buffer().size() != click.hint.length():
			result = "%s hover name is not short plain text" % label
			break
	_cleanup()
	return result


func test_pieces_sit_on_the_natural_ground_and_add_no_blocking_collision() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var group := landmarks.get_node("Landmarks") as LandmarkDressing
	var result: String = ""
	for piece: Node3D in group.get_children():
		var at := Vector2(piece.position.x, piece.position.z)
		if not is_equal_approx(piece.position.y, Terrain.height(at, {}, true)):
			result = "%s is off the natural ground" % piece.name
	for object: CollisionObject3D in group.find_children("*", "CollisionObject3D", true, false):
		if not object is Clickable or object.collision_layer != 8 or object.collision_mask != 0:
			result = "A landmark piece has a collider outside the hover layer"
	if not group.find_children("*", "Light3D", true, false).is_empty():
		result = "The landmarks contain lights"
	_cleanup()
	return result


func test_footprints_keep_roads_pads_and_signs_clear() -> String:
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	# The mast stands at the end of the relay road, which stops at the relay's level
	# circle, so the plinth (inside the circle) is the only part that may touch it.
	var plinth: Rect2 = LandmarkDressing.footprint(Terrain.RELAY, Vector2.ONE * RelayArchLandmarks.PLINTH_RADIUS_M)
	if plinth.get_center().distance_to(Terrain.RELAY) > 0.01 or RelayArchLandmarks.PLINTH_RADIUS_M * 1.5 > Terrain.RELAY_LEVEL_M:
		return "The plinth does not fit inside the relay's level circle"
	var arch: Rect2 = feet["ArchHill"]
	for z: int in range(floori(arch.position.y), ceili(arch.end.y) + 1):
		for x: int in range(floori(arch.position.x), ceili(arch.end.x) + 1):
			var cell: Vector2i = Terrain.cell_at(Vector2(x, z))
			if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
				return "The arch footprint touches a road, pad or sign at cell %s" % cell
	for road: Array in BiomeData.road_lines():
		for corner: Vector2 in [arch.position, arch.end, Vector2(arch.position.x, arch.end.y), Vector2(arch.end.x, arch.position.y)]:
			if BiomeData._gap_to(corner, [road]) < 3.0 + BigScatter.ROVER_HALF_M:
				return "The arch is within the 6 m lane strip of a road"
	for post: Dictionary in ExitSignposts.signs():
		var at: Vector2 = post["at"]
		if arch.grow(1.0).has_point(at) or plinth.grow(1.0).has_point(at):
			return "A landmark is on a signpost"
	return ""


func test_the_route_checks_still_pass_with_the_landmarks_standing() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	var result: Dictionary = LayoutSweep.lane_result(SEEDS[1], context)
	return str(result["problem"])


func test_placement_is_the_same_under_every_world_seed() -> String:
	var saved: int = GameState.world_seed
	var first: Array = []
	var problem: String = ""
	for world_seed: int in SEEDS:
		GameState.set_world_seed(world_seed)
		var landmarks: RelayArchLandmarks = _built()
		var layout: Array = [RelayArchLandmarks.landmark_footprints()]
		for piece: Node3D in landmarks.get_node("Landmarks").get_children():
			var click := piece.get_node("HoverHint") as Clickable
			layout.append([piece.name, piece.transform, click.hint])
		if first.is_empty():
			first = layout
		elif var_to_bytes(layout) != var_to_bytes(first):
			problem = "Seed %d: the landmarks differ from seed %d" % [world_seed, SEEDS[0]]
			break
	GameState.set_world_seed(saved)
	_cleanup()
	return problem


func test_two_instances_build_the_same_pieces() -> String:
	var a: RelayArchLandmarks = _built()
	var b: RelayArchLandmarks = _built()
	var left: Array = []
	var right: Array = []
	for piece: Node3D in a.get_node("Landmarks").get_children():
		left.append([piece.name, piece.transform])
	for piece: Node3D in b.get_node("Landmarks").get_children():
		right.append([piece.name, piece.transform])
	_cleanup()
	if left.size() != 2 or var_to_bytes(left) != var_to_bytes(right):
		return "Two builds gave different landmark pieces"
	return ""
