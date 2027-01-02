class_name FirstWeek
extends RefCounted
## A calmer first week (slice 1270). On a new farm the lab rises several levels in a few days, and every
## level opened its quests the same morning, on top of the queue's own (QuestQueue). In these days one
## thing decides for all of them: one new quest a morning, in the file's order, and the rest wait.
##
## Held here: quests that open by the day, by a level or by nothing at all, the farm's and a player's
## own. Never held: the starter jobs and others with a last day, what a player's own act or a finished
## quest opens, whoever is visiting, daily asks, and what says "queue": false. `in_time` in the numbers
## names a quest that has to come by a certain day (the word about the first audit).
##
## Nothing that waits is saved, because the farm's entries say what came when. What is saved is that this
## farm is still catching up: after the last day the rest goes on coming, one a morning, until nothing
## waits. It stands in GameState.action_counts as FirstDays.JOINED does ("count" is a day). A farm
## without it that is past its first week is not touched, and that is every farm from before this.
## A guest who is new to an older farm has the same calm for their own quests alone.

const KEY: String = "first_week"
const MARK: String = "first_week_pace"
## `pace/first_week` in data/quests.json:
## - last_day: the last day on which the farm's quests are held;
## - new_a_morning: new quests a morning, and few_new_a_morning while fewer than few_open are open;
## - full_at, full_wait_days: as QuestQueue has them;
## - after_a_morning: how many of those that still wait come each morning after the last day.
const NUMBERS: Array[String] = ["last_day", "new_a_morning", "few_open", "few_new_a_morning", "full_at", "full_wait_days", "after_a_morning"]
const IN_TIME: String = "in_time"


static func _table() -> Dictionary:
	var table: Variant = DataManager.get_value(QuestEngine.TABLE, "%s/%s" % [QuestQueue.PACE, KEY], {})
	return table if table is Dictionary else {}


## "" or what is wrong with `table`, for QuestQueue.pace_problem().
static func problem(table: Variant) -> String:
	if not table is Dictionary:
		return "'%s' is not a dictionary." % KEY
	for key: String in NUMBERS:
		if not QuestQueue._is_number(table.get(key)):
			return "'%s/%s' must be a whole number, 1 or more." % [KEY, key]
	if not table.get(IN_TIME) is Dictionary or not table[IN_TIME].values().all(QuestQueue._is_number):
		return "'%s/%s' must give each quest a day." % [KEY, IN_TIME]
	return ""


## Whether new quests are held for the farm (`who` is the host) or for one player's own.
static func is_on(farm: Node, who: String = GameState.HOST_PLAYER_ID) -> bool:
	var table: Dictionary = _table()
	if table.is_empty():
		return false
	return GameClock.get_day_index() <= int(table.last_day) or farm.action_count(MARK, who) > 0 or FirstDays.is_newcomer(farm, who)


static func _in_week(farm: Node, who: String) -> bool:
	return GameClock.get_day_index() <= int(_table().last_day) or FirstDays.is_newcomer(farm, who)


## Whether `quest` is of the kind that waits its turn in the first week.
static func is_held(quest: Dictionary) -> bool:
	if QuestQueue.is_queued(quest):
		return true
	return not (QuestEngine.is_daily(quest) or quest.get("kind") == "first" or quest.get("accept", false) or quest.get("repeatable", false)
		or quest.has(QuestQueue.FLAG) or quest.has("closed_when") or (quest.get("gates", {}) as Dictionary).has("quest_done")
		or str((quest.get("offer", {}) as Dictionary).get("when", "always")) not in ["always", "day_at_least"])


## Whether the morning's look must leave `quest` to next().
static func holds(farm: Node, quest: Dictionary, state: Dictionary, who: String) -> bool:
	return not state.has(str(quest["id"])) and is_held(quest) and is_on(farm, who)


## Whether the queue has nothing to hand out, because next() does it.
static func has_the_queue(farm: Node) -> bool:
	return is_on(farm) and _in_week(farm, farm.HOST_PLAYER_ID)


## What may come now, in the file's order: [quest, whose own or ""]. The engine takes the first it can.
static func next(farm: Node, all: Array[Dictionary], present: Array[String]) -> Array[Array]:
	var out: Array[Array] = []
	var rooms: Dictionary = {}
	var host: Array[String] = [farm.HOST_PLAYER_ID]
	for who: String in _everyone(farm, present):
		if not rooms.has(who) and is_on(farm, who):
			rooms[who] = _room(farm, all, who)
	for quest: Dictionary in all:
		if not is_held(quest):
			continue
		var own: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
		for who: String in (present if own else host):
			if not rooms.has(who) or _state(farm, quest, who).has(str(quest["id"])):
				continue
			var room: Dictionary = rooms[who]
			# After the first week the queue hands out its own again.
			if not room.week and QuestQueue.is_queued(quest):
				continue
			var here: Array[String] = present
			if own:
				here = [who]
			# One thank-you a morning for what was done before anyone asked, not three from the same caller.
			if not room.thanks and not _must_come(quest) and _is_all_done(farm, quest, here):
				continue
			if (room.new or _must_come(quest) or (room.begun and not own and _was_begun(farm, quest, here))) \
					and QuestEngine.is_offered(farm, quest, here, who if own else ""):
				out.append([quest, who if own else ""])
	return out


## The host stands for the farm, in or out.
static func _everyone(farm: Node, present: Array[String]) -> Array[String]:
	var all: Array[String] = present.duplicate()
	if not all.has(farm.HOST_PLAYER_ID):
		all.append(farm.HOST_PLAYER_ID)
	return all


static func _state(farm: Node, quest: Dictionary, who: String) -> Dictionary:
	return farm.player_quest_state.get(who, {}) if quest.get("scope") == QuestEngine.SCOPE_PLAYER else farm.quest_state


static func _must_come(quest: Dictionary) -> bool:
	var day: Variant = _table()[IN_TIME].get(str(quest["id"]))
	return day != null and GameClock.get_day_index() >= int(day)


## What the players did before they were asked. The thanks for it come without waiting for room, but not
## two on the same morning. A gate's quest counts from the day it opens, so it is never begun.
static func _was_begun(farm: Node, quest: Dictionary, present: Array[String]) -> bool:
	return _may_be_begun(quest) and QuestQueue._is_begun(farm, quest, present)


## Whether nothing is left to do in it, so its offer is its thank-you too.
static func _is_all_done(farm: Node, quest: Dictionary, present: Array[String]) -> bool:
	return _may_be_begun(quest) and (quest["steps"] as Array).all(func(step: Dictionary) -> bool:
		return QuestEngine.check_value(farm, step, present) > 0)


## { "week": still in the first days, "new": room for one more, "begun": room for one that was begun,
## "thanks": no quest came and was done at once today }.
static func _room(farm: Node, all: Array[Dictionary], who: String) -> Dictionary:
	var table: Dictionary = _table()
	var today: int = GameClock.get_day_index()
	var week: bool = _in_week(farm, who)
	# On an older farm a new guest's own quests are all that is held, so they are all that counts.
	var alone: bool = today > int(table.last_day) and who != farm.HOST_PLAYER_ID
	var open: int = 0
	var fresh: int = 0
	var begun: int = 0
	var handed: int = 0
	var thanked: bool = false
	var last: int = -int(table.full_wait_days)
	for quest: Dictionary in all:
		if QuestEngine.is_daily(quest) or quest.get("kind") == "first" or quest.get("side", false) and quest.get(QuestQueue.FLAG) == false \
				or (alone and quest.get("scope") != QuestEngine.SCOPE_PLAYER):
			continue
		var entry: Variant = _state(farm, quest, who).get(str(quest["id"]))
		if not entry is Dictionary:
			continue
		var came: bool = int(entry.accepted) == today
		var is_open: bool = int(entry.done) < 0
		thanked = thanked or (came and not is_open)
		if is_held(quest):
			last = maxi(last, int(entry.accepted))
			if came and is_open and not QuestQueue.is_queued(quest):
				handed += 1
			if came and not (entry.steps_done as Array).is_empty() and _may_be_begun(quest):
				begun += 1
		if is_open:
			open += 1
			if came:
				fresh += 1
	if not week:
		return {"week": false, "new": handed < int(table.after_a_morning), "begun": begun < 1, "thanks": not thanked}
	var most: int = int(table.few_new_a_morning if open < int(table.few_open) else table.new_a_morning)
	return {"week": true, "new": fresh < most and (open < int(table.full_at) or today - last >= int(table.full_wait_days)), "begun": begun < 1, "thanks": not thanked}


static func _may_be_begun(quest: Dictionary) -> bool:
	return (quest.get("gates", {}) as Dictionary).is_empty() and not quest.has(QuestEngine.ANY_GATE)


## The end of a morning's look: who is still catching up. After the last day, a morning that had room
## left over shows that nothing waits any more.
static func note(farm: Node, all: Array[Dictionary], present: Array[String]) -> void:
	for who: String in _everyone(farm, present):
		if not is_on(farm, who):
			continue
		if _in_week(farm, who):
			(farm.action_counts.get_or_add(who, {}) as Dictionary)[MARK] = {"count": GameClock.get_day_index(), "xp": 0}
		elif _room(farm, all, who).new:
			(farm.action_counts[who] as Dictionary).erase(MARK)
