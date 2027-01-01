class_name UmbraStaffUI
extends UmbraPage

const LIMIT := 27.0
var _sky: UmbraGlobeUI.InstrumentSky
var _angles: Label
var _guide: Label
var _markers := Vector2(-15, 23)
var _count := -1
var _room: WalkAreaScene


static func open_for(room: WalkAreaScene) -> bool:
	if UmbraQuests.question(GameState) != UmbraQuests.STAFF:
		return false
	var page := UmbraStaffUI.new()
	page._room = room
	return _open(page, room)


func _reach() -> String:
	if not is_instance_valid(_room) or _room.ledge == null or _room._leaving or not UmbraWidest.at_staff(_room.walker.global_position):
		return UmbraWidest.line("away")
	return "" if UmbraRing.local().active else UmbraWidest.line("away")


func _harmless() -> Button:
	return _buttons.close if _count == UmbraWidest.READS else _buttons.read


func _build(column: VBoxContainer) -> void:
	_sky = UmbraGlobeUI.InstrumentSky.new()
	var keys: VBoxContainer = _sky.mount(self, column, _draw_staff, _drag)
	_guide = _text(keys, UmbraWidest.line("align"))
	_angles = _text(keys, "", _layout.text, ScopeTheme.AMBER)
	for i: int in 2:
		var row: HBoxContainer = _row(keys)
		var key: String = "left" if i == 0 else "right"
		_button(row, key + "_minus", UmbraWidest.line(key + "_minus"), _slide.bind(i, -1.0))
		_button(row, key + "_plus", UmbraWidest.line(key + "_plus"), _slide.bind(i, 1.0))
	_button(keys, "read", UmbraWidest.line("read"), _read)


func _fit() -> void:
	super()
	_sky.fit(self)


func _refresh() -> void:
	var readings: Array = GameState.umbra_state.angles
	if _count != readings.size():
		_count = readings.size()
		if _count < UmbraWidest.READS:
			_markers = Vector2(-15, 23) if _count % 2 == 0 else Vector2(-23, 15)
		_message.text = ""
	var shown: Array[String] = []
	for i: int in UmbraWidest.READS:
		shown.append(UmbraWidest.line("angle").format({"a": SP811.number(readings[i], 1)}) if i < _count else UmbraWidest.line("blank"))
	_angles.text = "   ·   ".join(shown)
	_guide.text = UmbraWidest.line("home" if _count == UmbraWidest.READS else "align")
	for key: String in _buttons:
		if key != "close":
			_off(key, _count == UmbraWidest.READS)
	_sky.queue_redraw()


func _slide(i: int, step: float) -> void:
	_move(i, _markers[i] + step)


func _move(i: int, degrees: float) -> void:
	if _count == UmbraWidest.READS or _busy:
		return
	_markers[i] = clampf(roundf(degrees), -LIMIT, -2) if i == 0 else clampf(roundf(degrees), 2, LIMIT)
	_message.text = ""
	_sky.queue_redraw()


func _read() -> void:
	_send(func() -> Dictionary:
		var answer: Dictionary = await FarmCommands.request(&"umbra_staff", [_markers.x, _markers.y, _count])
		return UmbraGlobeUI.InstrumentSky.reply(answer))


func _scale() -> float:
	return minf(_sky.size.x / 62, _sky.size.y / 49)


func _drag(event: InputEvent) -> void:
	if UmbraGlobeUI.InstrumentSky.held(event):
		var degrees: float = (event.position.x - _sky.size.x / 2) / _scale()
		_move(int(degrees > 0), degrees)


func _draw_staff() -> void:
	var scale := _scale()
	var c := _sky.size * 0.5
	var radius := UmbraRing.num("disk_deg") * 0.5
	var path := c - Vector2.DOWN * sqrt(radius * radius - UmbraWidest.CHORD * UmbraWidest.CHORD / 4) * scale
	_sky.space()
	_sky.mars(c, radius * scale)
	var span := Vector2.RIGHT * LIMIT * scale
	_sky.draw_line(path - span, path + span, ScopeTheme.SHADOW, 5)
	_sky.draw_dashed_line(path - span, path + span, ScopeTheme.AMBER, 3, 9)
	_sky.sun(path - span, scale * 2.3)
	var width := UmbraWidest.line("widest").format({"a": SP811.number(radius * 2, 1)})
	var half := Vector2.RIGHT * radius * scale
	_sky.draw_line(c - half, c + half, ScopeTheme.ENAMEL_TOP, 1)
	var font := _guide.get_theme_font(&"font")
	var size: int = PhoneZoom.drawn(_sky, _layout.graph_text)
	var box := font.get_string_size(width, HORIZONTAL_ALIGNMENT_LEFT, -1, size) + Vector2(16, 2)
	_sky.draw_style_box(ScopeTheme.box(ScopeTheme.GLASS_CARD, ScopeTheme.ENAMEL_LIP, 1, 6, 0), Rect2(c - box / 2, box))
	_sky.draw_string(font, c + Vector2(8 - box.x / 2, size * 0.35), width, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ScopeTheme.INK)
	var bar := c + Vector2.DOWN * 11 * scale
	_sky.draw_line(bar - span, bar + span, ScopeTheme.CARD_INK, 15)
	_sky.draw_line(bar - span, bar + span, ScopeTheme.ENAMEL, 11)
	for i: int in range(-26, 27):
		var tick := bar + Vector2.RIGHT * i * scale
		_sky.draw_line(tick + Vector2.UP * 5, tick + Vector2.DOWN * (4 if i % 5 == 0 else -1), ScopeTheme.CARD_INK)
	for i: int in 2:
		var offset := Vector2.RIGHT * _markers[i] * scale
		var tip := path + offset
		var grip := bar + offset
		var color := ScopeTheme.TEAL if absf(absf(_markers[i]) - UmbraWidest.CHORD / 2) <= 1.0 else ScopeTheme.ENAMEL_TOP
		_sky.draw_line(tip, grip, ScopeTheme.GLASS_DEEP, 7)
		_sky.draw_line(tip, grip, color, 3)
		_sky.draw_circle(tip, 6, color, false, 3, true)
		_sky.draw_circle(grip, 11, ScopeTheme.GLASS_DEEP, true, -1, true)
		_sky.draw_circle(grip, 8, color, true, -1, true)
