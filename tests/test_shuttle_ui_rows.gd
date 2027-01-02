extends RefCounted
## ShuttleUI trip rows and warnings (slice 162):
## - day trips per moon, expedition, and haul rows per place appear with the right text
##   when available and reflect license, lab-level, and hard-problem states when not;
## - pressing each Book button drives the Shuttle/FarmCommands path: books when allowed,
##   shows refusal text when not (unlicensed, away, too far from the terminal, closed
##   window, short credits, no permit, no quest), and never books twice;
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
		"phone_count": GameState.phone_count,
		"counts": GameState.action_counts.duplicate(true),
		"camps": GameState.camps_open.duplicate(),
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
	GameState.phone_count = int(held["phone_count"])
	GameState.action_counts = held["counts"]
	GameState.camps_open.assign(held["camps"])


func _park_at_terminal() -> void:
	GameState.rover_transforms[GameState.ROVER] = Transform3D(
		Basis.IDENTITY,
		Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y)
	)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _open_panel(entered: Array[String] = []) -> ShuttleUI:
	var ui: ShuttleUI = ShuttleUI.new()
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

## What the day trips say: each moon's card, then the fare, the party and the license.
func _day_texts(ui: ShuttleUI) -> Array[String]:
	var out: Array[String] = []
	for moon: String in Shuttle.MOONS:
		if moon == Shuttle.HULLABALOO and not GameState.has_reached(Shuttle.PHOBOS):  # its card is hidden
			continue
		out.append_array(_texts(ui._moon_cards[moon].lines))
	out.append_array(_texts(ui._lines))
	return out


func _book_button(ui: ShuttleUI, key: String) -> Button:
	return ui.find_child("Book_" + key, true, false) as Button


func _open_haul_day(place: String) -> float:
	for day: int in 40:
		var t: float = float(day) + 0.1
		if Shuttle.haul_open(place, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


## A day-trip time when `moon` is open, the tunnel is not recalled and the host would book it.
func _open_trip_day(moon: String) -> float:
	for day: int in 40:
		var t: float = float(day) + 3.0 * HOUR
		if Shuttle.trip_problem(moon, GameState.lab_level(), true, GameState.credits, 1, t, true) == "":
			return t
	return -1.0


## A time when `moon` is closed (the host refuses a day trip).
func _closed_trip_day(moon: String) -> float:
	for day: int in 40:
		var t: float = float(day) + 3.0 * HOUR
		if not Shuttle.is_open(moon, t):
			return t
	return -1.0


func _fitting_deimos_day() -> float:
	for day: int in 40:
		var at: float = float(day) + 0.1
		if Shuttle.is_open(Shuttle.DEIMOS, at) and Shuttle.closes_at(Shuttle.DEIMOS, at) >= Shuttle.expedition_end(at) - Shuttle.EPSILON_H / 24.0 and not TunnelRecall.closed(at):
			return at
	return -1.0


## Presses Book_<key> and waits a frame; a missing button is a recorded problem, not a crash.
func _press_key(ui: ShuttleUI, key: String, problems: Array[String]) -> void:
	var button: Button = _book_button(ui, key)
	if button == null:
		problems.append("Book_%s not found" % key)
		return
	button.pressed.emit()
	await _tree().process_frame


func test_deimos_checks_the_wallet_and_stock_with_haul_supplies_reserved() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var who: String = GameState.local_player_id
	GameClock.elapsed_days = _fitting_deimos_day()
	GameState.lab_xp = GameState.xp_for_level(40)
	GameState.player_quest_state[who] = { QUEST: _open_entry() }
	GameState.camp_supplies = Camp.HELD_MOST
	for index: int in Camp.HELD_MOST:
		GameState.shuttle_trips["away_%d" % index] = {"moon": Shuttle.BELT, "ends_at": floorf(GameClock.elapsed_days) + 1.0, "expedition": true}
	var cost: Dictionary = Shuttle.expedition_cost(1, 0, GameState.skill_perk("shuttle_fare", who))
	var full: String = Shuttle.haul_stock_problem(Camp.HELD_MOST, cost)
	for credits: int in [cost.fare, cost.total]:
		GameState.credits = credits
		var view: Dictionary = ShuttleUI.expedition_view(GameClock.elapsed_days, 1)
		var reason: String = GameState.book_expedition(Shuttle.DEIMOS, [who], cost.total, who)
		if view.total != cost.total or not "you have 0 to spare" in view.lines[1]:
			problems.append("Deimos offered supplies reserved for the Belt.")
		if reason == "" or view.problem != reason or (reason == full) != (credits == cost.total):
			problems.append("Wrong Deimos refusal at %d credits: '%s' / '%s'." % [credits, view.problem, reason])
		if GameState.credits != credits or GameState.camp_supplies != Camp.HELD_MOST or GameState.shuttle_trips.has(who):
			problems.append("A refused expedition charged the farm or booked a trip.")
	_put_back(held)
	return "\n".join(problems)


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
	# Day trips: window lines, licensed line, and enabled Book buttons with their text.
	var day_lines: Array[String] = _day_texts(ui)
	for moon: String in Shuttle.MOONS:
		if moon == Shuttle.HULLABALOO:  # hidden until Phobos is reached; its own check is below
			continue
		var win: String = Shuttle.window_line(moon, exp_day)
		if not day_lines.has(win):
			problems.append("Day trips missing window line for %s: %s" % [moon, day_lines])
		var btn: Button = _book_button(ui, moon)
		# Slice 444: a day trip is lit only while its window is open; a closed one is grey and says why.
		if btn == null or not btn.visible or btn.disabled == Shuttle.is_open(moon, exp_day):
			problems.append("Book_%s should be visible, enabled only while its window is open" % moon)
		elif btn.text != Shuttle.text("terminal_book") % Shuttle.moon_name(moon):
			problems.append("Book_%s text mismatch: '%s'" % [moon, btn.text])
	# Hullabaloo's card is hidden until somebody has been to Phobos; then it has its hours and its button.
	var far_card: ShuttleUI.PlaceCard = ui._moon_cards[Shuttle.HULLABALOO]
	var counts: Dictionary = GameState.action_counts.duplicate(true)
	GameState.action_counts.clear()
	ui._refresh()
	if far_card.book.is_visible_in_tree():
		problems.append("Hullabaloo's card should wait for Phobos")
	GameState._count_quest_action(GameState.local_player_id, GameState.REACHED_PREFIX + Shuttle.PHOBOS)
	ui._refresh()
	if not far_card.book.is_visible_in_tree() or far_card.book.disabled == Shuttle.is_open(Shuttle.HULLABALOO, exp_day) \
			or far_card.book.text != Shuttle.text("terminal_book") % Shuttle.moon_name(Shuttle.HULLABALOO) \
			or not _texts(far_card.lines).has(Shuttle.window_line(Shuttle.HULLABALOO, exp_day)):
		problems.append("Hullabaloo's card needs its hours and its button: %s, '%s'" % [_texts(far_card.lines), far_card.book.text])
	GameState.action_counts = counts
	ui._refresh()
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
	var unlic_day_lines: Array[String] = _day_texts(ui)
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
	var exp_permit_text: String = Shuttle.text("expedition_no_permit_text") % [SP811.integer(GameState.lab_gate_level("expedition_permit")), SP811.integer(GameState.lab_level())]
	if exp_no_permit != exp_permit_text:
		problems.append("Expedition no-permit problem should be the permit text: '%s'" % exp_no_permit)
	if exp_no_permit == "" or not _texts(ui._exp_lines).has(exp_no_permit) or not ui._exp_book.disabled:
		problems.append("Expedition without permit should show problem and disable Book")
	for place: String in Shuttle.HAULS:
		var row: ShuttleUI.HaulRow = ui._haul_rows[place]
		var open_day: float = _open_haul_day(place)
		if open_day >= 0.0:
			GameClock.elapsed_days = open_day
			ui._refresh()
			var haul_no_permit: String = String(ShuttleUI.haul_view(place, open_day, 1)["problem"])
			var haul_permit_text: String = Shuttle.text("haul_no_permit_text") % [Shuttle.haul_name(place), SP811.integer(GameState.lab_gate_level("expedition_permit")), SP811.integer(GameState.lab_level())]
			if haul_no_permit != haul_permit_text:
				problems.append("Haul %s no-permit problem should be the permit text: '%s'" % [place, haul_no_permit])
			if haul_no_permit == "" or not _texts(row.lines).has(haul_no_permit) or not row.book.disabled:
				problems.append("Haul %s without permit should show problem and disable Book" % place)

	# Hard problem (0 credits): expedition & hauls show short-credits problem and disable Book.
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.credits = 0
	GameClock.elapsed_days = exp_day
	ui._refresh()
	var exp_short: String = String(ShuttleUI.expedition_view(exp_day, 1)["problem"])
	if exp_short == exp_no_permit:
		problems.append("Expedition short-credits problem should differ from the permit problem: '%s'" % exp_short)
	if exp_short == "" or not _texts(ui._exp_lines).has(exp_short) or not ui._exp_book.disabled:
		problems.append("Expedition with 0 credits should show problem and disable Book")
	for place: String in Shuttle.HAULS:
		var open_day: float = _open_haul_day(place)
		if open_day >= 0.0:
			GameClock.elapsed_days = open_day
			ui._refresh()
			var row: ShuttleUI.HaulRow = ui._haul_rows[place]
			var haul_short: String = String(ShuttleUI.haul_view(place, open_day, 1)["problem"])
			if haul_short == String(Shuttle.text("haul_no_permit_text") % [Shuttle.haul_name(place), SP811.integer(GameState.lab_gate_level("expedition_permit")), SP811.integer(GameState.lab_level())]):
				problems.append("Haul %s short-credits problem should differ from the permit problem" % place)
			if haul_short == "" or not _texts(row.lines).has(haul_short) or not row.book.disabled:
				problems.append("Haul %s with 0 credits should show problem and disable Book" % place)

	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


func test_book_buttons_refuse_when_blocked_book_when_allowed_and_never_book_twice() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []

	# 1. Refusals when blocked (unlicensed): pressing each Book button shows the FarmCommands refusal.
	# The expedition and haul Book buttons are disabled in this state, so pressing them is a
	# handler-level check (the host refuses the same way); the day-trip buttons stay enabled.
	GameState.shuttle_licensed = false
	var entered: Array[String] = []
	var ui: ShuttleUI = _open_panel(entered)
	var expected_lic_refusal: String = Shuttle.license_problem(GameState.lab_level(), false)
	for key: String in [Shuttle.PHOBOS, Shuttle.DEIMOS, "expedition", Shuttle.BELT, Shuttle.OUTER_MOONS]:
		ui._status.text = ""
		var blocked_btn: Button = _book_button(ui, key)
		if blocked_btn != null and blocked_btn.disabled != (key != Shuttle.PHOBOS and key != Shuttle.DEIMOS):
			problems.append("Book_%s disabled state wrong when unlicensed: %s" % [key, blocked_btn.disabled])
		await _press_key(ui, key, problems)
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
		var trip_day: float = _open_trip_day(moon)
		if trip_day < 0.0:
			problems.append("No open day-trip time for %s" % moon)
			continue
		GameClock.elapsed_days = trip_day
		entered.clear()
		var moon_ui: ShuttleUI = _open_panel(entered)
		await _press_key(moon_ui, moon, problems)
		if not GameState.shuttle_trips.has(GameState.local_player_id) or str(GameState.shuttle_trips[GameState.local_player_id].get("moon", "")) != moon:
			problems.append("Book_%s did not record trip: %s status='%s'" % [moon, GameState.shuttle_trips, moon_ui._status.text])
		if GameState.credits != 5000 - Shuttle.fare():
			problems.append("Book_%s did not charge fare: %d" % [moon, GameState.credits])
		if entered != [ZoneData.hub_scene(StringName(moon))] or moon_ui.visible or moon_ui._status.text != "":
			problems.append("Book_%s should close, clear status, and enter %s hub: entered=%s visible=%s status='%s'" % [moon, moon, entered, moon_ui.visible, moon_ui._status.text])
		# Pressing again does not book twice or charge again.
		var moon_trip: Dictionary = GameState.shuttle_trips.get(GameState.local_player_id, {}).duplicate()
		await _press_key(moon_ui, moon, problems)
		if GameState.shuttle_trips.get(GameState.local_player_id, {}) != moon_trip:
			problems.append("Second press on Book_%s changed the trip: %s" % [moon, GameState.shuttle_trips])
		if GameState.credits != 5000 - Shuttle.fare() or entered.size() != 1 or moon_ui._status.text != FarmCommands.MOON_REFUSAL:
			problems.append("Second press on Book_%s should refuse without double-charging: credits=%d entered=%s status='%s'" % [moon, GameState.credits, entered, moon_ui._status.text])
		_close_panel(moon_ui)

	# 3. Expedition: books on fitting Deimos day, enters Deimos hub, refuses second booking.
	var exp_day: float = _fitting_deimos_day()
	if exp_day < 0.0:
		problems.append("No fitting Deimos day found")
	else:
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
		await _press_key(exp_ui, "expedition", problems)
		if not GameState.shuttle_trips.has(GameState.local_player_id) or not Shuttle.is_expedition(GameState.shuttle_trips[GameState.local_player_id]):
			problems.append("Book_expedition did not record expedition trip: %s" % [GameState.shuttle_trips])
		if GameState.credits != 5000 - exp_cost:
			problems.append("Book_expedition did not charge %d: credits=%d" % [exp_cost, GameState.credits])
		if entered != [ZoneData.hub_scene(&"deimos")] or exp_ui.visible or exp_ui._status.text != "":
			problems.append("Book_expedition should close and enter Deimos hub: entered=%s visible=%s" % [entered, exp_ui.visible])
		var exp_trip: Dictionary = GameState.shuttle_trips.get(GameState.local_player_id, {}).duplicate()
		await _press_key(exp_ui, "expedition", problems)
		if GameState.shuttle_trips.get(GameState.local_player_id, {}) != exp_trip:
			problems.append("Second press on Book_expedition changed the trip: %s" % [GameState.shuttle_trips])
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
		await _press_key(haul_ui, place, problems)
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
		var haul_trip: Dictionary = GameState.shuttle_trips.get(GameState.local_player_id, {}).duplicate()
		await _press_key(haul_ui, place, problems)
		if GameState.shuttle_trips.get(GameState.local_player_id, {}) != haul_trip:
			problems.append("Second press on Book_%s changed the trip: %s" % [place, GameState.shuttle_trips])
		if GameState.credits != 5000 - haul_cost or entered.size() != 1 or haul_ui._status.text != FarmCommands.MOON_REFUSAL:
			problems.append("Second press on Book_%s should refuse without double-charging: status='%s'" % [place, haul_ui._status.text])
		_close_panel(haul_ui)

	# 5. _busy guard ignores a second click while a booking is in flight.
	GameState.shuttle_trips = {}
	GameState.player_places.clear()
	GameState.credits = 5000
	GameClock.elapsed_days = maxf(_open_trip_day(Shuttle.PHOBOS), 0.0)
	entered.clear()
	var busy_ui: ShuttleUI = _open_panel(entered)
	busy_ui._busy = true
	await _press_key(busy_ui, Shuttle.PHOBOS, problems)
	if not GameState.shuttle_trips.is_empty() or GameState.credits != 5000 or not entered.is_empty():
		problems.append("Pressing Book while _busy must not book")
	busy_ui._busy = false
	_close_panel(busy_ui)

	_put_back(held)
	return "\n".join(problems)


func test_book_buttons_refuse_with_the_blocking_reason() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var entered: Array[String] = []
	var exp_day: float = _fitting_deimos_day()
	var closed_day: float = _closed_trip_day(Shuttle.PHOBOS)
	var haul_day: float = _open_haul_day(Shuttle.BELT)
	if exp_day < 0.0 or closed_day < 0.0 or haul_day < 0.0:
		_put_back(held)
		return "No usable day found (expedition %s, closed %s, haul %s)" % [exp_day, closed_day, haul_day]
	var ui: ShuttleUI = _open_panel(entered)

	# Closed window: the day trip is refused with the window text.
	GameClock.elapsed_days = closed_day
	ui._refresh()
	await _press_key(ui, Shuttle.PHOBOS, problems)
	_expect_refusal(ui, "closed window", Shuttle.text("moon_down_text") % Shuttle.window_line(Shuttle.PHOBOS, closed_day), problems)

	# Short credits: the day trip is refused with the short-credits text.
	GameClock.elapsed_days = _open_trip_day(Shuttle.PHOBOS)
	GameState.credits = 0
	ui._refresh()
	await _press_key(ui, Shuttle.PHOBOS, problems)
	var short_text: String = Shuttle.text("short_text") % [Shuttle.moon_name(Shuttle.PHOBOS), SP811.integer(Shuttle.fare()), SP811.integer(Shuttle.fare()), SP811.integer(1), SP811.integer(0)]
	_expect_refusal(ui, "short credits", short_text, problems)

	# Rover away from the terminal: the host refuses with the far text.
	GameState.credits = 5000
	GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x + 500.0, 0.5, Shuttle.TERMINAL_AT.y + 500.0))
	ui._refresh()
	await _press_key(ui, Shuttle.PHOBOS, problems)
	_expect_refusal(ui, "far from the terminal", Shuttle.text("far_text"), problems)
	_park_at_terminal()

	# Expedition without the permit, then with it but without the quest (the press bypasses the disabled button).
	GameClock.elapsed_days = exp_day
	GameState.lab_xp = GameState.xp_for_level(20)
	ui._refresh()
	await _press_key(ui, "expedition", problems)
	_expect_refusal(ui, "no permit", Shuttle.text("expedition_no_permit_text") % [SP811.integer(GameState.lab_gate_level("expedition_permit")), SP811.integer(GameState.lab_level())], problems)
	GameState.lab_gates_kept.append("expedition_permit")
	ui._refresh()
	await _press_key(ui, "expedition", problems)
	_expect_refusal(ui, "no quest", Shuttle.text("expedition_no_quest_text"), problems)

	# Haul without the permit, and with it but short of credits.
	GameClock.elapsed_days = haul_day
	GameState.lab_gates_kept.clear()
	ui._refresh()
	await _press_key(ui, Shuttle.BELT, problems)
	_expect_refusal(ui, "haul no permit", Shuttle.text("haul_no_permit_text") % [Shuttle.haul_name(Shuttle.BELT), SP811.integer(GameState.lab_gate_level("expedition_permit")), SP811.integer(GameState.lab_level())], problems)
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.credits = 0
	ui._refresh()
	await _press_key(ui, Shuttle.BELT, problems)
	if ui._status.text == "" or not ui._status.text.contains(Shuttle.haul_name(Shuttle.BELT)) or ui._status.text == Shuttle.text("haul_no_permit_text") % [Shuttle.haul_name(Shuttle.BELT), SP811.integer(GameState.lab_gate_level("expedition_permit")), SP811.integer(GameState.lab_level())]:
		problems.append("Haul short credits: unexpected refusal '%s'" % ui._status.text)
	if not GameState.shuttle_trips.is_empty() or GameState.credits != 0 or not entered.is_empty() or not ui.visible:
		problems.append("Refusals must not book, charge, enter a hub or close the panel")

	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


## A refusal shows `expected` and leaves the panel open with nothing booked.
func _expect_refusal(ui: ShuttleUI, label: String, expected: String, problems: Array[String]) -> void:
	if ui._status.text != expected:
		problems.append("Refusal (%s): got '%s', expected '%s'" % [label, ui._status.text, expected])
	if not GameState.shuttle_trips.is_empty() or not ui.visible:
		problems.append("Refusal (%s) must not book or close the panel" % label)
	ui._status.text = ""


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
	if _day_texts(ui).count(phobos_warn) != 1 or _day_texts(ui).count(deimos_warn) != 1:
		problems.append("At lab 20, Phobos and Deimos warnings should appear once each in _lines")
	if _texts(ui._exp_lines).has(deimos_warn):
		problems.append("Deimos warning must not repeat in _exp_lines")
	for place: String in Shuttle.HAULS:
		if _texts(ui._haul_rows[place].lines).has(deimos_warn):
			problems.append("Deimos warning must not appear in %s haul row" % place)

	# Raise lab level to 21 (Phobos band): Phobos warning vanishes, Deimos remains.
	GameState.lab_xp = GameState.xp_for_level(21)
	ui._refresh()
	var deimos_warn_21: String = ZoneData.warning_text(&"deimos", 21)
	if ZoneData.warning_text(&"phobos", 21) != "" or deimos_warn_21 == "":
		problems.append("Precondition: Phobos should need no warning at lab 21 and Deimos still should")
	if _day_texts(ui).has(phobos_warn) or _day_texts(ui).count(deimos_warn_21) != 1:
		problems.append("At lab 21, Phobos warning should vanish and Deimos should remain")
	if _day_texts(ui) != ShuttleUI.lines(GameClock.elapsed_days, true, []):
		problems.append("At lab 21, the day-trip lines should equal the view: %s" % [_day_texts(ui)])

	# Raise lab level to 26 (Deimos band): Deimos warning vanishes.
	GameState.lab_xp = GameState.xp_for_level(26)
	ui._refresh()
	if ZoneData.warning_text(&"deimos", 26) != "" or ZoneData.warning_text(&"deimos", 25) == "":
		problems.append("Precondition: Deimos warning should end exactly at lab 26")
	if _day_texts(ui).has(ZoneData.warning_text(&"deimos", 25)) or _day_texts(ui).has(deimos_warn_21) or _day_texts(ui) != ShuttleUI.lines(GameClock.elapsed_days, true, []):
		problems.append("At lab 26, Deimos warning should vanish: %s" % [_day_texts(ui)])

	# Haul zone lab-level warnings and sitter warnings: show once on the right row, vanish when cleared.
	for place: String in Shuttle.HAULS:
		var open_day: float = _open_haul_day(place)
		if open_day < 0.0:
			problems.append("No open haul day for %s" % place)
			continue
		var other: String = Shuttle.OUTER_MOONS if place == Shuttle.BELT else Shuttle.BELT
		GameClock.elapsed_days = open_day
		GameState.lab_sitter = {}
		var warn_level: int = ZoneData.band(StringName(place)).x - 1
		GameState.lab_xp = GameState.xp_for_level(warn_level)
		ui._refresh()

		var zone_warn: String = Shuttle.haul_warning(place, warn_level)
		var sitter_warn: String = Shuttle.haul_sitter_warning(place, {}, open_day)
		if zone_warn == "" or sitter_warn == "":
			problems.append("Precondition: %s needs both warnings at lab %d (zone '%s', sitter '%s')" % [place, warn_level, zone_warn, sitter_warn])
			continue
		var row_lines: Array[String] = _texts(ui._haul_rows[place].lines)
		if row_lines.count(zone_warn) != 1:
			problems.append("%s should show its level warning once, got %d" % [place, row_lines.count(zone_warn)])
		if row_lines.count(sitter_warn) != 1:
			problems.append("%s should show its sitter warning once, got %d" % [place, row_lines.count(sitter_warn)])
		if _day_texts(ui).has(zone_warn) or _texts(ui._exp_lines).has(zone_warn) or _texts(ui._haul_rows[other].lines).has(zone_warn):
			problems.append("%s level warning leaked onto another row" % place)
		if _day_texts(ui).has(sitter_warn) or _texts(ui._exp_lines).has(sitter_warn):
			problems.append("%s sitter warning leaked onto day trips or expedition" % place)

		# Clear level warning by raising lab level to the zone's band start.
		var band_start: int = ZoneData.band(StringName(place)).x
		GameState.lab_xp = GameState.xp_for_level(band_start)
		ui._refresh()
		if Shuttle.haul_warning(place, band_start) != "":
			problems.append("Precondition: %s needs no level warning at lab %d" % [place, band_start])
		if _texts(ui._haul_rows[place].lines).has(zone_warn) or _texts(ui._haul_rows[place].lines) != ShuttleUI.haul_view(place, open_day, 1)["lines"]:
			problems.append("%s level warning should vanish at lab %d: %s" % [place, band_start, _texts(ui._haul_rows[place].lines)])
		if _texts(ui._haul_rows[place].lines).count(sitter_warn) != 1:
			problems.append("%s sitter warning should remain until sitter is booked" % place)

		# Clear sitter warning by booking the sitter for all days away.
		var today: int = floori(open_day + Shuttle.EPSILON_H / 24.0) + 1
		var days_away: int = Shuttle.haul_nights(place) - 1
		GameState.lab_sitter = LabSitter.new_booking(today + 1, days_away)
		ui._refresh()
		if Shuttle.haul_sitter_warning(place, GameState.lab_sitter, open_day) != "":
			problems.append("Precondition: the booking should cover %s's %d days" % [place, days_away])
		if _texts(ui._haul_rows[place].lines).has(sitter_warn) or _texts(ui._haul_rows[place].lines) != ShuttleUI.haul_view(place, open_day, 1)["lines"]:
			problems.append("%s sitter warning should vanish once sitter covers all %d days: %s" % [place, days_away, _texts(ui._haul_rows[place].lines)])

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
	if not _day_texts(ui).has(Shuttle.text("terminal_unlicensed")) or _day_texts(ui).has(deimos_warn) or not ui._exp_book.disabled:
		problems.append("Before license: expected unlicensed line, no warning, and disabled expedition Book")

	# Grant license without manually calling _refresh(): shuttle_license_changed must refresh the open panel.
	GameState.grant_shuttle_license()
	var after_lines: Array[String] = _day_texts(ui)
	if not after_lines.has(Shuttle.text("terminal_licensed")) or after_lines.has(Shuttle.text("terminal_unlicensed")):
		problems.append("After license change: _lines did not switch to terminal_licensed: %s" % [after_lines])
	if after_lines.count(deimos_warn) != 1:
		problems.append("After license change: Deimos warning should appear once in _lines")
	if ui._exp_book.disabled:
		problems.append("After license change: expedition Book should enable automatically")

	# When hidden, a license change must leave the panel hidden without error, and
	# reopening it shows the new (unlicensed) state.
	ui.close()
	GameState.shuttle_licensed = false
	GameState.shuttle_license_changed.emit()
	if ui.visible:
		problems.append("A closed panel must stay hidden on shuttle_license_changed")
	ui.open()
	if not _day_texts(ui).has(Shuttle.text("terminal_unlicensed")) or not ui._exp_book.disabled:
		problems.append("Reopened panel should show the unlicensed state")

	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


## An open (taken, not finished) quest entry in the shape QuestEngine writes.
func _open_entry() -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1, "carried": {} }


## The moon is up, but the trip would run past the recall: Book is grey and gives that reason.
func test_a_window_that_is_open_too_late_greys_the_book_button_with_the_reason() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	GameState.lab_xp = GameState.xp_for_level(30)
	for moon: String in Shuttle.MOONS:
		if moon == Shuttle.HULLABALOO:  # its window shuts at 13:00, so no trip there is ever too late (slice 427)
			var hours: Array = range(24 * 14).filter(func(i: int) -> bool: return Shuttle.is_open(moon, (i + 0.5) * HOUR))
			if hours.size() != 4 * 14 or hours.any(func(i: int) -> bool: return Shuttle.recall_problem(moon, (i + 0.5) * HOUR) != ""):
				problems.append("Hullabaloo is open four hours a day, and never too late: %s" % [hours])
			continue
		var late: float = -1.0
		for i: int in 24 * 14:
			if Shuttle.is_open(moon, i * HOUR) and Shuttle.recall_problem(moon, i * HOUR) != "" and not TunnelRecall.closed(i * HOUR):
				late = i * HOUR
				break
		if late < 0.0:
			problems.append("No late window for %s" % moon)
			continue
		GameClock.elapsed_days = late
		var ui: ShuttleUI = _open_panel()
		var why: String = Shuttle.trip_problem(moon, GameState.lab_level(), true, 100000, 1, late, true)
		var button: Button = _book_button(ui, moon)
		if button == null or not button.disabled or button.tooltip_text != why or why == "":
			problems.append("Book_%s must be grey and say '%s'" % [moon, why])
		if not ui.find_children("*", "Label", true, false).any(func(label: Node) -> bool: return (label as Label).text == why):
			problems.append("The panel must show why %s can't be booked" % moon)
		_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)
