extends RefCounted
## The drill rig screen (slice 384): it opens by the seam, shows only legal jobs, and
## shows the host's reply line.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 384
const WD1: String = "reference_gauge"

var _tree: SceneTree
var _holder: Button
var _screen: WellUI
var _problems: Array[String] = []
var _helper := StateHelper.new()


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_guest: bool = FarmCommands.guest
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	var old_well: Dictionary = GameState.well_state.duplicate(true)
	var old_secret: Dictionary = GameState.well_secret.duplicate(true)
	var old_owned: Dictionary = GameState.owned_standards.duplicate(true)
	var old_days: float = GameClock.elapsed_days
	var old_waits: bool = GameClock.morning_waits
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
		GameClock.morning_waits = false
		GameState.world_seed = SEED
		GameState.claim_secret = ClaimCase.draw_secret(SEED)
		GameState.claim_state = ClaimCase.clean()
		GameState.claim_state.stake = { "good": true, "seam": [_seam().x, _seam().y] }
		GameState.well_state = WellRig.clean()
		GameState.well_secret = {}
		GameState.owned_standards.erase(WD1)
		_stand(_seam())
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameState.well_state = old_well
	GameState.well_secret = old_secret
	GameState.owned_standards = old_owned
	GameClock.elapsed_days = old_days
	GameClock.morning_waits = old_waits
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.guest = old_guest
	RoverController.input_blocked = old_block
	return result


func _seam() -> Vector2:
	var seams: Array = ClaimCase.draw_secret(SEED).seams
	return Vector2(seams[0][0], seams[0][1])


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


func _open() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not WellUI.open_for(_holder):
		_problems.append("Couldn't open: '%s'" % WellUI.reach_problem())
	_screen = _tree.get_first_node_in_group(WellUI.GROUP) as WellUI
	if _screen == null:
		_screen = WellUI.new()
		_tree.root.add_child(_screen)


func _keys() -> Array[String]:
	var out: Array[String] = []
	for button: Button in _screen.find_children("*", "Button", true, false):
		var key: String = str(button.get_meta(&"station_key", ""))
		if key != "" and key != "close" and not button.is_queued_for_deletion():
			out.append(key)
	out.sort()
	return out


func _press(key: String) -> void:
	var button: Button = _screen.button_for(key)
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + key)
		return
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame


func _shows(text: String) -> bool:
	for label: Label in _screen.find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion() and text in label.text:
			return true
	return false


func _expect(keys: Array[String], when: String) -> void:
	var want: Array[String] = keys.duplicate()
	want.sort()
	if _keys() != want:
		_problems.append("%s the buttons should be %s, got %s." % [when, want, _keys()])


func test_it_opens_by_the_seam_and_blocks_driving() -> String:
	return await _run(func() -> void:
		_open()
		if not RoverController.input_blocked:
			_problems.append("The screen should block driving.")
		if _screen.find_child("Dial", true, false) is not PressureDial:
			_problems.append("The screen should show a pressure dial.")
		_expect(["setup"], "Before the rig,")
		_screen.free()
		_stand(_seam() + Vector2(WellRig.REACH_M + 5.0, 0))
		if WellUI.open_for(_holder):
			_problems.append("Too far from the seam, the screen should not open."))


func test_only_legal_buttons_and_the_reply_line_shows() -> String:
	return await _run(func() -> void:
		_open()
		await _press("setup")
		if GameState.well_state.get("stage", "") != "set":
			_problems.append("Set up should put the rig up: %s" % [GameState.well_state])
			return
		var said: String = WellRig.line("set_up")
		if not _shows(said.substr(0, mini(20, said.length()))):
			_problems.append("The reply line should show after set up.")
		_stand(Vector2(GameState.well_state.site[0], GameState.well_state.site[1]))
		_expect(["bolt", "listen", "valve_down", "valve_up"], "Set up without the WD-1,")
		if _screen.button_for("valve_down") != null:
			_problems.append("Valve - should be locked with the valve shut.")
		if not _shows(WellRig.line("ui_no_wd1")):
			_problems.append("Without the WD-1, the screen should say where to get one.")
		await _press("bolt")
		_expect(["listen", "push", "reset", "valve_down", "valve_up"], "Bolted without the WD-1,")
		await _press("valve_up")
		if int(GameState.well_state.valve) != 1:
			_problems.append("Valve + should open the valve a notch.")
		await _press("listen")
		var key: String = "listen_" + str(WellRig.band(GameState.well_state))
		var clue: String = WellRig.line(key)
		if not _shows(clue.substr(0, mini(20, clue.length()))):
			_problems.append("Listening should show the true-pressure clue.")
		GameState.owned_standards[WD1] = 0
		GameState.well_changed.emit()
		await _tree.process_frame
		_expect(["check", "listen", "push", "reset", "valve_down", "valve_up"], "With the WD-1, before a check,")
		await _press("check")
		_expect(["check", "listen", "push", "reset", "trim", "valve_down", "valve_up"], "After a check,")
		if not _shows(WellRig.line("ui_ref").split("%")[0].strip_edges()):
			_problems.append("After a check the WD-1 reading should show."))


func test_status_lines_follow_the_view() -> String:
	var none: Array[String] = WellUI.status_lines({ "rig": false })
	if none != [WellRig.line("ui_stage_none")]:
		return "With no rig, one line: %s" % [none]
	var view: Dictionary = { "rig": true, "stage": "drilling", "band_lo": 110.0, "band_hi": 130.0, "pipes": 1, "sections": 3,
		"mud": 3, "mud_max": 6, "valve": 12, "valve_max": 20, "tries": 4, "burps": 2, "cracks": 1, "wd1": true, "ref": 121.5 }
	var lines: Array[String] = WellUI.status_lines(view)
	var all: String = "\n".join(lines)
	for want: String in ["1", "3", "12", "20", "110", "130"]:
		if not all.contains(want):
			return "The status should show %s: %s" % [want, all]
	if lines.size() != 7:
		return "Drilling with a WD-1 reading should give seven lines: %s" % [lines]
	return ""
