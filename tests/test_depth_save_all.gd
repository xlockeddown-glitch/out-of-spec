extends RefCounted
## Save round-trip at every zone's maximum depth (slice 177).
## Iterates ZoneData.ids() + ZoneDepth.max_depth_of() so new depth zones are
## picked up automatically, and also covers Phobos/Deimos depth-1 decks.

const PhobosTests := preload("res://tests/test_phobos_deep.gd")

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
		var place_err: String = gs.report_place(zone, d, HOST)
		if place_err != "":
			return "%s: report_place(%d) failed: %s" % [zone, d, place_err]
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
	var ice_replies: Array[String] = [GameStateScript.ICE_CORE_TAKEN_REPLY, GameStateScript.DEEP_ICE_CORE_TAKEN_REPLY]
	if take_err != "" and not (zone in [IceDepth.ZONE, PolarDepth.ZONE] and take_err in ice_replies):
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
		# A pass that survives prune_judged (the window prune uses, day-1 .. day); search for one.
		var day_index: int = GameClock.get_day_index()
		var kept: Dictionary = {}
		for index: int in range(0, 400):
			var candidate: Dictionary = { HOST: { max_depth: index } }
			var pruned: Dictionary = BeltHazards.prune_judged(candidate, day_index)
			if (pruned.get(HOST, {}) as Dictionary).has(max_depth):
				kept = candidate
				break
		if kept.is_empty():
			return "%s: no debris pass index survives prune_judged at depth %d" % [zone, max_depth]
		gs._debris_judged = kept
	elif zone == MoonDepth.ZONE:
		var take_err: String = gs.take_moon_find(fid, day, HOST)
		if take_err != "":
			return "%s: take_moon_find at depth %d failed: %s" % [zone, max_depth, take_err]
	return ""


## Fields compared across the save, per zone kind. Expected values are snapshotted
## (deep copies) from the live state BEFORE farm_to_dict, so neither side can alias the other.
const COMMON_FIELDS: Array[String] = ["lifts_repaired", "zones_unlocked", "action_counts", "cold_since", "deepest_depth", "rover_transforms"]


func _snapshot_fields(gs: GameStateScript, fields: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	for f: String in fields:
		var v: Variant = gs.get(f)
		out[f] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	return out


func _extra_fields(zone: String) -> Array[String]:
	var extra: Array[String] = []
	if zone in ROVER_ZONES:
		extra.append_array(["rover_zone", "rover_depth", "finds_taken"])
	if zone == AquiferDepth.ZONE:
		extra.append_array(["pools_drained", "valves_shut", "packs_wet", "pump_owned"])
	elif zone == MineDepth.ZONE:
		extra.append_array(["rooms_shored", "mine_props", "mine_gate_open"])
	elif zone == OlympusDepth.ZONE:
		extra.append("olympus_markers")
	elif zone == BeltDepth.ZONE:
		extra.append_array(["belt_finds_taken", "_debris_judged", "shuttle_trips"])
	elif zone == MoonDepth.ZONE:
		extra.append_array(["moon_finds_taken", "dose_state", "shuttle_trips"])
	return extra


func _has_lift_depth(zone: String, max_depth: int) -> bool:
	for d: int in range(1, max_depth + 1):
		if zone == BeltDepth.ZONE and d == BeltHazards.STATION_DEPTH:
			return true
		if zone == MoonDepth.ZONE and d == MoonDepth.LIFT_DEPTH:
			return true
		if zone in ROVER_ZONES and ZoneDepth.is_lift_depth(d, zone):
			return true
	return false


## A field name that GameState does not have (renamed or misspelt), or "".
func _missing_field(gs: GameStateScript, fields: Array[String]) -> String:
	for f: String in fields:
		if not f in gs:
			return f
	return ""


func _is_empty_value(v: Variant) -> bool:
	return (v is Dictionary and (v as Dictionary).is_empty()) or (v is Array and (v as Array).is_empty())


## Fields that must be non-empty AND different from a fresh state before the save, or the
## comparison proves nothing. Returns a problem text, or "".
func _setup_problem(gs: GameStateScript, zone: String, max_depth: int, expected: Dictionary) -> String:
	var must: Array[String] = ["action_counts"]
	if zone in ROVER_ZONES:
		must.append_array(["finds_taken", "deepest_depth", "rover_transforms", "zones_unlocked"])
	if _has_lift_depth(zone, max_depth):
		must.append("lifts_repaired")
	if zone == BeltDepth.ZONE:
		must.append_array(["belt_finds_taken", "_debris_judged", "shuttle_trips"])
	elif zone == MoonDepth.ZONE:
		must.append_array(["moon_finds_taken", "shuttle_trips"])
	elif zone == AquiferDepth.ZONE:
		must.append_array(["pools_drained", "valves_shut", "packs_wet", "pump_owned"])
	elif zone == MineDepth.ZONE:
		must.append_array(["rooms_shored", "mine_props", "mine_gate_open"])
	elif zone == OlympusDepth.ZONE:
		must.append("olympus_markers")
	return _unset_field(gs, must, expected)


func _unset_field(gs: GameStateScript, must: Array[String], expected: Dictionary) -> String:
	var missing: String = _missing_field(gs, must)
	if missing != "":
		return "no such field '%s' on GameState" % missing
	var fresh: GameStateScript = _fresh_state()
	var out: String = ""
	for f: String in must:
		if _is_empty_value(gs.get(f)):
			out = "'%s' is empty before saving, so its round trip proves nothing" % f
		elif expected.has(f) and expected[f] == fresh.get(f):
			out = "'%s' equals a fresh state's value before saving, so its round trip proves nothing" % f
		if out != "":
			break
	fresh.free()
	return out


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
	var err: String = _check_round_trip(gs, zone, max_depth, day)
	gs.free()
	return err


func _check_round_trip(gs: GameStateScript, zone: String, max_depth: int, day: int) -> String:
	# Pre-save: the player is exactly where the test claims, and the compared state is not empty.
	if gs.place_of(HOST) != zone or gs.depth_of(HOST) != max_depth:
		return "%s: before saving, player is at (%s, %d), expected (%s, %d)" % [zone, gs.place_of(HOST), gs.depth_of(HOST), zone, max_depth]
	if zone in ROVER_ZONES and (gs.rover_zone != zone or gs.rover_depth != max_depth):
		return "%s: before saving, rover is at (%s, %d)" % [zone, gs.rover_zone, gs.rover_depth]
	var fields: Array[String] = COMMON_FIELDS.duplicate()
	fields.append_array(_extra_fields(zone))
	var missing: String = _missing_field(gs, fields)
	if missing != "":
		return "%s: no such field '%s' on GameState" % [zone, missing]
	var expected: Dictionary = _snapshot_fields(gs, fields)
	var debris_index: int = -1
	if zone == BeltDepth.ZONE:
		expected["_debris_judged"] = BeltHazards.prune_judged(expected["_debris_judged"], day)
		var inner: Dictionary = (expected["_debris_judged"] as Dictionary).get(HOST, {}) as Dictionary
		if not inner.has(max_depth):
			return "%s: the debris pass at depth %d would be pruned on save" % [zone, max_depth]
		debris_index = int(inner[max_depth])
	var setup_problem: String = _setup_problem(gs, zone, max_depth, expected)
	if setup_problem != "":
		return "%s: %s" % [zone, setup_problem]
	# Save through the same serialization SaveGame uses (var_to_bytes, no JSON).
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _fresh_state()
	var problem: String = back.farm_dict_problem(saved)
	if problem != "":
		back.free()
		return "%s: farm_dict_problem failed at depth %d: %s" % [zone, max_depth, problem]
	back.put_farm(saved)
	var err: String = ""
	# The player's place is not saved by design: load puts everyone back at the farm, depth 0.
	if back.place_of(HOST) != ZonePresence.DEFAULT_PLACE or back.depth_of(HOST) != 0:
		err = "%s: loaded player at (%s, %d), expected the farm hub" % [zone, back.place_of(HOST), back.depth_of(HOST)]
	elif zone in ROVER_ZONES and int(back.deepest_depth.get(zone, 0)) != max_depth:
		err = "%s: deepest_depth expected %d, got %s" % [zone, max_depth, str(back.deepest_depth.get(zone, 0))]
	elif ZoneDepth.taken_today(back.finds_taken, zone, day).is_empty() and zone in ROVER_ZONES:
		err = "%s: no find taken today after load" % zone
	elif zone == BeltDepth.ZONE and int(((back._debris_judged.get(HOST, {}) as Dictionary).get(max_depth, -2))) != debris_index:
		err = "%s: debris pass index %d at depth %d did not survive the load" % [zone, debris_index, max_depth]
	else:
		for f: String in fields:
			if back.get(f) != expected[f]:
				err = "%s: '%s' did not round-trip" % [zone, f]
				break
	back.free()
	return err


func test_save_round_trip_at_every_zones_max_depth() -> String:
	return _with_clock(func() -> String:
		var zones: Array[String] = _depth_zones()
		if zones.is_empty():
			return "Zone list from ZoneData + ZoneDepth.max_depth_of is empty."
		for must: String in ROVER_ZONES + [BeltDepth.ZONE, MoonDepth.ZONE]:
			if not must in zones:
				return "Zone '%s' is missing from the discovered depth zones." % must
		for zone: String in zones:
			var err: String = _verify_zone_round_trip(zone)
			if err != "":
				return err
		return ""
	)


func _find_usable_moon_day(seed_val: int, start_day: int, max_days: int = 30) -> int:
	for offset: int in range(0, max_days):
		var d: int = start_day + offset
		var phobos_finds: Array = PhobosDepth.layout(seed_val, d).get("finds", [])
		if phobos_finds.is_empty():
			continue
		var crates: Array = DeimosDepth.layout(seed_val, d).get("crates", [])
		for crate: Dictionary in crates:
			if not bool(crate.get("locked", false)):
				return d
	return -1


func test_save_round_trip_for_phobos_and_deimos_deep_decks() -> String:
	return _with_clock(func() -> String:
		var day: int = _find_usable_moon_day(SEED, GameClock.get_day_index())
		if day < 0:
			return "Precondition: no day in 30-day window has both Phobos finds and an unlocked Deimos crate for seed %d." % SEED
		GameClock.elapsed_days = float(day - 1) + 0.25
		if GameClock.get_day_index() != day:
			return "Setup: the clock must land on day %d, got %d." % [day, GameClock.get_day_index()]
		for zone: String in [PhobosDepth.ZONE, DeimosDepth.ZONE]:
			var gs: GameStateScript = _fresh_state()
			var got_seed: int = gs.world_seed
			if got_seed != SEED:
				gs.free()
				return "Setup: the state's world seed %d must be the day search's seed %d." % [got_seed, SEED]
			gs.shuttle_trips[HOST] = { "moon": zone, "ends_at": GameClock.elapsed_days + 1.0 }
			gs._set_place(HOST, zone, 0)
			var counts: Dictionary = gs.action_counts.get_or_add(HOST, {}) as Dictionary
			counts[gs.REACHED_PREFIX + zone] = { "count": 1, "xp": 0 }
			if zone == PhobosDepth.ZONE:
				var enter_err: String = gs.enter_phobos_deep(HOST)
				if enter_err != "":
					gs.free()
					return "%s: enter_phobos_deep failed: %s" % [zone, enter_err]
				var phobos_finds: Array = PhobosDepth.layout(gs.world_seed, day).get("finds", [])
				if phobos_finds.is_empty():
					gs.free()
					return "%s: no finds on day %d" % [zone, day]
				var fid: String = str(phobos_finds[0]["id"])
				var take_err: String = PhobosTests.take_at_case(gs, fid, day, HOST)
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
					return "%s: no unlocked crate on day %d" % [zone, day]
				var open_err: String = gs.open_deimos_crate(unlocked_id, day, HOST)
				if open_err != "":
					gs.free()
					return "%s: open_deimos_crate failed: %s" % [zone, open_err]
			# Pre-save checks come before the save, so a setup failure is reported as one.
			var deck_flags: Dictionary = gs._on_phobos_deck if zone == PhobosDepth.ZONE else gs._on_deimos_deck
			var fields: Array[String] = COMMON_FIELDS.duplicate()
			fields.append_array(["shuttle_trips", "phobos_finds_taken", "deimos_crates_opened"])
			var pre_err: String = ""
			var missing: String = _missing_field(gs, fields)
			var must: Array[String] = ["shuttle_trips", "action_counts", "phobos_finds_taken" if zone == PhobosDepth.ZONE else "deimos_crates_opened"]
			var expected: Dictionary = {}
			if missing != "":
				pre_err = "%s: no such field '%s' on GameState" % [zone, missing]
			else:
				expected = _snapshot_fields(gs, fields)
			if pre_err == "" and (gs.place_of(HOST) != zone or gs.depth_of(HOST) != 0):
				pre_err = "%s: before saving, player is at (%s, %d)" % [zone, gs.place_of(HOST), gs.depth_of(HOST)]
			if pre_err == "" and not bool(deck_flags.get(HOST, false)):
				pre_err = "%s: before saving, the player is not on the deep deck (deck presence flag unset)" % zone
			if pre_err == "":
				var unset: String = _unset_field(gs, must, expected)
				if unset != "":
					pre_err = "%s: %s" % [zone, unset]
			if pre_err != "":
				gs.free()
				return pre_err
			var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
			if saved.has("_on_phobos_deck") or saved.has("_on_deimos_deck"):
				gs.free()
				return "%s: transient deck presence flag leaked into farm_to_dict()" % zone
			var back: GameStateScript = _fresh_state()
			var problem: String = back.farm_dict_problem(saved)
			if problem != "":
				gs.free()
				back.free()
				return "%s: farm_dict_problem failed: %s" % [zone, problem]
			back.put_farm(saved)
			var err: String = ""
			if back.place_of(HOST) != ZonePresence.DEFAULT_PLACE or back.depth_of(HOST) != 0:
				err = "%s: loaded player at (%s, %d), expected the farm hub" % [zone, back.place_of(HOST), back.depth_of(HOST)]
			elif not back._on_phobos_deck.is_empty() or not back._on_deimos_deck.is_empty():
				err = "%s: deck presence flag was not empty after load" % zone
			else:
				for f: String in fields:
					if back.get(f) != expected[f]:
						err = "%s: '%s' did not round-trip" % [zone, f]
						break
			gs.free()
			back.free()
			if err != "":
				return err
		return ""
	)


func test_depth_save_schema() -> String:
	return _with_clock(func() -> String:
		var gs: GameStateScript = _fresh_state()
		var base: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var err: String = ""
		if gs.farm_dict_problem(base) != "":
			err = "Setup: the unmodified base dict must pass farm_dict_problem (positive control): %s" % gs.farm_dict_problem(base)
		for must_key: String in ["deepest_depth", "lifts_repaired", "finds_taken", "belt_finds_taken",
				"moon_finds_taken", "phobos_finds_taken", "deimos_crates_opened", "_debris_judged",
				"shuttle_trips", "rover_zone", "rover_depth"]:
			if not base.has(must_key):
				err = "farm_to_dict() is missing depth save key '%s'." % must_key
				break
		if err == "":
			for transient_key: String in ["_on_phobos_deck", "_on_deimos_deck", "player_places", "rover_in_tunnels"]:
				if not transient_key in gs:
					err = "Setup: '%s' must be a real GameState field, or the absence check is vacuous." % transient_key
					break
				if base.has(transient_key):
					err = "farm_to_dict() must not serialize transient key '%s'." % transient_key
					break
		if err == "":
			var max_depth: int = ZoneDepth.max_depth_of(ZoneDepth.ZONE)
			# [label, patch, expected problem]: each case must be refused for its own key.
			var bad_cases: Array[Array] = [
				["rover_depth above max", { "rover_zone": ZoneDepth.ZONE, "rover_depth": max_depth + 1 }, "'rover_depth' is out of range."],
				["rover_depth on farm", { "rover_zone": "", "rover_depth": 1 }, "'rover_depth' is out of range."],
				["deepest_depth above max", { "deepest_depth": { ZoneDepth.ZONE: max_depth + 1 } },
						ZoneDepth.deepest_problem({ ZoneDepth.ZONE: max_depth + 1 })],
				["lifts_repaired at depth 0", { "lifts_repaired": { ZoneDepth.ZONE: [0] } },
						ZoneDepth.lifts_problem({ ZoneDepth.ZONE: [0] })],
				["phobos_finds_taken bad id", { "phobos_finds_taken": { "day": 1, "ids": ["bad_id"] } },
						"'phobos_finds_taken' holds a find id that is not valid or is repeated."],
				["deimos_crates_opened bad id", { "deimos_crates_opened": { "day": 1, "ids": ["bad_id"] } },
						"'deimos_crates_opened' holds a crate id that is not valid or is repeated."],
			]
			for case: Array in bad_cases:
				var corrupted: Dictionary = base.duplicate(true)
				var patch: Dictionary = case[1]
				for k: Variant in patch:
					corrupted[k] = patch[k]
				var got: String = gs.farm_dict_problem(corrupted)
				if str(case[2]) == "":
					err = "Setup: schema case '%s' has no expected problem text." % str(case[0])
					break
				if got != str(case[2]):
					err = "Schema case '%s' must be refused for its own key: expected '%s', got '%s'." % [str(case[0]), str(case[2]), got]
					break
		if err == "":
			# Positive control: the same patches with a valid id are accepted.
			var good_cases: Array[Array] = [
				["phobos_finds_taken", PhobosDepth.find_id(0)],
				["deimos_crates_opened", DeimosDepth.crate_id(0)],
			]
			for case: Array in good_cases:
				var patched: Dictionary = base.duplicate(true)
				patched[case[0]] = { "day": 1, "ids": [case[1]] }
				var got: String = gs.farm_dict_problem(patched)
				if got != "":
					err = "Control: '%s' with valid id '%s' must be accepted, got '%s'." % [case[0], case[1], got]
					break
		gs.free()
		return err
	)
