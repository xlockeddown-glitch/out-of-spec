extends "res://tests/coop_net.gd"
## Slice 56: the Outer Moons long haul, camp, shelter and terminal.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const PLACE: String = Shuttle.OUTER_MOONS
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _open_time() -> float:
	return float(Shuttle.haul_cycle(PLACE)[2]) + 0.5


func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(560056)
	farm.local_player_id = HOST
	farm.credits = 5000
	farm.shuttle_licensed = true
	farm.lab_xp = farm.xp_for_level(40)
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	return farm


## Slice 56 puts `outer_moons` in the places table (accepted at depth 0), so a build without it
## refuses the host's clock while the host is at Frostline: the protocol is 69, one past
## the belt claims' 66.
func test_the_protocol_is_67() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


func test_booking_opens_the_camp_and_saves_the_visit() -> String:
	var before: float = GameClock.elapsed_days
	var walkers: Dictionary = CoopWalkers.out.duplicate(true)
	GameClock.elapsed_days = _open_time()
	var farm: GameStateScript = _farm()
	farm.dose_state[HOST] = [DoseRules.LIMIT, GameClock.elapsed_days]
	var total: int = int(Shuttle.haul_cost(PLACE, 1, 0)["total"])
	var booked: String = farm.book_long_haul(PLACE, [HOST], total, HOST)
	var arrival_clear: bool = farm.dose_state.get(HOST) == DoseRules.shelter_reset(GameClock.elapsed_days)
	farm.dose_state[HOST] = [DoseRules.LIMIT * 0.5, GameClock.elapsed_days]
	# A player not at the hub keeps their dose through the save, so a dropped field is caught.
	var away_dose: Array = [30.0, GameClock.elapsed_days]
	farm.dose_state[GUEST] = away_dose.duplicate()
	var loaded: GameStateScript = _farm()
	var saved: Dictionary = farm.farm_to_dict()
	var saved_dose: Array = (saved.get("dose_state", {}) as Dictionary).get(HOST, [])
	var problem: String = loaded.farm_from_dict(saved)
	var visit: Dictionary = loaded.action_counts.get(HOST, {}).get("reached_outer_moons", {})
	var ok: bool = booked == "" and farm.place_of(HOST) == PLACE and farm.credits == 5000 - total 			and problem == "" and loaded.camps_open.has(PLACE) and loaded.shuttle_trips.has(HOST) 			and int(visit.get("count", 0)) == 1
	# The save holds the dose; loading puts the host back at the hub, which clears it again.
	ok = ok and arrival_clear and saved_dose == farm.dose_state.get(HOST) and loaded.dose_state.get(HOST) == DoseRules.shelter_reset(GameClock.elapsed_days)
	ok = ok and loaded.dose_state.get(GUEST) == away_dose
	var seen: String = "%s vs %s" % [loaded.dose_state, farm.dose_state]
	CoopWalkers.out = walkers
	GameClock.elapsed_days = before
	loaded.free()
	farm.free()
	return "" if ok else "The paid arrival, arrival dose reset (%s), saved camp, saved dose or saved first visit is wrong: '%s', '%s', %s." % [arrival_clear, booked, problem, seen]


func test_sleep_and_recall_keep_the_traveller_away_until_the_return_morning() -> String:
	var before: float = GameClock.elapsed_days
	var walkers: Dictionary = CoopWalkers.out.duplicate(true)
	var host: Node = _host()
	_guest(host)
	var clock: Node = ClockScript.new()
	clock.elapsed_days = _open_time()
	GameClock.elapsed_days = clock.elapsed_days
	var beds: Node = BedsScript.new()
	beds.start(host, clock)
	var farm: GameStateScript = _farm()
	farm.recall_beds = beds
	var total: int = int(Shuttle.haul_cost(PLACE, 1, 0)["total"])
	var booked: String = farm.book_long_haul(PLACE, [HOST], total, HOST)
	var supplies: int = farm.camp_supplies
	var after_booking: int = farm.credits
	var ends: float = Shuttle.haul_end(PLACE, GameClock.elapsed_days)
	var bad: Array[String] = []
	# No free way home, checked before the recall hour so the trip is the reason: not to the
	# farm or a zone by travel or report.
	var no_walk: String = Shuttle.text("haul_no_report_text")
	_chk(bad, "fast travel to the moons refused", farm.fast_travel(PLACE, HOST) == Shuttle.text("by_shuttle_text"))
	# Fast travel from the moons to the farm or a zone: the console refuses them (unlocked, so
	# the zone is refused for the player not being in the dome, not for being locked).
	var unlocked: Array[String] = farm.zones_unlocked.duplicate()
	farm.zones_unlocked.append("ice_caves")
	_chk(bad, "fast travel to the farm refused", farm.fast_travel(ZonePresence.FARM, HOST) == FastTravel.text("no_zone"))
	_chk(bad, "fast travel to a zone refused", farm.fast_travel("ice_caves", HOST) == FastTravel.text("console_in_dome"))
	farm.zones_unlocked.assign(unlocked)
	_chk(bad, "report to the farm refused for the trip", farm.report_place(ZonePresence.FARM, 0, HOST) == no_walk)
	_chk(bad, "report to a zone refused for the trip and still on it", farm.report_place("ice_caves", 1, HOST) == no_walk and farm.place_of(HOST) == PLACE and farm.shuttle_trips.has(HOST))
	# The day runs 06:00 to 06:00, so 0.9 of it is 03:36, past the 02:00 recall hour.
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 0.9
	clock.elapsed_days = GameClock.elapsed_days
	# Positive control: a guest in a rover zone is carried out by this very tick, so the
	# traveller staying put below is the recall skipping them, not the tick never running.
	var day: int = GameClock.get_day_index()
	farm.player_places[GUEST] = ["ice_caves", 1]
	var due: bool = TunnelRecall.closed(GameClock.elapsed_days) and farm._guests_below() == [GUEST]
	farm._tick_recall()
	var rescue_fee: int = after_booking - farm.credits
	var ticked: bool = int(farm._guest_rescued_day.get(GUEST, -1)) == day
	# The carried-out control guest is put in bed; get them up again, or the host's night
	# would put everyone in bed and end the day under the rest of this test.
	beds.get_up(GUEST)
	farm.player_places.erase(GUEST)
	_chk(bad, "control", due and ticked)
	_chk(bad, "booked and stayed at the moons with their supplies", booked == "" and farm.place_of(HOST) == PLACE and farm.camp_supplies == supplies)
	_chk(bad, "no shuttle_home / fast travel to the moons", farm.shuttle_home(HOST) == Shuttle.text("not_away_text") and farm.fast_travel(PLACE, HOST) == Shuttle.text("by_shuttle_text"))
	# Back to the next morning (as the earlier form of this test did) for the night's sleep.
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.125
	clock.elapsed_days = GameClock.elapsed_days
	farm.dose_state[HOST] = [DoseRules.LIMIT, GameClock.elapsed_days]
	var sleep: String = farm.go_to_bed(HOST)
	_chk(bad, "slept in camp using a supply", sleep == "" and farm.is_camping(HOST) and farm.camp_supplies == supplies - 1)
	_chk(bad, "the night cleared the dose", farm.dose_state.get(HOST) == DoseRules.shelter_reset(GameClock.elapsed_days))
	GameClock.elapsed_days = ends
	farm._end_due_trips()
	_chk(bad, "return morning brought them home", farm.place_of(HOST) == ZonePresence.FARM and not farm.shuttle_trips.has(HOST))
	# Only the control guest's rescue fee (a shared wallet) may come after the booking's price.
	_chk(bad, "booking price paid once, only the control guest's fee after", after_booking == 5000 - total and rescue_fee == int(TunnelRecall.cost(after_booking, 0)["credits"]))
	# The camp stays open after the return (nothing closes a camp).
	_chk(bad, "camp stays open", farm.camps_open.has(PLACE))
	var ok: bool = bad.is_empty()
	sleep += " " + "; ".join(bad)
	var seen: String = "%s, %s" % [TunnelRecall.closed(GameClock.elapsed_days), farm._guests_below()]
	CoopWalkers.out = walkers
	GameClock.elapsed_days = before
	farm.free()
	beds.free()
	clock.free()
	return _finish("" if ok else "Camp, recall, no-free-way-home or return morning failed (control ran %s/%s): '%s', '%s', %s." % [due, ticked, booked, sleep, seen])


func _chk(bad: Array[String], label: String, cond: bool) -> void:
	if not cond:
		bad.append(label)


func test_a_reconnecting_guest_follows_the_trip_and_receives_the_sheltered_dose() -> String:
	var farm: GameStateScript = _farm()
	var before: float = GameClock.elapsed_days
	GameClock.elapsed_days = _open_time()
	var trip: Dictionary = { "moon": PLACE, "ends_at": Shuttle.haul_end(PLACE, GameClock.elapsed_days), "expedition": true }
	farm.open_camp(PLACE)
	var here: Array[String] = [HOST]
	farm.let_in_guest("frostline", {}, here)
	farm.shuttle_trips[GUEST] = trip
	farm.dose_state[GUEST] = [DoseRules.LIMIT, GameClock.elapsed_days]
	farm.forget_place(GUEST)
	farm.let_in_guest("frostline", {}, here)
	var guest: GameStateScript = _farm()
	guest.local_player_id = GUEST
	var farm_open: bool = SaveGame.farm_open
	var in_bed: Array[String] = CoopBeds.in_bed.duplicate()
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(farm), guest)
	FarmCommands.guest = false
	SaveGame.farm_open = farm_open
	CoopBeds.in_bed.assign(in_bed)
	var scene: String = Shuttle.hub_to_join(guest.shuttle_trips.get(GUEST), SceneSwitcher.FARM_SCENE)
	var at: Array = ZonePresence.for_scene(scene)
	var fresh_scene: String = Shuttle.hub_to_join(guest.shuttle_trips.get("player_3"), SceneSwitcher.FARM_SCENE)
	var ok: bool = fresh_scene == "" and guest.shuttle_trips.has(GUEST)
	ok = ok and problem == "" and farm.place_of(GUEST) == PLACE and guest.camps_open.has(PLACE) 			and scene == SceneSwitcher.MOON_HUB_SCENE and at == [PLACE, 0] and not ZonePresence.in_zone(scene) 			and guest.dose_state.get(GUEST) == DoseRules.shelter_reset(GameClock.elapsed_days)
	GameClock.elapsed_days = before
	guest.free()
	farm.free()
	return "" if ok else "The returning guest did not receive the Outer Moons hub, camp or cleared dose: " + problem


func test_the_hub_shelter_resets_the_host_reading() -> String:
	var who: String = GameState.local_player_id
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var places: Dictionary = GameState.player_places.duplicate(true)
	var doses: Dictionary = GameState.dose_state.duplicate(true)
	var problems: Array[String] = []
	var arrivals: Array[String] = []
	GameState.shuttle_trips[who] = { "moon": PLACE, "ends_at": GameClock.elapsed_days + 10.0, "expedition": true }
	var hub: MoonHub = (load(SceneSwitcher.MOON_HUB_SCENE) as PackedScene).instantiate() as MoonHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var built: bool = hub.dock_click != null and hub.board_click != null and hub.console_click != null 			and hub.camp_click != null and hub.shelter_click != null
	if not built:
		problems.append("The hub did not build all stations")
	else:
		# The dose is raised after the hub is in the tree, so arrival cannot have cleared it.
		GameState.dose_state[who] = [DoseRules.LIMIT, GameClock.elapsed_days]
		if hub.shelter_reading() <= 0.0:
			problems.append("The reading must be above zero before the shelter is used")
		# Outside the box: nothing is asked, the dose stays, the hint is shown.
		hub.change_scene = func(path: String) -> void: arrivals.append(path)
		hub.walker.position = MoonHub.SHELTER_AT + Vector3(20.0, 0.0, 0.0)
		await hub._on_shelter()
		if GameState.dose_state[who][0] != DoseRules.LIMIT or hub._hint.text != Shuttle.text("moon_shelter_hint"):
			problems.append("Outside the shelter nothing resets: %s, '%s'" % [GameState.dose_state[who], hub._hint.text])
		# A refused report (no trip) leaves the dose and shows the refusal, not a zero.
		var trip: Dictionary = GameState.shuttle_trips[who]
		GameState.shuttle_trips.erase(who)
		hub.walker.position = MoonHub.SHELTER_AT
		await hub._on_shelter()
		if GameState.dose_state[who][0] != DoseRules.LIMIT or hub._hint.text == Shuttle.text("moon_shelter_reading") % SP811.integer(0):
			problems.append("A refused report must not read zero: %s, '%s'" % [GameState.dose_state[who], hub._hint.text])
		GameState.shuttle_trips[who] = trip
		# Inside the box with the trip: the handler is awaited, then clears the dose and the toast reads it.
		await hub._on_shelter()
		if GameState.dose_state[who] != DoseRules.shelter_reset(GameClock.elapsed_days):
			problems.append("The host did not clear the dose: %s" % [GameState.dose_state[who]])
		if hub.shelter_reading() != 0.0 or hub._hint.text != Shuttle.text("moon_shelter_reading") % SP811.integer(0):
			problems.append("The shelter did not read zero: '%s'" % hub._hint.text)
		# The click's signal reaches the same handler (a separate check: emit cannot be awaited,
		# so wait for frames until it has finished).
		GameState.dose_state[who] = [DoseRules.LIMIT, GameClock.elapsed_days]
		hub.shelter_click.clicked.emit()
		for _i in 5:
			await (Engine.get_main_loop() as SceneTree).process_frame
		# The clock runs while frames pass, so the stamp is not compared, only the cleared reading.
		if float(GameState.dose_state[who][0]) != 0.0:
			problems.append("The shelter click did not clear the dose: %s" % [GameState.dose_state[who]])
	GameState.shuttle_trips.erase(who)
	hub._on_trips_changed()
	hub.free()
	GameState.shuttle_trips = trips
	GameState.player_places = places
	GameState.dose_state = doses
	if arrivals != [SceneSwitcher.FARM_SCENE]:
		problems.append("The hub did not send the returning traveller home: %s" % [arrivals])
	return "\n".join(problems)


## A report from the outer moons with no booked trip is refused for anyone (the guard is
## "an away place is reached only by booking", not specific to the belt) and clears nothing.
func test_a_depth_zero_report_with_no_trip_cannot_reset_the_dose() -> String:
	var farm: GameStateScript = _farm()
	var problems: Array[String] = []
	var held: Array = [DoseRules.LIMIT, 3.0]
	farm.dose_state[HOST] = held.duplicate()
	var reply: String = farm.report_place(PLACE, 0, HOST)
	if reply == "" or farm.place_of(HOST) == PLACE:
		problems.append("A report with no trip must be refused: '%s'" % reply)
	if farm.dose_state[HOST] != held:
		problems.append("A refused report changed the dose: %s" % [farm.dose_state[HOST]])
	# A belt traveller cannot use the moons' report either: the trip must be for this place.
	farm.shuttle_trips[HOST] = { "moon": Shuttle.BELT, "ends_at": 1.0e9, "expedition": true }
	var belt_reply: String = farm.report_place(PLACE, 0, HOST)
	if belt_reply == "" or farm.place_of(HOST) == PLACE or farm.dose_state[HOST] != held:
		problems.append("A belt trip must not open the moons report: '%s', %s" % [belt_reply, farm.dose_state[HOST]])
	farm.free()
	return "\n".join(problems)


## The reset announces itself whenever the stored state changes (guests copy it on that
## signal), and stays quiet for a repeat at the same instant.
func test_the_dose_reset_signals_every_change_of_the_state() -> String:
	var farm: GameStateScript = _farm()
	var before: float = GameClock.elapsed_days
	var fired: Array[int] = [0]
	farm.dose_changed.connect(func() -> void: fired[0] += 1)
	farm.dose_state[HOST] = [DoseRules.LIMIT, 1.0]
	farm._reset_moon_dose(HOST)
	var first: int = fired[0]
	farm._reset_moon_dose(HOST)
	var repeat: int = fired[0]
	GameClock.elapsed_days += 1.0
	farm._reset_moon_dose(HOST)
	var later: int = fired[0]
	GameClock.elapsed_days = before
	farm.free()
	return "" if first == 1 and repeat == 1 and later == 2 else "The reset fired %d, %d, %d times, expected 1, 1, 2." % [first, repeat, later]


func test_the_terminal_shows_the_outer_moons_plan_and_sitter_warning() -> String:
	var ui := ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var before: float = GameClock.elapsed_days
	var sitter: Dictionary = GameState.lab_sitter
	var held: Dictionary = { "credits": GameState.credits, "licensed": GameState.shuttle_licensed, "xp": GameState.lab_xp, "trips": GameState.shuttle_trips, "supplies": GameState.camp_supplies }
	var was_guest: bool = FarmCommands.guest
	var was_remote: Callable = FarmCommands.remote
	GameClock.elapsed_days = _open_time()
	GameState.lab_sitter = {}
	GameState.credits = 5000
	GameState.shuttle_licensed = true
	GameState.lab_xp = GameState.xp_for_level(40)
	GameState.shuttle_trips = {}
	ui.open()
	var warning: String = Shuttle.haul_sitter_warning(PLACE, {}, GameClock.elapsed_days)
	var lines: Array[String] = []
	for label: Label in ui._haul_rows[PLACE].lines.get_children():
		lines.append(label.text)
	var book: Button = ui.find_child("Book_" + PLACE, true, false) as Button
	var problems: Array[String] = []
	if book == null or not book.is_visible_in_tree():
		problems.append("The Outer Moons book button is missing or hidden")
	elif book.disabled:
		problems.append("The Outer Moons book button is disabled")
	if warning == "" or not warning in lines:
		problems.append("The sitter warning is missing")
	if not Shuttle.haul_plan_line(PLACE, GameClock.elapsed_days) in lines:
		problems.append("The return plan line is missing")
	# Pressing the row's button books that row (not the belt's) at that row's shown total.
	var seen: Array[String] = []
	var asked: Array = []
	ui.change_scene = func(path: String) -> void: seen.append(path)
	var total: int = ui._haul_rows[PLACE].total
	if total != int(Shuttle.haul_cost(PLACE, 1, GameState.camp_supplies)["total"]) or total == ui._haul_rows[Shuttle.BELT].total:
		problems.append("The Outer Moons row total is wrong or crossed with the belt's: %d" % total)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments])
		return ""
	ui._haul_rows[PLACE].book.pressed.emit()
	FarmCommands.guest = was_guest
	FarmCommands.remote = was_remote
	if asked != [[&"book_long_haul", [PLACE, [GameState.local_player_id], total]]]:
		problems.append("Book sent the wrong command: %s" % [asked])
	if seen != [SceneSwitcher.MOON_HUB_SCENE]:
		problems.append("A booking did not land in the Outer Moons hub: %s" % [seen])
	GameState.lab_sitter = sitter
	GameClock.elapsed_days = before
	ui.free()
	GameState.credits = int(held["credits"])
	GameState.shuttle_licensed = bool(held["licensed"])
	GameState.lab_xp = held["xp"]
	GameState.shuttle_trips = held["trips"]
	GameState.camp_supplies = int(held["supplies"])
	var leaked: Dictionary = { "credits": GameState.credits, "licensed": GameState.shuttle_licensed, "xp": GameState.lab_xp, "trips": GameState.shuttle_trips, "supplies": GameState.camp_supplies }
	if leaked != held:
		problems.append("The test leaked into the singleton: %s vs %s" % [leaked, held])
	return "\n".join(problems)
