class_name BurrowEndProps
extends Node3D
## Burrow End's house and what stands in its room (slice 515b): BurrowEndProps.make("bench").
## The node it gives is the piece itself, its meshes straight under it. BurrowEndDoor and BurrowEndRoom name it, put
## it in its place, and add the words, the lights, the soil and the one solid. Pieces of the house have their front
## at -Z, as the house has. "house", "porch" and "shell" are drawn around the middle of the house or the room.
## Nothing here is part of the game's rules.

## Ground covered, in metres: from the west and north edge, how far east and south.
const SIZES: Dictionary[String, Rect2] = {
	"house": Rect2(-5, -8, 10, 16), "door": Rect2(-0.84, -0.30, 1.68, 0.42), "lamp": Rect2(-0.37, -0.37, 0.74, 0.74),
	"sign": Rect2(-1.8, -0.085, 3.6, 0.135),
	"bay": Rect2(-2, -2, 4, 4), "porch": Rect2(-13, -7, 7.1, 14), "red_lamp": Rect2(-3, -0.3, 3.3, 0.6),
	"bench": Rect2(-0.66, -2.7, 1.32, 5.4), "cards": Rect2(-2.55, -0.06, 5.1, 0.16), "stove": Rect2(-0.56, -0.52, 1.12, 1.04),
	"chair1": Rect2(-0.56, -0.56, 1.12, 1.12), "chair2": Rect2(-0.56, -0.56, 1.12, 1.12), "shell": Rect2(-13.24, -7.24, 26.48, 14.48),
}
## Lit parts. Every piece has a "body" too.
const PARTS: Dictionary[String, Array] = {"lamp": ["bulb"], "red_lamp": ["bulb"], "stove": ["fire"]}
const HOUSE_SIZE: Vector3 = BurrowEndDoor.HOUSE_SIZE

const MODELS: String = "res://assets/voxels_cute/"
static var folder: String = MODELS  # Tests point this somewhere else.

var id: String = ""
var parts: Dictionary[String, MeshInstance3D] = {}


## One piece, from its model. A file that is missing or broken gives a plain body instead.
static func make(prop_id: String) -> BurrowEndProps:
	var prop := BurrowEndProps.new()
	prop.id = prop_id
	prop.name = prop_id.to_pascal_case()
	if not prop._modelled():
		prop._plain()
	match prop_id:
		"lamp":
			prop.parts["bulb"].material_override = TunnelLook.flat_mat(BurrowEndDoor.LAMP_OUT)  # Until the door's refresh().
		"red_lamp":
			prop.parts["bulb"].material_override = TunnelLook.glow_mat(BurrowEndRoom.RED, 1.4)
		"stove":
			prop.parts["fire"].material_override = TunnelLook.glow_mat(BurrowEndRoom.WARM, 1.0)
	return prop


## True when the piece came from its model and not from the plain body.
func modelled() -> bool:
	return parts.has("body")


func _modelled() -> bool:
	# The room uses the same named parts as the house. A different model folder still
	# goes through the file loader, including its missing-file recovery.
	var body: ArrayMesh = BurrowEndArt.mesh(id) if folder == MODELS else null
	if body != null:
		_piece("body", body, Vector3.ZERO)
		for part: String in PARTS.get(id, []):
			_piece(part, BurrowEndArt.mesh(id, part), Vector3.ZERO)
		return true
	var path: String = folder + "burrow_%s.glb" % id
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null or not scene.can_instantiate():
		return false
	var model: Node = scene.instantiate()
	var found: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	var titles: Array = found.map(func(one: MeshInstance3D) -> String: return String(one.name) if one.mesh != null else "")
	# Only a whole model is used, so nothing of a broken one has to be taken away again.
	if "" in titles or not (["body"] + PARTS.get(id, [])).all(func(part: String) -> bool: return part in titles):
		model.free()
		return false
	for one: MeshInstance3D in found:
		for surface: int in one.mesh.get_surface_count():
			var finish: Material = one.mesh.surface_get_material(surface)
			if finish != null and finish.resource_name == "glass":
				one.mesh.surface_set_material(surface, BurrowEndDoor.pane_paint())
			elif finish != null and ElevatorFloorProps.FINISHES.has(finish.resource_name):
				one.mesh.surface_set_material(surface, ElevatorFloorProps._finish(finish.resource_name))
		_piece(String(one.name), one.mesh, one.position)
	model.free()
	return true


func _piece(part: String, mesh: Mesh, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.name = part.to_pascal_case()
	node.mesh = mesh
	node.position = at
	add_child(node)
	parts[part] = node


# --- What stands in for a model that cannot be read ----------------------------------------------

func _box(size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> void:
	add_child(TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint), turn_deg))


func _pane(size: Vector3, at: Vector3, turn_deg: Vector3 = Vector3.ZERO) -> void:
	add_child(TunnelLook.part(TunnelLook.box(size), at, BurrowEndDoor.pane_paint(), turn_deg))


func _plain() -> void:
	match id:
		"house":
			_plain_house()
		"door":
			_box(Vector3(1.5, 2.2, 0.14), Vector3(0, 1.1, -0.04), BurrowEndDoor.FRAME)
			_box(Vector3(1.2, 2.0, 0.14), Vector3(0, 1.0, -0.08), BurrowEndDoor.WOOD)
			_box(Vector3(0.1, 0.1, 0.12), Vector3(0.44, 1.0, -0.2), BurrowEndDoor.SAND)
		"lamp":
			_box(Vector3(0.1, 0.6, 0.1), Vector3(0, -0.45, 0), BurrowEndDoor.WOOD)
			_piece("bulb", TunnelLook.sphere(0.32), Vector3.ZERO)
		"sign":
			_box(Vector3(3.6, 0.7, 0.1), Vector3.ZERO, BurrowEndDoor.WOOD)
		"bay":
			_plain_bay()
		"porch":
			_plain_porch()
		"red_lamp":
			_piece("bulb", TunnelLook.sphere(0.18), Vector3.ZERO)
		"bench":
			_box(Vector3(1.3, 0.1, 5.4), Vector3(0, 0.86, 0), BurrowEndRoom.WOOD)
			for z: float in [-2.5, 2.5]:
				_box(Vector3(1.1, 0.82, 0.12), Vector3(0, 0.4, z), BurrowEndRoom.WOOD)
			for z: float in [-1.9, -1.3, -0.7]:
				add_child(TunnelLook.part(TunnelLook.cylinder(0.2, 0.34), Vector3(0.2, 1.08, z), TunnelLook.flat_mat(BurrowEndRoom.CLAY)))
			_box(Vector3(0.6, 0.5, 0.8), Vector3(0.1, 1.16, 1.3), BurrowEndRoom.FRAME)  # The bag of bark.
		"cards":
			for column: int in 5:
				for row: int in 2:
					if column != 2:
						_plain_card(Vector3((column - 2) * 1.05, 0.4 - row * 0.8, 0), Vector2(0.74, 0.54))
			_plain_card(Vector3.ZERO, Vector2(1.05, 0.8))
		"stove":
			_box(Vector3(0.9, 0.8, 0.8), Vector3(0, 0.5, 0), BurrowEndRoom.IRON)
			_piece("fire", TunnelLook.box(Vector3(0.44, 0.26, 0.04)), Vector3(0, 0.5, -0.41))
			add_child(TunnelLook.part(TunnelLook.cylinder(0.1, 1.9), Vector3(0.2, 1.8, 0.1), TunnelLook.flat_mat(BurrowEndRoom.IRON)))
		"chair1":
			_plain_chair(BurrowEndRoom.CLOTH[0])
		"chair2":
			_plain_chair(BurrowEndRoom.CLOTH[1])
		"shell":
			_box(Vector3(17.0, 0.02, 2.0), Vector3(3.5, 0.01, 0), BurrowEndRoom.WOOD.darkened(0.25))  # The middle walk.


## A low brick wall, glass above it, and a roof of slanted panes.
func _plain_house() -> void:
	var half: Vector2 = Vector2(HOUSE_SIZE.x, HOUSE_SIZE.z) * 0.5
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.24, 0.8, HOUSE_SIZE.z), Vector3(side * (half.x - 0.12), 0.4, 0), BurrowEndDoor.BRICK)
		_box(Vector3(HOUSE_SIZE.x, 0.8, 0.24), Vector3(0, 0.4, side * (half.y - 0.12)), BurrowEndDoor.BRICK)
		_pane(Vector3(0.06, 1.2, HOUSE_SIZE.z), Vector3(side * (half.x - 0.12), 1.4, 0))
		_pane(Vector3(HOUSE_SIZE.x, 1.2, 0.06), Vector3(0, 1.4, side * (half.y - 0.12)))
		_box(Vector3(0.16, 0.12, HOUSE_SIZE.z), Vector3(side * (half.x - 0.12), 2.02, 0), BurrowEndDoor.FRAME)
		_box(Vector3(HOUSE_SIZE.x, 0.12, 0.16), Vector3(0, 2.02, side * (half.y - 0.12)), BurrowEndDoor.FRAME)
		# The roof rises 1.1 m from the wall to the ridge.
		var slant: float = rad_to_deg(atan2(1.1, half.x))
		var length: float = Vector2(half.x, 1.1).length()
		_pane(Vector3(length, 0.06, HOUSE_SIZE.z), Vector3(side * half.x * 0.5, 2.6, 0), Vector3(0, 0, -side * slant))
		for i: int in 5:
			var z: float = lerpf(-half.y + 0.12, half.y - 0.12, i / 4.0)
			_box(Vector3(length, 0.12, 0.12), Vector3(side * half.x * 0.5, 2.62, z), BurrowEndDoor.FRAME, Vector3(0, 0, -side * slant))
			_box(Vector3(0.12, 1.3, 0.12), Vector3(side * (half.x - 0.12), 1.4, z), BurrowEndDoor.FRAME)
	_box(Vector3(0.2, 0.16, HOUSE_SIZE.z + 0.1), Vector3(0, 3.16, 0), BurrowEndDoor.FRAME)


## Its rail is towards -Z.
func _plain_bay() -> void:
	var wide: float = BurrowEndRoom.BAY_M - 0.1
	var high: float = BurrowEndRoom.GLASS_M
	for turn: float in [-1.0, 1.0]:
		_pane(Vector3(wide, high, 0.05), Vector3(0, high * 0.5, turn * wide * 0.5))
		_pane(Vector3(0.05, high, wide), Vector3(turn * wide * 0.5, high * 0.5, 0))
	_box(Vector3(wide, 0.05, 0.09), Vector3(0, high, -wide * 0.5), BurrowEndRoom.FRAME)


func _plain_porch() -> void:
	var high: float = BurrowEndRoom.AIRLOCK_M
	_box(Vector3(0.1, 2.1, 1.4), Vector3(BurrowEndRoom.LEFT_X + 0.05, 1.05, 0), BurrowEndRoom.WOOD)
	_box(Vector3(4.4, 1.3, 0.1), Vector3(-10, 1.7, BurrowEndRoom.BACK_Z + 0.05), BurrowEndRoom.DARK)
	for side: float in [-1.0, 1.0]:
		var length: float = BurrowEndRoom.ROOM.y * 0.5 - 1.0
		var middle: float = side * (1.0 + length * 0.5)
		_pane(Vector3(0.08, high, length), Vector3(BurrowEndRoom.AIRLOCK_X, high * 0.5, middle))
		_box(Vector3(0.14, 0.1, length), Vector3(BurrowEndRoom.AIRLOCK_X, high, middle), BurrowEndRoom.FRAME)
		_box(Vector3(0.16, high, 0.16), Vector3(BurrowEndRoom.AIRLOCK_X, high * 0.5, side), BurrowEndRoom.FRAME)


func _plain_card(at: Vector3, size: Vector2) -> void:
	_box(Vector3(size.x, size.y, 0.06), at, BurrowEndRoom.WOOD)
	_box(Vector3(size.x - 0.12, size.y - 0.12, 0.03), at + Vector3(0, 0, 0.03), BurrowEndRoom.CREAM)


func _plain_chair(tint: Color) -> void:
	_box(Vector3(0.9, 0.36, 0.9), Vector3(0, 0.3, 0), tint)
	_box(Vector3(0.9, 0.9, 0.16), Vector3(0, 0.75, 0.4), tint)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.14, 0.5, 0.9), Vector3(side * 0.44, 0.5, 0), BurrowEndRoom.WOOD)
