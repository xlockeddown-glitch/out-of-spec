class_name CastArt
extends RefCounted
## The main cast's modelled bodies, one model a person: assets/voxels_cute/cast_<id>.glb.
## Somebody whose model is missing or cannot be read keeps the body NpcFigure builds.
##
## Every part is modelled in meters around the joint it turns on, and its node stands at that
## joint, measured from the ground between the feet, facing -Z. The parts:
##   torso, head, eyes, eyes_shut, arm_l, arm_r, leg_l, leg_r   (eyes_shut may be missing)
##   fore_l, fore_r, shin_l, shin_r   optional: an arm cut at the elbow, a leg cut at the knee.
##   <one of those>__<Name>: a thing that part carries, such as arm_r__PipeWrench. It becomes
##   a node called Name on the same joint, standing where the model puts it.
##   head_a, eyes_a, eyes_shut_a, head_b, ...: a model with a choice of heads; one is used.

const PATH: String = "res://assets/voxels_cute/cast_%s.glb"
const SIDES: Array[String] = ["l", "r"]
## What build() cannot do without.
const NEEDED: Array[String] = ["torso", "head", "arm_l", "arm_r", "leg_l", "leg_r"]
## A lower limb, the part it hangs from and its joint's name.
const CUTS: Array[Array] = [["fore_l", "arm_l", "ForeL"], ["fore_r", "arm_r", "ForeR"], ["shin_l", "leg_l", "ShinL"], ["shin_r", "leg_r", "ShinR"]]
const BLINK_EVERY_S: float = 4.1
const BLINK_S: float = 0.13
const HEADS: Array[String] = ["_a", "_b", "_c"]

## Id -> part name -> its mesh and its joint, read once from each model.
static var _parts: Dictionary[String, Dictionary] = {}


## False also when the model is there but cannot be read, so the caller builds its other body.
static func has(id: String, face: String = "a") -> bool:
	return ResourceLoader.exists(PATH % id) and _with_head(id, face).has_all(NEEDED)


## Hangs the parts on NpcFigure's joints and returns the hip's height in meters.
static func build(id: String, body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D], face: String = "a") -> float:
	var parts: Dictionary = _with_head(id, face)
	var hip: Vector3 = parts["torso"]["at"]
	upper.position = hip
	head.position = _at(parts, "head") - hip
	for i: int in 2:
		legs.append(_joint(body, "LegL" if i == 0 else "LegR", _at(parts, "leg_" + SIDES[i])))
		arms.append(_joint(upper, "ArmL" if i == 0 else "ArmR", _at(parts, "arm_" + SIDES[i]) - hip))
	var joints: Dictionary[String, Node3D] = {
		"torso": upper, "head": head, "eyes": head, "eyes_shut": head,
		"arm_l": arms[0], "arm_r": arms[1], "leg_l": legs[0], "leg_r": legs[1]}
	for cut: Array in CUTS:  # Slice 489: somebody who sits down needs elbows and knees.
		if parts.has(cut[0]):
			joints[cut[0]] = _joint(joints[cut[1]], cut[2], _at(parts, cut[0]) - _at(parts, cut[1]))
	for part_name: String in parts:
		var names: PackedStringArray = part_name.split("__")
		var part := MeshInstance3D.new()
		part.name = names[1] if names.size() > 1 else names[0].to_pascal_case()
		part.mesh = parts[part_name]["mesh"]
		part.position = parts[part_name]["at"] - _at(parts, "head" if names[0].begins_with("eyes") else names[0])
		joints[names[0]].add_child(part)
	blink(head, 0.0)
	return hip.y


## Something one of them brought along, as one piece with its feet at zero.
static func prop(id: String) -> Node3D:
	var out := Node3D.new()
	out.name = "Prop"
	var parts := _read(id)
	for part_name: String in parts:
		var part := MeshInstance3D.new()
		part.name = part_name.to_pascal_case()
		part.mesh = parts[part_name]["mesh"]
		part.position = parts[part_name]["at"]
		out.add_child(part)
	return out


static func box_of(piece: Node3D) -> AABB:
	var out := AABB()
	for part: MeshInstance3D in piece.find_children("*", "MeshInstance3D", false, false):
		var box := part.transform * part.mesh.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


## Opens or shuts the eyes for this moment of `time`.
static func blink(head: Node3D, time: float) -> void:
	var shut: MeshInstance3D = head.get_node_or_null("EyesShut")
	var eyes: MeshInstance3D = head.get_node_or_null("Eyes")
	if shut != null and eyes != null:
		shut.visible = fmod(time, BLINK_EVERY_S) > BLINK_EVERY_S - BLINK_S
		eyes.visible = not shut.visible


## Only the selected head and its eyes go on the joints.
static func _with_head(id: String, face: String) -> Dictionary:
	var parts: Dictionary = _read(id)
	if not parts.has("head_a"):
		return parts
	var out: Dictionary = {}
	for part_name: String in parts:
		if part_name.right(2) not in HEADS:
			out[part_name] = parts[part_name]
		elif part_name.ends_with("_" + face):
			out[part_name.left(-2)] = parts[part_name]
	return out


static func _at(parts: Dictionary, part_name: String) -> Vector3:
	return parts[part_name]["at"]


static func _joint(parent: Node3D, joint_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = joint_name
	node.position = at
	parent.add_child(node)
	return node


static func _read(id: String) -> Dictionary:
	if not _parts.has(id):
		var found: Dictionary = {}
		var scene := load(PATH % id) as PackedScene
		var model: Node = scene.instantiate() if scene != null else Node.new()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var piece := node as MeshInstance3D
			for surface: int in piece.mesh.get_surface_count():
				var finish := piece.mesh.surface_get_material(surface) as StandardMaterial3D
				if finish == null or (id == "umbra_member" and finish.resource_name == "poncho"):
					continue
				if (piece.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
					finish.vertex_color_use_as_albedo = true
					finish.vertex_color_is_srgb = true
				OperatorArt.edged(finish)
			found[String(piece.name)] = {"mesh": piece.mesh, "at": piece.position}
		model.free()
		_parts[id] = found
	return _parts[id]
