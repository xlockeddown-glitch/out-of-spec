extends RefCounted
## The display and the loose stones share model units and a +Z front.


func _bounds(model: String) -> AABB:
	var path: String = "res://assets/voxels_cute/%s.glb" % model
	var scene := load(path) as PackedScene
	if scene == null:
		return AABB()
	var root := scene.instantiate()
	var body := root.find_child("body", true, false) as MeshInstance3D
	var box: AABB = body.transform * body.get_aabb() if body != null else AABB()
	root.free()
	return box


func test_cut_stones_fit_their_cushions() -> String:
	var cabinet := _bounds("gem_case")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gem_case.json"))
	var slots: Array = layout.slots
	var ids: Array = Gems.data().gems.keys()
	if slots.size() != ids.size():
		return "Expected one cushion for each gem."
	var seen: Array[Vector3] = []
	for i: int in ids.size():
		var stone := _bounds("gem_cut_" + ids[i])
		if not stone.has_volume():
			return "Missing cut stone for %s." % ids[i]
		var at := Vector3(slots[i][0], slots[i][1], slots[i][2])
		stone.position += at
		if at in seen or not cabinet.has_point(at) or not cabinet.encloses(stone):
			return "Check the cushion for %s." % ids[i]
		seen.append(at)
	return ""
