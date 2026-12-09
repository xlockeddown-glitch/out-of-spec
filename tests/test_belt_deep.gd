extends "res://tests/coop_net.gd"
## Slice 55: belt depths 4 to 6, the long coast and the level gate (host-checked).

const HOST: String = GameState.HOST_PLAYER_ID
const BELT: String = BeltDepth.ZONE
const OTHER: String = "player_2"


func _with_claims(level: int, repaired: bool, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(717171)
	farm.lab_xp = farm.xp_for_level(level)
	if repaired:
		farm.lifts_repaired[BELT] = [BeltHazards.STATION_DEPTH]
	farm.shuttle_trips[HOST] = { "moon": BELT, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(HOST, BELT, 0)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _down_to(commands: Node, depth: int) -> String:
	for step: int in range(1, depth + 1):
		var problem: String = commands.execute(HOST, &"change_belt_depth", [step])
		if problem != "":
			return problem
	return ""


func test_the_gate_refuses_under_the_lab_level() -> String:
	return _with_claims(BeltDepth.DEEP_LAB_LEVEL - 1, true, func(farm: GameStateScript, commands: Node) -> String:
		var why: String = _down_to(commands, 4)
		if why != Shuttle.text("belt_deep_level") % SP811.integer(BeltDepth.DEEP_LAB_LEVEL):
			return "Level 77 must be refused at the hatch to claim 4: '%s'." % why
		if farm.depth_of(HOST) != 3:
			return "A refused move must leave the player at claim 3."
		return ""
	)


func test_the_gate_refuses_without_the_station() -> String:
	return _with_claims(BeltDepth.DEEP_LAB_LEVEL, false, func(farm: GameStateScript, commands: Node) -> String:
		if _down_to(commands, 4) != Shuttle.text("belt_deep_station") or farm.depth_of(HOST) != 3:
			return "Without the depth 3 station the host must refuse claim 4."
		return ""
	)


func test_the_gate_holds_for_a_guest_too() -> String:
	return _with_claims(BeltDepth.DEEP_LAB_LEVEL - 1, true, func(farm: GameStateScript, commands: Node) -> String:
		farm.shuttle_trips[OTHER] = { "moon": BELT, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
		farm._set_place(OTHER, BELT, 0)
		for step: int in range(1, 4):
			if commands.execute(OTHER, &"change_belt_depth", [step]) != "":
				return "A guest should reach claim %d." % step
		if commands.execute(OTHER, &"change_belt_depth", [4]) != Shuttle.text("belt_deep_level") % SP811.integer(BeltDepth.DEEP_LAB_LEVEL):
			return "The host must refuse a guest's step into claim 4 under the lab level."
		if farm.depth_of(OTHER) != 3:
			return "A refused guest stays at claim 3."
		return ""
	)


func test_the_gate_opens_with_both_and_the_way_up_is_never_shut() -> String:
	return _with_claims(BeltDepth.DEEP_LAB_LEVEL, true, func(farm: GameStateScript, commands: Node) -> String:
		var why: String = _down_to(commands, BeltDepth.MAX_DEPTH)
		if why != "" or farm.depth_of(HOST) != BeltDepth.MAX_DEPTH:
			return "Level 78 with the station should reach claim 6: '%s'." % why
		if commands.execute(HOST, &"change_belt_depth", [BeltDepth.MAX_DEPTH + 1]) == "":
			return "There is no claim 7."
		farm.lab_xp = farm.xp_for_level(1)
		if commands.execute(HOST, &"change_belt_depth", [5]) != "":
			return "A way up is never gated."
		return ""
	)


func test_the_gate_is_pure_and_never_touches_the_shallow_claims() -> String:
	for depth: int in range(1, BeltDepth.FIRST_DEEP):
		if BeltDepth.deep_gate_problem(depth, 1, false) != "":
			return "Claims above the deep belt are never gated."
	if BeltDepth.deep_gate_problem(4, 77, true) == "" or BeltDepth.deep_gate_problem(4, 78, false) == "":
		return "Both conditions are needed."
	if BeltDepth.deep_gate_problem(6, 78, true) != "":
		return "Level 78 with the station opens the deep belt."
	return ""


func test_long_coast_cost_with_and_without_the_anchor_line() -> String:
	return _with_claims(BeltDepth.DEEP_LAB_LEVEL, true, func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _down_to(commands, 4)
		if problem != "":
			return problem
		var before: float = GameClock.elapsed_days
		commands.execute(HOST, &"miss_belt_catch", [])
		var cost: float = (GameClock.elapsed_days - before) * 24.0 * 60.0
		if absf(cost - 30.0) > 0.01:
			return "A miss at claim 4 costs 30 game min, not %f." % cost
		farm._belt_miss_at.clear()
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": ["anchor_line"] }
		before = GameClock.elapsed_days
		commands.execute(HOST, &"miss_belt_catch", [])
		cost = (GameClock.elapsed_days - before) * 24.0 * 60.0
		if absf(cost - 15.0) > 0.01:
			return "The anchor line removes the extra cost: 15 game min, not %f." % cost
		return ""
	)


func test_the_worst_deep_gap_still_fits_the_tether() -> String:
	# Grips sway up to 2 m either side, so two neighbours can be 4 m apart across the run.
	if Vector2(4.0, float(7 + BeltDepth.MAX_DEPTH)).length() > DriftMotion.TETHER_LEN_M:
		return "The worst gap at the deepest claim must fit inside the tether."
	for depth: int in range(BeltDepth.FIRST_DEEP, BeltDepth.MAX_DEPTH + 1):
		for day: int in range(1, 30):
			var holds: Array[Vector3] = BeltDepth.layout(99 + day, depth, day)["holds"]
			for index: int in range(1, holds.size()):
				if holds[index - 1].distance_to(holds[index]) > DriftMotion.TETHER_LEN_M:
					return "Depth %d day %d has a gap longer than the tether." % [depth, day]
			if absf(holds[0].z + holds[holds.size() - 1].z) > 0.001:
				return "Depth %d's grips should be centred on the claim." % depth
	return ""


func test_depths_4_to_6_repeat_from_the_same_seed_and_reseed_daily() -> String:
	for depth: int in range(4, 7):
		var a: Dictionary = BeltDepth.layout(424242, depth, 5)
		if a.is_empty() or a != BeltDepth.layout(424242, depth, 5):
			return "Same seed, claim and day must give the same layout at depth %d." % depth
		if a["holds"] == BeltDepth.layout(424242, depth, 6)["holds"]:
			return "Depth %d should reseed at dawn." % depth
		var holds: Array[Vector3] = a["holds"]
		for index: int in range(1, holds.size()):
			if holds[index - 1].distance_to(holds[index]) > DriftMotion.TETHER_LEN_M:
				return "Depth %d has a gap longer than the tether." % depth
		for find: Dictionary in a["finds"]:
			if int(find["hold"]) >= holds.size():
				return "Depth %d has a find on a grip that is not there." % depth
	return ""


func test_deeper_claims_have_fewer_grips_longer_runs_and_richer_finds() -> String:
	var shallow: Dictionary = BeltDepth.layout(424242, 3, 5)
	var previous_run: float = 0.0
	var previous_pay: int = 0
	for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
		var layout: Dictionary = BeltDepth.layout(424242, depth, 5)
		var holds: Array[Vector3] = layout["holds"]
		var run: float = absf(holds[0].z - holds[holds.size() - 1].z)
		if run < previous_run:
			return "Depth %d has a shorter tether run than the claim above." % depth
		if BeltDepth.reward_credits(depth) <= previous_pay:
			return "Depth %d must pay more than the claim above." % depth
		if depth >= BeltDepth.FIRST_DEEP and holds.size() >= (shallow["holds"] as Array).size():
			return "Depth %d must have fewer grips than depth 3." % depth
		previous_run = run
		previous_pay = BeltDepth.reward_credits(depth)
	return ""


func test_validators_accept_depths_4_to_6_and_reject_7() -> String:
	var ids: Array = []
	for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
		ids.append(ZoneDepth.find_id(0, depth))
	if BeltDepth.taken_problem({ "day": 3, "ids": ids }) != "":
		return "Find ids from claims 4 to 6 must be accepted."
	if BeltDepth.taken_problem({ "day": 3, "ids": [ZoneDepth.find_id(0, 7)] }) == "":
		return "A find from claim 7 must be refused."
	if ZoneDepth.lifts_problem({ BELT: [3, 6] }) == "":
		return "Claim 6 has no lift, only the tether station at claim 3."
	if ZoneDepth.lifts_problem({ BELT: [6] }) == "":
		return "Claim 6 has no lift, so a lone claim 6 is refused."
	if ZoneDepth.lifts_problem({ BELT: [3, 6, 9] }) == "":
		return "There is no claim 9, so no lift there."
	if ZoneDepth.lifts_problem({ BELT: [3, 7] }) == "":
		return "Claim 7 has no lift."
	var floater: Dictionary = { "day": 1, "next": 1, "items": [{ "id": "fl_0", "zone": BELT, "depth": 6, "item": "crystal_ore", "pos": [0.0, 0.0, 0.0] }] }
	if BeltHazards.floaters_problem(floater) != "":
		return "A floater at claim 6 must be accepted."
	floater["items"][0]["depth"] = 7
	if BeltHazards.floaters_problem(floater) == "":
		return "A floater at claim 7 must be refused."
	if BeltDepth.layout(424242, 7, 5) != {}:
		return "There is no layout for claim 7."
	return ""


func test_a_deep_find_pays_and_saves_after_the_gate() -> String:
	return _with_claims(BeltDepth.DEEP_LAB_LEVEL, true, func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _down_to(commands, 5)
		if problem != "":
			return problem
		var day: int = GameClock.get_day_index()
		var before: int = farm.credits
		var fid: String = ZoneDepth.find_id(0, 5)
		if commands.execute(HOST, &"take_belt_find", [fid, day]) != "" or farm.credits != before + BeltDepth.reward_credits(5):
			return "A claim 5 find should pay its depth's reward."
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var load_problem: String = other.farm_from_dict(farm.farm_to_dict())
		var out: String = ""
		if load_problem != "" or other.belt_finds_taken_today() != [fid] or not other.is_lift_repaired(BELT, 3):
			out = "A deep find and the repair must survive a save. " + load_problem
		other.free()
		return out
	)
