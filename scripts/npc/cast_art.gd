class_name CastArt
extends RefCounted
## The main cast's modelled bodies for the cute look, one model a person: assets/voxels_cute/
## cast_<id>.glb. Somebody without a model yet keeps the body NpcFigure builds.
##
## Every part is modelled in meters around the joint it turns on, and its node stands at that
## joint, measured from the ground between the feet, facing -Z. The parts:
##   torso, head, eyes, eyes_shut, arm_l, arm_r, leg_l, leg_r   (eyes_shut may be missing)
##   fore_l, fore_r, shin_l, shin_r   optional: an arm cut at the elbow, a leg cut at the knee.
##   <one of those>__<Name>: a thing that part carries, such as arm_r__PipeWrench. It becomes
##   a node called Name on the same joint, standing where the model puts it.

const PATH: String = "res://assets/voxels_cute/cast_%s.glb"
const SIDES: Array[String] = ["l", "r"]
## What build() cannot do without.
const NEEDED: Array[String] = ["torso", "head", "arm_l", "arm_r", "leg_l", "leg_r"]
## A lower limb, the part it hangs from and its joint's name.
const CUTS: Array[Array] = [["fore_l", "arm_l", "ForeL"], ["fore_r", "arm_r", "ForeR"], ["shin_l", "leg_l", "ShinL"], ["shin_r", "leg_r", "ShinR"]]
const BLINK_EVERY_S: float = 4.1
const BLINK_S: float = 0.13

## Id -> part name -> its mesh and its joint, read once from each model.
static var _parts: Dictionary[String, Dictionary] = {}


## False also when the model is there but cannot be read, so the caller builds its other body.
static func has(id: String) -> bool:
	return CuteLook.enabled() and ResourceLoader.exists(PATH % id) and _read(id).has_all(NEEDED)


## Hangs the parts on NpcFigure's joints and returns the hip's height in meters.
static func build(id: String, body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D], chosen_head: String = "", tint: Color = Color.TRANSPARENT) -> float:
	var parts: Dictionary = _read(id)
	if id == "umbra_member" and chosen_head != "":
		var filtered: Dictionary = {}
		for part_name: String in parts:
			if not part_name.begins_with("head_") and not part_name.begins_with("eyes_") and not part_name.begins_with("eyes_shut_"):
				filtered[part_name] = parts[part_name]
		for part_name: String in ["head", "eyes", "eyes_shut"]:
			filtered[part_name] = parts[part_name + "_" + chosen_head]
		parts = filtered
		parts["_chosen_head"] = chosen_head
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
		if part_name == "_chosen_head":
			continue
		var names: PackedStringArray = part_name.split("__")
		var part := MeshInstance3D.new()
		part.name = names[1] if names.size() > 1 else names[0].to_pascal_case()
		part.mesh = parts[part_name]["mesh"]
		if id == "umbra_member" and tint != Color.TRANSPARENT:
			for surface: int in part.mesh.get_surface_count():
				var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
				if names[0] not in ["head", "eyes", "eyes_shut"] and source != null and source.resource_name == "poncho":
					part.set_surface_override_material(surface, _tint(source, tint))
		var anchor: String = "head_" + String(parts["_chosen_head"]) if id == "umbra_member" and names[0] in ["head", "eyes", "eyes_shut"] else "head" if names[0].begins_with("eyes") else names[0]
		part.position = parts[part_name]["at"] - _at(parts, anchor)
		joints[names[0]].add_child(part)
	blink(head, 0.0)
	return hip.y


## Opens or shuts the eyes for this moment of `time`.
static func blink(head: Node3D, time: float, offset: float = 0.0) -> void:
	var shut: MeshInstance3D = head.get_node_or_null("EyesShut")
	var eyes: MeshInstance3D = head.get_node_or_null("Eyes")
	if shut != null and eyes != null:
		shut.visible = fmod(time + offset, BLINK_EVERY_S) > BLINK_EVERY_S - BLINK_S
		eyes.visible = not shut.visible


static func apply_umbra_member(figure: NpcFigure, chosen_head: String, tint: Color, index: int) -> void:
	if not figure._modelled:
		return
	figure._head.set_meta("umbra_blink_offset", float(index) * UmbraPeople.BLINK_OFFSET_S)
	figure._head.set_meta("umbra_index", index)
	figure._head.set_meta("umbra_head", chosen_head)
	figure._head.set_meta("umbra_tint", tint)
	figure._time = float(index) * UmbraPeople.BLINK_OFFSET_S
	blink(figure._head, figure._time, float(index) * UmbraPeople.BLINK_OFFSET_S)
	figure.scale = Vector3.ONE * (0.98 + float(index % 5) * 0.01)
	for arm_index: int in 2:
		figure._arms[arm_index].rotation.z = float(index % 3 - 1 if arm_index == 0 else (index + 1) % 3 - 1) * 0.035
	for mesh_node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if source != null and source.resource_name == "poncho":
				mesh.set_surface_override_material(surface, _tint(source, tint))


static var _tints: Dictionary[Color, StandardMaterial3D] = {}
static var _poncho_source: StandardMaterial3D


static func _tint(source: StandardMaterial3D, color: Color) -> StandardMaterial3D:
	if _poncho_source == null:
		_poncho_source = source
	if not _tints.has(color):
		var material := _poncho_source.duplicate() as StandardMaterial3D
		material.resource_name = "UmbraPoncho_%s" % color.to_html(false)
		material.albedo_color = color
		_tints[color] = material
	return _tints[color]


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
				if finish == null:
					continue
				if (piece.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
					finish.vertex_color_use_as_albedo = true
					finish.vertex_color_is_srgb = true
				OperatorArt.edged(finish)
			found[String(piece.name)] = {"mesh": piece.mesh, "at": piece.position}
		model.free()
		_parts[id] = found
	return _parts[id]
