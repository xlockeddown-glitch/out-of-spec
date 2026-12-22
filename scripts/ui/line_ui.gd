class_name LineUI
extends CanvasLayer
## A line of your own (SpiderLine): the cards by the pairing tank. Three pages: measure a grown
## spider's thread, pick the next pair, and read the line's family tree. Mouse, keys or pad.
## Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"line_screen"
const PAGES: Array[String] = ["measure", "pair", "line"]
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const BODY: int = 24
const SMALL: int = 22
## Cards a page of each list shows.
const ROWS: Dictionary = { "measure": 4, "pair": 4 }

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PanelContainer.new()
var _tabs := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
## The page shown.
var page: String = "measure"
## The card the measure and line pages are about.
var picked: int = 0
## Where each list starts.
var _from: Dictionary = { "measure": 0, "pair": 0 }


static func line(key: String) -> String:
	return SpiderLine.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree):
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(LineUI.new())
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
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 8)
	# The title shares the tabs' row: a small screen has no height to spare.
	var head: HBoxContainer = _row(column)
	var title: Label = _text(head, line("ui_title"), 28, ScopeTheme.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tabs.add_theme_constant_override(&"separation", 10)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tabs)
	# At the largest text a full page is taller than a small screen: it scrolls, and follows the focus.
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override(&"separation", 8)
	_scroll.add_child(_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(600, 94)  # Three lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.clip_text = true
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	var grown: Array[int] = SpiderLine.grown(GameState.line_state, GameClock.elapsed_days)
	picked = int(GameState.line_state["bearer"]) if int(GameState.line_state["bearer"]) > 0 else (grown[0] if not grown.is_empty() else 0)
	get_viewport().size_changed.connect(_fit)
	GameState.line_changed.connect(_changed)
	GameState.pairing_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var room: Vector2 = get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = room.min(Vector2(1424, 884)) - Vector2.ONE * 24


# --- Building -----------------------------------------------------------------------

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	return column


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 10))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column: VBoxContainer = _column(panel, 4)
	if title != "":
		_text(column, title, BODY)
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 200
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, live: bool = true) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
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


## Draws the page afresh from the state. Focus stays on the same job, or the one in its place.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var index: int = _stops.find(focused)
	var was: String = str(focused.get_meta(&"station_key", "")) if index >= 0 else ""
	_stops.clear()
	for box: Control in [_tabs, _page]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var state: Dictionary = GameState.line_state
	if state["species"] == "":
		_text(_card(_page, ""), line("ui_none"), BODY)
		_text(_card(_page, ""), line("ui_harm"))
	else:
		for id: String in PAGES:
			_button(_tabs, "page:" + id, line("ui_tab_" + id), id != page)
		if SpiderLine.card(state, picked).is_empty():
			picked = SpiderLine.FOUNDER
		match page:
			"measure":
				_build_measure(state)
			"pair":
				_build_pair(state)
			_:
				_build_line(state)
	_stops.append(_close)
	var next: Button = button_for(was)
	if next == null:
		next = _stops[clampi(index, 0, _stops.size() - 1)] if index >= 0 else _first_job()
	next.grab_focus()


## The first job on the page, past the tabs.
func _first_job() -> Button:
	for button: Button in _stops:
		if not str(button.get_meta(&"station_key", "")).begins_with("page:"):
			return button
	return _close


## One page of a list, and the OLDER and NEWER keys under it.
func _slice(list: Array[int], which: String) -> Array[int]:
	var rows: int = ROWS[which]
	_from[which] = clampi(int(_from[which]), 0, maxi(0, (list.size() - 1) / rows * rows))
	return list.slice(int(_from[which]), int(_from[which]) + rows)


func _pager(parent: Control, total: int, which: String) -> void:
	var rows: int = ROWS[which]
	if total <= rows:
		return
	var row: HBoxContainer = _row(parent)
	_button(row, "from:%s:%d" % [which, int(_from[which]) - rows], line("ui_newer"), int(_from[which]) > 0)
	_button(row, "from:%s:%d" % [which, int(_from[which]) + rows], line("ui_older"), int(_from[which]) + rows < total)
	var shown: Label = _text(row, line("ui_page") % [SP811.integer(int(_from[which]) + 1), SP811.integer(mini(int(_from[which]) + rows, total)), SP811.integer(total)])
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _short(state: Dictionary, id: int) -> String:
	var a_card: Dictionary = SpiderLine.card(state, id)
	var sex: String = SpiderLine.sex_word(a_card, GameClock.elapsed_days)
	if int(a_card["n"]) == 0:
		return line("ui_short_none") % [SpiderLine.name_of(state, id), sex]
	return line("ui_short") % [SpiderLine.name_of(state, id), sex, SpiderLine.reading_of(a_card)]


func _build_measure(state: Dictionary) -> void:
	var now: float = GameClock.elapsed_days
	var grown: Array[int] = SpiderLine.grown(state, now)
	var halves: HBoxContainer = _row(_page)
	var left: VBoxContainer = _card(halves, line("ui_pick"))
	left.get_parent().size_flags_stretch_ratio = 0.8
	if grown.is_empty():
		_text(left, line("ui_no_adults") % SP811.number(SpiderLine.num("grow_days"), 0))
	for id: int in _slice(grown, "measure"):
		_button(left, "pick:%d" % id, _short(state, id), id != picked or page != "measure")
	_pager(left, grown.size(), "measure")
	var a_card: Dictionary = SpiderLine.card(state, picked)
	var right: VBoxContainer = _card(halves, line("ui_card") % [SpiderLine.name_of(state, picked), SpiderLine.sex_word(a_card, now), SP811.integer(a_card["g"])])
	_text(right, SpiderLine.tree_lines(state, picked, 1)[0])
	var readings: int = a_card["n"]
	if readings == 0:
		_text(right, line("ui_no_reading"))
	else:
		_text(right, line("ui_reading") % [SpiderLine.reading_of(a_card), SP811.integer(readings)], BODY)
		_text(right, line("ui_parts") % [SP811.number(SpiderLine.num("k") * SpiderLine.scatter_part(readings), 2), SP811.number(SpiderLine.num("k") * SpiderLine.num("gauge_u_um"), 2)])
		_text(right, line("ui_" + SpiderLine.decide(float(a_card["m"]), SpiderLine.expanded_u(readings))))
	if not a_card["h"]:
		_text(right, line("ui_away") % SpiderLine.name_of(state, picked))
	var is_grown: bool = SpiderLine.is_adult(a_card, now)
	var room: bool = is_grown and readings < int(SpiderLine.num("max_readings"))
	var takes: HBoxContainer = _row(right)
	_button(takes, "measure:%d:1" % picked, line("ui_take_1"), room)
	_button(takes, "measure:%d:5" % picked, line("ui_take_5"), room and readings + 5 <= int(SpiderLine.num("max_readings")))
	if int(state["bearer"]) > 0:
		_text(right, _bearer_text(state))
	else:
		_button(takes, "name:%d" % picked, line("ui_name"), is_grown and a_card["h"])
		_text(right, line("ui_window") % [SP811.number(SpiderLine.num("middle_um"), 2), SP811.number(SpiderLine.num("window_um"), 2)])
	var turns: String = SP811.integer(int(SpiderLine.num("turns")))
	var how: VBoxContainer = _card(_page, "")
	_text(how, line("ui_how") % [turns, turns])
	_text(how, line("ui_error") % [SP811.number(SpiderLine.num("scatter_um"), 2), SP811.number(SpiderLine.num("k") * SpiderLine.num("gauge_u_um"), 2)])


func _bearer_text(state: Dictionary) -> String:
	return line("ui_bearer") % [SpiderLine.name_of(state, int(state["bearer"])), SP811.integer(int(state["day"])), CoopUI.player_name(str(state["by"]))]


func _build_pair(state: Dictionary) -> void:
	var now: float = GameClock.elapsed_days
	var dam: int = state["plan"][0]
	var sire: int = state["plan"][1]
	var top: VBoxContainer = _card(_page, "")
	if (state["cur"] as Array).size() == 2:
		_text(top, line("ui_in_tank") % SpiderLine.pair_text(state, state["cur"]))
	_text(top, line("ui_no_plan") if dam <= 0 else line("ui_pair_now") % SpiderLine.pair_text(state, [dam, sire]), BODY)
	var kin: String = SpiderLine.kin(state, dam, sire)
	if kin != "":
		_text(top, line("kin_" + kin))
	var halves: HBoxContainer = _row(_page)
	var lists: Dictionary = {}
	var longest: int = 0
	for sex: String in [SpiderLine.FEMALE, SpiderLine.MALE]:
		lists[sex] = SpiderLine.adults(state, sex, now)
		longest = maxi(longest, (lists[sex] as Array).size())
	for sex: String in [SpiderLine.FEMALE, SpiderLine.MALE]:
		var mothers: bool = sex == SpiderLine.FEMALE
		var column: VBoxContainer = _card(halves, line("ui_mother" if mothers else "ui_father"))
		var chosen: int = dam if mothers else sire
		for id: int in _slice(lists[sex], "pair"):
			_button(column, ("dam:%d" if mothers else "sire:%d") % id, line("ui_picked") % _short(state, id) if id == chosen else _short(state, id), id != chosen and (mothers or dam > 0))
		if (lists[sex] as Array).is_empty():
			_text(column, line("ui_no_adults") % SP811.number(SpiderLine.num("grow_days"), 0))
		if chosen > 0:
			_text(column, SpiderLine.tree_lines(state, chosen, 1)[0])
	var under: HBoxContainer = _row(_page)
	_button(under, "sire:0", line("ui_loan"), dam > 0 and sire != 0)
	_button(under, "plan:0:0", line("ui_founder_plan"), dam > 0)
	var rows: int = ROWS["pair"]
	if longest > rows:
		_button(under, "from:pair:%d" % (int(_from["pair"]) - rows), line("ui_newer"), int(_from["pair"]) > 0)
		_button(under, "from:pair:%d" % (int(_from["pair"]) + rows), line("ui_older"), int(_from["pair"]) + rows < longest)
	_text(_page, line("ui_pair_help"), SMALL, ScopeTheme.INK)


func _build_line(state: Dictionary) -> void:
	var halves: HBoxContainer = _row(_page)
	var gens: VBoxContainer = _card(halves, line("ui_gens"))
	var rows: Array[Dictionary] = SpiderLine.generations(state)
	for row: Dictionary in rows.slice(maxi(0, rows.size() - 4)):
		_text(gens, SpiderLine.gen_line(row))
	var tree: VBoxContainer = _card(halves, line("ui_tree") % SpiderLine.name_of(state, picked).to_upper())
	var family: Array[int] = SpiderLine.family(state, picked)
	for said: String in SpiderLine.tree_lines(state, picked, 5):
		_text(tree, said)
	if family.size() > 5:
		_text(tree, line("ui_tree_more") % SP811.integer(family.size() - 5))
	var steps: HBoxContainer = _row(tree)
	var all: Array[int] = SpiderLine.ids(state)
	var at: int = all.find(picked)
	_button(steps, "pick:%d" % all[posmod(at - 1, all.size())], line("ui_prev"), all.size() > 1)
	_button(steps, "pick:%d" % all[posmod(at + 1, all.size())], line("ui_next"), all.size() > 1)
	var foot: VBoxContainer = _card(_page, "")
	if int(state["bearer"]) > 0:
		_text(foot, _bearer_text(state), BODY)
	_text(foot, line("ui_harm"))


# --- Doing --------------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Lock the jobs while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	var parts: PackedStringArray = key.split(":")
	match parts[0]:
		"page":
			page = parts[1]
		"pick":
			picked = int(parts[1])
		"from":
			_from[parts[1]] = int(parts[2])
	if parts[0] in ["page", "pick", "from"]:
		_message.text = ""
		_refresh()
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var plan: Array = GameState.line_state["plan"]
	var answer: Variant
	match parts[0]:
		"measure":
			answer = await FarmCommands.request(&"line_measure", [int(parts[1]), int(parts[2])])
		"name":
			answer = await FarmCommands.request(&"line_name", [int(parts[1])])
		"dam":
			answer = await FarmCommands.request(&"line_plan", [int(parts[1]), int(plan[1])])
		"sire":
			answer = await FarmCommands.request(&"line_plan", [int(plan[0]), int(parts[1])])
		"plan":
			answer = await FarmCommands.request(&"line_plan", [0, 0])
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


func _changed() -> void:
	if not _busy:
		_refresh()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


# --- Keys and pad -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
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
