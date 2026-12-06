extends RefCounted
## Quest log UI tests (slice 171): empty build, tracking/untracking (single pin
## and personal quests), signal-driven refresh on completion, and phone log order.
## Every test uses temporary user:// files and restores all global state before
## returning.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const PIN_PATH: String = "user://test_quest_log_ui_pin.cfg"
const SEEN_PATH: String = "user://test_quest_log_ui_seen.cfg"
const HOST: String = "player_1"
const GUEST: String = "player_2"
const CELL: Vector3i = Vector3i(3, 0, 3)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await _frame()


## The ui_accept action (not a raw key), so a remapped key still counts.
func _accept(pressed: bool = true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = pressed
	return event


## Closes a QuestsUI before freeing it, on every exit path (close() restores focus).
func _close_free(ui: QuestsUI) -> void:
	ui.close()
	_free(ui)


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _snapshot() -> Dictionary:
	var table: Dictionary = DataManager._records[&"quests"]
	return {
		"pin_path": QuestPin.path,
		"seen_path": QuestSeen.path,
		"world_seed": GameState.world_seed,
		"local_player_id": GameState.local_player_id,
		"quest_state": GameState.quest_state.duplicate(true),
		"player_quest_state": GameState.player_quest_state.duplicate(true),
		"quest_points": GameState.quest_points.duplicate(true),
		"phone_log": GameState.phone_log.duplicate(),
		"credits": GameState.credits,
		"lab_xp": GameState.lab_xp,
		"lab_gates_kept": GameState.lab_gates_kept.duplicate(),
		"action_counts": GameState.action_counts.duplicate(true),
		"tilled_cells": GameState.tilled_cells.duplicate(true),
		"xp_certificates": GameState.xp_certificates.duplicate(true),
		"xp_certificates_spent": GameState.xp_certificates_spent.duplicate(true),
		"one_use_held": GameState.one_use_held.duplicate(true),
		"contract_run": GameState.contract_run,
		"elapsed_days": GameClock.elapsed_days,
		"players": CoopSession.players.duplicate(),
		"guest": FarmCommands.guest,
		"pad_override": Controls.pad_present_override,
		"last_device": Controls.last_device,
		"quests_data": table["quests"],
	}


func _restore(snap: Dictionary) -> void:
	# reset() only drops the in-memory cache (it writes nothing), so pointing the
	# paths back at the real files and resetting cannot touch the user's real data.
	DirAccess.remove_absolute(PIN_PATH)
	DirAccess.remove_absolute(SEEN_PATH)
	QuestPin.path = snap["pin_path"]
	QuestPin.reset()
	QuestSeen.path = snap["seen_path"]
	QuestSeen.reset()
	DataManager._records[&"quests"]["quests"] = snap["quests_data"]
	GameState.world_seed = int(snap["world_seed"])
	GameState.local_player_id = str(snap["local_player_id"])
	GameState.quest_state = snap["quest_state"]
	GameState.player_quest_state = snap["player_quest_state"]
	GameState.quest_points = snap["quest_points"]
	GameState.phone_log = snap["phone_log"]
	GameState.credits = int(snap["credits"])
	GameState.lab_xp = int(snap["lab_xp"])
	GameState.lab_gates_kept.assign(snap["lab_gates_kept"])
	GameState.action_counts = snap["action_counts"]
	GameState.tilled_cells = snap["tilled_cells"]
	GameState.xp_certificates = snap["xp_certificates"]
	GameState.xp_certificates_spent = snap["xp_certificates_spent"]
	GameState.one_use_held = snap["one_use_held"]
	GameState.contract_run = int(snap["contract_run"])
	GameClock.elapsed_days = float(snap["elapsed_days"])
	CoopSession.players.assign(snap["players"])
	FarmCommands.guest = bool(snap["guest"])
	Controls.pad_present_override = bool(snap["pad_override"])
	Controls.last_device = snap["last_device"]
	Controls.reset_shown()


## `replace_table` installs exactly `fixtures` as the quests table, even when empty.
func _setup_clean_farm(fixtures: Array = [], replace_table: bool = true) -> void:
	DirAccess.remove_absolute(PIN_PATH)
	DirAccess.remove_absolute(SEEN_PATH)
	QuestPin.path = PIN_PATH
	QuestPin.reset()
	QuestSeen.path = SEEN_PATH
	QuestSeen.reset()
	GameState.world_seed = 818
	GameState.local_player_id = HOST
	GameState.quest_state = {}
	GameState.player_quest_state = {}
	GameState.quest_points = {}
	GameState.phone_log = []
	GameState.credits = 0
	GameState.lab_xp = 0
	GameState.lab_gates_kept = GameState.all_lab_gate_ids().duplicate()
	GameState.action_counts = {}
	GameState.tilled_cells = {}
	GameState.xp_certificates = {}
	GameState.xp_certificates_spent = {}
	GameState.one_use_held = {}
	GameState.contract_run = 0
	GameClock.elapsed_days = 0.0
	CoopSession.players.clear()
	FarmCommands.guest = false
	if replace_table:
		var mine: Dictionary = {}
		for quest: Dictionary in fixtures:
			mine[StringName(str(quest["id"]))] = quest
		DataManager._records[&"quests"]["quests"] = mine


func _quest(id: String, kind: String, scope: String, steps: Array, rewards: Dictionary = {}, giver: String = "lin") -> Dictionary:
	return {
		"id": id,
		"kind": kind,
		"giver": giver,
		"title": "Title " + id,
		"scope": scope,
		"gates": {},
		"offer": { "when": "always" },
		"steps": steps,
		"rewards": rewards,
	}


func _till_step(id: String, at_least: int) -> Dictionary:
	return { "id": id, "text": "Till %d." % at_least, "check": "counter", "counter": "till", "at_least": at_least }


func _cards(ui: QuestsUI) -> Array[PanelContainer]:
	var out: Array[PanelContainer] = []
	for child: Node in ui._rows.get_children():
		if child is PanelContainer and child.has_meta(&"quest_id"):
			out.append(child as PanelContainer)
	return out


func _card_of(ui: QuestsUI, quest_id: String) -> PanelContainer:
	for card: PanelContainer in _cards(ui):
		if str(card.get_meta(&"quest_id", "")) == quest_id:
			return card
	return null


func _label_texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)


func _count_containing(lines: Array, needle: String) -> int:
	var n: int = 0
	for line: Variant in lines:
		if str(line).contains(needle):
			n += 1
	return n


func _pinned_cards(ui: QuestsUI) -> Array[PanelContainer]:
	var out: Array[PanelContainer] = []
	for card: PanelContainer in _cards(ui):
		if card.find_child("PinTag", true, false) != null:
			out.append(card)
	return out


func test_quests_ui_builds_empty_with_no_quests() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	_setup_clean_farm([], true)
	if not QuestEngine.quests().is_empty():
		_restore(snap)
		return "The quests table must really be empty for this test."

	var ui := QuestsUI.new()
	_root().add_child(ui)
	var problem: String = ""
	if ui.visible:
		problem = "QuestsUI must start hidden."
	else:
		ui.open()
		await _frame()
		var texts: Array = ui._rows.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Node) -> String: return (n as Label).text)
		var headings: Array = ui._rows.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Heading_"))
		if not ui.visible:
			problem = "open() must show QuestsUI."
		elif not QuestsUI.NONE_OPEN in texts:
			problem = "Empty QuestsUI must show NONE_OPEN text, got %s." % [texts]
		elif not _cards(ui).is_empty() or not headings.is_empty():
			problem = "Empty QuestsUI must have no cards or section headings."
		elif ui.find_child("DoneStop", true, false) != null:
			problem = "Empty QuestsUI must have no DoneStop."
		else:
			ui.close()
			if ui.visible:
				problem = "close() must hide QuestsUI."

	_close_free(ui)
	_restore(snap)
	return problem


func test_tracking_enforces_single_pin_and_supports_personal_quests() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var farm_q: Dictionary = _quest("farm_q", "story", "farm", [_till_step("t1", 3)])
	var own_q: Dictionary = _quest("own_q", "personal", "player", [_till_step("t2", 2)], {}, "orin")
	_setup_clean_farm([farm_q, own_q])
	GameState.update_quests()

	var ui := QuestsUI.new()
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	_root().add_child(ui)
	_root().add_child(hud)
	ui.open()
	await _frame()

	var problem: String = ""
	var cards: Array[PanelContainer] = _cards(ui)
	# Positive control for test 1's "no headings" claim: Heading_* nodes exist here.
	if cards.size() != 2 or _card_of(ui, "farm_q") == null or _card_of(ui, "own_q") == null:
		problem = "Expected 2 open cards (farm_q, own_q), got %d." % cards.size()
	elif ui._rows.find_children("Heading_*", "Label", false, false).is_empty():
		problem = "Open cards must come under at least one Heading_* label."
	elif not _pinned_cards(ui).is_empty() or hud._pinned_label.visible:
		problem = "Nothing is pinned initially, so no PinTag and hidden HUD label."

	# Track farm_q via ui_accept on its card.
	if problem == "":
		_card_of(ui, "farm_q").grab_focus()
		await _frame()
		await _send(_accept())
		await _send(_accept(false))
		var pinned: Array[PanelContainer] = _pinned_cards(ui)
		if QuestPin.pinned() != "farm_q" or pinned.size() != 1 or str(pinned[0].get_meta(&"quest_id", "")) != "farm_q":
			problem = "Pinning farm_q must leave exactly one PinTag on farm_q."
		elif not hud._pinned_label.visible or not hud._pinned_label.text.contains("Title farm_q"):
			problem = "HUD must show tracked farm_q, got '%s'." % hud._pinned_label.text

	# Track own_q (personal quest) while UI is open -> replaces farm_q; only one PinTag.
	if problem == "":
		cards = _cards(ui)
		var own_card: PanelContainer = null
		for c: PanelContainer in cards:
			if str(c.get_meta(&"quest_id", "")) == "own_q":
				own_card = c
				break
		if own_card == null:
			problem = "Personal quest card own_q missing."
		else:
			own_card.grab_focus()
			await _frame()
			await _send(_accept())
			await _send(_accept(false))
			var pinned: Array[PanelContainer] = _pinned_cards(ui)
			if QuestPin.pinned() != "own_q" or pinned.size() != 1 or str(pinned[0].get_meta(&"quest_id", "")) != "own_q":
				problem = "Tracking a second quest must replace the first so only one is tracked."
			elif not hud._pinned_label.visible or not hud._pinned_label.text.contains("Title own_q"):
				problem = "HUD must show tracked personal quest own_q, got '%s'." % hud._pinned_label.text

	# Untrack own_q -> no PinTag, HUD label hides.
	if problem == "":
		var tracked_card: PanelContainer = _card_of(ui, "own_q")
		if tracked_card == null:
			problem = "Tracked card own_q missing before untracking."
		else:
			tracked_card.grab_focus()
			await _frame()
			await _send(_accept())
			await _send(_accept(false))
		if problem == "" and (QuestPin.pinned() != "" or not _pinned_cards(ui).is_empty() or hud._pinned_label.visible):
			problem = "Untracking must clear PinTag and hide HUD pinned label."

	_free(hud)
	_close_free(ui)
	_restore(snap)
	return problem


func test_quests_ui_refreshes_when_quest_finishes() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var q1: Dictionary = _quest("finish_q", "lab", "farm", [_till_step("t1", 1)], { "credits": 50 })
	_setup_clean_farm([q1])
	GameState.update_quests()
	QuestPin.pin("finish_q")

	var ui := QuestsUI.new()
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	_root().add_child(ui)
	_root().add_child(hud)
	ui.open()
	await _frame()

	var problem: String = ""
	if _cards(ui).size() != 1 or str(_cards(ui)[0].get_meta(&"quest_id", "")) != "finish_q":
		problem = "finish_q must be in the open list before completion."
	elif not hud._pinned_label.visible:
		problem = "HUD must show pinned finish_q before completion."
	elif ui.find_child("DoneStop", true, false) != null:
		problem = "DoneStop must be absent before completion."

	if problem == "":
		# Complete the quest via GameState so quests_changed drives the UI refresh.
		if not GameState.till(CELL, HOST):
			problem = "till(CELL) must succeed on a clean farm."
		GameState.update_quests()
		await _frame()
		var texts: Array = ui._rows.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Node) -> String: return (n as Label).text)
		var done_stop: Control = ui.find_child("DoneStop", true, false) as Control
		if problem != "":
			pass
		elif not _cards(ui).is_empty():
			problem = "Completed quest must leave the active card list, got %d cards." % _cards(ui).size()
		elif not QuestsUI.NONE_OPEN in texts:
			problem = "QuestsUI must show NONE_OPEN after last active quest finishes."
		elif done_stop == null:
			problem = "Completed quest must appear in DoneStop."
		elif _count_containing(_label_texts(done_stop), "Title finish_q") != 1:
			problem = "DoneStop must list finish_q exactly once, got %s." % [_label_texts(done_stop)]
		elif QuestPin.pinned() != "finish_q":
			# By design QuestPin keeps the id after the quest finishes; the UI ignores a pin
			# whose quest is no longer open (the HUD label check below). Notice if that changes.
			problem = "QuestPin is expected to keep the finished pin, got '%s'." % QuestPin.pinned()
		elif hud._pinned_label.visible:
			problem = "HUD pinned label must hide when pinned quest finishes."

	_free(hud)
	_close_free(ui)
	_restore(snap)
	return problem


func test_phone_log_shows_quest_lines_in_order() -> String:
	var snap: Dictionary = _snapshot()
	var q: Dictionary = _quest("log_q", "story", "farm", [_till_step("t1", 2)], { "credits": 25, "phone": "All tilled." })
	_setup_clean_farm([q])

	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	_root().add_child(hud)
	# Limit: the scene's own wiring is done by main_farm.gd (phone_message to
	# push_log), which this test does not load, so it connects the same callable here.
	# The HUD does not connect itself, so lines cannot double through the HUD.
	GameState.phone_message.connect(hud.push_log)

	var problem: String = ""
	# 1. Offer line.
	GameState.update_quests()
	# 2. Progress line (1 of 2).
	if not GameState.till(CELL, HOST):
		problem = "First till must succeed on a clean farm."
	GameState.update_quests()
	# 3. Completion + giver line (2 of 2).
	if not GameState.till(CELL + Vector3i(1, 0, 0), HOST):
		problem = "Second till must succeed on a clean farm."
	GameState.update_quests()

	var needles: Array[String] = ["New quest, Title log_q.", "QUEST Title log_q: 1 of 2.", "QUEST DONE: Title log_q.", "LIN: All tilled."]
	var log_lines: Array = Array(GameState.phone_log)
	var idx: Array[int] = []
	for needle: String in needles:
		idx.append(log_lines.find_custom(func(l: Variant) -> bool: return str(l).contains(needle)))

	if problem != "":
		pass
	elif idx.has(-1):
		problem = "Missing expected quest phone lines in phone_log: %s" % [GameState.phone_log]
	elif needles.any(func(n: String) -> bool: return _count_containing(log_lines, n) != 1):
		problem = "Each quest phone line must be posted exactly once: %s" % [GameState.phone_log]
	elif not (idx[0] < idx[1] and idx[1] < idx[2] and idx[2] < idx[3]):
		problem = "Quest lines in phone_log are out of order %s." % [idx]

	# FieldPhoneHUD renders newest-first in _log_label.text.
	if problem == "":
		var hud_lines: Array = Array(hud._log_label.text.split("\n"))
		var h: Array[int] = []
		for needle: String in needles:
			h.append(hud_lines.find_custom(func(l: Variant) -> bool: return str(l).contains(needle)))
		if h.has(-1):
			problem = "FieldPhoneHUD._log_label missing quest lines: %s" % [hud._log_label.text]
		elif needles.any(func(n: String) -> bool: return _count_containing(hud_lines, n) != 1):
			problem = "FieldPhoneHUD._log_label must show each quest line exactly once: %s" % [hud._log_label.text]
		elif not (h[3] < h[2] and h[2] < h[1] and h[1] < h[0]):
			problem = "FieldPhoneHUD._log_label must show newest quest lines first %s." % [h]

	if GameState.phone_message.is_connected(hud.push_log):
		GameState.phone_message.disconnect(hud.push_log)
	_free(hud)
	_restore(snap)
	return problem


## Owner scoping of the log: a personal quest held only by the guest is not in the
## host's list, and is in the guest's own.
func test_personal_quest_is_listed_only_for_its_owner() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var own_q: Dictionary = _quest("own_q", "personal", "player", [_till_step("t2", 2)], {}, "orin")
	_setup_clean_farm([own_q])
	# Only the guest is present, so only the guest takes the personal quest.
	QuestEngine.update(GameState, [GUEST] as Array[String])

	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()

	var problem: String = ""
	if not GameState.player_quest_state.has(GUEST) or GameState.player_quest_state.has(HOST):
		problem = "Setup: only the guest should hold own_q, got %s." % [GameState.player_quest_state.keys()]
	elif _card_of(ui, "own_q") != null:
		problem = "The host's log must not show the guest's personal quest."
	else:
		ui.close()
		GameState.local_player_id = GUEST
		ui.open()
		await _frame()
		var guest_cards: int = _cards(ui).filter(func(c: PanelContainer) -> bool: return str(c.get_meta(&"quest_id", "")) == "own_q").size()
		if guest_cards != 1:
			problem = "The guest's log must show own_q once, got %d." % guest_cards

	_close_free(ui)
	_restore(snap)
	return problem
