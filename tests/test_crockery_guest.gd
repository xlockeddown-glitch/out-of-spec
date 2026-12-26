extends "res://tests/coop_farm.gd"

const Tray := preload("res://tests/test_crockery_tray.gd")
const HOST: String = GameState.HOST_PLAYER_ID

func test_guest_race_drop_and_late_join() -> String:
	return _play(_share)

func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day: int = GameClock.get_day_index()
	var pair := Crockery.pair(farm.world_seed, day)
	var args: Array = [pair[0], day, Tray.solution(pair[0]), 0]
	if pair != Crockery.pair(copy.world_seed, day) or not CoopSession.plain_arguments(args):
		return "Bad wire or daily tray."
	_walk(HOST, Crockery.site(farm))
	_walk(who, Vector2.ZERO)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	if _works(guest, &"mend_crockery", args) == "" or not farm.crockery.is_empty():
		return "Used the host's position."
	_walk(who, Crockery.site(farm))
	var bad: Array = args.duplicate()
	bad[2] = Crockery.move(0, 0, 0).repeat(2) + args[2]
	if _works(guest, &"mend_crockery", bad) == "" or not farm.crockery.is_empty():
		return "Guest claimed clean."
	var pending := _request(guest, &"mend_crockery", args)
	if not pending.is_empty() or not _host_end.commands.execute(HOST, &"mend_crockery", args).ok:
		return "Host couldn't go first."
	if not _both(func() -> bool: return not pending.is_empty()) or not pending[0].ok:
		return "Guest lost the race. %s" % [pending]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.crockery == farm.crockery):
		return "Guest missed the shelf."
	var late: Node = _join()
	if late == null:
		return "No late join."
	for state: GameStateScript in [farm, copy, late.commands.state]:
		if state.crockery.shelf != [pair[0]] or state.crockery.counts != {HOST: 1, who: 1} or state.skill_xp("archaeology", who) != 4 or state.skill_xp("archaeology", HOST) != 4:
			return "Two menders need one shelf and separate XP."
	guest.leave()
	if not _both(func() -> bool: return not farm.walkers_node.is_out(who)) or not farm.crockery.done.has(who):
		return "Lost credit on disconnect."
	farm._forget_a_guest([HOST, late.commands.state.local_player_id])
	return "" if who not in farm.crockery.done and who not in farm.crockery.counts and farm.crockery.shelf == [pair[0]] else "Forgot the wrong thing."
