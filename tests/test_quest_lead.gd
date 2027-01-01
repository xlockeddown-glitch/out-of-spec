extends RefCounted
## Slice 1142: with nothing pinned, the newest open story quest leads on the phone, with the arrow,
## in WHAT NOW? and on the map. It is worked out each time: nothing is pinned or saved for it.

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const Now: GDScript = preload("res://tests/test_what_now.gd")
const Phone: GDScript = preload("res://tests/test_phone_keys.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "guest_1142"


func _entry(day: int, steps_done: Array = []) -> Dictionary:
	return Guide.new()._entry(steps_done).merged({"accepted": day}, true)


## A farm on `day` at `hour` where the tractor runs and no quest is open.
func _farm(body: Callable, day: int = 12, hour: float = 11.0) -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot().duplicate(true)
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.quest_state = {}
		GameState.player_quest_state = {HOST: {}, GUEST: {}}
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
		var out: Variant = await body.call()
		SaveGame.restore(saved)
		return out if out is String else "The test stopped early.")


func _lead(who: String = HOST, idea: Dictionary = {}) -> Dictionary:
	return QuestGuide.active_target(GameState, who, idea)


func test_the_newest_story_quest_leads() -> String:
	return await _farm(func() -> String:
		if _lead().source != "":
			return "With no quest open nothing should lead: %s" % _lead()
		GameState.shuttle_licensed = true
		GameState.quest_state = {"twelve_hundred_tall": _entry(11)}
		if _lead().get("quest") != "twelve_hundred_tall":
			return "With no main story quest open the side quest should lead: %s" % _lead()
		GameState.quest_state.merge({"door_grease": _entry(3), "something_orange": _entry(8)})
		if _lead() != {"source": "quest", "place": "roz", "quest": "something_orange"}:
			return "The newest story quest should lead to Roz: %s" % _lead()
		if QuestPin.pinned() != "" or QuestGuide.guided(GameState, HOST) != "":
			return "Nothing should be pinned for the player."
		return "")


func test_the_next_quest_of_the_line_leads() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {
			"everybodys_map_is_wrong": _entry(5).merged({"done": 12}, true),
			"door_grease": _entry(12), "something_orange": _entry(12), "wrong_address": _entry(12),
		}
		return "" if _lead().get("quest") == "wrong_address" and _lead().place == "quill_ship" else "Of three that came today, the one that goes on should lead: %s" % _lead())


func test_the_players_own_choice_wins() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {"door_grease": _entry(3), "something_orange": _entry(8)}
		var idea: Dictionary = {"id": "crop", "text": "Harvest", "why": "Ripe.", "place": "farm", "kind": "Farm"}
		if _lead(HOST, idea).source != "idea":
			return "A chosen idea should lead before the quest."
		QuestPin.pin("door_grease")
		if _lead().source != "pin" or _lead().quest != "door_grease":
			return "The pin should win: %s" % _lead()
		QuestPin.unpin()
		QuestPin.decline("something_orange")
		if _lead().get("quest", "") == "something_orange":
			return "A quest that was put off should not lead."
		GameSettings.set_show_the_way(false)
		return "" if _lead().source == "" else "With Show the way off nothing should lead: %s" % _lead())


func test_a_step_that_waits_is_passed_over() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {"door_grease": _entry(3), "the_vote": _entry(8, _before("the_vote", "settled"))}
		GameState.groundfall_state["vote"] = {"day": 12}
		if _lead().quest != "door_grease":
			return "The vote is counted tomorrow, so the older quest should lead: %s" % _lead()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 11.0)
		if _lead().quest != "the_vote":
			return "The day after, the vote should lead again: %s" % _lead()
		GameState.quest_state = {"door_grease": _entry(3), "who_is_lost": _entry(8, _before("who_is_lost", "ship"))}
		if _lead().quest != "door_grease":
			return "A step for the night should not lead by day: %s" % _lead()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 23.0)
		return "" if _lead().quest == "who_is_lost" else "At night the star step should lead: %s" % _lead())


func test_a_place_that_is_shut_is_passed_over() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {"door_grease": _entry(3), "as_advertised": _entry(8)}
		GameState.shuttle_licensed = false
		if _lead().quest != "door_grease":
			return "Without a license the shuttle quest can't be done: %s" % _lead()
		GameState.shuttle_licensed = true
		GameState.quest_state.as_advertised.accepted = 8
		if _lead().quest != "as_advertised":
			return "With a license the shuttle quest should lead: %s" % _lead()
		var table: Dictionary = (DataManager.get_raw(QuestGuide.TABLE) as Dictionary).duplicate(true)
		table.steps["something_orange"]["meet"] = "mine_pad"
		DataManager._raw[QuestGuide.TABLE] = table
		GameState.quest_state = {"door_grease": _entry(3), "something_orange": _entry(8)}
		GameState.mine_gate_open = false
		if _lead().quest != "door_grease":
			return "A quest behind the shut mine gate should not lead: %s" % _lead()
		GameState.mine_gate_open = true
		return "" if _lead().quest == "something_orange" else "Once the gate is open it should lead: %s" % _lead())


## The steps of a quest that come before `step_id`.
func _before(quest_id: String, step_id: String) -> Array:
	var out: Array = []
	for step: Dictionary in DataManager.get_record(&"quests", quest_id, "quests").steps:
		if step.id == step_id:
			break
		out.append(step.id)
	return out


func test_each_player_has_their_own_lead() -> String:
	return await _farm(func() -> String:
		var own: String = ""
		for quest: Dictionary in DataManager.get_raw(&"quests").quests:
			if quest.get("scope") == QuestEngine.SCOPE_PLAYER and quest.kind not in ["first", "daily"] and not QuestEngine.is_daily(quest):
				GameState.player_quest_state[GUEST] = {quest.id: _entry(9)}
				if not QuestLead.waits(GameState, GUEST, quest):
					own = quest.id
					break
		if own == "":
			return "No personal quest to test with."
		if _lead(GUEST).get("quest") != own or _lead().source != "":
			return "Only the guest has '%s' open: guest %s, host %s" % [own, _lead(GUEST), _lead()]
		GameState.quest_state = {"something_orange": _entry(8)}
		# The farm's story leads the guest too, also before the host's tractor runs.
		GameState.tractor_job = 0
		GameState.local_player_id = GUEST
		FarmCommands.guest = true
		var lead: Dictionary = _lead(GUEST)
		var goal: Dictionary = WhatNow.ideas(GameState, GUEST)[0]
		FarmCommands.guest = false
		GameState.local_player_id = HOST
		return "" if lead.get("quest") == "something_orange" and goal.kind == "Goal" and goal.id == "something_orange/meet" else "The guest should be led to Roz: %s, %s" % [lead, goal])


func test_an_old_save_gets_the_same_lead() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {"door_grease": _entry(3), "something_orange": _entry(8)}
		var old: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
		GameState.new_farm()
		SaveGame.restore(old)
		GameState.local_player_id = HOST
		if _lead().get("quest") != "something_orange":
			return "A loaded farm should lead to its newest story quest: %s" % _lead()
		return "" if JSON.stringify(SaveGame.snapshot().keys()) == JSON.stringify(old.keys()) else "The lead should add nothing to the save.")


func test_the_phone_names_it_from_day_five() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		var guide: QuestGuide = QuestGuide.make(hud, null)
		hud.add_child(guide)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 11)
		GameState.quest_state = {"door_grease": _entry(3), "who_is_lost": _entry(8, _before("who_is_lost", "ship"))}
		GameState.quests_changed.emit()
		hud.set_page(FieldPhoneHUD.Page.DRIVE)
		hud._process(2.0)
		var line: String = hud._pinned_label.text.replace("\u00a0", " ")
		if not hud._pinned_label.visible or not line.begins_with("NEXT: Door Grease - ") or guide._place != QuestGuide.place_of("door_grease", "before"):
			return "The phone should lead to Door Grease: '%s', arrow '%s'" % [line, guide._place]
		if hud.find_child("PinQuest_door_grease", true, false) == null:
			return "The quest that leads should still have its pin button."
		# The hour alone changes what leads, and the arrow goes with the line.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 23)
		hud._process(2.0)
		line = hud._pinned_label.text.replace("\u00a0", " ")
		if not line.begins_with("NEXT: Who Is Lost? - ") or guide._place != QuestGuide.place_of("who_is_lost", "ship"):
			return "At night the star step should lead: '%s', arrow '%s'" % [line, guide._place]
		GameSettings._config().set_value("phone", "put_away", true)
		hud._switch(false)
		var watch: String = hud.strip.priority.text.replace("\u00a0", " ")
		if not "Who Is Lost?" in watch:
			return "The watch should name it too: '%s'" % watch
		GameSettings.set_show_the_way(false)
		hud._process(2.0)
		return "" if not hud._pinned_label.visible and guide._place == "" else "Show the way off should hide it.")


func test_what_now_has_one_goal_row_for_it() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {"door_grease": _entry(3), "something_orange": _entry(8)}
		var goals: Array = WhatNow.ideas(GameState, HOST).filter(func(row: Dictionary) -> bool: return row.kind == "Goal")
		if goals.size() != 1 or goals[0].id != "something_orange/meet" or goals[0].place != "roz":
			return "WHAT NOW? should have the quest that leads as its goal: %s" % [goals]
		var kept: Array[Dictionary] = WhatNow.shortlist(GameState, HOST, [], "door_grease/before")
		return "" if kept[0].id == "door_grease/before" else "A goal the player chose should stay: %s" % [kept])


func test_the_map_marks_its_place() -> String:
	return await _farm(func() -> String:
		GameState.quest_state = {"door_grease": _entry(3), "wrong_address": _entry(8)}
		var rows: Array[Dictionary] = FarmMapUI.resolved_places({"rows": [], "finished": false})
		if rows[0].kind != "quest" or rows[0].id != "quill_ship" or rows[0].mark != "Wrong Address" or not rows[0].present:
			return "The Quills' ship should be marked with the quest: %s" % rows[0]
		if FarmMapUI.map_entries().any(func(row: Dictionary) -> bool: return row.id == "quill_ship"):
			return "Pick a place the map doesn't list itself."
		QuestPin.pin("door_grease")
		rows = FarmMapUI.resolved_places({"rows": [], "finished": false})
		var labs: Array = rows.filter(func(row: Dictionary) -> bool: return row.id == "cal_lab")
		return "" if labs.size() == 1 and rows[0] == labs[0] and labs[0].label.begins_with("Door Grease: ") else "The pinned quest's place should be there once: %s" % [labs])


func test_the_four_missing_arrows() -> String:
	for at: Array in [["thirsty_probe", "kit", "bram_bay"], ["thirsty_probe", "sell", "bram_bay"], ["daily_odalys_urn", "urn", "b_shift_hatch"],
			["daily_orin_doors", "doors", "burrow_end_door"], ["daily_tibby_box", "box", "shuttle_terminal"]]:
		if QuestGuide.place_of(at[0], at[1]) != at[2]:
			return "%s/%s should lead to %s." % at
	return ""


func test_a_wrong_wait_is_refused() -> String:
	for rule: String in ["soon", "after nothing/day", "kestrel cow", ""]:
		if QuestLead.problems({"waits": {"the_vote": {"settled": rule}}}, GameState).is_empty():
			return "'%s' is no rule." % rule
	if QuestLead.problems({"waits": {"the_vote": {"nope": "later"}}}, GameState).is_empty():
		return "An unknown step should be refused."
	return "\n".join(QuestLead.problems(DataManager.get_raw(QuestGuide.TABLE), GameState))
