extends "res://tests/coop_net.gd"
## Slice 52: the debris cycle, floating items, the zone gear and the tether station.

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const BELT: String = BeltDepth.ZONE


func _with_claims(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(717171)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _arrive(farm: GameStateScript, who: String) -> void:
	farm.shuttle_trips[who] = { "moon": BELT, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(who, BELT, 0)


## Puts `who` in the belt's claim `depth` through the host's own command.
func _to_depth(farm: GameStateScript, commands: Node, who: String, depth: int) -> String:
	_arrive(farm, who)
	for step: int in range(1, depth + 1):
		var problem: String = commands.execute(who, &"change_belt_depth", [step])
		if problem != "":
			return problem
	return ""


func _service(farm: GameStateScript, id: String) -> DriftingSensor:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor != null and sensor.calibrated_by != "":
		farm.owned_standards[sensor.calibrated_by] = 0
	return sensor


func test_the_debris_cycle_is_a_pure_function_of_the_clock() -> String:
	if not BeltHazards.in_pass(1, 6.25) or BeltHazards.in_pass(1, 6.25 + 30.0 / 1440.0):
		return "A pass at claim 1 should begin on the period and last LENGTH_MIN."
	if BeltHazards.in_pass(2, 6.25) or not BeltHazards.in_pass(2, 6.25 + float(BeltHazards.OFFSET_MIN) / 1440.0):
		return "Each claim's pass should be offset from the one above."
	if BeltHazards.in_pass(0, 6.25) or BeltHazards.in_pass(1, -1.0) or BeltHazards.in_pass(1, NAN):
		return "The hub, a negative clock and NaN are never in a pass."
	if BeltHazards.passes_between(1, 6.24, 6.26) != [50]:
		return "The pass inside the window must count: %s" % [BeltHazards.passes_between(1, 6.24, 6.26)]
	if BeltHazards.passes_between(1, 6.25, 6.25) != [] or BeltHazards.passes_between(1, 6.3, 6.25) != []:
		return "An empty or backwards window holds no pass."
	if BeltHazards.passes_between(1, 6.0, 7.0).size() != 8:
		return "A day should hold 8 passes at a 180 minute period."
	if BeltHazards.passes_between(1, 6.25, 6.255) != [50] or BeltHazards.passes_between(1, 6.27, 6.28) != []:
		return "A window holds each pass once."
	return ""


func test_floaters_never_hold_quest_items_or_gauge_blocks() -> String:
	for id: String in ["gauge_block_1", "gauge_block_x", "block_3", "bram_discount_10", "free_lab_refit"]:
		if not BeltHazards.never_floats(id):
			return "%s must never float." % id
	if BeltHazards.never_floats("crystal_ore") or BeltHazards.DROPPABLE != ["crystal_ore"]:
		return "Only crystal ore floats."
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 3
		for id: String in ["gauge_block_x", "bram_discount_10"]:
			if commands.execute(HOST, &"drop_item", [id]) != Shuttle.text("belt_float_exempt"):
				return "The host must refuse to let %s go." % id
		if commands.execute(HOST, &"drop_item", ["wheat"]) != Shuttle.text("belt_float_unknown"):
			return "The host must refuse stacks that do not float."
		if not farm.floaters_today.is_empty() or farm.crystal_ore != 3:
			return "A refused drop must change nothing."
		return ""
	)


func test_drop_and_fetch_refusals_and_the_round_trip() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var wrong: String = Shuttle.text("belt_claim_wrong")
		farm.crystal_ore = 2
		if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != wrong:
			return "Nothing floats away from the farm."
		_arrive(farm, HOST)
		if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != wrong:
			return "Nothing floats at the hub."
		if commands.execute(HOST, &"change_belt_depth", [1]) != "":
			return "The first claim should open."
		if commands.execute(HOST, &"drop_item", ["crystal_ore", OTHER]) == "":
			return "The connection must supply the player: an extra argument is refused."
		if FarmCommands.problem(&"drop_item", ["crystal_ore"]) != "" or FarmCommands.problem(&"drop_item", ["crystal_ore", OTHER]) == "":
			return "drop_item takes one argument and the player from the connection."
		if FarmCommands.problem(&"fetch_floater", ["fl_0", OTHER]) == "" or FarmCommands.problem(&"buy_zone_gear", ["suit_clip", OTHER]) == "":
			return "fetch_floater and buy_zone_gear refuse an extra argument."
		farm.crystal_ore = 0
		if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != Shuttle.text("belt_float_none"):
			return "No ore, nothing to let go."
		farm.crystal_ore = 2
		if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != "" or farm.crystal_ore != 1:
			return "A drop takes one from the stack."
		var seen: Array[Dictionary] = farm.floaters_now()
		if seen.size() != 1 or seen[0]["depth"] != 1 or seen[0]["item"] != "crystal_ore":
			return "The drop should float in this claim."
		var holds: Array = BeltDepth.layout(farm.world_seed, 1, GameClock.get_day_index())["holds"]
		var near: float = 1000.0
		for hold: Vector3 in holds:
			near = minf(near, hold.distance_to(BeltHazards.position_of(seen[0])))
		if near > BeltHazards.FLOAT_OFFSET.length() + 0.01:
			return "A floater should rest beside a grip, a place the host picks."
		var id: String = seen[0]["id"]
		if commands.execute(HOST, &"fetch_floater", ["fl_99"]) != Shuttle.text("belt_float_missing"):
			return "An unknown floater is refused."
		_arrive(farm, OTHER)
		if commands.execute(OTHER, &"change_belt_depth", [1]) != "" or commands.execute(OTHER, &"change_belt_depth", [2]) != "":
			return "The second player should reach claim 2."
		if commands.execute(OTHER, &"fetch_floater", [id]) != Shuttle.text("belt_float_far"):
			return "A floater can only be fetched from its own claim."
		farm.floaters_today = BeltHazards.without(farm.floaters_today, GameClock.get_day_index(), id)
		if commands.execute(HOST, &"fetch_floater", [id]) != Shuttle.text("belt_float_missing"):
			return "A fetched or gone floater is refused."
		farm.crystal_ore = 1
		commands.execute(HOST, &"drop_item", ["crystal_ore"])
		var again: String = farm.floaters_now()[0]["id"]
		if again == id:
			return "A floater id must not be reused within the day."
		if commands.execute(HOST, &"fetch_floater", [again]) != "" or farm.crystal_ore != 1 or not farm.floaters_now().is_empty():
			return "Fetching returns the stack and clears the floater."
		return ""
	)


func test_the_suit_clip_holds_the_ore_and_the_list_is_capped() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 100
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": ["suit_clip"] }
		if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != Shuttle.text("belt_float_clipped") or farm.crystal_ore != 100:
			return "The suit clip must hold the ore fast."
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": [] }
		for count: int in BeltHazards.MAX_FLOATERS:
			if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != "":
				return "Drop %d should be accepted." % count
		if commands.execute(HOST, &"drop_item", ["crystal_ore"]) != Shuttle.text("belt_float_full"):
			return "The floaters are capped for a day."
		return ""
	)


func test_floaters_survive_a_mid_day_save_clear_at_06_00_and_sync() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 2
		commands.execute(HOST, &"drop_item", ["crystal_ore"])
		commands.execute(HOST, &"drop_item", ["crystal_ore"])
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var load_problem: String = other.farm_from_dict(saved)
		var out: String = ""
		if load_problem != "" or other.floaters_now() != farm.floaters_now() or other.floaters_now().size() != 2:
			out = "Floaters must survive a mid-day save and reload. " + load_problem
		if out == "":
			other.floaters_today.clear()
			var shown: Array = []
			other.floaters_changed.connect(func() -> void: shown.append(true))
			var bytes: PackedByteArray = FarmSync.capture(farm)
			var was_guest: bool = FarmCommands.guest
			FarmCommands.guest = true
			var sync_error: String = FarmSync.update(bytes, other)
			FarmCommands.guest = was_guest
			if sync_error != "" or shown.is_empty() or other.floaters_now() != farm.floaters_now():
				out = "FarmSync must deliver the floaters and notify the claim. " + sync_error
		if out == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("floaters_today")
			if other.farm_from_dict(old) != "" or not other.floaters_today.is_empty():
				out = "A save from before floaters must load with none."
		if out == "":
			var bad: Dictionary = saved.duplicate(true)
			bad["floaters_today"]["items"][0]["item"] = "gauge_block_1"
			if SaveGame.data_problem({ "farm": bad, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
				out = "The validator must reject a floating gauge block."
			bad = saved.duplicate(true)
			bad["floaters_today"]["items"][1]["id"] = bad["floaters_today"]["items"][0]["id"]
			if SaveGame.data_problem({ "farm": bad, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
				out = "The validator must reject a repeated floater id."
			bad = saved.duplicate(true)
			bad["floaters_today"]["items"][0]["pos"] = [1.0, NAN, 0.0]
			if SaveGame.data_problem({ "farm": bad, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
				out = "The validator must reject a bad position."
		if out == "":
			GameClock.elapsed_days += 1.0
			var next_day: String = other.farm_from_dict(saved)
			if next_day != "" or not other.floaters_now().is_empty() or not farm.farm_to_dict()["floaters_today"].is_empty():
				out = "The next day's 06:00 must clear the floaters on load and on save. " + next_day
		other.free()
		return out
	)


func test_only_the_host_applies_a_knock_once_per_pass_and_a_bag_stops_it() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		GameClock.elapsed_days = 6.255  # inside the pass that began at 6.25
		var probe: DriftingSensor = _service(farm, "soil_probe")
		var scale: DriftingSensor = _service(farm, "field_hanging_scale")
		if probe == null or scale == null or not (farm.is_in_service("soil_probe") or farm.is_in_service("field_hanging_scale")):
			return "The test needs a pack instrument in service."
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		var before: float = probe.error + scale.error
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		farm._judge_debris(0.01)
		FarmCommands.guest = was_guest
		if probe.error + scale.error != before:
			return "A guest instance must apply no debris knock."
		farm._judge_debris(0.01)
		var after: float = probe.error + scale.error
		if is_equal_approx(after, before):
			return "The host must apply the knock."
		farm._judge_debris(0.01)
		if probe.error + scale.error != after:
			return "A pass is judged once for each player."
		farm._debris_judged.clear()
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": ["shielded_bag"] }
		farm._judge_debris(0.01)
		if probe.error + scale.error != after:
			return "A shielded player takes none."
		return ""
	)


func test_a_knock_reaches_only_a_player_in_a_claim() -> String:
	return _with_claims(func(farm: GameStateScript, _commands: Node) -> String:
		GameClock.elapsed_days = 6.255
		var probe: DriftingSensor = _service(farm, "soil_probe")
		var scale: DriftingSensor = _service(farm, "field_hanging_scale")
		if probe == null or scale == null:
			return "The test needs the pack instruments."
		var before: float = probe.error + scale.error
		_arrive(farm, HOST)
		farm._judge_debris(0.01)
		return "" if probe.error + scale.error == before else "A player at the hub is out of the debris."
	)


func test_the_shop_sells_gear_and_the_loadout_keeps_it() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var wrong: String = Shuttle.text("belt_gear_wrong")
		farm.credits = 500
		if commands.execute(HOST, &"buy_zone_gear", ["suit_clip"]) != wrong:
			return "The shop is at the outpost only."
		_arrive(farm, HOST)
		if commands.execute(HOST, &"buy_zone_gear", ["hammer"]) != Shuttle.text("belt_gear_unknown"):
			return "An unknown piece is refused."
		farm.credits = 5
		if commands.execute(HOST, &"buy_zone_gear", ["suit_clip"]) != Shuttle.text("belt_gear_short") or farm.credits != 5:
			return "A short wallet buys nothing."
		farm.credits = 500
		if farm.bag_factor(HOST) != 1.0:
			return "Without the bag the wear factor is 1."
		for id: String in Loadout.GEAR_IDS:
			if commands.execute(HOST, &"buy_zone_gear", [id]) != "":
				return "%s should be for sale." % id
			if commands.execute(HOST, &"buy_zone_gear", [id]) != Shuttle.text("belt_gear_owned"):
				return "A piece is bought once."
		if farm.credits != 500 - BeltHazards.price("suit_clip") - BeltHazards.price("anchor_line") - BeltHazards.price("shielded_bag"):
			return "The wallet pays each price once."
		if farm.gear_of(HOST) != Loadout.GEAR_IDS or farm.gear_of(OTHER) != []:
			return "Gear belongs to the buyer only."
		if farm.bag_factor(HOST) != DoseRules.SHIELDED_BAG_FACTOR or farm.bag_factor(OTHER) != 1.0:
			return "The bag must reduce wear through DoseRules.SHIELDED_BAG_FACTOR."
		if SaveGame.data_problem({ "farm": farm.farm_to_dict(), "clock": { "elapsed_days": GameClock.elapsed_days } }) != "":
			return "Gear bought before any loadout change must save and validate."
		if farm.set_loadout("Ada", Loadout.encode(Loadout.default_parts()), HOST) != "" or farm.gear_of(HOST) != Loadout.GEAR_IDS:
			return "Changing the character must keep the gear."
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var load_problem: String = other.farm_from_dict(saved)
		var out: String = ""
		if load_problem != "" or other.gear_of(HOST) != Loadout.GEAR_IDS:
			out = "Gear in the loadout must survive a save. " + load_problem
		if out == "":
			var bad: Dictionary = saved.duplicate(true)
			bad["player_loadouts"][HOST]["gear"] = ["suit_clip", "suit_clip"]
			if SaveGame.data_problem({ "farm": bad, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
				out = "A loadout with the same gear twice must be refused."
			bad = saved.duplicate(true)
			bad["player_loadouts"][HOST]["gear"] = ["jetpack"]
			if SaveGame.data_problem({ "farm": bad, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
				out = "A loadout with gear that is not for sale must be refused."
		other.free()
		return out
	)


func test_the_anchor_line_caps_what_a_miss_costs() -> String:
	if BeltHazards.miss_cost_min(3, true) != DriftMotion.miss_cost_min(1) or BeltHazards.miss_cost_min(3, false) != DriftMotion.miss_cost_min(3):
		return "The line should cost a miss like the first claim's."
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 3)
		if problem != "":
			return problem
		var start: float = GameClock.elapsed_days
		commands.execute(HOST, &"miss_belt_catch", [])
		var plain: float = (GameClock.elapsed_days - start) * 1440.0
		if not is_equal_approx(plain, float(DriftMotion.miss_cost_min(3))):
			return "A miss at claim 3 costs its depth's time: %s" % plain
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": ["anchor_line"] }
		farm._belt_miss_at.clear()
		start = GameClock.elapsed_days
		commands.execute(HOST, &"miss_belt_catch", [])
		var anchored: float = (GameClock.elapsed_days - start) * 1440.0
		return "" if is_equal_approx(anchored, float(DriftMotion.miss_cost_min(1))) else "The anchor line should cap a miss: %s" % anchored
	)


func test_the_tether_station_is_repaired_for_credits_and_ore() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var wrong: String = Shuttle.text("belt_station_wrong")
		var problem: String = _to_depth(farm, commands, HOST, 2)
		if problem != "":
			return problem
		if commands.execute(HOST, &"repair_lift", []) != wrong:
			return "The station is at the last claim only."
		problem = commands.execute(HOST, &"change_belt_depth", [BeltHazards.STATION_DEPTH])
		if problem != "":
			return problem
		var cost: Vector2i = BeltHazards.station_cost()
		farm.credits = cost.x - 1
		farm.crystal_ore = cost.y
		if commands.execute(HOST, &"repair_lift", []) != Shuttle.text("belt_station_short") % [SP811.integer(cost.x), SP811.integer(cost.y)]:
			return "A short wallet is refused with the price."
		farm.credits = cost.x + 10
		farm.crystal_ore = cost.y - 1
		if commands.execute(HOST, &"repair_lift", []) == "" or farm.is_lift_repaired(BELT, BeltHazards.STATION_DEPTH):
			return "Too little ore is refused."
		farm.crystal_ore = cost.y + 2
		if commands.execute(HOST, &"repair_lift", []) != "":
			return "The station should be repaired."
		if farm.credits != 10 or farm.crystal_ore != 2 or not farm.is_lift_repaired(BELT, BeltHazards.STATION_DEPTH):
			return "The repair costs credits and ore and is recorded in lifts_repaired."
		if commands.execute(HOST, &"repair_lift", []) != Shuttle.text("belt_station_repaired") or farm.credits != 10:
			return "A second repair is refused and costs nothing."
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var load_problem: String = other.farm_from_dict(saved)
		var out: String = ""
		if load_problem != "" or not other.is_lift_repaired(BELT, BeltHazards.STATION_DEPTH):
			out = "A repaired station must survive a save. " + load_problem
		other.free()
		return out
	)


func test_a_first_purchase_makes_a_valid_loadout_entry() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		farm.credits = 500
		_arrive(farm, HOST)
		if farm.player_loadouts.has(HOST):
			return "The test needs a buyer with no loadout yet."
		if commands.execute(HOST, &"buy_zone_gear", ["suit_clip"]) != "":
			return "The first purchase should go through."
		var entry: Dictionary = farm.player_loadouts[HOST]
		if str(entry.get("name", "x")) != "" or not entry.get("parts") is Dictionary or entry.get("gear") != ["suit_clip"]:
			return "A first purchase must write a whole entry: %s" % [entry]
		var saved: Dictionary = farm.farm_to_dict()
		if SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } }) != "":
			return "A farm with a first purchase must validate: %s" % SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } })
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var load_problem: String = other.farm_from_dict(saved)
		var out: String = ""
		if load_problem != "" or other.gear_of(HOST) != ["suit_clip"]:
			out = "A first purchase must round-trip a save. " + load_problem
		other.free()
		return out
	)


func test_a_miss_drops_ore_on_the_host_unless_the_clip_holds_it() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 3
		if commands.execute(HOST, &"miss_belt_catch", []) != "" or farm.crystal_ore != 2 or farm.floaters_now().size() != 1:
			return "A miss with no clip must drop one ore as a floater on the host."
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": ["suit_clip"] }
		farm._belt_miss_at.clear()
		if commands.execute(HOST, &"miss_belt_catch", []) != "" or farm.crystal_ore != 2 or farm.floaters_now().size() != 1:
			return "A miss with the clip must drop nothing."
		farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": [] }
		farm.crystal_ore = 0
		farm._belt_miss_at.clear()
		if commands.execute(HOST, &"miss_belt_catch", []) != "" or farm.floaters_now().size() != 1:
			return "A miss with no ore drops nothing."
		return ""
	)


func test_a_miss_drops_ore_before_the_haul_ends_at_dawn() -> String:
	var held := SaveGame.snapshot()
	var waits := GameClock.morning_waits
	GameClock.morning_waits = false
	var result := _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		GameClock.elapsed_days = 7.0 - 0.5 / 1440.0
		var problem := _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.shuttle_trips[HOST].ends_at = 7.0
		farm.crystal_ore = 3
		GameClock.time_advanced.connect(farm._end_due_trips.unbind(1), CONNECT_ONE_SHOT)
		problem = farm.miss_belt_catch(HOST)
		if problem != "" or farm.shuttle_trips.has(HOST):
			return "The missed grip must take us through the return flight."
		return "" if farm.crystal_ore == 2 and farm.floaters_now().is_empty() else "The lost ore must belong to yesterday.")
	GameClock.morning_waits = waits
	var back := SaveGame.restore(held)
	return result if result != "" else back


func test_a_negative_floater_serial_is_refused() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 1
		commands.execute(HOST, &"drop_item", ["crystal_ore"])
		var saved: Dictionary = farm.farm_to_dict()
		saved["floaters_today"]["items"][0]["id"] = "fl_-1"
		if BeltHazards.floaters_problem(saved["floaters_today"]) == "":
			return "A floater id of fl_-1 must be refused."
		return ""
	)


func test_06_00_clears_the_floaters_live_and_says_so() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 2
		commands.execute(HOST, &"drop_item", ["crystal_ore"])
		var shown: Array = []
		farm.floaters_changed.connect(func() -> void: shown.append(true))
		farm._on_day_started(GameClock.get_day_index())
		if shown.size() != 0 or farm.floaters_today.is_empty():
			return "The same day's start must keep today's floaters."
		GameClock.elapsed_days += 1.0
		farm._on_day_started(GameClock.get_day_index())
		if shown.size() != 1 or not farm.floaters_today.is_empty():
			return "The next day's start must clear the floaters and emit floaters_changed."
		return ""
	)


func test_passes_between_exact_boundaries() -> String:
	var start_days: float = 6.25  # claim 1's pass 50 begins at minute 9000 (exact in binary)
	var end_days: float = (9000.0 + float(BeltHazards.LENGTH_MIN)) / 1440.0
	var tick: float = 1.0e-6  # well under a game second
	if BeltHazards.passes_between(1, 6.2, start_days) != []:
		return "A window ending where a pass starts holds no part of it."
	if BeltHazards.passes_between(1, end_days + tick, end_days + 0.01) != []:
		return "A window starting after a pass ends holds no part of it."
	if BeltHazards.passes_between(1, 6.2, start_days + tick) != [50]:
		return "A window reaching a moment into a pass counts it."
	if BeltHazards.passes_between(1, end_days - tick, end_days + 0.01) != [50]:
		return "A window starting a moment before the pass ends counts it."
	return ""


func test_fetch_is_refused_when_the_air_is_out() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		farm.crystal_ore = 1
		commands.execute(HOST, &"drop_item", ["crystal_ore"])
		var id: String = farm.floaters_now()[0]["id"]
		GameClock.elapsed_days += Shuttle.number("belt_air_hours", 6.0) / 24.0
		if not BeltDepth.air_is_out(farm.cold_of(HOST)):
			return "The test needs the air spent."
		if commands.execute(HOST, &"fetch_floater", [id]) != BeltDepth.air_out_reply():
			return "A spent suit must not fetch."
		if farm.floaters_now().size() != 1 or farm.crystal_ore != 0:
			return "A refused fetch must change nothing."
		return ""
	)


func test_a_coat_color_keeps_the_gear() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		farm.credits = 500
		_arrive(farm, HOST)
		if commands.execute(HOST, &"buy_zone_gear", ["suit_clip"]) != "":
			return "The purchase should go through."
		farm.player_skill_xp[HOST] = { "agronomy": farm.xp_for_level(Cosmetics.LAB_COAT_LEVEL) }
		if farm.set_lab_coat_color("teal", HOST) != "":
			return "The coat colour should be allowed at the unlock level."
		if farm.gear_of(HOST) != ["suit_clip"] or farm.lab_coat_color(HOST) != "teal":
			return "Changing the coat colour must keep the gear."
		return ""
	)


func test_debris_judgments_round_trip_and_old_saves_start_empty() -> String:
	return _with_claims(func(farm: GameStateScript, _commands: Node) -> String:
		var today: Dictionary = {HOST: {1: 48, 4: 47}}
		var mixed: Dictionary = {HOST: {1: 48, 4: 47, 2: 47, 3: -1}, OTHER: {1: 47}}
		farm._debris_judged = mixed.duplicate(true)
		var saved: Dictionary = farm.farm_to_dict()
		if saved["_debris_judged"] != today or farm._debris_judged != mixed:
			return "Saving should drop past passes and empty players from the copy."
		farm._debris_judged.clear()
		var problem: String = farm.farm_from_dict(saved)
		if problem != "" or farm._debris_judged != today:
			return "Today's judgments must round-trip. " + problem
		saved["_debris_judged"] = mixed
		problem = farm.farm_from_dict(saved)
		if problem != "" or farm._debris_judged != today:
			return "Loading should prune older passes using each claim's offset. " + problem
		saved.erase("_debris_judged")
		problem = farm.farm_from_dict(saved)
		if problem != "" or not farm._debris_judged.is_empty():
			return "An old save should replace existing judgments with an empty table. " + problem
		return ""
	)


func test_bad_debris_judgments_are_refused() -> String:
	return _with_claims(func(farm: GameStateScript, _commands: Node) -> String:
		farm._debris_judged = {HOST: {1: 48}}
		var saved: Dictionary = farm.farm_to_dict()
		var oversized: Dictionary = {}
		for player: int in range(GameState.MAX_KNOWN_GUESTS + 2):
			oversized[str(player)] = {1: 48}
		var malformed: Array = [
			[], {1: {1: 48}}, {HOST: []}, {HOST: {"1": 48}}, {HOST: {0: 48}},
			{HOST: {BeltDepth.MAX_DEPTH + 1: 48}}, {HOST: {1: 48.0}},
			{HOST: {1: NAN}}, {HOST: {1: -2}}, oversized,
		]
		for bad: Variant in malformed:
			saved["_debris_judged"] = bad
			var problem: String = farm.farm_from_dict(saved)
			if not problem.contains("_debris_judged") or farm._debris_judged != {HOST: {1: 48}}:
				return "A bad judgment must be refused without replacing the farm: %s" % [bad]
		return ""
	)


func test_debris_judgments_prune_at_day_start_and_on_departure() -> String:
	return _with_claims(func(farm: GameStateScript, _commands: Node) -> String:
		farm._debris_judged = {HOST: {1: 55}, OTHER: {4: 55}}
		var shown: Array = []
		farm.debris_judged_changed.connect(func() -> void: shown.append(true))
		GameClock.elapsed_days = 7.0
		farm._on_day_started(GameClock.get_day_index())
		if farm._debris_judged != {OTHER: {4: 55}} or shown.size() != 1:
			return "Day start must prune past judgments once and keep the new day's passes."
		farm.forget_place(OTHER)
		if not farm._debris_judged.is_empty() or shown.size() != 2:
			return "Forgetting a player must erase their judgments and signal the change."
		return ""
	)


func test_a_guest_returning_to_a_claim_during_the_pass_takes_one_knock() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		GameClock.elapsed_days = 6.255
		var probe: DriftingSensor = _service(farm, "soil_probe")
		var scale: DriftingSensor = _service(farm, "field_hanging_scale")
		var problem: String = _to_depth(farm, commands, OTHER, 1)
		if problem != "":
			return problem
		var before: Array = [probe.error, scale.error]
		farm._judge_debris(0.002)
		var after: Array = [probe.error, scale.error]
		farm.forget_place(OTHER)
		farm._restore_trip_on_return(OTHER)
		if before == after or commands.execute(OTHER, &"change_belt_depth", [1]) != "":
			return "The guest needs a first hit and a way back into the claim."
		GameClock.elapsed_days += 0.0001
		farm._judge_debris(0.0001)
		return "" if [probe.error, scale.error] == after else "One pass hit a returning guest twice."
	)


func test_reloading_inside_a_judged_pass_does_not_apply_a_second_knock() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		GameClock.elapsed_days = 6.255
		var probe: DriftingSensor = _service(farm, "soil_probe")
		var scale: DriftingSensor = _service(farm, "field_hanging_scale")
		var problem: String = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		var before: Array = [probe.error, scale.error]
		var shown: Array = []
		farm.debris_judged_changed.connect(func() -> void: shown.append(true))
		farm._judge_debris(0.002)
		if [probe.error, scale.error] == before or shown.size() != 1:
			return "The first judgment must apply wear and signal its record."
		problem = farm.farm_from_dict(farm.farm_to_dict())
		if problem != "":
			return problem
		# A loaded farm forgets places. Report the claim again during the same pass.
		problem = _to_depth(farm, commands, HOST, 1)
		if problem != "":
			return problem
		var after_reload: Array = [probe.error, scale.error]
		farm._judge_debris(0.002)
		if [probe.error, scale.error] != after_reload or shown.size() != 1:
			return "Reloading during the same pass must apply no second knock or judgment."
		return ""
	)


func test_a_late_joiner_receives_debris_judgments_and_updates() -> String:
	return _with_claims(func(farm: GameStateScript, _commands: Node) -> String:
		farm._debris_judged = {HOST: {1: 49}}
		var snapshot: PackedByteArray = FarmSync.capture(farm)
		var late: GameStateScript = GameStateScript.new()
		late.build_registry()
		var shown: Array = []
		late.debris_judged_changed.connect(func() -> void: shown.append(true))
		var was_guest: bool = FarmCommands.guest
		var was_open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		var problem: String = FarmSync.join(snapshot, late)
		var joined: bool = problem == "" and late._debris_judged == farm._debris_judged and shown.size() == 1
		farm._debris_judged[HOST][1] = 50
		problem = FarmSync.update(FarmSync.capture(farm), late) if joined else problem
		var updated: bool = problem == "" and late._debris_judged == farm._debris_judged and shown.size() == 2
		GameClock.elapsed_days = 7.0  # the day's clock packet may reach the guest first
		problem = FarmSync.update(FarmSync.capture(farm), late) if updated else problem
		var cleared: bool = problem == "" and late._debris_judged.is_empty() and shown.size() == 3
		FarmCommands.guest = was_guest
		SaveGame.farm_open = was_open
		late.free()
		if not joined:
			return "The late joiner must receive the judgments in the snapshot. " + problem
		if not updated:
			return "The guest must receive and signal later judgments. " + problem
		return "" if cleared else "The guest must signal the removal of past judgments. " + problem
	)
