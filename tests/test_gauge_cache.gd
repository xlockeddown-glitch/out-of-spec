extends RefCounted
## Zone gauge-block caches (slice 192, [ASSUMPTION]): GaugeSet.cache_cell fills only
## missing sizes in the 81-piece set for both the Mine's colonist case and the
## Aquifer's deep sealed case (depths 4-6), leaving CoopSession.PROTOCOL unchanged.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const HOST := "player_1"
const SEED: int = 424242
const MINE_ZONE: String = "colony_mine"
const AQUIFER_ZONE: String = "flooded_aquifer"
const ALL_FALLS: Array = ["r0", "r1", "r2"]
const START_DAY: int = 1
const OTHER := "player_2"


func _state(level: int = 24) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(level)
	gs.credits = 1000
	gs.crystal_ore = 20
	gs.pump_owned = true
	gs.lifts_repaired = { MINE_ZONE: [3], AQUIFER_ZONE: [3] }
	return gs


func _rover_at(gs: GameStateScript, zone: String, depth: int, at: Vector3, who: String = HOST) -> void:
	gs.rover_zone = zone
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	gs.player_places[who] = [zone, depth]


func _shore_mine(gs: GameStateScript, depth: int, day: int) -> void:
	for plain: String in ALL_FALLS:
		gs.rooms_shored = ZoneDepth.with_taken(gs.rooms_shored, MINE_ZONE, day, MineDepth.storage_id(depth, plain))
	var data: Dictionary = MineDepth.layout(SEED, depth, day, ALL_FALLS)
	var pocket: Dictionary = data.get("bad_air", {})
	if not pocket.is_empty():
		gs.air_cleared = ZoneDepth.with_taken(gs.air_cleared, MINE_ZONE, day, MineDepth.storage_id(depth, str(pocket["id"])))
	for charge: Dictionary in data.get("charges", []):
		gs.charges_safe = ZoneDepth.with_taken(gs.charges_safe, MINE_ZONE, day, MineDepth.storage_id(depth, str(charge["id"])))


func _drain_aquifer(gs: GameStateScript, depth: int, day: int) -> void:
	for plain: String in AquiferDepth.POOL_IDS:
		gs.pools_drained = ZoneDepth.with_taken(gs.pools_drained, AQUIFER_ZONE, day, AquiferDepth.storage_id(depth, plain))


func _distinct_sizes(seed_value: int, cells: Array) -> int:
	var sizes: Dictionary = {}
	var spots: Dictionary = GaugeSet.placed(seed_value, cells)
	for cell: Variant in spots:
		sizes[(spots[cell] as Dictionary)["size"]] = true
	return sizes.size()


func _find_mine_case_day(start_day: int) -> Dictionary:
	for offset: int in 100:
		var day: int = start_day + offset
		var data: Dictionary = MineDepth.layout(SEED, 1, day, ALL_FALLS)
		for find: Dictionary in data["finds"]:
			if str(find["kind"]) == MineDepth.CASE:
				return { "day": day, "data": data, "find": find }
	return {}


## First unsealed deep find of the kind (`case` or not) from `start_day`. `wading`: -1 any,
## 0 only finds that do not wade the pack, 1 only finds that do.
func _find_aquifer_day(start_day: int, want_case: bool, wading: int = -1) -> Dictionary:
	for offset: int in 250:
		var day: int = start_day + offset
		for depth: int in [4, 5, 6]:
			var data: Dictionary = AquiferDepth.layout(SEED, depth, day)
			for find: Dictionary in data["finds"]:
				if (str(find["kind"]) == AquiferDepth.CASE) != want_case:
					continue
				if AquiferDepth.seal_problem(data, str(find["id"])) != "":
					continue
				var wades: bool = AquiferDepth.wades_to(data, data["start"], find["cell"])
				if wading == 0 and wades or wading == 1 and not wades:
					continue
				return { "day": day, "depth": depth, "data": data, "find": find }
	return {}


func test_cache_cell_returns_missing_set_piece_until_full_and_null_after() -> String:
	var problems: Array[String] = []
	var cells: Array[Vector2i] = MineDepth.block_cells(SEED)
	if cells.size() <= GaugeSet.size_count():
		return "Expected more than %d buried blocks, got %d." % [GaugeSet.size_count(), cells.size()]

	var empty_pick: Variant = GaugeSet.cache_cell(SEED, {}, cells)
	if empty_pick != cells[0]:
		problems.append("Empty found dict picked %s instead of first cell %s." % [empty_pick, cells[0]])

	var partial: Dictionary = {}
	for cell: Vector2i in cells.slice(0, GaugeSet.size_count() - 1):
		partial[cell] = true
	var before_count: int = _distinct_sizes(SEED, partial.keys())
	if before_count != GaugeSet.size_count() - 1:
		problems.append("Expected 80 distinct sizes before last gap, got %d." % before_count)

	var gap_pick: Variant = GaugeSet.cache_cell(SEED, partial, cells)
	if not gap_pick is Vector2i or partial.has(gap_pick):
		problems.append("cache_cell did not return an unfound cell for the 81st gap: %s." % [gap_pick])
	else:
		var after_count: int = _distinct_sizes(SEED, partial.keys() + [gap_pick])
		if after_count != before_count + 1:
			problems.append("Adding cache_cell did not raise distinct size count by 1 (%d -> %d)." % [before_count, after_count])

	if GaugeSet.cache_cell(SEED, partial, cells) != gap_pick:
		problems.append("cache_cell is not deterministic.")

	var full: Dictionary = partial.duplicate()
	full[cells[GaugeSet.size_count() - 1]] = true
	if _distinct_sizes(SEED, full.keys()) != GaugeSet.size_count():
		problems.append("Full set did not reach %d distinct sizes." % GaugeSet.size_count())
	if GaugeSet.cache_cell(SEED, full, cells) != null:
		problems.append("cache_cell returned %s when all 81 sizes were already held." % [GaugeSet.cache_cell(SEED, full, cells)])

	# A found cell and a cell with no block ahead of the real gap must both be skipped.
	var empty_cell: Vector2i = Vector2i(999999, 999999)
	if not ReferenceBlock.at(SEED, empty_cell).is_empty():
		return "Precondition failed: %s must hold no block for the blockless-cell checks." % [empty_cell]
	var crafted: Array = [cells[0], empty_cell, cells[GaugeSet.size_count() - 1], cells[GaugeSet.size_count()]]
	var skip_pick: Variant = GaugeSet.cache_cell(SEED, partial, crafted)
	if skip_pick != cells[GaugeSet.size_count() - 1]:
		problems.append("cache_cell did not skip a found cell and a blockless cell: picked %s." % [skip_pick])
	if GaugeSet.cache_cell(SEED, partial, [cells[0], empty_cell]) != null:
		problems.append("cache_cell picked a cell from a list with no unfound block.")
	return "\n".join(problems)


func test_cache_cell_with_found_cells_not_a_prefix_of_the_candidates() -> String:
	var problems: Array[String] = []
	var cells: Array[Vector2i] = MineDepth.block_cells(SEED)
	var total: int = GaugeSet.size_count()
	if cells.size() < total + 2:
		return "Expected at least %d buried blocks, got %d." % [total + 2, cells.size()]
	var empty_cell: Vector2i = Vector2i(999999, 999999)
	if not ReferenceBlock.at(SEED, empty_cell).is_empty():
		return "Precondition failed: %s must hold no block." % [empty_cell]

	# Found = 80 cells taken from the END of the list (plus a blockless cell), so the
	# unfound candidates sit before them and placed() reorders when one is added.
	var found: Dictionary = {}
	for cell: Vector2i in cells.slice(cells.size() - (total - 1)):
		found[cell] = true
	found[empty_cell] = true
	var before_count: int = _distinct_sizes(SEED, found.keys())
	if before_count != total - 1:
		problems.append("Expected %d distinct sizes before the gap, got %d." % [total - 1, before_count])
	var pick: Variant = GaugeSet.cache_cell(SEED, found, cells)
	if pick != cells[0]:
		problems.append("cache_cell picked %s, expected the first unfound candidate %s." % [pick, cells[0]])
	elif _distinct_sizes(SEED, found.keys() + [pick]) != total:
		problems.append("Non-prefix found set plus the pick did not reach %d sizes." % total)
	if GaugeSet.cache_cell(SEED, found, cells) != pick:
		problems.append("cache_cell is not deterministic for a non-prefix found set.")
	# placed() must not depend on the order the found cells arrive in.
	var keys: Array = found.keys() + [cells[0]]
	var rev: Array = keys.duplicate()
	rev.reverse()
	if GaugeSet.placed(SEED, keys) != GaugeSet.placed(SEED, rev):
		problems.append("placed() depends on the order of the found cells.")

	# Once the pick is found the set is full, even though the earlier cells stay unfound.
	found[cells[0]] = true
	if GaugeSet.cache_cell(SEED, found, cells) != null:
		problems.append("cache_cell returned a cell for a full non-prefix set.")
	return "\n".join(problems)


func test_mine_case_claims_missing_block_until_full_then_pays_fallback() -> String:
	var problems: Array[String] = []
	var cells: Array[Vector2i] = MineDepth.block_cells(SEED)
	var pick: Dictionary = _find_mine_case_day(START_DAY)
	if pick.is_empty():
		return "No Mine colonist case found within 100 days."

	var saved_elapsed: float = GameClock.elapsed_days
	var day: int = int(pick["day"])
	GameClock.elapsed_days = float(day - 1)

	# 1. With 80 sizes held, Mine case claims the 81st block with empty reply.
	var gs: GameStateScript = _state()
	for cell: Vector2i in cells.slice(0, GaugeSet.size_count() - 1):
		gs.found_blocks[cell] = true
	_shore_mine(gs, 1, day)
	var find: Dictionary = pick["find"]
	var data: Dictionary = pick["data"]
	_rover_at(gs, MINE_ZONE, 1, TunnelRock.at_in(data["grid"], find["cell"]), OTHER)
	var block_signals: Array[int] = [0]
	gs.blocks_changed.connect(func() -> void: block_signals[0] += 1)
	var credits_before: int = gs.credits
	var reply: String = gs.take_find(str(find["id"]), day, OTHER)
	if reply != "":
		problems.append("Mine case with gap returned '%s' instead of ''." % reply)
	if gs.found_blocks.size() != GaugeSet.size_count() or gs.gauge_pieces().size() != GaugeSet.size_count():
		problems.append("Mine case did not fill the 81st piece (%d found, %d sizes)." % [gs.found_blocks.size(), gs.gauge_pieces().size()])
	if block_signals[0] != 1:
		problems.append("Mine case emitted blocks_changed %d times, expected 1." % block_signals[0])
	if gs.credits != credits_before:
		problems.append("Mine case paid %d fallback credits while filling a gap." % [gs.credits - credits_before])
	var taker_xp: Dictionary = (gs.action_counts.get(OTHER, {}) as Dictionary).get("find_block", {})
	if int(taker_xp.get("count", 0)) != 1 or int(taker_xp.get("xp", 0)) <= 0:
		problems.append("find_block XP was not credited to the taker: %s." % [taker_xp])
	if (gs.action_counts.get(HOST, {}) as Dictionary).has("find_block"):
		problems.append("find_block XP was credited to the host instead of the taker.")
	gs.free()

	# 2. With all 81 sizes held (even though unfound buried blocks remain), Mine case pays fallback credits.
	var gs_full: GameStateScript = _state()
	for cell: Vector2i in cells.slice(0, GaugeSet.size_count()):
		gs_full.found_blocks[cell] = true
	_shore_mine(gs_full, 1, day)
	_rover_at(gs_full, MINE_ZONE, 1, TunnelRock.at_in(data["grid"], find["cell"]))
	var full_signals: Array[int] = [0]
	gs_full.blocks_changed.connect(func() -> void: full_signals[0] += 1)
	credits_before = gs_full.credits
	var full_reply: String = gs_full.take_find(str(find["id"]), day, HOST)
	if not MineDepth.is_case_fallback_reply(full_reply) or gs_full.found_blocks.size() >= cells.size():
		problems.append("Mine case when full returned '%s', expected fallback reply." % full_reply)
	if gs_full.credits != credits_before + MineDepth.CASE_FALLBACK_CREDITS:
		problems.append("Mine case when full paid %d credits, expected %d." % [gs_full.credits - credits_before, MineDepth.CASE_FALLBACK_CREDITS])
	if gs_full.found_blocks.size() != GaugeSet.size_count() or full_signals[0] != 0:
		problems.append("Mine case when full added a block or emitted blocks_changed.")
	gs_full.free()

	GameClock.elapsed_days = saved_elapsed
	return "\n".join(problems)


func test_aquifer_deep_case_claims_missing_block_with_pay_and_combines_wet_pack() -> String:
	var problems: Array[String] = []
	var cells: Array[Vector2i] = MineDepth.block_cells(SEED)
	var pick: Dictionary = _find_aquifer_day(START_DAY, true, 0)
	if pick.is_empty():
		return "No unsealed Aquifer deep case found within 250 days."

	var saved_elapsed: float = GameClock.elapsed_days
	var day: int = int(pick["day"])
	var depth: int = int(pick["depth"])
	var data: Dictionary = pick["data"]
	var find: Dictionary = pick["find"]
	var pay: Dictionary = AquiferDepth.reward(AquiferDepth.CASE, depth)
	GameClock.elapsed_days = float(day - 1)

	# 1. With gaps: pays ore + credits AND claims missing block with CASE_BLOCK_REPLY.
	var gs: GameStateScript = _state()
	for cell: Vector2i in cells.slice(0, GaugeSet.size_count() - 1):
		gs.found_blocks[cell] = true
	_drain_aquifer(gs, depth, day)
	var drained_data: Dictionary = AquiferDepth.layout(SEED, depth, day, AquiferDepth.drained_today(gs.pools_drained, day))
	_rover_at(gs, AQUIFER_ZONE, depth, TunnelRock.at_in(drained_data["grid"], find["cell"]))
	var block_signals: Array[int] = [0]
	gs.blocks_changed.connect(func() -> void: block_signals[0] += 1)
	var credits_before: int = gs.credits
	var ore_before: int = gs.crystal_ore
	var reply: String = gs.take_find(str(find["id"]), day, HOST)
	if reply != AquiferDepth.CASE_BLOCK_REPLY:
		problems.append("Aquifer case with gap returned '%s', expected '%s'." % [reply, AquiferDepth.CASE_BLOCK_REPLY])
	if gs.credits != credits_before + int(pay.get("credits", 0)) or gs.crystal_ore != ore_before + int(pay.get("crystal_ore", 0)):
		problems.append("Aquifer case did not pay its ore+credits reward.")
	if gs.found_blocks.size() != GaugeSet.size_count() or gs.gauge_pieces().size() != GaugeSet.size_count() or block_signals[0] != 1:
		problems.append("Aquifer case did not claim the missing gauge block.")
	gs.free()

	# 2. When full: pays only ore + credits, no extra block, usual empty reply (when not wading).
	var gs_full: GameStateScript = _state()
	for cell: Vector2i in cells.slice(0, GaugeSet.size_count()):
		gs_full.found_blocks[cell] = true
	_drain_aquifer(gs_full, depth, day)
	_rover_at(gs_full, AQUIFER_ZONE, depth, TunnelRock.at_in(drained_data["grid"], find["cell"]))
	var full_signals: Array[int] = [0]
	gs_full.blocks_changed.connect(func() -> void: full_signals[0] += 1)
	credits_before = gs_full.credits
	ore_before = gs_full.crystal_ore
	var full_reply: String = gs_full.take_find(str(find["id"]), day, HOST)
	if full_reply != "":
		problems.append("Aquifer case when full returned '%s', expected ''." % full_reply)
	if gs_full.credits != credits_before + int(pay.get("credits", 0)) or gs_full.crystal_ore != ore_before + int(pay.get("crystal_ore", 0)):
		problems.append("Aquifer case when full did not pay its ore+credits reward.")
	if gs_full.found_blocks.size() != GaugeSet.size_count() or full_signals[0] != 0:
		problems.append("Aquifer case when full added a block or emitted blocks_changed.")
	gs_full.free()

	# 3. Wading case combines CASE_BLOCK_REPLY and wet-pack reply.
	var wet_pick: Dictionary = _find_aquifer_day(START_DAY, true, 1)
	if wet_pick.is_empty():
		problems.append("No wading Aquifer deep case found within 250 days.")
	else:
		var wet_day: int = int(wet_pick["day"])
		var wet_depth: int = int(wet_pick["depth"])
		var wet_data: Dictionary = wet_pick["data"]
		var wet_find: Dictionary = wet_pick["find"]
		GameClock.elapsed_days = float(wet_day - 1)
		var gs_wet: GameStateScript = _state()
		gs_wet.camp_supplies = 2
		for cell: Vector2i in cells.slice(0, GaugeSet.size_count() - 1):
			gs_wet.found_blocks[cell] = true
		_rover_at(gs_wet, AQUIFER_ZONE, wet_depth, TunnelRock.at_in(wet_data["grid"], wet_find["cell"]))
		var wet_reply: String = gs_wet.take_find(str(wet_find["id"]), wet_day, HOST)
		var expected_wet: String = "%s %s" % [AquiferDepth.CASE_BLOCK_REPLY, AquiferDepth.wet_pack_reply(true)]
		if wet_reply != expected_wet:
			problems.append("Wading Aquifer case returned '%s', expected '%s'." % [wet_reply, expected_wet])
		if gs_wet.camp_supplies != 1 or gs_wet.found_blocks.size() != GaugeSet.size_count():
			problems.append("Wading Aquifer case did not spoil one ration or claim the block.")
		gs_wet.free()

		# 4. Full set and wading: the wet-pack line alone, no block.
		var gs_wf: GameStateScript = _state()
		gs_wf.camp_supplies = 2
		for cell: Vector2i in cells.slice(0, GaugeSet.size_count()):
			gs_wf.found_blocks[cell] = true
		_rover_at(gs_wf, AQUIFER_ZONE, wet_depth, TunnelRock.at_in(wet_data["grid"], wet_find["cell"]))
		var wf_reply: String = gs_wf.take_find(str(wet_find["id"]), wet_day, HOST)
		if wf_reply != AquiferDepth.wet_pack_reply(true) or gs_wf.found_blocks.size() != GaugeSet.size_count():
			problems.append("Full set + wading returned '%s' or changed found_blocks." % wf_reply)
		gs_wf.free()

	# 5. A deep find that is not a case claims no block.
	var plain: Dictionary = _find_aquifer_day(START_DAY, false, 0)
	if plain.is_empty():
		problems.append("No non-case Aquifer deep find found within 250 days.")
	else:
		var p_day: int = int(plain["day"])
		var p_find: Dictionary = plain["find"]
		GameClock.elapsed_days = float(p_day - 1)
		var gs_p: GameStateScript = _state()
		for cell: Vector2i in cells.slice(0, GaugeSet.size_count() - 1):
			gs_p.found_blocks[cell] = true
		_drain_aquifer(gs_p, int(plain["depth"]), p_day)
		var p_data: Dictionary = AquiferDepth.layout(SEED, int(plain["depth"]), p_day, AquiferDepth.drained_today(gs_p.pools_drained, p_day))
		_rover_at(gs_p, AQUIFER_ZONE, int(plain["depth"]), TunnelRock.at_in(p_data["grid"], p_find["cell"]))
		var p_reply: Dictionary = gs_p.take_find_result(str(p_find["id"]), p_day, HOST)
		if not AquiferDepth.result_ok(p_reply) or AquiferDepth.result_block(p_reply) or gs_p.found_blocks.size() != GaugeSet.size_count() - 1:
			problems.append("A non-case deep find returned %s or claimed a block." % [p_reply])
		gs_p.free()

	GameClock.elapsed_days = saved_elapsed
	return "\n".join(problems)


func test_guest_never_runs_take_find_locally_and_protocol_stays_put() -> String:
	var problems: Array[String] = []
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		problems.append("Expected CoopSession.PROTOCOL %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL])

	var pick: Dictionary = _find_mine_case_day(START_DAY)
	if pick.is_empty():
		return "No Mine colonist case found within 100 days."

	var day: int = int(pick["day"])
	var data: Dictionary = pick["data"]
	var find: Dictionary = pick["find"]
	var saved_elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = float(day - 1)

	var gs: GameStateScript = _state()
	_shore_mine(gs, 1, day)
	_rover_at(gs, MINE_ZONE, 1, TunnelRock.at_in(data["grid"], find["cell"]))

	var commands: Node = CommandsScript.new()
	commands.state = gs
	commands.guest = true
	var combined: Dictionary = AquiferDepth.find_result(true, true, AquiferDepth.wet_pack_reply(false))
	var calls: Array = []
	commands.remote = func(action: StringName, args: Array) -> Variant:
		calls.append([action, args])
		return combined
	var answer: Variant = await commands.request(&"take_find_result", [str(find["id"]), day])
	if calls.size() != 1 or calls[0][0] != &"take_find_result":
		problems.append("Guest take_find was not sent to the host exactly once: %s." % [calls])
	if answer != combined or not AquiferDepth.result_ok(answer) or not AquiferDepth.result_block(answer):
		problems.append("Guest did not pass the host's combined reply through as a success: %s." % [answer])
	if not gs.found_blocks.is_empty():
		problems.append("Guest request mutated local found_blocks.")

	commands.free()
	gs.free()
	GameClock.elapsed_days = saved_elapsed
	return "\n".join(problems)
