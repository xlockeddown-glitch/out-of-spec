extends "res://tests/coop_net.gd"
## Slice 64: Larder 3 — harvest and export.
## Pure due rule, host-run larder_harvest and larder_export at the landing pad, Odalys's calls,
## the chained `larder_export` quest, the pad crate prop, save/load and larder_dict_problem,
## FarmCommands guest execution, and the pinned PROTOCOL. Every node is freed.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const SPECIES: StringName = &"orbital_silk_spinner"
const LARDER_QUEST: String = "larder"
const EXPORT_QUEST: String = "larder_export"


func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	# GameClock.advance() runs the global GameState's day start too, so put its larder state and log back.
	var held_larder: Dictionary = GameState.larder_state.duplicate(true)
	var held_phone: Array[String] = GameState.phone_log.duplicate()
	# Lab level 56 in the first week is this test's shortcut: every quest it opens has to come at once.
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	GameClock.elapsed_days = 6.25
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(646464)
	farm.reset_credibility()
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	GameState.larder_state = held_larder
	GameState.phone_log = held_phone
	preload("res://tests/helpers/no_first_week.gd").back(week)
	return result


func _lines_with(farm: GameStateScript, text: String) -> int:
	var hits: int = 0
	for line: String in farm.phone_log:
		if line.contains(text):
			hits += 1
	return hits


## A fresh farm loaded from `save` (never freed by the caller on success: returned for inspection).
func _load_into_new(save: Dictionary) -> GameStateScript:
	var loaded: GameStateScript = GameStateScript.new()
	loaded.build_registry()
	loaded.local_player_id = HOST
	if loaded.farm_from_dict(save) != "":
		loaded.free()
		return null
	return loaded


## At the harvest crate (the harvest verb's anchor); the terminal is within reach of it too.
func _park_at_pad(farm: GameStateScript, who: String = HOST) -> void:
	_park_at(farm, who, LarderWing.PAD_CRATE_AT)


func _park_at_terminal(farm: GameStateScript, who: String = HOST) -> void:
	_park_at(farm, who, Shuttle.TERMINAL_AT)


func _park_at(farm: GameStateScript, who: String, at: Vector2) -> void:
	var rid: String = farm.rover_for(who)
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.05, at.y)))


func test_harvest_reach_is_the_crates_not_the_terminals() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
		# West of the terminal: inside its reach, outside the crate's (even with the host's slack).
		_park_at(farm, HOST, Shuttle.TERMINAL_AT - Vector2(0.99 * Shuttle.REACH_M, 0.0))
		if not Shuttle.terminal_near(farm.standing_at(HOST)) or LarderWing.crate_near(farm.standing_at(HOST), Shuttle.HOST_SLACK_M):
			return "Setup: the spot must be in terminal reach and out of crate reach."
		if commands.execute(HOST, &"larder_harvest", []) == "" or int(farm.larder_state["stage"]) != 5:
			return "Harvest must refuse at the terminal when out of crate reach."
		# East of the crate: inside the crate's reach, outside the terminal's.
		_park_at(farm, HOST, LarderWing.PAD_CRATE_AT + Vector2(0.99 * Shuttle.REACH_M, 0.0))
		if Shuttle.terminal_near(farm.standing_at(HOST)) or not LarderWing.crate_near(farm.standing_at(HOST)):
			return "Setup: the spot must be in crate reach and out of terminal reach."
		if commands.execute(HOST, &"larder_harvest", []) != "" or int(farm.larder_state["stage"]) != 6:
			return "Harvest must work from the crate even outside terminal reach."
		return ""
	)


func _park_away(farm: GameStateScript, who: String = HOST) -> void:
	var rid: String = farm.rover_for(who)
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))


## Completes the slice 62-63 `larder` quest up to stage 5 (released on today's day).
func _release_larder(farm: GameStateScript, commands: Node) -> String:
	farm.lab_xp = farm.xp_for_level(56)
	farm.update_quests()
	for i: int in GameState.LARDER_COLONY_SIZE:
		farm._add_spool(SPECIES, false)
	farm.hygrometer.error = 0.0
	if farm.is_in_service(GameState.THERMOMETER_ID):
		farm.get_sensor(GameState.THERMOMETER_ID).error = 0.0
	if commands.execute(HOST, &"larder_crate", []) != "":
		return "Setup: crate must seal."
	(farm.action_counts.get_or_add(HOST, {}) as Dictionary)["reached_phobos"] = { "count": 1, "xp": 0 }
	farm._set_place(HOST, Shuttle.PHOBOS, 0)
	if commands.execute(HOST, &"enter_phobos_deep", []) != "" or commands.execute(HOST, &"larder_dock", []) != "" \
			or commands.execute(HOST, &"larder_wing_presence", [true]) != "":
		return "Setup: dock and enter wing."
	var day: int = GameClock.get_day_index()
	farm.quest_state[GameState.WILDLIFE_SURVEY_QUEST] = {
		"accepted": day, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1,
	}
	for instrument: String in GameState.LARDER_INSTRUMENTS:
		var reference: DriftingSensor = farm.get_sensor(GameState.LARDER_REFERENCE_KINDS[instrument][0])
		farm.owned_standards.get_or_add(reference.calibrated_by, day)
		if not farm.certificates.has(reference.calibrated_by):
			farm._issue_certificate(reference.calibrated_by, day, null, 0.0, false, "the maker", "MKR")
		reference.last_cal_day = day
		reference.cal_due_day = day
		if commands.execute(HOST, &"larder_calibrate", [instrument]) != "":
			return "Setup: calibrate %s." % instrument
	if commands.execute(HOST, &"larder_release", []) != "":
		return "Setup: release colony."
	farm._on_phobos_deck.erase(HOST)
	farm._set_place(HOST, ZonePresence.FARM, 0)
	farm.update_quests()
	return ""


func test_due_rule_is_a_pure_function_of_state_and_day() -> String:
	var released: Dictionary = {
		"stage": 5, "crate": "consumed", "crate_count": 6,
		"calibrated": ["gauge", "thermometer", "scale"], "released_day": 7, "harvests_taken": 0,
	}
	for day: int in [7, 8, 9]:
		if LarderWing.harvest_waiting(released, day, 3):
			return "Harvest must not be due on day %d (released day 7)." % day
	for day: int in [10, 11, 20]:
		if not LarderWing.harvest_waiting(released, day, 3):
			return "Harvest must be due on day %d (released day 7)." % day
	var taken: Dictionary = released.duplicate(true)
	taken["stage"] = 6
	taken["harvests_taken"] = 1
	if LarderWing.harvest_waiting(taken, 10, 3):
		return "Harvest is not waiting once stage is 6."
	var un_released: Dictionary = released.duplicate(true)
	un_released["stage"] = 4
	if LarderWing.harvest_waiting(un_released, 10, 3):
		return "Stage 4 cannot have a harvest waiting."
	return ""


func test_larder_harvest_refusals_and_success() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		if &"larder_harvest" not in CommandsScript.ACTIONS or &"larder_export" not in CommandsScript.ACTIONS:
			return "larder_harvest and larder_export must be FarmCommands actions."
		_park_at_pad(farm, HOST)
		# Refused before release.
		if commands.execute(HOST, &"larder_harvest", []) == "":
			return "Harvest must refuse before release."
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		var released_day: int = int(farm.larder_state["released_day"])
		# Refused before due (days 0, 1, 2 after release).
		for offset: int in [0, 1, 2]:
			GameClock.elapsed_days = float(released_day - 1 + offset) + 0.25
			if commands.execute(HOST, &"larder_harvest", []) == "":
				return "Harvest must refuse on day +%d." % offset
		# Advance to due day (released_day + 3) via GameClock.advance so _on_day_started runs.
		GameClock.elapsed_days = float(released_day - 1) + 0.25
		GameClock.advance(3.0)
		farm._on_day_started(GameClock.get_day_index())
		if not farm.larder_harvest_waiting():
			return "Harvest must be waiting on day +3."
		# Refused off the pad.
		_park_away(farm, HOST)
		if commands.execute(HOST, &"larder_harvest", []) == "":
			return "Harvest must refuse off the pad."
		_park_at_pad(farm, HOST)
		# Refused extra arguments.
		if commands.execute(HOST, &"larder_harvest", [HOST]) == "":
			return "Harvest must refuse extra arguments."
		# Refused locally on a guest.
		FarmCommands.guest = true
		var guest_res: String = farm.larder_harvest(HOST)
		FarmCommands.guest = false
		if guest_res == "" or int(farm.larder_state["stage"]) != 5:
			return "Guest must refuse larder_harvest locally."
		# Succeeds at the pad.
		var spools_before: int = farm.whole_spools_of(SPECIES)
		if commands.execute(HOST, &"larder_harvest", []) != "":
			return "Harvest at the pad on due day must succeed."
		if int(farm.larder_state["stage"]) != 6 or int(farm.larder_state["harvests_taken"]) != 1:
			return "Harvest must set stage 6 and harvests_taken 1: %s." % [farm.larder_state]
		if farm.whole_spools_of(SPECIES) != spools_before + 1:
			return "Harvest must grant 1 whole Orbital Silk-Spinner spool."
		if farm.larder_harvest_waiting():
			return "Harvest must no longer be waiting after collection."
		# Refused a second time.
		if commands.execute(HOST, &"larder_harvest", []) == "":
			return "A second harvest must be refused."
		return ""
	)


func test_larder_export_pays_once_logs_chain_and_odalys_calls_once() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		if not QuestEngine.is_done(farm, LARDER_QUEST):
			return "Setup: larder quest must be done."
		if not farm.quest_state.has(EXPORT_QUEST) or QuestEngine.is_done(farm, EXPORT_QUEST):
			return "larder_export quest must unlock once larder is done."
		_park_at_pad(farm, HOST)
		# Export refused before harvest (stage 5).
		if commands.execute(HOST, &"larder_export", []) == "":
			return "Export must refuse before harvest."
		var released_day: int = int(farm.larder_state["released_day"])
		GameClock.elapsed_days = float(released_day - 1) + 0.25
		for d: int in GameState.LARDER_HARVEST_DAYS:
			GameClock.advance(1.0)
			farm._on_day_started(GameClock.get_day_index())
		# Odalys harvest-waiting call posted once.
		var waiting_line: String = QuestEngine.phone_line("npcs/odalys/quests/larder_harvest_waiting")
		var waiting_count: int = 0
		for line: String in farm.phone_log:
			if line.contains(waiting_line):
				waiting_count += 1
		if waiting_count != 1:
			return "Odalys harvest-waiting call must post once, got %d." % waiting_count
		if commands.execute(HOST, &"larder_harvest", []) != "":
			return "Setup: harvest must succeed."
		if not "harvest" in farm.quest_state[EXPORT_QUEST]["steps_done"] or QuestEngine.is_done(farm, EXPORT_QUEST):
			return "Harvest completes step 1 of larder_export only."
		# Export refused off the pad and with extra args.
		_park_away(farm, HOST)
		if commands.execute(HOST, &"larder_export", []) == "":
			return "Export must refuse off the pad."
		_park_at_terminal(farm, HOST)
		if commands.execute(HOST, &"larder_export", [HOST]) == "":
			return "Export must refuse extra arguments."
		# Export succeeds at stage 6, pays lump credits only (no zone XP), completes larder_export.
		var credits_before: int = farm.credits
		var lab_xp_before: int = farm.lab_xp
		var intrinsic_before: bool = farm.intrinsic_standard
		if commands.execute(HOST, &"larder_export", []) != "":
			return "Export at stage 6 at the pad must succeed."
		if int(farm.larder_state["stage"]) != 7:
			return "Export must set stage 7."
		if farm.credits != credits_before + GameState.LARDER_EXPORT_CREDITS:
			return "Export must pay %d CR, got %d." % [GameState.LARDER_EXPORT_CREDITS, farm.credits - credits_before]
		if farm.lab_xp != lab_xp_before or farm.intrinsic_standard != intrinsic_before:
			return "Export must not grant lab XP or intrinsic_standard."
		if not QuestEngine.is_done(farm, EXPORT_QUEST):
			return "Export must complete larder_export quest."
		var chain_hits: int = 0
		var sunsetting_hits: int = 0
		var sunsetting_line: String = QuestEngine.phone_line("npcs/odalys/quests/larder_export_done")
		for line: String in farm.phone_log:
			if line.contains(GameState.INTRINSIC_CHAIN_ROOT):
				chain_hits += 1
			if line.contains(sunsetting_line):
				sunsetting_hits += 1
		if chain_hits != 1 or sunsetting_hits != 1:
			return "Expected 1 chain line and 1 Sunsetting line, got %d and %d." % [chain_hits, sunsetting_hits]
		# Second export refused and pays nothing.
		if commands.execute(HOST, &"larder_export", []) == "" or farm.credits != credits_before + GameState.LARDER_EXPORT_CREDITS:
			return "A second export must refuse and pay nothing."
		return ""
	)


func test_guest_export_sells_the_whole_bin_once() -> String:
	for contents: String in ["empty", "gifts", "mixed"]:
		var issue: String = _with_farm(_guest_export.bind(contents))
		if issue != "":
			return contents + ": " + issue
	return ""


func _guest_export(farm: GameStateScript, commands: Node, contents: String) -> String:
	var issue: String = _release_larder(farm, commands)
	if issue != "":
		return issue
	_park_at_pad(farm, OTHER)
	GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
	if commands.execute(OTHER, &"larder_harvest", []) != "":
		return "Setup: harvest."
	if contents != "empty":
		farm.harvest_bin.append({"gift_id": "hen_egg", "gift_price": 12})
	if contents == "mixed":
		farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true, "out_of_band_days": 0})
	_park_at_terminal(farm, OTHER)
	var local: String = GameState.local_player_id
	GameState.local_player_id = OTHER
	GameState.larder_state = farm.larder_state.duplicate(true)
	var ui := ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui.open()
	var warned: bool = ui._larder_notice.is_visible_in_tree() and ui._larder_export_button.is_visible_in_tree() \
		and ui._larder_export_button.text == "Export silk for %s CR" % SP811.integer(GameState.LARDER_EXPORT_CREDITS) \
		and ui._larder_notice.text == "Lin also buys everything in the harvest bin, including animal gifts."
	ui.free()
	GameState.local_player_id = local
	var total: int = farm.credits + GameState.LARDER_EXPORT_CREDITS + farm.harvest_bin_value(OTHER)
	if not warned or commands.execute(OTHER, &"larder_export", []) != "":
		return "Missing sale warning or export refused."
	if commands.execute(OTHER, &"larder_export", []) == "" or _lines_with(farm, "EXPORT: Lin sealed") != 1 \
			or _lines_with(farm, "certified silk with the harvest bin's contents") != int(contents != "empty"):
		return "Wrong receipt or second launch."
	var late: GameStateScript = GameStateScript.new()
	late.build_registry()
	var opened: bool = SaveGame.farm_open
	var packet: PackedByteArray = FarmSync.capture(farm)
	FarmCommands.guest = true
	issue = FarmSync.join(packet, late)
	FarmCommands.guest = false
	SaveGame.farm_open = opened
	if issue == "" and (late.credits != total or late.larder_state.stage != 7 or not late.harvest_bin.is_empty()):
		issue = "The late join missed the export or the bin sale."
	late.free()
	return issue


func test_validator_and_saves_at_stages_5_6_7() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		_park_at_pad(farm, HOST)
		# Stage 5 save/load, then harvest comes due after 3 days.
		var save5: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(save5) != "":
			return "Stage 5 save must validate: %s." % farm.farm_dict_problem(save5)
		var loaded5: GameStateScript = GameStateScript.new()
		loaded5.build_registry()
		loaded5.local_player_id = HOST
		if loaded5.farm_from_dict(save5) != "" or int(loaded5.larder_state["stage"]) != 5:
			loaded5.free()
			return "Stage 5 save must load cleanly."
		var due_day: int = int(loaded5.larder_state["released_day"]) + GameState.LARDER_HARVEST_DAYS
		if not loaded5.larder_harvest_waiting(due_day):
			loaded5.free()
			return "Loaded stage 5 save must come due on day +3."
		loaded5.free()
		# Advance to stage 6 and round-trip.
		GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
		if commands.execute(HOST, &"larder_harvest", []) != "":
			return "Setup: harvest."
		var save6: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(save6) != "":
			return "Stage 6 save must validate: %s." % farm.farm_dict_problem(save6)
		# Advance to stage 7 and round-trip.
		_park_at_terminal(farm, HOST)
		if commands.execute(HOST, &"larder_export", []) != "":
			return "Setup: export."
		var save7: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(save7) != "":
			return "Stage 7 save must validate: %s." % farm.farm_dict_problem(save7)
		var loaded7: GameStateScript = GameStateScript.new()
		loaded7.build_registry()
		loaded7.local_player_id = HOST
		if loaded7.farm_from_dict(save7) != "" or int(loaded7.larder_state["stage"]) != 7:
			loaded7.free()
			return "Stage 7 save must load cleanly."
		loaded7.free()
		# Stage 6 round-trips too.
		var loaded6: GameStateScript = _load_into_new(save6)
		if loaded6 == null or int(loaded6.larder_state["stage"]) != 6 or int(loaded6.larder_state["harvests_taken"]) != 1:
			if loaded6 != null:
				loaded6.free()
			return "Stage 6 save must load cleanly with its harvest."
		loaded6.free()
		# Bad inconsistent states must be refused.
		var base_good: Dictionary = {
			"stage": 6, "crate": "consumed", "crate_count": 6,
			"calibrated": ["gauge", "thermometer", "scale"], "released_day": 6, "harvests_taken": 1,
		}
		if farm.larder_dict_problem(base_good) != "":
			return "base_good must be a valid larder_state: %s." % farm.larder_dict_problem(base_good)
		var announced_ok: Dictionary = base_good.duplicate(true)
		announced_ok["harvest_announced"] = true
		if farm.larder_dict_problem(announced_ok) != "":
			return "A larder_state with harvest_announced must be valid."
		var bad_marker: Dictionary = base_good.duplicate(true)
		bad_marker["harvest_announced"] = 1
		if farm.larder_dict_problem(bad_marker) == "":
			return "A harvest_announced that is not a bool must be refused."
		var bads: Array[Dictionary] = [
			{ "stage": 5, "released_day": -1 },
			{ "stage": 6, "released_day": -1 },
			{ "stage": 6, "crate": "at_dock" },
			{ "stage": 6, "harvests_taken": 0 },
			{ "stage": 7, "harvests_taken": 0 },
			{ "stage": 5, "harvests_taken": 1 },
		]
		for bad: Dictionary in bads:
			var st: Dictionary = base_good.duplicate(true)
			st.merge(bad, true)
			if farm.larder_dict_problem(st) == "":
				return "Inconsistent larder_state %s must be refused." % [bad]
		return ""
	)


func _stage5_save(farm: GameStateScript, commands: Node, with_marker: bool) -> Dictionary:
	var save: Dictionary = farm.farm_to_dict()
	if not with_marker:
		(save["larder_state"] as Dictionary).erase("harvest_announced")  # a slice 63 save
	return save


func test_arrival_call_posts_once_across_repeats_skips_and_loads() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		var call_line: String = QuestEngine.phone_line("npcs/odalys/quests/larder_harvest_waiting")
		var released_day: int = int(farm.larder_state["released_day"])
		# A slice 63 style stage 5 save has no marker and still validates.
		var old_save: Dictionary = _stage5_save(farm, commands, false)
		if (old_save["larder_state"] as Dictionary).has("harvest_announced") or farm.farm_dict_problem(old_save) != "":
			return "A stage 5 save without harvest_announced must validate: %s." % farm.farm_dict_problem(old_save)
		# Not due yet: no call, a load posts nothing.
		var early: GameStateScript = _load_into_new(old_save)
		if early == null or _lines_with(early, call_line) != 0 or early.larder_state.get("harvest_announced", false):
			return "No arrival call before the due day."
		early.free()
		# A skipped due day: the first day start after it (day +5) still posts, and only once.
		GameClock.elapsed_days = float(released_day - 1) + 5.25
		var day: int = GameClock.get_day_index()
		farm._on_day_started(day)
		farm._on_day_started(day)
		farm._on_day_started(day + 1)
		if _lines_with(farm, call_line) != 1 or not farm.larder_state["harvest_announced"]:
			return "Arrival call must post exactly once after a skipped due day, got %d." % _lines_with(farm, call_line)
		# A late-loaded old save: the load announces the waiting crate once, and reloads do not repeat it.
		var late: GameStateScript = _load_into_new(old_save)
		if late == null or _lines_with(late, call_line) != 1 or not late.larder_state["harvest_announced"]:
			if late != null:
				late.free()
			return "Loading an old save after the due day must announce once."
		late._on_day_started(GameClock.get_day_index())
		var again_save: Dictionary = late.farm_to_dict()
		late.free()
		var again: GameStateScript = _load_into_new(again_save)
		if again == null or _lines_with(again, call_line) != 1:
			if again != null:
				again.free()
			return "A save that already announced must not announce again."
		again.free()
		return ""
	)


func test_guest_refuses_larder_export_locally_and_sunsetting_posts_once() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
		_park_at_pad(farm, HOST)
		if commands.execute(HOST, &"larder_harvest", []) != "":
			return "Setup: harvest."
		FarmCommands.guest = true
		var refused: String = farm.larder_export(HOST)
		FarmCommands.guest = false
		if refused == "" or int(farm.larder_state["stage"]) != 6:
			return "A guest must refuse larder_export locally."
		var credits_before: int = farm.credits
		_park_at_terminal(farm, HOST)
		if commands.execute(HOST, &"larder_export", []) != "":
			return "Export at the pad must succeed."
		if farm.credits != credits_before + GameState.LARDER_EXPORT_CREDITS:
			return "Export must pay once."
		var sunsetting: String = QuestEngine.phone_line("npcs/odalys/quests/larder_export_done")
		if _lines_with(farm, sunsetting) != 1:
			return "The export itself must deliver the Sunsetting call once, got %d." % _lines_with(farm, sunsetting)
		farm.update_quests()
		farm.update_quests()
		if _lines_with(farm, sunsetting) != 1:
			return "Sunsetting call must stay at one line, got %d." % _lines_with(farm, sunsetting)
		if _lines_with(farm, "certified silk with the harvest bin's contents") != 0:
			return "The EXPORT line must not claim crops when none were sold."
		return ""
	)


func test_guest_commands_run_by_host_through_farm_commands() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
		_park_at_pad(farm, OTHER)
		if commands.execute(OTHER, &"larder_harvest", []) != "":
			return "Host must run larder_harvest for connected guest at the pad."
		if int(farm.larder_state["stage"]) != 6:
			return "Guest harvest must advance host stage to 6."
		_park_at_terminal(farm, OTHER)
		if commands.execute(OTHER, &"larder_export", []) != "":
			return "Host must run larder_export for connected guest at the pad."
		if int(farm.larder_state["stage"]) != 7:
			return "Guest export must advance host stage to 7."
		return ""
	)


## The host checks the acting player's own pose, not its own: a guest at the crate harvests while
## the host is away, and a guest away is refused while the host stands at the crate.
func test_harvest_uses_the_acting_players_own_pose() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var setup_err: String = _release_larder(farm, commands)
		if setup_err != "":
			return setup_err
		GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
		_park_at_pad(farm, HOST)
		_park_away(farm, OTHER)
		if commands.execute(OTHER, &"larder_harvest", []) == "" or int(farm.larder_state["stage"]) != 5:
			return "A guest away from the crate must be refused even with the host at it."
		_park_away(farm, HOST)
		_park_at_pad(farm, OTHER)
		if commands.execute(OTHER, &"larder_harvest", []) != "" or int(farm.larder_state["stage"]) != 6:
			return "A guest at the crate must harvest even with the host away."
		return ""
	)


func test_harvest_follows_a_borrowed_tractor_in_both_directions() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var problem := _release_larder(farm, commands)
		if problem != "":
			return problem
		GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
		var held := CoopWalkers.borrowed
		CoopWalkers.borrowed = {OTHER: farm.ROVER}
		_park_at_pad(farm, OTHER)
		_park_away(farm, HOST)
		var refused: String = commands.execute(OTHER, &"larder_harvest", [])
		_park_away(farm, OTHER)
		_park_at_pad(farm, HOST)
		var collected: String = commands.execute(OTHER, &"larder_harvest", [])
		CoopWalkers.borrowed = held
		if refused != LarderWing.AT_PAD or collected != "" or farm.larder_state.stage != 6:
			return "Only the tractor at the crate may collect it. '%s', '%s'." % [refused, collected]
		return ""
	)


func test_landing_pad_crate_prop_follows_waiting_state() -> String:
	var held_state: Dictionary = GameState.larder_state.duplicate(true)
	var held_days: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	GameState.larder_state = {
		"stage": 5, "crate": "consumed", "crate_count": 6,
		"calibrated": ["gauge", "thermometer", "scale"], "released_day": 7, "harvests_taken": 0,
	}
	var dressing := LandingDressing.new()
	var none: Dictionary[Vector2i, int] = {}
	dressing.build(none)
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var problem: String = ""
	if dressing._larder_crate.visible:
		problem = "Crate prop must be hidden before due day."
	GameClock.elapsed_days = 9.25  # day 10 >= 7 + 3
	GameState.larder_changed.emit()
	if problem == "" and not dressing._larder_crate.visible:
		problem = "Crate prop must show when harvest is waiting."
	GameState.larder_state["stage"] = 6
	GameState.larder_state["harvests_taken"] = 1
	GameState.larder_changed.emit()
	if problem == "" and dressing._larder_crate.visible:
		problem = "Crate prop must hide once harvest is taken."
	dressing.get_parent().remove_child(dressing)
	dressing.free()
	GameState.larder_state = held_state
	GameClock.elapsed_days = held_days
	return problem


func test_protocol_pin() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


## The complete_now fallback: the larder_export quest is not on the books (and, separately, the
## larder quest is not marked done) at export time. The Sunsetting call still posts exactly once,
## and no offer line follows the export.
func test_export_delivers_sunsetting_once_when_the_quest_is_not_on_the_books() -> String:
	for drop_larder: bool in [false, true]:
		var problem: String = _with_farm(func(farm: GameStateScript, commands: Node) -> String:
			var setup_err: String = _release_larder(farm, commands)
			if setup_err != "":
				return setup_err
			GameClock.elapsed_days += float(GameState.LARDER_HARVEST_DAYS)
			_park_at_pad(farm, HOST)
			if commands.execute(HOST, &"larder_harvest", []) != "":
				return "Setup: harvest."
			farm.quest_state.erase(GameState.QUEST_LARDER_EXPORT)
			if drop_larder:
				farm.quest_state.erase("larder")
			var offer: String = QuestEngine.phone_line("npcs/odalys/quests/larder_export_offer")
			var sunsetting: String = QuestEngine.phone_line("npcs/odalys/quests/larder_export_done")
			var larder_offer: String = QuestEngine.phone_line("npcs/odalys/quests/larder_offer")
			var larder_done: String = QuestEngine.phone_line("npcs/odalys/quests/larder_done")
			if offer == "" or sunsetting == "" or larder_offer == "" or larder_done == "":
				return "Setup: the Odalys phone lines must resolve (drop_larder=%s)." % drop_larder
			var offers_before: int = _lines_with(farm, offer)
			if offers_before < 1:
				return "Setup: the export offer must have posted before the export (drop_larder=%s)." % drop_larder
			if _lines_with(farm, sunsetting) != 0:
				return "Setup: Sunsetting must not have posted before the export (drop_larder=%s)." % drop_larder
			var larder_before: Array[int] = [_lines_with(farm, larder_offer), _lines_with(farm, larder_done)]
			_park_at_terminal(farm, HOST)
			if commands.execute(HOST, &"larder_export", []) != "":
				return "Export must succeed with the quest off the books (drop_larder=%s)." % drop_larder
			if not QuestEngine.is_done(farm, GameState.QUEST_LARDER_EXPORT):
				return "complete_now must have finished the quest right at the export (drop_larder=%s)." % drop_larder
			if _lines_with(farm, sunsetting) != 1:
				return "Sunsetting must post once (drop_larder=%s), got %d." % [drop_larder, _lines_with(farm, sunsetting)]
			if _lines_with(farm, offer) != offers_before:
				return "No offer line may follow the export (drop_larder=%s)." % drop_larder
			farm.update_quests()
			farm.update_quests()
			if _lines_with(farm, sunsetting) != 1 or _lines_with(farm, offer) != offers_before:
				return "Later quest passes must not repeat Sunsetting or offer the quest (drop_larder=%s)." % drop_larder
			# The gate bypass: with the larder quest on the books it must not replay its lines. With it
			# dropped, the normal path may re-run it, but never after Sunsetting.
			if not drop_larder and (_lines_with(farm, larder_offer) != larder_before[0] or _lines_with(farm, larder_done) != larder_before[1]):
				return "The larder offer and done lines must not post across the export."
			var sunset_at: int = -1
			var last_larder: int = -1
			for i: int in farm.phone_log.size():
				if farm.phone_log[i].contains(sunsetting):
					sunset_at = i
				if farm.phone_log[i].contains(larder_offer) or farm.phone_log[i].contains(larder_done):
					last_larder = i
			if last_larder > sunset_at:
				return "A larder line posted after Sunsetting (drop_larder=%s)." % drop_larder
			return ""
		)
		if problem != "":
			return problem
	return ""


## complete_now's silent-false paths: an unknown quest and an already-done quest pay nothing and
## post nothing (the data_problem path returns the same false before any state is touched).
func test_complete_now_refuses_unknown_and_done_quests_silently() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var present: Array[String] = [HOST]
		var phone_before: int = farm.phone_log.size()
		var credits_before: int = farm.credits
		if QuestEngine.complete_now(farm, "no_such_quest_for_complete_now", present):
			return "An unknown quest must not complete."
		if farm.quest_state.has("no_such_quest_for_complete_now"):
			return "An unknown quest must leave no entry behind."
		farm.quest_state[EXPORT_QUEST] = {"done": 1, "steps_done": [], "players": [HOST]}
		if QuestEngine.complete_now(farm, EXPORT_QUEST, present):
			return "A done quest must not complete twice."
		if farm.phone_log.size() != phone_before or farm.credits != credits_before:
			return "A refused complete_now must post and pay nothing."
		return ""
	)
