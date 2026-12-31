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


func test_cushions_stand_in_two_rows_of_seven() -> String:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gem_case.json"))
	var slots: Array = layout.slots
	if slots.size() != 14:
		return "Expected 14 cushions, got %d." % slots.size()
	if slots[0][1] <= slots[7][1]:
		return "The first seven cushions should be on the upper shelf."
	for i: int in slots.size():
		if slots[i][1] != slots[i - i % 7][1]:
			return "Cushion %d is not level with its shelf." % i
		if i % 7 > 0 and slots[i][0] <= slots[i - 1][0]:
			return "Cushion %d should be right of the one before it." % i
	return ""


func test_gems_and_the_lining_keep_their_glow() -> String:
	var problems: Array[String] = []
	var models: Array[String] = ["gem_case"]
	for id: String in Gems.data().gems:
		models.append("gem_cut_" + id)
	for model: String in models:
		var root := (load("res://assets/voxels_cute/%s.glb" % model) as PackedScene).instantiate()
		var body := root.find_child("body", true, false) as MeshInstance3D
		var glowing: int = 0
		for i: int in body.mesh.get_surface_count():
			var look := body.mesh.surface_get_material(i) as BaseMaterial3D
			if look != null and look.albedo_texture != null and look.emission_enabled and look.emission_texture != null:
				glowing += 1
			elif model != "gem_case":
				problems.append("%s surface %d has lost a texture." % [model, i])
		if glowing == 0:
			problems.append("%s has no glowing surface." % model)
		root.free()
	return "\n".join(problems)
