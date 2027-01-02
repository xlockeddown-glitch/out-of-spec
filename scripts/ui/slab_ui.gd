class_name SlabUI
extends Control

const EASY := 19
const HARD := 20
const RESET := 21
const CLOSE := 22
const INK := PaperTheme.INK
const GOLD: Color = SlabProp.GOLD
const BUTTON_Y := [128, 194, 526, 594]
const PHONE_Y := [120, 209, 516, 605]  # room for a finger on a small screen
const MIDDLE := Vector2(440, 360)
const ACTIONS := [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel"]
var _title := PaperTheme.heading("Practice slab", &"bell", PaperTheme.LILAC)
var hub: PhobosHub
var day: int = GameClock.get_day_index()
var which: int
var route: PracticeSlab
var state := PracticeSlab.START
var hand: int
var cursor: int
var moves: int
var path: String = ""
var history: Array[Vector3i] = []
var note: String = ""
var paid: Array[int] = []
var busy: bool
var retry: bool
var drift: float
var held: Dictionary[StringName, bool] = {}

func _init(owner_hub: PhobosHub) -> void:
	hub = owner_hub
	name = "SlabUI"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group(QuestsUI.MODAL_GROUP)
	_title.add_theme_font_size_override(&"font_size", 42)
	PaperTheme.heading_picture(_title, 44)
	add_child(_title)
	focus_mode = FOCUS_ALL
	grab_focus()
	CoopSession.lost.connect(queue_free)
	GameState.farm_loaded.connect(queue_free)
	for action: StringName in ACTIONS:
		held[action] = Input.is_action_pressed(action)
	var row := PracticeSlab.today(GameState.slab_climbs.get(GameState.local_player_id, {}), day)
	paid = [row.easy, row.hard]
	_start(1 if paid[0] and not paid[1] else 0)

func _process(delta: float) -> void:
	if day != GameClock.get_day_index():
		hub._toast("Fresh holds! Come try the new routes.")
		queue_free()
	elif not hub.slab_near() or QuestsUI.other_panel_open(get_tree(), self):
		queue_free()
	elif drift > 0:
		drift -= delta
		if drift <= 0 or GameSettings.reduced_effects():
			_start(which, note)
		queue_redraw()

func _start(index: int, message: String = "") -> void:
	which = index
	route = PracticeSlab.route(GameState.world_seed, day, which)
	state = PracticeSlab.START
	history = [state]
	moves = 0
	path = ""
	hand = 0
	cursor = EASY + which if paid[which] else 0
	note = message
	drift = 0
	retry = false
	queue_redraw()

func drop(message: String) -> void:
	note = message
	if GameSettings.reduced_effects():
		_start(which, note)
	else:
		drift = 0.8

func pick(target: int) -> void:
	if target == CLOSE:
		queue_free()
		return
	if busy or drift > 0 or is_queued_for_deletion():
		return
	queue_redraw()
	if retry:
		if target == RESET and not _already_paid():
			_send()
	elif target in [EASY, HARD]:
		if which != target - EASY:
			_start(target - EASY)
	elif paid[which]:
		note = "Already climbed today."
	elif target == RESET:
		drop("Back to the mat.")
	elif target == state.x or target == state.y:
		hand = int(target == state.y)
		cursor = target
		note = "Pick a hold inside the ring."
	else:
		note = route.reason(state, hand, target)
		if note != "":
			return
		state = route.step(state, hand, target)
		moves += 1
		path += String.chr(65 + 2 * target + hand)
		history.append(state)
		if target == PracticeSlab.BELL:
			_send()
			return
		# Keep the first 15 moves (already past good). A loop after that is cut
		# out, so a kept path never repeats a state. If it ever still gets too
		# long for the host, the climber drifts back to the mat like a let go.
		var loop: int = history.find(state, 15)
		if loop >= 15 and loop < path.length():
			path = path.left(loop)
			history.resize(loop + 1)
		if path.length() >= PracticeSlab.LIMIT - 1:
			drop("That was a long wander. Back to the mat.")
			return
		hand = 1 - hand
		if state.z != -1:
			note = "Move the hand marked ! next."
		cursor = state[hand]
		if route.options(state).is_empty():
			drop("No holds left. Back to the mat.")

func _send() -> void:
	busy = true
	note = "Saving..."
	var reply: String = await hub.slab_request(self, day, which, PracticeSlab.pack(path))
	if not is_inside_tree() or is_queued_for_deletion():
		return
	busy = false
	if reply == "":
		paid[which] = route.grade(path.length()) + 1
		note = "Bell rung! Climb saved."
		cursor = EASY + which
	elif _already_paid(reply == PracticeSlab.ALREADY):
		pass
	elif reply in [FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT, ZonePresence.NO_ANSWER]:
		retry = true
		note = "No answer. Send again?" if reply != FarmCommands.WAITING_TEXT else "Still saving. Send again?"
		cursor = RESET
	else:
		_start(which, "Climb wasn't saved. " + reply)
	queue_redraw()

# An answer can come late, after a timeout: the host then holds the climb. Today's
# row (or the host saying "already") shows it as paid. Only what is known is said.
func _already_paid(told: bool = false) -> bool:
	var row := PracticeSlab.today(GameState.slab_climbs.get(GameState.local_player_id, {}), day)
	var got: int = row[PracticeSlab.NAMES[which]]
	if got == 0 and not told:
		return false
	paid[which] = got if got else PracticeSlab.GRADES.size() + 1
	retry = false
	note = "Climb saved." if got else PracticeSlab.ALREADY
	cursor = EASY + which
	queue_redraw()
	return true

func _move(d: Vector2i) -> void:
	if cursor >= EASY:
		if d.x < 0:
			cursor = state[hand]
		else:
			cursor = clampi(cursor + d.y, EASY, CLOSE)
	elif cursor == PracticeSlab.BELL:
		cursor = 16 if d.y > 0 else (EASY if d.x > 0 else cursor)
	elif d.x > 0 and cursor % 3 == 2:
		cursor = EASY
	elif d.y < 0 and cursor >= 15:
		cursor = PracticeSlab.BELL
	elif d.x >= 0 or cursor % 3:
		if d.y <= 0 or cursor >= 3:
			cursor += d.x - 3 * d.y
	queue_redraw()

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), self):
		return
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		var axis: int = 2 if event.axis == JOY_AXIS_LEFT_X else 0
		if absf(event.axis_value) < DialUI.STICK_REST:
			held[ACTIONS[axis]] = false
			held[ACTIONS[axis + 1]] = false
			return
		if absf(event.axis_value) < DialUI.STICK_PUSH:
			return
	for i: int in ACTIONS.size():
		var action: StringName = ACTIONS[i]
		if event is InputEventJoypadMotion:
			if i != (2 if event.axis == JOY_AXIS_LEFT_X else 0) + int(event.axis_value > 0):
				continue
		elif event.is_action_released(action):
			held[action] = false
			continue
		elif not event.is_action_pressed(action, true):
			continue
		get_viewport().set_input_as_handled()
		if not held[action] and not event.is_echo():
			if i < 4:
				_move([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT][i])
			else:
				pick(CLOSE if i == 5 else cursor)
		held[action] = true
		return

func _point(i: int) -> Vector2:
	return Vector2(626, (PHONE_Y if PhoneZoom.is_small() else BUTTON_Y)[i - EASY]) if i >= EASY else Vector2(127, 86) + route.points[i] * 86

func _zoom() -> float:
	return PhoneZoom.page_scale(MIDDLE * 2, size)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var i: int = _hit((event.position - size / 2) / _zoom() + MIDDLE)
		if i >= 0:
			pick(i)

## The hold or key under a place on the page, or -1. A finger gets more room on a small screen.
func _hit(at: Vector2) -> int:
	var small: bool = PhoneZoom.is_small()
	for i: int in CLOSE + 1:
		var offset := at - _point(i)
		if i < EASY:
			if offset.length() < (43 if small else 38):
				return i
			continue
		var half: float = 44.5 if small else 28.0
		# At 360 px, grow only the outside of each pair. The boundary between them stays put.
		if small and (offset.y < 0 if i in [EASY, RESET] else offset.y > 0):
			half = clampf(PhoneZoom.key_height() / _zoom() - half, half, 52)
		if absf(offset.x) < 181 and absf(offset.y) < half:
			return i
	return -1

func _pill(at: Vector2, w: float, h: float, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(mini(38, int(minf(w, h) * 0.48)))
	draw_style_box(style, Rect2(at - Vector2(w, h) / 2, Vector2(w, h)))

func _words(at: Vector2, line: String, color: Color = INK, px: int = 23) -> void:
	px = PhoneZoom.drawn(self, px, _zoom())
	draw_string(ScopeTheme.body_font(), at + Vector2(-190, px * 0.34), line, HORIZONTAL_ALIGNMENT_CENTER, 380, px, color)

func _hold(p: Vector2, k: int, r: float) -> void:
	var col: Color = SlabProp.PAINT[k]
	if k == PracticeSlab.SLOPER:
		var tip := p + Vector2.UP * r
		var triangle := PackedVector2Array([tip, p + Vector2(1, 0.76) * r, p + Vector2(-1, 0.76) * r])
		draw_colored_polygon(triangle, col)
		triangle.append(tip)
		draw_polyline(triangle, INK, 3, true)
	else:
		var height: float = r * (1.95 if k == PracticeSlab.JUG else 0.87)
		_pill(p, 2 * r + 5, height + 5, INK)
		_pill(p, 2 * r, height, col)
	draw_circle(p, r * 0.18, INK)

## How far the free hand can go. Cut off at the board, so it never runs over the edge of the page.
func _reach(center: Vector2, far: float) -> void:
	var ring := PackedVector2Array()
	for i: int in 97:
		ring.append(center + Vector2.from_angle(TAU * i / 96) * far)
	var board := PackedVector2Array([Vector2(42, 41), Vector2(384, 41), Vector2(384, 686), Vector2(42, 686)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons(ring, board):
		draw_colored_polygon(part, Color(PaperTheme.GOOD, 0.09))
	for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(ring, board):
		draw_polyline(part, PaperTheme.GOOD, 4, true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.75))
	var corner := size / 2 - MIDDLE * _zoom()
	PhoneZoom.lay(self, corner, _zoom())
	draw_style_box(PaperTheme.sheet(), Rect2(Vector2.ZERO, MIDDLE * 2))
	_title.position = corner + Vector2(485, 15) * _zoom()
	_title.scale = Vector2.ONE * _zoom()
	draw_style_box(PaperTheme.pastel_box(PaperTheme.LILAC), Rect2(42, 41, 342, 618))
	_pill(Vector2(213, 665), 342, 42, SlabProp.PAINT[2])
	var center := _point(state[1 - hand])
	_reach(center, 86 * route.reach)
	for i: int in PracticeSlab.BELL:
		_hold(_point(i), route.kinds[i], 28)
	var bell := _point(PracticeSlab.BELL)
	draw_circle(bell + Vector2.DOWN * 20, 12, INK)
	_pill(bell, 50, 52, INK)
	_pill(bell + Vector2.DOWN * 15, 65, 17, INK)
	draw_circle(bell + Vector2.DOWN * 20, 10, GOLD)
	_pill(bell, 44, 46, GOLD)
	_pill(bell + Vector2.DOWN * 15, 59, 11, GOLD)
	for h: int in 2:
		var p := _point(state[h])
		if drift > 0:
			p = p.lerp(Vector2(170 + 86 * h, 642), pow(1 - drift / 0.8, 2))
		if hand == h:
			draw_circle(p, 33, PaperTheme.RUST_INK, false, 7, true)
		_pill(p, 42, 48, NotebookPaper.PAPER)
		draw_circle(p + Vector2(21 - h * 42, 5), 9, NotebookPaper.PAPER)
		_words(p, "LR"[h] + ("!" if state.z == h else ""), INK)
	if cursor < EASY:
		draw_circle(_point(cursor), 40, INK, false, 3, true)
	var labels: Array[String] = ["Easy", "Harder", "Send again" if retry else "Let go", "Close"]
	var high: int = 70 if PhoneZoom.is_small() else 54
	var primary: int = EASY + which
	if retry:
		primary = RESET
	elif paid[which]:
		primary = CLOSE if paid[1 - which] else EASY + 1 - which
	for i: int in labels.size():
		var p := _point(EASY + i)
		if i < 2 and paid[i]:
			labels[i] += "   " + (PracticeSlab.GRADES[paid[i] - 1] if paid[i] <= PracticeSlab.GRADES.size() else "done")
		var key := Rect2(p - Vector2(181, high / 2.0), Vector2(362, high))
		var kind: StringName = ScopeTheme.MAIN_KEY if primary == EASY + i else &"Button"
		draw_style_box(PaperTheme.theme().get_stylebox(&"normal", kind), key)
		if cursor == EASY + i:
			draw_style_box(PaperTheme.ring(), key)
		_words(p, ("*  " if i == which else "") + labels[i])
	_words(Vector2(626, 265), "Pick a hand, then a hold.", PaperTheme.TITLE_INK)
	draw_style_box(PaperTheme.pastel_box(PaperTheme.LILAC), Rect2(435, 285, 382, 138))
	for k: int in 3:
		_hold(Vector2(464, 310 + 43 * k), k, 16)
		_words(Vector2(643, 310 + 43 * k), ["Jug   Always safe", "Edge   Rest one move", "Sloper   Needs a jug"][k])
	_words(Vector2(626, 460), "%s   Ring the bell!" % PracticeSlab.count(moves, "move"))
	draw_multiline_string(ScopeTheme.body_font(), Vector2(416, 667), note, HORIZONTAL_ALIGNMENT_CENTER, 420, PhoneZoom.drawn(self, 20, _zoom()), 2, PaperTheme.TITLE_INK)
