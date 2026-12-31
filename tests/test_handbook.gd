extends RefCounted
## THE LAB HANDBOOK: every link leads somewhere, every measuring word of the bench has a page,
## the farm's own line says what the record says (the sign too) and nothing else, and a pad
## or a keyboard alone reaches everything.

const BENCH_FILES: Array[String] = ["res://scripts/ui/cal_bench_ui.gd", "res://ui/cal_bench_ui.tscn"]
## A measuring word the bench prints, and the page that explains it.
const BENCH_WORDS: Dictionary = {
	"as-found": "as_found", "as-left": "as_left", "calibrate": "calibration", "adjusted": "adjustment",
	"error": "error", "MPE": "mpe", "TUR": "tur", "U ±": "uncertainty", "k = ": "k",
	"standard uncertainties": "uncertainty", "spec ": "uncertainty", "operator": "uncertainty",
	"resolution": "resolution", "limit": "guard_band", "acceptance limit": "guard_band",
	"indeterminate": "guard_band", "guard band": "guard_band", "in tolerance": "tolerance",
	"out of tolerance": "tolerance", "traceable": "traceability", "certificate": "certificate",
	"standard": "standard", "holdover": "standard", "interval": "interval", "due day": "interval",
	"overdue": "interval", "recalled": "recall", "suspect": "recall",
}
## Capital letters on the bench that are no measuring word.
const NOT_MEASURING: Array[String] = ["OIRM", "CR", "OMNISPEC", "FORM", "XP", "OFF", "NO", "NOT", "ID"]
const DAY: int = 9


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs one test on a new farm's instruments and an empty log, and puts the farm back.
func _safely(body: Callable) -> String:
	var saved: Dictionary = GameState.farm_to_dict()
	GameState.new_farm()
	GameState.cal_log.clear()
	GameState.last_cal_records.clear()
	var problem: Variant = await body.call()
	for node: Node in _tree().root.get_children():
		if node.has_meta(&"handbook_test"):
			_tree().root.remove_child(node)
			node.free()
	GameState.new_farm()
	GameState.farm_from_dict(saved)
	RoverController.input_blocked = false
	Controls.last_device = Controls.Device.KEY
	return problem if problem is String else "The test broke off."


func _entries() -> Array[Dictionary]:
	return DataManager.get_records(HandbookUI.TABLE, "entries")


## The pages about measuring, whose farm line comes from a calibration record. The tarantulas' come
## from SpiderCare (tests/test_spider_care.gd).
func _measuring() -> Array[Dictionary]:
	return _entries().filter(func(entry: Dictionary) -> bool: return entry.get("record") != "care")


func _entry(id: String) -> Dictionary:
	return DataManager.get_record(HandbookUI.TABLE, StringName(id), "entries")


func _line(id: String) -> String:
	return HandbookUI.farm_line(_entry(id))


## A sound calibration of the hygrometer, as GameState.calibrate() writes one.
func _record(as_found: float, changes: Dictionary = {}) -> Dictionary:
	var record: Dictionary = {
		"instrument_id": "hygrometer", "mpe": 5.0, "as_found": as_found, "as_found_in_tolerance": absf(as_found) <= 5.0,
		"as_left": -0.17, "day": DAY, "due_day": 14, "standard_id": "humidity_generator", "standard_uncertainty": 0.812,
		"tur": 6.2, "acceptance_limit": 4.934, "result": CalUncertainty.classify(as_found, 5.0, 4.934),
		"traceable": true, "standard_certificate": "OIRM-0002", "suspect": false,
	}
	record.merge(changes, true)
	return record


# --- The text ------------------------------------------------------------------------

func test_no_page_is_empty_and_every_link_leads_somewhere() -> String:
	var ids: Array = _entries().map(func(entry: Dictionary) -> String: return entry["id"])
	if ids.size() < 18:
		return "Only %d pages." % ids.size()
	for entry: Dictionary in _entries():
		for field: String in ["word", "plain", "more", "farm"]:
			if str(entry[field]).strip_edges() == "":
				return "%s has no %s." % [entry["id"], field]
			if str(entry[field]).contains(PlayerText.TAG):
				return "%s shows its tag in %s." % [entry["id"], field]
		if (entry["see"] as Array).is_empty():
			return "%s leads nowhere." % entry["id"]
		for id: String in entry["see"]:
			if not id in ids or id == entry["id"]:
				return "%s has a bad link to %s." % [entry["id"], id]
		if entry.has("note") and (HandbookUI.note_name(entry["note"]) == entry["note"]["by"] or str(entry["note"]["text"]) == ""):
			return "%s has a note by nobody." % entry["id"]
		for field: String in ["plain", "more"]:
			if HandbookUI.fill(str(entry[field])).contains("{"):
				return "%s leaves a token open: %s" % [entry["id"], HandbookUI.fill(str(entry[field]))]
	return ""


func test_every_page_can_be_reached_by_a_link() -> String:
	var linked: Dictionary = {}
	for entry: Dictionary in _entries():
		for id: String in entry["see"]:
			linked[id] = true
	for entry: Dictionary in _entries():
		if not linked.has(entry["id"]):
			return "No page leads to %s." % entry["id"]
	return ""


## Everything the bench can print from its own files, and the three verdicts.
func _bench_text() -> String:
	var strings := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var out: PackedStringArray = []
	for path: String in BENCH_FILES:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#") or (path.ends_with(".tscn") and not "text = " in line):
				continue
			for found: RegExMatch in strings.search_all(line):
				out.append(found.get_string(1).replace("\\n", " "))
	for band: int in DriftingSensor.Band.values():
		out.append(DriftingSensor.band_label(band))
	return "\n".join(out)


func test_every_measuring_word_of_the_bench_has_a_page() -> String:
	var bench: String = _bench_text()
	for word: String in BENCH_WORDS:
		if not bench.to_lower().contains(word.to_lower()):
			return "The bench no longer says \"%s\"; take it off this list." % word
		var entry: Dictionary = _entry(BENCH_WORDS[word])
		var named: Array = entry.get("bench", [])
		var bare: String = word.trim_suffix("±").trim_suffix("= ").strip_edges().to_upper()
		if not named.any(func(each: String) -> bool: return each == bare):
			return "The page %s does not name the bench's word \"%s\"." % [BENCH_WORDS[word], bare]
	for entry: Dictionary in _entries():
		for named: String in entry.get("bench", []):
			if RegEx.create_from_string("(?i)\\b%s\\b" % named).search(bench) == null:
				return "%s says that the bench writes \"%s\". It does not." % [entry["id"], named]
	return ""


## A new short form on the bench (like TUR) needs a page too.
func test_every_short_form_of_the_bench_has_a_page() -> String:
	var named: Array = []
	for entry: Dictionary in _entries():
		named.append_array(entry.get("bench", []))
	for found: RegExMatch in RegEx.create_from_string("\\b[A-Z]{2,4}\\b").search_all(_bench_text()):
		var short: String = found.get_string()
		# A capital word of a longer line, like PASS, has vowels all through; a short form is said
		# in letters. These are the ones the bench has.
		if short in NOT_MEASURING or short in named or " ".join(named).contains(short):
			continue
		if not RegEx.create_from_string("[AEIOUY]").search(short) or short == "MPE" or short == "TUR":
			return "The bench says %s and no page explains it." % short
	return ""


func test_the_numbers_are_the_bench_s_own() -> String:
	var tur: String = HandbookUI.fill(str(_entry("tur")["more"]))
	if not ("under %d:1 is marked marginal" % int(CalUncertainty.tur_clean())) in tur or not ("under %d:1 is refused" % int(CalUncertainty.tur_floor())) in tur:
		return "The TUR page must give the bench's own two marks: %s" % tur
	var k: String = HandbookUI.fill(str(_entry("k")["more"]))
	return "" if ("k = %d." % int(CalUncertainty.coverage_factor())) in k else "The k page must give the bench's k: %s" % k


# --- The farm's own line ----------------------------------------------------------------

func test_the_line_has_the_record_s_sign_both_ways() -> String:
	return await _safely(func() -> String:
		var points: String = " percentage points"
		for each: Array in [[1.2, "+1.20", "above"], [-1.2, "−1.20", "below"], [0.001, "+0.00", "the same as"], [-0.001, "+0.00", "the same as"]]:
			GameState.cal_log.assign([_record(each[0])])
			var want: String = "Hygrometer, day 9: the as-found error was %s%s, so it read %s the reference value." % [each[1], points, each[2]]
			if _line("error") != want:
				return "Got \"%s\", want \"%s\"." % [_line("error"), want]
		for each: Array in [[0.31, "+0.31", "−0.31"], [-0.31, "−0.31", "+0.31"]]:
			GameState.cal_log.assign([_record(1.2, {"as_left": each[0]})])
			var want: String = "Hygrometer, day 9: left with an error of %s%s, so the correction was %s%s." % [each[1], points, each[2], points]
			if _line("correction") != want:
				return "Got \"%s\", want \"%s\"." % [_line("correction"), want]
		return "")


func test_a_failed_as_found_is_called_out_of_tolerance() -> String:
	return await _safely(func() -> String:
		GameState.cal_log.assign([_record(-6.1)])
		if not _line("tolerance").ends_with(HandbookUI.OUT_OF_TOLERANCE + ".") or not _line("guard_band").ends_with("FAIL."):
			return "%s | %s" % [_line("tolerance"), _line("guard_band")]
		if _line("false_accept") != HandbookUI.fill(str(DataManager.get_value(HandbookUI.TABLE, "farm_none"))):
			return "A fail is no example of a pass: %s" % _line("false_accept")
		GameState.cal_log.assign([_record(4.96)])
		if not _line("tolerance").ends_with(HandbookUI.IN_TOLERANCE + ".") or not _line("guard_band").ends_with("INDETERMINATE."):
			return "%s | %s" % [_line("tolerance"), _line("guard_band")]
		return "")


## Every number in the farm's lines is one the record holds, and they stay the same whatever
## the instrument does afterwards.
func test_no_line_shows_what_no_record_says() -> String:
	return await _safely(func() -> String:
		var log: Array[Dictionary] = [
			_record(0.44, {"day": 3, "as_left": 0.13}),
			_record(1.2),
			_record(2.6, {"suspect": true, "day": 5, "recalled_by": "humidity_generator"}),
		]
		GameState.cal_log.assign(log)
		var allowed: Array[String] = ["9", "14", "3", "5", "+1.20", "−0.17", "+0.17", "+0.13", "5.00", "0.812", "4.934", "6.2", "1", "0002", "2",
			"+2.60"]
		var sensor: DriftingSensor = GameState.get_sensor("hygrometer")
		sensor.error = 3.337
		var before: Dictionary = {}
		var numbers := RegEx.create_from_string("[+−]?\\d+(?:\\.\\d+)?")
		for entry: Dictionary in _measuring():
			var line: String = HandbookUI.farm_line(entry)
			before[entry["id"]] = line
			if line == HandbookUI.fill(str(entry.get("farm_none", DataManager.get_value(HandbookUI.TABLE, "farm_none")))):
				return "%s found no record to show." % entry["id"]
			for found: RegExMatch in numbers.search_all(line.replace(sensor.short_name, "").replace(GameState.instrument_name("humidity_generator"), "")):
				if not found.get_string() in allowed:
					return "%s shows %s, which no record holds: %s" % [entry["id"], found.get_string(), line]
		sensor.error = -4.2
		sensor.reference_offset = 0.9
		sensor.cal_due_day = 40
		for entry: Dictionary in _measuring():
			if HandbookUI.farm_line(entry) != before[entry["id"]]:
				return "%s follows the instrument, not the record." % entry["id"]
		return "")


## Rounding never makes a line argue with itself: the limits stand on the right side of the
## as-found, and dividing the two numbers shown gives the TUR shown.
func test_the_numbers_on_a_line_agree() -> String:
	return await _safely(func() -> String:
		var tire: Dictionary = {"instrument_id": "rover_tire_pressure", "standard_id": "reference_gauge", "mpe": 3.45, "acceptance_limit": 3.407,
			"standard_uncertainty": 0.542, "tur": 3.45 / 0.542}
		var cases: Array = [
			[3.44, "INDETERMINATE", "Measured in tolerance"], [3.41, "INDETERMINATE", "Measured in tolerance"],
			[3.4504, "FAIL", "Measured out of tolerance"], [-3.4504, "FAIL", "Measured out of tolerance"], [3.4, "PASS", "Measured in tolerance"],
		]
		var number := RegEx.create_from_string("\\d+\\.\\d+")
		for each: Array in cases:
			var changes: Dictionary = tire.duplicate()
			changes["result"] = CalUncertainty.classify(each[0], 3.45, 3.407)
			changes["as_found_in_tolerance"] = absf(each[0]) <= 3.45
			GameState.cal_log.assign([_record(each[0], changes)])
			var band: String = _line("guard_band")
			var shown: Array = number.search_all(band).map(func(found: RegExMatch) -> float: return found.get_string().to_float())
			if not band.ends_with(each[1] + ".") or CalUncertainty.classify(shown[2], shown[0], shown[1]).to_upper() != each[1]:
				return "%s: %s" % [each[0], band]
			var tolerance: Array = number.search_all(_line("tolerance")).map(func(found: RegExMatch) -> float: return found.get_string().to_float())
			if not _line("tolerance").ends_with(each[2] + ".") or (tolerance[0] <= tolerance[1]) != (each[2] == "Measured in tolerance"):
				return "%s: %s" % [each[0], _line("tolerance")]
		# Every instrument of the farm, with the budget it really has.
		for id: String in GameState.sensors:
			var budget: Dictionary = GameState.calibration_budget(id)
			if budget.is_empty() or budget["refused"]:
				continue
			GameState.cal_log.assign([_record(0.0, {"instrument_id": id, "standard_id": budget["standard_id"], "mpe": GameState.get_sensor(id).mpe,
				"standard_uncertainty": budget["expanded_uncertainty"], "acceptance_limit": budget["acceptance_limit"], "tur": budget["tur"]})])
			var line: String = _line("tur").get_slice(": ", 1).replace(SP811.NARROW_NBSP, "")
			var parts: Array = number.search_all(line).map(func(found: RegExMatch) -> float: return found.get_string().to_float())
			if absf(parts[0] / parts[1] - parts[2]) > 0.06 + 0.005 * float(parts[2]):
				return "%s: %s" % [id, _line("tur")]
		return "")


## The page may ask a sensor for its name and how its unit is written. Nothing else.
func test_the_book_never_reads_an_instrument_s_error() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/ui/handbook_ui.gd")
	var asked := RegEx.create_from_string("\\b(?:sensor|other)\\.(\\w+)")
	for found: RegExMatch in asked.search_all(source):
		if not found.get_string(1) in ["short_name", "format_value", "display_decimals"]:
			return "The handbook reads sensor.%s." % found.get_string(1)
	for bad: String in ["observed_error", "get_band", "get_observed_band", "calibration_budget", "reference_offset"]:
		if bad in source:
			return "The handbook uses %s." % bad
	return ""


func test_with_no_record_it_says_how_to_get_one() -> String:
	return await _safely(func() -> String:
		for entry: Dictionary in _measuring():
			var line: String = HandbookUI.farm_line(entry)
			if line.contains("{") or line == "" or RegEx.create_from_string("\\d").search(line) != null:
				return "%s with no record: %s" % [entry["id"], line]
		if not CalBenchUI.CALIBRATE_TEXT in _line("error"):
			return "It must name the bench's button: %s" % _line("error")
		# A guest's copy, or an old save: records with parts missing, and an instrument that is gone.
		GameState.cal_log.assign([{"instrument_id": "hygrometer", "day": 2}, {}, _record(1.0, {"instrument_id": "gone"}),
			_record(1.0, {"tur": null, "standard_uncertainty": null})])
		if not CalBenchUI.CALIBRATE_TEXT in _line("tur") or not "+1.00" in _line("error"):
			return "Parts missing: %s | %s" % [_line("tur"), _line("error")]
		return "")


## A zero with no traceable standard, or a recalled one, is no example of a calibration.
func test_only_a_sound_calibration_is_an_example() -> String:
	return await _safely(func() -> String:
		var remote: Dictionary = _record(2.0, {"instrument_id": "rover_steering_encoder", "traceable": false, "standard_id": "",
			"standard_uncertainty": null, "tur": null, "day": 11})
		GameState.cal_log.assign([_record(1.2), remote])
		if not "Hygrometer" in _line("calibration") or not "Hygrometer" in _line("error"):
			return "The remote zero was taken for a calibration: %s" % _line("calibration")
		if not _line("adjustment").begins_with("Steering, day 11") or not "still needs a calibration" in _line("adjustment"):
			return "The remote zero is an adjustment: %s" % _line("adjustment")
		GameState.cal_log.assign([_record(1.2, {"suspect": true, "recalled_by": "humidity_generator"})])
		if not CalBenchUI.CALIBRATE_TEXT in _line("calibration"):
			return "A recalled one was used: %s" % _line("calibration")
		if not "the calibration of day 9 was recalled because of the MD-2P humidity chamber. Its result had been PASS." in _line("recall"):
			return "The recall: %s" % _line("recall")
		return "")


## Drift needs two calibrations next to each other, against the same standard.
func test_drift_needs_two_in_a_row() -> String:
	return await _safely(func() -> String:
		var first: Dictionary = _record(0.5, {"day": 4, "as_left": 0.08})
		var none: String = str(_entry("drift")["farm_none"])
		GameState.cal_log.assign([first, _record(1.2)])
		if not "left at +0.08 percentage points on day 4, found at +1.20 percentage points on day 9" in _line("drift"):
			return _line("drift")
		var bad: Dictionary = {
			"one alone": [_record(1.2)],
			"the same day": [_record(0.5, {"as_left": 0.08}), _record(1.2)],
			"a zero in between": [first, _record(1.0, {"day": 6, "traceable": false}), _record(1.2)],
			"another standard": [_record(0.5, {"day": 4, "standard_id": "rotary_table"}), _record(1.2)],
		}
		for why: String in bad:
			GameState.cal_log.assign(bad[why])
			if _line("drift") != none:
				return "%s is no drift: %s" % [why, _line("drift")]
		return "")


## The whole way: a real calibration at the bench, and every page about it.
func test_a_real_calibration_fills_every_page_it_can() -> String:
	return await _safely(func() -> String:
		var sensor: DriftingSensor = GameState.get_sensor("hygrometer")
		sensor.error = -2.0
		var record: Dictionary = GameState.calibrate("hygrometer")
		if record.get("refused", false) or not record.get("traceable", false):
			return "Setup: %s" % record
		for entry: Dictionary in _measuring():
			var line: String = HandbookUI.farm_line(entry)
			if entry["id"] in ["drift", "recall"]:
				continue
			if not line.begins_with("Hygrometer"):
				return "%s: %s" % [entry["id"], line]
		if not sensor.format_value(record["as_found"]) in _line("as_found") or not sensor.format_value(record["as_left"]) in _line("as_left"):
			return "%s | %s" % [_line("as_found"), _line("as_left")]
		return "")


# --- The book on the screen --------------------------------------------------------------

func _window() -> SubViewport:
	var window := SubViewport.new()
	window.size = Vector2i(1920, 1080)
	window.set_meta(&"handbook_test", true)
	_tree().root.add_child(window)
	return window


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event


func _pad(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	return event


func _tap(window: SubViewport, event: InputEvent) -> void:
	window.push_input(event)
	await _tree().process_frame
	var up: InputEvent = event.duplicate()
	up.set(&"pressed", false)
	window.push_input(up)
	await _tree().process_frame


func _book_in(window: SubViewport) -> HandbookUI:
	for node: Node in window.get_children():
		if node is HandbookUI and not node.is_queued_for_deletion():
			return node as HandbookUI
	return null


func _shown(book: HandbookUI) -> String:
	return (book._page.get_child(0) as Label).text


## From the guide into the book, down to every word, across to every link, along one, and out.
func _whole_way(to: Dictionary) -> String:
	var window: SubViewport = _window()
	var guide := ControlsGuideUI.new()
	window.add_child(guide)
	guide.open()
	await _tree().process_frame
	await _tap(window, to["left"])
	await _tap(window, to["left"])
	await _tap(window, to["accept"])
	var book: HandbookUI = _book_in(window)
	if book == null or guide.visible:
		return "Left, left and accept in the guide must open the handbook in its place."
	if not RoverController.input_blocked:
		return "The open book must hold the rover."
	for i: int in book._entries.size():
		if window.gui_get_focus_owner() != book._rows[i] or _shown(book) != str(book._entries[i]["word"]):
			return "Going down must turn to %s, it shows %s." % [book._entries[i]["word"], _shown(book)]
		await _tree().process_frame
		if not book._scroll.get_global_rect().grow(1.0).encloses(book._rows[i].get_global_rect()):
			return "The row %s is off the list." % book._entries[i]["word"]
		if book._see_buttons.size() != (book._entries[i]["see"] as Array).size():
			return "%s shows %d links." % [book._entries[i]["word"], book._see_buttons.size()]
		for link: Button in book._see_buttons:
			await _tap(window, to["right"])
			if window.gui_get_focus_owner() != link or book._index != i:
				return "Right must reach %s on %s." % [link.text, book._entries[i]["word"]]
		for link: Button in book._see_buttons:
			await _tap(window, to["left"])
		if window.gui_get_focus_owner() != book._rows[i]:
			return "Left must come back to %s." % book._entries[i]["word"]
		await _tap(window, to["down"])
	if window.gui_get_focus_owner() != book._close_button:
		return "Below the last word must be BACK."
	await _tap(window, to["up"])
	await _tap(window, to["right"])
	var aim: String = book._see_buttons[0].text
	await _tap(window, to["accept"])
	if _shown(book) != aim or window.gui_get_focus_owner() != book._rows[book._index]:
		return "The link must go to %s, it shows %s." % [aim, _shown(book)]
	await _tap(window, to["cancel"])
	if _book_in(window) != null or not guide.visible:
		return "Cancel must close the book and bring the guide back."
	await _tap(window, to["cancel"])
	return "" if not guide.visible and not RoverController.input_blocked else "And once more must close the guide and free the rover."


func test_a_keyboard_alone_reaches_everything() -> String:
	return await _safely(func() -> String:
		return await _whole_way({"left": _key(KEY_LEFT), "right": _key(KEY_RIGHT), "up": _key(KEY_UP), "down": _key(KEY_DOWN),
			"accept": _key(KEY_ENTER), "cancel": _key(KEY_ESCAPE)}))


func test_a_pad_alone_reaches_everything() -> String:
	return await _safely(func() -> String:
		return await _whole_way({"left": _pad(JOY_BUTTON_DPAD_LEFT), "right": _pad(JOY_BUTTON_DPAD_RIGHT), "up": _pad(JOY_BUTTON_DPAD_UP),
			"down": _pad(JOY_BUTTON_DPAD_DOWN), "accept": _pad(JOY_BUTTON_A), "cancel": _pad(JOY_BUTTON_B)}))


func test_a_letter_jumps_and_goes_round() -> String:
	return await _safely(func() -> String:
		var window: SubViewport = _window()
		var book := HandbookUI.new()
		window.add_child(book)
		await _tree().process_frame
		var with_c: Array = book._entries.filter(func(entry: Dictionary) -> bool: return str(entry["word"]).begins_with("C"))
		for i: int in with_c.size() + 1:
			await _tap(window, _key(KEY_C))
			if _shown(book) != with_c[i % with_c.size()]["word"]:
				return "C number %d must be %s, it is %s." % [i + 1, with_c[i % with_c.size()]["word"], _shown(book)]
		await _tap(window, _key(KEY_Z))
		return "" if _shown(book) == with_c[0]["word"] else "A letter with no word must stay where it is."
		)


## "This guide" on a letter must jump to that letter's words, not shut the book. Esc and the pad still close it.
func test_a_letter_bound_to_the_guide_jumps_and_esc_and_pad_still_close() -> String:
	return await _safely(func() -> String:
		var action: StringName = Controls.CONTROLS_ACTION
		var kept: Array[InputEvent] = InputMap.action_get_events(action)
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, _key(KEY_C))
		var problem: String = ""
		var window: SubViewport = _window()
		var book := HandbookUI.new()
		window.add_child(book)
		await _tree().process_frame
		var first: String = _shown(book)
		await _tap(window, _key(KEY_C))
		if _book_in(window) == null:
			problem = "The letter bound to the guide closed the book."
		elif not _shown(book).begins_with("C"):
			problem = "The letter did not jump to a word with it (%s -> %s)." % [first, _shown(book)]
		if problem == "":
			await _tap(window, _key(KEY_ESCAPE))
			if _book_in(window) != null:
				problem = "Esc did not close the book."
		if problem == "":
			var again := HandbookUI.new()
			window.add_child(again)
			await _tree().process_frame
			await _tap(window, _pad(JOY_BUTTON_B))
			if _book_in(window) != null:
				problem = "Pad B did not close the book."
		InputMap.action_erase_events(action)
		for event: InputEvent in kept:
			InputMap.action_add_event(action, event)
		return problem
		)


## Every page with its longest line stays inside its frame, and the book inside the screen.
func test_every_page_fits() -> String:
	return await _safely(func() -> String:
		GameState.cal_log.assign([_record(0.5, {"day": 1004, "as_left": -0.08}), _record(-1.23, {"day": 1009, "due_day": 1024})])
		for logged: bool in [true, false]:
			if not logged:
				GameState.cal_log.clear()
			var window: SubViewport = _window()
			var book := HandbookUI.new()
			window.add_child(book)
			for i: int in book._entries.size():
				book._rows[i].grab_focus()
				await _tree().process_frame
				await _tree().process_frame
				var shell: Control = book.get_child(0).get_child(0)
				if not Rect2(Vector2.ZERO, Vector2(window.size)).encloses(shell.get_global_rect()):
					return "%s pushes the book off the screen: %s." % [_shown(book), shell.get_global_rect()]
				var last: Control = book._page.get_child(book._page.get_child_count() - 1)
				if last.get_global_rect().end.y > book._page.get_global_rect().end.y + 1.0 \
						or (book._page.get_parent() as Control).size.y > HandbookUI.PAGE_HEIGHT + 1.0:
					return "%s is too long for its page." % _shown(book)
				var row: Button = book._rows[i]
				var room: float = row.size.x - row.get_theme_stylebox(&"normal").get_minimum_size().x
				if row.get_theme_font(&"font").get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > room:
					return "\"%s\" is cut off in the list." % row.text
		return "")


func test_the_book_eats_the_farm_s_keys_and_frees_the_rover_if_torn_down() -> String:
	return await _safely(func() -> String:
		RoverController.input_blocked = false
		var window: SubViewport = _window()
		var book := HandbookUI.new()
		window.add_child(book)
		window.push_input(_key(KEY_K))
		if not window.is_input_handled():
			return "K got past the book."
		window.remove_child(book)
		book.free()
		return "" if not RoverController.input_blocked else "Tearing it down must free the rover.")


func test_resizing_the_open_book_keeps_the_page_focus_and_scroll() -> String:
	return await _safely(func() -> String:
		var window := _window()
		# SubViewports take logical units. Use the room left at the largest text size.
		var wide := Vector2i(Vector2(2400, 1080) / 1.25)
		var narrow := Vector2i(Vector2(1280, 900) / 1.25)
		window.size = wide
		var book := HandbookUI.new()
		window.add_child(book)
		var index := book.index_of("tarantula_handling")
		var row: Button = book._rows[index]
		row.grab_focus()
		# Keep a nonzero offset possible at both widths, independent of font metrics.
		book._page.custom_minimum_size.y = HandbookUI.PAGE_HEIGHT + 100.0
		for frame: int in 4:
			await _tree().process_frame
		var title := _shown(book)
		book._page_scroll.scroll_vertical = 40
		book._scroll.scroll_vertical = int(row.position.y) - 120
		var offset := book._scroll.scroll_vertical
		var width := book._page_scroll.size.x
		for extent: Vector2i in [narrow, wide]:
			window.size = extent
			for frame: int in 4:
				await _tree().process_frame
			var view := window.get_visible_rect()
			for part: Control in [book._close_button, book._scroll, book._page_scroll]:
				if not view.encloses(part.get_global_rect()) or not part.get_global_rect().has_area():
					return "%s outside %s: %s" % [part, extent, part.get_global_rect()]
			if (extent == narrow and book._page_scroll.size.x >= width) or (extent == wide and book._page_scroll.size.x != width):
				return "The page did not follow the width at %s." % extent
			if book._index != index or _shown(book) != title or window.gui_get_focus_owner() != row:
				return "Resizing changed the word or moved the focus."
			if book._scroll.scroll_vertical != offset or book._page_scroll.scroll_vertical != 40:
				return "Resizing moved the list or page."
		book.close()
		return "Still listening after Back." if window.size_changed.is_connected(book._fit) else "")
