class_name CaveTurns
extends RefCounted
## The host's side of every cave job: who holds which place, for how long, and who gets paid.
## `job` is the job's CaveJobs entry. Its script holds the places, the words and the deal.

const OVER := "That turn is over."
const HANDS := "Finish what you're doing first."
const HEATER := "Your hands are full. Take the heater to the frozen door first."
const TURN_MS := 300000 # a held place goes back after this long, so nobody keeps it all day


static func _turns(farm: Node, job: Dictionary) -> Dictionary:
	return farm.get(job.turns)


static func _answers(farm: Node, job: Dictionary) -> Dictionary:
	return farm.get(job.answers)


## The first of `ways` with a wall beside `cell`.
static func wall_side(area_id: String, cell: Vector2i, ways: Array[Vector2i]) -> Vector2i:
	var area := WalkArea.get_area(area_id)
	for way: Vector2i in ways:
		if area.char_at(cell + way) == WalkArea.WALL:
			return way
	return Vector2i.ZERO


## A place stays done for the whole farm, so a retired guest's passes to the host.
static func forget_guest(farm: Node, job: Dictionary, who: String) -> void:
	var finished: Dictionary = farm.get(job.book).get("done", {})
	if who not in finished:
		return
	var host: Array = finished.get_or_add(GameState.HOST_PLAYER_ID, [])
	for slot: int in finished[who]:
		if slot not in host:
			host.append(slot)
	finished.erase(who)
	farm.emit_signal(job.signal)


static func done(book: Dictionary, slot: int, day: int) -> bool:
	if book.get("day") != day:
		return false
	for slots: Array in book.get("done", {}).values():
		if slot in slots:
			return true
	return false


## This player's own finish, for the screen: done() counts anybody's.
static func done_by(book: Dictionary, who: String, slot: int, day: int) -> bool:
	return book.get("day") == day and slot in book.get("done", {}).get(who, [])


static func expired(turn: Dictionary) -> bool:
	return Time.get_ticks_msec() > turn.until


## Frees a turn that ran out and keeps the line for its owner's finish.
static func _lapse(farm: Node, job: Dictionary, who: String, turn: Dictionary) -> void:
	cancel(farm, job, who, turn.ticket)
	_answers(farm, job)[who] = {"ok": false, "ticket": turn.ticket, "reason": job.script.LAPSED}


static func near(walkers: Node, who: String, turn: Dictionary) -> bool:
	if not walkers.is_in_area(who, turn.area):
		return false
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	return at.distance_to(turn.at) <= WalkArea.REACH_M + CoopWalkers.AREA_SLACK_M


static func _check(farm: Node, job: Dictionary, who: String, turn: Dictionary) -> String:
	var walkers: Node = farm._walkers()
	if turn.day != GameClock.get_day_index() or who not in farm.players_present():
		return OVER
	if done(farm.get(job.book), turn.slot, turn.day):
		return job.script.TAKEN
	var cell: Vector2i = job.script.place(farm, turn.slot, turn.day)
	if cell == job.script.NONE or cell != turn.get("cell", cell):
		return job.script.MOVED
	turn.cell = cell
	turn.at = job.script.center(cell)
	if not near(walkers, who, turn):
		return job.script.AWAY
	var state: WalkAreaState = farm.walk_area_state(turn.area)
	var area := state.area
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var here := area.world_to_cell(at)
	var origin := area.cell_to_world(Vector2i.ZERO)
	if not state.reachable(area.spawn_cell).has(here) or not state.reachable(here).has(turn.cell) or not HandMining.clear_segment(
			area.rows, (at - origin) / WalkArea.CELL_M, (turn.at - origin) / WalkArea.CELL_M, state):
		return job.script.BLOCKED
	return ""


static func start(farm: Node, job: Dictionary, who: String, slot: int, day: int, mode: int, page: int) -> Dictionary:
	if FarmCommands.guest or (who != GameState.HOST_PLAYER_ID and who not in farm.guest_ids.values()) \
			or day != GameClock.get_day_index() or day < 0 or day > SurveyNails.LIMIT or slot < 0 or slot >= job.count \
			or mode not in MinigameSettings.Mode.values() or page > 0:
		return {"ok": false, "reason": OVER}
	var turns := _turns(farm, job)
	var held: Dictionary = turns.get(who, {})
	if not held.is_empty() and expired(held):
		_lapse(farm, job, who, held)
		held = {}
	if not held.is_empty() and held.slot != slot:
		return {"ok": false, "reason": job.script.OTHER}
	for other: String in turns.keys():
		if other != who:
			var other_turn: Dictionary = turns[other]
			if expired(other_turn):
				_lapse(farm, job, other, other_turn)
			elif other_turn.day == day and other_turn.slot == slot:
				return {"ok": false, "reason": job.script.BUSY}
	var turn := {"area": job.area, "slot": slot, "day": day, "page": page}
	var why := _check(farm, job, who, turn if held.is_empty() else held)
	if why != "":
		if not held.is_empty():
			cancel(farm, job, who, held.ticket)
		return {"ok": false, "reason": why}
	if not held.is_empty():
		if farm._stack_hands_busy(who, true):
			cancel(farm, job, who, held.ticket)
			return {"ok": false, "reason": HANDS}
		held.page = page
		return held.answer.duplicate()
	if farm._stack_hands_busy(who):
		return {"ok": false, "reason": HANDS}
	if farm.walk_heaters.get(who) == job.area:
		var state: WalkAreaState = farm.walk_area_state(job.area)
		for door: Dictionary in state.area.doors: # only an unthawed door still wants the heater
			if door.get("kind") == "frozen" and not state.door_open(door.id):
				return {"ok": false, "reason": HEATER}
	var level: int = farm.skill_level(job.script.SKILL, who)
	turn.ticket = Time.get_ticks_usec()
	turn.answer = {"ok": true, "ticket": turn.ticket, "mode": mode, "level": level}
	turn.from = Time.get_ticks_msec() + int(job.script.deal(farm, slot, day, level, mode).wait)
	turn.until = Time.get_ticks_msec() + TURN_MS
	_answers(farm, job).erase(who)
	turns[who] = turn
	if mode != MinigameSettings.Mode.OFF:
		farm._walkers().mining_pose(who, turn.area, job.id, job.pose, mode)
	return turn.answer.duplicate()


static func cancel(farm: Node, job: Dictionary, who: String, ticket: int) -> String:
	var turn: Dictionary = _turns(farm, job).get(who, {})
	if turn.get("ticket") == ticket or (ticket < 0 and turn.get("page") == ticket):
		_turns(farm, job).erase(who)
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			farm._walkers().mining_pose(who, turn.area, job.id, "")
	return ""


static func tell_joiner(walkers: Node, job: Dictionary, player: String) -> void:
	var turns := _turns(walkers.farm, job)
	for who: String in turns:
		var turn: Dictionary = turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, turn.area, job.id, job.pose, turn.answer.mode, player)


static func reset(farm: Node, job: Dictionary) -> void:
	var turns := _turns(farm, job)
	for who: String in turns.keys():
		cancel(farm, job, who, turns[who].ticket)
	_answers(farm, job).clear()


static func prune(farm: Node, job: Dictionary) -> void:
	var turns := _turns(farm, job)
	for who: String in turns.keys():
		var turn: Dictionary = turns[who]
		if expired(turn):
			_lapse(farm, job, who, turn)
		elif turn.day != GameClock.get_day_index() or not near(farm._walkers(), who, turn):
			cancel(farm, job, who, turn.ticket)


static func finish(farm: Node, job: Dictionary, who: String, ticket: int, picks: int) -> Dictionary:
	if FarmCommands.guest:
		return {"ok": false, "reason": OVER}
	var kept: Dictionary = _answers(farm, job).get(who, {})
	if kept.get("ticket") == ticket and (not kept.ok or farm.get(job.book).get("day") == GameClock.get_day_index()):
		if kept.ok and kept.picks != picks:
			return {"ok": false, "reason": job.script.WRONG}
		var replay := kept.duplicate()
		replay.erase("picks")
		return replay
	var turn: Dictionary = _turns(farm, job).get(who, {})
	if turn.get("ticket") != ticket:
		return {"ok": false, "reason": OVER}
	if expired(turn):
		_lapse(farm, job, who, turn)
		return _answers(farm, job)[who].duplicate()
	var why := _check(farm, job, who, turn)
	if why != "":
		cancel(farm, job, who, ticket)
		return {"ok": false, "reason": why}
	if farm._stack_hands_busy(who, true):
		cancel(farm, job, who, ticket)
		return {"ok": false, "reason": HANDS}
	var mode: int = turn.answer.mode
	var deal: Dictionary = job.script.deal(farm, turn.slot, turn.day, turn.answer.level, mode)
	if not job.script.accepts(deal, mode, picks):
		return {"ok": false, "reason": job.script.WRONG}
	if Time.get_ticks_msec() < turn.from:
		return {"ok": false, "reason": job.script.HURRY}
	var good: String = deal.get("good", "")
	if good != "":
		var problem := TradeRules.room_problem(farm, good, 1)
		if problem != "":
			return {"ok": false, "reason": problem}
	cancel(farm, job, who, ticket)
	var book := KnockStones.today(farm.get(job.book), turn.day)
	book.day = turn.day
	book.get_or_add("done", {}).get_or_add(who, []).append(turn.slot)
	farm.set(job.book, book)
	var before: int = farm.skill_xp(job.script.SKILL, who)
	farm._award_xp(deal.source, who)
	var answer := {"ok": true, "ticket": ticket, "xp": farm.skill_xp(job.script.SKILL, who) - before}
	if good != "":
		TradeRules._add(farm, good, 1)
		TradeRules._announce(farm, good)
		answer.merge({"good": good, "full": false})
	_answers(farm, job)[who] = answer.merged({"picks": picks})
	Gems.find(farm, str(job.area), str(turn.slot), who)
	farm.emit_signal(job.signal)
	return answer.duplicate()
