extends "res://tests/coop_farm.gd"
## Glitch Pack A (slice 411): which glitch shows at which tier, what it names, when it
## stops, and how short and far apart the steering flips are.

const ENCODER: String = "rover_steering_encoder"
const TIMEBASE: String = "relay_timebase"
const HYGRO: String = "hygrometer"


func _farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(411)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 8.0)
	for id: String in farm.all_standard_ids():
		farm.owned_standards[id] = true
	_in_date(farm)
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


func _in_date(farm: GameStateScript) -> void:
	for id: String in farm.sensors:
		farm.get_sensor(id).cal_due_day = 1000
		farm.get_sensor(id).cal_interval_days = 4
	farm.suspect_units.clear()


func _overdue(farm: GameStateScript, id: String, day: int, by: int = 8) -> void:
	farm.get_sensor(id).cal_due_day = day - by


func test_an_in_spec_farm_sees_none_of_it() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in [ENCODER, TIMEBASE, HYGRO]:
			_overdue(farm, id, 20)
		farm.exposure_tier = 0
		var now: Dictionary = Glitches.of(farm, 20)
		if now["clock"] != "" or now["rover"] != "" or not now["stickers"].is_empty():
			return "An IN SPEC farm has %s." % [now]
		return "")


func test_each_glitch_starts_at_its_tier_and_names_its_instrument() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in [ENCODER, TIMEBASE, HYGRO]:
			_overdue(farm, id, 20)
		farm.exposure_tier = 1
		var wobbly: Dictionary = Glitches.of(farm, 20)
		var due: Array = wobbly["stickers"].duplicate()
		due.sort()
		if wobbly["clock"] != TIMEBASE or due != [HYGRO, TIMEBASE, ENCODER] or wobbly["rover"] != "":
			return "WOBBLY has %s." % [wobbly]
		farm.exposure_tier = 2
		if Glitches.of(farm, 20)["rover"] != ENCODER:
			return "WONKY does not flip the steering."
		_overdue(farm, ENCODER, 20, 1)
		if Glitches.of(farm, 20)["rover"] != "":
			return "A day overdue already flips the steering."
		return "")


func test_the_clock_needs_the_timebase_or_three_due() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 1
		_overdue(farm, HYGRO, 20)
		_overdue(farm, "soil_probe", 20)
		if Glitches.of(farm, 20)["clock"] != "":
			return "Two due instruments move the clock."
		_overdue(farm, "field_meter_dc", 20)
		var cause: String = Glitches.of(farm, 20)["clock"]
		if not cause in [HYGRO, "soil_probe", "field_meter_dc"]:
			return "Three due instruments give the cause '%s'." % cause
		farm.get_sensor("soil_probe").cal_due_day = 1000
		if Glitches.of(farm, 20)["clock"] != "":
			return "Calibrating one did not stop the clock."
		return "")


func test_a_recall_counts_and_a_calibration_stops_it() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 2
		farm.suspect_units[ENCODER] = true
		if Glitches.of(farm, 20)["rover"] != ENCODER or Glitches.of(farm, 20)["stickers"] != [ENCODER]:
			return "A recalled encoder gives %s." % [Glitches.of(farm, 20)]
		farm.suspect_units.clear()
		_overdue(farm, TIMEBASE, 20)
		if Glitches.of(farm, 20)["clock"] != TIMEBASE:
			return "The overdue timebase leaves the clock alone."
		farm.get_sensor(TIMEBASE).cal_due_day = 24
		var after: Dictionary = Glitches.of(farm, 20)
		if after["clock"] != "" or after["rover"] != "" or not after["stickers"].is_empty():
			return "After calibrating: %s." % [after]
		return "")


func test_drift_alone_shows_nothing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 3
		farm.hygrometer.error += 25.0
		farm.steering.error += 25.0
		var now: Dictionary = Glitches.of(farm, 20)
		if now["clock"] != "" or now["rover"] != "" or not now["stickers"].is_empty():
			return "An error no calibration has shown gives %s." % [now]
		return "")


func test_host_and_guest_see_the_same_glitches_that_day() -> String:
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
		if Glitches.of(farm, day)["stickers"].is_empty():
			return "Nothing to compare."
		return "" if theirs.world_seed == farm.world_seed else "The seeds differ.")


func test_the_hedge_keeps_the_real_time() -> String:
	var said: String = Glitches.hedge("DAY 3  14:07")
	return "" if said == "DAY 3  about 14:07, probably" else said


## Run the flip timer for ten driving minutes and check every spike.
func test_flips_are_warned_short_and_far_apart() -> String:
	var glitch := SteerGlitch.new()
	var tick: float = 0.05
	var last: SteerGlitch.Phase = SteerGlitch.Phase.WAITING
	var held: float = 0.0
	var flips: int = 0
	for i: int in int(600.0 / tick):
		var now: SteerGlitch.Phase = glitch.step(tick, 411, 3, true, true, true, true)
		if now == last:
			held += tick
			continue
		if last == SteerGlitch.Phase.WAITING and flips > 0 and held < Glitches.number("rover/gap_s", 0.0) - 0.2:
			return "Only %.1f s between flips." % held
		if last == SteerGlitch.Phase.WARNING and held < Glitches.number("rover/warn_s", 0.0) - 0.2:
			return "Only %.1f s of warning." % held
		if last == SteerGlitch.Phase.FLIPPING:
			flips += 1
			if held > Glitches.number("rover/flip_s", 0.0) + 0.1:
				return "A flip lasted %.1f s." % held
		if now == SteerGlitch.Phase.FLIPPING and last != SteerGlitch.Phase.WARNING:
			return "A flip came with no warning."
		last = now
		held = tick
	if flips < 4 or Glitches.number("rover/flip_s", 0.0) > 2.0 or Glitches.number("rover/gap_s", 0.0) < 30.0:
		return "%d flips; limits %s." % [flips, DataManager.get_value(Glitches.TABLE, "rover", {})]
	for i: int in 20:
		if Glitches.spike_gap_s(411, 3, i) != Glitches.spike_gap_s(411, 3, i):
			return "The same day gives another gap."
	return ""


func test_anything_unsafe_calls_the_flip_off() -> String:
	for unsafe: Array in [[false, true, true], [true, false, true], [true, true, false]]:
		var glitch := SteerGlitch.new()
		for i: int in 3000:
			if glitch.step(0.1, 411, 3, true, true, true, true) == SteerGlitch.Phase.FLIPPING:
				break
		if glitch.phase != SteerGlitch.Phase.FLIPPING:
			return "Never flipped."
		if glitch.step(0.1, 411, 3, unsafe[0], unsafe[1], true, unsafe[2]) != SteerGlitch.Phase.WAITING:
			return "Still flipping with %s." % [unsafe]
		# Back in the seat and clear, it waits out the whole gap again.
		for i: int in int(Glitches.number("rover/gap_s", 40.0) / 0.1) - 1:
			if glitch.step(0.1, 411, 3, true, true, true, true) != SteerGlitch.Phase.WAITING:
				return "Flipped again straight away."
	return ""


func test_a_parked_rover_does_not_count_down() -> String:
	var glitch := SteerGlitch.new()
	for i: int in 6000:
		if glitch.step(0.1, 411, 3, true, true, false, true) != SteerGlitch.Phase.WAITING:
			return "A parked rover flipped."
	return ""


func test_reduced_effects_gives_plain_text_only() -> String:
	var said: String = SteerGlitch.line("Steering", SteerGlitch.Phase.WAITING, true)
	if not said.contains("Steering") or said.contains("swap"):
		return "Reduced effects says '%s'." % said
	return "" if SteerGlitch.line("Steering", SteerGlitch.Phase.WAITING, false) == "" else "A line with no flip."


func test_stickers_appear_stop_and_hold_still_with_reduced_effects() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var was: String = GameSettings.path
		GameSettings.path = "user://test_glitches_settings.cfg"
		GameSettings.set_reduced_effects(true)
		var models := Node3D.new()
		var probe := Node3D.new()
		probe.name = "SoilProbeModel"
		models.add_child(probe)
		var camera := Camera3D.new()
		models.add_child(camera)
		(Engine.get_main_loop() as SceneTree).root.add_child(models)
		camera.make_current()
		var stickers := GlitchStickers.attach(models, models)
		farm.exposure_tier = 1
		_overdue(farm, "soil_probe", 20)
		stickers.refresh(farm, 20)
		var problem: String = "" if stickers.shown_ids() == ["soil_probe"] else "Stickers: %s." % [stickers.shown_ids()]
		if problem == "":
			var sticker: CalSticker = probe.get_child(0)
			sticker._process(0.1)
			if not sticker.disc.basis.is_equal_approx(Basis.IDENTITY):
				problem = "The sticker turns with reduced effects."
			GameSettings.set_reduced_effects(false)
			probe.position = Vector3(5.0, 0.0, 2.0)
			sticker._process(0.1)
			if problem == "" and sticker.disc.basis.is_equal_approx(Basis.IDENTITY):
				problem = "The sticker does not turn."
			if problem == "" and not sticker.global_position.is_equal_approx(probe.position + sticker.offset):
				problem = "The sticker stayed behind at %s." % sticker.global_position
		farm.get_sensor("soil_probe").cal_due_day = 24
		stickers.refresh(farm, 20)
		if problem == "" and not stickers.shown_ids().is_empty():
			problem = "Calibrated, and the sticker stays."
		models.free()
		GameSettings.set_reduced_effects(false)
		DirAccess.remove_absolute(GameSettings.path)
		GameSettings.path = was
		return problem)


func test_the_rover_slows_and_only_the_flip_swaps() -> String:
	var glitch := SteerGlitch.new()
	var seen: Dictionary = {}
	for i: int in 3000:
		var now: SteerGlitch.Phase = glitch.step(0.1, 411, 3, true, true, true, true)
		seen[now] = true
		var slow: float = Glitches.number("rover/flip_speed_mps", 0.0)
		if (glitch.top_speed(7.5) == 7.5) != (now == SteerGlitch.Phase.WAITING) or glitch.top_speed(7.5) < slow:
			return "Top speed %.1f in phase %d." % [glitch.top_speed(7.5), now]
		if (glitch.steer_sign() < 0.0) != (now == SteerGlitch.Phase.FLIPPING):
			return "Steering sign %.0f in phase %d." % [glitch.steer_sign(), now]
	# A flip at its capped speed cannot reach what the hazard check keeps clear.
	if Glitches.number("rover/flip_speed_mps", 99.0) * Glitches.number("rover/flip_s", 99.0) >= Glitches.number("rover/hazard_m", 0.0):
		return "A flip can cover the whole clear distance."
	return "" if seen.size() == 3 else "Not every phase ran."


func test_dug_cells_stonework_water_and_the_edge_are_hazards() -> String:
	var dug: Dictionary = GameState.dug.duplicate()
	var stones: Dictionary = GameState.stone_pieces.duplicate()
	GameState.dug.clear()
	GameState.stone_pieces.clear()
	var rover := RoverController.new()
	var clear := Vector2.INF
	for x: int in range(-30, 31, 3):
		for y: int in range(-30, 31, 3):
			if clear == Vector2.INF and not rover.ground_hazard(Vector2(x, y)):
				clear = Vector2(x, y)
	var problem: String = "" if clear != Vector2.INF else "No clear ground anywhere."
	if problem == "":
		var near: Vector2i = Terrain.cell_at(clear + Vector2(5.0, 0.0))
		GameState.dug[near] = 1
		if not rover.ground_hazard(clear):
			problem = "A dug cell 5 m off is not a hazard."
		GameState.dug.clear()
		GameState.stone_pieces[near] = 1
		if problem == "" and not rover.ground_hazard(clear):
			problem = "A stone piece 5 m off is not a hazard."
		if problem == "" and not rover.ground_hazard(Vector2(Terrain.HALF_M - 4.0, clear.y)):
			problem = "The land's edge is not a hazard."
	if problem == "":
		var rocks := Node3D.new()
		var rock := Node3D.new()
		rock.position = Vector3(clear.x + 5.0, 0.0, clear.y)
		rocks.add_child(rock)
		rover.boulders_root = rocks
		if not rover.ground_hazard(clear):
			problem = "A boulder 5 m off is not a hazard."
		rover.boulders_root = null
		rocks.free()
	if problem == "":
		var wet: bool = false
		for x: int in range(-60, 61):
			for y: int in range(-60, 61):
				var at := Vector2(x, y)
				if not wet and (Terrain.is_deep(at) or PitWater.is_deep(at)):
					wet = true
					if not rover.ground_hazard(at + Vector2(3.0, 0.0)):
						problem = "Deep water 3 m off is not a hazard."
		if not wet:
			problem = "No deep water found to test."
	rover.free()
	GameState.dug.assign(dug)
	GameState.stone_pieces.assign(stones)
	return problem
