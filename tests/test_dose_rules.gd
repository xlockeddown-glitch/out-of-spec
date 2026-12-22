extends "res://tests/coop_net.gd"
## Slice 57, dose and wear rules (docs/design/belt_and_outer_moons.md sections 5.4, 5.5, 7, 8): the
## depth rate table, the fold, pause and shelter reset, wear from the fold, and the saved,
## validated and synced `dose_state` (player id -> [dose, stamp]). Every number is a [PLACEHOLDER].

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const HOUR: float = 1.0 / 24.0


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func test_the_rate_table_falls_with_depth_and_is_zero_at_the_bottom() -> String:
	var last: float = INF
	for depth: int in range(1, DoseRules.DEEPEST + 1):
		var r: float = DoseRules.rate(depth)
		if r > last:
			return "Depth %d (%f) is not at most the one above (%f)." % [depth, r, last]
		if depth in [2, 3, 4, 5] and not (r > 0.0 and r < DoseRules.rate(1)):
			return "Depths 2 to 5 must be lower than the surface and above zero (depth %d)." % depth
		last = r
	if DoseRules.rate(DoseRules.DEEPEST) != 0.0 or DoseRules.rate(0) != 0.0 or DoseRules.rate(99) != 0.0:
		return "Depth 6, the hub and an unknown depth must add nothing."
	if DoseRules.rate(1, true) != 0.0:
		return "The shelter must add nothing."
	# About 2 game hours of surface work make a full reading.
	var surface: Dictionary = DoseRules.fold(DoseRules.fresh(0.0), 2.0 * HOUR, 1)
	return "" if _near(float(surface["state"][0]), DoseRules.LIMIT) else "Two hours on the surface read %f." % surface["state"][0]


func test_a_walk_across_depths_gives_the_same_dose_however_the_folds_are_split() -> String:
	var legs: Array = [[1, 0.010], [2, 0.020], [3, 0.015], [1, 0.004], [5, 0.030], [6, 0.050], [4, 0.012]]
	var start: float = 3.25
	# One fold per leg.
	var state: Array = DoseRules.fresh(start)
	var now: float = start
	for leg: Array in legs:
		now += float(leg[1])
		state = DoseRules.fold(state, now, int(leg[0]))["state"]
	# Every leg cut into 7 folds.
	var split: Array = DoseRules.fresh(start)
	var t: float = start
	var taken_sum: float = 0.0
	for leg: Array in legs:
		for i: int in 7:
			t += float(leg[1]) / 7.0
			var got: Dictionary = DoseRules.fold(split, t, int(leg[0]))
			split = got["state"]
			taken_sum += float(got["taken"])
	if not _near(float(state[0]), float(split[0])) or not _near(float(state[1]), float(split[1])):
		return "One fold per leg read %s but a finer split read %s." % [state, split]
	if not _near(taken_sum, float(split[0])):
		return "The doses taken (%f) do not add up to the dose (%f)." % [taken_sum, split[0]]
	# The dose is capped, and a cap does not change the answer either.
	var long_one: Array = DoseRules.fold(DoseRules.fresh(0.0), 1.0, 1)["state"]
	var long_two: Array = DoseRules.fold(DoseRules.fold(DoseRules.fresh(0.0), 0.5, 1)["state"], 1.0, 1)["state"]
	return "" if float(long_one[0]) == DoseRules.LIMIT and float(long_two[0]) == DoseRules.LIMIT else "The dose must stop at the limit."


func test_a_split_walk_that_crosses_the_limit_gives_the_same_capped_dose() -> String:
	# About 2.9 game hours at depths 1 and 2 read past the limit, so the cap is hit mid-walk.
	var legs: Array = [[2, 0.030], [1, 0.050], [2, 0.020], [1, 0.020]]
	var start: float = 1.5
	var state: Array = DoseRules.fresh(start)
	var now: float = start
	for leg: Array in legs:
		now += float(leg[1])
		state = DoseRules.fold(state, now, int(leg[0]))["state"]
	var split: Array = DoseRules.fresh(start)
	var t: float = start
	var taken_sum: float = 0.0
	for leg: Array in legs:
		for i: int in 5:
			t += float(leg[1]) / 5.0
			var got: Dictionary = DoseRules.fold(split, t, int(leg[0]))
			split = got["state"]
			taken_sum += float(got["taken"])
	if float(state[0]) != DoseRules.LIMIT or float(split[0]) != DoseRules.LIMIT:
		return "The walk must end at the limit: one fold per leg read %s, the split read %s." % [state, split]
	if not _near(float(state[1]), float(split[1])):
		return "The stamps differ: %s and %s." % [state, split]
	return "" if _near(taken_sum, DoseRules.LIMIT) else "The doses taken add up to %f, not the limit." % taken_sum

func test_a_fold_moves_the_stamp_and_a_clock_gone_backwards_adds_nothing() -> String:
	var folded: Dictionary = DoseRules.fold([10.0, 5.0], 5.001, 3)
	if not _near(float(folded["state"][1]), 5.001) or float(folded["taken"]) <= 0.0:
		return "The fold did not move the stamp and add dose: %s." % [folded]
	var back: Dictionary = DoseRules.fold([10.0, 5.0], 4.0, 1)
	if back["state"] != [10.0, 5.0] or float(back["taken"]) != 0.0:
		return "A clock gone backwards must add nothing and keep the stamp: %s." % [back]
	return ""


func test_depth_6_and_the_shelter_add_nothing() -> String:
	for depth: int in [6, 0]:
		var got: Dictionary = DoseRules.fold([20.0, 1.0], 9.0, depth)
		if got["state"][0] != 20.0 or float(got["taken"]) != 0.0 or not _near(float(got["state"][1]), 9.0):
			return "Depth %d added dose or lost the stamp: %s." % [depth, got]
	var inside: Dictionary = DoseRules.fold([20.0, 1.0], 9.0, 1, true)
	return "" if inside["state"][0] == 20.0 else "The shelter added dose."


func test_the_shelter_resets_the_dose() -> String:
	var reset: Array = DoseRules.shelter_reset(7.5)
	if reset != [0.0, 7.5]:
		return "The shelter must give zero dose stamped now: %s." % [reset]
	var after: Dictionary = DoseRules.fold(reset, 7.5 + HOUR, 1)
	return "" if float(after["state"][0]) > 0.0 else "Dose must build again after leaving the shelter."


func test_offline_time_is_never_dosed_at_a_depth_rate() -> String:
	# A guest drops at depth 1: what they took is folded, then days pass offline.
	var paused: Dictionary = DoseRules.pause([0.0, 2.0], 2.0 + HOUR, 1)
	var dose: float = float(paused["state"][0])
	if dose <= 0.0 or not _near(dose, DoseRules.rate(1) * HOUR):
		return "The pause must fold what was taken first: %f." % dose
	var back: Array = DoseRules.resume(paused["state"], 9.0)
	if not _near(float(back[0]), dose) or float(back[1]) != 9.0:
		return "Resume must add nothing for the time away: %s." % [back]
	# In the camp (depth 0) the reconnected guest takes nothing either.
	var camp: Dictionary = DoseRules.fold(back, 10.0, 0)
	if not _near(float(camp["state"][0]), dose):
		return "Dose must not build in the hub camp."
	return ""


func test_wear_comes_from_the_fold_and_a_shielded_bag_lowers_it() -> String:
	var got: Dictionary = DoseRules.fold(DoseRules.fresh(0.0), HOUR, 1)
	var bare: float = DoseRules.wear_from(float(got["taken"]))
	var bagged: float = DoseRules.wear_from(float(got["taken"]), DoseRules.SHIELDED_BAG_FACTOR)
	if bare <= 0.0 or not _near(bagged, bare * DoseRules.SHIELDED_BAG_FACTOR):
		return "Wear (%f, bagged %f) must be positive and scaled by the bag." % [bare, bagged]
	var depth_six: Dictionary = DoseRules.fold(DoseRules.fresh(0.0), 1.0, 6)
	if DoseRules.wear_from(float(depth_six["taken"])) != 0.0:
		return "No dose must mean no wear."
	# A full reading wears the same however it was split.
	var whole: float = DoseRules.wear_from(DoseRules.LIMIT)
	var halves: float = DoseRules.wear_from(DoseRules.LIMIT / 2.0) * 2.0
	return "" if _near(whole, halves) and DoseRules.wear_from(-5.0) == 0.0 else "Wear must be proportional to dose and never negative."


func test_the_validator_accepts_good_pairs_and_rejects_bad_ones() -> String:
	var good: Dictionary = { HOST: [12.5, 3.0], GUEST: [0, 4] }
	if DoseRules.dose_problem(good) != "" or DoseRules.dose_problem({}) != "":
		return "A good table was refused: %s." % DoseRules.dose_problem(good)
	var bad: Array = [
		"nope", { HOST: [-1.0, 3.0] }, { HOST: [1.0, -3.0] }, { HOST: [DoseRules.LIMIT + 1.0, 3.0] },
		{ HOST: [1.0] }, { HOST: [1.0, 2.0, 3.0] }, { HOST: 5.0 }, { HOST: ["a", 3.0] }, { HOST: [1.0, "later"] },
		{ HOST: [1.0, null] }, { HOST: [INF, 3.0] }, { HOST: [1.0, NAN] }, { HOST: [1.0, INF] }, { 7: [1.0, 3.0] },
	]
	for table: Variant in bad:
		if DoseRules.dose_problem(table) == "":
			return "A bad table was accepted: %s." % [table]
	return ""


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(570057)
	gs.local_player_id = HOST
	return gs


func test_dose_state_saves_loads_and_the_farm_refuses_a_bad_pair() -> String:
	var gs: GameStateScript = _farm()
	gs.dose_state = { HOST: [42.0, 5.5], GUEST: [0.0, 5.0] }
	var saved: Dictionary = gs.farm_to_dict()
	var problem: String = ""
	if saved.get("dose_state") != gs.dose_state:
		problem = "Saved dose_state is wrong: %s." % [saved.get("dose_state")]
	var loaded: GameStateScript = _farm()
	if problem == "" and (loaded.farm_from_dict(saved) != "" or loaded.dose_state != gs.dose_state):
		problem = "Save and load did not round-trip: %s." % [loaded.dose_state]
	if problem == "":
		for table: Variant in [{ HOST: [-3.0, 1.0] }, { HOST: [3.0, "x"] }, { HOST: [3.0] }, "junk", [1.0, 2.0]]:
			var junk: Dictionary = saved.duplicate(true)
			junk["dose_state"] = table
			if loaded.farm_dict_problem(junk) == "":
				problem = "A farm with the bad dose_state %s was accepted." % [table]
				break
	if problem == "":
		# An old save has no dose_state: it loads as empty, over whatever was there.
		var old: Dictionary = saved.duplicate(true)
		old.erase("dose_state")
		loaded.dose_state = { HOST: [9.0, 9.0] }
		if loaded.farm_from_dict(old) != "" or not loaded.dose_state.is_empty():
			problem = "An old save must load with an empty dose_state."
	if problem == "":
		# A new farm starts with none.
		loaded.dose_state = { HOST: [9.0, 9.0] }
		loaded.new_farm()
		if not loaded.dose_state.is_empty():
			problem = "A new farm must start with no dose."
	gs.free()
	loaded.free()
	return problem


func test_a_late_join_sends_the_dose_and_an_update_announces_it() -> String:
	var host: GameStateScript = _farm()
	host.dose_state = { HOST: [61.0, 4.25] }
	var bytes: PackedByteArray = FarmSync.capture(host)
	var guest: GameStateScript = _farm()
	var heard: Array[int] = [0]
	guest.dose_changed.connect(func() -> void: heard[0] += 1)
	var problem: String = ""
	FarmCommands.guest = true
	var joined: String = FarmSync.join(bytes, guest)
	if joined != "" or guest.dose_state != host.dose_state:
		problem = "A late join must carry the dose: '%s', %s." % [joined, guest.dose_state]
	if problem == "":
		host.dose_state = { HOST: [0.0, 5.0], GUEST: [7.0, 5.0] }
		heard[0] = 0
		var upd: String = FarmSync.update(FarmSync.capture(host), guest)
		if upd != "" or guest.dose_state != host.dose_state or heard[0] != 1:
			problem = "An update must change the dose and say so: '%s', heard %d." % [upd, heard[0]]
	FarmCommands.guest = false
	host.free()
	guest.free()
	return problem


func test_the_protocol_is_64() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


func test_taken_stops_at_the_cap_and_is_spent_reads_the_limit() -> String:
	var s1: Dictionary = DoseRules.fold([0.0, 0.0], 0.05, 1)
	var first: Array = s1["state"]
	if not _near(float(first[0]), 60.0) or not _near(float(s1["taken"]), 60.0):
		return "First leg should take 60: %s." % [s1]
	var s2: Dictionary = DoseRules.fold(first, 0.05 + 80.0 / DoseRules.rate(1), 1)
	if not _near(float(s2["taken"]), 40.0) or float(s2["state"][0]) != DoseRules.LIMIT:
		return "Across the cap taken must be 40: %s." % [s2]
	var s3: Dictionary = DoseRules.fold(s2["state"], 1.0, 1)
	if float(s3["taken"]) != 0.0:
		return "At the cap nothing more is taken: %s." % [s3]
	if DoseRules.is_spent(99.99) or not DoseRules.is_spent(DoseRules.LIMIT) or not DoseRules.is_spent(150.0) or DoseRules.is_spent(0.0):
		return "is_spent must be true from the limit up."
	return ""


func test_validator_boundaries() -> String:
	if DoseRules.dose_problem({ HOST: [DoseRules.LIMIT, 0.0] }) != "":
		return "Dose exactly at the limit with stamp 0.0 must be accepted."
	if DoseRules.dose_problem({ HOST: [0.0, 0.0] }) != "":
		return "Zero dose and stamp 0.0 must be accepted."
	if DoseRules.dose_problem({ HOST: [DoseRules.LIMIT + 0.001, 0.0] }) == "":
		return "Just over the limit must be refused."
	return ""


func test_non_finite_times_change_nothing_anywhere() -> String:
	var state: Array = [30.0, 5.0]
	for bad: float in [NAN, INF, -INF]:
		for depth: int in [0, 1, 6]:
			if DoseRules.reading(state, bad, depth) != 30.0:
				return "reading with %f at depth %d changed the dose." % [bad, depth]
			var got: Dictionary = DoseRules.fold(state, bad, depth)
			if got["state"] != [30.0, 5.0] or float(got["taken"]) != 0.0:
				return "fold with %f at depth %d changed the state: %s." % [bad, depth, got]
			var paused: Dictionary = DoseRules.pause(state, bad, depth)
			if paused["state"] != [30.0, 5.0] or float(paused["taken"]) != 0.0:
				return "pause with %f changed the state." % bad
		if DoseRules.resume(state, bad) != [30.0, 5.0]:
			return "resume with %f changed the state." % bad
		if DoseRules.fresh(bad) != [0.0, 0.0] or DoseRules.shelter_reset(bad) != [0.0, 0.0]:
			return "fresh and shelter_reset must turn %f into stamp 0." % bad
		if DoseRules.wear_from(bad) != 0.0 or DoseRules.wear_from(10.0, bad) != 0.0:
			return "wear_from must give nothing for %f." % bad
	if DoseRules.fresh(-4.0) != [0.0, 0.0] or DoseRules.shelter_reset(-1.0) != [0.0, 0.0]:
		return "A negative time must become 0."
	# A rate-0 depth with a huge stamp gap never reads as spent.
	if DoseRules.reading([10.0, 0.0], 1.0e300, 6) != 10.0:
		return "Depth 6 must add nothing however long."
	return ""


func test_resume_with_a_backwards_clock_keeps_the_stamp() -> String:
	var back: Array = DoseRules.resume([12.0, 8.0], 3.0)
	return "" if back == [12.0, 8.0] else "A backwards resume must keep the stamp: %s." % [back]
