extends RefCounted
## Slice 320: on-foot areas. The data, the lever and loot state (and its save), the hazard
## clocks, stamina, and the scene's enter and exit. Every node made is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const TEST_ID: String = "test_area"


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	return farm


## A tiny area with every hazard on: a lever, a door between the spawn and a cache, a ledge.
func _test_area(hazards: Dictionary) -> WalkArea:
	var area := WalkArea.new()
	area.id = TEST_ID
	area.title = "TEST"
	area.rows = PackedStringArray(["#######", "#.....#", "#..#.v#", "#######"])
	area.spawn_cell = Vector2i(1, 1)
	area.hatch_cell = Vector2i(2, 2)
	area.hazards = hazards
	area.levers = [{ "id": "l0", "cell": Vector2i(2, 1), "door": "d0" }]
	area.doors = [{ "id": "d0", "cell": Vector2i(3, 1) }]
	area.caches = [{ "id": "c0", "cell": Vector2i(4, 1), "reward": { "credits": 25 } }]
	area.exit_scene = SceneSwitcher.MINE_SCENE
	return area


func test_the_mine_crawl_is_registered_and_sound() -> String:
	var area: WalkArea = WalkArea.get_area(MineCrawl.ID)
	if area == null or not WalkArea.ids().has(MineCrawl.ID):
		return "The mine crawl must be registered."
	if area.problem() != "":
		return "The mine crawl definition is bad: %s" % area.problem()
	if not area.has_hazard("dark") or area.has_hazard("air") or area.has_hazard("cold") or area.has_hazard("falls"):
		return "The mine crawl has only the dark hazard."
	var state := WalkAreaState.new(area)
	var reach: Dictionary = state.reachable(area.spawn_cell)
	if not reach.has(area.hatch_cell) or not reach.has(area.levers[0]["cell"]):
		return "The hatch and the lever must be reachable from the spawn."
	if reach.has(area.caches[0]["cell"]):
		return "The cache must be behind the closed door."
	return ""


func test_the_lever_opens_the_door_that_blocks_before() -> String:
	var area: WalkArea = WalkArea.get_area(MineCrawl.ID)
	var state := WalkAreaState.new(area)
	var door_cell: Vector2i = area.doors[0]["cell"]
	if state.door_open("d0") or state.passable(door_cell):
		return "The door must block before the lever."
	if state.pull_lever("nope") == "":
		return "An unknown lever must be refused."
	if state.pull_lever("l0") != "":
		return "The lever must pull."
	if not state.door_open("d0") or not state.passable(door_cell):
		return "The pulled lever must open the door."
	if not state.reachable(area.spawn_cell).has(area.caches[0]["cell"]):
		return "The cache must be reachable once the door is open."
	return ""


func test_a_cache_is_looted_once_and_it_survives_a_save() -> String:
	var farm: Node = _farm()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = ""
	var before: int = farm.credits
	if problem == "" and farm.pull_walk_lever(MineCrawl.ID, "l0") != "":
		problem = "The lever must pull."
	if farm.loot_walk_cache(MineCrawl.ID, "c0") != "" or farm.credits != before + 40:
		problem = "The first loot must pay 40 credits."
	if problem == "" and (farm.loot_walk_cache(MineCrawl.ID, "c0") == "" or farm.credits != before + 40):
		problem = "A second loot must give nothing."

	if problem == "":
		var saved: Dictionary = farm.farm_to_dict()
		var other: Node = _farm()
		problem = other.farm_from_dict(saved)
		if problem == "":
			var state: WalkAreaState = other.walk_area_state(MineCrawl.ID)
			if not state.is_looted("c0") or not state.door_open("d0"):
				problem = "The looted cache and the lever must survive a save."
			elif other.loot_walk_cache(MineCrawl.ID, "c0") == "":
				problem = "A loaded save must not loot twice."
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("walk_areas")
			var older: Node = _farm()
			if older.farm_from_dict(old) != "" or older.walk_area_state(MineCrawl.ID).is_looted("c0"):
				problem = "An old save without walk_areas must load with defaults."
			older.free()
		other.free()
	if problem == "":
		var bad: Dictionary = farm.farm_to_dict()
		bad["walk_areas"] = "junk"
		var malformed := _farm()
		if malformed.farm_from_dict(bad) == "":
			problem = "A bad walk_areas must be refused."
		malformed.free()
	farm.walk_areas = {}
	FarmCommands.guest = true
	if problem == "" and farm.pull_walk_lever(MineCrawl.ID, "l0") == "":
		problem = "A guest must not pull a fresh lever."
	farm.walk_areas[MineCrawl.ID] = { "levers": ["l0"], "looted": [] }
	if problem == "" and farm.loot_walk_cache(MineCrawl.ID, "c0") == "":
		problem = "A guest must not loot a fresh reachable cache."
	FarmCommands.guest = held_guest
	farm.free()
	return problem


func test_the_actions_are_host_commands() -> String:
	if not FarmCommands.ACTIONS.has(&"loot_walk_cache") or not FarmCommands.ACTIONS.has(&"pull_walk_lever"):
		return "Lever and loot must be FarmCommands actions."
	if not GameStateScript.SAVED_LATER.has("walk_areas"):
		return "walk_areas must be in SAVED_LATER."
	return ""


func test_each_hazard_flag_only_acts_when_on() -> String:
	for name: String in ["air", "cold", "dark", "falls"]:
		var on: Dictionary = { "air": false, "cold": false, "dark": false, "falls": false }
		on[name] = true
		WalkArea.register(_test_area(on))
		var with_flag := WalkAreaState.new(WalkArea.get_area(TEST_ID))
		WalkArea.register(_test_area({}))
		var without := WalkAreaState.new(WalkArea.get_area(TEST_ID))
		for step: int in 400:
			with_flag.tick_air(1.0)
			with_flag.tick_cold(1.0)
			without.tick_air(1.0)
			without.tick_cold(1.0)
		if with_flag.air_out() != (name == "air") or with_flag.cold_out() != (name == "cold"):
			return "Only the %s hazard may run out when it is on." % name
		if without.air_used_s != 0.0 or without.cold_used_s != 0.0:
			return "Disabled clocks accumulated exposure."
		if without.air_out() or without.cold_out() or without.air_left_s() != -1.0 or without.cold_left_s() != -1.0:
			return "With no flags no clock may run."
		var ledge := Vector2i(5, 2)
		if with_flag.is_fall(ledge) != (name == "falls") or without.is_fall(ledge):
			return "A ledge drops you only when falls is on (%s)." % name
		var lit: float = with_flag.light_reach_m()
		if (lit < without.light_reach_m()) != (name == "dark") or (name == "dark" and lit == without.light_reach_m()):
			return "Only the dark flag shortens the light (%s)." % name
	WalkArea.register(_test_area({}))
	var cold_area := _test_area({ "cold": true })
	WalkArea.register(cold_area)
	var cold := WalkAreaState.new(cold_area)
	cold.tick_cold(10.0)
	cold.rest()
	if cold.cold_left_s() != WalkAreaState.COLD_LIMIT_S:
		return "Resting must reset the cold clock."
	return ""


func test_stamina_drains_refills_and_exhausts() -> String:
	var stamina := Stamina.new()
	if stamina.value != Stamina.MAX or stamina.exhausted or not stamina.tick(0.1, false):
		return "A fresh stamina is full and lets you run."
	stamina.tick(1.0, true)
	if stamina.value >= Stamina.MAX:
		return "Running must drain."
	var after_run: float = stamina.value
	stamina.tick(1.0, false)
	if stamina.value <= after_run:
		return "Rest must refill."
	var climber := Stamina.new()
	climber.tick(1.0, false, true)
	if climber.value >= Stamina.MAX:
		return "Climbing must drain."
	var tired := Stamina.new()
	tired.tick(Stamina.MAX / Stamina.RUN_DRAIN, true)
	if not tired.exhausted or tired.value != 0.0:
		return "Draining the last point must exhaust the walker."
	if tired.tick(1.0, true) or tired.tick(0.5, true) or not tired.exhausted or tired.value != 22.5:
		return "Holding run must recover without running below the threshold."
	if tired.tick(0.5, true) or tired.exhausted or tired.value != Stamina.RECOVER_AT:
		return "The tick reaching the recovery threshold still walks."
	if not tired.tick(0.5, true) or tired.value != Stamina.RECOVER_AT - 10.0:
		return "Held run must resume draining on the next tick."
	return ""


func _scene() -> WalkAreaScene:
	WalkAreaScene.begin(MineCrawl.ID, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 3.0)))
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


func test_entering_and_leaving_keeps_the_rover_as_parked() -> String:
	var held_zone: String = GameState.rover_zone
	var held_depth: int = GameState.rover_depth
	var held_moves: Dictionary = GameState.rover_transforms.duplicate()
	var held_areas: Dictionary = GameState.walk_areas
	# The mine lays out its own floor plan, which would stay for the next test file.
	var held_plan: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var held_arrival: Array = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from, WalkAreaScene.parked_on_entry]
	var parked := Transform3D(Basis(Vector3.UP, 0.75), GameState.TUNNEL_START.origin)
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_depth = 0
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = parked
	var expected := GameState.rover_transforms.duplicate()
	var root := (Engine.get_main_loop() as SceneTree).root
	var mine := (load(SceneSwitcher.MINE_SCENE) as PackedScene).instantiate() as ColonyMine
	root.add_child(mine)
	var live := Transform3D(Basis(Vector3.UP, -1.2), MineCrawl.hub_position())
	expected[GameState.TUNNEL_ROVER] = live
	mine._rover.global_transform = live
	mine._prepare_crawl()
	mine.free()
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	root.add_child(scene)
	var problem: String = ""
	var exits: Array[String] = []
	scene.change_scene = func(path: String) -> void: exits.append(path)
	if not ZoneDepth.arrive_pending or ZoneDepth.arrive_at != live:
		problem = "begin must leave the live rover pose for the scene it returns to."
	elif WalkAreaScene.parked_on_entry != live or GameState.rover_transforms != expected:
		problem = "The host must park the live rover before the crawl records its pose."
	if problem == "" and scene.area.id != MineCrawl.ID:
		problem = "The scene must build the mine crawl."
	if problem == "" and scene.walker.moon != MoonGravity.MARS:
		problem = "The walker must walk at Mars gravity."
	if problem == "" and (scene._hint == null or scene._bar == null or scene._readout.text != "DARK"):
		problem = "The HUD needs a hint, a stamina bar and the DARK readout."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
		scene.use_nearest()
		if exits != [SceneSwitcher.MINE_SCENE]:
			problem = "The hatch must exit to the Colony Mine scene: %s" % [exits]
		elif GameState.rover_zone != MineDepth.ZONE or GameState.rover_transforms != expected:
			problem = "The rover must stay parked at the hatch."
	scene.free()
	mine = (load(SceneSwitcher.MINE_SCENE) as PackedScene).instantiate() as ColonyMine
	root.add_child(mine)
	if mine._rover.global_transform != live or GameState.rover_transforms != expected:
		problem = "The rebuilt mine must use the full live entry transform."
	mine.free()
	# Even with no friend driving, never put a stale arrival inside a wall.
	var wall := TunnelRock.at_in(MineDepth.hub_grid(), Vector2i(10, 14))
	WalkAreaScene.begin(MineCrawl.ID, Transform3D(Basis.IDENTITY, wall))
	mine = (load(SceneSwitcher.MINE_SCENE) as PackedScene).instantiate() as ColonyMine
	root.add_child(mine)
	if mine._rover.global_transform != live:
		problem = "An arrival inside rock must fall back to the parked rover."
	mine.free()
	ZoneDepth.set_local(held_plan[0], held_plan[1], held_plan[2])
	ZoneDepth.arrive_at = held_arrival[0]
	ZoneDepth.arrive_pending = held_arrival[1]
	ZoneDepth.arrive_from = held_arrival[2]
	WalkAreaScene.parked_on_entry = held_arrival[3]
	GameState.rover_zone = held_zone
	GameState.rover_depth = held_depth
	GameState.rover_transforms = held_moves
	GameState.walk_areas = held_areas
	return problem


func test_loading_a_farm_forgets_the_previous_hatch() -> String:
	var held := [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from, WalkAreaScene.area_id, WalkAreaScene.arrive_cell, WalkAreaScene.parked_on_entry]
	var farm: Node = _farm()
	var data: Dictionary = farm.farm_to_dict()
	WalkAreaScene.begin(MineCrawl.ID, Transform3D(Basis.IDENTITY, MineCrawl.hub_position()))
	var problem: String = farm.farm_from_dict(data)
	if ZoneDepth.arrive_pending or ZoneDepth.arrive_from != "":
		problem = "Loading kept the previous farm's hatch."
	farm.free()
	ZoneDepth.arrive_at = held[0]
	ZoneDepth.arrive_pending = held[1]
	ZoneDepth.arrive_from = held[2]
	WalkAreaScene.area_id = held[3]
	WalkAreaScene.arrive_cell = held[4]
	WalkAreaScene.parked_on_entry = held[5]
	return problem


func test_the_scene_door_and_cache_follow_the_state() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_guest: bool = FarmCommands.guest
	var held_credits: int = GameState.credits
	GameState.walk_areas = {}
	FarmCommands.guest = false
	var scene: WalkAreaScene = _scene()
	var problem: String = ""
	var door: Node3D = scene.door_bodies["d0"]
	if not door.visible:
		problem = "The door must show closed before the lever."
	if problem == "":
		GameState.pull_walk_lever(MineCrawl.ID, "l0")
		scene.refresh()
		if door.visible:
			problem = "A pulled lever must open the scene's door."
	if problem == "":
		GameState.loot_walk_cache(MineCrawl.ID, "c0")
		scene.refresh()
		if (scene.cache_nodes["c0"] as Node3D).visible or (scene.cache_clicks["c0"] as Clickable).enabled:
			problem = "A looted cache must go from the scene."
	if problem == "":
		scene.state.air_used_s = 0.0
		scene.walker.position = scene.area.cell_to_world(Vector2i(2, 1))
		scene.tick_hazards(1.0)
		if scene.readout_text() != "DARK":
			problem = "The readout must show only the area's hazards."
	scene.free()
	GameState.walk_areas = held_areas
	GameState.credits = held_credits
	FarmCommands.guest = held_guest
	return problem


func test_pets_stay_home_in_suit_areas() -> String:
	var area := WalkArea.new()
	if not area.allows_pets():
		return "Pets are allowed by default."
	area.hazards["dark"] = true
	if not area.allows_pets():
		return "A dark area needs no suit, so pets stay allowed."
	area.hazards["air"] = true
	if area.allows_pets() or not area.needs_suit():
		return "An air-hazard area needs a suit, so pets must stay home."
	area.hazards["air"] = false
	area.hazards["cold"] = true
	if area.allows_pets():
		return "A cold-hazard area needs a suit, so pets must stay home."
	area.hazards["cold"] = false
	area.pets_allowed = false
	if area.allows_pets():
		return "The flag false must block pets."
	return ""
