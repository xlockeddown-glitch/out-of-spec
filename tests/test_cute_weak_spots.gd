extends RefCounted

const CuteProps := preload("res://scripts/world/cute_props.gd")

# Hover boxes as measured: the box's own place under its hint, then its size, in meters.
# They are solid, so nothing drawn may change them.
const BOX_TOLERANCE_M := 0.0005
const MAST_BOX := [Transform3D(Vector3(0.9781476, -0.2079117, 0), Vector3(0.2079117, 0.9781476, 0), Vector3(0, 0, 1),
	Vector3(1.0062927, 4.734235, 0)), Vector3(0.65, 9.68, 0.65)]
const KIOSK_BOX := [Transform3D(Basis.IDENTITY, Vector3(0, 1.2415723, 0)), Vector3(1.2, 1.5684177, 1)]
const FLOW_BOX := [Transform3D(Basis.IDENTITY, Vector3(0, 0.6709374, 0)), Vector3(10, 3.771875, 10)]
const POST_BOX := [Transform3D(Basis.IDENTITY, Vector3(0, 0.2575, 0)), Vector3(0.33, 0.645, 0.33)]
const KIOSK_AT := Vector3(7.5, 0, 100)
const FLOW_AT := Vector3(52, 4.9335938, -38)
const POSTS_AT: Dictionary[String, Vector3] = {
	"LaneMarker_0_-1": Vector3(42.28848, 1.4979622, -20.791368),
	"LaneMarker_0_1": Vector3(41.62589, 2.664589, -26.754671),
	"LaneMarker_1_-1": Vector3(47.65548, 1.892724, -21.924377),
	"LaneMarker_1_1": Vector3(46.007156, 3.0604162, -27.69352),
	"LaneMarker_2_-1": Vector3(53.838764, 2.1819758, -24.823997),
	"LaneMarker_3_-1": Vector3(56.706074, 2.659637, -28.920156),
}
# The drawn bounds the placement recipes and keep-clear radii were made for, in voxels.
const ROUND_FOUR_BOUNDS: Dictionary[String, AABB] = {
	"steam_vent": AABB(Vector3(-8, 0, -8), Vector3(16, 5, 16)),
	"frozen_pond": AABB(Vector3(-22, 0, -15), Vector3(43, 4, 32)),
	"cracked_crater": AABB(Vector3(-16, 0, -15), Vector3(30, 4, 30)),
	"snow_pebbles": AABB(Vector3(-6, 0, -4), Vector3(12, 2, 8)),
	"env_old_lander_debris": AABB(Vector3(-8, 0, -6), Vector3(16, 8, 12)),
	"basalt_organ": AABB(Vector3(-9, 0, -7), Vector3(17, 51, 14)),
	"basalt_arch": AABB(Vector3(-13, 0, -13), Vector3(26, 50, 26)),
	"basalt_fault": AABB(Vector3(-10, 0, -8), Vector3(20, 7, 16)),
	"env_hematite_blueberries": AABB(Vector3(-6, 0, -6), Vector3(12, 3, 12)),
	"env_storm_marker_beacon": AABB(Vector3(-3, 0, -3), Vector3(6, 16, 6)),
	"env_survey_stake_flag": AABB(Vector3(-3, 0, -3), Vector3(6, 18, 6)),
}


func test_landing_and_flow_materials() -> String:
	var markers := BiomeMarkers.new()
	var landing := LandingDressing.new()
	var ridge := BasaltDressing.new()
	var frost := FrostDressing.new()
	markers.build({})
	landing.build({})
	ridge.build({})
	frost.build({})
	var problem := _shapes_problem(landing, ridge, frost)
	if problem == "":
		problem = _hover_problem(landing, ridge, frost)
	if problem == "":
		problem = _surface_problem(markers, landing, ridge)
	for built: Node in [markers, landing, ridge, frost]:
		built.free()
	return problem


func _shapes_problem(landing: LandingDressing, ridge: BasaltDressing, frost: FrostDressing) -> String:
	var tip := frost.get_node("Landmarks/ProbeMast").find_child("Cap", true, false) as MeshInstance3D
	var screen := landing.get_node("Terminal/Screen") as MeshInstance3D
	for part: MeshInstance3D in [tip, screen]:
		if not part.mesh is SphereMesh:
			return "%s is not rounded" % part.name
	if ridge.vent_count() != BasaltDressing.VENTS.size():
		return "%d of the %d vents stand" % [ridge.vent_count(), BasaltDressing.VENTS.size()]
	for i: int in ridge.vent_count():
		var vent := ridge.get_node("Vent_%d" % i)
		var puff := vent.get_node("Puff") as CPUParticles3D
		var steam := (puff.mesh as QuadMesh).material as StandardMaterial3D
		var mask := steam.albedo_texture as GradientTexture2D
		if not (vent.get_node("Ring") as MeshInstance3D).mesh is SphereMesh or mask == null or mask.fill != GradientTexture2D.FILL_RADIAL:
			return "%s should be a rounded mound with radial steam" % vent.name
	# The size a shard was made to be, in meters.
	var shard_size := Vector3(0.3125, 0.5, 0.25)
	var scatter := SurfaceScatter.new()
	var shard := scatter._mesh_of(&"glass_shard")
	scatter.free()
	if not shard is SphereMesh or not AABB(shard_size * -0.5, shard_size).grow(0.0001).encloses(shard.get_aabb()):
		return "Glass pebbles should fit inside the original shard dimensions"
	return ""


func _hover_problem(landing: LandingDressing, ridge: BasaltDressing, frost: FrostDressing) -> String:
	var kiosk := landing.terminal_click
	var flow := ridge.get_node("Landmarks/CooledFlow") as Node3D
	if flow.find_children("*", "CollisionShape3D", true, false).size() != 1 or not flow.has_node("HoverHint"):
		return "The flow should have only its hover box"
	if not _near((kiosk.get_parent() as Node3D).position, KIOSK_AT) or not _near(flow.position, FLOW_AT):
		return "The kiosk or the cooled flow moved"
	var problem := _box_problem("Mast", frost.get_node("Landmarks/ProbeMast/HoverHint"), MAST_BOX)
	if problem == "":
		problem = _box_problem("Kiosk", kiosk, KIOSK_BOX)
	if problem == "":
		problem = _box_problem("Cooled flow", flow.get_node("HoverHint"), FLOW_BOX)
	if problem == "" and ridge._lane_caps.size() != POSTS_AT.size():
		problem = "There are %d lane posts, not %d" % [ridge._lane_caps.size(), POSTS_AT.size()]
	for label: String in POSTS_AT:
		if problem != "":
			break
		var post := ridge.get_node_or_null("Landmarks/" + label) as Node3D
		if post == null or not _near(post.position, POSTS_AT[label]):
			return "%s is missing or moved" % label
		var cap := post.get_node_or_null("Cap") as MeshInstance3D
		if cap == null or not cap in ridge._lane_caps or not cap.mesh is SphereMesh or not _near(cap.position, Vector3(0, 0.46, 0)):
			return "%s has no round cap in its place" % label
		problem = _box_problem(label, post.get_node("HoverHint"), POST_BOX)
	return problem


func _surface_problem(markers: BiomeMarkers, landing: LandingDressing, ridge: BasaltDressing) -> String:
	var pad := markers.get_node("Pad_landing_field") as MeshInstance3D
	var slab := landing.get_node("Slab") as MeshInstance3D
	for mesh: MeshInstance3D in [slab, pad, ridge._flow]:
		if not mesh.find_children("*", "CollisionShape3D", true, false).is_empty():
			return "Decoration gained a collider on %s" % mesh.name
	# The rounded marker deck has a solid coral base and a cream inset.
	var cream := false
	for part: MeshInstance3D in pad.find_children("*", "MeshInstance3D", true, false):
		var paint := part.get_active_material(0) as StandardMaterial3D
		cream = cream or (paint != null and paint.albedo_color == CuteLook.CREAM)
	var coral := pad.get_active_material(0) as StandardMaterial3D
	if pad.mesh is BoxMesh or coral == null or coral.albedo_color != CuteProps.CORAL or not cream:
		return "The marker pad is not a rounded coral deck with a cream inset"
	for mesh: MeshInstance3D in [slab, ridge._flow]:
		var mat := mesh.get_active_material(0) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			return "Missing texture on %s" % mesh.name
		if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			return "%s is not drawn smoothly" % mesh.name
	var tiles := (slab.get_active_material(0) as StandardMaterial3D).albedo_texture.get_image()
	var voxel_tiles := VoxelLook.pad_texture(LandingDressing.SLAB_HALF_M, Color(0.56, 0.52, 0.48), 1).get_image()
	if tiles.get_data() == voxel_tiles.get_data() or not tiles.get_pixel(16, 16).is_equal_approx(CuteLook.CREAM):
		return "Missing cream tile on %s" % slab.name
	if (ridge._flow.get_active_material(0) as StandardMaterial3D).albedo_texture != BasaltDressing._cobble_texture():
		return "The cooled flow is not cobbled"
	return ""


func _near(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) <= BOX_TOLERANCE_M


func _box_problem(label: String, hint: Node, wanted: Array) -> String:
	var shape := hint.get_child(0) as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	var at: Transform3D = wanted[0]
	if (hint as Node3D).transform != Transform3D.IDENTITY or not _near(size, wanted[1]) or not _near(shape.position, at.origin) \
			or not _near(shape.basis.x, at.basis.x) or not _near(shape.basis.y, at.basis.y) or not _near(shape.basis.z, at.basis.z):
		return "%s hover box is %s %s, not %s" % [label, shape.transform, size, wanted]
	return ""


# The deck model glows by itself, so a closed field has to cover its light.
func test_the_deck_light_is_dark_while_the_field_is_closed() -> String:
	var xp: int = GameState.lab_xp
	var audits: Array[Dictionary] = GameState.audit_log.duplicate()
	GameState.audit_log.clear()
	var landing := LandingDressing.new()
	GameState.lab_xp = GameState.xp_for_level(19)
	landing.build({})
	var problem := "" if landing._deck != null else "The landing deck model is missing"
	if problem == "":
		var light := landing._deck.find_child("emit_pad", true, false) as MeshInstance3D
		for level: int in [19, 20, 19]:
			GameState.lab_xp = GameState.xp_for_level(level)
			landing.refresh()
			var paint := light.get_active_material(0) as StandardMaterial3D
			if paint == null or paint.emission_enabled != (level == 20):
				problem = "The deck light is wrong at lab %d" % level
	GameState.lab_xp = xp
	GameState.audit_log.assign(audits)
	landing.free()
	return problem


# The rounded models of the last art round must keep the drawn footprint,
# because the placement recipes and keep-clear radii use those sizes.
func test_round_four_models_keep_their_bounds() -> String:
	for model: String in ROUND_FOUR_BOUNDS:
		var wanted := ROUND_FOUR_BOUNDS[model]
		var drawn := _glb_bounds("res://assets/voxels_cute/%s.glb" % model)
		if not drawn.position.is_equal_approx(wanted.position) or not drawn.end.is_equal_approx(wanted.end):
			return "%s: bounds %s differ from %s" % [model, drawn, wanted]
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
