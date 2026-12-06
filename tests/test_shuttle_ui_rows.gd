extends RefCounted
## ShuttleUI trip rows and warnings (slice 162):
## - day trips per moon, expedition, and haul rows per place appear with the right text
##   when available and reflect license, lab-level, and hard-problem states when not;
## - pressing each Book button drives the Shuttle/FarmCommands path: books when allowed,
##   shows refusal text when not, and never books twice;
## - Deimos/zone lab-level warnings and the sitter warning appear once on the right row
##   and vanish when the condition clears;
## - the panel refreshes when GameState.shuttle_license_changed fires.

const QUEST: String = "deimos_survey"
const HOUR: float = 1.0 / 24.0


func _globals() -> Dictionary:
	var held: Dictionary = {
		"credits": GameState.credits,
		"licensed": GameState.shuttle_licensed,
		"xp": GameState.lab_xp,
		"kept": GameState.lab_gates_kept.duplicate(),
		"supplies": GameState.camp_supplies,
		"sitter": GameState.lab_sitter.duplicate(true),
		"trips": GameState.shuttle_trips.duplicate(true),
		"clock": GameClock.elapsed_days,
		"quests": GameState.player_quest_state.duplicate(true),
		"quest_state": GameState.quest_state.duplicate(true),
		"rovers": GameState.rover_transforms.duplicate(true),
		"places": GameState.player_places.duplicate(true),
		"phone": GameState.phone_log.duplicate(),
	}
	GameState.credits = 5000
	GameState.shuttle_licensed = true
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.camp_supplies = 0
	GameState.lab_sitter = {}
	GameState.shuttle_trips = {}
	GameState.player_quest_state = {}
	GameState.quest_state = {}
	GameState.lab_gates_kept.clear()
	GameState.player_places.clear()
	GameClock.elapsed_days = 3.0 * HOUR
	_park_at_terminal()
	return held


func _put_back(held: Dictionary) -> void:
	GameState.credits = int(held["credits"])
	GameState.shuttle_licensed = bool(held["licensed"])
	GameState.lab_xp = held["xp"]
	GameState.lab_gates_kept.assign(held["kept"])
	GameState.camp_supplies = int(held["supplies"])
	GameState.lab_sitter = held["sitter"]
	GameState.shuttle_trips = held["trips"]
	GameClock.elapsed_days = float(held["clock"])
	GameState.player_quest_state = held["quests"]
	GameState.quest_state = held["quest_state"]
	GameState.rover_transforms = held["rovers"]
	GameState.player_places = held["places"]
	GameState.phone_log.assign(held["phone"])


func _park_at_terminal() -> void:
	GameState.rover_transforms[GameState.ROVER] = Transform3D(
		Basis.IDENTITY,
		Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y)
	)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _open_panel(entered: Array[String] = []) -> ShuttleUI:
	var ui: ShuttleUI = ShuttleUI.new()
	if entered != null:
		ui.change_scene = func(hub: String) -> void: entered.append(hub)
	_tree().root.add_child(ui)
	ui.open()
	return ui


func _close_panel(ui: ShuttleUI) -> void:
	ui.close()
	_tree().root.remove_child(ui)
	ui.free()


func _texts(box: Node) -> Array[String]:
	var out: Array[String] = []
	for child: Node in box.get_children():
		if child is Label:
			out.append((child as Label).text)
	return out


func _book_button(ui: ShuttleUI, key: String) -> Button:
	return ui.find_child("Book_" + key, true, false) as Button


func _open_haul_day(place: String) -> float:
	for day: int in 40:
		var t: float = float(day) + 0.1
		if Shuttle.haul_open(place, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


func _fitting_deimos_day() -> float:
	for day: int in 40:
		var at: float = float(day) + 0.1
		if Shuttle.is_open(Shuttle.DEIMOS, at) and Shuttle.closes_at(Shuttle.DEIMOS, at) >= Shuttle.expedition_end(at) - Shuttle.EPSILON_H / 24.0 and not TunnelRecall.closed(at):
			return at
	return -1.0


func _press_and_wait(button: Button) -> void:
	button.pressed.emit()
	await _tree().process_frame


func test_trip_rows_show_available_text_and_hide_or_disable_when_unavailable() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var exp_day: float = _fitting_deimos_day()
	if exp_day < 0.0:
		_put_back(held)
		return "No fitting Deimos day found"

	GameClock.elapsed_days = exp_day
	GameState.lab_xp = GameState.xp_for_level(30)
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.player_quest_state[GameState.local_player_id] = { QUEST: _open_entry() }

	var ui: ShuttleUI = _open_panel()
	# Day trips: window lines, fare, party, total, licensed, and enabled Book buttons.
	var day_lines: Array[String] = _texts(ui._lines)
	for moon: String in Shuttle.MOONS:
		var win: String = Shuttle.window_line(moon, exp_day)
		if not day_lines.has(win):
			problems.append("Day trips missing window line for %s: %s" % [moon, day_lines])
		var btn: Button = _book_button(ui, moon)
		if btn == null or not btn.visible or btn.disabled:
			problems.append("Book_%s should be visible and enabled" % moon)
		elif btn.text != Shuttle.text("terminal_book") % Shuttle.moon_name(moon):
			problems.append("Book_%s text mismatch: '%s'" % [moon, btn.text])
	if not day_lines.has(Shuttle.text("terminal_licensed")):
		problems.append("Licensed day trips should show terminal_licensed")

	# Expedition: available, no problem line, Book enabled with expected total.
	var exp_view: Dictionary = ShuttleUI.expedition_view(exp_day, 1)
	var exp_lines: Array[String] = _texts(ui._exp_lines)
	if exp_lines != exp_view["lines"]:
		problems.append("Expedition lines mismatch when available: %s vs %s" % [exp_lines, exp_view["lines"]])
	if ui._exp_book.disabled or ui._exp_book.text != Shuttle.text("terminal_exp_book") % SP811.integer(int(exp_view["total"])):
		problems.append("Expedition Book button mismatch when available: disabled=%s text='%s'" % [ui._exp_book.disabled, ui._exp_book.text])

	# Haul rows: visibility matches ZoneData.is_playable, text matches haul_view.
	for place: String in Shuttle.HAULS:
		var row: ShuttleUI.HaulRow = ui._haul_rows.get(place)
		if row == null:
			problems.append("Missing HaulRow for %s" % place)
			continue
		var playable: bool = ZoneData.is_playable(StringName(place))
		if row.title.visible != playable or row.lines.visible != playable or row.book.visible != playable:
			problems.append("Haul row %s visibility should match is_playable (%s)" % [place, playable])
		if row.title.text != Shuttle.text("terminal_haul_title") % Shuttle.haul_name(place):
			problems.append("Haul row %s title mismatch: '%s'" % [place, row.title.text])
		if playable:
			var open_day: float = _open_haul_day(place)
			if open_day < 0.0:
				problems.append("No open haul day for %s" % place)
				continue
			GameClock.elapsed_days = open_day
			ui._refresh()
			var hv: Dictionary = ShuttleUI.haul_view(place, open_day, 1)
			if _texts(row.lines) != hv["lines"]:
				problems.append("Haul %s lines mismatch when available: %s" % [place, _texts(row.lines)])
			if row.book.disabled or row.book.text != Shuttle.text("terminal_haul_book") % SP811.integer(int(hv["total"])):
				problems.append("Haul %s Book mismatch when available: disabled=%s text='%s'" % [place, row.book.disabled, row.book.text])

	# Unlicensed + low lab level: day trips show unlicensed line; expedition and hauls show license problem and disable Book.
	GameClock.elapsed_days = exp_day
	GameState.shuttle_licensed = false
	GameState.lab_xp = GameState.xp_for_level(5)
	GameState.lab_gates_kept.clear()
	ui._refresh()
	var unlic_day_lines: Array[String] = _texts(ui._lines)
	if not unlic_day_lines.has(Shuttle.text("terminal_unlicensed")) or unlic_day_lines.has(Shuttle.text("terminal_licensed")):
		problems.append("Unlicensed day trips should show terminal_unlicensed: %s" % [unlic_day_lines])
	var lic_prob: String = Shuttle.license_problem(5, false)
	if not _texts(ui._exp_lines).has(lic_prob) or not ui._exp_book.disabled:
		problems.append("Unlicensed expedition should show license problem and disable Book")
	for place: String in Shuttle.HAULS:
		var row: ShuttleUI.HaulRow = ui._haul_rows[place]
		if not _texts(row.lines).has(lic_prob) or not row.book.disabled:
			problems.append("Unlicensed haul %s should show license problem and disable Book" % place)

	# Licensed, but missing permit (lab level below gate) -> expedition & hauls show no-permit problem.
	GameState.shuttle_licensed = true
	GameState.lab_xp = GameState.xp_for_level(20)
	ui._refresh()
	var exp_no_permit: String = String(ShuttleUI.expedition_view(exp_day, 1)["problem"])
	if exp_no_permit == "" or not _texts(ui._exp_lines).has(exp_no_permit) or not ui._exp_book.disabled:
		problems.append("Expedition without permit should show problem and disable Book")
	for place: String in Shuttle.HAULS:
		var row: ShuttleUI.HaulRow = ui._haul_rows[place]
		var open_day: float = _open_haul_day(place)
		if open_day >= 0.0:
			GameClock.elapsed_days = open_day
			ui._refresh()
			var haul_no_permit: String = String(ShuttleUI.haul_view(place, open_day, 1)["problem"])
			if haul_no_permit == "" or not _texts(row.lines).has(haul_no_permit) or not row.book.disabled:
				problems.append("Haul %s without permit should show problem and disable Book" % place)

	# Hard problem (0 credits): expedition & hauls show short-credits problem and disable Book.
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.credits = 0
	GameClock.elapsed_days = exp_day
	ui._refresh()
	var exp_short: String = String(ShuttleUI.expedition_view(exp_day, 1)["problem"])
	if exp_short == "" or not _texts(ui._exp_lines).has(exp_short) or not ui._exp_book.disabled:
		problems.append("Expedition with 0 credits should show problem and disable Book")
	for place: String in Shuttle.HAULS:
		var open_day: float = _open_haul_day(place)
		if open_day >= 0.0:
			GameClock.elapsed_days = open_day
			ui._refresh()
			var row: ShuttleUI.HaulRow = ui._haul_rows[place]
			var haul_short: String = String(ShuttleUI.haul_view(place, open_day, 1)["problem"])
			if haul_short == "" or not _texts(row.lines).has(haul_short) or not row.book.disabled:
				problems.append("Haul %s with 0 credits should show problem and disable Book" % place)

	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


func test_book_buttons_refuse_when_blocked_book_when_allowed_and_never_book_twice() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []

	# 1. Refusals when blocked (unlicensed): pressing each Book button shows the FarmCommands refusal.
	GameState.shuttle_licensed = false
	var entered: Array[String] = []
	var ui: ShuttleUI = _open_panel(entered)
	var expected_lic_refusal: String = Shuttle.license_problem(GameState.lab_level(), false)
	for key: String in [Shuttle.PHOBOS, Shuttle.DEIMOS, "expedition", Shuttle.BELT, Shuttle.OUTER_MOONS]:
		ui._status.text = ""
		var btn: Button = _book_button(ui, key)
		await _press_and_wait(btn)
		if ui._status.text != expected_lic_refusal:
			problems.append("Refusal on Book_%s: got '%s', expected '%s'" % [key, ui._status.text, expected_lic_refusal])
		if not GameState.shuttle_trips.is_empty() or GameState.credits != 5000 or not entered.is_empty() or not ui.visible:
			problems.append("Blocked Book_%s should not book, charge, enter hub, or close panel" % key)
	_close_panel(ui)

	# 2. Day trips: Phobos and Deimos book when open, enter hub, close, and refuse a second booking.
	for moon: String in Shuttle.MOONS:
		GameState.shuttle_licensed = true
		GameState.shuttle_trips = {}
		# The last booking left the player at that moon; start each one from the farm.
		GameState.player_places.clear()
		GameState.credits = 5000
		GameClock.elapsed_days = 3.0 * HOUR
		entered.clear()
		var moon_ui: ShuttleUI = _open_panel(entered)
		var btn: Button = _book_button(moon_ui, moon)
		await _press_and_wait(btn)
		if not GameState.shuttle_trips.has(GameState.local_player_id) or str(GameState.shuttle_trips[GameState.local_player_id].get("moon", "")) != moon:
			problems.append("Book_%s did not record trip: %s status='%s'" % [moon, GameState.shuttle_trips, moon_ui._status.text])
		if GameState.credits != 5000 - Shuttle.fare():
			problems.append("Book_%s did not charge fare: %d" % [moon, GameState.credits])
		if entered != [ZoneData.hub_scene(StringName(moon))] or moon_ui.visible or moon_ui._status.text != "":
			problems.append("Book_%s should close, clear status, and enter %s hub: entered=%s visible=%s status='%s'" % [moon, moon, entered, moon_ui.visible, moon_ui._status.text])
		# Pressing again does not book twice or charge again.
		await _press_and_wait(btn)
		if GameState.credits != 5000 - Shuttle.fare() or entered.size() != 1 or moon_ui._status.text != FarmCommands.MOON_REFUSAL:
			problems.append("Second press on Book_%s should refuse without double-charging: credits=%d entered=%s status='%s'" % [moon, GameState.credits, entered, moon_ui._status.text])
		_close_panel(moon_ui)

	# 3. Expedition: books on fitting Deimos day, enters Deimos hub, refuses second booking.
	var exp_day: float = _fitting_deimos_day()
	if exp_day < 0.0:
		_put_back(held)
		return "No fitting Deimos day found"
	GameState.shuttle_licensed = true
	GameState.shuttle_trips = {}
	GameState.player_places.clear()
	GameState.credits = 5000
	GameState.camp_supplies = 0
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.player_quest_state[GameState.local_player_id] = { QUEST: _open_entry() }
	GameClock.elapsed_days = exp_day
	entered.clear()
	var exp_ui: ShuttleUI = _open_panel(entered)
	var exp_cost: int = int(GameState.expedition_cost(1)["total"])
	var exp_btn: Button = _book_button(exp_ui, "expedition")
	await _press_and_wait(exp_btn)
	if not GameState.shuttle_trips.has(GameState.local_player_id) or not Shuttle.is_expedition(GameState.shuttle_trips[GameState.local_player_id]):
		problems.append("Book_expedition did not record expedition trip: %s" % [GameState.shuttle_trips])
	if GameState.credits != 5000 - exp_cost:
		problems.append("Book_expedition did not charge %d: credits=%d" % [exp_cost, GameState.credits])
	if entered != [ZoneData.hub_scene(&"deimos")] or exp_ui.visible or exp_ui._status.text != "":
		problems.append("Book_expedition should close and enter Deimos hub: entered=%s visible=%s" % [entered, exp_ui.visible])
	await _press_and_wait(exp_btn)
	if GameState.credits != 5000 - exp_cost or entered.size() != 1 or exp_ui._status.text != FarmCommands.MOON_REFUSAL:
		problems.append("Second press on Book_expedition should refuse without double-charging: status='%s'" % exp_ui._status.text)
	_close_panel(exp_ui)

	# 4. Long hauls: each place books when open, enters its hub, and refuses second booking.
	for place: String in Shuttle.HAULS:
		var open_day: float = _open_haul_day(place)
		if open_day < 0.0:
			problems.append("No open haul day for %s" % place)
			continue
		GameState.shuttle_licensed = true
		GameState.shuttle_trips = {}
		GameState.player_places.clear()
		GameState.credits = 5000
		GameState.camp_supplies = 0
		GameClock.elapsed_days = open_day
		entered.clear()
		var haul_ui: ShuttleUI = _open_panel(entered)
		var haul_cost: int = int(Shuttle.haul_cost(place, 1, 0)["total"])
		var haul_btn: Button = _book_button(haul_ui, place)
		await _press_and_wait(haul_btn)
		if not GameState.shuttle_trips.has(GameState.local_player_id) or str(GameState.shuttle_trips[GameState.local_player_id].get("moon", "")) != place:
			problems.append("Book_%s did not record haul trip: %s" % [place, GameState.shuttle_trips])
		if GameState.credits != 5000 - haul_cost:
			problems.append("Book_%s did not charge %d: credits=%d" % [place, haul_cost, GameState.credits])
		if entered != [ZoneData.hub_scene(StringName(place))] or haul_ui.visible or haul_ui._status.text != "":
			problems.append("Book_%s should close and enter %s hub: entered=%s visible=%s" % [place, place, entered, haul_ui.visible])
		# Reopen: haul row shows away line and disables Book; pressing still refuses without double-charging.
		haul_ui.open()
		var row: ShuttleUI.HaulRow = haul_ui._haul_rows[place]
		if not row.book.disabled or not _texts(row.lines).has(Shuttle.text("haul_already_text")):
			problems.append("After booking %s, haul row should show haul_already_text and disable Book" % place)
		await _press_and_wait(haul_btn)
		if GameState.credits != 5000 - haul_cost or entered.size() != 1 or haul_ui._status.text != FarmCommands.MOON_REFUSAL:
			problems.append("Second press on Book_%s should refuse without double-charging: status='%s'" % [place, haul_ui._status.text])
		_close_panel(haul_ui)

	# 5. _busy guard ignores a second click while a booking is in flight.
	GameState.shuttle_trips = {}
	GameState.player_places.clear()
	GameState.credits = 5000
	GameClock.elapsed_days = 3.0 * HOUR
	entered.clear()
	var busy_ui: ShuttleUI = _open_panel(entered)
	busy_ui._busy = true
	await _press_and_wait(_book_button(busy_ui, Shuttle.PHOBOS))
	if not GameState.shuttle_trips.is_empty() or GameState.credits != 5000 or not entered.is_empty():
		problems.append("Pressing Book while _busy must not book")
	busy_ui._busy = false
	_close_panel(busy_ui)

	_put_back(held)
	return "\n".join(problems)


func test_warnings_show_once_on_the_right_row_and_vanish_when_cleared() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var exp_day: float = _fitting_deimos_day()
	if exp_day < 0.0:
		_put_back(held)
		return "No fitting Deimos day found"

	GameClock.elapsed_days = exp_day
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.player_quest_state[GameState.local_player_id] = { QUEST: _open_entry() }
	GameState.lab_xp = GameState.xp_for_level(20)

	var ui: ShuttleUI = _open_panel()
	var phobos_warn: String = ZoneData.warning_text(&"phobos", 20)
	var deimos_warn: String = ZoneData.warning_text(&"deimos", 20)
	if _texts(ui._lines).count(phobos_warn) != 1 or _texts(ui._lines).count(deimos_warn) != 1:
		problems.append("At lab 20, Phobos and Deimos warnings should appear once each in _lines")
	if _texts(ui._exp_lines).has(deimos_warn):
		problems.append("Deimos warning must not repeat in _exp_lines")
	for place: String in Shuttle.HAULS:
		if _texts(ui._haul_rows[place].lines).has(deimos_warn):
			problems.append("Deimos warning must not appear in %s haul row" % place)

	# Raise lab level to 21 (Phobos band): Phobos warning vanishes, Deimos remains.
	GameState.lab_xp = GameState.xp_for_level(21)
	ui._refresh()
	if _texts(ui._lines).has(phobos_warn) or _texts(ui._lines).count(ZoneData.warning_text(&"deimos", 21)) != 1:
		problems.append("At lab 21, Phobos warning should vanish and Deimos should remain")

	# Raise lab level to 26 (Deimos band): Deimos warning vanishes.
	GameState.lab_xp = GameState.xp_for_level(26)
	ui._refresh()
	if _texts(ui._lines).count(ZoneData.warning_text(&"deimos", 25)) != 0:
		problems.append("At lab 26, Deimos warning should vanish")

	# Haul zone lab-level warnings and sitter warnings: show once on the right row, vanish when cleared.
	for place: String in Shuttle.HAULS:
		var open_day: float = _open_haul_day(place)
		if open_day < 0.0:
			problems.append("No open haul day for %s" % place)
			continue
		var other: String = Shuttle.OUTER_MOONS if place == Shuttle.BELT else Shuttle.BELT
		GameClock.elapsed_days = open_day
		GameState.lab_sitter = {}
		GameState.lab_xp = GameState.xp_for_level(40)
		ui._refresh()

		var zone_warn: String = Shuttle.haul_warning(place, 40)
		var sitter_warn: String = Shuttle.haul_sitter_warning(place, {}, open_day)
		var row_lines: Array[String] = _texts(ui._haul_rows[place].lines)
		if row_lines.count(zone_warn) != 1:
			problems.append("%s should show its level warning once, got %d" % [place, row_lines.count(zone_warn)])
		if row_lines.count(sitter_warn) != 1:
			problems.append("%s should show its sitter warning once, got %d" % [place, row_lines.count(sitter_warn)])
		if _texts(ui._lines).has(zone_warn) or _texts(ui._exp_lines).has(zone_warn) or _texts(ui._haul_rows[other].lines).has(zone_warn):
			problems.append("%s level warning leaked onto another row" % place)
		if _texts(ui._lines).has(sitter_warn) or _texts(ui._exp_lines).has(sitter_warn):
			problems.append("%s sitter warning leaked onto day trips or expedition" % place)

		# Clear level warning by raising lab level to the zone's band start.
		var band_start: int = ZoneData.band(StringName(place)).x
		GameState.lab_xp = GameState.xp_for_level(band_start)
		ui._refresh()
		if _texts(ui._haul_rows[place].lines).has(zone_warn):
			problems.append("%s level warning should vanish at lab %d" % [place, band_start])
		if _texts(ui._haul_rows[place].lines).count(sitter_warn) != 1:
			problems.append("%s sitter warning should remain until sitter is booked" % place)

		# Clear sitter warning by booking the sitter for all days away.
		var today: int = floori(open_day + Shuttle.EPSILON_H / 24.0) + 1
		var days_away: int = Shuttle.haul_nights(place) - 1
		GameState.lab_sitter = LabSitter.new_booking(today + 1, days_away)
		ui._refresh()
		if _texts(ui._haul_rows[place].lines).has(sitter_warn):
			problems.append("%s sitter warning should vanish once sitter covers all %d days" % [place, days_away])

	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


func test_panel_refreshes_when_shuttle_license_changes() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var exp_day: float = _fitting_deimos_day()
	if exp_day < 0.0:
		_put_back(held)
		return "No fitting Deimos day found"

	GameClock.elapsed_days = exp_day
	GameState.shuttle_licensed = false
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.player_quest_state[GameState.local_player_id] = { QUEST: _open_entry() }

	var ui: ShuttleUI = _open_panel()
	var deimos_warn: String = ZoneData.warning_text(&"deimos", 20)
	if not _texts(ui._lines).has(Shuttle.text("terminal_unlicensed")) or _texts(ui._lines).has(deimos_warn) or not ui._exp_book.disabled:
		problems.append("Before license: expected unlicensed line, no warning, and disabled expedition Book")

	# Grant license without manually calling _refresh(): shuttle_license_changed must refresh the open panel.
	GameState.grant_shuttle_license()
	var after_lines: Array[String] = _texts(ui._lines)
	if not after_lines.has(Shuttle.text("terminal_licensed")) or after_lines.has(Shuttle.text("terminal_unlicensed")):
		problems.append("After license change: _lines did not switch to terminal_licensed: %s" % [after_lines])
	if after_lines.count(deimos_warn) != 1:
		problems.append("After license change: Deimos warning should appear once in _lines")
	if ui._exp_book.disabled:
		problems.append("After license change: expedition Book should enable automatically")

	# When hidden, a license change must leave the panel hidden without error.
	ui.close()
	GameState.shuttle_licensed = false
	GameState.shuttle_license_changed.emit()
	if ui.visible:
		problems.append("A closed panel must stay hidden on shuttle_license_changed")

	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


## An open (taken, not finished) quest entry in the shape QuestEngine writes.
func _open_entry() -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1, "carried": {} }
