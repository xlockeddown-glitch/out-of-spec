extends RefCounted
## Storm forecast line and beacon props (slice 277).

const SEED: int = 7


func _find_day(storm_tomorrow: bool) -> int:
	for day: int in range(1, 400):
		if Weather.forecast(SEED, day) == storm_tomorrow:
			return day
	return -1


func _find_storm_day() -> int:
	for day: int in range(1, 400):
		if Weather.storm_on(SEED, day):
			return day
	return -1


func test_forecast_line_only_evening_before_storm() -> String:
	var yes: int = _find_day(true)
	var no: int = _find_day(false)
	if yes < 1 or no < 1:
		return "No forecast/no-forecast day found for seed %d." % SEED
	if StormForecast.forecast_line(SEED, yes, StormForecast.FORECAST_HOUR).is_empty():
		return "Forecast day %d should announce at the forecast hour." % yes
	if StormForecast.forecast_line(SEED, yes, 23.5).is_empty():
		return "Forecast day %d should announce late at night." % yes
	if not StormForecast.forecast_line(SEED, yes, StormForecast.FORECAST_HOUR - 0.5).is_empty():
		return "Forecast must wait for the evening."
	if not StormForecast.forecast_line(SEED, no, 20.0).is_empty():
		return "No line when tomorrow is clear (day %d)." % no
	return ""


func test_storm_props_follow_the_storm() -> String:
	var storm: int = _find_storm_day()
	if storm < 1:
		return "No storm day found."
	var props: Array[Dictionary] = EnvScatter.storm_props(SEED, storm)
	if props.size() != EnvScatter.BEACON_COUNT:
		return "Storm day %d has %d beacons, want %d." % [storm, props.size(), EnvScatter.BEACON_COUNT]
	for day: int in range(1, 100):
		if not Weather.storm_on(SEED, day) and not EnvScatter.storm_props(SEED, day).is_empty():
			return "Day %d is calm but has beacons." % day
	return ""


func test_beacons_match_across_clients_and_stay_clear() -> String:
	var storm: int = _find_storm_day()
	var host: Array[Dictionary] = EnvScatter.storm_props(SEED, storm)
	EnvScatter.reset()
	var guest: Array[Dictionary] = EnvScatter.storm_props(SEED, storm)
	if host != guest:
		return "Host and guest beacons differ."
	var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(SEED)
	blocked.merge(SurfaceScatter.keep_clear(SEED))
	var seen: Dictionary[Vector2i, bool] = {}
	for prop: Dictionary in host:
		var cell: Vector2i = Terrain.cell_at(prop["at"])
		if blocked.has(cell):
			return "Beacon at %s sits in a keep-clear cell." % str(cell)
		if BiomeData.is_road_cell(cell):
			return "Beacon at %s sits on a road." % str(cell)
		if seen.has(cell):
			return "Two beacons share cell %s." % str(cell)
		seen[cell] = true
		if prop["model"] != &"env_storm_marker_beacon" or not FileAccess.file_exists(EnvScatter.model_path(prop["model"])) and not ResourceLoader.exists(EnvScatter.model_path(prop["model"])):
			return "Beacon model missing."
	return ""


func test_beacon_model_has_lamp() -> String:
	var scene: PackedScene = load(EnvScatter.model_path(&"env_storm_marker_beacon")) as PackedScene
	if scene == null:
		return "Beacon model did not load."
	var root: Node = scene.instantiate()
	var part: Node = root.find_child("*emit_beacon*", true, false)
	var ok: bool = part is MeshInstance3D
	root.free()
	return "" if ok else "Beacon has no emit_beacon mesh."
