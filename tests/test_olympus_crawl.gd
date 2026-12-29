extends RefCounted
## Slice 323: the Olympus vent crawl. The hatch in every hub outline, the framework's puzzles (valves,
## plates, two switches, lever), the whole area solved in order with the air it takes, refills,
## the rare loot and its save, the dark chamber. Every node made is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	return farm


func _area() -> WalkArea:
	return WalkArea.get_area(OlympusCrawl.ID)


func _cell(list: Array, id: String) -> Vector2i:
	for item: Dictionary in list:
		if str(item["id"]) == id:
			return item["cell"]
	return Vector2i(-99, -99)


## The state with every puzzle door solved (the lever pulled, the rest in `solved`).
func _all_open(area: WalkArea) -> WalkAreaState:
	var state := WalkAreaState.new(area)
	state.pull_lever("l0")
	for door_id: String in ["d_steam", "d_plate", "d_pair"]:
		state.solved.append(door_id)
	return state


func _turns(state: WalkAreaState, valve_id: String, count: int) -> void:
	for i: int in count:
		WalkPuzzles.turn_valve(state, valve_id)


func _scene() -> WalkAreaScene:
	WalkAreaScene.begin(OlympusCrawl.ID, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 3.0)))
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


func test_registered_sound_and_its_hazards() -> String:
	var area: WalkArea = _area()
	if area == null or not WalkArea.ids().has(OlympusCrawl.ID):
		return "The Olympus crawl must be registered."
	if area.problem() != "":
		return "The Olympus crawl definition is bad: %s" % area.problem()
	if not area.has_hazard("air") or area.has_hazard("cold") or area.has_hazard("dark") or area.has_hazard("falls"):
		return "The Olympus crawl has only the air hazard."
	if area.pets_allowed or area.allows_pets():
		return "Pets must stay home from the Olympus crawl."
	if area.exit_scene != SceneSwitcher.OLYMPUS_SCENE:
		return "The hatch must lead back to the Olympus caves."
	if area.levels.size() < 3 or area.refills.size() != 3 or area.valves.size() < 3 or area.plates.size() < 3 or area.caches.size() < 4:
		return "The crawl needs 3 levels, 3 refills, 3 valves, 3 plates and 4 caches."
	if area.width() != 30 or area.height() != 30:
		return "The crawl is 30 x 30 cells."
	return ""


func test_the_hub_hatch_cell_is_free_in_every_outline() -> String:
	if not OlympusDepth.LANDING.has_point(OlympusCrawl.HUB_HATCH_CELL):
		return "The hub hatch must be in the landing, which every outline carves."
	var seen: Array[int] = []
	for seed_value: int in 200:
		var variant: int = ZoneDepth.hub_variant(OlympusDepth.ZONE, seed_value)
		if variant in seen:
			continue
		seen.append(variant)
		var grid: PackedStringArray = OlympusDepth.hub_grid_for(seed_value)
		var hatch: Vector2i = OlympusCrawl.HUB_HATCH_CELL
		if grid[hatch.y][hatch.x] != ".":
			return "The hatch cell must be floor in outline %d." % variant
		var plan: Dictionary = OlympusDepth.HUB_PLANS[variant]
		var others: Array[Vector2i] = [plan["hatch"], plan["sign"], plan["skylight"], ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL]
		for other: Vector2i in others:
			if Vector2(hatch - other).length() * TunnelRock.CELL_M <= 3.0:
				return "Something stands within 3 m of the hub hatch in outline %d: %s" % [variant, other]
		# The exit pad (a little north of the up cell) is further off than the up cell itself.
		var spot: Vector3 = TunnelRock.at_in(grid, hatch)
		if Vector2(spot.x, spot.z).distance_to(Vector2(TunnelRock.at_in(grid, ZoneDepth.UP_CELL).x, TunnelRock.at_in(grid, ZoneDepth.UP_CELL).z - 1.4)) <= 3.0:
			return "The hub hatch is too near the exit pad in outline %d." % variant
	if seen.size() < 3:
		return "The test must have seen all three outlines (saw %d)." % seen.size()
	return ""


func test_the_hatch_goes_in_and_back_out() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_arrive: Transform3D = ZoneDepth.arrive_at
	var held_pending: bool = ZoneDepth.arrive_pending
	# Building the hub puts this player in its zone; later tests measure ground from there.
	var held_zone: String = ZoneDepth.local_zone
	var held_id: String = WalkAreaScene.area_id
	var held_depth: int = ZoneDepth.local_depth
	var held_layout: Dictionary = ZoneDepth.local_layout.duplicate(true)
	GameState.walk_areas = {}
	var root := (Engine.get_main_loop() as SceneTree).root
	var hub := (load(SceneSwitcher.OLYMPUS_SCENE) as PackedScene).instantiate() as OlympusHub
	root.add_child(hub)
	var problem: String = ""
	hub._rover.global_position = OlympusCrawl.hub_position()
	if not OlympusCrawl.near_hub_hatch(hub._rover.global_position) or OlympusCrawl.near_hub_hatch(Vector3(60.0, 0.0, 60.0)):
		problem = "near_hub_hatch must hold at the hatch and not far off."
	elif hub._olympus_near().get("kind", "") != OlympusHub.CRAWL:
		problem = "The hub must offer the crawl at the hatch."
	elif hub._hub_verb({ "kind": OlympusHub.CRAWL, "id": "" }) not in ["", "Climb into the vent crawl"]:
		problem = "The hub verb must be 'Climb into the vent crawl'."
	if problem == "":
		var live := Transform3D(Basis(Vector3.UP, 0.4), OlympusCrawl.hub_position())
		hub._rover.global_transform = live
		hub._prepare_crawl()
		if WalkAreaScene.area_id != OlympusCrawl.ID or ZoneDepth.arrive_at != live or not ZoneDepth.arrive_pending or not hub._rover.keep_parked_on_exit:
			problem = "Entering must keep the rover parked and begin the crawl."
	hub.free()
	if problem == "":
		var scene: WalkAreaScene = _scene()
		var exits: Array[String] = []
		scene.change_scene = func(path: String) -> void: exits.append(path)
		scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
		scene.use_nearest()
		if exits != [SceneSwitcher.OLYMPUS_SCENE]:
			problem = "The crawl's hatch must exit to the Olympus scene: %s" % [exits]
		elif scene.area.cell_to_world(scene.area.spawn_cell).distance_to(scene.area.cell_to_world(scene.area.hatch_cell)) > WalkAreaScene.REACH_M:
			problem = "The hatch must be beside the spawn."
		scene.free()
	GameState.walk_areas = held_areas
	ZoneDepth.arrive_at = held_arrive
	ZoneDepth.arrive_pending = held_pending
	ZoneDepth.local_zone = held_zone
	WalkAreaScene.area_id = held_id
	ZoneDepth.local_depth = held_depth
	ZoneDepth.local_layout = held_layout
	return problem


func test_the_lever_door_blocks_the_way_on() -> String:
	var area: WalkArea = _area()
	var state := WalkAreaState.new(area)
	var after: Vector2i = area.ladders[0]["cell"]
	if state.door_open("d_lever") or state.reachable(area.spawn_cell).has(after):
		return "The lever door must block the way to the ladder."
	if state.pull_lever("l0") != "" or not state.door_open("d_lever") or not state.reachable(area.spawn_cell).has(after):
		return "The pulled lever must open the door."
	return ""


func test_the_valves_open_the_steam_door_and_stay_saved() -> String:
	var area: WalkArea = _area()
	var state := WalkAreaState.new(area)
	if state.door_open("d_steam"):
		return "The steam door must start shut."
	WalkPuzzles.turn_valve(state, "v1")
	if state.door_open("d_steam") or int(state.valve_pos["v1"]) != 1:
		return "One wrong valve must leave the door shut."
	WalkPuzzles.turn_valve(state, "v2")
	WalkPuzzles.turn_valve(state, "v2")
	if int(state.valve_pos["v2"]) != 0:
		return "A two-state valve must cycle back to 0."
	if WalkPuzzles.turn_valve(state, "nope") == "":
		return "An unknown valve must be refused."
	var wants: Dictionary = area.valve_doors[0]["want"]
	for safety: int in 20:
		for valve_id: String in wants:
			if int(state.valve_pos.get(valve_id, 0)) != int(wants[valve_id]):
				WalkPuzzles.turn_valve(state, valve_id)
	if not state.door_open("d_steam") or not state.passable(_cell(area.doors, "d_steam")):
		return "The right valves must open the steam door."
	var round_trip := WalkAreaState.new(area, state.to_dict())
	if not round_trip.door_open("d_steam") or int(round_trip.valve_pos.get("v1", -1)) != int(wants["v1"]):
		return "The valve positions and the solved door must survive a save."
	WalkPuzzles.turn_valve(state, "v1")
	if not state.door_open("d_steam"):
		return "A solved door must stay open when a valve is turned away."
	return ""


func test_the_plates_reset_on_a_wrong_step_and_open_on_the_right_order() -> String:
	var area: WalkArea = _area()
	WalkPuzzles.forget(area.id)
	var state := WalkAreaState.new(area)
	var order: Array = area.plate_doors[0]["sequence"]
	var wrong: String = str(order[1])
	var problem: String = ""
	if WalkPuzzles.step_plate(state, wrong) != WalkPuzzles.CLICK_BACK:
		problem = "A wrong first plate must click back."
	elif WalkPuzzles.step_plate(state, str(order[0])) != "" or WalkPuzzles.step_plate(state, str(order[1])) != "":
		problem = "The right plates must be taken in."
	elif WalkPuzzles.step_plate(state, str(order[3])) != WalkPuzzles.CLICK_BACK:
		problem = "A wrong plate mid-way must click back."
	elif WalkPuzzles.step_plate(state, str(order[2])) != WalkPuzzles.CLICK_BACK or state.door_open("d_plate"):
		problem = "A wrong plate must have reset the progress."
	elif WalkPuzzles.step_plate(state, "nope") == "":
		problem = "An unknown plate must be refused."
	if problem == "":
		for plate_id: Variant in order:
			WalkPuzzles.step_plate(state, str(plate_id))
		if not state.door_open("d_plate") or not state.passable(_cell(area.doors, "d_plate")):
			problem = "The right order must open the plate door."
		elif not WalkAreaState.new(area, state.to_dict()).door_open("d_plate"):
			problem = "The solved plate door must be saved."
	WalkPuzzles.forget(area.id)
	return problem


## Review fixes: the first plate again mid-way starts over at one (no click back), and each
## player has their own progress, forgotten when they leave an area.
func test_the_first_plate_restarts_and_progress_is_each_player_s() -> String:
	var area: WalkArea = _area()
	WalkPuzzles.forget(area.id)
	var state := WalkAreaState.new(area)
	var order: Array = area.plate_doors[0]["sequence"]
	var problem: String = ""
	WalkPuzzles.step_plate(state, str(order[0]), "a")
	WalkPuzzles.step_plate(state, str(order[1]), "a")
	if WalkPuzzles.step_plate(state, str(order[0]), "a") != "":
		problem = "The first plate again mid-way must not click back."
	elif WalkPuzzles.step_plate(state, str(order[1]), "a") != "" or WalkPuzzles.step_plate(state, str(order[2]), "a") != "":
		problem = "After the first plate again the sequence must go on from two."
	elif WalkPuzzles.step_plate(state, str(order[1]), "b") != WalkPuzzles.CLICK_BACK:
		problem = "Another player's plates must not carry this one's progress."
	if problem == "":
		WalkPuzzles.forget_player("a")
		if WalkPuzzles.step_plate(state, str(order[3]), "a") != WalkPuzzles.CLICK_BACK or state.door_open("d_plate"):
			problem = "A player who left must start the plates over."
	if problem == "":
		for plate_id: Variant in order:
			WalkPuzzles.step_plate(state, str(plate_id), "a")
		if not state.door_open("d_plate"):
			problem = "One player's whole sequence must open the door."
	WalkPuzzles.forget(area.id)
	return problem


func test_two_switches_solo_must_fit_the_hold() -> String:
	var area: WalkArea = _area()
	WalkPuzzles.forget(area.id)
	var state := _all_open(area)
	state.solved.erase("d_pair")
	var run_s: float = WalkPuzzles.switch_run_s(state, "d_pair", PhobosWalker.SPEED_MPS)
	var problem: String = ""
	if run_s >= WalkPuzzles.HOLD_S:
		problem = "One run between the two switches (%.1f s) must fit in the hold (%.1f s)." % [run_s, WalkPuzzles.HOLD_S]
	elif WalkPuzzles.pull_switch(state, "s1", 0.0) != "" or state.door_open("d_pair"):
		problem = "One switch alone must not open the door."
	elif WalkPuzzles.pull_switch(state, "s2", 5.0) != "" or not state.door_open("d_pair"):
		problem = "Both switches within the hold must open the door."
	if problem == "":
		WalkPuzzles.forget(area.id)
		var late := _all_open(area)
		late.solved.erase("d_pair")
		WalkPuzzles.pull_switch(late, "s1", 0.0)
		WalkPuzzles.pull_switch(late, "s2", WalkPuzzles.HOLD_S + 2.0)
		if late.door_open("d_pair"):
			problem = "A switch let go must not count."
	WalkPuzzles.forget(area.id)
	return problem


## Every puzzle in order, with the air each leg between refill stations takes at the walking pace.
## BFS shortest path, 2 m cells, 4 m/s: the whole tour is about 160 s against a limit of 75 s a visit.
## The worst leg between refill stations (R1 to R2, about 73 s) fits, and the tour is more than twice the
## limit, so two refills are a must.
func test_the_area_is_solvable_in_order_and_each_air_leg_fits() -> String:
	var area: WalkArea = _area()
	WalkPuzzles.forget(area.id)
	var state := WalkAreaState.new(area)
	var c3: Vector2i = area.cache_in("c3")["cell"]
	var stages: Array[Dictionary] = []
	stages.append({ "name": "R1", "to": _cell(area.refills, "r1"), "refill": true })
	stages.append({ "name": "lever", "to": _cell(area.levers, "l0"), "do": func() -> void: state.pull_lever("l0") })
	stages.append({ "name": "c0", "to": area.cache_in("c0")["cell"] })
	stages.append({ "name": "ladder A", "to": area.ladder_in("down_a")["to_cell"] })
	for valve: Dictionary in area.valves:
		var turns: int = int(area.valve_doors[0]["want"][valve["id"]])
		stages.append({ "name": "valve " + str(valve["id"]), "to": valve["cell"], "do": _turns.bind(state, str(valve["id"]), turns) })
	stages.append({ "name": "R2", "to": _cell(area.refills, "r2"), "refill": true })
	for plate_id: Variant in area.plate_doors[0]["sequence"]:
		stages.append({ "name": "plate " + str(plate_id), "to": _cell(area.plates, str(plate_id)), "do": func() -> void: WalkPuzzles.step_plate(state, str(plate_id)) })
	stages.append({ "name": "c1", "to": area.cache_in("c1")["cell"] })
	stages.append({ "name": "ladder B", "to": area.ladder_in("down_b")["to_cell"] })
	stages.append({ "name": "R3", "to": _cell(area.refills, "r3"), "refill": true })
	stages.append({ "name": "c2", "to": area.cache_in("c2")["cell"] })
	stages.append({ "name": "s1", "to": _cell(area.pair_switches, "s1"), "do": func() -> void: WalkPuzzles.pull_switch(state, "s1", 0.0) })
	stages.append({ "name": "s2", "to": _cell(area.pair_switches, "s2"), "before": func() -> bool: return not state.reachable(area.spawn_cell).has(c3), "do": func() -> void: WalkPuzzles.pull_switch(state, "s2", 4.0) })
	stages.append({ "name": "c3", "to": c3 })
	if state.reachable(area.spawn_cell).has(c3):
		return "The final cache must be unreachable before the doors."
	var at: Vector2i = area.spawn_cell
	var leg: int = 0
	var total: int = 0
	var worst: float = 0.0
	var limit: float = state.air_limit_s()
	var per_cell_s: float = WalkArea.CELL_M / PhobosWalker.SPEED_MPS
	for stage: Dictionary in stages:
		if stage.has("before") and not (stage["before"] as Callable).call():
			return "The final cache must still be unreachable before the last door (%s)." % stage["name"]
		var count: int = WalkPuzzles.steps(state, at, stage["to"])
		if count < 0:
			return "Stage '%s' cannot be reached in order." % stage["name"]
		leg += count
		total += count
		at = stage["to"]
		if stage.has("do"):
			(stage["do"] as Callable).call()
		if stage.get("refill", false):
			worst = maxf(worst, float(leg) * per_cell_s)
			leg = 0
	worst = maxf(worst, float(leg) * per_cell_s)
	WalkPuzzles.forget(area.id)
	if not state.reachable(area.spawn_cell).has(c3):
		return "The final cache must be reachable once every door is open."
	if worst > limit:
		return "A leg between refills takes %.0f s, over the air limit of %.0f s." % [worst, limit]
	if float(total) * per_cell_s <= limit * 2.0:
		return "The tour (%.0f s) must need at least two refills (limit %.0f s)." % [float(total) * per_cell_s, limit]
	return ""


func test_air_refills_reset_the_clock_at_most_three_times() -> String:
	var area: WalkArea = _area()
	var state := WalkAreaState.new(area)
	state.air_used_s = 60.0
	if state.air_left_s() != state.air_limit_s() - 60.0:
		return "The air left must follow the area's own limit."
	for i: int in WalkAreaState.REFILL_USES:
		state.air_used_s = 50.0
		if state.use_refill() != "" or state.air_used_s != 0.0:
			return "Refill %d must reset the air." % (i + 1)
	if state.refills_left() != 0:
		return "Three refills must use the station up."
	state.air_used_s = 50.0
	if state.use_refill() != "Empty" or state.air_used_s != 50.0:
		return "A fourth refill must say Empty and leave the air."
	var held_areas: Dictionary = GameState.walk_areas
	GameState.walk_areas = {}
	var scene: WalkAreaScene = _scene()
	var problem: String = ""
	if not scene.readout_text().contains("AIR 75 s") or not scene.readout_text().contains("REFILLS 3"):
		problem = "The readout must show the air and the refills left: %s" % scene.readout_text()
	else:
		scene.state.air_used_s = 30.0
		scene.walker.global_position = area.cell_to_world(_cell(area.refills, "r1"))
		scene.use_nearest()
		if scene.state.air_used_s != 0.0 or not scene.readout_text().contains("REFILLS 2"):
			problem = "E at a station must refill and show the refills left: %s" % scene.readout_text()
	scene.free()
	GameState.walk_areas = held_areas
	return problem


func test_running_out_of_air_leaves_once_to_the_olympus_scene() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	GameState.walk_areas = {}
	var scene: WalkAreaScene = _scene()
	var exits: Array[String] = []
	scene.change_scene = func(path: String) -> void: exits.append(path)
	scene.state.air_used_s = scene.state.air_limit_s() + 1.0
	scene.tick_hazards(0.1)
	scene.tick_hazards(0.1)
	var problem: String = ""
	if exits != [SceneSwitcher.OLYMPUS_SCENE]:
		problem = "Out of air must leave once to the Olympus scene: %s" % [exits]
	scene.free()
	GameState.walk_areas = held_areas
	return problem


func test_the_dark_chamber_shortens_the_torch_and_the_ambient() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	GameState.walk_areas = {}
	var scene: WalkAreaScene = _scene()
	var area: WalkArea = scene.area
	var problem: String = ""
	var inside := Vector2i(OlympusCrawl.DARK_CHAMBER.position.x + 2, OlympusCrawl.DARK_CHAMBER.position.y + 1)
	if not area.is_dark_cell(inside) or area.is_dark_cell(area.spawn_cell):
		problem = "Only the chamber's cells are dark."
	else:
		scene.walker.global_position = area.cell_to_world(inside)
		scene.track_cell()
		var dim: float = scene._env.ambient_light_energy
		if scene._torch.omni_range != WalkAreaState.DARK_TORCH_M:
			problem = "The torch must reach only DARK_TORCH_M in the chamber."
		scene.walker.global_position = area.cell_to_world(area.spawn_cell)
		scene.track_cell()
		if problem == "" and (scene._torch.omni_range != WalkAreaState.LIT_TORCH_M or scene._env.ambient_light_energy <= dim):
			problem = "Out of the chamber the torch and the ambient must come back."
	# The XP hook pays through slice 319's skills: every id the crawl uses must exist.
	for skill_id: String in ["spelunking", "navigation", "suit_ops", "bypass", "electrics", "scavenging", "archaeology"]:
		if problem == "" and not GameState.skill_ids().has(skill_id):
			problem = "Skill %s is missing from data/skills.json." % skill_id
	if problem == "":
		var xp_before: int = GameState.skill_xp("spelunking", GameState.local_player_id)
		scene._skill_xp("spelunking", 1)
		if GameState.skill_xp("spelunking", GameState.local_player_id) != xp_before + 1:
			problem = "A level entered must give Spelunking one XP."
	scene.free()
	GameState.walk_areas = held_areas
	return problem


## Review fix: the pressure controller is the OIRM contract's standard; finding it closes a
## complete contract as buying it does, with no money taken.
func test_finding_the_contract_standard_fulfils_the_contract() -> String:
	var area: WalkArea = _area()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = _farm()
	farm.walk_areas[area.id] = _all_open(area).to_dict()
	farm.contract_state = "complete"
	var before: int = farm.credits
	var problem: String = ""
	if farm.contract_standard_id() != "pressure_controller":
		problem = "The contract standard must be the pressure controller."
	elif farm.loot_walk_cache(area.id, "c1") != "":
		problem = "The mid cache must loot."
	elif not farm.owned_standards.has("pressure_controller"):
		problem = "The mid cache must grant the pressure controller."
	elif farm.contract_state != "fulfilled":
		problem = "Finding the contract standard must fulfil the contract, got '%s'." % farm.contract_state
	elif farm.credits != before + 90:
		problem = "Finding it must cost nothing (only the 90 credits paid)."
	farm.free()
	FarmCommands.guest = held_guest
	return problem


func test_the_rare_loot_is_granted_once_and_falls_back_to_credits() -> String:
	var area: WalkArea = _area()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = _farm()
	var open := _all_open(area)
	farm.walk_areas[area.id] = open.to_dict()
	var problem: String = ""
	var before: int = farm.credits
	if farm.loot_walk_cache(area.id, "c1") != "" or farm.credits != before + 90:
		problem = "The mid cache must pay 90 credits."
	elif not farm.owned_standards.has("pressure_controller"):
		problem = "The mid cache must grant the pressure controller."
	elif int(farm.decor_found.get("decor_basalt_vase", 0)) != 1:
		problem = "The mid cache must add its decor."
	elif farm.loot_walk_cache(area.id, "c1") == "" or farm.credits != before + 90:
		problem = "A second loot must give nothing."
	if problem == "":
		var price: int = farm.standard_price_credits("rubidium_reference")
		farm.owned_standards["rubidium_reference"] = 0
		before = farm.credits
		if farm.loot_walk_cache(area.id, "c3") != "" or farm.credits != before + 250 + price:
			problem = "A standard already owned must refund its price on top of the 250 credits (%d)." % price
	if problem == "":
		var fresh: Node = _farm()
		fresh.walk_areas[area.id] = open.to_dict()
		if fresh.loot_walk_cache(area.id, "c3") != "" or not fresh.owned_standards.has("rubidium_reference"):
			problem = "The final cache must grant the rubidium reference."
		fresh.free()
	if problem == "":
		var saved: Dictionary = farm.farm_to_dict()
		var other: Node = _farm()
		problem = other.farm_from_dict(saved)
		if problem == "" and (not other.walk_area_state(area.id).is_looted("c1") or int(other.decor_found.get("decor_basalt_vase", 0)) != 1 or not other.walk_area_state(area.id).door_open("d_steam")):
			problem = "The loot, the decor and the solved doors must survive a save."
		other.free()
	if problem == "":
		var old: Dictionary = farm.farm_to_dict().duplicate(true)
		old.erase("decor_found")
		var older: Node = _farm()
		if older.farm_from_dict(old) != "" or not older.decor_found.is_empty():
			problem = "An old save without decor_found must load with defaults."
		older.free()
	if problem == "":
		var bad: Dictionary = farm.farm_to_dict().duplicate(true)
		bad["decor_found"] = "junk"
		var malformed: Node = _farm()
		if malformed.farm_from_dict(bad) == "":
			problem = "A bad decor_found must be refused."
		malformed.free()
	farm.free()
	FarmCommands.guest = held_guest
	return problem


func test_spare_standard_uses_the_finders_coupon() -> String:
	var area := _area()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem := ""
	for holder: String in [GameState.HOST_PLAYER_ID, "player_2"]:
		var farm: Node = _farm()
		farm.walk_areas[area.id] = _all_open(area).to_dict()
		farm.contract_state = "fulfilled"
		farm.owned_standards["pressure_controller"] = 0
		farm.give_one_use(GameState.ONE_USE_DISCOUNT, holder)
		var price: int = farm.standard_price_credits("pressure_controller", "player_2")
		var before: int = farm.credits
		if price == farm.standard_price_credits("pressure_controller", GameState.HOST_PLAYER_ID):
			problem = "The two prices should differ."
		elif farm.loot_walk_cache(area.id, "c1", "player_2") != "" or farm.credits != before + 90 + price:
			problem = "Wrong spare refund with the coupon held by " + holder
		elif farm.one_use_count(GameState.ONE_USE_DISCOUNT, holder) != 1:
			problem = "The spare spent the coupon."
		farm.free()
	FarmCommands.guest = held_guest
	return problem


func test_the_final_cache_carries_the_rare_find_and_the_best_pay() -> String:
	var area: WalkArea = _area()
	var credits: Array[int] = []
	for cache: Dictionary in area.caches:
		credits.append(int(cache["reward"]["credits"]))
	for i: int in range(1, credits.size()):
		if credits[i] <= credits[i - 1]:
			return "The cache credits must scale up with the depth: %s" % [credits]
	if str(area.caches[-1]["reward"].get("find", "")) != "pet_rare":
		return "The final cache must carry the rare-find hook."
	var rare: int = 0
	for cache: Dictionary in area.caches:
		for standard_id: Variant in cache["reward"].get("standards", []):
			rare += 1
			if not standard_id in ["pressure_controller", "rubidium_reference"]:
				return "Only the two tier-3 standards are rare finds here."
	return "" if rare >= 2 else "The final cache and one mid cache each grant a rare standard."


func test_a_ladder_climb_is_not_a_speed_violation() -> String:
	var area: WalkArea = WalkArea.get_area(OlympusCrawl.ID)
	var ladder: Dictionary = area.ladders[0]
	var from_at: Vector3 = area.cell_to_world(ladder["cell"])
	var to_at: Vector3 = area.cell_to_world(ladder["to_cell"])
	if not area.is_ladder_jump(from_at, to_at):
		return "A climb from one end of a ladder to the other must be allowed."
	if area.is_ladder_jump(from_at, from_at + Vector3(4.0, 0.0, 4.0)):
		return "A jump that is not a ladder must not be allowed."
	return ""
