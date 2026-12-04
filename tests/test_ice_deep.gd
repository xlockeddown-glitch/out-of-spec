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
const ZONE: String = "ice_caves"
const GATE: String = "ice_caves_cores"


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


func test_the_gate_row_is_built_at_level_35_and_there_is_no_hatch_below_depth_one() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	if gs.lab_gate_level(GATE) != 35:
		problem = "ice_caves_cores is at level %d, not 35." % gs.lab_gate_level(GATE)
	elif IceDepth.MAX_DEPTH != 2 or not IceDepth.has_way_down(1) or IceDepth.has_way_down(2):
		problem = "Only depth 1 should have a hatch, and the caves stop at depth 2."
	else:
		_at_level(gs, 99)
		gs.rover_zone = ZONE
		gs.rover_depth = 2
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(2))
		gs.player_places[HOST] = [ZONE, 2]
		if gs.change_depth(3) == "":
			problem = "There is a way below depth 2."
	gs.free()
	return problem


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
	if IceDepth.layout(SEED, 3, 5) != {} or IceDepth.layout(SEED, 0, 5) != {}:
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
		var sent: Dictionary = gs.send_ice_core(HOST)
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
		if not gs.send_ice_core(HOST).get("ok", false):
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
	return "" if CoopSession.PROTOCOL == 75 else "The protocol is %d, not 75." % CoopSession.PROTOCOL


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
		var sent: Dictionary = gs.send_ice_core(HOST)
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
		var first: Dictionary = gs.send_ice_core(HOST)
		gs._receive_oirm_returns(int(first.get("return_day", 0)))
		GameClock.elapsed_days = 20.0
		var second: Dictionary = gs.send_ice_core(HOST)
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
