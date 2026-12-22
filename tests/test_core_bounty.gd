extends RefCounted
## Vance's daily core bounty (daily_vance_core): gated on Layer by Layer and
## reaching Valles Marineris, counts one take_valles_core (sediment only, no XP),
## and pays 50 CR and a 25 XP certificate.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const ASK_ID: String = "daily_vance_core"
const SEED: int = 77
const CREDITS: int = 50
const CERTIFICATE: int = 25


func _farm(level: int = 3) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.reset_credibility()
	gs.lab_xp = gs.xp_for_level(level)
	return gs


func _reach_valles(gs: GameStateScript, player: String = HOST) -> void:
	var counts: Dictionary = gs.action_counts.get_or_add(player, {}) as Dictionary
	counts["reached_valles_marineris"] = { "count": 1, "xp": 0 }


func _finish_layer_by_layer(gs: GameStateScript, player: String = HOST) -> void:
	gs.quest_state["layer_by_layer"] = {
		"accepted": 1,
		"steps_done": ["bands"],
		"base": {},
		"shown": {},
		"players": [player],
		"done": 1,
	}


## The first day whose morning gives Vance's core. The clock stands at each morning in turn,
## since what else can be asked goes by the day too (a gauge falls due), and is put back.
func _pick_day_for_vance(gs: GameStateScript, dailies: Array[Dictionary], player: String = HOST) -> int:
	var saved_day: float = GameClock.elapsed_days
	var found: int = 0
	for day: int in range(1, 121):
		GameClock.elapsed_days = float(day - 1)
		if str(QuestEngine.pick_daily(gs, dailies, player, day).get("id", "")) == ASK_ID:
			found = day
			break
	GameClock.elapsed_days = saved_day
	return found


func _take_valles_find(gs: GameStateScript, day: int, want_sediment: bool, player: String = HOST) -> String:
	gs.rover_zone = VallesDepth.ZONE
	gs.rover_lent = true
	gs.rover_depth = 1
	gs.player_places[player] = [VallesDepth.ZONE, 1]
	var data: Dictionary = VallesDepth.layout(gs.world_seed, 1, day)
	var taken: Array = ZoneDepth.taken_today(gs.finds_taken, VallesDepth.ZONE, day)
	for find: Dictionary in data["finds"]:
		var is_sediment: bool = str(find["kind"]) == "sediment"
		if is_sediment == want_sediment and not str(find["id"]) in taken:
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
			return gs.take_find(str(find["id"]), day, player)
	return "No matching find in depth 1."


func test_not_picked_before_layer_by_layer_even_after_reaching_valles() -> String:
	var gs: GameStateScript = _farm(3)
	_reach_valles(gs, HOST)
	var dailies: Array[Dictionary] = QuestEngine.daily_quests()
	var picked: bool = false
	for day: int in range(1, 81):
		if str(QuestEngine.pick_daily(gs, dailies, HOST, day).get("id", "")) == ASK_ID:
			picked = true
			break
	gs.free()
	return "daily_vance_core was picked before layer_by_layer was done." if picked else ""


func test_picked_once_layer_by_layer_done_and_valles_reached() -> String:
	var gs: GameStateScript = _farm(3)
	_reach_valles(gs, HOST)
	_finish_layer_by_layer(gs, HOST)
	var dailies: Array[Dictionary] = QuestEngine.daily_quests()
	var day: int = _pick_day_for_vance(gs, dailies, HOST)
	gs.free()
	return "" if day > 0 else "pick_daily never picked daily_vance_core over 120 days."


func test_sediment_bumps_take_valles_core_and_mineral_does_not() -> String:
	var saved_day: float = GameClock.elapsed_days
	var gs: GameStateScript = _farm(3)
	# A day whose depth-1 layout holds a mineral and a core, so both takes are tried.
	var day: int = 0
	for candidate: int in range(1, 121):
		var kinds: Array = []
		for find: Dictionary in VallesDepth.layout(gs.world_seed, 1, candidate)["finds"]:
			kinds.append(str(find["kind"]))
		if "mineral" in kinds and "sediment" in kinds:
			day = candidate
			break
	if day == 0:
		gs.free()
		return "No day in 120 has a mineral and a core at depth 1."
	GameClock.elapsed_days = float(day)
	if GameClock.get_day_index() != day:
		GameClock.elapsed_days = float(day - 1)
	var problem: String = ""
	var mineral_err: String = _take_valles_find(gs, day, false, HOST)
	if mineral_err != "":
		problem = "Taking a mineral find was refused: %s" % mineral_err
	elif gs.action_count(gs.VALLES_CORE_COUNT, HOST) != 0:
		problem = "A mineral find bumped take_valles_core to %d." % gs.action_count(gs.VALLES_CORE_COUNT, HOST)
	else:
		var sediment_err: String = _take_valles_find(gs, day, true, HOST)
		if sediment_err != "":
			problem = "Taking a sediment find was refused: %s" % sediment_err
		elif gs.action_count(gs.VALLES_CORE_COUNT, HOST) != 1 or gs.action_xp(gs.VALLES_CORE_COUNT, HOST) != 0:
			problem = "A sediment find gave count %d (want 1) and xp %d (want 0)." % [gs.action_count(gs.VALLES_CORE_COUNT, HOST), gs.action_xp(gs.VALLES_CORE_COUNT, HOST)]
	gs.free()
	GameClock.elapsed_days = saved_day
	return problem


func test_step_completes_after_one_core_and_pays_credits_and_certificate() -> String:
	var saved_day: float = GameClock.elapsed_days
	var gs: GameStateScript = _farm(3)
	_reach_valles(gs, HOST)
	_finish_layer_by_layer(gs, HOST)
	var dailies: Array[Dictionary] = QuestEngine.daily_quests()
	var day: int = _pick_day_for_vance(gs, dailies, HOST)
	if day == 0:
		gs.free()
		return "pick_daily never picked daily_vance_core."
	GameClock.elapsed_days = float(day - 1)
	gs.update_quests()
	var problem: String = ""
	if str(QuestEngine.daily_ask(gs, HOST).get("id", "")) != ASK_ID or QuestEngine.daily_done(gs, HOST):
		problem = "Morning did not give daily_vance_core: %s" % [gs.player_quest_state]
	else:
		var why: String = _take_valles_find(gs, day, true, HOST)
		if why != "":
			problem = "Taking a sediment core was refused: %s" % why
		else:
			var credits_before: int = gs.credits
			gs.update_quests([HOST], false)
			var held: Dictionary = gs.held_xp_certificates(HOST)
			if not QuestEngine.daily_done(gs, HOST):
				problem = "daily_vance_core did not complete after one core."
			elif gs.credits != credits_before + CREDITS:
				problem = "Expected %d CR reward, got %d." % [CREDITS, gs.credits - credits_before]
			elif held.size() != 1 or int(held.values()[0]) != CERTIFICATE or gs.xp_certificate_source(str(held.keys()[0])) != ASK_ID:
				problem = "Expected one %d XP certificate from %s: %s" % [CERTIFICATE, ASK_ID, held]
	gs.free()
	GameClock.elapsed_days = saved_day
	return problem
