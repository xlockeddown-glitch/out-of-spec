class_name StoryChapters
extends RefCounted
## Pure rules for the story chapters (five of the main story, three of its other endings): which exist and which are
## open for a given farm. Keeps no state between calls.

const TABLE: StringName = &"chapters"
const SECTION: String = "chapters"
const TRUSTED_BAND: String = "Trusted"
const EXPORT_STAGE: int = 7


## All chapter records in table order.
static func all() -> Array[Dictionary]:
	return DataManager.get_records(TABLE, SECTION)


## One chapter record by id, or {} if unknown.
static func record_of(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), SECTION)


## True if `id` is open on `farm`. An id without a rule is closed.
static func is_open(farm: Node, id: String) -> bool:
	if farm == null:
		return false
	match id:
		"arrival":
			return true
		"trusted":
			var trusted: int = farm._band_index_named(TRUSTED_BAND)
			return trusted >= 0 and int(farm._best_band) >= trusted
		"approx":
			return str(farm.collapse_stage) in ["wonky", "folded"]
		"silk":
			return bool(farm.master_audit_passed)
		"bearer":
			return int(farm.line_state.get("bearer", 0)) > 0
		"breeder":
			return int(farm.burrow_end_state.get("signed", 0)) != 0
		"wild":
			return ZoneSign.is_up(farm)
		"export":
			var larder: Variant = farm.larder_state
			return larder is Dictionary and int((larder as Dictionary).get("stage", 0)) >= EXPORT_STAGE
		_:
			return false


## Open chapter ids in table order.
static func open_ids(farm: Node) -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in all():
		var id: String = str(row.get("id", ""))
		if id != "" and is_open(farm, id):
			ids.append(id)
	return ids
