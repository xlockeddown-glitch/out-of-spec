class_name SlamCard
extends Control
## A first meeting in Ta-Dah. The hub offers a card when the local walker gets close.
## Only a card that actually takes the screen goes into this player's settings.
## All sizes, colours and timings are [PLACEHOLDER].

const SLAM_S: float = 2.4
const FADE_S: float = 1.2
const SLIDE_S: float = 0.16
const IMPACT_S: float = 0.13
const EDGE_S: float = 0.18
const INK := Color("#14101F")
const ORANGE := Color("#FF502D")
const PLATE := Vector2(976, 200)
const PORTRAIT := Vector2(368, 312)
const WORDS_X: float = 356.0
## Walking on is no skip: these leave the card up.
const WALKING: Array[StringName] = [&"rover_forward", &"rover_reverse", &"rover_steer_left", &"rover_steer_right", &"walk_run"]

var _headline: Label
var _line: Label
var _portrait: TextureRect
var _waiting: Dictionary = {}
var _elapsed: float = 0.0
var _plain: bool = false


func _ready() -> void:
	name = "SlamCard"
	theme = ScopeTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = PLATE
	_headline = _label(ScopeTheme.display_font(), 75)
	_line = _label(ScopeTheme.body_font(), 30)
	_dismiss()
	set_process(false)


func _label(font: Font, pixels: int) -> Label:
	var words := Label.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_font_override(&"font", font)
	words.add_theme_font_size_override(&"font_size", pixels)
	words.add_theme_color_override(&"font_color", ScopeTheme.INK)
	add_child(words)
	return words


func offer(card: Dictionary) -> void:
	if card.is_empty() or card.get("later", false) or not _waiting.is_empty():
		return
	var id: String = card["id"]
	if not (NpcFigure.NAMES.has(id) or id == BigLoud.CARD_ID) or GameSettings.seen_slam_cards(GameState.local_player_id).has(id):
		return
	set_process(true)
	if visible or QuestsUI.other_panel_open(get_tree()):
		_waiting = card
	else:
		_present(card)


func _present(card: Dictionary) -> void:
	var id: String = card["id"]
	_plain = GameSettings.reduced_effects() or ComicLook.level() == ComicLook.Level.OFF
	_elapsed = 0.0
	_set_words(card)
	_portrait = _cutout(id)
	GameSettings.mark_slam_card_seen(GameState.local_player_id, id)
	_pose()
	queue_redraw()
	show()
	set_process_input(true)


func _set_words(card: Dictionary) -> void:
	_headline.text = card["name"]
	_headline.add_theme_font_size_override(&"font_size", 100 if _headline.text.length() <= 14 else 75)
	_headline.reset_size()
	_line.text = card["line"]
	_line.reset_size()
	var top: float = (PLATE.y - _headline.size.y - _line.size.y) * 0.5
	_headline.position = Vector2(WORDS_X, top)
	_line.position = Vector2(WORDS_X, top + _headline.size.y)


func _input(event: InputEvent) -> void:
	# Observe the press before gameplay handles it. The same press may open a panel.
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo() \
			and not WALKING.any(func(action: StringName) -> bool: return event.is_action(action)):
		_dismiss()


func _dismiss() -> void:
	hide()
	set_process_input(false)
	if _portrait != null:
		_portrait.free()
		_portrait = null


func _process(delta: float) -> void:
	var blocked: bool = QuestsUI.other_panel_open(get_tree())
	if visible:
		_elapsed += delta
		if blocked or _elapsed >= (FADE_S if _plain else SLAM_S):
			_dismiss()
		else:
			_pose()
	if not visible and not blocked and not _waiting.is_empty():
		var next: Dictionary = _waiting
		_waiting = {}
		_present(next)
	set_process(visible or not _waiting.is_empty())


func _pose() -> void:
	# The top edge clears the clock even at the far end of the tilt.
	var fit: float = minf(1.0, get_viewport_rect().size.x / 1100.0)
	scale = Vector2.ONE * fit
	if _plain:
		rotation = 0.0
		position = Vector2(48, 184) * fit
		modulate.a = clampf(minf(_elapsed, FADE_S - _elapsed) / EDGE_S, 0.0, 1.0)
		return
	modulate.a = 1.0
	rotation_degrees = -12.0
	var travel: float = clampf(_elapsed / SLIDE_S, 0.0, 1.0)
	var impact: float = clampf((_elapsed - SLIDE_S) / IMPACT_S, 0.0, 1.0)
	# Two short rebounds of the print itself. The world camera stays put.
	var kick: float = sin(impact * TAU * 2.0) * (1.0 - impact)
	position = (Vector2(44, 296) - Vector2.RIGHT * 1100.0 * (1.0 - travel * travel) + Vector2(15, -6) * kick) * fit


func _draw() -> void:
	if not _plain:
		# A second sheet under the ink, with three cuts at the trailing edge.
		draw_set_transform(Vector2(8, -8), deg_to_rad(2.0))
		draw_rect(Rect2(Vector2.ZERO, PLATE + Vector2(20, 0)), ORANGE)
		for x: int in [1004, 1020, 1036]:
			draw_rect(Rect2(x, 124, 8, 76), ORANGE)
		draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(Vector2.ZERO, PLATE), INK)
	if not _plain:
		# The brass star from Bunting's hat, expanded behind the cut-out.
		var rays := PackedVector2Array()
		for i: int in 24:
			rays.append(Vector2(156, 56) + Vector2.from_angle(TAU * i / 24) * (133 if i % 2 == 0 else 93))
		draw_colored_polygon(rays, HullabalooTown.MUSTARD)
		draw_circle(Vector2(156, 56), 84, ORANGE)


## One transparent still from the same figure that stands in the street. Leave the
## floating name and mood out of the studio, and release the view with the card.
func _cutout(id: String) -> TextureRect:
	var photo := TextureRect.new()
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.size = PORTRAIT
	photo.position = Vector2(-24, PLATE.y - PORTRAIT.y)
	add_child(photo)
	var view := SubViewport.new()
	view.size = Vector2i(PORTRAIT * 2)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	photo.add_child(view)
	photo.texture = view.get_texture()

	var billboard: bool = id == BigLoud.CARD_ID
	if billboard:
		view.add_child(BigLoud.portrait())
	else:
		var person := NpcFigure.make(id)
		person.set_process(false)
		for piece: Node in person.get_children():
			if piece is Label3D or piece is Sprite3D:
				piece.free()
		person.rotation_degrees.y = -16.0
		view.add_child(person)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var height := BigLoud.height_m(GameState.loud_stage) if billboard else 0.0
	camera.size = height * 1.1 if billboard else 1.68
	camera.position = Vector3(0, height * 0.51, -12) if billboard else Vector3(0, 1.21, -4)
	camera.rotation_degrees.y = 180.0
	var studio := Environment.new()
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color.WHITE
	studio.ambient_light_energy = 0.75
	camera.environment = studio
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32, 145, 0)
	light.light_energy = 1.2
	view.add_child(light)
	return photo
