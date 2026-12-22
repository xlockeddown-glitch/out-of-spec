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
