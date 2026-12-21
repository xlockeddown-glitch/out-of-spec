extends RefCounted
## Slice 313: irregular stones, voxel landing props, crust, decals, crystal fissures.

## These measure the classic look's voxel props; the cute ones are round.
const CLASSIC_TESTS: Array[String] = ["test_landing_props_are_not_plain_primitives", "test_cooled_flow_is_a_crust_not_a_flat_colour"]


func test_stone_meshes_match_the_seed() -> String:
	var size := Vector3(3.0, 2.5, 2.5)
	var a: ArrayMesh = BigScatter.stone_mesh(&"boulder", size, 11)
	var b: ArrayMesh = BigScatter.stone_mesh(&"boulder", size, 11)
	if a != b:
		return "the same salt did not reuse one stone mesh"
	# Rebuild with a cold cache, as on a second peer.
	BigScatter.clear_stone_cache()
	var rebuilt := BigScatter.stone_mesh(&"boulder", size, 11)
	if rebuilt.get_surface_count() != a.get_surface_count():
		return "a cold cache changed the stone surface count"
	for surface: int in a.get_surface_count():
		var original := a.surface_get_arrays(surface)
		var fresh := rebuilt.surface_get_arrays(surface)
		if original[Mesh.ARRAY_VERTEX] != fresh[Mesh.ARRAY_VERTEX] or original[Mesh.ARRAY_INDEX] != fresh[Mesh.ARRAY_INDEX]:
			return "a cold cache changed the stone geometry"
	var c: ArrayMesh = BigScatter.stone_mesh(&"boulder", size, 12)
	if a == c:
		return "a different salt reused the same stone mesh"
	var first_verts: PackedVector3Array = a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var other_verts: PackedVector3Array = c.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if first_verts == other_verts:
		return "two salts produced the same stone vertices"
	var scatter := BigScatter.new()
	scatter.build(11)
	var first: Mesh = (scatter.get_child(0).get_child(1) as MeshInstance3D).mesh
	var again := BigScatter.new()
	again.build(11)
	var second: Mesh = (again.get_child(0).get_child(1) as MeshInstance3D).mesh
	var same: bool = first == second
	scatter.free()
	again.free()
	return "" if same else "rebuilding a seed changed the stone mesh"


func test_stone_blocks_are_not_cubes() -> String:
	var mesh: Mesh = BigScatter.stone_mesh(&"fallen_slab", Vector3(3.5, 1.0, 2.0), 4)
	if mesh is BoxMesh or mesh.get_surface_count() == 0:
		return "fallen slab is still a box"
	var total: int = 0
	var inset := false
	var box: AABB = mesh.get_aabb()
	for surface: int in mesh.get_surface_count():
		var verts: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		total += verts.size()
		for v: Vector3 in verts:
			var dx: float = minf(v.x - box.position.x, box.end.x - v.x)
			var dy: float = minf(v.y - box.position.y, box.end.y - v.y)
			var dz: float = minf(v.z - box.position.z, box.end.z - v.z)
			if dx > 0.02 and dy > 0.02 and dz > 0.02:
				inset = true
	if total <= 24:
		return "stone has only %d vertices" % total
	if not inset:
		return "stone vertices all sit on the box faces"
	return ""


func test_landing_props_are_not_plain_primitives() -> String:
	var dressing := LandingDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var labels: PackedStringArray = ["Tank_0", "Tank_1", "ScrapHeap", "ScrapCargo", "ScrapTank", "LightPost_0"]
	for x: int in LandingDressing.CARGO_X_M.size():
		for z: int in LandingDressing.CARGO_Z_M.size():
			labels.append("Cargo_%d_%d" % [x, z])
	var problem := ""
	for label: String in labels:
		var piece: Node = dressing.get_node_or_null("Landmarks/" + label)
		if piece == null or _only_primitives(piece):
			problem = "%s is still only boxes and cylinders" % label
			break
	for path: String in ["Terminal/Kiosk", "Gantry/Beam", "Gantry/Post_west", "Gantry/Post_east"]:
		var prop := dressing.get_node(path) as MeshInstance3D
		if problem.is_empty() and (prop == null or not prop.mesh is ArrayMesh):
			problem = "%s has no voxel mesh" % path
	dressing.free()
	return problem


func test_arch_clutter_is_not_a_tan_box() -> String:
	var dressing := RelayArchLandmarks.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var problem := ""
	for i: int in RelayArchLandmarks.CLUTTER.size():
		var piece: Node = dressing.get_node_or_null("Landmarks/ArchClutter_%d" % i)
		if piece == null or _only_primitives(piece):
			problem = "arch clutter %d is still a primitive" % i
			break
	dressing.free()
	return problem


func test_decals_are_not_flat_discs() -> String:
	var dressing := EnvDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	dressing.build(11, 17)
	var problem: String = _decal_problem(dressing)
	if problem == "":
		dressing.build(11, 24)
		problem = _decal_problem(dressing)
	dressing.free()
	return problem


func test_cooled_flow_is_a_crust_not_a_flat_colour() -> String:
	var dressing := BasaltDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var flow := dressing.get_node("Landmarks/CooledFlow").get_child(0) as MeshInstance3D
	var mat := flow.material_override as StandardMaterial3D
	var problem := ""
	if mat == null or mat.emission_enabled:
		problem = "cooled flow should stay a non-emissive material"
	elif mat.albedo_texture == null or not mat.vertex_color_use_as_albedo:
		problem = "cooled flow has no grain texture or rim tint"
	else:
		var cols: PackedColorArray = flow.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var varied := false
		for c: Color in cols:
			if not c.is_equal_approx(cols[0]):
				varied = true
				break
		if cols.size() < 2 or not varied:
			problem = "cooled flow is a single flat colour"
		elif dressing.get_node("Landmarks/CooledFlow").get_child_count() < 2:
			problem = "cooled flow has no rubble relief"
	dressing.free()
	return problem


func test_fissure_crystals_keep_their_stone() -> String:
	if not is_equal_approx(OreFissure.FOOTPRINT_HALF_M, 0.8):
		return "the fissure footprint changed"
	if OreFissure.CRYSTAL_EMIT >= 1.0:
		return "crystal emission is still a flat lamp"
	var fissure := OreFissure.new()
	fissure.name = "FissureA"
	(Engine.get_main_loop() as SceneTree).root.add_child(fissure)
	var rocks: int = 0
	var lamp := false
	var crystals := false
	for node: Node in fissure.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		if String(drawn.name).to_lower().begins_with("emit_"):
			var mat := drawn.get_active_material(0) as StandardMaterial3D
			if mat != null and mat.emission_enabled:
				crystals = true
				lamp = mat.emission_energy_multiplier >= 1.0 or mat.albedo_color == Color.BLACK
		elif drawn.mesh != null:
			rocks += 1
	var lights: int = fissure.find_children("*", "OmniLight3D", true, false).size()
	fissure.free()
	if rocks == 0 or not crystals:
		return "the fissure needs rock and subtly emissive crystals"
	if lamp:
		return "the crystals are still a flat lamp"
	if lights > 0:
		return "the fissure added a light"
	return ""


func test_every_model_file_exists() -> String:
	var files: Array[String] = []
	for kind: StringName in BigScatter.STONE_MODELS:
		for file: String in BigScatter.STONE_MODELS[kind]:
			files.append(file)
	files.append_array(Array(LandingDressing.CARGO_FILES))
	for file: String in RelayArchLandmarks.CLUTTER_FILE.values().reduce(
			func(all: Array, row: PackedStringArray) -> Array: return all + Array(row), []):
		files.append(file)
	for bit: Dictionary in BasaltDressing.FLOW_BITS:
		files.append(bit["file"])
	files.append_array(["plateau_weather_mast", "env_old_lander_debris", "sub_sump_cistern",
		"water_cistern", "twin_column_air_dryer", "woodlands_generator", "city_farm_pumping_engine"])
	for file: String in files:
		if not ResourceLoader.exists("res://assets/voxels/%s.glb" % file):
			return "missing model %s.glb" % file
	if not ResourceLoader.exists(OreFissure.MODEL_PATH):
		return "missing the fissure model"
	return ""


func test_stone_fits_inside_its_collision_size() -> String:
	for kind: StringName in BigScatter.STONE_MODELS:
		var size := Vector3(BigScatter.RECIPES[kind][0]) * 0.5
		for salt: int in [0, 1, 2, 3, 17]:
			var box: AABB = BigScatter.stone_mesh(kind, size, salt).get_aabb()
			var allowed := AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size).grow(0.01)
			if not allowed.encloses(box):
				return "%s stone (salt %d) sticks out of its collision size" % [kind, salt]
	return ""


func test_cooled_flow_bits_and_season_overlay() -> String:
	var dressing := BasaltDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var problem := ""
	if dressing._flow_extras.size() != BasaltDressing.FLOW_BITS.size():
		problem = "cooled flow has %d bits, wanted %d" % [dressing._flow_extras.size(), BasaltDressing.FLOW_BITS.size()]
	else:
		var season: StringName = EnvScatter.season_for_day(GameClock.get_day_index())
		var tinted: bool = HillDressing.SEASON_TINT.get(season, Color(0.0, 0.0, 0.0, 0.0)).a > 0.001
		dressing._apply_flow_season()
		if (dressing._flow.material_overlay != null) != tinted:
			problem = "the flow season overlay does not follow the season tint"
		# Rebuild frees the old pieces; a later day change must not touch them.
		dressing.build({})
		dressing._flow_day = -1
		dressing._process(0.0)
	dressing.free()
	return problem


func test_flow_bits_stay_off_the_rover_lane() -> String:
	var density: Dictionary = BiomeData.density(&"basalt_ridge")
	var clearing: Dictionary = DensityData.clearings(density)[0]
	var lane: Dictionary = DensityData.lanes(density)[0]
	var points: Array = lane["points"]
	var half: float = lane["half_m"]
	const BIT_RADIUS_M := 1.0
	for bit: Dictionary in BasaltDressing.FLOW_BITS:
		var at: Vector2 = clearing["at"] + (bit["at"] as Vector2)
		for i: int in range(points.size() - 1):
			if BiomeData.segment_gap(at, points[i], points[i + 1]) < half + BIT_RADIUS_M:
				return "flow bit %s sits in the rover lane" % bit["file"]
	return ""


func test_decal_radius_stays_inside_the_unit_patch() -> String:
	for kind: StringName in EnvDressing.DECAL_LOOK:
		for variant: int in 4:
			var mesh: ArrayMesh = EnvDressing._decal_mesh(kind, variant)
			if mesh != EnvDressing._decal_mesh(kind, variant):
				return "decal mesh for %s was not cached" % kind
			for v: Vector3 in (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if Vector2(v.x, v.z).length() > 1.0 + 0.0001:
					return "%s decal radius is over 1" % kind
	return ""


func _only_primitives(root: Node) -> bool:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		if not (mesh is BoxMesh or mesh is CylinderMesh or mesh is SphereMesh):
			return false
	return true


func _decal_problem(dressing: EnvDressing) -> String:
	var decals: Node = dressing.get_node_or_null("Decals")
	if decals == null or decals.get_child_count() == 0:
		return "no decals were built"
	for child: Node in decals.get_children():
		var multi: MultiMesh = (child as MultiMeshInstance3D).multimesh
		if multi == null or multi.mesh is CylinderMesh:
			return "a decal is still a CylinderMesh"
		var arrays: Array = multi.mesh.surface_get_arrays(0)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if normals.is_empty() or normals[0].y < 0.5:
			return "a decal does not face up"
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var varied := false
		for c: Color in cols:
			if not c.is_equal_approx(cols[0]):
				varied = true
				break
		if cols.size() < 3 or not varied:
			return "a decal is one flat colour"
		var mat := multi.mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null and mat.roughness < 0.2 and mat.metallic <= 0.0:
			return "a wet decal has no gloss"
	return ""
