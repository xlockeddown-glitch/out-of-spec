class_name RefractometerEyepiece
extends Control
## The round view with the whole scale, and a close-up beside it for the last few steps.
## The player drags the line. Values are whole thousandths. Sizes and colors are [PLACEHOLDER].

signal moved

const SIZE := Vector2(430, 312)
const HUB := Vector2(156, 156)
const RADIUS: float = 150.0
const HALF_SCALE: float = 124.0
const CLOSE := Rect2(326, 34, 100, 270)
const CLOSE_SPAN: int = 12
const BRIGHT := ScopeTheme.ENAMEL_TOP
const DARK := ScopeTheme.GLASS_LINE
const LINE := ScopeTheme.CARD_OK
const TAP: float = 5.0

var line: int = 1600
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


func _draw() -> void:
	var font: Font = get_theme_default_font()
	draw_circle(HUB, RADIUS + 6.0, ScopeTheme.ENAMEL_LIP, true, -1.0, true)
	draw_circle(HUB, RADIUS, DARK, true, -1.0, true)
	draw_rect(CLOSE.grow(5.0), ScopeTheme.ENAMEL_LIP)
	draw_rect(CLOSE, DARK)
	draw_string(font, CLOSE.position + Vector2(0, -12), "Close up", HORIZONTAL_ALIGNMENT_CENTER, CLOSE.size.x, 20, ScopeTheme.INK)
	if edge >= 0.0:
		_draw_bright()
	var ticks := range(_low, _high - 10, 50)
	ticks.append(_high)
	for value: int in ticks:
		var y: float = y_of(value)
		var ink: Color = _ink(value)
		var long: bool = value % 100 == 0 or value == _high
		draw_line(Vector2(HUB.x - 12.0 - (14.0 if long else 0.0), y), Vector2(HUB.x + 12.0, y), ink, 2.0)
		if long:
			draw_string(font, Vector2(HUB.x - 76.0, y + 7.0), SP811.number(value / 1000.0, 2), HORIZONTAL_ALIGNMENT_RIGHT, 44, 20, ink)
	for value: int in range(maxi(line - CLOSE_SPAN + 1, _low), mini(line + CLOSE_SPAN, _high + 1)):
		var reach: float = 26.0 if value % 5 == 0 else 14.0
		draw_line(Vector2(CLOSE.position.x, _close_y(value)), Vector2(CLOSE.position.x + reach, _close_y(value)), _ink(value), 2.0)
	var at: float = y_of(line)
	var half: float = sqrt(maxf(RADIUS * RADIUS - pow(at - HUB.y, 2.0), 0.0))
	_draw_line(Vector2(HUB.x - half, at), Vector2(HUB.x + half, at))
	_draw_line(Vector2(CLOSE.position.x, CLOSE.get_center().y), Vector2(CLOSE.end.x, CLOSE.get_center().y))
	if has_focus():
		draw_arc(HUB, RADIUS + 4.0, 0.0, TAU, 72, ScopeTheme.TEAL, 5.0, true)


## The bright half lies below the edge.
func _draw_bright() -> void:
	var y: float = clampf(y_of(edge), HUB.y - RADIUS + 1.0, HUB.y + RADIUS - 1.0)
	var start: float = asin((y - HUB.y) / RADIUS)
	var points := PackedVector2Array()
	for i: int in 49:
		points.append(HUB + Vector2.from_angle(lerpf(start, PI - start, i / 48.0)) * RADIUS)
	draw_colored_polygon(points, BRIGHT)
	var near: float = clampf(_close_y(edge), CLOSE.position.y, CLOSE.end.y)
	draw_rect(Rect2(CLOSE.position.x, near, CLOSE.size.x, CLOSE.end.y - near), BRIGHT)


func _ink(value: float) -> Color:
	return ScopeTheme.CARD_INK if value < edge else ScopeTheme.INK


func _draw_line(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, Color.WHITE, 6.0)
	draw_line(from, to, LINE, 3.0)
