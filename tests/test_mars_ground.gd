extends RefCounted
## Mars ground colours (slice 288): each biome's ground reads as its own Mars colour
## and only the farm's ground is green.

## The least two biomes' on-screen ground colours (linear, summed channel difference)
## may differ by [PLACEHOLDER].
const MIN_APART: float = 0.06


func _seen(id: StringName) -> Color:
	return TerrainGround.ground_colour(id, false) * TerrainGround.GROUND_BASE


func _is_green(c: Color) -> bool:
	return c.g > c.r * 1.05 and c.g > c.b * 1.05


func test_no_two_biome_grounds_look_alike() -> String:
	var ids: Array[StringName] = BiomeData.ids()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: Color = _seen(ids[i])
			var b: Color = _seen(ids[j])
			var gap: float = absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if gap < MIN_APART:
				return "%s and %s ground differ by only %.3f" % [ids[i], ids[j], gap]
	return ""


func test_only_the_farm_ground_is_green() -> String:
	for id: StringName in BiomeData.ids():
		var green: bool = _is_green(_seen(id))
		if (id == &"farm") != green:
			return "%s ground green = %s" % [id, green]
	return ""


func test_the_open_ground_is_red_brown_basalt_dark_frost_pale() -> String:
	var badlands: Color = _seen(&"badlands")
	if not (badlands.r > badlands.g * 1.3 and badlands.g > badlands.b):
		return "Badlands ground is not red-brown"
	if _seen(&"basalt_ridge").get_luminance() > 0.06:
		return "Basalt ground is not dark"
	if _seen(&"frost_flats").get_luminance() < 0.3:
		return "Frost ground is not pale"
	return ""


func test_the_farm_green_fades_into_the_rust_without_a_step() -> String:
	var ground := TerrainGround.new()
	ground._ready()
	var fail: String = ""
	var green_at: int = 0
	# Read the built tints. The path network's roads cross every row out of the farm, and
	# their paint is meant to step, so compare only neighbours that are both off the paint.
	var paint_m: float = BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M + Terrain.CELL_M
	var last: Color = ground._tints[ground._index(0, 3)]
	var last_painted: bool = BiomeData.road_gap(Vector2(0, 3)) < paint_m
	var compared: int = 0
	for x: int in range(1, 60):
		# The tints are per vertex, one a metre.
		var here: Color = ground._tints[ground._index(x, 3)]
		var painted: bool = BiomeData.road_gap(Vector2(x, 3)) < paint_m
		if _is_green(here):
			green_at = x
		if not painted and not last_painted:
			compared += 1
			if absf(here.r - last.r) + absf(here.g - last.g) + absf(here.b - last.b) > 0.12:
				fail = "The ground steps by more than 0.12 between %d m and %d m" % [x - 1, x]
		last = here
		last_painted = painted
	if compared < 40:
		fail = "Only %d steps of the transect are off the road paint" % compared
	if green_at < 15:
		fail = "The green ends %d m from the farm middle" % green_at
	if _is_green(last):
		fail = "The ground 59 m out is still green"
	ground.free()
	return fail


func test_the_shader_base_is_the_shared_ground_base() -> String:
	var src: String = FileAccess.get_file_as_string("res://assets/shaders/ground.gdshader")
	var want: String = "uniform vec4 base = vec4(%.1f, %.1f, %.1f, 1.0);" % [TerrainGround.GROUND_BASE.r, TerrainGround.GROUND_BASE.g, TerrainGround.GROUND_BASE.b]
	if src.find(want) < 0:
		return "ground.gdshader's base is not TerrainGround.GROUND_BASE (a plain linear uniform, no source_color)"
	return ""
