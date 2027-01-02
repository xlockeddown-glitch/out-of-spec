class_name PhotoMode
extends CanvasLayer
## TAKE A PICTURE, from the actions menu (ActionsMenuUI): the game's view with nothing over
## it, moved and zoomed a little, and one press that keeps it as a postcard (Postcard).
## Local to this screen: nothing is saved with the farm or sent, and the world runs on.
##
## The game's own camera and its target are left alone. A second camera (Eye) stands where it
## stands and adds the player's move and zoom, so the fade round the player, the sounds, the
## quest arrow and the storm keep what they follow. The HUD is moved off the screen and the
## floating labels are drawn on no layer; nothing's `visible` is changed, so whatever a scene
## shows or hides meanwhile is right when this closes.
## Every number and player-facing word here is a [PLACEHOLDER].

const TITLE: String = "TAKE A PICTURE"
const RUNS_ON: String = "The world keeps going while you frame it, for you and your friends."
const HINT: String = "%s: move the view. %s: zoom. %s: take it. %s: your postcards. %s: put the camera away."
const PAD_MOVE: String = "Left stick or D-pad"
const MOUSE_HINT: String = "Mouse: drag to move, wheel to zoom."
const TAKE: String = "TAKE IT"
const AGAIN: String = "TAKE ANOTHER"
const ALBUM: String = "MY POSTCARDS"
const FOLDER: String = "OPEN FOLDER"
const BACK: String = "BACK"
const DONE: String = "DONE"
const SAVED: String = "Kept as %s in your postcards folder."
const EMPTY: String = "No postcards yet. The mail is slow out here."
const NO_VIEW: String = "There is nothing to take a picture of here."
const PUT_AWAY: String = "You put the camera away because something needs your attention."

## How far the view moves from where the game holds it, m, by the kind of place.
const FARM_M: float = 8.0
const HUB_M: float = 6.0
const DOME_M: float = 1.2
## The rover zones and everything below a hub: no peeking past the next corner.
const ZONE_M: float = 3.0
## The closest zoom, as a share of the game's own view. It never goes wider than that view.
const CLOSEST: float = 0.35
const ZOOM_PER_S: float = 0.9
const WHEEL_STEP: float = 0.92
## A held stick crosses this share of the view's height in a second.
const MOVE_VIEWS_PER_S: float = 0.45
## A suit or dose reading from here on (of 100) puts the camera away.
const DANGER_READING: float = 80.0
const ALBUM_COLUMNS: int = 3
const ALBUM_SHOWN: int = 6
const THUMB_PX := Vector2i(412, 282)
## A view asked for in one frame is drawn at its end; this is a frame to spare.
const DRAW_FRAMES: int = 2
## How large a kept card is shown, of its own pixels, and what stays free of the screen round it.
const CARD_SHARE: float = 0.66
const CARD_EDGE_PX: float = 12.0
const FAR_OFF := Vector2(0.0, -100000.0)
## The dome's camera is about this far from the benches, m.
const DOME_DEPTH_M: float = 6.0
## Marks on the ground that only help the player aim, by their parent's name.
const AIDS: Array[StringName] = [&"TractorRouteMarkers"]

enum Page { FRAME, CARD, ALBUM }

## Where the postcards go. Tests set another.
var folder: String = Postcard.FOLDER
var eye: Eye
var page: Page = Page.FRAME
var pan := Vector2.ZERO
var zoom: float = 1.0

var _game: Camera3D
var _view: Viewport
var _top: Node
var _path: String = ""
var _limit_m: float = ZONE_M
var _widest: float = 1.0
## CanvasLayer -> the offset it had, and VisualInstance3D -> the layers it had.
var _offsets: Dictionary[CanvasLayer, Vector2] = {}
var _layers: Dictionary[VisualInstance3D, int] = {}
var _new_nodes: Array[Node] = []
var _blocked_before: bool = false
var _focus_before: Control
var _closing: bool = false
## From the press until the card is kept: what is being drawn, since which frame, the picture
## once it is, and the card's line.
var _busy: bool = false
var _drawing: SubViewport
var _asked_frame: int = 0
var _picture: Image
var _card_line: String = ""
var _day: int = 0
var _late: bool = false
var _known_dangers: Array[StringName] = []
var _hint_pad: bool = false

var _root := Control.new()
var _bar := PanelContainer.new()
var _hint: Label
var _panel := PanelContainer.new()
var _panel_title: Label
var _panel_note: Label
var _shown_card := TextureRect.new()
var _grid := GridContainer.new()
var _folder_button: Button
var _album_button: Button
var _again_button: Button
var _done_button: Button


## The picture's camera: a copy of the game's own, moved in its own plane and zoomed in. It is
## an IsoCamera, with the same target, for all that asks the screen's camera what it follows.
class Eye extends IsoCamera:
	func _ready() -> void:
		pass  # the look is already on the game's camera

	func _process(_delta: float) -> void:
		pass  # the game's camera still does the following and the fade

	func stand_at(camera: Camera3D, move_m: Vector2, nearer: float) -> void:
		projection = camera.projection
		keep_aspect = camera.keep_aspect
		near = camera.near
		far = camera.far
		cull_mask = camera.cull_mask
		environment = camera.environment
		attributes = camera.attributes
		compositor = camera.compositor
		size = camera.size * nearer
		fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(camera.fov) * 0.5) * nearer))
		h_offset = camera.h_offset + move_m.x
		v_offset = camera.v_offset + move_m.y
		global_transform = camera.global_transform
		if camera is IsoCamera:
			target = (camera as IsoCamera).target if is_instance_valid((camera as IsoCamera).target) else null
			distance_m = (camera as IsoCamera).distance_m


## Opens it over the scene `from` is in. Null where there is no view to take a picture of;
## then a scene with no camera at all says so on the phone.
static func open_from(from: Node) -> PhotoMode:
	var top: Node = from
	while top.get_parent() != null and top.get_parent() != from.get_tree().root:
		top = top.get_parent()
	var view: Viewport = from.get_tree().root
	# The farm and the rover zones draw their world in a view of its own, beside the phone.
	var inner := top.get_node_or_null(^"WorldView/WorldViewport") as Viewport
	if inner != null:
		view = inner
	var camera: Camera3D = view.get_camera_3d()
	if camera == null:
		GameState.phone_message.emit(NO_VIEW)
		return null
	if camera is Eye:
		return null
	var mode := PhotoMode.new()
	mode.name = "PhotoMode"
	mode._top = top
	mode._view = view
	mode._game = camera
	mode._path = top.scene_file_path
	top.add_child(mode)  # last, so it hears a key before the scene does
	return mode


## How far the view may move, m, in the scene at `path`.
static func limit_m(path: String) -> float:
	var at: Array = ZonePresence.for_scene(path)
	if at.is_empty() or int(at[1]) > 0:
		return ZONE_M
	if at[0] == ZonePresence.FARM:
		return FARM_M
	if at[0] == ZonePresence.DOME:
		return DOME_M
	return HUB_M if Shuttle.is_away_place(at[0]) else ZONE_M


func _ready() -> void:
	layer = 60
	# After the camera has followed and the scene has pointed its labels.
	process_priority = 900
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_day = GameClock.get_day_index()
	_late = _is_late()
	_known_dangers = dangers()
	_limit_m = limit_m(_path)
	if _limit_m == ZONE_M and _game.get_viewport().get_parent() is PhoneWorldView:
		# With the phone gone the view would show more of a dark place than play does.
		var world_view := _game.get_viewport().get_parent() as PhoneWorldView
		_widest = clampf(world_view.clear_rect().size.x / maxf(1.0, world_view.shown_size().x), CLOSEST, 1.0)
	zoom = _widest
	_build()
	_clear_the_view()
	eye = Eye.new()
	eye.name = "PhotoEye"
	_game.get_parent().add_child(eye)
	eye.stand_at(_game, pan, zoom)
	eye.make_current()
	if _focus_before != null:
		_focus_before.release_focus()
	_show_page(Page.FRAME)


func _exit_tree() -> void:
	_put_back()


func close() -> void:
	if _closing:
		return
	var held: bool = QuestsUI.other_panel_open(get_tree(), _root)
	_put_back()
	hide()
	if not held and is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	queue_free()


## Everything as it was. Once, whichever way this ends.
func _put_back() -> void:
	if _closing:
		return
	_closing = true
	RoverController.input_blocked = _blocked_before
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	for hud: Variant in _offsets:
		if is_instance_valid(hud):
			hud.offset = _offsets[hud]
	for thing: Variant in _layers:
		if is_instance_valid(thing):
			thing.layers = _layers[thing]
	_offsets.clear()
	_layers.clear()
	if is_instance_valid(_game) and _game.is_inside_tree() and is_instance_valid(eye) and eye.current:
		_game.make_current()
	if is_instance_valid(eye):
		eye.queue_free()


# --- What is in the way --------------------------------------------------------------

func _clear_the_view() -> void:
	for node: Node in _top.find_children("*", "CanvasLayer", true, false):
		_set_aside(node)
	for kind: String in ["Label3D", "SpriteBase3D", "MeshInstance3D"]:
		for node: Node in _top.find_children("*", kind, true, false):
			_set_aside(node)
	get_tree().node_added.connect(_on_node_added)


## A friend's name tag, a new prompt: looked at a frame later, once it is set up.
func _on_node_added(node: Node) -> void:
	if node is CanvasLayer or node is Label3D or node is SpriteBase3D:
		_new_nodes.append(node)


func _set_aside(node: Node) -> void:
	var hud := node as CanvasLayer
	var thing := node as VisualInstance3D
	if hud != null:
		if hud != self and _top.is_ancestor_of(hud) and not _offsets.has(hud):
			_offsets[hud] = hud.offset
			hud.offset += FAR_OFF
	elif thing != null and not _layers.has(thing) and _is_over_the_view(thing):
		_layers[thing] = thing.layers
		thing.layers = 0


## Names, prompts and marks for the player. A sign painted on a wall is part of the place.
func _is_over_the_view(thing: VisualInstance3D) -> bool:
	if thing.get_viewport() != _view:
		return false  # the phone's own little pictures
	if thing is Label3D:
		return (thing as Label3D).billboard != BaseMaterial3D.BILLBOARD_DISABLED
	if thing is SpriteBase3D:
		return (thing as SpriteBase3D).billboard != BaseMaterial3D.BILLBOARD_DISABLED
	return thing is DigOutline or thing is TillOutline or thing is SurveyLine or thing.get_parent().name in AIDS


# --- Each frame ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _closing:
		return
	if must_close():
		if (not dangers().is_empty() or _is_late()) and not QuestsUI.other_panel_open(get_tree(), _root):
			GameState.phone_message.emit(PUT_AWAY)
		close()
		return
	for node: Variant in _new_nodes:
		if is_instance_valid(node) and (node as Node).is_inside_tree():
			_set_aside(node)
	_new_nodes.clear()
	if page == Page.FRAME and not _busy and not PlaytestNotes.is_typing():
		_move(_held_way() * _view_height_m() * MOVE_VIEWS_PER_S * delta)
		_zoom_by(pow(1.0 - ZOOM_PER_S * 0.5, Input.get_axis(&"setpoint_down", &"setpoint_up") * delta))
	eye.stand_at(_game, pan, zoom)
	if _busy:
		_develop()
	if Controls.shown_pad() != _hint_pad:
		_name_keys()


## Something else wants the screen: another panel, a way out, the night, or a new danger.
func must_close() -> bool:
	if not is_instance_valid(_game) or not _game.is_inside_tree() or not is_instance_valid(eye) or not eye.current:
		return true
	if get_tree().paused or SceneSwitcher.is_busy() or SceneSwitcher.swap_pending() or QuestsUI.other_panel_open(get_tree(), _root):
		return true
	if GameClock.get_day_index() != _day or (_is_late() and not _late):
		return true
	return dangers().any(func(danger: StringName) -> bool: return not danger in _known_dangers)


## 02:00 to the morning, when the recall runs.
static func _is_late() -> bool:
	return TunnelRecall.closed(GameClock.elapsed_days)


## What is hurting this player, or about to, where they stand.
func dangers() -> Array[StringName]:
	var found: Array[StringName] = []
	var at: Array = ZonePresence.for_scene(_path)
	if at.is_empty():
		return found
	if at[0] == BeltDepth.ZONE and BeltHazards.in_pass(int(at[1]), GameClock.elapsed_days):
		found.append(&"debris")
	if ZoneExposure.is_place(at[0]) and GameState.cold_of(GameState.local_player_id) >= DANGER_READING:
		found.append(&"suit")
	if at[0] == MoonDepth.ZONE and GameState.dose_of(GameState.local_player_id) >= DANGER_READING:
		found.append(&"dose")
	return found


func _held_way() -> Vector2:
	var way := Input.get_vector(&"ui_left", &"ui_right", &"ui_down", &"ui_up")
	if not Controls.using_pad():  # on a pad the triggers drive too
		way += Vector2(Input.get_axis(&"rover_steer_left", &"rover_steer_right"), Input.get_axis(&"rover_reverse", &"rover_forward"))
	return way.limit_length(1.0)


## The view's height where the player stands, m.
func _view_height_m() -> float:
	if _game.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return _game.size * zoom
	return 2.0 * DOME_DEPTH_M * tan(deg_to_rad(_game.fov) * 0.5) * zoom


func _move(by_m: Vector2) -> void:
	pan = (pan + by_m).limit_length(_limit_m)


func _zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, CLOSEST, _widest)


# --- Keys ---------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _closing or PlaytestNotes.is_typing():
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()  # no key or pad press reaches the scene behind it
	if _busy or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel"):
		if page == Page.FRAME:
			close()
		else:
			_show_page(Page.FRAME)
	elif page == Page.FRAME and event.is_action_pressed(&"ui_accept"):
		take()
	elif page == Page.FRAME and event.is_action_pressed(&"rover_fill"):
		_show_page(Page.ALBUM)


func _on_mouse(event: InputEvent) -> void:
	if _busy or page != Page.FRAME:
		return
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var moved: Vector2 = (event as InputEventMouseMotion).relative
		_move(Vector2(-moved.x, moved.y) * _view_height_m() / maxf(1.0, _root.size.y))
	elif event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(WHEEL_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(1.0 / WHEEL_STEP)


# --- The picture ---------------------------------------------------------------------------

func take() -> void:
	if _busy or _closing:
		return
	_busy = true
	_card_line = Postcard.line_for(Postcard.all(folder).size())
	var lens := Eye.new()
	var view: SubViewport = _view_like(_view)
	view.size = Postcard.picture_px(_view.get_visible_rect().size)
	view.world_3d = _view.find_world_3d()
	view.add_child(lens)
	_ask_for(view)
	lens.stand_at(_game, pan, zoom)
	lens.make_current()


## Draws `view` once, at the end of this frame.
func _ask_for(view: SubViewport) -> void:
	add_child(view)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_drawing = view
	_asked_frame = Engine.get_process_frames()


## One step a frame, from _process: first the world as the eye sees it, at the picture's own
## size with no screen over it, then the card round it. Nothing here waits (await), so the
## scene may go at any moment, picture and all.
func _develop() -> void:
	if Engine.get_process_frames() < _asked_frame + DRAW_FRAMES:
		return
	var image: Image = null
	if DisplayServer.get_name() != "headless":  # it draws nothing
		image = _drawing.get_texture().get_image()
	_drawing.queue_free()
	_drawing = null
	if _picture == null and image != null:
		_picture = image
		var view := SubViewport.new()
		view.disable_3d = true
		view.size = Postcard.card_px(image.get_size())
		view.add_child(Postcard.card(ImageTexture.create_from_image(image),
			Postcard.place_text(_path), Postcard.when_text(), _card_line))
		_ask_for(view)
		return
	_picture = null
	_busy = false
	_keep(image)


## Saves the card and shows it, or says why there is none.
func _keep(card: Image) -> void:
	var kept: Dictionary = Postcard.save(card, folder)
	_shown_card.texture = ImageTexture.create_from_image(card) if card != null and not card.is_empty() else null
	_panel_note.text = SAVED % str(kept["path"]).get_file() if kept["problem"] == "" else kept["problem"]
	_show_page(Page.CARD)


## A view that draws the 3D as `other` does.
static func _view_like(other: Viewport) -> SubViewport:
	var view := SubViewport.new()
	view.msaa_3d = other.msaa_3d
	view.screen_space_aa = other.screen_space_aa
	view.use_debanding = other.use_debanding
	view.mesh_lod_threshold = other.mesh_lod_threshold
	view.positional_shadow_atlas_size = other.positional_shadow_atlas_size
	view.positional_shadow_atlas_16_bits = other.positional_shadow_atlas_16_bits
	view.positional_shadow_atlas_quad_0 = other.positional_shadow_atlas_quad_0
	view.positional_shadow_atlas_quad_1 = other.positional_shadow_atlas_quad_1
	view.positional_shadow_atlas_quad_2 = other.positional_shadow_atlas_quad_2
	view.positional_shadow_atlas_quad_3 = other.positional_shadow_atlas_quad_3
	return view


# --- The pages -------------------------------------------------------------------------------

func _build() -> void:
	_root.add_to_group(QuestsUI.MODAL_GROUP)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_mouse)
	add_child(_root)
	_build_bar()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_panel.theme = PaperTheme.theme()
	_panel.add_theme_stylebox_override(&"panel", PaperTheme.sheet())
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_panel.add_child(column)
	_panel_title = PaperTheme.head(PlanBoardUI._label("", PaperTheme.TITLE_INK, 30), &"lens", PaperTheme.BLUE)
	column.add_child(_panel_title)
	_shown_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shown_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	get_viewport().size_changed.connect(_fit_card)
	column.add_child(_shown_card)
	_grid.columns = ALBUM_COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 14)
	_grid.add_theme_constant_override(&"v_separation", 14)
	column.add_child(_grid)
	_panel_note = PlanBoardUI._label("", PaperTheme.INK, 20)
	column.add_child(_panel_note)
	for words: Label in [_panel_title, _panel_note]:
		words.autowrap_mode = TextServer.AUTOWRAP_OFF  # one line each, so _fit_card() knows their height
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 12)
	column.add_child(buttons)
	_folder_button = _add_button(buttons, FOLDER, func() -> void: Postcard.open_folder(folder))
	_album_button = _add_button(buttons, ALBUM, _show_page.bind(Page.ALBUM))
	_done_button = _add_button(buttons, DONE, close)
	_again_button = _add_button(buttons, AGAIN, _show_page.bind(Page.FRAME))


## The keys and the mouse's own buttons, along the bottom. They never take the focus, so
## the arrows and the D-pad move the view.
func _build_bar() -> void:
	_bar.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color(ScopeTheme.SHADOW, 0.82), ScopeTheme.GLASS_LINE, 2, 10, 14))
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_left = 24.0
	_bar.offset_right = -24.0
	_bar.offset_bottom = -20.0
	_bar.offset_top = -20.0
	_bar.set_meta(PhoneZoom.AT_BOTTOM, true)
	_root.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	_bar.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_hint = PlanBoardUI._label("", ScopeTheme.INK, 20)
	words.add_child(_hint)
	words.add_child(PlanBoardUI._label(RUNS_ON, ScopeTheme.INK_MUTED, 18))
	for button: Button in [_add_button(row, ALBUM, _show_page.bind(Page.ALBUM)), _add_button(row, BACK, close), _add_button(row, TAKE, take)]:
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _add_button(to: Control, text: String, pressed: Callable) -> Button:
	var button: Button = PlanBoardUI._button(text)
	button.pressed.connect(pressed)
	to.add_child(button)
	return button


func _name_keys() -> void:
	_hint_pad = Controls.shown_pad()
	var move: String = PAD_MOVE
	if not _hint_pad:
		var keys: PackedStringArray = []
		for action: StringName in [&"rover_forward", &"rover_steer_left", &"rover_reverse", &"rover_steer_right"]:
			keys.append(Controls.key_label(action))
		move = " ".join(keys)
	_hint.text = HINT % [move, "%s and %s" % [Controls.prompt(&"setpoint_down"), Controls.prompt(&"setpoint_up")],
		Controls.prompt(&"ui_accept"), Controls.prompt(&"rover_fill"), Controls.prompt(&"ui_cancel")]
	if not _hint_pad:
		_hint.text += " " + MOUSE_HINT


func _show_page(which: Page) -> void:
	if _closing or _busy:
		return
	page = which
	_bar.visible = page == Page.FRAME
	_panel.visible = page != Page.FRAME
	_shown_card.visible = page == Page.CARD and _shown_card.texture != null
	_grid.visible = page == Page.ALBUM
	_album_button.visible = page == Page.CARD
	if page == Page.FRAME:
		_name_keys()
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null and _root.is_ancestor_of(focused):
			focused.release_focus()
		return
	_panel_title.text = TITLE if page == Page.CARD else ALBUM
	_fit_card()
	var first: Control = _again_button
	if page == Page.ALBUM:
		_fill_album()
		if _grid.get_child_count() > 0:
			first = _grid.get_child(0) as Control
	first.grab_focus()


## The card as large as it is shown on 16:9 at normal text size, or as the words and the buttons
## leave room for: a larger text size and a wide screen leave less.
func _fit_card() -> void:
	if not _shown_card.visible or _shown_card.texture == null:
		return
	_shown_card.custom_minimum_size = Vector2.ZERO
	var card: Vector2 = _shown_card.texture.get_size()
	var room: Vector2 = _root.get_viewport_rect().size - Vector2.ONE * 2.0 * CARD_EDGE_PX
	room.x -= _panel.get_theme_stylebox(&"panel").get_minimum_size().x
	room.y -= _panel.get_combined_minimum_size().y
	room = room.min(Vector2(Postcard.CARD_PX) * CARD_SHARE)
	_shown_card.custom_minimum_size = card * minf(room.x / card.x, room.y / card.y)
	_panel.reset_size()


## The last few, newest first. A file that is no picture any more is passed over.
func _fill_album() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for path: String in Postcard.all(folder):
		if _grid.get_child_count() >= ALBUM_SHOWN:
			break
		var image: Image = Postcard.read(path)
		if image == null:
			continue
		var full: Texture2D = ImageTexture.create_from_image(image)
		var thumb: Vector2i = thumb_px(image.get_size())
		image.resize(thumb.x, thumb.y, Image.INTERPOLATE_BILINEAR)
		var button: Button = PlanBoardUI._button("")
		button.icon = ImageTexture.create_from_image(image)
		button.tooltip_text = path.get_file()
		button.pressed.connect(_show_kept.bind(full, path))
		_grid.add_child(button)
	_panel_note.text = EMPTY if _grid.get_child_count() == 0 else ""


## A card of `card` px in the album, whole and in its own shape. A postcard from a taller screen is
## narrower there, one from a wider screen lower.
static func thumb_px(card: Vector2i) -> Vector2i:
	var share: float = minf(THUMB_PX.x / float(card.x), THUMB_PX.y / float(card.y))
	return Vector2i(maxi(1, roundi(card.x * share)), maxi(1, roundi(card.y * share)))


func _show_kept(card: Texture2D, path: String) -> void:
	_shown_card.texture = card
	_panel_note.text = path.get_file()
	_show_page(Page.CARD)
