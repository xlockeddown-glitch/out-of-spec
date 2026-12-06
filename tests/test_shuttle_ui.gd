extends RefCounted
## ShuttleUI soft level warnings (docs/design/zones.md section 7.1, slice 161):
## Shuttle.trip_zone maps moons and long-haul places to ZoneData ids; ShuttleUI
## shows ZoneData.warning_text under the zone's band, hides it when a hard
## problem already shows, and never disables Book or changes trip_problem.

const HOST: String = "player_1"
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
	}
	GameState.credits = 5000
	GameState.shuttle_licensed = true
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.camp_supplies = 0
	GameState.lab_sitter = {}
	GameState.shuttle_trips = {}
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
	if Shuttle.trip_zone(Shuttle.BELT) != &"asteroid_belt":
		problems.append("Asteroid belt should map to &'asteroid_belt', got %s" % Shuttle.trip_zone(Shuttle.BELT))
	if Shuttle.trip_zone(Shuttle.OUTER_MOONS) != &"outer_moons":
		problems.append("Outer moons should map to &'outer_moons', got %s" % Shuttle.trip_zone(Shuttle.OUTER_MOONS))
	for none: String in ["luna", "", "lava_tubes"]:
		if Shuttle.trip_zone(none) != &"":
			problems.append("'%s' should map to &\"\", got %s" % [none, Shuttle.trip_zone(none)])
	return "\n".join(problems)


func test_day_trip_lines_show_warning_under_band_and_hide_when_unlicensed() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	# Level 20: below Phobos (21) and Deimos (26).
	GameState.lab_xp = GameState.xp_for_level(20)
	var at_20: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	var warn_phobos_20: String = ZoneData.warning_text(&"phobos", 20)
	var warn_deimos_20: String = ZoneData.warning_text(&"deimos", 20)
	if not at_20.has(warn_phobos_20) or not at_20.has(warn_deimos_20):
		problems.append("At lab 20, both Phobos and Deimos warnings should show: %s" % [at_20])
	# Level 22: at/above Phobos (21), still below Deimos (26).
	GameState.lab_xp = GameState.xp_for_level(22)
	var at_22: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	var warn_deimos_22: String = ZoneData.warning_text(&"deimos", 22)
	if at_22.has(ZoneData.warning_text(&"phobos", 22)) or "\n".join(at_22).contains("Recommended lab level 21"):
		problems.append("At lab 22, Phobos should not warn: %s" % [at_22])
	if not at_22.has(warn_deimos_22):
		problems.append("At lab 22, Deimos should warn: %s" % [at_22])
	# Level 26: at/above both bands.
	GameState.lab_xp = GameState.xp_for_level(26)
	var at_26: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, true)
	if "\n".join(at_26).contains("Recommended lab level"):
		problems.append("At lab 26, neither moon should warn: %s" % [at_26])
	# Unlicensed (hard problem): warning is hidden.
	GameState.lab_xp = GameState.xp_for_level(20)
	var unlicensed: Array[String] = ShuttleUI.lines(GameClock.elapsed_days, false)
	if "\n".join(unlicensed).contains("Recommended lab level"):
		problems.append("Unlicensed day-trip lines should hide warnings: %s" % [unlicensed])
	_put_back(held)
	return "\n".join(problems)


func test_book_buttons_stay_enabled_with_warning_and_trip_problem_is_unchanged() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	GameState.lab_xp = GameState.xp_for_level(20)
	if Shuttle.trip_problem(Shuttle.DEIMOS, 20, true, 500, 1, 10.0 * HOUR, true) != "":
		problems.append("trip_problem must stay empty below Deimos's band")
	var ui: ShuttleUI = ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui._refresh()
	var book_phobos: Button = ui.find_child("Book_" + Shuttle.PHOBOS, true, false) as Button
	var book_deimos: Button = ui.find_child("Book_" + Shuttle.DEIMOS, true, false) as Button
	if book_phobos == null or book_phobos.disabled or book_deimos == null or book_deimos.disabled:
		problems.append("Day-trip Book buttons must stay enabled with only a warning")
	var line_texts: Array[String] = []
	for child: Node in ui._lines.get_children():
		line_texts.append((child as Label).text)
	if not line_texts.has(ZoneData.warning_text(&"deimos", 20)):
		problems.append("ShuttleUI _lines should render the Deimos warning: %s" % [line_texts])
	(Engine.get_main_loop() as SceneTree).root.remove_child(ui)
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_hard_problem_hides_warning_in_expedition_and_haul_views() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	# Expedition view with a hard problem (unlicensed / no permit / 0 credits) must hide warning.
	GameState.lab_xp = GameState.xp_for_level(20)
	GameState.credits = 0
	var exp_view: Dictionary = ShuttleUI.expedition_view(GameClock.elapsed_days, 1)
	if String(exp_view["problem"]) == "":
		problems.append("Expected a hard problem on expedition_view with 0 credits")
	if "\n".join(exp_view["lines"] as Array).contains("Recommended lab level"):
		problems.append("A hard problem in expedition_view must hide the warning: %s" % [exp_view["lines"]])
	# Haul view: at lab 40 with permit kept and open day, warning shows; with 0 credits, warning hides.
	var open_day: float = _open_haul_day(Shuttle.BELT)
	if open_day < 0.0:
		_put_back(held)
		return "No open belt day found"
	GameClock.elapsed_days = open_day
	GameState.credits = 5000
	GameState.lab_xp = GameState.xp_for_level(40)
	var haul_ok: Dictionary = ShuttleUI.haul_view(Shuttle.BELT, open_day, 1)
	if String(haul_ok["problem"]) != "" or not "\n".join(haul_ok["lines"] as Array).contains("Recommended lab level"):
		problems.append("Haul view below belt band with no problem should warn: %s" % [haul_ok])
	GameState.credits = 0
	var haul_bad: Dictionary = ShuttleUI.haul_view(Shuttle.BELT, open_day, 1)
	if String(haul_bad["problem"]) == "" or "\n".join(haul_bad["lines"] as Array).contains("Recommended lab level"):
		problems.append("A hard problem in haul_view must hide the warning: %s" % [haul_bad["lines"]])
	_put_back(held)
	return "\n".join(problems)
