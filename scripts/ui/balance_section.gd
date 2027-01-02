extends NearlySection
## Tobin's trolley (slice 1265): its side plate swings from a hole, gets its two lines, and then a cross is moved
## to the balance point. Later the kettles slide along the rail, and the trolley stands or falls.

const SWING_S: float = 1.6
## Pixels for one cm.
const BIG: float = 1.9
const PLATE_AT := Vector2(70, 136)

var cross := Vector2i(50, 40)
var _across: Array[Button] = []
var _found: int = -1
var _hole: int = 0
var _since: float = SWING_S


func _add_keys() -> void:
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		_key("", nudge.bind(way))
		_across.append(_buttons[-1])
		_buttons[-1].accessibility_name = {Vector2i.LEFT: "Left", Vector2i.RIGHT: "Right", Vector2i.UP: "Up", Vector2i.DOWN: "Down"}[way]
		_buttons[-1].draw.connect(_draw_arrow.bind(_buttons[-1], Vector2(way)))
	add_child(_label)


## The game's fonts have no arrows, so it is drawn on the key.
func _draw_arrow(key: Button, way: Vector2) -> void:
	var tip: Vector2 = key.size / 2 + way * 11
	var ink: Color = key.get_theme_color(&"font_color")
	key.draw_line(tip - way * 22, tip, ink, 3.5, true)
	for side: int in [-1, 1]:
		key.draw_line(tip + way, tip - way * 8 + way.orthogonal() * side * 8, ink, 3.5, true)


func _row() -> Dictionary:
	return TrolleyQuest.row_of(GameState, TrolleyQuest.ID)


func _crossing() -> bool:
	return _row().stage == "plate" and _row().found & TrolleyQuest.BOTH == TrolleyQuest.BOTH


func _range() -> Dictionary:
	if _row().stage == "load":
		return {"low": 0.0, "high": 100.0, "step": float(TrolleyQuest.tune("trolley/step")), "start": TrolleyQuest.kettles_at(_row())}
	return {"low": 0.0, "high": 100.0, "step": 1.0} if _crossing() else {}


func _caption() -> String:
	if _crossing():
		return TrolleyQuest.line("cross_at", {"x": SP811.integer(cross.x), "y": SP811.integer(cross.y)})
	return TrolleyQuest.line("kettles_at", {"n": TrolleyQuest.n(level)}) if _row().stage == "load" else ""


func value() -> float:
	return TrolleyQuest.value_of(cross) if _crossing() else level


func nudge(way: Vector2i) -> void:
	if _crossing():
		_put(cross + Vector2i(way.x, -way.y) * 2)
	else:
		move(way.x)


func _put(at: Vector2i) -> void:
	cross = at.clamp(Vector2i.ZERO, Vector2i(100, 60))
	_look()


func _drag(at: Vector2) -> void:
	if _crossing():
		_put(Vector2i(((at - PLATE_AT) * Vector2(1, -1) / BIG).round()))
	else:
		set_level((at.x - PLATE_AT.x) / BIG)


func _look() -> void:
	super()
	_label.visible = _keys.visible
	for up: int in [2, 3]:
		_across[up].visible = _crossing()
	var found: int = _row().found & TrolleyQuest.BOTH if _row().stage == "plate" else 0
	if _found >= 0 and found & ~_found and not GameSettings.reduced_effects():
		_hole = 0 if found & ~_found & 1 else 1
		_since = 0.0
	_found = found


func stops() -> Array[Control]:
	return super().filter(func(key: Control) -> bool: return key.visible)


func _process(delta: float) -> void:
	if _since < SWING_S:
		_since += delta
		_paper.queue_redraw()


func _spot(cm: Vector2) -> Vector2:
	return PLATE_AT + cm * Vector2(1, -1) * BIG


func _picture() -> void:
	if _row().stage == "plate":
		_draw_plate()
	else:
		_draw_trolley()


func _draw_plate() -> void:
	if _since < SWING_S:
		# It hangs from the hole, and its balance point comes to rest straight below.
		var down: Vector2 = (_spot(TrolleyQuest.balance()) - _spot(TrolleyQuest.hole(_hole)))
		var turn: float = PI / 2 - down.angle() + 0.5 * cos(_since * 9.0) * (1.0 - _since / SWING_S)
		var nail := Vector2(_paper.size.x / 2, 20)
		_paper.draw_set_transform(nail - _spot(TrolleyQuest.hole(_hole)).rotated(turn) * 0.72, turn, Vector2.ONE * 0.72)
		_sheet_of_wood()
		_paper.draw_set_transform(Vector2.ZERO)
		_bar(nail, nail + Vector2(0, 104), P.TEAL_DARK, 2)
		_paper.draw_circle(nail + Vector2(0, 108), 7, P.TEAL_DARK, true, -1, true)
		_paper.draw_circle(nail, 5, P.INK, true, -1, true)
		return
	_sheet_of_wood()
	for nth: int in 2:
		if _found & (1 << nth):
			_line_from(nth)
	if _crossing():
		for way: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			_bar(_spot(cross) - way * 9, _spot(cross) + way * 9, P.CREAM, 7)
			_bar(_spot(cross) - way * 9, _spot(cross) + way * 9, P.CORAL.darkened(0.15), 4)


func _sheet_of_wood() -> void:
	var outline := PackedVector2Array()
	for at: Vector2 in TrolleyQuest.corners():
		outline.append(_spot(at))
	_paper.draw_colored_polygon(outline, P.WOOD.lightened(0.25))
	outline.append(outline[0])
	_paper.draw_polyline(outline, P.WOOD_DARK, 4, true)
	for nth: int in 2:
		_paper.draw_circle(_spot(TrolleyQuest.hole(nth)), 5, P.WOOD_DARK, true, -1, true)
		_paper.draw_circle(_spot(TrolleyQuest.hole(nth)), 2.5, P.PAPER, true, -1, true)


## The line that the string showed: from the hole through the balance point to the edge of the plate.
func _line_from(nth: int) -> void:
	var hole: Vector2 = TrolleyQuest.hole(nth)
	var ends: Array[PackedVector2Array] = Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([hole, hole + (TrolleyQuest.balance() - hole).normalized() * 200]), TrolleyQuest.corners())
	for part: PackedVector2Array in ends:
		_paper.draw_line(_spot(part[0]), _spot(part[-1]), P.TEAL_DARK, 2.5, true)


func _draw_trolley() -> void:
	var row: Dictionary = _row()
	var at: float = level if row.stage == "load" else TrolleyQuest.kettles_at(row)
	var ground: float = 128.0
	var wheel := Vector2(PLATE_AT.x + float(TrolleyQuest.tune("trolley/wheels")) * BIG, ground - 15)
	_paper.draw_line(Vector2(10, ground), Vector2(_paper.size.x - 10, ground), P.WOOD_DARK, 3, true)
	var fell: int = -1 if row.stage in ["", "plate"] else 0
	if row.stage == "load" and row.found & TrolleyQuest.HINT and is_equal_approx(row.value, level):
		fell = TrolleyQuest.falls(level)
	_paper.draw_set_transform(wheel, fell * 0.27)
	var put := func(x: float, y: float) -> Vector2: return Vector2(x - float(TrolleyQuest.tune("trolley/wheels")), -y) * Vector2(BIG, BIG * 0.6)
	var outline := PackedVector2Array()
	for corner: Vector2 in TrolleyQuest.corners():
		outline.append(put.call(corner.x, corner.y + 4))
	_paper.draw_colored_polygon(outline, P.TEAL)
	outline.append(outline[0])
	_paper.draw_polyline(outline, P.TEAL_DARK, 4, true)
	_bar(put.call(94, 24), put.call(94, 64), P.TEAL_DARK, 5)
	_bar(put.call(0, 65), put.call(100, 65), P.WOOD_DARK, 5)
	var kettle: Vector2 = put.call(clampf(at, 4, 96), 66)
	for side: float in [-9.0, 9.0]:
		_paper.draw_circle(kettle + Vector2(side, -9), 9, P.CORAL, true, -1, true)
		_paper.draw_circle(kettle + Vector2(side, -19), 2.5, P.WOOD_DARK, true, -1, true)
	_paper.draw_arc(kettle + Vector2(0, -12), 17, -2.5, -0.64, 12, P.WOOD_DARK, 3, true)
	_wheel(Vector2.ZERO, 15, P.WOOD_DARK)
	_paper.draw_set_transform(Vector2.ZERO)
	_write(Vector2(wheel.x, 145), TrolleyQuest.line("wheels_mark"), PaperTheme.RUST_INK, 15)
