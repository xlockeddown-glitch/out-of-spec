extends RefCounted
## Quest log pin, DONE rewards, visible scroll bar, and phone HUD pinned line.
## Every test uses temporary user:// files and restores GameState, QuestPin,
## QuestSeen, Controls, and DataManager state before returning.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const PIN_PATH: String = "user://test_quests_pin.cfg"
const SEEN_PATH: String = "user://test_quests_pin_seen.cfg"


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await _frame()


func _pad(index: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	return event


func _key(code: Key, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	return event


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _snapshot() -> Dictionary:
	return {
		"pin_path": QuestPin.path,
		"seen_path": QuestSeen.path,
		"world_seed": GameState.world_seed,
		"quest_state": GameState.quest_state.duplicate(true),
		"player_quest_state": GameState.player_quest_state.duplicate(true),
		"contract_run": GameState.contract_run,
		"elapsed_days": GameClock.elapsed_days,
		"pad_override": Controls.pad_present_override,
		"last_device": Controls.last_device,
	}


func _restore(snap: Dictionary) -> void:
	DirAccess.remove_absolute(PIN_PATH)
	DirAccess.remove_absolute(SEEN_PATH)
	QuestPin.path = snap["pin_path"]
	QuestPin.reset()
	QuestSeen.path = snap["seen_path"]
	QuestSeen.reset()
	GameState.world_seed = int(snap["world_seed"])
	GameState.quest_state = snap["quest_state"]
	GameState.player_quest_state = snap["player_quest_state"]
	GameState.contract_run = int(snap["contract_run"])
	GameClock.elapsed_days = snap["elapsed_days"]
	Controls.pad_present_override = bool(snap["pad_override"])
	Controls.last_device = snap["last_device"]
	Controls.reset_shown()


func _setup_temp_files() -> void:
	DirAccess.remove_absolute(PIN_PATH)
	DirAccess.remove_absolute(SEEN_PATH)
	QuestPin.path = PIN_PATH
	QuestPin.reset()
	QuestSeen.path = SEEN_PATH
	QuestSeen.reset()


func _farm_quest_ids(count: int) -> Array[String]:
	var ids: Array[String] = []
	for quest: Dictionary in QuestEngine.quests():
		if str(quest.get("scope", "")) == "farm" and str(quest.get("kind", "")) in ["story", "lab"]:
			ids.append(str(quest["id"]))
			if ids.size() >= count:
				break
	return ids


func _open_entry(steps_done: Array = [], shown: Dictionary = {}) -> Dictionary:
	return { "accepted": 1, "steps_done": steps_done, "base": {}, "shown": shown, "players": [], "done": -1 }


func _done_entry(steps_done: Array = [], day: int = 3) -> Dictionary:
	return { "accepted": 1, "steps_done": steps_done, "base": {}, "shown": {}, "players": [], "done": day }


func test_quest_pin_lifecycle_per_seed_and_garbage() -> String:
	var snap: Dictionary = _snapshot()
	_setup_temp_files()
	GameState.world_seed = 101
	var events: Array[String] = []
	var cb := func() -> void: events.append(QuestPin.pinned())
	QuestPin.add_listener(cb)

	var problem: String = ""
	if QuestPin.pinned() != "":
		problem = "Fresh file must have no pin, got '%s'." % QuestPin.pinned()
	else:
		QuestPin.pin("quest_a")
		if QuestPin.pinned() != "quest_a":
			problem = "Pin must store quest_a."
		else:
			QuestPin.pin("quest_b")
			if QuestPin.pinned() != "quest_b":
				problem = "Pinning another quest must replace the old pin."
	if problem == "":
		GameState.world_seed = 202
		if QuestPin.pinned() != "":
			problem = "A different farm seed must not inherit another farm's pin."
		else:
			QuestPin.pin("quest_other")
			GameState.world_seed = 101
			if QuestPin.pinned() != "quest_b":
				problem = "Original farm seed must keep its own pin."
	if problem == "":
		QuestPin.toggle("quest_b")
		if QuestPin.pinned() != "":
			problem = "Toggling the already-pinned quest must unpin it."
		else:
			QuestPin.toggle("quest_c")
			if QuestPin.pinned() != "quest_c":
				problem = "Toggling an unpinned quest must pin it."
	if problem == "":
		QuestPin.unpin()
		if QuestPin.pinned() != "":
			problem = "unpin() must clear the pin."
	# Reload from disk into a fresh cache to verify persistence.
	if problem == "":
		QuestPin.pin("quest_persisted")
		QuestPin._file = null
		QuestPin._loaded_from = ""
		if QuestPin.pinned() != "quest_persisted":
			problem = "Pin must persist to disk under QuestPin.path."
	# Non-string ConfigFile values and corrupt file text must read as "".
	if problem == "":
		var bad_cfg := ConfigFile.new()
		bad_cfg.set_value(QuestPin.SECTION, str(GameState.world_seed), 12345)
		bad_cfg.save(PIN_PATH)
		QuestPin._file = null
		QuestPin._loaded_from = ""
		if QuestPin.pinned() != "":
			problem = "Non-string ConfigFile value must read as empty."
	if problem == "":
		var raw := FileAccess.open(PIN_PATH, FileAccess.WRITE)
		raw.store_string("not valid ini [===\n[[[")
		raw.close()
		QuestPin._file = null
		QuestPin._loaded_from = ""
		if QuestPin.pinned() != "":
			problem = "Corrupt config file must read as empty."
	if problem == "" and events.is_empty():
		problem = "QuestPin listener must be notified on pin changes."

	QuestPin.remove_listener(cb)
	_restore(snap)
	return problem


func test_reward_text_formats_all_supported_kinds() -> String:
	var cr_lab: String = QuestLog.reward_text({ "credits": 400, "lab_xp": 900, "phone": "npcs/oirm/done", "unknown_key": 99 })
	if cr_lab != "400 CR, 900 lab XP":
		return "Expected '400 CR, 900 lab XP', got '%s'." % cr_lab
	var skill: String = QuestLog.reward_text({ "xp_earthworks": 150 })
	if skill != "150 Earthworks XP":
		return "Expected '150 Earthworks XP', got '%s'." % skill
	var one_pt: String = QuestLog.reward_text({ "quest_points": 1 })
	if one_pt != "1 quest point":
		return "Expected '1 quest point', got '%s'." % one_pt
	var two_pts: String = QuestLog.reward_text({ "quest_points": 2 })
	if two_pts != "2 quest points":
		return "Expected '2 quest points', got '%s'." % two_pts
	var keepsake: String = QuestLog.reward_text({ "keepsake": "felt_lined_case" })
	if keepsake != QuestEngine.keepsake_name("felt_lined_case") or keepsake == "":
		return "Expected keepsake name, got '%s'." % keepsake
	var extras: String = QuestLog.reward_text({ "one_use": "free_lab_refit", "xp_certificate": 200 })
	if extras != "a one-use token, a certificate":
		return "Expected 'a one-use token, a certificate', got '%s'." % extras
	var empty: String = QuestLog.reward_text({})
	if empty != "":
		return "Expected empty string for {}, got '%s'." % empty
	return ""


func test_quest_log_build_puts_reward_on_done_and_empty_on_open() -> String:
	var quests: Array = [
		{
			"id": "open_q", "kind": "lab", "giver": "lin", "title": "Open Q", "scope": "farm",
			"steps": [{ "id": "s1", "text": "Do s1.", "check": "flag" }],
			"rewards": { "credits": 150, "lab_xp": 300 },
		},
		{
			"id": "done_q", "kind": "lab", "giver": "oirm", "title": "Done Q", "scope": "farm",
			"steps": [{ "id": "s1", "text": "Do s1.", "check": "flag" }],
			"rewards": { "credits": 400, "lab_xp": 900, "phone": "ignored" },
		},
	]
	var farm_state: Dictionary = {
		"open_q": _open_entry(),
		"done_q": _done_entry(["s1"], 4),
	}
	var lists: Dictionary = QuestLog.build(quests, farm_state, {})
	var open_rows: Array = lists[QuestLog.OPEN]
	var done_rows: Array = lists[QuestLog.DONE]
	if open_rows.size() != 1 or done_rows.size() != 1:
		return "Expected 1 open and 1 done row, got %s." % [lists]
	if str(open_rows[0].get("reward", "X")) != "":
		return "Open row must have empty reward, got '%s'." % open_rows[0].get("reward")
	if str(done_rows[0].get("reward", "")) != "400 CR, 900 lab XP":
		return "Done row must have formatted reward, got '%s'." % done_rows[0].get("reward")
	return ""


func _cards(ui: QuestsUI) -> Array[PanelContainer]:
	var out: Array[PanelContainer] = []
	for child: Node in ui._rows.get_children():
		if child is PanelContainer and child.has_meta(&"quest_id"):
			out.append(child as PanelContainer)
	return out


func test_quests_ui_pin_ordering_tag_ui_accept_and_done_rewards() -> String:
	# Drain any background SceneSwitcher transition started by an earlier test so
	# TitleMenu._ready() cannot load mid-test and steal focus from the card.
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	_setup_temp_files()
	var ids: Array[String] = _farm_quest_ids(3)
	if ids.size() < 3:
		_restore(snap)
		return "Need at least 3 farm story/lab quests."
	GameState.world_seed = 333
	GameState.quest_state = {
		ids[0]: _open_entry(),
		ids[1]: _open_entry(),
		ids[2]: _done_entry([], 5),
	}
	GameState.player_quest_state = {}
	QuestPin.pin(ids[1])

	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()

	var problem: String = ""
	var cards: Array[PanelContainer] = _cards(ui)
	if cards.size() != 2:
		problem = "Expected 2 open cards, got %d." % cards.size()
	elif str(cards[0].get_meta(&"quest_id", "")) != ids[1]:
		problem = "Pinned quest %s must be listed first, got %s." % [ids[1], cards[0].get_meta(&"quest_id")]
	elif cards[0].get_node_or_null("VBoxContainer/HBoxContainer/PinTag") == null and cards[0].find_child("PinTag", true, false) == null:
		problem = "Pinned card must contain a PinTag chip."
	elif cards[1].find_child("PinTag", true, false) != null:
		problem = "Unpinned card must not have a PinTag chip."

	# The headed lists: the pinned card is above them, so a heading shows only for the rest.
	if problem == "":
		var kids: Array[Node] = ui._rows.get_children()
		var headings: Array[Node] = kids.filter(func(n: Node) -> bool: return n.name.begins_with("Heading_"))
		var rest_row: Dictionary = {}
		for row: Dictionary in QuestLog.of(GameState, GameState.local_player_id)[QuestLog.OPEN]:
			if row["id"] == ids[0]:
				rest_row = row
		if headings.size() != 1:
			problem = "One quest is left after the pin, so one heading: got %d." % headings.size()
		elif rest_row.is_empty() or (headings[0] as Label).text != QuestLog.SECTION_TITLES[rest_row["kind"]]:
			problem = "The heading says its section's title: '%s'." % (headings[0] as Label).text
		elif (headings[0] as Control).focus_mode != Control.FOCUS_NONE:
			problem = "A heading is not a focus stop."
		elif kids.find(cards[0]) > kids.find(headings[0]):
			problem = "The pinned card is above the first heading."
		elif kids.find(cards[1]) != kids.find(headings[0]) + 1:
			problem = "A card follows its heading."

	# Verify scroll bar is always shown and theme has VScrollBar grabber style.
	if problem == "":
		var scroll := ui.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		if scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_SHOW_ALWAYS:
			problem = "QuestsUI ScrollContainer must show vertical scroll bar always."
		elif not ui.theme.has_stylebox(&"grabber", &"VScrollBar"):
			problem = "ScopeTheme must define VScrollBar grabber style."

	# Verify DONE line includes "  -  <reward>" when the done quest has rewards.
	if problem == "":
		var done_stop: Control = ui.find_child("DoneStop", true, false) as Control
		var done_row: Dictionary = (QuestLog.of(GameState, GameState.local_player_id)[QuestLog.DONE] as Array)[0]
		var expected_done: String = "    " + QuestLog.title_text(done_row) + ("" if str(done_row["reward"]) == "" else "  -  " + str(done_row["reward"]))
		var labels: Array[Node] = done_stop.find_children("*", "Label", true, false)
		var matched: bool = false
		for lbl: Node in labels:
			if (lbl as Label).text == expected_done:
				matched = true
				break
		if not matched:
			problem = "DoneStop must include line '%s'." % expected_done

	# Focus the second card (ids[0]) and press ui_accept -> pins ids[0] and moves it first.
	if problem == "":
		cards[1].grab_focus()
		await _frame()
		await _send(_key(KEY_ENTER))
		await _send(_key(KEY_ENTER, false))
		if QuestPin.pinned() != ids[0]:
			problem = "ui_accept on focused card must toggle pin to %s, got '%s'." % [ids[0], QuestPin.pinned()]
		else:
			cards = _cards(ui)
			if str(cards[0].get_meta(&"quest_id", "")) != ids[0] or cards[0].find_child("PinTag", true, false) == null:
				problem = "Newly pinned quest %s must move first with PinTag." % ids[0]
			elif _root().gui_get_focus_owner() != cards[0]:
				problem = "Focus must stay on the pinned card after rebuild."
			elif ui._rows.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Heading_")).size() != 1:
				problem = "After the rebuild the quest left apart from the pin has its heading."
		# Press pad A (ui_accept) again -> unpins it.
		if problem == "":
			await _send(_pad(JOY_BUTTON_A))
			await _send(_pad(JOY_BUTTON_A, false))
			if QuestPin.pinned() != "":
				problem = "Second ui_accept on pinned card must unpin it."
		# Left-click on a card also pins it.
		if problem == "":
			cards = _cards(ui)
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			cards[0].gui_input.emit(click)
			if QuestPin.pinned() != str(cards[0].get_meta(&"quest_id", "")):
				problem = "Clicking a quest card must pin it."

	# Nothing open: the NONE_OPEN line and no heading.
	if problem == "":
		GameState.quest_state = { ids[2]: _done_entry([], 5) }
		ui._refresh()
		await _frame()
		var texts: Array = ui._rows.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Node) -> String: return (n as Label).text)
		if not QuestsUI.NONE_OPEN in texts:
			problem = "With nothing open the view says so."
		elif not ui._rows.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Heading_")).is_empty() or not _cards(ui).is_empty():
			problem = "With nothing open there is no heading and no card."

	_free(ui)
	_restore(snap)
	return problem


func test_field_phone_hud_shows_pinned_open_quest_and_hides_otherwise() -> String:
	var snap: Dictionary = _snapshot()
	_setup_temp_files()
	var ids: Array[String] = _farm_quest_ids(2)
	if ids.size() < 2:
		_restore(snap)
		return "Need at least 2 farm story/lab quests."
	GameState.world_seed = 444
	GameState.quest_state = { ids[0]: _open_entry() }
	GameState.player_quest_state = {}
	GameClock.elapsed_days = 4.0  # Day 5: on the first days an idea fills an empty step line.

	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	_root().add_child(hud)
	var problem: String = ""
	var label: Label = hud._pinned_label
	if label == null:
		problem = "FieldPhoneHUD must create _pinned_label."
	elif label.visible:
		problem = "HUD pinned line must start hidden when nothing is pinned."

	if problem == "":
		QuestPin.pin(ids[0])
		var open_row: Dictionary = (QuestLog.of(GameState, GameState.local_player_id)[QuestLog.OPEN] as Array)[0]
		var want_text: String = "PINNED: %s - %s" % [open_row["title"], QuestLog.step_text(open_row)]
		if not label.visible or label.text != want_text:
			problem = "HUD pinned line must show '%s', got visible=%s text='%s'." % [want_text, label.visible, label.text]

	# Completing the pinned quest hides the HUD line without auto-unpinning.
	if problem == "":
		GameState.quest_state[ids[0]] = _done_entry([], 4)
		GameState.quests_changed.emit()
		if label.visible:
			problem = "HUD pinned line must hide once the pinned quest is done."
		elif QuestPin.pinned() != ids[0]:
			problem = "HUD must not auto-unpin a completed quest."

	# A quest pinned on another world seed is not shown on this seed.
	if problem == "":
		GameState.quest_state[ids[0]] = _open_entry()
		GameState.quests_changed.emit()
		if not label.visible:
			problem = "HUD pinned line must show again when quest is open."
		else:
			GameState.world_seed = 555
			GameState.quests_changed.emit()
			if label.visible:
				problem = "HUD pinned line must hide when switched to another farm seed."

	# With nothing pinned, an opening quest is there as the next one, not as a pin.
	if problem == "":
		var job: int = GameState.tractor_job
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		QuestPin.reset()
		GameState.quest_state = { "read_the_probe": _open_entry() }
		GameState.quests_changed.emit()
		if not label.visible or not label.text.begins_with("NEXT: Read the Probe - "):
			problem = "The phone must show the next opening quest, got visible=%s text='%s'." % [label.visible, label.text]
		GameState.tractor_job = job

	_free(hud)
	_restore(snap)
	return problem
