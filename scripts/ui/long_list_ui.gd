class_name LongListUI
extends Control
## Kestrel's Long List: what late credits buy. The list is on the left, and what is picked turns on
## a stand on the right with its price, what it does and one button: BUY (pressed twice, with the
## price the second time), then PUT IT UP, which closes the list and hands it to build mode.
## It opens on the farm from the actions menu. Its words are in data/showpieces.json [PLACEHOLDER].
##
## More pages: each is a control of its own with open(), close(), step_back() -> bool (true when it
## took something back itself) and page_shows() -> bool, added with one add_page() in _ready(). The
## yard is the first page. With only one page to show there are no tabs.

## PUT IT UP was pressed for this showpiece. The farm's build mode takes it from here.
signal put_up(id: String)

const ACTION: StringName = &"open_long_list"
## [PLACEHOLDER] sizes, px. All of it fits 1280 by 720 at the largest text size.
const PANEL_WIDTH: float = 960.0
const LIST_WIDTH: float = 400.0
const VIEW_SIZE := Vector2i(480, 220)
const TURN_RAD_S: float = 0.5
const YARD: String = "yard"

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
var _glyph: Label
var _turntable: Node3D
var _camera: Camera3D
var _model: ShowpieceModel
## BUY has been pressed once for what is picked.
var _armed: bool = false
var _waiting: bool = false
## Page id -> what is shown for it, and its tab in the header.
var _pages: Dictionary[String, Control] = {}
var _tab_buttons: Dictionary[String, Button] = {}
var _tabs: HBoxContainer
var _page: String = YARD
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
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	column.add_child(_header())
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override(&"separation", 8)
	glass.add_child(inner)
	inner.add_child(ScopeTheme.label(Showpieces.line("intro"), ScopeTheme.INK_MUTED, 16))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 16)
	inner.add_child(sides)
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
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_close_button.add_child(_glyph)
	add_page(YARD, "YARD", glass)  # [PLACEHOLDER]
	var lots := LotsPage.new()
	lots.left_shop.connect(func() -> void: _close_button.grab_focus())
	add_page("lots", OwnMoon.line("tab"), lots)
	column.add_child(_close_button)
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
	title.add_theme_font_size_override(&"font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override(&"separation", 6)
	line.add_child(_tabs)
	_funds = Label.new()
	_funds.theme_type_variation = ScopeTheme.TITLE
	_funds.add_theme_font_size_override(&"font_size", 22)
	_funds.custom_minimum_size.x = 130.0
	_funds.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(_funds)
	return header


## Adds a page and its tab. See the top of this file for what a page can do.
func add_page(id: String, words: String, page: Control) -> void:
	_pages[id] = page
	if page.get_parent() == null:
		_pages[YARD].get_parent().add_child(page)
		page.hide()
	var tab: Button = ScopeTheme.button(words, 16)
	tab.name = "Tab" + id.to_pascal_case()
	tab.pressed.connect(show_page.bind(id))
	PadPlace.tag(tab, "tab:" + id)
	_tab_buttons[id] = tab
	_tabs.add_child(tab)


func show_page(id: String) -> void:
	if id == _page or not _can_show(id):
		return
	_armed = false
	_leave_page()
	_page = id
	for other: String in _pages:
		_pages[other].visible = other == id
	_refresh()
	if id == YARD:
		_rows[picked].grab_focus()
	else:
		_pages[id].call(&"open")


func _leave_page() -> void:
	if _page != YARD:
		_pages[_page].call(&"close")


func _can_show(id: String) -> bool:
	return id == YARD or _pages[id].call(&"page_shows")


## The page that shows has its tab grey. A page that can't be shown has none.
func _refresh_tabs() -> void:
	var many: int = 0
	for id: String in _pages:
		_tab_buttons[id].visible = _can_show(id)
		_tab_buttons[id].disabled = id == _page
		many += 1 if _can_show(id) else 0
	_tabs.visible = many > 1


## The right side: the stand, then the name, what it is, whose it is, and the one button.
func _detail() -> VBoxContainer:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override(&"separation", 6)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(VIEW_SIZE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(holder)
	var view := SubViewport.new()
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = ScopeTheme.SHADOW
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ScopeTheme.ENAMEL_TOP
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 1.1
	view.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	view.add_child(_camera)
	_turntable = Node3D.new()
	view.add_child(_turntable)
	_title = ScopeTheme.label("", ScopeTheme.INK, 22)
	side.add_child(_title)
	_blurb = ScopeTheme.label("", ScopeTheme.INK_MUTED, 16)
	side.add_child(_blurb)
	_state = ScopeTheme.label("", ScopeTheme.INK, 16)
	side.add_child(_state)
	_act = ScopeTheme.button("", 20)
	_act.name = &"Act"
	_act.pressed.connect(_on_act)
	PadPlace.tag(_act, "act", true)
	side.add_child(_act)
	_note = ScopeTheme.label("", ScopeTheme.INK, 16)
	_note.name = &"Note"
	side.add_child(_note)
	return side


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


func _process(delta: float) -> void:
	if visible:
		_turntable.rotation.y += TURN_RAD_S * delta
		ScopeTheme.refresh_badge(_glyph)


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
	_note.text = ""
	_waiting = false
	show()
	_page = YARD
	for id: String in _pages:
		_pages[id].visible = id == YARD
	var first: String = picked if _rows.has(picked) else Showpieces.ids()[0]
	picked = ""
	pick(first)
	_rows[first].grab_focus()


func close() -> void:
	if visible:
		_leave_page()
		hide()
		RoverController.input_blocked = _blocked_before
		_show_model("")


## Esc and BACK: takes back a BUY that waits for its second press, else closes.
func step_back() -> void:
	if _page != YARD:
		if not _pages[_page].call(&"step_back"):
			close()
		return
	if _armed:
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
	if _model != null:
		_model.free()
		_model = null
	if id == "":
		return
	_model = ShowpieceModel.make(id)
	_turntable.add_child(_model)
	_turntable.rotation.y = 0.35
	# The widest side and the height, as seen from a little above.
	var spec: Dictionary = Showpieces.spec(id)
	var across: float = maxf(maxi(spec["wide"], spec["deep"]) * Terrain.CELL_M * 0.62, float(spec["height"]) * 1.55)
	var middle := Vector3(0.0, float(spec["height"]) * 0.46, 0.0)
	var back: float = across / (2.0 * tan(deg_to_rad(_camera.fov) / 2.0)) + 1.0
	_camera.position = middle + Vector3(0.0, 0.38, 1.0).normalized() * back
	_camera.look_at_from_position(_camera.position, middle, Vector3.UP)


func _on_changed() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	_funds.text = "%s CR" % SP811.integer(GameState.credits)
	_refresh_tabs()
	for id: String in _rows:
		_rows[id].text = "%s   %s" % [Showpieces.title(id), _short_state(id)]
	if picked == "":
		return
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
	if had_focus and _act.disabled and not _waiting and _page == YARD:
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
	return "%s CR to go." % SP811.integer(short) if short > 0 else "There is only one. It earns nothing, and it is yours for good."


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
		_note.text = answer if answer != "" else "Sold. She has already turned the page."
