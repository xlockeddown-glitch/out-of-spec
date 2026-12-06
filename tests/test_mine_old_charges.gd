extends RefCounted
## Slice 185: Abandoned Colony Mine "old charges" hazard ([ASSUMPTION]):
## deterministic charges, counts by depth (1-2 at every depth 3 to 6), never in a rockfall room, on the pocket cell or on a find,
## find refusal within CHARGE_REACH_CELLS (Chebyshev, no lockout), find_problem order (lockout > rockfall >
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
		var days: int = 120
		for day: int in range(1, days + 1):
			var a: Dictionary = MineDepth.layout(SEED, depth, day)
			var b: Dictionary = MineDepth.layout(SEED, depth, day)
			if var_to_str(a.get("charges")) != var_to_str(b.get("charges")):
				return "Depth %d day %d charges are not deterministic." % [depth, day]
			var charges: Array = a.get("charges", [])
			var blocked_rooms: Array[int] = []
			for fall: Dictionary in a.get("rockfalls", []):
				blocked_rooms.append(int(fall["room"]))
			var find_cells: Array[Vector2i] = []
			for find: Dictionary in a.get("finds", []):
				find_cells.append(find["cell"])
			var charge_cells: Array[Vector2i] = []
			var pocket_cell := Vector2i(-1, -1)
			if not (a.get("bad_air", {}) as Dictionary).is_empty():
				pocket_cell = a["bad_air"]["cell"]
			if depth < MineDepth.CHARGE_DEEP_FROM and charges.size() > 1:
				return "Depth %d day %d placed %d charges, max 1." % [depth, day, charges.size()]
			if depth >= MineDepth.CHARGE_DEEP_FROM and (charges.size() < 1 or charges.size() > 2):
				return "Depth %d day %d placed %d charges, expected 1-2." % [depth, day, charges.size()]
			counts[charges.size()] = true
			for charge: Dictionary in charges:
				var room: int = int(charge["room"])
				var cell: Vector2i = charge["cell"]
				if room < -1 or room >= MineDepth.ROOMS.size():
					return "Depth %d day %d charge %s has invalid room %d." % [depth, day, charge["id"], room]
				if room == -1:
					# Corridor fallback: only when no side room is open, on carved floor off the landing.
					if blocked_rooms.size() < MineDepth.ROOMS.size() and depth < MineDepth.ALL_BLOCKED_AT:
						return "Depth %d day %d used a corridor with a side room free." % [depth, day]
					var in_carve: bool = false
					for area: Rect2i in MineDepth.CARVES:
						if area != MineDepth.LANDING and area.has_point(cell):
							in_carve = true
					for room_rect: Rect2i in MineDepth.ROOMS:
						if room_rect.has_point(cell):
							return "Depth %d day %d corridor charge cell %s is inside a room rect." % [depth, day, str(cell)]
					for fall: Dictionary in a["rockfalls"]:
						var fcell: Vector2i = fall["cell"]
						if maxi(absi(cell.x - fcell.x), absi(cell.y - fcell.y)) <= 1:
							return "Depth %d day %d corridor charge %s is on or beside a rockfall marker." % [depth, day, str(cell)]
					if not in_carve or MineDepth.LANDING.has_point(cell) or cell in ZoneDepth._kept_clear(depth):
						return "Depth %d day %d corridor charge cell %s is not a plain corridor cell." % [depth, day, str(cell)]
				else:
					if room in blocked_rooms:
						return "Depth %d day %d charge landed in rockfall room %d." % [depth, day, room]
					if not MineDepth.ROOMS[room].has_point(cell):
						return "Depth %d day %d charge cell %s is outside room %d." % [depth, day, str(cell), room]
				if cell == pocket_cell:
					return "Depth %d day %d charge sits on the bad-air pocket cell." % [depth, day]
				if cell == ZoneDepth.START_CELL or cell == ZoneDepth.UP_CELL:
					return "Depth %d day %d charge sits on the start or the way up." % [depth, day]
				if a["grid"][cell.y][cell.x] != ".":
					return "Depth %d day %d charge cell %s is not floor." % [depth, day, str(cell)]
				if cell in find_cells:
					return "Depth %d day %d charge landed on a find cell %s." % [depth, day, str(cell)]
				if cell in charge_cells:
					return "Depth %d day %d two charges share cell %s." % [depth, day, str(cell)]
				charge_cells.append(cell)
		if depth < MineDepth.CHARGE_DEEP_FROM and (not counts.has(0) or not counts.has(1)):
			return "Depth %d should vary between 0 and 1 charges (%s)." % [depth, str(counts.keys())]
		if depth >= MineDepth.CHARGE_DEEP_FROM and (not counts.has(1) or not counts.has(2)):
			return "Depth %d should vary between 1 and 2 charges (%s)." % [depth, str(counts.keys())]
	return ""


func test_charges_do_not_depend_on_shoring_or_cleared_air() -> String:
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		for day: int in range(1, 41):
			var plain: Dictionary = MineDepth.layout(SEED, depth, day)
			var all_shored: Array = []
			for fall: Dictionary in plain["rockfalls"]:
				all_shored.append(str(fall["id"]))
			var cleared: Array = [MineDepth.BAD_AIR_ID]
			var variants: Array[Dictionary] = [
				MineDepth.layout(SEED, depth, day, all_shored),
				MineDepth.layout(SEED, depth, day, [], cleared),
				MineDepth.layout(SEED, depth, day, all_shored, cleared),
				MineDepth.layout(SEED, depth, day, all_shored, cleared, ["c0", "c1"]),
			]
			for v: Dictionary in variants:
				var a: Array = plain["charges"]
				var b: Array = v["charges"]
				if a.size() != b.size():
					return "Depth %d day %d charge count changed with shoring or air." % [depth, day]
				for i: int in a.size():
					if a[i]["id"] != b[i]["id"] or a[i]["cell"] != b[i]["cell"] or a[i]["room"] != b[i]["room"]:
						return "Depth %d day %d charge %s moved with shoring or air." % [depth, day, a[i]["id"]]
			if not (plain["rockfalls"] as Array).is_empty():
				if bool(plain["rockfalls"][0]["shored"]):
					return "Depth %d day %d plain rockfall 0 started shored." % [depth, day]
				var one: Array = [str(plain["rockfalls"][0]["id"])]
				var partial: Dictionary = MineDepth.layout(SEED, depth, day, one)
				if partial["rockfalls"].size() != plain["rockfalls"].size():
					return "Depth %d day %d shoring one fall changed the rockfalls list." % [depth, day]
				if not bool(partial["rockfalls"][0]["shored"]):
					return "Depth %d day %d shoring one fall did not mark it shored." % [depth, day]
				for i: int in (plain["rockfalls"] as Array).size():
					if i > 0 and bool(partial["rockfalls"][i]["shored"]):
						return "Depth %d day %d shoring fall 0 also shored fall %d." % [depth, day, i]
					if partial["rockfalls"][i]["cell"] != plain["rockfalls"][i]["cell"]:
						return "Depth %d day %d shoring moved a rockfall cell." % [depth, day, i]
				for fall: Dictionary in variants[0]["rockfalls"]:
					if not bool(fall["shored"]):
						return "Depth %d day %d all_shored left fall %s unshored." % [depth, day, fall["id"]]
				var pc: Array = partial["charges"]
				if pc.size() != (plain["charges"] as Array).size():
					return "Depth %d day %d charge count changed when one fall was shored." % [depth, day]
				for i: int in pc.size():
					if pc[i]["id"] != plain["charges"][i]["id"] or pc[i]["cell"] != plain["charges"][i]["cell"]:
						return "Depth %d day %d charge %s moved when one fall was shored." % [depth, day, pc[i]["id"]]
			for i: int in (plain["charges"] as Array).size():
				if bool(variants[3]["charges"][i]["safe"]) != true or bool(plain["charges"][i]["safe"]):
					return "Depth %d day %d: only the safe flag should flip." % [depth, day]
	return ""


func test_find_refusal_near_unsafe_charge_allowed_once_safe_and_no_lockout() -> String:
	var day: int = _day_with_charge(1)
	if day < 0:
		return "No old charge found at depth 1."
	var base_layout: Dictionary = MineDepth.layout(SEED, 1, day)
	var charge: Dictionary = base_layout["charges"][0]
	var charge_cell: Vector2i = charge["cell"]
	var charge_pos: Vector3 = MineDepth.charge_position(charge)
	# Reach is in cells (Chebyshev <= CHARGE_REACH_CELLS): orthogonal and diagonal neighbours count.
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
	var diagonal: Vector2i = charge_cell + Vector2i(1, 1)
	synthetic["finds"][0]["cell"] = diagonal
	if MineDepth.charge_problem(synthetic, "f0") != MineDepth.CHARGE_REFUSAL_TEXT:
		return "Diagonal neighbour find was not refused by unsafe charge."
	# Two cells away is allowed.
	var far_cell: Vector2i = charge_cell + Vector2i(2, 0)
	synthetic["finds"][0]["cell"] = far_cell
	if MineDepth.charge_problem(synthetic, "f0") != "":
		return "Find two cells away was refused."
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
		# Find a day/depth where a real find is within CHARGE_REACH_CELLS of an unsafe charge.
		var hit_day: int = -1
		var hit_depth: int = 1
		var hit_find: Dictionary = {}
		var hit_charge: Dictionary = {}
		var hit_data: Dictionary = {}
		for d: int in [1, 2, 3]:
			for dy: int in range(1, 80):
				var data: Dictionary = MineDepth.layout(SEED, d, dy)
				for ch: Dictionary in data.get("charges", []):
					var cc: Vector2i = ch["cell"]
					for f: Dictionary in data.get("finds", []):
						var fc: Vector2i = f["cell"]
						var pocket: Dictionary = data.get("bad_air", {})
						if not pocket.is_empty() and int(pocket["room"]) == int(f["room"]):
							continue  # the air refusal would come first
						if maxi(absi(cc.x - fc.x), absi(cc.y - fc.y)) <= MineDepth.CHARGE_REACH_CELLS:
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
			problems.append("No real layout had a find within CHARGE_REACH_CELLS of a charge.")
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
		var hit_cell: Vector2i = hit_find["cell"]
		for ch2: Dictionary in hit_data["charges"]:
			var c2: Vector2i = ch2["cell"]
			if maxi(absi(c2.x - hit_cell.x), absi(c2.y - hit_cell.y)) > MineDepth.CHARGE_REACH_CELLS:
				continue
			_rover_at(gs, hit_depth, MineDepth.charge_position(ch2))
			if gs.make_charge_safe(str(ch2["id"]), hit_day, HOST) != "":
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
		if gs.make_charge_safe(str(c1["id"]), day - 1, HOST) != "That was yesterday's floor. Look again.":
			problems.append("Stale layout_day refusal text is wrong.")
		if gs.make_charge_safe("c9", day, HOST) != "There is no old charge 'c9' here today.":
			problems.append("Unknown charge refusal text is wrong.")
		_rover_at(gs, 1, pos1 + Vector3(30.0, 0.0, 0.0))
		if gs.make_charge_safe(str(c1["id"]), day, HOST) != "The rover is too far from that old charge.":
			problems.append("Too-far refusal text is wrong.")
		_rover_at(gs, 0, pos1)
		if gs.make_charge_safe(str(c1["id"]), day, HOST) != "Old charges are below the Colony Mine's hub, where the rover is.":
			problems.append("Hub-depth refusal text is wrong.")
		_rover_at(gs, 1, pos1)
		gs.rover_zone = "lava_tubes"
		if gs.make_charge_safe(str(c1["id"]), day, HOST) != "Old charges are below the Colony Mine's hub, where the rover is.":
			problems.append("Wrong-zone refusal text is wrong.")
		_rover_at(gs, 1, pos1)
		gs.player_places[HOST] = [ZONE, 2]
		if gs.make_charge_safe(str(c1["id"]), day, HOST) != "Old charges are below the Colony Mine's hub, where the rover is.":
			problems.append("Different-depth refusal text is wrong.")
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
		if gs.make_charge_safe(str(c1["id"]), day, HOST) != "That old charge is safe already." or gs.credits != credits_before + 12:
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
		if day3 < 0:
			problems.append("No day with a depth-3 charge found.")
		else:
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


func test_depth_six_corridor_charge_pays_72_and_draws() -> String:
	var problems: Array[String] = []
	var checked: int = 0
	for day: int in range(1, 30):
		var data: Dictionary = MineDepth.layout(SEED, 6, day)
		for charge: Dictionary in data["charges"]:
			if int(charge["room"]) != -1:
				problems.append("Depth 6 day %d charge %s is not a corridor charge." % [day, charge["id"]])
		if checked > 0 or (data["charges"] as Array).is_empty():
			continue
		checked += 1
		var charge: Dictionary = data["charges"][0]
		var run: String = _at(float(day - 1) + 0.25, func() -> String:
			var gs: GameStateScript = _state()
			var credits: int = gs.credits
			_rover_at(gs, 6, MineDepth.charge_position(charge))
			if gs.make_charge_safe(str(charge["id"]), day, HOST) != "":
				problems.append("Depth 6 make_charge_safe failed with the gate open.")
			if gs.credits != credits + 72:
				problems.append("Depth 6 payout was %d, expected 72." % (gs.credits - credits))
			var shut: GameStateScript = _state(1, false)
			_rover_at(shut, 6, MineDepth.charge_position(charge))
			if shut.make_charge_safe(str(charge["id"]), day, HOST) != shut.mine_deep_problem() or shut.mine_deep_problem() == "" or shut.credits != 500:
				problems.append("Depth 6 charge was made safe with the mine_deep gate shut.")
			shut.free()
			# A find at depth 6 with a corridor charge present: the other consumer of room -1.
			var fresh: GameStateScript = _state()
			var open_find: Dictionary = {}
			for f: Dictionary in data["finds"]:
				if MineDepth.find_problem(data, str(f["id"]), 0.0, 1.0) == "":
					open_find = f
					break
			if open_find.is_empty():
				problems.append("Depth 6 day %d has no find free of every hazard." % day)
			else:
				_rover_at(fresh, 6, TunnelRock.at_in(data["grid"], open_find["cell"]))
				var took: String = fresh.take_find(str(open_find["id"]), day, HOST)
				if took != "":
					problems.append("Depth 6 take_find with a corridor charge present failed: '%s'." % took)
			fresh.free()
			gs.free()
			return "")
		if run != "":
			return run
		var mine: Node = (load("res://scripts/world/colony_mine.gd") as GDScript).new()
		mine.set("_charges", Node3D.new())
		mine.call("_draw_charge", charge)
		var holder: Node = mine.get("_charges")
		if holder.get_child_count() != 1:
			problems.append("Drawing a depth 6 charge made %d nodes." % holder.get_child_count())
		else:
			if not (holder.get_child(0) as Node3D).position.is_equal_approx(MineDepth.charge_position(charge)):
				problems.append("A depth 6 charge is drawn at %s, not %s." % [(holder.get_child(0) as Node3D).position, MineDepth.charge_position(charge)])
			var stack: Array[Node] = [holder.get_child(0)]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is CollisionObject3D or n is CollisionShape3D:
					problems.append("A drawn charge has a collider.")
				stack.append_array(n.get_children())
		holder.free()
		mine.free()
	if checked == 0:
		problems.append("No depth 6 day with a charge in 29 days.")
	return "\n".join(problems)


func test_charge_and_fan_prompts_both_reachable_in_the_pocket_room() -> String:
	for depth: int in [4, 5]:
		var days_checked: int = 0
		for day: int in range(1, 60):
			var data: Dictionary = MineDepth.layout(SEED, depth, day)
			var pocket: Dictionary = data["bad_air"]
			if pocket.is_empty() or (data["charges"] as Array).is_empty():
				continue
			var rect: Rect2i = MineDepth.ROOMS[int(pocket["room"])]
			var kinds: Dictionary = {}
			for cell: Vector2i in ZoneDepth._floor_cells(data["grid"], rect):
				var at: Vector3 = TunnelRock.at_in(data["grid"], cell)
				kinds[MineDepth.hazard_kind(false, MineDepth.pocket_in_reach(data, at), MineDepth.charge_in_reach(data, at) != "")] = true
			if not kinds.has("charge") or not kinds.has("bad_air"):
				return "Depth %d day %d: the pocket room does not offer both prompts (%s)." % [depth, day, str(kinds.keys())]
			var cleared_air: Dictionary = MineDepth.layout(SEED, depth, day, [], [MineDepth.BAD_AIR_ID])
			for cell: Vector2i in ZoneDepth._floor_cells(cleared_air["grid"], rect):
				var at: Vector3 = TunnelRock.at_in(cleared_air["grid"], cell)
				if MineDepth.pocket_in_reach(cleared_air, at):
					return "Depth %d day %d: pocket_in_reach stayed true after clearing bad air." % [depth, day]
			days_checked += 1
		if days_checked < 10:
			return "Depth %d had only %d days with a pocket and a charge." % [depth, days_checked]
	if MineDepth.hazard_kind(true, true, true) != "rockfall" or MineDepth.hazard_kind(false, true, true) != "bad_air" or MineDepth.hazard_kind(false, false, true) != "charge" or MineDepth.hazard_kind(false, false, false) != "":
		return "hazard_kind priority is not rockfall, bad air, charge."
	return ""


func test_real_make_safe_saves_prunes_and_counts_per_player() -> String:
	var day: int = _day_with_charge(1, 3)
	if day < 0:
		return "No day with a depth-1 charge."
	var data: Dictionary = MineDepth.layout(SEED, 1, day)
	var charge: Dictionary = data["charges"][0]
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		var commands: Node = CommandsScript.new()
		commands.state = gs
		# A stale entry from yesterday is pruned by make_charge_safe.
		gs.charges_safe = ZoneDepth.with_taken({}, ZONE, day - 1, MineDepth.storage_id(2, "c0"))
		_rover_at(gs, 1, MineDepth.charge_position(charge))
		gs.player_places[GUEST] = [ZONE, 1]
		if commands.execute(GUEST, &"make_charge_safe", [str(charge["id"]), day]) != "":
			problems.append("Guest make_charge_safe failed.")
		if not MineDepth.charges_safe_today(gs.charges_safe, day, 2).is_empty() or (gs.charges_safe[ZONE] as Dictionary).get("day", -1) != day:
			problems.append("make_charge_safe did not prune yesterday's entry.")
		if int(gs.action_counts.get(GUEST, {}).get(MineDepth.CHARGE_COUNT, {}).get("count", 0)) != 1:
			problems.append("The guest's make_charge_safe count is not 1.")
		if int(gs.action_counts.get(HOST, {}).get(MineDepth.CHARGE_COUNT, {}).get("count", 0)) != 0:
			problems.append("The guest's make_charge_safe was counted for the host.")
		# Real save round-trip after a real make_charge_safe passes farm_dict_problem.
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		if gs.farm_dict_problem(saved) != "":
			problems.append("Save after make_charge_safe fails farm_dict_problem: %s" % gs.farm_dict_problem(saved))
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "" or MineDepth.charges_safe_today(back.charges_safe, day, 1) != [str(charge["id"])]:
			problems.append("Real make_charge_safe did not survive the save round-trip.")
		for who: String in [GUEST, HOST]:
			if int(back.action_counts.get(who, {}).get(MineDepth.CHARGE_COUNT, {}).get("count", 0)) != int(gs.action_counts.get(who, {}).get(MineDepth.CHARGE_COUNT, {}).get("count", 0)):
				problems.append("%s's make_charge_safe count changed over save." % who)
		# The manager is not counted.
		var mgr: GameStateScript = _state()
		_rover_at(mgr, 1, MineDepth.charge_position(charge))
		mgr.player_places[GameStateScript.MANAGER_ID] = [ZONE, 1]
		if mgr.make_charge_safe(str(charge["id"]), day, GameStateScript.MANAGER_ID) != "":
			problems.append("Manager make_charge_safe failed.")
		if mgr.action_counts.has(GameStateScript.MANAGER_ID) and (mgr.action_counts[GameStateScript.MANAGER_ID] as Dictionary).has(MineDepth.CHARGE_COUNT):
			problems.append("The manager's make_charge_safe was counted.")
		mgr.free()
		# take_find prunes a stale entry too (robust bounded search over days and seeds).
		var taker: GameStateScript = _state()
		var find_seed: int = SEED
		var find_day: int = -1
		var find_data: Dictionary = {}
		var find: Dictionary = {}
		for candidate_seed: int in [SEED, SEED + 1, 7, 13]:
			for candidate_day: int in range(day, day + 60):
				var candidate_data: Dictionary = MineDepth.layout(candidate_seed, 1, candidate_day)
				for f: Dictionary in candidate_data["finds"]:
					if MineDepth.find_problem(candidate_data, str(f["id"]), 0.0, 1.0) == "":
						find_seed = candidate_seed
						find_day = candidate_day
						find_data = candidate_data
						find = f
						break
				if find_day >= 0:
					break
			if find_day >= 0:
				break
		if find.is_empty():
			problems.append("No hazard-free find at depth 1 across bounded days/seeds.")
		else:
			taker.set_world_seed(find_seed)
			GameClock.elapsed_days = float(find_day - 1) + 0.25
			taker.charges_safe = ZoneDepth.with_taken({}, ZONE, find_day - 1, MineDepth.storage_id(2, "c0"))
			_rover_at(taker, 1, TunnelRock.at_in(find_data["grid"], find["cell"]))
			var took: String = taker.take_find(str(find["id"]), find_day, HOST)
			if took != "":
				problems.append("take_find in the prune test was refused: '%s'." % took)
			if not MineDepth.charges_safe_today(taker.charges_safe, find_day, 2).is_empty() or (taker.charges_safe.has(ZONE) and (taker.charges_safe[ZONE] as Dictionary).get("day", -1) != find_day):
				problems.append("take_find did not prune yesterday's charges_safe.")
		taker.free()
		back.free()
		commands.free()
		gs.free()
		return "")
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
