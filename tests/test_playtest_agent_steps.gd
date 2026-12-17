extends RefCounted
## Playtest agent step validation and caps (tools/playtest_agent_steps.gd).

const Steps: GDScript = preload("res://tools/playtest_agent_steps.gd")
const Agent: GDScript = preload("res://tools/playtest_agent.gd")
const CMDS: Array = ["till", "plant_crop", "go_to_bed"]


func test_driver_script_parses() -> String:
	if Agent == null:
		return "playtest_agent.gd did not parse"
	return ""


func test_valid_steps() -> String:
	var good: Array = [
		{"do": "hold", "action": "rover_forward", "secs": 2.5},
		{"do": "press", "action": "interact"},
		{"do": "key", "keycode": "E"},
		{"do": "click", "x": 100, "y": 200},
		{"do": "cmd", "name": "till", "args": [1, 2]},
		{"do": "wait", "secs": 30},
		{"do": "shot", "name": "farm_view_2"},
		{"do": "state"},
	]
	for st: Dictionary in good:
		var r: String = Steps.validate(st, CMDS)
		if r != "":
			return "valid step rejected (%s): %s" % [str(st), r]
	return ""


func test_unknown_do() -> String:
	if Steps.validate({"do": "teleport"}, CMDS) == "":
		return "unknown do accepted"
	if Steps.validate("hold", CMDS) == "":
		return "non-object accepted"
	return ""


func test_secs_over_cap() -> String:
	if Steps.validate({"do": "hold", "action": "interact", "secs": 10.5}, CMDS) == "":
		return "hold over 10 s accepted"
	if Steps.validate({"do": "wait", "secs": 31}, CMDS) == "":
		return "wait over 30 s accepted"
	if Steps.validate({"do": "wait", "secs": -1}, CMDS) == "":
		return "negative wait accepted"
	return ""


func test_bad_shot_names() -> String:
	for bad: String in ["Has Caps", "../x", "a.png", "", "dash-ed"]:
		if Steps.validate({"do": "shot", "name": bad}, CMDS) == "":
			return "shot name '%s' accepted" % bad
	return ""


func test_unknown_cmd() -> String:
	if Steps.validate({"do": "cmd", "name": "nuke_farm"}, CMDS) == "":
		return "unknown cmd accepted"
	if Steps.validate({"do": "cmd", "name": "till", "args": "x"}, CMDS) == "":
		return "non-array args accepted"
	return ""


func test_step_cap() -> String:
	var steps: Array = []
	for i: int in 55:
		steps.append({"do": "state"})
	var r: Dictionary = Steps.clamp_script(steps)
	if (r["steps"] as Array).size() != 40:
		return "kept %d steps, want 40" % (r["steps"] as Array).size()
	if int(r["dropped"]) != 15:
		return "dropped %d, want 15" % int(r["dropped"])
	return ""


func test_time_cap() -> String:
	var steps: Array = []
	for i: int in 20:
		steps.append({"do": "wait", "secs": 20})
	var r: Dictionary = Steps.clamp_script(steps)
	if (r["steps"] as Array).size() != 7:
		return "kept %d waits, want 7 (140 s)" % (r["steps"] as Array).size()
	if (r["notes"] as Array).is_empty():
		return "no cap note"
	return ""


func test_button_step() -> String:
	if Steps.validate({"do": "button", "text": "HOST THIS FARM"}, CMDS) != "":
		return "button step rejected"
	var bad: Array = [
		{"do": "button"},
		{"do": "button", "text": "  "},
		{"do": "button", "text": 5},
		{"do": "button", "text": "x".repeat(Steps.MAX_BUTTON_TEXT + 1)},
	]
	for st: Dictionary in bad:
		if Steps.validate(st, CMDS) == "":
			return "bad button step accepted: %s" % str(st)
	if not Steps.button_matches("  Host This Farm ", "HOST THIS FARM"):
		return "button text should match without case or end spaces"
	if Steps.button_matches("HOST THIS FARM NOW", "HOST THIS FARM") or Steps.button_matches("", ""):
		return "button text matched too loosely"
	return ""


func test_hold_several_actions() -> String:
	var both: Dictionary = {"do": "hold", "actions": ["rover_forward", "walk_run"], "secs": 4}
	var why: String = Steps.validate(both, CMDS)
	if why != "":
		return "hold with actions rejected: " + why
	var got: Array[String] = Steps.hold_actions(both)
	if got.size() != 2 or got[0] != "rover_forward" or got[1] != "walk_run":
		return "hold_actions lost an action: %s" % str(got)
	var one: Array[String] = Steps.hold_actions({"do": "hold", "action": "interact", "secs": 1})
	if one.size() != 1 or one[0] != "interact":
		return "hold_actions of one action wrong: %s" % str(one)
	var bad: Array = [
		{"do": "hold", "actions": [], "secs": 1},
		{"do": "hold", "actions": ["a", "b", "c", "d", "e"], "secs": 1},
		{"do": "hold", "actions": ["a", ""], "secs": 1},
		{"do": "hold", "actions": "rover_forward", "secs": 1},
		{"do": "hold", "action": "a", "actions": ["b"], "secs": 1},
		{"do": "hold", "actions": ["a"], "secs": Steps.MAX_HOLD_SECS + 1},
	]
	for st: Dictionary in bad:
		if Steps.validate(st, CMDS) == "":
			return "bad hold accepted: %s" % str(st)
	return ""


func test_user_dir_inside_root() -> String:
	var root: String = "C:/oos/runs/r1/c1/u"
	var cases: Array = [
		["C:/oos/runs/r1/c1/u/r/Godot/app_userdata/Out of Spec", root],
		[root, root],
		[root, root + "/"],
		["C:\\oos\\runs\\r1\\c1\\u\\r\\Godot", "C:\\oos\\runs\\r1\\c1\\u"],
		["c:/OOS/runs/R1/c1/U/r", root],
		["C:/oos//runs/r1/c1/u/./r", root],
	]
	for c: Array in cases:
		var why: String = Steps.user_dir_problem(str(c[0]), str(c[1]), true)
		if why != "":
			return "inside path refused (%s in %s): %s" % [c[0], c[1], why]
	if Steps.user_dir_problem("/tmp/run/u/d/godot/app_userdata/Out of Spec", "/tmp/run/u", false) != "":
		return "posix inside path refused"
	return ""


func test_user_dir_outside_root() -> String:
	var root: String = "C:/oos/runs/r1/c1/u"
	var cases: Array = [
		["C:/Users/me/AppData/Roaming/Godot/app_userdata/Out of Spec", root],
		["C:/oos/runs/r1/c1/u2/r", root],  # a sibling with the same prefix
		["C:/oos/runs/r1/c1/u/../../real", root],  # escapes with ..
		["C:/oos/runs/r1/c1/u/r", "C:/oos/runs/r1/c1/u/.."],
		["C:/oos/runs/r1/c1", root],  # the parent
		["oos/runs/r1/c1/u/r", "oos/runs/r1/c1/u"],  # relative
		["", root],
		["C:/oos/runs/r1/c1/u/r", ""],  # no user_root= at all
		["D:/oos/runs/r1/c1/u/r", root],
	]
	for c: Array in cases:
		if Steps.user_dir_problem(str(c[0]), str(c[1]), true) == "":
			return "outside path accepted on Windows (%s in %s)" % [c[0], c[1]]
	# Off Windows, case matters.
	if Steps.user_dir_problem("/tmp/Run/u/d", "/tmp/run/u", false) == "":
		return "case-different path accepted off Windows"
	if Steps.user_dir_problem("/tmp/run/u2/d", "/tmp/run/u", false) == "":
		return "posix sibling accepted"
	return ""


func test_user_root_depth_and_drive_relative_paths() -> String:
	var shallow: Array = [
		["C:/x/Game", "C:\\", true],
		["C:/x/Game", "C:\\x", true],
		["/tmp/Game", "/", false],
		["/tmp/Game", "/tmp", false],
		["/tmp/Game", "/tmp/.", false],
		["//server/share/x/Game", "//server/share", true],
		["//server/share/x/Game", "//server/share/x", true],
	]
	for paths: Array in shallow:
		var why: String = Steps.user_dir_problem(str(paths[0]), str(paths[1]), bool(paths[2]))
		if not why.contains("at least two folder segments"):
			return "expected a depth refusal for %s, got '%s'" % [paths[1], why]
	for path: String in ["C:foo", "C:foo/u", "C:", "C:./x/u"]:
		if not Steps.user_dir_problem("C:/x/u/Game", path, true).contains("not absolute"):
			return "drive-relative user_root accepted: " + path
	if Steps.user_dir_problem("//server/share/x/u/Game", "//server/share/x/u", true) != "":
		return "UNC path with two folders below the share refused"
	return ""


## The driver checks isolation before it starts a farm, plays a real one, and has no
## farm_open abort left. (Its scene work needs a window, so this reads the source.)
func test_driver_checks_isolation_then_opens_a_real_farm() -> String:
	var src: String = FileAccess.get_file_as_string("res://tools/playtest_agent.gd")
	if src == "":
		return "cannot read playtest_agent.gd"
	var needles: Array[String] = ["user_dir_problem", "user_root", "call(\"start_new\")", "&\"paused\", false", "current_scene", "&\"is_hosting\"", "\"save_exists\"", "\"hosting\"", "_press_button", "game_quit"]
	for needle: String in needles:
		if not src.contains(needle):
			return "driver lost " + needle
	for gone: String in ["_unsafe", "farm_open became true", "farm freed"]:
		if src.contains(gone):
			return "driver still has the old abort: " + gone
	var check_at: int = src.find("= _isolation_problem()")
	if check_at < 0 or check_at > src.find("call(\"start_new\")"):
		return "the isolation check must run before start_new"
	if check_at > src.find("DisplayServer.get_name()"):
		return "the isolation check must run before the headless refusal"
	return ""


## The names the driver sets before start_new exist where it looks: PickerUI.offer_next is
## a static on a class_name script (not an autoload), the rest are autoload vars.
func test_driver_start_names_exist() -> String:
	var picker_path: String = Agent.PICKER_SCRIPT
	var picker: GDScript = load(picker_path) as GDScript
	if picker == null:
		return "picker script missing at " + picker_path
	if not "offer_next" in picker:
		return "picker script has no offer_next"
	var old: bool = bool(picker.get(&"offer_next"))
	picker.set(&"offer_next", not old)
	var changed: bool = bool(picker.get(&"offer_next")) != old
	picker.set(&"offer_next", old)
	if not changed:
		return "setting offer_next on the script did not change the static"
	var needs: Dictionary = {
		"res://scripts/autoload/GameClock.gd": ["paused"],
		"res://scripts/autoload/SaveGame.gd": ["open_scene", "farm_open"],
	}
	for path: String in needs:
		var script: GDScript = load(path) as GDScript
		if script == null:
			return "cannot load " + path
		var names: Array[String] = []
		for prop: Dictionary in script.get_script_property_list():
			names.append(str(prop["name"]))
		for want: String in needs[path]:
			if not names.has(want):
				return "%s has no var %s" % [path, want]
	return ""
