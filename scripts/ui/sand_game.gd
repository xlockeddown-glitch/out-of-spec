extends CanvasLayer

const Rules := preload("res://scripts/world/sand_castles.gd")
const Art := preload("res://scripts/world/sand_view.gd")
const PAT := preload("res://assets/sounds/sand_pat.wav")
const SLUMP := preload("res://assets/sounds/sand_slump.wav")
const FLAG := preload("res://assets/sounds/sand_flag.wav")
var sound := AudioStreamPlayer.new()
var page := Control.new()
var shell: FieldPanel
var message := ScopeTheme.label("", PaperTheme.INK, 22)
var meter := Control.new()
var buttons: Array[Button] = []
var close: Button
var previous: Control
var blocked: bool
var pushed: Dictionary[Vector2i, bool] = {}
var waiting: bool
var showing_plots: bool
var generation: int
var slot: int
var day: int
var turn: int
var helping := -1
var shape: int
var parts: String
var flag: int
var packing: bool
var fill: float
var width: float
var mode: int


func _ready() -> void:
	layer = 90
	add_child(sound)
	page.hide()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(page)
	shell = FieldPanel.build(page, "Sand castles", 680, true, &"castle", PaperTheme.HONEY)
	PaperTheme.paint(shell.body, PaperTheme.HONEY)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shell.body.add_child(message)
	meter.custom_minimum_size.y = 88
	meter.draw.connect(_draw)
	shell.body.add_child(meter)
	close = shell.close_key("Close", dismiss)
	GameState.farm_loaded.connect(dismiss)
	GameState.castles_changed.connect(_refresh_plots)
	CoopSession.lost.connect(dismiss)
	CoopWalkers.forgotten.connect(dismiss)


func dismiss() -> void:
	generation += 1
	packing = false
	pushed.clear()
	if waiting:
		waiting = false
		FarmCommands.cancel_wait()
	if page.visible:
		page.hide()
		RoverController.input_blocked = blocked
		if is_instance_valid(previous) and previous.is_visible_in_tree() and not QuestsUI.other_panel_open(get_tree()):
			previous.grab_focus()


func _exit_tree() -> void:
	dismiss()


func open() -> void:
	if page.visible or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree()):
		return
	previous = get_viewport().gui_get_focus_owner()
	blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	for pad: int in Pads.connected():
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			if absf(Pads.axis_value(pad, axis)) >= DialUI.STICK_REST:
				pushed[Vector2i(pad, axis)] = true
	page.show()
	_plots()


func _page(words: String) -> void:
	showing_plots = false
	message.text = words
	for button: Button in buttons:
		button.hide()
		button.queue_free()
	buttons.clear()
	meter.hide()


func _key(words: String, action: Callable) -> Button:
	var button := FieldPanel.row_key(words, 46)
	button.pressed.connect(func() -> void:
		if not waiting and button.is_visible_in_tree():
			action.call())
	shell.body.add_child(button)
	if buttons.is_empty():
		button.grab_focus()
	buttons.append(button)
	return button


func _plots() -> void:
	_page("")
	for i: int in 4:
		_key("", _pick.bind(i))
	showing_plots = true
	_refresh_plots()


func _refresh_plots() -> void:
	if not showing_plots or not page.visible:
		return
	var plots: Dictionary = GameState.sand_castles.get("plots", {})
	message.text = "Pick a plot." if plots.size() < 4 else Rules.next_free(GameState.sand_castles)
	for i: int in 4:
		var title: String = Rules.SHAPES[plots[i].shape] if plots.has(i) else "Open sand"
		buttons[i].text = "Plot %d    %s" % [i + 1, title]


func _pick(index: int) -> void:
	helping = -1
	slot = index
	day = GameClock.get_day_index()
	turn = Rules.turn(GameState.sand_castles, slot)
	var row: Dictionary = GameState.sand_castles.get("plots", {}).get(slot, {})
	if row.is_empty():
		_page("Pick a bucket.")
		for i: int in 3:
			_key(Rules.SHAPES[i], _bucket.bind(i))
		_key("Other plots", _plots)
	else:
		var names := PackedStringArray()
		for who: String in [row.maker] + row.friends.keys():
			names.append(CoopUI.player_name(who))
		_page("%s by %s" % [Rules.SHAPES[row.shape], ", ".join(names)])
		_key("Other plots", _plots)
		if row.maker == GameState.local_player_id:
			_key("Smooth my castle", _send.bind("smooth"))
		elif Rules.can_help(row, GameState.local_player_id, day):
			for i: int in 2:
				_key(Rules.HELP[i], _help.bind(i))


func _help(part: int) -> void:
	helping = part
	parts = "111"
	_flags()


func _bucket(index: int) -> void:
	shape = index
	mode = MinigameSettings.mode()
	width = 0.11 * MinigameSettings.sweet_factor(mode)
	parts = ""
	if mode == MinigameSettings.Mode.OFF:
		parts = "111"
		_flags()
		return
	_page("Hold to pack. Let go between the two lines.")
	meter.show()
	fill = 0
	var press := _key("Pack part 1 of 3", func() -> void: pass)
	press.button_down.connect(_pack)
	press.button_up.connect(_release)


func _pack() -> void:
	if not packing and page.visible and parts.length() < 3:
		fill = 0
		packing = true


func _process(delta: float) -> void:
	if packing:
		fill = minf(1, fill + delta * MinigameSettings.speed_factor(mode) / 4.0)
		meter.queue_redraw()


func _release() -> void:
	if not packing:
		return
	packing = false
	var grade := 0 if fill < 0.6 - width else (2 if fill > 0.6 + width else 1)
	parts += str(grade)
	sound.stream = PAT if grade == 1 else SLUMP
	sound.play()
	message.text = ["It sat down!", "Just right!", "It grew a belly!"][grade]
	if parts.length() == 3:
		_flags()
	else:
		buttons[0].text = "Pack part %d of 3" % (parts.length() + 1)


func _flags() -> void:
	flag = 0
	var result := "A proud heap!" if not "1" in parts else ("Perfect!" if parts == "111" else "A fine castle!")
	var found := Rules.surprise(GameState.world_seed, day, slot)
	if found >= 0:
		result += " Something small is hiding in the sand. Plant a flag to see it."
	_page("Pick a little flag." if helping >= 0 else result + " Pick a flag.")
	meter.show()
	meter.queue_redraw()
	_key("Next flag", _cycle.bind(1))
	_key("Previous flag", _cycle.bind(-1))
	_key("Plant the pennant", _plant)


func _cycle(step: int) -> void:
	flag = posmod(flag + step, 6)
	buttons[2].text = "Plant the " + String(Rules.FLAGS[flag]).to_lower()
	meter.queue_redraw()


func _plant() -> void:
	_send((str(helping) if helping >= 0 else str(shape) + parts) + str(flag))


func _send(design: String) -> void:
	var stamp := generation
	waiting = true
	message.text = "Waiting for the farm."
	var answer: String = await FarmCommands.request(&"stamp_castle", [slot, day, turn, design])
	if stamp != generation or not is_inside_tree():
		return
	waiting = false
	if answer == "":
		_plots()
		sound.stream = SLUMP if design == "smooth" else FLAG
		sound.play()
		message.text = "Smooth sand again." if design == "smooth" else "Flag planted!"
		var found := Rules.surprise(GameState.world_seed, day, slot)
		if found >= 0 and design != "smooth" and helping < 0:
			message.text += " You found a " + String(Rules.FINDS[found]).to_lower() + "!"
	elif answer in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		_page("No reply yet. Check the plot when the farm catches up.")
		_key("Look at plots", _plots)
	else:
		message.text = answer
		if buttons.size() == 3:
			if design.length() == 5 and turn != Rules.turn(GameState.sand_castles, slot):
				for i: int in 4:
					if not GameState.sand_castles.plots.has(i):
						_key("Move to plot %d" % (i + 1), _move.bind(i))
						break
			_key("Other plots", _plots)


func _move(index: int) -> void:
	slot = index
	turn = Rules.turn(GameState.sand_castles, slot)
	var chosen := flag
	_flags()
	_cycle(chosen)


func _draw() -> void:
	var w := meter.size.x
	if parts.length() == 3:
		for i: int in 6:
			var origin := Vector2(w * (i + 0.5) / 6 - 21, 20)
			if flag == i:
				meter.draw_rect(Rect2(origin - Vector2(14, 10), Vector2(73, 67)), PaperTheme.INK, false, 3)
			var cloth := PackedVector2Array()
			for p: Vector2 in Art.outline(i):
				cloth.append(origin + p * 45 + Vector2(0, 22.5))
			meter.draw_colored_polygon(cloth, Art.COLORS[i])
			cloth.append(cloth[0])
			meter.draw_polyline(cloth, PaperTheme.INK, 2, true)
		return
	meter.draw_rect(Rect2(0, 20, w, 48), Color.WHITE)
	meter.draw_rect(Rect2(w * (0.6 - width), 20, w * width * 2, 48), PaperTheme.GREEN)
	meter.draw_rect(Rect2(0, 38, w * fill, 12), ScopeTheme.GOLD)
	for pos: float in [0.6 - width, 0.6 + width, fill]:
		meter.draw_line(Vector2(w * pos, 10), Vector2(w * pos, 78), PaperTheme.INK, 4)


func _unhandled_input(event: InputEvent) -> void:
	if page.visible and not Controls.for_notes(event) and event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not page.visible or Controls.for_notes(event) or event is InputEventMouse:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()
		return
	var step := 0
	if event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		var key := Vector2i(event.device, event.axis)
		if absf(event.axis_value) < DialUI.STICK_REST:
			pushed.erase(key)
		elif event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] and absf(event.axis_value) >= DialUI.STICK_PUSH and not pushed.has(key):
			pushed[key] = true
			step = int(signf(event.axis_value))
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		step = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		step = 1
	elif not event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
	if step:
		get_viewport().set_input_as_handled()
		if not packing:
			var stops: Array[Button] = buttons.duplicate()
			stops.append(close)
			stops[posmod(stops.find(get_viewport().gui_get_focus_owner()) + step, stops.size())].grab_focus()
