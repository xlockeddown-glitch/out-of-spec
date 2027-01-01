extends CanvasLayer

const View: GDScript = preload("res://scripts/world/kite_view.gd")
var view: View
var host := Control.new()
var picker: FieldPanel
var stops: Array[Button] = []
var pushed: Dictionary[int, bool] = {}
var left: Button
var right: Button
var info: Label
var meter: Control
var busy: bool = false
var launch_requested: bool = false
var who: String
var started: int
var next_send: int

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	who = GameState.local_player_id
	var held: Vector2 = Pads.left_stick()
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		if absf(held[axis]) >= DialUI.STICK_REST:
			pushed[axis] = true
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	GameState.farm_loaded.connect(queue_free)
	picker = FieldPanel.build(host, "Fly a kite", minf(600, get_viewport().get_visible_rect().size.x - 36), false, &"kite", PaperTheme.BLUE)
	PaperTheme.paint(picker.body, PaperTheme.BLUE)
	picker.body.add_child(ScopeTheme.label("Lean against the wind. Keep the dot in the box.", PaperTheme.INK, 20))
	var designs: Dictionary = Kites.designs()
	for id: String in designs:
		var design: Array = designs[id]
		var button := ScopeTheme.button(design[0])
		button.disabled = not Kites.owned(GameState, who, id)
		if button.disabled:
			button.text += "    " + str(design[1])
		else:
			button.pressed.connect(_start.bind(id))
			stops.append(button)
		picker.body.add_child(button)
	stops.append(picker.close_key("Close", queue_free))
	stops.front().grab_focus()

func _start(id: String) -> void:
	if busy or view.flight != null:
		return
	busy = true
	launch_requested = true
	var reason: String = await FarmCommands.request(&"start_kite", [id])
	busy = false
	if not is_inside_tree():
		return
	if reason != "" or not GameState.kite_air.has(who):
		GameState.phone_message.emit(reason)
		queue_free()
		return
	var air: Dictionary = GameState.kite_air[who]
	view.flight = Kites.new()
	view.flight.wind = air.wind
	started = Time.get_ticks_msec()
	next_send = started + 1000
	picker.panel.hide()
	left = ScopeTheme.button("Left")
	right = ScopeTheme.button("Right")
	info = Label.new()
	meter = Control.new()
	var bar := PanelContainer.new()
	PaperTheme.paint(bar, PaperTheme.BLUE)
	host.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.position.y -= 88  # clear of the one-line message at the very bottom
	var column := FieldPanel.stack(bar, 6)
	column.add_child(info)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(meter)
	meter.custom_minimum_size = Vector2(430, 48)
	meter.draw.connect(_draw_meter)
	var keys := FieldPanel.side_by_side(column)
	var stop := ScopeTheme.button("Stop")
	stop.pressed.connect(queue_free)
	for key: Button in [left, right, stop]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		keys.add_child(key)

func _draw_meter() -> void:
	var f: Kites = view.flight
	if f == null:
		return
	var half: float = meter.size.x * 0.5
	meter.draw_line(Vector2(0, 34), Vector2(2 * half, 34), View.INK, 3)
	meter.draw_rect(Rect2(half * (1 - Kites.MIDDLE), 22, 2 * half * Kites.MIDDLE, 24), View.INK, false, 3)
	meter.draw_circle(Vector2(half * (1 + f.side), 34), 11, View.INK)
	meter.draw_circle(Vector2(half * (1 + f.side), 34), 8, View.SUN)
	var ahead: int = f.gust(Kites.LEAD)
	if ahead:
		var tip := Vector2(half + ahead * 30, 10)
		var back := Vector2(-ahead * 15, 0)
		meter.draw_line(tip + 4 * back, tip, View.INK, 4)
		meter.draw_colored_polygon([tip, tip + back + Vector2.UP * 10, tip + back + Vector2.DOWN * 10], View.INK)

func lean() -> float:
	if PlaytestNotes.is_typing():
		return 0.0
	if left.button_pressed or right.button_pressed:
		return float(right.button_pressed) - float(left.button_pressed)
	var move: float = Input.get_axis(&"rover_steer_left", &"rover_steer_right")
	return move if move != 0 else Input.get_axis(&"ui_left", &"ui_right")

func _process(_delta: float) -> void:
	if get_tree().paused or QuestsUI.other_panel_open(get_tree(), host) or Kites.storm(GameState) or who != GameState.local_player_id or not Kites.near_rack(GameState, who):
		queue_free()
		return
	if busy:
		return
	var f: Kites = view.flight
	if f == null:
		var paid: int = Kites.paid(GameState, who, GameClock.get_day_index())
		picker.note.text = Kites.FUN if paid == Kites.DAILY else "%s wind. %s." % [Kites.WINDS[Kites.current(GameState.world_seed)], "1 paid flight left" if Kites.DAILY - paid == 1 else "%d paid flights left" % (Kites.DAILY - paid)]
		return
	if not GameState.kite_air.has(who):
		queue_free()
		return
	var now: int = Time.get_ticks_msec()
	f.step((now - started) * 0.001 - f.age, lean())
	meter.queue_redraw()
	info.text = "%s    %d meters    %d s    %s  Stop" % [Kites.WINDS[f.wind], roundi(f.height), maxi(0, ceili(Kites.SECONDS - f.age)), Controls.prompt(&"ui_cancel")]
	if now - started >= Kites.SECONDS * 1000:
		busy = true
		var result: String = await FarmCommands.request(&"land_kite", [roundi(f.best)])
		GameState.phone_message.emit(result)
		if is_inside_tree():
			queue_free()
	elif now >= next_send:
		next_send = now + 1000
		FarmCommands.request(&"steer_kite", [roundi(f.side * 100), roundi(f.height)])

func _input(event: InputEvent) -> void:
	if Controls.for_notes(event) or event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
	if view.flight != null or busy:
		return
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) < DialUI.STICK_REST:
			pushed.erase(event.axis)
		if absf(event.axis_value) < DialUI.STICK_PUSH or pushed.has(event.axis):
			return
		pushed[event.axis] = true
	var index: int = PadPlace.button_index(stops, get_viewport().gui_get_focus_owner())
	if event.is_action_pressed(&"ui_accept") and index >= 0:
		stops[index].pressed.emit()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up"):
		stops[posmod(index + (1 if event.is_action_pressed(&"ui_down") else -1), stops.size())].grab_focus()

func _exit_tree() -> void:
	if is_instance_valid(view):
		view.flight = null
	# The launch can still be on its way after the wait ran out.
	if who == GameState.local_player_id and (GameState.kite_air.has(who) or (launch_requested and FarmCommands.guest)):
		FarmCommands.request(&"stop_kite")
