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
const POSE := "turn"

# Open floor cells in mine_crawl, clear of spawn, hatch, lever, door, cache, nodes, meetings and marbles.
# First group is reachable before door d0 opens; second group opens behind d0.
const SITES: Array[Vector2i] = [
	Vector2i(6, 3), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5),
	Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 3),
	Vector2i(8, 1), Vector2i(10, 1), Vector2i(10, 2),
]


static func open_sites(farm: Node) -> Array[Vector2i]:
	var state: WalkAreaState = farm.walk_area_state(AREA)
	var cells := Meetings._open_cells(state.area, SITES, state)
	for group: Dictionary in [Meetings.CAVES, Meetings.ROOMS]:
		for spec: Dictionary in group.values():
			if spec.area == state.area.id:
				for cell: Vector2i in spec.cells:
					cells.erase(cell)
	var marble_slot := DripMarbles.AREAS.find(AREA)
	if marble_slot >= 0:
		for cell: Vector2i in DripMarbles.SITES[marble_slot]:
			cells.erase(cell)
	return cells


static func place_all(farm: Node, day: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.resize(COUNT)
	out.fill(NONE)
	var cells := open_sites(farm)
	if cells.is_empty():
		return out
	var roll := ZoneDepth.stream(farm.world_seed, "cave_core_sites", 0, day)
	var wanted := mini(2 + ZoneDepth.draw(roll, 0, 2), cells.size())
	var pool: Array[Vector2i] = cells.duplicate()
	var shuffled: Array[Vector2i] = []
	for i: int in pool.size():
		shuffled.append(pool.pop_at(ZoneDepth.draw(roll, 1 + i, pool.size())))
	var chosen: Array[Vector2i] = []
	# Space cores apart first so two drill cores never crowd the same tile.
	for cell: Vector2i in shuffled:
		if chosen.size() >= wanted:
			break
		if chosen.all(func(other: Vector2i) -> bool: return absi(other.x - cell.x) + absi(other.y - cell.y) >= 2):
			chosen.append(cell)
	for cell: Vector2i in shuffled:
		if chosen.size() >= wanted:
			break
		if cell not in chosen:
			chosen.append(cell)
	for i: int in chosen.size():
		out[i] = chosen[i]
	return out


static func place(farm: Node, slot: int, day: int) -> Vector2i:
	if slot < 0 or slot >= COUNT:
		return NONE
	return place_all(farm, day)[slot]


static func center(cell: Vector2i) -> Vector3:
	return WalkArea.get_area(AREA).cell_to_world(cell)


static func done(farm: Node, slot: int, day: int) -> bool:
	if farm.cave_cores.get("day") != day:
		return false
	for slots: Array in farm.cave_cores.get("done", {}).values():
		if slot in slots:
			return true
	return false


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
	if not held.is_empty() and held.slot != slot:
		return {"ok": false, "reason": "Finish at the other drill core first."}
	for other: String in farm._cave_core_turns:
		if other != who:
			var other_turn: Dictionary = farm._cave_core_turns[other]
			if other_turn.day == day and other_turn.slot == slot:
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
	var row := CoreRoll.deal(farm.world_seed, day, slot, level, mode)
	turn.ticket = Time.get_ticks_usec()
	turn.answer = {"ok": true, "ticket": turn.ticket, "mode": mode, "level": level}
	turn.from = Time.get_ticks_msec() + (0 if mode == MinigameSettings.Mode.OFF else CoreRoll.MIN_MS * row.starts.size())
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
		if turn.day != GameClock.get_day_index() or not near(farm._walkers(), who, turn):
			cancel(farm, who, turn.ticket)


static func finish(farm: Node, who: String, ticket: int, picks: int) -> Dictionary:
	if FarmCommands.guest:
		return {"ok": false, "reason": OVER}
	if farm.cave_cores.get("day") == GameClock.get_day_index() and farm._cave_core_answers.get(who, {}).get("ticket") == ticket:
		return farm._cave_core_answers[who].duplicate()
	var turn: Dictionary = farm._cave_core_turns.get(who, {})
	if turn.get("ticket") != ticket:
		return {"ok": false, "reason": OVER}
	var why := _check(farm, who, turn)
	if why != "":
		cancel(farm, who, ticket)
		return {"ok": false, "reason": why}
	var mode: int = turn.answer.mode
	var row := CoreRoll.deal(farm.world_seed, turn.day, turn.slot, turn.answer.level, mode)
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
	var source := DataManager.get_record(&"skills", "core_" + row.rarity, "xp_sources")
	farm.give_skill_xp(source.skill, roundi(float(source.xp) * SkillPaths.xp(farm, source, who)), who)
	var answer := {"ok": true, "ticket": ticket, "xp": farm.skill_xp("earthworks", who) - before}
	farm._cave_core_answers[who] = answer
	farm.cave_cores_changed.emit()
	return answer.duplicate()
