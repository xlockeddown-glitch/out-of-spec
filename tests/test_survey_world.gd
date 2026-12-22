extends RefCounted
## Orin's survey on the farm (slice 406): E's prompt and E's press agree at every spot, the
## crosses and pins show, and the hint line points to the next one.
## Every global touched is saved first and put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _saved() -> Dictionary:
	return {
		"held": SaveGame.snapshot(), "days": GameClock.elapsed_days, "rounds": GameState.npc_rounds.duplicate(true),
		"moods": GameState.npc_moods.duplicate(true), "talked": GameState._talked_on.duplicate(true),
		"survey": GameState.survey_state.duplicate(true), "secret": GameState.survey_secret.duplicate(true),
		"guest": FarmCommands.guest, "local": GameState.local_player_id, "tractor_job": GameState.tractor_job,
		"out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true),
		"in_area": CoopWalkers.in_area.duplicate(true), "device": Controls.last_device, "pad": Controls.pad_present_override,
	}


func _put_back(saved: Dictionary) -> void:
	for node: Node in _tree().get_nodes_in_group(SurveyUI.GROUP):
		node.get_parent().remove_child(node)
		node.free()
	SaveGame.restore(saved["held"])
	GameState.npc_moods = saved["moods"]
	GameClock.elapsed_days = saved["days"]
	GameState.npc_rounds = saved["rounds"]
	GameState._talked_on = saved["talked"]
	GameState.survey_state = saved["survey"]
	GameState.survey_secret = saved["secret"]
	FarmCommands.guest = saved["guest"]
	GameState.local_player_id = saved["local"]
	GameState.tractor_job = saved["tractor_job"]
	CoopWalkers.out = saved["out"]
	CoopWalkers.riding = saved["riding"]
	CoopWalkers.in_area = saved["in_area"]
	Controls.last_device = saved["device"]
	Controls.pad_present_override = saved["pad"]
	Clickable.hovered = null


func _open_farm() -> Node:
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.ensure_player_rover("player_1")
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.in_area.clear()
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	GameState.survey_state = SurveyCase.clean()
	GameState.survey_secret = SurveyCase.draw_secret(GameState.world_seed)
	GameState.quest_state[SurveyCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	_tree().root.gui_release_focus()
	await _frames()
	return farm


func _end_farm(farm: Node) -> void:
	CoopWalkers.out.erase("player_1")
	if farm.is_inside_tree():
		farm.get_parent().remove_child(farm)
	farm.free()


func _stand(at: Vector2) -> void:
	CoopWalkers.out["player_1"] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]
	await _frames()


func _verb(farm: Node) -> String:
	return str(farm.verb_target().get("verb", ""))


func _log(farm: Node) -> Array:
	return Array((farm.get(&"_hud") as FieldPhoneHUD)._log_lines)


## Stands at `at`, checks the prompt is the `job` verb, presses E and gives the log lines it added.
func _e_does(farm: Node, at: Vector2, job: String) -> String:
	await _stand(at)
	var target: Dictionary = farm.verb_target()
	if str(target.get("verb", "")) != SurveyCase.line("verb_" + job) or str(target.get("survey", "")) != job:
		return "The prompt should be '%s', got %s." % [job, target.get("verb", target)]
	_tree().root.push_input(_press(KEY_E))
	await _frames(3)
	var screen: Node = _tree().get_first_node_in_group(SurveyUI.GROUP)
	if job in ["board", "page"]:
		if screen == null:
			return "E for the %s should open the survey board." % job
		screen.free()
	elif screen != null and not bool(GameState.survey_state.found):
		return "E to %s should not open the board." % job
	return ""


func test_e_prompt_and_press_agree_through_the_whole_survey() -> String:
	var saved: Dictionary = _saved()
	var farm: Node = await _open_farm()
	var problem: String = await _survey(farm)
	_end_farm(farm)
	_put_back(saved)
	return problem


func _survey(farm: Node) -> String:
	var state: Dictionary = GameState.survey_state
	GameState.quests_changed.emit()
	await _frames()
	var pins: SurveyPins = farm.find_children("*", "SurveyPins", true, false).front()
	if pins == null or not pins.has_node("Cross1"):
		return "The crosses should stand on the farm once Orin asks."
	for pin: int in SurveyCase.FLAGGED:
		var why: String = await _e_does(farm, SurveyCase.cross_at(pin), "sight")
		if why != "":
			return "Cross %d: %s" % [pin, why]
		if (state.sights as Array).size() != pin or not _log(farm).has(SurveyCase.reading_line(state.sights[-1])):
			return "E at cross %d should measure it and log what it read." % pin
	if not pins.has_node("Pin4"):
		return "The sighted pins should show."
	var foot: Vector2 = SurveyCase.pin_spot(SurveyCase.sight_of(state, SurveyCase.ROZ_PIN))
	var said: String = await _e_does(farm, foot, "foot")
	if said != "" or state.feet != [SurveyCase.ROZ_PIN] or not _log(farm).has(SurveyCase.line("foot_fresh") % "3"):
		return "E at pin 3 should find fresh dirt: " + said
	var fifth: Vector2 = SurveyCase.cross_at(SurveyCase.BURIED)
	said = await _e_does(farm, fifth, "board")
	if said != "":
		return "The fifth cross: " + said
	GameState.survey_answer("turn", "player_1")
	said = await _e_does(farm, SurveyCase._v(state.answer.at), "dig")
	if said != "" or state.found or not _log(farm).has(SurveyCase.line("dug_empty")) or not pins.has_node("Hole0"):
		return "A wrong mark is an empty hole: " + said
	await _stand(fifth)
	GameState.survey_leave_out(SurveyCase.ROZ_PIN, true, "player_1")
	GameState.survey_answer(SurveyCase.RIGHT_KIND, "player_1")
	var tin: Vector2 = SurveyCase._v(state.answer.at)
	said = await _e_does(farm, tin, "dig")
	if said != "" or not state.found or not pins.has_node("Tin"):
		return "The right mark is the tin: " + said
	var page: Node = _tree().get_first_node_in_group(SurveyUI.GROUP)
	if page == null:
		return "Finding the tin should open the page."
	page.free()
	return await _e_does(farm, tin, "page")


func test_nothing_to_do_before_orin_asks_and_the_hint_points_the_way() -> String:
	var saved: Dictionary = _saved()
	var farm: Node = await _open_farm()
	var problem: String = await _hints(farm)
	_end_farm(farm)
	_put_back(saved)
	return problem


## Stands at `at` and waits until the walker on screen is there too.
func _walk(farm: Node, at: Vector2) -> void:
	await _stand(at)
	var walkers: FarmWalkers = farm.get(&"_walkers")
	for i: int in 60:
		if walkers.own_at().distance_to(at) < 1.0:
			return
		await _tree().physics_frame


func _hints(farm: Node) -> String:
	var asked: Dictionary = GameState.quest_state[SurveyCase.QUEST_ID]
	GameState.quest_state.erase(SurveyCase.QUEST_ID)
	GameState.quests_changed.emit()
	await _stand(SurveyCase.cross_at(1))
	if farm.verb_target().has("survey") or farm.call(&"_survey_hint") != "":
		return "Before Orin asks a cross is just ground."
	GameState.quest_state[SurveyCase.QUEST_ID] = asked
	GameState.quests_changed.emit()
	await _walk(farm, SurveyCase.cross_at(1) + Vector2(30.0, 0.0))
	var hint: String = farm.call(&"_survey_hint")
	if not hint.contains(SurveyCase.line("cross_name") % "1") or not hint.contains(SP811.number(30, 0)):
		return "30 m from cross 1 the hint should name it, got '%s'." % hint
	await _walk(farm, Vector2.ZERO)
	return "" if farm.call(&"_survey_hint") == "" else "Far from every cross there should be no hint."
