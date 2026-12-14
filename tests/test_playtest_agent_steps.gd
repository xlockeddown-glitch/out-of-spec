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
