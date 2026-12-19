extends RefCounted
## The prototype is local-only and defaults to the shipped look.


func test_default_off() -> String:
	var previous: String = GameSettings.path
	GameSettings.path = "user://test_cute_look_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var problem: String = ""
	if GameSettings.cute_look() or CuteLook.enabled():
		problem = "Cute look should default to off"
	var path: String = "res://assets/voxels/tractor.glb"
	if CuteLook.model_path(path) != path:
		problem = "Disabled model lookup changed the shipped path"
	var camera := Camera3D.new()
	CuteLook.install(camera)
	if camera.get_child_count() != 0:
		problem = "Disabled install added a camera child"
	camera.free()
	GameSettings.set_cute_look(true)
	GameSettings.reset()
	if not GameSettings.cute_look() or not CuteLook.enabled():
		problem = "Cute look did not persist across reset"
	var missing: String = "res://assets/voxels/test_cute_missing.glb"
	if CuteLook.model_path(missing) != missing:
		problem = "Missing variant must fall back to the original path"
	var alternate: String = "res://assets/voxels_cute/tractor.glb"
	if ResourceLoader.exists(alternate) and CuteLook.model_path(path) != alternate:
		problem = "Existing cute model was not selected"
	GameSettings.set_cute_look(false)
	if CuteLook.enabled():
		problem = "Cute look did not turn off"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return problem


## Slice 360: the nature placers load through CuteLook, and a zone prop's cached mesh follows the toggle.
func test_nature_placers_swap() -> String:
	for script_path: String in ["env_dressing", "hill_dressing", "farm_grid", "zone_scatter", "big_scatter",
			"belt_hub", "belt_claim", "ore_fissure", "tunnel_rock", "landmark_dressing"]:
		var script := load("res://scripts/world/%s.gd" % script_path) as GDScript
		if script == null or not script.source_code.contains("CuteLook.model_path("):
			return "%s does not load through CuteLook.model_path" % script_path
	var previous: String = GameSettings.path
	GameSettings.path = "user://test_cute_look_nature.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	ZoneScatter.reset()
	var problem: String = ""
	var shipped: String = "res://assets/voxels/polar_ice_spire.glb"
	var cute: String = "res://assets/voxels_cute/polar_ice_spire.glb"
	var off_mesh: Mesh = ZoneScatter._model_mesh(&"polar_ice_spire", shipped)
	if CuteLook.model_path(shipped) != shipped or ZoneScatter._model_sources.get(&"polar_ice_spire", "") != shipped:
		problem = "Cute look off still swapped the zone prop"
	GameSettings.set_cute_look(true)
	if ResourceLoader.exists(cute):
		if CuteLook.model_path(shipped) != cute:
			problem = "Cute nature model was not selected"
		var on_mesh: Mesh = ZoneScatter._model_mesh(&"polar_ice_spire", shipped)
		if ZoneScatter._model_sources.get(&"polar_ice_spire", "") != cute or (off_mesh != null and on_mesh == off_mesh):
			problem = "Zone prop cache reused the shipped mesh after turning the cute look on"
	GameSettings.set_cute_look(false)
	ZoneScatter.reset()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return problem


func test_box_mesh() -> String:
	var size := Vector3(0.5, 0.4, 0.3)
	var mesh: Mesh = CuteLook.box_mesh(size)
	if mesh == null or mesh.get_surface_count() == 0 or mesh.surface_get_array_len(0) <= 0:
		return "Bevelled box has no vertices"
	if mesh != CuteLook.box_mesh(size):
		return "Bevelled box was not cached"
	if not mesh.get_aabb().size.is_equal_approx(size):
		return "Bevelled box changed the requested dimensions"
	return ""


func test_ground_shader() -> String:
	var shader := load("res://assets/shaders/ground.gdshader") as Shader
	if shader == null or not shader.code.contains("uniform vec4 base = vec4(0.6, 0.6, 0.6, 1.0);"):
		return "Ground shader base changed"
	for uniform: Dictionary in shader.get_shader_uniform_list():
		if uniform.name == "cute_amount":
			return ""
	return "Ground shader lacks cute_amount"


func test_post_shader() -> String:
	var shader := load("res://assets/shaders/cute_post.gdshader") as Shader
	if shader == null:
		return "Cute post shader did not load"
	var names: Array[String] = []
	for uniform: Dictionary in shader.get_shader_uniform_list():
		names.append(String(uniform.name))
	for name: String in ["tilt_shift", "outline", "toon"]:
		if not names.has(name):
			return "Cute post shader lacks %s" % name
	return ""
