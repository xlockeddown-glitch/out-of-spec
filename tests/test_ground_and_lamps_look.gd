extends RefCounted
## Slice 341. The headless shader check covers the resource and its uniforms.
## The renderer still needs to compile and draw it in the farm.

func test_plaza_heads_follow_the_clock_and_storm() -> String:
	var saved: float = GameClock.elapsed_days
	var clear: int = 1
	while Weather.storm_on(GameState.world_seed, clear):
		clear += 1
	var storm: int = 1
	while not Weather.storm_on(GameState.world_seed, storm):
		storm += 1
	GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 12.0)
	var plazas := StationPlazas.new()
	plazas.build(GameState.dug)
	var fail: String = _check_heads(plazas, false)
	for sample: Array in [[clear, 8.7, false], [clear, 23.0, true], [clear, 12.0, false], [storm, 12.0, true]]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(sample[0], sample[1])
		plazas._process(RoadLamps.POLL_S)
		if fail == "":
			fail = _check_heads(plazas, sample[2])
	GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 12.0)
	plazas._process(RoadLamps.POLL_S)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 23.0)
	plazas.build(GameState.dug)
	if fail == "":
		fail = _check_heads(plazas, true)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 12.0)
	plazas._process(RoadLamps.POLL_S)
	if fail == "":
		fail = _check_heads(plazas, false)
	plazas.free()
	GameClock.elapsed_days = saved
	return fail


## Every road lamp in the scene stands at its worked-out place beside the drawn path, on the ground.
func test_road_lamps_stand_at_their_places() -> String:
	var lamps := RoadLamps.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(lamps)
	var fail: String = ""
	var count: int = 0
	for id: StringName in RoadLamps.lamp_ids():
		var places: Array[Vector2] = DrawnPosts.lamps(id)
		for i: int in places.size():
			var post := lamps.get_node_or_null("Lamp_%s_%d" % [id, i]) as Node3D
			var at: Vector2 = places[i]
			var want := Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
			count += 1
			if post == null or not post.global_position.is_equal_approx(want):
				fail = "Lamp %d of %s does not stand at %s" % [i, id, want]
			elif DrawnPaths.inset_at(Vector2(post.global_position.x, post.global_position.z)) > -0.3:
				fail = "Lamp %d of %s stands on the path" % [i, id]
	if fail == "" and (count == 0 or lamps.find_children("Lamp_*", "Node3D", false, false).size() != count):
		fail = "%d lamps are wanted, other posts stand" % count
	lamps.free()
	return fail


## The game leaves out a plaza lamp that has no room beside the drawn paths.
func _lamps_wanted() -> int:
	var wanted: int = 0
	for plaza: Dictionary in StationLayout.plazas():
		wanted += DrawnPosts.plaza_lamps(plaza).size()
	return wanted


func _check_heads(plazas: StationPlazas, lit: bool) -> String:
	var heads: Array[Node] = plazas.find_children("Head", "MeshInstance3D", true, false)
	if heads.is_empty() or heads.size() != _lamps_wanted():
		return "Missing plaza heads."
	for head: MeshInstance3D in heads:
		var mat := head.material_override as StandardMaterial3D
		if mat != RoadLamps.head_material(lit):
			return "Plaza head does not share the road lamp material."
		if mat == null or mat.emission_enabled != lit or RoadLamps.glow_now() != lit:
			return "Wrong plaza light at %s." % GameClock.format_now()
	return ""


func _ground(half_m: int = Terrain.HALF_M) -> TerrainGround:
	var ground := TerrainGround.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/ground.gdshader")
	ground.material = mat
	ground.half_m = half_m
	ground._ready()
	return ground


func test_detail_map_and_shader() -> String:
	var small := _ground(16)
	var mat := small.material as ShaderMaterial
	small.free()
	if mat.get_shader_parameter("detail_map") != null:
		return "LandMeasure got a biome map."
	if not mat.shader.code.contains("uniform vec4 base = vec4(0.6, 0.6, 0.6, 1.0);"):
		return "Ground base changed."
	var found: bool = false
	for uniform: Dictionary in mat.shader.get_shader_uniform_list():
		if uniform.name == "detail_map":
			found = true
	if not found:
		return "Missing detail_map uniform."
	var ground := _ground()
	mat = ground.material as ShaderMaterial
	ground.free()
	var texture := mat.get_shader_parameter("detail_map") as ImageTexture
	if texture == null or mat.get_shader_parameter("half_m") != float(Terrain.HALF_M):
		return "Missing detail grid or wrong land size."
	var image: Image = texture.get_image()
	if image == null:
		return "Could not read the detail map."
	var ids: Array[StringName] = [&"badlands", &"frost_flats", &"farm"]
	for channel: int in ids.size():
		var point := Vector2i(((BiomeData.centre(ids[channel]) + Vector2.ONE * Terrain.HALF_M) / TerrainGround.BIOME_STEP_M).round())
		if image.get_pixelv(point)[channel] <= 0.5:
			return "Wrong detail in %s." % ids[channel]
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if absf(c.r + c.g + c.b + c.a - 1.0) > 0.015:
				return "Detail weights do not sum to one."
	return ""


## A ribbon carries the alpha of the soil under it, so it shows the same detail; bare soil has all.
func test_road_ribbon_alpha() -> String:
	var mesh: ArrayMesh = RoadSurface.line_mesh(BiomeData.road(&"frost_flats"), {}, null)
	if mesh == null:
		return "Missing road ribbon."
	var colours: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	if colours.size() != mesh.surface_get_array_len(0):
		return "Missing road ribbon colours."
	for tint: Color in colours:
		if tint.a != 1.0:
			return "The road ribbon does not carry the soil's detail."
	return ""


## The ground's own colours as written down, at the open points.
const OPEN_SWATCHES: Dictionary[Vector2i, Color] = {
	Vector2i.ZERO: Color("#75B660"),
	Vector2i(-70, -118): Color("#C47058"),
	Vector2i(0, -95): Color("#B9B9E4"),
}


## The roads and plazas are painted by the shader's field: the ground's own tint under them stays
## open ground, with all its detail, and no height moves.
func test_ground_alpha_and_height() -> String:
	var ground := _ground()
	var lean: PackedColorArray = ground._biome_lean()
	var middle: Vector2 = StationLayout.point(StationLayout.plazas()[0].at)
	var line: Array[Vector2] = BiomeData.road(&"frost_flats")
	var road: Vector2 = line[0].lerp(line[1], 0.5)
	var points: Array[Vector2i] = OPEN_SWATCHES.keys()
	points.append_array([Vector2i(road.round()), Vector2i(middle.round())])
	var fail: String = ""
	for p: Vector2i in points:
		var i: int = ground._index(p.x, p.y)
		var soil: Color = OPEN_SWATCHES[p].srgb_to_linear() if OPEN_SWATCHES.has(p) else lean[i]
		if ground._tints[i].a != 1.0 or not ground._tints[i].is_equal_approx(ground._tint(Terrain.natural(p)) * soil):
			fail = "Open tint changed at %s." % p
		if not is_equal_approx(ground._heights[i], Terrain.point_height(p, GameState.dug)):
			fail = "Height changed at %s." % p
	ground.free()
	return fail


func test_apron_and_legend() -> String:
	var ground := _ground()
	var apron := ground.get_node("Apron") as MeshInstance3D
	var before: PackedColorArray = apron.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var fail: String = ""
	for cycle: int in 2:
		ground.show_biomes(true)
		var colours: PackedColorArray = apron.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var ring: Array[Vector2i] = TerrainGround.apron_ring(ground.half_m)
		for i: int in ring.size():
			var expected: Color = BiomeData.tint(BiomeData.biome_at(Vector2(ring[i]))) * 0.5
			var diff: Color = colours[i * 6] - expected
			if maxf(absf(diff.r), maxf(absf(diff.g), maxf(absf(diff.b), absf(diff.a)))) > 0.005:
				fail = "Apron lost its dark edge colour."
		for control: Control in ground._biome_note.find_children("*", "Control", true, false):
			if control.mouse_filter != Control.MOUSE_FILTER_IGNORE or control.focus_mode != Control.FOCUS_NONE:
				fail = "Legend takes input."
		var swatches: Array[Node] = ground.find_children("*", "ColorRect", true, false)
		var ids: Array[StringName] = BiomeData.ids()
		if not ground._biome_note.visible or swatches.size() != ids.size():
			fail = "Missing or duplicate legend."
		else:
			for i: int in ids.size():
				var swatch := swatches[i] as ColorRect
				var label := swatch.get_parent().get_child(1) as Label
				var expected: Color = Color((BiomeData.tint(ids[i]) * TerrainGround.GROUND_BASE).linear_to_srgb(), 1.0)
				if label.text != BiomeData.display_name(ids[i]) or not swatch.color.is_equal_approx(expected):
					fail = "Wrong legend row for %s." % ids[i]
		ground.show_biomes(false)
		if ground._biome_note.visible or apron.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != before:
			fail = "F8 did not restore the apron and hide the legend."
	ground.free()
	return fail


func test_show_biomes_sets_biome_map() -> String:
	var ground := _ground()
	var mat := ground.material as ShaderMaterial
	var apron := ground.get_node("Apron") as MeshInstance3D
	var apron_mat := apron.material_override as ShaderMaterial
	var chunk: MeshInstance3D = ground._chunks[ground._chunk_of(Vector2i.ZERO)]
	var before: PackedColorArray = chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var fail: String = ""
	ground.show_biomes(true)
	if mat.get_shader_parameter("biome_map") != true or apron_mat.get_shader_parameter("biome_map") != true:
		fail = "show_biomes(true) did not set biome_map."
	ground._season_key = "stale"
	ground._process(0.0)
	if fail == "" and (ground._season_key == "stale" or mat.get_shader_parameter("biome_map") != true):
		fail = "A season update changed biome_map."
	if fail == "" and apron_mat != mat and apron_mat.get_shader_parameter("biome_map") != true:
		fail = "A season update changed the apron's biome_map."
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	dug[Vector2i.ZERO] = dug.get(Vector2i.ZERO, 0) + 1
	ground.show_dug(dug)
	if fail == "" and (mat.get_shader_parameter("biome_map") != true or apron_mat.get_shader_parameter("biome_map") != true):
		fail = "show_dug changed biome_map."
	ground.show_biomes(false)
	if fail == "" and chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != before:
		fail = "F8 did not restore play tints after digging."
	if fail == "" and (mat.get_shader_parameter("biome_map") != false or apron_mat.get_shader_parameter("biome_map") != false):
		fail = "show_biomes(false) left biome_map on."
	ground._season_key = "stale"
	ground._process(0.0)
	if fail == "" and (ground._season_key == "stale" or mat.get_shader_parameter("biome_map") != false):
		fail = "A season update turned biome_map back on."
	ground.free()
	return fail
