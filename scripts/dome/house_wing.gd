class_name HouseWing
extends Node3D
## Slice 331: the HOUSE wing on the cal lab, east of the dome's right wall.
## The bought rooms (House.BOUGHT_ROOMS) stand apart, are seen at a slant and show only while one
## is looked at; they and the dear pieces are drawn by DecorLook.
## [PLACEHOLDER] greybox geometry: one floor slab per built room (ground, loft,
## second storey), a hatch door in the dome, stairs to the loft and a ladder to
## the storey. Placed decor is a coloured box sized from data/decor.json; the
## art library has no furniture, so no models are loaded.
## Placement mode: a ghost box follows the mouse over the chosen floor; click
## confirms (FarmCommands, so a guest asks the host), R turns, Esc cancels,
## right-click takes the piece under the mouse back into stock. Move picks up
## a placed piece, ghosts it, and confirms at the new cell.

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
## How steeply the camera looks down into a bought room: its back wall shows too [PLACEHOLDER].
const SLANT_DEG: float = 50.0
## [PLACEHOLDER] Box colour by decor kind.
const KIND_COLORS: Dictionary = {
	"furniture": Color(0.55, 0.38, 0.22), "wall": Color(0.75, 0.65, 0.35), "floor": Color(0.45, 0.30, 0.45),
	"light": Color(0.95, 0.85, 0.40), "plant": Color(0.30, 0.60, 0.30), "trophy": Color(0.85, 0.55, 0.20),
	"dish": Color(0.90, 0.90, 0.85), "pet_bed": Color(0.65, 0.35, 0.45), "keepsake": Color(0.45, 0.60, 0.80),
}
## How high the middle of a wall piece hangs, in metres [PLACEHOLDER].
const WALL_Y: float = 1.4
const GHOST_OK := Color(0.40, 0.95, 0.50, 0.55)
const GHOST_BAD := Color(0.95, 0.35, 0.30, 0.55)

var _pieces_root: Node3D
var _piece_labels: Array[Label3D] = []
var _label_basis: Basis
var _rooms_root: Node3D
var _camera: Camera3D
var _previous_camera: Camera3D
var _viewing: bool = false
var _covered_width: float = 0.0
var _status: Label
var _ghost_material: StandardMaterial3D
var _pending: bool = false
var _placement_id: int = 0
var _ghost: MeshInstance3D
var _mode: String = ""
var _piece: String = ""
var _payload: String = ""
var _floor: int = 0
var _rot: int = 0
var _cell: Vector2i = Vector2i(-1, -1)
## The placed cell a Move picked up, as (x, y, floor).
var _from: Vector3i = Vector3i(-1, -1, 0)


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
	var overlay := CanvasLayer.new()
	add_child(overlay)
	_status = Label.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.position = Vector2(20, 20)
	_status.add_theme_font_size_override(&"font_size", 20)
	_status.add_theme_constant_override(&"outline_size", 8)
	overlay.add_child(_status)
	_status.hide()
	_build_door()
	_build_ghost()
	GameState.house_changed.connect(refresh)
	refresh()


## Rebuilds the rooms and the placed boxes from GameState.house_state.
func refresh() -> void:
	for child: Node in _rooms_root.get_children():
		_rooms_root.remove_child(child)
		child.queue_free()
	_piece_labels.clear()
	for child: Node in _pieces_root.get_children():
		_pieces_root.remove_child(child)
		child.queue_free()
	var tier: int = int(GameState.house_state.get("tier", 0))
	var floors: Dictionary = House.floors(GameState.house_state)
	for floor_idx: int in floors:
		if House.bought_room(floor_idx) == "":
			_add_room(floor_idx, floors[floor_idx])
		else:
			_add_bought_room(floor_idx, floors[floor_idx])
	if tier >= 2:
		_add_stairs()
	if tier >= 3:
		_add_ladder()
	for entry: Variant in GameState.house_state.get("pieces", []):
		if entry is Dictionary:
			_add_piece_box(entry)
	_apply_floor_visibility()
	_frame_floor()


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
	if House.bought_room(_floor) != "":
		var slant: float = deg_to_rad(SLANT_DEG)
		_camera.size = maxf(depth * sin(slant) + STOREY_M * cos(slant), width / aspect) * 1.15
		_camera.rotation = Vector3(-slant, 0, 0)
		_camera.position = _floor_at(_floor) + Vector3(width * 0.5, STOREY_M * 0.5, depth * 0.5) + _camera.basis.z * 20.0
		_camera.position.x -= _camera.size * covered / maxf(1.0, viewport_size.y) * 0.5
		return
	_camera.size = maxf(depth, width / aspect) * 1.3
	var panel_offset: float = _camera.size * covered / maxf(1.0, viewport_size.y) * 0.5
	_camera.position = Vector3(width * 0.5 - panel_offset, _floor * STOREY_M + 8.0, depth * 0.5)
	_camera.rotation_degrees = Vector3(-90, 0, 0)


func _apply_floor_visibility() -> void:
	for root: Node3D in [_rooms_root, _pieces_root]:
		for child: Node3D in root.get_children():
			child.visible = _shows(int(child.get_meta(&"floor", 0)))
			# A room's name is past the edge of the dome's picture: half a word there.
			if child is Label3D and not _viewing:
				child.visible = false


## A bought room shows alone. The tier's floors show up to the one looked at, or all in the dome.
func _shows(floor_idx: int) -> bool:
	if House.bought_room(floor_idx) != "" or _viewing and House.bought_room(_floor) != "":
		return _viewing and floor_idx == _floor
	return not _viewing or floor_idx <= _floor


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
	view_floor(floor_idx)
	_status.text = "Click to place  ·  R to rotate  ·  Esc to cancel"
	_status.show()
	_update_ghost(get_viewport().get_mouse_position())


## Leaves placement mode and hides the ghost.
func cancel_placement() -> void:
	_placement_id += 1
	_mode = ""
	_ghost.hide()
	_status.hide()
	restore_camera()


## True while a piece is being placed.
func placing() -> bool:
	return _mode != ""


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera:
		var facing: Basis = camera.global_basis
		if facing != _label_basis:
			_label_basis = facing
			for label: Label3D in _piece_labels:
				label.global_basis = _label_basis
	if _mode == "":
		return
	_update_ghost(get_viewport().get_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if _mode == "":
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_placement()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		_rot = House.placement_rot(_piece, (_rot + 1) % 4)
		_update_ghost(get_viewport().get_mouse_position())
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_cell = _pointed_cell(event.position, House.piece(_piece).get("surface") == "wall")
			_confirm()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			if not _pending and _mode != "move":
				var placement_id: int = _placement_id
				var answer: Variant = await FarmCommands.request(&"remove_decor", [_at(_pointed_cell(event.position, true))])
				if placement_id == _placement_id and answer is String and answer != "":
					_status.text = answer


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
			answer = await FarmCommands.request(&"move_decor", [_from, at, _rot])
	_pending = false
	if placement_id != _placement_id:
		return
	if answer == "":
		cancel_placement()
	elif answer is String:
		_status.text = answer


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


## cell_at_screen(), and with `on_wall` the row along the back wall for a pointer on the wall
## itself, which only a bought room's slant shows.
func _pointed_cell(screen: Vector2, on_wall: bool) -> Vector2i:
	var cell: Vector2i = cell_at_screen(screen)
	if on_wall and House.bought_room(_floor) != "" and cell.y < 0 and cell.y * CELL_M >= -STOREY_M / tan(deg_to_rad(SLANT_DEG)) - CELL_M:
		cell.y = 0
	return cell


func _update_ghost(screen: Vector2) -> void:
	var row: Dictionary = House.piece(_piece)
	_cell = _pointed_cell(screen, row.get("surface") == "wall")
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


func _build_door() -> void:
	var door := Node3D.new()
	door.name = "HouseDoor"
	door.position = Vector3(-0.6, 0, 1.0)
	add_child(door)
	var frame := CSGBox3D.new()
	frame.size = Vector3(0.25, 2.4, 1.3)
	frame.position = Vector3(0, 1.2, 0)
	door.add_child(frame)
	var title := Label3D.new()
	title.name = "Title"
	title.text = "HOUSE"
	title.pixel_size = 0.004
	title.font_size = 48
	title.position = TITLE_AT
	# The classic dome's wall steps in front of it.
	title.no_depth_test = true
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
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


func _add_room(floor_idx: int, room: Dictionary) -> void:
	var w: float = int(room["w"]) * CELL_M
	var h: float = int(room["h"]) * CELL_M
	var y: float = floor_idx * STOREY_M
	var slab := MeshInstance3D.new()
	slab.name = "Floor%d" % floor_idx
	var box := BoxMesh.new()
	box.size = Vector3(w, 0.12, h)
	slab.mesh = box
	slab.position = Vector3(w / 2.0, y - 0.06, h / 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.28, 0.22) if floor_idx == 0 else Color(0.30, 0.26, 0.30)
	slab.material_override = mat
	slab.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(slab)
	var wall := MeshInstance3D.new()
	wall.name = "BackWall%d" % floor_idx
	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(w, STOREY_M, 0.12)
	wall.mesh = wall_box
	wall.position = Vector3(w / 2.0, y + STOREY_M / 2.0, -0.06)
	wall.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(wall)
	var light := OmniLight3D.new()
	light.name = "Light%d" % floor_idx
	light.position = Vector3(w / 2.0, y + STOREY_M - 0.4, h / 2.0)
	light.light_energy = 0.7
	light.omni_range = 6.0
	light.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(light)
	var label := Label3D.new()
	label.text = str(room["name"]).to_upper()
	label.pixel_size = 0.004
	label.font_size = 40
	label.position = Vector3(0.4, y + STOREY_M - 0.3, 0.2)
	label.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(label)


func _add_bought_room(floor_idx: int, room: Dictionary) -> void:
	var look: Node3D = DecorLook.room(House.bought_room(floor_idx), Vector2i(int(room["w"]), int(room["h"])), CELL_M, STOREY_M)
	look.position = _floor_at(floor_idx)
	look.set_meta(&"floor", floor_idx)
	_rooms_root.add_child(look)


func _add_stairs() -> void:
	for i: int in 6:
		var step := MeshInstance3D.new()
		step.name = "Stair%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.8, 0.15, 0.45)
		step.mesh = box
		step.position = Vector3(0.5, 0.25 + i * (STOREY_M / 6.0), 3.2 - i * 0.4)
		step.set_meta(&"floor", 1)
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
	_rooms_root.add_child(ladder)


func _add_piece_box(entry: Dictionary) -> void:
	var row: Dictionary = House.piece(str(entry.get("piece", "")))
	if row.is_empty():
		return
	var cell: Vector2i = entry.get("cell", Vector2i.ZERO)
	var floor_idx: int = int(entry.get("floor", 0))
	var size: Vector2i = House.footprint(str(entry["piece"]), int(entry.get("rot", 0)))
	var node := Node3D.new()
	node.name = "Piece_" + str(entry["piece"])
	node.position = _floor_at(floor_idx) + Vector3((cell.x + size.x * 0.5) * CELL_M, 0, (cell.y + size.y * 0.5) * CELL_M)
	node.add_to_group(&"house_piece")
	node.set_meta(&"floor", floor_idx)
	var height: float = _piece_height(row)
	var middle: Vector3 = _piece_offset(row, size, height)
	if DecorLook.has(str(entry["piece"])):
		var look: Node3D = DecorLook.build(str(entry["piece"]))
		look.rotation.y = -int(entry.get("rot", 0)) * PI * 0.5
		if row.get("surface") == "wall":
			look.position = Vector3(0, WALL_Y, -size.y * CELL_M * 0.5)
		node.add_child(look)
		if House.bought_room(floor_idx) != "":
			_pieces_root.add_child(node)
			return  # Seen at a slant it needs no name over it.
	else:
		_add_box(node, row, size, height, middle)
	var label := Label3D.new()
	label.text = str(row.get("name", entry["piece"]))
	var extra: Dictionary = entry.get("extra", {})
	if extra.has("species"):
		label.text = "Fish trophy: %s, %s cm, %s kg, %d stars" % [extra["species"], extra.get("length_cm", 0), extra.get("weight_kg", 0), int(extra.get("stars", 0))]
	elif extra.has("dish"):
		label.text = "Dish: %s" % Cooking.dish_name(str(extra["dish"]))
	label.pixel_size = 0.003
	label.font_size = 32
	label.position = Vector3(0, maxf(1.1, middle.y + height * 0.5 + 0.05), 0)
	node.add_child(label)
	_pieces_root.add_child(node)
	label.global_basis = _label_basis
	_piece_labels.append(label)


func _add_box(node: Node3D, row: Dictionary, size: Vector2i, height: float, middle: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x * CELL_M * 0.9, height, size.y * CELL_M * 0.9)
	mesh.mesh = box
	mesh.position = middle
	var mat := StandardMaterial3D.new()
	mat.albedo_color = KIND_COLORS.get(str(row.get("kind", "furniture")), Color(0.6, 0.6, 0.6))
	if str(row.get("kind", "")) == "light":
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.7
	mesh.material_override = mat
	node.add_child(mesh)


func _piece_height(row: Dictionary) -> float:
	if DecorLook.has(str(row.get("id", ""))):
		return DecorLook.height(str(row["id"]))
	if row.get("kind") == "floor":
		return 0.035
	return 0.5 if row.get("surface") == "wall" else 0.8


func _piece_offset(row: Dictionary, size: Vector2i, height: float) -> Vector3:
	if row.get("surface") == "wall":
		return Vector3(0, WALL_Y, -size.y * CELL_M * 0.4)
	return Vector3(0, height * 0.5, 0)
