class_name NanaHome
extends Node3D
## Nana Bea by the ship (slice 462), once she is out of the cave: on her feet, knitting, with
## her folding chair, a basket of wool and a cup beside her. She looks round at whoever is
## nearest. Sizes and tints are [PLACEHOLDER].

const SIZE := Vector3(0.7, 1.4, 0.7)
const CHAIR_BACK: float = 0.95

var nana: NpcFigure
var _piece: Node3D
var _solid: StaticBody3D
var _look_at: Variant = null
var _look_left_s: float = 0.0


static func build() -> NanaHome:
	var root := NanaHome.new()
	root.name = "NanaHome"
	root.add_child(preload("res://scripts/world/nana_rover.gd").new())
	root._piece = QuillShip._piece(root, "Nana", EchoCase.NANA_AT, QuillShip.FACE_VIEW_DEG)
	root.nana = NpcFigure.make(EchoCase.NANA)
	root.nana.knit()
	root._piece.add_child(root.nana)
	root._solid = ClaimPatch.solid(root._piece, SIZE)
	root._solid.collision_layer = 0
	var by: Node3D = QuillShip._piece(root, "NanaChair", EchoCase.NANA_AT + Vector2(-1.15, 0.1), QuillShip.FACE_VIEW_DEG)
	_chair(by)
	_basket(by, Vector3(-0.75, 0, -0.35))
	CuteLook.add_blob_shadow(root._piece, Vector2(0.6, 0.6))
	CuteLook.add_blob_shadow(by, Vector2(0.7, 0.6))
	return root


## Her folding chair, with her cup on it. She'll sit when the row is done.
static func _chair(piece: Node3D) -> void:
	for side: float in [-0.28, 0.28]:
		QuillShip._block(piece, Vector3(0.05, 0.75, 0.05), Vector3(side, 0.28, 0), NanaWorld.WOOD, Vector3(38, 0, 0))
		QuillShip._block(piece, Vector3(0.05, 0.75, 0.05), Vector3(side, 0.28, 0), NanaWorld.WOOD, Vector3(-38, 0, 0))
		QuillShip._block(piece, Vector3(0.05, 0.6, 0.05), Vector3(side, 0.76, 0.28), NanaWorld.WOOD, Vector3(8, 0, 0))
	QuillShip._block(piece, Vector3(0.6, 0.06, 0.52), Vector3(0, 0.52, 0), NanaWorld.WOOL_GOLD)
	QuillShip._block(piece, Vector3(0.6, 0.3, 0.05), Vector3(0, CHAIR_BACK, 0.31), NanaWorld.WOOL_GOLD, Vector3(8, 0, 0))
	QuillShip._round(piece, 0.08, 0.12, Vector3(0.05, 0.61, -0.05), QuillShip.PAPER)
	QuillShip._round(piece, 0.065, 0.02, Vector3(0.05, 0.665, -0.05), NanaWorld.TEA)


static func _basket(piece: Node3D, at: Vector3) -> void:
	QuillShip._round(piece, 0.3, 0.3, at + Vector3.UP * 0.15, NanaWorld.WOOD)
	var balls: Array[Color] = [NanaWorld.WOOL, NanaWorld.WOOL_GREEN, NanaWorld.WOOL_GOLD]
	for index: int in balls.size():
		var spot := Vector3(0.13, 0.36, 0).rotated(Vector3.UP, index * TAU / 3.0)
		piece.add_child(TunnelLook.part(TunnelLook.sphere(0.15), at + spot, TunnelLook.flat_mat(balls[index])))


func _ready() -> void:
	GameState.npc_moods_changed.connect(_mood)
	GameState.second_changed.connect(refresh)
	_mood()
	refresh()


func _mood() -> void:
	nana.set_mood(NpcTalk.mood_of(EchoCase.NANA))


func refresh() -> void:
	visible = EchoCase.by_ship(GameState.second_state)
	if not visible:
		_solid.collision_layer = 0


func _process(delta: float) -> void:
	if not visible:
		return
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		_look_left_s = ClaimPatch.LOOK_EVERY_S
		_look_at = ClaimPatch.nearest_player(EchoCase.NANA_AT)
	ClaimPatch.turn_to(_piece, _look_at, delta)


## She is solid once nobody is standing where she has just turned up.
func _physics_process(_delta: float) -> void:
	if visible and _solid.collision_layer == 0 and QuillShip.is_clear(_solid):
		_solid.collision_layer = 1
