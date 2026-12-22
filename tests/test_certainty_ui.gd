extends RefCounted
## Certainty Plus: the call's screen, the radio in the dome that opens it, the phone's line and
## the tag panel.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const ChetRules: GDScript = preload("res://tests/test_chet_case.gd")
const Rules: GDScript = preload("res://tests/test_certainty.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const HUD: PackedScene = preload("res://ui/field_phone_hud.tscn")

var _tree: SceneTree
var _holder: Button
var _screen: CertaintyUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


func _with_state(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_block: bool = RoverController.input_blocked
	var old_waits: bool = GameClock.morning_waits
	var places: Dictionary = GameState.player_places.duplicate(true)
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		Rules.Base.set_day(6)
		GameClock.morning_waits = false
		GameState.certainty_state = {}
		GameState.quest_state.clear()
		GameState.credits = 1000
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		await body.call()
		return "\n".join(_problems))
	_holder.free()
	GameState.certainty_state = {}
	GameState.player_places = places
	GameClock.morning_waits = old_waits
	RoverController.input_blocked = old_block
	return result


## Runs `body` with the radio ringing and the screen open.
func _run(body: Callable) -> String:
	return await _with_state(func() -> void:
		if CertaintyUI.open_for(_holder) or _tree.get_first_node_in_group(CertaintyUI.GROUP) != null:
			_problems.append("Nobody is calling yet.")
		Rules.reach(GameState, "called")
		CertaintyUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(CertaintyUI.GROUP) as CertaintyUI
		if not is_instance_valid(_screen):
			_problems.append("Couldn't open the call.")
			return
		await body.call()
		if is_instance_valid(_screen):
			_screen.free())


func _press(key: String, replies: bool = true) -> void:
	var button: Button = _screen.button_for(key)
	if button == null:
		_problems.append("Missing: " + key)
		return
	_screen._message.text = ""
	button.grab_focus()
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	if replies and _screen._message.text == "":
		_problems.append("No reply to " + key)


func _check(when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen._panel.get_global_rect()
	if panel.size.x > 1256 or panel.size.y > 696:
		_problems.append("The panel overflows 1280 by 720 at %s: %s." % [when, panel])
	for control: Control in _screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		if not panel.encloses(control.get_global_rect()) or control.get_theme_font_size(&"font_size") < 22:
			_problems.append("Doesn't fit at %s: %s." % [when, control.text])
		if control.text.contains("%s") or control.text.contains("[PLACEHOLDER]"):
			_problems.append("Unfilled text at %s: %s." % [when, control.text])
	var button: Button = _tree.root.gui_get_focus_owner() as Button
	if button == null or not _screen.is_ancestor_of(button):
		_problems.append("Focus is lost at %s." % when)


func _text() -> String:
	var out: String = ""
	for label: Label in _screen.find_children("*", "Label", true, false):
		out += label.text.replace("\u00a0", " ") + "\n"
	return out


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check("the ringing")
		await _press("hear")
		await _check("the offer")
		await _press("folder", false)
		await _check("the empty folder")
		await _press("folder", false)
		for id: String in GameState.unit_ids():
			Rules.let_go(GameState, id)
		await _press("subscribe")
		await _check("the first day")
		CertaintyCase._put_on(GameState, GameClock.get_day_index())
		GameState.certainty_changed.emit()
		await _check("the stickers on")
		var due: String = DriftingSensor.overdue_text(GameState.hygrometer.cal_due_day)
		if not _text().contains(CertaintyCase.line("sticker")) or not _text().contains(due):
			_problems.append("Both the sticker and the real due day should show.")
		for i: int in 8:
			var row: Dictionary = GameState.calibrate("hygrometer")
			row["sticker"] = CertaintyCase.SOURCE
			row["traceable"] = true
		GameState.job_log.append({ "job_id": "JOB-0001", "customer": "Dr. Tibby Overton", "day": 6, "traceable": true, "sticker": CertaintyCase.SOURCE,
			"as_found": -3.4, "mpe": 3.0, "places": 1, "unit": " percentage points", "as_found_result": CalUncertainty.FAIL })
		await _press("folder", false)
		await _check("the full folder")
		if not _text().contains("9 as-founds") or not _text().contains("4 as-founds before these"):
			_problems.append("The folder: " + _text())
		await _press("folder", false)
		await _press("cancel")
		await _check("the cancel")
		if GameState.certainty_stage != "heard" or _screen.button_for("subscribe") == null:
			_problems.append("It can be had again.")
		GameState.job_log.clear()
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


func test_keys_move_and_cancel_closes() -> String:
	return await _run(func() -> void:
		if _tree.root.gui_get_focus_owner() != _screen.button_for("hear"):
			_problems.append("The answer should have the focus.")
		await _press("hear")
		if _tree.root.gui_get_focus_owner() != _screen.button_for("close"):
			_problems.append("Nothing that costs money should have the focus by itself.")
		var seen: Dictionary = {}
		for i: int in 5:
			seen[_tree.root.gui_get_focus_owner()] = true
			_send(&"ui_down")
		for key: String in ["subscribe", "folder", "notebook", "close"]:
			if not seen.has(_screen.button_for(key)):
				_problems.append("Can't reach %s with the keys." % key)
		_send(&"ui_cancel")
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder or GameState.certainty_state.subscribed:
			_problems.append("Cancel should close it, buy nothing and give the focus back."))


func _send(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_screen._input(event)


func test_the_same_radio_and_his_notebook_behind_it() -> String:
	return await _with_state(func() -> void:
		GameState.chet_state = ChetCase.clean()
		ChetRules.open_call(GameState)
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		var radio: ChetRadio = dome.get_node("ChetRadio")
		var before: String = radio._title.text
		radio.clicked.emit()
		var old: Node = _tree.get_first_node_in_group(ChetRadioUI.GROUP)
		if old == null or _tree.get_first_node_in_group(CertaintyUI.GROUP) != null:
			_problems.append("Before the call it is Chet's own radio.")
		else:
			old.free()
		Rules.reach(GameState, "called")
		if radio._title.text == before or radio.click.verb != CertaintyCase.line("verb_answer"):
			_problems.append("The radio should show its new call sign: %s, %s." % [radio._title.text, radio.click.verb])
		radio.clicked.emit()
		_screen = _tree.get_first_node_in_group(CertaintyUI.GROUP) as CertaintyUI
		if _screen == null:
			_problems.append("The radio should open the call.")
		else:
			_screen.button_for("notebook").pressed.emit()
			await _tree.process_frame
			var book: Node = _tree.get_first_node_in_group(ChetRadioUI.GROUP)
			if book == null or is_instance_valid(_screen):
				_problems.append("His notebook should open in its place.")
			if book != null:
				book.free()
		if RoverController.input_blocked:
			_problems.append("The rover is still held.")
		dome.free()
		GameState.chet_state = ChetCase.clean())


func test_his_notebook_says_the_storm_is_over_once_the_company_has_called() -> String:
	return await _with_state(func() -> void:
		GameState.chet_state = ChetCase.clean()
		GameState.chet_state.done = 5
		GameState.certainty_state = {}
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		var texts: Array[String] = []
		for called: bool in [false, true]:
			if called:
				Rules.reach(GameState, "called")
			ChetRadioUI.open_for(dome)
			var book: Node = _tree.get_first_node_in_group(ChetRadioUI.GROUP)
			if book == null:
				_problems.append("His notebook should open (called: %s)." % called)
				continue
			var said: String = ""
			for label: Label in book.find_children("*", "Label", true, false):
				said += label.text + "\n"
			texts.append(said)
			book.free()
		if texts.size() == 2:
			if not texts[0].contains("storm is still going") or texts[1].contains("still going") or not texts[1].contains(ChetCase.line("ui_done_called")):
				_problems.append("The notebook says: %s" % [texts])
		dome.free()
		GameState.chet_state = ChetCase.clean())


func test_the_phone_and_the_tag_panel() -> String:
	return await _with_state(func() -> void:
		var hud: Node = HUD.instantiate()
		_tree.root.add_child(hud)
		await _tree.process_frame
		Rules.reach(GameState, "heard")
		if hud._certainty_label.visible:
			_problems.append("No subscription, no line.")
		GameState.certainty_step("subscribe")
		Rules.let_go(GameState, "hygrometer", 5)
		GameState._note_exposure(false, GameClock.get_day_index())
		var truth: String = hud._exposure_label.text
		CertaintyCase._put_on(GameState, GameClock.get_day_index())
		GameState.certainty_changed.emit()
		var said: String = hud._certainty_label.text.replace("\u00a0", " ")
		if not hud._certainty_label.visible or not said.contains("“ALL GREEN”") or not said.contains(CertaintyCase.counted("count", CertaintyCase.stickered(GameState).size())):
			_problems.append("The phone says '%s'." % said)
		if hud._exposure_label.text != truth or not hud._exposure_label.visible or not truth.contains("DRIFT"):
			_problems.append("The real line stays as it was: '%s', '%s'." % [truth, hud._exposure_label.text])
		var row: Dictionary = TagOutUI.rows(GameState, GameClock.get_day_index()).filter(func(one: Dictionary) -> bool: return one.id == "hygrometer")[0]
		if not row.stickered or not TagOutUI.row_text(row).contains("Sticker says"):
			_problems.append("The panel's row: %s" % row)
		GameState.certainty_step("cancel")
		if hud._certainty_label.visible:
			_problems.append("The line goes with the subscription.")
		hud.free())
