class_name TortoiseSun
extends RefCounted

const Mode := MinigameSettings.Mode
# Leave the whole farm day to aim, even at the slowest clock speed.
const WAIT := 24 * 60 * 60
const LATER := "That turn is over. Walk up to the lid again."
const MOMENT := "Give the shell a moment to warm up."
const MOVED := "The tortoise moved. Look for its lid again."
const NOTCHES := 13
const RUNS := 3
const HOLD := 2.0
const START := 6

static func deal(world: int, day: int, slot: int, level: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "tortoise", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	# Even the two widest warm patches never overlap.
	var targets: Array[int] = []
	var last := START
	for i: int in RUNS:
		var choices: Array[int] = []
		for notch: int in NOTCHES:
			if absi(last - notch) >= (3 if i == 0 else 5):
				choices.append(notch)
		last = choices[ZoneDepth.draw(roll, 1 + i + level * RUNS, choices.size())]
		targets.append(last)
	return {"targets": targets, "rarity": rarity, "tiny": rarity in ["rare", "legendary"]}

static func warm(target: int, notch: int, mode: int) -> bool:
	return notch >= 0 and notch < NOTCHES and absi(target - notch) <= (2 if mode == Mode.RELAXED else 1)

# A leading one counts the picks even when the first notch is zero.
static func accepts(row: Dictionary, mode: int, picks: int) -> bool:
	if mode == Mode.OFF:
		return picks == 0
	for i: int in range(RUNS - 1, -1, -1):
		if not warm(row.targets[i], picks & 15, mode):
			return false
		picks >>= 4
	return picks == 1

static func begin(farm: Node, who: String, slot: int, day: int, mode: int, page: int, at: Vector2, now: int, deadline: int) -> Dictionary:
	var ticket := Time.get_ticks_usec()
	var answer := {"ok": true, "ticket": ticket, "mode": mode, "level": farm.skill_level("husbandry", who)}
	farm._tortoise_answers.erase(who)
	farm._tortoise_turns[who] = {"slot": slot, "day": day, "at": at, "page": page, "ticket": ticket,
		"from": now + (0 if mode == Mode.OFF else roundi(HOLD * RUNS * 1000)), "until": deadline, "answer": answer}
	if mode != Mode.OFF:
		farm._walkers().mining_pose(who, "tortoise", str(KnockStones.grid_id(at)), "aim", mode)
	return answer.duplicate()

static func cancel(farm: Node, who: String, ticket: int) -> String:
	var turn: Dictionary = farm._tortoise_turns.get(who, {})
	if turn.get("ticket") == ticket or (ticket < 0 and turn.get("page") == ticket):
		farm._tortoise_turns.erase(who)
		if turn.answer.mode != Mode.OFF:
			farm._walkers().mining_pose(who, "tortoise", str(KnockStones.grid_id(turn.at)), "")
	return ""

static func moved(farm: Node, who: String, turn: Dictionary) -> Dictionary:
	cancel(farm, who, turn.ticket)
	var reply := {"ok": false, "ticket": turn.ticket, "day": turn.day, "reason": MOVED}
	farm._tortoise_answers[who] = reply
	return reply.duplicate()

static func finish(farm: Node, who: String, ticket: int, picks: int) -> Dictionary:
	var day := GameClock.get_day_index()
	var kept: Dictionary = farm._tortoise_answers.get(who, {})
	if FarmCommands.guest:
		return {"ok": false, "reason": LATER}
	if kept.get("ticket") == ticket and kept.day == day:
		return kept.duplicate()
	farm._prune_knocks()
	var turn: Dictionary = farm._tortoise_turns.get(who, {})
	if turn.get("ticket") != ticket:
		return {"ok": false, "reason": LATER}
	if TortoiseSpots.place(farm, turn.slot, day) != turn.at:
		return moved(farm, who, turn)
	var row := deal(farm.world_seed, day, turn.slot, turn.answer.level)
	if not accepts(row, turn.answer.mode, picks):
		return {"ok": false, "reason": "Try aiming at the shell again."}
	if Time.get_ticks_msec() < turn.from:
		return {"ok": false, "reason": MOMENT}
	farm._tortoise_turns.erase(who)
	farm.tortoise_days = KnockStones.today(farm.tortoise_days, day)
	farm.tortoise_days.day = day
	var done: Dictionary = farm.tortoise_days.get_or_add("done", {})
	done.get_or_add(who, []).append(turn.slot)
	var before: int = farm.skill_xp("husbandry", who)
	farm._award_xp("tortoise_" + row.rarity, who)
	var answer := {"ok": true, "ticket": ticket, "day": day, "xp": farm.skill_xp("husbandry", who) - before}
	farm._tortoise_answers[who] = answer
	if turn.answer.mode != Mode.OFF:
		farm._walkers().mining_pose(who, "tortoise", str(KnockStones.grid_id(turn.at)), "cheer", turn.answer.mode)
	farm.tortoise_days_changed.emit()
	return answer.duplicate()
