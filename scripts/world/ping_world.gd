class_name PingWorld
extends Node3D
## What Three Rings puts on the ground (slice 455): the ping set's case by the ship, the posts
## where players put them, a flag on the spot marked on the map, and Nana Bea's pod once
## somebody has found it. The pod's place comes from `found` and from nowhere else, so until
## then there is no pod in the world to come across. Nothing here is solid and no ground is
## kept for it. Sizes and tints are [PLACEHOLDER].

const FACE_VIEW_DEG: float = QuillShip.FACE_VIEW_DEG
const POST_VOXEL_M: float = 0.075
const CASE_VOXEL_M: float = 0.062
const FLAG_VOXEL_M: float = 0.085
const POD_VOXEL_M: float = 0.088
const WOOD := Color("#b08d62")
const FELT := Color("#6b5b4a")
const PLUM := Color("#7b5a86")
const SILVER := Color("#c9ced9")
const PEWTER := Color("#a3a9b8")
const LAMP := Color("#fff0d0")

var _case: Node3D
var _posts: Array[Node3D] = []
var _flag: Node3D
var _pod: Node3D


static func build() -> PingWorld:
	var root := PingWorld.new()
	root.name = "PingWorld"
	root._case = _thing(root, "Case", PingCase.CASE_AT, "ping_case", CASE_VOXEL_M, _plain_case, 1.7)
	for i: int in PingCase.POSTS:
		var post: Node3D = _thing(root, "Post%d" % (i + 1), Vector2.ZERO, "ping_post", POST_VOXEL_M, _plain_post, 1.0)
		post.add_child(TunnelLook.label(PingCase.line("map_post") % SP811.integer(i + 1), Vector3.UP * 2.3, QuillShip.HULL))
		root._posts.append(post)
	root._flag = _thing(root, "Flag", Vector2.ZERO, "ping_flag", FLAG_VOXEL_M, _plain_flag, 0.7)
	root._flag.add_child(TunnelLook.label(PingCase.line("map_flag"), Vector3.UP * 2.7, QuillShip.HULL))
	root._pod = _thing(root, "Pod", Vector2.ZERO, "supply_pod", POD_VOXEL_M, _plain_pod, 3.4)
	root._pod.add_child(TunnelLook.label(PingCase.line("map_pod"), Vector3.UP * 3.3, QuillShip.HULL))
	# She left the light on. She said she would be back.
	var lamp := OmniLight3D.new()
	lamp.name = "DoorLamp"
	lamp.position = Vector3(-0.1, 1.5, -1.7)
	lamp.light_color = LAMP
	lamp.omni_range = 4.0
	lamp.light_energy = 0.8
	root._pod.add_child(lamp)
	return root


static func _thing(root: Node3D, node_name: String, at: Vector2, file: String, voxel_m: float, plain: Callable, shadow_m: float) -> Node3D:
	var piece: Node3D = QuillShip._piece(root, node_name, at, FACE_VIEW_DEG)
	if QuillShip._model(piece, file, voxel_m) == null:
		plain.call(piece)
	if CuteLook.enabled():
		CuteLook.add_blob_shadow(piece, Vector2(shadow_m, shadow_m))
	return piece


static func _plain_case(piece: Node3D) -> void:
	QuillShip._block(piece, Vector3(1.3, 0.4, 0.74), Vector3(0, 0.2, 0), QuillShip.SAGE)
	QuillShip._block(piece, Vector3(1.16, 0.04, 0.62), Vector3(0, 0.41, 0), FELT)
	QuillShip._block(piece, Vector3(1.3, 0.7, 0.1), Vector3(0, 0.7, 0.42), QuillShip.SAGE, Vector3(12, 0, 0))
	QuillShip._block(piece, Vector3(0.42, 0.36, 0.03), Vector3(-0.22, 0.72, 0.35), QuillShip.PAPER, Vector3(12, 0, 4))
	for i: int in PingCase.POSTS:
		var x: float = -0.43 + i * 0.285
		QuillShip._block(piece, Vector3(0.2, 0.14, 0.24), Vector3(x, 0.48, 0.12), QuillShip.HULL)
		QuillShip._round(piece, 0.12, 0.06, Vector3(x, 0.45, -0.16), QuillShip.HULL_SHADE)


static func _plain_post(piece: Node3D) -> void:
	for i: int in 3:
		var out := Vector3(cos(deg_to_rad(90.0 + i * 120.0)), 0.0, sin(deg_to_rad(90.0 + i * 120.0)))
		var leg: MeshInstance3D = QuillShip._block(piece, Vector3(0.08, 0.5, 0.08), out * 0.2 + Vector3.UP * 0.24, WOOD)
		leg.basis = Basis(Vector3(out.z, 0.0, -out.x), -0.6)
	QuillShip._round(piece, 0.045, 0.95, Vector3(0, 0.85, 0), QuillShip.STEEL)
	QuillShip._block(piece, Vector3(0.5, 0.42, 0.3), Vector3(0, 0.74, -0.03), QuillShip.HULL)
	QuillShip._round(piece, 0.15, 0.04, Vector3(0, 0.76, -0.2), QuillShip.PAPER, Vector3(90, 0, 0))
	QuillShip._block(piece, Vector3(0.03, 0.13, 0.03), Vector3(0.03, 0.79, -0.23), QuillShip.ROSE, Vector3(0, 0, -35))
	QuillShip._round(piece, 0.34, 0.07, Vector3(0, 1.4, -0.06), QuillShip.HULL_SHADE, Vector3(-62, 0, 0))
	QuillShip._round(piece, 0.3, 0.09, Vector3(0, 1.41, -0.07), QuillShip.PAPER, Vector3(-62, 0, 0))
	QuillShip._round(piece, 0.05, 0.3, Vector3(0, 1.48, -0.2), QuillShip.ROSE, Vector3(-62, 0, 0))


static func _plain_flag(piece: Node3D) -> void:
	QuillShip._block(piece, Vector3(0.08, 2.1, 0.08), Vector3(0, 1.05, 0), WOOD)
	QuillShip._block(piece, Vector3(0.75, 0.5, 0.05), Vector3(0.4, 1.78, 0), PLUM)
	QuillShip._round(piece, 0.13, 0.08, Vector3(0.36, 1.78, 0), QuillShip.PAPER, Vector3(90, 0, 0))


static func _plain_pod(piece: Node3D) -> void:
	# A drum with stepped ends reads as round without a ball.
	for step: Array in [[1.25, 1.1], [1.1, 1.65], [0.8, 2.05], [0.45, 2.25]]:
		QuillShip._round(piece, step[0], step[1], Vector3(0, 1.1, 0.25), SILVER, Vector3(3, 0, -6))
	QuillShip._round(piece, 1.28, 0.1, Vector3(0, 1.1, 0.25), PEWTER, Vector3(3, 0, -6))
	QuillShip._block(piece, Vector3(0.4, 0.3, 0.1), Vector3(0.62, 1.4, -0.8), PEWTER, Vector3(0, -30, 20))
	QuillShip._round(piece, 0.72, 0.3, Vector3(-0.1, 1.0, -0.98), QuillShip.BRASS, Vector3(90, 0, 0))
	QuillShip._round(piece, 0.62, 0.34, Vector3(-0.1, 1.0, -0.99), QuillShip.DARK, Vector3(90, 0, 0))
	QuillShip._round(piece, 0.7, 0.12, Vector3(1.15, 1.0, -1.42), SILVER, Vector3(90, -54, 0))
	QuillShip._block(piece, Vector3(0.5, 0.6, 0.04), Vector3(1.09, 1.05, -1.5), QuillShip.PAPER, Vector3(0, -54, 4))
	for i: int in 3:
		QuillShip._block(piece, Vector3(0.36, 0.04, 0.05), Vector3(1.08, 1.2 - i * 0.13, -1.51), QuillShip.COAT, Vector3(0, -54, 4))
	QuillShip._block(piece, Vector3(0.05, 0.6, 0.05), Vector3(0.3, 2.45, 0.3), QuillShip.STEEL, Vector3(0, 0, -20))
	# The teapot on its crate, in its cosy, in its cable.
	var tea := Vector3(-0.72, 0.0, -1.54)
	QuillShip._block(piece, Vector3(0.9, 0.42, 0.72), tea + Vector3.UP * 0.21, WOOD)
	QuillShip._round(piece, 0.3, 0.4, tea + Vector3.UP * 0.62, QuillShip.ROSE)
	QuillShip._round(piece, 0.31, 0.1, tea + Vector3.UP * 0.7, PLUM)
	QuillShip._round(piece, 0.32, 0.03, tea + Vector3.UP * 0.55, QuillShip.COAT)
	QuillShip._round(piece, 0.32, 0.03, tea + Vector3.UP * 0.62, QuillShip.COAT)
	QuillShip._round(piece, 0.1, 0.12, tea + Vector3.UP * 0.87, PLUM)
	QuillShip._block(piece, Vector3(0.28, 0.09, 0.09), tea + Vector3(-0.4, 0.68, 0), QuillShip.PAPER, Vector3(0, 0, -40))
	QuillShip._block(piece, Vector3(0.12, 0.24, 0.06), tea + Vector3(0.37, 0.62, 0), QuillShip.PAPER)


func _ready() -> void:
	GameState.second_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var open: bool = PingCase.open(GameState)
	var state: Dictionary = PingCase.of(GameState.second_state)
	var out: bool = PingCase.looking(GameState)
	_case.visible = open
	for i: int in _posts.size():
		_put(_posts[i], state.posts[i] if out and i < (state.posts as Array).size() else [])
	_put(_flag, state.mark if out else [])
	_put(_pod, state.found if open else [])


static func _put(piece: Node3D, spot: Array) -> void:
	piece.visible = spot.size() >= 2
	if piece.visible:
		piece.position = ClaimPatch.ground(PingCase._at(spot))
