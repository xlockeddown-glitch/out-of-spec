extends "res://tests/coop_net.gd"
## Olympus Mons caves (docs/design/zones.md section 11, slice 31): the lava-tube hub, depths from
## the seed, heat on the shared exposure clock, the marker and the way back, the long first drive,
## the Three Veins quest, the saved fields and the co-op sync. Every number is a [PLACEHOLDER].

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE: String = "olympus_caves"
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


## A farm whose rover has driven up the climb track (the host is in it, at the hub).
func _inside(gs: GameStateScript) -> String:
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, GameState.OLYMPUS_PAD)
	return gs.move_rover_olympus(true, HOST)


## Opens Three Veins for the farm: the players have reached the caves and the lab is level 55.
func _open_quest(gs: GameStateScript, who: Array[String]) -> void:
	gs.lab_xp = gs.xp_for_level(55)
	for id: String in who:
		var counts: Dictionary = gs.action_counts.get_or_add(id, {}) as Dictionary
		counts["reached_olympus_caves"] = { "count": 1, "xp": 0 }
	QuestEngine.update(gs, who)


## The host's rover on depth 1 at a find of `data`, the host there.
func _at_find(gs: GameStateScript, data: Dictionary, find: Dictionary) -> void:
	gs.rover_depth = 1
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	gs.player_places[HOST] = [ZONE, 1]


# --- The hub and the entrance --------------------------------------------------------

func test_the_hub_scene_loads_and_the_zone_row_points_to_it() -> String:
	var packed: PackedScene = load("res://scenes/olympus_caves.tscn")
	if packed == null or not packed.can_instantiate():
		return "scenes/olympus_caves.tscn does not load."
	if ZoneData.hub_scene(&"olympus_caves") != SceneSwitcher.OLYMPUS_SCENE or not ZoneData.is_playable(&"olympus_caves"):
		return "The zones.json row does not point to the hub scene, or the zone is not playable."
	if SceneSwitcher.scene_for_zone(ZONE) != SceneSwitcher.OLYMPUS_SCENE or not SceneSwitcher.is_zone_scene(SceneSwitcher.OLYMPUS_SCENE):
		return "SceneSwitcher does not map the Olympus Mons caves to its scene."
	if str(ZoneData.zone(&"olympus_caves").get("entrance", "")) != "A long climb up the shield volcano's flank to a collapsed skylight.":
		return "The entrance text is wrong."
	var holder := Node3D.new()
	var shaft: Node3D = OlympusLook.add_skylight(holder, Vector3.ZERO)
	var block: Node3D = OlympusLook.add_breakdown_block(holder, Vector3(5.0, 0.0, 0.0), Vector3(4.0, 3.0, 3.0))
	var lamp: bool = shaft.get_node_or_null("SkylightLamp") != null
	var blocks: int = block.get_child_count()  # two slabs and the solid body
	var solid: bool = block.get_node_or_null("BlockBody") is StaticBody3D
	holder.free()
	if not lamp or blocks != 3 or not solid:
		return "The skylight or the breakdown block did not build (lamp %s, %d slabs)." % [lamp, blocks]
	return ""


func test_below_level_fifty_five_the_climb_warns_and_still_lets_you_in() -> String:
	if ZoneData.warning_text(&"olympus_caves", 3) == "" or ZoneData.warning_text(&"olympus_caves", 54) == "":
		return "A lab level under 55 got no warning."
	if ZoneData.band(&"olympus_caves").x != 55 or ZoneData.warning_text(&"olympus_caves", 55) != "":
		return "The band does not start at 55."
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		var let_in: String = _inside(gs)
		var ok: bool = let_in == "" and gs.rover_zone == ZONE and gs.rover_lent and gs.rover_depth == 0
		gs.free()
		return "" if ok else "The warned climb kept the rover out: '%s'." % let_in)
	return run


func test_fast_travel_is_listed_only_after_the_first_visit() -> String:
	for row: Dictionary in FastTravel.destinations(55, []):
		if row["id"] == ZONE:
			return "The Olympus Mons caves are listed before the first visit."
	for row: Dictionary in FastTravel.destinations(55, [ZONE]):
		if row["id"] == ZONE:
			return ""
	return "The Olympus Mons caves are not listed after the first visit."


func test_the_commands_are_on_the_list_and_the_protocol_moved() -> String:
	if not &"move_rover_olympus" in FarmCommands.ACTIONS or not &"place_marker" in FarmCommands.ACTIONS:
		return "move_rover_olympus or place_marker is not a farm command."
	return "" if SessionScript.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d, not %d." % [SessionScript.PROTOCOL, ProtocolPin.EXPECTED]


# --- The depths ----------------------------------------------------------------------

func test_depths_are_the_same_for_the_same_seed_and_day_and_differ_by_depth_and_day() -> String:
	var a: Dictionary = OlympusDepth.layout(SEED, 1, 5)
	var b: Dictionary = OlympusDepth.layout(SEED, 1, 5)
	if a.is_empty() or var_to_bytes(a) != var_to_bytes(b):
		return "The same seed, depth and day gave two layouts."
	var by_day: bool = false
	for day: int in [6, 7, 8, 9]:
		by_day = by_day or var_to_bytes(OlympusDepth.layout(SEED, 1, day)) != var_to_bytes(a)
	if not by_day:
		return "Four new days gave the same depth 1."
	var deeper: Dictionary = OlympusDepth.layout(SEED, 2, 5)
	if deeper.is_empty() or var_to_bytes(deeper["finds"]) == var_to_bytes(a["finds"]):
		return "Depth 2 is empty or has depth 1's finds."
	if not OlympusDepth.layout(SEED, 0, 5).is_empty() or ZoneDepth.max_depth_of(ZONE) != OlympusDepth.MAX_DEPTH:
		return "The caves have a depth outside 1 to %d." % OlympusDepth.MAX_DEPTH
	for find: Dictionary in a["finds"]:
		if not str(find["kind"]) in OlympusDepth.KINDS or OlympusDepth.reward(str(find["kind"])).is_empty():
			return "A find has no kind or no reward: %s" % [find]
		if str(find["kind"]) == "mineral" and int(find["vein"]) not in range(OlympusDepth.VEIN_NAMES.size()):
			return "A mineral find has no vein kind: %s" % [find]
	if (a["finds"] as Array).size() != OlympusDepth.find_count():
		return "Depth 1 has %d finds (want %d)." % [(a["finds"] as Array).size(), OlympusDepth.find_count()]
	return ""


func test_every_find_the_skylight_and_the_start_are_reachable_every_day() -> String:
	for day: int in range(1, 61):
		for depth: int in range(1, OlympusDepth.MAX_DEPTH + 1):
			var today: Dictionary = OlympusDepth.layout(SEED, depth, day)
			var reach: Array[Vector2i] = ZoneDepth.reachable(today["grid"], ZoneDepth.START_CELL)
			if not today["skylight"] in reach:
				return "Day %d depth %d: the skylight is cut off." % [day, depth]
			if not (today["start"] as Vector2i) in reach:
				return "Day %d depth %d: the start is not on its own floor." % [day, depth]
			for find: Dictionary in today["finds"]:
				if not find["cell"] in reach:
					return "Day %d depth %d: find %s at %s is cut off." % [day, depth, find["id"], find["cell"]]
			var floor_cells: int = 0
			for line: String in today["grid"]:
				floor_cells += line.count(".")
			if reach.size() != floor_cells:
				return "Day %d depth %d: only %d of %d floor cells reach the start (a room is sealed)." % [day, depth, reach.size(), floor_cells]
	return ""


func test_depth_two_breakdown_blocks_keep_the_floor_connected() -> String:
	for seed_value: int in 50:
		for day: int in 4:
			var shallow: Dictionary = OlympusDepth.layout(seed_value, 1, day)
			if not (shallow["blocks"] as Array).is_empty():
				return "Depth 1 has breakdown blocks."
			var deeper: Dictionary = OlympusDepth.layout(seed_value, 2, day)
			var fixture: String = "Seed %d day %d" % [seed_value, day]
			var problem: String = _check_breakdown_layout(seed_value, day, deeper)
			if problem != "":
				return "%s: %s" % [fixture, problem]
	return ""


func _check_breakdown_layout(seed_value: int, day: int, data: Dictionary) -> String:
	var blocks: Array[Rect2i] = data["blocks"]
	if blocks.is_empty() or blocks.size() > OlympusDepth.BLOCKS_PER_DEPTH:
		return "Unexpected block count %d." % blocks.size()
	if blocks != OlympusDepth.layout(seed_value, 2, day)["blocks"]:
		return "Block placement changed on rebuild."

	# Rebuild the pre-block floor and run the original find and skylight picks on it.
	var base: int = ZoneDepth.stream(seed_value, ZONE, 2, day)
	var rooms: Array[Rect2i] = data["rooms"]
	var protected_areas: Array[Rect2i] = OlympusDepth.CARVES.duplicate()
	protected_areas.append(OlympusDepth.LANDING)
	protected_areas.append(Rect2i(8, 9 + ZoneDepth.draw(base, 30, 2), 5, 2))
	protected_areas.append(Rect2i(11, 9 + ZoneDepth.draw(base, 31, 2), 5, 2))
	var cells: Array = OlympusDepth._blank_cells()
	for room: Rect2i in rooms:
		OlympusDepth._carve(cells, room)
	for area: Rect2i in protected_areas:
		OlympusDepth._carve(cells, area)
	var original: PackedStringArray = OlympusDepth._join(cells)
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL]
	var old_finds: Array = OlympusDepth._finds(base, 2, original, rooms, used)
	var skylight: Vector2i = data["skylight"]
	if data["finds"] != old_finds or skylight != OlympusDepth._skylight(base, original, rooms, old_finds):
		return "A find or skylight changed from the pre-block layout."

	var reachable: Array[Vector2i] = ZoneDepth.reachable(data["grid"], ZoneDepth.START_CELL)
	var destinations: Array[Vector2i] = [ZoneDepth.UP_CELL, skylight]
	for find: Dictionary in old_finds:
		destinations.append(find["cell"])
	for cell: Vector2i in destinations:
		if cell not in reachable:
			return "Breakdown blocks cut off %s." % cell
	used.append_array(destinations)
	used.append(ZoneDepth.LIFT_CELL)
	for cell: Vector2i in used:
		protected_areas.append(Rect2i(cell, Vector2i.ONE))

	var grid: PackedStringArray = data["grid"]
	for block: Rect2i in blocks:
		var margin: Rect2i = block.grow(1)
		if block.size != Vector2i(2, 2) or not rooms.any(func(room: Rect2i) -> bool: return room.encloses(margin)):
			return "Invalid block footprint or hall clearance at %s." % block
		if protected_areas.any(func(area: Rect2i) -> bool: return area.intersects(margin)):
			return "Block margin overlaps a protected area at %s." % block
		for y: int in range(margin.position.y, margin.end.y):
			for x: int in range(margin.position.x, margin.end.x):
				var expected: String = "#" if block.has_point(Vector2i(x, y)) else "."
				if grid[y][x] != expected:
					return "Wrong grid tile at %s for block %s." % [Vector2i(x, y), block]
		var parked := Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, block.position))
		if TunnelRock.holds_body_in(grid, parked):
			return "The host accepts a rover parked on block %s." % block
		OlympusDepth._carve(cells, block, "#")
	if OlympusDepth._join(cells) != grid:
		return "The grid changed outside the breakdown blocks."
	var floor_count: int = 0
	for row: String in grid:
		floor_count += row.count(".")
	return "" if reachable.size() == floor_count else "Some floor cells are cut off."


func test_loading_a_rover_on_a_new_block_reparks_it_and_keeps_the_marker() -> String:
	return _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			gs.free()
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		var data: Dictionary = OlympusDepth.layout(SEED, 2, day)
		var blocks: Array[Rect2i] = data["blocks"]
		if blocks.is_empty():
			gs.free()
			return "The fixture has no breakdown block."
		var cell: Vector2i = blocks[0].position
		gs.rover_depth = 2
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], cell))
		gs.olympus_markers = OlympusDepth.with_marker({}, HOST, 2, day, cell)
		var saved: Dictionary = gs.farm_to_dict()
		var loaded: GameStateScript = _state()
		var problem: String = loaded.farm_from_dict(saved)
		if problem == "" and (loaded.rover_depth != 2 or loaded.parked_rover_transform(gs.TUNNEL_ROVER) != ZoneDepth.start_transform()):
			problem = "The rover did not move from the new block to the depth start."
		if problem == "" and loaded.olympus_markers != gs.olympus_markers:
			problem = "Loading removed the marker on the block."
		loaded.free()
		gs.free()
		return problem)


func test_the_depth_two_scene_builds_one_breakdown_block_per_layout_block_with_grid_collision() -> String:
	var day: int = GameClock.get_day_index()
	var data: Dictionary = OlympusDepth.layout(SEED, 2, day)
	var blocks: Array[Rect2i] = data["blocks"]
	if blocks.is_empty():
		return "The fixture has no breakdown block."
	var held: Dictionary = {
		"rover_zone": GameState.rover_zone,
		"rover_depth": GameState.rover_depth,
		"rover_lent": GameState.rover_lent,
		"world_seed": GameState.world_seed,
		"cold_since": GameState.cold_since.duplicate(true),
		"olympus_markers": GameState.olympus_markers.duplicate(true),
		"local_zone": ZoneDepth.local_zone,
		"local_depth": ZoneDepth.local_depth,
		"local_layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_pending": ZoneDepth.arrive_pending,
	}
	GameState.world_seed = SEED
	GameState.rover_zone = ZONE
	GameState.rover_depth = 2
	GameState.rover_lent = true
	# A marker on a newly blocked cell: drawing it must not fail.
	GameState.olympus_markers = OlympusDepth.with_marker({}, GameState.local_player_id, 2, day, blocks[0].position)
	var packed: PackedScene = load("res://scenes/olympus_caves.tscn") as PackedScene
	var hub: OlympusHub = packed.instantiate() as OlympusHub
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(hub)
	var problem: String = ""
	var world: Node3D = hub.get_node_or_null("WorldView/WorldViewport/World") as Node3D
	var rock: Node3D = null if world == null else world.get_node_or_null("Rock") as Node3D
	var wall_mesh: MultiMeshInstance3D = null if rock == null else rock.get_node_or_null("Blocks") as MultiMeshInstance3D
	if world == null or rock == null or wall_mesh == null or hub._decor == null or hub._beacons == null:
		problem = "The depth 2 scene did not build its world, rock, decor or beacons."
	elif ZoneDepth.local_depth != 2 or ZoneDepth.local_layout["blocks"] != blocks:
		problem = "The scene did not follow the depth 2 layout."
	else:
		var placed: int = 0
		var bodies: int = 0
		for child: Node in hub._decor.get_children():
			if String(child.name).begins_with("BreakdownBlock"):
				placed += 1
				if child.get_node_or_null("BlockBody") != null:
					bodies += 1
		var half: float = TunnelRock.CELL_M * 0.5
		for block: Rect2i in blocks:
			for y: int in range(block.position.y, block.end.y):
				for x: int in range(block.position.x, block.end.x):
					var centre: Vector3 = TunnelRock.at(Vector2i(x, y))
					var solid: bool = false
					for body: Node in rock.get_children():
						var shape: CollisionShape3D = null if not body is StaticBody3D else body.get_child(0) as CollisionShape3D
						var box: BoxShape3D = null if shape == null else shape.shape as BoxShape3D
						if String(body.name).begins_with("Rock") and box != null:
							var at: Vector3 = (body as StaticBody3D).position
							if absf(at.x - centre.x) <= box.size.x * 0.5 + 0.01 and absf(at.z - centre.z) <= box.size.z * 0.5 + 0.01:
								solid = true
								break
					if not solid:
						problem = "No Rock collider covers block cell %s." % Vector2i(x, y)
					var mm: MultiMesh = wall_mesh.multimesh
					for i: int in mm.instance_count:
						var origin: Vector3 = mm.get_instance_transform(i).origin
						if absf(origin.x - centre.x) < half - 0.01 and absf(origin.z - centre.z) < half - 0.01:
							problem = "A wall mesh is drawn on block cell %s." % Vector2i(x, y)
							break
		if problem == "" and (placed != blocks.size() or bodies != 0):
			problem = "Expected %d grid-aligned BreakdownBlock nodes without a BlockBody, got %d with %d bodies." % [blocks.size(), placed, bodies]
		elif problem == "" and hub._beacons.get_child_count() != 1:
			problem = "The marker on a block cell was not drawn (%d beacons)." % hub._beacons.get_child_count()
	if problem == "":
		# Leaving for the title screen clears the layout while this scene still has frames to run.
		var skylight: Vector3 = hub.skylight_position()
		ZoneDepth.set_local(0, {})
		if skylight != TunnelRock.at(data["skylight"]) or hub.skylight_position() != skylight:
			problem = "The skylight was lost with the layout: %s, then %s." % [skylight, hub.skylight_position()]
	if hub.get_parent() != null:
		hub.get_parent().remove_child(hub)
	hub.free()
	GameState.rover_zone = str(held["rover_zone"])
	GameState.rover_depth = int(held["rover_depth"])
	GameState.rover_lent = bool(held["rover_lent"])
	GameState.world_seed = int(held["world_seed"])
	GameState.cold_since = (held["cold_since"] as Dictionary).duplicate(true)
	GameState.olympus_markers = (held["olympus_markers"] as Dictionary).duplicate(true)
	ZoneDepth.local_zone = str(held["local_zone"])
	ZoneDepth.local_depth = int(held["local_depth"])
	ZoneDepth.local_layout = (held["local_layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_pending = bool(held["arrive_pending"])
	return problem


func test_a_find_is_taken_host_run_once_a_day_and_only_by_a_player_in_the_zone() -> String:
	var problems: Array[String] = []
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		var pay: Dictionary = OlympusDepth.reward(str(find["kind"]))
		var credits: int = gs.credits
		var ore: int = gs.crystal_ore
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("A player at the farm took a find in the caves.")
		gs.player_places[HOST] = [ZONE, 1]
		var why: String = gs.take_find(str(find["id"]), day, HOST)
		if why != "":
			problems.append("A find was refused: '%s'" % why)
		if gs.credits != credits + int(pay.get("credits", 0)) or gs.crystal_ore != ore + int(pay.get("crystal_ore", 0)):
			problems.append("The reward is not the caves': %s" % [pay])
		if not str(find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, day):
			problems.append("The find was not recorded under the Olympus Mons caves.")
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("A find was taken twice in a day.")
		if gs.take_find(str(find["id"]), day - 1, HOST) == "":
			problems.append("Yesterday's floor was accepted.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_guest_cannot_take_a_find_as_another_player() -> String:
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
	var data: Dictionary = OlympusDepth.layout(farm.world_seed, 1, day)
	var find: Dictionary = (data["finds"] as Array)[0]
	farm.rover_depth = 1
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	var id: String = str(find["id"])
	var credits: int = farm.credits
	var problem: String = ""
	var off: Array = _request(guest, &"take_find", [id, day])
	_until(func() -> bool: return not off.is_empty())
	var spoof: Array = _request(guest, &"take_find", [id, day, HOST])
	_until(func() -> bool: return not spoof.is_empty())
	if off == [""] or spoof == [""] or farm.credits != credits or id in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
		problem = "A guest off the zone, or spoofing the host's id, took a find: %s %s" % [off, spoof]
	GameClock.elapsed_days = held_clock
	FarmCommands.guest = held_guest
	return _finish(problem)


# --- Heat ----------------------------------------------------------------------------

func test_heat_drains_warns_and_runs_out() -> String:
	var problems: Array[String] = []
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if gs.cold_of(HOST) != 0.0:
			problems.append("Heat is used on a farm with nobody in the caves.")
		if _inside(gs) != "":
			return "The rover did not go in."
		if not gs.cold_since.has(HOST):
			return "Driving in did not stamp the heat."
		var start: float = float(gs.cold_since[HOST])
		GameClock.elapsed_days = start + 2.0 * HOUR
		if not is_equal_approx(gs.cold_of(HOST), 2.0 * OlympusDepth.HEAT_PER_HOUR):
			problems.append("Heat does not drain at %f an hour: %f." % [OlympusDepth.HEAT_PER_HOUR, gs.cold_of(HOST)])
		if OlympusDepth.heat_text(gs.cold_of(HOST)) == OlympusDepth.heat_text(OlympusDepth.HEAT_WARN + 1.0):
			problems.append("The warning line is the plain line.")
		GameClock.elapsed_days = start + (OlympusDepth.HEAT_WARN / OlympusDepth.HEAT_PER_HOUR + 0.1) * HOUR
		if gs.cold_of(HOST) < OlympusDepth.HEAT_WARN or OlympusDepth.heat_is_out(gs.cold_of(HOST)):
			problems.append("The warning level is wrong.")
		GameClock.elapsed_days = start + 40.0 * HOUR
		if gs.cold_of(HOST) != OlympusDepth.HEAT_MAX or not OlympusDepth.heat_is_out(gs.cold_of(HOST)):
			problems.append("The heat does not stop at %f." % OlympusDepth.HEAT_MAX)
		if OlympusDepth.heat_used(5.0, 4.0) != 0.0:
			problems.append("A stamp in the future uses heat.")
		var data: Dictionary = OlympusDepth.layout(SEED, 1, GameClock.get_day_index())
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if gs.take_find(str(find["id"]), GameClock.get_day_index(), HOST) != OlympusDepth.heat_out_reply():
			problems.append("A find was taken with the cooling spent.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_heat_overload_loses_trip_finds_and_rewards() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		var start: float = float(gs.cold_since[HOST])
		var credits_before: int = gs.credits
		var ore_before: int = gs.crystal_ore
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var f0: Dictionary = (data["finds"] as Array)[0]
		var f1: Dictionary = (data["finds"] as Array)[1]
		_at_find(gs, data, f0)
		if gs.take_find(str(f0["id"]), day, HOST) != "":
			return "First find was refused."
		_at_find(gs, data, f1)
		if gs.take_find(str(f1["id"]), day, HOST) != "":
			return "Second find was refused."
		if ZoneDepth.taken_today(gs.finds_taken, ZONE, day).size() != 2:
			problems.append("Expected 2 taken finds before overload.")
		if gs.credits <= credits_before and gs.crystal_ore <= ore_before:
			problems.append("The two finds paid nothing, so the takeback is not tested.")
		# Guest calling check_olympus_heat() must do nothing.
		var overload_hours: float = OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR + 0.5
		GameClock.elapsed_days = start + overload_hours * HOUR
		FarmCommands.guest = true
		gs.check_olympus_heat()
		FarmCommands.guest = false
		if ZoneDepth.taken_today(gs.finds_taken, ZONE, day).size() != 2:
			problems.append("Guest must not drop Olympus finds on heat overload.")
		# Host overload takes back the trip's rewards and posts one phone line; the finds stay
		# taken (lost for the day), so they cannot be taken again.
		gs.check_olympus_heat()
		if ZoneDepth.taken_today(gs.finds_taken, ZONE, day).size() != 2:
			problems.append("Lost finds must stay taken: %s" % [ZoneDepth.taken_today(gs.finds_taken, ZONE, day)])
		if gs.take_find(str(f0["id"]), day, HOST) == "":
			problems.append("A find lost to heat was taken again.")
		if gs.credits != credits_before or gs.crystal_ore != ore_before:
			problems.append("Rewards were not taken back on heat overload: credits %d/%d, ore %d/%d." % [
				gs.credits, credits_before, gs.crystal_ore, ore_before])
		var expected_line: String = OlympusDepth.heat_overload_text(2)
		if not expected_line in gs.phone_log:
			problems.append("Expected overload phone line '%s', got %s." % [expected_line, gs.phone_log])
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_finds_kept_when_leaving_olympus_before_heat_overload() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		var start: float = float(gs.cold_since[HOST])
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		var pay: Dictionary = OlympusDepth.reward(str(find["kind"]))
		var credits_before: int = gs.credits
		var ore_before: int = gs.crystal_ore
		_at_find(gs, data, find)
		if gs.take_find(str(find["id"]), day, HOST) != "":
			return "Find was refused."
		# Leave Olympus before heat reaches 100 %.
		GameClock.elapsed_days = start + 2.0 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		# Even after the overload time passes, the banked find and its rewards stay kept.
		var overload_hours: float = OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR + 0.5
		GameClock.elapsed_days = start + overload_hours * HOUR
		gs.check_olympus_heat()
		if not str(find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, day):
			problems.append("Find taken before leaving was lost.")
		if gs.credits != credits_before + int(pay.get("credits", 0)) or gs.crystal_ore != ore_before + int(pay.get("crystal_ore", 0)):
			problems.append("Rewards from a banked Olympus trip were not kept.")
		for line: String in gs.phone_log:
			if line.begins_with("HEAT OVERLOAD:"):
				problems.append("No overload line should post when leaving in time: '%s'." % line)
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_heat_overload_does_not_fire_twice_on_same_trip() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		var start: float = float(gs.cold_since[HOST])
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if gs.take_find(str(find["id"]), day, HOST) != "":
			return "Find was refused."
		var overload_hours: float = OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR + 0.5
		GameClock.elapsed_days = start + overload_hours * HOUR
		gs.check_olympus_heat()
		var credits_after: int = gs.credits
		var ore_after: int = gs.crystal_ore
		# Repeated checks, time ticks, and find attempts on the same trip must not fire again.
		gs.check_olympus_heat()
		gs._on_time_advanced(0.05)
		gs.take_find(str(find["id"]), day, HOST)
		var overload_lines: int = 0
		for line: String in gs.phone_log:
			if line.begins_with("HEAT OVERLOAD:"):
				overload_lines += 1
		if overload_lines != 1:
			problems.append("Expected exactly 1 overload line on the same trip, got %d." % overload_lines)
		if gs.credits != credits_after or gs.crystal_ore != ore_after:
			problems.append("Second overload check changed credits or ore.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_reentry_within_grace_keeps_heat_and_only_new_finds_are_lost() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			gs.free()
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		var start: float = float(gs.cold_since[HOST])
		var credits_before: int = gs.credits
		var ore_before: int = gs.crystal_ore
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var f0: Dictionary = (data["finds"] as Array)[0]
		var f1: Dictionary = (data["finds"] as Array)[1]
		var pay0: Dictionary = OlympusDepth.reward(str(f0["kind"]))
		_at_find(gs, data, f0)
		if gs.take_find(str(f0["id"]), day, HOST) != "":
			gs.free()
			return "First find was refused."
		# Leave Olympus at about 60 % heat (finds banked), then return within the 0.75 h grace.
		var leave_hours: float = 60.0 / OlympusDepth.HEAT_PER_HOUR
		GameClock.elapsed_days = start + leave_hours * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		GameClock.elapsed_days = start + (leave_hours + OlympusDepth.HEAT_GRACE_HOURS * 0.5) * HOUR
		gs._set_place(HOST, ZONE, 0)
		if not is_equal_approx(gs.cold_of(HOST), 60.0):
			problems.append("Re-entry within grace did not resume heat from 60 %%: %f." % gs.cold_of(HOST))
		_at_find(gs, data, f1)
		if gs.take_find(str(f1["id"]), day, HOST) != "":
			gs.free()
			return "Second find was refused."
		var remaining_hours: float = (OlympusDepth.HEAT_MAX - 60.0) / OlympusDepth.HEAT_PER_HOUR + 0.5
		GameClock.elapsed_days += remaining_hours * HOUR
		gs.check_olympus_heat()
		var expected_credits: int = credits_before + int(pay0.get("credits", 0))
		var expected_ore: int = ore_before + int(pay0.get("crystal_ore", 0))
		if gs.credits != expected_credits or gs.crystal_ore != expected_ore:
			problems.append("Only find 1 should be taken back (credits %d/%d, ore %d/%d)." % [
				gs.credits, expected_credits, gs.crystal_ore, expected_ore])
		var expected_line: String = OlympusDepth.heat_overload_text(1)
		if not expected_line in gs.phone_log:
			problems.append("Expected overload phone line '%s', got %s." % [expected_line, gs.phone_log])
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_reentry_after_overload_within_grace_does_not_overload_again() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			gs.free()
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		var start: float = float(gs.cold_since[HOST])
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if gs.take_find(str(find["id"]), day, HOST) != "":
			gs.free()
			return "Find was refused."
		var overload_hours: float = OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR + 0.5
		GameClock.elapsed_days = start + overload_hours * HOUR
		gs.check_olympus_heat()
		var credits_after: int = gs.credits
		var ore_after: int = gs.crystal_ore
		gs._set_place(HOST, ZonePresence.FARM, 0)
		GameClock.elapsed_days += (OlympusDepth.HEAT_GRACE_HOURS * 0.5) * HOUR
		gs._set_place(HOST, ZONE, 0)
		gs.check_olympus_heat()
		var overload_lines: int = 0
		for line: String in gs.phone_log:
			if line.begins_with("HEAT OVERLOAD:"):
				overload_lines += 1
		if overload_lines != 1:
			problems.append("Expected exactly 1 overload line after grace re-entry, got %d." % overload_lines)
		if gs.credits != credits_after or gs.crystal_ore != ore_after:
			problems.append("Grace re-entry after overload changed credits or ore.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_dropping_out_of_olympus_is_the_same_as_leaving() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.0, func() -> String:
		var day: int = GameClock.get_day_index()
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		var pay: Dictionary = OlympusDepth.reward(str(find["kind"]))
		# Case 1: co-op drop (forget_place) below 100 % heat keeps the find's rewards.
		var gs1: GameStateScript = _state()
		if _inside(gs1) != "":
			gs1.free()
			return "The rover did not go in."
		var start1: float = float(gs1.cold_since[HOST])
		var credits1: int = gs1.credits
		var ore1: int = gs1.crystal_ore
		_at_find(gs1, data, find)
		if gs1.take_find(str(find["id"]), day, HOST) != "":
			gs1.free()
			return "Find was refused in case 1."
		GameClock.elapsed_days = start1 + 2.0 * HOUR
		gs1.forget_place(HOST)
		if gs1.credits != credits1 + int(pay.get("credits", 0)) or gs1.crystal_ore != ore1 + int(pay.get("crystal_ore", 0)):
			problems.append("Dropping out below 100 %% heat did not keep the find's rewards.")
		gs1.free()
		# Case 2: co-op drop when heat is already past 100 % (no check_olympus_heat tick) takes rewards back.
		GameClock.elapsed_days = 3.0
		var gs2: GameStateScript = _state()
		if _inside(gs2) != "":
			gs2.free()
			return "The rover did not go in on case 2."
		var start2: float = float(gs2.cold_since[HOST])
		var credits2: int = gs2.credits
		var ore2: int = gs2.crystal_ore
		_at_find(gs2, data, find)
		if gs2.take_find(str(find["id"]), day, HOST) != "":
			gs2.free()
			return "Find was refused in case 2."
		var overload_hours: float = OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR + 0.5
		GameClock.elapsed_days = start2 + overload_hours * HOUR
		gs2.forget_place(HOST)
		if gs2.credits != credits2 or gs2.crystal_ore != ore2:
			problems.append("Dropping out past 100 %% heat did not take back rewards: credits %d/%d, ore %d/%d." % [
				gs2.credits, credits2, gs2.crystal_ore, ore2])
		gs2.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_heat_grace_is_the_zones_own_and_never_carries_between_zones() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var rate: float = OlympusDepth.HEAT_PER_HOUR
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var start: float = float(gs.cold_since[HOST])
		GameClock.elapsed_days = start + 3.0 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		if gs.cold_since.has(HOST):
			problems.append("The heat stamp stayed outside the caves.")
		GameClock.elapsed_days = start + 3.5 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if not is_equal_approx(gs.cold_of(HOST), 3.0 * rate):
			problems.append("A return within the grace did not keep the 3 h of heat: %f." % gs.cold_of(HOST))
		GameClock.elapsed_days = start + 5.0 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		GameClock.elapsed_days = start + 7.0 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if gs.cold_of(HOST) != 0.0:
			problems.append("A return after the grace kept the heat.")
		for other: String in [IceDepth.ZONE, VallesDepth.ZONE]:
			# Another zone, then Olympus within the grace of leaving it: nothing carries over.
			GameClock.elapsed_days += 2.0 * HOUR
			gs._set_place(HOST, other, 0)
			GameClock.elapsed_days += 2.0 * HOUR
			gs._set_place(HOST, ZonePresence.FARM, 0)
			GameClock.elapsed_days += 0.25 * HOUR
			gs._set_place(HOST, ZONE, 0)
			if gs.cold_of(HOST) != 0.0:
				problems.append("Time in %s carried into the Olympus Mons caves: %f." % [other, gs.cold_of(HOST)])
			# And the other way round.
			GameClock.elapsed_days += 2.0 * HOUR
			gs._set_place(HOST, ZonePresence.FARM, 0)
			GameClock.elapsed_days += 0.25 * HOUR
			gs._set_place(HOST, other, 0)
			if gs.cold_of(HOST) != 0.0:
				problems.append("Time in the Olympus Mons caves carried into %s: %f." % [other, gs.cold_of(HOST)])
			GameClock.elapsed_days += 2.0 * HOUR
			gs._set_place(HOST, ZonePresence.FARM, 0)
		# Straight from one to the other: a new stamp.
		GameClock.elapsed_days += 6.0 * HOUR
		gs._set_place(HOST, IceDepth.ZONE, 0)
		GameClock.elapsed_days += 2.0 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if gs.cold_of(HOST) != 0.0:
			problems.append("A direct move between zones kept the stamp.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


# --- Markers and the way back ----------------------------------------------------------

func test_the_back_to_skylight_heading_shows_only_after_a_marker() -> String:
	var problems: Array[String] = []
	var from := Vector3(0.0, 0.0, 30.0)
	var to := Vector3(0.0, 0.0, 0.0)
	if OlympusHub.phone_line(true, false, from, to, "usual") != "usual":
		problems.append("The heading showed without a marker.")
	if OlympusHub.phone_line(false, true, from, to, "usual") != "usual":
		problems.append("The hall under the skylight got a heading.")
	var told: String = OlympusHub.phone_line(true, true, from, to, "usual")
	if not told.begins_with("BACK TO SKYLIGHT:") or not "north" in told or not "30 m" in told:
		problems.append("The heading is wrong: '%s'." % told)
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		gs.rover_depth = 1
		gs.player_places[HOST] = [ZONE, 1]
		if OlympusDepth.has_marker(gs.olympus_markers, HOST, 1, day):
			problems.append("A marker exists before one is left.")
		var heard: Array[int] = [0]
		gs.olympus_changed.connect(func() -> void: heard[0] += 1)
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if gs.place_marker(HOST) == "":
			problems.append("A player off the zone left a marker.")
		gs.player_places[HOST] = [ZONE, 1]
		var why: String = gs.place_marker(HOST)
		if why != "":
			problems.append("The marker was refused: '%s'." % why)
		if not OlympusDepth.has_marker(gs.olympus_markers, HOST, 1, day) or heard[0] != 1:
			problems.append("The marker was not recorded or not announced.")
		if gs.place_marker(HOST) != OlympusDepth.marker_refused_reply():
			problems.append("A second marker on the same depth was accepted.")
		if OlympusDepth.has_marker(gs.olympus_markers, GUEST, 1, day):
			problems.append("The marker is another player's.")
		gs.rover_depth = 0
		gs.player_places[HOST] = [ZONE, 0]
		if gs.place_marker(HOST) == "":
			problems.append("A marker was left in the hall.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- The long drive ------------------------------------------------------------------

func test_the_first_climb_costs_time_and_a_later_one_and_fast_travel_do_not() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.25, func() -> String:
		var gs: GameStateScript = _state()
		var before: float = GameClock.elapsed_days
		if _inside(gs) != "":
			return "The rover did not go in."
		var spent: float = GameClock.elapsed_days - before
		if spent < OlympusDepth.drive_hours(false) * HOUR - 0.0001:
			problems.append("The first climb cost %f days, not %f hours." % [spent, OlympusDepth.drive_hours(false)])
		if not gs.zones_unlocked.has(ZONE):
			problems.append("The first visit did not open fast travel.")
		gs.rover_zone = ""
		gs.rover_lent = false
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		var again_at: float = GameClock.elapsed_days
		if _inside(gs) != "":
			return "The second climb did not go in."
		if GameClock.elapsed_days != again_at:
			problems.append("A later climb cost time.")
		if OlympusDepth.drive_hours(true) != 0.0 or OlympusDepth.drive_hours(false) <= 0.0:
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


func test_a_first_climb_that_would_end_after_the_closing_hour_is_refused() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var one_before_close: float = TunnelRecall.at_hour(4, 2.0) - HOUR
	var run: String = _at(one_before_close, func() -> String:
		var gs: GameStateScript = _state()
		var before: float = GameClock.elapsed_days
		var refused: String = _inside(gs)
		if refused != OlympusDepth.drive_too_late_text():
			problems.append("A first climb an hour before closing was not refused: %s" % refused)
		if GameClock.elapsed_days != before or gs.zones_unlocked.has(ZONE) or gs.rover_lent:
			problems.append("The refused climb still moved the clock, the unlock or the rover.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


# --- The quest -----------------------------------------------------------------------

func test_three_veins_counts_only_new_veins_completes_at_three_and_pays_once() -> String:
	var problems: Array[String] = []
	var quest: Dictionary = {}
	for entry: Dictionary in QuestEngine.quests():
		if str(entry.get("id", "")) == OlympusDepth.QUEST_ID:
			quest = entry
	if quest.is_empty() or QuestEngine.data_problem(quest) != "":
		return "Three Veins is missing or has a data problem."
	var gs: GameStateScript = _state()
	_open_quest(gs, [HOST] as Array[String])
	if not gs.quest_state.has(OlympusDepth.QUEST_ID):
		problems.append("The quest did not open.")
	var fresh: Callable = func() -> int:
		return int(((gs.action_counts[HOST] as Dictionary).get(OlympusDepth.NEW_VEIN, { "count": 0 }) as Dictionary)["count"])
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(HOST, 2)
	if fresh.call() != 1:
		problems.append("Three samples of one vein counted %d, not 1." % fresh.call())
	gs._note_olympus_vein(HOST, 4)
	QuestEngine.update(gs, [HOST] as Array[String])
	if QuestEngine.is_done(gs, OlympusDepth.QUEST_ID, HOST):
		problems.append("Two veins completed the quest.")
	gs._note_olympus_vein(HOST, 0)
	QuestEngine.update(gs, [HOST] as Array[String])
	if not QuestEngine.is_done(gs, OlympusDepth.QUEST_ID, HOST):
		problems.append("Three veins did not complete the quest.")
	var xp: int = gs.lab_xp
	QuestEngine.update(gs, [HOST] as Array[String])
	if gs.lab_xp != xp:
		problems.append("The quest paid twice.")
	gs.free()
	return "\n".join(problems)


func test_three_veins_counts_distinct_veins_across_all_players() -> String:
	var problems: Array[String] = []
	var both: Array[String] = [HOST, GUEST]
	var gs: GameStateScript = _state()
	_open_quest(gs, both)
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(GUEST, 2)  # the same vein, by someone else: not new
	gs._note_olympus_vein(GUEST, 2)
	QuestEngine.update(gs, both)
	if QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
		problems.append("Two players on one vein completed the quest.")
	gs._note_olympus_vein(GUEST, 4)
	QuestEngine.update(gs, both)
	if QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
		problems.append("Two distinct veins completed the quest.")
	gs._note_olympus_vein(HOST, 0)
	QuestEngine.update(gs, both)
	if not QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
		problems.append("Three distinct veins between two players did not complete the quest.")
	gs.free()
	return "\n".join(problems)


func test_forgetting_a_guest_keeps_their_vein_kinds() -> String:
	var gs := _state()
	var alone: Array[String] = [HOST]
	var guest: String = gs.let_in_guest("f".repeat(32), {}, alone)
	var both: Array[String] = [HOST, guest]
	_open_quest(gs, both)
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(guest, 4)
	QuestEngine.update(gs, both)
	gs._forget_a_guest(alone)
	gs._note_olympus_vein(HOST, 4)
	gs._note_olympus_vein(HOST, 2)
	QuestEngine.update(gs, alone)
	var waiting: bool = not gs.action_counts.has(guest) and gs._quest_open(OlympusDepth.QUEST_ID)
	gs._note_olympus_vein(HOST, 0)
	QuestEngine.update(gs, alone)
	var done := QuestEngine.is_done(gs, OlympusDepth.QUEST_ID)
	gs.free()
	return "" if waiting and done else "Forgetting a guest must still leave exactly one new vein to find."


func test_veins_taken_before_the_quest_opens_do_not_count_or_block() -> String:
	var problems: Array[String] = []
	var who: Array[String] = [HOST]
	var gs: GameStateScript = _state()
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(HOST, 0)
	if (gs.action_counts.get(HOST, {}) as Dictionary).has(OlympusDepth.NEW_VEIN):
		problems.append("Veins before the quest opened were counted.")
	_open_quest(gs, who)
	gs._note_olympus_vein(HOST, 2)
	gs._note_olympus_vein(HOST, 2)
	QuestEngine.update(gs, who)
	if QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
		problems.append("Early veins shifted the count: veins 2, 2, 0 completed the quest.")
	gs._note_olympus_vein(HOST, 0)
	gs._note_olympus_vein(HOST, 5)
	QuestEngine.update(gs, who)
	if not QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
		problems.append("Three veins taken after it opened did not complete it.")
	gs.free()
	return "\n".join(problems)


func test_a_mineral_find_counts_its_vein_for_the_player_who_took_it() -> String:
	var problems: Array[String] = []
	var day: int = 7
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var sample: Dictionary = {}
		for find: Dictionary in data["finds"]:
			if str(find["kind"]) == "mineral":
				sample = find
				break
		if sample.is_empty():
			return "Depth 1 has no mineral vein sample today."
		_at_find(gs, data, sample)
		_open_quest(gs, [HOST] as Array[String])
		var why: String = gs.take_find(str(sample["id"]), day, HOST)
		if why != "":
			return "The sample was refused: '%s'." % why
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		if gs.action_count(OlympusDepth.NEW_VEIN, HOST) != 0:
			problems.append("Saving must leave the live sample at risk in the tube.")
		gs._set_place(HOST, ZonePresence.FARM, 0)
		if gs.action_count(OlympusDepth.NEW_VEIN, HOST) != 1:
			problems.append("A safe exit did not bank the sample.")
		gs.free()

		gs = _state()
		why = gs.farm_from_dict(saved)
		if why != "":
			gs.free()
			return "The mid-trip save did not load: " + why
		gs.update_quests_on_load()
		gs._set_place(HOST, ZONE, 1)
		gs._set_place(HOST, ZonePresence.FARM, 0)
		gs.update_quests([HOST], false)
		if gs.action_count(OlympusDepth.NEW_VEIN, HOST) != 1 or gs.quest_state[OlympusDepth.QUEST_ID].shown.get("veins") != 1:
			problems.append("A safe exit after reloading must keep exactly one vein.")
		gs.free()

		gs = _state()
		if _inside(gs) != "":
			return "The second rover did not go in."
		_at_find(gs, data, sample)
		_open_quest(gs, [HOST] as Array[String])
		if gs.take_find(sample.id, day, HOST) != "":
			return "The second farm could not take the sample."
		GameClock.elapsed_days += (OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR + 0.5) * HOUR
		gs.check_olympus_heat()
		gs._set_place(HOST, ZonePresence.FARM, 0)
		var lost: int = sample.vein
		gs._note_olympus_vein(HOST, (lost + 1) % OlympusDepth.VEIN_NAMES.size())
		gs._note_olympus_vein(HOST, (lost + 2) % OlympusDepth.VEIN_NAMES.size())
		gs.update_quests([HOST], false)
		if gs.action_count(OlympusDepth.NEW_VEIN, HOST) != 2 or QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
			problems.append("Two safe kinds and a lost one must leave Three Veins open.")
		gs._note_olympus_vein(HOST, lost)
		gs.update_quests([HOST], false)
		if not QuestEngine.is_done(gs, OlympusDepth.QUEST_ID):
			problems.append("Bringing back the lost kind later should finish Three Veins.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- Save and co-op ------------------------------------------------------------------

func test_the_fields_round_trip_sync_to_a_guest_and_a_late_joiner_and_an_old_save_loads() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var host: GameStateScript = _state()
		if _inside(host) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(host, data, find)
		host.cold_since[HOST] = GameClock.elapsed_days
		if host.take_find(str(find["id"]), day, HOST) != "":
			return "The find was refused."
		if host.place_marker(HOST) != "":
			return "The marker was refused."
		var saved: Dictionary = bytes_to_var(var_to_bytes(host.farm_to_dict()))
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "":
			problems.append("The save did not load.")
		if not str(find["id"]) in ZoneDepth.taken_today(back.finds_taken, ZONE, day):
			problems.append("The taken find was not saved.")
		if not back.zones_unlocked.has(ZONE):
			problems.append("The fast-travel unlock was not saved.")
		if not OlympusDepth.has_marker(back.olympus_markers, HOST, 1, day):
			problems.append("The marker was not saved.")
		# Yesterday's markers are pruned from a load.
		var stale: Dictionary = saved.duplicate(true)
		stale["olympus_markers"] = { "%s:1" % HOST: [day - 1, 3, 3] }
		var later: GameStateScript = _state()
		if later.farm_from_dict(stale) != "" or not later.olympus_markers.is_empty():
			problems.append("A stale marker survived the load.")
		later.free()
		var broken: Dictionary = saved.duplicate(true)
		broken["olympus_markers"] = "nonsense"
		var bad: GameStateScript = _state()
		if bad.farm_from_dict(broken) == "":
			problems.append("A save with broken markers loaded.")
		bad.free()
		# Old saves load: no Olympus anything.
		var old: Dictionary = host.farm_to_dict()
		old.erase("zones_unlocked")
		old.erase("finds_taken")
		old.erase("olympus_markers")
		var fresh: GameStateScript = _state()
		if fresh.farm_from_dict(old) != "" or not ZoneDepth.taken_today(fresh.finds_taken, ZONE, day).is_empty() or not fresh.olympus_markers.is_empty():
			problems.append("A save with no Olympus state did not load clean.")
		fresh.free()
		var in_tube: Dictionary = host.farm_to_dict()
		in_tube["rover_zone"] = ZONE
		var there: GameStateScript = _state()
		if there.farm_from_dict(in_tube) != "" or there.rover_zone != ZONE:
			problems.append("A save with the rover in the caves did not load.")
		there.free()
		# A guest joining sees the taken find and the marker; an update tells it of the next.
		var guest: GameStateScript = _state()
		FarmCommands.guest = true
		guest.local_player_id = GUEST
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("The join was refused.")
		if not str(find["id"]) in ZoneDepth.taken_today(guest.finds_taken, ZONE, day):
			problems.append("A joining guest does not see the taken find.")
		if not OlympusDepth.has_marker(guest.olympus_markers, HOST, 1, day):
			problems.append("A joining guest does not see the marker.")
		FarmCommands.guest = false
		var next: Dictionary = (data["finds"] as Array)[1]
		_at_find(host, data, next)
		host.take_find(str(next["id"]), day, HOST)
		var deeper: Dictionary = OlympusDepth.layout(SEED, 2, day)
		host.rover_depth = 2
		host.player_places[HOST] = [ZONE, 2]
		host.rover_transforms[host.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(deeper["grid"], deeper["start"]))
		var heard: Array[int] = [0, 0]
		guest.finds_changed.connect(func() -> void: heard[0] += 1)
		guest.olympus_changed.connect(func() -> void: heard[1] += 1)
		if host.place_marker(HOST) != "":
			problems.append("The depth 2 marker was refused.")
		FarmCommands.guest = true
		if FarmSync.update(FarmSync.capture(host), guest) != "":
			problems.append("The update was refused.")
		FarmCommands.guest = false
		if not str(next["id"]) in ZoneDepth.taken_today(guest.finds_taken, ZONE, day) or heard[0] < 1:
			problems.append("The guest was not told of the next find (told %d)." % heard[0])
		if not OlympusDepth.has_marker(guest.olympus_markers, HOST, 2, day) or heard[1] < 1:
			problems.append("The guest was not told of the next marker (told %d)." % heard[1])
		host.free()
		back.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)
