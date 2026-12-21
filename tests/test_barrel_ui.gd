extends RefCounted
## First Barrel (slice 385). Press the screen's buttons on a paused farm so the
## scale only moves when the test advances the pump.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const WellTests: GDScript = preload("res://tests/test_well_site.gd")
const SEED: int = 385

var _tree: SceneTree
var _holder: Button
var _screen: BarrelUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	var old_remote: Callable = FarmCommands.remote
	var old_waits: bool = GameClock.morning_waits
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		GameState.world_seed = SEED
		GameState.well_state = WellTests._state("done", 3, 3)
		GameState.barrel_state = BarrelCase.clean()
		GameState.barrel_secret = {}
		GameState.marmalade_state = {}
		GameState.marmalade_secret = {}
		_stand(WellUI.spot())
		if BarrelUI.open_for(_holder):
			_screen = _tree.get_first_node_in_group(BarrelUI.GROUP) as BarrelUI
		if not is_instance_valid(_screen):
			return "Couldn't open at the well: " + BarrelUI.reach_problem()
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameClock.morning_waits = old_waits
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.remote = old_remote
	RoverController.input_blocked = old_block
	return result


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


func _expect(keys: Array[String]) -> void:
	var live: Array[String] = []
	for button: Button in _screen.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled:
			live.append(button.get_meta(&"station_key"))
	if live != keys + ["close"]:
		_problems.append("Expected %s and close, got %s." % [keys, live])


func _press(key: String, reply: String = "") -> void:
	var button: Button = _screen.button_for(key)
	if button == null or button.disabled or not button.is_visible_in_tree():
		_problems.append("Missing or locked: " + key)
		return
	_screen._message.text = ""
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	if _screen._message.text == "" or (reply != "" and not _screen._message.text.begins_with(BarrelCase.line(reply).split("%")[0])):
		_problems.append("Wrong reply to %s: %s." % [key, _screen._message.text])


func test_the_weight_and_span_buttons_move_the_kg_dial() -> String:
	return await _run(func() -> void:
		if not RoverController.input_blocked:
			_problems.append("The screen should block driving.")
		var dial: PressureDial = _screen.find_child("Dial", true, false)
		if dial == null or dial.full_scale != 600.0 or dial.unit != "kg" or dial.lo != 390.0 or dial.hi != 410.0:
			_problems.append("The kg face should run to 600 with a green band at 390 to 410.")
		_expect(["setup"])
		await _press("setup", "set_up")
		_expect(["weight", "pump"])
		GameState.barrel_secret.error = 4
		await _press("weight", "weight_high")
		_expect(["weight", "span_down", "span_up"])
		if dial.value != 54.0 or not _screen._notch.visible or _screen._weight.text != BarrelCase.line("ui_hanging") % ["50", "54.0"]:
			_problems.append("The stamped weight should show its own reading and the screw.")
		await _press("span_up", "weight_high")
		if dial.value != 55.0 or GameState.barrel_state.span != 1:
			_problems.append("Span + should turn one notch up.")
		await _press("span_down", "weight_high")
		if dial.value != 54.0 or GameState.barrel_state.span != 0:
			_problems.append("Span − should turn one notch down.")
		await _press("weight", "lifted")
		if dial.value != 0.0 or _screen._notch.visible:
			_problems.append("The weight and screw should be off the scale.")
		_expect(["weight", "pump"]))


func test_pump_wait_stop_drain_check_then_sell() -> String:
	return await _run(func() -> void:
		await _press("setup")
		GameState.barrel_secret.error = 4
		await _press("weight")
		for i: int in 4:
			await _press("span_down", "weight_right" if i == 3 else "weight_high")
		await _press("weight")
		await _press("pump", "started")
		_expect(["pump", "wait"])
		await _press("wait", "waited")
		if _screen._dial.value != 40.0:
			_problems.append("An hour on a true scale should add 40 kg.")
		await _press("pump", "stopped")
		_expect(["weight", "pump", "drain", "sell"])
		await _press("sell", "check")
		await _press("drain", "drained")
		if _screen._dial.value != 20.0 or _screen._checked.text != BarrelCase.line("ui_checked") % ["40", "40"]:
			_problems.append("Draining should keep Roz's previous check.")
		await _press("weight")
		if _screen._dial.value != 70.0:
			_problems.append("The dial should include both wax and weight.")
		await _press("weight")
		await _press("pump")
		BarrelCase.fill(GameState, 1.0)
		_expect(["weight", "drain", "sell"])
		await _press("sell", "sold")
		if _screen._test.visible:
			_problems.append("A sold tank shouldn't ask for the test weight.")
		if _screen.shown.stage != "sold" or _screen._message.text != BarrelCase.line("sold") % ["400", "200"]:
			_problems.append("Sale should show the mass and pay.")
		_expect(["next"]))


func _action(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_screen._input(event)


func test_keyboard_and_pad_actions_skip_locked_jobs_and_turn_the_screw() -> String:
	return await _run(func() -> void:
		_action(&"ui_accept")
		_action(&"ui_down")
		if _tree.root.gui_get_focus_owner() != _screen.button_for("pump"):
			_problems.append("Down should skip the locked screw.")
		_action(&"ui_up")
		_action(&"ui_accept")
		_action(&"ui_left")
		if _screen.shown.span != -1:
			_problems.append("Left should turn the screw against the weight.")
		_action(&"ui_right")
		if _screen.shown.span != 0:
			_problems.append("Right should turn the screw back.")
		_action(&"ui_cancel")
		await _tree.process_frame
		if is_instance_valid(_screen):
			_problems.append("Cancel should close the screen."))


func test_focus_stays_put_as_the_reading_climbs() -> String:
	return await _run(func() -> void:
		await _press("setup")
		await _press("pump")
		var wait_button: Button = _screen.button_for("wait")
		wait_button.grab_focus()
		for i: int in 3:
			var before: float = _screen._dial.value
			BarrelCase.fill(GameState, 0.01)
			await _tree.process_frame
			if _screen._dial.value <= before or _tree.root.gui_get_focus_owner() != wait_button:
				_problems.append("The scale should climb without losing focus.")
		await _press("pump", "stopped"))


func _check_fit() -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen._panel.get_global_rect()
	if panel.size.x > 1256 or panel.size.y > 696:
		_problems.append("The panel overflows 1280 by 720: %s." % panel)
	for control: Control in _screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		if not panel.encloses(control.get_global_rect()) or control.get_theme_font_size(&"font_size") < 22:
			_problems.append("A label or button doesn't fit: %s." % control.text)


func test_every_stage_fits_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check_fit()
		await _press("setup")
		await _check_fit()
		await _press("weight")
		await _check_fit()
		await _press("weight")
		await _press("pump")
		await _check_fit()
		BarrelCase.fill(GameState, 1.0)
		await _press("sell")
		await _check_fit()
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


func test_walking_away_closes_and_returns_focus() -> String:
	return await _run(func() -> void:
		_stand(WellUI.spot() + Vector2.RIGHT * (WellRig.REACH_M + 2.0))
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder:
			_problems.append("Walking away should close and give focus back.")
		if BarrelUI.open_for(_holder):
			_problems.append("The screen should not open from here."))


func test_removing_the_barrel_closes_the_screen() -> String:
	return await _run(func() -> void:
		await _press("setup")
		GameState.barrel_state = {}
		GameState.barrel_changed.emit()
		await _tree.process_frame
		if is_instance_valid(_screen):
			_problems.append("No barrel left, but the screen stayed open."))


func test_guest_sends_the_live_guard_and_shows_the_hosts_refusal() -> String:
	return await _run(func() -> void:
		await _press("setup")
		await _press("pump")
		GameState.barrel_secret = {}
		FarmCommands.guest = true
		var sent: Array = []
		FarmCommands.remote = func(action: StringName, args: Array) -> Dictionary:
			sent.append([action, args])
			await _tree.process_frame
			return { "ok": false, "reason": BarrelCase.line("moved_on") }
		# A tick between the last refresh and the press must be in the guard.
		GameState.barrel_state.reads = 24.0
		await _press("pump", "moved_on")
		if sent != [[&"barrel_pump", [false, 24.0, 0, false, true]]]:
			_problems.append("Wrong guest command: %s." % [sent])
		if not GameState.barrel_secret.is_empty() or not GameState.barrel_state.pumping:
			_problems.append("A guest must wait for the host to change the tank."))


## Close or free the screen while the host's answer is on its way.
func test_leaving_before_the_host_answers_is_safe() -> String:
	for way: String in ["button", "walk", "free"]:
		var why: String = await _run(_leave_waiting.bind(way))
		if why != "":
			return "%s: %s" % [way, why]
	return ""


func _leave_waiting(way: String) -> void:
	await _press("setup")
	FarmCommands.guest = true
	var host: Dictionary = { "asked": 0, "go": false, "answered": 0 }
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
		host.asked += 1
		while not host.go:
			await _tree.process_frame
		host.answered += 1
		return { "ok": false, "reason": BarrelCase.line("moved_on") }
	_screen.button_for("pump").pressed.emit()
	await _tree.process_frame
	if host.asked != 1 or not _screen._busy or _screen._close.disabled:
		_problems.append("Close should stay live while the host thinks.")
	match way:
		"button":
			_screen._close.pressed.emit()
		"walk":
			_stand(WellUI.spot() + Vector2.RIGHT * (WellRig.REACH_M + 2.0))
		"free":
			_screen.free()
	await _tree.process_frame
	await _tree.process_frame
	if is_instance_valid(_screen) or RoverController.input_blocked or _tree.root.gui_get_focus_owner() != _holder:
		_problems.append("Leaving should free the keys and the focus at once.")
	host.go = true
	await _tree.process_frame
	await _tree.process_frame
	if host.answered != 1 or RoverController.input_blocked or _tree.root.gui_get_focus_owner() != _holder:
		_problems.append("The late answer should change nothing.")


func test_the_old_pressure_face_keeps_its_scale_and_angles() -> String:
	var dial: PressureDial = PressureDial.new()
	var old: bool = dial.full_scale == GaugeRules.FULL_SCALE_KPA and dial.major == 50.0 and dial.minor == 10.0 and dial.unit == "kPa"
	dial.free()
	for kpa: float in [0.0, 50.0, 125.0, 250.0]:
		if not is_equal_approx(PressureDial.angle_for(kpa), deg_to_rad(135.0 + 270.0 * kpa / GaugeRules.FULL_SCALE_KPA)):
			return "The old pressure angle changed at %s." % kpa
	return "" if old else "The pressure dial defaults changed."


func _repeat_barrel() -> void:
	await _press("setup")
	GameState.barrel_state.span = -GameState.barrel_secret.error
	await _press("pump")
	BarrelCase.fill(GameState, 1.0)
	await _press("sell")
	await _press("next")


func test_repeat_well_focus_check_and_hidden_sale() -> String:
	return await _run(func() -> void:
		GameState.owned_standards.erase(WellRig.WD1_ID)
		await _repeat_barrel()
		if not _screen._well.visible or _screen._office.visible or _screen.button_for("sell") != null \
				or _screen.button_for("check") != null or _screen._sheet.visible:
			_problems.append("Only the well, tank and drum should show. No WD-1 or past sale yet.")
		var dial: PressureDial = _screen._pressure
		if dial.value != GameState.marmalade_state.dial or dial.lo != WellRig.band_lo() or dial.hi != WellRig.band_hi():
			_problems.append("The pressure face should follow the repeat gauge.")
		_screen.button_for("listen").grab_focus()
		_action(&"ui_right")
		if GameState.marmalade_state.valve != 1 or _tree.root.gui_get_focus_owner() != _screen.button_for("listen"):
			_problems.append("Right should turn the valve without stealing focus.")
		await _press("listen")
		GameState.owned_standards[WellRig.WD1_ID] = 1
		GameState.marmalade_changed.emit()
		await _press("check")
		if dial.marker < 0.0:
			_problems.append("A check should mark the reference pressure.")
		await _press("trim")
		await _press("valve_down")
		if dial.marker >= 0.0 or _screen.button_for("trim") != null:
			_problems.append("A change of valve must clear the check."))


func test_repeat_cards_fit_1280_by_720_including_the_last_sheet() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		GameState.owned_standards[WellRig.WD1_ID] = 1
		await _repeat_barrel()
		await _check_fit()
		await _press("check")
		await _press("weight")
		await _check_fit()
		GameState.barrel_span(-GameState.barrel_secret.error)
		await _press("weight")
		await _press("pump")
		await _check_fit()
		BarrelCase.fill(GameState, 1.0)
		await _press("seal")
		await _check_fit()
		if _screen.button_for("pump") != null or _screen.button_for("next") != null or _screen._sheet.visible:
			_problems.append("A waiting drum must keep the tank locked and contents private.")
		var batch: Dictionary = GameState.marmalade_state
		batch.phase = "rest"
		batch.drum_at = ""
		batch.stamp = 0.0
		batch.sheet = MarmaladeRun.sheet_for(384.0, 400.0, 0.4)
		GameState.marmalade_changed.emit()
		await _check_fit()
		if _screen.button_for("next") != null or not _screen._sheet.text.contains("Grade C") or not _screen._sheet.text.contains("77 CR"):
			_problems.append("Show the last sheet and rest the well.")
		GameClock.elapsed_days = GameClock.elapsed_at_hour(batch.rest_day, 8.0)
		_screen._refresh()
		await _press("next")
		await _check_fit()
		if not _screen._sheet.visible:
			_problems.append("The last sheet should stay on the next barrel.")
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)
