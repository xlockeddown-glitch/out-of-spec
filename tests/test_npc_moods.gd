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
	if "tibby" not in NpcMoods.IDS or NpcRounds.has("tibby"):
		return "Tibby needs a character file and no round."
	for id: String in NpcMoods.IDS:
		var character: Dictionary = NpcMoods.definition(id)
		var problem: String = NpcMoods.problem(character)
		if problem != "":
			return "%s: %s" % [id, problem]
		if character["id"] != id:
			return "Character id does not match its file: " + id
		if NpcTalk.verb(id) != "Talk to " + character["name"]:
			return "Missing talk prompt for " + id
	return ""


## Counters a mood quest may ask for: every one can be done early in a game.
const MOOD_QUEST_COUNTERS: Array[String] = [
	"calibrate_player", "calibrate_found_oot", "calibrate_on_time", "till", "plant_crop", "harvest_in_spec",
	"sell_crop", "dig", "mine_fissure", "walk_on_foot", "drive_distance", "talk_npc", "gift_npc",
	"repair_rover", "repair_suit", "place_structure", "build_path", "build_fence", "build_light", "cook_basic", "lay_frontier_moss",
]


func test_shipped_mood_quests_can_be_reached() -> String:
	var problems: Array[String] = []
	for id: String in NpcMoods.IDS:
		var character: Dictionary = NpcMoods.definition(id)
		var quests: Array = character["quests"]
		# Tibby, Roz, Rick, Ondine, Nana Bea and Bunting have none: their stories have their own case (character_format.md).
		if id in ["tibby", "roz", "rill", "ondine", "nana", "bunting", "fizz", "otto", "pru", "odile", "merritt", "aurelia", "hester", "desmond", "ilse", "noor", "mungo", "winifred", "alf", "imogen", "marit", "ravi", "delphine", "lowell"]:
			if not quests.is_empty():
				problems.append("%s must have no mood quests" % id)
			continue
		if str(quests[0]["id"]) != "%s_mood_request" % id:
			problems.append("%s must offer its mood request first" % id)
		if quests.size() < 4 or quests.size() > 6:
			problems.append("%s has %d mood quests, not 4 to 6" % [id, quests.size()])
		for quest: Dictionary in quests:
			var gates: Dictionary = quest.get("gates", {})
			var moods: Array = gates.get("mood", {}).get("in", [])
			if moods.has(str(character["normal_mood"])):
				problems.append("%s offers a quest on an ordinary day" % quest["id"])
			if str(gates.get("mood", {}).get("npc", "")) != id or moods.is_empty():
				problems.append("%s is not gated on its giver's mood" % quest["id"])
			for mood: Variant in moods:
				if not character["moods"].has(mood):
					problems.append("%s waits for a mood %s does not have" % [quest["id"], id])
			if int(gates.get("friendship", {}).get("at_least", 0)) > int(character["friend_at"]):
				problems.append("%s asks for more than friendship %d" % [quest["id"], int(character["friend_at"])])
			for step: Dictionary in quest["steps"]:
				if str(step["check"]) == "counter" and not MOOD_QUEST_COUNTERS.has(str(step["counter"])):
					problems.append("%s counts %s, which a new farm cannot reach" % [quest["id"], step["counter"]])
				if step.get("counter") == "calibrate_player" and ("halfway" not in step.text or "traceable" not in step.text):
					problems.append("%s leaves out which gauges count" % quest.id)
				# A distance step must say the same meters the counter needs.
				var per_m: int = 0
				if str(step.get("counter", "")) == "walk_on_foot":
					per_m = 100
				elif str(step.get("counter", "")) == "drive_distance":
					per_m = 50
				if per_m > 0 and not str(step["text"]).contains(" %d meters" % (int(step["at_least"]) * per_m)):
					problems.append("%s says a different distance than its counter needs" % quest["id"])
				# A count step may only ask for a traceable soil probe calibration, which the bench gives from day one.
				if str(step["check"]) == "count" and (str(step.get("log", "")) != "cal_log" or str(step.get("where", {}).get("instrument_id", "")) != "soil_probe" or step.get("where", {}).get("traceable", false) != true):
					problems.append("%s counts a log entry a new farm may not reach" % quest["id"])
	return "; ".join(problems)


func test_shipped_choices_show_an_opinion_in_every_mood() -> String:
	var problems: Array[String] = []
	for id: String in NpcMoods.IDS:
		var character: Dictionary = NpcMoods.definition(id)
		for mood: String in character["moods"]:
			var shown: Array[String] = []
			for choice: Dictionary in character["choices"]:
				if (choice["moods"] as Array).is_empty() or (choice["moods"] as Array).has(mood):
					shown.append(str(choice["id"]))
			# The gift button takes the third place, so the first two are what always shows.
			if shown.size() < 2 or shown[0] != "ask_day" or not shown[1].begins_with("ask_about_"):
				problems.append("%s in %s opens with %s" % [id, mood, str(shown.slice(0, 2))])
	return "; ".join(problems)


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
		["qualified case event", func(c: Dictionary) -> void: c["triggers"].append({"on": "case_wrong", "is": "poor", "mood": "grumpy", "strength": 1, "friendship": 0, "reason": "Test"})],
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


func test_save_before_tibby() -> String:
	var farm: GameStateScript = _farm()
	NpcMoods.event(farm, "talk", "", FIRST, "bram")
	var old: Dictionary = farm.farm_to_dict()
	NpcMoods.event(farm, "quest_done", "", FIRST, "tibby")
	var problem: String = farm.farm_from_dict(old)
	if problem == "" and (farm.npc_mood("tibby").mood != "steady" or NpcMoods.bond(farm, "tibby", FIRST).friendship != 0 or _friendship(farm, FIRST) <= 0):
		problem = "A pre-shed save should keep Bram and default Tibby."
	farm.free()
	return problem


func test_tibby_reacts_only_to_her_case() -> String:
	var farm: GameStateScript = _farm()
	var problem: String = ""
	if NpcMoods.event(farm, "case_wrong", "", FIRST) or farm.npc_mood("tibby").mood != "steady":
		problem = "A wrong card needs a target."
	NpcMoods.event(farm, "case_wrong", "", FIRST, "tibby")
	if farm.npc_mood("tibby").mood != "frazzled":
		problem = "A wrong card should rattle Tibby."
	NpcMoods.dawn(farm, GameClock.get_day_index() + 1)
	if farm.npc_mood("tibby").mood != "steady":
		problem = "Tibby should settle by dawn."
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


func test_conversation_actions_through_host_commands() -> String:
	var farm: GameStateScript = _farm()
	var commands: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = farm
	var guest: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
	guest.state = _farm()
	guest.guest = true
	guest.remote = func(action: StringName, arguments: Array) -> Variant:
		return commands.execute(SECOND, action, arguments)
	var walkers: Node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	walkers.farm = farm
	walkers.session = CoopSession
	commands.walkers = walkers
	walkers.out[SECOND] = [2.0, 0.0, 0.0, 0.0, 0.0]
	var problems: Array[String] = []
	var liked: String = "biscuit_reed"
	farm.harvest_bin = [
		{"crop_id": liked, "in_spec": true, "advance": 3},
		{"crop_id": liked, "gift_id": "egg", "in_spec": true},
		{"crop_id": liked, "in_spec": true},
		{"crop_id": liked, "in_spec": false},
	]
	if await guest.request(&"talk_to_npc", ["bram"]) != "":
		problems.append("Guest talk failed.")
	if await guest.request(&"npc_choose", ["bram", "ask_day"]) != "":
		problems.append("Guest choice failed.")
	var before: Dictionary = farm.npc_mood("bram")
	var friendship: int = _friendship(farm, SECOND)
	commands.execute(SECOND, &"talk_to_npc", ["bram"])
	commands.execute(SECOND, &"npc_choose", ["bram", "ask_day"])
	if before != farm.npc_mood("bram") or friendship != _friendship(farm, SECOND) or friendship <= 0:
		problems.append("Repeated talk or choice farmed mood or friendship.")
	if commands.execute(FIRST, &"npc_choose", ["bram", "ask_day"]) != "" or _friendship(farm, FIRST) >= friendship:
		problems.append("The players should have different friendship.")
	walkers.out.erase(SECOND)
	walkers.riding[SECOND] = farm.ROVER
	if await guest.request(&"npc_gift", ["bram", liked]) != "" or farm.harvest_bin.size() != 3:
		problems.append("Guest gift must consume exactly one crop.")
	if farm.harvest_bin.size() == 3 and (int(farm.harvest_bin[0]["advance"]) != 3 or not farm.harvest_bin[1].has("gift_id") or farm.harvest_bin[2]["in_spec"]):
		problems.append("Gift removed a reserved or wrong crop.")
	var xp: int = farm.skill_xp("relationships", SECOND)
	if farm.action_count("gift_npc", SECOND) != 1 or xp <= int(DataManager.get_record(&"skills", "talk_npc", "xp_sources")["xp"]):
		problems.append("Gift did not give Relationships XP.")
	before = farm.npc_mood("bram")
	friendship = _friendship(farm, SECOND)
	if await guest.request(&"npc_gift", ["bram", liked]) == "" or farm.harvest_bin.size() != 3 or farm.skill_xp("relationships", SECOND) != xp or before != farm.npc_mood("bram") or friendship != _friendship(farm, SECOND):
		problems.append("A second gift was allowed or paid.")
	if commands.execute(FIRST, &"npc_gift", ["bram", liked]) != "" or farm.harvest_bin.size() != 2:
		problems.append("The other player's gift should be allowed.")
	if commands.execute(FIRST, &"npc_choose", ["bram", "absent"]) == "" or commands.problem(&"npc_gift", ["bram", liked, SECOND]) == "":
		problems.append("Invalid choice or forged player was accepted.")
	farm.harvest_bin.clear()
	var saved: Dictionary = farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or not NpcMoods.gifted_today(farm, "bram", SECOND):
		problems.append("The daily gift stamp did not survive a save.")
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	if farm.npc_gift("bram", liked, FIRST) == "" or farm.npc_choose("bram", "ask_day", FIRST) == "" or farm.talk_to_npc("lin", FIRST) == "":
		problems.append("Guest copy accepted a direct action.")
	FarmCommands.guest = was_guest
	walkers.free()
	guest.state.free()
	guest.free()
	commands.free()
	farm.free()
	return "\n".join(problems)


func test_choice_mood_and_friendship_requirements() -> String:
	var farm: GameStateScript = _farm()
	var choice: Dictionary = NpcMoods.definition("bram")["choices"][0]
	var original: Dictionary = choice.duplicate(true)
	choice["moods"] = ["cheerful"]
	choice["min_friendship"] = 2
	var problems: Array[String] = []
	if farm.npc_choose("bram", "ask_day", FIRST) == "":
		problems.append("A gated choice was available before talking.")
	farm.talk_to_npc("bram", FIRST)
	if farm.npc_choose("bram", "ask_day", FIRST) != "" or farm.npc_choose("bram", "ask_day", SECOND) == "":
		problems.append("Choice friendship must be checked for the acting player.")
	choice["moods"] = ["grumpy"]
	if farm.npc_choose("bram", "ask_day", FIRST) == "":
		problems.append("Choice mood gate was ignored.")
	choice.merge(original, true)
	farm.free()
	return "\n".join(problems)


func test_trade_success_hooks() -> String:
	var problems: Array[String] = []
	for action: Array in [["trade_buy", "buy_stone"], ["trade_sell", "sell_greens"], ["trade_barter", "barter_ore_ice"]]:
		var farm: GameStateScript = _farm()
		farm.credits = 1000
		farm.crystal_ore = 50
		farm.walk_collectibles["hydro_greens"] = 30
		farm.add_skill_xp(FIRST, "trading", farm.xp_for_level(16))
		if farm.call(action[0], "absent", 5, FIRST) == "" or not farm.npc_moods.is_empty():
			problems.append("Refused trade fired an event.")
		if farm.call(action[0], action[1], 5, FIRST) != "" or NpcMoods.bond(farm, "kestrel", FIRST)["friendship"] <= 0:
			problems.append("%s did not fire on success." % action[0])
		var mood: Dictionary = farm.npc_mood("kestrel")
		var bond: Dictionary = NpcMoods.bond(farm, "kestrel", FIRST).duplicate(true)
		farm.call(action[0], action[1], 5, FIRST)
		if farm.npc_mood("kestrel") != mood or NpcMoods.bond(farm, "kestrel", FIRST) != bond:
			problems.append("Repeat trade farmed the event.")
		farm.free()
	return "\n".join(problems)


func test_harvest_and_sale_events_and_quote() -> String:
	var farm: GameStateScript = _farm()
	var problems: Array[String] = []
	var cell := Vector3i(1, 0, 2)
	var crop_id: String = "lensberry"
	if not farm.harvest_crop(cell, FIRST).is_empty() or farm.sell_harvest_to_lin(FIRST) != 0 or not farm.npc_moods.is_empty():
		problems.append("An empty harvest or sale fired.")
	farm.plantings[cell] = {"crop_id": crop_id, "days_grown": int(farm.crop(crop_id)["growth_days"]), "out_of_band_days": 0}
	var entry: Dictionary = farm.harvest_crop(cell, FIRST)
	if entry.is_empty() or farm.npc_mood("lin")["mood"] != "pleased" or not farm.npc_bonds.is_empty():
		problems.append("Harvest should change Lin's mood without friendship.")
	var before: int = farm.credits
	var quote: int = farm.harvest_bin_value(SECOND)
	if quote != roundi(farm.crop_sale_price(entry) * farm.skill_factor("lin_price", SECOND) / 0.95):
		problems.append("Lin's friendly price was not applied.")
	if farm.sell_harvest_to_lin(SECOND) != quote or farm.credits != before + quote or NpcMoods.bond(farm, "lin", SECOND)["friendship"] <= 0:
		problems.append("Sale did not match its quote or fire the player event.")
	var mood: Dictionary = farm.npc_mood("lin")
	var bond: Dictionary = NpcMoods.bond(farm, "lin", SECOND).duplicate(true)
	farm.harvest_bin.append(entry)
	farm.sell_harvest_to_lin(SECOND)
	if farm.npc_mood("lin") != mood or NpcMoods.bond(farm, "lin", SECOND) != bond:
		problems.append("Repeat sale farmed the mood or bond.")
	farm.free()
	return "\n".join(problems)


func test_repair_price_and_event() -> String:
	var farm: GameStateScript = _farm()
	var problems: Array[String] = []
	farm.credits = 1000
	farm.gear_condition["rover"] = 50.0
	var job: Dictionary = MechRules.service(farm, "rover", FIRST)
	if farm.mech_repair("rover", "", FIRST) == "" or not farm.npc_moods.is_empty():
		problems.append("A repair without parts fired.")
	farm.parts["service_bracket"] = 5
	farm.npc_moods["bram"] = {"mood": "grumpy", "strength": 30, "reason": "Test", "fired": {}}
	var quote: int = MechRules.credit_cost(farm, job, FIRST, true)
	var before: int = farm.credits
	if quote != ceili(float(job["credits"]) * farm.skill_factor("repair_cost", FIRST) * 1.05) or farm.mech_repair("rover", "", FIRST) != "" or before - farm.credits != quote or _friendship(farm, FIRST) <= 0:
		problems.append("Repair quote, charge or event failed.")
	var mood: Dictionary = farm.npc_mood("bram")
	var bond: Dictionary = NpcMoods.bond(farm, "bram", FIRST).duplicate(true)
	# Slice 380: the first repair gave FIRST's rover its own condition, so wear that one.
	farm.rover_condition[farm.rover_for(FIRST)] = 50.0
	farm.mech_repair("rover", "", FIRST)
	if farm.npc_mood("bram") != mood or NpcMoods.bond(farm, "bram", FIRST) != bond:
		problems.append("Repeat repair farmed the event.")
	farm.free()
	return "\n".join(problems)


func test_flare_and_kestrel_purchase_price() -> String:
	var farm: GameStateScript = _farm()
	var saved: float = GameClock.elapsed_days
	var problems: Array[String] = []
	var id: String = "multi_source_calibrator"
	var fm: String = "field_meter_dc"
	farm.lab_gates_kept = farm.all_lab_gate_ids()
	farm.tier1_unlocked = true
	farm.credits = 100000
	farm.crystal_ore = 100
	GameClock.elapsed_days = farm._flare_start(int(farm._flare_number("first_day", 10.0))) + 1.0 / 24.0
	farm._note_flare_start(2.0 / 24.0)
	if farm.npc_mood("kestrel")["mood"] != "upbeat" or not farm.npc_bonds.is_empty():
		problems.append("Flare did not trigger a world mood.")
	farm.buy_standard(fm)
	farm.oirm_calibrate(fm, GameClock.get_day_index())
	farm.send_to_oirm(fm)
	farm.at_oirm.clear()
	var price: int = farm.standard_price_credits(id, SECOND)
	var before: int = farm.credits
	if price != roundi(farm.get_sensor(id).price_credits * 0.95) or farm.buy_from_kestrel(id, SECOND) != "" or before - farm.credits != price or NpcMoods.bond(farm, "kestrel", SECOND)["friendship"] <= 0:
		problems.append("Kestrel quote, charge or purchase event failed.")
	var mood: Dictionary = farm.npc_mood("kestrel")
	var bond: Dictionary = NpcMoods.bond(farm, "kestrel", SECOND).duplicate(true)
	if farm.buy_from_kestrel(id, SECOND) == "" or farm.npc_mood("kestrel") != mood or NpcMoods.bond(farm, "kestrel", SECOND) != bond:
		problems.append("A refused purchase changed the mood or bond.")
	GameClock.elapsed_days = saved
	farm.free()
	return "\n".join(problems)


func test_price_scale_caps_and_normal_prices() -> String:
	var farm: GameStateScript = _farm()
	var mood: Dictionary = NpcMoods.definition("bram")["moods"]["grumpy"]
	var original: float = float(mood["price_scale"])
	var problems: Array[String] = []
	for id: String in NpcMoods.IDS:
		if farm.npc_price_scale(id) != 1.0:
			problems.append("Normal mood changed a price.")
	farm.npc_moods["bram"] = {"mood": "grumpy", "strength": 30, "reason": "Test", "fired": {}}
	mood["price_scale"] = 1.5
	if farm.npc_price_scale("bram") != 1.05:
		problems.append("Upper scale cap failed.")
	mood["price_scale"] = 0.5
	if farm.npc_price_scale("bram") != 0.95:
		problems.append("Lower scale cap failed.")
	mood["price_scale"] = original
	farm.free()
	return "\n".join(problems)


func test_calibration_record_event() -> String:
	var farm: GameStateScript = _farm()
	var problems: Array[String] = []
	var record: Dictionary = farm.calibrate(farm.HYGROMETER_ID, FIRST)
	if record.is_empty() or record.get("refused", false):
		problems.append("Calibration fixture refused.")
	else:
		var good: bool = record["traceable"] and record["result"] == CalUncertainty.PASS
		var expected: String = "cheerful" if good else "grumpy"
		if farm.npc_mood("bram")["mood"] != expected:
			problems.append("Calibration record did not move the mood.")
	var mood: Dictionary = farm.npc_mood("bram")
	farm.calibrate(farm.HYGROMETER_ID, FIRST)
	if farm.npc_mood("bram") != mood:
		problems.append("Repeat calibration farmed mood.")
	farm.free()
	return "\n".join(problems)


func test_rescue_and_quest_payment_hooks() -> String:
	var farm: GameStateScript = _farm()
	var triggers: Array = NpcMoods.definition("lin")["triggers"]
	triggers.append({"on": "rescue", "mood": "pleased", "strength": 10, "friendship": 0, "reason": "Test"})
	triggers.append({"on": "quest_done", "mood": "pleased", "strength": 15, "friendship": 3, "reason": "Test"})
	var problems: Array[String] = []
	farm.rescue_from_tunnels(FIRST)
	if farm.npc_mood("lin")["strength"] != 10 or not farm.npc_bonds.is_empty():
		problems.append("Rescue did not fire as a world event.")
	var present: Array[String] = [FIRST, SECOND]
	if not QuestEngine.complete_now(farm, "first_water", present) or farm.npc_mood("lin")["strength"] != 25 or not farm.npc_bonds.is_empty():
		problems.append("Farm quest payment must move only its giver and credit no individual.")
	var quest: Dictionary = DataManager.get_record(&"quests", "a_small_companion", "quests")
	var entry: Dictionary = QuestEngine._accepted(farm, quest, present, SECOND)
	QuestEngine._finish(farm, quest, entry, present, SECOND)
	if NpcMoods.bond(farm, "lin", SECOND)["friendship"] != 3 or farm.npc_bonds.has(FIRST) or NpcMoods.bond(farm, "lin", SECOND)["memory"].is_empty():
		problems.append("Personal quest payment must credit its owner and giver only.")
	triggers.pop_back()
	triggers.pop_back()
	farm.free()
	return "\n".join(problems)


func test_storm_and_season_at_dawn() -> String:
	var farm: GameStateScript = _farm()
	var saved: float = GameClock.elapsed_days
	var problems: Array[String] = []
	var storm_day: int = 2
	while not Weather.storm_on(farm.world_seed, storm_day):
		storm_day += 1
	GameClock.elapsed_days = float(storm_day - 1)
	farm._on_day_started(storm_day)
	if farm._storm_dawn_day != storm_day:
		problems.append("The storm fixture did not reach the dawn notice.")
	for id: String in NpcMoods.IDS:
		var triggers: Array = NpcMoods.definition(id)["triggers"]
		for index: int in triggers.size():
			if triggers[index]["on"] == "storm" and farm.npc_moods[id]["fired"].get(str(index), -1) != storm_day:
				problems.append("%s did not react to the dawn storm." % id)
	var summer_day: int = 2
	while Weather.season_for_day(summer_day) != &"summer":
		summer_day += 1
	GameClock.elapsed_days = float(summer_day - 1)
	farm._on_day_started(summer_day)
	var kestrel_triggers: Array = NpcMoods.definition("kestrel")["triggers"]
	for index: int in kestrel_triggers.size():
		if kestrel_triggers[index]["on"] == "season" and farm.npc_moods["kestrel"]["fired"].get(str(index), -1) != summer_day:
			problems.append("The season change did not fire.")
	GameClock.elapsed_days += 1.0
	farm._on_day_started(summer_day + 1)
	for index: int in kestrel_triggers.size():
		if kestrel_triggers[index]["on"] == "season" and farm.npc_moods["kestrel"]["fired"].get(str(index), -1) != summer_day:
			problems.append("Season event repeated during the same season.")
	GameClock.elapsed_days = saved
	farm.free()
	return "\n".join(problems)


func test_distance_requests_start_at_acceptance_between_xp_awards() -> String:
	var farm: GameStateScript = _farm()
	var problems: Array[String] = []
	for id: String in ["bram_leg_work", "bram_running_fit"]:
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		var walking: bool = id == "bram_leg_work"
		if walking:
			farm.add_walk_distance(90.0, FIRST)
		else:
			farm.add_rover_usage(40.0, FIRST)
		QuestEngine.accept_offer(farm, quest, FIRST)
		var problem: String = farm.farm_from_dict(farm.farm_to_dict().duplicate(true))
		if problem != "":
			problems.append(problem)
			break
		farm.update_quests_on_load()
		# Ten meters earns XP. The first full stretch of the request still lies ahead.
		if walking:
			farm.add_walk_distance(10.0, FIRST)
		else:
			farm.add_rover_usage(10.0, FIRST)
		farm.update_quests([FIRST], false)
		if not farm.player_quest_state[FIRST][id].shown.is_empty():
			problems.append(id + " counted distance from before the offer.")
		if walking:
			farm.add_walk_distance(389.0, FIRST)
		else:
			farm.add_rover_usage(489.0, FIRST)
		if QuestEngine.is_done(farm, id, FIRST):
			problems.append(id + " finished a meter early.")
		if walking:
			farm.add_walk_distance(1.0, FIRST)
		else:
			farm.add_rover_usage(1.0, FIRST)
		if not QuestEngine.is_done(farm, id, FIRST):
			problems.append(id + " missed the last meter between XP awards.")
	farm.free()
	return "; ".join(problems)


func test_mood_quest_offer_lifecycle() -> String:
	var farm: GameStateScript = _farm()
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var id: String = "bram_mood_request"
	var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
	var problems: Array[String] = []
	NpcMoods.bond(farm, "bram", FIRST, true)["friendship"] = 2
	if not farm.npc_mood_quest("bram", FIRST).is_empty():
		problems.append("Mood gate failed.")
	farm.npc_moods["bram"] = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
	if farm.npc_mood_quest("bram", FIRST).get("id") != id or not farm.npc_mood_quest("bram", SECOND).is_empty():
		problems.append("Friendship gate failed.")
	farm.update_quests([FIRST, SECOND])
	if farm.player_quest_state.get(FIRST, {}).has(id):
		problems.append("Explicit quest was auto-accepted.")
	var commands: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = farm
	var guest: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
	guest.state = _farm()
	guest.guest = true
	guest.remote = func(action: StringName, arguments: Array) -> Variant:
		return commands.execute(SECOND, action, arguments)
	var walkers: Node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	walkers.farm = farm
	walkers.session = CoopSession
	commands.walkers = walkers
	walkers.out[SECOND] = [2.0, 0.0, 0.0, 0.0, 0.0]
	NpcMoods.bond(farm, "bram", SECOND, true)["friendship"] = 2
	var triggers: Array = NpcMoods.definition("bram")["triggers"]
	triggers.append({"on": "quest_declined", "mood": "cheerful", "strength": 5, "friendship": 2, "reason": "Test"})
	if await guest.request(&"npc_offer_seen", ["bram"]) != "" or await guest.request(&"decline_mood_quest", [id]) != "":
		problems.append("Guest seen or decline failed.")
	var bond: Dictionary = NpcMoods.bond(farm, "bram", SECOND).duplicate(true)
	var mood: Dictionary = farm.npc_mood("bram")
	if bond["memory"].is_empty() or bond["memory"].back()["kind"] != "quest_declined":
		problems.append("Decline memory missing.")
	if await guest.request(&"decline_mood_quest", [id]) == "" or await guest.request(&"accept_mood_quest", [id]) == "" or NpcMoods.bond(farm, "bram", SECOND) != bond or farm.npc_mood("bram") != mood:
		problems.append("Decline could be farmed or undone today.")
	triggers.pop_back()
	if farm.npc_offer_seen("bram", FIRST) != "":
		problems.append("Host seen failed.")
	var saved: Dictionary = farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or NpcMoods.bond(farm, "bram", FIRST)["offer"].get("id") != id or not farm.npc_mood_quest("bram", SECOND).is_empty():
		problems.append("Seen or declined state did not survive load.")
	GameClock.elapsed_days = 1
	farm.npc_moods["bram"] = {"mood": "grumpy", "strength": 100, "reason": "Test", "fired": {}}
	triggers.append({"on": "quest_ignored", "mood": "grumpy", "strength": 5, "friendship": 1, "reason": "Test"})
	var friendship_before: int = _friendship(farm, FIRST)
	NpcMoods.dawn(farm, 2)
	if _friendship(farm, FIRST) != friendship_before + 1 or farm.npc_moods["bram"]["fired"].get(str(triggers.size() - 1)) != 2:
		problems.append("Ignored trigger did not run.")
	var after_dawn: int = _friendship(farm, FIRST)
	NpcMoods.dawn(farm, 2)
	if _friendship(farm, FIRST) != after_dawn:
		problems.append("Ignored offer was counted twice.")
	triggers.pop_back()
	var memory: Array = NpcMoods.bond(farm, "bram", FIRST)["memory"]
	if memory.is_empty() or memory.back()["kind"] != "quest_ignored" or not NpcMoods.bond(farm, "bram", FIRST)["offer"].is_empty():
		problems.append("Lapsed seen offer was not ignored.")
	farm.npc_moods["bram"] = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
	walkers.out.erase(SECOND)
	walkers.riding[SECOND] = farm.ROVER
	if await guest.request(&"accept_mood_quest", [id]) != "" or not farm.player_quest_state.get(SECOND, {}).has(id):
		problems.append("Guest acceptance while riding failed.")
	if farm.farm_from_dict(farm.farm_to_dict()) != "" or not farm.player_quest_state.get(SECOND, {}).has(id):
		problems.append("Accepted state did not survive load.")
	farm.npc_moods["bram"] = {"mood": "grumpy", "strength": 50, "reason": "Test", "fired": {}}
	var counter: String = quest["steps"][0]["counter"]
	farm.action_counts.get_or_add(SECOND, {})[counter] = {"count": farm.action_count(counter, SECOND) + 1, "xp": 0}
	farm.update_quests([FIRST, SECOND], false)
	if not QuestEngine.is_done(farm, id, SECOND) or QuestEngine.is_done(farm, id, FIRST):
		problems.append("Accepted quest did not complete independently of mood.")
	memory = NpcMoods.bond(farm, "bram", SECOND)["memory"]
	if memory.is_empty() or memory.back()["kind"] != "quest_done":
		problems.append("Completion memory missing.")
	farm.npc_moods["bram"] = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
	if await guest.request(&"accept_mood_quest", [id]) == "" or not farm.npc_mood_quest("bram", SECOND).is_empty():
		problems.append("Completed quest could be repeated.")
	GameClock.elapsed_days = elapsed
	walkers.free()
	guest.state.free()
	guest.free()
	commands.free()
	farm.free()
	return "\n".join(problems)


func test_shipped_quests_ignore_the_givers_mood() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	var problems: Array[String] = []
	# quest, giver's mood, the counter that opens it ("" if none), the counter that completes it
	for row: Array in [["first_water", "frazzled", "", "plant_crop"],
			["test_pod", "wary", "reached_ice_caves", "test_pod:any"],
			["brams_ore_run", "grumpy", "", "mine_fissure"]]:
		var farm: GameStateScript = _farm()
		var id: String = row[0]
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		var giver: String = quest["giver"]
		farm.npc_moods[giver] = {"mood": row[1], "strength": 100, "reason": "Test", "fired": {}}
		if quest["gates"].has("lab_level"):
			farm.lab_xp = 1000000
		var counts: Dictionary = farm.action_counts.get_or_add(FIRST, {})
		if row[2] != "":
			counts[row[2]] = {"count": 1, "xp": 0}
		var present: Array[String] = [FIRST]
		var personal: bool = quest["scope"] == "player"
		farm.update_quests(present)
		var state: Dictionary = farm.player_quest_state.get(FIRST, {}) if personal else farm.quest_state
		if not state.has(id) or farm.npc_mood(giver)["mood"] != row[1]:
			problems.append("%s was not offered while %s was %s." % [id, giver, row[1]])
		counts[row[3]] = {"count": 10, "xp": 0}
		farm.update_quests(present, false)
		if not QuestEngine.is_done(farm, id, FIRST if personal else ""):
			problems.append("%s could not be completed while %s was %s." % [id, giver, row[1]])
		farm.free()
	GameClock.elapsed_days = elapsed
	preload("res://tests/helpers/no_first_week.gd").back(week)
	return "\n".join(problems)


func test_mood_quest_validation() -> String:
	var original: Dictionary = NpcMoods.definition("bram")
	var edits: Array[Callable] = [
		func(q: Dictionary) -> void: q["giver"] = "lin",
		func(q: Dictionary) -> void: q["id"] = "first_water",
		func(q: Dictionary) -> void: q["scope"] = "farm",
		func(q: Dictionary) -> void: q["gates"]["mood"]["npc"] = "nobody",
		func(q: Dictionary) -> void: q["gates"]["mood"]["in"] = ["frazzled"],
		func(q: Dictionary) -> void: q["gates"]["friendship"]["at_least"] = 2.5,
		func(q: Dictionary) -> void: q["steps"][0]["check"] = "unknown",
		func(q: Dictionary) -> void: q["rewards"]["credits"] = -1,
	]
	for edit: Callable in edits:
		var broken: Dictionary = original.duplicate(true)
		edit.call(broken["quests"][0])
		if NpcMoods.problem(broken) == "":
			return "Accepted an invalid character quest: %s" % broken["quests"][0]
	return ""
