class_name DripMarbles
extends RefCounted

const AREAS: Array[String] = [MineCrawl.ID, AquiferCrawl.ID, VallesCrawl.ID, SingingCave.ID]
const COUNT := 4
const NONE := Vector2i(-1, -1)
const MOVED := "The path changed. Look for the bowl by another wall."
const OVER := "That turn is over."
const ID := "drip_marbles"
# Each cell points at the wall that feeds it. The last two mine sites need the door open.
const SITES: Array[Dictionary] = [
	{Vector2i(4, 5): Vector2i.UP, Vector2i(2, 5): Vector2i.UP,
		Vector2i(8, 4): Vector2i.LEFT, Vector2i(8, 2): Vector2i.LEFT},
	{Vector2i(1, 3): Vector2i.LEFT, Vector2i(5, 1): Vector2i.UP, Vector2i(5, 5): Vector2i.DOWN},
	{Vector2i(3, 8): Vector2i.DOWN, Vector2i(6, 8): Vector2i.DOWN, Vector2i(8, 8): Vector2i.DOWN},
	{Vector2i(3, 4): Vector2i.RIGHT, Vector2i(4, 3): Vector2i.DOWN, Vector2i(10, 6): Vector2i.LEFT},
]

static func place(farm: Node, slot: int, day: int) -> Vector2i:
	if slot < 0 or slot >= COUNT:
		return NONE
	var state: WalkAreaState = farm.walk_area_state(AREAS[slot])
	var cells := Meetings._open_cells(state.area, SITES[slot].keys(), state)
	for group: Dictionary in [Meetings.CAVES, Meetings.ROOMS]:
		for spec: Dictionary in group.values():
			if spec.area == state.area.id:
				for cell: Vector2i in spec.cells:
					cells.erase(cell)
	# A hen can cover the only approach between the pool and the west wall.
	if state.area.id == MineCrawl.ID:
		for visit: Dictionary in Meetings.cave_for_day(farm.world_seed, day):
			if visit.area == MineCrawl.ID and visit.cell.y >= 4:
				cells.erase(Vector2i(2, 5))
	var roll := ZoneDepth.stream(farm.world_seed, "drip_sites", slot, day)
	var sites := SITES[slot].keys()
	var first := ZoneDepth.draw(roll, 0, sites.size())
	for i: int in sites.size():
		var cell: Vector2i = sites[(first + i) % sites.size()]
		if cell in cells:
			return cell
	return NONE

static func wall(slot: int, cell: Vector2i) -> Vector3:
	var side: Vector2i = SITES[slot][cell]
	return Vector3(side.x, 0, side.y)

static func center(slot: int, cell: Vector2i) -> Vector3:
	return WalkArea.get_area(AREAS[slot]).cell_to_world(cell) + wall(slot, cell) * 0.30

static func done(farm: Node, who: String, slot: int, day: int) -> bool:
	return farm.marble_days.get("day") == day and slot in farm.marble_days.done.get(who, [])

static func near(walkers: Node, who: String, turn: Dictionary) -> bool:
	if not walkers.is_in_area(who, turn.area):
		return false
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	return at.distance_to(turn.at) <= WalkArea.REACH_M + CoopWalkers.AREA_SLACK_M

static func _check(farm: Node, who: String, turn: Dictionary) -> String:
	var walkers: Node = farm._walkers()
	if turn.day != GameClock.get_day_index() or who not in farm.players_present():
		return OVER
	if done(farm, who, turn.slot, turn.day):
		return "You filled these cups today."
	var cell := place(farm, turn.slot, turn.day)
	if cell == NONE or cell != turn.get("cell", cell):
		return MOVED
	turn.cell = cell
	turn.at = center(turn.slot, cell)
	if not near(walkers, who, turn) or (Meetings.has_room(turn.area) and (
			farm.place_of(who) != ZonePresence.FARM or not Meetings.room_open(farm, turn.area))):
		return "Stand by the bowl in the cave."
	var state: WalkAreaState = farm.walk_area_state(turn.area)
	var area := state.area
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var here := area.world_to_cell(at)
	var origin := area.cell_to_world(Vector2i.ZERO)
	if not state.reachable(area.spawn_cell).has(here) or not state.reachable(here).has(turn.cell) or not HandMining.clear_segment(
			area.rows, (at - origin) / WalkArea.CELL_M, (turn.at - origin) / WalkArea.CELL_M, state):
		return "The path to the bowl is blocked."
	return ""

static func start(farm: Node, who: String, slot: int, day: int, mode: int, page: int) -> Dictionary:
	if FarmCommands.guest or (who != GameState.HOST_PLAYER_ID and who not in farm.guest_ids.values()) \
			or day != GameClock.get_day_index() or day < 0 or day > SurveyNails.LIMIT or slot < 0 or slot >= COUNT \
			or mode not in MinigameSettings.Mode.values() or page > 0:
		return {"ok": false, "reason": OVER}
	var held: Dictionary = farm._marble_turns.get(who, {})
	if not held.is_empty() and held.slot != slot:
		return {"ok": false, "reason": "Finish at the other bowl first."}
	var turn := {"area": AREAS[slot], "slot": slot, "day": day, "page": page}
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
	turn.ticket = Time.get_ticks_usec()
	turn.answer = {"ok": true, "ticket": turn.ticket, "mode": mode, "level": farm.skill_level("hand_mining", who)}
	turn.from = Time.get_ticks_msec() + (0 if mode == MinigameSettings.Mode.OFF else 7500)
	farm._marble_answers.erase(who)
	farm._marble_turns[who] = turn
	if mode != MinigameSettings.Mode.OFF:
		farm._walkers().mining_pose(who, turn.area, ID, "roll", mode)
	return turn.answer.duplicate()

static func cancel(farm: Node, who: String, ticket: int) -> String:
	var turn: Dictionary = farm._marble_turns.get(who, {})
	if turn.get("ticket") == ticket or (ticket < 0 and turn.get("page") == ticket):
		farm._marble_turns.erase(who)
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			farm._walkers().mining_pose(who, turn.area, ID, "")
	return ""

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._marble_turns:
		var turn: Dictionary = walkers.farm._marble_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, turn.area, ID, "roll", turn.answer.mode, player)

static func reset(farm: Node) -> void:
	for who: String in farm._marble_turns.keys():
		cancel(farm, who, farm._marble_turns[who].ticket)
	farm._marble_answers.clear()

static func prune(farm: Node) -> void:
	for who: String in farm._marble_turns.keys():
		var turn: Dictionary = farm._marble_turns[who]
		if turn.day != GameClock.get_day_index() or not near(farm._walkers(), who, turn):
			cancel(farm, who, turn.ticket)

static func finish(farm: Node, who: String, ticket: int, picks: int) -> Dictionary:
	if FarmCommands.guest:
		return {"ok": false, "reason": OVER}
	if farm.marble_days.get("day") == GameClock.get_day_index() and farm._marble_answers.get(who, {}).get("ticket") == ticket:
		return farm._marble_answers[who].duplicate()
	var turn: Dictionary = farm._marble_turns.get(who, {})
	if turn.get("ticket") != ticket:
		return {"ok": false, "reason": OVER}
	var why := _check(farm, who, turn)
	if why != "":
		cancel(farm, who, ticket)
		return {"ok": false, "reason": why}
	var mode: int = turn.answer.mode
	var row := MarbleRing.deal(farm.world_seed, turn.day, turn.slot, turn.answer.level, mode)
	if not MarbleRing.accepts(row, mode, picks):
		return {"ok": false, "reason": "Pick three different round drip marbles."}
	if Time.get_ticks_msec() < turn.from:
		return {"ok": false, "reason": "Let the last one roll through."}
	cancel(farm, who, ticket)
	farm.marble_days = KnockStones.today(farm.marble_days, turn.day)
	farm.marble_days.day = turn.day
	var book: Dictionary = farm.marble_days.get_or_add("done", {})
	book.get_or_add(who, []).append(turn.slot)
	var before: int = farm.skill_xp("hand_mining", who)
	var source := DataManager.get_record(&"skills", "marble_" + row.rarity, "xp_sources")
	farm.give_skill_xp(source.skill, roundi(float(source.xp) * SkillPaths.xp(farm, source, who)), who)
	var answer := {"ok": true, "ticket": ticket, "xp": farm.skill_xp("hand_mining", who) - before}
	farm._marble_answers[who] = answer
	farm.marble_days_changed.emit()
	return answer.duplicate()
