extends FieldSection
## The stick of "Catch the Stick" (slice 1264). It falls as fast as it really would on Mars. The same key says
## that the player is ready and catches it. In the second part the keys move the last mark and test it.
const Q := preload("res://scripts/quest/catch_stick_quest.gd")
## One centimeter of the stick on the paper, and the height of the catching hand.
const CM := 1.75
const HAND_Y := 122.0
const STICK_X := 120.0
const TEST_SLOWER := 3.0
## The catch is looked at for this long before anybody writes it down.
const LOOK_S := 0.8

enum {IDLE, WAITING, FALLING, CAUGHT, EARLY, MISSED, TESTING}
var state: int = IDLE
## Seconds left to wait, or seconds since the stick was let go.
var time: float = 0.0
var mark: int = 0
var _caught_at: float = 0.0
var _dice := RandomNumberGenerator.new()
var _stage: String = "?"
var _phase: int = -1
var _big: Button
var _marks: Array[Button] = []
var _way: int = 0
var _creep: float = 0.0
var _dragging: bool = false
## A press before the friend let go, or too soon after it: this drop can't be caught any more.
var _lost: bool = false


func quest() -> String:
	return Q.ID


func _make_keys() -> void:
	_dice.seed = hash("%d:stick:%d" % [GameState.world_seed, Time.get_ticks_usec()])
	_big = add_key(Q.line("drop"), _press)
	# Catching has to count from the moment the key goes down.
	_big.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	for way: int in [-1, 1]:
		var button := add_key(Q.line("down" if way < 0 else "up"), Callable())
		button.button_down.connect(_shift.bind(way))
		button.button_up.connect(hold.bind(false))
		_marks.append(button)
	_marks.append(add_key(Q.line("test"), _test))
	mark = Q.tune().mark_start


func hold_key() -> Button:
	for button: Button in _marks.slice(0, 2):
		if button.visible and button.has_focus():
			return button
	return null


func hold(on: bool) -> void:
	super(on)
	_way = 0
	if on:
		_shift(-1 if _marks[0].has_focus() else 1)


func _shift(way: int) -> void:
	_holding = true
	_way = way
	_creep = -0.35
	_set_mark(mark + way)


func _set_mark(cm: int) -> void:
	if state != TESTING:
		mark = clampi(cm, 1, Q.stick_cm() - 1)


func _mine() -> bool:
	return row().by == GameState.local_player_id


func _changed() -> void:
	var now: int = Q.phase_now(GameState, row())
	# A stick that this player still had from an earlier visit goes back on the board.
	var left_over: bool = _stage == "?" and now != Q.FREE and _mine()
	if row().stage != _stage or now != _phase:
		# A friend has let go: the stick starts to fall on this screen now. Who opens the page later has missed it.
		if row().stage == "chosen" and now == Q.DROPPED and _stage == "chosen" and not _mine():
			state = FALLING
			time = 0.0
		else:
			state = IDLE
			_lost = false
		_stage = row().stage
		_phase = now
		_outbox.clear()
		if left_over:
			send(Q.PUT_DOWN)
	_big.visible = _stage == "asked" or (_stage == "chosen" and (now == Q.FREE or (not _mine() and (now == Q.HELD or state != IDLE))))
	for button: Button in _marks:
		button.visible = _stage == "marks"
	_name_key()
	super()


func _name_key() -> void:
	var words: String = Q.line("catch") if state == FALLING else Q.line("wait") if state == WAITING or _phase == Q.HELD else Q.line("drop")
	_big.text = PlayerText.glue(words)


func _press() -> void:
	match state:
		WAITING:
			state = EARLY
			time = 0.0
		FALLING:
			if _lost:
				return
			if ceili(Q.fallen(time)) < Q.tune().catch_fewest:
				# Nobody is that quick, so it was a guess. A friend's stick falls on without this player.
				_lost = _phase == Q.DROPPED
				if not _lost:
					state = EARLY
			else:
				_caught_at = Q.fallen(time)
				state = CAUGHT
				time = 0.0
		_:
			if _phase == Q.HELD and not _mine():
				state = EARLY
				_lost = true
			elif _phase == Q.FREE and not (state == CAUGHT and time < LOOK_S):
				state = WAITING
				time = _dice.randf_range(Q.tune().wait_least, Q.tune().wait_most)
	_name_key()


func _test() -> void:
	if state == IDLE and _outbox.is_empty():
		state = TESTING
		time = 0.0


func _on_paper(event: InputEvent) -> void:
	if _stage != "marks":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	if _dragging and event is InputEventMouse:
		_paper.accept_event()
		_set_mark(roundi((HAND_Y - event.position.y) / CM))


## Somebody who closes the page doesn't hold the stick any longer.
func _exit_tree() -> void:
	if _stage == "chosen" and _phase == Q.HELD and _mine():
		FarmCommands.request.call_deferred(&"side_answer", [Q.ID, Q.PUT_DOWN])


func tick(delta: float) -> void:
	if _stage == "chosen" and page != null and Q.phase_now(GameState, row()) != _phase:
		# A friend can walk off or leave the game with the stick. The farm has no news about that.
		_changed()
		page._refresh()
	match state:
		WAITING:
			time -= delta
			if time <= 0.0:
				state = FALLING
				time = 0.0
				_name_key()
		FALLING:
			time += delta
			if Q.fallen(time) >= Q.stick_cm():
				state = MISSED
				time = 0.0
				if _phase == Q.DROPPED:
					send(Q.CATCH - Q.stick_cm())
				_name_key()
		CAUGHT:
			if time < LOOK_S and time + delta >= LOOK_S:
				send(Q.CATCH - clampi(ceili(_caught_at), 1, Q.stick_cm() - 1))
			time += delta
		TESTING:
			time += delta / TEST_SLOWER
			if time >= Q.tune().last_mark_s + 0.3:
				state = IDLE
				send(Q.MARK - mark)
	if _way != 0:
		_creep += delta
		if _creep > 0.09:
			_creep = 0.0
			_set_mark(mark + _way)
	_paper.queue_redraw()


# --- Drawing ----------------------------------------------------------------------------

func _draw_paper() -> void:
	sheet()
	dust(142)
	var fell: float = 0.0
	match state:
		FALLING: fell = Q.fallen(time)
		CAUGHT: fell = _caught_at
		MISSED: fell = Q.stick_cm()
		TESTING: fell = Q.fallen(minf(time, Q.tune().last_mark_s))
	if _stage == "chosen" and _phase == Q.DROPPED and (_mine() or state == IDLE):
		fell = Q.stick_cm()
	# Ferro holds the top end, or the friend does.
	var above: bool = _stage != "marks"
	person(Vector2(212, 146), 2, GOLD if _phase == Q.FREE or not above else BLUE, -1.0, 0.0)
	line(Vector2(206, 120), Vector2(STICK_X + 22, 58), (GOLD if _phase == Q.FREE or not above else BLUE).darkened(0.12), 8)
	_hand(Vector2(STICK_X + 15, 54), fell > 0.0, 1.0)
	_stick(fell)
	_hand(Vector2(STICK_X - 13, HAND_Y), state != CAUGHT, -1.0)
	line(Vector2(2, HAND_Y + 16), Vector2(STICK_X - 24, HAND_Y + 2), TEAL, 12)
	if _stage == "marks":
		_paper.draw_dashed_line(Vector2(STICK_X + 12, HAND_Y), Vector2(STICK_X + 62, HAND_Y), PaperTheme.RUST_INK, 2.5, 6)
		if state == TESTING:
			write(Vector2(226, 40), Q.line("mark_s", {"s": SP811.number(minf(time, Q.tune().last_mark_s), 1)}), PaperTheme.RUST_INK, 26, 110)
		else:
			write(Vector2(226, 40), Q.line("mark_at", {"cm": FieldDay.n(mark)}), INK, 24, 110)
	elif state == CAUGHT:
		write(Vector2(226, 40), Q.line("mark_at", {"cm": FieldDay.n(ceili(_caught_at))}), INK, 26, 110)
	elif _lost or state in [EARLY, MISSED]:
		write(Vector2(200, 40), Q.line("too_early" if _lost or state == EARLY else "missed_it"), PaperTheme.RUST_INK, 22, 136)


## The stick with its marks, `fell` centimeters lower than where it was held. Its lower end starts at the hand.
func _stick(fell: float) -> void:
	var low: float = HAND_Y + fell * CM
	var high: float = low - Q.stick_cm() * CM
	box(Rect2(STICK_X - 9, high - 2, 18, Q.stick_cm() * CM + 4), DARK, 8)
	box(Rect2(STICK_X - 7, high, 14, Q.stick_cm() * CM), CREAM, 6)
	for cm: int in range(5, Q.stick_cm(), 5):
		_paper.draw_line(Vector2(STICK_X - 7, low - cm * CM), Vector2(STICK_X - (1 if cm % 10 else -3), low - cm * CM), Color(INK, 0.5), 1.5)
	if _stage == "asked":
		return
	var marks: Array = [[Q.fallen(0.1), BLUE], [Q.fallen(0.2), TEAL], [Q.fallen(0.3), GOLD]]
	marks.append([float(mark) if _stage == "marks" else Q.fallen(Q.tune().last_mark_s), TERRACOTTA])
	for i: int in marks.size():
		var y: float = low - marks[i][0] * CM
		line(Vector2(STICK_X - 8, y), Vector2(STICK_X + 8, y), (marks[i][1] as Color).darkened(0.1), 4)
		if _stage == "marks" and y < 156:
			# The first marks lie close together, so their words stand in a stack with a thin line to each.
			var words := Vector2(STICK_X - 42, low - 8 - i * 18)
			_paper.draw_line(words + Vector2(3, -6), Vector2(STICK_X - 9, y), (marks[i][1] as Color).darkened(0.25), 2, true)
			write(words - Vector2(52, 0), Q.line("mark_s", {"s": SP811.number(0.1 * (i + 1), 1)}), INK, 17, 54, HORIZONTAL_ALIGNMENT_RIGHT)
	if _stage in ["told", "chosen"]:
		snail(Vector2(STICK_X + 19, low - Q.tune().quade_cm * CM + 4), 20)


## A round hand beside the stick. `way` is the side it comes from.
func _hand(at: Vector2, open: bool, way: float) -> void:
	var skin: Color = SKIN[2] if way > 0.0 else SKIN[3]
	dot(at + Vector2(way * (6 if open else 1), 0), 10, skin)
	for i: int in 3:
		var y: float = -6.0 + i * 6.0
		line(at + Vector2(way * (4 if open else 0), y), at + Vector2(-way * (4 if open else 14), y), skin, 6)
