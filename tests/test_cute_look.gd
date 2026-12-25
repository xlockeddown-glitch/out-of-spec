extends RefCounted

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const CuteProps := preload("res://scripts/world/cute_props.gd")
## The look is local to each PC; test_look_setting.gd covers the default and the menu switch.


func test_model_paths_follow_the_look() -> String:
	var previous: int = CuteLook._forced
	CuteLook._forced = 1
	var problem: String = ""
	var path: String = "res://assets/voxels/tractor.glb"
	var missing: String = "res://assets/voxels/test_cute_missing.glb"
	if CuteLook.model_path(missing) != missing:
		problem = "Missing variant must fall back to the original path"
	var alternate: String = "res://assets/voxels_cute/tractor.glb"
	if not ResourceLoader.exists(alternate) or CuteLook.model_path(path) != alternate:
		problem = "Existing cute model was not selected"
	var camera := Camera3D.new()
	for again: int in 3:
		CuteLook.install(camera)
		if camera.get_child_count() != 1 or not camera.has_node("CutePost"):
			problem = "Install %d left %d camera children, not one CutePost" % [again + 1, camera.get_child_count()]
	camera.free()
	CuteLook._forced = previous
	return problem


## Slice 360: the nature placers load through CuteLook, and a zone prop's stale cached mesh is replaced.
func test_nature_placers_swap() -> String:
	for script_path: String in ["env_dressing", "hill_dressing", "farm_grid", "zone_scatter", "big_scatter",
			"belt_hub", "belt_claim", "ore_fissure", "tunnel_rock", "landmark_dressing"]:
		var script := load("res://scripts/world/%s.gd" % script_path) as GDScript
		if script == null or not script.source_code.contains("CuteLook.model_path("):
			return "%s does not load through CuteLook.model_path" % script_path
	var previous: int = CuteLook._forced
	CuteLook._forced = 1
	ZoneScatter.reset()
	var problem: String = ""
	var kind: StringName = &"polar_ice_spire"
	var shipped: String = "res://assets/voxels/polar_ice_spire.glb"
	var cute: String = "res://assets/voxels_cute/polar_ice_spire.glb"
	# The prop's own mesh, and where it sits in its model.
	var model: Node = (load(cute) as PackedScene).instantiate()
	var part := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh: Mesh = part.mesh
	var offset: Transform3D = ZoneScatter._offset_in(part, model)
	model.free()
	# A mesh kept from another file, as after a changed look or a model that arrived later.
	var stale := BoxMesh.new()
	ZoneScatter._model_meshes[kind] = stale
	ZoneScatter._model_offsets[kind] = Transform3D(Basis.IDENTITY, Vector3(5.0, 6.0, 7.0))
	ZoneScatter._model_sources[kind] = shipped
	if CuteLook.model_path(shipped) != cute:
		problem = "Cute nature model was not selected"
	var shown: Mesh = ZoneScatter._model_mesh(kind, shipped)
	if ZoneScatter._model_sources.get(kind, "") != cute or shown != mesh or ZoneScatter._model_meshes[kind] != mesh:
		problem = "Zone prop cache kept a mesh from another file"
	elif not (ZoneScatter._model_offsets[kind] as Transform3D).is_equal_approx(offset):
		problem = "Zone prop cache kept the place of a mesh from another file"
	elif ZoneScatter._model_mesh(kind, shipped) != shown:
		problem = "Zone prop mesh was not cached"
	CuteLook._forced = previous
	ZoneScatter.reset()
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


func test_cute_rover_scale_once() -> String:
	var previous: int = CuteLook._forced
	var loadouts := GameState.player_loadouts
	var shipped := CuteLook.rover_scale
	var problem := ""
	if shipped != 1.0:
		problem = "The shipped rover scale is %s, not 1" % shipped
	# The shipped size, then one where scaling twice or not at all shows.
	for size: float in [1.0, 1.2]:
		CuteLook._forced = 1
		LookHelper.forget_models()
		CuteLook.rover_scale = size
		GameState.player_loadouts = {}
		var scope := Node3D.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(scope)
		var result: Variant = _check_rover_scale(scope)
		scope.free()
		if problem == "" and result != "":
			problem = "scale=%s: %s" % [size, result]
	CuteLook.rover_scale = shipped
	GameState.player_loadouts = loadouts
	CuteLook._forced = previous
	LookHelper.forget_models()
	return problem


## The two soil tiles: painted by the ground shader, lowered a little, and made on a private library.
func test_soil_and_outer_ring() -> String:
	var previous: int = CuteLook._forced
	CuteLook._forced = 1
	LookHelper.forget_models()
	var problem: String = _check_soil()
	var world := Node3D.new()
	OuterFill.install(world)
	if world.get_child_count() != 1 or not world.get_child(0) is OuterFill:
		problem = "The outer ring is missing or not alone"
	world.free()
	CuteLook._forced = previous
	LookHelper.forget_models()
	return problem


## Every tile of a library: its mesh, place and materials, and what those are painted with.
func _tiles(library: MeshLibrary) -> Array:
	var out: Array = []
	for id: int in library.get_item_list():
		var mesh: Mesh = library.get_item_mesh(id)
		out.append([id, mesh, library.get_item_mesh_transform(id), mesh.get_aabb()])
		for surface: int in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as BaseMaterial3D
			out.append([material, material.albedo_color, material.albedo_texture, material.roughness])
	return out


func _check_soil() -> String:
	var source := load("res://assets/voxels/soil_tiles.tres") as MeshLibrary
	var before: Array = _tiles(source)
	var grid := FarmGrid.new()
	# The size it has in the farm scene.
	grid.cell_size = Vector3(2.0, 0.2, 2.0)
	grid.mesh_library_override = source
	(Engine.get_main_loop() as SceneTree).root.add_child(grid)
	var problem: String = ""
	var shades: Dictionary[int, float] = {FarmGrid.Tile.SOIL_UNTILLED: 1.0, FarmGrid.Tile.SOIL_TILLED: 0.9}
	for id: int in shades:
		var mesh: Mesh = grid.mesh_library.get_item_mesh(id)
		var bounds: AABB = source.get_item_mesh_transform(id) * source.get_item_mesh(id).get_aabb()
		var size := Vector3(1.988, bounds.size.y, 1.988)
		var material := mesh.surface_get_material(0) as ShaderMaterial
		if material == null or material.shader != load("res://assets/shaders/ground.gdshader"):
			problem = "Soil tile %d is not painted by the ground shader" % id
		elif material.get_shader_parameter("cute_amount") != 1.0 or material.get_shader_parameter("farm_tile") != true or material.get_shader_parameter("farm_shade") != shades[id]:
			problem = "Soil tile %d has the wrong paint" % id
		elif not mesh.get_aabb().size.is_equal_approx(size):
			problem = "Soil tile %d is %s, not %s" % [id, mesh.get_aabb().size, size]
		elif not grid.mesh_library.get_item_mesh_transform(id).is_equal_approx(Transform3D(Basis.IDENTITY, bounds.get_center() + Vector3.DOWN * 0.12)):
			problem = "Soil tile %d is not 12 cm lower than it was given" % id
		# Other things are cut from the same rounded box, so the soil's paint may not reach it.
		var shared: Mesh = CuteLook.box_mesh(size, 0.07)
		if mesh == shared or shared.surface_get_material(0) != null:
			problem = "Soil tile %d painted the shared box" % id
	if grid.mesh_library == source or _tiles(source) != before:
		problem = "The soil changed the tiles it was given"
	grid.free()
	return problem


func _check_rover_scale(scope: Node3D) -> String:
	# Use the scene's real attachments without building the entire farm.
	var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var rover := farm.get_node("WorldView/WorldViewport/World/Rover") as RoverController
	rover.get_parent().remove_child(rover)
	rover.ground = null
	rover.soil_grid = null
	rover.boulders_root = null
	rover.ore_fissures_root = null
	farm.free()
	rover.keep_parked_on_exit = true
	rover.satellite_relay = SatelliteRelay.new()
	scope.add_child(rover.satellite_relay)
	var lights := rover.get_node("Headlights") as RoverLights
	var lamp_at := lights.position
	var antenna_at := rover.antenna.position
	var collision := (rover.get_node("CollisionShape3D") as CollisionShape3D).transform
	scope.add_child(rover)
	GameState.player_loadouts[rover.loadout_owner()] = {"parts": {Loadout.POWER: &"twin_cell_battery_pack"}}
	rover._refresh_loadout()
	var copy := RoverController.spawn_peer_from(rover, "rover_peer")
	copy.keep_parked_on_exit = true
	scope.add_child(copy)
	var scale := CuteLook.rover_scale
	for body: RoverController in [rover, copy]:
		var slot := body.get_node("VisualRoot") as ModelSlot
		if not slot.has_model() or not is_equal_approx(slot.model_scale, 0.1 * scale) or slot.scale != Vector3.ONE:
			return "%s did not scale the model once" % body.name
		if not slot._model.scale.is_equal_approx(Vector3.ONE * 0.1 * scale):
			return "Loaded tractor differs from its slot"
		if not (body.get_node("Headlights") as RoverLights).position.is_equal_approx(lamp_at * scale):
			return "Headlights did not follow the tractor"
		if not (body.get_node("CabReadout") as CabReadout).position.is_equal_approx(CuteLook.ROVER_READOUT_AT * scale):
			return "Readout missed the cab roof"
		var blob := body.get_node("CuteBlobShadow/Blob") as MeshInstance3D
		if not (blob.mesh as PlaneMesh).size.is_equal_approx(Vector2(2.4, 3.1) * scale):
			return "Contact shadow differs from the wheelbase"
		if body.antenna.position != antenna_at or (body.get_node("CollisionShape3D") as CollisionShape3D).transform != collision:
			return "Visual scaling moved a gameplay attachment"
		var beam := body.get_node("Antenna/UplinkBeam") as UplinkBeam
		beam._process(0.0)
		var receiver := Vector3(2.5, 17.5, 4.5) + Vector3(-0.25, 1.0, -0.55).normalized() * 0.75
		var start := beam.global_position - beam.global_basis.y * beam.length_m * 0.5
		if not start.is_equal_approx(slot.to_global(receiver * 0.1 * scale)):
			return "Beam missed the scaled model receiver"
	if rover._look_node == null or not rover._look_node.scale.is_equal_approx(Vector3.ONE * scale):
		return "Loadout did not follow the tractor"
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
	CuteLook._forced = 1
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
	return problem


func test_cute_farm_names() -> String:
	CuteLook._forced = 1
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
	return problem


func test_cute_lantern_normals_and_rebuild() -> String:
	var previous: int = CuteLook._forced
	CuteLook._forced = 1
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
	var bulbs: String = _check_bulbs(lamps)
	if bulbs != "":
		problem = bulbs
	lamps.build({})
	var again: int = 0
	for found: Node in lamps.find_children("Head", "MeshInstance3D", true, false):
		if not found.is_queued_for_deletion():
			again += 1
	if first == 0 or again != first:
		problem = "Rebuilding cute lamps changed the Head count"
	bulbs = _check_bulbs(lamps)
	if bulbs != "":
		problem = "After a rebuild: " + bulbs
	lamps.free()
	CuteLook._forced = previous
	return problem


## Every lamp has one round bulb, 28 cm across, on top of its 1.1 m post, in the paint of its state.
func _check_bulbs(lamps: RoadLamps) -> String:
	for id: StringName in RoadLamps.lamp_ids():
		var count: int = DrawnPosts.lamps(id).size()
		if lamps.lamp_count(id) != count:
			return "%s has %d lamps, not %d" % [id, lamps.lamp_count(id), count]
		for index: int in count:
			var post: Node3D = null
			for child: Node in lamps.get_children():
				# A rebuild's old posts stay under names of their own until the frame ends.
				if not child.is_queued_for_deletion() and child == lamps._heads[id][index].get_parent():
					post = child
			if post == null:
				return "%s lamp %d has no post" % [id, index]
			var found: Array[Node] = post.find_children("Head", "MeshInstance3D", true, false)
			if found.size() != 1:
				return "%s lamp %d has %d heads" % [id, index, found.size()]
			var head := found[0] as MeshInstance3D
			var bulb := head.mesh as SphereMesh
			if bulb == null or not head.visible or not is_equal_approx(bulb.radius, 0.14) or not is_equal_approx(bulb.height, 0.28):
				return "%s lamp %d has no round bulb" % [id, index]
			if not head.transform.is_equal_approx(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.24, 0.0))):
				return "%s lamp %d has its bulb at %s" % [id, index, head.transform]
			if head.material_override == null or head.material_override != RoadLamps.head_material(lamps.is_lit(id) and RoadLamps.glow_now()):
				return "%s lamp %d has the wrong bulb material after refresh" % [id, index]
	return ""


func test_colony_entrance() -> String:
	var previous: int = CuteLook._forced
	CuteLook._forced = 1
	var entrance := ColonyRuin.build_entrance()
	var problem: String = _check_entrance(entrance)
	entrance.free()
	CuteLook._forced = previous
	return problem


## The whole entrance, written down: the habitat's own model, four solid blocks and one sign.
func _check_entrance(entrance: Node3D) -> String:
	if entrance.get_child_count() != 3 or not entrance.has_node("ColonyHab"):
		return "The entrance has other parts than its body, habitat and sign"
	var hab := entrance.get_node("ColonyHab") as Node3D
	if hab.scene_file_path != "res://assets/voxels_cute/colony_hab.glb" or hab.find_children("*", "MeshInstance3D", true, false).is_empty():
		return "The habitat is not the shipped model"
	if not hab.transform.is_equal_approx(Transform3D.IDENTITY) or not hab.visible:
		return "The habitat model moved or is hidden"
	var at := Vector3(94.0, Terrain.height(Vector2(94.0, 10.0), {}, true), 10.0)
	var written: Array = [Transform3D(Basis.IDENTITY, at), Transform3D.IDENTITY, 1, 0]
	for block: Array in [
		[Vector3(1.5, 1.3, 0.0), Vector3(5.0, 2.6, 7.0)],
		[Vector3(2.4, 1.7, -2.6), Vector3(2.2, 3.4, 2.4)],
		[Vector3(0.6, 0.9, 3.0), Vector3(2.0, 1.8, 2.6)],
		[Vector3(-1.4, 0.5, -3.4), Vector3(1.4, 1.0, 1.4)],
	]:
		written.append([true, Transform3D(Basis.IDENTITY, block[0]), block[1], false])
	# A place sign: light letters with 35% of the colony's own yellow.
	var letters: Color = Color("#EEF6F4").lerp(Color(0.95, 0.80, 0.35), 0.35)
	written.append(["OLD COLONY HAB", Transform3D(Basis.IDENTITY, Vector3(-1.0, 3.6, 0.0)), letters])
	var layout: Array = _hab_layout(entrance)
	return "" if layout == written else "Habitat collision or label changed: %s, written is %s" % [layout, written]


func _hab_layout(entrance: Node3D) -> Array:
	var body := entrance.get_node("OutcropBody") as StaticBody3D
	var layout := [entrance.transform, body.transform, body.collision_layer, body.collision_mask]
	for shape: CollisionShape3D in entrance.find_children("*", "CollisionShape3D", true, false):
		layout.append([shape.get_parent() == body, shape.transform, (shape.shape as BoxShape3D).size, shape.disabled])
	for label: Label3D in entrance.find_children("*", "Label3D", true, false):
		layout.append([label.text, label.transform, label.modulate])
	return layout
