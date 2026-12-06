extends RefCounted
## data/zones.json (slice 135): asteroid_belt and outer_moons entrance and notes
## stay in sync with the built hubs and depths, and state the real max depth counts.

const STALE_PHRASES: Array[String] = [
	"nothing past the hub yet",
	"not built yet",
	"sketched only",
]


func _check_row(zone_id: StringName, max_depth: int) -> String:
	var row: Dictionary = ZoneData.zone(zone_id)
	if row.is_empty():
		return "%s row is missing from data/zones.json." % zone_id
	if not ZoneData.is_playable(zone_id):
		return "%s should be playable (hub_scene exists)." % zone_id

	var entrance: String = str(row.get("entrance", ""))
	var notes: String = str(row.get("notes", ""))
	if entrance.is_empty() or notes.is_empty():
		return "%s entrance and notes must be non-empty." % zone_id

	var combined_lower: String = (entrance + "\n" + notes).to_lower()
	for phrase: String in STALE_PHRASES:
		if combined_lower.contains(phrase):
			return "%s entrance/notes still contains stale text: '%s'." % [zone_id, phrase]

	var depth_re: RegEx = RegEx.create_from_string("\\b%d\\b" % max_depth)
	if depth_re.search(entrance) == null:
		return "%s entrance does not state max depth %d." % [zone_id, max_depth]
	if depth_re.search(notes) == null:
		return "%s notes does not state max depth %d." % [zone_id, max_depth]
	return ""


func test_asteroid_belt_text_matches_built_depths() -> String:
	return _check_row(&"asteroid_belt", BeltDepth.MAX_DEPTH)


func test_outer_moons_text_matches_built_depths() -> String:
	return _check_row(&"outer_moons", MoonDepth.MAX_DEPTH)


func test_playable_far_rows_do_not_claim_sketched_only() -> String:
	for row: Dictionary in ZoneData.rows():
		var id: StringName = StringName(str(row.get("id", "")))
		if str(row.get("area", "")) != "far" or not ZoneData.is_playable(id):
			continue
		var combined: String = (str(row.get("entrance", "")) + "\n" + str(row.get("notes", ""))).to_lower()
		if combined.contains("sketched only"):
			return "%s is playable but still claims 'sketched only'." % id
	return ""
