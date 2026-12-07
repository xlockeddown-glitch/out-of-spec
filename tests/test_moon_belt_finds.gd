extends RefCounted
## Slice 201: test hardening for slice 170 (PR #398, quest zone checks).
## Covers GameState.take_moon_find, GameState.take_belt_find, GameState.use_lift
## (success paths, refusals, co-op guest paths), and finding F2 (real shuttle
## trips to every shuttle zone keep depth within ZoneDepth.max_depth_of).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const SEED: int = 201201


func _with_globals(body: Callable) -> String:
	var saved_seed: int = GameState.world_seed
	var saved_clock: float = GameClock.elapsed_days
	var saved_guest: bool = FarmCommands.guest
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var saved_walkers: Dictionary = CoopWalkers.out.duplicate(true)
	GameState.world_seed = SEED
	CoopSession.players.clear()
	CoopWalkers.out.clear()
	FarmCommands.guest = false
	var out: Variant = await body.call()
	GameState.world_seed = saved_seed
	GameClock.elapsed_days = saved_clock
	FarmCommands.guest = saved_guest
	CoopSession.players.assign(saved_players)
	CoopWalkers.out = saved_walkers
	return out if out is String else "The test stopped early or did not return a String."


func _fresh_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.credits = 100000
	gs.crystal_ore = 100
	gs.lab_xp = gs.xp_for_level(99)
	gs.shuttle_licensed = true
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	return gs


func _find_day_trip_time(moon: String) -> float:
	for i: int in range(0, 480):
		var t: float = float(i) * 0.05 + 0.02
		if not Shuttle.is_open(moon, t) or TunnelRecall.closed(t):
			continue
		var day: int = floori(t) + 1
		var recall: float = TunnelRecall.at_hour(day, Shuttle.number("recall_hour", 2.0))
		if t + Shuttle.trip_hours() / 24.0 <= recall + Shuttle.EPSILON_H / 24.0:
			return t
	return -1.0


func _find_expedition_time(moon: String) -> float:
	for i: int in range(0, 480):
		var t: float = float(i) * 0.1 + 0.05
		if not Shuttle.is_open(moon, t) or TunnelRecall.closed(t):
			continue
		var back: float = Shuttle.expedition_end(t)
		if Shuttle.closes_at(moon, t) >= back - Shuttle.EPSILON_H / 24.0:
			return t
	return -1.0


func _find_haul_time(place: String) -> float:
	for day: int in range(0, 40):
		var t: float = float(day) + 0.1
		if Shuttle.haul_open(place, t) and not TunnelRecall.closed(t):
			return t
	return -1.0


func test_take_moon_find_success_refusals_and_coop_guest() -> String:
	return await _with_globals(func() -> String:
		var problems: Array[String] = []
		var gs: GameStateScript = _fresh_state()
		GameClock.elapsed_days = 2.25
		var day: int = GameClock.get_day_index()

		# Refusal: not on a moon trip.
		var off_trip: String = gs.take_moon_find("d1_f0", day, HOST)
		if off_trip != Shuttle.text("moon_find_wrong"):
			problems.append("Expected moon_find_wrong off trip, got '%s'." % off_trip)

		# Refusal: on moon trip at hub (depth 0).
		gs.shuttle_trips[HOST] = { "moon": MoonDepth.ZONE, "ends_at": 1.0e9, "expedition": true }
		gs.player_places[HOST] = [MoonDepth.ZONE, 0]
		var at_hub: String = gs.take_moon_find("d1_f0", day, HOST)
		if at_hub != Shuttle.text("moon_find_wrong"):
			problems.append("Expected moon_find_wrong at hub, got '%s'." % at_hub)

		# Refusal: guest flag set locally.
		gs.player_places[HOST] = [MoonDepth.ZONE, 1]
		FarmCommands.guest = true
		var guest_local: String = gs.take_moon_find("d1_f0", day, HOST)
		FarmCommands.guest = false
		if guest_local != Shuttle.text("moon_find_wrong"):
			problems.append("Expected moon_find_wrong for guest, got '%s'." % guest_local)

		# Refusal: stale day.
		var stale: String = gs.take_moon_find("d1_f0", day - 1, HOST)
		if stale != Shuttle.text("moon_find_stale"):
			problems.append("Expected moon_find_stale, got '%s'." % stale)

		# Refusal: unknown find id.
		var missing: String = gs.take_moon_find("d1_f99", day, HOST)
		if missing != Shuttle.text("moon_find_missing"):
			problems.append("Expected moon_find_missing, got '%s'." % missing)

		# Refusal: dose spent.
		gs.dose_state[HOST] = [DoseRules.LIMIT, GameClock.elapsed_days]
		var dose_out: String = gs.take_moon_find("d1_f0", day, HOST)
		if dose_out != MoonDepth.dose_out_reply():
			problems.append("Expected dose_out_reply, got '%s'." % dose_out)
		gs.dose_state[HOST] = DoseRules.shelter_reset(GameClock.elapsed_days)

		# Refusal: cold out.
		gs.cold_since[HOST] = GameClock.elapsed_days - 10.0
		var cold_out: String = gs.take_moon_find("d1_f0", day, HOST)
		if cold_out != MoonDepth.cold_out_reply():
			problems.append("Expected cold_out_reply, got '%s'." % cold_out)
		gs.cold_since[HOST] = GameClock.elapsed_days

		# Refusal/hazard: slick find without cleats slides and advances clock.
		var before_slide_clock: float = GameClock.elapsed_days
		var before_slide_credits: int = gs.credits
		var slid: String = gs.take_moon_find("d1_f1", day, HOST)
		var want_slid: String = Shuttle.text("moon_find_slid") % SP811.integer(MoonDepth.slide_cost_min())
		if slid != want_slid:
			problems.append("Expected slick slide '%s', got '%s'." % [want_slid, slid])
		if GameClock.elapsed_days <= before_slide_clock or gs.credits != before_slide_credits:
			problems.append("Slick slide did not advance clock or changed credits.")
		if "d1_f1" in gs.moon_finds_taken_today():
			problems.append("Slick slide marked find taken.")

		# Success: non-slick find at depth 1.
		var cr_before: int = gs.credits
		var ok_flat: String = gs.take_moon_find("d1_f0", day, HOST)
		if ok_flat != "":
			problems.append("Expected success for d1_f0, got '%s'." % ok_flat)
		if gs.credits != cr_before + MoonDepth.reward_credits(1):
			problems.append("d1_f0 paid %d instead of %d." % [gs.credits - cr_before, MoonDepth.reward_credits(1)])
		if not "d1_f0" in gs.moon_finds_taken_today():
			problems.append("d1_f0 not recorded in moon_finds_taken_today.")
		if gs.action_count(gs.FIND_PREFIX + MoonDepth.ZONE + ":frost_salt", HOST) != 1:
			problems.append("frost_salt quest action count not recorded.")

		# Refusal: already taken today.
		var cr_before_dup: int = gs.credits
		var dup: String = gs.take_moon_find("d1_f0", day, HOST)
		if dup != Shuttle.text("moon_find_taken") or gs.credits != cr_before_dup:
			problems.append("Expected moon_find_taken on double-take, got '%s'." % dup)

		# Success: deep slick core with cleats at depth 4 awards deep core XP.
		gs.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": [BeltHazards.ICE_CLEATS] }
		gs.player_places[HOST] = [MoonDepth.ZONE, 4]
		gs.cold_since[HOST] = GameClock.elapsed_days
		var cr_before_d4: int = gs.credits
		var ok_core: String = gs.take_moon_find("d4_f1", day, HOST)
		if ok_core != "":
			problems.append("Expected success for d4_f1 with cleats, got '%s'." % ok_core)
		if gs.credits != cr_before_d4 + MoonDepth.reward_credits(4):
			problems.append("d4_f1 paid %d instead of %d." % [gs.credits - cr_before_d4, MoonDepth.reward_credits(4)])
		if gs.action_count("take_moon_core", HOST) != 1:
			problems.append("take_moon_core action count not recorded for deep core.")

		# Co-op guest path: host executes guest command, prevents host double-take, guest request forwards.
		CoopSession.players.assign([HOST, GUEST])
		gs.shuttle_trips[GUEST] = { "moon": MoonDepth.ZONE, "ends_at": 1.0e9, "expedition": true }
		gs.player_places[GUEST] = [MoonDepth.ZONE, 2]
		gs.dose_state[GUEST] = DoseRules.shelter_reset(GameClock.elapsed_days)
		gs.cold_since[GUEST] = GameClock.elapsed_days
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var cr_before_guest: int = gs.credits
		var guest_ans: Variant = commands.execute(GUEST, &"take_moon_find", ["d2_f0", day])
		if guest_ans != "":
			problems.append("Guest execute take_moon_find failed: '%s'." % str(guest_ans))
		if gs.credits != cr_before_guest + MoonDepth.reward_credits(2):
			problems.append("Guest take_moon_find did not pay shared wallet.")
		if gs.action_count(gs.FIND_PREFIX + MoonDepth.ZONE + ":frost_salt", GUEST) != 1:
			problems.append("Guest quest action count not recorded.")
		gs.player_places[HOST] = [MoonDepth.ZONE, 2]
		if gs.take_moon_find("d2_f0", day, HOST) != Shuttle.text("moon_find_taken"):
			problems.append("Host was able to double-take guest's moon find.")

		commands.guest = true
		var forwarded: Array = []
		commands.remote = func(action: StringName, args: Array) -> Variant:
			forwarded.append([action, args])
			return ""
		var req_ans: Variant = await commands.request(&"take_moon_find", ["d2_f1", day])
		if req_ans != "" or forwarded.size() != 1 or forwarded[0][0] != &"take_moon_find" or forwarded[0][1] != ["d2_f1", day]:
			problems.append("Guest request did not forward take_moon_find: %s" % [forwarded])
		if "d2_f1" in gs.moon_finds_taken_today():
			problems.append("Guest request mutated local moon_finds_taken.")
		# Positive control: in this same state a local take succeeds, so the check above can fail.
		commands.guest = false
		var local_moon: String = gs.take_moon_find("d2_f1", day, HOST)
		if local_moon != "" or not "d2_f1" in gs.moon_finds_taken_today():
			problems.append("Control: a local take of d2_f1 failed: '%s'." % local_moon)
		commands.free()
		gs.free()
		return "\n".join(problems)
	)


func test_take_belt_find_success_refusals_and_coop_guest() -> String:
	return await _with_globals(func() -> String:
		var problems: Array[String] = []
		var gs: GameStateScript = _fresh_state()
		GameClock.elapsed_days = 2.25
		var day: int = GameClock.get_day_index()

		# Refusal: not on belt trip.
		var off_trip: String = gs.take_belt_find("d1_f0", day, HOST)
		if off_trip != Shuttle.text("belt_claim_wrong"):
			problems.append("Expected belt_claim_wrong off trip, got '%s'." % off_trip)

		# Refusal: at belt hub (depth 0).
		gs.shuttle_trips[HOST] = { "moon": BeltDepth.ZONE, "ends_at": 1.0e9, "expedition": true }
		gs.player_places[HOST] = [BeltDepth.ZONE, 0]
		var at_hub: String = gs.take_belt_find("d1_f0", day, HOST)
		if at_hub != Shuttle.text("belt_claim_wrong"):
			problems.append("Expected belt_claim_wrong at hub, got '%s'." % at_hub)

		# Refusal: guest flag set locally.
		gs.player_places[HOST] = [BeltDepth.ZONE, 1]
		FarmCommands.guest = true
		var guest_local: String = gs.take_belt_find("d1_f0", day, HOST)
		FarmCommands.guest = false
		if guest_local != Shuttle.text("belt_claim_wrong"):
			problems.append("Expected belt_claim_wrong for guest, got '%s'." % guest_local)

		# Refusal: stale day.
		var stale: String = gs.take_belt_find("d1_f0", day - 1, HOST)
		if stale != Shuttle.text("belt_claim_stale"):
			problems.append("Expected belt_claim_stale, got '%s'." % stale)

		# Refusal: unknown find id.
		var missing: String = gs.take_belt_find("d1_f99", day, HOST)
		if missing != Shuttle.text("belt_claim_missing"):
			problems.append("Expected belt_claim_missing, got '%s'." % missing)

		# Refusal: suit air out.
		gs.cold_since[HOST] = GameClock.elapsed_days - 10.0
		var air_out: String = gs.take_belt_find("d1_f0", day, HOST)
		if air_out != BeltDepth.air_out_reply():
			problems.append("Expected air_out_reply, got '%s'." % air_out)
		gs.cold_since[HOST] = GameClock.elapsed_days

		# Success: depth 1 metal_sample.
		var cr_before: int = gs.credits
		var ok: String = gs.take_belt_find("d1_f0", day, HOST)
		if ok != "":
			problems.append("Expected success for belt d1_f0, got '%s'." % ok)
		if gs.credits != cr_before + BeltDepth.reward_credits(1):
			problems.append("Belt d1_f0 paid %d instead of %d." % [gs.credits - cr_before, BeltDepth.reward_credits(1)])
		if not "d1_f0" in gs.belt_finds_taken_today():
			problems.append("d1_f0 not recorded in belt_finds_taken_today.")
		if gs.action_count(gs.FIND_PREFIX + BeltDepth.ZONE + ":" + BeltDepth.KIND, HOST) != 1:
			problems.append("Belt metal_sample quest action count not recorded.")

		# Refusal: already taken today.
		var cr_before_dup: int = gs.credits
		var dup: String = gs.take_belt_find("d1_f0", day, HOST)
		if dup != Shuttle.text("belt_claim_taken") or gs.credits != cr_before_dup:
			problems.append("Expected belt_claim_taken on double-take, got '%s'." % dup)

		# Co-op guest path.
		CoopSession.players.assign([HOST, GUEST])
		gs.shuttle_trips[GUEST] = { "moon": BeltDepth.ZONE, "ends_at": 1.0e9, "expedition": true }
		gs.player_places[GUEST] = [BeltDepth.ZONE, 2]
		gs.cold_since[GUEST] = GameClock.elapsed_days
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var cr_before_guest: int = gs.credits
		var guest_ans: Variant = commands.execute(GUEST, &"take_belt_find", ["d2_f0", day])
		if guest_ans != "":
			problems.append("Guest execute take_belt_find failed: '%s'." % str(guest_ans))
		if gs.credits != cr_before_guest + BeltDepth.reward_credits(2):
			problems.append("Guest take_belt_find did not pay shared wallet.")
		if gs.action_count(gs.FIND_PREFIX + BeltDepth.ZONE + ":" + BeltDepth.KIND, GUEST) != 1:
			problems.append("Guest belt quest action count not recorded.")
		gs.player_places[HOST] = [BeltDepth.ZONE, 2]
		if gs.take_belt_find("d2_f0", day, HOST) != Shuttle.text("belt_claim_taken"):
			problems.append("Host was able to double-take guest's belt find.")

		commands.guest = true
		var forwarded: Array = []
		commands.remote = func(action: StringName, args: Array) -> Variant:
			forwarded.append([action, args])
			return ""
		var req_ans: Variant = await commands.request(&"take_belt_find", ["d2_f1", day])
		if req_ans != "" or forwarded.size() != 1 or forwarded[0][0] != &"take_belt_find" or forwarded[0][1] != ["d2_f1", day]:
			problems.append("Guest request did not forward take_belt_find: %s" % [forwarded])
		if "d2_f1" in gs.belt_finds_taken_today():
			problems.append("Guest request mutated local belt_finds_taken.")
		# Positive control: in this same state a local take succeeds, so the check above can fail.
		commands.guest = false
		var local_belt: String = gs.take_belt_find("d2_f1", day, HOST)
		if local_belt != "" or not "d2_f1" in gs.belt_finds_taken_today():
			problems.append("Control: a local take of d2_f1 failed: '%s'." % local_belt)
		commands.free()
		gs.free()
		return "\n".join(problems)
	)


func test_use_lift_success_refusals_and_coop_guest() -> String:
	return await _with_globals(func() -> String:
		var problems: Array[String] = []
		var gs: GameStateScript = _fresh_state()
		GameClock.elapsed_days = 2.25

		# Refusal: rover not in a zone.
		if gs.use_lift(3, HOST) != "The rover is not in a zone.":
			problems.append("Expected 'The rover is not in a zone.' when rover_zone is empty.")

		# Refusal: zone without a lift.
		gs.rover_zone = VallesDepth.ZONE
		gs.rover_lent = true
		gs.rover_depth = 0
		if gs.use_lift(3, HOST) != "There is no lift here.":
			problems.append("Expected 'There is no lift here.' in Valles Marineris.")

		# Refusal: Ice Caves lab level gate at hub.
		gs.rover_zone = IceDepth.ZONE
		gs.rover_depth = 0
		gs.lab_xp = 0
		var ice_gate: String = gs.use_lift(3, HOST)
		if ice_gate == "" or ice_gate != gs.ice_depth_problem(ZoneDepth.LIFT_EVERY):
			problems.append("Expected Ice Caves gate refusal, got '%s'." % ice_gate)
		gs.lab_xp = gs.xp_for_level(99)

		# Refusal: hub lift broken (no repaired lift).
		gs.rover_zone = MineDepth.ZONE
		gs.rover_depth = 0
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0))
		gs.player_places[HOST] = [MineDepth.ZONE, 0]
		if gs.use_lift(3, HOST) != "The lift is broken. Repair it from its far end first.":
			problems.append("Expected broken hub lift refusal.")

		# Refusal: non-lift depth (depth 1).
		gs.rover_depth = 1
		gs.player_places[HOST] = [MineDepth.ZONE, 1]
		if gs.use_lift(0, HOST) != "There is no lift here.":
			problems.append("Expected 'There is no lift here.' at depth 1.")

		# Refusal: at lift depth 3 while unrepaired.
		gs.rover_depth = 3
		gs.player_places[HOST] = [MineDepth.ZONE, 3]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
		if gs.use_lift(0, HOST) != "The lift is broken.":
			problems.append("Expected 'The lift is broken.' at unrepaired depth 3.")

		# Refusal: raced target_depth.
		gs.lifts_repaired[MineDepth.ZONE] = [3]
		gs.rover_depth = 0
		gs.player_places[HOST] = [MineDepth.ZONE, 0]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0))
		if gs.use_lift(6, HOST) != "The rover has moved: look again.":
			problems.append("Expected raced target_depth refusal.")

		# Refusal: deep gate: hub lift to repaired depth 6 (Aquifer without pump).
		gs.rover_zone = AquiferDepth.ZONE
		gs.rover_depth = 0
		gs.player_places[HOST] = [AquiferDepth.ZONE, 0]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0))
		gs.lifts_repaired[AquiferDepth.ZONE] = [3, 6]
		gs.pump_owned = false
		var aq_gate: String = gs.use_lift(6, HOST)
		if aq_gate == "" or aq_gate != gs.deep_problem(AquiferDepth.ZONE):
			problems.append("Expected Aquifer deep gate refusal, got '%s'." % aq_gate)

		# Refusal: too far from lift.
		gs.rover_zone = MineDepth.ZONE
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0) + Vector3(50.0, 0.0, 0.0))
		if gs.use_lift(3, HOST) != "The rover is too far from that.":
			problems.append("Expected reach refusal when far from lift.")

		# Success: hub (0) -> depth 3, then depth 3 -> hub (0).
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0))
		var down_err: String = gs.use_lift(3, HOST)
		if down_err != "" or gs.rover_depth != 3 or int(gs.deepest_depth.get(MineDepth.ZONE, 0)) != 3:
			problems.append("use_lift(3) failed: '%s', depth=%d." % [down_err, gs.rover_depth])
		if gs.action_count(gs.DEPTH_PREFIX + MineDepth.ZONE, HOST) != 3:
			problems.append("Host depth action_count not recorded on use_lift(3).")

		gs.player_places[HOST] = [MineDepth.ZONE, 3]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
		var up_err: String = gs.use_lift(0, HOST)
		if up_err != "" or gs.rover_depth != 0:
			problems.append("use_lift(0) failed: '%s', depth=%d." % [up_err, gs.rover_depth])

		# Co-op guest path: refused when not with rover, succeeds when with rover.
		CoopSession.players.assign([HOST, GUEST])
		var commands: Node = CommandsScript.new()
		commands.state = gs
		gs.player_places[GUEST] = [ZonePresence.FARM, 0]
		var away_guest: Variant = commands.execute(GUEST, &"use_lift", [3])
		if away_guest != "Only someone with the rover can take it up or down.":
			problems.append("Expected not-with-rover refusal for guest, got '%s'." % str(away_guest))

		gs.player_places[GUEST] = [MineDepth.ZONE, 0]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(0))
		var guest_ok: Variant = commands.execute(GUEST, &"use_lift", [3])
		if guest_ok != "" or gs.rover_depth != 3:
			problems.append("Guest use_lift(3) failed: '%s', depth=%d." % [str(guest_ok), gs.rover_depth])
		if gs.action_count(gs.DEPTH_PREFIX + MineDepth.ZONE, GUEST) != 3:
			problems.append("Guest depth action_count not recorded on use_lift(3).")

		commands.guest = true
		var forwarded: Array = []
		commands.remote = func(action: StringName, args: Array) -> Variant:
			forwarded.append([action, args])
			return ""
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
		var req_ans: Variant = await commands.request(&"use_lift", [0])
		if req_ans != "" or forwarded.size() != 1 or forwarded[0][0] != &"use_lift" or forwarded[0][1] != [0]:
			problems.append("Guest request did not forward use_lift: %s" % [forwarded])
		if gs.rover_depth != 3:
			problems.append("Guest request mutated local rover_depth.")
		# Positive control: in this same state a local ride succeeds, so the check above can fail.
		commands.guest = false
		var local_ride: String = gs.use_lift(0, HOST)
		if local_ride != "" or gs.rover_depth != 0:
			problems.append("Control: a local use_lift(0) failed: '%s', depth=%d." % [local_ride, gs.rover_depth])
		commands.free()
		gs.free()
		return "\n".join(problems)
	)


func _check_depth_bound(gs: GameStateScript, zone: String, max_d: int, label: String, problems: Array[String]) -> void:
	var d: int = gs.depth_of(HOST)
	if d < 0 or d > max_d:
		problems.append("%s (%s): depth_of=%d exceeds max_depth=%d." % [zone, label, d, max_d])
	var counted: int = gs.action_count(gs.DEPTH_PREFIX + zone, HOST)
	if counted > max_d:
		problems.append("%s (%s): action_count depth=%d exceeds max_depth=%d." % [zone, label, counted, max_d])
	var deepest: int = int(gs.deepest_depth.get(zone, 0))
	if deepest > max_d:
		problems.append("%s (%s): deepest_depth=%d exceeds max_depth=%d." % [zone, label, deepest, max_d])


func test_real_shuttle_trips_keep_depth_within_zone_max_depth() -> String:
	return await _with_globals(func() -> String:
		var problems: Array[String] = []

		# 1. Phobos day trip (max_depth = 0).
		var phobos_t: float = _find_day_trip_time(Shuttle.PHOBOS)
		if phobos_t < 0.0:
			return "No Phobos launch window found."
		GameClock.elapsed_days = phobos_t
		var gs_p: GameStateScript = _fresh_state()
		var p_err: String = gs_p.book_shuttle(Shuttle.PHOBOS, [HOST], HOST)
		if p_err != "":
			problems.append("Phobos book_shuttle failed: '%s'." % p_err)
		var p_max: int = ZoneDepth.max_depth_of(Shuttle.PHOBOS)
		_check_depth_bound(gs_p, Shuttle.PHOBOS, p_max, "after booking", problems)
		if gs_p.enter_phobos_deep(HOST) != "":
			problems.append("Phobos enter_phobos_deep failed.")
		_check_depth_bound(gs_p, Shuttle.PHOBOS, p_max, "after enter_phobos_deep", problems)
		if gs_p.report_place(Shuttle.PHOBOS, p_max + 1, HOST) == "":
			problems.append("Phobos accepted report_place beyond max_depth.")
		_check_depth_bound(gs_p, Shuttle.PHOBOS, p_max, "after over-max report", problems)
		gs_p.free()

		# 2. Deimos day trip (max_depth = 0).
		var deimos_t: float = _find_day_trip_time(Shuttle.DEIMOS)
		if deimos_t < 0.0:
			return "No Deimos day-trip launch window found."
		GameClock.elapsed_days = deimos_t
		var gs_d: GameStateScript = _fresh_state()
		var d_err: String = gs_d.book_shuttle(Shuttle.DEIMOS, [HOST], HOST)
		if d_err != "":
			problems.append("Deimos book_shuttle failed: '%s'." % d_err)
		var d_max: int = ZoneDepth.max_depth_of(Shuttle.DEIMOS)
		_check_depth_bound(gs_d, Shuttle.DEIMOS, d_max, "day trip after booking", problems)
		if gs_d.enter_deimos_deep(HOST) != "":
			problems.append("Deimos enter_deimos_deep failed.")
		_check_depth_bound(gs_d, Shuttle.DEIMOS, d_max, "day trip after enter_deimos_deep", problems)
		if gs_d.report_place(Shuttle.DEIMOS, d_max + 1, HOST) == "":
			problems.append("Deimos day trip accepted report_place beyond max_depth.")
		_check_depth_bound(gs_d, Shuttle.DEIMOS, d_max, "day trip after over-max report", problems)
		gs_d.free()

		# 3. Deimos expedition (max_depth = 0).
		var exp_t: float = _find_expedition_time(Shuttle.DEIMOS)
		if exp_t < 0.0:
			return "No Deimos expedition launch window found."
		GameClock.elapsed_days = exp_t
		var gs_e: GameStateScript = _fresh_state()
		gs_e.player_quest_state[HOST] = { gs_e.EXPEDITION_QUEST: {
				"accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1,
				"carried": {},
			} }
		var exp_total: int = int(gs_e.expedition_cost(1)["total"])
		var e_err: String = gs_e.book_expedition(Shuttle.DEIMOS, [HOST], exp_total, HOST)
		if e_err != "":
			problems.append("Deimos book_expedition failed: '%s'." % e_err)
		_check_depth_bound(gs_e, Shuttle.DEIMOS, d_max, "expedition after booking", problems)
		if gs_e.report_place(Shuttle.DEIMOS, d_max + 1, HOST) == "":
			problems.append("Deimos expedition accepted report_place beyond max_depth.")
		_check_depth_bound(gs_e, Shuttle.DEIMOS, d_max, "expedition after over-max report", problems)
		gs_e.free()

		# 4. Asteroid Belt long haul (max_depth = 6).
		var belt_t: float = _find_haul_time(Shuttle.BELT)
		if belt_t < 0.0:
			return "No Asteroid Belt launch window found."
		GameClock.elapsed_days = belt_t
		var gs_b: GameStateScript = _fresh_state()
		var b_total: int = int(Shuttle.haul_cost(Shuttle.BELT, 1, gs_b.camp_supplies)["total"])
		var b_err: String = gs_b.book_long_haul(Shuttle.BELT, [HOST], b_total, HOST)
		if b_err != "":
			problems.append("Belt book_long_haul failed: '%s'." % b_err)
		var b_max: int = ZoneDepth.max_depth_of(Shuttle.BELT)
		_check_depth_bound(gs_b, Shuttle.BELT, b_max, "after booking", problems)
		for depth: int in range(1, b_max + 1):
			var step_err: String = gs_b.change_belt_depth(depth, HOST)
			if step_err != "":
				problems.append("Belt change_belt_depth(%d) failed: '%s'." % [depth, step_err])
			if gs_b.depth_of(HOST) != depth:
				problems.append("Belt depth_of=%d after change_belt_depth(%d)." % [gs_b.depth_of(HOST), depth])
			_check_depth_bound(gs_b, Shuttle.BELT, b_max, "at depth %d" % depth, problems)
			if depth == BeltHazards.STATION_DEPTH:
				var rep_err: String = gs_b.repair_lift(HOST)
				if rep_err != "":
					problems.append("Belt station repair failed: '%s'." % rep_err)
		if gs_b.change_belt_depth(b_max + 1, HOST) == "":
			problems.append("Belt change_belt_depth(%d) succeeded past max_depth." % (b_max + 1))
		if gs_b.report_place(Shuttle.BELT, b_max + 1, HOST) == "" or gs_b.report_place(Shuttle.BELT, 99, HOST) == "":
			problems.append("Belt report_place succeeded past max_depth.")
		_check_depth_bound(gs_b, Shuttle.BELT, b_max, "after over-max attempts", problems)
		gs_b.free()

		# 5. Outer Moons long haul (max_depth = 6).
		var moon_t: float = _find_haul_time(Shuttle.OUTER_MOONS)
		if moon_t < 0.0:
			return "No Outer Moons launch window found."
		GameClock.elapsed_days = moon_t
		var gs_m: GameStateScript = _fresh_state()
		var m_total: int = int(Shuttle.haul_cost(Shuttle.OUTER_MOONS, 1, gs_m.camp_supplies)["total"])
		var m_err: String = gs_m.book_long_haul(Shuttle.OUTER_MOONS, [HOST], m_total, HOST)
		if m_err != "":
			problems.append("Outer Moons book_long_haul failed: '%s'." % m_err)
		var m_max: int = ZoneDepth.max_depth_of(Shuttle.OUTER_MOONS)
		_check_depth_bound(gs_m, Shuttle.OUTER_MOONS, m_max, "after booking", problems)
		for depth: int in range(1, m_max + 1):
			var step_err: String = gs_m.report_place(Shuttle.OUTER_MOONS, depth, HOST)
			if step_err != "":
				problems.append("Outer Moons report_place(%d) failed: '%s'." % [depth, step_err])
			if gs_m.depth_of(HOST) != depth:
				problems.append("Outer Moons depth_of=%d after report_place(%d)." % [gs_m.depth_of(HOST), depth])
			_check_depth_bound(gs_m, Shuttle.OUTER_MOONS, m_max, "at depth %d" % depth, problems)
			if depth == MoonDepth.LIFT_DEPTH:
				var rep_err: String = gs_m.repair_lift(HOST)
				if rep_err != "":
					problems.append("Outer Moons lift repair failed: '%s'." % rep_err)
		if gs_m.report_place(Shuttle.OUTER_MOONS, m_max + 1, HOST) == "" or gs_m.report_place(Shuttle.OUTER_MOONS, 99, HOST) == "":
			problems.append("Outer Moons report_place succeeded past max_depth.")
		_check_depth_bound(gs_m, Shuttle.OUTER_MOONS, m_max, "after over-max attempts", problems)
		gs_m.free()

		return "\n".join(problems)
	)
