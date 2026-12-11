extends RefCounted
## Slice 285: the storm forecast on the phone, the storm-morning line, the [PLACEHOLDER] tag kept out of
## shown text, Chet's job bench text and display names for every find kind.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEED: int = 7


func _day(storm_tomorrow: bool) -> int:
	for day: int in range(1, 400):
		if Weather.forecast(SEED, day) == storm_tomorrow:
			return day
	return -1


func _state() -> Node:
	var gs: Node = GameStateScript.new()
	gs.world_seed = SEED
	return gs


func test_forecast_posts_once_wherever_the_player_is() -> String:
	var yes: int = _day(true)
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(yes, StormForecast.FORECAST_HOUR + 1.0)
	var gs: Node = _state()
	gs._post_storm_forecast()
	gs._post_storm_forecast()
	var lines: int = gs.phone_log.size()
	var said: bool = not gs.phone_log.is_empty() and gs.phone_log[0].contains("dust storm")
	var marker: int = gs._storm_forecast_day
	gs.free()
	GameClock.elapsed_days = saved
	if lines != 1 or not said:
		return "Forecast should post one storm line to the phone, got %d." % lines
	if marker != yes:
		return "Forecast marker is %d, want %d (it is saved, so a load does not repeat it)." % [marker, yes]
	if not "_storm_forecast_day" in GameStateScript.SAVED_FIELDS or not "_storm_dawn_day" in GameStateScript.SAVED_FIELDS:
		return "The forecast marker is not saved."
	return ""


func test_no_forecast_before_evening() -> String:
	var yes: int = _day(true)
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(yes, 12.0)
	var gs: Node = _state()
	gs._post_storm_forecast()
	var count: int = gs.phone_log.size()
	gs.free()
	GameClock.elapsed_days = saved
	return "" if count == 0 else "Forecast posted at noon."


func test_storm_morning_line_states_the_real_drop() -> String:
	var storm: int = -1
	for day: int in range(1, 400):
		if Weather.storm_on(SEED, day):
			storm = day
			break
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(storm, 7.0)
	var gs: Node = _state()
	gs._post_storm_dawn(storm)
	gs._post_storm_dawn(storm)
	var drop: int = roundi((1.0 - gs.storm_range_factor()) * 100.0)
	var lines: int = gs.phone_log.size()
	var text: String = gs.phone_log[0] if lines > 0 else ""
	gs.free()
	GameClock.elapsed_days = saved
	if lines != 1:
		return "Storm morning should post one line, got %d." % lines
	if drop <= 0 or not text.contains("%d %%" % drop):
		return "Storm line should state the %d %% range drop: '%s'." % [drop, text]
	return ""


func test_dawn_drop_uses_the_dawn_day_not_the_clock() -> String:
	var storm: int = -1
	for day: int in range(2, 400):
		if Weather.storm_on(SEED, day) and not Weather.storm_on(SEED, 1):
			storm = day
			break
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0  # the clock still says day 1 (calm)
	var gs: Node = _state()
	gs._post_storm_dawn(storm)
	var text: String = gs.phone_log[0] if not gs.phone_log.is_empty() else ""
	gs.free()
	GameClock.elapsed_days = saved
	return "" if text.contains("down 30 %") else "Dawn line should show the storm drop, got '%s'." % text


func test_calm_morning_has_no_storm_line() -> String:
	for day: int in range(1, 400):
		if not Weather.storm_on(SEED, day):
			var gs: Node = _state()
			gs._post_storm_dawn(day)
			var count: int = gs.phone_log.size()
			gs.free()
			return "" if count == 0 else "Calm day %d posted a storm line." % day
	return "No calm day found."


func test_placeholder_tag_is_stripped_where_shown() -> String:
	if PlayerText.clean("[PLACEHOLDER] Ore does not walk.") != "Ore does not walk.":
		return "Leading tag not stripped."
	if PlayerText.clean("OIRM: [PLACEHOLDER] Eight traceable") != "OIRM: Eight traceable":
		return "Inner tag left a double space or stayed: '%s'." % PlayerText.clean("OIRM: [PLACEHOLDER] Eight traceable")
	var gs: Node = _state()
	gs.post_phone("[PLACEHOLDER] hello")
	var line: String = gs.phone_log[0]
	gs.free()
	return "" if line == "hello" else "post_phone left '%s'." % line


func test_clean_data_keeps_notes_and_cleans_the_rest() -> String:
	var data: Dictionary = { "_note": "[PLACEHOLDER] keep", "line": "[PLACEHOLDER] shown", "list": ["[PLACEHOLDER] a", { "x": "b [PLACEHOLDER]" }] }
	PlayerText.clean_data(data)
	if data["_note"] != "[PLACEHOLDER] keep" or data["line"] != "shown":
		return "clean_data got a note or a line wrong: %s." % str(data)
	if data["list"][0] != "a" or data["list"][1]["x"] != "b":
		return "clean_data missed a nested string: %s." % str(data["list"])
	return ""


func _tag_in(value: Variant, path: String) -> String:
	if value is String:
		return path if (value as String).contains(PlayerText.TAG) else ""
	if value is Dictionary:
		for key: Variant in value:
			if key is String and (key as String).begins_with("_"):
				continue
			var hit: String = _tag_in(value[key], "%s/%s" % [path, key])
			if hit != "":
				return hit
	elif value is Array:
		for i: int in (value as Array).size():
			var hit2: String = _tag_in(value[i], "%s[%d]" % [path, i])
			if hit2 != "":
				return hit2
	return ""


func test_no_shown_data_string_has_the_tag() -> String:
	for table: StringName in [&"dialogue_dispatches", &"quests", &"economy", &"props"]:
		var hit: String = _tag_in(DataManager.get_raw(table), String(table))
		if hit != "":
			return "A shown string still carries [PLACEHOLDER]: %s." % hit
	return ""


func test_job_bench_problem_names_the_standard() -> String:
	var gs: Node = _state()
	var text: String = gs.job_standard_needed_text({ "discipline": "pressure", "min_tier": 1 })
	var low: String = gs.job_standard_needed_text({ "discipline": "angle", "min_tier": 0 })
	gs.free()
	if text != "You need a tier 1 pressure standard for this job.":
		return "Got '%s'." % text
	if "no longer" in low or not low.contains("angle"):
		return "Got '%s'." % low
	return ""


func test_every_find_kind_has_a_display_name() -> String:
	var checks: Array = [
		["IceDepth", IceDepth.KINDS + IceDepth.DEEP_KINDS, IceDepth.NAMES],
		["MineDepth", MineDepth.KINDS, MineDepth.NAMES],
		["AquiferDepth", AquiferDepth.KINDS, AquiferDepth.NAMES],
		["ZoneDepth", ZoneDepth.KINDS, ZoneDepth.NAMES],
	]
	for check: Array in checks:
		for kind: String in check[1]:
			var names: Dictionary = check[2]
			if not names.has(kind):
				return "%s find kind '%s' has no display name." % [check[0], kind]
	return ""
