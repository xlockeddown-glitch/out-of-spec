extends RefCounted
## Mars ground colours (slice 288): each biome's ground reads as its own Mars colour
## and only the farm's ground is green.

## The least two biomes' on-screen ground colours (linear, summed channel difference)
## may differ by [PLACEHOLDER].
const MIN_APART: float = 0.06


func _seen(id: StringName) -> Color:
	return TerrainGround.ground_colour(id) * TerrainGround.GROUND_BASE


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
	# Dark for this land: under 0.1, and the darkest of all.
	var basalt: float = _seen(&"basalt_ridge").get_luminance()
	if basalt > 0.1:
		return "Basalt ground is not dark"
	for id: StringName in BiomeData.ids():
		if id != &"basalt_ridge" and _seen(id).get_luminance() < basalt * 1.4:
			return "%s ground is nearly as dark as the basalt" % id
		if id != &"frost_flats" and _seen(id).get_luminance() > _seen(&"frost_flats").get_luminance() * 0.9:
			return "%s ground is nearly as pale as the frost" % id
	if _seen(&"frost_flats").get_luminance() < 0.3:
		return "Frost ground is not pale"
	return ""


func test_the_farm_green_fades_into_the_rust_without_a_step() -> String:
	var ground := TerrainGround.new()
	ground._ready()
	var fail: String = ""
	var green_at: int = 0
	# Read the built tints, one a metre. The roads are the shader's paint alone, so no step is left out.
	var last: Color = ground._tints[ground._index(0, 3)]
	for x: int in range(1, 60):
		var here: Color = ground._tints[ground._index(x, 3)]
		if _is_green(here):
			green_at = x
		if absf(here.r - last.r) + absf(here.g - last.g) + absf(here.b - last.b) > 0.12:
			fail = "The ground steps by more than 0.12 between %d m and %d m" % [x - 1, x]
		last = here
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
