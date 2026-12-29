extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const DECK: String = Shuttle.OUTER_MOONS


func _patch(guest: Node, args: Array) -> String:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _ask(guest, &"patch_suit", args)


func _stand_guest(who: String, distance: float) -> bool:
	var walkers: Node = _host_end.commands.walkers
	var at: Vector3 = SuitPatches.AT + Vector3.RIGHT * distance
	walkers.on_moon.erase(who)
	walkers._moon_walked(who, [at.x, at.y, at.z, 0.0, 0.0, walkers.moon_tag(DECK)], Time.get_ticks_msec())
	return walkers.on_moon.has(who)


func test_two_players_patch_the_same_panel_and_forget_a_guest() -> String:
	return _play(_share)


func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day: int = GameClock.get_day_index()
	var proof: String = SuitPatches.panel(copy.world_seed, day, 0).solution
	var args: Array = [day, 0, proof]
	farm.open_camp(DECK)
	farm._fly_party([HOST, who], DECK, Shuttle.haul_end(DECK, GameClock.elapsed_days), true)
	_host_end.commands.walkers.moon_moved(DECK, SuitPatches.AT, 0.0, 0.0)
	var edge: float = SuitPatches.REACH + CoopWalkers.AREA_SLACK_M
	if not _stand_guest(who, edge + 0.1):
		return "The host missed the guest's position on deck."
	if _patch(guest, args) == "" or farm.suits_mended != 0 or farm.suit_rows.has(who):
		return "The guest used the host's reach."
	if not _stand_guest(who, edge - 0.1):
		return "The host missed the guest's step towards the panel."
	var reply: String = _patch(guest, args)
	if reply != "" or farm.suits_mended != 1 or farm.suit_rows.get(who, {}).get("count") != 1:
		return "The guest could not mend the first suit. " + reply
	var xp: int = farm.skill_xp("suit_ops", who)
	if xp <= 0 or farm.skill_xp("suit_ops", HOST) != 0:
		return "Only the guest should have earned XP."
	if _patch(guest, args) == "" or farm.suits_mended != 1 or farm.skill_xp("suit_ops", who) != xp:
		return "The guest earned credit twice for the same suit."
	if _host_end.commands.execute(HOST, &"patch_suit", args) != "":
		return "The guest used up the host's first panel."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.suits_mended == 2):
		return "The guest missed the shared total."
	var late: Node = _join()
	if late == null:
		return "A third player could not join."
	for state: GameStateScript in [farm, copy, late.commands.state]:
		if state.suits_mended != 2 or state.suit_rows != farm.suit_rows:
			return "The players disagree on the suits mended."
		for player: String in [HOST, who]:
			if state.suit_rows.get(player, {}).get("count") != 1 or state.skill_xp("suit_ops", player) != xp:
				return "Missing repair or XP for " + player
	_host_end.player_left.connect(farm.forget_place)
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players):
		return "The first guest did not leave."
	farm._forget_a_guest(_host_end.players)
	if not farm.suit_rows.has(who):
		return "A guest on an open long haul was forgotten."
	# The haul comes home; now the absent guest can be forgotten.
	farm.shuttle_trips[who]["ends_at"] = GameClock.elapsed_days
	farm._forget_a_guest(_host_end.players)
	var loaded: GameStateScript = GameStateScript.new()
	loaded.build_registry()
	var problem: String = loaded.farm_from_dict(farm.farm_to_dict())
	var kept: bool = loaded.suits_mended == 2 and loaded.suit_rows == farm.suit_rows
	loaded.free()
	if problem != "" or not kept or farm.suit_rows.has(who) or not farm.suit_rows.has(HOST):
		return "Forgetting a guest damaged the saved repairs. " + problem
	var fresh: Node = _join()
	if fresh == null or fresh.commands.state.suits_mended != 2 or fresh.commands.state.suit_rows != farm.suit_rows:
		return "A new player missed the repairs after the first guest was forgotten."
	return ""
