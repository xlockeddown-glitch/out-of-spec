class_name HouseWing
extends Node3D
## Slice 331: the HOUSE wing on the cal lab, east of the dome's right wall.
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
## Height of one storey, in metres [PLACEHOLDER].
const STOREY_M: float = 2.6
## [PLACEHOLDER] Box colour by decor kind.
const KIND_COLORS: Dictionary = {
	"furniture": Color(0.55, 0.38, 0.22), "wall": Color(0.75, 0.65, 0.35), "floor": Color(0.45, 0.30, 0.45),
	"light": Color(0.95, 0.85, 0.40), "plant": Color(0.30, 0.60, 0.30), "trophy": Color(0.85, 0.55, 0.20),
	"dish": Color(0.90, 0.90, 0.85), "pet_bed": Color(0.65, 0.35, 0.45), "keepsake": Color(0.45, 0.60, 0.80),
}
const GHOST_OK := Color(0.40, 0.95, 0.50, 0.55)
const GHOST_BAD := Color(0.95, 0.35, 0.30, 0.55)

var _pieces_root: Node3D
var _rooms_root: Node3D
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
	_build_door()
	_build_ghost()
	GameState.house_changed.connect(refresh)
	refresh()


## Rebuilds the rooms and the placed boxes from GameState.house_state.
func refresh() -> void:
	for child: Node in _rooms_root.get_children():
		_rooms_root.remove_child(child)
		child.queue_free()
	for child: Node in _pieces_root.get_children():
		_pieces_root.remove_child(child)
		child.queue_free()
	var tier: int = int(GameState.house_state.get("tier", 0))
	for floor_idx: Variant in House.rooms(tier):
		_add_room(int(floor_idx), House.rooms(tier)[floor_idx])
	if tier >= 2:
		_add_stairs()
	if tier >= 3:
		_add_ladder()
	for entry: Variant in GameState.house_state.get("pieces", []):
		if entry is Dictionary:
			_add_piece_box(entry)


## Starts placing `piece_id` on `floor_idx` (the HOUSE panel's PLACE button).
func start_placement(piece_id: String, floor_idx: int) -> void:
	_mode = "place"
	_piece = piece_id
	_payload = ""
	_floor = floor_idx
	_rot = 0
	_ghost.visible = true


## Starts mounting fish `fish_id` as a trophy.
func start_trophy(fish_id: String, floor_idx: int) -> void:
	_mode = "trophy"
	_piece = "decor_trophy_mount"
	_payload = fish_id
	_floor = floor_idx
	_rot = 0
	_ghost.visible = true


## Starts displaying dish `dish_id`.
func start_dish(dish_id: String, floor_idx: int) -> void:
	_mode = "dish"
	_piece = "decor_dish_stand"
	_payload = dish_id
	_floor = floor_idx
	_rot = 0
	_ghost.visible = true


## Picks up the placed piece at `from_cell` (x, y, floor) and ghosts it on `floor_idx`.
func start_move(piece_id: String, from_cell: Vector3i, floor_idx: int, rot: int) -> void:
	_mode = "move"
	_piece = piece_id
	_payload = ""
	_from = from_cell
	_floor = floor_idx
	_rot = rot
	_ghost.visible = true


## Leaves placement mode and hides the ghost.
func cancel_placement() -> void:
	_mode = ""
	_ghost.visible = false


## True while a piece is being placed.
func placing() -> bool:
	return _mode != ""


func _process(_delta: float) -> void:
	if _mode == "":
		return
	_update_ghost()


func _unhandled_input(event: InputEvent) -> void:
	if _mode == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_R:
			_rot = (_rot + 1) % 4
			_update_ghost()
		elif (event as InputEventKey).keycode == KEY_ESCAPE:
			cancel_placement()
	elif event is InputEventMouseButton and event.pressed:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_LEFT and _cell.x >= 0:
			_confirm()
		elif button.button_index == MOUSE_BUTTON_RIGHT and _cell.x >= 0 and _mode != "move":
			await FarmCommands.request(&"remove_decor", [_at(_cell)])
			refresh()


func _confirm() -> void:
	var answer: Variant
	var at: Vector3i = _at(_cell)
	match _mode:
		"place":
			answer = await FarmCommands.request(&"place_decor", [_piece, at, _rot])
		"trophy":
			answer = await FarmCommands.request(&"mount_trophy", [_payload, at, _rot])
		"dish":
			answer = await FarmCommands.request(&"display_dish_at", [_payload, at, _rot])
		"move":
			answer = await FarmCommands.request(&"move_decor", [_from, at, _rot])
	if answer is String and answer == "":
		cancel_placement()
	refresh()


## `cell` on the floor the ghost is using, as (x, y, floor).
func _at(cell: Vector2i) -> Vector3i:
	return Vector3i(cell.x, cell.y, _floor)


## Moves the ghost to the grid cell under the mouse on the chosen floor.
func _update_ghost() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = camera.project_ray_origin(mouse)
	var dir: Vector3 = camera.project_ray_normal(mouse)
	var floor_y: float = _floor * STOREY_M
	if absf(dir.y) < 0.0001:
		return
	var t: float = (floor_y - from.y) / dir.y
	if t < 0.0:
		return
	var hit: Vector3 = from + dir * t - global_position
	_cell = Vector2i(floori(hit.x / CELL_M), floori(hit.z / CELL_M))
	var row: Dictionary = House.piece(_piece)
	var size: Vector2i = House.footprint(_piece, _rot)
	_ghost.position = Vector3((_cell.x + size.x * 0.5) * CELL_M, floor_y + 0.3, (_cell.y + size.y * 0.5) * CELL_M)
	(_ghost.mesh as BoxMesh).size = Vector3(size.x * CELL_M * 0.92, 0.6, size.y * CELL_M * 0.92)
	var check: Dictionary = GameState.house_state.duplicate(true)
	check["stock"] = GameState.decor_found.duplicate()
	check["level"] = GameState.skill_level("decorating", GameState.local_player_id)
	check["bypass"] = [_piece]
	if _mode == "move":
		var placed: Array = check.get("pieces", [])
		for i: int in placed.size():
			if not placed[i] is Dictionary:
				continue
			var entry: Dictionary = placed[i]
			var entry_cell: Vector2i = entry.get("cell", Vector2i.ZERO)
			if str(entry.get("piece", "")) == _piece and int(entry.get("floor", 0)) == _from.z and entry_cell.x == _from.x and entry_cell.y == _from.y:
				check["ignore"] = i
				break
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = GHOST_OK if House.problem(_piece, _cell, _rot, check, _floor) == "" else GHOST_BAD
	_ghost.material_override = mat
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
	title.text = "HOUSE"
	title.pixel_size = 0.004
	title.font_size = 48
	title.position = Vector3(-0.2, 2.7, 0)
	title.rotation_degrees = Vector3(0, -90, 0)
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
	_rooms_root.add_child(slab)
	var wall := MeshInstance3D.new()
	wall.name = "BackWall%d" % floor_idx
	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(w, STOREY_M, 0.12)
	wall.mesh = wall_box
	wall.position = Vector3(w / 2.0, y + STOREY_M / 2.0, -0.06)
	_rooms_root.add_child(wall)
	var light := OmniLight3D.new()
	light.name = "Light%d" % floor_idx
	light.position = Vector3(w / 2.0, y + STOREY_M - 0.4, h / 2.0)
	light.light_energy = 0.7
	light.omni_range = 6.0
	_rooms_root.add_child(light)
	var label := Label3D.new()
	label.text = str(room["name"]).to_upper()
	label.pixel_size = 0.004
	label.font_size = 40
	label.position = Vector3(0.4, y + STOREY_M - 0.3, 0.2)
	_rooms_root.add_child(label)


func _add_stairs() -> void:
	for i: int in 6:
		var step := MeshInstance3D.new()
		step.name = "Stair%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.8, 0.15, 0.45)
		step.mesh = box
		step.position = Vector3(0.5, 0.25 + i * (STOREY_M / 6.0), 3.2 - i * 0.4)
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
	node.position = Vector3((cell.x + size.x * 0.5) * CELL_M, floor_idx * STOREY_M, (cell.y + size.y * 0.5) * CELL_M)
	node.add_to_group(&"house_piece")
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	var wall_piece: bool = str(row.get("surface", "floor")) == "wall"
	box.size = Vector3(size.x * CELL_M * 0.9, 0.5 if wall_piece else 0.8, size.y * CELL_M * 0.9)
	mesh.mesh = box
	mesh.position = Vector3(0, 1.4 if wall_piece else 0.4, -size.y * CELL_M * 0.4 if wall_piece else 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = KIND_COLORS.get(str(row.get("kind", "furniture")), Color(0.6, 0.6, 0.6))
	if str(row.get("kind", "")) == "light":
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.7
	mesh.material_override = mat
	node.add_child(mesh)
	var label := Label3D.new()
	label.text = str(row.get("name", entry["piece"]))
	var extra: Dictionary = entry.get("extra", {})
	if extra.has("species"):
		label.text = "Fish trophy: %s, %s cm, %s kg, %d stars" % [extra["species"], extra.get("length_cm", 0), extra.get("weight_kg", 0), int(extra.get("stars", 0))]
	elif extra.has("dish"):
		label.text = "Dish: %s" % Cooking.dish_name(str(extra["dish"]))
	label.pixel_size = 0.003
	label.font_size = 32
	label.position = Vector3(0, 1.1, 0)
	node.add_child(label)
	_pieces_root.add_child(node)
