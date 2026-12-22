extends RefCounted
## Form C-1 on screen: the corkboard on the dome's wall, the panel at 1280 by 720 in every state,
## the bench game inside it, Sora-7's badge and its line on the robots panel.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const SETTINGS: String = "user://test_form_c1_ui.cfg"
const ROBOT: String = "TR-4"

var _tree: SceneTree
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


## Runs `body` on the real farm with four robots, put back after.
func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var held: Dictionary = {}
	for field: String in ["credential_state", "credential_secret", "robots", "quest_state", "player_places", "phone_log", "phone_count", "exposure_tier", "certificates"]:
		var value: Variant = GameState.get(field)
		held[field] = value.duplicate(true) if value is Dictionary or value is Array else value
	var blocked: bool = RoverController.input_blocked
	var waits: bool = GameClock.morning_waits
	var settings: String = MinigameSettings.path
	MinigameSettings.path = SETTINGS
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
		GameClock.morning_waits = false
		GameState.exposure_tier = 0
		for i: int in 4:
			GameState.robots["TR-%d" % (i + 1)] = { "frame": "trellis", "name": "Robot", "state": "released", "done_day": 1, "ordered_by": GameState.local_player_id }
		GameState._sync_robot_sensors(GameState.robots)
		GameState.credential_state = {}
		GameState.credential_secret = {}
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		await body.call()
		GameState.robots = held["robots"]
		GameState._sync_robot_sensors(GameState.robots)
		return "\n".join(_problems))
	for field: String in held:
		GameState.set(field, held[field])
	GameState.credential_changed.emit()
	RoverController.input_blocked = blocked
	GameClock.morning_waits = waits
	MinigameSettings.path = settings
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(SETTINGS)
	return result


func _need(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)


func _go(stage: String, more: Dictionary = {}) -> void:
	GameState.credential_state = FormC1.begin(ROBOT)
	GameState.credential_state.stage = stage
	GameState.credential_state.merge(more, true)
	_need(FormC1.problem(GameState.credential_state, GameState.robots) == "", "The test's own state at %s: %s" % [stage, FormC1.problem(GameState.credential_state, GameState.robots)])
	GameState.credential_changed.emit()


func _result(you: float = 40.31, u: float = 1.52, choice: String = "whole") -> Dictionary:
	return { "you": you, "u_you": u, "sora": 40.12, "u_sora": 0.61, "ref": 40.05, "u_ref": 0.1, "by": GameState.local_player_id, "day": 8, "u_choice": choice }


## Every state the screen can be in, longest words first.
func _states() -> Dictionary:
	return {
		"posted": {},
		"locked": { "looks": 12 },
		"exam waiting": { "arrive_day": 10 },
		"exam failed": { "arrive_day": 11, "result": _result(42.9, 0.06, "small") },
		"exam failed, capsule here": { "arrive_day": 9, "result": _result(42.9, 0.06, "small") },
		"exam read": { "arrive_day": 9, "reading": { "by": GameState.local_player_id, "x": 40.31, "u_hand": 0.6 } },
		"sponsored": { "round_day": 37, "last_round": 0.42, "result": _result() },
		"sponsored wide": { "round_day": 37, "last_round": 0.42, "bench": 40, "result": _result(40.31, 2.9, "wide") },
		"sponsored concern": { "round_day": 37, "result": _result(), "concern": { "unit": "rover_steering_encoder", "tell": "guard_band" }, "concern_day": 9 },
		"suspended overdue": { "why": "overdue", "suspended_day": 9 },
		"suspended round": { "why": "round", "suspended_day": 9, "last_round": 1.31 },
		"suspended returned": { "why": "returned", "suspended_day": 9 },
	}


func _screen() -> FormC1UI:
	return _tree.get_first_node_in_group(FormC1UI.GROUP) as FormC1UI


func _press(key: String) -> void:
	var button: Button = _screen().button_for(key)
	if button == null:
		_problems.append("Missing: " + key)
		return
	_screen()._message.text = ""
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	_need(_screen()._game != null or _screen()._message.text != "", "No reply to " + key)


func _check_fit(when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen()._panel.get_global_rect()
	_need(panel.size.x <= 1256 and panel.size.y <= 700, "The panel overflows 1280 by 720 at %s: %s." % [when, panel])
	for control: Control in _screen()._panel.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and (control is Label or control is Button):
			_need(panel.encloses(control.get_global_rect()), "Doesn't fit at %s: %s." % [when, control.text])
			_need(not control.text.contains("%s") and not control.text.contains("[PLACEHOLDER]"), "Unfilled text at %s: %s." % [when, control.text])
	_need(_tree.root.gui_get_focus_owner() in _screen()._stops, "Nothing has the focus at %s." % when)


func _small(body: Callable) -> void:
	var old_scale: Vector2i = _tree.root.content_scale_size
	var old_size: Vector2i = _tree.root.size
	_tree.root.content_scale_size = Vector2i(1280, 720)
	_tree.root.size = Vector2i(1280, 720)
	var from := Node.new()
	_tree.root.add_child(from)
	await body.call(from)
	if _screen() != null:
		_screen().free()
	from.free()
	_tree.root.content_scale_size = old_scale
	_tree.root.size = old_size


func test_every_state_fits_and_keeps_the_focus() -> String:
	return await _run(func() -> void:
		await _small(func(from: Node) -> void:
			_need(not FormC1UI.open_for(from), "Nothing to open before the form.")
			_go("posted")
			FormC1UI.open_for(from)
			var states: Dictionary = _states()
			for key: String in states:
				_go(key.get_slice(" ", 0).trim_suffix(","), states[key])
				await _check_fit(key)
			_go("suspended", { "why": "round", "suspended_day": 9 })
			_need(_screen().button_for("retake") == null, "No retake before its instruments are done.")
			_go("sponsored", _states()["sponsored concern"])
			_need(_screen().button_for("keep") != null, "A concern can be kept.")
			for button: Button in _screen()._stops:
				_need(str(button.get_meta(&"station_key")) in ["keep", "close"], "A player has no way to take a credential back: " + button.text)))


## Sponsoring can't be undone, so no page opens with a finger on it.
func test_a_page_opens_on_close() -> String:
	return await _run(func() -> void:
		await _small(func(from: Node) -> void:
			_go("posted")
			FormC1UI.open_for(from)
			for key: String in ["posted", "locked", "posted"]:
				_go(key)
				await _tree.process_frame
				_need(_tree.root.gui_get_focus_owner() == _screen()._close, "%s should open on Close." % key)
			_screen().button_for("lock").grab_focus()
			GameState.credential_changed.emit()
			await _tree.process_frame
			_need(_tree.root.gui_get_focus_owner() == _screen().button_for("lock"), "A redraw keeps the focus.")))


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		await _small(func(from: Node) -> void:
			_go("posted")
			FormC1UI.open_for(from)
			_need(_screen().button_for("sponsor") != null and _screen().button_for("lock") != null, "Two answers.")
			await _press("lock")
			_need(GameState.credential_stage == "locked" and _screen().button_for("lock") == null, "The lock is kept.")
			await _press("sponsor")
			_need(GameState.credential_stage == "exam" and _screen().button_for("measure") == null, "It is in, and the capsule isn't here.")
			GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 8.0)
			FormC1.dawn(GameState, 10)
			# Everything exact, so an honest U passes for certain.
			GameState.get_sensor("torque_standard").error = 0.0
			GameState.get_sensor("torque_standard").cal_due_day = 100
			GameState.certificates["torque_standard"] = { "id": "TEST" }
			for id: String in GameState.robot_sensor_ids(ROBOT):
				GameState.get_sensor(id).error = 0.0
			await _tree.process_frame
			await _press("measure")
			_need(_screen()._game != null and not _screen()._panel.visible, "The bench game takes the screen.")
			var rounds: int = 0
			while _screen()._game != null and rounds < 5:
				rounds += 1
				_screen()._game.skip()
				await _tree.process_frame
				await _tree.process_frame
			_need(rounds == 2 and _screen()._panel.visible, "A practice go and the real one: %d" % rounds)
			_need(not (GameState.credential_state.reading as Dictionary).is_empty(), "A skipped game still reads: " + _screen()._message.text)
			await _check_fit("read")
			await _press("submit:guess")
			_need(GameState.credential_stage == "exam" and not (GameState.credential_state.reading as Dictionary).is_empty(), "Too wide is sent back, and the reading stands.")
			await _press("submit:whole")
			_need(GameState.credential_stage == "sponsored" and _screen().find_children("Track", "Control", true, false).size() == 2, "Passed, with two bars.")
			for label: Node in _screen().find_children("Who*", "Label", true, false):
				_need(not (label as Label).clip_text and (label as Label).size.x >= (label as Label).get_minimum_size().x and (label as Label).text != "", "Each bar says whose it is.")
			await _check_fit("sponsored")))


func test_keys_and_pad_go_round_and_close() -> String:
	return await _run(func() -> void:
		await _small(func(from: Node) -> void:
			_go("posted")
			FormC1UI.open_for(from)
			await _tree.process_frame
			var seen: Array = []
			for i: int in _screen()._stops.size():
				seen.append(_tree.root.gui_get_focus_owner())
				var down := InputEventAction.new()
				down.action = &"ui_down"
				down.pressed = true
				_screen()._input(down)
			_need(seen.size() == 3 and _screen()._stops.all(func(stop: Button) -> bool: return stop in seen), "Every button can be reached.")
			var cancel := InputEventAction.new()
			cancel.action = &"ui_cancel"
			cancel.pressed = true
			_screen()._input(cancel)
			_need(_screen()._closing, "Cancel closes it.")))


func test_the_bench_names_who_signed_for_the_robot() -> String:
	return await _run(func() -> void:
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var bench: CalBenchUI = dome.get(&"_bench_ui")
		var unit: String = GameState.HYGROMETER_ID
		_go("locked")
		var record: Dictionary = GameState.calibrate(unit, "player_1", false, 0.0, ROBOT)
		_need(record.has("result") and not bench._last_record_text(unit).contains("signed by"), "Nobody has signed it: %s" % record.get("reason", ""))
		FormC1.supervised(GameState, ROBOT, record, "player_1")
		_need(bench._last_record_text(unit).contains(", signed by %s, Supervising signatory," % Cosmetics.player_initials(GameState, "player_1")), "The bench names the supervisor: " + bench._last_record_text(unit))
		dome.free())


func test_the_board_hangs_clear_and_opens_the_form() -> String:
	return await _run(func() -> void:
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var board: CorkBoard = dome.get_node("CorkBoard")
		_need(board.visible and not board.form.visible and not board.click.enabled and board.click.collision_layer == 0, "An empty board is a board.")
		_go("")
		_need(not board.click.enabled, "Sora-7 is new here: no form yet.")
		for stage: String in ["posted", "locked"]:
			_go(stage)
			_need(board.form.visible and board.click.enabled and board.click.verb != "" and not board._stamp.visible, "The form hangs at " + stage)
		var own := AABB(board.global_position - CorkBoard.BOARD_SIZE / 2.0, CorkBoard.BOARD_SIZE).grow(0.08)
		for path: String in ["Airlock/Frame", "Airlock/Door", "PlanBoard/Frame"]:
			var other: CSGBox3D = dome.get_node(path)
			_need(not own.intersects(AABB(other.global_position - other.size / 2.0, other.size)), "It overlaps " + path)
		# No other thing to use has its middle on the board, or the board's middle on it.
		for other: Node in dome.find_children("*", "Area3D", true, false):
			if other is Clickable and other != board.click:
				_need(not own.grow(0.2).has_point((other as Node3D).global_position), "Too near: %s" % other.get_path())
		board.click.activate()
		_need(_screen() != null, "Using it opens the form.")
		if _screen() != null:
			_screen().free()
		dome.free())


func test_the_badge_and_the_robots_panel() -> String:
	return await _run(func() -> void:
		_go("locked")
		var stand := RobotStand.new()
		_tree.root.add_child(stand)
		var badges: Array[Node] = stand.find_children("Badge", "MeshInstance3D", true, false)
		_need(badges.size() == 1 and badges[0].get_parent().name == "Robot_" + ROBOT, "One badge, on Sora-7.")
		stand.free()
		for stage: String in ["", "posted", "locked"]:
			_go(stage)
			_need(FormC1.panel_line(GameState, ROBOT) != "" and FormC1.panel_line(GameState, "TR-1") == "", "The panel's line at '%s'." % stage))
