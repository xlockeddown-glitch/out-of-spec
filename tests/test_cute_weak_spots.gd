extends RefCounted

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const CuteProps := preload("res://scripts/world/cute_props.gd")


func test_landing_and_flow_materials() -> String:
	var old_path := GameSettings.path
	var old_flag: int = CuteLook._forced
	GameSettings.path = "user://test_cute_weak_spots_off.cfg"
	var problem := ""
	var hover_boxes: Array = []
	var scatter := SurfaceScatter.new()
	# The size a shard was made to be, in meters. Glass and the mast have one look, so both runs ask the same.
	var shard_size := Vector3(0.3125, 0.5, 0.25)
	var shard_bounds := AABB(shard_size * -0.5, shard_size)
	var post_boxes: Array = []
	var interaction_boxes: Array = []
	for cute: bool in [false, true, false]:
		CuteLook._forced = int(cute)
		LookHelper.forget_models()
		var markers := BiomeMarkers.new()
		var landing := LandingDressing.new()
		var ridge := BasaltDressing.new()
		markers.build({})
		landing.build({})
		ridge.build({})
		var frost := FrostDressing.new()
		frost.build({})
		var mast := frost.get_node("Landmarks/ProbeMast")
		var tip := mast.find_child("Cap", true, false) as MeshInstance3D
		var screen := landing.get_node("Terminal/Screen") as MeshInstance3D
		for part: MeshInstance3D in [tip, screen]:
			if not (part.mesh is SphereMesh if cute or part == tip else part.mesh is BoxMesh):
				problem = "Unexpected %s mesh with cute=%s" % [part.name, cute]
		var pair := []
		for click: Clickable in [mast.get_node("HoverHint"), landing.terminal_click]:
			var box := click.get_child(0) as CollisionShape3D
			pair.append([box.transform, (box.shape as BoxShape3D).size])
		interaction_boxes.append(pair)
		frost.free()
		var ring := ridge.get_node("Vent_0/Ring") as MeshInstance3D
		var puff := ridge.get_node("Vent_0/Puff") as CPUParticles3D
		var steam := (puff.mesh as QuadMesh).material as StandardMaterial3D
		var shard := scatter._mesh_of(&"glass_shard")
		if cute:
			var mask := steam.albedo_texture as GradientTexture2D
			if not ring.mesh is SphereMesh or mask == null or mask.fill != GradientTexture2D.FILL_RADIAL:
				problem = "Expected a rounded mound and radial steam"
		elif not ring.mesh is CylinderMesh or steam.albedo_texture != null:
			problem = "The plain vent changed"
		if not shard is SphereMesh or not shard_bounds.grow(0.0001).encloses(shard.get_aabb()):
			problem = "Glass pebbles should fit inside the original shard dimensions"
		var boxes: Array = []
		for cap: MeshInstance3D in ridge._lane_caps:
			if not (cap.mesh is SphereMesh if cute else cap.mesh is BoxMesh):
				problem = "Unexpected lane cap with cute=%s" % cute
			var shape := cap.get_parent().get_node("HoverHint").get_child(0) as CollisionShape3D
			boxes.append([shape.transform, (shape.shape as BoxShape3D).size])
		post_boxes.append(boxes)
		var flow := ridge.get_node("Landmarks/CooledFlow")
		var pad := markers.get_node("Pad_landing_field") as MeshInstance3D
		var slab := landing.get_node("Slab") as MeshInstance3D
		var original: Array[ImageTexture] = [
			VoxelLook.pad_texture(LandingDressing.SLAB_HALF_M, Color(0.56, 0.52, 0.48), 1),
			VoxelLook.pad_texture(BiomeData.PAD_HALF_M),
			BasaltDressing._crust_texture(),
		]
		var expected := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if cute else BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var meshes: Array[MeshInstance3D] = [slab, pad, ridge._flow]
		for i: int in meshes.size():
			var mesh := meshes[i]
			var mat := mesh.get_active_material(0) as StandardMaterial3D
			if not mesh.find_children("*", "CollisionShape3D", true, false).is_empty():
				problem = "Decoration gained a collider on %s" % mesh.name
			# The rounded marker deck has a solid coral base and a cream inset.
			if cute and mesh == pad:
				var cream := false
				for part: MeshInstance3D in pad.find_children("*", "MeshInstance3D", true, false):
					var paint := part.get_active_material(0) as StandardMaterial3D
					cream = cream or (paint != null and paint.albedo_color == CuteLook.CREAM)
				if pad.mesh is BoxMesh or mat == null or mat.albedo_color != CuteProps.CORAL or not cream:
					problem = "The coral and cream deck did not replace the landing slab"
				continue
			if mat == null or mat.albedo_texture == null:
				problem = "Missing texture on %s" % mesh.name
				continue
			var pixels := mat.albedo_texture.get_image()
			var unchanged := pixels.get_data() == original[i].get_image().get_data()
			if unchanged == cute or mat.texture_filter != expected:
				problem = "Unexpected material on %s with cute=%s" % [mesh.name, cute]
			if cute and mesh == slab and not pixels.get_pixel(16, 16).is_equal_approx(CuteLook.CREAM):
				problem = "Missing cream tile on %s" % mesh.name
		if flow.find_children("*", "CollisionShape3D", true, false).size() != 1 or not flow.has_node("HoverHint"):
			problem = "The flow should have only its hover box"
		else:
			var shape := flow.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
			hover_boxes.append([shape.transform, (shape.shape as BoxShape3D).size])
		markers.free()
		landing.free()
		ridge.free()
	scatter.free()
	if interaction_boxes[0] != interaction_boxes[1] or interaction_boxes[0] != interaction_boxes[2]:
		problem = "Mast or kiosk interaction box changed with the look"
	if post_boxes[0].is_empty() or post_boxes[0] != post_boxes[1] or post_boxes[0] != post_boxes[2]:
		problem = "Lane post hover boxes changed with the look"
	if problem == "" and (hover_boxes.size() != 3 or hover_boxes[0] != hover_boxes[1]):
		problem = "The flow hover box changed with the look: %s" % [hover_boxes]
	elif problem == "" and hover_boxes[0] != hover_boxes[2]:
		problem = "Going back to the classic look did not give back the classic flow hover box: %s" % [hover_boxes]
	CuteLook._forced = old_flag
	LookHelper.forget_models()
	GameSettings.path = old_path
	GameSettings.reset()
	return problem


# The rounded models of the last art round must keep the drawn footprint,
# because the placement recipes and keep-clear radii use the plain sizes.
func test_round_four_models_keep_their_bounds() -> String:
	var names := [
		"steam_vent", "frozen_pond", "cracked_crater", "snow_pebbles", "env_old_lander_debris",
		"basalt_organ", "basalt_arch", "basalt_fault", "env_hematite_blueberries",
		"env_storm_marker_beacon", "env_survey_stake_flag",
	]
	for model in names:
		var plain := _glb_bounds("res://assets/voxels/%s.glb" % model)
		var cute := _glb_bounds("res://assets/voxels_cute/%s.glb" % model)
		if plain.size == Vector3.ZERO or not cute.position.is_equal_approx(plain.position) or not cute.end.is_equal_approx(plain.end):
			return "%s: cute bounds %s differ from plain %s" % [model, cute, plain]
	return ""


func _glb_bounds(path: String) -> AABB:
	var scene := load(path) as PackedScene
	if scene == null:
		return AABB()
	var root := scene.instantiate() as Node3D
	var box := AABB()
	var first := true
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var item: Array = todo.pop_back()
		var node: Node = item[0]
		var to_root: Transform3D = item[1]
		if node != root and node is Node3D:
			to_root = to_root * (node as Node3D).transform
		for child in node.get_children():
			todo.append([child, to_root])
		if node is MeshInstance3D and node.mesh != null:
			var part: AABB = to_root * node.mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
	root.free()
	return box
