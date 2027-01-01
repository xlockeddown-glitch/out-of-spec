extends Control
## One panel stays mounted at the rail so a late reply can find its sender.
const P := preload("res://scripts/world/suit_patches.gd")
const Fabric := preload("res://scripts/world/suit_rail.gd")
const BOARD := Vector2(52, 108)
const CELL: int = 60
const SIZE := Vector2(900, 548)
const BUTTONS: Array[String] = ["Turn", "Start again", "Sew it on", "Close"]
var hub: Node
var day: int
var slot: int
var holes: int
var proof: String = ""
var piece: int
var turn: int
var cursor: Vector2i
var focus: int = 0 # Board, tray, then four buttons.
var sending: bool = false
var retry: bool = false
var note: String = ""
var _stick: Vector2 = Vector2.ZERO
var _pushed: bool = false
var _held: Dictionary = {}
var _confirmed: int = 0
var _tag: String
var _from: Vector3
var _serial: int = 0


func _ready() -> void:
	hide()
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	GameState.farm_loaded.connect(_reset)
	CoopSession.lost.connect(close)


func _reset() -> void:
	_serial += 1
	_confirmed = 0
	sending = false
	retry = false
	close()
	note = ""


func close() -> void:
	hide()
	if not (sending or retry):
		proof = ""


func open() -> void:
	if sending:
		hub._toast("Still sewing.")
		return
	var today: int = GameClock.get_day_index()
	if day != today:
		_reset()
	day = today
	var row: Dictionary = GameState.suit_rows.get(GameState.local_player_id, {})
	var done := P.paid(row, day)
	if _confirmed & ~done:
		hub._toast("Saved. Waiting for the new count.")
		return
	_tag = P.tag(GameState.world_seed, row.get("count", 0))
	if done == 3:
		hub._toast("Both suits mended. Come back tomorrow.")
		return
	if retry and done & (1 << slot):
		note = "Already saved."
	if not retry or done & (1 << slot):
		slot = 1 if done & 1 else 0
		proof = ""
		if not retry:
			note = ""
		retry = false
	holes = P.panel(GameState.world_seed, day, slot).holes
	_from = hub.walker.global_position
	focus = 0
	cursor = Vector2i(1, 1)
	_pick(0)
	_held.clear()
	for key: Key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER, KEY_SPACE, KEY_R, KEY_ESCAPE, KEY_E]:
		if Pads.is_key_down(key) or Pads.is_physical_key_down(key):
			_held[key] = true
	_stick = Pads.left_stick()
	_pushed = _stick.length() >= DialUI.STICK_REST
	show()
	queue_redraw()


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _process(_delta: float) -> void:
	if not visible:
		return
	if not hub.at_rail() or _flat(hub.walker.global_position).distance_to(_flat(_from)) > 0.4 or get_tree().paused \
			or RoverController.input_blocked or QuestsUI.other_panel_open(get_tree(), self):
		close()
	elif day != GameClock.get_day_index():
		close()
		hub._toast("A new pair is up. Checking your last suit." if sending else "A fresh pair is ready for you.")


func _pick(index: int) -> void:
	piece = index
	turn = 0


func _code() -> String:
	return "%d%d%d%d" % [piece, turn, cursor.x, cursor.y]


func _left() -> int:
	var missing: int = holes & ~P.covered(proof)
	var count: int = 0
	while missing:
		missing &= missing - 1
		count += 1
	return count


func caption() -> String:
	var n: int = _left()
	return "Sew it on" if n == 0 else ("1 hole left" if n == 1 else "%d holes left" % n)


func _press() -> void:
	match focus:
		0:
			for i: int in range(0, proof.length(), 4):
				if P.moves[proof.substr(i, 4)] & (1 << (cursor.y * 6 + cursor.x)):
					_pick(int(proof[i]))
					proof = proof.erase(i, 4)
					return
			if P.covered(proof + _code()) >= 0:
				proof += _code()
				for j: int in 5:
					if not _used(j):
						_pick(j)
						break
		1:
			focus = 0
		2:
			turn = (turn + 1) % 4
		3:
			proof = ""
			_pick(0)
			focus = 0
		4:
			if _left() == 0:
				_send()
		5:
			close()


func _used(index: int) -> bool:
	for i: int in range(0, proof.length(), 4):
		if int(proof[i]) == index:
			return true
	return false


func _send() -> void:
	sending = true
	var request: int = _serial
	var answer: String = await FarmCommands.request(&"patch_suit", [day, slot, proof])
	if request == _serial and is_inside_tree():
		_answer(answer)


func _answer(answer: String) -> void:
	sending = false
	var rolled: bool = day != GameClock.get_day_index()
	retry = answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]
	if retry:
		note = "New day. No reply. Check your notebook." if rolled else "No reply yet. Try sewing again."
	elif answer in ["", P.ALREADY]:
		_confirmed |= 1 << slot
		var grade := P.grade(proof.length() / 4 - P.panel(GameState.world_seed, day, slot).fewest)
		note = "Saved for the previous day." if rolled else ("Already saved." if answer == P.ALREADY else "Saved. A %s job!" % grade)
	elif rolled or answer == P.WRONG_DAY:
		note = "New day. This try wasn't saved." if rolled else "This try wasn't saved. " + answer
	else:
		# Nothing says the suit is done or the day over: the layout stays, to send again.
		retry = true
		note = "This try wasn't saved. " + answer
	if rolled or not retry or not visible:
		close()
		hub._toast(note)
	queue_redraw()


func _button(i: int) -> Rect2:
	return Rect2(464, 212 + i * 68, 394, 58) if PhoneZoom.is_small() else Rect2(464, 212 + i * 65, 394, 54)


## Where a tap counts: the gap between two keys belongs to them on a small screen.
func _tap(i: int) -> Rect2:
	return _button(i).grow(5) if PhoneZoom.is_small() else _button(i)


func _mouse(at: Vector2, press: bool) -> void:
	if Rect2(BOARD, Vector2.ONE * CELL * 6).has_point(at):
		focus = 0
		cursor = Vector2i((at - BOARD) / CELL)
	elif Rect2(464, 108, 400, 85).has_point(at):
		focus = 1
		if press:
			_pick(int((at.x - 464) / 80))
	else:
		for i: int in 4:
			if _tap(i).has_point(at):
				focus = 2 + i
				if press:
					_press()
		return
	if press:
		_press()


func _move(step: Vector2i) -> void:
	if focus == 0:
		cursor += step
		if cursor.x == 6:
			focus = 1
		cursor = cursor.clamp(Vector2i.ZERO, Vector2i(5, 5))
	elif step.y:
		focus = 1 + posmod(focus - 1 + step.y, 5)
	elif focus == 1:
		_pick(posmod(piece + step.x, 5))
	else:
		focus = 0


func _input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	var key := event as InputEventKey
	var axis := event as InputEventJoypadMotion
	if key and (not key.pressed or KEY_F11 in [key.keycode, key.physical_keycode]):
		_held.erase(key.physical_keycode)
		_held.erase(key.keycode)
		return
	if axis and axis.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		return
	get_viewport().set_input_as_handled()
	if key and (key.echo or _held.has(key.keycode) or _held.has(key.physical_keycode)):
		return
	if sending:
		# Only leaving works while the answer is on its way. close() keeps what is being sent.
		var click := event as InputEventMouseButton
		if event.is_action_pressed(&"ui_cancel") or (click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
				and _tap(3).has_point((click.position - size / 2) / _zoom() + SIZE / 2)):
			close()
		return
	queue_redraw()
	if event is InputEventMouse:
		var click := event as InputEventMouseButton
		if not click or (click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
			_mouse((event.position - size / 2) / _zoom() + SIZE / 2, click != null)
	elif axis and axis.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_stick[axis.axis] = axis.axis_value
		if _stick.length() < DialUI.STICK_REST:
			_pushed = false
		elif not _pushed and absf(axis.axis_value) >= DialUI.STICK_PUSH:
			_pushed = true
			_move((Vector2i.RIGHT if axis.axis == JOY_AXIS_LEFT_X else Vector2i.DOWN) * int(signf(axis.axis_value)))
	elif event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		_press()
	elif (key and KEY_R in [key.keycode, key.physical_keycode]) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X):
		turn = (turn + 1) % 4
	else:
		for i: int in 4:
			if event.is_action_pressed([&"ui_left", &"ui_up", &"ui_right", &"ui_down"][i]):
				_move([Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN][i])


func _zoom() -> float:
	return PhoneZoom.page_scale(SIZE, size)


func _words(words: String, x: float, y: float, width: float, ink: Color, height: int = 24) -> void:
	var font: Font = get_theme_default_font()
	var least: int = PhoneZoom.drawn(self, 12, _zoom())
	height = maxi(height, least)
	while font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > width and height > least:
		height -= 1
	draw_string(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_CENTER, width, height, ink)


func _cloth(index: int, pos: Vector2, width: float, fade: float = 1.0) -> void:
	var center := pos + Vector2.ONE * width / 2
	var thread := Color(Fabric.INK, 0.7 * fade)
	draw_rect(Rect2(pos, Vector2.ONE * width).grow(-1), Color(Fabric.CLOTH[index], fade))
	for j: int in 3:
		var d: float = width * (j - 1) * 0.23
		match index:
			0:
				draw_circle(center + Vector2(d, d), width * 0.065, thread)
			1, 2:
				var step := (Vector2.RIGHT if index == 1 else Vector2.DOWN)
				draw_line(center + step * d - step.orthogonal() * width * 0.32, center + step * d + step.orthogonal() * width * 0.32, thread, 2)
			3:
				draw_arc(center, width * (j + 1) * 0.1, 0, TAU, 20, thread, 1.5)
			4:
				draw_polyline([center + Vector2(-width * 0.3, d), center + Vector2(0, d - width * 0.13), center + Vector2(width * 0.3, d)], thread, 2)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.15, 0.83))
	draw_set_transform((size - SIZE * _zoom()) / 2, 0, Vector2.ONE * _zoom())
	var cream := Fabric.CREAM
	var ink := Fabric.INK
	var highlight := Color("#ffe770")
	var pad := Controls.shown_pad()
	_words("Patch an old suit    /    " + ("Easy" if slot == 0 else "Hard"), 0, 36, SIZE.x, highlight, 30)
	draw_rect(Rect2(52, 50, 806, 40), cream)
	_words(_tag, 64, 78, 782, ink)
	draw_rect(Rect2(BOARD, Vector2.ONE * CELL * 6).grow(7), Color("#70899f"))
	for i: int in 36:
		var pos := BOARD + Vector2(i % 6, i / 6) * CELL
		draw_rect(Rect2(pos, Vector2.ONE * CELL).grow(-1), Color("#dfd2bb"))
		if holes & (1 << i):
			var center := pos + Vector2.ONE * CELL / 2
			draw_circle(center, 17, cream)
			draw_circle(center, 14, Color("#100e25"))
			for j: int in 7:
				var ray := Vector2.from_angle(j * TAU / 7)
				draw_line(center + ray * 10, center + ray * 20, ink, 2)
		for k: int in range(0, proof.length(), 4):
			if P.moves[proof.substr(k, 4)] & (1 << i):
				_cloth(int(proof[k]), pos, CELL)
	if focus == 0:
		var fits: bool = P.covered(proof + _code()) >= 0
		for cell: Vector2i in P.cells(piece, turn):
			var tile := Rect2(BOARD + Vector2(cursor + cell) * CELL, Vector2.ONE * CELL)
			if (cursor + cell).x >= 6 or (cursor + cell).y >= 6:
				var edge := (cursor + cell).min(Vector2i(5, 5))
				draw_rect(Rect2(BOARD + Vector2(edge) * CELL, Vector2.ONE * CELL), Color.CRIMSON, false, 5)
				continue
			_cloth(piece, tile.position, CELL, 0.36)
			draw_rect(tile.grow(-3), Color.DARK_GREEN if fits else Color.CRIMSON, false, 5)
		draw_circle(BOARD + Vector2(cursor) * CELL + Vector2.ONE * 30, 6, Color.WHITE)
	for i: int in 5:
		var start := Vector2(464 + 80 * i, 108)
		draw_rect(Rect2(start, Vector2(74, 85)), highlight if i == piece else Color("#536078"), false, 5 if focus == 1 else 2)
		for p: Vector2i in P.cells(i, turn if piece == i else 0):
			_cloth(i, start + Vector2(7, 13) + Vector2(p) * 20, 20, 0.2 if _used(i) else 1.0)
	for i: int in 4:
		var box := _button(i)
		var bg := (Color("#9af3c6") if _left() == 0 else Color("#9ca7c4")) if i == 2 else cream
		draw_rect(box, bg)
		if focus == i + 2:
			draw_rect(box.grow(4), highlight, false, 4)
		_words(caption() if i == 2 else BUTTONS[i], box.position.x, box.position.y + 36, box.size.x, ink)
	_words("Move right to the tray. %s to turn. %s to lay or take back." % ["X" if pad else "R", "A" if pad else "Enter"], 24, 503, 852, cream, 22)
	_words("Sewing..." if sending else (note if note != "" else "Cover every hole. Fewer patches are better."), 24, 536, 852, highlight, 22)
