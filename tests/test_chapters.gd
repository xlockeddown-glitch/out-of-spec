extends RefCounted
## Slice 577: story chapter rules, seen tracking, watcher quiet-moment gates,
## and full-screen chapter card (input, focus, sizing, fallback plate).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEEN_PATH: String = "user://test_chapters_seen.cfg"
const SETTINGS_PATH: String = "user://test_chapters_settings.cfg"
const MISSING_DIR: String = "res://assets/ui/chapters_missing_for_test"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _root() -> Window:
	return _tree().root


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _with_env(body: Callable) -> String:
	var seen_before: String = QuestSeen.path
	var settings_before: String = GameSettings.path
	var by_itself_before: bool = ChapterWatch.by_itself
	var pics_before: String = ChapterCard.pictures_dir
	var blocked_before: bool = RoverController.input_blocked
	var scale_before: float = _root().content_scale_factor
	var player_before: String = GameState.local_player_id
	var seed_before: int = GameState.world_seed
	var days_before: float = GameClock.elapsed_days
	var guest_before: bool = FarmCommands.guest
	var has_farm_before: bool = CoopSync._has_farm
	var bed_before: Array[String] = CoopBeds.in_bed.duplicate()
	var out_before: Dictionary = CoopWalkers.out.duplicate(true)
	var farm_before: Dictionary = GameState.farm_to_dict()
	var remote_before: Callable = FarmCommands.remote

	QuestSeen.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	QuestSeen.reset()
	GameSettings.path = SETTINGS_PATH
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.reset()
	ChapterWatch.by_itself = true
	ChapterCard.pictures_dir = MISSING_DIR
	RoverController.input_blocked = false
	_root().content_scale_factor = 1.0
	GameState.local_player_id = "player_1"
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 10.0)
	FarmCommands.guest = false
	CoopSync._has_farm = false
	CoopBeds.in_bed.clear()
	CoopWalkers.stand(GameState.local_player_id, Vector3.ZERO)

	var problem: Variant = await body.call()

	FarmCommands.remote = remote_before
	GameState.farm_from_dict(farm_before)
	GameState.set_world_seed(seed_before)
	GameState.local_player_id = player_before
	GameClock.elapsed_days = days_before
	FarmCommands.guest = guest_before
	CoopSync._has_farm = has_farm_before
	CoopBeds.in_bed.assign(bed_before)
	CoopWalkers.out = out_before
	RoverController.input_blocked = blocked_before
	_root().content_scale_factor = scale_before
	ChapterCard.pictures_dir = pics_before
	ChapterWatch.by_itself = by_itself_before
	SceneSwitcher._busy = false
	PlaytestNotes._closing = false
	if PlaytestNotes._box != null:
		PlaytestNotes._box.hide()
	_root().set_pause(false) if _root().has_method("set_pause") else null
	_tree().paused = false

	DirAccess.remove_absolute(SEEN_PATH)
	QuestSeen.path = seen_before
	QuestSeen.reset()
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings_before
	GameSettings.reset()
	return problem if problem is String else "Test did not finish."


func _fresh_gs() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.reset_credibility()
	return gs


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_root().push_input(event)


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	_root().push_input(event)


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.global_position + button.size * 0.5
	event.global_position = event.position
	event.pressed = true
	_root().push_input(event, true)
	event.pressed = false
	_root().push_input(event, true)


func _open_all_on(farm: Node) -> void:
	farm.change_credibility(30 - farm.credibility)
	farm.certainty_state["collapse"] = { "day": 12, "folded": 0, "at_door": {} }
	farm.master_audit_passed = true
	farm.larder_state["stage"] = 7


func test_1_rules_open_on_exact_state() -> String:
	var gs: GameStateScript = _fresh_gs()
	if StoryChapters.open_ids(gs) != ["arrival"]:
		gs.free()
		return "New farm must have only arrival open, got %s." % [StoryChapters.open_ids(gs)]
	if StoryChapters.is_open(gs, "nonexistent"):
		gs.free()
		return "Unknown chapter id must be closed."
	gs.change_credibility(29 - gs.credibility)
	if StoryChapters.is_open(gs, "trusted"):
		gs.free()
		return "29 points must not open trusted."
	gs.change_credibility(30 - gs.credibility)
	if not StoryChapters.is_open(gs, "trusted"):
		gs.free()
		return "30 points must open trusted."
	gs.certainty_state = { "called": 1, "heard_day": 1 }
	if StoryChapters.is_open(gs, "approx"):
		gs.free()
		return "Answered call alone must not open approx."
	gs.certainty_state["collapse"] = { "day": 12, "folded": 0, "at_door": {} }
	if not StoryChapters.is_open(gs, "approx"):
		gs.free()
		return "wonky must open approx."
	gs.certainty_state["collapse"]["folded"] = 15
	if not StoryChapters.is_open(gs, "approx"):
		gs.free()
		return "folded must keep approx open."
	gs.master_audit_passed = false
	if StoryChapters.is_open(gs, "silk"):
		gs.free()
		return "master_audit_passed false must keep silk closed."
	gs.master_audit_passed = true
	if not StoryChapters.is_open(gs, "silk"):
		gs.free()
		return "master_audit_passed true must open silk."
	gs.larder_state["stage"] = 6
	if StoryChapters.is_open(gs, "export"):
		gs.free()
		return "Larder stage 6 must not open export."
	gs.larder_state["stage"] = 7
	if not StoryChapters.is_open(gs, "export"):
		gs.free()
		return "Larder stage 7 must open export."
	gs.free()
	return ""


func test_2_credibility_fall_keeps_trusted_open() -> String:
	var gs: GameStateScript = _fresh_gs()
	gs.change_credibility(30 - gs.credibility)
	gs.change_credibility(-20)
	var ok: bool = gs.credibility < 30 and StoryChapters.is_open(gs, "trusted")
	gs.free()
	return "" if ok else "Trusted must stay open after credibility falls."


func test_3_approx_after_silk_still_shows_once() -> String:
	return await _with_env(func() -> String:
		GameState.master_audit_passed = true
		QuestSeen.mark_chapters(["arrival", "trusted", "silk"])
		GameState.certainty_state["collapse"] = { "day": 12, "folded": 0, "at_door": {} }
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		if watch._card == null or watch._card.chapter_id != "approx":
			watch.free()
			return "Expected approx card after silk was already seen."
		watch.step(1.0)
		watch._card.close()
		await _frames()
		watch.step(2.5)
		var again: bool = watch._card != null
		watch.free()
		return "" if not again else "approx showed more than once.")


func test_4_old_save_shows_export_and_marks_all_five() -> String:
	return await _with_env(func() -> String:
		_open_all_on(GameState)
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		if watch._card == null or watch._card.chapter_id != "export":
			watch.free()
			return "Expected export card for old save with all five open."
		watch.step(1.0)
		for id: String in ["arrival", "trusted", "approx", "silk", "export"]:
			if not QuestSeen.chapter_seen(id):
				watch.free()
				return "Expected %s to be marked seen." % id
		watch._card.close()
		await _frames()
		watch.step(3.0)
		var extra: bool = watch._card != null
		watch.free()
		return "" if not extra else "No card should follow after all five are marked.")


func _check_blocker(watch: ChapterWatch, label: String, set_block: Callable, clear_block: Callable) -> String:
	set_block.call()
	if watch.blocker() == "":
		clear_block.call()
		return "%s: expected non-empty blocker." % label
	watch.step(2.5)
	if watch._card != null:
		clear_block.call()
		return "%s: card opened while blocked." % label
	clear_block.call()
	watch.step(1.9)
	if watch._card != null:
		return "%s: card opened at 1.9 s." % label
	watch.step(0.15)
	if watch._card == null:
		return "%s: card did not open after 2.0 s." % label
	watch._card.free()
	watch._on_card_closed()
	QuestSeen.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	QuestSeen.reset()
	return ""


func test_5_quiet_moment_blockers_and_dome_reset() -> String:
	return await _with_env(func() -> String:
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		var modal := Control.new()
		modal.add_to_group(QuestsUI.MODAL_GROUP)
		modal.hide()
		_root().add_child(modal)
		var picker := PickerUI.new()
		_root().add_child(picker)

		var err: String = _check_blocker(watch, "picker",
			func() -> void: picker.open(),
			func() -> void: picker.close())
		if err == "":
			err = _check_blocker(watch, "walking",
				func() -> void: CoopWalkers.out[GameState.local_player_id] = [0.0, 0.0, 0.0, 0.0, CoopWalkers.STOPPED_MPS + 0.1],
				func() -> void: CoopWalkers.stand(GameState.local_player_id, Vector3.ZERO))
		if err == "":
			err = _check_blocker(watch, "in_rover",
				func() -> void: CoopWalkers.out.erase(GameState.local_player_id),
				func() -> void: CoopWalkers.stand(GameState.local_player_id, Vector3.ZERO))
		if err == "":
			err = _check_blocker(watch, "in_bed",
				func() -> void: CoopBeds.in_bed.append(GameState.local_player_id),
				func() -> void: CoopBeds.in_bed.clear())
		if err == "":
			err = _check_blocker(watch, "03:00",
				func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 3.0),
				func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 10.0))
		if err == "":
			err = _check_blocker(watch, "input_blocked",
				func() -> void: RoverController.input_blocked = true,
				func() -> void: RoverController.input_blocked = false)
		if err == "":
			err = _check_blocker(watch, "panel",
				func() -> void: modal.show(),
				func() -> void: modal.hide())
		if err == "":
			err = _check_blocker(watch, "typing_note",
				func() -> void: PlaytestNotes._box.show(),
				func() -> void:
					PlaytestNotes._box.hide()
					PlaytestNotes._closing = false)
		if err == "":
			err = _check_blocker(watch, "swap_pending",
				func() -> void: SceneSwitcher._busy = true,
				func() -> void: SceneSwitcher._busy = false)
		if err == "":
			err = _check_blocker(watch, "guest_no_farm",
				func() -> void:
					FarmCommands.guest = true
					CoopSync._has_farm = false,
				func() -> void:
					FarmCommands.guest = false
					CoopSync._has_farm = false)
		if err == "":
			watch.force_dome = true
			CoopWalkers.out.erase(GameState.local_player_id)
			watch.step(1.5)
			_key(KEY_A)
			watch.step(1.9)
			if watch._card != null:
				err = "Dome press did not restart 2 s wait."
			else:
				watch.step(0.15)
				if watch._card == null:
					err = "Dome card did not open after 2 s quiet."
		picker.free()
		modal.free()
		watch.free()
		return err)


func test_6_focus_and_input_blocked_restore() -> String:
	return await _with_env(func() -> String:
		var holder := Button.new()
		_root().add_child(holder)
		holder.grab_focus()
		RoverController.input_blocked = false
		var card := ChapterCard.open_for(_root(), "arrival")
		if card == null or not RoverController.input_blocked:
			holder.free()
			return "Card did not block rover input."
		card.close()
		await _frames()
		if RoverController.input_blocked or not holder.has_focus():
			holder.free()
			return "close() did not restore input_blocked or focus."
		card = ChapterCard.open_for(_root(), "arrival")
		card.free()
		if RoverController.input_blocked:
			holder.free()
			return "free() without close() did not restore input_blocked."
		var doomed := Button.new()
		_root().add_child(doomed)
		doomed.grab_focus()
		card = ChapterCard.open_for(_root(), "arrival")
		doomed.free()
		card.close()
		await _frames()
		var focused: Control = _root().gui_get_focus_owner()
		holder.free()
		return "" if focused == null else "Freed focus owner left focus on %s." % focused)


func test_7_close_inputs_guard_focus_steal_and_pause() -> String:
	return await _with_env(func() -> String:
		var pause := PauseUI.new()
		_root().add_child(pause)
		var behind := Button.new()
		_root().add_child(behind)

		var card := ChapterCard.open_for(_root(), "arrival")
		card.step(0.3)
		_key(KEY_SPACE)
		if card._closing:
			pause.free()
			behind.free()
			card.free()
			return "Press at 0.3 s must be swallowed."
		card.step(0.2)
		_key(KEY_ESCAPE)
		await _frames()
		if is_instance_valid(card) or pause.visible:
			pause.free()
			behind.free()
			return "Esc after 0.4 s must close card and not open pause menu."

		for mode: int in [0, 1, 2]:
			card = ChapterCard.open_for(_root(), "arrival")
			card.step(0.5)
			behind.grab_focus()
			card.step(0.016)
			if not card._continue.has_focus():
				pause.free()
				behind.free()
				card.free()
				return "Focus stolen behind card was not reclaimed."
			if mode == 0:
				_pad(JOY_BUTTON_A)
			elif mode == 1:
				_pad(JOY_BUTTON_B)
			else:
				_click(card._continue)
			await _frames()
			if is_instance_valid(card):
				pause.free()
				behind.free()
				return "Close mode %d failed." % mode
		pause.free()
		behind.free()
		return "")


func test_8_players_seeds_persistence_and_quest_is_new() -> String:
	return await _with_env(func() -> String:
		GameState.set_world_seed(111)
		GameState.local_player_id = "player_1"
		QuestSeen.mark_chapters(["arrival"])
		QuestSeen.reset()
		if not QuestSeen.chapter_seen("arrival"):
			return "Chapter mark not read back after reset()."
		GameState.local_player_id = "player_2"
		if QuestSeen.chapter_seen("arrival"):
			return "Player 2 saw player 1's chapter mark."
		GameState.local_player_id = "player_1"
		GameState.set_world_seed(222)
		if QuestSeen.chapter_seen("arrival"):
			return "Seed 222 saw seed 111's chapter mark."
		var row := { "id": "sample_quest", "kind": "story" }
		if not QuestSeen.is_new(row):
			return "Marking a chapter must not affect QuestSeen.is_new."
		return "")


func test_9_save_unchanged_and_guest_sends_no_command() -> String:
	return await _with_env(func() -> String:
		var sent: int = 0
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			sent += 1
			return ""
		FarmCommands.guest = true
		CoopSync._has_farm = true
		var before: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		watch.step(1.0)
		var after: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		watch.free()
		if before != after:
			return "Showing a chapter card changed the farm's saved dictionary."
		return "" if sent == 0 else "Guest sent %d command(s) during chapter card." % sent


func test_10_fits_all_text_sizes_and_reduced_effects() -> String:
	return await _with_env(func() -> String:
		for sz: float in GameSettings.TEXT_SIZES:
			_root().content_scale_factor = sz
			var card := ChapterCard.open_for(_root(), "export")
			await _frames()
			var view: Rect2 = _root().get_visible_rect().grow(1.0)
			var paper: Rect2 = card._paper.get_global_rect()
			if not view.encloses(paper):
				card.free()
				return "Paper %s outside viewport %s at size %s." % [paper, view, sz]
			for ctrl: Control in [card._title, card._line, card._continue]:
				var r: Rect2 = ctrl.get_global_rect()
				if not paper.grow(1.0).encloses(r) or ctrl.get_combined_minimum_size().y > r.size.y + 1.0:
					card.free()
					return "Control '%s' clipped at size %s." % [ctrl.get("text"), sz]
			card.free()
		GameSettings.set_reduced_effects(true)
		var plain := ChapterCard.open_for(_root(), "arrival")
		var alpha_ok: bool = is_equal_approx(plain._shade.modulate.a, 1.0)
		plain.step(0.2)
		var no_drift: bool = plain._picture.position.is_zero_approx()
		plain.free()
		return "" if alpha_ok and no_drift else "Reduced effects must show at alpha 1.0 with no drift."


func test_11_missing_picture_early_autoclose_and_by_itself_false() -> String:
	return await _with_env(func() -> String:
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		if watch._card == null or not (watch._card._picture is ColorRect):
			watch.free()
			return "Missing picture must fall back to ColorRect plate."
		watch.step(0.5)
		watch._card.close()
		await _frames()
		if QuestSeen.chapter_seen("arrival"):
			watch.free()
			return "Auto-close before 1 s must not mark chapter seen."
		ChapterWatch.by_itself = false
		watch.step(2.5)
		var opened: bool = watch._card != null
		watch.free()
		return "" if not opened else "by_itself false must never open a card."
