extends "res://tests/coop_net.gd"
## The Colony Mine and Polar Caps camps (slice 189, docs/design/zones.md §6.2 & §12 step 12):
## the two camp cells, CampProps shown only while open, buy supplies and sleep refusals/success,
## per-zone night counts, the two quests that open them, no cold rule for Polar Caps, and the
## visit/find counters.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")

const MINE: String = "colony_mine"
const POLAR: String = "polar_caps"
const HOST: String = "player_1"
const GUEST: String = "player_2"
const HOME: Vector3 = Vector3(3.0, 0.0, 3.0)
const DAYS: Array[int] = [1, 2, 3, 5, 8, 13, 21, 34, 55, 89]
const MINE_QUEST: String = "night_shift_in_the_mine"
const POLAR_QUEST: String = "a_night_at_the_pole"


func _state(zone: String) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, HOME)
	gs.zones_unlocked.append(zone)
	gs.credits = 500
	return gs


func _hub(gs: GameStateScript, zone: String, who: Array, at: Vector3, opened: bool = true, supplies: int = 1) -> void:
	for player_id: String in who:
		gs.player_places[player_id] = [zone, 0]
		gs._trip_players[player_id] = true
	gs.rover_zone = zone
	gs.rover_depth = 0
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	if opened and not gs.camps_open.has(zone):
		gs.camps_open.append(zone)
	gs.camp_supplies = supplies


func _camp_farm(zone: String, with_guest: bool, body: Callable) -> String:
	var host: Node = _host()
	if with_guest:
		_guest(host)
	var clock: Node = ClockScript.new()
	var beds: Node = BedsScript.new()
	beds.start(host, clock)
	clock.elapsed_days = 0.5
	var gs: GameStateScript = _state(zone)
	gs.recall_beds = beds
	var out: Variant = body.call(gs, beds, clock)
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	gs.free()
	beds.free()
	clock.free()
	return _finish(problem)


func _quest(id: String) -> Dictionary:
	for quest: Dictionary in QuestEngine.quests():
		if str(quest.get("id", "")) == id:
			return quest
	return {}


func _count(gs: GameStateScript, who: String, key: String) -> int:
	return int(((gs.action_counts.get(who, {}) as Dictionary).get(key, {}) as Dictionary).get("count", 0))


func _grid(zone: String, day: int, world_seed: int = 424242) -> PackedStringArray:
	return ZoneDepth.grid_for(0, world_seed, day, zone)


func _at_noon(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


## Takes the first reachable find in `zone` at depth 1 with the rover parked on it.
func _take_one(gs: GameStateScript, zone: String, who: String = HOST) -> String:
	var day: int = GameClock.get_day_index()
	var data: Dictionary = MineDepth.layout(424242, 1, day, MineDepth.ROCKFALL_IDS, MineDepth.BAD_AIR_IDS, MineDepth.CHARGE_IDS) \
			if zone == MINE else PolarDepth.layout(424242, 1, day)
	var reply: String = "no find"
	gs.rover_zone = zone
	gs.rover_lent = true
	gs.rover_depth = 1
	gs.player_places[who] = [zone, 1]
	if zone == MINE:
		for id: String in MineDepth.ROCKFALL_IDS:
			gs.rooms_shored = ZoneDepth.with_taken(gs.rooms_shored, MINE, day, id)
		for id: String in MineDepth.BAD_AIR_IDS:
			gs.air_cleared = ZoneDepth.with_taken(gs.air_cleared, MINE, day, id)
		for id: String in MineDepth.CHARGE_IDS:
			gs.charges_safe = ZoneDepth.with_taken(gs.charges_safe, MINE, day, id)
	for find: Dictionary in data["finds"]:
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
		reply = gs.take_find(str(find["id"]), day, who)
		if not ZoneDepth.taken_today(gs.finds_taken, zone, day).is_empty():
			return ""
	return reply


# --- The cells --------------------------------------------------------------------------

func test_both_cells_are_open_floor_clear_of_the_hub_spots_on_every_day_sampled() -> String:
	var seen: Dictionary = {}
	var problems: Array[String] = []
	for world_seed: int in range(60):
		var variant: int = ZoneDepth.hub_variant(POLAR, world_seed)
		if seen.has(variant):
			continue
		seen[variant] = true
		problems.append_array(_cell_problems(world_seed))
	if seen.size() != ZoneDepth.HUB_PLANS:
		problems.append("sixty seeds did not give every Polar outline")
	return "\n".join(problems)


func _cell_problems(world_seed: int) -> Array[String]:
	var problems: Array[String] = []
	var spec: Dictionary = PolarDepth.plan_for(world_seed)
	var polar_spots: Array[Vector2i] = [
		spec["hatch"], spec["sign"], spec["centre"],
		ZoneDepth.UP_CELL, ZoneDepth.START_CELL, ZoneDepth.LIFT_CELL,
	]
	for entry: Array in spec["spires"]:
		polar_spots.append(entry[0] as Vector2i)
	for entry: Array in spec["layers"]:
		polar_spots.append(entry[0] as Vector2i)
	var spots: Dictionary = {
		MINE: [
			MineDepth.HATCH_CELL, MineDepth.CRATE_CELL, MineDepth.SIGN_CELL, MineDepth.WINCH_CELL,
			ZoneDepth.HUB_LIFT_CELL, ZoneDepth.UP_CELL, ZoneDepth.START_CELL,
			TunnelRock.cell_of(MineDepth.fan_crate_position()),
		],
		POLAR: polar_spots,
	}
	# Pieces the Mine's _build_hub_decor stands in the yard (world x, z) [mirrors colony_mine.gd].
	var mine_decor: Array[Vector3] = [
		MineDepth.hatch_position(), ColonyMine.DECOR_TIMBER_AT, ColonyMine.DECOR_STENCIL_AT,
		MineDepth.hatch_position() + Vector3(0.0, 0.0, -5.1),
	]
	for zone: String in [MINE, POLAR]:
		if not Camp.has_camp(zone):
			problems.append("%s has no camp" % zone)
			continue
		var cell: Vector2i = Camp.cell(zone)
		var first: PackedStringArray = _grid(zone, DAYS[0], world_seed)
		for day: int in DAYS:
			var grid: PackedStringArray = _grid(zone, day, world_seed)
			if grid != first:
				problems.append("%s: the hub changed on day %d (depth 0 is never reseeded)" % [zone, day])
			# The camp is wider than its own cell and spills into the neighbours east and
			# west: all three cells must be open floor.
			for dx: int in [-1, 0, 1]:
				var at: Vector2i = Vector2i(cell.x + dx, cell.y)
				if at.x < 0 or at.x >= grid[0].length() or grid[at.y][at.x] != ".":
					problems.append("%s: the camp's footprint cell %s is not open floor on day %d" % [zone, at, day])
		for other: Vector2i in spots[zone]:
			if maxi(absi(other.x - cell.x), absi(other.y - cell.y)) < 2:
				problems.append("%s: the camp's cell %s is on or beside (diagonals too) %s" % [zone, cell, other])
		var here: Vector3 = Camp.position(zone)
		if zone == MINE:
			for decor_at: Vector3 in mine_decor:
				if Vector2(decor_at.x - here.x, decor_at.z - here.z).length() < 4.0:
					problems.append("%s: the camp is within 4 m of the decor at %s" % [zone, decor_at])
		# The arrival cell reaches the camp's cell across open floor.
		var open: Dictionary = { ZoneDepth.START_CELL: true }
		var queue: Array[Vector2i] = [ZoneDepth.START_CELL]
		var grid0: PackedStringArray = first
		while not queue.is_empty():
			var at: Vector2i = queue.pop_back()
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next: Vector2i = at + step
				if next.x < 0 or next.y < 0 or next.y >= grid0.size() or next.x >= grid0[0].length() or open.has(next):
					continue
				if grid0[next.y][next.x] != ".":
					continue
				open[next] = true
				queue.append(next)
		if not open.has(cell):
			problems.append("%s: the camp's cell %s cannot be walked to from the arrival cell" % [zone, cell])
	return problems

# --- The props in the scenes ------------------------------------------------------------

func test_every_camps_built_props_stay_inside_the_footprint() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var half: Vector2 = CampProps.FOOTPRINT_M * 0.5
	var bounds: Rect2 = Rect2(-half, CampProps.FOOTPRINT_M).grow(0.001)
	var problems: Array[String] = []
	if Camp.zones().is_empty():
		problems.append("there are no camp zones to check")
	for zone: String in Camp.zones():
		var prop: CampProps = CampProps.new(zone)
		tree.root.add_child(prop)
		var meshes: Array[Node] = prop.get_node("CampSpot").find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			problems.append("%s: the camp built no props" % zone)
		for node: Node in meshes:
			var part: MeshInstance3D = node as MeshInstance3D
			if part.mesh == null or part.mesh.get_aabb().size == Vector3.ZERO:
				problems.append("%s: the prop at %s has no mesh to measure" % [zone, part.position])
				continue
			# In CampSpot's space (the footprint is centred on it), so a nested part is measured too.
			var to_spot: Transform3D = (prop.get_node("CampSpot") as Node3D).global_transform.affine_inverse() * part.global_transform
			var box: AABB = to_spot * part.mesh.get_aabb()
			var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			if not bounds.encloses(rect):
				problems.append("%s: the prop at %s reaches %s, outside the footprint" % [zone, part.position, rect])
		tree.root.remove_child(prop)
		prop.free()
	return "\n".join(problems)


## Waits for the zone scene that replaces `old` to be up and the swap to be over.
func _scene_after(old_id: int) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		var now: Node = tree.current_scene
		if now != null and now.get_instance_id() != old_id and not SceneSwitcher.is_busy():
			return now
	return null


## False if a swap is still in progress after 5 s.
func _switcher_idle() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var deadline: int = Time.get_ticks_msec() + 5000
	while SceneSwitcher.is_busy() and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	return not SceneSwitcher.is_busy()


## A running mine hub, taken down and up again by the scene's own hatch actions: the
## change_depth command moves the rover and the game swaps in the rebuilt scene.
func test_camp_props_follow_a_live_change_of_depth_in_the_mine() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not await _switcher_idle():
		return "SceneSwitcher was still busy before the test began"
	var saved: Dictionary = {}
	for property: Dictionary in GameState.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value: Variant = GameState.get(property["name"])
			if value is Array or value is Dictionary:
				value = value.duplicate(true)
			saved[property["name"]] = value
	var held_local: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true), ZoneDepth.arrive_pending, ZoneDepth.arrive_at]
	var held_farm_open: bool = SaveGame.farm_open
	var held_scene: Node = tree.current_scene
	SaveGame.farm_open = false
	GameState.world_seed = 424242
	GameState.camps_open.assign([MINE])
	GameState.rover_in_tunnels = true
	GameState.rover_lent = true
	GameState.rover_zone = MINE
	GameState.rover_depth = 0
	ZoneDepth.local_zone = MINE
	ZoneDepth.local_depth = 0
	ZoneDepth.local_layout = {}
	ZoneDepth.arrive_pending = false
	var scene: Node = (load("res://scenes/colony_mine.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	tree.current_scene = scene
	var problem: String = _camp_problem(scene, 0)
	for step: Array in [[1, MineDepth.hatch_position()], [0, ZoneDepth.ascent_position()]]:
		if problem != "":
			break
		var target: int = step[0]
		var rover: Node3D = scene.get(&"_rover") as Node3D
		if rover == null or not scene.has_method(&"_go_down") or not scene.has_method(&"_go_up"):
			problem = "The scene before depth %d has no rover or hatch actions" % target
			break
		rover.global_position = step[1]
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = rover.global_transform
		var old_id: int = scene.get_instance_id()
		if target > 0:
			scene._go_down()
		else:
			scene._go_up()
		if GameState.rover_depth != target:
			problem = "The hatch did not take the rover to depth %d (at %d)" % [target, GameState.rover_depth]
			break
		scene = await _scene_after(old_id)
		problem = "No rebuilt scene for depth %d" % target if scene == null else _camp_problem(scene, target)
	# A swap still in flight would free whatever is current: leave the runner out of its way.
	if not await _switcher_idle():
		problem = "SceneSwitcher stayed busy during cleanup (earlier: '%s')" % problem
	else:
		if tree.current_scene != null and tree.current_scene != held_scene:
			var last: Node = tree.current_scene
			tree.root.remove_child(last)
			last.free()
		tree.current_scene = held_scene
	for key: String in saved:
		var now: Variant = GameState.get(key)
		if typeof(now) == typeof(saved[key]) and now == saved[key]:
			continue
		if (now is Array and saved[key] is Array) or (now is Dictionary and saved[key] is Dictionary):
			now.assign(saved[key])
		else:
			GameState.set(key, saved[key])
	ZoneDepth.local_zone = held_local[0]
	ZoneDepth.local_depth = held_local[1]
	ZoneDepth.local_layout = held_local[2]
	ZoneDepth.arrive_pending = held_local[3]
	ZoneDepth.arrive_at = held_local[4]
	SaveGame.farm_open = held_farm_open
	return problem


## Every depth move tells listeners once, scoped to the field rover, after the new depth
## and pose are set.
func test_moving_the_rover_emits_a_field_rover_change() -> String:
	var gs: Node = (load("res://scripts/autoload/GameState.gd") as GDScript).new() as Node
	gs.rover_zone = MINE
	gs.rover_depth = 0
	var pose := Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	var heard: Array = []
	gs.rover_place_changed.connect(func() -> void:
		heard.append([gs.rover_place_scope, gs.rover_depth, gs.rover_transforms.get(gs.TUNNEL_ROVER)]))
	gs._move_rover_to(1, pose)
	var problem: String = ""
	if heard != [[gs.TUNNEL_ROVER, 1, pose]]:
		problem = "Wanted one field rover change at depth 1, heard %s" % [heard]
	elif gs.rover_place_scope != "":
		problem = "The field rover scope was left set: '%s'" % gs.rover_place_scope
	gs.free()
	return problem


## "" if the running scene has the opened camp showing at the hub, and none below.
func _camp_problem(scene: Node, depth: int) -> String:
	if scene.scene_file_path != "res://scenes/colony_mine.tscn" or ZoneDepth.local_zone != MINE or ZoneDepth.local_depth != depth:
		return "Wanted the mine at depth %d, got %s in %s at %d" % [depth, scene.scene_file_path, ZoneDepth.local_zone, ZoneDepth.local_depth]
	var props: Array[Node] = scene.find_children("*", "CampProps", true, false)
	if depth > 0:
		return "" if props.is_empty() else "Depth %d still has %d CampProps" % [depth, props.size()]
	if props.size() != 1:
		return "The hub has %d CampProps, wanted 1" % props.size()
	return "" if (props[0] as CampProps).is_shown() else "The hub's opened camp is not shown"


func test_camp_props_show_only_while_open_in_both_hubs() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var saved_open: Array[String] = GameState.camps_open.duplicate()
	var saved_seed: int = GameState.world_seed
	var saved_elapsed: float = GameClock.elapsed_days
	var saved_zone: String = GameState.rover_zone
	var saved_depth: int = GameState.rover_depth
	var saved_local_zone: String = ZoneDepth.local_zone
	var saved_local_depth: int = ZoneDepth.local_depth
	var saved_local_layout: Dictionary = ZoneDepth.local_layout.duplicate(true)
	var saved_arrive: bool = ZoneDepth.arrive_pending
	GameState.world_seed = 424242
	GameClock.elapsed_days = 0.25
	var problems: Array[String] = []
	var scenes: Dictionary = {
		MINE: "res://scenes/colony_mine.tscn",
		POLAR: "res://scenes/polar_caps.tscn",
	}
	for zone: String in [MINE, POLAR]:
		GameState.camps_open.clear()
		GameState.rover_zone = zone
		GameState.rover_depth = 0
		ZoneDepth.local_zone = zone
		ZoneDepth.local_depth = 0
		ZoneDepth.local_layout = {}
		ZoneDepth.arrive_pending = false
		var packed: PackedScene = load(scenes[zone]) as PackedScene
		var scene: Node = packed.instantiate()
		tree.root.add_child(scene)
		var props: Array[Node] = scene.find_children("Camp", "CampProps", true, false)
		if props.size() != 1:
			problems.append("%s hub scene has %d CampProps, wanted exactly one" % [zone, props.size()])
		else:
			var prop: CampProps = props[0] as CampProps
			# A walkable zone's tent stops walkers on foot (the tubes' tent does); the rest are drawn only.
			var solid: bool = not prop.find_children("*", "CollisionObject3D", true, false).is_empty()
			if solid != (zone in CoopWalkers.WALK_ZONES):
				problems.append("%s: the camp prop has a collider only where people walk on foot (has one: %s)" % [zone, solid])
			if prop.get_parent() != scene._rover.get_parent():
				problems.append("%s: the camp prop sits beside the rover, as the Aquifer and Ice Caves ones do" % zone)
			if prop.is_shown():
				problems.append("%s: shut camp shows nothing" % zone)
			GameState.camps_open.append(zone)
			GameState.camps_changed.emit()
			if not prop.is_shown():
				problems.append("%s: camp shows once opened" % zone)
			# The camp is reached by the interact prompt: at the camp the hub offers CAMP.
			scene._rover.global_position = Camp.position(zone)
			var near: Dictionary = scene._mine_near() if zone == MINE else scene._polar_near()
			if str(near.get("kind", "")) != "camp":
				problems.append("%s: at the camp the hub's target is %s, not the camp" % [zone, near])
			if scene._hub_verb(near) == "":
				problems.append("%s: the camp has an interact verb" % zone)
			# The interact key: the hub's _use_hub reaches the camp's buy (no supplies held) and spends credits.
			var held_supplies: int = GameState.camp_supplies
			var held_credits: int = GameState.credits
			var held_place: Variant = GameState.player_places.get(GameState.local_player_id)
			GameState.camp_supplies = 0
			GameState.credits = 500
			GameState.player_places[GameState.local_player_id] = [zone, 0]
			GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Camp.position(zone))
			scene._use_hub(near)
			if GameState.camp_supplies != 1 or GameState.credits != 500 - Camp.SUPPLY_COST_CREDITS:
				problems.append("%s: the interact action at the camp buys a night: %d held, %d CR" % [zone, GameState.camp_supplies, GameState.credits])
			GameState.camp_supplies = held_supplies
			GameState.credits = held_credits
			if held_place == null:
				GameState.player_places.erase(GameState.local_player_id)
			else:
				GameState.player_places[GameState.local_player_id] = held_place
			GameState.camps_open.clear()
			GameState.camps_changed.emit()
			if prop.is_shown():
				problems.append("%s: camp hides again when shut" % zone)
			if not (scene._mine_near() if zone == MINE else scene._polar_near()).is_empty():
				problems.append("%s: a shut camp is no interact target" % zone)
		tree.root.remove_child(scene)
		scene.free()
		# Below the hub (depth 1) the same scene is built from ZoneDepth.local_depth: no CampProps; back at depth 0 there is one.
		GameState.camps_open.assign([zone])
		ZoneDepth.arrive_pending = false
		ZoneDepth.local_layout = {}
		GameState.rover_depth = 1
		ZoneDepth.follow(1, GameState.world_seed, GameClock.get_day_index(), zone)
		var deep_scene: Node = packed.instantiate()
		tree.root.add_child(deep_scene)
		var deep_props: Array[Node] = deep_scene.find_children("*", "CampProps", true, false)
		if deep_props.size() != 0:
			problems.append("%s depth 1 scene has %d CampProps, wanted 0" % [zone, deep_props.size()])
		tree.root.remove_child(deep_scene)
		deep_scene.free()
		GameState.rover_depth = 0
		ZoneDepth.follow(0, GameState.world_seed, GameClock.get_day_index(), zone)
		var back_scene: Node = packed.instantiate()
		tree.root.add_child(back_scene)
		var back_props: Array[Node] = back_scene.find_children("*", "CampProps", true, false)
		if back_props.size() != 1:
			problems.append("%s hub scene after returning from depth 1 has %d CampProps, wanted 1" % [zone, back_props.size()])
		tree.root.remove_child(back_scene)
		back_scene.free()
		ZoneDepth.arrive_pending = false
		ZoneDepth.local_layout = {}
	GameState.camps_open.assign(saved_open)
	GameState.camps_changed.emit()
	GameState.world_seed = saved_seed
	GameClock.elapsed_days = saved_elapsed
	GameState.rover_zone = saved_zone
	GameState.rover_depth = saved_depth
	ZoneDepth.local_zone = saved_local_zone
	ZoneDepth.local_depth = saved_local_depth
	ZoneDepth.local_layout = saved_local_layout
	ZoneDepth.arrive_pending = saved_arrive
	return "\n".join(problems)

# --- Cold rule & night keys -------------------------------------------------------------

func test_polar_has_no_cold_refusal_night_keys_are_distinct_and_campers_wake_warm() -> String:
	var problems: Array[String] = []
	if Camp.cold_problem(MINE, 100.0) != "" or Camp.cold_problem(POLAR, 100.0) != "":
		problems.append("Only the Ice Caves refuse a cold sleeper")
	if Camp.night_key(MINE) != "camp_night_colony_mine" or Camp.night_key(POLAR) != "camp_night_polar_caps":
		problems.append("Per-zone night keys: %s, %s" % [Camp.night_key(MINE), Camp.night_key(POLAR)])
	if Camp.night_key(MINE) == Camp.NIGHT_COUNT or Camp.night_key(POLAR) == Camp.NIGHT_COUNT:
		problems.append("New camps do not count for Two Sunsets")
	# The heater runs all night at the Ice Caves and Polar Caps camps; the Mine has no cold.
	for zone: String in ["ice_caves", POLAR, MINE]:
		var gs: GameStateScript = _state(zone)
		gs.player_places[HOST] = [zone, 0]
		gs.player_places[GUEST] = [zone, 0]
		var long_ago: float = GameClock.elapsed_days - 1.0
		gs.cold_since[HOST] = long_ago
		gs.cold_since[GUEST] = long_ago
		gs._campers[HOST] = true
		gs._warm_cold_campers()
		var warmed: bool = float(gs.cold_since[HOST]) > long_ago
		if warmed != (zone != MINE):
			problems.append("%s: a camper wakes warm is %s" % [zone, warmed])
		if float(gs.cold_since[GUEST]) != long_ago:
			problems.append("%s: a neighbour who did not camp stays cold" % zone)
		gs.free()
	return "\n".join(problems)

# --- The quests -------------------------------------------------------------------------

func test_both_quests_are_clean_data_and_carry_their_camp_and_zone() -> String:
	var problems: Array[String] = []
	var wanted: Dictionary = { MINE_QUEST: MINE, POLAR_QUEST: POLAR }
	for id: String in wanted:
		var quest: Dictionary = _quest(id)
		if quest.is_empty():
			problems.append("%s is shipped" % id)
			continue
		if QuestEngine.data_problem(quest) != "":
			problems.append("%s has a data problem: %s" % [id, QuestEngine.data_problem(quest)])
		if str(quest.get("camp", "")) != wanted[id] or str(quest.get("zone", "")) != wanted[id]:
			problems.append("%s carries camp and zone %s" % [id, wanted[id]])
		var offer_line: String = str(quest.get("offer_line", ""))
		var done_line: String = str((quest.get("rewards", {}) as Dictionary).get("phone", ""))
		if QuestEngine.phone_line(offer_line) == offer_line or QuestEngine.phone_line(done_line) == done_line:
			problems.append("%s phone lines resolve" % id)
	var mine_q: Dictionary = _quest(MINE_QUEST)
	var polar_q: Dictionary = _quest(POLAR_QUEST)
	if not mine_q.is_empty() and (str(mine_q.get("giver", "")) != "bram" or str(mine_q.get("scope", "")) != "farm"):
		problems.append("Night Shift in the Mine is Bram's, for the farm")
	if not polar_q.is_empty() and (str(polar_q.get("giver", "")) != "orin" or str(polar_q.get("scope", "")) != "player"):
		problems.append("A Night at the Pole is Orin's, for the player")
	return "\n".join(problems)


func test_the_quests_wait_for_a_visit_and_the_level_and_then_open_both_camps() -> String:
	var gs: GameStateScript = _state(MINE)
	var problems: Array[String] = []
	gs.lab_xp = gs.xp_for_level(14)
	QuestEngine.update(gs, [HOST] as Array[String])
	if gs.camps_open.has(MINE) or gs.camps_open.has(POLAR):
		problems.append("Neither quest is taken before its zone is visited: %s" % [gs.camps_open])
	gs.action_counts[HOST] = {
		"reached_colony_mine": { "count": 1, "xp": 0 },
		"reached_polar_caps": { "count": 1, "xp": 0 },
	}
	gs.lab_xp = gs.xp_for_level(9)
	QuestEngine.update(gs, [HOST] as Array[String])
	if gs.camps_open.has(MINE) or gs.camps_open.has(POLAR):
		problems.append("A visit at lab level 9 opens nothing: %s" % [gs.camps_open])
	gs.lab_xp = gs.xp_for_level(10)
	QuestEngine.update(gs, [HOST] as Array[String])
	if not gs.camps_open.has(MINE) or gs.camps_open.has(POLAR):
		problems.append("Level 10 opens the Mine camp only: %s" % [gs.camps_open])
	gs.lab_xp = gs.xp_for_level(13)
	QuestEngine.update(gs, [HOST] as Array[String])
	if gs.camps_open.has(POLAR):
		problems.append("Level 13 does not open the Polar camp")
	gs.lab_xp = gs.xp_for_level(14)
	QuestEngine.update(gs, [HOST] as Array[String])
	if not gs.camps_open.has(MINE) or not gs.camps_open.has(POLAR):
		problems.append("Visiting both zones at level 14 opens both camps: %s" % [gs.camps_open])
	var states: Dictionary = gs.player_quest_state.get(HOST, {})
	var wanted: Dictionary = { MINE: "Night Shift in the Mine", POLAR: "A Night at the Pole" }
	for zone: String in [MINE, POLAR]:
		var found: bool = false
		for line: String in NoticeBoard.lines(QuestEngine.quests(), gs.quest_state, states, "zone", zone):
			if line.contains(wanted[zone]):
				found = true
		if not found:
			problems.append("%s's board lists %s" % [zone, wanted[zone]])
	gs.free()
	return "\n".join(problems)

func test_night_shift_in_the_mine_needs_a_night_and_a_find_in_either_order() -> String:
	return _camp_farm(MINE, false, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
		gs.lab_xp = gs.xp_for_level(10)
		var xp_before: int = gs.lab_xp
		gs.action_counts[HOST] = { "reached_colony_mine": { "count": 1, "xp": 0 } }
		var problems: Array[String] = []
		QuestEngine.update(gs, [HOST] as Array[String])
		if not gs.camps_open.has(MINE):
			problems.append("Taking the quest opens the Mine camp: %s" % [gs.camps_open])
		# Find first, then the night.
		(gs.action_counts[HOST] as Dictionary)[GameStateScript.MINE_FIND_COUNT] = { "count": 1, "xp": 0 }
		QuestEngine.update(gs, [HOST] as Array[String])
		if QuestEngine.is_done(gs, MINE_QUEST, HOST):
			problems.append("A find alone is not enough: it also wants a night")
		_hub(gs, MINE, [HOST], Camp.position(MINE), false, 1)
		if gs.go_to_bed(HOST) != "":
			problems.append("The night at the Mine camp")
		QuestEngine.update(gs, [HOST] as Array[String])
		if not QuestEngine.is_done(gs, MINE_QUEST, HOST):
			problems.append("A find and a night complete it")
		if gs.lab_xp != xp_before + 150:
			problems.append("The quest pays 150 lab XP: %d to %d" % [xp_before, gs.lab_xp])
		if _count(gs, HOST, Camp.NIGHT_COUNT) != 0:
			problems.append("A Mine night does not count for Two Sunsets")
		return "\n".join(problems))


func test_night_shift_in_the_mine_night_then_find() -> String:
	return _camp_farm(MINE, false, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
		gs.lab_xp = gs.xp_for_level(10)
		gs.action_counts[HOST] = { "reached_colony_mine": { "count": 1, "xp": 0 } }
		var problems: Array[String] = []
		QuestEngine.update(gs, [HOST] as Array[String])
		_hub(gs, MINE, [HOST], Camp.position(MINE), false, 1)
		if gs.go_to_bed(HOST) != "":
			problems.append("The night at the Mine camp")
		QuestEngine.update(gs, [HOST] as Array[String])
		if QuestEngine.is_done(gs, MINE_QUEST, HOST):
			problems.append("A night alone is not enough: it also wants a find")
		(gs.action_counts[HOST] as Dictionary)[GameStateScript.MINE_FIND_COUNT] = { "count": 1, "xp": 0 }
		QuestEngine.update(gs, [HOST] as Array[String])
		if not QuestEngine.is_done(gs, MINE_QUEST, HOST):
			problems.append("A night and a find complete it")
		return "\n".join(problems))

func test_a_night_at_the_pole_opens_its_camp_and_completes_even_when_cold() -> String:
	return _camp_farm(POLAR, false, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
		gs.lab_xp = gs.xp_for_level(14)
		gs.action_counts[HOST] = { "reached_polar_caps": { "count": 1, "xp": 0 } }
		var problems: Array[String] = []
		QuestEngine.update(gs, [HOST] as Array[String])
		if not gs.camps_open.has(POLAR):
			problems.append("Taking the quest opens the Polar camp: %s" % [gs.camps_open])
		_hub(gs, POLAR, [HOST], Camp.position(POLAR), false, 1)
		gs.player_places[HOST] = [POLAR, 0]
		gs.cold_since[HOST] = GameClock.elapsed_days - 1.0
		if gs.cold_of(HOST) < PolarDepth.COLD_MAX:
			problems.append("Setup: the camper is at 100 %% cold, got %d" % int(gs.cold_of(HOST)))
		if gs.go_to_bed(HOST) != "":
			problems.append("Polar camp has no cold refusal")
		if not gs._campers.has(HOST):
			problems.append("Setup: the sleeper is a camper")
		gs._on_day_started(GameClock.get_day_index() + 1)  # the real 06:00 wake
		if gs.cold_of(HOST) >= PolarDepth.COLD_MAX:
			problems.append("A camper at the Polar camp wakes warm: %d" % int(gs.cold_of(HOST)))
		QuestEngine.update(gs, [HOST] as Array[String])
		if not QuestEngine.is_done(gs, POLAR_QUEST, HOST):
			problems.append("One night completes it")
		var paid: int = 0
		for key: Variant in (gs.xp_certificates.get(HOST, {}) as Dictionary):
			if str(key).begins_with(POLAR_QUEST):
				paid += int((gs.xp_certificates[HOST] as Dictionary)[key])
		if paid != 30:
			problems.append("It pays a 30 XP certificate: %s" % [gs.xp_certificates])
		return "\n".join(problems))

# --- Supplies and sleeping --------------------------------------------------------------

func test_buy_supplies_and_sleep_refusals_at_each_camp() -> String:
	var problems: Array[String] = []
	for zone: String in [MINE, POLAR]:
		var problem: String = _camp_farm(zone, false, func(gs: GameStateScript, _beds: Node, clock: Node) -> String:
			var out: Array[String] = []
			var camp_at: Vector3 = Camp.position(zone)
			_hub(gs, zone, [HOST], camp_at, false, 0)
			var shut_buy: String = Camp.buy_problem(zone, false, zone, 0, 0, 500, true)
			if gs.buy_camp_supplies(HOST) != shut_buy or gs.credits != 500:
				out.append("Shut camp sells no supplies: '%s'" % gs.buy_camp_supplies(HOST))
			gs.camp_supplies = 1
			if gs.go_to_bed(HOST) != Camp.sleep_problem(zone, false, 0, true, true, 1):
				out.append("Shut camp refuses sleep: '%s'" % gs.go_to_bed(HOST))
			gs.camp_supplies = 0
			gs.camps_open.append(zone)
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3(camp_at.x + 30.0, 0.0, camp_at.z + 30.0))
			if gs.buy_camp_supplies(HOST) != Camp.buy_problem(zone, true, zone, 0, 0, 500, false):
				out.append("Far from camp refuses buy: '%s'" % gs.buy_camp_supplies(HOST))
			gs.camp_supplies = 1  # a supply held, so only the distance can refuse
			if gs.go_to_bed(HOST) != Camp.sleep_problem(zone, true, 0, true, false, 1):
				out.append("Far from camp refuses sleep: '%s'" % gs.go_to_bed(HOST))
			gs.camp_supplies = 0
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, camp_at)
			gs.credits = 10
			if gs.buy_camp_supplies(HOST) != Camp.buy_problem(zone, true, zone, 0, 0, 10, true):
				out.append("Short wallet refuses buy: '%s'" % gs.buy_camp_supplies(HOST))
			gs.credits = 500
			if gs.buy_camp_supplies(HOST) != "" or gs.camp_supplies != 1 or gs.credits != 500 - Camp.SUPPLY_COST_CREDITS:
				out.append("Open, near, funded buy succeeds")
			gs.camp_supplies = 0
			if gs.go_to_bed(HOST) != Camp.sleep_problem(zone, true, 0, true, true, 0):
				out.append("No supplies refuses sleep: '%s'" % gs.go_to_bed(HOST))
			gs.camp_supplies = 1
			gs.player_places[HOST] = [zone, 1]
			if gs.go_to_bed(HOST) == "":
				out.append("Below the hub refuses sleep")
			if clock.get_day_index() != 1:
				out.append("None of those ended the day")
			return "\n".join(out))
		if problem != "":
			problems.append("%s: %s" % [zone, problem])
	return "\n".join(problems)

func test_alone_and_with_guest_the_day_ends_at_either_camp_with_no_fee() -> String:
	var problems: Array[String] = []
	for zone: String in [MINE, POLAR]:
		var solo: String = _camp_farm(zone, false, func(gs: GameStateScript, _beds: Node, clock: Node) -> String:
			_hub(gs, zone, [HOST], Camp.position(zone))
			var why: String = gs.go_to_bed(HOST)
			var out: Array[String] = []
			if why != "" or clock.get_day_index() != 2:
				out.append("The day ends at once: '%s', %s" % [why, clock.format_now()])
			if gs.credits != 500 or gs.camp_supplies != 0:
				out.append("No fee, one supply: %d CR, %d left" % [gs.credits, gs.camp_supplies])
			if gs.place_of(HOST) != zone or gs.depth_of(HOST) != 0:
				out.append("Nobody is moved: %s, depth %d" % [gs.place_of(HOST), gs.depth_of(HOST)])
			if _count(gs, HOST, Camp.night_key(zone)) != 1:
				out.append("The night is counted once under %s" % Camp.night_key(zone))
			return "\n".join(out))
		if solo != "":
			problems.append("%s (solo): %s" % [zone, solo])
		var coop: String = _camp_farm(zone, true, func(gs: GameStateScript, beds: Node, clock: Node) -> String:
			_hub(gs, zone, [GUEST], Camp.position(zone))
			var out: Array[String] = []
			if beds.go_to_bed(HOST) != "" or clock.elapsed_days != 0.5:
				out.append("Host in bed alone waits")
			var why: String = gs.go_to_bed(GUEST)
			if why != "" or clock.get_day_index() != 2:
				out.append("Guest at camp ends the day ('%s', %s)" % [why, clock.format_now()])
			if gs.credits != 500:
				out.append("No fee: %d CR" % gs.credits)
			return "\n".join(out))
		if coop != "":
			problems.append("%s (coop): %s" % [zone, coop])
	return "\n".join(problems)


# --- Counters & saves -------------------------------------------------------------------

func test_entering_and_taking_finds_record_mine_and_polar_counters() -> String:
	var problems: Array[String] = []
	for zone: String in [MINE, POLAR]:
		var gs: GameStateScript = _state(zone)
		gs.mine_gate_open = true
		_at_noon(func() -> String:
			gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, gs.MINE_PAD if zone == MINE else gs.POLAR_PAD)
			var why: String = gs.move_rover_mine(true, HOST) if zone == MINE else gs.move_rover_polar(true, HOST)
			if why != "":
				problems.append("%s drive in refused: '%s'" % [zone, why])
			if _count(gs, HOST, "reached_" + zone) != 1:
				problems.append("%s drive in counts reached_%s: %d" % [zone, zone, _count(gs, HOST, "reached_" + zone)])
			return "")
		gs.free()
		var ft: GameStateScript = _state(zone)
		ft.player_places[HOST] = [ZonePresence.DOME, 0]
		_at_noon(func() -> String:
			var why: String = ft.fast_travel(zone, HOST)
			if why == "":
				why = ft.report_place(zone, 0, HOST)
			if why != "":
				problems.append("%s fast travel refused: '%s'" % [zone, why])
			if _count(ft, HOST, "reached_" + zone) != 1:
				problems.append("%s fast travel counts reached_%s: %d" % [zone, zone, _count(ft, HOST, "reached_" + zone)])
			return "")
		ft.free()
		# A guest's visit is noted by the host through _note_player_visit.
		var visit: GameStateScript = _state(zone)
		visit.player_places[GUEST] = [zone, 0]
		visit._note_player_visit(GUEST, zone)
		if _count(visit, GUEST, "reached_" + zone) != 1:
			problems.append("%s _note_player_visit counts reached_%s" % [zone, zone])
		visit.free()
		var find_gs: GameStateScript = _state(zone)
		_at_noon(func() -> String:
			var day: int = GameClock.get_day_index()
			find_gs.rover_zone = zone
			find_gs.rover_lent = true
			find_gs.rover_depth = 1
			find_gs.player_places[HOST] = [zone, 1]
			var layout: Dictionary = MineDepth.layout(424242, 1, day, MineDepth.ROCKFALL_IDS, MineDepth.BAD_AIR_IDS, MineDepth.CHARGE_IDS) \
					if zone == MINE else PolarDepth.layout(424242, 1, day)
			var real_id: String = str((layout["finds"] as Array)[0]["id"])
			if find_gs.take_find(real_id, day + 1, HOST) != "The floor has changed since yesterday. Look again.":
				problems.append("%s a real id on the wrong day is refused as yesterday's floor" % zone)
			if _count(find_gs, HOST, GameStateScript.MINE_FIND_COUNT) != 0:
				problems.append("%s refused take counts none" % zone)
			if _take_one(find_gs, zone) != "":
				problems.append("%s no find taken" % zone)
			else:
				var mine_n: int = _count(find_gs, HOST, GameStateScript.MINE_FIND_COUNT)
				if mine_n != (1 if zone == MINE else 0):
					problems.append("%s taken find counts %d under take_mine_find" % [zone, mine_n])
				if _count(find_gs, HOST, GameStateScript.AQUIFER_FIND_COUNT) != 0:
					problems.append("%s find never bumps the aquifer counter" % zone)
			return "")
		find_gs.free()
		# The Manager's find is taken but never counted toward a quest.
		var boss: GameStateScript = _state(zone)
		_at_noon(func() -> String:
			if _take_one(boss, zone, GameStateScript.MANAGER_ID) != "":
				problems.append("%s the Manager's find is taken" % zone)
			if _count(boss, GameStateScript.MANAGER_ID, GameStateScript.MINE_FIND_COUNT) != 0:
				problems.append("%s the Manager's find counts for no quest" % zone)
			return "")
		boss.free()
	return "\n".join(problems)


func test_the_new_camps_save_and_their_counters_round_trip() -> String:
	var gs: GameStateScript = _state(MINE)
	gs.camps_open.append(MINE)
	gs.camps_open.append(POLAR)
	gs.camp_supplies = 2
	gs.action_counts[HOST] = {
		Camp.night_key(MINE): { "count": 2, "xp": 0 },
		Camp.night_key(POLAR): { "count": 1, "xp": 0 },
		GameStateScript.MINE_FIND_COUNT: { "count": 3, "xp": 0 },
	}
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _state(MINE)
	var problems: Array[String] = []
	if back.farm_from_dict(data) != "":
		problems.append("The save loads")
	if not back.camps_open.has(MINE) or not back.camps_open.has(POLAR):
		problems.append("Save keeps both open camps: %s" % [back.camps_open])
	if back.camp_supplies != 2:
		problems.append("Save keeps the supplies: %d" % back.camp_supplies)
	if _count(back, HOST, Camp.night_key(MINE)) != 2 or _count(back, HOST, Camp.night_key(POLAR)) != 1 \
			or _count(back, HOST, GameStateScript.MINE_FIND_COUNT) != 3:
		problems.append("Save keeps the night and find counters: %s" % [back.action_counts])
	var shown: Array = FarmSync.SHOWN_BY.get(&"camps_changed", [])
	if not ("camps_open" in shown and "camp_supplies" in shown):
		problems.append("A guest (and a late joiner) is shown the camps through the farm sync")
	gs.free()
	back.free()
	return "\n".join(problems)