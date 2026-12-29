extends RefCounted
## Ice Caves depth 2 and deep ice cores (docs/design/zones.md step 15, feat/ice-caves-depth2):
## the hatch down is behind lab gate ice_caves_cores (level 35), the depth 2 layout from the
## hash never blocks the way, deep cores are found once a day and held apart, and they pay
## more on return. Plus the save and the guest's copy of deep_ice_cores_held.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const ZONE: String = "ice_caves"
const GATE: String = "ice_caves_cores"


func _send(gs: GameStateScript) -> Dictionary:
	var quote: Array = gs.ice_core_quote()
	return gs.send_ice_core(quote[0], quote[1], quote[2], HOST)


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	return gs


func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _at_level(gs: GameStateScript, level: int) -> void:
	gs.lab_xp = gs.xp_for_level(level)


## The host's rover in the Ice Caves at depth 1, at the hatch down.
func _at_hatch(gs: GameStateScript) -> void:
	gs.rover_zone = ZONE
	gs.rover_depth = 1
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))
	gs.player_places[HOST] = [ZONE, 1]


## A day from `start_day` on with a deep core on depth 2, or -1.
func _day_with_deep_core(start_day: int = 2) -> int:
	return _day_with_kind("deep_core", start_day)


func _day_with_kind(kind: String, start_day: int = 2) -> int:
	for day: int in range(start_day, start_day + 40):
		for find: Variant in IceDepth.layout(SEED, 2, day).get("finds", []):
			if str((find as Dictionary).get("kind", "")) == kind:
				return day
	return -1


## Puts the rover and the host at the first deep core of `day`'s depth 2 and takes it.
func _take_deep_core(gs: GameStateScript, day: int) -> Dictionary:
	var data: Dictionary = IceDepth.layout(SEED, 2, day)
	for find: Variant in data["finds"]:
		if str((find as Dictionary)["kind"]) == "deep_core":
			gs.rover_zone = ZONE
			gs.rover_depth = 2
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
			gs.player_places[HOST] = [ZONE, 2]
			return { "reply": gs.take_find(str(find["id"]), day, HOST), "find": find }
	return {}


# --- The gate -----------------------------------------------------------------------

func test_the_hatch_is_shut_below_level_35_with_a_plain_message_and_no_move() -> String:
	var gs: GameStateScript = _state()
	_at_level(gs, 34)
	_at_hatch(gs)
	var message: String = gs.ice_deep_problem()
	var problem: String = ""
	if message == "" or not message.contains("35") or not message.contains("Depth 2"):
		problem = "A shut hatch did not say what it needs: '%s'." % message
	elif gs.change_depth(2) != message:
		problem = "change_depth did not refuse with the gate's words."
	elif gs.rover_depth != 1:
		problem = "The rover moved through a shut hatch."
	gs.free()
	return problem


func test_the_hatch_opens_at_level_35_and_the_way_up_stays_open() -> String:
	var gs: GameStateScript = _state()
	_at_level(gs, 35)
	_at_hatch(gs)
	var problem: String = ""
	if gs.ice_deep_problem() != "":
		problem = "The gate was shut at level 35: '%s'." % gs.ice_deep_problem()
	elif gs.change_depth(2) != "" or gs.rover_depth != 2:
		problem = "The hatch did not go down at level 35."
	else:
		# The way up never needs the gate, even if the level is lost.
		gs.lab_xp = 0
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.ascent_position())
		if gs.change_depth(1) != "" or gs.rover_depth != 1:
			problem = "The way up was shut behind the player."
	gs.free()
	return problem


func test_the_hatch_opens_for_a_save_that_kept_the_gate() -> String:
	var gs: GameStateScript = _state()
	_at_level(gs, 1)
	gs.lab_gates_kept = [GATE] as Array[String]
	_at_hatch(gs)
	var problem: String = ""
	if gs.ice_deep_problem() != "" or gs.change_depth(2) != "" or gs.rover_depth != 2:
		problem = "A kept gate did not open the hatch at level 1."
	gs.free()
	return problem


func test_the_gate_row_is_built_at_level_35() -> String:
	var gs: GameStateScript = _state()
	var level: int = gs.lab_gate_level(GATE)
	gs.free()
	return "" if level == 35 else "ice_caves_cores is at level %d, expected 35." % level


func test_a_rover_saved_at_depth_2_is_held_at_depth_1_while_the_gate_is_shut() -> String:
	var gs: GameStateScript = _state()
	_at_level(gs, 40)
	gs.rover_zone = ZONE
	gs.rover_depth = 2
	gs.player_places[HOST] = [ZONE, 2]
	var data: Dictionary = gs.farm_to_dict()
	var shut: GameStateScript = _state()
	var problem: String = shut.farm_from_dict(data)
	if problem == "" and shut.rover_depth != 2:
		problem = "A level 40 save at depth 2 came back at depth %d." % shut.rover_depth
	if problem == "":
		# Same save, lab level lost: the load puts the rover back at depth 1.
		data["lab_xp"] = 0
		data["lab_gates_kept"] = []
		var low: GameStateScript = _state()
		problem = low.farm_from_dict(data)
		if problem == "" and low.rover_depth != 1:
			problem = "A rover at depth 2 with the gate shut stayed at depth %d." % low.rover_depth
		low.free()
	shut.free()
	gs.free()
	return problem


# --- The layout ---------------------------------------------------------------------

func test_depth_2_is_the_same_for_a_seed_and_day_and_new_the_next_day() -> String:
	for day: int in [0, 1, 7, 365]:
		if IceDepth.layout(SEED, 2, day) != IceDepth.layout(SEED, 2, day):
			return "Day %d gave two layouts." % day
	if IceDepth.layout(SEED, 2, 5) == IceDepth.layout(SEED, 2, 6) and IceDepth.layout(SEED, 2, 6) == IceDepth.layout(SEED, 2, 7):
		return "Three days gave the same depth 2."
	if IceDepth.layout(SEED, 2, 5) == IceDepth.layout(SEED, 1, 5):
		return "Depth 2 is the same as depth 1."
	if IceDepth.layout(SEED, 5, 5) != {} or IceDepth.layout(SEED, 0, 5) != {}:
		return "A depth that does not exist had a layout."
	return ""


func test_depth_2_never_blocks_the_way_and_every_find_can_be_reached() -> String:
	for day: int in range(0, 60):
		var data: Dictionary = IceDepth.layout(SEED, 2, day)
		var grid: PackedStringArray = data["grid"]
		var reach: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
		if not ZoneDepth.UP_CELL in reach:
			return "Day %d: the way up cannot be reached from the start." % day
		var floor_count: int = 0
		for row: String in grid:
			floor_count += row.count(".")
		if reach.size() != floor_count:
			return "Day %d: %d floor cells but %d reached." % [day, floor_count, reach.size()]
		var ids: Array[String] = []
		var cells: Array[Vector2i] = []
		for find: Dictionary in data["finds"]:
			var cell: Vector2i = find["cell"]
			if not cell in reach or cell in [ZoneDepth.START_CELL, ZoneDepth.UP_CELL] or cell in cells:
				return "Day %d: %s at %s is walled off, on the way, or doubled." % [day, find["id"], cell]
			if not str(find["id"]).begins_with("d2_f") or str(find["id"]) in ids:
				return "Day %d: %s is not a depth 2 id." % [day, find["id"]]
			if IceDepth.reward(str(find["kind"]), 2).is_empty():
				return "Day %d: %s has no reward." % [day, find["id"]]
			ids.append(str(find["id"]))
			cells.append(cell)
		if ids.size() != IceDepth.find_count():
			return "Day %d has %d finds, not %d." % [day, ids.size(), IceDepth.find_count()]
	return ""


func test_depth_1_keeps_its_hatch_cell_clear_and_reachable_and_its_finds_valid() -> String:
	for day: int in range(0, 40):
		var data: Dictionary = IceDepth.layout(SEED, 1, day)
		var reach: Array[Vector2i] = ZoneDepth.reachable(data["grid"], ZoneDepth.START_CELL)
		if not ZoneDepth.HATCH_CELL in reach:
			return "Day %d: the hatch down cannot be reached at depth 1." % day
		for find: Dictionary in data["finds"]:
			if find["cell"] == ZoneDepth.HATCH_CELL:
				return "Day %d: a find sits on the hatch." % day
			if not str(find["id"]).begins_with("d1_f"):
				return "Day %d: %s is not a depth 1 id." % [day, find["id"]]
	return ""


# --- Deep cores -----------------------------------------------------------------------

func test_a_deep_core_is_taken_once_a_day_and_held_apart() -> String:
	var day: int = _day_with_deep_core()
	if day < 0:
		return "Could not find an Ice Caves depth 2 day with a deep core."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		_at_level(gs, 35)
		var credits: int = gs.credits
		var res: Dictionary = _take_deep_core(gs, day)
		if str(res.get("reply", "")) != GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY:
			problems.append("Unexpected reply: '%s'." % str(res.get("reply", "")))
		if gs.deep_ice_cores_held != 1 or gs.ice_cores_held != 0:
			problems.append("Held %d deep and %d plain cores, expected 1 and 0." % [gs.deep_ice_cores_held, gs.ice_cores_held])
		if gs.credits != credits:
			problems.append("Taking a deep core paid on the spot.")
		if not str(res["find"]["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, day):
			problems.append("The find was not recorded under the Ice Caves.")
		var again: String = gs.take_find(str(res["find"]["id"]), day, HOST)
		if again == "" or again == GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY:
			problems.append("A deep core was taken twice on one day: '%s'." % again)
		if gs.deep_ice_cores_held != 1:
			problems.append("The second take added a core.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_deep_core_is_found_again_the_next_day() -> String:
	var day: int = _day_with_deep_core()
	if day < 0:
		return "Could not find an Ice Caves depth 2 day with a deep core."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		_at_level(gs, 35)
		_take_deep_core(gs, day)
		var next_day: int = _day_with_deep_core(day + 1)
		GameClock.elapsed_days = float(next_day - 1)
		var res: Dictionary = _take_deep_core(gs, next_day)
		if str(res.get("reply", "")) != GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY or gs.deep_ice_cores_held != 2:
			problems.append("A new day did not give a new deep core: held %d." % gs.deep_ice_cores_held)
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_deep_core_is_refused_while_the_gate_is_shut_and_a_full_box_sells_it() -> String:
	var day: int = _day_with_deep_core()
	if day < 0:
		return "Could not find an Ice Caves depth 2 day with a deep core."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		_at_level(gs, 20)
		var res: Dictionary = _take_deep_core(gs, day)
		if str(res.get("reply", "")) != gs.ice_deep_problem() or gs.ice_deep_problem() == "" or gs.deep_ice_cores_held != 0:
			problems.append("A find below the gate was not refused with the gate's words: '%s'." % str(res.get("reply", "")))
		_at_level(gs, 35)
		gs.deep_ice_cores_held = GameStateScript.ICE_CORES_CAP
		var credits: int = gs.credits
		var full: Dictionary = _take_deep_core(gs, day)
		var pay: int = int(IceDepth.reward("deep_core", 2).get("credits", 0))
		if gs.deep_ice_cores_held != GameStateScript.ICE_CORES_CAP or gs.credits != credits + pay or pay <= 0:
			problems.append("A full box did not sell the core: held %d, +%d CR." % [gs.deep_ice_cores_held, gs.credits - credits])
		if not str(full.get("reply", "")).to_lower().contains("cold box is full"):
			problems.append("The full-box reply did not say so: '%s'." % str(full.get("reply", "")))
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_sending_a_deep_core_goes_first_and_pays_the_deep_return() -> String:
	var problems: Array[String] = []
	var run: String = _at(4.0, func() -> String:
		var gs: GameStateScript = _state()
		gs.drop_pod_present = true
		gs.give_lab_xp(50000)
		gs.ice_cores_held = 1
		gs.deep_ice_cores_held = 1
		gs.credits = 2000
		var sent: Dictionary = _send(gs)
		if not sent.get("ok", false):
			gs.free()
			return "send_ice_core failed: %s" % [sent]
		if gs.deep_ice_cores_held != 0 or gs.ice_cores_held != 1:
			problems.append("The deep core did not go first: %d deep, %d plain." % [gs.deep_ice_cores_held, gs.ice_cores_held])
		var trip: Dictionary = gs.oirm_trips[0]
		if str(trip.get("sample_kind", "")) != GameStateScript.DEEP_ICE_CORE_SAMPLE_KIND or not GameStateScript.is_sample_oirm_trip(trip):
			problems.append("The trip is not a deep core sample: %s." % [trip])
		if gs.has_oirm_account():
			problems.append("A deep core trip opened an OIRM account.")
		var credits: int = gs.credits
		var xp: int = gs.lab_xp
		var return_day: int = int(sent["return_day"])
		gs._receive_oirm_returns(return_day)
		if gs.credits != credits + GameStateScript.DEEP_ICE_CORE_RETURN_CREDITS or gs.lab_xp != xp + GameStateScript.DEEP_ICE_CORE_RETURN_LAB_XP:
			problems.append("The return paid %d CR and %d XP." % [gs.credits - credits, gs.lab_xp - xp])
		if GameStateScript.DEEP_ICE_CORE_RETURN_CREDITS <= GameStateScript.ICE_CORE_RETURN_CREDITS or GameStateScript.DEEP_ICE_CORE_RETURN_LAB_XP <= GameStateScript.ICE_CORE_RETURN_LAB_XP:
			problems.append("A deep core does not pay more than a plain one.")
		gs._receive_oirm_returns(return_day)
		if gs.credits != credits + GameStateScript.DEEP_ICE_CORE_RETURN_CREDITS:
			problems.append("The deep core paid twice.")
		# Only a deep core held also counts as a core in the box.
		gs.ice_cores_held = 0
		gs.deep_ice_cores_held = 1
		gs.credits = 2000
		GameClock.elapsed_days = 20.0
		if not _send(gs).get("ok", false):
			problems.append("A deep core alone could not be sent.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- Save and guests ------------------------------------------------------------------

func test_deep_ice_cores_held_round_trips_and_an_old_save_loads_as_none() -> String:
	var gs: GameStateScript = _state()
	gs.deep_ice_cores_held = 3
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _state()
	var problem: String = back.farm_from_dict(data)
	if problem == "" and back.deep_ice_cores_held != 3:
		problem = "deep_ice_cores_held came back as %d." % back.deep_ice_cores_held
	if problem == "":
		var old: Dictionary = gs.farm_to_dict()
		old.erase("deep_ice_cores_held")
		var fresh: GameStateScript = _state()
		fresh.deep_ice_cores_held = 2
		if fresh.farm_from_dict(old) != "" or fresh.deep_ice_cores_held != 0:
			problem = "An old save without deep_ice_cores_held did not load as 0."
		fresh.free()
	if problem == "":
		for bad: int in [-1, GameStateScript.ICE_CORES_CAP + 1]:
			var junk: Dictionary = gs.farm_to_dict()
			junk["deep_ice_cores_held"] = bad
			if gs.farm_dict_problem(junk) == "":
				problem = "Out-of-range deep_ice_cores_held %d was accepted." % bad
	back.free()
	gs.free()
	return problem


func test_a_guest_gets_deep_ice_cores_held_on_join_and_on_update() -> String:
	var held_guest: bool = FarmCommands.guest
	var host: GameStateScript = _state()
	host.deep_ice_cores_held = 2
	var guest: GameStateScript = _state()
	guest.local_player_id = GUEST
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(host), guest)
	if problem == "" and guest.deep_ice_cores_held != 2:
		problem = "The guest joined with %d deep cores, not 2." % guest.deep_ice_cores_held
	if problem == "":
		FarmCommands.guest = false
		host.deep_ice_cores_held = 1
		var heard: Array[int] = [0]
		guest.oirm_changed.connect(func() -> void: heard[0] += 1)
		FarmCommands.guest = true
		problem = FarmSync.update(FarmSync.capture(host), guest)
		if problem == "" and (guest.deep_ice_cores_held != 1 or heard[0] < 1):
			problem = "The guest update did not carry the change: %d held, heard %d." % [guest.deep_ice_cores_held, heard[0]]
	FarmCommands.guest = held_guest
	guest.free()
	host.free()
	return problem


func test_the_protocol_moved_with_the_new_synced_field() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


# --- Review additions -------------------------------------------------------------------

func _commands(gs: GameStateScript) -> Node:
	var commands: Node = CommandsScript.new()
	commands.state = gs
	return commands


func test_a_guest_is_held_to_the_gate_and_cannot_retake_the_hosts_deep_core() -> String:
	var day: int = _day_with_deep_core()
	if day < 0:
		return "Could not find an Ice Caves depth 2 day with a deep core."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		var commands: Node = _commands(gs)
		_at_level(gs, 34)
		_at_hatch(gs)
		gs.player_places["player_2"] = [ZONE, 1]
		var shut: String = gs.ice_deep_problem()
		var asked: Variant = commands.execute("player_2", &"change_depth", [2])
		if shut == "" or asked != shut or gs.rover_depth != 1:
			problems.append("A guest went through a shut hatch or got other words: '%s'." % str(asked))
		# Below the gate, a guest at depth 2 (a rover held there) takes nothing.
		var data: Dictionary = IceDepth.layout(SEED, 2, day)
		var find: Dictionary = {}
		for each: Dictionary in data["finds"]:
			if str(each["kind"]) == "deep_core":
				find = each
				break
		gs.rover_depth = 2
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
		gs.player_places[HOST] = [ZONE, 2]
		gs.player_places["player_2"] = [ZONE, 2]
		var refused: Variant = commands.execute("player_2", &"take_find", [str(find["id"]), day])
		if str(refused) != gs.ice_deep_problem() or gs.deep_ice_cores_held != 0:
			problems.append("A guest took a deep core below level 35: '%s'." % str(refused))
		# Open: the host takes it, then the guest cannot take the same core.
		_at_level(gs, 35)
		var host_reply: String = gs.take_find(str(find["id"]), day, HOST)
		var guest_reply: Variant = commands.execute("player_2", &"take_find", [str(find["id"]), day])
		if host_reply != GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY or str(guest_reply) == "" or str(guest_reply) == GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY or gs.deep_ice_cores_held != 1:
			problems.append("The guest took the host's deep core again: '%s', held %d." % [str(guest_reply), gs.deep_ice_cores_held])
		commands.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_deep_core_trip_in_flight_survives_the_save() -> String:
	var problems: Array[String] = []
	var run: String = _at(4.0, func() -> String:
		var gs: GameStateScript = _state()
		gs.drop_pod_present = true
		gs.give_lab_xp(50000)
		gs.deep_ice_cores_held = 1
		gs.credits = 2000
		var sent: Dictionary = _send(gs)
		if not sent.get("ok", false):
			gs.free()
			return "send_ice_core failed: %s" % [sent]
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var back: GameStateScript = _state()
		var loaded: String = back.farm_from_dict(data)
		if loaded != "":
			problems.append("The save with a trip in flight was refused: %s" % loaded)
		elif back.oirm_trips.size() != 1 or str(back.oirm_trips[0].get("sample_kind", "")) != GameStateScript.DEEP_ICE_CORE_SAMPLE_KIND or not GameStateScript.is_sample_oirm_trip(back.oirm_trips[0]):
			problems.append("The deep core trip did not come back: %s." % [back.oirm_trips])
		else:
			var credits: int = back.credits
			back._receive_oirm_returns(int(sent["return_day"]))
			if back.credits != credits + GameStateScript.DEEP_ICE_CORE_RETURN_CREDITS:
				problems.append("The loaded trip paid %d CR, not the deep return." % (back.credits - credits))
		back.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_plain_core_still_pays_the_plain_return_after_a_deep_one() -> String:
	var problems: Array[String] = []
	var run: String = _at(4.0, func() -> String:
		var gs: GameStateScript = _state()
		gs.drop_pod_present = true
		gs.give_lab_xp(50000)
		gs.ice_cores_held = 1
		gs.deep_ice_cores_held = 1
		gs.credits = 2000
		var first: Dictionary = _send(gs)
		gs._receive_oirm_returns(int(first.get("return_day", 0)))
		GameClock.elapsed_days = 20.0
		var second: Dictionary = _send(gs)
		if not first.get("ok", false) or not second.get("ok", false) or gs.ice_cores_held != 0 or gs.deep_ice_cores_held != 0:
			problems.append("Both cores were not sent: %s, %s." % [first, second])
		var credits: int = gs.credits
		var xp: int = gs.lab_xp
		gs._receive_oirm_returns(int(second.get("return_day", 0)))
		if gs.credits - credits != 140 or gs.lab_xp - xp != 80 or GameStateScript.ICE_CORE_RETURN_CREDITS != 140 or GameStateScript.ICE_CORE_RETURN_LAB_XP != 80:
			problems.append("The plain core paid %d CR and %d XP, not 140 and 80." % [gs.credits - credits, gs.lab_xp - xp])
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_depth_2_minerals_and_probes_pay_the_deep_rewards() -> String:
	var problems: Array[String] = []
	for kind: String in ["mineral", "probe"]:
		var day: int = _day_with_kind(kind)
		if day < 0:
			return "Could not find an Ice Caves depth 2 day with a %s." % kind
		var deep_pay: Dictionary = IceDepth.DEEP_REWARDS[kind]
		var shallow_pay: Dictionary = IceDepth.REWARDS[kind]
		if deep_pay == shallow_pay:
			problems.append("The deep %s pays the same as the shallow one." % kind)
		var run: String = _at(float(day - 1), func() -> String:
			var gs: GameStateScript = _state()
			_at_level(gs, 35)
			var data: Dictionary = IceDepth.layout(SEED, 2, day)
			for find: Dictionary in data["finds"]:
				if str(find["kind"]) != kind:
					continue
				gs.rover_zone = ZONE
				gs.rover_depth = 2
				gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
				gs.player_places[HOST] = [ZONE, 2]
				var credits: int = gs.credits
				var ore: int = gs.crystal_ore
				var reply: String = gs.take_find(str(find["id"]), day, HOST)
				if gs.credits - credits != int(deep_pay.get("credits", 0)) or gs.crystal_ore - ore != int(deep_pay.get("crystal_ore", 0)):
					problems.append("A depth 2 %s paid %d CR and %d ore (want %s): '%s'." % [kind, gs.credits - credits, gs.crystal_ore - ore, deep_pay, reply])
				break
			gs.free()
			return "")
		if run != "":
			return run
	return "\n".join(problems)


# --- Depths 3 and 4 -------------------------------------------------------------------

func test_depth_1_layout_matches_the_original_grid_and_finds() -> String:
	var data: Dictionary = IceDepth.layout(SEED, 1, 5)
	var grid: PackedStringArray = data["grid"]
	var expected: Array[Dictionary] = [
		{"id": "d1_f0", "kind": "probe", "cell": Vector2i(4, 9), "room": 0},
		{"id": "d1_f1", "kind": "mineral", "cell": Vector2i(6, 8), "room": 0},
		{"id": "d1_f2", "kind": "mineral", "cell": Vector2i(15, 12), "room": 1},
		{"id": "d1_f3", "kind": "probe", "cell": Vector2i(18, 10), "room": 1},
		{"id": "d1_f4", "kind": "mineral", "cell": Vector2i(13, 4), "room": 2},
		{"id": "d1_f5", "kind": "probe", "cell": Vector2i(10, 1), "room": 2},
		{"id": "d1_f6", "kind": "mineral", "cell": Vector2i(11, 17), "room": -1},
	]
	if "\n".join(grid).sha256_text() != "db720e562e6f0ab09c9059aa95b1382c12bf8ea5af94e39ddc6071b1fe911032" or data["finds"] != expected:
		return "The depth 1 grid or finds changed."
	return ""


func test_the_cavern_floors_have_reachable_finds_hatches_and_lift() -> String:
	if IceDepth.MAX_DEPTH != 4 or not IceDepth.has_way_down(1) or not IceDepth.has_way_down(2) or not IceDepth.has_way_down(3) or IceDepth.has_way_down(4):
		return "Expected hatches at depths 1 through 3 and the caves to end at depth 4."
	if IceDepth.layout(SEED, 3, 5)["grid"] == IceDepth.layout(SEED, 4, 5)["grid"]:
		return "Depths 3 and 4 generated the same grid."
	for depth: int in range(2, 5):
		for day: int in range(1, 61):
			var data: Dictionary = IceDepth.layout(SEED, depth, day)
			var grid: PackedStringArray = data["grid"]
			var finds: Array = data["finds"]
			var kept: Array[Vector2i] = [ZoneDepth.UP_CELL]
			if IceDepth.has_way_down(depth):
				kept.append(ZoneDepth.HATCH_CELL)
			if ZoneDepth.is_lift_depth(depth, ZoneDepth.ZONE):
				kept.append(ZoneDepth.LIFT_CELL)
				kept.append(ZoneDepth.LIFT_CELL + Vector2i.DOWN)
			var need: Array[Vector2i] = kept.duplicate()
			for find: Dictionary in finds:
				need.append(find["cell"])
			if finds.size() != IceDepth.find_count() or not MinePlans.joined(grid, need):
				return "Depth %d on day %d has an unreachable floor cell or missing find." % [depth, day]
			for find: Dictionary in finds:
				if find["cell"] in kept or not find["kind"] in IceDepth.DEEP_KINDS:
					return "Depth %d on day %d has an obstructing or invalid find." % [depth, day]
	var hub_lift: Vector2i = ZoneDepth.HUB_LIFT_CELL
	var hub: PackedStringArray = IceDepth.hub_grid()
	if hub[hub_lift.y][hub_lift.x] != "." or hub_lift in [IceDepth.HATCH_CELL, IceDepth.CRATE_CELL,
			IceDepth.SIGN_CELL, IceDepth.POD_CELL, Camp.CELLS[ZONE]]:
		return "The hub lift overlaps a wall or another fixture."
	return ""


func test_ice_lift_repair_and_rides_respect_gates_and_cost() -> String:
	var gs: GameStateScript = _state()
	var problem: String = _check_ice_lift(gs)
	gs.free()
	return problem


func _check_ice_lift(gs: GameStateScript) -> String:
	var station: int = ZoneDepth.LIFT_EVERY
	var cost: Vector2i = ZoneDepth.lift_cost(station)
	if cost != Vector2i(100, 2):
		return "The Ice Caves lift costs %s." % cost
	gs.rover_zone = ZONE
	gs.rover_depth = station
	gs.player_places[HOST] = [ZONE, station]
	var lift_pose := Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(station))
	gs.rover_transforms[gs.TUNNEL_ROVER] = lift_pose
	gs.credits = cost.x
	gs.crystal_ore = cost.y
	var shut: String = gs.ice_deep_problem()
	if shut == "" or gs.repair_lift(HOST) != shut or gs.credits != cost.x or gs.crystal_ore != cost.y:
		return "An Ice Caves lift repair bypassed the lab gate or charged for a refusal."
	gs.rover_depth = 0
	gs.player_places[HOST] = [ZONE, 0]
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0))
	if gs.use_lift(station, HOST) != shut or gs.rover_depth != 0:
		return "The hub lift did not report the shut lab gate."
	gs.rover_depth = 2
	gs.player_places[HOST] = [ZONE, 2]
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(2))
	if gs.change_depth(station, HOST) != shut or gs.rover_depth != 2:
		return "The hatch to the station bypassed the lab gate."

	_at_level(gs, 35)
	if gs.change_depth(station, HOST) != "" or gs.rover_depth != station:
		return "The opened lab gate did not admit the rover to the station."
	gs.player_places[HOST] = [ZONE, station]
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(station))
	if not gs.change_depth(4, HOST).contains("lift") or gs.rover_depth != station:
		return "The hatch admitted the rover to depth 4 before lift repair."
	gs.rover_transforms[gs.TUNNEL_ROVER] = lift_pose
	gs.credits -= 1
	if not gs.repair_lift(HOST).contains(ZoneDepth.repair_cost_text(station)) or gs.credits != cost.x - 1 or gs.crystal_ore != cost.y:
		return "A short wallet was accepted or charged."
	gs.credits += 1
	if gs.repair_lift(HOST) != "" or gs.repaired_lift_depth(ZONE) != station:
		return "The lift did not repair at the station."
	if gs.repair_lift(HOST) == "" or gs.credits != 0 or gs.crystal_ore != 0:
		return "The repair did not charge exactly once."
	if gs.use_lift(0, HOST) != "" or gs.rover_depth != 0:
		return "The lift did not go up to the hub."
	if gs.use_lift(station, HOST) != "" or gs.rover_depth != station or gs.credits != 0 or gs.crystal_ore != 0:
		return "The lift did not take the rover back to the station for free."
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(station))
	if gs.change_depth(4, HOST) != "" or gs.rover_depth != 4:
		return "The repaired lift did not open the hatch to depth 4."
	return ""


func test_ice_depth_3_and_4_finds_respect_the_gates() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	var day: int = GameClock.get_day_index()
	gs.rover_zone = ZONE
	for depth: int in [3, 4]:
		gs.rover_depth = depth
		gs.player_places[HOST] = [ZONE, depth]
		var layout_data: Dictionary = IceDepth.layout(SEED, depth, day)
		var find: Dictionary = layout_data["finds"][0]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(layout_data["grid"], find["cell"]))
		if gs.ice_deep_problem() == "" or gs.take_find(find["id"], day, HOST) != gs.ice_deep_problem() or not gs.finds_taken.is_empty():
			problem = "Depth %d yielded a find behind the lab gate." % depth
			break
		if depth == 4:
			_at_level(gs, 35)
			if not gs.take_find(find["id"], day, HOST).contains("lift") or not gs.finds_taken.is_empty():
				problem = "Depth 4 yielded a find before lift repair."
	gs.free()
	return problem


func test_deeper_ice_rewards_scale_from_depth_2() -> String:
	for depth: int in range(2, 5):
		var mineral: Dictionary = IceDepth.reward("mineral", depth)
		var probe: Dictionary = IceDepth.reward("probe", depth)
		var core: Dictionary = IceDepth.reward("deep_core", depth)
		var want_mineral: Dictionary = {"credits": 12 + 3 * (depth - 2), "crystal_ore": depth}
		if mineral != want_mineral or probe != {"credits": 48 + 12 * (depth - 2)} or core["credits"] != [30, 38, 45][depth - 2]:
			return "Depth %d did not scale rewards from the depth 2 table." % depth
	return ""


func test_saved_ice_rovers_back_up_to_the_open_floor() -> String:
	var gs: GameStateScript = _state()
	var loaded: GameStateScript = _state()
	gs.rover_zone = ZONE
	var problem: String = ""
	for depth: int in [3, 4]:
		gs.rover_depth = depth
		gs.player_places[HOST] = [ZONE, depth]
		var data: Dictionary = gs.farm_to_dict()
		problem = loaded.farm_from_dict(data)
		if problem != "" or loaded.rover_depth != 1:
			problem = "Depth %d with the lab gate shut loaded at %d. %s" % [depth, loaded.rover_depth, problem]
			break
	if problem == "":
		_at_level(gs, 35)
		problem = loaded.farm_from_dict(gs.farm_to_dict())
		if problem == "" and loaded.rover_depth != 3:
			problem = "Depth 4 with the lift broken loaded at depth %d." % loaded.rover_depth
	loaded.free()
	gs.free()
	return problem


# --- Review round: depths 3-4 save, refusals, payouts, layout floors ----------------------

## A rover of the host's in the caves at `depth`, standing at `at`.
func _rover_at(gs: GameStateScript, depth: int, at: Vector3) -> void:
	gs.rover_zone = ZONE
	gs.rover_depth = depth
	gs.player_places[HOST] = [ZONE, depth]
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)


func test_a_saved_repaired_ice_lift_and_a_rover_at_depth_4_round_trip() -> String:
	var gs: GameStateScript = _state()
	var loaded: GameStateScript = _state()
	_at_level(gs, 35)
	gs.lifts_repaired = { ZONE: [ZoneDepth.LIFT_EVERY] }
	gs.deepest_depth = { ZONE: 4 }
	_rover_at(gs, 4, ZoneDepth.ascent_position())
	var problem: String = loaded.farm_from_dict(gs.farm_to_dict())
	if problem == "" and not loaded.is_lift_repaired(ZONE, ZoneDepth.LIFT_EVERY):
		problem = "The repaired Ice Caves lift did not survive the save."
	if problem == "" and int(loaded.deepest_depth.get(ZONE, 0)) != 4:
		problem = "The deepest depth 4 did not survive the save."
	if problem == "" and loaded.rover_depth != 4:
		problem = "A rover at depth 4 with the lift repaired loaded at depth %d." % loaded.rover_depth
	loaded.free()
	gs.free()
	return problem


func test_ice_depth_5_is_refused_from_depth_4() -> String:
	var gs: GameStateScript = _state()
	_at_level(gs, 35)
	gs.lifts_repaired = { ZONE: [ZoneDepth.LIFT_EVERY] }
	_rover_at(gs, 4, ZoneDepth.descent_position(4))
	var problem: String = ""
	if gs.change_depth(5, HOST) == "" or gs.rover_depth != 4:
		problem = "Depth 5 was allowed in the Ice Caves."
	gs.free()
	return problem


func test_the_ice_lift_refuses_a_short_ore_stock_and_the_wrong_depth() -> String:
	var station: int = ZoneDepth.LIFT_EVERY
	var cost: Vector2i = ZoneDepth.lift_cost(station)
	var gs: GameStateScript = _state()
	_at_level(gs, 35)
	gs.credits = cost.x
	gs.crystal_ore = cost.y - 1
	_rover_at(gs, station, ZoneDepth.lift_position(station))
	var problem: String = ""
	if not gs.repair_lift(HOST).contains(ZoneDepth.repair_cost_text(station)) or gs.crystal_ore != cost.y - 1 or gs.credits != cost.x or gs.is_lift_repaired(ZONE, station):
		problem = "A repair with too little crystal ore was accepted or charged."
	gs.crystal_ore = cost.y
	_rover_at(gs, 2, ZoneDepth.lift_position(station))
	if problem == "" and (gs.repair_lift(HOST) == "" or gs.is_lift_repaired(ZONE, station) or gs.credits != cost.x or gs.crystal_ore != cost.y):
		problem = "The lift was repaired from depth 2."
	gs.free()
	return problem


func test_the_way_up_is_never_gated_in_the_ice_caves() -> String:
	var gs: GameStateScript = _state()
	var station: int = ZoneDepth.LIFT_EVERY
	gs.lifts_repaired = { ZONE: [station] }
	var problem: String = ""
	if gs.ice_deep_problem() == "":
		problem = "The lab gate was open for the test."
	_rover_at(gs, 4, ZoneDepth.ascent_position())
	if problem == "" and (gs.change_depth(3, HOST) != "" or gs.rover_depth != 3):
		problem = "Going up 4 -> 3 was refused with the lab gate shut."
	_rover_at(gs, 3, ZoneDepth.ascent_position())
	if problem == "" and (gs.change_depth(2, HOST) != "" or gs.rover_depth != 2):
		problem = "Going up 3 -> 2 was refused with the lab gate shut."
	_rover_at(gs, station, ZoneDepth.lift_position(station))
	if problem == "" and (gs.use_lift(0, HOST) != "" or gs.rover_depth != 0):
		problem = "Riding the lift from depth 3 to the hub was refused with the lab gate shut."
	if problem == "":
		_rover_at(gs, 0, ZoneDepth.lift_position(0))
		if gs.use_lift(station, HOST) == "" or gs.rover_depth != 0:
			problem = "The way down the lift was not gated."
	gs.free()
	return problem


func test_a_guest_repairs_and_rides_the_ice_lift_through_the_commands() -> String:
	var station: int = ZoneDepth.LIFT_EVERY
	var cost: Vector2i = ZoneDepth.lift_cost(station)
	var gs: GameStateScript = _state()
	var commands: Node = _commands(gs)
	_at_level(gs, 35)
	gs.credits = cost.x
	gs.crystal_ore = cost.y
	_rover_at(gs, station, ZoneDepth.lift_position(station))
	gs.player_places[GUEST] = [ZONE, station]
	var problems: Array[String] = []
	var repaired: Variant = commands.execute(GUEST, &"repair_lift", [])
	if str(repaired) != "" or not gs.is_lift_repaired(ZONE, station) or gs.credits != 0 or gs.crystal_ore != 0:
		problems.append("A guest could not repair the Ice Caves lift: '%s'." % str(repaired))
	var rode: Variant = commands.execute(GUEST, &"use_lift", [0])
	if str(rode) != "" or gs.rover_depth != 0:
		problems.append("A guest could not ride the Ice Caves lift up: '%s'." % str(rode))
	commands.free()
	gs.free()
	return "
".join(problems)


## A day on which depth `depth` has a find of `kind`, or -1.
func _day_with_kind_at(depth: int, kind: String) -> int:
	for day: int in range(2, 60):
		for find: Variant in IceDepth.layout(SEED, depth, day).get("finds", []):
			if str((find as Dictionary).get("kind", "")) == kind:
				return day
	return -1


func test_depth_3_and_4_finds_pay_the_scaled_rewards() -> String:
	var problems: Array[String] = []
	for depth: int in [3, 4]:
		for kind: String in ["mineral", "probe"]:
			var day: int = _day_with_kind_at(depth, kind)
			if day < 0:
				return "No %s at Ice Caves depth %d in 60 days." % [kind, depth]
			var want: Dictionary = IceDepth.reward(kind, depth)
			var run: String = _at(float(day - 1), func() -> String:
				var gs: GameStateScript = _state()
				_at_level(gs, 35)
				gs.lifts_repaired = { ZONE: [ZoneDepth.LIFT_EVERY] }
				var data: Dictionary = IceDepth.layout(SEED, depth, day)
				for find: Dictionary in data["finds"]:
					if str(find["kind"]) != kind:
						continue
					_rover_at(gs, depth, TunnelRock.at_in(data["grid"], find["cell"]))
					var credits: int = gs.credits
					var ore: int = gs.crystal_ore
					var reply: String = gs.take_find(str(find["id"]), day, HOST)
					if gs.credits - credits != int(want.get("credits", 0)) or gs.crystal_ore - ore != int(want.get("crystal_ore", 0)):
						problems.append("Depth %d %s paid %d CR and %d ore (want %s): '%s'." % [depth, kind, gs.credits - credits, gs.crystal_ore - ore, want, reply])
					break
				gs.free()
				return "")
			if run != "":
				return run
	return "
".join(problems)


## The rectangular fallback cannot be forced, so many seeds and days stand in: whichever grid
## a depth lands on, the lift, its approach and the hatch are floor and no find sits on them.
func test_depth_3_and_4_keep_the_lift_approach_and_hatch_clear_across_seeds() -> String:
	for world_seed: int in [1, 7, 99, 424242, 31337, 2026]:
		for depth: int in [3, 4]:
			for day: int in range(1, 41):
				var data: Dictionary = IceDepth.layout(world_seed, depth, day)
				var grid: PackedStringArray = data["grid"]
				var kept: Array[Vector2i] = [ZoneDepth.UP_CELL, ZoneDepth.START_CELL]
				if depth == 3:
					kept.append_array([ZoneDepth.LIFT_CELL, ZoneDepth.LIFT_CELL + Vector2i.DOWN, ZoneDepth.HATCH_CELL])
				for cell: Vector2i in kept:
					if grid[cell.y][cell.x] != ".":
						return "Seed %d depth %d day %d has rock on %s." % [world_seed, depth, day, cell]
				for find: Dictionary in data["finds"]:
					if (find["cell"] as Vector2i) in kept:
						return "Seed %d depth %d day %d has a find on %s." % [world_seed, depth, day, find["cell"]]
	return ""


func test_slick_ice_stays_on_depth_1_and_off_the_hatches_and_lift() -> String:
	var keep: Array[Vector2i] = [ZoneDepth.HATCH_CELL, ZoneDepth.LIFT_CELL, ZoneDepth.LIFT_CELL + Vector2i.DOWN]
	for depth: int in [0, 2, 3, 4]:
		for day: int in range(1, 21):
			if not IceSlick.slick_cells(SEED, depth, day).is_empty():
				return "Depth %d has slick ice." % depth
	for day: int in range(1, 61):
		for cell: Vector2i in IceSlick.slick_cells(SEED, 1, day):
			if cell in keep or IceSlick.touches([ZoneDepth.HATCH_CELL], cell):
				return "Slick ice on or beside a hatch or lift cell on day %d." % day
	return ""


# --- Re-review: broken lift, guest sync, the scene ----------------------------------------

func test_the_hub_lift_is_refused_while_the_ice_lift_is_broken() -> String:
	var gs: GameStateScript = _state()
	_at_level(gs, 35)
	_rover_at(gs, 0, ZoneDepth.lift_position(0))
	var reply: String = gs.use_lift(ZoneDepth.LIFT_EVERY, HOST)
	var problem: String = ""
	if reply == "" or gs.rover_depth != 0:
		problem = "The hub lift moved the rover with the depth 3 lift broken: '%s'." % reply
	gs.free()
	return problem


func test_a_guest_is_told_the_ice_lift_and_the_deepest_depth() -> String:
	var elapsed: float = GameClock.elapsed_days
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var open: bool = SaveGame.farm_open
	var host: GameStateScript = _state()
	var guest: GameStateScript = _state()
	var problems: Array[String] = []
	_at_level(host, 35)
	host.credits = 500
	host.crystal_ore = 10
	_rover_at(host, 0, ZoneDepth.descent_position(0))
	for depth: int in range(0, 3):
		host.rover_transforms[host.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(depth))
		host.change_depth(depth + 1)
	FarmCommands.guest = true
	guest.local_player_id = GUEST
	var joined: String = FarmSync.join(FarmSync.capture(host), guest)
	if joined != "":
		problems.append("The join was refused: %s" % joined)
	if int(guest.deepest_depth.get(ZONE, 0)) != 3 or guest.is_lift_repaired(ZONE, 3):
		problems.append("A joining guest did not get Ice Caves depth 3 with the lift broken.")
	host.rover_transforms[host.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
	if host.repair_lift() != "":
		problems.append("The host could not repair the Ice Caves lift.")
	host.rover_transforms[host.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(3))
	if host.change_depth(4) != "":
		problems.append("The host could not go on to depth 4.")
	var updated: String = FarmSync.update(FarmSync.capture(host), guest)
	if updated != "":
		problems.append("The update was refused: %s" % updated)
	if not guest.is_lift_repaired(ZONE, 3) or (guest.lifts_repaired.get(ZONE, []) as Array) != [3]:
		problems.append("The guest was not told ice_caves lifts [3].")
	if int(guest.deepest_depth.get(ZONE, 0)) != 4:
		problems.append("The guest was not told the deepest depth 4.")
	FarmCommands.guest = false
	GameClock.elapsed_days = elapsed
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	SaveGame.farm_open = open
	host.free()
	guest.free()
	return "\n".join(problems)


func _scene_free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func test_the_ice_caves_scene_builds_the_lift_and_hatch_by_depth() -> String:
	var saved_zone: String = GameState.rover_zone
	var saved_depth: int = GameState.rover_depth
	var saved_lent: bool = GameState.rover_lent
	var saved_seed: int = GameState.world_seed
	var saved_local_zone: String = ZoneDepth.local_zone
	var saved_local_depth: int = ZoneDepth.local_depth
	var saved_layout: Dictionary = ZoneDepth.local_layout.duplicate(true)
	var saved_arrive: bool = ZoneDepth.arrive_pending
	var saved_cold: Dictionary = GameState.cold_since.duplicate(true)
	var packed: PackedScene = load("res://scenes/ice_caves.tscn") as PackedScene
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var problem: String = ""
	GameState.world_seed = SEED
	GameState.rover_zone = ZONE
	GameState.rover_lent = true
	if GameState.ice_depth_problem(ZoneDepth.LIFT_EVERY) == "":
		problem = "The lab gate was open for the scene test."
	for depth: int in range(0, 5):
		if problem != "":
			break
		GameState.rover_depth = depth
		var scene: IceCaves = packed.instantiate() as IceCaves
		root.add_child(scene)
		var has_lift: bool = scene._depth_props.get_node_or_null("Lift") != null
		var has_hatch: bool = scene._depth_props.get_node_or_null("Hatch") != null
		var gate: String = scene._lift_gate()
		if has_lift != (depth == 0 or depth == 3):
			problem = "Depth %d lift prop built: %s." % [depth, has_lift]
		elif has_hatch != (depth <= 3):
			problem = "Depth %d hatch prop built: %s." % [depth, has_hatch]
		elif depth == 3 and gate != "":
			problem = "The depth 3 lift was gated going up: '%s'." % gate
		elif depth == 0 and gate == "":
			problem = "The hub lift was not gated with the lab gate shut."
		_scene_free(scene)
	GameState.rover_zone = saved_zone
	GameState.rover_depth = saved_depth
	GameState.rover_lent = saved_lent
	GameState.world_seed = saved_seed
	ZoneDepth.local_zone = saved_local_zone
	ZoneDepth.local_depth = saved_local_depth
	ZoneDepth.local_layout = saved_layout
	ZoneDepth.arrive_pending = saved_arrive
	GameState.cold_since = saved_cold
	return problem
