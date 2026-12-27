class_name StrayCaseUI
extends CanvasLayer

var lock := StrayCases.new()
var day: int
var which: int
var shell: FieldPanel
var host := Control.new()
var both: bool
var row := HBoxContainer.new()
var buttons: Array[Button] = []
var message := ScopeTheme.label("", ScopeTheme.INK, 25)
var retry: Button
var swap: Button
var close: Button
var hub: DeimosHub
var previous: Control
var held := Vector2i.ZERO
var sending := false
var finished := false
var guard_until := 0

func _ready() -> void:
	name = "StrayCase"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	hub = get_parent() as DeimosHub
	day = GameClock.get_day_index()
	previous = get_viewport().gui_get_focus_owner()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	shell = FieldPanel.build(host, "Lost property", 850, true)
	shell.body.add_child(ScopeTheme.label(StrayCases.SIGN, ScopeTheme.INK, 22))
	shell.body.add_child(row)
	shell.body.add_child(message)
	swap = shell.key("", _swap)
	retry = shell.key("Send again", _send)
	retry.hide()
	close = shell.close_key("Close", queue_free)
	GameState.farm_loaded.connect(queue_free)
	CoopSession.lost.connect(queue_free)
	# Both the menu and movement actions follow this screen's controller.
	held.x = int(signf(Input.get_axis(&"ui_left", &"ui_right") + Input.get_axis(&"rover_steer_left", &"rover_steer_right")))
	held.y = int(signf(Input.get_axis(&"ui_up", &"ui_down") + Input.get_axis(&"rover_forward", &"rover_reverse")))
	_start()

func _exit_tree() -> void:
	if is_instance_valid(previous) and previous.is_inside_tree() and previous.is_visible_in_tree() and not QuestsUI.other_panel_open(get_tree(), host):
		previous.grab_focus()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		if sending or retry.visible:
			hub._toast("A new day! No answer came for that last case. Two fresh ones are waiting.")
		else:
			hub._toast("A new day! Two fresh cases are waiting for you.")
		queue_free()
	elif get_tree().paused or QuestsUI.other_panel_open(get_tree(), host) or not hub._by_cases() \
			or GameState.place_of(GameState.local_player_id) != Shuttle.DEIMOS:
		queue_free()

func _swap() -> void:
	if both and not lock.count:
		which = 1 - which
		_start()

func _start() -> void:
	for button: Button in buttons:
		row.remove_child(button)
		button.queue_free()
	buttons.clear()
	lock.order = StrayCases.pins(GameState.world_seed, day, which)
	for i: int in lock.order.size():
		var button := Button.new()
		button.flat = true
		button.custom_minimum_size = Vector2(94, 196)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		buttons.append(button)
		button.draw.connect(_draw_pin.bind(button, i))
		button.pressed.connect(_press.bind(i))
	swap.text = "Try %d pins" % StrayCases.SIZES[1 - which]
	swap.visible = both
	message.text = "Press a pin. A cross rules it out until the next click."
	shell.note.text = "Set all %d pins." % buttons.size()
	buttons[buttons.size() / 2].grab_focus()

# The spring compresses as the pin rises. Marks still read without colour.
func _draw_pin(button: Button, i: int) -> void:
	var up := i in lock.up
	var out := i in lock.ruled
	var x := button.size.x * 0.5
	var top := 44.0 if up else 102.0
	var metal := StrayShelf.MINT if up else (ScopeTheme.INK_MUTED if out else StrayShelf.GOLD)
	button.draw_rect(Rect2(0, 70, button.size.x, 15), StrayShelf.CORAL)
	button.draw_rect(Rect2(x - 30, 14, 60, 168), StrayShelf.INK)
	for j: int in 6:
		button.draw_line(Vector2(x - 16, 19 + j * (top - 19) / 6), Vector2(x + 16, 15 + j * (top - 19) / 6), metal, 3)
	button.draw_rect(Rect2(x - 20, top, 40, 52), metal)
	var p := Vector2(x, top + 52)
	button.draw_circle(p, 25, metal)
	button.draw_rect(Rect2(x - 24, top, 48, 7), StrayShelf.CREAM)
	if out:
		for side: int in [-1, 1]:
			var v := Vector2(12, side * 12)
			button.draw_line(p - v, p + v, StrayShelf.INK, 6)
	elif up:
		button.draw_polyline([p + Vector2(-14, 0), p + Vector2(-4, 10), p + Vector2(14, -12)], StrayShelf.INK, 6)
	else:
		button.draw_circle(p, 6, StrayShelf.INK)
	if button.has_focus():
		button.draw_rect(Rect2(Vector2.ZERO, button.size).grow(-4), StrayShelf.CREAM, false, 7)

func _press(i: int) -> void:
	if finished or sending or retry.visible or is_queued_for_deletion():
		return
	swap.hide()
	buttons[i].grab_focus()
	message.text = lock.press(i)
	shell.note.text = "Presses  %s" % SP811.integer(lock.count)
	for button: Button in buttons:
		button.queue_redraw()
	if lock.up.size() == buttons.size():
		_send()

func _send() -> void:
	if sending or finished or is_queued_for_deletion():
		return
	sending = true
	retry.hide()
	buttons[lock.up.back()].grab_focus()
	message.text = "Checking the lock…"
	var allowance: float = GameState.skill_perk("case_presses", GameState.local_player_id)
	var grade: String = StrayCases.grade(buttons.size(), lock.count, allowance)
	var result: Dictionary = await FarmCommands.request(&"open_stray_case", [day, which, lock.presses, grade])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	sending = false
	guard_until = Time.get_ticks_msec() + 400
	if result.get("ok", false):
		finished = true
		close.grab_focus()
		message.text = "Case open (%s). %s" % [result.grade, result.inside]
	elif StrayCases.mask(GameState.stray_cases.get("players", {}).get(GameState.local_player_id, {}), day) & (1 << which):
		# An earlier send was saved and only its answer was lost.
		finished = true
		message.text = "Case open. It was saved the first time."
		close.grab_focus()
	elif result.get("reason", "") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		message.text = "No answer yet. You can send this lock again."
		retry.show()
		retry.grab_focus()
	else:
		finished = true
		row.hide()
		message.text = "The case wasn't saved. " + str(result.get("reason", ""))
		close.grab_focus()

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), host):
		return
	var step := 0
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		if axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		if absf(event.axis_value) < DialUI.STICK_REST:
			held[axis] = 0
			return
		step = int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_PUSH or held[axis] == step:
			get_viewport().set_input_as_handled()
			return
		held[axis] = step
	elif event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		var focus := get_viewport().gui_get_focus_owner() as Button
		if focus != null and host.is_ancestor_of(focus) and (focus in buttons or Time.get_ticks_msec() >= guard_until):
			focus.pressed.emit()
	elif event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_focus_prev"):
		step = -1
	elif event.is_action_pressed(&"ui_right", true) or event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_focus_next"):
		step = 1
	else:
		for action: StringName in [&"open_actions", &"open_pause", &"open_quests", &"open_coop", &"open_skills", &"open_controls", &"inventory", &"open_picker", &"open_tags"]:
			if event.is_action_pressed(action):
				host.hide()
				queue_free()
				return
		# Farm keys must not act behind the lock. F11 still opens a playtest note.
		var key := event as InputEventKey
		if (key != null and key.pressed and key.physical_keycode != KEY_F11 and key.keycode != KEY_F11) \
				or (event is InputEventJoypadButton and event.is_pressed()):
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if step and not event.is_echo():
		var stops: Array = buttons + [swap, retry, close]
		stops = stops.filter(func(b: Button) -> bool: return b.is_visible_in_tree())
		if not stops.is_empty():
			stops[posmod(stops.find(get_viewport().gui_get_focus_owner()) + step, stops.size())].grab_focus()
