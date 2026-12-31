class_name SmithToolModel
extends Node3D
## Model units throughout. The caller chooses the pivot (center for display, grip for a hand).

const MODEL := "res://assets/voxels_cute/%s.glb"

var tool: Node3D
var stone: Node3D
var kind: String
var gem: String
var grip: Vector3
var setting: Vector3
var facing: Vector3
var bounds: AABB
var _seated_at: Vector3


static func carried_id(who: String) -> int:
	return GameState.gem_state.get(Smithing.KEY, {}).get(Smithing.CARRIED, {}).get(who, 0)


static func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func _bounds(model: Node3D) -> AABB:
	var body := model.find_child("body", true, false) as MeshInstance3D
	return body.transform * body.get_aabb()


func _init(tool_kind: String, stone_id: String) -> void:
	kind = tool_kind
	gem = stone_id
	var key := "smith_" + kind
	var spec: Dictionary = SmithStand.models[key]
	tool = (load(MODEL % key) as PackedScene).instantiate()
	add_child(tool)
	bounds = _bounds(tool)
	grip = _point(spec.grip)
	setting = _point(spec.setting)
	facing = _point(spec.facing)
	if gem != "":
		stone = (load(MODEL % ("gem_cut_" + gem)) as PackedScene).instantiate()
		tool.add_child(stone)
		stone.basis = Basis.looking_at(facing, Vector3.UP, true) * float(spec.stone_scale)
		_seated_at = setting - stone.basis * _bounds(stone).get_center()
		stone.position = _seated_at


func float_stone(distance: float) -> void:
	stone.position = _seated_at + facing * distance
