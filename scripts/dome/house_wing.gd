class_name HouseWing
extends Node3D
## Slice 331: the HOUSE wing on the cal lab, east of the dome's right wall.
## The house is looked into at a slant, one floor at a time. The bought rooms (House.BOUGHT_ROOMS)
## stand apart and show only then. DecorLook draws the rooms and every piece.
## [PLACEHOLDER] greybox geometry: one floor per built room (ground, loft, second storey), a
## hatch door in the dome, stairs to the loft and a ladder to the storey.
## A piece's name shows while it is pointed at, or picked in the HOUSE panel's list.
## Placement mode: a ghost of the piece follows the mouse over the chosen floor; click
## confirms (FarmCommands, so a guest asks the host), `build_rotate` turns, `ui_cancel` cancels,
## right-click takes the piece under the mouse back into stock. Move picks up
## a placed piece, ghosts it, and confirms at the new cell.
## The D-pad, the left stick and the arrow keys step the ghost a cell at a time instead, until the
## mouse moves again. What it says (words()) stands in the dome's bottom line.

signal opened

## Where the wing's ground floor starts, in dome space [PLACEHOLDER].
const ORIGIN := Vector3(7.6, 0.0, -2.2)
## One house grid cell, in metres [PLACEHOLDER].
const CELL_M: float = 0.7
## Where the door's sign hangs, from the door: on the dome's side of it, inside the picture [PLACEHOLDER].
const TITLE_AT := Vector3(-0.8, 2.7, 0.0)
## Height of one storey, in metres [PLACEHOLDER].
const STOREY_M: float = 2.6
## How far apart the bought rooms stand, east of the wing: no light or picture reaches another [PLACEHOLDER].
const APART_M: float = 40.0
## How steeply the camera looks down into a room: its back wall shows too [PLACEHOLDER].
const SLANT_DEG: float = 50.0
## How high the middle of a wall piece hangs, in metres [PLACEHOLDER].
const WALL_Y: float = 1.4
## What the dome's bottom line takes of the picture's height, in the interface's units [PLACEHOLDER].
const WORDS_PX: float = 96.0
## The size of a pointed-at piece's name, in the interface's units, and how far in it stays [PLACEHOLDER].
const TAG_PX: int = 26
const TAG_MARGIN_PX: float = 16.0
## The ways a button steps the ghost, as the picture lies: +y is toward you.
const WAYS: Dictionary[Vector2i, StringName] = {
	Vector2i.LEFT: &"ui_left", Vector2i.RIGHT: &"ui_right", Vector2i.UP: &"ui_up", Vector2i.DOWN: &"ui_down" }
## A held way steps again after the first wait, and then at this pace [PLACEHOLDER].
const HOLD_S: float = 0.3
const AGAIN_S: float = 0.1
## The stick changes its way only when the other axis leads by this much, or a slanted push would shake [PLACEHOLDER].
const STICK_LEAD: float = 0.2
## Turns the ghost while the player has no pad button on `build_rotate` [PLACEHOLDER].
const TURN_BUTTON: JoyButton = JOY_BUTTON_X
const GHOST_OK := Color(0.40, 0.95, 0.50, 0.35)
const GHOST_BAD := Color(0.95, 0.35, 0.30, 0.35)

var _pieces_root: Node3D
## The name of the one piece that is pointed at or picked in the list.
var _tag: Label3D
## Whether the list was used last, not the pointer, and where both were then.
var _by_list: bool = false
var _pointer: Vector2
var _focus: Control
var _rooms_root: Node3D
var _camera: Camera3D
var _previous_camera: Camera3D
var _viewing: bool = false
var _covered_width: float = 0.0
var _ghost_material: StandardMaterial3D
var _pending: bool = false
var _placement_id: int = 0
var _ghost: MeshInstance3D
var _ghost_look: Node3D
var _mode: String = ""
var _piece: String = ""
var _payload: String = ""
var _floor: int = 0
var _rot: int = 0
var _cell: Vector2i = Vector2i(-1, -1)
## The placed cell a Move picked up, as (x, y, floor).
var _from: Vector3i = Vector3i(-1, -1, 0)
## Whether buttons steer the ghost, not the mouse, and where the mouse was then.
var _by_buttons: bool = false
var _mouse_left_at: Vector2
var _held_way: Vector2i = Vector2i.ZERO
var _held_s: float = 0.0
var _stick: Vector2
var _stick_way: Vector2i = Vector2i.ZERO
## Shows the list that the placing came from (HouseUI).
var _back: Callable
## Why the last press placed nothing, and the cell and turn the ghost had then.
var _refusal: String = ""
var _refused: Vector3i


func _ready() -> void:
	position = ORIGIN
	_rooms_root = Node3D.new()
	_rooms_root.name = "Rooms"
	add_child(_rooms_root)
	_pieces_root = Node3D.new()
	_pieces_root.name = "Pieces"
	add_child(_pieces_root)
	_camera = Camera3D.new()
	_camera.name = "HouseCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(_camera)
	get_viewport().size_changed.connect(_frame_floor)
	_build_door()
	_build_ghost()
	_build_tag()
	GameState.house_changed.connect(refresh)
	refresh()


## Shows the rooms and the placed pieces of GameState.house_state. Only what changed is built
## anew, so moving a chair in a full house costs one chair.
func refresh() -> void:
	var tier: int = int(GameState.house_state.get("tier", 0))
	var floors: Dictionary = House.floors(GameState.house_state)
	if _rooms_root.get_meta(&"shown", {}) != floors:
		_rooms_root.set_meta(&"shown", floors)
		for child: Node in _rooms_root.get_children():
			_rooms_root.remove_child(child)
			child.queue_free()
		for floor_idx: int in floors:
			_add_room(floor_idx, floors[floor_idx])
		if tier >= 2:
			_add_stairs()
		if tier >= 3:
			_add_ladder()
	var standing: Dictionary = {}
	for child: Node in _pieces_root.get_children():
		standing[child.get_meta(&"entry")] = child
	for entry: Variant in GameState.house_state.get("pieces", []):
		if entry is Dictionary and not standing.erase(entry):
			_add_piece(entry)
	for gone: Node in standing.values():
		_pieces_root.remove_child(gone)
		gone.queue_free()
	_frame_floor()
	_apply_floor_visibility()


func view_floor(floor_idx: int, covered_width: float = 0.0) -> void:
	var rooms: Dictionary = House.floors(GameState.house_state)
	if not rooms.has(floor_idx):
		return
	if not _viewing:
		_previous_camera = get_viewport().get_camera_3d()
	_viewing = true
	_floor = floor_idx
	_covered_width = covered_width
	_frame_floor()
	_apply_floor_visibility()
	_camera.make_current()


func restore_camera() -> void:
	if not _viewing:
		return
	_viewing = false
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	else:
		_camera.clear_current(false)
	_previous_camera = null
	_apply_floor_visibility()


func _frame_floor() -> void:
	if not _viewing:
		return
	var rooms: Dictionary = House.floors(GameState.house_state)
	if not rooms.has(_floor):
		_floor = 0
	var room: Dictionary = rooms[_floor]
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var covered: float = minf(_covered_width, viewport_size.x * 0.7)
	var aspect: float = maxf((viewport_size.x - covered) / maxf(1.0, viewport_size.y), 0.1)
	var width: float = int(room["w"]) * CELL_M
	var depth: float = int(room["h"]) * CELL_M
	var slant: float = deg_to_rad(SLANT_DEG)
	# With no panel beside it the room stands above the bottom line: a piece is being placed, and it says how.
	var line: float = WORDS_PX / maxf(1.0, viewport_size.y) if _covered_width == 0.0 else 0.0
	_camera.size = maxf((depth * sin(slant) + STOREY_M * cos(slant)) / (1.0 - line), width / aspect) * 1.15
	_camera.rotation = Vector3(-slant, 0, 0)
	_camera.position = _floor_at(_floor) + Vector3(width * 0.5, STOREY_M * 0.5, depth * 0.5) + _camera.basis.z * 20.0
	_camera.position.x -= _camera.size * covered / maxf(1.0, viewport_size.y) * 0.5
	_camera.position -= _camera.basis.y * _camera.size * line * 0.5


func _apply_floor_visibility() -> void:
	for root: Node3D in [_rooms_root, _pieces_root]:
		for child: Node3D in root.get_children():
			child.visible = _shows(int(child.get_meta(&"floor", 0))) and not (_viewing and child.has_meta(&"outside"))
			# Nothing written shows in the dome's picture: at its edge it is half a word.
			for part: Node in child.find_children("*", "", true, false):
				if part is Label3D or part.name == &"Close":
					(part as Node3D).visible = _viewing
	_tag.hide()


## Looked into, a floor shows alone: at a slant the one below would lie in front of it. In the
## dome's picture the tier's floors show together, and no bought room does.
func _shows(floor_idx: int) -> bool:
	return floor_idx == _floor if _viewing else House.bought_room(floor_idx) == ""


## Where a floor's back left corner is, from the wing.
static func _floor_at(floor_idx: int) -> Vector3:
	if House.bought_room(floor_idx) == "":
		return Vector3(0, floor_idx * STOREY_M, 0)
	return Vector3((floor_idx - House.FIRST_BOUGHT_FLOOR + 1) * APART_M, 0, 0)


## Starts placing `piece_id` on `floor_idx` (the HOUSE panel's PLACE button).
func start_placement(piece_id: String, floor_idx: int) -> void:
	_mode = "place"
	_piece = piece_id
	_payload = ""
	_rot = 0
	_begin_placement(floor_idx)


## Starts mounting fish `fish_id` as a trophy.
func start_trophy(fish_id: String, piece_id: String, floor_idx: int) -> void:
	_mode = "trophy"
	_piece = piece_id
	_payload = fish_id
	_rot = 0
	_begin_placement(floor_idx)


## Starts displaying dish `dish_id`.
func start_dish(dish_id: String, piece_id: String, floor_idx: int) -> void:
	_mode = "dish"
	_piece = piece_id
	_payload = dish_id
	_rot = 0
	_begin_placement(floor_idx)


## Picks up the placed piece at `from_cell` (x, y, floor) and ghosts it on `floor_idx`.
func start_move(piece_id: String, from_cell: Vector3i, floor_idx: int, rot: int) -> void:
	_mode = "move"
	_piece = piece_id
	_payload = ""
	_from = from_cell
	_rot = rot
	_begin_placement(floor_idx)


func _begin_placement(floor_idx: int) -> void:
	_placement_id += 1
	if is_instance_valid(_ghost_look):
		_ghost_look.free()
	_ghost_look = DecorLook.build(_piece) if DecorLook.has(_piece) else Node3D.new()
	add_child(_ghost_look)
	view_floor(floor_idx)
	_back = Callable()
	_refusal = ""
	_by_buttons = false
	_held_way = Vector2i.ZERO
	# A stick still pushed from the list steps only once it has been let go.
	_stick_way = Vector2i.ZERO
	_stick = Vector2(Input.get_axis(&"ui_left", &"ui_right"), Input.get_axis(&"ui_up", &"ui_down"))
	_stick_way = _way_of_stick()
	_update_ghost(Pads.mouse_at(get_viewport(), _pointer))
	if Controls.using_pad() or not Pads.has_mouse():
		_steer_by_buttons()


## The placing came from a list: cancelled by a button it goes back there, through `back`. With
## `by_buttons` the piece was picked with the pad or the keys, and they have the ghost at once.
func from_list(back: Callable, by_buttons: bool) -> void:
	_back = back
	if by_buttons and not _by_buttons:
		_steer_by_buttons()


## The dome's bottom line while a piece is being placed, for the device in use, or "" [PLACEHOLDER].
func words() -> String:
	if _mode == "":
		return ""
	if _refusal != "":
		return _refusal
	var pad: bool = Controls.shown_pad()
	var parts: PackedStringArray = ["Click: place"]
	if _by_buttons:
		parts = ["%s: move" % ("D-pad" if pad else "Arrows"), "%s: place" % Controls.prompt(&"ui_accept")]
	# A wall piece hangs one way only.
	if not _on_wall():
		parts.append("%s: turn" % (Controls.PAD_BUTTONS[_turn_button()] if pad else Controls.prompt(&"build_rotate")))
	parts.append("%s: %s" % [Controls.prompt(&"ui_cancel"), "back to the list" if _by_buttons and _back.is_valid() else "cancel"])
	return "  ·  ".join(parts)


## Leaves placement mode and hides the ghost.
func cancel_placement() -> void:
	_placement_id += 1
	_mode = ""
	_back = Callable()
	_refusal = ""
	_by_buttons = false
	_held_way = Vector2i.ZERO
	_ghost.hide()
	if is_instance_valid(_ghost_look):
		_ghost_look.hide()
	restore_camera()


## True while a piece is being placed.
func placing() -> bool:
	return _mode != ""


func _process(delta: float) -> void:
	if not _viewing:
		return
	var pointer: Vector2 = Pads.mouse_at(get_viewport(), _pointer)
	if _mode != "":
		if _by_buttons and pointer.distance_to(_mouse_left_at) > DomePadPointer.MOUSE_TAKEOVER_PX:
			_by_buttons = false
		if _by_buttons:
			_hold(delta)
			_show_ghost()
		else:
			_update_ghost(pointer)
	var focus: Control = get_viewport().gui_get_focus_owner()
	if not Pads.has_mouse():
		_by_list = true
	elif pointer != _pointer:
		_by_list = false
	elif focus != _focus:
		_by_list = true
	_pointer = pointer
	_focus = focus
	_name_piece(_named_piece(pointer))


## The placed piece to name: under the pointer, or in the list's row that the pointer or the
## focus is on.
func _named_piece(pointer: Vector2) -> Node3D:
	if _mode == "":
		if _by_list:
			return _listed_piece(_focus)
		if pointer.x < _covered_width:
			return _listed_piece(get_viewport().gui_get_hovered_control())
	elif _by_buttons:
		return _piece_on(_cell)
	return piece_at_screen(pointer)


## The piece whose row in the HOUSE panel holds `control`. Its buttons carry the piece's place
## in their key: "piece x,y,floor move" (PadPlace).
func _listed_piece(control: Control) -> Node3D:
	var row: Node = control
	while row != null and not row is ScrollContainer:
		for part: Node in [row] + row.get_children():
			var key: PackedStringArray = str(part.get_meta(PadPlace.KEY, "")).split(" ")
			if key.size() > 1 and key[0] == "piece":
				for piece: Node3D in _pieces_root.get_children():
					var at: Vector3i = piece.get_meta(&"at")
					if piece.visible and key[1] == "%d,%d,%d" % [at.x, at.y, at.z]:
						return piece
				return null
		row = row.get_parent()
	return null


## The placed piece that covers `cell` of the ghost's floor, or null.
func _piece_on(cell: Vector2i) -> Node3D:
	var placed: Array = GameState.house_state.get("pieces", [])
	var index: int = House.index_at(placed, _at(cell))
	for piece: Node3D in _pieces_root.get_children():
		if index >= 0 and piece.get_meta(&"at") == House.address(placed[index]):
			return piece
	return null


## The nearest placed piece that a point on the screen meets, or null.
func piece_at_screen(screen: Vector2) -> Node3D:
	var from: Vector3 = to_local(_camera.project_ray_origin(screen))
	var dir: Vector3 = global_basis.inverse() * _camera.project_ray_normal(screen)
	var nearest: Node3D = null
	var least: float = INF
	for piece: Node3D in _pieces_root.get_children():
		var met: Variant = (piece.get_meta(&"box") as AABB).intersects_ray(from, dir) if piece.visible else null
		if met != null and from.distance_to(met) < least:
			nearest = piece
			least = from.distance_to(met)
	return nearest


## Shows a piece's name over it, inside the picture, or nothing for null.
func _name_piece(piece: Node3D) -> void:
	_tag.visible = piece != null
	if piece == null:
		return
	_tag.text = piece.get_meta(&"title")
	var view: Vector2 = get_viewport().get_visible_rect().size
	_tag.pixel_size = _camera.size / view.y
	var box: AABB = piece.get_meta(&"box")
	var at: Vector3 = Vector3(box.get_center().x, box.end.y, box.get_center().z)
	var screen: Vector2 = _camera.unproject_position(to_global(at)) - Vector2(0, TAG_PX)
	var half: float = _tag.font.get_string_size(_tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_PX).x * 0.5 + TAG_MARGIN_PX
	var left: float = minf(_covered_width, view.x * 0.7) + half
	screen = Vector2(clampf(screen.x, left, maxf(left, view.x - half)), maxf(screen.y, TAG_PX + TAG_MARGIN_PX))
	_tag.global_position = _camera.project_position(screen, 5.0)
	_tag.global_basis = _camera.global_basis


func _unhandled_input(event: InputEvent) -> void:
	# Another panel over the room has the buttons while it is open.
	if _mode == "" or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree()):
		return
	var way: Vector2i = _way_of(event)
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		get_viewport().set_input_as_handled()  # or the dome's own pick would move too
	if _is_turn(event):
		get_viewport().set_input_as_handled()
		_rot = House.placement_rot(_piece, (_rot + 1) % 4)
		_cell = _kept_in(_cell) if _by_buttons else _cell
		_show_ghost()
	elif way != Vector2i.ZERO:
		get_viewport().set_input_as_handled()
		_held_way = way
		_held_s = 0.0
		_step(way)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		_confirm()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		var back: Callable = _back if _by_buttons or event is InputEventJoypadButton else Callable()
		cancel_placement()
		if back.is_valid():
			back.call()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			var elsewhere: bool = _by_buttons
			_by_buttons = false
			_update_ghost(event.position)
			# A click takes the ghost over from the buttons first: it stood somewhere else.
			if not elsewhere:
				_confirm()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			if not _pending and _mode != "move":
				var placement_id: int = _placement_id
				var piece: Node3D = piece_at_screen(event.position)
				var at: Vector3i = piece.get_meta(&"at") if piece != null else _at(_pointed_cell(event.position, true))
				var pieces: Array = GameState.house_state.get("pieces", [])
				var index: int = House.index_at(pieces, at)
				if index < 0:
					_refuse("Nothing is placed there.")
					return
				var entry: Dictionary = piece.get_meta(&"entry") if piece != null else pieces[index]
				var answer: Variant = await FarmCommands.request(&"remove_decor", [at, entry["piece"]])
				if placement_id == _placement_id and answer is String and answer != "":
					_refuse(answer)


func _confirm() -> void:
	if _pending:
		return
	_pending = true
	var placement_id: int = _placement_id
	var answer: Variant
	var at: Vector3i = _at(_cell)
	match _mode:
		"place":
			answer = await FarmCommands.request(&"place_decor", [_piece, at, _rot])
		"trophy":
			answer = await FarmCommands.request(&"mount_trophy", [_payload, _piece, at, _rot])
		"dish":
			answer = await FarmCommands.request(&"display_dish_at", [_payload, _piece, at, _rot])
		"move":
			answer = await FarmCommands.request(&"move_decor", [_from, at, _rot, _piece])
	_pending = false
	if placement_id != _placement_id:
		return
	if answer == "":
		cancel_placement()
	elif answer is String:
		_refuse(answer)


## Says why until the ghost moves or turns.
func _refuse(why: String) -> void:
	_refusal = why
	_refused = Vector3i(_cell.x, _cell.y, _rot)


# --- Buttons ------------------------------------------------------------------------

func _on_wall() -> bool:
	return House.piece(_piece).get("surface") == "wall"


## The ghost leaves the mouse: to the moved piece's own place, or to the middle of the floor.
func _steer_by_buttons() -> void:
	_by_buttons = true
	_mouse_left_at = Pads.mouse_at(get_viewport(), _pointer)
	var room: Vector2i = _room_cells()
	_cell = _kept_in((room - House.footprint(_piece, _rot)) / 2)
	if _mode == "move" and _from.z % House.UNDERFOOT == _floor:
		_cell = _kept_in(Vector2i(_from.x, _from.y))
	_show_ghost()


func _room_cells() -> Vector2i:
	var room: Dictionary = House.floors(GameState.house_state).get(_floor, {})
	return Vector2i(int(room.get("w", 1)), int(room.get("h", 1)))


## The nearest cell to `cell` where all of the piece is in the room, and a wall piece on its wall.
func _kept_in(cell: Vector2i) -> Vector2i:
	var most: Vector2i = (_room_cells() - House.footprint(_piece, _rot)).max(Vector2i.ZERO)
	return cell.clamp(Vector2i.ZERO, Vector2i(most.x, 0) if _on_wall() else most)


## One cell. The first step after the mouse goes on from where the ghost is, if that is in the room.
func _step(way: Vector2i) -> void:
	if not _by_buttons and _cell != _kept_in(_cell):
		_steer_by_buttons()
		return
	_by_buttons = true
	_mouse_left_at = Pads.mouse_at(get_viewport(), _pointer)
	_cell = _kept_in(_cell + way)
	_show_ghost()


func _hold(delta: float) -> void:
	if _held_way == Vector2i.ZERO:
		return
	if not Input.is_action_pressed(WAYS[_held_way]) or QuestsUI.other_panel_open(get_tree()):
		_held_way = Vector2i.ZERO
		return
	_held_s += delta
	if _held_s >= HOLD_S:
		_held_s -= AGAIN_S
		_step(_held_way)


## The way a press or a fresh push of the left stick asks for, or ZERO.
func _way_of(event: InputEvent) -> Vector2i:
	var motion := event as InputEventJoypadMotion
	if motion != null:
		if motion.axis == JOY_AXIS_LEFT_X:
			_stick.x = motion.axis_value
		elif motion.axis == JOY_AXIS_LEFT_Y:
			_stick.y = motion.axis_value
		else:
			return Vector2i.ZERO
		var before: Vector2i = _stick_way
		_stick_way = _way_of_stick()
		# At rest for us is at rest: the action itself lets go later, and a worn stick may never get there.
		if _stick_way == Vector2i.ZERO and _held_way == before:
			_held_way = Vector2i.ZERO
		return _stick_way if _stick_way != before else Vector2i.ZERO
	for way: Vector2i in WAYS:
		if event.is_action_pressed(WAYS[way]):
			return way
	return Vector2i.ZERO


func _way_of_stick() -> Vector2i:
	var far: Vector2 = _stick.abs()
	if maxf(far.x, far.y) < (DomePadPointer.STICK_STEP if _stick_way == Vector2i.ZERO else DomePadPointer.STICK_REST):
		return Vector2i.ZERO
	var lead: float = 0.0 if _stick_way == Vector2i.ZERO else STICK_LEAD if _stick_way.x != 0 else -STICK_LEAD
	return Vector2i(int(signf(_stick.x)), 0) if far.x + lead >= far.y else Vector2i(0, int(signf(_stick.y)))


func _is_turn(event: InputEvent) -> bool:
	var button := event as InputEventJoypadButton
	if button != null:
		return button.pressed and button.button_index == _turn_button()
	return event.is_action_pressed(&"build_rotate")


## The player's own pad button for `build_rotate`, if it isn't one that moves, places or cancels here.
static func _turn_button() -> JoyButton:
	for event: InputEvent in InputMap.action_get_events(&"build_rotate"):
		var button := event as InputEventJoypadButton
		if button != null and not button.button_index in KeyBindings.DPAD + [JOY_BUTTON_A, JOY_BUTTON_B]:
			return button.button_index
	return TURN_BUTTON


## `cell` on the floor the ghost is using, as (x, y, floor).
func _at(cell: Vector2i) -> Vector3i:
	return Vector3i(cell.x, cell.y, _floor)


## Projects a pointer position onto the selected room's floor plane.
func cell_at_screen(screen: Vector2) -> Vector2i:
	var from: Vector3 = _camera.project_ray_origin(screen)
	var dir: Vector3 = _camera.project_ray_normal(screen)
	var floor_at: Vector3 = global_position + _floor_at(_floor)
	var hit: Vector3 = from + dir * ((floor_at.y - from.y) / dir.y) - floor_at
	return Vector2i(floori(hit.x / CELL_M), floori(hit.z / CELL_M))


## cell_at_screen(), and with `on_wall` the row along the back wall for a pointer on the wall itself.
func _pointed_cell(screen: Vector2, on_wall: bool) -> Vector2i:
	var cell: Vector2i = cell_at_screen(screen)
	if on_wall and cell.y < 0 and cell.y * CELL_M >= -STOREY_M / tan(deg_to_rad(SLANT_DEG)) - CELL_M:
		cell.y = 0
	return cell


func _update_ghost(screen: Vector2) -> void:
	_cell = _pointed_cell(screen, _on_wall())
	_show_ghost()


func _show_ghost() -> void:
	if _refused != Vector3i(_cell.x, _cell.y, _rot):
		_refusal = ""
	var row: Dictionary = House.piece(_piece)
	var size: Vector2i = House.footprint(_piece, _rot)
	var height: float = _piece_height(row)
	_ghost.position = _floor_at(_floor) + Vector3((_cell.x + size.x * 0.5) * CELL_M, 0, (_cell.y + size.y * 0.5) * CELL_M)
	_ghost.position += _piece_offset(row, size, height)
	(_ghost.mesh as BoxMesh).size = Vector3(size.x * CELL_M * 0.9, height, size.y * CELL_M * 0.9)
	var moving: bool = _mode == "move"
	var index: int = GameState._house_index_at(Vector2i(_from.x, _from.y), _from.z) if moving else -1
	var check: Dictionary = GameState._house_check(GameState.local_player_id, index)
	var can_place: bool = (not moving or index >= 0) and House.problem(_piece, _cell, _rot, check, _floor) == ""
	_ghost_material.albedo_color = GHOST_OK if can_place else GHOST_BAD
	_ghost.visible = not row.is_empty()
	_ghost_look.position = _floor_at(_floor) + Vector3((_cell.x + size.x * 0.5) * CELL_M, 0, (_cell.y + size.y * 0.5) * CELL_M)
	_turn_look(_ghost_look, _piece, _rot)
	_ghost_look.show()


func _build_door() -> void:
	var door := Node3D.new()
	door.name = "HouseDoor"
	door.position = Vector3(-0.6, 0, 1.0)
	add_child(door)
	var frame := CSGBox3D.new()
	frame.size = Vector3(0.25, 2.4, 1.3)
	frame.position = Vector3(0, 1.2, 0)
	door.add_child(frame)
	var title: Label3D = LabFloor.station_sign("HOUSE", TITLE_AT, Color.WHITE)
	title.name = "Title"
	door.add_child(title)
	var click := Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "House"
	click.verb = "Decorate"
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(0.6, 2.4, 1.3)
	shape.shape = hit
	shape.position = Vector3(0, 1.2, 0)
	click.add_child(shape)
	door.add_child(click)
	click.clicked.connect(func() -> void: opened.emit())


func _build_ghost() -> void:
	_ghost = MeshInstance3D.new()
	_ghost.name = "Ghost"
	var box := BoxMesh.new()
	box.size = Vector3(CELL_M, 0.6, CELL_M)
	_ghost.mesh = box
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = _ghost_material
	_ghost.visible = false
	add_child(_ghost)


func _build_tag() -> void:
	_tag = Label3D.new()
	_tag.name = "Tag"
	_tag.font = ThemeDB.fallback_font
	_tag.font_size = TAG_PX
	_tag.outline_size = 10
	_tag.no_depth_test = true
	_tag.render_priority = 10
	_tag.outline_render_priority = 9
	_tag.hide()
	add_child(_tag)


func _add_room(floor_idx: int, room: Dictionary) -> void:
	var cells := Vector2i(int(room["w"]), int(room["h"]))
	var id: String = House.bought_room(floor_idx)
	var look: Node3D = DecorLook.room(id if id != "" else DecorLook.OLD_FLOORS[floor_idx], cells, CELL_M, STOREY_M)
	look.position = _floor_at(floor_idx)
	look.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(look)
	if id != "":
		return
	look.name = "Floor%d" % floor_idx
	var light := OmniLight3D.new()
	light.name = "Light%d" % floor_idx
	light.position = look.position + Vector3(cells.x * CELL_M * 0.5, STOREY_M - 0.4, cells.y * CELL_M * 0.5)
	light.light_energy = 0.7
	light.omni_range = 6.0
	light.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(light)


## The stairs and the ladder go up from the floor below, so they show from the dome only.
func _add_stairs() -> void:
	for i: int in 6:
		var step := MeshInstance3D.new()
		step.name = "Stair%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.8, 0.15, 0.45)
		step.mesh = box
		step.position = Vector3(0.5, 0.25 + i * (STOREY_M / 6.0), 3.2 - i * 0.4)
		step.set_meta(&"floor", 1)
		step.set_meta(&"outside", true)
		_rooms_root.add_child(step)


func _add_ladder() -> void:
	var ladder := MeshInstance3D.new()
	ladder.name = "Ladder"
	var box := BoxMesh.new()
	box.size = Vector3(0.5, STOREY_M, 0.1)
	ladder.mesh = box
	ladder.position = Vector3(5.2, STOREY_M + STOREY_M / 2.0, 0.3)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.60, 0.60, 0.65)
	mat.metallic = 0.6
	ladder.material_override = mat
	ladder.set_meta(&"floor", 2)
	ladder.set_meta(&"outside", true)
	_rooms_root.add_child(ladder)


func _add_piece(entry: Dictionary) -> void:
	var id: String = str(entry.get("piece", ""))
	var row: Dictionary = House.piece(id)
	if row.is_empty():
		return
	var cell: Vector2i = entry.get("cell", Vector2i.ZERO)
	var floor_idx: int = int(entry.get("floor", 0))
	var rot: int = int(entry.get("rot", 0))
	var size: Vector2i = House.footprint(id, rot)
	var extra: Dictionary = entry.get("extra", {})
	var node := Node3D.new()
	node.name = "Piece_" + id
	node.position = _floor_at(floor_idx) + Vector3((cell.x + size.x * 0.5) * CELL_M, 0, (cell.y + size.y * 0.5) * CELL_M)
	node.add_to_group(&"house_piece")
	node.set_meta(&"floor", floor_idx)
	node.set_meta(&"entry", entry.duplicate(true))
	node.set_meta(&"at", House.address(entry))
	node.set_meta(&"title", _title(row, extra))
	# Where the pointer meets it: over its cells, or flat on the wall.
	var tall: float = _piece_height(row)
	var foot := Vector3(size.x * CELL_M, tall, size.y * CELL_M) * Vector3(0.95, 1.0, 0.95)
	var middle := Vector3(0, tall * 0.5, 0)
	if row.get("surface") == "wall":
		foot.z = 0.15
		middle = Vector3(0, WALL_Y, -size.y * CELL_M * 0.5 + 0.08)
	node.set_meta(&"box", AABB(node.position + middle - foot * 0.5, foot))
	var look: Node3D = DecorLook.build(id, extra)
	_turn_look(look, id, rot)
	if row.get("kind") == "pet_bed":
		look.add_child(PetsAtHome.make(id))
	node.add_child(look)
	_pieces_root.add_child(node)


## Turns a look on its cells. A wall piece stays flat on the wall: an old save can hold one that
## was turned to cells half as wide, and there it is drawn as much smaller.
func _turn_look(look: Node3D, piece_id: String, rot: int) -> void:
	if House.piece(piece_id).get("surface") != "wall":
		look.rotation.y = -rot * PI * 0.5
		return
	var size: Vector2i = House.footprint(piece_id, rot)
	look.scale = Vector3.ONE * minf(1.0, float(size.x) / House.footprint(piece_id, 0).x)
	look.position += Vector3(0, WALL_Y, -size.y * CELL_M * 0.5)


## A piece's name, or what it holds.
func _title(row: Dictionary, extra: Dictionary) -> String:
	if extra.has("species"):
		var kg: float = float(extra.get("weight_kg", 0))
		var weight: String = Fishing.weight_text(str(extra["species"]), kg) if Fishing.in_grams(str(extra["species"]), kg) else "%s kg" % extra.get("weight_kg", 0)
		return "Fish trophy: %s, %s cm, %s, %d stars" % [extra["species"], extra.get("length_cm", 0), weight, int(extra.get("stars", 0))]
	if extra.has("dish"):
		return "Dish: %s" % Cooking.dish_name(str(extra["dish"]))
	return str(row.get("name", row["id"]))


func _piece_height(row: Dictionary) -> float:
	return DecorLook.height(str(row.get("id", "")))


func _piece_offset(row: Dictionary, size: Vector2i, height: float) -> Vector3:
	if row.get("surface") == "wall":
		return Vector3(0, WALL_Y, -size.y * CELL_M * 0.4)
	return Vector3(0, height * 0.5, 0)
