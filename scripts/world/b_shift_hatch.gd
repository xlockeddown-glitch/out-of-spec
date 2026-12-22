class_name BShiftHatch
extends Node3D
## The way down to B Shift (slice 420): a basalt outcrop with an old pipe and a round hatch.
## Its ground is kept free on every farm. It shows once Odalys has called, and the hatch
## stands open from the moment somebody knocks back. Everything comes from
## GameState.sticks_state, so guests, late joiners and loads see the same. Spots and looks
## are [PLACEHOLDER].

const DIG_REFUSAL: String = "This ground is kept clear around an old hatch."
const FACE_VIEW_DEG: float = ClaimPatch.FACE_VIEW_DEG
const ROCK_AT := Vector2(82.3, -29.7)
const PIPE_AT := Vector2(86.0, -29.2)
const ROCK_SIZE := Vector3(3.2, 1.7, 1.6)
const PIPE_SIZE := Vector3(0.9, 1.3, 0.6)
const LID_SHUT_DEG: float = 0.0
const LID_OPEN_DEG: float = 105.0
const BASALT := Color("#5b5560")
const BASALT_LIGHT := Color("#77707b")
const STEEL := Color("#8fa0a6")
const YELLOW := Color("#e6b34a")
const DARK := Color("#241f26")
const GLOW := Color("#ffca81")

var _called: Node3D  # Shown from Odalys's call on.
var _open: Node3D  # Only once the hatch is open: the lit shaft and the ladder.
var _lid: Node3D
var _label: Label3D
## Physics frames before the first look for a rover: a farm that has just opened can't feel one yet.
const SETTLE_FRAMES: int = 5
var _settling: int = SETTLE_FRAMES
## Solids waiting for a rover or player to leave before they turn on.
var _waiting: Array[StaticBody3D] = []
var _solids: Dictionary[StaticBody3D, Node3D] = {}


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(SticksCase.CENTER, SticksCase.FOOTPRINT)


## The hatch's ground and the bridge's (slice 421): both are kept clear from the first day.
static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"BShiftHatch": footprint(), "ColdBridge": SticksBridge.footprint()}


static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return footprint().grow(grow).has_point(at) or SticksBridge.footprint().grow(grow).has_point(at)


static func on_footprint(cell: Vector2i) -> bool:
	var ground := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
	return ground.intersects(footprint()) or ground.intersects(SticksBridge.footprint())


## The whole site, with every solid on (LayoutSweep reads it so). In the tree it then shows
## only what the farm's state has.
static func build() -> BShiftHatch:
	var root := BShiftHatch.new()
	root.name = "BShiftHatch"
	root._called = root._group("Called")
	root._open = root._group("Open")
	var rock: Node3D = root._piece(root._called, "Outcrop", ROCK_AT, FACE_VIEW_DEG)
	root._outcrop(rock)
	root._solid(root._called, rock, ROCK_SIZE)
	var pipe: Node3D = root._piece(root._called, "KnockingPipe", PIPE_AT, FACE_VIEW_DEG)
	root._pipe(pipe)
	root._solid(root._called, pipe, PIPE_SIZE)
	root._hatch(root._piece(root._called, "Hatch", SticksCase.HATCH_AT, FACE_VIEW_DEG))
	root._shaft(root._piece(root._open, "Shaft", SticksCase.HATCH_AT, FACE_VIEW_DEG))
	root._label = TunnelLook.label("", ClaimPatch.ground(ROCK_AT) + Vector3.UP * 3.4, LavaHubProps.CYAN)
	root._called.add_child(root._label)
	return root


func _group(node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	add_child(node)
	return node


static func _piece(parent: Node3D, node_name: String, at: Vector2, bearing: float) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = ClaimPatch.ground(at)
	piece.rotation.y = ClaimPatch.yaw_for(bearing)
	parent.add_child(piece)
	return piece


func _solid(group: Node3D, piece: Node3D, size: Vector3) -> void:
	var body: StaticBody3D = ClaimPatch.solid(piece, size)
	body.collision_layer = 0  # refresh() asks for it and _physics_process() turns it on.
	_solids[body] = group


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


static func _round(parent: Node3D, radius: float, height: float, at: Vector3, tint: Color) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.cylinder(radius, height), at, TunnelLook.flat_mat(tint))
	parent.add_child(part)
	return part


## Basalt breaks into columns, so the outcrop is a row of them at odd heights.
func _outcrop(rock: Node3D) -> void:
	const TALL: Array[float] = [0.7, 1.2, 1.7, 1.45, 1.0, 0.55]
	for i: int in TALL.size():
		var x: float = -1.35 + i * 0.54
		_block(rock, Vector3(0.6, TALL[i] + 0.4, 0.75), Vector3(x, TALL[i] * 0.5 - 0.2, 0.35), BASALT if i % 2 == 0 else BASALT_LIGHT, Vector3(0, i * 7 - 16, 0))
		_block(rock, Vector3(0.56, TALL[i] * 0.55 + 0.4, 0.6), Vector3(x + 0.12, TALL[i] * 0.27 - 0.2, -0.4), BASALT_LIGHT if i % 2 == 0 else BASALT, Vector3(0, 12 - i * 6, 0))


## An upright pipe with a bent top and a bright band where it has been knocked on.
func _pipe(pipe: Node3D) -> void:
	_round(pipe, 0.3, 0.2, Vector3(0, 0.05, 0), DARK)
	_round(pipe, 0.17, 1.3, Vector3(0, 0.6, 0), STEEL)
	_round(pipe, 0.2, 0.14, Vector3(0, 0.75, 0), YELLOW)
	_block(pipe, Vector3(0.34, 0.34, 0.55), Vector3(0, 1.22, -0.12), STEEL)
	_block(pipe, Vector3(0.24, 0.24, 0.04), Vector3(0, 1.22, -0.41), DARK).name = "Mouth"


func _hatch(hatch: Node3D) -> void:
	_round(hatch, 1.0, 0.3, Vector3(0, 0.05, 0), STEEL).name = "Rim"
	_round(hatch, 0.82, 0.04, Vector3(0, 0.19, 0), DARK).name = "Hole"
	_lid = Node3D.new()
	_lid.name = "Lid"
	_lid.position = Vector3(0, 0.24, 0.85)  # The hinge, on the side away from the camera.
	hatch.add_child(_lid)
	_round(_lid, 0.85, 0.1, Vector3(0, 0, -0.85), YELLOW)
	_block(_lid, Vector3(0.7, 0.08, 0.12), Vector3(0, 0.08, -1.2), DARK).name = "Handle"
	var letter: Label3D = ClaimPatch.label(SticksCase.line("sign_hatch"), 96, 0.008)
	letter.name = "Letter"
	letter.position = Vector3(0, 0.07, -0.72)
	letter.rotation_degrees = Vector3(-90, 180, 0)
	_lid.add_child(letter)


## Warm light in the hole, and the top of the ladder.
func _shaft(shaft: Node3D) -> void:
	shaft.add_child(TunnelLook.part(TunnelLook.cylinder(0.72, 0.03), Vector3(0, 0.225, 0), TunnelLook.glow_mat(GLOW, 0.9)))
	for side: float in [-0.24, 0.24]:
		_block(shaft, Vector3(0.07, 0.9, 0.07), Vector3(side, 0.55, 0.5), STEEL)
	for rung: int in 3:
		_block(shaft, Vector3(0.5, 0.05, 0.06), Vector3(0, 0.35 + rung * 0.27, 0.5), STEEL)


func _ready() -> void:
	GameState.sticks_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func refresh() -> void:
	_called.visible = GameState.sticks_stage != ""
	_open.visible = _called.visible and SticksCase.is_open(GameState)
	_label.text = SticksCase.line("map_label_open" if _open.visible else "map_label")
	_lid.rotation_degrees.x = LID_OPEN_DEG if _open.visible else LID_SHUT_DEG
	_waiting.clear()
	for body: StaticBody3D in _solids:
		var on: bool = _solids[body].visible
		if not on:
			body.collision_layer = 0
		elif body.collision_layer == 0:
			_waiting.append(body)
	set_physics_process(_settling > 0 or not _waiting.is_empty())


## A solid turns on once no rover or player is inside it, so the rock can't trap anyone.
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
