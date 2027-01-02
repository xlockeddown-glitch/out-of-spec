extends "res://tests/coop_net.gd"
## The belt hub (docs/design/belt_and_outer_moons.md section 10, slice 49): booking the long haul
## to the asteroid belt with no test hook, the
## arrival (the trip row, the camp opened, the first visit counted), a night in the camp, the
## flight home on the return morning, a reconnecting guest, the terminal's lines (the return day
## and the sitter warning), and the hub scene itself. Every node is freed; the clock is put back.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const PLACE: String = Shuttle.BELT
const TRIP_FAR: float = 1.0e9
const KNOWN: Array[String] = [
	"Balance and Can are 3.60 m apart.",
	"Balance and Hatch are 8.59 m apart.",
	"Board and Shop are 6.54 m apart.",
	"Camp and Hatch are 6.08 m apart.",
	"Camp and Shop are 5.66 m apart.",
	"Balance and Console are 6.66 m apart.",
	"Can and Hatch are 5.66 m apart.",
	"Console and Dock are 8.25 m apart.",
]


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

func test_the_belt_books_without_the_hook() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	if at < 0.0:
		_done(gs)
		return "No open day found."
	var problem: String = _book(gs, at)
	if problem != "":
		problems.append("The belt is refused with no hook: %s" % problem)
	if not gs.shuttle_trips.has(HOST) or str(gs.shuttle_trips[HOST].get("moon", "")) != PLACE:
		problems.append("The belt row is not made: %s" % [gs.shuttle_trips])
	_done(gs)

	return "\n".join(problems)


func test_the_belt_has_its_hub_scene_and_its_rules_follow_the_zone() -> String:
	var problems: Array[String] = []
	if ZoneData.hub_scene(&"asteroid_belt") != SceneSwitcher.BELT_SCENE or SceneSwitcher.BELT_SCENE != "res://scenes/belt_hub.tscn":
		problems.append("The belt's hub scene is %s" % ZoneData.hub_scene(&"asteroid_belt"))
	if not ZoneData.is_playable(&"asteroid_belt"):
		problems.append("The belt is playable")
	if not Camp.has_camp(PLACE) or not Camp.zones().has(PLACE):
		problems.append("The belt has a camp")
	var trip: Dictionary = { "moon": PLACE, "ends_at": TRIP_FAR }
	if Shuttle.hub_to_join(trip, SceneSwitcher.FARM_SCENE) != SceneSwitcher.BELT_SCENE:
		problems.append("A guest on the farm follows the host's belt trip to the belt hub")
	if Shuttle.hub_to_join(trip, SceneSwitcher.BELT_SCENE) != "":
		problems.append("Already at the belt hub stays there")
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		problems.append("PROTOCOL is %d, expected %d" % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED])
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
	if ui.find_child("HaulLines_" + PLACE, true, false) == null:
		problems.append("The panel has its long-haul lines")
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
		var spots: Dictionary = {
			"Board": hub.board_click.global_position,
			"Camp": hub.camp_click.global_position,
			"Console": hub.console_click.global_position,
			"Dock": hub.dock_click.global_position,
			"Hatch": hub.hatch_click.global_position,
			# The table only opens during its quest, but it always stands here.
			"Table": hub.table_click.global_position,
			# The pieces on the counter share this one reach spot, as the scale shares the balance's.
			"Shop": BeltHub.BELT_SPOTS["Shop"],
		}
		for target: String in ["Can", "Balance"]:
			var click: Clickable = hub.get_node_or_null(target + "Click") as Clickable
			if click == null:
				problems.append("The hub has no %s." % target)
			else:
				spots[target] = click.global_position
		problems.append_array(_spot_problems(spots))
		# The kettle room has its own, shorter reach. Wherever it works, it is the nearest thing, so the key is its own.
		var kettle: Vector2 = StationProjects.site_at(KettleRoom.PROJECT)
		for turn: int in 16:
			var edge: Vector2 = kettle + Vector2.from_angle(TAU * turn / 16.0) * StationProjects.number("hold", "reach_m")
			var feet := Vector3(edge.x, 0.0, edge.y)
			for spot: String in spots:
				if feet.distance_to(spots[spot]) < feet.distance_to(hub.kettle_click.global_position) + 1.0:
					problems.append("By the kettle room, at %s, %s is as near." % [edge, spot])
		if hub._moon() != PLACE or hub._title() != Shuttle.text("belt_hub_title"):
			problems.append("The hub is the belt and says so.")
		if hub.walker.moon != PLACE:
			problems.append("The walker knows it is at the belt: %s" % hub.walker.moon)
		if hub.walker.position.distance_to(BeltHub.DOCK_ARRIVE_AT) > 0.5:
			problems.append("The walker steps off at the dock: %s" % hub.walker.position)
		if hub.console_click.hint != Shuttle.text("recovery_none_text") or hub.board_click.hint == "" or hub.dock_click.hint == "":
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


# You pick a stop by pointing at it, so two stops compete only where one stands on the other.
func test_the_can_stands_clear_of_the_weighing_bench() -> String:
	var apart: float = BeltHub.BELT_SPOTS["Can"].distance_to(BeltHub.BELT_SPOTS["Balance"])
	return "" if apart >= 4.0 else "The can is %.1f m from the bench and hides it." % apart


func _spot_problems(spots: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var names: Array[String] = []
	names.assign(spots.keys())
	names.sort()
	var seen: Array[String] = []
	for first: int in names.size():
		for second: int in range(first + 1, names.size()):
			var a: String = names[first]
			var b: String = names[second]
			var problem: String = PropRoom.clearance_problem({a: spots[a], b: spots[b]}, PhobosHub.REACH_M)
			if problem in KNOWN:
				seen.append(problem)
			elif problem != "":
				problems.append(problem)
	for problem: String in KNOWN:
		if problem not in seen:
			problems.append("Remove the known clearance entry: %s" % problem)
	return problems


func test_guest_recovery_preview_matches_the_wallet_and_return_on_reconnect() -> String:
	var held: Dictionary = _globals()
	var local: String = GameState.local_player_id
	GameState.local_player_id = GUEST
	var problems: Array[String] = []
	for place: String in [PLACE, Shuttle.OUTER_MOONS]:
		var scene: String = SceneSwitcher.BELT_SCENE if place == PLACE else SceneSwitcher.MOON_HUB_SCENE
		var hub := (load(scene) as PackedScene).instantiate() as BeltHub
		(Engine.get_main_loop() as SceneTree).root.add_child(hub)
		for wallet: int in [1000, 200]:
			var gs: GameStateScript = _state(wallet)
			var end: float = Shuttle.haul_end(place, GameClock.elapsed_days)
			gs.shuttle_trips[GUEST] = {"moon": place, "ends_at": end, "expedition": true}
			gs.player_places[GUEST] = [place, 0]
			gs.open_camp(place)
			GameState.shuttle_trips = gs.shuttle_trips.duplicate(true)
			GameState.shuttle_trips_changed.emit()
			GameState.add_credits(wallet - GameState.credits)
			var charged: int = mini(wallet, 300 if place == PLACE else 600)
			if hub.console_click.hint != "Fly home tomorrow at 06:00. Costs %d CR from the shared wallet." % charged:
				problems.append("Wrong preview at %s: %s" % [place, hub.console_click.hint])
			var commands: Node = CommandsScript.new()
			commands.state = gs
			if commands.execute(GUEST, &"call_recovery_flight", []) != "" or gs.credits != wallet - charged:
				problems.append("The recovery charge changed.")
			gs.guest_ids["key".sha256_text()] = GUEST
			gs.forget_place(GUEST)
			gs.let_in_guest("key", {}, [HOST])
			GameState.shuttle_trips = gs.shuttle_trips.duplicate(true)
			GameState.shuttle_trips_changed.emit()
			if gs.place_of(GUEST) != place or gs.shuttle_trips[GUEST].ends_at != floorf(GameClock.elapsed_days) + 1.0:
				problems.append("Reconnecting lost tomorrow's flight.")
			var refusal: String = commands.execute(GUEST, &"call_recovery_flight", [])
			if refusal == "" or hub.console_click.hint != refusal or gs.credits != wallet - charged:
				problems.append("The booked morning should rule out a second flight.")
			commands.free()
			_done(gs)
		_drop_hub(hub)
	GameState.local_player_id = local
	_put_back(held)
	return "\n".join(problems)


func test_guest_recovery_preview_changes_at_six_without_a_trip_or_wallet_update() -> String:
	var held: Dictionary = _globals()
	var local: String = GameState.local_player_id
	var host_days: float = GameClock._host_days
	var host_limit: float = GameClock._host_limit
	GameState.local_player_id = GUEST
	FarmCommands.guest = true
	GameState.shuttle_trips[GUEST] = {"moon": PLACE, "ends_at": 3.0, "expedition": true}
	GameClock.follow(2.0 - GameClock.BEFORE_MORNING_DAYS, GameClock.seconds_per_day, false)
	var hub: BeltHub = _hub()
	var problem: String = ""
	if hub.console_click.hint != "Fly home tomorrow at 06:00. Costs 300 CR from the shared wallet.":
		problem = "Before morning an early flight should still be for sale."
	GameClock.follow(2.0, GameClock.seconds_per_day, false)
	hub._process(0.0)
	if hub.console_click.hint != "A flight home is already booked. You land at 06:00 on day 4.":
		problem = "The guest still sees the old offer at 06:00: " + hub.console_click.hint
	_drop_hub(hub)
	GameClock._host_days = host_days
	GameClock._host_limit = host_limit
	GameState.local_player_id = local
	_put_back(held)
	return problem


func test_the_sealed_can_is_built_clickable_and_ignores_a_click_from_far_away() -> String:
	var hub: BeltHub = _hub()
	var problem: String = ""
	var click: Clickable = hub.get_node_or_null("CanClick") as Clickable
	if hub.get_node_or_null("CanBody") == null or click == null:
		problem = "The hub has a can and a CanClick."
	elif click.hint != Shuttle.text("belt_can_hint") or not click.clicked.is_connected(hub._on_can):
		problem = "CanClick carries the hint and calls _on_can."
	else:
		var day: int = GameState.belt_spider_day
		hub.walker.position = BeltHub.DOCK_ARRIVE_AT + Vector3(200.0, 0.0, 200.0)
		hub._on_can()
		if hub._busy or GameState.belt_spider_day != day:
			problem = "A click from out of reach does nothing."
	_drop_hub(hub)
	return problem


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



# --- Review: the terminal panel, driven for real ---------------------------------------------

## The globals the panel reads, put in a known state; `_put_back` restores them.
func _globals() -> Dictionary:
	var held: Dictionary = {
		"credits": GameState.credits, "licensed": GameState.shuttle_licensed, "xp": GameState.lab_xp,
		"supplies": GameState.camp_supplies, "sitter": GameState.lab_sitter.duplicate(true),
		"trips": GameState.shuttle_trips.duplicate(true), "camps": GameState.camps_open.duplicate(),
		"clock": GameClock.elapsed_days,
	}
	GameState.credits = 5000
	GameState.shuttle_licensed = true
	GameState.lab_xp = GameState.xp_for_level(40)
	GameState.camp_supplies = 0
	GameState.lab_sitter = {}
	GameState.shuttle_trips = {}
	GameClock.elapsed_days = _open_day()
	return held


func _put_back(held: Dictionary) -> void:
	GameState.credits = int(held["credits"])
	GameState.shuttle_licensed = bool(held["licensed"])
	GameState.lab_xp = held["xp"]
	GameState.camp_supplies = int(held["supplies"])
	GameState.lab_sitter = held["sitter"]
	GameState.shuttle_trips = held["trips"]
	GameState.camps_open.assign(held["camps"])
	GameClock.elapsed_days = float(held["clock"])
	FarmCommands.guest = false
	FarmCommands.remote = Callable()


func _panel_text(ui: ShuttleUI) -> String:
	var parts: Array[String] = []
	for child: Node in ui._haul_rows[PLACE].lines.get_children():
		parts.append((child as Label).text)
	return "\n".join(parts)


func test_the_terminal_panel_refreshes_its_haul_lines_and_button_for_real() -> String:
	var held: Dictionary = _globals()
	var ui: ShuttleUI = ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var problems: Array[String] = []
	ui._refresh()
	var plan: String = Shuttle.haul_plan_line(PLACE, GameClock.elapsed_days)
	var sitter: String = Shuttle.haul_sitter_warning(PLACE, {}, GameClock.elapsed_days)
	if not _panel_text(ui).contains(plan) or not _panel_text(ui).contains(sitter):
		problems.append("The lines carry the plan and the sitter warning: %s" % _panel_text(ui))
	if ui._haul_rows[PLACE].book.disabled or not ui._haul_rows[PLACE].book.visible:
		problems.append("A bookable haul has an enabled button")
	# A short wallet: the refusal shows and the button is off.
	GameState.credits = 0
	ui._refresh()
	var refusal: String = String(ShuttleUI.haul_view(PLACE, GameClock.elapsed_days, 1)["problem"])
	if not ui._haul_rows[PLACE].book.disabled or refusal == "" or not _panel_text(ui).contains(refusal):
		problems.append("A short wallet shows the refusal and disables Book: %s" % _panel_text(ui))
	GameState.credits = 5000
	# Away: the away line shows and the button is off.
	GameState.shuttle_trips[GameState.local_player_id] = { "moon": PLACE, "ends_at": TRIP_FAR }
	ui._refresh()
	if not ui._haul_rows[PLACE].book.disabled or not _panel_text(ui).contains(Shuttle.text("haul_already_text")):
		problems.append("Away shows the away line and disables Book: %s" % _panel_text(ui))
	GameState.shuttle_trips = {}
	# An empty party: no button.
	ui._party_ids.clear()
	ui._refresh_haul(PLACE, 0)
	if not ui._haul_rows[PLACE].book.disabled:
		problems.append("An empty party cannot book")
	(Engine.get_main_loop() as SceneTree).root.remove_child(ui)
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_pressing_book_sends_the_command_and_a_refusal_stays_on_the_panel() -> String:
	var held: Dictionary = _globals()
	var ui: ShuttleUI = ShuttleUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var problems: Array[String] = []
	var seen: Array[String] = []
	ui.change_scene = func(path: String) -> void: seen.append(path)
	ui._refresh()
	var total: int = ui._haul_rows[PLACE].total
	var asked: Array = []
	var answer: Array[String] = ["The host says no."]
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments])
		return answer[0]
	ui._haul_rows[PLACE].book.pressed.emit()
	if asked != [[&"book_long_haul", [PLACE, [GameState.local_player_id], total]]]:
		problems.append("Book sends the booking at the shown total: %s" % [asked])
	if ui._status.text != "The host says no." or not seen.is_empty():
		problems.append("A refusal is shown and the panel stays: '%s', %s" % [ui._status.text, seen])
	answer[0] = ""
	ui._haul_rows[PLACE].book.pressed.emit()
	if seen != [SceneSwitcher.BELT_SCENE]:
		problems.append("A booking goes to the hub: %s" % [seen])
	(Engine.get_main_loop() as SceneTree).root.remove_child(ui)
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_haul_view_is_set_up_explicitly_and_names_the_sitter_and_the_refusals() -> String:
	var held: Dictionary = _globals()
	var problems: Array[String] = []
	var at: float = GameClock.elapsed_days
	var view: Dictionary = ShuttleUI.haul_view(PLACE, at, 1)
	var text: String = "\n".join(view["lines"] as Array)
	if String(view["problem"]) != "" or not text.contains(Shuttle.haul_sitter_warning(PLACE, {}, at)):
		problems.append("A ready wallet books and the empty sitter is warned: '%s'" % view["problem"])
	GameState.credits = 0
	if ShuttleUI.haul_view(PLACE, at, 1)["problem"] == "":
		problems.append("A wallet with nothing is refused")
	GameState.credits = 5000
	GameState.shuttle_licensed = false
	if ShuttleUI.haul_view(PLACE, at, 1)["problem"] == "":
		problems.append("No licence is refused")
	GameState.shuttle_licensed = true
	if ShuttleUI.haul_view(PLACE, at, Shuttle.party_most() + 1)["problem"] == "":
		problems.append("A party over the most is refused")
	GameState.lab_xp = 0
	if ShuttleUI.haul_view(PLACE, at, 1)["problem"] == "":
		problems.append("No permit is refused")
	_put_back(held)
	return "\n".join(problems)


# --- Review: the camp, the hub staying put, the presence report -------------------------------

func test_booking_again_keeps_one_camp_and_announces_camps_changed_once_each_time() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	var fired: Array[int] = [0]
	gs.camps_changed.connect(func() -> void: fired[0] += 1)
	if _book(gs, at) != "" or fired[0] != 1 or gs.camps_open.count(PLACE) != 1:
		problems.append("The first booking opens the camp and says so once: %d, %s" % [fired[0], gs.camps_open])
	GameClock.elapsed_days = float(gs.shuttle_trips[HOST]["ends_at"])
	gs._end_due_trips()
	var again_at: float = at + 1.0
	for step: int in 40:
		if Shuttle.haul_open(PLACE, again_at) and not TunnelRecall.closed(again_at):
			break
		again_at += 1.0
	var again: String = _book(gs, again_at)
	if again != "" or fired[0] != 2 or gs.camps_open.count(PLACE) != 1:
		problems.append("A second booking keeps one camp and says so once (the supplies changed): '%s', %d, %s" % [again, fired[0], gs.camps_open])
	_done(gs)
	return "\n".join(problems)


func test_the_hub_stays_when_a_guests_trip_ends_or_a_recovery_flight_moves_the_end() -> String:
	var held: Dictionary = GameState.shuttle_trips.duplicate(true)
	GameState.shuttle_trips = {
		GameState.local_player_id: { "moon": PLACE, "ends_at": TRIP_FAR },
		GUEST: { "moon": PLACE, "ends_at": TRIP_FAR },
	}
	var hub: BeltHub = _hub()
	var seen: Array[String] = []
	hub.change_scene = func(path: String) -> void: seen.append(path)
	hub._on_trips_changed()
	GameState.shuttle_trips.erase(GUEST)
	hub._on_trips_changed()
	GameState.shuttle_trips[GameState.local_player_id] = { "moon": PLACE, "ends_at": TRIP_FAR - 100.0 }
	hub._on_trips_changed()
	var problems: Array[String] = []
	if not seen.is_empty():
		problems.append("A guest's trip ending or a nearer end leaves the hub in place: %s" % [seen])
	if Shuttle.text("recovery_called_text") == "":
		problems.append("The console has a line for a flight called")
	_drop_hub(hub)
	GameState.shuttle_trips = held
	return "\n".join(problems)


func test_report_place_to_the_belt_is_taken_only_with_a_trip_and_no_depth() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	if gs.report_place(PLACE, 0, HOST) == "":
		problems.append("No trip: a report from the belt is refused")
	_book(gs, at)
	var taken: String = gs.report_place(PLACE, 0, HOST)
	if taken != "" or gs.place_of(HOST) != PLACE:
		problems.append("With the trip the report is taken: '%s', at %s" % [taken, gs.place_of(HOST)])
	if gs.report_place(PLACE, 1, HOST) == "":
		problems.append("The belt has no depth")
	_done(gs)
	return "\n".join(problems)


func test_the_widened_guards_keep_the_belt_out_of_fast_travel() -> String:
	var problems: Array[String] = []
	var ids: Array = [PLACE, Shuttle.OUTER_MOONS]
	for found: Dictionary in FastTravel.destinations(40, ids):
		if str(found["id"]) in ids:
			problems.append("Fast travel offers %s" % found["id"])
	if Shuttle.haul_data_problem() != "":
		problems.append("The haul data: %s" % Shuttle.haul_data_problem())
	return "\n".join(problems)
