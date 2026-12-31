extends RefCounted
## Work in model units. The cut stones face +Z and stand on their bottom edges.

const MODELS := "res://assets/voxels_cute/%s.glb"
const PARTS := {
	"smith_forge": ["Needle", "Bellows", "Coals"],
	"smith_anvil": ["Hammer"],
	"hardness_tester": ["Needle", "Lever", "Handwheel", "ScrewTable"],
}
const TOOLS := ["smith_pickaxe", "smith_hoe", "smith_watering_can", "smith_lantern"]


func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func test_moving_parts() -> String:
	for model: String in PARTS:
		var scene := load(MODELS % model) as PackedScene
		if scene == null:
			return "Missing %s." % model
		var root := scene.instantiate()
		for part: String in PARTS[model]:
			var node := root.find_child(part, true, false) as MeshInstance3D
			if node == null or node.mesh == null or node.position.is_zero_approx():
				root.free()
				return "Check %s and its pivot on %s." % [part, model]
			if part == "Coals":
				var look := node.mesh.surface_get_material(0) as BaseMaterial3D
				if look == null or not look.emission_enabled or look.emission_texture == null:
					root.free()
					return "The coal bed lost its glow."
		root.free()
	return ""


func test_stones_fit_the_settings() -> String:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/smith_models.json"))
	var ids: Array = Gems.data().gems.keys()
	if ids.size() != 14:
		return "Expected fourteen cut stones."
	var widest := 0.0
	for id: String in ids:
		var scene := load(MODELS % ("gem_cut_" + id)) as PackedScene
		if scene == null:
			return "Missing cut stone for %s." % id
		var root := scene.instantiate()
		var body := root.find_child("body", true, false) as MeshInstance3D
		if body == null or not body.get_aabb().has_volume():
			root.free()
			return "Check the cut stone for %s." % id
		# Check the corners of step cuts against the round opening too.
		var center := body.get_aabb().get_center()
		for vertex: Vector3 in body.mesh.get_faces():
			widest = maxf(widest, 2.0 * Vector2(vertex.x - center.x, vertex.y - center.y).length())
		root.free()
	for tool: String in TOOLS:
		var scene := load(MODELS % tool) as PackedScene
		if scene == null or not layout.has(tool):
			return "Missing model or settings for %s." % tool
		var root := scene.instantiate()
		var body := root.find_child("body", true, false) as MeshInstance3D
		var bounds: AABB = body.transform * body.get_aabb() if body != null else AABB()
		root.free()
		var spec: Dictionary = layout[tool]
		if not bounds.has_point(_point(spec.setting)) or not bounds.has_point(_point(spec.grip)):
			return "Check the setting and grip on %s." % tool
		if spec.stone_scale <= 0 or widest * spec.stone_scale > spec.setting_width:
			return "A cut stone does not fit the setting on %s." % tool
	return ""
