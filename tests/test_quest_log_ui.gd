extends RefCounted
## Quest log UI tests (slice 171): empty build, tracking/untracking (single pin
## and personal quests), signal-driven refresh on completion, and phone log order.
## Every test uses temporary user:// files and restores all global state before
## returning.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const FieldPanelTests: GDScript = preload("res://tests/test_field_panel.gd")
const PaperPages: GDScript = preload("res://tests/test_paper_pages.gd")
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
		"tractor_job": GameState.tractor_job,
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
	GameState.tractor_job = int(snap["tractor_job"])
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
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameClock.elapsed_days = 4.0  # Day 5: on the first days an idea fills an empty step line.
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
		"queue": false,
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
	preload("res://tests/test_phone_scope.gd").mount_open(_root(), hud)
	ui.open()
	await _frame()

	var problem: String = ""
	var cards: Array[PanelContainer] = _cards(ui)
	# Positive control for test 1's "no headings" claim: Heading_* nodes exist here.
	if cards.size() != 2 or _card_of(ui, "farm_q") == null or _card_of(ui, "own_q") == null:
		problem = "Expected 2 open cards (farm_q, own_q), got %d." % cards.size()
	elif ui._rows.find_children("Heading_*", "Label", false, false).is_empty():
		problem = "Open cards must come under at least one Heading_* label."
	elif not _pinned_cards(ui).is_empty() or not hud._pinned_label.visible or not hud._pinned_label.text.begins_with("NEXT: Title farm_q"):
		problem = "Nothing is pinned initially, so no PinTag, and the story quest leads: '%s'" % hud._pinned_label.text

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

	# Untrack own_q -> no PinTag, and the HUD goes back to the story quest that leads by itself.
	if problem == "":
		var tracked_card: PanelContainer = _card_of(ui, "own_q")
		if tracked_card == null:
			problem = "Tracked card own_q missing before untracking."
		else:
			tracked_card.grab_focus()
			await _frame()
			await _send(_accept())
			await _send(_accept(false))
		if problem == "" and (QuestPin.pinned() != "" or not _pinned_cards(ui).is_empty() or not hud._pinned_label.text.begins_with("NEXT: Title farm_q")):
			problem = "Untracking must clear PinTag and go back to the leading quest: '%s'" % hud._pinned_label.text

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
	preload("res://tests/test_phone_scope.gd").mount_open(_root(), hud)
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
	preload("res://tests/test_phone_scope.gd").mount_open(_root(), hud)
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
	if not GameState.till(CELL + Vector3i(-1, 0, 0), HOST):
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
const JOB_STEPS: Array[int] = [
	GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_RUN, GameState.TRACTOR_JOB_PICK_UP,
	GameState.TRACTOR_JOB_INVENTORY, GameState.TRACTOR_JOB_FIT, GameState.TRACTOR_JOB_BOARD,
]


func _job_card(ui: QuestsUI) -> PanelContainer:
	return ui._rows.find_child("TractorJobCard", false, false) as PanelContainer


func _job_step_text(ui: QuestsUI) -> String:
	var card: PanelContainer = _job_card(ui)
	return "" if card == null else (card.find_child("JobStep", true, false) as Label).text


func _set_job(step: int) -> void:
	GameState.tractor_job = step
	GameState.tractor_job_changed.emit()


func test_the_host_sees_the_tractor_job_change_live() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	_setup_clean_farm([])
	GameState.tractor_job = GameState.TRACTOR_JOB_WALK
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()
	var problem: String = ""
	for step: int in JOB_STEPS:
		_set_job(step)
		var want: String = GameState.tractor_hint(HOST)
		if want == "" or _job_card(ui) == null or _job_step_text(ui) != want:
			problem = "Step %d: the card says '%s', not '%s'." % [step, _job_step_text(ui), want]
			break
		if (QuestsUI.PIN_HINT % Controls.key_label(&"ui_accept")) in _label_texts(ui._rows):
			problem = "The tractor job alone must not show the pin hint."
			break
		if QuestsUI.NONE_OPEN in _label_texts(ui._rows):
			problem = "Step %d: a card is shown, so the panel must not say nothing is open." % step
			break
	if problem == "":
		_set_job(GameState.TRACTOR_JOB_DONE)
		if _job_card(ui) != null:
			problem = "The card must be gone when the job is done."
		elif not QuestsUI.NONE_OPEN in _label_texts(ui._rows):
			problem = "With no card and no quests the empty line must show."
	_close_free(ui)
	_restore(snap)
	return problem


func test_a_guest_sees_the_hosts_step_without_key_prompts() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	_setup_clean_farm([])
	GameState.local_player_id = GUEST
	GameState.tractor_job = GameState.TRACTOR_JOB_WALK
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()
	var problem: String = ""
	var seen: Array[String] = []
	for step: int in JOB_STEPS:
		_set_job(step)
		var text: String = _job_step_text(ui)
		if _job_card(ui) == null or not "host's job" in text or text.contains("Press") or text.contains("Hold"):
			problem = "Step %d: the guest card says '%s'." % [step, text]
			break
		if text in seen:
			problem = "Step %d repeats an earlier step's words: '%s'." % [step, text]
			break
		seen.append(text)
	if problem == "":
		_set_job(GameState.TRACTOR_JOB_RUN)
		if not GameState.TRACTOR_ERRAND_NAME in _job_step_text(ui):
			problem = "The run step must name the place: '%s'." % _job_step_text(ui)
		_set_job(GameState.TRACTOR_JOB_PICK_UP)
		if not GameState.TRACTOR_PART_NAME in _job_step_text(ui):
			problem = "The pick-up step must name the part: '%s'." % _job_step_text(ui)
	if problem == "":
		_set_job(GameState.TRACTOR_JOB_DONE)
		if _job_card(ui) != null:
			problem = "The guest's card must be gone when the job is done."
	_close_free(ui)
	_restore(snap)
	return problem


func test_the_job_card_is_above_the_quests_and_not_a_quest() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var farm_q: Dictionary = _quest("farm_q", "story", "farm", [_till_step("t1", 3)])
	_setup_clean_farm([farm_q])
	GameState.update_quests()
	var open_before: int = (QuestLog.of(GameState, HOST)[QuestLog.OPEN] as Array).size()
	GameState.tractor_job = GameState.TRACTOR_JOB_RUN
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()
	var problem: String = ""
	var job: PanelContainer = _job_card(ui)
	var quest_card: PanelContainer = _card_of(ui, "farm_q")
	if job == null or quest_card == null:
		problem = "Both the job card and the quest card must show."
	elif (QuestsUI.PIN_HINT % Controls.key_label(&"ui_accept")) not in _label_texts(ui._rows):
		problem = "An open quest must show the pin hint."
	elif job.get_index() > quest_card.get_index() or job.get_index() > ui._rows.find_children("Heading_*", "Label", false, false)[0].get_index():
		problem = "The job card must come above the quest cards."
	elif job.focus_mode != Control.FOCUS_ALL or job.find_child("FocusRing", true, false) == null:
		problem = "The job card must be a focus stop with the ring."
	elif job.has_meta(&"quest_id") or (QuestLog.of(GameState, HOST)[QuestLog.OPEN] as Array).size() != open_before or open_before != 1:
		problem = "The job must not be a quest in the open list."
	else:
		QuestPin.toggle("farm_q")
		if QuestPin.pinned() != "farm_q":
			problem = "The quest did not pin."
		else:
			# The pin rebuilt the list: take the new card.
			job = _job_card(ui)
			job.grab_focus()
			await _frame()
			await _send(_accept())
			if QuestPin.pinned() != "farm_q":
				problem = "Accept on the job card changed the pin to '%s'." % QuestPin.pinned()
			else:
				await _send(_accept(false))
				if QuestPin.pinned() != "farm_q":
					problem = "Releasing accept on the job card changed the pin to '%s'." % QuestPin.pinned()
				else:
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = true
					_job_card(ui).gui_input.emit(click)
					if QuestPin.pinned() != "farm_q":
						problem = "A click on the job card changed the pin to '%s'." % QuestPin.pinned()
	_close_free(ui)
	_restore(snap)
	return problem


func _three_quests() -> Array:
	return [
		_quest("q_a", "story", "farm", [_till_step("t1", 3)]),
		_quest("q_b", "story", "farm", [_till_step("t2", 4)]),
		_quest("q_c", "story", "farm", [_till_step("t3", 5)]),
	]


func _focus_stops(ui: QuestsUI) -> Array:
	return ui._rows.get_children().filter(func(n: Node) -> bool: return n is Control and (n as Control).focus_mode == Control.FOCUS_ALL)


## "" when CLOSE and the last stop point at each other, or CLOSE points nowhere if the list is empty.
func _neighbour_problem(ui: QuestsUI) -> String:
	var stops: Array = _focus_stops(ui)
	if stops.is_empty():
		if ui._close_button.focus_neighbor_top != NodePath():
			return "CLOSE still points at a stop."
		return ""
	var last: Control = stops[stops.size() - 1] as Control
	if ui._close_button.focus_neighbor_top != ui._close_button.get_path_to(last):
		return "CLOSE does not point at the last stop."
	if last.focus_neighbor_bottom != last.get_path_to(ui._close_button):
		return "The last stop does not point at CLOSE."
	return ""


## Focus sits on q_b, between other stops, and must still be there after the job card is removed.
func _middle_keeps_focus(ui: QuestsUI) -> String:
	var middle: PanelContainer = _card_of(ui, "q_b")
	var stops: Array = _focus_stops(ui)
	var at: int = stops.find(middle)
	if middle == null or _card_of(ui, "q_a") == null or _card_of(ui, "q_c") == null or at <= 0 or at >= stops.size() - 1:
		return "q_b must be the middle stop, at %d of %d." % [at, stops.size()]
	middle.grab_focus()
	await _frame()
	var before: String = _neighbour_problem(ui)
	if before != "":
		return before
	_set_job(GameState.TRACTOR_JOB_DONE)
	await _frame()
	var owner: Control = ui.get_viewport().gui_get_focus_owner()
	if owner != _card_of(ui, "q_b"):
		return "The focus left the middle quest q_b when the job card went, now on %s." % owner
	var after: String = _neighbour_problem(ui)
	return "" if after == "" else "After the job card went: %s" % after


func test_focus_stays_on_the_job_card_and_moves_on_when_it_ends() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	_setup_clean_farm(_three_quests())
	GameState.update_quests()
	GameState.tractor_job = GameState.TRACTOR_JOB_WALK
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()
	var problem: String = ""
	_job_card(ui).grab_focus()
	await _frame()
	_set_job(GameState.TRACTOR_JOB_RUN)
	await _frame()
	var owner: Control = ui.get_viewport().gui_get_focus_owner()
	if owner == null or owner != _job_card(ui):
		problem = "A step change must leave the focus on the (new) job card, not on %s." % owner
	if problem == "":
		problem = await _middle_keeps_focus(ui)
	if problem == "":
		# With nothing else to stop on, it goes to CLOSE.
		ui.close()
		GameState.quest_state = {}
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		ui.open()
		await _frame()
		problem = _neighbour_problem(ui)
		if problem == "":
			_job_card(ui).grab_focus()
			await _frame()
			_set_job(GameState.TRACTOR_JOB_DONE)
			await _frame()
			if ui.get_viewport().gui_get_focus_owner() != ui._close_button:
				problem = "With nothing else the focus must go to CLOSE."
			else:
				var cleared: String = _neighbour_problem(ui)
				if cleared != "":
					problem = "With nothing else: %s" % cleared
	_close_free(ui)
	_restore(snap)
	return problem


func test_a_quest_card_keeps_the_focus_when_the_job_card_ends() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	_setup_clean_farm(_three_quests())
	GameState.update_quests()
	GameState.tractor_job = GameState.TRACTOR_JOB_WALK
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()
	var problem: String = await _middle_keeps_focus(ui)
	_close_free(ui)
	_restore(snap)
	return problem


func test_the_empty_line_does_not_promise_the_morning() -> String:
	var line: String = "No open quests. New ones can come when the next day starts."
	if QuestsUI.NONE_OPEN != line:
		return "NONE_OPEN says '%s'." % QuestsUI.NONE_OPEN
	return ""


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


## Cards are told apart by who asks: one giver, one color and one letter, and another giver another.
## Every word still reads, with a card pinned, one new and one done.
func test_a_card_wears_its_givers_color_and_reads() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var done: Dictionary = _quest("q_d", "story", "farm", [_till_step("t4", 1)])
	_setup_clean_farm([
		_quest("q_a", "story", "farm", [_till_step("t1", 3)]),
		_quest("q_b", "lab", "farm", [_till_step("t2", 4)]),
		_quest("q_c", "story", "farm", [_till_step("t3", 5)], {}, "bram"),
		done,
	])
	GameState.update_quests()
	GameState.quest_state["q_d"] = { "accepted": 0, "done": 0, "steps_done": ["t4"] }
	QuestPin.pin("q_a")
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	await _frame()
	var looks: Dictionary[String, Array] = {}
	for id: String in ["q_a", "q_b", "q_c"]:
		var card: PanelContainer = _card_of(ui, id)
		var who: Array[Node] = [] if card == null else card.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is PaperSticker)
		if who.size() == 1:
			looks[id] = [(card.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color, (who[0] as PaperSticker)._letter]
	var faint: String = FieldPanelTests.new().faint_words(ui)
	var shown: Array = _label_texts(ui)
	_close_free(ui)
	_restore(snap)
	if looks.size() != 3:
		return "every open card needs one picture of who asks, %d of 3 have it" % looks.size()
	if looks.q_a != looks.q_b:
		return "two quests of one giver look different: %s and %s" % [looks.q_a, looks.q_b]
	if looks.q_a[0] == looks.q_c[0] or looks.q_a[1] == looks.q_c[1]:
		return "quests of two givers look the same: %s and %s" % [looks.q_a, looks.q_c]
	if _count_containing(shown, "Title q_d") != 1:
		return "the done quest is not listed"
	return "" if faint == "" else "hard to read: " + faint


func _edge(card: PanelContainer) -> StyleBoxFlat:
	return card.get_theme_stylebox(&"panel") as StyleBoxFlat


func _ring(card: PanelContainer) -> Panel:
	return card.get_node(^"FocusRing") as Panel


## The page with `count` quests of one giver, the first one pinned.
func _long_page(count: int) -> QuestsUI:
	var quests: Array = []
	for i: int in count:
		quests.append(_quest("q_%02d" % i, "story", "farm", [_till_step("t%d" % i, i + 3)]))
	_setup_clean_farm(quests)
	GameState.update_quests()
	QuestPin.pin("q_00")
	var ui := QuestsUI.new()
	_root().add_child(ui)
	ui.open()
	return ui


func test_only_the_pinned_card_has_its_edge_and_focus_still_shows_on_it() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var ui: QuestsUI = _long_page(3)
	await _frame()
	var problem: String = ""
	var pinned: PanelContainer = _card_of(ui, "q_00")
	if _edge(pinned).border_color != QuestsUI.pin_edge:
		problem = "the pinned card does not have the pinned edge"
	for id: String in ["q_01", "q_02"]:
		if _edge(_card_of(ui, id)).border_color == QuestsUI.pin_edge:
			problem = "%s is not pinned, but has the pinned edge" % id
	(_card_of(ui, "q_01") as Control).grab_focus()
	if _ring(pinned).visible:
		problem = "the pinned card shows the focus ring without the focus"
	pinned.grab_focus()
	var ring: Color = (_ring(pinned).get_theme_stylebox(&"panel") as StyleBoxFlat).border_color
	var apart: float = PaperPages._contrast(ring, _edge(pinned).border_color)
	if not _ring(pinned).visible:
		problem = "the pinned card has the focus, but no ring"
	elif apart < 2.5:
		problem = "the focus ring is too close to the pinned edge: %.2f:1" % apart
	_close_free(ui)
	_restore(snap)
	return problem


func test_the_focus_ring_is_whole_all_the_way_down_and_up_a_long_list() -> String:
	while SceneSwitcher.is_busy():
		await _frame()
	var snap: Dictionary = _snapshot()
	var ui: QuestsUI = _long_page(14)
	for i: int in 3:
		await _frame()
	var problem: String = ""
	var cards: Array = _cards(ui)
	var back: Array = cards.duplicate()
	back.reverse()
	var moved: int = 0
	for card: PanelContainer in cards + back:
		var was: int = ui._scroll.scroll_vertical
		card.grab_focus()
		await _frame()
		await _frame()
		moved += int(ui._scroll.scroll_vertical != was)
		var ring: Panel = _ring(card)
		var box := ring.get_theme_stylebox(&"panel") as StyleBoxFlat
		var drawn: Rect2 = ring.get_global_rect().grow(box.expand_margin_top)
		var seen: Rect2 = ui._scroll.get_global_rect()
		if drawn.position.y < seen.position.y or drawn.end.y > seen.end.y:
			problem = "%s: the ring spans %.0f to %.0f, the list %.0f to %.0f" % [card.get_meta(&"quest_id"), drawn.position.y, drawn.end.y, seen.position.y, seen.end.y]
			break
	_close_free(ui)
	_restore(snap)
	if problem == "" and moved < 4:
		return "the list was too short to scroll"
	return problem
