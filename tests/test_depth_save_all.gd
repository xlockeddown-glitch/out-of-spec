extends RefCounted
## Save round-trip at every zone's maximum depth (slice 177).
## Iterates ZoneData.ids() + ZoneDepth.max_depth_of() so new depth zones are
## picked up automatically, and also covers Phobos/Deimos depth-1 decks.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 424242

const ROVER_ZONES: Array[String] = [
	ZoneDepth.ZONE,
	AquiferDepth.ZONE,
	MineDepth.ZONE,
	IceDepth.ZONE,
	VallesDepth.ZONE,
	OlympusDepth.ZONE,
	PolarDepth.ZONE,
]


func _with_clock(body: Callable) -> String:
	var held_days: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var result: String = body.call()
	CoopWalkers.out.clear()
	GameClock.elapsed_days = held_days
	return result


func _fresh_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.local_player_id = HOST
	gs.set_world_seed(SEED)
	gs.credits = 100000
	gs.crystal_ore = 100
	gs.lab_xp = gs.xp_for_level(99)
	return gs


func _depth_zones() -> Array[String]:
	var zones: Array[String] = []
	for id: StringName in ZoneData.ids():
		var zone: String = String(id)
		if ZoneDepth.max_depth_of(zone) > 0:
			zones.append(zone)
	return zones


func _hub_hatch_pos(zone: String) -> Vector3:
	if zone == AquiferDepth.ZONE:
		return AquiferDepth.hatch_position()
	if zone == MineDepth.ZONE:
		return MineDepth.hatch_position()
	if zone == IceDepth.ZONE:
		return IceDepth.hatch_position()
	if zone == VallesDepth.ZONE:
		return VallesDepth.hatch_position()
	if zone == OlympusDepth.ZONE:
		return OlympusDepth.hatch_position()
	if zone == PolarDepth.ZONE:
		return PolarDepth.hatch_position()
	return ZoneDepth.descent_position(0)


func _layout_at(gs: GameStateScript, zone: String, depth: int, day: int) -> Dictionary:
	if zone == AquiferDepth.ZONE:
		return AquiferDepth.layout(gs.world_seed, depth, day, AquiferDepth.drained_today(gs.pools_drained, day), AquiferDepth.shut_today(gs.valves_shut, day))
	if zone == MineDepth.ZONE:
		return MineDepth.layout(gs.world_seed, depth, day, MineDepth.shored_today(gs.rooms_shored, day, depth))
	if zone == IceDepth.ZONE:
		return IceDepth.layout(gs.world_seed, depth, day)
	if zone == VallesDepth.ZONE:
		return VallesDepth.layout(gs.world_seed, depth, day)
	if zone == OlympusDepth.ZONE:
		return OlympusDepth.layout(gs.world_seed, depth, day)
	if zone == PolarDepth.ZONE:
		return PolarDepth.layout(gs.world_seed, depth, day)
	return ZoneDepth.layout(gs.world_seed, zone, depth, day)


func _enter_rover_zone_to_max(gs: GameStateScript, zone: String, max_depth: int, day: int) -> String:
	if zone == MineDepth.ZONE:
		var gate_err: String = gs.open_mine_gate()
		if gate_err != "":
			return "%s: open_mine_gate failed: %s" % [zone, gate_err]
	if zone == AquiferDepth.ZONE:
		gs.pump_owned = true
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, gs._mouth_of(zone))
	var enter_err: String = gs._move_rover(zone, true, HOST)
	if enter_err != "":
		return "%s: _move_rover failed: %s" % [zone, enter_err]
	for d: int in range(1, max_depth + 1):
		var hatch_pos: Vector3 = _hub_hatch_pos(zone) if d == 1 else ZoneDepth.descent_position(d - 1)
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, hatch_pos))
		var step_err: String = gs.change_depth(d, HOST)
		if step_err != "":
			return "%s: change_depth(%d) failed: %s" % [zone, d, step_err]
		# change_depth moves the rover; the player's own place follows by report_place.
		gs._set_place(HOST, zone, d)
		if ZoneDepth.is_lift_depth(d, zone):
			gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(d)))
			var lift_err: String = gs.repair_lift(HOST)
			if lift_err != "":
				return "%s: repair_lift(%d) failed: %s" % [zone, d, lift_err]
	var today: Dictionary = _layout_at(gs, zone, max_depth, day)
	var finds: Array = today.get("finds", [])
	if finds.is_empty():
		return "%s: no finds generated at max depth %d" % [zone, max_depth]
	var find: Dictionary = finds.back()
	gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, TunnelRock.at_in(today["grid"], find["cell"])))
	var take_err: String = gs.take_find(str(find["id"]), day, HOST)
	# An ice core take succeeds with a reply, not "".
	if take_err != "" and not take_err in [GameStateScript.ICE_CORE_TAKEN_REPLY, GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY]:
		return "%s: take_find at depth %d failed: %s" % [zone, max_depth, take_err]
	if zone == AquiferDepth.ZONE:
		gs.pools_drained = ZoneDepth.with_taken(gs.pools_drained, zone, day, AquiferDepth.storage_id(max_depth, AquiferDepth.POOL_IDS[0]))
		gs.valves_shut = ZoneDepth.with_taken(gs.valves_shut, zone, day, AquiferDepth.storage_id(max_depth, AquiferDepth.SEAL_IDS[0]))
		gs.packs_wet[HOST] = day
	elif zone == MineDepth.ZONE:
		gs.mine_props = 2
		gs.rooms_shored = ZoneDepth.with_taken(gs.rooms_shored, zone, day, MineDepth.storage_id(max_depth, MineDepth.ROCKFALL_IDS[0]))
	elif zone == OlympusDepth.ZONE:
		var mark_err: String = gs.place_marker(HOST)
		if mark_err != "":
			return "%s: place_marker at depth %d failed: %s" % [zone, max_depth, mark_err]
	return ""


func _enter_shuttle_zone_to_max(gs: GameStateScript, zone: String, max_depth: int, day: int) -> String:
	gs.shuttle_trips[HOST] = { "moon": zone, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	gs._set_place(HOST, zone, 0)
	var counts: Dictionary = gs.action_counts.get_or_add(HOST, {}) as Dictionary
	var reached: Dictionary = counts.get_or_add(gs.REACHED_PREFIX + zone, { "count": 0, "xp": 0 })
	reached["count"] = int(reached["count"]) + 1
	for d: int in range(1, max_depth + 1):
		var err: String = ""
		if zone == BeltDepth.ZONE:
			err = gs.change_belt_depth(d, HOST)
		elif zone == MoonDepth.ZONE:
			err = gs.report_place(zone, d, HOST)
		else:
			err = "unsupported shuttle depth zone '%s'" % zone
		if err != "":
			return "%s: descend to depth %d failed: %s" % [zone, d, err]
		if (zone == BeltDepth.ZONE and d == BeltHazards.STATION_DEPTH) or (zone == MoonDepth.ZONE and d == MoonDepth.LIFT_DEPTH):
			var lift_err: String = gs.repair_lift(HOST)
			if lift_err != "":
				return "%s: repair_lift(%d) failed: %s" % [zone, d, lift_err]
	var fid: String = ZoneDepth.find_id(0, max_depth)
	if zone == BeltDepth.ZONE:
		var take_err: String = gs.take_belt_find(fid, day, HOST)
		if take_err != "":
			return "%s: take_belt_find at depth %d failed: %s" % [zone, max_depth, take_err]
		# A pass inside today's window; prune_judged drops older passes on save.
		var today_passes: Array[int] = BeltHazards.passes_between(max_depth, float(GameClock.get_day_index() - 1), float(GameClock.get_day_index()))
		if today_passes.is_empty():
			return "%s: no debris pass today at depth %d" % [zone, max_depth]
		gs._debris_judged[HOST] = { max_depth: today_passes[0] }
	elif zone == MoonDepth.ZONE:
		var take_err: String = gs.take_moon_find(fid, day, HOST)
		if take_err != "":
			return "%s: take_moon_find at depth %d failed: %s" % [zone, max_depth, take_err]
	return ""


func _verify_zone_round_trip(zone: String) -> String:
	var max_depth: int = ZoneDepth.max_depth_of(zone)
	var day: int = GameClock.get_day_index()
	var gs: GameStateScript = _fresh_state()
	var setup_err: String = ""
	var is_rover_zone: bool = zone in ROVER_ZONES
	if is_rover_zone:
		setup_err = _enter_rover_zone_to_max(gs, zone, max_depth, day)
	else:
		setup_err = _enter_shuttle_zone_to_max(gs, zone, max_depth, day)
	if setup_err != "":
		gs.free()
		return setup_err

	var saved: Dictionary = gs.farm_to_dict()
	var back: GameStateScript = _fresh_state()
	var problem: String = back.farm_dict_problem(saved)
	if problem != "":
		gs.free()
		back.free()
		return "%s: farm_dict_problem failed at depth %d: %s" % [zone, max_depth, problem]
	back.put_farm(saved)

	var err: String = ""
	if is_rover_zone:
		if back.rover_zone != zone or back.rover_depth != max_depth:
			err = "%s: expected rover at (%s, %d), got (%s, %d)" % [zone, zone, max_depth, back.rover_zone, back.rover_depth]
		elif back.rover_depth < 0 or back.rover_depth > max_depth:
			err = "%s: loaded rover_depth %d is outside 0..%d" % [zone, back.rover_depth, max_depth]
		elif int(back.deepest_depth.get(zone, 0)) != max_depth:
			err = "%s: deepest_depth expected %d, got %s" % [zone, max_depth, str(back.deepest_depth.get(zone, 0))]
		elif back.finds_taken != gs.finds_taken or ZoneDepth.taken_today(back.finds_taken, zone, day).is_empty():
			err = "%s: finds_taken did not round-trip at depth %d" % [zone, max_depth]
		elif back.lifts_repaired != gs.lifts_repaired:
			err = "%s: lifts_repaired did not round-trip" % zone
		elif back.zones_unlocked != gs.zones_unlocked:
			err = "%s: zones_unlocked did not round-trip" % zone
		elif back.action_counts != gs.action_counts:
			err = "%s: action_counts (reached_ records) did not round-trip" % zone
		elif zone == AquiferDepth.ZONE and (back.pools_drained != gs.pools_drained or back.valves_shut != gs.valves_shut or back.packs_wet != gs.packs_wet or back.pump_owned != gs.pump_owned):
			err = "%s: aquifer depth state did not round-trip" % zone
		elif zone == MineDepth.ZONE and (back.rooms_shored != gs.rooms_shored or back.mine_props != gs.mine_props or back.mine_gate_open != gs.mine_gate_open):
			err = "%s: mine depth state did not round-trip" % zone
		elif zone == OlympusDepth.ZONE and back.olympus_markers != gs.olympus_markers:
			err = "%s: olympus_markers did not round-trip" % zone
		elif ZoneExposure.is_place(zone) and back.cold_since != gs.cold_since:
			err = "%s: cold_since did not round-trip" % zone
	else:
		if back.depth_of(HOST) < 0 or back.depth_of(HOST) > max_depth:
			err = "%s: loaded depth_of(HOST) %d is outside 0..%d" % [zone, back.depth_of(HOST), max_depth]
		elif back.shuttle_trips != gs.shuttle_trips:
			err = "%s: shuttle_trips did not round-trip" % zone
		elif back.lifts_repaired != gs.lifts_repaired:
			err = "%s: lifts_repaired did not round-trip" % zone
		elif back.cold_since != gs.cold_since:
			err = "%s: cold_since did not round-trip" % zone
		elif back.action_counts != gs.action_counts:
			err = "%s: action_counts (reached_ records) did not round-trip" % zone
		elif zone == BeltDepth.ZONE and (back.belt_finds_taken != gs.belt_finds_taken or back._debris_judged != gs._debris_judged):
			err = "%s: belt depth state did not round-trip" % zone
		elif zone == MoonDepth.ZONE and (back.moon_finds_taken != gs.moon_finds_taken or back.dose_state != gs.dose_state):
			err = "%s: moon depth state did not round-trip" % zone

	gs.free()
	back.free()
	return err


func test_save_round_trip_at_every_zones_max_depth() -> String:
	return _with_clock(func() -> String:
		var zones: Array[String] = _depth_zones()
		if zones.is_empty():
			return "Zone list from ZoneData + ZoneDepth.max_depth_of is empty."
		for zone: String in zones:
			var err: String = _verify_zone_round_trip(zone)
			if err != "":
				return err
		return ""
	)


func test_save_round_trip_for_phobos_and_deimos_deep_decks() -> String:
	return _with_clock(func() -> String:
		var day: int = GameClock.get_day_index()
		for zone: String in [PhobosDepth.ZONE, DeimosDepth.ZONE]:
			var gs: GameStateScript = _fresh_state()
			gs.shuttle_trips[HOST] = { "moon": zone, "ends_at": GameClock.elapsed_days + 1.0 }
			gs._set_place(HOST, zone, 0)
			var counts: Dictionary = gs.action_counts.get_or_add(HOST, {}) as Dictionary
			counts[gs.REACHED_PREFIX + zone] = { "count": 1, "xp": 0 }
			if zone == PhobosDepth.ZONE:
				var enter_err: String = gs.enter_phobos_deep(HOST)
				if enter_err != "":
					gs.free()
					return "%s: enter_phobos_deep failed: %s" % [zone, enter_err]
				var fid: String = str(PhobosDepth.layout(gs.world_seed, day)["finds"][0]["id"])
				var take_err: String = gs.take_phobos_find(fid, day, HOST)
				if take_err != "":
					gs.free()
					return "%s: take_phobos_find failed: %s" % [zone, take_err]
			else:
				var enter_err: String = gs.enter_deimos_deep(HOST)
				if enter_err != "":
					gs.free()
					return "%s: enter_deimos_deep failed: %s" % [zone, enter_err]
				var crates: Array = DeimosDepth.layout(gs.world_seed, day)["crates"]
				var unlocked_id: String = ""
				for crate: Dictionary in crates:
					if not bool(crate.get("locked", false)):
						unlocked_id = str(crate["id"])
						break
				if unlocked_id == "":
					gs.free()
					return "%s: no unlocked crate at depth %d" % [zone, DeimosDepth.MAX_DEPTH]
				var open_err: String = gs.open_deimos_crate(unlocked_id, day, HOST)
				if open_err != "":
					gs.free()
					return "%s: open_deimos_crate failed: %s" % [zone, open_err]
			var saved: Dictionary = gs.farm_to_dict()
			var back: GameStateScript = _fresh_state()
			var problem: String = back.farm_dict_problem(saved)
			if problem != "":
				gs.free()
				back.free()
				return "%s: farm_dict_problem failed: %s" % [zone, problem]
			back.put_farm(saved)
			var err: String = ""
			if back.depth_of(HOST) < 0 or back.depth_of(HOST) > 1:
				err = "%s: loaded depth_of(HOST) %d is invalid" % [zone, back.depth_of(HOST)]
			elif back.shuttle_trips != gs.shuttle_trips:
				err = "%s: shuttle_trips did not round-trip" % zone
			elif back.action_counts != gs.action_counts:
				err = "%s: action_counts (reached_ records) did not round-trip" % zone
			elif zone == PhobosDepth.ZONE and (back.phobos_finds_taken != gs.phobos_finds_taken or back.phobos_finds_taken_today().is_empty()):
				err = "%s: phobos_finds_taken did not round-trip" % zone
			elif zone == DeimosDepth.ZONE and (back.deimos_crates_opened != gs.deimos_crates_opened or back.deimos_crates_opened_today().is_empty()):
				err = "%s: deimos_crates_opened did not round-trip" % zone
			gs.free()
			back.free()
			if err != "":
				return err
		return ""
	)
