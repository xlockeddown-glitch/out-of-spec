class_name ActionsMenuUI
extends Control
## The pad's actions menu: the verbs that have a key but no button of their own
## (place a stone, check with a block, survey, the bay, quests, skills, co-op).
## LB and RB pressed together open it, and so does F2 (open_actions) on a keyboard,
## which also closes it. D-pad, stick or arrows move; accept picks, cancel closes.
## A pick sends the same named action the key sends, so it does exactly what the
## key does, refusals included. On a keyboard it lists them with no need to
## remember the keys.

## [PLACEHOLDER] Opened by LB and RB together (pad buttons 9 and 10).
const CHORD_TEXT: String = "LB + RB"
## A lone shoulder press waits this long for the other, s.
const CHORD_GRACE_S: float = 0.12
## A set-point nudge waits longer than the chord window, so a press cannot both nudge and open.
const NUDGE_WAIT_S: float = CHORD_GRACE_S + 0.06
const TEAL: Color = SkillsUI.TEAL
const TEXT: Color = SkillsUI.TEXT
const DIM: Color = SkillsUI.DIM
## [PLACEHOLDER] words. In the order they are shown.
const ENTRIES: Array[Dictionary] = [
	{ "action": &"place_stone", "label": "PLACE A STONE" },
	{ "action": &"build_mode", "label": "BUILD MODE (structures)" },
	{ "action": &"build_next", "label": "NEXT STRUCTURE" },
	{ "action": &"build_rotate", "label": "ROTATE STRUCTURE" },
	{ "action": &"build_remove", "label": "REMOVE STRUCTURE" },
	{ "action": &"check_block", "label": "CHECK WITH A BLOCK" },
	{ "action": &"block_stack", "label": "BUILD A BLOCK STACK" },
	{ "action": &"survey", "label": "SURVEY" },
	{ "action": &"check_battery", "label": "CHECK ROVER BATTERY (FM-3)" },
	{ "action": &"fuel_can", "label": "FUEL CAN" },
	{ "action": &"fuel_can_rack", "label": "TAKE OR STOW FUEL CAN" },
	{ "action": &"dip_fuel_tank", "label": "DIP THE TANK" },
	{ "action": &"calibrate_fuel_gauge", "label": "CALIBRATE FUEL GAUGE" },
	{ "action": &"sell_lin", "label": "SELL TO LIN (at Bram's bay)" },
	{ "action": &"wheel_service", "label": "WHEEL SERVICE (at Bram's bay)" },
	{ "action": &"open_robots", "label": "ROBOTS (at Bram's bay)" },
	{ "action": &"install_spool", "label": "INSTALL SILK SPOOL" },
	{ "action": &"wrap_encoder", "label": "WRAP ENCODER" },
	{ "action": &"open_loom", "label": "LOOM" },
	{ "action": &"open_quests", "label": "QUESTS" },
	{ "action": &"open_skills", "label": "SKILLS" },
	{ "action": &"open_pets", "label": "PETS" },
	{ "action": &"open_tags", "label": "TAG OUT AN INSTRUMENT" },
	{ "action": &"inventory", "label": "INVENTORY (tool roll)" },
	{ "action": &"open_picker", "label": "CHARACTER AND TRACTOR" },
	{ "action": &"open_coop", "label": "CO-OP" },
	{ "action": &"open_controls", "label": "CONTROLS" },
]
## Bram's standards: one entry for each in his catalog, at the bay.
const BUY_ACTIONS: Array[StringName] = [
	&"buy_1", &"buy_2", &"buy_3", &"buy_4", &"buy_5", &"buy_6", &"buy_7", &"buy_8", &"buy_9"]
## The phone's job offers: one for each offer the board can hold (3, and 2 more behind lab gates).
const JOB_ACTIONS: Array[StringName] = [&"accept_job_1", &"accept_job_2", &"accept_job_3", &"accept_job_4", &"accept_job_5"]
## The phone's own buttons that the tunnels show too (slice 355): the wrap is the farm's only.
const PHONE_ACTIONS: Array[StringName] = [&"install_spool", &"open_loom"]
## What the dome has, and the tunnels under their phone verbs: no farm verbs there.
const PANEL_ACTIONS: Array[StringName] = [&"open_quests", &"open_skills", &"open_tags", &"inventory", &"open_picker", &"open_coop", &"open_controls"]

## The actions this scene offers.
var offered: Array[StringName] = []
## Sends one action. Replaceable in tests.
var sender: Callable
var _rows: VBoxContainer
var _close_button: Button
## "A picks, B closes.", with the keys of the device whose event opened the
## menu (the chord is the pad, F2 the keyboard), refreshed on a device switch
## while it is open. No settling delay here: Controls.prompt() would wait for
## the device to settle, so the opener's device names the keys at once.
var _hint: Label
var _pad_keys: bool = false
## True when the event that is opening the menu has just said its device.
var _pad_keys_from_event: bool = false
var _focus_before: Control
var _blocked_before: bool = false
## When each shoulder went down (msec); far in the past when up.
var _lb_msec: int = -1000000
var _rb_msec: int = -1000000
## Counts every open, so a set-point nudge that is waiting on the chord can
## tell the menu took it.
static var chord_token: int = 0


func _init(actions: Array[StringName] = []) -> void:
	offered = actions


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	if not sender.is_valid():
		sender = _send
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("ACTIONS", TEAL, 30))
	_hint = PlanBoardUI._label("", DIM, 18)
	column.add_child(_hint)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 6)
	column.add_child(_rows)
	_close_button = PlanBoardUI._button("")
	_name_keys()
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(close)
	column.add_child(_close_button)
	hide()


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


## Everything the farm offers: the entries, then Bram's standards.
static func farm_actions() -> Array[StringName]:
	var all: Array[StringName] = []
	for entry: Dictionary in ENTRIES:
		all.append(entry["action"])
	all.append_array(BUY_ACTIONS)
	all.append_array(JOB_ACTIONS)
	return all


## What the tunnels offer: the phone's buttons there, the panels, the job offers.
static func tunnel_actions() -> Array[StringName]:
	var all: Array[StringName] = PHONE_ACTIONS.duplicate()
	all.append_array(PANEL_ACTIONS)
	all.append_array(JOB_ACTIONS)
	return all


## The action each row sends: the entries this scene offers, then Bram's standards.
func rows() -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	if offered.has(&"get_out_in"):
		made.append({ "action": &"get_out_in", "label": "Get out of the rover, or back in" })
	for entry: Dictionary in ENTRIES:
		if offered.has(entry["action"]):
			made.append(entry)
	if offered.has(&"buy_1") and GameState.tier1_unlocked:
		var catalog: Array[String] = GameState.bram_catalog()
		for i: int in mini(catalog.size(), BUY_ACTIONS.size()):
			made.append({ "action": BUY_ACTIONS[i],
				"label": "BUY %s (at Bram's bay)" % GameState.instrument_name(catalog[i], true) })
	if offered.has(JOB_ACTIONS[0]):
		# One row for each offer on the board, in the board's order: the index the phone's button sends.
		for i: int in mini(GameState.job_board.size(), JOB_ACTIONS.size()):
			made.append({ "action": JOB_ACTIONS[i],
				"label": PlayerText.glue("ACCEPT JOB: " + GameState.job_offer_text(GameState.job_board[i])) })
	return made


## The device an event speaks for: 1 pad, 0 keyboard, -1 neither (a release,
## a faint stick drift). Only a press counts, as in Controls.note_event().
static func _event_device(event: InputEvent) -> int:
	if event is InputEventJoypadButton:
		return 1 if (event as InputEventJoypadButton).pressed else -1
	if event is InputEventJoypadMotion:
		return 1 if absf((event as InputEventJoypadMotion).axis_value) >= Controls.STICK_NOTICE else -1
	if event is InputEventKey:
		var key := event as InputEventKey
		return 0 if key.pressed and not key.echo else -1
	if event is InputEventMouseButton:
		return 0 if (event as InputEventMouseButton).pressed else -1
	return -1


## Opens on LB and RB held together; keeps count of the two.
func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	# A switch of device while the menu is open renames its keys at once.
	if visible:
		var device: int = _event_device(event)
		if device >= 0 and (device == 1) != _pad_keys:
			_pad_keys = device == 1
			_name_keys()
	var pad := event as InputEventJoypadButton
	if pad == null:
		return
	var lb: bool = pad.button_index == JOY_BUTTON_LEFT_SHOULDER
	if not lb and pad.button_index != JOY_BUTTON_RIGHT_SHOULDER:
		return
	if not pad.pressed:
		if lb:
			_lb_msec = -1000000
		else:
			_rb_msec = -1000000
		return
	var now: int = Time.get_ticks_msec()
	var other_msec: int = _rb_msec if lb else _lb_msec
	if lb:
		_lb_msec = now
	else:
		_rb_msec = now
	# The other shoulder must have gone down just before, and still be down.
	var in_time: bool = now - other_msec <= int(CHORD_GRACE_S * 1000.0)
	var still_down: bool = true
	if not Input.get_connected_joypads().is_empty():
		still_down = Input.is_joy_button_pressed(pad.device, JOY_BUTTON_RIGHT_SHOULDER if lb else JOY_BUTTON_LEFT_SHOULDER)
	if in_time and still_down and not visible and not QuestsUI.other_panel_open(get_tree(), self):
		get_viewport().set_input_as_handled()
		_pad_keys = true
		_pad_keys_from_event = true
		open()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		# The key's way in, with the chord's guard: not over another panel.
		if event.is_action_pressed(&"open_actions") and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			# F2 is a key, whatever device the player used before it.
			_pad_keys = false
			_pad_keys_from_event = true
			open()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"open_actions"):
		close()
	# No key or pad press reaches the farm behind the menu.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	chord_token += 1
	# No opening event (a test, another panel's pick): the device in use now,
	# unsettled, rather than the settled wording Controls.prompt() waits for.
	if not _pad_keys_from_event:
		_pad_keys = Controls.using_pad()
	_pad_keys_from_event = false
	_focus_before = get_viewport().gui_get_focus_owner()
	_blocked_before = RoverController.input_blocked
	# The stick moves the menu's focus, not the rover.
	RoverController.input_blocked = true
	_name_keys()
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var first: Button = null
	for row: Dictionary in rows():
		var button: Button = PlanBoardUI._button(row["label"])
		button.set_meta(&"action", row["action"])
		button.pressed.connect(_pick.bind(row["action"]))
		_rows.add_child(button)
		if first == null:
			first = button
	show()
	(first if first != null else _close_button).grab_focus()


func close() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before
	hide()
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()
	elif _close_button.has_focus():
		_close_button.release_focus()


## The pick and close keys of the menu's device: A and B on a pad, Space and
## Esc on a keyboard, read from the InputMap for that device only.
func _name_keys() -> void:
	var pick: String = Controls.pad_label(&"ui_accept") if _pad_keys else Controls.key_label(&"ui_accept")
	var cancel: String = Controls.pad_label(&"ui_cancel") if _pad_keys else Controls.key_label(&"ui_cancel")
	if pick == "":
		pick = Controls.key_label(&"ui_accept")
	if cancel == "":
		cancel = Controls.key_label(&"ui_cancel")
	_hint.text = "%s picks, %s closes." % [pick, cancel]
	_close_button.text = "CLOSE  (%s)" % cancel


func _pick(action: StringName) -> void:
	close()
	sender.call(action)


## Sends a press and a release of the action, as the key would, one frame on.
func _send(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.call_deferred(&"parse_input_event", event)
