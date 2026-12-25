extends RefCounted


# Keep cleanup in the caller so an error inside a check cannot leak the look.
const LookHelper: GDScript = preload("res://tests/helpers/look.gd")

func _in_look(check: Callable) -> String:
	var previous: int = CuteLook._forced
	var config: ConfigFile = GameSettings._file
	var loaded: String = GameSettings._loaded_from
	GameSettings._file = ConfigFile.new()
	GameSettings._loaded_from = GameSettings.path
	CuteLook._forced = 1
	LookHelper.forget_models()
	var scope := Node3D.new()
	var result: Variant = check.call(scope)
	scope.free()
	CuteLook._forced = previous
	LookHelper.forget_models()
	GameSettings._file = config
	GameSettings._loaded_from = loaded
	return result if result is String else "Palette check did not finish"


## The older five-band road, asked for by argument: it goes together with that argument.
func test_original_road_math() -> String:
	return _in_look(_check_original)


func test_cute_ribbon() -> String:
	return _in_look(_check_ribbon)


func test_paths_palette() -> String:
	return _in_look(_check_cute)


func _check_original(scope: Node3D) -> String:
	var bands: Array[Array] = RoadSurface.bands(false)
	if bands.size() != 5:
		return "Expected the original five road bands"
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
		var fault: String = _check_band_rows(points.slice(start, finish), edges[i], edges[i + 1], lifts[i])
		if fault != "":
			return "Original band %d: %s" % [i, fault]
		start = finish
	if not TerrainGround.ground_colour(&"farm", false).is_equal_approx(BiomeData.ground_tint(&"farm").srgb_to_linear()):
		return "Original biome multiplier changed"
	var ground: TerrainGround = _painted_ground(scope, false)
	if ground.surface_colour(Vector2(29, -10)) != TerrainGround.ROAD_TINT:
		return "Original road paint changed"
	var plaza := Color(TerrainGround.ROAD_TINT.lerp(TerrainGround.PLAZA_TINT, 0.9), 0.0)
	if not ground.surface_colour(Vector2(6, 32)).is_equal_approx(plaza):
		return "Original plaza paint changed"
	return ""


## Every vertex of an original band sits on one of the bent line's nine sample rows, between
## the band's two edges, and every row reaches both edges. Row 4 is the stretched mitre.
func _check_band_rows(points: PackedVector3Array, from: float, to: float, lift: float) -> String:
	var low := PackedFloat32Array()
	var high := PackedFloat32Array()
	low.resize(9)
	low.fill(INF)
	high.resize(9)
	high.fill(-INF)
	for vertex: Vector3 in points:
		var flat := Vector2(vertex.x, vertex.z)
		var found: bool = false
		for row: int in 9:
			var at := Vector2(minf(0.5 * row - 2.0, 0.0), maxf(0.5 * row - 2.0, 0.0))
			var side := Vector2.UP if row < 4 else Vector2.RIGHT
			if row == 4:
				side = Vector2(1, -1).normalized() * 1.4
			var s: float = (flat - at).dot(side) / side.length_squared()
			if flat.distance_to(at + side * s) < 0.001 and s > from - 0.001 and s < to + 0.001:
				found = true
				low[row] = minf(low[row], s)
				high[row] = maxf(high[row], s)
		if not found or absf(vertex.y - lift) > 0.001:
			return "vertex %s is off the sample rows" % vertex
	for row: int in 9:
		if absf(low[row] - from) > 0.001 or absf(high[row] - to) > 0.001:
			return "row %d spans %.3f to %.3f" % [row, low[row], high[row]]
	return ""


## The same bent line as the original road's. Its two spans are too short for a rounded bend, so
## each is a road of its own: five sample rows and a round cap at either end.
func _check_ribbon(_scope: Node3D) -> String:
	var bands: Array[Array] = RoadSurface.bands(true)
	if bands != [[-1.5, 1.5, 0.05, CuteLook.SAND.srgb_to_linear()]] or RoadSurface.reach_m(true) != 1.5:
		return "The road's one band or its clearance changed: %s" % [bands]
	var line: Array = [Vector2(-2, 0), Vector2.ZERO, Vector2(0, 2)]
	var arrays: Array = RoadSurface.line_mesh(line, {}, null, true).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# Each span: 4 strips of 8 quads, and 6 steps of 14 triangles in each cap.
	if points.size() != 2 * (4 * 48 + 2 * 6 * 42):
		return "The ribbon has %d vertices" % points.size()
	var half: int = points.size() / 2
	for span: int in 2:
		var fault: String = _check_span(points.slice(span * half, (span + 1) * half),
				(arrays[Mesh.ARRAY_COLOR] as PackedColorArray).slice(span * half, (span + 1) * half),
				(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).slice(span * half, (span + 1) * half),
				line[span], line[span + 1])
		if fault != "":
			return "Span %d: %s" % [span, fault]
	return ""


## Every vertex of a two metre span, against the written cross section: metres from the middle line,
## and the swatch there. Every place of the straight part and of both caps has to be reached.
func _check_span(points: PackedVector3Array, colours: PackedColorArray, uv: PackedVector2Array,
		from: Vector2, to: Vector2) -> String:
	var section: Dictionary[float, Color] = {
		0.0: CuteLook.SAND, 0.45: CuteLook.SAND, 1.16: CuteLook.SAND, 1.26: CuteLook.RIM, 1.5: CuteLook.CLAY,
	}
	var along: Vector2 = (to - from).normalized()
	var wanted: Dictionary[String, bool] = {}
	for offset: float in section:
		for row: int in 5:
			for sign_of: int in [-1, 1]:
				wanted["%.2f row %.1f" % [offset * sign_of + 0.0, row * 0.5]] = false
		for step: int in range(-5, 6):
			if offset > 0.0:
				wanted["%.2f start %d" % [offset, step * 15]] = false
				wanted["%.2f end %d" % [offset, step * 15]] = false
	for i: int in points.size():
		var flat := Vector2(points[i].x, points[i].z) - from
		var t: float = flat.dot(along)
		var s: float = flat.dot(along.orthogonal())
		var past: float = t if t < 0.0 else maxf(t - 2.0, 0.0)
		var offset: float = Vector2(past, s).length()
		var found: float = -1.0
		for written: float in section:
			if absf(offset - written) < 0.001:
				found = written
		if found < 0.0:
			return "vertex %s lies %.3f m from the middle" % [points[i], offset]
		var key: String = "%.2f row %.1f" % [found * (1.0 if s > -0.0005 else -1.0) + 0.0, t]
		if absf(past) > 0.0005:
			key = "%.2f %s %d" % [found, "start" if past < 0.0 else "end", roundi(rad_to_deg(atan2(s, absf(past))))]
		if not wanted.has(key):
			return "vertex %s is off the sample rows (%s)" % [points[i], key]
		wanted[key] = true
		# Highest in the middle, 2.5 cm over the ground at the edge.
		if absf(points[i].y - (0.025 + 0.055 * (1.0 - found * found / 2.25))) > 0.001:
			return "vertex %s has the wrong lift" % points[i]
		var tint: Color = section[found].srgb_to_linear()
		var delta := Vector4(colours[i].r - tint.r, colours[i].g - tint.g, colours[i].b - tint.b, colours[i].a - 1.0).abs()
		if delta[delta.max_axis_index()] > 1.0 / 255.0:
			return "%.2f m from the middle is painted %s, not %s" % [found, colours[i], tint]
		if not uv[i].is_equal_approx(Vector2(0.0 if found == 1.5 else 1.0, 1.5 - found)):
			return "%.2f m from the middle has the coverage %s" % [found, uv[i]]
	for key: String in wanted:
		if not wanted[key]:
			return "nothing at %s" % key
	return ""


func _painted_ground(scope: Node3D, cute: bool) -> TerrainGround:
	var ground := TerrainGround.new()
	ground.cute = cute
	scope.add_child(ground)
	ground._tints.resize((2 * ground.half_m + 1) ** 2)
	ground._tints.fill(Color.WHITE)
	ground._paint_roads()
	return ground


func _check_cute(scope: Node3D) -> String:
	var ground: TerrainGround = _painted_ground(scope, true)
	ground._heights.resize(ground._tints.size())
	if ground.surface_colour(Vector2(6, 32)) != Color.WHITE:
		return "Plaza colour must come only from the shared field"
	if ground.surface_colour(Vector2(29, -10)) != Color.WHITE:
		return "Ribbon paint leaked onto terrain"
	for plaza: Dictionary in StationLayout.plazas():
		if DrawnPaths.plaza_m(plaza) != StationLayout.plaza_radius(plaza) * 0.625:
			return "Expected a compact drawn plaza"
	if DrawnPaths.plaza_m(StationLayout.plazas()[0]) != 3.75:
		return "Station Square should retain its six metre gameplay radius"
	if CuteLook.SAND != Color("#F0CD8C") or CuteLook.RIM != Color("#C58F55"):
		return "Packed sand or rim differs from the palette"
	if CuteLook.CLAY != Color("#D98F62") or CuteLook.BIOMES[&"badlands"] != Color("#C47058"):
		return "Clay or badlands differs from the palette"
	if CuteLook.BIOMES[&"farm"] != Color("#75B660") or CuteLook.BIOMES[&"frost_flats"] != Color("#B9B9E4"):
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
	return _in_look(_check_geometry)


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
	var elapsed := GameClock.elapsed_days
	var problem := _in_look(_check_sky)
	GameClock.elapsed_days = elapsed
	return problem


func test_one_install_after_repeated_calls() -> String:
	return _in_look(_check_repeated_install)


## A later call may not tint the light twice or add a post, nor may a second scene that is given
## the same Environment after the first one is gone.
func _check_repeated_install(scope: Node3D) -> String:
	var original := Environment.new()
	original.ambient_light_color = Color(0.2, 0.4, 0.6)
	original.sky = Sky.new()
	var source := ProceduralSkyMaterial.new()
	original.sky.sky_material = source
	var lighting: Array = _lighting(original)
	var colours: Array[Color] = _sky_colours(source)
	for scene: int in 2:
		var place := Node3D.new()
		var camera := Camera3D.new()
		var world := WorldEnvironment.new()
		var sun := DirectionalLight3D.new()
		world.environment = original
		for part: Node in [camera, world, sun]:
			place.add_child(part)
		scope.add_child(place)
		var first: Array = []
		for again: int in 3:
			CuteLook.install(camera)
			var env: Environment = world.environment
			if camera.get_child_count() != 1 or not camera.has_node("CutePost"):
				return "Scene %d has %d camera children after install %d" % [scene, camera.get_child_count(), again + 1]
			if not env.ambient_light_color.is_equal_approx(Color(0.2, 0.4, 0.6).lerp(CuteLook.AMBIENT, 0.15)):
				return "Scene %d has the ambient tint %s after install %d" % [scene, env.ambient_light_color, again + 1]
			var now: Array = [env, camera.get_child(0), sun.light_color, sun.shadow_blur]
			now += _lighting(env) + _sky_colours(env.sky.sky_material)
			if again == 0:
				first = now
			elif now != first:
				return "Install %d changed scene %d again" % [again + 1, scene]
			if env == original or env.sky == original.sky or env.sky.sky_material == source:
				return "Scene %d draws with the shared Environment or sky" % scene
			if _lighting(original) != lighting or _sky_colours(source) != colours:
				return "Install changed the shared Environment or sky"
		place.free()
	return ""


func _sky_colours(sky: ProceduralSkyMaterial) -> Array[Color]:
	return [sky.sky_top_color, sky.sky_horizon_color, sky.ground_bottom_color, sky.ground_horizon_color]


func test_cute_cave_lighting() -> String:
	return _in_look(_check_caves)


func _check_caves(scope: Node3D) -> String:
	for scene: String in ["basalt_tunnels", "olympus_caves"]:
		var cave := (load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate()
		scope.add_child(cave)
		var world := cave.get_node("WorldView/WorldViewport/World")
		var environment := world.get_node("WorldEnvironment") as WorldEnvironment
		var original := environment.environment
		CuteLook.install(world.get_node("IsoCamera") as Camera3D)
		var env := environment.environment
		if env == original or env.fog_enabled or env.ambient_light_energy != original.ambient_light_energy:
			return "%s gained outdoor fog or changed ambient brightness" % scene
		if not env.adjustment_enabled or not is_equal_approx(env.adjustment_contrast, 1.0):
			return "%s lost neutral contrast" % scene
		cave.free()
	return ""


func _lighting(env: Environment) -> Array:
	return [env.sky, env.sky.sky_material, env.ambient_light_color, env.ambient_light_sky_contribution,
		env.adjustment_enabled, env.adjustment_saturation, env.adjustment_contrast, env.fog_enabled,
		env.fog_light_color, env.fog_density, env.ssao_enabled, env.glow_bloom]


func _check_sky(scope: Node3D) -> String:
	var camera := Camera3D.new()
	var world := WorldEnvironment.new()
	var original := Environment.new()
	original.adjustment_saturation = 0.85
	original.adjustment_contrast = 1.05
	original.sky = Sky.new()
	var source := ProceduralSkyMaterial.new()
	original.sky.sky_material = source
	var lighting := _lighting(original)
	var before: Array[Color] = _sky_colours(source)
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
	if _lighting(original) != lighting:
		return "Install changed the shared Environment"
	if env == original or sky == source or sun._sky_material() != sky:
		return "Cute sky must leave the shipped resources untouched"
	if sky.sky_top_color != Color("#82BCEC") or sky.sky_horizon_color != Color("#FFC9A3"):
		return "Installed gradient differs from the palette"
	if sun.light_color != Color("#FFE6BF") or not env.ambient_light_color.is_equal_approx(original.ambient_light_color.lerp(CuteLook.AMBIENT, 0.15)):
		return "Cute sunlight or ambient tint missing"
	# Force a season update to prove it writes only to the installed copy.
	sky.sky_top_color = Color.BLACK
	LookHelper.forget_models()
	for hour: float in [12.0, 19.5, 0.0, 12.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
		sun._process(0.0)
		if not env.adjustment_enabled or not is_equal_approx(env.adjustment_saturation, 1.1) or not is_equal_approx(env.adjustment_contrast, 1.0):
			return "Lost the cute colour adjustment at hour %s" % hour
		if hour == 12.0 and not sun.light_color.is_equal_approx(DayNight.COLOR_HIGH_SUN.lerp(CuteLook.SUN, 0.5)):
			return "DayNight lost the warm noon tint"
		if hour == 19.5 and not sun.light_color.is_equal_approx(DayNight.COLOR_LOW_SUN):
			return "Cute lighting changed dusk"
		if hour == 0.0 and (sun.light_color != DayNight.COLOR_MOON or not is_equal_approx(env.ambient_light_energy, sun.min_ambient)):
			return "Cute lighting changed the moon or night ambient floor"
	if before != _sky_colours(source):
		return "Installation or DayNight modified the source sky"
	var problem: String = ""
	if sky.sky_top_color != CuteLook.SKY or sky.sky_horizon_color != CuteLook.HORIZON:
		problem = "Sky gradient differs from the palette"
	elif not env.fog_enabled or env.fog_light_color != Color("#E3BCA9"):
		problem = "Cute haze differs from the palette"
	elif sky.ground_bottom_color != CuteLook.FRAME or sky.ground_horizon_color != CuteLook.FRAME:
		problem = "Expected a warm frame below the horizon"
	elif env.fog_mode != Environment.FOG_MODE_DEPTH or env.fog_depth_begin < 60.0 or not is_equal_approx(env.fog_density, 0.04) or env.fog_sky_affect != 0.0:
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
	if DrawnPaths.plaza_m({"radius_m": 4}) != 3.0:
		return "Small plazas need a 3 m minimum"
	# Each line stops one half width short of its target, so its round end fills the doorstep.
	var half: float = DrawnPaths.SPUR_HALF_M
	var ends := {
		"cal_lab": LandMeasure.AIRLOCK + Vector2.ONE.normalized() * half,
		"bram_bay": Vector2(18.4 + half, -3.3),
		"notice_board": PathNetwork.node_at("notice_board") + Vector2(0, 0.25 + half),
		"badlands": PathNetwork.node_at("badlands") - Vector2(BiomeData.PAD_HALF_M + half, 0),
		"frost_flats": Vector2(0, -76 + half),
		"shuttle_terminal": LandingDressing.TERMINAL_AT - Vector2(0, LandingDressing.TERMINAL_HALF.y + half),
	}
	for i: int in PathNetwork.paths().size():
		var path: Dictionary = PathNetwork.paths()[i]
		var original: Array = PathNetwork.lines()[i].duplicate()
		var line: Array = DrawnPaths.line(i)
		if ends.has(path.to):
			if not (line.back() as Vector2).is_equal_approx(ends[path.to]):
				return "Wrong landing at %s: %s" % [path.to, line.back()]
			ends.erase(path.to)
		if path.from == "farm" and path.to == "gate_north" and line.front() != Vector2(9.4, -12 - BiomeData.ROAD_HALF_M):
			return "North-east farm path missed the north face"
		if path.to == "landing_slab" and line.back() != Vector2(0, 102 - BiomeData.ROAD_HALF_M):
			return "Landing approach must reach the slab"
		var start: Vector2 = line.front()
		if path.from == "farm" and not is_equal_approx(maxf(absf(start.x), absf(start.y)), 12.0 + BiomeData.ROAD_HALF_M):
			return "Farm approach stops short"
		if PathNetwork.lines()[i] != original:
			return "Drawing changed a gameplay line"
	return "" if ends.is_empty() else "Missing destinations"


func test_ground_ready_and_rebuild() -> String:
	GameState.new_farm()
	var result: String = _in_look(_check_rebuild)
	GameState.new_farm()
	return result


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
	var field: Image = ground.material.get_shader_parameter("path_field").get_image()
	for at: Vector2 in [Vector2(22.9, 11.4), Vector2(19.25, -3), Vector2(1.5, 18.25), Vector2(66.5, 21), Vector2(0, -75.5), Vector2(7.5, 99)]:
		if _inset(field, at.x, at.y) < 0.15 or _inset(roads._cuts, at.x, at.y) > 0.0:
			return "Missing visible cap at %s" % at
	if _inset(field, 2.25, 32) <= 0.0 or _inset(field, 2, 32) >= 0.0:
		return "Station Square must cross the west radius at 3.75 m"
	LookHelper.forget_models()
	# The drawn extension beyond the protected road is diggable.
	var cell := Vector3i(0, 0, 50)
	if _inset(field, 0.5, 101) < 0.3 or _inset(roads._coverage_mask(), 0.5, 101) > 0.0:
		return "Expected paving before digging"
	var problem: String = GameState.dig(cell)
	if problem != "":
		return "Dig on approach failed: " + problem
	var saved: Dictionary = GameState.farm_to_dict()
	var cut: bool = _inset(roads._coverage_mask(), 0.5, 101) > 0.0
	problem = GameState.fill(cell)
	if problem != "" or not cut or roads.material != ground.material or _inset(roads._coverage_mask(), 0.5, 101) > 0.0:
		return "Dig and fill must hide and restore the active paving"
	var filled: PackedByteArray = FarmSync.capture()
	if GameState.farm_from_dict(saved) != "" or _inset(roads._coverage_mask(), 0.5, 101) <= 0.0:
		return "Loading the pit should hide the approach"
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	problem = FarmSync.update(filled)
	FarmCommands.guest = was_guest
	if problem != "" or _inset(roads._coverage_mask(), 0.5, 101) > 0.0:
		return "Guest fill did not restore the approach " + problem
	for pad: Rect2 in RoadSurface.pad_rects():
		var centre: Vector2 = pad.get_center()
		if _inset(roads._cuts, centre.x, centre.y) < 0.0:
			return "Missing marker cut at %s" % centre
	if _inset(roads._cuts, 0, 103) < 0.0 or _inset(roads._cuts, 0, 101) > 0.0:
		return "Mask must cut the slab but leave its approach"
	# A second scene over the same shared material, then one more after that is gone.
	var used: Array[Material] = [source, ground.material]
	for again: int in 2:
		var fresh := Node3D.new()
		var other := TerrainGround.new()
		other.name = "Ground"
		other.material = source
		other.half_m = 8
		var paving := RoadSurface.new()
		fresh.add_child(other)
		fresh.add_child(paving)
		scope.add_child(fresh)
		if used.has(other.material) or paving.material != other.material:
			return "Scene %d has no ground material of its own" % (again + 2)
		if paving._mask == null or paving._mask == roads._mask or paving.get_child_count() != 0:
			return "Scene %d has no paving mask of its own, or ribbons" % (again + 2)
		var paved: Texture2D = other.material.get_shader_parameter("path_field")
		if paved == null or _inset(paved.get_image(), 2.25, 32) <= 0.0 or _inset(paved.get_image(), 2, 32) >= 0.0:
			return "Scene %d has no paving" % (again + 2)
		if source.get_shader_parameter("path_field") != null:
			return "The shared ground material was painted"
		used.append(other.material)
		fresh.free()
	if ground.material.get_shader_parameter("path_field") == null or roads.material != ground.material:
		return "The first scene lost its paving with the others"
	return ""


## The shader's own swatches are written as numbers with the hex beside them.
func test_shader_swatches_match_their_hex() -> String:
	var code := (load("res://assets/shaders/ground.gdshader") as Shader).code
	var swatch := RegEx.create_from_string("uniform vec4 (\\w+) : source_color = vec4\\(([^)]+)\\); // (#\\w{6})")
	var seen: Dictionary[String, Color] = {}
	for found: RegExMatch in swatch.search_all(code):
		var part := found.get_string(2).split_floats(",")
		var color := Color(part[0], part[1], part[2], part[3])
		if not color.is_equal_approx(Color(found.get_string(3))) and color.to_html(false) != Color(found.get_string(3)).to_html(false):
			return "%s differs from the hex beside it" % found.get_string(1)
		seen[found.get_string(1)] = color
	for name: String in ["cute_clay", "soil_brown", "soil_rust", "soil_rose", "soil_tilled"]:
		if not seen.has(name):
			return "No swatch found for %s" % name
	if seen["cute_clay"].to_html(false) != CuteLook.CLAY.to_html(false):
		return "The shader's clay differs from CuteLook.CLAY"
	return ""


func test_switched_off_adjustments_stay_off() -> String:
	return _in_look(_check_adjustments)


func _check_adjustments(scope: Node3D) -> String:
	for was_on: bool in [false, true]:
		var holder := WorldEnvironment.new()
		holder.environment = Environment.new()
		holder.environment.adjustment_enabled = was_on
		holder.environment.adjustment_brightness = 0.7
		holder.environment.adjustment_color_correction = GradientTexture1D.new()
		var place := Node3D.new()
		var camera := Camera3D.new()
		place.add_child(holder)
		place.add_child(camera)
		scope.add_child(place)
		CuteLook.install(camera)
		var env := holder.environment
		if not is_equal_approx(env.adjustment_brightness, 0.7 if was_on else 1.0) or (env.adjustment_color_correction != null) != was_on:
			return "Brightness or colour table wrong when adjustments were on=%s" % was_on
		place.free()
	return ""
