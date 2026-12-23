class_name TadahArt
extends RefCounted
## Reads a modelled creature of Ta-Dah for the cute look: part name -> its mesh and the joint it
## turns on, in meters. A missing, damaged or incomplete model gives nothing at all, so the caller
## draws its plain body instead of half of one.

## Path -> part name -> {"mesh", "at"}, read once from each model. Everyone gets the same one, so it is
## read-only.
static var _read: Dictionary[String, Dictionary] = {}


static func parts(path: String, needed: Array[String]) -> Dictionary:
	if not CuteLook.enabled() or not ResourceLoader.exists(path):
		return {}
	if not _read.has(path):
		_read[path] = _open(load(path) as PackedScene)
	return _read[path] if _read[path].has_all(needed) else {}


static func hang(found: Dictionary, part_name: String, parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = part_name.to_pascal_case()
	piece.mesh = found[part_name]["mesh"]
	piece.position = at
	parent.add_child(piece)
	return piece


static func _open(scene: PackedScene) -> Dictionary:
	var found: Dictionary = {}
	var model: Node = scene.instantiate() if scene != null else null
	if model == null:
		return found
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null:
			continue
		for surface: int in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if finish != null:
				finish.vertex_color_use_as_albedo = true
				finish.vertex_color_is_srgb = true
				OperatorArt.edged(finish)
		found[String(piece.name)] = {"mesh": piece.mesh, "at": piece.position}
		found[String(piece.name)].make_read_only()
	model.free()
	found.make_read_only()
	return found
