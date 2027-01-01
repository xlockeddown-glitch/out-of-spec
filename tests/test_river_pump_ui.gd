extends RefCounted
## The river pump's panel (slice 389): it opens at the pump or the meter, sends
## each job by its literal name, and keeps the tank run on its own clock.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 389
const WD1: String = "reference_gauge"

var _tree: SceneTree
var _holder: Button
var _screen: RiverPumpUI
var _problems: Array[String] = []
var _helper := StateHelper.new()


class FakeHelper:
	extends Node
	var next_score: int = 73
	var wait_frames: int = 0
	var calls: int = 0
	var last_counts: bool = true

	func _play_farm_minigame(_game: Control, _game_id: String, _motion_seed: int, _play_round: Callable, _can_continue: Callable, counts: bool) -> int:
		calls += 1
		last_counts = counts
		for i: int in wait_frames:
			await get_tree().process_frame
		return next_score


## Plays the panel's own game scene, as the farm does.
class RealHelper:
	extends FakeHelper

	func _play_farm_minigame(game: Control, _game_id: String, motion_seed: int, play_round: Callable, _can_continue: Callable, _counts: bool) -> int:
		calls += 1
		play_round.call(motion_seed)
		return await Signal(game, &"finished")


var _fake: FakeHelper


func _run(body: Callable, from: Node = null) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_guest: bool = FarmCommands.guest
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	var old_mode: int = MinigameSettings.mode()
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	if from != null and not from.is_inside_tree():
		_tree.root.add_child(from)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
		GameClock.morning_waits = false
		GameState.world_seed = SEED
		GameState.river_secret = {"gauge": "after", "offset": 25.0, "meter": 1.12}
		GameState.river_state = {}
		RiverPump.wake(GameState)
		GameState.owned_standards.erase(WD1)
		_stand(RiverPump.PUMP_AT)
		await body.call(from if from != null else _holder)
		if is_instance_valid(_screen):
			_screen.free()
		_screen = null
		return "\n".join(_problems))
	_holder.free()
	if is_instance_valid(_fake):
		_fake.free()
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.guest = old_guest
	RoverController.input_blocked = old_block
	MinigameSettings.set_mode(old_mode)
	return result


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


func _open(from: Node) -> void:
	if is_instance_valid(_screen):
		_screen.free()
		_screen = null
	if not RiverPumpUI.open_for(from):
		_problems.append("Couldn't open: '%s'" % RiverPumpUI.reach_problem())
	_screen = _tree.get_first_node_in_group(RiverPumpUI.GROUP) as RiverPumpUI
	if _screen == null:
		_problems.append("Opened but no screen in the group.")


func _press(key: String) -> void:
	var button: Button = _screen.button_for(key) if is_instance_valid(_screen) else null
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + key)
		return
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame


func _shows(text: String) -> bool:
	if not is_instance_valid(_screen):
		return false
	for label: Label in _screen.find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion() and PlayerText.glue(text) in PlayerText.glue(label.text):
			return true
	return false


func test_it_opens_at_each_spot_and_not_out_of_reach() -> String:
	return await _run(func(_from: Node) -> void:
		_open(_holder)
		if not RoverController.input_blocked:
			_problems.append("The panel should block driving.")
		if not _shows(RiverPump.line("ui_title")) or _screen.find_child("DialBefore", true, false) is not PressureDial:
			_problems.append("At the pump it should show its title and dials.")
		_screen.free()
		_screen = null
		_stand(RiverPump.METER_AT)
		_open(_holder)
		if not _shows(RiverPump.line("ui_meter_title")) or _screen.find_child("Tank", true, false) == null:
			_problems.append("At the meter it should show its title and tank.")
		_stand(RiverPump.METER_AT + Vector2(RiverPump.REACH_M + 5.0, 0))
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) and not _screen.is_queued_for_deletion():
			_problems.append("Walking out of reach should close it.")
		_screen = null
		if RiverPumpUI.open_for(_holder):
			_problems.append("Too far away, the panel should not open."))


func test_pump_buttons_send_their_literal_commands() -> String:
	return await _run(func(_from: Node) -> void:
		GameState.owned_standards[WD1] = 0
		_open(_holder)
		await _press("power")
		if not bool(GameState.river_state.get("on", false)):
			_problems.append("Pump on should turn it on: %s" % [GameState.river_state])
		await _press("speed_up")
		if int(GameState.river_state.get("speed", 0)) != RiverPump.whole("START_SPEED") + 1:
			_problems.append("Speed + should add a notch: %s" % [GameState.river_state])
		await _press("speed_down")
		if int(GameState.river_state.get("speed", 0)) != RiverPump.whole("START_SPEED"):
			_problems.append("Speed - should take a notch off: %s" % [GameState.river_state])
		await _press("listen")
		if str(GameState.river_state.get("last", "")) != "listen_low":
			_problems.append("Listen should ask the host: %s" % [GameState.river_state])
		await _press("power")
		if bool(GameState.river_state.get("on", false)):
			_problems.append("Pump off should turn it off: %s" % [GameState.river_state]))


func test_no_wd1_chips_and_test_table() -> String:
	return await _run(func(_from: Node) -> void:
		_open(_holder)
		if _screen.button_for("test_before") != null or not _shows(RiverPump.line("no_wd1")):
			_problems.append("Without WD-1 the test buttons should go and the line should say where to get one.")
		if not _shows(RiverPump.line("ui_chip_untested")):
			_problems.append("An untested gauge should say so.")
		GameState.owned_standards[WD1] = 0
		GameState.river_changed.emit()
		await _tree.process_frame
		await _press("test_before")
		if not bool((GameState.river_state.tests.before as Dictionary).get("ok", false)) or not _shows(RiverPump.line("ui_chip_true")):
			_problems.append("The true gauge should read true after its test.")
		if not _shows(RiverPump.line("ui_table_diff")) or not _shows(SP811.number(62.5, 1)):
			_problems.append("After a test the three points should show.")
		await _press("test_after")
		if bool((GameState.river_state.tests.after as Dictionary).get("ok", true)) or not _shows(RiverPump.line("ui_chip_wrong")):
			_problems.append("The lying gauge should read wrong after its test.")
		if _screen.button_for("trim_after") == null:
			_problems.append("A failed gauge should offer a trim.")
		await _press("trim_after")
		if not (GameState.river_state.tests.after as Dictionary).is_empty():
			_problems.append("Trim should clear the old test."))


func test_minigame_score_skip_and_close() -> String:
	_fake = FakeHelper.new()
	return await _run(func(from: Node) -> void:
		GameState.owned_standards[WD1] = 0
		_open(from)
		await _press("test_before")
		if _fake.calls != 1 or _fake.last_counts or not bool((GameState.river_state.tests.before as Dictionary).get("ok", false)):
			_problems.append("The game's score should go with the test (calls %d)." % _fake.calls)
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		await _press("test_after")
		if _fake.calls != 1 or (GameState.river_state.tests.after as Dictionary).is_empty():
			_problems.append("With the game off, a skipped test should still run."), _fake)


func test_minigame_takes_no_keys_and_a_close_sends_nothing() -> String:
	_fake = FakeHelper.new()
	_fake.wait_frames = 12
	return await _run(func(from: Node) -> void:
		GameState.owned_standards[WD1] = 0
		_open(from)
		var button: Button = _screen.button_for("test_before")
		button.pressed.emit()
		await _tree.process_frame
		await _tree.process_frame
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		_screen._input(cancel)
		if _screen.is_queued_for_deletion():
			_problems.append("While the game is up the panel should take no keys.")
		_screen.close()
		for i: int in 16:
			await _tree.process_frame
		if not (GameState.river_state.tests.before as Dictionary).is_empty():
			_problems.append("Closing in the middle should send nothing.")
		_screen = null, _fake)


func test_stopwatch_spill_max_and_change_stop_the_run() -> String:
	return await _run(func(_from: Node) -> void:
		GameState.river_power(true)
		GameState.river_speed(18)
		_stand(RiverPump.METER_AT)
		_open(_holder)
		await _press("start")
		_screen._process(2.0)
		if _screen.fill_seconds_now() < 20.0:
			_problems.append("The stopwatch should run at ten times real time, got %s." % _screen.fill_seconds_now())
		_screen._process(20.0)
		var spill: Label = _screen.get("_spill_label") as Label
		if spill == null or not spill.visible:
			_problems.append("Past the tank's fill the spill line should show.")
		GameState.river_state.speed = 15
		GameState.river_changed.emit()
		await _tree.process_frame
		if bool(_screen.get("_filling")) or _screen.button_for("start") == null:
			_problems.append("A speed change in the middle should stop the run and send nothing.")
		if not (GameState.river_state.proof as Dictionary).is_empty():
			_problems.append("A stopped run should leave no proof.")
		await _press("start")
		_screen._process(61.0)
		if bool(_screen.get("_filling")) or not _shows("600"):
			_problems.append("The longest run should stop the run and say so."))


func test_worksheet_set_meter_and_proved() -> String:
	return await _run(func(_from: Node) -> void:
		GameState.river_power(true)
		GameState.river_speed(18)
		_stand(RiverPump.METER_AT)
		_open(_holder)
		if _screen.button_for("start") == null:
			_problems.append("With water moving the tank should offer a start.")
			return
		await _press("start")
		_screen._process(12.0)
		await _press("stop")
		var proof: Dictionary = GameState.river_state.proof as Dictionary
		if proof.is_empty() or bool(proof.get("ok", true)) or _screen.button_for("set_meter") == null:
			_problems.append("A first proof should fall outside and offer to set the meter: %s" % [proof])
			return
		if not _shows(RiverPump.line("ui_work_caught") % SP811.number(float(proof.gross_kg) - float(proof.tare_kg), 1)):
			_problems.append("The worksheet should show the water caught.")
		await _press("set_meter")
		if not _shows(RiverPump.line("ui_prove_again")):
			_problems.append("After setting the meter it should say to prove it again.")
		await _press("start")
		_screen._process(12.0)
		await _press("stop")
		if not _shows(RiverPump.line("ui_proved")) or _screen.button_for("set_meter") != null:
			_problems.append("A proof inside the limit should say Proved."))


func test_guest_view_busy_lock_focus_and_layout() -> String:
	return await _run(func(_from: Node) -> void:
		GameState.river_power(true)
		GameState.river_speed(15)
		_stand(RiverPump.METER_AT)
		FarmCommands.guest = true
		_open(_holder)
		if not _shows(RiverPump.line("ui_meter_digits") % SP811.number(float(GameState.river_state.meter_lpm), 1)):
			_problems.append("A guest should see the meter's digits from the shared view.")
		FarmCommands.guest = false
		if not _screen._begin():
			_problems.append("The busy lock should take.")
		elif not _screen.button_for("listen").disabled or _screen.button_for("close").disabled:
			_problems.append("While busy only Close should work.")
		if _screen != null and bool(_screen.get("_busy")):
			_screen._settle({"line": "done"})
		var before: Object = _tree.root.gui_get_focus_owner()
		var down := InputEventAction.new()
		down.action = &"ui_down"
		down.pressed = true
		_screen._input(down)
		if _tree.root.gui_get_focus_owner() == before:
			_problems.append("The pad should move the focus.")
		for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			var viewport := SubViewport.new()
			viewport.size = extent
			viewport.size_2d_override = Vector2i(1920, 1080)
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			# The fullest page: both gauges tested, both offering a trim.
			GameState.owned_standards[WD1] = 0
			var lying := {"ref": [62.5, 125.0, 187.5], "dial": [72.0, 135.0, 197.0], "ok": false}
			GameState.river_state.tests = {"before": lying.duplicate(true), "after": lying.duplicate(true)}
			var screen := RiverPumpUI.new()
			_stand(RiverPump.PUMP_AT)
			viewport.add_child(screen)
			for i: int in 4:
				await _tree.process_frame
			var area := Rect2(Vector2.ZERO, Vector2(1920, 1080))
			var panel: Control = screen.get("_panel") as Control
			for key: String in ["test_before", "trim_before", "test_after", "trim_after"]:
				if screen.button_for(key) == null:
					_problems.append("The full page should offer %s." % key)
			# The same words on two buttons: each must stand under its own dial.
			for gauge: String in ["Before", "After"]:
				var dial: Control = screen.find_child("Dial" + gauge, true, false) as Control
				var button: Button = screen.button_for("test_" + gauge.to_lower())
				if button != null and absf(button.get_global_rect().get_center().x - dial.get_global_rect().get_center().x) > 4.0:
					_problems.append("The %s gauge's test should stand under its dial." % gauge.to_lower())
			if not area.encloses(panel.get_global_rect()):
				_problems.append("At %s the panel stands outside the screen: %s." % [extent, panel.get_global_rect()])
			for control: Control in panel.find_children("*", "Control", true, false):
				if control.is_visible_in_tree() and control.size.x > 0.0 and not area.encloses(control.get_global_rect()):
					_problems.append("At %s a control stands outside the screen: %s %s." % [extent, control.name, control.get_global_rect()])
					break
			screen.free()
			GameState.river_state.proof = {"seconds": 120.0, "tare_kg": 20.0, "gross_kg": 80.0, "meter_l": 66.0, "spilled": false, "ok": false, "error_pct": 10.0}
			var meter_screen := RiverPumpUI.new()
			meter_screen.set("_spot", RiverPump.METER_AT)
			meter_screen.set("_at_meter", true)
			_stand(RiverPump.METER_AT)
			viewport.add_child(meter_screen)
			for i: int in 4:
				await _tree.process_frame
			var meter_panel: Control = meter_screen.get("_panel") as Control
			if not area.encloses(meter_panel.get_global_rect()):
				_problems.append("At %s the meter panel stands outside the screen." % extent)
			for control: Control in meter_panel.find_children("*", "Control", true, false):
				if control.is_visible_in_tree() and control.size.x > 0.0 and not area.encloses(control.get_global_rect()):
					_problems.append("At %s a meter control stands outside the screen: %s %s." % [extent, control.name, control.get_global_rect()])
					break
			meter_screen.free()
			viewport.free())


func test_speed_presses_coalesce_and_ready_line_shows() -> String:
	return await _run(func(_from: Node) -> void:
		_open(_holder)
		_screen._speed(1)
		_screen._speed(1)
		for i: int in 6:
			await _tree.process_frame
		if int(GameState.river_state.get("speed", 0)) != RiverPump.whole("START_SPEED") + 2:
			_problems.append("Repeated speed presses should land as one follow-up notch each: %s" % [GameState.river_state])
		GameState.river_state.tests = {"before": {"ref": [62.5, 125.0, 187.5], "dial": [63.0, 125.0, 188.0], "ok": true},
			"after": {"ref": [62.5, 125.0, 187.5], "dial": [62.0, 125.0, 187.0], "ok": true}}
		GameState.river_state.proof = {"seconds": 120.0, "tare_kg": 20.0, "gross_kg": 80.0, "meter_l": 60.0, "spilled": false, "ok": true, "error_pct": 0.0}
		GameState.river_state.on = true
		GameState.river_state.flowing = "steady"
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _shows(RiverPump.line("ui_ready")):
			_problems.append("A ready pump should say it can be trusted."))


func test_closing_a_fill_sends_nothing() -> String:
	return await _run(func(_from: Node) -> void:
		GameState.river_power(true)
		GameState.river_speed(18)
		_stand(RiverPump.METER_AT)
		_open(_holder)
		await _press("start")
		_screen._process(1.0)
		_screen.close()
		for i: int in 4:
			await _tree.process_frame
		if not (GameState.river_state.proof as Dictionary).is_empty():
			_problems.append("Closing in the middle of a fill should send nothing.")
		_screen = null)


func test_every_ui_line_is_used_and_named() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/ui/river_pump_ui.gd")
	for literal: String in ["river_power", "river_speed", "river_listen", "river_test", "river_trim", "river_prove", "river_set_meter"]:
		if not source.contains("FarmCommands.request(&\"%s\"" % literal):
			return "The panel should ask for %s by its literal name." % literal
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/river_pump.json"))
	if not parsed is Dictionary:
		return "The river data should parse."
	for key: String in (parsed as Dictionary).keys():
		if key.begins_with("ui_") and not source.contains("\"%s\"" % key):
			return "The ui line %s is not used by the panel." % key
	var used := RegEx.create_from_string("line\\(\"([a-z0-9_]+)\"\\)")
	for found: RegExMatch in used.search_all(source):
		if RiverPump.line(found.get_string(1)) == "":
			return "The panel asks for a line that is not in the data: %s." % found.get_string(1)
	return ""


## A guest's answer comes before the farm it changed, so quick presses must build on the answer.
func test_a_guest_can_press_faster_than_the_farm_arrives() -> String:
	return await _run(func(_from: Node) -> void:
		var host: Array[Dictionary] = [GameState.river_state.duplicate(true)]
		var old_remote: Callable = FarmCommands.remote
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			await _tree.process_frame
			var seen: Dictionary = GameState.river_state
			GameState.set_block_signals(true)
			FarmCommands.guest = false
			GameState.river_state = host[0]
			var answer: Variant = GameState.callv(action, arguments)
			host[0] = GameState.river_state.duplicate(true)
			GameState.river_state = seen
			FarmCommands.guest = true
			GameState.set_block_signals(false)
			return answer
		FarmCommands.guest = true
		var first: int = RiverPump.whole("START_SPEED")
		_open(_holder)
		_screen._speed(1)
		_screen._speed(1)
		for i: int in 8:
			await _tree.process_frame
		if host[0].speed != first + 2 or GameState.river_state.speed != first or not _shows(RiverPump.line("ui_speed_of") % [SP811.number(float(first + 2), 0), SP811.number(RiverPump.num("SPEED_MAX"), 0)]):
			_problems.append("Two quick presses should be two notches on the host and on the panel: host %s, panel %s." % [host[0].speed, _screen.shown.state.speed])
		for on: bool in [true, false, true]:
			_screen._power()
			for i: int in 4:
				await _tree.process_frame
			if host[0].on != on:
				_problems.append("Each press of the power button should turn it over, got %s for %s." % [host[0].on, on])
		if GameState.river_state.on or not _screen.shown.state.on:
			_problems.append("The panel should show the host's answer while the farm is on its way.")
		# The farm arrives, with a notch someone else turned.
		GameState.river_state = host[0].merged({"speed": 9}, true)
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _screen._ahead.is_empty() or _screen.shown.state != GameState.river_state:
			_problems.append("Once the farm arrives the panel should show the farm.")
		FarmCommands.remote = old_remote)


func test_a_short_run_shows_above_the_last_good_one() -> String:
	return await _run(func(_from: Node) -> void:
		_stand(RiverPump.METER_AT)
		GameState.river_state.proof = {"seconds": 120.0, "tare_kg": 20.0, "gross_kg": 80.0, "meter_l": 60.0, "spilled": false, "ok": true, "error_pct": 0.0}
		GameState.river_state.last = "prove_ok"
		_open(_holder)
		if _shows(RiverPump.line("ui_verdict_short")) or not _shows(RiverPump.line("ui_verdict_within") % SP811.number(RiverPump.num("PROVE_TOL_PCT"), 1)):
			_problems.append("A good run should show its verdict alone.")
		GameState.river_state.last = "prove_short"
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _shows(RiverPump.line("ui_verdict_short")) or not _shows(RiverPump.line("ui_verdict_within") % SP811.number(RiverPump.num("PROVE_TOL_PCT"), 1)):
			_problems.append("After a short run both it and the last good run should show."))


## Keys go to the real game while it is up: a stroke for accept, a skip for cancel, and the
## panel stays open.
func test_the_real_game_takes_the_keys_on_the_panel() -> String:
	_fake = RealHelper.new()
	return await _run(func(from: Node) -> void:
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		# The bench games stand still while the farm is paused; _run puts it back.
		GameClock.paused = false
		GameState.owned_standards[WD1] = 0
		_open(from)
		_screen.button_for("test_before").pressed.emit()
		await _tree.process_frame
		await _tree.process_frame
		var game: PumpToPoints = _screen._game
		if game == null or not game.is_playing():
			_problems.append("The gauge test should start the real game.")
			return
		_push(&"ui_accept")
		if game._pressure <= 0.0:
			_problems.append("Accept should be a stroke of the hand pump.")
		_push(&"ui_cancel")
		for i: int in 4:
			await _tree.process_frame
		if not is_instance_valid(_screen) or _screen.is_queued_for_deletion() or _screen._playing:
			_problems.append("Cancel should end the game and leave the panel open.")
		elif not bool((GameState.river_state.tests.before as Dictionary).get("ok", false)):
			_problems.append("A skipped game should still take the test: %s" % [GameState.river_state.tests])
		_push(&"ui_cancel")
		await _tree.process_frame
		if is_instance_valid(_screen) and not _screen.is_queued_for_deletion():
			_problems.append("With the game done, cancel should close the panel."), _fake)


func _push(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		_tree.root.push_input(event)


## The meter page doesn't scroll, so its fullest pages must fit, with the longest reply at the bottom.
func test_the_fullest_meter_pages_fit_without_scrolling() -> String:
	return await _run(func(_from: Node) -> void:
		var proof := {"seconds": 120.0, "tare_kg": 20.0, "gross_kg": 180.5, "meter_l": 166.5, "spilled": true, "ok": false, "error_pct": 10.5}
		for size: float in GameSettings.TEXT_SIZES:  # Larger text leaves fewer units.
			for last: String in ["prove_short", "meter_set", ""]:
				for turning: String in ["on", "off"]:
					GameState.river_state.last = last
					GameState.river_state.proof = {} if last == "meter_set" else proof.duplicate()
					GameState.river_state.flowing = "none" if turning == "off" else GameState.river_state.get("flowing", "none")
					var viewport := SubViewport.new()
					viewport.size = Vector2i(roundi(1920 / size), roundi(1080 / size))
					viewport.disable_3d = true
					_tree.root.add_child(viewport)
					var screen := RiverPumpUI.new()
					screen.set("_spot", RiverPump.METER_AT)
					screen.set("_at_meter", true)
					_stand(RiverPump.METER_AT)
					viewport.add_child(screen)
					(screen.get("_message") as Label).text = PlayerText.glue(RiverPump.line("no_wd1"))
					for i: int in 4:
						await _tree.process_frame
					var panel: Control = screen.get("_panel") as Control
					var needs: Vector2 = panel.get_combined_minimum_size()
					if not Rect2(12, 12, viewport.size.x - 24, viewport.size.y - 24).encloses(panel.get_global_rect()):
						_problems.append("Text %s, after '%s', water %s: the meter page needs %s, more than the screen holds." % [size, last, turning, needs])
					screen.free()
					viewport.free())
