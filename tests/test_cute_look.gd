extends RefCounted

const CuteProps := preload("res://scripts/world/cute_props.gd")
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


## Slice 365: cute props keep the broken/repaired look, the seasonal paths and the gantry trims.
func test_cute_props_switch_on() -> String:
	var previous: String = GameSettings.path
	GameSettings.path = "user://test_cute_props_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings.set_cute_look(true)
	var problem: String = ""
	if CuteLook.model_path("res://assets/voxels/boulder_a_mossy.glb") != "res://assets/voxels_cute/boulder_a_mossy.glb":
		problem = "Mossy boulder has no cute model"
	var parent := Node3D.new()
	LiftBeacon.add_at(parent, Vector3.ZERO, false)
	var beacon := parent.get_node("LiftBeacon") as Node3D
	if not LiftBeacon.is_broken(beacon):
		problem = "Cute beacon added unrepaired does not look broken"
	LiftBeacon.set_repaired(beacon, true)
	if LiftBeacon.is_broken(beacon):
		problem = "Cute beacon still looks broken after repair"
	var post := MeshInstance3D.new()
	CuteProps.column(post, 4.0, 0.5, CuteProps.INK)
	var foot := post.get_child(0) as Node3D
	var gap: float = foot.position.y + 2.0
	post.scale.y = 1.5
	CuteProps.hold_trims(post, 4.0)
	CuteProps.hold_trims(post, 4.0)
	if not is_equal_approx((foot.position.y + 2.0) * 1.5, gap) or not is_equal_approx(foot.scale.y * 1.5, 1.0):
		problem = "Stretched gantry post stretches its foot"
	post.free()
	parent.free()
	GameSettings.set_cute_look(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return problem


func test_cute_farm_names() -> String:
	var previous := GameSettings.path
	GameSettings.path = "user://test_cute_farm_settings.cfg"
	GameSettings.reset()
	GameSettings.set_cute_look(true)
	var problem := ""
	var lamps := RoadLamps.new()
	lamps.build({})
	var head := lamps.find_child("Head", true, false) as MeshInstance3D
	if head == null or not head.mesh is SphereMesh or not RoadLamps.head_material(true).emission_enabled:
		problem = "Cute road lamp lost its glowing Head"
	lamps.free()
	var signs := ExitSignposts.new()
	signs.build({})
	if signs.get_child_count() == 0:
		problem = "Cute farm has no exit signs"
	for post: Node in signs.get_children():
		if not post.has_node("Board/Text") or not post.has_node("Arrow"):
			problem = "Cute exit post lost Board/Text or Arrow"
	signs.free()
	var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var world := farm.get_node("WorldView/WorldViewport/World")
	farm.call("_build_mine_gate")
	CuteProps.tunnel(world.get_node("TunnelMouth"))
	CuteProps.cal_pad(world.get_node("TunnelPad"), true)
	CuteProps.cal_pad(world.get_node("FieldCalPad"), false)
	for path: String in ["MineGate/Leaves", "MineGatePad", "TunnelMouth/Back", "TunnelPad/Shape", "FieldCalPad/Shape"]:
		if not world.has_node(path):
			problem = "Cute farm lost " + path
	farm.free()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return problem


func test_cute_lantern_normals_and_rebuild() -> String:
	var previous := GameSettings.path
	GameSettings.path = "user://test_cute_lantern_settings.cfg"
	GameSettings.reset()
	GameSettings.set_cute_look(true)
	var problem := ""
	var lamps := RoadLamps.new()
	lamps.build({})
	var first: int = lamps.find_children("Head", "MeshInstance3D", true, false).size()
	var head := lamps.find_child("Head", true, false) as MeshInstance3D
	var pole := head.get_parent().get_child(0) as MeshInstance3D
	var arrays: Array = pole.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in points.size():
		var radial := Vector3(points[i].x, 0, points[i].z)
		if radial.length() > 0.01 and normals[i].dot(radial.normalized()) < -0.01:
			problem = "Cute lantern normal points into the pole"
	if head.material_override == null:
		problem = "Cute lamp Head has no material after refresh"
	lamps.build({})
	var again: int = 0
	for found: Node in lamps.find_children("Head", "MeshInstance3D", true, false):
		if not found.is_queued_for_deletion():
			again += 1
	if first == 0 or again != first:
		problem = "Rebuilding cute lamps changed the Head count"
	lamps.free()
	GameSettings.set_cute_look(false)
	var plain := RoadLamps.new()
	plain.build({})
	var box := plain.find_child("Head", true, false) as MeshInstance3D
	if box == null or not box.mesh is BoxMesh:
		problem = "Switch-off road lamp head is not the box"
	plain.free()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return problem


func test_colony_entrance() -> String:
	var previous := GameSettings.path
	GameSettings.path = "user://test_cute_hab.cfg"
	GameSettings.set_cute_look(false)
	var plain := ColonyRuin.build_entrance()
	GameSettings.set_cute_look(true)
	var cute := ColonyRuin.build_entrance()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	var problem := ""
	if plain.has_node("ColonyHab") or not cute.has_node("ColonyHab"):
		problem = "Colony habitat did not follow the cute switch"
	elif _hab_layout(plain) != _hab_layout(cute):
		problem = "Cute habitat changed collision or label"
	plain.free()
	cute.free()
	return problem


func _hab_layout(entrance: Node3D) -> Array:
	var body := entrance.get_node("OutcropBody") as StaticBody3D
	var layout := [entrance.transform, body.transform, body.collision_layer, body.collision_mask]
	for shape: CollisionShape3D in entrance.find_children("*", "CollisionShape3D", true, false):
		layout.append([shape.get_parent() == body, shape.transform, (shape.shape as BoxShape3D).size, shape.disabled])
	for label: Label3D in entrance.find_children("*", "Label3D", true, false):
		layout.append([label.text, label.transform, label.modulate])
	return layout
