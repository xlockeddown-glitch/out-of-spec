extends RefCounted

const Book: GDScript = preload("res://tests/test_burrow_book.gd")
const SKILLS: Array[String] = ["uncertainty", "husbandry", "calibration"]
const ACTIONS: Array[StringName] = [&"sticks_step", &"burrow_round", &"test_curio"]
const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Jobs: GDScript = preload("res://tests/test_small_daily_jobs.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
var _net: Net = Net.new()


func _stand(who: String, room: String, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	_net._host_end.commands.walkers.enter_area(who, room, [at.x, at.y, at.z, 0.0, 0.0])


func _race(one: Node, two: Node, action: StringName, args: Array) -> Array:
	for link: Dictionary in _net._host_end._links.values():
		link.tokens = float(CoopSession.BURST)
	return _net._race(one, two, action, args)


func _records(farm: Farm) -> Array:
	return [farm.sticks_state, farm.burrow_end_state, farm.boasts, farm.curios, farm.player_skill_xp,
		farm.credits, farm.action_counts].duplicate(true)


func _free(farm: Farm, guest: Node, action: StringName, args: Array, reason: String = "") -> String:
	var before: Array = _records(farm)
	var start: float = GameClock.elapsed_days
	var result: Variant = _net._ask(guest, action, args)
	if not result is Dictionary or result.get("ok", true) or before != _records(farm) or start != GameClock.elapsed_days:
		return "%s was not refused for free. %s" % [action, result]
	if reason != "" and result.get("reason") != reason:
		return "Expected %s for %s, got %s." % [reason, args, result]
	return ""


func _moon(farm: Farm, who: String, far: bool) -> void:
	farm.walkers_node.out.erase(who)
	farm.player_places[who] = [Shuttle.HULLABALOO, 0]
	var at: Vector3 = HullabalooTown.spot(HullabalooHub.ARRIVE_FLAT if far else HullabalooHub.READ_AT.Bench)
	farm.walkers_node.on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _box(farm: Farm, day: int, who: String) -> Array:
	var piece: Dictionary = Jobs.piece_for(farm.world_seed, day)
	farm.curios = CurioCase.with_carried(farm.curios, piece.curio, who)
	var answer: float = CurioCase.solve(piece.kind, piece.readings, piece.claim).answer
	return [piece.curio, "%s@%d" % [CurioCase.kind(piece.kind).test, day], answer]


func _args(farm: Farm, day: int, who: String) -> Array:
	return [["log", day], [Book.KIND, day, BurrowBook.at_home(Book.KIND, 6, day)], _box(farm, day, who)]


func _ready(farm: Farm) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(21, 20.0)
	farm.sticks_state = Jobs.GREETED.duplicate()
	farm.burrow_end_state = Book.new()._counted()
	farm.sticks_changed.emit()
	farm.burrow_end_changed.emit()


func test_farm_distance_and_timing_refusals_are_free() -> String:
	return _net._play(func(farm: Farm, guest: Node) -> String:
		_ready(farm)
		var who: String = guest.commands.state.local_player_id
		var args: Array = _args(farm, 21, who)
		for i: int in ACTIONS.size():
			var why: String = _free(farm, guest, ACTIONS[i], args[i])
			if why != "":
				return why
		_stand(who, BShift.ID, BShift.CELLS.urn)
		var problem: String = _free(farm, guest, ACTIONS[0], args[0])
		_stand(who, BShift.ID, BShift.CELLS.book)
		farm.sticks_state.merge({"said": "", "day": -1}, true)
		problem += _free(farm, guest, ACTIONS[0], args[0])
		farm.sticks_state = Jobs.GREETED.duplicate()
		problem += _free(farm, guest, ACTIONS[0], ["log", 20])
		_stand(who, BurrowEnd.ID, BurrowEnd.CELLS.cards)
		problem += _free(farm, guest, ACTIONS[1], args[1])
		_stand(who, BurrowEnd.ID, BurrowEnd.CELLS.bays)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(21, 12.0)
		problem += _free(farm, guest, ACTIONS[1], args[1])
		GameClock.elapsed_days = GameClock.elapsed_at_hour(21, 20.0)
		problem += _free(farm, guest, ACTIONS[1], [Book.KIND, 20, 0])
		farm.walkers_node.leave_area(who)
		_moon(farm, who, true)
		problem += _free(farm, guest, ACTIONS[2], args[2])
		_moon(farm, who, false)
		# Only "test@day" for today is a test. Any other shape is refused for free.
		var test_id: String = str(args[2][1]).get_slice("@", 0)
		for bad: String in [test_id, "@21", test_id + "@x", test_id + "@21@21", test_id + "@", test_id + "@021"]:
			problem += _free(farm, guest, ACTIONS[2], [args[2][0], bad, args[2][2]], CurioCase.line("fresh"))
		GameClock.elapsed_days += 1.0
		problem += _free(farm, guest, ACTIONS[2], args[2])
		GameClock.elapsed_days -= 2.0
		return problem + _free(farm, guest, ACTIONS[2], args[2]))


func _visit(farm: Farm, who: String, index: int) -> void:
	match index:
		0:
			_stand(who, BShift.ID, BShift.CELLS.book)
		1:
			_stand(who, BurrowEnd.ID, BurrowEnd.CELLS.bays)
		2:
			farm.walkers_node.leave_area(who)
			_moon(farm, who, false)


func test_guest_alone_then_another_joins() -> String:
	return _net._play(func(farm: Farm, guest: Node) -> String:
		_ready(farm)
		var copy: Farm = guest.commands.state
		var who: String = copy.local_player_id
		var args: Array = _args(farm, 21, who)
		for i: int in ACTIONS.size():
			_visit(farm, who, i)
			var result: Variant = _net._ask(guest, ACTIONS[i], args[i])
			if not result is Dictionary or not result.ok or farm.skill_xp(SKILLS[i], who) != 30 or farm.skill_xp(SKILLS[i]) != 0:
				return "Guest alone at %s: %s" % [ACTIONS[i], result]
		_net._now += 1000000
		_net._host_sync.tick(_net._now)
		if not _net._both(func() -> bool: return _records(farm) == _records(copy)):
			return "The guest missed a page or XP."
		var late: Node = _net._join()
		if late == null:
			return "No late guest."
		var arrived: Farm = late.commands.state
		if arrived.sticks_state.get("logged_day") != 21 or arrived.burrow_end_state.get("doors_day") != 21 or arrived.boasts.get("featured_day") != 21:
			return "Late guest saw yesterday's work."
		CoopSession.players.assign(_net._host_end.players)
		GameClock.elapsed_days += 1.0
		var next: String = arrived.local_player_id
		args = _args(farm, 22, next)
		for i: int in ACTIONS.size():
			_visit(farm, next, i)
			var reply: Variant = _net._ask(late, ACTIONS[i], args[i])
			if not reply is Dictionary or not reply.ok or farm.skill_xp(SKILLS[i], next) != 30 or farm.skill_xp(SKILLS[i], who) != 30:
				return "The next day's %s was not available to the late guest. %s" % [ACTIONS[i], reply]
		return "")


func test_two_guests_answer_together() -> String:
	return _net._play(func(farm: Farm, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "No second guest."
		CoopSession.players.assign(_net._host_end.players)
		_ready(farm)
		var first: String = one.commands.state.local_player_id
		var other: String = two.commands.state.local_player_id
		var args: Array = _args(farm, 21, first)
		var lines: Array[String] = [SticksCase.line("urn_again"), BurrowCase.line("round/logged"), CurioCase.line("already")]
		for i: int in ACTIONS.size():
			for who: String in [first, other]:
				_visit(farm, who, i)
			var replies: Array = _race(one, two, ACTIONS[i], args[i])
			var a: int = farm.skill_xp(SKILLS[i], first)
			var b: int = farm.skill_xp(SKILLS[i], other)
			if replies.size() != 2 or [a, b] not in [[30, 0], [0, 30]] or farm.skill_xp(SKILLS[i]) != 0:
				return "One winner needed for %s. %s" % [ACTIONS[i], replies]
			var late: Dictionary = replies[1 if a > 0 else 0]
			if late.ok or late.get("reason", late.get("line", "")) != lines[i] or lines[i].is_empty():
				return "The second player needs a kind word. %s" % replies
		return "")
