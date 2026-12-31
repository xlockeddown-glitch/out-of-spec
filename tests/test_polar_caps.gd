extends "res://tests/coop_net.gd"
## Polar Caps (docs/design/zones.md section 11, slices 44 and 121): the spiral hub, three depths of layered ice
## from the seed, cold on the shared exposure clock, the white-out, the old-climate ice cores, the
## long first drive and the co-op rules. Every number is a [PLACEHOLDER].

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE: String = "polar_caps"
const HOUR: float = 1.0 / 24.0


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	return gs


## Runs `body` with the global clock at `elapsed` days and restores it.
func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


## A farm whose rover has driven up the polar track (the host is in it, at the hub).
func _inside(gs: GameStateScript) -> String:
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, GameState.POLAR_PAD)
	return gs.move_rover_polar(true, HOST)


## The host and rover at a find in this layout.
func _at_find(gs: GameStateScript, data: Dictionary, find: Dictionary) -> void:
	var depth: int = int(data["depth"])
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	gs.player_places[HOST] = [ZONE, depth]


## The first day, from a seed and a day count, that has a white-out spell.
func _spell_day() -> int:
	for day: int in range(1, 200):
		if not PolarDepth.spell_of(SEED, day).is_empty():
			return day
	return -1


## True if a take_find reply means the find WAS taken: no words, or the cold-box reply of a core.
func _took(reply: String) -> bool:
	return reply == "" or reply == GameStateScript.ICE_CORE_TAKEN_REPLY


# --- The hub and the entrance --------------------------------------------------------

func test_the_hub_scene_loads_and_the_zone_row_points_to_it() -> String:
	var packed: PackedScene = load("res://scenes/polar_caps.tscn")
	if packed == null or not packed.can_instantiate():
		return "scenes/polar_caps.tscn does not load."
	if ZoneData.hub_scene(&"polar_caps") != SceneSwitcher.POLAR_SCENE or not ZoneData.is_playable(&"polar_caps"):
		return "The zones.json row does not point to the hub scene, or the zone is not playable."
	if SceneSwitcher.scene_for_zone(ZONE) != SceneSwitcher.POLAR_SCENE or not SceneSwitcher.is_zone_scene(SceneSwitcher.POLAR_SCENE):
		return "SceneSwitcher does not map the Polar Caps to its scene."
	var holder := Node3D.new()
	var spire: Node3D = PolarLook.add_spire(holder, Vector3.ZERO, 3.0)
	var rack: Node3D = PolarLook.add_core_rack(holder, Vector3(5.0, 0.0, 0.0))
	var built: bool = spire != null and rack != null and holder.get_child_count() >= 2
	holder.free()
	return "" if built else "The ice spire or the core rack did not build."


func test_below_level_sixty_the_track_warns_and_still_lets_you_in() -> String:
	if ZoneData.warning_text(&"polar_caps", 3) == "" or ZoneData.warning_text(&"polar_caps", 59) == "":
		return "A lab level under 60 got no warning."
	if ZoneData.band(&"polar_caps").x != 60 or ZoneData.warning_text(&"polar_caps", 60) != "":
		return "The band does not start at 60."
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		var let_in: String = _inside(gs)
		var ok: bool = let_in == "" and gs.rover_zone == ZONE and gs.rover_lent and gs.rover_depth == 0
		gs.free()
		return "" if ok else "The warned drive kept the rover out: '%s'." % let_in)
	return run


func test_fast_travel_is_listed_only_after_the_first_visit() -> String:
	for row: Dictionary in FastTravel.destinations(60, []):
		if row["id"] == ZONE:
			return "The Polar Caps are listed before the first visit."
	for row: Dictionary in FastTravel.destinations(60, [ZONE]):
		if row["id"] == ZONE:
			return ""
	return "The Polar Caps are not listed after the first visit."


func test_the_command_is_on_the_list_and_the_protocol_moved() -> String:
	if not &"move_rover_polar" in FarmCommands.ACTIONS:
		return "move_rover_polar is not a farm command."
	return "" if SessionScript.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d, not %d." % [SessionScript.PROTOCOL, ProtocolPin.EXPECTED]


func test_the_hub_spiral_is_one_connected_floor_with_the_stem_the_sign_and_the_rack() -> String:
	var held: int = GameState.world_seed
	var seen: Dictionary = {}
	var problem: String = ""
	for world_seed: int in range(60):
		var variant: int = ZoneDepth.hub_variant(PolarDepth.ZONE, world_seed)
		if seen.has(variant):
			continue
		seen[variant] = true
		GameState.world_seed = world_seed
		problem = _spiral_problem(world_seed)
		if problem != "":
			break
	GameState.world_seed = held
	if problem == "" and seen.size() != ZoneDepth.HUB_PLANS:
		return "Sixty seeds did not give all %d outlines." % ZoneDepth.HUB_PLANS
	return problem


func _spiral_problem(world_seed: int) -> String:
	var grid: PackedStringArray = PolarDepth.hub_grid_for(world_seed)
	var spec: Dictionary = PolarDepth.plan_for(world_seed)
	var reach: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
	var floor_cells: int = 0
	for line: String in grid:
		floor_cells += line.count(".")
	if reach.size() != floor_cells:
		return "Seed %d: only %d of %d hub floor cells reach the start." % [world_seed, reach.size(), floor_cells]
	for cell: Vector2i in [ZoneDepth.UP_CELL, spec["sign"], spec["centre"], spec["hatch"], ZoneDepth.hub_hatch_cell_for(PolarDepth.ZONE, world_seed)]:
		if not cell in reach:
			return "Seed %d: the hub cell %s is not on the walkable floor." % [world_seed, cell]
	if not PolarDepth.near_hatch(PolarDepth.hatch_position()) or not PolarDepth.near_sign(PolarDepth.sign_position()):
		return "Seed %d: the hatch or the sign is not near itself." % world_seed
	if PolarDepth.near_sign(PolarDepth.hatch_position()) and PolarDepth.near_hatch(PolarDepth.sign_position()):
		return "Seed %d: the sign and the hatch are on top of each other." % world_seed
	return ""


# --- The depth -----------------------------------------------------------------------

func test_depth_is_the_same_for_the_same_seed_and_day_and_differs_by_day() -> String:
	var a: Dictionary = PolarDepth.layout(SEED, 1, 5)
	var b: Dictionary = PolarDepth.layout(SEED, 1, 5)
	if a.is_empty() or var_to_bytes(a) != var_to_bytes(b):
		return "The same seed, depth and day gave two layouts."
	var by_day: bool = false
	for day: int in [6, 7, 8, 9]:
		by_day = by_day or var_to_bytes(PolarDepth.layout(SEED, 1, day)) != var_to_bytes(a)
	if not by_day:
		return "Four new days gave the same depth 1."
	if not PolarDepth.layout(SEED, 0, 5).is_empty() or not PolarDepth.layout(SEED, PolarDepth.MAX_DEPTH + 1, 5).is_empty():
		return "A depth outside 1 to MAX_DEPTH gave a layout."
	if (a["finds"] as Array).size() != PolarDepth.find_count():
		return "Depth 1 has %d finds, not %d." % [(a["finds"] as Array).size(), PolarDepth.find_count()]
	return ""


func test_depth_one_matches_the_original_layout_and_finds() -> String:
	var layout: Dictionary = PolarDepth.layout(SEED, 1, 5)
	var signature: int = 0
	for row: String in layout["grid"]:
		for tile: int in row.to_ascii_buffer():
			signature = ZoneDepth.mix(signature, tile)
	if signature != 2121099346:
		return "Depth 1's original grid changed."
	var cells: Array[Vector2i] = [Vector2i(9, 7), Vector2i(5, 7), Vector2i(14, 10), Vector2i(22, 10), Vector2i(5, 1), Vector2i(15, 2)]
	var kinds: Array[String] = ["core", "core", "dust", "dust", "dust", "core"]
	var finds: Array = layout["finds"]
	if finds.size() != cells.size():
		return "Depth 1's original find count changed."
	for index: int in cells.size():
		var expected: Dictionary = { "id": "d1_f%d" % index, "kind": kinds[index], "cell": cells[index], "room": index >> 1 }
		if finds[index] != expected:
			return "Depth 1's original find %d changed." % index
	return ""


func test_all_three_layouts_are_connected_and_open_up_with_depth() -> String:
	if PolarDepth.MAX_DEPTH != 3 or not PolarDepth.layout(SEED, 4, 1).is_empty():
		return "Polar Caps should have exactly three depths."
	for day: int in range(1, 61):
		var previous_floor: int = 0
		for depth: int in range(1, 4):
			var today: Dictionary = PolarDepth.layout(SEED, depth, day)
			if today.is_empty() or var_to_bytes(today) != var_to_bytes(PolarDepth.layout(SEED, depth, day)):
				return "Depth %d day %d is missing or differs for the same seed." % [depth, day]
			var reach: Array[Vector2i] = ZoneDepth.reachable(today["grid"], ZoneDepth.START_CELL)
			for cell: Vector2i in [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL, ZoneDepth.HATCH_CELL + Vector2i.DOWN]:
				if not cell in reach:
					return "Depth %d day %d cuts off %s." % [depth, day, cell]
			var finds: Array = today["finds"]
			if finds.size() != PolarDepth.find_count():
				return "Depth %d day %d has the wrong number of finds." % [depth, day]
			for find: Dictionary in finds:
				if not find["cell"] in reach or not str(find["kind"]) in PolarDepth.KINDS:
					return "Depth %d day %d has a cut-off or unknown find: %s." % [depth, day, find]
			var floor_cells: int = 0
			for line: String in today["grid"]:
				floor_cells += line.count(".")
			if reach.size() != floor_cells or floor_cells <= previous_floor:
				return "Depth %d day %d has a blocked hall or less open floor." % [depth, day]
			previous_floor = floor_cells
	return ""


func test_deeper_finds_pay_more_and_only_depths_one_and_two_have_hatches() -> String:
	for depth: int in [1, 2, 3]:
		if PolarDepth.has_way_down(depth) != (depth < 3):
			return "Depth %d has the wrong hatch status." % depth
	for kind: String in PolarDepth.KINDS:
		for depth: int in [2, 3]:
			var pay: Dictionary = PolarDepth.reward(kind, depth)
			var previous: Dictionary = PolarDepth.reward(kind, depth - 1)
			for currency: String in previous:
				if int(pay.get(currency, 0)) <= int(previous[currency]):
					return "%s did not pay more %s at depth %d." % [kind, currency, depth]
	return ""


func test_the_host_gates_depth_three_finds_and_pays_the_depth_reward() -> String:
	return _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		var entered: String = _inside(gs)
		if entered != "":
			gs.free()
			return entered
		var day: int = GameClock.get_day_index()
		var depth: int = 3
		var data: Dictionary = PolarDepth.layout(SEED, depth, day)
		var find: Dictionary = {}
		for candidate: Dictionary in data["finds"]:
			if not PolarDepth.is_core(str(candidate["kind"])):
				find = candidate
				break
		if find.is_empty():
			gs.free()
			return "Depth 3 had no find that is not an ice core to test the reward with."
		_at_find(gs, data, find)
		gs.lab_xp = gs.xp_for_level(65)
		var shut: String = gs.polar_deep_problem()
		var refused: String = gs.take_find(find["id"], day, HOST)
		var credits: int = gs.credits
		var ore: int = gs.crystal_ore
		gs.lab_xp = gs.xp_for_level(66)
		var opened: String = gs.take_find(find["id"], day, HOST)
		var pay: Dictionary = PolarDepth.reward(find["kind"], depth)
		var paid: bool = gs.credits - credits == int(pay.get("credits", 0)) and gs.crystal_ore - ore == int(pay.get("crystal_ore", 0))
		gs.free()
		if opened != "":
			return "The open depth 3 take_find was refused: '%s'." % opened
		return "" if refused == shut and paid else "The host did not gate or pay the depth 3 find as expected.")


func test_a_core_on_depth_two_or_three_goes_into_the_cold_box_when_there_is_room() -> String:
	var found: Dictionary = {}
	for step: int in range(0, 40):
		var held: float = GameClock.elapsed_days
		GameClock.elapsed_days = 5.25 + float(step)
		var day: int = GameClock.get_day_index()
		GameClock.elapsed_days = held
		for depth: int in [2, 3]:
			for candidate: Dictionary in PolarDepth.layout(SEED, depth, day)["finds"]:
				if found.is_empty() and PolarDepth.is_core(str(candidate["kind"])):
					found = { "step": step, "depth": depth, "id": str(candidate["id"]) }
		if not found.is_empty():
			break
	if found.is_empty():
		return "No ice core was found on depth 2 or 3 in 40 days."
	return _at(5.25 + float(found["step"]), func() -> String:
		var gs: GameStateScript = _state()
		var entered: String = _inside(gs)
		if entered != "":
			gs.free()
			return entered
		gs.lab_xp = gs.xp_for_level(66)
		var day: int = GameClock.get_day_index()
		var depth: int = int(found["depth"])
		var data: Dictionary = PolarDepth.layout(SEED, depth, day)
		var find: Dictionary = {}
		for candidate: Dictionary in data["finds"]:
			if str(candidate["id"]) == str(found["id"]):
				find = candidate
		_at_find(gs, data, find)
		gs.cold_since[HOST] = GameClock.elapsed_days
		gs.ice_cores_held = 0
		var reply: String = gs.take_find(str(found["id"]), day, HOST)
		var held_now: int = gs.ice_cores_held
		gs.free()
		if not _took(reply):
			return "The core was refused: '%s'." % reply
		return "" if held_now == 1 else "The core did not go into the cold box (%d held)." % held_now)


func test_a_find_is_taken_host_run_once_a_day_and_only_by_a_player_in_the_zone() -> String:
	var problems: Array[String] = []
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = PolarDepth.layout(SEED, 1, day)
		var find: Dictionary = {}
		for candidate: Dictionary in data["finds"]:
			if str(candidate["kind"]) == "bubble":
				find = candidate
		if find.is_empty():
			find = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		var pay: Dictionary = PolarDepth.reward(str(find["kind"]))
		var credits: int = gs.credits
		var ore: int = gs.crystal_ore
		var cores: int = gs.ice_cores_held
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("A player at the farm took a find on the caps.")
		gs.player_places[HOST] = [ZONE, 1]
		var why: String = gs.take_find(str(find["id"]), day, HOST)
		if not _took(why):
			problems.append("A find was refused: '%s'" % why)
		if PolarDepth.is_core(str(find["kind"])):
			if gs.ice_cores_held != cores + 1:
				problems.append("A core did not go in the cold box.")
		elif gs.credits != credits + int(pay.get("credits", 0)) or gs.crystal_ore != ore + int(pay.get("crystal_ore", 0)):
			problems.append("The reward is not the caps': %s" % [pay])
		if not str(find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, day):
			problems.append("The find was not recorded under the Polar Caps.")
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("A find was taken twice in a day.")
		if gs.take_find(str(find["id"]), day - 1, HOST) == "":
			problems.append("Yesterday's floor was accepted.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_an_old_climate_core_goes_in_the_cold_box_and_pays_credits_only_when_it_is_full() -> String:
	var problems: Array[String] = []
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = {}
		var core: Dictionary = {}
		for probe: int in range(day, day + 40):
			data = PolarDepth.layout(SEED, 1, probe)
			for candidate: Dictionary in data["finds"]:
				if core.is_empty() and PolarDepth.is_core(str(candidate["kind"])):
					core = candidate
			if not core.is_empty():
				day = probe
				break
		if core.is_empty():
			return "No ice core in forty days of finds."
		var held_day: float = GameClock.elapsed_days
		GameClock.elapsed_days = float(day - 1)
		_at_find(gs, data, core)
		var credits: int = gs.credits
		var took: String = gs.take_find(str(core["id"]), day, HOST)
		if took != GameStateScript.ICE_CORE_TAKEN_REPLY or gs.ice_cores_held != 1 or gs.credits != credits:
			problems.append("A core did not go in the cold box for no credits.")
		if gs.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, HOST) != 1:
			problems.append("The core was not counted as an ice core taken.")
		var full: GameStateScript = _state()
		_inside(full)
		full.ice_cores_held = GameStateScript.ICE_CORES_CAP
		_at_find(full, data, core)
		var before: int = full.credits
		full.take_find(str(core["id"]), day, HOST)
		if full.ice_cores_held != GameStateScript.ICE_CORES_CAP or full.credits != before + int(PolarDepth.reward("core")["credits"]):
			problems.append("A core with a full cold box did not pay its credits.")
		GameClock.elapsed_days = held_day
		gs.free()
		full.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_guest_cannot_take_a_find_as_another_player_but_can_take_its_own() -> String:
	var held_clock: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 5.25
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	farm.rover_zone = ZONE
	farm.rover_lent = true
	farm.player_places[HOST] = [ZONE, 1]
	farm.player_places[GUEST] = [ZonePresence.FARM, 0]
	var guest: Node = _guest(host)
	var day: int = GameClock.get_day_index()
	var data: Dictionary = PolarDepth.layout(farm.world_seed, 1, day)
	var find: Dictionary = (data["finds"] as Array)[0]
	var other: Dictionary = (data["finds"] as Array)[1]
	farm.rover_depth = 1
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	var id: String = str(find["id"])
	var credits: int = farm.credits
	var cores: int = farm.ice_cores_held
	var problem: String = ""
	var off: Array = _request(guest, &"take_find", [id, day])
	_until(func() -> bool: return not off.is_empty())
	var spoof: Array = _request(guest, &"take_find", [id, day, HOST])
	_until(func() -> bool: return not spoof.is_empty())
	if off == [""] or spoof == [""] or farm.credits != credits or farm.ice_cores_held != cores or id in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
		problem = "A guest off the zone, or spoofing the host's id, took a find: %s %s" % [off, spoof]
	if problem == "":
		# The guest, once in the zone and by the find, takes it as itself.
		farm.player_places[GUEST] = [ZONE, 1]
		var own: Array = _request(guest, &"take_find", [id, day])
		_until(func() -> bool: return not own.is_empty())
		if not id in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
			problem = "A guest in the zone was refused its own find: %s" % [own]
		# A find the rover is not by is out of reach for it.
		var far: Array = _request(guest, &"take_find", [str(other["id"]), day])
		_until(func() -> bool: return not far.is_empty())
		if problem == "" and far == [""] and Vector2(TunnelRock.at_in(data["grid"], find["cell"]).x - TunnelRock.at_in(data["grid"], other["cell"]).x, TunnelRock.at_in(data["grid"], find["cell"]).z - TunnelRock.at_in(data["grid"], other["cell"]).z).length() > ZoneDepth.REACH_M + ZoneDepth.HOST_REACH_SLACK_M:
			problem = "A guest took a find the rover was not by."
	GameClock.elapsed_days = held_clock
	FarmCommands.guest = held_guest
	return _finish(problem)


func test_a_guest_can_ask_the_host_to_drive_the_rover_onto_the_track() -> String:
	var held_guest: bool = FarmCommands.guest
	var held_clock: float = GameClock.elapsed_days
	GameClock.elapsed_days = 5.25
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, GameState.POLAR_PAD)
	farm.player_places[HOST] = [ZonePresence.FARM, 0]
	farm.player_places[GUEST] = [ZonePresence.FARM, 0]
	var guest: Node = _guest(host)
	# A guest lends their own rover (rover_lent_from), so it is theirs that waits at the track.
	farm.rover_transforms[farm.rover_for(GUEST)] = Transform3D(Basis.IDENTITY, GameState.POLAR_PAD)
	var commands: Node = host.commands
	var problems: Array[String] = []
	# The argument list is read off move_rover_polar: the yes or no, and no player.
	var fine: String = commands.problem(&"move_rover_polar", [true])
	if fine != "":
		problems.append("A valid move_rover_polar command was refused: %s" % fine)
	if commands.problem(&"move_rover_polar", [true, HOST]) == "":
		problems.append("A move_rover_polar command that names a player was accepted.")
	# A guest that names the host does not drive the host in.
	var bad: Array = _request(guest, &"move_rover_polar", [true, HOST])
	_until(func() -> bool: return not bad.is_empty())
	if bad == [""]:
		problems.append("A guest drove in by naming the host.")
	if farm.rover_zone == ZONE:
		problems.append("The rover went in on a command that named the host.")
	# A valid command, as the guest, moves the rover in with the guest and not the host.
	var went: Variant = commands.execute(GUEST, &"move_rover_polar", [true])
	if str(went) != "":
		problems.append("The guest's drive in was refused: %s" % [went])
	if farm.rover_zone != ZONE:
		problems.append("The rover did not go to the polar caps.")
	if farm.place_of(GUEST) != ZONE:
		problems.append("The guest is not at the polar hub: %s" % [farm.place_of(GUEST)])
	if farm.place_of(HOST) == ZONE:
		problems.append("The host was put on the track by the guest's drive.")
	# And back out from the hub.
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT)
	var back: Variant = commands.execute(GUEST, &"move_rover_polar", [false])
	if str(back) != "":
		problems.append("The guest's drive out was refused: %s" % [back])
	if farm.rover_zone == ZONE:
		problems.append("The rover did not come back from the polar caps.")
	if farm.place_of(GUEST) != ZonePresence.FARM:
		problems.append("The guest is not back at the farm: %s" % [farm.place_of(GUEST)])
	GameClock.elapsed_days = held_clock
	FarmCommands.guest = held_guest
	return _finish("\n".join(problems))


# --- Cold ----------------------------------------------------------------------------

func test_cold_drains_warns_and_runs_out_and_a_spent_pack_blocks_finds() -> String:
	var problems: Array[String] = []
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if gs.cold_of(HOST) != 0.0:
			problems.append("Cold is used on a farm with nobody on the caps.")
		if _inside(gs) != "":
			return "The rover did not go in."
		if not gs.cold_since.has(HOST):
			return "Driving in did not stamp the cold."
		var start: float = float(gs.cold_since[HOST])
		GameClock.elapsed_days = start + 2.0 * HOUR
		if not is_equal_approx(gs.cold_of(HOST), 2.0 * PolarDepth.COLD_PER_HOUR):
			problems.append("Cold does not drain at %f an hour: %f." % [PolarDepth.COLD_PER_HOUR, gs.cold_of(HOST)])
		if PolarDepth.cold_text(gs.cold_of(HOST)) == PolarDepth.cold_text(PolarDepth.COLD_WARN + 1.0):
			problems.append("The warning line is the plain line.")
		GameClock.elapsed_days = start + (PolarDepth.COLD_WARN / PolarDepth.COLD_PER_HOUR + 0.1) * HOUR
		if gs.cold_of(HOST) < PolarDepth.COLD_WARN or PolarDepth.cold_is_out(gs.cold_of(HOST)):
			problems.append("The warning level is wrong.")
		GameClock.elapsed_days = start + 40.0 * HOUR
		if gs.cold_of(HOST) != PolarDepth.COLD_MAX or not PolarDepth.cold_is_out(gs.cold_of(HOST)):
			problems.append("The cold does not stop at %f." % PolarDepth.COLD_MAX)
		if PolarDepth.cold_used(5.0, 4.0) != 0.0:
			problems.append("A stamp in the future uses cold.")
		var data: Dictionary = PolarDepth.layout(SEED, 1, GameClock.get_day_index())
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if gs.take_find(str(find["id"]), GameClock.get_day_index(), HOST) != PolarDepth.cold_out_reply():
			problems.append("A find was taken with the pack's warmth spent.")
		if str(find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, GameClock.get_day_index()):
			problems.append("A refused find was still recorded.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_cold_is_kept_through_a_short_trip_out_and_dropped_after_a_long_one() -> String:
	var problems: Array[String] = []
	if not PolarDepth.within_grace(1.0, 1.0 + 0.5 * HOUR) or PolarDepth.within_grace(1.0, 1.0 + 2.0 * HOUR):
		problems.append("The grace window is wrong.")
	if PolarDepth.within_grace(2.0, 1.0):
		problems.append("A return before the leaving was inside the grace.")
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		GameClock.elapsed_days += 3.0 * HOUR
		var taken: float = gs.cold_of(HOST)
		if taken < 3.0 * PolarDepth.COLD_PER_HOUR - 0.01:
			problems.append("Three hours on the caps used %f." % taken)
		if gs.move_rover_polar(false, HOST) != "":
			problems.append("Driving out was refused.")
		GameClock.elapsed_days += 0.25 * HOUR
		if _inside(gs) != "":
			problems.append("Driving back in was refused.")
		if gs.cold_of(HOST) < taken - 0.01:
			problems.append("A quarter-hour away gave the warmth back.")
		gs.move_rover_polar(false, HOST)
		GameClock.elapsed_days += 6.0 * HOUR
		_inside(gs)
		if gs.cold_of(HOST) > 1.0:
			problems.append("Six hours away did not warm the pack: %f." % gs.cold_of(HOST))
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- The white-out -------------------------------------------------------------------

func test_the_whiteout_is_a_pure_function_of_the_seed_and_the_clock() -> String:
	var day: int = _spell_day()
	if day < 1:
		return "No white-out in 200 days."
	var spell: Dictionary = PolarDepth.spell_of(SEED, day)
	if int(spell["end"]) - int(spell["start"]) < PolarDepth.SPELL_LENGTH_MIN:
		return "A spell is shorter than its minimum."
	var midday: float = float(day - 1) + (float(spell["start"]) + 1.0) / 1440.0
	if not PolarDepth.whiteout_active(SEED, midday) or not PolarDepth.whiteout_active(SEED, midday):
		return "A white-out is not on inside its spell."
	if PolarDepth.whiteout_active(SEED, float(day - 1) + (float(spell["end"]) + 1.0) / 1440.0):
		return "A white-out is still on after its spell."
	if PolarDepth.whiteout_active(SEED, float(day - 1) + (float(spell["start"]) - 1.0) / 1440.0):
		return "A white-out is on before its spell."
	var quiet: int = 0
	var spelled: int = 0
	for probe: int in range(1, 101):
		if PolarDepth.spell_of(SEED, probe).is_empty():
			quiet += 1
		else:
			spelled += 1
		if var_to_bytes(PolarDepth.spell_of(SEED, probe)) != var_to_bytes(PolarDepth.spell_of(SEED, probe)):
			return "A day's spell changed between two reads."
	if quiet == 0 or spelled == 0:
		return "A hundred days were all white-out or all clear (%d / %d)." % [spelled, quiet]
	return ""


func test_a_whiteout_hides_far_finds_but_never_the_hatch_or_the_way_out() -> String:
	if not PolarDepth.shown_in_whiteout(true, PolarDepth.SEE_FINDS_M - 0.5):
		return "A near find is hidden in a white-out."
	if PolarDepth.shown_in_whiteout(true, PolarDepth.SEE_FINDS_M + 0.5):
		return "A far find is shown in a white-out."
	if not PolarDepth.shown_in_whiteout(false, 99.0):
		return "A prop that is not a find was hidden in a white-out."
	return ""


## How much of the picture the fog covers (0 to 1) `depth` metres from the lens, as the engine mixes it.
func _fog_share(env: Environment, depth: float) -> float:
	if env.fog_mode == Environment.FOG_MODE_EXPONENTIAL:
		return 1.0 - exp(-depth * env.fog_density)
	return pow(smoothstep(env.fog_depth_begin, env.fog_depth_end, depth), env.fog_depth_curve) * env.fog_density


## The camera stands 40 m off, so the fog is judged at the rover and at the far edge of the picture.
## Both places with white-outs, which share IceLook.set_whiteout_fog.
func test_a_whiteout_never_buries_the_rover_or_the_ground() -> String:
	for place: Array in [[PolarDepth.ZONE, SceneSwitcher.POLAR_SCENE], [IceDepth.ZONE, "res://scenes/ice_caves.tscn"]]:
		var problem: String = _whiteout_fog_problem(place[0], place[1])
		if problem != "":
			return "%s: %s" % [place[0], problem]
	return ""


func _whiteout_fog_problem(zone: String, path: String) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_zone: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout]
	GameState.player_places[GameState.local_player_id] = [zone, 0]
	GameState.rover_zone = zone
	GameState.rover_depth = 0
	GameState.rover_lent = true
	ZoneDepth.local_depth = 0
	ZoneDepth.local_layout = {}
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	scene.call(&"_set_fog", true)
	var world: Node = scene.get_node("WorldView/WorldViewport/World")
	var env: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var camera := world.get_node("IsoCamera") as IsoCamera
	# Flat ground at the top edge of the picture lies this much farther along the view than the rover.
	var edge: float = camera.size * 0.5 / tan(deg_to_rad(absf(camera.pitch_deg)))
	var at_rover: float = _fog_share(env, camera.distance_m)
	var at_edge: float = _fog_share(env, camera.distance_m + edge)
	var on: bool = env.fog_enabled
	scene.call(&"_set_fog", false)
	var off: bool = not env.fog_enabled
	tree.root.remove_child(scene)
	scene.free()
	ZoneDepth.local_zone = held_zone[0]
	ZoneDepth.local_depth = held_zone[1]
	ZoneDepth.local_layout = held_zone[2]
	SaveGame.restore(held)
	if not on or not off:
		return "The white-out's fog does not switch on and off."
	if at_rover > 0.1:
		return "A white-out covers %.0f %% of the rover." % (at_rover * 100.0)
	if at_edge < 0.4 or at_edge > 0.7:
		return "The far ground should be hazy, not gone or clear: %.0f %% fog." % (at_edge * 100.0)
	return ""


func test_a_whiteout_does_not_stop_a_find_being_taken_by_a_player_who_is_by_it() -> String:
	var day: int = _spell_day()
	if day < 1:
		return "No white-out in 200 days."
	var spell: Dictionary = PolarDepth.spell_of(SEED, day)
	var inside: float = float(day - 1) + (float(spell["start"]) + 5.0) / 1440.0
	var problems: Array[String] = []
	var run: String = _at(inside, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var data: Dictionary = PolarDepth.layout(SEED, 1, GameClock.get_day_index())
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if not _took(gs.take_find(str(find["id"]), GameClock.get_day_index(), HOST)):
			problems.append("A white-out stopped a find being taken.")
		if not str(find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, GameClock.get_day_index()):
			problems.append("The find taken in a white-out was not recorded.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- The long drive ------------------------------------------------------------------

func test_the_first_drive_costs_time_and_a_later_one_and_fast_travel_do_not() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.25, func() -> String:
		var gs: GameStateScript = _state()
		var before: float = GameClock.elapsed_days
		if _inside(gs) != "":
			return "The rover did not go in."
		var spent: float = GameClock.elapsed_days - before
		if spent < PolarDepth.drive_hours(false) * HOUR - 0.0001:
			problems.append("The first drive cost %f days, not %f hours." % [spent, PolarDepth.drive_hours(false)])
		if not gs.zones_unlocked.has(ZONE):
			problems.append("The first visit did not open fast travel.")
		gs.rover_zone = ""
		gs.rover_lent = false
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		var again_at: float = GameClock.elapsed_days
		if _inside(gs) != "":
			return "The second drive did not go in."
		if GameClock.elapsed_days != again_at:
			problems.append("A later drive cost time.")
		if PolarDepth.drive_hours(true) != 0.0 or PolarDepth.drive_hours(false) <= 0.0:
			problems.append("drive_hours is not the first-trip cost.")
		gs.rover_zone = ""
		gs.rover_lent = false
		gs.player_places[HOST] = [ZonePresence.DOME, 0]
		var travel_at: float = GameClock.elapsed_days
		var travelled: String = gs.fast_travel(ZONE, HOST)
		if travelled != "":
			problems.append("Fast travel was refused: %s" % travelled)
		if GameClock.elapsed_days != travel_at:
			problems.append("Fast travel cost time.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_a_first_drive_that_would_end_after_the_closing_hour_is_refused() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var one_before_close: float = TunnelRecall.at_hour(4, 2.0) - HOUR
	var run: String = _at(one_before_close, func() -> String:
		var gs: GameStateScript = _state()
		var before: float = GameClock.elapsed_days
		var refused: String = _inside(gs)
		if refused != PolarDepth.drive_too_late_text():
			problems.append("A first drive an hour before closing was not refused: %s" % refused)
		if GameClock.elapsed_days != before or gs.zones_unlocked.has(ZONE) or gs.rover_lent:
			problems.append("The refused drive still moved the clock, the unlock or the rover.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_the_rover_uses_hatches_and_the_lab_gate() -> String:
	var problems: Array[String] = []
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, PolarDepth.hatch_position())
		var down: String = gs.change_depth(1, HOST)
		if down != "" or gs.rover_depth != 1:
			problems.append("The way down from the hub was refused: '%s' (depth %d)." % [down, gs.rover_depth])
		gs.lab_xp = gs.xp_for_level(65)
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))
		var two: String = gs.change_depth(2, HOST)
		if two != "You can't go below depth 1 yet. Depth 2 needs lab level 66 (the lab is level 65)." or gs.rover_depth != 1:
			problems.append("Depth 2 should be shut at level 65: '%s' (depth %d)." % [two, gs.rover_depth])
		gs.lab_xp = gs.xp_for_level(66)
		for depth: int in [2, 3]:
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(depth - 1))
			var reply: String = gs.change_depth(depth, HOST)
			if reply != "" or gs.rover_depth != depth:
				problems.append("Depth %d should open at level 66: '%s'." % [depth, reply])
		if gs.change_depth(4, HOST) == "" or gs.use_lift(0, HOST) == "":
			problems.append("Depth 3 offered a way down or a lift.")
		gs.lab_xp = gs.xp_for_level(65)
		for depth: int in [2, 1, 0]:
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.ascent_position())
			var up: String = gs.change_depth(depth, HOST)
			if up != "" or gs.rover_depth != depth:
				problems.append("The way back up was refused: '%s' (depth %d)." % [up, gs.rover_depth])
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_loaded_rover_is_held_at_depth_one_if_the_lab_gate_is_shut() -> String:
	var gs: GameStateScript = _state()
	var data: Dictionary = gs.farm_to_dict()
	data["rover_zone"] = ZONE
	data["rover_in_tunnels"] = true
	data["rover_depth"] = 3
	var problem: String = gs.farm_from_dict(data)
	if problem == "" and gs.rover_depth != 1:
		problem = "The loaded Polar Caps rover was left at depth %d." % gs.rover_depth
	gs.free()
	return problem


func test_a_loaded_rover_stays_at_depth_three_when_the_lab_gate_is_open() -> String:
	var gs: GameStateScript = _state()
	gs.lab_xp = gs.xp_for_level(66)
	var data: Dictionary = gs.farm_to_dict()
	data["rover_zone"] = ZONE
	data["rover_in_tunnels"] = true
	data["rover_depth"] = 3
	var problem: String = gs.farm_from_dict(data)
	if problem == "" and gs.rover_depth != 3:
		problem = "The loaded Polar Caps rover was moved to depth %d at lab level 66." % gs.rover_depth
	gs.free()
	return problem


func test_a_save_with_the_rover_below_the_last_depth_on_the_caps_is_refused() -> String:
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		var data: Dictionary = gs.farm_to_dict()
		data["rover_zone"] = ZONE
		data["rover_depth"] = PolarDepth.MAX_DEPTH
		var fine: String = gs.farm_dict_problem(data)
		data["rover_depth"] = 4
		var refused: String = gs.farm_dict_problem(data)
		gs.free()
		if fine != "":
			return "A save with the rover at the caps' depth 3 was refused: %s" % fine
		return "" if refused != "" else "A save with the rover at depth 4 of the caps was accepted.")
	return run


func test_the_lift_cannot_be_repaired_on_polar_caps_depth_three() -> String:
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			gs.free()
			return "The rover did not go in."
		gs.lab_xp = gs.xp_for_level(66)
		gs.rover_depth = 3
		gs.player_places[HOST] = [ZONE, 3]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
		gs.credits = 100000
		gs.crystal_ore = 1000
		var credits: int = gs.credits
		var ore: int = gs.crystal_ore
		var reply: String = gs.repair_lift(HOST)
		var repaired: bool = gs.lifts_repaired.has(ZONE)
		var spent: bool = gs.credits != credits or gs.crystal_ore != ore
		gs.free()
		if reply == "" or repaired or spent:
			return "Polar Caps depth 3 let the lift be repaired ('%s')." % reply
		return "")
	return run


func test_a_polar_lift_record_is_refused() -> String:
	var problem: String = ZoneDepth.lifts_problem({ ZONE: [3] })
	return "" if not ZoneDepth.is_lift_depth(3, ZONE) and problem != "" else "Polar Caps accepted a lift at depth 3."


func test_a_find_taken_today_is_refused_again_today_but_can_be_taken_tomorrow() -> String:
	var problems: Array[String] = []
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = PolarDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if not _took(gs.take_find(str(find["id"]), day, HOST)):
			problems.append("The first find of the day was refused.")
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("The same find was taken twice on one day.")
		# The next morning: a new floor, a fresh warm pack, the same hands.
		GameClock.elapsed_days = float(day)
		gs.cold_since[HOST] = GameClock.elapsed_days
		var tomorrow: int = GameClock.get_day_index()
		if tomorrow != day + 1:
			return "The clock did not move to the next day (%d)." % tomorrow
		var next_data: Dictionary = PolarDepth.layout(SEED, 1, tomorrow)
		var next_find: Dictionary = (next_data["finds"] as Array)[0]
		_at_find(gs, next_data, next_find)
		if not _took(gs.take_find(str(next_find["id"]), tomorrow, HOST)):
			problems.append("A find the next day was refused.")
		if not str(next_find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, tomorrow):
			problems.append("The next day's find was not recorded.")
		if gs.take_find(str(next_find["id"]), tomorrow, HOST) == "":
			problems.append("The next day's find was taken twice.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- The fields ----------------------------------------------------------------------

func test_the_state_round_trips_syncs_to_a_guest_and_an_old_save_loads() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var host: GameStateScript = _state()
		if _inside(host) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = PolarDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(host, data, find)
		host.cold_since[HOST] = GameClock.elapsed_days
		if not _took(host.take_find(str(find["id"]), day, HOST)):
			return "The find was refused."
		if not str(find["id"]) in ZoneDepth.taken_today(host.finds_taken, ZONE, day):
			return "The find was not recorded."
		var saved: Dictionary = bytes_to_var(var_to_bytes(host.farm_to_dict()))
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "":
			problems.append("The save did not load.")
		if not str(find["id"]) in ZoneDepth.taken_today(back.finds_taken, ZONE, day):
			problems.append("The taken find was not saved.")
		if not back.zones_unlocked.has(ZONE):
			problems.append("The fast-travel unlock was not saved.")
		var stamps: Dictionary = saved.get("cold_since", {}) as Dictionary
		if not stamps.has(HOST) or not is_equal_approx(float(stamps[HOST]), float(host.cold_since[HOST])):
			problems.append("The cold stamp of a player on the caps was not written to the save.")
		if back.ice_cores_held != host.ice_cores_held:
			problems.append("The cold box was not saved.")
		back.free()
		var in_caps: Dictionary = host.farm_to_dict()
		in_caps["rover_zone"] = ZONE
		var there: GameStateScript = _state()
		if there.farm_from_dict(in_caps) != "" or there.rover_zone != ZONE:
			problems.append("A save with the rover on the caps did not load.")
		there.free()
		# A zone nobody has built is still refused.
		var wrong: Dictionary = host.farm_to_dict()
		wrong["zones_unlocked"] = ["not_a_zone"]
		var bad: GameStateScript = _state()
		if bad.farm_from_dict(wrong) == "":
			problems.append("A save with a zone that does not exist loaded.")
		bad.free()
		# Old saves load: no polar anything.
		var old: Dictionary = host.farm_to_dict()
		old.erase("zones_unlocked")
		old.erase("finds_taken")
		old.erase("cold_since")
		var fresh: GameStateScript = _state()
		if fresh.farm_from_dict(old) != "" or not ZoneDepth.taken_today(fresh.finds_taken, ZONE, day).is_empty():
			problems.append("A save with no Polar Caps state did not load clean.")
		fresh.free()
		# A guest joining sees the taken find; an update tells it of the next.
		var guest: GameStateScript = _state()
		FarmCommands.guest = true
		guest.local_player_id = GUEST
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("The join was refused.")
		if not str(find["id"]) in ZoneDepth.taken_today(guest.finds_taken, ZONE, day):
			problems.append("A joining guest does not see the taken find.")
		if not guest.cold_since.has(HOST):
			problems.append("A joining guest does not see the host's cold stamp.")
		FarmCommands.guest = false
		var next: Dictionary = (data["finds"] as Array)[1]
		_at_find(host, data, next)
		host.take_find(str(next["id"]), day, HOST)
		var heard: Array[int] = [0]
		guest.finds_changed.connect(func() -> void: heard[0] += 1)
		FarmCommands.guest = true
		if FarmSync.update(FarmSync.capture(host), guest) != "":
			problems.append("The update was refused.")
		FarmCommands.guest = false
		if not str(next["id"]) in ZoneDepth.taken_today(guest.finds_taken, ZONE, day) or heard[0] < 1:
			problems.append("The guest was not told of the next find (told %d)." % heard[0])
		host.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)
