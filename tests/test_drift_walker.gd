extends RefCounted
## The free-float walker (belt design section 4, slice 50): push-off speed, a straight
## drift with no pull, the catch rules (close enough, slow enough, no tunnelling), the
## tether's full steering and length, and a missed catch costing the set time. Pure
## rules plus the walker driven in a bare room; every node is freed.

const DT: float = 0.1


func _room() -> DriftWalker:
	var w := DriftWalker.new()
	w.holds = [Vector3.ZERO, Vector3(10, 0, 0), Vector3(0, 0, 10)] as Array[Vector3]
	w.hold_on(0)
	return w


func _run(w: DriftWalker, seconds: float, heading: Vector3 = Vector3.ZERO) -> void:
	for i: int in int(seconds / DT):
		w.tick(heading, DT)


func test_push_speed_runs_from_light_to_hard_and_clamps() -> String:
	var problems: Array[String] = []
	if not is_equal_approx(DriftMotion.push_speed(0.0), DriftMotion.PUSH_MIN_MPS):
		problems.append("A light push is the minimum.")
	if not is_equal_approx(DriftMotion.push_speed(1.0), DriftMotion.PUSH_MAX_MPS):
		problems.append("A hard push is the maximum.")
	if not is_equal_approx(DriftMotion.push_speed(9.0), DriftMotion.PUSH_MAX_MPS) \
			or not is_equal_approx(DriftMotion.push_speed(-9.0), DriftMotion.PUSH_MIN_MPS):
		problems.append("Charge clamps.")
	var v: Vector3 = DriftMotion.push_velocity(Vector3(0, 0, 5), 1.0)
	if not v.is_equal_approx(Vector3(0, 0, DriftMotion.PUSH_MAX_MPS)):
		problems.append("The push goes along the direction at the push speed.")
	if DriftMotion.push_velocity(Vector3.ZERO, 1.0) != Vector3.ZERO:
		problems.append("No direction, no push.")
	return "\n".join(problems)


func test_drift_is_straight_and_never_slows() -> String:
	var vel := Vector3(2, 1, 0)
	var pos := Vector3.ZERO
	for i: int in 50:
		pos = DriftMotion.drift_position(pos, vel, DT)
	if not pos.is_equal_approx(vel * 5.0):
		return "A drift of 5 s goes velocity times 5 s: no pull, no drag."
	return ""


func test_catch_needs_reach_and_a_slow_enough_pass() -> String:
	var problems: Array[String] = []
	var hold := Vector3(5, 0, 0)
	if not DriftMotion.catches(Vector3(4, 0.5, 0), Vector3(4.8, 0.5, 0), 2.0, hold):
		problems.append("Within the radius and slow: caught.")
	if DriftMotion.catches(Vector3(4, 2.0, 0), Vector3(6, 2.0, 0), 2.0, hold):
		problems.append("A pass wider than the radius is missed.")
	if DriftMotion.catches(Vector3(4, 0, 0), Vector3(6, 0, 0), DriftMotion.CATCH_MAX_MPS + 0.1, hold):
		problems.append("Too fast slips through.")
	if not DriftMotion.catches(Vector3(4, 0, 0), Vector3(6, 0, 0), DriftMotion.CATCH_MAX_MPS, hold):
		problems.append("Exactly the top catch speed still holds.")
	# A tick that steps clean over the handhold still catches it (no tunnelling).
	if not DriftMotion.catches(Vector3(0, 0, 0), Vector3(10, 0, 0), 2.0, hold):
		problems.append("The path is tested, not just the end of the tick.")
	var holds: Array[Vector3] = [Vector3(50, 0, 0), hold]
	if DriftMotion.catch_index(Vector3(4, 0, 0), Vector3(5.2, 0, 0), 2.0, holds) != 1:
		problems.append("The index of the handhold caught.")
	if DriftMotion.catch_index(Vector3(4, 0, 0), Vector3(5.2, 0, 0), 2.0, holds, 1) != -1:
		problems.append("A skipped handhold is not caught.")
	return "\n".join(problems)


func test_missed_when_nothing_is_ahead_or_the_room_is_left() -> String:
	var problems: Array[String] = []
	var holds: Array[Vector3] = [Vector3.ZERO, Vector3(10, 0, 0)]
	if DriftMotion.is_missed(Vector3(2, 0, 0), Vector3(1, 0, 0), holds, 0):
		problems.append("A handhold still ahead is not a miss.")
	if not DriftMotion.is_missed(Vector3(12, 0, 0), Vector3(1, 0, 0), holds, 0):
		problems.append("Past the last handhold, moving away: a miss.")
	if not DriftMotion.is_missed(Vector3(2, 0, 0), Vector3(-1, 0, 0), holds, 0):
		problems.append("Heading away from the only other handhold: a miss.")
	if not DriftMotion.is_missed(Vector3(DriftMotion.DRIFT_LIMIT_M + 1.0, 0, 0), Vector3(1, 0, 0), [Vector3(100, 0, 0)] as Array[Vector3]):
		problems.append("Past the room's limit: a miss.")
	return "\n".join(problems)


func test_miss_cost_is_the_set_time_and_longer_on_a_long_coast() -> String:
	var problems: Array[String] = []
	if DriftMotion.miss_cost_min(1) != 15 or DriftMotion.miss_cost_min(3) != 15:
		problems.append("A miss costs 15 game min on a short claim.")
	if DriftMotion.miss_cost_min(4) != 30 or DriftMotion.miss_cost_min(6) != 30:
		problems.append("A miss costs 30 game min at depth 4 and below.")
	return "\n".join(problems)


func test_tether_steers_fully_and_is_clamped_to_its_length() -> String:
	var problems: Array[String] = []
	if not DriftMotion.tether_velocity(Vector3(0, 0, -1)).is_equal_approx(Vector3(0, 0, -DriftMotion.TETHER_MPS)):
		problems.append("Full heading gives the tether speed.")
	if DriftMotion.tether_velocity(Vector3(0, 0, -5)).length() > DriftMotion.TETHER_MPS + 0.001:
		problems.append("A heading longer than 1 is limited.")
	if DriftMotion.tether_velocity(Vector3.ZERO) != Vector3.ZERO:
		problems.append("No heading, no motion: the tether stops the drift.")
	var anchor := Vector3(1, 0, 1)
	var far: Vector3 = DriftMotion.tether_clamp(anchor + Vector3(100, 0, 0), anchor)
	if not is_equal_approx(far.distance_to(anchor), DriftMotion.TETHER_LEN_M):
		problems.append("The line holds the walker at its length.")
	var near := Vector3(3, 0, 1)
	if DriftMotion.tether_clamp(near, anchor) != near:
		problems.append("Within the length nothing changes.")
	return "\n".join(problems)


func test_push_to_a_handhold_is_caught_and_costs_nothing() -> String:
	var w: DriftWalker = _room()
	var caught: Array[int] = []
	w.caught.connect(func(i: int) -> void: caught.append(i))
	var problems: Array[String] = []
	if not w.push_off(Vector3(1, 0, 0), 0.0):
		problems.append("A held walker pushes off.")
	if w.mode != DriftWalker.Mode.DRIFTING:
		problems.append("Pushed off, it drifts.")
	_run(w, 10.0)
	if w.mode != DriftWalker.Mode.HELD or w.anchor != 1 or caught != [1]:
		problems.append("It catches the handhold ahead.")
	if not w.position.is_equal_approx(w.holds[1]):
		problems.append("Caught, it is placed on the handhold.")
	if w.time_lost_min != 0 or w.misses != 0:
		problems.append("A catch costs nothing.")
	w.free()
	return "\n".join(problems)


func test_a_drifting_walker_cannot_push_again_or_steer() -> String:
	var w: DriftWalker = _room()
	w.push_off(Vector3(1, 0, 0.2), 0.5)
	var v: Vector3 = w.velocity
	var problems: Array[String] = []
	if w.push_off(Vector3(1, 0, 0), 1.0):
		problems.append("Nothing to push on in the air.")
	w.tick(Vector3(1, 0, 0), DT)
	if not w.velocity.is_equal_approx(v):
		problems.append("The heading does nothing off the tether.")
	w.free()
	var held: DriftWalker = _room()
	if held.push_off(Vector3.ZERO):
		problems.append("A zero push is refused.")
	held.free()
	return "\n".join(problems)


func test_fast_push_slips_past_and_a_miss_costs_the_set_time() -> String:
	var w: DriftWalker = _room()
	var costs: Array[int] = []
	w.missed.connect(func(c: int) -> void: costs.append(c))
	w.push_off(Vector3(1, 0, 0), 1.0)
	_run(w, 6.0)
	var problems: Array[String] = []
	if w.mode != DriftWalker.Mode.TETHERED:
		problems.append("Slipping past puts the walker on the tether.")
	if costs != [15] or w.time_lost_min != 15 or w.misses != 1:
		problems.append("One miss, 15 game min, reported once.")
	if w.position.distance_to(w.holds[0]) > DriftMotion.TETHER_LEN_M + 0.001:
		problems.append("The tether holds the walker near its anchor.")
	w.free()
	return "\n".join(problems)


func test_a_push_into_nothing_is_refused_not_an_instant_miss() -> String:
	var w: DriftWalker = _room()
	var problems: Array[String] = []
	if w.push_off(Vector3(-1, 0, -1), 0.5):
		problems.append("Pushing away from every handhold is refused.")
	if w.mode != DriftWalker.Mode.HELD or w.time_lost_min != 0 or w.velocity != Vector3.ZERO:
		problems.append("A refused push leaves the walker held and costs nothing.")
	w.free()
	return "\n".join(problems)


func test_deep_claims_cost_more_per_miss() -> String:
	var w: DriftWalker = _room()
	w.depth = 5
	w.push_off(Vector3(1, 0, 0), 1.0)
	_run(w, 6.0)
	var ok: bool = w.mode == DriftWalker.Mode.TETHERED and w.time_lost_min == 30
	w.free()
	return "" if ok else "A miss costs 30 game min at depth 5."


func test_push_off_is_refused_unanchored_or_tethered() -> String:
	var problems: Array[String] = []
	var fresh := DriftWalker.new()
	fresh.holds = [Vector3.ZERO, Vector3(10, 0, 0)] as Array[Vector3]
	if fresh.push_off(Vector3(1, 0, 0)) or fresh.mode != DriftWalker.Mode.HELD:
		problems.append("No handhold held yet: no push.")
	fresh.hold_on(-1)
	fresh.hold_on(9)
	if fresh.anchor != -1:
		problems.append("hold_on ignores an index out of range.")
	fresh.tick(Vector3.ZERO, DT)
	fresh.free()
	var empty := DriftWalker.new()
	if empty.push_off(Vector3(1, 0, 0)):
		problems.append("No handholds at all: no push.")
	empty.free()
	var w: DriftWalker = _room()
	w.push_off(Vector3(1, 0, 0), 1.0)
	_run(w, 6.0)
	if w.mode != DriftWalker.Mode.TETHERED or w.push_off(Vector3(1, 0, 0), 0.5):
		problems.append("A tethered walker cannot push off.")
	w.free()
	return "\n".join(problems)


func test_catch_picks_the_nearest_along_the_path_and_handles_edges() -> String:
	var problems: Array[String] = []
	var holds: Array[Vector3] = [Vector3(8, 0, 0), Vector3(3, 0, 0)]
	if DriftMotion.catch_index(Vector3.ZERO, Vector3(10, 0, 0), 2.0, holds) != 1:
		problems.append("The nearer handhold wins even with the higher index.")
	var at := Vector3(2, 0, 0)
	if DriftMotion.segment_distance(at, at, Vector3(2, 0.5, 0)) != 0.5 or DriftMotion.segment_t(at, at, Vector3(9, 0, 0)) != 0.0:
		problems.append("A zero-length segment measures from its point.")
	if not DriftMotion.catches(at, at, 0.0, Vector3(2, 0.3, 0)) or DriftMotion.catches(at, at, 0.0, Vector3(2, 1.0, 0)):
		problems.append("A still walker catches only within reach.")
	var behind := Vector3(-5, 0, 0)
	if not is_equal_approx(DriftMotion.segment_distance(Vector3.ZERO, Vector3(4, 0, 0), behind), 5.0) \
			or DriftMotion.segment_t(Vector3.ZERO, Vector3(4, 0, 0), behind) != 0.0:
		problems.append("A handhold behind the start clamps to the start (t below 0).")
	if DriftMotion.catches(Vector3.ZERO, Vector3(4, 0, 0), 2.0, behind):
		problems.append("A handhold behind the start is not caught.")
	return "\n".join(problems)


func test_a_handhold_within_reach_but_behind_is_not_a_miss() -> String:
	if DriftMotion.is_missed(Vector3(1, 0, 0), Vector3(1, 0, 0), [Vector3(0.7, 0.2, 0)] as Array[Vector3]):
		return "A handhold behind but within reach is not a miss."
	if not DriftMotion.is_missed(Vector3(5, 0, 0), Vector3(1, 0, 0), [Vector3(0.3, 0, 0)] as Array[Vector3]):
		return "Behind and out of reach is a miss."
	return ""


func test_tether_reels_back_to_a_handhold_and_then_it_can_push_again() -> String:
	var w: DriftWalker = _room()
	w.push_off(Vector3(1, 0, 0), 1.0)
	_run(w, 6.0)
	var problems: Array[String] = []
	# Steer back at the anchor along x, at the tether's pace.
	var back: Vector3 = (w.holds[0] - w.position).normalized()
	_run(w, 20.0, back)
	# The line home runs through the far handhold too, which the tether catches first.
	if w.mode != DriftWalker.Mode.HELD:
		problems.append("Steering back to the handholds catches one.")
	if w.time_lost_min != 15:
		problems.append("Coming home costs no more than the miss.")
	if not w.push_off(Vector3(5, 0, 5) - w.position, 0.0):
		problems.append("Held again, it can push off toward a handhold.")
	w.free()
	return "\n".join(problems)


func test_a_second_miss_costs_again() -> String:
	var w: DriftWalker = _room()
	w.push_off(Vector3(1, 0, 0), 1.0)
	_run(w, 6.0)
	w.hold_on(0)
	w.push_off(Vector3(1, 0, 0), 1.0)
	_run(w, 6.0)
	var ok: bool = w.misses == 2 and w.time_lost_min == 30
	w.free()
	return "" if ok else "Each miss costs the set time on its own."


func test_a_miss_past_the_tether_length_pulls_the_walker_back_to_it() -> String:
	# The far handhold is 20 m out, so the miss fires past the 14 m tether and the clamp acts.
	var w := DriftWalker.new()
	w.holds = [Vector3.ZERO, Vector3(20, 0, 0)] as Array[Vector3]
	w.hold_on(0)
	var problems: Array[String] = []
	if not w.push_off(Vector3(1, 0, 0), 1.0):
		problems.append("A push toward the far handhold is allowed.")
	var seen: Array[float] = []
	w.missed.connect(func(_cost: int) -> void: seen.append(w.position.distance_to(w.holds[0])))
	var before: float = 0.0
	for i: int in int(8.0 / DT):
		before = w.position.distance_to(w.holds[0])
		w.tick(Vector3.ZERO, DT)
		if w.mode == DriftWalker.Mode.TETHERED:
			break
	if w.misses != 1 or seen.size() != 1:
		problems.append("One miss, reported once.")
	if before <= DriftMotion.TETHER_LEN_M:
		problems.append("The test must miss past the tether's length (it was %f m out)." % before)
	if not is_equal_approx(w.position.distance_to(w.holds[0]), DriftMotion.TETHER_LEN_M):
		problems.append("The tether pulls the walker back to its length, not %f m." % w.position.distance_to(w.holds[0]))
	w.free()
	return "\n".join(problems)


func test_leaving_the_drift_limit_is_a_miss_even_with_a_handhold_ahead() -> String:
	# A handhold far ahead keeps the drift "not missed" until the walker passes the limit.
	var w := DriftWalker.new()
	w.holds = [Vector3.ZERO, Vector3(100, 0, 50)] as Array[Vector3]
	w.hold_on(0)
	var problems: Array[String] = []
	if not w.push_off(Vector3(1, 0, 0), 0.0):
		problems.append("A push with a handhold ahead is allowed.")
	_run(w, 20.0)
	if w.mode != DriftWalker.Mode.DRIFTING or w.misses != 0:
		problems.append("Inside the limit, with a handhold ahead, the drift goes on.")
	_run(w, 10.0)
	if w.mode != DriftWalker.Mode.TETHERED or w.misses != 1:
		problems.append("Past %d m from the room's middle the drift is a miss." % int(DriftMotion.DRIFT_LIMIT_M))
	if not is_equal_approx(w.position.distance_to(w.holds[0]), DriftMotion.TETHER_LEN_M):
		problems.append("After the miss the tether holds the walker at its length.")
	w.free()
	return "\n".join(problems)
