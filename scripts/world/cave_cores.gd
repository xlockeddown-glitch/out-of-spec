class_name CaveCores
extends RefCounted
## Old crew drill cores in the Colony Mine. Placed by world seed and day, played on CoreRoll.

const ID := "cave_cores"
const AREA := MineCrawl.ID
const COUNT := 3
const NONE := Vector2i(-1, -1)
const MOVED := "The tunnel changed. Look for the core elsewhere."
const OVER := "That turn is over."
const TAKEN := "Someone already joined this drill core today."
const BUSY := "Someone else is working on that core."
const LAPSED := "Your turn at that drill core ran out. Close this and start again."
const POSE := "turn"
const TURN_MS := 300000 # a held core goes back after this long, so nobody keeps it all day
const DEAL := "cave_core" # their own CoreRoll stream, so they give away nothing about the farm's
const FINAL: Array[String] = [OVER, TAKEN, MOVED, LAPSED] # asking again cannot change these

# Floor cells off the nodes, meetings, marbles, pool, lever, door and cache. SHALLOW ones are
# open to everyone; DEEP ones lie behind the mine's lever door.
const SHALLOW: Array[Vector2i] = [Vector2i(6, 3), Vector2i(2, 5), Vector2i(4, 5)]
const DEEP: Array[Vector2i] = [Vector2i(8, 1), Vector2i(10, 1), Vector2i(8, 3), Vector2i(7, 5), Vector2i(8, 5)]
const WALL_STEP_M := 0.55


## The day's picks never depend on the door, so opening it moves no core and only adds one.
static func place_all(farm: Node, day: int) -> Array[Vector2i]:
	var roll := ZoneDepth.stream(farm.world_seed, "cave_core_sites", 0, day)
	var wanted := 2 + ZoneDepth.draw(roll, 0, 2)
	var deep := ZoneDepth.draw(roll, 1, 2) == 1
	var pool: Array[Vector2i] = SHALLOW.duplicate()
	var out: Array[Vector2i] = []
	for i: int in SHALLOW.size():
		out.append(pool.pop_at(ZoneDepth.draw(roll, 2 + i, pool.size())))
	if wanted < COUNT:
		out[2] = NONE
	elif deep:
		var cell := DEEP[ZoneDepth.draw(roll, 5, DEEP.size())]
		var state: WalkAreaState = farm.walk_area_state(AREA)
		out[2] = cell if state.reachable(state.area.spawn_cell).has(cell) else NONE
	return out


static func place(farm: Node, slot: int, day: int) -> Vector2i:
	if slot < 0 or slot >= COUNT:
		return NONE
	return place_all(farm, day)[slot]


## A core rests against a wall, out of the walking line.
static func center(cell: Vector2i) -> Vector3:
	var area := WalkArea.get_area(AREA)
	for way: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT]: # front walls first: clear of the pool's label
		if area.char_at(cell + way) == WalkArea.WALL:
			return area.cell_to_world(cell) + Vector3(way.x, 0, way.y) * WALL_STEP_M
	return area.cell_to_world(cell)


## A core stays joined for the whole farm, so a retired guest's passes to the host.
static func forget_guest(farm: Node, who: String) -> void:
	var done_by: Dictionary = farm.cave_cores.get("done", {})
	if who not in done_by:
		return
	var host: Array = done_by.get_or_add(GameState.HOST_PLAYER_ID, [])
	for slot: int in done_by[who]:
		if slot not in host:
			host.append(slot)
	done_by.erase(who)
	farm.cave_cores_changed.emit()


static func done(farm: Node, slot: int, day: int) -> bool:
	if farm.cave_cores.get("day") != day:
		return false
	for slots: Array in farm.cave_cores.get("done", {}).values():
		if slot in slots:
			return true
	return false


## This player's own join, for the screen: done() counts anybody's.
static func done_by(farm: Node, who: String, slot: int, day: int) -> bool:
	return farm.cave_cores.get("day") == day and slot in farm.cave_cores.get("done", {}).get(who, [])


static func expired(turn: Dictionary) -> bool:
	return Time.get_ticks_msec() > turn.until


## Frees a turn that ran out and keeps the line for its owner's finish.
static func _lapse(farm: Node, who: String, turn: Dictionary) -> void:
	cancel(farm, who, turn.ticket)
	farm._cave_core_answers[who] = {"ok": false, "ticket": turn.ticket, "reason": LAPSED}


static func near(walkers: Node, who: String, turn: Dictionary) -> bool:
	if not walkers.is_in_area(who, turn.area):
		return false
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	return at.distance_to(turn.at) <= WalkArea.REACH_M + CoopWalkers.AREA_SLACK_M


static func _check(farm: Node, who: String, turn: Dictionary) -> String:
	var walkers: Node = farm._walkers()
	if turn.day != GameClock.get_day_index() or who not in farm.players_present():
		return OVER
	if done(farm, turn.slot, turn.day):
		return TAKEN
	var cell := place(farm, turn.slot, turn.day)
	if cell == NONE or cell != turn.get("cell", cell):
		return MOVED
	turn.cell = cell
	turn.at = center(cell)
	if not near(walkers, who, turn):
		return "Stand by the drill core in the mine."
	var state: WalkAreaState = farm.walk_area_state(turn.area)
	var area := state.area
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var here := area.world_to_cell(at)
	var origin := area.cell_to_world(Vector2i.ZERO)
	if not state.reachable(area.spawn_cell).has(here) or not state.reachable(here).has(turn.cell) or not HandMining.clear_segment(
			area.rows, (at - origin) / WalkArea.CELL_M, (turn.at - origin) / WalkArea.CELL_M, state):
		return "The path to the drill core is blocked."
	return ""


static func start(farm: Node, who: String, slot: int, day: int, mode: int, page: int) -> Dictionary:
	if FarmCommands.guest or (who != GameState.HOST_PLAYER_ID and who not in farm.guest_ids.values()) \
			or day != GameClock.get_day_index() or day < 0 or day > SurveyNails.LIMIT or slot < 0 or slot >= COUNT \
			or mode not in MinigameSettings.Mode.values() or page > 0:
		return {"ok": false, "reason": OVER}
	var held: Dictionary = farm._cave_core_turns.get(who, {})
	if not held.is_empty() and expired(held):
		_lapse(farm, who, held)
		held = {}
	if not held.is_empty() and held.slot != slot:
		return {"ok": false, "reason": "Finish at the other drill core first."}
	for other: String in farm._cave_core_turns.keys():
		if other != who:
			var other_turn: Dictionary = farm._cave_core_turns[other]
			if expired(other_turn):
				_lapse(farm, other, other_turn)
			elif other_turn.day == day and other_turn.slot == slot:
				return {"ok": false, "reason": BUSY}
	var turn := {"area": AREA, "slot": slot, "day": day, "page": page}
	var why := _check(farm, who, turn if held.is_empty() else held)
	if why != "":
		if not held.is_empty():
			cancel(farm, who, held.ticket)
		return {"ok": false, "reason": why}
	if not held.is_empty():
		held.page = page
		return held.answer.duplicate()
	if farm._stack_hands_busy(who):
		return {"ok": false, "reason": "Free your hands first."}
	var level: int = farm.skill_level("earthworks", who)
	var row := CoreRoll.deal(farm.world_seed, day, slot, level, mode, DEAL)
	turn.ticket = Time.get_ticks_usec()
	turn.answer = {"ok": true, "ticket": turn.ticket, "mode": mode, "level": level}
	turn.from = Time.get_ticks_msec() + (0 if mode == MinigameSettings.Mode.OFF else CoreRoll.MIN_MS * row.starts.size())
	turn.until = Time.get_ticks_msec() + TURN_MS
	farm._cave_core_answers.erase(who)
	farm._cave_core_turns[who] = turn
	if mode != MinigameSettings.Mode.OFF:
		farm._walkers().mining_pose(who, turn.area, ID, POSE, mode)
	return turn.answer.duplicate()


static func cancel(farm: Node, who: String, ticket: int) -> String:
	var turn: Dictionary = farm._cave_core_turns.get(who, {})
	if turn.get("ticket") == ticket or (ticket < 0 and turn.get("page") == ticket):
		farm._cave_core_turns.erase(who)
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			farm._walkers().mining_pose(who, turn.area, ID, "")
	return ""


static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._cave_core_turns:
		var turn: Dictionary = walkers.farm._cave_core_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, turn.area, ID, POSE, turn.answer.mode, player)


static func reset(farm: Node) -> void:
	for who: String in farm._cave_core_turns.keys():
		cancel(farm, who, farm._cave_core_turns[who].ticket)
	farm._cave_core_answers.clear()


static func prune(farm: Node) -> void:
	for who: String in farm._cave_core_turns.keys():
		var turn: Dictionary = farm._cave_core_turns[who]
		if expired(turn):
			_lapse(farm, who, turn)
		elif turn.day != GameClock.get_day_index() or not near(farm._walkers(), who, turn):
			cancel(farm, who, turn.ticket)


static func finish(farm: Node, who: String, ticket: int, picks: int) -> Dictionary:
	if FarmCommands.guest:
		return {"ok": false, "reason": OVER}
	var kept: Dictionary = farm._cave_core_answers.get(who, {})
	if kept.get("ticket") == ticket and (not kept.ok or farm.cave_cores.get("day") == GameClock.get_day_index()):
		return kept.duplicate()
	var turn: Dictionary = farm._cave_core_turns.get(who, {})
	if turn.get("ticket") != ticket:
		return {"ok": false, "reason": OVER}
	if expired(turn):
		_lapse(farm, who, turn)
		return farm._cave_core_answers[who].duplicate()
	var why := _check(farm, who, turn)
	if why != "":
		cancel(farm, who, ticket)
		return {"ok": false, "reason": why}
	var mode: int = turn.answer.mode
	var row := CoreRoll.deal(farm.world_seed, turn.day, turn.slot, turn.answer.level, mode, DEAL)
	if not CoreRoll.accepts(row, mode, picks):
		return {"ok": false, "reason": "The bands still have a kink."}
	if Time.get_ticks_msec() < turn.from:
		return {"ok": false, "reason": "Give the pieces a moment to settle."}
	cancel(farm, who, ticket)
	farm.cave_cores = KnockStones.today(farm.cave_cores, turn.day)
	farm.cave_cores.day = turn.day
	var book: Dictionary = farm.cave_cores.get_or_add("done", {})
	book.get_or_add(who, []).append(turn.slot)
	var before: int = farm.skill_xp("earthworks", who)
	farm._award_xp("core_" + row.rarity, who)
	var answer := {"ok": true, "ticket": ticket, "xp": farm.skill_xp("earthworks", who) - before}
	farm._cave_core_answers[who] = answer
	farm.cave_cores_changed.emit()
	return answer.duplicate()
