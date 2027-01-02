class_name QuestQueue
extends RefCounted
## Paces the quests that open by the calendar alone, so a new farm gets one or two things to
## do at a time. Pure rules: QuestEngine.update() asks, on a full offering look (a morning, or
## a farm being started).
##
## Queued: a farm quest that no act of a player opens. It has no gates, its offer is `always`
## or `day_at_least`, it closes on nothing, and it answers no other quest (`after`). A quest
## may say it itself with "queue": true (Roz calls on a day of her own) or false (the word
## about the first audit, which must come in time for it). Everything else is never held
## back: quests a gate or an act opens, those with a last day, daily asks, players' own.
##
## A morning offers queued quests in the file's order while there is room (has_room). The
## rest wait, and nothing is saved for it: the farm's entries say what came when.
##
## `after` on a quest, { quest id: step id or "" }: two givers want the same act, or this one
## talks about what the first asks for, so it waits until the first has had it: that step done,
## or with "" the whole quest. It never waits for a quest that can't come any more.

const FLAG: String = "queue"
const AFTER: String = "after"
## The numbers, `pace` in data/quests.json, and what each is if the file has none to use:
## - new quests with something left to do, a morning, whatever opened them;
## - with this many of the farm's quests open, the queue stands still;
## - a farm that stays full still gets the next one this many days after the last, so the
##   queue empties for a player who does nothing.
const PACE: String = "pace"
const NUMBERS: Dictionary = { "new_a_morning": 2, "full_at": 5, "full_wait_days": 3 }


static func number(key: String) -> int:
	var value: Variant = DataManager.get_value(QuestEngine.TABLE, "%s/%s" % [PACE, key], null)
	return int(value) if _is_number(value) else int(NUMBERS[key])


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= 1.0


## "" or what is wrong with `pace`, for DataManager's look at the file.
static func pace_problem(pace: Variant) -> String:
	if not pace is Dictionary:
		return "'%s' is not a dictionary." % PACE
	for key: String in NUMBERS:
		if not _is_number((pace as Dictionary).get(key)):
			return "'%s/%s' must be a whole number, 1 or more." % [PACE, key]
	return FirstWeek.problem(pace[FirstWeek.KEY]) if pace.has(FirstWeek.KEY) else ""


static func is_queued(quest: Dictionary) -> bool:
	if str(quest.get("scope", QuestEngine.SCOPE_FARM)) != QuestEngine.SCOPE_FARM or QuestEngine.is_daily(quest) \
			or quest.get("accept", false):
		return false
	if quest.has(FLAG):
		return bool(quest[FLAG])
	return (quest.get("gates", {}) as Dictionary).is_empty() and not quest.has(QuestEngine.ANY_GATE) \
			and not quest.has(AFTER) and not quest.has("closed_when") \
			and str((quest.get("offer", {}) as Dictionary).get("when", "always")) in ["always", "day_at_least"]


## The queued quests the farm may be offered now, of `all` in the file's order: the engine takes
## the first it can. One the players have begun without being asked needs no room: they are at it
## now, and what is done already is paid and thanked for at once.
static func ready(farm: Node, all: Array[Dictionary], present: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var room: bool = has_room(farm, all)
	for quest: Dictionary in all:
		if is_queued(quest) and not farm.quest_state.has(str(quest["id"])) and (room or _is_begun(farm, quest, present)) \
				and QuestEngine.is_offered(farm, quest, present):
			out.append(quest)
	return out


static func _is_begun(farm: Node, quest: Dictionary, present: Array[String]) -> bool:
	return (quest["steps"] as Array).any(func(step: Dictionary) -> bool:
		return QuestEngine.check_value(farm, step, present) > 0)


## Counts the farm's own quests alone: a player's own are nobody else's business.
static func has_room(farm: Node, all: Array[Dictionary]) -> bool:
	var today: int = GameClock.get_day_index()
	var open: int = 0
	var fresh: int = 0
	var wait: int = number("full_wait_days")
	var last: int = -wait
	for quest: Dictionary in all:
		var entry: Variant = farm.quest_state.get(str(quest["id"]))
		if not entry is Dictionary or quest.get("side", false):  # Side quests never hold up the morning queue.
			continue
		if is_queued(quest):
			last = maxi(last, int(entry.get("accepted", 0)))
		if int(entry.get("done", -1)) < 0:
			open += 1
			if int(entry.get("accepted", 0)) == today:
				fresh += 1
	return fresh < number("new_a_morning") and (open < number("full_at") or today - last >= wait)


## Whether another giver's quest still has to have the act this one is about.
static func waits(farm: Node, quest: Dictionary) -> bool:
	var after: Dictionary = quest.get(AFTER, {})
	for id: String in after:
		var first: Dictionary = DataManager.get_record(QuestEngine.TABLE, id, QuestEngine.SECTION)
		var entry: Variant = farm.quest_state.get(id)
		if entry is Dictionary:
			if int(entry.get("done", -1)) < 0 and not str(after[id]) in entry.get("steps_done", []):
				return true
		elif not first.is_empty() and not QuestEngine.offer_lapsed(first.get("offer", {}), farm.quest_state):
			return true
	return false


## "" or what is wrong with a quest's `queue` or `after`, for QuestEngine.data_problem().
static func problem(quest: Dictionary) -> String:
	if quest.has(FLAG) and not quest[FLAG] is bool:
		return "'queue' must be true or false."
	if not quest.has(AFTER):
		return ""
	if not quest[AFTER] is Dictionary or (quest[AFTER] as Dictionary).is_empty():
		return "'after' is not a dictionary of quests, or is empty."
	for id: Variant in quest[AFTER]:
		var first: Dictionary = DataManager.get_record(QuestEngine.TABLE, str(id), QuestEngine.SECTION)
		if first.is_empty() or str(id) == str(quest.get("id", "")) or str(first.get("scope", QuestEngine.SCOPE_FARM)) != QuestEngine.SCOPE_FARM:
			return "'after' names '%s', which is not another quest of the farm's." % str(id)
		var step: Variant = quest[AFTER][id]
		if not step is String or (step != "" and not (first["steps"] as Array).any(func(row: Dictionary) -> bool: return row.get("id") == step)):
			return "'after' names a step of '%s' that it does not have." % str(id)
	return ""
