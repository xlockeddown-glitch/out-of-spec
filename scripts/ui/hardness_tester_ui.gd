class_name HardnessTesterUI
extends SmithScreen
## Only the local player's tool ID goes to the host. The needle follows the returned farm.

enum Stage { CHOOSE, RAISE, PULL, READ, DONE }
const GROUP := &"hardness_tester_screen"
const ID := Smithing.TESTER_ID
const BLOCK := Smithing.BLOCK_ID

var _stage := Stage.CHOOSE
var _motion: Dictionary = _book.tester
var _view := HardnessTesterView.new()
var _wheel: Button
var _status: Label
var _dial := Control.new()
var _card: Label
var _lift := 0.0
var _elapsed := 0.0
var _target := 0.0
var _running := false
var _answer := ""
var _tag := ""


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return GameState.is_in_service(ID), func() -> Node: return HardnessTesterUI.new())


func _ready() -> void:
	super()
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build(GROUP, "Hardness tester", [["test", "Test a tool"], ["check", "Check the tester"]], 314, 380)


func _build_middle(body: Control) -> void:
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 10)
	body.add_child(middle)
	middle.add_child(_view)
	_wheel = _hold_button(middle, "wheel", "Hold to turn the handwheel", _changed)
	Art.paint(_wheel, PEACH)
	_press_action(middle, _advance)
	# Keep the model and both dials still when the buttons give way to a reading.
	_status = _text(middle, "", NotebookPaper.CLOTH_DARK, 24)
	_status.custom_minimum_size.y = KEY_H
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dial.custom_minimum_size.y = 216
	_dial.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dial.draw.connect(_draw_dial)
	_chart.add_child(_dial)
	_card = _note(_chart, "")
	_card.custom_minimum_size.y = 102


func _reset() -> void:
	super()
	_let_go()
	_running = false
	_lift = 0.0
	_elapsed = 0.0
	_target = 0.0
	_answer = ""
	_stage = Stage.CHOOSE if _tool == 0 else Stage.RAISE


func _row() -> Dictionary:
	for row: Dictionary in Smithing.rows(GameState, GameState.local_player_id):
		if row.id == _tool:
			return row
	return {}


func _refresh() -> void:
	if not _busy and _tool != 0 and _row().is_empty():
		_tool = 0
		_reset()
	super()


func _list_stones() -> void:
	var tools := Smithing.rows(GameState, GameState.local_player_id)
	_text(_list, "Your tools", NotebookPaper.CLOTH_DARK, 26)
	for row: Dictionary in tools:
		var words := _tool_words(row)
		if row.has("tested_tenths"):
			words += "\nIt read %s HRC on day %s." % [SP811.number(row.tested_tenths / 10.0, 1), SP811.integer(row.tested_day)]
		_choice(row.kind, row.id, words)
	if tools.is_empty():
		_note(_list, "Make a tool at the forge first.")


func _pick_tool(kind: String, id: int) -> void:
	if _busy or _closing:
		return
	if _tool != id:
		_tool = id
		_kind = kind
		_reset()
	_refresh()
	_fallback().grab_focus()


func _show_check() -> void:
	_note(_list, "Compare the tester's reading with the hardness on the block's certificate.")


func _check_text() -> String:
	_check_reading = 0.0
	if GameState.at_oirm.has(BLOCK):
		return "The block is away for calibration until day %s." % SP811.integer(GameState.at_oirm[BLOCK])
	var blocked := TagOut.refusal(GameState, BLOCK)
	if blocked != "" or _tag != "":
		return blocked if blocked != "" else _tag
	var certified := GameState.get_sensor(BLOCK).certified_at
	_check_reading = _comparison(BLOCK, ID)
	return "The block is certified at %s HRC. The tester reads %s HRC." % [SP811.number(certified, 1), SP811.number(_check_reading, 1)]


func _guide() -> String:
	if _check:
		return _check_words
	if _tag != "":
		return _tag
	if _stage == Stage.CHOOSE:
		return "Choose a tool to put on the table." if not _stones.is_empty() else "You can test your tools here."
	if _stage == Stage.RAISE:
		if _running:
			return "The table is rising toward the tip."
		if _auto:
			return "The tester will raise the table and pull the lever for you."
		return "Turn the handwheel until the tool touches the tip."
	if _stage == Stage.PULL:
		return "The tool touches the tip. Pull the lever to test it."
	if _stage == Stage.READ:
		return "Watch the needle until it stops."
	return "You can test this tool again or choose another one."


func _update() -> void:
	_tag = TagOut.refusal(GameState, ID)
	_cal_day = GameState.get_sensor(ID).last_cal_day
	_check_words = _check_text() if _check else ""
	var working := not _check and _tool != 0
	_wheel.visible = working and _tag == "" and _stage == Stage.RAISE and not _auto
	_action.visible = working and _tag == "" and not _wheel.visible and not _running and _stage != Stage.READ
	_status.visible = working and (_running or _stage == Stage.READ)
	_status.text = "The %s is on the table." % _book.kinds[_kind].name
	_action.text = "Test this tool" if _auto else "Pull the lever"
	if _stage == Stage.DONE:
		_action.text = "Test again"
	elif _stage == Stage.PULL and _said != "":
		_action.text = "Try again"
	_view.load_tool(_kind if working else "")
	_card.text = PlayerText.glue(_guide())
	var advice := "Each tool has its own range of hardness."
	if _check:
		advice = "You can calibrate the tester at the calibration bench."
	elif working and _tag == "":
		var spec: Dictionary = _book.kinds[_kind]
		advice = "The green band shows the best range for a %s, from %s to %s HRC." % [
			spec.name, SP811.number(spec.band_hrc[0], 1), SP811.number(spec.band_hrc[1], 1)]
	_message.text = PlayerText.glue(_said if _said != "" else advice)
	_calibrated.text = "Testing won't damage your tool. Closing early costs nothing."
	if _check:
		_calibrated.text = Refractometer.calibrated_text(GameState, ID, "hardness tester", "The tester was last calibrated")
		if _tag != "" and _check_words != _tag:
			_message.text = _tag
	_pose()
	if get_viewport().gui_get_focus_owner() == null:
		_fallback().grab_focus()


func _process(delta: float) -> void:
	if _closing or _busy:
		return
	if not _here() or not GameState.is_in_service(ID):
		close()
		return
	if _tag != TagOut.refusal(GameState, ID):
		_let_go()
		_running = false
		_changed()
	if _check:
		if _check_text() != _check_words or _cal_day != GameState.get_sensor(ID).last_cal_day:
			_update()
		return
	if _stage == Stage.READ:
		_swing(delta)
	elif _stage == Stage.RAISE and (_holding == _wheel or _running):
		_lift = minf(1.0, _lift + delta * MinigameSettings.speed_factor(_mode) / float(_motion.raise_s))
		if _lift == 1.0:
			_let_go()
			_stage = Stage.PULL
			_running = false
			_changed()
			_fallback().grab_focus()
			if _auto:
				_advance()
		else:
			_pose()


func _advance() -> void:
	if _busy or _closing or not _action.visible:
		return
	if _stage == Stage.DONE:
		_reset()
		_update()
		_fallback().grab_focus()
		return
	if _stage == Stage.RAISE:
		_running = true
		_changed()
		return
	_said = ""
	var answer: Variant = await _ask(&"test_tool", [_tool])
	if answer == null:
		return
	var row := _row()
	if not Smithing.worked(answer) or not row.has("tested_tenths"):
		_tell(answer)
		return
	_target = row.tested_tenths / 10.0
	_answer = answer
	_stage = Stage.READ
	_update()
	_swing(0.0)


func _swing(delta: float) -> void:
	_elapsed += delta
	if GameSettings.reduced_effects() or _elapsed >= float(_motion.pull_s) + float(_motion.settle_s):
		_stage = Stage.DONE
		_tell(_answer)
	else:
		_pose()


func _angle(hrc: float) -> float:
	var span: float = _motion.dial_half_radians
	return lerpf(span, -span, inverse_lerp(_book.reading_min_tenths, _book.reading_max_tenths, hrc * 10.0))


func _pose() -> void:
	var lift := _lift
	var pull := 0.0
	var reading := _check_reading if _check else 0.0
	if GameSettings.reduced_effects() and lift < 1.0:
		lift = 0.0
	if _stage == Stage.DONE:
		pull = 1.0
		reading = _target
	elif _stage == Stage.READ:
		pull = minf(1.0, _elapsed / float(_motion.pull_s))
		var time := maxf(0.0, _elapsed - float(_motion.pull_s))
		reading = Tween.interpolate_value(0.0, _target, time, _motion.settle_s, Tween.TRANS_BACK, Tween.EASE_OUT)
	_view.pose(lift, pull, _angle(reading))
	if _wheel.visible:
		_wheel.text = "Hold to turn the handwheel  ·  %d %%" % floori(_lift * 100)
	_dial.queue_redraw()


func _draw_dial() -> void:
	var center := _dial.size / 2
	var radius := minf(center.x, center.y) - 6
	var font := _card.get_theme_font(&"font")
	_dial.draw_circle(center, radius + 4, INK, true, -1, true)
	_dial.draw_circle(center, radius, HONEY, true, -1, true)
	_dial.draw_circle(center, radius - 8, _card_color, true, -1, true)
	var font_size: int = PhoneZoom.drawn(_dial, 20)
	var grown: float = font_size / 20.0
	for i: int in 21:
		var hrc := lerpf(_book.reading_min_tenths, _book.reading_max_tenths, i / 20.0) / 10.0
		var ray := Vector2.UP.rotated(-_angle(hrc))
		_dial.draw_line(center + ray * (radius - 37), center + ray * (radius - (50 if i % 4 == 0 else 44)), INK, 3, true)
		if i % 4 == 0:
			var at := center + ray * (radius - 23) + Vector2(-22, 7) * grown
			_dial.draw_string(font, at, SP811.integer(roundi(hrc)), HORIZONTAL_ALIGNMENT_CENTER, 44.0 * grown, font_size, INK)
	if not _check and _tool != 0:
		var band: Array = _book.kinds[_kind].band_hrc
		var start := -PI / 2 - _angle(band[0])
		var end := -PI / 2 - _angle(band[1])
		_dial.draw_arc(center, radius - 44, start, end, 16, ScopeTheme.TEAL, 17, true)
	var tip := Vector2.UP.rotated(-_view.needle.rotation.z)
	_dial.draw_line(center - tip * 14, center + tip * (radius - 43), ScopeTheme.CARD_ALERT, 5, true)
	_dial.draw_circle(center, 10, INK, true, -1, true)
	_dial.draw_circle(center, 5, ScopeTheme.GOLD, true, -1, true)
	var words := "HRC"
	if _stage == Stage.DONE or (_check and _check_reading != 0.0):
		words = "%s HRC" % SP811.number(_check_reading if _check else _target, 1)
	_dial.draw_string(font, center + Vector2(-70, radius * 0.62), words, HORIZONTAL_ALIGNMENT_CENTER, 140, PhoneZoom.drawn(_dial, 23), INK)


func _fallback() -> Control:
	if _check:
		return _tabs[1]
	if _wheel.visible:
		return _wheel
	if _action.visible:
		return _action
	for button: Button in _stones:
		if button.button_pressed:
			return button
	return _tabs[0]


func _stops() -> Array[Control]:
	var out: Array[Control] = []
	out.append_array(_stones)
	out.append_array([_wheel, _action])
	out.append_array(_tabs)
	out.append(_close)
	return out.filter(func(stop: Control) -> bool: return stop.is_visible_in_tree())
