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


func test_nonfinite_uncertainties_show_no_value() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		for value: float in [NAN, INF, -INF]:
			if bench._unsigned_precise(GameState.hygrometer, value) != "--":
				return "An invalid uncertainty should show a missing reading."
		return "")


func test_first_grade_warning_is_visible_with_details_closed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		bench.open(PROBE)
		if bench._details.is_visible_in_tree() or not bench._grade_line.is_visible_in_tree():
			return "The first calibration warning must be on the main bench."
		if not bench._grade_line.text.contains("Only a paid overhaul can improve it."):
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
				or not bench._grade_line.text.contains("the try you paid for is used up without a score"):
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


func test_another_players_calibration_updates_the_open_reading() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		var sensor: DriftingSensor = GameState.get_sensor(HYGRO)
		var standard: DriftingSensor = GameState.get_sensor(Glitch.CHAMBER)
		standard.error = 0.0
		sensor.error = 25.0
		bench.open(HYGRO)
		var before: String = bench._found_value.text
		bench._calibrate_button.grab_focus()
		var record: Dictionary = GameState.calibrate(HYGRO, "player_2")
		var now: float = sensor.error - standard.error
		if not record.has("as_left") or bench._found_value.text == before or bench._found_value.text != sensor.format_value(now) \
				or not is_equal_approx(bench._found_meter.value, now):
			return "The open bench kept the old reading after another player adjusted it."
		if not bench._calibrate_button.disabled or not bench._instrument_option.has_focus():
			return "The old button could run another calibration."
		bench._on_row_picked(bench._ids.find(HYGRO))
		return "" if not bench._calibrate_button.disabled else "Picking the unit again should start a new check.")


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


func _job(template: String = "lin_soil_probe") -> String:
	var job: Dictionary = preload("res://tests/test_jobs.gd").new()._template(GameState, template)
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


func _short(bench: CalBenchUI) -> String:
	for text: String in [bench._summary.text] + Array(bench._warning.text.split("\n")):
		if text.length() > 60:
			return "Too long for the simple view (%d): %s" % [text.length(), text]
	return ""


func test_a_reopened_row_says_in_one_short_line_what_matters() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.calibrate(HYGRO)
		var clean: Dictionary = GameState.last_cal_records[HYGRO].duplicate(true)
		bench.open(HYGRO)
		if not bench._summary.text.begins_with("Calibrate to check") or bench._warning.visible:
			return "A clean pass keeps the next step: %s / %s" % [bench._summary.text, bench._warning.text]
		var cases: Array[Array] = [
			["failed", {"result": CalUncertainty.FAIL, "as_found_in_tolerance": false, "as_left": 99.0}, "summary"],
			["too close", {"result": CalUncertainty.INDETERMINATE}, "summary"],
			["suspect", {"suspect": true}, "warning"],
			["not traceable", {"traceable": false, "standard_problem": "overdue"}, "warning"],
			["not traceable", {"standard_overdue": true}, "warning"]]
		for row: Array in cases:
			GameState.last_cal_records[HYGRO] = clean.merged(row[1], true)
			bench.open(HYGRO)
			var where: Label = bench._summary if row[2] == "summary" else bench._warning
			if not where.is_visible_in_tree() or not where.text.to_lower().contains(row[0]) or _short(bench) != "":
				return "%s should show on the main bench: %s / %s %s" % [row[0], bench._summary.text, bench._warning.text, _short(bench)]
			if bench._summary.text == bench._result_label.text or bench._result_label.is_visible_in_tree():
				return "The line must not repeat the full record text."
			if where == bench._warning and bench._warning.get_theme_color(&"font_color") != PaperTheme.WARN:
				return "Warnings take the warning ink."
		GameState.last_cal_records[HYGRO] = clean
		GameState.set_tag_out(HYGRO, true)
		GameState.get_sensor(HYGRO).cal_due_day = GameClock.get_day_index() - 1
		bench.open(HYGRO)
		var said: String = bench._warning.text.to_lower()
		GameState.set_tag_out(HYGRO, false)
		if not said.contains("tagged") or not said.contains("overdue") or _short(bench) != "":
			return "Tagged and overdue must show: %s" % said
		return "")


func test_simple_line_follows_the_result_and_the_full_text_agrees() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.get_sensor(Glitch.CHAMBER).error = 0.0
		var sensor: DriftingSensor = GameState.get_sensor(HYGRO)
		var middle: float = (bench._limit + sensor.mpe) * 0.5
		for row: Array in [[25.0, "set it right", "FAIL"], [middle, "Too close", "INDETERMINATE"], [0.0, "Passed", "PASS"]]:
			sensor.error = row[0]
			bench.open(HYGRO)
			await bench._on_calibrate_pressed()
			if not bench._summary.text.contains(row[1]) or not bench._result_label.text.contains(row[2]) \
					or not bench._left_col.is_visible_in_tree():
				return "%s: %s / %s" % [row[1], bench._summary.text, bench._result_label.text]
			if row[2] == "FAIL" and bench._verdict_sticker._kind != &"care":
				return "Setting a wrong instrument right should not get a red cross, got %s." % bench._verdict_sticker._kind
		# A new row after a result starts clean.
		bench._on_row_picked(bench._ids.find(PROBE))
		if bench._left_col.visible or bench._calibrated or bench._summary.text.begins_with("Passed"):
			return "The result of the last row stayed: " + bench._summary.text
		return "")


func test_the_bench_sends_the_standard_it_showed_before_the_tag() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		bench.open(_job("kestrel_tire_gauge"))
		var job: Dictionary = GameState.active_job("J1")
		var shown: String = GameState.job_bench_standard(job)
		if GameState.set_tag_out(shown, true) != "" or GameState.job_bench_standard(job) == "":
			return "The pressure job needs a second standard after the tag."
		await bench._on_calibrate_pressed()
		if GameState.active_job("J1").is_empty() or not bench._summary.text.contains("standard changed"):
			return "The bench did not warn about the replacement: " + bench._summary.text
		var next: String = GameState.job_bench_standard(job)
		return "" if GameState.instrument_name(next, true) in bench._standard_label.text else "The job still shows the tagged standard.")


func test_job_done_and_sent_to_oirm_say_the_same_in_both_texts() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		bench.open(_job())
		await bench._on_calibrate_pressed()
		if bench._summary.text == "" or bench._summary.text != bench._result_label.text or "REFUSED" in bench._summary.text:
			return "Job done: %s / %s" % [bench._summary.text, bench._result_label.text]
		bench.open(Glitch.CHAMBER)
		await bench._on_send_pressed()
		if not bench._summary.text.contains("OIRM") or not bench._result_label.text.contains("OIRM"):
			return "Sent: %s / %s" % [bench._summary.text, bench._result_label.text]
		return "")


func test_web_brushed_says_so_without_hiding_a_refusal() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.get_sensor(HYGRO).cal_due_day = GameClock.get_day_index() - 8
		bench.open(HYGRO)
		if bench._glitch_layer.web_id != HYGRO:
			return "Needs a web."
		await bench._on_calibrate_pressed()
		if bench._summary.text != CalBenchUI.BRUSHED_SUMMARY or not bench._result_label.text.contains("You brushed the web off."):
			return "Brushed: %s / %s" % [bench._summary.text, bench._result_label.text]
		GameClock.elapsed_days += 1.0
		bench.open(HYGRO)
		GameState.set_tag_out(Glitch.CHAMBER, true)
		bench._brush_web()
		var reason: String = GameState.bench_problem(HYGRO)
		return "" if reason != "" and bench._summary.text == reason else "A refusal was overwritten: " + bench._summary.text)


func test_a_tagged_chamber_blocks_the_first_reading_and_game_until_lifted() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.cal_log.clear()
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		if not bench._zero_game_due(HYGRO) or GameState.set_tag_out(Glitch.CHAMBER, true) != "":
			return "Needs a first check and a tagged chamber."
		bench.open(HYGRO)
		if not bench._calibrate_button.disabled or bench._zero_game_due(HYGRO) or bench._game_name_label.visible:
			return "A blocked row still offers a calibration or a game."
		if bench._found_value.text != "--" or bench._found_meter.show_needle or not bench._summary.text.contains(TagOut.TAG):
			return "Show the tag instead of a reading: " + bench._summary.text
		bench._calibrate_button.pressed.emit()
		if bench._game_is_up() or not GameState.cal_log.is_empty():
			return "A blocked press started the game or calibrated the unit."
		GameState.set_tag_out(Glitch.CHAMBER, false)
		if bench._calibrate_button.disabled or not bench._zero_game_due(HYGRO) or not bench._found_meter.show_needle:
			return "Lifting the tag should restore the open row and first game."
		return "")


func test_lifting_a_tag_restores_the_reading_and_keeps_the_ice_core_result() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.ice_cores_held = 1
		GameState.lab_xp = GameState.xp_for_level(GameState.lab_gate_level("oirm_account"))
		GameState.credits = GameState.ice_core_oirm_fee()
		GameState.set_tag_out(Glitch.CHAMBER, true)
		bench.open(HYGRO)
		if not bench._calibrate_button.disabled or bench._found_value.text != "--":
			return "The tagged chamber should block the reading."
		await bench._on_send_core_pressed()
		var sent: String = bench._summary.text
		if not sent.begins_with("ICE CORE SENT") or bench._result_label.text != sent:
			return "Needs a sent core: " + sent
		var reason: String = GameState.bench_problem(HYGRO)
		if not bench._warning.is_visible_in_tree() or not bench._warning.text.contains(reason):
			return "The core result hid why Calibrate is disabled."
		GameState.set_tag_out(Glitch.CHAMBER, false)
		if bench._calibrate_button.disabled or bench._found_value.text == "--" or not bench._found_meter.show_needle:
			return "Lifting the tag did not restore calibration and the reading."
		if bench._warning.text.contains(reason):
			return "The old reason stayed after the tag came off."
		GameState.set_tag_out(Glitch.CHAMBER, true)
		if not bench._calibrate_button.disabled or not bench._warning.is_visible_in_tree() or not bench._warning.text.contains(reason):
			return "A new tag disabled Calibrate without explaining why."
		return "" if bench._summary.text == sent and bench._result_label.text == sent else "The ice core result was lost.")


func test_a_blocked_job_keeps_its_reason_after_an_ice_core_refusal_and_send() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.ice_cores_held = 1
		GameState.lab_xp = GameState.xp_for_level(GameState.lab_gate_level("oirm_account"))
		var row: String = _job()
		var job: Dictionary = GameState.active_job("J1")
		var standard: String = GameState.job_bench_standard(job)
		GameState.at_oirm[standard] = Glitch.DAY + 1
		bench.open(row)
		var reason: String = GameState.job_bench_problem(job)
		if reason == "" or not bench._calibrate_button.disabled or bench._summary.text != reason:
			return "The missing standard should block the customer job."
		for result: String in ["NOT SENT", "ICE CORE SENT"]:
			GameState.credits = 0 if result == "NOT SENT" else GameState.ice_core_oirm_fee()
			await bench._on_send_core_pressed()
			if not bench._summary.text.begins_with(result) or bench._result_label.text != bench._summary.text:
				return "Expected %s on the job row, got %s." % [result, bench._summary.text]
			if not bench._calibrate_button.disabled or not bench._warning.is_visible_in_tree() or not bench._warning.text.contains(reason):
				return result + " hid why the customer job was blocked."
		GameState.at_oirm.erase(standard)
		GameState.oirm_changed.emit()
		if bench._calibrate_button.disabled or bench._warning.text.contains(reason):
			return "The customer job still looks blocked after the standard returned."
		return "")


func test_guest_clock_blocks_and_restores_the_reading_without_erasing_a_refusal() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		FarmCommands.guest = true
		var waits: bool = GameClock.morning_waits
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Glitch.DAY, 5.9)
		GameClock.guest_time_shown.emit()
		var blocked: bool = bench._calibrate_button.disabled and bench._found_value.text == "--" \
			and bench._summary.text == GameState.NO_TIME_TONIGHT
		bench._show_refusal("NOT BOOKED: ", {"reason": "Already booked."})
		GameState.ice_cores_held = 1
		GameState.drop_pod_present = false
		bench._show_send_core()
		var back: int = bench._core_quote[1]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Glitch.DAY + 1, 6.0)
		GameClock.guest_time_shown.emit()
		GameClock.morning_waits = waits
		if bench._core_quote != GameState.ice_core_quote() or not bench._send_core_button.text.contains("back day %d" % (back + 1)):
			return "The new morning still offers yesterday's ice core trip."
		if not blocked or bench._calibrate_button.disabled or not bench._found_meter.show_needle:
			return "The guest bench should reopen at 06:00."
		return "" if bench._summary.text == "NOT BOOKED: Already booked." and bench._result_label.text == bench._summary.text \
			else "The morning erased the refusal.")


func test_the_line_is_read_again_when_the_reason_clears_and_never_over_a_result() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		GameState.set_tag_out(Glitch.CHAMBER, true)
		bench.open(HYGRO)
		var reason: String = bench._summary.text
		if reason.begins_with("Calibrate") or reason != GameState.bench_problem(HYGRO):
			return "Needs a refusal: " + reason
		bench._calibrate_button.text = "MARK"
		GameState.tagged_instruments.erase(Glitch.CHAMBER)
		GameState.oirm_changed.emit()
		if not bench._summary.text.begins_with("Calibrate to check") or bench._calibrate_button.text != "MARK":
			return "Stale or reselected: %s / %s" % [bench._summary.text, bench._calibrate_button.text]
		# The same on a day change.
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Glitch.DAY, 5.9)
		bench.open(HYGRO)
		var late: String = bench._summary.text
		GameClock.elapsed_days += 0.5
		GameClock.time_advanced.emit(0.5)
		GameClock.morning_waits = false
		if late != GameState.NO_TIME_TONIGHT or bench._summary.text == late:
			return "Day change: %s then %s" % [late, bench._summary.text]
		# A game, a waiting request and a finished result keep their text.
		bench.open(HYGRO)
		bench._fixed_game.show()
		var shown: String = bench._summary.text
		GameState.set_tag_out(Glitch.CHAMBER, true)
		GameState.oirm_changed.emit()
		bench._fixed_game.hide()
		if bench._summary.text != shown:
			return "A game's line was replaced."
		GameState.set_tag_out(Glitch.CHAMBER, false)
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
			await host_reply
			return {"refused": true, "reason": "Host answer."}
		bench._calibrate_button.pressed.emit()
		GameState.tagged_instruments.append(Glitch.CHAMBER)
		GameState.oirm_changed.emit()
		var waiting_kept: bool = bench._summary.text == shown
		host_reply.emit()
		if not waiting_kept or not bench._summary.text.contains("Host answer."):
			return "A waiting request's line was replaced: " + bench._summary.text
		FarmCommands.guest = false
		GameState.set_tag_out(Glitch.CHAMBER, false)
		bench.open(HYGRO)
		await bench._on_calibrate_pressed()
		var done: String = bench._summary.text
		GameState.set_tag_out(Glitch.CHAMBER, true)
		GameState.oirm_changed.emit()
		GameClock.time_advanced.emit(0.0)
		return "" if bench._summary.text == done and bench._calibrated else "A finished result was replaced: " + bench._summary.text)


func test_toggling_details_keeps_a_result_and_a_running_game() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		await bench._on_calibrate_pressed()
		var summary: String = bench._summary.text
		var result: String = bench._result_label.text
		for step: int in 2:
			bench._details_button.pressed.emit()
			if bench._summary.text != summary or bench._result_label.text != result or not bench._calibrated \
					or not bench._left_col.is_visible_in_tree():
				return "Toggling changed a finished result."
		bench.open(HYGRO)
		bench._fixed_game.show()
		var reading: String = bench._found_value.text
		for step: int in 2:
			bench._details_button.pressed.emit()
			if not bench._fixed_game.visible or bench._found_value.text != reading or bench._current_id != HYGRO:
				return "Toggling disturbed a bench game."
		bench._fixed_game.hide()
		return "")


func test_a_new_farm_closes_the_bench_and_a_new_visit_starts_clean() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		await bench._on_calibrate_pressed()
		GameState.farm_loaded.emit()
		if bench.visible:
			return "A loaded farm left the bench open."
		bench.open(HYGRO)
		return "" if not bench._calibrated and not bench._left_col.visible and bench._summary.text.begins_with("Calibrate") else "A result outlived the farm: " + bench._summary.text)


func test_long_line_and_two_line_warning_fit_with_chet_or_overhaul() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var scale: float = root.content_scale_factor
	var canvas: Vector2i = root.content_scale_size
	var window: Vector2i = root.size
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	root.content_scale_factor = 1.25
	# Since slice 901 the bench re-reads its warning whenever time moves, which would
	# write over the long text set here. Hold the clock while the layout is measured.
	var paused: bool = GameClock.paused
	GameClock.paused = true
	var problem: String = await _at(func(bench: CalBenchUI) -> String:
		for extra: String in ["chet", "overhaul"]:
			bench.open(HYGRO)
			bench._open_tween.custom_step(1.0)
			bench._summary.text = "Last check: failed. ".repeat(6)
			bench._warning.text = "Tagged out. A traceable calibration clears it.\nCalibration is overdue."
			bench._warning.show()
			(bench._chet_button if extra == "chet" else bench._overhaul).show()
			await _settle()
			var outside: String = preload("res://tests/test_text_size.gd").new()._outside(bench)
			if outside != "" or not bench._warning.is_visible_in_tree():
				return "With %s: %s" % [extra, outside]
		return "")
	GameClock.paused = paused
	root.content_scale_factor = scale
	root.content_scale_size = canvas
	root.size = window
	return problem


func test_a_held_down_key_scrolls_to_the_end_and_a_fresh_press_leaves() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var scale: float = root.content_scale_factor
	var canvas: Vector2i = root.content_scale_size
	var window: Vector2i = root.size
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	root.content_scale_factor = 1.25
	var problem: String = await _at(func(bench: CalBenchUI) -> String:
		bench.open(HYGRO)
		bench._open_tween.custom_step(1.0)
		bench._result_label.text = "A long verdict that goes on. ".repeat(40)
		bench._details_button.pressed.emit()
		await _settle()
		var bar: VScrollBar = bench._details.get_v_scroll_bar()
		if not bar.visible:
			return "Needs something to scroll."
		bench._details_button.grab_focus()
		var last: int = -1
		for count: int in 80:
			var held := InputEventKey.new()
			held.keycode = KEY_DOWN
			held.pressed = true
			held.echo = count > 0
			root.push_input(held)
			if count > 0 and bench._details.scroll_vertical < last:
				return "The page went backwards."
			last = bench._details.scroll_vertical
			if count < 3 and not bench._details_button.has_focus() and bench._details.scroll_vertical < bar.max_value - bar.page:
				return "Focus slipped away at repeat %d, scroll %d of %s." % [count, last, bar.max_value - bar.page]
		if bench._details.scroll_vertical < int(bar.max_value - bar.page) - 1 or not bench._details_button.has_focus():
			return "A held key stopped at %d of %s, focus %s." % [bench._details.scroll_vertical, bar.max_value - bar.page, root.gui_get_focus_owner()]
		var fresh := InputEventKey.new()
		fresh.keycode = KEY_DOWN
		fresh.pressed = true
		root.push_input(fresh)
		return "" if not bench._details_button.has_focus() else "A fresh press at the end must leave.")
	root.content_scale_factor = scale
	root.content_scale_size = canvas
	root.size = window
	return problem


func test_settings_survive_a_failed_save_and_a_stored_value_of_the_wrong_type() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		MinigameSettings.path = "user://no_such_folder_773/settings.cfg"
		MinigameSettings._file = null
		bench.open(HYGRO)
		bench._details_button.pressed.emit()
		if not bench._details.visible or not MinigameSettings.bench_details(GameState.local_player_id, false) \
				or FileAccess.file_exists(MinigameSettings.path + ".tmp"):
			return "A failed save must not break the toggle or leave a temp file."
		MinigameSettings.path = Glitch.SETTINGS_PATH
		MinigameSettings._file = null
		for stored: Variant in [1, "true", 0.0, null]:
			MinigameSettings._config().set_value(MinigameSettings.SECTION, "bench_details_" + GameState.local_player_id, stored)
			if MinigameSettings.bench_details(GameState.local_player_id, true) != true \
					or MinigameSettings.bench_details(GameState.local_player_id, false) != false:
				return "A stored %s must fall back to the farm's stage." % [stored]
			bench.open(HYGRO)
			if bench._details.visible != GameState.has_oirm_account():
				return "A stored %s changed the opening view." % [stored]
		return "")


func test_preview_converts_the_reference_error_to_the_units_quantity() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		var id: String = "terrarium_thermometer"
		GameState.get_sensor("field_meter_dc").error = 0.01
		GameState.get_sensor(id).error = 0.2
		bench.open(id)
		var preview: float = bench._found_meter.value
		var record: Dictionary = GameState.calibrate(id)
		if not is_equal_approx(preview, 0.15) or not is_equal_approx(preview, record["as_found"]):
			return "The preview %s disagrees with the reading %s." % [preview, record]
		return "")


func test_small_budget_terms_keep_significant_figures() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		var budget: Dictionary = { "k": 2, "u_spec": 0.0000042, "u_cert": 0.00012, "u_res": 0.0, "u_op": 0.0 }
		var line: String = bench._budget_text(HYGRO, budget)
		if not line.contains(SP811.number(0.0000042, 7)) or not line.contains(SP811.number(0.00012, 5)):
			return "The small terms lost their digits: " + line
		return "")


func test_an_adjustment_is_not_an_early_pass() -> String:
	var record: Dictionary = { "previous_interval_days": 5, "interval_days": 5, "on_time": true,
		"result": CalUncertainty.PASS, "interval_evidence": false, "half_run": true }
	var verdict: String = CalBenchUI.interval_verdict(record)
	return "" if verdict.contains("adjustment") and not verdict.contains("Too soon") else verdict


func test_a_failed_check_that_was_adjusted_does_not_read_as_failed() -> String:
	return await _at(func(bench: CalBenchUI) -> String:
		bench.open(GameState.HYGROMETER_ID)
		var record: Dictionary = {"result": CalUncertainty.FAIL, "mpe": 2.0, "acceptance_limit": 1.6, "as_left": 0.3}
		GameState.last_cal_records[GameState.HYGROMETER_ID] = record
		if bench._last_verdict() != "It was off at the last check, and was set right.":
			return "After the adjustment the row says: " + bench._last_verdict()
		record.as_left = 1.9
		return "" if bench._last_verdict() == "Last check: failed." else "Still off, the row says: " + bench._last_verdict())
