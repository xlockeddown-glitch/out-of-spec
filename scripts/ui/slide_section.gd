extends FieldSection
## The board and the slide of "Nobody Slides" (slice 1264). Two keys tilt the board; whatever lies on it starts
## to slide when the board is steep enough. Later the same two keys set the slide, and a ride is shown in the
## time that it really takes.
const Q := preload("res://scripts/quest/slide_quest.gd")
const HINGE := Vector2(92, 136)
const BOARD := 122.0
const RAMP := 128.0
const TILT := 3.0
const STONE_TILT := 15.0
const SLIDE_OFF_S := 0.8
const SIT_S := 1.6

var angle: float = 0.0
## The angle that is drawn, which follows `angle`.
var _drawn_at: float = 0.0
## Seconds since the thing on the board let go, or -1.
var _off: float = -1.0
var _sent: bool = false
## The ride on the slide: the seat, how long ago it began (-1 for none) and how long it takes (0 for never).
var _seat: String = ""
var _ride: float = -1.0
var _takes: float = 0.0
var _slope: float = 20.0
var _seen: Dictionary = {}


func quest() -> String:
	return Q.ID


func _make_keys() -> void:
	add_key(Q.line("less"), _turn.bind(-1))
	add_key(Q.line("more"), _turn.bind(1))


func _changed() -> void:
	var now := row()
	for button: Button in _buttons:
		button.visible = now.stage in ["asked", "seats", "snail", "chosen"]
	if _seen.is_empty() or now.stage != _seen.stage or now.found != _seen.found or now.value != _seen.value:
		if Q.on_board(now) != "":
			_not_taken()
		if not _seen.is_empty():
			_see_ride(now)
		if now.stage != "snail":
			_slope = Q.slope(now)
	_seen = now.duplicate()
	super()


## The board is flat again, for the next try.
func _not_taken() -> void:
	angle = 0.0
	_off = -1.0
	_sent = false


## A seat has just been tried, by this player or by the other one.
func _see_ride(now: Dictionary) -> void:
	if _seen.stage == "ride" and now.stage == "snail":
		_sit("tray")
	elif now.stage == "ride" and _seen.stage == "ride":
		for seat: int in Q.SEATS.size():
			if (now.found & ~int(_seen.found)) & (1 << seat):
				_sit(Q.SEATS[seat])
	elif now.stage == "chosen" and Q.seat_of(now) != "":
		_slope = Q.slope(now)
		_sit(Q.seat_of(now))
	else:
		_ride = -1.0


func _sit(seat: String) -> void:
	_seat = seat
	_ride = 0.0
	_takes = Q.ride_s(_slope, seat)


## Whether the slide is in the picture, and not the board.
func _at_slide() -> bool:
	return row().stage in ["", "ride", "chosen"] or _ride >= 0.0


func _turn(way: int) -> void:
	if row().stage == "chosen":
		if _outbox.is_empty():
			send(Q.STEEPER if way > 0 else Q.LOWER)
	elif _off < 0.0 and not _sent and _ride < 0.0:
		angle = clampf(angle + way * (STONE_TILT if row().stage == "snail" else TILT), 0.0, 90.0)


func tick(delta: float) -> void:
	_drawn_at = move_toward(_drawn_at, angle, delta * 60.0)
	if _ride >= 0.0:
		_ride += delta
		if _ride > (_takes + 0.9 if _takes > 0.0 else SIT_S) and row().stage != "chosen":
			_ride = -1.0
	var thing: String = Q.on_board(row())
	if thing != "" and not _sent and _ride < 0.0:
		if _off < 0.0 and minf(_drawn_at, angle) >= minf(Q.lets_go(thing), 90.0):
			_off = 0.0
		elif _off >= 0.0:
			_off += delta
			if _off >= SLIDE_OFF_S + 0.3:
				_sent = true
				match row().stage:
					"asked": send(Q.FULL if row().found else Q.EMPTY)
					"seats": send(Q.SLID - row().found)
					_: send(Q.STONE)
	_paper.queue_redraw()


# --- Drawing ----------------------------------------------------------------------------

func _draw_paper() -> void:
	sheet()
	dust(136)
	if _at_slide():
		_draw_slide()
	else:
		_draw_board()


func _along(from: Vector2, deg: float, far: float, above: float = 0.0) -> Vector2:
	return from + Vector2(far, -above).rotated(-deg_to_rad(deg))


func _draw_board() -> void:
	var told: bool = row().stage == "told"
	var deg: float = 90.0 if told else _drawn_at
	var thing: String = "stone" if told else Q.on_board(row())
	# A quarter of a circle with a mark every ten degrees.
	for i: int in 10:
		var way := Vector2.from_angle(-deg_to_rad(i * 10))
		_paper.draw_line(HINGE + way * 66, HINGE + way * (78 if i % 3 == 0 else 72), DUST_DARK, 2.5, true)
	_paper.draw_arc(HINGE, 66, -PI / 2, 0, 24, DUST_DARK, 2, true)
	var fan := PackedVector2Array([HINGE])
	for i: int in 13:
		fan.append(HINGE + Vector2.from_angle(-deg_to_rad(deg) * i / 12.0) * 50)
	if deg > 1.0:
		_paper.draw_colored_polygon(fan, Color(GOLD, 0.55))
	line(HINGE, _along(HINGE, deg, BOARD), DARK, 11)
	line(HINGE, _along(HINGE, deg, BOARD), WOOD, 7)
	dot(HINGE, 9, DARK)
	dot(HINGE, 4, GOLD)
	var far: float = BOARD - 26
	if _off >= 0.0 and thing != "stone":
		far = lerpf(far, -26, pow(minf(_off / SLIDE_OFF_S, 1.0), 2.0))
	var at: Vector2 = _along(HINGE, deg, far, 5)
	if far < 0.0:
		at = Vector2(HINGE.x + far, 137)
		deg = 0.0
	_thing(thing, at, deg)
	write(Vector2(218, 40), Q.line("degrees", {"deg": FieldDay.n(roundi(_drawn_at) if not told else 90)}), INK, 20, 116)
	# Tamsin keeps an eye on the board.
	person(Vector2(282, 142), 0, BLUE, -1.0, 0.05)


func _thing(what: String, at: Vector2, deg: float) -> void:
	var turn: float = -deg_to_rad(deg)
	var up := Vector2(0, -1).rotated(turn)
	match what:
		"empty", "full":
			if what == "full":
				for i: int in 5:
					dot(at + Vector2(-13 + i * 6.5, 0).rotated(turn) + up * (29 + (i % 2) * 4), 6, FieldDayPaint.LEAF)
			box(Rect2(at + up * 14 - Vector2(19, 14), Vector2(38, 28)), DARK, 7, turn)
			for i: int in 2:
				box(Rect2(at + up * (8 + i * 12) - Vector2(16, 4.5), Vector2(32, 9)), WOOD.lightened(0.12), 4, turn)
		"tray":
			box(Rect2(at + up * 4 - Vector2(22, 4), Vector2(44, 8)), TEAL.darkened(0.2), 4, turn)
			for side: float in [-1.0, 1.0]:
				dot(at + Vector2(side * 21, 0).rotated(turn) + up * 7, 4.5, TEAL)
		"blanket":
			for i: int in 3:
				box(Rect2(at + up * (4 + i * 6) - Vector2(21 - i, 4), Vector2(42 - i * 2, 8)), [TERRACOTTA, CREAM, TERRACOTTA][i], 4, turn)
		"mat":
			box(Rect2(at + up * 3.5 - Vector2(23, 3.5), Vector2(46, 7)), FieldDayPaint.RUBBER, 3, turn)
			for i: int in 6:
				dot(at + Vector2(-17 + i * 7, 0).rotated(turn) + up * 7, 2.5, FieldDayPaint.RUBBER_LIGHT)
		"stone":
			if row().stage == "told":
				snail(at, 40, turn)
			else:
				oval(at + up * 9, Vector2(13, 11), FieldDayPaint.STONE, turn)
				oval(at + up * 12 + Vector2(-3, 0).rotated(turn), Vector2(6, 3.5), FieldDayPaint.STONE_LIGHT, turn)


func _draw_slide() -> void:
	var foot := Vector2(104, 134)
	var top: Vector2 = _along(foot, _slope, RAMP)
	# A ladder at the back, and the chute with its soft edge.
	for side: float in [0.0, 18.0]:
		line(Vector2(top.x + side, top.y + 2), Vector2(top.x + side + 4, 141), DARK, 5)
	for i: int in range(1, int((138 - top.y) / 14)):
		line(Vector2(top.x + 2, top.y + i * 14), Vector2(top.x + 20, top.y + i * 14), WOOD, 4)
	line(top, top + Vector2(20, 0), DARK, 8)
	line(foot, top, GOLD.darkened(0.25), 15)
	line(foot, top, GOLD, 9)
	_landing(Vector2(62, 138))
	var far: float = RAMP - 8
	var deg: float = _slope
	if _ride >= 0.0 and _takes > 0.0:
		far = lerpf(far, 0.0, pow(minf(_ride / _takes, 1.0), 2.0))
	var at: Vector2 = _along(foot, _slope, far, 7)
	var hop: float = 0.0
	if _ride >= 0.0 and _takes > 0.0 and _ride > _takes:
		hop = minf((_ride - _takes) / 0.35, 1.0)
		at = at.lerp(Vector2(64, 126), hop) - Vector2(0, sin(hop * PI) * 10)
		deg = lerpf(_slope, 0.0, hop)
	var seat: String = _seat if _ride >= 0.0 else "blanket" if row().stage in ["", "ride"] else ""
	if seat != "":
		_thing(seat, at + Vector2(0, 2), deg)
	person(at - Vector2(0, 6).rotated(-deg_to_rad(deg)), 1, TERRACOTTA if row().stage != "chosen" else TEAL, -1.0, -deg_to_rad(deg) * 0.6, true, 0.8)
	write(Vector2(8, 32), Q.line("degrees", {"deg": FieldDay.n(roundi(_slope))}), INK, 20, 120)


func _landing(at: Vector2) -> void:
	match row().pick:
		"sheets":
			for i: int in 5:
				oval(at + Vector2(-32 + i * 15, -5 - (i % 2) * 4), Vector2(13, 11), CREAM if i % 2 else TERRACOTTA)
		"straw":
			for i: int in 9:
				var x: float = -36 + i * 9
				oval(at + Vector2(x, -4 - sin(i * 0.38) * 8), Vector2(11, 8), FieldDayPaint.STRAW if i % 2 else FieldDayPaint.STRAW_DARK, 0.5 - i * 0.12)
		"cushions":
			for i: int in 4:
				box(Rect2(at + Vector2(-38 + i * 18, -15 + (i % 2) * 4), Vector2(26, 15)), [BLUE, CREAM, TEAL, TERRACOTTA][i], 7, 0.12 - 0.09 * i)
