extends SceneTree
## Model-driven playtest driver: plays a JSON action script in a windowed run, taking
## screenshots and state snapshots, then writes result.json.
## Run: godot --path . --script res://tools/playtest_agent.gd -- script=<abs .json> user_root=<abs dir> out=<abs dir> [seed=N] [playtest]
## with APPDATA and LOCALAPPDATA (elsewhere also HOME and XDG_*) pointing inside user_root,
## so the game's user folder is a throwaway one (docs/playtest_agents.md has the by-hand
## command). Before any farm is made the driver checks OS.get_user_data_dir() is inside
## user_root; if not, it says why, writes no save and exits 1.
## It then starts a real new game (SaveGame.start_new, as the title menu's NEW GAME does,
## picker skipped), so hosting, sleeping and saving all work. `seed=N` rebuilds that new
## farm from seed N and saves it again; `playtest` is the unlocked start (cards with
## start: unlocked). The farm is the tree's current scene; the game may change scene
## itself, so the driver never keeps a scene node. Never assumes the player starts in the
## rover; the first snapshot reports on_foot.
## result.json is rewritten after every step, with "complete": false until the script
## finishes. A quit or crash leaves that partial file. An early quit sets "ended_by": "game_quit".

const Steps: GDScript = preload("res://tools/playtest_agent_steps.gd")
const SCENE_WAIT_SECS: float = 30.0
## PickerUI is a class_name script, not an autoload. Loaded at run time (not preloaded)
## because this tool compiles before the autoloads exist.
const PICKER_SCRIPT: String = "res://scripts/ui/picker_ui.gd"

var _user_root: String = ""
var _out_dir: String = ""
var _seed: int = 0
var _has_seed: bool = false
var _playtest: bool = false
var _script_path: String = ""
var _phone_seen: int = 0
var _snapshots: Array = []
var _shots: Array = []
var _step_results: Array = []
var _fps: Array[float] = []
var _fps_next_ms: int = 0
var _errors: Array[String] = []
var _phone_new: Array = []
var _hud: Node = null
var _hud_last: Array = []  # the HUD's log lines at the last snapshot
var _hud_new: Array = []
var _playing: bool = false
var _quit_noted: bool = false
var _ended_by: String = ""


func _initialize() -> void:
	_run.call_deferred()


## A clean quit (menu, window close) frees the tree while the script is still playing;
## the watcher node's tree_exiting lands here and leaves partial results.
func _note_game_quit() -> void:
	if _quit_noted or not _playing or _out_dir == "":
		return
	_quit_noted = true
	_ended_by = "game_quit"
	_write_result(false)


## The driver's own exit. (SceneTree.quit cannot be overridden from a script.)
func _end(exit_code: int) -> void:
	_playing = false
	quit(exit_code)


## The game's quit goes straight to the engine, so watch for the tree being torn down.
func _arm_quit_watch() -> void:
	var watcher: Node = Node.new()
	watcher.name = "PlaytestQuitWatch"
	watcher.tree_exiting.connect(_note_game_quit)
	root.add_child(watcher)


func _fail(message: String) -> void:
	printerr("playtest_agent: " + message)
	if _out_dir != "" and _playing:
		_errors.append(message)
		_write_result(false)
	_shut_down()
	_end(1)


## Stops hosting so the port closes; the farm itself is left to the engine's own exit
## (the save folder is a throwaway one, so a last autosave there does no harm).
func _shut_down() -> void:
	var coop: Node = root.get_node_or_null("CoopSession")
	if coop != null and coop.has_method(&"is_hosting") and bool(coop.call("is_hosting")):
		coop.call("leave")


## "" when this run's user folder is inside user_root (see Steps.user_dir_problem).
func _isolation_problem() -> String:
	return Steps.user_dir_problem(OS.get_user_data_dir(), _user_root, OS.get_name() == "Windows")


## Rebuilds the farm start_new() made from seed `p_seed`, the way GameState.new_farm()
## and SaveGame.start_new() do. Returns "" or why not.
func _reseed(game_state: Node, p_seed: int) -> String:
	var fresh: Node = (game_state.get_script() as GDScript).new()
	fresh.call("_set_up_farm", p_seed)
	var problem: String = str(game_state.call("farm_from_dict", fresh.call("farm_to_dict")))
	fresh.free()
	if problem != "":
		return problem
	game_state.call("begin_tractor_job")
	game_state.call("update_quests")
	return ""


## Waits (up to SCENE_WAIT_SECS) until the current scene is `path`. True when it is.
func _wait_for_scene(path: String) -> bool:
	var end_ms: int = Time.get_ticks_msec() + int(SCENE_WAIT_SECS * 1000.0)
	while Time.get_ticks_msec() < end_ms:
		await process_frame
		if current_scene != null and is_instance_valid(current_scene) and current_scene.scene_file_path == path:
			return true
	return false


func _parse_args() -> Dictionary:
	var a: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg == "playtest":
			a["playtest"] = true
		elif "=" in arg:
			var kv: PackedStringArray = arg.split("=", true, 1)
			a[kv[0]] = kv[1]
	return a


func _run() -> void:
	var args: Dictionary = _parse_args()
	_script_path = str(args.get("script", ""))
	_out_dir = str(args.get("out", ""))
	_user_root = str(args.get("user_root", ""))
	_playtest = bool(args.get("playtest", false))
	if args.has("seed"):
		_has_seed = true
		_seed = int(str(args["seed"]))
	# First, before any farm is opened, made or saved: the user folder must be the throwaway one.
	var isolation: String = _isolation_problem()
	var save_game: Node = root.get_node_or_null("SaveGame")
	if isolation != "":
		if save_game != null and "farm_open" in save_game:
			save_game.set(&"farm_open", false)
		printerr("playtest_agent: refusing to play: " + isolation)
		_end(1)
		return
	if DisplayServer.get_name() == "headless":
		print("playtest_agent: requires a windowed display (DisplayServer is headless).")
		quit(1)
		return
	if _script_path == "" or _out_dir == "":
		_fail("need script=<abs path> and out=<abs dir>")
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_script_path))
	if typeof(parsed) != TYPE_DICTIONARY or typeof((parsed as Dictionary).get("steps", null)) != TYPE_ARRAY:
		_fail("script is not {\"steps\": [...]}")
		return

	var game_clock: Node = root.get_node_or_null("GameClock")
	var game_state: Node = root.get_node_or_null("GameState")
	var switcher: Node = root.get_node_or_null("SceneSwitcher")
	if save_game == null or game_clock == null or game_state == null or switcher == null:
		_fail("missing an autoload (SaveGame, GameClock, GameState or SceneSwitcher)")
		return
	# What the title menu's NEW GAME does: a real new farm, saved in the user folder.
	var picker: GDScript = load(PICKER_SCRIPT) as GDScript
	if picker == null or not "offer_next" in picker:
		_fail("missing PickerUI.offer_next (%s)" % PICKER_SCRIPT)
		return
	if not "paused" in game_clock:
		_fail("missing GameClock.paused")
		return
	if not "open_scene" in save_game:
		_fail("missing SaveGame.open_scene")
		return
	picker.set(&"offer_next", false)  # the static var; skip the character picker: it would wait for a click
	var problem: String = str(save_game.call("start_new"))
	if problem != "":
		_fail("SaveGame.start_new() failed: " + problem)
		return
	var resave: bool = false
	if _has_seed:
		problem = _reseed(game_state, _seed)
		if problem != "":
			_fail("could not rebuild the farm from seed %d: %s" % [_seed, problem])
			return
		resave = true
	_seed = int(game_state.get(&"world_seed"))
	if _playtest:
		var unlock: GDScript = load("res://scripts/autoload/PlaytestUnlock.gd") as GDScript
		if unlock == null:
			_fail("PlaytestUnlock.gd is missing")
			return
		unlock.call("apply", game_state)
		resave = true
	# Then what the title menu's open does: the clock runs and the farm opens as the scene.
	game_clock.set(&"paused", false)
	var farm_path: String = str(save_game.get(&"open_scene"))
	switcher.call("go_to", farm_path)
	var opened: bool = await _wait_for_scene(farm_path)
	if not opened:
		_fail("the farm (%s) did not open within %.0f s" % [farm_path, SCENE_WAIT_SECS])
		return
	if resave:
		problem = str(save_game.call("write"))
		if problem != "":
			_fail("could not save the seeded or unlocked farm: " + problem)
			return
	# Phone lines from the new game's start count as new in the first snapshot.
	_phone_seen = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	_fps_next_ms = Time.get_ticks_msec() + 1000

	# Let the farm settle. result.json is rewritten as we go so a quit keeps it.
	_playing = true
	_arm_quit_watch()
	await _sleep(1.5)
	if not _quit_noted:
		await _shot("start")
		_snapshot()
		_write_result(false)

	var clamped: Dictionary = Steps.clamp_script((parsed as Dictionary)["steps"])
	var cmd_names: Array = []
	var farm_commands: Node = root.get_node_or_null("FarmCommands")
	if farm_commands != null:
		var consts: Dictionary = (farm_commands.get_script() as Script).get_script_constant_map()
		for act: Variant in (consts.get("ACTIONS", []) as Array):
			cmd_names.append(str(act))
	var steps: Array = clamped["steps"]
	for note: Variant in (clamped["notes"] as Array):
		_errors.append(str(note))
	var aborted: bool = false
	if not _quit_noted:
		for i: int in steps.size():
			if _quit_noted:
				aborted = true
				break
			var step: Variant = steps[i]
			var started: int = Time.get_ticks_msec()
			var why: String = Steps.validate(step, cmd_names)
			var rec: Dictionary = {"i": i, "step": step}
			if why != "":
				rec["ok"] = false
				rec["error"] = why
			else:
				var res: Dictionary = await _do_step(step as Dictionary, farm_commands)
				rec["ok"] = bool(res.get("ok", false))
				if res.has("result"):
					rec["result"] = res["result"]
				if res.has("error"):
					rec["error"] = res["error"]
			rec["ms"] = Time.get_ticks_msec() - started
			_step_results.append(rec)
			_write_result(false)
			if _quit_noted:
				aborted = true
				break
		if not aborted and not _quit_noted:
			await _sleep(0.5)
			if not _quit_noted:
				await _shot("end")
				_snapshot()
	_write_result(not aborted and not _quit_noted)
	_playing = false
	if _quit_noted:
		return
	_shut_down()
	_end(0)


func _do_step(step: Dictionary, farm_commands: Node) -> Dictionary:
	var what: String = str(step["do"])
	match what:
		"hold":
			# One action, or several held together (e.g. a move and walk_run).
			var held: Array[StringName] = []
			for act_name: String in Steps.hold_actions(step):
				if not InputMap.has_action(StringName(act_name)):
					return {"ok": false, "error": "no InputMap action '%s'" % act_name}
				held.append(StringName(act_name))
			for act: StringName in held:
				Input.action_press(act)
			await _sleep(float(step["secs"]))
			for act: StringName in held:
				Input.action_release(act)
			return {"ok": true}
		"button":
			return _press_button(str(step["text"]))
		"press":
			var action2: StringName = StringName(str(step["action"]))
			if not InputMap.has_action(action2):
				return {"ok": false, "error": "no InputMap action '%s'" % str(action2)}
			for pressed: bool in [true, false]:
				var ev: InputEventAction = InputEventAction.new()
				ev.action = action2
				ev.pressed = pressed
				Input.parse_input_event(ev)
				await _sleep(0.1)
			return {"ok": true}
		"key":
			var code: Key = OS.find_keycode_from_string(str(step["keycode"]))
			for pressed2: bool in [true, false]:
				var kev: InputEventKey = InputEventKey.new()
				kev.physical_keycode = code
				kev.keycode = code
				kev.pressed = pressed2
				Input.parse_input_event(kev)
				await _sleep(0.1)
			return {"ok": true}
		"click":
			var pos: Vector2 = Vector2(float(step["x"]), float(step["y"]))
			for pressed3: bool in [true, false]:
				var mev: InputEventMouseButton = InputEventMouseButton.new()
				mev.button_index = MOUSE_BUTTON_LEFT
				mev.position = pos
				mev.global_position = pos
				mev.pressed = pressed3
				mev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed3 else 0
				Input.parse_input_event(mev)
				await _sleep(0.1)
			return {"ok": true}
		"cmd":
			if farm_commands == null:
				return {"ok": false, "error": "FarmCommands autoload missing"}
			var cargs: Array = step.get("args", []) as Array
			var value: Variant = await farm_commands.call("request", StringName(str(step["name"])), cargs)
			return {"ok": true, "result": _json_safe(value)}
		"wait":
			await _sleep(float(step["secs"]))
			return {"ok": true}
		"shot":
			var fname: String = await _shot(str(step["name"]))
			return {"ok": fname != "", "result": fname}
		"state":
			return {"ok": true, "result": _snapshot()}
	return {"ok": false, "error": "unhandled"}


## Presses the visible, enabled button whose text is `text` (case and end spaces ignored),
## e.g. HOST THIS FARM in the co-op panel (F7). Emits its pressed signal, as a click does.
func _press_button(text: String) -> Dictionary:
	var found: Array[BaseButton] = []
	_find_buttons(root, text, found, 0)
	if found.is_empty():
		return {"ok": false, "error": "no visible button '%s' (open its panel first)" % text}
	for btn: BaseButton in found:
		if not btn.disabled:
			btn.pressed.emit()
			return {"ok": true, "result": str(btn.get(&"text"))}
	return {"ok": false, "error": "button '%s' is disabled" % text}


func _find_buttons(node: Node, text: String, out: Array[BaseButton], depth: int) -> void:
	if node == null or depth > 40:
		return
	if node is BaseButton and (node as CanvasItem).is_visible_in_tree():
		var shown: Variant = node.get(&"text")
		if typeof(shown) == TYPE_STRING and Steps.button_matches(str(shown), text):
			out.append(node as BaseButton)
	for child: Node in node.get_children():
		_find_buttons(child, text, out, depth + 1)


## Waits `secs` of real time, sampling fps once a second.
func _sleep(secs: float) -> void:
	var end_ms: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end_ms:
		if _quit_noted:
			return
		await process_frame
		var now: int = Time.get_ticks_msec()
		if now >= _fps_next_ms:
			_fps.append(float(Engine.get_frames_per_second()))
			_fps_next_ms = now + 1000


func _shot(shot_name: String) -> String:
	await RenderingServer.frame_post_draw
	var fname: String = "%02d_%s.png" % [_shots.size(), shot_name]
	var img: Image = root.get_texture().get_image()
	if img == null:
		_errors.append("no image for shot " + shot_name)
		return ""
	if img.save_png(_out_dir.path_join(fname)) != OK:
		_errors.append("could not save " + fname)
		return ""
	_shots.append(fname)
	return fname


func _phone_len(game_state: Node) -> int:
	var plog: Variant = game_state.get(&"phone_log")
	return (plog as Array).size() if typeof(plog) == TYPE_ARRAY else 0


## Reads each field defensively: a renamed field gives null, not a crash.
func _snapshot() -> Dictionary:
	var gs: Node = root.get_node_or_null("GameState")
	var gc: Node = root.get_node_or_null("GameClock")
	var cw: Node = root.get_node_or_null("CoopWalkers")
	var snap: Dictionary = {"t_ms": Time.get_ticks_msec()}
	snap["day"] = _safe_call(gc, &"get_day_index")
	snap["clock"] = _safe_call(gc, &"format_now")
	snap["credits"] = _safe_get(gs, &"credits")
	snap["world_seed"] = _safe_get(gs, &"world_seed")
	snap["on_foot"] = _safe_call(cw, &"on_foot")
	var pid: Variant = _safe_get(gs, &"local_player_id")
	snap["place"] = _safe_call(gs, &"place_of", [pid]) if typeof(pid) == TYPE_STRING else null
	var sg: Node = root.get_node_or_null("SaveGame")
	var coop: Node = root.get_node_or_null("CoopSession")
	snap["farm_open"] = _safe_get(sg, &"farm_open")
	snap["hosting"] = _safe_call(coop, &"is_hosting")
	snap["save_exists"] = _safe_call(sg, &"exists")
	snap["save_mtime"] = null
	if sg != null and sg.has_method(&"farm_path"):
		var save_path: String = ProjectSettings.globalize_path(str(sg.call("farm_path")))
		snap["save_mtime"] = FileAccess.get_modified_time(save_path) if FileAccess.file_exists(save_path) else 0
	var scene: Node = current_scene
	snap["scene"] = null
	snap["rover_position"] = null
	if scene != null and is_instance_valid(scene):
		snap["scene"] = scene.scene_file_path
		var rover: Node3D = scene.get_node_or_null("WorldView/WorldViewport/World/Rover") as Node3D
		if rover != null:
			var p: Vector3 = rover.global_position
			snap["rover_position"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	var new_lines: Array = []
	var plog: Variant = _safe_get(gs, &"phone_log")
	if typeof(plog) == TYPE_ARRAY:
		var arr: Array = plog
		if arr.size() < _phone_seen:
			_phone_seen = 0
		for i: int in range(_phone_seen, arr.size()):
			new_lines.append(str(arr[i]))
		_phone_seen = arr.size()
	snap["phone_log_new"] = new_lines
	_phone_new.append_array(new_lines)
	snap["hud_log_new"] = _hud_new_lines()
	snap["harvest_bin"] = _json_safe(_safe_get(gs, &"harvest_bin"))
	snap["zones_unlocked"] = _json_safe(_safe_get(gs, &"zones_unlocked"))
	snap["lab_xp"] = _safe_get(gs, &"lab_xp")
	_snapshots.append(snap)
	return snap


## The HUD log lines added since the last snapshot, or null when the HUD or its
## `_log_lines` cannot be read. Most refusals the player sees go here, not to the phone.
func _hud_new_lines() -> Variant:
	var hud: Node = _find_hud()
	if hud == null:
		return null
	var raw: Variant = hud.get(&"_log_lines")
	if typeof(raw) != TYPE_PACKED_STRING_ARRAY and typeof(raw) != TYPE_ARRAY:
		return null
	var now: Array = []
	for line: Variant in raw:
		now.append(str(line))
	var fresh: Array = hud_diff(_hud_last, now)
	_hud_last = now
	_hud_new.append_array(fresh)
	return fresh


## Lines of `now` that are not carried over from `before`. The HUD only appends at the
## end and drops from the front (its cap), so `now` is a tail of `before` plus new lines:
## find the longest tail of `before` that starts `now`; the rest of `now` is new.
static func hud_diff(before: Array, now: Array) -> Array:
	for drop: int in range(0, before.size() + 1):
		var keep: int = before.size() - drop
		if keep > now.size():
			continue
		var same: bool = true
		for i: int in keep:
			if before[drop + i] != now[i]:
				same = false
				break
		if same:
			return now.slice(keep)
	return now.duplicate()


func _find_hud() -> Node:
	if _hud != null and is_instance_valid(_hud):
		return _hud
	_hud = null
	if current_scene != null and is_instance_valid(current_scene):
		_hud = current_scene.get_node_or_null("%FieldPhoneHUD")
	if _hud == null:
		_hud = _search_hud(root, 0)
	return _hud


func _search_hud(node: Node, depth: int) -> Node:
	if node == null or depth > 24:
		return null
	var scr: Script = node.get_script() as Script
	while scr != null:
		if scr.get_global_name() == &"FieldPhoneHUD":
			return node
		scr = scr.get_base_script()
	for child: Node in node.get_children():
		var found: Node = _search_hud(child, depth + 1)
		if found != null:
			return found
	return null


func _safe_get(node: Node, prop: StringName) -> Variant:
	if node == null:
		return null
	var v: Variant = node.get(prop)
	return _json_safe(v)


func _safe_call(node: Node, method: StringName, args: Array = []) -> Variant:
	if node == null or not node.has_method(method):
		return null
	return _json_safe(node.callv(method, args))


## Turns a value into something JSON can hold.
func _json_safe(v: Variant, depth: int = 0) -> Variant:
	if depth > 4:
		return str(v)
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return v
		TYPE_FLOAT:
			return v if is_finite(v) else null
		TYPE_STRING_NAME:
			return str(v)
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY:
			var out: Array = []
			for item: Variant in v:
				out.append(_json_safe(item, depth + 1))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k: Variant in (v as Dictionary):
				d[str(k)] = _json_safe((v as Dictionary)[k], depth + 1)
			return d
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR2I, TYPE_VECTOR3I:
			return str(v)
	return str(v)


func _write_result(completed: bool) -> void:
	if _out_dir == "":
		return
	var done: bool = completed and _ended_by == ""
	var fps_min: float = 0.0
	var fps_avg: float = 0.0
	if not _fps.is_empty():
		fps_min = _fps[0]
		var total: float = 0.0
		for f: float in _fps:
			fps_min = minf(fps_min, f)
			total += f
		fps_avg = total / float(_fps.size())
	var result: Dictionary = {
		"ok": done,
		"complete": done,
		"seed": _seed,
		"steps": _step_results,
		"snapshots": _snapshots,
		"screenshots": _shots,
		"phone_log_new": _phone_new,
		"hud_log_new": _hud_new,
		"errors": _errors,
		"fps": {"min": fps_min, "avg": snappedf(fps_avg, 0.1), "samples": _fps.size()},
	}
	if _ended_by != "":
		result["ended_by"] = _ended_by
	var fh: FileAccess = FileAccess.open(_out_dir.path_join("result.json"), FileAccess.WRITE)
	if fh == null:
		printerr("playtest_agent: cannot write result.json")
		return
	fh.store_string(JSON.stringify(result, "  "))
	fh.close()
