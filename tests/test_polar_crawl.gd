extends RefCounted
## The Polar Caps' buried drill hut (PolarCrawl): the hatch in every hub outline, the order the doors
## open in, the thermometer string and its code, the caches, the notes, the save and the co-op entry.
## Every node made is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WALK_MPS: float = 4.0


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	return farm


## Runs `body` on a fresh farm that is the host, and frees it.
func _as_host(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = _farm()
	var problem: String = body.call(farm)
	farm.free()
	FarmCommands.guest = held_guest
	return problem


func _area() -> WalkArea:
	return WalkArea.get_area(PolarCrawl.ID)


func _scene() -> WalkAreaScene:
	WalkAreaScene.begin(PolarCrawl.ID, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 3.0)))
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


## The hut's states in the only order its doors open: shut, thawed, powered, unlocked.
func _stages() -> Array[WalkAreaState]:
	var out: Array[WalkAreaState] = []
	for stage: int in 4:
		var state := WalkAreaState.new(_area())
		if stage >= 1:
			state.carrying = true
			state.thaw("d_frost")
		if stage >= 2:
			state.throw_breaker("generator")
		if stage >= 3:
			state.enter_code("kp_locker", PolarCrawl.KEYPAD_CODE)
		out.append(state)
	return out


## How far reading `index` is from the least-squares line through all the others, °C.
func _off_the_line(index: int) -> float:
	var n: float = 0.0
	var sx: float = 0.0
	var sy: float = 0.0
	var sxx: float = 0.0
	var sxy: float = 0.0
	for other: int in PolarCrawl.READINGS.size():
		if other == index:
			continue
		var x: float = PolarCrawl.READINGS[other][0]
		var y: float = PolarCrawl.READINGS[other][1]
		n += 1.0
		sx += x
		sy += y
		sxx += x * x
		sxy += x * y
	var slope: float = (n * sxy - sx * sy) / (n * sxx - sx * sx)
	var start: float = (sy - slope * sx) / n
	return absf(float(PolarCrawl.READINGS[index][1]) - (start + slope * float(PolarCrawl.READINGS[index][0])))


func test_registered_sound_and_cold() -> String:
	var area: WalkArea = _area()
	if area == null or not WalkArea.ids().has(PolarCrawl.ID):
		return "The drill hut must be registered."
	if area.problem() != "":
		return "The drill hut is bad: %s" % area.problem()
	if area.hazards != { "air": false, "cold": true, "dark": false, "falls": false } or not area.needs_suit() or area.allows_pets():
		return "The hut is cold and nothing else, so it needs a suit and pets stay home."
	if area.hub_place != PolarDepth.ZONE or area.exit_scene != SceneSwitcher.POLAR_SCENE:
		return "The hut hangs off the Polar Caps and exits to them."
	if area.logs.size() != 4 or area.caches.size() != 3:
		return "The hut has four notes and three caches."
	return ""


func test_the_hatch_is_clear_in_every_outline() -> String:
	var cell: Vector2i = PolarCrawl.HUB_HATCH_CELL
	var seen: Array[int] = []
	for world_seed: int in 200:
		var variant: int = ZoneDepth.hub_variant(PolarDepth.ZONE, world_seed)
		if variant in seen:
			continue
		seen.append(variant)
		var grid: PackedStringArray = PolarDepth.hub_grid_for(world_seed)
		if grid[cell.y][cell.x] != ".":
			return "The hatch cell must be floor in outline %d." % variant
		var plan: Dictionary = PolarDepth.plan_for(world_seed)
		# The rover's reach is ZoneDepth.REACH_M, so nothing else may be in reach from the hatch itself.
		for other: Vector2i in [plan["hatch"], plan["sign"], plan["centre"], Camp.CELLS[PolarDepth.ZONE], ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL]:
			if Vector2(cell - other).length() * TunnelRock.CELL_M <= ZoneDepth.REACH_M:
				return "Outline %d: %s is in reach of the hut's hatch." % [variant, other]
		for entry: Array in plan["spires"] + plan["layers"]:
			if Vector2(cell - (entry[0] as Vector2i)).length() < 2.0:
				return "Outline %d: the ice at %s crowds the hut's hatch." % [variant, entry[0]]
		if not ZoneScatter.zone_keep_clear(PolarDepth.ZONE, 0, {}, world_seed, 1).has(cell):
			return "Outline %d: scatter may stand on the hut's hatch." % variant
	if seen.size() != PolarDepth.HUB_PLANS.size():
		return "The test must see every outline, saw %s." % [seen]
	if not PolarCrawl.near_hub_hatch(PolarCrawl.hub_position()) or PolarCrawl.near_hub_hatch(PolarCrawl.hub_position() + Vector3(20.0, 0.0, 0.0)):
		return "The hatch check must hold at the hatch only."
	return ""


func test_the_hub_offers_the_hut_only_to_a_parked_rover() -> String:
	var held_arrive: Transform3D = ZoneDepth.arrive_at
	var held_pending: bool = ZoneDepth.arrive_pending
	var held_from: String = ZoneDepth.arrive_from
	var held_id: String = WalkAreaScene.area_id
	# Building the hub puts this player in its zone; later tests measure ground from there.
	var held_zone: String = ZoneDepth.local_zone
	var held_depth: int = ZoneDepth.local_depth
	var held_layout: Dictionary = ZoneDepth.local_layout.duplicate(true)
	ZoneDepth.local_depth = 0
	ZoneDepth.local_layout = {}
	var hub := (load(SceneSwitcher.POLAR_SCENE) as PackedScene).instantiate() as PolarHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var problem: String = ""
	var crawl: Dictionary = { "kind": PolarHub.CRAWL, "id": "" }
	hub._rover.global_position = PolarCrawl.hub_position()
	if hub._polar_near() != crawl:
		problem = "The hub must offer the hut at its hatch, got %s." % [hub._polar_near()]
	elif not hub._rover.is_stopped() or hub._crawl_problem() != "" or hub._hub_verb(crawl) == "":
		problem = "A parked rover may be left for the hut."
	hub._rover.global_position = PolarCrawl.hub_position() + Vector3(-9.0, 0.0, 0.0)
	if problem == "" and hub._polar_near() == crawl:
		problem = "The hub must not offer the hut away from its hatch."
	if problem == "":
		var live := Transform3D(Basis(Vector3.UP, 0.4), PolarCrawl.hub_position())
		hub._rover.global_transform = live
		hub._prepare_crawl()
		if WalkAreaScene.area_id != PolarCrawl.ID or ZoneDepth.arrive_at != live or not ZoneDepth.arrive_pending or not hub._rover.keep_parked_on_exit:
			problem = "Going down must keep the rover parked where it is."
	if problem == "":
		hub._rover._speed_mps = 2.0
		if hub._rover.is_stopped():
			problem = "Setup: the rover should be moving."
		elif hub._crawl_problem() == "" or hub._hub_verb(crawl) != "":
			problem = "A moving rover must be parked first."
	hub.free()
	ZoneDepth.local_zone = held_zone
	ZoneDepth.local_depth = held_depth
	ZoneDepth.local_layout = held_layout
	ZoneDepth.arrive_at = held_arrive
	ZoneDepth.arrive_pending = held_pending
	ZoneDepth.arrive_from = held_from
	WalkAreaScene.area_id = held_id
	return problem


func test_everything_opens_in_order() -> String:
	var area: WalkArea = _area()
	var stages: Array[WalkAreaState] = _stages()
	# What each stage adds: a cache, note, breaker, keypad or piece, by its cell.
	var first_at: Dictionary = {
		"heater": 0, "hut_bunk_notice": 0,
		"generator": 1, "hut_generator_log": 1, "c0": 1,
		"hut_core_store": 2, "core_rack": 2, "c1": 2, "borehole": 2, "hut_string_log": 2, "kp_locker": 2,
		"c2": 3,
	}
	var cells: Dictionary = {}
	for list: Array in [area.pieces, area.logs, area.breakers, area.keypads, area.caches]:
		for entry: Dictionary in list:
			cells[str(entry["id"])] = entry["cell"]
	if cells.size() != first_at.size():
		return "The test must know every part of the hut: %s." % [cells.keys()]
	for stage: int in stages.size():
		var reach: Dictionary = stages[stage].reachable(area.spawn_cell)
		for id: String in first_at:
			if reach.has(cells[id]) != (stage >= int(first_at[id])):
				return "Stage %d: '%s' should %sbe in reach." % [stage, id, "" if stage >= int(first_at[id]) else "not "]
	return ""


## Nobody can be shut in: from any cell a walker can get to, at any stage, the hatch can be reached.
func test_the_way_out_is_always_open() -> String:
	var area: WalkArea = _area()
	for state: WalkAreaState in _stages():
		for cell: Vector2i in state.reachable(area.spawn_cell):
			if not state.reachable(cell).has(area.hatch_cell):
				return "From %s there is no way back to the hatch." % cell
	return ""


## A tour of everything, walked, leaves most of the suit's warmth for reading and wrong turns.
func test_the_cold_leaves_time_to_think() -> String:
	var area: WalkArea = _area()
	var state: WalkAreaState = _stages()[3]
	var stops: Array[Vector2i] = [area.spawn_cell]
	for id: String in ["hut_bunk_notice", "heater"]:
		stops.append(area.piece_in(id)["cell"] if not area.piece_in(id).is_empty() else area.log_in(id)["cell"])
	stops.append_array([area.log_in("hut_generator_log")["cell"], area.breaker_in("generator")["cell"], area.cache_in("c0")["cell"],
			area.log_in("hut_core_store")["cell"], area.cache_in("c1")["cell"], area.log_in("hut_string_log")["cell"],
			area.keypad_in("kp_locker")["cell"], area.cache_in("c2")["cell"], area.hatch_cell])
	var steps: int = 0
	for index: int in stops.size() - 1:
		var leg: int = _steps(state, stops[index], stops[index + 1])
		if leg < 0:
			return "There is no way from %s to %s." % [stops[index], stops[index + 1]]
		steps += leg
	var walk_s: float = float(steps) * WalkArea.CELL_M / WALK_MPS + WalkAreaState.THAW_S
	if walk_s > WalkAreaState.COLD_LIMIT_S * 0.4:
		return "The whole tour takes %.0f s of the %.0f s the suit stays warm." % [walk_s, WalkAreaState.COLD_LIMIT_S]
	return ""


func _steps(state: WalkAreaState, from: Vector2i, to: Vector2i) -> int:
	var far: Dictionary = { from: 0 }
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_front()
		if at == to:
			return far[at]
		var next: Array[Vector2i] = [at + Vector2i.LEFT, at + Vector2i.RIGHT, at + Vector2i.UP, at + Vector2i.DOWN]
		for ladder: Dictionary in state.area.ladders:
			if ladder["cell"] == at:
				next.append(ladder["to_cell"])
		for cell: Vector2i in next:
			if not far.has(cell) and state.passable(cell):
				far[cell] = int(far[at]) + 1
				todo.append(cell)
	return -1


## The code follows from the readings: the suspect sensor is the one furthest from a straight line
## through the others, by a clear margin, and its tag is the code. It is not at an end of the string,
## where there would be a neighbor on one side only.
func test_the_code_follows_from_the_readings() -> String:
	var off: Array[float] = []
	for index: int in PolarCrawl.READINGS.size():
		off.append(_off_the_line(index))
	var worst: int = off.find(off.max())
	var rest: Array[float] = off.duplicate()
	rest.remove_at(worst)
	if off[worst] < 2.0 * float(rest.max()):
		return "The odd sensor must stand out: %.2f against %.2f." % [off[worst], rest.max()]
	if "%04d" % int(PolarCrawl.READINGS[worst][0]) != PolarCrawl.KEYPAD_CODE:
		return "The code must be the odd sensor's tag, %04d." % int(PolarCrawl.READINGS[worst][0])
	if worst == 0 or worst == off.size() - 1:
		return "The odd sensor needs a neighbor above and below."
	# Without it, the ice warms with every step down, as the note in the core store says.
	var last: float = -INF
	for index: int in PolarCrawl.READINGS.size():
		if index == worst:
			continue
		if float(PolarCrawl.READINGS[index][1]) <= last:
			return "The other sensors must read warmer with depth."
		last = PolarCrawl.READINGS[index][1]
	return ""


func test_the_note_gives_every_reading_and_no_note_gives_the_answer() -> String:
	var line := RegEx.create_from_string("(?m)^(\\d{4}) m: (−?)(\\d+\\.\\d) °C$")
	var found: Array = []
	for hit: RegExMatch in line.search_all(str(ColonyRuin.log_entry("hut_string_log").get("text", ""))):
		found.append([int(hit.get_string(1)), hit.get_string(3).to_float() * (-1.0 if hit.get_string(2) != "" else 1.0)])
	if found.size() != PolarCrawl.READINGS.size():
		return "The note must give all %d readings, gives %d." % [PolarCrawl.READINGS.size(), found.size()]
	for index: int in found.size():
		if found[index][0] != PolarCrawl.READINGS[index][0] or not is_equal_approx(found[index][1], PolarCrawl.READINGS[index][1]):
			return "The note says %s, the hut %s." % [found[index], PolarCrawl.READINGS[index]]
	for entry: Dictionary in _area().logs:
		var log_entry: Dictionary = ColonyRuin.log_entry(str(entry["id"]))
		if str(log_entry.get("title", "")) == "" or str(log_entry.get("text", "")) == "":
			return "The note '%s' has no text." % entry["id"]
		if entry["id"] != "hut_string_log" and str(log_entry["text"]).contains(str(int(PolarCrawl.KEYPAD_CODE))):
			return "The note '%s' gives the code away." % entry["id"]
	return ""


func test_the_keypad_takes_the_code_and_no_near_miss() -> String:
	return _as_host(func(farm: Node) -> String:
		farm.walk_areas[PolarCrawl.ID] = _stages()[1].to_dict()
		if farm.enter_walk_keypad(PolarCrawl.ID, "kp_locker", PolarCrawl.KEYPAD_CODE) == "":
			return "Without the generator the keypad is out of reach and dead."
		if farm.throw_walk_breaker(PolarCrawl.ID, "generator") != "":
			return "The generator's breaker must hold."
		var misses: Array[String] = ["260", " 0260", "0261", "2600", "0000", ""]
		for reading: Array in PolarCrawl.READINGS:
			if "%04d" % int(reading[0]) != PolarCrawl.KEYPAD_CODE:
				misses.append("%04d" % int(reading[0]))
		for miss: String in misses:
			if farm.enter_walk_keypad(PolarCrawl.ID, "kp_locker", miss) == "" or farm.walk_area_state(PolarCrawl.ID).door_open("d_locker"):
				return "The keypad took '%s'." % miss
		if farm.enter_walk_keypad(PolarCrawl.ID, "kp_locker", PolarCrawl.KEYPAD_CODE) != "" or not farm.walk_area_state(PolarCrawl.ID).door_open("d_locker"):
			return "The code must open the locker, however many wrong ones came before."
		return "" if not JSON.stringify(farm.walk_areas).contains(PolarCrawl.KEYPAD_CODE) else "The code must not be in what is saved and sent.")


## The whole hut on a host, as its commands run it: each cache refuses early, then pays once, ever.
func test_a_host_clears_the_hut_and_each_cache_pays_once() -> String:
	return _as_host(func(farm: Node) -> String:
		var id: String = PolarCrawl.ID
		for cache_id: String in ["c0", "c1", "c2"]:
			if farm.loot_walk_cache(id, cache_id) == "":
				return "Cache %s must be shut away at first." % cache_id
		if farm.pull_walk_lever(id, "d_frost", "p1") == "":
			return "The frozen door needs the heater."
		if farm.pull_walk_lever(id, "heater", "p1") != "" or farm.pull_walk_lever(id, "d_frost", "p2") == "":
			return "The heater is with the player who picked it up."
		if farm.pull_walk_lever(id, "d_frost", "p1") != "" or farm.throw_walk_breaker(id, "generator", "p2") != "":
			return "The heater thaws the door, then anyone may throw the breaker."
		for entry: Dictionary in _area().logs:
			if farm.read_walk_log(id, str(entry["id"])) != "":
				return "The note '%s' must be readable." % entry["id"]
		if farm.enter_walk_keypad(id, "kp_locker", PolarCrawl.KEYPAD_CODE) != "":
			return "The code must open the locker."
		var credits: int = farm.credits
		for round: int in 2:
			for cache: Dictionary in _area().caches:
				if (farm.loot_walk_cache(id, str(cache["id"])) == "") != (round == 0):
					return "Cache %s pays once, ever." % cache["id"]
		if farm.credits != credits + 160:
			return "The caches pay 160 CR in all, paid %d." % (farm.credits - credits)
		if int(farm.decor_found.get("decor_old_standard", 0)) != 1 or int(farm.walk_collectibles.get("crisp_crumb", 0)) != 2 or int(farm.walk_collectibles.get("ice_salt", 0)) != 1:
			return "The caches hold an old standard, two crisp crumbs and an ice salt."
		var other: Node = _farm()
		var problem: String = other.farm_from_dict(farm.farm_to_dict())
		if problem == "" and other.loot_walk_cache(id, "c2") == "":
			problem = "An emptied cache must stay empty after a load."
		if problem == "" and not other.walk_area_state(id).reachable(_area().spawn_cell).has(_area().cache_in("c2")["cell"]):
			problem = "The opened doors must stay open after a load."
		other.free()
		return problem)


func test_every_reward_is_a_thing_the_game_has() -> String:
	for cache: Dictionary in _area().caches:
		var reward: Dictionary = cache["reward"]
		for item_id: String in reward.get("items", {}):
			if Cooking.ingredient(item_id).is_empty():
				return "'%s' is not a food the kitchen knows." % item_id
		for decor_id: String in reward.get("decor", []):
			if House.piece(decor_id).is_empty():
				return "'%s' is not a piece of decor." % decor_id
	return ""


## The hut's notes share a file with the ruin's, never its "read them all" reward.
func test_the_notes_do_not_count_toward_the_ruin() -> String:
	return _as_host(func(farm: Node) -> String:
		if _area().log_set != "":
			return "The hut's notes belong to no set."
		var before: Array[int] = farm.walk_logs_count(ColonyRuin.ID)
		var credits: int = farm.credits
		if farm.read_walk_log(PolarCrawl.ID, "hut_bunk_notice") != "":
			return "The bunk room's notice must be readable from the start."
		if farm.walk_logs_count(ColonyRuin.ID) != before or farm.credits != credits:
			return "The hut's note counted toward the ruin."
		for area_id: String in [ColonyRuin.ID, ColonyRuin.UPPER_ID]:
			for entry: Dictionary in WalkArea.get_area(area_id).logs:
				if str(entry["id"]).begins_with("hut_"):
					return "A hut note is in the ruin."
		return "")


func test_an_old_save_has_the_hut_untouched() -> String:
	return _as_host(func(farm: Node) -> String:
		var saved: Dictionary = farm.farm_to_dict()
		if JSON.stringify(saved.get("walk_areas", {})).contains(PolarCrawl.ID):
			return "A farm that never went down has nothing of the hut in its save."
		saved.erase("walk_areas")
		var other: Node = _farm()
		var problem: String = other.farm_from_dict(saved)
		if problem == "":
			var state: WalkAreaState = other.walk_area_state(PolarCrawl.ID)
			if not state.looted.is_empty() or not state.solved.is_empty() or not state.breakers.is_empty() or not state.logs.is_empty():
				problem = "An old save must have the hut untouched."
		other.free()
		return problem)


func test_the_scene_builds_reads_a_note_and_goes_back_up() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_guest: bool = FarmCommands.guest
	var held_id: String = WalkAreaScene.area_id
	GameState.walk_areas = {}
	FarmCommands.guest = false
	var scene: WalkAreaScene = _scene()
	var exits: Array[String] = []
	scene.change_scene = func(path: String) -> void: exits.append(path)
	var problem: String = ""
	if scene.readout_text().find("COLD") < 0:
		problem = "The cold readout is shown."
	for id: String in ["borehole", "core_rack"]:
		if problem == "" and not scene.piece_nodes.has(id):
			problem = "The scene must draw '%s'." % id
	if problem == "":
		scene.show_log("hut_string_log")
		if not scene.log_panel.visible or not scene.log_label.text.contains("0260 m: −51.2 °C"):
			problem = "The string's readings must show: %s" % scene.log_label.text
		scene.use_nearest()  # closes the note
	if problem == "":
		var reach: float = scene.state.light_reach_m(scene.area.spawn_cell)
		scene.state.throw_breaker("generator")
		if reach >= scene.state.light_reach_m(scene.area.spawn_cell):
			problem = "The generator must light the hut."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
		scene.use_nearest()
		if exits != [SceneSwitcher.POLAR_SCENE]:
			problem = "The hatch must lead back to the Polar Caps: %s" % [exits]
	scene.free()
	GameState.walk_areas = held_areas
	FarmCommands.guest = held_guest
	WalkAreaScene.area_id = held_id
	return problem


## The host's check for a guest: in the Polar Caps' hub, the rover at the hut's hatch, at the start.
func test_a_guest_may_enter_only_from_the_hatch() -> String:
	var held_places: Dictionary = GameState.player_places
	var held_poses: Dictionary = CoopRovers._poses
	GameState.player_places = held_places.duplicate(true)
	CoopRovers._poses = held_poses.duplicate(true)
	var problem: String = _guest_entry(_area())
	GameState.player_places = held_places
	CoopRovers._poses = held_poses
	return problem


func _guest_entry(area: WalkArea) -> String:
	var guest: String = "player_2"
	var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
	var hatch: Vector3 = PolarCrawl.hub_position()
	var now: int = Time.get_ticks_msec()
	var at_hatch: Array = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
	GameState.player_places[guest] = [PolarDepth.ZONE, 0]
	CoopRovers._poses[GameState.TUNNEL_ROVER] = at_hatch
	if not CoopWalkers._may_enter_area(guest, area, spawn):
		return "A guest at the Polar Caps with the rover at the hatch may enter."
	if CoopWalkers._may_enter_area(guest, area, area.cell_to_world(area.cache_in("c2")["cell"])):
		return "A guest may enter at the start only."
	GameState.player_places[guest] = [PolarDepth.ZONE, 1]
	if CoopWalkers._may_enter_area(guest, area, spawn):
		return "A guest below the hub may not enter."
	GameState.player_places[guest] = [IceDepth.ZONE, 0]
	if CoopWalkers._may_enter_area(guest, area, spawn):
		return "A guest in another zone may not enter."
	GameState.player_places[guest] = [PolarDepth.ZONE, 0]
	CoopRovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x - 9.0, hatch.y, hatch.z, 0.0, 0.0, true], now]
	if CoopWalkers._may_enter_area(guest, area, spawn):
		return "A guest whose rover is away from the hatch may not enter."
	return ""
