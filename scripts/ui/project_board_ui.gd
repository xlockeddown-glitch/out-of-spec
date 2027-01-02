class_name ProjectBoardUI
extends CanvasLayer
## The page of the project board (StationProjects): with no project open, one card for each to pick from; with one
## open, its place, its stage, and a row with a bring key for each thing it needs. The host decides every press.

const GROUP: StringName = &"project_board_page"
const WIDE: float = 1180.0
const LIST_WIDE: float = 1600.0  # two cards beside each other, each with its picture beside its words
const BODY: int = 24
const SMALL: int = 21
const CARD: Color = NotebookSticker.COLOURS[3]
const NOTE: Color = NotebookSticker.COLOURS[5]
const DONE: Color = NotebookSticker.COLOURS[1]
const NOW: Color = NotebookSticker.COLOURS[0]
const LATER: Color = PaperPanel.BUTTON

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PaperPanel.new(StationProjects.word("title"))
var _page: VBoxContainer
var _scroll := ScrollContainer.new()  # only moves when there are more cards than the screen holds
var _message: Label
var _tip: String = ""  # what the message says while nothing was pressed
var _close: Button
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not StationProjects.by_board(GameState, GameState.local_player_id):
		return false
	(tree.current_scene if tree.current_scene != null else from).add_child(ProjectBoardUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = PaperPanel.SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = PaperTheme.theme()
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	_panel.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_panel.body.add_child(_scroll)
	_page = _column(_scroll, 12)
	_page.minimum_size_changed.connect(_fit)
	var said: VBoxContainer = _card(_panel.footer, NOTE)
	_message = _text(said)
	_message.custom_minimum_size.y = 62
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_close = _key(_panel.footer, StationProjects.word("close"), close)
	_close.custom_minimum_size.x = 190
	_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	get_viewport().size_changed.connect(_fit)
	GameState.gem_pouch_changed.connect(_refresh)
	GameState.project_hold_changed.connect(_refresh)
	for stock: Signal in [GameState.stone_changed, GameState.crops_changed, GameState.oirm_changed]:
		stock.connect(_refresh)
	for stock: Signal in [GameState.ore_changed, GameState.silk_changed]:  # these two send the new count
		stock.connect(_refresh.unbind(1))
	_fit()
	_refresh()


func _fit() -> void:
	var room: Vector2 = get_viewport().get_visible_rect().size - Vector2(24.0, 24.0)
	_panel.custom_minimum_size.x = minf(room.x, LIST_WIDE if StationProjects.open_id(GameState) == "" else WIDE)
	var rest: float = _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(_page.get_combined_minimum_size().y, room.y - rest)


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	return column


func _row(parent: Control, gap: int = 14) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", gap)
	parent.add_child(row)
	return row


func _card(parent: Control, tint: Color = CARD) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", ScopeTheme.box(tint.lerp(PaperPanel.PAPER, 0.45), tint.darkened(0.18), 2, 12, 14))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	return _column(card, 8)


func _text(parent: Control, said: String = "", size: int = SMALL, tint: Color = PaperPanel.INK) -> Label:
	var label: Label = PaperPanel.label(PlayerText.glue(said), size, tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _key(parent: Control, caption: String, pressed: Callable, tint: Color = PaperPanel.BUTTON) -> Button:
	var key: Button = PaperPanel.button(caption, pressed, tint)
	key.add_theme_font_size_override(&"font_size", BODY)
	key.custom_minimum_size.y = 72.0  # 48 pixels at 1280 x 720
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(key)
	return key


func _picture(parent: Control, id: String, size: Vector2) -> void:
	var picture := ProjectPicture.new()
	picture.custom_minimum_size = size
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.show_place(id, StationProjects.built(GameState, id))
	parent.add_child(picture)


func _refresh() -> void:
	if _closing or _busy or not is_inside_tree():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var held: String = "" if focused == null else str(_buttons.find_key(focused) if focused is Button and _buttons.find_key(focused) != null else "")
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_stops.clear()
	var id: String = StationProjects.open_id(GameState)
	if id == "":
		_show_list()
	else:
		_show_open(id, int(StationProjects.kept(GameState).stage))
	_fit()
	if _message.text in ["", _tip]:
		_tip = PlayerText.glue(StationProjects.word("tip_list" if id == "" else "tip_ready" + _act() if StationProjects.is_ready(GameState, id) else "worst_first"))
		_message.text = _tip
	for button: Button in _buttons.values():
		if not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if _buttons.has(held) and not _buttons[held].disabled:
		_buttons[held].grab_focus()
	else:
		_stops[0].grab_focus()


## Every project as a card, two to a row.
func _show_list() -> void:
	var ids: Array[String] = StationProjects.ids()
	var all_done: bool = ids.all(func(id: String) -> bool: return StationProjects.is_done(GameState, id))
	_text(_page, StationProjects.word("all_done" if all_done else "intro"), BODY)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 14)
	_page.add_child(grid)
	for id: String in ids:
		var row: Dictionary = StationProjects.row(id)
		var sides: HBoxContainer = _row(_card(grid))
		var left: VBoxContainer = _column(sides, 10)
		left.size_flags_stretch_ratio = 0.68
		_picture(left, id, Vector2(0, 126))
		var card: VBoxContainer = _column(sides, 6)
		_text(card, row.name, 27)
		if StationProjects.is_done(GameState, id):
			_text(card, StationProjects.word("done") % [SP811.integer(StationProjects.kept(GameState).done[id]), _sentence(row.gives)], SMALL, ScopeTheme.CARD_OK)
			continue
		_text(card, row.about)
		_text(left, StationProjects.word("where") % row.place + ".", SMALL, ScopeTheme.CARD_INK_MUTED)
		_text(card, StationProjects.word("gives") % row.gives, SMALL, ScopeTheme.CARD_OK)
		var problem: String = StationProjects.start_problem(GameState, id)
		if problem != "":
			_text(card, problem, SMALL, ScopeTheme.CARD_WARN)
			continue
		var start: Button = _key(left, StationProjects.word("start"), func() -> void: _ask(&"start_station_project", [id]), DONE)
		_buttons["start_" + id] = start


static func _sentence(said: String) -> String:
	return said.left(1).to_upper() + said.substr(1)


func _show_open(id: String, stage: int) -> void:
	var row: Dictionary = StationProjects.row(id)
	var sides: HBoxContainer = _row(_page)
	var left: VBoxContainer = _card(sides)
	left.get_parent().size_flags_stretch_ratio = 0.72
	_picture(left, id, Vector2(0, 210))
	_text(left, row.name, 27)
	_text(left, StationProjects.word("where") % row.place + ".", SMALL, ScopeTheme.CARD_INK_MUTED)
	_text(left, StationProjects.word("gives") % row.gives, SMALL, ScopeTheme.CARD_OK)
	var right: VBoxContainer = _column(sides, 12)
	var steps: HBoxContainer = _row(right, 8)
	for i: int in StationProjects.stages(id).size():
		var chip := PanelContainer.new()
		var tint: Color = DONE if i < stage else NOW if i == stage else LATER
		chip.add_theme_stylebox_override(&"panel", ScopeTheme.box(tint, tint.darkened(0.25), 3, 14, 8))
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps.add_child(chip)
		var named: Label = _text(chip, StationProjects.word("step_done" if i < stage else "step_now" if i == stage else "step") % [SP811.integer(i + 1), StationProjects.stages(id)[i].name], SMALL)
		named.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		named.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for need: Dictionary in StationProjects.needs(id, stage):
		_show_need(right, id, stage, need)
	if StationProjects.is_ready(GameState, id):
		_text(_card(right, DONE), StationProjects.word("go_there" + _act()) % row.place, BODY)


## The end of a word's key for a stage that ends with other work than a lift.
static func _act() -> String:
	var kind: String = StationProjects.act_now(GameState)
	return "" if kind == StationProjects.LIFT else "_" + kind


func _show_need(parent: Control, id: String, stage: int, need: Dictionary) -> void:
	var item: Dictionary = StationProjects.item(need.item)
	var here: int = StationProjects.brought(GameState, need.item)
	var row: HBoxContainer = _row(_card(parent))
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(62, 62)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.draw.connect(func() -> void: ProjectPicture.icon(dot, need.item, Vector2(31, 31), 27.0))
	row.add_child(dot)
	var words: VBoxContainer = _column(row, 6)
	_text(words, StationProjects.word("use") % [item.name, need.for], BODY)
	var bar := ProgressBar.new()
	bar.max_value = need.n
	bar.value = here
	bar.show_percentage = false
	bar.custom_minimum_size.y = 16
	bar.add_theme_stylebox_override(&"background", ScopeTheme.box(LATER, LATER.darkened(0.2), 2, 8, 0))
	bar.add_theme_stylebox_override(&"fill", ScopeTheme.box(DONE.darkened(0.15), DONE.darkened(0.35), 2, 8, 0))
	words.add_child(bar)
	var counted: String = StationProjects.word("here") % [SP811.integer(here), SP811.integer(need.n)]
	if here < need.n:
		counted += " " + StationProjects.word("needed") % [SP811.integer(StationProjects.stock(GameState, need.item)), item.from]
	_text(words, counted, SMALL, ScopeTheme.CARD_INK_MUTED)
	var n: int = StationProjects.can_bring(GameState, need.item)
	var key: Button = _key(row, StationProjects.word("brought") if here >= need.n else StationProjects.word("bring") % SP811.integer(n) if n > 0 else StationProjects.word("none_left"),
			func() -> void: _ask(&"bring_station_project", [id, stage, need.item, here]), DONE)
	key.custom_minimum_size.x = 210
	key.size_flags_horizontal = Control.SIZE_SHRINK_END
	key.disabled = n <= 0
	_buttons["bring_" + str(need.item)] = key


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops else null


func _ask(action: StringName, args: Array) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	_message.text = ""
	var answer: String = await FarmCommands.request(action, args)
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(answer)
	_refresh()


func _process(_delta: float) -> void:
	if not StationProjects.by_board(GameState, GameState.local_player_id):
		close()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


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
	var way: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		way = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		way = 1
	if way != 0 and _busy:
		_close.grab_focus()
	elif way != 0:
		_stops[posmod(_stops.find(focused) + way, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
