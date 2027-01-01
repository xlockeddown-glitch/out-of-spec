class_name PollenPuffsUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const HOW := "Follow the ring to the puff and catch it, then carry it back to the pot."

var _page_id := -get_instance_id()
var _ticket := 0
var _view: PollenPuffsView
var _walker: Walker
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _row: Dictionary
var _step := 0
var _age := 0.0
var _elapsed := 0.0
var _steady := 0.0
var _cart_ms := 0.0
var _before_cart := ""
var _rest := true
var _guided := false
var _lost := false
var _go: Button
var _back: Button

func _init() -> void:
	_cancel = &"pollen_cancel"
	# panel_has_stick follows visibility, even if this strip times out under another panel.
	_modal_only = true

func start(view: PollenPuffsView, slot: int, walker: Walker) -> void:
	_view = view
	_slot = slot
	_day = view.day
	_at = view.left.get(slot, Vector2.INF)
	_mode = MinigameSettings.mode()
	_walker = walker
	if not _at.is_finite() or not walker:
		close.call_deferred(PollenPuffs.OVER)
		return
	_walker.paddle_walk = _direction
	# Leave the camera and the actual farm walker in play above a short strip.
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	center.offset_bottom = -8
	center.offset_top = -8
	if size.x > 950:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.x < 660 or size.y < 480
	_panel.custom_minimum_size.x = minf(620, size.x - 18)
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 4, 13, 9))
	var header := _title.get_parent() as HBoxContainer
	header.get_child(1).free()
	header.add_theme_constant_override(&"separation", 12)
	_track.hide()
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_title.add_theme_font_size_override(&"font_size", 17 if small else 23)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_title.text = "0 / %d" % PollenPuffs.GOAL
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 19)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go = PaperPanel.button("", _press)
	FieldPanel.says_why(_go)
	_back = PaperPanel.button("Close", close)
	for key: Button in [_go, _back]:
		header.add_child(key)
		key.add_theme_font_size_override(&"font_size", 15 if small else 19)
		key.custom_minimum_size.y = 30 if small else 40
	_back.size_flags_horizontal = SIZE_SHRINK_END
	_back.custom_minimum_size.x = 76 if small else 106
	_go.grab_focus()
	_hint.text = HOW
	_pending = true
	_request()

func _stop_game() -> void:
	if is_instance_valid(_walker):
		_walker.paddle_walk = Callable()
	if is_instance_valid(_view) and _view.is_inside_tree():
		_view.stop()

func _request() -> void:
	_waiting = true
	_lost = false
	_steady = 0.0
	_guided = false
	_cancel_args = [_ticket if _ticket else _page_id]
	_go.text = "Checking..."
	_go.disabled = true
	var action := &"pollen_start"
	if _ticket:
		action = &"pollen_finish" if _mode == Mode.OFF or _step == PollenPuffs.GOAL * 2 - 1 else &"pollen_step"
	var reply: Variant = await FarmCommands.request(action, [_ticket, _step] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_go.disabled = false
	if not _back.has_focus() and not QuestsUI.other_panel_open(get_tree(), self):
		_go.grab_focus()
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost:
		_hint.text = "No reply yet. The host may have counted it."
		_go.text = "Ask again"
	elif not reply.get("ok", false):
		_hint.text = reply.reason
		if not _ticket or reply.reason == PollenPuffs.OVER:
			if _cart_there():
				_hint.text = PollenPuffs.CART
			_end()
			return
		_go.text = _action_text()
	elif action == &"pollen_finish":
		_finish()
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_step = reply.step
		_row = PollenPuffs.deal(GameState.world_seed, _day, _slot, reply.level)
		var puffs := PollenPuffs.heard(reply.get("puffs"))
		if not puffs.is_empty():
			PollenPuffs.with_puffs(_row, puffs)
		_elapsed = 0.0
		_title.text = "%d / %d" % [_step / 2, PollenPuffs.GOAL]
		_go.text = _action_text()
		if _mode == Mode.OFF:
			_hint.text = "Let the breeze fill this pot for you."
		else:
			_hint.text = _cue()
			if _slot in _view.left:
				_view.aim(_slot, _row, _step, 0)

func _action_text() -> String:
	if _mode == Mode.OFF:
		return "Fill the pot"
	return "Walk to pot" if _step % 2 else "Walk to puff"

func _cue() -> String:
	if _step % 2:
		return "A gold bunch! Carry it back to the pot." if _row.gold else "Caught one! Walk back to the pot."
	if _step == 0:
		return HOW
	return "In the pot! Follow the ring to the next puff."

func _finish() -> void:
	var source := DataManager.get_record(&"skills", "pollen_" + _row.rarity, "xp_sources")
	_title.text = "%d / %d" % [PollenPuffs.GOAL, PollenPuffs.GOAL]
	_hint.text = "%s  +%d Agronomy XP" % ["Gold bunches in the pot!" if _row.gold else "Pot full of pollen!", source.xp]
	_end()

func _end() -> void:
	_pending = false
	_lost = false
	_go.hide()
	if not QuestsUI.other_panel_open(get_tree(), self):
		_back.grab_focus()
	_view.stop()

func _press() -> void:
	if _closed or _rest or _waiting or not _pending or _cart_there() or QuestsUI.other_panel_open(get_tree(), self):
		return
	if _lost or _mode == Mode.OFF:
		_request()
	else:
		_guided = true
		_hint.text = "Carrying it back..." if _step % 2 else "Walking to the puff..."

func _cart_there() -> bool:
	return _view.cart_blocks(_slot, _at) or (not _row.is_empty() and _mode != Mode.OFF \
		and not PollenPuffs.clear_of_cart_at(GameState, _at + PollenPuffs.goal(_row, _step)))

# The stick and movement keys steer normally. A click or an action press walks
# one leg for you. Both go through Walker.walk, including walls and slopes.
func _direction() -> Vector3:
	if _closed or _rest or not _pending or _waiting or _lost or _mode == Mode.OFF or _cart_there() or QuestsUI.other_panel_open(get_tree(), self):
		return Vector3.ZERO
	var offset := GolfCart.flat(_walker.global_position) - _at
	var toward := PollenPuffs.goal(_row, _step) - offset
	var keys := Pads.walk_axes()
	var to := Vector3.ZERO
	if keys.length() > DialUI.STICK_REST:
		_guided = false
		to = Walker.heading(keys, _walker.camera.global_basis)
	elif _guided:
		# Stop the guided walk inside the ring. The player can still turn by hand.
		if toward.length() <= (0.52 if _step % 2 else 0.26) and PollenPuffs.aligned(_row, _step, _mode, offset, _walker.rotation.y):
			return Vector3.ZERO
		if toward.length() < 0.14 and _step % 2 == 0:
			toward = _row.puffs[_step / 2]
		to = Vector3(toward.x, 0, toward.y).normalized()
	return to

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), self):
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion or (_rest and (event.is_action(&"ui_accept") or event.is_action(&"interact"))):
		accept_event()
	elif event is InputEventKey and _pending and _mode != Mode.OFF and not _lost and (event.is_action(&"rover_steer_left") \
			or event.is_action(&"rover_steer_right") or event.is_action(&"rover_forward") or event.is_action(&"rover_reverse")):
		accept_event()
	elif event.is_action_pressed(&"interact") and not event.is_action(&"ui_accept"):
		accept_event()
		_press()

func _gui_input(event: InputEvent) -> void:
	if not PlaytestNotes.is_typing() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and _ticket and not _lost and _mode != Mode.OFF and not _panel.get_global_rect().has_point(event.position):
		_press()
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept") and not QuestsUI.other_panel_open(get_tree(), self):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _go:
		return
	_rest = _rest and (Pads.is_anything_down() or Pads.left_stick().length() > DialUI.STICK_REST)
	if not _go.visible and not _back.has_focus() and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree(), self):
		_back.grab_focus()
	if not _pending:
		return
	_age += delta
	var who := GameState.local_player_id
	if _lost and _ticket and GameState.pollen_puffs.get("day") == _day and _slot in GameState.pollen_puffs.done.get(who, []):
		_finish()
		return
	if _age >= PollenPuffs.WAIT or _day != GameClock.get_day_index() or not is_instance_valid(_walker):
		close(PollenPuffs.OVER)
		return
	if not OldShapes.near(GameState, who, _at, PollenPuffs.AREA_M):
		close(PollenPuffs.AWAY)
		return
	if _cart_there():
		if _hint.text != PollenPuffs.CART:
			_before_cart = _hint.text
			_hint.text = PollenPuffs.CART
		_cart_ms += delta * 1000
		if _cart_ms >= PollenPuffs.CART_GRACE_MS and not _waiting:
			close(PollenPuffs.CART)
		return
	if _cart_ms > 0:
		_cart_ms = 0
		if _hint.text == PollenPuffs.CART:
			if _before_cart == "":
				_before_cart = "Let the breeze fill this pot for you." if _mode == Mode.OFF else _cue()
			_hint.text = _before_cart
			_before_cart = ""
	if _waiting or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), self):
		return
	if _view.left.get(_slot) != _at:
		close(PollenPuffs.OVER)
		return
	if _lost or _mode == Mode.OFF:
		return
	_elapsed += delta
	var delay := PollenPuffs.delay(_row, _step, _mode)
	_view.aim(_slot, _row, _step, minf(1, _elapsed / delay))
	var pose: Array = CoopWalkers.out[who]
	var offset := ClaimCase.foot_of(GameState, who) - _at
	if not _rest and PollenPuffs.aligned(_row, _step, _mode, offset, pose[3]):
		_steady += delta
		_hint.text = "Tipping the paddle..." if _step % 2 else "Hold steady. Here it comes!"
		if _elapsed >= delay and _steady >= 0.2:
			_request()
	else:
		_steady = 0
		if not _guided and offset.distance_to(PollenPuffs.goal(_row, _step)) < 0.95:
			_hint.text = "Turn to face the puff." if _step % 2 == 0 else "A little closer to the pot."
		elif not _guided:
			_hint.text = _cue()
