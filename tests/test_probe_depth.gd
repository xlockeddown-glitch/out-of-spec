extends RefCounted
## The soil probe below ground and the `probe_read` quest check (slice 217).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const ICE: String = "ice_caves"
const QUEST: String = "cold_calibration"


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(77)
	gs.reset_credibility()
	gs.local_player_id = HOST
	return gs


## Runs `body` with a farm, two players and only the shipped Cold Calibration.
func _run(body: Callable) -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	table["quests"] = { StringName(QUEST): shipped[StringName(QUEST)] }
	GameClock.elapsed_days = 0.0
	CoopSession.players.assign([HOST, GUEST])
	var gs: GameStateScript = _farm()
	var out: Variant = body.call(gs)
	gs.free()
	table["quests"] = shipped
	FarmCommands.guest = false
	CoopSession.players.assign(saved_players)
	GameClock.elapsed_days = saved_day
	return out if out is String else "The test stopped early or did not return a String."


## The rover and both players at `depth` of the Ice Caves, the rover at `at`.
func _below(gs: GameStateScript, depth: int, at: Vector3) -> void:
	if not ICE in gs.zones_unlocked:
		gs.zones_unlocked.append(ICE)
	gs.rover_zone = ICE
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	gs.player_places[HOST] = [ICE, depth]
	gs.player_places[GUEST] = [ICE, depth]


func _count(gs: GameStateScript, key: String, who: String = HOST) -> int:
	return gs.action_count(key, who)


func test_a_farm_read_and_a_cave_read_are_counted_apart() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if gs.read_probe(HOST) != "" or _count(gs, "read_probe") != 1:
			return "The farm read was not counted."
		_below(gs, 2, Vector3.ZERO)
		if gs.read_probe(HOST) != "":
			return "The cave read was refused: " + gs.read_probe(HOST)
		if _count(gs, "read_probe") != 1:
			return "A cave read counted as the farm's."
		if _count(gs, "probe_depth:ice_caves:2") != 1 or _count(gs, "probe_lift:ice_caves:2") != 0:
			return "The depth was not recorded right."
		if _count(gs, "probe_depth:ice_caves:2", GUEST) != 0:
			return "The read counted for the other player."
		return "")


func test_wrong_places_and_a_probe_out_of_service_are_refused() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_below(gs, 2, Vector3.ZERO)
		gs.player_places[HOST] = [ICE, 0]
		if gs.read_probe(HOST) == "":
			return "Read at the hub."
		gs.player_places[HOST] = ["lava_tubes", 2]
		if gs.read_probe(HOST) == "":
			return "Read in the Lava Tubes."
		gs.player_places[HOST] = [ICE, 3]
		if gs.read_probe(HOST) == "":
			return "Read at a depth the rover is not at."
		gs.player_places[HOST] = [ICE, 2]
		gs.owned_standards.erase("gravimetric_kit")
		if gs.read_probe(HOST) == "":
			return "A probe out of service was read."
		return "" if not gs.action_counts.has(HOST) else "A refused read was recorded.")


func test_the_lift_counts_only_repaired_and_in_reach() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var lift: Vector3 = ZoneDepth.lift_position(3)
		_below(gs, 3, lift)
		gs.read_probe(HOST)
		if _count(gs, "probe_lift:ice_caves:3") != 0:
			return "A broken lift counted."
		gs.lifts_repaired = {ICE: [3]}
		_below(gs, 3, lift + Vector3(30.0, 0.0, 0.0))
		gs.read_probe(HOST)
		if _count(gs, "probe_lift:ice_caves:3") != 0 or _count(gs, "probe_depth:ice_caves:3") != 2:
			return "A read out of reach of the lift counted at it."
		_below(gs, 3, lift)
		gs.read_probe(HOST)
		return "" if _count(gs, "probe_lift:ice_caves:3") == 1 else "The lift read did not count.")


func test_a_guest_does_the_quest_through_the_real_actions() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_below(gs, 2, Vector3.ZERO)
		for who: String in [HOST, GUEST]:
			gs._count_quest_action(who, gs.REACHED_PREFIX + ICE)
		gs.update_quests()
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var problem: String = str(commands.execute(GUEST, &"read_probe", []))
		var skill_before: int = gs.skill_xp("calibration", GUEST)
		_below(gs, 3, ZoneDepth.lift_position(3))
		gs.credits = 5000
		gs.crystal_ore = 100
		problem += str(commands.execute(HOST, &"repair_lift", []))
		if problem == "" and QuestEngine.is_done(gs, QUEST, GUEST):
			problem = "Done before the lift read."
		problem += str(commands.execute(GUEST, &"read_probe", []))
		commands.free()
		if problem != "":
			return problem
		if not QuestEngine.is_done(gs, QUEST, GUEST):
			return "The guest's quest is not done: %s" % [gs.player_quest_state.get(GUEST)]
		if QuestEngine.is_done(gs, QUEST, HOST):
			return "The guest's reads did the host's quest."
		if gs.skill_xp("calibration", GUEST) <= skill_before:
			return "No Calibration XP."
		var guest: GameStateScript = _farm()
		guest.local_player_id = GUEST
		FarmCommands.guest = true
		var wrong: String = FarmSync.join(FarmSync.capture(gs), guest)
		if guest.action_count("probe_lift:ice_caves:3", GUEST) != 1 or not QuestEngine.is_done(guest, QUEST, GUEST):
			wrong += " The guest's copy does not agree."
		FarmCommands.guest = false
		guest.free()
		return wrong)


func test_a_save_keeps_the_reads_and_an_old_save_has_none() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var step: Dictionary = { "check": "probe_read", "zone": ICE, "depth": 2 }
		var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		_below(gs, 2, Vector3.ZERO)
		gs.read_probe(HOST)
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		for pair: Array in [[old, 0], [data, 1]]:
			var back: GameStateScript = _farm()
			var problem: String = back.farm_dict_problem(pair[0])
			if problem == "":
				back.put_farm(pair[0])
				if QuestEngine.check_value(back, step, [], HOST) != pair[1] or QuestEngine.check_value(back, step, [], "") != pair[1]:
					problem = "The loaded farm reads the record wrong."
				elif pair[1] == 1:
					back._count_quest_action(HOST, back.REACHED_PREFIX + ICE)
					back.update_quests()
					back.update_quests()
					var entry: Dictionary = back.player_quest_state.get(HOST, {}).get(QUEST, {})
					if not "depth" in entry.get("steps_done", []):
						problem = "A read made before the quest did not count."
			back.free()
			if problem != "":
				return problem
		return "")


func test_the_texts_and_impossible_checks() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var step: Dictionary = { "check": "probe_read", "zone": ICE, "depth": 3, "at_lift": true }
		var name: String = str(ZoneData.zone(StringName(ICE)).get("name"))
		if QuestEngine.progress_text(gs, step) != "Read the soil probe at the lift at depth 3 of " + name:
			return "Progress text: " + QuestEngine.progress_text(gs, step)
		var shipped: Dictionary = DataManager._records[&"quests"]["quests"][StringName(QUEST)]
		if QuestEngine.data_problem(shipped) != "":
			return QuestEngine.data_problem(shipped)
		for bad: Dictionary in [{ "zone": "lava_tubes", "depth": 2 }, { "zone": ICE, "depth": 0 }, { "zone": ICE, "depth": 9 },
				{ "zone": ICE, "depth": 2.5 }, { "zone": ICE }, { "depth": 2 }, { "zone": ICE, "depth": 2, "at_lift": true },
				{ "zone": ICE, "depth": 3, "at_lift": "yes" }]:
			var quest: Dictionary = shipped.duplicate(true)
			quest["steps"] = [bad.merged({ "id": "x", "text": "Read.", "check": "probe_read" })]
			if QuestEngine.data_problem(quest) == "":
				return "Step %s was accepted." % [bad]
			for when: String in ["probe_read", "not_probe_read"]:
				quest = shipped.duplicate(true)
				quest["offer"] = bad.merged({ "when": when })
				if QuestEngine.data_problem(quest) == "":
					return "Offer %s was accepted." % [bad]
		return "")
