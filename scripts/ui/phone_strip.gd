extends Control
## Pocket watch. Only the rounded case takes clicks. The short strap is decoration.

signal opened
const SECONDS: float = 5.0
const WIDTH: float = 256.0
const STRAP: float = 7.0
const RADIUS: float = 17.0
const EXTRA: float = 66.0
var face := Control.new()
var heading := ScopeTheme.label("", ScopeTheme.INK, 17)
var weather := ScopeTheme.label("", ScopeTheme.INK, 15)
var credits := ScopeTheme.label("", ScopeTheme.INK, 15)
var priority := ScopeTheme.label("", ScopeTheme.INK, 15)
var band := ScopeTheme.label("", ScopeTheme.INK, 14)
var battery := ScopeTheme.label("", ScopeTheme.INK, 15)
var fuel := ScopeTheme.label("", ScopeTheme.INK, 15)
var key := ScopeTheme.label("", ScopeTheme.TEAL, 14)
var badge := ScopeTheme.label("", ScopeTheme.INK, 14)
var sender := ScopeTheme.label("", ScopeTheme.TEAL, 15)
var body := ScopeTheme.label("", ScopeTheme.INK, 15)
var unread: int = 0
var offers: String
var _lines: Array[Dictionary] = []
var _last: String
var _left: float
var _growth: Tween
var _level: int
var _font := FontVariation.new()
var _case := ScopeTheme.box(ScopeTheme.ENAMEL, ScopeTheme.TERRA_DARK, 3, 17, 0)
var _glass := ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 11, 0)


func _ready() -> void:
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_left = -WIDTH - 12
	offset_right = -12
	offset_top = 5
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_filter = MOUSE_FILTER_STOP
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.clip_contents = true
	face.position.y = STRAP
	add_child(face)
	# Keep the letters full size, with less leading between instrument rows.
	_font.base_font = ScopeTheme.body_font()
	_font.spacing_top = -2
	_font.spacing_bottom = -2
	_place(heading, 15, 7, 226)
	_place(weather, 38, 29, 98)
	_place(credits, 136, 29, 105)
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(priority, 15, 49, 226)
	_place(band, 77, 70, 164)
	_place(battery, 40, 89, 84)
	_place(fuel, 147, 89, 94)
	_place(key, 15, 109, 170)
	_place(badge, 207, 109, 34)
	_place(sender, 15, 132, 226)
	_place(body, 15, 152, 226)
	body.max_lines_visible = 2
	clear()


func _place(label: Label, x: float, y: float, width: float) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.position = Vector2(x, y)
	label.max_lines_visible = 1
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	label.add_theme_font_override("font", _font)
	label.add_theme_constant_override("line_spacing", 0)
	face.add_child(label)
	var room: float = 22 if label == heading else 20
	var factor: float = minf(1.0, room / label.get_line_height())
	label.scale = Vector2.ONE * factor
	label.size = Vector2(width / factor, 0)


func _has_point(at: Vector2) -> bool:
	var inner: Rect2 = face.get_rect().grow(-RADIUS)
	return at.distance_to(at.clamp(inner.position, inner.end)) <= RADIUS


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		opened.emit()


func corner_rect() -> Rect2:
	return get_global_rect() if is_visible_in_tree() else Rect2()


func tell(time: String, money: String, storm: bool, goal: String, alert: String, choices: String, binding: String) -> void:
	offers = choices
	var line: String = alert if alert != "" else choices if choices != "" else goal
	var sky: String = "Dust storm" if storm else "Clear"
	var prompt: String = "PHONE  " + binding
	if heading.text == time and credits.text == money and weather.text == sky and priority.text == line and key.text == prompt:
		return
	heading.text = time
	credits.text = money
	weather.text = sky
	priority.text = line
	priority.visible = line != ""
	priority.add_theme_color_override("font_color", ScopeTheme.AMBER if alert != "" else ScopeTheme.INK)
	key.text = prompt
	queue_redraw()


func drive(driving: bool, state: String, level: int, volts: String, liters: String) -> void:
	if band.visible == driving and (not driving or (band.text == state and battery.text == volts and fuel.text == liters)):
		return
	for label: Label in [band, battery, fuel]:
		label.visible = driving
	band.text = state
	_level = level
	battery.text = volts
	fuel.text = liters
	var shift: float = 0 if driving else 40
	key.position.y = 109 - shift
	badge.position.y = key.position.y
	sender.position.y = 132 - shift
	body.position.y = 152 - shift
	_resize()


func _resize(animate: bool = false) -> void:
	if _growth:
		_growth.kill()
		_growth = null
	var height: float = key.position.y + 25 + (EXTRA if not _lines.is_empty() else 0.0)
	if animate and not GameSettings.reduced_effects() and height != face.size.y:
		_growth = create_tween()
		_growth.tween_method(_height, face.size.y, height, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_height(height)


func _height(height: float) -> void:
	face.size = Vector2(WIDTH, height)
	size = face.size + Vector2(0, 2 * STRAP)
	queue_redraw()


func clear() -> void:
	_lines.clear()
	_last = ""
	unread = 0
	_preview(false)


func post(line: String, urgent: bool) -> void:
	var parts: Array[String] = Letters.read(line)
	if parts[0] == "":
		var split: int = line.find(": ")
		parts[0] = line.left(split) if split > 0 else "Alert" if urgent else "Log"
		parts[1] = line.substr(split + 2) if split > 0 else line
	notify_line(parts[0], parts[1], urgent)


func notify_line(who: String, words: String, urgent: bool = false) -> void:
	var signature: String = who + "\n" + words
	if signature == _last:
		if not _lines.is_empty() and _lines[0].text == words: _left = SECONDS
		return
	_last = signature
	unread += 1
	badge.text = str(unread)
	badge.show()
	var first: bool = _lines.is_empty()
	var entry: Dictionary = {"who":who, "text":words, "urgent":urgent}
	if urgent:
		_lines.push_front(entry)
	else:
		_lines.append(entry)
	# Keep the newest three, evicting the oldest ordinary item before any alert.
	if _lines.size() > 3:
		var drop: int = _lines.find_custom(func(item: Dictionary) -> bool: return not item.urgent)
		_lines.remove_at(drop if drop >= 0 else 3)
	if first or urgent or body.text != _lines[0].text or sender.text != _lines[0].who:
		_preview(first)
	queue_redraw()


func _preview(animate: bool) -> void:
	var shown: bool = not _lines.is_empty()
	set_process(shown)
	body.visible = shown
	sender.visible = shown
	badge.visible = unread > 0
	if shown:
		_left = SECONDS
		sender.text = _lines[0].who
		body.text = _lines[0].text
		sender.add_theme_color_override("font_color", ScopeTheme.AMBER if _lines[0].urgent else ScopeTheme.TEAL)
	_resize(animate)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_left -= delta
	if _left <= 0:
		_lines.pop_front()
		_preview(_lines.is_empty())


func _draw() -> void:
	draw_rect(Rect2(76, 0, 104, size.y), ScopeTheme.TERRA_DARK)
	for x: int in [82, 171]:
		draw_rect(Rect2(x, 0, 3, size.y), ScopeTheme.TERRA)
	draw_style_box(_case, face.get_rect())
	draw_style_box(_glass, face.get_rect().grow(-6))
	var sky := Vector2(24, 46)
	if weather.text == "Clear":
		draw_circle(sky, 5, ScopeTheme.AMBER)
		for i: int in 8:
			var ray: Vector2 = Vector2.from_angle(i * TAU / 8)
			draw_line(sky + ray * 7, sky + ray * 9, ScopeTheme.AMBER, 1.5, true)
	else:
		for i: int in 3:
			var at := sky + Vector2(-9 + (i % 2) * 4, i * 5 - 5)
			draw_line(at, at + Vector2(15, 0), ScopeTheme.AMBER, 2)
	if band.visible:
		var colors: Array[Color] = [ScopeTheme.TEAL, ScopeTheme.AMBER, ScopeTheme.RED]
		for i: int in 3:
			draw_rect(Rect2(16 + i * 19, 83, 16, 6), colors[i] if i <= _level else ScopeTheme.GLASS_LINE)
		draw_rect(Rect2(16, 101, 16, 10), ScopeTheme.INK, false, 2)
		draw_rect(Rect2(34, 104, 2, 4), ScopeTheme.INK)
		draw_rect(Rect2(127, 99, 10, 14), ScopeTheme.INK)
		draw_rect(Rect2(129, 101, 6, 4), ScopeTheme.GLASS_DEEP)
		draw_polyline(PackedVector2Array([Vector2(137, 109), Vector2(141, 109), Vector2(141, 103), Vector2(139, 101)]), ScopeTheme.INK, 2)
	if unread:
		draw_circle(Vector2(198, key.position.y + 16), 4, ScopeTheme.AMBER)
	if body.visible:
		var y: float = sender.position.y + 4
		draw_line(Vector2(15, y), Vector2(241, y), ScopeTheme.GLASS_LINE, 2)
