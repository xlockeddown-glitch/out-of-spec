class_name NotebookUI
extends Control
## The field notebook: a page each for fish, tarantulas, recipes, animals and pets, colony
## finds and gauge blocks, with what is found, how many there are, and "???" with a hint for
## the rest. The actions menu opens it on the farm and in the dome (no key is free for it).
## It only reads GameState (Notebook works out the pages) and saves nothing; a co-op guest
## sees what the host has synced. Every word, size and number here is a [PLACEHOLDER].

const TITLE: String = "FIELD NOTEBOOK"
const ACTION: StringName = &"open_notebook"
## Turn the page: LB and RB on a pad, and the same two actions' keys.
const PAGE_BACK: StringName = &"setpoint_down"
const PAGE_ON: StringName = &"setpoint_up"
const HOW_TO_LINE: String = "%s and %s turn the page."
const FOUND_LINE: String = "%s of %s found"
const SECTION_LINE: String = "%s   (%s)"
## The count beside a section's title, where a page has more than one.
const SECTION_COUNT: String = "   %s of %s"
## On a full page. Only a stamp: a reward would have to be saved.
const STAMP_TEXT: String = "PAGE FULL"
const COLUMNS: int = 2
const ROW_WIDTH: float = 490.0
const LIST_HEIGHT: float = 400.0

var _page: StringName = Notebook.FISH
## A rebuild is already queued for the end of this frame.
var _dirty: bool = false
var _tab_buttons: Dictionary[StringName, Button] = {}
var _found: Label
var _stamp: PanelContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _how_to: Label
var _close_button: Button
## The page's rows in order, as shown.
var _rows: Array[Control] = []
var _focus_before: Control
var _blocked_before: bool = false


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	title.add_theme_font_size_override(&"font_size", 30)
	header.add_child(title)
	column.add_child(header)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 8)
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for entry: Dictionary in Notebook.PAGES:
		var button := Button.new()
		button.name = "Tab_%s" % entry["id"]
		button.text = entry["label"]
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_font_size_override(&"font_size", 18)
		button.pressed.connect(_select.bind(entry["id"]))
		tabs.add_child(button)
		_tab_buttons[entry["id"]] = button
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 16)
	column.add_child(top)
	_found = PlanBoardUI._label("", ScopeTheme.CARD_INK, 22)
	_found.name = &"Found"
	_found.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_found)
	_stamp = ScopeTheme.chip(STAMP_TEXT, ScopeTheme.TERRA_DARK, ScopeTheme.INK, 20)
	_stamp.name = &"Stamp"
	top.add_child(_stamp)
	var canvas := PanelContainer.new()
	canvas.theme_type_variation = ScopeTheme.PHONE_CARD
	column.add_child(canvas)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(ROW_WIDTH * COLUMNS + 40.0, LIST_HEIGHT)
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	canvas.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 8)
	_scroll.add_child(_list)
	var bottom := HBoxContainer.new()
	column.add_child(bottom)
	_how_to = PlanBoardUI._label("", ScopeTheme.CARD_INK_MUTED, 18)
	_how_to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_how_to.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(_how_to)
	_close_button = Button.new()
	_close_button.add_theme_font_size_override(&"font_size", 22)
	_close_button.pressed.connect(close)
	bottom.add_child(_close_button)
	# What the pages show changes with these.
	for changed: Signal in [GameState.cooking_changed, GameState.pets_changed, GameState.animals_changed,
			GameState.enclosures_changed, GameState.house_changed, GameState.blocks_changed, GameState.farm_loaded]:
		changed.connect(_on_changed)
	GameState.walk_areas_changed.connect(_on_changed.unbind(1))
	_tab_buttons[_page].button_pressed = true
	hide()


func _process(_delta: float) -> void:
	if visible:
		_name_keys()


## The keys follow the device, as the phone's buttons do.
func _name_keys() -> void:
	_how_to.text = HOW_TO_LINE % [Controls.prompt(PAGE_BACK), Controls.prompt(PAGE_ON)]
	_close_button.text = "CLOSE  (%s)" % Controls.prompt(&"ui_cancel")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		# Not over another panel.
		if event.is_action_pressed(ACTION) and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if event.is_action_pressed(ACTION) or event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(PAGE_BACK):
		_turn(-1)
	elif event.is_action_pressed(PAGE_ON):
		_turn(1)
	# No key or pad press reaches the farm behind the notebook.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	# Opening again while open must not save our own block as the old state.
	if not visible:
		_blocked_before = RoverController.input_blocked
		_focus_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	_name_keys()
	show()
	_refresh()
	_scroll.scroll_vertical = 0
	_tab_buttons[_page].grab_focus()


## Hides the notebook and gives the focus back to what had it before open().
func close() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before
	hide()
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()
	else:
		var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if owner != null and is_ancestor_of(owner):
			owner.release_focus()


## If the notebook is torn down while open, the rover gets its controls back.
func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


func current_page() -> StringName:
	return _page


func _select(page: StringName) -> void:
	_page = page
	_scroll.scroll_vertical = 0
	_refresh()


## The page `way` further on, round the ends, with the focus on its tab.
func _turn(way: int) -> void:
	var ids: Array[StringName] = _tab_buttons.keys()
	var to: StringName = ids[posmod(ids.find(_page) + way, ids.size())]
	_tab_buttons[to].button_pressed = true
	_tab_buttons[to].grab_focus()
	_select(to)


func _on_changed() -> void:
	# A farm load fires many of these in a row: one rebuild at the end of the frame.
	if visible and not _dirty:
		_dirty = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_dirty = false
	if visible:
		_refresh()


func _refresh() -> void:
	# A rebuild must not strand a pad: remember which row had the focus.
	var focused: int = _rows.find(get_viewport().gui_get_focus_owner() if is_inside_tree() else null)
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	var sections: Array[Dictionary] = Notebook.sections(_page, GameState, GameState.local_player_id)
	var all: Array[int] = Notebook.tally(sections)
	_found.text = FOUND_LINE % [SP811.integer(all[0]), SP811.integer(all[1])]
	_stamp.visible = all[1] > 0 and all[0] == all[1]
	# Each row's place, so the D-pad goes row to row over the gap between two sections.
	var lines: Array[Array] = []
	for section: Dictionary in sections:
		var own: Array[int] = Notebook.tally([section] as Array[Dictionary])
		var count: String = SECTION_COUNT % [SP811.integer(own[0]), SP811.integer(own[1])] if sections.size() > 1 else ""
		_list.add_child(PlanBoardUI._label(SECTION_LINE % [section["title"] + count, section["whose"]], ScopeTheme.TERRA_DARK, 18))
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override(&"h_separation", 8)
		grid.add_theme_constant_override(&"v_separation", 8)
		_list.add_child(grid)
		for i: int in (section["rows"] as Array).size():
			var node: Control = _row_node(section["rows"][i])
			grid.add_child(node)
			_rows.append(node)
			if i % COLUMNS == 0:
				lines.append([])
			lines[-1].append(node)
	_link(lines)
	if focused >= 0:
		(_rows[mini(focused, _rows.size() - 1)] if not _rows.is_empty() else _tab_buttons[_page] as Control).grab_focus()


## Tabs, then each line of rows, then CLOSE. Set by hand, because rows the scroll hides are not found.
func _link(lines: Array[Array]) -> void:
	var tab: Button = _tab_buttons[_page]
	for button: Button in _tab_buttons.values():
		button.focus_neighbor_bottom = button.get_path_to(lines[0][0] if not lines.is_empty() else _close_button)
	_close_button.focus_neighbor_top = _close_button.get_path_to(lines[-1][0] if not lines.is_empty() else tab)
	for at: int in lines.size():
		for i: int in lines[at].size():
			var row: Control = lines[at][i]
			var up: Control = tab if at == 0 else lines[at - 1][mini(i, lines[at - 1].size() - 1)]
			var down: Control = _close_button if at == lines.size() - 1 else lines[at + 1][mini(i, lines[at + 1].size() - 1)]
			row.focus_neighbor_top = row.get_path_to(up)
			row.focus_neighbor_bottom = row.get_path_to(down)
			row.focus_neighbor_left = row.get_path_to(lines[at][maxi(i - 1, 0)])
			row.focus_neighbor_right = row.get_path_to(lines[at][mini(i + 1, lines[at].size() - 1)])


func _row_node(row: Dictionary) -> PanelContainer:
	var found: bool = row["found"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	card.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.ENAMEL if found else ScopeTheme.ENAMEL_INSET, ScopeTheme.ENAMEL_LIP, 2, 8, 8))
	card.focus_mode = Control.FOCUS_ALL
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override(&"separation", 0)
	card.add_child(words)
	var name_label: Label = PlanBoardUI._label(row["name"], ScopeTheme.CARD_INK if found else ScopeTheme.CARD_INK_MUTED, 20)
	name_label.name = &"Name"
	var text: Label = PlanBoardUI._label(row["text"], ScopeTheme.CARD_INK_MUTED, 16)
	text.name = &"Text"
	for label: Label in [name_label, text]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(label)
	var ring := Panel.new()
	ring.name = &"FocusRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override(&"panel", ScopeTheme.focus_box())
	ring.hide()
	card.add_child(ring)
	card.focus_entered.connect(ring.show)
	card.focus_exited.connect(ring.hide)
	return card
