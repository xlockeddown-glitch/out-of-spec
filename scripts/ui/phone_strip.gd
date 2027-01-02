extends Control
## Pocket watch. Only the rounded case takes clicks. The short strap is decoration.

signal opened
const SECONDS: float = 5.0
const WIDTH: float = 256.0
const STRAP: float = 7.0
const RADIUS: float = 17.0
const EXTRA: float = 66.0
const ROW: float = 20.0
## The size of the watch's smallest words, once their row has made them fit.
const SMALLEST: float = 12.0
const TURN: float = 3.0
const SHOWN_MAX: int = 3
const SQUEEZE_MIN: float = 0.6
var face := Control.new()
var heading := ScopeTheme.label("", ScopeTheme.INK, 17)
var weather := ScopeTheme.label("", ScopeTheme.INK, 15)
var credits := ScopeTheme.label("", ScopeTheme.INK, 15)
var fit_priority: bool = false
var suggestion := ScopeTheme.label("", ScopeTheme.INK, 14)
var priority := ScopeTheme.label("", ScopeTheme.INK, 15)
var hint := ScopeTheme.label("", ScopeTheme.INK, 14)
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
var _hints: PackedStringArray = []
var _hint_at: int
var _live: String
var _turn := Timer.new()
var _growth: Tween
var _growth_to: float = 0.0
var _level: int
var _font := FontVariation.new()
var _own_row: bool = false
var _case := ScopeTheme.box(ScopeTheme.ENAMEL, ScopeTheme.TERRA_DARK, 3, 17, 0)
var _glass := ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 11, 0)


func _ready() -> void:
	add_to_group(ZoomLabel.COVER)
	add_to_group(LevelCard.KEEP_CLEAR)
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_left = -WIDTH - 12
	offset_right = -12
	offset_top = 5
	pivot_offset = Vector2(WIDTH, 0)
	get_viewport().size_changed.connect(_fit_window)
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
	_place(hint, 15, 69, 226)
	hint.hide()
	_place(band, 77, 70, 164)
	_place(battery, 40, 89, 84)
	_place(fuel, 147, 89, 94)
	_place(key, 15, 109, 170)
	_place(suggestion, 95, 109, 96)
	suggestion.hide()
	_place(badge, 207, 109, 34)
	_place(sender, 15, 132, 226)
	_place(body, 15, 152, 226)
	body.max_lines_visible = 2
	# The words are measured again when they are next drawn. If they then need fewer lines, the box gets shorter too.
	body.minimum_size_changed.connect(_body_laid)
	# The scroll wheel stays with the world, as on the phone itself.
	mouse_force_pass_scroll_events = false
	_turn.wait_time = TURN
	_turn.one_shot = false
	_turn.timeout.connect(_next_hint)
	add_child(_turn)
	if _hints.size() > 1: _turn.start()
	_fit_window()
	clear()


## On a small window the watch is made larger, out from its corner, until its smallest words can be read.
func _fit_window() -> void:
	var pixels: float = PhoneZoom.pixels()
	# At 1280x720 the letters are already small before the PHONE row squeezes them.
	var letters: int = suggestion.get_meta("letters")
	_own_row = letters * pixels < PhoneZoom.WORDS and pixels > PhoneZoom.TINY  # a headless window is no window
	var larger: float = maxf(1.0, PhoneZoom.WORDS / (pixels * SMALLEST)) if PhoneZoom.is_small() else 1.0
	scale = Vector2.ONE * larger
	for label: Label in face.get_children():
		# Small letters made larger are blurred, so they are drawn large and made smaller.
		var own: int = label.get_meta("letters")
		var drawn: int = ceili(own * larger)
		label.add_theme_font_size_override("font_size", drawn)
		var fit: Array = label.get_meta("fit")
		fit[0] = minf(float(own) / drawn, _room(label) / _line_height(label))
		label.scale = Vector2.ONE * fit[0]
		label.size = Vector2(fit[1] / fit[0], 0)
		if label.has_meta("least"):
			_squeeze(label, label.get_meta("least"))
	suggest(suggestion.text)
	_flow()


static func _sharper(label: Label) -> float:
	return float(label.get_meta("letters")) / label.get_theme_font_size("font_size")


## The height of a line at the size the letters have now. A label only measures its own line again when
## it is next drawn, so right after a change of size it still gives the old height.
func _line_height(label: Label) -> float:
	return label.get_theme_font("font").get_height(label.get_theme_font_size("font_size"))


func _room(label: Label) -> float:
	return 22 if label == heading else 20


func _place(label: Label, x: float, y: float, width: float) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.position = Vector2(x, y)
	label.max_lines_visible = 1
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	label.add_theme_font_override("font", _font)
	label.add_theme_constant_override("line_spacing", 0)
	face.add_child(label)
	var factor: float = minf(1.0, _room(label) / _line_height(label))
	label.scale = Vector2.ONE * factor
	label.size = Vector2(width / factor, 0)
	label.set_meta("fit", [factor, width])
	label.set_meta("letters", label.get_theme_font_size("font_size"))


## A reading that is too wide for its place shrinks to fit, so EMPTY, +CAN and a "?" are never cut off.
func _squeeze(label: Label, least: float = SQUEEZE_MIN) -> void:
	label.set_meta("least", least)
	var fit: Array = label.get_meta("fit")
	var factor: float = fit[0]
	var room: float = fit[1]
	var wide: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	if wide * factor > room:
		factor = maxf(minf(least * _sharper(label), factor), room / wide)
	label.scale = Vector2.ONE * factor
	label.size = Vector2(room / factor, 0)


func _has_point(at: Vector2) -> bool:
	var inner: Rect2 = face.get_rect().grow(-RADIUS)
	return at.distance_to(at.clamp(inner.position, inner.end)) <= RADIUS


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		opened.emit()


func corner_rect() -> Rect2:
	return get_global_rect() if is_visible_in_tree() else Rect2()


## `fixed` is a reading that must stay in view (the tunnel lights). `others` are further notes that
## take turns on the one second line, after the offers. A `live` reading changes all the time: the
## turns carry on from where they are.
func tell(time: String, money: String, storm: bool, goal: String, alert: String, choices: String, binding: String, fixed: String = "", others: PackedStringArray = [], live: bool = false) -> void:
	offers = choices
	var line: String = alert if alert != "" else goal
	var sky: String = "Dust storm" if storm else "Clear"
	var prompt: String = "PHONE  " + binding
	var notes: PackedStringArray = []
	if choices != "": notes.append("Offers: " + choices)
	notes.append_array(others)
	var turns: PackedStringArray = []
	if fixed == "":
		turns = notes
	elif notes.is_empty():
		turns.append(fixed)
	else:
		for note: String in notes:
			turns.append(fixed)
			turns.append(note)
	var same: bool = turns == _hints
	if same and heading.text == time and credits.text == money and weather.text == sky and priority.text == line and key.text == prompt:
		return
	heading.text = time
	# A guessed time is long ("about 09:06, probably") and must not lose its end.
	_squeeze(heading, 0.5)
	credits.text = money
	weather.text = sky
	priority.text = line
	_squeeze(priority, SQUEEZE_MIN if fit_priority else 1.0)
	priority.visible = line != ""
	priority.add_theme_color_override("font_color", ScopeTheme.AMBER if alert != "" else ScopeTheme.INK)
	key.text = prompt
	_squeeze(key, 0.5)
	_live = fixed if live else ""
	if live and turns.size() == _hints.size():
		_hints = turns
	elif not same:
		_hints = turns
		_hint_at = 0
		if turns.size() > 1 and _turn.is_inside_tree(): _turn.start()
		else: _turn.stop()
	_show_hint()
	_flow()
	queue_redraw()


## Share the PHONE row on a large window and use the full width below it on smaller windows.
func suggest(words: String) -> void:
	var room: float = 226 if _own_row else 96 if unread else 146
	if suggestion.text == words and suggestion.get_meta("fit")[1] == room:
		return
	suggestion.text = words
	suggestion.visible = words != ""
	key.get_meta("fit")[1] = 76 if suggestion.visible and not _own_row else 170
	suggestion.get_meta("fit")[1] = room
	_squeeze(key, 0.5)
	_squeeze(suggestion)
	if _own_row: _flow()


func _next_hint() -> void:
	if _hints.size() > 1:
		_hint_at = (_hint_at + 1) % _hints.size()
		_show_hint()
		queue_redraw()


func _show_hint() -> void:
	hint.visible = not _hints.is_empty()
	hint.text = _hints[_hint_at % _hints.size()] if not _hints.is_empty() else ""
	# Only the live reading shrinks to fit: its distance comes last.
	_squeeze(hint, SQUEEZE_MIN if _live != "" and hint.text == _live else 1.0)


## With no `state` the steering row stays away, and the battery and fuel take its place.
func drive(driving: bool, state: String, level: int, volts: String, liters: String) -> void:
	if battery.visible == driving and _level == level and (not driving or (band.text == state and battery.text == volts and fuel.text == liters)):
		return
	for label: Label in [band, battery, fuel]:
		label.visible = driving and (label != band or state != "")
	band.text = state
	_level = level
	battery.text = volts
	fuel.text = liters
	for label: Label in [band, battery, fuel]:
		_squeeze(label)
	_flow()


## Rows stack under the clock and money in the order they are shown, so a hidden row leaves no gap.
func _flow() -> void:
	var y: float = 49
	for label: Label in [priority, hint]:
		label.position.y = y
		if label.visible: y += ROW
	if band.visible:
		band.position.y = y
		y += ROW
	if battery.visible:
		battery.position.y = y
		fuel.position.y = y
		y += ROW + 5
	key.position.y = y
	badge.position.y = y
	if _own_row and suggestion.visible: y += ROW
	suggestion.position = Vector2(15 if _own_row else 95, y)
	sender.position.y = y + 23
	body.position.y = y + 43
	_resize()


func _resize(animate: bool = false) -> void:
	var height: float = suggestion.position.y + 25
	if not _lines.is_empty():
		var shown_lines: int = body.get_line_count()
		if body.max_lines_visible >= 0:
			shown_lines = mini(shown_lines, body.max_lines_visible)
		height += EXTRA + ROW * maxi(0, shown_lines - 2)
	# Laying the words out again must not cut short a slip that is already growing to this height.
	if _growth and _growth.is_running() and is_equal_approx(height, _growth_to):
		return
	if _growth:
		_growth.kill()
		_growth = null
	if animate and not GameSettings.reduced_effects() and height != face.size.y:
		_growth_to = height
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
	# The same words still on show renew their time; once gone they may come again.
	for i: int in _lines.size():
		if _lines[i].who == who and _lines[i].text == words:
			if i == 0: _lines[0].left = SECONDS
			return
	# Three alerts hold every slot: plain news waits in the phone log and is not counted here.
	if not urgent and _lines.size() >= SHOWN_MAX and not _lines.any(func(item: Dictionary) -> bool: return not item.urgent):
		return
	unread += 1
	badge.text = "99+" if unread > 99 else str(unread)
	badge.show()
	var first: bool = _lines.is_empty()
	var entry: Dictionary = {"who":who, "text":words, "urgent":urgent, "left":SECONDS}
	if urgent:
		_lines.push_front(entry)
	else:
		_lines.append(entry)
	# Keep the newest three, evicting the oldest ordinary item before any alert.
	if _lines.size() > SHOWN_MAX:
		var drop: int = _lines.find_custom(func(item: Dictionary) -> bool: return not item.urgent)
		_lines.remove_at(drop if drop >= 0 else SHOWN_MAX)
	if first or urgent or body.text != _lines[0].text or sender.text != _lines[0].who:
		_preview(first)
	queue_redraw()


func _preview(animate: bool) -> void:
	var shown: bool = not _lines.is_empty()
	set_process(shown)
	body.visible = shown
	sender.visible = shown
	badge.visible = unread > 0
	suggest(suggestion.text)
	if shown:
		sender.text = _lines[0].who
		body.text = _lines[0].text
		# The clock has to show its whole reason. Other messages keep their short previews.
		var clock: bool = sender.text == "CLOCK"
		body.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if clock else TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		body.max_lines_visible = -1 if clock else 3 if GameState.SKILL_UP == sender.text + ": " else 2
		sender.add_theme_color_override("font_color", ScopeTheme.AMBER if _lines[0].urgent else ScopeTheme.TEAL)
	_resize(animate)


func _body_laid() -> void:
	body.size.y = 0
	if body.visible and body.max_lines_visible < 0:
		_resize()


func _process(delta: float) -> void:
	if _lines.is_empty() or not is_visible_in_tree(): return
	# Only the slip on show runs down; the ones behind it keep their full time.
	_lines[0].left -= delta
	if _lines[0].left <= 0:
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
			draw_rect(Rect2(16 + i * 19, band.position.y + 13, 16, 6), colors[i] if i <= _level else ScopeTheme.GLASS_LINE)
	if battery.visible:
		var low: float = battery.position.y
		draw_rect(Rect2(16, low + 6, 16, 10), ScopeTheme.INK, false, 2)
		draw_rect(Rect2(34, low + 9, 2, 4), ScopeTheme.INK)
		draw_rect(Rect2(127, low + 4, 10, 14), ScopeTheme.INK)
		draw_rect(Rect2(129, low + 6, 6, 4), ScopeTheme.GLASS_DEEP)
		draw_polyline(PackedVector2Array([Vector2(137, low + 14), Vector2(141, low + 14), Vector2(141, low + 8), Vector2(139, low + 6)]), ScopeTheme.INK, 2)
	if unread:
		draw_circle(Vector2(198, key.position.y + 16), 4, ScopeTheme.AMBER)
	if body.visible:
		var y: float = sender.position.y + 4
		draw_line(Vector2(15, y), Vector2(241, y), ScopeTheme.GLASS_LINE, 2)
