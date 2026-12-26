extends RefCounted
## Slice 84: headless click tests for the dome plan board (PlanBoardUI) and
## Kestrel's case (KestrelUI). Both screens read the GameState autoload and
## press through FarmCommands.request, which acts at once when not a guest.
## Every test runs inside _with_state: it saves the autoload's farm fields, its
## sensors, its generator and the clock, pauses the clock (no drift, no
## morning, no flare ending while a test waits a frame), and puts everything
## back after, failing if anything is left changed. The screens are freed in
## the wrappers, on every path.

const FM3: String = "field_meter_dc"
const HM3: String = "multi_source_calibrator"
const TW6: String = "torque_standard"
## Not saved with the farm, but changed by what these tests press or set up.
const EXTRA_FIELDS: Array[String] = ["certificates", "last_cal_records", "player_places", "_in_transit"]


# --- Saving and restoring the autoloads ------------------------------------------

func _state_fields() -> Array[String]:
	var names: Array[String] = []
	names.append_array(GameState.SAVED_FIELDS)
	names.append_array(GameState.SAVED_LATER)
	names.append_array(EXTRA_FIELDS)
	return names


static func _copy(value: Variant) -> Variant:
	if value is Array:
		return (value as Array).duplicate(true)
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return value


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


func _snapshot() -> Dictionary:
	var fields: Dictionary = {}
	for field: String in _state_fields():
		fields[field] = _copy(GameState.get(field))
	return {
		"fields": fields,
		"sensors": GameState.sensors_to_dict(),
		"rng_state": GameState.rng.state,
		"elapsed_days": GameClock.elapsed_days,
		"paused": GameClock.paused,
		"guest": FarmCommands.guest,
	}


## Puts back what changed (only that, so no setter runs for nothing). Returns ""
## or which fields are still not as they were.
func _restore(snap: Dictionary) -> String:
	var fields: Dictionary = snap["fields"]
	for field: String in fields:
		var current: Variant = GameState.get(field)
		var saved: Variant = fields[field]
		if _same(current, saved):
			continue
		if current is Array and saved is Array:
			(current as Array).assign((saved as Array).duplicate(true))
		elif current is Dictionary and saved is Dictionary and (current as Dictionary).is_typed():
			(current as Dictionary).assign((saved as Dictionary).duplicate(true))
		else:
			GameState.set(field, _copy(saved))
	var sensors: Dictionary = snap["sensors"]
	if not _same(GameState.sensors_to_dict(), sensors):
		GameState.sensors_from_dict(sensors)
	GameState.rng.state = int(snap["rng_state"])
	GameClock.elapsed_days = float(snap["elapsed_days"])
	GameClock.paused = bool(snap["paused"])
	FarmCommands.guest = bool(snap["guest"])
	var left: Array[String] = []
	for field: String in fields:
		if not _same(GameState.get(field), fields[field]):
			left.append(field)
	if not _same(GameState.sensors_to_dict(), sensors):
		left.append("sensors")
	return "" if left.is_empty() else "GameState was not put back as it was: %s." % ", ".join(left)


## Saves, runs `body` (which may await), restores. The body's problem comes
## first; a clean body still fails if the autoload was not put back.
func _with_state(body: Callable) -> String:
	var snap: Dictionary = _snapshot()
	GameClock.paused = true
	FarmCommands.guest = false  # alone: a press is applied here at once
	var out: Variant = await body.call()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	var restored: String = _restore(snap)
	return problem if problem != "" else restored


# --- Small helpers -----------------------------------------------------------------

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Presses like a click: the handler awaits FarmCommands.request, so two frames
## pass before anything is checked.
## Returns "" or why it did not press: a disabled or hidden button can't be
## clicked, so a regression that disables or hides one fails the calling test.
func _press(button: Button) -> String:
	if button == null:
		return "There is no button to press."
	if button.disabled:
		return "The '%s' button is disabled, so it can't be pressed." % button.text
	if not button.is_visible_in_tree():
		return "The '%s' button is not visible, so it can't be pressed." % button.text
	button.pressed.emit()
	await _tree().process_frame
	await _tree().process_frame
	return ""


func _find_button(node: Node, prefix: String) -> Button:
	var button: Button = node as Button
	if button != null and (button.text.begins_with(prefix) or str(button.get_meta(&"stop", "")).begins_with(prefix)):
		return button
	for child: Node in node.get_children():
		var found: Button = _find_button(child, prefix)
		if found != null:
			return found
	return null


func _find_meta(node: Node, key: StringName, value: String) -> Button:
	var button: Button = node as Button
	if button != null and button.has_meta(key) and str(button.get_meta(key)) == value:
		return button
	for child: Node in node.get_children():
		var found: Button = _find_meta(child, key, value)
		if found != null:
			return found
	return null


func _focused(node: Control) -> Control:
	return node.get_viewport().gui_get_focus_owner()


static func _color(label: Label) -> Color:
	return label.get_theme_color(&"font_color")


static func _cancel_event() -> InputEventAction:
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	return cancel


# --- Plan board setup --------------------------------------------------------------

func _with_board(body: Callable) -> String:
	return await _with_state(_on_board.bind(body))


func _on_board(body: Callable) -> Variant:
	# A founding lab: smallest size, no build, no jobs, every lab-level gate open.
	GameState.lab_gates_kept.assign(GameState.all_lab_gate_ids())
	GameState.active_jobs.clear()
	GameState.reset_lab()
	GameState.credits = 100000
	GameState.crystal_ore = 100
	var board: PlanBoardUI = PlanBoardUI.new()
	_tree().root.add_child(board)
	var out: Variant = await body.call(board)
	board.free()
	return out


## The job disciplines in the order the board lists them.
func _disciplines() -> Array[String]:
	var keys: Array = GameState.job_disciplines().keys()
	keys.sort()
	var out: Array[String] = []
	for key: Variant in keys:
		out.append(str(key))
	return out


func _empty_discipline() -> String:
	for discipline: String in _disciplines():
		if GameState.lab_space(discipline) == 0:
			return discipline
	return ""


func _fitted_discipline() -> String:
	for discipline: String in _disciplines():
		if GameState.lab_space(discipline) > 0:
			return discipline
	return ""


func _first_enabled_row_button(board: PlanBoardUI) -> Button:
	for row: Node in board._areas_box.get_children():
		for child: Node in row.get_children():
			var button: Button = child as Button
			if button != null and not button.disabled:
				return button
	return null


# --- Plan board tests --------------------------------------------------------------

func test_plan_board_starts_hidden_in_modal_group() -> String:
	return await _with_board(_check_board_starts_hidden)


func _check_board_starts_hidden(board: PlanBoardUI) -> String:
	if board.visible:
		return "The plan board should start hidden."
	if not board.is_in_group(QuestsUI.MODAL_GROUP):
		return "The plan board should join the modal group."
	return ""


func test_plan_board_open_shows_size_spaces_and_funds() -> String:
	return await _with_board(_check_board_open)


func _check_board_open(board: PlanBoardUI) -> String:
	board._result_label.text = "An old answer."
	GameState.credits = 12345
	GameState.crystal_ore = 67
	board.open()
	var spaces: int = GameState.lab_spaces()
	var head: String = "%s: %s space%s, %s free." % [GameState.lab_size_name(), SP811.integer(spaces),
		"" if spaces == 1 else "s", SP811.integer(GameState.lab_free_spaces())]
	var funds: String = "You have %s CR and %s crystal ore." % [SP811.integer(12345), SP811.integer(67)]
	if not board.visible:
		return "open() should show the plan board."
	if board._result_label.text != "":
		return "open() should clear the last answer, got '%s'." % board._result_label.text
	if not board._size_label.text.begins_with(head) or not board._size_label.text.contains(funds):
		return "The size line should read '%s ... %s', got '%s'." % [head, funds, board._size_label.text]
	return ""


func test_plan_board_grow_button_states() -> String:
	return await _with_board(_check_grow_states)


func _check_grow_states(board: PlanBoardUI) -> String:
	var next: Dictionary = GameState.lab_next_size()
	if next.is_empty():
		return "The founding lab should have a next size."
	var size_name: String = str(next.get("name", "?")).to_upper()
	var grow: Button = board._grow_button
	board.open()
	if grow.disabled or not grow.text.begins_with("GROW TO %s: " % size_name):
		return "With a next size, no build and no gate, GROW should read 'GROW TO %s: ...' and be enabled, got '%s'." % [size_name, grow.text]
	GameState.lab_build = { "kind": "grow", "size": GameState.lab_size + 1, "done_day": GameClock.get_day_index() + 3 }
	board.open()
	if not grow.disabled or not grow.text.begins_with("One build at a time"):
		return "While a build runs, GROW should be disabled with 'One build at a time', got '%s'." % grow.text
	GameState.lab_build = {}
	GameState.lab_gates_kept.clear()
	GameState.lab_xp = 0
	var note: String = GameState.lab_gate_note(GameState.lab_size_gate_id(next))
	if note == "":
		return "At lab XP 0 with no kept gates, the next size's gate should be shut."
	board.open()
	if not grow.disabled or grow.text != "GROW TO %s: %s" % [size_name, note]:
		return "A shut gate should disable GROW with its note '%s', got '%s'." % [note, grow.text]
	GameState.lab_gates_kept.assign(GameState.all_lab_gate_ids())
	GameState.lab_size = GameState.lab_sizes().size() - 1
	board.open()
	if not grow.disabled or grow.text != "The lab is at its largest.":
		return "At the largest size GROW should be disabled with 'The lab is at its largest.', got '%s'." % grow.text
	return ""


func test_plan_board_grow_press_starts_the_build() -> String:
	return await _with_board(_check_grow_press)


func _check_grow_press(board: PlanBoardUI) -> String:
	var next: Dictionary = GameState.lab_next_size()
	GameState.credits = int(next.get("credits", 0)) + 10
	GameState.crystal_ore = int(next.get("ore", 0)) + 10
	board.open()
	var refused1: String = await _press(board._grow_button)
	if refused1 != "":
		return refused1
	if GameState.lab_build.is_empty():
		return "GROW with enough credits and ore should start the build."
	if board._result_label.text != "Building started. Your areas keep working meanwhile.":
		return "GROW should answer 'Building started...', got '%s'." % board._result_label.text
	if _color(board._result_label) != PlanBoardUI.TEAL:
		return "A started build should be told in TEAL."
	if not board._grow_button.disabled or not board._grow_button.text.begins_with("One build at a time"):
		return "After GROW the button should be 'One build at a time' and disabled, got '%s'." % board._grow_button.text
	return ""


func test_plan_board_grow_press_without_the_credits() -> String:
	return await _with_board(_check_grow_too_poor)


func _check_grow_too_poor(board: PlanBoardUI) -> String:
	var next: Dictionary = GameState.lab_next_size()
	var cost: int = int(next.get("credits", 0))
	if cost <= 0:
		return "The next size should cost credits."
	GameState.credits = cost - 1
	GameState.crystal_ore = int(next.get("ore", 0)) + 10
	var expected: String = GameState.lab_grow_problem()
	if expected == "":
		return "One credit short, the lab should not be able to grow."
	var credits_before: int = GameState.credits
	var ore_before: int = GameState.crystal_ore
	board.open()
	if board._grow_button.disabled:
		return "GROW should stay pressable when only the money is short, so the press can say why."
	var refused2: String = await _press(board._grow_button)
	if refused2 != "":
		return refused2
	if board._result_label.text != expected or _color(board._result_label) != PlanBoardUI.AMBER:
		return "A short GROW should show '%s' in AMBER, got '%s'." % [expected, board._result_label.text]
	if not GameState.lab_build.is_empty() or GameState.credits != credits_before or GameState.crystal_ore != ore_before:
		return "A short GROW should change nothing."
	return ""


func test_plan_board_lists_an_area_row_per_discipline() -> String:
	return await _with_board(_check_area_rows)


func _check_area_rows(board: PlanBoardUI) -> String:
	board.open()
	var wanted: Array[String] = _disciplines()
	var rows: Array[Node] = board._areas_box.get_children()
	if rows.size() != wanted.size():
		return "One area row per discipline: %d rows for %s." % [rows.size(), wanted]
	for i: int in wanted.size():
		var label: Label = rows[i].get_child(0) as Label
		if label == null or not label.text.begins_with(wanted[i] + ": "):
			return "Row %d should be %s (sorted), got '%s'." % [i, wanted[i], label.text if label != null else "no label"]
	var empty: String = _empty_discipline()
	if empty == "":
		return "The founding lab should leave a discipline without an area."
	var empty_label: Label = rows[wanted.find(empty)].get_child(0) as Label
	var fit: Button = _find_meta(board, &"focus_key", "fit:" + empty)
	var clear: Button = _find_meta(board, &"focus_key", "clear:" + empty)
	if empty_label.text != "%s: no area" % empty:
		return "A discipline with no spaces should read '%s: no area', got '%s'." % [empty, empty_label.text]
	if fit == null or fit.text != "FIT OUT" or clear == null or not clear.disabled:
		return "With no area the row should offer FIT OUT and a disabled CLEAR ONE."
	var fitted: String = _fitted_discipline()
	var more: Button = _find_meta(board, &"focus_key", "fit:" + fitted)
	var clear_fitted: Button = _find_meta(board, &"focus_key", "clear:" + fitted)
	if fitted == "" or more == null or more.text != "FIT OUT ONE MORE" or clear_fitted == null or clear_fitted.disabled:
		return "A fitted discipline should offer FIT OUT ONE MORE and an enabled CLEAR ONE."
	return ""


func test_plan_board_fit_out_uses_a_free_space() -> String:
	return await _with_board(_check_fit_free)


func _check_fit_free(board: PlanBoardUI) -> String:
	GameState.lab_size = 1
	var discipline: String = _empty_discipline()
	if discipline == "" or GameState.lab_fit_problem(discipline) != "":
		return "The medium lab should have a free space for '%s': %s" % [discipline, GameState.lab_fit_problem(discipline)]
	var before: int = GameState.lab_space(discipline)
	board.open()
	var fit: Button = _find_meta(board, &"focus_key", "fit:" + discipline)
	if fit == null:
		return "No FIT OUT button for %s." % discipline
	var refused3: String = await _press(fit)
	if refused3 != "":
		return refused3
	if GameState.lab_space(discipline) != before + 1:
		return "FIT OUT should add one %s space: %d then %d." % [discipline, before, GameState.lab_space(discipline)]
	if board._result_label.text != "The %s area has one more space." % discipline or _color(board._result_label) != PlanBoardUI.TEAL:
		return "FIT OUT should answer in TEAL that the area has one more space, got '%s'." % board._result_label.text
	return ""


func test_plan_board_fit_out_without_a_free_space() -> String:
	return await _with_board(_check_fit_full)


func _check_fit_full(board: PlanBoardUI) -> String:
	if GameState.lab_free_spaces() != 0:
		return "The founding small lab should have no free space, has %d." % GameState.lab_free_spaces()
	var discipline: String = _empty_discipline()
	var expected: String = GameState.lab_fit_problem(discipline)
	if discipline == "" or expected == "":
		return "A full lab should refuse to fit out '%s'." % discipline
	board.open()
	var fit: Button = _find_meta(board, &"focus_key", "fit:" + discipline)
	if fit == null:
		return "No FIT OUT button for %s." % discipline
	var refused4: String = await _press(fit)
	if refused4 != "":
		return refused4
	if board._result_label.text != expected or _color(board._result_label) != PlanBoardUI.AMBER:
		return "A full lab's FIT OUT should show '%s' in AMBER, got '%s'." % [expected, board._result_label.text]
	if GameState.lab_space(discipline) != 0:
		return "A refused FIT OUT should change no area."
	return ""


func test_plan_board_clear_one_names_the_cost() -> String:
	return await _with_board(_check_clear)


func _check_clear(board: PlanBoardUI) -> String:
	# No free refit held, so this takes the paid path.
	GameState.one_use_held.erase(GameState.FARM_HOLDER)
	if GameState.one_use_count(GameState.ONE_USE_REFIT) != 0 or GameState.lab_refit_text().contains("free refit"):
		return "The farm should hold no free refit for the paid path."
	var discipline: String = _fitted_discipline()
	if discipline == "" or GameState.lab_clear_problem(discipline) != "":
		return "A founding area should be clearable: %s" % GameState.lab_clear_problem(discipline)
	var cost: String = GameState.lab_refit_text()
	var before: int = GameState.lab_space(discipline)
	board.open()
	var clear: Button = _find_meta(board, &"focus_key", "clear:" + discipline)
	if clear == null or clear.disabled:
		return "The %s row should have an enabled CLEAR ONE." % discipline
	var refused5: String = await _press(clear)
	if refused5 != "":
		return refused5
	if GameState.lab_space(discipline) != before - 1 or str(GameState.lab_build.get("kind", "")) != "refit":
		return "CLEAR ONE should take a %s space and start the refit, %d then %d, build %s." % [discipline, before, GameState.lab_space(discipline), GameState.lab_build]
	if board._result_label.text != "Clearing one %s space: %s." % [discipline, cost] or _color(board._result_label) != PlanBoardUI.TEAL:
		return "CLEAR ONE should answer in TEAL with the cost '%s', got '%s'." % [cost, board._result_label.text]
	return ""


func test_plan_board_clear_one_names_the_free_refit_it_used() -> String:
	return await _with_board(_check_clear_free_refit)


func _check_clear_free_refit(board: PlanBoardUI) -> String:
	if GameState.one_use_count(GameState.ONE_USE_REFIT) <= 0:
		GameState.give_one_use(GameState.ONE_USE_REFIT, GameState.FARM_HOLDER)
	var held: int = GameState.one_use_count(GameState.ONE_USE_REFIT)
	var cost: String = GameState.lab_refit_text()
	if held <= 0 or not cost.contains("free refit"):
		return "The farm should hold a free refit for this test, the cost reads '%s'." % cost
	var discipline: String = _fitted_discipline()
	board.open()
	var clear: Button = _find_meta(board, &"focus_key", "clear:" + discipline)
	if clear == null or clear.disabled:
		return "The %s row should have an enabled CLEAR ONE." % discipline
	var refused6: String = await _press(clear)
	if refused6 != "":
		return refused6
	if GameState.one_use_count(GameState.ONE_USE_REFIT) != held - 1:
		return "Clearing should use the free refit."
	if board._result_label.text != "Clearing one %s space: %s." % [discipline, cost]:
		return "The answer should name the cost read before the press ('%s'), got '%s'." % [cost, board._result_label.text]
	return ""


func test_plan_board_refused_clear_one_shows_amber() -> String:
	return await _with_board(_check_clear_refused)


func _check_clear_refused(board: PlanBoardUI) -> String:
	var discipline: String = _fitted_discipline()
	if discipline == "":
		return "The founding lab should have a fitted area."
	GameState.lab_build = { "kind": "grow", "size": GameState.lab_size + 1, "done_day": GameClock.get_day_index() + 3 }
	var expected: String = GameState.lab_clear_problem(discipline)
	if expected == "":
		return "With a build running, clearing a %s space should be refused." % discipline
	var spaces_before: int = GameState.lab_space(discipline)
	var free_before: int = GameState.lab_free_spaces()
	var credits_before: int = GameState.credits
	var build_before: Dictionary = GameState.lab_build.duplicate(true)
	board.open()
	var clear: Button = _find_meta(board, &"focus_key", "clear:" + discipline)
	if clear == null or clear.disabled:
		return "CLEAR ONE should stay pressable so the press can say why it is refused."
	var refused: String = await _press(clear)
	if refused != "":
		return refused
	if board._result_label.text != expected or _color(board._result_label) != PlanBoardUI.AMBER:
		return "A refused CLEAR ONE should show '%s' in AMBER, got '%s'." % [expected, board._result_label.text]
	if GameState.lab_space(discipline) != spaces_before or GameState.lab_free_spaces() != free_before:
		return "A refused CLEAR ONE should leave the lab space unchanged."
	if GameState.credits != credits_before or GameState.lab_build != build_before:
		return "A refused CLEAR ONE should cost nothing and leave the build as it was."
	return ""


func test_plan_board_lab_changed_clears_the_answer() -> String:
	return await _with_board(_check_lab_changed)


func _check_lab_changed(board: PlanBoardUI) -> String:
	board.open()
	board._result_label.text = "An old answer."
	GameState.credits += 7
	GameState.lab_changed.emit()
	if board._result_label.text != "":
		return "lab_changed while open should clear the answer, got '%s'." % board._result_label.text
	if not board._size_label.text.contains("You have %s CR" % SP811.integer(GameState.credits)):
		return "lab_changed while open should refresh the funds, got '%s'." % board._size_label.text
	board.hide()
	var shown: String = board._size_label.text
	GameState.credits += 7
	GameState.lab_changed.emit()
	if board.visible or board._size_label.text != shown:
		return "lab_changed while hidden should neither show nor refresh the board."
	return ""


func test_plan_board_keeps_focus_on_the_pressed_button() -> String:
	return await _with_board(_check_focus_kept)


func _check_focus_kept(board: PlanBoardUI) -> String:
	GameState.lab_size = 1
	var discipline: String = _empty_discipline()
	if discipline == "" or GameState.lab_fit_problem(discipline) != "":
		return "The medium lab should have a free space for '%s'." % discipline
	var key: String = "fit:" + discipline
	board.open()
	var old: Button = _find_meta(board, &"focus_key", key)
	if old == null:
		return "No FIT OUT button for %s." % discipline
	old.grab_focus()
	if _focused(board) != old:
		return "The FIT OUT button should take keyboard focus."
	var refused7: String = await _press(old)
	if refused7 != "":
		return refused7
	if is_instance_valid(old) and board._areas_box.is_ancestor_of(old):
		return "The press should rebuild the rows."
	var now: Control = _focused(board)
	if now == null or not board._areas_box.is_ancestor_of(now) or str(now.get_meta(&"focus_key", "")) != key:
		return "After the rebuild, focus should be on the new '%s' button." % key
	return ""


func test_plan_board_open_focuses_the_first_usable_button() -> String:
	return await _with_board(_check_open_focus)


func _check_open_focus(board: PlanBoardUI) -> String:
	board.open()
	if board._grow_button.disabled or _focused(board) != board._grow_button:
		return "With GROW usable, open() should focus it."
	board.hide()
	GameState.lab_size = GameState.lab_sizes().size() - 1
	board.open()
	var first: Button = _first_enabled_row_button(board)
	if not board._grow_button.disabled or first == null:
		return "At the largest size GROW should be disabled and a row button usable."
	if _focused(board) != first:
		return "With GROW disabled, open() should focus the first usable row button ('%s')." % first.text
	return ""


func test_plan_board_cancel_and_close() -> String:
	return await _with_board(_check_board_close)


func _check_board_close(board: PlanBoardUI) -> String:
	var closes: Array[bool] = []
	board.closed.connect(func() -> void: closes.append(true))
	var cancel: InputEventAction = _cancel_event()
	board.open()
	board._unhandled_input(cancel)
	if board.visible or closes.size() != 1:
		return "Cancel should hide the open board and emit closed once (%d)." % closes.size()
	board._unhandled_input(cancel)
	if board.visible or closes.size() != 1:
		return "Cancel on the hidden board should do nothing (%d)." % closes.size()
	var close_button: Button = _find_button(board, "CLOSE")
	if close_button == null:
		return "The board should have a CLOSE button."
	board.open()
	var refused_close: String = await _press(close_button)
	if refused_close != "":
		return refused_close
	if board.visible or closes.size() != 2:
		return "CLOSE should hide the board and emit closed (%d)." % closes.size()
	return ""


# --- Kestrel setup -----------------------------------------------------------------

## One hour into the first flare (as tests/test_kestrel.gd).
func _flare_time() -> float:
	var day: int = int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0))
	return GameClock.elapsed_at_hour(day, DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0) + 1.0)


func _with_kestrel(body: Callable) -> String:
	return await _with_state(_on_kestrel.bind(body))


func _on_kestrel(body: Callable) -> Variant:
	_kestrel_setup()
	var case_ui: KestrelUI = KestrelUI.new()
	_tree().root.add_child(case_ui)
	var out: Variant = await body.call(case_ui)
	case_ui.free()
	return out


## A flare night with Tier 1, the OIRM account (Tier 2) and the sign-off with an
## OIRM-certified Tier 2 standard (Tier 3) all open, every lab-level gate kept,
## money to spend, and nothing of Kestrel's owned yet.
func _kestrel_setup() -> void:
	GameClock.elapsed_days = _flare_time()
	var day: int = GameClock.get_day_index()
	GameState.lab_gates_kept.assign(GameState.all_lab_gate_ids())
	GameState.tier1_unlocked = true
	GameState.traceable_lab = true
	GameState.contract_state = ""
	GameState.credits = 100000
	GameState.crystal_ore = 100
	if not GameState.owned_standards.has(FM3):
		GameState.buy_standard(FM3)
	if not GameState.owned_standards.has(FM3):
		GameState.owned_standards[FM3] = day
	GameState.oirm_calibrate(FM3, day)
	GameState.send_to_oirm(FM3)
	GameState.owned_standards[TW6] = day
	GameState.oirm_calibrate(TW6, day)
	GameState.at_oirm.clear()
	for id: String in GameState.kestrel_catalog():
		GameState.owned_standards.erase(id)
	GameState.credits = 100000
	GameState.crystal_ore = 100


func _catalog() -> Array[String]:
	var ids: Array[String] = []
	for id: String in GameState.kestrel_catalog():
		ids.append(id)
	return ids


func _buyable() -> Array[String]:
	var ids: Array[String] = []
	for id: String in _catalog():
		if not GameState.owned_standards.has(id) and GameState.kestrel_purchase_problem(id) == "":
			ids.append(id)
	return ids


## Why each of Kestrel's standards can't be bought, for failure messages.
func _purchase_problems() -> String:
	var parts: Array[String] = []
	for id: String in _catalog():
		parts.append("%s: '%s'" % [id, GameState.kestrel_purchase_problem(id)])
	return "; ".join(parts)


func _kestrel_row(case_ui: KestrelUI, id: String) -> Button:
	return _find_meta(case_ui._rows, PadPlace.KEY, id)


func _row_ids(case_ui: KestrelUI) -> Array[String]:
	var ids: Array[String] = []
	for child: Node in case_ui._rows.get_children():
		ids.append(str(child.get_meta(PadPlace.KEY, "")))
	return ids


# --- Kestrel tests -----------------------------------------------------------------

func test_kestrel_ui_starts_hidden_in_modal_group() -> String:
	return await _with_kestrel(_check_kestrel_starts_hidden)


func _check_kestrel_starts_hidden(case_ui: KestrelUI) -> String:
	if case_ui.visible:
		return "Kestrel's case should start hidden."
	if not case_ui.is_in_group(QuestsUI.MODAL_GROUP):
		return "Kestrel's case should join the modal group."
	return ""


func test_kestrel_ui_opens_only_on_a_flare_night() -> String:
	return await _with_kestrel(_check_kestrel_open)


func _check_kestrel_open(case_ui: KestrelUI) -> String:
	GameClock.elapsed_days = _flare_time() + 1.0
	if GameState.kestrel_present():
		return "Kestrel should be gone a day after the flare."
	case_ui.open()
	if case_ui.visible:
		return "open() should do nothing when Kestrel is not here."
	GameClock.elapsed_days = _flare_time()
	if not GameState.kestrel_present():
		return "Kestrel should be here on the flare night."
	GameState.credits = 4321
	GameState.crystal_ore = 21
	case_ui.open()
	if not case_ui.visible:
		return "open() on a flare night should show the case."
	var funds: String = "You have %s CR and %s crystal ore." % [SP811.integer(4321), SP811.integer(21)]
	if case_ui._funds.text != funds:
		return "The funds line should read '%s', got '%s'." % [funds, case_ui._funds.text]
	var wanted: Array[String] = _catalog()
	if wanted.is_empty() or _row_ids(case_ui) != wanted:
		return "One row per catalog standard, in order: %s, rows %s." % [wanted, _row_ids(case_ui)]
	return ""


func test_kestrel_ui_owned_and_lab_level_rows() -> String:
	return await _with_kestrel(_check_kestrel_row_texts)


func _check_kestrel_row_texts(case_ui: KestrelUI) -> String:
	GameState.lab_gates_kept.clear()
	GameState.lab_xp = 0
	var noted: String = ""
	for id: String in _catalog():
		if GameState.tier_lab_note(id) != "":
			noted = id
			break
	if noted == "":
		return "With the gates shut at lab XP 0, a Kestrel standard should carry a lab-level note: %s" % _purchase_problems()
	var owned_id: String = ""
	for id: String in _catalog():
		if id != noted:
			owned_id = id
			break
	if owned_id == "":
		return "Kestrel should sell more than one standard."
	GameState.owned_standards[owned_id] = GameClock.get_day_index()
	case_ui.open()
	var owned_row: Button = _kestrel_row(case_ui, owned_id)
	if owned_row == null:
		return "An owned standard should keep its row."
	if not owned_row.disabled or owned_row.text != "%s: on the colony" % GameState.instrument_name(owned_id):
		return "An owned standard's row should be disabled and read 'on the colony', got '%s'." % owned_row.text
	var noted_row: Button = _kestrel_row(case_ui, noted)
	var expected: String = "%s: %s" % [GameState.instrument_name(noted), GameState.tier_lab_note(noted)]
	if noted_row == null or noted_row.text != expected:
		return "A row with a lab-level note should read '%s', got '%s'." % [expected, noted_row.text if noted_row != null else "no row"]
	if noted_row.disabled:
		return "A lab-level row should stay enabled (only owned rows are disabled), so a press can give the reason."
	var credits_before: int = GameState.credits
	var refused_note: String = await _press(noted_row)
	if refused_note != "":
		return refused_note
	noted_row = _kestrel_row(case_ui, noted)
	if case_ui._armed_id != "" or noted_row == null or noted_row.text.begins_with("PRESS AGAIN"):
		return "Pressing a lab-level row should not arm it."
	var note: String = GameState.kestrel_purchase_problem(noted)
	if note == "" or not note.contains(GameState.tier_lab_note(noted)):
		return "The refusal '%s' should carry the tier note '%s'." % [note, GameState.tier_lab_note(noted)]
	if case_ui._result.text != note or _color(case_ui._result) != KestrelUI.AMBER:
		return "The tier note '%s' should show in AMBER, got '%s'." % [note, case_ui._result.text]
	if GameState.owned_standards.has(noted) or GameState.credits != credits_before:
		return "A refused lab-level press should buy nothing."
	return ""


func test_kestrel_ui_buy_takes_two_presses() -> String:
	return await _with_kestrel(_check_kestrel_buy)


func _check_kestrel_buy(case_ui: KestrelUI) -> String:
	var buyable: Array[String] = _buyable()
	if buyable.is_empty():
		return "Kestrel should have a standard to sell: %s" % _purchase_problems()
	var id: String = HM3 if HM3 in buyable else buyable[0]
	var price: String = GameState.standard_price_text(id)
	var credits_before: int = GameState.credits
	case_ui.open()
	var row: Button = _kestrel_row(case_ui, id)
	if row == null:
		return "No row for %s." % id
	var refused8: String = await _press(row)
	if refused8 != "":
		return refused8
	row = _kestrel_row(case_ui, id)
	if case_ui._armed_id != id or row == null or not row.text.begins_with("PRESS AGAIN TO BUY") or not row.text.ends_with("NO CERTIFICATE"):
		return "The first press should arm the row ('PRESS AGAIN TO BUY ... NO CERTIFICATE'), got '%s'." % (row.text if row != null else "no row")
	if GameState.credits != credits_before or GameState.owned_standards.has(id):
		return "The first press should buy nothing."
	var refused9: String = await _press(row)
	if refused9 != "":
		return refused9
	row = _kestrel_row(case_ui, id)
	var spent: int = credits_before - GameState.credits
	if not GameState.owned_standards.has(id):
		return "The second press should buy the %s: %s" % [id, case_ui._result.text]
	if spent <= 0 or not price.contains(SP811.integer(spent)):
		return "The purchase should cost its price %s, spent %d CR." % [price, spent]
	if not case_ui._result.text.begins_with("Bought.") or _color(case_ui._result) != KestrelUI.TEAL:
		return "A purchase should answer 'Bought. ...' in TEAL, got '%s'." % case_ui._result.text
	if row == null or not row.disabled:
		return "The bought standard's row should be disabled."
	return ""


func test_kestrel_ui_arming_moves_to_the_other_row() -> String:
	return await _with_kestrel(_check_kestrel_rearm)


func _check_kestrel_rearm(case_ui: KestrelUI) -> String:
	var buyable: Array[String] = _buyable()
	if buyable.size() < 2:
		return "Kestrel should have two standards to sell: %s" % _purchase_problems()
	var first: String = buyable[0]
	var second: String = buyable[1]
	case_ui.open()
	var first_row: Button = _kestrel_row(case_ui, first)
	if first_row == null:
		return "No row for %s." % first
	var refused10: String = await _press(first_row)
	if refused10 != "":
		return refused10
	if case_ui._armed_id != first:
		return "Pressing %s should arm it." % first
	var second_row: Button = _kestrel_row(case_ui, second)
	if second_row == null:
		return "No row for %s." % second
	var refused11: String = await _press(second_row)
	if refused11 != "":
		return refused11
	first_row = _kestrel_row(case_ui, first)
	second_row = _kestrel_row(case_ui, second)
	if case_ui._armed_id != second or second_row == null or not second_row.text.begins_with("PRESS AGAIN TO BUY"):
		return "Pressing another row should arm it instead."
	if first_row == null or not first_row.text.begins_with("BUY "):
		return "The first row should be disarmed, got '%s'." % (first_row.text if first_row != null else "no row")
	if GameState.owned_standards.has(first) or GameState.owned_standards.has(second):
		return "Arming should buy nothing."
	return ""


func test_kestrel_ui_purchase_problem_does_not_arm() -> String:
	return await _with_kestrel(_check_kestrel_problem)


func _check_kestrel_problem(case_ui: KestrelUI) -> String:
	var catalog: Array[String] = _catalog()
	if catalog.is_empty():
		return "Kestrel should sell something."
	var id: String = catalog[0]
	GameState.credits = 0
	var expected: String = GameState.kestrel_purchase_problem(id)
	if expected == "":
		return "With no credits, buying the %s should have a problem." % id
	case_ui.open()
	var row: Button = _kestrel_row(case_ui, id)
	if row == null:
		return "No row for %s." % id
	var refused12: String = await _press(row)
	if refused12 != "":
		return refused12
	row = _kestrel_row(case_ui, id)
	if case_ui._armed_id != "" or row == null or row.text.begins_with("PRESS AGAIN"):
		return "A press with a purchase problem should not arm the row."
	if case_ui._result.text != expected or _color(case_ui._result) != KestrelUI.AMBER:
		return "The problem '%s' should show in AMBER, got '%s'." % [expected, case_ui._result.text]
	if GameState.owned_standards.has(id) or GameState.credits != 0:
		return "A refused press should change nothing."
	return ""


func test_kestrel_ui_open_resets_arming_and_answer() -> String:
	return await _with_kestrel(_check_kestrel_reopen)


func _check_kestrel_reopen(case_ui: KestrelUI) -> String:
	var buyable: Array[String] = _buyable()
	if buyable.is_empty():
		return "Kestrel should have a standard to sell: %s" % _purchase_problems()
	var id: String = buyable[0]
	case_ui.open()
	var row: Button = _kestrel_row(case_ui, id)
	if row == null:
		return "No row for %s." % id
	var refused13: String = await _press(row)
	if refused13 != "":
		return refused13
	if case_ui._armed_id != id:
		return "The press should arm the row."
	case_ui._result.text = "An old answer."
	case_ui.hide()
	case_ui.open()
	row = _kestrel_row(case_ui, id)
	if case_ui._armed_id != "" or case_ui._result.text != "" or row == null or not row.text.begins_with("BUY "):
		return "open() should disarm the row and clear the answer."
	return ""


func test_kestrel_ui_hides_when_the_flare_ends() -> String:
	return await _with_kestrel(_check_kestrel_flare_ends)


func _check_kestrel_flare_ends(case_ui: KestrelUI) -> String:
	case_ui.open()
	case_ui._process(0.0)
	if not case_ui.visible:
		return "The case should stay open during the flare."
	GameClock.elapsed_days = _flare_time() + 1.0
	case_ui._process(0.0)
	if case_ui.visible:
		return "The case should close once the flare is over."
	return ""


func test_kestrel_ui_cancel_and_close() -> String:
	return await _with_kestrel(_check_kestrel_close)


func _check_kestrel_close(case_ui: KestrelUI) -> String:
	var cancel: InputEventAction = _cancel_event()
	case_ui.open()
	case_ui._unhandled_input(cancel)
	if case_ui.visible:
		return "Cancel should hide the open case."
	case_ui._unhandled_input(cancel)
	if case_ui.visible:
		return "Cancel on the hidden case should do nothing."
	case_ui.open()
	var refused_close: String = await _press(case_ui._close_button)
	if refused_close != "":
		return refused_close
	if case_ui.visible:
		return "CLOSE should hide the case."
	return ""


func test_kestrel_ui_credits_changed_keeps_focus() -> String:
	return await _with_kestrel(_check_kestrel_credits_changed)


func _check_kestrel_credits_changed(case_ui: KestrelUI) -> String:
	case_ui.open()
	var enabled: Array[Button] = []
	for child: Node in case_ui._rows.get_children():
		var button: Button = child as Button
		if button != null and not button.disabled:
			enabled.append(button)
	if enabled.size() < 2:
		return "The test needs two rows that can be pressed."
	var id: String = str(enabled[1].get_meta(PadPlace.KEY))
	enabled[1].grab_focus()
	GameState.credits += 123
	GameState.credits_changed.emit(GameState.credits)
	var funds: String = "You have %s CR and %s crystal ore." % [SP811.integer(GameState.credits), SP811.integer(GameState.crystal_ore)]
	if case_ui._funds.text != funds:
		return "credits_changed should refresh the funds to '%s', got '%s'." % [funds, case_ui._funds.text]
	var now: Control = _focused(case_ui)
	if now == null or not case_ui._rows.is_ancestor_of(now) or str(now.get_meta(PadPlace.KEY, "")) != id:
		return "credits_changed should keep focus on the %s row." % id
	case_ui._close_button.grab_focus()
	GameState.credits += 1
	GameState.credits_changed.emit(GameState.credits)
	if _focused(case_ui) != case_ui._close_button:
		return "With focus on CLOSE, credits_changed should leave it there."
	return ""


func _enabled_rows(case_ui: KestrelUI) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in case_ui._rows.get_children():
		var button: Button = child as Button
		if button != null and not button.disabled:
			out.append(button)
	return out


func test_kestrel_ui_open_focuses_the_first_enabled_row() -> String:
	return await _with_kestrel(_check_kestrel_open_focus)


func _check_kestrel_open_focus(case_ui: KestrelUI) -> String:
	var catalog: Array[String] = _catalog()
	if catalog.size() < 2:
		return "Kestrel should sell more than one standard."
	case_ui.open()
	var first: Button = _enabled_rows(case_ui)[0] if not _enabled_rows(case_ui).is_empty() else null
	if first == null or _focused(case_ui) != first:
		return "open() should focus the first enabled row."
	case_ui.hide()
	GameState.owned_standards[catalog[0]] = GameClock.get_day_index()
	case_ui.open()
	var now: Button = _enabled_rows(case_ui)[0] if not _enabled_rows(case_ui).is_empty() else null
	if now == null or now.get_meta(PadPlace.KEY) == catalog[0] or _focused(case_ui) != now:
		return "With the first standard owned, open() should focus the first enabled row, not the owned one."
	case_ui.hide()
	for id: String in catalog:
		GameState.owned_standards[id] = GameClock.get_day_index()
	case_ui.open()
	if not _enabled_rows(case_ui).is_empty():
		return "With every standard owned, every row should be disabled."
	if _focused(case_ui) != _sling_row(case_ui, GameState.kestrel_spiders()[0]):
		return "With every standard owned, open() should focus the first sling."
	case_ui.hide()
	for id: String in GameState.kestrel_spiders():
		GameState.catch_species(id)
	case_ui.open()
	if _focused(case_ui) != case_ui._close_button:
		return "With every row disabled, open() should focus CLOSE."
	return ""


func _sling_row(case_ui: KestrelUI, id: String) -> Button:
	return _find_meta(case_ui._spider_rows, PadPlace.KEY, id)


func test_kestrel_ui_sells_a_sling_with_two_presses() -> String:
	return await _with_kestrel(_check_kestrel_sling)


func _check_kestrel_sling(case_ui: KestrelUI) -> String:
	var id: String = GameState.kestrel_spiders()[0]
	GameState.enclosures.erase(id)
	GameState.lab_gates_kept.clear()
	GameState.lab_xp = 0
	case_ui.open()
	var note: String = GameState.kestrel_spider_note(id)
	if note == "" or not _sling_row(case_ui, id).text.ends_with(note):
		return "Below its lab level the sling's row should say so, got '%s'." % _sling_row(case_ui, id).text
	var refused: String = await _press(_sling_row(case_ui, id))
	if refused != "" or GameState.is_caught(id) or case_ui._result.text != GameState.kestrel_spider_problem(id):
		return "Pressing it should give the reason and sell nothing: '%s' %s" % [case_ui._result.text, refused]
	GameState.lab_gates_kept.assign(GameState.all_lab_gate_ids())
	case_ui.open()
	var left: int = GameState.credits - GameState.kestrel_spider_credits(id)  # the sale itself moves the next price
	refused = await _press(_sling_row(case_ui, id))
	if refused != "" or GameState.is_caught(id) or not _sling_row(case_ui, id).text.begins_with("PRESS AGAIN TO BUY"):
		return "The first press should arm the row and buy nothing: '%s' %s" % [_sling_row(case_ui, id).text, refused]
	refused = await _press(_sling_row(case_ui, id))
	if refused != "" or not GameState.is_caught(id) or GameState.credits != left:
		return "The second press should buy the sling: '%s' %s" % [case_ui._result.text, refused]
	if not _sling_row(case_ui, id).disabled or _color(case_ui._result) != KestrelUI.TEAL or not case_ui._result.text.contains("tank"):
		return "The bought sling's row should be disabled and the answer say where it is: '%s'." % case_ui._result.text
	return ""


func test_kestrel_ui_focus_after_a_purchase() -> String:
	return await _with_kestrel(_check_kestrel_focus_after_buy)


func _check_kestrel_focus_after_buy(case_ui: KestrelUI) -> String:
	var buyable: Array[String] = _buyable()
	if buyable.is_empty():
		return "Kestrel should have a standard to sell: %s" % _purchase_problems()
	var id: String = buyable[0]
	case_ui.open()
	var row: Button = _kestrel_row(case_ui, id)
	if row == null:
		return "No row for %s." % id
	var refused: String = await _press(row)
	if refused != "":
		return refused
	row = _kestrel_row(case_ui, id)
	refused = await _press(row)
	if refused != "":
		return refused
	if not GameState.owned_standards.has(id):
		return "The second press should buy the %s: %s" % [id, case_ui._result.text]
	var now: Control = _focused(case_ui)
	if now == null:
		return "After a purchase, focus should not be lost."
	var button: Button = now as Button
	if button == null or button.disabled:
		return "After a purchase, focus should be on an enabled control, not the bought row."
	if button != case_ui._close_button and (not case_ui._rows.is_ancestor_of(button) or str(button.get_meta(PadPlace.KEY, "")) == id):
		return "After a purchase, focus should be on another row or CLOSE."
	return ""


func test_kestrel_ui_second_press_refuses_when_credits_drop() -> String:
	return await _with_kestrel(_check_kestrel_credits_drop)


func _check_kestrel_credits_drop(case_ui: KestrelUI) -> String:
	var buyable: Array[String] = _buyable()
	if buyable.is_empty():
		return "Kestrel should have a standard to sell: %s" % _purchase_problems()
	var id: String = buyable[0]
	case_ui.open()
	var row: Button = _kestrel_row(case_ui, id)
	if row == null:
		return "No row for %s." % id
	var refused: String = await _press(row)
	if refused != "":
		return refused
	if case_ui._armed_id != id:
		return "The first press should arm the row."
	GameState.credits = 0
	var expected: String = GameState.kestrel_purchase_problem(id)
	if expected == "":
		return "With no credits, buying the %s should have a problem." % id
	row = _kestrel_row(case_ui, id)
	refused = await _press(row)
	if refused != "":
		return refused
	row = _kestrel_row(case_ui, id)
	if case_ui._armed_id != "" or row == null or row.text.begins_with("PRESS AGAIN"):
		return "A second press that is refused should disarm the row."
	if case_ui._result.text != expected or _color(case_ui._result) != KestrelUI.AMBER:
		return "The refusal '%s' should show in AMBER, got '%s'." % [expected, case_ui._result.text]
	if GameState.owned_standards.has(id) or GameState.credits != 0:
		return "A refused second press should buy nothing."
	return ""


func test_kestrel_ui_credits_changed_while_hidden() -> String:
	return await _with_kestrel(_check_kestrel_hidden_signal)


func _check_kestrel_hidden_signal(case_ui: KestrelUI) -> String:
	if case_ui.visible:
		return "Kestrel's case should start hidden."
	var funds_before: String = case_ui._funds.text
	var rows_before: int = case_ui._rows.get_child_count()
	GameState.credits += 55
	GameState.credits_changed.emit(GameState.credits)
	GameState.ore_changed.emit(GameState.crystal_ore)
	if case_ui.visible:
		return "credits_changed while hidden should not show the case."
	if case_ui._funds.text != funds_before or case_ui._rows.get_child_count() != rows_before:
		return "credits_changed while hidden should not refresh the case."
	return ""
