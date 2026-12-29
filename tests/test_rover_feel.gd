extends RefCounted
## The tractor's feel: smoothed, speed-aware steering and a body lean that is only a look.


func _rover() -> RoverController:
	var rover := RoverController.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	return rover


func _done(rover: RoverController, problem: String) -> String:
	rover.get_parent().remove_child(rover)
	rover.free()
	return problem


func _degrees(q: Quaternion) -> Vector3:
	var e: Vector3 = Basis(q).get_euler()
	return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))


func test_the_first_frame_away_from_the_origin_stands_level() -> String:
	var rover: RoverController = _rover()
	rover.global_position = Vector3(120.0, 0.0, -80.0)
	var first: Quaternion = rover._lean(1.0 / 60.0)
	# Next frame parked: no speed, no surge.
	var second: Quaternion = rover._lean(1.0 / 60.0)
	if not first.is_equal_approx(Quaternion.IDENTITY):
		return _done(rover, "The first frame must stand level, got %s" % _degrees(first))
	if not second.is_equal_approx(Quaternion.IDENTITY):
		return _done(rover, "A parked rover after spawning far out must not pitch, got %s" % _degrees(second))
	return _done(rover, "")


func test_a_teleport_resets_the_lean_instead_of_spiking_it() -> String:
	var rover: RoverController = _rover()
	var dt: float = 1.0 / 60.0
	rover._lean(dt)
	# Speed up hard so it pitches back.
	for i: int in 30:
		rover.global_position += -rover.global_basis.z * 0.1 * (i + 1) * dt * 10.0
		rover._lean(dt)
	rover.global_position += Vector3(40.0, 0.0, 0.0)
	var jumped: Quaternion = rover._lean(dt)
	var after: Quaternion = rover._lean(dt)
	if not jumped.is_equal_approx(Quaternion.IDENTITY):
		return _done(rover, "A teleport must drop the lean, got %s" % _degrees(jumped))
	if not after.is_equal_approx(Quaternion.IDENTITY):
		return _done(rover, "Standing still after a teleport must not pitch, got %s" % _degrees(after))
	return _done(rover, "")


func test_a_zero_delta_frame_keeps_the_lean_and_adds_no_surge() -> String:
	var rover: RoverController = _rover()
	var dt: float = 1.0 / 60.0
	rover._lean(dt)
	for i: int in 20:
		rover.global_position += -rover.global_basis.z * 5.0 * dt
		rover._lean(dt)
	var before: Quaternion = rover._lean(0.0)
	rover.global_position += -rover.global_basis.z * 5.0 * dt
	var steady: Vector3 = _degrees(rover._lean(dt))
	if not before.is_finite():
		return _done(rover, "A zero-delta frame must not give NaN")
	# Cruising at a steady 5 m/s: almost no pitch on the next frame.
	if absf(steady.x) > 1.0:
		return _done(rover, "A zero-delta frame made a fake surge: pitch %.2f" % steady.x)
	return _done(rover, "")


func test_the_lean_rolls_into_a_turn_within_its_limit_and_leaves_the_body_alone() -> String:
	var rover: RoverController = _rover()
	var dt: float = 1.0 / 60.0
	rover._lean(dt)
	var lean := Vector3.ZERO
	# 7 m/s, turning left fast.
	for i: int in 120:
		rover.rotate_y(1.5 * dt)
		rover.global_position += -rover.global_basis.z * 7.0 * dt
		var pose: Transform3D = rover.global_transform
		lean = _degrees(rover._lean(dt))
		if not rover.global_transform.is_equal_approx(pose):
			return _done(rover, "The lean must not move the rover itself")
	if absf(lean.z) < 1.0:
		return _done(rover, "A hard turn must roll the body, got %.2f deg" % lean.z)
	if absf(lean.z) > rover.lean_max_deg + 0.01 or absf(lean.x) > rover.lean_max_deg + 0.01:
		return _done(rover, "The lean must stay within %.1f deg, got %s" % [rover.lean_max_deg, lean])
	return _done(rover, "")


func test_steering_eases_toward_the_wheel_and_tightens_less_at_speed() -> String:
	var rover: RoverController = _rover()
	rover.steering = DriftingSensor.new()  # no drift: other tests leave some in GameState's
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = true  # a guest's driving wears nothing
	rover._applied_steer = 1.0
	rover._drive(0.05)
	var eased: float = rover._steer_now
	# Full wheel at top speed: the yaw is the reduced lock's, not the full lock's.
	rover._steer_now = 1.0
	rover._applied_throttle = 1.0
	rover._speed_mps = rover.max_speed_mps
	var dt: float = 0.001
	var yaw0: float = rover.global_rotation.y
	rover._drive(dt)
	var turned: float = absf(angle_difference(yaw0, rover.global_rotation.y))
	FarmCommands.guest = guest
	var v: float = rover._speed_mps
	var full: float = v / rover.wheelbase_m * tan(deg_to_rad(rover.max_steer_deg)) * dt
	var reduced: float = v / rover.wheelbase_m * tan(deg_to_rad(rover.max_steer_deg * rover.top_speed_steer)) * dt
	if not is_equal_approx(eased, rover.steer_rate_per_s * 0.05):
		return _done(rover, "One 50 ms frame must turn the wheel %.2f, got %.2f" % [rover.steer_rate_per_s * 0.05, eased])
	if absf(turned - reduced) > 0.05 * reduced or turned >= full:
		return _done(rover, "At top speed the lock must shrink: turned %.5f, expected %.5f (full lock %.5f)" % [turned, reduced, full])
	return _done(rover, "")


func test_only_the_driver_gets_the_service_hint_once_per_drive() -> String:
	var rover := _rover()
	rover.keep_parked_on_exit = true
	var conditions: Dictionary = GameState.rover_condition
	var out: Dictionary = CoopWalkers.out
	var riding: Dictionary = CoopWalkers.riding
	var blocked := RoverController.input_blocked
	var peer := GameState.rover_id_for("player_2")
	GameState.rover_condition = {GameState.ROVER: MechRules.WARN_AT - 1.0, peer: 0.0}
	CoopWalkers.out = {}
	CoopWalkers.riding = {}
	RoverController.input_blocked = false
	var heard: Array[String] = []
	rover.service_due.connect(func(line: String) -> void: heard.append(line))
	rover.set_rover_id(peer)
	Input.action_press(&"rover_forward")
	rover._physics_process(0.016)
	rover.set_rover_id(GameState.ROVER)
	CoopWalkers.riding[GameState.local_player_id] = peer
	rover._physics_process(0.016)
	var quiet := heard.is_empty()
	CoopWalkers.riding.clear()
	rover._physics_process(0.016)
	var first := heard == [RoverController.SERVICE_HINT]
	rover._physics_process(0.016)
	CoopWalkers.out[GameState.local_player_id] = [0.0, 0.0, 0.0, 0.0, 0.0]
	rover._physics_process(0.016)
	var once := heard.size() == 1
	CoopWalkers.out.clear()
	rover._physics_process(0.016)
	Input.action_release(&"rover_forward")
	RoverController.input_blocked = blocked
	CoopWalkers.riding = riding
	CoopWalkers.out = out
	GameState.rover_condition = conditions
	if not quiet or not first or not once or heard != [RoverController.SERVICE_HINT, RoverController.SERVICE_HINT]:
		return _done(rover, "Only the driver should hear the service hint once per drive: %s." % [heard])
	return _done(rover, "")


func test_service_hint_starts_over_on_a_new_rover_or_farm() -> String:
	var rover := _rover()
	rover.keep_parked_on_exit = true
	var conditions: Dictionary = GameState.rover_condition
	var heard: Array[String] = []
	rover.service_due.connect(func(line: String) -> void: heard.append(line))
	GameState.rover_condition = {rover.rover_id: MechRules.WARN_AT}
	rover._hint_service(false, true)
	GameState.rover_condition[rover.rover_id] = 0.0
	rover._zone = GameState.TUNNELS_ZONE
	rover._hint_service(false, true)
	rover._zone = ""
	rover._hint_service(false, false)
	var quiet := heard.is_empty()
	rover._hint_service(false, true)
	rover._show_place()
	rover._hint_service(false, true)
	var same_drive := heard.size()
	GameState.farm_loaded.emit()
	rover.set_rover_id(GameState.ROVER)
	rover._hint_service(false, true)
	var reloaded := heard.size()
	rover.set_rover_id(GameState.rover_id_for("player_2"))
	rover.set_rover_id(GameState.ROVER)
	rover._hint_service(false, true)
	GameState.rover_condition = conditions
	if not quiet or same_drive != 1:
		return _done(rover, "Only setting off in a worn farm tractor should prompt for service.")
	if reloaded != 2 or heard.size() != 3:
		return _done(rover, "Loading the same rover id or switching rovers should start a new drive.")
	return _done(rover, "")


func test_guest_drives_a_worn_tractor_slower_with_a_gentle_hands_off_wobble() -> String:
	var rover := _rover()
	rover.steering = DriftingSensor.new()
	rover.rover_id = GameState.rover_id_for("player_2")
	rover.keep_parked_on_exit = true
	var fuel: Dictionary = GameState.rover_fuel
	GameState.rover_fuel = {}
	var conditions: Dictionary = GameState.rover_condition
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	GameState.rover_condition = {rover.rover_id: MechRules.WARN_AT}
	rover._applied_throttle = 1.0
	rover._uplink_clock = 0.5
	rover._drive(1.0)
	var normal := rover.speed_mps()
	var straight := rover.rotation.y
	GameState.rover_condition[rover.rover_id] = 0.0
	rover._drive(0.1)
	var worn := rover.speed_mps()
	var first := rover.rotation.y
	rover._uplink_clock = 1.5
	rover._drive(0.1)
	var back := rover.rotation.y
	rover._applied_steer = 0.001
	rover._drive(0.1)
	var turned := rover.rotation.y
	# The host follows the guest's reported speed and heading as they are.
	FarmCommands.guest = false
	var poses: Dictionary = CoopRovers._poses
	var drivers: Dictionary = CoopRovers._drivers
	var now := Time.get_ticks_msec()
	CoopRovers._poses = {rover.rover_id: [[20.0, 0.0, 0.0, first, worn, true], now]}
	CoopRovers._drivers = {rover.rover_id: ["player_2", now + 1000]}
	rover._set_following(true)
	rover._follow(0.1)
	var matched := is_equal_approx(rover.speed_mps(), worn) and is_equal_approx(rover.rotation.y, first)
	CoopRovers._poses = poses
	CoopRovers._drivers = drivers
	GameState.rover_fuel = fuel
	GameState.rover_condition = conditions
	FarmCommands.guest = guest
	if not matched:
		return _done(rover, "Following the guest changed the reported speed or turn.")
	if not is_equal_approx(normal, rover.max_speed_mps) or not is_zero_approx(straight):
		return _done(rover, "Driving changed at the service line.")
	if worn < normal * 0.88 or worn >= normal:
		return _done(rover, "A worn guest tractor should still drive just a little slower.")
	if is_zero_approx(first) or absf(first) > deg_to_rad(0.5) or not is_zero_approx(back) or turned <= back:
		return _done(rover, "The wobble should alternate gently and yield to even a small turn.")
	return _done(rover, "")
