extends RefCounted
## The long machine-played test's own rules (tools/soak*.gd): each check is given a farm with one thing
## wrong, and must say so, and a sound farm, and must say nothing. The long runs are not here.

const Checks: GDScript = preload("res://tools/soak_checks.gd")
const Words: GDScript = preload("res://tools/soak_words.gd")
const Farmer: GDScript = preload("res://tools/soak_farmer.gd")
const Coop: GDScript = preload("res://tools/soak_coop.gd")
const Cached: GDScript = preload("res://tools/soak_commands.gd")


## A farm whose save gains a credit each time it is written.
class Leaky extends "res://scripts/autoload/GameState.gd":
	func farm_to_dict() -> Dictionary:
		var out: Dictionary = super()
		out["credits"] += 1
		return out


func _farm(script: GDScript = GameState.get_script()) -> Node:
	var farm: Node = script.new()
	farm._set_up_farm(7)
	return farm


func _words() -> RefCounted:
	var words: RefCounted = Words.new()
	var commands: Node = Cached.new()
	words.read(commands)
	commands.free()
	return words


func test_differences_names_what_changed_and_nothing_else() -> String:
	var a: Dictionary = { "credits": 5, "bin": [1, 2], "deep": { "x": 1.0, "y": NAN } }
	if not Checks.differences(a, a.duplicate(true)).is_empty():
		return "The same farm twice is not a difference: %s" % [Checks.differences(a, a.duplicate(true))]
	var b: Dictionary = { "credits": 6, "bin": [1, 2, 3], "deep": { "x": 1.0, "z": 0 } }
	var rows: String = "\n".join(Checks.differences(a, b, "", 20))
	for part: String in ["/credits: 5 -> 6", "/bin: 2 -> 3 entries", "/deep/y: nan -> gone", "/deep/z: new 0"]:
		if not part in rows:
			return "Missing '%s' in:\n%s" % [part, rows]
	if Checks.differences({ "n": 1 }, { "n": 1.0 }).is_empty():
		return "A whole number that became a fraction must count"
	return ""


func test_a_list_that_moved_up_is_told_by_what_came_in() -> String:
	if not Checks.differences(["x", "x", "x"], ["x", "x", "x"]).is_empty():
		return "The same line three times is not a list that moved"
	var twice: Array = Checks.differences(["a", "b", "a", "c"], ["b", "a", "c", "a"])
	if twice.size() != 1 or not "new at the end" in twice[0]:
		return "A line that was said before can come again: %s" % [twice]
	var rows: Array = Checks.differences(["a", "b", "c"], ["b", "c", "d"])
	return "" if rows.size() == 1 and "new at the end" in rows[0] and "\"d\"" in rows[0] else "Got %s" % [rows]


func test_numbers_that_are_not_finite_are_found_wherever_they_are() -> String:
	var rows: Array = Checks.not_finite({ "a": 1.0, "b": [0.0, INF], "c": { "d": Vector3(0, NAN, 0) } })
	return "" if rows == ["/b/1", "/c/d"] else "Got %s" % [rows]


func test_a_save_that_changes_by_loading_is_caught() -> String:
	var sound: Node = _farm()
	var good: Array = Checks.round_trip(sound, sound.farm_to_dict())
	sound.free()
	if not good.is_empty():
		return "A new farm must load as it was saved: %s" % [good]
	var leaky: Node = _farm(Leaky)
	var bad: Array = Checks.round_trip(leaky, leaky.farm_to_dict())
	leaky.free()
	return "" if bad.size() == 1 and bad[0][0] == "save changed by loading" and "/credits" in bad[0][1] else "Got %s" % [bad]


func test_things_that_point_at_nothing_are_caught() -> String:
	var farm: Node = _farm()
	var words: RefCounted = _words()
	var problem: String = "" if Checks.dangling(farm, words).is_empty() else "A new farm is sound: %s" % [Checks.dangling(farm, words)]
	var cell := Vector3i(40, 0, 40)
	farm.plantings[cell] = { "crop_id": "moon_cabbage" }
	farm.quest_state["no_such_quest"] = { "accepted": 1, "done": -1 }
	farm.optical_silk_spools += 1
	farm.stone = -2
	farm.tagged_instruments.append("no_such_gauge")
	var rows: String = str(Checks.dangling(farm, words))
	farm.free()
	for part: String in ["untilled ground", "moon_cabbage", "no_such_quest", "counts disagree", "stone = -2", "no_such_gauge"]:
		if problem == "" and not part in rows:
			problem = "'%s' was not caught: %s" % [part, rows]
	return problem


func test_open_quests_counts_only_the_ones_taken_and_not_done() -> String:
	var farm: Node = _farm()
	farm.quest_state.clear()
	farm.player_quest_state.clear()
	farm.quest_state["masa_sticky_catch"] = { "accepted": 3, "done": -1, "steps_done": ["a"] }
	farm.quest_state["masa_audit_eve"] = { "accepted": 1, "done": 5 }
	var open: Dictionary = Checks.open_quests(farm)
	farm.free()
	return "" if open == { "masa_sticky_catch": [3, 1, 2] } else "Got %s" % [open]


func test_a_guests_farm_is_held_against_the_hosts_but_for_what_is_never_sent() -> String:
	var host: Dictionary = { "credits": 10, "claim_secret": { "x": 1 }, "seed_crop_id": "dust_turnip", "stone": 3 }
	var guest: Dictionary = { "credits": 10, "claim_secret": {}, "seed_crop_id": "ice_beet", "stone": 3 }
	if not Coop.unlike(host, guest).is_empty():
		return "Secrets and the guest's own seed must not count: %s" % [Coop.unlike(host, guest)]
	guest["stone"] = 4
	return "" if Coop.unlike(host, guest) == ["/stone: 3 -> 4"] else "Got %s" % [Coop.unlike(host, guest)]


func test_an_answer_counts_as_done_only_when_the_farm_did_it() -> String:
	for done: Variant in ["", true, 3, { "ok": true }, { "instrument_id": "x" }]:
		if not Farmer.did(done):
			return "%s must count as done" % [done]
	for refused: Variant in ["Too far.", false, 0, -1.0, {}, { "ok": false }, { "refused": true }, null]:
		if Farmer.did(refused):
			return "%s must not count as done" % [refused]
	return ""


func test_words_fit_their_command_or_are_left_out() -> String:
	var words: RefCounted = _words()
	var commands: Node = Cached.new()
	var problem: String = ""
	if words.fit(commands, &"till", [Vector3i(1, 0, 1)]) != [Vector3i(1, 0, 1)] or words.fit(commands, &"till", ["here"]) != null:
		problem = "A cell fits till and a word doesn't"
	for action: StringName in words.lines:
		for arguments: Array in words.lines[action]:
			if problem == "" and commands.problem(action, arguments) != "":
				problem = "%s%s: %s" % [action, arguments, commands.problem(action, arguments)]
	commands.free()
	return problem


## The farmer's faster commands may only be faster.
func test_the_cached_look_up_gives_the_games_own_records() -> String:
	var cached: Node = Cached.new()
	var problem: String = ""
	for action: StringName in [&"till", &"calibrate_at_bench", &"npc_choose", &"survey_answer"]:
		for i: int in 2:
			if cached._method(action) != FarmCommands._method(action):
				problem = "%s is looked up differently" % action
	cached.free()
	return problem
