extends "res://tests/coop_net.gd"

const Passenger := preload("res://scripts/walker/tractor_passenger.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Motion := preload("res://tests/test_walker_motion.gd")
const CREW: Array[String] = ["player_1", "player_2", "player_3", "player_4"]


func test_crew_keeps_places_on_every_screen() -> String:
	var server: Node = _host()
	var host: Node = Walkers.new()
	host.start(server, server.commands.state, null)
	_guest(server)
	_guest(server)
	host.riding = {CREW[1]: GameState.ROVER, CREW[2]: GameState.ROVER}
	var second: int = host.seat_index(CREW[2])
	# Subscribe before joining so the guest sees the initial crew message.
	var client: Node = _session()
	var late: Node = Walkers.new()
	late.start(client, client.commands.state, null)
	client.join(LOCAL, server.port())
	var problem: String = ""
	if not _until(func() -> bool: return late.riding == host.riding):
		problem = "Late guest missed the crew."
	host.riding[CREW[3]] = GameState.ROVER
	host._broadcast_crew()
	var third: int = host.seat_index(CREW[3])
	if not _until(func() -> bool: return late.riding == host.riding):
		problem = "Missing the third passenger."
	if second == third or host.seat_index(CREW[1]) in [second, third]:
		problem = "Two riders share one seat."
	host.leave_riding(CREW[1])
	if not _until(func() -> bool: return late.riding == host.riding):
		problem = "Guest missed the first hop off."
	for screen: Node in [host, late]:
		if screen.seat_index(CREW[2]) != second or screen.seat_index(CREW[3]) != third:
			problem = "The first hop off moved a friend or the late guest disagreed."
	host.free()
	late.free()
	return _finish(problem)


func test_seat_lifetime_and_triangle_budget() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var before: Array[String] = CoopSession.players
	CoopSession.players = CREW.duplicate()
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var walkers: FarmWalkers = _stage(stage)
	var rover: RoverController = walkers.rover
	await tree.physics_frame
	await tree.physics_frame
	var problem: String = ""
	if stage.find_child("JumpSeat", true, false) != null:
		problem = "The empty tractor shows a seat."
	for who: String in CREW.slice(1):
		CoopWalkers.riding[who] = rover.rover_id
	await tree.physics_frame
	await tree.physics_frame
	walkers._process(0.016)
	if walkers._riders.size() != 3:
		problem = "Missing riders."
	for rider: Passenger in walkers._riders.values():
		var triangles: int = 0
		for part: MeshInstance3D in rider.seat.find_children("*", "MeshInstance3D", true, false):
			triangles += part.mesh.get_faces().size() / 3
		if triangles == 0 or triangles > 600:
			problem = "Seat has %d triangles." % triangles
	GameState.farm_loaded.emit()
	await tree.process_frame
	await tree.process_frame
	if not walkers._riders.is_empty() or stage.find_child("JumpSeat", true, false) != null:
		problem = "The old crew survived a load."
	stage.free()
	CoopSession.players = before
	CoopWalkers.forget()
	return problem


## A ride can start and end between two physics steps. The seat takes the walker's picture,
## so the walker must go with it and a whole new one must step off.
func test_ride_shorter_than_a_step_leaves_a_whole_walker() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var me: String = GameState.local_player_id
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var walkers: FarmWalkers = _stage(stage)
	walkers.set_process(false)
	walkers.set_physics_process(false)
	CoopWalkers.out[me] = [3.0, 0.0, 3.0, 0.0, 0.0]
	walkers._physics_process(0.016)
	var first: Node3D = walkers._own
	var problem: String = "" if first != null else "Nobody stands on the farm."
	CoopWalkers.riding[me] = walkers.rover.rover_id
	walkers._process(0.016)
	if not walkers._riders.has(me):
		problem = "The frame did not seat the player."
	elif walkers.camera.target != walkers._riders[me]:
		problem = "The view did not go to the seat."
	CoopWalkers.riding.erase(me)
	walkers._process(0.016)
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(first):
		problem = "The old walker stayed behind."
	else:
		walkers._physics_process(0.016)
		if walkers._own == null or not is_instance_valid(walkers._own.model):
			problem = "The walker who stepped off has no picture."
		elif walkers.camera.target != walkers._own:
			problem = "The view did not return to the walker."
	stage.free()
	CoopWalkers.forget()
	return problem


var _boxes: Dictionary = {}


func _bounds(frame: Node3D, part: MeshInstance3D) -> AABB:
	return (frame.global_transform.affine_inverse() * part.global_transform) * part.get_aabb()


## Like _bounds, for cloth that bends with the body. It is measured once for each rider.
func _worn(frame: Node3D, part: MeshInstance3D, rider: Passenger) -> AABB:
	if not part.mesh is ArrayMesh or not HeroCoat.moves(part.mesh):
		return _bounds(frame, part)
	if not _boxes.has(part):
		_boxes[part] = Motion.new().box_of(part, rider)
	return (frame.global_transform.affine_inverse() * part.global_transform) * (_boxes[part] as AABB)


func _rests(on: AABB, above: AABB) -> bool:
	var center: Vector3 = above.get_center()
	center.y = on.get_center().y
	return absf(above.position.y - on.end.y) < 0.02 and on.has_point(center)


## The body sinks into the soft cushion, never through it, with its hips above the top.
static func hips_on(chair: Node3D, rider: Passenger) -> String:
	var to_chair: Transform3D = chair.global_transform.affine_inverse()
	var pad := chair.get_node("Cushion") as MeshInstance3D
	var cushion: AABB = to_chair * pad.global_transform * pad.get_aabb()
	var torso: MeshInstance3D = rider._hero.torso
	var hip: AABB = to_chair * torso.global_transform * torso.get_aabb()
	var middle: Vector3 = hip.get_center()
	middle.y = cushion.get_center().y
	if hip.position.y > cushion.end.y + 0.02 or hip.position.y < cushion.position.y + 0.02 or not cushion.has_point(middle):
		return "Hips off cushion: %s vs %s." % [cushion, hip]
	for thigh: Node3D in rider._hero.thighs:
		if (to_chair * thigh.global_position).y < cushion.end.y - 0.02:
			return "Hips inside the cushion."
	return ""


func _contacts(rider: Passenger) -> String:
	rider._hero.settle()
	var chair: Node3D = rider.seat
	var hips: String = hips_on(chair, rider)
	if hips != "":
		return hips
	var step: AABB = _bounds(chair, chair.get_node("Tread"))
	for foot: Node3D in rider._hero.feet:
		var sole: AABB = _bounds(chair, foot.get_child(0))
		if not _rests(step, sole) or sole.position.z < step.position.z - 0.01 or sole.end.z > step.end.z + 0.01:
			return "Boot off the step: %s vs %s." % [sole, step]
	var bar: AABB = _bounds(chair, chair.get_node("Grip"))
	for hand: Node3D in rider._hands:
		var palm: Vector3 = chair.to_local(hand.global_position)
		var grip := Vector3(clampf(palm.x, bar.position.x, bar.end.x), bar.get_center().y, bar.get_center().z)
		if palm.distance_to(grip) > 0.035:
			return "Glove %.3f m off the grip." % palm.distance_to(grip)
	if rider._name_tag == null or rider._name_tag.global_position.y <= rider._head.global_position.y + 0.74:
		return "Name too low."
	return ""


func _fit(visual: ModelSlot, rider: Passenger, obstacles: Array[MeshInstance3D]) -> String:
	var issue: String = _contacts(rider)
	if issue != "":
		return issue
	var body := visual._model.find_child("body", true, false) as MeshInstance3D
	var attached: bool = false
	var back: AABB = _bounds(visual, rider.seat.get_node("Pad"))
	for part: MeshInstance3D in rider.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or part.mesh == null:
			continue
		var box: AABB = _worn(visual, part, rider)
		if not rider.seat.is_ancestor_of(part) and box.intersects(back):
			return "%s cuts through the back." % part.name
		for other: MeshInstance3D in obstacles:
			if not box.intersects(_bounds(visual, other)):
				continue
			if rider._bracket.is_ancestor_of(part) and other == body:
				attached = true
			else:
				return "%s hits %s at %s." % [part.name, other.get_path(), box]
	return "" if attached else "Bracket falls short of the tractor."


func _variants(rover: RoverController, walkers: FarmWalkers) -> String:
	var visual := rover._visual as ModelSlot
	var count: int = 0
	for path: String in [visual.model_path, rover.wide_tread_model_path]:
		if not visual.swap_model(path):
			return "Missing tractor."
		for chassis: Dictionary in Loadout.parts_of(Loadout.CHASSIS):
			for power: Dictionary in Loadout.parts_of(Loadout.POWER):
				for wheels: Dictionary in Loadout.parts_of(Loadout.WHEELS):
					rover._look_parts = {Loadout.CHASSIS: chassis.id, Loadout.POWER: power.id, Loadout.WHEELS: wheels.id}
					rover._place_cargo()
					var extras: Node3D = Loadout.build_look(rover._look_parts)
					if extras != null:
						visual.add_child(extras)
					var obstacles: Array[MeshInstance3D] = []
					for root: Node3D in [visual._model, rover._rack_can, rover._drum, extras]:
						if root != null:
							obstacles.append_array(root.find_children("*", "MeshInstance3D", true, false))
					for tilt: Vector3 in [Vector3.ZERO, Vector3(0.25, 0, -0.2)]:
						visual.rotation = tilt
						visual.position.y = -tilt.x
						walkers._process(0.016)
						for who: String in CREW.slice(1):
							var rider: Passenger = walkers._riders[who]
							if not rider.global_basis.y.is_equal_approx(visual.global_basis.y):
								return "Rider ignored the slope."
							if not rider.global_position.is_equal_approx(CoopWalkers.rider_world_pos(who)):
								return "World position disagrees with the picture."
							var problem: String = _fit(visual, rider, obstacles)
							if problem != "":
								return "%s %s %s: %s" % [path, rover._look_parts, who, problem]
							count += 1
					if extras != null:
						extras.free()
	return "" if count >= 768 else "Missing tractor variants."


func test_contacts_and_clearance_on_level_and_tilted_tractors() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var before: Array[String] = CoopSession.players
	var cans: Dictionary = GameState.rover_cans
	var cargo: Dictionary = GameState.marmalade_state
	CoopSession.players = CREW.duplicate()
	GameState.rover_cans = {GameState.ROVER: 3.0}
	GameState.marmalade_state = {"drum_at": GameState.ROVER}
	GameState.ensure_player_rover(CREW[0])
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var walkers: FarmWalkers = _stage(stage)
	walkers.rover.rotation.y = 0.4
	for who: String in CREW.slice(1):
		CoopWalkers.riding[who] = GameState.ROVER
		walkers._coat_colors[who] = "teal"
		walkers._parts[who] = {Loadout.HEAD: &"sun_brim_hat", Loadout.LOWER: &"botanist_waders", Loadout.UPPER: &"calibration_lab_coat"}
	await tree.physics_frame
	await tree.physics_frame
	var problem: String = _variants(walkers.rover, walkers)
	stage.free()
	CoopWalkers.forget()
	GameState.marmalade_state = cargo
	GameState.rover_cans = cans
	CoopSession.players = before
	return problem


func _stage(stage: Node3D) -> FarmWalkers:
	var rover := RoverController.new()
	rover.satellite_relay = SatelliteRelay.new()
	stage.add_child(rover.satellite_relay)
	var visual := ModelSlot.new()
	visual.name = &"VisualRoot"
	visual.model_path = "res://assets/voxels/tractor.glb"
	visual.model_scale = 0.1
	rover.add_child(visual)
	stage.add_child(rover)
	rover.set_physics_process(false)
	var walkers := FarmWalkers.new()
	walkers.rover = rover
	walkers.camera = IsoCamera.new()
	stage.add_child(walkers.camera)
	stage.add_child(walkers)
	return walkers


func test_turn_and_bump_rest_when_paused_or_reduced() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	GameClock.paused = false
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var walkers: FarmWalkers = _stage(stage)
	var rider := Passenger.new()
	stage.add_child(rider)
	rider.set_name_tag("Passenger")
	rider.follow(walkers.rover, 0)
	await tree.physics_frame
	await tree.physics_frame
	rider._process(0.016)
	var rest: Transform3D = rider._upper.transform
	walkers.rover._lean_roll = -0.1
	walkers.rover._visual.position.y += 0.08
	rider.follow(walkers.rover, 0)
	rider._process(0.04)
	var moving: Transform3D = rider._upper.transform
	var problem: String = _contacts(rider)
	if moving.basis.y.x >= 0 or moving.basis.y.length() >= 1.0 or moving.basis.y.distance_to(Vector3.UP) > 0.04:
		problem = "The bend and bump should move the shoulders just a little."
	GameClock.paused = true
	rider._process(0.2)
	if rider._upper.transform != moving:
		problem = "Paused shoulders moved."
	GameClock.paused = false
	GameSettings.set_reduced_effects(true)
	walkers.rover._visual.position.y -= 0.1
	rider.follow(walkers.rover, 0)
	rider._process(0.04)
	if rider._upper.transform != rest:
		problem = "Reduced effects kept the turn or bounce."
	stage.free()
	GameSettings.set_reduced_effects(reduced)
	GameClock.paused = paused
	return problem


func test_board_and_land_beside_each_seat() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var before: Array[String] = CoopSession.players
	var local: String = GameState.local_player_id
	CoopSession.players = CREW.duplicate()
	var walkers: FarmWalkers = _stage(stage)
	var rover: RoverController = walkers.rover
	rover.rotation.y = 0.7
	await tree.physics_frame
	await tree.physics_frame
	var problem: String = ""
	for who: String in CREW.slice(1):
		GameState.local_player_id = who
		CoopWalkers.stand(who, rover.global_position + Vector3.LEFT * 3.0)
		walkers._physics_process(0.016)
		CoopWalkers.went_riding(rover.rover_id)
		walkers._physics_process(0.016)
		var rider: Passenger = walkers._riders[who]
		var spot: Vector3 = walkers.clear_spot(rover)
		var side: Vector3 = rover.to_local(spot)
		var seat: Vector3 = CoopWalkers.seat_offset(CoopWalkers.seat_index(who))
		if not spot.is_finite() or not is_equal_approx(spot.y, Terrain.height(Vector2(spot.x, spot.z), GameState.dug)):
			problem = "No ground beside the step."
		elif side.dot(Vector3(signf(seat.x), 0, 1 if seat.x == 0 else 0)) < 2.0:
			problem = "Wrong side of tractor."
		elif rider.visible or rider._standing == null or not rider._standing.global_position.is_equal_approx(spot):
			problem = "Boarding missed the ground beside the seat."
		CoopWalkers.out[CREW[0]] = [spot.x, spot.y, spot.z, 0.0, 0.0]
		if walkers.clear_spot(rover).distance_to(spot) < Walker.RADIUS_M:
			problem = "The occupied spot won."
		CoopWalkers.out.erase(CREW[0])
		rider._process(0.2)
		if not rider.visible or rider._standing != null or _contacts(rider) != "":
			problem = "The first seated frame must already be supported."
		CoopWalkers.went_hopped_off(spot.x, spot.z)
		walkers._physics_process(0.016)
		walkers._process(0.016)
		if not walkers._own.global_position.is_equal_approx(spot):
			problem = "Landed away from the step."
		CoopWalkers.went_in()
		walkers._physics_process(0.016)
	stage.free()
	GameState.local_player_id = local
	CoopSession.players = before
	CoopWalkers.forget()
	return problem
