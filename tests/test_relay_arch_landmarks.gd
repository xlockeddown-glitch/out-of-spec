extends RefCounted
## Slice 208: the Lab Quarter relay mast and the Badlands arch hill have hover names,
## stand where the farm scene and the hills already put them, are the same on every
## seed, and keep roads, pads and lanes clear (layout rule 7). The arch hill has a
## little clutter round it.

const SEEDS: Array[int] = [0, 7, 99, 424242]
const FARM_SCENE: String = "res://scenes/main_farm.tscn"

var _nodes: Array[Node] = []


func _built(dug: Dictionary[Vector2i, int] = {}) -> RelayArchLandmarks:
	var landmarks := RelayArchLandmarks.new()
	landmarks.build(dug)
	_nodes.append(landmarks)
	return landmarks


func _cleanup() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


func _relay_in_scene() -> Array:
	var farm: Node = (load(FARM_SCENE) as PackedScene).instantiate()
	var relay := farm.get_node("WorldView/WorldViewport/World/SatelliteRelay") as Node3D
	return [farm, relay]


func test_mast_and_arch_stand_where_the_world_puts_them() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var result: String = ""
	var mast := landmarks.get_node("RelayMast") as Node3D
	var arch := landmarks.get_node("ArchHill") as Node3D
	var cell: Vector2i = RelayArchLandmarks.arch_cell()
	if mast == null or arch == null:
		result = "The mast or the arch landmark is missing"
	elif HillDressing.ROCKS.get(cell, -1) != HillDressing.Rock.ARCH:
		result = "The arch cell %s is not an arch rock" % cell
	elif Vector2(arch.position.x, arch.position.z) != Vector2(cell):
		result = "The arch piece is not on the arch rock at %s" % cell
	elif BiomeData.biome_at(Vector2(cell)) != &"badlands":
		result = "The arch is not in the Badlands"
	elif BiomeData.biome_at(Terrain.RELAY) != &"lab_quarter":
		result = "The relay is not in the Lab Quarter"
	else:
		# Against the farm scene's real relay, not copies of its numbers.
		var found: Array = _relay_in_scene()
		var relay := found[1] as Node3D
		var dish := relay.get_node("Dish") as Node3D
		var column := relay.get_node("Mast") as CSGCylinder3D
		if Vector2(relay.position.x, relay.position.z) != Vector2(mast.position.x, mast.position.z):
			result = "The mast piece is not at the scene's relay"
		elif dish.position != SatelliteRelay.DISH_AT:
			result = "SatelliteRelay.DISH_AT is not where the scene puts the dish"
		elif column.height > SatelliteRelay.TOP_M or column.radius > SatelliteRelay.TOWER_HALF_M:
			result = "The scene's mast is bigger than SatelliteRelay's tower constants"
		elif not relay.find_children("*", "Area3D", true, false).is_empty():
			result = "The relay has a clickable of its own that the hover box could cover"
		(found[0] as Node).free()
	_cleanup()
	return result


func test_each_landmark_has_one_hover_name_and_nothing_to_click() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var hints: Dictionary[String, String] = {"RelayMast": "Relay mast", "ArchHill": "Arch hill"}
	var result: String = ""
	for label: String in hints:
		var piece := landmarks.get_node(label) as Node3D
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
		if click.hint.length() > 20 or click.hint.to_ascii_buffer().size() != click.hint.length():
			result = "%s hover name is not short plain text" % label
			break
	_cleanup()
	return result


func _box_of(click: Clickable, index: int) -> AABB:
	var shape := click.get_child(index) as CollisionShape3D
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return AABB(shape.position - size * 0.5, size)


func test_mast_boxes_cover_the_tower_and_dish_but_not_empty_air() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var click := landmarks.get_node("RelayMast/HoverHint") as Clickable
	var result: String = ""
	if click.get_child_count() != 2:
		_cleanup()
		return "The mast hover should be a tower box and a dish box"
	var tower: AABB = _box_of(click, 0)
	var dish: AABB = _box_of(click, 1)
	var half: float = SatelliteRelay.TOWER_HALF_M
	if not tower.is_equal_approx(AABB(Vector3(-half, 0.0, -half), Vector3(half * 2.0, SatelliteRelay.TOP_M, half * 2.0))):
		result = "The tower box is not the tower: %s" % tower
	elif not dish.has_point(SatelliteRelay.DISH_AT) or not dish.encloses(AABB(SatelliteRelay.DISH_AT - Vector3.ONE * SatelliteRelay.DISH_HALF_M, Vector3.ONE * SatelliteRelay.DISH_HALF_M * 2.0)):
		result = "The dish box does not hold the dish: %s" % dish
	elif tower.size.x * tower.size.z * tower.size.y + dish.get_volume() > 200.0:
		result = "The mast hover boxes fill too much empty air"
	_cleanup()
	return result


func test_arch_box_matches_the_hill_dressing_rock() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var arch := landmarks.get_node("ArchHill") as Node3D
	var click := arch.get_node("HoverHint") as Clickable
	var box: AABB = _box_of(click, 0)
	var cell: Vector2i = RelayArchLandmarks.arch_cell()
	var half: Vector2 = HillDressing.rock_half_m(cell)
	var empty: Dictionary[Vector2i, int] = {}
	var base: float = HillDressing.lowest_under(Vector2(cell), half, empty) - HillDressing.SINK_M
	var result: String = ""
	if not is_equal_approx(box.size.x, half.x * 2.0) or not is_equal_approx(box.size.z, half.y * 2.0):
		result = "The arch box is not the rock's size"
	elif not is_equal_approx(box.size.y, HillDressing.ROCK_SIZE_M[HillDressing.Rock.ARCH].y):
		result = "The arch box is not the rock's height"
	elif not is_equal_approx(arch.position.y + box.position.y, base) or not box.get_center().x == 0.0:
		result = "The arch box does not stand on the rock's base (%s vs %s)" % [arch.position.y + box.position.y, base]
	_cleanup()
	return result


func test_pieces_sit_on_the_natural_ground_and_add_no_blocking_collision() -> String:
	var empty: Dictionary[Vector2i, int] = {}
	var before: Array[float] = _ground_samples()
	var landmarks: RelayArchLandmarks = _built()
	var group := landmarks.get_node("Landmarks") as LandmarkDressing
	var result: String = ""
	if group.get_child_count() != RelayArchLandmarks.CLUTTER.size():
		result = "Expected only the clutter in the group, found %d pieces" % group.get_child_count()
	for piece: Node3D in group.get_children():
		var at := Vector2(piece.position.x, piece.position.z)
		if not is_equal_approx(piece.position.y, Terrain.height(at, empty, true)):
			result = "%s is off the natural ground" % piece.name
	for object: CollisionObject3D in landmarks.find_children("*", "CollisionObject3D", true, false):
		if not object is Clickable or object.collision_layer != 8 or object.collision_mask != 0:
			result = "A landmark piece has a collider outside the hover layer"
	if not landmarks.find_children("*", "Light3D", true, false).is_empty():
		result = "The landmarks contain lights"
	if before != _ground_samples():
		result = "Building the landmarks changed the ground height"
	_cleanup()
	return result


func _ground_samples() -> Array[float]:
	var empty: Dictionary[Vector2i, int] = {}
	var out: Array[float] = []
	for at: Vector2 in [Terrain.RELAY, RelayArchLandmarks.arch_at(), RelayArchLandmarks.clutter_at(0), RelayArchLandmarks.clutter_at(4)]:
		out.append(Terrain.height(at, empty))
		out.append(Terrain.height(at, empty, true))
	return out


func test_dug_ground_hides_only_the_clutter_over_it() -> String:
	var at: Vector2 = RelayArchLandmarks.clutter_at(3)
	var dug: Dictionary[Vector2i, int] = {Terrain.cell_at(at): 1}
	var landmarks: RelayArchLandmarks = _built(dug)
	var slab := landmarks.get_node("Landmarks/" + RelayArchLandmarks.clutter_label(3)) as Node3D
	var result: String = ""
	if slab.visible:
		result = "Dug ground should hide the clutter piece over it"
	elif not _hover_stands(landmarks):
		result = "Dug clutter ground should not touch the mast or arch hover"
	var empty: Dictionary[Vector2i, int] = {}
	landmarks.settle(empty)
	if not slab.visible:
		result = "The piece did not come back when the dig was filled"
	# A dig under the mast or the arch leaves their hover names: the mast and rock stay.
	var under: Dictionary[Vector2i, int] = {Terrain.cell_at(Terrain.RELAY): 1, Terrain.cell_at(RelayArchLandmarks.arch_at()): 1}
	landmarks.build(under)
	if not _hover_stands(landmarks):
		result = "A dig under the mast or arch should leave their hover names"
	_cleanup()
	return result


func _hover_stands(landmarks: RelayArchLandmarks) -> bool:
	for label: String in ["RelayMast", "ArchHill"]:
		var piece := landmarks.get_node(label) as Node3D
		var click := piece.get_node("HoverHint") as Clickable
		if not piece.visible or not click.enabled:
			return false
	return true


func test_the_arch_hover_follows_the_rock_when_dug() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var arch := landmarks.get_node("ArchHill") as Node3D
	var shape := arch.get_node("HoverHint").get_child(0) as CollisionShape3D
	var dug: Dictionary[Vector2i, int] = {}
	for z: int in range(0, 7):
		for x: int in range(60, 67):
			dug[Vector2i(x, z)] = 3
	landmarks.settle(dug)
	var base: float = HillDressing.lowest_under(RelayArchLandmarks.arch_at(), RelayArchLandmarks.arch_half(), dug) - HillDressing.SINK_M
	var stands: bool = is_equal_approx(arch.position.y + shape.position.y - RelayArchLandmarks.arch_height_m() * 0.5, base)
	_cleanup()
	return "" if stands else "The arch hover did not follow the rock's base after a dig"


func test_stone_covers_only_the_clutter_and_a_rebuild_keeps_the_cover() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var slab := landmarks.get_node("Landmarks/" + RelayArchLandmarks.clutter_label(3)) as Node3D
	var stone: Dictionary[Vector2i, int] = {Terrain.cell_at(RelayArchLandmarks.clutter_at(3)): 1,
		Terrain.cell_at(Terrain.RELAY): 1}
	var result: String = ""
	landmarks.cover(stone)
	if slab.visible or not _hover_stands(landmarks):
		result = "Stone should hide the clutter piece under it and leave the hover names"
	landmarks.build({})
	var again := landmarks.get_node("Landmarks/" + RelayArchLandmarks.clutter_label(3)) as Node3D
	if again.visible:
		result = "A rebuild dropped the stone cover"
	var none: Dictionary[Vector2i, int] = {}
	landmarks.cover(none)
	if not again.visible:
		result = "The piece did not come back when the stone was cleared"
	_cleanup()
	return result


func test_footprints_keep_roads_pads_and_signs_clear() -> String:
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	var lines: Array[Array] = BiomeData.road_lines()
	var lane_m: float = 3.0 + BigScatter.ROVER_HALF_M
	for label: String in feet:
		var foot: Rect2 = feet[label]
		# Sample the whole footprint, edges and inside.
		var steps: int = 4
		for iz: int in steps + 1:
			for ix: int in steps + 1:
				var at: Vector2 = foot.position + foot.size * Vector2(ix, iz) / float(steps)
				var cell: Vector2i = Terrain.cell_at(at)
				if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
					return "%s touches a road, pad or sign at %s" % [label, at]
				if BiomeData._gap_to(at, lines) < lane_m:
					return "%s is within the 6 m lane strip of a road at %s" % [label, at]
		for post: Dictionary in ExitSignposts.signs():
			if foot.grow(1.0).has_point(post["at"]):
				return "%s is on a signpost" % label
	# The mast stands at the end of the relay road; its footprint is the tower's only.
	if Terrain.RELAY.length() <= Terrain.RELAY_LEVEL_M or feet["RelayMast"].size.x > 2.0 * SatelliteRelay.TOWER_HALF_M + 0.01:
		return "The mast footprint is not the tower's"
	return ""


func test_clutter_is_off_rocks_plants_and_the_wash() -> String:
	var plants: Array[HillDressing.Placed] = HillDressing.plants()
	for i: int in RelayArchLandmarks.CLUTTER.size():
		var at: Vector2 = RelayArchLandmarks.clutter_at(i)
		var half: Vector2 = RelayArchLandmarks.clutter_half(i)
		for rock: Vector2i in HillDressing.ROCKS:
			var gap: Vector2 = (at - Vector2(rock)).abs() - HillDressing.rock_half_m(rock) - half
			if gap.x < 0.5 and gap.y < 0.5:
				return "%s touches the rock at %s" % [RelayArchLandmarks.clutter_label(i), rock]
		for plant: HillDressing.Placed in plants:
			var near: Vector2 = (at - Vector2(plant.at.x, plant.at.z)).abs() - half
			if near.x < plant.half_m() and near.y < plant.half_m():
				return "%s is on a plant" % RelayArchLandmarks.clutter_label(i)
		if at.y + half.y > 6.5:
			return "%s reaches into the wash" % RelayArchLandmarks.clutter_label(i)
	return ""


func test_the_route_checks_still_pass_with_the_landmarks_standing() -> String:
	var landmarks: RelayArchLandmarks = _built()
	var context: Dictionary = LayoutSweep.lane_context()
	var fixed: Dictionary[Vector2i, String] = context["fixed"]
	var blocked: Dictionary[Vector2i, String] = fixed.duplicate()
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	var group := landmarks.get_node("Landmarks") as LandmarkDressing
	if group.get_child_count() != RelayArchLandmarks.CLUTTER.size():
		_cleanup()
		return "The built pieces do not match the footprints"
	for label: String in feet:
		LayoutSweep._box(blocked, feet[label].get_center(), feet[label].size * 0.5, label)
	context["fixed"] = blocked
	var problem: String = ""
	for world_seed: int in SEEDS:
		var result: Dictionary = LayoutSweep.lane_result(world_seed, context)
		problem = str(result["problem"])
		if not problem.is_empty():
			break
	_cleanup()
	return problem


func test_placement_is_the_same_under_every_world_seed() -> String:
	var saved: int = GameState.world_seed
	var first: Array = []
	var problem: String = ""
	for world_seed: int in SEEDS:
		GameState.set_world_seed(world_seed)
		var landmarks: RelayArchLandmarks = _built()
		var layout: Array = [RelayArchLandmarks.landmark_footprints()]
		for piece: Node3D in landmarks.get_node("Landmarks").get_children():
			var click := piece.get_node_or_null("HoverHint") as Clickable
			layout.append([piece.name, piece.transform, click.hint if click != null else ""])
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
	if left.size() != RelayArchLandmarks.CLUTTER.size() or var_to_bytes(left) != var_to_bytes(right):
		return "Two builds gave different landmark pieces"
	return ""
