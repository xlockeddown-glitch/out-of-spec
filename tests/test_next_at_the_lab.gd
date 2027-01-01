extends RefCounted
## Slice 1141: the lab card names the next lab level that opens something and the XP left, and the
## phone's NEXT line keeps a WHAT NOW? idea after day 4 when no quest leads.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const Now: GDScript = preload("res://tests/test_what_now.gd")
const Phone: GDScript = preload("res://tests/test_phone_keys.gd")
const Text: GDScript = preload("res://tests/test_text_size.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "guest_1141"
const SECRET: Array[String] = ["relay_dish", "intrinsic_silk_contract", "larder", "halfway_plaque", "gold_border"]


func _bare(level: int) -> Node:
	var farm: Node = GameStateScript.new()
	farm.lab_xp = farm.xp_for_level(level)
	return farm


func test_the_next_level_that_opens_something() -> String:
	var problem: String = ""
	for at: Array in [[8, "the job board and the deep Lava Tubes at level 10."], [21, "the deep Colony Mine at level 24."],
			[31, "a second robot, the second OIRM contract and more at level 35."], [47, "something new at level 48."], [98, "something new at level 99."]]:
		var farm: Node = _bare(at[0])
		farm.lab_xp += 1
		var level: int = int(str(at[1]).get_slice("level ", 1))
		var said: String = farm.lab_next_text()
		if said != "Next at the lab: %s %s XP to go. A clean audit gives 250 XP." % [at[1], SP811.integer(farm.xp_for_level(level) - farm.lab_xp)]:
			problem = "Lab level %d says '%s'." % [at[0], said]
		farm.free()
	var top: Node = _bare(99)
	if top.lab_next_text() != "" or top.lab_card_text() != "level 99":
		problem = "Nothing is left at the top level: '%s'" % top.lab_card_text()
	top.free()
	return problem


func test_every_row_says_what_it_opens() -> String:
	for row: Dictionary in DataManager.get_records(&"skills", "lab_gates"):
		var warns: bool = "warning" in str(row.opens)
		if warns == row.has("next"):
			return "%s should %s`next`." % [row.id, "have no " if warns else "have "]
		if (row.id in SECRET) != (row.get("next") == "something new"):
			return "%s: a secret says 'something new' and nothing else does." % row.id
	return ""


func test_a_kept_gate_and_a_bigger_lab_count() -> String:
	var farm: Node = _bare(21)
	farm.lab_gates_kept.assign(["mine_deep"])
	var said: String = farm.lab_next_text()
	farm.free()
	return "" if said.begins_with("Next at the lab: your first robot at level 25.") else "A gate the farm kept is open already: '%s'" % said


func test_an_old_save_and_a_guest_read_the_same() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot().duplicate(true)
		GameState.new_farm()
		GameState.lab_xp = GameState.xp_for_level(21)
		var said: String = GameState.lab_next_text()
		var old: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
		GameState.new_farm()
		SaveGame.restore(old)
		var loaded: String = GameState.lab_next_text()
		FarmCommands.guest = true
		GameState.local_player_id = GUEST
		var guest: String = GameState.lab_next_text()
		FarmCommands.guest = false
		GameState.local_player_id = HOST
		SaveGame.restore(saved)
		return "" if said != "" and loaded == said and guest == said else "Saved '%s', loaded '%s', guest '%s'" % [said, loaded, guest])


func test_the_card_shows_it_at_every_text_size() -> String:
	for factor: float in GameSettings.TEXT_SIZES:
		var issue: String = await Text.new()._at(factor, func() -> String:
			return await Now.new()._farm_phone(func(keys: Phone, hud: FieldPhoneHUD) -> String:
				GameState.lab_xp = GameState.xp_for_level(31)
				hud.set_page(FieldPhoneHUD.Page.TASKS, false)
				hud.set_credibility(GameState.credibility_text(), GameState.contract_phone_text(), GameState.lab_card_text())
				await keys._wait(4)
				var label: Label = hud._credibility_label
				if not "Next at the lab: a second robot" in label.text.replace("\u00a0", " ") or not label.is_visible_in_tree():
					return "The lab card does not say what is next: '%s'" % label.text
				return "" if label.get_visible_line_count() == label.get_line_count() and label.size.x <= hud._credibility_card.size.x else "The line is cut off."))
		if issue != "":
			return "%s: %s" % [factor, issue]
	return ""


func test_the_phone_names_an_idea_after_day_four() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		for who: String in [HOST, GUEST]:
			GameState.local_player_id = who
			GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9)
			hud._process(2.0)
			hud._process(2.0)
			if hud._led.is_empty() or not hud._pinned_label.visible or not hud._pinned_label.text.begins_with("NEXT"):
				return "%s: on day 20 with no quest open the top idea should lead: %s" % [who, hud._active_target()]
		if FirstDays.is_new(GameState, HOST):
			return "Day 20 is not one of the farm's first days."
		GameState.local_player_id = HOST
		GameSettings.set_show_the_way(false)
		hud._process(2.0)
		hud._process(2.0)
		return "" if hud._led.is_empty() and not hud._pinned_label.visible else "Show the way off should hide it.")


func test_the_ideas_rest_while_a_quest_leads() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9)
		hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		hud._process(2.0)
		if hud._led.is_empty():
			return "An idea should lead before there is a quest."
		GameState.quest_state = {"something_orange": Guide.new()._entry()}
		GameState.quests_changed.emit()
		for i: int in 3:
			hud._process(2.0)
		if hud._active_target().source != "quest" or hud._idea_may_lead():
			return "The quest should lead: %s" % hud._active_target()
		hud._idea_wait = 0.5
		hud._process(0.4)
		if hud._idea_wait != 0.5:
			return "The ideas were counted down while a quest leads."
		GameState.quest_state = {}
		GameState.quests_changed.emit()
		hud._process(1.1)
		hud._process(0.1)
		hud._process(1.1)
		return "" if hud._active_target().source == "early" else "With the quest gone an idea should lead: %s" % hud._active_target())


func test_an_idea_refresh_waits_a_second() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9)
		hud._process(2.0)
		if hud._idea_wait != 1.0:
			return "The next refresh should be a second away, not %s." % hud._idea_wait
		hud._process(0.9)
		return "" if is_equal_approx(hud._idea_wait, 0.1) else "The ideas were refreshed again within the second.")
