class_name HutUI
extends CanvasLayer
## Three Shifts as Chet (Give or Take, part 2), opened from the radio in the dome: his hut on one
## side, with Chet in it to walk about, and what he is standing at on the other. Whoever isn't on
## shift reads the notebook. It shows only the shared state, and every step is a command to the
## host; where Chet stands is this screen's own. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"chet_hut_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const LEVER := Color("#8a1f14")
const BODY: int = 24
const SMALL: int = 22
const ORDER: Array[String] = ["soup", "air", "dish", "door"]
const WALK: Dictionary = { &"rover_forward": Vector2.UP, &"rover_reverse": Vector2.DOWN, &"rover_steer_left": Vector2.LEFT, &"rover_steer_right": Vector2.RIGHT }
const ARROWS: Array[Key] = [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const STICK_LEAST: float = 0.3

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _was_on: bool = false
## The page is new, so the focus starts at its first job.
var _fresh: bool = false
## Where Chet stands, by HutRoom.SPOTS.
var _at: String = "book"
var _panel := PanelContainer.new()
var _picture := SubViewportContainer.new()
var _room := HutRoom.new()
var _hint: Label
var _side := VBoxContainer.new()
var _spots := HBoxContainer.new()
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
## How many of the stops, from the first, are jobs on the page.
var _jobs: int = 0
var _lever: Button
var _close: Button


static func line(key: String) -> String:
	return HutCase.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.hut_stage == "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(HutUI.new())
	return true


## What the radio offers: a shift, or only the notebook.
static func radio_caption() -> String:
	return line("radio_book" if GameState.hut_stage == "done" or HutCase.holder(GameState) != "" else "radio_shift")


## The local player is the one on shift.
static func on_shift() -> bool:
	return GameState.hut_holder != "" and HutCase.holder(GameState) == GameState.local_player_id


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_text(column, line("ui_title"), 30, ScopeTheme.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body: HBoxContainer = _row(column)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_picture(body)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.size_flags_stretch_ratio = 1.1
	body.add_child(_side)
	var footer: HBoxContainer = _row(column)
	_message.custom_minimum_size = Vector2(700, 94)  # Three lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_lever = _footer_button(footer, "lever")
	_lever.add_theme_color_override(&"font_color", LEVER)
	_lever.add_theme_color_override(&"font_focus_color", LEVER)
	_lever.pressed.connect(_job.bind("lever"))
	_close = _footer_button(footer, "close")
	_close.pressed.connect(close)
	get_viewport().size_changed.connect(_fit)
	GameState.hut_changed.connect(_changed)
	GameState.farm_loaded.connect(_changed)
	_fit()
	_refresh()


func _build_picture(parent: Control) -> void:
	var column: VBoxContainer = _column(parent, 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picture.stretch = true
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picture.custom_minimum_size = Vector2(520, 280)
	_picture.gui_input.connect(_picture_input)
	column.add_child(_picture)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_picture.add_child(viewport)
	viewport.add_child(_room)
	_room.walked_to.connect(_visit)
	_hint = _text(column, "", SMALL, ScopeTheme.INK)
	_spots.add_theme_constant_override(&"separation", 8)
	column.add_child(_spots)


func _footer_button(parent: Control, key: String) -> Button:
	var button: Button = PlanBoardUI._button(line("ui_" + key))
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size = Vector2(170, 52)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	return button


func _fit() -> void:
	_panel.custom_minimum_size = get_viewport().get_visible_rect().size.min(Vector2(1424, 884)) - Vector2.ONE * 24


# --- Building -----------------------------------------------------------------------

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(panel)
	var column: VBoxContainer = _column(panel, 7)
	_text(column, title, 26)
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said).replace("± ", "±\u00a0"), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, live: bool = true) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", INK)
	button.set_meta(&"station_key", key)
	button.disabled = not live
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	if live:
		_stops.append(button)
	return button


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	parent.add_child(row)
	return row


static func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## The spot whose shift is on, or the book.
static func _station_of(stage: String) -> String:
	return stage if stage in ORDER else "book"


## Draws the page afresh from the state. Focus stays on the same job, or the one in its place, and
## never falls on the lever because the one before it went away.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.hut_stage
	if stage == "":
		close()
		return
	var on: bool = on_shift()
	if on and not _was_on:
		_at = _station_of(stage)
		_room.go_to(_at)
	elif _was_on and not on:
		_room.steer = Vector2.ZERO
		_at = "book"
		_room.go_to(_at)
	_fresh = _fresh or on != _was_on
	_was_on = on
	_room.show_state(GameState.hut_state, stage)
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var index: int = _stops.find(focused)
	var was: String = str(focused.get_meta(&"station_key", "")) if index >= 0 else ""
	_stops.clear()
	_clear(_side)
	_clear(_spots)
	if on:
		_build_spot(stage)
	else:
		_build_off_shift(stage)
	_jobs = _stops.size()
	_spots.visible = on
	_hint.visible = on
	if on:
		_hint.text = _walk_hint()
		for id: String in ["book", "soup", "air", "dish"] + (["door"] if stage == "door" else []):
			_button(_spots, "at:" + id, line("ui_at_" + id))
	_lever.visible = on
	_lever.disabled = false
	_close.disabled = false
	if on:
		_stops.append(_lever)
	_stops.append(_close)
	var next: Button = _stops[0] if _fresh else button_for(was)
	_fresh = false
	if next == null:
		next = _stops[index] if index >= 0 and index < _jobs else _stops[0]
	next.grab_focus()


## The page for anyone who isn't on shift: the notebook, and the way in.
func _build_off_shift(stage: String) -> void:
	var state: Dictionary = GameState.hut_state
	var on_shift_now: String = HutCase.holder(GameState)
	var card: VBoxContainer = _card(line("ui_book"))
	if stage == "ready":
		# An older farm can start this after he told them about the new job.
		_text(card, line("ui_offer" if GameState.certainty_stage in ["", "called"] else "ui_offer_bought"))
		_text(card, line("ui_offer_ask"))
	else:
		_build_book(card)
	if stage == "done":
		_text(card, line("ui_done"))
	elif on_shift_now != "":
		_text(card, line("ui_taken") % on_shift_now.capitalize(), BODY)
	else:
		if stage != "ready":
			_text(card, line("ui_home" if state.home else "ui_napping"))
		_button(card, "start", line("ui_start" if stage == "ready" else "ui_start_again"))


func _build_book(card: VBoxContainer) -> void:
	for said: String in HutCase.notebook(GameState.hut_state):
		_text(card, said)


## What Chet is standing at: the job there, the sum if it is done, or his opinion if it is early.
func _build_spot(stage: String) -> void:
	var state: Dictionary = GameState.hut_state
	if _at == "book":
		_build_book(_card(line("ui_book")))
	elif _at == "door":
		var card: VBoxContainer = _card(line("ui_door_title"))
		_text(card, line("ui_door"))
		_button(card, "door", line("ui_door_open"))
	else:
		var card: VBoxContainer = _card(line("ui_%s_title" % _at))
		if ORDER.find(_at) > ORDER.find(stage):
			_text(card, line("book_%s_guess" % _at), BODY)
			_text(card, line("not_yet"))
		elif _at == "soup":
			_build_soup(card, state)
		elif _at == "air":
			_build_air(card, state)
		else:
			_build_dish(card, state)
	if stage in ORDER and _at != stage:
		_button(_side, "at:" + stage, line("ui_go_" + stage))


func _build_soup(card: VBoxContainer, state: Dictionary) -> void:
	if state.soup:
		for said: String in HutCase.soup_work(state):
			_text(card, said, BODY)
		return
	var all_odd: bool = state.odd.size() == HutCase.TINS - HutCase.SOUP_TINS
	if not all_odd:
		_text(card, line("ui_soup_ask"))
	var row: HBoxContainer = _row(card)
	if not state.looked:
		_button(row, "scale:look", line("ui_scale_look"))
	elif not state.zeroed:
		_button(row, "scale:zero", line("ui_scale_zero"))
	if state.tin < 0.0:
		_button(row, "scale:tin", line("ui_scale_tin"))
	if row.get_child_count() == 0:
		row.queue_free()
	if state.tins.is_empty():
		_button(card, "scale:all", line("ui_scale_all"))
	var read: Array[String] = []
	if state.looked:
		read.append(line("ui_scale_reads") % SP811.number(0.0 if state.zeroed else state.scale, 2))
	if state.tin >= 0.0:
		read.append(line("ui_tin_reads") % HutCase.reads(state, state.tin))
	if not read.is_empty():
		_text(card, " ".join(read))
	if state.tins.is_empty():
		return
	if not all_odd:
		_text(card, line("ui_odd_ask"))
	var tins: HBoxContainer
	for i: int in HutCase.TINS:
		if i % 4 == 0:
			tins = _row(card)
		var said: String = line("ui_tin") % [i + 1, HutCase.reads(state, state.tins[i])]
		if i in state.odd:
			said = line("ui_tin_tea" if state.tins[i] < HutCase.num("SOUP_MIN") else "ui_tin_screws") % (i + 1)
		_button(tins, "odd:%d" % i, said, not all_odd and i not in state.odd)
	if not all_odd or state.tin < 0.0:
		return
	_text(card, line("ui_total") % HutCase.reads(state, HutCase.soup_total(state)))
	var sums: HBoxContainer = _row(card)
	_button(sums, "sum:none", line("ui_sum_none"))
	_button(sums, "sum:one", line("ui_sum_one"))
	_button(card, "sum:six", line("ui_sum_six"))
	if state.looked and not state.zeroed:
		_button(card, "sum:scale", line("ui_sum_scale") % SP811.number(state.scale, 2))


func _build_air(card: VBoxContainer, state: Dictionary) -> void:
	if state.air:
		_text(card, HutCase.air_work(state), BODY)
		return
	var need: String = SP811.number(HutCase.num("AIR_NEED"), 0)
	_text(card, line("ui_air_ask_clear") if state.duct else line("ui_air_ask") % [SP811.number(HutCase.num("AIR_PLATE"), 0), need])
	_text(card, line("ui_bag_ask") % SP811.number(HutCase.num("BAG_L"), 0))
	var tail: String = "_clear" if state.duct else ""
	for key: String in ["one", "five"]:
		if state.times.has(key + tail):
			_text(card, line("ui_bag_%s_reads" % key) % [SP811.number(state.times[key + tail], 1), SP811.number(HutCase.num("THUMB_S"), 1)])
		else:
			_button(card, "bag:1" if key == "one" else "bag:%d" % int(HutCase.num("BAGS")), line("ui_bag_" + key))
	if state.duct:
		return
	if state.times.has("five"):
		_text(card, HutCase.air_work(state))
	_text(card, line("ui_fan_ask"), BODY)
	var fan: HBoxContainer = _row(card)
	for answer: String in ["fine", "up"]:
		_button(fan, "fan:" + answer, line("ui_fan_" + answer))
	_button(card, "fan:duct", line("ui_fan_duct"))


func _build_dish(card: VBoxContainer, state: Dictionary) -> void:
	if state.locked:
		_text(card, HutCase.dish_work(state), BODY)
		_text(card, line("ui_note_title"), BODY)
		_text(card, line("ui_note"))
		return
	_text(card, line("ui_dish_ask"))
	if state.dish >= 0:
		_text(card, line("ui_dish_reads") % [SP811.integer(state.dish), SP811.integer(state.signal)], 28)
	var crank: HBoxContainer = _row(card)
	for i: int in HutCase.TURNS.size():
		_button(crank, "turn:%d" % HutCase.TURNS[i], line("ui_turn_" + ["back5", "back1", "on1", "on5"][i]))
	for at: Array in state.marks:
		_text(card, line("ui_mark_reads") % [SP811.integer(at[0]), SP811.integer(at[1])])
	if state.marks.size() == 2:
		_button(card, "mark:half", line("ui_mark_half"))
	else:
		_button(card, "mark:mark", line("ui_mark_mark"))
		_button(card, "mark:top", line("ui_mark_top"))
	if not state.marks.is_empty():
		_button(card, "mark:clear", line("ui_mark_clear"))


# --- Doing --------------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Chet is at `id` now, whether he walked or was sent.
func _visit(id: String) -> void:
	if _busy or _closing or not on_shift() or id == _at or id == "door" and GameState.hut_stage != "door":
		return
	_at = id
	_fresh = true
	_message.text = ""
	_refresh()


## Lock the jobs while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	var parts: PackedStringArray = key.split(":")
	if parts[0] == "at":
		_room.go_to(parts[1])
		_visit(parts[1])
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var args: Array = []
	if parts.size() > 1:
		args = [int(parts[1]) if parts[0] in ["odd", "bag", "turn"] else parts[1]]
	var answer: Variant = await _ask(parts[0], args)
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


## Each job by its whole name, so that tests/test_farm_commands.gd can see that a screen asks for it.
func _ask(job: String, args: Array) -> Variant:
	match job:
		"start": return await FarmCommands.request(&"hut_start", args)
		"lever": return await FarmCommands.request(&"hut_lever", args)
		"scale": return await FarmCommands.request(&"hut_scale", args)
		"odd": return await FarmCommands.request(&"hut_odd", args)
		"sum": return await FarmCommands.request(&"hut_sum", args)
		"bag": return await FarmCommands.request(&"hut_bag", args)
		"fan": return await FarmCommands.request(&"hut_fan", args)
		"turn": return await FarmCommands.request(&"hut_turn", args)
		"mark": return await FarmCommands.request(&"hut_mark", args)
		"door": return await FarmCommands.request(&"hut_door", args)
	return ""


func _changed() -> void:
	if not _busy:
		_refresh()


## Closing the screen gives the boots back, however it closes. While a job is still being answered
## this screen can't know yet who has them (it may be the take itself), so it says so then too.
func _exit_tree() -> void:
	_closing = true
	if _busy or on_shift():
		FarmCommands.request(&"hut_leave", [])
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


# --- Walking ------------------------------------------------------------------------

## The keys that walk him: the rover's, without the arrows, which move between the buttons.
static func _walk_keys(action: StringName) -> Array[InputEventKey]:
	var out: Array[InputEventKey] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null and key.physical_keycode not in ARROWS and key.keycode not in ARROWS:
			out.append(key)
	return out


func _walk_hint() -> String:
	if Controls.using_pad():
		return line("ui_walk_pad")
	var names: Array[String] = []
	for action: StringName in [&"rover_forward", &"rover_steer_left", &"rover_reverse", &"rover_steer_right"]:
		var keys: Array[InputEventKey] = _walk_keys(action)
		if keys.is_empty():
			return line("ui_walk_pick")
		names.append(Controls._key_name(keys[0]))
	return line("ui_walk") % " ".join(names)


func _process(_delta: float) -> void:
	if _closing or not on_shift() or _busy or not (get_window().has_focus() or Pads.outlasts_focus()):
		_room.steer = Vector2.ZERO
		return
	var way := Vector2.ZERO
	for action: StringName in WALK:
		for key: InputEventKey in _walk_keys(action):
			if Pads.is_physical_key_down(key.physical_keycode) if key.physical_keycode != 0 else Pads.is_key_down(key.keycode):
				way += WALK[action]
				break
	for pad: int in Pads.connected():
		var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if stick.length() > STICK_LEAST:
			way += stick
	_room.steer = way


func _picture_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not on_shift():
		return
	var id: String = _room.spot_at(click.position)
	if button_for("at:" + id) != null:
		_job("at:" + id)


# --- Keys and pad -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing or event is InputEventJoypadMotion:  # The stick walks Chet.
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	for back: StringName in [&"ui_up", &"ui_left", &"ui_focus_prev"]:
		if event.is_action_pressed(back):
			direction = -1
	for ahead: StringName in [&"ui_down", &"ui_right", &"ui_focus_next"]:
		if direction == 0 and event.is_action_pressed(ahead):
			direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
