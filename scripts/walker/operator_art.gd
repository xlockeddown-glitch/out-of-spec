class_name OperatorArt
extends RefCounted
## The rounded field tech's modeled parts: the body in one model and the fitted wear in another.
## Players wear the pack, its gauge and the meter from here, and the bedrolls that belong to their
## clothes. The body itself is only for people who are not players (StrangerFigure). Every part is modeled in meters around the joint it
## turns on, and its node stands at that joint, measured from the ground between the feet.

const BODY: String = "res://assets/voxels_cute/remote_operator.glb"
const WEAR: String = "res://assets/voxels_cute/operator_wear.glb"
const SIDES: Array[String] = ["_l", "_r"]
## The light edge, and how much of the material's own color it takes. [PLACEHOLDER]
const EDGE: float = 0.55
const EDGE_TINT: float = 0.25

## Part name -> its mesh and its joint, read once from the models.
static var _parts: Dictionary[String, Dictionary] = {}


static func has(part_name: String) -> bool:
	return _all().has(part_name)


## The joint of a part, in meters from the ground between the feet.
static func at(part_name: String) -> Vector3:
	return _all()[part_name]["at"]


## A new instance of a part, standing at its joint less `from`, the joint it hangs on.
static func made(part_name: String, from: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name.to_pascal_case()
	part.mesh = _all()[part_name]["mesh"]
	part.position = at(part_name) - from
	return part


## Gives `material` a light edge, so that the operator stands out from the ground.
static func edged(material: StandardMaterial3D) -> StandardMaterial3D:
	material.rim_enabled = true
	material.rim = EDGE
	material.rim_tint = EDGE_TINT
	return material


static func _all() -> Dictionary[String, Dictionary]:
	if _parts.is_empty():
		for path: String in [BODY, WEAR]:
			var model: Node = (load(path) as PackedScene).instantiate()
			for node: Node in model.find_children("*", "MeshInstance3D", true, false):
				var piece := node as MeshInstance3D
				for surface: int in piece.mesh.get_surface_count():
					edged(piece.mesh.surface_get_material(surface) as StandardMaterial3D)
				_parts[String(piece.name)] = { "mesh": piece.mesh, "at": piece.position }
			model.free()
	return _parts
