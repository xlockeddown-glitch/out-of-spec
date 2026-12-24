class_name SidePeople
extends RefCounted
## Slice 621: Edda Fairweather, Tallulah Pym and the photograph of Winifred.

const IDS: Array[String] = ["edda", "tallulah"]
## [PLACEHOLDER] The stand-in frame when the photograph's model is missing.
const FRAME_M := Vector3(0.32, 0.34, 0.03)
const FRAME_TINT := Color("#904729")
const PICTURE_TINT := Color("#b5d1cf")

static var photo_path: String = "res://assets/voxels_cute/prop_winifred_photo.glb"  # Tests point this somewhere else.


## Winifred's photograph: its origin is on the shelf under it, and the picture faces -Z.
static func photo() -> Node3D:
	var out := Node3D.new()
	out.name = "WinifredPhoto"
	var scene: PackedScene = load(photo_path) as PackedScene if ResourceLoader.exists(photo_path) else null
	if scene == null or not scene.can_instantiate():
		_frame(out)
		return out
	var model: Node = scene.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var read: MeshInstance3D = node as MeshInstance3D
		if read.mesh == null:
			continue
		for surface: int in read.mesh.get_surface_count():
			var finish: StandardMaterial3D = read.mesh.surface_get_material(surface) as StandardMaterial3D
			if finish == null:
				continue
			if (read.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
				finish.vertex_color_use_as_albedo = true
				finish.vertex_color_is_srgb = true
			OperatorArt.edged(finish)
		var piece := MeshInstance3D.new()
		piece.name = String(read.name).to_pascal_case()
		piece.mesh = read.mesh
		piece.position = read.position
		out.add_child(piece)
	model.free()
	if out.get_child_count() == 0:
		_frame(out)
	return out


static func _frame(into: Node3D) -> void:
	var middle: Vector3 = Vector3.UP * FRAME_M.y * 0.5
	_box(into, "Frame", FRAME_M, middle, FRAME_TINT)
	_box(into, "Picture", Vector3(FRAME_M.x - 0.06, FRAME_M.y - 0.06, 0.01), middle + Vector3.FORWARD * FRAME_M.z * 0.5, PICTURE_TINT)


static func _box(into: Node3D, called: String, size: Vector3, at: Vector3, tint: Color) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.9
	var shape := BoxMesh.new()
	shape.size = size
	shape.material = paint
	var piece := MeshInstance3D.new()
	piece.name = called
	piece.mesh = shape
	piece.position = at
	into.add_child(piece)
