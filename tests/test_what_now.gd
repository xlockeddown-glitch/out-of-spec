extends RefCounted

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _of(kind: String, who: String = HOST) -> Dictionary:
	for row: Dictionary in WhatNow.ideas(GameState, who):
		if row.kind == kind:
			return row
	return {}


func test_actions() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
		var result: String = _actions()
		SaveGame.restore(saved)
		return result)


func _actions() -> String:
	var guide: Guide = Guide.new()
	GameState.quest_state = {"first_water": guide._entry()}
	GameState.player_quest_state = {HOST: {"missing_blocks": guide._entry()}}
	GameState.job_board.clear()
	GameState.fishing_poles.clear()
	guide._stand(Vector2.ZERO)
	var before: Dictionary = SaveGame.snapshot().duplicate(true)
	var first: Array[Dictionary] = WhatNow.ideas(GameState, HOST)
	for i: int in 100:
		if first != WhatNow.ideas(GameState, HOST):
			return "Ideas changed without an action."
	if before != SaveGame.snapshot():
		return "Reading changed the save."
	GameState.get_sensor(GameState.SOIL_PROBE_ID).error += 1.0
	if first != WhatNow.ideas(GameState, HOST):
		return "A hidden fault changed the list."
	if first[0].place != "farm" or first.size() > 3:
		return "Expected the opening goal: %s" % [first]
	var cell := Vector3i.ZERO
	GameState.till(cell, HOST)
	if GameState.plant_crop(cell, "", 0, HOST) != "":
		return "Could not plant."
	GameState.update_quests([HOST], false)
	if _of("Goal").get("id") != "missing_blocks/find" or _of("Goal").place != "":
		return "A find should have words alone: %s" % [_of("Goal")]
	GameState.plantings[cell].days_grown = 100
	if _of("Farm").get("place") != "farm" or GameState.harvest_crop(cell, HOST).is_empty() or str(_of("Farm").get("id")).begins_with("crop/"):
		return "A ripe crop was missing or stayed after harvest."
	GameState.quest_state.clear()
	var pick: Dictionary = _of("Little")
	if not str(pick.get("place")).begins_with("forage/"):
		return "No free find: %s" % [pick]
	var find: Dictionary = ZoneDepth.find_in(Forage.current(GameState.world_seed), pick.id)
	guide._stand(find.at)
	var got: Dictionary = GameState.forage_start(pick.id, 1, MinigameSettings.Mode.OFF, false, HOST)
	if not got.ok or not GameState.forage_finish(got.ticket, MiningBar.OFF_SCORE, HOST).ok or _of("Little").get("id") == pick.id:
		return "The suggested find could not be gathered."
	GameClock.elapsed_days += 1.0
	var talk: Dictionary = _of("Little")
	if not str(talk.get("id")).begins_with("talk/"):
		return "Tomorrow did not turn to a talk: %s" % [talk]
	QuestEngine.accept_offer(GameState, DataManager.get_record(&"quests", "daily_tibby_hello", "quests"), HOST)
	if _of("Today").get("id") != "daily_tibby_hello/talk" or not _of("Today", GUEST).is_empty():
		return "The ask belongs only to its player."
	if GameState.talk_to_npc(talk.place, HOST) != "" or _of("Little").get("id") == talk.id or _of("Little", GUEST).get("id") != talk.id:
		return "A hello should count once for just this player."
	GameState.talk_to_npc("bram", HOST)
	GameState.update_quests([HOST], false)
	if not QuestEngine.daily_done(GameState, HOST) or not _of("Today").is_empty():
		return "The daily ask stayed after both talks."
	for day: int in range(3, 12):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 11)
		if _of("Little").get("id") in ["fish", "mine", "fetch", "gnats"]:
			return "A locked activity slipped through."
	return ""
