extends RefCounted
## The `lift_repaired {zone, depth}` quest check (slice 215).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const TUBES: String = "lava_tubes"


func _quest(id: String, zone: String, depth: int, scope: String = "farm") -> Dictionary:
	return {
		"id": id, "kind": "personal" if scope == "player" else "story", "giver": "orin",
		"title": "Test " + id, "scope": scope, "gates": {}, "offer": { "when": "always" },
		"steps": [{ "id": "fix", "text": "Repair the lift.", "check": "lift_repaired", "zone": zone, "depth": depth }],
		"rewards": {},
	}


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(77)
	gs.reset_credibility()
	gs.local_player_id = HOST
	return gs


func _run(body: Callable, fixtures: Array) -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	var mine: Dictionary = {}
	for quest: Dictionary in fixtures:
		mine[StringName(str(quest["id"]))] = quest
	table["quests"] = mine
	GameClock.elapsed_days = 0.0
	CoopSession.players.assign([HOST, GUEST])
	var gs: GameStateScript = _farm()
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	var out: Variant = body.call(gs)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	gs.free()
	table["quests"] = shipped
	FarmCommands.guest = false
	CoopSession.players.assign(saved_players)
	GameClock.elapsed_days = saved_day
	return out if out is String else "The test stopped early or did not return a String."


func _done(gs: GameStateScript, id: String, owner: String = "") -> bool:
	return QuestEngine.is_done(gs, id, owner)


## The farm's rover and the guest at the broken lift at depth 3 of the Lava Tubes.
func _at_lift(gs: GameStateScript) -> void:
	gs.zones_unlocked.append(TUBES)
	gs.rover_zone = TUBES
	gs.rover_depth = 3
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
	gs.player_places[HOST] = [TUBES, 3]
	gs.player_places[GUEST] = [TUBES, 3]


func test_a_failed_repair_does_not_count_and_a_guests_repair_does() -> String:
	var fixtures: Array = [
		_quest("right", TUBES, 3), _quest("own", TUBES, 3, "player"),
		_quest("zone", "flooded_aquifer", 3), _quest("depth", TUBES, 6),
	]
	return _run(func(gs: GameStateScript) -> String:
		_at_lift(gs)
		gs.player_places[HOST] = [TUBES, 0]  # away from the lift; their own step still counts
		gs.update_quests()
		var commands: Node = CommandsScript.new()
		commands.state = gs
		gs.credits = 0
		gs.crystal_ore = 0
		var refused: String = commands.execute(GUEST, &"repair_lift", [])
		if refused == "" or _done(gs, "right") or _done(gs, "own", GUEST):
			commands.free()
			return "A repair the farm cannot pay for counted."
		gs.credits = 5000
		gs.crystal_ore = 100
		var problem: String = commands.execute(GUEST, &"repair_lift", [])
		commands.free()
		if problem != "":
			return "The guest could not repair: %s" % problem
		if not _done(gs, "right") or not _done(gs, "own", HOST) or not _done(gs, "own", GUEST):
			return "The repair did not do the farm's step and each player's."
		if _done(gs, "zone") or _done(gs, "depth"):
			return "Another zone's or depth's step was done."
		# The guest's copy is the host's: the same record and the same quests.
		var guest: GameStateScript = _farm()
		guest.local_player_id = GUEST
		FarmCommands.guest = true
		var wrong: String = FarmSync.join(FarmSync.capture(gs), guest)
		var step: Dictionary = fixtures[0]["steps"][0]
		if QuestEngine.check_value(guest, step, [], "") != 1 or not _done(guest, "right") or _done(guest, "depth") or _done(guest, "zone") \
				or not _done(guest, "own", HOST) or not _done(guest, "own", GUEST):
			wrong += " The guest does not agree with the host."
		FarmCommands.guest = false
		guest.free()
		return wrong, fixtures)


func test_an_old_save_with_a_fixed_lift_counts_on_load() -> String:
	var later: Dictionary = _quest("later", TUBES, 6)
	later["steps"].append({ "id": "old", "text": "Repair the first lift.", "check": "lift_repaired", "zone": TUBES, "depth": 3 })
	var fixtures: Array = [_quest("right", TUBES, 3), _quest("depth", TUBES, 6), _quest("own", TUBES, 3, "player"), later]
	return _run(func(gs: GameStateScript) -> String:
		# Saved with the lift fixed and no quest yet under way.
		gs.lifts_repaired = {TUBES: [3]}
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var back: GameStateScript = _farm()
		var problem: String = back.farm_dict_problem(data)
		if problem == "":
			back.put_farm(data)
			back.update_quests()
			if not _done(back, "right"):
				problem = "A lift fixed before the quest did not count."
			elif not _done(back, "own", HOST) or not _done(back, "own", GUEST):
				problem = "The old repair did not count for each player's own quest."
			elif _done(back, "depth") or _done(back, "later"):
				problem = "The lift at 3 counted for depth 6."
			else:
				back.lifts_repaired[TUBES].append(6)
				back.update_quests()
				if not _done(back, "later"):
					problem = "A lift fixed before a later step opened did not count."
		back.free()
		return problem, fixtures)


func test_every_repairable_lift_is_read_and_others_are_refused() -> String:
	var lifts: Array = [
		[TUBES, 3], [TUBES, 6], ["flooded_aquifer", 3], ["colony_mine", 3], ["ice_caves", 3],
		[MoonDepth.ZONE, MoonDepth.LIFT_DEPTH], [BeltDepth.ZONE, BeltHazards.STATION_DEPTH],
	]
	return _run(func(gs: GameStateScript) -> String:
		for lift: Array in lifts:
			var quest: Dictionary = _quest("q", str(lift[0]), int(lift[1]))
			var step: Dictionary = quest["steps"][0]
			if QuestEngine.data_problem(quest) != "":
				return "%s was refused: %s" % [lift, QuestEngine.data_problem(quest)]
			gs.lifts_repaired = {}
			if QuestEngine.check_value(gs, step, []) != 0:
				return "%s held with no repair." % [lift]
			var what: String = "tether station" if lift[0] == BeltDepth.ZONE else "lift"
			var where: String = "the %s at depth %s of %s" % [what, SP811.integer(int(lift[1])), ZoneData.zone(StringName(lift[0])).get("name")]
			if QuestEngine.progress_text(gs, step) != "Repair " + where:
				return "Unrepaired text of %s: %s" % [lift, QuestEngine.progress_text(gs, step)]
			var problem: String = _repair(gs, str(lift[0]), int(lift[1]))
			if problem != "":
				return "%s could not be repaired: %s" % [lift, problem]
			if QuestEngine.check_value(gs, step, []) != 1:
				return "%s did not hold once repaired." % [lift]
			if QuestEngine.progress_text(gs, step) != "Repaired " + where:
				return "Progress text of %s: %s" % [lift, QuestEngine.progress_text(gs, step)]
		for bad: Array in [["atlantis", 3], [TUBES, 2], [TUBES, 0], ["olympus_caves", 3], ["polar_caps", 3], [MoonDepth.ZONE, 6], [BeltDepth.ZONE, 6], [TUBES, -3]]:
			if QuestEngine.data_problem(_quest("q", str(bad[0]), int(bad[1]))) == "":
				return "%s was accepted." % [bad]
		for depth: Variant in [3.5, "3", null, true]:
			var odd: Dictionary = _quest("q", TUBES, 3)
			odd["steps"][0]["depth"] = depth
			if QuestEngine.data_problem(odd) == "":
				return "Depth %s was accepted." % [depth]
		for key: String in ["zone", "depth"]:
			var missing: Dictionary = _quest("q", TUBES, 3)
			missing["steps"][0].erase(key)
			if QuestEngine.data_problem(missing) == "":
				return "A step with no %s was accepted." % key
		return "", [])


func test_an_offer_on_a_lift_nobody_can_repair_is_refused() -> String:
	for when: String in ["lift_repaired", "not_lift_repaired"]:
		var quest: Dictionary = _quest("q", TUBES, 3)
		quest["offer"] = { "when": when, "zone": TUBES, "depth": 3 }
		if QuestEngine.data_problem(quest) != "":
			return "A good %s offer was refused: %s" % [when, QuestEngine.data_problem(quest)]
		for bad: Dictionary in [{ "zone": "atlantis", "depth": 3 }, { "zone": TUBES, "depth": 99 }, { "zone": TUBES }, {}]:
			quest["offer"] = bad.merged({ "when": when })
			if QuestEngine.data_problem(quest) == "":
				return "A %s offer with %s was accepted." % [when, bad]
	return ""


## No `when` has a negated form: an ending with one is refused as unknown before
## its lift is read.
func test_an_ending_or_closed_when_on_a_lift_nobody_can_repair_is_refused() -> String:
	for when: String in ["lift_repaired", "not_lift_repaired"]:
		for place: String in ["ending", "closed_when"]:
			var quest: Dictionary = _quest("q", TUBES, 3)
			var good: Dictionary = { "when": when, "zone": TUBES, "depth": 3 }
			_put_check(quest, place, good)
			if place == "ending" and when == "not_lift_repaired":
				if not QuestEngine.data_problem(quest).contains("this build does not have"):
					return "A negated ending was accepted."
			elif QuestEngine.data_problem(quest) != "":
				return "A good %s %s was refused: %s" % [when, place, QuestEngine.data_problem(quest)]
			for bad: Dictionary in [{ "zone": "atlantis", "depth": 3 }, { "zone": TUBES, "depth": 99 },
					{ "zone": TUBES, "depth": 3.5 }, { "zone": TUBES }, {}]:
				_put_check(quest, place, bad.merged({ "when": when }))
				var want: String = "this build does not have" if place == "ending" and when == "not_lift_repaired" else "lift nobody can repair"
				if not QuestEngine.data_problem(quest).contains(want):
					return "A %s %s with %s was not refused for its lift." % [when, place, bad]
	return ""


func _put_check(quest: Dictionary, place: String, check: Dictionary) -> void:
	if place == "ending":
		quest["endings"] = [check.merged({ "id": "end", "phone": "Done." })]
	else:
		quest["closed_when"] = check


func test_a_float_depth_as_json_loads_it_is_accepted_and_holds_once_repaired() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var quest: Dictionary = JSON.parse_string(JSON.stringify(_quest("q", TUBES, 3)))
		var step: Dictionary = quest["steps"][0]
		step["depth"] = 3.0
		var check: Dictionary = { "when": "lift_repaired", "zone": TUBES, "depth": 3.0 }
		quest["offer"] = check.duplicate()
		_put_check(quest, "ending", check)
		_put_check(quest, "closed_when", check)
		if typeof(step["depth"]) != TYPE_FLOAT or QuestEngine.data_problem(quest) != "":
			return "Depth 3.0 was refused: %s" % QuestEngine.data_problem(quest)
		if QuestEngine.check_value(gs, step, []) != 0:
			return "Held with no repair."
		if QuestEngine.offer_holds(gs, quest["offer"], []) or QuestEngine._closed(gs, quest, []):
			return "The offer or closed_when held with no repair."
		var problem: String = _repair(gs, TUBES, 3)
		if problem != "":
			return "Could not repair: %s" % problem
		if not QuestEngine.offer_holds(gs, quest["offer"], []):
			return "The offer with depth 3.0 did not hold once repaired."
		if not QuestEngine._closed(gs, quest, []):
			return "closed_when with depth 3.0 did not hold once repaired."
		return "" if QuestEngine.check_value(gs, step, []) == 1 else "Did not hold once repaired.", [])


## ZoneDepth.is_lift_depth() allows only lifts GameState.repair_lift() can repair
## (slice 253: depth 6 of the outer moons and the belt is no lift). It allows no
## Olympus depth (the caves stop at depth 2).
func test_every_lift_depth_can_be_repaired() -> String:
	var gaps: Array = []
	for zone: StringName in ZoneData.ids():
		for depth: int in range(1, ZoneDepth.max_depth_of(str(zone)) + 1):
			if ZoneDepth.is_lift_depth(depth, str(zone)) and not QuestEngine.has_repairable_lift(str(zone), depth):
				gaps.append("%s:%d" % [zone, depth])
			if str(zone) == OlympusDepth.ZONE and ZoneDepth.is_lift_depth(depth, str(zone)):
				return "Olympus depth %d is now a lift depth." % depth
	if not gaps.is_empty():
		return "Lift depths that cannot be repaired: %s" % [gaps]
	return _run(func(gs: GameStateScript) -> String:
		for zone: String in [MoonDepth.ZONE, BeltDepth.ZONE]:
			for depth: int in range(1, ZoneDepth.max_depth_of(zone) + 1):
				var problem: String = _repair(gs, zone, depth)
				if ZoneDepth.is_lift_depth(depth, zone):
					if problem != "":
						return "Could not repair the lift at %s depth %d: %s" % [zone, depth, problem]
				elif problem == "":
					return "repair_lift() repaired %s depth %d, which is no lift depth." % [zone, depth]
		return "", [])


## Repairs the lift through GameState.repair_lift(), with the host standing at it.
func _repair(gs: GameStateScript, zone: String, depth: int) -> String:
	gs.lifts_repaired = {zone: [3]} if depth == 6 else {}
	gs.credits = 100000
	gs.crystal_ore = 1000
	gs.player_places[HOST] = [zone, depth]
	if zone in [MoonDepth.ZONE, BeltDepth.ZONE]:
		gs.shuttle_trips[HOST] = { "moon": zone }
	else:
		gs.rover_zone = zone
		gs.rover_depth = depth
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(depth))
	return gs.repair_lift(HOST)
