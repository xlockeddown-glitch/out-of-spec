class_name RefractometerUI
extends GemScreen
## The gem refractometer's screen: pick a stone, move the line onto the edge, press a gem's name.
## The second page puts the reference glass in, so a player can see how far off the reading is.
## The host checks and writes the name.

const GROUP: StringName = &"refractometer_screen"
const LARGE_ICON: int = 136
const SMALL_ICON: int = 54
const MOVE_LINE: String = "Move the line onto the edge between the bright half and the dark half."
const PRESS_NAME: String = "The line is on the edge. Press the name of a gem whose range has the line in it."
const GLASS_INTRO: String = "The reference glass is in the refractometer. A good reading for this glass is %s."
const GLASS_HELP: String = "Move the line onto the edge to see what the refractometer reads."
const GLASS_AWAY: String = "The reference glass is away for calibration until day %s. You can check the refractometer with it again when it comes back."

var _sample: Control
var _intro: Label
var _last_cal_day: int = -1
var _view := RefractometerEyepiece.new()
var _reading: Label
var _result: Label
var _down: Button
var _up: Button
var _gems: Dictionary[String, Button] = {}


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return GameState.is_in_service(Refractometer.ID), func() -> Node: return RefractometerUI.new())


func _ready() -> void:
	_build(GROUP, "Gem refractometer", [["stones", "Measure a stone"], ["glass", "Check the glass"]], 338, 400)


func _build_middle(body: Control) -> void:
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 8)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(middle)
	middle.add_child(_view)
	_view.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_view.moved.connect(_changed)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override(&"separation", 10)
	middle.add_child(steps)
	_down = _button(steps, "down", "Down", _step.bind(-1))
	_reading = _text(steps, "", ScopeTheme.CARD_OK, 29)
	_reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_up = _button(steps, "up", "Up", _step.bind(1))
	for key: Button in [_down, _up]:
		key.custom_minimum_size.x = 104


func _note(parent: Control, words: String) -> Label:
	var note := super(parent, words)
	note.add_theme_font_size_override(&"font_size", 25)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return note


## A reference block in the same gold-edged velvet tray as the bench.
func _reference(sample: Control) -> void:
	var center := sample.size * 0.5
	sample.draw_set_transform(center, -0.12)
	for edge: int in 3:
		var tint: Color = [ScopeTheme.CARD_WARN, ScopeTheme.GOLD, NotebookPaper.CLOTH_DARK][edge]
		sample.draw_style_box(ScopeTheme.box(tint, HONEY, 2, 22, 0), Rect2(-112, -57, 224, 130 - edge * 5).grow(-edge * 4))
	var front := PackedVector2Array([Vector2(-76, -20), Vector2(-43, -47), Vector2(77, -47), Vector2(45, -20)])
	var drop := Vector2(0, 63)
	sample.draw_polygon(front, PackedColorArray([MINT, Color.WHITE, NotebookPaper.RULE, Color.WHITE]))
	sample.draw_polygon(PackedVector2Array([front[0], front[3], front[3] + drop, front[0] + drop]),
			PackedColorArray([ScopeTheme.TEAL, MINT, NotebookPaper.RULE, Color.WHITE]))
	sample.draw_colored_polygon(PackedVector2Array([front[3], front[2], front[2] + drop, front[3] + drop]), ScopeTheme.SKILL_GROUPS["Lab"])
	sample.draw_line(front[0], front[3], Color.WHITE, 4, true)
	sample.draw_line(front[3], front[3] + drop, Color.WHITE, 3, true)
	sample.draw_line(Vector2(-51, 33), Vector2(-15, -9), Color.WHITE, 6, true)
	Art.star(sample, front[2], 19, Color.WHITE)
	Art.star(sample, front[2] + Vector2(19, -10), 8, NotebookUI.NOTE)


# --- The two pages ---------------------------------------------------------------

func _show_check() -> void:
	_sample = Control.new()
	_sample.custom_minimum_size.y = 174
	_sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sample.draw.connect(_reference.bind(_sample))
	_list.add_child(_sample)
	_intro = _note(_list, "")


func _dress_stone(button: Button, _row_now: Dictionary, selected: bool) -> void:
	button.set_pressed_no_signal(selected)
	button.add_theme_constant_override(&"h_separation", 10)
	button.add_theme_constant_override(&"icon_max_width", LARGE_ICON if selected else SMALL_ICON)


func _draw_chart() -> void:
	_clear(_chart)
	_gems.clear()
	_result = null
	_chart.alignment = BoxContainer.ALIGNMENT_BEGIN
	if _check:
		_result = _note(_chart, "")
		_chart.alignment = BoxContainer.ALIGNMENT_CENTER
		return
	if _row().is_empty():
		return
	_text(_chart, "Gems that look like this stone", ScopeTheme.CARD_OK, 24)
	for gem: String in Refractometer.lookalikes(_row().gem):
		var button := _button(_chart, "gem:" + gem, "", _name.bind(gem))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.draw.connect(Art.jewel.bind(button, gem))
		_gems[gem] = button
	for gem: String in _gems:
		if Refractometer.twin_text(gem) != "":
			var note := _text(_chart, Refractometer.twin_text(gem), INK, 20)
			note.add_theme_constant_override(&"line_spacing", -2)


func _glass_away() -> bool:
	return _check and GameState.at_oirm.has(Refractometer.GLASS_ID)


## Why there is no reading now, or "".
func _problem() -> String:
	var problem: String = Refractometer.use_problem(GameState, GameState.local_player_id)
	if problem == "" and _glass_away():
		return GLASS_AWAY % SP811.integer(int(GameState.at_oirm[Refractometer.GLASS_ID]))
	return problem


## Everything that follows the line. It never says whether a name is right.
func _update() -> void:
	_view.waiting = _busy
	var problem: String = _problem()
	var row: Dictionary = _row()
	var filled: bool = problem == "" and (_check or not row.is_empty())
	var edge: float = _edge(row) if filled else -1.0
	_view.show_edge(edge)
	_reading.text = "Line at %s" % Refractometer.said(_view.line) if problem == "" else TagOut.NO_READING
	_last_cal_day = GameState.get_sensor(Refractometer.ID).last_cal_day
	_calibrated.text = PlayerText.glue(Refractometer.calibrated_text(GameState))
	# One step of slack, so the screen doesn't ask for a closer line than anyone can set.
	var on_edge: bool = filled and Refractometer.well_aimed(_view.line, edge)
	var any: bool = false
	for gem: String in _gems:
		var fits: bool = filled and Refractometer.fits(gem, _view.line)
		any = any or fits
		_gems[gem].text = "%s\n%s%s" % [Gems.data().gems[gem].name, Refractometer.range_text(gem), "   The line is here" if fits else ""]
		if not _gems[gem].has_meta(&"fits") or _gems[gem].get_meta(&"fits") != fits:
			_gems[gem].set_meta(&"fits", fits)
			Art.paint(_gems[gem], MINT if fits else _card_color, 14, 68)
	var words: String = _said
	if problem != "":
		words = problem
	elif words == "" and filled and not _check:
		words = MOVE_LINE if not on_edge else PRESS_NAME if any else Refractometer.NO_MATCH
	var away: bool = _glass_away()
	# The note on the left says where the glass is.
	_message.text = "" if away else PlayerText.glue(words)
	if _check:
		_sample.visible = not away
		_intro.text = PlayerText.glue(problem if away else GLASS_INTRO % Refractometer.said(Refractometer.num("glass")))
	if _result != null:
		_result.visible = not away
		_result.text = PlayerText.glue(_glass_words() if on_edge else "" if problem != "" else GLASS_HELP)


func _edge(row: Dictionary) -> float:
	return Refractometer.edge(GameState, Refractometer.num("glass") if _check else Refractometer.index_of(row))


func _glass_words() -> String:
	var off: int = _view.line - Refractometer.num("glass")
	var words: String = "The line reads %s for this glass. " % Refractometer.said(_view.line)
	if off == 0:
		return words + "That is exactly right."
	words += "That is %s too %s. " % [Refractometer.said(absi(off)), "high" if off > 0 else "low"]
	var most: int = roundi(GameState.get_sensor(Refractometer.ID).mpe * 1000.0)
	if absi(off) <= most:
		return words + "The refractometer is allowed to be off by up to %s, so you can use it." % Refractometer.said(most)
	return words + "The refractometer is only allowed to be off by %s. Calibrate it at the calibration bench." % Refractometer.said(most)


func _name(gem: String) -> void:
	var row: Dictionary = _row()
	if _busy or _closing or row.is_empty():
		return
	var answer: Variant = await _ask(&"name_gem", [_index, Gems.stamp(row), gem, _view.line])
	if answer == null:
		return
	_tell(answer if answer != "" else "You named this stone %s. The buyer will check it when you sell it." % Gems.with_article(gem))
	if answer == "" and not GameSettings.reduced_effects() and _index >= 0:
		var selected: Button = _stones[_index]
		var card := selected.get_theme_stylebox(&"pressed") as StyleBoxFlat
		var glow := selected.create_tween().set_trans(Tween.TRANS_SINE)
		glow.tween_property(card, "bg_color", NotebookUI.HIGHLIGHTER, 0.22)
		glow.tween_property(card, "bg_color", MINT, 0.42)


# --- Keys and pad ----------------------------------------------------------------

func _step(by: int) -> void:
	if not _busy and not _closing:
		_view.set_line(_view.line + by)


func _process(delta: float) -> void:
	if _closing:
		return
	if not _here() or not GameState.is_in_service(Refractometer.ID):
		close()
		return
	# A guest's instrument drifts and is calibrated by news from the host.
	if not _busy:
		var row: Dictionary = _row()
		var now: float = _edge(row) if _problem() == "" and (_check or not row.is_empty()) else -1.0
		if not is_equal_approx(now, _view.edge) or GameState.get_sensor(Refractometer.ID).last_cal_day != _last_cal_day:
			_update()
	_run(delta)


func _knob() -> Control:
	return _view


func _upright() -> bool:
	return true


func _fallback() -> Control:
	return _view


func _accept(focused: Control) -> void:
	if focused == _view and not _gems.is_empty():
		_first_fit().grab_focus()


func _first_fit() -> Button:
	for gem: String in _gems:
		if Refractometer.fits(gem, _view.line):
			return _gems[gem]
	return _gems.values()[0]


func _stops() -> Array[Control]:
	var out: Array[Control] = []
	out.append_array(_stones)
	out.append_array([_view, _down, _up])
	out.append_array(_gems.values())
	out.append_array(_tabs)
	out.append(_close)
	return out
