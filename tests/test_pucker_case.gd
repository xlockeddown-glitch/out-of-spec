extends RefCounted
## Slice 481: PuckerCase mark order, stages, meet command, and strict save checks.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")

const EXPECTED_ORDER: Array[String] = [
	"none", "met", "fished", "set", "q1",
	"flows", "sours", "culprit", "q2",
	"basket", "why", "drum", "q3",
	"line", "drops", "volume", "q4",
	"titrated", "dosed", "refuge", "q5",
	"log", "drains", "door", "q6",
	"jars", "poured", "clear", "stocked", "q7",
]


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(481)
	gs.local_player_id = GameStateScript.HOST_PLAYER_ID
	return gs


func test_mark_order_and_stages() -> String:
	if PuckerCase.ORDER != EXPECTED_ORDER:
		return "PuckerCase.ORDER does not match the required mark order."
	var expected_stage: int = 0
	for mark: String in PuckerCase.ORDER:
		if mark in PuckerCase.QUEST_MARKS:
			expected_stage += 1
		var got: int = PuckerCase.stage({"mark": mark, "day": 1})
		if got != expected_stage:
			return "Mark '%s' gave stage %d, expected %d." % [mark, got, expected_stage]
	return ""


## `job` must be refused in the words of `key`, with nothing changed.
func _refused(gs: GameStateScript, job: String, value: String, key: String) -> String:
	var before: Dictionary = gs.pucker_state.duplicate()
	var got: String = gs.pucker_do(job, value, gs.local_player_id)
	if got == "" or got != PuckerCase.line(key):
		return "%s '%s' at '%s' should be refused with %s, got '%s'." % [job, value, before["mark"], key, got]
	return "" if gs.pucker_state == before else "The refused %s changed the lake: %s." % [job, gs.pucker_state]


func test_meet_works_once_and_refuses_others() -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var gs: GameStateScript = _farm()
	var walkers: Node = WalkersScript.new()
	walkers.farm = gs
	gs.walkers_node = walkers
	walkers.stand(gs.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
	var told: Array[int] = []
	gs.pucker_changed.connect(func() -> void: told.append(1))
	var problem: String = ""
	if gs.pucker_stage != "none":
		problem = "Farm should start at mark 'none', got '%s'." % gs.pucker_stage
	if problem == "":
		problem = _refused(gs, "bad_job", "", "bad_job")
	if problem == "":
		problem = _refused(gs, "meet", "extra", "not_now")
	if problem == "":
		FarmCommands.guest = true
		problem = _refused(gs, "meet", "", "not_host")
		FarmCommands.guest = false
	if problem == "":
		walkers.stand(gs.local_player_id, Vector3.ZERO)
		problem = _refused(gs, "meet", "", "too_far")
		walkers.stand(gs.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
	if problem != "":
		pass
	elif not told.is_empty():
		problem = "A refusal was told as a change."
	elif gs.pucker_do("meet", "", gs.local_player_id) != "":
		problem = "First meet near Odile should succeed."
	elif gs.pucker_stage != "met":
		problem = "pucker_stage should be 'met', got '%s'." % gs.pucker_stage
	elif gs.pucker_state["day"] != GameClock.get_day_index():
		problem = "The day they met was not kept."
	elif told.size() != 1:
		problem = "Meeting her should be told once, not %d times." % told.size()
	else:
		problem = _refused(gs, "meet", "", "not_now")
	if problem == "":
		gs.pucker_state = {"mark": "q3", "day": 4}
		problem = _refused(gs, "meet", "", "not_now")
	if problem == "" and told.size() != 1:
		problem = "A second meeting was told as a change."
	FarmCommands.guest = held_guest
	walkers.free()
	gs.free()
	return problem


func test_bad_saves_refused_and_round_trip() -> String:
	var gs: GameStateScript = _farm()
	var good: Dictionary = gs.farm_to_dict()
	var bads: Array = [
		"not_a_dict",
		{},
		{"mark": "none"},
		{"mark": "none", "day": 0, "extra": 1},
		{"mark": "unknown_mark", "day": 0},
		{"mark": 42, "day": 0},
		{"mark": "none", "day": -1},
		{"mark": "none", "day": 1.5},
		{"mark": "none", "day": 1.0},
		{"mark": "none", "day": "1"},
		{"mark": "none", "day": true},
		{"mark": "none", "days": 1},
		[],
		null,
		{"mark": "none", "day": PuckerCase.MAX_DAY + 1},
	]
	var kept: Dictionary = {"mark": "q2", "day": 5}
	gs.pucker_state = kept.duplicate()
	var told: Array[int] = []
	gs.pucker_changed.connect(func() -> void: told.append(1))
	for i: int in bads.size():
		var copy: Dictionary = good.duplicate(true)
		copy["pucker_state"] = bads[i]
		if gs.farm_from_dict(copy) == "":
			gs.free()
			return "Bad pucker_state %d was accepted." % i
		if gs.pucker_state != kept or not told.is_empty():
			gs.free()
			return "Refused farm %d changed the lake, or told of it." % i
	# The last day there is.
	var last: Dictionary = good.duplicate(true)
	last["pucker_state"] = {"mark": "met", "day": PuckerCase.MAX_DAY}
	if gs.farm_from_dict(last) != "" or gs.pucker_state != last["pucker_state"]:
		gs.free()
		return "The last day allowed was not loaded."
	# Old save without pucker_state loads as none.
	var old_save: Dictionary = good.duplicate(true)
	old_save.erase("pucker_state")
	var old_err: String = gs.farm_from_dict(old_save)
	if old_err != "" or gs.pucker_state != {"mark": "none", "day": 0}:
		gs.free()
		return "Old save without pucker_state failed: %s (%s)" % [old_err, gs.pucker_state]
	# Round trip.
	gs.pucker_state = {"mark": "q4", "day": 12}
	var saved: Dictionary = gs.farm_to_dict()
	var other: GameStateScript = _farm()
	var err: String = other.farm_from_dict(saved)
	var ok: bool = err == "" and other.pucker_state == {"mark": "q4", "day": 12} and other.pucker_stage == "q4"
	gs.free()
	other.free()
	return "" if ok else "Round trip failed: %s" % err


func _sentences(line: String) -> Array[String]:
	var out: Array[String] = []
	for part: String in line.replace("[PLACEHOLDER]", "").replace("!", ".").replace("?", ".").split("."):
		if part.strip_edges() != "":
			out.append(part.strip_edges().to_lower())
	return out


## The talk shows a line of the lake's over a line of her mood's: never the same words twice.
func test_odile_does_not_repeat_herself() -> String:
	var lake: Array[String] = _sentences(PuckerCase.line("meet_line"))
	for stage: int in 8:
		var here: Array[String] = _sentences(str(PuckerCase.stage_row(stage).get("odile_line", "")))
		if here.is_empty():
			return "Odile has no line at stage %d." % stage
		lake.append_array(here)
	var many: int = 0
	var moods: Dictionary = NpcMoods.definition(PuckerCase.NPC)["moods"]
	for mood: String in moods:
		for line: String in (moods[mood]["lines"] as Array) + (moods[mood]["friend_lines"] as Array):
			for sentence: String in _sentences(line):
				many += 1
				if sentence in lake:
					return "Odile would say '%s' twice in one talk." % sentence
	return "" if many > 5 else "Her mood lines were not read."
