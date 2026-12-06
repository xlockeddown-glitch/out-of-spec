extends RefCounted
## Hazard first-contact hints (slice 173): HazardHints tells this PC's player each hazard
## kind once, names what helps, never marks another player's contact, and keeps what was
## told in a local file (like QuestSeen), not in the farm save.

const SEEN_PATH: String = "user://test_hazard_hints_seen.cfg"


func _snapshot() -> Dictionary:
	return { "path": HazardHints.path, "local": GameState.local_player_id, "seed": GameState.world_seed }


func _restore(snap: Dictionary) -> void:
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = snap["path"]
	HazardHints.reset()
	GameState.local_player_id = snap["local"]
	GameState.world_seed = snap["seed"]


func _clean() -> void:
	HazardHints.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()


func test_first_contact_tells_once() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	var first: String = HazardHints.tell(&"cold", me)
	var second: String = HazardHints.tell(&"cold", me)
	_restore(snap)
	if first != HazardHints.WORDS[&"cold"]:
		return "First cold contact should show the cold hint, got '%s'." % first
	return "" if second == "" else "A second cold contact should show nothing."


func test_each_kind_has_its_own_hint() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	HazardHints.tell(&"cold", me)
	var heat: String = HazardHints.tell(&"heat", me)
	var problem: String = ""
	if heat != HazardHints.WORDS[&"heat"]:
		problem = "Heat should show its own hint after cold was told."
	for kind: StringName in HazardHints.WORDS:
		var line: String = str(HazardHints.WORDS[kind])
		if not line.begins_with("TIP: ") or line.contains("\n"):
			problem = "Hint for %s should be one TIP: line." % kind
	_restore(snap)
	return problem


func test_unknown_kind_tells_nothing() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var line: String = HazardHints.tell(&"no_such_hazard", GameState.local_player_id)
	_restore(snap)
	return "" if line == "" else "An unknown hazard kind should show nothing."


func test_another_players_contact_does_not_mark_mine() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	var guest_line: String = HazardHints.tell(&"dust", "guest_other")
	var guest_seen: bool = HazardHints.is_seen(&"dust", "guest_other")
	var mine: String = HazardHints.tell(&"dust", me)
	_restore(snap)
	if guest_line != "" or guest_seen:
		return "Another player's contact should show nothing on this PC and mark nothing."
	return "" if mine == HazardHints.WORDS[&"dust"] else "This player's own dust hint should still show."


func test_told_survives_a_reload_and_is_per_farm() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	HazardHints.tell(&"rockfall", me)
	HazardHints.reset()  # as a new session: read the file again
	var kept: bool = HazardHints.is_seen(&"rockfall", me)
	var again: String = HazardHints.tell(&"rockfall", me)
	GameState.world_seed = int(snap["seed"]) + 1  # another farm
	var other_farm: String = HazardHints.tell(&"rockfall", me)
	_restore(snap)
	if not kept or again != "":
		return "A told hint should stay told after the file is read again."
	return "" if other_farm == HazardHints.WORDS[&"rockfall"] else "Another farm should tell the hint again."
