extends RefCounted
## Slice 315: spring, summer and autumn read clearly apart by ground tint and sky; winter is unchanged.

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
