class_name QuietHouseDoor
extends Node3D
## The Quiet House from outside (slice 422): a low round-backed house set into the ground, with
## a round door and a warm light. Its ground is kept free on every farm. It shows once the
## invitation has come, and the door is never locked. Everything comes from GameState, so
## guests, late joiners and loads see the same. Spots and looks are [PLACEHOLDER].

const DIG_REFUSAL: String = "This ground is kept clear around the Quiet House."
const FACE_VIEW_DEG: float = ClaimPatch.FACE_VIEW_DEG
const HOUSE_AT := QuietCase.CENTER + Vector2(-1.2, -1.2)
const HOUSE_SIZE := Vector3(5.2, 2.6, 2.6)
const PLASTER := Color("#f3dccb")
const ROSE := Color("#d98f86")
const SAGE := Color("#8fae93")
const WOOD := Color("#935435")
const STEP := Color("#b9a79c")
const DARK := Color("#3a2a33")
const GLOW := Color("#ffca81")
const GREEN := Color("#86e0a0")

var _site: Node3D  # Shown from the invitation on.
var _small_sign: Label3D  # The ending changes what it says.
var _windows: Array[MeshInstance3D] = []  # And how they glow.
## Physics frames before the first look for a rover: a farm that has just opened can't feel one yet.
const SETTLE_FRAMES: int = 5
var _settling: int = SETTLE_FRAMES
## Solids waiting for a rover or player to leave before they turn on.
var _waiting: Array[StaticBody3D] = []
var _solids: Array[StaticBody3D] = []


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(QuietCase.CENTER, QuietCase.FOOTPRINT)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"QuietHouseDoor": footprint()}


static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return footprint().grow(grow).has_point(at)


static func on_footprint(cell: Vector2i) -> bool:
	return Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M).intersects(footprint())


## The whole site, with its solid on (LayoutSweep reads it so). In the tree it then shows only
## what the farm's state has.
static func build() -> QuietHouseDoor:
	var root := QuietHouseDoor.new()
	root.name = "QuietHouseDoor"
	root._site = Node3D.new()
	root._site.name = "Invited"
	root.add_child(root._site)
	var house: Node3D = _piece(root._site, "House", HOUSE_AT, FACE_VIEW_DEG)
	root._house(house)
	root._solid(house, HOUSE_SIZE)
	var label: Label3D = TunnelLook.label(QuietCase.line("map_label"), ClaimPatch.ground(HOUSE_AT) + Vector3.UP * 4.2, LavaHubProps.CYAN)
	root._site.add_child(label)
	return root


static func _piece(parent: Node3D, node_name: String, at: Vector2, bearing: float) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = ClaimPatch.ground(at)
	piece.rotation.y = ClaimPatch.yaw_for(bearing)
	parent.add_child(piece)
	return piece


func _solid(piece: Node3D, size: Vector3) -> void:
	var body: StaticBody3D = ClaimPatch.solid(piece, size)
	body.collision_layer = 0  # refresh() asks for it and _physics_process() turns it on.
	_solids.append(body)


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


static func _round(parent: Node3D, radius: float, height: float, at: Vector3, tint: Color) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.cylinder(radius, height), at, TunnelLook.flat_mat(tint))
	parent.add_child(part)
	return part


## The front is towards -Z. Three rounded steps of plaster make the roof.
func _house(house: Node3D) -> void:
	_block(house, Vector3(5.2, 2.0, 2.6), Vector3(0, 0.8, 0), PLASTER)
	_block(house, Vector3(4.6, 0.4, 2.3), Vector3(0, 2.0, 0.05), ROSE)
	_block(house, Vector3(3.6, 0.36, 1.9), Vector3(0, 2.36, 0.1), ROSE)
	_block(house, Vector3(2.2, 0.3, 1.3), Vector3(0, 2.66, 0.15), ROSE)
	_round(house, 0.16, 0.7, Vector3(1.4, 2.8, 0.5), STEP)
	# The round door, its frame, and the light in it.
	const LYING := Vector3(90, 0, 0)
	for ring: Array in [[1.02, 0.16, -1.32, STEP], [0.86, 0.16, -1.36, WOOD]]:
		_round(house, ring[0], ring[1], Vector3(0, 0.86, ring[2]), ring[3]).rotation_degrees = LYING
	house.add_child(TunnelLook.part(TunnelLook.cylinder(0.34, 0.06), Vector3(0, 1.12, -1.46), TunnelLook.glow_mat(GLOW, 1.2), LYING))
	_block(house, Vector3(0.1, 0.1, 0.12), Vector3(0.56, 0.8, -1.48), GLOW).name = "Knob"
	_block(house, Vector3(1.9, 0.14, 0.8), Vector3(0, 0.0, -1.75), STEP).name = "Step"
	for side: float in [-1.0, 1.0]:
		var window: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.66, 0.6, 0.06)), Vector3(side * 1.78, 1.05, -1.33), TunnelLook.glow_mat(GLOW, 0.7))
		house.add_child(window)
		_windows.append(window)
		_block(house, Vector3(0.86, 0.1, 0.16), Vector3(side * 1.78, 0.7, -1.36), WOOD)
		_plant(house, Vector3(side * 1.45, 0.0, -1.7))
	# One small green lamp, and the sign.
	house.add_child(TunnelLook.part(TunnelLook.sphere(0.09), Vector3(1.12, 1.72, -1.36), TunnelLook.glow_mat(GREEN, 1.4)))
	_block(house, Vector3(3.5, 0.62, 0.1), Vector3(0, 2.3, -1.3), WOOD).name = "Board"
	for row: Array in [["sign_door", 64, 2.4], ["sign_door_small", 34, 2.12]]:
		var letters: Label3D = ClaimPatch.label(QuietCase.line(row[0]), row[1], 0.005)
		letters.position = Vector3(0, row[2], -1.37)
		letters.rotation.y = PI
		house.add_child(letters)
		_small_sign = letters  # The last row is the small one.


func _plant(house: Node3D, at: Vector3) -> void:
	_round(house, 0.24, 0.42, at + Vector3.UP * 0.18, WOOD)
	for leaf: Array in [[0.0, 0.62, 0.3], [0.14, 0.86, 0.2], [-0.12, 0.8, 0.18]]:
		house.add_child(TunnelLook.part(TunnelLook.sphere(leaf[2]), at + Vector3(leaf[0], leaf[1], 0), TunnelLook.flat_mat(SAGE)))


func _ready() -> void:
	GameState.quiet_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func refresh() -> void:
	_site.visible = GameState.quiet_stage != ""
	var ending: String = GameState.beds_plan if BedsCase.is_given(GameState.quiet_state) else ""
	_small_sign.text = PlayerText.glue(QuietCase.line("sign_door_small") if ending == "" else BedsCase.line("sign_door_small_" + ending))
	for window: MeshInstance3D in _windows:
		window.material_override = TunnelLook.glow_mat(GLOW, { "one": 0.35, "two": 1.0 }.get(ending, 0.7))
	_waiting.clear()
	for body: StaticBody3D in _solids:
		if not _site.visible:
			body.collision_layer = 0
		elif body.collision_layer == 0:
			_waiting.append(body)
	set_physics_process(_settling > 0 or not _waiting.is_empty())


## A solid turns on once no rover or player is inside it, so the house can't trap anyone.
func _physics_process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		return
	for body: StaticBody3D in _waiting.duplicate():
		if _is_clear(body):
			body.collision_layer = 1
			_waiting.erase(body)
	set_physics_process(not _waiting.is_empty())


func _is_clear(body: StaticBody3D) -> bool:
	var shape: CollisionShape3D = body.get_child(0)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.transform = shape.global_transform
	ask.exclude = [body.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
		if not hit["collider"] is StaticBody3D:
			return false
	return true
