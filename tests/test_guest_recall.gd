extends "res://tests/coop_net.gd"
## Slice 9 — 02:00 recall for guests across all rover zones, depths, in-transit
## arrivals, and late fade-ins after an earlier rescue today. Campers stay exempt
## and moons stay out of scope (the shuttle has its own rules).

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")
const ScenesScript: GDScript = preload("res://scripts/autoload/CoopScenes.gd")
const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const GUEST_B: String = "player_3"
const HOME: Vector3 = Vector3(3.0, 0.0, 3.0)


class _NoBeds:
	extends RefCounted
	var in_bed: Array[String] = []
	var put_to_bed: Array[String] = []
	var got_up: Array[String] = []

	func recall_to_bed(player_id: String) -> void:
		put_to_bed.append(player_id)
		if not player_id in in_bed:
			in_bed.append(player_id)

	func go_to_bed(player_id: String) -> String:
		if not player_id in in_bed:
			in_bed.append(player_id)
		return ""

	func get_up(player_id: String) -> void:
		got_up.append(player_id)
		in_bed.erase(player_id)


class _Session:
	extends Node
	signal player_joined(player_id: String)
	signal player_left(player_id: String)
	signal recalled(step: String)


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, HOME)
	gs.zones_unlocked.assign([
		ZoneDepth.ZONE,
		AquiferDepth.ZONE,
		MineDepth.ZONE,
		IceDepth.ZONE,
		VallesDepth.ZONE,
		OlympusDepth.ZONE,
	])
	gs.mine_gate_open = true
	return gs


func _at_day(day: int, hour: float, body: Callable) -> void:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(day, hour)
	body.call()
	GameClock.elapsed_days = held


func _at(hour: float, body: Callable) -> void:
	_at_day(1, hour, body)


func _count(told: Array, player_id: String, step: String) -> int:
	return told.filter(func(entry: Array) -> bool: return entry[0] == player_id and entry[1] == step).size()


func _guest_id(host: Node) -> String:
	for who: Variant in host.players:
		if who != host.commands.state.local_player_id:
			return str(who)
	return ""


# --- Late fade-in after rescue today -----------------------------------------

func test_late_fade_in_after_rescue_is_evicted_without_double_billing_even_with_rover_home() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 500
	gs.crystal_ore = 9
	gs._ore_at_entry = 0
	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	var told: Array = []
	gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

	# Guest enters Ice Caves via airlock just before 02:00 and is rescued at 02:00.
	gs.rover_zone = IceDepth.ZONE
	gs.rover_lent = true
	gs.rover_depth = 1
	gs.rover_transforms[gs.TUNNEL_ROVER] = ZoneDepth.start_transform()
	gs.player_places[GUEST] = [ZonePresence.DOME, 0]
	_at(1.95, func() -> void: gs.use_airlock(IceDepth.ZONE, GUEST))
	var held_first: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	_at(1.97, func() -> void: gs.report_place(IceDepth.ZONE, 1, GUEST))  # only an arrived guest is carried out
	CoopSession.players.assign(held_first)
	_at(2.0, func() -> void: gs._tick_recall())

	var problems: Array[String] = []
	if gs.credits != 450 or gs.crystal_ore != 6 or gs.rover_zone != "":
		problems.append("First 02:00 rescue should bill 50 CR / 3 ore and bring rover home: %d CR, %d ore, zone '%s'" % [gs.credits, gs.crystal_ore, gs.rover_zone])
	if gs._rescue_notes.size() != 1 or _count(told, GUEST, TunnelRecall.RESCUE) != 1:
		problems.append("Expected 1 rescue note and 1 RESCUE message: notes %d, told %s" % [gs._rescue_notes.size(), told])

	beds.got_up.clear()  # arriving before the rescue got them up
	# Guest's fade-in completes at 02:05 and reports arriving in Ice Caves depth 1,
	# AFTER the rescue already brought the rover home.
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	var reported: Array[String] = []
	_at(2.08, func() -> void: reported.append(gs.report_place(IceDepth.ZONE, 1, GUEST)))
	CoopSession.players.assign(held_players)

	if reported[0] != "":
		problems.append("Late report_place should be accepted: %s" % reported[0])
	if gs.place_of(GUEST) != ZonePresence.FARM or gs.depth_of(GUEST) != 0:
		problems.append("Late-arriving guest must not be left in the zone: at %s depth %d" % [gs.place_of(GUEST), gs.depth_of(GUEST)])
	if not GUEST in beds.in_bed or GUEST in beds.got_up:
		problems.append("Late-arriving guest must stay in bed (not woken): in_bed %s, got_up %s" % [beds.in_bed, beds.got_up])
	if _count(told, GUEST, TunnelRecall.RESCUE) != 2:
		problems.append("Host must tell the late-arriving guest RESCUE again so their screen swaps to farm: %s" % [told])
	if gs.credits != 450 or gs.crystal_ore != 6 or gs._rescue_notes.size() != 1:
		problems.append("Late fade-in after today's rescue must not double-bill: %d CR, %d ore, %d notes" % [gs.credits, gs.crystal_ore, gs._rescue_notes.size()])
	if gs.cold_since.has(GUEST) or gs._cold_kept.has(GUEST):
		problems.append("Late eviction must clear cold/exposure state.")
	gs.free()
	return "\n".join(problems)


func test_late_fade_in_with_camper_keeping_rover_evicts_only_late_guest_and_keeps_camper_exempt() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 500
	gs.camps_open.append(ZoneDepth.ZONE)
	gs.camp_supplies = 2
	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	var told: Array = []
	gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

	# Guest B camps in Lava Tubes hub; Guest A is awake in Lava Tubes.
	gs.rover_zone = ZoneDepth.ZONE
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Camp.position(ZoneDepth.ZONE))
	gs.player_places[GUEST] = [ZoneDepth.ZONE, 0]
	gs.player_places[GUEST_B] = [ZoneDepth.ZONE, 0]
	gs._trip_players[GUEST] = true
	gs._trip_players[GUEST_B] = true
	var camp_err: String = gs.go_to_bed(GUEST_B)
	_at(2.0, func() -> void: gs._tick_recall())

	var problems: Array[String] = []
	if camp_err != "" or not gs.is_camping(GUEST_B):
		problems.append("Guest B must be camping: '%s'" % camp_err)
	if gs.rover_zone != ZoneDepth.ZONE or gs.place_of(GUEST_B) != ZoneDepth.ZONE:
		problems.append("Camper must stay in zone with rover: zone '%s', camper at %s" % [gs.rover_zone, gs.place_of(GUEST_B)])
	if gs.credits != 450 or gs.place_of(GUEST) != ZonePresence.FARM:
		problems.append("Awake guest A must be rescued at 02:00: %d CR, at %s" % [gs.credits, gs.place_of(GUEST)])

	# Guest A finishes a late fade-in into Lava Tubes while rover is still there for the camper.
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST, GUEST_B])
	_at(2.1, func() -> void: gs.report_place(ZoneDepth.ZONE, 0, GUEST))
	CoopSession.players.assign(held_players)

	if gs.place_of(GUEST) != ZonePresence.FARM or _count(told, GUEST, TunnelRecall.RESCUE) != 2:
		problems.append("Late guest A must be evicted again and told RESCUE: at %s, told %s" % [gs.place_of(GUEST), told])
	if gs.credits != 450:
		problems.append("Guest A must not be double-billed: %d CR" % gs.credits)
	if not gs.is_camping(GUEST_B) or gs.place_of(GUEST_B) != ZoneDepth.ZONE or gs.rover_zone != ZoneDepth.ZONE:
		problems.append("Camper B must stay exempt and keep the rover.")
	if _count(told, GUEST_B, TunnelRecall.WARN) != 0 or _count(told, GUEST_B, TunnelRecall.RESCUE) != 0:
		problems.append("Camper B must never be told WARN or RESCUE: %s" % [told])
	gs.free()
	return "\n".join(problems)


func test_unrescued_guest_reporting_zone_after_host_rescue_brought_rover_home_is_rescued_and_billed() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 500
	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return true
	var told: Array = []
	gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

	# Host alone is rescued at 02:00, bringing the rover home (rover_zone == "").
	gs.rover_zone = ZoneDepth.ZONE
	gs.rover_lent = true
	gs.player_places[HOST] = [ZoneDepth.ZONE, 0]
	gs._trip_players[HOST] = true
	_at(2.0, func() -> void: gs._tick_recall())

	var problems: Array[String] = []
	if gs.rover_zone != "" or gs.credits != 450:
		problems.append("Host rescue should bring rover home and charge 50 CR: zone '%s', %d CR" % [gs.rover_zone, gs.credits])

	# Unrescued guest's late arrival report hits at 02:05 after rover is already home.
	gs.recall_in_tunnels = func() -> bool: return false
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	_at(2.08, func() -> void: gs.report_place(ZoneDepth.ZONE, 0, GUEST))
	CoopSession.players.assign(held_players)

	if gs.place_of(GUEST) != ZonePresence.FARM or not GUEST in beds.in_bed:
		problems.append("Unrescued late guest must be carried to farm and put in bed: at %s, beds %s" % [gs.place_of(GUEST), beds.in_bed])
	if gs.credits != 400 or int(gs._guest_rescued_day.get(GUEST, 0)) != 1:
		problems.append("Unrescued late guest must be billed once (400 CR left) and marked for day 1: %d CR, mark %s" % [gs.credits, gs._guest_rescued_day])
	if _count(told, GUEST, TunnelRecall.RESCUE) != 1:
		problems.append("Unrescued late guest must be told RESCUE: %s" % [told])
	gs.free()
	return "\n".join(problems)


# --- All six rover zones at depths > 0 --------------------------------------

func test_guest_is_warned_and_rescued_from_every_rover_zone_and_depth() -> String:
	var cases: Array = [
		[ZoneDepth.ZONE, 5, GameState.TUNNEL_PAD, false],
		[AquiferDepth.ZONE, 4, GameState.AQUIFER_PAD, false],
		[MineDepth.ZONE, 6, GameState.MINE_PAD, false],
		[IceDepth.ZONE, 1, GameState.ICE_PAD, true],
		[VallesDepth.ZONE, 2, GameState.VALLES_PAD, true],
		[OlympusDepth.ZONE, 2, GameState.OLYMPUS_PAD, true],
	]
	var problems: Array[String] = []
	for entry: Array in cases:
		var zone: String = str(entry[0])
		var depth: int = int(entry[1])
		var pad: Vector3 = entry[2] as Vector3
		var has_exposure: bool = bool(entry[3])

		var gs: GameStateScript = _state()
		gs.credits = 300
		gs.crystal_ore = 9
		gs._ore_at_entry = 3  # 6 gained -> 2 taken on mouth trip
		var beds: _NoBeds = _NoBeds.new()
		gs.recall_beds = beds
		gs.recall_in_tunnels = func() -> bool: return false
		var told: Array = []
		gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

		gs.rover_zone = zone
		gs.rover_lent = true
		gs.rover_depth = depth
		gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(40.0, 0.0, 40.0))
		gs.rover_transforms[gs.TUNNEL_ROVER] = ZoneDepth.start_transform()
		_at(12.0, func() -> void: gs._set_place(GUEST, zone, depth))
		gs._trip_players[GUEST] = true

		_at(0.5, func() -> void:
			gs._tick_recall()
			gs._tick_recall())
		if _count(told, GUEST, TunnelRecall.WARN) != 1:
			problems.append("%s depth %d: expected 1 WARN, got %s" % [zone, depth, told])

		_at(2.0, func() -> void: gs._tick_recall())
		if gs.credits != 250 or gs.crystal_ore != 7:
			problems.append("%s depth %d: expected 250 CR / 7 ore, got %d CR / %d ore" % [zone, depth, gs.credits, gs.crystal_ore])
		if gs.place_of(GUEST) != ZonePresence.FARM or gs.depth_of(GUEST) != 0:
			problems.append("%s depth %d: guest not moved to farm (%s depth %d)" % [zone, depth, gs.place_of(GUEST), gs.depth_of(GUEST)])
		if beds.put_to_bed != [GUEST]:
			problems.append("%s depth %d: guest not put to bed (%s)" % [zone, depth, beds.put_to_bed])
		if _count(told, GUEST, TunnelRecall.RESCUE) != 1:
			problems.append("%s depth %d: expected 1 RESCUE, got %s" % [zone, depth, told])
		if gs.rover_zone != "" or gs.rover_depth != 0 or gs.rover_lent:
			problems.append("%s depth %d: rover not returned home (zone '%s', depth %d, lent %s)" % [zone, depth, gs.rover_zone, gs.rover_depth, gs.rover_lent])
		var home: Vector3 = (gs.rover_transforms[gs.ROVER] as Transform3D).origin
		if home.distance_to(pad) > GameState.TUNNEL_PAD_REACH_M:
			problems.append("%s depth %d: lent rover returned to %s instead of pad %s" % [zone, depth, home, pad])
		if has_exposure and (gs.cold_since.has(GUEST) or gs._cold_kept.has(GUEST)):
			problems.append("%s depth %d: exposure state not cleared on rescue" % [zone, depth])
		gs.free()
	return "\n".join(problems)


# --- In-transit guest at depth > 0 (warn + rescue, and transit out exempt) ---

func test_guest_at_depth_is_warned_and_rescued_only_after_arrival() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 500
	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	var told: Array = []
	gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

	gs.rover_zone = MineDepth.ZONE
	gs.rover_depth = 3
	gs.rover_transforms[gs.TUNNEL_ROVER] = ZoneDepth.start_transform()
	gs.player_places[GUEST] = [ZonePresence.DOME, 0]
	gs.player_places[GUEST_B] = [MineDepth.ZONE, 3]
	_at(23.9, func() -> void:
		gs.use_airlock(MineDepth.ZONE, GUEST)
		gs.use_airlock(ZonePresence.DOME, GUEST_B))

	_at(0.5, func() -> void: gs._tick_recall())
	var problems: Array[String] = []
	if not told.is_empty():
		problems.append("The guest has not arrived for a warning yet.")
	var held := CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST, GUEST_B])
	_at(0.5, func() -> void: gs.report_place(MineDepth.ZONE, 3, GUEST))
	CoopSession.players.assign(held)
	if _count(told, GUEST, TunnelRecall.WARN) != 1 or _count(told, GUEST_B, TunnelRecall.WARN) != 0:
		problems.append("Only the guest who arrived should be warned: %s" % [told])

	_at(2.0, func() -> void: gs._tick_recall())
	if beds.put_to_bed != [GUEST] or gs.credits != 450:
		problems.append("Only the guest who arrived should be rescued and billed: beds %s, %d CR" % [beds.put_to_bed, gs.credits])
	if not gs.in_transit_of(GUEST).is_empty() or gs.place_of(GUEST) != ZonePresence.FARM:
		problems.append("In-transit guest must be cleared and placed on farm: transit %s, place %s" % [gs.in_transit_of(GUEST), gs.place_of(GUEST)])
	if _count(told, GUEST, TunnelRecall.RESCUE) != 1 or _count(told, GUEST_B, TunnelRecall.RESCUE) != 0:
		problems.append("Only the guest who arrived should be told RESCUE: %s" % [told])
	gs.free()
	return "\n".join(problems)


# --- Guest screen across all rover zones, fade wait, and moons out of scope --

func test_guest_screen_handles_recall_in_all_rover_zones_waits_for_fade_and_ignores_moons() -> String:
	var session: _Session = _Session.new()
	var gs: GameStateScript = _state()
	var scenes: Node = ScenesScript.new()
	scenes.start(session, gs)
	var here: Array[String] = [""]
	scenes.scene_at = func() -> String: return here[0]
	var opened: Array[int] = []
	scenes.go_to_farm = func() -> void: opened.append(1)
	var phone: Array[String] = []
	gs.phone_message.connect(func(text: String) -> void: phone.append(text))

	var problems: Array[String] = []
	var rover_scenes: Array[String] = [
		SceneSwitcher.TUNNELS_SCENE,
		SceneSwitcher.AQUIFER_SCENE,
		SceneSwitcher.MINE_SCENE,
		SceneSwitcher.ICE_SCENE,
		SceneSwitcher.VALLES_SCENE,
		SceneSwitcher.OLYMPUS_SCENE,
	]
	for path: String in rover_scenes:
		phone.clear()
		opened.clear()
		here[0] = path
		session.recalled.emit(TunnelRecall.WARN)
		session.recalled.emit(TunnelRecall.RESCUE)
		if phone != [TunnelRecall.text("warn_text")] or opened.size() != 1:
			problems.append("Guest screen in %s must warn and go to farm: phone %d, opened %d" % [path, phone.size(), opened.size()])

	# Moons are out of scope for tunnel recall (shuttle has its own rules).
	for moon_path: String in [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE]:
		phone.clear()
		opened.clear()
		here[0] = moon_path
		session.recalled.emit(TunnelRecall.WARN)
		session.recalled.emit(TunnelRecall.RESCUE)
		if not phone.is_empty() or not opened.is_empty():
			problems.append("Moon scene %s must not react to tunnel RECALL: phone %d, opened %d" % [moon_path, phone.size(), opened.size()])

	# RESCUE arriving while a fade into a zone is in progress waits for swap_finished,
	# then swaps to the farm once the zone loads.
	opened.clear()
	here[0] = SceneSwitcher.DOME_SCENE
	var held_busy: bool = SceneSwitcher._busy
	SceneSwitcher._busy = true
	session.recalled.emit(TunnelRecall.RESCUE)
	var early: int = opened.size()
	here[0] = SceneSwitcher.MINE_SCENE
	SceneSwitcher._busy = false
	SceneSwitcher.swap_finished.emit()
	SceneSwitcher._busy = held_busy
	if early != 0 or opened.size() != 1:
		problems.append("RESCUE during fade into a zone must wait until swap finishes then go to farm (early %d, after %d)" % [early, opened.size()])

	scenes.free()
	session.free()
	gs.free()
	return "\n".join(problems)


func test_moons_are_out_of_scope_for_guest_tunnel_recall() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 500
	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	var told: Array = []
	gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

	gs.rover_zone = ZoneDepth.ZONE  # rover is out in a zone, but guests are on moons
	gs.player_places[GUEST] = [Shuttle.PHOBOS, 0]
	gs.player_places[GUEST_B] = [Shuttle.DEIMOS, 0]
	_at(0.5, func() -> void: gs._tick_recall())
	_at(2.0, func() -> void: gs._tick_recall())

	var problems: Array[String] = []
	if not told.is_empty() or not beds.put_to_bed.is_empty() or gs.credits != 500:
		problems.append("Guests on moons must not be touched by tunnel recall: told %s, beds %s, %d CR" % [told, beds.put_to_bed, gs.credits])
	if gs.place_of(GUEST) != Shuttle.PHOBOS or gs.place_of(GUEST_B) != Shuttle.DEIMOS:
		problems.append("Moon guests must keep their places: %s, %s" % [gs.place_of(GUEST), gs.place_of(GUEST_B)])
	gs.free()
	return "\n".join(problems)


# --- Next day resets recall cleanly ------------------------------------------

func test_guest_rescued_and_late_evicted_on_day_one_is_warned_and_rescued_fresh_on_day_two() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 500
	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	var told: Array = []
	gs.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])

	# Day 1: rescued at 02:00, then late fade-in evicted without double bill.
	gs.rover_zone = ZoneDepth.ZONE
	gs.player_places[GUEST] = [ZoneDepth.ZONE, 0]
	gs._trip_players[GUEST] = true
	_at_day(1, 2.0, func() -> void: gs._tick_recall())
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	_at_day(1, 2.1, func() -> void: gs.report_place(ZoneDepth.ZONE, 0, GUEST))
	CoopSession.players.assign(held_players)

	# Day 2: guest enters Colony Mine depth 2 -> warned at 00:30, rescued + billed at 02:00.
	gs.rover_zone = MineDepth.ZONE
	gs.rover_depth = 2
	gs.player_places[GUEST] = [MineDepth.ZONE, 2]
	gs._trip_players[GUEST] = true
	_at_day(2, 0.5, func() -> void: gs._tick_recall())
	_at_day(2, 2.0, func() -> void: gs._tick_recall())

	var problems: Array[String] = []
	if _count(told, GUEST, TunnelRecall.WARN) != 1:
		problems.append("Day 2 should warn once: %s" % [told])
	if _count(told, GUEST, TunnelRecall.RESCUE) != 3:
		problems.append("Expected 2 RESCUE on day 1 (initial + late eviction) and 1 on day 2: %s" % [told])
	if gs.credits != 400 or int(gs._guest_rescued_day.get(GUEST, 0)) != 2:
		problems.append("Expected 100 CR total across 2 days (400 left) and rescued day 2: %d CR, mark %s" % [gs.credits, gs._guest_rescued_day])
	gs.free()
	return "\n".join(problems)


# --- Stale report_place during closed hours + deferred carry-out race --------

func test_stale_zone_report_followed_by_farm_report_does_not_wake_rescued_guest() -> String:
	var host: Node = _host()
	_guest(host)
	var clock: Node = ClockScript.new()
	var beds: Node = BedsScript.new()
	beds.start(host, clock)
	clock.elapsed_days = TunnelRecall.at_hour(1, 2.0)

	var gs: GameStateScript = _state()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	gs.credits = 500
	gs.rover_zone = ZoneDepth.ZONE
	gs.player_places[GUEST] = [ZoneDepth.ZONE, 0]
	gs._trip_players[GUEST] = true
	_at(2.0, func() -> void: gs._tick_recall())

	# Guest is now in bed on the farm. A stale zone report arrives at 02:01,
	# immediately followed by a farm report: guest must remain in bed throughout.
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, GUEST])
	_at(2.02, func() -> void:
		gs.report_place(ZoneDepth.ZONE, 0, GUEST)
		gs.report_place(ZonePresence.FARM, 0, GUEST))
	CoopSession.players.assign(held_players)

	var problems: Array[String] = []
	if not GUEST in beds.in_bed:
		problems.append("Stale zone report during closed hours must not wake rescued guest: in_bed %s" % [beds.in_bed])
	if gs.credits != 450:
		problems.append("Must not double-bill: %d CR" % gs.credits)
	gs.free()
	beds.free()
	clock.free()
	return _finish("\n".join(problems))


# --- ENet loopback: deep zone recall and late-arrival eviction over wire -----

func test_loopback_deep_zone_recall_and_late_arrival_eviction() -> String:
	var host: Node = _host()
	var gs: GameStateScript = host.commands.state
	gs.set_world_seed(424242)
	gs.credits = 500
	gs.local_player_id = HOST
	gs.zones_unlocked.append(AquiferDepth.ZONE)
	var guest: Node = _guest(host)
	var gid: String = _guest_id(host)

	var beds: _NoBeds = _NoBeds.new()
	gs.recall_beds = beds
	gs.recall_in_tunnels = func() -> bool: return false
	gs.recall_told = func(pid: String, step: String) -> void: host.tell_recall(pid, step)

	var heard: Array[String] = []
	guest.recalled.connect(func(step: String) -> void: heard.append(step))

	var held_clock: float = GameClock.elapsed_days
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign(host.players)

	gs.rover_zone = AquiferDepth.ZONE
	gs.rover_depth = 3
	gs.rover_transforms[gs.TUNNEL_ROVER] = ZoneDepth.start_transform()
	gs.player_places[gid] = [AquiferDepth.ZONE, 3]
	gs._trip_players[gid] = true

	# 00:30 warn, 02:00 rescue over ENet.
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 0.5)
	gs._tick_recall()
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.0)
	gs._tick_recall()
	_until(func() -> bool: return heard.size() >= 2)

	var problems: Array[String] = []
	if heard != [TunnelRecall.WARN, TunnelRecall.RESCUE]:
		problems.append("Guest should hear WARN then RESCUE over wire: %s" % [heard])
	if gs.credits != 450 or gs.rover_zone != "" or gs.place_of(gid) != ZonePresence.FARM:
		problems.append("Host state after rescue wrong: %d CR, zone '%s', place %s" % [gs.credits, gs.rover_zone, gs.place_of(gid)])

	# Guest's late fade-in report arrives over the wire at 02:05 -> host sends RESCUE again without double-billing.
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.08)
	var reply: Array = []
	var send_late: Callable = func() -> void:
		reply.append(await guest.commands.request(&"report_place", [AquiferDepth.ZONE, 3]))
	send_late.call()
	_until(func() -> bool: return not reply.is_empty() and heard.size() >= 3)

	if reply.is_empty() or reply[0] != "":
		problems.append("Late report_place over wire failed: %s" % [reply])
	if heard != [TunnelRecall.WARN, TunnelRecall.RESCUE, TunnelRecall.RESCUE]:
		problems.append("Guest should receive a second RESCUE on late fade-in: %s" % [heard])
	if gs.credits != 450 or gs.place_of(gid) != ZonePresence.FARM or not gid in beds.in_bed:
		problems.append("Late eviction over wire wrong: %d CR, place %s, in_bed %s" % [gs.credits, gs.place_of(gid), beds.in_bed])

	CoopSession.players.assign(held_players)
	GameClock.elapsed_days = held_clock
	return _finish("\n".join(problems))
