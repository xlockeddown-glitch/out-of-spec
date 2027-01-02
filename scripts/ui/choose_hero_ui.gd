class_name ChooseHeroUI
extends Control
## The page where a player chooses who they are: Mika, Timo or Tuss, side by side and alive. It opens
## by itself on a new farm and on a friend's first visit (PickerUI.offer_next). One press chooses and
## goes on to the farm. Everything here can be changed later on the clothes page (PickerUI).
## Every size and time is a [PLACEHOLDER].

const TITLE: String = "Choose who you are"
const LATER: String = "You can change this at any time, for free. Open CHARACTER AND TRACTOR in the menu. Your name and your clothes are there too."
const CARD := Vector2(430, 590)
const FIGURE := Vector2(406, 486)
const NAME_SIZE: int = 52
## How long the chosen one is happy before the farm shows. Another press goes there at once.
const HAPPY_S: float = 0.8
## How far a figure turns to each side, and how fast.
const TURN_RAD: float = 0.62
const TURN_S: float = 7.0

var _cards: Array[Card] = []
var _marked: int = 0
var _blocked: bool
var _before: Control
var _note: Label
var _center: CenterContainer
var _paper: PanelContainer
var _asked: bool = false
var _leave_s: float = -1.0


## One character: a press chooses it.
class Card:
	extends Button

	const SKY: Dictionary[String, Color] = { "mika": Color("#DCD5F4"), "timo": Color("#FBDDB4"), "tuss": Color("#D5E5BC") }

	const SHADOW := Color(0.36, 0.2, 0.22, 0.4)

	var id: String
	var walker: WalkerModel
	var marked: bool = false
	var _age: float = 0.0
	var _name := PanelContainer.new()
	var _words: Label
	var _star: NotebookSticker

	func _init(hero: String, suit: Color) -> void:
		id = hero
		name = "Card_" + hero
		custom_minimum_size = CARD
		# The card shows by itself which one is marked.
		add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
		var holder := SubViewportContainer.new()
		holder.stretch = true
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		holder.position = Vector2((CARD.x - FIGURE.x) * 0.5, 14)
		holder.size = FIGURE
		add_child(holder)
		var view := SubViewport.new()
		view.own_world_3d = true
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		holder.add_child(view)
		var air := Environment.new()
		air.background_mode = Environment.BG_CLEAR_COLOR
		air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		air.ambient_light_color = Color("#FFF3E2")
		air.ambient_light_energy = 0.62
		var world := WorldEnvironment.new()
		world.environment = air
		view.add_child(world)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38, 34, 0)
		sun.light_energy = 1.05
		view.add_child(sun)
		var camera := Camera3D.new()
		camera.fov = 27.0
		view.add_child(camera)
		# Room above for the longest ears in a jump.
		camera.look_at_from_position(Vector3(0, 1.3, 4.9), Vector3(0, 0.98, 0))
		walker = WalkerModel.new("", hero)
		walker.set_suit(suit)
		walker.rotation.y = PI
		view.add_child(walker)
		# The shadow of the open farm is too black for paper.
		for blob: Node in walker.find_children("Blob", "MeshInstance3D", true, false):
			((blob as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = SHADOW
		_words = NotebookUI._words(HeroBody.called(hero), NotebookUI.INK, NAME_SIZE)
		_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.mouse_filter = MOUSE_FILTER_IGNORE
		_name.add_child(_words)
		add_child(_name)
		_name.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 18)
		_name.grow_vertical = GROW_DIRECTION_BEGIN
		_star = NotebookSticker.new(&"star", true, "star", 84)
		_star._colour = NotebookSticker.COLOURS[3]
		_star.mouse_filter = MOUSE_FILTER_IGNORE
		_star.position = Vector2(CARD.x - 96, 12)
		add_child(_star)
		mark(false)

	func _draw() -> void:
		draw_circle(Vector2(CARD.x * 0.5, 262), 188, SKY.get(id, NotebookPaper.RULE), true, -1.0, true)
		draw_set_transform(Vector2(CARD.x * 0.5, 458), 0.0, Vector2(1.0, 0.2))
		draw_circle(Vector2.ZERO, 168, NotebookPaper.PAPER_EDGE, true, -1.0, true)

	func mark(on: bool) -> void:
		marked = on
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			add_theme_stylebox_override(state, ScopeTheme.box(Color("#FFFDF4"), NotebookPaper.CLOTH if on else NotebookPaper.PAPER_EDGE, 9 if on else 3, 30, 0))
		_name.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookPaper.CLOTH if on else Color.TRANSPARENT, Color.TRANSPARENT, 0, 22, 4))
		_words.add_theme_color_override(&"font_color", NotebookPaper.PAPER if on else NotebookUI.INK)
		_star.visible = on
		if on:
			walker.cheer()

	func _process(delta: float) -> void:
		var to: float = 0.3
		if not GameSettings.reduced_effects():
			_age += delta
			# The marked one looks at whoever is choosing.
			to = TURN_RAD * sin(_age * TAU / TURN_S + custom_minimum_size.x * position.x) * (0.3 if marked else 1.0)
		walker.rotation.y = lerp_angle(walker.rotation.y, PI + to, 1.0 - exp(-6.0 * delta))


static func open_beside(picker: Control) -> ChooseHeroUI:
	var page := ChooseHeroUI.new()
	picker.get_parent().add_child(page)
	GameClock.hold_for(page)
	return page


func _ready() -> void:
	name = "ChooseHero"
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.OWN_FIT, true)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_force_pass_scroll_events = false
	_blocked = RoverController.input_blocked
	_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	GameState.farm_loaded.connect(_dismiss)
	var shade := ColorRect.new()
	shade.color = NotebookPaper.CLOTH_DARK
	shade.modulate.a = 0.55
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_center = CenterContainer.new()
	add_child(_center)
	_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_paper = PanelContainer.new()
	_paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 10, 24, 34))
	_center.add_child(_paper)
	var stack: VBoxContainer = FieldPanel.stack(_paper, 20)
	var title: Label = NotebookUI._words(TITLE, NotebookPaper.CLOTH, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 28)
	stack.add_child(row)
	var me: String = GameState.local_player_id
	for hero: String in HeroBody.ids():
		var card := Card.new(hero, WalkerModel.suit_for(me, CoopSession.players))
		var at: int = _cards.size()
		_cards.append(card)
		row.add_child(card)
		card.focus_entered.connect(_mark.bind(at))
		card.pressed.connect(choose.bind(at))
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseMotion and not (event as InputEventMouseMotion).relative.is_zero_approx() and not card.has_focus():
				card.grab_focus())
	_note = NotebookUI._words(LATER, NotebookUI.INK, 28)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_note)
	for i: int in _cards.size():
		# The ends meet, and up and down stay on the row.
		_cards[i].focus_neighbor_left = _cards[i].get_path_to(_cards[posmod(i - 1, _cards.size())])
		_cards[i].focus_neighbor_right = _cards[i].get_path_to(_cards[(i + 1) % _cards.size()])
		_cards[i].focus_neighbor_top = ^"."
		_cards[i].focus_neighbor_bottom = ^"."
	_marked = maxi(HeroBody.ids().find(GameState.hero_of(me)), 0)
	_cards[_marked].grab_focus()


## The id of the one that is marked now.
func marked() -> String:
	return _cards[_marked].id


func _mark(at: int) -> void:
	# The press has been made: the choice stands.
	if _asked:
		return
	_marked = at
	for i: int in _cards.size():
		_cards[i].mark(i == at)


## Chooses a character and goes on to the farm. A second press does not wait for the happy move.
func choose(at: int) -> void:
	if _asked:
		if _leave_s > 0.0:
			_leave_s = 0.0
		return
	_mark(at)
	_asked = true
	var answer: Variant = await FarmCommands.request(&"set_hero", [_cards[at].id])
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if answer is String and answer != "":
		_asked = false
		_note.text = answer
		return
	_leave_s = HAPPY_S


## All of it shows at once on every screen, with no scrolling. On a small one it fills the height.
func _fit() -> void:
	var room: Vector2 = size - Vector2.ONE * 2.0 * PhoneZoom.EDGE
	var most: float = minf(room.x / maxf(1.0, _paper.size.x), room.y / maxf(1.0, _paper.size.y))
	_center.pivot_offset = _center.size * 0.5
	_center.scale = Vector2.ONE * (most if PhoneZoom.is_small() else minf(1.0, most))
	# Or the letters are blurred.
	get_tree().root.oversampling_override = PhoneZoom.pixels() * _center.scale.x


func _process(delta: float) -> void:
	_fit()
	if _leave_s < 0.0:
		return
	_leave_s -= delta
	if _leave_s <= 0.0:
		_dismiss()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or Controls.for_notes(event) or PhoneZoom.takes(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		choose(_marked)


func _dismiss() -> void:
	hide()
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
	queue_free()


func _exit_tree() -> void:
	get_tree().root.oversampling_override = 0.0
	if visible:
		RoverController.input_blocked = _blocked
