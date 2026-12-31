extends Control
## Keep the page mounted so a paid answer can still arrive after Close.

const GAMES: Array[PackedScene] = [preload("res://ui/minigames/hold_the_reading.tscn"),
	preload("res://ui/minigames/torque_to_spec.tscn"), preload("res://ui/minigames/thread_the_spool.tscn")]
const NAMES: Array[String] = ["Rod", "Drag", "Line rings"]
const EFFECTS: Array[String] = ["Steady: up to %d %% wider.", "Smooth: up to %d %% slower.", "Reach lands slightly bigger fish."]
const SUBJECTS: Array[String] = ["Match the bend to the table.", "Match the pull on each reel nut.", "Lower the ring onto its mark."]
const SKIP: String = "Skip fits this part as Standard. Cancel uses nothing."
const WAITING: String = "Waiting for an answer"
const INK := NotebookSticker.INK
const PAPER := NotebookPaper.SIZE

var _book := NotebookPaper.new()
var _round := Control.new()
var _sketch := Control.new()
var _game: Control
var _note: Label
var _summary: Label
var _heads: Array[Label] = []
var _tips: Array[Label] = []
var _keys: Array[Button] = []
var _color: Button
var _close: Button
var _cancel_key: Button
var _before: Control
var _blocked: bool
var _serial: int = 0
var _pending: StringName
var _pushed: Dictionary = {}
var _safe_until: int = 0


func _ready() -> void:
	hide()
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_book)
	_book.size = PAPER
	_book.add_child(_sketch)
	_sketch.draw.connect(_draw_pole)
	_label("Rod bench", 54, 67, 42)
	_summary = _label("", 54, 129, 28)
	_note = _label("", 54, 529, 28)
	for i: int in Fishing.PARTS.size():
		var y: int = 68 + 218 * i
		_heads.append(_label("", 637, y, 32))
		var effect: String = EFFECTS[i]
		if i < 2:
			effect = effect % (Fishing.STEADY.back() if i == 0 else Fishing.SMOOTH.back())
		_label(effect, 637, y + 41, 26)
		_tips.append(_label("", 637, y + 76, 24))
		_key(_book, Vector2(637, y + 154), 450, _start.bind(i))
	_color = _key(_book, Vector2(55, 653), 280, _paint)
	_close = _key(_book, Vector2(363, 653), 152, close)
	_close.text = "Close"
	add_child(_round)
	_round.size = Vector2(960, 660)
	_round.hide()
	_cancel_key = _key(_round, Vector2(370, 594), 220, _cancel)
	_cancel_key.text = "Cancel  [%s]" % Controls.short_prompt(&"ui_cancel")
	var badge: Label = ScopeTheme.badge(&"ui_cancel")
	_cancel_key.add_child(badge)
	_cancel_key.add_child(FieldPanel.BadgeKeeper.new(badge))
	get_viewport().size_changed.connect(_fit)
	GameSettings.bus().phone_changed.connect(_fit)
	GameState.farm_loaded.connect(_reset)
	CoopSession.lost.connect(_reset)
	for change: Signal in [GameState.fishing_poles_changed, GameState.blocks_changed, GameState.oirm_changed,
			GameState.ore_changed, GameState.stone_changed, GameState.calibration_recorded, GameState.upgrades_changed, GameState.drift_exposure_changed, GameClock.day_started]:
		change.connect(_refresh)


func _label(words: String, x: int, y: int, height: int) -> Label:
	var label := NotebookUI._words(words, INK, height)
	label.position = Vector2(x, y)
	label.size.x = 462
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_book.add_child(label)
	return label


func _key(parent: Control, at: Vector2, width: int, action: Callable) -> Button:
	var key := NotebookUI._paper_button("", NotebookUI.NOTE, false)
	key.position = at
	key.size = Vector2(width, 52)
	var ring := ScopeTheme.focus_box(12)
	ring.draw_center = false
	ring.shadow_size = 0
	key.add_theme_stylebox_override(&"focus", ring)
	key.add_theme_stylebox_override(&"disabled", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookUI.PENCIL, 2, 12, 4))
	FieldPanel.says_why(key)
	key.pressed.connect(action)
	parent.add_child(key)
	if parent == _book:
		_keys.append(key)
	PhoneZoom.tall(key)
	return key


func _fit() -> void:
	var room: Vector2 = get_viewport_rect().size
	if not GameSettings.put_away():
		room.x *= FieldPhoneHUD.left_anchor(room)
	for page: Control in [_book, _round]:
		page.scale = Vector2.ONE * minf(1.0, minf((room.x - 32) / page.size.x, (room.y - 20) / page.size.y))
		page.position = (room - page.size * page.scale) * 0.5


func open() -> void:
	if visible:
		return
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_pushed.clear()
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		for side: int in [-1, 1]:
			if Pads.leaning(axis, side, DialUI.STICK_REST):
				_pushed[axis] = side
	show()
	_fit()
	_refresh()
	_safe_focus()


func _safe_focus() -> void:
	_safe_until = Time.get_ticks_msec() + 400
	_close.grab_focus()


func _reset() -> void:
	_serial += 1
	_pending = &""
	_end_game()
	close()
	_note.text = ""


func _exit_tree() -> void:
	close()


func close() -> void:
	if not visible:
		return
	if _game != null or _pending == &"pole_start":
		_drop()
	hide()
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_inside_tree() and _before.is_visible_in_tree():
		_before.grab_focus()


## The round is over and shows its score: from here Cancel and Esc keep it.
func _on_result() -> bool:
	return _game._stage == _game.Stage.RESULT


## Back out of a round to the bench page. Nothing is spent.
func _cancel() -> void:
	if _game == null:
		return
	if _on_result():
		_game.skip()
		return
	_drop()
	_refresh()
	_safe_focus()


func _drop() -> void:
	_serial += 1
	_pending = &""
	FarmCommands.request(&"pole_cancel")
	_end_game()
	_note.text = "Canceled. No materials used."


func _process(_delta: float) -> void:
	if visible and not Fishing.at_bench(GameState, GameState.local_player_id):
		close()


func _pole() -> Dictionary:
	return GameState.fishing_poles.get(GameState.local_player_id, {})


func _refresh(_change: Variant = null) -> void:
	if not visible:
		return
	var pole: Dictionary = _pole()
	var parts: Dictionary = pole.get("parts", {})
	_summary.text = "Your best fit stays. Refits cost 1 stone."
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		_summary.text = "Games are off. New parts get Standard."
	for i: int in Fishing.PARTS.size():
		var part: String = Fishing.PARTS[i]
		var price: Vector2i = Fishing.cost(part, pole)
		var why: String = Fishing.missing(GameState, price)
		var kept: String = "%s  %d" % [MinigameScore.grade_name(parts[part]), parts[part]] if parts.has(part) else "Not fitted"
		_heads[i].text = "%s    %s" % [NAMES[i], kept]
		_tips[i].text = Fishing.standard(GameState, part).hint
		var cost: String = "%d stone" % price.x + (" and 1 crystal ore" if price.y else "")
		if _pending != &"":
			why = WAITING
		_keys[i].disabled = why != ""
		_keys[i].text = why if why != "" else ("%s for %s" % ["Refit" if parts.has(part) else "Make", cost])
	_color.visible = pole.get("kind") == "own"
	if _color.visible:
		_color.disabled = _pending != &""
		_color.text = WAITING if _color.disabled else "Change color (%s)" % str(pole.color).capitalize()
	if _note.text.is_empty():
		_note.text = "Fit all three parts in any order. Skip gives Standard."
	_sketch.queue_redraw()


func _draw_pole() -> void:
	var pole: Dictionary = _pole()
	var paint := Color(Fishing.PAINT.get(pole.get("color", "berry")))
	var base := Vector2(100, 483)
	var tip := Vector2(480, 210)
	var reel := base.lerp(tip, 0.25) + Vector2(19, 24)
	_sketch.draw_line(base, tip, INK, 18, true)
	_sketch.draw_line(base, tip, paint, 12, true)
	_sketch.draw_line(base, base.lerp(tip, 0.21), NotebookSticker.COLOURS[3], 28, true)
	_sketch.draw_circle(reel, 34, INK)
	_sketch.draw_circle(reel, 28, paint)
	_sketch.draw_circle(reel, 12, NotebookPaper.PAPER)
	_sketch.draw_line(reel, tip + Vector2(16, 15), INK, 2, true)
	for i: int in 3:
		_sketch.draw_arc(base.lerp(tip, 0.45 + 0.23 * i) + Vector2(11, 12), 12 - i, 0, TAU, 20, INK, 5, true)
	for row: Array in [["Rod", 92, 310], ["Drag", 270, 465], ["Line rings", 360, 375]]:
		_sketch.draw_string(NotebookUI.hand_font(), Vector2(row[1], row[2]), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)
	_book.draw_over(_sketch)


func _start(i: int) -> void:
	if _pending != &"" or _game != null or _keys[i].disabled:
		return
	var visit: int = _serial
	_pending = &"pole_start"
	_note.text = "Checking the bench..."
	_refresh()
	_safe_focus()
	var why: String = await FarmCommands.request(_pending, [Fishing.PARTS[i]])
	if visit != _serial:
		return
	_pending = &""
	if why != "":
		FarmCommands.request(&"pole_cancel")
		_note.text = why
		_refresh()
		return
	_refresh()
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		_finish(0, i)
		return
	_game = GAMES[i].instantiate()
	if _game is HoldTheReading:
		_game.skip_hint = SKIP
		_game.result_line = "Bend checked."
	else:
		_game.setup_hint = SKIP
	_book.hide()
	_round.show()
	_round.add_child(_game)
	_round.move_child(_game, 0)
	_game.set_process_input(false)
	_game.finished.connect(_finish.bind(i))
	_game.play(0.0, MinigameSettings.mode(), Time.get_ticks_usec(), SUBJECTS[i])
	# Here Esc and B cancel, so the game's own Skip must not name them.
	_game.get_node("%SkipButton").text = "SKIP"
	_game.get_node("%SkipButton").tooltip_text = SKIP
	_game.get_node("Panel/Content/TitleRow/Title").text = ["BEND THE ROD", "SET THE DRAG", "SPACE THE RINGS"][i]


func _end_game() -> void:
	if _game != null:
		_game.hide()
		_game.queue_free()
		_game = null
	_round.hide()
	_book.show()


func _finish(score: int, i: int) -> void:
	_end_game()
	_safe_focus()
	var visit: int = _serial
	_pending = &"pole_finish"
	_note.text = "Checking the fit..."
	_refresh()
	var answer: Dictionary = await FarmCommands.request(_pending, [maxi(0, score)])
	if visit != _serial:
		return
	_pending = &""
	if FarmCommands.guest and FarmCommands._no_answer.get(&"pole_finish", false):
		_note.text = "No reply. The host may have used the materials. Check your parts."
	elif not answer.get("ok", false):
		_note.text = "%s scored %d. %s" % [NAMES[i], answer.get("earned", maxi(0, score)), answer.reason]
	else:
		_note.text = "%s scored %d. Kept %s (%d)." % [NAMES[i], answer.earned, MinigameScore.grade_name(answer.kept), answer.kept]
		if answer.completed or answer.improved:
			_note.text = ("Your pole is ready! " if answer.completed else "Better fit! ") + _note.text
			if visible and not GameSettings.reduced_effects():
				EverydaySounds.ask(&"open")
				create_tween().tween_property(_note, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * (0.86 if answer.completed else 0.94))
	_refresh()


func _paint() -> void:
	if _pending != &"" or not _color.visible:
		return
	var visit: int = _serial
	var colors: Array = Fishing.PAINT.keys()
	if colors.is_empty():
		return
	var next: String = colors[(colors.find(_pole().color) + 1) % colors.size()]
	_pending = &"pole_color"
	_refresh()
	var why: String = await FarmCommands.request(_pending, [next])
	if visit != _serial:
		return
	_pending = &""
	if FarmCommands.guest and FarmCommands._no_answer.get(&"pole_color", false):
		_note.text = "No reply. The color may have changed. Check your pole."
	else:
		_note.text = why if why != "" else "Painted %s. Color changes are free." % next
	_refresh()


func _input(event: InputEvent) -> void:
	if not visible or Controls.for_notes(event) or event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		var held: int = _pushed.get(event.axis, 0)
		if absf(event.axis_value) < DialUI.STICK_REST:
			_pushed[event.axis] = 0
			if _game != null:
				_game._input(event)
		if absf(event.axis_value) < DialUI.STICK_PUSH or held == signf(event.axis_value):
			return
		_pushed[event.axis] = signf(event.axis_value)
	if _game != null:
		# The game would take this key as Skip, which costs materials.
		if event.is_action_pressed(&"ui_cancel"):
			_cancel()
		else:
			_game._input(event)
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"ui_accept") and focus in _keys:
		if focus != _close or Time.get_ticks_msec() >= _safe_until:
			(focus as Button).pressed.emit()
	else:
		var up: bool = event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev")
		if up or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
			var index: int = _keys.find(focus)
			for i: int in _keys.size():
				index = posmod(index + (-1 if up else 1), _keys.size())
				if _keys[index].visible:
					_keys[index].grab_focus()
					break
