class_name LineUI
extends CanvasLayer
## A line of your own (SpiderLine): the cards by the pairing tank. Three pages: measure a grown
## spider's thread, pick the next pair, and read the line's family tree. Mouse, keys or pad.
## Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"line_screen"
const PAGES: Array[String] = ["measure", "pair", "line"]
## Each page's tab.
const TABS: Dictionary = { "measure": PaperTheme.HONEY, "pair": PaperTheme.PEACH, "line": PaperTheme.GREEN }
const BODY: int = 24
const SMALL: int = 22
## Cards a page of each list shows: on a low screen, and where there is the height for more.
const ROWS: Dictionary = { "measure": 4, "dam": 4, "sire": 4 }
const ROWS_TALL: Dictionary = { "measure": 8, "dam": 7, "sire": 7 }
## The edge the panel keeps from the screen's.
const EDGE: float = 12.0

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
## Whether the page was built for a low screen (fewer rows a list).
var _low: bool = false
var _busy: bool = false
var _shell: DomeShell
var _panel: PanelContainer
var _tabs := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _message: Label = ScopeTheme.label("", PaperTheme.INK, SMALL)
## The last reply, and why the page's own act can't be pressed: the foot shows the reply first.
var _said: String = ""
var _why_not: String = ""
var _stops: Array[Button] = []
var _close: Button
## The page's own act, in the foot beside CLOSE. Null where a page has none.
var _main: Button
## The page shown.
var page: String = "measure"
## The card the measure and line pages are about.
var picked: int = 0
## Where each list starts.
var _from: Dictionary = { "measure": 0, "dam": 0, "sire": 0 }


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
	add_child(shade)
	var frame := Control.new()
	shade.add_child(frame)
	# The same frame as the dome's other panels: header, glass, the page's act and CLOSE in the foot.
	_shell = DomeShell.new(frame, line("ui_title"), DomeShell.WIDER, &"spool", PaperTheme.LILAC)
	_panel = _shell.panel
	_tabs.add_theme_constant_override(&"separation", 10)
	_shell.body.add_child(_tabs)
	# The panel is as tall as its page. A page taller than the screen scrolls, and follows the focus.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_shell.body.add_child(_scroll)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override(&"separation", 8)
	# The last card's edge stays clear of the scroll bar and of the cut at the side.
	var beside_bar := MarginContainer.new()
	beside_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside_bar.add_theme_constant_override(&"margin_right", 4)
	_scroll.add_child(beside_bar)
	beside_bar.add_child(_page)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.max_lines_visible = 3
	_message.visible = false
	_message.size_flags_stretch_ratio = 6.0
	# Replies sit in the foot beside the keys, so a reply never takes room from the page.
	_shell.foot.add_child(_message)
	_shell.foot.move_child(_message, 0)
	_close = _shell.close
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	var grown: Array[int] = SpiderLine.grown(GameState.line_state, GameClock.elapsed_days)
	picked = int(GameState.line_state["bearer"]) if int(GameState.line_state["bearer"]) > 0 else (grown[0] if not grown.is_empty() else 0)
	get_viewport().size_changed.connect(_fit)
	# Wrapped text only knows its height once it has its width.
	_page.minimum_size_changed.connect(_fit)
	GameState.line_changed.connect(_changed)
	GameState.pairing_changed.connect(_changed)
	# The rotary table's state decides whether a reading can be taken.
	GameState.calibration_recorded.connect(_changed.unbind(1))
	GameState.oirm_changed.connect(_changed)
	GameClock.day_started.connect(_changed.unbind(1))
	_shell.fit()
	_refresh()


## The page gets the height it needs, up to what the screen has left beside the frame's own parts.
func _fit() -> void:
	if _closing or not is_inside_tree():
		return
	if _is_low() != _low:
		_refresh()
		return
	_shell.fit()
	_panel.custom_minimum_size.x = minf(DomeShell.WIDER, get_viewport().get_visible_rect().size.x - 2.0 * EDGE)
	_scroll.custom_minimum_size.y = 0.0
	var around: float = _panel.get_combined_minimum_size().y
	var room: float = get_viewport().get_visible_rect().size.y - 2.0 * EDGE - around
	_scroll.custom_minimum_size.y = maxf(80.0, minf(_page.get_combined_minimum_size().y, room))


## Says `text` under the page, or nothing; the page is fitted again around it.
func say(text: String) -> void:
	_said = text
	_show_message()
	_fit()


func _show_message() -> void:
	var text: String = _said if _said != "" else _why_not
	_message.text = PlayerText.glue(text)
	_message.visible = text != ""


# --- Building -----------------------------------------------------------------------

func _is_low() -> bool:
	return get_viewport().get_visible_rect().size.y < DomeShell.LOW_SCREEN


func _rows(which: String) -> int:
	return int((ROWS if _low else ROWS_TALL)[which])


func _card(parent: Control, color: Color, title: String = "", picture: StringName = &"") -> VBoxContainer:
	var column: VBoxContainer = DomeShell.card(parent, color, title, picture)
	(column.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = PaperTheme.INK) -> Label:
	# On a low screen the words are the size of the frame's own keys.
	var label: Label = ScopeTheme.label(PlayerText.glue(said), color, size - 2 if _low else size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 200
	parent.add_child(label)
	return label


## A row's key. `chosen` is the row that is open or picked: it cannot be pressed, and looks open.
func _button(parent: Control, key: String, caption: String, live: bool = true, chosen: bool = false) -> Button:
	var button: Button = DomeShell.key(PlayerText.glue(caption))
	if chosen:
		PaperTheme.keep_on(button, PaperTheme.HONEY)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	parent.add_child(button)
	return _wire(button, key, live)


func _wire(button: Button, key: String, live: bool) -> Button:
	button.set_meta(&"station_key", key)
	button.disabled = not live
	button.pressed.connect(_job.bind(key))
	if live:
		_stops.append(button)
	return button


## The page's own act, in the foot: the one button that stands out.
func _act(key: String, caption: String, live: bool) -> void:
	_main = DomeShell.primary(ScopeTheme.button(PlayerText.glue(caption)))
	_shell.act(_main)
	_wire(_main, key, live)


## A card's state, as a word, at the end of a row with `label`.
func _state(parent: Control, label: Label, word: String, tone: Color) -> void:
	parent.remove_child(label)
	parent.add_child(DomeShell.row(label, [DomeShell.chip(line(word), tone)]))


## A state chip on a line of its own, as wide as its word.
func _chip(parent: Control, word: String, tone: Color) -> void:
	var chip: PanelContainer = DomeShell.chip(line(word), tone)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(chip)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	parent.add_child(row)
	return row


## Draws the page afresh from the state. Focus stays on the same job, or the one in its place.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_low = _is_low()
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var index: int = _stops.find(focused)
	var was: String = str(focused.get_meta(&"station_key", "")) if index >= 0 else ""
	var turn: String = str(focused.get_meta(&"turn", "")) if index >= 0 else ""
	_stops.clear()
	_why_not = ""
	if _main != null:
		_main.get_parent().remove_child(_main)
		_main.queue_free()
		_main = null
	for box: Control in [_tabs, _page]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var state: Dictionary = GameState.line_state
	if state["species"] == "":
		_text(_card(_page, PaperTheme.LILAC), line("ui_none"), BODY)
		_text(_card(_page, PaperTheme.GREEN), line("ui_harm"))
	else:
		for id: String in PAGES:
			var tab: Button = DomeShell.tab(line("ui_tab_" + id), TABS[id])
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_tabs.add_child(tab)
			_wire(tab, "page:" + id, id != page)
		if SpiderLine.card(state, picked).is_empty():
			picked = SpiderLine.FOUNDER
		match page:
			"measure":
				_build_measure(state)
			"pair":
				_build_pair(state)
			_:
				_build_line(state)
	if _main != null and not _main.disabled:
		_stops.erase(_main)
		_stops.append(_main)
	_stops.append(_close)
	_show_message()
	_fit()
	var next: Button = button_for(was)
	# A page key's job changes with each press: stay on the same key while it can be pressed.
	if turn != "":
		next = null
		for stop: Button in _stops:
			if str(stop.get_meta(&"turn", "")) == turn or (next == null and str(stop.get_meta(&"turn", "")).get_slice(":", 0) == turn.get_slice(":", 0)):
				next = stop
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
	var rows: int = _rows(which)
	_from[which] = clampi(int(_from[which]), 0, maxi(0, (list.size() - 1) / rows * rows))
	return list.slice(int(_from[which]), int(_from[which]) + rows)


func _pager(parent: Control, total: int, which: String) -> void:
	var rows: int = _rows(which)
	if total <= rows:
		return
	var row: HBoxContainer = _row(parent)
	for turn: Button in [_button(row, "from:%s:%d" % [which, int(_from[which]) - rows], line("ui_newer"), int(_from[which]) > 0),
			_button(row, "from:%s:%d" % [which, int(_from[which]) + rows], line("ui_older"), int(_from[which]) + rows < total)]:
		turn.set_meta(&"turn", "%s:%s" % [which, "newer" if turn.get_index() == 0 else "older"])
		turn.clip_text = false
		turn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var shown: Label = _text(row, line("ui_page") % [SP811.integer(int(_from[which]) + 1), SP811.integer(mini(int(_from[which]) + rows, total)), SP811.integer(total)])
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shown.custom_minimum_size.x = 90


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
	var left: VBoxContainer = _card(halves, PaperTheme.BLUE, line("ui_pick"), &"spider")
	left.get_parent().size_flags_stretch_ratio = 0.8
	if grown.is_empty():
		_text(left, line("ui_no_adults") % SP811.number(SpiderLine.num("grow_days"), 0))
	for id: int in _slice(grown, "measure"):
		_button(left, "pick:%d" % id, _short(state, id), id != picked, id == picked)
	_pager(left, grown.size(), "measure")
	var a_card: Dictionary = SpiderLine.card(state, picked)
	var right: VBoxContainer = _card(halves, PaperTheme.LILAC, line("ui_card") % [SpiderLine.name_of(state, picked), SpiderLine.sex_word(a_card, now), SP811.integer(a_card["g"])], &"lens")
	var readings: int = a_card["n"]
	var verdict: String = SpiderLine.decide(float(a_card["m"]), SpiderLine.expanded_u(readings)) if readings > 0 else ""
	if int(state["bearer"]) == picked:
		_state(right, right.get_child(0), "chip_bearer", DomeShell.GOOD)
	elif not SpiderLine.is_adult(a_card, now):
		_state(right, right.get_child(0), "chip_young", DomeShell.OFF)
	elif readings == 0:
		_state(right, right.get_child(0), "chip_none", DomeShell.OFF)
	else:
		_state(right, right.get_child(0), "chip_" + verdict, DomeShell.GOOD if verdict == SpiderLine.INSIDE else DomeShell.BAD if verdict == SpiderLine.OUTSIDE else DomeShell.CARE)
	if not _low:
		_text(right, SpiderLine.tree_lines(state, picked, 1)[0])
	if readings == 0:
		_text(right, line("ui_no_reading"))
	else:
		_text(right, line("ui_reading") % [SpiderLine.reading_of(a_card), SP811.integer(readings)], BODY)
		_text(right, line("ui_parts") % [SP811.number(SpiderLine.num("k") * SpiderLine.scatter_part(readings), 2), SP811.number(SpiderLine.num("k") * SpiderLine.num("gauge_u_um"), 2)])
		_text(right, line("ui_" + verdict))
	if not a_card["h"]:
		_text(right, line("ui_away") % SpiderLine.name_of(state, picked))
	var is_grown: bool = SpiderLine.is_adult(a_card, now)
	var room: bool = is_grown and readings < int(SpiderLine.num("max_readings"))
	# The keys are dead while the host would refuse them. The card beside them says why.
	var table: String = SpiderLine.table_problem(GameState)
	var takes: HBoxContainer = _row(right)
	_button(takes, "measure:%d:1" % picked, line("ui_take_1"), room and table == "")
	_button(takes, "measure:%d:5" % picked, line("ui_take_5"), room and table == "" and readings + 5 <= int(SpiderLine.num("max_readings")))
	if int(state["bearer"]) > 0:
		_text(right, _bearer_text(state))
	else:
		_why_not = SpiderLine.name_wait(state, picked) if is_grown else line("too_young") % SpiderLine.name_of(state, picked)
		_act("name:%d" % picked, line("ui_name_who") % SpiderLine.name_of(state, picked), a_card["h"] and _why_not == "")
		_text(right, line("ui_window") % [SP811.number(SpiderLine.num("middle_um"), 2), SP811.number(SpiderLine.num("window_um"), 2)])
	# How a reading is taken, and whether the table it is taken on can be trusted today.
	var how: VBoxContainer = _card(halves, PaperTheme.MINT)
	how.get_parent().size_flags_stretch_ratio = 0.75
	_chip(how, "chip_table_ok" if table == "" else "chip_table_bad", DomeShell.GOOD if table == "" else DomeShell.BAD)
	if table != "":
		_text(how, table, SMALL, PaperTheme.WARN)
	elif is_grown and not room:
		_text(how, line("plenty") % [SpiderLine.name_of(state, picked), SP811.integer(readings)])
	else:
		_text(how, line("ui_how") % SP811.number(SpiderLine.num("laser_um"), 2))
	_text(how, line("ui_error") % [SP811.number(SpiderLine.num("k") * SpiderLine.num("scatter_um"), 2), SP811.number(SpiderLine.num("k") * SpiderLine.num("gauge_u_um"), 2)])


func _bearer_text(state: Dictionary) -> String:
	return line("ui_bearer") % [SpiderLine.name_of(state, int(state["bearer"])), SP811.integer(int(state["day"])), CoopUI.player_name(str(state["by"]))]


func _build_pair(state: Dictionary) -> void:
	var now: float = GameClock.elapsed_days
	var dam: int = state["plan"][0]
	var sire: int = state["plan"][1]
	var halves: HBoxContainer = _row(_page)
	for sex: String in [SpiderLine.FEMALE, SpiderLine.MALE]:
		var mothers: bool = sex == SpiderLine.FEMALE
		var which: String = "dam" if mothers else "sire"
		var list: Array[int] = SpiderLine.pairable(state, sex, now)
		var column: VBoxContainer = _card(halves, PaperTheme.PEACH if mothers else PaperTheme.BLUE, line("ui_mother" if mothers else "ui_father"), &"spider")
		var chosen: int = dam if mothers else sire
		for id: int in _slice(list, which):
			_button(column, "%s:%d" % [which, id], _short(state, id), id != chosen and (mothers or dam > 0), id == chosen)
		# Each list turns its own pages: one may be longer than the other.
		_pager(column, list.size(), which)
		if list.is_empty():
			_text(column, line("ui_no_adults") % SP811.number(SpiderLine.num("grow_days"), 0))
		if chosen > 0:
			_text(column, SpiderLine.tree_lines(state, chosen, 1)[0])
		elif mothers:
			_text(column, line("ui_pair_help"), SMALL, PaperTheme.MUTED)
		var retired: int = SpiderLine.retired(state, now).size()
		if not mothers and retired > 0:
			_text(column, line("ui_retired") % [SP811.integer(retired), SP811.number(SpiderLine.num("male_pair_days"), 0)], SMALL, PaperTheme.MUTED)
	var plan: VBoxContainer = _card(halves, PaperTheme.LILAC)
	plan.get_parent().size_flags_stretch_ratio = 0.8
	var kin: String = SpiderLine.kin(state, dam, sire)
	if kin != "":
		_chip(plan, "chip_kin", DomeShell.CARE)
	elif dam > 0:
		_chip(plan, "chip_planned", DomeShell.GOOD)
	_text(plan, line("ui_no_plan") if dam <= 0 else line("ui_pair_now") % SpiderLine.pair_text(state, [dam, sire]), BODY)
	if (state["cur"] as Array).size() == 2:
		_text(plan, line("ui_in_tank") % SpiderLine.pair_text(state, state["cur"]))
	if kin != "":
		_text(plan, line("kin_" + kin))
	for other: Button in [_button(plan, "sire:0", line("ui_loan"), dam > 0 and sire != 0), _button(plan, "plan:0:0", line("ui_founder_plan"), dam > 0)]:
		# These say more than a row's key does: the words may take a second line.
		other.clip_text = false
		other.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_line(state: Dictionary) -> void:
	var halves: HBoxContainer = _row(_page)
	var gens: VBoxContainer = _card(halves, PaperTheme.BLUE, line("ui_gens"), &"spool")
	gens.get_parent().size_flags_stretch_ratio = 1.15
	var rows: Array[Dictionary] = SpiderLine.generations(state)
	for row: Dictionary in rows.slice(maxi(0, rows.size() - (3 if _low else 4))):
		_text(gens, SpiderLine.gen_line(row))
	var tree: VBoxContainer = _card(halves, PaperTheme.LILAC, line("ui_tree") % SpiderLine.name_of(state, picked).to_upper(), &"paper")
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
	var foot: VBoxContainer = _card(halves, PaperTheme.GREEN)
	foot.get_parent().size_flags_stretch_ratio = 0.7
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
		say("")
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
	say(WellUI.said_by(answer))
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

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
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
