extends RefCounted
## Pure validation and capping of a playtest agent's action script (no game classes).

const MAX_STEPS: int = 40
const MAX_GAME_SECS: float = 150.0
const MAX_HOLD_SECS: float = 10.0
const MAX_WAIT_SECS: float = 30.0
const DOS: Array[String] = ["hold", "press", "key", "click", "cmd", "wait", "shot", "state"]
const SHOT_PATTERN: String = "^[a-z0-9_]{1,40}$"


## "" when the step is fine, otherwise the reason. `cmd_names` is the allowed
## FarmCommands action list (pass FarmCommands.ACTIONS as strings); when empty, a
## cmd name is only checked to be a non-empty string.
static func validate(step: Variant, cmd_names: Array = []) -> String:
	if typeof(step) != TYPE_DICTIONARY:
		return "step is not an object"
	var s: Dictionary = step
	var what: String = str(s.get("do", ""))
	if not DOS.has(what):
		return "unknown do '%s'" % what
	match what:
		"hold":
			var err: String = _check_action(s)
			if err != "":
				return err
			return _check_secs(s, MAX_HOLD_SECS)
		"press":
			return _check_action(s)
		"key":
			var kc: Variant = s.get("keycode", null)
			if typeof(kc) != TYPE_STRING or str(kc).strip_edges() == "":
				return "key needs a keycode string"
			if OS.find_keycode_from_string(str(kc)) == KEY_NONE:
				return "unknown keycode '%s'" % str(kc)
		"click":
			if not _is_num(s.get("x", null)) or not _is_num(s.get("y", null)):
				return "click needs numeric x and y"
			if float(s["x"]) < 0.0 or float(s["y"]) < 0.0 or float(s["x"]) > 8192.0 or float(s["y"]) > 8192.0:
				return "click position out of range"
		"cmd":
			var n: Variant = s.get("name", null)
			if typeof(n) != TYPE_STRING or str(n) == "":
				return "cmd needs a name"
			if not cmd_names.is_empty() and not cmd_names.has(str(n)):
				return "unknown cmd '%s'" % str(n)
			if s.has("args") and typeof(s["args"]) != TYPE_ARRAY:
				return "cmd args must be an array"
		"wait":
			return _check_secs(s, MAX_WAIT_SECS)
		"shot":
			var nm: Variant = s.get("name", null)
			if typeof(nm) != TYPE_STRING:
				return "shot needs a name"
			var re: RegEx = RegEx.new()
			re.compile(SHOT_PATTERN)
			if re.search(str(nm)) == null:
				return "bad shot name '%s' (a-z0-9_ only, 1-40)" % str(nm)
	return ""


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _check_action(s: Dictionary) -> String:
	var a: Variant = s.get("action", null)
	if typeof(a) != TYPE_STRING or str(a) == "":
		return "needs an action name"
	return ""


static func _check_secs(s: Dictionary, cap: float) -> String:
	if not _is_num(s.get("secs", null)):
		return "needs numeric secs"
	var v: float = float(s["secs"])
	if v < 0.0:
		return "secs is negative"
	if v > cap:
		return "secs %.1f is over the cap %.0f" % [v, cap]
	return ""


## Game seconds a step takes (hold/wait only).
static func step_secs(step: Dictionary) -> float:
	var what: String = str(step.get("do", ""))
	if what == "hold" or what == "wait":
		return float(step.get("secs", 0.0))
	return 0.0


## Caps a script: at most MAX_STEPS steps and MAX_GAME_SECS of game time. Steps past a
## cap are dropped. Returns {steps: Array, dropped: int, notes: Array[String]}.
## Invalid steps are kept (the driver records them as errors) but still count.
static func clamp_script(steps: Variant) -> Dictionary:
	var out: Array = []
	var notes: Array[String] = []
	var dropped: int = 0
	if typeof(steps) != TYPE_ARRAY:
		return {"steps": out, "dropped": 0, "notes": ["steps is not an array"]}
	var secs: float = 0.0
	var arr: Array = steps
	for i: int in arr.size():
		if out.size() >= MAX_STEPS:
			dropped = arr.size() - i
			notes.append("dropped %d steps past the %d-step cap" % [dropped, MAX_STEPS])
			break
		var st: Variant = arr[i]
		var add: float = 0.0
		if typeof(st) == TYPE_DICTIONARY and validate(st) == "":
			add = step_secs(st)
		if secs + add > MAX_GAME_SECS:
			dropped = arr.size() - i
			notes.append("dropped %d steps past the %.0f s game-time cap" % [dropped, MAX_GAME_SECS])
			break
		secs += add
		out.append(st)
	return {"steps": out, "dropped": dropped, "notes": notes, "secs": secs}
