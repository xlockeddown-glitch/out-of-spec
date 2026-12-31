class_name RefractometerUI
extends CanvasLayer
## The gem refractometer's screen: pick a stone, move the line onto the edge, press a gem's name.
## The second page puts the reference glass in, so a player can see how far off the reading is.
## The host checks and writes the name.

const GROUP: StringName = &"refractometer_screen"
const SHEET := Vector2(1240, 620)
const BODY: int = 22
const KEY_H: float = 79.0
const INK := NotebookSticker.INK
const MINT := NotebookSticker.COLOURS[5]
const PEACH := NotebookSticker.COLOURS[0]
const HONEY := NotebookSticker.COLOURS[3]
const LARGE_ICON: int = 136
const SMALL_ICON: int = 54
const CUTS: Dictionary[String, Color] = {
	"ruby": ScopeTheme.CARD_ALERT, "star_sapphire": ScopeTheme.SKILL_GROUPS["Lab"],
	"emerald": ScopeTheme.CARD_OK, "opal": ScopeTheme.GLASS_LINE,
	"alexandrite": ScopeTheme.CARD_OK, "watermelon_tourmaline": NotebookUI.STAMP_INK,
	"cats_eye": ScopeTheme.AMBER, "peridot": ScopeTheme.SKILL_GROUPS["Farm"],
	"dustrose": ScopeTheme.MARS_LIT, "frostlight": NotebookPaper.RULE,
	"duskglass": ScopeTheme.SKILL_GROUPS["Social"], "tidestone": ScopeTheme.TEAL,
	"emberheart": ScopeTheme.TERRA, "ringlight": NotebookUI.STAMP_INK,
}
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3
## A held key or stick steps once, waits, then runs, and runs faster after a while.
const HOLD_WAIT: float = 0.35
const HOLD_FAST: float = 1.2
const SLOW_STEPS: float = 25.0
const FAST_STEPS: float = 120.0
const MOVE_LINE: String = "Move the line onto the edge between the bright half and the dark half."
const PRESS_NAME: String = "The line is on the edge. Press the name of a gem whose range has the line in it."
const EMPTY: String = "Your gem pouch is empty. Find a rough stone and bring it here."
const GLASS_INTRO: String = "The reference glass is in the refractometer. A good reading for this glass is %s."
const GLASS_HELP: String = "Move the line onto the edge to see what the refractometer reads."
const GLASS_AWAY: String = "The reference glass is away for calibration until day %s. You can check the refractometer with it again when it comes back."

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _glass: bool = false
var _sample: Control
var _intro: Label
var _index: int = -1
var _seen: String = ""
var _said: String = ""
var _last_cal_day: int = -1
var _card_color: Color = NotebookPaper.PAPER.lightened(0.68)
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _chart := VBoxContainer.new()
var _view := RefractometerEyepiece.new()
var _reading: Label
var _message: Label
var _calibrated: Label
var _result: Label
var _tabs: Array[Button] = []
var _close: Button
var _down: Button
var _up: Button
var _stones: Array[Button] = []
var _gems: Dictionary[String, Button] = {}
var _pushed: Dictionary[int, int] = {}
var _held: int = 0
var _held_for: float = 0.0
var _owed: float = 0.0


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not GameState.is_in_service(Refractometer.ID) or not _here():
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(RefractometerUI.new())
	return true


static func _here() -> bool:
	return GameState.place_of(GameState.local_player_id) == ZonePresence.DOME


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(ScopeTheme.GLASS_DEEP, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_force_pass_scroll_events = false
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var paper := ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 6, 22, 15)
	paper.border_width_bottom = 10
	_panel.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	_panel.add_theme_stylebox_override(&"panel", paper)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 14)
	column.add_child(header)
	var badge := Control.new()
	badge.custom_minimum_size.x = 72
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.draw.connect(_badge.bind(badge))
	header.add_child(badge)
	var title := _text(header, "Gem refractometer", NotebookPaper.CLOTH_DARK, 42)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.draw.connect(_flourish.bind(title))
	for glass: bool in [false, true]:
		var tab := _button(header, "glass" if glass else "stones", "Check the glass" if glass else "Measure a stone", _turn.bind(glass))
		tab.toggle_mode = true
		_tabs.append(tab)
	_close = _button(header, "close", "Close", close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 14)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 338
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override(&"scroll", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookPaper.PAPER, 0, 6, 5))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		bar.add_theme_stylebox_override(state, ScopeTheme.box(NotebookPaper.CLOTH, NotebookPaper.PAPER, 1, 6, 5))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_list)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 8)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(middle)
	middle.add_child(_view)
	_view.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_view.moved.connect(_line_moved)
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
	_chart.custom_minimum_size.x = 400
	_chart.add_theme_constant_override(&"separation", 5)
	body.add_child(_chart)
	_message = _text(column, "", ScopeTheme.CARD_OK, 25)
	_calibrated = _text(column, "", INK, 20)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_calibrated.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_viewport().size_changed.connect(_fit)
	# Refit after wrapped text gets its final width.
	_panel.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	GameState.gem_pouch_changed.connect(_refresh)
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)
	_fit()
	_turn(false)
	(_stones[0] if not _stones.is_empty() else _tabs[1]).grab_focus()


## The canvas is much larger than a phone's window, so the sheet grows to fill it.
func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var room: Vector2 = (extent - Vector2(24, 24)) / SHEET
	_panel.size = SHEET
	_panel.scale = Vector2.ONE * minf(room.x, room.y)
	_panel.position = (extent - SHEET * _panel.scale) / 2.0


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _text(parent: Control, words: String, color: Color = INK, pixels: int = BODY) -> Label:
	var label := NotebookUI._words(PlayerText.glue(words), color, pixels)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _note(parent: Control, words: String) -> Label:
	var note := _text(parent, words, INK, 25)
	note.add_theme_stylebox_override(&"normal", ScopeTheme.box(_card_color, NotebookPaper.PAPER_EDGE, 2, 18, 18))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return note


func _badge(badge: Control) -> void:
	var c: Vector2 = badge.size / 2.0
	badge.draw_circle(c, 35, NotebookPaper.PAPER_EDGE, true, -1, true)
	badge.draw_circle(c, 33, Color.WHITE, true, -1, true)
	badge.draw_circle(c, 29, ScopeTheme.CARD_OK, true, -1, true)
	badge.draw_circle(c, 26, ScopeTheme.GOLD, false, 2, true)
	_star(badge, c, 21, NotebookUI.NOTE)
	_star(badge, c + Vector2(12, -11), 6, Color.WHITE)


func _flourish(title: Label) -> void:
	var width: float = NotebookUI.hand_font().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size(&"font_size")).x
	var start := Vector2(width + 26, title.size.y / 2.0)
	var end := Vector2(title.size.x - 16, start.y)
	if end.x - start.x < 100:
		return
	var middle := (start + end) / 2.0
	for side: float in [-1.0, 1.0]:
		title.draw_line(middle + Vector2(side * 34, 0), start if side < 0 else end, NotebookPaper.PAPER_EDGE, 2, true)
		_star(title, middle + Vector2(side * 22, 0), 6, NotebookPaper.CLOTH)
	_star(title, middle, 13, ScopeTheme.GOLD)


func _star(on: Control, center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 8:
		points.append(center + Vector2.from_angle(i * TAU / 8.0) * radius * (1.0 if i % 2 == 0 else 0.32))
	on.draw_colored_polygon(points, color)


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
	_star(sample, front[2], 19, Color.WHITE)
	_star(sample, front[2] + Vector2(19, -10), 8, NotebookUI.NOTE)


func _button(parent: Control, key: String, words: String, action: Callable) -> Button:
	var button := NotebookUI._paper_button(PlayerText.glue(words), NotebookPaper.PAPER, false)
	var focus := ScopeTheme.box(Color.TRANSPARENT, NotebookPaper.CLOTH_DARK, 4, 14, 0)
	focus.draw_center = false
	var face: Color = PEACH if key == "close" else HONEY
	if key.begins_with("stone:") or key.begins_with("gem:"):
		face = _card_color
		button.add_theme_font_size_override(&"font_size", BODY)
	if not key.begins_with("gem:"):
		_paint(button, face)
	button.add_theme_stylebox_override(&"focus", focus)
	button.custom_minimum_size.y = KEY_H
	button.set_meta(&"station_key", key)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# --- The two pages ---------------------------------------------------------------

func _turn(glass: bool) -> void:
	if _busy or _closing:
		return
	_glass = glass
	_said = ""
	for i: int in _tabs.size():
		_tabs[i].set_pressed_no_signal((i == 1) == glass)
	_refresh()


## Builds the stones and the chart again, and keeps the focus where it was.
func _refresh() -> void:
	if _busy or _closing:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var key: String = str(focused.get_meta(&"station_key", "")) if focused != null and _panel.is_ancestor_of(focused) else ""
	_clear(_list)
	_stones.clear()
	if _glass:
		_sample = Control.new()
		_sample.custom_minimum_size.y = 174
		_sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sample.draw.connect(_reference.bind(_sample))
		_list.add_child(_sample)
		_intro = _note(_list, "")
	else:
		_list_stones()
	_draw_chart()
	_update()
	if key != "" and (not is_instance_valid(focused) or not focused.is_inside_tree()):
		for button: Button in _stones + _gems.values():
			if button.get_meta(&"station_key") == key:
				button.grab_focus()
				return
		_view.grab_focus()


func _list_stones() -> void:
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	# A sale or a find can move the picked stone along the pouch.
	if _index < 0 or _index >= rows.size() or Gems.base_stamp(rows[_index]) != _seen:
		_index = mini(0, rows.size() - 1)
		for i: int in rows.size():
			if Gems.base_stamp(rows[i]) == _seen:
				_index = i
				break
		_seen = Gems.base_stamp(rows[_index]) if _index >= 0 else ""
	for i: int in rows.size():
		var button := _button(_list, "stone:%d" % i, "%s\n%s" % [Gems.label(rows[i]), Gems.carats(rows[i])], _pick.bind(i))
		button.icon = Gems.picture_of(rows[i])
		button.add_theme_constant_override(&"h_separation", 10)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		_show_stone(button, i == _index)
		_stones.append(button)
	if rows.is_empty():
		_note(_list, EMPTY)


func _show_stone(button: Button, selected: bool) -> void:
	button.set_pressed_no_signal(selected)
	button.add_theme_constant_override(&"icon_max_width", LARGE_ICON if selected else SMALL_ICON)


func _pick(index: int) -> void:
	if _busy or _closing:
		return
	_index = index
	_seen = Gems.base_stamp(_row())
	_said = ""
	for i: int in _stones.size():
		_show_stone(_stones[i], i == index)
	_draw_chart()
	_update()


func _row() -> Dictionary:
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	return rows[_index] if _index >= 0 and _index < rows.size() else {}


func _draw_chart() -> void:
	_clear(_chart)
	_gems.clear()
	_result = null
	_chart.alignment = BoxContainer.ALIGNMENT_BEGIN
	if _glass:
		_result = _note(_chart, "")
		_chart.alignment = BoxContainer.ALIGNMENT_CENTER
		return
	if _row().is_empty():
		return
	_text(_chart, "Gems that look like this stone", ScopeTheme.CARD_OK, 24)
	for gem: String in Refractometer.lookalikes(_row().gem):
		var button := _button(_chart, "gem:" + gem, "", _name.bind(gem))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.draw.connect(_jewel.bind(button, gem))
		_gems[gem] = button
	for gem: String in _gems:
		if Refractometer.twin_text(gem) != "":
			var note := _text(_chart, Refractometer.twin_text(gem), INK, 20)
			note.add_theme_constant_override(&"line_spacing", -2)


func _glass_away() -> bool:
	return _glass and GameState.at_oirm.has(Refractometer.GLASS_ID)


## Why there is no reading now, or "".
func _problem() -> String:
	var problem: String = Refractometer.use_problem(GameState, GameState.local_player_id)
	if problem == "" and _glass_away():
		return GLASS_AWAY % SP811.integer(int(GameState.at_oirm[Refractometer.GLASS_ID]))
	return problem


func _line_moved() -> void:
	_said = ""
	_update()


## Everything that follows the line. It never says whether a name is right.
func _update() -> void:
	var problem: String = _problem()
	var row: Dictionary = _row()
	var filled: bool = problem == "" and (_glass or not row.is_empty())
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
			_paint(_gems[gem], MINT if fits else _card_color, true)
	var words: String = _said
	if problem != "":
		words = problem
	elif words == "" and filled and not _glass:
		words = MOVE_LINE if not on_edge else PRESS_NAME if any else Refractometer.NO_MATCH
	var away: bool = _glass_away()
	# The note on the left says where the glass is.
	_message.text = "" if away else PlayerText.glue(words)
	if _glass:
		_sample.visible = not away
		_intro.text = PlayerText.glue(problem if away else GLASS_INTRO % Refractometer.said(Refractometer.num("glass")))
	if _result != null:
		_result.visible = not away
		_result.text = PlayerText.glue(_glass_words() if on_edge else "" if problem != "" else GLASS_HELP)


func _edge(row: Dictionary) -> float:
	return Refractometer.edge(GameState, Refractometer.num("glass") if _glass else Refractometer.index_of(row))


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


func _paint(button: Button, face: Color, chart: bool = false) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var selected: bool = state in [&"pressed", &"hover_pressed"]
		var fill: Color = MINT if selected else face
		var rim: Color = ScopeTheme.CARD_OK if fill == MINT else NotebookPaper.PAPER_EDGE.darkened(0.16)
		if state in [&"hover", &"hover_pressed"]:
			fill = fill.lerp(NotebookUI.HIGHLIGHTER, 0.45)
		var style := ScopeTheme.box(fill, rim, 2, 14, 5)
		style.border_width_bottom = 4
		style.content_margin_left = 68 if chart else 14
		style.content_margin_right = 14
		button.add_theme_stylebox_override(state, style)


## A cut sample on each chart card. The pouch keeps its pictures of the rough stones.
func _jewel(button: Button, gem: String) -> void:
	var stone: Color = CUTS[gem]
	if gem == "star_sapphire":
		stone = stone.lerp(ScopeTheme.SKILL_GROUPS["Social"], 0.5)
	elif gem == "peridot":
		stone = stone.lerp(NotebookUI.NOTE, 0.25)
	var center := Vector2(35, button.size.y * 0.5)
	button.draw_circle(center, 27.0, NotebookPaper.PAPER_EDGE, true, -1.0, true)
	button.draw_circle(center, 25.0, Color.WHITE, true, -1.0, true)
	var outline := PackedVector2Array()
	if gem == "emerald":
		outline = PackedVector2Array([Vector2(10, 19), Vector2(-10, 19), Vector2(-16, 13), Vector2(-16, -13),
				Vector2(-10, -19), Vector2(10, -19), Vector2(16, -13), Vector2(16, 13)])
	else:
		for i: int in 16:
			var point := Vector2.from_angle(i * TAU / 16.0)
			if gem in ["peridot", "frostlight"]:
				point.x *= 0.84 + 0.32 * point.y
			outline.append(point * Vector2(19, 22))
	for i: int in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var color: Color = stone
		if gem == "alexandrite" and a.x + b.x > 0.0:
			color = NotebookUI.STAMP_INK
		elif gem == "watermelon_tourmaline" and a.y + b.y > 0.0:
			color = ScopeTheme.CARD_OK
		elif gem == "opal":
			color = [ScopeTheme.TEAL, ScopeTheme.GLASS_LINE, ScopeTheme.TERRA, ScopeTheme.AMBER][i % 4]
		var flash: Color = color.lightened(0.6) if i % 3 == 0 else color.darkened(0.55)
		var inner := (a + b) * (0.37 if gem == "emerald" else 0.27)
		button.draw_polygon(PackedVector2Array([center, center + a, center + b]),
				PackedColorArray([color.darkened(0.3), color.lightened(0.4), flash]))
		button.draw_polygon(PackedVector2Array([center + a, center + inner, center + b]),
				PackedColorArray([color, flash, color.darkened(0.4)]))
	if gem == "star_sapphire" or gem == "cats_eye":
		for i: int in (3 if gem == "star_sapphire" else 1):
			var ray := Vector2.DOWN.rotated(i * PI / 3.0) * 18.0
			button.draw_line(center - ray, center + ray, NotebookPaper.PAPER, 2, true)
	elif gem == "ringlight":
		for radius: float in [5.0, 10.0, 15.0]:
			button.draw_circle(center, radius, HONEY, false, 1.3, true)
	elif gem == "tidestone":
		button.draw_arc(center + Vector2(-8, 12), 12, -2.4, -0.7, 12, Color.WHITE, 2.0, true)
		button.draw_arc(center + Vector2(8, -6), 12, 0.7, 2.4, 12, Color.WHITE, 2.0, true)
	_star(button, center + Vector2(-10, -12), 7, Color.WHITE)


func _name(gem: String) -> void:
	var row: Dictionary = _row()
	if _busy or _closing or row.is_empty():
		return
	_busy = true
	_held = 0
	_message.text = "Waiting for the host." if FarmCommands.guest else ""
	var err: String = str(await FarmCommands.request(&"name_gem", [_index, Gems.stamp(row), gem, _view.line]))
	if not is_inside_tree() or _closing:
		return
	_busy = false
	_said = err if err != "" else "You named this stone %s. The buyer will check it when you sell it." % Gems.with_article(gem)
	_refresh()
	if err == "" and not GameSettings.reduced_effects() and _index >= 0:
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
		var now: float = _edge(row) if _problem() == "" and (_glass or not row.is_empty()) else -1.0
		if not is_equal_approx(now, _view.edge) or GameState.get_sensor(Refractometer.ID).last_cal_day != _last_cal_day:
			_update()
	if _held == 0 or not _view.has_focus():
		_held = 0
		return
	_held_for += delta
	if _held_for < HOLD_WAIT:
		return
	_owed += delta * (FAST_STEPS if _held_for > HOLD_FAST else SLOW_STEPS)
	var whole: int = int(_owed)
	_owed -= whole
	if whole > 0:
		_step(_held * whole)


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing or event.is_echo():
		return
	if event is InputEventJoypadMotion:
		if not _fresh_push(event):
			return
	elif event.is_action_released(&"ui_up") or event.is_action_released(&"ui_down"):
		_held = 0
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if _busy:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var push := Vector2i(int(event.is_action_pressed(&"ui_right")) - int(event.is_action_pressed(&"ui_left")),
		int(event.is_action_pressed(&"ui_down")) - int(event.is_action_pressed(&"ui_up")))
	# Shift+Tab also matches ui_focus_next, so ui_focus_prev is checked first.
	var tab: int = -1 if event.is_action_pressed(&"ui_focus_prev") else int(event.is_action_pressed(&"ui_focus_next"))
	if tab != 0:
		var stops: Array[Control] = _stops()
		stops[posmod(stops.find(focused) + tab, stops.size())].grab_focus()
	elif focused == _view and push.y != 0:
		_held = -push.y
		_held_for = 0.0
		_owed = 0.0
		_step(_held)
	elif push != Vector2i.ZERO:
		_go(focused, push)
	elif event.is_action_pressed(&"ui_accept"):
		if focused is Button and _panel.is_ancestor_of(focused):
			(focused as Button).pressed.emit()
		elif focused == _view and not _gems.is_empty():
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


## Moves the focus to the nearest stop on that side.
func _go(from: Control, push: Vector2i) -> void:
	if from == null or not _panel.is_ancestor_of(from):
		_view.grab_focus()
		return
	var here: Rect2 = from.get_global_rect()
	var best: Control = null
	var least: float = INF
	for stop: Control in _stops():
		var there: Rect2 = stop.get_global_rect()
		var gap: Vector2 = there.get_center() - here.get_center()
		var ahead: float = gap.dot(Vector2(push))
		# Past this control's own side, so a sideways push never lands in the same column.
		var clear: bool = (there.position.x >= here.end.x - 2.0 or there.end.x <= here.position.x + 2.0) if push.x != 0 \
			else (there.position.y >= here.end.y - 2.0 or there.end.y <= here.position.y + 2.0)
		if stop == from or ahead <= 0.0 or not clear:
			continue
		var far: float = ahead + 2.0 * absf(gap.dot(Vector2(push.y, push.x)))
		if far < least:
			least = far
			best = stop
	if best != null:
		best.grab_focus()


func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	if absf(motion.axis_value) < STICK_REST:
		_pushed[motion.axis] = 0
		if motion.axis in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y]:
			_held = 0
	elif absf(motion.axis_value) >= STICK_PUSH and held == 0:
		_pushed[motion.axis] = int(signf(motion.axis_value))
		return true
	return false


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
