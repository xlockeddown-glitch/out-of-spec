class_name EggUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const CAPTIONS := [
	"She's checking your work.", "She takes the credit.", "You may keep the wooden one.",
	"One eye stays on the brake.", "She counts the egg twice.", "She lets you off with a nod.",
	"She was rooting for the cup.", "The cup passes inspection.", "She checks under the egg.",
	"She signs off with one foot.", "Your shift is over. Hers isn't.", "She saw that. Both eyes."]

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _ticket := 0
var _mode: int
var _level: int
var _lost := false
var _rest := true
var _axes: Dictionary[int, int] = {}
var _age := 0.0
var _row: Dictionary
var _lane := 0
var _brakes: Array[int] = []
var _tested := [false, false]
var _missed := [false, false]
var _released := [false, false]
var _picks := 0
var _rolling := ""
var _time := 0.0
var _return_in := 0.0
var _view := SubViewport.new()
var _nest := EggRunsView.Nest.new()
var _sound := AudioStreamPlayer.new()
var _tabs := HBoxContainer.new()
var _dial := HBoxContainer.new()
var _wheel := Control.new()
var _test: Button
var _real: Button
var _back: Button
var _compact: bool
var _retry := false
var _retry_in := 0.0

func _init() -> void:
	_cancel = &"egg_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	_at = EggRuns.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	add_child(_sound)
	add_child(_view)
	_view.add_child(_nest)
	if not _at.is_finite():
		close.call_deferred(EggRoll.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_compact = size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(820, size.x * center.anchor_right - 14), minf(650, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 6, 19, 11 if _compact else 21))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 5 if _compact else 10)
	var header := _title.get_parent()
	header.get_child(1).free()
	_title.text = "The Egg Run"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 19 if _compact else 31)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_title.visible = not _compact
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if _compact else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.focus_mode = FOCUS_NONE
	_track.custom_minimum_size.y = 52
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	stack.move_child(_hint, 2)
	stack.add_child(_tabs)
	for i: int in 2:
		_button(_tabs, "Dots" if not i else "Dashes", _select.bind(i))
	stack.add_child(_dial)
	_button(_dial, "Turn left / looser", _turn.bind(-1))
	_dial.add_child(_wheel)
	_wheel.custom_minimum_size = Vector2(111, 48) if _compact else Vector2(180, 82)
	_wheel.draw.connect(_draw_wheel)
	_button(_dial, "Turn right / firmer", _turn.bind(1))
	var rolls := HBoxContainer.new()
	stack.add_child(rolls)
	_test = _button(rolls, "Roll the wooden egg", _roll.bind("wood"))
	_real = _button(rolls, "", _release)
	_back = _button(stack, "Close", close)
	_request()

func _button(row: Container, words: String, pressed: Callable) -> Button:
	var key := PaperPanel.button(words, pressed)
	key.custom_minimum_size.y = 29 if _compact else 42
	key.add_theme_font_size_override(&"font_size", 14 if _compact else 19)
	row.add_child(key)
	return key

# Each row is one line to a stick or arrow keys. Left to itself, the wide wheel sends "right" to another row.
func _focus(key: Button) -> void:
	var rows: Array[Array] = []
	for line: Array in [_tabs.get_children(), [_dial.get_child(0), _dial.get_child(2)], [_test, _real], [_back]]:
		line = line.filter(func(each: Button) -> bool: return each.is_visible_in_tree())
		if line:
			rows.append(line)
	for y: int in rows.size():
		for x: int in rows[y].size():
			var from: Button = rows[y][x]
			for side: Array in [[SIDE_LEFT, y, x - 1], [SIDE_RIGHT, y, x + 1], [SIDE_TOP, y - 1, x], [SIDE_BOTTOM, y + 1, x]]:
				var line: Array = rows[clampi(side[1], 0, rows.size() - 1)]
				from.set_focus_neighbor(side[0], from.get_path_to(line[clampi(side[2], 0, line.size() - 1)]))
	key.grab_focus()

func _picture() -> void:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_track.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.size = Vector2i(1024, 520)
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	picture.texture = _view.get_texture()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.95
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PaperPanel.PAPER
	camera.environment.ambient_light_energy = 0.57
	_view.add_child(camera)
	camera.position = Vector3(1.32, 2.83 if _nest.paired else 2.08, 4)
	camera.look_at(Vector3(0.49, 0.88, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-47, -28, 0)
	light.light_energy = 0.62
	_view.add_child(light)

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or EggRuns.place(GameState, _slot, _day) != _at):
		close(EggRoll.LATER)

func _request() -> void:
	_waiting = true
	_pending = true
	_lost = false
	for part: Control in [_tabs, _dial, _test, _real]:
		part.hide()
	_focus(_back)
	_hint.text = "Still checking..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"egg_finish" if _ticket else &"egg_start",
		[_ticket, _picks] if _ticket else [_slot, _day, _mode, _page_id])
	if _closed or not _pending:
		_waiting = false
		return
	if _ticket and reply is Dictionary and reply.get("wait_ms", 0) > 0:
		_retry_in = reply.wait_ms / 1000.0
		_hint.text = reply.reason
		return
	_waiting = false
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. The egg may be in." if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and reply.reason == EggRoll.LATER:
			_pending = false
			return
		_real.disabled = false
		_retry = true
		_real.text = "Ask again" if _lost else "Try again"
		_real.show()
		_focus(_real)
	elif _ticket:
		_finish()
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_level = reply.level
		_mode = reply.mode
		_row = EggRoll.deal(GameState.world_seed, _day, _slot)
		for lane: Dictionary in _row.lanes:
			_brakes.append(lane.start)
		_nest.build(_row, true, false)
		_picture()
		_tabs.visible = _nest.paired and _mode != Mode.OFF
		_dial.visible = _mode != Mode.OFF
		_test.visible = _dial.visible
		_real.show()
		_select(0)
		_focus(_test if _test.visible else _real)

# Four days of nests go by before a line comes round again.
static func caption(day: int, slot: int) -> String:
	return CAPTIONS[(day * EggRuns.COUNT + slot) % CAPTIONS.size()]

func _finish() -> void:
	_lost = false
	_pending = false
	_real.hide()
	_hint.text = caption(_day, _slot)
	_focus(_back)
	_play(5)

func _play(id: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = EggRoll.sound(id)
		_sound.play()

func _select(i: int) -> void:
	if _rolling != "" or _released[i] or _waiting or (_rest and i != 0):
		return
	_lane = i
	_return_in = 0
	_nest.wood.position = _nest.stop(i, EggRoll.START)
	_nest.wood.rotation.z = 0
	_nest.wood.show()
	if not GameSettings.reduced_effects():
		_nest.watch(_nest.wood.position)
	for j: int in _brakes.size():
		var tab := _tabs.get_child(j) as Button
		tab.text = ("Dots" if not j else "Dashes") + ("   Done" if _released[j] else ("   In use" if i == j else ""))
		tab.disabled = _released[j]
		# The same mint and red as the two wheels on the catcher.
		_paint(tab, (EggRunsView.RED if j else EggRunsView.ENAMEL).lerp(PaperPanel.PAPER, 0.4 if i == j else 0.75))
	_hint.text = EggRoll.HINT.cup if _tested[i] else "Try the wooden egg."
	if _mode == Mode.OFF:
		_hint.text = ""
	_update()

func _update() -> void:
	_nest.set_brake(_lane, _brakes[_lane], _tested[_lane])
	_real.disabled = _mode != Mode.OFF and not _tested[_lane]
	_real.text = "Let the egg roll" if _mode == Mode.OFF else ("Try the wooden egg first" if _real.disabled else "Let the real one go")
	# The lit button is the next good step, in the yellow of the good marks.
	_paint(_real, NotebookSticker.COLOURS[3] if not _real.disabled else PaperPanel.off_fill())
	_wheel.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _paint(key: Button, face: Color) -> void:
	for state: String in ["normal", "hover", "disabled"]:
		key.add_theme_stylebox_override(state, ScopeTheme.box(face.lightened(0.12) if state == "hover" else face, PaperPanel.STAMP, 2, 9, 5))

func _turn(step: int) -> void:
	if _rest or _rolling != "" or not _dial.visible or _brakes[_lane] + step not in range(1, 6):
		return
	_brakes[_lane] += step
	_tested[_lane] = false
	_select(_lane)
	_play(0)

func _release() -> void:
	if _rest or _waiting or _rolling != "" or not _real.visible:
		return
	if _retry:
		_retry = false
		_request()
	elif _mode == Mode.OFF:
		_nest.wood.hide()
		for i: int in _brakes.size():
			_nest.set_brake(i, _row.lanes[i].low, true)
			_nest.eggs[i].show()
		_nest.watch(_nest.eggs.back().position)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		_request()
	elif _tested[_lane]:
		_roll("real")

func _roll(kind: String) -> void:
	if _rest or _rolling != "" or not _test.visible or (kind == "real" and not _tested[_lane]):
		return
	_rolling = kind
	_time = 0
	_return_in = 0
	_nest.wood.visible = kind != "real"
	_nest.eggs[_lane].visible = kind != "wood"
	_hint.text = "Rolling..."
	_play(4 if kind == "check" else 1)
	_move(1 if GameSettings.reduced_effects() else 0)

func _move(fraction: float) -> void:
	var egg := _nest.eggs[_lane] if _rolling == "real" else _nest.wood
	var t := EggRoll.travel(_row.lanes[_lane], _brakes[_lane], fraction)
	egg.position = _nest.stop(_lane, t)
	egg.rotation.z = -t * _nest.length / 0.12
	if _rolling == "check":
		_nest.eggs[0].position.x = _nest.stop(0, EggRoll.END.cup).x + 0.072
		egg.position.x -= 0.072 * fraction
		if not GameSettings.reduced_effects():
			var dip := smoothstep(0, 0.14, fraction) - smoothstep(0.14, 0.38, fraction)
			_nest.hen.head.position = EggRunsView.Paws.Art.NECK.hen + Vector3(0, -2.9, -1.4) * dip
	_nest.watch(egg.position)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _land() -> void:
	var kind := _rolling
	_rolling = ""
	var result := EggRoll.land(_row.lanes[_lane], _brakes[_lane])
	_play(3 if result == "far" else 2)
	if kind == "wood":
		_tested[_lane] = result == "cup"
		_missed[_lane] = _missed[_lane] or not _tested[_lane]
		_hint.text = EggRoll.HINT[result]
		_return_in = 0.85
		_update()
		return
	if kind == "real" and _nest.tiny:
		_roll("check")
		return
	_released[_lane] = true
	if _nest.paired and not _released[1 - _lane]:
		_select(1 - _lane)
		_test.grab_focus()
		return
	for brake: int in _brakes:
		_picks = _picks * 10 + brake
	_request()

func _draw_wheel() -> void:
	if _brakes.is_empty():
		return
	var scale_by := _wheel.size.y / 82
	var center := Vector2(_wheel.size.x * 0.5, _wheel.size.y - 7 * scale_by)
	_wheel.draw_set_transform(center, 0, Vector2.ONE * scale_by)
	var ink := PaperPanel.INK
	_wheel.draw_arc(Vector2.ZERO, 41, -2.82, -0.32, 32, NotebookPaper.RULE, 17, true)
	for i: int in range(1, 6):
		var dir := Vector2.UP.rotated((i - 3) * 0.55)
		if EggRoll.marked(_level, _mode, _missed[_lane]) and EggRoll.land(_row.lanes[_lane], i) == "cup":
			_wheel.draw_circle(dir * 42, 9, NotebookSticker.COLOURS[3], true, -1, true)
			_wheel.draw_circle(dir * 42, 9, PaperPanel.STAMP, false, 1.5, true)
		_wheel.draw_line(dir * 36, dir * 49, ink, 4, true)
		if _level < EggRoll.UNNUMBERED:
			_wheel.draw_string(ScopeTheme.body_font(), dir * 63 + Vector2(-6, 6), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
		if i == _brakes[_lane]:
			_wheel.draw_line(Vector2.ZERO, dir * 31, ink, 7, true)
	_wheel.draw_circle(Vector2.ZERO, 7, PaperPanel.STAMP, true, -1, true)

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		if _rest or absf(event.axis_value) < DialUI.STICK_PUSH or _axes.get(event.axis) == way:
			accept_event()
		else:
			_axes[event.axis] = way
	elif _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()

# A button takes Space or A but lets it through, and the farm would answer "Get in the rover first."
func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _real:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	if _pending and (_lost or _waiting) and _ticket and _day == GameState.egg_runs.get("day") and _slot in GameState.egg_runs.done.get(who, []):
		_finish()
	var timed_out := _age >= EggRoll.WAIT and _pending and not (_waiting and _ticket)
	if timed_out or _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close(EggRoll.LATER if _pending else "")
	elif _pending and _retry_in > 0:
		_retry_in -= delta
		if _retry_in <= 0:
			_request()
	elif _rolling != "":
		_time += delta
		var fraction := minf(1, _time / (1.85 if _rolling == "real" else 1.5))
		if not GameSettings.reduced_effects():
			_move(fraction)
		if fraction >= 1:
			_land()
	elif _return_in > 0:
		_return_in -= delta
		if _return_in <= 0:
			_nest.wood.position = _nest.stop(_lane, EggRoll.START)
			_nest.wood.rotation.z = 0
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
