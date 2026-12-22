extends "res://tests/coop_net.gd"
## Vance's personal quest Dry Boots (docs/design/zones.md section 10.3): pump a deep pool of
## the Flooded Aquifer dry, then take a find from the far side. Offer to payout alone and as
## a guest over a real connection, old saves, farms that crossed before, and the morning refill.

const QUEST: String = "dry_boots"
const ZONE: String = "flooded_aquifer"
const HOST: String = "player_1"
const GUEST: String = "player_2"
const SEED: int = 424242
const SKILL: String = "earthworks"
const NORTH: int = 2


func _quest() -> Dictionary:
	return DataManager.get_record(&"quests", StringName(QUEST), "quests")


## Runs `body` with the commands of a new farm, on day 3 at the Aquifer's lab level, with
## the pump bought and the zone visited by the host. Every global it moves is put back.
func _run(body: Callable) -> String:
	var held_day: float = GameClock.elapsed_days
	var held_players: Array[String] = CoopSession.players.duplicate()
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 2.2
	CoopSession.players.clear()
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	commands.state = _farm()
	var out: Variant = body.call(commands, commands.state)
	commands.state.free()
	commands.free()
	FarmCommands.guest = held_guest
	CoopSession.players.assign(held_players)
	GameClock.elapsed_days = held_day
	return out if out is String else "The test stopped early or did not return a String."


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	_ready_farm(gs)
	return gs


func _ready_farm(gs: GameStateScript) -> void:
	gs.set_world_seed(SEED)
	gs.reset_credibility()
	gs.local_player_id = HOST
	gs.zones_unlocked.append(ZONE)
	gs.lab_xp = gs.xp_for_level(8)
	gs.pump_owned = true
	gs.action_counts[HOST] = { "reached_" + ZONE: { "count": 1, "xp": 0 } }


func _day() -> int:
	return GameClock.get_day_index()


func _today(gs: GameStateScript, depth: int = 1) -> Dictionary:
	return AquiferDepth.layout(SEED, depth, _day(), AquiferDepth.drained_today(gs.pools_drained, _day()), AquiferDepth.shut_today(gs.valves_shut, _day()))


func _stand(gs: GameStateScript, at: Vector3, who: Array = [HOST], depth: int = 1) -> void:
	gs.rover_zone = ZONE
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	for player: String in who:
		gs.player_places[player] = [ZONE, depth]


## Where the rover stands to pump pool `pool_id` from the way in's side.
func _bank(data: Dictionary, pool_id: String) -> Vector3:
	return _bank_from(data, pool_id, data["start"])


## The same for a rover at `from`, over the floor it can drive from there today.
func _bank_from(data: Dictionary, pool_id: String, from: Vector2i) -> Vector3:
	var pool: Dictionary = AquiferDepth.pool_in(data, pool_id)
	for cell: Vector2i in ZoneDepth.reachable(data["grid"], from):
		var at: Vector3 = TunnelRock.at_in(data["grid"], cell)
		if AquiferDepth.pool_gap_m(pool, at) <= AquiferDepth.PUMP_REACH_M:
			return at
	return Vector3(1.0e6, 0.0, 1.0e6)


func _finds_in(data: Dictionary, room: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for find: Dictionary in data["finds"]:
		if int(find["room"]) == room:
			out.append(find)
	return out


func _at_find(data: Dictionary, find: Dictionary) -> Vector3:
	return TunnelRock.at_in(data["grid"], find["cell"])


## `who` pumps `p0` from its bank, by the host's command.
func _pump(commands: Node, who: String = HOST, depth: int = 1) -> String:
	_stand(commands.state, _bank(_today(commands.state, depth), "p0"), [who], depth)
	return str(commands.execute(who, &"use_pump", ["p0", _day()]))


## `who` takes `find`, shutting today's open seal first when it is the find's room's.
func _take(commands: Node, find: Dictionary, who: String = HOST, depth: int = 1) -> String:
	var gs: GameStateScript = commands.state
	var data: Dictionary = _today(gs, depth)
	if AquiferDepth.seal_problem(data, str(find["id"])) != "":
		var seal: Dictionary = data["seals"][0]
		_stand(gs, AquiferDepth.seal_position(seal), [who], depth)
		var shut: String = str(commands.execute(who, &"shut_valve", [str(seal["id"]), _day()]))
		if shut != "":
			return shut
	_stand(gs, _at_find(data, find), [who], depth)
	var result: Variant = commands.execute(who, &"take_find_result", [str(find["id"]), _day()])
	return "" if AquiferDepth.result_ok(result) else AquiferDepth.result_text(result)


func _holds(gs: GameStateScript, who: String = HOST) -> bool:
	return (gs.player_quest_state.get(who, {}) as Dictionary).has(QUEST)


func _lines(gs: GameStateScript, part: String) -> int:
	var count: int = 0
	for line: String in gs.phone_log:
		count += int(line.contains(part))
	return count


func _reward() -> int:
	return int((_quest()["rewards"] as Dictionary)["xp_" + SKILL])


# --- The data -----------------------------------------------------------------------

func test_the_quest_is_vances_and_reads_the_counter_the_game_keeps() -> String:
	var quest: Dictionary = _quest()
	if quest.is_empty():
		return "dry_boots is shipped"
	var problems: Array[String] = []
	if QuestEngine.data_problem(quest) != "":
		problems.append("It has a data problem: %s" % QuestEngine.data_problem(quest))
	if quest["giver"] != "vance" or quest["scope"] != "player" or quest["kind"] != "personal" or quest["zone"] != ZONE:
		problems.append("It is Vance's, a player's own, in the Aquifer: %s" % [quest])
	var steps: Array = quest["steps"]
	if steps.size() != 1 or str(steps[0]["counter"]) != AquiferDepth.DRY_CROSSING_COUNT:
		problems.append("Its one step counts dry crossings: %s" % [steps])
	var rewards: Dictionary = quest["rewards"]
	if _reward() <= 0 or rewards.size() != 2:
		problems.append("It pays Earthworks XP and nothing else: %s" % [rewards])
	for path: String in [str(quest["offer_line"]), str(rewards["phone"])]:
		if QuestEngine.phone_line(path) in ["", path]:
			problems.append("%s is a line of dialogue" % path)
	return "\n".join(problems)


# --- What a crossing is -------------------------------------------------------------

## Every floor of a month: with the trunk pool drained both finds past it are crossings,
## with nothing drained none is, the landing's never is, and a crossing never wets a pack.
func test_only_a_find_past_a_drained_deep_pool_is_a_crossing() -> String:
	var problems: Array[String] = []
	var shallow_seen: int = 0
	for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
		for day: int in range(1, 31):
			var where: String = "depth %d, day %d" % [depth, day]
			var wet: Dictionary = AquiferDepth.layout(SEED, depth, day)
			if _bank(wet, "p0").x > 1.0e5:
				problems.append("%s: the trunk pool can't be pumped from the way in" % where)
			for find: Dictionary in wet["finds"]:
				if AquiferDepth.crosses_drained_pool(wet, find["cell"]):
					problems.append("%s: %s counts with no pool drained" % [where, find["id"]])
			for pool: Dictionary in wet["pools"]:
				var id: String = str(pool["id"])
				var deep: bool = AquiferDepth.is_deep(pool)
				shallow_seen += int(not deep)
				var dry: Dictionary = AquiferDepth.layout(SEED, depth, day, [AquiferDepth.storage_id(depth, id)])
				var past: int = {"p0": NORTH, "p1": 0, "p2": 1}[id]
				for find: Dictionary in dry["finds"]:
					var want: bool = deep and int(find["room"]) == past
					if AquiferDepth.crosses_drained_pool(dry, find["cell"]) != want:
						problems.append("%s, %s drained: %s in room %d should %scount" % [where, id, find["id"], find["room"], "" if want else "not "])
					if want and AquiferDepth.wades_to(dry, dry["start"], find["cell"]):
						problems.append("%s: crossing %s wets the pack" % [where, id])
	if shallow_seen == 0:
		problems.append("The sample holds shallow pools")
	return "\n".join(problems.slice(0, 8))


# --- Alone --------------------------------------------------------------------------

func test_alone_from_the_offer_to_the_payout_once() -> String:
	return _run(func(commands: Node, gs: GameStateScript) -> String:
		var counts: Dictionary = gs.action_counts[HOST]
		gs.action_counts = {}
		gs.update_quests()
		if _holds(gs):
			return "Offered before the Aquifer was visited."
		gs.action_counts = { HOST: counts }
		gs.lab_xp = gs.xp_for_level(8) - 1
		gs.update_quests()
		if _holds(gs):
			return "Offered below lab level 8."
		gs.lab_xp = gs.xp_for_level(8)
		gs.update_quests()
		if not _holds(gs) or _lines(gs, "VANCE: New quest, Dry Boots.") != 1:
			return "Vance offers it once: %s" % [gs.phone_log]
		if "\n".join(NoticeBoard.lines(QuestEngine.quests(), gs.quest_state, gs.player_quest_state[HOST], "zone", ZONE)).find("Dry Boots") < 0:
			return "The hub's board lists it."
		var past: Array[Dictionary] = _finds_in(_today(gs), NORTH)
		if past.size() < 2:
			return "Two finds lie past the trunk pool."
		_stand(gs, _bank(_today(gs), "p0"))
		if AquiferDepth.result_ok(commands.execute(HOST, &"take_find_result", [str(past[0]["id"]), _day()])):
			return "A find across deep water was taken."
		var xp: int = gs.skill_xp(SKILL, HOST)
		if _pump(commands) != "":
			return "The pump drains the trunk pool."
		if QuestEngine.is_done(gs, QUEST, HOST):
			return "Pumping alone is not a crossing."
		var why: String = _take(commands, past[0])
		if why != "":
			return "The find past the drained pool: '%s'" % why
		if not QuestEngine.is_done(gs, QUEST, HOST) or gs.skill_xp(SKILL, HOST) != xp + _reward():
			return "The crossing pays %d Earthworks XP: +%d" % [_reward(), gs.skill_xp(SKILL, HOST) - xp]
		if _lines(gs, "QUEST DONE: Dry Boots.") != 1 or _lines(gs, QuestEngine.phone_line(str(_quest()["rewards"]["phone"]))) != 1:
			return "Vance signs it off once: %s" % [gs.phone_log]
		if not gs.packs_wet.is_empty():
			return "Dry boots, dry pack."
		# The second find past the pool, and a crossing the next day: nothing more.
		if _take(commands, past[1]) != "":
			return "The second find is there to take."
		GameClock.elapsed_days += 1.0
		gs.update_quests()
		if _pump(commands) != "" or _take(commands, _finds_in(_today(gs), NORTH)[0]) != "":
			return "Another crossing the next day."
		if gs.skill_xp(SKILL, HOST) != xp + _reward() or _lines(gs, "QUEST DONE: Dry Boots.") != 1:
			return "It pays once."
		return "")


func test_a_find_on_the_near_side_does_not_finish_it() -> String:
	return _run(func(commands: Node, gs: GameStateScript) -> String:
		gs.update_quests()
		if _pump(commands) != "" or _take(commands, _finds_in(_today(gs), -1)[0]) != "":
			return "The landing's find, with the trunk pool drained."
		if gs.action_count(GameStateScript.AQUIFER_FIND_COUNT, HOST) != 1:
			return "The find was counted as a find."
		return "" if _holds(gs) and not QuestEngine.is_done(gs, QUEST, HOST) else "A near side find is not a crossing.")


func test_a_deeper_floor_counts_too() -> String:
	return _run(func(commands: Node, gs: GameStateScript) -> String:
		gs.update_quests()
		if _pump(commands, HOST, 2) != "" or _take(commands, _finds_in(_today(gs, 2), NORTH)[0], HOST, 2) != "":
			return "The crossing at depth 2."
		return "" if QuestEngine.is_done(gs, QUEST, HOST) else "A crossing at depth 2 counts.")


# --- Farms from before --------------------------------------------------------------

## A save from before the quest, made the day the player pumped the pool and took both
## finds past it: offered on load, unpaid, and done by the next crossing.
func test_an_old_save_that_crossed_already_is_offered_it_and_can_finish() -> String:
	return _run(func(commands: Node, gs: GameStateScript) -> String:
		if _pump(commands) != "":
			return "The pump."
		for find: Dictionary in _finds_in(_today(gs), NORTH):
			if _take(commands, find) != "":
				return "Both finds past the pool."
		(gs.action_counts[HOST] as Dictionary).erase(AquiferDepth.DRY_CROSSING_COUNT)  # the old build kept none
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		(saved["quests_known"] as Array).erase(QUEST)
		var old: GameStateScript = _farm()
		commands.state = old
		gs.free()
		if old.farm_dict_problem(saved) != "" or old.farm_from_dict(saved) != "":
			return "The old save loads: %s" % old.farm_dict_problem(saved)
		var xp: int = old.skill_xp(SKILL, HOST)
		old.update_quests_on_load()
		if not _holds(old) or QuestEngine.is_done(old, QUEST, HOST) or old.skill_xp(SKILL, HOST) != xp:
			return "Offered on load, and nothing paid for the old crossing."
		GameClock.elapsed_days += 1.0
		old.update_quests()
		if _pump(commands) != "" or _take(commands, _finds_in(_today(old), NORTH)[0]) != "":
			return "The next day's crossing."
		if not QuestEngine.is_done(old, QUEST, HOST) or old.skill_xp(SKILL, HOST) != xp + _reward():
			return "The next crossing finishes it."
		# Saved done and opened again: not offered, not paid.
		var again: Dictionary = bytes_to_var(var_to_bytes(old.farm_to_dict()))
		var reopened: GameStateScript = _farm()
		commands.state = reopened
		old.free()
		if reopened.farm_from_dict(again) != "":
			return "The finished save loads."
		reopened.update_quests_on_load()
		GameClock.elapsed_days += 1.0
		reopened.update_quests()
		if _pump(commands) != "" or _take(commands, _finds_in(_today(reopened), NORTH)[0]) != "":
			return "A crossing after it is done."
		return "" if reopened.skill_xp(SKILL, HOST) == xp + _reward() else "A finished quest was paid twice.")


func test_a_crossing_before_the_offer_neither_pays_nor_blocks() -> String:
	return _run(func(commands: Node, gs: GameStateScript) -> String:
		var past: Array[Dictionary] = _finds_in(_today(gs), NORTH)
		if _pump(commands) != "" or _take(commands, past[0]) != "" or gs.action_count(AquiferDepth.DRY_CROSSING_COUNT, HOST) != 1:
			return "A crossing before the offer is counted."
		gs.update_quests()
		if not _holds(gs) or QuestEngine.is_done(gs, QUEST, HOST):
			return "It is offered, and waits for a crossing of its own."
		# The pool is still dry today: the other find past it does.
		if _take(commands, past[1]) != "" or not QuestEngine.is_done(gs, QUEST, HOST):
			return "The next find past the pool finishes it."
		return "")


# --- Nobody is left behind ----------------------------------------------------------

## A rover still past the pool at 06:00 stays where it is while the water comes back. The
## pump reaches the pool from that side too, so the way home opens again, on every floor.
func test_the_morning_refill_leaves_nobody_past_the_pool() -> String:
	return _run(func(commands: Node, gs: GameStateScript) -> String:
		gs.update_quests()
		if _pump(commands) != "":
			return "The pump."
		_stand(gs, _at_find(_today(gs), _finds_in(_today(gs), NORTH)[0]))
		GameClock.elapsed_days += 1.0
		gs._on_day_started(_day())
		var data: Dictionary = _today(gs)
		var at: Vector2i = AquiferDepth.cell_in(data["grid"], (gs.rover_transforms[gs.TUNNEL_ROVER] as Transform3D).origin)
		if at in ZoneDepth.reachable(data["grid"], ZoneDepth.UP_CELL):
			return "The test wants the rover cut off by the refilled pool: %s" % at
		_stand(gs, _bank_from(data, "p0", at))
		if commands.execute(HOST, &"use_pump", ["p0", _day()]) != "":
			return "The pump works from the far side."
		if not at in ZoneDepth.reachable(_today(gs)["grid"], ZoneDepth.UP_CELL):
			return "The way up is open again."
		if not _holds(gs) or QuestEngine.is_done(gs, QUEST, HOST):
			return "The quest waits for a find."
		return "" if _take(commands, _finds_in(_today(gs), NORTH)[0]) == "" and QuestEngine.is_done(gs, QUEST, HOST) else "It can be done that day.")


func test_every_deep_pool_can_be_pumped_from_its_far_side() -> String:
	var problems: Array[String] = []
	for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
		for day: int in range(1, 31):
			var data: Dictionary = AquiferDepth.layout(SEED, depth, day)
			for pool: Dictionary in data["pools"]:
				var room: int = {"p0": NORTH, "p1": 0, "p2": 1}[str(pool["id"])]
				for find: Dictionary in _finds_in(data, room):
					if AquiferDepth.is_deep(pool) and _bank_from(data, str(pool["id"]), find["cell"]).x > 1.0e5:
						problems.append("Depth %d, day %d: no pumping %s from %s" % [depth, day, pool["id"], find["cell"]])
	return "\n".join(problems.slice(0, 8))


# --- With a friend ------------------------------------------------------------------

func test_a_guest_crosses_over_a_connection_and_each_player_is_paid_for_their_own() -> String:
	var held_day: float = GameClock.elapsed_days
	var held_players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = 2.2
	var host: Node = _host()
	var gs: GameStateScript = host.commands.state
	_ready_farm(gs)
	var guest: Node = _guest(host)
	CoopSession.players.assign(host.players)
	var problem: String = _guest_crossing(host, guest, gs)
	CoopSession.players.assign(held_players)
	GameClock.elapsed_days = held_day
	return _finish(problem)


func _guest_crossing(host: Node, guest: Node, gs: GameStateScript) -> String:
	# A guest who came along as a passenger: their own arrival report is the visit.
	gs._note_player_visit(GUEST, ZONE)
	var both: Array[String] = [HOST, GUEST]
	gs.update_quests(both)
	if not _holds(gs, HOST) or not _holds(gs, GUEST):
		return "Each player is offered their own: %s" % [gs.player_quest_state]
	var past: Array[Dictionary] = _finds_in(_today(gs), NORTH)
	_stand(gs, _bank(_today(gs), "p0"), both)
	if _ask(guest, &"use_pump", ["p0", _day()]) != "":
		return "The guest pumps the farm's pool."
	var data: Dictionary = _today(gs)
	if AquiferDepth.seal_problem(data, str(past[0]["id"])) != "":
		_stand(gs, AquiferDepth.seal_position(data["seals"][0]), both)
		if _ask(guest, &"shut_valve", [str(data["seals"][0]["id"]), _day()]) != "":
			return "The guest shuts the seal."
	var host_xp: int = gs.skill_xp(SKILL, HOST)
	var guest_xp: int = gs.skill_xp(SKILL, GUEST)
	_stand(gs, _at_find(data, past[0]), both)
	if not AquiferDepth.result_ok(_ask(guest, &"take_find_result", [str(past[0]["id"]), _day()])):
		return "The guest takes the find past the pool."
	if not QuestEngine.is_done(gs, QUEST, GUEST) or gs.skill_xp(SKILL, GUEST) != guest_xp + _reward():
		return "The guest is paid for it."
	if QuestEngine.is_done(gs, QUEST, HOST) or gs.skill_xp(SKILL, HOST) != host_xp:
		return "The host did not cross and is not paid."
	# The pool a friend drained serves the host as well.
	if _take(host.commands, past[1]) != "" or not QuestEngine.is_done(gs, QUEST, HOST):
		return "The host's own find finishes the host's."
	if gs.skill_xp(SKILL, HOST) != host_xp + _reward() or gs.skill_xp(SKILL, GUEST) != guest_xp + _reward():
		return "Each is paid once."
	return ""


func _ask(end: Node, action: StringName, args: Array) -> Variant:
	var got: Array = _request(end, action, args)
	_until(func() -> bool: return not got.is_empty())
	return got[0] if not got.is_empty() else "No answer to %s." % action
