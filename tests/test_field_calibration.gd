extends RefCounted
## A calibration made in a zone and the `field_calibrated` quest check (slice 218).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const ICE: String = "ice_caves"
const QUEST: String = "window_dressing"
const STEP: Dictionary = { "check": "field_calibrated", "before_window": "phobos" }


## Runs `body` with a farm, two players, only the shipped Window Dressing, and the clock
## 0.1 day after a Phobos window opened (so it is shut, and the next is 11 h after the last).
func _run(body: Callable) -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	table["quests"] = { StringName(QUEST): shipped[StringName(QUEST)] }
	GameClock.elapsed_days = _window_start(0.0) + 0.1
	CoopSession.players.assign([HOST, GUEST])
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(78)
	gs.reset_credibility()
	gs.local_player_id = HOST
	var out: Variant = body.call(gs)
	gs.free()
	table["quests"] = shipped
	FarmCommands.guest = false
	CoopSession.players.assign(saved_players)
	GameClock.elapsed_days = saved_day
	return out if out is String else "The test stopped early or did not return a String."


func _window_start(after: float) -> float:
	return float(Shuttle.next_window("phobos", after)["start"])


func _place(gs: GameStateScript, who: String, zone: String, depth: int = 0) -> void:
	gs.player_places[who] = [zone, depth]


## An instrument the bench takes now from `who`, or "".
func _bench_id(gs: GameStateScript, who: String) -> String:
	for id: String in gs.bench_unit_ids():
		if gs.bench_problem(id, who) == "":
			return id
	return ""


func _bench(gs: GameStateScript, who: String) -> String:
	var id: String = _bench_id(gs, who)
	if id == "":
		return "No instrument the bench takes."
	var record: Dictionary = gs.calibrate_at_bench(id, who)
	return "" if not record.is_empty() and not record.get("refused", false) else "Refused: %s" % [record]


func _passes(gs: GameStateScript, who: String, zone: String = "") -> bool:
	var step: Dictionary = STEP.merged({ "zone": zone }) if zone != "" else STEP
	return QuestEngine.check_value(gs, step, [], who) == 1


## The Larder wing's setup: docked crate, in the wing, a reference ready.
func _wing(gs: GameStateScript, who: String) -> void:
	_place(gs, who, Shuttle.PHOBOS)
	gs._on_phobos_deck[who] = PhobosDepth.DEPTH + 1
	gs.larder_state["crate"] = "at_dock"
	var reference: DriftingSensor = gs.get_sensor(GameState.LARDER_REFERENCE_KINDS["gauge"][0])
	gs.owned_standards.get_or_add(reference.calibrated_by, GameClock.get_day_index())
	gs._issue_certificate(reference.calibrated_by, GameClock.get_day_index(), null, 0.0, false, "the maker", "MKR")
	reference.last_cal_day = GameClock.get_day_index()
	reference.cal_due_day = GameClock.get_day_index()


func test_a_zone_calibration_is_recorded_and_a_farm_one_is_not() -> String:
	return _run(func(gs: GameStateScript) -> String:
		for place: String in ["farm", "dome"]:
			_place(gs, HOST, place)
			var problem: String = _bench(gs, HOST)
			if problem != "":
				return "Setup at %s: %s" % [place, problem]
		if not gs.field_calibrations.is_empty():
			return "A calibration at the farm or the dome was recorded: %s" % [gs.field_calibrations]
		_place(gs, HOST, ICE, 2)
		var now: float = GameClock.elapsed_days
		var problem: String = _bench(gs, HOST)
		if problem != "":
			return "Control, in the caves: " + problem
		var entry: Dictionary = gs.field_calibrations.get(HOST, {}).get(ICE, {})
		if entry.get("depth") != 2 or not is_equal_approx(float(entry.get("at", -1.0)), now):
			return "The record is wrong: %s" % [gs.field_calibrations]
		if gs.field_calibrations.has(GUEST):
			return "It counted for the other player."
		# A new zone, so a wrongly recorded entry would show as a new key.
		var lava: String = "lava_tubes"
		_place(gs, HOST, lava, 0)
		if not gs.calibrate(GameState.STEERING_ID, HOST, false).has("instrument_id"):
			return "Setup: the remote zero did not run."
		if gs.field_calibrations[HOST].has(lava):
			return "A calibration with no standard was recorded: %s" % [gs.field_calibrations]
		if not gs.calibrate(GameState.STEERING_ID, GameState.MANAGER_ID, true).has("instrument_id"):
			return "Setup: the Manager's calibration did not run."
		if gs.field_calibrations.has(GameState.MANAGER_ID) or gs.field_calibrations[HOST].has(lava):
			return "The Manager's calibration was recorded: %s" % [gs.field_calibrations]
		if not gs.calibrate(GameState.STEERING_ID, HOST, true).has("instrument_id"):
			return "Control: a calibration with a standard did not run."
		return "" if gs.field_calibrations[HOST].has(lava) else "Control: a calibration with a standard in %s was not recorded." % lava)


func test_the_larder_wing_on_phobos_counts() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_wing(gs, HOST)
		var problem: String = gs.larder_calibrate("gauge", HOST)
		if problem != "":
			return "Setup: " + problem
		if gs.field_calibrations.get(HOST, {}).get(Shuttle.PHOBOS, {}).get("depth") != PhobosDepth.DEPTH:
			return "The Larder calibration was not recorded: %s" % [gs.field_calibrations]
		return "" if _passes(gs, HOST, Shuttle.PHOBOS) and not _passes(gs, HOST, ICE) else "The zone filter is wrong.")


func test_a_larder_calibration_sent_as_a_command_records_the_deck_and_loads() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var commands: Node = CommandsScript.new()
		commands.state = gs
		_wing(gs, HOST)
		gs._on_phobos_deck.erase(HOST)
		gs.quest_state[GameState.QUEST_LARDER] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		gs.lab_xp = gs.xp_for_level(60)
		(gs.action_counts.get_or_add(HOST, {}) as Dictionary)["reached_phobos"] = { "count": 1, "xp": 0 }
		var problem: String = ""
		for step: Array in [[&"enter_phobos_deep", []], [&"larder_wing_presence", [true]], [&"larder_calibrate", ["gauge"]]]:
			problem = str(commands.execute(HOST, step[0], step[1]))
			if problem != "":
				break
		commands.free()
		if problem != "":
			return "Setup: " + problem
		if gs.field_calibrations.get(HOST, {}).get(Shuttle.PHOBOS, {}).get("depth") != PhobosDepth.DEPTH:
			return "The command recorded: %s" % [gs.field_calibrations]
		# _wing docks the crate by hand; a whole farm load also wants its spiders counted.
		gs.larder_state["crate_count"] = GameState.LARDER_COLONY_SIZE
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		if FieldCalibration.problem(data["field_calibrations"]) != "":
			return "The save is refused: " + FieldCalibration.problem(data["field_calibrations"])
		for depth: int in [0, PhobosDepth.DEPTH]:
			if FieldCalibration.problem({ HOST: { Shuttle.PHOBOS: { "depth": depth, "at": 1.0 } } }) != "":
				return "Depth %d on Phobos must load." % depth
		var deep: Dictionary = { HOST: { Shuttle.PHOBOS: { "depth": PhobosDepth.DEPTH + 1, "at": 1.0 } } }
		if FieldCalibration.problem(deep) == "":
			return "A depth below the deck was taken."
		# The whole farm loads with the deck depth, and with the depth 0 of an old save.
		for depth: int in [PhobosDepth.DEPTH, 0]:
			data["field_calibrations"][HOST][Shuttle.PHOBOS]["depth"] = depth
			var loaded: GameStateScript = GameStateScript.new()
			loaded.build_registry()
			var refused: String = loaded.farm_from_dict(data.duplicate(true))
			var kept: Dictionary = loaded.field_calibrations.duplicate(true)
			loaded.free()
			if refused != "" or kept != data["field_calibrations"]:
				return "Loading depth %d gave '%s' and %s." % [depth, refused, kept]
		data["field_calibrations"] = deep
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var before: Dictionary = other.farm_to_dict()
		var why: String = other.farm_from_dict(data)
		var took: bool = other.farm_to_dict() != before
		other.free()
		return "" if why == FieldCalibration.problem(deep) and not took else "A farm below the deck loaded: '%s'." % why)


func test_the_check_holds_until_a_phobos_window_starts() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_place(gs, HOST, ICE)
		if _passes(gs, HOST):
			return "Passed with no calibration."
		var made: float = GameClock.elapsed_days
		var problem: String = _bench(gs, HOST)
		if problem != "":
			return problem
		var next: float = _window_start(made)
		for when: float in [made, next - 0.001]:
			GameClock.elapsed_days = when
			if not _passes(gs, HOST) or not _passes(gs, HOST, ICE):
				return "Not passing at %s, before the window at %s." % [when, next]
		for when: float in [next, next + 0.02, next + 3.0]:
			GameClock.elapsed_days = when
			if _passes(gs, HOST):
				return "Still passing at %s, after a window started at %s." % [when, next]
		GameClock.elapsed_days = next + 0.1
		_place(gs, HOST, ICE)
		problem = _bench(gs, HOST)
		if problem != "":
			return problem
		return "" if _passes(gs, HOST) else "A new calibration did not count.")


func test_a_calibration_made_while_a_window_is_open_counts_for_that_cycle() -> String:
	return _run(func(gs: GameStateScript) -> String:
		GameClock.elapsed_days = _window_start(0.0) + 0.01
		if not Shuttle.is_open("phobos", GameClock.elapsed_days):
			return "Setup: the window is not open."
		var made: float = GameClock.elapsed_days
		FieldCalibration.note(gs.field_calibrations, HOST, ICE, 0, made)
		GameClock.elapsed_days = made + 0.2
		if Shuttle.is_open("phobos", made + 0.2):
			return "Setup: the window is still open."
		if not _passes(gs, HOST):
			return "A calibration inside a window did not count after it shut."
		var next: float = _window_start(made)
		GameClock.elapsed_days = next - 0.001
		if not _passes(gs, HOST):
			return "A calibration inside a window went stale before the next one."
		GameClock.elapsed_days = next
		return "" if not _passes(gs, HOST) else "A calibration inside a window outlived the next one.")


func test_the_window_start_boundaries_agree_with_the_shuttle() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var start: float = _window_start(0.0)
		var next: float = _window_start(start)
		if not Shuttle.is_open("phobos", start) or next <= start:
			return "Setup: the shuttle's own maths disagrees."
		# Made exactly as a window starts: that window's cycle, so it lasts until the next start.
		FieldCalibration.note(gs.field_calibrations, HOST, ICE, 0, start)
		for when: float in [start, start + 0.01, next - 0.001]:
			GameClock.elapsed_days = when
			if not _passes(gs, HOST):
				return "A calibration made at a window start is stale at %s." % when
		GameClock.elapsed_days = next
		if _passes(gs, HOST) != not Shuttle.is_open("phobos", next):
			return "At the next start the check and Shuttle.is_open disagree."
		if _passes(gs, HOST):
			return "A calibration made at a window start survived the next start."
		# Made just before a start: the window after it has begun by the time it opens.
		gs.field_calibrations.clear()
		var before: float = next - 0.001
		FieldCalibration.note(gs.field_calibrations, HOST, ICE, 0, before)
		GameClock.elapsed_days = before
		if not _passes(gs, HOST):
			return "A calibration made just before a window is stale at once."
		GameClock.elapsed_days = next
		return "" if not _passes(gs, HOST) else "A calibration made just before a window survived its start.")


func test_the_zone_filter_and_other_players() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_place(gs, HOST, ICE)
		var problem: String = _bench(gs, HOST)
		if problem != "":
			return problem
		if not _passes(gs, HOST, ICE) or _passes(gs, HOST, "lava_tubes"):
			return "The zone filter is wrong."
		if _passes(gs, GUEST):
			return "The host's calibration counted for the guest."
		return "" if QuestEngine.check_value(gs, STEP, [], "") == 1 else "A farm quest does not count the host's.")


func test_a_save_keeps_the_records_and_an_old_save_has_none() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		old.erase("field_calibrations")
		_place(gs, HOST, ICE, 1)
		var problem: String = _bench(gs, HOST)
		if problem != "":
			return problem
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		for pair: Array in [[old, 0], [data, 1]]:
			var back: GameStateScript = GameStateScript.new()
			back.build_registry()
			back.set_world_seed(78)
			back.local_player_id = HOST
			# Stale state a load must clear.
			FieldCalibration.note(back.field_calibrations, GUEST, ICE, 0, GameClock.elapsed_days)
			problem = back.farm_dict_problem(pair[0])
			if problem == "":
				back.put_farm(pair[0])
				if pair[1] == 0 and not back.field_calibrations.is_empty():
					problem = "An old save kept stale records: %s" % [back.field_calibrations]
				if QuestEngine.check_value(back, STEP, [], HOST) != pair[1]:
					problem = "The loaded farm reads %d, not %d." % [QuestEngine.check_value(back, STEP, [], HOST), pair[1]]
			back.free()
			if problem != "":
				return problem
		return "")


func test_replacing_the_oldest_guest_leaves_room_for_a_field_record() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var here: Array[String] = [HOST, GUEST]
		FieldCalibration.note(gs.field_calibrations, HOST, ICE, 1, GameClock.elapsed_days)
		for i: int in gs.MAX_KNOWN_GUESTS:
			var who := "player_%d" % (i + 2)
			gs.guest_ids[str(i).sha256_text()] = who
			FieldCalibration.note(gs.field_calibrations, who, ICE, 1, GameClock.elapsed_days)
		gs.next_player_number = gs.MAX_KNOWN_GUESTS + 2
		if gs.field_calibrations.size() != FieldCalibration.MAX_PLAYERS:
			return "The book must start full."
		var newcomer := gs.let_in_guest("new", {}, here)
		if not FieldCalibration.note(gs.field_calibrations, newcomer, ICE, 1, GameClock.elapsed_days):
			return "The new guest must be able to calibrate."
		if gs.field_calibrations.has("player_3") or not gs.field_calibrations.has_all([HOST, GUEST, newcomer]):
			return "Only the absent guest's field record should go."
		return SaveGame.data_problem({"clock": {"elapsed_days": GameClock.elapsed_days}, "farm": gs.farm_to_dict()}))


func test_malformed_entries_are_refused_and_skipped() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var good: Dictionary = { "depth": 1, "at": 0.5 }
		if FieldCalibration.problem({ HOST: { ICE: good } }) != "":
			return "Control: a good table was refused: " + FieldCalibration.problem({ HOST: { ICE: good } })
		var bad: Array = [
			[], { "": { ICE: good } }, { HOST: [] }, { HOST: { "farm": good } }, { HOST: { "dome": good } },
			{ HOST: { "deimos": good } }, { HOST: { "nowhere": good } }, { HOST: { ICE: 3 } },
			{ HOST: { ICE: { "depth": 1 } } }, { HOST: { ICE: { "at": 0.5 } } },
			{ HOST: { ICE: { "depth": 1.5, "at": 0.5 } } }, { HOST: { ICE: { "depth": "1", "at": 0.5 } } },
			{ HOST: { ICE: { "depth": -1, "at": 0.5 } } }, { HOST: { ICE: { "depth": 1, "at": "soon" } } },
			{ HOST: { ICE: { "depth": 1, "at": NAN } } }, { HOST: { ICE: { "depth": 1, "at": INF } } },
			{ HOST: { ICE: { "depth": 1, "at": -2.0 } } }, { HOST: { ICE: { "depth": 99, "at": 0.5 } } },
			{ HOST: { ICE: { "depth": 1, "at": 0.5, "extra": 1 } } },
		]
		for table: Variant in bad:
			if FieldCalibration.problem(table) == "":
				return "Accepted: %s" % [table]
		var crowd: Dictionary = {}
		for i: int in FieldCalibration.MAX_PLAYERS + 1:
			crowd["p%d" % i] = {}
		if FieldCalibration.problem(crowd) == "":
			return "Accepted too many players."
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		data["field_calibrations"] = { HOST: { ICE: { "depth": 1, "at": NAN } } }
		if gs.farm_dict_problem(data) == "":
			return "A save with a NaN time loaded."
		data["field_calibrations"] = { HOST: { ICE: { "depth": 1, "at": INF } } }
		if gs.farm_dict_problem(data) == "":
			return "A save with an infinite time loaded."
		data["field_calibrations"] = { HOST: { ICE: good } }
		if gs.farm_dict_problem(data) != "":
			return "Control: a good save was refused: " + gs.farm_dict_problem(data)
		# The check skips a bad entry and still sees a good one beside it.
		gs.field_calibrations = { HOST: { "lava_tubes": { "depth": 1, "at": NAN }, ICE: { "depth": 0, "at": GameClock.elapsed_days } } }
		if not _passes(gs, HOST):
			return "A bad entry hid a good one."
		gs.field_calibrations = { HOST: { "lava_tubes": { "depth": 1, "at": NAN }, "farm": { "depth": 0, "at": GameClock.elapsed_days } } }
		if _passes(gs, HOST):
			return "A bad entry passed."
		gs.field_calibrations = { HOST: "x" }
		return "" if not _passes(gs, HOST) else "A bad table passed.")


func test_the_validator_guards() -> String:
	return _run(func(_gs: GameStateScript) -> String:
		var shipped: Dictionary = DataManager._records[&"quests"]["quests"][StringName(QUEST)]
		if QuestEngine.data_problem(shipped) != "":
			return "The shipped quest: " + QuestEngine.data_problem(shipped)
		for good: Dictionary in [{ "before_window": "phobos" }, { "before_window": "phobos", "at_least": 1 }, { "before_window": "phobos", "zone": ICE },
				{ "before_window": "deimos", "zone": "phobos" }]:
			var quest: Dictionary = shipped.duplicate(true)
			quest["steps"] = [good.merged({ "id": "x", "text": "Calibrate.", "check": "field_calibrated" })]
			if QuestEngine.data_problem(quest) != "":
				return "Control: %s was refused: %s" % [good, QuestEngine.data_problem(quest)]
		for bad: Dictionary in [{ "before_window": "phobos", "zone": "farm" }, { "before_window": "phobos", "zone": "dome" },
				{ "before_window": "phobos", "zone": "nowhere" }, { "before_window": "phobos", "zone": "deimos" },
				{ "before_window": "phobos", "zone": 4 }, { "before_window": "phobos", "zone": BeltDepth.ZONE },
				{ "zone": ICE }, { "before_window": "phobos", "at_least": 2 }, { "before_window": "phobos", "at_least": "1" }, { "before_window": "earth" }, { "before_window": 3 }, { "before_window": "farm" }]:
			var quest: Dictionary = shipped.duplicate(true)
			quest["steps"] = [bad.merged({ "id": "x", "text": "Calibrate.", "check": "field_calibrated" })]
			if QuestEngine.data_problem(quest) == "":
				return "Step %s was accepted." % [bad]
			for when: String in ["field_calibrated", "not_field_calibrated"]:
				quest = shipped.duplicate(true)
				quest["offer"] = bad.merged({ "when": when })
				if QuestEngine.data_problem(quest) == "":
					return "Offer %s was accepted." % [bad]
				quest = shipped.duplicate(true)
				quest["closed_when"] = bad.merged({ "when": when })
				if QuestEngine.data_problem(quest) == "":
					return "closed_when %s was accepted." % [bad]
				quest = shipped.duplicate(true)
				quest["endings"] = [bad.merged({ "id": "e", "when": when, "phone": "Line." })]
				if QuestEngine.data_problem(quest) == "":
					return "Ending %s was accepted." % [bad]
		return "")


func test_the_quest_is_done_by_real_actions_and_a_guest_agrees() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var quest: Dictionary = DataManager._records[&"quests"]["quests"][StringName(QUEST)]
		if str(quest.get("giver")) != "vance" or not QuestEngine.step_text(quest["steps"][0]).contains("Phobos"):
			return "The shipped quest is not Vance's, or does not name Phobos."
		gs.lab_xp = gs.xp_for_level(12)
		update_offer(gs)
		if not gs.quest_state.has(QUEST):
			return "The quest was not offered after a visit to Phobos."
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var id: String = _bench_id(gs, GUEST)
		_place(gs, GUEST, ZonePresence.DOME)
		var at_farm: Variant = commands.execute(GUEST, &"calibrate_at_bench", [id])
		if not at_farm is Dictionary or at_farm.is_empty() or at_farm.get("refused", false):
			commands.free()
			return "Setup: the farm calibration did not run: %s" % [at_farm]
		if QuestEngine.is_done(gs, QUEST):
			commands.free()
			return "The farm calibration finished it: %s" % [at_farm]
		var xp: int = gs.lab_xp
		_place(gs, GUEST, ICE, 1)
		var answer: Variant = commands.execute(GUEST, &"calibrate_at_bench", [id])
		commands.free()
		if not answer is Dictionary or answer.get("refused", false) or answer.is_empty():
			return "The zone calibration did not run: %s" % [answer]
		if not QuestEngine.is_done(gs, QUEST):
			return "Not done: %s, %s" % [gs.quest_state.get(QUEST), gs.field_calibrations]
		var reward: int = int(quest["rewards"]["lab_xp"])
		if reward <= 0 or gs.lab_xp - xp < reward:
			return "The quest paid %d lab XP, not %d." % [gs.lab_xp - xp, reward]
		GameClock.elapsed_days += 3.0
		gs.update_quests()
		if not QuestEngine.is_done(gs, QUEST):
			return "The quest un-completed when the next window started."
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		guest.set_world_seed(78)
		guest.local_player_id = GUEST
		FarmCommands.guest = true
		var wrong: String = FarmSync.join(FarmSync.capture(gs), guest)
		if guest.field_calibrations.get(GUEST, {}).get(ICE, {}).get("depth") != 1 or not QuestEngine.is_done(guest, QUEST):
			wrong += " The guest's copy does not agree."
		FarmCommands.guest = false
		guest.free()
		return wrong)


func update_offer(gs: GameStateScript) -> void:
	gs._count_quest_action(HOST, gs.REACHED_PREFIX + Shuttle.PHOBOS)
	for i: int in 3:
		gs.update_quests()


func test_the_progress_text_names_the_window() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var text: String = QuestEngine.progress_text(gs, STEP, HOST)
		if not text.contains("Phobos") or not text.contains(Shuttle.window_line("phobos", GameClock.elapsed_days)):
			return "Progress text: " + text
		FieldCalibration.note(gs.field_calibrations, HOST, ICE, 0, GameClock.elapsed_days)
		text = QuestEngine.progress_text(gs, STEP, HOST)
		if not text.begins_with("Field calibration made") or text.contains("Ice Caves"):
			return "Done text: " + text
		var in_ice: Dictionary = STEP.merged({ "zone": ICE })
		var ice_name: String = QuestEngine._zone_name(ICE)
		if not QuestEngine.progress_text(gs, in_ice, HOST).contains(ice_name):
			return "A zone step's done text does not name its zone: " + QuestEngine.progress_text(gs, in_ice, HOST)
		var other: Dictionary = STEP.merged({ "zone": "lava_tubes" })
		text = QuestEngine.progress_text(gs, other, HOST)
		return "" if text.contains(QuestEngine._zone_name("lava_tubes")) and not text.contains(ice_name) and text.begins_with("Calibrate") else "Open zone text: " + text)
