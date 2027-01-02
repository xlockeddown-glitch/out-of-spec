extends FieldSection
## The snail's trail of "How Far the Snail Went" (slice 1264) from above. Pins go in where the marker is, or
## wherever the trail is touched, and the thread runs straight from pin to pin.
const Q := preload("res://scripts/quest/snail_trail_quest.gd")
const SCALE := 121.0
const FLOOR := FieldDayPaint.FLOOR
const SILVER := FieldDayPaint.SILVER
## The marker's speed along the trail in meters a second, and its first step.
const SPEED := 0.55
const NUDGE := 0.03

var path := PackedVector2Array()
var far: float = 0.0
## How far along the trail each pin is, in meters, from the left to the right.
var pins: Array[float] = []
var _long: float = 1.0
var _way: int = 0
var _sent: bool = false
var _made_for: String = ""
var _clock: float = 0.0
var _move: Array[Button] = []


func quest() -> String:
	return Q.ID


func _make_keys() -> void:
	for way: int in [-1, 1]:
		var button := add_key(Q.line("back" if way < 0 else "farther"), Callable())
		button.button_down.connect(_go.bind(way))
		button.button_up.connect(hold.bind(false))
		_move.append(button)
	add_key(Q.line("pin"), _pin_here)
	add_key(Q.line("clear"), _clear)
	GameClock.day_started.connect(_changed.unbind(1))
	GameClock.guest_time_shown.connect(_changed)


func hold_key() -> Button:
	for button: Button in _move:
		if button.visible and button.has_focus():
			return button
	return null


func hold(on: bool) -> void:
	super(on)
	_way = 0
	if on:
		_go(-1 if _move[0].has_focus() else 1)


func _go(way: int) -> void:
	_holding = true
	_way = way
	far = clampf(far + way * NUDGE, 0.0, _long)


func _working() -> bool:
	return row().stage in ["asked", "chosen"]


func has_keypad() -> bool:
	return row().stage == "speed"


func _changed() -> void:
	for button: Button in _buttons:
		button.visible = _working()
	# Four keys need a wider row.
	_paper.custom_minimum_size.x = 440.0 if _working() else ROOM.x
	# A new trail every night.
	var wanted: String = "%s %s %d" % [row().stage == "chosen", GameState.world_seed, FieldDay.today() if row().stage == "chosen" else 0]
	if wanted != _made_for:
		_made_for = wanted
		path = Q.trail(GameState, row())
		_long = Q.length(path)
		far = 0.0
		pins.clear()
		_sent = false
	super()


func thread() -> PackedVector2Array:
	var out := PackedVector2Array([path[0]])
	for at: float in pins:
		out.append(Q.point_at(path, at))
	out.append(path[-1])
	return out


func thread_cm() -> int:
	return roundi(Q.length(thread()) * 100.0)


func _not_taken() -> void:
	_sent = false


func _clear() -> void:
	if not _sent or row().stage == "chosen":
		pins.clear()
		_sent = false
		_paper.queue_redraw()


func _pin_here() -> void:
	_pin(far)


func _pin(at: float) -> void:
	if _sent or pins.size() >= Q.tune().pins_all or at < 0.02 or at > _long - 0.02:
		return
	for other: float in pins:
		if absf(other - at) < 0.02:
			return
	pins.append(at)
	pins.sort()
	_paper.queue_redraw()
	if thread_cm() >= Q.enough_cm(GameState, row()):
		_sent = true
		send(Q.result(row().stage, pins.size(), mini(thread_cm(), Q.long_cm(GameState, row()))))


func _on_paper(event: InputEvent) -> void:
	if not _working() or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	_paper.accept_event()
	var best: float = -1.0
	var near: float = 26.0
	for i: int in 241:
		var at: float = _long * i / 240.0
		var gap: float = _at(Q.point_at(path, at)).distance_to(event.position)
		if gap < near:
			near = gap
			best = at
	if best >= 0.0:
		far = best
		_pin(best)


func tick(delta: float) -> void:
	_clock += delta
	if _way != 0 and _working():
		far = clampf(far + _way * SPEED * delta, 0.0, _long)
	_paper.queue_redraw()


# --- Drawing ----------------------------------------------------------------------------

func _at(point: Vector2) -> Vector2:
	return Vector2(_paper.size.x * 0.5 - 146 + point.x * SCALE, 88 - point.y * SCALE)


func _draw_paper() -> void:
	var garden: bool = row().stage == "chosen"
	sheet(FieldDayPaint.GARDEN if garden else FLOOR)
	if garden:
		for i: int in 12:
			var at := Vector2(20 + i * 38, 38 + (i * 53) % 110)
			for leaf: int in 3:
				oval(at + Vector2(-5 + leaf * 5, -absf(leaf - 1) * -2), Vector2(3, 7), FieldDayPaint.LEAF, -0.5 + leaf * 0.5)
	else:
		for i: int in range(1, 8):
			_paper.draw_line(Vector2(i * 57, 2), Vector2(i * 57, _paper.size.y - 2), FLOOR.darkened(0.08), 2)
	if row().stage in ["end", "told"]:
		_draw_box()
		return
	var shown := PackedVector2Array()
	for point: Vector2 in path:
		shown.append(_at(point))
	_paper.draw_polyline(shown, Color(DUST_DARK, 0.5), 11, true)
	_paper.draw_polyline(shown, SILVER, 7, true)
	_jar(shown[0])
	snail(shown[-1] + Vector2(-4, 10), 34, 0.0)
	if not _working():
		_paper.draw_dashed_line(shown[0], shown[-1], BLUE.darkened(0.2), 3, 9)
		return
	var line_to := PackedVector2Array()
	for point: Vector2 in thread():
		line_to.append(_at(point))
	_paper.draw_polyline(line_to, PaperTheme.RUST_INK, 2.5, true)
	for i: int in range(1, line_to.size() - 1):
		dot(line_to[i], 5.5, DARK)
		dot(line_to[i] - Vector2(1, 1), 4, GOLD)
	if not _sent:
		var at: Vector2 = _at(Q.point_at(path, far))
		_paper.draw_arc(at, 11 + sin(_clock * 5.0), 0, TAU, 24, TEAL.darkened(0.25), 3, true)
	write(Vector2(8, 24), Q.line("thread_now", {"m": SP811.number(thread_cm() / 100.0, 2)}), INK, 18, 160, HORIZONTAL_ALIGNMENT_LEFT)
	write(Vector2(_paper.size.x - 118, 24), Q.line("pins_now", {"n": FieldDay.n(pins.size())}), INK, 18, 108, HORIZONTAL_ALIGNMENT_RIGHT)


func _jar(at: Vector2) -> void:
	oval(at + Vector2(-6, 0), Vector2(12, 14), Color(BLUE.lightened(0.5), 0.9))
	oval(at + Vector2(-6, 0), Vector2(8, 10), Color(BLUE.lightened(0.75), 0.9))


func _draw_box() -> void:
	var told: bool = row().stage == "told"
	dust(128)
	# The water tank, with the end of the trail going in behind it.
	box(Rect2(20, 22, 104, 118), TEAL.darkened(0.2), 26)
	box(Rect2(27, 28, 78, 104), TEAL, 22)
	box(Rect2(36, 36, 12, 74), TEAL.lightened(0.35), 6)
	var way := PackedVector2Array()
	for i: int in 20:
		way.append(Vector2(330 - i * 11, 146 + sin(i * 0.8) * 5))
	_paper.draw_polyline(way, SILVER, 6, true)
	if not told:
		write(Vector2(136, 84), "?", PaperTheme.RUST_INK, 44, 60)
		return
	box(Rect2(152, 86, 134, 58), DARK, 9)
	box(Rect2(157, 91, 124, 48), WOOD, 6)
	box(Rect2(146, 74, 62, 14), WOOD.darkened(0.15), 6, -0.5)
	for i: int in 7:
		oval(Vector2(170 + i * 16, 88), Vector2(12, 8), [CREAM, TERRACOTTA, GOLD, TEAL][i % 4])
	snail(Vector2(226, 86), 46, 0.0, 0.0)
	for i: int in 3:
		write(Vector2(238 + i * 15, 54 - i * 10), "z", INK, 15 + i * 4, 20)
	# The tiny painted snail on the front.
	snail(Vector2(219, 130), 28, 0.0, 1.0, GOLD)
