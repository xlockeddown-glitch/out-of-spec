extends RefCounted
## Autopilot driving round Bram's bay, his fuel stand and the lab dome (slice 761): tick by tick,
## from every stop to every other, from off-centre in and by the bay and from the middle of a route,
## the tractor arrives, never touches a solid in the scene, and drives as far as leg_m() says.

const SCENE_PATH := "res://scenes/main_farm.tscn"
const SLACK_M: float = 0.5
const MAX_TICKS: int = 40000
## Parked tight in the bay and on its apron, off the middle line.
const BAY_STARTS: Array[Vector2] = [
	Vector2(16.0, -2.1), Vector2(16.0, -2.8), Vector2(15.0, -1.4), Vector2(17.0, -1.6), Vector2(15.2, -2.7),
	Vector2(19.0, -2.5), Vector2(19.0, -3.2), Vector2(20.0, -0.5), Vector2(18.4, -2.8), Vector2(17.8, -2.0),
	Vector2(22.0, -3.0), Vector2(15.1, -2.0),
]

var _plans: Array[PackedVector2Array] = []


## The solids as the scene has them: every box of the bay's frame, the fuel stand and the dome.
func _scene_plans() -> Array[PackedVector2Array]:
	if not _plans.is_empty():
		return _plans
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var world: Node3D = scene.get_node("WorldView/WorldViewport/World")
	# Everything the tractor's own layer meets round the bay, the stand and the dome.
	var shapes: Array[Node] = []
	for body: Node in world.find_children("*", "StaticBody3D", true, false):
		if (body as StaticBody3D).collision_layer & 1 == 0:
			continue
		for child: Node in body.get_children():
			var at: Vector3 = (child as Node3D).global_position if child is Node3D else Vector3.INF
			if child is CollisionShape3D and ((child as CollisionShape3D).shape is BoxShape3D or (child as CollisionShape3D).shape is CylinderShape3D) and at.x > 5.0 and at.x < 32.0 and at.z > -12.0 and at.z < 18.0:
				shapes.append(child)
	for node: Node in shapes:
		var shape: CollisionShape3D = node as CollisionShape3D
		var plan := PackedVector2Array()
		if shape.shape is BoxShape3D:
			var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at: Vector3 = shape.global_transform * Vector3(half.x * corner.x, 0.0, half.z * corner.y)
				plan.append(Vector2(at.x, at.z))
		else:
			var radius: float = (shape.shape as CylinderShape3D).radius
			for k: int in 32:
				plan.append(Vector2(shape.global_position.x, shape.global_position.z) + Vector2.from_angle(TAU * k / 32.0) * radius)
		_plans.append(plan)
	scene.free()
	return _plans


static func _area(plan: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in plan.size():
		sum += plan[i].cross(plan[(i + 1) % plan.size()])
	return absf(sum) * 0.5


## The tractor's footprint at `pose`.
static func _body(pose: Transform3D) -> PackedVector2Array:
	var across := Vector2(pose.basis.x.x, pose.basis.x.z).normalized() * Terrain.ROVER_HALF_WIDTH_M
	var along := Vector2(pose.basis.z.x, pose.basis.z.z).normalized() * Terrain.ROVER_HALF_LENGTH_M
	var at := Vector2(pose.origin.x, pose.origin.z)
	return PackedVector2Array([at - across - along, at + across - along, at + across + along, at - across + along])


func _touches(pose: Transform3D) -> bool:
	if pose.origin.x < 8.0 or pose.origin.x > 30.0 or pose.origin.z < -11.0 or pose.origin.z > 16.0:
		return false
	var body: PackedVector2Array = _body(pose)
	for plan: PackedVector2Array in _scene_plans():
		if not Geometry2D.intersect_polygons(body, plan).is_empty():
			return true
	return false


## Drives `from` to `goal` the way GameState.step_autopilot does, a `delta_s` at a time, up to
## `metres` of it if given. Returns { "problem", "metres", "pose" }.
func _drive(from: Vector3, goal: Vector3, delta_s: float, metres: float = INF) -> Dictionary:
	var pose := Transform3D(Basis.IDENTITY, from)
	var driven: float = 0.0
	for tick: int in MAX_TICKS:
		var aim: Vector3 = RoverAutopilot.waypoint(pose.origin, goal)
		var step: Dictionary = RoverAutopilot.step_toward(pose, aim, delta_s)
		var next: Transform3D = step["transform"]
		var run: float = pose.origin.distance_to(next.origin)
		# Along the run the heading is the new one, so look at every quarter metre of it.
		for k: int in range(1, int(ceilf(run / 0.25)) + 1):
			var between := Transform3D(next.basis, pose.origin.lerp(next.origin, minf(1.0, k * 0.25 / run)))
			if _touches(between):
				return {"problem": "touches a solid at %s heading for %s" % [between.origin, aim], "metres": driven, "pose": pose}
		driven += run
		pose = next
		if step["arrived"] and aim.x == goal.x and aim.z == goal.z:
			return {"problem": "", "metres": driven, "pose": pose}
		if driven >= metres:
			return {"problem": "", "metres": driven, "pose": pose}
	return {"problem": "never arrives, at %s after %d ticks" % [pose.origin, MAX_TICKS], "metres": driven, "pose": pose}


func _stop(id: String) -> Vector3:
	return RoverAutopilot.stop_position(id)


## Whether a tractor parked at `from`, nose along the farm's z, is clear of every solid.
func _free(from: Vector3) -> bool:
	return not _touches(Transform3D(Basis.IDENTITY, from))


func _check(from: Vector3, goal: Vector3, delta_s: float) -> String:
	var run: Dictionary = _drive(from, goal, delta_s)
	if run.problem != "":
		return "From %s to %s (%s s a tick): %s" % [from, goal, delta_s, run.problem]
	var said: float = RoverAutopilot.leg_m(from, goal)
	if absf(run.metres - said) > SLACK_M:
		return "From %s to %s (%s s a tick) it drives %.2f m and leg_m says %.2f m" % [from, goal, delta_s, run.metres, said]
	return ""


func test_the_hulls_hold_every_solid_in_the_scene() -> String:
	var hulls: Array[PackedVector2Array] = RoverAutopilot.solid_outlines()
	if hulls.size() != RoverAutopilot.SOLID_BOXES.size() + 1 + TownFronts.rows().size():  # the shop fronts since slice 1268
		return "Expected an outline for every solid"
	for plan: PackedVector2Array in _scene_plans():
		var left: Array[PackedVector2Array] = [plan]
		for hull: PackedVector2Array in hulls:
			var next: Array[PackedVector2Array] = []
			for piece: PackedVector2Array in left:
				next.append_array(Geometry2D.clip_polygons(piece, hull))
			left = next
		for piece: PackedVector2Array in left:
			if _area(piece) > 0.001:
				return "A solid in the scene sticks out of the autopilot's outlines at %s" % [piece]
	return ""


## On some farms the gnat shelf stands at its other place (GlowGnats.shelf). Tractors go round it there.
func test_tractors_go_round_the_shelf_at_its_other_place() -> String:
	if RoverAutopilot.SHELF_AT != GameState.Gnats.TREE:
		return "The autopilot has the shelf at %s" % RoverAutopilot.SHELF_AT
	var farm: Node = GameState.get_script().new()
	farm.build_registry()
	farm.set_world_seed(44)
	var other: Vector2 = GameState.Gnats.OTHER_TREE
	var id: String = farm.rover_for(farm.HOST_PLAYER_ID)
	farm.park_rover(id, Transform3D(Basis.IDENTITY, Vector3(other.x, 0.0, other.y + 5.0)))
	farm.rover_routes[id] = { "stops": ["crop_fields", "bram_bay"], "index": 0 }
	farm.step_autopilot(0.01)
	var out: String = "" if RoverAutopilot._shelf == other else "Driving does not ask where the shelf is. "
	RoverAutopilot.keep_off_shelf(other)
	var plan: PackedVector2Array = RoverAutopilot._outline(other, Vector2(0.675, 0.37), -PI * 0.25, 0.0)
	var held: Array[PackedVector2Array] = _scene_plans().duplicate()
	_plans = held.filter(func(solid: PackedVector2Array) -> bool: return not Geometry2D.is_point_in_polygon(GameState.Gnats.TREE, solid))
	_plans.append(plan)
	var starts: Array[Vector3] = [Vector3(other.x - 2.0, 0.0, other.y + 4.0), Vector3(other.x - 5.0, 0.0, other.y)]
	for stop: String in RoverAutopilot.stop_ids():
		starts.append(_stop(stop))
	for from: Vector3 in starts:
		for stop: String in RoverAutopilot.stop_ids():
			if out == "" and from != _stop(stop):
				out = _check(from, _stop(stop), 0.1)
	if out == "":
		out = _check(Vector3(11.8, 0.0, -1.5), Vector3(11.8, 0.0, 7.0), 0.1)
	_plans = held
	RoverAutopilot.keep_off_shelf(RoverAutopilot.SHELF_AT)
	farm.free()
	return out


func test_a_wall_across_the_approach_stops_the_route() -> String:
	var farm := preload("res://scripts/autoload/GameState.gd").new()
	farm.build_registry()
	farm.set_world_seed(7)
	var guest := FarmCommands.guest
	var clock := GameClock.elapsed_days
	FarmCommands.guest = false
	GameClock.elapsed_days = 0.25
	var rid := GameState.ROVER
	var start := Transform3D(Basis.IDENTITY, Vector3(-38.0, 0.05, -66.0))
	farm.park_rover(rid, start)
	var problem := farm.set_rover_route(rid, ["relay_dish", "crop_fields"], GameState.HOST_PLAYER_ID)
	if problem == "":
		# A single step would land beyond the wall. Only the side of the tractor hits it.
		var cell := Vector2i(-22, -33)
		farm.stone_pieces[cell] = StonePieces.WALL
		farm.step_autopilot(2.0)
		if farm.parked_rover_transform(rid) != start or not farm.rover_routes.has(rid) or farm.rover_charge(rid) != 1.0:
			problem = "The tractor should wait at the wall without using power."
		farm.step_autopilot(farm.ROUTE_WAIT_S - 2.0)
		if farm.rover_routes.has(rid) or farm.parked_rover_transform(rid) != start:
			problem = "A wall left in place should stop the route."
		farm.stone_pieces[cell] = StonePieces.CHANNEL
		farm.stone_pieces[cell + Vector2i.LEFT] = StonePieces.PAD
		if farm.set_rover_route(rid, ["relay_dish", "crop_fields"], GameState.HOST_PLAYER_ID) != "":
			problem = "Could not restart the route."
		farm.step_autopilot(2.0)
		if not is_equal_approx(farm.parked_rover_transform(rid).origin.x, -46.0):
			problem = "A channel and pad should let the tractor through."
	farm.free()
	GameClock.elapsed_days = clock
	FarmCommands.guest = guest
	return problem


func test_autopilot_can_leave_a_wall_from_the_side_or_after_a_stop() -> String:
	var farm := preload("res://scripts/autoload/GameState.gd").new()
	farm.build_registry()
	farm.set_world_seed(7)
	var guest := FarmCommands.guest
	var clock := GameClock.elapsed_days
	FarmCommands.guest = false
	GameClock.elapsed_days = 0.25
	var rid := GameState.ROVER
	# The wall runs from x = -62 to -60. Park parallel, 0.9 m off its west face.
	farm.stone_pieces[Vector2i(-31, -34)] = StonePieces.WALL
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, Vector3(-62.9, 0.05, -66.0)))
	var problem := farm.set_rover_route(rid, ["relay_dish", "crop_fields"], GameState.HOST_PLAYER_ID)
	if problem == "":
		farm.step_autopilot(0.25)
		if not is_equal_approx(farm.parked_rover_transform(rid).origin.x, -63.9):
			problem = "The tractor could not turn away from the wall beside it."
		# Approach the east face head on, stop with 1.25 m left, then turn back diagonally.
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, Vector3(-57.75, 0.05, -66.0)))
		farm.step_autopilot(0.25)
		farm.step_autopilot(0.25)
		var stopped := farm.parked_rover_transform(rid).origin
		if not is_equal_approx(stopped.x, -58.75):
			problem = "The tractor should stop just short of the wall."
		elif farm.set_rover_route(rid, ["crop_fields", "relay_dish"], GameState.HOST_PLAYER_ID) != "":
			problem = "Could not reroute after the stop."
		else:
			farm.step_autopilot(0.25)
			var moved := farm.parked_rover_transform(rid).origin
			if moved.x <= stopped.x or moved.z <= stopped.z:
				problem = "The rear corner caught on the wall after the stop."
	farm.free()
	GameClock.elapsed_days = clock
	FarmCommands.guest = guest
	return problem


func test_a_shallow_turn_away_from_a_wall_clears_the_near_face() -> String:
	var walls: Dictionary[Vector2i, int] = {Vector2i(-31, -34): StonePieces.WALL}
	var at := Vector2(-62.9, -67.4)
	var next := at + Vector2.DOWN.rotated(deg_to_rad(10.0))
	if Structures.blocks_route(at, next, {}, walls) or RoverAutopilot.crosses_wall(at, next, walls):
		return "The tractor should be able to turn away from the west face."
	return ""


func test_an_overlapping_tractor_can_leave_but_not_go_deeper() -> String:
	var walls: Dictionary[Vector2i, int] = {Vector2i.ZERO: StonePieces.WALL}
	var at := Vector2(-0.5, 1.0)
	if RoverAutopilot.crosses_wall(at, at + Vector2.LEFT * 0.1, walls):
		return "A tractor partly in a wall should be able to leave."
	if not RoverAutopilot.crosses_wall(at, at + Vector2.RIGHT * 0.1, walls):
		return "A tractor partly in a wall should not go deeper."
	return ""


func test_a_diagonal_step_checks_the_treads_but_leaves_room_beside_them() -> String:
	var walls: Dictionary[Vector2i, int] = {Vector2i(2, 4): StonePieces.WALL}
	var goal := Vector2(10, 10)
	if RoverAutopilot.crosses_wall(Vector2.ZERO, goal, walls):
		return "The wall is beside the diagonal run."
	walls[Vector2i(2, 3)] = StonePieces.WALL
	if not RoverAutopilot.crosses_wall(Vector2.ZERO, goal, walls):
		return "The tread would clip the wall corner."
	return ""


func test_every_stop_to_every_other() -> String:
	var ids: Array[String] = RoverAutopilot.stop_ids()
	for delta_s: float in [1.0 / 60.0, 0.25, 6.0]:
		for from_id: String in ids:
			for to_id: String in ids:
				if from_id == to_id:
					continue
				var problem: String = _check(_stop(from_id), _stop(to_id), delta_s)
				if problem != "":
					return "%s -> %s: %s" % [from_id, to_id, problem]
	return ""


func test_parked_in_and_by_the_bay_comes_out_east_and_goes_in_straight() -> String:
	var bay: Vector3 = _stop("bram_bay")
	for spot: Vector2 in BAY_STARTS:
		var from := Vector3(spot.x, 0.05, spot.y)
		if not _free(from):
			return "The test start %s is itself inside a solid" % spot
		for id: String in RoverAutopilot.stop_ids():
			var problem: String = _check(from, _stop(id), 0.1)
			if problem != "":
				return problem
		var in_run: Dictionary = _drive(from, bay, 0.1)
		if absf(in_run.metres - from.distance_to(bay)) > 0.3 and spot.x < 18.0:
			return "From inside the bay at %s it should go straight in, not %.2f m" % [spot, in_run.metres]
		if spot.x >= RoverAutopilot.MOUTH.x - 0.5 and spot.x < RoverAutopilot.MOUTH.x + 3.0 and in_run.metres > from.distance_to(bay) + 3.0:
			return "From the apron at %s it should line up, not %.2f m" % [spot, in_run.metres]
	return ""


func test_from_the_middle_of_a_route() -> String:
	var ids: Array[String] = RoverAutopilot.stop_ids()
	for from_id: String in ids:
		for to_id: String in ids:
			if from_id == to_id:
				continue
			var from: Vector3 = _stop(from_id)
			var goal: Vector3 = _stop(to_id)
			var whole: float = RoverAutopilot.leg_m(from, goal)
			for share: float in [0.13, 0.37, 0.5, 0.71, 0.93]:
				var first: Dictionary = _drive(from, goal, 0.2, whole * share)
				if first.problem != "":
					return "%s -> %s: %s" % [from_id, to_id, first.problem]
				# The pose is all that is saved.
				var rest: String = _check(first.pose.origin, goal, 0.2)
				if rest != "":
					return "%s -> %s after %d%%: %s" % [from_id, to_id, share * 100, rest]
				var left: float = RoverAutopilot.leg_m(first.pose.origin, goal)
				if absf(first.metres + left - whole) > SLACK_M:
					return "%s -> %s after %d%% the rest is %.2f m, not %.2f m" % [from_id, to_id, share * 100, left, whole - first.metres]
	return ""


func test_from_anywhere_free_to_every_stop() -> String:
	var tried: int = 0
	for x: int in range(-12, 36, 3):
		for z: int in range(-14, 24, 3):
			for jitter: Vector2 in [Vector2(0.37, 0.21)]:
				var from := Vector3(x + jitter.x, 0.05, z + jitter.y)
				var well_clear: bool = true
				for hull: PackedVector2Array in RoverAutopilot.solid_outlines():
					for k: int in hull.size():
						var edge := Vector2(from.x, from.z)
						var inside: bool = Geometry2D.is_point_in_polygon(edge, Geometry2D.offset_polygon(hull, 1.6)[0])
						well_clear = well_clear and not inside
				if not well_clear:
					continue
				for id: String in RoverAutopilot.stop_ids():
					var problem: String = _check(from, _stop(id), 0.5)
					tried += 1
					if problem != "":
						return problem
	return "" if tried > 500 else "Only tried %d starts" % tried
