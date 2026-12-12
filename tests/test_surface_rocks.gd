extends RefCounted
## Slice 289: voxel surface rocks, pad look and the seasonal farm-edge rock.

const SEEDS: Array[int] = [11, 222, 3333]
const TOLERANCE_M: float = 0.01


func test_big_scatter_has_no_bare_box_mesh() -> String:
	for seed_value: int in SEEDS:
		var scatter := BigScatter.new()
		scatter.build(seed_value)
		var drawn: int = 0
		for node: Node in scatter.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			drawn += 1
			if instance.mesh is BoxMesh or instance.mesh == null:
				scatter.free()
				return "Seed %d has a bare BoxMesh obstacle" % seed_value
		scatter.free()
		if drawn == 0:
			return "Seed %d drew no big obstacles" % seed_value
	return ""


func test_drawn_bounds_match_collision_box() -> String:
	for seed_value: int in SEEDS:
		var scatter := BigScatter.new()
		scatter.build(seed_value)
		var checked: int = 0
		for node: Node in scatter.find_children("*", "StaticBody3D", false, false):
			checked += 1
			var body := node as StaticBody3D
			var box: BoxShape3D = (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
			var instance := body.get_child(1) as MeshInstance3D
			var bounds: AABB = instance.mesh.get_aabb()
			bounds.position += instance.position
			var drawn: Vector3 = bounds.size
			if drawn.distance_to(box.size) > TOLERANCE_M:
				scatter.free()
				return "Drawn size %s differs from collision %s" % [drawn, box.size]
			if (bounds.get_center()).length() > TOLERANCE_M:
				scatter.free()
				return "Drawn bounds are off-centre by %s" % bounds.get_center()
		scatter.free()
		if checked == 0:
			return "Seed %d had no bodies to check" % seed_value
	return ""


func test_every_recipe_fits_its_box() -> String:
	for kind: StringName in BigScatter.RECIPES:
		for turn: bool in [false, true]:
			var size: Vector3 = Vector3(BigScatter.RECIPES[kind][0]) * 0.5
			if turn:
				size = Vector3(size.z, size.y, size.x)
			var mesh: ArrayMesh = VoxelLook.block_mesh(size, BigScatter.RECIPES[kind][1], kind, false)
			var bounds: AABB = mesh.get_aabb()
			if bounds.size.distance_to(size) > TOLERANCE_M or absf(bounds.position.y) > TOLERANCE_M:
				return "%s mesh %s does not fit %s" % [kind, bounds, size]
	return ""


func test_block_mesh_is_repeatable() -> String:
	var size := Vector3(3.0, 2.5, 2.5)
	var a: ArrayMesh = VoxelLook.block_mesh(size, Color.GRAY, &"boulder", false)
	var b: ArrayMesh = VoxelLook.block_mesh(size, Color.GRAY, &"boulder", false)
	if a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		return "block_mesh is not deterministic"
	return ""


func test_marker_pads_use_a_textured_material() -> String:
	var material: StandardMaterial3D = VoxelLook.pad_material(BiomeData.PAD_HALF_M)
	if material.albedo_texture == null or material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
		return "Marker pad has no voxel texture"
	if material.albedo_color != Color.WHITE:
		return "Pad albedo should come from the texture"
	return ""


func test_seasonal_rock_keeps_shape_in_all_seasons() -> String:
	var hill := HillDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hill)
	var base: String = HillDressing.ROCK_MODELS[HillDressing.Rock.BASALT]
	var first: Dictionary = {}
	for season: StringName in EnvScatter.SEASONS:
		for drift: bool in [false, true]:
			hill._apply_season(season, drift)
			var seen: Dictionary = {}
			for at: Vector2i in hill._rocks:
				if HillDressing.rocks()[at] != HillDressing.Rock.BASALT:
					continue
				var body: StaticBody3D = hill._rocks[at]
				var slot: ModelSlot = null
				for child: Node in body.get_children():
					if child is ModelSlot:
						slot = child
				if slot == null or not slot.has_model() or slot.model_path != base:
					hill.free()
					return "%s rock lost its base model" % season
				var box: BoxShape3D = (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
				var drawn := AABB()
				for node: Node in slot.find_children("*", "MeshInstance3D", true, false):
					drawn = drawn.merge((node as MeshInstance3D).get_aabb()) if drawn.size != Vector3.ZERO else (node as MeshInstance3D).get_aabb()
				seen[at] = [box.size, drawn.size]
			if seen.is_empty():
				hill.free()
				return "No basalt rocks"
			if first.is_empty():
				first = seen
			elif seen != first:
				hill.free()
				return "%s (drift %s) changed a rock's footprint or height" % [season, drift]
	hill.free()
	return ""


func test_season_sets_and_clears_overlay() -> String:
	var hill := HillDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hill)
	var slot: ModelSlot = null
	for at: Vector2i in hill._rocks:
		if HillDressing.rocks()[at] == HillDressing.Rock.BASALT:
			slot = hill._rocks[at].get_child(1) as ModelSlot
			break
	var mesh: MeshInstance3D = slot.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	for season: StringName in [&"summer", &"autumn", &"winter"]:
		hill._apply_season(season, false)
		var overlay := mesh.material_overlay as ShaderMaterial
		if overlay == null or overlay.get_shader_parameter(&"tint") != HillDressing.SEASON_TINT[season]:
			hill.free()
			return "%s has the wrong overlay" % season
	hill._apply_season(&"spring", false)
	var spring_clear: bool = mesh.material_overlay == null
	hill.free()
	return "" if spring_clear else "Spring should clear the overlay"
