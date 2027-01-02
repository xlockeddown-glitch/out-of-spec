extends RefCounted
## Slice 1270: a ripe crop can be the phone's NEXT while quests are open, and on foot E picks it, also
## with the rover parked on it. Getting in keeps its own key.

const World: GDScript = preload("res://tests/test_claim_world.gd")
const HOST: String = "player_1"

var _world: RefCounted = World.new()


func _cell() -> Vector3i:
	return Vector3i(GameState.FIELD.position.x + 1, 0, GameState.FIELD.position.y + 1)


func _middle() -> Vector2:
	return (Vector2(_cell().x, _cell().z) + Vector2(0.5, 0.5)) * Terrain.CELL_M


func _plant(days_grown: int) -> void:
	GameState.tilled_cells[_cell()] = true
	GameState.plantings[_cell()] = {"crop_id": "dust_turnip", "planted_day": 1, "planted_at": 1.0, "days_grown": days_grown,
		"setpoint": 0.2, "out_of_band_days": 0, "out_today": false, "advance": 0}
	GameState.crops_changed.emit()


## Runs `body` with a real farm scene, on a day in the first week, with a quest open and no pin.
func _with_farm(body: Callable) -> String:
	var saved: Dictionary = _world._saved()
	var pin: String = QuestPin.pinned()
	QuestPin.pin("")
	GameClock.elapsed_days = 4.4
	GameState.plantings.clear()
	GameState.cal_log.clear()
	GameState.quest_state.clear()
	GameState.player_quest_state.clear()
	GameState.quest_state["first_calibration"] = QuestEngine._accepted(GameState, DataManager.get_record(&"quests", "first_calibration", "quests"), [HOST] as Array[String])
	var farm: Node = await _world._open_farm()
	var problem: String = await body.call(farm)
	_world._end_farm(farm)
	QuestPin.pin(pin)
	_world._put_back(saved)
	return problem


func test_a_ripe_crop_is_next_before_the_open_quests() -> String:
	return await _with_farm(func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm.get(&"_hud")
		_plant(1)
		if QuestGuide.active_target(GameState, HOST).get("quest", "") == "":
			return "The test needs a quest that leads: %s" % [QuestGuide.active_target(GameState, HOST)]
		_plant(99)
		var active: Dictionary = QuestGuide.active_target(GameState, HOST)
		if active.source != "crop" or active.place != "farm":
			return "The ripe crop does not lead: %s" % [active]
		hud._watch_lead()
		if hud._pinned_label.text.replace(char(0xA0), " ") != "NEXT: Harvest the plot - Dust Turnip is ripe.":
			return "The phone says: " + hud._pinned_label.text
		QuestPin.pin("first_calibration")
		if QuestGuide.active_target(GameState, HOST).source != "pin":
			return "A pinned quest no longer comes first."
		QuestPin.pin("")
		GameClock.elapsed_days = 60.4
		if QuestGuide.active_target(GameState, HOST).source == "crop":
			return "On an older farm something is always ripe, and the quests should lead."
		GameClock.elapsed_days = 4.4
		GameState.plantings.clear()
		return "" if QuestGuide.active_target(GameState, HOST).source != "crop" else "The crop still leads after the harvest.")


func test_e_on_foot_picks_the_ripe_crop_under_the_rover() -> String:
	return await _with_farm(func(farm: Node) -> String:
		var bin: int = GameState.harvest_bin.size()
		await _world._park(farm, _middle())
		await _world._stand(_middle() + Vector2(1.5, 0.0))
		_plant(1)
		if farm.verb_target().get("action") != &"get_out_in":
			return "Beside the rover with nothing ripe, E gets in: %s" % [farm.verb_target()]
		_plant(99)
		if _world._verb(farm) != "Harvest Dust Turnip":
			return "The ripe crop under the rover is not offered: %s" % [farm.verb_target()]
		_world._tree().root.push_input(_world._press(KEY_E))
		await _world._frames(4)
		if GameState.plantings.has(_cell()) or GameState.harvest_bin.size() != bin + 1:
			return "E did not pick it: " + "\n".join(_world._log(farm).slice(-3))
		if not CoopWalkers.on_foot():
			return "E got in the rover as well."
		if farm.verb_target().get("action") != &"get_out_in":
			return "With the crop picked, E should get in again: %s" % [farm.verb_target()]
		# F gets in at once, ripe crop or not.
		_plant(99)
		_world._tree().root.push_input(_world._press(KEY_F))
		await _world._frames(4)
		if CoopWalkers.on_foot():
			return "F must get in with a ripe crop there."
		return "" if GameState.plantings.has(_cell()) else "F picked the crop.")


func test_a_ripe_crop_out_of_reach_is_left_alone() -> String:
	return await _with_farm(func(farm: Node) -> String:
		_plant(99)
		await _world._park(farm, _middle() + Vector2(5.0, 0.0))
		await _world._stand(_middle() + Vector2(3.5, 0.0))
		return "" if farm.verb_target().get("action") == &"get_out_in" else "Out of reach, E wants: %s" % [farm.verb_target()])


func test_the_host_checks_where_the_walker_stands() -> String:
	return await _with_farm(func(_farm: Node) -> String:
		await _world._stand(_middle() + Vector2(1.5, 0.0))
		if not CoopWalkers.ON_FOOT.has(&"harvest_crop") or not FarmCommands.is_within_reach(&"harvest_crop", [_cell()], HOST):
			return "A walker beside the crop is refused."
		await _world._stand(_middle() + Vector2(20.0, 0.0))
		return "" if not FarmCommands.is_within_reach(&"harvest_crop", [_cell()], HOST) else "A walker picks a crop from 20 m off.")
