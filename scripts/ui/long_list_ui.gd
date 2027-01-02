class_name LongListUI
extends Control
## Kestrel's Long List: what late credits buy. The list is on the left, and what is picked turns on
## a stand on the right with its price, what it does and one button: BUY (pressed twice, with the
## price the second time), then PUT IT UP, which closes the list and hands it to build mode.
## It opens on the farm from the actions menu. Its words are in data/showpieces.json [PLACEHOLDER].
## All of that is its first page, the yard's. more_pages() has the others, and a row of tabs over
## the pages is there as soon as there is more than one.

## PUT IT UP was pressed for this showpiece. The farm's build mode takes it from here.
signal put_up(id: String)

const ACTION: StringName = &"open_long_list"
## [PLACEHOLDER] sizes, px. All of it fits 1280 by 720 at the largest text size.
const PANEL_WIDTH: float = 960.0
const LIST_WIDTH: float = 400.0
const TITLE_SIZE: int = 36
const TITLE_STICKER: float = 46.0
const TAB_STICKER: float = 30.0
const YARD_TAB: String = "FOR THE YARD"  # [PLACEHOLDER]
const TAB_PASTELS: Array[Color] = [PaperTheme.GREEN, PaperTheme.PEACH, PaperTheme.BLUE, PaperTheme.LILAC]

var picked: String = ""
var _rows: Dictionary[String, Button] = {}
var _list: VBoxContainer
var _funds: Label
var _title: Label
var _blurb: Label
var _state: Label
var _act: Button
var _note: Label
var _close_button: Button
var _stand: LongListStand
var _yard: VBoxContainer
var _tabs: HBoxContainer
var _pages: Array[LongListPage] = []
## Which page is up: 0 is the yard's, 1 the first of _pages.
var page: int = 0
var _model: ShowpieceModel
## BUY has been pressed once for what is picked.
var _armed: bool = false
var _waiting: bool = false
var _blocked_before: bool = false


## The pages after the yard's, in the order of their tabs, one to a line.
static func more_pages() -> Array[LongListPage]:
	return [
		PetsPage.new(),
		LongListGifts.new(),
		LotsPage.new(),
	]


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# The farm and the clock behind it go dim, as behind every other page.
	var shade := ColorRect.new()
	shade.color = Color(ScopeTheme.GLASS_DEEP, 0.68)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	column.add_child(_header())
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override(&"separation", 8)
	column.add_child(_tabs)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	_yard = VBoxContainer.new()
	_yard.add_theme_constant_override(&"separation", 8)
	glass.add_child(_yard)
	_add_tab(YARD_TAB, &"lamp")
	_pages = more_pages()
	for more: LongListPage in _pages:
		more.hide()
		glass.add_child(more)
		_add_tab(more.tab(), more.picture())
	_yard.add_child(ScopeTheme.label(Showpieces.line("intro"), PaperTheme.MUTED, 16))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 16)
	_yard.add_child(sides)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = LIST_WIDTH
	_list.add_theme_constant_override(&"separation", 6)
	sides.add_child(_list)
	for id: String in Showpieces.ids():
		var row: Button = ScopeTheme.button("", 18)
		row.name = id.to_pascal_case()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_entered.connect(pick.bind(id))
		row.pressed.connect(pick.bind(id))
		PadPlace.tag(row, id)
		_rows[id] = row
		_list.add_child(row)
	sides.add_child(_detail())
	_close_button = ScopeTheme.button("BACK  (%s)" % Controls.key_label(&"ui_cancel"), 20)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(step_back)
	column.add_child(_close_button)
	PaperTheme.tint(_close_button, PaperTheme.PEACH)
	FieldPanel.close_badge(_close_button)
	GameState.credits_changed.connect(_on_changed.unbind(1))
	GameState.structures_changed.connect(_on_changed)
	GameState.farm_loaded.connect(_on_changed)
	hide()


func _header() -> PanelContainer:
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var line := HBoxContainer.new()
	header.add_child(line)
	var title := Label.new()
	title.text = Showpieces.line("title")
	title.theme_type_variation = ScopeTheme.TITLE
	line.add_child(title)
	var sticker: PaperSticker = PaperTheme.dress_title(title, &"case", PaperTheme.HONEY)
	# The list is as tall as a small screen lets it be, so its picture and title are smaller.
	title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	sticker.custom_minimum_size = Vector2.ONE * TITLE_STICKER
	_funds = Label.new()
	_funds.theme_type_variation = ScopeTheme.TITLE
	_funds.add_theme_font_size_override(&"font_size", 22)
	line.add_child(_funds)
	return header


## The right side: the stand, then the name, what it is, whose it is, and the one button.
func _detail() -> VBoxContainer:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override(&"separation", 6)
	_stand = LongListStand.new()
	side.add_child(_stand)
	_title = ScopeTheme.label("", PaperTheme.INK, 22)
	side.add_child(_title)
	_blurb = ScopeTheme.label("", PaperTheme.MUTED, 16)
	side.add_child(_blurb)
	_state = ScopeTheme.label("", PaperTheme.INK, 16)
	side.add_child(_state)
	_act = ScopeTheme.button("", 20)
	_act.name = &"Act"
	FieldPanel.set_primary(_act)
	_act.pressed.connect(_on_act)
	PadPlace.tag(_act, "act", true)
	side.add_child(_act)
	_note = ScopeTheme.label("", PaperTheme.INK, 16)
	_note.name = &"Note"
	side.add_child(_note)
	return side


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	var toggled: bool = event.is_action_pressed(ACTION)
	if not visible:
		if toggled and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled:
		close()
	elif event.is_action_pressed(&"ui_cancel"):
		step_back()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	if visible:
		return
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_waiting = false
	show()
	turn_to(page if page == 0 or _pages[page - 1].is_there() else 0)


## Shows page `to`: 0 is the yard's, then _pages in order.
func turn_to(to: int) -> void:
	if page > 0:
		_pages[page - 1].close_page()
	page = to
	set_meta(PhoneZoom.BESIDE_PHONE, page > 0 and _pages[page - 1] is LotsPage)
	_yard.visible = page == 0
	for i: int in _pages.size():
		_pages[i].visible = i == page - 1
	_note.text = ""
	_armed = false
	_refresh_tabs()
	if page > 0:
		_show_model("")
		_refresh()
		_pages[page - 1].open_page()
		_pages[page - 1].first_focus().grab_focus()
		return
	var first: String = picked if _rows.has(picked) else Showpieces.ids()[0]
	picked = ""
	pick(first)
	_rows[first].grab_focus()


func _add_tab(text: String, picture: StringName) -> void:
	var tab: Button = ScopeTheme.button(text, 18)
	tab.toggle_mode = true
	tab.pressed.connect(turn_to.bind(_tabs.get_child_count()))
	PadPlace.tag(tab, "tab " + text)
	PaperTheme.pin(tab, PaperSticker.new(picture, TAB_PASTELS[_tabs.get_child_count()], TAB_STICKER), 8.0)
	_tabs.add_child(tab)


## A page that isn't there today has no tab, and one page alone needs none.
func _refresh_tabs() -> void:
	for i: int in _tabs.get_child_count():
		var tab := _tabs.get_child(i) as Button
		tab.visible = i == 0 or _pages[i - 1].is_there()
		tab.set_pressed_no_signal(i == page)
		PaperTheme.mark(tab, TAB_PASTELS[i], i == page, TAB_STICKER + 14.0, 14.0)
		for state: StringName in [&"pressed", &"hover_pressed"]:
			tab.add_theme_stylebox_override(state, tab.get_theme_stylebox(&"normal"))
	_tabs.visible = _tabs.get_children().filter(func(tab: Button) -> bool: return tab.visible).size() > 1


func close() -> void:
	if visible:
		if page > 0:
			_pages[page - 1].close_page()
		hide()
		RoverController.input_blocked = _blocked_before
		_show_model("")


## Esc and BACK: takes back a BUY that waits for its second press, else closes.
func step_back() -> void:
	if page > 0:
		if not _pages[page - 1].step_back():
			close()
	elif _armed:
		_armed = false
		_refresh()
		_rows[picked].grab_focus()
	else:
		close()


## Shows `id` on the stand. Another pick takes back a half pressed BUY.
func pick(id: String) -> void:
	if id == picked or not visible:
		return
	picked = id
	_armed = false
	_note.text = ""
	_show_model(id)
	_refresh()


func _show_model(id: String) -> void:
	_model = ShowpieceModel.make(id) if id != "" else null
	var spec: Dictionary = Showpieces.spec(id)
	_stand.put(_model, maxi(int(spec.get("wide", 1)), int(spec.get("deep", 1))) * Terrain.CELL_M, float(spec.get("height", 1.0)))


func _on_changed() -> void:
	if visible:
		_refresh_tabs()
		_refresh()
		if page > 0:
			_pages[page - 1].refresh()


func _refresh() -> void:
	_funds.text = "%s CR" % SP811.integer(GameState.credits)
	for id: String in _rows:
		_rows[id].text = "%s   %s" % [Showpieces.title(id), _short_state(id)]
	if picked == "" or page > 0:
		return
	LongListPage.mark_rows(_rows, picked)
	_title.text = Showpieces.title(picked)
	_blurb.text = str(Showpieces.row(picked)["blurb"])
	_state.text = _long_state(picked)
	var owned: bool = GameState.showpieces.has(picked)
	if owned:
		_armed = false
	var price: int = Showpieces.price(picked)
	var had_focus: bool = _act.has_focus()
	if owned:
		_act.text = "PUT IT UP" if _in_shed(picked) else "IT IS UP"
		_act.disabled = not _in_shed(picked)
	else:
		_act.text = ("PRESS AGAIN TO PAY %s CR" if _armed else "BUY  %s CR") % SP811.integer(price)
		_act.disabled = GameState.credits < price
	if had_focus and _act.disabled and not _waiting:
		_rows[picked].grab_focus()


func _in_shed(id: String) -> bool:
	return id in Showpieces.in_the_shed(GameState.showpieces, GameState.structures)


## [PLACEHOLDER] words for a row's right end.
func _short_state(id: String) -> String:
	if not GameState.showpieces.has(id):
		return "%s CR" % SP811.integer(Showpieces.price(id))
	return "in the shed" if _in_shed(id) else "on the farm"


func _long_state(id: String) -> String:
	if GameState.showpieces.has(id):
		var where: String = "It waits in the shed." if _in_shed(id) else "It stands on the farm. Build mode moves it or takes it in."
		return (Showpieces.bought_text(GameState, id) + " " + where).strip_edges()
	var short: int = Showpieces.price(id) - GameState.credits
	return "%s CR to go." % SP811.integer(short) if short > 0 else "There is only one. It does not earn anything, but you keep it for good."


func _on_act() -> void:
	if _waiting:
		return
	if GameState.showpieces.has(picked):
		var id: String = picked
		close()
		put_up.emit(id)
		return
	if not _armed:
		_armed = true
		_refresh()
		return
	_armed = false
	_waiting = true
	var asked: String = picked
	var answer: Variant = await FarmCommands.request(&"buy_showpiece", [asked])
	_waiting = false
	if not is_inside_tree() or not visible:
		return
	_refresh()
	if asked == picked and answer is String:
		_note.text = answer if answer != "" else "Sold. She's crossed it off her list."
