class_name FieldXp
extends RefCounted
## The bigger ways to train a skill that open at level 30 (slice 1187). Each is a row of xp_sources
## in data/skills.json with an `on` list: the events that pay it, once a day for each player. Its
## training row says from which level. The host calls `note` where the event really happens, so a
## guest is paid like the host. An event is an xp source's id, a counter's name, or a name made here.
## One that ends in "*" stands for every event that starts that way, up to a ":".

const TODAY: String = "today:"

## event -> [{ "id", "skill", "level" }], made from the data once.
static var _rows: Dictionary[String, Array] = {}


static func note(farm: Node, who: String, event: String) -> void:
	if FarmCommands.guest or who == "" or who == GameState.MANAGER_ID:
		return
	if _rows.is_empty():
		_read()
	for row: Dictionary in _rows.get(event, []) + _rows.get(event.left(event.rfind(":") + 1) + "*", []):
		_pay(farm, who, row)


## A level of a zone counts for every level above it too: a lift may pass some.
static func note_depth(farm: Node, who: String, event: String, depth: int) -> void:
	for level: int in range(1, depth + 1):
		note(farm, who, "%s:%d" % [event, level])


## Kept like the day's limit on beds (GameState.BED_XP_TODAY): "count" is the day, "xp" what it paid.
static func _pay(farm: Node, who: String, row: Dictionary) -> void:
	if farm.skill_level(row.skill, who) < row.level:
		return
	var day: int = GameClock.get_day_index()
	var mine: Dictionary = farm.action_counts.get_or_add(who, {})
	var today: Dictionary = mine.get(TODAY + row.id, {})
	if int(today.get("xp", 0)) > 0 and int(today.get("count", -1)) == day:
		return
	mine[TODAY + row.id] = { "count": day, "xp": int(DataManager.get_record(&"skills", row.id, "xp_sources").xp) }
	farm._award_xp(row.id, who)


static func _read() -> void:
	for source: Dictionary in DataManager.get_records(&"skills", "xp_sources"):
		for event: String in source.get("on", []):
			var level: int = 1
			for tier: Dictionary in DataManager.get_record(&"skills", source.skill, "skills").training:
				if tier.source == source.id:
					level = int(tier.min_level)
			var rows: Array = _rows.get_or_add(event, [])
			rows.append({ "id": source.id, "skill": source.skill, "level": level })
