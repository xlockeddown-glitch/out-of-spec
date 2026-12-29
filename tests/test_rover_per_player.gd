extends "res://tests/coop_net.gd"
## Slice 10: a rover per player, from the start (Ryan, 2026-11-28).

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const KEY_A: String = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const KEY_B: String = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const KEY_C: String = "cccccccccccccccccccccccccccccccc"

var _made: Array[Node] = []


func _end(problem: String) -> String:
	for node: Node in _made:
		if is_instance_valid(node):
			node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func _fresh_farm(seed_value: int = 12345) -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs._set_up_farm(seed_value)
	_made.append(gs)
	return gs


func test_new_farm_gives_solo_player_rover_1() -> String:
	var gs: Node = _fresh_farm()
	var rid: String = gs.rover_for("player_1")
	var owner: String = gs.owner_of_rover(gs.ROVER)
	var parked: bool = gs.rover_transforms.has(gs.ROVER)
	var at: Vector3 = gs.parked_rover_transform(gs.ROVER).origin
	if rid != gs.ROVER or owner != "player_1" or gs.rover_owners.get(gs.ROVER) != "player_1":
		return _end("A new farm must give player_1 rover_1, got rid='%s', owner='%s', map=%s" % [rid, owner, gs.rover_owners])
	if not parked or not at.is_equal_approx(gs.ROVER_START_ORIGIN):
		return _end("rover_1 must start parked near the farm start spot, got %s" % at)
	return _end("")


func test_guest_joining_gets_own_rover_and_persists_through_save_load() -> String:
	var gs: Node = _fresh_farm()
	var guest_id: String = gs.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	if guest_id != "player_2":
		return _end("First guest must be player_2, got '%s'" % guest_id)
	var guest_rover: String = gs.rover_for(guest_id)
	if guest_rover != "rover_player_2" or gs.owner_of_rover(guest_rover) != guest_id:
		return _end("Guest must own rover_player_2, got '%s' -> '%s'" % [guest_rover, gs.owner_of_rover(guest_rover)])
	if not gs.rover_transforms.has(guest_rover):
		return _end("Guest's rover must be parked in rover_transforms on first join.")
	var moved := Transform3D(Basis(Vector3.UP, 0.75), Vector3(14.0, 0.05, -9.0))
	gs.park_rover(guest_rover, moved)
	var bytes: PackedByteArray = SaveGame.to_bytes({ "clock": { "elapsed_days": 0.25 }, "farm": gs.farm_to_dict() })
	var unpacked: Dictionary = SaveGame.from_bytes(bytes, "memory")
	if unpacked.has("problem"):
		return _end("Save round-trip failed: %s" % unpacked["problem"])
	var loaded: Node = GameStateScript.new()
	loaded.build_registry()
	_made.append(loaded)
	var problem: String = loaded.farm_from_dict(unpacked["data"]["farm"])
	if problem != "":
		return _end("farm_from_dict failed: %s" % problem)
	if loaded.rover_for(guest_id) != guest_rover or loaded.owner_of_rover(guest_rover) != guest_id:
		return _end("Loaded farm lost guest rover ownership: %s" % [loaded.rover_owners])
	if loaded.parked_rover_transform(guest_rover) != moved:
		return _end("Loaded farm lost guest rover parked spot: %s" % loaded.parked_rover_transform(guest_rover))
	# Rejoining with the same key keeps their rover and parked position.
	var again: String = loaded.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	if again != guest_id or loaded.parked_rover_transform(guest_rover) != moved:
		return _end("Rejoining guest must keep their rover at its saved spot.")
	return _end("")


func test_guest_cannot_drive_another_players_rover() -> String:
	var host: Node = _host()
	var host_farm: Node = host.commands.state
	host_farm.ensure_player_rover("player_1")
	var host_rovers: Node = RoversScript.new()
	host_rovers.start(host, host_farm)
	_made.append(host_rovers)

	var guest: Node = _guest(host)
	var guest_farm: Node = guest.commands.state
	var guest_rover: String = host_farm.rover_for("player_2")
	# Sync the host's rover ownership and parked transforms to the guest's farm copy.
	guest_farm.rover_owners = host_farm.rover_owners.duplicate(true)
	guest_farm.rover_transforms = host_farm.rover_transforms.duplicate(true)
	var guest_rovers: Node = RoversScript.new()
	guest_rovers.start(guest, guest_farm)
	_made.append(guest_rovers)

	host_rovers.tick(Time.get_ticks_msec())
	if not _until(func() -> bool: return guest_rovers._told_driver.has(host_farm.ROVER) and guest_rovers._told_driver.has(guest_rover)):
		return _end("Guest must receive both rovers from the host.")

	# Local check: guest cannot drive rover_1; host cannot drive rover_player_2.
	if guest_rovers.moves_here(host_farm.ROVER, true):
		return _end("Guest must not be allowed to drive rover_1 locally.")
	if host_rovers.moves_here(guest_rover, true):
		return _end("Host must not be allowed to drive the guest's rover locally.")

	# Host-side check: a forged DRIVE packet from player_2 for rover_1 is refused and
	# never disturbs player_1's live lease or rover_1's transform.
	var host_before: Transform3D = host_farm.rover_transforms[host_farm.ROVER]
	host_rovers.moves_here(host_farm.ROVER, true, 1000)
	var forged_pose: Array = [host_before.origin.x + 2.0, host_before.origin.y, host_before.origin.z, 0.0, 2.0, true]
	guest.drive(host_farm.ROVER, forged_pose)
	host_rovers._on_driven("player_2", host_farm.ROVER, forged_pose, 1050)
	if host_farm.rover_transforms[host_farm.ROVER] != host_before:
		return _end("Guest DRIVE packet must not move rover_1.")
	if host_rovers.driver(host_farm.ROVER) != "player_1":
		return _end("Guest DRIVE packet must not clear player_1's lease on rover_1, got '%s'." % host_rovers.driver(host_farm.ROVER))

	# Guest CAN drive their own rover over the real ENet link, and host sees it move.
	if not guest_rovers.moves_here(guest_rover, true):
		return _end("Guest must be allowed to drive their own rover.")
	var guest_start: Vector3 = guest_farm.rover_transforms[guest_rover].origin
	var guest_target := Transform3D(Basis.IDENTITY, guest_start + Vector3(2.0, 0.0, 0.0))
	guest_rovers.moved(guest_rover, guest_target, 3.0, true)
	if not _until(func() -> bool: return host_rovers.driver(guest_rover) == "player_2"):
		return _end("Host must accept guest driving their own rover.")
	if not host_farm.rover_transforms[guest_rover].origin.is_equal_approx(guest_target.origin):
		return _end("Host must park guest's rover at its new spot, got %s" % host_farm.rover_transforms[guest_rover].origin)
	return _end("")


func test_an_empty_player_id_cannot_drive_an_ownerless_rover() -> String:
	var gs: Node = _fresh_farm()
	if gs.owner_of_rover("cart") != "":
		return _end("An unrecognised rover id must have no owner, got '%s'." % gs.owner_of_rover("cart"))
	if gs.can_drive_rover("", "cart"):
		return _end("An empty player id must not drive an ownerless rover.")
	if not gs.can_drive_rover(gs.local_player_id, "cart"):
		return _end("The local player must be able to drive an ownerless rover.")
	if gs.can_drive_rover("someone_else", "cart"):
		return _end("Another player must not drive an ownerless rover.")
	return _end("")


func test_old_save_maps_rover_1_to_host_and_guests_get_theirs_on_join() -> String:
	var gs: Node = _fresh_farm()
	var host_spot := Transform3D(Basis.IDENTITY, Vector3(-4.0, 0.05, 5.0))
	gs.park_rover(gs.ROVER, host_spot)
	var old_data: Dictionary = gs.farm_to_dict()
	# Simulate an old save from before Slice 10: no rover_owners field.
	old_data.erase("rover_owners")
	var migrated: Node = GameStateScript.new()
	migrated.build_registry()
	_made.append(migrated)
	var problem: String = migrated.farm_from_dict(old_data)
	if problem != "":
		return _end("Old save without rover_owners must load cleanly, got: %s" % problem)
	if migrated.rover_owners != { migrated.ROVER: "player_1" }:
		return _end("Old save must map rover_1 to player_1, got %s" % [migrated.rover_owners])
	if migrated.parked_rover_transform(migrated.ROVER) != host_spot:
		return _end("Old save must keep rover_1's parked transform.")
	# A guest joining the migrated farm gets their own rover without disturbing rover_1.
	var guest_id: String = migrated.let_in_guest(KEY_B, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var guest_rover: String = migrated.rover_for(guest_id)
	if guest_rover == migrated.ROVER or not migrated.rover_transforms.has(guest_rover):
		return _end("Guest joining an old save must get their own rover.")
	if migrated.parked_rover_transform(migrated.ROVER) != host_spot:
		return _end("Guest joining must not move host's rover_1.")
	# Validation refuses malformed rover_owners.
	var bad_dup: Dictionary = migrated.farm_to_dict()
	bad_dup["rover_owners"] = { "rover_1": "player_1", "rover_extra": "player_1" }
	if migrated.farm_dict_problem(bad_dup) == "":
		return _end("Duplicate owner in rover_owners must be refused.")
	var bad_tunnel: Dictionary = migrated.farm_to_dict()
	bad_tunnel["rover_owners"] = { migrated.TUNNEL_ROVER: "player_1" }
	if migrated.farm_dict_problem(bad_tunnel) == "":
		return _end("TUNNEL_ROVER in rover_owners must be refused.")
	return _end("")


func test_two_rovers_on_the_farm_do_not_overlap() -> String:
	var gs: Node = _fresh_farm()
	var g2: String = gs.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var g3: String = gs.let_in_guest(KEY_B, {}, ["player_1", g2] as Array[String], ProfileScript.no_record())
	var g4: String = gs.let_in_guest(KEY_C, {}, ["player_1", g2, g3] as Array[String], ProfileScript.no_record())
	var ids: Array[String] = gs.farm_rover_ids()
	if ids.size() != 4:
		return _end("Expected 4 rovers for 4 players, got %s" % [ids])
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: Vector3 = gs.parked_rover_transform(ids[i]).origin
			var b: Vector3 = gs.parked_rover_transform(ids[j]).origin
			var gap: float = Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
			if gap < gs.ROVER_MIN_GAP_M - 0.001:
				return _end("Rovers %s (%s) and %s (%s) overlap (gap %.2f m < %.2f m)" % [ids[i], a, ids[j], b, gap, gs.ROVER_MIN_GAP_M])
	# Even if host parked directly on player_2's preferred slot, a new guest must still spawn clear.
	var blocked: Node = _fresh_farm(999)
	var slot_1 := Vector3(blocked.ROVER_START_ORIGIN.x + blocked.ROVER_SPAWN_OFFSETS[1], blocked.ROVER_START_ORIGIN.y, blocked.ROVER_START_ORIGIN.z)
	blocked.park_rover(blocked.ROVER, Transform3D(Basis.IDENTITY, slot_1))
	var late: String = blocked.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var late_pos: Vector3 = blocked.parked_rover_transform(blocked.rover_for(late)).origin
	var late_gap: float = Vector2(slot_1.x, slot_1.z).distance_to(Vector2(late_pos.x, late_pos.z))
	if late_gap < blocked.ROVER_MIN_GAP_M - 0.001:
		return _end("Guest spawned on top of host parked on slot 1 (gap %.2f m)" % late_gap)
	return _end("")


class SpawnFarm extends "res://scripts/autoload/GameState.gd":
	var cart_checks: Array[Vector2] = []

	func _spawn_hits_cart(xz: Vector2, parked_carts: Array[Transform3D]) -> bool:
		cart_checks.append(xz)
		return super._spawn_hits_cart(xz, parked_carts)


func test_a_guest_tractor_skips_a_space_taken_by_a_cart() -> String:
	var gs := SpawnFarm.new()
	_made.append(gs)
	gs._set_up_farm(12345)
	var slot: Vector3 = gs.ROVER_START_ORIGIN + Vector3.RIGHT * gs.ROVER_SPAWN_OFFSETS[1]
	var taken: Vector3 = gs.ROVER_START_ORIGIN + Vector3.RIGHT * gs.ROVER_SPAWN_OFFSETS[2]
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, taken))
	gs.cart_checks.clear()
	var cart := Transform3D(Basis(Vector3.UP, PI / 4.0), slot)
	gs.carts["player_1"] = { "at": cart, "used": 0.0 }
	var guest: String = gs.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var at: Vector3 = gs.parked_rover_transform(gs.rover_for(guest)).origin
	if GolfCart.flat(at).distance_to(GolfCart.flat(slot)) < gs.ROVER_MIN_GAP_M:
		return _end("The new tractor landed on a parked cart.")
	if GolfCart.flat(slot) not in gs.cart_checks or GolfCart.flat(taken) in gs.cart_checks:
		return _end("Only spaces clear of tractors should be checked for carts.")
	return _end("")


func test_per_player_rover_actions_and_walkers() -> String:
	var host: Node = _host()
	var gs: Node = host.commands.state
	gs.ensure_player_rover("player_1")
	var guest_id: String = gs.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var guest_rover: String = gs.rover_for(guest_id)
	var rovers: Node = RoversScript.new()
	rovers.start(host, gs)
	var walkers: Node = WalkersScript.new()
	walkers.start(host, gs, rovers)
	_made.append_array([walkers, rovers])

	# Park host far away and guest at the farm notice board / cell (10, 0, 10).
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, Vector3(-30.0, 0.05, -30.0)))
	var board_front: Vector3 = NoticeBoard.FARM_POSITION + Vector3(0.0, 0.0, -3.0)
	gs.park_rover(guest_rover, Transform3D(Basis.IDENTITY, board_front))

	# Guest gets out beside their own rover, NOT rover_1.
	if walkers.get_out(guest_id, -28.0, -30.0) == "":
		return _end("Guest must not get out beside host's rover_1.")
	var out_err: String = walkers.get_out(guest_id, board_front.x + 1.5, board_front.z)
	if out_err != "":
		return _end("Guest must get out beside their own rover, got '%s'." % out_err)
	if walkers.get_in(guest_id) != "":
		return _end("Guest must get back into their own rover from nearby.")

	# Guest reads the farm notice board from their own rover while host is far away.
	if gs.read_farm_board("player_1").begins_with("BOARD:"):
		return _end("Host far from the board must not read it.")
	if not gs.read_farm_board(guest_id).begins_with("BOARD:"):
		return _end("Guest parked at the board in their own rover must read it.")

	# Cell reach checks against the asking player's rover.
	var near_guest := Vector3i(floori(board_front.x / Terrain.CELL_M), 0, floori(board_front.z / Terrain.CELL_M))
	var near_host := Vector3i(-15, 0, -15)
	if not host.commands.is_within_reach(&"dig", [near_guest], guest_id):
		return _end("Cell beside guest's rover must be within guest's reach.")
	if host.commands.is_within_reach(&"dig", [near_host], guest_id):
		return _end("Cell beside host's rover must be out of guest's reach.")

	# Survey ore reads from the asking player's rover.
	var host_survey: Dictionary = gs.survey_ore("player_1")
	var guest_survey: Dictionary = gs.survey_ore(guest_id)
	if host_survey.get("refused", false) or guest_survey.get("refused", false):
		return _end("Both players' surveys must succeed.")
	if host_survey.get("found", false) and guest_survey.get("found", false) and host_survey["from"] == guest_survey["from"]:
		return _end("Surveys from rovers in different places must report different origins.")
	return _end("")


func test_farm_scene_spawns_every_known_players_rover_and_gates_pads() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_local: String = GameState.local_player_id
	var saved_guest: bool = FarmCommands.guest
	var problem: String = ""

	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.has_wide_treads = false
	GameState.ensure_player_rover("player_1")
	var guest_id: String = GameState.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var guest_rover_id: String = GameState.rover_for(guest_id)

	var farm: Node = FarmScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(farm)
	var host_node: RoverController = farm.call(&"rover_node_for", "player_1") as RoverController
	var guest_node: RoverController = farm.call(&"rover_node_for", guest_id) as RoverController
	if host_node == null or guest_node == null:
		problem = "MainFarm must show both player_1 and %s rovers." % guest_id
	elif host_node == guest_node or host_node.rover_id != GameState.ROVER or guest_node.rover_id != guest_rover_id:
		problem = "Each player must have their own distinct RoverController node."
	elif not host_node.is_local_rover() or guest_node.is_local_rover():
		problem = "On host screen only rover_1 is the local rover."
	elif guest_node.get_node_or_null("VisualRoot/OwnerTrim") == null:
		problem = "Guest rover should carry a player color trim marker."
	else:
		GameState.has_wide_treads = true
		GameState.upgrades_changed.emit()
		var slot := guest_node.get_node("VisualRoot") as ModelSlot
		if slot.model_path != guest_node.wide_tread_model_path or not (slot.get_node("OwnerTrim") as MeshInstance3D).visible:
			problem = "Wide treads must leave the guest's stripe visible."
		var gap: float = Vector2(host_node.global_position.x, host_node.global_position.z).distance_to(
			Vector2(guest_node.global_position.x, guest_node.global_position.z))
		if gap < GameState.ROVER_MIN_GAP_M - 0.001:
			problem = "Spawned farm rovers overlap in MainFarm (gap %.2f m)." % gap
		# ParkingPad must ignore the non-local rover and respond to the local one.
		var pad: ParkingPad = farm.get(&"_bram_bay") as ParkingPad
		pad._on_body_entered(guest_node)
		if pad.rover_inside:
			problem = "ParkingPad must ignore another player's rover."
		pad._on_body_entered(host_node)
		if not pad.rover_inside:
			problem = "ParkingPad must respond to the local player's rover."
		pad._on_body_exited(guest_node)
		if not pad.rover_inside:
			problem = "Another player's rover leaving a ParkingPad must not clear rover_inside."
		pad._on_body_exited(host_node)

	tree.root.remove_child(farm)
	farm.free()

	# On a guest's screen, %Rover tracks rover_player_2 and rover_1 spawns as a peer.
	if problem == "":
		GameState.local_player_id = guest_id
		FarmCommands.guest = true
		var guest_farm: Node = FarmScene.instantiate()
		tree.root.add_child(guest_farm)
		var local_rover: RoverController = guest_farm.get(&"_rover") as RoverController
		var peer_host: RoverController = guest_farm.call(&"rover_node_for", "player_1") as RoverController
		if local_rover.rover_id != guest_rover_id or not local_rover.is_local_rover():
			problem = "On guest screen %%Rover must track %s, got '%s'." % [guest_rover_id, local_rover.rover_id]
		elif peer_host == null or peer_host.rover_id != GameState.ROVER or peer_host.is_local_rover():
			problem = "On guest screen rover_1 must spawn as a non-local peer rover."
		tree.root.remove_child(guest_farm)
		guest_farm.free()

	FarmCommands.guest = saved_guest
	GameState.local_player_id = saved_local
	SaveGame.restore(held)
	return _end(problem)


func test_protocol_and_save_registration() -> String:
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		return "Expected CoopSession.PROTOCOL == %d, got %d." % [ProtocolPin.EXPECTED, SessionScript.PROTOCOL]
	if SaveGame.VERSION != 1:
		return "SaveGame.VERSION must stay 1 (rover_owners is in SAVED_LATER)."
	if not "rover_owners" in GameStateScript.SAVED_LATER:
		return "rover_owners must be registered in GameState.SAVED_LATER."
	return ""
