class_name ActionsMenuUI
extends Control
## The pad's actions menu: the verbs that have a key but no button of their own
## (place a stone, check with a block, survey, the bay, quests, skills, co-op).
## LB and RB pressed together open it, and so does F2 (open_actions) on a keyboard,
## which also closes it. D-pad, stick or arrows move; accept picks, cancel closes.
## A pick sends the same named action the key sends, so it does exactly what the
## key does, refusals included. On a keyboard it lists them with no need to
## remember the keys. The rows stand under small headings in a list that scrolls
## with the focus. HERE comes before THE DAY when something is near. END THE DAY has no key and opens
## its own page here (EndDayPage). Each row shows its key at the right end. Bram's bay comes
## right after HERE or the day while the rover is parked in it, and last while it isn't. AUDIT REPORT and TAKE A PICTURE have no key either
## (AuditReportUI, PhotoMode).

## [PLACEHOLDER] Opened by LB and RB together (pad buttons 9 and 10).
const CHORD_TEXT: String = "LB + RB"
## A lone shoulder press waits this long for the other, s.
const CHORD_GRACE_S: float = 0.12
## A set-point nudge waits longer than the chord window, so a press cannot both nudge and open.
const NUDGE_WAIT_S: float = CHORD_GRACE_S + 0.06
## [PLACEHOLDER] words. In the order they are shown.
const ENTRIES: Array[Dictionary] = [
	{ "action": &"place_stone", "label": "PLACE A STONE" },
	{ "action": &"build_mode", "label": "BUILD MODE (structures)" },
	{ "action": &"build_next", "label": "NEXT STRUCTURE" },
	{ "action": &"build_rotate", "label": "ROTATE STRUCTURE" },
	{ "action": &"build_remove", "label": "REMOVE STRUCTURE" },
	{ "action": &"build_repair", "label": "REPAIR STRUCTURE" },
	{ "action": &"check_block", "label": "CHECK WITH A BLOCK" },
	{ "action": &"block_stack", "label": "BUILD A BLOCK STACK" },
	{ "action": &"survey", "label": "SURVEY" },
	{ "action": &"check_battery", "label": "CHECK ROVER BATTERY (FM-3)" },
	{ "action": &"fuel_can", "label": "FUEL CAN" },
	{ "action": &"fuel_can_rack", "label": "TAKE OR STOW FUEL CAN" },
	{ "action": &"dip_fuel_tank", "label": "DIP THE TANK" },
	{ "action": &"calibrate_fuel_gauge", "label": "CALIBRATE FUEL GAUGE" },
	{ "action": &"sell_lin", "label": "SELL TO LIN (at Bram's bay)" },
	{ "action": &"wheel_service", "label": "WHEEL SERVICE (setup on foot, service at Bram's bay)" },
	{ "action": &"open_robots", "label": "ROBOTS (at Bram's bay)" },
	{ "action": &"install_spool", "label": "INSTALL SILK SPOOL" },
	{ "action": &"wrap_encoder", "label": "WRAP ENCODER" },
	{ "action": &"open_loom", "label": "LOOM" },
	{ "action": &"open_quests", "label": "QUESTS" },
	{ "action": &"open_notebook", "label": "FIELD NOTEBOOK (what you have found)" },
	{ "action": &"open_skills", "label": "SKILLS" },
	{ "action": &"open_pets", "label": "PETS" },
	{ "action": &"open_long_list", "label": "KESTREL'S LONG LIST (big things for the yard)" },
	{ "action": &"open_tags", "label": "TAG OUT AN INSTRUMENT" },
	{ "action": &"inventory", "label": "INVENTORY (tool roll)" },
	{ "action": &"open_picker", "label": "CHARACTER AND TRACTOR" },
	{ "action": &"open_coop", "label": "CO-OP" },
	{ "action": &"open_controls", "label": "CONTROLS" },
]
## Opens the page of how good the farm's intervals are (ReliabilityUI), from the row after the audit report's, in every scene.
const RELIABILITY: StringName = &"reliability"
## Ends the day, from the first row. No key is free for it, so the menu is its only way in.
const END_DAY: StringName = &"end_day"
## Opens the photo mode (PhotoMode), from the last row under the panels, in every scene. No key is free for it either.
const PICTURE: StringName = &"take_picture"
## Opens the page of the latest audit (AuditReportUI), from the row before the picture's, in every scene.
const AUDIT_REPORT: StringName = &"audit_report"
## Opens the page of what people said on the phone (MessagesUI), from the row before the audit report's, in every scene.
const MESSAGES: StringName = &"messages"
const FARM_MAP: StringName = &"farm_map"
## [PLACEHOLDER] headings. Each one starts at its action in ENTRIES and runs to the next.
const HERE: String = "HERE"
const DAY_HEADING: String = "THE DAY"
const ROVER_HEADING: String = "ROVER AND FUEL"
const BAY_HEADING: String = "BRAM'S BAY"
const JOBS_HEADING: String = "JOB BOARD"
const HEADINGS: Dictionary[StringName, String] = {
	&"place_stone": "BUILD AND MEASURE",
	&"check_battery": ROVER_HEADING,
	&"sell_lin": BAY_HEADING,
	&"install_spool": "SILK AND LOOM",
	&"open_quests": "PANELS",
}
## [PLACEHOLDER] words. The co-op signals (CoopPing), with a heading of their own under the day's.
const FRIENDS_HEADING: String = "TO YOUR FRIENDS"
## The picture and the color of each heading's group.
const GROUP_LOOKS: Dictionary[String, Array] = {
	HERE: [&"hand", PaperTheme.HONEY],
	DAY_HEADING: [&"moon", PaperTheme.BLUE],
	FRIENDS_HEADING: [&"heart", PaperTheme.PEACH],
	"BUILD AND MEASURE": [&"wrench", PaperTheme.GREEN],
	ROVER_HEADING: [&"truck", PaperTheme.HONEY],
	BAY_HEADING: [&"block", PaperTheme.LILAC],
	"SILK AND LOOM": [&"spool", PaperTheme.LILAC],
	"PANELS": [&"panel", PaperTheme.MINT],
	JOBS_HEADING: [&"paper", PaperTheme.PEACH],
}
const FRIEND_ENTRIES: Array[Dictionary] = [
	{ "action": &"ping_here", "label": "LOOK HERE (the spot in front of you)" },
	{ "action": &"ping_help", "label": "HELP" },
	{ "action": &"ping_wait", "label": "WAIT" },
	{ "action": &"ping_wave", "label": "WAVE" },
]
## The signals over the player, for the zones: LOOK HERE is the farm's only.
const SIGNAL_ACTIONS: Array[StringName] = [&"ping_help", &"ping_wait", &"ping_wave"]
## [PLACEHOLDER] What the menu needs beside its list, and the edge it keeps clear, px.
const CHROME_PX: float = 320.0
## [PLACEHOLDER] The menu's width, px.
const WIDTH: float = 860.0
## The one signal whose key is a mouse button, as the controls guide names it.
const MOUSE_KEYS: Dictionary[StringName, String] = { &"ping_here": "Middle mouse" }
## Bram's standards: one entry for each in his catalog, at the bay.
const BUY_ACTIONS: Array[StringName] = [
	&"buy_1", &"buy_2", &"buy_3", &"buy_4", &"buy_5", &"buy_6", &"buy_7", &"buy_8", &"buy_9"]
## The phone's job offers: one for each offer the board can hold (3, and 2 more behind lab gates).
const JOB_ACTIONS: Array[StringName] = [&"accept_job_1", &"accept_job_2", &"accept_job_3", &"accept_job_4", &"accept_job_5"]
## Hands the keys or the pad to the phone, to turn its pages.
const PHONE_PAGES: StringName = &"phone_pages"
const WHAT_NOW: StringName = &"what_now"
const WHAT_NOW_LABEL: String = "WHAT NOW?"
## The phone's own buttons that the tunnels show too (slice 355): the wrap is the farm's only.
const PHONE_ACTIONS: Array[StringName] = [&"install_spool", &"open_loom"]
## What the dome has, and the tunnels under their phone verbs: no farm verbs there.
const PANEL_ACTIONS: Array[StringName] = [&"open_quests", &"open_skills", &"open_tags", &"inventory", &"open_picker", &"open_coop", &"open_controls"]

## The actions this scene offers.
var offered: Array[StringName] = []
## Sends one action. Replaceable in tests.
var sender: Callable
## A job row names the offer shown when this menu opened.
var pick_job: Callable
## The farm shares the stone key with Build Mode.
var build_label: Callable
## A scene supplies its offers, a check of a particular offer and its normal handler.
var nearby: Callable
var check_here: Callable
var use_here: Callable
var _here: Array[Dictionary] = []
var _near_buttons: Array[Button] = []
var _stick: Vector2
var _wait_for_rest: bool = false
var _accept_down: bool = false
var _title: Label
var _title_sticker: PaperSticker
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _end_day: EndDayPage
var _close_button: Button
## "A picks, B closes.", with the keys of the device whose event opened the
## menu (the chord is the pad, F2 the keyboard), refreshed on a device switch
## while it is open. No settling delay here: Controls.prompt() would wait for
## the device to settle, so the opener's device names the keys at once.
var _hint: Label
var _teach_here: bool = false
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
	var shell: FieldPanel = FieldPanel.build(self, "", WIDTH, false, &"hand", PaperTheme.HONEY)
	_title = shell.title
	_hint = shell.note
	_title_sticker = shell.sticker
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	shell.body.add_child(_scroll)
	_rows = FieldPanel.stack(FieldPanel.ring_room(_scroll), 6)
	resized.connect(_fit)
	# A long job offer takes two lines, which the row knows only once it has its width.
	_rows.minimum_size_changed.connect(_fit)
	_end_day = EndDayPage.new()
	_end_day.finished.connect(close)
	shell.body.add_child(_end_day)
	GameState.farm_loaded.connect(_loaded)
	GameClock.day_started.connect(_on_day_started.unbind(1))
	_close_button = shell.key("", close)
	PaperTheme.tint(_close_button, PaperTheme.PEACH)
	_name_keys()
	hide()


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


## Everything the farm offers: the day's end, the entries, then Bram's standards.
static func farm_actions() -> Array[StringName]:
	var all: Array[StringName] = [END_DAY]
	for entry: Dictionary in ENTRIES:
		all.append(entry["action"])
	all.append_array(BUY_ACTIONS)
	all.append_array(JOB_ACTIONS)
	all.append(&"ping_here")
	all.append_array(SIGNAL_ACTIONS)
	return all


## What the tunnels offer: the phone's buttons there, the panels, the job offers.
static func tunnel_actions() -> Array[StringName]:
	var all: Array[StringName] = PHONE_ACTIONS.duplicate()
	all.append_array(PANEL_ACTIONS)
	all.append_array(JOB_ACTIONS)
	all.append_array(SIGNAL_ACTIONS)
	return all


## The rows, in order, each with the heading it stands under: the day's end (in every
## scene, where it at least says why not), the co-op signals while a friend is in
## (CoopPing), then the entries this scene offers and the job offers. Bram's bay, with his
## standards, is second while the rover is in it and last otherwise: nothing in it works
## anywhere else. A late row waits until it is close enough to be a goal (WithinReach); its key works all along.
func rows() -> Array[Dictionary]:
	var groups: Dictionary[String, Array] = {
		DAY_HEADING: [{ "action": END_DAY, "label": EndDayPage.GET_UP if EndDayPage.asleep() else EndDayPage.TITLE }] }
	if offered.has(&"install_spool"):
		groups[DAY_HEADING].append({"action": WHAT_NOW, "label": WHAT_NOW_LABEL})
		groups[DAY_HEADING].append({"action": &"phone_toggle", "label": "PHONE: TAKE OUT" if GameSettings.put_away() else "PHONE: PUT AWAY"})
		groups[DAY_HEADING].append({"action": &"phone_cards", "label": "PHONE"})
		groups[DAY_HEADING].append({"action": PHONE_PAGES, "label": "PHONE: TURN PAGES"})
	for entry: Dictionary in FRIEND_ENTRIES:
		if offered.has(entry.action) and (CoopPing.together() or entry.action == &"ping_wave"):
			# Alone, the only wave is to the people who live here.
			groups.get_or_add(FRIENDS_HEADING if CoopPing.together() else DAY_HEADING, []).append(entry)
	var heading: String = DAY_HEADING
	# Only Build Mode names the stone key, and then the rows for building belong here on any day.
	var building: String = build_label.call() if build_label.is_valid() else ""
	for entry: Dictionary in ENTRIES:
		heading = HEADINGS.get(entry["action"], heading)
		var group: Array = groups.get_or_add(heading, [])
		if heading == ROVER_HEADING and group.is_empty() and offered.has(&"get_out_in"):
			group.append({ "action": &"get_out_in", "label": "Get out of the rover, or back in" })
		var in_use: bool = building != "" and WithinReach.GROUPS.get(entry.action) == &"build"
		if offered.has(entry["action"]) and (in_use or WithinReach.shown(GameState, entry.action)):
			var label: String = building if entry.action == &"place_stone" else ""
			group.append(entry.merged({"label": label}, true) if label != "" else entry)
	groups[heading].append({ "action": MESSAGES, "label": MessagesUI.TITLE })
	groups[heading].append({ "action": FARM_MAP, "label": FarmMapUI.TITLE })
	for late: Dictionary in [{ "action": AUDIT_REPORT, "label": AuditReportUI.TITLE }, { "action": RELIABILITY, "label": ReliabilityUI.MENU_LABEL }]:
		if WithinReach.shown(GameState, late.action):
			groups[heading].append(late)
	groups[heading].append({ "action": PICTURE, "label": PhotoMode.TITLE })
	if offered.has(&"buy_1") and GameState.tier1_unlocked:
		var catalog: Array[String] = GameState.bram_catalog()
		for i: int in mini(catalog.size(), BUY_ACTIONS.size()):
			groups[BAY_HEADING].append({ "action": BUY_ACTIONS[i],
				"label": "BUY %s (at Bram's bay)" % GameState.instrument_name(catalog[i], true) })
	groups[JOBS_HEADING] = []
	if offered.has(JOB_ACTIONS[0]):
		# One row for each offer on the board, in the board's order: the index the phone's button sends.
		for i: int in mini(GameState.job_board.size(), JOB_ACTIONS.size()):
			groups[JOBS_HEADING].append({ "action": JOB_ACTIONS[i], "offer_id": GameState.job_board[i].id,
				"label": PlayerText.glue("ACCEPT JOB: " + GameState.job_offer_text(GameState.job_board[i])) })
	var order: Array = groups.keys()
	var made: Array[Dictionary] = []
	if nearby.is_valid():
		var here: Array[Dictionary] = _here if visible else nearby.call()
		for offer: Dictionary in here:
			made.append({"action": offer.action, "label": offer.verb, "heading": HERE, "offer": offer})
	if groups.has(BAY_HEADING):
		order.erase(BAY_HEADING)
		var near: int = 1 if made.is_empty() else 0
		order.insert(near if in_the_bay() else order.size(), BAY_HEADING)
	for title: String in order:
		for row: Dictionary in groups[title]:
			made.append(row.merged({ "heading": title }))
	return made


## True while the rover is parked in Bram's bay, on the farm this menu belongs to.
func in_the_bay() -> bool:
	var node: Node = get_parent()
	while node != null:
		var bay := node.get_node_or_null(^"%BramBay") as BramBay
		if bay != null:
			return bay.rover_inside
		node = node.get_parent()
	return false


## The rows' buttons, without the headings between them.
func buttons() -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in _rows.get_children():
		if child is Button:
			found.append(child)
	return found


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
	var motion := event as InputEventJoypadMotion
	if motion != null and motion.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_stick[motion.axis] = motion.axis_value
		if visible and _wait_for_rest:
			_wait_for_rest = _stick.length() > 0.2
			get_viewport().set_input_as_handled()
			return
	var pad := event as InputEventJoypadButton
	if pad == null:
		return
	if pad.button_index == JOY_BUTTON_A:
		if visible and _accept_down and pad.pressed:
			get_viewport().set_input_as_handled()
		_accept_down = pad.pressed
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
	if not Pads.connected().is_empty():
		still_down = Pads.is_button_down(pad.device, JOY_BUTTON_RIGHT_SHOULDER if lb else JOY_BUTTON_LEFT_SHOULDER)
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
		elif event.is_action_pressed(END_DAY) and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
			_show_end_day()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"open_actions"):
		close()
	# No key or pad press reaches the farm behind the menu.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	chord_token += 1
	# A stick held still sends no event, so ask for it: one axis moving must not hide the other.
	var held: Vector2 = Pads.left_stick()
	if held.length() > _stick.length():
		_stick = held
	_wait_for_rest = _stick.length() > 0.2
	_here.clear()
	_near_buttons.clear()
	# No opening event (a test, another panel's pick): the device in use now,
	# unsettled, rather than the settled wording Controls.prompt() waits for.
	if not _pad_keys_from_event:
		_pad_keys = Controls.using_pad()
	_pad_keys_from_event = false
	_focus_before = get_viewport().gui_get_focus_owner()
	_blocked_before = RoverController.input_blocked
	# The stick moves the menu's focus, not the rover.
	RoverController.input_blocked = true
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var first: Button = null
	var heading: String = ""
	for row: Dictionary in rows():
		if row["heading"] != heading:
			heading = row["heading"]
			_rows.add_child(PaperTheme.heading(heading, GROUP_LOOKS[heading][0], GROUP_LOOKS[heading][1]))
		var button: Button = FieldPanel.row_key(row["label"], 42.0)
		PaperTheme.tint(button, (GROUP_LOOKS[heading][1] as Color).lightened(0.35), 16, 14)
		button.set_meta(&"action", row["action"])
		if heading == HERE:
			_here.append(row.offer)
			_near_buttons.append(button)
			button.pressed.connect(_pick_here.bind(button, row.offer))
			_refresh_offer(button, row.offer)
		else:
			button.pressed.connect(_pick.bind(row["action"], row.get("offer_id", "")))
		_add_key_cap(button)
		_rows.add_child(button)
		if first == null:
			first = button
	_teach_here = _pad_keys and not _here.is_empty() and HazardHints.first_time("here|" + GameState.local_player_id)
	_name_keys()
	_title.text = "ACTIONS"
	_title_sticker.show_as(&"hand", PaperTheme.HONEY)
	_end_day.hide()
	_scroll.show()
	_close_button.show()
	_fit()
	show()
	_scroll.scroll_vertical = 0
	(first if first != null else _close_button).grab_focus()


func _loaded() -> void:
	_accept_down = false
	_stick = Vector2.ZERO
	_lb_msec = -1000000
	_rb_msec = -1000000
	if visible:
		close()


## Only change the words and availability in place. Do not chase a new nearest rover.
func _process(_delta: float) -> void:
	if visible and _scroll.visible:
		for i: int in _here.size():
			_refresh_offer(_near_buttons[i], _here[i])


func _refresh_offer(button: Button, offer: Dictionary) -> bool:
	var why: String = check_here.call(offer)
	var words: String = offer.verb if why == "" else "%s (%s)" % [offer.verb, why]
	if button.text != words:
		button.text = words
		button.disabled = why != ""
		FieldPanel.says_why(button)
	return why == ""


func _pick_here(button: Button, offer: Dictionary) -> void:
	if visible and _refresh_offer(button, offer):
		close()
		use_here.call(offer)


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


## The list is as tall as its rows, or as the window leaves room for: then it scrolls.
func _fit() -> void:
	var tall: float = (_rows.get_parent() as Control).get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(tall, maxf(120.0, size.y - CHROME_PX))


## The row's key at its right end, and room for it beside the words.
func _add_key_cap(button: Button) -> void:
	var cap: PanelContainer = ScopeTheme.chip("", NotebookPaper.CLOTH, PaperTheme.TITLE_INK, 18)
	cap.name = "KeyCap"
	cap.add_theme_stylebox_override(&"panel", PaperTheme.tag_box(NotebookPaper.PAPER.lightened(0.6)))
	cap.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	cap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cap.grow_vertical = Control.GROW_DIRECTION_BOTH
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(cap.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(cap)


func _name_cap(button: Button) -> void:
	var cap := button.get_node("KeyCap") as PanelContainer
	var words: String = key_text(button.get_meta(&"action"), _pad_keys)
	(cap.get_child(0) as Label).text = words
	cap.visible = words != ""
	var wide: float = cap.get_combined_minimum_size().x if words != "" else 0.0
	cap.reset_size()
	# reset_size keeps the left edge, so new words would push the cap out of the row. Pin the right one.
	cap.offset_left = -8
	cap.offset_right = -8
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var face: StyleBox = button.get_theme_stylebox(state).duplicate() as StyleBox
		face.content_margin_right = 14.0 + (wide + 6.0 if words != "" else 0.0)
		button.add_theme_stylebox_override(state, face)


## The key that does the same as a row, on the menu's device: "" when this menu is the only way.
static func key_text(action: StringName, pad: bool) -> String:
	if pad:
		return Controls.pad_label(action)
	# Repairing has no key of its own: it is Shift with the take-down key.
	if action == &"build_repair":
		var take: String = Controls.key_label(&"build_remove")
		return "" if take == "" else "Shift+%s" % take
	return MOUSE_KEYS.get(action, Controls.key_label(action))


## The page takes the list's place until the player picks, or the menu closes.
func _show_end_day() -> void:
	_title.text = EndDayPage.TITLE
	_title_sticker.show_as(&"moon", PaperTheme.LILAC)
	_scroll.hide()
	_close_button.hide()
	_end_day.open()


## The day it asked about is over.
func _on_day_started() -> void:
	if visible and _end_day.visible:
		close()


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
	if offered.has(&"buy_1"):
		var change: String = "RS left or right" if _pad_keys else FarmToolbar.pick_hint(1, 6, " or ")
		var use: String = Controls.pad_label(&"interact") if _pad_keys else Controls.key_label(&"interact")
		_hint.text += "  Farm tools: %s to pick, %s to use." % [change, use]
	if _teach_here and _pad_keys:
		_hint.text += "\nWhat's next to you is always at the top."
	_close_button.text = "CLOSE  (%s)" % cancel
	for button: Button in buttons():
		_name_cap(button)


func _pick(action: StringName, offer_id: String = "") -> void:
	if action == END_DAY:
		_show_end_day()
		return
	close()
	if offer_id != "":
		var index: int = JOB_ACTIONS.find(action)
		if pick_job.is_valid():
			pick_job.call(index, offer_id)
			return
		# Scenes that still use the key must never send it for a replacement.
		if index >= GameState.job_board.size() or GameState.job_board[index].id != offer_id:
			return
	if action == &"phone_toggle":
		GameSettings.toggle_phone()
		return
	if action == &"phone_cards":
		SettingsRows.open_phone(self)
		return
	if action in [PHONE_PAGES, WHAT_NOW]:
		for phone: Node in get_tree().get_nodes_in_group(FieldPhoneHUD.PHONE_GROUP):
			if (phone as FieldPhoneHUD).enter_keys():
				if action == WHAT_NOW:
					(phone as FieldPhoneHUD).show_ideas()
				return
		return
	if action == MESSAGES:
		MessagesUI.open_for(self)
		return
	if action == FARM_MAP:
		FarmMapUI.open_for(self)
		return
	if action == AUDIT_REPORT:
		AuditReportUI.open_for(self)
		return
	if action == PICTURE:
		PhotoMode.open_from(self)
		return
	if action == RELIABILITY:
		ReliabilityUI.open_for(self)
		return
	sender.call(action)


## Sends a press and a release of the action, as the key would, one frame on.
func _send(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.call_deferred(&"parse_input_event", event)
