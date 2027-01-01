class_name ShapeUI
extends GatherPanel

const HELP := ["Sweep the dust. Lift the brush over bare stone.", "Tap to puff a loose drift.", "Cracked bits need a second pass."]
var bar: ShapeBar
var _slot: int
var _day: int
var _at: Vector2
var _ticket: int
var _choice := -1.0
var _rest := true
var _aim := Vector2.INF
var _end := -1.0
var _lost := -1.0
var _sent := false  # The score is on its way: only the answer, or giving up on it, ends the round.
var _score: int
var _holds: Dictionary[StringName, bool] = {}  # What holds the brush down: mouse, key, pad.
var _fresh := false  # Pressed since the last frame.
var _tap := false  # Pressed and let go between two frames.
var _item := ""
var _sound := AudioStreamPlayer.new()

func _init() -> void:
	_cancel = &"shape_cancel"

func start(slot: int, day: int, mastered: bool) -> void:
	_slot = slot
	_day = day
	_at = OldShapes.sites(GameState.world_seed, day)[slot]
	_track.custom_minimum_size.y = 150
	_sound.stream = PlaceSounds.MOONS[&"thump"][0]
	_sound.volume_db = -18
	add_child(_sound)
	CoopSession.late_answer.connect(_on_late_answer)
	if mastered:
		_panel.hide()
		_choice = 0
	else:
		_maybe_ready.call_deferred()

## A round to play waits on a still page first, also after a mastered stone's hold.
func _maybe_ready() -> void:
	if _closed:
		return
	_choice = -1
	if MinigameSettings.ask_before_quick() and MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		begin_ready("Brush stone", "%s or click to sweep." % Controls.prompt(&"interact"), _ask.bind(false))
	else:
		_ask(false)

func _ask(quick: bool) -> void:
	if _closed:
		return
	_choice = -1
	_panel.show()
	_track.grab_focus()
	if quick:
		_finish(0)
		return
	_pending = true
	_waiting = FarmCommands.guest
	var mode := MinigameSettings.mode()
	var reply: Variant = await FarmCommands.request(&"shape_start", [_slot, _day, mode, true])
	if not _accepted(reply):
		return
	_ticket = reply.ticket
	if mode == MinigameSettings.Mode.OFF:
		_finish(MiningBar.OFF_SCORE)
		return
	bar = ShapeBar.new(reply.item, reply.band, mode)
	_title.text = OldShapes.VERBS[bar.band]
	for i: int in (2 if bar.band == 3 else bar.band + 1):
		var key := "shape_%d" % i
		if not MinigameSettings.practiced(key):
			_lesson += "\n" + str(HELP[i])
			MinigameSettings.mark_practiced(key)

func _finish(score: int) -> void:
	_hint.text = "Still checking..."
	_sent = true
	_score = score
	_let_go()
	_waiting = FarmCommands.guest
	var reply: Variant = await FarmCommands.request(&"shape_finish" if _pending else &"shape_quick", [_ticket, score] if _pending else [_slot, _day])
	if _closed:
		return
	_waiting = false
	if not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_lost = 0
		_hint.text = "No reply yet. Still checking..."
	else:
		_show(reply)

func _show(reply: Dictionary) -> void:
	if _accepted(reply):
		_pending = false
		_lost = -1
		_item = reply.item
		_title.text = "You found: " + _item
		_hint.text = "%s\n%s %s\nPress %s or tap the picture to put it away." % [
			"It crumbled a little, and this was under it." if reply.missed else OldShapes.NOTES[_item],
			"It's new. You can see it in the sand bed on the farm and in your notebook under Old Shapes." if reply.fresh \
				else "The farm had this one already. It's in the sand bed and in your notebook under Old Shapes.",
			Winnings.words(reply), Controls.prompt(&"interact")]
		_end = 0

## The host's answer to this round's finish, after the wait for it was over.
func _on_late_answer(action: StringName, arguments: Array, answer: Variant) -> void:
	if not _closed and _lost >= 0 and action == &"shape_finish" and arguments == [_ticket, _score] and answer is Dictionary:
		_show(answer)

func _hold(by: StringName, down: bool) -> void:
	if down:
		_holds[by] = true
	else:
		_holds.erase(by)
	_mouse = _holds.has(&"mouse")
	if _held == _holds.is_empty():
		_held = not _held
		_tap = _tap or (_fresh and not _held)
		_fresh = _held

## The release may never reach this page, so nothing stays held.
func _let_go(all: bool = true) -> void:
	for by: StringName in ([&"mouse", &"key", &"pad"] if all else [&"mouse", &"key"]):
		_hold(by, false)
	_tap = false
	_rest = _rest or all
	if all and _choice >= 0:
		close()

func _notification(what: int) -> void:
	if _closed:
		return
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_hold(&"mouse", false)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_let_go(not Pads.outlasts_focus())

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if handle_ready_input(event):
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if _choice >= 0 and (event.is_action_released(&"interact") or (click and not event.pressed)):
		accept_event()
		_ask(true)
		return
	var by: StringName = &"mouse" if click else (&"key" if event is InputEventKey else &"pad")
	if _holds.has(by) and not event.is_pressed() and (click or event.is_action(&"interact") or event.is_action(&"ui_accept")):
		accept_event()
		_hold(by, false)
		return
	if event is InputEventMouseMotion or click:
		if not _track.get_global_rect().has_point(event.position) and not _mouse:
			return
		_aim = (event.position - _track.global_position) / _track.size * Vector2(12, 4) - Vector2.ONE * 0.5
		if not click:
			return
		_track.grab_focus()
	elif event is InputEventJoypadMotion or (event is InputEventKey and event.keycode in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_A, KEY_S, KEY_D, KEY_W]):
		accept_event()
		return
	elif not _track.has_focus() or not (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		return
	accept_event()
	if event.is_pressed() and not event.is_echo():
		if _end >= 1:
			close()
		elif bar and not bar.finished and not _rest:
			_hold(by, true)

func _process(delta: float) -> void:
	if _closed or not _track:
		return
	var who := GameState.local_player_id
	var typing := PlaytestNotes.is_typing()
	if typing:
		_let_go()
	if _closed:
		return
	if not _sent and (_day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at)):
		close()
	elif _choice >= 0:
		_choice += delta
		if _choice >= 0.38:
			_maybe_ready()
	elif tick_ready():
		pass
	elif _lost >= 0:
		_lost += delta
		if _lost > 1 and _slot in GameState.old_shapes.get("done", {}).get(who, []):
			close("This patch is brushed.")
		elif _lost > 5:
			close("No reply yet. This patch may have been saved.")
	elif _end >= 0: # The find stays up until the player puts it away.
		if _end < 2.3:
			_end += delta
			_track.queue_redraw()
	elif bar and not bar.finished and not typing:
		var move := Pads.left_stick()
		if move.length() < DialUI.STICK_REST:
			move = Vector2(int(Pads.is_key_down(KEY_RIGHT) or Pads.is_key_down(KEY_D)) - int(Pads.is_key_down(KEY_LEFT) or Pads.is_key_down(KEY_A)),
				int(Pads.is_key_down(KEY_DOWN) or Pads.is_key_down(KEY_S)) - int(Pads.is_key_down(KEY_UP) or Pads.is_key_down(KEY_W)))
		_rest = _rest and (Pads.is_anything_down() or move != Vector2.ZERO)
		if move != Vector2.ZERO and not _rest:
			_aim = Vector2.INF
		var before := bar.scuffs.size()
		var target := _aim if _aim.is_finite() else bar.brush + (Vector2.ZERO if _rest else move.normalized())
		if _tap:
			bar.tap(target)
		_tap = false
		_fresh = false
		bar.step(delta, target, _held)
		if before != bar.scuffs.size():
			_sound.play()
		_hint.text = ["Hold %s or click to sweep." % Controls.prompt(&"interact") + ("   Puffs %d" % bar.puffs if bar.band in [1, 2] else "") + _lesson,
			"Tap at either edge. Puffs left %d." % bar.puffs, "Hold to lift. Let go inside the band."][bar.stage()]
		_track.queue_redraw()
		if bar.finished:
			_finish(bar.result())

func _stop_game() -> void:
	bar = null

func _draw_track() -> void:
	var size_px := _track.size
	var unit := size_px / Vector2(12, 4)
	_track.draw_rect(Rect2(Vector2.ZERO, size_px), ScopeTheme.TERRA)
	if _track.has_focus():
		_track.draw_rect(Rect2(Vector2.ZERO, size_px).grow(2), ScopeTheme.TEAL, false, 2)
	if _end >= 0:
		_reveal(size_px * 0.5)
		return
	if not bar:
		return
	if bar.stage() == 2:
		_track.draw_rect(Rect2(size_px.x * 0.37, 45, size_px.x * 0.26, 60), ScopeTheme.ENAMEL)
		_track.draw_circle(Vector2(size_px.x * bar.lift, 75), 15, ScopeTheme.CARD_INK)
		return
	for i: int in 48:
		var p := Vector2(i % 12, i / 12) * unit + unit * 0.5
		var bare := i in bar.clean
		_track.draw_circle(p, 17, ScopeTheme.ENAMEL if bare else ScopeTheme.TERRA.lightened(0.22 if i in bar.picture else 0.04))
		if i in bar.picture and not bare:
			_track.draw_arc(p, 15, PI, TAU, 12, ScopeTheme.CARD_INK, 2)
		if i in bar.drift or (bar.stage() == 1 and i % 12 in [0, 11]):
			for y: int in [-4, 4]:
				_track.draw_arc(p + Vector2(0, y), 10, 0, PI, 9, ScopeTheme.CARD_INK, 2)
		if i in bar.cracks and not bare:
			_track.draw_polyline(PackedVector2Array([p - Vector2(6, 12), p + Vector2(5, -2), p + Vector2(-5, 4), p + Vector2(5, 12)]), ScopeTheme.CARD_INK, 2 if bar.cracks[i] < 0 else 5)
		if i in bar.scuffs:
			_track.draw_line(p - Vector2(10, 4), p + Vector2(10, 4), ScopeTheme.CARD_INK, 3)
	var tip := (bar.brush + Vector2.ONE * 0.5) * unit
	_track.draw_line(tip, tip + Vector2(13, -17), ScopeTheme.CARD_INK, 8)
	_track.draw_circle(tip, 10, ScopeTheme.TEAL, _held, -1 if _held else 3)
	_track.draw_line(Vector2.ZERO, Vector2(size_px.x * bar.elapsed / (7 if bar.band == 3 else 12), 0), ScopeTheme.INK, 5)

func _reveal(center: Vector2) -> void:
	var t := _end if bar and bar.band == 3 and not GameSettings.reduced_effects() else 2.3
	var angle := TAU * smoothstep(0, 1.4, t) + sin(t * 22) * 0.09 * sin(PI * smoothstep(1.4, 2.3, t))
	var art: String = ShapeBar.ART[OldShapes.NOTES.keys().find(_item)]
	# Small enough to turn inside the tray, then it grows to fill it.
	var grown := smoothstep(1.1, 1.6, t)
	for i: int in 48:
		if art[i] == "#":
			var p := center + Vector2.DOWN * 35 * (1 - smoothstep(0, 0.55, t)) + (Vector2(i % 12, i / 12) - Vector2(5.5, 1.5)).rotated(angle) * lerpf(13, 25, grown)
			_track.draw_circle(p, lerpf(8, 15, grown), ScopeTheme.ENAMEL)
			if t < 1.2:
				_track.draw_circle(p + Vector2(sin(i * 3), t) * 25 * t, 5 - t * 4, ScopeTheme.GOLD)
