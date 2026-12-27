class_name RobotArt
extends RefCounted
## Modelled bodies for the farm's robots, and for the heap of robot parts found underground:
## assets/voxels_cute/robot_<id>.glb. Without its model, a robot or the heap keeps its boxes.
##
## The parts of a model, in meters from the ground between its feet, facing -Z:
##   robot__Body   the panels that take the player's paint;   robot__Frame  its own colors;
##   robot__Lamp   the status lamp;   robot__Badge  a name badge, on the fourth only;
##   eyes, eyes_shut.
## Each becomes one node named after the part (Lamp is the stand's Led), and every robot of a
## kind shares its meshes.

const HUMID_PATH := "res://assets/voxels_cute/md2p_humidity_generator.glb"
const PATH: String = "res://assets/voxels_cute/robot_%s.glb"
## By number: one waters, one minds the silk, one measures, and the fourth may one day be Sora-7.
const KINDS: Array[String] = ["water", "spool", "gauge", "clerk"]
const SIGNER: int = 3
const PARTS: String = "parts"
## What a robot can't do without. One that lacks any of these keeps its old build.
const NEEDED: Array[String] = ["robot__Body", "robot__Frame", "robot__Lamp", "eyes"]

## Id -> part name -> mesh, read once from each model.
static var _parts: Dictionary[String, Dictionary] = {}


## This model is there to draw. Without it the boxes stay.
static func available(id: String) -> bool:
	return not _read(id).is_empty()


## There to draw, with every part a robot needs.
static func complete(id: String) -> bool:
	return _read(id).has_all(NEEDED)


## The model for robot `robot_id` ("TR-1"). Whoever carries the badge has the clerk's body.
static func kind_of(robot_id: String, signs: bool) -> String:
	if signs:
		return KINDS[SIGNER]
	return KINDS[posmod(robot_id.get_slice("-", 1).to_int() - 1, KINDS.size())]


## Hangs a robot's parts on `unit`, turned to face +Z as the stand's robots do.
static func build(unit: Node3D, kind: String, paint: Color, lamp: Color, signs: bool) -> void:
	var parts: Dictionary = _read(kind)
	for part_name: String in parts:
		if part_name == "robot__Badge" and not signs:
			continue
		var piece: MeshInstance3D = _hang(unit, part_name, parts[part_name])
		if part_name == "robot__Body":
			piece.material_override = _tinted(piece.mesh, paint)
		elif part_name == "robot__Lamp":
			piece.name = "Led"
			piece.material_override = _tinted(piece.mesh, lamp)
	blink(unit, 0.0)


## A robot that comes as one whole model, such as the painter in The Maybe: its finishes set and
## its eyes open. False, with nothing changed, when it lacks a part a robot needs.
static func dress(model: Node3D, paint: Color, lamp: Color) -> bool:
	var pieces: Dictionary = {}
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		pieces[String(node.name)] = node
	if not pieces.has_all(NEEDED):
		return false
	for piece: MeshInstance3D in pieces.values():
		_set_finishes(piece.mesh)
	pieces["robot__Body"].material_override = _tinted(pieces["robot__Body"].mesh, paint)
	pieces["robot__Lamp"].material_override = _tinted(pieces["robot__Lamp"].mesh, lamp)
	pieces["eyes"].name = "Eyes"
	if pieces.has("eyes_shut"):
		pieces["eyes_shut"].name = "EyesShut"
	blink(pieces["eyes"].get_parent(), 0.0)
	return true


## Opens or shuts a robot's eyes for this moment of `time`.
static func blink(unit: Node3D, time: float) -> void:
	var shut := unit.get_node_or_null("EyesShut") as MeshInstance3D
	if shut == null:
		return
	shut.visible = fmod(time, CastArt.BLINK_EVERY_S) > CastArt.BLINK_EVERY_S - CastArt.BLINK_S
	(unit.get_node("Eyes") as MeshInstance3D).visible = not shut.visible


## The heap of robot parts, for a find underground.
static func add_parts(node: Node3D) -> void:
	var parts: Dictionary = _read(PARTS)
	for part_name: String in parts:
		if part_name != "eyes_shut":
			_hang(node, part_name, parts[part_name])


static func _hang(parent: Node3D, part_name: String, mesh: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = part_name.trim_prefix("robot__").to_pascal_case()
	piece.mesh = mesh
	piece.rotation.y = PI
	parent.add_child(piece)
	return piece


static func _tinted(mesh: Mesh, tint: Color) -> StandardMaterial3D:
	var material := mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	material.albedo_color = tint
	return material


## A model's parts, or none when its file is missing or can't be read.
static func _read(id: String) -> Dictionary:
	if not _parts.has(id):
		var path: String = HUMID_PATH if id == "humid" else PATH % id
		var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scene == null:
			return {}
		var found: Dictionary = {}
		var model: Node = scene.instantiate()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var piece := node as MeshInstance3D
			_set_finishes(piece.mesh)
			found[String(piece.name)] = piece.mesh
		model.free()
		_parts[id] = found
	return _parts[id]


static func _set_finishes(mesh: Mesh) -> void:
	for surface: int in mesh.get_surface_count():
		var finish := mesh.surface_get_material(surface) as StandardMaterial3D
		if (mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
			finish.vertex_color_use_as_albedo = true
			finish.vertex_color_is_srgb = true
		OperatorArt.edged(finish)
		if finish.resource_name == "glow":
			# Lit glass keeps its own color; the shared glow would wash it to white.
			finish.emission_enabled = false
			finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
