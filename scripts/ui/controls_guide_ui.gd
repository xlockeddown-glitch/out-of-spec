class_name ControlsGuideUI
extends Control
## The controls guide: every verb in plain English, grouped, with its key and its
## pad button, read from the InputMap (Controls). F1 opens and closes it, or the
## pad's actions menu (LB + RB, then CONTROLS). The keys of the device in use are the
## bright ones.
## It never opens over another panel (the minigames too), and while it is open no
## key or pad press reaches the farm behind it, and the rover and the walker stand
## still. The pad scrolls it with the D-pad or stick.

const TEAL: Color = PaperTheme.GOOD
const TEXT: Color = PaperTheme.INK
const DIM: Color = PaperTheme.MUTED
## [PLACEHOLDER] words.
const TITLE: String = "CONTROLS"
## Filled with the actions menu's key (F2) and ActionsMenuUI.CHORD_TEXT.
const CHORD_LINE: String = "%s, or %s together on a pad, opens the actions menu: the verbs that have no button of their own."
## How fast the D-pad, the stick or the arrow keys scroll it, px per second
## (the stick scrolls slower the less it is pushed).
const SCROLL_SPEED: float = 600.0
## [PLACEHOLDER] The wheel, a touchpad or a scrollbar drag snaps only once the
## scroll has not moved for this long, s, so small steps add up first.
const SNAP_SETTLE_S: float = 0.2
## Every row and group title is this tall, with no gap, so the list scrolls a whole
## row at a time (a multiple of 3, so it stays whole at 1280x720 too: the UI is
## drawn at 1920x1080 and scaled).
const ROW_H: int = 30
## Rows shown at once: as many whole ones as the screen has room for, up to this.
const VISIBLE_ROWS: int = 20
## [PLACEHOLDER] What the guide needs beside its list, and the edge it keeps clear, px.
const CHROME_PX: float = 330.0
## [PLACEHOLDER] The groups, in the order shown. Each line is a verb and its action;
## "actions" is a run of actions shown as one line (the buy keys).
const GROUPS: Array[Dictionary] = [
	{ "title": "DRIVING", "lines": [
		{ "verb": "Drive forward", "action": &"rover_forward" },
		{ "verb": "Reverse", "action": &"rover_reverse" },
		{ "verb": "Steer left", "action": &"rover_steer_left" },
		{ "verb": "Steer right", "action": &"rover_steer_right" },
		{ "verb": "Re-zero the steering", "action": &"rover_zero_steering" },
		{ "verb": "Lights low or on (tunnels; automatic on the farm)", "action": &"rover_lights" },
		{ "verb": "Swap farm and dome", "action": &"swap_scene" },
		{ "verb": "Use what is in front of you", "action": &"interact" },
	] },
	{ "title": "ON FOOT", "lines": [
		{ "verb": "Get out of the rover, or back in", "action": &"get_out_in" },
		{ "verb": "Walk (forward, left, back, right)", "move": [
			&"rover_forward", &"rover_steer_left", &"rover_reverse", &"rover_steer_right"] },
		{ "verb": "Run (tires you only in caves and other on-foot areas)", "action": &"walk_run" },
		{ "verb": "Jump (on the moons)", "action": &"rover_till" },
		{ "verb": "Tether on or off (moons: flat steps, no jump)", "action": &"moon_tether" },
	] },
	{ "title": "FARMING", "lines": [
		{ "verb": "Drill, till, plant or harvest", "action": &"rover_till" },
		{ "verb": "Next seed", "action": &"cycle_seed" },
		{ "verb": "Set point down", "action": &"setpoint_down" },
		{ "verb": "Set point up", "action": &"setpoint_up" },
		{ "verb": "Survey for ore (Ice Caves: read the probe)", "action": &"survey" },
		{ "verb": "Check against a block", "action": &"check_block" },
		{ "verb": "Build a block stack", "action": &"block_stack" },
	] },
	{ "title": "BUILDING AND STONE", "lines": [
		{ "verb": "Dig with a shovel or tractor digger", "action": &"rover_dig" },
		{ "verb": "Fill with a shovel or tractor digger", "action": &"rover_fill" },
		{ "verb": "Place or take up a stone piece", "action": &"place_stone" },
		{ "verb": "Leave a marker (in the caves)", "action": &"leave_marker" },
		{ "verb": "Next stone piece", "action": &"stone_kind" },
		{ "verb": "Build mode (farm structures)", "action": &"build_mode" },
		{ "verb": "Next structure", "action": &"build_next" },
		{ "verb": "Turn a structure or a house piece (in build mode)", "action": &"build_rotate" },
		{ "verb": "Take down a structure", "action": &"build_remove" },
		{ "verb": "Repair a structure (in build mode)", "action": &"build_repair" },
	] },
	{ "title": "MENUS", "lines": [
		{ "verb": "Pause", "action": &"open_pause" },
		{ "verb": "End the day (go to bed)", "action": &"end_day" },
		{ "verb": "Quests", "action": &"open_quests" },
		{ "verb": "Field notebook (what you have found)", "action": &"open_notebook" },
		{ "verb": "Skills", "action": &"open_skills" },
		{ "verb": "Pets", "action": &"open_pets" },
		{ "verb": "Kestrel's Long List (big things for the yard)", "action": &"open_long_list" },
		{ "verb": "Tag out an instrument (DO NOT USE)", "action": &"open_tags" },
		{ "verb": "Inventory (your tool roll)", "action": &"inventory" },
		{ "verb": "Character and tractor (name, looks, parts)", "action": &"open_picker" },
		{ "verb": "Co-op", "action": &"open_coop" },
		{ "verb": "Robots (at Bram's bay)", "action": &"open_robots" },
		{ "verb": "Playtest note", "action": &"playtest_note", "pad": "Keyboard only" },
		{ "verb": "This guide", "action": &"open_controls" },
		{ "verb": "Actions menu", "action": &"open_actions", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Messages people wrote (in the actions menu)", "action": &"open_actions", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Audit report (in the actions menu)", "action": &"open_actions", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Reliability of your intervals (in the actions menu)", "action": &"open_actions", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Take a picture (in the actions menu)", "action": &"open_actions", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Pick the button in focus", "action": &"ui_accept" },
		{ "verb": "Close a panel", "action": &"ui_cancel" },
	] },
	{ "title": "CO-OP SIGNALS", "lines": [
		{ "verb": "Show friends a spot (on the farm)", "action": &"ping_here", "key": "Middle mouse" },
		{ "verb": "Ask friends for help", "action": &"ping_help" },
		{ "verb": "Ask friends to wait", "action": &"ping_wait" },
		{ "verb": "Wave to friends", "action": &"ping_wave" },
	] },
	{ "title": "SHOPPING", "lines": [
		{ "verb": "Sell the harvest to Lin (at Bram's bay)", "action": &"sell_lin" },
		{ "verb": "Check the rover battery (FM-3 meter)", "action": &"check_battery" },
		{ "verb": "Buy, pour, take or stow a fuel can", "action": &"fuel_can" },
		{ "verb": "Take or stow a fuel can, never pour", "action": &"fuel_can_rack" },
		{ "verb": "Dip the tank (on foot beside a rover)", "action": &"dip_fuel_tank" },
		{ "verb": "Calibrate fuel gauge (after a dip)", "action": &"calibrate_fuel_gauge" },
		{ "verb": "Wheel service (bay), setup (on foot)", "action": &"wheel_service" },
		{ "verb": "Bram's standards 1 to 9: press twice while offered", "actions": [
			&"buy_1", &"buy_2", &"buy_3", &"buy_4", &"buy_5", &"buy_6", &"buy_7", &"buy_8", &"buy_9"] },
	] },
	{ "title": "PHONE", "lines": [
		{ "verb": "Put away or take out phone", "action": &"phone_toggle", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Turn phone pages (in the menu)", "action": &"open_actions", "pad": ActionsMenuUI.CHORD_TEXT },
		{ "verb": "Scroll the dispatch log up", "action": &"phone_scroll_up" },
		{ "verb": "Scroll the dispatch log down", "action": &"phone_scroll_down" },
		{ "verb": "Install a silk spool in the relay", "action": &"install_spool" },
		{ "verb": "Wrap the steering encoder (on the farm)", "action": &"wrap_encoder" },
		{ "verb": "Open the Loom", "action": &"open_loom" },
		{ "verb": "Accept job offer 1, 2 or 3 on the board", "actions": [&"accept_job_1", &"accept_job_2", &"accept_job_3"] },
		{ "verb": "Accept job offer 4 or 5 on the board", "actions": [&"accept_job_4", &"accept_job_5"] },
	] },
]
## The phone's terms, after the key groups: one whole row each, so a pad reads them too.
const TERMS_TITLE: String = "WORDS ON THE PHONE"

const VERB_WIDTH: float = 520.0
const KEY_WIDTH: float = 150.0

var _first_days: bool = false
var _calm_s: float = 0.0
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _close_button: Button
## The bottom row, CLOSE last: another button goes in before it.
var _buttons: HBoxContainer
var _chord_line: Label
## Each row's two cells: { keys, pads, color }, and whether the pad's are the bright ones now.
var _cells: Array[Dictionary] = []
var _pad_bright: bool = false
## What had the focus when the guide opened: it gets it back.
var _focus_before: Control
## The rover's input block as it was when the guide opened: it goes back to that.
var _blocked_before: bool = false
var _scroll_carry: float = 0.0
## Which way the D-pad, stick or arrows last scrolled: 1 down, -1 up, 0 not since the last snap.
var _scroll_way: int = 0
## The scroll the last _process saw, and how long it has sat still since then:
## a wheel, touchpad or scrollbar move is snapped only after SNAP_SETTLE_S
## still, and the snap stays pending (never dropped) while the mouse is held.
var _scroll_seen: int = 0
var _snap_idle_s: float = 0.0
var _snap_pending: bool = false
## True while the D-pad, stick or arrows are held: their release snaps at once.
var _nav_scrolling: bool = false


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shell: FieldPanel = FieldPanel.build(self, TITLE, 1000.0, false, &"pad", PaperTheme.BLUE)
	PaperTheme.paint(shell.body, PaperTheme.BLUE)
	_chord_line = ScopeTheme.label("", DIM, 18)
	shell.body.add_child(_chord_line)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.body.add_child(_scroll)
	resized.connect(_fit)
	_fit()
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 0)
	_scroll.add_child(_rows)
	# Left and right move between the buttons; up and down scroll the list.
	# Keep the handbook and change keys at the same distance from Close.
	_buttons = shell.footer
	shell.key("QUICK START", QuickStart.open_from.bind(self))
	shell.key(HandbookUI.TITLE, HandbookUI.open_from.bind(self))
	shell.key(KeyBindingsUI.TITLE, KeyBindingsUI.open_from.bind(self))
	_close_button = shell.close_key("", close)
	# A new farm asks for the sheet from the title menu. A guest new to this farm gets it too.
	var new_here: bool = FirstDays.is_new(GameState, GameState.local_player_id) if FarmCommands.guest else QuickStart.offer_next
	_first_days = new_here and not QuickStart.seen()
	QuickStart.offer_next = false
	GameState.farm_loaded.connect(func() -> void:
		if not FarmCommands.guest:
			_first_days = false)
	hide()


## The list is a whole number of rows tall, as many as fit.
func _fit() -> void:
	_scroll.custom_minimum_size.y = clampi(floori((size.y - CHROME_PX) / ROW_H), 4, VISIBLE_ROWS) * ROW_H


## The sheets that open by themselves, one at a time and only on foot with nothing else open: a
## guest's welcome to this farm, then the first-days sheet.
func _offer_sheets(delta: float) -> void:
	var welcome: bool = GuestWelcome.due()
	if not welcome and not _first_days:
		return
	if RoverController.input_blocked or not CoopWalkers.on_foot() or SceneSwitcher.swap_pending() \
			or get_tree().paused or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree()):
		_calm_s = 0.0
		return
	if welcome:
		# The farm is already busy when a guest comes: wait until they let go of everything.
		_calm_s = 0.0 if Pads.is_anything_down() else _calm_s + delta
		if _calm_s >= GuestWelcome.CALM_S:
			_calm_s = 0.0
			GuestWelcome.welcome(self)
		return
	_first_days = false
	if not QuickStart.seen():
		QuickStart.open_from(self, true)


## The D-pad, the stick and the arrow keys scroll it smoothly while held.
func _process(delta: float) -> void:
	_offer_sheets(delta)
	if not visible:
		return
	if Controls.shown_pad() != _pad_bright:
		_light_device()
	var axis: float = 0.0 if PlaytestNotes.is_typing() else Input.get_axis(&"ui_up", &"ui_down")
	if is_zero_approx(axis):
		_scroll_carry = 0.0
		if _nav_scrolling:
			# A stick, D-pad or arrow release snaps at once, the way it was going.
			_nav_scrolling = false
			if Pads.is_mouse_down(MOUSE_BUTTON_LEFT):
				# Not while the mouse holds the scrollbar: stay pending instead.
				_snap_pending = true
				_snap_idle_s = 0.0
				return
			_snap_pending = false
			_snap_to_row()
			_scroll_seen = _scroll.scroll_vertical
			return
		# Wheel, touchpad or scrollbar: snap only once the scroll has settled,
		# so steps smaller than a row add up instead of snapping back each time.
		if _scroll.scroll_vertical != _scroll_seen:
			_scroll_seen = _scroll.scroll_vertical
			_snap_pending = true
			_snap_idle_s = 0.0
			return
		if _snap_pending:
			# Held (the scrollbar): stay pending, and start the wait again on
			# release, so the snap still comes and never lands mid-drag.
			if Pads.is_mouse_down(MOUSE_BUTTON_LEFT):
				_snap_idle_s = 0.0
				return
			_snap_idle_s += delta
			if _snap_idle_s >= SNAP_SETTLE_S:
				_snap_pending = false
				_snap_idle_s = 0.0
				_snap_to_row()
				_scroll_seen = _scroll.scroll_vertical
		return
	_nav_scrolling = true
	_snap_pending = false
	_scroll_way = int(signf(axis))
	# Keep the part of a pixel that int() would drop, so a light push still moves.
	_scroll_carry += axis * SCROLL_SPEED * delta
	var whole: int = int(_scroll_carry)
	_scroll_carry -= float(whole)
	_scroll.scroll_vertical += whole
	_scroll_seen = _scroll.scroll_vertical


## At rest the list starts on a whole row, so no row is cut off at the top or the
## bottom. After the D-pad, stick or arrows it goes on to the next row the way it
## was going (a short tap still moves); after the wheel or a scrollbar drag has
## settled (SNAP_SETTLE_S still), to the nearest. Not while the mouse holds the
## scrollbar: _process keeps that snap pending until the hold ends.
func _snap_to_row() -> void:
	if Pads.is_mouse_down(MOUSE_BUTTON_LEFT):
		return
	var at: int = _scroll.scroll_vertical
	var row: float = float(at) / float(ROW_H)
	var whole: int = roundi(row)
	if _scroll_way > 0:
		whole = ceili(row)
	elif _scroll_way < 0:
		whole = floori(row)
	_scroll_way = 0
	if whole * ROW_H != at:
		_scroll.scroll_vertical = whole * ROW_H


## Taken before the button's focus moves: up and down only scroll.
func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if visible and (event.is_action(&"ui_down") or event.is_action(&"ui_up")):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggled: bool = event.is_action_pressed(Controls.CONTROLS_ACTION)
	if not visible:
		# Not over another panel: it has the keys while it is open.
		if toggled and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled or event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	# As in SkillsUI: no key or pad press reaches the farm behind the view.
	elif key != null or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	# Opening again while open must not save our own block as the old state.
	if not visible:
		_blocked_before = RoverController.input_blocked
		_focus_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	_scroll_carry = 0.0
	_scroll_way = 0
	_scroll_seen = 0
	_snap_idle_s = 0.0
	_snap_pending = false
	_nav_scrolling = false
	_refresh()
	show()
	_scroll.scroll_vertical = 0
	_close_button.grab_focus()


## Hides the view and gives the focus back to what had it before open().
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


## If the guide is torn down while open, the rover gets its controls back.
func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


## Every action the guide lists.
static func listed_actions() -> Array[StringName]:
	var all: Array[StringName] = []
	for group: Dictionary in GROUPS:
		for line: Dictionary in group["lines"]:
			if line.has("actions"):
				all.append_array(line["actions"])
			elif line.has("move"):
				all.append_array(line["move"])
			else:
				all.append(line["action"])
	return all


## The key text of a line: its own "key" text (a mouse button), a run of actions shows its first and last ("1 to 9").
static func key_text(line: Dictionary) -> String:
	if line.has("key"):
		return line["key"]
	if line.has("actions"):
		var run: Array = line["actions"]
		# Every key, once the player has changed one of them.
		if run.any(func(action: StringName) -> bool: return KeyBindings.is_changed(KeyBindings.Kind.KEY, action)):
			return " ".join(run.map(func(action: StringName) -> String: return Controls.key_label(action)))
		return "%s to %s" % [Controls.key_label(run[0]), Controls.key_label(run[run.size() - 1])]
	if line.has("move"):
		var keys: PackedStringArray = []
		for action: StringName in line["move"]:
			keys.append(Controls.key_label(action))
		return " ".join(keys)
	var keys: String = ActionsMenuUI.key_text(line["action"], false) if line["action"] == &"build_repair" else Controls.key_labels(line["action"])
	# A verb with no key at all: the actions menu's key is the way to it.
	return keys if keys != "" else "%s menu" % Controls.key_label(&"open_actions")


## The pad text of a line: "menu" for the verbs the actions menu carries, or the
## line's own "pad" text (the actions menu's chord).
static func pad_text(line: Dictionary) -> String:
	if line.has("pad"):
		return line["pad"]
	if line.has("move"):
		return "LS"
	if line.has("actions"):
		var bindings: PackedStringArray = []
		var actions: Array = line["actions"]
		for action: StringName in actions:
			var button: String = Controls.pad_label(action)
			if button == "":
				continue
			var number: String = String(action).rsplit("_", true, 1)[-1]
			bindings.append("%s for %s" % [button, number])
		if bindings.is_empty():
			return "menu"
		if bindings.size() < actions.size():
			bindings.append("menu for the rest")
		return ", ".join(bindings)
	var pad: String = Controls.pad_label(line["action"])
	return pad if pad != "" else "menu"


func _refresh() -> void:
	# The player may have changed the keys since the last time (KeyBindingsUI).
	_chord_line.text = CHORD_LINE % [Controls.key_label(&"open_actions"), ActionsMenuUI.CHORD_TEXT]
	_close_button.text = "CLOSE  (%s or %s)" % [Controls.key_label(Controls.CONTROLS_ACTION), Controls.key_label(&"ui_cancel")]
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_cells.clear()
	_rows.add_child(_line("", "KEY", "PAD", DIM, 16))
	for group: Dictionary in GROUPS:
		var title: Label = _title(group["title"])
		_rows.add_child(title)
		for entry: Dictionary in group["lines"]:
			_rows.add_child(_line(entry["verb"], key_text(entry), pad_text(entry), TEXT, 18))
			if entry.get("action") == &"walk_run" and group.title == "ON FOOT":
				_rows.add_child(_line("Push off hard (at the Belt claim)", key_text(entry), pad_text(entry), TEXT, 18))
				_rows.add_child(_line("Pick a ride, then use it", FarmToolbar.ride_hint(), "RS left or right", TEXT, 18))
			# The toolbar shares the bay numbers. It has no separate binding to change.
			if entry.get("action") == &"interact" and group.title == "DRIVING":
				_rows.add_child(_line("Pick a farm tool (or click its slot)", FarmToolbar.pick_hint(1, 6), "RS left or right", TEXT, 18))
				_rows.add_child(_line("Use the tool when there is no prompt", key_text(entry), pad_text(entry), TEXT, 18))
	var terms_title: Label = _title(TERMS_TITLE)
	_rows.add_child(terms_title)
	for term: String in terms():
		var label: Label = _cell("    " + term, TEXT, 18)
		label.custom_minimum_size.y = ROW_H
		_keep_in_column(label, VERB_WIDTH + KEY_WIDTH * 2.0)
		_rows.add_child(label)
	_light_device()


## The column of the device in use is bright and the other dim. Only colors change, so the list
## stays where it is and CLOSE keeps the focus. It follows the device as the phone's keys do.
func _light_device() -> void:
	_pad_bright = Controls.shown_pad()
	for cell: Dictionary in _cells:
		var color: Color = cell["color"]
		(cell["keys"] as Label).add_theme_color_override(&"font_color", DIM if _pad_bright else color)
		(cell["pads"] as Label).add_theme_color_override(&"font_color", color if _pad_bright else DIM)


## The phone's words for Certainty Plus, once the lab subscribes.
const CERTAINTY_TERM: String = "CERTAINTY PLUS: what they say about your lab. A sticker changes no instrument. The DRIFT line comes from the real due days."


## The term lines, with live key names.
static func terms() -> Array[String]:
	var lines: Array[String] = [FieldPhoneHUD.drift_term_text(), FieldPhoneHUD.MPE_TERM, FieldPhoneHUD.ACCEPT_TERM,
		FieldPhoneHUD.CRED_TERM, FieldPhoneHUD.EXPOSURE_TERM]
	if GameState.certainty_stage == "subscribed":
		lines.append(CERTAINTY_TERM)
	return lines


func _line(verb: String, key: String, pad: String, color: Color, size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_H
	row.add_theme_constant_override(&"separation", 12)
	var words: Label = _cell("    " + verb if verb != "" else "", color, size)
	_keep_in_column(words, VERB_WIDTH)
	row.add_child(words)
	var keys: Label = _cell(key, color, size)
	_keep_in_column(keys, KEY_WIDTH)
	row.add_child(keys)
	var pads: Label = _cell(pad, color, size)
	_keep_in_column(pads, KEY_WIDTH)
	row.add_child(pads)
	_cells.append({"keys": keys, "pads": pads, "color": color})
	return row


## A text too long for its column goes on under itself, so a pad player can read all of it, and
## never makes the column wider: every key and pad stays in line. The cell is then two or more
## whole rows tall, and the list still scrolls by whole rows.
func _keep_in_column(label: Label, width: float) -> void:
	var font_size: int = label.get_theme_font_size(&"font_size")
	var tall: float = label.get_theme_font(&"font").get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(width, maxi(1, ceili(tall / ROW_H)) * ROW_H)


## A group's name, hand-lettered, as tall as any other row.
func _title(text: String) -> Label:
	var label: Label = _cell(text, PaperTheme.TITLE_INK, 24)
	# The hand's own line is 34 high at this size: less room above and below makes it a row's 30.
	var hand := FontVariation.new()
	hand.base_font = NotebookUI.hand_font()
	hand.variation_embolden = 0.5
	hand.set_spacing(TextServer.SPACING_TOP, -2)
	hand.set_spacing(TextServer.SPACING_BOTTOM, -2)
	label.add_theme_font_override(&"font", hand)
	label.custom_minimum_size.y = ROW_H
	return label


## One line of text, centred in its row, not wrapped (_keep_in_column wraps the ones in a column).
func _cell(text: String, color: Color, size: int) -> Label:
	var label: Label = ScopeTheme.label(text, color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
