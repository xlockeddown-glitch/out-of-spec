class_name PuckerCase
extends RefCounted
## Pucker Lake's state and stage rules (slice 481).
## One saved dictionary on the farm (`pucker_state`: { mark, day }).
## Host-run; quests are added in later slices.

const TABLE: StringName = &"pucker"
const NPC: String = "odile"
## The foot of the lifeguard's chair Odile sits in: where a visitor stands to talk to her.
const ODILE_AT := Vector2(92.5, -80.3)
const TALK_M: float = 3.0
const MAX_DAY: int = 1000000

## The mark order, never renamed.
const ORDER: Array[String] = [
	"none", "met", "fished", "set", "q1",
	"flows", "sours", "culprit", "q2",
	"basket", "why", "drum", "q3",
	"line", "drops", "volume", "q4",
	"titrated", "dosed", "refuge", "q5",
	"log", "drains", "door", "q6",
	"jars", "poured", "clear", "stocked", "q7",
]
const QUEST_MARKS: Array[String] = ["q1", "q2", "q3", "q4", "q5", "q6", "q7"]


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func clean() -> Dictionary:
	return {"mark": "none", "day": 0}


## How many of q1..q7 have been reached (0..7).
static func stage(state: Dictionary) -> int:
	var mark: String = str(state.get("mark", "none"))
	var idx: int = ORDER.find(mark)
	if idx < 0:
		return 0
	var count: int = 0
	for q: String in QUEST_MARKS:
		if idx >= ORDER.find(q):
			count += 1
	return count


static func stage_row(stage_idx: int) -> Dictionary:
	var stages: Variant = DataManager.get_value(TABLE, "stages", [])
	if stages is Array and stage_idx >= 0 and stage_idx < (stages as Array).size():
		var row: Variant = (stages as Array)[stage_idx]
		if row is Dictionary:
			return row
	return {}


## Odile's line for the current stage, shown first when talking to her.
static func now_line(farm: Node) -> String:
	return str(stage_row(stage(farm.pucker_state)).get("odile_line", ""))


## Host: runs a Pucker Lake job. Returns "" on success, else a refusal reason.
static func do_job(farm: Node, job: String, value: String, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	var why: String = farm.pucker_reach_problem(who)
	if why != "":
		return why
	match job:
		"meet":
			if value != "" or str(farm.pucker_state.get("mark", "none")) != "none":
				return line("not_now")
			farm.pucker_state["mark"] = "met"
			farm.pucker_state["day"] = GameClock.get_day_index()
			farm.pucker_changed.emit()
			return ""
		_:
			return line("bad_job")


## Strict validation for saved pucker_state.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'pucker_state' must be a dictionary."
	var dict: Dictionary = raw
	if dict.size() != 2 or not dict.has("mark") or not dict.has("day"):
		return "'pucker_state' has the wrong keys."
	if not dict["mark"] is String or not str(dict["mark"]) in ORDER:
		return "'pucker_state' has an unknown mark."
	if typeof(dict["day"]) != TYPE_INT or int(dict["day"]) < 0 or int(dict["day"]) > MAX_DAY:
		return "'pucker_state' has an invalid day."
	return ""
