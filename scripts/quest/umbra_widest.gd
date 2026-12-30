class_name UmbraWidest
extends RefCounted
## The Wrong Side of the Moon. Only the camp and the three readings go in the book.

const TURNS := 8
const FAR := 0
const NEAR := 1
const READS := 3
const CHORD := 37.8
const STAFF := Vector2(4, -4)
const HINTS: Array[String] = ["", "near", "mars_widest"]


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "widest/" + key, ""))


static func say(state: Dictionary) -> String:
	if not state.near_side:
		return line("tickets")
	if state.angles.size() < READS:
		return line("trip")
	var total := 0.0
	for angle: float in state.angles:
		total += angle
	return line("minutes").format({"mean": SP811.number(total / READS, 1)})


static func _guard(farm: Node, who: String) -> String:
	var why: String = UmbraMeters._guard(farm, who)
	if why == "" and farm._stack_hands_busy(who):
		return farm._hands_busy_reason(who, Time.get_ticks_msec())
	return why


static func tell(farm: Node, who: String, what: int, value: float, side: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not farm._walkers().on_farm(who):
		why = UmbraMeters.line("on_foot")
	if why == "":
		why = UmbraMeters.reach_problem(farm, who, UmbraQuests.spot(UmbraQuests.HESTER))
	if why != "":
		return UmbraQuests._reply(false, why)
	if what != UmbraQuests.question(farm):
		return UmbraQuests._reply(false, UmbraQuests.words("told" if farm.umbra_stage == "sided" else "closed"))
	var state: Dictionary = farm.umbra_state.duplicate(true)
	if what == UmbraQuests.GLOBE:
		if not UmbraCase._int_in(value, 0, TURNS - 1) or side not in [FAR, NEAR]:
			return UmbraQuests._reply(false, UmbraQuests.words("unknown"))
		# At zero Phobos is directly opposite the lamp.
		if value != 0.0 or side == FAR:
			return UmbraQuests._reply(false, line("far" if side == FAR else "turn"))
		state.near_side = true
		return UmbraQuests._write(farm, state, line("trip"))
	if not is_finite(value) or side != 0:
		return UmbraQuests._reply(false, UmbraQuests.words("unknown"))
	if UmbraQuests.waiting(state):
		return UmbraQuests._reply(false, UmbraQuests._wait(state))
	if GameClock.waits_within(UmbraCase.MAX_WAIT_DAYS):
		return UmbraQuests._reply(false, GameState.NO_TIME_TONIGHT)
	# Keep the calendar's signatures even when a different friend answers.
	var slip: String = UmbraCase.judge_dark_minutes(value)
	state.seen = HINTS.find(slip)
	if slip != "":
		state.wait_until = GameClock.elapsed_days + UmbraCase.MAX_WAIT_DAYS
		return UmbraQuests._write(farm, state, UmbraCase.hint(slip) + " " + UmbraQuests._wait(state), false)
	state.wait_until = 0.0
	state.stage = "sided"
	return UmbraQuests._write(farm, state, line("seats"))


static func at_staff(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(STAFF) <= WalkArea.REACH_M


static func measure(farm: Node, who: String, left: float, right: float, count: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return UmbraQuests._reply(false, why)
	var walkers: Node = farm._walkers()
	var poses: Dictionary = walkers.moon_poses(UmbraLedge.ROOM)
	if not walkers._is_in_moon_room(who, UmbraLedge.ROOM) or not poses.has(who) or not at_staff(walkers.spot(poses[who])) \
			or not UmbraRing.sample(farm.shuttle_trips.get(who), GameClock.elapsed_days).active:
		return UmbraQuests._reply(false, line("away"))
	if UmbraQuests.question(farm) != UmbraQuests.STAFF or count != farm.umbra_state.angles.size():
		return UmbraQuests._reply(false, UmbraQuests.words("closed"))
	if not is_finite(left) or not is_finite(right) or absf(left + CHORD / 2) > 1.0 or absf(right - CHORD / 2) > 1.0:
		return UmbraQuests._reply(false, line("align"))
	# Once lined up, the staff's two edges each read to half a degree.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([farm.world_seed, "umbra_staff", count])
	var state: Dictionary = farm.umbra_state.duplicate(true)
	state.angles.append((roundi(CHORD * 10) + rng.randi_range(-5, 5) - rng.randi_range(-5, 5)) / 10.0)
	return UmbraQuests._write(farm, state, line("home") if state.angles.size() == READS else "")
