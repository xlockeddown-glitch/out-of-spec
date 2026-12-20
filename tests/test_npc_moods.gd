extends RefCounted

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const FIRST: String = "player_1"
const SECOND: String = "player_2"


func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(424242)
	return farm


func _friendship(farm: Node, who: String) -> int:
	return int(NpcMoods.bond(farm, "bram", who)["friendship"])


func test_shipped_characters_validate() -> String:
	for id: String in NpcMoods.IDS:
		var character: Dictionary = NpcMoods.definition(id)
		var problem: String = NpcMoods.problem(character)
		if problem != "":
			return "%s: %s" % [id, problem]
		if character["id"] != id:
			return "Character id does not match its file: " + id
	return ""


func test_broken_character_files_are_refused() -> String:
	var original: Dictionary = NpcMoods.definition("bram")
	var edits: Array[Array] = [
		["unknown top key", func(c: Dictionary) -> void: c["typo"] = 1],
		["missing normal mood", func(c: Dictionary) -> void: c["normal_mood"] = "absent"],
		["bad drift", func(c: Dictionary) -> void: c["drift"] = 1.5],
		["bad price scale", func(c: Dictionary) -> void: c["moods"]["steady"]["price_scale"] = 1.06],
		["bad daily total", func(c: Dictionary) -> void: c["daily"][0]["chance"] = 100],
		["unknown mood", func(c: Dictionary) -> void: c["daily"][0]["mood"] = "absent"],
		["unknown event", func(c: Dictionary) -> void: c["triggers"][0]["on"] = "power_failure"],
		["bad is value", func(c: Dictionary) -> void: c["triggers"][0]["is"] = "great"],
		["unknown crop", func(c: Dictionary) -> void: c["gifts"]["liked"] = ["absent"]],
		["missing reply fallback", func(c: Dictionary) -> void: c["choices"][0]["replies"].erase("steady")],
		["unknown nested key", func(c: Dictionary) -> void: c["daily"][0]["typo"] = 1],
		["bad cross-character mood", func(c: Dictionary) -> void: c["triggers"].append({"on": "npc_mood", "npc": "lin", "is": "absent", "mood": "grumpy", "strength": 1, "friendship": 0, "reason": "Test"})],
		["bad world friendship", func(c: Dictionary) -> void: c["triggers"].append({"on": "storm", "mood": "grumpy", "strength": 1, "friendship": 1, "reason": "Test"})],
	]
	for edit: Array in edits:
		var broken: Dictionary = original.duplicate(true)
		edit[1].call(broken)
		if NpcMoods.problem(broken) == "":
			return "Accepted " + str(edit[0])
	return ""


func test_old_save_defaults_and_read_api() -> String:
	var farm: GameStateScript = _farm()
	var old: Dictionary = farm.farm_to_dict()
	old.erase("npc_moods")
	old.erase("npc_bonds")
	NpcMoods.event(farm, "talk", "", FIRST, "bram")
	var problem: String = farm.farm_from_dict(old)
	if problem == "" and (not farm.npc_moods.is_empty() or not farm.npc_bonds.is_empty()):
		problem = "Missing fields must clear to empty tables."
	var bram: Dictionary = farm.npc_mood("bram")
	var character: Dictionary = NpcMoods.definition("bram")
	if problem == "" and (bram.size() != 5 or bram["mood"] != character["normal_mood"] or bram["strength"] != 0 or not farm.npc_mood("nobody").is_empty()):
		problem = "Read API did not return the implicit normal mood."
	farm.free()
	return problem


func test_round_trip_and_json_whole_number_cleaning() -> String:
	var source: GameStateScript = _farm()
	var target: GameStateScript = _farm()
	NpcMoods.event(source, "gift", "liked", FIRST, "bram")
	var own: Dictionary = NpcMoods.bond(source, "bram", FIRST)
	own["offer"] = {"id": "test_quest", "day": 1}
	own["declined"]["older_quest"] = 1
	var data: Dictionary = bytes_to_var(var_to_bytes(source.farm_to_dict()))
	data["npc_moods"] = JSON.parse_string(JSON.stringify(data["npc_moods"]))
	data["npc_bonds"] = JSON.parse_string(JSON.stringify(data["npc_bonds"]))
	var problem: String = target.farm_from_dict(data)
	if problem == "" and (source.npc_moods != target.npc_moods or source.npc_bonds != target.npc_bonds):
		problem = "NPC state differs after load."
	if problem == "" and (not target.npc_moods["bram"]["strength"] is int or not target.npc_bonds[FIRST]["bram"]["memory"][0]["day"] is int or not target.npc_bonds[FIRST]["bram"]["offer"]["day"] is int):
		problem = "Whole JSON floats were not cleaned to integers."
	var malformed: Dictionary = source.farm_to_dict()
	malformed["npc_bonds"][FIRST]["bram"]["friendship"] = 101
	if problem == "" and target.farm_dict_problem(malformed) == "":
		problem = "Accepted an out-of-range saved friendship."
	malformed = source.farm_to_dict()
	malformed["npc_moods"]["bram"]["strength"] = 1.5
	if problem == "" and target.farm_dict_problem(malformed) == "":
		problem = "Accepted a fractional saved strength."
	source.free()
	target.free()
	return problem


func test_repeated_triggers_and_two_players() -> String:
	var farm: GameStateScript = _farm()
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 10.0
	NpcMoods.event(farm, "calibration", "good", FIRST)
	var first_mood: Dictionary = farm.npc_mood("bram")
	var first_friendship: int = _friendship(farm, FIRST)
	NpcMoods.event(farm, "calibration", "good", FIRST)
	var problem: String = ""
	if farm.npc_mood("bram") != first_mood or _friendship(farm, FIRST) != first_friendship:
		problem = "Repeated calibration farmed mood or friendship."
	NpcMoods.event(farm, "calibration", "good", SECOND)
	if problem == "" and (farm.npc_mood("bram") != first_mood or _friendship(farm, SECOND) != first_friendship or first_friendship <= 0):
		problem = "Second player should earn their own friendship but share the mood."
	for repeat: int in 3:
		NpcMoods.event(farm, "talk", "", FIRST, "bram")
		NpcMoods.event(farm, "choice", "ask_day", FIRST, "bram")
		NpcMoods.event(farm, "gift", "liked", FIRST, "bram")
		NpcMoods.event(farm, "repair", "", FIRST)
	var own: Dictionary = NpcMoods.bond(farm, "bram", FIRST)
	if problem == "" and (own["friendship"] != NpcMoods.MAX_GAIN or own["memory"].size() != 1 or _friendship(farm, SECOND) != first_friendship):
		problem = "Daily gain cap, memory deduplication or independent friendship failed."
	NpcMoods.event(farm, "gift", "disliked", FIRST, "bram")
	var after_loss: int = _friendship(farm, FIRST)
	NpcMoods.event(farm, "gift", "disliked", FIRST, "bram")
	NpcMoods.event(farm, "gift", "neutral", FIRST, "bram")
	if problem == "" and (after_loss >= NpcMoods.MAX_GAIN or _friendship(farm, FIRST) != after_loss or own["gained"] != NpcMoods.MAX_GAIN):
		problem = "Loss applied twice or reopened the positive gain cap."
	GameClock.elapsed_days += 1.0
	NpcMoods.event(farm, "talk", "", FIRST, "bram")
	if problem == "" and _friendship(farm, FIRST) <= after_loss:
		problem = "A new day should allow friendship gains again."
	GameClock.elapsed_days = elapsed
	farm.free()
	return problem


func test_mood_strength_arithmetic() -> String:
	var character: Dictionary = NpcMoods.definition("bram")
	var state: Dictionary = NpcMoods._normal(character)
	NpcMoods._move(state, character, {"mood": "grumpy", "strength": 40, "reason": "A"})
	NpcMoods._move(state, character, {"mood": "grumpy", "strength": 80, "reason": "B"})
	if state["mood"] != "grumpy" or state["strength"] != 100 or state["reason"] != "B":
		return "Same mood must add and cap strength."
	NpcMoods._move(state, character, {"mood": "cheerful", "strength": 80, "reason": "C"})
	if state["mood"] != "grumpy" or state["strength"] != 20 or state["reason"] != "C":
		return "Competing mood must reduce strength."
	NpcMoods._move(state, character, {"mood": "cheerful", "strength": 30, "reason": "D"})
	if state["mood"] != "cheerful" or state["strength"] != 10 or state["reason"] != "D":
		return "Competing mood must take over with the remaining strength."
	NpcMoods._move(state, character, {"mood": "steady", "strength": 99, "reason": "E"})
	return "" if state["mood"] == "steady" and state["strength"] == 0 and state["reason"] == "E" else "Normal trigger failed to calm the mood."


func test_dawn_drift_and_seeded_daily_roll() -> String:
	var farm: GameStateScript = _farm()
	var other: GameStateScript = _farm()
	var character: Dictionary = NpcMoods.definition("bram")
	var drift: int = int(character["drift"])
	var chance: int = 0
	for entry: Dictionary in character["daily"]:
		chance += int(entry["chance"])
	var quiet_day: int = 0
	var roll_day: int = 0
	for day: int in range(2, 1000):
		if Weather.storm_on(farm.world_seed, day):
			continue
		var roll: int = QuestEngine.daily_roll(farm.world_seed, day, "bram") % 100
		if roll >= chance and quiet_day == 0:
			quiet_day = day
		if roll < chance and roll_day == 0:
			roll_day = day
		if quiet_day != 0 and roll_day != 0:
			break
	var problem: String = ""
	var initial: Dictionary = NpcMoods._normal(character)
	initial["mood"] = "grumpy"
	initial["strength"] = drift + 1
	farm.npc_moods["bram"] = initial
	var rng_before: int = farm.rng.state
	NpcMoods.dawn(farm, quiet_day)
	if farm.npc_mood("bram")["strength"] != 1:
		problem = "Dawn did not subtract drift."
	NpcMoods.dawn(farm, quiet_day)
	if problem == "" and (farm.npc_mood("bram")["mood"] != character["normal_mood"] or farm.npc_mood("bram")["reason"] != character["moods"][character["normal_mood"]]["reason"]):
		problem = "Zero strength must restore normal mood and reason."
	farm.npc_moods.clear()
	NpcMoods.dawn(farm, roll_day)
	NpcMoods.dawn(other, roll_day)
	if problem == "" and (farm.npc_moods != other.npc_moods or farm.npc_mood("bram")["strength"] == 0 or farm.rng.state != rng_before):
		problem = "Daily roll must be seeded and independent of the host RNG."
	farm.free()
	other.free()
	return problem


func test_guest_read_only_and_sync_mapping() -> String:
	var host: GameStateScript = _farm()
	var guest: GameStateScript = _farm()
	var elapsed: float = GameClock.elapsed_days
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var open: bool = SaveGame.farm_open
	NpcMoods.event(host, "gift", "liked", FIRST, "bram")
	var bytes: PackedByteArray = FarmSync.capture(host)
	var old_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var problem: String = FarmSync.join(bytes, guest)
	if problem == "" and (guest.npc_mood("bram") != host.npc_mood("bram") or guest.npc_bonds != host.npc_bonds):
		problem = "Guest read a different result after joining."
	FarmCommands.guest = false
	NpcMoods.event(host, "talk", "", SECOND, "bram")
	bytes = FarmSync.capture(host)
	var notified: Array = []
	guest.npc_moods_changed.connect(func() -> void: notified.append(true))
	FarmCommands.guest = true
	if problem == "":
		problem = FarmSync.update(bytes, guest)
	if problem == "" and (guest.npc_bonds != host.npc_bonds or notified.size() != 1):
		problem = "Guest did not receive the updated bond and mood signal."
	NpcMoods.event(guest, "gift", "disliked", FIRST, "bram")
	NpcMoods.dawn(guest, GameClock.get_day_index() + 1)
	if problem == "" and (guest.npc_mood("bram") != host.npc_mood("bram") or guest.npc_bonds != host.npc_bonds):
		problem = "Guest attempted to change synced NPC state."
	FarmCommands.guest = old_guest
	GameClock.elapsed_days = elapsed
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	SaveGame.farm_open = open
	host.free()
	guest.free()
	return problem


func test_dawn_uses_mood_snapshot() -> String:
	var farm: GameStateScript = _farm()
	var quiet_day: int = 0
	for day: int in range(2, 1000):
		if Weather.storm_on(farm.world_seed, day) or Weather.season_for_day(day) != Weather.season_for_day(day - 1):
			continue
		var quiet: bool = true
		for id: String in NpcMoods.IDS:
			var chance: int = 0
			for entry: Dictionary in NpcMoods.definition(id)["daily"]:
				chance += int(entry["chance"])
			quiet = quiet and QuestEngine.daily_roll(farm.world_seed, day, id) % 100 >= chance
		if quiet:
			quiet_day = day
			break
	var bram: Dictionary = NpcMoods.definition("bram")
	farm.npc_moods["bram"] = {"mood": "grumpy", "strength": 100, "reason": "Test", "fired": {}}
	NpcMoods.dawn(farm, quiet_day)
	var problem: String = ""
	if quiet_day == 0 or farm.npc_mood("bram")["strength"] != 100 - int(bram["drift"]) or farm.npc_mood("lin")["mood"] != "frazzled":
		problem = "Lin must react to Bram's post-drift mood."
	if problem == "" and farm.npc_mood("kestrel")["mood"] != NpcMoods.definition("kestrel")["normal_mood"]:
		problem = "Kestrel must see Lin's snapshot mood before Lin's reaction to Bram."
	if problem == "" and not farm.npc_bonds.is_empty():
		problem = "Dawn world events gave someone friendship."
	farm.free()
	return problem


func test_memory_length_and_guest_removal() -> String:
	var farm: GameStateScript = _farm()
	var elapsed: float = GameClock.elapsed_days
	farm.guest_ids["test_guest"] = SECOND
	farm.next_player_number = 3
	for day: int in range(1, NpcMoods.MAX_MEMORY + 3):
		GameClock.elapsed_days = float(day - 1)
		NpcMoods.event(farm, "gift", "liked", SECOND, "bram")
	NpcMoods.event(farm, "talk", "", FIRST, "bram")
	var history: Array = NpcMoods.bond(farm, "bram", SECOND)["memory"]
	var problem: String = ""
	if history.size() != NpcMoods.MAX_MEMORY or history[0]["day"] != 3 or history.back()["day"] != NpcMoods.MAX_MEMORY + 2:
		problem = "Memory must retain the six newest entries."
	var notified: Array = []
	farm.npc_moods_changed.connect(func() -> void: notified.append(true))
	farm._forget_a_guest([FIRST])
	if problem == "" and (farm.npc_bonds.has(SECOND) or not farm.npc_bonds.has(FIRST) or notified.size() != 1):
		problem = "Forgetting a player must drop their bond and notify readers."
	GameClock.elapsed_days = elapsed
	farm.free()
	return problem


func test_non_player_events_do_not_give_friendship() -> String:
	var farm: GameStateScript = _farm()
	farm.robots["robot_test"] = {}
	NpcMoods.event(farm, "calibration", "good", GameState.MANAGER_ID)
	NpcMoods.event(farm, "calibration", "good", "robot_test")
	NpcMoods.event(farm, "storm", "", FIRST)
	var problem: String = "" if farm.npc_bonds.is_empty() else "Manager, robot or world event gained a bond."
	farm.free()
	return problem
