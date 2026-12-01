extends "res://tests/coop_net.gd"
## The belt hub (docs/design/belt_and_outer_moons.md section 10, slice 49): booking the long haul
## to the asteroid belt with no test hook (the outer moons still refuse for want of a hub), the
## arrival (the trip row, the camp opened, the first visit counted), a night in the camp, the
## flight home on the return morning, a reconnecting guest, the terminal's lines (the return day
## and the sitter warning), and the hub scene itself. Every node is freed; the clock is put back.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const PLACE: String = Shuttle.BELT
const TRIP_FAR: float = 1.0e9


func _state(credits: int = 5000) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(494949)
	gs.local_player_id = HOST
	gs.credits = credits
	gs.shuttle_licensed = true
	gs.lab_xp = gs.xp_for_level(40)  # the expedition permit
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	return gs


func _done(gs: GameStateScript) -> void:
	CoopWalkers.out.clear()
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


## A morning of the first 40 where the belt's window is open and the tunnel recall is not.
func _open_day() -> float:
	for day: int in 40:
		var t: float = float(day) + 0.1
		if Shuttle.haul_open(PLACE, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


func _book(gs: GameStateScript, at: float) -> String:
	GameClock.elapsed_days = at
	var party: Array = [HOST]
	return gs.book_long_haul(PLACE, party, int(Shuttle.haul_cost(PLACE, 1, gs.camp_supplies)["total"]), HOST)


func _count(gs: GameStateScript, who: String, key: String) -> int:
	return int(((gs.action_counts.get(who, {}) as Dictionary).get(key, {}) as Dictionary).get("count", 0))


# --- Booking with no hook ------------------------------------------------------------------

func test_the_belt_books_without_the_hook_and_the_outer_moons_still_refuse() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	if at < 0.0:
		_done(gs)
		return "No open day found."
	if gs.force_haul_hub:
		problems.append("The hook is off by default")
	var problem: String = _book(gs, at)
	if problem != "":
		problems.append("The belt is refused with no hook: %s" % problem)
	if not gs.shuttle_trips.has(HOST) or str(gs.shuttle_trips[HOST].get("moon", "")) != PLACE:
		problems.append("The belt row is not made: %s" % [gs.shuttle_trips])
	_done(gs)

	gs = _state()
	var t: float = float(Shuttle.haul_cycle(Shuttle.OUTER_MOONS)[2]) + 0.5
	for day: int in 80:
		if Shuttle.haul_open(Shuttle.OUTER_MOONS, float(day) + 0.1):
			t = float(day) + 0.1
			break
	GameClock.elapsed_days = t
	var party: Array = [HOST]
	var refused: String = gs.book_long_haul(Shuttle.OUTER_MOONS, party, int(Shuttle.haul_cost(Shuttle.OUTER_MOONS, 1, 0)["total"]), HOST)
	var wallet: int = gs.credits
	var row: bool = gs.shuttle_trips.has(HOST)
	_done(gs)
	if refused == "" or wallet != 5000 or row:
		problems.append("The outer moons must refuse and charge nothing: '%s', %d CR, row %s" % [refused, wallet, row])
	if ZoneData.hub_scene(&"outer_moons") != "":
		problems.append("The outer moons have no hub scene yet")
	return "\n".join(problems)


func test_the_belt_has_its_hub_scene_and_its_rules_follow_the_zone() -> String:
	var problems: Array[String] = []
	if ZoneData.hub_scene(&"asteroid_belt") != SceneSwitcher.BELT_SCENE or SceneSwitcher.BELT_SCENE != "res://scenes/belt_hub.tscn":
		problems.append("The belt's hub scene is %s" % ZoneData.hub_scene(&"asteroid_belt"))
	if not ZoneData.is_playable(&"asteroid_belt") or ZoneData.is_playable(&"outer_moons"):
		problems.append("The belt is playable; the outer moons are not")
	if not Camp.has_camp(PLACE) or not Camp.zones().has(PLACE):
		problems.append("The belt has a camp")
	var trip: Dictionary = { "moon": PLACE, "ends_at": TRIP_FAR }
	if Shuttle.hub_to_join(trip, SceneSwitcher.FARM_SCENE) != SceneSwitcher.BELT_SCENE:
		problems.append("A guest on the farm follows the host's belt trip to the belt hub")
	if Shuttle.hub_to_join(trip, SceneSwitcher.BELT_SCENE) != "":
		problems.append("Already at the belt hub stays there")
	if CoopSession.PROTOCOL != 62:
		problems.append("PROTOCOL is %d, expected 62" % CoopSession.PROTOCOL)
	return "\n".join(problems)


# --- Arriving ------------------------------------------------------------------------------

func test_arriving_makes_the_row_opens_the_camp_and_counts_the_first_visit() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	var seen: Array = []
	gs.camps_changed.connect(func() -> void: seen.append(true))
	if gs.camps_open.has(PLACE) or _count(gs, HOST, gs.REACHED_PREFIX + PLACE) != 0:
		problems.append("A new farm has no belt camp and no visit")
	var problem: String = _book(gs, at)
	if problem != "":
		problems.append("Booking: %s" % problem)
	if not gs.camps_open.has(PLACE):
		problems.append("The booking opens the belt camp")
	if seen.is_empty():
		problems.append("The camp opening is announced")
	if _count(gs, HOST, gs.REACHED_PREFIX + PLACE) != 1:
		problems.append("The first visit is counted once: %d" % _count(gs, HOST, gs.REACHED_PREFIX + PLACE))
	if gs.place_of(HOST) != PLACE or not ZonePresence.is_place(gs.place_of(HOST)):
		problems.append("The traveller's place is the belt: %s" % gs.place_of(HOST))
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var saved: Array = data.get("camps_open", [])
	if not saved.has(PLACE):
		problems.append("camps_open in the save holds the belt: %s" % [saved])
	var again: GameStateScript = _state()
	if again.farm_from_dict(data) != "" or not again.camps_open.has(PLACE) or not again.shuttle_trips.has(HOST):
		problems.append("The saved camp and trip load back")
	GameClock.elapsed_days = at
	_done(again)
	_done(gs)
	return "\n".join(problems)


# --- A night in the camp, and the way home ---------------------------------------------------

func test_a_night_in_the_camp_uses_a_supply_and_the_return_morning_brings_them_home() -> String:
	var host: Node = _host()
	_guest(host)  # a second player awake, so one in bed does not end the day at once
	var clock: Node = ClockScript.new()
	var beds: Node = BedsScript.new()
	beds.start(host, clock)
	var gs: GameStateScript = _state()
	gs.recall_beds = beds
	var problems: Array[String] = []
	var at: float = _open_day()
	clock.elapsed_days = at
	var problem: String = _book(gs, at)
	if problem != "":
		problems.append("Booking: %s" % problem)
	var supplies: int = gs.camp_supplies
	var wallet: int = gs.credits
	var why: String = gs.go_to_bed(HOST)
	if why != "":
		problems.append("Turning in at the belt camp is refused: '%s'" % why)
	if not gs.is_camping(HOST):
		problems.append("They sleep at the camp")
	if gs.camp_supplies != supplies - 1 or gs.credits != wallet:
		problems.append("A night costs one supply and no fee: %d of %d supplies, %d of %d CR" % [gs.camp_supplies, supplies, gs.credits, wallet])
	if _count(gs, HOST, Camp.EXPEDITION_NIGHT_COUNT) != 1:
		problems.append("The night counts as an expedition night")
	if gs.place_of(HOST) != PLACE:
		problems.append("A night passes without going home: %s" % gs.place_of(HOST))
	# The morning before the return: still away. The return morning: home, free.
	var ends: float = float(gs.shuttle_trips[HOST]["ends_at"])
	GameClock.elapsed_days = ends - 0.5
	gs._end_due_trips()
	if not gs.shuttle_trips.has(HOST) or gs.place_of(HOST) != PLACE:
		problems.append("Before the return morning the trip goes on")
	GameClock.elapsed_days = ends
	gs._end_due_trips()
	if gs.shuttle_trips.has(HOST) or gs.place_of(HOST) != ZonePresence.FARM or gs.credits != wallet:
		problems.append("On the return morning they are home, free: %s, %s, %d CR" % [gs.shuttle_trips, gs.place_of(HOST), gs.credits])
	if gs.is_camping(HOST):
		problems.append("Home, they are up from the camp bed")
	CoopWalkers.out.clear()
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()
	beds.free()
	clock.free()
	host.free()
	return "\n".join(problems)


func test_the_console_calls_the_recovery_flight_and_the_hub_goes_home_at_its_landing() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	_book(gs, at)
	var before: float = float(gs.shuttle_trips[HOST]["ends_at"])
	var wallet: int = gs.credits
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var called: Variant = commands.execute(HOST, &"call_recovery_flight", [])
	var after: float = float(gs.shuttle_trips[HOST]["ends_at"])
	if called != "" or after >= before or gs.credits >= wallet:
		problems.append("The flight is called and paid for: '%s', end %f -> %f, %d -> %d CR" % [called, before, after, wallet, gs.credits])
	var home: Variant = commands.execute(HOST, &"shuttle_home", [])
	if home == "" or not gs.shuttle_trips.has(HOST):
		problems.append("There is no free walk home from the belt: '%s'" % home)
	commands.free()
	GameClock.elapsed_days = after
	gs._end_due_trips()
	if gs.shuttle_trips.has(HOST) or gs.place_of(HOST) != ZonePresence.FARM:
		problems.append("The landing brings them home")
	_done(gs)
	return "\n".join(problems)


# --- A guest ---------------------------------------------------------------------------------

func test_a_guest_in_the_hub_is_booked_by_the_host_and_lands_in_the_camp_on_reconnect() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var at: float = _open_day()
	GameClock.elapsed_days = at
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	CoopWalkers.stand(GUEST, Vector3(Shuttle.TERMINAL_AT.x, 0.0, Shuttle.TERMINAL_AT.y))
	CoopWalkers.stand(HOST, Vector3(0.0, 0.0, 30.0))  # the host is off at the farm, not in the party
	var total: int = int(Shuttle.haul_cost(PLACE, 1, gs.camp_supplies)["total"])
	var booked: Variant = commands.execute(GUEST, &"book_long_haul", [PLACE, [GUEST], total])
	if booked != "" or gs.place_of(GUEST) != PLACE or not gs.camps_open.has(PLACE):
		problems.append("A guest's booking: '%s', %s" % [booked, gs.place_of(GUEST)])
	if gs.place_of(HOST) != ZonePresence.FARM:
		problems.append("The host stays on the farm")
	commands.free()
	gs.guest_ids["key".sha256_text()] = GUEST
	gs.forget_place(GUEST)
	var players: Array[String] = [HOST]
	gs.let_in_guest("key", {}, players)
	if not gs.shuttle_trips.has(GUEST) or gs.place_of(GUEST) != PLACE:
		problems.append("A reconnecting guest is back in the belt camp: %s" % gs.place_of(GUEST))
	_done(gs)
	return "\n".join(problems)


# --- The terminal ----------------------------------------------------------------------------

func test_the_terminal_shows_the_return_day_and_warns_when_the_sitter_is_missing() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	GameClock.elapsed_days = at
	var back: float = Shuttle.haul_end(PLACE, at)
	var plan: String = Shuttle.haul_plan_line(PLACE, at)
	if not plan.contains(SP811.integer(floori(back) + 1)) or not plan.contains(Shuttle.clock_text(back)):
		problems.append("The plan line names the return day and time: %s" % plan)
	var bare: String = Shuttle.haul_sitter_warning(PLACE, {}, at)
	if bare == "" or bare != Shuttle.text("haul_sitter_text") % [SP811.integer(Shuttle.haul_nights(PLACE) - 1), SP811.integer(Shuttle.haul_nights(PLACE) - 1)]:
		problems.append("No sitter: every day left empty is named: '%s'" % bare)
	var day: int = floori(at) + 1
	var covered: Dictionary = LabSitter.new_booking(LabSitter.booked_day(day), LabSitter.max_days(), 0)
	if Shuttle.haul_sitter_warning(PLACE, covered, at) != "":
		problems.append("A sitter booked for every day away: no warning")
	var short: Dictionary = LabSitter.new_booking(LabSitter.booked_day(day), 1, 0)
	var partial: String = Shuttle.haul_sitter_warning(PLACE, short, at)
	if partial == "" or partial == bare:
		problems.append("A sitter for one day only: warned for the rest, not all: '%s'" % partial)
	if Shuttle.haul_sitter_warning("nowhere", {}, at) != "":
		problems.append("Not a haul: nothing to warn")
	# The panel's section carries the warning, the return day and the book total.
	var view: Dictionary = ShuttleUI.haul_view(PLACE, at, 1)
	var lines: String = "\n".join(view["lines"] as Array)
	if not lines.contains(plan):
		problems.append("The panel shows the plan line")
	if int(view["total"]) != int(Shuttle.haul_cost(PLACE, 1, GameState.camp_supplies)["total"]):
		problems.append("The panel's total is the host's cost")
	_done(gs)
	return "\n".join(problems)


func test_the_terminal_panel_has_the_belt_book_button_and_books_through_the_command() -> String:
	var ui: ShuttleUI = ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var problems: Array[String] = []
	var book: Node = ui.find_child("Book_" + PLACE, true, false)
	if book == null or not book is Button:
		problems.append("The panel has a belt Book button")
	if ui.find_child("HaulLines", true, false) == null:
		problems.append("The panel has its long-haul lines")
	if ui.find_child("Book_" + Shuttle.OUTER_MOONS, true, false) != null:
		problems.append("No outer moons button")
	(Engine.get_main_loop() as SceneTree).root.remove_child(ui)
	ui.free()
	return "\n".join(problems)


# --- The hub scene ---------------------------------------------------------------------------

func _hub() -> BeltHub:
	var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate() as BeltHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	return hub


func _drop_hub(hub: BeltHub) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(hub)
	hub.free()


func test_the_hub_scene_builds_with_its_dock_console_board_and_camp() -> String:
	var held: Dictionary = GameState.shuttle_trips.duplicate(true)
	var opened: Array[String] = GameState.camps_open.duplicate()
	if not (load(SceneSwitcher.BELT_SCENE) is PackedScene):
		return "The belt hub scene does not load."
	var hub: BeltHub = _hub()
	var problems: Array[String] = []
	for part: String in ["console_click", "board_click", "dock_click", "camp_click"]:
		if hub.get(part) == null:
			problems.append("The hub has no %s." % part)
	if hub.walker == null or hub.camera == null:
		problems.append("The hub has a walker and a camera.")
	if problems.is_empty():
		if hub._moon() != PLACE or hub._title() != Shuttle.text("belt_hub_title"):
			problems.append("The hub is the belt and says so.")
		if hub.walker.moon != PLACE:
			problems.append("The walker knows it is at the belt: %s" % hub.walker.moon)
		if hub.walker.position.distance_to(BeltHub.DOCK_ARRIVE_AT) > 0.5:
			problems.append("The walker steps off at the dock: %s" % hub.walker.position)
		if hub.console_click.hint != Shuttle.text("belt_hint_console") or hub.board_click.hint == "" or hub.dock_click.hint == "":
			problems.append("The parts say what they are on hover.")
		if hub.camp_click.hint != Shuttle.text("camp_shut_hint") and GameState.camps_open.has(PLACE) == false:
			problems.append("The camp says it is shut until booked: %s" % hub.camp_click.hint)
		if hub.get_node_or_null("Deck") == null or hub.get_node_or_null("RimNorth") == null:
			problems.append("The deck has a floor and a rim.")
		if not hub._board_text().contains(Shuttle.text("belt_board_none")):
			problems.append("With no trip the board says none is booked: %s" % hub._board_text())
		GameState.shuttle_trips[GameState.local_player_id] = { "moon": PLACE, "ends_at": 5.5 }
		var board: String = hub._board_text()
		if not board.contains("day 6") and not board.contains(SP811.integer(6)):
			problems.append("The board names the return day: %s" % board)
		GameState.shuttle_trips = held
	_drop_hub(hub)
	GameState.camps_open.assign(opened)
	GameState.shuttle_trips = held
	return "\n".join(problems)


func test_the_hub_goes_home_when_the_trip_ends_and_asks_the_host_for_a_guest() -> String:
	var held: Dictionary = GameState.shuttle_trips.duplicate(true)
	GameState.shuttle_trips[GameState.local_player_id] = { "moon": PLACE, "ends_at": TRIP_FAR }
	var hub: BeltHub = _hub()
	var seen: Array[String] = []
	hub.change_scene = func(path: String) -> void: seen.append(path)
	var problems: Array[String] = []
	hub._on_trips_changed()
	if not seen.is_empty():
		problems.append("The hub stays while the trip is on")
	GameState.shuttle_trips.erase(GameState.local_player_id)
	hub._on_trips_changed()
	hub._on_trips_changed()
	if seen != [SceneSwitcher.FARM_SCENE]:
		problems.append("The return morning sends the screen home once: %s" % [seen])
	_drop_hub(hub)
	# A guest whose trip has not reached the screen asks the host about the belt.
	GameState.shuttle_trips.erase(GameState.local_player_id)
	var asked: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments])
		return ""
	var guest: BeltHub = _hub()
	var left: Array[String] = []
	guest.change_scene = func(path: String) -> void: left.append(path)
	guest._process(PhobosHub.GRACE_S + 0.5)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	if asked != [[&"report_place", [PLACE, 0]]] or not left.is_empty():
		problems.append("The guest's hub asks the host and stays: %s, %s" % [asked, left])
	_drop_hub(guest)
	GameState.shuttle_trips = held
	return "\n".join(problems)
