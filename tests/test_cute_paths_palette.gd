extends RefCounted


# Keep cleanup in the caller so an error inside a check cannot leak the mode.
func _in_mode(cute: bool, check: Callable) -> String:
	var previous: bool = CuteLook._command_line
	var config: ConfigFile = GameSettings._file
	var loaded: String = GameSettings._loaded_from
	GameSettings._file = ConfigFile.new()
	GameSettings._loaded_from = GameSettings.path
	CuteLook._command_line = cute
	var scope := Node3D.new()
	var result: Variant = check.call(scope)
	scope.free()
	CuteLook._command_line = previous
	GameSettings._file = config
	GameSettings._loaded_from = loaded
	return result if result is String else "Palette check did not finish"


func test_original_paths() -> String:
	return _in_mode(false, _check_original)


func test_paths_palette() -> String:
	return _in_mode(true, _check_cute)


func _check_original(scope: Node3D) -> String:
	var bands: Array[Array] = RoadSurface.bands(false)
	if CuteLook.enabled() or bands.size() != 5:
		return "Expected the original five road bands by default"
	if TerrainGround.ROAD_TINT != Color(0.716, 0.559, 0.323, 0.0) or TerrainGround.PLAZA_TINT != Color(0.8, 0.66, 0.42, 0.0):
		return "Original road or plaza paint changed"
	if bands[2][3] != TerrainGround.ROAD_TINT or bands[1][3] != Color(0.56, 0.42, 0.24, 0.0) or bands[0][3] != Color(0.84, 0.72, 0.5, 0.0):
		return "Original ribbon tints changed"
	var shader := load("res://assets/shaders/ground.gdshader") as Shader
	if not shader.code.contains("uniform float cute_amount = 0.0;") or not shader.code.contains("uniform vec4 base = vec4(0.6, 0.6, 0.6, 1.0);"):
		return "Ground shader defaults changed"
	if not shader.code.contains("ground = mix(ground, ground * 0.35 + season_tint.rgb * 0.65, season_tint.a);") or not shader.code.contains("ground *= 1.0 + surface_detail(world_at.xz) * COLOR.a * (1.0 - wall);"):
		return "Original ground shading changed"
	# Godot 4.7.2, pre-slice 7ebe7549. The middle row includes a stretched mitre.
	var line: Array = [Vector2(-2, 0), Vector2.ZERO, Vector2(0, 2)]
	var rows: Array[Array] = RoadSurface.samples(line, false)
	if rows.size() != 9 or not is_equal_approx(rows[4][1].length(), 1.4) or RoadSurface.reach_m(false) != 1.75:
		return "Original samples or clearance changed"
	var arrays: Array = RoadSurface.line_mesh(line, {}, null, false).surface_get_arrays(0)
	if arrays[Mesh.ARRAY_TEX_UV] != null or arrays[Mesh.ARRAY_VERTEX].size() != 480:
		return "Original ribbon format changed"
	# The flat first span runs east. Check every column boundary, lift and
	# packed vertex colour against the shipped cross section.
	var edges: Array[float] = [-1.75, -1.5, -1.35, 1.35, 1.5, 1.75]
	var lifts: Array[float] = [0.035, 0.045, 0.05, 0.045, 0.035]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var start: int = 0
	for i: int in bands.size():
		if not is_equal_approx(bands[i][0], edges[i]) or not is_equal_approx(bands[i][1], edges[i + 1]) or bands[i][2] != lifts[i]:
			return "Original band %d geometry changed" % i
		var tint: Color = bands[mini(i, 4 - i)][3]
		var finish: int = start + (288 if i == 2 else 48)
		var bounds := AABB(points[start], Vector3.ZERO)
		for k: int in range(start, finish):
			var delta: Color = colours[k] - tint
			if maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b))) > 1.0 / 255.0 or colours[k].a != 0.0:
				return "Original band %d vertex tint changed" % i
			if k < start + (36 if i == 2 else 6):
				bounds = bounds.expand(points[k])
		if not bounds.position.is_equal_approx(Vector3(-2, lifts[i], -edges[i + 1])) or not bounds.end.is_equal_approx(Vector3(-1.5, lifts[i], -edges[i])):
			return "Original band %d first span changed: %s" % [i, bounds]
		start = finish
	if not TerrainGround.ground_colour(&"farm", false).is_equal_approx(BiomeData.ground_tint(&"farm").srgb_to_linear()):
		return "Original biome multiplier changed"
	var ground: TerrainGround = _painted_ground(scope)
	if ground.surface_colour(Vector2(29, -10)) != TerrainGround.ROAD_TINT:
		return "Original road paint changed"
	var plaza := Color(TerrainGround.ROAD_TINT.lerp(TerrainGround.PLAZA_TINT, 0.9), 0.0)
	if not ground.surface_colour(Vector2(6, 32)).is_equal_approx(plaza):
		return "Original plaza paint changed"
	return ""


func _painted_ground(scope: Node3D) -> TerrainGround:
	var ground := TerrainGround.new()
	scope.add_child(ground)
	ground._tints.resize((2 * ground.half_m + 1) ** 2)
	ground._tints.fill(Color.WHITE)
	ground._paint_roads()
	return ground


func _check_cute(scope: Node3D) -> String:
	var ground: TerrainGround = _painted_ground(scope)
	ground._heights.resize(ground._tints.size())
	if ground.surface_colour(Vector2(6, 32)) != Color.WHITE:
		return "Plaza colour must come only from the shared field"
	if ground.surface_colour(Vector2(29, -10)) != Color.WHITE:
		return "Ribbon paint leaked onto terrain"
	for plaza: Dictionary in StationLayout.plazas():
		if RoadSurface.plaza_m(plaza) != StationLayout.plaza_radius(plaza) * 0.625:
			return "Expected a compact drawn plaza"
	if RoadSurface.plaza_m(StationLayout.plazas()[0]) != 3.75:
		return "Station Square should retain its six metre gameplay radius"
	if CuteLook.SAND != Color("#EBD6AA") or CuteLook.RIM != Color("#CFA978"):
		return "Packed sand or rim differs from the palette"
	if CuteLook.CLAY != Color("#D99A72") or CuteLook.BIOMES[&"badlands"] != Color8(201, 128, 106):
		return "Clay or badlands differs from the palette"
	if CuteLook.BIOMES[&"farm"] != Color8(143, 191, 122) or CuteLook.BIOMES[&"frost_flats"] != Color("#CCC5E1"):
		return "Lawn or frost differs from the palette"
	for id: StringName in CuteLook.BIOMES:
		if not TerrainGround.ground_colour(id, true).is_equal_approx(CuteLook.BIOMES[id].srgb_to_linear()):
			return "Ground swatch mismatch for %s" % id
	var bend: Array = [Vector2(-8, 0), Vector2.ZERO, Vector2(0, 8)]
	var curved: int = 0
	for row: Array in RoadSurface.samples(bend, true):
		var point: Vector2 = row[0]
		var side: Vector2 = row[1]
		if not is_equal_approx(side.length(), 1.0):
			return "A join stretches past the half width"
		if point.x < 0.0 and point.y > 0.0:
			curved += 1
	if curved < 4:
		return "Expected intermediate points through the bend"
	var mesh: ArrayMesh = RoadSurface.line_mesh(bend, {}, null, true)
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


func test_cute_geometry() -> String:
	return _in_mode(true, _check_geometry)


func _check_geometry(_scope: Node3D) -> String:
	var origin := Vector2.ZERO
	var end := Vector2(2, 0)
	for line: Array in [
		[Vector2(-10, 0), origin, Vector2(-9, 5)],
		[end, origin, end],
		[end, origin, Vector2(0, 2)],
		[origin, origin, end, end, Vector2(2, 8)],
		[origin, end],
		[Vector2(0, -2), origin],
	]:
		# A winding correction could hide an inside edge that runs backwards.
		var rows: Array[Array] = RoadSurface.samples(line, true)
		for i: int in range(1, rows.size()):
			var travel: Vector2 = rows[i][0] - rows[i - 1][0]
			var across: Vector2 = rows[i][1] - rows[i - 1][1]
			if travel != Vector2.ZERO and travel.length() <= across.length() * BiomeData.ROAD_HALF_M:
				return "Inner edge folded for %s" % [line]
		var mesh: ArrayMesh = RoadSurface.line_mesh(line, {}, null, true)
		if mesh == null:
			return "Missing ribbon for %s" % [line]
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var junction: bool = false
		for i: int in points.size():
			var at := Vector2(points[i].x, points[i].z)
			if not points[i].is_finite() or not normals[i].is_finite() or normals[i].y <= 0.0:
				return "Invalid vertex or normal for %s" % [line]
			if line.size() == 2 and at == origin and uv[i].is_equal_approx(Vector2(1, 1.5)):
				junction = true
		for i: int in range(0, points.size(), 3):
			# Godot's clockwise front faces.
			var face: Vector3 = (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
			if face.length() * 0.5 <= 1e-6 or face.y <= 0.0:
				return "Collapsed or inverted face for %s" % [line]
		# Four straight strips of eight quads, then 14 triangles per cap step.
		if line.size() == 2 and (not junction or points.size() != 4 * 48 + 2 * RoadSurface.CAP_STEPS * 42):
			return "Both capped roads must cover their shared centre"
		if line == [origin, end] and (mesh.get_aabb().position.x != -RoadSurface.reach_m(true) or mesh.get_aabb().end.x != end.x + RoadSurface.reach_m(true)):
			return "Dead end clearance differs from the cap radius"
	if RoadSurface.line_mesh([end, end], {}, null, true) != null:
		return "Coincident endpoints must produce no mesh"
	return ""


func test_cute_sky_and_haze() -> String:
	return _in_mode(true, _check_sky)


func _check_sky(scope: Node3D) -> String:
	var camera := Camera3D.new()
	var world := WorldEnvironment.new()
	var original := Environment.new()
	original.sky = Sky.new()
	var source := ProceduralSkyMaterial.new()
	original.sky.sky_material = source
	var before: Array[Color] = [source.sky_top_color, source.sky_horizon_color, source.ground_bottom_color, source.ground_horizon_color]
	world.environment = original
	scope.add_child(camera)
	scope.add_child(world)
	var sun := DayNight.new()
	scope.add_child(sun)
	sun.environment_node = world
	sun._ready()
	CuteLook.install(camera)
	var env: Environment = world.environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	if env == original or sky == source or sun._sky_material() != sky:
		return "Cute sky must leave the shipped resources untouched"
	if sky.sky_top_color != CuteLook.SKY or sky.sky_horizon_color != CuteLook.HORIZON:
		return "Installed gradient differs from the palette"
	# Force a season update to prove it writes only to the installed copy.
	sky.sky_top_color = Color.BLACK
	CuteLook._command_line = false
	sun._update_season_sky()
	if before != [source.sky_top_color, source.sky_horizon_color, source.ground_bottom_color, source.ground_horizon_color]:
		return "Installation or DayNight modified the source sky"
	var problem: String = ""
	if sky.sky_top_color != CuteLook.SKY or sky.sky_horizon_color != CuteLook.HORIZON:
		problem = "Sky gradient differs from the palette"
	elif not env.fog_enabled or env.fog_light_color != CuteLook.HAZE:
		problem = "Cute haze differs from the palette"
	elif sky.ground_bottom_color != CuteLook.FRAME or sky.ground_horizon_color != CuteLook.FRAME:
		problem = "Expected a warm frame below the horizon"
	elif env.fog_mode != Environment.FOG_MODE_DEPTH or env.fog_depth_begin < 60.0 or env.fog_density > 0.061 or env.fog_sky_affect != 0.0:
		problem = "Haze must be faint and confined to the distance"
	return problem


func _inset(image: Image, x: float, z: float) -> float:
	var p := Vector2i((Vector2(x, z) + RoadSurface.ORIGIN) * RoadSurface.SCALE)
	return image.get_pixelv(p).r * 2.0 - 1.0


func test_path_web() -> String:
	var field := PackedFloat32Array()
	field.resize(RoadSurface.SIDE * RoadSurface.SIDE)
	field.fill(-3.0)
	var active := PackedInt32Array()
	RoadSurface._stroke(field, active, Vector2(-10, 0), Vector2(10, 0), 1.5)
	RoadSurface._stroke(field, active, Vector2.ZERO, Vector2(0, 10), 1.5)
	RoadSurface._stroke(field, active, Vector2(-10, -3.6), Vector2(10, -3.6), 1.5)
	var image: Image = RoadSurface.close_field(field, active)
	if _inset(image, 1.6, 1.6) <= 0.0 or _inset(image, 2.1, 2.1) >= 0.0:
		return "Expected a rounded inner web at the T"
	if _inset(image, 0, 1.5) < 0.4 or _inset(image, 6, -1.8) < 0.4:
		return "A rim crosses the body or splits two close lanes"
	return ""


func test_drawn_destinations() -> String:
	for i: int in PathNetwork.paths().size():
		var path: Dictionary = PathNetwork.paths()[i]
		var original: Array = PathNetwork.lines()[i].duplicate()
		var line: Array = RoadSurface.drawing_line(i)
		if path.to == "landing_slab" and line.back() != Vector2(0, 102):
			return "Landing approach must reach the slab"
		var start: Vector2 = line.front()
		if path.from == "farm" and maxf(absf(start.x), absf(start.y)) != 12.0:
			return "Farm approach stops short"
		if PathNetwork.lines()[i] != original:
			return "Drawing changed a gameplay line"
	return ""


func test_ground_ready_and_rebuild() -> String:
	return _in_mode(true, _check_rebuild)


func _check_rebuild(scope: Node3D) -> String:
	var source := ShaderMaterial.new()
	source.shader = load("res://assets/shaders/ground.gdshader") as Shader
	var roads := RoadSurface.new()
	var ground := TerrainGround.new()
	ground.name = "Ground"
	ground.material = source
	ground.half_m = 8
	scope.add_child(roads)
	scope.add_child(ground)
	(Engine.get_main_loop() as SceneTree).root.add_child(scope)
	if ground.material == source or roads.material != ground.material or roads._mask == null:
		return "Roads did not wait for Ground's private material"
	var chunk: MeshInstance3D = ground._chunks[Vector2i(-8, -8)]
	if chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] != null:
		return "Terrain UVs conflict with road coverage"
	CuteLook._command_line = false
	var cell := Vector2i(0, 48)
	var old: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	GameState.dug[cell] = 1
	roads._on_terrain_changed()
	var cut: bool = _inset(roads._coverage_mask(), 1, 97) > 0.0
	GameState.dug = old
	roads._on_terrain_changed()
	if not cut or roads._dug != old or roads.material != ground.material or _inset(roads._coverage_mask(), 1, 97) > 0.0:
		return "A setting flip changed the active road mode"
	for pad: Rect2 in RoadSurface.pad_rects():
		var centre: Vector2 = pad.get_center()
		if _inset(roads._cuts, centre.x, centre.y) < 0.0:
			return "Missing marker cut at %s" % centre
	if _inset(roads._cuts, 0, 103) < 0.0 or _inset(roads._cuts, 0, 101) > 0.0:
		return "Mask must cut the slab but leave its approach"
	return ""
