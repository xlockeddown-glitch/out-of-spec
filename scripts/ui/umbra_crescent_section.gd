extends "res://scripts/ui/lake_job_section.gd"
## Imogen's two sheets of card, the scales and the painted sheet. The crescent and the square are at one scale.

const Q := preload("res://scripts/quest/umbra_crescent_quest.gd")
const RADIUS := 47.0
const TOUCH_PX := 19.0
const MID := Vector2(-46, 0)
static var BLUE: Color = (PaperTheme.BLUE * PaperTheme.BLUE * PaperTheme.BLUE).darkened(0.18)

var _tracing := false
var _next := 0


func _center() -> Vector2:
	return size * 0.5 + MID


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


static func area_of(path: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in path.size():
		sum += path[i].cross(path[(i + 1) % path.size()])
	return absf(sum) * 0.5


## A square that fits the crescent as often as the right weights say.
static func square_side(radius: float) -> float:
	return sqrt(area_of(outline(radius)) * Q.square_area() / Q.estimate(false))


## The top of the crescent, as much as `part` of its area.
static func painted(radius: float, part: float) -> PackedVector2Array:
	var whole := outline(radius)
	var low: float = -radius
	var high: float = radius
	var done := PackedVector2Array()
	for i: int in 14:
		var level: float = (low + high) * 0.5
		var cut: Array = Geometry2D.intersect_polygons(whole, PackedVector2Array([Vector2(-radius * 2, -radius * 2), Vector2(radius * 2, -radius * 2),
			Vector2(radius * 2, level), Vector2(-radius * 2, level)]))
		var sum: float = 0.0
		for piece: PackedVector2Array in cut:
			sum += area_of(piece)
		if sum > part * area_of(whole):
			high = level
		else:
			low = level
			done = cut[0] if cut.size() == 1 else done
	return done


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
	draw_set_transform(size * 0.5)
	match str(row.stage):
		"weigh": _scales(row)
		"done": _hung_sheet(1.0)
		_: _cards(row)


func _moved(path: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * path


func _cards(row: Dictionary) -> void:
	var found: int = row.found
	_slab(Rect2(-112, -74, 120, 152), SHADE, 10, 0)
	_slab(Rect2(-114, -78, 120, 152), PAPER, 10)
	var path := _moved(outline(RADIUS), MID)
	if found & Q.CRESCENT:
		_shape(path, UmbraLedgeArt.BARK.lightened(0.45), 0.0)
		_shape(_moved(path, Vector2(7, -7)), Color.WHITE)
	else:
		draw_colored_polygon(path, Color(BLUE, 0.28))
		path.append(path[0])
		if found & Q.TRACED:
			draw_polyline(path, PaperTheme.INK, 2.5, true)
		else:
			for i: int in range(0, path.size() - 1, 2):
				draw_line(path[i], path[i + 1], PaperTheme.MUTED, 2.5, true)
	# The thin card above, the thick one below with its edge showing.
	for thick: bool in [false, true]:
		var at := Vector2(20, -78 if not thick else 4)
		if thick:
			_slab(Rect2(at + Vector2(0, 9), Vector2(94, 66)), CARD.darkened(0.28), 10)
		else:
			_slab(Rect2(at + Vector2(2, 4), Vector2(94, 66)), SHADE, 10, 0)
		_slab(Rect2(at, Vector2(94, 66)), CARD if thick else PAPER, 10)
		var side: float = square_side(RADIUS)
		var square := Rect2(at + Vector2(47 - side * 0.5, 9), Vector2.ONE * side)
		if found & Q.SQUARE and bool(found & Q.THICK) == thick:
			_slab(square, UmbraLedgeArt.BARK.lightened(0.45), 1, 0)
			_slab(Rect2(square.position + Vector2(9, -7), square.size), CARD.lightened(0.15) if thick else Color.WHITE, 2)
		elif not found & Q.SQUARE:
			var corners: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
			for i: int in 4:
				draw_dashed_line(square.position + corners[i] * side, square.position + corners[(i + 1) % 4] * side, PaperTheme.MUTED, 2.0, 4.0)
		_text(at + Vector2(47, 51), Q.line("thick" if thick else "thin"))
	if row.stage == "cut" and not found & Q.CRESCENT:
		var points := _moved(outline(RADIUS, 12), MID)
		if _next > 1:
			draw_polyline(points.slice(0, _next), PaperTheme.RUST_INK, 4.0, true)
		draw_circle(points[_next % points.size()], 7.0, Color.WHITE, true, -1, true)
		draw_circle(points[_next % points.size()], 5.0, PaperTheme.RUST_INK, true, -1, true)


func _scales(row: Dictionary) -> void:
	var thick: bool = bool(row.found & Q.THICK)
	if row.found & Q.HINT:
		_hung_sheet(minf(row.value / Q.estimate(false), 1.0))
		return
	const LITTLE := 38.0
	for right: bool in [false, true]:
		var at := Vector2(58 if right else -58, 46)
		_oval(at + Vector2(0, 30), Vector2(50, 8), SHADE, 0.0)
		_slab(Rect2(at + Vector2(-42, -8), Vector2(84, 38)), PaperTheme.MINT.darkened(0.12) if right else PaperTheme.PEACH, 13)
		_slab(Rect2(at + Vector2(-30, 1), Vector2(60, 22)), PAPER, 7)
		_text(at + Vector2(0, 12), SP811.number(Q.square_mass(thick) if right else float(Q.tune(Q.ID, "crescent_g")), 1) + " g")
		_oval(at + Vector2(0, -12), Vector2(50, 9), BRASS)
		if right:
			var side: float = square_side(LITTLE)
			if thick:
				_slab(Rect2(at + Vector2(-side * 0.5, -16 - side), Vector2(side, side + 5)), CARD.darkened(0.28), 3)
			_slab(Rect2(at + Vector2(-side * 0.5, -16 - side), Vector2(side, side)), CARD if thick else Color.WHITE, 2)
		else:
			_shape(_moved(outline(LITTLE), at + Vector2(4, -53)), Color.WHITE)


## The tent sheet on its line, with as much of the crescent as the paint reached.
func _hung_sheet(part: float) -> void:
	_bend(Vector2(-116, -72), Vector2(0, -56), Vector2(116, -72), CARD.darkened(0.3), 4.0)
	var cloth := PackedVector2Array()
	for i: int in 17:
		cloth.append(Vector2(-88 + i * 11, -66 + 4 * sin(PI * i / 16.0)))
	for i: int in 17:
		cloth.append(Vector2(90 - i * 11.25, 72 + 4 * sin(i * 1.1)))
	_shape(cloth, UmbraLedgeArt.CREAM)
	var at := Vector2(-14, 4)
	var path := _moved(outline(52), at)
	_shape(path, PAPER, 0.0)
	var paint := painted(52, part) if part < 1.0 else outline(52)
	if paint.size() > 2:
		_shape(_moved(paint, at), BLUE, 0.0)
	path.append(path[0])
	draw_polyline(path, PaperTheme.INK, 2.5, true)
	for x: float in [-66.0, 66.0]:
		draw_line(Vector2(x, -74), Vector2(x, -54), PaperTheme.INK, 9.0, true)
		draw_line(Vector2(x, -73), Vector2(x, -55), CARD, 6.0, true)
