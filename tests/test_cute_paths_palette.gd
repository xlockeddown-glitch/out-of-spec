extends RefCounted


func test_paths_palette() -> String:
	var previous: String = GameSettings.path
	GameSettings.path = "user://test_cute_paths_palette.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var problem: String = _check_original()
	GameSettings.set_cute_look(true)
	if problem.is_empty():
		problem = _check_cute()
	GameSettings.set_cute_look(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return problem


func _check_original() -> String:
	var bands: Array[Array] = RoadSurface.bands()
	if CuteLook.enabled() or bands.size() != 5:
		return "Expected the original five road bands by default"
	if TerrainGround.ROAD_TINT != Color(0.716, 0.559, 0.323, 0.0) or TerrainGround.PLAZA_TINT != Color(0.8, 0.66, 0.42, 0.0):
		return "Original road or plaza paint changed"
	if bands[2][3] != TerrainGround.ROAD_TINT or bands[1][3] != Color(0.56, 0.42, 0.24, 0.0) or bands[0][3] != Color(0.84, 0.72, 0.5, 0.0):
		return "Original ribbon tints changed"
	var shader := load("res://assets/shaders/ground.gdshader") as Shader
	if not shader.code.contains("uniform float cute_amount = 0.0;") or not shader.code.contains("uniform vec4 base = vec4(0.6, 0.6, 0.6, 1.0);"):
		return "Ground shader defaults changed"
	return ""


func _check_cute() -> String:
	if CuteLook.SAND != Color("#EBD6AA") or CuteLook.RIM != Color("#CFA978"):
		return "Packed sand or rim differs from the palette"
	if CuteLook.CLAY != Color("#D99A72") or CuteLook.BIOMES[&"badlands"] != Color("#C9806A"):
		return "Clay or badlands differs from the palette"
	if CuteLook.BIOMES[&"farm"] != Color("#8FBF7A") or CuteLook.BIOMES[&"frost_flats"] != Color("#CCC5E1"):
		return "Lawn or frost differs from the palette"
	for id: StringName in CuteLook.BIOMES:
		if not TerrainGround.ground_colour(id).is_equal_approx(CuteLook.BIOMES[id].srgb_to_linear()):
			return "Ground swatch mismatch for %s" % id
	var bend: Array = [Vector2(-8, 0), Vector2.ZERO, Vector2(0, 8)]
	var curved: int = 0
	for row: Array in RoadSurface.samples(bend):
		var point: Vector2 = row[0]
		var side: Vector2 = row[1]
		if not is_equal_approx(side.length(), 1.0):
			return "A join stretches past the half width"
		if point.x < 0.0 and point.y > 0.0:
			curved += 1
	if curved < 4:
		return "Expected intermediate points through the bend"
	var mesh: ArrayMesh = RoadSurface.line_mesh(bend, {})
	var colours: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for swatch: Color in [CuteLook.SAND, CuteLook.RIM]:
		var found: bool = false
		var target: Color = swatch.srgb_to_linear()
		for colour: Color in colours:
			# ArrayMesh stores linear colours in unsigned bytes.
			var delta := Vector3(colour.r - target.r, colour.g - target.g, colour.b - target.b).abs()
			if delta[delta.max_axis_index()] <= 1.0 / 255.0:
				found = colour.r > colour.g and colour.g > colour.b
				break
		if not found:
			return "Missing warm ribbon swatch %s" % swatch
	return ""


func test_cute_sky_and_haze() -> String:
	var previous: bool = CuteLook._command_line
	CuteLook._command_line = true
	var scope := Node3D.new()
	var camera := Camera3D.new()
	var world := WorldEnvironment.new()
	var original := Environment.new()
	original.sky = Sky.new()
	original.sky.sky_material = ProceduralSkyMaterial.new()
	world.environment = original
	scope.add_child(camera)
	scope.add_child(world)
	CuteLook.install(camera)
	var env: Environment = world.environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var problem: String = ""
	if env == original or sky == original.sky.sky_material:
		problem = "Cute sky must leave the shipped resources untouched"
	elif sky.sky_top_color != CuteLook.SKY or sky.sky_horizon_color != CuteLook.HORIZON:
		problem = "Sky gradient differs from the palette"
	elif not env.fog_enabled or env.fog_light_color != CuteLook.HAZE:
		problem = "Cute haze differs from the palette"
	elif sky.ground_bottom_color != CuteLook.FRAME or sky.ground_horizon_color != CuteLook.FRAME:
		problem = "Expected a warm frame below the horizon"
	elif env.fog_mode != Environment.FOG_MODE_DEPTH or env.fog_depth_begin < 60.0 or env.fog_density > 0.061 or env.fog_sky_affect != 0.0:
		problem = "Haze must be faint and confined to the distance"
	scope.free()
	CuteLook._command_line = previous
	return problem
