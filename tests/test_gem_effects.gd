extends "res://tests/coop_farm.gd"
## All seven gem benefit kinds in carried tools.

const ME := GameState.HOST_PLAYER_ID
const FRIEND := "player_2"


func _cut(id: String, grade: int = 100) -> Dictionary:
	return {"gem": id, "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3,
		"clean": true, "named": id, "cut_tenths": 18, "cut_grade": grade, "density": 400}


func _setup(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	var players: Array[String] = CoopSession.players.duplicate()
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	FarmCommands.guest = false
	var gs: GameStateScript = GameStateScript.new()
	var commands: Node = CommandsScript.new()
	commands.state = gs
	gs.build_registry()
	gs.set_world_seed(986)
	gs.reset_credibility()
	gs.credits = 5000
	gs.crystal_ore = 200
	gs.stone = 200
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.player_skill_xp[ME] = {"smithing": gs.xp_for_level(20)}
	gs.player_skill_xp[FRIEND] = {"smithing": gs.xp_for_level(20)}
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	var problem: String = gs.buy_standard(Smithing.STANDARD_ID)
	if problem == "":
		gs.calibrate(Smithing.ID)
		gs.get_sensor(Smithing.ID).error = 0.0
		problem = body.call(gs, commands)
	commands.free()
	gs.free()
	CoopSession.players.assign(players)
	CoopBeds.in_bed.assign(beds)
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _equip(gs: GameStateScript, commands: Node, who: String, gem_id: String, carry: bool = true, grade: int = 100) -> int:
	var forged: String = str(commands.execute(who, &"forge_tool", ["hoe", 795, 332, 80]))
	if forged.begins_with("Tool ") == false and forged == "":
		return -1
	var tool_id: int = int(Smithing.rows(gs, who).back().id)
	if gem_id != "":
		Gems.give(gs, who, _cut(gem_id, grade))
		var g_id: int = int(Gems.rows(gs, who).back().id)
		commands.execute(who, &"set_gem", [tool_id, g_id])
	if carry:
		commands.execute(who, &"carry_tool", [tool_id])
	return tool_id


func _clear_carry(gs: GameStateScript, commands: Node, who: String) -> void:
	commands.execute(who, &"carry_tool", [0])


func _test_share_helper(gs: GameStateScript, commands: Node) -> String:
	if Smithing.share(gs, ME, "suit_wear") != 0.0:
		return "Expected 0.0 share with no carried tool."
	var tid: int = _equip(gs, commands, ME, "ruby", false)
	if tid <= 0:
		return "Failed to forge tool."
	if Smithing.share(gs, ME, "suit_wear") != 0.0:
		return "Expected 0.0 share for uncarried tool."
	commands.execute(ME, &"carry_tool", [tid])
	var s: float = Smithing.share(gs, ME, "suit_wear")
	if s <= 0.0:
		return "Expected positive share for carried ruby tool."
	if Smithing.share(gs, ME, "ore") != 0.0:
		return "Expected 0.0 share for mismatched kind."
	return ""


func _test_suit_wear(gs: GameStateScript, commands: Node) -> String:
	var node: Dictionary = {"id": "n1", "kind": "stone", "reward": "stone", "count": 2, "source": "mine"}
	gs.suit_wear = 0.0
	HandMining.award(gs, node, ME)
	var base_wear: float = gs.suit_wear
	if base_wear <= 0.0:
		return "Expected positive base suit wear."
	# Uncarried ruby: no effect.
	var tid: int = _equip(gs, commands, ME, "ruby", false)
	gs.suit_wear = 0.0
	HandMining.award(gs, node, ME)
	if absf(gs.suit_wear - base_wear) > 0.0001:
		return "Uncarried suit_wear gem changed suit wear."
	# Other-kind gem (peridot = ore): no suit_wear effect.
	var other_tid: int = _equip(gs, commands, ME, "peridot", true)
	gs.suit_wear = 0.0
	HandMining.award(gs, node, ME)
	if absf(gs.suit_wear - base_wear) > 0.0001:
		return "Wrong-kind gem changed suit wear."
	# Carried ruby: reduces suit wear by (1 - share).
	commands.execute(ME, &"carry_tool", [tid])
	var expected: float = base_wear * (1.0 - Smithing.share(gs, ME, "suit_wear"))
	gs.suit_wear = 0.0
	HandMining.award(gs, node, ME)
	if absf(gs.suit_wear - expected) > 0.0001:
		return "Suit wear with ruby (%f) != expected (%f)." % [gs.suit_wear, expected]
	# Guest with gem gets their own suit_wear reduction; host does not.
	CoopSession.players.assign([ME, FRIEND])
	gs.guest_ids["f"] = FRIEND
	gs.player_places[FRIEND] = [ZonePresence.DOME, 0]
	_clear_carry(gs, commands, ME)
	_equip(gs, commands, FRIEND, "ruby", true)
	gs.suit_wear = 0.0
	HandMining.award(gs, node, ME)
	if absf(gs.suit_wear - base_wear) > 0.0001:
		return "Guest suit_wear gem affected host."
	gs.suit_wear = 0.0
	HandMining.award(gs, node, FRIEND)
	if absf(gs.suit_wear - expected) > 0.0001:
		return "Guest did not get their own suit_wear reduction."
	if other_tid <= 0:
		return "Invalid other tool id."
	return ""


func _test_ore(gs: GameStateScript, commands: Node) -> String:
	var node: Dictionary = {"id": "seam_a", "kind": "stone", "reward": "stone", "count": 4, "source": "mine"}
	var base_stone: int = gs.stone
	var base_xp: float = gs.skill_xp("mine", ME)
	var no_gem: int = HandMining.award(gs, node, ME, false, 5)
	if no_gem != 4 or gs.stone - base_stone != 4:
		return "Expected base ore count 4 with no gem."
	var xp_delta: float = gs.skill_xp("mine", ME) - base_xp
	# Uncarried emerald & wrong kind (ruby).
	var tid: int = _equip(gs, commands, ME, "emerald", false)
	if HandMining.yield_count(gs, node, ME, 5) != 4:
		return "Uncarried ore gem changed yield."
	_equip(gs, commands, ME, "ruby", true)
	if HandMining.yield_count(gs, node, ME, 5) != 4:
		return "Wrong-kind gem changed ore yield."
	# Carried emerald: deterministic & matches stock + XP unchanged.
	commands.execute(ME, &"carry_tool", [tid])
	var share: float = Smithing.share(gs, ME, "ore")
	var first: int = HandMining.yield_count(gs, node, ME, 5)
	var second: int = HandMining.yield_count(gs, node, ME, 5)
	if first != second:
		return "Ore bonus changed when asked twice (%d vs %d)." % [first, second]
	if first < 4 + floori(4.0 * share):
		return "Ore bonus missing whole part."
	gs.stone = 200
	var xp_before: float = gs.skill_xp("mine", ME)
	var awarded: int = HandMining.award(gs, node, ME, false, 5)
	if awarded != first or gs.stone - 200 != first:
		return "Awarded ore count (%d) != stock added (%d) or yield_count (%d)." % [awarded, gs.stone - 200, first]
	if absf((gs.skill_xp("mine", ME) - xp_before) - xp_delta) > 0.001:
		return "Ore bonus raised XP."
	# Green nodes never get ore bonus.
	var green_node: Dictionary = {"id": "g1", "kind": "green", "reward": "algae", "count": 2, "source": "mine"}
	if HandMining.yield_count(gs, green_node, ME, 5) != 2:
		return "Green deposit received ore bonus."
	# Stock cap respected.
	gs.stone = StonePieces.MAX_STONE - 1
	var capped: int = HandMining.award(gs, {"id": "cap", "kind": "stone", "reward": "stone", "count": 1, "source": "mine"}, ME, false, 5)
	if gs.stone > StonePieces.MAX_STONE or capped != 1:
		return "Ore bonus exceeded MAX_STONE."
	# Average over many seeded deposits is near share.
	gs.stone = 0
	var total_bonus: int = 0
	var samples: int = 400
	for i: int in range(samples):
		var snode: Dictionary = {"id": "sample_%d" % i, "kind": "stone", "reward": "stone", "count": 1, "source": "mine"}
		total_bonus += HandMining.yield_count(gs, snode, ME, 5) - 1
	var avg: float = float(total_bonus) / float(samples)
	if absf(avg - share) > 0.08:
		return "Average ore bonus (%f) far from share (%f)." % [avg, share]
	return ""


func _test_water(gs: GameStateScript, commands: Node) -> String:
	CoopSession.players.assign([ME, FRIEND])
	gs.guest_ids["f"] = FRIEND
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	gs.player_places[FRIEND] = [ZonePresence.DOME, 0]
	# Ensure at least one growing plot by mocking cistern and calling _draw_cistern if plots > 0;
	# plant one plot if available, or check share scaling on cistern_liters.
	gs.plots[0].crop = "radish"
	gs.plots[0].stage = 1
	gs.plots[0].watered = true
	gs.cistern_liters = 1000.0
	gs._draw_cistern(0.1)
	var base_draw: float = 1000.0 - gs.cistern_liters
	if base_draw <= 0.0:
		return "Expected positive cistern draw."
	# Uncarried tidestone & wrong kind.
	var tid1: int = _equip(gs, commands, ME, "tidestone", false)
	gs.cistern_liters = 1000.0
	gs._draw_cistern(0.1)
	if absf((1000.0 - gs.cistern_liters) - base_draw) > 0.001:
		return "Uncarried water gem changed cistern draw."
	_equip(gs, commands, ME, "ruby", true)
	gs.cistern_liters = 1000.0
	gs._draw_cistern(0.1)
	if absf((1000.0 - gs.cistern_liters) - base_draw) > 0.001:
		return "Wrong-kind gem changed cistern draw."
	# Two carriers: larger share wins, never adds up.
	commands.execute(ME, &"carry_tool", [tid1])
	var s1: float = Smithing.share(gs, ME, "water")
	var tid2: int = _equip(gs, commands, FRIEND, "opal", true, 60)
	if tid2 <= 0:
		return "Failed to equip friend water tool."
	var s2: float = Smithing.share(gs, FRIEND, "water")
	var best: float = maxf(s1, s2)
	gs.cistern_liters = 1000.0
	gs._draw_cistern(0.1)
	var actual_draw: float = 1000.0 - gs.cistern_liters
	if absf(actual_draw - base_draw * (1.0 - best)) > 0.01:
		return "Two water carriers did not use max share only (got %f, expected %f)." % [actual_draw, base_draw * (1.0 - best)]
	return ""


func _test_cold_and_heat(gs: GameStateScript, commands: Node) -> String:
	var start: float = GameClock.elapsed_days
	var half_ice: float = start + (IceDepth.COLD_HOURS * 0.5) / GameClock.HOURS_PER_DAY
	# Valles and Belt: neither cold nor heat gem helps.
	_equip(gs, commands, ME, "emberheart", true)
	var cold_share: float = Smithing.share(gs, ME, "cold")
	var valles_none: float = ZoneExposure.used(VallesDepth.ZONE, start, half_ice, 0.0)
	var valles_gem: float = ZoneExposure.used(VallesDepth.ZONE, start, half_ice, Smithing.share(gs, ME, ZoneExposure.gem_kind(VallesDepth.ZONE)))
	if absf(valles_none - valles_gem) > 0.0001:
		return "Cold/heat gem affected Valles."
	var belt_none: float = ZoneExposure.used(BeltDepth.ZONE, start, half_ice, 0.0)
	var belt_gem: float = ZoneExposure.used(BeltDepth.ZONE, start, half_ice, Smithing.share(gs, ME, ZoneExposure.gem_kind(BeltDepth.ZONE)))
	if absf(belt_none - belt_gem) > 0.0001:
		return "Cold/heat gem affected Belt."
	# Ice Caves, Polar Caps, Outer Moons get cold slowing.
	for z: String in [IceDepth.ZONE, PolarDepth.ZONE, MoonDepth.ZONE]:
		var plain: float = ZoneExposure.used(z, start, half_ice, 0.0)
		var slowed: float = ZoneExposure.used(z, start, half_ice, Smithing.share(gs, ME, ZoneExposure.gem_kind(z)))
		if slowed >= plain or absf(slowed - plain * (1.0 - cold_share)) > 0.1:
			return "Cold gem did not scale %s reading." % z
	# Guest with cold gem gets their own reduction; host does not.
	CoopSession.players.assign([ME, FRIEND])
	gs.guest_ids["f"] = FRIEND
	_clear_carry(gs, commands, ME)
	_equip(gs, commands, FRIEND, "emberheart", true)
	gs.player_places[ME] = [IceDepth.ZONE, 0]
	gs.player_places[FRIEND] = [IceDepth.ZONE, 0]
	gs.cold_since[ME] = start
	gs.cold_since[FRIEND] = start
	GameClock.elapsed_days = half_ice
	if gs.cold_of(FRIEND) >= gs.cold_of(ME):
		return "Guest cold gem did not give guest slower cold than ungemmed host."
	# Olympus heat: frostlight delays 100 %, overload matches cold_of == 100, leaving before 100 banks finds.
	_equip(gs, commands, ME, "frostlight", true)
	var heat_share: float = Smithing.share(gs, ME, "heat")
	var olympus_start: float = half_ice
	var base_full_days: float = OlympusDepth.HEAT_HOURS / GameClock.HOURS_PER_DAY
	gs.player_places[ME] = [OlympusDepth.ZONE, 0]
	gs.cold_since[ME] = olympus_start
	gs._olympus_trip_finds[ME] = [{"kind": "slag", "count": 2}]
	# At base 100 % time, carrier is still < 100 % and leaves safely, banking finds.
	GameClock.elapsed_days = olympus_start + base_full_days
	if gs.cold_of(ME) >= 100.0:
		return "Heat gem did not delay Olympus 100% heat."
	gs.check_olympus_heat()
	if gs._olympus_overloaded.has(ME):
		return "Olympus overloaded early despite heat gem."
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	gs._track_cold(ME, OlympusDepth.ZONE, ZonePresence.DOME)
	if gs._olympus_overloaded.has(ME) or int(gs.walk_collectibles.get("slag", 0)) == 0:
		return "Leaving Olympus before 100% with heat gem did not bank finds."
	# At scaled 100 % time, reading hits 100 and overload fires.
	gs.player_places[ME] = [OlympusDepth.ZONE, 0]
	gs.cold_since[ME] = olympus_start
	GameClock.elapsed_days = olympus_start + base_full_days / (1.0 - heat_share) + 0.0001
	if gs.cold_of(ME) < 100.0:
		return "Expected Olympus reading to reach 100 at scaled time."
	gs.check_olympus_heat()
	if not gs._olympus_overloaded.has(ME):
		return "Olympus overload did not fire when reading reached 100."
	# WalkAreaState cold_perk.
	var area: WalkArea = WalkArea.new()
	area.id = "ice_walk"
	area.hazards = PackedStringArray(["cold"])
	var was: WalkAreaState = WalkAreaState.new(area)
	was.cold_perk = 1.0 - cold_share
	was.tick_cold(10.0)
	if absf(was.cold_used_s - 10.0 * (1.0 - cold_share)) > 0.001:
		return "WalkAreaState.tick_cold did not scale by cold_perk."
	return ""


func _test_light_and_stamina(gs: GameStateScript, commands: Node) -> String:
	var area: WalkArea = WalkArea.new()
	area.id = "dark_walk"
	area.hazards = PackedStringArray(["dark"])
	var was: WalkAreaState = WalkAreaState.new(area)
	var base_reach: float = was.light_reach_m()
	_equip(gs, commands, ME, "ringlight", true)
	var light_share: float = Smithing.share(gs, ME, "light")
	was.lamp_mult = 1.0 + light_share
	if absf(was.light_reach_m() - base_reach * (1.0 + light_share)) > 0.001:
		return "light gem did not scale WalkAreaState.light_reach_m()."
	# Lit place does not change.
	var lit_area: WalkArea = WalkArea.new()
	lit_area.id = "lit_walk"
	var lit_was: WalkAreaState = WalkAreaState.new(lit_area)
	lit_was.lamp_mult = 1.0 + light_share
	if absf(lit_was.light_reach_m() - WalkAreaState.LIT_TORCH_M) > 0.001:
		return "light gem changed lit area reach."
	# Stamina climb_mult.
	var stam: Stamina = Stamina.new()
	stam.tick(1.0, false, true)
	var base_cost: float = stam.max_val - stam.current
	stam.current = stam.max_val
	_equip(gs, commands, ME, "duskglass", true)
	var stam_share: float = Smithing.share(gs, ME, "stamina")
	stam.climb_mult = 1.0 - stam_share
	stam.tick(1.0, false, true)
	var gem_cost: float = stam.max_val - stam.current
	if absf(gem_cost - base_cost * (1.0 - stam_share)) > 0.01:
		return "stamina gem did not scale climb drain."
	return ""


func run() -> String:
	for fn: Callable in [_test_share_helper, _test_suit_wear, _test_ore, _test_water, _test_cold_and_heat, _test_light_and_stamina]:
		var problem: String = _setup(fn)
		if problem != "":
			return problem
	return ""
