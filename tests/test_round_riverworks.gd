extends RefCounted
## Measure imported faces, including the transforms that put them on the farm.
const FRESH_MODELS_EACH_TEST := true
const OLD := "res://assets/voxels/"
const CUTE := "res://assets/voxels_cute/"
const MODELS: Array[String] = [
	"farm_fuel_pump", "farm_fuel_tank", "bram_fuel_stand", "bram_bench", "buying_meter",
]


func _faces(root: Node3D, part: String = "*") -> PackedVector3Array:
	var faces := PackedVector3Array()
	for node: Node in root.find_children(part, "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		faces.append_array((root.global_transform.affine_inverse() * mesh.global_transform) * mesh.mesh.get_faces())
	return faces


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for v: Vector3 in points:
		box = box.expand(v)
	return box


func test_cute_files_keep_their_feet_and_fit() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	for file: String in MODELS:
		var path: String = OLD + file + ".glb"
		var chosen: String = CuteLook.model_path(path)
		if chosen != CUTE + file + ".glb":
			return "Old drawing for " + file
		var old := (load(path) as PackedScene).instantiate() as Node3D
		var model := (load(chosen) as PackedScene).instantiate() as Node3D
		tree.root.add_child(old)
		tree.root.add_child(model)
		var original: AABB = _bounds(_faces(old))
		var faces: PackedVector3Array = _faces(model)
		old.free()
		model.free()
		print("  %s %d triangles" % [file, faces.size() / 3])
		if faces.is_empty() or faces.size() > 15000:
			return "Triangle budget for " + file
		var box: AABB = _bounds(faces)
		if not box.position.is_equal_approx(original.position) or not box.end.is_equal_approx(original.end):
			return "%s moved from %s to %s" % [file, original, box]
	return ""


func _backed(root: Node3D, at: Vector3, direction: Vector3, part: String) -> bool:
	var surface := TriangleMesh.new()
	var faces: PackedVector3Array = _faces(root, part)
	if faces.is_empty():
		return false
	surface.create_from_faces(faces)
	return not surface.intersect_segment(at, at + direction * 0.045).is_empty()


func test_pump_readout_dial_and_hose() -> String:
	var station := FarmFuelStation.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(station)
	var pump := station.get_node("FarmFuelPump") as Node3D
	var readout := pump.get_node("MeterReadout") as Label3D
	var why: String = ""
	if not _backed(pump, readout.position, Vector3.FORWARD, "meter"):
		why = "Fuel digits off the window."
	elif not _backed(pump, Vector3(0, 0.928, 0.27), Vector3.FORWARD, "dial"):
		why = "Pump dial off its face."
	else:
		var hose: AABB = _bounds(_faces(pump, "hose"))
		for point: Vector3 in [Vector3(0.235, 0.95, -0.13), Vector3(0.275, 0.6, 0.13), Vector3(0.275, 0.21, 0)]:
			if not hose.grow(0.005).has_point(point):
				why = "Hose misses the coupling, nozzle or loop at %s." % point
	station.free()
	return why


func test_bram_labels_have_backing() -> String:
	var yard := BuyingMeter.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(yard)
	var why: String = ""
	for path: String in ["Bench/Plaque", "Bay/Meter/Name", "Bay/Meter/Big", "Bay/Meter/Small"]:
		var label := yard.get_node(path) as Label3D
		if not _backed(label.get_parent(), label.position, Vector3.BACK, "*"):
			why = "No backing for " + path
	yard.free()
	return why
