extends RefCounted

const ID: String = "soup_for_two"
var root: Window
var page: SideCardUI
var sent: Array = []

func _card(row: Dictionary) -> Dictionary:
	var card: Dictionary = {"title": "Soup", "lines": ["Add the readings."]}
	if row.found:
		card.readings = [{"name": "Depth", "value": 6, "unit": "meters"}]
	if row.stage == "pick":
		card.choices = {"pea": "Pea", "bean": "Bean"}
	elif row.stage == "many":
		card.choices = {}
		for i: int in 9:
			card.choices[str(i)] = "Choice " + str(i)
	elif row.stage == "ask":
		card.unit = "meters"
	return card

func _request(action: StringName, args: Array) -> Dictionary:
	sent.append([action, args])
	await root.get_tree().process_frame
	GameState.side_state[ID].stage = "pick" if action == &"side_answer" else "done"
	GameState.side_changed.emit()
	return {"ok": true, "line": "Done."}

func _press(key: Key, pad: int = -1) -> void:
	for down: bool in [true, false]:
		var event: InputEvent
		if pad >= 0:
			var button := InputEventJoypadButton.new()
			button.button_index = pad as JoyButton
			button.pressed = down
			event = button
		else:
			var typed := InputEventKey.new()
			typed.keycode = key
			typed.physical_keycode = key
			typed.unicode = key if key < 128 else 0
			typed.pressed = down
			event = typed
		root.push_input(event, true)

func _exercise(pad: bool) -> String:
	var go: int = JOY_BUTTON_DPAD_DOWN if pad else -1
	var accept: int = JOY_BUTTON_A if pad else -1
	await root.get_tree().process_frame
	_press(KEY_DOWN, go)
	if pad:
		for i: int in 6:
			_press(KEY_DOWN, go)
		_press(KEY_ENTER, accept)
	else:
		_press(KEY_X)
		_press(KEY_ENTER)
		if not sent.is_empty() or page._shell.note.text != SideCase.words("number"):
			return "Sent a non-number or gave no reason."
		_press(KEY_BACKSPACE)
		_press(KEY_6)
	GameState.side_state[ID].found = 1
	GameState.side_changed.emit()
	if page._number.text != "6" or page._lines.get_child_count() != 2 or not page._lines.get_child(1).text.contains("6 meters"):
		return "Lost input or missed a friend's reading. Field contains '%s'." % page._number.text
	if pad:
		for i: int in 8:
			_press(KEY_DOWN, go)
	_press(KEY_ENTER, accept)
	_press(KEY_ENTER, accept)
	for i: int in 3:
		await root.get_tree().process_frame
	if sent != [[&"side_answer", [ID, 6.0, "ask"]]] or root.gui_get_focus_owner() != page._close:
		return "Expected one answer and focus on Close. Got %s." % [sent]
	_press(KEY_DOWN, go)
	_press(KEY_ENTER, accept)
	for i: int in 3:
		await root.get_tree().process_frame
	if sent.size() != 1:
		return "A press right after the page changed was sent."
	page._hold_until = 0
	_press(KEY_ENTER, accept)
	for i: int in 3:
		await root.get_tree().process_frame
	if sent.size() != 2 or sent.back() != [&"side_choose", [ID, "pea", "pick"]] or root.gui_get_focus_owner() != page._close:
		return "Choice or focus failed."
	GameState.side_state[ID].stage = "many"
	GameState.side_changed.emit()
	for i: int in 4:
		await root.get_tree().process_frame
	for i: int in 9:
		_press(KEY_DOWN, go)
	for i: int in 5:
		await root.get_tree().process_frame
	if root.gui_get_focus_owner() != page._stops.back() or not root.get_visible_rect().encloses(page._shell.panel.get_global_rect()):
		return "The ninth choice or page is out of reach."
	if not page._scroll.get_global_rect().encloses(page._stops.back().get_global_rect()):
		return "The focused choice is clipped."
	GameState.side_state[ID].stage = "done"
	GameState.side_changed.emit()
	return "" if root.gui_get_focus_owner() == page._close else "A friend's choice stranded focus."

func _push(axis: JoyAxis, values: Array) -> void:
	for value: float in values:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = value
		root.push_input(motion, true)

func _click(button: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = down
		root.push_input(event, true)

func _stick() -> String:
	GameState.side_state[ID].stage = "many"
	GameState.side_changed.emit()
	for i: int in 3:
		await root.get_tree().process_frame
	var at := func() -> int: return page._stops.find(root.gui_get_focus_owner())
	_push(JOY_AXIS_LEFT_Y, [0.4, 0.7, 0.8, 0.9, 1.0, 1.0, 0.9, 0.7, 0.5])
	if at.call() != 1:
		return "One push of the stick went to stop %d." % at.call()
	_push(JOY_AXIS_LEFT_Y, [0.8, 1.0])
	if at.call() != 1:
		return "A stick that never came back counted twice."
	_push(JOY_AXIS_LEFT_Y, [0.1, 0.7, 1.0])
	if at.call() != 2:
		return "A second push did not count."
	_push(JOY_AXIS_LEFT_Y, [-0.7, -1.0, 0.0])
	return "" if at.call() == 1 else "Pushing the other way did not go back."

func _mouse() -> String:
	GameState.side_state[ID].stage = "pick"
	GameState.side_changed.emit()
	for i: int in 3:
		await root.get_tree().process_frame
	_click(page._stops[2])
	for i: int in 3:
		await root.get_tree().process_frame
	if not sent.is_empty():
		return "A click right after the page changed was sent."
	page._hold_until = 0
	_click(page._stops[2])
	_click(page._stops[2])
	for i: int in 3:
		await root.get_tree().process_frame
	return "" if sent == [[&"side_choose", [ID, "bean", "pick"]]] else "Expected one choice from the mouse. Got %s." % [sent]

func _run(body: Callable) -> String:
	root = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [root.size, root.content_scale_size, root.content_scale_aspect, root.content_scale_factor,
		FarmCommands.guest, FarmCommands.remote, GameState.side_state, Controls.last_device]
	root.size = Vector2i(1280, 800)
	GameSettings.fill(root)
	root.content_scale_factor = 1.25
	FarmCommands.guest = true
	FarmCommands.remote = _request
	GameState.side_state = SideCase.clean()
	GameState.side_state[ID].stage = "ask"
	page = SideCardUI.new()
	page.quest = ID
	page.describe = _card
	root.add_child(page)
	sent.clear()
	var result: Variant = await body.call()
	if is_instance_valid(page):
		page.free()
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	root.content_scale_factor = held[3]
	FarmCommands.guest = held[4]
	FarmCommands.remote = held[5]
	GameState.side_state = held[6]
	Controls.last_device = held[7]
	return result if result is String else "Card stopped early."

func test_reload_with_the_same_question() -> String:
	return await _run(func() -> String:
		FarmCommands.guest = false
		page._number.text = "42"
		page._shell.note.text = "Old hint"
		GameState.farm_loaded.emit()
		if page._number.text != "" or page._shell.note.text != "":
			return "An unchanged question kept the old draft or hint."
		return "")

func test_keyboard() -> String:
	return await _run(_exercise.bind(false))

func test_pad() -> String:
	return await _run(_exercise.bind(true))

func test_one_push_of_the_stick_is_one_step() -> String:
	return await _run(_stick)

func test_mouse() -> String:
	return await _run(_mouse)

# Slice 765 review: news on the open page keeps the focus and the scroll, and the notice follows the world.
var _crowd: int = 3
var _notice: String = ""

func _long(_row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	for i: int in 60: lines.append("Line %d of a long page." % i)
	var card: Dictionary = {"title": "Long", "lines": lines, "again": "Read again", "action": &"side_step", "choices": {}}
	for i: int in _crowd: card.choices[str(i)] = "Pick " + str(i)
	if _notice != "": card.notice = _notice
	return card

func test_background_news_keeps_focus_and_scroll() -> String:
	return await _run(func() -> String:
		page.describe = _long
		_crowd = 3
		_notice = ""
		GameState.side_state[ID].stage = "pick"
		GameState.side_changed.emit()
		await root.get_tree().process_frame
		# Hold a choice that survives the news, so a refocus to "Read again" shows.
		var pick: Button = page._actions.get_child(0)
		if pick.text != "Pick 0": return "No first choice."
		pick.grab_focus()
		page._scroll.scroll_vertical = 120
		await root.get_tree().process_frame
		var held: int = page._scroll.scroll_vertical
		if held == 0: return "The page does not scroll."
		_crowd = 2
		GameState.side_changed.emit()
		for i: int in 3: await root.get_tree().process_frame
		if page._actions.get_child_count() != 2: return "The page did not change."
		var now := root.gui_get_focus_owner() as Button
		if now == null or now.text != "Pick 0": return "News moved the focus."
		if page._scroll.scroll_vertical != held: return "News moved the scroll."
		_notice = "Take up the stone inside the string."
		GameState.stone_changed.emit()
		if page._shell.note.text != _notice: return "No notice."
		_notice = ""
		GameState.stone_changed.emit()
		if page._shell.note.text != "": return "The notice stayed after the stone was gone."
		# A rover leaving sends no signal, so the card looks again by itself.
		_notice = "Drive the rover clear of the string."
		GameState.stone_changed.emit()
		if page._shell.note.text != _notice: return "No rover notice."
		var focus_before: Control = root.gui_get_focus_owner()
		var scroll_before: int = page._scroll.scroll_vertical
		_notice = ""
		await root.get_tree().create_timer(0.8).timeout
		if page._shell.note.text != "": return "The rover notice stayed after the rover moved."
		if root.gui_get_focus_owner() != focus_before: return "The check moved the focus."
		if page._scroll.scroll_vertical != scroll_before: return "The check moved the scroll."
		return "")

## The far-out side quests say so before an answer can cost an hour.
func test_questions_warn_about_the_hour() -> String:
	var farm := preload("res://scripts/autoload/GameState.gd").new()
	farm._set_up_farm(77)
	var asked := 0
	var quests := [SorryBoltQuest.ID, WhichWinterQuest.ID, GeraldQuest.ID, WarmerQuest.ID, IceEchoQuest.ID, PeaLampQuest.ID,
		SpeedingQuest.ID, SilverBowlQuest.ID, TankQuest.ID, RulerQuest.ID, BrickRowQuest.ID, PictureWallQuest.ID, BeetleQuest.ID, UmbrellaQuest.ID, WasherQuest.ID, ButtonQuest.ID]
	var why := ""
	for id: String in quests:
		var rule := SideCase.rules(id)
		for stage: String in rule.stages():
			var row: Dictionary = SideCase.EMPTY.duplicate(true)
			row.stage = stage
			row.found = SideCase.MAX_FOUND
			row.pick = rule.PICKS.front()
			var card: Dictionary = rule.get_script().card(row, true) if id == IceEchoQuest.ID else rule.get_script().card(row)
			if card.has("unit") or card.get("action") == &"side_answer":
				asked += 1
				if not card.get("cost", false):
					why = "%s asks at %s without the warning." % [id, stage]
	farm.free()
	return why if why != "" or asked >= quests.size() else "Only %d questions found." % asked


## Every page that asks something shows the warning, whether or not its quest says so itself.
func test_older_questions_warn_about_the_hour() -> String:
	var held: Dictionary = GameState.side_state.duplicate(true)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var why := ""
	for at: Array in [[PatchQuests.ID, "summed", PatchQuests.card], [PeasQuest.ID, "sprouted", PeasQuest.card],
			[WrongStoneQuest.ID, "read", WrongStoneQuest.card], [DipstickQuest.ID, "marked", DipstickQuest.card],
			[SupperQuest.ID, "packed", SupperQuest.card], [PimMapQuest.ID, "found", Callable()]]:
		GameState.side_state[at[0]].stage = at[1]
		if at[2].is_null():
			PimMapUI.show_page(root, 0)
		else:
			SideCardUI.open_for(root, at[0], at[2])
		var page := root.get_child(-1) as SideCardUI
		if page == null:
			why = "%s did not open." % at[0]
			break
		if not page._shell.title.text.contains(PlayerText.glue(SideCase.words("cost"))):
			why = "%s asks without the warning." % at[0]
		page.free()
	GameState.side_state = held
	return why


## A page with nothing to answer must not talk about a wrong answer.
func test_pages_without_a_question_do_not_warn() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate(true)
	var asked := 0
	for stage: String in GoatPrint.STAGES:
		row.stage = stage
		for station: int in 7:
			var card: Dictionary = GoatPrint.card(row, station)
			var asks: bool = card.action == &"side_answer" and not card.choices.is_empty()
			asked += int(asks)
			if SideCase.titled(card.title, card).contains(PlayerText.glue(SideCase.words("cost"))) != asks:
				return "The goat's page %d at %s has the wrong title." % [station, stage]
	return "" if asked > 0 and asked < GoatPrint.STAGES.size() * 7 else "The goat asked %d times." % asked


## Someone who stands in front of you is not on the radio, in the page or in the reply.
func test_a_person_met_in_person_is_not_on_the_radio() -> String:
	var held: Dictionary = GameState.side_state.duplicate(true)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var why := ""
	GameState.side_state[WarmerQuest.ID].stage = "hours"
	for home: bool in [true, false]:
		SideCardUI.open_for(root, WarmerQuest.ID, func(row: Dictionary) -> Dictionary: return WarmerQuest.card(row, home))
		var page := root.get_child(-1) as SideCardUI
		var text: String = " ".join(page.find_children("*", "Label", true, false).map(func(label: Node) -> String: return label.text))
		if text.contains("(radio)") == home or not text.contains("FIZZ"):
			why = "Fizz %s: %s" % ["at his stand" if home else "at the rail", text.left(200)]
		page.free()
	GameState.side_state = held
	return why


func test_a_tinted_line_does_not_look_like_a_key() -> String:
	return await _run(func() -> String:
		var tags: int = 0
		for label: Node in page.find_children("*", "Label", true, false):
			if not (label as Label).has_theme_stylebox_override(&"normal"):
				continue
			var tag := (label as Label).get_theme_stylebox(&"normal") as StyleBoxFlat
			tags += 1
			if tag.border_width_top + tag.border_width_right + tag.border_width_bottom > 0:
				return "'%s' has an edge all round it, like a key." % (label as Label).text
		return "" if tags > 0 else "No line of the card is tinted.")

func test_a_new_day_clears_what_was_said_about_the_old_tapes() -> String:
	return await _run(func() -> String:
		page.free()
		var day := GameClock.elapsed_days
		GameState.side_state[IceTapeTrialQuest.ID].merge({"stage": "kept", "by": GameState.local_player_id}, true)
		SideCardUI.open_for(root, IceTapeTrialQuest.ID, IceTapeTrialQuest.card)
		page = root.get_child(-1) as SideCardUI
		await root.get_tree().process_frame
		page._shell.note.text = IceTapeTrialQuest.line("daily_right")
		GameClock.guest_time_shown.emit()
		var same_day: String = page._shell.note.text
		GameClock.elapsed_days += 1.0
		GameClock.guest_time_shown.emit()
		var next_day: String = page._shell.note.text
		GameClock.elapsed_days = day
		return "" if same_day != "" and next_day == "" else "A guest's page still talks about yesterday's tapes.")

func test_the_score_page_names_the_sheets_for_everyone_present() -> String:
	return await _run(func() -> String:
		var players := CoopSession.players.duplicate()
		var me := GameState.local_player_id
		# Nine answers on the second sheet, four of them right, and none yet on the first.
		var row := {"stage": "listen", "found": 0, "pick": 0, "value": 94.0 * IceTapeTrialQuest.SHEET,
			"wait_until": 1.0, "by": "starter"}
		CoopSession.players.assign(["starter", me])
		var pair: Array = IceTapeTrialQuest.card(row).lines
		CoopSession.players.assign(["starter", me, "third"])
		var trio: Array = IceTapeTrialQuest.card(row).lines
		CoopSession.players.assign([])
		row.merge({"value": 94.0, "by": me}, true)
		var alone: Array = IceTapeTrialQuest.card(row).lines
		CoopSession.players.assign(players)
		var wait := IceTapeTrialQuest.line("compare")
		var score := {"score": SP811.integer(4)}
		if IceTapeTrialQuest.line("yours", score) not in pair or wait not in pair:
			return "Two players do not see their own score and the wait."
		if IceTapeTrialQuest.line("shared", score) not in trio:
			return "A shared sheet is called one player's own."
		return "" if wait not in alone else "Someone alone is told about a partner.")

func test_the_tunnel_station_pages_fit_and_keep_their_feedback() -> String:
	return await _run(func() -> String:
		page.free()
		var check := preload("res://tests/test_which_winter.gd").new()
		var cards := {BaitSiphonQuest.ID: ["set", 16, 0.0], LiftCrackQuest.ID: ["align", 0, 3.0],
			IceTapeTrialQuest.ID: ["listen", 0, 0.0]}
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			root.content_scale_size = GameSettings.units_for(size)
			for id: String in cards:
				var setup: Array = cards[id]
				var row: Dictionary = GameState.side_state[id]
				row.merge({"stage": setup[0], "found": setup[1], "value": setup[2], "by": GameState.local_player_id,
					"wait_until": float(GameClock.get_day_index())}, true)
				SideCardUI.open_for(root, id, SideCase.RULES[id].card)
				page = root.get_child(-1) as SideCardUI
				if page == null:
					return "No card for " + id
				for i: int in 4:
					await root.get_tree().process_frame
				page._shell.note.text = LiftCrackQuest.line("wrong_tick")
				GameState.side_changed.emit()
				if page._shell.note.text != LiftCrackQuest.line("wrong_tick"):
					return "Other news wiped the station's feedback."
				var issue: String = await check._fits(page, false)
				if issue != "":
					return "%s at %s: %s" % [id, size, issue]
				page.free()
		return "")
