extends RefCounted
## What a player can see and do without opening DETAILS, including on a guest bench.

signal host_reply

const Glitch: GDScript = preload("res://tests/test_bench_glitches.gd")
const Evidence: GDScript = preload("res://tests/test_lost_evidence.gd")
const HYGRO: String = Glitch.HYGRO
const PROBE: String = "soil_probe"


func _at(body: Callable) -> String:
	var remote: Callable = FarmCommands.remote
	var problem: String = await Glitch.new()._at_bench(func() -> void:
		GameState.hygrometer.error = 0.0, body)
	FarmCommands.remote = remote
	return problem


func test_first_grade_warning_is_visible_with_details_closed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		bench.open(PROBE)
		if bench._details.is_visible_in_tree() or not bench._grade_line.is_visible_in_tree():
			return "The first calibration warning must be on the main bench."
		if not bench._grade_line.text.contains("sets its grade for good"):
			return "The warning lost the consequence: " + bench._grade_line.text
		return "")


func test_overhaul_offer_price_and_payment_are_visible_with_details_closed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.calibrate(PROBE)
		GameState.credits = 800
		bench.open(PROBE)
		if bench._details.is_visible_in_tree() or not bench._overhaul.is_visible_in_tree():
			return "No overhaul offer on the main bench."
		bench._overhaul.pressed.emit()
		if bench._details.is_visible_in_tree() or not bench._pay.is_visible_in_tree() \
				or not bench._pay.text.contains("800 CR") or GameState.credits != 800:
			return "The price must be visible before payment."
		bench._pay.pressed.emit()
		if GameState.credits != 0 or bench._details.is_visible_in_tree() or not bench._grade_line.is_visible_in_tree() \
				or not bench._grade_line.text.contains("Overhaul paid"):
			return "The paid chance must stay visible."
		return "")


func test_overdue_standard_and_untraceable_result_are_visible_with_details_closed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.get_sensor(Glitch.CHAMBER).cal_due_day = Glitch.DAY - 1
		bench.open(HYGRO)
		if bench._details.is_visible_in_tree() or not bench._warning.is_visible_in_tree() \
				or not bench._warning.text.to_lower().contains("overdue"):
			return "No overdue warning before adjustment: " + bench._warning.text
		await bench._on_calibrate_pressed()
		if bench._details.is_visible_in_tree() or not bench._summary.is_visible_in_tree() \
				or not bench._summary.text.to_upper().contains("NOT TRACEABLE"):
			return "The adjustment lost its verdict: " + bench._summary.text
		return "")


func test_as_found_risk_is_visible_with_details_closed() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var canvas: Vector2i = root.content_scale_size
	var scale: float = root.content_scale_factor
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_factor = 1.25
	var problem: String = await Evidence.new()._at_bench(func(bench: CalBenchUI) -> String:
		GameState.get_sensor(Evidence.CONTROLLER).cal_due_day = GameClock.get_day_index() - 1
		bench.open(Evidence.GAUGE)
		if bench._details.is_visible_in_tree() or not bench._warning.is_visible_in_tree() \
				or not bench._warning.text.contains(Evidence.WARNING):
			return "The risk of losing evidence is hidden: " + bench._warning.text
		bench._open_tween.custom_step(1.0)
		for expanded: bool in [false, true]:
			if expanded:
				bench._details_button.pressed.emit()
			await _settle()
			var outside: String = preload("res://tests/test_text_size.gd").new()._outside(bench)
			if outside != "" or (expanded and bench._details.size.y < 60):
				return "At risk, expanded %s, scroll %s: %s" % [expanded, bench._details.size, outside]
		return "")
	root.content_scale_factor = scale
	root.content_scale_size = canvas
	return problem


func test_guest_refusal_reason_is_visible_with_details_closed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
			return {"refused": true, "reason": "Standard tagged by host."}
		await bench._on_calibrate_pressed()
		if bench._details.is_visible_in_tree() or not bench._summary.is_visible_in_tree() \
				or not bench._summary.text.contains("REFUSED: Standard tagged by host."):
			return "Missing host refusal: " + bench._summary.text
		return "")


func test_guest_lost_reply_reason_is_visible_with_details_closed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			return null
		await bench._on_calibrate_pressed()
		if bench._details.is_visible_in_tree() or not bench._summary.is_visible_in_tree() \
				or not bench._summary.text.contains(FarmCommands.MAYBE_DONE_TEXT):
			return "Missing advice after a lost reply: " + bench._summary.text
		return "")


func test_details_preserve_selection_and_frozen_reading_while_guest_awaits_host() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
			await host_reply
			return {"refused": true, "reason": "Host still has the gauge."}
		var reading: String = bench._found_value.text
		var needle: float = bench._found_meter.value
		bench._calibrate_button.pressed.emit()
		GameState.hygrometer.error += 25.0
		var problem: String = ""
		for expanded: bool in [true, false]:
			bench._details_button.pressed.emit()
			if not FarmCommands._waiting or bench._details.is_visible_in_tree() != expanded:
				problem = "DETAILS did not toggle during a pending request."
			if bench._current_id != HYGRO or bench._found_value.text != reading or bench._found_meter.value != needle:
				problem = "Opening or closing DETAILS took another reading or changed instruments."
		# Release the request even on failure so the next guest can use the bench.
		host_reply.emit()
		if problem != "":
			return problem
		if FarmCommands._waiting or not bench._summary.is_visible_in_tree() \
				or not bench._summary.text.contains("Host still has the gauge."):
			return "The host's answer was discarded: " + bench._summary.text
		return "")


func test_close_while_waiting_discards_a_late_reply() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
			await host_reply
			return {"refused": true, "reason": "Old answer."}
		for key: String in ["close", "escape", "pad"]:
			bench.open(HYGRO)
			bench._calibrate_button.pressed.emit()
			if key == "close":
				bench._close_button.pressed.emit()
			elif key == "pad":
				preload("res://tests/test_panel_pad.gd").new()._pad(JOY_BUTTON_B)
			else:
				var cancel := InputEventKey.new()
				cancel.keycode = KEY_ESCAPE
				cancel.pressed = true
				bench.get_viewport().push_input(cancel)
			var closed: bool = not bench.visible
			bench.open(PROBE)
			host_reply.emit()
			if not closed or "Old answer" in bench._summary.text or bench._current_id != PROBE:
				return "A late answer crossed visits after " + key
		return "")


func test_first_open_shows_the_reading_and_one_main_action() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		for control: Control in [bench._instrument_option, bench._found_value, bench._found_band, bench._found_meter,
				bench._calibrate_button, bench._summary, bench._details_button, bench._close_button]:
			if not control.is_visible_in_tree():
				return "Missing on opening: " + control.name
		if not bench._instrument_option.has_focus() or not bench._found_meter.show_needle or bench._summary.text.is_empty():
			return "Start on the picker with the reading and a next step."
		if bench._left_col.is_visible_in_tree() or bench._details_button.text != "DETAILS":
			return "No empty second reading on opening."
		var extra: Array[Control] = [bench._mpe_label, bench._standard_label, bench._chain_row, bench._result_label,
			bench._careful_check, bench._game_option, bench._game_name_label, bench._master_audit_button, bench._send_core_button]
		for control: Control in extra:
			if control.is_visible_in_tree() or not bench._details.is_ancestor_of(control):
				return "Expected inside DETAILS: " + control.name
		await bench._on_calibrate_pressed()
		if not bench._left_value.is_visible_in_tree() or not bench._left_meter.show_needle or bench._summary.text == bench._result_label.text:
			return "Show the new reading and a separate short verdict."
		return "")


func test_stage_default_is_fixed_for_a_visit_and_each_players_choice_wins() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.oirm_trips.append({"standard_id": "reference_gauge"})
		GameState.oirm_changed.emit()
		if bench._details.visible:
			return "The stage changed during a visit."
		bench.close()
		bench.open()
		if not bench._details.visible:
			return "An OIRM account should open the numbers."
		bench._details_button.pressed.emit()
		MinigameSettings._file = null
		bench.close()
		bench.open()
		if bench._details.visible or not MinigameSettings.bench_details("another_player", true):
			return "The closed choice belongs to this player."
		GameState.oirm_trips.pop_back()
		bench._details_button.pressed.emit()
		MinigameSettings._file = null
		bench.close()
		bench.open()
		return "" if bench._details.visible else "An open choice wins on a new farm too.")


func test_details_advertises_new_services_and_moves_focus_before_hiding() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.ice_cores_held = 1
		GameState.oirm_changed.emit()
		GameState.lab_xp = GameState.xp_for_level(52)
		GameState.credibility = 90
		GameState.clean_audit_streak = GameState.MASTER_AUDIT_CLEAN_STREAK
		GameState.quests_changed.emit()
		if not bench._detail_hint.is_visible_in_tree() or not "ice core" in bench._detail_hint.text or not "master audit" in bench._detail_hint.text:
			return "Missing service hint: " + bench._detail_hint.text
		bench._details_button.pressed.emit()
		bench._game_option.grab_focus()
		bench._details_button.pressed.emit()
		return "" if bench._details_button.has_focus() else "Focus was left in DETAILS.")


func _job() -> String:
	var job: Dictionary = preload("res://tests/test_jobs.gd").new()._template(GameState, "lin_soil_probe")
	job.merge({"job_id": "J1", "due_day": Glitch.DAY + 1}, true)
	GameState.active_jobs.append(job)
	return CalBenchUI.JOB_PREFIX + "J1"


func test_pad_paths_only_reach_visible_controls() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.ice_cores_held = 1
		for id: String in [HYGRO, Glitch.CHAMBER, _job()]:
			bench.open(id)
			for expanded: bool in [false, true, false]:
				if expanded != bench._details.visible:
					bench._details_button.pressed.emit()
				for node: Node in bench.get_node("Panel").find_children("*", "BaseButton", true, false):
					var key := node as BaseButton
					if not key.is_visible_in_tree() or key.focus_mode == Control.FOCUS_NONE:
						continue
					for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
						var path: NodePath = key.get_focus_neighbor(side)
						var target := key.get_node_or_null(path) as Control
						if target == null or not target.is_visible_in_tree() or target.focus_mode == Control.FOCUS_NONE:
							return "%s from %s toward %s points outside the visible controls." % [id, key.name, path]
				var main: Button = bench._calibrate_button if id != Glitch.CHAMBER else bench._send_button
				if main.get_node(main.focus_neighbor_right) != bench._close_button or bench._close_button.get_node(bench._close_button.focus_neighbor_left) != main:
					return "Keep the main action and CLOSE together for " + id
		return "")


func _settle() -> void:
	for frame: int in 6:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_mouse_keyboard_and_pad_toggle_and_a_held_stick_does_not_move_the_picker() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		var root: Window = bench.get_tree().root
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 1.0
		bench.close()
		root.push_input(stick)
		bench.open()
		root.push_input(stick)
		stick.axis_value = 0.0
		root.push_input(stick)
		await _settle()
		if not bench._instrument_option.has_focus():
			return "The stick was held when the bench opened."
		var key: Button = bench._details_button
		var point: Vector2 = key.get_global_transform_with_canvas() * (key.size * 0.5)
		var move := InputEventMouseMotion.new()
		move.position = point
		root.push_input(move, true)
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = point
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			root.push_input(click, true)
		if not bench._details.visible or key.text != "LESS":
			return "Mouse did not open DETAILS at %s over %s." % [point, root.gui_get_hovered_control()]
		key.grab_focus()
		for down: bool in [true, false]:
			var enter := InputEventKey.new()
			enter.keycode = KEY_ENTER
			enter.pressed = down
			root.push_input(enter)
		if bench._details.visible:
			return "Enter did not close DETAILS."
		preload("res://tests/test_panel_pad.gd").new()._pad(JOY_BUTTON_A)
		return "" if bench._details.visible else "A did not open DETAILS.")


func test_the_loom_uses_the_same_view_without_jobs() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		bench.close()
		var job: String = _job()
		var loom := LoomUI.new()
		loom.bench_ui = bench
		bench.get_tree().root.add_child(loom)
		loom.open()
		loom._calibrate(HYGRO)
		var simple: bool = bench.visible and not bench._details.visible and bench._instrument_option.has_focus()
		bench._details_button.pressed.emit()
		var remote: bool = bench._details.is_visible_in_tree() and bench.instruments_only and not bench._ids.has(job)
		bench.close()
		loom.free()
		bench.open()
		return "" if simple and remote and bench._ids.has(job) and bench._details.visible else "Wrong Loom visit or return.")


func test_long_verdict_fits_and_refresh_keeps_focus_and_scroll() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var scale: float = root.content_scale_factor
	var canvas: Vector2i = root.content_scale_size
	var window: Vector2i = root.size
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	var problem: String = await _at(func(bench: CalBenchUI) -> String:
		var job: String = _job()
		for factor: float in GameSettings.TEXT_SIZES:
			root.content_scale_factor = factor
			for id: String in [HYGRO, Glitch.CHAMBER, job]:
				bench.open(id)
				bench._open_tween.custom_step(1.0)
				if id == HYGRO:
					await bench._on_calibrate_pressed()
					bench._result_label.text = "A long verdict that goes on. ".repeat(12)
				var height: float = 0.0
				var font_size: int = 0
				for expanded: bool in [false, true]:
					if expanded != bench._details.visible:
						bench._details_button.pressed.emit()
					await _settle()
					var outside: String = preload("res://tests/test_text_size.gd").new()._outside(bench)
					if outside != "":
						return "%s at %s, details %s: %s" % [id, factor, expanded, outside]
					if not expanded:
						height = bench._found_meter.size.y
						font_size = bench._found_value.get_theme_font_size(&"font_size")
						continue
					if height <= bench._found_meter.size.y or font_size <= bench._found_value.get_theme_font_size(&"font_size"):
						return "%s at %s should shrink from %s and %s, got %s and %s." % [id, factor, height, font_size, bench._found_meter.size.y, bench._found_value.get_theme_font_size(&"font_size")]
					if bench._details.size.y < 60 or bench._result_label.get_visible_line_count() < bench._result_label.get_line_count():
						return "%s at %s needs room to scroll, got %s." % [id, factor, bench._details.size]
					if bench._details.scroll_vertical != 0:
						return "A fresh visit must start at the first line of DETAILS."
					if bench._details.get_v_scroll_bar().visible:
						bench._details_button.grab_focus()
						preload("res://tests/test_panel_pad.gd").new()._pad(JOY_BUTTON_DPAD_DOWN)
						if bench._details.scroll_vertical <= 0:
							return "Down from LESS must scroll through the readings."
					bench._game_option.grab_focus()
					await _settle()
					var scroll: int = bench._details.scroll_vertical
					GameState.quests_changed.emit()
					await _settle()
					if not bench._game_option.has_focus() or bench._details.scroll_vertical != scroll:
						return "A background refresh moved the page."
		return "")
	root.content_scale_factor = scale
	root.content_scale_size = canvas
	root.size = window
	return problem
