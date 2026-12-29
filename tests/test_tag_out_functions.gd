extends "res://tests/coop_net.gd"
## What a red tag stops, function by function (TagOut.STOPS and STANDARD_STOPS). Each test shows an
## instrument working, stopping while it is tagged DO NOT USE, and working again once the tag is off.

const HOST: String = GameState.HOST_PLAYER_ID


## A fresh farm on a quiet morning, with every instrument's drift limit lifted and the clock restored.
func _farm(body: Callable, world_seed: int = 410) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	var walkers_out: Dictionary = CoopWalkers.out.duplicate(true)
	var walkers_riding: Dictionary = CoopWalkers.riding.duplicate(true)
	var walkers_zone: Dictionary = CoopWalkers.in_zone.duplicate(true)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(world_seed)
	farm.reset_credibility()
	for id: String in farm.sensors:
		farm.get_sensor(id).max_error = INF
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	CoopWalkers.out = walkers_out
	CoopWalkers.riding = walkers_riding
	CoopWalkers.in_zone = walkers_zone
	return out if out is String else "The test stopped early."


## Puts an instrument in service (owning the standard it is calibrated by) and hangs the tag.
func _tag(farm: GameStateScript, id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null:
		return "No instrument %s." % id
	farm.owned_standards[id if sensor.role == "standard" else sensor.calibrated_by] = 0
	var why: String = farm.set_tag_out(id, true)
	if why != "":
		return "Could not tag %s: %s" % [id, why]
	return "" if farm.is_tagged(id) else "%s should be tagged." % id


func _untag(farm: GameStateScript, id: String) -> String:
	var why: String = farm.set_tag_out(id, false)
	if why != "" or farm.is_tagged(id):
		return "Could not take the tag off %s: %s" % [id, why]
	return ""


## Tunes a unit so it reads true and is not due.
func _tune(farm: GameStateScript, id: String) -> void:
	var sensor: DriftingSensor = farm.get_sensor(id)
	sensor.error = 0.0
	sensor.cal_due_day = GameClock.get_day_index() + 5
	sensor.last_cal_day = maxi(sensor.last_cal_day, 0)


## The host on foot at `at`, and the tractor parked at `rover_at`.
func _stand_with_tractor(farm: GameStateScript, at: Vector3, rover_at: Vector3) -> void:
	farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, rover_at))
	CoopWalkers.riding.erase(HOST)
	CoopWalkers.in_zone.erase(HOST)
	CoopWalkers.out[HOST] = [at.x, at.y, at.z, 0.0, 0.0]


func _count(farm: GameStateScript, key: String) -> int:
	return int((farm.action_counts.get(HOST, {}).get(key, {}) as Dictionary).get("count", 0))


# --- Climate: the hygrometer and the terrarium thermometer ---------------------------------------

func test_a_tagged_climate_instrument_holds_the_molt_and_hides_the_other_causes() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in [farm.HYGROMETER_ID, farm.THERMOMETER_ID]:
			var other: String = farm.THERMOMETER_ID if id == farm.HYGROMETER_ID else farm.HYGROMETER_ID
			farm.owned_standards[farm.get_sensor(farm.THERMOMETER_ID).calibrated_by] = 0
			farm.owned_standards[farm.get_sensor(farm.HYGROMETER_ID).calibrated_by] = 0
			# Both read true: nothing holds the molt.
			farm.get_sensor(id).error = 0.0
			farm.get_sensor(other).error = 0.0
			if farm.is_molt_paused() or farm.molt_pause_reason() != "" or farm.climate_tag_reason() != "":
				return "%s: a true climate should not hold the molt." % id
			# Tagged: the molt waits and the reason is the tag.
			var why: String = _tag(farm, id)
			if why != "":
				return why
			if not farm.is_molt_paused() or farm.climate_tag_reason() == "" or not farm.climate_tag_reason().contains(TagOut.TAG):
				return "%s: a tagged climate instrument should hold the molt: '%s'" % [id, farm.climate_tag_reason()]
			if farm.molt_pause_reason() != farm.climate_tag_reason() or farm.enclosure_pause_reason("main") != farm.climate_tag_reason() and farm.enclosure_pause_reason("main") != "":
				return "%s: the tag should be the reason given: '%s'" % [id, farm.molt_pause_reason()]
			# The other one drifts out: its cause is not named while the tag is up.
			farm.get_sensor(other).error = 1000.0
			var hidden: String = farm.molt_pause_reason()
			if hidden != farm.climate_tag_reason() or hidden.contains("out of range"):
				return "%s: other climate causes should be hidden while tagged: '%s'" % [id, hidden]
			# Tag off: the other cause, and only that, holds the molt.
			why = _untag(farm, id)
			if why != "":
				return why
			if farm.climate_tag_reason() != "" or not farm.is_molt_paused() or not farm.molt_pause_reason().ends_with("out of range"):
				return "%s: with the tag off the other cause should show: '%s'" % [id, farm.molt_pause_reason()]
			farm.get_sensor(other).error = 0.0
			if farm.is_molt_paused():
				return "%s: the molt should run again once the tag is off and both read true." % id
		return ""
	)


func test_a_tagged_hygrometer_does_not_hide_its_own_drift_after_the_tag_is_off() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.hygrometer.error = 1000.0
		if _tag(farm, farm.HYGROMETER_ID) != "":
			return "The hygrometer should take a tag."
		if farm.molt_pause_reason() != farm.climate_tag_reason():
			return "Its own drift should not be named while it is tagged: '%s'" % farm.molt_pause_reason()
		if _untag(farm, farm.HYGROMETER_ID) != "" or farm.molt_pause_reason() != "humidity out of range":
			return "Once the tag is off the drift should hold the molt: '%s'" % farm.molt_pause_reason()
		return ""
	)


func _sentinel_out(farm: GameStateScript) -> void:
	farm.rover_in_tunnels = true
	farm.rover_lights = false
	farm.sentinel_out = true
	farm.sentinel_days_unseen = 4
	farm.hygrometer.error = 0.0
	farm.park_rover(farm.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, farm.SENTINEL_AT + Vector3(3.0, 0.0, 0.0)))
	farm.rover_zone = farm.TUNNELS_ZONE
	farm.rover_depth = 0
	farm.player_places[HOST] = [farm.TUNNELS_ZONE, 0]


func test_a_tagged_hygrometer_cannot_catch_the_sentinel() -> String:
	var ideal: float = 0.0
	# Before the tag it catches.
	var before: String = _farm(func(farm: GameStateScript) -> String:
		_sentinel_out(farm)
		ideal = farm._species_number(farm.SENTINEL, "ideal_humidity_pct")
		if farm.catch_sentinel(ideal, HOST) != "" or farm.sentinel_out:
			return "Untagged, the hygrometer should catch the sentinel."
		return ""
	)
	if before != "":
		return before
	return _farm(func(farm: GameStateScript) -> String:
		_sentinel_out(farm)
		var why: String = _tag(farm, farm.HYGROMETER_ID)
		if why != "":
			return why
		var said: String = farm.catch_sentinel(ideal, HOST)
		if said != TagOut.refusal(farm, farm.HYGROMETER_ID) or said == "" or not farm.sentinel_out:
			return "A tagged hygrometer should refuse and leave the sentinel out: '%s'" % said
		why = _untag(farm, farm.HYGROMETER_ID)
		if why != "":
			return why
		if farm.catch_sentinel(ideal, HOST) != "" or farm.sentinel_out:
			return "With the tag off the catch should work."
		return ""
	)


# --- The larder reference: it needs a calibrated, untagged unit ----------------------------------

func test_the_larder_reference_needs_an_untagged_unit() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.quest_state[farm.WILDLIFE_SURVEY_QUEST] = { "accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		farm.quest_state[farm.BELT_WEIGH_QUEST] = { "accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		for kind: String in farm.LARDER_REFERENCE_KINDS:
			var kinds: Array = farm.LARDER_REFERENCE_KINDS[kind]
			var ids: Array = kinds.duplicate()
			for id: String in ids:
				_tune(farm, id)
				var standard: String = farm.get_sensor(id).calibrated_by
				if not farm.certificates.has(standard):
					farm._issue_certificate(standard, GameClock.get_day_index(), null, 0.0, false, "the maker", "MKR")
				var why: String = _tag(farm, id)
				if why != "":
					return why
				if not farm.is_tagged(id) or farm.set_tag_out(id, false) != "":
					return "%s: could not set the scene." % id
			# All untagged and calibrated: the reference is ready.
			if not farm._larder_reference_ready(kinds):
				return "%s: a calibrated untagged unit should serve as the reference." % kind
			# Every unit of the kind tagged: no reference.
			for id: String in ids:
				_tag(farm, id)
			if farm._larder_reference_ready(kinds):
				return "%s: a tagged unit must not serve as the reference." % kind
			if not farm._larder_reference(kinds, true) in ids:
				return "%s: Odalys should name the tagged unit." % kind
			for id: String in ids:
				_untag(farm, id)
			if not farm._larder_reference_ready(kinds):
				return "%s: the reference should work again with the tags off." % kind
		return ""
	)


# --- The soil probe -------------------------------------------------------------------------------

func test_a_tagged_soil_probe_reads_nothing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.tilled_cells[Vector3i(1, 0, 2)] = true
		farm.credits = 1000
		if farm.plant_crop(Vector3i(1, 0, 2)) != "":
			return "Could not plant."
		farm.get_sensor(farm.SOIL_PROBE_ID).error = 0.0
		var plain: String = farm.soil_probe_text()
		if plain.contains(TagOut.TAG) or not plain.begins_with("1 plot"):
			return "Untagged, the probe should read the planted cell: '%s'" % plain
		var count: int = _count(farm, farm.READ_PROBE_COUNT)
		if farm.read_probe(HOST) != "" or _count(farm, farm.READ_PROBE_COUNT) != count + 1:
			return "Untagged, read_probe should count one read."
		var why: String = _tag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		count = _count(farm, farm.READ_PROBE_COUNT)
		var said: String = farm.read_probe(HOST)
		if said != TagOut.refusal(farm, farm.SOIL_PROBE_ID) or said == "" or _count(farm, farm.READ_PROBE_COUNT) != count:
			return "A tagged probe should refuse and count nothing: '%s'" % said
		if farm.soil_probe_text() != TagOut.refusal(farm, farm.SOIL_PROBE_ID):
			return "The probe's text should be the tag's refusal: '%s'" % farm.soil_probe_text()
		why = _untag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		if farm.read_probe(HOST) != "" or _count(farm, farm.READ_PROBE_COUNT) != count + 1 or farm.soil_probe_text() != plain:
			return "With the tag off the probe should read as before."
		return ""
	)


func test_the_guest_sees_why_the_cistern_stopped_watering() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var cell := Vector3i(1, 0, 2)
		var why: String = _tag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		farm.tilled_cells[cell] = true
		var seed_id: String = farm.current_seed()
		var before: Dictionary = FarmSync.snapshot(farm)
		if farm.plant_crop(cell, seed_id) != "":
			return "Could not plant with the probe tagged."
		GameClock.elapsed_days += 1.0
		farm._grow_crops()
		var tagged: Dictionary = FarmSync.snapshot(farm)
		why = _untag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		var lifted: Dictionary = FarmSync.snapshot(farm)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		guest.put_farm(before)
		var reply: String = guest.planting_reply(cell, seed_id)
		guest.put_farm(tagged)
		var dry: String = guest.crop_status_text(cell)
		guest.put_farm(lifted)
		var clear: String = guest.crop_status_text(cell)
		guest.free()
		for line: String in [reply, dry]:
			if not line.contains("Water is off") or not line.contains(TagOut.TAG) or not line.contains("Take the tag off"):
				return "A guest needs the reason and the fix: " + line
		return "" if clear != "" and not clear.contains("not growing") and not clear.contains(TagOut.TAG) else "Stale tag: " + clear
	)


func test_a_tagged_soil_probe_stops_the_crops_and_the_soil_excursions() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var cell: Vector3i = Vector3i(1, 0, 2)
		farm.tilled_cells[cell] = true
		farm.credits = 1000
		farm.get_sensor(farm.SOIL_PROBE_ID).error = 0.0
		GameClock.elapsed_days = 0.0
		if farm.plant_crop(cell) != "":
			return "Could not plant."
		var grown: Callable = func() -> int: return int(farm.plantings[cell]["days_grown"])
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._grow_crops()
		var start: int = grown.call()
		if start < 1:
			return "Untagged, a watered day should grow the crop: %d." % start
		var why: String = _tag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._grow_crops()
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._grow_crops()
		if not farm.plantings.has(cell) or grown.call() != start:
			return "Tagged, the crop should wait where it is (%d, was %d)." % [grown.call(), start]
		why = _untag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._grow_crops()
		if grown.call() <= start:
			return "With the tag off the crop should grow again."
		return ""
	)


func test_a_tagged_soil_probe_stops_the_cistern_draw() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var cell := Vector3i(1, 0, 2)
		farm.tilled_cells[cell] = true
		if farm.plant_crop(cell) != "":
			return "Could not plant."
		var why := _tag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		var before := farm.cistern_liters
		var delta_days := 3.0 / GameClock.HOURS_PER_DAY
		GameClock.elapsed_days += delta_days
		farm._on_time_advanced(delta_days)
		if farm.cistern_liters != before:
			return "The cistern lost water while the soil probe was tagged."
		why = _untag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		GameClock.elapsed_days += delta_days
		farm._on_time_advanced(delta_days)
		if not is_equal_approx(farm.cistern_liters, before - 3.0 * farm.CISTERN_DRAW_L_PER_PLOT_HOUR):
			return "Only the three untagged hours should draw water."
		return ""
	)


func test_a_tagged_soil_probe_marks_no_crop_down_and_the_sitter_leaves_setpoints() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var cell: Vector3i = Vector3i(1, 0, 2)
		farm.tilled_cells[cell] = true
		farm.credits = 1000
		var probe: DriftingSensor = farm.get_sensor(farm.SOIL_PROBE_ID)
		probe.error = 0.0
		GameClock.elapsed_days = 0.0
		if farm.plant_crop(cell) != "":
			return "Could not plant."
		var bad_days: Callable = func() -> int: return int(farm.plantings[cell]["out_of_band_days"])
		var morning: Callable = func() -> void:
			GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
			farm._grow_crops()
		var why: String = _tag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		probe.error = 40.0
		farm.lab_sitter = LabSitter.new_booking(GameClock.get_day_index())
		var setpoint: float = float(farm.plantings[cell]["setpoint"]) + 0.2  # off its target, so she would trim it
		farm.plantings[cell]["setpoint"] = setpoint
		morning.call()
		morning.call()
		farm._sitter_tend()
		if bad_days.call() != 0 or farm.plantings[cell].get("out_today", false):
			return "Tagged, the crop was marked down: %s." % farm.plantings[cell]
		if farm.plantings[cell]["setpoint"] != setpoint:
			return "Tagged, the sitter moved the setpoint."
		why = _untag(farm, farm.SOIL_PROBE_ID)
		if why != "":
			return why
		morning.call()
		if bad_days.call() != 1:
			return "With the tag off the drifted probe should count again: %d." % bad_days.call()
		farm._sitter_tend()
		return "" if farm.plantings[cell]["setpoint"] != setpoint else "With the tag off the sitter should trim again."
	)

# --- Rover fuel: the gauge, the dipstick ---------------------------------------------------------

const DIP_AT: Vector3 = Vector3(30.0, 0.0, 12.0)


func _ready_to_dip(farm: GameStateScript) -> void:
	GameClock.elapsed_days = 3.0 + 4.0 / 24.0
	_stand_with_tractor(farm, DIP_AT, DIP_AT)


func test_a_tagged_fuel_gauge_blanks_the_dip_comparison_and_the_warnings() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_ready_to_dip(farm)
		var rid: String = farm.ROVER
		var gauge: DriftingSensor = farm.get_sensor(farm.FUEL_GAUGE_ID)
		gauge.error = 1.9
		farm.get_sensor(farm.DIPSTICK_ID).error = 0.1
		farm.rover_fuel[rid] = 9.1
		var dipped: Variant = farm.dip_fuel_tank(rid, HOST)
		if not dipped is Dictionary or is_nan(float(dipped["gauge"])) or not str(dipped["text"]).contains("gauge says"):
			return "Untagged, the dip should compare with the gauge: '%s'" % [dipped]
		var why: String = _tag(farm, farm.FUEL_GAUGE_ID)
		if why != "":
			return why
		dipped = farm.dip_fuel_tank(rid, HOST)
		if not dipped is Dictionary or not is_nan(float(dipped["gauge"])) or not str(dipped["text"]).contains(TagOut.TAG):
			return "Tagged, the dip should still read the tank but give the gauge no opinion: '%s'" % [dipped]
		if dipped["band"] != -1:
			return "Tagged, the dip still answers with the gauge's band."
		if absf(float(dipped["liters"]) - 9.25) > 0.01:
			return "The dipstick should still read the tank: %s" % dipped["liters"]
		why = _untag(farm, farm.FUEL_GAUGE_ID)
		if why != "":
			return why
		dipped = farm.dip_fuel_tank(rid, HOST)
		if not dipped is Dictionary or is_nan(float(dipped["gauge"])) or not str(dipped["text"]).contains("gauge says"):
			return "With the tag off the dip should compare with the gauge again: '%s'" % [dipped]
		return ""
	)


func _low_warnings(farm: GameStateScript, tagged: bool, step: float) -> bool:
	var rid: String = farm.ROVER
	var before: int = farm.phone_log.size()
	farm.drain_rover_fuel(rid, step)
	for i: int in range(before, farm.phone_log.size()):
		if farm.phone_log[i].contains("Fuel low") or farm.phone_log[i].contains("Fuel critical") or farm.phone_log[i].contains("gauge says"):
			return true
	return false


func test_a_tagged_fuel_gauge_gives_no_low_fuel_warning() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_ready_to_dip(farm)
		var rid: String = farm.ROVER
		farm.get_sensor(farm.FUEL_GAUGE_ID).error = -2.0
		farm.rover_fuel[rid] = 7.0
		if not _low_warnings(farm, false, 100.0):
			return "Untagged, a low gauge should warn."
		# A fresh tank, tagged: the same drain is silent, however far it goes.
		farm.rover_fuel[rid] = 7.0
		farm._fuel_clues.clear()
		var why: String = _tag(farm, farm.FUEL_GAUGE_ID)
		if why != "":
			return why
		if _low_warnings(farm, true, 100.0) or _low_warnings(farm, true, 750.0):
			return "A tagged gauge must not warn low, critical or quote itself."
		if farm.rover_fuel_liters(rid) >= 7.0:
			return "The tank should still be drained."
		# Tag off: the next band change speaks again.
		why = _untag(farm, farm.FUEL_GAUGE_ID)
		if why != "":
			return why
		farm.rover_fuel[rid] = 7.0
		if not _low_warnings(farm, false, 100.0):
			return "With the tag off the warnings should come back."
		return ""
	)


func test_a_tagged_fuel_gauge_refuses_an_autopilot_route() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var rid: String = farm.ROVER
		farm.rover_fuel[rid] = RoverFuel.TANK_L
		farm.get_sensor(farm.FUEL_GAUGE_ID).error = 0.0
		var stops: Array = ["bram_bay", "crop_fields"]
		if farm.set_rover_route(rid, stops, HOST) != "" or not farm.rover_routes.has(rid):
			return "Untagged, the route should be set: '%s'" % farm.set_rover_route(rid, stops, HOST)
		farm.clear_rover_route(rid)
		var why: String = _tag(farm, farm.FUEL_GAUGE_ID)
		if why != "":
			return why
		var said: String = farm.set_rover_route(rid, stops, HOST)
		if said == "" or said != TagOut.refusal(farm, farm.FUEL_GAUGE_ID) or farm.rover_routes.has(rid):
			return "A tagged gauge should refuse the route: '%s'" % said
		why = _untag(farm, farm.FUEL_GAUGE_ID)
		if why != "" or farm.set_rover_route(rid, stops, HOST) != "" or not farm.rover_routes.has(rid):
			return "With the tag off the route should be accepted. %s" % why
		return ""
	)


func test_a_tagged_dipstick_cannot_dip_the_tank() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_ready_to_dip(farm)
		var rid: String = farm.ROVER
		farm.rover_fuel[rid] = 9.0
		var why: String = _tag(farm, farm.DIPSTICK_ID)
		if why != "":
			return why
		var said: Variant = farm.dip_fuel_tank(rid, HOST)
		if not said is String or said == "" or said != TagOut.refusal(farm, farm.DIPSTICK_ID) or _count(farm, farm.FUEL_DIP_COUNT) != 0:
			return "A tagged dipstick should refuse and count nothing: '%s'" % [said]
		why = _untag(farm, farm.DIPSTICK_ID)
		if why != "":
			return why
		var dipped: Variant = farm.dip_fuel_tank(rid, HOST)
		if not dipped is Dictionary or absf(float(dipped["liters"]) - 9.0) > 0.5 or _count(farm, farm.FUEL_DIP_COUNT) != 1:
			return "With the tag off the dipstick should dip the tank: '%s'" % [dipped]
		return ""
	)


# --- The farm pump: the meter and the prover can -------------------------------------------------

func _at_pump(farm: GameStateScript) -> void:
	_stand_with_tractor(farm, FarmFuel.PUMP_SPOT + Vector3(1.0, 0.0, 0.0), FarmFuel.PUMP_SPOT + Vector3(2.0, 0.0, 0.0))
	farm.farm_fuel_tank = 100.0
	farm.farm_fuel_book = 100.0
	farm.rover_fuel[farm.ROVER] = 0.0


func test_a_tagged_pump_meter_locks_the_pump_but_still_proves() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_at_pump(farm)
		farm.owned_standards[farm.PROVER_ID] = 0
		var rid: String = farm.ROVER
		var tank: float = farm.farm_fuel_tank
		var res: Dictionary = farm.pump_into_tractor(rid, false, HOST)
		if not res.ok or farm.farm_fuel_tank >= tank:
			return "Untagged, the pump should fill the tractor: '%s'" % [res]
		var can: Dictionary = farm.pump_into_can(false, HOST)
		if not can.ok:
			return "Untagged, the pump should fill the can: '%s'" % [can]
		var why: String = _tag(farm, farm.PUMP_METER_ID)
		if why != "":
			return why
		tank = farm.farm_fuel_tank
		var fuel: float = farm.rover_fuel_liters(rid)
		var refusal: String = TagOut.refusal(farm, farm.PUMP_METER_ID)
		res = farm.pump_into_tractor(rid, false, HOST)
		can = farm.pump_into_can(false, HOST)
		if res.ok or res.reason != refusal or can.ok or can.reason != refusal or refusal == "":
			return "A tagged meter should lock the pump for tractor and can: '%s' '%s'" % [res, can]
		if farm.farm_fuel_tank != tank or farm.rover_fuel_liters(rid) != fuel:
			return "A locked pump should move no fuel."
		var proved: Dictionary = farm.prove_pump_meter(HOST)
		if not proved.ok or farm.farm_fuel_proving.is_empty():
			return "The tagged meter can still be proved: '%s'" % [proved]
		why = _untag(farm, farm.PUMP_METER_ID)
		if why != "":
			return why
		res = farm.pump_into_tractor(rid, false, HOST)
		if not res.ok or farm.farm_fuel_tank >= tank:
			return "With the tag off the pump should work again: '%s'" % [res]
		return ""
	)


func test_a_tagged_prover_cannot_prove_the_meter() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_at_pump(farm)
		farm.owned_standards[farm.PROVER_ID] = 0
		farm.get_sensor(farm.PUMP_METER_ID).error = 0.0
		var why: String = _tag(farm, farm.PROVER_ID)
		if why != "":
			return why
		var said: Dictionary = farm.prove_pump_meter(HOST)
		if said.ok or said.reason != TagOut.refusal(farm, farm.PROVER_ID) or not farm.farm_fuel_proving.is_empty():
			return "A tagged prover should refuse and log no proving: '%s'" % [said]
		# The pump itself still works: only the proving is stopped.
		if not farm.pump_into_can(false, HOST).ok:
			return "A tagged prover must not lock the pump."
		why = _untag(farm, farm.PROVER_ID)
		if why != "":
			return why
		var proved: Dictionary = farm.prove_pump_meter(HOST)
		if not proved.ok or farm.farm_fuel_proving.is_empty():
			return "With the tag off the meter should prove again: '%s'" % [proved]
		return ""
	)

# --- The steering encoder: the ore survey, the reference block, the claim lines ------------------

func test_a_tagged_steering_encoder_cannot_survey_for_ore() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var cell: Vector2i = OrePocket.cells(farm.world_seed)[0]
		var near: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M + Vector2(3.0, 0.0)
		farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, Vector3(near.x, 0.0, near.y))
		farm.steering.error = 0.0
		var plain: Dictionary = farm.survey_ore()
		if plain.get("refused", false):
			return "Untagged, the survey should read: '%s'" % [plain]
		var why: String = _tag(farm, farm.STEERING_ID)
		if why != "":
			return why
		var said: Dictionary = farm.survey_ore()
		if not said.get("refused", false) or said.get("reason", "") != TagOut.refusal(farm, farm.STEERING_ID):
			return "A tagged encoder should refuse the survey: '%s'" % [said]
		why = _untag(farm, farm.STEERING_ID)
		if why != "":
			return why
		if farm.survey_ore().get("refused", false):
			return "With the tag off the survey should read again."
		return ""
	, 424242)


func test_a_tagged_steering_encoder_cannot_check_with_a_block() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var none: Dictionary[Vector2i, int] = {}
		var cell: Vector2i = Vector2i.ZERO
		for x: int in range(-40, 40):
			for z: int in range(-40, 40):
				if cell == Vector2i.ZERO and Terrain.dig_problem(Vector2i(x, z), none, farm.world_seed, {}) == "" \
						and not ReferenceBlock.at(farm.world_seed, Vector2i(x, z)).is_empty():
					cell = Vector2i(x, z)
		if cell == Vector2i.ZERO or farm.dig(Vector3i(cell.x, 0, cell.y), HOST) != "":
			return "Could not dig up a block."
		var key: String = farm.BLOCK_CHECK_COUNT + farm.STEERING_ID
		var done: Dictionary = farm.check_with_block(farm.STEERING_ID, HOST)
		if done.get("refused", true) or not done.has("reading") or _count(farm, key) != 1:
			return "Untagged, the check should read and count: '%s'" % [done]
		var why: String = _tag(farm, farm.STEERING_ID)
		if why != "":
			return why
		var said: Dictionary = farm.check_with_block(farm.STEERING_ID, HOST)
		if not said.get("refused", false) or said.has("reading") or said.get("reason", "") != TagOut.refusal(farm, farm.STEERING_ID) \
				or _count(farm, key) != 1:
			return "A tagged encoder should read nothing and count nothing: '%s'" % [said]
		why = _untag(farm, farm.STEERING_ID)
		if why != "":
			return why
		done = farm.check_with_block(farm.STEERING_ID, HOST)
		if done.get("refused", true) or not done.has("reading") or _count(farm, key) != 2:
			return "With the tag off the check should read again: '%s'" % [done]
		return ""
	)


## A farm with walkers, as the claim and rig tests build one.
func _with_walkers(body: Callable) -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var walkers: Node = preload("res://scripts/autoload/CoopWalkers.gd").new()
		walkers.farm = farm
		walkers.session = CoopSession
		farm.walkers_node = walkers
		var out: Variant = body.call(farm, walkers)
		walkers.free()
		return out if out is String else "The test stopped early."
	, 381)


func test_a_tagged_steering_encoder_cannot_read_the_check_post() -> String:
	return _with_walkers(func(farm: GameStateScript, walkers: Node) -> String:
		walkers.stand(HOST, Vector3(ClaimCase.ROZ_AT.x, 0.0, ClaimCase.ROZ_AT.y))
		farm.talk_to_npc("roz", HOST)
		farm.steering.error = 2.1
		walkers.out.erase(HOST)
		var post: Vector2 = ClaimCase.MARK_AT + Vector2(1.0, 1.0)
		farm.rover_transforms[farm.rover_for(HOST)] = Transform3D(Basis.IDENTITY, Vector3(post.x, 0.0, post.y))
		var got: Dictionary = farm.claim_survey(HOST)
		if got.refused or got.kind != "post":
			return "Untagged, the check post should read: '%s'" % [got]
		var why: String = _tag(farm, farm.STEERING_ID)
		if why != "":
			return why
		var said: Dictionary = farm.claim_survey(HOST)
		if not said.refused or said.get("reason", said.get("line", "")) != TagOut.refusal(farm, farm.STEERING_ID) or said.has("bearing"):
			return "A tagged encoder should read no bearing: '%s'" % [said]
		if not farm.claim_state.lines.is_empty():
			return "A refused sighting should draw no line."
		why = _untag(farm, farm.STEERING_ID)
		if why != "":
			return why
		got = farm.claim_survey(HOST)
		if got.refused or got.kind != "post" or not is_equal_approx(got.bearing, snappedf(302.1, farm.steering.resolution)):
			return "With the tag off the post should read as before: '%s'" % [got]
		return ""
	)


# --- The rover tire gauge: the audit's tire line -------------------------------------------------

func test_a_tagged_tire_gauge_is_not_checked_by_the_audit() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var cadence: int = int(DataManager.get_number(&"sensor_drift_config", "audit_schedule/cadence_days", 7.0))
		farm.credits = 10000
		farm.owned_standards["reference_gauge"] = 0
		var audit: Callable = func(round: int) -> Dictionary:
			GameClock.elapsed_days = float(round * cadence - 1)
			for id: String in farm.unit_ids():
				farm.get_sensor(id).error = 0.0
				farm.get_sensor(id).cal_due_day = 10 * cadence
			farm._run_audit(round * cadence)
			return farm.audit_log[-1]
		if not farm.is_in_service(farm.TIRE_ID):
			return "The tire gauge should be in service with the WD-1."
		var first: Dictionary = audit.call(1)
		if not first.has("tire_check"):
			return "Untagged, the audit should check the tires."
		var why: String = _tag(farm, farm.TIRE_ID)
		if why != "":
			return why
		var second: Dictionary = audit.call(2)
		if second.has("tire_check") or not farm.TIRE_ID in second["tagged"]:
			return "A tagged tire gauge should be left out of the audit: %s" % [second.keys()]
		why = _untag(farm, farm.TIRE_ID)
		if why != "":
			return why
		if not audit.call(3).has("tire_check"):
			return "With the tag off the audit should check the tires again."
		return ""
	)

# --- The relay dish: the flare hold --------------------------------------------------------------

## Sets a route on a rover parked at the crop fields, a whole Silk-Spinner spool in the relay, and
## runs the autopilot 2 s. Returns whether the rover moved.
func _autopilot_moves(farm: GameStateScript, day_clock: float, tag_dish: bool) -> bool:
	var drivers: Dictionary = CoopRovers._drivers.duplicate()
	CoopRovers._drivers.clear()
	GameClock.elapsed_days = day_clock
	var own: String = farm.rover_for(HOST)
	var start: Vector3 = RoverAutopilot.stop_position("crop_fields")
	farm.park_rover(own, Transform3D(Basis.IDENTITY, start))
	farm.relay_slotted = true
	farm.slotted_spool_species = &"orbital_silk_spinner"
	farm.slotted_spool_damaged = false
	farm.rover_routes.clear()
	var why: String = farm.set_rover_route(own, ["bram_bay", "crop_fields"], HOST)
	var moved: bool = false
	if why == "":
		if tag_dish and not farm.is_tagged(farm.DISH_ID):
			why = _tag(farm, farm.DISH_ID)
		if not tag_dish and farm.is_tagged(farm.DISH_ID):
			why = _untag(farm, farm.DISH_ID)
		farm.step_autopilot(2.0)
		moved = farm.parked_rover_transform(own).origin != start
	CoopRovers._drivers = drivers
	return moved if why == "" else false


func test_a_tagged_relay_dish_holds_the_autopilot_on_a_flare_day_only() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var flare: float = 9.5  # Day 10, the first flare day.
		var plain: float = 0.5  # Day 1.
		GameClock.elapsed_days = flare
		if not farm.is_flare_day(GameClock.get_day_index()) or farm.is_flare_day(1):
			return "Precondition: day 10 is a flare day and day 1 is not."
		if not _autopilot_moves(farm, flare, false) or farm.autopilot_holding():
			return "With a whole spool and an untagged dish the autopilot should run on a flare day."
		if farm.autopilot_flare_reason() != "Silk-Spinner link: autopilot on":
			return "Untagged, the flare line should say the link is on: '%s'" % farm.autopilot_flare_reason()
		# Tag the dish after the route is set: the same flare day now holds.
		if _autopilot_moves(farm, flare, true) or not farm.autopilot_holding() or not farm.rover_routes.has(farm.rover_for(HOST)):
			return "A tagged dish should hold the autopilot on a flare day and keep the route."
		if farm.autopilot_flare_reason() != "Flare: autopilot holding, relay dish tagged %s" % TagOut.TAG:
			return "The flare line should name the tag: '%s'" % farm.autopilot_flare_reason()
		# On an ordinary day the tag holds nothing.
		if not _autopilot_moves(farm, plain, true) or farm.autopilot_holding() or farm.autopilot_flare_reason() != "":
			return "A tagged dish must not hold the autopilot on an ordinary day."
		# Tag off, flare day: the autopilot runs again.
		if not _autopilot_moves(farm, flare, false) or farm.autopilot_holding():
			return "With the tag off the autopilot should run on a flare day again."
		return ""
	)

# --- Weighing: the hanging scale, the inertial balance and the timebase --------------------------

const BELT: String = BeltDepth.ZONE


## A farm on the belt trip with the balance tuned, on the clock the belt tests use.
func _on_the_belt(body: Callable) -> String:
	return _farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = 6.25
		farm.local_player_id = HOST
		farm.shuttle_trips[HOST] = { "moon": BELT, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
		farm._set_place(HOST, BELT, 0)
		_tune(farm, farm.INERTIAL_BALANCE_ID)
		_tune(farm, farm.HANGING_SCALE_ID)
		_tune(farm, farm.TIMEBASE_ID)
		return body.call(farm)
	, 535353)


func test_a_tagged_hanging_scale_cannot_weigh_a_belt_sample() -> String:
	return _on_the_belt(func(farm: GameStateScript) -> String:
		var id: String = farm.HANGING_SCALE_ID
		var plain: Dictionary = farm.weigh_belt_sample(id, HOST)
		if plain.get("reason", "") != Shuttle.text("belt_weigh_no_weight") or not plain.has("reading_kg"):
			return "Untagged, the scale should read the sample and say it has no weight there: '%s'" % [plain]
		var why: String = _tag(farm, id)
		if why != "":
			return why
		var said: Dictionary = farm.weigh_belt_sample(id, HOST)
		if said.get("reason", "") != TagOut.refusal(farm, id) or said.has("reading_kg") or bool(said.get("accepted", true)):
			return "A tagged scale should read nothing: '%s'" % [said]
		why = _untag(farm, id)
		if why != "" or not farm.weigh_belt_sample(id, HOST).has("reading_kg"):
			return "With the tag off the scale should read again. %s" % why
		return ""
	)


func test_a_tagged_inertial_balance_cannot_weigh_a_belt_sample() -> String:
	return _on_the_belt(func(farm: GameStateScript) -> String:
		var id: String = farm.INERTIAL_BALANCE_ID
		var why: String = _tag(farm, id)
		if why != "":
			return why
		var said: Dictionary = farm.weigh_belt_sample(id, HOST)
		if said.get("reason", "") != TagOut.refusal(farm, id) or said.has("reading_kg") or bool(said.get("accepted", true)) or farm.belt_weigh_day == GameClock.get_day_index():
			return "A tagged balance should weigh nothing and spend nothing: '%s'" % [said]
		why = _untag(farm, id)
		if why != "":
			return why
		if not bool(farm.weigh_belt_sample(id, HOST).get("accepted", false)) or farm.belt_weigh_day != GameClock.get_day_index():
			return "With the tag off the balance should weigh the sample and spend the day."
		return ""
	)


func test_a_tagged_timebase_stops_the_balance_weighing() -> String:
	return _on_the_belt(func(farm: GameStateScript) -> String:
		var balance: String = farm.INERTIAL_BALANCE_ID
		var why: String = _tag(farm, farm.TIMEBASE_ID)
		if why != "":
			return why
		var said: Dictionary = farm.weigh_belt_sample(balance, HOST)
		if said.get("reason", "") != TagOut.refusal(farm, farm.TIMEBASE_ID) or bool(said.get("accepted", true)) or farm.belt_weigh_day == GameClock.get_day_index():
			return "A tagged timebase should stop the weighing and spend nothing: '%s'" % [said]
		why = _untag(farm, farm.TIMEBASE_ID)
		if why != "":
			return why
		if not bool(farm.weigh_belt_sample(balance, HOST).get("accepted", false)):
			return "With the tag off the balance should weigh again."
		return ""
	)


func test_a_tagged_hanging_scale_cannot_weigh_an_animal() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.credits = 1000
		_tune(farm, farm.HANGING_SCALE_ID)
		farm.animal_groups["dome_hen"] = { "trust": 1, "fed_today": false, "unfed_streak": 0, "gifts": 0, "find_pending": false }
		var id: String = farm.HANGING_SCALE_ID
		var why: String = _tag(farm, id)
		if why != "":
			return why
		var said: Dictionary = farm.weigh_animal("dome_hen", farm.local_player_id)
		if said.get("reason", "") != TagOut.refusal(farm, id) or bool(said.get("accepted", true)) or said.has("reading_kg") \
				or farm.animal_weighed_today() or not farm.survey_weighings.is_empty():
			return "A tagged scale should weigh nothing and log nothing: '%s'" % [said]
		why = _untag(farm, id)
		if why != "":
			return why
		var done: Dictionary = farm.weigh_animal("dome_hen", farm.local_player_id)
		if not bool(done.get("accepted", false)) or not farm.animal_weighed_today() or int(farm.survey_weighings.get("dome_hen", 0)) != 1:
			return "With the tag off the scale should weigh the hen: '%s'" % [done]
		return ""
	, 2026)


# --- The dose badge and the cave probe -----------------------------------------------------------

func test_a_tagged_dose_badge_cannot_be_logged() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = 6.25
		farm.local_player_id = HOST
		farm.shuttle_trips[HOST] = { "moon": MoonDepth.ZONE, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
		farm._set_place(HOST, MoonDepth.ZONE, 0)
		_tune(farm, farm.DOSE_BADGE_ID)
		farm.badge_dose[HOST] = 0.4
		var id: String = farm.DOSE_BADGE_ID
		var why: String = _tag(farm, id)
		if why != "":
			return why
		var said: Dictionary = farm.log_dose_badge(HOST)
		if said.get("reason", "") != TagOut.refusal(farm, id) or bool(said.get("accepted", true)) or not farm.badge_dose.has(HOST):
			return "A tagged badge should log nothing and keep the dose: '%s'" % [said]
		why = _untag(farm, id)
		if why != "":
			return why
		var done: Dictionary = farm.log_dose_badge(HOST)
		if not bool(done.get("accepted", false)) or farm.badge_dose.has(HOST):
			return "With the tag off the badge should log the dose and use it up: '%s'" % [done]
		return ""
	, 595959)


func test_a_tagged_soil_probe_cannot_read_in_the_caves() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.lab_gates_kept = farm.all_lab_gate_ids()
		var ice: String = IceDepth.ZONE
		if not ice in farm.zones_unlocked:
			farm.zones_unlocked.append(ice)
		farm.rover_zone = ice
		farm.rover_depth = 2
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3.ZERO)
		farm.player_places[HOST] = [ice, 2]
		var id: String = farm.SOIL_PROBE_ID
		farm.owned_standards[farm.get_sensor(id).calibrated_by] = 0
		if not farm.read_cave_probe(HOST).ok:
			return "Untagged, the cave read should work: '%s'" % [farm.read_cave_probe(HOST)]
		var key: String = farm.PROBE_DEPTH_PREFIX + "%s:2" % ice
		var count: int = farm.action_count(key, HOST)
		var why: String = _tag(farm, id)
		if why != "":
			return why
		var said: Dictionary = farm.read_cave_probe(HOST)
		if said.ok or said.reason != TagOut.refusal(farm, id) or farm.action_count(key, HOST) != count:
			return "A tagged probe should read nothing and count nothing: '%s'" % [said]
		why = _untag(farm, id)
		if why != "":
			return why
		if not farm.read_cave_probe(HOST).ok or farm.action_count(key, HOST) != count + 1:
			return "With the tag off the cave read should work and count."
		return ""
	, 77)

# --- Standards and the field meter ---------------------------------------------------------------

## A bench unit and the standard it is calibrated against (the first pair found).
func _unit_and_standard(farm: GameStateScript) -> PackedStringArray:
	for id: String in farm.bench_unit_ids():
		var by: String = (farm.get_sensor(id) as DriftingSensor).calibrated_by
		if by != "" and farm.get_sensor(by) != null and (farm.get_sensor(by) as DriftingSensor).role == "standard":
			return PackedStringArray([id, by])
	return PackedStringArray()


func test_a_calibration_against_a_tagged_standard_is_refused_and_logs_nothing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var pair: PackedStringArray = _unit_and_standard(farm)
		if pair.is_empty():
			return "No bench unit has a standard."
		var unit: String = pair[0]
		var standard: String = pair[1]
		farm.owned_standards[standard] = 0
		var why: String = _tag(farm, standard)
		if why != "":
			return why
		var logged: int = farm.cal_log.size()
		var said: Dictionary = farm.calibrate(unit, HOST, true)
		if not bool(said.get("refused", false)) or said.get("reason", "") != TagOut.refusal(farm, standard):
			return "%s against the tagged %s should be refused with the tag's words: '%s'" % [unit, standard, said]
		if farm.cal_log.size() != logged:
			return "A refused calibration should log nothing."
		why = _untag(farm, standard)
		if why != "":
			return why
		var after: Dictionary = farm.calibrate(unit, HOST, true)
		if bool(after.get("refused", false)) or farm.cal_log.size() != logged + 1:
			return "With the tag off the standard should calibrate the unit and log it: '%s'" % [after]
		return ""
	)


func test_a_traceable_calibration_takes_the_tag_off_the_unit() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var pair: PackedStringArray = _unit_and_standard(farm)
		if pair.is_empty():
			return "No bench unit has a standard."
		var unit: String = pair[0]
		var why: String = _tag(farm, unit)
		if why != "":
			return why
		var logged: int = farm.cal_log.size()
		var said: Dictionary = farm.calibrate(unit, HOST, true)
		if bool(said.get("refused", false)):
			return "The calibration should go ahead (the unit's own tag does not refuse it): '%s'" % [said]
		if farm.cal_log.size() != logged + 1:
			return "A calibration should log one record."
		if farm.is_tagged(unit):
			return "A traceable calibration should take the tag off %s." % unit
		return ""
	)


func test_a_tagged_field_meter_checks_no_rover_battery() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var id: String = farm.FM3_ID
		farm.owned_standards[id] = 0
		_tune(farm, id)
		farm.player_places[HOST] = [ZonePresence.FARM, 0]
		var first: Dictionary = farm.check_rover_battery(HOST)
		if bool(first.get("refused", true)) or not str(first.get("text", "")).contains("FM-3"):
			return "Untagged, the FM-3 should read the battery: '%s'" % [first]
		var count: int = _count(farm, farm.BATTERY_CHECK_COUNT)
		var why: String = _tag(farm, id)
		if why != "":
			return why
		var said: Dictionary = farm.check_rover_battery(HOST)
		if not bool(said.get("refused", false)) or said.get("reason", "") != TagOut.refusal(farm, id) or said.has("volts"):
			return "A tagged FM-3 should read nothing: '%s'" % [said]
		if _count(farm, farm.BATTERY_CHECK_COUNT) != count:
			return "A refused battery check should not count."
		why = _untag(farm, id)
		if why != "":
			return why
		if bool(farm.check_rover_battery(HOST).get("refused", true)) or _count(farm, farm.BATTERY_CHECK_COUNT) != count + 1:
			return "With the tag off the FM-3 should read and count again."
		return ""
	)


# --- The robot's frame needs its standard untagged ---------------------------------------------

func test_a_robot_cannot_be_ordered_with_a_tagged_standard() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.lab_gates_kept = farm.all_lab_gate_ids()
		farm.credits = 100000
		farm.crystal_ore = 100
		farm.optical_silk_spools = 3
		farm.tier1_unlocked = true
		for id: String in ["torque_standard", "rotary_table", "reference_gauge", "field_meter_dc"]:
			farm.owned_standards[id] = 0
			farm.certificates[id] = {"id": "TEST-" + id, "standard_id": id}
		for id: String in farm.standard_ids():
			farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 1000
		var frame: String = "trellis"
		var standard: String = str(farm.robot_frame(frame).get("required_standard", ""))
		if standard == "":
			return "The frame should name a required standard."
		if farm.robot_build_problem(frame, HOST) != "":
			return "Everything is met, the order should go through: '%s'" % farm.robot_build_problem(frame, HOST)
		var why: String = _tag(farm, standard)
		if why != "":
			return why
		if farm.robot_build_problem(frame, HOST) != TagOut.refusal(farm, standard):
			return "A tagged %s should block the order with the tag's words: '%s'" % [standard, farm.robot_build_problem(frame, HOST)]
		if farm.build_robot(frame, HOST) == "" or not farm.robots.is_empty():
			return "A refused order should build nothing."
		why = _untag(farm, standard)
		if why != "":
			return why
		return "" if farm.robot_build_problem(frame, HOST) == "" else "With the tag off the order should go through."
	)


# --- Robot sensors: the jobs that wear a tagged sensor wait, the others carry on ----------------

const RobotJobs: GDScript = preload("res://tests/test_robot_jobs.gd")
const ROBOT: String = "TR-1"
const ROBOT_MODELS: Array[String] = ["robot_joint_encoder", "robot_grip_torque", "robot_tank_pressure", "robot_soil_probe"]


## The robot job fixture with an exact robot and the skills for every card.
func _robot_world(body: Callable) -> String:
	return RobotJobs.new()._run(func(gs: GameStateScript) -> String:
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
		gs.player_skill_xp["player_1"] = {"robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10)}
		for id: String in gs.unit_ids():
			gs.get_sensor(id).cal_due_day = 1000
		return body.call(gs)
	)


func _clear_cards(gs: GameStateScript) -> void:
	while not gs.robot_cards(ROBOT).is_empty():
		gs.remove_robot_card(ROBOT, 0)


func _tick(gs: GameStateScript, elapsed: float) -> void:
	GameClock.elapsed_days = elapsed
	gs._run_robot_cards()


## Runs each of the four sensors tagged in turn. `attempt` is called as
## (gs, tagged_id) and returns {why, ran_tagged, card_kept, ran_after}; the job should wait
## for the sensors in `wears`, run for the rest, and always run once the tag is off.
func _check_job(gs: GameStateScript, job: String, attempt: Callable, wears: Array) -> String:
	for model: String in ROBOT_MODELS:
		var id: String = "%s@%s" % [model, ROBOT]
		var out: Dictionary = attempt.call(gs, id)
		if out.why != "":
			return out.why
		if model in wears:
			if out.ran_tagged:
				return "%s: %s should wait with %s tagged." % [job, ROBOT, id]
			if not out.card_kept:
				return "%s: the card should not be used up with %s tagged." % [job, id]
		elif not out.ran_tagged:
			return "%s: %s is not worn by this job, so it should still run with it tagged." % [job, id]
		if not out.ran_after:
			return "%s: with the tag off %s the job should run." % [job, id]
	return ""


func test_a_tagged_robot_sensor_holds_the_watering_card() -> String:
	return _robot_world(func(gs: GameStateScript) -> String:
		var target: float = float(gs.crop("biscuit_reed")["soil_moisture_target"])
		var attempt: Callable = func(g: GameStateScript, id: String) -> Dictionary:
			var out: Dictionary = {"why": "", "ran_tagged": false, "card_kept": false, "ran_after": false}
			GameClock.elapsed_days = 7.0
			_clear_cards(g)
			g.plantings[RobotJobs.CELL]["setpoint"] = target
			g.get_sensor("soil_probe").error = 5.0
			if g.add_robot_card(ROBOT, "clock", 12, 1) != "":
				out.why = "The watering card should be taken."
				return out
			var last_day: int = int(g.robot_cards(ROBOT)[0]["last_day"])
			out.why = _tag(g, id)
			if out.why != "":
				return out
			_tick(g, 7.25)
			out.ran_tagged = absf(float(g.plantings[RobotJobs.CELL]["setpoint"]) - target) > 0.01
			out.card_kept = int(g.robot_cards(ROBOT)[0]["last_day"]) == last_day
			out.why = _untag(g, id)
			if not out.ran_tagged:
				_tick(g, 7.26)
				out.ran_after = absf(float(g.plantings[RobotJobs.CELL]["setpoint"]) - target) > 0.01
			else:
				out.ran_after = true
			return out
		return _check_job(gs, "WATER", attempt, ["robot_joint_encoder", "robot_tank_pressure", "robot_soil_probe"])
	)


func test_a_tagged_robot_sensor_holds_the_collect_card() -> String:
	return _robot_world(func(gs: GameStateScript) -> String:
		var attempt: Callable = func(g: GameStateScript, id: String) -> Dictionary:
			var out: Dictionary = {"why": "", "ran_tagged": false, "card_kept": false, "ran_after": false}
			GameClock.elapsed_days = 7.0
			_clear_cards(g)
			g._post_robot_silk()  # Each try is a new morning: robots take one spool a tank a day.
			g.molt_progress = 1.0
			g.molt_stage = g.MoltStage.MOLTED
			out.why = g.add_robot_collect_card(ROBOT)
			if out.why != "":
				return out
			var spools: int = g.optical_silk_spools
			out.why = _tag(g, id)
			if out.why != "":
				return out
			_tick(g, 7.25)
			out.ran_tagged = g.optical_silk_spools != spools
			# The spool is still waiting on the dome, and the card is still there.
			out.card_kept = out.ran_tagged or (g.is_spool_ready() and g.robot_cards(ROBOT).size() == 1)
			out.why = _untag(g, id)
			if not out.ran_tagged:
				_tick(g, 7.26)
			out.ran_after = out.ran_tagged or g.optical_silk_spools == spools + 1
			return out
		return _check_job(gs, "COLLECT", attempt, ["robot_joint_encoder", "robot_grip_torque"])
	)


func test_a_tagged_grip_adds_no_error_to_a_robot_calibration() -> String:
	return _robot_world(func(gs: GameStateScript) -> String:
		var earlier: Dictionary = gs.calibrate(gs.STEERING_ID, HOST, true, 0.0, ROBOT)
		earlier.erase("tagged_sensors")  # A record from before the robot logged its tags.
		var grip: DriftingSensor = gs.get_sensor("robot_grip_torque@" + ROBOT)
		gs.get_sensor(grip.calibrated_by).error = 0.0
		grip.error = grip.mpe * 1.2
		var unit: DriftingSensor = gs.get_sensor("rover_tire_pressure")
		unit.cal_due_day = GameClock.get_day_index()
		gs.get_sensor(unit.calibrated_by).error = 0.0
		if is_zero_approx(gs._robot_cal_error(ROBOT, unit.mpe)):
			return "The drifted grip should affect the reading before it is tagged."
		var why: String = _tag(gs, grip.instrument_id)
		if why != "":
			return why
		why = gs.add_robot_calibrate_card(ROBOT, unit.instrument_id)
		if why != "":
			return why
		var logged: int = gs.cal_log.size()
		_tick(gs, 7.25)
		if gs.cal_log.size() != logged + 1 or gs.cal_log.back()["instrument_id"] != unit.instrument_id:
			return "The calibration should run without the grip."
		if not is_zero_approx(unit.reference_offset):
			return "The tagged grip biased the calibration."
		var done: Dictionary = gs.cal_log.back()
		if done.get("tagged_sensors", []) != [grip.instrument_id]:
			return "The robot should record which sensor it left out."
		why = _untag(gs, grip.instrument_id)
		if why != "":
			return why
		if gs._robot_suspect_cals_since_good(ROBOT, grip.instrument_id).size() != 1:
			return "Only the earlier work should be listed for the grip."
		var check: Dictionary = gs.calibrate(grip.instrument_id)
		if not check.get("traceable", false) or check.get("result") != CalUncertainty.FAIL:
			return "The grip should fail its traceable check."
		if not earlier.get("suspect", false) or earlier.has("tagged_sensors"):
			return "The old record should still be recalled without adding a tag list."
		if done["suspect"] or gs.suspect_units.has(unit.instrument_id):
			return "The grip should not recall work done while it was tagged."
		return ""
	)


func test_lost_grip_evidence_spares_work_that_used_only_other_sensors() -> String:
	return _robot_world(func(gs: GameStateScript) -> String:
		var grip: String = "robot_grip_torque@" + ROBOT
		var why: String = _tag(gs, grip)
		if why != "":
			return why
		var done: Dictionary = gs.calibrate(gs.TIRE_ID, HOST, true, 0.0, ROBOT)
		if not done.get("traceable", false):
			return "The robot should calibrate the tire gauge without its grip."
		gs.calibrate(grip, HOST, false)
		var check: Dictionary = gs.calibrate(grip)
		if not check.get("traceable", false) or check.get("result") == CalUncertainty.FAIL or done["suspect"]:
			return "A good check after an untraceable grip adjustment should leave the gauge alone."
		var encoder: DriftingSensor = gs.get_sensor("robot_joint_encoder@" + ROBOT)
		encoder.error = encoder.mpe * 2.0
		gs.calibrate(encoder.instrument_id)
		return "" if done.get("recalled_by") == encoder.instrument_id else "The untagged encoder should still recall the gauge."
	)


func test_a_tagged_robot_sensor_holds_the_calibrate_card() -> String:
	return _robot_world(func(gs: GameStateScript) -> String:
		var target: String = "rover_tire_pressure"
		var attempt: Callable = func(g: GameStateScript, id: String) -> Dictionary:
			var out: Dictionary = {"why": "", "ran_tagged": false, "card_kept": false, "ran_after": false}
			GameClock.elapsed_days = 7.0
			_clear_cards(g)
			var sensor: DriftingSensor = g.get_sensor(target)
			sensor.error = 0.0
			sensor.cal_due_day = GameClock.get_day_index() + 1
			g.get_sensor(sensor.calibrated_by).error = 0.0
			out.why = g.add_robot_calibrate_card(ROBOT, target)
			if out.why != "":
				return out
			var last_day: int = int(g.robot_cards(ROBOT)[0]["last_day"])
			var logged: int = g.cal_log.size()
			out.why = _tag(g, id)
			if out.why != "":
				return out
			_tick(g, 7.25)
			out.ran_tagged = g.cal_log.size() != logged
			out.card_kept = int(g.robot_cards(ROBOT)[0]["last_day"]) == last_day
			out.why = _untag(g, id)
			if not out.ran_tagged:
				_tick(g, 7.26)
			out.ran_after = out.ran_tagged or g.cal_log.size() == logged + 1
			return out
		return _check_job(gs, "CALIBRATE", attempt, ["robot_joint_encoder"])
	)


# --- The WD-1 reference gauge: every quest check that needs it ---------------------------------

const WD1: String = "reference_gauge"


## The answer of a refused quest job is the tag's words and the clock has not moved.
func _wd1_refused(said: Dictionary, farm: GameStateScript, spent_from: float, what: String) -> String:
	if said.ok or said.line != TagOut.refusal(farm, WD1):
		return "%s with the WD-1 tagged should give the tag's words: '%s'" % [what, said]
	if GameClock.elapsed_days != spent_from:
		return "%s refused, so it should spend no time." % what
	return ""


func test_a_tagged_wd1_cannot_check_the_well_gauge() -> String:
	return _with_walkers(func(farm: GameStateScript, walkers: Node) -> String:
		var cell0 := Vector2i(9, 9)
		var site: Vector2 = WellRig.site_of(cell0)
		farm.well_state = {"stage": "bolted", "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "valve": 0, "pipes": 0,
			"depth": 0, "mud": WellRig.whole("MUD_MAX"), "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0,
			"ref": -1.0, "last": "", "hours": 0.0}
		farm.well_secret = {"offset": 18.0}
		WellRig._redial(farm)
		walkers.stand(HOST, Vector3(site.x, 0.0, site.y))
		farm.owned_standards[WD1] = 0
		_tune(farm, WD1)
		var why: String = _tag(farm, WD1)
		if why != "":
			return why
		var now: float = GameClock.elapsed_days
		why = _wd1_refused(farm.well_check(HOST), farm, now, "The well check")
		if why != "" or float(farm.well_state.ref) != -1.0:
			return why if why != "" else "A refused well check should leave no reference reading."
		why = _untag(farm, WD1)
		if why != "":
			return why
		var said: Dictionary = farm.well_check(HOST)
		if not said.ok or float(farm.well_state.ref) < 0.0:
			return "With the tag off the well check should read: '%s'" % [said]
		return ""
	)


func test_a_tagged_wd1_cannot_check_the_plant_filter() -> String:
	return _with_walkers(func(farm: GameStateScript, walkers: Node) -> String:
		RiverPump.wake(farm)
		var test: Dictionary = {"ref": [62.5, 125.0, 187.5], "dial": [62.5, 125.0, 187.5], "ok": true}
		farm.river_state.on = true
		farm.river_state.speed = 15
		farm.river_state.tests = {"before": test.duplicate(true), "after": test.duplicate(true)}
		farm.river_state.proof = {"seconds": 180.0, "tare_kg": 20.0, "gross_kg": 110.0, "meter_l": 90.0, "spilled": false, "ok": true, "error_pct": 0.0}
		RiverPump._settle(farm)
		farm.river_secret["plant"] = {"clog": 0.6, "stuck": true, "urv": 80.0, "gain": 0.1, "tank": 90.0, "dir": 1}
		WaterPlant._settle(farm)
		farm.owned_standards[WD1] = 0
		_tune(farm, WD1)
		walkers.stand(HOST, Vector3(WaterPlant.FILTER_AT.x, 0.0, WaterPlant.FILTER_AT.y))
		var why: String = _tag(farm, WD1)
		if why != "":
			return why
		var now: float = GameClock.elapsed_days
		why = _wd1_refused(farm.plant_filter_check(HOST), farm, now, "The filter check")
		if why != "":
			return why
		if float(farm.river_state.plant.filter.ref) != -1.0:
			return "A refused filter check should leave no reference reading."
		why = _untag(farm, WD1)
		if why != "":
			return why
		var said: Dictionary = farm.plant_filter_check(HOST)
		if not said.ok or float(farm.river_state.plant.filter.ref) < 0.0:
			return "With the tag off the filter check should read: '%s'" % [said]
		return ""
	)


func test_a_tagged_wd1_cannot_test_the_river_pump_gauges() -> String:
	return _with_walkers(func(farm: GameStateScript, walkers: Node) -> String:
		RiverPump.wake(farm)
		farm.river_secret = {"gauge": "after", "offset": 25.0, "meter": 1.12}
		RiverPump._settle(farm)
		farm.owned_standards[WD1] = 0
		_tune(farm, WD1)
		walkers.stand(HOST, Vector3(RiverPump.PUMP_AT.x, 0.0, RiverPump.PUMP_AT.y))
		var why: String = _tag(farm, WD1)
		if why != "":
			return why
		var now: float = GameClock.elapsed_days
		var tests: Dictionary = (farm.river_state.tests as Dictionary).duplicate(true)
		for gauge: String in ["before", "after"]:
			why = _wd1_refused(farm.river_test(gauge, MinigameScore.SKIPPED, HOST), farm, now, "The %s gauge test" % gauge)
			if why != "":
				return why
		if farm.river_state.tests != tests:
			return "Refused gauge tests should change no test result."
		why = _untag(farm, WD1)
		if why != "":
			return why
		if not farm.river_test("before", MinigameScore.SKIPPED, HOST).ok or not farm.river_state.tests.has("before"):
			return "With the tag off the gauge test should run and keep its result."
		return ""
	)


const BarrelFixture: GDScript = preload("res://tests/test_barrel_case.gd")


func test_a_tagged_wd1_cannot_check_the_marmalade_line() -> String:
	var first: Variant = BarrelFixture.new()
	return first._with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		# A sold first barrel and a second round under way, as the marmalade tests set it.
		first._up(farm, walkers, 4)
		first._trim(farm)
		farm.barrel_pump(true)
		BarrelCase.fill(farm, 1.0)
		farm.barrel_sell()
		farm.marmalade_next()
		first._trim(farm)
		farm.owned_standards[WD1] = 0
		_tune(farm, WD1)
		var state: Dictionary = farm.marmalade_state
		var why: String = _tag(farm, WD1)
		if why != "":
			return why
		var now: float = GameClock.elapsed_days
		why = _wd1_refused(farm.marmalade_check(state.round, state.valve), farm, now, "The marmalade check")
		if why != "":
			return why
		if float(state.ref) != -1.0:
			return "A refused marmalade check should leave no reference reading."
		why = _untag(farm, WD1)
		if why != "":
			return why
		var said: Dictionary = farm.marmalade_check(state.round, state.valve)
		if not said.ok or float(farm.marmalade_state.ref) < 0.0:
			return "With the tag off the marmalade check should read: '%s'" % [said]
		return ""
	)


func test_a_tagged_dome_gauge_cannot_time_the_door() -> String:
	var door: RefCounted = preload("res://tests/test_door_grease.gd").new()
	return door._first._with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		door._asked(farm, walkers)
		var why: String = _tag(farm, DoorGrease.GAUGE_ID)
		if why != "":
			return why
		var now: float = GameClock.elapsed_days
		var said: Dictionary = farm.door_hold(1.0)
		if said.ok or not str(said.line).contains(TagOut.TAG):
			return "Tagged, the hold should be refused and say why: '%s'" % [said]
		if GameClock.elapsed_days != now or not farm.door_state.is_empty():
			return "A refused hold should take no time and leave no reading."
		why = _untag(farm, DoorGrease.GAUGE_ID)
		if why != "":
			return why
		said = farm.door_hold(1.0)
		return "" if said.ok else "With the tag off the hold should run: '%s'" % [said]
	)


# --- The glitches (slice 411) ---------------------------------------------------------------------

func test_a_tag_stops_an_instruments_glitch_and_its_sticker() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in farm.sensors:
			farm.get_sensor(id).cal_due_day = 1000
			farm.get_sensor(id).cal_interval_days = 4
		farm.suspect_units.clear()
		var clock_id: String = str(Glitches.of(farm, 20)["clock"])
		if clock_id != "":
			return "Setup: an in-date farm already hedges the clock on '%s'." % clock_id
		var parts: Dictionary = { farm.STEERING_ID: "rover", "relay_timebase": "clock" }
		for id: String in parts:
			farm.get_sensor(id).cal_due_day = 12
			farm.owned_standards[farm.get_sensor(id).calibrated_by] = 0
		for id: String in parts:
			var part: String = parts[id]
			farm.exposure_tier = 2
			var now: Dictionary = Glitches.of(farm, 20)
			if now[part] != id or not id in now["stickers"]:
				return "Setup: %s, long overdue, should glitch: %s" % [id, now]
			var why: String = _tag(farm, id)
			if why != "":
				return why
			farm.exposure_tier = 2 # the tag may lower the tier itself; hold it to test the tag alone
			now = Glitches.of(farm, 20)
			if now[part] == id or id in now["stickers"]:
				return "%s is tagged and still glitches: %s" % [id, now]
			why = _untag(farm, id)
			if why != "":
				return why
			farm.exposure_tier = 2
			now = Glitches.of(farm, 20)
			if now[part] != id or not id in now["stickers"]:
				return "%s has its tag off and should glitch again: %s" % [id, now]
		return ""
	)
