extends RefCounted
## ShuttleUI soft level warnings (docs/design/zones.md section 7.1, slice 161):
## Shuttle.trip_zone maps the moons to ZoneData ids; ShuttleUI.lines shows
## ZoneData.warning_text once under the zone's band (the expedition section does not
## repeat it: an unlicensed player always has a hard problem there), the haul view hides
## its level warning under a hard problem but keeps the sitter line, and Book is never
## disabled by a warning nor trip_problem changed. A guest's copy is FarmSync-mirrored.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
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
		"seed": GameState.world_seed,
	}
	GameState.set_world_seed(616161)
	GameState.credits = 5000
	GameState.shuttle_licensed = true
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.camp_supplies = 0
	GameState.lab_sitter = {}
	GameState.shuttle_trips = {}
	GameState.player_quest_state = {}
	GameState.lab_gates_kept.clear()
	GameClock.elapsed_days = 3.0 * HOUR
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
	GameState.set_world_seed(int(held["seed"]))


func _open_haul_day(place: String) -> float:
	for day: int in 40:
		var t: float = float(day) + 0.1
		if Shuttle.haul_open(place, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


func test_trip_zone_maps_shuttles_and_rejects_non_shuttle_places() -> String:
	var problems: Array[String] = []
	if Shuttle.trip_zone(Shuttle.DEIMOS) != &"deimos":
		problems.append("Deimos should map to &'deimos', got %s" % Shuttle.trip_zone(Shuttle.DEIMOS))
	if Shuttle.trip_zone(Shuttle.PHOBOS) != &"phobos":
		problems.append("Phobos should map to &'phobos', got %s" % Shuttle.trip_zone(Shuttle.PHOBOS))
	if Shuttle.trip_zone(Shuttle.BELT) != &"" or Shuttle.trip_zone(Shuttle.OUTER_MOONS) != &"":
		problems.append("Long-haul places should not map to a trip zone (moons only)")
	for none: String in ["luna", "", "lava_tubes"]:
		if Shuttle.trip_zone(none) != &"":
			problems.append("'%s' should map to &\"\", got %s" % [none, Shuttle.trip_zone(none)])
	return "\n".join(problems)



func _fitting_deimos_day() -> float:
	for day: int in 40:
		var at: float = float(day) + 0.1
		if Shuttle.is_open(Shuttle.DEIMOS, at) and Shuttle.closes_at(Shuttle.DEIMOS, at) >= Shuttle.expedition_end(at) - Shuttle.EPSILON_H / 24.0 and not TunnelRecall.closed(at):
			return at
	return -1.0


func _open_panel() -> ShuttleUI:
	var ui: ShuttleUI = ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui._refresh()
	return ui


func _close_panel(ui: ShuttleUI) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(ui)
	ui.free()


func _texts(box: Node) -> Array[String]:
	var out: Array[String] = []
	for child: Node in box.get_children():
		if child is Label:
			out.append((child as Label).text)
	return out


func test_day_trip_lines_show_warning_under_band_and_hide_when_unlicensed() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var base: int = ShuttleUI.lines(GameClock.elapsed_days, false).size()  # no warning can show
	# Level 20: below Phobos (21) and Deimos (26).
	GameState.lab_xp = GameState.xp_for_level(20)
	var at_20: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	var warn_phobos_20: String = ZoneData.warning_text(&"phobos", 20)
	var warn_deimos_20: String = ZoneData.warning_text(&"deimos", 20)
	if warn_phobos_20 == "" or warn_deimos_20 == "":
		problems.append("Both warnings should have text at lab 20")
	if not at_20.has(warn_phobos_20) or not at_20.has(warn_deimos_20) or at_20.size() != base + 2:
		problems.append("At lab 20, both Phobos and Deimos warnings should show once: %s" % [at_20])
	# Level 21: at Phobos's band, still below Deimos (26).
	GameState.lab_xp = GameState.xp_for_level(21)
	if ZoneData.warning_text(&"phobos", 21) != "":
		problems.append("Phobos should have no warning text at its band (21)")
	var at_21: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	if at_21.size() != base + 1 or not at_21.has(ZoneData.warning_text(&"deimos", 21)):
		problems.append("At lab 21 only Deimos should warn: %s" % [at_21])
	# Level 22: above Phobos, still below Deimos.
	GameState.lab_xp = GameState.xp_for_level(22)
	var at_22: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	if at_22.size() != base + 1 or not at_22.has(ZoneData.warning_text(&"deimos", 22)):
		problems.append("At lab 22, only Deimos should warn: %s" % [at_22])
	# Level 25: one under Deimos.
	GameState.lab_xp = GameState.xp_for_level(25)
	if not ShuttleUI.lines(GameClock.elapsed_days, true).has(ZoneData.warning_text(&"deimos", 25)):
		problems.append("Deimos should warn at lab 25")
	# Level 26: at Deimos's band, neither warns.
	GameState.lab_xp = GameState.xp_for_level(26)
	if ZoneData.warning_text(&"deimos", 26) != "" or ZoneData.warning_text(&"phobos", 26) != "":
		problems.append("No warning text at or above the band (26)")
	var at_26: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	if at_26.size() != base:
		problems.append("At lab 26, neither moon should warn: %s" % [at_26])
	# Unlicensed (hard problem): warning is hidden.
	GameState.lab_xp = GameState.xp_for_level(20)
	var unlicensed: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, false)
	if unlicensed.has(warn_phobos_20) or unlicensed.has(warn_deimos_20):
		problems.append("Unlicensed day-trip lines should hide warnings: %s" % [unlicensed])
	_put_back(held)
	return "\n".join(problems)


func test_a_guest_copy_reads_the_same_lab_level_from_the_farm_sync() -> String:
	# lab_xp is mirrored to guests (FarmSync.SHOWN_BY, lab_xp_changed), and lines() reads
	# only GameState.lab_level(), so a guest shows the host's warnings.
	var held: Dictionary = _globals()
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var host: GameStateScript = GameStateScript.new()
	host.build_registry()
	host.set_world_seed(616161)
	host.local_player_id = HOST
	host.lab_xp = host.xp_for_level(23)
	host.shuttle_licensed = true
	var guest: GameStateScript = GameStateScript.new()
	guest.build_registry()
	guest.set_world_seed(616161)
	guest.local_player_id = GUEST
	FarmCommands.guest = true
	var why: String = FarmSync.join(FarmSync.capture(host), guest)
	FarmCommands.guest = held_guest
	if why != "":
		problems.append("The guest could not join: %s" % why)
	elif guest.lab_level() != host.lab_level() or guest.lab_level() != 23:
		problems.append("A guest's lab level should match the host's (23), got %d / %d" % [guest.lab_level(), host.lab_level()])
	elif not guest.shuttle_licensed:
		problems.append("A guest should see the host's shuttle licence (FarmSync shuttle_license_changed)")
	guest.free()
	host.free()
	_put_back(held)
	return "\n".join(problems)


func test_book_buttons_stay_enabled_with_warning_and_trip_problem_is_unchanged() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	GameState.lab_xp = GameState.xp_for_level(20)
	if Shuttle.trip_problem(Shuttle.DEIMOS, 20, true, GameState.credits, 1, GameClock.elapsed_days, true) != "":
		problems.append("trip_problem must stay empty below Deimos's band")
	var ui: ShuttleUI = _open_panel()
	var book_phobos: Button = ui.find_child("Book_" + Shuttle.PHOBOS, true, false) as Button
	var book_deimos: Button = ui.find_child("Book_" + Shuttle.DEIMOS, true, false) as Button
	if book_phobos == null or book_phobos.disabled or book_deimos == null or book_deimos.disabled:
		problems.append("Day-trip Book buttons must stay enabled with only a warning")
	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


func test_non_playable_haul_row_is_hidden_with_no_lines() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var ui: ShuttleUI = _open_panel()
	var row := ShuttleUI.HaulRow.new()
	row.title = Label.new()
	row.lines = VBoxContainer.new()
	row.lines.add_child(Label.new())
	row.book = Button.new()
	ui.add_child(row.title)
	ui.add_child(row.lines)
	ui.add_child(row.book)
	ui._haul_rows["nowhere"] = row
	ui._refresh()
	if row.title.visible or row.lines.visible or row.book.visible:
		problems.append("Non-playable haul row must hide its title, lines, and book button")
	if not _texts(row.lines).is_empty():
		problems.append("Non-playable haul row must clear its lines: %s" % [_texts(row.lines)])
	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


func test_expedition_warning_shows_exactly_once_when_it_can_be_booked() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var day: float = _fitting_deimos_day()
	if day < 0.0:
		_put_back(held)
		return "No fitting Deimos day found"
	GameClock.elapsed_days = day
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.lab_gates_kept.append("expedition_permit")  # the permit asks for 30; a kept gate is open
	GameState.player_quest_state[GameState.local_player_id] = { QUEST: {} }
	var warning: String = ZoneData.warning_text(&"deimos", 20)
	var view: Dictionary = ShuttleUI.expedition_view(day, 1)
	if String(view["problem"]) != "":
		problems.append("Fixture should allow an expedition, got: %s" % view["problem"])
	if (view["lines"] as Array).has(warning):
		problems.append("expedition_view must not repeat the Deimos warning (lines() shows it): %s" % [view["lines"]])
	var ui: ShuttleUI = _open_panel()
	var shown: int = _texts(ui._lines).count(warning) + _texts(ui._exp_lines).count(warning)
	if shown != 1:
		problems.append("Licensed: the Deimos warning should render exactly once, got %d" % shown)
	if ui._exp_book.disabled:
		problems.append("The expedition Book button must stay enabled with only a warning")
	_close_panel(ui)
	# Unlicensed: the license problem always comes first, so there is never a bookable
	# expedition without the day-trip warning line (or with a missing explanation).
	GameState.shuttle_licensed = false
	var unlicensed: Dictionary = ShuttleUI.expedition_view(day, 1)
	if String(unlicensed["problem"]) == "":
		problems.append("An unlicensed player must have an expedition problem")
	var ui2: ShuttleUI = _open_panel()
	var shown2: int = _texts(ui2._lines).count(warning) + _texts(ui2._exp_lines).count(warning)
	if shown2 != 0 or not ui2._exp_book.disabled:
		problems.append("Unlicensed: no warning and Book disabled, got %d" % shown2)
	_close_panel(ui2)
	_put_back(held)
	return "\n".join(problems)


func test_hard_problem_hides_level_warning_but_not_sitter_line() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	# Expedition view with a hard problem (0 credits) must not show the warning.
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.credits = 0
	var exp_view: Dictionary = ShuttleUI.expedition_view(GameClock.elapsed_days, 1)
	if String(exp_view["problem"]) == "":
		problems.append("Expected a hard problem on expedition_view with 0 credits")
	if (exp_view["lines"] as Array).has(ZoneData.warning_text(&"deimos", 20)):
		problems.append("expedition_view must not carry the warning: %s" % [exp_view["lines"]])
	# Haul view: at lab 40 and an open day, warning shows; with 0 credits, warning hides.
	var open_day: float = _open_haul_day(Shuttle.BELT)
	if open_day < 0.0:
		_put_back(held)
		return "No open belt day found"
	GameClock.elapsed_days = open_day
	GameState.credits = 5000
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.lab_xp = GameState.xp_for_level(40)
	var warning: String = Shuttle.haul_warning(Shuttle.BELT, 40)
	var sitter: String = Shuttle.haul_sitter_warning(Shuttle.BELT, GameState.lab_sitter, open_day)
	if warning == "" or sitter == "":
		problems.append("Fixture needs both a level warning and a sitter warning")
	var haul_ok: Dictionary = ShuttleUI.haul_view(Shuttle.BELT, open_day, 1)
	if String(haul_ok["problem"]) != "" or not (haul_ok["lines"] as Array).has(warning) or not (haul_ok["lines"] as Array).has(sitter):
		problems.append("Haul view below belt band with no problem should show both warnings: %s" % [haul_ok])
	GameState.credits = 0
	var haul_bad: Dictionary = ShuttleUI.haul_view(Shuttle.BELT, open_day, 1)
	if String(haul_bad["problem"]) == "" or (haul_bad["lines"] as Array).has(warning):
		problems.append("A hard problem in haul_view must hide the level warning: %s" % [haul_bad["lines"]])
	if not (haul_bad["lines"] as Array).has(sitter):
		problems.append("The sitter warning must still show under a hard problem: %s" % [haul_bad["lines"]])
	_put_back(held)
	return "\n".join(problems)


func test_haul_book_is_enabled_when_only_a_warning_shows() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var open_day: float = _open_haul_day(Shuttle.BELT)
	if open_day < 0.0:
		_put_back(held)
		return "No open belt day found"
	GameClock.elapsed_days = open_day
	GameState.lab_gates_kept.append("expedition_permit")
	GameState.lab_xp = GameState.xp_for_level(40)
	var view: Dictionary = ShuttleUI.haul_view(Shuttle.BELT, open_day, 1)
	if String(view["problem"]) != "":
		problems.append("Fixture should allow a belt haul, got: %s" % view["problem"])
	var ui: ShuttleUI = _open_panel()
	if ui._haul_rows.is_empty() or not ui._haul_rows.has(Shuttle.BELT):
		problems.append("The panel should have a belt haul row")
	else:
		var row: ShuttleUI.HaulRow = ui._haul_rows[Shuttle.BELT]
		if not _texts(row.lines).has(Shuttle.haul_warning(Shuttle.BELT, 40)):
			problems.append("The belt row should show the level warning: %s" % [_texts(row.lines)])
		if row.book.disabled:
			problems.append("The belt Book button must stay enabled with only a warning")
	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)


func test_non_playable_haul_row_is_hidden_with_no_lines() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var ui: ShuttleUI = _open_panel()
	var row := ShuttleUI.HaulRow.new()
	row.title = Label.new()
	row.lines = VBoxContainer.new()
	row.lines.add_child(Label.new())
	row.book = Button.new()
	ui.add_child(row.title)
	ui.add_child(row.lines)
	ui.add_child(row.book)
	ui._haul_rows["nowhere"] = row
	ui._refresh()
	if row.title.visible or row.lines.visible or row.book.visible:
		problems.append("Non-playable haul row must hide its title, lines, and book button")
	if not _texts(row.lines).is_empty():
		problems.append("Non-playable haul row must clear its lines: %s" % [_texts(row.lines)])
	_close_panel(ui)
	_put_back(held)
	return "\n".join(problems)
