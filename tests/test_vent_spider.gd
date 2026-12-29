extends "res://tests/coop_net.gd"
## The Spider in the Vent: when the Basalt Thermal-Vent is out, the cup by temperature, limits
## tighter than the instruments' own, and her resin around the rover's pack.

const SPIDER: String = VentSpider.SPECIES
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const ZONE: String = ZoneHazards.ZONE
const SEED: int = 434343
const IDEAL_C: float = 34.0
const TunnelsScene: PackedScene = preload("res://scenes/basalt_tunnels.tscn")


## The first of her days from `from` on.
func _her_day(from: int = 1, world_seed: int = SEED) -> int:
	var day: int = from
	while VentSpider.vent_on(world_seed, day).is_empty():
		day += 1
	return day


## The clock on `day`, `minute` minutes into the vent's cycle.
func _clock(day: int, vent: Dictionary, minute: int) -> float:
	return day - 1 + (posmod(minute - int(vent["phase"]) - (day - 1) * 1440, ZoneHazards.PERIOD) + 200) / 1440.0


## A cell of floor beside the vent, not a vent itself.
func _beside(day: int, vent: Dictionary, world_seed: int = SEED) -> Vector3:
	var grid: PackedStringArray = ZoneDepth.layout(world_seed, ZONE, VentSpider.DEPTH, day)["grid"]
	var vents: Array = ZoneHazards.vents_for(world_seed, ZONE, VentSpider.DEPTH, day)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var cell: Vector2i = vent["cell"] + step
		if grid[cell.y][cell.x] == "." and ZoneHazards.vent_at(vents, cell).is_empty():
			return TunnelRock.at_in(grid, cell)
	return Vector3.INF


## A farm that may meet her, its rover beside her, five minutes into the vent's cool half.
func _ready_farm(farm: GameStateScript) -> void:
	farm.set_world_seed(SEED)
	farm.lab_gates_kept.append(VentSpider.GATE)
	farm.owned_standards[farm.get_sensor(farm.THERMOMETER_ID).calibrated_by] = 0
	farm.get_sensor(farm.THERMOMETER_ID).error = 0.0
	farm.hygrometer.error = 0.0
	farm.rover_in_tunnels = true
	farm.rover_zone = ZONE
	farm.rover_depth = VentSpider.DEPTH
	for who: String in [HOST, GUEST]:
		farm.player_places[who] = [ZONE, VentSpider.DEPTH]
	var day: int = _her_day()
	var vent: Dictionary = VentSpider.vent_on(SEED, day)
	GameClock.elapsed_days = _clock(day, vent, ZoneHazards.HOT_MINUTES + 5)
	farm.park_rover(farm.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, _beside(day, vent)))


func _run(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.local_player_id = HOST
	_ready_farm(farm)
	var out: Variant = body.call(farm)
	farm.free()
	FarmCommands.guest = guest
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early or did not return a String."


func _again(farm: GameStateScript) -> void:
	farm.enclosures.clear()
	farm.vent_spider_lost_day = 0


# --- When she is out ---------------------------------------------------------------

func test_one_day_in_each_three_is_hers_on_every_farm() -> String:
	for world_seed: int in [0, 7, SEED, -12345]:
		var last: int = 0
		var hers: int = 0
		for day: int in range(1, 301):
			if VentSpider.vent_on(world_seed, day).is_empty():
				continue
			hers += 1
			if day - last > 2 * VentSpider.RUN_DAYS:
				return "Farm %d waits from day %d to day %d." % [world_seed, last, day]
			last = day
		if hers < 98 or hers > 101:
			return "Farm %d has %d days of hers in 300, not about 100." % [world_seed, hers]
	return ""


func test_there_is_always_a_cool_way_to_her() -> String:
	if VentSpider.DEPTH != ZoneHazards.VENT_DEPTHS.max():
		return "She lives on the lowest level that has vents."
	for world_seed: int in [0, 7, SEED]:
		for day: int in range(1, 90):
			var vent: Dictionary = VentSpider.vent_on(world_seed, day)
			if vent.is_empty():
				continue
			var at: Vector3 = _beside(day, vent, world_seed)
			if not at.is_finite() or not VentSpider.reaches(vent, at) or VentSpider.reaches(vent, vent["at"]):
				return "Farm %d, day %d: the cup must reach her from beside the vent, and not from on it." % [world_seed, day]
			# Every vent as rock: the rover still gets there, so it never has to take a blast.
			var grid: PackedStringArray = ZoneDepth.layout(world_seed, ZONE, VentSpider.DEPTH, day)["grid"]
			for other: Dictionary in ZoneHazards.vents_for(world_seed, ZONE, VentSpider.DEPTH, day):
				var cell: Vector2i = other["cell"]
				grid[cell.y] = grid[cell.y].substr(0, cell.x) + "#" + grid[cell.y].substr(cell.x + 1)
			if not ZoneHazards.cell_of(at) in ZoneDepth.reachable(grid, ZoneDepth.START_CELL):
				return "Farm %d, day %d: she is only reached over a vent." % [world_seed, day]
	return ""


func test_she_sits_out_the_cool_half_until_the_grate_glows_again() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		var vent: Dictionary = farm.vent_spider_vent()
		for minute: int in ZoneHazards.PERIOD:
			GameClock.elapsed_days = _clock(day, vent, minute)
			var due: int = maxi(ZoneHazards.PERIOD - ZoneHazards.WARN_MINUTES - minute, 0) if minute >= ZoneHazards.HOT_MINUTES else 0
			if farm.vent_spider_minutes() != due:
				return "%d min into the cycle she has %d min left, not %d." % [minute, farm.vent_spider_minutes(), due]
			if due > 0 and ZoneHazards.glow(vent, GameClock.elapsed_days) > 0.1:
				return "She must be gone once the grate glows."
		return "")


func test_the_lab_the_level_and_a_catch_decide_whether_she_is_there() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var at: Vector3 = farm.rover_transforms[farm.TUNNEL_ROVER].origin
		if not farm.vent_spider_in_reach(at):
			return "She must be there to begin with."
		farm.lab_gates_kept.clear()
		if farm.vent_spider_in_reach(at):
			return "A young lab must not meet her."
		farm.lab_gates_kept.append(VentSpider.GATE)
		farm.rover_depth = 2
		if farm.catch_vent_spider(IDEAL_C) == "":
			return "She is on one level only."
		farm.rover_depth = VentSpider.DEPTH
		farm.catch_species(SPIDER)
		return "" if not farm.vent_spider_in_reach(at) else "Caught, she is not out too.")


func test_host_guest_and_a_loaded_farm_agree_and_no_saved_draw_is_spent() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var rng: int = farm.rng.state
		var loaded: GameStateScript = GameStateScript.new()
		loaded.build_registry()
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var problem: String = loaded.farm_from_dict(farm.farm_to_dict().duplicate(true))
		FarmCommands.guest = true
		var held: float = GameClock.elapsed_days
		problem += FarmSync.join(FarmSync.capture(farm), guest)
		FarmCommands.guest = false
		for day: int in range(1, 40):
			GameClock.elapsed_days = day - 1 + 0.31
			var said: Array = [farm, loaded, guest].map(func(gs: GameStateScript) -> Array: return [gs.vent_spider_vent(), gs.vent_spider_minutes()])
			if said[0] != said[1] or said[0] != said[2]:
				problem += "Day %d: %s" % [day, said]
		GameClock.elapsed_days = held
		farm.vent_spider_lost_day = GameClock.get_day_index()
		farm.pack_wrapped = true
		problem += loaded.farm_from_dict(farm.farm_to_dict().duplicate(true))
		if not loaded.vent_spider_vent().is_empty() or not loaded.pack_wrapped:
			problem += "A lost day and the wrap must be back after a load."
		FarmCommands.guest = true
		var heard: Array[bool] = []
		guest.vent_spider_changed.connect(func() -> void: heard.append(true))
		problem += FarmSync.update(FarmSync.capture(farm), guest)
		if not guest.vent_spider_vent().is_empty() or not guest.pack_wrapped or heard.size() != 1:
			problem += "A guest must hear of both."
		loaded.free()
		guest.free()
		return problem if farm.rng.state == rng else "Her days must not draw from the farm's own generator.")


func test_an_old_save_loads_and_a_bad_one_does_not() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var saved: Dictionary = farm.farm_to_dict()
		for wrong: Array in [["vent_spider_lost_day", -1], ["vent_spider_lost_day", "4"], ["pack_wrapped", 1]]:
			var bad: Dictionary = saved.duplicate(true)
			bad[wrong[0]] = wrong[1]
			if farm.farm_dict_problem(bad) == "":
				return "Must be refused: %s" % [wrong]
		farm.vent_spider_lost_day = 9
		farm.pack_wrapped = true
		saved.erase("vent_spider_lost_day")
		saved.erase("pack_wrapped")
		var problem: String = farm.farm_from_dict(saved)
		return problem if problem != "" or (farm.vent_spider_lost_day == 0 and not farm.pack_wrapped) else "An old save starts with neither.")


# --- The cup -------------------------------------------------------------------------

func test_the_cup_goes_by_the_truth_and_her_limit_not_by_the_reading_or_the_mpe() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var thermometer: DriftingSensor = farm.get_sensor(farm.THERMOMETER_ID)
		# Error, reading, caught, does the phone doubt the thermometer.
		for case: Array in [[0.0, 34.0, true, false], [0.0, 34.4, true, false], [0.0, 33.6, true, false], [0.0, 34.6, false, false], [0.0, 33.4, false, false],
				[0.4, 34.0, true, false], [0.45, 34.0, false, true], [-0.45, 34.0, false, true], [0.45, 34.4, true, false], [0.9, 34.0, false, true], [0.9, 34.8, true, false]]:
			_again(farm)
			thermometer.error = case[0]
			var answer: String = farm.catch_vent_spider(case[1])
			var line: String = farm.phone_log[-1]
			if answer != "" or farm.is_caught(SPIDER) != case[2] or line.contains("Was it right?") != case[3]:
				return "Wrong for %s: '%s', '%s'" % [case, answer, line]
			if absf(case[0]) == 0.45 and thermometer.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
				return "0.45 °C is inside the thermometer's own tolerance, and that is the point."
			if not case[2] and (not farm.vent_spider_vent().is_empty() or not line.contains("hot" if case[1] - case[0] > IDEAL_C else "cool")):
				return "Lost, she hides for the day, and the phone says which way: '%s'" % line
			var day: float = GameClock.elapsed_days
			GameClock.elapsed_days = _her_day(GameClock.get_day_index() + 1) - 1.0
			var back: bool = case[2] or not farm.vent_spider_vent().is_empty()
			GameClock.elapsed_days = day
			if not back:
				return "Lost, she is back on another day."
		return "")


func test_a_tagged_or_missing_thermometer_and_a_wrong_place_cost_nothing() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var thermometer: String = farm.THERMOMETER_ID
		var standard: String = farm.get_sensor(thermometer).calibrated_by
		farm.tagged_instruments.append(thermometer)
		if farm.catch_vent_spider(IDEAL_C) != TagOut.refusal(farm, thermometer) or TagOut.refusal(farm, thermometer) == "":
			return "A tag must stop the cup and say why."
		farm.tagged_instruments.clear()
		farm.tagged_instruments.append(farm.HYGROMETER_ID)
		if farm.vent_cup_problem() != "":
			return "This cup doesn't need the hygrometer."
		farm.tagged_instruments.clear()
		farm.owned_standards.erase(standard)
		if not farm.catch_vent_spider(IDEAL_C).contains("thermometer"):
			return "With no thermometer in service the cup must say so."
		farm.owned_standards[standard] = 0
		for reading: float in [NAN, INF, -0.1, 50.1]:
			if farm.catch_vent_spider(reading) == "":
				return "A reading of %f must be refused." % reading
		var beside: Transform3D = farm.rover_transforms[farm.TUNNEL_ROVER]
		for at: Vector3 in [farm.vent_spider_vent()["at"], beside.origin + Vector3(30.0, 0.0, 0.0)]:
			farm.park_rover(farm.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, at))
			if farm.catch_vent_spider(IDEAL_C) == "":
				return "On the vent or far from it, nothing is in reach."
		farm.park_rover(farm.TUNNEL_ROVER, beside)
		var up: float = GameClock.elapsed_days
		GameClock.elapsed_days += float(farm.vent_spider_minutes()) / 1440.0
		if farm.catch_vent_spider(IDEAL_C) == "":
			return "Down the vent she is out of reach."
		GameClock.elapsed_days = up
		farm.player_places["player_3"] = [ZONE, VentSpider.DEPTH]
		CoopRovers._drivers[farm.TUNNEL_ROVER] = [GUEST, Time.get_ticks_msec() + 100000]
		var other: String = farm.catch_vent_spider(IDEAL_C, "player_3")
		var early: bool = farm.is_caught(SPIDER) or farm.vent_spider_lost_day != 0
		var own: String = farm.catch_vent_spider(IDEAL_C, GUEST)
		CoopRovers._drivers.erase(farm.TUNNEL_ROVER)
		if other == "" or early or own != "" or not farm.is_caught(SPIDER):
			return "The driver has the cup, and nothing before it may cost her: '%s', '%s'" % [other, own]
		return "")


func test_a_guest_who_drives_catches_her() -> String:
	var elapsed: float = GameClock.elapsed_days
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	_ready_farm(farm)
	var guest: Node = _guest(host)
	var got: Array = _request(guest, &"catch_vent_spider", [IDEAL_C])
	_until(func() -> bool: return not got.is_empty())
	var problem: String = "" if got == [""] and farm.is_caught(SPIDER) else "Got %s" % [got]
	if problem == "" and not guest.commands.state.enclosures.is_empty():
		problem = "The guest waits to hear of the catch from the host."
	problem = _finish(problem)
	GameClock.elapsed_days = elapsed
	return problem


func test_her_rules_are_told_once_a_day_near_her_vent() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var vent: Dictionary = farm.vent_spider_vent()
		var rules: String = VentSpider.WORDS["rules"]
		var beside: Vector3 = farm.rover_transforms[farm.TUNNEL_ROVER].origin
		farm.watch_vents(farm.TUNNEL_ROVER, vent["at"] + Vector3(30.0, 0.0, 0.0), HOST)
		if farm.phone_log.has(rules):
			return "Far off there is nothing to tell."
		GameClock.elapsed_days = _clock(GameClock.get_day_index(), vent, 5)  # hot: she is below, and due
		for i: int in 3:
			farm.watch_vents(farm.TUNNEL_ROVER, beside, HOST)
		return "" if farm.phone_log.count(rules) == 1 else "Told %d times." % farm.phone_log.count(rules))


func test_the_cup_panel_shows_temperature_and_whose_tolerance_it_is() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cup := CatchCupUI.new()
	tree.root.add_child(cup)
	var readings: Array[float] = []
	cup.closed.connect(func(reading: float) -> void: readings.append(reading))
	cup.open(true)
	for i: int in 5:
		cup._mist.pressed.emit()
	var problem: String = ""
	if cup._mist.text != "WARM" or cup._vent.text != "COOL" or cup._reading.text != "Thermometer reads 34.0 °C" or cup._ideal.text != "Ideal temperature (34.0 ± 0.4) °C":
		problem = "Got '%s', '%s', '%s'" % [cup._mist.text, cup._reading.text, cup._ideal.text]
	elif not GameState.is_tagged(GameState.THERMOMETER_ID) and not cup._band.text.contains("to its own ± 0.5 °C"):
		problem = "The band must say whose it is: '%s'" % cup._band.text
	cup._vent.pressed.emit()
	cup._on_close()
	if problem == "" and readings != [33.8]:
		problem = "Closed at %s, not 33.8." % [readings]
	for i: int in 40:
		cup._mist.pressed.emit()
	if problem == "" and cup.reading_c != VentSpider.CUP_MAX_C:
		problem = "The cup stops at the thermometer's range."
	cup.open()
	if problem == "" and (cup._mist.text != "MIST" or not cup._reading.text.begins_with("Hygrometer")):
		problem = "Over the Sentinel it goes by humidity as before."
	cup.free()
	return problem


# --- Her tank --------------------------------------------------------------------------

func test_her_molt_stops_at_her_limits_with_both_instruments_in_tolerance() -> String:
	return _run(func(farm: GameStateScript) -> String:
		farm.catch_species(SPIDER)
		var thermometer: DriftingSensor = farm.get_sensor(farm.THERMOMETER_ID)
		# Hygrometer error, thermometer error, what holds her molt.
		for case: Array in [[1.5, 0.4, ""], [-1.5, -0.4, ""], [1.6, 0.0, "humidity out of range"], [0.0, -0.41, "temperature out of range"], [1.6, 0.45, "temperature and humidity out of range"]]:
			farm.hygrometer.error = case[0]
			thermometer.error = case[1]
			if farm.hygrometer.get_band() != DriftingSensor.Band.IN_BAND or thermometer.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
				return "Every case here must be in tolerance for the instruments."
			var before: float = farm.enclosures[SPIDER]["molt_progress"]
			farm._tick_enclosures(0.01)
			if farm.enclosure_pause_reason(SPIDER) != case[2] or (farm.enclosures[SPIDER]["molt_progress"] > before) != (case[2] == ""):
				return "%s: '%s'" % [case, farm.enclosure_pause_reason(SPIDER)]
		if farm.enclosure_text(SPIDER).count(VentSpider.WORDS["tank"]) != 1:
			return "Her tank must say once that she needs a closer check: '%s'" % farm.enclosure_text(SPIDER)
		return "")


## The sums in the pull request, from the same data the game uses.
func test_the_hygrometer_leaves_her_limit_long_before_its_own_and_the_bench_can_still_tell() -> String:
	return _run(func(farm: GameStateScript) -> String:
		# Instrument, her limit, days to it from the worst as-left, U (k = 2) for a new operator, limit / U.
		for row: Array in [[farm.HYGROMETER_ID, "humidity_tolerance_pct", 4.33, 0.82, 1.8], [farm.THERMOMETER_ID, "temp_tolerance_c", 18.5, 0.115, 3.5]]:
			var sensor: DriftingSensor = farm.get_sensor(row[0])
			var limit: float = farm._species_number(SPIDER, row[1])
			var days: float = (limit - sensor.as_left_residual) / sensor.daily_drift_rate
			var u: float = farm.calibration_budget(row[0], HOST)["expanded_uncertainty"]
			if limit >= sensor.mpe or absf(days - float(row[2])) > 0.01 or absf(u - float(row[3])) > 0.006 or absf(limit / u - float(row[4])) > 0.06:
				return "%s: limit %s, %s d, U %s, ratio %s" % [row[0], limit, days, u, limit / u]
			sensor._sign = 1.0
			sensor.error = sensor.as_left_residual
			sensor.advance_days(days + 0.1)
			if absf(sensor.error) <= limit or sensor.get_band() != DriftingSensor.Band.IN_BAND and row[0] == farm.HYGROMETER_ID:
				return "%s must be past her limit and still in tolerance." % row[0]
		return "")


# --- Her resin -------------------------------------------------------------------------

func _wear(farm: GameStateScript, heat: bool) -> Array[float]:
	farm.zone_heat_trip = heat
	var tire: DriftingSensor = farm.get_sensor(farm.TIRE_ID)
	var before: Array[float] = [farm.steering.error, tire.error]
	farm.add_rover_usage(10.0, HOST, farm.TUNNEL_ROVER)
	return [absf(farm.steering.error - before[0]), absf(tire.error - before[1])]


func test_the_wrap_takes_one_spool_and_keeps_heat_out_and_nothing_else() -> String:
	return _run(func(farm: GameStateScript) -> String:
		farm.owned_standards["reference_gauge"] = 0
		farm.steering.error = 0.0
		farm.get_sensor(farm.TIRE_ID).error = 0.0
		var plain: Array[float] = _wear(farm, false)
		var hot: Array[float] = _wear(farm, true)
		if farm.wrap_rover_pack() == "" or farm.pack_wrapped:
			return "With no spool there is nothing to wrap it in."
		farm._add_spool(&"curlyhair")
		farm._add_spool(StringName(SPIDER), true)
		if farm.wrap_rover_pack() == "" or farm.optical_silk_spools != 2:
			return "Another silk or a damaged spool will not do."
		farm._add_spool(StringName(SPIDER))
		if farm.wrap_rover_pack(HOST) != "" or not farm.pack_wrapped or farm.optical_silk_spools != 2:
			return "One whole spool wraps it."
		farm._add_spool(StringName(SPIDER))
		if farm.wrap_rover_pack() == "" or farm.optical_silk_spools != 3:
			return "It is wrapped once."
		var wrapped: Array[float] = _wear(farm, true)
		var wrapped_plain: Array[float] = _wear(farm, false)
		for i: int in 2:
			if plain[i] <= 0.0 or not is_equal_approx(hot[i], plain[i] * ZoneHazards.DRIFT_MULTIPLIER) \
					or not is_equal_approx(wrapped[i], plain[i]) or not is_equal_approx(wrapped_plain[i], plain[i]):
				return "Wear: plain %s, hot %s, wrapped and hot %s, wrapped %s." % [plain, hot, wrapped, wrapped_plain]
		return "")


func test_a_blast_on_a_wrapped_pack_says_so() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var vent: Dictionary = farm.vent_spider_vent()
		var day: int = GameClock.get_day_index()
		GameClock.elapsed_days = _clock(day, vent, 5)
		farm.park_rover(farm.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, vent["at"]))
		farm.pack_wrapped = true
		if farm.enter_vent(vent["id"], day, HOST) != "" or not farm.phone_log.has(VentSpider.WORDS["held"]) or farm.phone_log.has(ZoneHazards.WORDS["struck"]):
			return "Got %s" % [farm.phone_log]
		return "")


func test_her_first_spool_says_what_it_is_for() -> String:
	return _run(func(farm: GameStateScript) -> String:
		farm.catch_species(SPIDER)
		farm._tick_enclosures(farm.tank_molt_days(SPIDER) + 0.0001)
		if not farm.collect_enclosure_spool(SPIDER, HOST, false, true) or farm.phone_log.has(VentSpider.WORDS["resin"]):
			return "A damaged spool cannot wrap the pack."
		for wrapped: bool in [false, true]:
			farm.pack_wrapped = wrapped
			farm.phone_log.clear()
			farm._tick_enclosures(farm.tank_molt_days(SPIDER) + 0.0001)
			if not farm.collect_enclosure_spool(SPIDER) or farm.phone_log.has(VentSpider.WORDS["resin"]) == wrapped:
				return "Wrapped %s: %s" % [wrapped, farm.phone_log]
		return "")


func test_resin_tip_explains_the_wrap_without_sending_a_rover_into_the_tubes() -> String:
	var tip: String = VentSpider.WORDS["resin"].to_lower()
	if "park" in tip or "lava tubes" in tip or "one spool" not in tip or "vent heat" not in tip:
		return "The resin tip should explain the protection without directions to park underground."
	return ""


func test_a_new_trip_never_suggests_parking_in_the_tubes() -> String:
	return _run(func(farm: GameStateScript) -> String:
		farm.rover_zone = ""
		farm.player_places = {HOST: [ZonePresence.DOME, 0]}
		farm.zones_unlocked.append(ZONE)
		GameClock.elapsed_days = 0.25
		farm.catch_species(SPIDER)
		farm._tick_enclosures(farm.tank_molt_days(SPIDER) + 0.0001)
		if not farm.collect_enclosure_spool(SPIDER) or farm.phone_log.has(VentSpider.WORDS["resin"]):
			return "The first spool at home should not suggest parking underground."
		var walkers := preload("res://scripts/autoload/CoopWalkers.gd").new()
		walkers.farm = farm
		walkers.session = CoopSession
		farm.walkers_node = walkers
		var trip := farm.fast_travel(ZONE, HOST)
		farm.walkers_node = null
		walkers.free()
		if trip != "" or not farm.trip_on_foot:
			return "Expected a new trip on foot: " + trip
		farm._tick_enclosures(farm.tank_molt_days(SPIDER) + 0.0001)
		if not farm.collect_enclosure_spool(SPIDER) or farm.phone_log.has(VentSpider.WORDS["resin"]):
			return "A trip on foot has no rover to park."
		return "")


func test_a_robots_spool_does_not_tell_the_player_what_it_is_for() -> String:
	return _run(func(farm: GameStateScript) -> String:
		farm.catch_species(SPIDER)
		farm._tick_enclosures(farm.tank_molt_days(SPIDER) + 0.0001)
		if not farm.collect_enclosure_spool(SPIDER, "", true) or farm.phone_log.has(VentSpider.WORDS["resin"]):
			return "A robot's spool said it: %s" % [farm.phone_log]
		return "")


# --- In the tunnels ----------------------------------------------------------------------

## The real scene, on her level on one of her days.
func test_she_is_seen_the_key_opens_the_cup_and_the_wrap_waits_its_turn() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var Walk: GDScript = load("res://tests/test_tunnel_walk_scene.gd")
	var stage: RefCounted = Walk.new()
	await stage._open(VentSpider.DEPTH)
	stage._scene.free()
	var day: int = _her_day(1, 0)
	var vent: Dictionary = VentSpider.vent_on(0, day)
	GameState.lab_gates_kept.append(VentSpider.GATE)
	GameState.owned_standards[GameState.get_sensor(GameState.THERMOMETER_ID).calibrated_by] = 0
	GameState.get_sensor(GameState.THERMOMETER_ID).error = 0.0
	GameState._add_spool(StringName(SPIDER))
	GameClock.elapsed_days = _clock(day, vent, ZoneHazards.HOT_MINUTES + 5)
	ZoneDepth.follow(VentSpider.DEPTH, 0, day, ZONE, GameState.basalt_cleared)
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, _beside(day, vent, 0))
	var scene: Node = TunnelsScene.instantiate()
	stage._scene = scene
	tree.root.add_child(scene)
	await tree.physics_frame
	await tree.physics_frame
	var find: Dictionary = { "id": "d3_f0", "kind": "ore", "cell": ZoneHazards.cell_of(scene._rover.global_position) }
	ZoneDepth.local_layout["finds"].push_front(find)  # one lies in reach too
	scene._process(0.0)
	var found: Array[Node] = scene.find_children("*", "VentSpider", true, false)
	var problem: String = ""
	if found.size() != 1 or not (found[0] as Node3D).visible or (found[0] as Node3D).position.distance_to(vent["at"]) > 1.5:
		problem = "She must be seen on her vent's rim: %s" % [found]
	elif scene.verb_target().get("verb", "") != "Open catch cup":
		problem = "The key must offer the cup: %s" % scene.verb_target()
	elif not scene._hub_near.is_empty():
		problem = "While it does, the phone must not say it takes the find."
	else:
		stage._key(KEY_E)
		var cup: CatchCupUI = scene._cup
		if not cup.visible or not cup.by_temperature:
			problem = "The key must open the cup by temperature."
		ZoneDepth.local_layout["finds"].erase(find)
		GameClock.elapsed_days = _clock(day, vent, ZoneHazards.PERIOD - ZoneHazards.WARN_MINUTES)
		scene._process(0.0)
		(found[0] as VentSpider)._process(10.0)
		if problem == "" and (cup.visible or (found[0] as Node3D).visible or not stage._said(VentSpider.WORDS["gone"])):
			problem = "Down she goes, the cup shuts, and the phone says why."
		if problem == "" and scene.verb_target().get("verb", "") != "Take a vent sample":
			problem = "Then the vent's own sample is next: %s" % scene.verb_target()
		scene._rover.global_position = TunnelRock.at(ZoneDepth.START_CELL)
		scene._exit_pad.rover_inside = false
		scene._process(0.0)
		if problem == "" and scene.verb_target().get("verb", "") != "Wrap the pack in resin":
			problem = "With nothing else near, the spool can be used: %s" % scene.verb_target()
		if problem == "":
			stage._key(KEY_E)
			await tree.process_frame
			scene._process(0.0)
			if not GameState.pack_wrapped or scene.verb_target().get("verb", "") == "Wrap the pack in resin":
				problem = "The key must wrap the pack, once."
	return stage._finish(problem)


func test_a_wrap_asked_for_from_another_zone_spends_nothing() -> String:
	return _run(func(farm: GameStateScript) -> String:
		farm._add_spool(StringName(SPIDER))
		var spools: int = farm.optical_silk_spools
		farm.rover_zone = AquiferDepth.ZONE  # a guest's odd request: the rover is not in the Lava Tubes
		var answer: String = farm.wrap_rover_pack(HOST)
		if answer == "" or farm.pack_wrapped or farm.optical_silk_spools != spools:
			return "Outside the Lava Tubes: said \"%s\", wrapped %s, %d spools of %d." % [answer, farm.pack_wrapped, farm.optical_silk_spools, spools]
		farm.rover_zone = farm.TUNNELS_ZONE
		if farm.wrap_rover_pack(HOST) != "" or not farm.pack_wrapped or farm.optical_silk_spools != spools - 1:
			return "In the Lava Tubes it still wraps."
		return "")


func test_a_saved_loss_day_must_be_a_real_day() -> String:
	return _run(func(farm: GameStateScript) -> String:
		var saved: Dictionary = farm.farm_to_dict()
		for wrong: Variant in [GameState.BELT_SPIDER_DAY_MAX + 1, 4.5, 1.0e12]:
			var bad: Dictionary = saved.duplicate(true)
			bad["vent_spider_lost_day"] = wrong
			if farm.farm_dict_problem(bad) == "":
				return "A loss day of %s must be refused." % [wrong]
		var good: Dictionary = saved.duplicate(true)
		good["vent_spider_lost_day"] = 12
		return farm.farm_dict_problem(good))
