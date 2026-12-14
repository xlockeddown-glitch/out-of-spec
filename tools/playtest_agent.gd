extends SceneTree
## Model-driven playtest driver: plays a JSON action script in a windowed run, taking
## screenshots and state snapshots, then writes result.json.
## Run: godot --path . --script res://tools/playtest_agent.gd -- script=<abs .json> out=<abs dir> [seed=N] [playtest]
## `playtest` is the unlocked start (passed only for cards with start: unlocked).
## Never writes a save (SaveGame.farm_open stays false). Never assumes the player starts
## in the rover; the first snapshot reports on_foot.
## result.json is rewritten after every step, with "complete": false until the script
## finishes. A quit or crash leaves that partial file. An early quit sets "ended_by": "game_quit".

const Steps: GDScript = preload("res://tools/playtest_agent_steps.gd")

var _farm: Node = null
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
var _save_game: Node = null
var _unsafe: bool = false  # set when farm_open turns true mid-run; the run stops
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
	_close_farm()
	_end(1)


func _close_farm() -> void:
	# Never quit with the farm open: SaveGame saves on close while farm_open is true.
	var save_game: Node = root.get_node_or_null("SaveGame")
	if save_game != null:
		save_game.set(&"farm_open", false)
	if _farm != null and is_instance_valid(_farm):
		root.remove_child(_farm)
		_farm.free()
		_farm = null


func _farm_open_state(save_game: Node) -> int:
	var value: Variant = save_game.get(&"farm_open")
	if typeof(value) != TYPE_BOOL:
		return -1
	return 1 if bool(value) else 0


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
	if DisplayServer.get_name() == "headless":
		print("playtest_agent: requires a windowed display (DisplayServer is headless).")
		quit(1)
		return
	var args: Dictionary = _parse_args()
	_script_path = str(args.get("script", ""))
	_out_dir = str(args.get("out", ""))
	_playtest = bool(args.get("playtest", false))
	if args.has("seed"):
		_has_seed = true
		_seed = int(str(args["seed"]))
	if _script_path == "" or _out_dir == "":
		_fail("need script=<abs path> and out=<abs dir>")
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_script_path))
	if typeof(parsed) != TYPE_DICTIONARY or typeof((parsed as Dictionary).get("steps", null)) != TYPE_ARRAY:
		_fail("script is not {\"steps\": [...]}")
		return

	var farm_scene: PackedScene = load("res://scenes/main_farm.tscn") as PackedScene
	var save_game: Node = root.get_node_or_null("SaveGame")
	var game_clock: Node = root.get_node_or_null("GameClock")
	var game_state: Node = root.get_node_or_null("GameState")
	if farm_scene == null or save_game == null or game_clock == null or game_state == null:
		_fail("missing main_farm.tscn or an autoload")
		return
	if _farm_open_state(save_game) < 0:
		_fail("SaveGame.farm_open is missing or not a bool")
		return
	save_game.set(&"farm_open", false)
	game_clock.set(&"elapsed_days", 0.0)
	game_state.call("new_farm")
	if _has_seed:
		game_state.call("set_world_seed", _seed)
	else:
		_seed = int(game_state.get(&"world_seed"))
	if _playtest:
		var unlock: GDScript = load("res://scripts/autoload/PlaytestUnlock.gd") as GDScript
		if unlock != null:
			unlock.call("apply", game_state)
	var farm: Node = farm_scene.instantiate()
	if farm == null:
		_fail("could not instantiate main_farm.tscn")
		return
	root.add_child(farm)
	_farm = farm
	if _farm_open_state(save_game) != 0:
		_fail("SaveGame.farm_open is not false after adding the farm; refusing to play (could autosave).")
		return
	# Phone lines from the new game's start count as new in the first snapshot.
	_phone_seen = 0
	_save_game = save_game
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
			if _unsafe or _farm_open_state(save_game) != 0:
				save_game.set(&"farm_open", false)
				_errors.append("SaveGame.farm_open became true by step %d; aborting" % i)
				aborted = true
				break
			if not is_instance_valid(_farm):
				_errors.append("farm freed after step %d; aborting" % i)
				aborted = true
				break
		if not aborted and not _quit_noted:
			await _sleep(0.5)
			if not _quit_noted:
				await _shot("end")
				_snapshot()
	if _quit_noted:
		if _save_game != null and is_instance_valid(_save_game):
			_save_game.set(&"farm_open", false)
		_write_result(false)
	else:
		_write_result(not aborted)
	_playing = false
	if _quit_noted:
		return
	_close_farm()
	_end(0)


func _do_step(step: Dictionary, farm_commands: Node) -> Dictionary:
	var what: String = str(step["do"])
	match what:
		"hold":
			var action: StringName = StringName(str(step["action"]))
			if not InputMap.has_action(action):
				return {"ok": false, "error": "no InputMap action '%s'" % str(action)}
			Input.action_press(action)
			await _sleep(float(step["secs"]))
			Input.action_release(action)
			return {"ok": true}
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


## Waits `secs` of real time, sampling fps once a second. Stops early (and marks the
## run unsafe) if SaveGame.farm_open ever turns true, so nothing autosaves.
func _sleep(secs: float) -> void:
	var end_ms: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end_ms:
		if _quit_noted:
			return
		await process_frame
		if _save_game != null and _farm_open_state(_save_game) != 0:
			_save_game.set(&"farm_open", false)
			_unsafe = true
			return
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
	snap["rover_position"] = null
	if _farm != null and is_instance_valid(_farm):
		var rover: Node3D = _farm.get_node_or_null("WorldView/WorldViewport/World/Rover") as Node3D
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
	if _farm != null and is_instance_valid(_farm):
		_hud = _farm.get_node_or_null("%FieldPhoneHUD")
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
