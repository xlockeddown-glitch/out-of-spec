class_name CrockeryUI
extends CanvasLayer

const C := preload("res://scripts/world/crockery.gd")
const ORDER: Array[int] = [3, 0, 5, 2, 1, 4]
const DONE: String = "Both of today's trays are mended. Come back tomorrow."
const UNSURE: String = "No answer yet. It may be saved. Set the piece again to check."
const GOLD := Color("#ffcd51")
const ORIGIN := Vector2(724, 262)
var day: int = GameClock.get_day_index()
# A storm lasts the whole day. Its arrival interrupts a mend, then the player can come back.
var storm: bool = StormLook.storm_today()
var item: String
var shell: FieldPanel
var host := Control.new()
var board := Control.new()
var keys: Array[Button] = []
var fixed: Array[int] = []
var turns: Array[int] = [0, 0, 0, 0, 0, 0]
var shapes: Array[PackedVector2Array] = []
var piece: int = ORDER[0]
var place: int = 0
var moves: String = ""
var misses: int = 0
var back: float = 0
var busy: bool
## True once the host left a save unanswered: a refusal after that may mean it was saved the first time.
var unsure: bool
var held: Dictionary[int, int] = {}
var clink := AudioStreamPlayer.new()
var before: Control

func _ready() -> void:
	name = "CrockeryUI"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	before = get_viewport().gui_get_focus_owner()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(host)
	var paid := C.paid(GameState.crockery, GameState.local_player_id, day)
	for pot: String in C.pair(GameState.world_seed, day):
		item = pot
		if pot not in paid:
			break
	shell = FieldPanel.build(host, item, 960, true, &"cup", PaperTheme.PEACH)
	PaperTheme.paint(shell.body, PaperTheme.PEACH)
	shell.body.add_child(board)
	board.draw.connect(_draw_tray)
	board.gui_input.connect(_click)
	get_viewport().size_changed.connect(_fit)
	_fit()
	for i: int in C.PIECES:
		shapes.append(_shape(i))
	keys = [shell.key("Piece", _pick), shell.key("Turn", _turn), shell.key("Spot", _aim),
		shell.key("Set", attempt), shell.close_key("Close", queue_free)]
	shell.note.text = "Pick a piece, turn it and choose a spot."
	clink.stream = QuestSounds.SOUNDS[&"cups"][0]
	clink.volume_db = -21
	add_child(clink)
	var pair := C.pair(GameState.world_seed, day)
	var count := ScopeTheme.label("Tray %d of %d" % [pair.find(item) + 1, pair.size()], PaperTheme.INK, 22)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	shell.header.add_child(count)
	# A stick already pushed when the screen opens counts only after it has been let go.
	for pad: int in Pads.connected():
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var pushed: float = Pads.axis_value(pad, axis)
			if absf(pushed) >= DialUI.STICK_REST:
				held[axis] = int(signf(pushed))
	GameState.crockery_changed.connect(_saved)
	CoopSession.lost.connect(queue_free)
	GameState.farm_loaded.connect(queue_free)
	if item in paid:
		_finish(paid[item])
		shell.note.text = DONE
	else:
		keys[0].grab_focus()

func _fit() -> void:
	var room: Vector2 = get_viewport().get_visible_rect().size
	shell.panel.custom_minimum_size.x = minf(1080, room.x - 32)
	board.custom_minimum_size.y = minf(540, room.y - 256)

func _exit_tree() -> void:
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree() and not QuestsUI.other_panel_open(get_tree(), host):
		before.grab_focus()

func _process(delta: float) -> void:
	if day != GameClock.get_day_index():
		GameState.phone_message.emit(C.FRESH)
		queue_free()
	elif storm != StormLook.storm_today() or not C.near(GameState, GameState.local_player_id) \
			or QuestsUI.other_panel_open(get_tree(), host) or get_tree().has_group(ConversationUI.GROUP):
		queue_free()
	elif back > 0:
		back = maxf(0, back - delta * 5)
		board.queue_redraw()

func _pick() -> void:
	if busy or back > 0 or fixed.size() == 6:
		return
	piece = ORDER[(ORDER.find(piece) + 1) % 6]
	while piece in fixed:
		piece = ORDER[(ORDER.find(piece) + 1) % 6]
	board.queue_redraw()

func _turn() -> void:
	if not busy and back == 0 and fixed.size() < 6:
		turns[piece] = (turns[piece] + 1) % 4
		board.queue_redraw()

func _aim() -> void:
	if busy or back > 0 or fixed.size() == 6:
		return
	place = (place + 1) % 6
	while place in fixed:
		place = (place + 1) % 6
	board.queue_redraw()

func attempt() -> void:
	if busy or back > 0 or fixed.size() == 6:
		return
	var step := C.move(piece, turns[piece], place)
	if piece != place or turns[piece] != C.turn(item, piece):
		misses += 1
		# Reserve space for every success. Further misses cannot change the lowest grade.
		if moves.length() < C.LIMIT - (6 - fixed.size()):
			moves += step
		shell.note.text = "Try another way. Misses %d" % misses
		back = 0 if GameSettings.reduced_effects() else 1
	elif fixed.size() < 5:
		fixed.append(piece)
		moves += step
		clink.play()
		_pick()
		_aim()
		keys[0].grab_focus()
		shell.note.text = "%d of 6 pieces fit." % fixed.size()
	else:
		busy = true
		shell.note.text = "Saving the mend..."
		var answer: Dictionary = await FarmCommands.request(&"mend_crockery", [item, day, moves + step, C.grade(misses)])
		busy = false
		if not is_inside_tree() or is_queued_for_deletion() or day != GameClock.get_day_index():
			return
		# The farm's book may have shown the mend already; the answer adds what it paid.
		if answer.get("ok", false):
			if fixed.size() < 6:
				clink.play()
			_finish(answer.grade, answer)
		elif fixed.size() < 6:
			unsure = unsure or answer.get("reason", "") in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]
			shell.note.text = UNSURE if unsure else C.REFUSED
	board.queue_redraw()

## The farm's book has this mend, also when the host's answer to it was lost.
func _saved() -> void:
	var paid := C.paid(GameState.crockery, GameState.local_player_id, day)
	if item in paid and fixed.size() < 6 and is_inside_tree() and not is_queued_for_deletion():
		clink.play()
		_finish(paid[item], {"ok": true} if busy else null) # Still asking is not lost.

func _finish(grade: int, reply: Variant = null) -> void:
	fixed.assign(range(6))
	var paid := C.paid(GameState.crockery, GameState.local_player_id, day)
	var left: bool = C.pair(GameState.world_seed, day).any(func(pot: String) -> bool: return pot != item and pot not in paid)
	shell.note.text = "Mended, %s. %s %s" % [C.GRADES[grade], Winnings.words(reply),
		"One more tray today." if left else "Come back tomorrow."]
	for key: Button in keys.slice(0, 4):
		key.disabled = true
	board.focus_mode = Control.FOCUS_ALL
	board.grab_focus()
	board.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouse or is_queued_for_deletion() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), host) \
			or get_tree().has_group(ConversationUI.GROUP):
		return
	var direction: int = 0
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		if absf(event.axis_value) < DialUI.STICK_REST:
			held.erase(event.axis)
			return
		direction = int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_PUSH or held.get(event.axis) == direction:
			get_viewport().set_input_as_handled()
			return
		held[event.axis] = direction
	elif event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif event.is_action_pressed(&"open_pause") or event.is_action_pressed(&"open_actions"):
		host.hide()
		queue_free()
		return
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	elif event.is_action_pressed(&"ui_accept"):
		var focus := get_viewport().gui_get_focus_owner()
		if focus in keys and not busy:
			(focus as Button).pressed.emit()
	elif not event.is_action_pressed(&"interact"):
		return
	if direction != 0 and not busy:
		var slot := PadPlace.button_index(keys, get_viewport().gui_get_focus_owner())
		keys[-1 if fixed.size() == 6 else posmod(slot + direction, keys.size())].grab_focus()
	get_viewport().set_input_as_handled()

# Shared jagged seams. The two outer edges follow the vessel profile.
func _shape(i: int) -> PackedVector2Array:
	var r: Vector4 = C.WARE[item][0] * 1.65
	if item in ["Plate", "Saucer"]:
		r = Vector4(48, 148, 148, 48) if item == "Plate" else Vector4(61, 135, 135, 61)
	var row: int = i / 2
	var side: int = -1 if i % 2 == 0 else 1
	var y: int = (row - 1) * 100
	var a := Vector2(side * r[row], y - 50)
	var b := Vector2(side * r[row + 1], y + 50)
	var points := PackedVector2Array([Vector2(0, y - 50), Vector2(a.x * 0.49, y - 50 + (0 if row == 0 else 12 * side)), a])
	if row == 0 and item == "Teapot":
		points = PackedVector2Array([Vector2(0, -189), Vector2(side * 14, -183), Vector2(side * 10, -168), Vector2(side * 51, -164), a])
	if row == 1 and side == 1 and item in ["Mug", "Cup", "Jug", "Teapot", "Creamer"]:
		points.append_array([Vector2(195, -54), Vector2(207, -23), Vector2(195, 26), Vector2(b.x + 22, 46),
			Vector2(b.x + 22, 26), Vector2(178, 7), Vector2(181, -28), Vector2(lerpf(a.x, b.x, 0.23), -27)])
	elif row == 1 and side == -1 and item == "Teapot":
		points.append_array([Vector2(-167, -78), Vector2(-209, -78), Vector2(-174, 19)])
	else:
		var bulge: int = 27 if item in ["Plate", "Saucer"] and row != 1 else 12
		for step: int in range(1, 6):
			points.append(a.lerp(b, step / 6.0) + Vector2(bulge * side * sin(step * PI / 6), 0))
	points.append_array([b, Vector2(b.x * 0.49, y + 50 + (0 if row == 2 else 12 * side)), Vector2(0, y + 50),
		Vector2(-12 + row * 3, y + 12), Vector2(12, y - 17)])
	return points

func _scale() -> float:
	return minf(board.size.x / 960, board.size.y / 524)

func _slot(i: int) -> Vector2:
	var slot := ORDER.find(i)
	return Vector2(120 + 222 * (slot % 2), 91 + 171 * (slot / 2))

func _middle(i: int) -> Vector2:
	var box := Rect2(shapes[i][0], Vector2.ZERO)
	for point: Vector2 in shapes[i]:
		box = box.expand(point)
	return box.get_center()

func _click(event: InputEvent) -> void:
	if busy or back > 0 or fixed.size() == 6 or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var at: Vector2 = (event.position - board.size / 2) / _scale() + Vector2(480, 262)
	for i: int in 6:
		if i in fixed:
			continue
		if Geometry2D.is_point_in_polygon(at - ORIGIN, shapes[i]):
			place = i
			attempt()
			return
		if Rect2(_slot(i) - Vector2(108, 84), Vector2(216, 168)).has_point(at):
			piece = i
			board.queue_redraw()
			return

func _draw_tray() -> void:
	var scale_by := Vector2.ONE * _scale()
	var offset := board.size / 2 - Vector2(480, 262) * _scale()
	board.draw_set_transform(offset, 0, scale_by)
	board.draw_style_box(ScopeTheme.box(Color("#9c6249"), Color("#dba878"), 9, 34, 0), Rect2(0, 0, 462, 524))
	for i: int in 6:
		var edge := shapes[i]
		var locked := i in fixed
		var rim := edge + PackedVector2Array([edge[0]])
		board.draw_set_transform(offset + ORIGIN * scale_by, 0, scale_by)
		board.draw_colored_polygon(edge, CrockeryView.CREAM if locked else Color(CrockeryView.PUZZLE_INK, 0.1))
		board.draw_polyline(rim, PaperTheme.WARN if i == place and not locked else Color("#967f79"), 7 if i == place else 2, true)
		if not locked:
			var angle: float = (turns[i] - C.turn(item, i)) * PI / 2
			var size: Vector2 = scale_by * (0.68 if i in [2, 3] else 0.77)
			var center := _slot(i).lerp(ORIGIN + _middle(place), back if i == piece else 0.0)
			board.draw_set_transform(offset + center * scale_by - _middle(i).rotated(angle) * size, angle, size)
			board.draw_colored_polygon(edge, CrockeryView.CREAM)
			board.draw_polyline(rim, GOLD if piece == i else CrockeryView.PUZZLE_INK, 11 if piece == i else 3, true)
		# Clip one continuous painted vine to the shard before turning it.
		var paint: Color = CrockeryView.PAINT[C.WARE.keys().find(item)]
		for line: int in range(-2, 3):
			var vine := PackedVector2Array()
			for x: int in range(-210, 216, 5):
				vine.append(Vector2(x, 61 * line + 23 * sin(x * 0.037 + line + C.WARE.keys().find(item))))
			for stroke: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(vine, edge):
				board.draw_polyline(stroke, paint, 9, true)
		if locked:
			var p := _middle(i)
			board.draw_circle(p, 13, CrockeryView.PUZZLE_INK)
			board.draw_polyline([p + Vector2(-7, 0), p + Vector2(-2, 5), p + Vector2(7, -6)], Color.WHITE, 4, true)
