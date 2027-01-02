extends "res://scripts/ui/lake_job_section.gd"
## Hester's tent from the inside, the blankets over its opening and her light meter.

const Q := preload("res://scripts/quest/umbra_blanket_quest.gd")
const STACK := Rect2(-118, 30, 58, 50)
const OPENING := Rect2(-54, -76, 112, 156)
const METER := Vector2(88, 42)

var _dragging := false
var _drag_at := Vector2.ZERO


func _hanging(row: Dictionary) -> bool:
	return row.stage in ["hang", "test"]


func _gui_input(event: InputEvent) -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	if not _hanging(row):
		_dragging = false
		return
	var at: Vector2
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		at = event.position - size * 0.5
		if event.pressed:
			_dragging = STACK.has_point(at)
			_drag_at = at
		elif _dragging:
			_dragging = false
			if OPENING.has_point(at):
				page._send(&"side_answer", Q.HANG + (row.found & Q.COUNT))
		else:
			return
	elif _dragging and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		_drag_at = event.position - size * 0.5
	else:
		return
	accept_event()
	queue_redraw()


## The arch of the opening, `less` in from the hoop.
static func _arch(less: float, low := 78.0) -> PackedVector2Array:
	var path := PackedVector2Array([Vector2(-52 + less, low)])
	for i: int in 21:
		path.append(Vector2(2, -4) + Vector2.from_angle(PI + PI * i / 20.0) * Vector2(54 - less, 70 - less))
	path.append(Vector2(56 - less, low))
	return path


static func cloth_color(layer: int) -> Color:
	return LakeJobProps.QUILT[layer % LakeJobProps.QUILT.size()]


func _draw() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	var count: int = row.found & Q.COUNT
	var sealed: bool = row.stage == "done"
	var open: bool = sealed and bool(row.found & Q.OPEN)
	draw_set_transform(size * 0.5)
	_oval(Vector2(0, 80), Vector2(114, 10), SHADE, 0.0)
	# The canvas shows round the hoop.
	_shape(_arch(-20, 80), UmbraLedgeArt.CREAM)
	_shape(_arch(0), FLAME.lerp(UmbraLedgeArt.NIGHT, 0.0 if open else clampf(count / 7.0, 0, 1)))
	if count == 0 or open:
		for i: int in 5:
			draw_line(Vector2(2, 20) + Vector2.from_angle(PI * (1.1 + i * 0.2)) * 26, Vector2(2, 20) + Vector2.from_angle(PI * (1.1 + i * 0.2)) * 42, Color.WHITE, 4.0, true)
		draw_circle(Vector2(2, 20), 18, Color.WHITE, true, -1, true)
	if open:
		_slab(Rect2(-40, -66, 84, 22), cloth_color(count - 1), 11)
		for x: float in [-20.0, 24.0]:
			_slab(Rect2(x - 3, -70, 7, 30), PAPER, 3)
	elif count > 0:
		_quilt(count, sealed)
	var hoop := _arch(0, 80)
	draw_polyline(hoop, PaperTheme.INK, 12.0, true)
	draw_polyline(hoop, UmbraLedgeArt.CLAY, 8.0, true)
	if count > 0 and not open:
		for i: int in 5:
			_peg(Vector2(2, -4) + Vector2.from_angle(PI * (1.18 + i * 0.16)) * Vector2(54, 70), PI * (1.18 + i * 0.16))
	if sealed and not open:
		_peg(Vector2(56, -18), 0.0)
		_peg(Vector2(56, 2), 0.0)
	_meter(Q.reading(count, sealed) if not open else float(Q.tune(Q.ID, "bare")))
	if _hanging(row):
		_stack(Vector2(STACK.get_center()) if not _dragging else _drag_at)


func _quilt(count: int, sealed: bool) -> void:
	# Each blanket under the top one shows as a strip at the hem.
	for layer: int in count:
		var low: float = 78.0 - layer * 4.0
		var cloth := _arch(1, low)
		if not sealed:  # The edge by the pole does not reach it.
			for i: int in cloth.size():
				if cloth[i].x > 46 and cloth[i].y > -40:
					cloth[i].x = 49
		_shape(cloth, cloth_color(layer), 1.5)
	var top: Color = cloth_color(count - 1)
	for patch: Array in [[Vector2(-28, -18), 0], [Vector2(20, -34), 1], [Vector2(-14, 24), 2], [Vector2(30, 14), 3]]:
		_slab(Rect2(patch[0] - Vector2(13, 12), Vector2(26, 24)), LakeJobProps.PATCHES[patch[1]], 6, 0)
		draw_arc(patch[0], 7, PI * 0.5, PI * 1.5, 12, top.lightened(0.5), 3.0, true)
	if not sealed:
		var light: float = 0.9 if GameState.side_state[Q.ID].found & Q.GAP else 0.45
		draw_line(Vector2(51, -36), Vector2(51, 76), Color(FLAME, light), 5.0, true)
		if light > 0.5:
			for y: float in [-34.0, -18.0, -2.0]:
				draw_line(Vector2(60, y), Vector2(74, y - 5), FLAME.darkened(0.12), 4.0, true)


func _peg(at: Vector2, turn: float) -> void:
	var along := Vector2.from_angle(turn)
	draw_line(at - along * 9, at + along * 9, PaperTheme.INK, 10.0, true)
	draw_line(at - along * 8, at + along * 8, CARD, 6.5, true)


func _meter(light: float) -> void:
	_slab(Rect2(METER - Vector2(29, 32), Vector2(58, 64)), PaperTheme.LILAC.darkened(0.12), 14)
	_oval(METER + Vector2(0, -12), Vector2(21, 15), FLAME.lerp(UmbraLedgeArt.NIGHT, 1.0 - clampf(log(light + 1.0) / 5.1, 0.0, 1.0)))
	_slab(Rect2(METER + Vector2(-23, 7), Vector2(46, 21)), PAPER, 6)
	_text(METER + Vector2(0, 18), SP811.number(light, 1 if light < 3 else 0))


func _stack(at: Vector2) -> void:
	for i: int in 3 if not _dragging else 1:
		_slab(Rect2(at + Vector2(-27, 8 - i * 14), Vector2(54, 15)), cloth_color(i + 2), 7)
		_slab(Rect2(at + Vector2(-5, 8 - i * 14), Vector2(10, 15)), LakeJobProps.PATCHES[i], 3, 0)
