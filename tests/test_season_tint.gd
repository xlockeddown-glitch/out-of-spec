extends RefCounted
## Slice 315: spring, summer and autumn read clearly apart by ground tint; the sky keeps its colors all year.

const TINTED: Array[StringName] = [&"spring", &"summer", &"autumn"]
const MIN_GROUND_GAP: float = 0.25


## Largest per-channel gap between two tints as they land on the ground (rgb weighted by alpha), or alpha.
static func _ground_gap(a: Color, b: Color) -> float:
	var gap: float = absf(a.a - b.a)
	for i: int in 3:
		gap = maxf(gap, absf(a[i] * a.a - b[i] * b.a))
		gap = maxf(gap, absf(a[i] - b[i]))
	return gap


func test_tinted_seasons_ground_differs_clearly() -> String:
	for i: int in TINTED.size():
		for j: int in range(i + 1, TINTED.size()):
			var a: Color = EnvScatter.ground_season(TINTED[i])
			var b: Color = EnvScatter.ground_season(TINTED[j])
			if _ground_gap(a, b) < MIN_GROUND_GAP:
				return "%s and %s ground tints differ by only %.3f" % [TINTED[i], TINTED[j], _ground_gap(a, b)]
			if a.a > 0.6 or b.a > 0.6:
				return "%s or %s ground tint stronger than 0.6" % [TINTED[i], TINTED[j]]
	return ""


func test_tinted_seasons_have_distinct_skies() -> String:
	var seen: Array[Dictionary] = []
	for season: StringName in TINTED:
		var sky: Dictionary = EnvScatter.sky_season(season)
		if not (sky.get(&"sky_top") is Color and sky.get(&"sky_horizon") is Color):
			return "%s sky lacks sky_top/sky_horizon colours" % season
		for other: Dictionary in seen:
			if other[&"sky_top"] == sky[&"sky_top"] or other[&"sky_horizon"] == sky[&"sky_horizon"]:
				return "%s shares a sky colour with another season" % season
		seen.append(sky)
	return ""


func test_winter_is_unchanged() -> String:
	var expected_srgb := Color(0.86, 0.91, 1.0, 0.38)
	var linear: Color = expected_srgb.srgb_to_linear()
	var expected := Color(linear.r, linear.g, linear.b, 0.38)
	if EnvScatter.ground_season(&"winter") != expected:
		return "winter ground tint changed: %s" % EnvScatter.ground_season(&"winter")
	if not EnvScatter.sky_season(&"winter").is_empty():
		return "winter should keep the scene's own sky"
	if not EnvScatter.sky_season(&"nonsense").is_empty():
		return "an unknown season should keep the scene's own sky"
	return ""


const MIN_SKY_GAP: float = 0.08


func _sky_gap(a: Dictionary, b: Dictionary) -> float:
	var gap: float = 0.0
	for key: StringName in [&"sky_top", &"sky_horizon"]:
		var ca: Color = a[key]
		var cb: Color = b[key]
		gap = maxf(gap, maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))))
	return gap


func test_skies_differ_by_a_visible_margin() -> String:
	for i: int in TINTED.size():
		for j: int in range(i + 1, TINTED.size()):
			var gap: float = _sky_gap(EnvScatter.sky_season(TINTED[i]), EnvScatter.sky_season(TINTED[j]))
			if gap < MIN_SKY_GAP:
				return "%s and %s skies differ by only %.3f" % [TINTED[i], TINTED[j], gap]
	return ""


func test_sky_table_has_no_winter_and_hands_out_copies() -> String:
	if EnvScatter.SEASON_SKY.has(&"winter"):
		return "winter must keep the scene's own sky"
	var sky: Dictionary = EnvScatter.sky_season(&"spring")
	sky[&"sky_top"] = Color.BLACK
	if EnvScatter.sky_season(&"spring")[&"sky_top"] == Color.BLACK:
		return "sky_season returned the shared table"
	return ""


const SKY := Color("#82BCEC")
const HORIZON := Color("#FFC9A3")
## A day in each season.
const DAYS: Dictionary[StringName, int] = {&"spring": 3, &"summer": 10, &"autumn": 17, &"winter": 24}


## The sun over a sky of its own, in the tree.
func _sun(sky: ProceduralSkyMaterial) -> DayNight:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.sky = Sky.new()
	world.environment.sky.sky_material = sky
	var sun := DayNight.new()
	sun.environment_node = world
	sun.add_child(world)
	(Engine.get_main_loop() as SceneTree).root.add_child(sun)
	return sun


## The sky's colors are the same in every season and at every hour. A held storm look is left alone, and
## what it leaves behind is painted over.
func test_the_sky_keeps_its_colors_all_year() -> String:
	var sky := ProceduralSkyMaterial.new()
	var own: Color = sky.sky_top_color
	var own_horizon: Color = sky.sky_horizon_color
	var held_days: float = GameClock.elapsed_days
	var held_look: bool = StormLook.sky_held
	StormLook.sky_held = false
	var sun: DayNight = _sun(sky)
	var result: String = ""
	for season: StringName in DAYS:
		for hour: float in [0.0, 6.0, 12.0, 19.0]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(DAYS[season], hour)
			if EnvScatter.season_for_day(GameClock.get_day_index()) != season:
				result = "Day %d is not in %s" % [DAYS[season], season]
			sun._process(0.0)
			if sky.sky_top_color != SKY or sky.sky_horizon_color != HORIZON:
				result = "The sky in %s at %.0f h is %s over %s" % [season, hour, sky.sky_top_color, sky.sky_horizon_color]
		sky.sky_top_color = Color.BLACK
		sky.sky_horizon_color = Color.BLACK
		StormLook.sky_held = true
		sun._process(0.0)
		StormLook.sky_held = false
		if sky.sky_top_color != Color.BLACK or sky.sky_horizon_color != Color.BLACK:
			result = "sky written while a storm look held it"
		sun._process(0.0)
		if sky.sky_top_color != SKY or sky.sky_horizon_color != HORIZON:
			result = "The sky did not come back after the hold in %s" % season
	GameClock.elapsed_days = held_days
	StormLook.sky_held = held_look
	# The scene's own colors come back a frame after it has gone: run what it left for that frame now.
	var frame: Signal = (Engine.get_main_loop() as SceneTree).process_frame
	var before: Array[Callable] = []
	for link: Dictionary in frame.get_connections():
		before.append(link["callable"])
	sun.get_parent().remove_child(sun)
	for link: Dictionary in frame.get_connections():
		if not link["callable"] in before:
			(link["callable"] as Callable).call()
	if result == "" and (sky.sky_top_color != own or sky.sky_horizon_color != own_horizon):
		result = "The scene's own sky did not come back"
	sun.free()
	return result


## Noon is bright and near white, dusk low and orange, night dim and blue, in every season.
func test_the_daylight_varies_under_that_sky() -> String:
	var held_days: float = GameClock.elapsed_days
	var sun: DayNight = _sun(ProceduralSkyMaterial.new())
	var result: String = ""
	for season: StringName in DAYS:
		# Hour, energy of the light, its color, brightness of the sky.
		for row: Array in [[12.0, 1.0, Color(1.0, 0.936, 0.835), 1.0], [19.4, 0.282, Color(1.0, 0.637, 0.406), 0.413], [0.0, 0.16, Color(0.55, 0.65, 1.0), 0.40]]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(DAYS[season], row[0])
			var share: float = UmbraPass.share(GameClock.elapsed_days, sun.post) if row[0] > 0.0 else 1.0
			sun._process(0.0)
			var light: Color = sun.light_color
			var want: Color = row[2]
			var at: String = "%s at %.1f h" % [season, row[0]]
			if absf(sun.light_energy - row[1] * share) > 0.01:
				result = "The light in %s has the energy %.3f" % [at, sun.light_energy]
			if maxf(absf(light.r - want.r), maxf(absf(light.g - want.g), absf(light.b - want.b))) > 0.01:
				result = "The light in %s is %s, not %s" % [at, light, want]
			if absf(sun.environment_node.environment.background_energy_multiplier - row[3] * share) > 0.01:
				result = "The sky in %s has the energy %.3f" % [at, sun.environment_node.environment.background_energy_multiplier]
	GameClock.elapsed_days = held_days
	sun.get_parent().remove_child(sun)
	sun.free()
	return result


## The ground's own material gets each season's tint as the day comes, and the shader leans the ground to it.
func test_each_season_tints_the_built_ground() -> String:
	# As written in the season table (sRGB; the alpha is how far the ground leans).
	var written: Dictionary[StringName, Color] = {
		&"spring": Color(0.36, 0.70, 0.28, 0.45), &"summer": Color(0.95, 0.68, 0.26, 0.42),
		&"autumn": Color(0.64, 0.26, 0.10, 0.55), &"winter": Color(0.86, 0.91, 1.0, 0.38),
	}
	var held_days: float = GameClock.elapsed_days
	var ground := TerrainGround.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/ground.gdshader") as Shader
	ground.material = mat
	(Engine.get_main_loop() as SceneTree).root.add_child(ground)
	var result: String = ""
	for season: StringName in DAYS:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAYS[season], 12.0)
		ground._process(0.0)
		var want: Color = written[season].srgb_to_linear()
		var got: Variant = (ground.material as ShaderMaterial).get_shader_parameter("season_tint")
		if not got is Color or not (got as Color).is_equal_approx(Color(want.r, want.g, want.b, written[season].a)):
			result = "In %s the ground is tinted %s" % [season, got]
	GameClock.elapsed_days = held_days
	ground.get_parent().remove_child(ground)
	ground.free()
	if result == "" and not mat.shader.code.contains("ground = mix(ground, ground * 0.35 + season_tint.rgb * 0.65, season_tint.a * 0.25);"):
		result = "The painted field no longer leans to the season's tint"
	return result
