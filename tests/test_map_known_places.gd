extends RefCounted
## Slice 1143: the farm map has every place a quest step points at, and shows one only once this
## player has a reason to know it.

const Lead: GDScript = preload("res://tests/test_quest_lead.gd")
const PLACE: String = "frost_flats"
const QUEST: String = "soup_for_two"


func _on_map() -> Array:
	return FarmMapUI.resolved_places({"rows": [], "finished": false}).map(func(row: Dictionary) -> String: return row.id)


func _file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FarmMapUI.DATA_PATH))


func _ids(part: String) -> Array:
	return _file().get(part, []).map(func(row: Dictionary) -> String: return row.id)


func _steps() -> Array:
	return DataManager.get_record(&"quests", QUEST, "quests").steps.map(func(step: Dictionary) -> String: return step.id)


func test_every_quest_place_is_on_the_map_once() -> String:
	var all: Array = _ids("places") + _ids("known")
	for id: String in DataManager.get_raw(QuestGuide.TABLE).places:
		if all.count(id) != 1:
			return "%s is on the map's lists %d times." % [id, all.count(id)]
	for row: Dictionary in _file().known:
		if not row.kind in FarmMapUI.KINDS:
			return "%s has no such kind." % row.id
		var where: Dictionary = QuestGuide.where_is(row.id)
		if row.kind != "people" and (not where.has("at") or maxf(absf(where.at.x), absf(where.at.y)) > Terrain.HALF_M):
			return "%s is off the map: %s" % [row.id, where]
	return ""


func test_a_new_farm_shows_none_of_them() -> String:
	return await Lead.new()._farm(func() -> String:
		var shown: Array = _ids("known").filter(func(id: String) -> bool: return id in _on_map())
		return "" if shown.is_empty() else "Shown with no reason: %s" % [shown])


func test_an_open_step_shows_its_place_and_it_stays() -> String:
	return await Lead.new()._farm(func() -> String:
		GameState.quest_state = {QUEST: Lead.new()._entry(1)}
		var shown: Array = _ids("known").filter(func(id: String) -> bool: return id in _on_map())
		if shown != [PLACE]:
			return "Only the step's place should show: %s" % [shown]
		GameState.quest_state = {QUEST: Lead.new()._entry(1, _steps())}
		return "" if PLACE in _on_map() else "A place once been to should stay.")


## A quest of one's own tells only its player.
func test_each_player_knows_their_own() -> String:
	var table: Dictionary = DataManager.get_raw(QuestGuide.TABLE)
	for id: String in table.steps:
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		if quest.get("scope") != QuestEngine.SCOPE_PLAYER:
			continue
		for step_id: String in table.steps[id]:
			var place: String = table.steps[id][step_id]
			if not place in _ids("known"):
				continue
			return await Lead.new()._farm(func() -> String:
				GameState.player_quest_state = {Lead.HOST: {}, Lead.GUEST: {id: Lead.new()._entry(1, [step_id])}}
				if place in _on_map():
					return "The guest's quest shows %s to the host." % place
				var held: String = GameState.local_player_id
				GameState.local_player_id = Lead.GUEST
				var out: String = "" if place in _on_map() else "The guest should see %s." % place
				GameState.local_player_id = held
				return out)
	return ""
