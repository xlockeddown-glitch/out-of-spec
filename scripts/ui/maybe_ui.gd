class_name MaybeUI
extends CanvasLayer
## The Maybe, one station at a time (slice 376).
## Sizes, colors and captions are [PLACEHOLDER].

const GROUP: StringName = &"maybe_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const STEPS := ["Look", "Name it", "Change one thing", "Test again"]
const EMPTY_WALL: String = "Nothing pinned yet. Tibby says that's the worst sign."  # [PLACEHOLDER]
## Beside a test that a wrong card pointed to (slice 378).
const NEW_CLUE: String = "New clue"  # [PLACEHOLDER]
const TRY: String = "Try: %s"  # [PLACEHOLDER]
const WRONG_COSTS: String = "A wrong guess costs an hour. Press again to confirm."  # [PLACEHOLDER]

## Leads this player has read a test for, so their tags go (slice 402). Outlives the screen, but is never saved or sent.
static var _followed: Array[String] = []

var _view: String
var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _panel := PanelContainer.new()
var _header := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, 20)
var _stops: Array[Button] = []
var _close: Button
var _episode := ""
var _ending := ""
var _expanded := false
var _armed := ""
var _signed := ""  # The ending this screen last showed (slice 379).
var _part := ""
var _tea_button: Button


## Like the quest board, remember what this player has seen on this farm.
static func _first(key: String) -> bool:
	var row := {"id": "maybe/" + GameState.local_player_id + "/" + key}
	if not QuestSeen.is_new(row):
		return false
	QuestSeen.mark_seen([row])
	return true


static func first_visit() -> bool:
	return _first("entry")


static func open_for(from: Node, view: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree() or view not in ["board", "bench", "machine", "tube", "wall"]:
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.maybe_reach_problem(GameState.local_player_id) != "":
		return false
	var screen := MaybeUI.new()
	screen._view = view
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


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
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	_panel.add_child(column)
	column.add_child(_header)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 10)
	_scroll.add_child(_body)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_message)
	_close = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close.custom_minimum_size.x = 150
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.maybe_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1160, extent.x - 24), minf(696, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if GameState.maybe_reach_problem(GameState.local_player_id) != "":
		close()
	elif _part != MaybeCase.day_part(GameClock.get_hour()):
		_changed()
	elif is_instance_valid(_tea_button):
		_tea_button.text = _tea_text()


func _changed() -> void:
	if not _busy:
		_refresh()


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	_clear(_header)
	_clear(_body)
	_stops.clear()
	_tea_button = null
	_part = MaybeCase.day_part(GameClock.get_hour())
	var state: Dictionary = GameState.maybe_state
	if _episode != state.open:
		_ending = _episode if state.open == "" and _episode in state.solved else ""
		_episode = state.open
		_expanded = _view == "board" and _episode != "" and _first(_episode)
		_armed = ""
		_scroll.scroll_vertical = 0
		_message.text = ""
		index = 0
	if _signed != GameState.maybe_ending:
		_signed = GameState.maybe_ending
		# Only the board swaps its page; someone reading the wall or the bench keeps their place.
		if _view == "board":
			_scroll.scroll_vertical = 0
	_forget_old_leads(state)
	var story := MaybeCase.episode(_episode) if _episode != "" and _view != "wall" else {}
	_heading(state, story)
	if _view == "wall":
		_wall(state)
	elif _ending != "":
		_finish(MaybeCase.episode(_ending))
	elif _view == "bench":
		_bench(state)
	elif _episode == "":
		if _view == "board":
			_next(state)
		else:
			_text(_card(_body), MaybeCase.NO_CASE)
	elif _view == "board":
		_board(state, story)
	elif _view == "tube":
		_tube(story, state.case)
	else:
		_machine(story, state.case)
	if _episode != "" and _view in ["bench", "machine"]:
		_notebook(story, state.case)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(index, 0, _stops.size() - 1)]
	var armed := false
	for button: Button in _stops:
		var id: String = button.get_meta(&"station_key")
		if id == key:
			target = button
		if id == _armed:
			armed = true
	# A partner can take the card while we're thinking.
	if _armed != "" and not armed:
		_armed = ""
		_message.text = ""
	_stops.append(_close)
	target.grab_focus()


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	return column


func _text(parent: Control, line: String, size: int = 20, color: Color = INK) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(line), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 44
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.disabled = locked
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


func _ask(request: Callable, reply: String = "") -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var problem: String = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_armed = ""
	_message.text = problem if problem != "" else reply
	_refresh()


func _heading(state: Dictionary, story: Dictionary) -> void:
	_header.add_theme_constant_override(&"separation", 12)
	var sign := _text(_header, state.sign.to_upper(), 26, MaybeShed.SIGN_COLORS[state.sign])
	sign.add_theme_stylebox_override(&"normal", ScopeTheme.box(PAPER, ScopeTheme.GOLD, 2, 8, 8))
	sign.autowrap_mode = TextServer.AUTOWRAP_OFF
	sign.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var title := MaybeRoom.caption(_view)
	if not story.is_empty():
		title = story.machine_name if _view == "machine" else title
		title += "   /   " + story.title
	var heading := _text(_header, title, 24, ScopeTheme.INK)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if story.is_empty():
		return
	var step: int = {"look": 0, "fix": 2, "retest": 3}[state.case.stage]
	if step == 0 and MaybeCase.needs_problem(state) == "":
		step = 1
	for i: int in STEPS.size():
		var label := _text(_header, STEPS[i] + ("  >" if i < STEPS.size() - 1 else ""), 18,
			ScopeTheme.TEAL if i == step else ScopeTheme.ENAMEL)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.size_flags_horizontal = Control.SIZE_SHRINK_END
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _next(state: Dictionary) -> void:
	var id := MaybeCase.unlocked(state)
	if id != "":
		var story := MaybeCase.episode(id)
		var card := _card(_body)
		_text(card, story.title, 28, GREEN)
		_button(card, "open", "Open the case: " + story.title, _ask.bind(FarmCommands.request.bind(&"maybe_open", [id])))
	if GameState.maybe_ending != "":
		_signed_off(state)
	elif MaybeCase.ending_open(GameState):
		_sign_here(state)
	else:
		_kit(state)


## Dr. Overton's form, before anyone signs it (slice 379).
func _sign_here(state: Dictionary) -> void:
	var ending := MaybeCase.ending()
	_text(_card(_body), MaybeCase.line("building"))
	var card := _card(_body)
	_text(card, ending.title, 28, GREEN)
	for line: String in ending.opening:
		_text(card, line)
	for choice: Dictionary in ending.choices:
		var key: String = "ending_" + choice.id
		var option := _card(_body)
		var ask := FarmCommands.request.bind(&"maybe_sign_out", [choice.id])
		_button(option, key, ("Confirm: " if _armed == key else "") + choice.name, _choose.bind(key, ask, ending.confirm))
		_text(option, choice.about, 18)
	_kit(state)


## The form, signed: reads the same for everyone, for good (slice 379).
func _signed_off(state: Dictionary) -> void:
	var ending := MaybeCase.ending()
	var card := _card(_body)
	_text(card, ending.title, 28, GREEN)
	_text(card, MaybeCase._find(ending.choices, GameState.maybe_ending).get("done", ""), 20, GREEN)
	for line: String in ending.closing:
		_text(card, line)
	_kit(state)
	_text(_card(_body), ending.works)


func _kit(state: Dictionary) -> void:
	var card := _card(_body, MINT)
	_text(card, "Tibby's kit", 22, GREEN)
	if state.solved.is_empty():
		_text(card, "A space for every check you learn.", 18)
	for id: String in state.solved:
		var story := MaybeCase.episode(id)
		_text(card, "%s   /   %s" % [story.title, story.kit.name], 20, GREEN)
		_text(card, story.kit.about, 18)


func _finish(story: Dictionary) -> void:
	var card := _card(_body)
	_text(card, story.title, 26, GREEN)
	for line: String in story.closing:
		_text(card, line)
	_text(card, story.changed, 20, GREEN)
	var kit := _card(_body, MINT)
	_text(kit, "New in Tibby's kit   /   " + story.kit.name, 22, GREEN)
	_text(kit, story.kit.about)
	_button(kit, "continue", "Back to the board" if _view == "board" else "Continue", _continue)


## The Wall of Sorry (slice 377): read only, built from the solved list.
func _wall(state: Dictionary) -> void:
	var stories := MaybeCase.episodes()
	var pinned: Array[Dictionary] = []
	for story: Dictionary in stories:
		if story.id in state.solved:
			pinned.append(story)
	_text(_body, "%d of %d cards pinned." % [pinned.size(), stories.size()], 20, ScopeTheme.INK)
	if pinned.is_empty():
		_text(_card(_body), EMPTY_WALL)
	for story: Dictionary in pinned:
		var card := _card(_body)
		_text(card, story.title, 24, GREEN)
		_text(card, story.sorry.mistake)
		_text(card, story.sorry.lesson, 20, GREEN)
	if YardQuests.sorry_card():
		var weather := _card(_body)
		_text(weather, YardQuests.line("card_title"), 24, GREEN)
		_text(weather, YardQuests.line("card_line"))
	if TrayQuest.stage_now() == "braked":
		var tea: VBoxContainer = _card(_body)
		_text(tea, TrayQuest.line("title"), 24, GREEN)
		_text(tea, TrayQuest.line("sorry"))
	if SoupQuest.stage_now() == "served":
		var soup: VBoxContainer = _card(_body)
		_text(soup, SoupQuest.line("title"), 24, GREEN)
		_text(soup, SoupQuest.line("sorry"))
	if GameState.maybe_ending == "wall":
		var plaque := _card(_body, MINT)
		_text(plaque, MaybeCase._find(MaybeCase.ending().get("choices", []), "wall").get("plaque", ""), 22, GREEN)


func _continue() -> void:
	_ending = ""
	_refresh()


func _toggle() -> void:
	_expanded = not _expanded
	_refresh()


func _board(state: Dictionary, story: Dictionary) -> void:
	var book: Dictionary = state.case
	var notes := _card(_body)
	var row := HBoxContainer.new()
	notes.add_child(row)
	var fold := _button(row, "opening", "Fold up" if _expanded else "What happened", _toggle)
	fold.custom_minimum_size.x = 190
	var heard: PackedStringArray = []
	for witness: Dictionary in story.witnesses:
		heard.append(witness.name + (" spoke" if witness.id in book.heard else " waiting"))
	var witnesses := _text(row, "Speaking tube    /    " + "    ·    ".join(heard), 18, GREEN)
	witnesses.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	witnesses.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _expanded:
		for line: String in story.opening:
			_text(notes, line)
	_text(notes, story.look, 18)
	_notebook(story, book)
	_deck(story.causes, book, false, MaybeCase.needs_problem(state), story.tests)
	if book.stage != "look":
		_deck(story.fixes, book, true, "", story.tests)
	if book.stage == "retest":
		var card := _card(_body, MINT)
		_text(card, story.retest.get("label", MaybeCase._find(story.tests, story.retest.test).label))
		_button(card, "retest", "Test again", _ask.bind(FarmCommands.request.bind(&"maybe_read", [story.retest.test])))


func _deck(cards: Array, book: Dictionary, fixing: bool, problem: String, tests: Array) -> void:
	var chosen: String = book.fix if fixing else book.cause
	if problem != "":
		_text(_body, problem, 20, ScopeTheme.AMBER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	_body.add_child(row)
	for option: Dictionary in cards:
		var id: String = option.id
		var wrong: bool = id in book.clues
		if chosen != "" and not wrong and id != chosen:
			continue
		var card := _card(row, MINT if chosen == id else PAPER)
		if chosen == id:
			_text(card, option.name, 22, GREEN)
			_text(card, option.done if fixing else option.found, 18)
			continue
		var ask := FarmCommands.request.bind(&"maybe_fix", [id]) if fixing else FarmCommands.request.bind(&"maybe_name_cause", [id])
		var armed: bool = _armed == id and not wrong
		var button := _button(card, id, ("Confirm: " if armed else "") + option.name,
			_choose.bind(id, ask), wrong or problem != "")
		if wrong:
			button.draw.connect(_strike.bind(button))
		elif not button.disabled:
			button.focus_entered.connect(_show_card.bind(button, row))
		_text(card, option.about, 18)
		if wrong:
			_text(card, option.wrong, 18, RUST)
			if option.has("points_to"):
				_text(card, TRY % MaybeCase._find(tests, option.points_to).get("label", ""), 18, RUST)


func _show_card(button: Button, row: Control) -> void:
	# Wait for wrapping so the clue fits too.
	await get_tree().process_frame
	if _closing or not is_inside_tree() or not is_instance_valid(button) or not button.is_inside_tree():
		return
	if button.has_focus():
		_scroll.ensure_control_visible(row)


func _strike(button: Button) -> void:
	var middle := button.size.y * 0.5
	button.draw_line(Vector2(8, middle), Vector2(button.size.x - 8, middle), RUST, 3)


func _choose(id: String, ask: Callable, message: String = WRONG_COSTS) -> void:
	if _armed == id:
		_ask(ask)
	else:
		_armed = id
		_message.text = message
		_refresh()


func _tube(story: Dictionary, book: Dictionary) -> void:
	for witness: Dictionary in story.witnesses:
		var card := _card(_body)
		_button(card, witness.id, witness.name, _ask.bind(FarmCommands.request.bind(&"maybe_hear", [witness.id])))
		if witness.id in book.heard:
			_text(card, witness.line, 22)


## One wrong card's lead, on this farm, for this player (slice 402).
static func _lead_key(card_id: String) -> String:
	return "%d/%s/%s/%s" % [GameState.world_seed, GameState.local_player_id, GameState.maybe_state.open, card_id]


## Leads from a closed case or another farm (slice 402).
static func _forget_old_leads(state: Dictionary) -> void:
	var current: Array = state.case.get("clues", []).map(_lead_key)
	_followed.assign(_followed.filter(func(key: String) -> bool: return key in current))


## Read a test. Once it works, the leads that pointed at it are followed (slice 402).
static func _read(test_id: String) -> String:
	var state: Dictionary = GameState.maybe_state
	var story := MaybeCase.episode(state.open)
	var leads: Array[String] = []
	for id: String in state.case.get("clues", []):
		if MaybeCase._find(story.causes + story.fixes, id).get("points_to", "") == test_id:
			leads.append(_lead_key(id))
	var problem: String = await FarmCommands.request(&"maybe_read", [test_id])
	if problem == "":
		for key: String in leads:
			if key not in _followed:
				_followed.append(key)
	return problem


func _machine(story: Dictionary, book: Dictionary) -> void:
	var holder: String = GameState.maybe_holder
	var other := "Tibby's holding the other end." if holder == "" else "%s is holding the other end." % CoopUI.player_name(holder)
	_text(_body, _part.capitalize() + "    /    " + other, 20, ScopeTheme.INK)
	if not book.readings.is_empty():
		var last: Dictionary = book.readings.back()
		if last.compared or last.by == GameState.local_player_id:
			_text(_body, _samples(MaybeCase.kinds_of(story, MaybeCase._find(story.tests, last.test)), last), 32, ScopeTheme.TEAL)
	var leads: Array[String] = []
	for id: String in book.clues:
		if _lead_key(id) not in _followed:
			var card := MaybeCase._find(story.causes + story.fixes, id)
			leads.append(card.get("points_to", ""))
	for test: Dictionary in story.tests:
		var row := HBoxContainer.new()
		_body.add_child(row)
		row.add_theme_constant_override(&"separation", 20)
		var button := _button(row, test.id, test.label, _ask.bind(_read.bind(test.id)))
		button.custom_minimum_size.x = 370
		if test.id in leads:
			var lead := _text(row, NEW_CLUE, 18, RUST)
			lead.autowrap_mode = TextServer.AUTOWRAP_OFF
			lead.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			lead.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var about := _text(row, test.about, 18, ScopeTheme.INK)
		about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _tea_text() -> String:
	var hour := GameClock.get_hour()
	var hours := MaybeCase.hours_to_next_part(hour)
	return "Have a cup of tea until %s  (%s h)" % [MaybeCase.next_part(hour), SP811.number(hours, 2)]


func _bench(state: Dictionary) -> void:
	var bench := _card(_body)
	var mine: bool = GameState.maybe_holder == GameState.local_player_id
	_button(bench, "hold", "Let go" if mine else "Hold the other end",
		_ask.bind(FarmCommands.request.bind(&"maybe_hold_bench", [not mine])))
	if _part == "evening" or GameClock.get_hour() < GameClock.DAY_START_HOUR:
		_text(bench, "Morning readings will have to wait until tomorrow.")
	else:
		var reply: String = MaybeCase.ending().get("tea", "") if GameState.maybe_ending != "" else MaybeCase.line("tea")
		_tea_button = _button(bench, "tea", _tea_text(), _ask.bind(FarmCommands.request.bind(&"maybe_tea", []), reply))
	_kit(state)


func _value(kinds: Dictionary, value: float, signed_value: bool = false) -> String:
	var digits: int = kinds.decimals
	var number := SP811.signed(value, digits) if signed_value else SP811.number(value, digits)
	return number + " " + kinds.unit


func _samples(kinds: Dictionary, row: Dictionary, difference: bool = false) -> String:
	var samples: PackedStringArray = []
	for value: float in row.values:
		samples.append(_value(kinds, value - row.reference if difference else value, difference))
	return ", ".join(samples)


func _notebook(story: Dictionary, book: Dictionary) -> void:
	var notes := _card(_body)
	_text(notes, "Notebook", 22, GREEN)
	if book.readings.is_empty():
		_text(notes, story.needs.hint, 18)
		return
	for i: int in book.readings.size():
		var row: Dictionary = book.readings[i]
		var who: String = GameState.local_player_id
		var partner := "Tibby" if row.with == "" else CoopUI.player_name(row.with)
		var test := MaybeCase._find(story.tests, row.test)
		var kinds := MaybeCase.kinds_of(story, test)
		var entry := HBoxContainer.new()
		notes.add_child(entry)
		var detail := VBoxContainer.new()
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_child(detail)
		var caption := HBoxContainer.new()
		detail.add_child(caption)
		_text(caption, "%s   ·   %s" % [test.label, row.part.capitalize()], 18, GREEN)
		var names := _text(caption, "Read by %s, held by %s" % [CoopUI.player_name(row.by), partner], 18, GREEN)
		names.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var machine := _samples(kinds, row) if row.compared or row.by == who else "—"
		var bench := _value(kinds, row.reference) if row.compared or row.with == who else "—"
		var diff := _samples(kinds, row, true) if row.compared else "—"
		var values := HBoxContainer.new()
		detail.add_child(values)
		_text(values, kinds.machine_label + "   " + machine, 18)
		_text(values, kinds.bench_label + "   " + bench, 18)
		_text(values, "Difference   " + diff, 18)
		if not row.compared:
			var compare := _button(entry, "compare_" + str(i), "Compare", _ask.bind(FarmCommands.request.bind(&"maybe_compare", [i])))
			compare.custom_minimum_size.x = 148
	var summary := _summary(story, book.readings)
	if summary != "":
		_text(notes, summary, 20, GREEN)


## Only compared rows count, even for the person who took the reading.
func _summary(story: Dictionary, rows: Array) -> String:
	var parts: Dictionary = story.needs.get("day_parts", {})
	if parts.size() > 1:
		return _parts_summary(story, rows)
	var tests: Array = story.needs.get("tests", [])
	var found: Dictionary = {}
	for row: Dictionary in rows:
		if row.compared and (row.test in tests or row.test in parts):
			var key: String = row.part if row.test in parts else row.test
			found[key] = row
	var lines: PackedStringArray = []
	var order: Array = MaybeCase.PARTS if not parts.is_empty() else tests
	for key: String in order:
		if not found.has(key):
			continue
		var label: String = key.capitalize() if not parts.is_empty() else MaybeCase._find(story.tests, key).short
		if not lines.is_empty():
			label = label.to_lower()
		lines.append(label + " " + _spread(MaybeCase.kinds_of(story, MaybeCase._find(story.tests, found[key].test)), found[key]))
	var need: int = parts.values()[0] if not parts.is_empty() else tests.size()
	return ", ".join(lines) + "." if lines.size() >= need else ""


## Several tests across the day (slice 378): one sentence each, once every test has its parts.
func _parts_summary(story: Dictionary, rows: Array) -> String:
	var parts: Dictionary = story.needs.day_parts
	var sentences: PackedStringArray = []
	for id: String in parts:
		var test := MaybeCase._find(story.tests, id)
		var found: Dictionary = {}
		for row: Dictionary in rows:
			if row.compared and row.test == id:
				found[row.part] = row
		if found.size() < parts[id]:
			return ""
		var lines: PackedStringArray = []
		for part: String in MaybeCase.PARTS:
			if found.has(part):
				lines.append(part + " " + _spread(MaybeCase.kinds_of(story, test), found[part]))
		sentences.append(test.short + ": " + ", ".join(lines) + ".")
	return " ".join(sentences)


## One difference, or for a needed repeated test, how far apart the samples land (slice 377).
func _spread(kinds: Dictionary, row: Dictionary) -> String:
	var low: float = row.values.min() - row.reference
	var high: float = row.values.max() - row.reference
	var first: String = _value(kinds, low, not is_zero_approx(low))
	if row.values.size() == 1 or is_equal_approx(low, high):
		return first
	return first + " to " + _value(kinds, high, not is_zero_approx(high))


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and not _busy:
		_move(focused, direction)
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## Page through a long notebook before moving to the next button.
func _move(focused: Button, direction: int) -> void:
	var target := _stops[posmod(_stops.find(focused) + direction, _stops.size())]
	var page := int(_scroll.size.y * 0.75)
	if _stops.size() == 1:
		# Read-only views like the Wall of Sorry (slice 377) just scroll.
		_scroll.scroll_vertical += page * direction
		target.grab_focus()
		return
	var top := _scroll.global_position.y
	var bottom := top + _scroll.size.y
	var edge := target.global_position.y if target != _close else _body.get_global_rect().end.y
	if focused != _close and direction > 0 and edge > bottom + page:
		_scroll.scroll_vertical += page
	elif direction < 0 and target != _close and edge < top - page:
		_scroll.scroll_vertical -= page
	else:
		target.grab_focus()
		if target == _close and direction > 0:
			_scroll.scroll_vertical = int(_body.size.y)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
