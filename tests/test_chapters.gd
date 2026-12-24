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
	var path_before: String = SceneSwitcher.fake_scene_path
	var offer_before: bool = PickerUI.offer_next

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
	SceneSwitcher.fake_scene_path = path_before
	PickerUI.offer_next = offer_before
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


func _key(code: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.echo = echo
	event.pressed = true
	_root().push_input(event)


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	_root().push_input(event)


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	_root().push_input(event)


func _click(button: Button, down: bool = true, up: bool = true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.global_position + button.size * 0.5
	event.global_position = event.position
	event.pressed = true
	if down:
		_root().push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	if up:
		_root().push_input(event, true)


func _open_all_on(farm: Node) -> void:
	farm.change_credibility(30 - farm.credibility)
	farm.certainty_state["collapse"] = { "day": 12, "folded": 0, "at_door": {} }
	farm.master_audit_passed = true
	farm.larder_state["stage"] = 7
	farm.line_state["bearer"] = 4
	farm.burrow_end_state["signed"] = 9
	farm.burrow_end_state["sign"] = 11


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
	if gs.collapse_stage != "wonky" or not StoryChapters.is_open(gs, "approx"):
		gs.free()
		return "wonky must open approx."
	gs.certainty_state["collapse"]["folded"] = 15
	if gs.collapse_stage != "folded" or not StoryChapters.is_open(gs, "approx"):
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


func test_1b_the_other_endings_open_on_their_own_day() -> String:
	var gs: GameStateScript = _fresh_gs()
	var wrong: String = ""
	for id: String in ["bearer", "breeder", "wild"]:
		if StoryChapters.is_open(gs, id):
			wrong = "%s must be closed on a new farm." % id
	gs.line_state["bearer"] = 4
	if StoryChapters.open_ids(gs) != ["arrival", "bearer"]:
		wrong = "A named Standard-Bearer opens bearer alone, got %s." % [StoryChapters.open_ids(gs)]
	gs.burrow_end_state["signed"] = 9
	if StoryChapters.open_ids(gs) != ["arrival", "bearer", "breeder"]:
		wrong = "A signed agreement opens breeder, got %s." % [StoryChapters.open_ids(gs)]
	gs.burrow_end_state["sign"] = 11
	if StoryChapters.open_ids(gs) != ["arrival", "bearer", "breeder", "wild"]:
		wrong = "A hung sign opens wild, got %s." % [StoryChapters.open_ids(gs)]
	gs.burrow_end_state["sign"] = 0
	if StoryChapters.is_open(gs, "wild"):
		wrong = "wild must close when the sign comes down."
	gs.free()
	return wrong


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


func test_4_old_save_shows_export_and_marks_all_eight() -> String:
	return await _with_env(func() -> String:
		_open_all_on(GameState)
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		if watch._card == null or watch._card.chapter_id != "export":
			watch.free()
			return "Expected export card for old save with all eight open."
		watch.step(1.0)
		for id: String in ["arrival", "trusted", "approx", "silk", "bearer", "breeder", "wild", "export"]:
			if not QuestSeen.chapter_seen(id):
				watch.free()
				return "Expected %s to be marked seen." % id
		watch._card.close()
		await _frames()
		watch.step(3.0)
		var extra: bool = watch._card != null
		watch.free()
		return "" if not extra else "No card should follow after all eight are marked.")


## `label` is the name blocker() gives for it.
func _check_blocker(watch: ChapterWatch, label: String, set_block: Callable, clear_block: Callable) -> String:
	set_block.call()
	if watch.blocker() != label:
		var got: String = watch.blocker()
		clear_block.call()
		return "%s: blocker() said '%s'." % [label, got]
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
	if RoverController.input_blocked:
		return "%s: the freed card left the controls blocked." % label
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

		var err: String = _check_blocker(watch, "input_blocked",
			func() -> void: picker.open(),
			func() -> void: picker.close())
		if err == "":
			err = _check_blocker(watch, "paused",
				func() -> void: _tree().paused = true,
				func() -> void: _tree().paused = false)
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
			err = _check_blocker(watch, "late_hour",
				func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 3.0),
				func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 10.0))
		if err == "":
			err = _check_blocker(watch, "input_blocked",
				func() -> void: RoverController.input_blocked = true,
				func() -> void: RoverController.input_blocked = false)
		if err == "":
			err = _check_blocker(watch, "panel_open",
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
			err = _check_blocker(watch, "guest_sync",
				func() -> void:
					FarmCommands.guest = true
					CoopSync._has_farm = false,
				func() -> void:
					FarmCommands.guest = false
					CoopSync._has_farm = false)
		if err == "":
			# A step aside, never seen moving: the 2 s start again there.
			watch.step(1.5)
			CoopWalkers.stand(GameState.local_player_id, Vector3(0.2, 0.0, 0.0))
			watch.step(1.5)
			watch.step(1.5)
			if is_instance_valid(watch._card):
				err = "A step aside did not restart the 2 s."
		if err == "":
			SceneSwitcher.fake_scene_path = SceneSwitcher.DOME_SCENE
			CoopWalkers.out.erase(GameState.local_player_id)
			watch._reset_quiet()
			watch.step(1.5)
			_key(KEY_A)
			watch.step(1.9)
			if watch._card != null:
				err = "Dome press did not restart 2 s wait."
		if err == "":
			_stick(0.8)
			watch.step(1.9)
			if watch._card != null:
				err = "A push of the stick in the dome did not restart the 2 s wait."
			else:
				_stick(0.1)  # at rest: a worn stick may not hold the card back for good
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
		# Down in the swallowed time and up after it: still the same early press.
		_click(card._continue, true, false)
		card.step(0.2)
		_click(card._continue, false, true)
		_key(KEY_SPACE, true)
		if card._closing:
			pause.free()
			behind.free()
			card.free()
			return "An early click let go late, or an echo, closed the card."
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
		# A lambda keeps its own copy of a number, so the calls go in a list.
		var sent: Array[StringName] = []
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			sent.append(action)
			return ""
		FarmCommands.guest = true
		CoopSync._has_farm = true
		var before: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		var shown: bool = is_instance_valid(watch._card)
		watch.step(1.0)
		var after: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		watch.free()
		if not shown or not QuestSeen.chapter_seen("arrival"):
			return "The guest never got the card."
		if before != after:
			return "Showing a chapter card changed the farm's saved dictionary."
		return "" if sent.is_empty() else "Guest sent %s during chapter card." % [sent])


## What is cut off, too small or on top of something else on `card`, or "".
func _cut(card: ChapterCard, where: String) -> String:
	var view: Rect2 = _root().get_visible_rect()
	var paper: Rect2 = card._paper.get_global_rect()
	if not view.encloses(paper):
		return "%s: paper %s outside the view %s." % [where, paper, view]
	var picture: Rect2 = card._frame.get_global_rect()
	if picture.size.x > 1280.5 or absf(picture.size.x * 9.0 - picture.size.y * 16.0) > 16.0 or picture.size.y < view.size.y * 0.45:
		return "%s: picture is %s." % [where, picture.size]
	var above: float = picture.end.y
	for ctrl: Control in [card._title, card._line, card._continue]:
		var r: Rect2 = ctrl.get_global_rect()
		if not paper.encloses(r) or r.position.y < above - 0.5:
			return "%s: '%s' at %s runs out of the paper or into what is above." % [where, ctrl.get("text"), r]
		var need: Vector2 = ctrl.get_combined_minimum_size()
		if need.y > r.size.y + 0.5 or need.x > r.size.x + 0.5:
			return "%s: '%s' needs %s, has %s." % [where, ctrl.get("text"), need, r.size]
		if ctrl is Label and (ctrl as Label).get_visible_line_count() < (ctrl as Label).get_line_count():
			return "%s: '%s' is cut." % [where, ctrl.get("text")]
		above = r.end.y
	return ""


func test_10_fits_all_text_sizes_and_reduced_effects() -> String:
	return await _with_env(func() -> String:
		for sz: float in GameSettings.TEXT_SIZES:
			_root().content_scale_factor = sz
			for record: Dictionary in StoryChapters.all():
				var card := ChapterCard.open_for(_root(), record.id)
				await _frames()
				var bad: String = _cut(card, "%s at %s" % [record.id, sz])
				# And when the size changes under an open card.
				if bad == "":
					_root().content_scale_factor = 1.25 if sz < 1.2 else 1.0
					await _frames()
					bad = _cut(card, "%s after a change from %s" % [record.id, sz])
					_root().content_scale_factor = sz
				card.free()
				if bad != "":
					return bad
		_root().content_scale_factor = 1.0
		GameSettings.set_reduced_effects(true)
		var plain := ChapterCard.open_for(_root(), "arrival")
		var alpha_ok: bool = is_equal_approx(plain._shade.modulate.a, 1.0)
		plain.step(0.2)
		var no_drift: bool = plain._picture.position.is_zero_approx()
		plain.free()
		return "" if alpha_ok and no_drift else "Reduced effects must show at alpha 1.0 with no drift.")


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
		if RoverController.input_blocked:
			watch.free()
			return "The card that closed itself left the controls blocked."
		if QuestSeen.chapter_seen("arrival"):
			watch.free()
			return "Auto-close before 1 s must not mark chapter seen."
		ChapterWatch.by_itself = false
		watch.step(2.5)
		var opened: bool = watch._card != null
		watch.free()
		return "" if not opened else "by_itself false must never open a card.")


func test_12_closes_itself() -> String:
	return await _with_env(func() -> String:
		var why: Dictionary[String, Callable] = {
			"swap": func() -> void: SceneSwitcher._busy = true,
			"bed": func() -> void: CoopBeds.in_bed.append(GameState.local_player_id),
			"lost": func() -> void:
				# Without the game itself, which would leave for the title and lie over later tests.
				CoopSession.lost.disconnect(CoopScenes._on_lost)
				CoopSession.lost.emit()
				CoopSession.lost.connect(CoopScenes._on_lost),
			"loaded": func() -> void: GameState.farm_loaded.emit(),
		}
		for key: String in why:
			var card := ChapterCard.open_for(_root(), "arrival")
			(why[key] as Callable).call()
			card.step(0.01)
			await _frames()
			SceneSwitcher._busy = false
			CoopBeds.in_bed.clear()
			if is_instance_valid(card):
				card.free()
				return "%s did not close the card." % key
			if RoverController.input_blocked:
				return "%s left the controls blocked." % key
		return "")


func test_13_a_panel_over_the_card_leaves_the_controls_free() -> String:
	return await _with_env(func() -> String:
		var watch := ChapterWatch.new()
		_root().add_child(watch)
		watch.step(2.0)
		# As a screen that opens after an answer does it: it keeps what the card had set.
		var before: bool = RoverController.input_blocked
		var modal := Control.new()
		modal.add_to_group(QuestsUI.MODAL_GROUP)
		_root().add_child(modal)
		watch._card.step(0.5)
		_key(KEY_ENTER)
		await _frames()
		watch.step(0.01)
		var held: bool = RoverController.input_blocked
		RoverController.input_blocked = before
		modal.free()
		watch.step(0.01)
		var stuck: bool = RoverController.input_blocked
		watch.free()
		if not before or not held:
			return "The controls came back under the panel that is still open."
		return "" if not stuck else "The panel closed last and left the controls blocked.")


func test_14_no_mark_for_another_player_or_farm() -> String:
	return await _with_env(func() -> String:
		for change: Callable in [
				func() -> void: GameState.local_player_id = "player_2",
				func() -> void: GameState.set_world_seed(GameState.world_seed + 1)]:
			var watch := ChapterWatch.new()
			_root().add_child(watch)
			CoopWalkers.stand("player_1", Vector3.ZERO)
			CoopWalkers.stand("player_2", Vector3.ZERO)
			watch.step(2.0)
			var card: ChapterCard = watch._card
			if card == null:
				watch.free()
				return "No card to begin with."
			change.call()
			watch.step(1.5)
			await _frames()
			var marked: bool = QuestSeen.chapter_seen("arrival")
			var up: bool = is_instance_valid(card)
			watch.free()
			if marked or up:
				return "After a change of player or farm: marked %s, still up %s." % [marked, up]
			GameState.local_player_id = "player_1"
		return "")


## The real scenes: the watcher is there, and nothing they do by themselves holds the card for good.
func test_15_the_card_comes_in_the_farm_and_the_dome() -> String:
	return await _with_env(func() -> String:
		GameClock.elapsed_days = 0.0
		GameState.new_farm()
		CoopWalkers.out.clear()
		GameState.begin_tractor_job()
		for path: String in [SceneSwitcher.FARM_SCENE, SceneSwitcher.DOME_SCENE]:
			ChapterWatch.by_itself = false
			SceneSwitcher.fake_scene_path = path
			PickerUI.offer_next = path == SceneSwitcher.FARM_SCENE
			var scene: Node = (load(path) as PackedScene).instantiate()
			_root().add_child(scene)
			await _frames(4)
			var found: Array[Node] = scene.find_children("*", "ChapterWatch", true, false)
			var problem: String = ""
			if found.size() != 1:
				problem = "%s has %d watchers." % [path, found.size()]
			else:
				var watch: ChapterWatch = found[0]
				# As on day 1: the picker opens by itself and is in the way until it is closed.
				if path == SceneSwitcher.FARM_SCENE and watch.blocker() != "input_blocked":
					problem = "The first picker is not in the way: '%s'." % watch.blocker()
				for picker: Node in scene.find_children("*", "PickerUI", true, false):
					(picker as PickerUI).close()
				await _frames(3)
				ChapterWatch.by_itself = true
				if path == SceneSwitcher.FARM_SCENE:
					# The export rocket is worth watching to its end.
					var pad := _tree().get_first_node_in_group(PadShuttle.GROUP) as PadShuttle
					pad.launch._t = 1.0
					watch.step(2.0)
					if watch.blocker() != "launching" or is_instance_valid(watch._card):
						problem = "A card came over the launch."
					pad.launch.stop()
				watch.step(2.0)
				if problem == "" and not is_instance_valid(watch._card):
					problem = "%s: no card, '%s' in the way." % [path, watch.blocker()]
			scene.free()
			if problem == "" and RoverController.input_blocked:
				problem = "%s: torn down with the card up, the controls stay blocked." % path
			if problem != "":
				return problem
		return "")
