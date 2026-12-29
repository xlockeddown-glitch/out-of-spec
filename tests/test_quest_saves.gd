extends RefCounted
## A farm saved before a quest changed what it counts keeps its progress (QuestEngine.settle_bases).

const HOST: String = "player_1"
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


## A farm of its own on day 2 that takes the morning's quests; `body` gets it.
func _on_day_2(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameClock.elapsed_days = 1.0
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.local_player_id = HOST
	var out: Variant = body.call(farm)
	farm.free()
	FarmCommands.guest = guest
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early or did not return a String."


func _row(farm: GameStateScript, instrument: String, who: String) -> void:
	farm.cal_log.append({ "instrument_id": instrument, "traceable": true, "on_time": true, "interval_evidence": true,
		"day": GameClock.get_day_index(), "performed_by": who, "programmed_by": "", "standard_id": "s", "result": "PASS",
		"as_found": 0.0, "as_left": 0.0, "mpe": 1.0, "acceptance_limit": 1.0, "due_day": 9, "as_found_in_tolerance": true })


## The entry of `quest_id`: the farm's, or this player's own.
func _entry(farm: GameStateScript, quest_id: String) -> Dictionary:
	return farm.quest_state[quest_id] if farm.quest_state.has(quest_id) else farm.player_quest_state[HOST][quest_id]


## [have, need] for the calibration step of `quest_id`, as the quest log shows it.
func _count(farm: GameStateScript, quest_id: String) -> Array:
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == quest_id:
			for step: Dictionary in quest["steps"]:
				if step.get("log") == "cal_log":
					return QuestEngine.step_progress(farm, step, _entry(farm, quest_id), [HOST] as Array[String], HOST if quest["scope"] == "player" else "")
	return []


## Every quest, the characters' own too. A step that wants the work on time needs no such rule:
## the Manager only does what is overdue.
func test_no_quest_can_be_done_by_the_manager() -> String:
	var missing: Array[String] = []
	var seen: Array[String] = []
	for quest: Dictionary in QuestEngine.quests():
		for step: Dictionary in quest["steps"]:
			if step.get("log") != "cal_log" or step["where"].get("traceable") != true or step["where"].get("on_time") == true:
				continue
			seen.append(quest["id"])
			if step["where"].get("not_performed_by") != GameState.MANAGER_ID:
				missing.append("%s/%s" % [quest["id"], step["id"]])
	if not "lin_probe_witness" in seen or not "kestrel_soil_row" in seen or not "masa_audit_eve" in seen:
		return "Setup: a quest is missing from %s." % [seen]
	return "" if missing.is_empty() else "The Manager can still do: %s." % ", ".join(missing)


## An open quest as the build before saved it: its step `id` opened at `base` and has shown `shown`.
func _open(id: String, base: int, shown: int = 0, done: Array = []) -> Dictionary:
	return { "accepted": 1, "steps_done": done, "base": { id: base }, "shown": { id: shown } if shown > 0 else {}, "players": [], "done": -1 }


## Saves and loads `farm` as the game does.
func _load(farm: GameStateScript) -> String:
	farm.quests_known = QuestEngine.all_ids()
	var problem: String = farm.farm_from_dict(farm.farm_to_dict().duplicate(true))
	if problem == "":
		farm.update_quests_on_load()
	return problem


func test_an_old_seam_count_does_not_delay_rozs_ask() -> String:
	return _on_day_2(func(farm: GameStateScript) -> String:
		var ask: Dictionary = _open("mine", 2)
		ask.accepted = GameClock.get_day_index()
		ask["carried"] = {}
		farm.player_quest_state = {HOST: {"daily_roz_seam": ask}}
		farm.action_counts = {HOST: {"mine_stone_seam": {"count": 2, "xp": 0}}}
		var problem: String = _load(farm)
		if problem != "":
			return problem
		if QuestEngine.daily_ask(farm, HOST).get("id") != "daily_roz_seam" or QuestEngine.daily_done(farm, HOST):
			return "Roz's old ask must stay open."
		problem = preload("res://tests/helpers/miner.gd").mine(farm, "mine_crawl", "stone_seam", HOST)
		if problem != "":
			return problem
		farm.update_quests([HOST], false)
		return "" if QuestEngine.daily_done(farm, HOST) else "The first crawlspace seam after loading should count.")


func test_brams_old_ore_ask_keeps_a_forgotten_guests_fissure() -> String:
	return _on_day_2(func(farm: GameStateScript) -> String:
		var ask: Dictionary = _open("mine", 0, 1)
		ask.accepted = GameClock.get_day_index()
		ask["carried"] = {}
		farm.player_quest_state = {HOST: {"daily_bram_ore": ask}}
		for i: int in 2:
			var problem: String = _load(farm)
			if problem != "":
				return problem
			if _entry(farm, "daily_bram_ore").shown.get("mine") != 1 or QuestEngine.daily_done(farm, HOST):
				return "The saved ask should still show one of two."
		farm.mine_fissure(farm.FISSURES[0], HOST)
		farm.update_quests([HOST], false)
		return "" if QuestEngine.daily_done(farm, HOST) else "One more fissure should finish Bram's ask.")


func test_a_save_in_the_middle_of_such_a_step_keeps_its_count() -> String:
	return _on_day_2(func(farm: GameStateScript) -> String:
		# The Manager's three rows, then the player's one. Every base was taken after the Manager's.
		for id: String in ["soil_probe", "rover_tire_pressure", "hygrometer"]:
			_row(farm, id, farm.MANAGER_ID)
		_row(farm, "hygrometer", HOST)
		farm.quest_state = {
			"masa_audit_eve": _open("calibrate", 3, 1),
			"masa_torque_tires_tier1": _open("calibrate", 1, 0, ["standard"]),
		}
		var own: Dictionary = _open("probe", 1)
		own["carried"] = {}
		farm.player_quest_state = { HOST: { "lin_probe_witness": own } }
		var want: Dictionary = { "masa_audit_eve": [1, 2], "masa_torque_tires_tier1": [0, 1], "lin_probe_witness": [0, 1] }
		for load_no: int in 2:
			var problem: String = _load(farm)
			if problem != "":
				return "The save should load: %s" % problem
			for id: String in want:
				if _count(farm, id) != want[id]:
					return "Load %d: %s shows %s, not %s." % [load_no + 1, id, _count(farm, id), want[id]]
		_row(farm, "rover_tire_pressure", HOST)
		_row(farm, "soil_probe", HOST)
		farm.update_quests([HOST] as Array[String])
		for id: String in want:
			if int(_entry(farm, id)["done"]) < 0:
				return "%s: the player's next calibration should finish it, not pay off the Manager's: %s." % [id, _entry(farm, id)]
		return "")


func test_a_count_the_manager_made_before_is_not_taken_back() -> String:
	return _on_day_2(func(farm: GameStateScript) -> String:
		_row(farm, "hygrometer", farm.MANAGER_ID)
		farm.quest_state = { "masa_audit_eve": _open("calibrate", 0, 1) }
		_load(farm)
		return "" if _count(farm, "masa_audit_eve") == [1, 2] else "1 of 2 went to %s." % [_count(farm, "masa_audit_eve")])


func test_one_of_two_done_before_the_save_leaves_one_to_do() -> String:
	return _on_day_2(func(farm: GameStateScript) -> String:
		for id: String in ["soil_probe", "hygrometer"]:
			_row(farm, id, farm.MANAGER_ID)
		_row(farm, "hygrometer", HOST)
		farm.quest_state = { "masa_audit_eve": _open("calibrate", 2, 1) }
		_load(farm)
		_row(farm, "soil_probe", HOST)
		farm.update_quests([HOST] as Array[String])
		return "" if int(farm.quest_state["masa_audit_eve"]["done"]) >= 0 else "1 of 2 and one more should be 2 of 2: %s." % [farm.quest_state["masa_audit_eve"]])


## A save from before slice 298 has no quests_known at all. It is settled like any other.
func test_a_save_that_lists_no_quests_is_settled_too() -> String:
	return _on_day_2(func(farm: GameStateScript) -> String:
		for id: String in ["soil_probe", "rover_tire_pressure", "hygrometer"]:
			_row(farm, id, farm.MANAGER_ID)
		_row(farm, "hygrometer", HOST)
		farm.quest_state = { "masa_audit_eve": _open("calibrate", 3, 1) }
		var data: Dictionary = farm.farm_to_dict().duplicate(true)
		data.erase("quests_known")
		farm.quests_known = []
		var problem: String = farm.farm_from_dict(data)
		if problem != "" or not farm.quests_known.is_empty():
			return "Setup: the old save should load with no quests_known: %s %s" % [problem, farm.quests_known]
		farm.update_quests_on_load()
		if _count(farm, "masa_audit_eve") != [1, 2]:
			return "It should show 1 of 2, not %s." % [_count(farm, "masa_audit_eve")]
		_row(farm, "soil_probe", HOST)
		farm.update_quests([HOST] as Array[String])
		return "" if int(farm.quest_state["masa_audit_eve"]["done"]) >= 0 else "The player's next calibration should finish it: %s." % [farm.quest_state["masa_audit_eve"]])
