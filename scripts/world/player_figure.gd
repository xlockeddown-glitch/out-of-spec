class_name PlayerFigure
extends Node3D
## A player who hangs from the trapeze by their boots, or lies on the plank (slice 1035). It wears what the
## player wears, and CatchStage or CircusOpening says where it is. Nobody walks with it.
## Its origin is between the soles.

## How far the body hangs back from the ropes, and how far forward the arms reach, so that the palms come
## out on the line of the ropes.
const LEAN_RAD: float = 0.21
const REACH_RAD: float = 0.61

var model := WalkerModel.new()
var _worn: String = ""


func _init() -> void:
	name = "PlayerFigure"
	add_child(model)
	model._shadow.visible = false
	visible = false


## Otherwise the walker's own movement puts the arms of somebody who stands back at their sides. A script
## with _process starts again when it gets ready, so this can't be done any earlier.
func _ready() -> void:
	model.set_process(false)


func dress(player_id: String) -> void:
	if player_id == _worn:
		return
	_worn = player_id
	model.dress_suit(player_id)
	model.set_name_tag("")


## Hangs from `bar` with the ropes at `angle`, facing the flyers.
func hang(bar: Vector3, angle: float) -> void:
	_arms(PI - REACH_RAD)
	model._pack.visible = true
	model.pose_head(Vector3(0.25, 0, 0))
	transform = Transform3D(Basis(Vector3.BACK, angle + PI + LEAN_RAD) * Basis(Vector3.UP, -PI * 0.5), bar)


## Lies face up with the soles at `soles` and the head toward +x. The pack would be under the back.
func lie(soles: Vector3) -> void:
	_arms(PI * 0.96)
	model._pack.visible = false
	model.pose_head(Vector3.ZERO)
	transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), soles)


func _arms(up: float) -> void:
	for side: int in 2:
		model.pose_arm(side, up, 0.06, 0.0, 0.0)


## The middle of a palm, seen from whoever holds this figure.
func palm(i: int) -> Vector3:
	return transform * (model.global_transform.affine_inverse() * model._hands[i].global_position)
