extends "res://tests/coop_net.gd"
## Slice 61, co-op hardening (docs/design/belt_and_outer_moons.md sections 3.3, 5.5, 7, 8): a guest who
## drops folds and pauses their dose, a late join's snapshot carries the taken finds, floaters, every
## player's dose and the cold stamp, a dropped long-haul guest returns to the camp, a split party keeps
## its own return days and goes home alone, the audit hold with a split party, and the day's end with
## players in different zones. Every node is freed; the clock is put back.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const MOON: String = MoonDepth.ZONE
const BELT: String = Shuttle.BELT


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(616161)
	gs.local_player_id = HOST
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 6.25
	return gs


func _done(gs: GameStateScript) -> void:
	CoopWalkers.out.clear()
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


func _row(moon: String, ends_at: float) -> Dictionary:
	return { "moon": moon, "ends_at": ends_at, "expedition": true }


func test_a_dropped_guest_folds_their_dose_and_offline_time_is_never_dosed() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var start: float = GameClock.elapsed_days
	gs.guest_ids["key".sha256_text()] = GUEST
	gs.shuttle_trips[GUEST] = _row(MOON, start + 3.0)
	gs._set_place(GUEST, MOON, 0)
	gs._set_place(GUEST, MOON, 1)
	GameClock.elapsed_days = start + 0.01
	var want: float = 0.01 * DoseRules.rate(1)
	gs.forget_place(GUEST)
	var state: Array = gs.dose_state.get(GUEST, [])
	if state.size() != 2 or absf(float(state[0]) - want) > 0.0001:
		problems.append("The drop must fold the dose taken at depth 1 (%f): %s" % [want, str(state)])
	elif absf(float(state[1]) - GameClock.elapsed_days) > 0.0001:
		problems.append("The fold stamps now: %s" % str(state))
	GameClock.elapsed_days = start + 1.5  # a day and a half offline
	if absf(gs.dose_of(GUEST) - want) > 0.0001:
		problems.append("Offline time must not add dose: %f, want %f" % [gs.dose_of(GUEST), want])
	var players: Array[String] = [HOST]
	gs.let_in_guest("key", {}, players)
	if gs.place_of(GUEST) != MOON or gs.depth_of(GUEST) != 0 or not gs.shuttle_trips.has(GUEST):
		problems.append("A reconnecting guest is back in the camp: %s %d" % [gs.place_of(GUEST), gs.depth_of(GUEST)])
	if absf(gs.dose_of(GUEST) - want) > 0.0001:
		problems.append("Dropping is no way to clear the dose, and it does not build at the hub: %f, want %f" % [gs.dose_of(GUEST), want])
	_done(gs)
	return "\n".join(problems)


func test_a_drop_with_no_dose_state_or_off_the_depths_changes_nothing() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.shuttle_trips[GUEST] = _row(BELT, GameClock.elapsed_days + 3.0)
	gs._set_place(GUEST, BELT, 0)
	gs.forget_place(GUEST)
	gs.forget_place("player_3")
	if gs.dose_state.has(GUEST) or gs.dose_state.has("player_3"):
		problems.append("A drop that was never at a moon depth gets no dose entry: %s" % str(gs.dose_state))
	_done(gs)
	return "\n".join(problems)


func test_a_late_joiners_snapshot_carries_finds_floaters_dose_and_the_cold_stamp() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var day: int = GameClock.get_day_index()
	var now: float = GameClock.elapsed_days
	gs.moon_finds_taken = PhobosDepth.with_taken({}, day, ZoneDepth.find_id(0, 1))
	gs.belt_finds_taken = PhobosDepth.with_taken({}, day, ZoneDepth.find_id(0, 1))
	gs.phobos_finds_taken = PhobosDepth.with_taken({}, day, ZoneDepth.find_id(0, 1))
	gs.floaters_today = BeltHazards.with_floater({}, day, 2, "crystal_ore", Vector3(1.0, 2.0, 3.0))[0]
	gs.dose_state[HOST] = [12.5, now]
	gs.dose_state[GUEST] = [40.0, now]
	gs.player_places[GUEST] = [IceDepth.ZONE, 1]
	gs.cold_since[GUEST] = now - 0.01
	var data: Dictionary = gs.farm_to_dict()
	for key: String in ["moon_finds_taken", "belt_finds_taken", "floaters_today", "dose_state", "cold_since", "phobos_finds_taken"]:
		if not data.has(key):
			problems.append("The snapshot lacks '%s'" % key)
	if gs.farm_dict_problem(data) != "":
		problems.append("The snapshot is not valid: %s" % gs.farm_dict_problem(data))
	var late: GameStateScript = _state()
	FarmCommands.guest = true  # a late joiner is a guest: a host's load would prune stamps of players it does not place
	var loaded: String = late.farm_from_dict(data)
	FarmCommands.guest = false
	if loaded != "":
		problems.append("The late joiner cannot read it: %s" % loaded)
	if late.moon_finds_taken != gs.moon_finds_taken or late.belt_finds_taken != gs.belt_finds_taken:
		problems.append("The taken finds do not arrive")
	if late.floaters_today != gs.floaters_today:
		problems.append("The floaters do not arrive: %s" % str(late.floaters_today))
	if late.dose_state.get(HOST) != [12.5, now] or late.dose_state.get(GUEST) != [40.0, now]:
		problems.append("Each player's dose must arrive: %s" % str(late.dose_state))
	if not late.cold_since.has(GUEST) or absf(float(late.cold_since[GUEST]) - (now - 0.01)) > 0.0001:
		problems.append("The cold stamp must arrive on the late joiner: %s" % str(late.cold_since))
	if (late.phobos_finds_taken as Dictionary).is_empty() or late.phobos_finds_taken != gs._phobos_finds_today():
		problems.append("The Phobos finds taken today must arrive: %s" % str(late.phobos_finds_taken))
	_done(late)
	_done(gs)
	return "\n".join(problems)


func test_a_dropped_long_haul_guest_is_in_the_camp_on_reconnect_and_comes_home_on_the_return_morning() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var start: float = GameClock.elapsed_days
	var ends: float = start + 3.5
	gs.guest_ids["key".sha256_text()] = GUEST
	gs.shuttle_trips[GUEST] = _row(BELT, ends)
	gs._set_place(GUEST, BELT, 0)
	gs.forget_place(GUEST)
	if not gs.shuttle_trips.has(GUEST):
		problems.append("The row stays with a dropped guest")
	GameClock.elapsed_days = start + 1.0
	var players: Array[String] = [HOST]
	gs.let_in_guest("key", {}, players)
	if gs.place_of(GUEST) != BELT:
		problems.append("Back in the camp, not at '%s'" % gs.place_of(GUEST))
	players.append(GUEST)
	CoopSession.players.assign(players)
	GameClock.elapsed_days = ends
	gs._end_due_trips()
	if gs.shuttle_trips.has(GUEST) or gs.place_of(GUEST) != ZonePresence.FARM:
		problems.append("The return morning brings them home: %s" % gs.place_of(GUEST))
	CoopSession.players.clear()
	_done(gs)
	return "\n".join(problems)


func test_a_split_party_has_its_own_return_days_and_each_goes_home_alone() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var start: float = float(floori(GameClock.elapsed_days)) + 0.25
	GameClock.elapsed_days = start
	var early: float = float(floori(start)) + 3.0 + 0.25
	var late: float = float(floori(start)) + 5.0 + 0.25
	gs.shuttle_trips[HOST] = _row(BELT, early)
	gs.shuttle_trips[GUEST] = _row(BELT, late)
	gs._set_place(HOST, BELT, 0)
	gs._set_place(GUEST, BELT, 0)
	CoopSession.players.assign([HOST, GUEST] as Array[String])
	GameClock.elapsed_days = early
	gs._end_due_trips()
	if gs.shuttle_trips.has(HOST) or gs.place_of(HOST) != ZonePresence.FARM:
		problems.append("The first passenger is home on their day: %s" % gs.place_of(HOST))
	if not gs.shuttle_trips.has(GUEST) or gs.place_of(GUEST) != BELT:
		problems.append("The other stays in the camp until their own day")
	GameClock.elapsed_days = late
	gs._end_due_trips()
	if gs.shuttle_trips.has(GUEST) or gs.place_of(GUEST) != ZonePresence.FARM:
		problems.append("The second is home on theirs")
	CoopSession.players.clear()
	_done(gs)
	return "\n".join(problems)


func test_the_audit_holds_only_when_every_player_is_away_with_a_split_party() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	CoopSession.players.assign([HOST, GUEST] as Array[String])
	var ends: float = GameClock.elapsed_days + 5.0
	# One home, one away: no hold, the audit is not held.
	gs.shuttle_trips[GUEST] = _row(BELT, ends)
	if gs._everyone_away():
		problems.append("One home and one away is not 'everyone away'")
	# Both away on different return days: held; the first home arms it; it runs once.
	gs.shuttle_trips[HOST] = _row(BELT, ends - 2.0)
	if not gs._everyone_away():
		problems.append("Both away is everyone away")
	gs.audit_held_day = 0
	gs._audit_morning(14, 7)
	if gs.audit_held_day != 14:
		problems.append("Every player away: the audit is held (%d)" % gs.audit_held_day)
	gs.shuttle_trips.erase(HOST)  # the first lands; the other is still away
	gs._audit_morning(15, 7)
	if gs.audit_held_day != -15:
		problems.append("The first landing morning arms the held audit (%d)" % gs.audit_held_day)
	gs._audit_morning(16, 7)
	if gs.audit_held_day != 0:
		problems.append("It ran the morning after, though the other is still away (%d)" % gs.audit_held_day)
	CoopSession.players.clear()
	_done(gs)
	return "\n".join(problems)


func test_the_hold_survives_a_save_for_a_split_party_and_a_dropped_guest_is_away_only_on_a_haul() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var now: float = GameClock.elapsed_days
	CoopSession.players.assign([HOST, GUEST] as Array[String])
	gs.shuttle_trips[HOST] = _row(BELT, now + 2.0)  # a split party: different return days
	gs.shuttle_trips[GUEST] = _row(BELT, now + 4.0)
	gs._set_place(GUEST, BELT, 0)
	gs.forget_place(GUEST)  # a long haul stays with a dropped guest (section 3.3: not a free way home)
	if not gs.shuttle_trips.has(GUEST) or not gs._everyone_away():
		problems.append("A dropped guest WITH a haul row counts as away: %s" % str(gs.shuttle_trips.keys()))
	gs.audit_held_day = 12
	var back: GameStateScript = _state()
	var loaded: String = back.farm_from_dict(gs.farm_to_dict())
	if loaded != "" or back.audit_held_day != 12:
		problems.append("The hold reloads: '%s' %d" % [loaded, back.audit_held_day])
	if not back.shuttle_trips.has(HOST) or not back.shuttle_trips.has(GUEST) or not back._everyone_away():
		problems.append("The split party's rows reload and still hold the audit: %s" % str(back.shuttle_trips.keys()))
	elif float(back.shuttle_trips[HOST]["ends_at"]) == float(back.shuttle_trips[GUEST]["ends_at"]):
		problems.append("The return days stay split after the reload")
	_done(back)
	# A moon expedition is kept as well: dropping out of it is no free way home.
	gs.shuttle_trips[GUEST] = _row(Shuttle.PHOBOS, now + 2.0)
	gs._set_place(GUEST, Shuttle.PHOBOS, 0)
	gs.forget_place(GUEST)
	if not gs.shuttle_trips.has(GUEST):
		problems.append("An expedition's row stays with the dropped guest")
	# A day trip's row goes with the dropped guest, who is simply home.
	gs.shuttle_trips[GUEST] = { "moon": Shuttle.PHOBOS, "ends_at": now + 1.0 }
	gs._set_place(GUEST, Shuttle.PHOBOS, 0)
	gs.forget_place(GUEST)
	if gs.shuttle_trips.has(GUEST):
		problems.append("A day trip's row goes with the dropped guest")
	if gs._everyone_away():
		problems.append("A guest with no row is not away, so the audit is not held while they are listed")
	CoopSession.players.clear()
	_done(gs)
	return "
".join(problems)


func test_a_dropped_guests_haul_ending_offline_brings_them_home_with_no_dose() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var start: float = GameClock.elapsed_days
	gs.guest_ids["key".sha256_text()] = GUEST
	gs.shuttle_trips[GUEST] = _row(MOON, start + 3.0)
	gs._set_place(GUEST, MOON, 0)
	gs._set_place(GUEST, MOON, 1)
	GameClock.elapsed_days = start + 0.01
	gs.forget_place(GUEST)
	if float((gs.dose_state.get(GUEST, [0.0])[0])) <= 0.0:
		problems.append("The drop folds a dose first: %s" % str(gs.dose_state.get(GUEST)))
	CoopSession.players.assign([HOST] as Array[String])
	GameClock.elapsed_days = start + 3.5  # the haul runs out while they are offline
	gs._end_due_trips()
	if gs.shuttle_trips.has(GUEST):
		problems.append("The ended row is gone")
	if gs.dose_of(GUEST) != 0.0:
		problems.append("They come home with no dose: %f %s" % [gs.dose_of(GUEST), str(gs.dose_state.get(GUEST))])
	var players: Array[String] = [HOST]
	gs.let_in_guest("key", {}, players)
	if gs.place_of(GUEST) == MOON or gs.dose_of(GUEST) != 0.0:
		problems.append("On rejoining they are home, undosed: %s %f" % [gs.place_of(GUEST), gs.dose_of(GUEST)])
	CoopSession.players.clear()
	_done(gs)
	return "
".join(problems)


func test_a_camp_sleeper_and_someone_at_home_end_the_day_together() -> String:
	var host: Node = _host()
	var clock: Node = ClockScript.new()
	var beds: Node = BedsScript.new()
	beds.start(host, clock)
	_guest(host)
	var gs: GameStateScript = host.commands.state
	var problems: Array[String] = []
	clock.elapsed_days = 0.5
	gs.shuttle_trips[GUEST] = _row(BELT, 5.0)
	gs.player_places[GUEST] = [BELT, 0]
	if beds.go_to_bed(GUEST) != "" or clock.elapsed_days != 0.5:
		problems.append("A camp sleeper alone does not end the day while the other is up")
	if beds.go_to_bed(HOST) != "" or clock.elapsed_days != 1.0:
		problems.append("The one at home going to bed ends the day with the camp sleeper counted in bed")
	beds.free()
	clock.free()
	var shown: String = "\n".join(problems)
	return _finish(shown)
