extends "res://tests/coop_farm.gd"
## Glitch Pack B, the bench half: rain over the calibration bench and webs on its
## displays. When each starts and stops, that neither gives away what a calibration has not
## found, and that no record, verdict or score is any different for them.

const BENCH: PackedScene = preload("res://ui/cal_bench_ui.tscn")
const SETTINGS_PATH: String = "user://test_bench_glitches_minigames.cfg"
const EFFECTS_PATH: String = "user://test_bench_glitches_settings.cfg"
const HYGRO: String = "hygrometer"
const CHAMBER: String = "humidity_generator"
const ENCODER: String = "rover_steering_encoder"
const DAY: int = 20


func _farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(417)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 8.0)
	_in_date(farm)
	_forget_brushing()
	var out: Variant = body.call(farm)
	farm.free()
	_forget_brushing()
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


## Every standard owned, everything in date on a 4 day interval, nothing recalled, away or tagged.
func _in_date(farm: Node) -> void:
	for id: String in farm.all_standard_ids():
		farm.owned_standards[id] = 0
	for id: String in farm.unit_ids() + farm.standard_ids():
		farm.get_sensor(id).cal_due_day = 1000
		farm.get_sensor(id).cal_interval_days = 4
	farm.suspect_units.clear()
	farm.at_oirm.clear()
	farm.tagged_instruments.clear()


func _overdue(farm: Node, id: String, by: int) -> void:
	farm.get_sensor(id).cal_due_day = DAY - by


func _forget_brushing() -> void:
	BenchGlitchLayer._brushed_on = ""


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## `body` gets an open bench on the game's own farm on day DAY at WONKY, with the bench
## games off. Everything it changed is put back.
func _at_bench(set_up: Callable, body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	var player: String = GameState.local_player_id
	var minigames: String = MinigameSettings.path
	var effects: String = GameSettings.path
	FarmCommands.guest = false
	MinigameSettings.path = SETTINGS_PATH
	MinigameSettings._file = null
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	GameSettings.path = EFFECTS_PATH
	GameSettings.set_reduced_effects(false)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 9.0)
	_in_date(GameState)
	_forget_brushing()
	set_up.call()
	GameState.exposure_tier = 2
	var bench: CalBenchUI = BENCH.instantiate()
	_root().add_child(bench)
	bench.open(HYGRO)
	var out: Variant = await body.call(bench)
	bench.close()
	_root().remove_child(bench)
	bench.free()
	_forget_brushing()
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(EFFECTS_PATH)
	GameSettings.path = effects
	DirAccess.remove_absolute(SETTINGS_PATH)
	MinigameSettings.path = minigames
	MinigameSettings._file = null
	GameClock.elapsed_days = elapsed
	GameState.local_player_id = player
	FarmCommands.guest = guest
	var back: String = SaveGame.restore(held)
	if back != "":
		return "The farm did not come back: %s" % back
	return out if out is String else "The test stopped early."


# --- The rules -------------------------------------------------------------------------------

func test_rain_needs_wonky_and_the_hygrometer_or_its_standard_due_enough() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		# Interval 4 d: half of it is 2 d.
		for row: Array in [[1, 40, ""], [2, 1, ""], [2, 2, HYGRO], [3, 40, HYGRO]]:
			farm.exposure_tier = row[0]
			_overdue(farm, HYGRO, row[1])
			if Glitches.of(farm, DAY)["rain"] != row[2]:
				return "Tier %d, %d d overdue: rain for '%s'." % [row[0], row[1], Glitches.of(farm, DAY)["rain"]]
		_overdue(farm, CHAMBER, 40)
		if Glitches.of(farm, DAY)["rain"] != HYGRO:
			return "With both due the hygrometer is the one to name."
		farm.get_sensor(HYGRO).cal_due_day = 1000
		if Glitches.of(farm, DAY)["rain"] != CHAMBER:
			return "Its overdue standard makes no rain."
		farm.get_sensor(CHAMBER).cal_due_day = 1000
		for id: String in farm.unit_ids() + farm.standard_ids():
			if not id in [HYGRO, CHAMBER]:
				_overdue(farm, id, 40)
		return "" if Glitches.of(farm, DAY)["rain"] == "" else "It rains for something with no part in humidity.")


func test_webs_take_the_worst_few_the_bench_can_read() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 1
		_overdue(farm, HYGRO, 5)
		_overdue(farm, ENCODER, 8)
		_overdue(farm, "relay_timebase", 6)
		if not Glitches.of(farm, DAY)["webs"].is_empty():
			return "WOBBLY already has webs."
		farm.exposure_tier = 2
		if Glitches.of(farm, DAY)["webs"] != [ENCODER, "relay_timebase"]:
			return "Webs on %s." % [Glitches.of(farm, DAY)["webs"]]
		_overdue(farm, ENCODER, 3)
		if Glitches.of(farm, DAY)["webs"] != ["relay_timebase", HYGRO]:
			return "Under a whole interval overdue is webbed, or the next worst is not: %s." % [Glitches.of(farm, DAY)["webs"]]
		# Equal ones go by id.
		for id: String in [HYGRO, ENCODER, "relay_timebase"]:
			_overdue(farm, id, 8)
		if Glitches.of(farm, DAY)["webs"] != [HYGRO, "relay_timebase"]:
			return "Of three alike: %s." % [Glitches.of(farm, DAY)["webs"]]
		# A reference away at OIRM: the bench reads nothing, so there is nothing to web.
		farm.at_oirm[farm.get_sensor(HYGRO).calibrated_by] = DAY + 5
		if HYGRO in Glitches.of(farm, DAY)["webs"]:
			return "A display with no reading is webbed."
		_in_date(farm)
		_overdue(farm, CHAMBER, 12)
		return "" if Glitches.of(farm, DAY)["webs"].is_empty() else "A standard only OIRM can measure is webbed.")


func test_a_calibration_and_a_tag_each_end_both() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_overdue(farm, HYGRO, 8)
		farm.exposure_tier = 2
		farm.tagged_instruments.append(HYGRO)
		var tagged: Dictionary = Glitches.of(farm, DAY)
		if tagged["rain"] != "" or not tagged["webs"].is_empty():
			return "Tagged: %s." % [tagged]
		farm.tagged_instruments.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 9.0)
		var before: Dictionary = Glitches.of(farm, DAY)
		if before["rain"] != HYGRO or before["webs"] != [HYGRO]:
			return "Untagged and overdue: %s." % [before]
		var record: Dictionary = farm.calibrate(HYGRO)
		farm.exposure_tier = 2  # the tier takes mornings to drop; the glitch does not
		var after: Dictionary = Glitches.of(farm, DAY)
		if not record.get("traceable", false) or after["rain"] != "" or not after["webs"].is_empty():
			return "Calibrated (%s): %s." % [record, after]
		return "")


func test_drift_alone_shows_nothing_and_the_note_gives_no_reading() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 3
		for id: String in farm.unit_ids() + farm.standard_ids():
			farm.get_sensor(id).error += 25.0
		var now: Dictionary = Glitches.of(farm, DAY)
		if now["rain"] != "" or not now["webs"].is_empty():
			return "An error no calibration has shown gives %s." % [now]
		_overdue(farm, HYGRO, 8)
		var drifted: Array = [Glitches.of(farm, DAY), Glitches.rain_note(farm, HYGRO, DAY)]
		farm.get_sensor(HYGRO).error = 0.0
		if drifted != [Glitches.of(farm, DAY), Glitches.rain_note(farm, HYGRO, DAY)]:
			return "The glitch or its line changes with the hidden error."
		return "" if str(drifted[1]).contains("overdue 8 days") else "The line is '%s'." % drifted[1])


func test_the_rain_note_keeps_its_cause_under_a_sticker() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_overdue(farm, HYGRO, 2)
		var plain: String = Glitches.rain_note(farm, HYGRO, DAY)
		if not plain.contains("Hygrometer: overdue 2 days.") or plain.to_lower().contains("sticker"):
			return "The line is '%s'." % plain
		farm.certainty_state = CertaintyCase.begin(1)
		farm.certainty_state.stickers[HYGRO] = DAY
		var stickered: String = Glitches.rain_note(farm, HYGRO, DAY)
		farm.certainty_state = {}
		if not stickered.contains("Hygrometer: overdue 2 days, under a green sticker.") or stickered.contains("PRESUMED"):
			return "The line is '%s'." % stickered
		return "")


func test_host_guest_and_a_loaded_save_agree() -> String:
	_forget_brushing()
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var theirs: GameStateScript = guest.commands.state
		var day: int = GameClock.get_day_index()
		for id: String in farm.unit_ids() + farm.standard_ids():
			farm.get_sensor(id).cal_due_day = day - 100
		farm._note_exposure(false, day)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return theirs.exposure_tier == farm.exposure_tier \
				and Glitches.of(theirs, day) == Glitches.of(farm, day)):
			return "%s here, %s there." % [Glitches.of(farm, day), Glitches.of(theirs, day)]
		var here: Dictionary = Glitches.of(farm, day)
		if here["rain"] == "" or here["webs"].is_empty():
			return "Nothing to compare: %s." % [here]
		var other: GameStateScript = GameStateScript.new()
		other._set_up_farm(1)
		var problem: String = other.farm_from_dict(farm.farm_to_dict().duplicate(true))
		if problem == "" and Glitches.of(other, day) != here:
			problem = "Loaded: %s, saved: %s." % [Glitches.of(other, day), here]
		other.free()
		if problem != "":
			return problem
		# The host's calibration ends the guest's rain too.
		farm.get_sensor(CHAMBER).cal_due_day = 1000
		farm.calibrate(HYGRO)
		_now += 1000000
		_host_sync.tick(_now)
		if Glitches.of(farm, day)["rain"] != "":
			return "It still rains on the host: %s." % [Glitches.of(farm, day)]
		return "" if _both(func() -> bool: return Glitches.of(theirs, day)["rain"] == "") else "It still rains for the guest.")


# --- The bench overlay ------------------------------------------------------------------------

## Everything the as-found card shows.
func _card(bench: CalBenchUI) -> Array:
	return [bench._found_value.text, bench._found_band.text, bench._found_band.get_theme_color(&"font_color"),
		bench._found_meter.show_needle, bench._found_meter.value,
		(bench._found_col.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color, bench._result_label.text]


func test_a_web_hides_the_whole_reading_until_brushed() -> String:
	return await _at_bench(func() -> void: _overdue(GameState, HYGRO, 8), func(bench: CalBenchUI) -> String:
		var logged: int = GameState.cal_log.size()
		var shown: Array = []
		for error: float in [0.0, 25.0]:
			GameState.hygrometer.error = error
			bench.open(HYGRO)
			shown.append(_card(bench))
		if bench._glitch_layer.web_id != HYGRO or bench._calibrate_button.text != BenchGlitchLayer.BRUSH_TEXT:
			return "No web on an overdue hygrometer."
		if shown[0] != shown[1] or shown[0][0] != "--" or shown[0][3]:
			return "The covered card still tells: %s." % [shown]
		if bench._calibrate_button.disabled:
			return "The web can't be brushed off."
		await bench._on_calibrate_pressed()
		if GameState.cal_log.size() != logged or bench._calibrated:
			return "Brushing calibrated something."
		if bench._glitch_layer.web_id != "" or bench._calibrate_button.text != CalBenchUI.CALIBRATE_TEXT:
			return "The web stays after a brush."
		if bench._found_value.text == "--" or bench._found_band.text != DriftingSensor.band_label(DriftingSensor.Band.OUT_OF_TOLERANCE):
			return "Brushed, the card reads %s." % [_card(bench)]
		# Closed and opened again, it stays brushed today and is back tomorrow.
		bench.open(HYGRO)
		if bench._glitch_layer.web_id != "":
			return "The web is back the same day."
		GameClock.elapsed_days += 1.0
		bench.open(HYGRO)
		return "" if bench._glitch_layer.web_id == HYGRO else "No new web the next day.")


func test_rows_with_nothing_to_read_get_no_web() -> String:
	return await _at_bench(func() -> void:
		for id: String in GameState.unit_ids() + GameState.standard_ids():
			_overdue(GameState, id, 40)
		GameState.at_oirm[GameState.hygrometer.calibrated_by] = DAY + 5,
	func(bench: CalBenchUI) -> String:
		var webbed: Array[String] = []
		for i: int in bench._ids.size():
			bench._on_row_picked(i)
			if bench._glitch_layer.web_id != "":
				webbed.append(bench._ids[i])
				if bench._calibrate_button.disabled or not bench._calibrate_button.visible:
					return "%s is webbed with no way to brush it." % bench._ids[i]
		if webbed.size() != Glitches.webs_at_most():
			return "Webbed: %s." % [webbed]
		# No more than that many to brush in a day, however many are due.
		for id: String in webbed:
			bench.open(id)
			await bench._on_calibrate_pressed()
			GameState.get_sensor(id).cal_due_day = 1000
		for i: int in bench._ids.size():
			bench._on_row_picked(i)
			if bench._glitch_layer.web_id != "":
				return "A third web to brush, on %s." % bench._ids[i]
		return "")


func test_a_web_goes_by_itself_once_someone_else_calibrates_it() -> String:
	return await _at_bench(func() -> void: _overdue(GameState, HYGRO, 8), func(bench: CalBenchUI) -> String:
		if bench._glitch_layer.web_id != HYGRO or not bench._glitch_layer._note.visible:
			return "No web and rain to start with."
		GameState.hygrometer.cal_due_day = 1000
		bench._glitch_layer.refresh(GameState, DAY)
		if bench._glitch_layer.web_id != "" or bench._found_value.text == "--":
			return "The web stays on an instrument in date."
		return "" if not bench._glitch_layer._note.visible else "It still rains.")


func test_a_result_on_screen_is_kept_when_a_web_goes_by_itself() -> String:
	return await _at_bench(func() -> void: _overdue(GameState, HYGRO, 8), func(bench: CalBenchUI) -> String:
		bench._result_label.text = "SEALED: a line the player has to read."
		GameState.hygrometer.cal_due_day = 1000
		bench._glitch_layer.refresh(GameState, DAY)
		if not bench._result_label.text.begins_with("SEALED: a line the player has to read."):
			return "The result was wiped: %s" % bench._result_label.text
		if bench._result_label.text.contains(BenchGlitchLayer.WEB_TEXT):
			return "The web line is still up."
		return "")


## The same calibration with a web and rain, and with neither, writes the same record.
func test_the_record_is_the_same_with_and_without_the_glitches() -> String:
	var records: Array[Dictionary] = []
	for tier: int in [2, 0]:
		var problem: String = await _at_bench(func() -> void:
			_overdue(GameState, HYGRO, 8)
			GameState.hygrometer.error = 3.0
			GameState.hygrometer.reseed(417),
		func(bench: CalBenchUI) -> String:
			GameState.exposure_tier = tier
			bench.open(HYGRO)
			if (bench._glitch_layer.web_id != "") != (tier == 2):
				return "Tier %d: web on '%s'." % [tier, bench._glitch_layer.web_id]
			if tier == 2:
				await bench._on_calibrate_pressed()
			await bench._on_calibrate_pressed()
			if not bench._calibrated:
				return "Tier %d: not calibrated: %s" % [tier, bench._result_label.text]
			records.append((GameState.cal_log[-1] as Dictionary).duplicate(true))
			return "")
		if problem != "":
			return problem
	return "" if records[0] == records[1] else "With: %s\nWithout: %s" % records


func test_wet_hands_move_the_whole_panel_and_never_the_needle() -> String:
	return await _at_bench(func() -> void: _overdue(GameState, HYGRO, 8), func(bench: CalBenchUI) -> String:
		var layer: BenchGlitchLayer = bench._glitch_layer
		for game: Control in [bench._zero_game, bench._hold_game, bench._fixed_game, bench._pump_game]:
			game.call(&"play", 0.0, MinigameSettings.Mode.STANDARD, 42)
			var panel: Control = layer._game_up()
			if panel == null or panel.get_parent() != game:
				return "%s has no panel to sway." % game.name
			var home: Vector2 = panel.position
			var most: float = 0.0
			for i: int in 40:
				layer._process(0.05)
				most = maxf(most, panel.position.distance_to(home))
			if most < 1.0 or most > 10.0:
				return "%s sways %.1f px." % [game.name, most]
			GameSettings.set_reduced_effects(true)
			layer._process(0.05)
			GameSettings.set_reduced_effects(false)
			if not panel.position.is_equal_approx(home):
				return "%s sways with reduced effects, or is left askew." % game.name
			# From the Loom the bench is worked from afar.
			bench.instruments_only = true
			layer._process(0.05)
			layer.refresh(GameState, DAY)
			bench.instruments_only = false
			if not panel.position.is_equal_approx(home) or not layer._note.visible or layer._note.text.contains("wet"):
				return "Hands get wet through the Loom."
			layer._process(0.05)
			game.call(&"skip")
			layer._process(0.05)
			if not panel.position.is_equal_approx(home):
				return "%s is left askew when it ends." % game.name
		# The needle is a number of the game's own, which nothing here touches.
		var needles: Array[float] = []
		for wet: bool in [true, false]:
			GameState.hygrometer.cal_due_day = DAY - 8 if wet else 1000
			layer.refresh(GameState, DAY)
			bench._zero_game.play(0.0, MinigameSettings.Mode.STANDARD, 42)
			bench._zero_game.advance(0.33)
			layer._process(0.05)
			needles.append(bench._zero_game.needle())
			bench._zero_game.skip()
		return "" if needles[0] == needles[1] else "The needle stands at %s." % [needles])


# --- The dome ----------------------------------------------------------------------------------

func test_the_dome_bench_rains_and_stops() -> String:
	var effects: String = GameSettings.path
	GameSettings.path = EFFECTS_PATH
	GameSettings.set_reduced_effects(false)
	var problem: String = _farm(func(farm: GameStateScript) -> String:
		var bench := Node3D.new()
		_root().add_child(bench)
		var rain: BenchRain = BenchRain.attach(bench)
		farm.exposure_tier = 2
		var seen: Array = []
		for by: int in [-900, 8, -900]:
			_overdue(farm, HYGRO, by)
			rain.refresh(farm, DAY)
			seen.append([rain.visible, rain.falling()])
		_overdue(farm, HYGRO, 8)
		GameSettings.set_reduced_effects(true)
		rain.refresh(farm, DAY)
		seen.append([rain.visible, rain.falling()])
		bench.free()
		return "" if seen == [[false, false], [true, true], [false, false], [true, false]] else "In date, due, in date, due with reduced effects: %s." % [seen])
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(EFFECTS_PATH)
	GameSettings.path = effects
	return problem
