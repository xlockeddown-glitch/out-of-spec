extends "res://tests/coop_net.gd"
## Slice 56: the Outer Moons long haul, camp, shelter and terminal.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")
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


func test_booking_opens_the_camp_and_saves_the_visit() -> String:
	var before: float = GameClock.elapsed_days
	var walkers: Dictionary = CoopWalkers.out.duplicate(true)
	GameClock.elapsed_days = _open_time()
	var farm: GameStateScript = _farm()
	var total: int = int(Shuttle.haul_cost(PLACE, 1, 0)["total"])
	var booked: String = farm.book_long_haul(PLACE, [HOST], total, HOST)
	var loaded: GameStateScript = _farm()
	var problem: String = loaded.farm_from_dict(farm.farm_to_dict())
	var visit: Dictionary = loaded.action_counts.get(HOST, {}).get("reached_outer_moons", {})
	var ok: bool = booked == "" and farm.place_of(HOST) == PLACE and farm.credits == 5000 - total 			and problem == "" and loaded.camps_open.has(PLACE) and loaded.shuttle_trips.has(HOST) 			and int(visit.get("count", 0)) == 1 and CoopSession.PROTOCOL == 65
	CoopWalkers.out = walkers
	GameClock.elapsed_days = before
	loaded.free()
	farm.free()
	return "" if ok else "The paid arrival, saved camp or saved first visit is wrong: '%s', '%s'." % [booked, problem]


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
	var ends: float = Shuttle.haul_end(PLACE, GameClock.elapsed_days)
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.125
	farm._tick_recall()
	var ok: bool = booked == "" and farm.place_of(HOST) == PLACE and farm.camp_supplies == supplies
	ok = ok and farm.shuttle_home(HOST) != "" and farm.fast_travel(PLACE, HOST) == Shuttle.text("by_shuttle_text")
	farm.dose_state[HOST] = [DoseRules.LIMIT, GameClock.elapsed_days]
	var sleep: String = farm.go_to_bed(HOST)
	ok = ok and sleep == "" and farm.is_camping(HOST) and farm.camp_supplies == supplies - 1
	ok = ok and farm.dose_state.get(HOST) == DoseRules.shelter_reset(GameClock.elapsed_days)
	GameClock.elapsed_days = ends
	farm._end_due_trips()
	ok = ok and farm.place_of(HOST) == ZonePresence.FARM and not farm.shuttle_trips.has(HOST) and farm.credits == 5000 - total
	CoopWalkers.out = walkers
	GameClock.elapsed_days = before
	farm.free()
	beds.free()
	clock.free()
	return _finish("" if ok else "Camp, recall or return morning failed: '%s', '%s'." % [booked, sleep])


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
	var ok: bool = problem == "" and farm.place_of(GUEST) == PLACE and guest.camps_open.has(PLACE) 			and scene == SceneSwitcher.MOON_HUB_SCENE and at == [PLACE, 0] and not ZonePresence.in_zone(scene) 			and guest.dose_state.get(GUEST) == DoseRules.shelter_reset(GameClock.elapsed_days)
	GameClock.elapsed_days = before
	guest.free()
	farm.free()
	return "" if ok else "The returning guest did not receive the Outer Moons hub, camp or cleared dose: " + problem


func test_the_hub_shelter_resets_the_host_reading() -> String:
	var who: String = GameState.local_player_id
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var places: Dictionary = GameState.player_places.duplicate(true)
	var doses: Dictionary = GameState.dose_state.duplicate(true)
	GameState.shuttle_trips[who] = { "moon": PLACE, "ends_at": GameClock.elapsed_days + 10.0, "expedition": true }
	GameState.dose_state[who] = [DoseRules.LIMIT, GameClock.elapsed_days]
	var hub: MoonHub = (load(SceneSwitcher.MOON_HUB_SCENE) as PackedScene).instantiate() as MoonHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var built: bool = hub.dock_click != null and hub.board_click != null and hub.console_click != null 			and hub.camp_click != null and hub.shelter_click != null
	if built:
		hub.walker.position = MoonHub.SHELTER_AT
		hub.shelter_click.clicked.emit()
	var zero: bool = hub.shelter_reading() == 0.0 			and hub._hint.text == Shuttle.text("moon_shelter_reading") % SP811.integer(0)
	var arrivals: Array[String] = []
	hub.change_scene = func(path: String) -> void: arrivals.append(path)
	GameState.shuttle_trips.erase(who)
	hub._on_trips_changed()
	hub.free()
	GameState.shuttle_trips = trips
	GameState.player_places = places
	GameState.dose_state = doses
	if not built or not zero:
		return "The hub failed to build all stations or the shelter did not read zero."
	return "" if arrivals == [SceneSwitcher.FARM_SCENE] else "The hub did not send the returning traveller home."


func test_the_terminal_shows_the_outer_moons_plan_and_sitter_warning() -> String:
	var ui := ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var before: float = GameClock.elapsed_days
	var sitter: Dictionary = GameState.lab_sitter
	GameClock.elapsed_days = _open_time()
	GameState.lab_sitter = {}
	ui.open()
	var warning: String = Shuttle.haul_sitter_warning(PLACE, {}, GameClock.elapsed_days)
	var lines: Array[String] = []
	for label: Label in ui._haul_rows[PLACE].lines.get_children():
		lines.append(label.text)
	var book: Button = ui.find_child("Book_" + PLACE, true, false) as Button
	var ok: bool = book != null and book.is_visible_in_tree() and warning != "" and warning in lines 			and Shuttle.haul_plan_line(PLACE, GameClock.elapsed_days) in lines
	GameState.lab_sitter = sitter
	GameClock.elapsed_days = before
	ui.free()
	return "" if ok else "The Outer Moons terminal row is missing the booking, return plan or sitter warning."
