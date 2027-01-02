extends RefCounted
## The ground of one area fades into the next over a wide, uneven border (slice 1253). This is paint only:
## where an area begins, for ore, weather and signs, stays with BiomeData.

## The farm's grass is whole to here, in every direction.
const FARM_GREEN_M: float = 15.0
## From nine tenths of an area's ground to one tenth, out into the open land: on average, and at the tightest place.
const FADE_MEAN_M: float = 20.0
const FADE_LEAST_M: float = 10.0
## How much nearer and farther the middle of the border lies around one area. At 0 it is a disc.
const UNEVEN_M: float = 8.0
## The middle of the border stays this near the line in biomes.json on average, so the phone map still fits the land.
const OFF_LINE_M: float = 6.0


func _shares(at: Vector2) -> PackedFloat32Array:
	var wander: FastNoiseLite = TerrainGround._noise(TerrainGround.fade()["wander_size_m"], 0)
	var width: FastNoiseLite = TerrainGround._noise(TerrainGround.fade()["width_size_m"], 1)
	return TerrainGround.shares(at, TerrainGround.fading_areas(), wander, width)


func test_the_shares_make_one_everywhere() -> String:
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1, 12):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1, 12):
			var sum: float = 0.0
			for part: float in _shares(Vector2(x, z)):
				if part < 0.0:
					return "A share at %d, %d is below 0" % [x, z]
				sum += part
			if absf(sum - 1.0) > 0.001:
				return "The shares at %d, %d make %.3f" % [x, z, sum]
	return ""


func test_the_farm_is_green_to_fifteen_meters() -> String:
	var farm: int = TerrainGround.SHADER_BIOMES.find(&"farm")
	for turn: int in 36:
		var at: Vector2 = Vector2.from_angle(TAU * turn / 36.0) * FARM_GREEN_M
		if _shares(at)[farm] < 0.999:
			return "The farm's grass is only %.2f at %s" % [_shares(at)[farm], at]
	return ""


func test_borders_are_wide_and_uneven() -> String:
	for id: StringName in [&"frost_flats", &"basalt_ridge", &"landing_field", &"lab_quarter"]:
		var which: int = TerrainGround.SHADER_BIOMES.find(id)
		var open: int = TerrainGround.SHADER_BIOMES.find(&"badlands")
		var middles := PackedFloat32Array()
		var widths := PackedFloat32Array()
		for turn: int in 72:
			var way := Vector2.from_angle(TAU * turn / 72.0)
			var inner: float = -1.0
			var middle: float = -1.0
			for m: int in range(0, 110):
				var at: Vector2 = BiomeData.centre(id) + way * m
				if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M:
					break
				var part: PackedFloat32Array = _shares(at)
				# Only where the open land lies beyond it: two areas side by side share their border.
				if part[which] + part[open] < 0.97:
					break
				if inner < 0.0 and part[which] < 0.9:
					inner = m
				if middle < 0.0 and part[which] < 0.5:
					middle = m
				if part[which] < 0.1:
					middles.append(middle)
					widths.append(m - inner)
					break
		if middles.size() < 6:
			return "%s meets the open land in only %d directions" % [id, middles.size()]
		var wide: float = 0.0
		var mean: float = 0.0
		var least: float = INF
		var nearest: float = INF
		var farthest: float = 0.0
		for i: int in middles.size():
			wide += widths[i] / widths.size()
			mean += middles[i] / middles.size()
			least = minf(least, widths[i])
			nearest = minf(nearest, middles[i])
			farthest = maxf(farthest, middles[i])
		if wide < FADE_MEAN_M or least < FADE_LEAST_M:
			return "The border of %s is %.1f m wide, and %.0f m at its tightest" % [id, wide, least]
		# The frost meets the open land on a short stretch only, too short to tell a disc by.
		if middles.size() >= 20 and farthest - nearest < UNEVEN_M:
			return "The border of %s is a disc: it lies %.0f to %.0f m out" % [id, nearest, farthest]
		if absf(mean - BiomeData.reach(id)) > OFF_LINE_M:
			return "The paint of %s ends %.1f m out, and the area at %.0f m" % [id, mean, BiomeData.reach(id)]
	return ""


func test_the_shader_gets_the_numbers_of_the_fade() -> String:
	var ground := TerrainGround.new()
	var shared := ShaderMaterial.new()
	shared.shader = load("res://assets/shaders/ground.gdshader") as Shader
	ground.material = shared
	ground._ready()
	var shader := ground.material as ShaderMaterial
	var fade: Dictionary = TerrainGround.fade()
	var fail: String = ""
	var wants: Dictionary[String, Variant] = {"patch_push": fade["patch_push"], "crisp": fade["crisp"], "road_dust": fade["road_dust"],
		"arrive_m": fade["patch_m"], "road_take": Vector2(fade["road_take"][0], fade["road_take"][1])}
	for knob: String in wants:
		if shader.get_shader_parameter(knob) != wants[knob]:
			fail = "The shader's %s is %s" % [knob, shader.get_shader_parameter(knob)]
	ground.free()
	return fail


## The relief pushes the border into patches. Where a ground has no share the push has to be nothing,
## or snow lies in the middle of the red land.
func test_a_ground_with_no_share_is_never_pushed_in() -> String:
	var code: String = (load("res://assets/shaders/ground.gdshader") as Shader).code
	for part: String in ["* min(near.rgb * 7.0, 1.0), 0.0)", "* min(far * 7.0, 1.0), 0.0)"]:
		if not code.contains(part):
			return "The push is not held back by the share: %s" % part
	return ""
