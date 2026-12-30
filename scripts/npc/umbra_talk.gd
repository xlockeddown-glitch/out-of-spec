class_name UmbraTalk
extends RefCounted
## Slice 571: everyday talk with Hester and Desmond at the Umbra camp. Moods, gifts and friendship are
## NpcMoods'. This holds where they can be reached, what they say about the Society's own story, and three
## small questions. An answer is this player's own: 1 or 2 under "umbra:<topic>" in their bond's `fired`.

## In UmbraQuests' order, so an index here is HESTER or DESMOND there.
const PEOPLE: Array[String] = ["hester", "desmond"]
## Each question and who hears it, in the order they are asked.
const TOPICS: Dictionary[String, String] = {"viewer": "hester", "lamp": "desmond", "seats": "desmond"}
const ASKED := 1


static func value(key: String) -> Variant:
	return DataManager.get_value(UmbraCase.TABLE, "talk/" + key, "")


static func reach_problem(farm: Node, who: String, npc_id: String) -> String:
	if who == GameState.MANAGER_ID or farm.robots.has(who):
		return "Only players can talk to characters."
	if not UmbraQuests.opened(farm):
		return UmbraQuests.words("closed")
	return UmbraMeters.reach_problem(farm, who, UmbraQuests.spot(PEOPLE.find(npc_id)))


## Hester has something to offer, ask or take, so her quest page comes first. Desmond never has.
static func business(farm: Node, npc_id: String) -> bool:
	if npc_id != "hester" or not UmbraQuests.opened(farm):
		return false
	return farm.umbra_stage == "" or UmbraQuests.question(farm) >= 0 or (farm.umbra_stage == "sided" and farm._quest_open(UmbraQuests.DARK))


static func _since(farm: Node, stage: String) -> bool:
	return UmbraMeters.stage_index(farm.umbra_state) >= UmbraCase.ORDER.find(stage)


# --- The three questions ------------------------------------------------------------------

## 1 or 2, or 0 while this player hasn't answered. Any other saved number counts as no answer.
static func answer(farm: Node, topic_id: String, who: String) -> int:
	var kept: int = int(NpcMoods.bond(farm, TOPICS[topic_id], who).fired.get("umbra:" + topic_id, 0))
	return kept if kept in [1, 2] else 0


static func _open(farm: Node, topic_id: String) -> bool:
	if not UmbraQuests.opened(farm):
		return false
	match topic_id:
		"viewer": return _since(farm, "blinked")
		"lamp": return _since(farm, "timed") and farm.umbra_stage != "dark" and int(farm.umbra_state.lamp) == 0
		"seats": return farm.umbra_stage == "sided" and int(farm.umbra_state.lamp) == 0
	return false


## The one question this person has for this player now, or "".
static func topic(farm: Node, npc_id: String, who: String) -> String:
	for id: String in TOPICS:
		if TOPICS[id] == npc_id and _open(farm, id) and answer(farm, id, who) == 0:
			return id
	return ""


## Host: keeps an answer. `choice_id` is "umbra_<topic>_<1 or 2>".
static func choose(farm: Node, npc_id: String, choice_id: String, who: String) -> String:
	var id: String = topic(farm, npc_id, who)
	for pick: int in [1, 2]:
		if id != "" and choice_id == "umbra_%s_%d" % [id, pick]:
			NpcMoods.bond(farm, npc_id, who, true).fired["umbra:" + id] = pick
			farm.npc_moods_changed.emit()
			return ""
	return "That choice is not available."


# --- What they say ------------------------------------------------------------------------

## How things stand with the Society. Hester keeps it for her quest page while she has business there.
static func now_line(farm: Node, npc_id: String, who: String) -> String:
	if not UmbraQuests.opened(farm) or business(farm, npc_id):
		return ""
	var said: String = UmbraQuests.say(farm, PEOPLE.find(npc_id))
	if npc_id == "desmond" and said == UmbraWidest.line("desmond") and knows_lamp(farm, who):
		return UmbraWidest.line("knew")
	return said


## What leads up to an open question, or on every other day a line that remembers an answer.
static func later_line(farm: Node, npc_id: String, who: String, day: int) -> String:
	if not UmbraQuests.opened(farm):
		return ""
	var open: String = topic(farm, npc_id, who)
	if open in ["viewer", "seats"]:
		return value(open + "/ask")
	if posmod(day, 2) == 0:
		return ""
	if npc_id == "hester":
		var told: int = answer(farm, "viewer", who)
		if told != 0 and _since(farm, "blinked"):
			return value("viewer/later")[told - 1]
		return "" if farm.umbra_stage == "dark" else value("before")
	var seat: int = answer(farm, "seats", who)
	if seat == 0 or not _since(farm, "sided"):
		return ""
	return value("seats/after" if farm.umbra_stage == "dark" else "seats/before")[seat - 1]


## This player asked about the light in Desmond's pocket, so four of his lines know it: one while the
## moon is turned, and three on the ledge.
static func knows_lamp(farm: Node, who: String) -> bool:
	return answer(farm, "lamp", who) == ASKED


## A line on the ledge as this player hears it. The scene, its order and its choices are the same.
static func dark_line(farm: Node, who: String, at: int, usual: String) -> String:
	if not knows_lamp(farm, who):
		return usual
	return str(DataManager.get_value(UmbraCase.TABLE, "dark/knew/%d" % at, usual))
