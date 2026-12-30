extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const SOLVE: StringName = &"solve_false_weight"


func _send(guest: Node, args: Array, accepted: bool) -> bool:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var reply: Array = _request(guest, SOLVE, args)
	return _both(func() -> bool: return not reply.is_empty()) and reply[0] is String and (reply[0] == "") == accepted


func test_guest_solves_and_late_join_sees_both_players() -> String:
	if SOLVE not in FarmCommands.ACTIONS or SOLVE not in CoopWalkers.ON_FOOT or SOLVE in CoopWalkers.WHILE_RIDING:
		return "Solving must be available on foot and blocked while riding."
	return _play(_share)


func test_thirty_solves_open_the_third_set_for_each_player() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var problem: String = _book(farm, who, 15)
		if problem != "":
			return problem
		var at: Vector3 = FalseWeight.TABLE
		farm.walkers_node.moon_moved(Shuttle.BELT, at, 0.0, 0.0)
		farm.walkers_node._moon_walked(who, [at.x, at.y, at.z, 0.0, 0.0, WalkersScript.moon_tag(Shuttle.BELT)], Time.get_ticks_msec())
		var day: int = GameClock.get_day_index()
		var row: Dictionary = {"day": day, "count": 29, "neat": 0, "today": ["0sound"]}
		farm.false_weights = {"total": 58, "rows": {HOST: row, who: row.duplicate(true)}}
		var weights := preload("res://tests/test_false_weight.gd").new()
		var second: Array = weights._args(farm, 1)
		var third: Array = weights._args(farm, 2)
		if FalseWeight.daily(farm, HOST) != 2 or _host_end.commands.execute(HOST, SOLVE, third) == "":
			return "The farm total opened the host's third set at 29."
		if _host_end.commands.execute(HOST, SOLVE, second) != "" or FalseWeight.daily(farm, HOST) != 3:
			return "The host's 30th solve did not open the third set."
		if _host_end.commands.execute(HOST, SOLVE, third) != "":
			return "The host could not solve the third set today."
		# Only the guest's copy says they have solved 30.
		copy.false_weights = FalseWeight.record(farm.false_weights, who, day, 1, "neat")
		if FalseWeight.daily(copy, who) != 3 or FalseWeight.daily(farm, who) != 2 or not _send(guest, third, false):
			return "The guest's own count or the host's solves opened the third set at 29."
		if not _send(guest, second, true) or FalseWeight.daily(farm, who) != 3 or not _send(guest, third, true):
			return "The guest could not solve the third set after 30 solves."
		for player: String in [HOST, who]:
			if FalseWeight.row(farm.false_weights, player).count != 31 or FalseWeight.daily(farm, player) != 3:
				return "Lost the third set for %s." % player
			farm.player_skill_xp[player] = {"metrology_theory": farm.xp_for_level(60)}
			if farm.skill_perk("extra_weight", player) <= 0:
				return "Level 60 did not turn the level perk on for %s." % player
			if FalseWeight.daily(farm, player) != 3:
				return "The level perk and the solve count must share one extra set."
		return "")


func test_a_full_farm_forgets_a_solver_for_everyone() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var present: Array[String] = [HOST, copy.local_player_id]
		var stranger: String = farm.let_in_guest("stranger", {}, present)
		var number: int = 0
		while farm.guest_ids.size() < GameStateScript.MAX_KNOWN_GUESTS:
			farm.let_in_guest("%032x" % number, {}, present)
			number += 1
		var day: int = GameClock.get_day_index()
		for player: String in [stranger, copy.local_player_id]:
			farm.false_weights = FalseWeight.record(farm.false_weights, player, day, 0, "neat")
		farm.false_weights_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.false_weights == farm.false_weights) or not copy.false_weights.rows.has(stranger):
			return "The guest never saw the stranger's row."
		var late: Node = _join()
		if late == null:
			return "No late join."
		_now += 1000000
		_host_sync.tick(_now)
		var same: bool = _both(func() -> bool: return copy.false_weights == farm.false_weights and late.commands.state.false_weights == farm.false_weights)
		if not same or farm.false_weights.total != 2 or farm.false_weights.rows.keys() != [copy.local_player_id]:
			return "The forgotten row or the total is wrong: %s" % farm.false_weights
		return farm.farm_dict_problem(farm.farm_to_dict()))


func _book(farm: GameStateScript, who: String, first_day: int = 0) -> String:
	farm.credits = 5000
	farm.shuttle_licensed = true
	farm.lab_xp = farm.xp_for_level(40)
	_walk(HOST, Shuttle.TERMINAL_AT)
	_walk(who, Shuttle.TERMINAL_AT)
	for day: int in range(first_day, first_day + 40):
		GameClock.elapsed_days = float(day) + 0.1
		if Shuttle.haul_open(Shuttle.BELT, GameClock.elapsed_days) and not TunnelRecall.closed(GameClock.elapsed_days):
			var cost: Dictionary = Shuttle.haul_cost(Shuttle.BELT, 2, farm.camp_supplies)
			return farm.book_long_haul(Shuttle.BELT, [HOST, who], int(cost.total), HOST)
	return "No open belt window."


func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var problem: String = _book(farm, who)
	if problem != "":
		return problem
	var day: int = GameClock.get_day_index()
	var answer: int = FalseWeight.answer(copy.world_seed, day, 0)
	var args: Array = [day, 0, absi(answer), FalseWeight.plan(answer, 0)]
	var at: Vector3 = FalseWeight.TABLE
	# A guest gets the walkers' slack past the plain reach.
	var edge: float = FalseWeight.REACH + WalkersScript.AREA_SLACK_M
	var near: Vector3 = at + Vector3.RIGHT * (edge - 0.05)
	var far: Vector3 = at + Vector3.RIGHT * (edge + 0.05)
	var before: Dictionary = farm.false_weights.duplicate(true)
	var walkers: WalkersScript = farm.walkers_node
	walkers.moon_moved(Shuttle.BELT, at, 0.0, 0.0)
	var now: int = Time.get_ticks_msec()
	var tag: String = WalkersScript.moon_tag(Shuttle.BELT)
	walkers._moon_walked(who, [far.x, far.y, far.z, 0.0, 0.0, tag], now - 1000)
	if not walkers.on_moon.has(who) or not _send(guest, args, false):
		return "The host should refuse a distant guest even while standing at the table."
	walkers._moon_walked(who, [near.x, near.y, near.z, 0.0, 0.0, tag], now)
	farm.player_places[who] = [Shuttle.OUTER_MOONS, 0]
	if not _send(guest, args, false) or farm.false_weights != before:
		return "The guest must be at the belt to solve."
	farm.player_places[who] = [Shuttle.BELT, 0]
	walkers.moon_moved(Shuttle.BELT, far, 0.0, 0.0)
	var redraws: Array[int] = [0]
	copy.false_weights_changed.connect(func() -> void: redraws[0] += 1)
	if not _send(guest, args, true) or not _send(guest, args, false):
		return "The guest should solve once today."
	walkers.moon_moved(Shuttle.BELT, at, 0.0, 0.0)
	if _host_end.commands.execute(HOST, SOLVE, args) != "":
		return "The guest's solve blocked the host."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.false_weights == farm.false_weights) or redraws[0] == 0:
		return "The guest missed the update or its signal."
	var late: Node = _join()
	if late == null:
		return "No late join."
	for state: GameStateScript in [farm, copy, late.commands.state]:
		var book: Dictionary = state.false_weights
		if book.total != 2 or book.rows.size() != 2 or book != farm.false_weights:
			return "The shared record should show two solves."
		for player: String in [HOST, who]:
			var row: Dictionary = book.rows.get(player, {})
			if row.get("count") != 1 or row.get("day") != day:
				return "Missing today's solve for %s." % player
		var sections: Array[Dictionary] = Notebook.sections(Notebook.COLONY, state, state.local_player_id)
		sections.assign(sections.filter(func(one: Dictionary) -> bool: return one.title == "BELT OUTPOST"))
		if sections.size() != 1:
			return "The Colony page needs one belt outpost section."
		var entry: Dictionary = sections[0].rows.back()
		if entry.id != "false_weight" or entry.found != (state != late.commands.state):
			return "The shared solve did not appear in the notebook."
	return ""
