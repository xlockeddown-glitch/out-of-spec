extends "res://tests/coop_net.gd"
## Slice 54: the belt's sealed tin-can farm. One Tin-Can Drifter a day for the farm, host-run.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const BELT: String = BeltDepth.ZONE
const MORPH: String = "tin_can_drifter"


func _with_can(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(545454)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _arrive(farm: GameStateScript, who: String) -> void:
	farm.shuttle_trips[who] = { "moon": BELT, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(who, BELT, 0)


func _data(farm: GameStateScript) -> Dictionary:
	return { "farm": farm.farm_to_dict(), "clock": { "elapsed_days": GameClock.elapsed_days } }


func test_the_species_row_copies_its_base_climate_and_silk_numbers() -> String:
	var row: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(MORPH))
	if row.is_empty() or str(row.get("common_name", "")) == "":
		return "The Tin-Can Drifter row is missing."
	var base: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(str(row.get("base_species", ""))))
	if base.is_empty() or str(row["base_species"]) == "orbital_silk_spinner":
		return "The morph needs a base species of its own, never the Larder's Spinner."
	for field: String in ["ideal_temp_c", "temp_tolerance_c", "ideal_humidity_pct", "humidity_tolerance_pct", "molt_days", "silk_grade", "optical_silk_yield", "lag_reduction_pct"]:
		if row.get(field) != base.get(field):
			return "'%s' must copy %s: %s vs %s." % [field, row["base_species"], row.get(field), base.get(field)]
	if not StringName(MORPH) in GameState.CATCHABLE:
		return "The morph must be catchable."
	return ""


func test_the_can_gives_one_spider_a_day_and_a_second_catch_is_refused() -> String:
	return _with_can(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		if commands.execute(HOST, &"catch_belt_spider", []) != "":
			return "The first catch at the can should work."
		if not farm.is_caught(MORPH) or farm.enclosure_origins.get(MORPH) != GameState.BELT_ORIGIN:
			return "The Drifter should be in a dome habitat marked with the belt origin."
		if farm.belt_spider_day != GameClock.get_day_index():
			return "The day should be stamped."
		if commands.execute(HOST, &"catch_belt_spider", []) != Shuttle.text("belt_can_taken"):
			return "A second catch the same day is refused."
		# A second player the same day is refused too, and so is the next day once the farm holds it.
		_arrive(farm, OTHER)
		if commands.execute(OTHER, &"catch_belt_spider", []) != Shuttle.text("belt_can_taken"):
			return "A second player cannot take a second one the same day."
		GameClock.elapsed_days += 1.0
		if commands.execute(OTHER, &"catch_belt_spider", []) != Shuttle.text("belt_can_kept"):
			return "A farm that holds the Drifter has nothing new to take."
		if farm.belt_spider_day != GameClock.get_day_index() - 1:
			return "A refused 'already held' catch must not spend the new day: %d" % farm.belt_spider_day
		return ""
	)


func test_a_refusal_holds_after_a_save_and_reload() -> String:
	return _with_can(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		if commands.execute(HOST, &"catch_belt_spider", []) != "":
			return "The first catch should work."
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		var again: Node = CommandsScript.new()
		again.state = other
		other.build_registry()
		other.local_player_id = HOST
		var problem: String = other.farm_from_dict(saved)
		if problem == "":
			if other.belt_spider_day != GameClock.get_day_index() or not other.is_caught(MORPH):
				problem = "The day and the animal should round-trip."
			elif other.enclosure_origins.get(MORPH) != GameState.BELT_ORIGIN:
				problem = "The origin should round-trip."
		if problem == "":
			# Even if the animal were released, the saved day alone refuses a second catch today.
			other.enclosures.erase(MORPH)
			other.enclosure_origins.erase(MORPH)
			_arrive(other, HOST)
			if again.execute(HOST, &"catch_belt_spider", []) != Shuttle.text("belt_can_taken"):
				problem = "A reload must not allow a second catch the same day."
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("belt_spider_day")
			if other.farm_from_dict(old) != "" or other.belt_spider_day != 0:
				problem = "A save from before the can must load with day 0."
		if problem == "":
			other.belt_spider_day = 5
			other.new_farm()
			if other.belt_spider_day != 0:
				problem = "A new farm starts with the can unused."
		again.free()
		other.free()
		return problem
	)


func test_extra_arguments_and_the_wrong_place_are_refused() -> String:
	return _with_can(func(farm: GameStateScript, commands: Node) -> String:
		if commands.problem(&"catch_belt_spider", ["x"]) == "" or commands.problem(&"catch_belt_spider", [OTHER]) == "":
			return "The command takes no arguments, not even a player."
		if commands.problem(&"catch_belt_spider", []) != "":
			return "The bare command should pass the argument check."
		var wrong: String = Shuttle.text("belt_can_wrong")
		if commands.execute(HOST, &"catch_belt_spider", []) != wrong:
			return "Away from the belt there is no can."
		_arrive(farm, HOST)
		farm._set_place(HOST, BELT, 1)
		if commands.execute(HOST, &"catch_belt_spider", []) != wrong:
			return "A claim is not the can."
		farm.shuttle_trips.clear()
		farm._set_place(HOST, BELT, 0)
		if commands.execute(HOST, &"catch_belt_spider", []) != wrong:
			return "Without a belt trip there is no can."
		if farm.belt_spider_day != 0 or farm.is_caught(MORPH):
			return "A refused catch changes nothing."
		if not &"catch_belt_spider" in CommandsScript.ON_A_MOON or &"catch_belt_spider" in CommandsScript.NO_WAKE:
			return "The can is asked for from a moon and wakes a sleeper."
		# Like buy_zone_gear: below-only, so a stale one from a sleeper on the farm wakes nobody.
		for twin: StringName in [&"catch_belt_spider", &"buy_zone_gear"]:
			if not twin in CommandsScript.BELOW_ONLY:
				return "%s must be below-only." % twin
		var was_in_bed: Array[String] = CoopBeds.in_bed.duplicate()
		CoopBeds.in_bed.assign([HOST])
		farm._set_place(HOST, ZonePresence.FARM, 0)
		var stale: String = commands.execute(HOST, &"catch_belt_spider", [])
		var still_asleep: bool = HOST in CoopBeds.in_bed
		CoopBeds.in_bed.assign(was_in_bed)
		if stale != wrong or not still_asleep:
			return "A stale can request from the farm must be refused and leave the sleeper in bed."
		return ""
	)


func test_the_validator_checks_the_day_and_the_origins() -> String:
	return _with_can(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		commands.execute(HOST, &"catch_belt_spider", [])
		if SaveGame.data_problem(_data(farm)) != "":
			return "A farm with a caught Drifter should validate: %s" % SaveGame.data_problem(_data(farm))
		for bad: Variant in [-1, 1.5, "3", null, GameState.BELT_SPIDER_DAY_MAX + 1]:
			var data: Dictionary = _data(farm)
			data["farm"]["belt_spider_day"] = bad
			if SaveGame.data_problem(data) == "":
				return "belt_spider_day %s should be refused." % [bad]
		for bad_origin: Variant in ["deimos_cache", "", 7, "belt_can "]:
			var data: Dictionary = _data(farm)
			data["farm"]["enclosure_origins"][MORPH] = bad_origin
			if SaveGame.data_problem(data) == "":
				return "A belt morph with origin %s should be refused." % [bad_origin]
		# Another species cannot claim the belt origin.
		var other_species: Dictionary = _data(farm)
		other_species["farm"]["enclosures"]["low_g_titan_carapace"] = other_species["farm"]["enclosures"][MORPH].duplicate(true)
		other_species["farm"]["enclosure_origins"]["low_g_titan_carapace"] = GameState.BELT_ORIGIN
		if SaveGame.data_problem(other_species) == "":
			return "Only the belt morph may carry the belt origin."
		# An origin with no tank is refused, as for the other origins.
		var no_tank: Dictionary = _data(farm)
		no_tank["farm"]["enclosures"].erase(MORPH)
		if SaveGame.data_problem(no_tank) == "":
			return "An origin with no tank should be refused."
		return ""
	)


func test_the_day_is_synced_to_guests() -> String:
	return _with_can(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		commands.execute(HOST, &"catch_belt_spider", [])
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var shown: Array = []
		other.belt_spider_changed.connect(func() -> void: shown.append(true))
		var bytes: PackedByteArray = FarmSync.capture(farm)
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var sync_error: String = FarmSync.update(bytes, other)
		FarmCommands.guest = was_guest
		var problem: String = ""
		if sync_error != "" or shown.is_empty() or other.belt_spider_day != farm.belt_spider_day:
			problem = "FarmSync must deliver belt_spider_day and tell the screen. " + sync_error
		elif not other.enclosures.has(MORPH) or other.enclosure_origins.get(MORPH) != GameState.BELT_ORIGIN:
			problem = "A late join must see the Drifter and its origin."
		other.free()
		return problem
	)


func test_a_guest_instance_refuses_a_direct_catch_and_the_origin_reads_in_the_tank_text() -> String:
	return _with_can(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var refused: String = farm.catch_belt_spider(HOST)
		FarmCommands.guest = was_guest
		if refused != Shuttle.text("belt_can_wrong") or farm.is_caught(MORPH) or farm.belt_spider_day != 0:
			return "A guest instance must refuse a direct catch and change nothing."
		var heard: Array = []
		farm.enclosures_changed.connect(func() -> void: heard.append(farm.enclosure_origins.get(MORPH, "")))
		if commands.execute(HOST, &"catch_belt_spider", []) != "":
			return "The catch should work."
		if heard.is_empty() or heard[heard.size() - 1] != GameState.BELT_ORIGIN:
			return "The last enclosures_changed must be sent with the origin already written: %s" % [heard]
		if not farm.enclosure_text(MORPH).ends_with(GameState.BELT_LINE):
			return "The tank text names the can: %s" % farm.enclosure_text(MORPH)
		return ""
	)


func test_a_guest_over_the_wire_takes_the_day_and_the_host_records_it_for_the_connection() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var host: Node = _host()
	var gs: GameStateScript = host.commands.state
	gs.set_world_seed(545454)
	gs.local_player_id = HOST
	var guest: Node = _guest(host)
	var gid: String = ""
	for who: Variant in host.players:
		if who != HOST:
			gid = str(who)
	var problem: String = ""
	if gid == "":
		problem = "No loopback guest."
	else:
		_arrive(gs, gid)
		var reply: Array = _request(guest, &"catch_belt_spider")
		if not _until(func() -> bool: return not reply.is_empty()) or str(reply[0]) != "":
			problem = "The guest's catch should be accepted: %s" % [reply]
		elif gs.belt_spider_day != GameClock.get_day_index() or gs.enclosure_origins.get(MORPH) != GameState.BELT_ORIGIN:
			problem = "The host must record the day and origin for the guest, under the connection's id."
		elif FarmSync.capture(gs).is_empty():
			problem = "The host must have state to sync."
	GameClock.elapsed_days = held
	return _finish(problem)


func test_the_protocol_is_one_past_the_floaters() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
