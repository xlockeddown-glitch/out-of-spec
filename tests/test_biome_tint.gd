extends RefCounted
## The ground's normal look leans toward its biome (biomes.md section 6, step 5).
## Heights never change, so the land hashes (test_hills, test_land_240) stay frozen.

## Each biome's ground, written down (sRGB).
const SWATCHES: Dictionary[StringName, Color] = {
	&"farm": Color("#75B660"),
	&"badlands": Color("#C47058"),
	&"basalt_ridge": Color("#806883"),
	&"frost_flats": Color("#B9B9E4"),
	&"landing_field": Color("#D98F62"),
	&"lab_quarter": Color("#D6A787"),
}
## The biomes by the shader's color list, and by the channel of the map that has each one's share.
const SHADER_ORDER: Array[StringName] = [&"badlands", &"frost_flats", &"farm", &"basalt_ridge", &"landing_field", &"lab_quarter"]
## The least the grounds on the two sides of a biome edge differ on screen (linear, summed over the channels).
const MIN_NEIGHBOUR_GAP: float = 0.12

## The most a neighbouring pair of points (1 m apart) may differ in any channel of the
## biome multiplier: no hard line at a biome edge [PLACEHOLDER].
const STEP_MAX: float = 0.08


func _ground() -> TerrainGround:
	var ground := TerrainGround.new()
	ground._ready()
	return ground


func _distance(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _spokes() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in BiomeData.ids():
		if BiomeData.biome(id).get("role") != "hub":
			out.append(id)
	return out


func test_deep_in_each_biome_the_tint_leans_to_its_colour() -> String:
	var ground := _ground()
	var fail: String = ""
	for id: StringName in _spokes():
		var at := Vector2i(BiomeData.centre(id).round())
		if BiomeData.biome_at(Vector2(at)) != id:
			fail = "The centre of %s is not in it." % id
			break
		var plain: Color = ground._tint(Terrain.natural(at))
		var got: Color = ground._tints[ground._index(at.x, at.y)]
		var want: Color = SWATCHES[id].srgb_to_linear()
		if _distance(got, want) >= _distance(plain, want):
			fail = "The ground at the centre of %s is no nearer its colour than the height tint." % id
			break
		# Deep in, the lean is the biome's full strength, not a trace of it.
		var full: Color = plain * want
		if _distance(got, full) > 0.02:
			fail = "The ground at the centre of %s does not lean the full way." % id
			break
	ground.free()
	return fail


func test_the_farm_centre_is_the_green_ground() -> String:
	var ground := _ground()
	var fail: String = ""
	for at: Vector2i in [Vector2i(0, 0), Vector2i(6, -5), Vector2i(-10, 8)]:
		var got: Color = ground._tints[ground._index(at.x, at.y)]
		var want: Color = ground._tint(Terrain.natural(at)) * SWATCHES[&"farm"].srgb_to_linear()
		if _distance(got, want) > 0.02:
			fail = "The farm tint at %s is not the farm green." % at
	ground.free()
	return fail


func test_no_hard_step_across_a_biome_edge() -> String:
	var ground := _ground()
	var lean: PackedColorArray = ground._biome_lean()
	var fail: String = ""
	for id: StringName in _spokes():
		var centre: Vector2 = BiomeData.centre(id)
		var crossed: bool = false
		var last_id: StringName = &""
		var last: Color
		# From the farm out past the biome's centre, a metre at a time.
		var steps: int = int(centre.length() * 1.5)
		for i: int in steps + 1:
			var at := Vector2i((centre.normalized() * i).round())
			if absi(at.x) > Terrain.HALF_M or absi(at.y) > Terrain.HALF_M:
				break
			var here: Color = lean[ground._index(at.x, at.y)]
			var here_id: StringName = BiomeData.biome_at(Vector2(at))
			if last_id != &"" and here_id != last_id:
				crossed = true
				var gap: float = _distance(SWATCHES[here_id].srgb_to_linear() * TerrainGround.GROUND_BASE, SWATCHES[last_id].srgb_to_linear() * TerrainGround.GROUND_BASE)
				if gap < MIN_NEIGHBOUR_GAP:
					fail = "%s and %s meet and differ by only %.3f" % [last_id, here_id, gap]
			if last_id != &"" and maxf(absf(here.r - last.r), maxf(absf(here.g - last.g), absf(here.b - last.b))) > STEP_MAX:
				fail = "A hard step on the way to %s at %s." % [id, at]
			last_id = here_id
			last = here
		if not crossed and fail == "":
			fail = "The line to %s crossed no biome edge." % id
		if fail != "":
			break
	ground.free()
	return fail


func test_every_biome_has_its_written_swatch() -> String:
	for id: StringName in BiomeData.ids():
		if not SWATCHES.has(id):
			return "%s has no swatch written down here" % id
		var got: Color = TerrainGround.ground_colour(id)
		if not got.is_equal_approx(SWATCHES[id].srgb_to_linear()):
			return "The ground of %s is %s, not %s" % [id, got.linear_to_srgb().to_html(false), SWATCHES[id].to_html(false)]
	return "" if CuteLook.BIOMES.size() == SWATCHES.size() else "A swatch belongs to no biome"


## The shader mixes the swatches itself, by two maps with a point every 4 m: each biome's middle is wholly its own,
## and no share jumps from one map point to the next (a hard edge jumps by 1, the 3 by 3 blur by a third).
func test_the_shader_gets_the_swatches_and_soft_maps() -> String:
	var ground := TerrainGround.new()
	var shared := ShaderMaterial.new()
	shared.shader = load("res://assets/shaders/ground.gdshader") as Shader
	ground.material = shared
	ground._ready()
	var fail: String = _maps_fault(ground.material as ShaderMaterial)
	if fail == "" and shared.get_shader_parameter("biome_colours") != null:
		fail = "The ground painted the material it was given, not its own copy"
	ground.free()
	return fail


func _maps_fault(shader: ShaderMaterial) -> String:
	if shader.get_shader_parameter("cute_amount") != 1.0:
		return "The ground does not ask for the painted field"
	var painted: PackedVector3Array = shader.get_shader_parameter("biome_colours")
	if painted.size() != SHADER_ORDER.size():
		return "The shader has %d swatches" % painted.size()
	var near: Image = (shader.get_shader_parameter("detail_map") as Texture2D).get_image()
	var far: Image = (shader.get_shader_parameter("kind_map") as Texture2D).get_image()
	for n: int in SHADER_ORDER.size():
		var id: StringName = SHADER_ORDER[n]
		var want: Color = SWATCHES[id].srgb_to_linear()
		if not painted[n].is_equal_approx(Vector3(want.r, want.g, want.b)):
			return "The shader paints %s with %s" % [id, painted[n]]
		var at := Vector2i(((BiomeData.centre(id) + Vector2.ONE * Terrain.HALF_M) / TerrainGround.BIOME_STEP_M).round())
		for other: int in SHADER_ORDER.size():
			var share: float = (near if other < 3 else far).get_pixelv(at)[other % 3]
			if share != (1.0 if other == n else 0.0):
				return "The middle of %s is %.2f %s" % [id, share, SHADER_ORDER[other]]
	for map: Image in [near, far]:
		for y: int in map.get_height():
			for x: int in map.get_width():
				for next: Vector2i in [Vector2i(mini(x + 1, map.get_width() - 1), y), Vector2i(x, mini(y + 1, map.get_height() - 1))]:
					for c: int in 3:
						if absf(map.get_pixel(x, y)[c] - map.get_pixelv(next)[c]) > 0.35:
							return "A hard edge between map points %s and %s" % [Vector2i(x, y), next]
	return ""


func test_the_overlay_stays_pure_and_off_returns_the_new_tints() -> String:
	var ground := _ground()
	var at := Vector2i(BiomeData.centre(&"basalt_ridge").round())
	var before: Color = ground._tints[ground._index(at.x, at.y)]
	ground.show_biomes(true)
	var fail: String = ""
	var chunk: Vector2i = ground._chunk_of(at)
	var colours: PackedColorArray = (ground._chunks[chunk].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var shown: Color = colours[(at.x - chunk.x) * (TerrainGround.CHUNK_M + 1) + (at.y - chunk.y)]
	if _distance(shown, BiomeData.tint(&"basalt_ridge")) > 0.02:
		fail = "The overlay is not the pure biome colour."
	ground.show_biomes(false)
	if ground._tints[ground._index(at.x, at.y)] != before:
		fail = "The normal tint did not come back."
	colours = (ground._chunks[chunk].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	shown = colours[(at.x - chunk.x) * (TerrainGround.CHUNK_M + 1) + (at.y - chunk.y)]
	if _distance(shown, before) > 0.02:
		fail = "The redrawn ground is not the normal tint."
	ground.free()
	return fail


func test_digging_keeps_the_biome_tint() -> String:
	var ground := _ground()
	var cell := Vector2i(10, 10)
	var point: Vector2i = cell * Terrain.CELL_M + Vector2i(1, 1)
	ground.show_dug({ cell: 1 })
	var chunk: Vector2i = ground._chunk_of(point)
	var colours: PackedColorArray = (ground._chunks[chunk].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var shown: Color = colours[(point.x - chunk.x) * (TerrainGround.CHUNK_M + 1) + (point.y - chunk.y)]
	var fail: String = ""
	if _distance(shown, ground._tints[ground._index(point.x, point.y)]) > 0.02:
		fail = "A dug chunk lost its tint."
	ground.free()
	return fail


func test_the_ground_shader_still_tells_the_dark_and_brown_biomes_apart() -> String:
	var base: Color = TerrainGround.GROUND_BASE
	var basalt: Color = TerrainGround.ground_colour(&"basalt_ridge") * base
	var badlands: Color = TerrainGround.ground_colour(&"badlands") * base
	if basalt.get_luminance() > badlands.get_luminance() * 0.75:
		return "Basalt is not clearly darker than the Badlands on screen."
	if badlands.r <= badlands.g:
		return "The Badlands is not warm on screen."
	return ""
