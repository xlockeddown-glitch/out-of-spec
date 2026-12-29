extends "res://tests/coop_net.gd"
## Host-acknowledged guest airlock arrivals (Slice 8): guests ask the host via
## `use_airlock` before fading; the host records them in transit at once so
## the rover stays reserved while recall waits for a successful arrival;
## refusals and timeouts leave the guest put with a phone line; in-transit clears
## on arrival report, player_left, farm_loaded, and day change.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const ZONE: String = "lava_tubes"
const HOME: Vector3 = Vector3(3.0, 0.0, 3.0)

signal _mock_reply(answer: Variant)


class _NoBeds:
	extends RefCounted
	var put_to_bed: Array[String] = []

	func recall_to_bed(player_id: String) -> void:
		put_to_bed.append(player_id)

	func get_up(player_id: String) -> void:
		put_to_bed.erase(player_id)


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, HOME)
	gs.zones_unlocked.append(ZONE)
	return gs


func _at(hour: float, body: Callable) -> void:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, hour)
	body.call()
	GameClock.elapsed_days = held


func _guest_id(host: Node) -> String:
	for who: Variant in host.players:
		if who != host.commands.state.local_player_id:
			return str(who)
	return ""


# --- Registration, protocol, and NOT_SAVED -----------------------------------

func test_protocol_command_and_not_saved() -> String:
	var problems: Array[String] = []
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		problems.append("Expected CoopSession.PROTOCOL == %d, got %d." % [ProtocolPin.EXPECTED, SessionScript.PROTOCOL])
	if not &"use_airlock" in FarmCommands.ACTIONS:
		problems.append("use_airlock must be registered in FarmCommands.ACTIONS.")
	if not "_in_transit" in GameStateScript.NOT_SAVED:
		problems.append("_in_transit must be listed in GameState.NOT_SAVED.")
	var gs: GameStateScript = _state()
	var door: Vector2 = gs.dome_door_spot()
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y))
	gs.use_airlock(ZonePresence.DOME, gs.local_player_id)
	var saved: Dictionary = gs.farm_to_dict()
	if saved.has("_in_transit"):
		problems.append("_in_transit must not be written into the farm save.")
	gs.free()
	return "\n".join(problems)


# --- Race 1: lent farm rover & 02:00 recall ----------------------------------

func test_race1_lent_rover_recall_counts_in_transit_guest_and_does_not_strand() -> String:
	var problems: Array[String] = []
	# Part A: rescuing the host while a guest is in transit into the lent rover's
	# zone must NOT bring the farm rover home and strand the guest.
	var gs: GameStateScript = _state()
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD)
	_at(12.0, func() -> void: gs.move_rover(true, gs.local_player_id))
	gs.player_places[gs.local_player_id] = [ZONE, 0]
	gs.player_places["player_2"] = [ZonePresence.DOME, 0]
	var ack: Array[String] = []
	_at(1.9, func() -> void: ack.append(gs.use_airlock(ZONE, "player_2")))
	if ack[0] != "" or gs.in_transit_of("player_2") != [ZONE, 0]:
		problems.append("Guest airlock before 02:00 must be accepted and recorded in transit: %s / %s" % [ack, gs.in_transit_of("player_2")])
	gs.rescue_from_tunnels(gs.local_player_id)
	if not gs.rover_lent or gs.rover_zone != ZONE:
		problems.append("Rescuing the host must keep the lent rover while a guest is in transit to it.")
	gs.free()

	# Part B: the guest is rescued only after confirming arrival, even at a parked clock.
	var full: GameStateScript = _state()
	full.credits = 500
	full.rover_transforms[full.ROVER] = Transform3D(Basis.IDENTITY, full.TUNNEL_PAD)
	_at(12.0, func() -> void: full.move_rover(true, full.local_player_id))
	full.player_places[full.local_player_id] = [ZONE, 0]
	full.player_places["player_2"] = [ZonePresence.DOME, 0]
	_at(1.95, func() -> void: full.use_airlock(ZONE, "player_2"))
	var beds: _NoBeds = _NoBeds.new()
	full.recall_beds = beds
	full.recall_in_tunnels = func() -> bool: return true
	var told: Array = []
	full.recall_told = func(pid: String, step: String) -> void: told.append([pid, step])
	_at(2.0, func() -> void: full._tick_recall())
	if beds.put_to_bed != ["player_1"] or not told.is_empty() or not full.rover_lent:
		problems.append("The host alone should be rescued while the guest is in transit.")
	var held := CoopSession.players.duplicate()
	CoopSession.players.assign(["player_1", "player_2"])
	_at(2.0, func() -> void: full.report_place(ZONE, 0, "player_2"))
	CoopSession.players.assign(held)
	if beds.put_to_bed != ["player_1", "player_2"]:
		problems.append("02:00 recall must rescue host and in-transit guest: %s" % [beds.put_to_bed])
	if told != [["player_2", TunnelRecall.RESCUE]]:
		problems.append("In-transit guest must be told RESCUE: %s" % [told])
	if not full.in_transit_of("player_2").is_empty():
		problems.append("Rescuing an in-transit guest must clear their in-transit entry.")
	if full.rover_lent or full.rover_zone != "":
		problems.append("Once both are rescued, the lent rover comes home.")
	full.free()

	# Part C: a guest who already got ack to airlock OUT to the dome is NOT rescued at 02:00.
	var leaving: GameStateScript = _state()
	leaving.credits = 500
	leaving.rover_transforms[leaving.ROVER] = Transform3D(Basis.IDENTITY, leaving.TUNNEL_PAD)
	_at(12.0, func() -> void: leaving.move_rover(true, "player_2"))
	leaving.player_places["player_2"] = [ZONE, 0]
	_at(1.95, func() -> void: leaving.use_airlock(ZonePresence.DOME, "player_2"))
	var leave_beds: _NoBeds = _NoBeds.new()
	leaving.recall_beds = leave_beds
	leaving.recall_in_tunnels = func() -> bool: return false
	var leave_told: Array = []
	leaving.recall_told = func(pid: String, step: String) -> void: leave_told.append([pid, step])
	_at(2.0, func() -> void: leaving._tick_recall())
	if not leave_beds.put_to_bed.is_empty() or not leave_told.is_empty() or leaving.credits != 500:
		problems.append("A guest in transit to the dome must not be recalled: beds %s, told %s, credits %d" % [leave_beds.put_to_bed, leave_told, leaving.credits])
	leaving.free()
	return "\n".join(problems)


# --- Race 2: field rover & leave_zone ----------------------------------------

func test_race2_field_rover_leave_zone_keeps_rover_while_other_guest_in_transit() -> String:
	var problems: Array[String] = []
	# Order 1: guest A airlocks back to the zone, then guest B presses E on the exit pad.
	var gs: GameStateScript = _state()
	gs.player_places["player_2"] = [ZonePresence.DOME, 0]
	gs.player_places["player_3"] = [ZonePresence.DOME, 0]
	_at(12.0, func() -> void: gs.fast_travel(ZONE, "player_3"))
	_walk_to_exit(gs, "player_3")
	var ack: Array[String] = []
	_at(12.0, func() -> void: ack.append(gs.use_airlock(ZONE, "player_2")))
	var left: String = gs.leave_zone("player_3")
	if ack[0] != "" or left != "":
		problems.append("Expected both airlock ack and leave_zone to succeed: '%s', '%s'" % [ack[0], left])
	if gs.rover_zone != ZONE or not gs.rover_transforms.has(gs.TUNNEL_ROVER):
		problems.append("Field rover must NOT be released while guest A is in transit into the zone.")
	if gs.place_of("player_3") != ZonePresence.FARM:
		problems.append("Guest B should still walk out to the farm.")
	gs.free()

	# Order 2: guest B leaves first (releasing the field rover), then guest A's
	# airlock request arrives -> host refuses because the rover is gone.
	var rev: GameStateScript = _state()
	rev.player_places["player_2"] = [ZonePresence.DOME, 0]
	rev.player_places["player_3"] = [ZonePresence.DOME, 0]
	_at(12.0, func() -> void: rev.fast_travel(ZONE, "player_3"))
	_walk_to_exit(rev, "player_3")
	if rev.leave_zone("player_3") != "":
		problems.append("The last one in the zone should walk out.")
	var refused: Array[String] = []
	_at(12.0, func() -> void: refused.append(rev.use_airlock(ZONE, "player_2")))
	if refused[0] == "" or not rev.in_transit_of("player_2").is_empty():
		problems.append("Airlock into a zone whose field rover was released must be refused: '%s'" % refused[0])
	rev.free()
	CoopWalkers.forget()
	return "\n".join(problems)


## A console trip to the tubes is on foot, so its walker leaves from the exit.
func _walk_to_exit(gs: GameStateScript, who: String) -> void:
	var held := CoopSession.players.duplicate()
	CoopSession.players.assign([gs.local_player_id, who])
	_at(12.0, func() -> void: gs.report_place(ZONE, 0, who))
	CoopSession.players.assign(held)
	CoopWalkers._put_in_zone(who, ZONE, 0, [gs.TUNNEL_EXIT.x, 0.0, gs.TUNNEL_EXIT.z, 0.0, 0.0])


# --- Race 3: depth 1 & console RE_PARK ---------------------------------------

func test_race3_depth1_console_joins_instead_of_reparking_in_transit_guest() -> String:
	var session: Node = _session()
	var gs: GameStateScript = session.commands.state
	gs.zones_unlocked.append(ZONE)
	var rovers: Node = RoversScript.new()
	rovers.start(session, gs)
	gs.rover_zone = ZONE
	gs.rover_depth = 1
	var deep_pose: Transform3D = Transform3D(Basis.IDENTITY, ZoneDepth.start_transform().origin)
	gs.rover_transforms[gs.TUNNEL_ROVER] = deep_pose
	rovers._poses[gs.TUNNEL_ROVER] = [[deep_pose.origin.x, deep_pose.origin.y, deep_pose.origin.z, 0.0, 0.0, true, gs.rover_epoch], 0]
	gs.player_places["player_1"] = [ZonePresence.DOME, 0]
	gs.player_places["player_2"] = [ZonePresence.DOME, 0]
	var epoch_before: int = gs.rover_epoch
	var problems: Array[String] = []
	var ack: Array[String] = []
	var ft: Array[String] = []
	_at(12.0, func() -> void:
		ack.append(gs.use_airlock(ZONE, "player_2"))
		ft.append(gs.fast_travel(ZONE, "player_1")))
	if ack[0] != "" or ft[0] != "":
		problems.append("Both airlock and fast_travel must succeed: '%s', '%s'" % [ack[0], ft[0]])
	if gs.in_transit_of("player_2") != [ZONE, 1]:
		problems.append("In-transit depth must match rover_depth 1: %s" % [gs.in_transit_of("player_2")])
	if gs.rover_depth != 1 or gs.rover_epoch != epoch_before:
		problems.append("Console arrival must JOIN (not RE_PARK) while a guest is in transit to depth 1: depth %d, epoch %d vs %d" % [gs.rover_depth, gs.rover_epoch, epoch_before])
	if rovers.told_pose(gs.TUNNEL_ROVER) == null:
		problems.append("Told pose must not be cleared when RE_PARK does not occur.")
	rovers.free()
	return _finish("\n".join(problems))


# --- Refusals, gating, timeout, and solo/host sync path ----------------------

func test_airlock_refusals_change_nothing() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var bad_cases: Array = []
	_at(12.0, func() -> void:
		bad_cases.append(["unknown", gs.use_airlock("atlantis", "player_2")])
		bad_cases.append(["moon", gs.use_airlock(Shuttle.PHOBOS, "player_2")])
		bad_cases.append(["no_rover", gs.use_airlock(ZONE, "player_2")])
		gs.rover_zone = AquiferDepth.ZONE
		bad_cases.append(["wrong_zone", gs.use_airlock(ZONE, "player_2")])
		gs.rover_zone = ZONE
		gs.shuttle_trips["player_2"] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0 }
		gs.player_places["player_2"] = [Shuttle.PHOBOS, 0]
		bad_cases.append(["from_moon", gs.use_airlock(ZonePresence.FARM, "player_2")])
		gs.shuttle_trips.erase("player_2")
		gs.player_places["player_2"] = [ZonePresence.DOME, 0])
	_at(3.0, func() -> void:
		bad_cases.append(["closed", gs.use_airlock(ZONE, "player_2")]))
	for row: Array in bad_cases:
		if str(row[1]) == "":
			problems.append("Case '%s' must be refused." % row[0])
	if not gs.in_transit_of("player_2").is_empty():
		problems.append("Refused airlock requests must leave _in_transit empty: %s" % [gs.in_transit_of("player_2")])
	gs.free()
	return "\n".join(problems)


func test_guest_airlock_waits_for_ack_handles_refusal_and_times_out() -> String:
	var held_guest: bool = FarmCommands.guest
	var held_remote: Callable = FarmCommands.remote
	var held_hook: Callable = SceneSwitcher.swap_hook
	var held_fake: String = SceneSwitcher.fake_scene_path
	var held_timeout: float = SceneSwitcher.airlock_timeout_s
	var held_pending: bool = SceneSwitcher._airlock_pending
	var held_busy: bool = SceneSwitcher._busy

	var problems: Array[String] = []
	var swaps: Array[String] = []
	var phone: Array[String] = []
	var on_phone: Callable = func(text: String) -> void: phone.append(text)
	GameState.phone_message.connect(on_phone)

	SceneSwitcher._busy = false
	SceneSwitcher._airlock_pending = false
	SceneSwitcher.fake_scene_path = SceneSwitcher.DOME_SCENE
	SceneSwitcher.swap_hook = func(path: String) -> void: swaps.append(path)
	FarmCommands.guest = true

	# 1. Guest waits for ack before swapping, then swaps once accepted.
	var asked: Array = []
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments])
		return await _mock_reply
	SceneSwitcher.airlock_timeout_s = 2.0
	SceneSwitcher.airlock_to(SceneSwitcher.FARM_SCENE)
	if not SceneSwitcher.is_airlock_pending() or not SceneSwitcher.trip_holds_dome(SceneSwitcher.DOME_SCENE):
		problems.append("Airlock must be pending and hold the dome while waiting for the host.")
	if not swaps.is_empty():
		problems.append("Guest must not swap before the host replies.")
	if asked != [[&"use_airlock", [ZonePresence.FARM]]]:
		problems.append("Unexpected command sent: %s" % [asked])
	_mock_reply.emit("")
	if swaps != [SceneSwitcher.FARM_SCENE] or SceneSwitcher.is_airlock_pending():
		problems.append("Guest must swap once acknowledged and clear pending: swaps %s, pending %s" % [swaps, SceneSwitcher.is_airlock_pending()])

	# 2. Refusal leaves guest where they were with a phone line.
	swaps.clear()
	phone.clear()
	SceneSwitcher.airlock_to(SceneSwitcher.TUNNELS_SCENE)
	_mock_reply.emit(GameState.AIRLOCK_NO_ROVER)
	if not swaps.is_empty() or SceneSwitcher.is_airlock_pending():
		problems.append("Refused airlock must not swap and must clear pending.")
	if phone.size() != 1 or not phone[0].contains(GameState.AIRLOCK_NO_ROVER):
		problems.append("Refused airlock must post a phone line: %s" % [phone])

	# 3. Timeout leaves guest where they were with a phone line and unblocks FarmCommands.
	swaps.clear()
	phone.clear()
	SceneSwitcher.airlock_timeout_s = 0.05
	SceneSwitcher.airlock_to(SceneSwitcher.FARM_SCENE)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.create_timer(0.15).timeout
	if not swaps.is_empty() or SceneSwitcher.is_airlock_pending():
		problems.append("Timed-out airlock must not swap and must clear pending.")
	if phone.size() != 1 or not phone[0].contains(ZonePresence.NO_ANSWER):
		problems.append("Timed-out airlock must post a phone line: %s" % [phone])
	if FarmCommands._waiting:
		problems.append("Timeout must cancel FarmCommands._waiting so the guest is not locked out.")

	# Resolve the old hanging coroutine cleanly before restoring state.
	_mock_reply.emit(null)
	GameState.phone_message.disconnect(on_phone)
	FarmCommands.cancel_wait()
	FarmCommands.guest = held_guest
	FarmCommands.remote = held_remote
	SceneSwitcher.swap_hook = held_hook
	SceneSwitcher.fake_scene_path = held_fake
	SceneSwitcher.airlock_timeout_s = held_timeout
	SceneSwitcher._airlock_pending = held_pending
	SceneSwitcher._busy = held_busy
	return "\n".join(problems)


class TestLoad extends "res://scripts/autoload/SceneSwitcher.gd":
	var result: Error = ERR_CANT_OPEN

	func _change_scene(_path: String) -> Error:
		return result


func test_failed_load_restores_the_old_place_without_an_arrival() -> String:
	var held := [FarmCommands.guest, FarmCommands.remote, GameState.player_places.duplicate(true), GameState._in_transit.duplicate(true),
			ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone, ZonePresence._acknowledged, ZonePresence._latest]
	var me := GameState.local_player_id
	var switcher := TestLoad.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(switcher)
	switcher.fake_scene_path = SceneSwitcher.DOME_SCENE
	var arrivals: Array[String] = []
	var failed: Array[bool] = []
	var finished: Array[bool] = []
	var reports: Array = []
	var host := _state()
	var guest_id := "player_2"
	host.credits = 500
	host.rover_zone = ZONE
	host.player_places[guest_id] = [ZonePresence.DOME, 0]
	host.recall_beds = _NoBeds.new()
	host.recall_in_tunnels = func() -> bool: return false
	host.recall_told = func(_id: String, _step: String) -> void: pass
	_at(1.95, func() -> void: host.use_airlock(ZONE, guest_id))
	var problems: Array[String] = []
	if host.in_transit_of(guest_id) != [ZONE, 0]:
		problems.append("The host did not acknowledge the guest before recall.")
	_at(2.0, func() -> void: host._tick_recall())
	var scenes := preload("res://scripts/autoload/CoopScenes.gd").new()
	scenes.switcher = switcher
	var checked: Array[String] = []
	scenes.scene_at = func() -> String:
		checked.append(switcher.fake_scene_path)
		return switcher.fake_scene_path
	switcher.scene_swapped.connect(func(path: String) -> void: arrivals.append(path))
	switcher.swap_finished.connect(func() -> void: finished.append(true))
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		if action != &"report_place":
			return "Unexpected request."
		reports.append(args)
		var players := CoopSession.players.duplicate()
		CoopSession.players.assign([host.local_player_id, guest_id])
		var clock := GameClock.elapsed_days
		GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.1)
		FarmCommands.guest = false
		var answer := host.report_place(args[0], args[1], guest_id)
		FarmCommands.guest = true
		GameClock.elapsed_days = clock
		CoopSession.players.assign(players)
		return answer
	for guest: bool in [false, true]:
		FarmCommands.guest = guest
		ZonePresence.reset_reports()
		GameState.player_places[me] = [ZonePresence.DOME, 0]
		GameState._in_transit[me] = [ZONE, 0]
		ZoneDepth.set_local(0, {}, MineDepth.ZONE)
		switcher.outside = SceneSwitcher.MINE_SCENE
		switcher.swap_to(SceneSwitcher.TUNNELS_SCENE, func() -> void: failed.append(true))
		scenes._on_recalled(TunnelRecall.RESCUE)
		if not checked.is_empty() or not finished.is_empty():
			problems.append("Recall did not wait for the fade.")
		await switcher.swap_finished
		if checked != [SceneSwitcher.DOME_SCENE] or finished != [true] or switcher.is_busy():
			problems.append("The recall waiter did not finish at the source.")
		checked.clear()
		finished.clear()
		if switcher.is_busy() or switcher.outside != SceneSwitcher.MINE_SCENE or ZoneDepth.local_zone != MineDepth.ZONE:
			problems.append("The failed swap changed the airlock exit or left the fade busy.")
		if not guest and (GameState.place_of(me) != ZonePresence.DOME or not GameState.in_transit_of(me).is_empty()):
			problems.append("The host was left in the tunnels or in transit.")
	if reports != [[ZonePresence.DOME, 0]] or host.place_of(guest_id) != ZonePresence.DOME or not host.in_transit_of(guest_id).is_empty():
		problems.append("A failed load should only confirm the source: %s" % [reports])
	if host.credits != 500 or host.action_count(host.REACHED_PREFIX + ZONE, guest_id) != 0 or not host._guest_rescued_day.is_empty():
		problems.append("The failed guest arrival charged a rescue or earned visit credit.")
	if not arrivals.is_empty() or failed.size() != 2:
		problems.append("Each failed load should call back once without announcing arrival.")
	var order: Array[String] = []
	switcher.result = OK
	switcher.scene_swapped.connect(func(_path: String) -> void: order.append("arrival"))
	switcher.swap_finished.connect(func() -> void: order.append("finished"))
	await switcher.swap_to(SceneSwitcher.DOME_SCENE)
	if order != ["arrival", "finished"]:
		problems.append("Queued swaps woke before the arrival listeners: %s" % [order])
	scenes.free()
	host.free()
	switcher.free()
	FarmCommands.guest = held[0]
	FarmCommands.remote = held[1]
	GameState.player_places = held[2]
	GameState._in_transit = held[3]
	ZoneDepth.set_local(held[4], held[5], held[6])
	ZonePresence._acknowledged = held[7]
	ZonePresence._latest = held[8]
	return "\n".join(problems)


func test_solo_and_host_ack_synchronously() -> String:
	var held_guest: bool = FarmCommands.guest
	var held_hook: Callable = SceneSwitcher.swap_hook
	var held_fake: String = SceneSwitcher.fake_scene_path
	var held_transit: Dictionary = GameState._in_transit.duplicate(true)
	var held_busy: bool = SceneSwitcher._busy
	var held_pending: bool = SceneSwitcher._airlock_pending

	FarmCommands.guest = false
	SceneSwitcher._busy = false
	SceneSwitcher._airlock_pending = false
	SceneSwitcher.fake_scene_path = SceneSwitcher.FARM_SCENE
	var swaps: Array[String] = []
	SceneSwitcher.swap_hook = func(path: String) -> void: swaps.append(path)
	var held_rover_t: Variant = GameState.rover_transforms.get(GameState.ROVER)
	var door: Vector2 = GameState.dome_door_spot()
	GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y))
	SceneSwitcher.airlock_to(SceneSwitcher.DOME_SCENE)

	var problems: Array[String] = []
	if swaps != [SceneSwitcher.DOME_SCENE]:
		problems.append("Solo/host airlock must commit synchronously: swaps %s" % [swaps])
	if SceneSwitcher.is_airlock_pending():
		problems.append("Solo/host airlock must not stay pending.")
	if GameState.in_transit_of(GameState.local_player_id) != [ZonePresence.DOME, 0]:
		problems.append("Host must record itself in transit synchronously: %s" % [GameState.in_transit_of(GameState.local_player_id)])

	GameState._in_transit = held_transit
	if held_rover_t != null:
		GameState.rover_transforms[GameState.ROVER] = held_rover_t
	SceneSwitcher.swap_hook = held_hook
	SceneSwitcher.fake_scene_path = held_fake
	SceneSwitcher._busy = held_busy
	SceneSwitcher._airlock_pending = held_pending
	FarmCommands.guest = held_guest
	return "\n".join(problems)


# --- Cleanup of _in_transit --------------------------------------------------

func test_in_transit_clears_on_report_player_left_load_and_day_change() -> String:
	var problems: Array[String] = []

	# 1. Cleared on arrival report (report_place).
	var gs: GameStateScript = _state()
	gs.rover_zone = ZONE
	gs.rover_transforms[gs.TUNNEL_ROVER] = gs.TUNNEL_START
	_at(12.0, func() -> void: gs.use_airlock(ZONE, gs.local_player_id))
	if gs.in_transit_of(gs.local_player_id) != [ZONE, 0]:
		problems.append("Expected in-transit before report_place.")
	var reported: String = gs.report_place(ZONE, 0, gs.local_player_id)
	if reported != "" or not gs.in_transit_of(gs.local_player_id).is_empty() or gs.place_of(gs.local_player_id) != ZONE:
		problems.append("report_place must clear in-transit and record place: '%s', transit %s" % [reported, gs.in_transit_of(gs.local_player_id)])

	# 2. Cleared on player_left (forget_place), and brings rover home if last on trip.
	gs.player_places.clear()
	gs._trip_players.clear()
	_at(12.0, func() -> void: gs.use_airlock(ZONE, "player_2"))
	gs.forget_place("player_2")
	if not gs.in_transit_of("player_2").is_empty():
		problems.append("forget_place (player_left) must clear in-transit.")
	if gs.rover_zone != "":
		problems.append("Dropping while the sole in-transit player to a zone must bring/release the rover.")

	# 3. Cleared on farm_loaded (farm_from_dict).
	var door: Vector2 = gs.dome_door_spot()
	gs.rover_transforms[gs.rover_for("player_2")] = Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y))
	gs.use_airlock(ZonePresence.DOME, "player_2")
	var loaded: String = gs.farm_from_dict(gs.farm_to_dict())
	if loaded != "" or not gs._in_transit.is_empty():
		problems.append("farm_from_dict (farm_loaded) must clear in-transit: '%s', %s" % [loaded, gs._in_transit])

	# 4. Cleared on day change (_on_day_started).
	gs.use_airlock(ZonePresence.DOME, "player_2")
	gs._on_day_started(2)
	if not gs._in_transit.is_empty():
		problems.append("Day change (_on_day_started) must clear in-transit: %s" % [gs._in_transit])

	gs.free()
	return "\n".join(problems)


# --- Real ENet loopback ------------------------------------------------------

func test_loopback_coop_airlock_ack_and_disconnect_cleanup() -> String:
	var host: Node = _host()
	var gs: GameStateScript = host.commands.state
	gs.set_world_seed(424242)
	gs.zones_unlocked.append(ZONE)
	gs.local_player_id = "player_1"
	host.player_left.connect(gs.forget_place)
	var guest: Node = _guest(host)
	var gid: String = _guest_id(host)

	# Host has a field rover live at depth 1 in lava_tubes.
	gs.rover_zone = ZONE
	gs.rover_depth = 1
	gs.rover_transforms[gs.TUNNEL_ROVER] = ZoneDepth.start_transform()
	gs.player_places[gid] = [ZonePresence.DOME, 0]

	var held_clock: float = GameClock.elapsed_days
	var held_players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	CoopSession.players.assign(host.players)

	var problems: Array[String] = []
	var reply: Array = []
	var send_airlock: Callable = func() -> void:
		reply.append(await guest.commands.request(&"use_airlock", [ZONE]))
	send_airlock.call()
	if not _until(func() -> bool: return not reply.is_empty()):
		problems.append("Host did not answer guest's use_airlock over loopback.")
	elif reply[0] != "":
		problems.append("Guest's use_airlock was refused: %s" % [reply[0]])
	if gs.in_transit_of(gid) != [ZONE, 1]:
		problems.append("Host did not record guest in transit at depth 1: %s" % [gs.in_transit_of(gid)])

	# Arrival report clears in-transit over the wire.
	var rep_reply: Array = []
	var send_report: Callable = func() -> void:
		rep_reply.append(await guest.commands.request(&"report_place", [ZONE, 1]))
	send_report.call()
	if not _until(func() -> bool: return not rep_reply.is_empty()):
		problems.append("Host did not answer guest's report_place over loopback.")
	elif rep_reply[0] != "":
		problems.append("Guest's report_place was refused: %s" % [rep_reply[0]])
	if not gs.in_transit_of(gid).is_empty() or gs.place_of(gid) != ZONE:
		problems.append("Arrival report must clear in-transit: transit %s, place %s" % [gs.in_transit_of(gid), gs.place_of(gid)])

	# Now guest drops while solely in transit to the zone: player_left cleans up and releases field rover.
	gs.player_places[gid] = [ZonePresence.DOME, 0]
	gs._trip_players.clear()
	reply.clear()
	send_airlock.call()
	_until(func() -> bool: return not reply.is_empty())
	guest.leave()
	_until(func() -> bool: return host.players.size() == 1)
	if not gs.in_transit_of(gid).is_empty():
		problems.append("player_left must clear in-transit over loopback.")
	if gs.rover_zone != "":
		problems.append("Dropping while in transit as the sole occupant must release the field rover.")

	CoopSession.players.assign(held_players)
	GameClock.elapsed_days = held_clock
	return _finish("\n".join(problems))


func test_a_guest_cannot_report_the_dome_from_across_the_farm() -> String:
	var gs: GameStateScript = _state()
	var door: Vector2 = gs.dome_door_spot()
	gs.ensure_player_rover("player_2")
	var rover: String = gs.rover_for("player_2")
	gs.park_rover(rover, Transform3D(Basis.IDENTITY, Vector3(door.x + 60.0, 0.0, door.y)))
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([gs.local_player_id, "player_2"])
	var problems: Array[String] = []
	if gs.report_place(ZonePresence.DOME, 0, "player_2") == "" or gs.place_of("player_2") != ZonePresence.FARM:
		problems.append("A report from far off put the guest in the dome.")
	gs.park_rover(rover, Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y)))
	var at_door: String = gs.report_place(ZonePresence.DOME, 0, "player_2")
	if at_door != "" or gs.place_of("player_2") != ZonePresence.DOME:
		problems.append("At the door the report should be taken: '%s'." % at_door)
	CoopSession.players.assign(held)
	gs.free()
	return "\n".join(problems)


## The host may have taken a request whose answer is late: the guest says where they still are.
func test_a_timed_out_airlock_reports_the_old_place_again() -> String:
	var held := [FarmCommands.guest, FarmCommands.remote, SceneSwitcher.swap_hook, SceneSwitcher.fake_scene_path,
			SceneSwitcher.airlock_timeout_s, SceneSwitcher._airlock_pending, SceneSwitcher._busy]
	var asked: Array = []
	SceneSwitcher._busy = false
	SceneSwitcher._airlock_pending = false
	SceneSwitcher.fake_scene_path = SceneSwitcher.DOME_SCENE
	SceneSwitcher.swap_hook = func(_path: String) -> void: pass
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments.duplicate()])
		return await _mock_reply
	ZonePresence.reset_reports()
	ZonePresence._acknowledged = [ZonePresence.DOME, 0]
	SceneSwitcher.airlock_timeout_s = 0.05
	SceneSwitcher.airlock_to(SceneSwitcher.FARM_SCENE)
	await (Engine.get_main_loop() as SceneTree).create_timer(0.15).timeout
	var problem: String = ""
	if not [&"report_place", [ZonePresence.DOME, 0]] in asked:
		problem = "The host must hear the old place again: %s" % [asked]
	_mock_reply.emit("")
	ZonePresence.reset_reports()
	FarmCommands.cancel_wait()
	FarmCommands.guest = held[0]
	FarmCommands.remote = held[1]
	SceneSwitcher.swap_hook = held[2]
	SceneSwitcher.fake_scene_path = held[3]
	SceneSwitcher.airlock_timeout_s = held[4]
	SceneSwitcher._airlock_pending = held[5]
	SceneSwitcher._busy = held[6]
	return problem


func test_a_dome_trip_let_in_at_the_door_survives_the_dawn() -> String:
	var gs: GameStateScript = _state()
	var door: Vector2 = gs.dome_door_spot()
	var far := Transform3D(Basis.IDENTITY, Vector3(door.x + 60.0, 0.0, door.y))
	gs.ensure_player_rover("player_2")
	var rover: String = gs.rover_for("player_2")
	gs.park_rover(rover, Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y)))
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([gs.local_player_id, "player_2"])
	var problems: Array[String] = []
	var let_in: String = gs.use_airlock(ZonePresence.DOME, "player_2")
	gs._on_day_started(2)
	gs.park_rover(rover, far)
	var landed: String = gs.report_place(ZonePresence.DOME, 0, "player_2")
	if let_in != "" or landed != "" or gs.place_of("player_2") != ZonePresence.DOME:
		problems.append("The door let them in before dawn: '%s', then '%s'." % [let_in, landed])
	# The pass is spent with the report.
	gs.report_place(ZonePresence.FARM, 0, "player_2")
	gs.park_rover(rover, far)
	if gs.report_place(ZonePresence.DOME, 0, "player_2") == "":
		problems.append("A used pass let them in again from far off.")
	CoopSession.players.assign(held)
	gs.free()
	return "\n".join(problems)


func test_a_guest_at_the_dome_door_has_room_for_lag() -> String:
	var gs: GameStateScript = _state()
	var door: Vector2 = gs.dome_door_spot()
	gs.ensure_player_rover("player_2")
	var rover: String = gs.rover_for("player_2")
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([gs.local_player_id, "player_2"])
	var problems: Array[String] = []
	gs.park_rover(rover, Transform3D(Basis.IDENTITY, Vector3(door.x + 10.0, 0.0, door.y)))
	var near: String = gs.use_airlock(ZonePresence.DOME, "player_2")
	gs.cancel_transit("player_2")
	gs.park_rover(rover, Transform3D(Basis.IDENTITY, Vector3(door.x + 13.0, 0.0, door.y)))
	var far: String = gs.use_airlock(ZonePresence.DOME, "player_2")
	if near != "" or far == "":
		problems.append("10 m should pass and 13 m should not: '%s', '%s'." % [near, far])
	CoopSession.players.assign(held)
	gs.free()
	return "\n".join(problems)


## The guest hears the host's line, goes back to the farm once, and is not counted as inside.
func test_a_refused_dome_report_sends_the_guest_back_out() -> String:
	var held := [FarmCommands.guest, FarmCommands.remote, SceneSwitcher.swap_hook, SceneSwitcher._busy]
	var asked: Array = []
	var swaps: Array[String] = []
	var said: Array[String] = []
	var hear := func(line: String) -> void: said.append(line)
	SceneSwitcher._busy = false
	SceneSwitcher.swap_hook = func(path: String) -> void: swaps.append(path)
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, arguments: Array) -> Variant:
		asked.append(arguments.duplicate())
		return "Too far." if arguments[0] == ZonePresence.DOME else ""
	GameState.phone_message.connect(hear)
	ZonePresence.reset_reports()
	await ZonePresence.report_scene(SceneSwitcher.DOME_SCENE, Engine.get_main_loop() as SceneTree, 0, 0.0)
	var problem: String = ""
	if asked != [[ZonePresence.DOME, 0]] or swaps != [SceneSwitcher.FARM_SCENE] or said != ["AIRLOCK: Too far."] \
			or not ZonePresence._acknowledged.is_empty():
		problem = "Asked %s, swapped %s, said %s, holds %s." % [asked, swaps, said, ZonePresence._acknowledged]
	GameState.phone_message.disconnect(hear)
	ZonePresence.reset_reports()
	FarmCommands.guest = held[0]
	FarmCommands.remote = held[1]
	SceneSwitcher.swap_hook = held[2]
	SceneSwitcher._busy = held[3]
	return problem
