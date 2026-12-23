extends RefCounted
## Slice 494: the farm's robots stand where the farm camera sees them, on ground nothing else uses.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
## Behind Bram's bay, where the row used to be: hidden, so it shows that the look below can tell.
const OLD_SPOT := Vector3(15.5, 0.5, -5.2)
const SEEDS: int = 12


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


func test_the_camera_sees_every_robot() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameState.ensure_player_rover(GameState.local_player_id)
	GameState.robots.clear()
	for number: int in range(1, 5):
		var id: String = "TR-%d" % number
		GameState.robots[id] = {"frame": "trellis", "name": id, "state": "assembling", "done_day": 999, "ordered_by": "player_1"}
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	await _tree().process_frame
	await _tree().process_frame
	var problem: String = _seen_problem(farm)
	farm.get_parent().remove_child(farm)
	farm.free()
	SaveGame.restore(held)
	GameClock.paused = paused
	Clickable.hovered = null
	return problem


func _seen_problem(farm: Node) -> String:
	var stand := farm.find_child("RobotStand", true, false) as RobotStand
	if stand == null or stand.get_child_count() != 4:
		return "The farm should show four robots."
	if _in_front_of(farm, OLD_SPOT) == "":
		return "Bram's bay should hide the old spot."
	var way: Vector3 = _toward_camera()
	for unit: Node3D in stand.get_children():
		for height: float in [0.4, 0.6, 0.8]:
			var over: String = _in_front_of(farm, unit.global_position + Vector3.UP * height, unit)
			if over != "":
				return "%s hides %s from the camera." % [over, unit.name]
		if unit.global_basis.z.normalized().dot(Vector3(way.x, 0.0, way.z).normalized()) < cos(deg_to_rad(30.0)):
			return "%s looks away from the camera." % unit.name
		var place := Vector2(unit.global_position.x, unit.global_position.z)
		if not RobotStand.FOOTPRINT.encloses(Rect2(place, Vector2.ZERO).grow(RobotStand.BODY_SIZE.x * 0.5)):
			return "%s stands off the ground kept for it." % unit.name
	return ""


func test_nothing_else_uses_their_ground() -> String:
	var ground: Rect2 = RobotStand.FOOTPRINT
	var low: Vector2i = Terrain.cell_at(ground.position)
	var high: Vector2i = Terrain.cell_at(ground.end)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or CoffeeTruck.on_lane(cell) \
					or BiomeMarkers.is_pad_cell(cell) or GameState.PLOT.has_point(cell):
				return "Cell %s is a road, a plaza, a pad, the plot or the truck's way." % cell
			if Structures.bare_ground_problem(cell, 0) == "":
				return "A player could build on the robots at %s." % cell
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
