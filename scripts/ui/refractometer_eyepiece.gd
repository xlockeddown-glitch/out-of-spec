class_name RefractometerEyepiece
extends Control
## The round view with the whole scale, and a close-up beside it for the last few steps.
## The player drags the line. Values are whole thousandths.

signal moved

const SIZE := Vector2(430, 312)
const HUB := Vector2(156, 156)
const RADIUS: float = 150.0
const HALF_SCALE: float = 124.0
const CLOSE := Rect2(326, 34, 100, 270)
const CLOSE_SPAN: int = 12
const OPTICS := preload("res://assets/shaders/refractometer.gdshader")
const APERTURE: float = 139.0
const STRIP_MARGIN: float = 6.0
const TAP: float = 5.0

var _lens := ShaderMaterial.new()
var _strip := ShaderMaterial.new()
var line: int = 1600
## The host is checking a name, so the line stays where it is.
var waiting: bool = false
## Where the edge is, in thousandths. Below 0: nothing to see.
var edge: float = -1.0
var _low: int = Refractometer.num("scale_low")
var _high: int = Refractometer.num("scale_high")
var _from_y: float = 0.0
var _from_line: int = 0
var _close_drag: bool = false
var _dragging: bool = false
var _travel: float = 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line = roundi((_low + _high) / 2.0)
	_glass(_lens, Rect2(Vector2.ZERO, HUB * 2.0))
	_glass(_strip, CLOSE.grow(STRIP_MARGIN))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_edge(at: float) -> void:
	if not is_equal_approx(at, edge):
		edge = at
		queue_redraw()


func set_line(value: int) -> void:
	var next: int = clampi(value, _low, _high)
	if next != line:
		line = next
		queue_redraw()
		moved.emit()


func y_of(value: float) -> float:
	return HUB.y + HALF_SCALE - (value - _low) / (_high - _low) * HALF_SCALE * 2.0


func _close_y(value: float) -> float:
	return CLOSE.get_center().y - (value - line) * CLOSE.size.y / (2.0 * CLOSE_SPAN)


func _value_at(y: float) -> int:
	return roundi(_low + (HUB.y + HALF_SCALE - y) / (HALF_SCALE * 2.0) * (_high - _low))


func _gui_input(event: InputEvent) -> void:
	if waiting:
		_dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_dragging = true
			_close_drag = event.position.x >= CLOSE.position.x - 8.0
			_from_y = event.position.y
			_from_line = line
			_travel = 0.0
			grab_focus()
			if not _close_drag:
				set_line(_value_at(event.position.y))
		else:
			# A tap in the close-up moves the line there. A drag has already moved it.
			if _dragging and _close_drag and _travel < TAP:
				set_line(line + _close_steps(CLOSE.get_center().y - event.position.y))
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		accept_event()
		_travel = maxf(_travel, absf(event.position.y - _from_y))
		if not _close_drag:
			set_line(_value_at(event.position.y))
		elif _travel >= TAP:
			set_line(_from_line + _close_steps(_from_y - event.position.y))


func _close_steps(pixels: float) -> int:
	return roundi(pixels * 2.0 * CLOSE_SPAN / CLOSE.size.y)


func _glass(optics: ShaderMaterial, rect: Rect2) -> void:
	var glass := ColorRect.new()
	glass.position = rect.position
	glass.size = rect.size
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.show_behind_parent = true
	optics.shader = OPTICS
	optics.set_shader_parameter(&"half_size", rect.size * 0.5)
	optics.set_shader_parameter(&"strip", optics == _strip)
	optics.set_shader_parameter(&"depth", STRIP_MARGIN if optics == _strip else HUB.x - APERTURE)
	glass.material = optics
	add_child(glass)


func _draw() -> void:
	_lens.set_shader_parameter(&"filled", edge >= 0.0)
	_lens.set_shader_parameter(&"edge_y", y_of(edge))
	_strip.set_shader_parameter(&"filled", edge >= 0.0)
	_strip.set_shader_parameter(&"edge_y", _close_y(edge) - CLOSE.position.y + STRIP_MARGIN)
	draw_string(NotebookUI.hand_font(), CLOSE.position + Vector2(0, -12), "Close up", HORIZONTAL_ALIGNMENT_CENTER, CLOSE.size.x, PhoneZoom.drawn(self, 22), NotebookSticker.INK)
	for i: int in 72:
		var axis := Vector2.from_angle(i * TAU / 72.0)
		var length: float = 7.0 if i % 6 == 0 else 3.0
		draw_line(HUB + axis * (RADIUS - length), HUB + axis * RADIUS, Color(ScopeTheme.CARD_WARN, 0.82), 1.6, true)
	for value: int in range(maxi(line - CLOSE_SPAN + 1, _low), mini(line + CLOSE_SPAN, _high + 1)):
		var reach: float = 26.0 if value % 5 == 0 else 14.0
		var start := Vector2(CLOSE.position.x, _close_y(value))
		draw_line(start, start + Vector2.RIGHT * reach, _ink(value), 2.0)
	var at: float = y_of(line)
	var half: float = sqrt(maxf(APERTURE * APERTURE - pow(at - HUB.y, 2.0), 0.0))
	_draw_line(Vector2(HUB.x - half, at), Vector2(HUB.x + half, at))
	_draw_line(Vector2(CLOSE.position.x, CLOSE.get_center().y), Vector2(CLOSE.end.x, CLOSE.get_center().y))
	_scale()
	if has_focus():
		draw_arc(HUB, RADIUS + 7.0, 0.0, TAU, 120, ScopeTheme.CARD_OK, 5.0, true)


func _scale() -> void:
	var font: Font = get_theme_default_font()
	for value: int in range(_low, _high - 10, 10):
		if value % 50 != 0 and absf(y_of(value) - y_of(line)) > 4.0:
			var start := Vector2(HUB.x + 8.0, y_of(value))
			draw_line(start, start + Vector2(7, 0), Color(_ink(value), 0.8), 1.3, true)
	var ticks := range(_low, _high - 10, 50)
	var font_size: int = PhoneZoom.drawn(self, 20)
	var grown: float = font_size / 20.0
	ticks.append(_high)
	for value: int in ticks:
		var y: float = y_of(value)
		var ink: Color = _ink(value)
		var long: bool = value % 100 == 0 or value == _high
		if absf(y - y_of(line)) > 4.0:
			draw_line(Vector2(HUB.x + 8.0, y), Vector2(HUB.x + (39.0 if long else 24.0), y), ink, 2.0)
		if long:
			# A contrasting keyline keeps digits legible even when the boundary crosses them.
			var pos := Vector2(HUB.x + 2.0 - 50.0 * grown, y + 7.0 * grown)
			var words: String = SP811.number(value / 1000.0, 2)
			var outline: Color = ScopeTheme.CARD_INK if ink == Color.WHITE else Color.WHITE
			draw_string_outline(font, pos, words, HORIZONTAL_ALIGNMENT_RIGHT, 50.0 * grown, font_size, 5, outline)
			draw_string(font, pos, words, HORIZONTAL_ALIGNMENT_RIGHT, 50.0 * grown, font_size, ink)


func _ink(value: float) -> Color:
	return ScopeTheme.CARD_INK if value < edge else Color.WHITE


func _draw_line(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, ScopeTheme.CARD_INK, 7.0)
	draw_line(from, to, Color.WHITE, 5.0)
	draw_line(from, to, ScopeTheme.CARD_ALERT, 3.0)
	for side: float in [-1.0, 1.0]:
		var end: Vector2 = from if side < 0 else to
		draw_colored_polygon(PackedVector2Array([end + Vector2.UP * 7, end + Vector2.DOWN * 7,
				end - Vector2(side * 12, 0)]), ScopeTheme.CARD_ALERT)
