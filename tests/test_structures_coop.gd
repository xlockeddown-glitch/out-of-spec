extends RefCounted
## Co-op: a guest's structure command hits the host, and FarmSync mirrors it.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const BuildTests := preload("res://tests/test_structures.gd")
const SEED: int = 424242


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	return gs


func _open(gs: Node, far_from: Vector2i = Structures.NO_ORIGIN, kind: String = "fence", need_pad: bool = false) -> Vector2i:
	for x: int in range(-30, 30, 3):
		for z: int in range(-30, 30, 3):
			var cell := Vector2i(x, z)
			if far_from != Structures.NO_ORIGIN and Vector2(cell - far_from).length() * Terrain.CELL_M <= CommandsScript.CELL_REACH_M:
				continue
			if need_pad and StonePieces.problem(cell, StonePieces.PAD, gs.stone_pieces, [], gs.dug, gs.world_seed) != "":
				continue
			if Structures.problem(cell, kind, 0, gs.structures, gs.stone_pieces, [], gs.dug, gs.world_seed, [], 99) == "":
				return cell
	return Structures.NO_ORIGIN


func _park(gs: Node, player: String, cell: Vector2i) -> void:
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	gs.rover_transforms[gs.rover_for(player)] = Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.y))


func test_a_guest_places_and_takes_down_through_the_host() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var cell: Vector2i = _open(gs)
	var problems: PackedStringArray = []
	if cell == Structures.NO_ORIGIN:
		gs.free()
		commands.free()
		return "No open cell."
	gs.stone = 6
	if commands.execute("player_2", &"place_structure", [Vector3i(cell.x, 0, cell.y), "fence", 0]) != "" or gs.stone != 4:
		problems.append("A guest's fence must be built from the farm's stone.")
	if commands.execute("player_2", &"place_structure", [Vector3i(cell.x, 0, cell.y), "fence", "no"]) == "":
		problems.append("A bad rotation type must be refused before the farm.")
	if commands.execute("player_2", &"remove_structure", [Vector3i(cell.x, 0, cell.y), Vector3i(cell.x, 0, cell.y), "fence"]) != "" or gs.stone != 5 or not gs.structures.is_empty():
		problems.append("A guest must take it down for half the stone.")
	gs.free()
	commands.free()
	return "\n".join(problems)


func test_take_down_refuses_a_replacement_even_on_the_same_cell() -> String:
	var commands: Node = CommandsScript.new()
	var gs := _make()
	commands.state = gs
	var farm := BuildTests.BuildMoveFarm.new()
	var cell := farm._build_cell()
	var at := Vector3i(cell.x, 0, cell.y)
	var saved := GameState.structures.duplicate(true)
	var was_guest := FarmCommands.guest
	var remote := FarmCommands.remote
	var press: Array = []
	GameState.structures.clear()
	GameState.structures[cell] = { "kind": "shed", "rot": 0 }
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		if action == &"remove_structure":
			press.append_array(args)
		return ""
	await farm._build_remove_or_repair(InputEventAction.new())
	FarmCommands.remote = remote
	FarmCommands.guest = was_guest
	GameState.structures = saved
	farm.free()
	var problems: PackedStringArray = []
	for replacement: String in ["fence", "shed"]:
		gs.structures.clear()
		var origin := cell if replacement == "fence" else cell + Vector2i.LEFT
		gs.structures[origin] = { "kind": replacement, "rot": 0 }
		var before: Dictionary = gs.structures.duplicate(true)
		var stone: int = gs.stone
		var money: int = gs.credits
		var why: String = commands.execute("player_2", &"remove_structure", press)
		if why != "The building changed. Try again." or gs.structures != before or gs.stone != stone or gs.credits != money:
			problems.append("A late take-down must leave the new %s and the wallet alone." % replacement)
	if commands.execute("player_2", &"remove_structure", [at + Vector3i.UP, at, "fence"]) != "Nothing is built here.":
		problems.append("A cell above the shed must be empty even with a stale take-down.")
	if commands.execute("player_2", &"remove_structure", [at, at + Vector3i.LEFT, "shed"]) != "" or not gs.structures.is_empty():
		problems.append("A fresh take-down at the edge of the shed should work.")
	gs.free()
	commands.free()
	return "\n".join(problems)


func test_a_lost_carry_closes_build_mode_before_place_can_buy_a_fence() -> String:
	var farm := BuildTests.BuildMoveFarm.new()
	farm._structures_view = StructuresView.new()
	farm._hud = BuildTests.BuildHUD.new()
	var saved := GameState.structures.duplicate(true)
	var source := Vector2i(-10, -10)
	var sent: Array[StringName] = []
	var was_guest := FarmCommands.guest
	var remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> String:
		sent.append(action)
		return ""
	var closed := true
	for replacement: String in ["gone", "shed", "fence", "identical", "upgraded"]:
		for preview_first: bool in [true, false]:
			FarmCommands.guest = replacement not in ["identical", "upgraded"]
			GameState.structures.clear()
			GameState.structures[source] = { "kind": "fence", "rot": 0, "day_built": 1 }
			farm._build_on = true
			farm.target_cell = source
			await farm._build_place()
			closed = closed and farm._build_carrying
			farm.target_cell = Vector2i(10, 10)
			if replacement == "gone":
				GameState.structures[source + Vector2i.LEFT] = GameState.structures[source]
				GameState.structures.erase(source)
			elif replacement == "identical":
				GameState.structures[source] = GameState.structures[source].duplicate()
			elif replacement == "upgraded":
				GameState.structures[source].kind = "long_fence"
			else:
				GameState.structures[source] = { "kind": replacement, "rot": 0, "day_built": 2 }
			if preview_first:
				farm._update_build_preview()
			if farm._build_on:
				await farm._build_place()
			closed = closed and not farm._build_on and not farm._build_carrying
	GameState.structures = saved
	FarmCommands.remote = remote
	FarmCommands.guest = was_guest
	farm._structures_view.free()
	farm._hud.free()
	farm.free()
	return "" if closed and sent.is_empty() else "A lost or replaced fence must cancel the move. Sent %s." % [sent]


func test_a_lent_tractor_leaves_farm_walkers_in_the_build_checks() -> String:
	var gs := _make()
	var rovers := preload("res://scripts/autoload/CoopRovers.gd").new()
	var walkers := preload("res://scripts/autoload/CoopWalkers.gd").new()
	rovers.start(CoopSession, gs)
	walkers.start(CoopSession, gs, rovers)
	gs.walkers_node = walkers
	gs.rovers_node = rovers
	var clock := GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 9.0)
	var problem := _build_during_trip(gs, walkers)
	GameClock.elapsed_days = clock
	walkers.free()
	rovers.free()
	gs.free()
	return problem


func _build_during_trip(gs: Node, walkers: Node) -> String:
	gs.local_player_id = "player_1"
	for who: String in ["player_1", "player_2", "player_3"]:
		gs.ensure_player_rover(who)
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, gs.AQUIFER_PAD))
	var trip: String = gs.move_rover_aquifer(true, "player_1")
	if trip != "" or not gs.rover_lent:
		return "Could not drive into the Aquifer. " + trip
	gs.stone = 20
	gs.credits = 100
	gs.give_skill_xp("building", gs.xp_for_level(18), "player_3")
	var cell := _open(gs, Structures.NO_ORIGIN, "shed", true)
	if cell == Structures.NO_ORIGIN:
		return "No site for a shed and a pad."
	var at := Vector3i(cell.x, 0, cell.y)
	var middle := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	gs.park_rover(gs.rover_for("player_2"), Transform3D(Basis.IDENTITY, GolfCart.ground(gs, middle + Vector2.LEFT * 4.0)))
	_park(gs, "player_3", cell + Vector2i.UP * 2)
	if walkers.get_out("player_2", middle.x, middle.y) != "":
		return "Could not step out on the building site."
	var ground := Terrain.height(middle, gs.dug)
	walkers.out["player_2"][1] = ground - 1.0
	gs._lift_to_ground()
	if not is_equal_approx(walkers.out["player_2"][1], ground):
		return "A lent tractor left the farm walker below the ground."
	for answer: String in [
		gs.preview_structure(at, "shed", 0, "player_3"),
		gs.place_structure(at, "shed", 0, "player_3"),
		gs.place_stone(at, StonePieces.PAD, "player_3"),
	]:
		if answer != "Someone is standing there.":
			return "A walker should stop the shed and pad during a trip. Got '%s'." % answer
	if gs.stone != 20 or gs.credits != 100 or not gs.structures.is_empty() or not gs.stone_pieces.is_empty():
		return "A refused build changed the farm."
	return ""


func test_a_move_in_flight_cannot_take_a_replacement() -> String:
	var commands: Node = CommandsScript.new()
	var gs := _make()
	commands.state = gs
	var source := Vector2i(10, 10)
	var at := Vector3i(source.x, 0, source.y)
	var move := [at, at + Vector3i.RIGHT, 0, "fence", 1]
	var problem := ""
	for kind: String in ["path", "fence"]:
		gs.structures[source] = { "kind": kind, "rot": 0, "day_built": 1 if kind == "path" else 2 }
		var before: Dictionary = gs.structures.duplicate(true)
		if commands.execute("player_2", &"move_structure", move) != "The building changed. Try again." or gs.structures != before:
			problem = "The host must refuse a move after another player replaced the fence."
	move[0] = at + Vector3i.UP
	if commands.execute("player_2", &"move_structure", move) != "Nothing can be built here.":
		problem = "A move must check the height before the old fence."
	gs.free()
	commands.free()
	return problem


func test_a_guest_move_requires_the_destination_in_reach() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	gs.local_player_id = "player_1"
	var guest: String = "player_2"
	var source: Vector2i = _open(gs)
	var spot: Vector2i = source + Vector2i(0, -2)
	var dest: Vector2i = _open(gs, spot)
	var result: String = ""
	if source == Structures.NO_ORIGIN or dest == Structures.NO_ORIGIN:
		result = "No open cells for the near and far move endpoints."
	else:
		_park(gs, guest, spot)
		gs.stone = 6
		var from := Vector3i(source.x, 0, source.y)
		var to := Vector3i(dest.x, 0, dest.y)
		var placed: String = commands.execute(guest, &"place_structure", [from, "fence", 0])
		if placed != "":
			result = "The guest must be able to place a fence at the near cell. %s" % placed
		else:
			var original: Dictionary = gs.structures.duplicate(true)
			var move := [from, to, 0, "fence", gs.structures[source].day_built]
			var moved: String = commands.execute(guest, &"move_structure", move)
			if moved != CommandsScript.FAR_REFUSAL or gs.structures != original:
				result = "Moving out of the guest's reach must refuse the destination and leave the fence. %s" % moved
			elif commands.execute("player_1", &"move_structure", move) != "":
				result = "The distant destination must be otherwise usable."

	gs.free()
	commands.free()
	return result


func test_a_guest_walking_away_from_a_fence_sees_the_move_refusal() -> String:
	var dest := _open(GameState)
	if dest == Structures.NO_ORIGIN:
		return "No open cell for the move preview."
	var farm := BuildTests.BuildMoveFarm.new()
	farm._structures_view = StructuresView.new()
	farm._hud = BuildTests.BuildHUD.new()
	var saved := GameState.structures
	var walkers := CoopWalkers.out.duplicate()
	var was_guest := FarmCommands.guest
	FarmCommands.guest = true
	var source := dest + Vector2i.LEFT * 3
	GameState.structures = {}
	GameState.structures[source] = { "kind": "fence", "rot": 0, "day_built": 1 }
	farm._build_on = true
	farm.target_cell = source
	await farm._build_place()
	farm.target_cell = dest
	var at := (Vector2(dest) + Vector2.ONE * 0.5) * Terrain.CELL_M
	CoopWalkers.out[GameState.local_player_id] = [at.x - Terrain.CELL_M, 0.0, at.y, 0.0]
	farm._update_build_preview()
	var near := farm._build_why
	CoopWalkers.out[GameState.local_player_id] = [at.x + Terrain.CELL_M, 0.0, at.y, 0.0]
	farm._build_checked_ms -= farm.BUILD_RECHECK_MS
	farm._update_build_preview()
	var far := farm._build_why
	GameState.structures = saved
	CoopWalkers.out = walkers
	FarmCommands.guest = was_guest
	farm._structures_view.free()
	farm._hud.free()
	farm.free()
	if near != "" or far != CommandsScript.FAR_REFUSAL:
		return "A guest must reach both ends of the move. Near: '%s', far: '%s'." % [near, far]
	return ""


func test_a_guest_move_refuses_a_far_source_even_with_a_near_destination() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var guest := "player_2"
	var source := _open(gs)
	var dest := _open(gs, source)
	var result := "No open cells for the near and far move endpoints."
	if source != Structures.NO_ORIGIN and dest != Structures.NO_ORIGIN:
		var from := Vector3i(source.x, 0, source.y)
		var to := Vector3i(dest.x, 0, dest.y)
		gs.structures[source] = { "kind": "fence", "rot": 0, "wear": 0 }
		_park(gs, guest, dest)
		var moved: String = commands.execute(guest, &"move_structure", [from, to, 0, "fence", 0])
		result = ""
		if moved != CommandsScript.FAR_REFUSAL or not gs.structures.has(source) or gs.structures.has(dest):
			result = "A near destination must not let the guest move a distant fence. %s" % moved
	gs.free()
	commands.free()
	return result


## Slice 343: a guest whose rover is away (lent out to the tunnels) can't place or move anything.
func test_an_away_guest_cannot_place_or_move_structures() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	gs.local_player_id = "player_1"
	var guest: String = "player_2"
	var cell: Vector2i = _open(gs)
	_park(gs, guest, cell + Vector2i(3, 0))  # beside the cell: a rover on it is in the way
	var at := Vector3i(cell.x, 0, cell.y)
	var problems: PackedStringArray = []
	if not commands.is_within_reach(&"place_structure", [at, "fence", 0], guest):
		problems.append("A guest at their parked rover must reach the cell.")
	gs.stone = 10
	var first: String = str(commands.execute(guest, &"place_structure", [at, "fence", 0]))
	if first != "":
		problems.append("A guest at their parked rover must place, got '%s'." % first)
	gs.rover_zone = MineDepth.ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.rover_for(guest)
	if not gs.rover_is_away(gs.rover_for(guest)):
		problems.append("The test's rover must be away.")
	if commands.is_within_reach(&"place_structure", [at, "fence", 0], guest) or commands.is_within_reach(&"move_structure", [at, at + Vector3i(0, 0, 3), 0, "fence", GameClock.get_day_index()], guest):
		problems.append("An away guest must not place or move.")
	var before: int = gs.structures.size()
	var answer: String = str(commands.execute(guest, &"place_structure", [at + Vector3i(6, 0, 0), "fence", 0]))
	if answer != CommandsScript.AWAY_REFUSAL or gs.structures.size() != before:
		problems.append("An away guest's place must be refused, got '%s'." % answer)
	if not commands.is_within_reach(&"till", [at], guest):
		problems.append("Only building is refused for an away guest; other cell actions are judged as before.")
	gs.rover_lent = false
	gs.rover_zone = ""
	if not commands.is_within_reach(&"place_structure", [at, "fence", 0], guest):
		problems.append("A guest with the rover home again must build: away=%s lent=%s zone=%s." % [gs.rover_is_away(gs.rover_for(guest)), gs.rover_lent, gs.rover_zone])
	gs.free()
	commands.free()
	return "\n".join(problems)


func test_structure_reach_refuses_malformed_arguments_and_missing_sources() -> String:
	for case: Array in [
		[&"move_structure", [Vector3i.ZERO, Vector3i.ZERO]],
		[&"move_structure", [Vector3i.ZERO, Vector2i.ZERO, 0, "fence", 0]],
		[&"place_structure", [Vector3i.ZERO, 1, 0]],
		[&"place_structure", [Vector3i.ZERO, "fence", "0"]],
		[&"place_structure", [Vector3i.ZERO, "", 0]],
	]:
		if FarmCommands.is_within_reach(case[0], case[1]):
			return "Malformed structure reach arguments must refuse: %s" % [case]
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var allowed: bool = commands.is_within_reach(&"move_structure", [Vector3i.ZERO, Vector3i.ONE, 0, "fence", 0])
	commands.state.free()
	commands.free()
	return "Moving a missing structure must refuse." if allowed else ""


func test_a_guest_can_place_a_structure_with_its_near_edge_in_reach() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var guest: String = "player_2"
	var kind: String = "tool_barn"
	var origin: Vector2i = _open(gs, Structures.NO_ORIGIN, kind)
	var result: String = "No space for the tool barn."
	if origin != Structures.NO_ORIGIN:
		# The barn's near edge is 4 m from the rover and its origin is 8 m away.
		_park(gs, guest, origin + Vector2i(4, 0))
		gs.stone = 50
		gs.credits = 100
		gs.give_skill_xp("building", gs.xp_for_level(Structures.level_of(kind)), guest)
		var placed: String = commands.execute(guest, &"place_structure", [Vector3i(origin.x, 0, origin.y), kind, 0])
		result = "" if placed == "" and gs.structures.has(origin) else "A guest must be able to build when the near edge is in reach. %s" % placed
		if result == "":
			var source := Vector3i(origin.x, 0, origin.y)
			var dest := source + Vector3i(3, 0, 0)
			if not commands.is_within_reach(&"move_structure", [source, dest, 1, kind, gs.structures[origin].day_built], guest):
				result = "Moving must accept a source whose near edge is in reach, even if its origin is farther away."
	gs.free()
	commands.free()
	return result


func test_structures_changed_mirrors_to_a_guest() -> String:
	var shown: Array = FarmSync.SHOWN_BY.get(&"structures_changed", [])
	if not shown.has("structures"):
		return "FarmSync must show structures on structures_changed."
	var host: Node = _make()
	var guest: Node = _make()
	var cell: Vector2i = _open(host)
	if cell == Structures.NO_ORIGIN:
		host.free()
		guest.free()
		return "No open cell."
	host.stone = 6
	host.place_structure(Vector3i(cell.x, 0, cell.y), "fence", 0)
	var was_guest: bool = FarmCommands.guest
	var open: bool = SaveGame.farm_open
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(host), guest)
	if problem == "" and guest.structures.get(cell, {}).get("kind", "") != "fence":
		problem = "Joining must bring the host's structures."
	host.remove_structure(Vector3i(cell.x, 0, cell.y))
	var told: Array[int] = [0]
	guest.structures_changed.connect(func() -> void: told[0] += 1)
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(host), guest)
	if problem == "" and not guest.structures.is_empty():
		problem = "An update must take the structure down on the guest."
	if problem == "" and told[0] != 1:
		problem = "The update must emit structures_changed once, got %d." % told[0]
	FarmCommands.guest = was_guest
	SaveGame.farm_open = open
	host.free()
	guest.free()
	return problem


func test_move_repair_and_upgrade_are_farm_commands() -> String:
	for action: StringName in [&"place_structure", &"remove_structure", &"move_structure", &"repair_structure", &"upgrade_structure"]:
		if not action in FarmCommands.ACTIONS or not action in FarmCommands.AT_CELL or not action in CoopWalkers.ON_FOOT:
			return "%s must be a farm command, at a cell, and allowed on foot." % action
	return ""


# A footprint reaching the mast from its left or above covers one of these two cells, so no such build or
# upgrade can be tried. Should a farm ever leave one open, the mast refusal needs testing from there.
func test_no_footprint_reaches_the_mast_from_the_left_or_above() -> String:
	for world_seed: int in range(1, 201):
		var mast := Terrain.cell_at(EnvScatter.fixed_props(world_seed)[0].at)
		if Terrain.cell_at(Kites.rack(world_seed)) != mast:
			return "Seed %d: the kite rack left the mast's cell." % world_seed
		for step: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
			# What no digging or stonework can clear.
			if Structures.site_problem(mast + step, world_seed) == "":
				return "Seed %d: the cell %s of the mast is open." % [world_seed, step]
	return ""


func test_guest_and_preview_keep_the_kite_mast_clear() -> String:
	var commands: Node = CommandsScript.new()
	var farm: Node = _make()
	commands.state = farm
	var guest := "player_2"
	farm.ensure_player_rover(guest)
	BuildTests.new()._level(farm, 90, guest)
	farm.stone = 100
	farm.credits = 500
	var why := ""
	var long_pieces := 0
	for world_seed: int in range(1, 11):
		farm.set_world_seed(world_seed)
		var mast := Terrain.cell_at(EnvScatter.fixed_props(world_seed)[0].at)
		var rack := Terrain.cell_at(Kites.rack(world_seed))
		# Road leaves no room for a footprint to reach the mast from the left or above.
		# A long piece laid downward from it can still have clear ground for its other half.
		for cell: Vector2i in [mast, rack]:
			if why == "":
				why = _mast_refusal(commands, guest, cell, "storage_crate")
		if why == "" and Structures.bare_ground_problem(mast + Vector2i.DOWN, world_seed) == "":
			why = _mast_refusal(commands, guest, mast, "long_fence", 1)
			long_pieces += 1
		if why != "":
			break
	if why == "" and (not farm.structures.is_empty() or farm.credits != 500 or farm.stone != 100):
		why = "A refused build spent stock or left a building."
	farm.free()
	commands.free()
	return "No farm had room for a long piece." if why == "" and long_pieces == 0 else why


func _mast_refusal(commands: Node, guest: String, cell: Vector2i, kind: String, rot := 0) -> String:
	var farm: Node = commands.state
	_park(farm, guest, cell + Vector2i.LEFT * 2)
	var at := Vector3i(cell.x, 0, cell.y)
	var preview: String = farm.preview_structure(at, kind, rot, guest)
	var host: String = commands.execute(guest, &"place_structure", [at, kind, rot])
	if preview != "Keep the kite mast clear." or host != preview:
		return "Seed %d, %s at %s: preview '%s', host '%s'." % [farm.world_seed, kind, cell, preview, host]
	return ""


## A controller has no Shift: the actions menu's REPAIR STRUCTURE row must send a repair, never a
## take-down, and it is what the build line names on a pad.
func test_the_menu_s_repair_row_repairs_and_takes_nothing_down() -> String:
	if not ActionsMenuUI.ENTRIES.any(func(entry: Dictionary) -> bool: return entry["action"] == &"build_repair" and entry["label"] == "REPAIR STRUCTURE"):
		return "The actions menu needs a REPAIR STRUCTURE row."
	var farm := BuildTests.BuildMoveFarm.new()
	var saved := GameState.structures.duplicate(true)
	var was_guest := FarmCommands.guest
	var remote := FarmCommands.remote
	var sent: Array[StringName] = []
	GameState.structures.clear()
	GameState.structures[farm._build_cell()] = { "kind": "shed", "rot": 0 }
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> String:
		sent.append(action)
		return ""
	var pick := InputEventAction.new()
	pick.action = &"build_repair"
	pick.pressed = true
	var heard: bool = farm._build_pressed(pick)
	await farm._build_remove_or_repair(pick)
	FarmCommands.remote = remote
	FarmCommands.guest = was_guest
	GameState.structures = saved
	farm.free()
	if not heard:
		return "Build mode does not hear the menu's repair."
	return "" if sent.size() == 1 and sent[0] == &"repair_structure" else "It sent %s." % [sent]
