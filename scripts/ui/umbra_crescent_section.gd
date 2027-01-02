extends Control

const Q := UmbraCrescentQuest
const RADIUS := 47.0
const TOUCH_PX := 19.0

var page: SideCardUI
var _tracing := false
var _next := 0


func _center() -> Vector2:
	return size * 0.5 - Vector2(23, 0)


func _ready() -> void:
	custom_minimum_size = Vector2(164, 150)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	GameState.side_changed.connect(queue_redraw)


## The two arcs meet at the exact same points.
static func outline(radius: float, steps: int = 24) -> PackedVector2Array:
	var path := PackedVector2Array()
	var offset: float = radius * 0.8
	var angle := acos(offset / (2.0 * radius))
	for point: int in steps + 1:
		path.append(radius * Vector2.from_angle(lerpf(-angle, angle - TAU, float(point) / steps)))
	for point: int in range(1, steps):
		path.append(Vector2(offset, 0) + radius * Vector2.from_angle(lerpf(PI - angle, PI + angle, float(point) / steps)))
	return path


func _gui_input(event: InputEvent) -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	if row.stage != "cut" or row.found & Q.CRESCENT:
		_tracing = false
		_next = 0
		return
	var points := outline(RADIUS, 12)
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		_tracing = event.pressed and (event.position - _center()).distance_to(points[0]) <= TOUCH_PX
		_next = 0
		if not _tracing:
			queue_redraw()
			return
	elif not _tracing or not (event is InputEventMouseMotion or event is InputEventScreenDrag):
		return

	var at: Vector2 = event.position - _center()
	var target: Vector2 = points[_next % points.size()]
	if at.distance_to(target) <= TOUCH_PX:
		_next += 1
		if _next > points.size():
			_tracing = false
			_next = 0
			page._send(&"side_answer", Q.CUT if row.found & Q.TRACED else Q.TRACE)
	elif _next > 0 and at.distance_to(points[_next - 1]) > TOUCH_PX * 1.5:
		_tracing = false
		_next = 0
	accept_event()
	queue_redraw()


func _draw() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	var path := outline(RADIUS)
	draw_set_transform(_center())
	if row.stage == "weigh":
		for center: Vector2 in [Vector2(-8, 55), Vector2(68, 55)]:
			draw_line(center - Vector2(21, 0), center + Vector2(21, 0), PaperTheme.INK, 4.0, true)
			draw_rect(Rect2(center + Vector2(-10, 2), Vector2(20, 9)), PaperTheme.TEAL_INK)
	elif row.stage != "done":
		draw_rect(Rect2(-50, -52, 85, 104), PaperTheme.CREAM)
	if row.stage != "done":
		var square := Rect2(47, 9, 34, 34)
		draw_rect(square, PaperTheme.HONEY if row.found & Q.THICK else PaperTheme.CREAM)
		draw_rect(square, PaperTheme.INK if row.found & Q.SQUARE else PaperTheme.MUTED, false, 2.0)
		if row.found & Q.THICK:
			draw_line(square.end + Vector2(-34, 3), square.end + Vector2(0, 3), PaperTheme.RUST_INK, 3.0, true)
	draw_colored_polygon(path, PaperTheme.BLUE.darkened(0.29) if row.stage == "done" else PaperTheme.BLUE)
	if row.stage == "weigh" and row.found & Q.HINT and row.value < Q.estimate(false):
		var paint := PackedVector2Array()
		var fraction: float = row.value / Q.estimate(false)
		for point: Vector2 in path:
			paint.append(Vector2(point.x, lerpf(-RADIUS, point.y, fraction)))
		draw_colored_polygon(paint, PaperTheme.BLUE.darkened(0.29))
	path.append(path[0])
	draw_polyline(path, PaperTheme.INK if row.found & Q.TRACED else PaperTheme.MUTED, 2.0, true)
	if row.stage == "cut" and not row.found & Q.CRESCENT:
		var points := outline(RADIUS, 12)
		if _next > 1:
			draw_polyline(points.slice(0, _next), PaperTheme.RUST_INK, 3.0, true)
		draw_circle(points[_next % points.size()], 5.0, PaperTheme.RUST_INK, true, -1, true)
