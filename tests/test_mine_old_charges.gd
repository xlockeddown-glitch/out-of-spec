extends RefCounted
## Slice 185: Abandoned Colony Mine "old charges" hazard ([ASSUMPTION]):
## deterministic charges, counts by depth, never in a rockfall/pocket room or on a find,
## find refusal within CHARGE_REACH_M (no lockout), find_problem order (lockout > rockfall >
## air > charge), make_charge_safe refusals/payout/count/per-day/per-depth, save round-trip
## and pruning, FarmSync join/update, and FarmCommands.problem argument shapes.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE := "colony_mine"


func _state(level: int = 24, lift3: bool = true) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(level)
	gs.credits = 500
	gs.crystal_ore = 20
	if lift3:
		gs.lifts_repaired = { ZONE: [3] }
	return gs


func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _rover_at(gs: GameStateScript, depth: int, at: Vector3) -> void:
	gs.rover_zone = ZONE
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	gs.player_places[HOST] = [ZONE, depth]


## First day >= `from_day` where `depth` has at least one old charge, or -1.
func _day_with_charge(depth: int, from_day: int = 1) -> int:
	for day: int in range(from_day, from_day + 60):
		var data: Dictionary = MineDepth.layout(SEED, depth, day)
		if not (data.get("charges", []) as Array).is_empty():
			return day
	return -1


func test_charge_determinism_counts_and_placement() -> String:
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		var counts: Dictionary = {}
		var days: int = 40
		for day: int in range(1, days + 1):
			var a: Dictionary = MineDepth.layout(SEED, depth, day)
			var b: Dictionary = MineDepth.layout(SEED, depth, day)
			if var_to_str(a.get("charges")) != var_to_str(b.get("charges")):
				return "Depth %d day %d charges are not deterministic." % [depth, day]
			var charges: Array = a.get("charges", [])
			var blocked_rooms: Array[int] = []
			for fall: Dictionary in a.get("rockfalls", []):
				blocked_rooms.append(int(fall["room"]))
			var air_room: int = int((a.get("bad_air", {}) as Dictionary).get("room", -2))
			var find_cells: Array[Vector2i] = []
			for find: Dictionary in a.get("finds", []):
				find_cells.append(find["cell"])
			var charge_cells: Array[Vector2i] = []
			var has_open_room: bool = false
			for i: int in MineDepth.ROOMS.size():
				if not i in blocked_rooms and i != air_room:
					has_open_room = true
			if depth == MineDepth.ALL_BLOCKED_AT and not charges.is_empty():
				return "Depth %d day %d placed charges when every room is blocked." % [depth, day]
			if depth <= 2 and charges.size() > 1:
				return "Depth %d day %d placed %d charges, max 1." % [depth, day, charges.size()]
			if depth >= MineDepth.CHARGE_DEEP_FROM and has_open_room and (charges.size() < 1 or charges.size() > 2):
				return "Depth %d day %d placed %d charges, expected 1-2." % [depth, day, charges.size()]
			if not has_open_room and not charges.is_empty():
				return "Depth %d day %d placed charges with no open non-pocket room." % [depth, day]
			counts[charges.size()] = true
			for charge: Dictionary in charges:
				var room: int = int(charge["room"])
				var cell: Vector2i = charge["cell"]
				if room < 0 or room >= MineDepth.ROOMS.size():
					return "Depth %d day %d charge %s has invalid room %d." % [depth, day, charge["id"], room]
				if room in blocked_rooms:
					return "Depth %d day %d charge landed in rockfall room %d." % [depth, day, room]
				if room == air_room:
					return "Depth %d day %d charge landed in bad-air pocket room %d." % [depth, day, room]
				if not MineDepth.ROOMS[room].has_point(cell):
					return "Depth %d day %d charge cell %s is outside room %d." % [depth, day, str(cell), room]
				if a["grid"][cell.y][cell.x] != ".":
					return "Depth %d day %d charge cell %s is not floor." % [depth, day, str(cell)]
				if cell in find_cells:
					return "Depth %d day %d charge landed on a find cell %s." % [depth, day, str(cell)]
				if cell in charge_cells:
					return "Depth %d day %d two charges share cell %s." % [depth, day, str(cell)]
				charge_cells.append(cell)
		if depth <= 2 and (not counts.has(0) or not counts.has(1)):
			return "Depth %d should vary between 0 and 1 charges (%s)." % [depth, str(counts.keys())]
		if depth == 3 and (not counts.has(1) or not counts.has(2)):
			return "Depth 3 should vary between 1 and 2 charges (%s)." % str(counts.keys())
	return ""


func test_find_refusal_near_unsafe_charge_allowed_once_safe_and_no_lockout() -> String:
	var day: int = _day_with_charge(1)
	if day < 0:
		return "No old charge found at depth 1."
	var base_layout: Dictionary = MineDepth.layout(SEED, 1, day)
	var charge: Dictionary = base_layout["charges"][0]
	var charge_cell: Vector2i = charge["cell"]
	var charge_pos: Vector3 = MineDepth.charge_position(charge)
	# Pick a find cell in the same room within CHARGE_REACH_M (3.0 m) of the charge.
	# Since 1 cell is 3.0 m, an adjacent cell is within 3.0 m.
	var near_cell := Vector2i(-1, -1)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var candidate: Vector2i = charge_cell + step
		if MineDepth.ROOMS[int(charge["room"])].has_point(candidate):
			near_cell = candidate
			break
	if near_cell == Vector2i(-1, -1):
		return "Could not find an adjacent cell in the charge room."
	var synthetic: Dictionary = {
		"finds": [{ "id": "f0", "room": int(charge["room"]), "cell": near_cell }],
		"rockfalls": [],
		"bad_air": {},
		"charges": [{ "id": "c0", "room": int(charge["room"]), "cell": charge_cell, "safe": false }],
	}
	if MineDepth.charge_problem(synthetic, "f0") != MineDepth.CHARGE_REFUSAL_TEXT:
		return "Adjacent find was not refused by unsafe charge."
	# Farther than CHARGE_REACH_M is allowed.
	var far_cell: Vector2i = charge_cell + Vector2i(2, 0)
	synthetic["finds"][0]["cell"] = far_cell
	if MineDepth.charge_problem(synthetic, "f0") != "":
		return "Find > CHARGE_REACH_M away was refused."
	# Safe charge allows adjacent find.
	synthetic["finds"][0]["cell"] = near_cell
	synthetic["charges"][0]["safe"] = true
	if MineDepth.charge_problem(synthetic, "f0") != "":
		return "Safe charge still refused adjacent find."
	# Now test through GameState.take_find on a real layout find if one is within reach,
	# or verify no lockout is set when take_find hits an unsafe charge.
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		# Find a day/depth where a real find is within CHARGE_REACH_M of an unsafe charge.
		var hit_day: int = -1
		var hit_depth: int = 1
		var hit_find: Dictionary = {}
		var hit_charge: Dictionary = {}
		var hit_data: Dictionary = {}
		for d: int in [1, 2, 3]:
			for dy: int in range(1, 80):
				var data: Dictionary = MineDepth.layout(SEED, d, dy)
				for ch: Dictionary in data.get("charges", []):
					var cpos: Vector3 = MineDepth.charge_position(ch)
					for f: Dictionary in data.get("finds", []):
						var fpos: Vector3 = TunnelRock.at_in(data["grid"], f["cell"])
						if Vector2(cpos.x - fpos.x, cpos.z - fpos.z).length() <= MineDepth.CHARGE_REACH_M:
							hit_day = dy
							hit_depth = d
							hit_find = f
							hit_charge = ch
							hit_data = data
							break
					if hit_day >= 0:
						break
				if hit_day >= 0:
					break
			if hit_day >= 0:
				break
		if hit_day < 0:
			problems.append("No real layout had a find within CHARGE_REACH_M of a charge.")
			gs.free()
			return ""
		GameClock.elapsed_days = float(hit_day - 1) + 0.25
		_rover_at(gs, hit_depth, TunnelRock.at_in(hit_data["grid"], hit_find["cell"]))
		var refused: String = gs.take_find(str(hit_find["id"]), hit_day, HOST)
		if refused != MineDepth.CHARGE_REFUSAL_TEXT:
			problems.append("Expected charge refusal, got '%s'." % refused)
		if not gs.bad_air_until.is_empty():
			problems.append("Charge refusal must not set a bad_air_until lockout.")
		# Make it safe, then take_find succeeds.
		_rover_at(gs, hit_depth, MineDepth.charge_position(hit_charge))
		if gs.make_charge_safe(str(hit_charge["id"]), hit_day, HOST) != "":
			problems.append("make_charge_safe failed.")
		_rover_at(gs, hit_depth, TunnelRock.at_in(hit_data["grid"], hit_find["cell"]))
		var after: String = gs.take_find(str(hit_find["id"]), hit_day, HOST)
		if after != "" and not MineDepth.is_case_fallback_reply(after):
			problems.append("Find after make_charge_safe failed: '%s'." % after)
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_find_problem_order_lockout_rockfall_air_charge() -> String:
	var layout: Dictionary = {
		"finds": [{ "id": "f0", "room": 2, "cell": Vector2i(1, 1) }],
		"rockfalls": [{ "room": 2, "shored": false }],
		"bad_air": { "id": "a0", "room": 2, "cleared": false },
		"charges": [{ "id": "c0", "room": 2, "cell": Vector2i(1, 1), "safe": false }],
	}
	var blocked: String = MineDepth.blocked_problem(layout, "f0")
	if not MineDepth.find_problem(layout, "f0", 2.0, 1.0).begins_with("Still catching your breath ("):
		return "Lockout did not beat rockfall/air/charge."
	if MineDepth.find_problem(layout, "f0", 0.0, 1.0) != blocked:
		return "Rockfall did not beat air/charge."
	layout["rockfalls"] = [{ "room": 2, "shored": true }]
	if MineDepth.find_problem(layout, "f0", 0.0, 1.0) != MineDepth.AIR_REFUSAL_TEXT:
		return "Bad air did not beat charge."
	layout["bad_air"]["cleared"] = true
	if MineDepth.find_problem(layout, "f0", 0.0, 1.0) != MineDepth.CHARGE_REFUSAL_TEXT:
		return "Charge did not refuse once rockfall and air were cleared."
	layout["charges"][0]["safe"] = true
	if MineDepth.find_problem(layout, "f0", 0.0, 1.0) != "":
		return "Find was still refused once all hazards were cleared."
	return ""


func test_make_charge_safe_refusals_payout_count_and_per_day_depth() -> String:
	var day: int = -1
	for d: int in range(1, 60):
		if not (MineDepth.layout(SEED, 1, d).get("charges", []) as Array).is_empty() and not (MineDepth.layout(SEED, 3, d).get("charges", []) as Array).is_empty():
			day = d
			break
	if day < 0:
		return "No day with charges at both depth 1 and depth 3."
	var data1: Dictionary = MineDepth.layout(SEED, 1, day)
	var data3: Dictionary = MineDepth.layout(SEED, 3, day)
	var c1: Dictionary = data1["charges"][0]
	var c3: Dictionary = data3["charges"][0]
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		var pos1: Vector3 = MineDepth.charge_position(c1)
		_rover_at(gs, 1, pos1)
		if gs.make_charge_safe(str(c1["id"]), day - 1, HOST) == "":
			problems.append("Accepted stale layout_day.")
		if gs.make_charge_safe("c9", day, HOST) == "":
			problems.append("Accepted non-existent charge.")
		_rover_at(gs, 1, pos1 + Vector3(30.0, 0.0, 0.0))
		if gs.make_charge_safe(str(c1["id"]), day, HOST) == "":
			problems.append("Accepted charge from too far.")
		_rover_at(gs, 1, pos1)
		var credits_before: int = gs.credits
		var count_before: int = int(gs.action_counts.get(HOST, {}).get(MineDepth.CHARGE_COUNT, {}).get("count", 0))
		var find_before: int = int(gs.action_counts.get(HOST, {}).get("find:%s:%s" % [ZONE, MineDepth.CHARGE_FIND_KIND], {}).get("count", 0))
		if gs.make_charge_safe(str(c1["id"]), day, HOST) != "":
			problems.append("Failed to make depth-1 charge safe.")
		if gs.credits != credits_before + 12:
			problems.append("Depth 1 payout was %d, expected 12." % (gs.credits - credits_before))
		if int(gs.action_counts.get(HOST, {}).get(MineDepth.CHARGE_COUNT, {}).get("count", 0)) != count_before + 1:
			problems.append("make_charge_safe action count did not increment.")
		if int(gs.action_counts.get(HOST, {}).get("find:%s:%s" % [ZONE, MineDepth.CHARGE_FIND_KIND], {}).get("count", 0)) != find_before + 1:
			problems.append("old_charges find action count did not increment.")
		# Already safe refusal pays nothing.
		if gs.make_charge_safe(str(c1["id"]), day, HOST) == "" or gs.credits != credits_before + 12:
			problems.append("Made same charge safe twice or paid twice.")
		# Depth 3 is still unsafe (per-depth storage) and pays 12 * 3 = 36.
		if not MineDepth.charges_safe_today(gs.charges_safe, day, 3).is_empty():
			problems.append("Making depth 1 safe affected depth 3.")
		_rover_at(gs, 3, MineDepth.charge_position(c3))
		if gs.make_charge_safe(str(c3["id"]), day, HOST) != "":
			problems.append("Failed to make depth-3 charge safe.")
		if gs.credits != credits_before + 12 + 36:
			problems.append("Depth 3 payout was %d, expected 36." % (gs.credits - credits_before - 12))
		# Next day resets.
		if not MineDepth.charges_safe_today(gs.charges_safe, day + 1, 1).is_empty():
			problems.append("Safe charge persisted into next day.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_save_round_trip_pruning_and_validation() -> String:
	var day: int = 4
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		gs.charges_safe = ZoneDepth.with_taken(gs.charges_safe, ZONE, day, MineDepth.storage_id(2, "c0"))
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "":
			problems.append("Saved farm was refused.")
		if MineDepth.charges_safe_today(back.charges_safe, day, 2) != ["c0"]:
			problems.append("charges_safe did not survive save round-trip.")
		# Past-day entry dropped on save and load.
		gs.charges_safe = ZoneDepth.with_taken({}, ZONE, day - 1, MineDepth.storage_id(1, "c0"))
		var pruned_save: Dictionary = gs.farm_to_dict()
		if (pruned_save["charges_safe"] as Dictionary).has(ZONE):
			problems.append("Past-day charges_safe entry was saved.")
		var stale: Dictionary = gs.farm_to_dict()
		stale["charges_safe"] = ZoneDepth.with_taken({}, ZONE, day - 1, MineDepth.storage_id(1, "c0"))
		if back.farm_from_dict(stale) != "" or (back.charges_safe as Dictionary).has(ZONE):
			problems.append("Past-day charges_safe entry survived load.")
		# Old save without charges_safe resets cleanly.
		back.charges_safe = ZoneDepth.with_taken({}, ZONE, day, MineDepth.storage_id(2, "c0"))
		var old: Dictionary = gs.farm_to_dict()
		old.erase("charges_safe")
		if back.farm_from_dict(old) != "" or not MineDepth.charges_safe_today(back.charges_safe, day, 2).is_empty():
			problems.append("Old save without charges_safe was refused or did not reset.")
		# Invalid id and wrong-zone key rejection.
		var bad_id: Dictionary = gs.farm_to_dict()
		bad_id["charges_safe"] = { ZONE: { "day": day, "ids": ["c9"] } }
		if gs.farm_dict_problem(bad_id) == "":
			problems.append("Invalid charges_safe id was accepted.")
		var wrong_zone: Dictionary = gs.farm_to_dict()
		wrong_zone["charges_safe"] = { "ice_caves": { "day": day, "ids": [MineDepth.storage_id(1, "c0")] } }
		if gs.farm_dict_problem(wrong_zone) == "":
			problems.append("Wrong-zone charges_safe key was accepted.")
		back.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_farmsync_and_guest_command_path() -> String:
	if not &"make_charge_safe" in FarmCommands.ACTIONS or not &"make_charge_safe" in FarmCommands.BELOW_ONLY:
		return "make_charge_safe missing from FarmCommands lists."
	if not "charges_safe" in FarmSync.SHOWN_BY[&"mine_changed"]:
		return "charges_safe missing from FarmSync.SHOWN_BY[mine_changed]."
	var day: int = _day_with_charge(1)
	if day < 0:
		return "No old charge found at depth 1."
	var data: Dictionary = MineDepth.layout(SEED, 1, day)
	var charge: Dictionary = data["charges"][0]
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var host: GameStateScript = _state()
		var guest: GameStateScript = _state()
		guest.local_player_id = GUEST
		var commands: Node = CommandsScript.new()
		commands.state = host
		_rover_at(host, 1, MineDepth.charge_position(charge))
		host.player_places[GUEST] = [ZONE, 1]
		if commands.execute(GUEST, &"make_charge_safe", [str(charge["id"]), day]) != "":
			problems.append("Guest make_charge_safe failed.")
		FarmCommands.guest = true
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("FarmSync.join failed.")
		if MineDepth.charges_safe_today(guest.charges_safe, day, 1) != [str(charge["id"])]:
			problems.append("Late-joiner did not receive charges_safe.")
		FarmCommands.guest = false
		var day3: int = _day_with_charge(3, day)
		if day3 >= 0:
			var charge3: Dictionary = MineDepth.layout(SEED, 3, day3)["charges"][0]
			GameClock.elapsed_days = float(day3 - 1) + 0.25
			_rover_at(host, 3, MineDepth.charge_position(charge3))
			host.player_places[GUEST] = [ZONE, 3]
			var heard: Array[int] = [0]
			guest.mine_changed.connect(func() -> void: heard[0] += 1)
			commands.execute(GUEST, &"make_charge_safe", [str(charge3["id"]), day3])
			FarmCommands.guest = true
			if FarmSync.update(FarmSync.capture(host), guest) != "" or MineDepth.charges_safe_today(guest.charges_safe, day3, 3) != [str(charge3["id"])] or heard[0] < 1:
				problems.append("FarmSync.update did not sync charges_safe or emit mine_changed.")
			FarmCommands.guest = false
		commands.free()
		host.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_guest_command_argument_shapes() -> String:
	var commands: Node = CommandsScript.new()
	var problems: Array[String] = []
	if commands.problem(&"make_charge_safe", ["c0", 3]) != "":
		problems.append("make_charge_safe with (id, day) was refused.")
	for bad: Array in [[], ["c0"], [3, "c0"], [3, 3], ["c0", "3"], ["c0", 3, 4], ["c0", 3.5]]:
		if commands.problem(&"make_charge_safe", bad) == "":
			problems.append("make_charge_safe accepted %s." % str(bad))
	commands.free()
	return "\n".join(problems)
