class_name AiringCupboard
extends RefCounted

const ID: String = "airing_cupboard"
const QUEST: String = "the_hill_breathes"
const DOOR: String = "groundfall_crack"
const ROPE: String = "cupboard_rope"
const REACH: float = 2.6
static var _lines: Dictionary = {}

static func line(key: String) -> String:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/airing_cupboard.json"))
	return _lines[key]

static func is_open(farm: Node) -> bool:
	return VoteCase.stage_of(farm) == "settled" and SideCase.filled(farm.side_state)[QUEST].stage != ""

static func _problem(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return "host"
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return "player"
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite() or farm.place_of(who) != ZonePresence.FARM or farm._walkers().is_in_area(who):
		return "foot"
	if at.distance_to(CupboardCrack.MOUTH) > REACH:
		return "far"
	if not is_open(farm):
		return "wide" if VoteCase.stage_of(farm) == "settled" else "thin"
	return ""

static func enter(farm: Node, who: String) -> Dictionary:
	var why: String = _problem(farm, who)
	if why != "":
		return {"ok": false, "line": line(why)}
	farm._walkers().open_side_door(who, DOOR, Time.get_ticks_msec())
	return {"ok": true, "line": line("enter")}
