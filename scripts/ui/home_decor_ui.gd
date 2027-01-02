class_name HomeDecorUI
extends CanvasLayer
## The page where a player decorates one tarantula's home (HomeDecor). On the left is that home, alive,
## with the marked piece in it. On the right are pictures of the pieces, one tab for each kind. A piece the
## farm has goes in with one press. Opened from a close look at a home (TankCloseup) and from the panel for
## her care bed (SubstratePanel). Every size is a [PLACEHOLDER].

const TITLE := "Decorate this home"
const ONLY_LOOKS := "These are only for looks. They don't change her care."
const PUT_IN := "PUT IT IN"
const BUY := "BUY IT AND PUT IT IN (%s CR)"
const NOT_YET := "NOT YET"
const IN_HERE := "IN THIS HOME"
const HERE_NOW := "This is in her home now."
const HAVE_IT := "You have this. You can use it in every home."
const COSTS := "This costs %s CR. You buy it once, and then you can use it in every home."
const BED_STAYS := "Her care bed stays under the soil you choose, and it still works."
const CREDITS := "%s CR"
const STICKERS: Dictionary[String, StringName] = { "hide": &"door", "plants": &"leaf", "soil": &"soil", "backdrop": &"scene" }
const COLORS: Dictionary[String, Color] = { "hide": PaperTheme.PEACH, "plants": PaperTheme.GREEN, "soil": PaperTheme.HONEY, "backdrop": PaperTheme.BLUE }
const MOST := Vector2(1640, 920)
const EDGE := 24.0
## The page is laid out for a screen at least this large, in its own units, and drawn smaller or larger to fit.
const LEAST := Vector2(1180, 620)
const COLUMNS := 3
## Pixels of a small picture for each unit it is wide.
const SHARP := 2.0
const SKY := Color(0.93, 0.86, 0.72)
const LIGHT := Color(1.0, 0.95, 0.86)

var tank: String
var kind: String = HomeDecor.HIDE
## The marked piece. "" is the one the home came with.
var marked: String = ""
var _species: String
var _host := Control.new()
var _sheet: FieldPanel
var _money: PanelContainer
var _tabs: Dictionary[String, Button] = {}
var _grid := GridContainer.new()
var _tiles: Array[Tile] = []
var _view: SubViewport
var _home: ModelSlot
var _turn: Node3D
var _name: Label
var _about: Label
var _main: Button
var _close: Button
var _age: float = 0.0
var _busy: bool = false
var _blocked: bool
var _before: Control
var _stick := Controls.Stick.new()


## One piece: its picture, its name, and whether it is here, owned, for sale or still to be earned.
class Tile:
	extends Button

	var id: String
	var words: Label
	var state: Label
	var _tick: PaperSticker
	var _view: SubViewport

	func _init(piece: String, called: String, view: SubViewport) -> void:
		id = piece
		name = "Piece_" + (piece if piece != "" else "own")
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_EXPAND_FILL
		_view = view
		add_child(view)
		var column := VBoxContainer.new()
		column.mouse_filter = MOUSE_FILTER_IGNORE
		column.add_theme_constant_override(&"separation", 0)
		add_child(column)
		column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		var picture := TextureRect.new()
		picture.texture = view.get_texture()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.size_flags_vertical = SIZE_EXPAND_FILL
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		# The picture is taken again when its room changes, so it always fills it.
		picture.resized.connect(func() -> void: view.size = Vector2i((picture.size * SHARP).max(Vector2(64, 64))))
		column.add_child(picture)
		words = _line(column, called, PaperTheme.INK)
		state = _line(column, "", PaperTheme.MUTED)
		_tick = PaperSticker.new(&"tick", PaperTheme.MINT, 44)
		_tick.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_tick)
		_tick.position = Vector2(8, 8)

	func _line(column: Control, text_now: String, color: Color) -> Label:
		var label: Label = ScopeTheme.label(text_now, color, 20)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.mouse_filter = MOUSE_FILTER_IGNORE
		column.add_child(label)
		return label

	func show_state(farm: Node, here: bool, on: bool, color: Color) -> void:
		_tick.visible = here
		var cost: int = HomeDecor.price(farm, id)
		var has: bool = id == "" or HomeDecor.owns(farm, id)
		state.text = "In this home" if here else "You have this" if has else CREDITS % SP811.integer(cost) if cost > 0 else "Not yet"
		state.add_theme_color_override(&"font_color", PaperTheme.GOOD if here else PaperTheme.INK if cost > 0 else PaperTheme.MUTED)
		PaperTheme.mark(self, color.lerp(Color.WHITE, 0.35 if on else 0.66), on)


## Opens the page for a home, or returns null where nobody lives or another page is open.
static func open(parent: Node, tank_key: String) -> HomeDecorUI:
	if not SpiderCare.lives_here(GameState, tank_key) or QuestsUI.other_panel_open(parent.get_tree()):
		return null
	var page := HomeDecorUI.new()
	page.tank = tank_key
	parent.add_child(page)
	return page


func _ready() -> void:
	name = "HomeDecorUI"
	layer = 90
	_species = SpiderCare.species_of(GameState, tank)
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_child(_host)
	_host.add_to_group(QuestsUI.MODAL_GROUP)
	_host.set_meta(PhoneZoom.OWN_FIT, true)
	_host.mouse_force_pass_scroll_events = false
	_host.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	_sheet = FieldPanel.build(_host, TITLE, 0.0, true, &"door", PaperTheme.PEACH)
	(_sheet.body.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var who: PanelContainer = FieldPanel.chip()
	FieldPanel.set_chip(who, Substrates.species_name(_species), PaperTheme.LILAC)
	_money = FieldPanel.chip()
	for chip: PanelContainer in [who, _money]:
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(chip.get_child(0) as Label).add_theme_font_size_override(&"font_size", 22)
		_sheet.header.add_child(chip)
	var row: HBoxContainer = FieldPanel.side_by_side(_sheet.body)
	row.add_theme_constant_override(&"separation", 22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_view(row)
	_build_choices(row)
	_sheet.note.text = ONLY_LOOKS
	_sheet.note.add_theme_font_size_override(&"font_size", 20)
	_main = _sheet.key(PUT_IN, _put_marked)
	FieldPanel.set_primary(_main)
	_close = _sheet.close_key("CLOSE", close)
	GameState.gem_pouch_changed.connect(_refresh)
	GameState.credits_changed.connect(_refresh.unbind(1))
	GameState.enclosures_changed.connect(_refresh)
	GameState.farm_loaded.connect(_loaded)
	get_viewport().size_changed.connect(_fit)
	_fit()
	show_kind(kind)
	_focus_marked()


func _build_view(row: Control) -> void:
	var left: VBoxContainer = FieldPanel.stack(row, 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.8
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", ScopeTheme.box(SKY, NotebookPaper.PAPER_EDGE.darkened(0.16), 4, 14, 4))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	_view = _stage(SKY)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(_view)
	_turn = Node3D.new()
	_view.add_child(_turn)
	_home = _furnished(_turn, _species)
	var spider: Node3D = PlushSpider.make(_species)
	_turn.add_child(spider)
	spider.rotation.y = PI
	TankRoom.settle(spider, _home, _species)
	spider.position = TankRoom.home(_home, _species)
	_view.size_changed.connect(_aim)
	_name = ScopeTheme.label("", PaperTheme.TITLE_INK, 28)
	_name.add_theme_font_override(&"font", NotebookUI.hand_font())
	left.add_child(_name)
	_about = ScopeTheme.label("", PaperTheme.INK, 20)
	_about.custom_minimum_size.y = 88
	left.add_child(_about)


func _build_choices(row: Control) -> void:
	var right: VBoxContainer = FieldPanel.stack(row, 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tabs: HBoxContainer = FieldPanel.side_by_side(right)
	for one: String in HomeDecor.kinds():
		var tab: Button = ScopeTheme.button(HomeDecor.kind_row(one).name, 22)
		tab.name = "Tab_" + one
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(show_kind.bind(one))
		PaperTheme.pin(tab, PaperSticker.new(STICKERS[one], COLORS[one], 34), 8)
		tabs.add_child(tab)
		_tabs[one] = tab
	_grid.columns = COLUMNS
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override(&"h_separation", 12)
	_grid.add_theme_constant_override(&"v_separation", 12)
	right.add_child(_grid)


# --- Small stages ---

static func _stage(sky: Color) -> SubViewport:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.transparent_bg = sky == Color.TRANSPARENT
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR if view.transparent_bg else Environment.BG_COLOR
	air.background_color = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = LIGHT
	air.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = air
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_color = LIGHT
	sun.light_energy = 1.0
	sun.shadow_enabled = not view.transparent_bg
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.name = "Lens"
	camera.fov = 28.0
	view.add_child(camera)
	return view


static func _furnished(parent: Node, species: String) -> ModelSlot:
	var home := ModelSlot.new()
	home.model_scale = 0.05
	parent.add_child(home)
	TankRoom.furnish(home, species)
	return home


## The box around all that shows under `root`.
static func _bounds(root: Node) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			var one: AABB = mesh.global_transform * mesh.get_aabb()
			box = one if box.size == Vector3.ZERO else box.merge(one)
	return box


## Puts the lens where it sees the whole box.
static func _frame(view: SubViewport, box: AABB, from: Vector3, room: float) -> void:
	var lens := view.get_node(^"Lens") as Camera3D
	var wide: float = maxf(0.1, float(view.size.x) / maxf(1.0, view.size.y))
	var tall: float = maxf(box.size.y, box.size.x / wide) / 2.0
	var far: float = tall * room / tan(deg_to_rad(lens.fov) / 2.0) + box.size.z / 2.0
	lens.look_at_from_position(box.get_center() + from.normalized() * far, box.get_center())


## A picture of one piece, taken once: this home with all else hidden.
func _picture(id: String) -> SubViewport:
	var view: SubViewport = _stage(Color.TRANSPARENT)
	view.ready.connect(func() -> void:
		var home: ModelSlot = _furnished(view, _species)
		if id != "":
			HomeDress.dress(home, { kind: id })
		var own: String = "" if id != "" else str(HomeDress.OWN.get(kind, "glass"))
		for part: String in ["decor", "frame", "glass", "hide", "lamp", "plants", "substrate"]:
			home.set_part_visible(part, part == own or (own == "glass" and part == "frame"))
		var box: AABB = _bounds(home)
		if kind == HomeDecor.PLANTS:
			box = _right_of(home, box.get_center().x + box.size.x * 0.22)
		var take: Callable = func() -> void:
			_frame(view, box, Vector3(0.12, 0.34, 0.95), 0.98)
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
		view.size_changed.connect(take)
		take.call(), CONNECT_ONE_SHOT)
	return view


## The box around what shows right of `x`. Plants stand all along a home, and a few of them fill a picture better.
static func _right_of(root: Node, x: float) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		for corner: Vector3 in mesh.global_transform * mesh.mesh.get_faces():
			if corner.x > x:
				box = AABB(corner, Vector3.ONE * 0.001) if box.size == Vector3.ZERO else box.expand(corner)
	return box


func _aim() -> void:
	if _home != null and _home.has_model():
		# Her background stands close behind the glass, so the home's own size does for all.
		_frame(_view, _bounds(_home.get_child(0)), Vector3(0.12, 0.28, 0.95), 1.05)


# --- What is shown ---

func show_kind(which: String) -> void:
	kind = which
	for tile: Tile in _tiles:
		_grid.remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	marked = _here()
	for id: String in [""] + Array(HomeDecor.offered(kind, _species)):
		var tile := Tile.new(id, called(kind, id, _species), _picture(id))
		tile.focus_entered.connect(mark.bind(id))
		tile.pressed.connect(_press.bind(id))
		_grid.add_child(tile)
		_tiles.append(tile)
	_wire()
	_refresh()


## What the page calls a piece. A burrower and a climber keep their own hide beside a new one.
static func called(of: String, id: String, species: String) -> String:
	if id != "":
		return HomeDecor.piece(id).name
	var row: Dictionary = HomeDecor.kind_row(of)
	return row.get("own_" + TankRoom.SHAPES[TankRoom.habit_of(species)], row.own)


func _here() -> String:
	return HomeDecor.picks(GameState, tank).get(kind, "")


## Shows a piece in the home on the left. Nothing is bought or changed.
func mark(id: String) -> void:
	marked = id
	_refresh()


func _refresh() -> void:
	if not SpiderCare.lives_here(GameState, tank) or SpiderCare.species_of(GameState, tank) != _species:
		close()
		return
	FieldPanel.set_chip(_money, CREDITS % SP811.integer(GameState.credits), PaperTheme.HONEY)
	var here: String = _here()
	for one: String in _tabs:
		PaperTheme.mark(_tabs[one], COLORS[one] if one == kind else COLORS[one].lerp(Color.WHITE, 0.6), one == kind, 44, 8)
	for tile: Tile in _tiles:
		tile.show_state(GameState, tile.id == here, tile.id == marked, COLORS[kind])
	var picks: Dictionary = HomeDecor.picks(GameState, tank)
	picks[kind] = marked
	HomeDress.dress(_home, picks)
	_aim()
	_name.text = called(kind, marked, _species)
	var cost: int = HomeDecor.price(GameState, marked)
	var short: bool = cost > GameState.credits
	var way: String = HomeDecor.way(GameState, marked)
	var lines: PackedStringArray = []
	if marked == here:
		lines.append(HERE_NOW)
	elif short:
		lines.append(HomeDecor.TOO_DEAR % ["This", SP811.integer(cost), SP811.integer(GameState.credits)])
	elif cost > 0:
		lines.append(COSTS % SP811.integer(cost))
	else:
		lines.append(way if way != "" else HAVE_IT)
	if kind == HomeDecor.SOIL and GameState.tank_substrates.has(tank):
		lines.append(BED_STAYS)
	_about.text = " ".join(lines)
	_main.text = IN_HERE if marked == here else NOT_YET if way != "" else BUY % SP811.integer(cost) if cost > 0 else PUT_IN
	_main.disabled = marked == here or way != "" or short
	if _main.disabled and _main.has_focus():
		_focus_marked()


func _focus_marked() -> void:
	for tile: Tile in _tiles:
		if tile.id == marked:
			tile.grab_focus()


## One press on a piece the farm has puts it in. One for sale asks for a second press on the main key, so
## nothing is bought by mistake.
func _press(id: String) -> void:
	mark(id)
	if _main.disabled:
		return
	if HomeDecor.price(GameState, id) > 0:
		_main.grab_focus()
	else:
		_put_marked()


func _put_marked() -> void:
	if _busy or _main.disabled:
		return
	_busy = true
	var id: String = marked
	var of: String = kind
	var problem: String = ""
	if HomeDecor.price(GameState, id) > 0:
		problem = await FarmCommands.request(&"buy_home_piece", [id])
	if problem == "":
		problem = await FarmCommands.request(&"set_home_piece", [tank, of, id])
	_busy = false
	if not is_instance_valid(self) or not is_inside_tree() or is_queued_for_deletion():
		return
	_refresh()
	if problem != "":
		_about.text = problem


## The arrows go around the page in the way it looks.
func _wire() -> void:
	var tab: Button = _tabs[kind]
	for i: int in _tiles.size():
		var tile: Tile = _tiles[i]
		var row: int = i / COLUMNS
		if row == 0:
			tile.focus_neighbor_top = tile.get_path_to(tab)
		tile.focus_neighbor_left = tile.get_path_to(_tiles[maxi(i - 1, 0)])
		tile.focus_neighbor_right = tile.get_path_to(_tiles[mini(i + 1, _tiles.size() - 1)])
		tile.focus_neighbor_bottom = tile.get_path_to(_tiles[i + COLUMNS] if i + COLUMNS < _tiles.size() else _close)
	for one: String in _tabs:
		_tabs[one].focus_neighbor_bottom = _tabs[one].get_path_to(_tiles[0])
	for key: Button in [_main, _close]:
		key.focus_neighbor_top = key.get_path_to(_tiles[-1])


# --- Size, input, closing ---

## The page is laid out in its own units, at least LEAST of them, so a phone and the largest text show all
## of it with no scrolling.
func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var zoom: float = minf(screen.x / LEAST.x, screen.y / LEAST.y)
	if not PhoneZoom.is_small():
		zoom = minf(1.0, zoom)
	_host.scale = Vector2.ONE * zoom
	_host.size = screen / zoom
	var edge: float = 6.0 if PhoneZoom.is_small() else EDGE
	_sheet.panel.custom_minimum_size = (_host.size - Vector2.ONE * 2.0 * edge).min(MOST)
	var key: float = maxf(56.0, ceilf(PhoneZoom.KEY / (PhoneZoom.pixels() * zoom))) if PhoneZoom.is_small() else 56.0
	for button: Button in [_main, _close] + _tabs.values():
		button.custom_minimum_size.y = key
	_sheet.title.add_theme_font_size_override(&"font_size", 34 if PhoneZoom.is_small() else PaperTheme.TITLE_SIZE)


func _process(delta: float) -> void:
	if not GameSettings.reduced_effects():
		_age += delta
	_turn.rotation.y = 0.2 * sin(_age * TAU / 9.0)


func _input(event: InputEvent) -> void:
	if not Controls.for_notes(event) and _stick.repeat(event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if Controls.for_notes(event) or PhoneZoom.takes(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		close()


## A guest gets the farm again after every change, so only another farm closes the page.
func _loaded() -> void:
	if not FarmCommands.guest:
		close()


func close() -> void:
	_host.hide()
	queue_free()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_inside_tree() and _before.is_visible_in_tree():
		_before.grab_focus()
