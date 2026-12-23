extends RefCounted
## Slice 494: the farm's robots stand where the farm camera sees them, on ground nothing else uses.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
## Behind Bram's bay, where the row used to be: hidden, so it shows that the look below can tell.
const OLD_SPOT := Vector3(15.5, 0.5, -5.2)
const SEEDS: int = 12
## The one building cell the robots' ground took: Bram's bay and a road lamp already had the rest.
const NEWLY_KEPT: Array[Vector2i] = [Vector2i(9, -4)]
const ROBOTS: int = 7


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _toward_camera() -> Vector3:
	var camera := IsoCamera.new()
	var way: Vector3 = Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0)).z.normalized()
	camera.free()
	return way


## The first drawn thing on the farm between this point and the camera, but for what is in `own`.
func _in_front_of(farm: Node, from: Vector3, own: Node = null) -> String:
	var way: Vector3 = _toward_camera()
	for node: Node in farm.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null or not piece.is_visible_in_tree() or (own != null and own.is_ancestor_of(piece)):
			continue
		var back: Transform3D = piece.global_transform.affine_inverse()
		var at: Vector3 = back * from
		var along: Vector3 = back.basis * way * 40.0
		if not piece.get_aabb().intersects_segment(at, at + along):
			continue
		var faces: TriangleMesh = piece.mesh.generate_triangle_mesh()
		if faces != null and not faces.intersect_segment(at, at + along).is_empty():
			return str(farm.get_path_to(piece))
	return ""


## The farm scene with ROBOTS robots, what `body` makes of it, and everything put back after.
func _on_the_farm(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameState.ensure_player_rover(GameState.local_player_id)
	GameState.robots.clear()
	GameState.structures.clear()
	for number: int in range(1, ROBOTS + 1):
		var id: String = "TR-%d" % number
		GameState.robots[id] = {"frame": "trellis", "name": id, "state": "assembling", "done_day": 999, "ordered_by": "player_1"}
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	await _tree().process_frame
	await _tree().process_frame
	var stand := farm.find_child("RobotStand", true, false) as RobotStand
	var problem: String = "The farm should show %d robots." % ROBOTS
	if stand != null and _units(stand).size() == ROBOTS:
		problem = body.call(farm, stand)
	farm.get_parent().remove_child(farm)
	farm.free()
	SaveGame.restore(held)
	GameClock.paused = paused
	Clickable.hovered = null
	return problem


func _units(stand: RobotStand) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child: Node in stand.get_children():
		if child.is_in_group(RobotStand.GROUP_ROBOT):
			out.append(child as Node3D)
	return out


func _on_kept_ground(unit: Node3D) -> bool:
	var place := Vector2(unit.global_position.x, unit.global_position.z)
	return RobotStand.FOOTPRINT.encloses(Rect2(place, Vector2.ZERO).grow(RobotStand.BODY_SIZE.x * 0.5))


func test_the_camera_sees_the_robots() -> String:
	return await _on_the_farm(_seen_problem)


func _seen_problem(farm: Node, stand: RobotStand) -> String:
	if _in_front_of(farm, OLD_SPOT) == "":
		return "Bram's bay should hide the old spot."
	var way: Vector3 = _toward_camera()
	var units: Array[Node3D] = _units(stand)
	for i: int in units.size():
		var unit: Node3D = units[i]
		var low: float = PropBounds.of(unit).position.y - unit.global_position.y
		if absf(low) > 0.05 or absf(unit.global_position.y) > 0.05:
			return "%s does not stand on the ground: %.2f m off." % [unit.name, low + unit.global_position.y]
		for other: int in i:
			if unit.position.distance_to(units[other].position) < RobotStand.BODY_SIZE.x:
				return "%s stands in %s." % [unit.name, units[other].name]
		if i >= RobotStand.PLACES.size():
			if RobotStand.FOOTPRINT.has_point(Vector2(unit.global_position.x, unit.global_position.z)):
				return "%s is one too many for the kept ground." % unit.name
			continue
		if not _on_kept_ground(unit):
			return "%s stands off the ground kept for it." % unit.name
		if unit.global_basis.z.normalized().dot(Vector3(way.x, 0.0, way.z).normalized()) < cos(deg_to_rad(30.0)):
			return "%s looks away from the camera." % unit.name
		# With five there, one robot may cover another's feet and belly, but not its face.
		for height: float in [0.4, 0.6, 0.8]:
			var over: String = _in_front_of(farm, unit.global_position + Vector3.UP * height, stand if height < 0.5 else unit)
			if over != "":
				return "%s hides %s from the camera." % [over, unit.name]
		if CuteLook.enabled():
			var eyes := unit.get_node_or_null("Eyes") as MeshInstance3D
			if eyes == null:
				return "%s has no eyes." % unit.name
			var over_eyes: String = _in_front_of(farm, eyes.global_transform * eyes.get_aabb().get_center(), unit)
			if over_eyes != "":
				return "%s hides the eyes of %s." % [over_eyes, unit.name]
	return ""


## An older save may have a building on the kept ground. It stays, and the robots keep to their old row.
func test_they_make_way_for_an_old_building() -> String:
	return await _on_the_farm(func(_farm: Node, stand: RobotStand) -> String:
		var cell: Vector2i = NEWLY_KEPT[0]
		var fence: Dictionary = {"kind": "fence", "rot": 0}
		GameState.structures[cell] = fence.duplicate()
		var loaded := RobotStand.new()  # As when the save is loaded.
		stand.get_parent().add_child(loaded)
		loaded.position = stand.position
		GameState.structures_changed.emit()
		for each: RobotStand in [loaded, stand]:
			var row: Array[Node3D] = _units(each)
			for i: int in row.size():
				if RobotStand.FOOTPRINT.has_point(Vector2(row[i].global_position.x, row[i].global_position.z)):
					return "%s stands in the building." % row[i].name
			if absf(row[0].global_position.x - OLD_SPOT.x) > 3.0 or absf(row[0].global_position.z - OLD_SPOT.z) > 0.5:
				return "The row should be behind the bay again, not at %s." % row[0].global_position
		if GameState.structures.get(cell) != fence:
			return "The building should be left as it was."
		GameState.structures.erase(cell)
		GameState.structures_changed.emit()
		for i: int in RobotStand.PLACES.size():
			if not _on_kept_ground(_units(stand)[i]):
				return "With the building gone they should come back."
		return ""
	)


func test_nothing_else_uses_their_ground() -> String:
	var ground: Rect2 = RobotStand.FOOTPRINT
	for cell: Vector2i in RobotStand.ground_cells():
		if BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or CoffeeTruck.on_lane(cell) \
				or BiomeMarkers.is_pad_cell(cell) or GameState.PLOT.has_point(cell):
			return "Cell %s is a road, a plaza, a pad, the plot or the truck's way." % cell
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			var next: Dictionary = points[(i + 1) % points.size()]
			if points[i].zone == "farm" and next.zone == "farm" and NpcDetours.hits_any(points[i].at, next.at, [ground.grow(0.5)] as Array[Rect2]):
				return "%s walks through the robots." % id
	for world: int in SEEDS:
		for solid: Rect2 in Structures.fixed_solids(world):
			if ground.intersects(solid):
				return "World %d has something solid on the robots' ground: %s" % [world, solid]
		for prop: Dictionary in SurfaceScatter.props(world) + BigScatter.props(world) + EnvScatter.permanent_props(world) + MapFillNear.layout(world):
			if ground.has_point(prop.at):
				return "World %d has %s on the robots' ground." % [world, prop]
	if CuteLook.enabled():
		for id: StringName in RoadLamps.lamp_ids():
			for lamp: Vector2 in DrawnPosts.lamps(id):
				if ground.has_point(lamp):
					return "A lamp is drawn on the robots' ground."
	return ""


## The robots' own refusal comes after every other building's, so it names just the cells they took.
func test_the_ground_they_took_says_so() -> String:
	if RobotStand.KEPT_TEXT != "That ground is kept for the garden robots.":
		return "The refusal reads: %s" % RobotStand.KEPT_TEXT
	for world: int in SEEDS:
		var kept: Array[Vector2i] = []
		for x: int in range(4, 14):
			for z: int in range(-8, 2):
				var said: String = Structures.bare_ground_problem(Vector2i(x, z), world)
				if said == RobotStand.KEPT_TEXT:
					kept.append(Vector2i(x, z))
				elif said == "" and Vector2i(x, z) in RobotStand.ground_cells():
					return "World %d lets a player build on the robots at %s." % [world, Vector2i(x, z)]
		if kept != NEWLY_KEPT:
			return "World %d keeps %s for the robots, not %s." % [world, kept, NEWLY_KEPT]
	return ""
