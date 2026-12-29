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
		if prop["model"] != &"env_storm_marker_beacon" or not ResourceLoader.exists(CuteLook.model_path(EnvScatter.model_path(prop["model"]))):
			return "Beacon model missing."
	return ""


func _storm_days_for(world_seed: int, want: int) -> Array[int]:
	var days: Array[int] = []
	for day: int in range(1, 400):
		if Weather.storm_on(world_seed, day):
			days.append(day)
			if days.size() >= want:
				break
	return days


func test_beacons_identical_across_storm_days() -> String:
	var days: Array[int] = _storm_days_for(SEED, 2)
	if days.size() < 2:
		return "Need two storm days for seed %d." % SEED
	if EnvScatter.storm_props(SEED, days[0]) != EnvScatter.storm_props(SEED, days[1]):
		return "Beacons moved between storm days %d and %d." % [days[0], days[1]]
	return ""


func test_bedtime_line_any_hour_once_per_day() -> String:
	var yes: int = _find_day(true)
	var no: int = _find_day(false)
	if yes < 1 or no < 1:
		return "No forecast/no-forecast day found for seed %d." % SEED
	if StormForecast.bedtime_line(SEED, yes, -1).is_empty():
		return "A bedtime before 18:00 must still announce a storm tomorrow."
	if not StormForecast.bedtime_line(SEED, yes, yes).is_empty():
		return "Bedtime must not repeat an announced day."
	if not StormForecast.bedtime_line(SEED, no, -1).is_empty():
		return "No bedtime line when tomorrow is clear."
	return ""


func test_night_passing_signal_fires_when_a_sleep_crosses_morning() -> String:
	var clock: Node = load("res://scripts/autoload/GameClock.gd").new()
	var seen: Array[int] = []
	clock.night_passing.connect(func(d: int) -> void: seen.append(d))
	var day: int = clock.get_day_index()
	clock.skip_to_next_morning()
	clock.free()
	if seen != [day]:
		return "night_passing should fire once with the ending day, got %s" % str(seen)
	return ""


func test_night_passing_fires_once_per_morning_crossed() -> String:
	var clock: Node = load("res://scripts/autoload/GameClock.gd").new()
	var seen: Array[int] = []
	clock.night_passing.connect(func(d: int) -> void: seen.append(d))
	var day: int = clock.get_day_index()
	clock.advance(2.5)
	clock.free()
	if seen != [day, day + 1]:
		return "advance(2.5) should fire for each morning crossed, got %s" % str(seen)
	return ""


func test_announce_once_per_day_and_rearms() -> String:
	var yes: int = _find_day(true)
	if yes < 1:
		return "No forecast day found."
	var hour: float = StormForecast.FORECAST_HOUR + 1.0
	if StormForecast.announce_line(SEED, yes, hour, -1).is_empty():
		return "First evening check should announce."
	if not StormForecast.announce_line(SEED, yes, hour, yes).is_empty():
		return "Same day must not announce twice."
	if StormForecast.announce_line(SEED, yes, hour, yes - 1).is_empty():
		return "A new day must re-arm the announcement."
	return ""


func test_beacons_avoid_permanent_props() -> String:
	var checked: int = 0
	for world_seed: int in range(1, 9):
		var days: Array[int] = _storm_days_for(world_seed, 1)
		if days.is_empty():
			continue
		checked += 1
		var perm_cells: Dictionary[Vector2i, bool] = {}
		for perm: Dictionary in EnvScatter.permanent_props(world_seed):
			perm_cells[Terrain.cell_at(perm["at"])] = true
		for prop: Dictionary in EnvScatter.storm_props(world_seed, days[0]):
			var cell: Vector2i = Terrain.cell_at(prop["at"])
			if perm_cells.has(cell):
				return "Seed %d: beacon at %s shares a cell with a permanent prop." % [world_seed, str(cell)]
	if checked < 4:
		return "Only %d seeds had a storm day; the test would pass vacuously." % checked
	return ""


func test_seasonal_props_avoid_beacons() -> String:
	var checked: int = 0
	for world_seed: int in range(1, 9):
		for day: int in _storm_days_for(world_seed, 1):
			checked += 1
			var beacon_cells: Dictionary[Vector2i, bool] = {}
			for beacon: Dictionary in EnvScatter.storm_props(world_seed, day):
				beacon_cells[Terrain.cell_at(beacon["at"])] = true
			for prop: Dictionary in EnvScatter.seasonal_props(world_seed, day):
				if beacon_cells.has(Terrain.cell_at(prop["at"])):
					return "Seed %d day %d: a seasonal prop shares a beacon cell." % [world_seed, day]
	if checked < 4:
		return "Only %d storm days checked; the test would pass vacuously." % checked
	return ""


func test_env_dressing_storm_group() -> String:
	var storm: int = _find_storm_day()
	var calm: int = -1
	for day: int in range(1, 400):
		if not Weather.storm_on(SEED, day):
			calm = day
			break
	if storm < 1 or calm < 1:
		return "Need a storm and a calm day."
	var dressing := EnvDressing.new()
	dressing.build(SEED, storm)
	var group: Node = dressing.get_node_or_null("Storm")
	var count: int = group.get_child_count() if group != null else -1
	dressing.build(SEED, calm)
	var calm_group: Node = dressing.get_node_or_null("Storm")
	dressing.free()
	if count != EnvScatter.BEACON_COUNT:
		return "Storm group has %d children on a storm day, want %d." % [count, EnvScatter.BEACON_COUNT]
	if calm_group != null:
		return "Storm group should be gone on a calm day."
	return ""


func test_every_seed_shows_all_its_beacons() -> String:
	for world_seed: int in [0, 1, 2, 3, 7, 42, 99, 384]:
		var day: int = 1
		while day < 400 and not Weather.storm_on(world_seed, day):
			day += 1
		var dressing := EnvDressing.new()
		dressing.build(world_seed, day)
		var group: Node = dressing.get_node_or_null("Storm")
		var count: int = group.get_child_count() if group != null else -1
		var sock: bool = dressing.find_child("WindSock", true, false) != null
		dressing.free()
		if count != EnvScatter.BEACON_COUNT or not sock:
			return "Seed %d shows %d beacons on storm day %d, wind sock %s." % [world_seed, count, day, sock]
	for world_seed: int in 60:
		var mast: Dictionary = EnvScatter.fixed_props(world_seed)[0]
		if DrawnPaths.on_drawn_path(mast["at"], EnvScatter.path_gap(mast.model, 1.0)):
			return "Seed %d leaves the wind sock out." % world_seed
	return ""


func test_badge_text_only_when_storm_forecast_or_on() -> String:
	var seen_tomorrow: int = 0
	var seen_today: int = 0
	var seen_quiet_eve: int = 0
	for world_seed: int in [1, 7, 42, 99, 1234]:
		for day: int in range(1, 120):
			var today: bool = Weather.storm_on(world_seed, day)
			var next_day: bool = Weather.storm_on(world_seed, day + 1)
			for h: int in 24:
				var hour: float = float(h)
				var text: String = StormForecast.badge_text(world_seed, day, hour)
				var want: String = ""
				if today:
					want = StormForecast.BADGE_TODAY
				elif hour >= 18.0 and next_day:
					want = StormForecast.BADGE_TOMORROW
				if text != want:
					return "Seed %d day %d %d h: badge '%s', want '%s' (storm today %s, tomorrow %s)" % [world_seed, day, h, text, want, today, next_day]
				if text == StormForecast.BADGE_TOMORROW:
					seen_tomorrow += 1
				elif text == StormForecast.BADGE_TODAY:
					seen_today += 1
				if not today and next_day and h < 18:
					seen_quiet_eve += 1
	if seen_tomorrow == 0 or seen_today == 0 or seen_quiet_eve == 0:
		return "Sweep never saw both badges and a pre-18:00 day before a storm; the test would pass vacuously"
	return ""


func test_badge_waits_for_evening() -> String:
	var yes: int = -1
	for day: int in range(1, 400):
		if Weather.forecast(SEED, day) and not Weather.storm_on(SEED, day):
			yes = day
			break
	if yes < 1:
		return "No clear day before a storm for seed %d." % SEED
	if StormForecast.badge_text(SEED, yes, StormForecast.FORECAST_HOUR - 0.1) != "":
		return "Badge showed before the forecast hour"
	if StormForecast.badge_text(SEED, yes, StormForecast.FORECAST_HOUR) != StormForecast.BADGE_TOMORROW:
		return "Badge missing at the forecast hour"
	return ""


func test_phone_storm_badge_shows_and_hides() -> String:
	var hud: Control = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var label := hud.find_child("StormBadgeLabel", true, false) as Label
	var problem: String = ""
	if label == null:
		problem = "Phone has no StormBadgeLabel"
	elif label.visible:
		problem = "Storm badge showed before any forecast"
	else:
		hud.set_storm_badge(StormForecast.BADGE_TOMORROW)
		if not label.visible or label.text != StormForecast.BADGE_TOMORROW:
			problem = "Storm badge did not show its text"
		elif label.get_theme_color("font_color") != FieldPhoneHUD.STORM_BADGE_COLOR:
			problem = "Storm badge is not amber"
		else:
			hud.set_storm_badge("")
			if label.visible:
				problem = "Storm badge did not hide on ''"
	hud.free()
	return problem


func test_every_phone_scene_feeds_the_badge() -> String:
	for path: String in ["res://scripts/main_farm.gd", "res://scripts/basalt_tunnels.gd", "res://scripts/world/colony_mine.gd", "res://scripts/world/flooded_aquifer.gd", "res://scripts/world/ice_caves.gd", "res://scripts/world/olympus_hub.gd", "res://scripts/world/polar_hub.gd", "res://scripts/world/valles_hub.gd"]:
		var code: String = FileAccess.get_file_as_string(path)
		# The trip zones feed it through the pass they share with the Lava Tubes (checked first here).
		var shared: bool = code.contains('extends "res://scripts/basalt_tunnels.gd"') and code.contains("_process_zone(")
		if not shared and not code.contains("set_storm_badge(StormForecast.badge_now())"):
			return "%s does not feed the phone's storm badge" % path
	return ""


func test_inherited_zone_update_changes_the_live_badge() -> String:
	var day := -1
	for candidate: int in range(1, 400):
		if Weather.forecast(SEED, candidate) and not Weather.storm_on(SEED, candidate):
			day = candidate
			break
	if day < 1:
		return "Need a clear day before a storm."
	var held := [GameState.world_seed, GameClock.elapsed_days, GameState.rover_zone]
	GameState.world_seed = SEED
	GameState.rover_zone = ""
	var hud := (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate() as FieldPhoneHUD
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var label := hud.find_child("StormBadgeLabel", true, false) as Label
	var problems: Array[String] = []
	for zone: String in ["colony_mine", "flooded_aquifer", "ice_caves", "olympus_hub", "polar_hub", "valles_hub"]:
		var scene: Node = load("res://scripts/world/%s.gd" % zone).new()
		scene._hud = hud
		scene._rover = RoverController.new()
		scene._rover.rover_id = GameState.TUNNEL_ROVER
		scene._moving = true  # an absent rover must not send this fixture home
		for hour: float in [17.5, 18.5, 17.5]:
			GameClock.elapsed_days = TunnelRecall.at_hour(day, hour)
			# Keep the fog unchanged. There is no 3D environment in this fixture.
			if zone == "ice_caves":
				scene._whiteout_on = IceSlick.whiteout_active(SEED, GameClock.elapsed_days)
			elif zone == "polar_hub":
				scene._whiteout_on = PolarDepth.whiteout_active(SEED, GameClock.elapsed_days)
			scene._process(0.0)
			var evening := hour >= StormForecast.FORECAST_HOUR
			if label.visible != evening or (evening and label.text != StormForecast.BADGE_TOMORROW):
				problems.append("%s did not update the forecast at %.1f." % [zone, hour])
		scene._rover.free()
		scene.free()
	hud.free()
	GameState.world_seed = held[0]
	GameClock.elapsed_days = held[1]
	GameState.rover_zone = held[2]
	return "\n".join(problems)


func test_beacon_model_has_lamp()-> String:
	var scene: PackedScene = load(CuteLook.model_path(EnvScatter.model_path(&"env_storm_marker_beacon"))) as PackedScene
	if scene == null:
		return "Beacon model did not load."
	var root: Node = scene.instantiate()
	var part: Node = root.find_child("*emit_beacon*", true, false)
	var ok: bool = part is MeshInstance3D
	root.free()
	return "" if ok else "Beacon has no emit_beacon mesh."
