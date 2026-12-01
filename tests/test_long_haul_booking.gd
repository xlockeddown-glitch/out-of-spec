extends RefCounted
## Booking a long haul, the recovery flight and the audit hold (docs/design/belt_and_outer_moons.md
## sections 3.3, 5.5, 7 and 8, slice 48; host commands, no UI, no hub scene yet). The success
## path is driven with `force_haul_hub`. Every GameState is freed and the clock put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const PLACE: String = Shuttle.BELT


func _state(credits: int = 5000) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(484848)
	gs.local_player_id = HOST
	gs.credits = credits
	gs.shuttle_licensed = true
	gs.lab_xp = gs.xp_for_level(40)
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	return gs


func _done(gs: GameStateScript) -> void:
	CoopWalkers.out.clear()
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


## A morning of the first 40 where the haul's window is open and the tunnel recall is not.
func _open_day() -> float:
	for day: int in 40:
		var t: float = float(day) + 0.1
		if Shuttle.haul_open(PLACE, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


func _closed_day() -> float:
	for day: int in 40:
		var t: float = float(day) + 0.1
		if not Shuttle.haul_open(PLACE, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


func _total(gs: GameStateScript) -> int:
	return int(Shuttle.haul_cost(PLACE, 1, gs.camp_supplies)["total"])


func _book(gs: GameStateScript, at: float, shown: int = -1) -> String:
	GameClock.elapsed_days = at
	var party: Array = [HOST]
	return gs.book_long_haul(PLACE, party, _total(gs) if shown < 0 else shown, HOST)


# --- The host command ----------------------------------------------------------------------

func test_the_commands_take_exactly_their_arguments() -> String:
	var problems: Array[String] = []
	if FarmCommands.problem(&"book_long_haul", [PLACE, [HOST], 100]) != "":
		problems.append("book_long_haul with its three arguments is refused: %s" % FarmCommands.problem(&"book_long_haul", [PLACE, [HOST], 100]))
	if FarmCommands.problem(&"book_long_haul", [PLACE, [HOST], 100, "extra", 5]) == "":
		problems.append("book_long_haul takes no extra arguments")
	if FarmCommands.problem(&"book_long_haul", [PLACE, [HOST]]) == "":
		problems.append("book_long_haul needs its total")
	if FarmCommands.problem(&"call_recovery_flight", []) != "":
		problems.append("call_recovery_flight with none is refused: %s" % FarmCommands.problem(&"call_recovery_flight", []))
	if FarmCommands.problem(&"call_recovery_flight", [1, 2]) == "":
		problems.append("call_recovery_flight takes no extra arguments")
	return "\n".join(problems)


func test_with_no_hub_the_host_refuses_and_charges_nothing() -> String:
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	if at < 0.0:
		_done(gs)
		return "No open day found."
	var problem: String = _book(gs, at)
	var wallet: int = gs.credits
	var row: bool = gs.shuttle_trips.has(HOST)
	_done(gs)
	var problems: Array[String] = []
	if problem != Shuttle.text("no_hub_text") % Shuttle.haul_name(PLACE):
		problems.append("Expected the no-hub refusal, got '%s'" % problem)
	if wallet != 5000 or row:
		problems.append("A refusal charges nothing and books nothing (wallet %d, row %s)" % [wallet, row])
	return "\n".join(problems)


func test_a_booking_charges_once_and_makes_the_row() -> String:
	var gs: GameStateScript = _state()
	gs.force_haul_hub = true
	var at: float = _open_day()
	var before: int = gs.credits
	var supplies: int = gs.camp_supplies
	var total: int = _total(gs)
	var problem: String = _book(gs, at)
	var row: Variant = gs.shuttle_trips.get(HOST)
	var charged: int = before - gs.credits
	var ends: float = Shuttle.haul_end(PLACE, at)
	var again: String = _book(gs, at)
	var after_again: int = gs.credits
	var bought: int = gs.camp_supplies - supplies
	var buy: int = int(Shuttle.haul_cost(PLACE, 1, supplies)["buy"])
	_done(gs)
	var problems: Array[String] = []
	if problem != "":
		problems.append("The booking was refused: %s" % problem)
	if charged != total:
		problems.append("Charged %d, shown %d" % [charged, total])
	if not row is Dictionary or str(row["moon"]) != PLACE or not is_equal_approx(float(row["ends_at"]), ends):
		problems.append("The row is wrong: %s" % str(row))
	elif not bool(row.get("expedition", false)):
		problems.append("A long haul's row is an expedition row")
	if bought != buy:
		problems.append("Supplies bought %d, expected %d" % [bought, buy])
	if again != Shuttle.text("haul_already_text"):
		problems.append("A second booking is refused as already away, got '%s'" % again)
	if after_again != before - total:
		problems.append("The refused second booking charged again")
	return "\n".join(problems)


func test_a_changed_price_a_closed_window_and_a_player_already_away_are_refused() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs.force_haul_hub = true
	var at: float = _open_day()
	if _book(gs, at, _total(gs) + 1) == "" or gs.shuttle_trips.has(HOST) or gs.credits != 5000:
		problems.append("A total that differs from the shown one books nothing")
	_done(gs)

	gs = _state()
	gs.force_haul_hub = true
	var shut: float = _closed_day()
	if shut < 0.0:
		_done(gs)
		return "No closed day found."
	var closed: String = _book(gs, shut)
	if closed == "" or gs.shuttle_trips.has(HOST) or gs.credits != 5000:
		problems.append("A closed window refuses and charges nothing: '%s'" % closed)
	_done(gs)

	gs = _state()
	gs.force_haul_hub = true
	gs.shuttle_trips[HOST] = { "moon": Shuttle.DEIMOS, "ends_at": at + 1.0, "expedition": true }
	var away: String = _book(gs, at)
	if away != Shuttle.text("haul_already_text") or gs.credits != 5000:
		problems.append("A player already away is refused: '%s'" % away)
	_done(gs)
	return "\n".join(problems)


# --- The recovery flight -------------------------------------------------------------------

func test_a_recovery_flight_needs_a_haul_and_lands_at_the_next_six() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs.force_haul_hub = true
	if gs.call_recovery_flight(HOST) != Shuttle.text("recovery_none_text"):
		problems.append("No haul, no flight")
	var at: float = _open_day()
	_book(gs, at)
	var original: float = float(gs.shuttle_trips[HOST]["ends_at"])
	var wallet: int = gs.credits
	var problem: String = gs.call_recovery_flight(HOST)
	var landing: float = Shuttle.recovery_landing(at, original)
	var price: int = Shuttle.recovery_price(PLACE, 1)
	if problem != "":
		problems.append("The flight was refused: %s" % problem)
	if wallet - gs.credits != price:
		problems.append("Charged %d, the price is %d" % [wallet - gs.credits, price])
	if not is_equal_approx(float(gs.shuttle_trips[HOST]["ends_at"]), landing):
		problems.append("The row should end at the landing %f, is %f" % [landing, float(gs.shuttle_trips[HOST]["ends_at"])])
	if landing >= original:
		problems.append("The landing is earlier than the return morning")
	if gs.call_recovery_flight(HOST) == "":
		problems.append("A second call is refused (the flight is already on its way)")
	_done(gs)
	return "\n".join(problems)


func test_a_recovery_flight_with_an_empty_wallet_is_waived_and_the_wallet_stays_up() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs.force_haul_hub = true
	var at: float = _open_day()
	_book(gs, at)
	gs.credits = 0
	var problem: String = gs.call_recovery_flight(HOST)
	if problem != "":
		problems.append("An empty wallet still flies: %s" % problem)
	if gs.credits != 0:
		problems.append("The wallet is %d, never below 0" % gs.credits)
	_done(gs)

	gs = _state()
	gs.force_haul_hub = true
	_book(gs, at)
	gs.credits = 7
	problem = gs.call_recovery_flight(HOST)
	if problem != "" or gs.credits != 0:
		problems.append("A short wallet is waived to what it holds: '%s', wallet %d" % [problem, gs.credits])
	_done(gs)
	return "\n".join(problems)


# --- The audit hold -----------------------------------------------------------------------

func _audits(gs: GameStateScript) -> int:
	return gs.audit_log.size()


func test_the_audit_runs_when_someone_is_home_and_holds_only_when_everyone_is_away() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs._on_day_started(5)
	if _audits(gs) != 1 or gs.audit_held_day != 0:
		problems.append("Someone home: the audit runs (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)

	gs = _state()
	CoopSession.players.clear()
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(5)
	if _audits(gs) != 0 or gs.audit_held_day != 5:
		problems.append("Everyone away: the audit waits (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)
	return "\n".join(problems)


func test_one_player_home_means_no_hold() -> String:
	var gs: GameStateScript = _state()
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(5)
	var audits: int = _audits(gs)
	var hold: int = gs.audit_held_day
	CoopSession.players.assign(held)
	_done(gs)
	if audits != 1 or hold != 0:
		return "A guest at home: the audit runs and nothing is held (%d, hold %d)" % [audits, hold]
	return ""


func test_a_held_audit_runs_the_morning_after_someone_is_home_and_only_once() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	CoopSession.players.clear()
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(5)
	gs._on_day_started(6)
	if _audits(gs) != 0 or gs.audit_held_day != 5:
		problems.append("Still away on the 6th: still held (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	gs._on_day_started(10)
	if _audits(gs) != 0 or gs.audit_held_day != 5:
		problems.append("Another audit falling due while held is absorbed (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	gs.shuttle_trips.erase(HOST)
	gs._on_day_started(11)
	if _audits(gs) != 1 or gs.audit_held_day != 0:
		problems.append("Home on the 11th: the held audit runs once and the hold clears (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)
	return "\n".join(problems)


func test_an_audit_is_held_only_once() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	CoopSession.players.clear()
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(5)
	gs.shuttle_trips.erase(HOST)
	gs._on_day_started(6)
	var after_run: int = _audits(gs)
	# Away again on the next due day: that is a fresh audit, held once more, never the old one twice.
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(10)
	if after_run != 1:
		problems.append("The held audit ran on the 6th: %d" % after_run)
	if gs.audit_held_day != 10 or _audits(gs) != 1:
		problems.append("The next audit is its own hold (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	gs.shuttle_trips.erase(HOST)
	gs._on_day_started(11)
	if _audits(gs) != 2 or gs.audit_held_day != 0:
		problems.append("It runs the morning after (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)
	return "\n".join(problems)


func test_the_hold_survives_save_and_reload() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs.audit_held_day = 5
	var data: Dictionary = gs.farm_to_dict()
	if not data.has("audit_held_day") or int(data["audit_held_day"]) != 5:
		problems.append("The hold is in the save: %s" % str(data.get("audit_held_day")))
	if gs.farm_dict_problem(data) != "":
		problems.append("The save is valid: %s" % gs.farm_dict_problem(data))
	var bad: Dictionary = data.duplicate(true)
	bad["audit_held_day"] = -1
	if gs.farm_dict_problem(bad) == "":
		problems.append("A negative hold is refused")
	var back: GameStateScript = _state()
	var loaded: String = back.farm_from_dict(data)
	if loaded != "" or back.audit_held_day != 5:
		problems.append("The reload keeps the hold: '%s', %d" % [loaded, back.audit_held_day])
	var fresh: GameStateScript = _state()
	fresh.audit_held_day = 3
	var reset: Dictionary = _state().farm_to_dict()
	reset.erase("audit_held_day")
	if fresh.farm_from_dict(reset) != "" or fresh.audit_held_day != 0:
		problems.append("A save with no hold resets it to 0")
	_done(fresh)
	_done(back)
	_done(gs)
	return "\n".join(problems)


# --- A dropped guest ---------------------------------------------------------------------

func test_a_reconnecting_guest_lands_in_the_camp_never_at_home() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	GameClock.elapsed_days = at
	gs.guest_ids["key".sha256_text()] = GUEST
	gs.shuttle_trips[GUEST] = { "moon": PLACE, "ends_at": at + 3.5, "expedition": true }
	gs.player_places[GUEST] = [PLACE, 0]
	gs.forget_place(GUEST)
	if not gs.shuttle_trips.has(GUEST):
		problems.append("The host keeps a dropped guest's row")
	var players: Array[String] = [HOST]
	gs.let_in_guest("key", {}, players)
	if not gs.shuttle_trips.has(GUEST):
		problems.append("The row survives the reconnect")
	if gs.place_of(GUEST) != PLACE:
		problems.append("They are back in the camp, not at '%s'" % gs.place_of(GUEST))
	_done(gs)

	# A haul that ended while they were gone: simply home.
	gs = _state()
	GameClock.elapsed_days = at + 5.0
	gs.guest_ids["key".sha256_text()] = GUEST
	gs.shuttle_trips[GUEST] = { "moon": PLACE, "ends_at": at + 3.5, "expedition": true }
	gs.let_in_guest("key", {}, players)
	if gs.shuttle_trips.has(GUEST):
		problems.append("A finished haul's row is cleared on reconnect")
	_done(gs)
	return "\n".join(problems)


# --- The protocol ------------------------------------------------------------------------

func test_the_protocol_is_62_and_the_hold_is_a_saved_field() -> String:
	var problems: Array[String] = []
	if CoopSession.PROTOCOL != 62:
		problems.append("PROTOCOL is %d, expected 62" % CoopSession.PROTOCOL)
	var gs: GameStateScript = _state()
	if gs.audit_held_day != 0:
		problems.append("A new farm has no hold")
	_done(gs)
	return "\n".join(problems)
