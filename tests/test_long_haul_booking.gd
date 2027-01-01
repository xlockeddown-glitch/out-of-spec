extends RefCounted
## Booking a long haul, the recovery flight and the audit hold (docs/design/belt_and_outer_moons.md
## sections 3.3, 5.5, 7 and 8, slice 48; host booking commands). Every GameState is freed and the clock put back.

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
	# Temporarily exercise a known long-haul destination whose hub has yet to open.
	var place: String = Shuttle.OUTER_MOONS
	var open_at: float = -1.0
	for day: int in 80:
		if Shuttle.haul_open(place, float(day) + 0.1) and not TunnelRecall.closed(float(day) + 0.1):
			open_at = float(day) + 0.1
			break
	if open_at < 0.0:
		_done(gs)
		return "No open day for the outer moons found."
	GameClock.elapsed_days = open_at
	var party: Array = [HOST]
	var zones: Dictionary = DataManager._section_index(ZoneData.TABLE, ZoneData.SECTION)
	var id: StringName = StringName(place)
	var original: Dictionary = zones[id]
	var scene_less: Dictionary = original.duplicate()
	scene_less["hub_scene"] = ""
	zones[id] = scene_less
	var problem: String = gs.book_long_haul(place, party, int(Shuttle.haul_cost(place, 1, gs.camp_supplies)["total"]), HOST)
	zones[id] = original
	var wallet: int = gs.credits
	var row: bool = gs.shuttle_trips.has(HOST)
	_done(gs)
	var problems: Array[String] = []
	if problem != Shuttle.text("no_hub_text") % Shuttle.haul_name(place):
		problems.append("Expected the no-hub refusal, got '%s'" % problem)
	if wallet != 5000 or row:
		problems.append("A refusal charges nothing and books nothing (wallet %d, row %s)" % [wallet, row])
	return "\n".join(problems)


func test_a_booking_charges_once_and_makes_the_row() -> String:
	var gs: GameStateScript = _state()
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
	var at: float = _open_day()
	if _book(gs, at, _total(gs) + 1) == "" or gs.shuttle_trips.has(HOST) or gs.credits != 5000:
		problems.append("A total that differs from the shown one books nothing")
	_done(gs)

	gs = _state()
	var shut: float = _closed_day()
	if shut < 0.0:
		_done(gs)
		return "No closed day found."
	var closed: String = _book(gs, shut)
	if closed == "" or gs.shuttle_trips.has(HOST) or gs.credits != 5000:
		problems.append("A closed window refuses and charges nothing: '%s'" % closed)
	_done(gs)

	gs = _state()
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
	if _audits(gs) != 0 or gs.audit_held_day != -11:
		problems.append("Home on the 11th: only armed (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	gs._on_day_started(12)
	if _audits(gs) != 1 or gs.audit_held_day != 0:
		problems.append("The 12th runs it once and clears the hold (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	gs._on_day_started(13)
	if _audits(gs) != 1:
		problems.append("It does not run again on the 13th")
	_done(gs)
	return "
".join(problems)


func test_the_first_audit_after_a_haul_excuses_a_unit_due_while_its_standard_was_away() -> String:
	var gs: GameStateScript = _state()
	GameClock.elapsed_days = 0.0
	gs.audit_grace_used = true
	gs.steering.error = 0.0
	gs.steering.cal_due_day = 2
	if gs.send_to_oirm(gs.steering.calibrated_by).get("return_day") != 8:
		_done(gs)
		return "The courier should bring the table back on day 8."
	for who: String in gs.players_present():
		gs.shuttle_trips[who] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	GameClock.elapsed_days = 4.0
	gs._on_day_started(5)
	gs.shuttle_trips.erase(HOST)
	GameClock.elapsed_days = 7.0
	gs._on_day_started(8)
	GameClock.elapsed_days = 8.0
	gs._on_day_started(9)
	var problem: String = "The held audit should check the steering on day 9."
	if _audits(gs) == 1 and gs.audit_log[0]["day"] == 9:
		for line: Dictionary in gs.audit_log[0]["lines"]:
			if line["instrument_id"] == gs.STEERING_ID:
				problem = "" if line["excused"] and line["fine"] == 0 else "The hold cost the steering its first excuse."
	_done(gs)
	return problem


## The real landing: the traveller comes home just before 06:00 (_end_due_trips), the morning
## roll follows, and the audit does not run until the morning after.
func test_a_landing_morning_does_not_run_the_held_audit_but_the_next_does() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	CoopSession.players.clear()
	var ends: float = 11.25
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": ends, "expedition": true }
	gs.player_places[HOST] = [PLACE, 0]
	gs._on_day_started(10)
	if gs.audit_held_day != 10:
		problems.append("Held on the 10th: %d" % gs.audit_held_day)
	GameClock.elapsed_days = ends
	gs._end_due_trips()
	gs._on_day_started(12)
	if gs.shuttle_trips.has(HOST):
		problems.append("The traveller landed")
	if _audits(gs) != 0 or gs.audit_held_day != -12:
		problems.append("The landing morning arms it (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	# Away again at once: the armed audit is committed and cannot be held again.
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(13)
	if _audits(gs) != 1 or gs.audit_held_day != 0:
		problems.append("Armed audit runs next morning even if everyone left again (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)
	return "
".join(problems)


func test_an_audit_is_held_only_once() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	CoopSession.players.clear()
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(5)
	gs.shuttle_trips.erase(HOST)
	gs._on_day_started(6)
	gs._on_day_started(7)
	var after_run: int = _audits(gs)
	# Away again on the next due day: that is a fresh audit, held once more, never the old one twice.
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(10)
	if after_run != 1:
		problems.append("The held audit ran on the 7th: %d" % after_run)
	if gs.audit_held_day != 10 or _audits(gs) != 1:
		problems.append("The next audit is its own hold (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	gs.shuttle_trips.erase(HOST)
	gs._on_day_started(11)
	gs._on_day_started(12)
	if _audits(gs) != 2 or gs.audit_held_day != 0:
		problems.append("It runs the morning after (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)
	return "
".join(problems)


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
	bad["audit_held_day"] = "five"
	if gs.farm_dict_problem(bad) == "":
		problems.append("A non-number hold is refused")
	var armed: Dictionary = data.duplicate(true)
	armed["audit_held_day"] = -5
	if gs.farm_dict_problem(armed) != "":
		problems.append("An armed (negative) hold is a valid save")
	var future: Dictionary = { "clock": { "elapsed_days": 3.5 }, "farm": data.duplicate(true) }
	future["farm"]["audit_held_day"] = 9
	if SaveGame.data_problem(future) == "":
		problems.append("A hold dated after the save's day (4) is refused")
	future["farm"]["audit_held_day"] = -4
	if SaveGame.data_problem(future) != "":
		problems.append("A hold armed on the save's day is fine: %s" % SaveGame.data_problem(future))
	var back: GameStateScript = _state()
	var loaded: String = back.farm_from_dict(data)
	if loaded != "" or back.audit_held_day != 5:
		problems.append("The reload keeps the hold: '%s', %d" % [loaded, back.audit_held_day])
	var fresh: GameStateScript = _state()
	fresh.audit_held_day = 3
	var blank: GameStateScript = _state()
	var reset: Dictionary = blank.farm_to_dict()
	_done(blank)
	reset.erase("audit_held_day")
	if fresh.farm_from_dict(reset) != "" or fresh.audit_held_day != 0:
		problems.append("A save with no hold resets it to 0")
	_done(fresh)
	_done(back)
	_done(gs)
	return "\n".join(problems)


# --- A dropped guest ---------------------------------------------------------------------

func test_a_full_guest_book_keeps_a_traveller_until_landing() -> String:
	var gs := _state()
	GameClock.elapsed_days = _open_day()
	var here: Array[String] = [HOST]
	for i: int in gs.MAX_KNOWN_GUESTS:
		gs.guest_ids[str(i).sha256_text()] = "player_%d" % (i + 2)
	gs.next_player_number = gs.MAX_KNOWN_GUESTS + 2
	var trip := {"moon": PLACE, "ends_at": GameClock.elapsed_days + 3.5, "expedition": true}
	gs.shuttle_trips[GUEST] = trip
	var problem := ""
	if gs.let_in_guest("new", {}, here) == "" or gs.guest_ids.has("1".sha256_text()):
		problem = "The next absent guest should make room."
	elif gs.let_in_guest("0", {}, here) != GUEST or gs.place_of(GUEST) != PLACE:
		problem = "The traveller lost their place or their camp."
	else:
		for who: String in gs.guest_ids.values():
			gs.shuttle_trips[who] = trip.duplicate()
		if gs.let_in_guest("another", {}, here) != "" or gs.guest_ids.size() != gs.MAX_KNOWN_GUESTS:
			problem = "A full book of travellers must stay intact."
		gs.shuttle_trips[GUEST].ends_at = GameClock.elapsed_days
		if gs.let_in_guest("another", {}, here) == "" or gs.guest_ids.has("0".sha256_text()):
			problem = "A completed haul must release its spot."
	_done(gs)
	return problem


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


# --- Through the command door ------------------------------------------------------------

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")


func _door(gs: GameStateScript) -> Node:
	var commands: Node = CommandsScript.new()
	commands.state = gs
	return commands


func _booked(gs: GameStateScript) -> String:
	return _book(gs, _open_day())


func test_the_recovery_flight_is_asked_for_on_foot_and_on_the_haul() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var commands: Node = _door(gs)
	var booked: String = _booked(gs)
	if booked != "":
		problems.append("Booking: %s" % booked)
	var on_haul: Variant = commands.execute(HOST, &"call_recovery_flight", [])
	if on_haul != "":
		problems.append("The flight is refused on the haul: '%s'" % str(on_haul))
	# On foot (a traveller who has stepped out) and riding: the door lets it through.
	gs.shuttle_trips[HOST]["ends_at"] = GameClock.elapsed_days + 3.5
	CoopWalkers.stand(HOST, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	var foot: Variant = commands.execute(HOST, &"call_recovery_flight", [])
	if foot == CoopWalkers.REFUSAL:
		problems.append("The flight is refused on foot")
	CoopWalkers.out.clear()
	gs.shuttle_trips[HOST]["ends_at"] = GameClock.elapsed_days + 3.5
	CoopWalkers.riding[HOST] = "rover_x"
	var riding: Variant = commands.execute(HOST, &"call_recovery_flight", [])
	if riding == CoopWalkers.RIDING_REFUSAL:
		problems.append("The flight is refused while riding")
	CoopWalkers.riding.clear()
	commands.free()
	_done(gs)
	return "\n".join(problems)


func test_a_guest_on_a_haul_calls_the_flight_through_the_door() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var commands: Node = _door(gs)
	var at: float = _open_day()
	GameClock.elapsed_days = at
	gs.shuttle_trips[GUEST] = { "moon": PLACE, "ends_at": at + 3.5, "expedition": true }
	gs.player_places[GUEST] = [PLACE, 0]
	var result: Variant = commands.execute(GUEST, &"call_recovery_flight", [])
	if result != "":
		problems.append("A guest at the camp is refused: '%s'" % str(result))
	elif float(gs.shuttle_trips[GUEST]["ends_at"]) >= at + 3.5:
		problems.append("Their row's end moved up")
	commands.free()
	_done(gs)
	return "\n".join(problems)


## Slice 1029: everybody reads the phone, so "you" in one player's line told the other that they were flying home too.
func test_the_phone_names_who_bought_and_who_flies_home_when_it_was_a_friend() -> String:
	var problem: String = ""
	var held: Array = CoopSession.players.duplicate()
	for who: String in [HOST, GUEST]:
		var gs: GameStateScript = _state()
		if who == GUEST:
			CoopSession.players.assign([HOST, GUEST])
		GameClock.elapsed_days = _open_day()
		var said: Array[String] = []
		for place: String in [Shuttle.OUTER_MOONS, PLACE]:
			gs.shuttle_trips[who] = { "moon": place, "ends_at": GameClock.elapsed_days + 3.5, "expedition": true }
			gs.player_places[who] = [place, 0]
			gs.phone_log.clear()
			var replies: Array[String] = [
				gs.buy_zone_gear(BeltHazards.SHIELDED_BAG if place == PLACE else BeltHazards.ICE_CLEATS, who),
				gs.buy_heater(who) if place == Shuttle.OUTER_MOONS else "", gs.call_recovery_flight(who)]
			if replies != ["", "", ""]:
				problem = "%s at %s: %s" % [who, place, replies]
			GameClock.elapsed_days = float(gs.shuttle_trips[who]["ends_at"])
			gs._end_due_trips()
			said.append_array(gs.phone_log.filter(func(line: String) -> bool: return line.contains(" CR") or line.contains("home")))
			GameClock.elapsed_days = _open_day()
		var you := RegEx.create_from_string("(?i)\\byou\\b|is yours")
		for line: String in said:
			if (you.search(line) != null) != (who == HOST) and not line.contains("cartridge fitted") or line.contains("PLAYER 2") != (who == GUEST):
				problem = "%s alone at the lab reads: '%s'" % [who, line]
		if said.size() < 7:
			problem = "%s: %d lines, %s" % [who, said.size(), said]
		CoopSession.players.assign(held)
		_done(gs)
		if problem != "":
			break
	return problem


# --- No free way home -----------------------------------------------------------------------

func test_a_traveller_has_no_free_way_home_from_a_haul() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var booked: String = _booked(gs)
	if booked != "":
		problems.append("Booking: %s" % booked)
	var credits: int = gs.credits
	var report: String = gs.report_place(ZonePresence.FARM, 0, HOST)
	if report != Shuttle.text("haul_no_report_text"):
		problems.append("A report of the farm from the haul: '%s'" % report)
	if gs.shuttle_home(HOST) == "":
		problems.append("shuttle_home is refused on a haul")
	if not gs.shuttle_trips.has(HOST) or gs.place_of(HOST) != PLACE:
		problems.append("The traveller is still at the camp (place '%s')" % gs.place_of(HOST))
	# The 02:00 recall leaves a haul alone: no fee, no flight home.
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 + 2.0 / 24.0 + 0.001
	gs._tick_expeditions()
	if not gs.shuttle_trips.has(HOST) or gs.credits != credits:
		problems.append("The 02:00 recall touched a long haul (credits %d -> %d)" % [credits, gs.credits])
	_done(gs)
	return "\n".join(problems)


func test_the_camp_cannot_be_reached_by_a_report_when_not_booked() -> String:
	var gs: GameStateScript = _state()
	GameClock.elapsed_days = _open_day()
	var reason: String = gs.report_place(PLACE, 0, HOST)
	var deep: String = gs.report_place(PLACE, 2, HOST)
	_done(gs)
	var problems: Array[String] = []
	if reason == "":
		problems.append("A report of the belt with no booking is refused")
	if deep == "":
		problems.append("A report of a belt depth is refused")
	return "\n".join(problems)


func test_a_booked_traveller_still_cannot_report_a_belt_depth() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	var booked: String = _book(gs, at)
	if booked != "":
		problems.append("The booking was refused: %s" % booked)
	# Depth is never allowed: where the belt is a zone ZonePresence refuses it by range, and where it
	# is not, the depth guard in report_place does. (A depth-0 report by a booked traveller is the
	# camp's own place, which the hub slice makes playable, so it is not asserted either way.)
	var why: String = gs.report_place(PLACE, 2, HOST)
	if why == "":
		problems.append("A booked report of a belt depth is accepted")
	if (gs.player_places.get(HOST, []) as Array)[1] != 0:
		problems.append("A refused depth report moved the traveller")
	_done(gs)
	return "
".join(problems)


func test_a_haul_never_advances_deimos_survey() -> String:
	var problems: Array[String] = []
	for place: String in Shuttle.HAULS:
		var gs: GameStateScript = _state()
		var quest: Dictionary = DataManager.get_record(&"quests", gs.EXPEDITION_QUEST, "quests")
		QuestEngine.accept_offer(gs, quest, HOST)
		var survey: Dictionary = gs.player_quest_state[HOST][gs.EXPEDITION_QUEST]
		gs._fly_party([HOST], place, GameClock.elapsed_days + 3.0, true)
		gs.update_quests([HOST], false)
		if not survey.steps_done.is_empty():
			problems.append("Booking %s counted as booking Deimos." % place)
		gs.camp_supplies = 1
		gs._camp_night(HOST, Camp.EXPEDITION_NIGHT_COUNT, false, true)
		gs.update_quests([HOST], false)
		if gs.camp_supplies != 0 or gs.action_count(Camp.EXPEDITION_NIGHT_COUNT, HOST) != 1:
			problems.append("A night on %s still costs a supply and counts as a night away." % place)
		if not survey.steps_done.is_empty() or gs.action_count("deimos_night", HOST) != 0:
			problems.append("The night on %s changed Deimos Survey: %s" % [place, survey])
		_done(gs)
	return "\n".join(problems)


# Keep the old night shown above the survey's base once, even if it was on the Belt. New haul nights add nothing.
const OLD_SURVEY: Dictionary = {
	"camp_supplies": 2, "camps_open": ["deimos"],
	"action_counts": {HOST: {
		"reached_asteroid_belt": {"count": 2, "xp": 0}, "expedition_booked": {"count": 2, "xp": 0},
		"expedition_night": {"count": 2, "xp": 0}}},
	"player_quest_state": {HOST: {"deimos_survey": {
		"accepted": 3, "steps_done": ["book"], "players": [HOST], "done": -1, "carried": {},
		"base": {"book": 1, "nights": 1, "home": 0}, "shown": {"book": 1, "nights": 1}}}},
}


func test_an_old_survey_keeps_its_shown_night_and_pays_once() -> String:
	var gs: GameStateScript = _state()
	GameClock.elapsed_days = 6.0
	var problem: String = _resume_survey(gs, gs.farm_to_dict().merged(OLD_SURVEY, true))
	_done(gs)
	return problem


func _resume_survey(gs: GameStateScript, old: Dictionary) -> String:
	for moon: String in [PLACE, Shuttle.DEIMOS]:
		var problem: String = gs.farm_from_dict(bytes_to_var(var_to_bytes(old)))
		if problem != "":
			return "Loading the survey: " + problem
		gs.update_quests_on_load()
		var survey: Dictionary = gs.player_quest_state[HOST][gs.EXPEDITION_QUEST]
		if survey.steps_done != ["book"] or survey.shown.get("nights") != 1:
			return "Reload changed the one night shown: %s" % [survey]
		gs._fly_party([HOST], moon, GameClock.elapsed_days + 3.0, true)
		if gs._camp_night(HOST, Camp.EXPEDITION_NIGHT_COUNT, false, true) != "":
			return "The night on %s was refused." % moon
		gs.update_quests([HOST], false)
		var nights: int = 2 if moon == Shuttle.DEIMOS else 1
		if survey.shown.get("nights") != nights or ("nights" in survey.steps_done) != (nights == 2) or gs.xp_certificates_given != 0:
			return "Wrong survey progress before leaving %s: %s" % [moon, survey]
		GameClock.elapsed_days += 3.0
		gs._end_due_trips()
		gs.update_quests([HOST], false)
		old = gs.farm_to_dict()
	if not QuestEngine.is_done(gs, gs.EXPEDITION_QUEST, HOST) or gs.held_xp_certificates(HOST) != {"deimos_survey#1": 40}:
		return "Coming home should pay one survey certificate."
	if gs.farm_from_dict(old) != "":
		return "The finished survey did not reload."
	gs.update_quests_on_load()
	if gs.player_quest_state[HOST] != old.player_quest_state[HOST] or gs.xp_certificates_given != 1 or gs.xp_certificates != old.xp_certificates:
		return "Reloading changed the finished survey or paid it again."
	return ""


func test_a_haul_is_never_credited_as_a_finished_expedition() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	GameClock.elapsed_days = at
	var ends: float = at + 3.5
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": ends, "expedition": true }
	gs.player_places[HOST] = [PLACE, 0]
	GameClock.elapsed_days = ends
	gs._end_due_trips()
	if gs.shuttle_trips.has(HOST):
		problems.append("The traveller landed")
	if (gs.action_counts.get(HOST, {}) as Dictionary).has(GameStateScript.EXPEDITION_DONE):
		problems.append("A landing credited an expedition")
	_done(gs)

	# The same on a load past the end.
	gs = _state()
	GameClock.elapsed_days = ends + 1.0
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": ends, "expedition": true }
	gs._settle_trips_on_load()
	if gs.shuttle_trips.has(HOST):
		problems.append("A load past the end brings them home")
	if (gs.action_counts.get(HOST, {}) as Dictionary).has(GameStateScript.EXPEDITION_DONE):
		problems.append("A load credited an expedition")
	_done(gs)
	return "\n".join(problems)


func test_a_save_keeps_the_traveller_at_the_camp() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var booked: String = _booked(gs)
	if booked != "":
		problems.append("Booking: %s" % booked)
	var data: Dictionary = gs.farm_to_dict()
	var back: GameStateScript = _state()
	var loaded: String = back.farm_from_dict(data)
	if loaded != "":
		problems.append("The reload: %s" % loaded)
	if str((back.shuttle_trips.get(HOST, {}) as Dictionary).get("moon", "")) != PLACE:
		problems.append("The row survives the reload: %s" % str(back.shuttle_trips))
	if back.place_of(HOST) != PLACE:
		problems.append("Still away after the reload, not at '%s'" % back.place_of(HOST))
	_done(back)
	_done(gs)
	return "\n".join(problems)


# --- A party -----------------------------------------------------------------------------

func _terminal_pose() -> Vector3:
	return Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y)


func _quote(gs: GameStateScript, place: String) -> Dictionary:
	var saved: Array = [GameState.shuttle_trips, GameState.camp_supplies, GameState._campers]
	GameState.shuttle_trips = gs.shuttle_trips
	GameState.camp_supplies = gs.camp_supplies
	GameState._campers = gs._campers
	var quote: Dictionary = ShuttleUI.expedition_view(GameClock.elapsed_days, 1) if place == Shuttle.DEIMOS else ShuttleUI.haul_view(place, GameClock.elapsed_days, 1)
	GameState.shuttle_trips = saved[0]
	GameState.camp_supplies = saved[1]
	GameState._campers = saved[2]
	return quote


func test_two_separate_bookings_stock_both_travellers() -> String:
	var gs: GameStateScript = _state()
	var total: int = _total(gs)
	var first: String = _book(gs, _open_day())
	var players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	CoopWalkers.stand(GUEST, _terminal_pose())
	var quote: Dictionary = _quote(gs, PLACE)
	var expected: Dictionary = Shuttle.haul_cost(PLACE, 1, 0, GameState.skill_perk("shuttle_fare", GameState.local_player_id))
	var second: String = gs.book_long_haul(PLACE, [GUEST], total, GUEST)
	var problem: String = ""
	if quote.total != expected.total:
		problem = "The terminal offered supplies already owed to the first traveller."
	elif first != "" or second != "" or gs.credits != 5000 - 2 * total or gs.camp_supplies != 2 * Shuttle.haul_nights(PLACE):
		problem = "Both bookings need their own supplies: '%s', '%s', %d left." % [first, second, gs.camp_supplies]
	else:
		gs.camp_supplies += 1
		gs._camp_night(HOST, Camp.EXPEDITION_NIGHT_COUNT, false, true)
		if gs.free_haul_supplies(GameClock.elapsed_days) != 1:
			problem = "A paid night must leave the spare supply free."
		gs.shuttle_trips[GUEST].ends_at = floorf(GameClock.elapsed_days) + 1.0
		if gs.free_haul_supplies(GameClock.elapsed_days) != Shuttle.haul_nights(PLACE):
			problem = "An early return must release the later nights."
	_done(gs)
	CoopSession.players.assign(players)
	return problem


func test_deimos_and_the_belt_stock_both_travellers_in_either_order() -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	var problems: Array[String] = []
	var haul: int = Shuttle.haul_cost(PLACE, 1, 0).total
	var expedition: int = Shuttle.expedition_cost(1, 0).total
	var rate: float = GameState.skill_perk("shuttle_fare", GameState.local_player_id)
	for belt_first: bool in [true, false]:
		var gs: GameStateScript = _state()
		GameClock.elapsed_days = _open_day()  # Both windows open on the first morning.
		CoopSession.players.assign([HOST])
		QuestEngine.update(gs, [HOST, GUEST], true, {}, [gs.EXPEDITION_QUEST])
		var first: String = _book(gs, GameClock.elapsed_days) if belt_first else gs.book_expedition(Shuttle.DEIMOS, [HOST], expedition, HOST)
		CoopSession.players.append(GUEST)
		CoopWalkers.stand(GUEST, _terminal_pose())
		var next: String = Shuttle.DEIMOS if belt_first else PLACE
		var quote: Dictionary = _quote(gs, next)
		var expected: Dictionary = Shuttle.expedition_cost(1, 0, rate) if belt_first else Shuttle.haul_cost(PLACE, 1, 0, rate)
		if quote.total != expected.total or gs.expedition_cost(1, GUEST).total != expedition:
			problems.append("The quote for %s used supplies already owed." % next)
		var second: String = gs.book_expedition(next, [GUEST], expedition, GUEST) if belt_first else gs.book_long_haul(next, [GUEST], haul, GUEST)
		if first != "" or second != "" or gs.credits != 5000 - haul - expedition \
				or gs.camp_supplies != Shuttle.haul_nights(PLACE) + Shuttle.expedition_nights():
			problems.append("Booking %s second: '%s', '%s', %d supplies." % [next, first, second, gs.camp_supplies])
		_done(gs)
	CoopSession.players.assign(players)
	return "\n".join(problems)


func test_disconnected_crews_cannot_push_the_stock_past_the_save_limit() -> String:
	var gs: GameStateScript = _state()
	var at: float = _open_day()
	gs.camp_supplies = Camp.HELD_MOST
	for index: int in Camp.HELD_MOST:
		gs.shuttle_trips["player_%d" % (index + 2)] = {"moon": PLACE, "ends_at": floorf(at) + 1.0, "expedition": true}
	var problem: String = _book(gs, at, int(Shuttle.haul_cost(PLACE, 1, 0).total))
	var safe: bool = problem != "" and gs.camp_supplies == Camp.HELD_MOST and gs.credits == 5000 and not gs.shuttle_trips.has(HOST)
	_done(gs)
	return "" if safe else "A booking must leave a supply count the farm can save."


func test_a_party_of_two_is_charged_and_both_get_rows_and_one_away_refuses_it() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	CoopSession.players.assign([HOST, GUEST])
	CoopWalkers.stand(GUEST, _terminal_pose())
	var at: float = _open_day()
	GameClock.elapsed_days = at
	var total: int = int(Shuttle.haul_cost(PLACE, 2, gs.camp_supplies)["total"])
	var before: int = gs.credits
	var party: Array = [HOST, GUEST]
	var problem: String = gs.book_long_haul(PLACE, party, total, HOST)
	if problem != "":
		problems.append("The party booking was refused: %s" % problem)
	if before - gs.credits != total:
		problems.append("Charged %d, shown %d" % [before - gs.credits, total])
	for id: String in party:
		var row: Variant = gs.shuttle_trips.get(id)
		if not row is Dictionary or str(row["moon"]) != PLACE or not bool(row.get("expedition", false)):
			problems.append("%s has no haul row: %s" % [id, str(row)])
	_done(gs)
	CoopSession.players.clear()

	# A guest already away: the party no longer matches and nothing is charged.
	gs = _state()
	CoopSession.players.assign([HOST, GUEST])
	CoopWalkers.stand(GUEST, _terminal_pose())
	GameClock.elapsed_days = at
	gs.shuttle_trips[GUEST] = { "moon": Shuttle.OUTER_MOONS, "ends_at": at + 5.0, "expedition": true }
	before = gs.credits
	var refused: String = gs.book_long_haul(PLACE, party, total, HOST)
	if refused == "":
		problems.append("A party with a guest already away is refused")
	if gs.credits != before or gs.shuttle_trips.has(HOST):
		problems.append("The refused party was charged or flown")
	_done(gs)
	CoopSession.players.clear()
	CoopWalkers.out.clear()
	return "\n".join(problems)


func test_the_hold_reaches_guests_with_the_oirm_signal() -> String:
	if not "audit_held_day" in (FarmSync.SHOWN_BY.get(&"oirm_changed", []) as Array):
		return "audit_held_day is not synced to guests by oirm_changed"
	return ""


# --- The protocol ------------------------------------------------------------------------

func test_the_protocol_is_64_and_the_hold_is_a_saved_field() -> String:
	var problems: Array[String] = []
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		problems.append("PROTOCOL is %d, expected %d" % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED])
	var gs: GameStateScript = _state()
	if gs.audit_held_day != 0:
		problems.append("A new farm has no hold")
	_done(gs)
	return "\n".join(problems)


# --- Re-review: a bad hold in a save, and a mid-day return ---------------------------------

func test_a_save_with_a_malformed_hold_is_refused_not_crashed() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var data: Dictionary = gs.farm_to_dict()
	var values: Array = [null, {}, [], NAN, INF, -INF, "5", true]
	for value: Variant in values:
		var save: Dictionary = { "clock": { "elapsed_days": 3.5 }, "farm": data.duplicate(true) }
		save["farm"]["audit_held_day"] = value
		var why: String = SaveGame.data_problem(save)
		if why == "":
			problems.append("A hold of %s is accepted" % str(value))
		if gs.farm_dict_problem(save["farm"]) == "":
			problems.append("farm_dict_problem accepts a hold of %s" % str(value))
	_done(gs)
	return "
".join(problems)


## Held on day 10, then a traveller comes home mid-day: the hold is armed at once, so it runs
## on the next morning roll even if everyone is away again before 06:00.
func test_a_mid_day_return_arms_the_held_audit_so_it_runs_next_morning() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	CoopSession.players.clear()
	GameClock.elapsed_days = 9.5
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs.player_places[HOST] = [PLACE, 0]
	gs._on_day_started(10)
	if gs.audit_held_day != 10:
		problems.append("Held on the 10th: %d" % gs.audit_held_day)
	gs._return_traveller(HOST, "home")
	if gs.audit_held_day != -10:
		problems.append("A mid-day return arms the hold at once: %d" % gs.audit_held_day)
	# Everyone leaves again before 06:00; the armed audit is committed regardless.
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs._on_day_started(11)
	if _audits(gs) != 1 or gs.audit_held_day != 0:
		problems.append("It runs on the 11th although all left again (%d, hold %d)" % [_audits(gs), gs.audit_held_day])
	_done(gs)

	# A return with no hold held leaves the hold alone.
	gs = _state()
	CoopSession.players.clear()
	GameClock.elapsed_days = 9.5
	gs.shuttle_trips[HOST] = { "moon": PLACE, "ends_at": 100.0, "expedition": true }
	gs.player_places[HOST] = [PLACE, 0]
	gs._return_traveller(HOST, "home")
	if gs.audit_held_day != 0:
		problems.append("A return with nothing held arms nothing: %d" % gs.audit_held_day)
	_done(gs)
	return "
".join(problems)
