extends "res://tests/coop_net.gd"
## Slice 60: the prestige tarantula (a Frostline Ember-Knee, a redknee morph) and the water
## triple-point cell, both found at the lowest moon depth through host-run commands.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const MOON: String = MoonDepth.ZONE
const MORPH: String = "frostline_ember_knee"


func _with_moon(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(606060)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _arrive(farm: GameStateScript, who: String, depth: int) -> void:
	farm.shuttle_trips[who] = { "moon": MOON, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(who, MOON, depth)


func _data(farm: GameStateScript) -> Dictionary:
	return { "farm": farm.farm_to_dict(), "clock": { "elapsed_days": GameClock.elapsed_days } }


func _reload(farm: GameStateScript, saved: Dictionary) -> GameStateScript:
	var other: GameStateScript = GameStateScript.new()
	other.build_registry()
	other.local_player_id = HOST
	if other.farm_from_dict(saved) != "":
		other.free()
		return null
	return other


func test_the_species_row_copies_its_base_and_is_catchable() -> String:
	var row: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(MORPH))
	if row.is_empty() or str(row.get("common_name", "")) == "":
		return "The prestige row is missing."
	var base: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(str(row.get("base_species", ""))))
	if base.is_empty() or str(row["base_species"]) == "orbital_silk_spinner":
		return "The morph needs a base species of its own, never the Larder's Spinner."
	for field: String in ["ideal_temp_c", "temp_tolerance_c", "ideal_humidity_pct", "humidity_tolerance_pct", "molt_days", "silk_grade", "optical_silk_yield", "lag_reduction_pct"]:
		if row.get(field) != base.get(field):
			return "'%s' must copy %s: %s vs %s." % [field, row["base_species"], row.get(field), base.get(field)]
	if not StringName(MORPH) in GameState.CATCHABLE or GameState.PRESTIGE_MORPH != StringName(MORPH):
		return "The morph must be catchable."
	return ""


func test_the_farm_cannot_hold_the_prestige_tarantula_twice() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		if commands.execute(HOST, &"take_prestige_spider", []) != "":
			return "The first take at the lowest depth should work."
		if not farm.is_caught(MORPH) or farm.enclosure_origins.get(MORPH) != GameState.PRESTIGE_ORIGIN:
			return "The morph should be in a dome habitat with the prestige origin."
		var before: Dictionary = farm.enclosures.duplicate(true)
		var origins: Dictionary = farm.enclosure_origins.duplicate(true)
		# Another day and another player change nothing: the species id is the key.
		GameClock.elapsed_days += 1.0
		_arrive(farm, OTHER, MoonDepth.MAX_DEPTH)
		for who: String in [HOST, OTHER]:
			if commands.execute(who, &"take_prestige_spider", []) != Shuttle.text("prestige_spider_kept"):
				return "A second take by %s must be refused." % who
		if farm.enclosures != before or farm.enclosure_origins != origins:
			return "A refused take must leave enclosures unchanged."
		return ""
	)


func test_prestige_cell_owned_survives_a_save_and_reload() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		if farm.prestige_cell_owned:
			return "A fresh farm does not own the cell."
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		if commands.execute(HOST, &"take_prestige_cell", []) != "" or not farm.prestige_cell_owned:
			return "The take should work."
		if commands.execute(HOST, &"take_prestige_cell", []) != Shuttle.text("prestige_cell_kept"):
			return "A second take is refused."
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = _reload(farm, saved)
		if other == null:
			return "The saved farm should load."
		var problem: String = ""
		if not other.prestige_cell_owned:
			problem = "The flag must survive a reload."
		var old: Dictionary = saved.duplicate(true)
		old.erase("prestige_cell_owned")
		if problem == "" and (other.farm_from_dict(old) != "" or other.prestige_cell_owned):
			problem = "A save from before the cell must load with the flag false."
		other.free()
		return problem
	)


func test_the_validator_refuses_a_bad_flag_and_accepts_the_prestige_origin() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		commands.execute(HOST, &"take_prestige_spider", [])
		commands.execute(HOST, &"take_prestige_cell", [])
		if SaveGame.data_problem(_data(farm)) != "":
			return "A farm with both prestige finds should validate: %s" % SaveGame.data_problem(_data(farm))
		for bad: Variant in [1, 0, "true", null, [], 1.0]:
			var data: Dictionary = _data(farm)
			data["farm"]["prestige_cell_owned"] = bad
			if SaveGame.data_problem(data) == "":
				return "prestige_cell_owned %s should be refused." % [bad]
		for bad_origin: Variant in ["belt_can", "", 7, "prestige_find "]:
			var data: Dictionary = _data(farm)
			data["farm"]["enclosure_origins"][MORPH] = bad_origin
			if SaveGame.data_problem(data) == "":
				return "A prestige morph with origin %s should be refused." % [bad_origin]
		# Another species cannot claim the prestige origin, and the morph cannot claim another's.
		var other_species: Dictionary = _data(farm)
		other_species["farm"]["enclosures"]["low_g_titan_carapace"] = other_species["farm"]["enclosures"][MORPH].duplicate(true)
		other_species["farm"]["enclosure_origins"]["low_g_titan_carapace"] = GameState.PRESTIGE_ORIGIN
		if SaveGame.data_problem(other_species) == "":
			return "Only the prestige morph may carry the prestige origin."
		return ""
	)


func test_taking_works_only_at_the_lowest_moon_depth() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var wrong: String = Shuttle.text("prestige_wrong")
		for depth: int in range(0, MoonDepth.MAX_DEPTH):
			_arrive(farm, HOST, depth)
			for action: StringName in [&"take_prestige_spider", &"take_prestige_cell"]:
				if commands.execute(HOST, action, []) != wrong:
					return "%s at depth %d should be refused." % [action, depth]
		farm.shuttle_trips.clear()
		farm._set_place(HOST, MOON, MoonDepth.MAX_DEPTH)
		if commands.execute(HOST, &"take_prestige_cell", []) != wrong:
			return "Without a moon trip there is nothing to take."
		if farm.prestige_cell_owned or farm.is_caught(MORPH):
			return "A refused take changes nothing."
		if commands.problem(&"take_prestige_spider", ["x"]) == "" or commands.problem(&"take_prestige_cell", [1]) == "":
			return "The commands take no arguments."
		for action: StringName in [&"take_prestige_spider", &"take_prestige_cell"]:
			if not action in CommandsScript.ON_A_MOON or not action in CommandsScript.ACTIONS or not action in CommandsScript.BELOW_ONLY:
				return "%s must be a moon, below-only action." % action
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		if commands.execute(HOST, &"take_prestige_spider", []) != "" or commands.execute(HOST, &"take_prestige_cell", []) != "":
			return "At the lowest depth both takes work."
		return ""
	)


func test_a_guest_instance_cannot_take_directly_and_the_origin_reads_in_the_tank_text() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var spider: String = farm.take_prestige_spider(HOST)
		var cell: String = farm.take_prestige_cell(HOST)
		FarmCommands.guest = was_guest
		if spider != Shuttle.text("prestige_wrong") or cell != Shuttle.text("prestige_wrong"):
			return "A guest instance must refuse a direct take."
		if farm.is_caught(MORPH) or farm.prestige_cell_owned:
			return "A refused guest take must change nothing."
		var heard: Array = []
		farm.enclosures_changed.connect(func() -> void: heard.append(farm.enclosure_origins.get(MORPH, "")))
		if commands.execute(HOST, &"take_prestige_spider", []) != "":
			return "The host's take should work."
		if heard.is_empty() or heard[heard.size() - 1] != GameState.PRESTIGE_ORIGIN:
			return "The last enclosures_changed must be sent with the origin already written: %s" % [heard]
		if not farm.enclosure_text(MORPH).ends_with(GameState.PRESTIGE_LINE):
			return "The tank text names where it was found: %s" % farm.enclosure_text(MORPH)
		return ""
	)


func test_the_cell_flag_and_the_spider_are_synced_to_guests() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		commands.execute(HOST, &"take_prestige_spider", [])
		commands.execute(HOST, &"take_prestige_cell", [])
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var shown: Array = []
		other.prestige_changed.connect(func() -> void: shown.append(true))
		var bytes: PackedByteArray = FarmSync.capture(farm)
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var sync_error: String = FarmSync.update(bytes, other)
		FarmCommands.guest = was_guest
		var problem: String = ""
		if sync_error != "" or shown.is_empty() or not other.prestige_cell_owned:
			problem = "FarmSync must deliver prestige_cell_owned and tell the screen. " + sync_error
		elif not other.enclosures.has(MORPH) or other.enclosure_origins.get(MORPH) != GameState.PRESTIGE_ORIGIN:
			problem = "A late join must see the morph and its origin."
		other.free()
		return problem
	)


func test_a_guest_over_the_wire_takes_both_finds_through_the_host() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var host: Node = _host()
	var gs: GameStateScript = host.commands.state
	gs.set_world_seed(606060)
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
		_arrive(gs, gid, MoonDepth.MAX_DEPTH)
		# One request at a time: a guest waits for each answer before the next.
		var spider: Array = _request(guest, &"take_prestige_spider")
		_until(func() -> bool: return not spider.is_empty())
		var cell: Array = _request(guest, &"take_prestige_cell")
		if not _until(func() -> bool: return not spider.is_empty() and not cell.is_empty()) or str(spider[0]) != "" or str(cell[0]) != "":
			problem = "The guest's takes should be accepted: %s %s" % [spider, cell]
		elif not gs.is_caught(MORPH) or not gs.prestige_cell_owned or gs.enclosure_origins.get(MORPH) != GameState.PRESTIGE_ORIGIN:
			problem = "The host must record both finds for the guest."
		else:
			# A repeat (or a guest racing the host) is refused by the host and changes nothing.
			var again_spider: Array = _request(guest, &"take_prestige_spider")
			_until(func() -> bool: return not again_spider.is_empty())
			var again_cell: Array = _request(guest, &"take_prestige_cell")
			_until(func() -> bool: return not again_cell.is_empty())
			if again_spider != [Shuttle.text("prestige_spider_kept")] or again_cell != [Shuttle.text("prestige_cell_kept")]:
				problem = "Repeat takes over the wire must be refused: %s %s" % [again_spider, again_cell]
			elif gs.enclosures.keys().count(String(MORPH)) != 1:
				problem = "The farm must still hold the morph once."
	# The guest's own copy is filled by the snapshot path (FarmSync capture/update), tested in
	# test_the_cell_flag_and_the_spider_are_synced_to_guests: a live CoopSync cannot run here,
	# since host and guest share this process and FarmCommands.guest is one flag for both.
	GameClock.elapsed_days = held
	return _finish(problem)


func test_the_spider_survives_a_reload_and_a_second_take_is_still_refused() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		if commands.execute(HOST, &"take_prestige_spider", []) != "":
			return "The take should work."
		var other: GameStateScript = _reload(farm, farm.farm_to_dict())
		if other == null:
			return "The saved farm should load."
		var problem: String = ""
		if not other.is_caught(MORPH) or other.enclosure_origins.get(MORPH) != GameState.PRESTIGE_ORIGIN:
			problem = "The morph and its origin must survive a reload."
		else:
			var twin: Node = CommandsScript.new()
			twin.state = other
			_arrive(other, HOST, MoonDepth.MAX_DEPTH)
			if twin.execute(HOST, &"take_prestige_spider", []) != Shuttle.text("prestige_spider_kept"):
				problem = "A second take after a reload must be refused."
			twin.free()
		other.free()
		return problem
	)


func test_a_spent_suit_refuses_both_takes_and_changes_nothing() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST, MoonDepth.MAX_DEPTH)
		farm.cold_since[HOST] = GameClock.elapsed_days - 1.0  # a day down: the cold is out
		for action: StringName in [&"take_prestige_spider", &"take_prestige_cell"]:
			if commands.execute(HOST, action, []) != MoonDepth.cold_out_reply():
				return "%s with a suit out of heat must be refused." % action
		farm.cold_since[HOST] = GameClock.elapsed_days
		farm.dose_state[HOST] = [DoseRules.LIMIT, GameClock.elapsed_days]
		if not DoseRules.is_spent(farm.dose_of(HOST)):
			return "The test needs a suit at the dose limit."
		for action: StringName in [&"take_prestige_spider", &"take_prestige_cell"]:
			if commands.execute(HOST, action, []) != MoonDepth.dose_out_reply():
				return "%s with a spent suit must be refused." % action
		if farm.is_caught(MORPH) or farm.prestige_cell_owned:
			return "A refused take must change nothing."
		return ""
	)


func test_the_cell_display_hides_and_disables_its_click_until_owned() -> String:
	var held: bool = GameState.prestige_cell_owned
	GameState.prestige_cell_owned = false
	var cell: TriplePointCell = TriplePointCell.new()
	cell.refresh()
	var problem: String = ""
	var click: Clickable = null
	for child: Node in cell.get_children():
		if child is Clickable:
			click = child
	if click == null:
		problem = "The cell must hold a Clickable."
	elif cell.is_shown() or click.enabled:
		problem = "On a fresh farm the cell is hidden and its click disabled."
	else:
		GameState.prestige_cell_owned = true
		cell.refresh()
		if not cell.is_shown() or not click.enabled:
			problem = "Once owned the cell is shown and clickable."
	GameState.prestige_cell_owned = held
	cell.free()
	return problem


func test_the_protocol_is_77() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
