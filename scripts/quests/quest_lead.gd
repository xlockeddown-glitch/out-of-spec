class_name QuestLead
extends RefCounted
## The open quest that leads a player when nothing else does: no errand, no place picked on the
## map, no chosen idea and no pin. It is worked out from the farm each time. Nothing is pinned or
## saved for it, and a guest works theirs out from their own copy of the farm.
##
## The quests of `lead_first` in data/quest_places.json come before all others: a new player finishes
## Lin's first job before newer ones take the arrow. Then the newest open story quest leads, then
## the newest of the side quests, lab quests and personal
## quests. One that waits for a day, an hour or a place that is shut is passed over (waits()).

const TABLE: StringName = &"quest_places"
## What a row of `waits` in data/quest_places.json can say. "after", "on" and "evening" go with a path to
## a day the farm keeps: the step is open the day after it, on that day, or from that day's evening.
## "kestrel" can name a spider: the step is open without Kestrel once the farm has it or its silk.
const LATER: String = "later"
const NIGHT: String = "night"
const DAYLIGHT: String = "daylight"
const KESTREL: String = "kestrel"
const EVIDENCE: String = "evidence"
const AFTER: String = "after "
const ON: String = "on "
const EVENING: String = "evening "
## The pad that leads down to each zone. Every one is shut while the tunnels are (TunnelRecall).
const PADS: Dictionary[String, String] = {
	"tunnel_pad": "lava_tubes", "aquifer_pad": "flooded_aquifer", "mine_pad": "colony_mine", "ice_pad": "ice_caves",
	"valles_pad": "valles_marineris", "olympus_pad": "olympus_caves", "polar_pad": "polar_caps",
}
const MINE: String = "colony_mine"
const TERMINAL: String = "shuttle_terminal"
## What the Long Recal is at while there is nothing to do but wait.
const RECAL_WAITS: Array[String] = ["audit", "wait", "away", "fuel_wait"]


## The id of the quest that leads `who`, or "". `open_rows` are their QuestLog.of(...).open when
## the caller has them already. A quest the player unpinned or turned down never leads.
static func of(farm: Node, who: String, open_rows: Variant = null) -> String:
	var rows: Array = open_rows if open_rows is Array else QuestLog.open_of(farm, who)
	var found: Array[Dictionary] = []
	for row: Dictionary in rows:
		if row.kind in ["first", "daily"] or QuestPin.declined(row.id):
			continue
		var quest: Dictionary = DataManager.get_record(&"quests", row.id, "quests")
		found.append({
			"id": row.id, "quest": quest, "main": row.kind == "story" and not quest.get("side", false),
			"day": int(_entry(farm, who, quest).get("accepted", -1)), "after": _came_after(farm, who, quest), "at": found.size(),
		})
	var first: Array = DataManager.get_value(TABLE, "lead_first", [])
	for one: Dictionary in found:
		one["first"] = one.id in first
	found.sort_custom(_sooner)
	# An opening quest that QuestGuide.suggested passed over for a new guest doesn't come back here.
	var opening: Array = DataManager.get_value(TABLE, "opening", [])
	for one: Dictionary in found:
		if not waits(farm, who, one.quest) and not (one.id in opening and not QuestGuide._is_for(farm, who, one.id, rows)):
			return one.id
	return ""


## The first quests of the game, then story, then the newest. Of two that came the same day, the one
## that goes on from what was
## finished last, then the order of the data file.
static func _sooner(a: Dictionary, b: Dictionary) -> bool:
	if a.first != b.first:
		return a.first
	if a.main != b.main:
		return a.main
	if a.day != b.day:
		return a.day > b.day
	if a.after != b.after:
		return a.after > b.after
	return a.at < b.at


static func _entry(farm: Node, who: String, quest: Dictionary) -> Dictionary:
	var own: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
	return (farm.player_quest_state.get(who, {}) if own else farm.quest_state).get(quest.get("id", ""), {})


## The day the last of the quests this one goes on from was done, or -1.
static func _came_after(farm: Node, who: String, quest: Dictionary) -> int:
	var before: Variant = (quest.get("gates", {}) as Dictionary).get("quest_done", [])
	var last: int = -1
	for id: Variant in (before if before is Array else [before]):
		last = maxi(last, int(_entry(farm, who, DataManager.get_record(&"quests", str(id), "quests")).get("done", -1)))
	return last


## Whether there is nothing `who` can do now about the step this open quest is at.
static func waits(farm: Node, who: String, quest: Dictionary) -> bool:
	if quest.id == RecoveryChain.QUEST:
		var next: Dictionary = RecoveryChain.next_step(farm)
		return next.is_empty() or next.action in RECAL_WAITS
	var step: Dictionary = QuestLog.open_step(quest, _entry(farm, who, quest))
	if step.is_empty() or _rule_waits(farm, who, rule_of(quest.id, step.id)):
		return true
	if step.get("check") == "owns_standard" and farm.standard_purchase_problem(str(step.get("standard_id", "")), who) != "":
		return true
	if step.get("counter") == "crops_sold_in_spec" and _is_growing(farm, str(step.get("where", {}).get("crop_id", ""))):
		return true
	return _is_shut(farm, who, quest, QuestGuide.place_of(quest.id, step.id))


static func rule_of(quest_id: String, step_id: String) -> String:
	return str(DataManager.get_value(TABLE, "waits/%s/%s" % [quest_id, step_id], ""))


static func _rule_waits(farm: Node, who: String, rule: String) -> bool:
	match rule:
		"":
			return false
		LATER:
			return true
		NIGHT:
			return not farm.forage_night()
		DAYLIGHT:
			return farm.forage_night()
		KESTREL:
			return not farm.kestrel_present()
		EVIDENCE:
			return DailyOffers.due_ahead(farm, who) == 0
	if rule.begins_with(KESTREL):
		var spider: String = rule.trim_prefix(KESTREL).strip_edges()
		return not farm.kestrel_present() and not farm.is_caught(spider) and farm.whole_spools_of(StringName(spider)) == 0
	var today: int = GameClock.get_day_index()
	if rule.begins_with(AFTER):
		return today <= _day_at(farm, rule.trim_prefix(AFTER))
	if rule.begins_with(EVENING):
		var day: int = _day_at(farm, rule.trim_prefix(EVENING))
		return today < day or (today == day and not ElevatorMeeting.is_night(GameClock.get_hour()))
	return today < _day_at(farm, rule.trim_prefix(ON))


## The day kept at `path` ("second_state/somewhere/day"), or -1 when there is none.
static func _day_at(farm: Node, path: String) -> int:
	var parts: PackedStringArray = path.split("/")
	var value: Variant = farm.get(parts[0])
	for part: String in parts.slice(1):
		value = (value as Dictionary).get(part) if value is Dictionary else null
	return int(value) if value is int or value is float else -1


## Whether `step` is to sell a crop that the farm has no crate of yet, so the plot comes first.
static func still_to_grow(farm: Node, step: Dictionary) -> bool:
	return step.get("counter") == "crops_sold_in_spec" and not _has_crate(farm, str(step.get("where", {}).get("crop_id", "")))


static func _has_crate(farm: Node, crop_id: String) -> bool:
	return farm.harvest_bin.any(func(crop: Dictionary) -> bool: return crop.get("crop_id") == crop_id and farm.lin_counts_in_spec(crop))


## Whether the crop is on its way: some is planted, none is ripe and none waits to be sold.
static func _is_growing(farm: Node, crop_id: String) -> bool:
	if _has_crate(farm, crop_id):
		return false
	var growing: bool = false
	for cell: Vector3i in farm.plantings:
		if farm.plantings[cell].crop_id == crop_id:
			if farm.is_crop_ready(cell):
				return false
			growing = true
	return growing


## Whether the way to `place` is shut to a player who isn't down there or out there already. A zone
## the lab level only warns about is not shut: the first visit is how a player gets to know it.
static func _is_shut(farm: Node, who: String, quest: Dictionary, place: String) -> bool:
	var here: String = farm.place_of(who)
	if PADS.has(place):
		if here == PADS[place]:
			return false
		return TunnelRecall.closed(GameClock.elapsed_days) or (PADS[place] == MINE and not farm.mine_gate_open)
	if place == TERMINAL and here == ZonePresence.FARM:
		var moon: String = str(quest.get("zone", ""))
		if quest.get("id") in [DeimosEggQuest.ID, PhobosParcelsQuest.ID]:
			return not farm.shuttle_licensed or Shuttle.next_bookable(moon, GameClock.elapsed_days) != GameClock.elapsed_days
		return not farm.shuttle_licensed or (Shuttle.is_moon(moon) and not Shuttle.is_open(moon, GameClock.elapsed_days))
	return false


## What is wrong in the `waits` part of a quest_places table. Empty when it is right.
static func problems(table: Dictionary, farm: Node) -> Array[String]:
	var out: Array[String] = []
	var all: Dictionary = table.get("waits", {})
	for quest_id: String in all:
		var steps: Array = DataManager.get_record(&"quests", quest_id, "quests").get("steps", [])
		for step_id: String in all[quest_id]:
			var rule: String = str(all[quest_id][step_id])
			if not steps.any(func(step: Dictionary) -> bool: return step.get("id") == step_id):
				out.append("waits: %s has no step %s" % [quest_id, step_id])
			if rule in [LATER, NIGHT, DAYLIGHT, KESTREL, EVIDENCE]:
				continue
			if rule.begins_with(KESTREL) and DataManager.has_record(&"economy", rule.trim_prefix(KESTREL).strip_edges(), "kestrel_spiders"):
				continue
			var path: String = rule.trim_prefix(AFTER).trim_prefix(ON).trim_prefix(EVENING)
			if path == rule or not farm.get(path.get_slice("/", 0)) is Dictionary:
				out.append("waits: %s/%s can't be '%s'" % [quest_id, step_id, rule])
	return out
